-- The injuries and the bleeding of this player.
local Injuries = {}
Ems.Injuries = Injuries

local ZexM = ZexM
local MAX_SEVERITY = 4
local MAX_BLEED = 4
local SPRINT = 21
local SHAKE = 'HAND_SHAKE'

---@type table<string, number> from 1 to 4
local limbs = {}
local bleeding = 0
local painkillers = 0 -- how many still work

-- Health in points out of 100. The maximum of the game is not always 200 -------------------------------

---@return number
local function getMaxHealth()
    local max = tonumber(GetEntityMaxHealth(cache.ped)) or 200

    return max > 0 and max or 200
end

---@return number
local function getPoints()
    return (GetEntityHealth(cache.ped) or 0) / getMaxHealth() * 100
end

local lastPoints
local lastArmor = 0
local wasFalling = false

---@param points number negative: it hurts, and can kill
function Injuries.addHealth(points)
    if Ems.isDown then return end

    local max = getMaxHealth()
    local health = math.floor((getPoints() + points) / 100 * max + 0.5)

    SetEntityHealth(cache.ped, math.min(math.max(health, 0), max))
    lastPoints = getPoints()
end

-- What the others know -----------------------------------------------------------------------------

local function sync()
    TriggerServerEvent('hospital:server:SyncInjuries', { limbs = limbs, isBleeding = bleeding })
end

