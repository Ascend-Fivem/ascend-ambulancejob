-- The screen of a player who is down. The server decides everything else: see server/dead.lua.
local HELP_KEY = 47 -- G
local RESPAWN_KEY = 38 -- E

---@type { stage: 'laststand' | 'dead', endsAt: number, hasCalled?: boolean }?
local down

---@param stage string
---@param seconds number how long the last stand still lasts
local function readTime(stage, seconds)
    down = down or {}
    down.stage = stage
    down.endsAt = GetGameTimer() + seconds * 1000
end

-- The text -----------------------------------------------------------------------------------------

local shown

---@param title? string nil hides the screen
---@param help? string
---@param progress? number from 0 to 1, how long the key was held
local function show(title, help, progress)
    local key = ('%s|%s|%s'):format(title, help, progress)
    if key == shown then return end

    shown = key
    SendNUIMessage({ action = 'down', title = title, help = help, progress = progress or 0 })
end

local function showLastStand()
    local left = math.max(0, math.ceil((down.endsAt - GetGameTimer()) / 1000))
    local canBeHelped = left <= Config.MinimumRevive
    local title = Lang:t(canBeHelped and 'info.bleed_out_help' or 'info.bleed_out', { time = left })

    show(title, Lang:t(down.hasCalled and 'info.help_requested' or 'info.request_help'))

    if down.hasCalled or IsNuiFocused() or not IsControlJustPressed(0, HELP_KEY) then return end

    down.hasCalled = true
    TriggerServerEvent('hospital:server:CallForHelp')
end

local holdStart
local askedAt

local function showDead()
    local isHolding = IsControlPressed(0, RESPAWN_KEY) and not IsNuiFocused()
    local hold = Config.HoldToRespawn * 1000

    -- Their game can take a few seconds to get them up.
    if askedAt and GetGameTimer() - askedAt < 5000 then return end

    holdStart = isHolding and (holdStart or GetGameTimer()) or nil

    local held = holdStart and GetGameTimer() - holdStart or 0
    local left = math.ceil((hold - held) / 1000)

    show(Lang:t('info.respawn_revive', { holdtime = math.max(left, 0), cost = Config.BillCost }), nil, math.min(1, held // 100 * 100 / hold))

    if held < hold then return end

    holdStart, askedAt = nil, GetGameTimer()
    TriggerServerEvent('hospital:server:RespawnAtHospital')
end

-- Down ---------------------------------------------------------------------------------------------

local function run()
    while down do
        if down.stage == 'laststand' then
            showLastStand()
        else
            showDead()
        end

        Wait(0)
    end
end

RegisterNetEvent('hospital:client:Down', function(stage, seconds)
    local isNew = down == nil

    readTime(stage, seconds)
    if not isNew then return end

    Ems.isDown = true
    holdStart, askedAt = nil, nil
    Ems.Bed.release()
    if lib.progressActive() then lib.cancelProgress() end
    lib.hideContext()

    -- ox_inventory and zex_character listen to it.
    TriggerEvent('zex:onDeath', { mode = 'location', key = RESPAWN_KEY, keyAfter = seconds, autoAfter = 0 })
    TriggerMedalClip()
    run()
end)

-- Up -----------------------------------------------------------------------------------------------

RegisterNetEvent('hospital:client:Revived', function()
    local wasDown = down ~= nil

    down = nil
    Ems.isDown = false
    show(nil)
    Ems.Injuries.reset()
    TriggerServerEvent('hud:server:RelieveStress', 100)

    if not wasDown then return end

    local coords = GetEntityCoords(cache.ped)
    TriggerEvent('zex:onRespawn', { x = coords.x, y = coords.y, z = coords.z, h = GetEntityHeading(cache.ped) })
    Ems.notify(Lang:t('info.healthy'), 'success')
end)

---For the other resources: their server sends it to get this player up. ascend-base sees it and tells everybody.
RegisterNetEvent('hospital:client:Revive', function()
    local ped = PlayerPedId()

    if IsEntityDead(ped) then
        local coords = GetEntityCoords(ped)
        NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, GetEntityHeading(ped), true, false)
        return
    end

    Ems.Injuries.reset()
    Ems.Injuries.addHealth(100)
end)
