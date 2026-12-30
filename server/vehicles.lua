-- The ambulances and the helicopter of the doctors on duty.
local TAKE_DISTANCE = 15.0 -- metres, from the player to the point
local SPOT_WIDTH = 4.0 -- metres: a vehicle closer than this is in the way

---@type table<number, true?> the network ids of the vehicles made here
local jobVehicles = {}

---@param vehicle table
local function getVehicleCoords(vehicle)
    return vec3(vehicle.x, vehicle.y, vehicle.z)
end

---@param grade number
---@param model any
---@return boolean
local function isAuthorized(grade, model)
    for lowestGrade, vehicles in pairs(Config.AuthorizedVehicles) do
        if grade >= lowestGrade and vehicles[model] then return true end
    end

    return false
end

---@param netId any what the game of the player answered
---@param known table<number, true> the vehicles that were already there
---@return boolean
local function isNewVehicle(netId, known)
    if math.type(netId) ~= 'integer' or known[netId] then return false end

    local stop = GetGameTimer() + 3000

    while not ZexM.GetNetworkVehicle(netId) do
        if GetGameTimer() > stop then return false end

        Wait(100)
    end

    return true
end

---@type table<number, true?>
local busy = {}

---@param source number
---@param kind 'vehicle' | 'helicopter'
---@param model string
---@return boolean
---@return string? problem
local function takeVehicle(source, kind, model)
    local nearest = Ems.Hospitals.findNearest(Ems.getCoords(source), kind, TAKE_DISTANCE)
    if not nearest then return false, 'error.too_far' end

    local known = {}

    for _, vehicle in ipairs(ZexM.GetNetworkVehicles()) do
        known[vehicle.id] = true
        if #(getVehicleCoords(vehicle) - ToCoords(nearest.point)) < SPOT_WIDTH then return false, 'error.no_free_spot' end
    end

    local netId = Ascend.Functions.SpawnVehicle(source, model, nearest.point, true)
    if not isNewVehicle(netId, known) then return false, 'error.failed' end

    jobVehicles[netId] = true

    local prefix = Lang:t(kind == 'helicopter' and 'info.heli_plate' or 'info.amb_plate')
    TriggerClientEvent('hospital:client:SetPlate', source, netId, prefix .. math.random(1000, 9999))

    return true
end

lib.callback.register('ascend-ambulancejob:takeVehicle', function(source, kind, model)
    local job = Ems.getMedicJob(source)
    if not job then return false, Lang:t('error.not_ems') end
    if busy[source] then return false, Lang:t('error.busy') end

    if kind == 'helicopter' then
        model = Config.Helicopter
    elseif kind ~= 'vehicle' or not isAuthorized(job.grade.level, model) then
        return false, Lang:t('error.impossible')
    end

    busy[source] = true
    local isDone, result, problem = pcall(takeVehicle, source, kind, model)
    busy[source] = nil

    if not isDone then
        lib.print.error(result)
        return false, Lang:t('error.failed')
    end

    return result, problem and Lang:t(problem)
end)

---With several players, ZexM has already brought a removed vehicle back once.
---@param netId number
---@return boolean isGone
local function removeVehicle(netId)
    for _ = 1, 3 do
        if not ZexM.GetNetworkVehicle(netId) then return true end

        ZexM.DeleteNetworkEntity(netId)
        Wait(500)
    end

    return not ZexM.GetNetworkVehicle(netId)
end

lib.callback.register('ascend-ambulancejob:storeVehicle', function(source, netId)
    if not Ems.getMedicJob(source) then return false, Lang:t('error.not_ems') end

    local vehicle = math.type(netId) == 'integer' and ZexM.GetNetworkVehicle(netId)
    if not vehicle or not jobVehicles[netId] then return false, Lang:t('error.not_ems_vehicle') end

    local coords = getVehicleCoords(vehicle)
    local nearest = Ems.Hospitals.findNearest(coords, { 'vehicle', 'helicopter' }, TAKE_DISTANCE)
    if not nearest or #(Ems.getCoords(source) - coords) > TAKE_DISTANCE then return false, Lang:t('error.too_far') end
    if next(ZexM.GetVehicleOccupants(netId)) then return false, Lang:t('error.vehicle_in_use') end
    if not removeVehicle(netId) then return false, Lang:t('error.failed') end

    jobVehicles[netId] = nil

    return true, Lang:t('success.vehicle_stored')
end)