---@param severity number
---@return string[] parts the injured ones, at least this bad
local function getInjured(severity)
    local parts = {}

    for part, level in pairs(limbs) do
        if level >= severity then parts[#parts + 1] = part end
    end

    return parts
end

local function showInjuries()
    if Ems.isDown then return end

    local parts = getInjured(1)
    if #parts == 0 then return end
    if #parts > Config.AlertShowInfo then return Ems.notify(Lang:t('info.many_places'), 'primary') end

    local texts = {}

    for i, part in ipairs(parts) do
        texts[i] = Lang:t('info.pain_message', {
            limb = Config.BodyParts[part].label,
            severity = Config.WoundStates[limbs[part]]
        })
    end

    Ems.notify(table.concat(texts, ' | '), 'primary')
end

local function showBleeding()
    if Ems.isDown or bleeding == 0 then return end

    Ems.notify(Lang:t('info.bleed_alert', { bleedstate = Config.BleedingStates[bleeding].label }), 'error')
end

-- Walking ------------------------------------------------------------------------------------------

local isLimping = false

---@return boolean
local function shouldLimp()
    for part in pairs(limbs) do
        if Config.BodyParts[part].limp then return true end
    end

    return false
end

local function updateWalk()
    local wasLimping = isLimping
    isLimping = shouldLimp()
    if isLimping == wasLimping then return end

    -- The walk shows with "set 6m_demarches 1" in config.cfg.
    if ZexM.SetWalkStyle then ZexM.SetWalkStyle(isLimping and 'injured' or nil) end
    if not isLimping then return end

    CreateThread(function()
        while isLimping do
            DisableControlAction(0, SPRINT, true)
            Wait(0)
        end
    end)
end

---@param duration number
local function fall(duration)
    if IsPedInAnyVehicle(cache.ped, false) or IsPedSwimming(cache.ped) or IsPedRagdoll(cache.ped) then return end

    -- The player falls with "set 6m_natives_joueur 1" in config.cfg.
    ShakeGameplayCam(SHAKE, 2.0)
    SetPedToRagdoll(cache.ped, duration, duration)
    SetTimeout(1000, function() StopGameplayCamShaking(false) end)
end

-- Getting hurt -------------------------------------------------------------------------------------

---@param level number
local function bleed(level)
    if bleeding == MAX_BLEED then return end

    bleeding = math.min(MAX_BLEED, bleeding + level)
    showBleeding()
end

---@param part string
---@param severity number
local function hurt(part, severity)
    limbs[part] = math.min(MAX_SEVERITY, (limbs[part] or 0) + severity)
end

---@param percent number
---@return boolean
local function chance(percent)
    return math.random(100) <= percent
end

---@param part string
---@param isMajor boolean
---@param armor number
local function applyImmediateEffects(part, isMajor, armor)
    local body = Config.BodyParts[part]
    local isArmored = armor > 0

    if isMajor then
        local percent = Config.MajorArmoredBleedChance

        if not isArmored then percent = body.critical and 100 or percent * 2 end
        if chance(percent) then bleed(1) end
    elseif body.critical and not isArmored then
        bleed(1)
    end

    local stagger = body.stagger
    if not stagger or isArmored and not stagger.armored then return end

    if chance(isMajor and stagger.major or stagger.minor) then fall(1500) end
end

---What the server saw of the last bullet.
---@type { zone: string, weapon: string, at: number }?
local lastShot

RegisterNetEvent('hospital:client:Shot', function(zone, weapon)
    lastShot = {
        zone = Config.HitZones[zone] and zone or 'body',
        weapon = weapon or '',
        at = GetGameTimer()
    }
end)

---@param weapon string
---@return boolean
local function isMajorWeapon(weapon)
    for _, word in ipairs(Config.MajorWeapons) do
        if weapon:find(word, 1, true) then return true end
    end

    return false
end

---@return string zone where the injury is, when no bullet did it
local function guessZone()
    if IsPedInAnyVehicle(cache.ped, false) then return 'crash' end

    return wasFalling and 'fall' or 'other'
end

---Hunger and thirst take health too: it is not a wound.
---@param damage number
---@return boolean
local function isStarving(damage)
    local metadata = (exports['ascend-base']:GetPlayerData() or {}).metadata or {}

    return damage <= 10 and ((metadata.hunger or 100) <= 0 or (metadata.thirst or 100) <= 0)
end

---@param damage number points of health
---@param armorDamage number
local function onDamage(damage, armorDamage)
    local shot = lastShot
    local isShot = shot ~= nil and GetGameTimer() - shot.at < 1500
    local armor = GetPedArmour(cache.ped) or 0

    lastShot = nil

    if damage < Config.HealthDamage then
        if isShot and damage > 0 and chance(Config.AlwaysBleedChance) then
            bleed(1)
            sync()
        end

        return
    end

    if not isShot and isStarving(damage) then return end

    -- The vest took a part of a bullet in the chest.
    if isShot and shot.zone == 'body' and armorDamage >= Config.ArmorDamage and damage < Config.ForceInjury then return end

    local multiplier = damage / Config.HealthDamage
    local isInjured = damage >= Config.ForceInjury or multiplier > Config.MaxInjuryChanceMulti
        or isShot and isMajorWeapon(shot.weapon) or chance(damage)
    if not isInjured then return end

    local parts = Config.HitZones[isShot and shot.zone or guessZone()]
    local part = parts[math.random(#parts)]
    local isMajor = damage >= Config.DamageMinorToMajor or isShot and isMajorWeapon(shot.weapon)

    hurt(part, limbs[part] and 1 or math.random(1, 3))
    applyImmediateEffects(part, isMajor, armor)
    updateWalk()
    sync()
end

-- Healing ------------------------------------------------------------------------------------------

---Everything is gone.
function Injuries.reset()
    limbs = {}
    bleeding = 0
    painkillers = 0
    updateWalk()
    sync()
end

---The small injuries are gone.
function Injuries.resetPartial()
    for part, severity in pairs(limbs) do
        if severity <= 2 then limbs[part] = nil end
    end

    if bleeding <= 2 then bleeding = 0 end

    updateWalk()
    sync()
end

---@param level number
function Injuries.stopBleeding(level)
    if bleeding == 0 then return end

    bleeding = math.max(0, bleeding - level)
    showBleeding()
    sync()
end

---@param count? number
function Injuries.takePainkillers(count)
    painkillers = math.min(3, painkillers + (count or 1))
end

exports('PainKillerLoop', Injuries.takePainkillers)

RegisterNetEvent('hospital:client:HealInjuries', function(kind, withHealth)
    if kind == 'full' then
        Injuries.reset()
    else
        Injuries.resetPartial()
    end

    if withHealth then Injuries.addHealth(100) end

    Ems.notify(Lang:t('success.wounds_healed'), 'success')
end)

RegisterNetEvent('hospital:client:adminHeal', function()
    Injuries.addHealth(100)
end)

RegisterNetEvent('hospital:client:SetPain', function()
    hurt('SPINE', math.random(1, MAX_SEVERITY))
    hurt('RARM', math.random(1, MAX_SEVERITY))
    bleed(math.random(1, MAX_BLEED))
    updateWalk()
    sync()
    showInjuries()
end)

RegisterNetEvent('hospital:client:KillPlayer', function()
    SetEntityHealth(cache.ped, 0)
end)

-- The health, watched ------------------------------------------------------------------------------

CreateThread(function()
    while true do
        local points = getPoints()
        local armor = GetPedArmour(cache.ped) or 0
        local damage = (lastPoints or points) - points
        local armorDamage = lastArmor - armor

        lastPoints, lastArmor = points, armor

        if (damage > 0 or armorDamage > 0) and points > 0 and not Ems.isDown and not Ems.inBed then
            onDamage(damage, armorDamage)
        end

        -- After the damage: the fall is over when the player hits the ground.
        wasFalling = IsPedFalling(cache.ped) == true

        Wait(100)
    end
end)

CreateThread(function()
    while true do
        Wait(Config.MessageTimer * 1000)
        showInjuries()
    end
end)

-- The armor comes back with the character --------------------------------------------------------------

local savedArmor

RegisterNetEvent('Ascend:Client:OnPlayerLoaded', function()
    Wait(3000)

    local metadata = (exports['ascend-base']:GetPlayerData() or {}).metadata or {}
    local armor = tonumber(metadata.armor) or 0

    if armor > 0 then SetPedArmour(cache.ped, math.floor(armor)) end

    lastArmor, savedArmor = armor, armor
end)

CreateThread(function()
    while true do
        Wait(5000)

        if savedArmor and lastArmor ~= savedArmor then
            savedArmor = lastArmor
            TriggerServerEvent('hospital:server:SetArmor', savedArmor)
        end
    end
end)

-- The effects --------------------------------------------------------------------------------------

---@param parts string[]
---@param severity number
---@return boolean
local function hasInjury(parts, severity)
    for _, part in ipairs(parts) do
        if (limbs[part] or 0) > severity then return true end
    end

    return false
end

---The screen goes black, and the player falls.
---@param duration number
local function blackOut(duration)
    DoScreenFadeOut(500)
    Wait(600)
    fall(math.max(duration, 1500))
    Wait(duration)
    DoScreenFadeIn(1000)
end

---For a moment, the player can't shoot.
local function loseGrip()
    local stop = GetGameTimer() + 1500

    CreateThread(function()
        while GetGameTimer() < stop do
            DisablePlayerFiring(cache.playerId, true)
            Wait(0)
        end
    end)
end

local legs, arms, head = 0, 0, 0

local function applyInjuries()
    if hasInjury({ 'LLEG', 'RLEG' }, 1) or hasInjury({ 'LFOOT', 'RFOOT' }, 2) then
        legs = legs + 1

        if legs >= Config.LegInjuryTimer then
            local isRunning = GetEntitySpeed(cache.ped) > 3.0
            legs = 0

            if chance(isRunning and Config.LegInjuryChance.Running or Config.LegInjuryChance.Walking) then fall(1500) end
        end
    end

    if hasInjury({ 'LARM', 'LHAND', 'RARM', 'RHAND' }, 1) or hasInjury({ 'LFINGER', 'RFINGER' }, 2) then
        arms = arms + 1

        if arms >= Config.ArmInjuryTimer then
            arms = 0
            loseGrip()
        end
    end

    if hasInjury({ 'HEAD' }, 2) then
        head = head + 1

        if head >= Config.HeadInjuryTimer then
            head = 0
            if chance(Config.HeadInjuryChance) then blackOut(5000) end
        end
    end
end

local bleedTimer, advance, fades, blackouts = 0, 0, 0, 0
local lastCoords

---@return boolean
local function hasMoved()
    local coords = GetEntityCoords(cache.ped)
    local isMoving = lastCoords ~= nil and #(coords - lastCoords) > 1.0 and not IsPedInAnyVehicle(cache.ped, false)

    lastCoords = coords

    return isMoving
end

local function dropBlood()
    if GetResourceState('ascend-policejob') ~= 'started' then return end

    local playerData = exports['ascend-base']:GetPlayerData()
    TriggerServerEvent('evidence:server:CreateBloodDrop', playerData.citizenid, playerData.metadata.bloodtype, GetEntityCoords(cache.ped))
end

local function loseBlood()
    fades = fades + 1

    if fades >= Config.FadeOutTimer then
        fades = 0
        blackouts = blackouts + (bleeding > 3 and 2 or 1)

        if blackouts >= Config.BlackoutTimer then
            blackouts = 0
            blackOut(1500)
        else
            DoScreenFadeOut(500)
            Wait(600)
            DoScreenFadeIn(500)
        end
    end

    Injuries.addHealth(-bleeding * Config.BleedTickDamage)
    showBleeding()
    dropBlood()

    advance = advance + 1

    if advance >= Config.AdvanceBleedTimer then
        advance = 0
        bleed(1)
        sync()
    end
end

local function applyBleeding()
    if bleeding == 0 then
        bleedTimer, advance, fades, blackouts = 0, 0, 0, 0
        return
    end

    bleedTimer = bleedTimer + 1

    -- Every three seconds: is the player running around with a bad wound?
    if bleedTimer % 3 == 0 and hasMoved() and bleeding > 2 then
        bleedTimer = bleedTimer + Config.BleedMovementTick
        advance = advance + Config.BleedMovementAdvance
    end

    if bleedTimer < Config.BleedTickRate then return end

    bleedTimer = 0
    loseBlood()
end

CreateThread(function()
    while true do
        Wait(1000)

        if painkillers == 0 and not Ems.isDown and not Ems.inBed then
            applyInjuries()
            applyBleeding()
        end
    end
end)

CreateThread(function()
    while true do
        Wait(1000)

        if painkillers > 0 then
            Wait(Config.PainkillerInterval * 1000)
            painkillers = math.max(0, painkillers - 1)
        end
    end
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= cache.resource or not isLimping then return end

    if ZexM.SetWalkStyle then ZexM.SetWalkStyle(nil) end
end)
