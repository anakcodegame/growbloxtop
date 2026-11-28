--[[
  Universal Game Detector
  - Cek nama Remote (Plant/Harvest/Collect)
  - Cek ModuleScript (ItemDB/Net/Inventory)
  - Cek Attribute Player (biasanya data duit/seed)
]]

print("=== MEMULAI SCAN GAME ===")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

-- 1. SCAN REMOTE EVENT (Tempat tembak data)
print("\n[1] DAFTAR REMOTE EVENT / FUNCTION:")
for _, obj in ipairs(game:GetDescendants()) do
    if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
        print("-> " .. obj:GetFullName())
    end
end

-- 2. SCAN MODULE SCRIPT (Tempat nyimpen database)
print("\n[2] DAFTAR MODULE SCRIPT (Maksimal 20):")
local count = 0
for _, obj in ipairs(game:GetDescendants()) do
    if obj:IsA("ModuleScript") then
        print("-> " .. obj:GetFullName())
        count = count + 1
        if count >= 20 then
            print("... (terlalu banyak, dipotong)")
            break
        end
    end
end

-- 3. SCAN ATTRIBUTE PLAYER (Tempat nyimpen duit/level)
print("\n[3] ATTRIBUTE PLAYER:")
for k, v in pairs(LP:GetAttributes()) do
    print("-> " .. k .. " : " .. tostring(v))
end

-- 4. SCAN ISI BACKPACK (Tempat nyimpen tool/seed)
print("\n[4] ISI BACKPACK (Tool):")
local bag = LP:FindFirstChild("Backpack")
if bag then
    for _, tool in ipairs(bag:GetChildren()) do
        if tool:IsA("Tool") then
            print("-> " .. tool.Name)
        end
    end
else
    print("-> Backpack kosong/tidak ditemukan")
end

print("\n=== SCAN SELESAI ===")
