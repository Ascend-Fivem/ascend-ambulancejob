-- The ambulances and the helicopter.
local Vehicles = {}
Ems.Vehicles = Vehicles

local MENU = 'ascend-ambulancejob:vehicles'
local STORE_DISTANCE = 12.0 -- metres

---@param kind 'vehicle' | 'helicopter'
---@param model? string
local function take(kind, model)
    Ems.showResult(lib.callback.await('ascend-ambulancejob:takeVehicle', false, kind, model))
end

---@return { model: string, label: string }[]
local function getAuthorized()
    local grade = Ems.getGrade()
    local vehicles = {}

    for lowestGrade, models in pairs(Config.AuthorizedVehicles) do
        for model, label in pairs(grade >= lowestGrade and models or {}) do
            vehicles[#vehicles + 1] = { model = model, label = label }
        end
    end

    table.sort(vehicles, function(a, b) return a.label < b.label end)

    return vehicles
end

function Vehicles.openGarage()
    local options = {}

    for i, vehicle in ipairs(getAuthorized()) do
        options[i] = {
            title = vehicle.label,
            icon = 'truck-medical',
            onSelect = function() take('vehicle', vehicle.model) end
        }
    end

    lib.registerContext({ id = MENU, title = Lang:t('menu.amb_vehicles'), options = options })
    lib.showContext(MENU)
end

function Vehicles.takeHelicopter()
    take('helicopter')
end

---A vehicle that has just come out isn't always ready: it is asked again.
RegisterNetEvent('hospital:client:SetPlate', function(netId, plate)
    for _ = 1, 10 do
        local vehicle = ZexM.GetVehicleFromNetworkId(netId)
        if vehicle and vehicle ~= 0 and ZexM.SetVehiclePlateText(vehicle, plate) then return end

        Wait(500)
    end
end)

-- Putting it away ----------------------------------------------------------------------------------

---@param vehicle number
---@return boolean
local function canStore(vehicle)
    return Ems.isMedic() and Ems.Hospitals.findNearest(GetEntityCoords(vehicle), { 'vehicle', 'helicopter' }, STORE_DISTANCE) ~= nil
end

---@param vehicle number
local function store(vehicle)
    local netId = ZexM.GetVehicleNetworkId(vehicle)

    if cache.vehicle == vehicle then
        TaskLeaveVehicle(cache.ped, vehicle, 0)

        local stop = GetGameTimer() + 6000
        while cache.vehicle and GetGameTimer() < stop do Wait(100) end

        -- The server hears of it a moment later.
        Wait(500)
    end

    Ems.showResult(lib.callback.await('ascend-ambulancejob:storeVehicle', false, netId))
end

exports.ox_target:addGlobalVehicle({
    name = 'ascend-ambulancejob:store',
    icon = 'fas fa-square-parking',
    label = Lang:t('target.store'),
    distance = 3,
    canInteract = function(vehicle) return not cache.vehicle and canStore(vehicle) end,
    onSelect = function(data) store(data.entity) end
})

-- At the wheel, whatever the player aims at.
exports.ox_target:addGlobalOption({
    name = 'ascend-ambulancejob:storeOwn',
    icon = 'fas fa-square-parking',
    label = Lang:t('target.store'),
    canInteract = function() return cache.vehicle and cache.seat == -1 and canStore(cache.vehicle) end,
    onSelect = function()
        if cache.vehicle then store(cache.vehicle) end
    end
})
