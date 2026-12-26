local Base = require("combat/combatScript")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script


--------------------------------------------------
-- Inferno Phantasm Knockback
--------------------------------------------------

local PHANTASM =
	"nevermore:n_4lvl_fantazm_up"

local FEAR_ANIMATION =
	"nevermore/spells/nfear.def"

local FEAR_TRANSPARENCY = 1.0


--------------------------------------------------
-- Text ID
--
-- Actual English text is stored in script JSON:
--
-- nevermore.script.phantasmKnockback.description
--
-- Lua contains no user-visible English sentence.
--------------------------------------------------

local LOG_TEXT_ID =
	"nevermore.script.phantasmKnockback.description"


--------------------------------------------------
-- Used to identify our temporary
-- BLOCKS_RETALIATION bonus
--------------------------------------------------

local RETALIATION_STACKING =
	"nevermorePhantasmKnockback"


--------------------------------------------------
-- Move a BattleHex one hex in a direction
--------------------------------------------------

local function moveHex(hex, direction)

	if direction == "northWest" then
		return hex:copyToNorthWest()

	elseif direction == "northEast" then
		return hex:copyToNorthEast()

	elseif direction == "east" then
		return hex:copyToEast()

	elseif direction == "southEast" then
		return hex:copyToSouthEast()

	elseif direction == "southWest" then
		return hex:copyToSouthWest()

	elseif direction == "west" then
		return hex:copyToWest()

	end

	return nil

end


--------------------------------------------------
-- Inferno Phantasm check
--------------------------------------------------

local function isPhantasm(unit)

	if not unit then
		return false
	end

	local creature =
		unit:getCreature()

	if not creature then
		return false
	end

	return
		creature:getJsonKey()
		==
		PHANTASM

end


--------------------------------------------------
-- Only SIEGE_WEAPON is immune
--
-- UNDEAD
-- MECHANICAL
-- MIND_IMMUNITY
--
-- are NOT immune because this is a physical
-- displacement rather than a mind effect.
--------------------------------------------------

local function isImmune(target)

	return target:hasBonuses({
		type = "SIEGE_WEAPON"
	})

end


--------------------------------------------------
-- Determine attack direction
--
-- Inferno Phantasm is double-wide.
-- Check every attacker hex against every
-- target hex.
--
-- The target is pushed CONTINUING in the
-- attack direction.
--------------------------------------------------

local function getAttackDirection(
	attacker,
	target
)

	local attackerHexes =
		attacker:getHexes()

	local targetHexes =
		target:getHexes()


	for i = 1, attackerHexes:size() do

		local hex =
			attackerHexes:at(i)


		if targetHexes:contains(
			hex:copyToNorthWest()
		) then

			return "northWest"

		end


		if targetHexes:contains(
			hex:copyToNorthEast()
		) then

			return "northEast"

		end


		if targetHexes:contains(
			hex:copyToEast()
		) then

			return "east"

		end


		if targetHexes:contains(
			hex:copyToSouthEast()
		) then

			return "southEast"

		end


		if targetHexes:contains(
			hex:copyToSouthWest()
		) then

			return "southWest"

		end


		if targetHexes:contains(
			hex:copyToWest()
		) then

			return "west"

		end

	end


	return nil

end


--------------------------------------------------
-- Obstacle check
--------------------------------------------------

local function hasObstacle(
	battle,
	hex
)

	local obstacles =
		battle:getObstaclesOnPos(
			hex,
			false
		)


	if not obstacles then
		return false
	end


	if type(obstacles) == "table" then

		return #obstacles > 0

	end


	if obstacles.size then

		return obstacles:size() > 0

	end


	return false

end


--------------------------------------------------
-- Can target be knocked back exactly one hex?
--
-- Handles:
--
-- single-wide targets
-- double-wide targets
-- battlefield borders
-- other creatures
-- obstacles
--------------------------------------------------

local function canKnockback(
	battle,
	target,
	direction
)

	local currentHexes =
		target:getHexes()


	--------------------------------------------------
	-- Shift every occupied target hex one step.
	--------------------------------------------------

	for i = 1, currentHexes:size() do

		local currentHex =
			currentHexes:at(i)


		local newHex =
			moveHex(
				currentHex,
				direction
			)


		--------------------------------------------------
		-- Battlefield boundary
		--------------------------------------------------

		if not newHex then
			return false
		end


		if not newHex:isValid() then
			return false
		end


		if not newHex:isAvailable() then
			return false
		end


		--------------------------------------------------
		-- Creature occupying destination
		--------------------------------------------------

		local occupyingUnit =
			battle:getUnitByPos(
				newHex,
				true
			)


		if occupyingUnit then

			--------------------------------------------------
			-- A double-wide creature moving one hex
			-- can overlap one of its own OLD hexes.
			--------------------------------------------------

			if occupyingUnit:unitID()
				~= target:unitID()
			then

				return false

			end

		end


		--------------------------------------------------
		-- Obstacle blocks knockback
		--------------------------------------------------

		if hasObstacle(
			battle,
			newHex
		) then

			return false

		end

	end


	--------------------------------------------------
	-- Destination front hex
	--------------------------------------------------

	local destination =
		moveHex(
			target:getPosition(),
			direction
		)


	if not destination then
		return false
	end


	--------------------------------------------------
	-- Final VCMI validation
	--------------------------------------------------

	if not battle:isAccessibleForUnit(
		target,
		destination
	) then

		return false

	end


	return true

end


--------------------------------------------------
-- Find the temporary retaliation-blocking bonus
--------------------------------------------------

local function getKnockbackRetaliationBonuses(unit)

	return unit:getBonuses({
		type = "BLOCKS_RETALIATION"
	}):filter(function(bonus)

		return
			bonus:getStacking()
			==
			RETALIATION_STACKING

	end)

