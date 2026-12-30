-- What a hospital is made of. An admin places them with /hospital.

---@class HospitalPoint
---@field x number
---@field y number
---@field z number
---@field w number the heading

---@class Hospital
---@field label string
---@field points table<string, HospitalPoint[]>

---@type { id: string, icon: string }[] in the order of the menu. The names are in locales, under point
PointTypes = {
    { id = 'checkin', icon = 'clipboard' },
    { id = 'bed', icon = 'bed' },
    { id = 'duty', icon = 'user-clock' },
    { id = 'stash', icon = 'box-archive' },
    { id = 'cabinet', icon = 'briefcase-medical' },
    { id = 'vehicle', icon = 'truck-medical' },
    { id = 'helicopter', icon = 'helicopter' },
    { id = 'main', icon = 'arrow-up' },
    { id = 'roof', icon = 'arrow-down' },
    { id = 'jailbed', icon = 'bed' }
}

---@param hospital Hospital
---@param kind string
---@return HospitalPoint[]
function GetPoints(hospital, kind)
    return hospital.points[kind] or {}
end

---@param point HospitalPoint
---@return vector3
function ToCoords(point)
    return vec3(point.x, point.y, point.z)
end

---@param hospitals Hospital[]
---@param coords vector3
---@param kinds? string | string[] nil: every kind
---@param maxDistance? number
---@return { hospital: Hospital, index: number, kind: string, slot: number, point: HospitalPoint, distance: number }?
function FindNearestPoint(hospitals, coords, kinds, maxDistance)
    if type(kinds) == 'string' then kinds = { kinds } end

    local nearest
    local allowed = kinds and {}

    for _, kind in ipairs(kinds or {}) do
        allowed[kind] = true
    end

    for index, hospital in ipairs(hospitals) do
        for kind, points in pairs(hospital.points) do
            for slot, point in ipairs((not allowed or allowed[kind]) and points or {}) do
                local distance = #(coords - ToCoords(point))

                if distance <= (nearest and nearest.distance or maxDistance or math.huge) then
                    nearest = {
                        hospital = hospital,
                        index = index,
                        kind = kind,
                        slot = slot,
                        point = point,
                        distance = distance
                    }
                end
            end
        end
    end

    return nearest
end
