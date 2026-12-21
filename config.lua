Config = {}

-- DISCORD BOT (put these two lines in server.cfg, then restart the whole server; they are never sent to players):
--   set cs_discord_token "YOUR_BOT_TOKEN"
--   set cs_discord_guild "YOUR_DISCORD_SERVER_ID"
-- In the Discord Developer Portal enable "Server Members Intent" and "Presence Intent" for the bot and invite it to your server.
-- Other CS scripts that use Discord read the same two lines.

Config.Locale = 'en'                                    -- 'en' or 'ro'

Config.Notify = {
    system = 'auto',                                    -- 'auto' (okokNotify if started, else qb-core), 'qb-core', 'ox_lib', 'okokNotify', 'mythic_notify' or 'custom'
    custom = function(text, kind)                       -- only for 'custom' (client). kind: 'success', 'error' or 'primary'
    end,
}

Config.PaydayMinutes = 30                               -- bonus paid after this many minutes of play time
Config.Account = 'cash'                                 -- account that receives the bonus: 'cash' or 'bank'

Config.TagBonus = 3500                                  -- bonus for wearing your Discord server tag (0 = off)
Config.TagText = 'CROC'                                  -- the server tag text (the 2-4 letters shown next to the name)

Config.StatusBonus = 3500                               -- bonus for a custom Discord status containing the invite (0 = off, also turns the gateway off)
Config.StatusTexts = { 'cs-script-s.tebex.store' }         -- any of these inside the status counts (case does not matter)

Config.Text = {
    en = {
        paid = 'Discord bonus: +$%s (%s)',
        tag = 'server tag %s',
        status = 'Discord status',
    },
    ro = {
        paid = 'Bonus Discord: +$%s (%s)',
        tag = 'tag-ul %s',
        status = 'status Discord',
    },
}
