local Base = require("combat/combatScript")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script


--------------------------------------------------
-- Spiritual configuration
--------------------------------------------------

local MAX_LEVEL = 6
local BONUS_PER_LEVEL = 10

local LEVEL_COUNTER = "SPIRITUAL_LEVEL_COUNTER"
local ROUND_LOCK    = "SPIRITUAL_ROUND_LOCK"
local LEVEL_CAP     = "SPIRITUAL_LEVEL_CAP"


--------------------------------------------------
-- Animations / Sound
--------------------------------------------------

local ANIMATIONS = {
	"nevermore/spells/spiritual01.json",
	"nevermore/spells/spiritual02.json",
	"nevermore/spells/spiritual03.json",
	"nevermore/spells/spiritual04.json",
	"nevermore/spells/spiritual05.json",
	"nevermore/spells/spiritual06.json"
}

local SOUND = "nevermore/SPIRITUAL.wav"


--------------------------------------------------
-- Returns current Spiritual level
--------------------------------------------------

function Script:getCurrentLevel(unit)

	local bonuses = unit:getBonuses({
		type = LEVEL_COUNTER
	})

	return bonuses:totalValue()

end


--------------------------------------------------
-- Returns Spiritual level cap
--
-- Basic    = 2
-- Advanced = 4
-- Expert   = 6
--------------------------------------------------

function Script:getLevelCap(unit)

	local cap = unit:getBonusesValue({
		type = LEVEL_CAP
	})

	if cap <= 0 then
		return 0
	end

	return math.min(cap, MAX_LEVEL)

end


--------------------------------------------------
-- Returns true if Spiritual was already gained
-- during the current battle round
--------------------------------------------------

function Script:hasRoundLock(unit)

	local bonuses = unit:getBonuses({
		type = ROUND_LOCK
	})

	return bonuses:totalValue() > 0

end


--------------------------------------------------
-- Adds round lock
--
-- Internal Lua state only.
-- No sourceID is used.
--------------------------------------------------

function Script:addRoundLock(server, battle, unit)

	server:addUnitBonus(battle, unit, {
		type       = ROUND_LOCK,
		sourceType = ENUM.BonusSource.other,
		val        = 1,
		valueType  = ENUM.BonusValueType.baseNumber,
		duration   = ENUM.BonusDuration.oneBattle
	}, false)

end


--------------------------------------------------
-- Removes round lock
--------------------------------------------------

function Script:removeRoundLock(server, battle, unit)

	local bonuses = unit:getBonuses({
		type = ROUND_LOCK
	})

	if bonuses:totalValue() > 0 then
		server:removeUnitBonuses(
			battle,
			unit,
			bonuses
		)
	end

end


--------------------------------------------------
-- Updates Spiritual level counter
--------------------------------------------------

function Script:updateLevel(server, battle, unit, newLevel)

	local oldBonuses = unit:getBonuses({
		type = LEVEL_COUNTER
	})

	if oldBonuses:totalValue() > 0 then
		server:removeUnitBonuses(
			battle,
			unit,
			oldBonuses
		)
	end


	server:addUnitBonus(battle, unit, {
		type       = LEVEL_COUNTER,
		sourceType = ENUM.BonusSource.other,
		val        = newLevel,
		valueType  = ENUM.BonusValueType.baseNumber,
		duration   = ENUM.BonusDuration.oneBattle
	}, false)

end


--------------------------------------------------
-- Adds one Spiritual stat level
--
-- Every Spiritual level gives:
--
-- +10% Attack
-- +10% Defence
--------------------------------------------------

function Script:addStatBonus(server, battle, unit)

	--------------------------------------------------
	-- Attack +10%
	--------------------------------------------------

	server:addUnitBonus(battle, unit, {
		type       = "PRIMARY_SKILL",
		subtype    = "attack",
		sourceType = ENUM.BonusSource.other,
		val        = BONUS_PER_LEVEL,
		valueType  = ENUM.BonusValueType.percentToAll,
		duration   = ENUM.BonusDuration.oneBattle
	}, false)


	--------------------------------------------------
	-- Defence +10%
	--------------------------------------------------

	server:addUnitBonus(battle, unit, {
		type       = "PRIMARY_SKILL",
		subtype    = "defence",
		sourceType = ENUM.BonusSource.other,
		val        = BONUS_PER_LEVEL,
		valueType  = ENUM.BonusValueType.percentToAll,
		duration   = ENUM.BonusDuration.oneBattle
	}, false)

