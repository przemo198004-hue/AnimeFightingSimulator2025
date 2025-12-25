-- /ServerScriptService/monetization_system.lua
-- Purpose: Handle Game Passes, Developer Products, and Premium benefits
-- NOT for: GUI shop display (handled on client)

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Get RemoteEvents folder
local remoteEvents = ReplicatedStorage:WaitForChild("RemoteEvents")

-- Create monetization events
local purchasePassEvent = Instance.new("RemoteEvent")
purchasePassEvent.Name = "PurchasePassEvent"
purchasePassEvent.Parent = remoteEvents

local purchaseProductEvent = Instance.new("RemoteEvent")
purchaseProductEvent.Name = "PurchaseProductEvent"
purchaseProductEvent.Parent = remoteEvents

local purchaseFeedbackEvent = Instance.new("RemoteEvent")
purchaseFeedbackEvent.Name = "PurchaseFeedbackEvent"
purchaseFeedbackEvent.Parent = remoteEvents

local checkOwnershipEvent = Instance.new("RemoteFunction")
checkOwnershipEvent.Name = "CheckOwnershipEvent"
checkOwnershipEvent.Parent = remoteEvents

-- ================================
-- GAME PASSES CONFIGURATION
-- ================================
-- IMPORTANT: Replace 0 with REAL Game Pass IDs from Roblox!

local GAME_PASSES = {
    -- VIP Pass - Best seller
    VIP = {
        id = 0, -- REPLACE WITH REAL ID
        name = "VIP Status",
        price = 399,
        description = "+2x Training, +2x Coins, +VIP Badge, +VIP Area Access",
        benefits = {
            trainingMultiplier = 2,
            coinsMultiplier = 2,
            vipAccess = true,
            badge = "VIP"
        }
    },

    -- 2x Training Speed
    TRAINING_BOOST = {
        id = 0, -- REPLACE WITH REAL ID
        name = "2x Training Speed",
        price = 199,
        description = "Train 2x faster in all areas permanently",
        benefits = {
            trainingMultiplier = 2
        }
    },

    -- 2x Damage
    DAMAGE_BOOST = {
        id = 0, -- REPLACE WITH REAL ID
        name = "2x Damage",
        price = 249,
        description = "Deal 2x damage in all attacks permanently",
        benefits = {
            damageMultiplier = 2
        }
    },

    -- Instant Transformation
    INSTANT_TRANSFORM = {
        id = 0, -- REPLACE WITH REAL ID
        name = "Instant Transform",
        price = 149,
        description = "No Ki drain while transformed",
        benefits = {
            noKiDrain = true
        }
    },

    -- Auto Train
    AUTO_TRAIN = {
        id = 0, -- REPLACE WITH REAL ID
        name = "Auto Train",
        price = 299,
        description = "Train automatically even while AFK",
        benefits = {
            autoTrain = true
        }
    },

    -- Unlock All Forms
    ALL_FORMS = {
        id = 0, -- REPLACE WITH REAL ID
        name = "Unlock All Forms",
        price = 799,
        description = "Instantly unlock SSJ, SSJ2, SSJ3, God, Blue, UI",
        benefits = {
            unlockAllForms = true,
            maxForm = 7
        }
    },

    -- Premium Arena Access
    PREMIUM_ARENA = {
        id = 0, -- REPLACE WITH REAL ID
        name = "Premium Arena",
        price = 149,
        description = "Access exclusive 1v1 arena with better rewards",
        benefits = {
            premiumArena = true,
            arenaRewardMultiplier = 1.5
        }
    }
}

-- ================================
-- DEVELOPER PRODUCTS CONFIGURATION
-- ================================

