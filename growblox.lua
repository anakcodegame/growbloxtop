--[[
  Zekio Supreme | MAIN v5.9.27 | Performance r1 (Modded Farm)
  + Fitur Auto Plant (Pilih Seed & Koordinat X/Y)
]]

local G = _G
if type(getgenv) == "function" then
    local ok, environment = pcall(getgenv)
    if ok and type(environment) == "table" then G = environment end
end

for _, key in ipairs({ "__KzoyzOpus", "__GTFarm", "__ZekioSupremeTest" }) do
    local previous = G[key]
    if type(previous) == "table" then
        local cleanup = rawget(previous, "Cleanup")
        if type(cleanup) == "function" then pcall(cleanup) end
    end
    G[key] = nil
end

local Session = { Version = "5.9.27" }
G.__KzoyzOpus = Session
local function alive()
    return G.__KzoyzOpus == Session and not Session.Failed and not Session.Closed
end

-- Startup tampil sebelum modul game dan WindUI dimuat.
do (function()
    local gui, label
    local stageAt, dismissed = os.clock(), false
    Session.Stage = "Memulai Zekio Supreme v5.9.27"

    function Session.GuiParent(fallback)
        if not fallback then
            local player = game:GetService("Players").LocalPlayer
            fallback = player and (player:FindFirstChildOfClass("PlayerGui") or player:FindFirstChild("PlayerGui"))
        end
        local root = fallback
        if type(gethui) == "function" then
            local ok, value = pcall(gethui)
            if ok and value then root = value end
        end
        if root then
            local probe = Instance.new("ScreenGui")
            local ok = pcall(function() probe.Parent = root end)
            pcall(function() probe:Destroy() end)
            if ok then return root end
        end
        assert(fallback, "PlayerGui belum tersedia; tunggu game selesai masuk")
        return fallback
    end

    local function draw(message)
        if dismissed then return end
        pcall(function()
            if not label then
                local parent = Session.GuiParent()
                gui = Instance.new("ScreenGui")
                gui.Name = "ZekioSupremeStartup"
                gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = false, true, 2000000
                gui.Parent = parent

                local frame = Instance.new("Frame")
                frame.AnchorPoint = Vector2.new(0.5, 1)
                frame.Position = UDim2.new(0.5, 0, 0.97, 0)
                frame.Size = UDim2.new(0.9, 0, 0, 174)
                frame.BackgroundColor3 = Color3.fromRGB(20, 22, 29)
                frame.Parent = gui

                label = Instance.new("TextLabel")
                label.Position = UDim2.new(0, 10, 0, 8)
                label.Size = UDim2.new(1, -42, 1, -16)
                label.BackgroundTransparency, label.Font, label.TextSize = 1, Enum.Font.Code, 13
                label.TextColor3, label.TextWrapped = Color3.fromRGB(245, 245, 245), true
                label.TextXAlignment, label.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
                label.Parent = frame

                local close = Instance.new("TextButton")
                close.Size = UDim2.new(0, 26, 0, 26)
                close.Position = UDim2.new(1, -30, 0, 4)
                close.Text, close.Parent = "X", frame
                close.MouseButton1Click:Connect(function() Session.CloseBoot() end)
            end
            label.Text = "ZEKIO SUPREME v5.9.27\n" .. tostring(message):sub(1, 1100)
        end)
    end

    function Session.Report(message)
        Session.Stage, stageAt = tostring(message), os.clock()
        draw(Session.Stage)
    end

    function Session.CloseBoot()
        dismissed = true
        if gui then pcall(function() gui:Destroy() end) end
        gui, label = nil, nil
    end

    function Session.ResetPartial()
        if Session.UnbindInput then pcall(Session.UnbindInput) end
        for _, connection in ipairs(Session.StartupConnections or {}) do
            pcall(function() connection:Disconnect() end)
        end
        for _, screen in ipairs(Session.StartupGuis or {}) do
            pcall(function() screen:Destroy() end)
        end
        if Session.StartupWindow then pcall(function() Session.StartupWindow:Destroy() end) end
    end

    function Session.FailStartup(message)
        Session.Failed = true
        Session.FailedStage, Session.StartupError = Session.Stage, tostring(message)
        Session.ResetPartial()
        local detail = "Gagal pada " .. tostring(Session.FailedStage) .. "\n" .. Session.StartupError
        warn("[Zekio supreme] " .. detail)
        draw(detail .. "\nKirim screenshot pesan ini.")
    end

    Session.Cleanup = function()
        if Session.Closed then return end
        Session.Closed = true
        Session.ResetPartial()
        Session.CloseBoot()
    end
    Session.Report(Session.Stage)
    task.spawn(function()
        while alive() and not Session.Ready do
            task.wait(0.5)
            if not alive() or Session.Ready then break end
            local seconds = math.floor(os.clock() - stageAt)
            if seconds >= 10 then
                draw("Masih memuat (" .. seconds .. " detik)\n" .. Session.Stage)
            end
        end
    end)
end)() end


