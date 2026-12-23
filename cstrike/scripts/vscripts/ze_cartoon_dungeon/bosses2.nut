// =============================================================================
// Bosses2.nut - the new area's three bosses. Included by MapManager.nut
// (after Bosses.nut - they use its whole fight system: acts, phases,
// ultimates, posture, long reach, the health bar).
//
//   The Frost Golem   (two ice axes)       frost_golem_boss.mdl   dc_boss_spawn_frost
//   The Black Knight  (sword and shield)   black_knight_boss.mdl  dc_boss_spawn_knight
//   The Clanker       (fists, electric)    clanker_boss.mdl       dc_boss_spawn_clanker
//
// HAMMER: the same as the first three (see Bosses.nut) - an info_target where
// it rises, and a trigger to start it:
//     OnStartTouch -> mapmanager -> CallScriptFunction -> DC_BossFrost
//                                                        (DC_BossKnight / DC_BossClanker)
// relays dc_boss_frost_start / dc_boss_frost_dead etc. Admins: !dc boss frost|knight|clanker
//
// All three are HARD: more health, three phase changes (so three ultimates,
// each harder than the last), and each has something of its own:
//
// THE FROST GOLEM - FROSTBITE: his hits (and his cold) build frostbite on you;
//   at 100% you're FROZEN SOLID for a moment. Stay near him and his chilling
//   aura builds it too. Frost Elementals shield him while they live (he takes
//   much less damage) - kill them. Ultimate: BLIZZARD GALE - a gale from one side
//   (it turns): out in it you freeze and get shoved; behind cover you thaw.
// THE BLACK KNIGHT - when he stands with his shield raised, hits from in front
//   barely hurt and shots are sent back at you. Hit him right after he swings,
//   while he walks, or from behind. Only right-click specials break his posture.
//   Ultimate: THE BLACK SIEGE - rows of giant swords fall across the arena, one
//   after another - find the gap in each row.
// THE CLANKER - CONDUCTIVE: his lightning jumps from you to everyone standing
//   near you - spread out. His vents blast steam behind him after big attacks.
//   Ultimate: ASSEMBLY LINE - the floor becomes conveyor belts that carry you
//   into presses slamming across them - hop belts (they reverse later).
// =============================================================================

// ------------------------------------------------------------ what their attacks are called
foreach (id, m in {
    // The Frost Golem
    fg_cleave   = { name = "Frost Cleave", basic = true }
    fg_combo    = { name = "Twin Axes", basic = true }
    fg_avalanche = { name = "Avalanche",         hint = "ice bursts out in front of him - JUMP it or get out of the cone!" }
    fg_spikes   = { name = "Glacial Pursuit",    hint = "ice spikes chase you - sidestep them!" }
    fg_breath   = { name = "Frost Breath",       hint = "get BEHIND him or out of reach!" }
    fg_prison   = { name = "Ice Prison",         hint = "marked players: get out of your ring before it freezes!" }
    fg_slide    = { name = "Glacial Slide",      hint = "he slides across the ice and bounces - get off the red line!" }
    fg_stomp    = { name = "Frozen Ground",      hint = "JUMP when his foot comes down!" }
    fg_elementals = { name = "Frost Elementals", hint = "kill them - he's shielded while they live!" }
    fg_blizzard = { name = "Bouncing Hail",      hint = "hailstones bounce along the lines - get off the path!" }
    fg_snowball = { name = "Rolling Snowball",   hint = "it grows as it rolls - get out of its way!" }
    fg_tomb     = { name = "Frozen Tomb",        hint = "someone's frozen in ice - BREAK THEM OUT!" }
    fg_nova     = { name = "Shatter Nova",       hint = "the crystals burst into shards - stand between them!" }
    fg_whiteout = { name = "Whiteout",           hint = "you can't see - keep moving, icicles are falling!" }
    fg_creep    = { name = "Creeping Frost",     hint = "the cold clouds follow you - keep away from them!" }
    // The Black Knight
    bk_slash    = { name = "Sword Strike", basic = true }
    bk_combo    = { name = "Relentless Blade",   hint = "a long combo - back off and wait for it to end!" }
    bk_thrust   = { name = "Lunging Thrust",     hint = "get off the red line!" }
    bk_bash     = { name = "Shield Bash",        hint = "it stuns - and his sword follows!" }
    bk_daggers  = { name = "Shadow Blades",      hint = "they fly one after another - keep strafing!" }
    bk_leap     = { name = "Falling Star",       hint = "leave the red ring - then JUMP the dark wave!" }
    bk_riposte  = { name = "Riposte Stance",     hint = "DON'T hit him from the front - he counters! Go behind him." }
    bk_challenge = { name = "Knight's Challenge", hint = "a duel - the challenger fights, everyone else stays OUT of the circle!" }
    bk_legion   = { name = "Phantom Blades",     hint = "ghost knights by many of you slash what's in FRONT - get BEHIND them!" }
    bk_standard = { name = "Dark Standard",      hint = "he's warded near his standard - DESTROY IT or lure him away!" }
    bk_shield   = { name = "Shield Throw",       hint = "it bounces from one of you to the next - SPREAD OUT!" }
    bk_cavalry  = { name = "Spectral Cavalry",   hint = "riders charge down the red lanes - get out of them!" }
    bk_oath     = { name = "Oath of Vengeance",  hint = "the sworn one must HIT HIM in time - or pay for it!" }
    bk_crescent = { name = "Crescent Wave",      hint = "a dark crescent sweeps out - get to his SIDES!" }
    // The Clanker
    ck_punch    = { name = "Shock Punch", basic = true }
    ck_kick     = { name = "Piston Kick", basic = true }
    ck_rocket   = { name = "Rocket Fist",        hint = "it leaves a live wire where it lands!" }
    ck_laser    = { name = "Targeting Laser",    hint = "the red dot chases you - keep running!" }
    ck_grid     = { name = "Static Floor",       hint = "RED squares get zapped - stand on a GREEN one!" }
    ck_arc      = { name = "Arc Discharge",      hint = "marked players: get AWAY from your team - it chains!" }
    ck_drones   = { name = "Scrap Drones",       hint = "they explode - kill them or keep away!" }
    ck_emp      = { name = "EMP Burst",          hint = "JUMP the ring - it shuts off your abilities!" }
    ck_overclock = { name = "Overclock",         hint = "he's fast now - survive it, he OVERHEATS after!" }
    ck_barrage  = { name = "Polarity",           hint = "RED and BLUE charges - keep away from your OWN colour!" }
    ck_mines    = { name = "Magnet Mines",       hint = "they pull you in, then blow - run against the pull!" }
    ck_tesla    = { name = "Tesla Coils",        hint = "don't cross the lightning between them - destroy the coils!" }
    ck_saws     = { name = "Buzzsaws",           hint = "they bounce off the walls - JUMP them!" }
    ck_capacitor = { name = "Capacitor",         hint = "everything you hit him with comes back as a blast - choose!" }
    ck_net      = { name = "Electro Net",        hint = "someone's netted and live - everyone else KEEP AWAY from them!" }
})
    DungeonCartoon.BossMoves[id] <- m

// ------------------------------------------------------------ the three
DungeonCartoon.BossTypes.frost <- {
    name = "The Frost Golem", short = "FROST GOLEM"
    intro = "THE COLD... TAKES... EVERYTHING."
    model = "models/dungeon_cartoon_models/characters/frost_golem_boss.mdl"
    hpBase = 810.0, hpPerHuman = 558.0, dmgScale = 0.9   // (2026-10-20: x0.9 - the user: "10% less damage and less HP")
    scale = 1.1, radius = 60.0, height = 150.0
    speed = 165.0
    keepDist = 150.0
    gap = [1.0, 1.8]
    idle = "melee_2h_idle", walk = "walking_a", run = "running_a", ready = "melee_2h_idle"
    hit = "hit_a", death = "death_a", deathPose = "death_a_pose"
    tick = true, onHurt = true, onDamaged = true, tagFn = true // (its own mechanics - BossTick_frost etc. below)
    attacks = [
        { id = "fg_cleave",    w = 3, min = 0.0,   max = 220.0,  cd = 0.0,  phase = 0 }
        { id = "fg_combo",     w = 2, min = 0.0,   max = 240.0,  cd = 5.0,  phase = 0 }
        { id = "fg_avalanche", w = 3, min = 0.0,   max = 700.0,  cd = 9.0,  phase = 0 }
        { id = "fg_spikes",    w = 3, min = 250.0, max = 1400.0, cd = 10.0, phase = 0, any = true, crowd = 6 }
        { id = "fg_breath",    w = 3, min = 0.0,   max = 550.0,  cd = 12.0, phase = 0 }
        { id = "fg_stomp",     w = 2, min = 0.0,   max = 600.0,  cd = 14.0, phase = 1 }
        { id = "fg_prison",    w = 3, min = 0.0,   max = 1600.0, cd = 18.0, phase = 1, crowd = 6 }
        { id = "fg_blizzard",  w = 2, min = 0.0,   max = 1800.0, cd = 16.0, phase = 0, crowd = 4 }
        { id = "fg_slide",     w = 3, min = 300.0, max = 1400.0, cd = 11.0, phase = 0, any = true }
        { id = "fg_elementals", w = 6, min = 0.0,  max = 3000.0, cd = 30.0, phase = 1, when = "NoElementals" }
        { id = "fg_snowball", w = 3, min = 250.0, max = 1500.0, cd = 11.0, phase = 0, any = true }
        { id = "fg_tomb",    w = 3, min = 0.0,   max = 900.0,  cd = 17.0, phase = 0, when = "TwoHumans" }
        { id = "fg_nova",    w = 3, min = 0.0,   max = 1000.0, cd = 14.0, phase = 0 }
        { id = "fg_whiteout", w = 2, min = 0.0,  max = 2000.0, cd = 24.0, phase = 2 }
        { id = "fg_creep",   w = 2, min = 0.0,   max = 1500.0, cd = 20.0, phase = 1 }
    ]
    phases = [
        { at = 0.70, scale = 1.18, speed = 1.1,  gap = 0.85, rate = 1.1,  color = "205 228 255",
          shout = "WINTER... DOES NOT... END." }
        { at = 0.40, scale = 1.26, speed = 1.2,  gap = 0.7,  rate = 1.2,  color = "175 208 255", glow = "120 190 255",
          shout = "FREEZE... AND... SHATTER!" }
        { at = 0.15, scale = 1.35, speed = 1.3,  gap = 0.6,  rate = 1.3,  color = "145 188 255", glow = "80 170 255",
          shout = "ALL... WILL... BE... STILL." }
    ]
    // FROSTBITE: each hit of his builds it (frost below, per attack); at 100 you're
    // frozen solid for `freeze` s and take `burst`; then `immune` s before it builds
    // again. It melts at `decay` a second once `hold` s pass without more.
    frostbite = { freeze = 1.6, burst = 16.2, immune = 3.0, decay = 14.0, hold = 1.5, color = "140 200 255" }
    // Chilling aura: humans this close build frostbite (a second) and are a little slowed
    aura   = { radius = [240.0, 260.0, 300.0, 340.0], perSec = 9.0, slow = 0.85, every = 0.5 }
    cleave = { range = 220.0, angle = 80.0, damage = 26.0, push = 450.0, at = 0.40, frost = 25.0 }
    combo  = { range = 230.0, angle = 70.0, damage = 13.0, hits = [0.25, 0.50, 0.78], push = [200.0, 200.0, 600.0], lunge = 60.0, frost = 15.0 }
    // Avalanche: both axes slam - ice bursts out along the ground in a cone, row by row
    // (jump each row as it passes, or get out of the cone); it leaves frozen ground.
    avalanche = { at = 0.55, cone = 70.0, length = 750.0, rows = 7, delay = 0.1, damage = 24.0, push = 380.0, frost = 35.0,
                  fields = [1, 2, 2, 3] } // frozen patches it leaves (by phase)
    // Glacial Pursuit: a line of ice spikes CHASES each target (faster than you run - sidestep)
    spikes = { at = 0.4, count = [2, 3, 4, 6], perHumans = 4, speed = 420.0, turn = 110.0, every = 0.16, time = 3.0,
               radius = 75.0, damage = 18.0, push = 300.0, frost = 30.0 }
    // Frost Breath: inhales (facing you), then breathes a cone that sweeps across
    breath = { inhale = 1.0, sweep = 110.0, time = 1.8, range = 600.0, width = 20.0, every = 0.2, damage = 6.0, frost = 22.0 }
    // Frozen Ground: raises a foot... the floor around him freezes - anyone ON the ground
    // when it comes down is frozen (jump!)
    stomp  = { at = 0.45, radius = 650.0, damage = 12.0, frost = 60.0 }
    // Ice Prison: rings under several people - still inside when it freezes: encased
    // (frozen), and he leaps onto one of them
    prison = { mark = 2.2, radius = 140.0, min = 1, max = 5, perHumans = 4, freeze = 2.2,
               leap = { windup = 0.35, flight = 0.9, height = 380.0, radius = 220.0, damage = 40.0, push = 650.0 } }
    // Glacial Slide: skates at someone - bounces off walls toward the next (bounces by phase)
    slide  = { windup = 0.8, speed = 780.0, time = 1.3, width = 95.0, damage = 28.0, push = 750.0, frost = 30.0,
               bounces = [1, 2, 2, 3], turn = 0.45 }
    // Frost Elementals: small ice golems that chase humans, chill them, hit them. While
    // any lives he takes `shield` x damage.
    // (2026-10-30 - the user: "their too small to see during the boss": scale 0.59 - was 0.42)
    elementals = { count = [0, 3, 4, 6], perHumans = 4, ring = 300.0, hpBase = 110.0, hpPerHuman = 25.0, speed = 170.0,
                   scale = 0.59, radius = 150.0, perSec = 16.0, slow = 0.75, hitRange = 80.0, damage = 10.8, frost = 20.0,
                   hitEvery = 1.4, shield = 0.4, shatter = 160.0, color = "150 210 255", recall = 25.0 }
    reach  = { radius = 110.0, damage = 14.0, push = 250.0, color = "140 200 255", fx = "frostbolt_impact", sound = "shatter", name = "icicles", frost = 30.0 }
    // Blizzard: icicles on EVERYONE near (a ring under each, then it lands) - a few waves
    // (2026-12-21: Bouncing Hail - was Blizzard, icicles on a ring under everyone) hailstones lobbed at some of them bounce on
    // `bounces` times along the way they flew - their path shown - each bounce hits around it
    blizzard = { volleys = [1, 2, 2, 3], gap = 1.1, perHumans = 4, max = 8, bounces = 3, hop = 280.0, flight = 0.8, hopTime = 0.45,
                 radius = 90.0, damage = 15.0, push = 250.0, frost = 25.0, color = "170 220 255" }
    // ULTIMATE: BLIZZARD GALE (2026-12-21 - the user: "a lot of the ultimates, it's just you standing in a circle" - Absolute
    // Zero's warm braziers were one more circle) a gale sweeps the arena from one side. Out in it frostbite builds fast
    // and it shoves you downwind; behind cover (a wall or a pillar between you and the wind - `shelter` units upwind)
    // you thaw. Blown up against the downwind wall you're PINNED: it hurts. Frozen out in it hurts too. The wind
    // TURNS every `turn` s (`warnTurn` s of warning) - new cover each time. Crouch to brace (half the shove).
    ult = { name = "Blizzard Gale", hint = "a gale sweeps the arena - get BEHIND COVER from the wind; it turns!",
            warn = 1.5, shelter = 260.0, pin = 70.0, warnTurn = 1.2, turnMin = 100.0, turnMax = 200.0, brace = 0.5,
            thaw = 40.0, frozenDps = 8.0, pinDps = 10.0, streaks = 5, streakLen = 260.0, streakSpeed = 1100.0, reach = 1700.0,
            tired = 2.2, scale = 1.4, color = "190 230 255",
            phases = [null, { time = 12.0, cold = 14.0, turn = 4.5, gust = 120.0 },
                            { time = 13.0, cold = 17.0, turn = 4.0, gust = 140.0 },
                            { time = 14.0, cold = 20.0, turn = 3.5, gust = 160.0 }] }
    // (round 13 - more attacks)
    // Rolling Snowball: rolls after someone (turning slowly), growing from r0 to r1 - the bigger, the harder it hits
    snowball = { windup = 0.8, speed = 400.0, time = 4.0, r0 = 50.0, r1 = 160.0, turn = 45.0, damage = [16.0, 40.0], push = 650.0, frost = 35.0 }
    // Frozen Tomb: encases someone; teammates break the ice (its health) - left in it `time` s: it shatters on them
    tomb    = { count = [1, 1, 2, 2], hpBase = 60.0, hpPerHuman = 10.0, time = 5.0, damage = 30.0, color = "150 210 255" }
    // Shatter Nova: crystals round him; they burst - shards fly straight out from each
    nova    = { crystals = [5, 6, 7, 8], ring = 320.0, charge = 2.0, shards = 3, spread = 22.0, speed = 900.0, range = 950.0, radius = 55.0, damage = 15.0, push = 250.0, frost = 25.0 }
    // Whiteout: everyone's screen goes white for `time` s - and icicles fall on them
    whiteout = { time = 4.5, alpha = 205, falls = 3, delay = 1.0, radius = 120.0, damage = 17.0, push = 250.0, frost = 30.0 }
    // Creeping Frost: cold clouds that drift after the nearest human (slower than you walk)
    creep   = { count = [1, 2, 2, 3], radius = 170.0, speed = 120.0, time = 7.0, every = 0.4, frost = 12.0, slow = 0.6, damage = 2.7 }
}

DungeonCartoon.BossTypes.knight <- {
    name = "The Black Knight", short = "BLACK KNIGHT"
    intro = "YOU FACE THE LAST KNIGHT OF THE FALLEN ORDER. EN GARDE."
    model = "models/dungeon_cartoon_models/characters/black_knight_boss.mdl"
    skin = 0 // (skin 1: the red plume - his last phase)
    hpBase = 855.0, hpPerHuman = 585.0, dmgScale = 0.9   // (2026-10-20: x0.9 - the user: "10% less damage and less HP")
    scale = 1.15, radius = 45.0, height = 160.0
    speed = 200.0
    keepDist = 160.0
    gap = [0.7, 1.4]
    idle = "idle_a", walk = "walking_a", run = "running_a", ready = "melee_blocking"
    hit = "hit_a", death = "death_a", deathPose = "death_a_pose"
    basicPosture = 0.0 // KNIGHT'S RESOLVE: basic hits never fill his posture - only right-click specials
    tick = true, onDamaged = true, tagFn = true
    attacks = [
        { id = "bk_slash",   w = 4, min = 0.0,   max = 230.0,  cd = 0.0,  phase = 0 }
        { id = "bk_combo",   w = 3, min = 0.0,   max = 260.0,  cd = 7.0,  phase = 0 }
        { id = "bk_thrust",  w = 3, min = 250.0, max = 750.0,  cd = 7.0,  phase = 0, any = true }
        { id = "bk_bash",    w = 2, min = 0.0,   max = 190.0,  cd = 9.0,  phase = 0 }
        { id = "bk_daggers", w = 3, min = 200.0, max = 1400.0, cd = 10.0, phase = 0, any = true, crowd = 6 }
        { id = "bk_legion",  w = 2, min = 0.0,   max = 1600.0, cd = 15.0, phase = 0, crowd = 4 }
        { id = "bk_leap",    w = 3, min = 400.0, max = 1400.0, cd = 12.0, phase = 1, any = true }
        { id = "bk_riposte", w = 2, min = 0.0,   max = 400.0,  cd = 16.0, phase = 1 }
        { id = "bk_challenge", w = 4, min = 0.0, max = 1200.0, cd = 38.0, phase = 1, when = "NoDuel" }
        { id = "bk_standard", w = 3, min = 0.0,  max = 1500.0, cd = 30.0, phase = 1, when = "NoStandard" }
        { id = "bk_shield",  w = 3, min = 200.0, max = 1100.0, cd = 11.0, phase = 0, any = true, crowd = 5 }
        { id = "bk_cavalry", w = 3, min = 0.0,   max = 1800.0, cd = 15.0, phase = 0, crowd = 5 }
        { id = "bk_oath",    w = 2, min = 0.0,   max = 1500.0, cd = 22.0, phase = 0, when = "NoOath" }
        { id = "bk_crescent", w = 3, min = 150.0, max = 1100.0, cd = 9.0, phase = 0 }
    ]
    phases = [
        { at = 0.70, scale = 1.2,  speed = 1.1,  gap = 0.85, rate = 1.1,  color = "235 225 255",
          shout = "GOOD. YOU ARE WORTHY OF MY BLADE." }
        { at = 0.40, scale = 1.26, speed = 1.18, gap = 0.7,  rate = 1.18, color = "210 190 240", glow = "120 40 200",
          shout = "MY OATH IS BROKEN... AND SO SHALL YOU BE!" }
        { at = 0.15, scale = 1.32, speed = 1.28, gap = 0.55, rate = 1.28, color = "255 170 170", glow = "200 0 60", skin = 1,
          shout = "I WILL NOT FALL AGAIN!" }
    ]
    // His guard: while his shield is raised (see KnightGuardUp), hits from in front are blocked (x blocked);
    // shots from further than `ranged` are sent back at the shooter (x reflect, up to reflectMax).
    guard  = { frontAngle = 75.0, blocked = 0.15, ranged = 280.0, reflect = 0.5, reflectMax = 13.5, specialPosture = 2.0 }
    slash  = { range = 230.0, angle = 80.0, damage = 30.0, push = 500.0, at = 0.40, feint = 0.35, hold = [0.3, 0.8] } // feint: chance he holds the swing
    stab   = { range = 300.0, angle = 22.0, damage = 32.0, push = 600.0, at = 0.45 }
    combo  = { strikes = [3, 4, 5, 5], gap = 0.12, step = 70.0 }
    thrust = { windup = 0.55, speed = 1100.0, length = 480.0, width = 65.0, damage = 34.0, push = 700.0 }
    bash   = { range = 190.0, angle = 70.0, damage = 18.0, push = 350.0, at = 0.45, stun = 1.1, followAt = 0.35 }
    daggers = { at = 0.35, blades = [3, 4, 5, 5], gap = 0.35, speed = 1450.0, range = 1500.0, radius = 55.0, damage = 18.0, push = 250.0,
                color = "150 90 255", targets = [1, 2, 3, 4], perHumans = 4 } // targets: at most, by phase - 1 for every perHumans humans
    leap   = { windup = 0.45, flight = 1.0, height = 420.0, radius = 230.0, damage = 38.0, push = 650.0,
               wave = { speed = 600.0, reach = 750.0, width = 55.0, damage = 20.0, push = 350.0, color = "130 50 220", points = 16, beamWidth = 12.0 } }
    // Riposte Stance: hit him from the front with a melee hit and he counters that
    // person at once. From behind, you break his stance.
    riposte = { hold = 2.6, range = 260.0, frontAngle = 80.0, counter = { damage = 42.0, push = 800.0, stun = 1.0 }, broken = 1.8 }
    // Knight's Challenge: he challenges one human to a duel in a dark circle. Everyone
    // else is thrown out of it and can't hurt him. The challenger hurts him extra. Leave
    // the circle and you're dragged back.
    challenge = { time = 8.0, radius = 400.0, outside = 7.2, outsidePush = 600.0, coward = 27.0, bonus = 1.5, heal = 0.04,
                  gap = 0.6, reward = 2.0, color = "255 50 30" } // gap: x his pause between attacks during the duel
    // Oathbreaker (his last two phases): his strikes leave black flames on the ground
    flame  = { from = 2, radius = 90.0, life = 4.0, every = 0.5, damage = 6.3 }
    reach  = { radius = 110.0, damage = 18.0, push = 350.0, color = "150 80 230", fx = "sword_impact", sound = "block", name = "shadow swords" }
    // Phantom Legion: ghost knights appear beside up to `max` humans (1 per perHumans) -
    // each marked with a ring - and strike a moment later. Get out of your ring.
    // (2026-12-21: Phantom Blades - was a ring under each to leave) a ghost knight by each of them slashes everything in FRONT of it
    legion = { perHumans = 3, max = [3, 4, 6, 8], mark = 1.4, range = 270.0, angle = 65.0, damage = 26.0, push = 450.0, color = "150 90 255", alpha = 150 }
    // ULTIMATE: LAST LIGHT (round 22; 2026-12-20 - the user: the ultimates were all "stand in a circle" - the pools of light
    // were one more of them) - the arena goes dark and his blade flares, again and again. GOLD: turn your back on him (or
    // keep a pillar between you) - anyone looking at him is blinded and burnt. PURPLE (from phase 2): face him - shadows
    // strike the backs of anyone looking away. `cone`: how far off him (degrees) still counts as looking at him.
    ult = { name = "Last Light", hint = "his blade FLARES - turn your BACK on GOLD, FACE him on PURPLE!",
            damage = 30.0, push = 250.0, tired = 2.2, scale = 1.35, cone = 75.0, range = 3000.0,
            blind = { color = [255, 240, 200], alpha = 250, fade = 0.9, hold = 0.5 }, slow = 0.6, slowTime = 1.5,
            gold = "255 215 90", purple = "160 70 255",
            dark = { color = [14, 0, 30], alpha = 205, step = 10, max = 240 },   // (round 26: each Last Light darker than the last, up to max; round 30 - the user: darker, 230-240 at most (255 = black): 205, 215, 225, 235, 240)
            phases = [null, { flares = 3, time = 3.0, gap = 1.0, facing = 0.0 },
                            { flares = 4, time = 2.6, gap = 0.9, facing = 0.4 },
                            { flares = 5, time = 2.2, gap = 0.8, facing = 0.5 }] }
    // (round 13 - more attacks)
    // Dark Standard: planted near him - while he's within `radius` of it he takes x guard damage. Destroy it.
    standard = { hpBase = 150.0, hpPerHuman = 30.0, radius = 520.0, guard = 0.5, time = 20.0, color = "130 40 200" }
    // Shield Throw: thrown at someone (straight - sidestep it); it bounces on to the nearest other human within `jump`
    shield  = { at = 0.4, bounces = [2, 3, 4, 5], speed = 1150.0, jump = 650.0, radius = 60.0, damage = 22.0, push = 350.0, color = "180 140 255" }
    // Spectral Cavalry: riders charge down lanes (one through each of a few humans), one after another
    cavalry = { lanes = [2, 3, 3, 4], width = 140.0, warn = 1.3, speed = 1400.0, length = 2200.0, stagger = 0.35, damage = 30.0, push = 700.0, color = "150 90 255", alpha = 150 }
    // Oath of Vengeance: the sworn one must hit him `hits` times within `time` s - or takes `damage`
    oath    = { time = 7.0, hits = 3, damage = 45.0, reward = 0.025, color = "255 200 60" }
    // Crescent Wave: a crescent (arc deg wide) sweeps out in front of him - the waves come one after another
    crescent = { at = 0.45, waves = [1, 2, 2, 3], arc = 120.0, speed = 720.0, reach = 1100.0, width = 50.0, damage = 26.0, push = 450.0, color = "150 70 255", points = 9, gap = 0.55 }
}

