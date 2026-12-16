fx_version 'cerulean'
game 'gta5'
lua54 'yes'
use_experimental_fxv2_oal 'yes'

name 'smoke_mobility'
author 'smoke-scripts'
version '1.0.0'
description 'Crouch, prone, lean, barrel-origin bullets and ledge grab'

dependency 'ox_lib'
shared_script '@ox_lib/init.lua'
ox_lib 'math'
client_script 'client/init.lua'
server_script 'server.lua'

files {
  'config.lua',
  'client/utils.lua',
  'client/crouch.lua',
  'client/prone.lua',
  'client/lean.lua',
  'client/barrel.lua',
  'client/ledge.lua',
}

escrow_ignore {
  'config.lua',
  'server.lua',
  'client/*.lua',
  'stream/*.ycd',
}
