-- /ServerScriptService/transformation_system.lua
-- Purpose: Handle player transformations (SSJ, God forms, etc.)
-- NOT for: Visual effects (handled on client)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Get RemoteEvents folder
local remoteEvents = ReplicatedStorage:WaitForChild("RemoteEvents")

-- Create transformation events
local transformEvent = Instance.new("RemoteEvent")
transformEvent.Name = "TransformEvent"
transformEvent.Parent = remoteEvents

local deTransformEvent = Instance.new("RemoteEvent")
deTransformEvent.Name = "DeTransformEvent"
deTransformEvent.Parent = remoteEvents

local unlockFormEvent = Instance.new("RemoteEvent")
unlockFormEvent.Name = "UnlockFormEvent"
unlockFormEvent.Parent = remoteEvents

local transformFeedbackEvent = Instance.new("RemoteEvent")
transformFeedbackEvent.Name = "TransformFeedbackEvent"
transformFeedbackEvent.Parent = remoteEvents

-- ========================
-- TRANSFORMATION CONFIG
-- ========================

local TRANSFORMATIONS = {
    [0] = {
        name = "Base",
        powerMultiplier = 1,
        speedMultiplier = 1,
        kiDrainPerSecond = 0,
        requiredPower = 0,
        requiredLevel = 1,
        auraColor = nil,
        hairColor = nil
    },
    [1] = {
        name = "Super Saiyan",
        powerMultiplier = 1.5,
        speedMultiplier = 1.2,
        kiDrainPerSecond = 2,
        requiredPower = 1000,
        requiredLevel = 10,
        auraColor = Color3.fromRGB(255, 255, 0),     -- Yellow
        hairColor = Color3.fromRGB(255, 215, 0)      -- Gold
    },
    [2] = {
        name = "Super Saiyan 2",
        powerMultiplier = 2.0,
        speedMultiplier = 1.4,
        kiDrainPerSecond = 4,
        requiredPower = 5000,
        requiredLevel = 25,
        auraColor = Color3.fromRGB(255, 255, 100),
        hairColor = Color3.fromRGB(255, 225, 50)
    },
    [3] = {
        name = "Super Saiyan 3",
        powerMultiplier = 3.0,
        speedMultiplier = 1.6,
        kiDrainPerSecond = 8,
        requiredPower = 25000,
        requiredLevel = 50,
        auraColor = Color3.fromRGB(255, 255, 150),
        hairColor = Color3.fromRGB(255, 235, 100)
    },
    [4] = {
        name = "Super Saiyan God",
        powerMultiplier = 4.0,
        speedMultiplier = 1.8,
        kiDrainPerSecond = 10,
        requiredPower = 100000,
        requiredLevel = 75,
        auraColor = Color3.fromRGB(255, 50, 50),     -- Red
        hairColor = Color3.fromRGB(255, 100, 100)
    },
    [5] = {
        name = "Super Saiyan Blue",
        powerMultiplier = 5.0,
        speedMultiplier = 2.0,
        kiDrainPerSecond = 12,
        requiredPower = 500000,
        requiredLevel = 100,
        auraColor = Color3.fromRGB(0, 150, 255),     -- Blue
        hairColor = Color3.fromRGB(50, 180, 255)
    },
    [6] = {
        name = "Ultra Instinct Sign",
        powerMultiplier = 6.0,
        speedMultiplier = 2.5,
        kiDrainPerSecond = 15,
        requiredPower = 1000000,
        requiredLevel = 150,
        auraColor = Color3.fromRGB(200, 200, 255),   -- Silver-white
        hairColor = Color3.fromRGB(180, 180, 200)
    },
    [7] = {
        name = "Mastered Ultra Instinct",
        powerMultiplier = 10.0,
        speedMultiplier = 3.0,
        kiDrainPerSecond = 20,
        requiredPower = 5000000,
        requiredLevel = 200,
        auraColor = Color3.fromRGB(255, 255, 255),   -- Pure white
        hairColor = Color3.fromRGB(230, 230, 255)
    }
}

-- Active transformations tracking
local activeTransformations = {}

