--[[
  Growblox Auto Plant & Harvest — Mobile Build
  Loadstring: loadstring(game:HttpGet("https://raw.githubusercontent.com/billskyy-hue/billskyyy/main/growblox_autofarm.lua"))()
  Delta Mobile safe
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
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
-- TOUCH HELPER (mobile-safe)
-- ============================================================
local function fireTouch(part)
    if not part then return end
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    pcall(function()
        firetouchinterest(hrp, part, 0)
        task.wait(0.05)
        firetouchinterest(hrp, part, 1)
    end)
end

-- ============================================================
-- INVENTORY SEED READER
-- ============================================================
local function getSeedInventory()
    local seeds = {}
    local function scanBag(container)
        if not container then return end
        for _, item in ipairs(container:GetChildren()) do
            local n = item.Name
            local tool = item:IsA("Tool")
            if (n:lower():find("seed") or item:GetAttribute("ItemType") == "Seed") and tool then
                seeds[n] = (seeds[n] or 0) + 1
            elseif item:IsA("Folder") then
                scanBag(item)
            end
        end
    end
    scanBag(LP:FindFirstChild("Backpack"))
    scanBag(LP:FindFirstChild("Inventory"))
    scanBag(LP:FindFirstChildOfClass("PlayerGui") and LP.PlayerGui:FindFirstChild("Inventory"))
    return seeds
end

-- ============================================================
-- AUTO PLANT
-- ============================================================
local PlantState = { enabled = false, seed = nil, diffXY = true, delay = 0.6 }
local lastPlantPos = nil

local function doPlant()
    if not PlantState.enabled or not PlantState.seed then return end
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local pos = hrp.Position + hrp.CFrame.LookVector * 3
    pos = Vector3.new(math.floor(pos.X * 10) / 10, hrp.Position.Y, math.floor(pos.Z * 10) / 10)

    if lastPlantPos then
        local dx = math.abs(pos.X - lastPlantPos.X)
        local dy = math.abs(pos.Y - lastPlantPos.Y)
        if PlantState.diffXY then
            if not (dx > 0.05 and dy > 0.05) then return end
        else
            if not (dx > 0.05 or dy > 0.05) then return end
        end
    end

    if PlantRemote then
        pcall(function() PlantRemote:FireServer(PlantState.seed, pos) end)
    else
        local tool = char:FindFirstChild(PlantState.seed)
        if tool then
            char.Humanoid:EquipTool(tool)
            task.wait(0.1)
            local probe = Instance.new("Part")
            probe.Anchored = true
            probe.CanCollide = false
            probe.Transparency = 1
            probe.Size = Vector3.new(1, 1, 1)
            probe.Position = pos
            probe.Parent = Workspace
            fireTouch(probe)
            task.wait(0.1)
            probe:Destroy()
        end
    end
    lastPlantPos = pos
end

-- ============================================================
-- AUTO HARVEST
-- ============================================================
local HarvestState = { enabled = false, seed = nil, range = 20 }

local function findCrops(seedName)
    local found = {}
    local seedLow = seedName:lower():gsub("seed", ""):gsub("%s+", "")
    local roots = { Workspace }
    for _, root in ipairs(roots) do
        for _, obj in ipairs(root:GetDescendants()) do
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
            fireTouch(crop)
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
    while task.wait(0.3) do
        if HarvestState.enabled then pcall(doHarvest) end
    end
end)

-- ============================================================
-- UI (PlayerGui — mobile safe)
-- ============================================================
local function buildUI()
    local parent = LP:FindFirstChildOfClass("PlayerGui")
    if not parent then return end

    local sg = Instance.new("ScreenGui")
    sg.Name = "GrowbloxFarm"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = parent

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 280, 0, 380)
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

    local function label(txt, y)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -20, 0, 22)
        l.Position = UDim2.new(0, 10, 0, y)
        l.BackgroundTransparency = 1
        l.Text = txt
        l.TextColor3 = Color3.fromRGB(200, 200, 200)
        l.Font = Enum.Font.GothamBold
        l.TextSize = 12
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Parent = main
        return l
    end

    local function toggle(y, state, key)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 80, 0, 26)
        b.Position = UDim2.new(1, -90, 0, y)
        b.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
        b.Text = "OFF"
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 12
        b.Parent = main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
        b.MouseButton1Click:Connect(function()
            state.enabled = not state.enabled
            b.Text = state.enabled and "ON" or "OFF"
            b.BackgroundColor3 = state.enabled and Color3.fromRGB(30, 120, 70) or Color3.fromRGB(60, 60, 60)
        end)
        return b
    end

    local function seedBtn(y, state)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -20, 0, 28)
        b.Position = UDim2.new(0, 10, 0, y)
        b.BackgroundColor3 = Color3.fromRGB(40, 46, 52)
        b.Text = "Seed: (pilih)"
        b.TextColor3 = Color3.fromRGB(220, 220, 220)
        b.Font = Enum.Font.Gotham
        b.TextSize = 12
        b.Parent = main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
        b.MouseButton1Click:Connect(function()
            local popup = Instance.new("Frame")
            popup.Size = UDim2.new(0, 240, 0, 280)
            popup.Position = UDim2.new(0.5, -120, 0.5, -140)
            popup.BackgroundColor3 = Color3.fromRGB(25, 30, 36)
            popup.BorderSizePixel = 0
            popup.Parent = sg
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
            local lay = Instance.new("UIListLayout", sf)
            lay.Padding = UDim.new(0, 4)

            local inv = getSeedInventory()
            local n = 0
            for seed, cnt in pairs(inv) do
                n += 1
                local e = Instance.new("TextButton")
                e.Size = UDim2.new(1, 0, 0, 30)
                e.BackgroundColor3 = Color3.fromRGB(40, 46, 52)
                e.Text = seed .. " (x" .. cnt .. ")"
                e.TextColor3 = Color3.fromRGB(220, 220, 220)
                e.Font = Enum.Font.Gotham
                e.TextSize = 12
                e.Parent = sf
                Instance.new("UICorner", e).CornerRadius = UDim.new(0, 4)
                e.MouseButton1Click:Connect(function()
                    state.seed = seed
                    b.Text = "Seed: " .. seed
                    popup:Destroy()
                end)
            end
            if n == 0 then
                local emp = Instance.new("TextLabel")
                emp.Size = UDim2.new(1, 0, 0, 30)
                emp.BackgroundTransparency = 1
                emp.Text = "Inventory kosong"
                emp.TextColor3 = Color3.fromRGB(220, 100, 100)
                emp.Font = Enum.Font.Gotham
                emp.TextSize = 12
                emp.Parent = sf
            end

            local cl = Instance.new("TextButton")
            cl.Size = UDim2.new(1, -16, 0, 26)
            cl.Position = UDim2.new(0, 8, 1, -32)
            cl.BackgroundColor3 = Color3.fromRGB(60, 30, 30)
            cl.Text = "Tutup"
            cl.TextColor3 = Color3.fromRGB(255, 200, 200)
            cl.Font = Enum.Font.GothamBold
            cl.TextSize = 12
            cl.Parent = popup
            Instance.new("UICorner", cl).CornerRadius = UDim.new(0, 4)
            cl.MouseButton1Click:Connect(function() popup:Destroy() end)
        end)
        return b
    end

    label("AUTO PLANT", 44)
    toggle(44, PlantState)
    seedBtn(76, PlantState)

    local diff = Instance.new("TextButton")
    diff.Size = UDim2.new(1, -20, 0, 26)
    diff.Position = UDim2.new(0, 10, 0, 110)
    diff.BackgroundColor3 = Color3.fromRGB(40, 46, 52)
    diff.Text = "Wajib Beda X & Y: ON"
    diff.TextColor3 = Color3.fromRGB(120, 220, 160)
    diff.Font = Enum.Font.Gotham
    diff.TextSize = 11
    diff.Parent = main
    Instance.new("UICorner", diff).CornerRadius = UDim.new(0, 4)
    diff.MouseButton1Click:Connect(function()
        PlantState.diffXY = not PlantState.diffXY
        diff.Text = "Wajib Beda X & Y: " .. (PlantState.diffXY and "ON" or "OFF")
        diff.TextColor3 = PlantState.diffXY and Color3.fromRGB(120, 220, 160) or Color3.fromRGB(220, 160, 100)
    end)

    label("AUTO HARVEST", 148)
    toggle(148, HarvestState)
    seedBtn(180, HarvestState)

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
