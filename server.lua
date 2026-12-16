local anims = require 'config'.lean.anims

lib.versionCheck('smoke-scripts/smoke_mobility')

---Validates a client's lean request and replicates it through the player's 'lean' state bag.
---@param side number -1 left, 0 none, 1 right
---@param clip? string lean clip for that side
RegisterNetEvent('smoke_mobility:lean', function(side, clip)
  local anim = anims[side]

  if side == 0 then
    clip = nil
  elseif not anim or (clip ~= anim.pistol and clip ~= anim.rifle) then
    return
  end

  Player(source).state:set('lean', { side = side, clip = clip }, true)
end)
