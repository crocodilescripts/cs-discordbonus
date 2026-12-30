-- CS Discord Bonus by Crocodile Scripts (byCrocodile) - https://cs-script-s.tebex.store
-- Free to use and modify (CC BY-NC 4.0, see LICENSE). Keep this credit. Not for sale.
fx_version 'cerulean'                                   -- FiveM manifest version
game 'gta5'                                             -- GTA V only
lua54 'yes'                                             -- Lua 5.4
node_version '22'                                       -- the Discord part runs on Node 22

author 'byCrocodile'                                    -- author
license 'CC-BY-NC-4.0'
description 'Payday bonus for the Discord server tag and a Discord custom status'
version '1.1.4'                                         -- script version

shared_script 'config.lua'
client_scripts { 'client/pulse.lua', 'client/client.lua' }
server_scripts {
    'config_logs.lua',
    's_logs.lua', '@oxmysql/lib/MySQL.lua', 'config_logs_text.lua', 's_trace.lua',
    'server/discord.js',
    'server/pulse.lua',
    'server/payday.lua',
}

dependency 'qb-core'                                    -- QBCore now, other frameworks coming soon
