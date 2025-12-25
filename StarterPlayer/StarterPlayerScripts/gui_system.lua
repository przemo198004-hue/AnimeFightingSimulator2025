-- /StarterPlayer/StarterPlayerScripts/gui_system.lua
-- IMPORTANT: This MUST be a LocalScript!
-- Purpose: Mobile-optimized GUI with combat buttons, stats display, transformation
-- NOT for: Server-side logic

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wait for RemoteEvents
local remoteEvents = ReplicatedStorage:WaitForChild("RemoteEvents")
local punchEvent = remoteEvents:WaitForChild("PunchEvent")
local kiBlastEvent = remoteEvents:WaitForChild("KiBlastEvent")
local specialAttackEvent = remoteEvents:WaitForChild("SpecialAttackEvent")
local transformEvent = remoteEvents:WaitForChild("TransformEvent")
local deTransformEvent = remoteEvents:WaitForChild("DeTransformEvent")
local joinQueueEvent = remoteEvents:WaitForChild("JoinQueueEvent")

-- Detect platform
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local isXbox = UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled

-- ================================
-- UI CONFIGURATION
-- ================================

local COLORS = {
    background = Color3.fromRGB(20, 20, 30),
    backgroundLight = Color3.fromRGB(35, 35, 50),
    primary = Color3.fromRGB(255, 87, 87),
    secondary = Color3.fromRGB(100, 200, 255),
    accent = Color3.fromRGB(255, 215, 0),
    success = Color3.fromRGB(50, 205, 50),
    danger = Color3.fromRGB(255, 50, 50),
    text = Color3.fromRGB(255, 255, 255),
    textMuted = Color3.fromRGB(180, 180, 180)
}

local BUTTON_SIZE = isMobile and 70 or 60
local PADDING = isMobile and 15 or 10

-- ================================
-- CREATE MAIN GUI
-- ================================

local mainGui = Instance.new("ScreenGui")
mainGui.Name = "AnimeFighterGUI"
mainGui.ResetOnSpawn = false
mainGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
mainGui.Parent = playerGui

-- ================================
-- STATS PANEL (Top Left)
-- ================================

local statsFrame = Instance.new("Frame")
statsFrame.Name = "StatsPanel"
statsFrame.Size = UDim2.new(0, 200, 0, 140)
statsFrame.Position = UDim2.new(0, PADDING, 0, PADDING + 50)
statsFrame.BackgroundColor3 = COLORS.background
statsFrame.BackgroundTransparency = 0.3
statsFrame.BorderSizePixel = 0
statsFrame.Parent = mainGui

local statsCorner = Instance.new("UICorner")
statsCorner.CornerRadius = UDim.new(0, 12)
statsCorner.Parent = statsFrame

local statsStroke = Instance.new("UIStroke")
statsStroke.Color = COLORS.primary
statsStroke.Thickness = 2
statsStroke.Parent = statsFrame

-- Stats title
local statsTitle = Instance.new("TextLabel")
statsTitle.Size = UDim2.new(1, 0, 0, 25)
statsTitle.BackgroundTransparency = 1
statsTitle.Text = "⚔️ STATS"
statsTitle.TextColor3 = COLORS.accent
statsTitle.TextScaled = true
statsTitle.Font = Enum.Font.GothamBold
statsTitle.Parent = statsFrame

-- Stats labels
local function createStatLabel(name, yOffset, color)
    local label = Instance.new("TextLabel")
    label.Name = name
    label.Size = UDim2.new(1, -20, 0, 20)
    label.Position = UDim2.new(0, 10, 0, yOffset)
    label.BackgroundTransparency = 1
    label.Text = name .. ": 0"
    label.TextColor3 = color or COLORS.text
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextScaled = true
    label.Font = Enum.Font.Gotham
    label.Parent = statsFrame
    return label
end

local powerLabel = createStatLabel("⚡ Power", 30, COLORS.primary)
local levelLabel = createStatLabel("🏆 Level", 50, COLORS.accent)
local defenseLabel = createStatLabel("🛡️ Defense", 70, COLORS.secondary)
local speedLabel = createStatLabel("💨 Speed", 90, COLORS.success)
local winsLabel = createStatLabel("🥊 Wins", 110, COLORS.text)

-- ================================
-- KI BAR (Below stats)
-- ================================

local kiFrame = Instance.new("Frame")
kiFrame.Name = "KiBar"
kiFrame.Size = UDim2.new(0, 200, 0, 25)
kiFrame.Position = UDim2.new(0, PADDING, 0, 200)
kiFrame.BackgroundColor3 = COLORS.backgroundLight
kiFrame.BorderSizePixel = 0
kiFrame.Parent = mainGui