DungeonCartoon.BossTypes.clanker <- {
    name = "The Clanker", short = "CLANKER"
    intro = "SYSTEMS ONLINE. HOSTILES DETECTED. BEGINNING EXTERMINATION."
    model = "models/dungeon_cartoon_models/characters/clanker_boss.mdl"
    skin = 0 // (skin 1: the other paint and blue eyes - his last phase)
    hpBase = 810.0, hpPerHuman = 558.0, dmgScale = 0.9   // (2026-10-20: x0.9 - the user: "10% less damage and less HP")
    scale = 1.25, radius = 50.0, height = 150.0
    speed = 175.0
    keepDist = 140.0
    gap = [0.9, 1.6]
    idle = "melee_unarmed_idle", walk = "walking_a", run = "running_a", ready = "melee_unarmed_idle"
    hit = "hit_a", death = "death_a", deathPose = "death_a_pose"
    tick = true, tagFn = true
    attacks = [
        { id = "ck_punch",   w = 3, min = 0.0,   max = 200.0,  cd = 0.0,  phase = 0 }
        { id = "ck_kick",    w = 2, min = 0.0,   max = 200.0,  cd = 5.0,  phase = 0 }
        { id = "ck_rocket",  w = 3, min = 300.0, max = 1400.0, cd = 8.0,  phase = 0, any = true }
        { id = "ck_laser",   w = 3, min = 0.0,   max = 1500.0, cd = 14.0, phase = 0, crowd = 6 }
        { id = "ck_barrage", w = 2, min = 0.0,   max = 1800.0, cd = 15.0, phase = 0, crowd = 4 }
        { id = "ck_grid",    w = 3, min = 0.0,   max = 900.0,  cd = 15.0, phase = 0 }
        { id = "ck_arc",     w = 3, min = 0.0,   max = 1500.0, cd = 13.0, phase = 1, crowd = 6 }
        { id = "ck_drones",  w = 5, min = 0.0,   max = 3000.0, cd = 28.0, phase = 1, when = "NoDrones" }
        { id = "ck_emp",     w = 2, min = 0.0,   max = 700.0,  cd = 16.0, phase = 0 }
        { id = "ck_overclock", w = 3, min = 0.0, max = 3000.0, cd = 30.0, phase = 1, when = "NotOverclocked" }
        { id = "ck_mines",   w = 3, min = 0.0,   max = 1500.0, cd = 14.0, phase = 0, crowd = 5 }
        { id = "ck_tesla",   w = 2, min = 0.0,   max = 1500.0, cd = 26.0, phase = 1, when = "NoCoils" }
        { id = "ck_saws",    w = 3, min = 0.0,   max = 1300.0, cd = 11.0, phase = 0 }
        { id = "ck_capacitor", w = 2, min = 0.0, max = 700.0,  cd = 22.0, phase = 1, when = "NoCapacitor" }
        { id = "ck_net",     w = 3, min = 200.0, max = 1200.0, cd = 12.0, phase = 0, any = true }
    ]
    phases = [
        { at = 0.70, scale = 1.3,  speed = 1.1,  gap = 0.85, rate = 1.1,  color = "255 235 200",
          shout = "DAMAGE DETECTED. REROUTING POWER." }
        { at = 0.40, scale = 1.36, speed = 1.2,  gap = 0.7,  rate = 1.2,  color = "255 220 150", glow = "255 200 40",
          shout = "WARNING: CORE TEMPERATURE CRITICAL. ...IRRELEVANT." }
        { at = 0.15, scale = 1.42, speed = 1.3,  gap = 0.55, rate = 1.3,  color = "200 230 255", glow = "80 180 255", skin = 1,
          shout = "ALL LIMITERS REMOVED. MAXIMUM OUTPUT." }
    ]
    // CONDUCTIVE: his electric hits jump from whoever is hit to everyone within
    // `radius` of them (x `falloff` each jump, up to `jumps`).
    // (round 44 - 64 players: a volley - one attack's shocks - hits each human once; maxZaps: the beams drawn for it)
    chain  = { radius = 230.0, falloff = 0.7, jumps = 4, color = "255 240 120", maxZaps = 12 }
    // Vents: after his big attacks, steam blasts out behind him for `time` s.
    vents  = { time = 1.6, range = 280.0, angle = 55.0, every = 0.3, damage = 8.0, push = 200.0 }
    punch  = { range = 200.0, angle = 60.0, damage = 26.0, push = 550.0, at = 0.40, shock = true }
    kick   = { range = 210.0, angle = 55.0, damage = 30.0, push = 800.0, at = 0.45 }
    // Rocket Fist: a fist flies at someone and leaves a live wire (a zapping patch) where it lands
    rocket = { at = 0.40, speed = 1500.0, radius = 70.0, damage = 28.0, push = 600.0, field = 150.0, fieldLife = 3.5, fieldEvery = 0.4, fieldDamage = 8.0, color = "255 150 60" }
    // Targeting Laser: a red dot locks on (charge), then chases them (a little slower
    // than they run) and burns - keep moving.
    laser  = { charge = 1.5, time = 2.8, speed = 165.0, radius = 55.0, every = 0.3, damage = 5.0, count = [1, 2, 3, 4], perHumans = 5, color = "255 30 30",
               start = [350.0, 450.0] } // the dot starts this far from them (away from the Clanker), so you see it coming // count: at most, by phase - 1 for every perHumans humans
    // Static Floor: the floor around him becomes a grid of big squares (its lines drawn).
    // Some squares light up YELLOW (they'll be zapped), the rest GREEN (safe) - then
    // lightning hits the yellow ones. Then the other way round.
    grid   = { n = 3, size = 300.0, warn = 1.5, rest = 0.5, flips = [2, 2, 3, 3], damage = 22.0, push = 250.0,
               color = "255 50 30", safe = "60 255 60", lines = "220 220 220" }
    // Arc Discharge: marked players, then lightning on each - it chains to anyone near them
    arc    = { mark = 2.0, min = 1, max = 4, perHumans = 5, radius = 90.0, damage = 24.0, push = 300.0, color = "255 50 30" }   // (2026-10-20: red - keep away from the marked; was a yellow 255 240 120)
    // Scrap Drones: small robots that roll at humans and explode (a beep first) - kill them
    // (2026-10-30 - the user: "their too small to see during the boss": scale 0.53 - was 0.38)
    drones = { count = [0, 3, 4, 6], perHumans = 4, ring = 250.0, hpBase = 60.0, hpPerHuman = 12.0, speed = 225.0, scale = 0.53,
               trigger = 90.0, fuse = 0.6, radius = 140.0, damage = 26.0, push = 450.0, life = 16.0, recall = 20.0, color = "255 200 120" }
    // EMP Burst: an electric ring rolls out (jump it) - hit: your abilities shut off for a moment
    emp    = { at = 0.55, speed = 650.0, reach = 900.0, width = 55.0, damage = 14.0, push = 250.0, off = 3.0, color = "120 200 255", points = 16, beamWidth = 14.0 }
    // Overclock: faster for `time` s - then he overheats (stuck, taking extra damage)
    overclock = { time = 6.5, rate = 1.5, speed = 1.45, gap = 0.5, overheat = 2.6, color = "80 180 255" }
    reach  = { radius = 110.0, damage = 16.0, push = 300.0, color = "255 230 80", fx = "fulgor", sound = "zap", name = "lightning", shock = true }
    // Missile Barrage: missiles out of the pipes on his back, up... and down on EVERYONE
    // near (a ring under each first). Waves by phase.
    // (2026-12-21: Polarity - was Missile Barrage, a missile on a ring under everyone) everyone near gets a RED or a BLUE charge;
    // when it discharges, anyone within `close` of someone of their OWN colour is shocked (and so are they)
    barrage = { time = [4.5, 4.5, 4.0, 3.5], close = 220.0, max = 16, damage = 24.0, push = 380.0, plus = "255 70 50", minus = "70 140 255" }
    // ULTIMATE: ASSEMBLY LINE (2026-12-21 - the user: every ultimate a spot to stand in - System Overload was get onto a GREEN
    // square) the floor becomes conveyor belts: strips the length of the room, each running the other way to the one
    // beside it - they carry you (`speed` u/s against your running). PRESSES slam down right across all of them (a line
    // shown `warn` s first) - the belt drags you into one unless you hop to a belt going the other way, or run. At each
    // belt's far end a SHREDDER. Later phases: two presses at a time, and the belts REVERSE now and then.
    // The belts cover the whole room (out to the walls every way, up to `maxHalf`) - `minN`-`maxN` of them.
    ult = { name = "Assembly Line", hint = "the floor's BELTS drag you into the PRESSES - hop belts, dodge the slams!",
            warn0 = 1.6, belt = 380.0, minN = 3, maxN = 7, maxHalf = 2000.0, margin = 40.0, pressW = 75.0, damage = 26.0, push = 320.0,
            shred = 120.0, shredDps = 14.0, edge = 160.0, streakLen = 200.0, tired = 2.2, scale = 1.4,
            color = "255 170 40", lines = "220 220 220", pressColor = "255 60 30",
            // (2026-12-21 - the user: "I assume the belts scale with the more players that are present or else it's very easy")
            // per human alive: belts +`speedPer` u/s (up to +`speedMax`), the presses come `everyPer` sooner (down to x`everyMin`),
            // and one more press at a time per `pressPer` humans (up to `pressMax` in all)
            speedPer = 1.5, speedMax = 60.0, everyPer = 0.012, everyMin = 0.55, pressPer = 10, pressMax = 4,
            phases = [null, { time = 12.0, speed = 150.0, every = 2.0, warn = 1.2, presses = 1, reverse = 0.0 },
                            { time = 13.0, speed = 170.0, every = 1.8, warn = 1.1, presses = 1, reverse = 6.0 },
                            { time = 14.0, speed = 190.0, every = 1.7, warn = 1.0, presses = 2, reverse = 5.0 }] }
    // ULTIMATE (his other one - 2026-12-21 - the user: "Add clanker ultimate back aswell I really did like it having these big
    // boxes squares") SYSTEM OVERLOAD: the arena floor becomes a big grid (its lines drawn). Again and again, some squares
    // light up RED and the rest GREEN - get onto a green one before lightning hits the red ones. Later phases: less time,
    // harder patterns, and lasers chasing people on top. He takes the two in turn (ults - System Overload first).
    overload = { name = "System Overload", hint = "RED squares get ZAPPED - stand on a GREEN one!", fn = "overload",
            cell = 420.0, maxHalf = 2000.0, margin = 40.0, minN = 4, maxN = 8, rest = 0.6, damage = 22.0, push = 250.0, tired = 2.2, scale = 1.4,
            color = "255 50 30", safe = "60 255 60", lines = "220 220 220",
            phases = [null, { flips = 6, warn = 2.6, lasers = 0, patterns = ["check_a", "check_b", "left", "right", "top", "bottom"] },
                            { flips = 7, warn = 2.3, lasers = 1, patterns = ["check_a", "check_b", "left", "right", "top", "bottom", "ring", "middle"] },
                            { flips = 8, warn = 2.0, lasers = 2, patterns = ["check_a", "check_b", "ring", "middle", "quarter", "diagonal"] }] }
    // (round 13 - more attacks)
    // Magnet Mines: lobbed near people - they pull everyone near in (pull a second), then blow
    mines   = { count = [2, 3, 3, 4], perHumans = 5, arm = 0.9, life = 4.5, pull = 170.0, pullR = 460.0, blast = 170.0, damage = 26.0, push = 450.0, color = "120 160 255" }
    // Tesla Coils: coils round him, lightning between each and the next - touch it: shocked (it chains). Break them.
    tesla   = { coils = [3, 3, 4, 4], ring = 520.0, hpBase = 70.0, hpPerHuman = 14.0, time = 12.0, width = 40.0, every = 0.35, damage = 10.0, color = "255 240 120" }
    // Buzzsaws: along the floor, off the walls (bounces) - jump them
    saws    = { count = [2, 2, 3, 3], speed = 650.0, time = 5.0, radius = 60.0, bounces = 4, damage = 18.0, push = 350.0, color = "255 200 120" }
    // Capacitor: for `time` s what he's hit for charges him (per x the damage) - then it all comes back as a blast
    capacitor = { time = 4.0, per = 0.1, min = 8.0, max = 55.0, radius = 750.0, push = 700.0, color = "120 200 255" }
    // Electro Net: a net at someone - caught: rooted and live (it zaps anyone within touch of them)
    net     = { at = 0.4, speed = 1150.0, radius = 80.0, root = 2.2, every = 0.4, damage = 3.6, touch = 140.0, touchDamage = 9.0, color = "120 200 255" }
}

foreach (k in ["frost", "knight", "clanker"])
    PrecacheModel(DungeonCartoon.BossTypes[k].model)
foreach (fx in ["frostbolt", "frostbolt_impact", "fulgor", "fireball", "fireball_impact", "shockwave_b"])
    PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = fx })

foreach (k, v in {
    shatter = DC_Sfx("ice_shatter", 3)
    frost   = DC_Sfx("ice_crack", 2)
    wind    = DC_Sfx("wind", 2)
    zap     = DC_Sfx("zap", 2)
    spark   = DC_Sfx("spark", 2)
    charge  = [DC_Sfx("charge_up"), DC_Sfx("charge_up_2")]
    blast   = DC_Sfx("blast_electric", 2)
    steam   = DC_Sfx("steam")
    beep    = DC_Sfx("beep", 2)
    servo   = DC_Sfx("servo", 2)
    clank   = DC_Sfx("clank", 2)
    blade   = DC_Sfx("swing_heavy", 3)
    clang   = DC_Sfx("hit_clang", 3)
    dark    = [DC_Sfx("cast_dark"), DC_Sfx("cast_dark_2")]
    swords  = DC_Sfx("sword_fall")
    fire    = DC_Sfx("ignite")
    missile = DC_Sfx("missile")
    incoming = DC_Sfx("incoming")
    emp     = DC_Sfx("emp_blast")
    laser   = DC_Sfx("laser_fire")
})
    DungeonCartoon.BossSounds[k] <- v

// Every boss's own voice (designed: boss_sfx.py) - over the shared BossSounds.
// The Clanker is a machine: turbines, servos, hydraulics, electric arcs.
DungeonCartoon.BossSoundSets <- {
    unarmed = { roar = DC_Sfx("bs_colossus_roar", 2), impact = DC_Sfx("bs_colossus_impact", 2), erupt = DC_Sfx("bs_colossus_impact", 2), swing = DC_Sfx("bs_colossus_swing", 2) }
    onehand = { roar = DC_Sfx("bs_headsman_roar", 2), impact = DC_Sfx("bs_headsman_impact", 2), swing = DC_Sfx("bs_headsman_swing", 2) }
    dual    = { roar = DC_Sfx("bs_warlord_roar", 2), impact = DC_Sfx("bs_warlord_impact", 2), swing = DC_Sfx("bs_warlord_swing", 2) }
    frost   = { roar = DC_Sfx("bs_frost_roar", 2), impact = DC_Sfx("bs_frost_impact", 2), swing = DC_Sfx("bs_frost_swing", 2), death = DC_Sfx("bs_frost_death") }
    knight  = { roar = DC_Sfx("bs_knight_roar", 2), impact = DC_Sfx("bs_knight_impact", 2), swing = DC_Sfx("bs_knight_swing", 2), death = DC_Sfx("bs_knight_death") }
    clanker = { roar = DC_Sfx("bs_clanker_roar", 2), impact = DC_Sfx("bs_clanker_impact", 2), swing = DC_Sfx("bs_clanker_swing", 2),
                step = DC_Sfx("bs_clanker_step", 2), death = DC_Sfx("bs_clanker_death"),
                charge = DC_Sfx("bs_clanker_charge", 2), beep = DC_Sfx("bs_clanker_arm"), spark = DC_Sfx("bs_clanker_spark", 2),
                zap = DC_Sfx("bs_clanker_zap", 2), servo = DC_Sfx("bs_clanker_servo", 2), blast = DC_Sfx("bs_clanker_blast", 2),
                laser = DC_Sfx("bs_clanker_laser"), steam = DC_Sfx("bs_clanker_steam") }
}
foreach (k, set in DungeonCartoon.BossSoundSets)
{
    DungeonCartoon.BossTypes[k].sounds <- set
    foreach (kind, v in set)
        DungeonCartoon.PrecacheSoundEntry(v)
}
// every boss sound precached at load (a custom sound precached mid-game may not play the first time)
foreach (k, v in DungeonCartoon.BossSounds)
    DungeonCartoon.PrecacheSoundEntry(v)

::DC_BossFrost   <- function() { DungeonCartoon.StartBoss("frost") }
::DC_BossKnight  <- function() { DungeonCartoon.StartBoss("knight") }
::DC_BossClanker <- function() { DungeonCartoon.StartBoss("clanker") }

// =============================================================================
// Shared bits
// =============================================================================
DC_EveryRound(function() { DungeonCartoon.Boss2Count <- 0 }) // (unique names)

// A lightning-looking beam between two points for `life` s.
// (round 47 - the string pool: three entities a zap - 450 a minute in the Clanker's fight) one of the round's beam
// bundles, reused (BossBeam)
function DungeonCartoon::BossZap(a, b, color, width, life, noise = 6.0)
{
    DungeonCartoon.BossBeam(a, b, life, { color = color, sa = 0.3, sb = 0.3, aa = 255, ab = 255, alpha = 255, width = width, noise = noise })
}

// (round 47 - the server's crash, "CUtlRBTree overflow": every entity a script spawns pools its script ID until the map
// changes) two glows and a beam between them (a zap, a pillar of light) - a pool of such bundles each round: a free one
// of the same look (colour, sizes, width - the callers' own few) moved to a / b, shown and turned on, hidden and turned off
// again after `life`. None free: a new one while there are fewer than `max` (an idle one of another look makes room),
// else three spawned as before (killed after `life`). Its names cycle a few (dc_beam_<n>). Returns [glow a, glow b, beam].
DungeonCartoon.BossCfg.beamPool <- { max = 12, idle = 20.0 }
DC_EveryRound(function() { DungeonCartoon.BeamPool <- []; DungeonCartoon.BeamPoolN <- 0 })   // [{ a, b, bm, until, key }]

function DungeonCartoon::BossBeam(a, b, life, look)
{
    local now = Time()
    local bp = DungeonCartoon.BossCfg.beamPool
    local pool = DungeonCartoon.BeamPool
    local key = look.color + "|" + look.sa + "|" + look.sb + "|" + look.aa + "|" + look.ab + "|" + look.alpha + "|" + look.width + "|" + look.noise
    local slot = null, spare = null
    for (local i = pool.len() - 1; i >= 0; i--)
    {
        local sl = pool[i]
        if (!sl.a.IsValid() || !sl.b.IsValid() || !sl.bm.IsValid())
        {
            foreach (e in [sl.a, sl.b, sl.bm])
                if (e.IsValid())
                    e.Kill()
            pool.remove(i)
            continue
        }
        if (sl.until > now)
            continue
        if (sl.key == key && slot == null)
            slot = sl
        else if (spare == null || now - sl.until > bp.idle)
            spare = sl
    }
    if (slot == null && spare != null && (pool.len() >= bp.max || now - spare.until > bp.idle))
    {
        foreach (e in [spare.a, spare.b, spare.bm])
            e.Kill()   // (another look's, or idle: makes room)
        pool.remove(pool.find(spare))
    }
    if (slot != null)
    {
        slot.a.SetAbsOrigin(a)
        slot.b.SetAbsOrigin(b)
        slot.bm.SetAbsOrigin(a)
        foreach (e in [slot.a, slot.b])
        {
            e.AcceptInput("ShowSprite", "", null, null)
            EntFireByHandle(e, "HideSprite", "", life, null, null)
        }
        slot.bm.AcceptInput("TurnOn", "", null, null)
        EntFireByHandle(slot.bm, "TurnOff", "", life, null, null)
        slot.until = now + life + 0.05
        return [slot.a, slot.b, slot.bm]
    }
    local pooled = pool.len() < bp.max
    DungeonCartoon.BeamPoolN++
    local nm = "dc_beam_" + (DungeonCartoon.BeamPoolN % 64)
    local s1 = SpawnEntityFromTable("env_sprite", { origin = a, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = look.color, renderamt = look.aa,
        scale = look.sa, spawnflags = 1, targetname = nm + "_a" })
    local s2 = SpawnEntityFromTable("env_sprite", { origin = b, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = look.color, renderamt = look.ab,
        scale = look.sb, spawnflags = 1, targetname = nm + "_b" })
    local bm = SpawnEntityFromTable("env_beam", { origin = a, LightningStart = nm + "_a", LightningEnd = nm + "_b", texture = "sprites/laserbeam.vmt",
        rendercolor = look.color, renderamt = look.alpha, BoltWidth = look.width, NoiseAmplitude = look.noise, life = 0.0, spawnflags = 1 })
    if (bm != null)
        bm.AcceptInput("TurnOn", "", null, null)
    if (pooled && s1 != null && s2 != null && bm != null)
    {
        EntFireByHandle(s1, "HideSprite", "", life, null, null)
        EntFireByHandle(s2, "HideSprite", "", life, null, null)
        EntFireByHandle(bm, "TurnOff", "", life, null, null)
        pool.append({ a = s1, b = s2, bm = bm, until = now + life + 0.05, key = key })
    }
    else
        foreach (e in [s1, s2, bm])
            if (e != null)
                EntFireByHandle(e, "Kill", "", life, null, null)
    return [s1, s2, bm]
}

// An electric crackle at `pos`: sparks and a blue flash. (Only particles whose
// textures come with the game - "chidori" in the particle file has a missing
// texture and shows the error checkerboard.)
function DungeonCartoon::BossSpark(pos, time = 0.5)
{
    DungeonCartoon.FxSparks(pos)
    DungeonCartoon.Fx(pos, "fulgor", time)
}

// A glow on the ground at `pos` for `life` s (a floor tile, a patch).
// (round 47 - the server's crash, "CUtlRBTree overflow": every entity a script spawns pools its script ID until the map
// changes - a boss fight spawned 400-700 of these a minute) a small pool of them each round, reused: a free one moved
// there, its colour / scale / alpha set (the callers' own few values - inputs from a small set), shown, hidden again when
// its time is up. All in use: one spawned as before (killed after `life`) - never a warning missing. A pool sprite left
// idle a while goes (edicts). What it returns as before: an env_sprite (a caller may move it, Kill it - the pool lets one
// that's gone go).
DungeonCartoon.BossCfg.glowPool <- { max = 32, idle = 15.0 }
DC_EveryRound(function() { DungeonCartoon.GlowPool <- [] })   // [{ e, until, color, scale, alpha }] - a round restart takes the sprites

function DungeonCartoon::BossGlow(pos, color, scale, life, alpha = 200)
{
    local now = Time()
    local gp = DungeonCartoon.BossCfg.glowPool
    local pool = DungeonCartoon.GlowPool
    local slot = null
    for (local i = pool.len() - 1; i >= 0; i--)
    {
        local sl = pool[i]
        if (!sl.e.IsValid())
        {
            pool.remove(i)   // (killed by its user, or the round)
            continue
        }
        if (sl.until > now)
            continue
        if (slot == null)
            slot = sl
        else if (now - sl.until > gp.idle)
        {
            sl.e.Kill()   // (left idle: its edict back)
            pool.remove(i)
        }
    }
    if (slot != null)
    {
        local g = slot.e
        g.SetAbsOrigin(pos)
        if (slot.color != color)
        {
            g.AcceptInput("Color", color, null, null)
            slot.color = color
        }
        if (slot.scale != scale)
        {
            g.AcceptInput("SetScale", scale.tostring(), null, null)
            slot.scale = scale
        }
        if (slot.alpha != alpha)
        {
            g.AcceptInput("Alpha", alpha.tostring(), null, null)
            slot.alpha = alpha
        }
        g.AcceptInput("ShowSprite", "", null, null)
        EntFireByHandle(g, "HideSprite", "", life, null, null)
        slot.until = now + life + 0.05
        return g
    }
    local g = SpawnEntityFromTable("env_sprite", { origin = pos, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = color,
        renderamt = alpha, scale = scale, spawnflags = 1 })
    if (g == null)
        return null
    if (pool.len() < gp.max)
    {
        pool.append({ e = g, until = now + life + 0.05, color = color, scale = scale, alpha = alpha })
        EntFireByHandle(g, "HideSprite", "", life, null, null)
    }
    else
        EntFireByHandle(g, "Kill", "", life, null, null)   // (the pool all in use: as before)
    return g
}

// Humans in a cone from `from` along `dir` (flat): within `range`, `halfAngle` degrees either side.
function DungeonCartoon::BossInCone(from, dir, range, halfAngle)
{
    local out = []
    local ca = cos(halfAngle * 0.01745329)
    foreach (p in DungeonCartoon.BossHumans(from, range))
    {
        local o = p.GetOrigin() - from
        if (fabs(o.z) > 160.0)
            continue
        local l = sqrt(o.x * o.x + o.y * o.y)
        if (l > 40.0 && (o.x * dir.x + o.y * dir.y) / l < ca)
            continue
        out.append(p)
    }
    return out
}

// The ground under (x, y) near height z.
function DungeonCartoon::BossGround(x, y, z)
{
    local gz = DungeonCartoon.SummonGroundZ(null, x, y, z + 60.0, 400.0)
    return Vector(x, y, (gz != null) ? gz : z)
}

// A lingering patch on the ground (frozen ground, black flames, a live wire):
// every `every` s, fn(s, player) for each human standing in it.
function DungeonCartoon::BossPatch(s, pos, radius, life, every, color, fx, fn)
{
    DungeonCartoon.BossRing(pos, radius, life, color, 10)
    if (fx != null)
        DungeonCartoon.FxTimed(pos + Vector(0, 0, 6), fx, life - 0.5, life)
    return DungeonCartoon.RunOverTime(pos, life, { bs = s, pos = pos, next = 0.0 }, function(v) {
        if (v.bs.dead)
            return false
        local now = Time()
        if (now < v.next)
            return true
        v.next = now + every
        foreach (p in DungeonCartoon.BossHumans(v.pos, radius))
            if (fabs(p.GetOrigin().z - v.pos.z) < 80.0 && DungeonCartoon.AreaHitOnce(v.bs, p, "patchHitAt", every * 0.9))
                fn(v.bs, p)   // (2026-10-13: its zones overlapping under them - once a tick, not once a zone)
        return true
    })
}

// A small NPC of a boss's (a Frost Elemental, a Scrap Drone): walks like the
// skeletons, can be hit like them. update(scope, now, dt) is its brain.
function DungeonCartoon::SpawnBossMinion(boss, pos, label, hp, speed, scale, color, update)
{
    if (!DungeonCartoon.SummonRoom())
        return null   // (round 42: the map's full - SummonCapCfg)
    DungeonCartoon.Boss2Count++
    local name = "dc_bminion_" + (DungeonCartoon.Boss2Count % 256)
    local h = SpawnEntityFromTable("prop_dynamic_override", { origin = pos, angles = Vector(0, boss.yaw, 0), model = boss.bt.model, solid = 0,
        targetname = name, rendermode = 1, renderamt = 235, rendercolor = color })
    if (h == null)
        return null
    NetProps.SetPropInt(h, "m_takedamage", 0) // only script damage (human abilities)
    h.AcceptInput("SetDefaultAnimation", boss.bt.run, null, null)
    h.AcceptInput("SetAnimation", boss.bt.run, null, null)
    try { h.SetModelScale(0.05, 0.0); h.SetModelScale(scale, 0.8) } catch (e) {}
    local now = Time()
    h.ValidateScriptScope()
    local s = h.GetScriptScope()
    s.isBossMinion <- true
    s.label      <- label
    s.h          <- h
    s.idx        <- h.entindex()
    s.boss       <- boss
    s.hp         <- hp
    s.maxHp      <- hp
    s.dying      <- false
    s.dead       <- false
    s.cfg        <- { health = hp, speed = speed }
    s.yaw        <- boss.yaw
    s.lastThink  <- now
    s.activeAt   <- now + 0.8
    s.anim       <- boss.bt.run
    s.update     <- update
    s.nextHit    <- now + 1.0
    // what the skeletons' movement code uses
    s.target <- null; s.grounded <- true; s.vz <- 0.0; s.onPath <- false; s.dropOK <- false
    s.path <- null; s.pathIdx <- 0; s.pathTime <- 0.0; s.pathTarget <- null; s.pathGoal <- null; s.search <- null
    s.nextPathAt <- 0.0; s.moveGoal <- null; s.followDir <- null; s.followSide <- 1; s.followDist <- 0.0; s.followUntil <- 0.0
    s.Think <- DungeonCartoon.BossMinionThink
    AddThinkToEnt(h, "Think")
    DungeonCartoon.Summons[s.idx] <- { prop = h, ownerIdx = -1, bossMinion = true, keepSkin = true }
    if (!("minions" in boss))
        boss.minions <- []
    boss.minions.append(s)
    boss.ultEnts.append(h) // (gone with him)
    return s
}

