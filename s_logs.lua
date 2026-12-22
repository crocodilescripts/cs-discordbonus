local queue, busy, core = {}, false, nil

local function pump()
    if busy or #queue == 0 then return end
    busy = true
    PerformHttpRequest(LogsConfig.Webhook, function(status)
        if status ~= 429 then table.remove(queue, 1) end
        SetTimeout(status == 429 and 5000 or 700, function()
            busy = false
            pump()
        end)
    end, 'POST', queue[1], { ['Content-Type'] = 'application/json' })
end

function CsPlayer(src)
    src = tonumber(src)
    if not src or src <= 0 then return 'console' end
    local text = ('%s [%d]'):format(((GetPlayerName(src) or '?'):gsub('[%[%]%(%)%*_~|>`]', '\\%0')), src)
    if not core then
        local ok, result = pcall(function() return exports['qb-core']:GetCoreObject() end)
        if ok then core = result end
    end
    local player = core and core.Functions.GetPlayer(src)
    if player then text = text .. ' ' .. player.PlayerData.citizenid end
    local discord = GetPlayerIdentifierByType(src, 'discord')
    if discord then text = text .. ' <@' .. discord:gsub('discord:', '') .. '>' end
    return text
end

function CsLog(title, src, details, color)
    if not LogsConfig or not LogsConfig.Webhook or LogsConfig.Webhook == '' or #queue > 200 then return end
    local lines = {}
    if src then lines[#lines + 1] = '**Player:** ' .. CsPlayer(src) end
    for _, pair in ipairs(details or {}) do
        lines[#lines + 1] = ('**%s:** %s'):format(pair[1], tostring(pair[2]))
    end
    queue[#queue + 1] = json.encode({
        username = 'CS Logs',
        allowed_mentions = { parse = {} },
        embeds = { {
            title = title,
            description = table.concat(lines, '\n'):sub(1, 4000),
            color = color or 3447003,
            footer = { text = GetCurrentResourceName() },
            timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
        } },
    })
    pump()
end
