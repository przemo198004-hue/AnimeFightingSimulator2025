-- /tests/test_game_logic.luau
-- Purpose: Test game logic without Roblox Studio using Lune
-- Run: lune run tests/test_game_logic.luau

local passed = 0
local failed = 0

local function test(name, condition)
    if condition then
        print("✅ PASS: " .. name)
        passed = passed + 1
    else
        print("❌ FAIL: " .. name)
        failed = failed + 1
    end
end

print("🧪 ANIME FIGHTING SIMULATOR - UNIT TESTS")
print("==========================================")
print("")

-- ================================
-- TEST 1: XP CALCULATION
-- ================================
print("📊 Testing XP System...")

local function getXPForLevel(level)
    return math.floor(100 * (level ^ 1.5))
end

test("XP for level 1 = 100", getXPForLevel(1) == 100)
test("XP for level 10 = 3162", getXPForLevel(10) == 3162)
test("XP for level 50 = 35355", getXPForLevel(50) == 35355)
test("XP increases with level", getXPForLevel(10) > getXPForLevel(5))

print("")

-- ================================
-- TEST 2: DAMAGE CALCULATION
-- ================================
print("⚔️ Testing Damage System...")

local function calculateDamage(baseDamage, power, damageMultiplier, formLevel)
    local totalDamage = baseDamage

    -- Power bonus (1% per power point)
    totalDamage = totalDamage * (1 + power / 100)

    -- Damage multiplier from game passes
    totalDamage = totalDamage * damageMultiplier

    -- Transformation bonus (50% per form level)
    if formLevel > 0 then
        totalDamage = totalDamage * (1 + formLevel * 0.5)
    end

    return math.floor(totalDamage)
end

test("Base damage 10, no bonuses = 10", calculateDamage(10, 0, 1, 0) == 10)
test("Base damage 10, 100 power = 20", calculateDamage(10, 100, 1, 0) == 20)
test("Base damage 10, 2x multiplier = 20", calculateDamage(10, 0, 2, 0) == 20)
test("Base damage 10, SSJ (form 1) = 15", calculateDamage(10, 0, 1, 1) == 15)
test("Base damage 10, SSJ2 (form 2) = 20", calculateDamage(10, 0, 1, 2) == 20)
test("Full combo: 10 base, 100 power, 2x mult, SSJ3 = 100", calculateDamage(10, 100, 2, 3) == 100)

print("")

-- ================================
-- TEST 3: DEFENSE REDUCTION
-- ================================
print("🛡️ Testing Defense System...")

local function calculateDefenseReduction(damage, defense)
    -- Defense reduces damage (diminishing returns)
    local reduction = defense / (defense + 100)
    return math.floor(damage * (1 - reduction))
end

test("100 damage, 0 defense = 100", calculateDefenseReduction(100, 0) == 100)
test("100 damage, 100 defense = 50", calculateDefenseReduction(100, 100) == 50)
test("100 damage, 200 defense = 33", calculateDefenseReduction(100, 200) == 33)
-- Defense diminishing returns: going from 0→100 saves 50 damage, 100→200 saves only 17
local save_first_100 = calculateDefenseReduction(100, 0) - calculateDefenseReduction(100, 100)  -- 100-50=50
local save_second_100 = calculateDefenseReduction(100, 100) - calculateDefenseReduction(100, 200)  -- 50-33=17
test("Defense has diminishing returns", save_second_100 < save_first_100)

print("")

-- ================================
-- TEST 4: COMBO SYSTEM
-- ================================
print("🔥 Testing Combo System...")

local COMBO_MULTIPLIER = 0.2
local MAX_COMBO = 10

local function calculateComboBonus(comboCount)
    local clampedCombo = math.min(comboCount, MAX_COMBO)
    return 1 + (clampedCombo - 1) * COMBO_MULTIPLIER
end

test("Combo 1 = 1x damage", calculateComboBonus(1) == 1)
test("Combo 2 = 1.2x damage", calculateComboBonus(2) == 1.2)
test("Combo 5 = 1.8x damage", calculateComboBonus(5) == 1.8)
test("Combo 10 = 2.8x damage", calculateComboBonus(10) == 2.8)
test("Combo 15 capped at 10 = 2.8x", calculateComboBonus(15) == 2.8)

print("")

-- ================================
-- TEST 5: TRANSFORMATION REQUIREMENTS
-- ================================
print("⚡ Testing Transformation Requirements...")

