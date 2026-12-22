local QBCore = exports['qb-core']:GetCoreObject()
local RES = GetCurrentResourceName()
local T = Config.Text[Config.Locale] or Config.Text.en

local statuses = {}
for _, text in pairs(Config.StatusTexts) do statuses[#statuses + 1] = tostring(text):lower() end

local played, due, paidAt = {}, {}, {}

exports[RES]:setup(Config.TagBonus > 0 and Config.TagText or '', Config.StatusBonus > 0 and statuses or {})

local function release(list)
    for _, src in ipairs(list) do due[src] = nil end
end

CreateThread(function()
    while true do
        Wait(60000)
        local list = {}
        for src, Player in pairs(QBCore.Functions.GetQBPlayers()) do
            local cid = Player.PlayerData.citizenid
            played[cid] = (played[cid] or 0) + 1
            if played[cid] >= Config.PaydayMinutes and not due[src] then
                due[src] = cid
                list[#list + 1] = src
            end
        end
        if #list > 0 and not exports[RES]:check(list) then release(list) end
    end
end)

AddEventHandler('cs-discordbonus:checked', function(results)
    if GetInvokingResource() ~= nil and GetInvokingResource() ~= RES then return end
    for _, r in ipairs(results or {}) do
        local src = tonumber(r.src)
        local cid = src and due[src]
        if cid then
            due[src] = nil
            local Player = QBCore.Functions.GetPlayer(src)
            if not r.failed and Player and Player.PlayerData.citizenid == cid then
                played[cid] = 0
                local total, parts = 0, {}
                if r.tag then total = total + Config.TagBonus parts[#parts + 1] = T.tag:format(Config.TagText) end
                if r.status then total = total + Config.StatusBonus parts[#parts + 1] = T.status end
                local discord = GetPlayerIdentifierByType(src, 'discord')
                if discord and paidAt[discord] and os.time() - paidAt[discord] < Config.PaydayMinutes * 60 - 90 then total = 0 end
                if total > 0 then
                    if discord then paidAt[discord] = os.time() end
                    Player.Functions.AddMoney(Config.Account, total, 'discord-bonus')
                    CsLog('Discord bonus', src, { { 'Amount', total }, { 'Reason', table.concat(parts, ' + ') } }, 3066993)
                    TriggerClientEvent('cs-discordbonus:notify', src, T.paid:format(total, table.concat(parts, ' + ')), 'success')
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    due[source] = nil
end)
