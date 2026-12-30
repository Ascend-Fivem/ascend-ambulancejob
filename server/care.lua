-- Treating and reviving somebody, and the medical items.
local DISTANCE = 4.0 -- metres
local SLACK = 500 -- milliseconds: the clocks of the server and of the game are not the same

---@class Care
---@field item string
---@field isMedic boolean only the doctors on duty
---@field getDuration fun(): number
---@field canHelp fun(target: number): boolean
---@field help fun(target: number)
---@field done string the text for the one who helps

---@type table<string, Care>
local cares = {
    treat = {
        item = 'bandage',
        isMedic = true,
        getDuration = function() return 5000 end,
        canHelp = function(target) return not Ems.Dead.isDown(target) end,
        help = function(target)
            Ems.Injuries.clearWeapons(target)
            TriggerClientEvent('hospital:client:HealInjuries', target, 'full')
        end,
        done = 'success.helped_player'
    },
    revive = {
        item = 'firstaid',
        isMedic = true,
        getDuration = function() return 5000 end,
        canHelp = Ems.Dead.isDown,
        help = Ascend.Functions.RevivePlayer,
        done = 'success.revived'
    },
    firstaid = {
        item = 'firstaid',
        isMedic = false,
        getDuration = function() return math.random(30000, 60000) end,
        canHelp = Ems.Dead.canBeHelped,
        help = Ascend.Functions.RevivePlayer,
        done = 'success.revived'
    }
}

---@param source number
---@param item string
---@return boolean
local function hasItem(source, item)
    return (exports.ox_inventory:GetItemCount(source, item) or 0) > 0
end

---@type table<number, { kind: string, target: number, startedAt: number, duration: number }?>
local current = {}

---@param source number
---@param kind any
---@param target any
---@return string? problem the name of a text
local function findProblem(source, kind, target)
    local care = cares[kind]
    if not care or Ems.Dead.isDown(source) then return 'error.impossible' end
    if care.isMedic and not Ems.getMedicJob(source) then return 'error.not_ems' end
    if not target or target == source or not Ems.getPlayer(target) then return 'error.no_player' end
    if not Ems.isNear(source, target, DISTANCE) then return 'error.no_player' end
    if not hasItem(source, care.item) then return care.item == 'bandage' and 'error.no_bandage' or 'error.no_firstaid' end
end

lib.callback.register('ascend-ambulancejob:startCare', function(source, kind, target)
    target = tonumber(target)
    kind = type(kind) == 'string' and kind or ''

    local problem = findProblem(source, kind, target)
    if problem then return nil, Lang:t(problem) end

    local care = cares[kind]
    if not care.canHelp(target) then return nil, Lang:t('error.cant_help') end

    local duration = care.getDuration()
    current[source] = { kind = kind, target = target, startedAt = GetGameTimer(), duration = duration }

    return duration
end)

lib.callback.register('ascend-ambulancejob:finishCare', function(source)
    local started = current[source]
    current[source] = nil
    if not started or GetGameTimer() - started.startedAt < started.duration - SLACK then return false, Lang:t('error.failed') end

    local care, target = cares[started.kind], started.target
    local problem = findProblem(source, started.kind, target)
    if problem then return false, Lang:t(problem) end

    -- They got up, or fell, in the meantime.
    if Ems.Dead.isDown(target) ~= (started.kind ~= 'treat') then return false, Lang:t('error.cant_help') end
    if not exports.ox_inventory:RemoveItem(source, care.item, 1) then return false, Lang:t('error.no_item') end

    care.help(target)

    return true, Lang:t(care.done)
end)

AddEventHandler('playerDropped', function()
    current[source] = nil
end)

-- Items --------------------------------------------------------------------------------------------
-- The bandage is an item of ox_inventory, which uses it up and heals. client/items.lua adds the bleeding.

local ITEMS = {
    firstaid = 'hospital:client:UseFirstAid',
    ifaks = 'hospital:client:UseIfaks',
    painkillers = 'hospital:client:UsePainkillers'
}

for name, event in pairs(ITEMS) do
    Ascend.Functions.CreateUseableItem(name, function(source)
        TriggerClientEvent(event, source)
    end)
end

---The game of the player asks for the effect once the gesture is over.
lib.callback.register('ascend-ambulancejob:useUp', function(source, item)
    if item ~= 'ifaks' and item ~= 'painkillers' or Ems.Dead.isDown(source) then return false end

    return exports.ox_inventory:RemoveItem(source, item, 1) == true
end)