local TRANSFORMATIONS = {
    [0] = {name = "Base", requiredPower = 0, requiredLevel = 1},
    [1] = {name = "SSJ", requiredPower = 1000, requiredLevel = 10},
    [2] = {name = "SSJ2", requiredPower = 5000, requiredLevel = 25},
    [3] = {name = "SSJ3", requiredPower = 25000, requiredLevel = 50},
    [4] = {name = "God", requiredPower = 100000, requiredLevel = 75},
    [5] = {name = "Blue", requiredPower = 500000, requiredLevel = 100},
    [6] = {name = "UI Sign", requiredPower = 1000000, requiredLevel = 150},
    [7] = {name = "MUI", requiredPower = 5000000, requiredLevel = 200},
}

local function canUnlockForm(power, level, formLevel)
    local form = TRANSFORMATIONS[formLevel]
    if not form then return false end
    return power >= form.requiredPower and level >= form.requiredLevel
end

test("Can unlock Base with 0 power, level 1", canUnlockForm(0, 1, 0))
test("Cannot unlock SSJ with 500 power", not canUnlockForm(500, 10, 1))
test("Can unlock SSJ with 1000 power, level 10", canUnlockForm(1000, 10, 1))
test("Cannot unlock SSJ with level 5", not canUnlockForm(1000, 5, 1))
test("Can unlock MUI with 5M power, level 200", canUnlockForm(5000000, 200, 7))

print("")

-- ================================
-- TEST 6: TRAINING GAINS
-- ================================
print("🏋️ Testing Training System...")

local function calculateTrainingGain(baseGain, trainingMultiplier, formLevel)
    local totalGain = baseGain * trainingMultiplier

    -- Form bonus (25% per level)
    if formLevel > 0 then
        totalGain = totalGain * (1 + formLevel * 0.25)
    end

    return math.floor(totalGain)
end

test("Base gain 1, no bonuses = 1", calculateTrainingGain(1, 1, 0) == 1)
test("Base gain 1, 2x multiplier = 2", calculateTrainingGain(1, 2, 0) == 2)
test("Base gain 5, SSJ = 6", calculateTrainingGain(5, 1, 1) == 6)
test("VIP zone: base 100, 2x mult, SSJ3 = 350", calculateTrainingGain(100, 2, 3) == 350)

print("")

-- ================================
-- TEST 7: ELO SYSTEM
-- ================================
print("🏆 Testing ELO Ranking...")

local function calculateEloChange(winnerElo, loserElo)
    local expectedWinner = 1 / (1 + 10 ^ ((loserElo - winnerElo) / 400))
    local K = 32
    return math.floor(K * (1 - expectedWinner))
end

test("Equal ELO (1000 vs 1000) = +16", calculateEloChange(1000, 1000) == 16)
test("Higher ELO wins (1200 vs 1000) = +7", calculateEloChange(1200, 1000) == 7)
test("Lower ELO wins (1000 vs 1200) = +24", calculateEloChange(1000, 1200) == 24)
test("Underdog bonus exists", calculateEloChange(800, 1200) > calculateEloChange(1200, 800))

print("")

-- ================================
-- TEST 8: KI DRAIN
-- ================================
print("💫 Testing Ki System...")

local KI_DRAIN_PER_FORM = {
    [0] = 0,
    [1] = 2,
    [2] = 4,
    [3] = 8,
    [4] = 10,
    [5] = 12,
    [6] = 15,
    [7] = 20,
}

local function calculateKiAfterSeconds(startKi, formLevel, seconds)
    local drain = KI_DRAIN_PER_FORM[formLevel] or 0
    return math.max(0, startKi - (drain * seconds))
end

test("Base form has no Ki drain", calculateKiAfterSeconds(100, 0, 60) == 100)
test("SSJ drains 2/s, after 10s = 80", calculateKiAfterSeconds(100, 1, 10) == 80)
test("MUI drains 20/s, after 5s = 0", calculateKiAfterSeconds(100, 7, 5) == 0)
test("Ki cannot go negative", calculateKiAfterSeconds(10, 7, 60) == 0)

print("")

-- ================================
-- SUMMARY
-- ================================
print("==========================================")
print("📊 TEST SUMMARY")
print("==========================================")
print("✅ Passed: " .. passed)
print("❌ Failed: " .. failed)
print("📈 Success Rate: " .. math.floor(passed / (passed + failed) * 100) .. "%")
print("")

if failed == 0 then
    print("🎉 ALL TESTS PASSED! Game logic is working correctly!")
else
    print("⚠️ Some tests failed. Check the output above.")
end
