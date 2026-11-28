--[[
  Visual Game Detector
  Hasil scan muncul di layar (bukan di console)
]]

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui", 15)

-- Hapus UI lama kalau ada
local old = PlayerGui:FindFirstChild("VisualDetector")
if old then old:Destroy() end

-- Bikin UI
local sg = Instance.new("ScreenGui")
sg.Name = "VisualDetector"
sg.ResetOnSpawn = false
sg.Parent = PlayerGui

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 300, 0, 400)
frame.Position = UDim2.new(0, 20, 0, 60)
frame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
frame.BackgroundTransparency = 0.1
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = sg
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(1, -10, 1, -50)
scroll.Position = UDim2.new(0, 5, 0, 45)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 4
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = frame

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.Parent = scroll

local text = Instance.new("TextLabel")
text.Size = UDim2.new(1, 0, 1, 0)
text.BackgroundTransparency = 1
text.TextColor3 = Color3.fromRGB(255, 255, 255)
text.Font = Enum.Font.Code
text.TextSize = 10
text.TextXAlignment = Enum.TextXAlignment.Left
text.TextYAlignment = Enum.TextYAlignment.Top
text.TextWrapped = true
text.Parent = scroll

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 40)
title.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
title.Text = "Game Detector - Drag Me"
title.TextColor3 = Color3.fromRGB(100, 255, 100)
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.Parent = frame
Instance.new("UICorner", title).CornerRadius = UDim.new(0, 8)

-- FUNGSI SCAN
local resultText = ""
local function addLog(str)
    resultText = resultText .. str .. "\n"
    text.Text = resultText
    task.wait()
end

addLog("=== MEMULAI SCAN ===")

-- 1. Scan Remote
addLog("\n[1] REMOTES:")
local remoteCount = 0
for _, obj in ipairs(game:GetDescendants()) do
    if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
        addLog("-> " .. obj.Name)
        remoteCount = remoteCount + 1
        if remoteCount >= 15 then 
            addLog("... (dipotong)")
            break 
        end
    end
end

-- 2. Scan Module
addLog("\n[2] MODULES:")
local modCount = 0
for _, obj in ipairs(game:GetDescendants()) do
    if obj:IsA("ModuleScript") then
        addLog("-> " .. obj.Name)
        modCount = modCount + 1
        if modCount >= 15 then
            addLog("... (dipotong)")
            break
        end
    end
end

-- 3. Scan Backpack
addLog("\n[3] BACKPACK:")
local bag = LP:FindFirstChild("Backpack")
if bag then
    for _, tool in ipairs(bag:GetChildren()) do
        if tool:IsA("Tool") then
            addLog("-> " .. tool.Name)
        end
    end
else
    addLog("-> Kosong")
end

-- 4. Scan Attributes
addLog("\n[4] ATTRIBUTES:")
for k, v in pairs(LP:GetAttributes()) do
    addLog("-> " .. k .. ": " .. tostring(v))
end

addLog("\n=== SELESAI ===")