-- ========================
-- HELPER FUNCTIONS
-- ========================

-- Check if player can unlock a form
local function canUnlockForm(player, formLevel)
    local form = TRANSFORMATIONS[formLevel]
    if not form then return false, "Invalid form" end

    local leaderstats = player:FindFirstChild("leaderstats")
    local hiddenStats = player:FindFirstChild("HiddenStats")
    if not leaderstats or not hiddenStats then return false, "Stats not found" end

    local power = leaderstats:FindFirstChild("⚡ Power")
    local level = leaderstats:FindFirstChild("🏆 Level")
    local maxForm = hiddenStats:FindFirstChild("MaxForm")

    if not power or not level or not maxForm then return false, "Stats not found" end

    -- Check if already unlocked
    if maxForm.Value >= formLevel then
        return false, "Form already unlocked"
    end

    -- Check if previous form is unlocked
    if maxForm.Value < formLevel - 1 then
        return false, "Unlock previous form first"
    end

    -- Check requirements
    if power.Value < form.requiredPower then
        return false, "Need " .. form.requiredPower .. " Power"
    end

    if level.Value < form.requiredLevel then
        return false, "Need Level " .. form.requiredLevel
    end

    return true, "Can unlock"
end

-- Check if player can transform
local function canTransform(player, formLevel)
    local form = TRANSFORMATIONS[formLevel]
    if not form then return false, "Invalid form" end

    local hiddenStats = player:FindFirstChild("HiddenStats")
    if not hiddenStats then return false, "Stats not found" end

    local maxForm = hiddenStats:FindFirstChild("MaxForm")
    local currentForm = hiddenStats:FindFirstChild("CurrentForm")
    local ki = hiddenStats:FindFirstChild("Ki")

    if not maxForm or not currentForm or not ki then return false, "Stats not found" end

    -- Check if form is unlocked
    if formLevel > maxForm.Value then
        return false, "Form not unlocked"
    end

    -- Check if already in this form
    if currentForm.Value == formLevel then
        return false, "Already in this form"
    end

    -- Check Ki requirement (need at least 20 Ki to transform)
    if ki.Value < 20 then
        return false, "Not enough Ki to transform"
    end

    return true, "Can transform"
end

-- Apply transformation effects
local function applyTransformationEffects(player, formLevel)
    local form = TRANSFORMATIONS[formLevel]
    local character = player.Character
    if not form or not character then return end

    local humanoid = character:FindFirstChild("Humanoid")
    local hiddenStats = player:FindFirstChild("HiddenStats")

    if humanoid and hiddenStats then
        -- Update damage multiplier
        local damageMult = hiddenStats:FindFirstChild("DamageMultiplier")
        if damageMult then
            damageMult.Value = form.powerMultiplier
        end

        -- Update speed
        humanoid.WalkSpeed = 16 * form.speedMultiplier
    end
end

-- Remove transformation effects
local function removeTransformationEffects(player)
    local character = player.Character
    local hiddenStats = player:FindFirstChild("HiddenStats")

    if character then
        local humanoid = character:FindFirstChild("Humanoid")
        if humanoid then
            humanoid.WalkSpeed = 16
        end
    end

    if hiddenStats then
        local damageMult = hiddenStats:FindFirstChild("DamageMultiplier")
        if damageMult then
            damageMult.Value = 1
        end
    end
end

-- ========================
-- EVENT HANDLERS
-- ========================

-- Unlock new form
unlockFormEvent.OnServerEvent:Connect(function(player, formLevel)
    local canUnlock, message = canUnlockForm(player, formLevel)

    if canUnlock then
        local hiddenStats = player:FindFirstChild("HiddenStats")
        local maxForm = hiddenStats:FindFirstChild("MaxForm")

        maxForm.Value = formLevel

        local form = TRANSFORMATIONS[formLevel]
        print("🔓 " .. player.Name .. " unlocked " .. form.name .. "!")

        transformFeedbackEvent:FireClient(player, {
            success = true,
            action = "unlock",
            formLevel = formLevel,
            formName = form.name
        })
    else
        transformFeedbackEvent:FireClient(player, {
            success = false,
            action = "unlock",
            error = message
        })
    end
end)

