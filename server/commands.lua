-- /revive is a command of ascend-base.
local PLAYER_ID = { { name = 'id', help = Lang:t('info.player_id') } }

---@param source number
---@return boolean
local function isInGame(source)
    if source ~= 0 then return true end

    print(Lang:t('error.only_in_game'))

    return false
end

-- For everybody ------------------------------------------------------------------------------------

Ascend.Commands.Add('911e', Lang:t('info.ems_report'), {
    { name = 'message', help = Lang:t('info.message') }
}, true, function(source, args)
    if not isInGame(source) then return end

    -- The percent sign has a meaning for the texts.
    local message = table.concat(args, ' '):gsub('%%', ''):sub(1, 200)

    Ems.alertDoctors(Ems.getCoords(source), ('%s: %s'):format(Lang:t('info.civ_call'), message))
    Ems.notify(source, Lang:t('success.call_sent'), 'success')
end)

-- For the doctors ----------------------------------------------------------------------------------

---@param name string
---@param help string
---@param event string
local function addDoctorCommand(name, help, event)
    Ascend.Commands.Add(name, Lang:t(help), {}, false, function(source)
        if not isInGame(source) then return end
        if not Ems.getMedicJob(source) then return Ems.notify(source, Lang:t('error.not_ems'), 'error') end

        TriggerClientEvent(event, source)
    end)
end

addDoctorCommand('status', 'info.check_health', 'hospital:client:CheckStatus')
addDoctorCommand('heal', 'info.heal_player', 'hospital:client:TreatWounds')
addDoctorCommand('revivep', 'info.revive_player', 'hospital:client:RevivePlayer')

-- For the admins -----------------------------------------------------------------------------------

---@param name string
---@param help string
---@param action fun(target: number)
local function addAdminCommand(name, help, action)
    Ascend.Commands.Add(name, Lang:t(help), PLAYER_ID, false, function(source, args)
        local target = tonumber(args[1]) or source
        if not Ems.getPlayer(target) then return Ems.notify(source, Lang:t('error.not_online'), 'error') end

        action(target)
    end, 'admin')
end

addAdminCommand('setpain', 'info.pain_level', function(target)
    TriggerClientEvent('hospital:client:SetPain', target)
end)

addAdminCommand('kill', 'info.kill', function(target)
    TriggerClientEvent('hospital:client:KillPlayer', target)
end)

addAdminCommand('aheal', 'info.heal_player_a', function(target)
    Ems.Injuries.clearWeapons(target)
    Ems.healFully(target)
end)

Ascend.Commands.Add('hospital', Lang:t('info.hospital_help'), {}, false, function(source)
    if isInGame(source) then TriggerClientEvent('hospital:client:OpenSetup', source) end
end, 'admin')
