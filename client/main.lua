Ascend = exports['ascend-base']:GetCoreObject({ 'Functions', 'Shared', 'ZexM' })

-- What the files of the game share.
Ems = {
    isDown = false,
    inBed = false,
}

local JOB = 'ambulance'
local job
local doctorCount = 0

---@param text string
---@param kind? 'success' | 'error' | 'primary'
function Ems.notify(text, kind)
    Ascend.Functions.Notify(text, kind)
end

---Shows the answer of the server.
---@param isDone boolean?
---@param text? string
function Ems.showResult(isDone, text)
    if isDone and not text then return end

    Ems.notify(text or Lang:t('error.failed'), isDone and 'success' or 'error')
end

-- The job ------------------------------------------------------------------------------------------

local function readJob()
    local playerData = exports['ascend-base']:GetPlayerData()

    job = playerData and playerData.job
end

readJob()

RegisterNetEvent('Ascend:Client:OnPlayerLoaded', readJob)
RegisterNetEvent('Ascend:Client:OnJobUpdate', readJob)
RegisterNetEvent('Ascend:Client:SetDuty', function(isOnDuty)
    if job then job.onduty = isOnDuty end
end)

---@return boolean
function Ems.isMedic()
    return job ~= nil and job.name == JOB and job.onduty == true
end

---@return number
function Ems.getGrade()
    return job and job.grade and job.grade.level or 0
end

-- Doctors on duty ------------------------------------------------------------------------------------

RegisterNetEvent('hospital:client:SetDoctorCount', function(count)
    doctorCount = count
end)

---@return boolean
function Ems.hasEnoughDoctors()
    return doctorCount >= Config.MinimalDoctors
end

-- Gestures -----------------------------------------------------------------------------------------

---@param label string
---@param duration number
---@param anim? table a gesture for ox_lib
---@param canMove? boolean
---@return boolean isDone
function Ems.progress(label, duration, anim, canMove)
    -- ox_lib stops with an error on a gesture this game doesn't have.
    if anim and anim.dict and not DoesAnimDictExist(anim.dict) then anim = nil end

    return lib.progressCircle({
        label = label,
        duration = duration,
        position = 'bottom',
        canCancel = true,
        anim = anim,
        disable = { combat = true, move = not canMove, car = not canMove }
    }) == true
end

-- Moving -------------------------------------------------------------------------------------------

---@param point HospitalPoint
RegisterNetEvent('hospital:client:Teleport', function(point)
    DoScreenFadeOut(500)
    Wait(600)
    Ascend.ZexM.Teleport(point.x, point.y, point.z, point.w)
    Wait(200)
    DoScreenFadeIn(500)
end)

-- Calls to the doctors -------------------------------------------------------------------------------

---@param coords vector3
---@param text string
RegisterNetEvent('hospital:client:ambulanceAlert', function(coords, text)
    local distance = math.floor(#(GetEntityCoords(cache.ped) - vec3(coords.x, coords.y, coords.z)))
    local blip = BlipAddForCoords('blip_style_center', coords.x, coords.y, coords.z)

    Ems.notify(Lang:t('info.call_distance', { text = text:gsub('%%', ''), distance = distance }), 'error')

    SetBlipSprite(blip, 'blip_mission_ambulance')
    SetBlipColour(blip, 1)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Lang:t('info.ems_call'))
    EndTextCommandSetBlipName(blip)

    SetTimeout(Config.CallBlipTime * 1000, function() RemoveBlip(blip) end)
end)
