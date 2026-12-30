-- Where the hospitals are. /hospital writes them in data/hospitals.json.
local FILE = 'data/hospitals.json'
local LOCKER = 'ems_locker'
local CABINET = 'ems_cabinet'
local MAX_LABEL = 40

---@type Hospital[]
local hospitals = json.decode(LoadResourceFile(cache.resource, FILE) or '[]') or {}

local Hospitals = {}
Ems.Hospitals = Hospitals

---@param coords vector3
---@param kinds? string | string[]
---@param maxDistance? number
function Hospitals.findNearest(coords, kinds, maxDistance)
    return FindNearestPoint(hospitals, coords, kinds, maxDistance)
end

---The hospital where a player gets up.
---@param coords vector3 where they are
---@return Hospital?
function Hospitals.getForRespawn(coords)
    if not Config.RespawnAtNearestHospital then return hospitals[1] end

    local nearest = Hospitals.findNearest(coords)

    return nearest and nearest.hospital
end

---@param point HospitalPoint
---@return { x: number, y: number, z: number, h: number, w: number }
function Hospitals.toPlace(point)
    return { x = point.x, y = point.y, z = point.z, h = point.w, w = point.w }
end

-- The other resources ------------------------------------------------------------------------------

---ox_inventory lets the doctors open their locker close to these points only.
local function registerLockers()
    local coords = {}

    for _, hospital in ipairs(hospitals) do
        for _, point in ipairs(GetPoints(hospital, 'stash')) do
            coords[#coords + 1] = ToCoords(point)
        end
    end

    if not coords[1] then return end

    exports.ox_inventory:RegisterStash(LOCKER, Lang:t('text.pstash'), Config.LockerSlots, Config.LockerWeight, true, { ambulance = 0 }, coords)
end

local function registerCabinet()
    exports.ox_inventory:RegisterShop(CABINET, {
        name = Lang:t('point.cabinet'),
        inventory = Config.Cabinet,
        groups = { ambulance = 0 }
    })
end

---A player who left while they were down comes back at a hospital.
local function setRespawnPlaces()
    local places = {}

    for _, hospital in ipairs(hospitals) do
        local desk = GetPoints(hospital, 'checkin')[1]
        if desk then places[#places + 1] = Hospitals.toPlace(desk) end
    end

    exports['ascend-base']:SetRespawnPlaces(places)
end

AddEventHandler('onResourceStart', function(resource)
    if resource ~= 'ox_inventory' then return end

    registerLockers()
    registerCabinet()
end)

registerLockers()
registerCabinet()
setRespawnPlaces()

-- The players --------------------------------------------------------------------------------------

lib.callback.register('ascend-ambulancejob:getHospitals', function()
    return hospitals, #Ems.getDoctors()
end)

---The elevator: the server allows the move, or it would look like a cheat.
RegisterNetEvent('hospital:server:UseElevator', function(kind)
    local source = source
    if kind ~= 'main' and kind ~= 'roof' or not Ems.getMedicJob(source) then return end

    local from = Hospitals.findNearest(Ems.getCoords(source), kind, 5.0)
    if not from then return Ems.notify(source, Lang:t('error.too_far'), 'error') end

    local exits = GetPoints(from.hospital, kind == 'main' and 'roof' or 'main')
    local exit = exits[from.slot] or exits[1]
    if not exit then return Ems.notify(source, Lang:t('error.failed'), 'error') end

    Ascend.ZexM.AllowTeleport(source, Hospitals.toPlace(exit))
    TriggerClientEvent('hospital:client:Teleport', source, exit)
end, { debit = 2 })

-- /hospital ----------------------------------------------------------------------------------------

local function save()
    if not SaveResourceFile(cache.resource, FILE, json.encode(hospitals, { indent = true }), -1) then
        lib.print.error(('%s could not be written: this change is lost at the next start'):format(FILE))
    end

    registerLockers()
    setRespawnPlaces()
    TriggerClientEvent('hospital:client:SetHospitals', -1, hospitals)
end

---@param source number
---@param point any
---@return HospitalPoint? point nil if it is not where the admin is
local function toPoint(source, point)
    if type(point) ~= 'table' then return end

    local x, y, z, w = tonumber(point.x), tonumber(point.y), tonumber(point.z), tonumber(point.w)
    if not (x and y and z and w) or #(Ems.getCoords(source) - vec3(x, y, z)) > 15.0 then return end

    return { x = x, y = y, z = z, w = w }
end

---@param kind any
---@return boolean
local function isPointKind(kind)
    for _, pointType in ipairs(PointTypes) do
        if pointType.id == kind then return true end
    end

    return false
end

---@type table<string, fun(source: number, data: table): boolean, string>
local setup = {}

function setup.create(source, data)
    local label = type(data.label) == 'string' and data.label:gsub('[%%<>]', ''):sub(1, MAX_LABEL) or ''
    local point = toPoint(source, data.point)
    if label:match('^%s*$') or not point then return false, Lang:t('error.failed') end

    hospitals[#hospitals + 1] = { label = label, points = { checkin = { point } } }

    return true, Lang:t('success.hospital_added', { hospital = label })
end

function setup.addPoint(source, data)
    local hospital = hospitals[tonumber(data.hospital)]
    local point = toPoint(source, data.point)
    if not hospital or not point or not isPointKind(data.kind) then return false, Lang:t('error.failed') end

    local points = hospital.points[data.kind] or {}
    hospital.points[data.kind] = points
    points[#points + 1] = point

    return true, Lang:t('success.point_added', { hospital = hospital.label, point = Lang:t('point.' .. data.kind) })
end

function setup.removePoint(source)
    local nearest = Hospitals.findNearest(Ems.getCoords(source), nil, 10.0)
    if not nearest then return false, Lang:t('error.too_far') end

    table.remove(nearest.hospital.points[nearest.kind], nearest.slot)

    return true, Lang:t('success.point_removed', { hospital = nearest.hospital.label, point = Lang:t('point.' .. nearest.kind) })
end

function setup.remove(_, data)
    local hospital = table.remove(hospitals, tonumber(data.hospital) or #hospitals + 1)
    if not hospital then return false, Lang:t('error.failed') end

    return true, Lang:t('success.hospital_removed', { hospital = hospital.label })
end

---@param action string
---@param data? table
lib.callback.register('ascend-ambulancejob:setup', function(source, action, data)
    if not Ascend.Commands.IsAllowed(source, 'hospital') then return false, Lang:t('error.failed') end

    local change = type(action) == 'string' and setup[action]
    if not change then return false, Lang:t('error.failed') end

    local isDone, text = change(source, type(data) == 'table' and data or {})
    if isDone then save() end

    return isDone, text
end)
