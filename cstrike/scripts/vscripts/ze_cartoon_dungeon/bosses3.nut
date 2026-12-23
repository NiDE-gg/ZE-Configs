// =============================================================================
// Bosses3.nut - Stage 5's raid boss: THE DEMON LORD (round 40 - the user: "the strongest boss in the map with over 50
// different attacks and multiple ultimate attacks essentially this is a raid boss and will take a really long time to
// defeat so we constantly have to have new things appear and we increasely make it harder"). Included by MapManager.nut
// after Bosses2.nut - on the same fight system (acts, phases, ultimates, posture, long reach, the health bar).
//
//   demon_lord_boss.mdl - the user's DemonLord pack on the large rig (the 22 shared fight animations)
//   He rises in Stage 5's Pentagram Arena (dc_room_<id>_boss); its two summoning circles dc_room_<id>_circle_<n>, its
//   four ritual pillars dc_room_<id>_pillar_<n> (the map's generator). Admins: !dc boss demon (rises in front of them -
//   with no arena round him his circles and pillars are laid out round where he rose).
//
// THE FIGHT (stage5_plan.html section 04) is built in waves. This is WAVE 1:
//   PHASE 1 - THE LORD AWAKENS (100-80%): his fists and horns, his first hellfire
//   PHASE 2 - BRIMSTONE (80-60%): the summoning circles wake (imps pour out until humans stand on them), fire rains,
//             the first curses (Mark of Doom, Curse of Flames)
//   ULTIMATE - APOCALYPSE METEOR: a giant meteor on the arena - only in a ritual pillar's shadow is safe
//   (Still to come: phase 3 THE HEART, phase 4 THE HELLGATE, phase 5 APOCALYPSE, the other attacks and ultimates, the
//   Infernal Tide, Doom. Until then he goes on with this kit to the end, and every phase change brings the meteor.)
// =============================================================================

// ------------------------------------------------------------ what his attacks are called
foreach (id, m in {
    // fists and horns
    dl_hellfist  = { name = "Hellfist", basic = true }
    dl_sweep     = { name = "Gauntlet Sweep", basic = true }
    dl_gore      = { name = "Horn Gore",          hint = "he lunges down the red line - get off it!" }
    dl_backhand  = { name = "Spiked Backhand",    hint = "don't stand BEHIND him!" }
    dl_stomp     = { name = "Cloven Stomp",       hint = "JUMP the shockwave!" }
    dl_slam      = { name = "Double Slam",        hint = "get away - it leaves a pool of fire!" }
    dl_uppercut  = { name = "Brimstone Uppercut", hint = "he throws you into the air - keep your distance!" }
    dl_grip      = { name = "Crushing Grip",      hint = "he's got someone - HIT HIM to make him let go!" }
    dl_earthbreaker = { name = "Earthbreaker",    hint = "rock erupts down the red lines - step between them!" }
    dl_rage      = { name = "Rage Combo",         hint = "punch, punch, kick, SLAM - back off until it ends!" }
    // hellfire
    dl_volley    = { name = "Fireball Volley",    hint = "fireballs at the closest of you - sidestep!" }
    dl_breath    = { name = "Hellfire Breath",    hint = "a sweeping cone of fire - get BEHIND him!" }
    dl_brimstone = { name = "Hellfire Strafe",    hint = "fire walks along the red lines - get OFF them!" }
    dl_pillars   = { name = "Flame Pillars",      hint = "fire erupts where you stand - move off the glow!" }
    dl_whip      = { name = "Fire Whip",          hint = "a lash of fire down the red line - sidestep it!" }
    dl_firering  = { name = "Ring of Fire",       hint = "JUMP the ring of fire!" }
    dl_comet     = { name = "Infernal Comet",     hint = "a slow fireball hunts someone - lead it away from the others!" }
    dl_geyser    = { name = "Magma Geyser",       hint = "the one hanging back: lava bursts under you - MOVE!" }
    dl_spiral    = { name = "Firestorm Spiral",   hint = "jets of fire spin round him - stay between them, or get away!" }
    dl_trail     = { name = "Scorched Trail",     hint = "he walks a burning path - don't stand in it!" }
    // phase 2: the circles, the curses
    dl_circles   = { name = "Summoning Circles",  hint = "imps pour out of the circles - STAND ON a circle to close it!" }
    dl_doom      = { name = "Mark of Doom",       hint = "the marked EXPLODE - get away from everyone!" }
    dl_cursefire = { name = "Curse of Flames",    hint = "the cursed one burns - and it spreads to anyone they touch!" }
})
    DungeonCartoon.BossMoves[id] <- m

