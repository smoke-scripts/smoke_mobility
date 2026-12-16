return {
  crouch = {
    capsule = 0.0032,
  },
  lean = {
    -- stream/lean_left.ycd and lean_right.ycd (each holds all four clips): additive clips whose
    -- phase holds the lean pose from aiming down (0) to up (1)
    anims = {
      [-1] = { dict = 'lean_left', pistol = 'lean_left_pistol', rifle = 'lean_left_rifle' },
      [1] = { dict = 'lean_right', pistol = 'lean_right_pistol', rifle = 'lean_right_rifle' },
    },
    flags = 289,                        -- loop | secondary | additive
    blend = 4.0,                        -- anim blend in/out speed
    pitch = { -75.0, 75.0 },            -- camera pitch range mapped onto clip phase 0..1
    offset = { [-1] = -1.15, [1] = 0.18 }, -- metres the camera slides sideways, by side
    back = { [-1] = 0.16, [1] = 0.0 },  -- metres the camera pulls back, by side
    height = 0.02,                      -- metres the camera rises at full lean
    blendSpeed = 10.0,                  -- camera ease rate, higher is snappier
    wallMargin = 0.08,                  -- metres the camera stays off walls
    nearClip = 0.08,
  },
  barrel = {
    mark = '❌',                -- drawn at the point where the barrel is blocked
    maxDistance = 500.0,        -- metres of the camera aim ray
    obstructionDistance = 3.0,  -- metres of the muzzle-to-aim-point path checked for cover
    hitTolerance = 0.08,        -- metres a muzzle path hit may sit from the aim point and still count as the target
  },
  prone = {
    leapDict = 'anim@sports@ballgame@handball@', -- slide clip for sprint + key
    crawlTime = {                                 -- ms per crawl step, by side lying on
      front = { fwd = 820, bwd = 990 },
      back = { fwd = 1200, bwd = 1200 },
    },
    pivot = {                                     -- [-1] left, [1] right: degrees turned while laying still
      [-1] = { clip = 'left', front = -10.0, back = 25.0 },
      [1] = { clip = 'right', front = 10.0, back = -25.0 },
    },
    getUp = {                                     -- portion = share of the clip played before handing control back
      front = { dict = 'anim@sports@ballgame@handball@', clip = 'ball_get_up', portion = 0.5 },
      back = { dict = 'get_up@standard', clip = 'back', portion = 0.9 },
    },
  },
  ledge = {
    reach = 0.8,      -- forward wall probe length from the head
    minReach = -0.3,  -- ledge top relative to head height: the grab window
    maxReach = 0.9,
    hangDrop = 1.15,  -- ped root below ledge top while hanging
    hangTime = 450,   -- ms
    cooldown = 1000,  -- ms
    climbStart = 150, -- ms the engine climb gets to start before the hang fallback
    pushSpeed = 1.05, -- m/s push into the wall before the engine climb
    pushUp = 0.18,    -- m/s upward part of that push
  },
}
