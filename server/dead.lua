-- Players who are down: first the last stand, where they can be helped, then dead, where they can respawn.
-- ascend-base sees the deaths and gets the players up. This file decides when and where.
local Dead = {}
Ems.Dead = Dead

---@class Down
---@field stage 'laststand' | 'dead'
---@field endsAt number the end of the last stand
---@field respawn? { hospital?: Hospital, bed?: HospitalPoint } they asked to get up

---@type table<number, Down?>
local downs = {}

---@param source number
---@return boolean
function Dead.isDown(source)
    return downs[source] ~= nil
end

---@param source number
---@return boolean
function Dead.isRespawning(source)
    return downs[source] ~= nil and downs[source].respawn ~= nil
end

---@param source number
---@return number seconds left before they bleed out, 0 if they are dead
local function getTimeLeft(source)
    local down = downs[source]
    if not down or down.stage == 'dead' then return 0 end

    return math.max(0, math.ceil((down.endsAt - GetGameTimer()) / 1000))
end

---@param source number
---@return boolean canHelp with a first aid kit, without being a doctor
function Dead.canBeHelped(source)
    local left = getTimeLeft(source)

    return left > 0 and left <= Config.MinimumRevive
end

-- Who did it ---------------------------------------------------------------------------------------

---@type table<number, { shooter: number?, weapon: string, at: number }?>
local kills = {}

AddEventHandler('sixm:playerKilled', function(victim, shooter, hit)
    victim = tonumber(victim)
    if not victim or type(hit) ~= 'table' then return end

    kills[victim] = {
        shooter = tonumber(shooter),
        weapon = tostring(hit.weaponName or ''),
        at = GetGameTimer()
    }
end)

---@param source number
local function logDeath(source)
    local kill = kills[source]
    local isRecent = kill and GetGameTimer() - kill.at < 10000
    local shooter = isRecent and kill.shooter and GetPlayerName(kill.shooter)
    local weapon = isRecent and kill.weapon or ''
    local name = GetPlayerName(source)

    kills[source] = nil

    TriggerEvent('ascend-log:server:CreateLog', 'death', Lang:t('logs.death_log_title', { playername = name, playerid = source }), 'red',
        Lang:t('logs.death_log_message', {
            killername = shooter and ('%s (%s)'):format(shooter, kill.shooter) or Lang:t('info.self_death'),
            playername = name,
            weaponlabel = Ems.Injuries.getWeaponLabel(weapon),
            weaponname = weapon ~= '' and weapon or Lang:t('info.wep_unknown')
        }))
end

-- Down ---------------------------------------------------------------------------------------------

---@param source number
---@param stage 'laststand' | 'dead'
local function setStage(source, stage)
    local player = Ems.getPlayer(source)
    if not player then return end

    downs[source].stage = stage
    player.Functions.SetMetaData('inlaststand', stage == 'laststand')
    player.Functions.SetMetaData('isdead', stage == 'dead')
    TriggerClientEvent('hospital:client:Down', source, stage, getTimeLeft(source))
    Ems.alertDoctors(Ems.getCoords(source), Lang:t(stage == 'dead' and 'info.civ_died' or 'info.civ_down'))
end

---@param source number
local function goDown(source)
    if downs[source] or not Ems.getPlayer(source) then return end

    Ems.Beds.leave(source)
    downs[source] = { stage = 'laststand', endsAt = GetGameTimer() + Config.ReviveInterval * 1000 }
    logDeath(source)
    setStage(source, 'laststand')
end

AddEventHandler('Ascend:Server:OnPlayerDied', goDown)

-- They bleed out.
CreateThread(function()
    while true do
        Wait(500)

        for source, down in pairs(downs) do
            if down.stage == 'laststand' and GetGameTimer() >= down.endsAt then
                Ems.notify(source, Lang:t('error.bled_out'), 'error')
                setStage(source, 'dead')
            end
        end
    end
end)

-- This resource was restarted: the players who were down still are.
CreateThread(function()
    Wait(1000)

    for _, source in ipairs(Ascend.Functions.GetPlayers()) do
        if exports['ascend-base']:IsPlayerDead(source) then goDown(source) end
    end
end)

RegisterNetEvent('hospital:server:CallForHelp', function()
    local down = downs[source]
    if not down or down.hasCalled then return end

    down.hasCalled = true
    Ems.alertDoctors(Ems.getCoords(source), Lang:t('info.civ_down'))
end, { debit = 2 })

-- Getting up ---------------------------------------------------------------------------------------

---What a respawn costs. The cash and the bank are not items of the hospital.
---@param source number
local function payRespawn(source)
    local player = Ems.getPlayer(source)
    if not player then return end

    if Config.WipeInventoryOnRespawn then
        exports.ox_inventory:ClearInventory(source, { 'money' })
        Ems.notify(source, Lang:t('error.possessions_taken'), 'error')
    end

    Ems.bill(player)
end

RegisterNetEvent('hospital:server:RespawnAtHospital', function()
    local source = source
    local down = downs[source]
    local player = Ems.getPlayer(source)
    if not down or not player or down.stage ~= 'dead' then return end

    -- Their game did not answer the first time: ascend-base refuses only while it is still trying.
    if down.respawn and down.respawn.bed then Ems.Beds.leave(source) end

    local coords = Ems.getCoords(source)
    local hospital = Ems.Hospitals.getForRespawn(coords)
    local bed = hospital and Ems.Beds.getFree(player, hospital)
    local desk = hospital and GetPoints(hospital, 'checkin')[1]
    local point = bed or desk

    if bed then Ems.Beds.take(source, bed) end

    down.respawn = { hospital = hospital, bed = bed }
    Ascend.Functions.RevivePlayer(source, point and Ems.Hospitals.toPlace(point) or Ascend.ZexM.NearestPlace(coords))
end, { debit = 1 })

AddEventHandler('Ascend:Server:OnPlayerRevived', function(source)
    local down = downs[source]
    local respawn = down and down.respawn

    downs[source] = nil
    Ems.Injuries.clearWeapons(source)
    TriggerClientEvent('hospital:client:Revived', source)

    if not respawn then return end

    payRespawn(source)

    if respawn.bed then return Ems.Beds.lay(source, respawn.bed, true) end

    Ems.healFully(source)
end)

-- Leaving ------------------------------------------------------------------------------------------

AddEventHandler('playerDropped', function()
    downs[source], kills[source] = nil, nil
end)

AddEventHandler('Ascend:Server:OnPlayerUnload', function(source)
    downs[source] = nil
end)

---ascend-base makes a player who left while they were down come back at the hospital. It is not free.
AddEventHandler('Ascend:Server:PlayerLoaded', function(player)
    local source = player.PlayerData.source
    local metadata = player.PlayerData.metadata
    if not Config.LeaveWhileDown or not metadata.isdead and not metadata.inlaststand then return end

    -- The inventory loads after the character.
    SetTimeout(10000, function()
        local current = Ems.getPlayer(source)
        if not current or current.PlayerData.citizenid ~= player.PlayerData.citizenid then return end

        -- ascend-base was restarted, and they never left the ground.
        if exports['ascend-base']:IsPlayerDead(source) then return end

        Ems.bill(current)
    end)
end)