-- Transform
transformEvent.OnServerEvent:Connect(function(player, formLevel)
    local canDo, message = canTransform(player, formLevel)

    if canDo then
        local hiddenStats = player:FindFirstChild("HiddenStats")
        local currentForm = hiddenStats:FindFirstChild("CurrentForm")

        currentForm.Value = formLevel
        activeTransformations[player.UserId] = formLevel

        applyTransformationEffects(player, formLevel)

        local form = TRANSFORMATIONS[formLevel]
        print("⚡ " .. player.Name .. " transformed to " .. form.name .. "!")

        -- Notify all clients about transformation (for visual effects)
        transformFeedbackEvent:FireAllClients({
            action = "transform",
            player = player,
            formLevel = formLevel,
            formName = form.name,
            auraColor = form.auraColor,
            hairColor = form.hairColor
        })
    else
        transformFeedbackEvent:FireClient(player, {
            success = false,
            action = "transform",
            error = message
        })
    end
end)

-- De-transform
deTransformEvent.OnServerEvent:Connect(function(player)
    local hiddenStats = player:FindFirstChild("HiddenStats")
    if not hiddenStats then return end

    local currentForm = hiddenStats:FindFirstChild("CurrentForm")
    if not currentForm or currentForm.Value == 0 then return end

    currentForm.Value = 0
    activeTransformations[player.UserId] = nil

    removeTransformationEffects(player)

    print("⬇️ " .. player.Name .. " returned to Base form")

    transformFeedbackEvent:FireAllClients({
        action = "deTransform",
        player = player
    })
end)

-- ========================
-- KI DRAIN LOOP
-- ========================

spawn(function()
    while true do
        wait(1)

        for userId, formLevel in pairs(activeTransformations) do
            local player = Players:GetPlayerByUserId(userId)
            if player then
                local hiddenStats = player:FindFirstChild("HiddenStats")
                if hiddenStats then
                    local ki = hiddenStats:FindFirstChild("Ki")
                    local currentForm = hiddenStats:FindFirstChild("CurrentForm")

                    if ki and currentForm then
                        local form = TRANSFORMATIONS[formLevel]
                        if form then
                            -- Drain Ki
                            ki.Value = ki.Value - form.kiDrainPerSecond

                            -- Force de-transform if out of Ki
                            if ki.Value <= 0 then
                                ki.Value = 0
                                currentForm.Value = 0
                                activeTransformations[userId] = nil
                                removeTransformationEffects(player)

                                print("💫 " .. player.Name .. " ran out of Ki!")

                                transformFeedbackEvent:FireAllClients({
                                    action = "deTransform",
                                    player = player,
                                    reason = "outOfKi"
                                })
                            end
                        end
                    end
                end
            else
                -- Player left, remove from tracking
                activeTransformations[userId] = nil
            end
        end
    end
end)

-- ========================
-- PLAYER EVENTS
-- ========================

Players.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(function(character)
        -- Re-apply transformation effects when character respawns
        wait(1) -- Wait for character to load

        local hiddenStats = player:FindFirstChild("HiddenStats")
        if hiddenStats then
            local currentForm = hiddenStats:FindFirstChild("CurrentForm")
            if currentForm and currentForm.Value > 0 then
                applyTransformationEffects(player, currentForm.Value)

                local form = TRANSFORMATIONS[currentForm.Value]
                transformFeedbackEvent:FireAllClients({
                    action = "transform",
                    player = player,
                    formLevel = currentForm.Value,
                    formName = form.name,
                    auraColor = form.auraColor,
                    hairColor = form.hairColor
                })
            end
        end
    end)
end)

Players.PlayerRemoving:Connect(function(player)
    activeTransformations[player.UserId] = nil
end)

-- Make transformations config available globally
_G.TRANSFORMATIONS = TRANSFORMATIONS

print("🌟 Transformation system loaded!")
print("   Available forms: Base, SSJ, SSJ2, SSJ3, SSJGod, SSJBlue, UI Sign, MUI")