// ------------------------------------------------------------ the Demon Lord
DungeonCartoon.BossTypes.demon <- {
    name = "The Demon Lord", short = "DEMON LORD"
    intro = "YOU BROKE MY SEALS, LITTLE MORTALS. NOW KNEEL - AND BURN."
    model = "models/dungeon_cartoon_models/characters/demon_lord_boss.mdl"
    // (the plan: roughly three Black Knights a human - a raid: 10-15 minutes for a full server)
    hpBase = 1800.0, hpPerHuman = 922.5, dmgScale = 0.75   // (2026-10-30 - the user: "Reduce the damage from the boss also": x0.75 - was x0.9; the hits that skip BossHurt with it - slam pools, fire trail, breath, cursed fire) (2026-10-30 - the user: "Reduce the demon boss HP": 1.5x the toughest other boss, the Ember Wyrm - was 1.8x, 2160 / 1107; before that 2250 / 1530) (2026-10-20: x0.9 - the user: "10% less damage and less HP"; round 47: 2500 / 1700, was 2800 / 1950)
    // (round 40 - the user: "I want the demon boss to be faster and more agressive ... the scaling a little larger I want
    // him to feel really fucking cool") - bigger, faster, hardly a pause between his attacks, rests less often
    scale = 1.65, radius = 80.0, height = 240.0
    speed = 255.0
    keepDist = 170.0
    gap = [0.6, 1.0]   // (2026-10-30 - the user: "reduce the attacks pace just a bit" - was 0.45-0.85)
    breather = [6, 9], breatherTime = 1.0   // (every 6-9 attacks a short breath - BossCfg's: 3-5, 1.6s)
    idle = "melee_unarmed_idle", walk = "walking_a", run = "running_a", ready = "melee_unarmed_idle"
    hit = "hit_a", death = "death_a", deathPose = "death_a_pose"
    attacks = [
        // PHASE 1 - his fists and horns, his first hellfire
        { id = "dl_hellfist",  w = 3, min = 0.0,   max = 270.0,  cd = 0.0,  phase = 0 }
        { id = "dl_sweep",     w = 3, min = 0.0,   max = 330.0,  cd = 4.0,  phase = 0 }
        { id = "dl_gore",      w = 2, min = 180.0, max = 600.0,  cd = 8.0,  phase = 0 }
        { id = "dl_backhand",  w = 4, min = 0.0,   max = 3000.0, cd = 8.0,  phase = 0, when = "DemonBehind" }
        { id = "dl_stomp",     w = 3, min = 0.0,   max = 900.0,  cd = 12.0, phase = 0 }
        { id = "dl_slam",      w = 3, min = 0.0,   max = 400.0,  cd = 9.0,  phase = 0 }
        { id = "dl_uppercut",  w = 2, min = 0.0,   max = 260.0,  cd = 10.0, phase = 0 }
        { id = "dl_grip",      w = 2, min = 0.0,   max = 280.0,  cd = 14.0, phase = 0 }
        { id = "dl_earthbreaker", w = 3, min = 0.0, max = 1200.0, cd = 12.0, phase = 0 }
        { id = "dl_rage",      w = 2, min = 0.0,   max = 290.0,  cd = 15.0, phase = 0 }
        { id = "dl_volley",    w = 3, min = 250.0, max = 1600.0, cd = 8.0,  phase = 0, any = true }
        { id = "dl_breath",    w = 3, min = 0.0,   max = 650.0,  cd = 13.0, phase = 0 }
        { id = "dl_whip",      w = 3, min = 200.0, max = 950.0,  cd = 8.0,  phase = 0, any = true }
        { id = "dl_firering",  w = 3, min = 0.0,   max = 1000.0, cd = 14.0, phase = 0 }
        { id = "dl_comet",     w = 2, min = 300.0, max = 1800.0, cd = 18.0, phase = 0, any = true }
        { id = "dl_geyser",    w = 3, min = 0.0,   max = 2500.0, cd = 10.0, phase = 0 }
        // PHASE 2 - BRIMSTONE: the circles wake, fire rains, the first curses
        { id = "dl_brimstone", w = 3, min = 0.0,   max = 1800.0, cd = 14.0, phase = 1, crowd = 5 }
        { id = "dl_pillars",   w = 3, min = 0.0,   max = 1600.0, cd = 13.0, phase = 1, crowd = 5 }
        { id = "dl_spiral",    w = 2, min = 0.0,   max = 500.0,  cd = 16.0, phase = 1 }
        { id = "dl_trail",     w = 2, min = 300.0, max = 1500.0, cd = 16.0, phase = 1 }
        { id = "dl_circles",   w = 6, min = 0.0,   max = 3000.0, cd = 30.0, phase = 1, when = "CirclesAsleep" }
        { id = "dl_doom",      w = 3, min = 0.0,   max = 1800.0, cd = 16.0, phase = 1, crowd = 6 }
        { id = "dl_cursefire", w = 3, min = 0.0,   max = 1500.0, cd = 15.0, phase = 1 }
    ]
    phases = [
        { at = 0.80, scale = 1.72, speed = 1.08, gap = 0.85, rate = 1.08, color = "255 225 205",
          shout = "BRIMSTONE! LET THE CIRCLES OPEN!" }
        { at = 0.60, scale = 1.8,  speed = 1.14, gap = 0.75, rate = 1.14, color = "255 195 175", glow = "255 80 30",
          shout = "YOU WOUND ME? I HAVE NO HEART TO WOUND!" }
        { at = 0.40, scale = 1.88, speed = 1.2,  gap = 0.65, rate = 1.2,  color = "255 165 145", glow = "255 60 20",
          shout = "THE HELLGATE OPENS FOR ME!" }
        { at = 0.20, scale = 1.98, speed = 1.28, gap = 0.55, rate = 1.28, color = "255 125 105", glow = "255 40 10",
          shout = "APOCALYPSE! ALL OF IT BURNS!" }
    ]
    // long reach: brimstone falls on whoever hangs back
    reach  = { radius = 120.0, damage = 18.0, push = 320.0, color = "255 110 40", fx = "fireball_impact", sound = "impact", name = "brimstone" }
    // (Horn Gore - the shared charge, short and fast)
    charge = { windup = 0.55, speed = 1150.0, time = 0.5, damage = 28.0, push = 750.0, width = 110.0, crashStun = 1.2 }
    // (Crushing Grip - the Colossus's grab: his team frees them by hurting him breakFrac x his health)
    grab   = { at = 0.45, range = 280.0, angle = 55.0, hold = 1.6, breakFrac = 0.008, damage = 38.0, toss = 1150.0, lift = 450.0 }
    hellfist = { range = 270.0, angle = 55.0, damage = 30.0, push = 850.0, at = 0.40 }
    sweep    = { range = 330.0, angle = 100.0, damage = 24.0, push = 550.0, at = 0.45 }
    backhand = { range = 320.0, angle = 70.0, damage = 26.0, push = 750.0, at = 0.35 }
    stomp    = { at = 0.55, rings = [1, 1, 2, 2, 3], gap = 0.75, speed = 600.0, reach = 1300.0, width = 55.0, damage = 22.0, push = 380.0,
                 points = 16, color = "255 90 30", beamWidth = 14.0 }
    slam     = { at = 0.55, radius = 340.0, damage = 34.0, push = 650.0, pool = 240.0, poolLife = 4.0, poolEvery = 0.5, poolDamage = 4.5 }   // (2026-10-25: pool 4 s - was 6)
    uppercut = { at = 0.40, range = 260.0, angle = 45.0, damage = 26.0, lift = 680.0 }
    earthbreaker = { at = 0.55, lines = [3, 3, 4, 5, 5], spread = 22.0, length = 1150.0, step = 115.0, speed = 1250.0, width = 80.0, damage = 26.0,
                     push = 450.0, warn = 1.0 }
    rage     = { range = 290.0, angle = 60.0, damage = 18.0, push = 350.0, slam = 360.0, slamDamage = 30.0, slamPush = 700.0 }
    volley   = { at = 0.45, count = [3, 3, 4, 5, 5], speed = 950.0, radius = 70.0, damage = 20.0, push = 380.0, color = "255 120 30" }
    breath   = { windup = 0.8, time = 2.2, range = 560.0, half = 28.0, sweep = 120.0, every = 0.25, damage = 5.25, color = "255 110 30" }
    // (2026-12-21: Hellfire Strafe - was Brimstone Rain, a meteor on a ring under everyone) runs of fire across the arena: the
    // line shown `warn` s, then explosions walk along it from one end to the other (`step` apart, `every` s apart)
    brimstone = { runs = [1, 1, 2, 2, 3], gap = 1.0, warn = 1.2, length = 1700.0, step = 130.0, every = 0.07, radius = 110.0, damage = 24.0,
                  push = 380.0, color = "255 100 30" }
    pillars  = { count = [2, 3, 3, 4, 4], perHumans = 4, warn = 1.4, radius = 110.0, damage = 30.0, lift = 500.0, color = "255 50 30" }
    whip     = { at = 0.50, length = 950.0, width = 70.0, damage = 26.0, push = 600.0, warn = 0.85 }
    firering = { at = 0.60, rings = [1, 1, 2, 2, 3], gap = 1.1, speed = 420.0, reach = 1500.0, width = 60.0, damage = 20.0, push = 300.0,
                 points = 18, color = "255 60 20", beamWidth = 18.0 }
    comet    = { charge = 0.9, speed = 230.0, life = 7.0, radius = 70.0, blast = 260.0, damage = 45.0, push = 700.0, color = "255 80 20" }
    geyser   = { warn = 1.3, radius = 150.0, damage = 32.0, lift = 700.0, color = "255 170 60" }
    spiral   = { time = 4.0, arms = [3, 3, 4, 4, 5], spin = 80.0, reach = 650.0, width = 60.0, every = 0.3, damage = 10.0, push = 250.0, color = "255 90 30" }
    trail    = { time = 3.5, speed = 1.6, drop = 0.4, patch = 110.0, life = 4.5, every = 0.5, damage = 5.25 }   // (2026-10-25: a patch every 0.4 s, 4.5 s each - was 0.3, 7)
    // the summoning circles: imps out of each in waves - a circle with a human standing on it at a wave stays shut
    // (2026-10-30 - the user: "way too much damage and too many spawns even with lots of players", "Reduce the demons minions
    // damage A LOT and reduce their hp") 3 waves of 1-2 a circle, 8 alive at most (was 4 of 2-4, no limit); 3 damage every
    // 1.5 s (was 10 every 1 s); 156 HP at 30 humans (was 360). (the same day - "their too small to see during the boss": scale 0.45 - was 0.32)
    circles  = { waves = 3, gap = 6.0, each = [0, 1, 2, 2, 2], max = 8, radius = 150.0, ring = 600.0,
                 imp = { hpBase = 40.0, hpPerHuman = 4.0, speed = 300.0, scale = 0.45, damage = 3.0, reach = 75.0, every = 1.5, life = 30.0, color = "255 140 120" } }
    doom      = { mark = 5.0, count = [0, 1, 2, 2, 2], perHumans = 6, radius = 260.0, damage = 55.0, push = 500.0, color = "255 40 40" }
    cursefire = { time = 6.0, every = 0.5, damage = 3.0, spread = 110.0, max = 6, color = "255 120 30" }
    // ULTIMATE - APOCALYPSE METEOR: a giant meteor comes down on the arena; only in a ritual pillar's shadow (behind it, as
    // seen from where it lands) is safe. Its shadow: a pillar this wide (`shadow` either side of the line), past it
    ult = { name = "Apocalypse Meteor", hint = "a giant meteor is falling - get BEHIND A PILLAR!",
            warn = [0, 6.0, 5.5, 5.0, 4.5], shadow = 75.0, reach = 3000.0, damage = 85.0, push = 900.0, tired = 2.5, color = "255 60 20",
            safe = "60 255 60" }
}
// (round 42 - the user: his attacks repeated, the same ultimate every time) his crowd attacks' bonus capped, and a second
// ultimate taken in turn with the Meteor: HELLSTORM - fire falls on everyone, wave after wave, a ring under each first
DungeonCartoon.BossTypes.demon.crowdCap <- 2
DungeonCartoon.BossTypes.demon.ults <- [DungeonCartoon.BossTypes.demon.ult,
    { fn = "storm", name = "Hellstorm", hint = "fire falls on EVERYONE, wave after wave - get out of the rings!",
      waves = [0, 4, 5, 6, 6], gap = 1.5, radius = 150.0, delay = 1.1, damage = 16.0, push = 300.0, tired = 2.5, color = "255 90 30",
      max = 12 },   // (2026-10-25: at most 12 rings a wave - was 40)
    // (2026-12-20 - the user: in the playtest he only ever swapped between two ultimates) a third - HEARTFIRE: burning
    // hearts crawl in from the edge of the arena towards him; destroy them before they get there - each one that reaches
    // him bursts on everyone and heals him. A damage race, not a place to stand. speed by phase (as warn / waves)
    { fn = "hearts", name = "Heartfire", hint = "burning hearts crawl towards him - DESTROY them before they reach him!",
      count = 3, perHumans = 10, max = 6, dist = 1000.0, reach = 150.0, speed = [0, 75.0, 85.0, 95.0, 105.0],
      hpBase = 140.0, hpPerHuman = 22.0, model = "models/dungeon_cartoon_models/characters/demon_heart.mdl", scale = 1.6, lift = 30.0,
      color = "255 90 40", burst = 22.0, push = 350.0, heal = 0.03, tired = 2.5 }]