function DungeonCartoon::BossMinionThink()
{
    local s = self.GetScriptScope()
    if (s == null || s.dead)
        return 1.0
    local now = Time()
    local dt  = now - s.lastThink
    s.lastThink = now
    if (dt > 0.2) dt = 0.2
    if (dt < 0.01) dt = 0.01
    if (s.hp <= 0.0 || s.boss.dead || !s.boss.h.IsValid())
    {
        DungeonCartoon.BossMinionDie(s, s.hp <= 0.0)
        return 1.0
    }
    if (now < s.activeAt)
        return 0.1
    s.update(s, now, dt)
    return 0.05
}

// Walks it toward `target` (a player).
function DungeonCartoon::BossMinionChase(s, target, dt)
{
    local pos = s.h.GetOrigin()
    local d = target.GetOrigin() - pos
    d.z = 0
    local l = d.Length()
    if (l < 1.0)
        return
    d = d * (1.0 / l)
    s.target = target
    local wish = DungeonCartoon.SummonSteer(s.h, s, pos, target, d, l, Time(), null, s)
    local heading = DungeonCartoon.SummonMove(s.h, s, pos, wish, dt)
    local face = (heading != null) ? heading : d
    s.yaw = atan2(face.y, face.x) * 57.29578
    s.h.SetLocalAngles(QAngle(0, s.yaw, 0))
}

function DungeonCartoon::BossNearestHuman(pos, range)
{
    local best = null
    local bd = range
    foreach (p in DungeonCartoon.BossHumans(pos, range))
    {
        local d = (p.GetOrigin() - pos).Length()
        if (d < bd)
        {
            bd = d
            best = p
        }
    }
    return best
}

function DungeonCartoon::BossMinionDie(s, killed)
{
    if (s.dead)
        return
    s.dead  = true
    s.dying = true
    if (s.idx in DungeonCartoon.Summons)
        delete DungeonCartoon.Summons[s.idx]
    if ("onDie" in s)
        s.onDie(s, killed)
    if (s.h.IsValid())
    {
        s.h.AcceptInput("SetAnimation", s.boss.bt.death, null, null)
        EntFireByHandle(s.h, "Kill", "", 0.4, null, null)
    }
}

function DungeonCartoon::BossMinionsAlive(s, label)
{
    if (!("minions" in s))
        return 0
    local n = 0
    foreach (m in s.minions)
        if (!m.dead && m.h.IsValid() && m.label == label)
            n++
    return n
}

// How many of something, by phase (list) and for the crowd.
function DungeonCartoon::BossByPhase(list, s)
{
    return list[(s.phase < list.len()) ? s.phase : list.len() - 1]
}

function DungeonCartoon::BossCrowdCount(s, top, per)
{
    local h = DungeonCartoon.CountHumansAlive()
    if (h < 1) h = 1
    local n = (h + per - 1) / per
    if (n < 1) n = 1
    return (n > top) ? top : n
}

// Picks up to n different humans near it (the one it's fighting first).
function DungeonCartoon::BossPickSome(s, n, range)
{
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), range)
    local out = []
    if (s.target != null && s.target.IsValid() && pool.find(s.target) != null)
    {
        out.append(s.target)
        pool.remove(pool.find(s.target))
    }
    while (out.len() < n && pool.len() > 0)
    {
        local i = RandomInt(0, pool.len() - 1)
        out.append(pool[i])
        pool.remove(i)
    }
    DungeonCartoon.BossMarkHook(s, "pick", out)   // (2026-10-20: a targeted attack picked them - their warning)
    return out
}

function DungeonCartoon::FaceTarget(s, dt, rate)
{
    if (s.target != null && s.target.IsValid())
        DungeonCartoon.BossFace(s, s.target.GetOrigin() - s.h.GetOrigin(), dt, rate)
}

// =============================================================================
// THE FROST GOLEM
// =============================================================================
DC_EveryRound(function() { DungeonCartoon.Frost <- {} }) // player -> { v = frostbite 0-100, t = when it was last added to, frozenUntil, immuneUntil }

function DungeonCartoon::FrostOf(p)
{
    if (!(p in DungeonCartoon.Frost))
        return 0.0
    local e = DungeonCartoon.Frost[p]
    local fb = DungeonCartoon.BossTypes.frost.frostbite
    local now = Time()
    local idle = now - e.t - fb.hold
    if (idle > 0.0)
    {
        e.v -= fb.decay * idle
        e.t = now - fb.hold
        if (e.v < 0.0)
            e.v = 0.0
    }
    return e.v
}

function DungeonCartoon::IsFrozen(p)
{
    return (p in DungeonCartoon.Frost) && Time() < DungeonCartoon.Frost[p].frozenUntil
}

// Adds frostbite to `p`; at 100 they freeze. quiet: no "FROSTBITE x%" message.
function DungeonCartoon::AddFrost(p, amount, quiet = false)
{
    if (p == null || !p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || amount <= 0.0)
        return
    local fb  = DungeonCartoon.BossTypes.frost.frostbite
    local now = Time()
    local v   = DungeonCartoon.FrostOf(p)
    if (!(p in DungeonCartoon.Frost))
        DungeonCartoon.Frost[p] <- { v = 0.0, t = now, frozenUntil = 0.0, immuneUntil = 0.0 }
    local e = DungeonCartoon.Frost[p]
    if (now < e.frozenUntil || now < e.immuneUntil)
        return
    e.v = v + amount
    e.t = now
    if (e.v >= 100.0)
    {
        e.v = 0.0
        DungeonCartoon.Freeze(p, fb.freeze, fb.burst)
        return
    }
    if (!quiet)
    {
        DungeonCartoon.CenterMsg(p, "FROSTBITE " + e.v.tointeger() + "% - at 100% you FREEZE", 1.2)
        DungeonCartoon.Tip(p, "frost") // (Guide.nut)
    }
}

// Frozen solid: can't move or jump for `time` s (and `damage`).
function DungeonCartoon::Freeze(p, time, damage)
{
    local fb  = DungeonCartoon.BossTypes.frost.frostbite
    local now = Time()
    if (!(p in DungeonCartoon.Frost))
        DungeonCartoon.Frost[p] <- { v = 0.0, t = now, frozenUntil = 0.0, immuneUntil = 0.0 }
    local e = DungeonCartoon.Frost[p]
    e.v = 0.0
    e.frozenUntil = now + time
    e.immuneUntil = now + time + fb.immune
    if (damage > 0.0)
        DungeonCartoon.BossDamagePlayer(p, damage)
    if (!p.IsAlive())
        return
    local v = p.GetAbsVelocity()
    p.SetAbsVelocity(Vector(0, 0, (v.z < 0.0) ? v.z : 0.0))
    DungeonCartoon.ApplySlow(p, 0.02, time)
    DungeonCartoon.NoJump(p, time)
    DungeonCartoon.Fx(p.GetCenter(), "frostbolt_impact", 1.0)
    DungeonCartoon.BossSound("shatter", p)
    local d = DungeonCartoon.RecordOf(p)
    if (d != null && d.prop != null && d.prop.IsValid())
    {
        d.prop.AcceptInput("Color", fb.color, null, null)
        EntFireByHandle(d.prop, "Color", "255 255 255", time, null, null)
    }
    DungeonCartoon.CenterMsg(p, "FROZEN SOLID!", time)
}

// A slow that never cuts a freeze short.
function DungeonCartoon::ChillSlow(p, mult, time)
{
    if (!DungeonCartoon.IsFrozen(p))
        DungeonCartoon.ApplySlow(p, mult, time)
}

// His hits build frostbite (the attack's own amount, set as s.frostNext).
function DungeonCartoon::BossOnHurt_frost(s, p, damage)
{
    local amt = ("frostNext" in s) ? s.frostNext : 20.0
    DungeonCartoon.AddFrost(p, amt)
}

// The chilling aura.
function DungeonCartoon::BossTick_frost(s, now, dt)
{
    local a = s.bt.aura
    if (!("auraAt" in s))
        s.auraAt <- 0.0
    if (now < s.auraAt || s.state == "intro")
        return
    s.auraAt = now + a.every
    if (s.state == "ult")
        return // (Blizzard Gale has its own cold)
    local r = DungeonCartoon.BossByPhase(a.radius, s) * s.curScale / s.bt.scale
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), r))
    {
        DungeonCartoon.AddFrost(p, a.perSec * a.every, true)
        DungeonCartoon.ChillSlow(p, a.slow, a.every + 0.1)
    }
}

// While Frost Elementals live, he takes much less damage.
function DungeonCartoon::BossDamaged_frost(s, damage, player, now)
{
    if (DungeonCartoon.BossMinionsAlive(s, "Frost Elemental") > 0)
    {
        if (player != null && (!("shieldMsg" in s) || now >= s.shieldMsg))
        {
            s.shieldMsg <- now + 2.0
            DungeonCartoon.CenterMsg(player, "SHIELDED - kill the Frost Elementals!", 1.5)
        }
        return damage * s.bt.elementals.shield
    }
    return damage
}

function DungeonCartoon::BossTag_frost(s, now)
{
    local n = DungeonCartoon.BossMinionsAlive(s, "Frost Elemental")
    return (n > 0) ? "   SHIELDED BY " + n + " ELEMENTAL" + ((n > 1) ? "S" : "") : ""
}

function DungeonCartoon::BossWhen_NoElementals(s)
{
    if (("elemBackAt" in s) && Time() < s.elemBackAt)
        return false
    return DungeonCartoon.BossMinionsAlive(s, "Frost Elemental") == 0
}

// A plain swing with frost on it.
function DungeonCartoon::BossSwing(s, anim, fallback, c, turn = 260.0)
{
    local T = DungeonCartoon.BossAnimTime(s, anim, fallback)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "swing", anim, T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            if ("frost" in c)
                s.frostNext <- c.frost
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
            DungeonCartoon.BossFlameAt(s, s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * c.range * 0.6)
        }],
    ], function(s, t, dt) { if (t < T * c.at) DungeonCartoon.FaceTarget(s, dt, turn) })
}

function DungeonCartoon::Boss_fg_cleave(s)
{
    DungeonCartoon.BossSwing(s, "melee_dualwield_slash", 1.35, s.bt.cleave, 280.0)
}

function DungeonCartoon::Boss_fg_combo(s)
{
    local c = s.bt.combo
    local T = DungeonCartoon.BossAnimTime(s, "melee_dualwield_slashcombo", 2.05)
    DungeonCartoon.BossTell(s, T * c.hits[0])
    local events = []
    foreach (i, at in c.hits)
    {
        local push = c.push[i]
        events.append([T * at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            s.frostNext <- c.frost
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, push)
        }])
    }
    DungeonCartoon.BossAct(s, "combo", "melee_dualwield_slashcombo", T, events, function(s, t, dt) {
        DungeonCartoon.FaceTarget(s, dt, 200.0)
        s.cfg.speed = c.lunge / T * 3.0
        DungeonCartoon.SummonMove(s.h, s, s.h.GetOrigin(), DungeonCartoon.BossFwd(s), dt)
    })
}

// Avalanche: row after row of ice bursting out along the ground in a cone.
function DungeonCartoon::Boss_fg_avalanche(s)
{
    local c   = s.bt.avalanche
    local T   = DungeonCartoon.BossAnimTime(s, "melee_2h_slam", 3.6)
    local hit = T * c.at
    local st  = { from = null, dir = null, hitSet = {} }
    DungeonCartoon.BossSetScale(s, s.baseScale * 1.1, hit * 0.8)
    DungeonCartoon.BossTell(s, hit)
    local events = [
        [hit * 0.55, function(s) {
            // aim locked: the cone shows
            st.from = s.h.GetOrigin()
            st.dir  = DungeonCartoon.BossFwd(s)
            local half = c.cone * 0.5
            foreach (a in [-half, 0.0, half])
                DungeonCartoon.BossLine(st.from, DungeonCartoon.SummonRotate(st.dir, a), c.length, 110.0, hit * 0.45 + c.rows * c.delay + 0.2)
        }],
        [hit, function(s) {
            DungeonCartoon.BossSetScale(s, s.baseScale, 0.25)
            DungeonCartoon.BossSound("impact", null, s.h.GetOrigin())
            DungeonCartoon.BossShake(s.h.GetOrigin(), 12.0, 1400.0, 1.0)
        }],
    ]
    for (local r = 1; r <= c.rows; r++)
    {
        local row = r
        events.append([hit + row * c.delay, function(s) {
            local dist = c.length * row / c.rows
            local half = c.cone * 0.5
            // the burst along this row (a few glows and one particle)
            for (local a = -half; a <= half + 0.1; a += c.cone / 3.0)
            {
                local d = DungeonCartoon.SummonRotate(st.dir, a)
                local p = DungeonCartoon.BossGround(st.from.x + d.x * dist, st.from.y + d.y * dist, st.from.z)
                DungeonCartoon.BossGlow(p + Vector(0, 0, 10), "150 210 255", 0.8, 0.5)
            }
            local mid = DungeonCartoon.BossGround(st.from.x + st.dir.x * dist, st.from.y + st.dir.y * dist, st.from.z)
            DungeonCartoon.Fx(mid + Vector(0, 0, 10), "frostbolt_impact", 0.8)
            if (row % 2 == 1)
                DungeonCartoon.BossSound("frost", null, mid)
            // anyone on the ground at this row (a jump clears it)
            local band = c.length / c.rows * 0.5 + 10.0
            foreach (p in DungeonCartoon.BossInCone(st.from, st.dir, dist + band, half))
            {
                if (p in st.hitSet || !(p.GetFlags() & FL_ONGROUND))
                    continue
                local o = p.GetOrigin() - st.from
                if (fabs(sqrt(o.x * o.x + o.y * o.y) - dist) > band)
                    continue
                st.hitSet[p] <- true
                s.frostNext <- c.frost
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, st.from)
            }
            // the last row: frozen ground left behind
            if (row == c.rows)
            {
                local n = DungeonCartoon.BossByPhase(c.fields, s)
                for (local i = 0; i < n; i++)
                {
                    local d = DungeonCartoon.SummonRotate(st.dir, RandomFloat(-half, half))
                    local k = RandomFloat(0.35, 0.9) * c.length
                    DungeonCartoon.FrostField(s, DungeonCartoon.BossGround(st.from.x + d.x * k, st.from.y + d.y * k, st.from.z))
                }
            }
        }])
    }
    DungeonCartoon.BossAct(s, "avalanche", "melee_2h_slam", (hit + c.rows * c.delay + 0.3 > T) ? hit + c.rows * c.delay + 0.3 : T, events,
        function(s, t, dt) { if (t < hit * 0.55) DungeonCartoon.FaceTarget(s, dt, 220.0) })
}

// Frozen ground: standing on it builds frostbite and slows you.
function DungeonCartoon::FrostField(s, pos, life = 8.0)
{
    return DungeonCartoon.BossPatch(s, pos, 130.0, life, 0.4, "140 200 255", null, function(bs, p) {
        DungeonCartoon.AddFrost(p, 10.0, true)
        DungeonCartoon.ChillSlow(p, 0.7, 0.5)
    })
}

// Glacial Pursuit: lines of ice spikes that chase their targets.
function DungeonCartoon::Boss_fg_spikes(s)
{
    local c = s.bt.spikes
    local T = DungeonCartoon.BossAnimTime(s, "melee_2h_attack", 1.6)
    local n = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.count, s), c.perHumans)
    local picks = DungeonCartoon.BossPickSome(s, n, 1500.0)
    if (picks.len() == 0)
        return
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "spikes", "melee_2h_attack", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("impact", null, s.h.GetOrigin())
            foreach (tg in picks)
                DungeonCartoon.IceSpikeChase(s, tg, c)
        }],
    ], function(s, t, dt) { if (t < T * c.at) DungeonCartoon.FaceTarget(s, dt, 200.0) })
}

function DungeonCartoon::IceSpikeChase(s, tg, c)
{
    local from = s.h.GetOrigin()
    local d = tg.GetOrigin() - from
    d.z = 0
    if (d.LengthSqr() < 1.0) d = DungeonCartoon.BossFwd(s)
    d.Norm()
    DungeonCartoon.CenterMsg(tg, "ICE SPIKES ARE CHASING YOU - sidestep!", 2.0)
    // (round 42 - the user: its glows were lost on the snow: a warning ring runs with the spikes - core.nut AoeRing)
    local ring = DungeonCartoon.BossKeep(s, DungeonCartoon.AoeRing(from, c.radius, DungeonCartoon.BossCfg.warnColor, c.time + 0.5))
    DungeonCartoon.RunOverTime(from, c.time + 0.5, { bs = s, tg = tg, pos = from, dir = d, next = 0.0, last = Time(), hit = {}, ring = ring }, function(v) {
        local now = Time()
        if (v.bs.dead || now - v.started > c.time)
        {
            if (v.ring != null && v.ring.IsValid())
                v.ring.Kill()
            return false
        }
        local dt = now - v.last
        v.last = now
        // turn toward them, a little at a time
        if (v.tg.IsValid() && v.tg.IsAlive())
        {
            local want = v.tg.GetOrigin() - v.pos
            want.z = 0
            if (want.LengthSqr() > 1.0)
            {
                want.Norm()
                local ang  = atan2(v.dir.y, v.dir.x) * 57.29578
                local wang = atan2(want.y, want.x) * 57.29578
                local diff = wang - ang
                while (diff > 180.0) diff -= 360.0
                while (diff < -180.0) diff += 360.0
                local m = c.turn * dt
                if (diff > m) diff = m
                else if (diff < -m) diff = -m
                v.dir = DungeonCartoon.SummonRotate(v.dir, diff)
            }
        }
        local next = v.pos + v.dir * (c.speed * dt)
        if (DC_TraceLine(v.pos + Vector(0, 0, 30), next + Vector(0, 0, 30), v.bs.h) < 1.0)
        {
            if (v.ring != null && v.ring.IsValid())
                v.ring.Kill()
            return false // into a wall
        }
        v.pos = DungeonCartoon.BossGround(next.x, next.y, v.pos.z)
        DungeonCartoon.AoeRingSet(v.ring, v.pos)
        if (now >= v.next)
        {
            v.next = now + c.every
            DungeonCartoon.BossGlow(v.pos + Vector(0, 0, 12), "150 210 255", 0.7, 0.4)
            DungeonCartoon.Fx(v.pos + Vector(0, 0, 8), "frostbolt_impact", 0.6)
            foreach (p in DungeonCartoon.BossHumans(v.pos, c.radius))
            {
                if (p in v.hit || fabs(p.GetOrigin().z - v.pos.z) > 90.0)
                    continue
                v.hit[p] <- true
                v.bs.frostNext <- c.frost
                DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, v.pos)
            }
        }
        return true
    })
}

// Frost Breath: inhale, then a sweeping cone of cold.
function DungeonCartoon::Boss_fg_breath(s)
{
    local c  = s.bt.breath
    local st = { a0 = 0.0, beam = null, tip = null, hitAt = {}, next = 0.0 }
    DungeonCartoon.BossTell(s, c.inhale)
    DungeonCartoon.BossSound("wind", s.h)
    DungeonCartoon.BossAct(s, "breath", "melee_2h_attack", c.inhale + c.time + 0.3, [
        [c.inhale, function(s) {
            // start at one side, sweep to the other
            st.a0 = s.yaw - c.sweep * 0.5
            DungeonCartoon.Boss2Count++
            local nm = "dc_breath_" + (DungeonCartoon.Boss2Count % 256)
            local head = s.h.GetOrigin() + Vector(0, 0, 110.0 * s.curScale)
            local mouth = SpawnEntityFromTable("env_sprite", { origin = head, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = "180 230 255", renderamt = 255, scale = 0.8, spawnflags = 1, targetname = nm + "_a" })
            st.tip = SpawnEntityFromTable("env_sprite", { origin = head, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = "180 230 255", renderamt = 255, scale = 1.4, spawnflags = 1, targetname = nm + "_b" })
            st.beam = SpawnEntityFromTable("env_beam", { origin = head, LightningStart = nm + "_a", LightningEnd = nm + "_b", texture = "sprites/laserbeam.vmt",
                rendercolor = "170 225 255", renderamt = 220, BoltWidth = 40.0, NoiseAmplitude = 4.0, life = 0.0, spawnflags = 1 })
            if (st.beam != null)
                st.beam.AcceptInput("TurnOn", "", null, null)
            foreach (e in [mouth, st.tip, st.beam])
                if (e != null)
                {
                    s.ultEnts.append(e)
                    EntFireByHandle(e, "Kill", "", c.time + 0.2, null, null)
                }
            DungeonCartoon.BossSound("wind", s.h)
        }],
    ], function(s, t, dt) {
        if (t < c.inhale)
        {
            DungeonCartoon.FaceTarget(s, dt, 250.0)
            return
        }
        if (t > c.inhale + c.time)
            return
        local k = (t - c.inhale) / c.time
        s.yaw = st.a0 + c.sweep * k
        s.h.SetLocalAngles(QAngle(0, s.yaw, 0))
        local f   = DungeonCartoon.BossFwd(s)
        local pos = s.h.GetOrigin()
        local fr  = DC_TraceLine(pos + Vector(0, 0, 60), pos + f * c.range + Vector(0, 0, 60), s.h)
        local len = c.range * fr
        if (st.tip != null && st.tip.IsValid())
            st.tip.SetAbsOrigin(pos + f * len + Vector(0, 0, 40))
        local now = Time()
        if (now >= st.next)
        {
            st.next = now + 0.25
            DungeonCartoon.Fx(pos + f * (len * 0.7) + Vector(0, 0, 40), "frostbolt_impact", 0.5)
        }
        foreach (p in DungeonCartoon.BossInCone(pos, f, len, c.width))
        {
            if ((p in st.hitAt) && now < st.hitAt[p])
                continue
            st.hitAt[p] <- now + c.every
            s.frostNext <- c.frost
            DungeonCartoon.BossHurt(s, p, c.damage, 0.0, pos)
        }
    })
}

// Frozen Ground: jump when his foot comes down.
function DungeonCartoon::Boss_fg_stomp(s)
{
    local c   = s.bt.stomp
    local T   = DungeonCartoon.BossAnimTime(s, "melee_unarmed_kick", 2.2)
    local hit = T * c.at
    DungeonCartoon.BossRing(s.h.GetOrigin(), c.radius, hit, "140 200 255", 20)
    DungeonCartoon.BossRing(s.h.GetOrigin(), c.radius * 0.5, hit, "140 200 255", 12)
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossAct(s, "stomp", "melee_unarmed_kick", T, [
        [hit, function(s) {
            local pos = s.h.GetOrigin()
            DungeonCartoon.BossSound("impact", null, pos)
            DungeonCartoon.BossSound("shatter", null, pos)
            DungeonCartoon.BossShake(pos, 14.0, c.radius * 1.5, 1.0)
            for (local i = 0; i < 8; i++)
            {
                local a = i * 0.785398
                DungeonCartoon.Fx(pos + Vector(cos(a) * c.radius * 0.6, sin(a) * c.radius * 0.6, 8), "frostbolt_impact", 0.8)
            }
            foreach (p in DungeonCartoon.BossHumans(pos, c.radius))
            {
                if (!(p.GetFlags() & FL_ONGROUND) || fabs(p.GetOrigin().z - pos.z) > 120.0)
                    continue
                s.frostNext <- c.frost
                DungeonCartoon.BossHurt(s, p, c.damage, 0.0, pos)
            }
        }],
    ])
}

// Ice Prison: get out of your ring - or be encased, and he leaps on you.
function DungeonCartoon::Boss_fg_prison(s)
{
    local c = s.bt.prison
    local n = DungeonCartoon.BossForCrowd(s, c.perHumans, c.min, c.max)
    local marked = DungeonCartoon.BossPickSome(s, n, 1600.0)
    if (marked.len() == 0)
        return
    local spots = []
    foreach (p in marked)
    {
        local o = p.GetOrigin()
        spots.append(o)
        DungeonCartoon.BossRing(o, c.radius, c.mark, DungeonCartoon.BossCfg.warnColor, 12)   // (2026-10-20: red - get out - was ice blue "140 200 255")
        DungeonCartoon.BossGlow(o + Vector(0, 0, 14), DungeonCartoon.BossCfg.warnColor, c.radius / 150.0, c.mark, 140)
        DungeonCartoon.CenterMsg(p, "ICE PRISON - get OUT of the ring!", c.mark)
    }
    DungeonCartoon.BossTell(s, c.mark)
    DungeonCartoon.BossAct(s, "prison", "melee_2h_idle", c.mark + 0.2, [
        [c.mark, function(s) {
            local caught = []
            foreach (spot in spots)
            {
                DungeonCartoon.Fx(spot + Vector(0, 0, 20), "frostbolt_impact", 1.0)
                DungeonCartoon.BossSound("shatter", null, spot)
                foreach (p in DungeonCartoon.BossHumans(spot, c.radius))
                    if (fabs(p.GetOrigin().z - spot.z) < 120.0 && caught.find(p) == null)
                    {
                        DungeonCartoon.Freeze(p, c.freeze, 0.0)
                        caught.append(p)
                    }
            }
            if (caught.len() > 0)
            {
                local v = caught[RandomInt(0, caught.len() - 1)]
                DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0799CCFF" + DungeonCartoon.PlayerName(v) + " \x07FFFFFFis encased in ice - " + s.bt.short + " leaps!")
                DungeonCartoon.BossLeapTo(s, "prisonleap", v.GetOrigin(), c.leap)
            }
        }],
    ])
}

// Glacial Slide: skates at someone and bounces toward the next.
function DungeonCartoon::Boss_fg_slide(s)
{
    DungeonCartoon.GlacialSlide(s, DungeonCartoon.BossByPhase(s.bt.slide.bounces, s), {})
}

