local RES = GetCurrentResourceName()
local cfg = LogsConfig or {}
local DAYS = tonumber(cfg.Days) or 30
local SPAM = tonumber(cfg.Spam) or 60
local BIG = tonumber(cfg.BigMoney) or 250000

-- the texts live in config_logs_text.lua, so every language can be added there
function LogText(text)
    local all = LogsText or {}
    local set = all[all.Locale or (Config and Config.Locale) or 'en']
    return set and set[text] or text
end
LogWord = LogText

-- the medic and trucker logs translate on their own
local plain = CsLog
if plain and not LogsOwnText then
    function CsLog(title, src, details, color)
        local out = {}
        for i, pair in ipairs(details or {}) do out[i] = { LogText(pair[1]), pair[2] } end
        return plain(LogText(title), src, out, color)
    end
end

if cfg.Trace == false then
    function CsRecord() end
    return
end

local DB = cfg.Database ~= false and MySQL ~= nil   -- false: only the Discord logs, nothing is stored

if DB then MySQL.query([[CREATE TABLE IF NOT EXISTS cs_logs (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    resource VARCHAR(40) NOT NULL,
    cid VARCHAR(50) NULL,
    license VARCHAR(60) NULL,
    player VARCHAR(80) NULL,
    src INT NULL,
    action VARCHAR(100) NOT NULL,
    data TEXT NULL,
    KEY at_i (at), KEY cid_i (cid, at), KEY license_i (license, at), KEY action_i (action, at)
)]]) end

local buffer, flushed = {}, 0
local people, seen = {}, {}
local core

local function framework()
    if not core then
        local ok, result = pcall(function() return exports['qb-core']:GetCoreObject() end)
        if ok then core = result end
    end
    return core
end

local cleanup, cleaned = false, 0

