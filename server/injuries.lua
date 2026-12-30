-- The injuries of the players, as their game tells them: only to show them to the doctors.
local Injuries = {}
Ems.Injuries = Injuries

---@type table<number, { limbs: table<string, number>, isBleeding: number }?>
local states = {}

---@type table<number, table<string, true>?> the weapons that hit them, seen by the server
local weapons = {}

---@param value any
---@param max number
---@return number
local function toLevel(value, max)
    return math.floor(math.min(math.max(tonumber(value) or 0, 0), max))
end

RegisterNetEvent('hospital:server:SyncInjuries', function(data)
    if type(data) ~= 'table' or type(data.limbs) ~= 'table' then return end

    local limbs = {}

    for part in pairs(Config.BodyParts) do
        local severity = toLevel(data.limbs[part], #Config.WoundStates)
        if severity > 0 then limbs[part] = severity end
    end

    states[source] = { limbs = limbs, isBleeding = toLevel(data.isBleeding, #Config.BleedingStates) }
end, { debit = 10 })

RegisterNetEvent('hospital:server:SetArmor', function(amount)
    local player = Ems.getPlayer(source)
    if player then player.Functions.SetMetaData('armor', toLevel(amount, 100)) end
end, { debit = 2 })

---@param source number
function Injuries.clearWeapons(source)
    weapons[source] = nil
end

AddEventHandler('playerDropped', function()
    states[source], weapons[source] = nil, nil
end)

-- Bullets ------------------------------------------------------------------------------------------

---@param name string? such as weapon_pistol
---@return string
function Injuries.getWeaponLabel(name)
    if not name or name == '' then return Lang:t('info.wep_unknown') end

    local weapon = Ascend.Shared.Weapons[joaat(name)]

    return weapon and weapon.label or (name:gsub('^weapon_', ''):gsub('_', ' '))
end

---ZexM knows the bullets only. The game of the player adds the injury when it sees the health go down.
AddEventHandler('sixm:playerShot', function(victim, _, hit)
    victim = tonumber(victim)
    if WasEventCanceled() or not victim or type(hit) ~= 'table' then return end

    local name = tostring(hit.weaponName or ''):lower()

    if name ~= '' then
        weapons[victim] = weapons[victim] or {}
        weapons[victim][name] = true
    end

    TriggerClientEvent('hospital:client:Shot', victim, hit.part, name)
end)

-- For the doctors ----------------------------------------------------------------------------------

---@param source number
---@param target any
---@return table? status
local function getStatus(source, target)
    target = tonumber(target)
    if not target or not Ems.getPlayer(target) then return end
    if not Ems.getMedicJob(source) or not Ems.isNear(source, target, 6.0) then return end

    local state = states[target] or { limbs = {}, isBleeding = 0 }
    local labels = {}

    for name in pairs(weapons[target] or {}) do
        labels[#labels + 1] = Injuries.getWeaponLabel(name)
    end

    return { limbs = state.limbs, isBleeding = state.isBleeding, weapons = labels }
end

lib.callback.register('ascend-ambulancejob:getStatus', getStatus)

Ascend.Functions.CreateCallback('hospital:GetPlayerBleeding', function(source, cb)
    cb(states[source] and states[source].isBleeding or 0)
end)
