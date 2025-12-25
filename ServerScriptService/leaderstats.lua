-- /ServerScriptService/leaderstats.lua
-- Purpose: Player stats system for Anime Fighting Simulator
-- NOT for: Client-side logic or GUI

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Stats configuration
local DEFAULT_STATS = {
    Power = 0,
    Defense = 0,
    Speed = 0,
    Ki = 100,
    MaxKi = 100,
    Level = 1,
    XP = 0,
    Coins = 0,
    Gems = 0,
    Wins = 0,
    Losses = 0,
    CurrentForm = 0, -- 0 = Base, 1 = SSJ1, 2 = SSJ2, etc.
    MaxForm = 0,     -- Highest unlocked form
    TrainingMultiplier = 1,
    DamageMultiplier = 1
}

-- XP needed per level (exponential scaling)
local function getXPForLevel(level)
    return math.floor(100 * (level ^ 1.5))
end

-- Create player stats when joining
Players.PlayerAdded:Connect(function(player)
    print("🎮 Player joined: " .. player.Name)

    -- Create leaderstats folder (visible in leaderboard)
    local leaderstats = Instance.new("Folder")
    leaderstats.Name = "leaderstats"
    leaderstats.Parent = player

    -- Visible stats (leaderboard)
    local power = Instance.new("IntValue")
    power.Name = "⚡ Power"
    power.Value = DEFAULT_STATS.Power
    power.Parent = leaderstats

    local level = Instance.new("IntValue")
    level.Name = "🏆 Level"
    level.Value = DEFAULT_STATS.Level
    level.Parent = leaderstats

    local wins = Instance.new("IntValue")
    wins.Name = "🥊 Wins"
    wins.Value = DEFAULT_STATS.Wins
    wins.Parent = leaderstats

    -- Hidden stats folder (not visible in leaderboard)
    local hiddenStats = Instance.new("Folder")
    hiddenStats.Name = "HiddenStats"
    hiddenStats.Parent = player

    -- Defense
    local defense = Instance.new("IntValue")
    defense.Name = "Defense"
    defense.Value = DEFAULT_STATS.Defense
    defense.Parent = hiddenStats

    -- Speed
    local speed = Instance.new("IntValue")
    speed.Name = "Speed"
    speed.Value = DEFAULT_STATS.Speed
    speed.Parent = hiddenStats

    -- Ki (energy for special attacks)
    local ki = Instance.new("IntValue")
    ki.Name = "Ki"
    ki.Value = DEFAULT_STATS.Ki
    ki.Parent = hiddenStats

    local maxKi = Instance.new("IntValue")
    maxKi.Name = "MaxKi"
    maxKi.Value = DEFAULT_STATS.MaxKi
    maxKi.Parent = hiddenStats

    -- XP
    local xp = Instance.new("IntValue")
    xp.Name = "XP"
    xp.Value = DEFAULT_STATS.XP
    xp.Parent = hiddenStats

    -- Currency
    local coins = Instance.new("IntValue")
    coins.Name = "Coins"
    coins.Value = DEFAULT_STATS.Coins
    coins.Parent = hiddenStats

    local gems = Instance.new("IntValue")
    gems.Name = "Gems"
    gems.Value = DEFAULT_STATS.Gems
    gems.Parent = hiddenStats

    -- Battle stats
    local losses = Instance.new("IntValue")
    losses.Name = "Losses"
    losses.Value = DEFAULT_STATS.Losses
    losses.Parent = hiddenStats

    -- Transformation
    local currentForm = Instance.new("IntValue")
    currentForm.Name = "CurrentForm"
    currentForm.Value = DEFAULT_STATS.CurrentForm
    currentForm.Parent = hiddenStats

    local maxForm = Instance.new("IntValue")
    maxForm.Name = "MaxForm"
    maxForm.Value = DEFAULT_STATS.MaxForm
    maxForm.Parent = hiddenStats

    -- Multipliers
    local trainingMult = Instance.new("NumberValue")
    trainingMult.Name = "TrainingMultiplier"
    trainingMult.Value = DEFAULT_STATS.TrainingMultiplier
    trainingMult.Parent = hiddenStats

    local damageMult = Instance.new("NumberValue")
    damageMult.Name = "DamageMultiplier"
    damageMult.Value = DEFAULT_STATS.DamageMultiplier
    damageMult.Parent = hiddenStats

    -- XP needed for next level
    local xpNeeded = Instance.new("IntValue")
    xpNeeded.Name = "XPNeeded"
    xpNeeded.Value = getXPForLevel(1)
    xpNeeded.Parent = hiddenStats

    print("✅ Stats created for: " .. player.Name)
end)

-- Level up function (called from other scripts)
local function checkLevelUp(player)
    local hiddenStats = player:FindFirstChild("HiddenStats")
    local leaderstats = player:FindFirstChild("leaderstats")
    if not hiddenStats or not leaderstats then return end

    local xp = hiddenStats:FindFirstChild("XP")
    local xpNeeded = hiddenStats:FindFirstChild("XPNeeded")
    local level = leaderstats:FindFirstChild("🏆 Level")
    local maxKi = hiddenStats:FindFirstChild("MaxKi")
    local ki = hiddenStats:FindFirstChild("Ki")

    if xp and xpNeeded and level then
        while xp.Value >= xpNeeded.Value do
            xp.Value = xp.Value - xpNeeded.Value
            level.Value = level.Value + 1
            xpNeeded.Value = getXPForLevel(level.Value)

            -- Increase max Ki on level up
            if maxKi then
                maxKi.Value = maxKi.Value + 10
            end
            if ki then
                ki.Value = maxKi.Value -- Refill Ki on level up
            end

            print("🎉 " .. player.Name .. " leveled up to " .. level.Value .. "!")

            -- Fire level up event to client
            local levelUpEvent = ReplicatedStorage:FindFirstChild("RemoteEvents"):FindFirstChild("LevelUpEvent")
            if levelUpEvent then
                levelUpEvent:FireClient(player, level.Value)
            end
        end
    end
end

-- Make function available globally
_G.CheckLevelUp = checkLevelUp
_G.GetXPForLevel = getXPForLevel

print("📊 Leaderstats system loaded!")
