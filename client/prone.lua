local config = require 'config'.prone
local utils = require 'client.utils'

local INPUT_SPRINT = 21
local INPUT_JUMP = 22
local INPUT_MOVE_UP = 32
local INPUT_MOVE_DOWN = 33
local INPUT_MOVE_LEFT = 34
local INPUT_MOVE_RIGHT = 35
local FLAG_BLOCK_WEAPON_SWITCHING = 48

local Prone = {}

local prone = false    -- laying down, still or moving
local crawling = false -- a crawl step is playing
local busy = false     -- transition in progress, input ignored
local side = 'front'   -- body side on the ground: 'front' or 'back'

---Returns whether the ped can lie down or crawl.
---@param ped number
local function canCrawl(ped)
  return IsPedOnFoot(ped) and not (IsPedJumping(ped) or IsPedFalling(ped) or IsPedInjured(ped)
    or IsPedInMeleeCombat(ped) or IsPedRagdoll(ped) or utils.isDead(ped))
end

---Turns a ped in one-degree steps spread over a duration.
---@param ped number
---@param degrees number
---@param ms number
local function turn(ped, degrees, ms)
  local steps = math.floor(math.abs(degrees))
  local step = degrees / steps
  local delay = math.floor(ms / steps)

  for _ = 1, steps do
    Wait(delay)
    SetEntityHeading(ped, GetEntityHeading(ped) + step)
  end
end

---Holds the ped in the still crawl pose for the current side.
---@param ped number
---@param heading? number
---@param blendIn? number
local function playIdle(ped, heading, blendIn)
  local pos = GetEntityCoords(ped)

  TaskPlayAnimAdvanced(ped, 'move_crawl', ('on%s_fwd'):format(side), pos.x, pos.y, pos.z, 0.0, 0.0, heading or GetEntityHeading(ped), blendIn or 2.0, 2.0, -1, 2, 1.0, false, false)
end

---Plays one crawl step and marks crawling until it ends.
---@param ped number
---@param direction 'fwd'|'bwd'
local function crawl(ped, direction)
  crawling = true
  TaskPlayAnim(ped, 'move_crawl', ('on%s_%s'):format(side, direction), 8.0, -8.0, -1, 2, 0.0, false, false, false)

  SetTimeout(config.crawlTime[side][direction], function()
    crawling = false
  end)
end

---Rolls the ped between front and back.
---@param ped number
local function flip(ped)
  busy = true
  local heading = GetEntityHeading(ped)

  if side == 'front' then
    side = 'back'
    lib.playAnim(ped, 'get_up@directional_sweep@combat@pistol@front', 'front_to_prone', 2.0, 2.0)
    turn(ped, -18.0, 3600)
  else
    side = 'front'
    lib.playAnim(ped, 'move_crawlprone2crawlfront', 'back', 2.0, 2.0)
    turn(ped, 12.0, 1700)
  end

  playIdle(ped, heading + 180.0)
  Wait(400)
  busy = false
end

---Turns the ped in place while lying still.
---@param ped number
---@param dir number -1 left, 1 right
local function pivot(ped, dir)
  local step = config.pivot[dir]
  busy = true

  if side == 'front' then
    local pos = GetEntityCoords(ped)

    TaskPlayAnimAdvanced(ped, 'move_crawlprone2crawlfront', step.clip, pos.x, pos.y, pos.z, 0.0, 0.0, GetEntityHeading(ped), 2.0, 2.0, -1, 2, 0.1, false, false)
    turn(ped, step.front, 300)
    Wait(700)
  else
    lib.playAnim(ped, ('get_up@directional_sweep@combat@pistol@%s'):format(step.clip), step.clip .. '_to_prone', 2.0, 2.0)
    turn(ped, step.back, 400)
    playIdle(ped)
    Wait(600)
  end

  busy = false
end

---Stands the ped up; a dead or downed ped is left alone so the framework's downed anim keeps playing.
---@param ped number
local function getUp(ped)
  busy = true

  if utils.isDead(ped) then return end

  if canCrawl(ped) and not IsEntityInWater(ped) then
    local getUpClip = config.getUp[side]

    lib.requestAnimDict(getUpClip.dict)
    TaskPlayAnim(ped, getUpClip.dict, getUpClip.clip, 8.0, 8.0, -1, 0, 0.0, false, false, false)
    Wait(math.floor(GetAnimDuration(getUpClip.dict, getUpClip.clip) * 1000 * getUpClip.portion))
    StopAnimTask(ped, getUpClip.dict, getUpClip.clip, 1.0)
    RemoveAnimDict(getUpClip.dict)
  else
    ClearPedTasks(ped)
  end
