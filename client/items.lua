-- What the medical items do. The server uses them up: see server/care.lua.
local PILLS = { dict = 'ambient@iteminteraction@take@pills@male@quick@rifle', clip = '0xB7637A45', flag = 48 }

---@param item string
---@param label string
---@return boolean isUsed
local function useUp(item, label)
    if Ems.isDown or lib.progressActive() or not Ems.progress(label, 3000, PILLS, true) then return false end

    return lib.callback.await('ascend-ambulancejob:useUp', false, item) == true
end

RegisterNetEvent('hospital:client:UseIfaks', function()
    if not useUp('ifaks', Lang:t('progress.ifaks')) then return end

    TriggerServerEvent('hud:server:RelieveStress', math.random(12, 24))
    Ems.Injuries.addHealth(Config.HealPoints)
    Ems.Injuries.takePainkillers()

    if math.random(100) <= 50 then Ems.Injuries.stopBleeding(1) end
end)

RegisterNetEvent('hospital:client:UsePainkillers', function()
    if useUp('painkillers', Lang:t('progress.painkillers')) then Ems.Injuries.takePainkillers() end
end)

-- ox_inventory did the gesture, used the bandage up and gave the health.
AddEventHandler('ox_inventory:usedItem', function(name)
    if name ~= 'bandage' then return end

    if math.random(100) <= 50 then Ems.Injuries.stopBleeding(1) end
    if math.random(100) <= 7 then Ems.Injuries.resetPartial() end
end)
