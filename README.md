# CS Discord Bonus

Free payday bonus for players who support your Discord server. By Crocodile Scripts (byCrocodile). QBCore now, all frameworks coming soon.

Every `Config.PaydayMinutes` of play time a player is checked once and paid on top of their normal salary if they:

- wear your **Discord server tag** next to their name (`Config.TagBonus`), and/or
- have a **custom Discord status** that contains your invite (`Config.StatusBonus`).

## Why it is light

- Nothing runs on the client.
- Discord is asked only for players who are due, in one batch, never every second.
- One Discord account gets one bonus, even with two game clients open.
- The tag must belong to YOUR server (checked by server id), not just have the same letters.
- Turn a bonus to 0 in the config and its part is switched off (status off = no gateway connection at all).
- The bot never answers commands and has no permissions beyond reading the server.

## Install

1. Put `cs-discordbonus` in your resources and add `ensure cs-discordbonus` to server.cfg (needs `qb-core`, FiveM artifact with Node 22).
2. Create a Discord bot in the Developer Portal. Enable **Server Members Intent** and **Presence Intent** (needed only for the status bonus), invite it to your server.
3. Put the bot token and your server id in `server.cfg` (never sent to players):
```
set cs_discord_token "YOUR_BOT_TOKEN"
set cs_discord_guild "YOUR_DISCORD_SERVER_ID"
```
   One bot for all CS scripts that need Discord. If a script has its own line (for example `cs_discordbonus_token`) that one wins. Then restart the whole server once.
4. Edit `config.lua` (tag text, status text, amounts, language `en` or `ro`).
5. Notifications: `Config.Notify.system` picks your notification script (auto, qb-core, ox_lib, okokNotify, mythic_notify or custom).
6. Optional: put a Discord webhook in `config_logs.lua` for a log of every payment.

Players need Discord open when they start FiveM so the account is linked.

## Licence

CC BY-NC 4.0: free to use and modify, keep the credit, not for sale.

## Credit

By Crocodile Scripts (byCrocodile) - https://cs-script-s.tebex.store