end


--------------------------------------------------
-- Was knockback successfully triggered?
--------------------------------------------------

local function knockbackIsArmed(unit)

	local bonuses =
		getKnockbackRetaliationBonuses(unit)

	return bonuses:size() > 0

end


--------------------------------------------------
-- Temporarily disable retaliation
--------------------------------------------------

local function armKnockback(
	server,
	battle,
	unit
)

	server:addUnitBonus(
		battle,
		unit,
		{
			type =
				"BLOCKS_RETALIATION",

			sourceType =
				ENUM.BonusSource.other,

			val = 0,

			hidden = true,

			stacking =
				RETALIATION_STACKING,

			valueType =
				ENUM.BonusValueType.baseNumber,

			duration =
				ENUM.BonusDuration.oneBattle
		},
		false
	)

end


--------------------------------------------------
-- Remove temporary retaliation blocker
--------------------------------------------------

local function disarmKnockback(
	server,
	battle,
	unit
)

	local bonuses =
		getKnockbackRetaliationBonuses(unit)


	if bonuses:size() > 0 then

		server:removeUnitBonuses(
			battle,
			unit,
			bonuses
		)

	end

end


--------------------------------------------------
-- Battle log
--
-- Actual sentence comes from JSON / translation.
--------------------------------------------------

local function describeKnockback(
	server,
	battle,
	target
)

	local count =
		target:getCount()


	server:appendLog(
		battle,
		{
			append = {
				LOG_TEXT_ID
			},

			replaceStrings = {
				target:getCreature():getNameTextID(
					count
				)
			}
		}
	)

end


--------------------------------------------------
-- Perform actual knockback
--------------------------------------------------

local function knockback(
	server,
	battle,
	target,
	direction
)

	local destination =
		moveHex(
			target:getPosition(),
			direction
		)


	if not destination then
		return
	end


	--------------------------------------------------
	-- Fear animation
	--------------------------------------------------

	server:showBattleAnimation(
		battle,
		{
			{
				unit = target
			}
		},
		FEAR_ANIMATION,
		"",
		FEAR_TRANSPARENCY,
		false
	)


	--------------------------------------------------
	-- Forced one-hex displacement
	--
	-- true = teleport semantics
	--------------------------------------------------

	server:moveUnit(
		battle,
		target,
		destination,
		true
	)


	--------------------------------------------------
	-- Combat log
	--------------------------------------------------

	describeKnockback(
		server,
		battle,
		target
	)

end


--------------------------------------------------
-- BEFORE ATTACK
--
-- Decide whether this particular attack will
-- trigger knockback BEFORE retaliation can happen.
--------------------------------------------------

function Script:onBeforeAttack(
	server,
	battle,
	unit,
	other,
	payload
)

	--------------------------------------------------
	-- Clear stale temporary state
	--------------------------------------------------

	disarmKnockback(
		server,
		battle,
		unit
	)


	--------------------------------------------------
	-- Inferno Phantasm only
	--------------------------------------------------

	if not isPhantasm(unit) then
		return
	end


	--------------------------------------------------
	-- Target required
	--------------------------------------------------

	if not other then
		return
	end


	if not other:isAlive() then
		return
	end


	--------------------------------------------------
	-- Siege Weapon immunity
	--------------------------------------------------

	if isImmune(other) then
		return
	end


	--------------------------------------------------
	-- Melee only
	--------------------------------------------------

	if payload
		and payload.ranged
	then

		return

	end


	--------------------------------------------------
	-- Must actually be a valid adjacent melee attack
	--------------------------------------------------

	if not battle:isMeleeAttackPossible(
		unit,
		other
	) then

		return

	end


	--------------------------------------------------
	-- Determine push direction
	--------------------------------------------------

	local direction =
		getAttackDirection(
			unit,
			other
		)


	if not direction then
		return
	end


	--------------------------------------------------
	-- If destination is blocked:
	--
	-- no proc
	-- no retaliation block
	--
	-- Target retaliates normally.
	--------------------------------------------------

	if not canKnockback(
		battle,
		other,
		direction
	) then

		return

	end


	--------------------------------------------------
	-- Chance comes from creature JSON:
	--
	-- "val" : 50
	--------------------------------------------------

	local chance =
		self.val or 50


	if chance <= 0 then
		return
	end


	--------------------------------------------------
	-- Percentage roll
	--------------------------------------------------

	local triggered =
		server:rollCombatAbility(
			battle,
			unit,
			chance
		)


	if not triggered then
		return
	end


	--------------------------------------------------
	-- SUCCESS
	--
	-- Target cannot retaliate against this attack.
	--------------------------------------------------

	armKnockback(
		server,
		battle,
		unit
	)

end


--------------------------------------------------
-- AFTER ATTACK
--------------------------------------------------

function Script:onAfterAttack(
	server,
	battle,
	unit,
	other,
	payload
)

	--------------------------------------------------
	-- Knockback did not trigger
	--------------------------------------------------

	if not knockbackIsArmed(unit) then
		return
	end



	--------------------------------------------------
	-- Target may have died from the attack
	--------------------------------------------------

	if not other then
		return
	end


	if not other:isAlive() then
		return
	end


	--------------------------------------------------
	-- Recalculate direction
	--------------------------------------------------

	local direction =
		getAttackDirection(
			unit,
			other
		)


	if not direction then
		return
	end


	--------------------------------------------------
	-- Recheck battlefield state
	--------------------------------------------------

	if not canKnockback(
		battle,
		other,
		direction
	) then

		return

	end


	--------------------------------------------------
	-- Knock target back
	--------------------------------------------------

	knockback(
		server,
		battle,
		other,
		direction
	)

end


return Script