-- /ServerScriptService/combat_system.lua
-- Purpose: Handle all combat mechanics - attacks, combos, damage, Ki blasts
-- NOT for: Client-side animations (those are in LocalScripts)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")

-- Create RemoteEvents folder if not exists
local remoteEvents = ReplicatedStorage:FindFirstChild("RemoteEvents")
if not remoteEvents then
    remoteEvents = Instance.new("Folder")
    remoteEvents.Name = "RemoteEvents"
    remoteEvents.Parent = ReplicatedStorage
end

-- Combat Remote Events
local punchEvent = Instance.new("RemoteEvent")
punchEvent.Name = "PunchEvent"
punchEvent.Parent = remoteEvents

local kiBlastEvent = Instance.new("RemoteEvent")
kiBlastEvent.Name = "KiBlastEvent"
kiBlastEvent.Parent = remoteEvents

local specialAttackEvent = Instance.new("RemoteEvent")
specialAttackEvent.Name = "SpecialAttackEvent"
specialAttackEvent.Parent = remoteEvents

local damageEvent = Instance.new("RemoteEvent")
damageEvent.Name = "DamageEvent"
damageEvent.Parent = remoteEvents

local levelUpEvent = Instance.new("RemoteEvent")
levelUpEvent.Name = "LevelUpEvent"
levelUpEvent.Parent = remoteEvents

local combatFeedbackEvent = Instance.new("RemoteEvent")
combatFeedbackEvent.Name = "CombatFeedbackEvent"
combatFeedbackEvent.Parent = remoteEvents

-- Combat configuration
local COMBAT_CONFIG = {
    -- Basic punch
    PUNCH_DAMAGE = 5,
    PUNCH_COOLDOWN = 0.5,
    PUNCH_RANGE = 5,

    -- Ki blast
    KI_BLAST_DAMAGE = 15,
    KI_BLAST_COST = 10,
    KI_BLAST_COOLDOWN = 1,
    KI_BLAST_SPEED = 100,
    KI_BLAST_RANGE = 50,

    -- Special attacks
    KAMEHAMEHA_DAMAGE = 50,
    KAMEHAMEHA_COST = 40,
    KAMEHAMEHA_COOLDOWN = 5,

    SPIRIT_BOMB_DAMAGE = 100,
    SPIRIT_BOMB_COST = 80,
    SPIRIT_BOMB_COOLDOWN = 15,

    -- Combo system
    COMBO_WINDOW = 1.5, -- seconds to chain combo
    COMBO_MULTIPLIER = 0.2, -- extra damage per combo hit
    MAX_COMBO = 10,

    -- XP and rewards
    XP_PER_HIT = 1,
    XP_PER_KILL = 25,
    COINS_PER_KILL = 10
}

-- Player cooldowns tracking
local playerCooldowns = {}
local playerCombos = {}

-- Initialize player cooldowns
local function initPlayerCooldowns(player)
    playerCooldowns[player.UserId] = {
        punch = 0,
        kiBlast = 0,
        kamehameha = 0,
        spiritBomb = 0
    }
    playerCombos[player.UserId] = {
        count = 0,
        lastHitTime = 0,
        target = nil
    }
end

-- Check if player can use ability (cooldown check)
local function canUseAbility(player, abilityName, cooldown)
    local cooldowns = playerCooldowns[player.UserId]
    if not cooldowns then
        initPlayerCooldowns(player)
        cooldowns = playerCooldowns[player.UserId]
    end

    local currentTime = tick()
    if currentTime - cooldowns[abilityName] >= cooldown then
        cooldowns[abilityName] = currentTime
        return true
    end
    return false
end

-- Calculate damage with stats and multipliers
local function calculateDamage(attacker, baseDamage)
    local leaderstats = attacker:FindFirstChild("leaderstats")
    local hiddenStats = attacker:FindFirstChild("HiddenStats")
    if not leaderstats or not hiddenStats then return baseDamage end

    local power = leaderstats:FindFirstChild("⚡ Power")
    local damageMult = hiddenStats:FindFirstChild("DamageMultiplier")
    local currentForm = hiddenStats:FindFirstChild("CurrentForm")

    local totalDamage = baseDamage

    -- Power bonus (1% per power point)
    if power then
        totalDamage = totalDamage * (1 + power.Value / 100)
    end

    -- Damage multiplier from game passes
    if damageMult then
        totalDamage = totalDamage * damageMult.Value
    end

    -- Transformation bonus (50% per form level)
    if currentForm and currentForm.Value > 0 then
        totalDamage = totalDamage * (1 + currentForm.Value * 0.5)
    end

    return math.floor(totalDamage)
