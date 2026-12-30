local NAME = GetCurrentResourceName()
local every, later, last = {}, {}, 0

local function run(job)
    job.busy = true
    local ok, err = pcall(job.fn)
    job.busy = false
    if not ok then print(('^1[%s] %s^7'):format(NAME, err)) end
end

function Every(ms, fn)
    every[#every + 1] = { ms = ms, at = GetGameTimer() + ms, fn = fn }
end

function Later(ms, fn)
    later[#later + 1] = { at = GetGameTimer() + ms, fn = fn }
end

local function pulse()
    local now = GetGameTimer()
    if now - last < 200 then return end
    last = now
    local due = {}
    for i = #later, 1, -1 do
        if now >= later[i].at then
            table.insert(due, 1, table.remove(later, i))
        end
    end
    for _, job in ipairs(every) do
        if not job.busy and now >= job.at then
            job.at = now + job.ms
            due[#due + 1] = job
        end
    end
    for _, job in ipairs(due) do run(job) end
end

local function pace(left)
    GlobalState[NAME .. ':gap'] = math.max(1000, math.min(60000, (#GetPlayers() - left) * 500))
end

RegisterNetEvent(NAME .. ':pulse', pulse)
AddEventHandler('playerJoining', function() pace(0) end)
AddEventHandler('playerDropped', function()
    pace(1)
    pulse()
end)
AddEventHandler('onResourceStart', function(res)
    if res == NAME then pace(0) end
end)
