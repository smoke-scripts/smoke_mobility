local config = require 'config'.barrel
local utils = require 'client.utils'

local COVER = 83 -- world | vehicles | objects | glass
local ALL = 511
local SKEL_SPINE3 = 24818
local INPUT_ATTACK = 24
local INPUT_ATTACK2 = 257
local MUZZLE_FALLBACK = 0.4 -- metres forward of the weapon origin when a model has no gun_muzzle bone

local Barrel = {}

local barrelGroups = { -- shotguns and projectile weapons keep native firing
  [`GROUP_PISTOL`] = true,
  [`GROUP_SMG`] = true,
  [`GROUP_RIFLE`] = true,
  [`GROUP_MG`] = true,
  [`GROUP_SNIPER`] = true,
}

local zeroed = false

---Draws the blocked mark at a world position.
---@param pos vector3
local function drawMark(pos)
  local onScreen, x, y = World3dToScreen2d(pos.x, pos.y, pos.z)
  if not onScreen then return end

  SetTextScale(0.3, 0.3)
  SetTextFont(0)
  SetTextColour(255, 255, 255, 255)
  SetTextDropshadow(0, 0, 0, 0, 255)
  SetTextDropShadow()
  SetTextOutline()
  SetTextCentre(true)
  BeginTextCommandDisplayText('STRING')
  AddTextComponentSubstringPlayerName(config.mark)
  EndTextCommandDisplayText(x, y)
end

---Returns where the barrel is blocked, or nil when the shot is clear: the aim point is beside or behind
---the muzzle, the chest-to-muzzle line crosses cover, or the muzzle path hits something other than the
---aim point or a ped within obstructionDistance.
---@param ped number
---@param muzzle vector3
---@param target vector3 point under the crosshair
---@param camDir vector3 camera forward
local function blockedAt(ped, muzzle, target, camDir)
  local toTarget = target - muzzle
  local dir = utils.normalize(toTarget)

  if utils.dot(dir, camDir) < 0.1 then return muzzle end

  local chest = GetPedBoneCoords(ped, SKEL_SPINE3, 0.0, 0.0, 0.0)
  local bodyHit, bodyPos = utils.ray(chest, muzzle, ped, COVER)
  if bodyHit and #(bodyPos - muzzle) > 0.015 then return bodyPos end

  local barrelEnd = muzzle + dir * math.min(#toTarget, config.obstructionDistance)
  local hit, pos, _, entity = utils.ray(muzzle, barrelEnd, ped, ALL)
  if not hit or #(pos - target) <= config.hitTolerance then return end
  if entity ~= 0 and IsEntityAPed(entity) then return end

  return pos
end

---Blocks firing while the barrel is obstructed; otherwise zeroes the native bullet and mirrors each
---native shot with a real bullet from the muzzle to the point under the crosshair.
---@param ped number
---@param weapon number
function Barrel.update(ped, weapon)
  if not barrelGroups[GetWeapontypeGroup(weapon)] then return Barrel.reset() end

  local weaponEntity = GetCurrentPedWeaponEntityIndex(ped, 0)
  if weaponEntity == 0 then return end

  local bone = GetEntityBoneIndexByName(weaponEntity, 'gun_muzzle')
  local muzzle = bone ~= -1 and GetWorldPositionOfEntityBone(weaponEntity, bone)
    or GetOffsetFromEntityInWorldCoords(weaponEntity, MUZZLE_FALLBACK, 0.0, 0.0)

  local camPos = GetFinalRenderedCamCoord()
  local camDir = utils.rotToDir(GetFinalRenderedCamRot(2))
  local far = camPos + camDir * config.maxDistance
  local aimHit, aimPos = utils.ray(camPos, far, ped, ALL)
  local target = aimHit and aimPos or far
  local blocked = blockedAt(ped, muzzle, target, camDir)

  if blocked then
    DisablePlayerFiring(cache.playerId, true)
    DisableControlAction(0, INPUT_ATTACK, true)
    DisableControlAction(0, INPUT_ATTACK2, true)
    drawMark(blocked)
    return
  end

  if not zeroed then
    SetPlayerWeaponDamageModifier(cache.playerId, 0.0)
    zeroed = true
  end

  if not IsPedShooting(ped) then return end

  local hitPoint = target + utils.normalize(target - muzzle) * 0.5

  ShootSingleBulletBetweenCoords(muzzle.x, muzzle.y, muzzle.z, hitPoint.x, hitPoint.y, hitPoint.z,
    math.floor(GetWeaponDamage(weapon, 0)), true, weapon, ped, false, false, -1.0)
end

---Gives the native bullet its damage back.
function Barrel.reset()
  if not zeroed then return end

  SetPlayerWeaponDamageModifier(cache.playerId, 1.0)
  zeroed = false
end

---Restores weapon damage when this resource stops.
---@param name string stopped resource
AddEventHandler('onResourceStop', function(name)
  if name == cache.resource then Barrel.reset() end
end)

return Barrel