local DEVELOPER_PRODUCTS = {
    -- Coins packages
    COINS_1000 = {
        id = 0, -- REPLACE WITH REAL ID
        name = "1,000 Coins",
        price = 49,
        reward = {coins = 1000}
    },
    COINS_5000 = {
        id = 0, -- REPLACE WITH REAL ID
        name = "5,000 Coins",
        price = 199,
        reward = {coins = 5000}
    },
    COINS_25000 = {
        id = 0, -- REPLACE WITH REAL ID
        name = "25,000 Coins",
        price = 799,
        reward = {coins = 25000}
    },

    -- Gems packages
    GEMS_100 = {
        id = 0, -- REPLACE WITH REAL ID
        name = "100 Gems",
        price = 99,
        reward = {gems = 100}
    },
    GEMS_500 = {
        id = 0, -- REPLACE WITH REAL ID
        name = "500 Gems",
        price = 399,
        reward = {gems = 500}
    },

    -- Power boosts
    POWER_10000 = {
        id = 0, -- REPLACE WITH REAL ID
        name = "+10,000 Power",
        price = 149,
        reward = {power = 10000}
    },
    POWER_100000 = {
        id = 0, -- REPLACE WITH REAL ID
        name = "+100,000 Power",
        price = 999,
        reward = {power = 100000}
    },

    -- Ki refill
    KI_REFILL = {
        id = 0, -- REPLACE WITH REAL ID
        name = "Full Ki Refill",
        price = 25,
        reward = {kiRefill = true}
    },

    -- 2x XP (1 hour)
    XP_BOOST_1H = {
        id = 0, -- REPLACE WITH REAL ID
        name = "2x XP (1 Hour)",
        price = 49,
        reward = {xpBoost = 2, duration = 3600}
    },

    -- Skip Level
    SKIP_LEVEL = {
        id = 0, -- REPLACE WITH REAL ID
        name = "Skip 10 Levels",
        price = 199,
        reward = {levels = 10}
    }
}

-- Track active boosts
local activeBoosts = {}

-- ================================
-- HELPER FUNCTIONS
-- ================================

-- Check if player owns game pass
local function ownsGamePass(player, passName)
    local pass = GAME_PASSES[passName]
    if not pass or pass.id == 0 then return false end

    local success, result = pcall(function()
        return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
    end)

    return success and result
end

-- Apply game pass benefits
local function applyGamePassBenefits(player)
    local hiddenStats = player:FindFirstChild("HiddenStats")
    if not hiddenStats then return end

    local trainingMult = hiddenStats:FindFirstChild("TrainingMultiplier")
    local damageMult = hiddenStats:FindFirstChild("DamageMultiplier")
    local maxForm = hiddenStats:FindFirstChild("MaxForm")

    local totalTrainingMult = 1
    local totalDamageMult = 1

    -- Check each game pass
    for passName, pass in pairs(GAME_PASSES) do
        if ownsGamePass(player, passName) then
            local benefits = pass.benefits

            -- Training multiplier
            if benefits.trainingMultiplier then
                totalTrainingMult = totalTrainingMult * benefits.trainingMultiplier
            end

            -- Damage multiplier
            if benefits.damageMultiplier then
                totalDamageMult = totalDamageMult * benefits.damageMultiplier
            end

            -- Unlock all forms
            if benefits.unlockAllForms and benefits.maxForm then
                if maxForm and maxForm.Value < benefits.maxForm then
                    maxForm.Value = benefits.maxForm
                    print("🔓 " .. player.Name .. " unlocked all forms via Game Pass!")
                end
            end

            print("✅ " .. player.Name .. " has Game Pass: " .. pass.name)
        end
    end

    -- Apply multipliers
    if trainingMult then
        trainingMult.Value = totalTrainingMult
    end

    -- Damage mult is applied differently (in combat system)
    -- Store as attribute for combat system to read
    player:SetAttribute("GamePassDamageMultiplier", totalDamageMult)
end

-- Apply developer product reward
local function applyProductReward(player, productName)
    local product = nil

    -- Find product by name or id
    for name, prod in pairs(DEVELOPER_PRODUCTS) do
        if name == productName then
            product = prod
            break
        end
    end

    if not product then return false end

    local leaderstats = player:FindFirstChild("leaderstats")
    local hiddenStats = player:FindFirstChild("HiddenStats")
    if not leaderstats or not hiddenStats then return false end

    local reward = product.reward

    -- Coins
    if reward.coins then
        local coins = hiddenStats:FindFirstChild("Coins")
        if coins then
            coins.Value = coins.Value + reward.coins
            print("💰 " .. player.Name .. " received " .. reward.coins .. " coins!")
        end
    end

    -- Gems
    if reward.gems then
        local gems = hiddenStats:FindFirstChild("Gems")
        if gems then
            gems.Value = gems.Value + reward.gems
            print("💎 " .. player.Name .. " received " .. reward.gems .. " gems!")
        end
    end

    -- Power
    if reward.power then
        local power = leaderstats:FindFirstChild("⚡ Power")
        if power then
            power.Value = power.Value + reward.power
            print("⚡ " .. player.Name .. " received " .. reward.power .. " power!")
        end
    end

    -- Ki refill
    if reward.kiRefill then
        local ki = hiddenStats:FindFirstChild("Ki")
        local maxKi = hiddenStats:FindFirstChild("MaxKi")
        if ki and maxKi then
            ki.Value = maxKi.Value
            print("🔋 " .. player.Name .. " refilled Ki!")
        end
    end

    -- XP boost
    if reward.xpBoost and reward.duration then
        if not activeBoosts[player.UserId] then
            activeBoosts[player.UserId] = {}
        end

        activeBoosts[player.UserId].xpBoost = {
            multiplier = reward.xpBoost,
            endTime = tick() + reward.duration
        }

        print("⬆️ " .. player.Name .. " activated " .. reward.xpBoost .. "x XP boost!")
    end

    -- Skip levels
    if reward.levels then
        local level = leaderstats:FindFirstChild("🏆 Level")
        if level then
            level.Value = level.Value + reward.levels
            print("🎉 " .. player.Name .. " skipped " .. reward.levels .. " levels!")
        end
    end

    return true