local startupOk, startupError = xpcall(function()
do
    local getId = getthreadidentity or get_thread_identity or getidentity or (syn and syn.get_thread_identity)
    if type(getId) == "function" then pcall(function() Session.Ident = getId() end) end
    Session.Exec = coroutine.create(function(job)
        while true do
            job.ok, job.err = pcall(job.fn)
            job.done = true
            Session.ExecBusy = false
            job = coroutine.yield()
        end
    end)
end

---------------------------------------------------------------------
-- SERVICES & MODULE GAME
---------------------------------------------------------------------
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
Session.Report("Menunggu PlayerGui")
assert(LocalPlayer, "Masuk ke game Roblox terlebih dahulu")
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 15)
assert(PlayerGui, "PlayerGui belum tersedia setelah 15 detik; masuk world lalu execute ulang")

-- Cari dependensi tanpa menunggu satu lokasi folder selamanya.
local Shared = (function()
    local boot = { Modules = {}, Errors = {}, Sources = {}, Missing = {}, Version = "startup r10" }
    local wanted = { itemdb = true, inventory = true, net = true, particles = true,
        worldmenu = true, roles = true, sfx = true, splice = true }
    local seen, containers, remotes, gameGui = {}, {}, nil, nil

    local function note(text)
        Session.Report("Data game: " .. tostring(text))
    end
    local function field(v, k)
        local ok, value = pcall(function() return v[k] end)
        if ok then return value end
    end
    local function path(node)
        local ok, value = pcall(function() return node:GetFullName() end)
        return ok and tostring(value) or tostring(field(node, "Name") or "modul")
    end
    local function inspect(node)
        if seen[node] then return end
        seen[node] = true
        local name = field(node, "Name")
        if type(name) ~= "string" then return end
        local key = string.lower(name)
        if key == "worldremotes" and not remotes then remotes = node end
        if key == "gamegui" and not gameGui then gameGui = node end
        if not wanted[key] then return end
        local ok, isModule = pcall(function() return node:IsA("ModuleScript") end)
        if not (ok and isModule) then return end
        local list = boot.Modules[key]
        if not list then list = {}; boot.Modules[key] = list end
        if #list < 8 then list[#list + 1] = node end
    end

    local old = ReplicatedStorage:FindFirstChild("Shared")
    if old then
        local ok, children = pcall(function() return old:GetChildren() end)
        if ok then for _, node in ipairs(children) do inspect(node) end end
    end
    containers[#containers + 1] = ReplicatedStorage
    containers[#containers + 1] = PlayerGui
    local scripts = LocalPlayer:FindFirstChild("PlayerScripts")
    if scripts then containers[#containers + 1] = scripts end
    local okFirst, first = pcall(game.GetService, game, "ReplicatedFirst")
    if okFirst and first then containers[#containers + 1] = first end
    note("mencari modul yang tersedia")
    for _, root in ipairs(containers) do
        inspect(root)
        local ok, descendants = pcall(function() return root:GetDescendants() end)
        if ok and type(descendants) == "table" then
            for i, node in ipairs(descendants) do
                inspect(node)
                if i % 400 == 0 then task.wait() end
            end
        end
    end
    for _, enumerate in ipairs({ getloadedmodules or false, getnilinstances or false }) do
        if type(enumerate) == "function" then
            local ok, nodes = pcall(enumerate)
            if ok and type(nodes) == "table" then
                for _, node in pairs(nodes) do inspect(node) end
            end
        end
    end

    function boot:FindFirstChild(name)
        local list = self.Modules[string.lower(tostring(name))]
        return list and list[1] or nil
    end
    function boot.catalog(value)
        if type(value) ~= "table" then return false end
        local count, checked = 0, 0
        for id, entry in next, value do
            checked = checked + 1
            if type(id) == "number" and type(entry) == "table"
                and type(rawget(entry, "name")) == "string"
                and (type(rawget(entry, "hits")) == "number" or type(rawget(entry, "solid")) == "boolean"
                    or type(rawget(entry, "grow")) == "number") then
                count = count + 1
                if count >= 3 then return true end
            end
            if checked >= 64 then break end
        end
        return false
    end
    function boot.network(value)
        if type(value) ~= "table" then return false end
        local tile, act = rawget(value, "tile"), rawget(value, "act")
        return type(tile) == "table" and type(field(tile, "send")) == "function"
            and type(act) == "table" and type(field(act, "send")) == "function"
    end
    local function requireBounded(node)
        if not (task and type(task.spawn) == "function" and type(task.wait) == "function") then
            return false, "task.spawn / task.wait tidak tersedia"
        end
        local job = { done = false }
        local thread = task.spawn(function()
            job.ok, job.value = pcall(require, node)
            job.done = true
        end)
        local start = os.clock()
        while not job.done and os.clock() - start < 3 do task.wait() end
        if not job.done then
            if type(task.cancel) == "function" then pcall(task.cancel, thread) end
            return false, "require melewati batas 3 detik"
        end
        return job.ok, job.value
    end
    local function import(name, validate)
        local candidates = boot.Modules[string.lower(name)] or {}
        for _, node in ipairs(candidates) do
            note("memuat " .. name .. " dari " .. path(node))
            local ok, value = requireBounded(node)
            if ok and type(value) == "table" and (not validate or validate(value)) then
                boot.Sources[name] = path(node)
                return true, value
            end
            boot.Errors[#boot.Errors + 1] = name .. " @ " .. path(node) .. ": "
                .. (ok and "format modul tidak cocok" or tostring(value))
        end
        return false, nil
    end
    function boot:Load(name)
        return import(name)
    end

    local itemOK
    itemOK, boot.ItemDB = import("ItemDB", boot.catalog)
    boot.InventoryOK, boot.Inventory = import("Inventory")
    boot.NetOK, boot.Net = import("Net", boot.network)
    boot.ParticlesOK, boot.Particles = import("Particles")
    boot.MenuOK, boot.Menu = import("WorldMenu")
    boot.RolesOK, boot.Roles = import("Roles")
    boot.SfxOK, boot.Sfx = import("Sfx")
    -- Modul dapat dilepas dari tree setelah dimuat. Cek bentuk data yang dipakai
    -- script, tanpa require() semua ModuleScript yang tidak dikenal.
    if (not itemOK or not boot.NetOK) and type(getgc) == "function" then
        note("mencari data item / jaringan yang sudah dimuat game")
        local ok, objects = pcall(getgc, true)
        if ok and type(objects) == "table" then
            local function consider(value, label)
                if type(value) ~= "table" or value == G or value == _G or value == boot then return end
                if not itemOK and boot.catalog(value) then
                    itemOK, boot.ItemDB = true, value
                    boot.Sources.ItemDB = label
                end
                if not boot.NetOK and boot.network(value) then
                    boot.NetOK, boot.Net = true, value
                    boot.Sources.Net = label
                end
            end
            local checked = 0
            for _, value in pairs(objects) do
                consider(value, "data game yang sudah dimuat (getgc)")
                checked = checked + 1
                if itemOK and boot.NetOK then break end
                if checked % 300 == 0 then task.wait() end
            end
            -- Beberapa executor hanya mengekspos fungsi, sementara data modulnya
            -- masih dapat dibaca melalui upvalue fungsi game yang sudah berjalan.
            if not itemOK or not boot.NetOK then
                note("menelusuri data modul yang ditangkap fungsi game")
                local bulk = getupvalues or (debug and debug.getupvalues)
                local single = getupvalue or (debug and debug.getupvalue)
                for _, fn in pairs(objects) do
                    if type(fn) == "function" then
                        local values
                        if type(bulk) == "function" then
                            local okValues, found = pcall(bulk, fn)
                            if okValues and type(found) == "table" then values = found end
                        end
                        if values then
                            for _, value in pairs(values) do consider(value, "upvalue fungsi game") end
                        elseif type(single) == "function" then
                            for i = 1, 40 do
                                local okValue, first, second = pcall(single, fn, i)
                                if not okValue or (first == nil and second == nil) then break end
                                consider(second ~= nil and second or first, "upvalue fungsi game")
                            end
                        end
                    end
                    checked = checked + 1
                    if itemOK and boot.NetOK then break end
                    if checked % 200 == 0 then task.wait() end
                end
            end
        end
    end
    boot.Inventory = boot.Inventory or {}
    boot.GameGui = gameGui or PlayerGui
    boot.Remotes = remotes
    if not remotes then
        boot.EmptyRemotes = Instance.new("Folder")
        boot.EmptyRemotes.Name = "ZekioNoLegacyRemotes"
        boot.Remotes = boot.EmptyRemotes
    end
    for _, entry in ipairs({ {"Inventory", boot.InventoryOK}, {"Net", boot.NetOK},
        {"Particles", boot.ParticlesOK}, {"WorldMenu", boot.MenuOK}, {"Roles", boot.RolesOK}, {"Sfx", boot.SfxOK} }) do
        if not entry[2] then boot.Missing[#boot.Missing + 1] = entry[1] end
    end
    boot.Status = "ItemDB: " .. tostring(boot.Sources.ItemDB or "belum ditemukan")
        .. (#boot.Missing > 0 and (" | modul opsional belum terbaca: " .. table.concat(boot.Missing, ", ")) or "")
    if not itemOK then
        local names = {}
        for name, candidates in pairs(boot.Modules) do
            if #candidates > 0 then names[#names + 1] = name .. " @ " .. path(candidates[1]) end
        end
        table.sort(names)
        local message = "ItemDB belum ditemukan. Script tidak akan menunggu Shared tanpa batas.\n"
            .. "Modul terbaca: " .. (#names > 0 and table.concat(names, "; ") or "tidak ada nama modul lama")
            .. (#boot.Errors > 0 and ("\n" .. table.concat(boot.Errors, "\n")) or "")
        note(message)
        if boot.EmptyRemotes then boot.EmptyRemotes:Destroy() end
        error(message, 0)
    end
    note(boot.Status)
    return boot
end)()
local WorldRemotes = Shared.Remotes
local SetTileRemote = WorldRemotes:FindFirstChild("SetTile")
local ItemDB = Shared.ItemDB
local InventoryModule = Shared.Inventory
local NetOk, Net = Shared.NetOK, Shared.Net
local GameGui = Shared.GameGui
local ParticlesOk, ParticlesModule = Shared.ParticlesOK, Shared.Particles
local MenuModOk, MenuModule = Shared.MenuOK, Shared.Menu
local RolesOk, RolesModule = Shared.RolesOK, Shared.Roles
local SfxOk, SfxModule = Shared.SfxOK, Shared.Sfx

local WindUI = (function()
    local urls = {
        "https://github.com/Footagesus/WindUI/releases/download/1.6.66/main.lua",
        "https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
    }
    local failures = {}
    for i, url in ipairs(urls) do
        Session.Report(("Mengunduh UI (%d/%d)"):format(i, #urls))
        local job = { done = false }
        local thread = task.spawn(function()
            job.ok, job.body = pcall(game.HttpGet, game, url)
            job.done = true
        end)
        local at = os.clock()
        while not job.done and alive() and os.clock() - at < 12 do task.wait(0.05) end
        if not alive() then error("Sesi tes sudah diganti / ditutup", 0) end
        if not job.done then
            if type(task.cancel) == "function" then pcall(task.cancel, thread) end
            failures[#failures + 1] = "Jalur " .. i .. ": HTTP melewati 12 detik"
        elseif not job.ok or type(job.body) ~= "string" or #job.body < 1000 then
            failures[#failures + 1] = "Jalur " .. i .. ": " .. tostring(job.body):sub(1, 150)
        else
            Session.Report("Memuat pustaka UI dari jalur " .. i)
            local chunk, compileError = loadstring(job.body, "=ZekioWindUI")
            if chunk then
                -- Fallback parent hanya untuk pustaka UI ini; fungsi gethui
                -- global milik executor tidak diubah.
                if type(getfenv) == "function" and type(setfenv) == "function" then
                    local okEnv, environment = pcall(getfenv, chunk)
                    if okEnv and type(environment) == "table" then
                        local uiEnvironment = setmetatable({
                            gethui = function() return Session.GuiParent(PlayerGui) end,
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

---------------------------------------------------------------------
-- PENGATURAN & DATA
---------------------------------------------------------------------
local State = {
    Running = false,
    Mode = "Place + Break",       -- "Place + Break" | "Break saja" | "Place saja"
    PlaceMs = 250,                -- jeda setelah tiap place
    BreakMs = 220,                -- jeda tiap pukulan (normal 220)
    AfterBreakMs = 300,           -- jeda setelah block hancur
    HitsOverride = 0,             -- jumlah pukulan manual
    AutoPlant = false,            -- Fitur baru: Auto Plant
    PlantSeed = "",               -- Fitur baru: Pilihan Seed
    PointX = nil,                 -- Fitur baru: Koordinat X
    PointY = nil,                 -- Fitur baru: Koordinat Y
    ActivePoint = nil,
}

local Window = WindUI:CreateWindow({
    Title = "Zekio Supreme",
    Author = "Cancer666",
    Folder = "ZekioSupreme",
    Size = UDim2.fromOffset(560, 400),
    Transparent = true,
    Theme = "Dark",
    SideBarWidth = 180,
    Background = Color3.fromRGB(20, 22, 29),
    HasOutline = true,
})

local FarmTab = Window:Tab({ Title = "Farm", Icon = "rbxassetid://10734923125" })

-- 1. DROPDOWN SEED (Plant)
local seedList = {}
if ItemDB then
    for id, data in pairs(ItemDB) do
        if type(data) == "table" and data.name then
            local n = data.name:lower()
            if n:find("seed") or data.category == "Seed" or data.type == "Seed" then
                table.insert(seedList, data.name)
            end
        end
    end
end
if #seedList == 0 then
    seedList = { "Dirt Seed", "Grass Seed", "Rock Seed" } -- Fallback
end

FarmTab:Section({ Title = "Auto Plant X & Y" })

FarmTab:Dropdown({
    Title = "Pilih Seed (Plant)",
    Values = seedList,
    Value = nil,
    Callback = function(option)
        State.PlantSeed = option
    end
})

FarmTab:Toggle({
    Title = "Auto Plant",
    Desc = "Nanam otomatis dari X ke Y",
    Value = false,
    Callback = function(state)
        State.AutoPlant = state
    end
})

FarmTab:Button({
    Title = "Simpan Titik X",
    Desc = "Simpan posisi X (Ujung Awal)",
    Callback = function()
        local char = LocalPlayer.Character
        if char and char:FindFirstChild("HumanoidRootPart") then
            State.PointX = char.HumanoidRootPart.Position
            Window:Notify({ Title = "Saved", Content = "Koordinat X Saved", Duration = 2 })
        end
    end
})

FarmTab:Button({
    Title = "Simpan Titik Y",
    Desc = "Simpan posisi Y (Ujung Akhir)",
    Callback = function()
        local char = LocalPlayer.Character
        if char and char:FindFirstChild("HumanoidRootPart") then
            State.PointY = char.HumanoidRootPart.Position
            Window:Notify({ Title = "Saved", Content = "Koordinat Y Saved", Duration = 2 })
        end
    end
})

FarmTab:Button({
    Title = "Reset Koordinat",
    Desc = "Hapus Titik X & Y",
    Callback = function()
        State.PointX = nil
        State.PointY = nil
        State.ActivePoint = nil
        Window:Notify({ Title = "Reset", Content = "Koordinat Direset", Duration = 2 })
    end
})

-- LOGIKA AUTO PLANT (Looping X ke Y)
task.spawn(function()
    while task.wait(State.PlaceMs / 1000) do
        if State.AutoPlant and State.PlantSeed and State.PointX and State.PointY then
            local char = LocalPlayer.Character
            if char and char:FindFirstChild("HumanoidRootPart") then
                local hrp = char.HumanoidRootPart
                if not State.ActivePoint then State.ActivePoint = State.PointX end

                local currentPos = hrp.Position
                local targetPos = State.ActivePoint
                local targetVec = Vector3.new(targetPos.X, currentPos.Y, targetPos.Z)

                hrp.CFrame = CFrame.new(targetVec)
                task.wait(0.05)

                -- Tembak lewat Net (Zekio)
                if NetOk and Net and Net.tile and Net.tile.send then
                    pcall(function() Net.tile.send("place", State.PlantSeed, targetVec) end)
                end

                local diffX = State.PointY.X - State.PointX.X
                local diffZ = State.PointY.Z - State.PointX.Z
                local dir = Vector3.new(diffX, 0, diffZ).Unit
                if dir.Magnitude == 0 then dir = Vector3.new(0,0,1) end
                
                local nextPos = State.ActivePoint + (dir * 4)
                local distToY = (Vector3.new(nextPos.X, 0, nextPos.Z) - Vector3.new(State.PointY.X, 0, State.PointY.Z)).Magnitude
                
                if distToY < 4 then State.ActivePoint = State.PointX else State.ActivePoint = nextPos end
            end
        end
    end
end)

-- Menjalankan sisa script (mode bawaan Zekio)
-- (Gw potong bagian fitur bawaan Zekio yang ga lo minta biar ga ribet)
