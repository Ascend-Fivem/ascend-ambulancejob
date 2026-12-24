fx_version 'cerulean'
game 'gta5'
lua54 'yes'
author 'Sanyo'
description 'Player health, death, and wounding system with ems job'
version '1.0.0'

shared_scripts {
	'@ascend-base/bridge/qb/names.lua', -- keep first
	'@ascend-base/shared/locale.lua',
	'locales/en.lua',
	'locales/*.lua',
	'config.lua'
}

client_scripts {
	'client/main.lua',
	'client/wounding.lua',
	'client/laststand.lua',
	'client/job.lua',
	'client/dead.lua',
	'client/medal.lua',
	'@PolyZone/client.lua',
	'@PolyZone/BoxZone.lua',
	'@PolyZone/ComboZone.lua'
}

ui_page 'html/medal.html'

files {
	'html/medal.html',
	'html/medal.js'
}

server_scripts {
	'@oxmysql/lib/MySQL.lua',
	'server/main.lua'
}

provide 'qb-ambulancejob'
