-- /ServerScriptService/data_store_system.lua
-- Purpose: Save and load player data using DataStoreService
-- NOT for: Temporary session data

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- DataStores
local playerDataStore = DataStoreService:GetDataStore("AnimeFighter_PlayerData_v2")
local backupDataStore = DataStoreService:GetDataStore("AnimeFighter_Backup_v1")

-- Get RemoteEvents folder
local remoteEvents = ReplicatedStorage:WaitForChild("RemoteEvents")

local dataFeedbackEvent = Instance.new("RemoteEvent")
dataFeedbackEvent.Name = "DataFeedbackEvent"
dataFeedbackEvent.Parent = remoteEvents

-- ================================
-- DATA TEMPLATE
-- ================================

local DATA_TEMPLATE = {
    -- Visible stats
    Power = 0,
    Level = 1,
    Wins = 0,

    -- Hidden stats
    Defense = 0,
    Speed = 0,
    Ki = 100,
    MaxKi = 100,
    XP = 0,
    Coins = 0,
    Gems = 0,
    Losses = 0,

    -- Transformation
    CurrentForm = 0,
    MaxForm = 0,

    -- Multipliers
    TrainingMultiplier = 1,
    DamageMultiplier = 1,

    -- Metadata
    PlayTime = 0,
    LastLogin = 0,
    TotalLogins = 0,
    DataVersion = 2
}

-- Session data tracking
local sessionData = {}
local dataLoaded = {}
local saveQueue = {}

-- ================================
-- HELPER FUNCTIONS
-- ================================

-- Deep copy table
local function deepCopy(original)
    local copy = {}
    for key, value in pairs(original) do
        if type(value) == "table" then
            copy[key] = deepCopy(value)
        else
            copy[key] = value
        end
    end
    return copy
end

-- Merge saved data with template (handles missing keys)
local function mergeWithTemplate(savedData)
    local merged = deepCopy(DATA_TEMPLATE)

    if savedData then
        for key, value in pairs(savedData) do
            if merged[key] ~= nil then
                merged[key] = value
            end
        end
    end

    return merged
end

-- Get data key for player
local function getDataKey(player)
    return "Player_" .. player.UserId
end

-- ================================
-- LOAD DATA
-- ================================

local function loadPlayerData(player)
    local dataKey = getDataKey(player)
    local data = nil
    local success = false
    local attempts = 0
    local maxAttempts = 3

    -- Retry loop
    while attempts < maxAttempts and not success do
        attempts = attempts + 1

        local loadSuccess, loadResult = pcall(function()
            return playerDataStore:GetAsync(dataKey)
        end)

        if loadSuccess then
            data = loadResult
            success = true
        else
            warn("⚠️ Failed to load data for " .. player.Name .. " (Attempt " .. attempts .. "): " .. tostring(loadResult))
            wait(1)
        end
    end

    -- If all attempts failed, try backup
    if not success then
        warn("❌ All attempts failed, trying backup for " .. player.Name)

        local backupSuccess, backupResult = pcall(function()
            return backupDataStore:GetAsync(dataKey)
        end)

        if backupSuccess and backupResult then
            data = backupResult
            print("📦 Loaded backup data for " .. player.Name)
        end
    end

    -- Merge with template
    local finalData = mergeWithTemplate(data)

    -- Update metadata
    finalData.LastLogin = os.time()
    finalData.TotalLogins = finalData.TotalLogins + 1

    -- Store in session
    sessionData[player.UserId] = {
        data = finalData,
        sessionStart = tick(),
        lastSave = tick()
    }

    dataLoaded[player.UserId] = true

    print("📁 Loaded data for " .. player.Name .. " (Power: " .. finalData.Power .. ", Level: " .. finalData.Level .. ")")

    return finalData
end

-- ================================
-- SAVE DATA
-- ================================

local function savePlayerData(player, forceBackup)
    local session = sessionData[player.UserId]
    if not session then
        warn("❌ No session data for " .. player.Name)
        return false
    end

    local data = session.data
    local dataKey = getDataKey(player)

    -- Update data from current stats
    local leaderstats = player:FindFirstChild("leaderstats")
    local hiddenStats = player:FindFirstChild("HiddenStats")

    if leaderstats then
        local power = leaderstats:FindFirstChild("⚡ Power")
        local level = leaderstats:FindFirstChild("🏆 Level")
        local wins = leaderstats:FindFirstChild("🥊 Wins")

        if power then data.Power = power.Value end
        if level then data.Level = level.Value end
        if wins then data.Wins = wins.Value end
    end

    if hiddenStats then
        local defense = hiddenStats:FindFirstChild("Defense")
        local speed = hiddenStats:FindFirstChild("Speed")
        local ki = hiddenStats:FindFirstChild("Ki")
        local maxKi = hiddenStats:FindFirstChild("MaxKi")
        local xp = hiddenStats:FindFirstChild("XP")
        local coins = hiddenStats:FindFirstChild("Coins")
        local gems = hiddenStats:FindFirstChild("Gems")
        local losses = hiddenStats:FindFirstChild("Losses")
        local currentForm = hiddenStats:FindFirstChild("CurrentForm")
        local maxForm = hiddenStats:FindFirstChild("MaxForm")
        local trainingMult = hiddenStats:FindFirstChild("TrainingMultiplier")
        local damageMult = hiddenStats:FindFirstChild("DamageMultiplier")

        if defense then data.Defense = defense.Value end
        if speed then data.Speed = speed.Value end
        if ki then data.Ki = ki.Value end
        if maxKi then data.MaxKi = maxKi.Value end
        if xp then data.XP = xp.Value end
        if coins then data.Coins = coins.Value end
        if gems then data.Gems = gems.Value end
        if losses then data.Losses = losses.Value end
        if currentForm then data.CurrentForm = currentForm.Value end
        if maxForm then data.MaxForm = maxForm.Value end
        if trainingMult then data.TrainingMultiplier = trainingMult.Value end
        if damageMult then data.DamageMultiplier = damageMult.Value end
    end

    -- Update play time
    data.PlayTime = data.PlayTime + (tick() - session.sessionStart)
    session.sessionStart = tick()

    -- Save to DataStore
    local success, result = pcall(function()
        playerDataStore:SetAsync(dataKey, data)
    end)

    if success then
        session.lastSave = tick()
        print("💾 Saved data for " .. player.Name)

        -- Backup every 10 saves or on force
        if forceBackup or math.random(1, 10) == 1 then
            pcall(function()
                backupDataStore:SetAsync(dataKey, data)
            end)
            print("📦 Backup saved for " .. player.Name)
        end

        return true
    else
        warn("❌ Failed to save data for " .. player.Name .. ": " .. tostring(result))

        -- Add to retry queue
        table.insert(saveQueue, {
            player = player,
            data = data,
            key = dataKey,
            attempts = 0
        })

        return false
    end