// (2026-12-22 hotfix - the user: "The hearts is doing too much damage. The hearts needs to be honestly removed from the
// attack pool right now") Heartfire out of his rotation - the Meteor and Hellstorm in turn again. Its settings kept here
// (demon.heartfire); to bring it back: HeartfireOn = true
DungeonCartoon.BossTypes.demon.heartfire <- null
DungeonCartoon.BossTypes.demon.HeartfireOn <- false
if (true)
{
    local keep = []
    foreach (u in DungeonCartoon.BossTypes.demon.ults)
    {
        if (("fn" in u) && u.fn == "hearts")
            DungeonCartoon.BossTypes.demon.heartfire = u
        if (!("fn" in u) || u.fn != "hearts" || DungeonCartoon.BossTypes.demon.HeartfireOn)
            keep.append(u)
    }
    DungeonCartoon.BossTypes.demon.ults <- keep
}
// (2026-10-25 - the user: "Too many attacks happens at once during the demon boss there were just circles everywhere it
// was impossible to understand") his pace - BossChooseAttack / BossRunAct / BossFarReach read it (only he has one):
//   rest     after each special, by phase, this long before the next one (his plain swings may come in between)
//   cap      no new area attack (`area`) while this many danger rings are down (BossHazards)...
//   linger   ...or for this long after one whose marks outlast it (Mark of Doom's 5 s, the Comet, the Curse)
//   farCap / farEvery / farMax  his long reach (BossCfg.far: every 7 / 5.5 / 4.5 s, 10 at most) waits while farCap
//            rings are down; his own rate and count
// (with them: Flame Pillars 2-4 a cast - was 2-6; Mark of Doom 2 at most - was 3; Brimstone 8 a wave; Hellstorm 12)
DungeonCartoon.BossTypes.demon.pace <- { rest = [0.8, 0.75, 0.7, 0.65, 0.6], cap = 6, farCap = 6, farEvery = [9.0, 8.0, 7.0, 6.5, 6.0], farMax = 6,
    area = { dl_slam = true, dl_stomp = true, dl_earthbreaker = true, dl_brimstone = true, dl_pillars = true, dl_firering = true,
             dl_comet = true, dl_geyser = true, dl_spiral = true, dl_trail = true, dl_doom = true },
    linger = { dl_doom = 5.0, dl_comet = 4.0, dl_cursefire = 3.0 } }
PrecacheModel(DungeonCartoon.BossTypes.demon.model)
// (2026-12-21) the Heartfire hearts: the dev room no longer precaches them (its props are edict-free stand-ins now)
PrecacheModel("models/dungeon_cartoon_models/characters/demon_heart.mdl")
DungeonCartoon.BossSoundSets.demon <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                         death = DC_Sfx("boss_death", 2), fire = DC_Sfx("fire_hit", 2), cast = DC_Sfx("cast_fire"), rumble = DC_Sfx("cine_rumble") }
DungeonCartoon.BossTypes.demon.sounds <- DungeonCartoon.BossSoundSets.demon
foreach (kind, v in DungeonCartoon.BossSoundSets.demon)
    DungeonCartoon.PrecacheSoundEntry(v)
foreach (k, v in { fire = DC_Sfx("fire_hit", 2), cast = DC_Sfx("cast_fire"), rumble = DC_Sfx("cine_rumble") })
    if (!(k in DungeonCartoon.BossSounds))
        DungeonCartoon.BossSounds[k] <- v   // (the shared fallbacks - a sound at a spot with no boss near)
::DC_BossDemon <- function() { DungeonCartoon.StartBoss("demon") }

// ============================================================================= shared pieces
// A shockwave ring rolling out from `center` (jump it): c - speed, reach, width, damage, push, points, color, beamWidth.
function DungeonCartoon::DemonWave(s, center, c)
{
    local life = c.reach / c.speed + 0.5
    DungeonCartoon.BossSound("impact", null, center)
    DungeonCartoon.Fx(center + Vector(0, 0, 8), "shockwave_b", 1.0)
    local ring = DungeonCartoon.BossWaveRing(center, c.points, c.color, c.beamWidth, life)
    DungeonCartoon.RunOverTime(center, life, { bs = s, center = center, hit = {}, lastR = 0.0, ring = ring, c = c }, function(v) {
        local c = v.c
        local rad = (Time() - v.started) * c.speed
        if (rad > c.reach || v.bs.dead)
        {
            DungeonCartoon.BossWaveRingKill(v.ring)
            return false
        }
        DungeonCartoon.BossWaveRingSet(v.ring, v.center, rad)
        foreach (p in DungeonCartoon.BossHumans(v.center, rad + c.width))
        {
            if (p in v.hit || !(p.GetFlags() & FL_ONGROUND))
                continue
            local o = p.GetOrigin() - v.center
            if (sqrt(o.x * o.x + o.y * o.y) < v.lastR - c.width)
                continue   // (it passed under them - they jumped it)
            v.hit[p] <- true
            DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, v.center)
        }
        v.lastR = rad
        return true
    })
}

// A pool of fire on the ground: `damage` every `every` s to anyone in it, for `life` s.
function DungeonCartoon::DemonFirePool(s, pos, radius, life, every, damage)
{
    local at = DungeonCartoon.BossGround(pos.x, pos.y, pos.z)
    DungeonCartoon.BossGlow(at + Vector(0, 0, 16), "255 110 30", radius / 120.0, life, 200)
    DungeonCartoon.BossGlow(at + Vector(0, 0, 36), "255 60 10", radius / 200.0, life, 150)
    DungeonCartoon.BossPatch(s, at, radius, life, every, "255 90 20", null, function(bs, p) {
        DungeonCartoon.BossDamagePlayer(p, damage)
        DungeonCartoon.CenterMsg(p, "FIRE - get out of it!", 0.6)
    })
}

