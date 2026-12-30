fx_version 'cerulean'
game 'gta6'
lua54 'yes'

name 'ascend-ambulancejob'
author 'Sanyo'
description 'EMS job, death, last stand and injuries for ascend-base on ZexM'
version '2.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@ascend-base/shared/locale.lua',
    'locales/en.lua', -- keep first: the other languages fall back on it
    'locales/*.lua',
    'config.lua',
    'shared/points.lua'
}

client_scripts {
    'client/main.lua', -- keep first: it makes the Ems table the other files use
    'client/injuries.lua',
    'client/items.lua',
    'client/medal.lua',
    'client/dead.lua',
    'client/bed.lua',
    'client/care.lua',
    'client/vehicles.lua',
    'client/hospitals.lua',
    'client/setup.lua'
}

server_scripts {
    'server/main.lua', -- keep first: it makes the Ems table the other files use
    'server/hospitals.lua',
    'server/injuries.lua',
    'server/beds.lua',
    'server/dead.lua',
    'server/care.lua',
    'server/vehicles.lua',
    'server/commands.lua'
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/styles.css',
    'html/app.js'
}

dependencies {
    'ascend-base',
    'ox_lib',
    'ox_target',
    'ox_inventory'
}
