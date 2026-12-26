local Script = {}


--------------------------------------------------
-- Howl of the Banshee
--------------------------------------------------

local SCREAMER = "nevermore:n_3lvl_arm"
local HOWLER   = "nevermore:n_3lvl_arm_up"

local HOWL_ANIMATION = "nevermore/spells/magScream.def"
local HOWL_SOUND     = "nevermore/MSCREAM.wav"
local HOWL_TRANSPARENCY = 0.7

local FEAR_ANIMATION = "nevermore/spells/nfear.def"
local FEAR_TRANSPARENCY = 1.0


--------------------------------------------------
-- Check whether caster is Screamer / Howler
--------------------------------------------------

local function isHowlCaster(unit)

	if not unit then
		return false
	end

	local creature = unit:getCreature()

	if not creature then
		return false
	end

	local key = creature:getJsonKey()

	return
		key == SCREAMER
		or
		key == HOWLER

end


--------------------------------------------------
-- Immunity
--
-- IMPORTANT:
--
-- These bonuses may have val = 0.
-- Therefore use hasBonuses() instead of
-- totalValue() > 0.
--------------------------------------------------

local function isImmune(unit)

	--------------------------------------------------
	-- Mind immunity
	--------------------------------------------------

	if unit:hasBonuses({
		type = "MIND_IMMUNITY"
	}) then
		return true
	end


	--------------------------------------------------
	-- Undead
	--------------------------------------------------

	if unit:hasBonuses({
		type = "UNDEAD"
	}) then
		return true
	end


	--------------------------------------------------
	-- Mechanical
	--------------------------------------------------

	if unit:hasBonuses({
		type = "MECHANICAL"
	}) then
		return true
	end


	--------------------------------------------------
	-- Siege weapon
	--------------------------------------------------

	if unit:hasBonuses({
		type = "SIEGE_WEAPON"
	}) then
		return true
	end


	return false

end


--------------------------------------------------
-- Check whether target is adjacent to caster
--
-- Works for single-wide and double-wide targets.
--------------------------------------------------

local function isAdjacent(caster, target)

	local surrounding =
		caster:getSurroundingHexes()

	local targetHexes =
		target:getHexes()


	for i = 1, targetHexes:size() do

		local hex =
			targetHexes:at(i)

		if surrounding:contains(hex) then
			return true
		end

	end


	return false

end


--------------------------------------------------
-- Find all valid enemies around caster
--------------------------------------------------

local function getAffectedEnemies(
	battle,
	caster,
	mechanics
)

	local result = {}

	local casterSide =
		mechanics:getCasterSide()


	local units =
		battle:getUnitsIf(function(unit)

			--------------------------------------------------
			-- Must be alive
			--------------------------------------------------

			if not unit:isAlive() then
				return false
			end


			--------------------------------------------------
			-- Enemy only
			--------------------------------------------------

			if unit:getSide() == casterSide then
				return false
			end


			--------------------------------------------------
			-- Immunity
			--------------------------------------------------

			if isImmune(unit) then
				return false
			end


			--------------------------------------------------
			-- Adjacent only
			--------------------------------------------------

			if not isAdjacent(caster, unit) then
				return false
			end


			return true

		end)


	for _, unit in ipairs(units) do

		table.insert(
			result,
			unit
		)

	end


	return result

end


--------------------------------------------------
-- Get possible random destinations
--------------------------------------------------

local function getPossibleDestinations(
	battle,
	target
)

	local result = {}

	local allHexes =
		battle:getAllPossibleHexes()


	for i = 1, allHexes:size() do

		local hex =
			allHexes:at(i)


		--------------------------------------------------
		-- Valid battlefield hex
		--------------------------------------------------

		if hex:isAvailable() then


			--------------------------------------------------
			-- Do not choose current occupied position
			--------------------------------------------------

			if not target:coversPos(hex) then


				--------------------------------------------------
				-- Unit must be able to legally occupy /
				-- eventually reach this position.
				--------------------------------------------------

				if battle:isAccessibleForUnit(
					target,
					hex
				) then

					table.insert(
						result,
						hex
					)

				end

			end

		end

	end


	return result