local kiCorner = Instance.new("UICorner")
kiCorner.CornerRadius = UDim.new(0, 8)
kiCorner.Parent = kiFrame

local kiFill = Instance.new("Frame")
kiFill.Name = "Fill"
kiFill.Size = UDim2.new(1, 0, 1, 0)
kiFill.BackgroundColor3 = COLORS.secondary
kiFill.BorderSizePixel = 0
kiFill.Parent = kiFrame

local kiFillCorner = Instance.new("UICorner")
kiFillCorner.CornerRadius = UDim.new(0, 8)
kiFillCorner.Parent = kiFill

local kiLabel = Instance.new("TextLabel")
kiLabel.Size = UDim2.new(1, 0, 1, 0)
kiLabel.BackgroundTransparency = 1
kiLabel.Text = "KI: 100/100"
kiLabel.TextColor3 = COLORS.text
kiLabel.TextScaled = true
kiLabel.Font = Enum.Font.GothamBold
kiLabel.ZIndex = 2
kiLabel.Parent = kiFrame

-- ================================
-- COMBAT BUTTONS (Bottom Right - Mobile optimized)
-- ================================

local combatFrame = Instance.new("Frame")
combatFrame.Name = "CombatButtons"
combatFrame.Size = UDim2.new(0, BUTTON_SIZE * 3 + PADDING * 2, 0, BUTTON_SIZE * 2 + PADDING)
combatFrame.Position = UDim2.new(1, -(BUTTON_SIZE * 3 + PADDING * 3), 1, -(BUTTON_SIZE * 2 + PADDING * 2))
combatFrame.BackgroundTransparency = 1
combatFrame.Parent = mainGui

local function createCombatButton(name, text, color, position)
    local button = Instance.new("TextButton")
    button.Name = name
    button.Size = UDim2.new(0, BUTTON_SIZE, 0, BUTTON_SIZE)
    button.Position = position
    button.BackgroundColor3 = color
    button.Text = text
    button.TextColor3 = COLORS.text
    button.TextScaled = true
    button.Font = Enum.Font.GothamBold
    button.BorderSizePixel = 0
    button.Parent = combatFrame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = button

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.new(1, 1, 1)
    stroke.Thickness = 2
    stroke.Transparency = 0.5
    stroke.Parent = button

    return button
end

-- Row 1: Basic attacks
local punchButton = createCombatButton("Punch", "👊", COLORS.primary, UDim2.new(0, 0, 0, 0))
local kiBlastButton = createCombatButton("KiBlast", "💥", COLORS.secondary, UDim2.new(0, BUTTON_SIZE + PADDING, 0, 0))
local kamehamehaButton = createCombatButton("Kamehameha", "🔵", Color3.fromRGB(0, 150, 255), UDim2.new(0, (BUTTON_SIZE + PADDING) * 2, 0, 0))

-- Row 2: Special
local transformButton = createCombatButton("Transform", "⚡", COLORS.accent, UDim2.new(0, 0, 0, BUTTON_SIZE + PADDING))
local spiritBombButton = createCombatButton("SpiritBomb", "🟠", Color3.fromRGB(255, 140, 0), UDim2.new(0, BUTTON_SIZE + PADDING, 0, BUTTON_SIZE + PADDING))
local pvpButton = createCombatButton("PvP", "⚔️", COLORS.danger, UDim2.new(0, (BUTTON_SIZE + PADDING) * 2, 0, BUTTON_SIZE + PADDING))

-- ================================
-- TRANSFORMATION SELECTOR (Hidden by default)
-- ================================

local transformPanel = Instance.new("Frame")
transformPanel.Name = "TransformPanel"
transformPanel.Size = UDim2.new(0, 250, 0, 300)
transformPanel.Position = UDim2.new(0.5, -125, 0.5, -150)
transformPanel.BackgroundColor3 = COLORS.background
transformPanel.BackgroundTransparency = 0.1
transformPanel.BorderSizePixel = 0
transformPanel.Visible = false
transformPanel.Parent = mainGui

local tpCorner = Instance.new("UICorner")
tpCorner.CornerRadius = UDim.new(0, 16)
tpCorner.Parent = transformPanel

local tpStroke = Instance.new("UIStroke")
tpStroke.Color = COLORS.accent
tpStroke.Thickness = 3
tpStroke.Parent = transformPanel

local tpTitle = Instance.new("TextLabel")
tpTitle.Size = UDim2.new(1, 0, 0, 40)
tpTitle.BackgroundTransparency = 1
tpTitle.Text = "⚡ TRANSFORM ⚡"
tpTitle.TextColor3 = COLORS.accent
tpTitle.TextScaled = true
tpTitle.Font = Enum.Font.GothamBold
tpTitle.Parent = transformPanel

