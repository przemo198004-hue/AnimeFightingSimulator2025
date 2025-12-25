-- /ServerScriptService/pvp_arena_system.lua
-- Purpose: PvP arena matchmaking, tournaments, and ranked battles
-- NOT for: Combat mechanics (handled in combat_system.lua)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

-- Get RemoteEvents folder
local remoteEvents = ReplicatedStorage:WaitForChild("RemoteEvents")

-- Create PvP events
local joinQueueEvent = Instance.new("RemoteEvent")
joinQueueEvent.Name = "JoinQueueEvent"
joinQueueEvent.Parent = remoteEvents

local leaveQueueEvent = Instance.new("RemoteEvent")
leaveQueueEvent.Name = "LeaveQueueEvent"
leaveQueueEvent.Parent = remoteEvents

local matchFoundEvent = Instance.new("RemoteEvent")
matchFoundEvent.Name = "MatchFoundEvent"
matchFoundEvent.Parent = remoteEvents

local matchEndEvent = Instance.new("RemoteEvent")
matchEndEvent.Name = "MatchEndEvent"
matchEndEvent.Parent = remoteEvents

local arenaFeedbackEvent = Instance.new("RemoteEvent")
arenaFeedbackEvent.Name = "ArenaFeedbackEvent"
arenaFeedbackEvent.Parent = remoteEvents

-- ========================
-- ARENA CONFIG
-- ========================

local ARENA_CONFIG = {
    -- Queue settings
    QUEUE_CHECK_INTERVAL = 2,  -- Seconds
    MAX_QUEUE_TIME = 120,       -- Max wait time before bot match

    -- Match settings
    MATCH_COUNTDOWN = 5,        -- Seconds before match starts
    MATCH_DURATION = 180,       -- 3 minutes max per match
    MIN_POWER_DIFFERENCE = 0.5, -- Max 50% power difference for matchmaking

    -- Rewards
    WIN_XP = 100,
    WIN_COINS = 50,
    WIN_GEMS = 5,
    LOSE_XP = 25,
    LOSE_COINS = 10,

    -- Ranked tiers
    RANK_TIERS = {
        {name = "Bronze", minElo = 0, color = Color3.fromRGB(205, 127, 50)},
        {name = "Silver", minElo = 1000, color = Color3.fromRGB(192, 192, 192)},
        {name = "Gold", minElo = 1500, color = Color3.fromRGB(255, 215, 0)},
        {name = "Platinum", minElo = 2000, color = Color3.fromRGB(229, 228, 226)},
        {name = "Diamond", minElo = 2500, color = Color3.fromRGB(185, 242, 255)},
        {name = "Champion", minElo = 3000, color = Color3.fromRGB(255, 0, 0)},
        {name = "Legend", minElo = 4000, color = Color3.fromRGB(148, 0, 211)}
    }
}

-- Arena positions
local ARENA_POSITIONS = {
    {
        name = "Arena 1",
        spawn1 = Vector3.new(300, 10, 0),
        spawn2 = Vector3.new(340, 10, 0),
        center = Vector3.new(320, 10, 0),
        inUse = false
    },
    {
        name = "Arena 2",
        spawn1 = Vector3.new(300, 10, 50),
        spawn2 = Vector3.new(340, 10, 50),
        center = Vector3.new(320, 10, 50),
        inUse = false
    },
    {
        name = "Arena 3",
        spawn1 = Vector3.new(300, 10, -50),
        spawn2 = Vector3.new(340, 10, -50),
        center = Vector3.new(320, 10, -50),
        inUse = false
    }
}

-- Queue and match tracking
local matchmakingQueue = {}  -- {userId = {player, power, queueTime, queueType}}
local activeMatches = {}     -- {matchId = {player1, player2, arena, startTime}}
local playerElo = {}         -- {userId = eloRating}

-- ========================
-- HELPER FUNCTIONS
-- ========================

-- Get player's power level
local function getPlayerPower(player)
    local leaderstats = player:FindFirstChild("leaderstats")
    if not leaderstats then return 0 end

    local power = leaderstats:FindFirstChild("⚡ Power")
    return power and power.Value or 0
end

-- Get player's ELO rating
local function getPlayerElo(player)
    if not playerElo[player.UserId] then
        playerElo[player.UserId] = 1000  -- Starting ELO
    end
    return playerElo[player.UserId]
end

