-- /hospital: an admin places the hospitals and their points, where they stand.
local MENU = 'ascend-ambulancejob:setup'
local POINTS_MENU = 'ascend-ambulancejob:points'

---Where the admin stands. In a vehicle: where it is parked, one metre above the ground as for a player.
---@return HospitalPoint
local function getPoint()
    local entity = cache.vehicle or cache.ped
    local coords = GetEntityCoords(entity)
    local z = coords.z

    if cache.vehicle then
        local hasGround, ground = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z + 1.0, false)
        if hasGround then z = ground + 1.0 end
    end

    return { x = coords.x, y = coords.y, z = z, w = GetEntityHeading(entity) }
end

---@param action string
---@param data? table
local function change(action, data)
    Ems.showResult(lib.callback.await('ascend-ambulancejob:setup', false, action, data))
end

local function create()
    local answers = lib.inputDialog(Lang:t('setup.create'), {
        { type = 'input', label = Lang:t('setup.name'), required = true, max = 40 }
    })

    if answers and answers[1] then change('create', { label = answers[1], point = getPoint() }) end
end

---@param nearest table
local function openPoints(nearest)
    local options = {}

    for i, pointType in ipairs(PointTypes) do
        options[i] = {
            title = Lang:t('point.' .. pointType.id),
            description = Lang:t('setup.count', { count = #GetPoints(nearest.hospital, pointType.id) }),
            icon = pointType.icon,
            onSelect = function()
                change('addPoint', { hospital = nearest.index, kind = pointType.id, point = getPoint() })
            end
        }
    end

    lib.registerContext({ id = POINTS_MENU, title = nearest.hospital.label, menu = MENU, options = options })
    lib.showContext(POINTS_MENU)
end

---@param nearest table
local function remove(nearest)
    local choice = lib.alertDialog({
        header = Lang:t('setup.remove'),
        content = Lang:t('setup.remove_text', { hospital = nearest.hospital.label }),
        centered = true,
        cancel = true
    })

    if choice == 'confirm' then change('remove', { hospital = nearest.index }) end
end

RegisterNetEvent('hospital:client:OpenSetup', function()
    local nearest = Ems.Hospitals.findNearest(GetEntityCoords(cache.ped))
    local options = {}

    if nearest then
        local distance = math.floor(nearest.distance)

        options[1] = {
            title = Lang:t('setup.nearest', { hospital = nearest.hospital.label, distance = distance }),
            description = Lang:t('setup.add_info'),
            icon = 'location-dot',
            arrow = true,
            onSelect = function() openPoints(nearest) end
        }

        options[2] = {
            title = Lang:t('setup.remove_point'),
            description = Lang:t('setup.remove_point_info', { point = Lang:t('point.' .. nearest.kind), distance = distance }),
            icon = 'eraser',
            disabled = nearest.distance > 10.0,
            onSelect = function() change('removePoint') end
        }

        options[3] = {
            title = Lang:t('setup.remove'),
            description = nearest.hospital.label,
            icon = 'trash',
            onSelect = function() remove(nearest) end
        }
    end

    options[#options + 1] = {
        title = Lang:t('setup.create'),
        description = Lang:t('setup.create_info'),
        icon = 'square-plus',
        onSelect = create
    }

    lib.registerContext({ id = MENU, title = Lang:t('setup.title'), options = options })
    lib.showContext(MENU)
end)