function DungeonCartoon::GlacialSlide(s, left, used)
{
    local c = s.bt.slide
    local tgt = s.target
    if (tgt == null || !tgt.IsValid() || (tgt in used))
    {
        local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1500.0)
        local fresh = []
        foreach (p in pool)
            if (!(p in used))
                fresh.append(p)
        if (fresh.len() > 0) pool = fresh
        tgt = (pool.len() > 0) ? pool[RandomInt(0, pool.len() - 1)] : null
    }
    if (tgt == null)
        return
    used[tgt] <- true
    local pos = s.h.GetOrigin()
    local d = tgt.GetOrigin() - pos
    d.z = 0
    if (d.LengthSqr() < 1.0) d = DungeonCartoon.BossFwd(s)
    d.Norm()
    DungeonCartoon.BossFaceNow(s, d)
    local wind = (used.len() == 1) ? c.windup : c.windup * c.turn
    DungeonCartoon.BossLine(pos, d, c.speed * c.time, 80.0, wind + c.time)
    DungeonCartoon.BossTell(s, wind)
    local hitSet = {}
    DungeonCartoon.BossAct(s, "slide", "melee_2h_idle", wind + c.time, [
        [wind, function(s) { DungeonCartoon.BossSound("wind", s.h) }],
    ], function(s, t, dt) {
        if (t < wind)
            return
        local p0 = s.h.GetOrigin()
        s.cfg.speed = c.speed
        s.onPath = false
        s.dropOK = false
        local heading = DungeonCartoon.SummonMove(s.h, s, p0, d, dt)
        if (heading == null || heading.x * d.x + heading.y * d.y < 0.5)
        {
            // hit a wall: bounce off toward the next one
            DungeonCartoon.BossSound("impact", null, p0)
            DungeonCartoon.Fx(p0 + d * 40.0 + Vector(0, 0, 50), "frostbolt_impact", 0.8)
            s.act.total = t // (ends now - the fin bounces)
            return
        }
        local p1 = s.h.GetOrigin()
        foreach (p in DungeonCartoon.BossHumans(p1, c.width))
        {
            if (p in hitSet)
                continue
            hitSet[p] <- true
            s.frostNext <- c.frost
            DungeonCartoon.BossHurt(s, p, c.damage, c.push, p1 - d * 40.0)
        }
        if (Time() >= s.stepAt)
        {
            s.stepAt = Time() + 0.2
            DungeonCartoon.BossGlow(p1 + Vector(0, 0, 8), "150 210 255", 0.6, 1.5)
        }
    }, function(s) {
        if (left > 0 && !s.dead && !s.cancelling && Time() >= s.staggerUntil)
            DungeonCartoon.GlacialSlide(s, left - 1, used)
    })
}

// Frost Elementals.
function DungeonCartoon::Boss_fg_elementals(s)
{
    local c  = s.bt.elementals
    local n  = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.count, s), c.perHumans)
    if (n < 1)
        return
    local TS = DungeonCartoon.BossAnimTime(s, "melee_2h_slam", 3.6)
    local at = TS * 0.55
    local pos = s.h.GetOrigin()
    local spots = []
    for (local i = 0; i < n; i++)
    {
        local a = i * 6.2831853 / n + RandomFloat(-0.3, 0.3)
        local spot = DungeonCartoon.BossLandSpot(s, pos, pos + Vector(cos(a) * c.ring, sin(a) * c.ring, 0))
        spots.append(spot)
        DungeonCartoon.BossRing(spot, 60.0, at, c.color, 10)
    }
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0799CCFF" + s.bt.name + ": \x07FFFFFF\"RISE... CHILDREN OF THE ICE.\"")
    DungeonCartoon.BossTell(s, at)
    DungeonCartoon.BossAct(s, "elementals", "melee_2h_slam", TS, [
        [at, function(s) {
            DungeonCartoon.BossSound("impact", null, s.h.GetOrigin())
            local humans = DungeonCartoon.CountHumansAlive()
            local hp = c.hpBase + c.hpPerHuman * ((humans > 1) ? humans : 1)
            foreach (spot in spots)
            {
                local m = DungeonCartoon.SpawnBossMinion(s, spot, "Frost Elemental", hp, c.speed, c.scale, c.color, DungeonCartoon.ElementalUpdate)
                if (m == null)
                    continue
                m.onDie <- function(m, killed) {
                    DungeonCartoon.Fx(m.h.GetOrigin() + Vector(0, 0, 30), "frostbolt_impact", 1.0)
                    DungeonCartoon.BossSound("shatter", m.h)
                    if (killed)
                        foreach (p in DungeonCartoon.BossHumans(m.h.GetOrigin(), c.shatter))
                            DungeonCartoon.AddFrost(p, 15.0)
                    local b = m.boss
                    local left = DungeonCartoon.BossMinionsAlive(b, "Frost Elemental")
                    if (left == 0)
                    {
                        b.elemBackAt <- Time() + c.recall
                        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0766FF66The last Frost Elemental shatters - the Golem's shield is gone!")
                    }
                }
                DungeonCartoon.Fx(spot + Vector(0, 0, 10), "frostbolt_impact", 1.0)
            }
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0799CCFFFrost Elementals \x07FFFFFFshield the Golem - he takes far less damage until they're dead!")
        }],
    ])
}

// A Frost Elemental's mind: chase the nearest human, chill everyone near, hit.
function DungeonCartoon::ElementalUpdate(s, now, dt)
{
    local c   = s.boss.bt.elementals
    local pos = s.h.GetOrigin()
    local tg  = DungeonCartoon.BossNearestHuman(pos, 2500.0)
    if (!("chillAt" in s))
        s.chillAt <- 0.0
    if (now >= s.chillAt)
    {
        s.chillAt = now + 0.5
        foreach (p in DungeonCartoon.BossHumans(pos, c.radius))
        {
            DungeonCartoon.AddFrost(p, c.perSec * 0.5, true)
            DungeonCartoon.ChillSlow(p, c.slow, 0.6)
        }
    }
    if (tg == null)
        return
    local d = (tg.GetOrigin() - pos).Length()
    if (d <= c.hitRange && now >= s.nextHit)
    {
        s.nextHit = now + c.hitEvery
        s.h.AcceptInput("SetAnimation", "melee_dualwield_slash", null, null)
        DungeonCartoon.BossSound("swing", s.h)
        DungeonCartoon.BossDamagePlayer(tg, c.damage)
        DungeonCartoon.AddFrost(tg, c.frost)
        return
    }
    if (d > c.hitRange * 0.7)
    {
        s.cfg.speed = c.speed
        DungeonCartoon.BossMinionChase(s, tg, dt)
    }
}

// The Golem's ultimate: ABSOLUTE ZERO.
function DungeonCartoon::BossUlt_frost(s)
{
    // (2026-12-21) BLIZZARD GALE - see BossTypes.frost.ult. Was Absolute Zero (stand at a warm brazier).
    local u  = s.bt.ult
    local ph = DungeonCartoon.UltPhase(s)
    local c  = s.h.GetOrigin()
    local total = u.warn + ph.time
    local a0 = RandomFloat(0.0, 6.2831853)
    local st = { a = a0, w = Vector(cos(a0), sin(a0), 0), next = null, turnAt = u.warn + ph.turn, warned = false,
                 tick = 0.0, streaks = [], pin = {} }
    // the wind you can see: streaks of snow blowing across (pooled beams, moved every frame)
    for (local k = 0; k < u.streaks; k++)
    {
        local sp = c + Vector(RandomFloat(-u.reach, u.reach), RandomFloat(-u.reach, u.reach), RandomFloat(30.0, 110.0))
        st.streaks.append({ es = DungeonCartoon.UltBeam(s, sp, sp + st.w * u.streakLen, total + 0.5, u.color, 6.0), p = sp, side = RandomFloat(-1.0, 1.0) })
    }
    DungeonCartoon.BossSetScale(s, s.baseScale * u.scale, 1.0)
    DungeonCartoon.BossSound("wind", s.h)
    DungeonCartoon.BossAct(s, "ult", "melee_2h_idle", total, [
        [0.0, function(s) { DungeonCartoon.AoeBar(c - st.w * 500.0, st.w, 1000.0, u.color, u.warn) }],
        [u.warn, function(s) { DungeonCartoon.BossShake(c, 3.0, 2600.0, ph.time) }],
    ], function(s, t, dt) {
        local w = st.w
        s.galeWind <- w   // (where it blows now - the tests read it)
        // the streaks fly downwind; off the far side they come back in upwind
        foreach (k in st.streaks)
        {
            k.p = k.p + w * (u.streakSpeed * dt)
            local o = k.p - c
            if (o.x * w.x + o.y * w.y > u.reach)
            {
                local side = Vector(-w.y, w.x, 0) * (RandomFloat(-1.0, 1.0) * u.reach)
                k.p = c - w * u.reach + side + Vector(0, 0, RandomFloat(30.0, 110.0))
            }
            DungeonCartoon.UltBeamMove(k.es, k.p, k.p + w * u.streakLen)
        }
        // the wind turns: warned first (an arrow the new way), then it swings round
        if (!st.warned && t >= st.turnAt - u.warnTurn && st.turnAt < total - 0.5)
        {
            st.warned = true
            local na = st.a + RandomFloat(u.turnMin, u.turnMax) * 0.0174533 * ((RandomInt(0, 1) == 0) ? 1.0 : -1.0)
            st.next = na
            local nw = Vector(cos(na), sin(na), 0)
            DungeonCartoon.AoeBar(c - nw * 500.0, nw, 1000.0, u.color, u.warnTurn)
            DungeonCartoon.BossSound("wind", s.h)
            foreach (p in DungeonCartoon.BossHumans(c, 3000.0))
                DungeonCartoon.CenterMsg(p, "THE WIND TURNS - find new cover!", u.warnTurn)
        }
        if (st.next != null && t >= st.turnAt)
        {
            st.a = st.next
            st.w = Vector(cos(st.a), sin(st.a), 0)
            st.next = null
            st.warned = false
            st.turnAt = t + ph.turn
        }
        local left = total - t
        s.ultTag <- "INVULNERABLE - TAKE COVER FROM THE WIND (" + DungeonCartoon.UltSecs(left) + ")"
        if (t < u.warn)
            return
        local quarter = t >= st.tick
        if (quarter)
            st.tick = t + 0.25
        foreach (p in DungeonCartoon.BossHumans(c, 3000.0))
        {
            local eye = p.GetOrigin() + Vector(0, 0, 48)
            if (DC_TraceLine(eye, eye - w * u.shelter, s.h) < 1.0)
            {
                // sheltered: no wind, and you thaw
                if (quarter)
                {
                    if (p in DungeonCartoon.Frost)
                    {
                        local e = DungeonCartoon.Frost[p]
                        e.v = DungeonCartoon.FrostOf(p) - u.thaw * 0.25
                        if (e.v < 0.0) e.v = 0.0
                    }
                    DungeonCartoon.CenterMsg(p, "SHELTERED - out of the wind (frostbite " + DungeonCartoon.FrostOf(p).tointeger() + "%)", 0.5)
                }
                continue
            }
            // out in it: shoved downwind (a conveyor push - ground friction holds you at about `gust` u/s; crouch to brace)
            local duck = (p.GetFlags() & 2) != 0   // (FL_DUCKING)
            local v = p.GetAbsVelocity()
            local k2 = ph.gust * 4.0 * dt * (((p.GetFlags() & FL_ONGROUND) != 0) ? 1.0 : 0.4) * (duck ? u.brace : 1.0)
            p.SetAbsVelocity(Vector(v.x + w.x * k2, v.y + w.y * k2, v.z))
            if (!quarter)
                continue
            local feet = p.GetOrigin() + Vector(0, 0, 36)
            local pinned = DC_TraceLine(feet, feet + w * u.pin, s.h) < 1.0
            s.frostNext <- 0.0
            if (DungeonCartoon.IsFrozen(p))
            {
                DungeonCartoon.BossHurt(s, p, (u.frozenDps + (pinned ? u.pinDps : 0.0)) * 0.25, 0.0, c)
                DungeonCartoon.CenterMsg(p, "FROZEN SOLID IN THE GALE - it hurts!", 0.5)
                continue
            }
            DungeonCartoon.AddFrost(p, ph.cold * 0.25, true)
            if (pinned)
            {
                DungeonCartoon.BossHurt(s, p, u.pinDps * 0.25, 0.0, c)
                DungeonCartoon.CenterMsg(p, "PINNED TO THE WALL - get round to the sheltered side! (frostbite " + DungeonCartoon.FrostOf(p).tointeger() + "%)", 0.5)
            }
            else
                DungeonCartoon.CenterMsg(p, "IN THE GALE - get behind cover! (frostbite " + DungeonCartoon.FrostOf(p).tointeger() + "%)", 0.5)
        }
    }, function(s) {
        DungeonCartoon.BossUltCleanup(s)
        if (s.dead)
            return
        DungeonCartoon.BossSetScale(s, s.baseScale, 0.6)
        DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// A brazier's fire: a few small flames in the pit (inside its warm ring - the
// map's bigger fire particles stream out far past it).
function DungeonCartoon::BrazierFire(spot, life)
{
    DungeonCartoon.FxTimed(spot + Vector(0, 0, 20), "fireball", life - 0.3, life)
    for (local i = 0; i < 3; i++)
    {
        local a = i * 2.0943951
        DungeonCartoon.FxTimed(spot + Vector(cos(a) * 45.0, sin(a) * 45.0, 14), "fireball", life - 0.3, life)
    }
}

// Is `p` standing at one of these braziers?
function DungeonCartoon::AtBrazier(p, fires, radius)
{
    foreach (f in fires)
    {
        local o = p.GetOrigin() - f.pos
        if (o.x * o.x + o.y * o.y <= radius * radius && fabs(o.z) < 100.0)
            return true
    }
    return false
}

// His long reach: icicles build frostbite too.
function DungeonCartoon::BossFarHit_frost(s, spot, r)
{
    s.frostNext <- r.frost
    DungeonCartoon.BossHitRadius(s, spot, r.radius, r.damage, r.push)
}
DungeonCartoon.BossTypes.frost.farHit <- true

// ------------------------------------------------------------ Frost Golem, round 13
// Rolling Snowball: it rolls after someone, turning slowly - and grows as it goes. Bigger hits harder.
function DungeonCartoon::Boss_fg_snowball(s)
{
    local c = s.bt.snowball
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    local pos = s.h.GetOrigin()
    local d = tg.GetOrigin() - pos
    d.z = 0
    if (d.LengthSqr() < 1.0)
        d = DungeonCartoon.BossFwd(s)
    d.Norm()
    DungeonCartoon.BossFaceNow(s, d)
    DungeonCartoon.BossLine(pos, d, 600.0, 100.0, c.windup)
    DungeonCartoon.BossTell(s, c.windup)
    DungeonCartoon.BossAct(s, "snowball", "melee_2h_attack", c.windup + 0.6, [
        [c.windup, function(s) {
            local from = s.h.GetOrigin() + d * 80.0
            local ball = DungeonCartoon.BossDot(s, from + Vector(0, 0, c.r0), "235 245 255", c.r0 / 40.0, c.time + 0.3)
            // (round 42 - the user: the white ball was lost on the snow: a warning ring under it, as wide as it hits)
            local ring = DungeonCartoon.BossKeep(s, DungeonCartoon.AoeRing(from, c.r0 + 20.0, DungeonCartoon.BossCfg.warnColor, c.time + 0.4))
            DungeonCartoon.BossSound("frost", s.h)
            DungeonCartoon.RunOverTime(from, c.time + 0.4, { bs = s, ball = ball, ring = ring, p = from, dir = Vector(d.x, d.y, 0), last = Time(), hit = {}, fx = 0.0 }, function(v) {
                local now = Time()
                local t = now - v.started
                local dt = now - v.last
                v.last = now
                if (v.bs.dead || t >= c.time)
                {
                    if (v.ball != null && v.ball.IsValid())
                        v.ball.Kill()
                    if (v.ring != null && v.ring.IsValid())
                        v.ring.Kill()
                    DungeonCartoon.Fx(v.p + Vector(0, 0, 30), "frostbolt_impact", 1.0)
                    return false
                }
                local k = t / c.time
                local r = c.r0 + (c.r1 - c.r0) * k
                // turn (slowly) toward the one it's after
                if (tg.IsValid() && tg.IsAlive())
                {
                    local want = tg.GetOrigin() - v.p
                    want.z = 0
                    if (want.LengthSqr() > 1.0)
                    {
                        want.Norm()
                        local cr = v.dir.x * want.y - v.dir.y * want.x
                        local turn = c.turn * 0.01745329 * dt * ((cr > 0.0) ? 1.0 : -1.0)
                        if (fabs(cr) > 0.02)
                        {
                            local ca = cos(turn), sa = sin(turn)
                            v.dir = Vector(v.dir.x * ca - v.dir.y * sa, v.dir.x * sa + v.dir.y * ca, 0)
                        }
                    }
                }
                local step = c.speed * dt
                local f = DC_TraceLine(v.p + Vector(0, 0, 40), v.p + Vector(0, 0, 40) + v.dir * (step + r), v.bs.h)
                if (f < 1.0)
                {
                    // into a wall: it bursts
                    DungeonCartoon.Fx(v.p + Vector(0, 0, 30), "frostbolt_impact", 1.2)
                    DungeonCartoon.BossSound("shatter", null, v.p)
                    v.bs.frostNext <- c.frost
                    DungeonCartoon.BossHitRadius(v.bs, v.p, r + 60.0, c.damage[0], c.push * 0.6)
                    if (v.ball != null && v.ball.IsValid())
                        v.ball.Kill()
                    if (v.ring != null && v.ring.IsValid())
                        v.ring.Kill()
                    return false
                }
                v.p = DungeonCartoon.BossFloorAt(v.p.x + v.dir.x * step, v.p.y + v.dir.y * step, v.p.z)
                if (v.ball != null && v.ball.IsValid())
                {
                    v.ball.SetAbsOrigin(v.p + Vector(0, 0, r))
                    NetProps.SetPropFloat(v.ball, "m_flSpriteScale", r / 40.0)
                }
                DungeonCartoon.AoeRingSet(v.ring, v.p, r + 20.0)
                if (now >= v.fx)
                {
                    v.fx = now + 0.15
                    DungeonCartoon.Fx(v.p + Vector(0, 0, 6), "dc_dust_puff", 0.6)
                }
                foreach (h in DungeonCartoon.BossHumans(v.p, r + 20.0))
                {
                    if (h in v.hit || fabs(h.GetOrigin().z - v.p.z) > r + 40.0)
                        continue
                    v.hit[h] <- true
                    v.bs.frostNext <- c.frost
                    DungeonCartoon.BossHurt(v.bs, h, c.damage[0] + (c.damage[1] - c.damage[0]) * k, c.push, v.p - v.dir * 50.0)
                }
                return true
            })
        }],
    ])
}

// Frozen Tomb: someone is encased in ice - their team breaks them out (hit the ice), or it shatters on them.
function DungeonCartoon::Boss_fg_tomb(s)
{
    local c = s.bt.tomb
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 900.0)
    local n = DungeonCartoon.BossByPhase(c.count, s)
    if (pool.len() == 0)
        return
    DungeonCartoon.BossSound("frost", s.h)
    DungeonCartoon.BossTell(s, 0.6)
    DungeonCartoon.BossAct(s, "tomb", "melee_2h_slam", 1.2, [
        [0.6, function(s) {
            local hum = DungeonCartoon.CountHumansAlive()
            for (local i = 0; i < n && pool.len() > 0; i++)
            {
                local p = pool.remove(RandomInt(0, pool.len() - 1))
                if (!p.IsValid() || !p.IsAlive())
                    continue
                DungeonCartoon.Freeze(p, c.time, 0.0)
                DungeonCartoon.CenterMsg(p, "FROZEN TOMB - your team must break the ice!", c.time)
                DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0799CCFFFROZEN TOMB: \x07FFFFFFbreak " + DungeonCartoon.PlayerName(p) + " out of the ice!")
                local who = p
                DungeonCartoon.BossObject(s, p.GetOrigin(), "models/dungeon_cartoon_models/dungeon/rocks.mdl", "Ice Tomb",
                    c.hpBase + c.hpPerHuman * hum, 1.4, c.color,
                    function(o, now) {
                        if (!("until" in o))
                            o.until <- now + c.time
                        if (!who.IsValid() || !who.IsAlive())
                        {
                            o.hp = 0.0
                            return
                        }
                        if (now >= o.until)
                        {
                            // left in it: it shatters on them
                            DungeonCartoon.Unroot(who)
                            o.boss.frostNext <- 0.0
                            DungeonCartoon.BossHurt(o.boss, who, c.damage, 300.0, o.h.GetOrigin() + Vector(30, 0, 0))
                            DungeonCartoon.CenterMsg(who, "THE TOMB SHATTERS ON YOU!", 1.5)
                            o.shattered <- true
                            o.hp = 0.0
                        }
                    },
                    function(o, killed) {
                        DungeonCartoon.BossSound("shatter", null, o.h.GetOrigin())
                        if (!("shattered" in o) && who.IsValid() && who.IsAlive())
                            DungeonCartoon.Unroot(who)
                    })
            }
        }],
    ])
}

// Shatter Nova: ice crystals grow in a ring round him - then burst, shards flying straight out from each.
function DungeonCartoon::Boss_fg_nova(s)
{
    local c = s.bt.nova
    local center = s.h.GetOrigin()
    local n = DungeonCartoon.BossByPhase(c.crystals, s)
    local a0 = RandomFloat(0.0, 6.2831853)
    local spots = []
    for (local i = 0; i < n; i++)
    {
        local a = a0 + i * 6.2831853 / n
        local spot = DungeonCartoon.BossLandSpot(s, center, center + Vector(cos(a) * c.ring, sin(a) * c.ring, 0))
        spots.append([spot, a])
        DungeonCartoon.BossDot(s, spot + Vector(0, 0, 50), "160 220 255", 0.9, c.charge)
        // its shards' lanes, faintly
        for (local k = 0; k < c.shards; k++)
        {
            local sa = a + ((k - (c.shards - 1) * 0.5) * c.spread) * 0.01745329
            DungeonCartoon.BossLine(spot, Vector(cos(sa), sin(sa), 0), 420.0, 140.0, c.charge)
        }
    }
    DungeonCartoon.BossSound("frost", s.h)
    DungeonCartoon.BossTell(s, c.charge)
    DungeonCartoon.BossAct(s, "nova", "melee_2h_idle", c.charge + 0.5, [
        [c.charge, function(s) {
            DungeonCartoon.BossSound("shatter", null, center)
            foreach (sp in spots)
            {
                DungeonCartoon.Fx(sp[0] + Vector(0, 0, 40), "frostbolt_impact", 1.0)
                for (local k = 0; k < c.shards; k++)
                {
                    local sa = sp[1] + ((k - (c.shards - 1) * 0.5) * c.spread) * 0.01745329
                    local from = sp[0] + Vector(0, 0, 40)
                    local to = DungeonCartoon.BossReach(s, from, Vector(cos(sa), sin(sa), 0), c.range)
                    s.frostNext <- c.frost
                    DungeonCartoon.BossMissile(s, { from = from, to = to, speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage, push = c.push,
                        explode = 0.0, color = "170 225 255", scale = 0.6 })
                }
            }
        }],
    ])
}

// Whiteout: everyone's screen goes white for a while - and icicles keep falling on them.
function DungeonCartoon::Boss_fg_whiteout(s)
{
    local c = s.bt.whiteout
    local who = DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange)
    DungeonCartoon.BossSound("wind", s.h)
    DungeonCartoon.BossSound("roar", s.h)
    s.whiteout <- who
    foreach (p in who)
    {
        if ("ScreenFade" in getroottable())
            ScreenFade(p, 235, 245, 255, c.alpha, 0.6, c.time, 2 | 8) // (out, and stay - BossWhiteoutEnd fades it back)
        DungeonCartoon.CenterMsg(p, "WHITEOUT - keep moving, icicles are falling!", 2.0)
    }
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, "160 220 255", 2.2 * s.curScale, c.time)
    local events = []
    for (local i = 0; i < c.falls; i++)
        events.append([0.6 + i * (c.time - 0.6) / c.falls, function(s) {
            foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
            {
                local o = p.GetOrigin()
                DungeonCartoon.BossDrop(s, DungeonCartoon.BossFloorAt(o.x, o.y, o.z), c, c.delay, "160 220 255", "frostbolt_impact", "shatter")
            }
        }])
    events.append([c.time, function(s) { DungeonCartoon.BossWhiteoutEnd(s) }])
    DungeonCartoon.BossAct(s, "whiteout", "melee_2h_idle", 1.0, [])
    DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.time + 0.5, { bs = s, events = events, ei = 0 }, function(v) {
        local t = Time() - v.started
        while (v.ei < v.events.len() && t >= v.events[v.ei][0])
        {
            if (v.bs.dead)
                break
            v.events[v.ei][1](v.bs)
            v.ei++
        }
        if (v.bs.dead)
            DungeonCartoon.BossWhiteoutEnd(v.bs)
        return v.ei < v.events.len() && !v.bs.dead
    })
}

function DungeonCartoon::BossWhiteoutEnd(s)
{
    if (!("whiteout" in s) || s.whiteout == null)
        return
    foreach (p in s.whiteout)
        if (p.IsValid() && ("ScreenFade" in getroottable()))
            ScreenFade(p, 235, 245, 255, s.bt.whiteout.alpha, 0.8, 0.0, 1 | 16) // (back in, and clear it)
    s.whiteout = null
}

// Creeping Frost: cold clouds drift after the nearest human - freezing and slowing whoever they reach.
function DungeonCartoon::Boss_fg_creep(s)
{
    local c = s.bt.creep
    local n = DungeonCartoon.BossByPhase(c.count, s)
    local center = s.h.GetOrigin()
    DungeonCartoon.BossSound("wind", s.h)
    DungeonCartoon.BossAct(s, "creep", "melee_2h_slam", 1.0, [])
    for (local i = 0; i < n; i++)
    {
        local a = RandomFloat(0.0, 6.2831853)
        local start = DungeonCartoon.BossLandSpot(s, center, center + Vector(cos(a) * 200.0, sin(a) * 200.0, 0))
        local ring = DungeonCartoon.BossRingEnts(s, start, c.radius, "160 220 255", 10, c.time + 0.3, 0.4)
        DungeonCartoon.RunOverTime(start, c.time + 0.3, { bs = s, p = start, ring = ring, last = Time(), next = 0.0 }, function(v) {
            local now = Time()
            local dt = now - v.last
            v.last = now
            if (v.bs.dead || now - v.started >= c.time)
            {
                DungeonCartoon.BossRingKill(v.ring)
                return false
            }
            local tg = DungeonCartoon.BossNearestHuman(v.p, 1500.0)
            if (tg != null)
            {
                local d = tg.GetOrigin() - v.p
                d.z = 0
                local l = d.Length()
                if (l > 5.0)
                {
                    local step = c.speed * dt
                    local np = v.p + d * (((step < l) ? step : l) / l)
                    if (DC_TraceLine(v.p + Vector(0, 0, 40), np + Vector(0, 0, 40), v.bs.h) >= 1.0)
                        v.p = DungeonCartoon.BossFloorAt(np.x, np.y, v.p.z)
                }
            }
            DungeonCartoon.BossRingMove(v.ring, v.p)
            if (now < v.next)
                return true
            v.next = now + c.every
            DungeonCartoon.Fx(v.p + Vector(0, 0, 30), "frostbolt_impact", 0.5)
            foreach (h in DungeonCartoon.BossHumans(v.p, c.radius))
            {
                if (fabs(h.GetOrigin().z - v.p.z) > 100.0)
                    continue
                DungeonCartoon.BossDamagePlayer(h, c.damage)
                DungeonCartoon.AddFrost(h, c.frost, true)
                DungeonCartoon.ChillSlow(h, c.slow, c.every + 0.1)
                DungeonCartoon.CenterMsg(h, "CREEPING FROST - get away from the cloud!", 0.6)
            }
            return true
        })
    }
}

// =============================================================================
// THE BLACK KNIGHT
// =============================================================================
// Is his guard up? Whenever you can SEE it up: his shield-raised stance (he
// takes it between attacks when he's close to you, before an attack he's
// announced, and in Riposte Stance). Not while he walks, swings, recovers
// from a swing or catches his breath - hit him then.
function DungeonCartoon::KnightGuardUp(s, now)
{
    if (now < s.staggerUntil || s.state != "fight")
        return false
    return s.anim == "melee_blocking"
}

function DungeonCartoon::KnightFront(s, player)
{
    local o  = player.GetOrigin() - s.h.GetOrigin()
    local ol = sqrt(o.x * o.x + o.y * o.y)
    local f  = DungeonCartoon.BossFwd(s)
    return ol > 1.0 && (o.x * f.x + o.y * f.y) / ol > cos(s.bt.guard.frontAngle * 0.01745329)
}

