local config = require 'config'.ledge
local utils = require 'client.utils'

local INPUT_JUMP = 22
local PROBE_ANGLES = { 0.0, -45.0, 45.0, -90.0, 90.0, -135.0, 135.0, 180.0 } -- dead ahead first, then around the ped
local PROBE_STEPS = { 0.0, 0.45, 0.9 } -- low to high, so a ledge below head height is caught as the ped drops past it

---Returns whether a ledge top sits inside the grab window relative to the head.
---@param topZ number
---@param headZ number
local function inWindow(topZ, headZ)
  local d = topZ - headZ

  return d >= config.minReach and d <= config.maxReach
end

---Returns the ped's horizontal forward, renormalised since a falling ped is pitched.
---@param ped number
local function flatForward(ped)
  local forward = GetEntityForwardVector(ped)
  local flat = utils.normalize(vector3(forward.x, forward.y, 0.0))
  if #flat > 0 then return flat end

  local heading = math.rad(GetEntityHeading(ped))

  return vector3(-math.sin(heading), math.cos(heading), 0.0)
end

---Sweeps probes around the ped and returns the first vertical wall hit, its normal, and whether it was off-axis.
---@param ped number
---@param head vector3 head bone position
local function findWall(ped, head)
  local forward = flatForward(ped)

  for _, angle in ipairs(PROBE_ANGLES) do
    local rad = math.rad(angle)
    local c, s = math.cos(rad), math.sin(rad)
    local dir = vector3(forward.x * c - forward.y * s, forward.x * s + forward.y * c, 0.0)

    for _, step in ipairs(PROBE_STEPS) do
      local from = vector3(head.x, head.y, head.z + config.minReach - 0.1 + step)
      local hit, wall, normal = utils.ray(from, from + dir * config.reach, ped, utils.WORLD_AND_OBJECTS)

      if hit and math.abs(normal.z) <= 0.3 then return wall, normal, angle ~= 0.0 end
    end
  end
end

---Returns a grabbable ledge (wall point, inward direction, top point, needs turn) or nothing.
---The top probe starts above max reach, so a wall taller than the window starts inside geometry and misses.
---@param ped number
local function findLedge(ped)
  local head = GetPedBoneCoords(ped, utils.SKEL_HEAD, 0.0, 0.0, 0.0)
  local wall, normal, turn = findWall(ped, head)
  if not wall then return end

  local inward = utils.normalize(vector3(-normal.x, -normal.y, 0.0))
  local probe = wall + inward * 0.3
  local topHit, top, topNormal = utils.ray(
    vector3(probe.x, probe.y, head.z + config.maxReach + 0.3),
    vector3(probe.x, probe.y, head.z + config.minReach - 0.3),
    ped,
    utils.WORLD_AND_OBJECTS
  )
  if not topHit or topNormal.z < 0.7 or not inWindow(top.z, head.z) then return end

  if utils.ray(top + vector3(0.0, 0.0, 0.1), top + vector3(0.0, 0.0, 1.8), ped, utils.WORLD_AND_OBJECTS) then return end

  return wall, inward, top, turn
end

---Pushes the ped into the wall and starts the engine climb; if it does not start within climbStart,
---hangs the ped on the ledge and pulls it up. Taking damage while hanging drops it into ragdoll.
---@param ped number
---@param wall vector3 wall hit point
---@param inward vector3 horizontal direction into the wall
---@param top vector3 ledge top point
---@param turn boolean the ledge is beside or behind the ped and it must face the wall first
local function grab(ped, wall, inward, top, turn)
  if turn then SetEntityHeading(ped, GetHeadingFromVector_2d(inward.x, inward.y)) end

  SetEntityVelocity(ped, inward.x * config.pushSpeed, inward.y * config.pushSpeed, config.pushUp)
  TaskClimb(ped, false)

  local timeout = GetGameTimer() + config.climbStart

  while GetGameTimer() < timeout do
    if IsPedClimbing(ped) then return end

    Wait(0)
  end

  local health = GetEntityHealth(ped)
  local hang = vector3(wall.x, wall.y, top.z - config.hangDrop) - inward * 0.35

  ClearPedTasksImmediately(ped)
  SetEntityCoordsNoOffset(ped, hang.x, hang.y, hang.z, false, false, false)
  SetEntityHeading(ped, GetHeadingFromVector_2d(inward.x, inward.y))
  FreezeEntityPosition(ped, true)

  lib.playAnim(ped, 'move_climb', 'clamberpose_fall', 8.0, -8.0, -1, 2)

  local release = GetGameTimer() + config.hangTime

  while GetGameTimer() < release do
    if GetEntityHealth(ped) < health then
      FreezeEntityPosition(ped, false)
      SetPedToRagdoll(ped, 1000, 1000, 0, false, false, false)

      return
    end

    Wait(0)
  end

  local stand = top + inward * 0.4

  FreezeEntityPosition(ped, false)
  SetEntityCoords(ped, stand.x, stand.y, stand.z, false, false, false, false)
  lib.playAnim(ped, 'move_climb', 'standclimbup_exit', 8.0, -8.0, -1, 0)
end

---Ledge loop: holding Jump while airborne near a ledge grabs it.
CreateThread(function()
  local nextGrab = 0

  while true do
    local ped = cache.ped
    local airborne = not cache.vehicle and (IsPedJumping(ped) or IsPedFalling(ped) or IsEntityInAir(ped))
      and not IsPedRagdoll(ped) and not IsPedInParachuteFreeFall(ped) and not utils.isDead(ped)
      and not IsPedSwimming(ped) and not IsPedClimbing(ped) and not IsPedVaulting(ped) and not IsPedCuffed(ped)

    if airborne then
      if IsControlPressed(0, INPUT_JUMP) and GetGameTimer() >= nextGrab then
        local wall, inward, top, turn = findLedge(ped)

        if wall then
          grab(ped, wall, inward, top, turn)
          nextGrab = GetGameTimer() + config.cooldown
        end
      end

      Wait(0)
    else
      Wait(100)
    end
  end
end)
