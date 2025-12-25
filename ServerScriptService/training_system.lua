-- /ServerScriptService/training_system.lua
-- Purpose: Training areas where players increase stats (Power, Defense, Speed)
-- NOT for: GUI or visual effects (handled on client)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Get RemoteEvents folder
local remoteEvents = ReplicatedStorage:WaitForChild("RemoteEvents")

-- Create training events
local trainEvent = Instance.new("RemoteEvent")
trainEvent.Name = "TrainEvent"
trainEvent.Parent = remoteEvents

local trainingFeedbackEvent = Instance.new("RemoteEvent")
trainingFeedbackEvent.Name = "TrainingFeedbackEvent"
trainingFeedbackEvent.Parent = remoteEvents

-- ========================
-- TRAINING AREAS CONFIG
-- ========================

local TRAINING_AREAS = {
    -- Starter areas (free)
    ["Beginner Dojo"] = {
        statType = "Power",
        baseGain = 1,
        multiplier = 1,
        requiredLevel = 1,
        requiredPower = 0,
        isPremium = false,
        position = Vector3.new(0, 5, 50),
        size = Vector3.new(30, 10, 30)
    },
    ["Basic Gym"] = {
        statType = "Defense",
        baseGain = 1,
        multiplier = 1,
        requiredLevel = 1,
        requiredPower = 0,
        isPremium = false,
        position = Vector3.new(50, 5, 50),
        size = Vector3.new(30, 10, 30)
    },
    ["Running Track"] = {
        statType = "Speed",
        baseGain = 1,
        multiplier = 1,
        requiredLevel = 1,
        requiredPower = 0,
        isPremium = false,
        position = Vector3.new(-50, 5, 50),
        size = Vector3.new(30, 10, 30)
    },

    -- Intermediate areas
    ["Hyperbolic Time Chamber"] = {
        statType = "Power",
        baseGain = 5,
        multiplier = 5,
        requiredLevel = 25,
        requiredPower = 5000,
        isPremium = false,
        position = Vector3.new(0, 5, 150),
        size = Vector3.new(40, 15, 40)
    },
    ["Gravity Chamber"] = {
        statType = "Defense",
        baseGain = 5,
        multiplier = 5,
        requiredLevel = 25,
        requiredPower = 5000,
        isPremium = false,
        position = Vector3.new(60, 5, 150),
        size = Vector3.new(40, 15, 40)
    },
    ["Ki Training Ground"] = {
        statType = "Speed",
        baseGain = 5,
        multiplier = 5,
        requiredLevel = 25,
        requiredPower = 5000,
        isPremium = false,
        position = Vector3.new(-60, 5, 150),
        size = Vector3.new(40, 15, 40)
    },

    -- Advanced areas
    ["Kaioken Training"] = {
        statType = "Power",
        baseGain = 20,
        multiplier = 20,
        requiredLevel = 50,
        requiredPower = 50000,
        isPremium = false,
        position = Vector3.new(0, 5, 250),
        size = Vector3.new(50, 20, 50)
    },
    ["God Ki Temple"] = {
        statType = "Defense",
        baseGain = 20,
        multiplier = 20,
        requiredLevel = 75,
        requiredPower = 100000,
        isPremium = false,
        position = Vector3.new(80, 5, 250),
        size = Vector3.new(50, 20, 50)
    },
    ["Ultra Instinct Realm"] = {
        statType = "Speed",
        baseGain = 50,
        multiplier = 50,
        requiredLevel = 100,
        requiredPower = 500000,
        isPremium = false,
        position = Vector3.new(-80, 5, 250),
        size = Vector3.new(50, 20, 50)
    },

    -- PREMIUM AREAS (Game Pass required)
    ["VIP Training Zone"] = {
        statType = "All",
        baseGain = 100,
        multiplier = 100,
        requiredLevel = 1,
        requiredPower = 0,
        isPremium = true,
        gamePassId = 0, -- REPLACE WITH REAL GAME PASS ID
        position = Vector3.new(200, 5, 100),
        size = Vector3.new(60, 25, 60)
    },
    ["Legendary Training Grounds"] = {
        statType = "Power",
        baseGain = 200,
        multiplier = 200,
        requiredLevel = 50,
        requiredPower = 50000,
        isPremium = true,
        gamePassId = 0, -- REPLACE WITH REAL GAME PASS ID
        position = Vector3.new(200, 5, 200),
        size = Vector3.new(60, 25, 60)
    }
}