function DungeonCartoon::BossDamaged_knight(s, damage, player, now)
{
    if (player == null)
        return damage
    local g = s.bt.guard

    // The duel: only the challenger can hurt him (and hurts him extra).
    if (("duel" in s) && s.duel != null)
    {
        if (player != s.duel.who)
        {
            DungeonCartoon.KnightMsg(s, player, "THE DUEL IS SACRED - you can't hurt him now!")
            return 0.0
        }
        damage *= s.bt.challenge.bonus
    }

    local dist  = (player.GetOrigin() - s.h.GetOrigin()).Length()
    local front = DungeonCartoon.KnightFront(s, player)

    // Riposte Stance: a melee hit from in front is countered - from behind, the stance breaks.
    if (s.act != null && s.act.name == "riposte" && dist <= s.bt.riposte.range)
    {
        if (front)
        {
            DungeonCartoon.KnightCounter(s, player)
            return 0.0
        }
        DungeonCartoon.KnightStanceBroken(s)
        return damage
    }

    if (!front || !DungeonCartoon.KnightGuardUp(s, now))
        return damage

    // Blocked (and a shot from afar is sent back).
    DungeonCartoon.Fx(s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 40.0 + Vector(0, 0, 80), "sword_impact", 0.5)
    DungeonCartoon.BossSound("clang", s.h)
    local d = DungeonCartoon.RecordOf(player)
    local special = d != null && ("specialAt" in d) && now - d.specialAt <= DungeonCartoon.BossCfg.specialWindow
    if (special)
    {
        // a special into his shield: his guard buckles (posture)
        DungeonCartoon.BossPosture(s, now)
        if (now >= s.nextStaggerAt)
        {
            s.posture += damage * (1.0 - g.blocked) * g.specialPosture
            if (s.posture >= DungeonCartoon.BossPostureMax(s))
                DungeonCartoon.BossStagger(s, DungeonCartoon.BossCfg.staggerTime)
        }
        DungeonCartoon.KnightMsg(s, player, "GUARD BUCKLING - specials break his posture!")
    }
    else if (dist > g.ranged)
    {
        local back = damage * g.reflect
        if (back > g.reflectMax) back = g.reflectMax
        DungeonCartoon.BossZap(s.h.GetOrigin() + Vector(0, 0, 80), player.GetCenter(), "150 90 255", 4.0, 0.25, 1.0)
        DungeonCartoon.BossDamagePlayer(player, back)
        DungeonCartoon.KnightMsg(s, player, "REFLECTED! His shield is up - hit him after he attacks, or from behind")
    }
    else
        DungeonCartoon.KnightMsg(s, player, "BLOCKED - hit him right after he attacks, or from behind!")
    return damage * g.blocked
}

function DungeonCartoon::KnightMsg(s, player, msg)
{
    local key = player.entindex()
    local now = Time()
    if (!(key in s.blockMsgAt) || now >= s.blockMsgAt[key])
    {
        s.blockMsgAt[key] <- now + 1.5
        DungeonCartoon.CenterMsg(player, msg, 1.5)
    }
}

function DungeonCartoon::BossTag_knight(s, now)
{
    if (("duel" in s) && s.duel != null)
        return "   DUEL: " + DungeonCartoon.PlayerName(s.duel.who)
    if (s.act != null && s.act.name == "riposte")
        return "   RIPOSTE STANCE - GO BEHIND HIM"
    if (DungeonCartoon.KnightGuardUp(s, now))
        return "   GUARD UP"
    return ""
}

function DungeonCartoon::BossWhen_NoDuel(s)
{
    return !("duel" in s) || s.duel == null
}

// Oathbreaker: black flames where his strikes land (his last phases).
function DungeonCartoon::BossFlameAt(s, pos)
{
    if (!("flame" in s.bt) || s.phase < s.bt.flame.from)
        return
    local c = s.bt.flame
    local at = DungeonCartoon.BossGround(pos.x, pos.y, s.h.GetOrigin().z)
    // (glows, not a fire particle - the map's fire particles spread far past the patch)
    DungeonCartoon.BossGlow(at + Vector(0, 0, 18), "150 70 240", 0.9, c.life, 210)
    DungeonCartoon.BossGlow(at + Vector(0, 0, 42), "90 20 170", 0.6, c.life, 170)
    DungeonCartoon.Fx(at + Vector(0, 0, 20), "fulgor", 0.6)
    DungeonCartoon.BossPatch(s, at, c.radius, c.life, c.every, "120 40 200", null, function(bs, p) {
        DungeonCartoon.BossDamagePlayer(p, c.damage)
        DungeonCartoon.CenterMsg(p, "BLACK FLAMES - get out!", 0.6)
    })
}

// A strike: sometimes held back (a feint), then released.
function DungeonCartoon::Boss_bk_slash(s)
{
    local c = s.bt.slash
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 2.0)
    local hit = T * c.at
    local feint = RandomFloat(0.0, 1.0) < c.feint
    local hold = feint ? RandomFloat(c.hold[0], c.hold[1]) : 0.0
    local up = hit * 0.6
    DungeonCartoon.BossTell(s, hit + hold)
    local events = [
        [hit + hold, function(s) {
            DungeonCartoon.BossSound("blade", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
            DungeonCartoon.BossFlameAt(s, s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * c.range * 0.6)
        }],
    ]
    if (feint)
    {
        events.insert(0, [up, function(s) { s.h.AcceptInput("SetPlaybackRate", "0.05", null, null) }])
        events.insert(1, [up + hold, function(s) { s.h.AcceptInput("SetPlaybackRate", s.rate.tostring(), null, null) }])
    }
    DungeonCartoon.BossAct(s, "slash", "melee_1h_slash", T + hold, events,
        function(s, t, dt) { if (t < hit + hold - 0.1) DungeonCartoon.FaceTarget(s, dt, 280.0) },
        function(s) { s.h.AcceptInput("SetPlaybackRate", s.rate.tostring(), null, null) })
}

// Relentless Blade: 3-5 strikes chained, slash and stab, stepping in.
function DungeonCartoon::Boss_bk_combo(s)
{
    DungeonCartoon.KnightStrike(s, DungeonCartoon.BossByPhase(s.bt.combo.strikes, s), 0)
}

function DungeonCartoon::KnightStrike(s, left, i)
{
    local stab = (i % 2) == 1
    local anim = stab ? "melee_1h_stab" : "melee_1h_slash"
    local c = stab ? s.bt.stab : s.bt.slash
    local T = DungeonCartoon.BossAnimTime(s, anim, stab ? 1.8 : 2.0)
    local hit = T * c.at
    local cut = hit + (T - hit) * 0.35 // the next strike starts before this one fully ends
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossAct(s, "combo", anim, cut + s.bt.combo.gap, [
        [hit, function(s) {
            DungeonCartoon.BossSound("blade", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
            DungeonCartoon.BossFlameAt(s, s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * c.range * 0.6)
        }],
    ], function(s, t, dt) {
        DungeonCartoon.FaceTarget(s, dt, 240.0)
        if (t < hit)
        {
            s.cfg.speed = s.bt.combo.step / hit
            DungeonCartoon.SummonMove(s.h, s, s.h.GetOrigin(), DungeonCartoon.BossFwd(s), dt)
        }
    }, function(s) {
        if (left > 1 && !s.dead && !s.cancelling && Time() >= s.staggerUntil)
            DungeonCartoon.KnightStrike(s, left - 1, i + 1)
    })
}

// Lunging Thrust: a long dash, sword first.
function DungeonCartoon::Boss_bk_thrust(s)
{
    local c = s.bt.thrust
    if (s.target == null)
        return
    local pos = s.h.GetOrigin()
    local d = s.target.GetOrigin() - pos
    d.z = 0
    if (d.LengthSqr() < 1.0) d = DungeonCartoon.BossFwd(s)
    d.Norm()
    DungeonCartoon.BossFaceNow(s, d)
    DungeonCartoon.BossLine(pos, d, c.length, 70.0, c.windup + c.length / c.speed)
    DungeonCartoon.BossTell(s, c.windup)
    local hitSet = {}
    local T = c.length / c.speed
    DungeonCartoon.BossAct(s, "thrust", "melee_block", c.windup + T + 0.35, [
        [c.windup, function(s) { DungeonCartoon.BossAnim(s, "melee_1h_stab", true); DungeonCartoon.BossSound("blade", s.h) }],
    ], function(s, t, dt) {
        if (t < c.windup)
        {
            DungeonCartoon.BossFace(s, d, dt, 90.0)
            return
        }
        if (t > c.windup + T)
            return
        local p0 = s.h.GetOrigin()
        s.cfg.speed = c.speed
        s.onPath = false
        local heading = DungeonCartoon.SummonMove(s.h, s, p0, d, dt)
        if (heading == null)
            return
        local p1 = s.h.GetOrigin() + d * 60.0
        foreach (p in DungeonCartoon.BossHumans(p1, c.width))
        {
            if (p in hitSet)
                continue
            hitSet[p] <- true
            DungeonCartoon.BossHurt(s, p, c.damage, c.push, p1 - d * 60.0)
        }
    })
}

// A stun: can't move or jump for `time`.
function DungeonCartoon::Stun(p, time, msg = "STUNNED!")
{
    if (!p.IsValid() || !p.IsAlive())
        return
    DungeonCartoon.ApplySlow(p, 0.1, time)
    DungeonCartoon.NoJump(p, time)
    DungeonCartoon.CenterMsg(p, msg, time)
}

// Shield Bash: stuns - and the sword follows on whoever it stunned.
function DungeonCartoon::Boss_bk_bash(s)
{
    local c = s.bt.bash
    local T = DungeonCartoon.BossAnimTime(s, "melee_block_attack", 1.35)
    local hit = T * c.at
    local st = { stunned = [] }
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossAct(s, "bash", "melee_block_attack", T + c.followAt + 0.6, [
        [hit, function(s) {
            DungeonCartoon.BossSound("clang", s.h)
            local pos = s.h.GetOrigin()
            local f = DungeonCartoon.BossFwd(s)
            foreach (p in DungeonCartoon.BossInCone(pos, f, c.range * s.curScale / s.bt.scale, c.angle))
            {
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
                DungeonCartoon.Stun(p, c.stun)
                st.stunned.append(p)
            }
        }],
        [T + c.followAt, function(s) {
            // the follow-up on whoever's stunned (if they're still in reach)
            if (st.stunned.len() == 0)
            {
                s.act.total = Time() - s.act.t0 + 0.2
                return
            }
            local v = st.stunned[0]
            if (v.IsValid())
                DungeonCartoon.BossFaceNow(s, v.GetOrigin() - s.h.GetOrigin())
            DungeonCartoon.BossAnim(s, "melee_1h_stab", true)
            DungeonCartoon.BossSound("blade", s.h)
            DungeonCartoon.BossHitArc(s, s.bt.stab.range, 35.0, s.bt.stab.damage, s.bt.stab.push)
        }],
    ], function(s, t, dt) { if (t < hit) DungeonCartoon.FaceTarget(s, dt, 260.0) })
}

// Shadow Blades: blades gather above him, then fly one after another.
function DungeonCartoon::Boss_bk_daggers(s)
{
    local c = s.bt.daggers
    local n = DungeonCartoon.BossByPhase(c.blades, s)
    local targets = DungeonCartoon.BossPickSome(s, DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.targets, s), c.perHumans), 1500.0)
    if (targets.len() == 0)
        return
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 2.0)
    local ready = T * c.at
    local blades = []
    local events = [
        [0.0, function(s) {
            for (local i = 0; i < n; i++)
            {
                local a = (s.yaw + 90.0 + (i - (n - 1) * 0.5) * 30.0) * 0.01745329
                local p = s.h.GetOrigin() + Vector(cos(a) * 60.0, sin(a) * 60.0, 200.0 * s.curScale)
                local g = SpawnEntityFromTable("env_sprite", { origin = p, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = c.color,
                    renderamt = 255, scale = 0.7, spawnflags = 1 })
                if (g != null)
                {
                    blades.append(g)
                    s.ultEnts.append(g)
                    EntFireByHandle(g, "Kill", "", ready + n * c.gap + 0.5, null, null)
                }
            }
            DungeonCartoon.BossSound("dark", s.h)
        }],
    ]
    for (local i = 0; i < n; i++)
    {
        local k = i
        events.append([ready + k * c.gap, function(s) {
            local tg = targets[k % targets.len()]
            if (!tg.IsValid() || !tg.IsAlive())
                return
            local from = (k < blades.len() && blades[k].IsValid()) ? blades[k].GetOrigin() : s.h.GetOrigin() + Vector(0, 0, 200)
            if (k < blades.len() && blades[k].IsValid())
                blades[k].Kill()
            local to = tg.GetCenter()
            local dir = to - from
            dir.Norm()
            local f = DC_TraceLine(from, from + dir * c.range, s.h)
            DungeonCartoon.BossSound("blade", s.h)
            DungeonCartoon.BossMissile(s, { from = from, to = from + dir * (c.range * f), speed = c.speed, arc = 0.0, radius = c.radius,
                damage = c.damage, push = c.push, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.6 })
        }])
    }
    DungeonCartoon.BossAct(s, "daggers", "melee_1h_slash", ready + n * c.gap + 0.3, events,
        function(s, t, dt) { DungeonCartoon.FaceTarget(s, dt, 200.0) })
}

// Falling Star: a great leap - and a dark wave rolls out where he lands.
function DungeonCartoon::Boss_bk_leap(s)
{
    local c = s.bt.leap
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    DungeonCartoon.BossLeapTo(s, "leap", tg.GetOrigin(), c, function(s) {
        if (s.dead || s.cancelling)
            return
        local w = c.wave
        local center = s.h.GetOrigin()
        local life = w.reach / w.speed + 0.5
        DungeonCartoon.BossSound("dark", null, center)
        local ring = DungeonCartoon.BossWaveRing(center, w.points, w.color, w.beamWidth, life)
        DungeonCartoon.RunOverTime(center, life, { bs = s, center = center, hit = {}, lastR = 0.0, ring = ring }, function(v) {
            local rad = (Time() - v.started) * w.speed
            if (rad > w.reach || v.bs.dead)
            {
                DungeonCartoon.BossWaveRingKill(v.ring)
                return false
            }
            DungeonCartoon.BossWaveRingSet(v.ring, v.center, rad)
            foreach (p in DungeonCartoon.BossHumans(v.center, rad + w.width))
            {
                if (p in v.hit || !(p.GetFlags() & FL_ONGROUND))
                    continue
                local o = p.GetOrigin() - v.center
                if (sqrt(o.x * o.x + o.y * o.y) < v.lastR - w.width)
                    continue
                v.hit[p] <- true
                DungeonCartoon.BossHurt(v.bs, p, w.damage, w.push, v.center)
            }
            v.lastR = rad
            return true
        })
    })
}

// Riposte Stance: wait for someone to hit him from the front.
function DungeonCartoon::Boss_bk_riposte(s)
{
    local c = s.bt.riposte
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, "180 120 255", 1.3 * s.curScale, c.hold)
    DungeonCartoon.BossAct(s, "riposte", "melee_blocking", c.hold, [], function(s, t, dt) {
        DungeonCartoon.FaceTarget(s, dt, 140.0)
        if (s.anim != "melee_blocking")
            DungeonCartoon.BossAnim(s, "melee_blocking")
    })
}

function DungeonCartoon::KnightCounter(s, player)
{
    local c = s.bt.riposte.counter
    DungeonCartoon.BossCancelAct(s)
    DungeonCartoon.BossFaceNow(s, player.GetOrigin() - s.h.GetOrigin())
    DungeonCartoon.BossAnim(s, "melee_block_attack", true)
    DungeonCartoon.BossSound("clang", s.h)
    DungeonCartoon.BossSound("blade", s.h)
    DungeonCartoon.Fx(player.GetCenter(), "sword_impact", 0.8)
    DungeonCartoon.BossHurt(s, player, c.damage, c.push, s.h.GetOrigin())
    DungeonCartoon.Stun(player, c.stun, "COUNTERED! Don't hit his guard - go behind him")
    s.nextActionAt = Time() + 0.8
}

function DungeonCartoon::KnightStanceBroken(s)
{
    DungeonCartoon.BossCancelAct(s)
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), 1500.0))
        DungeonCartoon.CenterMsg(p, "STANCE BROKEN - HIT HIM!", 1.5)
    DungeonCartoon.BossExhaust(s, s.bt.riposte.broken)
}

// Knight's Challenge: a duel in a dark circle.
function DungeonCartoon::Boss_bk_challenge(s)
{
    local c = s.bt.challenge
    local who = s.target
    if (who == null || !who.IsValid() || !who.IsAlive())
        return
    local center = s.h.GetOrigin() + (who.GetOrigin() - s.h.GetOrigin()) * 0.5
    center = DungeonCartoon.BossGround(center.x, center.y, s.h.GetOrigin().z)
    s.duel <- { who = who, center = center, until = Time() + c.time, next = 0.0 }
    s.gapMul = DungeonCartoon.KnightGap(s) * c.gap
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AA66FF" + s.bt.name + ": \x07FFFFFF\"" + DungeonCartoon.PlayerName(who) + "! I CHALLENGE YOU!\"")
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07CCCCCCA duel - everyone else, stay OUT of the circle. " + DungeonCartoon.PlayerName(who) + ": fight him (you hurt him extra), don't leave!")
    DungeonCartoon.CenterMsg(who, "YOU'VE BEEN CHALLENGED - fight him in the circle!", 3.0)
    DungeonCartoon.BossRing(center, c.radius, c.time, c.color, 24)
    DungeonCartoon.BossPillar(s, center, c.color, c.time, 300.0)
    DungeonCartoon.BossSound("dark", s.h)
    DungeonCartoon.BossAct(s, "challenge", "melee_block", 0.8, [])
    s.nextActionAt = Time() + 0.9
}

// Every frame while a duel's on (from BossTick_knight).
function DungeonCartoon::KnightDuelTick(s, now)
{
    local du = s.duel
    local c  = s.bt.challenge
    local who = du.who
    if (!who.IsValid() || !who.IsAlive() || who.GetTeam() != DC_HUMAN_TEAM)
    {
        // the challenger fell
        DungeonCartoon.KnightDuelEnd(s)
        s.hp += s.maxhp * c.heal
        if (s.hp > s.maxhp) s.hp = s.maxhp
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AA66FF" + s.bt.name + ": \x07FFFFFF\"UNWORTHY.\" \x07AAAAAA(the duel is lost - he recovers some health)")
        return
    }
    if (now >= du.until)
    {
        DungeonCartoon.KnightDuelEnd(s)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0766FF66" + DungeonCartoon.PlayerName(who) + " survives the duel! \x07FFFFFFThe Knight is shaken - HIT HIM!")
        DungeonCartoon.BossCancelAct(s)
        DungeonCartoon.BossExhaust(s, c.reward)
        return
    }
    // always on the challenger
    s.target = who
    s.retargetAt = now + 1.0
    if (now < du.next)
        return
    du.next = now + 0.3
    // the challenger left the circle (however far): the coward is dragged back
    local wo = who.GetOrigin() - du.center
    if (wo.x * wo.x + wo.y * wo.y > c.radius * c.radius)
    {
        DungeonCartoon.BossDamagePlayer(who, c.coward)
        local back = Vector(-wo.x, -wo.y, 0)
        back.Norm()
        who.SetAbsVelocity(Vector(back.x * 700.0, back.y * 700.0, 250.0))
        DungeonCartoon.CenterMsg(who, "COWARD! You can't leave the duel!", 1.5)
    }
    // everyone else: out of the circle
    foreach (p in DungeonCartoon.BossHumans(du.center, c.radius))
    {
        if (p != who)
        {
            DungeonCartoon.BossDamagePlayer(p, c.outside)
            DungeonCartoon.ApplyKnockback(s.h, p, c.outsidePush, du.center)
            DungeonCartoon.CenterMsg(p, "DON'T INTERFERE - stay out of the duel circle!", 1.0)
        }
    }
}

function DungeonCartoon::BossTick_knight(s, now, dt)
{
    if (!("duel" in s) || s.duel == null)
        return
    if (s.state == "phase" || s.state == "ult")
        DungeonCartoon.KnightDuelEnd(s) // (a phase change ends it)
    else
        DungeonCartoon.KnightDuelTick(s, now)
}

// His normal pause between attacks for this phase.
function DungeonCartoon::KnightGap(s)
{
    return (s.phase > 0) ? s.bt.phases[s.phase - 1].gap : 1.0
}

function DungeonCartoon::KnightDuelEnd(s)
{
    s.duel = null
    s.gapMul = DungeonCartoon.KnightGap(s)
}

// The Knight's ultimate: LAST LIGHT - flares to turn from (gold) or face (purple).
function DungeonCartoon::BossUlt_knight(s)
{
    local u  = s.bt.ult
    local ph = DungeonCartoon.UltPhase(s)
    local center = s.h.GetOrigin()
    local st = { endsAt = 0.0, gold = true, dark = [], glow = null }
    local events = []
    local t = 1.0
    local darkFor = 1.0 + ph.flares * (ph.time + ph.gap)
    if (!("llCasts" in s))
        s.llCasts <- 0
    local alpha = u.dark.alpha + u.dark.step * s.llCasts
    if (alpha > u.dark.max)
        alpha = u.dark.max
    s.llCasts++
    DungeonCartoon.BossSetScale(s, s.baseScale * u.scale, 1.0)
    events.append([0.0, function(s) {
        st.dark = DungeonCartoon.BossHumans(center, DungeonCartoon.BossCfg.hudRange)
        foreach (p in st.dark)
        {
            if ("ScreenFade" in getroottable())
                ScreenFade(p, u.dark.color[0], u.dark.color[1], u.dark.color[2], alpha, 0.8, darkFor, 2)   // (for as long as it lasts - gone by itself even if he dies mid-way)
            DungeonCartoon.CenterMsg(p, "LAST LIGHT - GOLD: turn your back on him. PURPLE: face him!", 2.5)
        }
        DungeonCartoon.BossSound("roar", s.h)
    }])
    local seq = []
    for (local w = 0; w < ph.flares; w++)
    {
        // the first is always gold; once purple can come, never three of one colour in a row
        local gold = (w == 0) || RandomFloat(0.0, 1.0) >= ph.facing
        if (ph.facing > 0.0 && w >= 2 && seq[w - 1] == gold && seq[w - 2] == gold)
            gold = !gold
        seq.append(gold)
        local g = gold
        events.append([t, function(s) {
            st.gold = g
            st.endsAt = Time() + ph.time
            DungeonCartoon.LastLightClear(st)
            st.glow = DungeonCartoon.BossGlow(s.h.GetOrigin() + Vector(0, 0, 120), g ? u.gold : u.purple, 3.0, ph.time + 0.2, 230)
            foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), u.range))
                DungeonCartoon.CenterMsg(p, g ? "GOLD - TURN YOUR BACK ON HIM!" : "PURPLE - FACE HIM!", 1.5)
            DungeonCartoon.BossSound("dark", s.h)
            DungeonCartoon.BossAnim(s, "melee_block", true)
        }])
        events.append([t + ph.time, function(s) {
            local here = s.h.GetOrigin()
            DungeonCartoon.LastLightClear(st)
            DungeonCartoon.BossSound("swords", null, here)
            DungeonCartoon.BossShake(here, 8.0, 3000.0, 0.6)
            DungeonCartoon.Fx(here + Vector(0, 0, 120), g ? "shockwave" : "shockwave_b", 1.2)
            foreach (p in DungeonCartoon.BossHumans(here, u.range))
            {
                if (!DungeonCartoon.LastLightHit(s, p, g, u))
                    continue
                DungeonCartoon.BossHurt(s, p, u.damage, u.push, here)
                if (g)
                {
                    if ("ScreenFade" in getroottable())
                        ScreenFade(p, u.blind.color[0], u.blind.color[1], u.blind.color[2], u.blind.alpha, u.blind.fade, u.blind.hold, 1)   // (a white flash that fades)
                    DungeonCartoon.ApplySlow(p, u.slow, u.slowTime)
                    DungeonCartoon.CenterMsg(p, "BLINDED - you looked into the flare!", 1.2)
                }
                else
                {
                    DungeonCartoon.Fx(p.GetCenter(), "sword_impact", 0.5)
                    DungeonCartoon.CenterMsg(p, "STRUCK FROM BEHIND - face him on purple!", 1.2)
                }
            }
        }])
        t += ph.time + ph.gap
    }
    DungeonCartoon.BossAct(s, "ult", "melee_2h_slam", t, events, function(s, tt, dt) {
        local left = st.endsAt - Time()
        s.ultTag = "INVULNERABLE - " + (st.gold ? "GOLD: TURN AWAY" : "PURPLE: FACE HIM") + ((left > 0.0) ? " (" + (left + 0.99).tointeger() + "s)" : "")
    }, function(s) {
        DungeonCartoon.LastLightClear(st)
        foreach (p in st.dark)
            if (p.IsValid() && ("ScreenFade" in getroottable()))
                ScreenFade(p, u.dark.color[0], u.dark.color[1], u.dark.color[2], alpha, 0.8, 0.0, 1 | 16)   // (back in)
        st.dark = []
        if (s.dead)
            return
        DungeonCartoon.BossSetScale(s, s.baseScale, 0.6)
        DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// Is `p` looking at him (within u.cone degrees, flat)? Gold hits the lookers he can see; purple everyone else.
function DungeonCartoon::LastLightLooking(s, p, u)
{
    local to = s.h.GetOrigin() - p.GetOrigin()
    to = Vector(to.x, to.y, 0)
    local len = to.Length()
    if (len < 1.0)
        return true
    local yaw = p.EyeAngles().y * 0.01745329
    return (cos(yaw) * to.x + sin(yaw) * to.y) / len >= cos(u.cone * 0.01745329)
}

function DungeonCartoon::LastLightHit(s, p, gold, u)
{
    local looking = DungeonCartoon.LastLightLooking(s, p, u)
    if (!gold)
        return !looking
    return looking && DungeonCartoon.ClearShot(p.EyePosition(), s.h.GetOrigin() + Vector(0, 0, 100))   // (a pillar between: safe)
}

function DungeonCartoon::LastLightClear(st)
{
    if (st.glow != null && st.glow.IsValid())
        st.glow.Kill()
    st.glow = null
}

// ------------------------------------------------------------ Black Knight, round 13
function DungeonCartoon::BossWhen_NoStandard(s)
{
    return !("standard" in s) || s.standard == null || s.standard.dead
}

// Dark Standard: he plants his standard - while he's near it he takes much less damage. Destroy it, or lure him off.
function DungeonCartoon::Boss_bk_standard(s)
{
    local c = s.bt.standard
    local pos = s.h.GetOrigin()
    local spot = DungeonCartoon.BossLandSpot(s, pos, pos - DungeonCartoon.BossFwd(s) * 140.0)
    DungeonCartoon.BossSound("dark", s.h)
    DungeonCartoon.BossTell(s, 0.8)
    DungeonCartoon.BossAct(s, "standard", "melee_2h_slam", 1.4, [
        [0.8, function(s) {
            local hp = c.hpBase + c.hpPerHuman * DungeonCartoon.CountHumansAlive()
            DungeonCartoon.BossShake(spot, 8.0, 900.0, 0.6)
            DungeonCartoon.Fx(spot + Vector(0, 0, 8), "shockwave_b", 1.0)
            // (round 43d - the user: the ring stayed after the standard was broken: its ring and pillar go with it)
            local fx = DungeonCartoon.BossRing(spot, c.radius, c.time, c.color, 24)
            fx.extend(DungeonCartoon.BossPillar(s, spot, c.color, c.time, 320.0))
            s.standard <- DungeonCartoon.BossObject(s, spot, "models/dungeon_cartoon_models/dungeon/pillar_decorated.mdl", "Dark Standard", hp, 0.8, "120 60 170",
                function(o, now) {
                    if (!("until" in o))
                        o.until <- now + c.time
                    if (now >= o.until)
                        o.hp = 0.0
                },
                function(o, killed) {
                    foreach (e in fx)
                        if (e != null && e.IsValid())
                            e.Kill()
                    if (killed)
                        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0766FF66The Dark Standard falls - he's no longer warded!")
                })
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AA66FFDARK STANDARD: \x07FFFFFFhe takes half damage near it - destroy it or lure him away!")
        }],
    ])
}

// Shield Throw: his shield flies at someone (straight - sidestep it), then bounces on to the nearest other human.
function DungeonCartoon::Boss_bk_shield(s)
{
    local c = s.bt.shield
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 1.4)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "shield", "melee_1h_slash", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local from = s.h.GetOrigin() + Vector(0, 0, 60)
            local aim = tg.IsValid() ? tg.GetOrigin() + Vector(0, 0, 40) : from + DungeonCartoon.BossFwd(s) * 600.0
            local d = aim - from
            d.Norm()
            local spr = DungeonCartoon.BossDot(s, from, c.color, 0.8, 8.0)
            local bounces = DungeonCartoon.BossByPhase(c.bounces, s)
            // leg 0: straight along d (it can be dodged); then homing on each next one
            DungeonCartoon.RunOverTime(from, 8.0, { bs = s, spr = spr, p = from, d = d, tg = null, left = bounces, hit = {}, flown = 0.0, last = Time(), home = false }, function(v) {
                local now = Time()
                local dt = now - v.last
                v.last = now
                if (v.bs.dead || v.spr == null || !v.spr.IsValid())
                    return false
                local step = c.speed * dt
                if (v.home)
                {
                    local to = v.bs.h.GetOrigin() + Vector(0, 0, 60) - v.p
                    if (to.Length() <= step + 40.0)
                    {
                        v.spr.Kill()
                        return false
                    }
                    to.Norm()
                    v.p = v.p + to * step
                }
                else if (v.tg == null)
                {
                    v.p = v.p + v.d * step
                    v.flown += step
                    if (v.flown > 1100.0 || DC_TraceLine(v.p - v.d * step, v.p, v.bs.h) < 1.0)
                        v.home = true
                }
                else
                {
                    if (!v.tg.IsValid() || !v.tg.IsAlive())
                        v.home = true
                    else
                    {
                        local to = v.tg.GetOrigin() + Vector(0, 0, 40) - v.p
                        local l = to.Length()
                        v.p = v.p + to * (((step < l) ? step : l) / ((l > 1.0) ? l : 1.0))
                    }
                }
                v.spr.SetAbsOrigin(v.p)
                if (v.home)
                    return true
                foreach (h in DungeonCartoon.BossHumans(v.p, c.radius + 16.0))
                {
                    if (h in v.hit || fabs(h.GetOrigin().z + 40.0 - v.p.z) > 70.0)
                        continue
                    v.hit[h] <- true
                    DungeonCartoon.BossHurt(v.bs, h, c.damage, c.push, v.p)
                    DungeonCartoon.BossSound("clang", h)
                    v.left--
                    // on to the nearest one it hasn't hit
                    local next = null, bd = c.jump
                    foreach (q in DungeonCartoon.BossHumans(h.GetOrigin(), c.jump))
                    {
                        if (q in v.hit)
                            continue
                        local dd = (q.GetOrigin() - h.GetOrigin()).Length()
                        if (dd < bd)
                        {
                            bd = dd
                            next = q
                        }
                    }
                    if (v.left < 0 || next == null)
                        v.home = true
                    else
                    {
                        v.tg = next
                        DungeonCartoon.CenterMsg(next, "THE SHIELD BOUNCES TO YOU!", 1.0)
                    }
                    break
                }
                return true
            })
        }],
    ], function(s, t, dt) { if (t < T * c.at && tg.IsValid()) DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, 300.0) })
}

