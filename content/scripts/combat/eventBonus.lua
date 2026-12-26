local Base = require("combat/combatScript")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:applyEffects(event, server, battle, unit, other, payload)
    if self.event ~= event then
        return
    end

    if self.onlyAlive ~= false and not unit:isAlive() then
        return
    end

    if self.allowCounter == false and payload.isCounter then
        return
    end

    for _, effect in ipairs(self.effect or {}) do
        local target = unit

        if effect.targetEnemy then
            target = other
        end

        if target and effect.action == "bonus" then
            server:addUnitBonus(
                battle,
                target,
                effect.bonus,
                effect.cumulative ~= false
            )
        end
    end
end

function Script:onAfterAttack(server, battle, unit, other, payload)
    self:applyEffects("onAfterAttack", server, battle, unit, other, payload)
end

function Script:onAfterAttacked(server, battle, unit, other, payload)
    self:applyEffects("onAfterAttacked", server, battle, unit, other, payload)
end

function Script:onUnitSpellcast(server, battle, unit, other, payload)
    self:applyEffects("onUnitSpellcast", server, battle, unit, other, payload)
end

function Script:onDefend(server, battle, unit, other, payload)
    self:applyEffects("onDefend", server, battle, unit, other, payload)
end

function Script:onWait(server, battle, unit, other, payload)
    self:applyEffects("onWait", server, battle, unit, other, payload)
end

function Script:onRoundStart(server, battle, unit, other, payload)
    self:applyEffects("onRoundStart", server, battle, unit, other, payload)
end

function Script:onBattleStart(server, battle, unit, other, payload)
    self:applyEffects("onBattleStart", server, battle, unit, other, payload)
end

return Script