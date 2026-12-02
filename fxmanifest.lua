fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'cold-api'
description 'Discord roles -> ACE permissions and a Discord API for other resources. Requires coldcore.'
author 'coldcore'
version '1.0.0'

-- cold-api uses coldcore's Discord bot and role cache, so coldcore must start first.
dependencies {
    'coldcore'
}

-- Lets resources written for Badger's Discord API call exports['Badger_Discord_API']:... and
-- satisfy their `dependency 'Badger_Discord_API'` without changes.
provide 'Badger_Discord_API'

server_scripts {
    'config.lua',
    'server.lua'
}