// Spectral Cavalry: ghost riders charge down lanes across the arena - one lane through each of a few of them.
function DungeonCartoon::Boss_bk_cavalry(s)
{
    local c = s.bt.cavalry
    local n = DungeonCartoon.BossByPhase(c.lanes, s)
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1800.0)
    if (pool.len() == 0)
        return
    local a = RandomFloat(0.0, 6.2831853)
    local d = Vector(cos(a), sin(a), 0)
    DungeonCartoon.BossSound("dark", s.h)
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossAct(s, "cavalry", "melee_2h_attack", 1.2, [])
    for (local i = 0; i < n && pool.len() > 0; i++)
    {
        local p = pool.remove(RandomInt(0, pool.len() - 1))
        local mid = p.GetOrigin() + Vector(0, 0, 40)
        local from = DungeonCartoon.BossReach(s, mid, d * -1.0, c.length * 0.5)
        local to = DungeonCartoon.BossReach(s, mid, d, c.length * 0.5)
        local delay = c.warn + i * c.stagger
        local L = (to - from).Length()
        DungeonCartoon.BossLine(from - Vector(0, 0, 40), d, L, 100.0, delay)
        DungeonCartoon.CenterMsg(p, "SPECTRAL CAVALRY - get out of the red lane!", delay)
        DungeonCartoon.RunOverTime(from, delay + L / c.speed + 0.6, { bs = s, from = from, to = to, L = L, rider = null, last = 0.0, hit = {} }, function(v) {
            local t = Time() - v.started
            if (v.bs.dead)
            {
                if (v.rider != null && v.rider.IsValid())
                    v.rider.Kill()
                return false
            }
            if (t < delay)
                return true
            if (v.rider == null)
            {
                v.rider = DungeonCartoon.BossPhantom(v.bs, v.from - Vector(0, 0, 40), c.color, c.alpha)
                if (v.rider != null)
                {
                    DungeonCartoon.BossKeep(v.bs, v.rider)
                    v.rider.SetLocalAngles(QAngle(0, atan2(d.y, d.x) * 57.29578, 0))
                    v.rider.AcceptInput("SetAnimation", "running_a", null, null)
                }
                DungeonCartoon.BossSound("swing", null, v.from)
            }
            local dist = (t - delay) * c.speed
            if (dist > v.L)
                dist = v.L
            local at = v.from + d * dist
            if (v.rider != null && v.rider.IsValid())
                v.rider.SetAbsOrigin(at - Vector(0, 0, 40))
            foreach (h in DungeonCartoon.BossNearSegment(v.from + d * v.last - Vector(0, 0, 40), at - Vector(0, 0, 40), c.width * 0.5))
            {
                if (h in v.hit)
                    continue
                v.hit[h] <- true
                DungeonCartoon.BossHurt(v.bs, h, c.damage, c.push, at - d * 60.0)
            }
            v.last = dist
            if (dist >= v.L)
            {
                if (v.rider != null && v.rider.IsValid())
                {
                    DungeonCartoon.Fx(at, "gnoll_spell", 0.6)
                    v.rider.Kill()
                }
                return false
            }
            return true
        })
    }
}

function DungeonCartoon::BossWhen_NoOath(s)
{
    return !("oath" in s) || s.oath == null || Time() >= s.oath.until
}

// Oath of Vengeance: one of them is sworn - they must hit him enough times in time, or he punishes them. Done: he reels.
function DungeonCartoon::Boss_bk_oath(s)
{
    local c = s.bt.oath
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1500.0)
    if (pool.len() == 0)
        return
    // the one who's hurt him least lately (no hiding at the back)
    local who = pool[0], low = 1.0e9
    foreach (p in pool)
    {
        local v = (p in s.threat) ? s.threat[p] : 0.0
        if (v < low)
        {
            low = v
            who = p
        }
    }
    s.oath <- { who = who, hits = 0, until = Time() + c.time }
    DungeonCartoon.BossMarkOn(s, who, c.color, c.time, 0.9, 110.0)
    DungeonCartoon.BossSound("dark", s.h)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFC83COATH OF VENGEANCE: \x07FFFFFF" + DungeonCartoon.PlayerName(who) + " must hit him " + c.hits + " times in " + c.time.tointeger() + "s!")
    DungeonCartoon.CenterMsg(who, "YOU ARE SWORN - hit him " + c.hits + " times in " + c.time.tointeger() + "s or be punished!", 3.0)
    DungeonCartoon.BossAct(s, "oath", "melee_block", 1.0, [])
    DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.time + 0.3, { bs = s, oath = s.oath }, function(v) {
        local o = v.oath
        if (v.bs.dead || !("oath" in v.bs) || v.bs.oath != o)
            return false
        if (o.hits >= c.hits)
        {
            o.until = 0.0
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0766FF66The oath is fulfilled - he reels!")
            local cut = v.bs.maxhp * c.reward
            if (v.bs.phase < v.bs.bt.phases.len())
            {
                local room = v.bs.hp - v.bs.maxhp * v.bs.bt.phases[v.bs.phase].at - 1.0
                if (cut > room)
                    cut = (room > 0.0) ? room : 0.0
            }
            v.bs.hp -= cut
            DungeonCartoon.BossStagger(v.bs, 1.2)
            return false
        }
        if (Time() < o.until)
            return true
        if (o.who.IsValid() && o.who.IsAlive() && o.who.GetTeam() == DC_HUMAN_TEAM)
        {
            DungeonCartoon.Fx(o.who.GetCenter(), "gnoll_spell", 0.8)
            DungeonCartoon.BossHurt(v.bs, o.who, c.damage, 300.0, o.who.GetOrigin())
            DungeonCartoon.CenterMsg(o.who, "OATH BROKEN - PUNISHED!", 1.5)
        }
        return false
    })
}

// Crescent Wave: a dark crescent sweeps out in front of him (an arc, not a ring) - get round to his sides.
function DungeonCartoon::Boss_bk_crescent(s)
{
    local c = s.bt.crescent
    local waves = DungeonCartoon.BossByPhase(c.waves, s)
    local T = DungeonCartoon.BossAnimTime(s, "melee_2h_attack", 1.6)
    DungeonCartoon.BossTell(s, T * c.at)
    local events = []
    for (local w = 0; w < waves; w++)
    {
        local off = (w % 2 == 0) ? 0.0 : ((RandomInt(0, 1) == 0) ? c.arc * 0.5 : -c.arc * 0.5)
        events.append([T * c.at + w * c.gap, function(s) {
            if (s.target != null && s.target.IsValid() && off == 0.0)
                DungeonCartoon.BossFaceNow(s, s.target.GetOrigin() - s.h.GetOrigin())
            local center = s.h.GetOrigin()
            local fa = atan2(DungeonCartoon.BossFwd(s).y, DungeonCartoon.BossFwd(s).x) + off * 0.01745329
            DungeonCartoon.BossSound("swing", s.h)
            local dots = []
            for (local i = 0; i < c.points; i++)
            {
                local g = DungeonCartoon.BossDot(s, center, c.color, 0.6, c.reach / c.speed + 0.3)
                if (g != null)
                    dots.append(g)
            }
            DungeonCartoon.RunOverTime(center, c.reach / c.speed + 0.4, { bs = s, dots = dots, hit = {} }, function(v) {
                if (v.bs.dead)
                    return false
                local r = (Time() - v.started) * c.speed
                if (r > c.reach)
                {
                    foreach (g in v.dots)
                        if (g.IsValid())
                            g.Kill()
                    return false
                }
                local half = c.arc * 0.5 * 0.01745329
                foreach (i, g in v.dots)
                {
                    local a = fa - half + (2.0 * half) * i / ((v.dots.len() > 1) ? v.dots.len() - 1 : 1)
                    if (g.IsValid())
                        g.SetAbsOrigin(center + Vector(cos(a) * r, sin(a) * r, 40.0))
                }
                foreach (p in DungeonCartoon.BossHumans(center, r + c.width))
                {
                    if (p in v.hit)
                        continue
                    local o = p.GetOrigin() - center
                    local d = sqrt(o.x * o.x + o.y * o.y)
                    if (fabs(d - r) > c.width || fabs(o.z) > 140.0)
                        continue
                    local da = atan2(o.y, o.x) - fa
                    while (da > 3.1415927) da -= 6.2831853
                    while (da < -3.1415927) da += 6.2831853
                    if (fabs(da) > half)
                        continue
                    v.hit[p] <- true
                    DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, center)
                }
                return true
            })
        }])
    }
    DungeonCartoon.BossAct(s, "crescent", "melee_2h_attack", T + (waves - 1) * c.gap, events,
        function(s, t, dt) { if (t < T * c.at) DungeonCartoon.FaceTarget(s, dt, 260.0) })
}

// =============================================================================
// THE CLANKER
// =============================================================================
// Conductive: shock `p`, then it jumps to everyone near them. (round 44 - 64 players) `vol`: one attack's volley
// (ShockVolley) - shared by its shocks, so in a crowd each human is shocked ONCE an attack (each shock used to chain on
// through the whole crowd again: 10 struck = everyone shocked 10 times, ~500 beams), and at most chain.maxZaps beams drawn.
function DungeonCartoon::ShockVolley()
{
    return { hit = {}, zaps = 0 }
}

function DungeonCartoon::Shock(s, p, damage, push, from, vol = null)
{
    local c = s.bt.chain
    if (vol == null)
        vol = DungeonCartoon.ShockVolley()
    local hit = vol.hit
    if (p in hit)
        return 0   // (already shocked in this volley)
    local n0 = hit.len()
    hit[p] <- true
    DungeonCartoon.BossHurt(s, p, damage, push, from)
    DungeonCartoon.BossSpark(p.GetCenter(), 0.5)
    local wave = [p]
    local dmg = damage
    for (local j = 0; j < c.jumps && wave.len() > 0; j++)
    {
        dmg *= c.falloff
        local next = []
        foreach (w in wave)
        {
            if (!w.IsValid())
                continue
            foreach (q in DungeonCartoon.BossHumans(w.GetOrigin(), c.radius))
            {
                if (q in hit)
                    continue
                hit[q] <- true
                next.append(q)
                if (vol.zaps < c.maxZaps)
                {
                    vol.zaps++
                    DungeonCartoon.BossZap(w.GetCenter(), q.GetCenter(), c.color, 6.0, 0.3)
                }
                DungeonCartoon.BossHurt(s, q, dmg, 0.0, w.GetOrigin())
                DungeonCartoon.CenterMsg(q, "CHAIN LIGHTNING - don't stand so close to others!", 1.2)
            }
        }
        wave = next
    }
    if (hit.len() - n0 > 1)
        DungeonCartoon.BossSound("spark", p)
    return hit.len() - n0
}

// Vents: steam blasts out behind him for a moment (after his big attacks).
function DungeonCartoon::ClankerVent(s)
{
    if (s.kind != "clanker" || s.dead)
        return
    s.ventUntil <- Time() + s.bt.vents.time
    DungeonCartoon.BossSound("steam", s.h)
}

function DungeonCartoon::BossTick_clanker(s, now, dt)
{
    // the vents
    if (("ventUntil" in s) && now < s.ventUntil)
    {
        local c = s.bt.vents
        if (!("ventAt" in s))
            s.ventAt <- 0.0
        if (now >= s.ventAt)
        {
            s.ventAt = now + c.every
            local back = DungeonCartoon.BossFwd(s) * -1.0
            local pos = s.h.GetOrigin()
            DungeonCartoon.ClankerSteam(pos + Vector(0, 0, 110.0 * s.curScale), back, c.range)
            foreach (p in DungeonCartoon.BossInCone(pos, back, c.range, c.angle))
            {
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
                DungeonCartoon.CenterMsg(p, "STEAM VENTS - don't stand behind him after big attacks!", 1.0)
            }
        }
    }
    // overclocked: back to normal, then overheat (not in the middle of a phase change / ultimate)
    if (("overclockUntil" in s) && s.overclockUntil > 0.0 && now >= s.overclockUntil && s.state == "fight")
    {
        s.overclockUntil = 0.0
        DungeonCartoon.ClankerOverheat(s)
    }
}

// His long reach: lightning - it chains.
function DungeonCartoon::BossFarHit_clanker(s, spot, r)
{
    local vol = DungeonCartoon.ShockVolley()
    foreach (p in DungeonCartoon.BossHumans(spot, r.radius))
        if (fabs(p.GetOrigin().z - spot.z) < 160.0)
            DungeonCartoon.Shock(s, p, r.damage, r.push, spot, vol)
    DungeonCartoon.BossZap(spot + Vector(0, 0, 700), spot + Vector(0, 0, 10), s.bt.chain.color, 12.0, 0.3, 14.0)
}
DungeonCartoon.BossTypes.clanker.farHit <- true

// A jet of steam: a few pale puffs along `dir` (small and short-lived - seen, not a fog).
function DungeonCartoon::ClankerSteam(from, dir, length)
{
    local d = Vector(dir.x, dir.y, dir.z)
    d.Norm()
    for (local i = 1; i <= 4; i++)
    {
        local k = i / 4.0
        local p = from + d * (length * k) + Vector(RandomFloat(-10.0, 10.0), RandomFloat(-10.0, 10.0), RandomFloat(-10.0, 10.0))
        DungeonCartoon.BossGlow(p, "215 215 225", 0.35 + 0.5 * k, 0.35, (150 - 25 * i).tointeger())
    }
}

function DungeonCartoon::BossTag_clanker(s, now)
{
    local tag = ""
    if (("overclockUntil" in s) && now < s.overclockUntil)
        tag += "   OVERCLOCKED"
    if (("ventUntil" in s) && now < s.ventUntil)
        tag += "   VENTING"
    local n = DungeonCartoon.BossMinionsAlive(s, "Scrap Drone")
    if (n > 0)
        tag += "   " + n + " DRONE" + ((n > 1) ? "S" : "")
    return tag
}

function DungeonCartoon::BossWhen_NoDrones(s)
{
    if (("dronesBackAt" in s) && Time() < s.dronesBackAt)
        return false
    return DungeonCartoon.BossMinionsAlive(s, "Scrap Drone") == 0
}

function DungeonCartoon::BossWhen_NotOverclocked(s)
{
    return !("overclockUntil" in s) || s.overclockUntil <= 0.0
}

function DungeonCartoon::Boss_ck_punch(s)
{
    local c = s.bt.punch
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_punch", 1.6)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "punch", "melee_unarmed_punch", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local pos = s.h.GetOrigin()
            local vol = DungeonCartoon.ShockVolley()
            foreach (p in DungeonCartoon.BossInCone(pos, DungeonCartoon.BossFwd(s), c.range * s.curScale / s.bt.scale, c.angle))
                DungeonCartoon.Shock(s, p, c.damage, c.push, pos, vol)
        }],
    ], function(s, t, dt) { if (t < T * c.at) DungeonCartoon.FaceTarget(s, dt, 250.0) })
}

function DungeonCartoon::Boss_ck_kick(s)
{
    local c = s.bt.kick
    DungeonCartoon.BossSwing(s, "melee_unarmed_kick", 2.2, c, 220.0)
}

// Rocket Fist: flies at someone, leaves a live wire where it lands.
function DungeonCartoon::Boss_ck_rocket(s)
{
    local c = s.bt.rocket
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_punch", 1.6)
    DungeonCartoon.BossFaceNow(s, tg.GetOrigin() - s.h.GetOrigin())
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossSound("servo", s.h)
    DungeonCartoon.BossAct(s, "rocket", "melee_unarmed_punch", T, [
        [T * c.at, function(s) {
            if (!tg.IsValid())
                return
            local from = s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 60.0 + Vector(0, 0, 90.0 * s.curScale)
            local to = DungeonCartoon.BossLandSpot(s, s.h.GetOrigin(), tg.GetOrigin())
            DungeonCartoon.BossRing(to, c.field, (to - from).Length() / c.speed + 0.1, c.color, 10)
            DungeonCartoon.BossSound("blast", s.h)
            DungeonCartoon.BossMissile(s, { from = from, to = to + Vector(0, 0, 30), speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage,
                push = c.push, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.9 })
            local land = to
            DungeonCartoon.RunOverTime(land, (to - from).Length() / c.speed + 0.2, { bs = s }, function(v) {
                if (Time() - v.started < (to - from).Length() / c.speed)
                    return true
                if (!v.bs.dead)
                {
                    DungeonCartoon.BossSpark(land + Vector(0, 0, 10), 1.0)
                    DungeonCartoon.Fx(land + Vector(0, 0, 10), "fireball_impact", 0.8)
                    DungeonCartoon.BossPatch(v.bs, land, c.field, c.fieldLife, c.fieldEvery, "255 230 80", null, function(bs, p) {
                        DungeonCartoon.BossHurt(bs, p, c.fieldDamage, 0.0, land)
                        DungeonCartoon.CenterMsg(p, "LIVE WIRE - get off it!", 0.6)
                    })
                }
                return false
            })
        }],
    ], function(s, t, dt) { if (t < T * c.at && tg.IsValid()) DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, 300.0) })
}

// Targeting Laser: a red dot chases someone and burns.
function DungeonCartoon::Boss_ck_laser(s)
{
    local c = s.bt.laser
    local n = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.count, s), c.perHumans)
    local picks = DungeonCartoon.BossPickSome(s, n, 1500.0)
    if (picks.len() == 0)
        return
    DungeonCartoon.BossSound("laser", s.h) // (the beam powering up)
    foreach (tg in picks)
        DungeonCartoon.ClankerLaser(s, tg, c.charge, c.time)
    DungeonCartoon.BossAct(s, "laser", "melee_unarmed_idle", c.charge + c.time, [], function(s, t, dt) {
        DungeonCartoon.FaceTarget(s, dt, 120.0)
    }, function(s) { DungeonCartoon.ClankerVent(s) })
}

// One laser on `tg`: `charge` s locking on (thin), then `time` s burning.
function DungeonCartoon::ClankerLaser(s, tg, charge, time)
{
    local c = s.bt.laser
    DungeonCartoon.Boss2Count++
    local nm = "dc_laser_" + (DungeonCartoon.Boss2Count % 256)
    // the dot starts a few steps away from them, on his side - they see it coming
    local away = s.h.GetOrigin() - tg.GetOrigin()
    away.z = 0
    if (away.LengthSqr() < 1.0) away = Vector(1, 0, 0)
    away.Norm()
    away = DungeonCartoon.SummonRotate(away, RandomFloat(-40.0, 40.0))
    local start = tg.GetOrigin() + away * RandomFloat(c.start[0], c.start[1])
    start = DungeonCartoon.BossGround(start.x, start.y, tg.GetOrigin().z)
    local eye = SpawnEntityFromTable("env_sprite", { origin = s.h.GetOrigin() + Vector(0, 0, 120.0 * s.curScale), model = DungeonCartoon.BossCfg.sprite, rendermode = 5,
        rendercolor = c.color, renderamt = 255, scale = 0.6, spawnflags = 1, targetname = nm + "_a" })
    if (eye != null)
        eye.AcceptInput("SetParent", "!activator", s.h, null)
    local dot = SpawnEntityFromTable("env_sprite", { origin = start + Vector(0, 0, 8), model = DungeonCartoon.BossCfg.sprite, rendermode = 5,
        rendercolor = c.color, renderamt = 255, scale = 0.9, spawnflags = 1, targetname = nm + "_b" })
    local bm = SpawnEntityFromTable("env_beam", { origin = start, LightningStart = nm + "_a", LightningEnd = nm + "_b", texture = "sprites/laserbeam.vmt",
        rendercolor = c.color, renderamt = 150, BoltWidth = 2.0, NoiseAmplitude = 0.0, life = 0.0, spawnflags = 1 })
    if (bm != null)
        bm.AcceptInput("TurnOn", "", null, null)
    foreach (e in [eye, dot, bm])
        if (e != null)
        {
            s.ultEnts.append(e)
            EntFireByHandle(e, "Kill", "", charge + time + 0.2, null, null)
        }
    DungeonCartoon.CenterMsg(tg, "TARGETING LASER on you - keep moving!", charge + 1.0)
    DungeonCartoon.RunOverTime(start, charge + time + 0.1, { bs = s, tg = tg, pos = start, dot = dot, beam = bm, last = Time(), next = 0.0, hot = false }, function(v) {
        local now = Time()
        local t = now - v.started
        local dt = now - v.last
        v.last = now
        if (v.bs.dead || t > charge + time)
            return false
        if (!v.hot && t >= charge)
        {
            v.hot = true
            if (v.beam != null && v.beam.IsValid())
            {
                v.beam.AcceptInput("Width", "10", null, null)
                v.beam.AcceptInput("Alpha", "255", null, null)
            }
            DungeonCartoon.BossSound("zap", v.bs.h)
        }
        // the dot chases them
        if (v.tg.IsValid() && v.tg.IsAlive())
        {
            local d = v.tg.GetOrigin() - v.pos
            d.z = 0
            local l = d.Length()
            if (l > 1.0)
            {
                local step = c.speed * dt
                v.pos = v.pos + d * (((step < l) ? step : l) / l)
                // (round 42 - "EffectThink ran long": the floor under the dot found again only every 0.15s - a trace each)
                if (!("gzAt" in v) || now >= v.gzAt)
                {
                    v.gzAt <- now + 0.15
                    v.pos = DungeonCartoon.BossGround(v.pos.x, v.pos.y, v.tg.GetOrigin().z)
                    v.gz <- v.pos.z
                }
                else
                    v.pos = Vector(v.pos.x, v.pos.y, v.gz)
            }
        }
        if (v.dot != null && v.dot.IsValid())
            v.dot.SetAbsOrigin(v.pos + Vector(0, 0, 8))
        if (v.hot && now >= v.next)
        {
            v.next = now + c.every
            foreach (p in DungeonCartoon.BossHumans(v.pos, c.radius))
                if (fabs(p.GetOrigin().z - v.pos.z) < 90.0)
                    DungeonCartoon.BossHurt(v.bs, p, c.damage, 0.0, v.pos)
        }
        return true
    })
}

// A floor grid of n x n big squares of `size` around `center`, its lines drawn
// (beams across the floor) for `life` s.
function DungeonCartoon::GridMake(s, center, n, size, color, life)
{
    local half = n * size * 0.5
    return DungeonCartoon.GridMakeRect(s, center, center.x - half, center.x + half, center.y - half, center.y + half, n, n, color, life)
}

// A grid over the rectangle x0..x1, y0..y1: nx x ny squares, lines drawn for `life` s.
// Returns { tiles (i, j, pos), nx, ny, sx, sy (a square's size), x0, y0, center }.
function DungeonCartoon::GridMakeRect(s, center, x0, x1, y0, y1, nx, ny, color, life)
{
    local sx = (x1 - x0) / nx, sy = (y1 - y0) / ny
    local g = { tiles = [], nx = nx, ny = ny, sx = sx, sy = sy, x0 = x0, y0 = y0, center = Vector((x0 + x1) * 0.5, (y0 + y1) * 0.5, center.z) }
    for (local i = 0; i < nx; i++)
        for (local j = 0; j < ny; j++)
            g.tiles.append({ i = i, j = j, pos = DungeonCartoon.BossGround(x0 + (i + 0.5) * sx, y0 + (j + 0.5) * sy, center.z) })
    // the lines: from one edge to the other
    local z = center.z + 6.0
    for (local k = 0; k <= nx; k++)
        DungeonCartoon.GridLine(s, Vector(x0 + k * sx, y0, z), Vector(x0 + k * sx, y1, z), color, life)
    for (local k = 0; k <= ny; k++)
        DungeonCartoon.GridLine(s, Vector(x0, y0 + k * sy, z), Vector(x1, y0 + k * sy, z), color, life)
    return g
}