// A line of fire from `from` along `dir` (flat): warned (red) for `warn` s, then it burns along it at `speed`
// (0: all at once) - anyone within `width` of it is hurt once.
function DungeonCartoon::DemonLine(s, from, dir, length, width, warn, speed, damage, push, step = 120.0)
{
    DungeonCartoon.BossLine(from, dir, length, step, warn + ((speed > 0.0) ? length / speed : 0.0) + 0.2)
    DungeonCartoon.RunOverTime(from, warn + ((speed > 0.0) ? length / speed : 0.0) + 0.5,
        { bs = s, from = from, dir = dir, done = 0.0, hit = {}, length = length, width = width, warn = warn, speed = speed, damage = damage, push = push, spacing = step }, function(v) {   // (not 'step': RunOverTime's own)
        if (v.bs.dead)
            return false
        local t = Time() - v.started - v.warn
        if (t < 0.0)
            return true
        local upto = (v.speed > 0.0) ? t * v.speed : v.length
        if (upto > v.length)
            upto = v.length
        while (v.done + v.spacing <= upto + 0.1)
        {
            v.done += v.spacing
            local at = v.from + v.dir * v.done
            DungeonCartoon.Fx(at + Vector(0, 0, 10), "fireball_impact", 0.6)
        }
        local a = v.from
        local b = v.from + v.dir * upto
        foreach (p in DungeonCartoon.BossNearSegment(a, b, v.width))
        {
            if (p in v.hit)
                continue
            v.hit[p] <- true
            DungeonCartoon.BossHurt(v.bs, p, v.damage, v.push, a)
        }
        return upto < v.length
    })
}

// His spots: the arena's (by name) - or, with no arena round him (an admin's !dc boss), laid out round where he rose.
function DungeonCartoon::DemonSpots(s, kind)
{
    local out = []
    if ("room" in s)
        for (local n = 1; n <= 6; n++)
        {
            local e = Entities.FindByName(null, "dc_room_" + s.room + "_" + kind + "_" + n)
            if (e != null)
                out.append(e.GetOrigin())
        }
    if (out.len() > 0)
        return out
    local h = s.home
    if (kind == "circle")
        return [h + Vector(-576, 0, 0), h + Vector(576, 0, 0)]
    return [h + Vector(-576, -576, 0), h + Vector(576, -576, 0), h + Vector(-576, 576, 0), h + Vector(576, 576, 0)]
}

// ============================================================================= fists and horns
function DungeonCartoon::Boss_dl_hellfist(s)
{
    local c = s.bt.hellfist
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_punch", 1.6)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "hellfist", "melee_unarmed_punch", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            if (DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push) > 0)
                DungeonCartoon.Fx(s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 120.0 + Vector(0, 0, 80), "fireball_impact", 0.6)
        }],
    ], function(s, t, dt) { if (t < T * c.at) DungeonCartoon.FaceTarget(s, dt, 260.0) })
}

function DungeonCartoon::Boss_dl_sweep(s)
{
    DungeonCartoon.BossSwing(s, "melee_dualwield_slash", 1.4, s.bt.sweep, 240.0)
}

function DungeonCartoon::Boss_dl_gore(s)
{
    DungeonCartoon.BossChargeOnce(s, 1)
}

// Spiked Backhand: whoever stands behind him (only picked when someone does)
function DungeonCartoon::BossWhen_DemonBehind(s)
{
    local pos = s.h.GetOrigin()
    local f = DungeonCartoon.BossFwd(s)
    foreach (p in DungeonCartoon.BossHumans(pos, s.bt.backhand.range))
    {
        local o = p.GetOrigin() - pos
        o.z = 0
        if (o.x * f.x + o.y * f.y < -40.0)
            return true
    }
    return false
}

function DungeonCartoon::Boss_dl_backhand(s)
{
    local c = s.bt.backhand
    local T = DungeonCartoon.BossAnimTime(s, "melee_block_attack", 1.4)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "backhand", "melee_block_attack", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local pos = s.h.GetOrigin()
            local f = DungeonCartoon.BossFwd(s)
            foreach (p in DungeonCartoon.BossInCone(pos, Vector(-f.x, -f.y, 0), c.range * s.curScale / s.bt.scale, c.angle))
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
        }],
    ])
}

function DungeonCartoon::Boss_dl_stomp(s)
{
    local c = s.bt.stomp
    local rings = DungeonCartoon.BossByPhase(c.rings, s)
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_kick", 2.2)
    local hit = T * c.at
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossRing(s.h.GetOrigin(), 220.0, hit, "255 120 20")
    local events = []
    for (local r = 0; r < rings; r++)
        events.append([hit + r * c.gap, function(s) {
            DungeonCartoon.BossShake(s.h.GetOrigin(), 10.0, 1600.0, 0.8)
            DungeonCartoon.DemonWave(s, s.h.GetOrigin(), c)
        }])
    DungeonCartoon.BossAct(s, "stomp", "melee_unarmed_kick", T + (rings - 1) * c.gap, events)
}

function DungeonCartoon::Boss_dl_slam(s)
{
    local c = s.bt.slam
    local T = DungeonCartoon.BossAnimTime(s, "melee_2h_slam", 2.4)
    local hit = T * c.at
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossRing(s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 160.0, c.radius, hit)
    DungeonCartoon.BossAct(s, "slam", "melee_2h_slam", T, [
        [hit, function(s) {
            local at = s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 160.0
            DungeonCartoon.BossSound("impact", null, at)
            DungeonCartoon.BossShake(at, 14.0, 1200.0, 0.8)
            DungeonCartoon.Fx(at + Vector(0, 0, 8), "shockwave", 1.2)
            DungeonCartoon.Fx(at + Vector(0, 0, 20), "fireball_impact", 1.0)
            DungeonCartoon.BossHitRadius(s, at, c.radius, c.damage, c.push)
            DungeonCartoon.DemonFirePool(s, at, c.pool, c.poolLife, c.poolEvery, c.poolDamage)
        }],
    ], function(s, t, dt) { if (t < hit * 0.7) DungeonCartoon.FaceTarget(s, dt, 200.0) })
}

function DungeonCartoon::Boss_dl_uppercut(s)
{
    local c = s.bt.uppercut
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_punch", 1.6)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "uppercut", "melee_unarmed_punch", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local pos = s.h.GetOrigin()
            foreach (p in DungeonCartoon.BossInCone(pos, DungeonCartoon.BossFwd(s), c.range * s.curScale / s.bt.scale, c.angle))
            {
                DungeonCartoon.BossHurt(s, p, c.damage, 0.0, pos)
                if (p.IsAlive() && !DungeonCartoon.IsKnockbackImmune(p))
                {
                    local v = p.GetAbsVelocity()
                    p.SetAbsVelocity(Vector(v.x * 0.3, v.y * 0.3, c.lift))
                }
                DungeonCartoon.Fx(p.GetOrigin() + Vector(0, 0, 20), "fireball_impact", 0.6)
                break   // (one human - the one in front)
            }
        }],
    ], function(s, t, dt) { if (t < T * c.at) DungeonCartoon.FaceTarget(s, dt, 300.0) })
}

function DungeonCartoon::Boss_dl_grip(s)
{
    DungeonCartoon.Boss_cl_grab(s)   // (the Colossus's grab - the Demon Lord's numbers: bt.grab)
}

// Earthbreaker: lines of erupting rock run out in front of him, fanned
function DungeonCartoon::Boss_dl_earthbreaker(s)
{
    local c = s.bt.earthbreaker
    local n = DungeonCartoon.BossByPhase(c.lines, s)
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_smash", 4.4)
    local hit = T * c.at
    DungeonCartoon.BossTell(s, hit)
    if (s.target != null && s.target.IsValid())
        DungeonCartoon.BossFaceNow(s, s.target.GetOrigin() - s.h.GetOrigin())
    local pos = s.h.GetOrigin()
    local f = DungeonCartoon.BossFwd(s)
    local ang0 = atan2(f.y, f.x) * 57.29578
    for (local k = 0; k < n; k++)
    {
        local a = (ang0 + (k - (n - 1) / 2.0) * c.spread) * 0.01745329
        DungeonCartoon.DemonLine(s, pos + Vector(cos(a), sin(a), 0) * 80.0, Vector(cos(a), sin(a), 0), c.length, c.width, hit, c.speed, c.damage, c.push, c.step)
    }
    DungeonCartoon.BossAct(s, "earthbreaker", "melee_unarmed_smash", T, [
        [hit, function(s) {
            DungeonCartoon.BossSound("impact", null, s.h.GetOrigin())
            DungeonCartoon.BossShake(s.h.GetOrigin(), 12.0, 1600.0, 1.2)
        }],
    ])
}

