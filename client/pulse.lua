local NAME = GetCurrentResourceName()

CreateThread(function()
    while true do
        Wait(1000)
        if math.random() < 1000 / (GlobalState[NAME .. ':gap'] or 1000) then TriggerServerEvent(NAME .. ':pulse') end
    end
end)