// The grid for the whole room around `center`: out to the walls each way (not past
// `maxHalf`, `margin` in from them), in squares of about `cell`.
function DungeonCartoon::GridFitRoom(s, center, cell, maxHalf, margin, minN, maxN, color, life)
{
    local c = center + Vector(0, 0, 40)
    local reach = function(dir) {
        local f = DC_TraceLine(c, c + dir * maxHalf, s.h)
        local d = f * maxHalf - margin
        return (d < cell) ? cell : d
    }
    local x0 = center.x - reach(Vector(-1, 0, 0)), x1 = center.x + reach(Vector(1, 0, 0))
    local y0 = center.y - reach(Vector(0, -1, 0)), y1 = center.y + reach(Vector(0, 1, 0))
    local cnt = function(len) {
        local n = (len / cell + 0.5).tointeger()
        return (n < minN) ? minN : ((n > maxN) ? maxN : n)
    }
    return DungeonCartoon.GridMakeRect(s, center, x0, x1, y0, y1, cnt(x1 - x0), cnt(y1 - y0), color, life)
}

function DungeonCartoon::GridLine(s, a, b, color, life)
{
    DungeonCartoon.Boss2Count++
    local nm = "dc_grid_" + (DungeonCartoon.Boss2Count % 256)
    local e1 = SpawnEntityFromTable("env_sprite", { origin = a, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = color, renderamt = 200, scale = 0.25, spawnflags = 1, targetname = nm + "_a" })
    local e2 = SpawnEntityFromTable("env_sprite", { origin = b, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = color, renderamt = 200, scale = 0.25, spawnflags = 1, targetname = nm + "_b" })
    local bm = SpawnEntityFromTable("env_beam", { origin = a, LightningStart = nm + "_a", LightningEnd = nm + "_b", texture = "sprites/laserbeam.vmt",
        rendercolor = color, renderamt = 200, BoltWidth = 5.0, NoiseAmplitude = 0.0, life = 0.0, spawnflags = 1 })
    if (bm != null)
        bm.AcceptInput("TurnOn", "", null, null)
    foreach (e in [e1, e2, bm])
        if (e != null)
        {
            s.ultEnts.append(e)
            EntFireByHandle(e, "Kill", "", life, null, null)
        }
}

// Which squares a pattern ZAPS (the rest are safe): check_a / check_b (checkerboard),
// left / right / top / bottom (half), ring (the edge), middle (all but the edge),
// quarter (all but one corner block), diagonal (all but a diagonal line). Always
// leaves at least one safe square.
function DungeonCartoon::GridPattern(g, pattern)
{
    local nx = g.nx, ny = g.ny
    local hx = nx / 2, hy = ny / 2
    local qi = RandomInt(0, 1), qj = RandomInt(0, 1) // (quarter: which corner block is safe)
    local flip = RandomInt(0, 1) == 1               // (diagonal: which one)
    local out = []
    foreach (t in g.tiles)
    {
        local edge = t.i == 0 || t.j == 0 || t.i == nx - 1 || t.j == ny - 1
        local on = false
        if (pattern == "check_a") on = ((t.i + t.j) % 2) == 0
        else if (pattern == "check_b") on = ((t.i + t.j) % 2) == 1
        else if (pattern == "left") on = t.i < hx
        else if (pattern == "right") on = t.i >= nx - hx
        else if (pattern == "top") on = t.j >= ny - hy
        else if (pattern == "bottom") on = t.j < hy
        else if (pattern == "ring") on = edge
        else if (pattern == "middle") on = !edge
        else if (pattern == "quarter") on = !((t.i < hx) == (qi == 0) && (t.j < hy) == (qj == 0))
        else if (pattern == "diagonal")
        {
            local di = t.i * (ny - 1), dj = t.j * (nx - 1) // (the line corner to corner, on any shape)
            on = flip ? (abs(di - dj) >= nx) : (abs(di - (ny - 1) * (nx - 1) + dj) >= nx)
        }
        if (on)
            out.append(t)
    }
    if (out.len() == g.tiles.len())
        out.remove(RandomInt(0, out.len() - 1))
    return out
}

// How far (units) from p to the square t (0 = standing on it).
function DungeonCartoon::GridTileDist(g, t, p)
{
    local dx = fabs(p.x - t.pos.x) - g.sx * 0.5, dy = fabs(p.y - t.pos.y) - g.sy * 0.5
    dx = (dx > 0.0) ? dx : 0.0
    dy = (dy > 0.0) ? dy : 0.0
    return sqrt(dx * dx + dy * dy)
}

// Shows the danger squares YELLOW and the safe ones GREEN for `warn` s (a countdown
// for everyone on the grid), then lightning strikes the yellow ones. Nobody is left
// without a green square they can reach in time (`runSpeed` x `warn`): if they are,
// the nearest one next to them goes green.
function DungeonCartoon::GridFlash(s, g, danger, warn, damage, push, color, safeColor, runSpeed = 230.0)
{
    local x1 = g.x0 + g.nx * g.sx, y1 = g.y0 + g.ny * g.sy
    local onGrid = function(p) { local o = p.GetOrigin(); return o.x >= g.x0 && o.x <= x1 && o.y >= g.y0 && o.y <= y1 }
    local span = (g.sx > g.sy) ? g.sx : g.sy
    local near = DungeonCartoon.BossHumans(g.center, (x1 - g.x0 + y1 - g.y0) * 0.75)
    // everyone gets a green square they can make in time
    danger = clone danger
    local reach = runSpeed * warn
    foreach (p in near)
    {
        if (!onGrid(p))
            continue
        local o = p.GetOrigin(), ok = false
        foreach (t in g.tiles)
            if (danger.find(t) == null && DungeonCartoon.GridTileDist(g, t, o) <= reach)
            {
                ok = true
                break
            }
        if (ok)
            continue
        local best = null, bd = 1e9
        foreach (t in danger)
        {
            local d = DungeonCartoon.GridTileDist(g, t, o)
            local score = (d > 0.0) ? d : span // (a square next to them rather than the one under their feet)
            if (d <= reach && score < bd)
            {
                bd = score
                best = t
            }
        }
        if (best != null)
            danger.remove(danger.find(best))
    }
    local size = (g.sx < g.sy) ? g.sx : g.sy
    local isDanger = {}
    foreach (t in danger)
        isDanger[t.i * 100 + t.j] <- true
    foreach (t in g.tiles)
    {
        if ((t.i * 100 + t.j) in isDanger)
        {
            // a yellow square: its middle and four around it
            DungeonCartoon.BossGlow(t.pos + Vector(0, 0, 10), color, size / 210.0, warn, 190)
            foreach (o in [Vector(-1, -1, 0), Vector(1, -1, 0), Vector(-1, 1, 0), Vector(1, 1, 0)])
                DungeonCartoon.BossGlow(t.pos + Vector(o.x * g.sx * 0.27, o.y * g.sy * 0.27, 10), color, size / 420.0, warn, 170)
        }
        else
            DungeonCartoon.BossGlow(t.pos + Vector(0, 0, 10), safeColor, size / 320.0, warn, 150)
    }
    foreach (p in near)
        if (onGrid(p))
            DungeonCartoon.CenterMsg(p, "GET ON A GREEN SQUARE! (" + format("%.1f", warn) + "s)", warn)
    DungeonCartoon.BossSound("charge", null, g.center)
    DungeonCartoon.RunOverTime(g.center, warn + 0.2, { bs = s }, function(v) {
        if (Time() - v.started < warn)
            return true
        if (v.bs.dead)
            return false
        local hit = {}
        foreach (t in danger)
        {
            DungeonCartoon.BossZap(t.pos + Vector(0, 0, 450), t.pos + Vector(0, 0, 10), color, 10.0, 0.3, 12.0) // lightning onto it
            DungeonCartoon.BossSpark(t.pos + Vector(0, 0, 12), 0.5)
            foreach (p in DungeonCartoon.BossHumans(t.pos, span * 0.75))
            {
                if (p in hit)
                    continue
                local o = p.GetOrigin() - t.pos
                if (fabs(o.x) > g.sx * 0.5 || fabs(o.y) > g.sy * 0.5 || fabs(o.z) > 110.0)
                    continue
                hit[p] <- true
                DungeonCartoon.BossHurt(v.bs, p, damage, push, t.pos)
            }
        }
        DungeonCartoon.BossSound("blast", null, v.bs.h.GetOrigin())
        return false
    })
}

// Static Floor.
function DungeonCartoon::Boss_ck_grid(s)
{
    local c = s.bt.grid
    local flips = DungeonCartoon.BossByPhase(c.flips, s)
    local every = c.warn + c.rest
    local total = 0.5 + flips * every + 0.3
    local g = DungeonCartoon.GridMake(s, s.h.GetOrigin(), c.n, c.size, c.lines, total)
    local events = []
    for (local f = 0; f < flips; f++)
    {
        local pat = ((f % 2) == 0) ? "check_a" : "check_b"
        events.append([0.5 + f * every, function(s) {
            DungeonCartoon.GridFlash(s, g, DungeonCartoon.GridPattern(g, pat), c.warn, c.damage, c.push, c.color, c.safe)
        }])
    }
    DungeonCartoon.BossAct(s, "grid", "melee_unarmed_smash", total, events, null,
        function(s) { DungeonCartoon.ClankerVent(s) })
}

// Arc Discharge: marked players - lightning, and it chains.
function DungeonCartoon::Boss_ck_arc(s)
{
    local c = s.bt.arc
    local n = DungeonCartoon.BossForCrowd(s, c.perHumans, c.min, c.max)
    local marked = DungeonCartoon.BossPickSome(s, n, 1600.0)
    if (marked.len() == 0)
        return
    foreach (p in marked)
    {
        DungeonCartoon.GlowOn(p, DungeonCartoon.BossCfg.sprite, c.color, 0.8, c.mark)
        DungeonCartoon.CenterMsg(p, "ARC MARK - get AWAY from your team!", c.mark)
    }
    DungeonCartoon.BossTell(s, c.mark)
    DungeonCartoon.BossSound("charge", s.h)
    DungeonCartoon.BossAct(s, "arc", "melee_unarmed_smash", c.mark + 0.4, [
        [c.mark, function(s) {
            local vol = DungeonCartoon.ShockVolley()
            foreach (p in marked)
            {
                if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
                    continue
                DungeonCartoon.BossZap(p.GetOrigin() + Vector(0, 0, 600), p.GetCenter(), c.color, 14.0, 0.4, 12.0)
                DungeonCartoon.Shock(s, p, c.damage, c.push, p.GetOrigin(), vol)
            }
            DungeonCartoon.BossSound("blast", s.h)
        }],
    ], null, function(s) { DungeonCartoon.ClankerVent(s) })
}

// Scrap Drones.
function DungeonCartoon::Boss_ck_drones(s)
{
    local c = s.bt.drones
    local n = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.count, s), c.perHumans)
    if (n < 1)
        return
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_smash", 4.4)
    local at = T * 0.5
    local pos = s.h.GetOrigin()
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFCC66" + s.bt.name + ": \x07FFFFFF\"DEPLOYING UNITS.\"")
    DungeonCartoon.BossTell(s, at)
    DungeonCartoon.BossSound("servo", s.h)
    DungeonCartoon.BossAct(s, "drones", "melee_unarmed_smash", T, [
        [at, function(s) {
            local humans = DungeonCartoon.CountHumansAlive()
            local hp = c.hpBase + c.hpPerHuman * ((humans > 1) ? humans : 1)
            for (local i = 0; i < n; i++)
            {
                local a = i * 6.2831853 / n + RandomFloat(-0.3, 0.3)
                local spot = DungeonCartoon.BossLandSpot(s, pos, pos + Vector(cos(a) * c.ring, sin(a) * c.ring, 0))
                local m = DungeonCartoon.SpawnBossMinion(s, spot, "Scrap Drone", hp, c.speed, c.scale, c.color, DungeonCartoon.DroneUpdate)
                if (m == null)
                    continue
                m.bornAt <- Time()
                m.fuseAt <- 0.0
                m.onDie <- function(m, killed) {
                    DungeonCartoon.BossSpark(m.h.GetOrigin() + Vector(0, 0, 20), 0.6)
                    local b = m.boss
                    if (DungeonCartoon.BossMinionsAlive(b, "Scrap Drone") == 0)
                        b.dronesBackAt <- Time() + c.recall
                }
            }
        }],
    ], null, function(s) { DungeonCartoon.ClankerVent(s) })
}

// A drone's mind: roll at the nearest human; close enough: beep... BOOM.
function DungeonCartoon::DroneUpdate(s, now, dt)
{
    local c = s.boss.bt.drones
    local pos = s.h.GetOrigin()
    if (s.fuseAt > 0.0)
    {
        if (now >= s.fuseAt)
        {
            DungeonCartoon.Fx(pos + Vector(0, 0, 20), "fireball_impact", 1.0)
            DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave_b", 1.0)
            DungeonCartoon.BossSpark(pos + Vector(0, 0, 20), 0.6)
            DungeonCartoon.BossSound("blast", null, pos)
            local first = null
            foreach (p in DungeonCartoon.BossHumans(pos, c.radius))
                if (fabs(p.GetOrigin().z - pos.z) < 110.0 && first == null)
                    first = p
            if (first != null)
                DungeonCartoon.Shock(s.boss, first, c.damage, c.push, pos)
            s.hp = 0.0
            DungeonCartoon.BossMinionDie(s, false)
        }
        return
    }
    if (now - s.bornAt > c.life)
    {
        s.fuseAt = now + c.fuse
        return
    }
    local tg = DungeonCartoon.BossNearestHuman(pos, 2500.0)
    if (tg == null)
        return
    if ((tg.GetOrigin() - pos).Length() <= c.trigger)
    {
        s.fuseAt = now + c.fuse
        DungeonCartoon.BossSound("beep", s.h)
        s.h.AcceptInput("Color", "255 60 60", null, null)
        DungeonCartoon.BossRing(pos, c.radius, c.fuse, null, 10)
        return
    }
    s.cfg.speed = c.speed
    DungeonCartoon.BossMinionChase(s, tg, dt)
}

// EMP Burst: a ring rolls out - jump it, or your abilities shut off.
function DungeonCartoon::Boss_ck_emp(s)
{
    local c = s.bt.emp
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_smash", 4.4)
    local hit = T * c.at
    DungeonCartoon.BossRing(s.h.GetOrigin(), 250.0, hit, c.color, 14)
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossSound("charge", s.h)
    DungeonCartoon.BossAct(s, "emp", "melee_unarmed_smash", T, [
        [hit, function(s) {
            local center = s.h.GetOrigin()
            local life = c.reach / c.speed + 0.5
            DungeonCartoon.BossSound("blast", null, center)
            DungeonCartoon.BossShake(center, 10.0, 1500.0, 0.8)
            local ring = DungeonCartoon.BossWaveRing(center, c.points, c.color, c.beamWidth, life)
            DungeonCartoon.RunOverTime(center, life, { bs = s, center = center, hit = {}, lastR = 0.0, ring = ring }, function(v) {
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
                        continue
                    v.hit[p] <- true
                    DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, v.center)
                    DungeonCartoon.Emp(p, c.off)
                }
                v.lastR = rad
                return true
            })
        }],
    ], null, function(s) { DungeonCartoon.ClankerVent(s) })
}

// Abilities offline for `time` s (left and right click).
function DungeonCartoon::Emp(p, time)
{
    local d = DungeonCartoon.RecordOf(p)
    if (d == null)
        return
    local until = Time() + time
    if (d.nextAttackTime < until) d.nextAttackTime = until
    if (d.nextSecondaryTime < until) d.nextSecondaryTime = until
    DungeonCartoon.BossSpark(p.GetCenter(), 0.6)
    DungeonCartoon.CenterMsg(p, "EMP! Your abilities are offline for " + time.tointeger() + "s", time)
}

// Overclock - then overheat.
function DungeonCartoon::Boss_ck_overclock(s)
{
    local c = s.bt.overclock
    DungeonCartoon.BossSound("charge", s.h)
    DungeonCartoon.BossAct(s, "overclock", "melee_unarmed_smash", 1.0, [
        [0.6, function(s) {
            s.overclockUntil <- Time() + c.time
            s.speed  *= c.speed
            s.gapMul *= c.gap
            s.rate   *= c.rate
            s.h.AcceptInput("SetPlaybackRate", s.rate.tostring(), null, null)
            DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, c.color, 1.8 * s.curScale, c.time)
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFCC66" + s.bt.name + ": \x07FFFFFF\"OVERCLOCK ENGAGED.\" \x07AAAAAA(survive it - he overheats after)")
        }],
    ])
}

function DungeonCartoon::ClankerOverheat(s)
{
    if (s.dead)
        return
    local c = s.bt.overclock
    local p = (s.phase > 0) ? s.bt.phases[s.phase - 1] : { speed = 1.0, gap = 1.0, rate = 1.0 }
    s.speed  = s.bt.speed * p.speed
    s.gapMul = p.gap
    s.rate   = p.rate
    s.h.AcceptInput("SetPlaybackRate", s.rate.tostring(), null, null)
    DungeonCartoon.BossCancelAct(s)
    DungeonCartoon.BossSound("steam", s.h)
    for (local i = 0; i < 4; i++)
        DungeonCartoon.ClankerSteam(s.h.GetOrigin() + Vector(0, 0, 130.0 * s.curScale), Vector(0, 0, 1), 160.0) // steam pouring out of him
    DungeonCartoon.BossExhaust(s, c.overheat)
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
        DungeonCartoon.CenterMsg(p, "CLANKER OVERHEATED - HIT IT!", c.overheat)
}

// The Clanker's other ultimate (2026-12-21: back - he takes the two in turn): SYSTEM OVERLOAD.
function DungeonCartoon::BossUlt_clanker_overload(s)
{
    local u  = s.ultNow
    local ph = u.phases[(s.phase < u.phases.len()) ? s.phase : u.phases.len() - 1]
    local every = ph.warn + u.rest
    local total = 1.2 + ph.flips * every + 0.4
    local g = DungeonCartoon.GridFitRoom(s, s.h.GetOrigin(), u.cell, u.maxHalf, u.margin, u.minN, u.maxN, u.lines, total)
    local events = []
    local last = ""
    for (local f = 0; f < ph.flips; f++)
    {
        local pat = ph.patterns[RandomInt(0, ph.patterns.len() - 1)]
        if (pat == last)
            pat = ph.patterns[(ph.patterns.find(pat) + 1) % ph.patterns.len()]
        last = pat
        local p2 = pat
        events.append([1.2 + f * every, function(s) {
            DungeonCartoon.GridFlash(s, g, DungeonCartoon.GridPattern(g, p2), ph.warn, u.damage, u.push, u.color, u.safe)
        }])
    }
    // lasers on top (later phases) - one more for every 10 humans
    local lasers = (ph.lasers > 0) ? ph.lasers + DungeonCartoon.CountHumansAlive() / 10 : 0
    if (lasers > 0)
        events.insert(0, [0.8, function(s) {
            foreach (tg in DungeonCartoon.BossPickSome(s, lasers, 2000.0))
                DungeonCartoon.ClankerLaser(s, tg, 1.2, total - 2.2)
        }])
    DungeonCartoon.BossSetScale(s, s.baseScale * u.scale, 1.0)
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, u.color, 2.0 * s.curScale, total)
    DungeonCartoon.BossSound("charge", s.h)
    DungeonCartoon.BossAct(s, "ult", "melee_unarmed_idle", total, events, function(s, t, dt) {
        local tl = total - t
        s.ultTag = "INVULNERABLE - STAND ON GREEN SQUARES (" + ((tl > 0.0) ? (tl + 0.99).tointeger() : 0) + "s)"
    }, function(s) {
        if (s.dead)
            return
        DungeonCartoon.BossSetScale(s, s.baseScale, 0.6)
        DungeonCartoon.ClankerVent(s)
        DungeonCartoon.BossExhaust(s, u.tired)
    })
}
DungeonCartoon.BossTypes.clanker.ults <- [DungeonCartoon.BossTypes.clanker.overload, DungeonCartoon.BossTypes.clanker.ult]   // (in turn)

// The Clanker's ultimate: ASSEMBLY LINE (2026-12-21; System Overload is his other one).
function DungeonCartoon::BossUlt_clanker(s)
{
    // (2026-12-21) ASSEMBLY LINE - see BossTypes.clanker.ult. Was System Overload (get onto a green square).
    local u  = s.bt.ult
    local ph0 = DungeonCartoon.UltPhase(s)
    local c  = s.h.GetOrigin()
    local total = u.warn0 + ph0.time
    // (2026-12-21) scaled to the crowd
    local hn = DungeonCartoon.CountHumansAlive()
    local ph = clone ph0
    ph.speed = ph0.speed + ((hn * u.speedPer > u.speedMax) ? u.speedMax : hn * u.speedPer)
    local em = 1.0 - hn * u.everyPer
    ph.every = ph0.every * ((em < u.everyMin) ? u.everyMin : em)
    ph.presses = ph0.presses + hn / u.pressPer
    if (ph.presses > u.pressMax) ph.presses = u.pressMax
    // the room, wall to wall
    local c40 = c + Vector(0, 0, 40)
    local reach = function(dir) {
        local f = DC_TraceLine(c40, c40 + dir * u.maxHalf, s.h)
        local d = f * u.maxHalf - u.margin
        return (d < 300.0) ? 300.0 : d
    }
    local x0 = c.x - reach(Vector(-1, 0, 0)), x1 = c.x + reach(Vector(1, 0, 0))
    local y0 = c.y - reach(Vector(0, -1, 0)), y1 = c.y + reach(Vector(0, 1, 0))
    // belts run along the room's long side; strips side by side across the short one
    local alongX = (x1 - x0) >= (y1 - y0)
    local L0 = alongX ? x0 : y0, L1 = alongX ? x1 : y1      // (along the belts)
    local W0 = alongX ? y0 : x0, W1 = alongX ? y1 : x1      // (across them)
    local n = ((W1 - W0) / u.belt + 0.5).tointeger()
    if (n < u.minN) n = u.minN
    if (n > u.maxN) n = u.maxN
    local bw = (W1 - W0) / n
    local P = function(l, w, z) { return alongX ? Vector(l, w, z) : Vector(w, l, z) }
    local st = { dir = [], streaks = [], next = u.warn0, rev = (ph.reverse > 0.0) ? u.warn0 + ph.reverse : 999.0, revWarned = false,
                 tick = 0.0, presses = [] }
    for (local i = 0; i < n; i++)
        st.dir.append((i % 2 == 0) ? 1.0 : -1.0)
    // the belts' edges drawn, and on each a streak running its way
    for (local i = 0; i <= n; i++)
        DungeonCartoon.GridLine(s, P(L0, W0 + i * bw, c.z + 6.0), P(L1, W0 + i * bw, c.z + 6.0), u.lines, total + 0.3)
    for (local i = 0; i < n; i++)
    {
        local l = RandomFloat(L0, L1), wmid = W0 + (i + 0.5) * bw
        st.streaks.append({ i = i, l = l, w = wmid, es = DungeonCartoon.UltBeam(s, P(l, wmid, c.z + 10.0), P(l + u.streakLen, wmid, c.z + 10.0), total + 0.5, u.color, 10.0) })
    }
    local beltOf = function(o) {
        local w = alongX ? o.y : o.x
        local i = ((w - W0) / bw).tointeger()
        return (i < 0) ? 0 : ((i >= n) ? n - 1 : i)
    }
    // a press: a line across every belt at `l` - shown, then it slams
    local press = function(s, l) {
        local a = P(l, W0, c.z), b = P(l, W1, c.z)
        local dirAcross = alongX ? Vector(0, 1, 0) : Vector(1, 0, 0)
        local len = W1 - W0
        local half = (len > 1400.0) ? len * 0.5 : len
        DungeonCartoon.AoeBar(a, dirAcross, half, u.pressColor, ph.warn)
        if (half < len)
            DungeonCartoon.AoeBar(a + dirAcross * half, dirAcross, half, u.pressColor, ph.warn)
        st.presses.append({ at = Time() + ph.warn, a = a, b = b })
    }
    DungeonCartoon.BossSetScale(s, s.baseScale * u.scale, 1.0)
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, u.color, 2.0 * s.curScale, total)
    DungeonCartoon.BossSound("charge", s.h)
    DungeonCartoon.BossAct(s, "ult", "melee_unarmed_idle", total, [], function(s, t, dt) {
        local now = Time()
        s.ultTag <- "INVULNERABLE - HOP BELTS, DODGE THE PRESSES (" + DungeonCartoon.UltSecs(total - t) + ")"
        // the streaks run with their belts
        foreach (k in st.streaks)
        {
            local d = st.dir[k.i]
            k.l += d * ph.speed * 2.5 * dt
            if (k.l > L1) k.l = L0
            if (k.l < L0) k.l = L1
            DungeonCartoon.UltBeamMove(k.es, P(k.l, k.w, c.z + 10.0), P(k.l + d * u.streakLen, k.w, c.z + 10.0))
        }
        // presses due: slam
        local keep = []
        foreach (pr in st.presses)
        {
            if (now < pr.at)
            {
                keep.append(pr)
                continue
            }
            local mid = (pr.a + pr.b) * 0.5
            DungeonCartoon.BossSound("impact", null, mid)
            DungeonCartoon.BossShake(mid, 6.0, 1200.0, 0.4)
            for (local f = 0; f < 4; f++)
                DungeonCartoon.Fx(pr.a + (pr.b - pr.a) * ((f + 0.5) / 4.0) + Vector(0, 0, 10), "shockwave", 0.5)
            foreach (p in DungeonCartoon.BossNearSegment(pr.a, pr.b, u.pressW))
            {
                DungeonCartoon.BossHurt(s, p, u.damage, u.push, p.GetOrigin() - Vector(0, 0, 40))
                DungeonCartoon.CenterMsg(p, "STAMPED BY THE PRESS! Hop to a belt running the other way", 1.5)
            }
        }
        st.presses = keep
        if (t < u.warn0)
            return
        // new presses - near where people are, never right at a belt's end (the shredders are there)
        if (t >= st.next && t < total - ph.warn - 0.2)
        {
            st.next = t + ph.every
            local hs = DungeonCartoon.BossHumans(c, 3000.0)
            for (local q = 0; q < ph.presses; q++)
            {
                local l = RandomFloat(L0 + u.edge * 2.0, L1 - u.edge * 2.0)
                if (hs.len() > 0 && RandomFloat(0.0, 1.0) < 0.7)
                {
                    local o = hs[RandomInt(0, hs.len() - 1)].GetOrigin()
                    local d = st.dir[beltOf(o)]
                    l = (alongX ? o.x : o.y) + d * ph.speed * ph.warn * RandomFloat(0.6, 1.0)   // (where the belt takes them)
                    if (l < L0 + u.edge * 2.0) l = L0 + u.edge * 2.0
                    if (l > L1 - u.edge * 2.0) l = L1 - u.edge * 2.0
                }
                press(s, l)
            }
        }
        // the belts reverse (later phases)
        if (!st.revWarned && t >= st.rev - 1.0)
        {
            st.revWarned = true
            foreach (p in DungeonCartoon.BossHumans(c, 3000.0))
                DungeonCartoon.CenterMsg(p, "BELTS REVERSING!", 1.0)
            DungeonCartoon.BossSound("charge", s.h)
        }
        if (t >= st.rev)
        {
            for (local i = 0; i < n; i++)
                st.dir[i] = -st.dir[i]
            st.rev = t + ph.reverse
            st.revWarned = false
        }
        // the belts carry everyone on them; the far ends shred
        local quarter = t >= st.tick
        if (quarter)
            st.tick = t + 0.25
        foreach (p in DungeonCartoon.BossHumans(c, 3000.0))
        {
            local o = p.GetOrigin()
            local l = alongX ? o.x : o.y, w = alongX ? o.y : o.x
            if (l < L0 - 60.0 || l > L1 + 60.0 || w < W0 - 60.0 || w > W1 + 60.0 || fabs(o.z - c.z) > 120.0)
                continue
            local d = st.dir[beltOf(o)]
            if ((p.GetFlags() & FL_ONGROUND) != 0)
            {
                local v = p.GetAbsVelocity()
                local k = d * ph.speed * 4.0 * dt
                p.SetAbsVelocity(alongX ? Vector(v.x + k, v.y, v.z) : Vector(v.x, v.y + k, v.z))
            }
            if (!quarter)
                continue
            local toEnd = (d > 0.0) ? L1 - l : l - L0
            if (toEnd < u.shred)
            {
                DungeonCartoon.BossHurt(s, p, u.shredDps * 0.25, 0.0, o)
                DungeonCartoon.Fx(o + Vector(0, 0, 10), "sword_impact", 0.4)
                DungeonCartoon.CenterMsg(p, "THE SHREDDER - get off this belt!", 0.5)
            }
        }
    }, function(s) {
        DungeonCartoon.BossUltCleanup(s)
        if (s.dead)
            return
        DungeonCartoon.BossSetScale(s, s.baseScale, 0.6)
        DungeonCartoon.ClankerVent(s)
        DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// =============================================================================
// ATTACKS THAT GO FOR EVERYONE (crowd = 4: the bigger the fight, the more often)
// =============================================================================
// Up to `max` humans near him (everyone, in a small fight).
function DungeonCartoon::BossEveryone(s, range, max)
{
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), range)
    while (pool.len() > max)
        pool.remove(RandomInt(0, pool.len() - 1))
    return pool
}