-- old rows go away a little every ten minutes, so the table cannot grow past the kept days
local function flush(force)
    local now = GetGameTimer()
    if cleanup and now - cleaned > 600000 then
        cleaned = now
        if cleanup() then MySQL.query('DELETE FROM cs_logs WHERE at < NOW() - INTERVAL ? DAY LIMIT 50000', { DAYS }) end
    end
    if #buffer == 0 or (not force and #buffer < 40 and now - flushed < 2000) then return end
    flushed = now
    local rows, values = buffer, {}
    buffer = {}
    local marks = {}
    for i, row in ipairs(rows) do
        marks[i] = '(?,?,?,?,?,?,?)'
        for n = 1, 7 do values[#values + 1] = row[n] or '' end
    end
    MySQL.query('INSERT INTO cs_logs (resource,cid,license,player,src,action,data) VALUES ' .. table.concat(marks, ','), values)
end

local function who(src)
    local p = people[src]
    if p and p.cid ~= '' then return p end
    local QB = framework()
    local Player = QB and QB.Functions.GetPlayer(src)
    p = { cid = Player and Player.PlayerData.citizenid or '', license = GetPlayerIdentifierByType(src, 'license') or '', name = (GetPlayerName(src) or '?'):sub(1, 80) }
    people[src] = p
    return p
end

local function clean(value, depth)
    local kind = type(value)
    if kind == 'string' then
        if #value > 300 then return ('<text, %d chars>'):format(#value) end
        return value
    elseif kind == 'number' or kind == 'boolean' then
        return value
    elseif kind == 'vector3' or kind == 'vector4' or kind == 'vector2' then
        return tostring(value)
    elseif kind == 'table' then
        if depth > 3 then return '<table>' end
        local out, n = {}, 0
        for k, v in pairs(value) do
            n = n + 1
            if n > 30 then out['...'] = true break end
            out[tostring(k)] = clean(v, depth + 1)
        end
        return out
    end
    return nil
end

local function pack(args)
    local out = {}
    for i = 1, math.min(args.n, 8) do
        local v = clean(args[i], 1)
        out[i] = v == nil and '-' or v
    end
    if #out == 0 then return '' end
    local ok, text = pcall(json.encode, out)
    return ok and text:sub(1, 900) or '<unreadable>'
end

local function row(src, action, data)
    if not DB then return end
    local p = src and who(src)
    buffer[#buffer + 1] = { RES, p and p.cid or '', p and p.license or '', p and p.name or '', src or 0, action:sub(1, 100), data }
end

-- everything a script or a player does: CsRecord(src or nil, 'what', { details })
function CsRecord(src, action, details)
    src = tonumber(src)
    if src and (src <= 0 or not GetPlayerName(src)) then src = nil end
    local ok, err = pcall(function()
        local text = ''
        if details then
            local done, out = pcall(json.encode, clean(details, 1))
            text = done and out:sub(1, 900) or '<unreadable>'
        end
        row(src, action, text)
        flush()
    end)
    if not ok then print(('[%s] trace: %s'):format(RES, err)) end
end

local function request(src, action, ...)
    local key = src .. '|' .. action
    local now = GetGameTimer()
    local s = seen[key]
    if not s or now - s.at > 10000 then
        if s and s.n > 5 then row(src, action, ('repeated %d more times in 10s'):format(s.n - 5)) end
        s = { at = now, n = 0 }
        seen[key] = s
    end
    s.n = s.n + 1
    if s.n <= 5 then row(src, action, pack(table.pack(...))) end
    if s.n == SPAM and CsLog then
        CsLog('Too many requests', src, { { 'Action', action }, { 'Count', SPAM .. '+ / 10s' } }, 15158332)
        row(src, 'SPAM ' .. action, tostring(SPAM) .. '+ in 10s')
    end
    flush()
end

-- signals the client sends by itself (timers, positions, refreshes): not something the player did
local QUIET = { pulse = true, body = true, spot = true, wounds = true, unit = true, tick = true,
    refreshSuggestions = true, requestAccessRefresh = true }
local function automatic(name) return QUIET[name:match('([^:]+)$')] == true end
local listening, mine = {}, { [RES] = true }
if RES == 'cs-garaje' then mine['qb-garages'] = true end

local function norm(name) return (name:lower():gsub('_', '-')) end

local register = RegisterNetEvent

local function listen(name)
    if listening[name] then return end
    listening[name] = true
    local prefix, rest = norm(name):match('^([^:]+):(.+)$')
    if prefix and prefix:sub(1, 3) == 'cs-' then mine[prefix] = true end
    if rest and automatic(name) then
        register(name, function() flush() end)
        return
    end
    register(name, function(...)
        local src = tonumber(source)
        if src and src > 0 then
            local ok, err = pcall(request, src, name, ...)
            if not ok then print(('[%s] trace: %s'):format(RES, err)) end
        end
    end)
end

-- every server event of this script is written down, and so are its errors
function RegisterNetEvent(name, handler)
    listen(name)
    if not handler then return register(name) end
    return register(name, function(...)
        local src = tonumber(source)
        local result = table.pack(xpcall(handler, debug.traceback, ...))
        if not result[1] then
            CsRecord(src, 'ERROR ' .. name, { tostring(result[2]):sub(1, 290) })
            error(result[2], 0)
        end
        return table.unpack(result, 2, result.n)
    end)
end
RegisterServerEvent = RegisterNetEvent

register('QBCore:Server:TriggerCallback', function(name, ...)
    local src = tonumber(source)
    if not src or src <= 0 or type(name) ~= 'string' then return end
    local prefix = norm(name):match('^([^:]+):')
    if prefix and mine[prefix] and not automatic(name) then
        local ok, err = pcall(request, src, name, ...)
        if not ok then print(('[%s] trace: %s'):format(RES, err)) end
    end
end)

-- money and the old-row clean up are handled by one script only, so nothing is written twice
local function owner()
    local current = GlobalState.csLogOwner
    if not current or GetResourceState(current) ~= 'started' then
        GlobalState.csLogOwner = RES
        current = RES
    end
    return current == RES
end

if DB then cleanup = owner end

AddEventHandler('QBCore:Server:OnMoneyChange', function(target, kind, amount, operation, reason)
    if not owner() then return end
    target, amount = tonumber(target), tonumber(amount) or 0
    CsRecord(target, 'money ' .. tostring(operation), { type = kind, amount = amount, reason = reason })
    if amount >= BIG and operation ~= 'remove' and CsLog then
        CsLog('Big money change', target, { { 'Money', kind }, { 'Amount', amount }, { 'Reason', tostring(reason) } }, 15158332)
    end
end)

AddEventHandler('playerDropped', function(reason)
    local src = tonumber(source)
    if owner() then CsRecord(src, 'left the server', { tostring(reason) }) end
    flush(true)
    people[src] = nil
    for key in pairs(seen) do
        if tonumber(key:match('^(%d+)|')) == src then seen[key] = nil end
    end
end)

AddEventHandler('QBCore:Server:OnPlayerUnload', function(src) people[tonumber(src) or 0] = nil end)

AddEventHandler('onResourceStop', function(res)
    if res ~= RES then return end
    if GlobalState.csLogOwner == RES then GlobalState.csLogOwner = nil end
    flush(true)
end)

-- server console or an admin with the ace command.cslogs:  cslogs <static id> [how many]
RegisterCommand('cslogs', function(source, args)
    if not DB or not owner() then return end
    local id, limit = tonumber(args[1]), math.min(tonumber(args[2]) or 30, 200)
    if not id then return print('cslogs <static id> [how many]') end
    MySQL.query("SHOW TABLES LIKE 'cs_player_ids'", {}, function(found)
        local players = (found and found[1]) and 'SELECT p.citizenid FROM players p LEFT JOIN cs_player_ids s ON s.license = p.license WHERE COALESCE(s.id, p.id) = ?'
            or 'SELECT citizenid FROM players WHERE id = ?'
        MySQL.query("SELECT DATE_FORMAT(at, '%d.%m %H:%i:%s') AS t, resource, action, data FROM cs_logs WHERE cid IN (" .. players .. ") ORDER BY id DESC LIMIT " .. math.floor(limit), { id }, function(rows)
            for i = #(rows or {}), 1, -1 do
                local r = rows[i]
                local line = ('%s  %s  %s  %s'):format(r.t, r.resource, r.action, r.data or '')
                if source == 0 then print(line) else TriggerClientEvent('chat:addMessage', source, { args = { 'LOG', line } }) end
            end
        end)
    end)
end, true)
