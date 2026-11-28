--[[
  Growblox Auto Farm — Clean UI & Notifications
  - UI proporsional & modern
  - Notifikasi koordinat tersimpan
  - True Deep-Scan (ItemDB & Net)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui", 15)

-- ============================================================
-- 1. DEEP SCANNER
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

task.spawn(function()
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
end)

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

-- ============================================================
-- 2. INVENTORY READER
-- ============================================================
local function getSeedList()
    local seeds = {}
    if GameModules.ItemDB then
        for id, data in pairs(GameModules.ItemDB) do
            if type(data) == "table" and data.name then
                if data.type == "Seed" or data.category == "Plant" or data.name:lower():find("seed") then
                    seeds[data.name] = 1
                end
            end
        end
    end
    if next(seeds) == nil then seeds = { ["Seed"] = 1 } end
    return seeds
end

-- ============================================================
-- 3. LOGIC & STATE
-- ============================================================
local PlantState = { enabled = false, seed = nil, delay = 0.8, pointX = nil, pointY = nil, activePoint = nil }
local HarvestState = { enabled = false, seed = nil, range = 25 }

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
    else
        local vim = game:GetService("VirtualInputManager")
        vim:SendMouseButtonEvent(0, 0, 0, true, game, 1) 
        vim:SendMouseButtonEvent(0, 0, 0, false, game, 1)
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

task.spawn(function()
    while task.wait(PlantState.delay) do if PlantState.enabled then pcall(doPlant) end end
end)
task.spawn(function()
    while task.wait(0.5) do if HarvestState.enabled then pcall(doHarvest) end end
end)

-- ============================================================
-- 4. CLEAN UI & NOTIFICATIONS
-- ============================================================
local function buildUI()
    local oldUI = PlayerGui:FindFirstChild("GrowbloxFarm")
    if oldUI then oldUI:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "GrowbloxFarm"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 999
    sg.Parent = PlayerGui

    -- NOTIFICATION SYSTEM
    local notifFrame = Instance.new("Frame")
    notifFrame.Size = UDim2.new(0, 200, 0, 40)
    notifFrame.Position = UDim2.new(0.5, -100, 0.1, 0)
    notifFrame.BackgroundColor3 = Color3.fromRGB(30, 120, 70)
    notifFrame.BackgroundTransparency = 1
    notifFrame.Visible = false
    notifFrame.Parent = sg
    Instance.new("UICorner", notifFrame).CornerRadius = UDim.new(0, 6)
    
    local notifText = Instance.new("TextLabel")
    notifText.Size = UDim2.new(1, 0, 1, 0)
    notifText.BackgroundTransparency = 1
    notifText.TextColor3 = Color3.fromRGB(255, 255, 255)
    notifText.Font = Enum.Font.GothamBold
    notifText.TextSize = 14
    notifText.TextTransparency = 1
    notifText.Parent = notifFrame

    local function showNotif(text)
        notifText.Text = text
        notifFrame.Visible = true
        notifFrame.Position = UDim2.new(0.5, -100, 0.1, 0)
        notifFrame.BackgroundTransparency = 1
        notifText.TextTransparency = 1
        
        TweenService:Create(notifFrame, TweenInfo.new(0.3), {BackgroundTransparency = 0.1, Position = UDim2.new(0.5, -100, 0.15, 0)}):Play()
        TweenService:Create(notifText, TweenInfo.new(0.3), {TextTransparency = 0}):Play()
        
        task.delay(2, function()
            TweenService:Create(notifFrame, TweenInfo.new(0.3), {BackgroundTransparency = 1, Position = UDim2.new(0.5, -100, 0.1, 0)}):Play()
            TweenService:Create(notifText, TweenInfo.new(0.3), {TextTransparency = 1}):Play()
            task.wait(0.3)
            notifFrame.Visible = false
        end)
    end

    -- MAIN WINDOW (Proporsional)
    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 320, 0, 480) -- Lebih lebar dan tinggi
    main.Position = UDim2.new(0, 20, 0.5, -240)
    main.BackgroundColor3 = Color3.fromRGB(25, 28, 33)
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = sg
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
    
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(50, 60, 70)
    stroke.Thickness = 1.5
    stroke.Parent = main

    -- HEADER
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 50)
    header.BackgroundColor3 = Color3.fromRGB(30, 35, 42)
    header.BorderSizePixel = 0
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -60, 1, 0)
    title.Position = UDim2.new(0, 20, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "Growblox Auto Farm"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 16
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    -- MINIMIZE BUTTON
    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 30, 0, 30)
    closeBtn.Position = UDim2.new(1, -40, 0, 10)
    closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    closeBtn.Text = "-"
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 20
    closeBtn.Parent = header
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

    -- FLOATING ICON
    local iconBtn = Instance.new("TextButton")
    iconBtn.Size = UDim2.new(0, 50, 0, 50)
    iconBtn.Position = UDim2.new(0, 20, 0.5, -240)
    iconBtn.BackgroundColor3 = Color3.fromRGB(40, 46, 52)
    iconBtn.Text = "🌱"
    iconBtn.TextSize = 24
    iconBtn.Font = Enum.Font.GothamBold
    iconBtn.Visible = false
    iconBtn.Active = true
    iconBtn.Draggable = true
    iconBtn.Parent = sg
    Instance.new("UICorner", iconBtn).CornerRadius = UDim.new(1, 0)
    
    local iconStroke = Instance.new("UIStroke")
    iconStroke.Color = Color3.fromRGB(50, 60, 70)
    iconStroke.Thickness = 1.5
    iconStroke.Parent = iconBtn

    closeBtn.MouseButton1Click:Connect(function()
        main.Visible = false
        iconBtn.Visible = true
    end)
    iconBtn.MouseButton1Click:Connect(function()
        main.Visible = true
        iconBtn.Visible = false
    end)

    -- HELPER FUNCTION
    local function makeBtn(txt, y, h, pFrame)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -40, 0, h or 30)
        b.Position = UDim2.new(0, 20, 0, y)
        b.BackgroundColor3 = Color3.fromRGB(45, 52, 60)
        b.Text = txt
        b.TextColor3 = Color3.fromRGB(220, 220, 220)
        b.Font = Enum.Font.Gotham
        b.TextSize = 12
        b.Parent = pFrame or main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end

    -- AUTO PLANT SECTION
    local lbl1 = Instance.new("TextLabel")
    lbl1.Size = UDim2.new(1, -40, 0, 24)
    lbl1.Position = UDim2.new(0, 20, 0, 65)
    lbl1.BackgroundTransparency = 1
    lbl1.Text = "AUTO PLANT"
    lbl1.TextColor3 = Color3.fromRGB(150, 200, 255)
    lbl1.Font = Enum.Font.GothamBold
    lbl1.TextSize = 12
    lbl1.TextXAlignment = Enum.TextXAlignment.Left
    lbl1.Parent = main

    local togglePlant = makeBtn("OFF", 65, 28)
    togglePlant.Size = UDim2.new(0, 70, 0, 28)
    togglePlant.Position = UDim2.new(1, -90, 0, 65)
    togglePlant.Font = Enum.Font.GothamBold
    togglePlant.MouseButton1Click:Connect(function()
        PlantState.enabled = not PlantState.enabled
        togglePlant.Text = PlantState.enabled and "ON" or "OFF"
        togglePlant.BackgroundColor3 = PlantState.enabled and Color3.fromRGB(30, 120, 70) or Color3.fromRGB(45, 52, 60)
    end)

    local pickPlant = makeBtn("Pilih Seed", 100, 32)
    local activePopup = nil
    pickPlant.MouseButton1Click:Connect(function()
        if activePopup and activePopup.Parent then activePopup:Destroy(); activePopup = nil end
        local popup = Instance.new("Frame")
        popup.Size = UDim2.new(0, 240, 0, 280)
        popup.Position = UDim2.new(0.5, -120, 0.5, -140)
        popup.BackgroundColor3 = Color3.fromRGB(25, 28, 33)
        popup.BorderSizePixel = 0
        popup.Parent = sg
        activePopup = popup
        Instance.new("UICorner", popup).CornerRadius = UDim.new(0, 8)
        
        local ph = Instance.new("TextLabel")
        ph.Size = UDim2.new(1, 0, 0, 40)
        ph.BackgroundColor3 = Color3.fromRGB(30, 35, 42)
        ph.Text = "Pilih Seed"
        ph.TextColor3 = Color3.fromRGB(150, 200, 255)
        ph.Font = Enum.Font.GothamBold
        ph.TextSize = 14
        ph.Parent = popup
        Instance.new("UICorner", ph).CornerRadius = UDim.new(0, 8)

        local sf = Instance.new("ScrollingFrame")
        sf.Size = UDim2.new(1, -20, 1, -100)
        sf.Position = UDim2.new(0, 10, 0, 45)
        sf.BackgroundTransparency = 1
        sf.BorderSizePixel = 0
        sf.ScrollBarThickness = 4
        sf.Parent = popup
        Instance.new("UIListLayout", sf).Padding = UDim.new(0, 5)

        for seed, _ in pairs(getSeedList()) do
            local e = makeBtn(seed, 0, 32, sf)
            e.Size = UDim2.new(1, 0, 0, 32)
            e.MouseButton1Click:Connect(function()
                PlantState.seed = seed
                pickPlant.Text = "Seed: " .. seed
                pickPlant.TextColor3 = Color3.fromRGB(120, 220, 160)
                popup:Destroy()
                activePopup = nil
            end)
        end
        
        local cl = makeBtn("Tutup", 0, 30, popup)
        cl.Position = UDim2.new(0, 10, 1, -40)
        cl.Size = UDim2.new(1, -20, 0, 30)
        cl.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
        cl.MouseButton1Click:Connect(function() popup:Destroy(); activePopup = nil end)
    end)

    -- X & Y SECTION
    local btnX = makeBtn("Simpan Titik X", 145, 32)
    btnX.MouseButton1Click:Connect(function()
        if setPointX() then showNotif("Koordinat X Saved") end
    end)

    local btnY = makeBtn("Simpan Titik Y", 185, 32)
    btnY.MouseButton1Click:Connect(function()
        if setPointY() then showNotif("Koordinat Y Saved") end
    end)

    local btnReset = makeBtn("Reset Koordinat", 225, 28)
    btnReset.BackgroundColor3 = Color3.fromRGB(150, 40, 40)
    btnReset.MouseButton1Click:Connect(function()
        resetPoints()
        showNotif("Koordinat Direset")
    end)

    -- AUTO HARVEST SECTION
    local lbl2 = Instance.new("TextLabel")
    lbl2.Size = UDim2.new(1, -40, 0, 24)
    lbl2.Position = UDim2.new(0, 20, 0, 275)
    lbl2.BackgroundTransparency = 1
    lbl2.Text = "AUTO HARVEST"
    lbl2.TextColor3 = Color3.fromRGB(150, 200, 255)
    lbl2.Font = Enum.Font.GothamBold
    lbl2.TextSize = 12
    lbl2.TextXAlignment = Enum.TextXAlignment.Left
    lbl2.Parent = main

    local toggleHarv = makeBtn("OFF", 275, 28)
    toggleHarv.Size = UDim2.new(0, 70, 0, 28)
    toggleHarv.Position = UDim2.new(1, -90, 0, 275)
    toggleHarv.Font = Enum.Font.GothamBold
    toggleHarv.MouseButton1Click:Connect(function()
        HarvestState.enabled = not HarvestState.enabled
        toggleHarv.Text = HarvestState.enabled and "ON" or "OFF"
        toggleHarv.BackgroundColor3 = HarvestState.enabled and Color3.fromRGB(30, 120, 70) or Color3.fromRGB(45, 52, 60)
    end)

    local pickHarv = makeBtn("Pilih Seed", 310, 32)
    pickHarv.MouseButton1Click:Connect(function()
        if activePopup and activePopup.Parent then activePopup:Destroy(); activePopup = nil end
        local popup = Instance.new("Frame")
        popup.Size = UDim2.new(0, 240, 0, 280)
        popup.Position = UDim2.new(0.5, -120, 0.5, -140)
        popup.BackgroundColor3 = Color3.fromRGB(25, 28, 33)
        popup.BorderSizePixel = 0
        popup.Parent = sg
        activePopup = popup
        Instance.new("UICorner", popup).CornerRadius = UDim.new(0, 8)
        
        local ph = Instance.new("TextLabel")
        ph.Size = UDim2.new(1, 0, 0, 40)
        ph.BackgroundColor3 = Color3.fromRGB(30, 35, 42)
        ph.Text = "Pilih Seed (Harvest)"
        ph.TextColor3 = Color3.fromRGB(150, 200, 255)
        ph.Font = Enum.Font.GothamBold
        ph.TextSize = 14
        ph.Parent = popup
        Instance.new("UICorner", ph).CornerRadius = UDim.new(0, 8)

        local sf = Instance.new("ScrollingFrame")
        sf.Size = UDim2.new(1, -20, 1, -100)
        sf.Position = UDim2.new(0, 10, 0, 45)
        sf.BackgroundTransparency = 1
        sf.BorderSizePixel = 0
        sf.ScrollBarThickness = 4
        sf.Parent = popup
        Instance.new("UIListLayout", sf).Padding = UDim.new(0, 5)

        for seed, _ in pairs(getSeedList()) do
            local e = makeBtn(seed, 0, 32, sf)
            e.Size = UDim2.new(1, 0, 0, 32)
            e.MouseButton1Click:Connect(function()
                HarvestState.seed = seed
                pickHarv.Text = "Seed: " .. seed
                pickHarv.TextColor3 = Color3.fromRGB(120, 220, 160)
                popup:Destroy()
                activePopup = nil
            end)
        end
        
        local cl = makeBtn("Tutup", 0, 30, popup)
        cl.Position = UDim2.new(0, 10, 1, -40)
        cl.Size = UDim2.new(1, -20, 0, 30)
        cl.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
        cl.MouseButton1Click:Connect(function() popup:Destroy(); activePopup = nil end)
    end)

    -- STATUS FOOTER
    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -40, 0, 30)
    status.Position = UDim2.new(0, 20, 1, -40)
    status.BackgroundTransparency = 1
    status.Text = "ItemDB: " .. (GameModules.ItemDB and "OK" or "X") .. " | Net: " .. (GameModules.Net and "OK" or "X")
    status.TextColor3 = Color3.fromRGB(120, 120, 120)
    status.Font = Enum.Font.Gotham
    status.TextSize = 10
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.Parent = main
end

buildUI()