// Rage Combo: punch, punch, kick - and a slam round him
function DungeonCartoon::Boss_dl_rage(s)
{
    local c = s.bt.rage
    local hits = [[0.35, "melee_unarmed_punch"], [0.95, "melee_unarmed_punch"], [1.6, "melee_unarmed_kick"]]
    local events = []
    local play = function(anim) { return function(s) { DungeonCartoon.BossAnim(s, anim, true) } }   // (each its own anim - not a loop variable)
    foreach (i, hh in hits)
    {
        if (i > 0)
            events.append([hh[0] - 0.3, play(hh[1])])
        events.append([hh[0], function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
        }])
    }
    events.append([2.15, function(s) {
        DungeonCartoon.BossAnim(s, "melee_unarmed_smash", true)
        DungeonCartoon.BossRing(s.h.GetOrigin(), c.slam, 0.9)
        DungeonCartoon.BossTell(s, 0.9)
    }])
    events.append([3.05, function(s) {
        local at = s.h.GetOrigin()
        DungeonCartoon.BossSound("impact", null, at)
        DungeonCartoon.BossShake(at, 14.0, 1200.0, 0.8)
        DungeonCartoon.Fx(at + Vector(0, 0, 8), "shockwave", 1.2)
        DungeonCartoon.BossHitRadius(s, at, c.slam, c.slamDamage, c.slamPush)
    }])
    DungeonCartoon.BossTell(s, 0.35)
    DungeonCartoon.BossAct(s, "rage", "melee_unarmed_punch", 3.6, events, function(s, t, dt) { if (t < 2.1) DungeonCartoon.FaceTarget(s, dt, 260.0) })
}

// ============================================================================= hellfire
// Fireball Volley: one at each of the closest humans
function DungeonCartoon::Boss_dl_volley(s)
{
    local c = s.bt.volley
    local n = DungeonCartoon.BossByPhase(c.count, s)
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1800.0)
    local pos = s.h.GetOrigin()
    pool.sort(function(a, b) { local da = (a.GetOrigin() - pos).LengthSqr(), db = (b.GetOrigin() - pos).LengthSqr(); return (da < db) ? -1 : ((da > db) ? 1 : 0) })
    if (pool.len() == 0)
        return
    local T = DungeonCartoon.BossAnimTime(s, "melee_2h_attack", 1.6)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossSound("cast", s.h)
    DungeonCartoon.BossAct(s, "volley", "melee_2h_attack", T, [
        [T * c.at, function(s) {
            local from = s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 60.0 + Vector(0, 0, 110.0 * s.curScale)
            foreach (i, p in pool)
            {
                if (i >= n)
                    break
                if (!p.IsValid() || !p.IsAlive())
                    continue
                local to = p.GetOrigin() + Vector(0, 0, 36)
                DungeonCartoon.BossMissile(s, { from = from, to = to + (to - from) * 0.25, speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage,
                    push = c.push, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.8 })
            }
        }],
    ], function(s, t, dt) { DungeonCartoon.FaceTarget(s, dt, 200.0) })
}

// Hellfire Breath: a cone of fire that sweeps across in front of him
function DungeonCartoon::Boss_dl_breath(s)
{
    local c = s.bt.breath
    if (s.target != null && s.target.IsValid())
        DungeonCartoon.BossFaceNow(s, s.target.GetOrigin() - s.h.GetOrigin())
    local f = DungeonCartoon.BossFwd(s)
    local ang0 = atan2(f.y, f.x) * 57.29578
    local side = (RandomInt(0, 1) == 0) ? 1.0 : -1.0
    DungeonCartoon.BossTell(s, c.windup)
    DungeonCartoon.BossSound("cast", s.h)
    local st = { next = 0.0, fx = 0.0 }
    DungeonCartoon.BossAct(s, "breath", "melee_2h_attack", c.windup + c.time, [], function(s, t, dt) {
        if (t < c.windup)
            return
        local k = (t - c.windup) / c.time
        local a = (ang0 + side * (k - 0.5) * c.sweep) * 0.01745329
        local d = Vector(cos(a), sin(a), 0)
        s.yaw = a * 57.29578
        s.h.SetLocalAngles(QAngle(0, s.yaw, 0))
        local now = Time()
        local pos = s.h.GetOrigin()
        if (now >= st.fx)
        {
            st.fx = now + 0.12
            for (local r = 150.0; r <= c.range; r += 150.0)
                DungeonCartoon.BossGlow(pos + d * r + Vector(0, 0, 60), c.color, 0.5 + r / 500.0, 0.25, 230)
        }
        if (now >= st.next)
        {
            st.next = now + c.every
            foreach (p in DungeonCartoon.BossInCone(pos, d, c.range, c.half))
            {
                DungeonCartoon.BossDamagePlayer(p, c.damage)
                DungeonCartoon.CenterMsg(p, "HELLFIRE - get behind him!", 0.5)
            }
        }
    })
}

// Brimstone Rain: meteors on everyone near, wave after wave
function DungeonCartoon::Boss_dl_brimstone(s)
{
    // (2026-12-21) HELLFIRE STRAFE - see BossTypes.demon.brimstone. Was Brimstone Rain (a meteor on a ring under everyone).
    local c = s.bt.brimstone
    local runs = DungeonCartoon.BossByPhase(c.runs, s)
    local T = DungeonCartoon.BossAnimTime(s, "melee_2h_attack", 1.6)
    local n = (c.length / c.step).tointeger() + 1
    local events = []
    local a0 = RandomFloat(0.0, 3.1416)
    for (local w = 0; w < runs; w++)
    {
        local wi = w
        events.append([0.5 + w * c.gap, function(s) {
            DungeonCartoon.BossSound("cast", s.h)
            // through one of them, each run turned from the last (they cross)
            local hs = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1800.0)
            local mid = (hs.len() > 0) ? hs[RandomInt(0, hs.len() - 1)].GetOrigin() : s.h.GetOrigin()
            local ang = a0 + wi * (3.1416 / runs) + RandomFloat(-0.25, 0.25)
            local d = Vector(cos(ang), sin(ang), 0)
            local from = mid - d * (c.length * 0.5)
            local half = c.length * 0.5
            DungeonCartoon.AoeBar(from, d, half, c.color, c.warn + n * c.every)
            DungeonCartoon.AoeBar(from + d * half, d, half, c.color, c.warn + n * c.every)
            DungeonCartoon.RunOverTime(from, c.warn + n * c.every + 0.5, { bs = s, i = 0, hit = {} }, function(v) {
                local t = Time() - v.started
                if (v.bs.dead)
                    return false
                while (v.i < n && t >= c.warn + v.i * c.every)
                {
                    local q = from + d * (v.i * c.step)
                    local at = DungeonCartoon.BossGround(q.x, q.y, mid.z)
                    v.i++
                    DungeonCartoon.Fx(at + Vector(0, 0, 10), "fireball_impact", 0.6)
                    if ((v.i % 3) == 0)
                        DungeonCartoon.BossSound("impact", null, at)
                    foreach (p in DungeonCartoon.BossHumans(at, c.radius))
                        if (!(p in v.hit) && fabs(p.GetOrigin().z - at.z) < 140.0)
                        {
                            v.hit[p] <- true   // (once a run - the blasts overlap)
                            DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, at)
                        }
                }
                return v.i < n
            })
        }])
    }
    DungeonCartoon.BossTell(s, 0.5)
    local total = 0.5 + (runs - 1) * c.gap + 0.4
    DungeonCartoon.BossAct(s, "brimstone", "melee_2h_attack", (T > total) ? T : total, events)
}

