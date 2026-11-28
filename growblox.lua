--[[
  Growblox Auto Farm — Deep-Scan Engine
  Fitur: Auto Scan ItemDB & Network Game, X & Y Coordinate, Minimize UI
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui", 15)

-- ============================================================
-- 1. DEEP SCANNER (Niru logika Zekio buat cari ItemDB & Net)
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

-- Cari dari Memory (getgc) kayak Zekio
local function scanGameMemory()
    if type(getgc) ~= "function" then return end
    local ok, objects = pcall(getgc, true)
    if not ok then return end
    
    local bulkUp = getupvalues or (debug and debug.getupvalues)
    local singleUp = getupvalue or (debug and debug.getupvalue)
    
    for _, obj in pairs(objects) do
        if type(obj) == "table" then
            if not GameModules.ItemDB and isCatalog(obj) then GameModules.ItemDB = obj end
            if not GameModules.Net and isNet(obj) then GameModules.Net = obj end
        elseif type(obj) == "function" then
            -- Cek upvalues (variabel dalam fungsi)
            if bulkUp then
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
        end
        if GameModules.ItemDB and GameModules.Net then break end
    end
end

scanGameMemory()

-- Kalau getgc gagal (executor ngeblok), cari lewat ModuleScript biasa
if not GameModules.ItemDB or not GameModules.Net then
    for _, obj in ipairs(game:GetDescendants()) do
        if obj:IsA("ModuleScript") then
            if obj.Name:lower():find("itemdb") and not GameModules.ItemDB then
                pcall(function() 
                    local req = require(obj)
                    if isCatalog(req) then GameModules.ItemDB = req end
                end)
            end
            if obj.Name:lower():find("net") and not GameModules.Net then
                pcall(function()
                    local req = require(obj)
                    if isNet(req) then GameModules.Net = req end
                end)
            end
        end
    end
end

-- ============================================================
-- 2. INVENTORY READER (Baca dari ItemDB / Attribute Player)
-- ============================================================
local function getSeedList()
    local seeds = {}
    -- Coba baca dari data ItemDB game
    if GameModules.ItemDB then
        for id, data in pairs(GameModules.ItemDB) do
            if type(data) == "table" and data.name then
                -- Filter cuma yang tipenya seed/plant
                if data.type == "Seed" or data.name:lower():find("seed") or data.category == "Plant" then
                    seeds[data.name] = 1
                end
            end
        end
    end
    
    -- Cadangan: Baca dari attribute player
    for k, v in pairs(LP:GetAttributes()) do
        if type(k) == "string" and (k:lower():find("seed") or k:lower():find("plant")) then
            seeds[k] = type(v) == "number" and v or 1
        end
    end
    
    if next(seeds) == nil then
        seeds = { ["Carrot"] = 1, ["Strawberry"] = 1, ["Blueberry"] = 1 }
    end
    return seeds
end

-- ============================================================
-- 3. PLANT & HARVEST STATE
-- ============================================================
local PlantState = { 
    enabled = false, 
    seed = nil, 
    delay = 0.8,
    pointX = nil,
    pointY = nil,
    activePoint = nil 
}

local function setPointX()
    local char = LP.Character
    if char and char:FindFirstChild("HumanoidRootPart") then
        PlantState.pointX = char.HumanoidRootPart.Position
        return true
    end
    return false
end

local function setPointY()
    local char = LP.Character
    if char and char:FindFirstChild("HumanoidRootPart") then
        PlantState.pointY = char.HumanoidRootPart.Position
        return true
    end
    return false
end

local function resetPoints()
    PlantState.pointX = nil
    PlantState.pointY = nil
    PlantState.activePoint = nil
end

-- Plant Logic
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

    -- Teleport
    hrp.CFrame = CFrame.new(targetVec)
    task.wait(0.1)

    -- Tembak lewat Remote Game (Net)
    if GameModules.Net and GameModules.Net.tile and GameModules.Net.tile.send then
        pcall(function() 
            GameModules.Net.tile.send("place", PlantState.seed, targetVec)
        end)
    else
        -- Fallback: Virtual Click
        local vim = game:GetService("VirtualInputManager")
        vim:SendMouseButtonEvent(0, 0, 0, true, game, 1) 
        vim:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end

    -- Geser ke titik selanjutnya
    local diffX = PlantState.pointY.X - PlantState.pointX.X
    local diffZ = PlantState.pointY.Z - PlantState.pointX.Z
    local dir = Vector3.new(diffX, 0, diffZ).Unit
    if dir.Magnitude == 0 then dir = Vector3.new(0,0,1) end
    
    local nextPos = PlantState.activePoint + (dir * 4)
    local distToY = (Vector3.new(nextPos.X, 0, nextPos.Z) - Vector3.new(PlantState.pointY.X, 0, PlantState.pointY.Z)).Magnitude
    
    if distToY < 4 then
        PlantState.activePoint = PlantState.pointX 
    else
        PlantState.activePoint = nextPos
    end
end

-- Harvest Logic (Sederhana)
local HarvestState = { enabled = false, seed = nil, range = 25 }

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
                        else
                            local vim = game:GetService("VirtualInputManager")
                            vim:SendMouseButtonEvent(0, 0, 0, true, game, 1)
                            vim:SendMouseButtonEvent(0, 0, 0, false, game, 1)
                        end
                    end
                end
            end
        end
    end
end

-- Loops
task.spawn(function()
    while task.wait(PlantState.delay) do
        if PlantState.enabled then pcall(doPlant) end
    end
end)

task.spawn(function()
    while task.wait(0.5) do
        if HarvestState.enabled then pcall(doHarvest) end
    end
end)

-- ============================================================
-- 4. UI (Minimize & Rapih)
-- ============================================================
local function buildUI()
    local oldUI = PlayerGui:FindFirstChild("GrowbloxFarm")
    if oldUI then oldUI:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "GrowbloxFarm"
    sg.ResetOnSpawn = false
    sg.Parent = PlayerGui

    -- Ikon Minimize
    local iconBtn = Instance.new("TextButton")
    iconBtn.Size = UDim2.new(0, 50, 0, 50)
    iconBtn.Position = UDim2.new(0, 10, 0, 60)
    iconBtn.BackgroundColor3 = Color3.fromRGB(30, 120, 70)
    iconBtn.Text = "🌱"
    iconBtn.TextSize = 24
    iconBtn.Font = Enum.Font.GothamBold
    iconBtn.Visible = false
    iconBtn.Active = true
    iconBtn.Draggable = true
    iconBtn.Parent = sg
    Instance.new("UICorner", iconBtn).CornerRadius = UDim.new(1, 0)

    -- Frame Utama
    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 280, 0, 420)
    main.Position = UDim2.new(0, 10, 0, 60)
    main.BackgroundColor3 = Color3.fromRGB(20, 24, 28)
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = sg
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)

    -- Tombol Minimize
    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 30, 0, 30)
    closeBtn.Position = UDim2.new(1, -35, 0, 2)
    closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    closeBtn.Text = "-"
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 20
    closeBtn.Parent = main
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 4)

    closeBtn.MouseButton1Click:Connect(function()
        main.Visible = false
        iconBtn.Visible = true
    end)

    iconBtn.MouseButton1Click:Connect(function()
        main.Visible = true
        iconBtn.Visible = false
    end)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -40, 0, 34)
    title.BackgroundColor3 = Color3.fromRGB(30, 36, 42)
    title.Text = "Growblox Farm"
    title.TextColor3 = Color3.fromRGB(120, 220, 160)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14
    title.Parent = main
    Instance.new("UICorner", title).CornerRadius = UDim.new(0, 8)

    -- Helper
    local function makeBtn(txt, y, height, color, textCol, parentFrame)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -20, 0, height or 26)
        b.Position = UDim2.new(0, 10, 0, y)
        b.BackgroundColor3 = color or Color3.fromRGB(40, 46, 52)
        b.Text = txt
        b.TextColor3 = textCol or Color3.fromRGB(220, 220, 220)
        b.Font = Enum.Font.Gotham
        b.TextSize = 11
        b.Parent = parentFrame or main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
        return b
    end

    local function makeToggle(y, state)
        local b = makeBtn("OFF", y, 26, Color3.fromRGB(60, 60, 60))
        b.Size = UDim2.new(0, 70, 0, 26)
        b.Position = UDim2.new(1, -80, 0, y)
        b.Font = Enum.Font.GothamBold
        b.MouseButton1Click:Connect(function()
            state.enabled = not state.enabled
            b.Text = state.enabled and "ON" or "OFF"
            b.BackgroundColor3 = state.enabled and Color3.fromRGB(30, 120, 70) or Color3.fromRGB(60, 60, 60)
        end)
        return b
    end

    local activePopup = nil
    local function seedPicker(y, state)
        local b = makeBtn("Seed: (pilih)", y, 28)
        b.MouseButton1Click:Connect(function()
            if activePopup and activePopup.Parent then
                activePopup:Destroy()
                activePopup = nil
            end

            local popup = Instance.new("Frame")
            popup.Size = UDim2.new(0, 220, 0, 250)
            popup.Position = UDim2.new(0.5, -110, 0.5, -125)
            popup.BackgroundColor3 = Color3.fromRGB(25, 30, 36)
            popup.BorderSizePixel = 0
            popup.Parent = sg
            activePopup = popup
            Instance.new("UICorner", popup).CornerRadius = UDim.new(0, 6)

            local ph = Instance.new("TextLabel")
            ph.Size = UDim2.new(1, 0, 0, 30)
            ph.BackgroundColor3 = Color3.fromRGB(30, 36, 42)
            ph.Text = "Pilih Seed"
            ph.TextColor3 = Color3.fromRGB(120, 220, 160)
            ph.Font = Enum.Font.GothamBold
            ph.TextSize = 13
            ph.Parent = popup

            local sf = Instance.new("ScrollingFrame")
            sf.Size = UDim2.new(1, -16, 1, -76)
            sf.Position = UDim2.new(0, 8, 0, 36)
            sf.BackgroundTransparency = 1
            sf.BorderSizePixel = 0
            sf.ScrollBarThickness = 4
            sf.Parent = popup
            Instance.new("UIListLayout", sf).Padding = UDim.new(0, 4)

            local inv = getSeedList()
            for seed, cnt in pairs(inv) do
                local e = makeBtn(seed .. " (x" .. cnt .. ")", 0, 30, nil, nil, sf)
                e.Size = UDim2.new(1, 0, 0, 30)
                e.MouseButton1Click:Connect(function()
                    state.seed = seed
                    b.Text = "Seed: " .. seed
                    popup:Destroy()
                    activePopup = nil
                end)
            end
            
            local cl = makeBtn("Tutup", 0, 26, Color3.fromRGB(60, 30, 30), nil, popup)
            cl.Position = UDim2.new(0, 8, 1, -32)
            cl.Size = UDim2.new(1, -16, 0, 26)
            cl.MouseButton1Click:Connect(function() popup:Destroy(); activePopup = nil end)
        end)
        return b
    end

    -- LABELS & ELEMENTS
    local lbl1 = Instance.new("TextLabel")
    lbl1.Size = UDim2.new(1, -20, 0, 22)
    lbl1.Position = UDim2.new(0, 10, 0, 44)
    lbl1.BackgroundTransparency = 1
    lbl1.Text = "AUTO PLANT"
    lbl1.TextColor3 = Color3.fromRGB(200, 200, 200)
    lbl1.Font = Enum.Font.GothamBold
    lbl1.TextSize = 12
    lbl1.TextXAlignment = Enum.TextXAlignment.Left
    lbl1.Parent = main

    makeToggle(44, PlantState)
    seedPicker(76, PlantState)

    local btnX = makeBtn("1. Simpan Titik X", 110)
    btnX.MouseButton1Click:Connect(function()
        if setPointX() then
            btnX.Text = "X Tersimpan!"
            btnX.BackgroundColor3 = Color3.fromRGB(30, 120, 70)
            task.wait(1)
            btnX.Text = "1. Simpan Titik X"
            btnX.BackgroundColor3 = Color3.fromRGB(40, 46, 52)
        end
    end)

    local btnY = makeBtn("2. Simpan Titik Y", 142)
    btnY.MouseButton1Click:Connect(function()
        if setPointY() then
            btnY.Text = "Y Tersimpan!"
            btnY.BackgroundColor3 = Color3.fromRGB(30, 120, 70)
            task.wait(1)
            btnY.Text = "2. Simpan Titik Y"
            btnY.BackgroundColor3 = Color3.fromRGB(40, 46, 52)
        end
    end)

    local btnReset = makeBtn("Reset Titik X & Y", 174, 24, Color3.fromRGB(120, 40, 40), Color3.fromRGB(255, 200, 200))
    btnReset.MouseButton1Click:Connect(function()
        resetPoints()
        btnReset.Text = "Direset!"
        task.wait(1)
        btnReset.Text = "Reset Titik X & Y"
    end)

    local lbl2 = Instance.new("TextLabel")
    lbl2.Size = UDim2.new(1, -20, 0, 22)
    lbl2.Position = UDim2.new(0, 10, 0, 210)
    lbl2.BackgroundTransparency = 1
    lbl2.Text = "AUTO HARVEST"
    lbl2.TextColor3 = Color3.fromRGB(200, 200, 200)
    lbl2.Font = Enum.Font.GothamBold
    lbl2.TextSize = 12
    lbl2.TextXAlignment = Enum.TextXAlignment.Left
    lbl2.Parent = main

    makeToggle(210, HarvestState)
    seedPicker(242, HarvestState)

    -- Status Deep Scan
    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -20, 0, 60)
    status.Position = UDim2.new(0, 10, 1, -70)
    status.BackgroundTransparency = 1
    status.Text = "ItemDB: " .. (GameModules.ItemDB and "OK" or "X") .. " | Net: " .. (GameModules.Net and "OK" or "X")
    status.TextColor3 = Color3.fromRGB(140, 140, 140)
    status.Font = Enum.Font.Gotham
    status.TextSize = 10
    status.TextWrapped = true
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.Parent = main
end

buildUI()
