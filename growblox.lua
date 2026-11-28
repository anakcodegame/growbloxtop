--[[
  Growblox Auto Farm — Fix UI
  - Tombol X (Close) & - (Minimize) yang bener
  - Scanner Backpack + Fallback Growtopia (Ga bakal kosong)
  - Toggle langsung di dalam menu Pilih Seed
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui", 15)

-- ============================================================
-- 1. DEEP SCANNER (Tiru Zekio)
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
-- 2. INVENTORY READER (FIX KOSONG)
-- ============================================================
local function getSeedList()
    local seeds = {}
    
    -- A. Scan dari ItemDB (Kalau dapet)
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
    
    -- B. Scan dari Backpack (Tool)
    local bag = LP:FindFirstChild("Backpack")
    if bag then
        for _, tool in pairs(bag:GetChildren()) do
            if tool:IsA("Tool") then
                seeds[tool.Name] = 1
            end
        end
    end

    -- C. Fallback Growtopia (Biar ga pernah kosong)
    if next(seeds) == nil then
        seeds = {
            ["Dirt Seed"] = 1, ["Grass Seed"] = 1, ["Rock Seed"] = 1, 
            ["Wood Seed"] = 1, ["Lava Seed"] = 1, ["Carrot Seed"] = 1,
            ["Strawberry Seed"] = 1, ["Blueberry Seed"] = 1
        }
    end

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
-- 4. UI (Fix Minimize, Close, Toggle)
-- ============================================================
local function buildUI()
    local oldUI = PlayerGui:FindFirstChild("GrowbloxFarm")
    if oldUI then oldUI:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "GrowbloxFarm"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 999
    sg.Parent = PlayerGui

    -- NOTIFICATION
    local notifFrame = Instance.new("Frame")
    notifFrame.Size = UDim2.new(0, 220, 0, 40)
    notifFrame.Position = UDim2.new(0.5, -110, 0.1, 0)
    notifFrame.BackgroundColor3 = Color3.fromRGB(30, 150, 80)
    notifFrame.BackgroundTransparency = 1
    notifFrame.Visible = false
    notifFrame.ZIndex = 10
    notifFrame.Parent = sg
    Instance.new("UICorner", notifFrame).CornerRadius = UDim.new(0, 6)
    
    local notifText = Instance.new("TextLabel")
    notifText.Size = UDim2.new(1, 0, 1, 0)
    notifText.BackgroundTransparency = 1
    notifText.TextColor3 = Color3.fromRGB(255, 255, 255)
    notifText.Font = Enum.Font.GothamBold
    notifText.TextSize = 14
    notifText.TextTransparency = 1
    notifText.ZIndex = 10
    notifText.Parent = notifFrame

    local function showNotif(text)
        notifText.Text = text
        notifFrame.Visible = true
        notifFrame.Position = UDim2.new(0.5, -110, 0.1, 0)
        notifFrame.BackgroundTransparency = 1
        notifText.TextTransparency = 1
        TweenService:Create(notifFrame, TweenInfo.new(0.3), {BackgroundTransparency = 0.1, Position = UDim2.new(0.5, -110, 0.15, 0)}):Play()
        TweenService:Create(notifText, TweenInfo.new(0.3), {TextTransparency = 0}):Play()
        task.delay(2, function()
            TweenService:Create(notifFrame, TweenInfo.new(0.3), {BackgroundTransparency = 1, Position = UDim2.new(0.5, -110, 0.1, 0)}):Play()
            TweenService:Create(notifText, TweenInfo.new(0.3), {TextTransparency = 1}):Play()
            task.wait(0.3)
            notifFrame.Visible = false
        end)
    end

    -- MAIN WINDOW (Landscape)
    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 450, 0, 280)
    main.Position = UDim2.new(0.5, -225, 0.5, -140)
    main.BackgroundColor3 = Color3.fromRGB(25, 28, 33)
    main.BorderSizePixel = 0
    main.Active = true
    main.ZIndex = 1
    main.Parent = sg
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke"); stroke.Color = Color3.fromRGB(50, 60, 70); stroke.Thickness = 1.5; stroke.Parent = main

    -- HEADER
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 45)
    header.BackgroundColor3 = Color3.fromRGB(32, 36, 42)
    header.BorderSizePixel = 0
    header.ZIndex = 2
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -100, 1, 0)
    title.Position = UDim2.new(0, 15, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "Growblox Auto Farm"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 15
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.ZIndex = 3
    title.Parent = header

    -- TOMBOL CLOSE (X)
    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 30, 0, 30)
    closeBtn.Position = UDim2.new(1, -40, 0, 7)
    closeBtn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
    closeBtn.Text = "X"
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 16
    closeBtn.ZIndex = 3
    closeBtn.Parent = header
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)
    closeBtn.MouseButton1Click:Connect(function() sg:Destroy() end)

    -- TOMBOL MINIMIZE (-)
    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.new(0, 30, 0, 30)
    minBtn.Position = UDim2.new(1, -75, 0, 7)
    minBtn.BackgroundColor3 = Color3.fromRGB(220, 180, 50)
    minBtn.Text = "-"
    minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 20
    minBtn.ZIndex = 3
    minBtn.Parent = header
    Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

    -- FLOATING ICON (ZIndex Tinggi biar ga ketutupan)
    local iconBtn = Instance.new("TextButton")
    iconBtn.Size = UDim2.new(0, 50, 0, 50)
    iconBtn.Position = UDim2.new(0, 20, 0.5, -240)
    iconBtn.BackgroundColor3 = Color3.fromRGB(32, 36, 42)
    iconBtn.Text = "🌱"
    iconBtn.TextSize = 24
    iconBtn.Font = Enum.Font.GothamBold
    iconBtn.Visible = false
    iconBtn.Active = true
    iconBtn.ZIndex = 5
    iconBtn.Parent = sg
    Instance.new("UICorner", iconBtn).CornerRadius = UDim.new(1, 0)
    local iconStroke = Instance.new("UIStroke"); iconStroke.Color = Color3.fromRGB(50, 60, 70); iconStroke.Thickness = 1.5; iconStroke.Parent = iconBtn

    minBtn.MouseButton1Click:Connect(function() main.Visible = false; iconBtn.Visible = true end)
    iconBtn.MouseButton1Click:Connect(function() main.Visible = true; iconBtn.Visible = false end)

    -- SISTEM DRAG MANUAL
    local function makeDraggable(frame, dragArea)
        local dragging, dragInput, dragStart, startPos
        dragArea.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = frame.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end)
        dragArea.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                dragInput = input
            end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if input == dragInput and dragging then
                local delta = input.Position - dragStart
                frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
    end

    makeDraggable(main, header)
    makeDraggable(iconBtn, iconBtn)

    -- HELPER BUTTON
    local function makeBtn(txt, x, y, w, h, pFrame)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, w or 200, 0, h or 30)
        b.Position = UDim2.new(0, x, 0, y)
        b.BackgroundColor3 = Color3.fromRGB(45, 52, 60)
        b.Text = txt
        b.TextColor3 = Color3.fromRGB(220, 220, 220)
        b.Font = Enum.Font.Gotham
        b.TextSize = 12
        b.Parent = pFrame or main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end

    -- KOLOM KIRI (PLANT)
    local lbl1 = Instance.new("TextLabel")
    lbl1.Size = UDim2.new(0, 200, 0, 20)
    lbl1.Position = UDim2.new(0, 15, 0, 55)
    lbl1.BackgroundTransparency = 1
    lbl1.Text = "AUTO PLANT"
    lbl1.TextColor3 = Color3.fromRGB(150, 200, 255)
    lbl1.Font = Enum.Font.GothamBold
    lbl1.TextSize = 12
    lbl1.TextXAlignment = Enum.TextXAlignment.Left
    lbl1.Parent = main

    local togglePlant = makeBtn("OFF", 15, 78, 200, 28)
    togglePlant.Font = Enum.Font.GothamBold
    togglePlant.MouseButton1Click:Connect(function()
        PlantState.enabled = not PlantState.enabled
        togglePlant.Text = PlantState.enabled and "ON" or "OFF"
        togglePlant.BackgroundColor3 = PlantState.enabled and Color3.fromRGB(30, 150, 80) or Color3.fromRGB(45, 52, 60)
    end)

    local pickPlant = makeBtn("Pilih Seed (Plant)", 15, 115, 200, 30)
    local activePopup = nil

    local function openPopup(isHarvest)
        if activePopup and activePopup.Parent then activePopup:Destroy(); activePopup = nil end
        
        local popup = Instance.new("Frame")
        popup.Size = UDim2.new(0, 260, 0, 320)
        popup.Position = UDim2.new(0.5, -130, 0.5, -160)
        popup.BackgroundColor3 = Color3.fromRGB(25, 28, 33)
        popup.BorderSizePixel = 0
        popup.ZIndex = 10
        popup.Parent = sg
        activePopup = popup
        Instance.new("UICorner", popup).CornerRadius = UDim.new(0, 8)
        local pStroke = Instance.new("UIStroke"); pStroke.Color = Color3.fromRGB(50, 60, 70); pStroke.Thickness = 1.5; pStroke.Parent = popup

        -- HEADER POPUP (Bisa digeser)
        local ph = Instance.new("TextLabel")
        ph.Size = UDim2.new(1, 0, 0, 45)
        ph.BackgroundColor3 = Color3.fromRGB(32, 36, 42)
        ph.Text = (isHarvest and "Pilih Seed (Harvest)" or "Pilih Seed (Plant)")
        ph.TextColor3 = Color3.fromRGB(150, 200, 255)
        ph.Font = Enum.Font.GothamBold
        ph.TextSize = 13
        ph.ZIndex = 11
        ph.Parent = popup
        Instance.new("UICorner", ph).CornerRadius = UDim.new(0, 8)
        
        makeDraggable(popup, ph)

        -- TOMBOL TOGGLE DI DALAM POPUP
        local popupToggle = makeBtn("OFF", 0, 0, 100, 30, popup)
        popupToggle.Position = UDim2.new(0, 15, 0, 55)
        popupToggle.ZIndex = 11
        popupToggle.Font = Enum.Font.GothamBold
        popupToggle.BackgroundColor3 = Color3.fromRGB(45, 52, 60)
        
        local state = isHarvest and HarvestState or PlantState
        popupToggle.Text = state.enabled and "ON" or "OFF"
        popupToggle.BackgroundColor3 = state.enabled and Color3.fromRGB(30, 150, 80) or Color3.fromRGB(45, 52, 60)
        
        popupToggle.MouseButton1Click:Connect(function()
            state.enabled = not state.enabled
            popupToggle.Text = state.enabled and "ON" or "OFF"
            popupToggle.BackgroundColor3 = state.enabled and Color3.fromRGB(30, 150, 80) or Color3.fromRGB(45, 52, 60)
            -- Sinkronisasi dengan toggle di main UI
            if isHarvest then
                toggleHarv.Text = state.enabled and "ON" or "OFF"
                toggleHarv.BackgroundColor3 = state.enabled and Color3.fromRGB(30, 150, 80) or Color3.fromRGB(45, 52, 60)
            else
                togglePlant.Text = state.enabled and "ON" or "OFF"
                togglePlant.BackgroundColor3 = state.enabled and Color3.fromRGB(30, 150, 80) or Color3.fromRGB(45, 52, 60)
            end
        end)

        local sf = Instance.new("ScrollingFrame")
        sf.Size = UDim2.new(1, -20, 0, 170) -- Disesuaikan biar ga nabrak
        sf.Position = UDim2.new(0, 10, 0, 95)
        sf.BackgroundTransparency = 1
        sf.BorderSizePixel = 0
        sf.ScrollBarThickness = 4
        sf.CanvasSize = UDim2.new(0, 0, 0, 0)
        sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
        sf.ZIndex = 11
        sf.Parent = popup
        Instance.new("UIListLayout", sf).Padding = UDim.new(0, 5)

        local inv = getSeedList()
        for seed, _ in pairs(inv) do
            local e = makeBtn(seed, 0, 0, 230, 32, sf)
            e.ZIndex = 12
            e.MouseButton1Click:Connect(function()
                if isHarvest then
                    HarvestState.seed = seed
                    pickHarv.Text = "Seed: " .. seed
                else
                    PlantState.seed = seed
                    pickPlant.Text = "Seed: " .. seed
                end
                popup:Destroy()
                activePopup = nil
            end)
        end
        
        -- TOMBOL TUTUP POPUP
        local cl = makeBtn("Tutup", 0, 0, 230, 35, popup)
        cl.Position = UDim2.new(0, 15, 1, -45)
        cl.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
        cl.TextColor3 = Color3.fromRGB(255, 255, 255)
        cl.Font = Enum.Font.GothamBold
        cl.ZIndex = 12
        cl.MouseButton1Click:Connect(function() popup:Destroy(); activePopup = nil end)
    end

    pickPlant.MouseButton1Click:Connect(function() openPopup(false) end)

    local btnX = makeBtn("Simpan Titik X", 15, 155, 200, 30)
    btnX.MouseButton1Click:Connect(function()
        if setPointX() then showNotif("Koordinat X Saved") end
    end)

    local btnY = makeBtn("Simpan Titik Y", 15, 195, 200, 30)
    btnY.MouseButton1Click:Connect(function()
        if setPointY() then showNotif("Koordinat Y Saved") end
    end)

    -- KOLOM KANAN (HARVEST)
    local lbl2 = Instance.new("TextLabel")
    lbl2.Size = UDim2.new(0, 200, 0, 20)
    lbl2.Position = UDim2.new(0, 235, 0, 55)
    lbl2.BackgroundTransparency = 1
    lbl2.Text = "AUTO HARVEST"
    lbl2.TextColor3 = Color3.fromRGB(150, 200, 255)
    lbl2.Font = Enum.Font.GothamBold
    lbl2.TextSize = 12
    lbl2.TextXAlignment = Enum.TextXAlignment.Left
    lbl2.Parent = main

    local toggleHarv = makeBtn("OFF", 235, 78, 200, 28)
    toggleHarv.Font = Enum.Font.GothamBold
    toggleHarv.MouseButton1Click:Connect(function()
        HarvestState.enabled = not HarvestState.enabled
        toggleHarv.Text = HarvestState.enabled and "ON" or "OFF"
        toggleHarv.BackgroundColor3 = HarvestState.enabled and Color3.fromRGB(30, 150, 80) or Color3.fromRGB(45, 52, 60)
    end)

    local pickHarv = makeBtn("Pilih Seed (Harvest)", 235, 115, 200, 30)
    pickHarv.MouseButton1Click:Connect(function() openPopup(true) end)

    local btnReset = makeBtn("Reset Koordinat", 235, 155, 200, 30)
    btnReset.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
    btnReset.MouseButton1Click:Connect(function()
        resetPoints()
        showNotif("Koordinat Direset")
    end)

    -- FOOTER STATUS
    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -30, 0, 20)
    status.Position = UDim2.new(0, 15, 1, -25)
    status.BackgroundTransparency = 1
    status.Text = "ItemDB: " .. (GameModules.ItemDB and "OK" or "X") .. " | Net: " .. (GameModules.Net and "OK" or "X")
    status.TextColor3 = Color3.fromRGB(120, 120, 120)
    status.Font = Enum.Font.Gotham
    status.TextSize = 10
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.Parent = main
end

buildUI()
