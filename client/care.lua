-- Helping another player: the options on them, the commands of the doctors and the first aid kit.
local DISTANCE = 3.0 -- metres
local MENU = 'ascend-ambulancejob:status'

local KNEEL = { scenario = 'KNEEL_INSPECT' }
local LABELS = {
    treat = 'progress.healing',
    revive = 'progress.revive',
    firstaid = 'progress.first_aid'
}

---@return number? target the server id of the closest player
local function getClosestPlayer()
    local player = lib.getClosestPlayer(GetEntityCoords(cache.ped), DISTANCE)
    if player then return GetPlayerServerId(player) end

    Ems.notify(Lang:t('error.no_player'), 'error')
end

---@param kind 'treat' | 'revive' | 'firstaid'
---@param target? number
local function help(kind, target)
    target = target or getClosestPlayer()
    if not target or Ems.isDown or lib.progressActive() then return end

    local duration, problem = lib.callback.await('ascend-ambulancejob:startCare', false, kind, target)
    if not duration then return Ems.showResult(false, problem) end
    if not Ems.progress(Lang:t(LABELS[kind]), duration, KNEEL) then return Ems.notify(Lang:t('error.canceled'), 'error') end

    Ems.showResult(lib.callback.await('ascend-ambulancejob:finishCare', false))
end

-- The injuries of somebody ---------------------------------------------------------------------------

---@param target? number
local function showStatus(target)
    target = target or getClosestPlayer()
    if not target then return end

    local status = lib.callback.await('ascend-ambulancejob:getStatus', false, target)
    if not status then return Ems.notify(Lang:t('error.no_player'), 'error') end

    local options = {}

    for part, severity in pairs(status.limbs) do
        options[#options + 1] = {
            title = Config.BodyParts[part].label,
            description = Config.WoundStates[severity],
            icon = 'bandage'
        }
    end

    table.sort(options, function(a, b) return a.title < b.title end)

    if status.isBleeding > 0 then
        options[#options + 1] = {
            title = Lang:t('menu.bleeding'),
            description = Config.BleedingStates[status.isBleeding].label,
            icon = 'droplet'
        }
    end

    for _, weapon in ipairs(status.weapons) do
        options[#options + 1] = { title = Lang:t('menu.weapon_wound'), description = weapon, icon = 'gun' }
    end

    if #options == 0 then return Ems.notify(Lang:t('success.healthy_player'), 'success') end

    options[#options + 1] = {
        title = Lang:t('menu.treat'),
        icon = 'kit-medical',
        onSelect = function() help('treat', target) end
    }

    lib.registerContext({ id = MENU, title = Lang:t('menu.status'), options = options })
    lib.showContext(MENU)
end

-- ZexM takes the mouse back when a menu of the game opens.
AddEventHandler('sixm:focusLost', function(resource)
    local menu = resource == 'ox_lib' and lib.getOpenContextMenu()
    if menu and menu:find('ascend-ambulancejob', 1, true) == 1 then lib.hideContext() end
end)

-- Commands and items -------------------------------------------------------------------------------

RegisterNetEvent('hospital:client:CheckStatus', function() showStatus() end)
RegisterNetEvent('hospital:client:TreatWounds', function() help('treat') end)
RegisterNetEvent('hospital:client:RevivePlayer', function() help('revive') end)

RegisterNetEvent('hospital:client:UseFirstAid', function()
    help(Ems.isMedic() and 'revive' or 'firstaid')
end)

-- Aiming at a player -------------------------------------------------------------------------------

---@param ped number
---@return boolean
local function isDead(ped)
    return IsEntityDead(ped) == true
end

---@param ped number
---@return number? target
local function getServerId(ped)
    local player = NetworkGetPlayerIndexFromPed(ped)
    if player and player ~= -1 then return GetPlayerServerId(player) end
end

exports.ox_target:addGlobalPlayer({
    {
        name = 'ascend-ambulancejob:status',
        icon = 'fas fa-stethoscope',
        label = Lang:t('target.status'),
        distance = DISTANCE,
        canInteract = function() return Ems.isMedic() end,
        onSelect = function(data) showStatus(getServerId(data.entity)) end
    },
    {
        name = 'ascend-ambulancejob:treat',
        icon = 'fas fa-bandage',
        label = Lang:t('target.treat'),
        items = 'bandage',
        distance = DISTANCE,
        canInteract = function(ped) return Ems.isMedic() and not isDead(ped) end,
        onSelect = function(data) help('treat', getServerId(data.entity)) end
    },
    {
        name = 'ascend-ambulancejob:revive',
        icon = 'fas fa-heart-pulse',
        label = Lang:t('target.revive'),
        items = 'firstaid',
        distance = DISTANCE,
        canInteract = function(ped) return Ems.isMedic() and isDead(ped) end,
        onSelect = function(data) help('revive', getServerId(data.entity)) end
    },
    {
        name = 'ascend-ambulancejob:firstaid',
        icon = 'fas fa-kit-medical',
        label = Lang:t('target.first_aid'),
        items = 'firstaid',
        distance = DISTANCE,
        canInteract = function(ped) return not Ems.isMedic() and isDead(ped) end,
        onSelect = function(data) help('firstaid', getServerId(data.entity)) end
    }
})