end


--------------------------------------------------
-- Attempts to gain one Spiritual level
--------------------------------------------------

function Script:gainLevel(
	server,
	battle,
	unit,
	deferAnimation
)

	--------------------------------------------------
	-- Dead units cannot gain Spiritual
	--------------------------------------------------

	if not unit:isAlive() then
		return
	end


	--------------------------------------------------
	-- Check Spiritual cap
	--------------------------------------------------

	local cap = self:getLevelCap(unit)

	if cap <= 0 then
		return
	end


	--------------------------------------------------
	-- Already gained Spiritual this round
	--------------------------------------------------

	if self:hasRoundLock(unit) then
		return
	end


	--------------------------------------------------
	-- Current Spiritual level
	--------------------------------------------------

	local currentLevel = self:getCurrentLevel(unit)


	--------------------------------------------------
	-- Maximum level reached
	--------------------------------------------------

	if currentLevel >= cap then
		return
	end


	--------------------------------------------------
	-- Gain one level
	--------------------------------------------------

	local newLevel = currentLevel + 1


	--------------------------------------------------
	-- Update level counter
	--------------------------------------------------

	self:updateLevel(
		server,
		battle,
		unit,
		newLevel
	)


	--------------------------------------------------
	-- Add +10% Attack / Defence
	--------------------------------------------------

	self:addStatBonus(
		server,
		battle,
		unit
	)


	--------------------------------------------------
	-- Prevent further Spiritual gains this round
	--------------------------------------------------

	self:addRoundLock(
		server,
		battle,
		unit
	)


	--------------------------------------------------
	-- Play animation + sound
	--------------------------------------------------

	local animation = ANIMATIONS[newLevel]

	if animation then
		server:showBattleAnimation(
			battle,
			{
				{
					unit = unit
				}
			},
			animation,
			SOUND,
			1.0,
			deferAnimation
		)
	end


	--------------------------------------------------
	-- Battle log
	--------------------------------------------------

	self:describe(
		server,
		battle,
		unit,
		newLevel
	)

end


--------------------------------------------------
-- ATTACK
--
-- Active attacks trigger Spiritual.
--
-- Counterattacks do not trigger Spiritual.
--------------------------------------------------

function Script:onAfterAttack(
	server,
	battle,
	unit,
	other,
	payload
)

	if payload and payload.isCounter then
		return
	end


	--------------------------------------------------
	-- Only first strike of a multi-attack
	--------------------------------------------------

	if payload and payload.attackIndex ~= nil then
		if payload.attackIndex ~= 0 then
			return
		end
	end


	self:gainLevel(
		server,
		battle,
		unit,
		false
	)

end


--------------------------------------------------
-- DEFEND
--------------------------------------------------

function Script:onDefend(
	server,
	battle,
	unit,
	other,
	payload
)

	self:gainLevel(
		server,
		battle,
		unit,
		false
	)

end


--------------------------------------------------
-- MOVE
--------------------------------------------------

function Script:onAfterMove(
	server,
	battle,
	unit,
	other,
	payload
)

	self:gainLevel(
		server,
		battle,
		unit,
		false
	)

end


--------------------------------------------------
-- SPELLCAST
--
-- deferAnimation = true
-- to avoid conflicting with spell animation
--------------------------------------------------

function Script:onUnitSpellcast(
	server,
	battle,
	unit,
	other,
	payload
)

	self:gainLevel(
		server,
		battle,
		unit,
		true
	)

end


--------------------------------------------------
-- NEW BATTLE ROUND
--
-- Remove the round lock so each unit may gain
-- one new Spiritual level during the new round.
--------------------------------------------------

function Script:onRoundStart(
	server,
	battle,
	unit,
	other,
	payload
)

	self:removeRoundLock(
		server,
		battle,
		unit
	)

end


--------------------------------------------------
-- Battle log
--------------------------------------------------

function Script:describe(
	server,
	battle,
	unit,
	newLevel
)

	local count = unit:getCount()

	server:appendLog(battle, {
		append = {
			"core.bonus.SPIRITUAL_LEVEL_COUNTER.description"
		},

		replaceStrings = {
			unit:getCreature():getNameTextID(count)
		},

		replaceNumbers = {
			newLevel
		}
	})

end


return Script