end


--------------------------------------------------
-- Teleport one frightened target
--------------------------------------------------

local function scatterTarget(
	server,
	battle,
	target
)

	local destinations =
		getPossibleDestinations(
			battle,
			target
		)


	--------------------------------------------------
	-- No valid destination
	--------------------------------------------------

	if #destinations == 0 then
		return
	end


	--------------------------------------------------
	-- Random destination
	--------------------------------------------------

	local index =
		server:rngInt(
			1,
			#destinations
		)


	local destination =
		destinations[index]


	--------------------------------------------------
	-- Teleport
	--
	-- true = teleport semantics
	--
	-- Used for all units to avoid pathfinding issues
	-- with flying / double-wide creatures.
	--------------------------------------------------

	server:moveUnit(
		battle,
		target,
		destination,
		true
	)

end


--------------------------------------------------
-- SPELL EFFECT INTERFACE
--------------------------------------------------


--------------------------------------------------
-- General applicability
--------------------------------------------------

function Script:applicableGeneral(
	mechanics,
	problem
)

	local caster =
		mechanics:getUnitCaster()


	if not caster then
		return false
	end


	return isHowlCaster(caster)

end


--------------------------------------------------
-- NO_TARGET spell
--------------------------------------------------

function Script:transformTarget(
	mechanics,
	aimPoint,
	spellTarget
)

	return spellTarget

end


--------------------------------------------------
-- No selected target required
--------------------------------------------------

function Script:applicableTarget(
	mechanics,
	problem,
	target
)

	return true

end


--------------------------------------------------
-- Keep target unchanged
--------------------------------------------------

function Script:filterTarget(
	mechanics,
	target
)

	return target

end


--------------------------------------------------
-- NO_TARGET
--------------------------------------------------

function Script:adjustTargetTypes(
	mechanics,
	types
)

	return types

end


--------------------------------------------------
-- We handle affected units ourselves
--------------------------------------------------

function Script:adjustAffectedHexes(
	mechanics,
	hexes,
	spellTarget
)

	return hexes

end


--------------------------------------------------
-- No direct damage / healing
--------------------------------------------------

function Script:getHealthChange(
	mechanics,
	spellTarget
)

	return {
		hpDelta = 0,
		unitsDelta = 0
	}

end


--------------------------------------------------
-- APPLY HOWL
--------------------------------------------------

function Script:apply(
	mechanics,
	server,
	target
)

	local caster =
		mechanics:getUnitCaster()


	if not caster then
		return
	end


	--------------------------------------------------
	-- Screamer / Howler only
	--------------------------------------------------

	if not isHowlCaster(caster) then
		return
	end


	local battle =
		mechanics:getBattle()


	--------------------------------------------------
	-- Find affected enemies BEFORE any movement
	--------------------------------------------------

	local enemies =
		getAffectedEnemies(
			battle,
			caster,
			mechanics
		)


	--------------------------------------------------
	-- Play Howl animation + sound on caster
	--------------------------------------------------

	server:showBattleAnimation(
		battle,
		{
			{
				unit = caster
			}
		},
		HOWL_ANIMATION,
		HOWL_SOUND,
		HOWL_TRANSPARENCY,
		false
	)


	--------------------------------------------------
	-- Build Fear animation target list
	--------------------------------------------------

	local fearTargets = {}


	for _, enemy in ipairs(enemies) do

		if enemy:isAlive()
			and not isImmune(enemy)
		then

			table.insert(
				fearTargets,
				{
					unit = enemy
				}
			)

		end

	end


	--------------------------------------------------
	-- All affected enemies show Fear simultaneously
	--------------------------------------------------

	if #fearTargets > 0 then

		server:showBattleAnimation(
			battle,
			fearTargets,
			FEAR_ANIMATION,
			"",
			FEAR_TRANSPARENCY,
			false
		)

	end


	--------------------------------------------------
	-- Teleport all affected enemies
	--------------------------------------------------

	for _, enemy in ipairs(enemies) do

		if enemy:isAlive()
			and not isImmune(enemy)
		then

			scatterTarget(
				server,
				battle,
				enemy
			)

		end

	end

end


return Script