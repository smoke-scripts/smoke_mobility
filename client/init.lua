local lean = require 'client.lean'
local barrel = require 'client.barrel'
local utils = require 'client.utils'

require 'client.crouch'
require 'client.prone'
require 'client.ledge'

local INPUT_COVER = 44 -- Q would otherwise snap into cover
local HUD_RETICLE = 14 -- hidden by the game while a scripted camera renders

---Aim loop: drives lean and barrel every frame while free-aiming, idles otherwise.
CreateThread(function()
  while true do
    local ped, weapon = cache.ped, cache.weapon
    local aiming = weapon and not cache.vehicle and IsPedArmed(ped, 4) and IsPlayerFreeAiming(cache.playerId)
      and not utils.isDead(ped)

    if aiming then
      DisableControlAction(0, INPUT_COVER, true)

      local canLean = GetWeapontypeGroup(weapon) ~= `GROUP_SNIPER` and not IsPedReloading(ped)
      local dir = canLean and lean.direction() or 0

      lean.setAnim(dir, weapon)
      lean.updateCam(dir)
      barrel.update(ped, weapon)

      if lean.camActive() then ShowHudComponentThisFrame(HUD_RETICLE) end

      Wait(0)
    else
      barrel.reset()
      lean.setAnim(0)

      if lean.camActive() then
        lean.updateCam(0)
        Wait(0)
      else
        Wait(100)
      end
    end
  end
end)
