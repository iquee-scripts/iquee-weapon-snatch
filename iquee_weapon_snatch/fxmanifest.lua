fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'iquee_weapon_snatch'
author 'iQuee Store'
description 'Snatch the weapon out of another player\'s hands, with synced two-person animations'
version '1.0.1'

dependency '/onesync'

shared_scripts { 'config.lua', 'locale.lua', 'shared/data.lua', 'shared/main.lua' }
client_scripts { 'client/inventory.lua', 'client/main.lua', 'client/target.lua' }
server_scripts { 'config_server.lua', 'server/inventory.lua', 'server/main.lua' }

ui_page 'html/index.html'
files { 'html/index.html' }
