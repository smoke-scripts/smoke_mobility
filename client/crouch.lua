local capsule = require 'config'.crouch.capsule
local prone = require 'client.prone'
local utils = require 'client.utils'

local INPUT_DUCK = 36 -- Ctrl toggles native stealth, which takes over the motion state and its collision
local IDLE_WAIT = 50 -- ms; short so the capsule is live right after the toggle

---Applies or clears the crouched movement clipsets on the local ped.
---@param crouched boolean
local function applyClipset(crouched)
  local ped = cache.ped

  if not crouched then
    ResetPedMovementClipset(ped, 1.0)
    ResetPedWeaponMovementClipset(ped)
    ResetPedStrafeClipset(ped)
    SetPedStealthMovement(ped, false, 'DEFAULT_ACTION')
    return
  end

  lib.requestAnimSet('move_Ped_crouched')
  SetPedMovementClipset(ped, 'move_Ped_crouched', 1.0)
  SetPedStrafeClipset(ped, 'move_Ped_crouched_strafing')
  RemoveAnimSet('move_Ped_crouched')
end

---Follows local changes to the 'crouch' state bag.
---@param value boolean
---@param replicated boolean
AddStateBagChangeHandler('crouch', ('player:%s'):format(cache.serverId), function(_, _, value, _, replicated)
  if replicated then return end

  applyClipset(value)
end)

---Reapplies the clipset to a fresh ped after respawn or model change; the state survives, the clipset does not.
lib.onCache('ped', function()
  if LocalPlayer.state.crouch then applyClipset(true) end
end)

---Crouch loop: keeps the crouch capsule and blocks native stealth while crouched, uncrouches on death.
CreateThread(function()
  while true do
    if LocalPlayer.state.crouch and not cache.vehicle then
      local ped = cache.ped

      if utils.isDead(ped) then
        LocalPlayer.state:set('crouch', false, false)
      end

      DisableControlAction(0, INPUT_DUCK, true)
      SetPedStealthMovement(ped, false, 'DEFAULT_ACTION')
      SetPedCapsule(ped, capsule)
      Wait(0)
    else
      Wait(IDLE_WAIT)
    end
  end
end)

lib.addKeybind({
  name = 'crouch',
  description = 'Crouch',
  defaultKey = 'K',

  onReleased = function()
    if cache.vehicle or prone.active() or utils.isDead(cache.ped) then return end

    LocalPlayer.state:set('crouch', not LocalPlayer.state.crouch, false)
  end
})