// Flame Pillars: a glow under some of them - then a column of fire bursts up there
function DungeonCartoon::Boss_dl_pillars(s)
{
    local c = s.bt.pillars
    local n = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.count, s), c.perHumans)
    local picks = DungeonCartoon.BossPickSome(s, n, 1600.0)
    if (picks.len() == 0)
        return
    DungeonCartoon.BossSound("cast", s.h)
    foreach (p in picks)
        DungeonCartoon.BossGlow(p.GetOrigin() + Vector(0, 0, 10), c.color, 0.9, c.warn, 230)
    DungeonCartoon.BossRainOn(s, picks, c.radius, c.warn, c.color, function(bs, spot) {
        DungeonCartoon.BossPillar(bs, spot, "255 120 30", 0.8, 420.0)
        DungeonCartoon.Fx(spot + Vector(0, 0, 10), "fireball_impact", 0.8)
        DungeonCartoon.BossSound("fire", null, spot)
        foreach (p in DungeonCartoon.BossHumans(spot, c.radius))
            if (fabs(p.GetOrigin().z - spot.z) < 120.0)
            {
                DungeonCartoon.BossHurt(bs, p, c.damage, 0.0, spot)
                if (p.IsAlive() && !DungeonCartoon.IsKnockbackImmune(p))
                    p.SetAbsVelocity(Vector(0, 0, c.lift))
            }
    })
    DungeonCartoon.BossAct(s, "pillars", "melee_2h_attack", 1.6, [])
}

// Fire Whip: a long lash of fire down a line at someone
function DungeonCartoon::Boss_dl_whip(s)
{
    local c = s.bt.whip
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 2.0)
    DungeonCartoon.BossFaceNow(s, tg.GetOrigin() - s.h.GetOrigin())
    local pos = s.h.GetOrigin()
    local d = tg.GetOrigin() - pos
    d.z = 0
    if (d.LengthSqr() < 1.0)
        d = DungeonCartoon.BossFwd(s)
    d.Norm()
    DungeonCartoon.BossTell(s, c.warn)
    DungeonCartoon.DemonLine(s, pos + d * 60.0, d, c.length, c.width, c.warn, 0.0, c.damage, c.push)
    DungeonCartoon.BossAct(s, "whip", "melee_1h_slash", T, [
        [c.warn, function(s) { DungeonCartoon.BossSound("fire", s.h) }],
    ])
}

function DungeonCartoon::Boss_dl_firering(s)
{
    local c = s.bt.firering
    local rings = DungeonCartoon.BossByPhase(c.rings, s)
    local T = DungeonCartoon.BossAnimTime(s, "melee_2h_attack", 1.6)
    local hit = T * c.at
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossSound("cast", s.h)
    local events = []
    for (local r = 0; r < rings; r++)
        events.append([hit + r * c.gap, function(s) { DungeonCartoon.DemonWave(s, s.h.GetOrigin(), c) }])
    DungeonCartoon.BossAct(s, "firering", "melee_2h_attack", T + (rings - 1) * c.gap, events)
}

// Infernal Comet: a big slow fireball that hunts one human (any) - it bursts on whoever it reaches
function DungeonCartoon::Boss_dl_comet(s)
{
    local c = s.bt.comet
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    DungeonCartoon.BossTell(s, c.charge)
    DungeonCartoon.BossSound("cast", s.h)
    DungeonCartoon.CenterMsg(tg, "THE COMET HUNTS YOU - lead it away from the others!", 3.0)
    DungeonCartoon.BossAct(s, "comet", "melee_2h_attack", c.charge + 0.6, [
        [c.charge, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 140.0 * s.curScale)
            local g = DungeonCartoon.BossGlow(from, c.color, 1.6, c.life + 0.5, 255)
            local g2 = DungeonCartoon.BossGlow(from, "255 220 120", 0.7, c.life + 0.5, 255)
            DungeonCartoon.RunOverTime(from, c.life + 0.4, { bs = s, tg = tg, pos = from, g = g, g2 = g2, last = Time() }, function(v) {
                local now = Time()
                local dt = now - v.last
                v.last = now
                local done = v.bs.dead || now - v.started >= c.life || !v.tg.IsValid() || !v.tg.IsAlive()
                if (!done)
                {
                    local want = v.tg.GetOrigin() + Vector(0, 0, 40) - v.pos
                    local l = want.Length()
                    if (l <= c.radius)
                        done = true
                    else
                    {
                        v.pos = v.pos + want * (c.speed * dt / l)
                        foreach (e in [v.g, v.g2])
                            if (e != null && e.IsValid())
                                e.SetAbsOrigin(v.pos)
                        foreach (p in DungeonCartoon.BossHumans(v.pos, c.radius))
                            if (fabs(p.GetOrigin().z + 40 - v.pos.z) < 90.0)
                                done = true
                    }
                }
                if (!done)
                    return true
                foreach (e in [v.g, v.g2])
                    if (e != null && e.IsValid())
                        e.Kill()
                if (!v.bs.dead)
                {
                    DungeonCartoon.Fx(v.pos, "fireball_impact", 1.0)
                    DungeonCartoon.Fx(v.pos - Vector(0, 0, 30), "shockwave_b", 1.0)
                    DungeonCartoon.BossSound("impact", null, v.pos)
                    DungeonCartoon.BossHitRadius(v.bs, v.pos, c.blast, c.damage, c.push)
                }
                return false
            })
        }],
    ])
}

// Magma Geyser: under the human farthest from him
function DungeonCartoon::Boss_dl_geyser(s)
{
    local c = s.bt.geyser
    local pos = s.h.GetOrigin()
    local far = null, fd = -1.0
    foreach (p in DungeonCartoon.BossHumans(pos, 2500.0))
    {
        local d = (p.GetOrigin() - pos).LengthSqr()
        if (d > fd)
        {
            fd = d
            far = p
        }
    }
    if (far == null)
        return
    DungeonCartoon.BossSound("rumble", s.h)
    DungeonCartoon.CenterMsg(far, "MAGMA under you - MOVE!", c.warn)
    DungeonCartoon.BossRainOn(s, [far], c.radius, c.warn, c.color, function(bs, spot) {
        DungeonCartoon.BossPillar(bs, spot, "255 160 50", 1.0, 520.0)
        DungeonCartoon.Fx(spot + Vector(0, 0, 10), "fireball_impact", 1.0)
        DungeonCartoon.BossSound("impact", null, spot)
        foreach (p in DungeonCartoon.BossHumans(spot, c.radius))
            if (fabs(p.GetOrigin().z - spot.z) < 120.0)
            {
                DungeonCartoon.BossHurt(bs, p, c.damage, 0.0, spot)
                if (p.IsAlive() && !DungeonCartoon.IsKnockbackImmune(p))
                    p.SetAbsVelocity(Vector(0, 0, c.lift))
            }
    })
    DungeonCartoon.BossAct(s, "geyser", "melee_unarmed_smash", 1.4, [])
}

// Firestorm Spiral: arms of fire turning round him
function DungeonCartoon::Boss_dl_spiral(s)
{
    local c = s.bt.spiral
    local arms = DungeonCartoon.BossByPhase(c.arms, s)
    local st = { a0 = RandomFloat(0.0, 360.0), next = 0.0, fx = 0.0, hit = {} }
    DungeonCartoon.BossTell(s, 0.8)
    DungeonCartoon.BossSound("cast", s.h)
    DungeonCartoon.BossAct(s, "spiral", "melee_unarmed_idle", 0.8 + c.time, [], function(s, t, dt) {
        if (t < 0.8)
            return
        local now = Time()
        local pos = s.h.GetOrigin()
        local ang0 = st.a0 + (t - 0.8) * c.spin
        if (now >= st.fx)
        {
            st.fx = now + 0.15
            for (local k = 0; k < arms; k++)
            {
                local a = (ang0 + k * 360.0 / arms) * 0.01745329
                for (local r = 140.0; r <= c.reach; r += 170.0)
                    DungeonCartoon.BossGlow(pos + Vector(cos(a) * r, sin(a) * r, 50), c.color, 0.6, 0.2, 230)
            }
        }
        if (now < st.next)
            return
        st.next = now + c.every
        foreach (p in DungeonCartoon.BossHumans(pos, c.reach))
        {
            local o = p.GetOrigin() - pos
            local pa = atan2(o.y, o.x) * 57.29578
            local l = sqrt(o.x * o.x + o.y * o.y)
            for (local k = 0; k < arms; k++)
            {
                local da = (pa - (ang0 + k * 360.0 / arms)) % 360.0
                if (da < 0.0) da += 360.0
                if (da > 180.0) da -= 360.0
                if (fabs(da) * 0.01745329 * l <= c.width)
                {
                    DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
                    break
                }
            }
        }
    })
}