-- Close button
local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.new(0, 30, 0, 30)
closeButton.Position = UDim2.new(1, -35, 0, 5)
closeButton.BackgroundColor3 = COLORS.danger
closeButton.Text = "X"
closeButton.TextColor3 = COLORS.text
closeButton.TextScaled = true
closeButton.Font = Enum.Font.GothamBold
closeButton.Parent = transformPanel

local cbCorner = Instance.new("UICorner")
cbCorner.CornerRadius = UDim.new(0, 8)
cbCorner.Parent = closeButton

-- Form buttons
local formNames = {"Base", "SSJ", "SSJ2", "SSJ3", "God", "Blue", "UI Sign", "MUI"}
local formColors = {
    Color3.fromRGB(100, 100, 100),
    Color3.fromRGB(255, 215, 0),
    Color3.fromRGB(255, 225, 50),
    Color3.fromRGB(255, 235, 100),
    Color3.fromRGB(255, 50, 50),
    Color3.fromRGB(0, 150, 255),
    Color3.fromRGB(200, 200, 255),
    Color3.fromRGB(255, 255, 255)
}

local formButtons = {}

for i, formName in ipairs(formNames) do
    local formBtn = Instance.new("TextButton")
    formBtn.Name = "Form" .. (i - 1)
    formBtn.Size = UDim2.new(0.9, 0, 0, 30)
    formBtn.Position = UDim2.new(0.05, 0, 0, 45 + (i - 1) * 32)
    formBtn.BackgroundColor3 = formColors[i]
    formBtn.Text = formName
    formBtn.TextColor3 = i <= 4 and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
    formBtn.TextScaled = true
    formBtn.Font = Enum.Font.GothamBold
    formBtn.Parent = transformPanel

    local fbCorner = Instance.new("UICorner")
    fbCorner.CornerRadius = UDim.new(0, 8)
    fbCorner.Parent = formBtn

    formButtons[i] = formBtn

    formBtn.MouseButton1Click:Connect(function()
        if i == 1 then
            deTransformEvent:FireServer()
        else
            transformEvent:FireServer(i - 1)
        end
        transformPanel.Visible = false
    end)
end

closeButton.MouseButton1Click:Connect(function()
    transformPanel.Visible = false
end)

-- ================================
-- DAMAGE POPUP SYSTEM
-- ================================

local function showDamagePopup(damage, position, isCombo)
    local popup = Instance.new("BillboardGui")
    popup.Size = UDim2.new(0, 100, 0, 50)
    popup.StudsOffset = Vector3.new(0, 2, 0)
    popup.AlwaysOnTop = true

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = (isCombo and "COMBO! " or "") .. "-" .. damage
    label.TextColor3 = isCombo and COLORS.accent or COLORS.danger
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Parent = popup

    popup.Parent = workspace

    -- Position at camera
    local camera = workspace.CurrentCamera
    if camera then
        popup.Adornee = nil
        popup.StudsOffsetWorldSpace = position or camera.CFrame.Position + camera.CFrame.LookVector * 5
    end

    -- Animate
    local tween = TweenService:Create(label, TweenInfo.new(0.8), {
        TextTransparency = 1,
        Position = UDim2.new(0, 0, -1, 0)
    })
    tween:Play()

    game:GetService("Debris"):AddItem(popup, 1)
end

-- ================================
-- BUTTON CLICK HANDLERS
-- ================================

-- Button press effect
local function buttonPressEffect(button)
    local originalSize = button.Size
    local shrunkSize = UDim2.new(
        originalSize.X.Scale, originalSize.X.Offset * 0.9,
        originalSize.Y.Scale, originalSize.Y.Offset * 0.9
    )

    local shrink = TweenService:Create(button, TweenInfo.new(0.05), {Size = shrunkSize})
    local expand = TweenService:Create(button, TweenInfo.new(0.05), {Size = originalSize})

    shrink:Play()
    shrink.Completed:Connect(function()
        expand:Play()
    end)
end

-- Get look direction
local function getLookDirection()
    local character = player.Character
    if character then
        local hrp = character:FindFirstChild("HumanoidRootPart")
        if hrp then
            return hrp.CFrame.LookVector
        end
    end
    return Vector3.new(0, 0, -1)
end

-- Punch
punchButton.MouseButton1Click:Connect(function()
    buttonPressEffect(punchButton)
    punchEvent:FireServer()
end)

-- Ki Blast
kiBlastButton.MouseButton1Click:Connect(function()
    buttonPressEffect(kiBlastButton)
    kiBlastEvent:FireServer(getLookDirection())
end)

