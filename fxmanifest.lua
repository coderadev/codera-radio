fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'codera-radio'
author 'Codera'
description 'Codera handheld radio'
version '1.0.0'

provide 'radio'

dependencies { 'ox_lib', 'pma-voice' }

shared_scripts { '@ox_lib/init.lua', 'codera-bridge.lua', 'codera-config.lua' }
client_script 'codera-client/codera-client.lua'
server_script 'codera-server/codera-server.lua'

ui_page 'codera-web/codera-index.html'
files { 'codera-web/*' }
