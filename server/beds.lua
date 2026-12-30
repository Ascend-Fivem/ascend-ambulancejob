-- Checking in, and the beds of the hospitals.
local Beds = {}
Ems.Beds = Beds

---@type table<HospitalPoint, number?> who lies in it
local occupied = {}

---@type table<number, HospitalPoint?>
local bedOf = {}

---@type table<number, number?> when they were put in it
local takenAt = {}

---@param source number
function Beds.leave(source)
    local bed = bedOf[source]
    if not bed then return end

    bedOf[source], takenAt[source] = nil, nil
    occupied[bed] = nil
end

---@param source number
---@param bed HospitalPoint
function Beds.take(source, bed)
    Beds.leave(source)
    bedOf[source], takenAt[source] = bed, GetGameTimer()
    occupied[bed] = source
end

---@param player table
---@param hospital Hospital
---@return HospitalPoint? bed nil if none is free
---@return boolean hasBeds
function Beds.getFree(player, hospital)
    local isPrisoner = (tonumber(player.PlayerData.metadata.injail) or 0) > 0
    local beds = isPrisoner and GetPoints(hospital, 'jailbed') or {}

    if not beds[1] then beds = GetPoints(hospital, 'bed') end

    for _, bed in ipairs(beds) do
        if not occupied[bed] then return bed, true end
    end

    return nil, beds[1] ~= nil
end

---Puts a player in a bed. With heal, they are healed after Config.AIHealTimer.
---@param source number
---@param bed HospitalPoint
---@param heal boolean
function Beds.lay(source, bed, heal)
    Beds.take(source, bed)
    Ascend.ZexM.AllowTeleport(source, Ems.Hospitals.toPlace(bed))
    TriggerClientEvent('hospital:client:SendToBed', source, bed, heal and Config.AIHealTimer or 0)

    if not heal then return end

    SetTimeout(Config.AIHealTimer * 1000, function()
        if bedOf[source] == bed then Ems.healFully(source) end
    end)
end

RegisterNetEvent('hospital:server:LeaveBed', function()
    Beds.leave(source)
end, { debit = 2 })

AddEventHandler('playerDropped', function()
    Beds.leave(source)
end)

-- A bed can be free again without a word from their game: the player died in it, or was teleported away.
CreateThread(function()
    while true do
        Wait(5000)

        for source, bed in pairs(bedOf) do
            -- They need a moment to get there.
            local hasArrived = GetGameTimer() - takenAt[source] > 20000 and not Ems.Dead.isRespawning(source)
            local isGone = not Ems.getPlayer(source) or #(Ems.getCoords(source) - ToCoords(bed)) > 10.0

            if hasArrived and isGone then Beds.leave(source) end
        end
    end
end)

-- Lying down ---------------------------------------------------------------------------------------

lib.callback.register('ascend-ambulancejob:lieDown', function(source)
    if Ems.Dead.isDown(source) then return false, Lang:t('error.impossible') end

    local nearest = Ems.Hospitals.findNearest(Ems.getCoords(source), { 'bed', 'jailbed' }, 5.0)
    if not nearest then return false, Lang:t('error.too_far') end
    if occupied[nearest.point] then return false, Lang:t('error.beds_taken') end

    Beds.lay(source, nearest.point, false)

    return true
end)

-- Checking in --------------------------------------------------------------------------------------

local lastCall = -math.huge

---@param source number
---@param hospital Hospital
---@return boolean
---@return string text
local function callDoctors(source, hospital)
    if GetGameTimer() - lastCall < Config.DocCooldown * 60000 then return false, Lang:t('error.doctor_called') end

    lastCall = GetGameTimer()
    Ems.alertDoctors(Ems.getCoords(source), Lang:t('info.dr_needed', { hospital = hospital.label }))

    return true, Lang:t('success.doctor_called')
end

---@type table<number, true?> being healed at a hospital without beds
local waiting = {}

---@param source number
---@param coords vector3
local function healAtDesk(source, coords)
    waiting[source] = true

    SetTimeout(Config.AIHealTimer * 1000, function()
        waiting[source] = nil
        if not Ems.getPlayer(source) or Ems.Dead.isDown(source) then return end
        if #(Ems.getCoords(source) - coords) > 10.0 then return Ems.notify(source, Lang:t('error.too_far'), 'error') end

        Ems.healFully(source)
    end)
end

lib.callback.register('ascend-ambulancejob:checkIn', function(source)
    local player = Ems.getPlayer(source)
    if not player or Ems.Dead.isDown(source) then return false, Lang:t('error.impossible') end
    if bedOf[source] or waiting[source] then return false, Lang:t('error.busy') end

    local desk = Ems.Hospitals.findNearest(Ems.getCoords(source), 'checkin', 5.0)
    if not desk then return false, Lang:t('error.too_far') end
    if #Ems.getDoctors() >= Config.MinimalDoctors then return callDoctors(source, desk.hospital) end

    local bed, hasBeds = Beds.getFree(player, desk.hospital)
    if hasBeds and not bed then return false, Lang:t('error.beds_taken') end

    Ems.bill(player)

    if bed then
        Beds.lay(source, bed, true)
    else
        healAtDesk(source, Ems.getCoords(source))
    end

    return true, Lang:t('success.being_helped')
end)