-- Players currently training
local playersTraining = {}

-- ========================
-- HELPER FUNCTIONS
-- ========================

-- Check if player is in training area
local function isPlayerInArea(player, areaConfig)
    local character = player.Character
    if not character then return false end

    local hrp = character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    local playerPos = hrp.Position
    local areaPos = areaConfig.position
    local areaSize = areaConfig.size

    -- Simple box check
    local inX = math.abs(playerPos.X - areaPos.X) < areaSize.X / 2
    local inY = math.abs(playerPos.Y - areaPos.Y) < areaSize.Y / 2
    local inZ = math.abs(playerPos.Z - areaPos.Z) < areaSize.Z / 2

    return inX and inY and inZ
end

-- Check if player can train in area
local function canTrainInArea(player, areaName)
    local area = TRAINING_AREAS[areaName]
    if not area then return false, "Area not found" end

    local leaderstats = player:FindFirstChild("leaderstats")
    if not leaderstats then return false, "Stats not found" end

    local power = leaderstats:FindFirstChild("⚡ Power")
    local level = leaderstats:FindFirstChild("🏆 Level")

    if not power or not level then return false, "Stats not found" end

    -- Check level requirement
    if level.Value < area.requiredLevel then
        return false, "Requires Level " .. area.requiredLevel
    end

    -- Check power requirement
    if power.Value < area.requiredPower then
        return false, "Requires " .. area.requiredPower .. " Power"
    end

    -- Check premium
    if area.isPremium then
        local MarketplaceService = game:GetService("MarketplaceService")
        local hasPass = false

        if area.gamePassId > 0 then
            local success, result = pcall(function()
                return MarketplaceService:UserOwnsGamePassAsync(player.UserId, area.gamePassId)
            end)

            if success then
                hasPass = result
            end
        end

        if not hasPass then
            return false, "Requires VIP Game Pass"
        end
    end

    return true, "OK"
end

-- Apply training gains
local function applyTrainingGains(player, area)
    local leaderstats = player:FindFirstChild("leaderstats")
    local hiddenStats = player:FindFirstChild("HiddenStats")
    if not leaderstats or not hiddenStats then return 0 end

    local trainingMult = hiddenStats:FindFirstChild("TrainingMultiplier")
    local multiplier = trainingMult and trainingMult.Value or 1

    local totalGain = area.baseGain * multiplier

    -- Apply current form bonus
    local currentForm = hiddenStats:FindFirstChild("CurrentForm")
    if currentForm and currentForm.Value > 0 then
        totalGain = totalGain * (1 + currentForm.Value * 0.25)
    end

    totalGain = math.floor(totalGain)

    -- Apply gains based on stat type
    if area.statType == "All" then
        local power = leaderstats:FindFirstChild("⚡ Power")
        local defense = hiddenStats:FindFirstChild("Defense")
        local speed = hiddenStats:FindFirstChild("Speed")

        if power then power.Value = power.Value + totalGain end
        if defense then defense.Value = defense.Value + totalGain end
        if speed then speed.Value = speed.Value + totalGain end
    else
        local stat = nil

        if area.statType == "Power" then
            stat = leaderstats:FindFirstChild("⚡ Power")
        elseif area.statType == "Defense" then
            stat = hiddenStats:FindFirstChild("Defense")
        elseif area.statType == "Speed" then
            stat = hiddenStats:FindFirstChild("Speed")
        end

        if stat then
            stat.Value = stat.Value + totalGain
        end
    end

    -- Give XP
    local xp = hiddenStats:FindFirstChild("XP")
    if xp then
        xp.Value = xp.Value + math.floor(totalGain / 10)
        if _G.CheckLevelUp then
            _G.CheckLevelUp(player)
        end
    end

    return totalGain
end

-- ========================
-- CREATE TRAINING AREAS IN WORKSPACE
-- ========================