// Scorched Trail: he strides at someone, the ground burning behind him
function DungeonCartoon::Boss_dl_trail(s)
{
    local c = s.bt.trail
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    local st = { next = 0.0 }
    DungeonCartoon.BossTell(s, 0.5)
    DungeonCartoon.BossSound("cast", s.h)
    DungeonCartoon.BossAct(s, "trail", s.bt.run, c.time, [], function(s, t, dt) {
        if (!tg.IsValid() || !tg.IsAlive())
            return
        local now = Time()
        DungeonCartoon.BossWalk(s, tg, tg.GetOrigin(), s.speed * c.speed, dt, now)
        if (now >= st.next)
        {
            st.next = now + c.drop
            DungeonCartoon.DemonFirePool(s, s.h.GetOrigin(), c.patch, c.life, c.every, c.damage)
        }
    })
}

// ============================================================================= phase 2: the circles, the curses
DC_EveryRound(function() { DungeonCartoon.DemonCircles <- {} })   // a boss's idx -> its circles' state while they're awake

function DungeonCartoon::BossWhen_CirclesAsleep(s)
{
    return !(s.idx in DungeonCartoon.DemonCircles)
}

// Summoning Circles: both circles wake - every `gap` s each spits out imps, unless a human stands on it
function DungeonCartoon::Boss_dl_circles(s)
{
    local c = s.bt.circles
    local spots = DungeonCartoon.DemonSpots(s, "circle")
    DungeonCartoon.DemonCircles[s.idx] <- true
    DungeonCartoon.BossSound("roar", s.h)
    foreach (sp in spots)
    {
        DungeonCartoon.BossRing(sp, c.radius, c.waves * c.gap + 1.0, DungeonCartoon.AoeCfg.palYellow, 12)   // (2026-10-20: yellow - stand on it - was purple "200 60 255")
        DungeonCartoon.BossGlow(sp + Vector(0, 0, 30), DungeonCartoon.AoeCfg.palYellow, 1.6, c.waves * c.gap + 1.0, 200)
    }
    DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.waves * c.gap + 1.5, { bs = s, spots = spots, wave = 0, nextAt = Time() + 1.0 }, function(v) {
        local s = v.bs
        if (s.dead || v.wave >= c.waves)
        {
            if (s.idx in DungeonCartoon.DemonCircles)
                delete DungeonCartoon.DemonCircles[s.idx]
            return false
        }
        if (Time() < v.nextAt)
            return true
        v.nextAt = Time() + c.gap
        v.wave++
        local each = DungeonCartoon.BossByPhase(c.each, s)
        local room = c.max - DungeonCartoon.BossMinionsAlive(s, "Imp")
        foreach (sp in v.spots)
        {
            if (DungeonCartoon.BossHumans(sp, c.radius).len() > 0)
            {
                DungeonCartoon.Fx(sp + Vector(0, 0, 20), "gnoll_spell", 0.6)   // (held shut by someone standing on it)
                continue
            }
            DungeonCartoon.Fx(sp + Vector(0, 0, 20), "fireball_impact", 0.8)
            for (local k = 0; k < each && room > 0; k++)
            {
                room--
                local a = RandomFloat(0.0, 6.283)
                DungeonCartoon.DemonImp(s, sp + Vector(cos(a) * 60.0, sin(a) * 60.0, 0))
            }
        }
        return true
    })
}

// An imp: a little demon that runs at the nearest human and claws (the boss's own model, small)
function DungeonCartoon::DemonImp(s, pos)
{
    local c = s.bt.circles.imp
    local humans = DungeonCartoon.CountHumansAlive()
    local hp = c.hpBase + c.hpPerHuman * ((humans > 1) ? humans - 1 : 0)
    local m = DungeonCartoon.SpawnBossMinion(s, pos, "Imp", hp, c.speed, c.scale, c.color, function(m, now, dt) {
        local c = m.boss.bt.circles.imp
        if (now - m.bornAt > c.life)
        {
            m.hp = 0.0
            DungeonCartoon.BossMinionDie(m, false)
            return
        }
        local pos = m.h.GetOrigin()
        local tg = DungeonCartoon.BossNearestHuman(pos, 2500.0)
        if (tg == null)
            return
        if ((tg.GetOrigin() - pos).Length() <= c.reach)
        {
            if (now >= m.nextHit)
            {
                m.nextHit = now + c.every
                DungeonCartoon.BossHurt(m.boss, tg, c.damage, 150.0, pos)
            }
            return
        }
        m.cfg.speed = c.speed
        DungeonCartoon.BossMinionChase(m, tg, dt)
    })
    if (m != null)
        m.bornAt <- Time()
    return m
}

// Mark of Doom: marked humans explode `mark` s later - everyone near them is hurt too
function DungeonCartoon::Boss_dl_doom(s)
{
    local c = s.bt.doom
    local n = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.count, s), c.perHumans)
    local picks = DungeonCartoon.BossPickSome(s, n, 1800.0)
    if (picks.len() == 0)
        return
    DungeonCartoon.BossSound("cast", s.h)
    foreach (p in picks)
    {
        DungeonCartoon.BossMarkOn(s, p, c.color, c.mark, 0.8)
        DungeonCartoon.CenterMsg(p, "MARK OF DOOM - you explode in " + c.mark.tointeger() + "s: GET AWAY FROM EVERYONE!", c.mark)
        DungeonCartoon.RunOverTime(p.GetOrigin(), c.mark + 0.3, { bs = s, p = p, ring = 0.0 }, function(v) {
            if (v.bs.dead || !v.p.IsValid() || !v.p.IsAlive())
                return false
            local now = Time()
            if (now - v.started < c.mark)
            {
                if (now >= v.ring)
                {
                    v.ring = now + 1.0
                    DungeonCartoon.BossRing(v.p.GetOrigin(), c.radius, 1.0, c.color, 10)
                }
                return true
            }
            local at = v.p.GetOrigin()
            DungeonCartoon.Fx(at + Vector(0, 0, 30), "fireball_impact", 1.0)
            DungeonCartoon.Fx(at + Vector(0, 0, 8), "shockwave_b", 1.0)
            DungeonCartoon.BossSound("impact", null, at)
            DungeonCartoon.BossHitRadius(v.bs, at, c.radius, c.damage, c.push)
            return false
        })
    }
    DungeonCartoon.BossAct(s, "doom", "melee_2h_attack", 1.6, [])
}

// Curse of Flames: one human burns - and the curse jumps to anyone who comes close to them
function DungeonCartoon::Boss_dl_cursefire(s)
{
    local c = s.bt.cursefire
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    DungeonCartoon.BossSound("cast", s.h)
    DungeonCartoon.DemonCurseFire(s, tg, c.time, 1)
    DungeonCartoon.BossAct(s, "cursefire", "melee_2h_attack", 1.6, [])
}

function DungeonCartoon::DemonCurseFire(s, p, time, n)
{
    local c = s.bt.cursefire
    if (!("cursed" in s))
        s.cursed <- {}
    if ((p in s.cursed) && s.cursed[p] > Time())
        return false
    s.cursed[p] <- Time() + time
    DungeonCartoon.BossMarkOn(s, p, c.color, time, 0.6, 60.0)
    DungeonCartoon.CenterMsg(p, "CURSE OF FLAMES - you burn, and it spreads to anyone near you!", 2.0)
    DungeonCartoon.RunOverTime(p.GetOrigin(), time + 0.2, { bs = s, p = p, next = 0.0, n = n }, function(v) {
        local now = Time()
        if (v.bs.dead || !v.p.IsValid() || !v.p.IsAlive() || now - v.started >= time)
            return false
        if (now < v.next)
            return true
        v.next = now + c.every
        DungeonCartoon.BossDamagePlayer(v.p, c.damage)
        DungeonCartoon.Fx(v.p.GetOrigin() + Vector(0, 0, 40), "fireball_impact", 0.4)
        if (v.n < c.max)
            foreach (o in DungeonCartoon.BossHumans(v.p.GetOrigin(), c.spread))
                if (o != v.p && DungeonCartoon.DemonCurseFire(v.bs, o, time, v.n + 1))
                    v.n++
        return true
    })
    return true
}

