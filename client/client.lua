local QBCore = exports['qb-core']:GetCoreObject()

local function Notify(text, kind)
    kind = kind or 'primary'
    local cfg = Config.Notify or {}
    local system = cfg.system or 'auto'
    if system == 'custom' and cfg.custom then return cfg.custom(text, kind) end
    if system == 'auto' then system = GetResourceState('okokNotify') == 'started' and 'okokNotify' or 'qb-core' end
    if system ~= 'qb-core' and GetResourceState(system) == 'started' then
        if system == 'ox_lib' then
            return exports.ox_lib:notify({ description = text, type = kind == 'primary' and 'inform' or kind })
        elseif system == 'okokNotify' then
            return exports.okokNotify:Alert('', text, 6000, kind == 'primary' and 'info' or kind)
        elseif system == 'mythic_notify' then
            return exports.mythic_notify:DoHudText(kind == 'primary' and 'inform' or kind, text)
        end
    end
    QBCore.Functions.Notify(text, kind, 6000)
end

RegisterNetEvent('cs-discordbonus:notify', function(text, kind)
    Notify(tostring(text), kind)
end)
