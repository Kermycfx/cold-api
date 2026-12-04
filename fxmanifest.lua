fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'cold-api'
description 'Discord roles to ACE permissions and a Discord API for other resources. Works on its own or with coldcore.'
author 'discord.gg/coldscripts'
version '1.1.0'

provide 'Badger_Discord_API'

server_scripts {
    'config.lua',
    'backend.lua',
    'engine.lua'
}
