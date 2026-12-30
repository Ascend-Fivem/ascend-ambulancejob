-- The hospitals in the world of this player: the icon on the map, and what can be done at each point.
local Hospitals = {}
Ems.Hospitals = Hospitals

local MARKER_COLOR = { 220, 20, 60, 130 }
local MARKER_SIZE = 3.0
local LOCKER = 'ems_locker'
local CABINET = 'ems_cabinet'

---@type Hospital[]
local hospitals = {}
local blips, markers, zones = {}, {}, {}

function Hospitals.getAll()
    return hospitals
end

---@param coords vector3
---@param kinds? string | string[]
---@param maxDistance? number
function Hospitals.findNearest(coords, kinds, maxDistance)
    return FindNearestPoint(hospitals, coords, kinds, maxDistance)
end

-- What can be done ---------------------------------------------------------------------------------

local function checkIn()
    if Ems.isDown or lib.progressActive() then return end

    -- With enough doctors, it only calls one: no papers to fill in.
    if not Ems.hasEnoughDoctors() and not Ems.progress(Lang:t('progress.checking_in'), 2000) then return end

    Ems.showResult(lib.callback.await('ascend-ambulancejob:checkIn', false))
end

local function lieDown()
    Ems.showResult(lib.callback.await('ascend-ambulancejob:lieDown', false))
end

local function toggleDuty()
    TriggerServerEvent('Ascend:ToggleDuty')
end

---@param kind 'main' | 'roof'
local function useElevator(kind)
    return function() TriggerServerEvent('hospital:server:UseElevator', kind) end
end

---@return boolean
local function isOnFoot()
    return not cache.vehicle and not Ems.isDown and not Ems.inBed
end

---@return boolean
local function isMedicOnFoot()
    return Ems.isMedic() and isOnFoot()
end

---@type table<string, { radius: number, distance: number, groups?: string, hasMarker?: boolean, canInteract: function, onSelect: function }>
local KINDS = {
    checkin = { radius = 1.5, distance = 3.0, canInteract = isOnFoot, onSelect = checkIn },
    bed = { radius = 1.2, distance = 2.5, canInteract = isOnFoot, onSelect = lieDown },
    jailbed = { radius = 1.2, distance = 2.5, canInteract = isOnFoot, onSelect = lieDown },
    duty = { radius = 1.0, distance = 2.5, groups = 'ambulance', canInteract = isOnFoot, onSelect = toggleDuty },
    main = { radius = 1.5, distance = 3.0, groups = 'ambulance', canInteract = isMedicOnFoot, onSelect = useElevator('main') },
    roof = { radius = 1.5, distance = 3.0, groups = 'ambulance', canInteract = isMedicOnFoot, onSelect = useElevator('roof') },
    stash = {
        radius = 1.0,
        distance = 2.5,
        groups = 'ambulance',
        canInteract = isMedicOnFoot,
        onSelect = function() exports.ox_inventory:openInventory('stash', LOCKER) end
    },
    cabinet = {
        radius = 1.0,
        distance = 2.5,
        groups = 'ambulance',
        canInteract = isMedicOnFoot,
        onSelect = function() exports.ox_inventory:openInventory('shop', { type = CABINET }) end
    },
    vehicle = {
        radius = 2.0,
        distance = 5.0,
        groups = 'ambulance',
        hasMarker = true,
        canInteract = isMedicOnFoot,
        onSelect = function() Ems.Vehicles.openGarage() end
    },
    helicopter = {
        radius = 2.0,
        distance = 5.0,
        groups = 'ambulance',
        hasMarker = true,
        canInteract = isMedicOnFoot,
        onSelect = function() Ems.Vehicles.takeHelicopter() end
    }
}

-- In the world -------------------------------------------------------------------------------------

---@param hospital Hospital
local function addBlip(hospital)
    local _, points = next(hospital.points)
    local point = GetPoints(hospital, 'checkin')[1] or points and points[1]
    if not point then return end

    local blip = BlipAddForCoords('blip_style_center', point.x, point.y, point.z)

    SetBlipSprite(blip, 'blip_status_health')
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(hospital.label)
    EndTextCommandSetBlipName(blip)

    blips[#blips + 1] = blip
end

---@param kind string
---@param icon string
---@param point HospitalPoint
local function addPoint(kind, icon, point)
    local what = KINDS[kind]

    if what.hasMarker then
        markers[#markers + 1] = ZexM.CreateMarker({
            type = 25,
            pos = vec3(point.x, point.y, point.z - 0.95),
            size = vec3(MARKER_SIZE, MARKER_SIZE, MARKER_SIZE),
            color = MARKER_COLOR,
            distance = 30.0
        })
    end

    zones[#zones + 1] = exports.ox_target:addSphereZone({
        coords = ToCoords(point),
        radius = what.radius,
        options = {
            {
                name = 'ascend-ambulancejob:' .. kind,
                icon = 'fas fa-' .. icon,
                label = Lang:t('target.' .. kind),
                groups = what.groups,
                distance = what.distance,
                canInteract = what.canInteract,
                onSelect = what.onSelect
            }
        }
    })
end

local function clear()
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
    for _, marker in ipairs(markers) do ZexM.DeleteMarker(marker) end
    for _, zone in ipairs(zones) do exports.ox_target:removeZone(zone) end

    blips, markers, zones = {}, {}, {}
end

---@param list Hospital[]
local function setHospitals(list)
    clear()
    hospitals = list

    for _, hospital in ipairs(hospitals) do
        addBlip(hospital)

        for _, pointType in ipairs(PointTypes) do
            for _, point in ipairs(GetPoints(hospital, pointType.id)) do
                addPoint(pointType.id, pointType.icon, point)
            end
        end
    end
end

RegisterNetEvent('hospital:client:SetHospitals', setHospitals)

CreateThread(function()
    local list, doctors = lib.callback.await('ascend-ambulancejob:getHospitals', false)

    TriggerEvent('hospital:client:SetDoctorCount', doctors or 0)
    setHospitals(list or {})
end)
