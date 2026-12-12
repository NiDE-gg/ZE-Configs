// ============================================================
// talon/maps/talon_wyvern_test.nut - nodes + pacing for the flight test room
// Room interior: x,y in [-4096, 4096], z in [0, 4096]. Pillars: see talon_test_map.py.
// CT spawns around (0, -1200). Edit freely and restart the round (mp_restartgame 1).
// ============================================================

::Talon.Map <- {
    boundsMins = Vector(-3950, -3950, 200)
    boundsMaxs = Vector(3950, 3950, 3950)
    minZ = 450          // never fly lower than this (origin = feet)
    maxZ = 3750
    waterZ = null       // no water in the flight room

    // patrol nodes (green boxes with debug on)
    sky = [
        Vector(-2800, -2800, 1800), Vector(0, -2600, 1300), Vector(2800, -2600, 2600),
        Vector(-3000, 0, 2400), Vector(0, 0, 2000), Vector(3000, 0, 1500),
        Vector(-2600, 2800, 1400), Vector(0, 2800, 3000), Vector(2800, 2800, 2000),
        Vector(-1200, 1200, 3300), Vector(1400, -1000, 3400), Vector(-1400, -1400, 1100),
        Vector(1500, 1500, 1200)
    ]

    // outside the skybox walls: wyverns appear from / vanish into the sky (blue boxes)
    entries = [
        Vector(-4700, -1200, 3200), Vector(4700, 1600, 3000), Vector(1000, 4700, 3400), Vector(-1800, -4700, 3100)
    ]
    exits = [
        Vector(-4900, 0, 3700), Vector(4900, 0, 3700), Vector(0, 4900, 3700), Vector(0, -4900, 3700)
    ]

    // perches: landing spot (ground point), yaw = landing heading / facing, roam = walk radius
    perches = [
        { pos = Vector(700, -1700, 0), yaw = 140.0, roam = 650.0 },       // floor, near the CT spawn
        { pos = Vector(-700, -700, 0), yaw = -30.0, roam = 650.0 },       // floor
        { pos = Vector(1700, -300, 380), yaw = 200.0, roam = 260.0 },     // platform ("rooftop")
        { pos = Vector(-1600, -2400, 260), yaw = 180.0, roam = 260.0 },   // platform (approach from the open east: the pillar at -2048 -2048 crowded the old one)
        { pos = Vector(600, -600, 900), yaw = 225.0, roam = 0.0 }         // pillar top: breath only
    ]

    // spire watch-perches (watch.nut): pillar tops; yaw = landing heading, chosen so the approach
    // line (behind the spot, against the yaw) lies inside the room
    // (the two pillars on the spawn side, where the test humans spend their time)
    watch = [
        { pos = Vector(2048, -2048, 2600), yaw = 315.0 },
        { pos = Vector(-2048, -2048, 1600), yaw = 225.0 }
    ]

    // grab drop nodes: pos = ground point, height = release height above it.
    // lethal = over the chasm in the real map; in this room a lethal drop is a high fall.
    drops = [
        { pos = Vector(1700, -300, 380), lethal = false, height = 110.0 },      // platform
        { pos = Vector(-1600, -2400, 260), lethal = false, height = 110.0 },    // platform
        { pos = Vector(2300, 2300, 0), lethal = false, height = 120.0 },        // far floor (clear of the soft walls)
        { pos = Vector(-2300, 2200, 0), lethal = true, height = 1700.0 },       // high fall
        { pos = Vector(2300, -2300, 0), lethal = true, height = 1700.0 }        // high fall
    ]
    lethalAfter = 60.0      // seconds into the round before lethal drops are used
    lethalChance = 0.5      // after that, share of grabs that pick a lethal drop

    // Drake's arena (drake.nut): flat floor centre, radius; laserLen = the laser brushes' length
    // (talon_test_map.py builds them: (radius + 200) / cos(DRAKE_LASER_SWEEP)), band = their height
    arena = { pos = Vector(-200, -1500, 0), radius = 700.0, laserLen = 946.3, band = 30.0 }

    // guard zones (dragon.nut): a guardian dragon per zone, dragonN_model / _hitbox in the map
    guards = [
        { name = "test", pos = Vector(0, -1200, 0), radius = 2200.0 }     // + volumes talon_guard_test_zone / _top in the map
    ]

    // share of the population maximum (player count) each stage flies
    stageShare = { [1] = 0.5, [2] = 0.75, [3] = 1.0 }

    // drive-off: damage within Talon.Tuning.RETREAT_WINDOW seconds
    retreatDamage = 400
    retreatDamagePerHuman = 100
    returnCooldown = 12.0
}
