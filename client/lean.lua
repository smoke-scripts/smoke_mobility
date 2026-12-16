local config = require 'config'.lean
local utils = require 'client.utils'

local FIRST_PERSON = 4
local CAM_BLOCKERS = 83 -- world | vehicles | objects | glass
local START_GRACE = 350 -- ms a fresh clip gets to show up before it counts as interrupted

local Lean = {}

local dir = 0 -- -1 left, 1 right
local playing, playingDict -- clip on the local ped
local startedAt = 0
local cam
local amount, back = 0.0, 0.0

for side, key in pairs({ [-1] = 'Q', [1] = 'E' }) do
  local name = side == -1 and 'left' or 'right'

  lib.addKeybind({
    name = 'lean_' .. name,
    description = 'Lean ' .. name .. ' (while aiming)',
    defaultKey = key,
    onPressed = function() dir = side end,
    onReleased = function()
      if dir == side then dir = 0 end
    end,
  })
end

---Returns the held lean direction: -1 left, 0 none, 1 right.
function Lean.direction()
  return dir
end

---Returns the lean clip for a weapon's family on one side.
---@param weapon number
---@param side number -1 left, 1 right
local function clipFor(weapon, side)
  return config.anims[side][GetWeapontypeGroup(weapon) == `GROUP_PISTOL` and 'pistol' or 'rifle']
end

---Returns the clip phase (0..1) matching the camera pitch, so the pose follows the aim up and down.
local function pitchPhase()
  local min, max = config.pitch[1], config.pitch[2]

  return math.clamp((GetGameplayCamRot(2).x - min) / (max - min), 0.0, 0.999)
end

---Plays a lean clip with its phase owned by the script.
---@param ped number
---@param dict string
---@param clip string
---@param phase number 0..1
local function playOn(ped, dict, clip, phase)
  lib.playAnim(ped, dict, clip, config.blend, -config.blend, -1, config.flags, phase, true, 512)
end

---Stops every lean clip on a ped.
---@param ped number
local function stopAll(ped)
  for _, anim in pairs(config.anims) do
    StopAnimTask(ped, anim.dict, anim.pistol, config.blend)
    StopAnimTask(ped, anim.dict, anim.rifle, config.blend)
  end
end

---Plays, replays or stops the local lean clip and scrubs it to the camera pitch.
---@param side number -1 left, 0 none, 1 right
---@param weapon? number required when side is not 0
function Lean.setAnim(side, weapon)
  local ped = cache.ped
  local clip = side ~= 0 and clipFor(weapon, side) or nil
  local dict = clip and config.anims[side].dict
  local now = GetGameTimer()

  if clip and clip == playing and now - startedAt > START_GRACE and not IsEntityPlayingAnim(ped, dict, clip, 3) then
    playing = nil
  end

  if clip ~= playing then
    if playing then StopAnimTask(ped, playingDict, playing, config.blend) end

    playing, playingDict, startedAt = clip, dict, now

    if clip then playOn(ped, dict, clip, pitchPhase()) end

    TriggerServerEvent('smoke_mobility:lean', side, clip)
  end

  if not clip then return end

  SetEntityAnimSpeed(ped, dict, clip, 0.0)
  SetEntityAnimCurrentTime(ped, dict, clip, pitchPhase())
end

---Mirrors other players' server-owned 'lean' state bag on their peds, held at mid pitch.
---@param bagName string
---@param value? { side: number, clip?: string }
AddStateBagChangeHandler('lean', nil, function(bagName, _, value)
  local player = GetPlayerFromStateBagName(bagName)
  if not player or player == 0 or player == cache.playerId or type(value) ~= 'table' then return end

  local ped = GetPlayerPed(player)
  if ped == 0 then return end

  stopAll(ped)

  if value.clip then playOn(ped, config.anims[value.side].dict, value.clip, 0.5) end
end)

---Returns whether the lean camera is rendering.
function Lean.camActive()
  return cam ~= nil
end

---Destroys the lean camera and hands rendering back to the gameplay camera.
local function stopCam()
  if cam then
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(cam, false)
  end

  cam, amount, back = nil, 0.0, 0.0
end

---Pulls a point back toward its origin, off the first wall between them.
---@param from vector3
---@param to vector3
local function clampToWall(from, to)
  local delta = to - from
  local length = #delta
  if length < 0.001 then return to end

  local hit, pos = utils.ray(from, to, cache.ped, CAM_BLOCKERS)
  if not hit then return to end

  return from + delta * (math.max(0.0, #(pos - from) - config.wallMargin) / length)
end

---Eases the third-person camera sideways for the lean; it drives aiming so the crosshair and shots follow it.
---First person has no camera: the lean clip already moves the head bone the view rides on.
---@param side number -1 left, 0 none, 1 right
function Lean.updateCam(side)
  if GetFollowPedCamViewMode() == FIRST_PERSON then return stopCam() end

  local goal, goalBack = config.offset[side] or 0.0, config.back[side] or 0.0
  local ease = 1.0 - math.exp(-config.blendSpeed * math.min(GetFrameTime(), 0.1))

  amount += (goal - amount) * ease
  back += (goalBack - back) * ease

  if side == 0 and math.abs(amount) < 0.003 and math.abs(back) < 0.003 then return stopCam() end

  if not cam then
    cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamAffectsAiming(cam, true)
    SetCamNearClip(cam, config.nearClip)
    RenderScriptCams(true, false, 0, true, false)
  end

  local base, rot = GetGameplayCamCoord(), GetGameplayCamRot(2)
  local yaw = math.rad(rot.z)
  local c, s = math.cos(yaw), math.sin(yaw)
  local rise = config.height * math.min(1.0, math.max(math.abs(amount), math.abs(back)) / 0.18)
  local desired = base + vector3(c * amount + s * back, s * amount - c * back, rise)
  local head = GetPedBoneCoords(cache.ped, utils.SKEL_HEAD, 0.0, 0.0, 0.0)
  local pos = clampToWall(head, clampToWall(base, desired))

  SetCamCoord(cam, pos.x, pos.y, pos.z)
  SetCamRot(cam, rot.x, rot.y, rot.z, 2)
  SetCamFov(cam, GetGameplayCamFov())
end

---Hands the camera back and clears the lean pose when this resource stops.
---@param name string stopped resource
AddEventHandler('onResourceStop', function(name)
  if name ~= cache.resource then return end

  stopCam()
  stopAll(cache.ped)
end)

return Lean
