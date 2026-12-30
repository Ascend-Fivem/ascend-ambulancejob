Ascend = exports['ascend-base']:GetCoreObject({ 'Functions', 'Commands', 'Shared', 'ZexM' })

-- What the files of the server share.
Ems = {}

local JOB = 'ambulance'

-- Players ------------------------------------------------------------------------------------------

---@param source number 0 for the console of the server
---@param text string
---@param kind? 'success' | 'error' | 'primary'
function Ems.notify(source, text, kind)
    if source == 0 then return print(text) end

    Ascend.Functions.Notify(source, text, kind)
end

---@param source number
---@return table? player
function Ems.getPlayer(source)
    return Ascend.Functions.GetPlayer(source)
end

---@param source number
---@return vector3
function Ems.getCoords(source)
    return GetEntityCoords(GetPlayerPed(source))
end

---@param source number
---@param target number
---@param distance number
---@return boolean
function Ems.isNear(source, target, distance)
    return #(Ems.getCoords(source) - Ems.getCoords(target)) <= distance
end

---@param source number
---@return table? job nil if they are not a doctor on duty
function Ems.getMedicJob(source)
    local player = Ems.getPlayer(source)
    local job = player and player.PlayerData.job

    return job and job.name == JOB and job.onduty and job or nil
end

---@return number[] players
function Ems.getDoctors()
    return (Ascend.Functions.GetPlayersByJob(JOB, true))
end

-- The number of doctors ------------------------------------------------------------------------------

local function sendDoctorCount()
    TriggerClientEvent('hospital:client:SetDoctorCount', -1, #Ems.getDoctors())
end

AddEventHandler('Ascend:Server:SetDuty', sendDoctorCount)
AddEventHandler('Ascend:Server:OnJobUpdate', sendDoctorCount)

---One call for all the changes at the end of a login or of a departure.
local function sendDoctorCountLater()
    SetTimeout(1000, sendDoctorCount)
end

AddEventHandler('Ascend:Server:PlayerLoaded', sendDoctorCountLater)
AddEventHandler('Ascend:Server:OnPlayerUnload', sendDoctorCountLater)
AddEventHandler('playerDropped', sendDoctorCountLater)

exports('GetDoctorCount', function() return #Ems.getDoctors() end)

Ascend.Functions.CreateCallback('hospital:GetDoctors', function(_, cb)
    cb(#Ems.getDoctors())
end)

-- Calls to the doctors -------------------------------------------------------------------------------

---@param coords vector3
---@param text string
function Ems.alertDoctors(coords, text)
    for _, doctor in ipairs(Ems.getDoctors()) do
        TriggerClientEvent('hospital:client:ambulanceAlert', doctor, coords, text)
    end
end

-- For the HUD. ZexM writes a warning for each event no script declared, and there may be no HUD.
RegisterNetEvent('hud:server:RelieveStress')

-- Money --------------------------------------------------------------------------------------------

---@param player table
function Ems.bill(player)
    local cost = Config.BillCost
    if cost <= 0 or not player.Functions.RemoveMoney('bank', cost, 'hospital-bill') then return end

    if GetResourceState('ascend-banking') == 'started' then
        exports['ascend-banking']:AddMoney(JOB, cost, 'Player treatment')
    end

    Ems.notify(player.PlayerData.source, Lang:t('info.billed', { cost = cost }), 'error')
end

-- Hunger and thirst ----------------------------------------------------------------------------------

---@param source number
function Ems.feed(source)
    local player = Ems.getPlayer(source)
    if not player then return end

    player.Functions.SetMetaData('hunger', 100)
    player.Functions.SetMetaData('thirst', 100)
    TriggerClientEvent('hud:client:UpdateNeeds', source, 100, 100)
end

---Health, injuries, hunger and thirst.
---@param source number
function Ems.healFully(source)
    Ems.feed(source)
    TriggerClientEvent('hospital:client:HealInjuries', source, 'full', true)
end