end

-- ================================
-- APPLY DATA TO PLAYER STATS
-- ================================

local function applyDataToPlayer(player, data)
    -- Wait for stats
    local leaderstats = player:WaitForChild("leaderstats", 10)
    local hiddenStats = player:WaitForChild("HiddenStats", 10)

    if not leaderstats or not hiddenStats then
        warn("❌ Could not find stats for " .. player.Name)
        return
    end

    -- Apply visible stats
    local power = leaderstats:FindFirstChild("⚡ Power")
    local level = leaderstats:FindFirstChild("🏆 Level")
    local wins = leaderstats:FindFirstChild("🥊 Wins")

    if power then power.Value = data.Power end
    if level then level.Value = data.Level end
    if wins then wins.Value = data.Wins end

    -- Apply hidden stats
    local statMappings = {
        Defense = "Defense",
        Speed = "Speed",
        Ki = "Ki",
        MaxKi = "MaxKi",
        XP = "XP",
        Coins = "Coins",
        Gems = "Gems",
        Losses = "Losses",
        CurrentForm = "CurrentForm",
        MaxForm = "MaxForm",
        TrainingMultiplier = "TrainingMultiplier",
        DamageMultiplier = "DamageMultiplier"
    }

    for dataKey, statName in pairs(statMappings) do
        local stat = hiddenStats:FindFirstChild(statName)
        if stat and data[dataKey] then
            stat.Value = data[dataKey]
        end
    end

    print("✅ Applied saved data to " .. player.Name)

    -- Notify client
    dataFeedbackEvent:FireClient(player, {
        loaded = true,
        level = data.Level,
        power = data.Power,
        totalLogins = data.TotalLogins
    })
end

-- ================================
-- PLAYER EVENTS
-- ================================

Players.PlayerAdded:Connect(function(player)
    -- Wait for character and stats to be created
    player.CharacterAdded:Wait()
    wait(1)

    -- Load data
    local data = loadPlayerData(player)

    -- Apply to player
    applyDataToPlayer(player, data)
end)

Players.PlayerRemoving:Connect(function(player)
    -- Save data with backup
    if dataLoaded[player.UserId] then
        savePlayerData(player, true)
    end

    -- Clean up
    sessionData[player.UserId] = nil
    dataLoaded[player.UserId] = nil
end)

-- ================================
-- AUTO-SAVE LOOP
-- ================================

local AUTO_SAVE_INTERVAL = 120 -- 2 minutes

spawn(function()
    while true do
        wait(AUTO_SAVE_INTERVAL)

        print("💾 Auto-saving all player data...")

        for _, player in pairs(Players:GetPlayers()) do
            if dataLoaded[player.UserId] then
                savePlayerData(player, false)
            end
        end

        print("✅ Auto-save complete!")
    end
end)

-- ================================
-- RETRY QUEUE PROCESSOR
-- ================================

spawn(function()
    while true do
        wait(10)

        local toRemove = {}

        for i, item in ipairs(saveQueue) do
            item.attempts = item.attempts + 1

            if item.attempts > 5 then
                warn("❌ Giving up on save for " .. item.key .. " after 5 attempts")
                table.insert(toRemove, i)
            else
                local success = pcall(function()
                    playerDataStore:SetAsync(item.key, item.data)
                end)

                if success then
                    print("✅ Retry save successful for " .. item.key)
                    table.insert(toRemove, i)
                end
            end
        end

        -- Remove processed items (reverse order to maintain indices)
        for i = #toRemove, 1, -1 do
            table.remove(saveQueue, toRemove[i])
        end
    end
end)

-- ================================
-- BIND TO CLOSE (Server shutdown)
-- ================================

game:BindToClose(function()
    print("🛑 Server shutting down - saving all data...")

    local saveThreads = {}

    for _, player in pairs(Players:GetPlayers()) do
        if dataLoaded[player.UserId] then
            local thread = coroutine.create(function()
                savePlayerData(player, true)
            end)
            table.insert(saveThreads, thread)
            coroutine.resume(thread)
        end
    end

    -- Wait for all saves (max 30 seconds)
    local startTime = tick()
    while #saveThreads > 0 and tick() - startTime < 30 do
        for i = #saveThreads, 1, -1 do
            if coroutine.status(saveThreads[i]) == "dead" then
                table.remove(saveThreads, i)
            end
        end
        wait(0.1)
    end

    print("✅ All data saved!")
end)

-- Make functions available globally
_G.SavePlayerData = savePlayerData
_G.LoadPlayerData = loadPlayerData

print("💾 DataStore system loaded!")
print("   Auto-save interval: " .. AUTO_SAVE_INTERVAL .. " seconds")
