local Script = setmetatable({}, {__index = Base})
Script.__index = Script


--------------------------------------------------
-- Paradoxical Shots
--
-- Ranged damage:
--
-- Distance 1-4 : 100%
-- Distance 5   : 110%
-- Distance 6   : 120%
-- Distance 7   : 130%
-- Distance 8   : 140%
-- Distance 9+  : 150%
--
-- The creature should also have:
--
-- NO_DISTANCE_PENALTY
--------------------------------------------------


--------------------------------------------------
-- Convert VCMI odd-row offset coordinates
-- into cube coordinates.
--
-- VCMI battlefield:
--
-- x = column
-- y = row
--
-- Odd rows are shifted half a hex to the right.
--------------------------------------------------

local function toCube(hex)

	local col = hex:getX()
	local row = hex:getY()

	local q =
		col
		-
		(
			row
			-
			(row % 2)
		)
		/
		2

	local r = row

	local x = q
	local z = r
	local y = -x - z

	return x, y, z

end


--------------------------------------------------
-- Calculate exact hex distance
--------------------------------------------------

local function hexDistance(
	fromHex,
	toHex
)

	local x1, y1, z1 =
		toCube(fromHex)

	local x2, y2, z2 =
		toCube(toHex)


	return math.max(
		math.abs(x1 - x2),
		math.abs(y1 - y2),
		math.abs(z1 - z2)
	)

end


--------------------------------------------------
-- Paradoxical Shots damage factor
--------------------------------------------------

function Script:getParadoxicalShotsFactor(info)

	--------------------------------------------------
	-- Ability only matters if attacker actually
	-- possesses it.
	--------------------------------------------------

	if not self:hasBonusOfType(
		info.attackerBonuses,
		"PARADOXICAL_SHOTS"
	) then

		return 0

	end


	--------------------------------------------------
	-- Ranged attacks only
	--------------------------------------------------

	if not info.shooting then
		return 0
	end


	--------------------------------------------------
	-- Calculate distance using attack positions
	-- supplied by the damage calculator.
	--
	-- This also works correctly for AI damage
	-- prediction because attackerHex / defenderHex
	-- may differ from the units' current positions.
	--------------------------------------------------

	local distance =
		hexDistance(
			info.attackerHex,
			info.defenderHex
		)


	--------------------------------------------------
	-- Distance 1-4:
	--
	-- normal 100% damage
	--------------------------------------------------

	if distance <= 4 then
		return 0
	end


	--------------------------------------------------
	-- Every hex beyond 4 gives +10%.
	--
	-- 5 = +10%
	-- 6 = +20%
	-- 7 = +30%
	-- 8 = +40%
	-- 9 = +50%
	--------------------------------------------------

	local bonus =
		(distance - 4)
		*
		0.10


	--------------------------------------------------
	-- Maximum +50%
	--------------------------------------------------

	if bonus > 1.00 then
		bonus = 1.00
	end


	return bonus

end


--------------------------------------------------
-- Tell VCMI this patch reads our custom bonus.
--------------------------------------------------

Script:declareBonus(
	"PARADOXICAL_SHOTS"
)


--------------------------------------------------
-- Add the factor to damage calculation.
--------------------------------------------------

Script:addDamageFactor(
	"getParadoxicalShotsFactor"
)


return Script