-- Update ELO after match
local function updateElo(winner, loser)
    local winnerElo = getPlayerElo(winner)
    local loserElo = getPlayerElo(loser)

    -- ELO calculation (K-factor = 32)
    local expectedWinner = 1 / (1 + 10 ^ ((loserElo - winnerElo) / 400))
    local expectedLoser = 1 / (1 + 10 ^ ((winnerElo - loserElo) / 400))

    local K = 32
    playerElo[winner.UserId] = math.floor(winnerElo + K * (1 - expectedWinner))
    playerElo[loser.UserId] = math.max(0, math.floor(loserElo + K * (0 - expectedLoser)))

    return playerElo[winner.UserId], playerElo[loser.UserId]
end

-- Get rank tier from ELO
local function getRankTier(elo)
    local tier = ARENA_CONFIG.RANK_TIERS[1]
    for _, t in ipairs(ARENA_CONFIG.RANK_TIERS) do
        if elo >= t.minElo then
            tier = t
        end
    end
    return tier
end

-- Find available arena
local function findAvailableArena()
    for _, arena in ipairs(ARENA_POSITIONS) do
        if not arena.inUse then
            return arena
        end
    end
    return nil
end

-- Teleport player to position
local function teleportToPosition(player, position)
    local character = player.Character
    if character then
        local hrp = character:FindFirstChild("HumanoidRootPart")
        if hrp then
            hrp.CFrame = CFrame.new(position)
        end
    end
end

-- Check match compatibility
local function arePlayersCompatible(player1Data, player2Data)
    local power1 = player1Data.power
    local power2 = player2Data.power

    if power1 == 0 or power2 == 0 then return true end

    local ratio = math.min(power1, power2) / math.max(power1, power2)
    return ratio >= ARENA_CONFIG.MIN_POWER_DIFFERENCE
end

-- ========================
-- MATCHMAKING
-- ========================

local function findMatch(player1Data)
    for userId, player2Data in pairs(matchmakingQueue) do
        if userId ~= player1Data.player.UserId then
            if player1Data.queueType == player2Data.queueType then
                if arePlayersCompatible(player1Data, player2Data) then
                    return player2Data
                end
            end
        end
    end
    return nil
end