end

---Prone loop: reads crawl, pivot and flip input until the ped stands up, then cleans up.
local function crawlLoop()
  Wait(400)

  while prone do
    local ped = cache.ped

    if not canCrawl(ped) or IsEntityInWater(ped) then
      prone = false
      break
    end

    local forward, backwards = IsControlPressed(0, INPUT_MOVE_UP), IsControlPressed(0, INPUT_MOVE_DOWN)

    if not crawling and not busy then
      if forward then
        crawl(ped, 'fwd')
      elseif backwards then
        crawl(ped, 'bwd')
      end
    end

    local dir = IsControlPressed(0, INPUT_MOVE_LEFT) and -1 or IsControlPressed(0, INPUT_MOVE_RIGHT) and 1 or 0

    if dir ~= 0 and not busy then
      if crawling then
        local diff = dir == -1 and (forward and 1.0 or -1.0) or (backwards and 1.0 or -1.0)

        SetEntityHeading(ped, GetEntityHeading(ped) + diff)
      else
        pivot(ped, dir)
      end
    end

    if not crawling and not busy and IsControlPressed(0, INPUT_JUMP) then
      flip(ped)
    end

    Wait(0)
  end

  getUp(cache.ped)

  crawling = false
  busy = false
  side = 'front'
  SetPedConfigFlag(cache.ped, FLAG_BLOCK_WEAPON_SWITCHING, false)
  RemoveAnimDict('move_crawl')
  RemoveAnimDict('move_crawlprone2crawlfront')
end

---Lies the ped down and starts the prone loop.
---@param leaped? boolean the slide already put the ped on the ground, skip the lie-down intro
local function goProne(leaped)
  local ped = cache.ped

  if busy or prone or cache.vehicle or IsPauseMenuActive() or not canCrawl(ped) then return end

  busy, prone = true, true
  LocalPlayer.state:set('crouch', false, false)
  SetPedConfigFlag(ped, FLAG_BLOCK_WEAPON_SWITCHING, true)

  if GetPedStealthMovement(ped) then
    SetPedStealthMovement(ped, false, 'DEFAULT_ACTION')
    Wait(100)
  end

  lib.requestAnimDict('move_crawl')
  lib.requestAnimDict('move_crawlprone2crawlfront')

  if not leaped then
    if IsPedRunning(ped) or IsPedSprinting(ped) then
      lib.playAnim(ped, 'explosions', 'react_blown_forwards', 2.0, 3.0)
      Wait(1100)
    else
      lib.playAnim(ped, 'amb@world_human_sunbathe@male@front@enter', 'enter', 2.0, 2.0)
      Wait(3000)
    end
  end

  if canCrawl(ped) and not IsEntityInWater(ped) then
    playIdle(ped, nil, 3.0)
  end

  busy = false
  CreateThread(crawlLoop)
end

---Slides the sprinting ped onto the ground, then goes prone.
local function leap()
  local ped = cache.ped

  busy = true
  lib.requestAnimDict(config.leapDict, 2000)
  TaskPlayAnim(ped, config.leapDict, 'ball_rstop_r_slide', 8.0, 8.0, -1, 2, 0, false, false, false)
  Wait(math.floor(GetAnimDuration(config.leapDict, 'ball_rstop_r_slide') * 1000))
  busy = false

  goProne(true)
end

---Ends prone unless a transition is playing.
local function standUp()
  if not busy then prone = false end
end

---Returns whether the player is prone.
function Prone.active()
  return prone
end

---Returns whether a crawl step is playing.
function Prone.crawling()
  return crawling
end

---Returns the body side on the ground: 'front' or 'back'.
function Prone.side()
  return side
end

lib.addKeybind({
  name = 'prone',
  description = 'Go prone / stand up',
  defaultKey = 'Z',

  onPressed = function()
    if prone then
      standUp()
    else
      goProne()
    end
  end
})

lib.addKeybind({
  name = 'leap',
  description = 'Leap into prone (while sprinting) / stand up',
  defaultKey = 'E',

  onPressed = function()
    if prone then return standUp() end

    local ped = cache.ped

    if busy or cache.vehicle or utils.isDead(ped) then return end
    if not IsPedSprinting(ped) or not IsControlPressed(0, INPUT_SPRINT) then return end

    leap()
  end
})

exports('IsPlayerProne', Prone.active)
exports('IsPlayerCrawling', Prone.crawling)
exports('GetPlayerProneType', function() return 'on' .. side end)

return Prone