-- Kamehameha
kamehamehaButton.MouseButton1Click:Connect(function()
    buttonPressEffect(kamehamehaButton)
    specialAttackEvent:FireServer("kamehameha", getLookDirection())
end)

-- Spirit Bomb
spiritBombButton.MouseButton1Click:Connect(function()
    buttonPressEffect(spiritBombButton)
    specialAttackEvent:FireServer("spiritBomb", getLookDirection())
end)

-- Transform (show panel)
transformButton.MouseButton1Click:Connect(function()
    buttonPressEffect(transformButton)
    transformPanel.Visible = not transformPanel.Visible
end)

-- PvP Queue
local inQueue = false
pvpButton.MouseButton1Click:Connect(function()
    buttonPressEffect(pvpButton)
    if inQueue then
        remoteEvents:WaitForChild("LeaveQueueEvent"):FireServer()
        pvpButton.Text = "⚔️"
        inQueue = false
    else
        joinQueueEvent:FireServer("casual")
        pvpButton.Text = "🔄"
        inQueue = true
    end
end)

-- ================================
-- KEYBOARD SHORTCUTS (PC)
-- ================================

if not isMobile then
    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end

        if input.KeyCode == Enum.KeyCode.E then
            punchEvent:FireServer()
        elseif input.KeyCode == Enum.KeyCode.Q then
            kiBlastEvent:FireServer(getLookDirection())
        elseif input.KeyCode == Enum.KeyCode.R then
            specialAttackEvent:FireServer("kamehameha", getLookDirection())
        elseif input.KeyCode == Enum.KeyCode.T then
            specialAttackEvent:FireServer("spiritBomb", getLookDirection())
        elseif input.KeyCode == Enum.KeyCode.F then
            transformPanel.Visible = not transformPanel.Visible
        end
    end)
end

-- ================================
-- STATS UPDATE LOOP
-- ================================

spawn(function()
    while player.Parent do
        wait(0.1)

        local leaderstats = player:FindFirstChild("leaderstats")
        local hiddenStats = player:FindFirstChild("HiddenStats")

        if leaderstats then
            local power = leaderstats:FindFirstChild("⚡ Power")
            local level = leaderstats:FindFirstChild("🏆 Level")
            local wins = leaderstats:FindFirstChild("🥊 Wins")

            if power then powerLabel.Text = "⚡ Power: " .. tostring(power.Value) end
            if level then levelLabel.Text = "🏆 Level: " .. tostring(level.Value) end
            if wins then winsLabel.Text = "🥊 Wins: " .. tostring(wins.Value) end
        end

        if hiddenStats then
            local defense = hiddenStats:FindFirstChild("Defense")
            local speed = hiddenStats:FindFirstChild("Speed")
            local ki = hiddenStats:FindFirstChild("Ki")
            local maxKi = hiddenStats:FindFirstChild("MaxKi")
            local maxForm = hiddenStats:FindFirstChild("MaxForm")

            if defense then defenseLabel.Text = "🛡️ Defense: " .. tostring(defense.Value) end
            if speed then speedLabel.Text = "💨 Speed: " .. tostring(speed.Value) end

            -- Update Ki bar
            if ki and maxKi then
                local kiPercent = ki.Value / maxKi.Value
                kiFill.Size = UDim2.new(kiPercent, 0, 1, 0)
                kiLabel.Text = "KI: " .. ki.Value .. "/" .. maxKi.Value
            end

            -- Update form buttons availability
            if maxForm then
                for i, btn in ipairs(formButtons) do
                    if i - 1 <= maxForm.Value then
                        btn.BackgroundTransparency = 0
                        btn.TextTransparency = 0
                    else
                        btn.BackgroundTransparency = 0.7
                        btn.TextTransparency = 0.5
                    end
                end
            end
        end
    end
end)

-- ================================
-- FEEDBACK EVENT HANDLERS
-- ================================

local combatFeedbackEvent = remoteEvents:WaitForChild("CombatFeedbackEvent")
combatFeedbackEvent.OnClientEvent:Connect(function(data)
    if data.damage then
        showDamagePopup(data.damage, nil, data.combo and data.combo > 1)
    end
end)

local transformFeedbackEvent = remoteEvents:WaitForChild("TransformFeedbackEvent")
transformFeedbackEvent.OnClientEvent:Connect(function(data)
    if data.action == "transform" and data.player == player then
        -- Visual effect could go here
        print("Transformed to: " .. (data.formName or "Unknown"))
    end
end)

print("🎮 GUI System loaded!")
print("   Platform: " .. (isMobile and "Mobile" or (isXbox and "Xbox" or "PC")))
if not isMobile then
    print("   Shortcuts: E=Punch, Q=Ki Blast, R=Kamehameha, T=Spirit Bomb, F=Transform")
end