local function startMatch(player1, player2)
    -- Find arena
    local arena = findAvailableArena()
    if not arena then
        arenaFeedbackEvent:FireClient(player1, {error = "No arena available"})
        arenaFeedbackEvent:FireClient(player2, {error = "No arena available"})
        return
    end

    arena.inUse = true

    -- Remove from queue
    matchmakingQueue[player1.UserId] = nil
    matchmakingQueue[player2.UserId] = nil

    -- Create match
    local matchId = player1.UserId .. "_" .. player2.UserId .. "_" .. tick()
    activeMatches[matchId] = {
        player1 = player1,
        player2 = player2,
        arena = arena,
        startTime = tick(),
        winner = nil
    }

    -- Notify players
    matchFoundEvent:FireClient(player1, {
        opponent = player2.Name,
        arena = arena.name,
        countdown = ARENA_CONFIG.MATCH_COUNTDOWN
    })
    matchFoundEvent:FireClient(player2, {
        opponent = player1.Name,
        arena = arena.name,
        countdown = ARENA_CONFIG.MATCH_COUNTDOWN
    })

    print("🥊 Match started: " .. player1.Name .. " vs " .. player2.Name)

    -- Countdown and teleport
    spawn(function()
        wait(ARENA_CONFIG.MATCH_COUNTDOWN)

        -- Check if both players still exist
        if not player1.Parent or not player2.Parent then
            arena.inUse = false
            activeMatches[matchId] = nil
            return
        end

        -- Teleport players
        teleportToPosition(player1, arena.spawn1)
        teleportToPosition(player2, arena.spawn2)

        -- Start match timer
        local matchStart = tick()

        -- Monitor match
        while activeMatches[matchId] and not activeMatches[matchId].winner do
            wait(1)

            -- Check timeout
            if tick() - matchStart > ARENA_CONFIG.MATCH_DURATION then
                -- Timeout - draw
                activeMatches[matchId].winner = "draw"
                break
            end

            -- Check player health
            local p1Dead = false
            local p2Dead = false

            if player1.Character then
                local h1 = player1.Character:FindFirstChild("Humanoid")
                p1Dead = not h1 or h1.Health <= 0
            else
                p1Dead = true
            end

            if player2.Character then
                local h2 = player2.Character:FindFirstChild("Humanoid")
                p2Dead = not h2 or h2.Health <= 0
            else
                p2Dead = true
            end

            if p1Dead and p2Dead then
                activeMatches[matchId].winner = "draw"
                break
            elseif p1Dead then
                activeMatches[matchId].winner = player2
                break
            elseif p2Dead then
                activeMatches[matchId].winner = player1
                break
            end
        end

        -- End match
        local winner = activeMatches[matchId].winner
        local loser = nil

        if winner == player1 then
            loser = player2
        elseif winner == player2 then
            loser = player1
        end

        -- Give rewards
        if winner and winner ~= "draw" then
            -- Winner rewards
            local winnerHidden = winner:FindFirstChild("HiddenStats")
            if winnerHidden then
                local xp = winnerHidden:FindFirstChild("XP")
                local coins = winnerHidden:FindFirstChild("Coins")
                local gems = winnerHidden:FindFirstChild("Gems")

                if xp then xp.Value = xp.Value + ARENA_CONFIG.WIN_XP end
                if coins then coins.Value = coins.Value + ARENA_CONFIG.WIN_COINS end
                if gems then gems.Value = gems.Value + ARENA_CONFIG.WIN_GEMS end

                if _G.CheckLevelUp then _G.CheckLevelUp(winner) end
            end

            -- Loser consolation
            if loser then
                local loserHidden = loser:FindFirstChild("HiddenStats")
                if loserHidden then
                    local xp = loserHidden:FindFirstChild("XP")
                    local coins = loserHidden:FindFirstChild("Coins")

                    if xp then xp.Value = xp.Value + ARENA_CONFIG.LOSE_XP end
                    if coins then coins.Value = coins.Value + ARENA_CONFIG.LOSE_COINS end

                    if _G.CheckLevelUp then _G.CheckLevelUp(loser) end
                end

                -- Update ELO
                local newWinnerElo, newLoserElo = updateElo(winner, loser)

                matchEndEvent:FireClient(winner, {
                    result = "WIN",
                    opponent = loser.Name,
                    xp = ARENA_CONFIG.WIN_XP,
                    coins = ARENA_CONFIG.WIN_COINS,
                    gems = ARENA_CONFIG.WIN_GEMS,
                    newElo = newWinnerElo,
                    rank = getRankTier(newWinnerElo).name
                })

                matchEndEvent:FireClient(loser, {
                    result = "LOSE",
                    opponent = winner.Name,
                    xp = ARENA_CONFIG.LOSE_XP,
                    coins = ARENA_CONFIG.LOSE_COINS,
                    newElo = newLoserElo,
                    rank = getRankTier(newLoserElo).name
                })

                print("🏆 " .. winner.Name .. " won against " .. loser.Name)
            end
        else
            -- Draw
            if player1.Parent then
                matchEndEvent:FireClient(player1, {result = "DRAW"})
            end
            if player2.Parent then
                matchEndEvent:FireClient(player2, {result = "DRAW"})
            end
        end

        -- Reset arena
        arena.inUse = false
        activeMatches[matchId] = nil

        -- Respawn players at spawn
        wait(3)
        if player1.Parent then
            player1:LoadCharacter()
        end
        if player2.Parent then
            player2:LoadCharacter()
        end
    end)
end

-- ========================
-- QUEUE MANAGEMENT
-- ========================

-- Check queue periodically
spawn(function()
    while true do
        wait(ARENA_CONFIG.QUEUE_CHECK_INTERVAL)

        local queueList = {}
        for userId, data in pairs(matchmakingQueue) do
            table.insert(queueList, data)
        end

        -- Sort by queue time (oldest first)
        table.sort(queueList, function(a, b)
            return a.queueTime < b.queueTime
        end)

        -- Try to match players
        local matched = {}
        for i, player1Data in ipairs(queueList) do
            if not matched[player1Data.player.UserId] then
                for j = i + 1, #queueList do
                    local player2Data = queueList[j]
                    if not matched[player2Data.player.UserId] then
                        if player1Data.queueType == player2Data.queueType then
                            if arePlayersCompatible(player1Data, player2Data) then
                                matched[player1Data.player.UserId] = true
                                matched[player2Data.player.UserId] = true
                                startMatch(player1Data.player, player2Data.player)
                                break
                            end
                        end
                    end
                end
            end
        end

        -- Update queue position for remaining players
        local position = 1
        for userId, data in pairs(matchmakingQueue) do
            arenaFeedbackEvent:FireClient(data.player, {
                inQueue = true,
                position = position,
                waitTime = math.floor(tick() - data.queueTime)
            })
            position = position + 1
        end
    end
end)

-- ========================
-- EVENT HANDLERS
-- ========================

