--[[
  Growblox Auto Plant & Harvest — Mobile Revamp
  - Fix Seed Picker (Multiple UI)
  - New X & Y Coordinate Save System
  - Better Inventory Scanner
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LP = Players.LocalPlayer

-- ============================================================
-- REMOTE DISCOVERY
-- ============================================================
local Remotes = {}
local function scanRoot(root)
    for _, v in ipairs(root:GetDescendants()) do
        if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
            Remotes[v.Name] = v
        end
    end
end
scanRoot(ReplicatedStorage)
if Workspace:FindFirstChild("Remotes") then scanRoot(Workspace.Remotes) end
if Workspace:FindFirstChild("Remote") then scanRoot(Workspace.Remote) end

local function findRemote(...)
    local names = {...}
    for _, n in ipairs(names) do
        for key, r in pairs(Remotes) do
            if key:lower() == n:lower() then return r end
        end
    end
    for key, r in pairs(Remotes) do
        for _, n in ipairs(names) do
            if key:lower():find(n:lower(), 1, true) then return r end
        end
    end
    return nil
end

local PlantRemote   = findRemote("Plant", "PlantSeed", "PlaceSeed", "Place")
local HarvestRemote = findRemote("Harvest", "Collect", "HarvestCrop", "CollectCrop", "Pick")

-- ============================================================
-- INVENTORY SCANNER (Deep Scan buat Growblox)
-- ============================================================
local function getSeedInventory()
    local seeds = {}
    
    local function scan(obj)
        if not obj then return end
        for _, v in ipairs(obj:GetChildren()) do
            local name = v.Name
            local lower = name:lower()
            -- Deteksi nama seed dari nama object atau attribute
            if lower:find("seed") or v:GetAttribute("ItemType") == "Seed" or v:GetAttribute("Type") == "Seed" then
                seeds[name] = (seeds[name] or 0) + 1
            end
            -- Scan ke dalam folder/GUI (karena Growblox suka naruh inventory di UI)
            if v:IsA("Folder") or v:IsA("Frame") or v:IsA("ScrollingFrame") then
                scan(v)
            end
        end
    end

    -- Scan PlayerGui (tempat UI inventory biasanya)
    local pg = LP:FindFirstChild("PlayerGui")
    if pg then scan(pg) end
    
    -- Scan Backpack
    if LP:FindFirstChild("Backpack") then scan(LP.Backpack) end
    
    -- Scan ReplicatedStorage
    scan(ReplicatedStorage)

    return seeds
end

-- ============================================================
-- COORDINATE STATE (X & Y System)
-- ============================================================
local PlantState = { 
    enabled = false, 
    seed = nil, 
    delay = 0.8,
    pointX = nil,
    pointY = nil,
    activePoint = nil -- Titik yang lagi dituju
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

-- ============================================================
-- AUTO PLANT LOGIC (Ujung ke Ujung)
-- ============================================================
local function doPlant()
    if not PlantState.enabled or not PlantState.seed then return end
    local char = LP.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return end
    local hrp = char.HumanoidRootPart

    -- Syarat: X dan Y harus di-set dulu
    if not PlantState.pointX or not PlantState.pointY then return end

    -- Inisialisasi titik aktif pertama kali
    if not PlantState.activePoint then
        PlantState.activePoint = PlantState.pointX
    end

    local currentPos = hrp.Position
    local targetPos = PlantState.activePoint
    local targetVec = Vector3.new(targetPos.X, currentPos.Y, targetPos.Z)

    -- Pindahkan karakter ke titik target (teleport)
    hrp.CFrame = CFrame.new(targetVec)
    task.wait(0.1)

    -- Lakukan plant
    if PlantRemote then
        pcall(function() PlantRemote:FireServer(PlantState.seed, targetVec) end)
    else
        local tool = char:FindFirstChild(PlantState.seed)
        if tool then
            char.Humanoid:EquipTool(tool)
            task.wait(0.1)
        end
    end

    -- Geser posisi buat plant berikutnya (geser 3 studs ke arah X atau Y)
    local diffX = PlantState.pointY.X - PlantState.pointX.X
    local diffZ = PlantState.pointY.Z - PlantState.pointX.Z
    local dir = Vector3.new(diffX, 0, diffZ).Unit
    if dir.Magnitude == 0 then dir = Vector3.new(0,0,1) end
    
    -- Pindah 4 studs ke depan
    local nextPos = PlantState.activePoint + (dir * 4)

    -- Cek apakah udah lewat titik Y
    local distToY = (Vector3.new(nextPos.X, 0, nextPos.Z) - Vector3.new(PlantState.pointY.X, 0, PlantState.pointY.Z)).Magnitude
    if distToY < 4 then
        -- Kalau udah nyampe ujung Y, balik ke X (looping)
        PlantState.activePoint = PlantState.pointX 
    else
        PlantState.activePoint = nextPos
    end
end

-- ============================================================
-- AUTO HARVEST LOGIC
-- ============================================================
local HarvestState = { enabled = false, seed = nil, range = 25 }

local function findCrops(seedName)
    local found = {}
    local seedLow = seedName:lower():gsub("seed", ""):gsub("%s+", "")
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") or obj:IsA("BasePart") then
            local n = obj.Name:lower()
            local match = n:find(seedLow, 1, true) or obj:GetAttribute("SeedName") == seedName
            if match then
                local part = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart")
                if part then
                    local char = LP.Character
                    local hrp = char and char:FindFirstChild("HumanoidRootPart")
                    if hrp and (part.Position - hrp.Position).Magnitude <= HarvestState.range then
                        table.insert(found, part)
                    end
                end
            end
        end
    end
    return found
end

local function doHarvest()
    if not HarvestState.enabled or not HarvestState.seed then return end
    local crops = findCrops(HarvestState.seed)
    for _, crop in ipairs(crops) do
        if HarvestRemote then
            pcall(function() HarvestRemote:FireServer(crop) end)
        else
            local char = LP.Character
            if char and char:FindFirstChild("HumanoidRootPart") then
                char.HumanoidRootPart.CFrame = CFrame.new(crop.Position + Vector3.new(0, 3, 0))
                task.wait(0.1)
            end
        end
        task.wait(0.15)
    end
end

-- ============================================================
-- LOOPS
-- ============================================================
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
-- UI (Mobile Safe & Anti-Spam Popup)
-- ============================================================
local function buildUI()
    local parent = LP:FindFirstChildOfClass("PlayerGui")
    if not parent then return end

    -- Hapus UI lama kalau ada (biar ga dobel pas re-execute)
    local oldUI = parent:FindFirstChild("GrowbloxFarm")
    if oldUI then oldUI:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "GrowbloxFarm"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = parent

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 280, 0, 420) -- Sedikit lebih tinggi buat fitur baru
    main.Position = UDim2.new(0, 10, 0, 60)
    main.BackgroundColor3 = Color3.fromRGB(20, 24, 28)
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = sg
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 34)
    title.BackgroundColor3 = Color3.fromRGB(30, 36, 42)
    title.Text = "Growblox Auto Farm"
    title.TextColor3 = Color3.fromRGB(120, 220, 160)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14
    title.Parent = main
    Instance.new("UICorner", title).CornerRadius = UDim.new(0, 8)

    -- Helper: Button Maker
    local function makeBtn(txt, y, height, color, textCol)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -20, 0, height or 26)
        b.Position = UDim2.new(0, 10, 0, y)
        b.BackgroundColor3 = color or Color3.fromRGB(40, 46, 52)
        b.Text = txt
        b.TextColor3 = textCol or Color3.fromRGB(220, 220, 220)
        b.Font = Enum.Font.Gotham
        b.TextSize = 11
        b.Parent = main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
        return b
    end

    -- Helper: Toggle Maker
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

    -- Helper: Seed Picker (Anti-Spam)
    local activePopup = nil
    local function seedPicker(y, state)
        local b = makeBtn("Seed: (pilih)", y, 28)
        b.MouseButton1Click:Connect(function()
            -- Kalau popup udah ada, hancurkan dulu (anti numpuk)
            if activePopup and activePopup.Parent then
                activePopup:Destroy()
                activePopup = nil
            end

            local popup = Instance.new("Frame")
            popup.Size = UDim2.new(0, 240, 0, 280)
            popup.Position = UDim2.new(0.5, -120, 0.5, -140)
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

            local inv = getSeedInventory()
            local n = 0
            for seed, cnt in pairs(inv) do
                n += 1
                local e = makeBtn(seed .. " (x" .. cnt .. ")", 0, 30)
                e.Parent = sf
                e.Size = UDim2.new(1, 0, 0, 30)
                e.MouseButton1Click:Connect(function()
                    state.seed = seed
                    b.Text = "Seed: " .. seed
                    popup:Destroy()
                    activePopup = nil
                end)
            end
            if n == 0 then
                local emp = Instance.new("TextLabel")
                emp.Size = UDim2.new(1, 0, 0, 30)
                emp.BackgroundTransparency = 1
                emp.Text = "Inventory kosong (Scan gagal)"
                emp.TextColor3 = Color3.fromRGB(220, 100, 100)
                emp.Font = Enum.Font.Gotham
                emp.TextSize = 12
                emp.Parent = sf
            end

            local cl = makeBtn("Tutup", 0, 26, Color3.fromRGB(60, 30, 30))
            cl.Parent = popup
            cl.Position = UDim2.new(0, 8, 1, -32)
            cl.Size = UDim2.new(1, -16, 0, 26)
            cl.MouseButton1Click:Connect(function() 
                popup:Destroy() 
                activePopup = nil
            end)
        end)
        return b
    end

    -- LABELS & ELEMENTS --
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
            btnX.Text = "Titik X Tersimpan!"
            btnX.BackgroundColor3 = Color3.fromRGB(30, 120, 70)
            task.wait(1)
            btnX.Text = "1. Simpan Titik X"
            btnX.BackgroundColor3 = Color3.fromRGB(40, 46, 52)
        end
    end)

    local btnY = makeBtn("2. Simpan Titik Y", 142)
    btnY.MouseButton1Click:Connect(function()
        if setPointY() then
            btnY.Text = "Titik Y Tersimpan!"
            btnY.BackgroundColor3 = Color3.fromRGB(30, 120, 70)
            task.wait(1)
            btnY.Text = "2. Simpan Titik Y"
            btnY.BackgroundColor3 = Color3.fromRGB(40, 46, 52)
        end
    end)

    local btnReset = makeBtn("Reset Titik X & Y", 174, 24, Color3.fromRGB(120, 40, 40), Color3.fromRGB(255, 200, 200))
    btnReset.MouseButton1Click:Connect(function()
        resetPoints()
        btnReset.Text = "Koordinat Direset!"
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

    -- Status Remote
    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -20, 0, 60)
    status.Position = UDim2.new(0, 10, 1, -70)
    status.BackgroundTransparency = 1
    status.Text = "Plant remote: " .. tostring(PlantRemote and PlantRemote.Name or "TIDAK KETEMU") .. "\nHarvest remote: " .. tostring(HarvestRemote and HarvestRemote.Name or "TIDAK KETEMU")
    status.TextColor3 = Color3.fromRGB(140, 140, 140)
    status.Font = Enum.Font.Gotham
    status.TextSize = 10
    status.TextWrapped = true
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.Parent = main
end

buildUI()
