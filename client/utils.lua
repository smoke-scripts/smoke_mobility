local Utils = {
  SKEL_HEAD = 31086,
  WORLD_AND_OBJECTS = 1 | 16,
}

local DEAD_STATES = { 'dead', 'isDead', 'isdead', 'inlaststand' } -- framework downed states keep the ped alive

---Returns whether a ped is dead, dying, or downed by the framework.
---@param ped number
function Utils.isDead(ped)
  if IsPedDeadOrDying(ped, true) then return true end

  local state = LocalPlayer.state

  for i = 1, #DEAD_STATES do
    if state[DEAD_STATES[i]] then return true end
  end

  return false
end

---Returns the dot product of two vectors.
---@param a vector3
---@param b vector3
function Utils.dot(a, b)
  return a.x * b.x + a.y * b.y + a.z * b.z
end

---Returns a vector scaled to length 1, or the zero vector unchanged.
---@param v vector3
function Utils.normalize(v)
  local length = #v

  return length > 0 and v / length or v
end

---Returns the forward direction of a rotation in degrees.
---@param rot vector3
function Utils.rotToDir(rot)
  local x, z = math.rad(rot.x), math.rad(rot.z)
  local c = math.abs(math.cos(x))

  return vector3(-math.sin(z) * c, math.cos(z) * c, math.sin(x))
end

---Casts a synchronous line probe and returns hit, position, normal and entity.
---@param from vector3
---@param to vector3
---@param ignore number entity to skip
---@param flags? number shape test flags, all by default
function Utils.ray(from, to, ignore, flags)
  local handle = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, flags or -1, ignore, 7)
  local _, hit, pos, normal, entity = GetShapeTestResult(handle)

  return hit == 1 or hit == true, pos, normal, entity
end

return Utils