end

-- Calculate defense reduction
local function calculateDefenseReduction(target, damage)
    local hiddenStats = target:FindFirstChild("HiddenStats")
    if not hiddenStats then return damage end

    local defense = hiddenStats:FindFirstChild("Defense")
    if defense then
        -- Defense reduces damage (diminishing returns)
        local reduction = defense.Value / (defense.Value + 100)
        return math.floor(damage * (1 - reduction))
    end

    return damage
end

-- Update combo
local function updateCombo(attacker, target)
    local combo = playerCombos[attacker.UserId]
    if not combo then
        initPlayerCooldowns(attacker)
        combo = playerCombos[attacker.UserId]
    end

    local currentTime = tick()

    -- Reset combo if target changed or timeout
    if combo.target ~= target or currentTime - combo.lastHitTime > COMBAT_CONFIG.COMBO_WINDOW then
        combo.count = 1
    else
        combo.count = math.min(combo.count + 1, COMBAT_CONFIG.MAX_COMBO)
    end

    combo.target = target
    combo.lastHitTime = currentTime

    return combo.count
end

-- Apply damage to target
local function applyDamage(attacker, target, baseDamage, attackType)
    local character = target.Character
    if not character then return end

    local humanoid = character:FindFirstChild("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return end

    -- Calculate final damage
    local damage = calculateDamage(attacker, baseDamage)
    damage = calculateDefenseReduction(target, damage)

    -- Apply combo bonus
    local comboCount = updateCombo(attacker, target)
    local comboBonus = 1 + (comboCount - 1) * COMBAT_CONFIG.COMBO_MULTIPLIER
    damage = math.floor(damage * comboBonus)

    -- Apply damage
    humanoid:TakeDamage(damage)

    -- Send feedback to attacker
    combatFeedbackEvent:FireClient(attacker, {
        damage = damage,
        combo = comboCount,
        attackType = attackType,
        targetName = target.Name
    })

    -- Send feedback to target
    combatFeedbackEvent:FireClient(target, {
        damage = damage,
        attackerName = attacker.Name,
        attackType = attackType
    })

    -- Give XP to attacker
    local hiddenStats = attacker:FindFirstChild("HiddenStats")
    if hiddenStats then
        local xp = hiddenStats:FindFirstChild("XP")
        if xp then
            xp.Value = xp.Value + COMBAT_CONFIG.XP_PER_HIT
            if _G.CheckLevelUp then
                _G.CheckLevelUp(attacker)
            end
        end
    end

    -- Check for kill
    if humanoid.Health <= 0 then
        handleKill(attacker, target)
    end

    print("⚔️ " .. attacker.Name .. " dealt " .. damage .. " damage to " .. target.Name .. " (Combo: " .. comboCount .. "x)")
end

-- Handle player kill
local function handleKill(attacker, target)
    -- Update wins/losses
    local attackerLeaderstats = attacker:FindFirstChild("leaderstats")
    local targetHiddenStats = target:FindFirstChild("HiddenStats")

    if attackerLeaderstats then
        local wins = attackerLeaderstats:FindFirstChild("🥊 Wins")
        if wins then
            wins.Value = wins.Value + 1
        end
    end

    if targetHiddenStats then
        local losses = targetHiddenStats:FindFirstChild("Losses")
        if losses then
            losses.Value = losses.Value + 1
        end
    end

    -- Give rewards to attacker
    local attackerHiddenStats = attacker:FindFirstChild("HiddenStats")
    if attackerHiddenStats then
        local xp = attackerHiddenStats:FindFirstChild("XP")
        local coins = attackerHiddenStats:FindFirstChild("Coins")

        if xp then
            xp.Value = xp.Value + COMBAT_CONFIG.XP_PER_KILL
            if _G.CheckLevelUp then
                _G.CheckLevelUp(attacker)
            end
        end

        if coins then
            coins.Value = coins.Value + COMBAT_CONFIG.COINS_PER_KILL
        end
    end

    -- Reset combo
    playerCombos[attacker.UserId].count = 0

    print("💀 " .. attacker.Name .. " defeated " .. target.Name .. "!")
end

-- Find nearest target in range
local function findTarget(attacker, range)
    local character = attacker.Character
    if not character then return nil end

    local hrp = character:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end

    local nearestTarget = nil
    local nearestDistance = range

    for _, player in pairs(Players:GetPlayers()) do
        if player ~= attacker and player.Character then
            local targetHRP = player.Character:FindFirstChild("HumanoidRootPart")
            local targetHumanoid = player.Character:FindFirstChild("Humanoid")

            if targetHRP and targetHumanoid and targetHumanoid.Health > 0 then
                local distance = (hrp.Position - targetHRP.Position).Magnitude
                if distance < nearestDistance then
                    nearestDistance = distance
                    nearestTarget = player
                end
            end
        end
    end

    return nearestTarget
end

-- Use Ki (check and consume)
local function useKi(player, amount)
    local hiddenStats = player:FindFirstChild("HiddenStats")
    if not hiddenStats then return false end

    local ki = hiddenStats:FindFirstChild("Ki")
    if not ki or ki.Value < amount then
        combatFeedbackEvent:FireClient(player, {
            error = "Not enough Ki!",
            required = amount,
            current = ki and ki.Value or 0
        })
        return false
    end

    ki.Value = ki.Value - amount
    return true
end

-- =====================
-- COMBAT EVENT HANDLERS
-- =====================

-- Punch attack
punchEvent.OnServerEvent:Connect(function(player)
    if not canUseAbility(player, "punch", COMBAT_CONFIG.PUNCH_COOLDOWN) then
        return
    end

    local target = findTarget(player, COMBAT_CONFIG.PUNCH_RANGE)
    if target then
        applyDamage(player, target, COMBAT_CONFIG.PUNCH_DAMAGE, "punch")
    end
end)

-- Ki Blast attack
kiBlastEvent.OnServerEvent:Connect(function(player, direction)
    if not canUseAbility(player, "kiBlast", COMBAT_CONFIG.KI_BLAST_COOLDOWN) then
        return
    end

    if not useKi(player, COMBAT_CONFIG.KI_BLAST_COST) then
        return
    end

    local character = player.Character
    if not character then return end

    local hrp = character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    -- Create Ki blast projectile
    local kiBlast = Instance.new("Part")
    kiBlast.Name = "KiBlast"
    kiBlast.Shape = Enum.PartType.Ball
    kiBlast.Size = Vector3.new(2, 2, 2)
    kiBlast.Material = Enum.Material.Neon
    kiBlast.BrickColor = BrickColor.new("Bright yellow")
    kiBlast.CanCollide = false
    kiBlast.Anchored = false
    kiBlast.Position = hrp.Position + direction * 3
    kiBlast.Parent = workspace

    -- Add glow effect
    local light = Instance.new("PointLight")
    light.Color = Color3.fromRGB(255, 255, 0)
    light.Brightness = 2
    light.Range = 10
    light.Parent = kiBlast

    -- Add velocity
    local bodyVelocity = Instance.new("BodyVelocity")
    bodyVelocity.Velocity = direction * COMBAT_CONFIG.KI_BLAST_SPEED
    bodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bodyVelocity.Parent = kiBlast

    -- Track hits
    local hasHit = false

    kiBlast.Touched:Connect(function(hit)
        if hasHit then return end

        -- Ignore attacker
        if hit:IsDescendantOf(character) then return end

        -- Check if hit a player
        local hitPlayer = Players:GetPlayerFromCharacter(hit.Parent)
        if hitPlayer and hitPlayer ~= player then
            hasHit = true
            applyDamage(player, hitPlayer, COMBAT_CONFIG.KI_BLAST_DAMAGE, "kiBlast")
            kiBlast:Destroy()
        elseif not hit:IsDescendantOf(Players) then
            -- Hit terrain or object
            hasHit = true
            kiBlast:Destroy()
        end
    end)

    -- Auto destroy after time
    Debris:AddItem(kiBlast, COMBAT_CONFIG.KI_BLAST_RANGE / COMBAT_CONFIG.KI_BLAST_SPEED)

    print("💥 " .. player.Name .. " fired Ki Blast!")
end)

-- Special Attack (Kamehameha, Spirit Bomb, etc.)
specialAttackEvent.OnServerEvent:Connect(function(player, attackType, direction)
    local config = nil
    local cooldownName = nil

    if attackType == "kamehameha" then
        config = {
            damage = COMBAT_CONFIG.KAMEHAMEHA_DAMAGE,
            cost = COMBAT_CONFIG.KAMEHAMEHA_COST,
            cooldown = COMBAT_CONFIG.KAMEHAMEHA_COOLDOWN
        }
        cooldownName = "kamehameha"
    elseif attackType == "spiritBomb" then
        config = {
            damage = COMBAT_CONFIG.SPIRIT_BOMB_DAMAGE,
            cost = COMBAT_CONFIG.SPIRIT_BOMB_COST,
            cooldown = COMBAT_CONFIG.SPIRIT_BOMB_COOLDOWN
        }
        cooldownName = "spiritBomb"
    else
        return
    end

    if not canUseAbility(player, cooldownName, config.cooldown) then
        combatFeedbackEvent:FireClient(player, {
            error = "Ability on cooldown!"
        })
        return
    end

    if not useKi(player, config.cost) then
        return
    end

    local character = player.Character
    if not character then return end

    local hrp = character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    -- Create beam attack
    local beam = Instance.new("Part")
    beam.Name = attackType
    beam.Shape = Enum.PartType.Cylinder
    beam.Size = Vector3.new(50, 3, 3)
    beam.Material = Enum.Material.Neon
    beam.CanCollide = false
    beam.Anchored = true

    if attackType == "kamehameha" then
        beam.BrickColor = BrickColor.new("Cyan")
    else
        beam.BrickColor = BrickColor.new("Bright orange")
    end

    -- Position beam
    local beamCF = CFrame.new(hrp.Position, hrp.Position + direction) * CFrame.new(0, 0, -25) * CFrame.Angles(0, 0, math.rad(90))
    beam.CFrame = beamCF
    beam.Parent = workspace

    -- Add light
    local light = Instance.new("PointLight")
    light.Color = beam.BrickColor.Color
    light.Brightness = 5
    light.Range = 30
    light.Parent = beam

    -- Check for hits in beam area
    local hitPlayers = {}

    for _, otherPlayer in pairs(Players:GetPlayers()) do
        if otherPlayer ~= player and otherPlayer.Character then
            local otherHRP = otherPlayer.Character:FindFirstChild("HumanoidRootPart")
            if otherHRP then
                -- Simple ray check along beam direction
                local toTarget = otherHRP.Position - hrp.Position
                local distance = toTarget.Magnitude
                local dotProduct = toTarget.Unit:Dot(direction)

                if dotProduct > 0.8 and distance < 55 then
                    table.insert(hitPlayers, otherPlayer)
                end
            end
        end
    end

    -- Apply damage to all hit players
    for _, hitPlayer in pairs(hitPlayers) do
        applyDamage(player, hitPlayer, config.damage, attackType)
    end

    print("🔥 " .. player.Name .. " used " .. attackType .. "! Hit " .. #hitPlayers .. " players!")

    -- Destroy beam after short time
    Debris:AddItem(beam, 1)
end)

-- Player initialization
Players.PlayerAdded:Connect(function(player)
    initPlayerCooldowns(player)
end)

Players.PlayerRemoving:Connect(function(player)
    playerCooldowns[player.UserId] = nil
    playerCombos[player.UserId] = nil
end)

-- Ki regeneration loop
spawn(function()
    while true do
        wait(1)
        for _, player in pairs(Players:GetPlayers()) do
            local hiddenStats = player:FindFirstChild("HiddenStats")
            if hiddenStats then
                local ki = hiddenStats:FindFirstChild("Ki")
                local maxKi = hiddenStats:FindFirstChild("MaxKi")
                if ki and maxKi then
                    -- Regenerate 2 Ki per second
                    ki.Value = math.min(ki.Value + 2, maxKi.Value)
                end
            end
        end
    end
end)

print("⚔️ Combat system loaded!")