-- Join queue
joinQueueEvent.OnServerEvent:Connect(function(player, queueType)
    if matchmakingQueue[player.UserId] then
        arenaFeedbackEvent:FireClient(player, {error = "Already in queue"})
        return
    end

    -- Check if in match
    for _, match in pairs(activeMatches) do
        if match.player1 == player or match.player2 == player then
            arenaFeedbackEvent:FireClient(player, {error = "Already in match"})
            return
        end
    end

    local power = getPlayerPower(player)

    matchmakingQueue[player.UserId] = {
        player = player,
        power = power,
        queueTime = tick(),
        queueType = queueType or "casual"
    }

    print("🎮 " .. player.Name .. " joined " .. (queueType or "casual") .. " queue (Power: " .. power .. ")")

    arenaFeedbackEvent:FireClient(player, {
        inQueue = true,
        queueType = queueType or "casual"
    })
end)

-- Leave queue
leaveQueueEvent.OnServerEvent:Connect(function(player)
    if matchmakingQueue[player.UserId] then
        matchmakingQueue[player.UserId] = nil
        print("🚪 " .. player.Name .. " left queue")

        arenaFeedbackEvent:FireClient(player, {
            inQueue = false
        })
    end
end)

-- Clean up on player leave
Players.PlayerRemoving:Connect(function(player)
    matchmakingQueue[player.UserId] = nil

    -- Check active matches
    for matchId, match in pairs(activeMatches) do
        if match.player1 == player then
            match.winner = match.player2
        elseif match.player2 == player then
            match.winner = match.player1
        end
    end
end)

-- ========================
-- CREATE ARENAS IN WORKSPACE
-- ========================

local function createArenas()
    local arenasFolder = workspace:FindFirstChild("Arenas")
    if not arenasFolder then
        arenasFolder = Instance.new("Folder")
        arenasFolder.Name = "Arenas"
        arenasFolder.Parent = workspace
    end

    for _, arena in ipairs(ARENA_POSITIONS) do
        -- Create arena floor
        local floor = Instance.new("Part")
        floor.Name = arena.name
        floor.Size = Vector3.new(60, 1, 60)
        floor.Position = arena.center - Vector3.new(0, 5, 0)
        floor.Anchored = true
        floor.BrickColor = BrickColor.new("Dark stone grey")
        floor.Material = Enum.Material.Concrete
        floor.Parent = arenasFolder

        -- Create walls
        local wallHeight = 15
        local wallThickness = 2

        -- Front wall
        local frontWall = Instance.new("Part")
        frontWall.Size = Vector3.new(60, wallHeight, wallThickness)
        frontWall.Position = arena.center + Vector3.new(0, wallHeight/2 - 5, 30)
        frontWall.Anchored = true
        frontWall.Transparency = 0.5
        frontWall.BrickColor = BrickColor.new("Bright red")
        frontWall.Parent = arenasFolder

        -- Back wall
        local backWall = frontWall:Clone()
        backWall.Position = arena.center + Vector3.new(0, wallHeight/2 - 5, -30)
        backWall.Parent = arenasFolder

        -- Left wall
        local leftWall = Instance.new("Part")
        leftWall.Size = Vector3.new(wallThickness, wallHeight, 60)
        leftWall.Position = arena.center + Vector3.new(-30, wallHeight/2 - 5, 0)
        leftWall.Anchored = true
        leftWall.Transparency = 0.5
        leftWall.BrickColor = BrickColor.new("Bright red")
        leftWall.Parent = arenasFolder

        -- Right wall
        local rightWall = leftWall:Clone()
        rightWall.Position = arena.center + Vector3.new(30, wallHeight/2 - 5, 0)
        rightWall.Parent = arenasFolder

        -- Arena label
        local billboard = Instance.new("BillboardGui")
        billboard.Size = UDim2.new(0, 200, 0, 50)
        billboard.StudsOffset = Vector3.new(0, 20, 0)
        billboard.Parent = floor

        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, 0, 1, 0)
        label.BackgroundTransparency = 1
        label.Text = "⚔️ " .. arena.name .. " ⚔️"
        label.TextColor3 = Color3.new(1, 1, 1)
        label.TextScaled = true
        label.Font = Enum.Font.GothamBold
        label.Parent = billboard
    end

    print("🏟️ Created " .. #ARENA_POSITIONS .. " PvP arenas")
end

createArenas()

print("⚔️ PvP Arena system loaded!")
print("   Queue types: casual, ranked")