end

-- ================================
-- MARKETPLACE EVENT HANDLERS
-- ================================

-- Process receipt (for Developer Products)
MarketplaceService.ProcessReceipt = function(receiptInfo)
    local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
    if not player then
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end

    -- Find product by ID
    local productName = nil
    for name, product in pairs(DEVELOPER_PRODUCTS) do
        if product.id == receiptInfo.ProductId then
            productName = name
            break
        end
    end

    if productName then
        local success = applyProductReward(player, productName)
        if success then
            print("💳 " .. player.Name .. " purchased: " .. productName)
            purchaseFeedbackEvent:FireClient(player, {
                success = true,
                productName = productName,
                type = "product"
            })
            return Enum.ProductPurchaseDecision.PurchaseGranted
        end
    end

    return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- Game Pass purchased event
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
    if wasPurchased then
        -- Find pass name
        local passName = nil
        for name, pass in pairs(GAME_PASSES) do
            if pass.id == passId then
                passName = name
                break
            end
        end

        if passName then
            print("🎫 " .. player.Name .. " purchased Game Pass: " .. passName)
            applyGamePassBenefits(player)

            purchaseFeedbackEvent:FireClient(player, {
                success = true,
                passName = passName,
                type = "gamepass"
            })
        end
    end
end)

-- ================================
-- REMOTE EVENT HANDLERS
-- ================================

-- Prompt game pass purchase
purchasePassEvent.OnServerEvent:Connect(function(player, passName)
    local pass = GAME_PASSES[passName]
    if pass and pass.id > 0 then
        MarketplaceService:PromptGamePassPurchase(player, pass.id)
    else
        purchaseFeedbackEvent:FireClient(player, {
            error = "Game Pass not configured"
        })
    end
end)

-- Prompt product purchase
purchaseProductEvent.OnServerEvent:Connect(function(player, productName)
    local product = DEVELOPER_PRODUCTS[productName]
    if product and product.id > 0 then
        MarketplaceService:PromptProductPurchase(player, product.id)
    else
        purchaseFeedbackEvent:FireClient(player, {
            error = "Product not configured"
        })
    end
end)

-- Check ownership
checkOwnershipEvent.OnServerInvoke = function(player, passName)
    return ownsGamePass(player, passName)
end

-- ================================
-- PLAYER EVENTS
-- ================================

Players.PlayerAdded:Connect(function(player)
    -- Wait for stats to load
    player.CharacterAdded:Wait()
    wait(2)

    -- Apply game pass benefits
    applyGamePassBenefits(player)
end)

Players.PlayerRemoving:Connect(function(player)
    activeBoosts[player.UserId] = nil
end)

-- ================================
-- XP BOOST CHECKER
-- ================================

spawn(function()
    while true do
        wait(10)

        for userId, boosts in pairs(activeBoosts) do
            if boosts.xpBoost then
                if tick() > boosts.xpBoost.endTime then
                    local player = Players:GetPlayerByUserId(userId)
                    if player then
                        print("⏰ " .. player.Name .. "'s XP boost expired")
                        purchaseFeedbackEvent:FireClient(player, {
                            notification = "Your XP boost has expired!"
                        })
                    end
                    boosts.xpBoost = nil
                end
            end
        end
    end
end)

-- Make data available globally
_G.GAME_PASSES = GAME_PASSES
_G.DEVELOPER_PRODUCTS = DEVELOPER_PRODUCTS
_G.OwnsGamePass = ownsGamePass
_G.ActiveBoosts = activeBoosts

print("💳 Monetization system loaded!")
print("   Game Passes: " .. #({next(GAME_PASSES)}) .. " available")
print("   Developer Products: " .. #({next(DEVELOPER_PRODUCTS)}) .. " available")
print("")
print("⚠️ IMPORTANT: Replace all Game Pass and Product IDs with real ones!")