// ============================================================================= the ultimate
// APOCALYPSE METEOR: a giant meteor comes down on the middle of the arena - everyone in the open is hit; whoever stands
// in a ritual pillar's shadow (behind it, as seen from the middle) is safe. The shadows are shown in green.
function DungeonCartoon::BossUlt_demon(s)
{
    local u = s.bt.ult
    local warn = DungeonCartoon.BossByPhase(u.warn, s)
    local center = s.home
    local pillars = DungeonCartoon.DemonSpots(s, "pillar")
    // the shadows: a few green glows behind each pillar, away from the middle
    foreach (pp in pillars)
    {
        local d = pp - center
        d.z = 0
        local l = d.Length()
        if (l < 1.0)
            continue
        d = d * (1.0 / l)
        for (local r = 90.0; r <= 330.0; r += 80.0)
            DungeonCartoon.BossGlow(pp + d * r + Vector(0, 0, 14), u.safe, 0.7, warn, 230)
    }
    DungeonCartoon.BossRing(center, 700.0, warn, u.color, 20)
    DungeonCartoon.BossShake(center, 6.0, 3000.0, warn)
    DungeonCartoon.BossSound("rumble", null, center)
    local rock = DungeonCartoon.BossGlow(center + Vector(0, 0, 1800), u.color, 4.0, warn + 0.3, 255)
    DungeonCartoon.BossAct(s, "ult", "melee_2h_attack", warn + 0.4, [
        [warn, function(s) {
            DungeonCartoon.BossSound("impact", null, center)
            DungeonCartoon.BossShake(center, 20.0, 4000.0, 1.5)
            DungeonCartoon.Fx(center + Vector(0, 0, 20), "fireball_impact", 1.5)
            DungeonCartoon.Fx(center + Vector(0, 0, 8), "shockwave", 2.0)
            foreach (p in DungeonCartoon.BossHumans(center, u.reach))
            {
                if (DungeonCartoon.DemonShadowed(p.GetOrigin(), center, pillars, u.shadow))
                {
                    DungeonCartoon.CenterMsg(p, "SAFE - the pillar took it!", 1.5)
                    continue
                }
                DungeonCartoon.BossHurt(s, p, u.damage, u.push, center)
            }
        }],
    ], function(s, t, dt) {
        if (rock != null && rock.IsValid())
            rock.SetAbsOrigin(center + Vector(0, 0, 1800.0 * (1.0 - t / warn)))
    }, function(s) {
        if (!s.dead && !s.cancelling)
            DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// (round 42) HELLSTORM: waves of fireballs on every human near - a ring under each, then it lands
function DungeonCartoon::BossUlt_demon_hearts(s)
{
    local u   = s.ultNow
    local hum = DungeonCartoon.CountHumansAlive()
    local n   = u.count + hum / u.perHumans
    if (n > u.max) n = u.max
    local k   = (s.phase < u.speed.len()) ? s.phase : u.speed.len() - 1
    local spd = u.speed[k]
    local hp  = u.hpBase + u.hpPerHuman * ((hum > 1) ? hum : 1)
    local center = s.h.GetOrigin()
    local st  = { hearts = [], done = false }
    local a0  = RandomFloat(0.0, 6.2831853)
    for (local i = 0; i < n; i++)
    {
        local a = a0 + i * 6.2831853 / n
        local spot = DungeonCartoon.BossLandSpot(s, center, center + Vector(cos(a) * u.dist, sin(a) * u.dist, 0))
        local o = DungeonCartoon.BossObject(s, spot + Vector(0, 0, u.lift), u.model, "Burning Heart", hp, u.scale, u.color)
        if (o == null)
            continue
        s.ultEnts.append(o.h)
        st.hearts.append(o)
        DungeonCartoon.BossPillar(s, spot, u.color, 1.5, 300.0)
    }
    local T = u.dist / spd + 3.0
    DungeonCartoon.BossAct(s, "ult", null, T, [], function(s, t, dt) {
        local here = s.h.GetOrigin()
        local left = 0
        foreach (o in st.hearts)
        {
            if (o.dead || !o.h.IsValid() || o.hp <= 0.0)
                continue
            local p = o.h.GetOrigin()
            local v = Vector(here.x - p.x, here.y - p.y, 0)
            local d = v.Length()
            if (d <= u.reach)
            {
                // it reached him: it bursts on everyone, he heals
                DungeonCartoon.BossObjectDie(o, false)
                DungeonCartoon.BossSound("impact", null, here)
                DungeonCartoon.Fx(here + Vector(0, 0, 60), "fireball_impact", 1.2)
                s.hp = (s.hp + s.maxhp * u.heal < s.maxhp) ? s.hp + s.maxhp * u.heal : s.maxhp
                foreach (h in DungeonCartoon.BossHumans(here, 3000.0))
                {
                    DungeonCartoon.BossHurt(s, h, u.burst, u.push, here)
                    DungeonCartoon.CenterMsg(h, "A HEART REACHED HIM - it burst, and he healed!", 1.5)
                }
                continue
            }
            left++
            o.h.SetAbsOrigin(p + v * (spd * dt / d))
        }
        if (left == 0 && !st.done)
        {
            st.done = true
            s.act.total = t + 0.3   // (all gone - done early)
        }
        local tl = T - t
        s.ultTag <- "INVULNERABLE - DESTROY THE HEARTS: " + left + " LEFT"
    }, function(s) {
        foreach (o in st.hearts)
            if (!o.dead)
                DungeonCartoon.BossObjectDie(o, false)
        if (s.dead)
            return
        DungeonCartoon.BossExhaust(s, u.tired)
    })
}

function DungeonCartoon::BossUlt_demon_storm(s)
{
    local u = s.ultNow
    local waves = DungeonCartoon.BossByPhase(u.waves, s)
    local total = 0.6 + waves * u.gap + u.delay + 0.4
    local events = []
    for (local w = 0; w < waves; w++)
        events.append([0.6 + w * u.gap, function(s) {
            DungeonCartoon.BossSound("cast", s.h)
            DungeonCartoon.BossRainOn(s, DungeonCartoon.BossEveryone(s, 3000.0, ("max" in u) ? u.max : 40), u.radius, u.delay, u.color, function(bs, spot) {
                DungeonCartoon.Fx(spot + Vector(0, 0, 10), "fireball_impact", 0.8)
                DungeonCartoon.BossSound("impact", null, spot)
                foreach (p in DungeonCartoon.BossHumans(spot, u.radius))
                    if (fabs(p.GetOrigin().z - spot.z) < 120.0)
                        DungeonCartoon.BossHurt(bs, p, u.damage, u.push, spot)
            })
        }])
    DungeonCartoon.BossShake(s.h.GetOrigin(), 5.0, 3000.0, total)
    DungeonCartoon.BossAct(s, "ult", "melee_2h_attack", total, events, null, function(s) {
        if (!s.dead && !s.cancelling)
            DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// Is `pos` in a pillar's shadow from `center`: a pillar between them, the line passing within `shadow` of it?
function DungeonCartoon::DemonShadowed(pos, center, pillars, shadow)
{
    local d = pos - center
    d.z = 0
    local L = d.Length()
    if (L < 1.0)
        return false
    foreach (pp in pillars)
    {
        local o = pp - center
        o.z = 0
        local t = (o.x * d.x + o.y * d.y) / L   // (how far along the line the pillar is)
        if (t <= 0.0 || t >= L)
            continue
        local px = d.x / L * t, py = d.y / L * t
        if ((o.x - px) * (o.x - px) + (o.y - py) * (o.y - py) <= shadow * shadow)
            return true
    }
    return false
}
