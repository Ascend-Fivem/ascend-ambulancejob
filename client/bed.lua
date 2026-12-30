-- Lying in a bed of a hospital.
local Bed = {}
Ems.Bed = Bed

local LEAVE_KEY = 38 -- E
local camera

local function showCamera(point)
    if not Config.BedCamera then return end

    -- From the foot of the bed.
    local heading = math.rad(point.w)
    local x, y = point.x - math.sin(heading) * 1.8, point.y + math.cos(heading) * 1.8

    camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(camera, x, y, point.z + 1.2)
    PointCamAtCoord(camera, point.x, point.y, point.z - 0.2)
    SetCamActive(camera, true)
    RenderScriptCams(true, false, 0, true, true)
end

local function hideCamera()
    if not camera then return end

    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(camera, false)
    camera = nil
end

---Out of the bed, whatever the reason.
function Bed.release()
    if not Ems.inBed then return end

    Ems.inBed = false
    exports['ascend-base']:HideText()
    FreezeEntityPosition(cache.ped, false)
    ClearPedTasks(cache.ped)
    hideCamera()
end

---ascend-base lets a player go a few seconds after a respawn: it is done again and again.
local function keepInPlace()
    while Ems.inBed do
        FreezeEntityPosition(cache.ped, true)
        Wait(250)
    end
end

local function waitForKey()
    exports['ascend-base']:DrawText(Lang:t('text.bed_out'), 'left')

    while Ems.inBed do
        if not IsNuiFocused() and IsControlJustPressed(0, LEAVE_KEY) then
            Bed.release()
            TriggerServerEvent('hospital:server:LeaveBed')
        end

        Wait(0)
    end
end

---@param point HospitalPoint
---@param seconds number before they can get out
RegisterNetEvent('hospital:client:SendToBed', function(point, seconds)
    Bed.release()
    Ems.inBed = true

    DoScreenFadeOut(500)
    Wait(600)
    Ascend.ZexM.Teleport(point.x, point.y, point.z, point.w)
    Wait(300)

    -- They went down again in the meantime.
    if Ems.inBed then
        CreateThread(keepInPlace)
        TaskStartScenarioInPlace(cache.ped, Config.BedScenario, 0, true)
        showCamera(point)
    end

    DoScreenFadeIn(1000)

    local stop = GetGameTimer() + seconds * 1000

    while Ems.inBed and GetGameTimer() < stop do Wait(100) end

    if Ems.inBed then waitForKey() end
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= cache.resource or not Ems.inBed then return end

    Bed.release()
    DoScreenFadeIn(0)
end)
