fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'cold-api'
description 'Discord roles -> ACE permissions and a Discord API for other resources. Requires coldcore.'
author 'coldcore'
version '1.0.0'

dependencies {
    'coldcore'
}

provide 'Badger_Discord_API'

server_scripts {
    'config.lua',
    'server.lua'
}
