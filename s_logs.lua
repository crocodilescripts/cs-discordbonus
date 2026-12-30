local core = nil


-- logs are sent one message at a time; when they pile up, up to 10 go in one message, so none are lost
local function channel(url, alone)
    local list, busy, after = {}, false, 0
    local function pump()
        if busy or #list == 0 or os.time() < after then return end
        busy = true
        local count, size = 0, 0
        local most = (alone and #list <= 5) and 1 or 10
        for i = 1, math.min(#list, most) do
            size = size + #list[i]
            if i > 1 and size > 5000 then break end
            count = i
        end
        PerformHttpRequest(url(), function(status)
            busy = false
            if status == 429 then
                after = os.time() + 3
                return
            end
            for _ = 1, count do table.remove(list, 1) end
            pump()
        end, 'POST', ('{"username":"CS Logs","allowed_mentions":{"parse":[]},"embeds":[%s]}'):format(table.concat(list, ',', 1, count)), { ['Content-Type'] = 'application/json' })
    end
    return function(embed)
        if #list < 1000 then list[#list + 1] = embed end
        pump()
    end
end

local pushLog = channel(function() return LogsConfig.Webhook end)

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
    if not LogsConfig or not LogsConfig.Webhook or LogsConfig.Webhook == '' then return end
    local lines = {}
    if src then lines[#lines + 1] = ('**%s:** %s'):format(LogWord and LogWord('Player') or 'Player', CsPlayer(src)) end
    for _, pair in ipairs(details or {}) do
        lines[#lines + 1] = ('**%s:** %s'):format(pair[1], tostring(pair[2]))
    end
    pushLog(json.encode({
            title = title,
            description = table.concat(lines, '\n'):sub(1, 4000),
            color = color or 3447003,
            footer = { text = GetCurrentResourceName() },
            timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
    }))
end