// Something lands on each of them: a ring under them now, `delay` s later it hits.
// fn(s, spot) makes it land (the effects and the damage).
function DungeonCartoon::BossRainOn(s, victims, radius, delay, color, fn, launch = null)
{
    DungeonCartoon.BossMarkHook(s, "rain", victims)   // (2026-10-20: a targeted attack falls on them - their warning)
    local i = 0
    foreach (p in victims)
    {
        if (!p.IsValid() || !p.IsAlive())
            continue
        local o = p.GetOrigin()
        local spot = DungeonCartoon.BossGround(o.x + RandomFloat(-30.0, 30.0), o.y + RandomFloat(-30.0, 30.0), o.z)
        DungeonCartoon.BossRing(spot, radius, delay, color, 10)
        if (launch != null)
            launch(s, spot, i++)   // (2026-12-10: what falls there, seen on its way - the Snowbeast's snowballs)
        DungeonCartoon.RunOverTime(spot, delay + 0.3, { bs = s, spot = spot }, function(v) {
            if (Time() - v.started < delay)
                return true
            if (!v.bs.dead)
                fn(v.bs, v.spot)
            return false
        })
    }
}

// The Frost Golem's Blizzard: icicles on everyone, wave after wave.
function DungeonCartoon::Boss_fg_blizzard(s)
{
    // (2026-12-21) BOUNCING HAIL - see BossTypes.frost.blizzard. Was Blizzard (icicles on a ring under everyone).
    local c = s.bt.blizzard
    local volleys = DungeonCartoon.BossByPhase(c.volleys, s)
    local events = []
    for (local w = 0; w < volleys; w++)
        events.append([0.6 + w * c.gap, function(s) {
            DungeonCartoon.BossSound("wind", s.h)
            local from = s.h.GetOrigin() + Vector(0, 0, 140.0 * s.curScale)
            foreach (p in DungeonCartoon.BossPickSome(s, DungeonCartoon.BossCrowdCount(s, c.max, c.perHumans), 1800.0))
            {
                if (!p.IsValid())
                    continue
                local o = p.GetOrigin()
                local d = Vector(o.x - from.x, o.y - from.y, 0)
                if (d.Length() < 1.0) d = DungeonCartoon.BossFwd(s)
                d.Norm()
                // where it lands each time: on them, then on along the way it flew
                local spots = []
                for (local k = 0; k < c.bounces; k++)
                {
                    local q = o + d * (c.hop * k)
                    spots.append(DungeonCartoon.BossGround(q.x, q.y, o.z))
                }
                local total = c.flight + c.hopTime * (c.bounces - 1)
                DungeonCartoon.AoeBar(o - d * 50.0, d, c.hop * (c.bounces - 1) + 100.0, c.color, total)
                local stone = DungeonCartoon.BossDot(s, from, "235 245 255", 0.9, total + 0.3)
                DungeonCartoon.RunOverTime(from, total + 0.3, { bs = s, stone = stone, spots = spots, from = from, next = 0 }, function(v) {
                    local t = Time() - v.started
                    if (v.bs.dead)
                        return false
                    // the stone: a high lob in, then lower hops
                    local seg = (t < c.flight) ? -1 : ((t - c.flight) / c.hopTime).tointeger()
                    local pos = null
                    if (seg < 0)
                    {
                        local k = t / c.flight
                        pos = v.from + (v.spots[0] - v.from) * k + Vector(0, 0, 320.0 * 4.0 * k * (1.0 - k))
                    }
                    else if (seg < c.bounces - 1)
                    {
                        local k = (t - c.flight - seg * c.hopTime) / c.hopTime
                        pos = v.spots[seg] + (v.spots[seg + 1] - v.spots[seg]) * k + Vector(0, 0, 20.0 + 140.0 * 4.0 * k * (1.0 - k))
                    }
                    else
                        pos = v.spots[c.bounces - 1] + Vector(0, 0, 20)
                    if (v.stone != null && v.stone.IsValid())
                        v.stone.SetAbsOrigin(pos)
                    // each landing hits
                    while (v.next < c.bounces && t >= c.flight + v.next * c.hopTime)
                    {
                        local at = v.spots[v.next]
                        v.next++
                        DungeonCartoon.Fx(at + Vector(0, 0, 10), "frostbolt_impact", 0.7)
                        DungeonCartoon.BossSound("frost", null, at)
                        v.bs.frostNext <- c.frost
                        DungeonCartoon.BossHitRadius(v.bs, at, c.radius, c.damage, c.push)
                    }
                    return v.next < c.bounces
                })
            }
        }])
    DungeonCartoon.BossTell(s, 0.6)
    DungeonCartoon.BossAct(s, "blizzard", "melee_2h_attack", 0.6 + volleys * c.gap + 0.3, events,
        function(s, t, dt) { if (s.anim != "melee_2h_attack" && t < 0.6 + (volleys - 1) * c.gap) DungeonCartoon.BossAnim(s, "melee_2h_attack", true) })
}

// The Black Knight's Phantom Legion: a ghost knight beside each of many humans.
function DungeonCartoon::Boss_bk_legion(s)
{
    // (2026-12-21) PHANTOM BLADES - see BossTypes.knight.legion. Was Phantom Legion (leave the red ring under you).
    local c = s.bt.legion
    local n = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.max, s), c.perHumans)
    local victims = DungeonCartoon.BossPickSome(s, n, 1600.0)
    if (victims.len() == 0)
        return
    local st = { knights = [] }
    local ca = cos(c.angle * 0.0174533)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AA66FF" + s.bt.name + ": \x07FFFFFF\"BROTHERS OF THE ORDER - RISE!\"")
    DungeonCartoon.BossSound("dark", s.h)
    foreach (p in victims)
    {
        local o = p.GetOrigin()
        local a = RandomFloat(0.0, 6.2831853)
        local at = DungeonCartoon.BossGround(o.x + cos(a) * 110.0, o.y + sin(a) * 110.0, o.z)
        local d = Vector(o.x - at.x, o.y - at.y, 0)
        if (d.Length() < 1.0) d = Vector(1, 0, 0)
        d.Norm()
        local yaw = atan2(d.y, d.x)
        local ph = DungeonCartoon.BossPhantom(s, at, c.color, c.alpha)
        if (ph != null)
        {
            ph.SetLocalAngles(QAngle(0, yaw * 57.29578, 0))
            ph.AcceptInput("SetAnimation", "melee_block", null, null)
            s.ultEnts.append(ph)
            EntFireByHandle(ph, "Kill", "", c.mark + 0.8, null, null)
            DungeonCartoon.Fx(at + Vector(0, 0, 10), "fulgor", 0.6)
        }
        // its reach: the middle and both edges of what it slashes
        foreach (da in [-c.angle, 0.0, c.angle])
        {
            local r = yaw + da * 0.0174533
            DungeonCartoon.AoeBar(at, Vector(cos(r), sin(r), 0), c.range, c.color, c.mark)
        }
        st.knights.append({ at = at, d = d, ph = ph })
        DungeonCartoon.CenterMsg(p, "A PHANTOM KNIGHT - get BEHIND it!", c.mark)
    }
    DungeonCartoon.BossAct(s, "legion", "melee_block", c.mark + 0.4, [
        [c.mark, function(s) {
            local hit = {}
            foreach (k in st.knights)
            {
                if (k.ph != null && k.ph.IsValid())
                    k.ph.AcceptInput("SetAnimation", "melee_1h_slash", null, null)
                DungeonCartoon.Fx(k.at + k.d * 120.0 + Vector(0, 0, 40), "sword_impact", 0.5)
                foreach (p in DungeonCartoon.BossHumans(k.at, c.range))
                {
                    local o = p.GetOrigin() - k.at
                    local l = sqrt(o.x * o.x + o.y * o.y)
                    if (p in hit || fabs(o.z) > 120.0 || (l > 30.0 && (o.x * k.d.x + o.y * k.d.y) / l < ca))
                        continue
                    hit[p] <- true
                    DungeonCartoon.BossHurt(s, p, c.damage, c.push, k.at)
                }
            }
            DungeonCartoon.BossSound("blade", s.h)
        }],
    ])
}

// The Clanker's Missile Barrage: up out of his back pipes, down on everyone.
function DungeonCartoon::Boss_ck_barrage(s)
{
    // (2026-12-21) POLARITY - see BossTypes.clanker.barrage. Was Missile Barrage (a missile on a ring under everyone).
    local c = s.bt.barrage
    local time = DungeonCartoon.BossByPhase(c.time, s)
    local who = DungeonCartoon.BossEveryone(s, 1800.0, c.max)
    if (who.len() < 2)
        return
    // half red, half blue (shuffled)
    for (local i = who.len() - 1; i > 0; i--)
    {
        local j = RandomInt(0, i)
        local tmp = who[i]; who[i] = who[j]; who[j] = tmp
    }
    local charge = {}
    foreach (i, p in who)
    {
        local red = (i % 2) == 0
        charge[p] <- red
        DungeonCartoon.GlowOn(p, DungeonCartoon.BossCfg.sprite, red ? c.plus : c.minus, 1.3, time)
        DungeonCartoon.CenterMsg(p, red ? "YOU'RE RED (+) - keep away from the other REDS!" : "YOU'RE BLUE (-) - keep away from the other BLUES!", time)
    }
    DungeonCartoon.BossSound("charge", s.h)
    DungeonCartoon.BossTell(s, 0.6)
    local st = { tell = 0.0 }
    DungeonCartoon.BossAct(s, "barrage", "melee_unarmed_idle", time + 0.3, [
        [time, function(s) {
            local zapped = {}
            foreach (p, red in charge)
            {
                if (!p.IsValid() || !p.IsAlive())
                    continue
                foreach (q in DungeonCartoon.BossHumans(p.GetOrigin(), c.close))
                {
                    if (q == p || !(q in charge) || charge[q] != red)
                        continue
                    zapped[p] <- q
                    break
                }
            }
            foreach (p, q in zapped)
            {
                DungeonCartoon.BossTether(s, p.GetCenter(), q.GetCenter(), charge[p] ? c.plus : c.minus, 10.0, 0.4, 6.0)
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, q.GetOrigin())
                DungeonCartoon.CenterMsg(p, "SHOCKED - you were too close to your own colour!", 1.5)
            }
            DungeonCartoon.BossSound("spark", s.h)
        }],
    ], function(s, t, dt) {
        // a count of who's still too close, every half second
        if (t < st.tell || t >= time)
            return
        st.tell = t + 0.5
        foreach (p, red in charge)
        {
            if (!p.IsValid() || !p.IsAlive())
                continue
            local bad = 0
            foreach (q in DungeonCartoon.BossHumans(p.GetOrigin(), c.close))
                if (q != p && q in charge && charge[q] == red)
                    bad++
            local left = format("%.1f", time - t)
            DungeonCartoon.CenterMsg(p, (bad > 0) ? ((red ? "RED" : "BLUE") + ": " + bad + " of your colour too close! (" + left + "s)")
                                                  : ((red ? "RED" : "BLUE") + ": clear of your colour (" + left + "s)"), 0.6)
        }
    }, function(s) { DungeonCartoon.ClankerVent(s) })
}


// ------------------------------------------------------------ Clanker, round 13
// Magnet Mines: lobbed near them - each pulls everyone near it in, then blows. Run against the pull.
function DungeonCartoon::Boss_ck_mines(s)
{
    local c = s.bt.mines
    local n = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.count, s), c.perHumans)
    local who = DungeonCartoon.BossPickSome(s, n, 1500.0)
    if (who.len() == 0)
        return
    DungeonCartoon.BossSound("servo", s.h)
    DungeonCartoon.BossAct(s, "mines", "melee_unarmed_punch", 1.0, [
        [0.4, function(s) {
            foreach (p in who)
            {
                if (!p.IsValid())
                    continue
                local o = p.GetOrigin()
                local a = RandomFloat(0.0, 6.2831853)
                local off = RandomFloat(40.0, 130.0)   // (close by - the pull is what you run against)
                local spot = DungeonCartoon.BossLandSpot(s, o, o + Vector(cos(a) * off, sin(a) * off, 0))
                local from = s.h.GetOrigin() + Vector(0, 0, 120)
                DungeonCartoon.BossSound("missile", s.h)
                DungeonCartoon.BossMissile(s, { from = from, to = spot + Vector(0, 0, 20), speed = 900.0, arc = 260.0, radius = 0.0, damage = 0.0, push = 0.0,
                    explode = 0.0, color = c.color, scale = 0.6 })
                local fly = (spot - from).Length() / 900.0
                DungeonCartoon.BossRing(spot, c.pullR, fly + c.arm + c.life, c.color, 16)
                DungeonCartoon.RunOverTime(spot, fly + c.arm + c.life + 0.3, { bs = s, spot = spot, dot = null, last = Time() }, function(v) {
                    local now = Time()
                    local t = now - v.started
                    local dt = now - v.last
                    v.last = now
                    if (v.bs.dead)
                        return false
                    if (t < fly)
                        return true
                    if (v.dot == null)
                    {
                        v.dot = DungeonCartoon.BossDot(v.bs, v.spot + Vector(0, 0, 16), c.color, 0.7, c.arm + c.life + 0.1)
                        DungeonCartoon.BossSound("beep", null, v.spot)
                    }
                    if (t < fly + c.arm)
                        return true
                    if (t < fly + c.arm + c.life)
                    {
                        // the pull: a little toward it, every tick
                        foreach (p in DungeonCartoon.BossHumans(v.spot, c.pullR))
                        {
                            local o = v.spot - p.GetOrigin()
                            o.z = 0
                            local l = o.Length()
                            if (l < 30.0)
                                continue
                            local vel = p.GetAbsVelocity()
                            p.SetAbsVelocity(vel + o * (c.pull * dt * 4.0 / l))
                        }
                        return true
                    }
                    DungeonCartoon.Fx(v.spot + Vector(0, 0, 10), "fireball_impact", 1.0)
                    DungeonCartoon.BossSpark(v.spot + Vector(0, 0, 30), 0.5)
                    DungeonCartoon.BossSound("blast", null, v.spot)
                    DungeonCartoon.BossHitRadius(v.bs, v.spot, c.blast, c.damage, c.push)
                    if (v.dot != null && v.dot.IsValid())
                        v.dot.Kill()
                    return false
                })
            }
        }],
    ])
}

function DungeonCartoon::BossWhen_NoCoils(s)
{
    return !("coils" in s) || s.coils == null || Time() >= s.coils.until
}

// Tesla Coils: coils round him, lightning between each and the next - cross it and it shocks you (and chains).
function DungeonCartoon::Boss_ck_tesla(s)
{
    local c = s.bt.tesla
    local center = s.h.GetOrigin()
    local n = DungeonCartoon.BossByPhase(c.coils, s)
    local hp = c.hpBase + c.hpPerHuman * DungeonCartoon.CountHumansAlive()
    local st = { list = [], until = Time() + c.time, next = 0.0 }
    s.coils <- st
    local a0 = RandomFloat(0.0, 6.2831853)
    DungeonCartoon.BossSound("charge", s.h)
    DungeonCartoon.BossAct(s, "tesla", "melee_unarmed_smash", 1.2, [])
    for (local i = 0; i < n; i++)
    {
        local a = a0 + i * 6.2831853 / n
        local spot = DungeonCartoon.BossLandSpot(s, center, center + Vector(cos(a) * c.ring, sin(a) * c.ring, 0))
        local o = DungeonCartoon.BossObject(s, spot, "models/dungeon_cartoon_models/dungeon/column.mdl", "Tesla Coil", hp, 0.6, "255 230 140",
            function(o, now) { if (now >= st.until) o.hp = 0.0 },
            null)
        if (o == null)
            continue
        o.top <- DungeonCartoon.BossDot(s, spot + Vector(0, 0, 70), c.color, 0.6, c.time)
        st.list.append(o)
    }
    // the lightning: re-drawn between standing neighbours every tick (a coil down: its two links go dark)
    DungeonCartoon.RunOverTime(center, c.time + 0.3, { bs = s, st = st }, function(v) {
        local now = Time()
        if (v.bs.dead || now >= v.st.until)
        {
            v.bs.coils = null
            return false
        }
        if (now < v.st.next)
            return true
        v.st.next = now + c.every
        local L = v.st.list
        local vol = DungeonCartoon.ShockVolley()   // (round 44: this tick's grid - one volley)
        for (local i = 0; i < L.len(); i++)
        {
            local a = L[i], b = L[(i + 1) % L.len()]
            if (L.len() < 2 || a.dead || b.dead || a == b)
                continue
            local pa = a.h.GetOrigin() + Vector(0, 0, 60), pb = b.h.GetOrigin() + Vector(0, 0, 60)
            DungeonCartoon.BossZap(pa, pb, c.color, 8.0, c.every + 0.05, 4.0)
            foreach (p in DungeonCartoon.BossNearSegment(pa - Vector(0, 0, 60), pb - Vector(0, 0, 60), c.width))
                DungeonCartoon.Shock(v.bs, p, c.damage, 150.0, p.GetOrigin(), vol)
        }
        return true
    })
}

// Buzzsaws: they rip along the floor and off the walls - jump them.
function DungeonCartoon::Boss_ck_saws(s)
{
    local c = s.bt.saws
    local n = DungeonCartoon.BossByPhase(c.count, s)
    local who = DungeonCartoon.BossPickSome(s, n, 1300.0)
    DungeonCartoon.BossSound("servo", s.h)
    DungeonCartoon.BossTell(s, 0.6)
    DungeonCartoon.BossAct(s, "saws", "melee_unarmed_kick", 1.2, [
        [0.6, function(s) {
            local pos = s.h.GetOrigin()
            for (local i = 0; i < n; i++)
            {
                local d = null
                if (i < who.len() && who[i].IsValid())
                    d = who[i].GetOrigin() - pos
                else
                {
                    local a = RandomFloat(0.0, 6.2831853)
                    d = Vector(cos(a), sin(a), 0)
                }
                d.z = 0
                if (d.LengthSqr() < 1.0)
                    d = DungeonCartoon.BossFwd(s)
                d.Norm()
                local saw = DungeonCartoon.BossDot(s, pos + Vector(0, 0, 20), c.color, 0.7, c.time + 0.2)
                DungeonCartoon.BossSound("clank", s.h)
                DungeonCartoon.RunOverTime(pos, c.time + 0.3, { bs = s, saw = saw, p = pos + d * 60.0, d = d, left = c.bounces, at = {}, last = Time(), fx = 0.0 }, function(v) {
                    local now = Time()
                    local dt = now - v.last
                    v.last = now
                    if (v.bs.dead || now - v.started >= c.time)
                    {
                        if (v.saw != null && v.saw.IsValid())
                            v.saw.Kill()
                        return false
                    }
                    local step = c.speed * dt
                    local eye = v.p + Vector(0, 0, 24)
                    if (DC_TraceLine(eye, eye + v.d * (step + 30.0), v.bs.h) < 1.0)
                    {
                        // off the wall: whichever way it can go (x flipped, y flipped, or back)
                        if (v.left-- <= 0)
                        {
                            if (v.saw != null && v.saw.IsValid())
                                v.saw.Kill()
                            DungeonCartoon.BossSpark(eye, 0.4)
                            return false
                        }
                        local tries = [Vector(-v.d.x, v.d.y, 0), Vector(v.d.x, -v.d.y, 0), Vector(-v.d.x, -v.d.y, 0)]
                        foreach (nd in tries)
                            if (DC_TraceLine(eye, eye + nd * (step + 30.0), v.bs.h) >= 1.0)
                            {
                                v.d = nd
                                break
                            }
                        DungeonCartoon.BossSound("clank", null, v.p)
                        DungeonCartoon.BossSpark(eye, 0.3)
                    }
                    v.p = DungeonCartoon.BossFloorAt(v.p.x + v.d.x * step, v.p.y + v.d.y * step, v.p.z)
                    if (v.saw != null && v.saw.IsValid())
                        v.saw.SetAbsOrigin(v.p + Vector(0, 0, 20))
                    if (now >= v.fx)
                    {
                        v.fx = now + 0.1
                        DungeonCartoon.FxSparks(v.p + Vector(0, 0, 10))
                    }
                    foreach (h in DungeonCartoon.BossHumans(v.p, c.radius))
                    {
                        if ((h in v.at) && now < v.at[h])
                            continue
                        // (along the floor - jump it)
                        if (!(h.GetFlags() & FL_ONGROUND) || fabs(h.GetOrigin().z - v.p.z) > 40.0)
                            continue
                        v.at[h] <- now + 0.8
                        DungeonCartoon.BossHurt(v.bs, h, c.damage, c.push, v.p)
                    }
                    return true
                })
            }
        }],
    ])
}

function DungeonCartoon::BossWhen_NoCapacitor(s)
{
    return !("capacitor" in s) || s.capacitor == null || Time() >= s.capacitor.until + 1.0
}

// Capacitor: his core charges - whatever he's hit with now comes back as a blast on everyone near. Hit him or don't.
function DungeonCartoon::Boss_ck_capacitor(s)
{
    local c = s.bt.capacitor
    local st = { stored = 0.0, until = Time() + c.time }
    s.capacitor <- st
    DungeonCartoon.BossSound("charge", s.h)
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, c.color, 1.8 * s.curScale, c.time)
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
        DungeonCartoon.CenterMsg(p, "CAPACITOR - what you hit him with now comes back as a blast!", 2.5)
    DungeonCartoon.BossAct(s, "capacitor", "melee_unarmed_idle", 0.8, [])
    // (the discharge comes whatever he's doing then - staggering him doesn't stop it)
    DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.time + 0.3, { bs = s, st = st }, function(v) {
        if (v.bs.dead)
            return false
        if (Time() < v.st.until)
            return true
        local dmg = c.min + v.st.stored * c.per
        if (dmg > c.max)
            dmg = c.max
        local here = v.bs.h.GetOrigin()
        DungeonCartoon.BossSound("blast", null, here)
        DungeonCartoon.BossShake(here, 12.0, 1500.0, 1.0)
        DungeonCartoon.Fx(here + Vector(0, 0, 8), "shockwave", 1.5)
        DungeonCartoon.BossSpark(here + Vector(0, 0, 80), 0.8)
        foreach (p in DungeonCartoon.BossHumans(here, c.radius))
        {
            DungeonCartoon.BossZap(here + Vector(0, 0, 90), p.GetCenter(), c.color, 6.0, 0.3)
            DungeonCartoon.BossHurt(v.bs, p, dmg, c.push, here)
        }
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0778C8FFThe Capacitor discharges: \x07FFFFFF" + dmg.tointeger() + " damage (" + v.st.stored.tointeger() + " stored)")
        return false
    })
}

// Electro Net: a net at someone - caught: rooted, and live: it zaps anyone who comes near them.
function DungeonCartoon::Boss_ck_net(s)
{
    local c = s.bt.net
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_punch", 1.6)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "net", "melee_unarmed_punch", T, [
        [T * c.at, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 70)
            local aim = tg.IsValid() ? tg.GetOrigin() + Vector(0, 0, 40) : from + DungeonCartoon.BossFwd(s) * 800.0
            local d = aim - from
            d.Norm()
            local to = DungeonCartoon.BossReach(s, from, d, 1300.0)
            DungeonCartoon.BossSound("laser", s.h)
            local spr = DungeonCartoon.BossDot(s, from, c.color, 0.9, 3.0)
            DungeonCartoon.RunOverTime(from, 3.0, { bs = s, spr = spr, p = from, to = to, last = Time() }, function(v) {
                local now = Time()
                local dt = now - v.last
                v.last = now
                if (v.bs.dead || v.spr == null || !v.spr.IsValid())
                    return false
                local o = v.to - v.p
                local l = o.Length()
                local step = c.speed * dt
                v.p = (l <= step) ? v.to : v.p + o * (step / l)
                v.spr.SetAbsOrigin(v.p)
                foreach (h in DungeonCartoon.BossHumans(v.p, c.radius))
                {
                    if (fabs(h.GetOrigin().z + 40.0 - v.p.z) > 80.0)
                        continue
                    v.spr.Kill()
                    DungeonCartoon.BossNetted(v.bs, h)
                    return false
                }
                if (l <= step)
                {
                    DungeonCartoon.BossSpark(v.p, 0.4)
                    v.spr.Kill()
                    return false
                }
                return true
            })
        }],
    ], function(s, t, dt) { if (t < T * c.at && tg.IsValid()) DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, 300.0) })
}

function DungeonCartoon::BossNetted(s, p)
{
    local c = s.bt.net
    DungeonCartoon.Stun(p, c.root, "NETTED - you're live! (everyone keep away)")
    DungeonCartoon.BossRing(p.GetOrigin(), c.touch, c.root, c.color, 12)
    DungeonCartoon.BossSpark(p.GetCenter(), c.root)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0778C8FFELECTRO NET: \x07FFFFFF" + DungeonCartoon.PlayerName(p) + " is live - keep away from them!")
    DungeonCartoon.RunOverTime(p.GetOrigin(), c.root + 0.2, { bs = s, p = p, next = 0.0 }, function(v) {
        local now = Time()
        if (v.bs.dead || now - v.started >= c.root || !v.p.IsValid() || !v.p.IsAlive())
            return false
        if (now < v.next)
            return true
        v.next = now + c.every
        DungeonCartoon.BossDamagePlayer(v.p, c.damage)
        foreach (q in DungeonCartoon.BossHumans(v.p.GetOrigin(), c.touch))
        {
            if (q == v.p)
                continue
            DungeonCartoon.BossZap(v.p.GetCenter(), q.GetCenter(), c.color, 6.0, 0.25)
            DungeonCartoon.BossHurt(v.bs, q, c.touchDamage, 250.0, v.p.GetOrigin())
            DungeonCartoon.CenterMsg(q, "ZAPPED - keep away from the netted one!", 0.8)
        }
        return true
    })
}