local function createTrainingAreas()
    local trainingFolder = workspace:FindFirstChild("TrainingAreas")
    if not trainingFolder then
        trainingFolder = Instance.new("Folder")
        trainingFolder.Name = "TrainingAreas"
        trainingFolder.Parent = workspace
    end

    for areaName, config in pairs(TRAINING_AREAS) do
        -- Create area part
        local areaPart = Instance.new("Part")
        areaPart.Name = areaName
        areaPart.Size = config.size
        areaPart.Position = config.position
        areaPart.Anchored = true
        areaPart.CanCollide = false
        areaPart.Transparency = 0.7

        -- Color based on stat type
        if config.statType == "Power" then
            areaPart.BrickColor = BrickColor.new("Bright red")
        elseif config.statType == "Defense" then
            areaPart.BrickColor = BrickColor.new("Bright blue")
        elseif config.statType == "Speed" then
            areaPart.BrickColor = BrickColor.new("Bright green")
        else
            areaPart.BrickColor = BrickColor.new("Bright yellow")
        end

        if config.isPremium then
            areaPart.BrickColor = BrickColor.new("Bright violet")
        end

        -- Add label
        local billboardGui = Instance.new("BillboardGui")
        billboardGui.Size = UDim2.new(0, 200, 0, 50)
        billboardGui.StudsOffset = Vector3.new(0, config.size.Y / 2 + 3, 0)
        billboardGui.Parent = areaPart

        local textLabel = Instance.new("TextLabel")
        textLabel.Size = UDim2.new(1, 0, 1, 0)
        textLabel.BackgroundTransparency = 1
        textLabel.Text = areaName .. "\n" .. config.statType .. " +" .. config.baseGain .. "/s"
        textLabel.TextColor3 = Color3.new(1, 1, 1)
        textLabel.TextScaled = true
        textLabel.Font = Enum.Font.GothamBold
        textLabel.Parent = billboardGui

        if config.isPremium then
            textLabel.Text = "⭐ " .. textLabel.Text .. " ⭐"
            textLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
        end

        areaPart.Parent = trainingFolder

        -- Store config as attribute
        areaPart:SetAttribute("StatType", config.statType)
        areaPart:SetAttribute("BaseGain", config.baseGain)
        areaPart:SetAttribute("Multiplier", config.multiplier)
        areaPart:SetAttribute("IsPremium", config.isPremium)
    end

    print("🏋️ Created " .. #trainingFolder:GetChildren() .. " training areas")
end

-- ========================
-- TRAINING LOOP
-- ========================

local TRAINING_TICK_RATE = 1 -- Seconds between training ticks

spawn(function()
    while true do
        wait(TRAINING_TICK_RATE)

        for _, player in pairs(Players:GetPlayers()) do
            local isTraining = false
            local activeArea = nil

            -- Check all training areas
            for areaName, config in pairs(TRAINING_AREAS) do
                if isPlayerInArea(player, config) then
                    local canTrain, message = canTrainInArea(player, areaName)

                    if canTrain then
                        isTraining = true
                        activeArea = {name = areaName, config = config}

                        -- Apply training gains
                        local gain = applyTrainingGains(player, config)

                        -- Send feedback
                        trainingFeedbackEvent:FireClient(player, {
                            training = true,
                            area = areaName,
                            statType = config.statType,
                            gain = gain
                        })
                    else
                        -- Can't train - send error
                        trainingFeedbackEvent:FireClient(player, {
                            training = false,
                            error = message,
                            area = areaName
                        })
                    end

                    break
                end
            end

            -- Update training state
            if isTraining then
                if not playersTraining[player.UserId] then
                    playersTraining[player.UserId] = activeArea.name
                    print("🏋️ " .. player.Name .. " started training at " .. activeArea.name)
                end
            else
                if playersTraining[player.UserId] then
                    print("🏋️ " .. player.Name .. " stopped training")
                    playersTraining[player.UserId] = nil

                    trainingFeedbackEvent:FireClient(player, {
                        training = false
                    })
                end
            end
        end
    end
end)

-- ========================
-- PLAYER EVENTS
-- ========================

Players.PlayerRemoving:Connect(function(player)
    playersTraining[player.UserId] = nil
end)

-- Create areas on game start
createTrainingAreas()

-- Make training areas available globally
_G.TRAINING_AREAS = TRAINING_AREAS

print("🏋️ Training system loaded!")
print("   Training areas: " .. #({next(TRAINING_AREAS)}) .. " available")
