--[[
  Zekio Supreme — Farm Edition
  Cuma fitur Auto Plant & Harvest (dipotong dari script utama).
  Pake WindUI + Deep Scan ItemDB & Net.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui", 15)

-- ============================================================
-- 1. UI LIBRARY (WindUI)
-- ============================================================
local WindUI = (function()
    local urls = {
        "https://github.com/Footagesus/WindUI/releases/download/1.6.66/main.lua",
        "https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
    }
    local failures = {}
    for i, url in ipairs(urls) do
        local job = { done = false }
        local thread = task.spawn(function()
            job.ok, job.body = pcall(game.HttpGet, game, url)
            job.done = true
        end)
        local at = os.clock()
        while not job.done and os.clock() - at < 12 do task.wait(0.05) end
        if not job.done then
            if type(task.cancel) == "function" then pcall(task.cancel, thread) end
            failures[#failures + 1] = "Jalur " .. i .. ": HTTP melewati 12 detik"
        elseif not job.ok or type(job.body) ~= "string" or #job.body < 1000 then
            failures[#failures + 1] = "Jalur " .. i .. ": " .. tostring(job.body):sub(1, 150)
        else
            local chunk, compileError = loadstring(job.body, "=ZekioWindUI")
            if chunk then
                if type(getfenv) == "function" and type(setfenv) == "function" then
                    local okEnv, environment = pcall(getfenv, chunk)
                    if okEnv and type(environment) == "table" then
                        local uiEnvironment = setmetatable({
                            gethui = function() return PlayerGui end,
                        }, { __index = environment, __newindex = environment })
                        pcall(setfenv, chunk, uiEnvironment)
                    end
                end
                local ok, library = pcall(chunk)
                if ok and type(library) == "table" and type(library.CreateWindow) == "function" then return library end
                failures[#failures + 1] = "Jalur " .. i .. ": " .. tostring(library):sub(1, 180)
            else
                failures[#failures + 1] = "Jalur " .. i .. ": " .. tostring(compileError):sub(1, 180)
            end
        end
    end
    error("WindUI gagal dimuat. " .. table.concat(failures, " | "), 0)
end)()

-- ============================================================
-- 2. DEEP SCANNER (ItemDB & Net)
-- ============================================================
local GameModules = { ItemDB = nil, Net = nil }

local function isCatalog(v)
    if type(v) ~= "table" then return false end
    local count = 0
    for id, entry in next, v do
        if type(entry) == "table" and (entry.name or entry.hits or entry.grow) then
            count = count + 1
            if count >= 3 then return true end
        end
    end
    return false
end

local function isNet(v)
    if type(v) ~= "table" then return false end
    return v.tile and type(v.tile.send) == "function" and v.act and type(v.act.send) == "function"
end

-- Scan getgc & getupvalues (Zekio logic)
pcall(function()
    if type(getgc) == "function" then
        local ok, objects = pcall(getgc, true)
        if ok and type(objects) == "table" then
            local bulkUp = getupvalues or (debug and debug.getupvalues)
            for _, obj in pairs(objects) do
                if type(obj) == "table" then
                    if not GameModules.ItemDB and isCatalog(obj) then GameModules.ItemDB = obj end
                    if not GameModules.Net and isNet(obj) then GameModules.Net = obj end
                elseif type(obj) == "function" and bulkUp then
                    local okUp, ups = pcall(bulkUp, obj)
                    if okUp and type(ups) == "table" then
                        for _, val in pairs(ups) do
                            if type(val) == "table" then
                                if not GameModules.ItemDB and isCatalog(val) then GameModules.ItemDB = val end
                                if not GameModules.Net and isNet(val) then GameModules.Net = val end
                            end
                        end
                    end
                end
                if GameModules.ItemDB and GameModules.Net then break end
            end
        end
    end
end)

-- Scan ModuleScript
if not GameModules.ItemDB or not GameModules.Net then
    for _, obj in ipairs(game:GetDescendants()) do
        if obj:IsA("ModuleScript") then
            local name = obj.Name:lower()
            if name == "itemdb" and not GameModules.ItemDB then
                pcall(function() 
                    local req = require(obj)
                    if isCatalog(req) then GameModules.ItemDB = req end
                end)
            elseif name == "net" and not GameModules.Net then
                pcall(function()
                    local req = require(obj)
                    if isNet(req) then GameModules.Net = req end
                end)
            end
        end
    end
end

-- ============================================================
-- 3. INVENTORY READER
-- ============================================================
local function getSeedList()
    local seeds = {}
    if GameModules.ItemDB then
        for id, data in pairs(GameModules.ItemDB) do
            if type(data) == "table" and data.name then
                local n = data.name:lower()
                if n:find("seed") or data.category == "Seed" or data.type == "Seed" then
                    seeds[data.name] = 1
                end
            end
        end
    end
    if next(seeds) == nil then
        seeds = { ["Dirt Seed"] = 1, ["Grass Seed"] = 1, ["Rock Seed"] = 1, ["Wood Seed"] = 1 }
    end
    return seeds
end

-- ============================================================
-- 4. LOGIC & STATE
-- ============================================================
local PlantState = { enabled = false, seed = nil, delay = 0.8, pointX = nil, pointY = nil, activePoint = nil }
local HarvestState = { enabled = false, seed = nil, range = 25 }

local function doPlant()
    if not PlantState.enabled or not PlantState.seed then return end
    local char = LP.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return end
    local hrp = char.HumanoidRootPart
    if not PlantState.pointX or not PlantState.pointY then return end
    if not PlantState.activePoint then PlantState.activePoint = PlantState.pointX end

    local currentPos = hrp.Position
    local targetPos = PlantState.activePoint
    local targetVec = Vector3.new(targetPos.X, currentPos.Y, targetPos.Z)

    hrp.CFrame = CFrame.new(targetVec)
    task.wait(0.1)

    if GameModules.Net and GameModules.Net.tile and GameModules.Net.tile.send then
        pcall(function() GameModules.Net.tile.send("place", PlantState.seed, targetVec) end)
    end

    local diffX = PlantState.pointY.X - PlantState.pointX.X
    local diffZ = PlantState.pointY.Z - PlantState.pointX.Z
    local dir = Vector3.new(diffX, 0, diffZ).Unit
    if dir.Magnitude == 0 then dir = Vector3.new(0,0,1) end
    
    local nextPos = PlantState.activePoint + (dir * 4)
    local distToY = (Vector3.new(nextPos.X, 0, nextPos.Z) - Vector3.new(PlantState.pointY.X, 0, PlantState.pointY.Z)).Magnitude
    
    if distToY < 4 then PlantState.activePoint = PlantState.pointX else PlantState.activePoint = nextPos end
end

local function doHarvest()
    if not HarvestState.enabled or not HarvestState.seed then return end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Model") or obj:IsA("BasePart") then
            local n = obj.Name:lower()
            if n:find(HarvestState.seed:lower(), 1, true) then
                local part = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart")
                if part then
                    local char = LP.Character
                    local hrp = char and char:FindFirstChild("HumanoidRootPart")
                    if hrp and (part.Position - hrp.Position).Magnitude <= HarvestState.range then
                        hrp.CFrame = CFrame.new(part.Position + Vector3.new(0, 3, 0))
                        task.wait(0.1)
                        if GameModules.Net and GameModules.Net.act and GameModules.Net.act.send then
                            pcall(function() GameModules.Net.act.send("break", part) end)
                        end
                    end
                end
            end
        end
    end
end

task.spawn(function()
    while task.wait(PlantState.delay) do if PlantState.enabled then pcall(doPlant) end end
end)
task.spawn(function()
    while task.wait(0.5) do if HarvestState.enabled then pcall(doHarvest) end end
end)

-- ============================================================
-- 5. BUILD UI (WindUI)
-- ============================================================
local Window = WindUI:CreateWindow({
    Title = "Zekio Farm Edition",
    Author = "Cancer666",
    Folder = "ZekioFarm",
    Size = UDim2.fromOffset(500, 400),
    Transparent = true,
    Theme = "Dark",
    SideBarWidth = 180,
    Background = Color3.fromRGB(25, 28, 33),
    HasOutline = true,
})

local FarmTab = Window:Tab({ Title = "Farm Settings", Icon = "rbxassetid://10734923125" })

local function setPointX()
    local char = LP.Character
    if char and char:FindFirstChild("HumanoidRootPart") then
        PlantState.pointX = char.HumanoidRootPart.Position
        return true
    end
end

local function setPointY()
    local char = LP.Character
    if char and char:FindFirstChild("HumanoidRootPart") then
        PlantState.pointY = char.HumanoidRootPart.Position
        return true
    end
end

local function resetPoints()
    PlantState.pointX = nil
    PlantState.pointY = nil
    PlantState.activePoint = nil
end

-- SEED DROPDOWN
local seedList = getSeedList()
local seedOptions = {}
for seed, _ in pairs(seedList) do table.insert(seedOptions, seed) end

FarmTab:Section({ Title = "Auto Plant" })

FarmTab:Toggle({
    Title = "Enable Auto Plant",
    Desc = "Nyalain/Hidupin Auto Plant",
    Value = false,
    Callback = function(state) PlantState.enabled = state end
})

FarmTab:Dropdown({
    Title = "Pilih Seed (Plant)",
    Values = seedOptions,
    Value = nil,
    Callback = function(option) PlantState.seed = option end
})

FarmTab:Button({
    Title = "Simpan Titik X",
    Desc = "Simpan posisi X (Ujung Awal)",
    Callback = function()
        if setPointX() then
            Window:Notify({ Title = "Saved", Content = "Koordinat X Saved", Duration = 2 })
        end
    end
})

FarmTab:Button({
    Title = "Simpan Titik Y",
    Desc = "Simpan posisi Y (Ujung Akhir)",
    Callback = function()
        if setPointY() then
            Window:Notify({ Title = "Saved", Content = "Koordinat Y Saved", Duration = 2 })
        end
    end
})

FarmTab:Button({
    Title = "Reset Koordinat",
    Desc = "Hapus Titik X & Y",
    Callback = function()
        resetPoints()
        Window:Notify({ Title = "Reset", Content = "Koordinat Direset", Duration = 2 })
    end
})

FarmTab:Section({ Title = "Auto Harvest" })

FarmTab:Toggle({
    Title = "Enable Auto Harvest",
    Desc = "Nyalain/Hidupin Auto Harvest",
    Value = false,
    Callback = function(state) HarvestState.enabled = state end
})

FarmTab:Dropdown({
    Title = "Pilih Seed (Harvest)",
    Values = seedOptions,
    Value = nil,
    Callback = function(option) HarvestState.seed = option end
})

Window:Notify({
    Title = "Zekio Farm",
    Content = "UI Loaded. ItemDB: " .. (GameModules.ItemDB and "OK" or "X") .. " | Net: " .. (GameModules.Net and "OK" or "X"),
    Duration = 5
})
