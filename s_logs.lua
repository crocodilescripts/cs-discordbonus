local queue, busy, core = {}, false, nil

local after = 0

local function pump()
    if busy or #queue == 0 or os.time() < after then return end
    busy = true
    PerformHttpRequest(LogsConfig.Webhook, function(status)
        busy = false
        if status == 429 then
            after = os.time() + 5
            return
        end
        table.remove(queue, 1)
        pump()
    end, 'POST', queue[1], { ['Content-Type'] = 'application/json' })
end

local known, asking, hasStatic = {}, {}, nil

function CsLearnId(cid)
    if type(cid) ~= 'string' or known[cid] or asking[cid] or GetResourceState('oxmysql') ~= 'started' then return end
    asking[cid] = true
    local function lookup()
        local join = hasStatic and 'LEFT JOIN cs_player_ids s ON s.license = p.license' or ''
        exports.oxmysql:scalar(('SELECT %s FROM players p %s WHERE p.citizenid = ?'):format(hasStatic and 'COALESCE(s.id, p.id)' or 'p.id', join), { cid }, function(id)
            known[cid], asking[cid] = id, nil
        end)
    end
    if hasStatic ~= nil then return lookup() end
    exports.oxmysql:scalar("SELECT 1 FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = 'cs_player_ids'", {}, function(found)
        hasStatic = found ~= nil
        lookup()
    end)
end

AddEventHandler('QBCore:Server:PlayerLoaded', function(player)
    local data = player and player.PlayerData
    if data then CsLearnId(data.citizenid) end
end)

function CsPlayer(src)
    src = tonumber(src)
    if not src or src <= 0 then return 'console' end
    local text = ('%s [%d]'):format(((GetPlayerName(src) or '?'):gsub('[%[%]%(%)%*_~|>`]', '\\%0')), src)
    if not core then
        local ok, result = pcall(function() return exports['qb-core']:GetCoreObject() end)
        if ok then core = result end
    end
    local player = core and core.Functions.GetPlayer(src)
    if player then
        local cid = player.PlayerData.citizenid
        CsLearnId(cid)
        text = text .. ' ID ' .. tostring(known[cid] or '-')
    end
    local discord = GetPlayerIdentifierByType(src, 'discord')
    if discord then text = text .. ' <@' .. discord:gsub('discord:', '') .. '>' end
    return text
end

function CsLog(title, src, details, color)
    if not LogsConfig or not LogsConfig.Webhook or LogsConfig.Webhook == '' or #queue > 200 then return end
    local lines = {}
    if src then lines[#lines + 1] = ('**%s:** %s'):format(LogWord and LogWord('Player') or 'Player', CsPlayer(src)) end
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
