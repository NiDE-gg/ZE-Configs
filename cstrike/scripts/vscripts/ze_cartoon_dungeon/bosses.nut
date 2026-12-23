// =============================================================================
// Bosses.nut - the bosses' fight system and the three skeleton golem bosses.
// Included by MapManager.nut. (The next area's three - the Frost Golem, the
// Black Knight and the Clanker - are in Bosses2.nut, on this same system.)
//
//   The Bone Colossus     (unarmed, the easy one)   skeleton_boss_unarmed.mdl
//   The Headsman          (one axe, harder)         skeleton_boss.mdl
//   The Twin-Fang Warlord (axe + mace, the hardest) skeleton_boss_2hand.mdl
//
// A boss type can hook in its own mechanics (Bosses2.nut does): tick = true ->
// BossTick_<kind>(s, now, dt) every think; onHurt -> BossOnHurt_<kind>(s, player,
// damage) when it hurts someone; onDamaged -> BossDamaged_<kind>(s, damage,
// player, now) returns the damage it really takes; tagFn -> BossTag_<kind>(s, now)
// adds to its health bar; farHit -> BossFarHit_<kind>(s, spot, reach) lands its
// long reach; basicPosture / skin override BossCfg's / the model's. An attack
// with crowd = k is picked more often in a big fight: +1 weight for every k
// humans near (the attacks that go for everyone at once).
//
// HAMMER - put an info_target where each one should rise, named
//     dc_boss_spawn_unarmed / dc_boss_spawn_onehand / dc_boss_spawn_dual
// and start it from a trigger (e.g. a trigger_once the humans walk into):
//     OnStartTouch -> mapmanager -> CallScriptFunction -> DC_BossUnarmed
//                                                       (DC_BossOneHand / DC_BossDual)
// When one dies these logic_relays are triggered, if the map has them:
//     dc_boss_unarmed_dead / dc_boss_onehand_dead / dc_boss_dual_dead, and dc_boss_dead
// (and dc_boss_<kind>_start when one rises). Admins can also: !dc boss unarmed|onehand|dual
// (rises in front of them) and !dc boss kill.
//
// HOW A FIGHT WORKS
//   - It rises out of the ground (can't be hurt yet), then hunts the nearest
//     human (the skeletons' own walking/pathfinding - Summons.nut).
//   - Humans hurt it with their abilities and left clicks (every one of them
//     already hits skeletons; a boss is in the same list, just bigger). Zombies
//     can't hurt it. Its health: hpBase alone + hpPerHuman for every OTHER
//     human alive when it rises (beatable solo, ~500 more per player).
//   - Every attack is warned first: a red flash on it, red rings on the ground
//     where something will land, lines of red for a charge / eruption.
//   - Posture: a meter that fills as it's hit and drains on its own. Right-click
//     specials fill it; basic hits barely do. Full: it STAGGERS - reels for a
//     moment and takes extra damage - and every stagger makes the next harder
//     (so a team landing specials together is rewarded, spam isn't).
//   - Phases: at set health it roars (can't be hurt), throws everyone back,
//     grows, speeds up and unlocks new attacks - then its ULTIMATE: it can't
//     be hurt while a mini event plays out that everyone has to survive
//     (Colossus: get into a green circle; Headsman: destroy the Condemned
//     Souls before the axe falls; Warlord: jump his spinning blood blades).
//     Survive it and it's worn out for a moment - hit it then.
//   - While any boss lives, zombies' class powers are sealed (see ZombiePowers).
//   - Every few attacks it stops to catch its breath - a moment to punish it.
//   - Nobody sits it out: every few seconds, alongside whatever it's doing up
//     close, something falls on everyone standing far from it (rocks, spectral
//     axes, blood spikes - red rings first). See BossCfg.far / BossTypes.*.reach.
//   - It turns on whoever hurts it most, not just the nearest.
//   - A health bar at the bottom of the screen for everyone near it.
// Everything's tuned in BossTypes below.
// =============================================================================

DungeonCartoon.BossCfg <- {
    lockZombies     = true   // seal zombie class powers while a boss lives
    // before its ULTIMATE it runs back to where it rose (the arena's middle) first, so the ultimate's circles, rows and
    // grids are laid out round the middle. Only the ultimate (round 13 - the user: not every area attack; they're
    // cast where it stands). Attacks named here would go home first too.
    homeFirst       = {}
    homeNear        = 120.0  // ...unless it's this close already
    homeSpeed       = 1.7    // x its speed, running back
    homeMax         = 4.0    // seconds at most - then it's moved there
    homeInvuln      = true   // it can't be hurt on the way (its health bar says so)
    // its own light, on it from the moment it rises (a model is lit by the lights near it - in the middle of a big
    // arena, or rising out of the floor in its cutscene, there are none: it was black)
    light           = { color = "255 236 214 380", distance = 620.0, height = 170.0, exponent = 2 }
    hudRange        = 3000.0 // players this close see its health bar
    hudEvery        = 0.5
    hudLines        = -2     // blank lines between the health bar and their centre messages - negative: the bar on TOP, messages below
                             // (round 47 - the user: "lets go with A" - -8 made the block ~12 lines, cut off below
                             // 1920x1080 (the engine's centre text holds ~8 at 720p); now ~5 for everyone)
    aggroRange      = 2200.0 // hunts humans this close
    retarget        = 4.0    // re-picks the nearest human this often
    postureFrac     = 0.15   // posture: full at this x its max health...
    postureGrow     = 0.5    // ...+ this much more after every stagger (0.15, 0.225, 0.3...)
    postureDecay    = 0.10   // drains this x full every second
    basicPosture    = 0.3    // a basic (left click) hit fills it by this x its damage...
    specialWindow   = 4.0    // ...a hit within this long of the attacker's right-click special: in full
    staggerTime     = 1.5
    staggerTaken    = 1.5    // damage x this while staggered...
    staggerCap      = 0.06   // ...but at most this x its max health in all while reeling - then it snaps out of it
    staggerCooldown = 20.0   // after a stagger ends, no new one for this long
    transitionTime  = 2.2    // a phase change: roaring, can't be hurt
    breather        = [4, 7] // every this many attacks (random in between) it stops to catch its breath... (2026-12-10 - the user: "the bosses have gotten very easy": was [3, 5])
    breatherTime    = 1.2    // ...for this long (was 1.6)
    dmgMult         = 1.4    // (2026-12-20 - the user: "a slight boss buff" - was 1.3) (2026-12-10 - the user: "make them a bit stronger again") every boss's hit on a human x this - on top of a type's own dmgScale (BossDamagePlayer)
    introTime       = 2.5
    corpseTime      = 8.0
    hpScale         = 1.4    // (2026-12-20 - the user: a slight buff - was 1.3) every boss's health x this (charged hits + combos: good players deal ~1.4x the plain damage)
    spawnPrefix     = "dc_boss_spawn_"
    sprite          = "sprites/light_glow02_add.vmt"
    warnColor       = "255 50 30"
    // Long reach: every `every` seconds (by phase) something falls on each human
    // farther than `range` from it (up to `max` of them, within hudRange). It
    // lands `delay` after its ring shows - step out of the ring.
    announceMoves   = true   // say each attack in chat as it starts ("BONE COLOSSUS uses Seismic Rings - jump each ring...")
    announceBasics  = false  // ...its plain swings too (punches, slashes - that's a lot of chat)
    announceLead    = 0.8    // an announced attack starts this long after its message (time to read and react)
    far             = { range = 850.0, every = [7.0, 5.5, 4.5], max = 10, delay = 1.3, jitter = 40.0 }
    // Hit feedback (round 16b - the user: so specials feel strong): the damage pops up over it as a number (hits within
    // `every` s added together - fewer entities), bigger and hotter the more it is; a hit of `big` or more flashes it
    // white with a spark
    pop             = { enabled = true, every = 0.15, life = 0.8, rise = 55.0, minSize = 11.0, maxSize = 34.0, sizeAt = 200.0,
                        mid = 25.0, big = 50.0, white = "255 255 255 255", yellow = "255 220 80 255", hot = "255 120 40 255" }
}

// What each attack is called in chat, and how to survive it. basic = a plain
// swing (not announced unless BossCfg.announceBasics).
DungeonCartoon.BossMoves <- {
    // The Bone Colossus
    cl_punch    = { name = "Punch", basic = true }
    cl_kick     = { name = "Kick", basic = true }
    cl_smash    = { name = "Ground Smash",       hint = "jump the shockwave!" }
    cl_charge   = { name = "Colossus Rush",      hint = "get off the red line!" }
    cl_boulder  = { name = "Boulder Toss",       hint = "leave the red ring!" }
    cl_rockfall = { name = "Toppling Pillars",   hint = "bone pillars rise and TOPPLE along the red lines - step off the line!" }
    cl_quake    = { name = "Seismic Rings",      hint = "jump each ring as it reaches you!" }
    cl_boulders = { name = "Boulder Barrage",    hint = "boulders on several of you - leave the red rings!" }
    cl_grab     = { name = "Crushing Grab",      hint = "he's got someone - HIT HIM to make him let go!" }
    cl_delay    = { name = "Delayed Slam",       hint = "wait for it... don't dodge too early!" }
    cl_cage     = { name = "Bone Cage",          hint = "you're caged in with him - fight, you can't leave!" }
    cl_burden   = { name = "Shared Burden",      hint = "stand IN the marked one's ring - the meteor's damage is split!" }
    cl_spires   = { name = "Bone Spires",        hint = "the ring erupts, then the middle - move in, then out!" }
    cl_femurs   = { name = "Orbiting Femurs",    hint = "bones circle him - time your way in!" }
    cl_tantrum  = { name = "Tantrum",            hint = "he pounds everywhere around him - get away from him!" }
    cl_rings    = { name = "Shifting Ground",    hint = "the floor breaks up - stand in a YELLOW ring and move WITH it as it circles him!" }
    // The Headsman
    hs_slash    = { name = "Slash", basic = true }
    hs_stab     = { name = "Lunge", basic = true }
    hs_guard    = { name = "Iron Guard",         hint = "he blocks from the front - hit him from behind!" }
    hs_leap     = { name = "Executioner's Leap", hint = "leave the red ring!" }
    hs_whirl    = { name = "Whirlwind",          hint = "get away from him!" }
    hs_axe      = { name = "Axe Boomerang",      hint = "it comes back - dodge it twice!" }
    hs_wave     = { name = "Cleave Wave",        hint = "jump the wave!" }
    hs_judge    = { name = "Mark of Judgment",   hint = "the marked one: run!" }
    hs_mass     = { name = "Pendulum Axes",      hint = "giant axes swing across the red lanes - cross BETWEEN swings!" }
    hs_storm    = { name = "Axe Storm",          hint = "three axes - and they come back!" }
    hs_blood    = { name = "Bloodflame Blade",   hint = "his hits make you BLEED - don't let it build up!" }
    hs_chain    = { name = "Chain of Judgment",  hint = "sidestep the chain or get dragged to him!" }
    hs_guillotine = { name = "Guillotine",       hint = "a blade sweeps at neck height - CROUCH under it!" }
    hs_shackles = { name = "Shackles",           hint = "chained to someone - stay CLOSE to them!" }
    hs_spiral   = { name = "Axe Spiral",         hint = "axes fall in a spiral - keep moving between its arms!" }
    hs_bell     = { name = "The Bell Tolls",     hint = "LOOK AWAY from him when the bell tolls!" }
    hs_reap     = { name = "Double Reap",        hint = "he reaps the front, then behind - go round him, then back!" }
    // The Twin-Fang Warlord
    tf_slash    = { name = "Twin Slash", basic = true }
    tf_combo    = { name = "Slash Combo", basic = true }
    tf_cata     = { name = "Cataclysm Slam",     hint = "step off the red line!" }
    tf_dance    = { name = "Blade Dance",        hint = "he lands on the red ring - leave it!" }
    tf_tempest  = { name = "Crimson Tempest",    hint = "get OUT of the ring around him!" }
    tf_barrage  = { name = "Fang Barrage",       hint = "sidestep the blades!" }
    tf_vortex   = { name = "Vortex",             hint = "fight the pull or jump away!" }
    tf_shadows  = { name = "Twin Shadows",       hint = "his phantoms strike the marked players!" }
    tf_blood    = { name = "Hemorrhage",         hint = "the bleeding leave a blood trail - lead it AWAY from your team!" }
    tf_necros   = { name = "Call of the Dead",   hint = "kill the Necromancers - they heal him!" }
    tf_water    = { name = "Waterfowl Dance",    hint = "RUN - get far away from him!" }
    tf_cross    = { name = "Crossfang",          hint = "a cross of blades - and then it turns!" }
    tf_leech    = { name = "Blood Leech",        hint = "a leech on you heals him - RUN far away to snap it!" }
    tf_blink    = { name = "Blink Strike",       hint = "he appears BEHIND you - leave the red ring at your back!" }
    tf_bath     = { name = "Bloodbath",          hint = "the floor floods with blood - stand on a GREEN island!" }
    tf_orbs     = { name = "Blood Offering",     hint = "touch the blood orbs before they reach him - they heal him!" }
}

// (2026-10-20 - the user: "One-word action on screen: show the thing to do in big text, like GET OUT, JUMP, CROUCH, STAND IN,
// LOOK AWAY or HIT HIM. The attack name and full hint stay in chat.") Each announced attack's ONE action, big on screen
// (BossAnnounce) - its name and whole hint stay in chat. A small, fixed set of words, in the rings' colour language (RED
// rings: GET OUT, YELLOW: STAND IN, GREEN: GET TO GREEN). Fixed texts - the string pool sees each word once.
DungeonCartoon.BossWords <- {
    // The Bone Colossus
    cl_smash = "JUMP", cl_charge = "GET OUT", cl_boulder = "GET OUT", cl_rockfall = "SIDESTEP", cl_quake = "JUMP",
    cl_boulders = "GET OUT", cl_grab = "HIT HIM", cl_delay = "WAIT", cl_cage = "HIT HIM", cl_burden = "STAND IN",
    cl_spires = "DODGE", cl_femurs = "DODGE", cl_tantrum = "BACK OFF", cl_rings = "STAND IN",
    // The Headsman
    hs_guard = "GET BEHIND", hs_leap = "GET OUT", hs_whirl = "BACK OFF", hs_axe = "DODGE", hs_wave = "JUMP", hs_judge = "RUN",
    hs_mass = "TIME IT", hs_storm = "DODGE", hs_blood = "BACK OFF", hs_chain = "DODGE", hs_guillotine = "CROUCH",
    hs_shackles = "STAY CLOSE", hs_spiral = "KEEP MOVING", hs_bell = "LOOK AWAY", hs_reap = "GET BEHIND",
    // The Twin-Fang Warlord
    tf_cata = "GET OUT", tf_dance = "GET OUT", tf_tempest = "GET OUT", tf_barrage = "DODGE", tf_vortex = "RUN",
    tf_shadows = "GET OUT", tf_blood = "LEAD IT AWAY", tf_necros = "KILL THEM", tf_water = "RUN", tf_cross = "DODGE",
    tf_leech = "RUN", tf_blink = "GET OUT", tf_bath = "GET TO GREEN", tf_orbs = "TOUCH THE ORBS",
    // The Frost Golem
    fg_avalanche = "JUMP", fg_spikes = "DODGE", fg_breath = "GET BEHIND", fg_prison = "GET OUT", fg_slide = "GET OUT",
    fg_stomp = "JUMP", fg_elementals = "KILL THEM", fg_blizzard = "SIDESTEP", fg_snowball = "DODGE", fg_tomb = "BREAK IT",
    fg_nova = "FIND A GAP", fg_whiteout = "KEEP MOVING", fg_creep = "KEEP MOVING",
    // The Black Knight
    bk_combo = "BACK OFF", bk_thrust = "GET OUT", bk_bash = "BACK OFF", bk_daggers = "DODGE", bk_leap = "GET OUT",
    bk_riposte = "GET BEHIND", bk_challenge = "GET OUT", bk_legion = "GET BEHIND", bk_standard = "BREAK IT",
    bk_shield = "SPREAD OUT", bk_cavalry = "GET OUT", bk_oath = "HIT HIM", bk_crescent = "GET TO HIS SIDE",
    // The Clanker
    ck_rocket = "DODGE", ck_laser = "RUN", ck_grid = "GET TO GREEN", ck_arc = "SPREAD OUT", ck_drones = "KILL THEM",
    ck_emp = "JUMP", ck_overclock = "BACK OFF", ck_barrage = "SPLIT BY COLOUR", ck_mines = "RUN", ck_tesla = "BREAK IT",
    ck_saws = "JUMP", ck_capacitor = "STOP HITTING", ck_net = "SPREAD OUT",
    // The Demon Lord
    dl_gore = "GET OUT", dl_backhand = "GET IN FRONT", dl_stomp = "JUMP", dl_slam = "BACK OFF", dl_uppercut = "BACK OFF",
    dl_grip = "HIT HIM", dl_earthbreaker = "FIND A GAP", dl_rage = "BACK OFF", dl_volley = "DODGE", dl_breath = "GET BEHIND",
    dl_brimstone = "OFF THE LINE", dl_pillars = "GET OUT", dl_whip = "DODGE", dl_firering = "JUMP", dl_comet = "RUN",
    dl_geyser = "GET OUT", dl_spiral = "FIND A GAP", dl_trail = "GET OUT", dl_circles = "STAND IN", dl_doom = "SPREAD OUT",
    dl_cursefire = "SPREAD OUT",
    // the secret bosses
    bm_slam = "GET OUT", bm_web = "SIDESTEP", bm_venom = "GET BEHIND", bm_pools = "GET OUT", bm_brood = "KILL THEM",
    bm_pounce = "GET OUT", bm_screech = "BACK OFF", bm_cocoon = "HIT HER", bm_swarm = "KILL THEM",
    mk_tongue = "GET OUT", mk_coins = "GET OUT", mk_rush = "GET OUT", mk_hoard = "KILL THEM", mk_crown = "DODGE", mk_glare = "STAY CLOSE",
    dr_bolt = "TAKE COVER", dr_riptide = "RUN", dr_pools = "PAIR UP", dr_anchor = "GET OUT", dr_bubble = "BREAK IT",
    dr_deep = "KILL THEM", dr_ward = "BREAK IT", dr_air = "STAND IN",
    hk_oath = "GET OUT", hk_dash = "GET OUT", hk_blades = "OFF THE X", hk_echo = "BACK OFF", hk_riposte = "STOP HITTING", hk_plunge = "JUMP",
    ew_tail = "GET IN FRONT", ew_breath = "GET BEHIND", ew_burrow = "GET OUT", ew_spit = "GET OUT", ew_coil = "JUMP",
    ew_erupt = "FIND A GAP", ew_brood = "KILL THEM",
    fw_lance = "DODGE", fw_nova = "GET OUT", fw_shards = "FIND A GAP", fw_freeze = "BREAK IT", fw_mirror = "KEEP MOVING",
    fw_wall = "GET OUT", fw_hail = "SIDESTEP",
    sn_claw = "GET OUT", sn_snowballs = "FIND A GAP", sn_breath = "GET BEHIND", sn_roll = "GET OUT", sn_presents = "BREAK THEM",
    sn_mimics = "KILL THEM",
    tock_rockets = "OUTRUN IT", tick_bones = "DODGE TWICE",
    ow_axe = "DODGE", ow_rush = "GET OFF", ow_fissure = "STEP OFF", ow_warcry = "BACK OFF", ow_warband = "KILL THEM",   // (2026-12-22: the Orc Warchief)
}
// ...and each ultimate's: the boss kind (a second ultimate: kind_fn - the Demon Lord's Hellstorm)
DungeonCartoon.BossUltWords <- {
    unarmed = "BETWEEN THE CRACKS", onehand = "KILL THEM", dual = "JUMP", frost = "OUT OF THE WIND", knight = "LOOK AWAY",
    clanker = "HOP THE BELTS", clanker_overload = "GET TO GREEN", demon = "TAKE COVER", demon_storm = "GET OUT", demon_hearts = "DESTROY THE HEARTS",
    broodmother = "BETWEEN THE STRANDS", mimic_king = "FIND THE GOLD", drowned_lich = "RUN AGAINST THE PULL", hollow_knight = "HIT THE HELM",
    ember_wyrm = "KEEP MOVING", frost_witch = "BREAK IT", snowbeast = "FIND THE GAP",
    duet_tock = "JUMP AND DUCK", duet_tick = "JUMP AND DUCK",   // (2026-12-11: their own ultimates, not the green rings)
    duet_tock_waltz = "OFF THE LANES", duet_tick_waltz = "OFF THE LANES",   // (2026-12-21: the Clockwork Waltz)
    orc_warchief = "DIVE ASIDE",   // (2026-12-22: his Rampage)
}

// (2026-10-20 - the user: "Personal warnings for targeted attacks: for Mark of Judgment, Shackles or Boulder Barrage, only the
// marked player gets 'YOU are marked - RUN'. Everyone else gets a small line or nothing.") The attacks that pick players: no
// big word for everyone - whoever it picks gets `you` (big, red) and `sub` under it; everyone else near gets `others` (the
// small line only - or nothing), `othersWord` big as well when they have to act (Shared Burden: STAND IN).
// hook: where it picks them - "call" (the attack says so itself: BossMarked), "pick" (BossPickSome), "mark" (BossMarkOn on
// a player), "rain" (BossRainOn), "target" (its target as it's announced - kept until the attack). Fixed texts only.
DungeonCartoon.BossTargetCfg <- {
    cl_boulders  = { hook = "call", you = "BOULDERS ON YOU - GET OUT", sub = "Get out of your red ring!", others = "Boulders on others - keep clear of their rings" }
    cl_burden    = { hook = "mark", you = "THE METEOR IS ON YOU - STAY PUT", sub = "Hold still - your team stands in your ring",
                     othersWord = "STAND IN", others = "Stand in the marked one's ring - share the meteor!" }
    hs_judge     = { hook = "call", you = "YOU ARE MARKED - RUN", sub = "He leaps at you - get away from the others!", others = "Someone is marked - keep clear of them" }
    hs_mass      = { hook = "call", you = "AN AXE SWINGS AT YOU - TIME IT", sub = "Step off its lane - or cross between swings!", others = "Pendulums swing - cross their lanes between swings" }
    tf_blood     = { hook = "call", you = "YOU'RE BLEEDING - LEAD IT AWAY", sub = "Your blood trail hurts your team - run it to the edge!", others = "Keep out of the blood trails" }
    hs_shackles  = { hook = "mark", you = "YOU ARE CHAINED - STAY CLOSE", sub = "Stay close to your chain partner!" }
    tf_shadows   = { hook = "call", you = "YOU ARE MARKED - GET OUT", sub = "His phantoms strike your ring - leave it!", others = "Others are marked - keep clear of their rings" }
    tf_leech     = { hook = "mark", you = "LEECHED - RUN", sub = "Run far away to snap the leech!" }
    fg_prison    = { hook = "pick", you = "YOU ARE MARKED - GET OUT", sub = "Leave your ring before it freezes!", others = "Others are marked - keep clear of their rings" }
    fg_spikes    = { hook = "pick", you = "SPIKES CHASE YOU - DODGE", sub = "Sidestep the ice spikes!" }
    bk_daggers   = { hook = "pick", you = "BLADES AT YOU - DODGE", sub = "Keep strafing!" }
    bk_legion    = { hook = "pick", you = "A GHOST KNIGHT ON YOU - GET BEHIND IT", sub = "It slashes everything in FRONT of it!" }
    bk_challenge = { hook = "target", you = "YOU ARE CHALLENGED - FIGHT", sub = "Duel him in the circle - don't leave it!", others = "A duel - stay OUT of the circle" }
    bk_oath      = { hook = "mark", you = "YOU ARE SWORN - HIT HIM", sub = "Hit him in time - or pay for it!" }
    ck_laser     = { hook = "pick", you = "THE LASER IS ON YOU - RUN", sub = "The red dot chases you - keep running!" }
    ck_arc       = { hook = "pick", you = "YOU ARE CHARGED - SPREAD OUT", sub = "It chains - get away from your team!", others = "Keep away from the charged ones" }
    dl_doom      = { hook = "pick", you = "YOU WILL EXPLODE - SPREAD OUT", sub = "Get away from everyone!", others = "Keep away from the marked" }
    dl_cursefire = { hook = "mark", you = "YOU ARE CURSED - SPREAD OUT", sub = "It spreads to anyone near you!", others = "Keep away from the cursed one" }
    dl_comet     = { hook = "target", you = "THE COMET HUNTS YOU - RUN", sub = "Lead it away from the others!" }
    dl_geyser    = { hook = "rain", you = "MAGMA UNDER YOU - GET OUT", sub = "Move off your ring!" }
    dl_pillars   = { hook = "pick", you = "FIRE UNDER YOU - GET OUT", sub = "Move off the glow!" }
    bm_pounce    = { hook = "target", you = "SHE POUNCES ON YOU - GET OUT", sub = "Move off your ring!" }
    bm_web       = { hook = "pick", you = "A WEB LINE ON YOU - SIDESTEP", sub = "Get off the red line or be stuck!" }
    bm_pools     = { hook = "pick", you = "ACID ON YOU - GET OUT", sub = "Leave your ring!" }
    mk_glare     = { hook = "pick", you = "LEASHED - GET CLOSE TO IT", sub = "Far away when it snaps tight, you're yanked in!" }
    dr_bolt      = { hook = "pick", you = "BOLTS AT YOU - TAKE COVER", sub = "Break its line of sight!" }
    dr_pools     = { hook = "pick", you = "YOU ARE DROWNING - PAIR UP", sub = "Stand next to another human to share air!",
                     others = "Someone is drowning - stand next to them" }
    fw_hail      = { hook = "pick", you = "ICICLES AT YOU - SIDESTEP", sub = "Get off the red line!" }
    tock_rockets = { hook = "pick", you = "A ROCKET HUNTS YOU - RUN", sub = "Outrun it or lead it into a wall!", others = "Keep clear of the hunted" }
    ew_spit      = { hook = "pick", you = "MAGMA ON YOU - GET OUT", sub = "Leave your ring!" }
    fw_wall      = { hook = "pick", you = "ICE WALL ON YOU - GET OUT", sub = "Get off the red line!" }
}

// (2026-10-20 - the user: "An attack card before each arena fight: during the hold countdown, show the boss's 3-4 signature
// attacks with what to do against each. Fixed text, so it's safe for the string table.") The boss's name, then a line an
// attack: "its name - ITS WORD: what to do" (BossWords / BossUltWords - the same word its callout shows). "ult" = its
// ultimate. One fixed text a boss; at most 5 lines (centre text: taller gets cut below 1080p).
DungeonCartoon.BossCards <- {
    unarmed       = [["cl_quake", "each ring"], ["cl_rings", "a ring, move with it"], ["cl_burden", "share the hit"], ["ult", null]]
    onehand       = [["hs_judge", "if it's you"], ["hs_guillotine", "under the blade"], ["hs_bell", "from him"], ["hs_shackles", "to your partner"]]
    dual          = [["tf_necros", "they heal him"], ["tf_leech", "far, to snap it"], ["tf_bath", "an island"], ["ult", "the blades"]]
    frost         = [["fg_breath", "him"], ["fg_prison", "of your ring"], ["fg_tomb", "free them"], ["ult", "behind a wall or pillar"]]
    knight        = [["bk_riposte", "not his front"], ["bk_challenge", "of the duel"], ["bk_oath", "if you're sworn"], ["ult", null]]
    clanker       = [["ck_grid", "squares"], ["ck_arc", "it chains"], ["ck_capacitor", "it hits back"], ["ck_saws", "them"]]
    demon         = [["dl_circles", "close them"], ["dl_doom", "you explode"], ["dl_breath", "him"], ["ult", "a pillar"]]
    broodmother   = [["bm_venom", "her"], ["bm_cocoon", "free them"], ["bm_swarm", null], ["ult", "then away from her landing"]]
    mimic_king    = [["mk_tongue", "of the red line"], ["mk_hoard", null], ["mk_crown", "it comes back"], ["ult", "chest"]]
    drowned_lich  = [["dr_air", "an air pocket"], ["dr_pools", "next to someone"], ["dr_ward", "the totems"], ["ult", null]]
    hollow_knight = [["hk_riposte", "while he glows"], ["hk_plunge", "each wave"], ["hk_echo", "it repeats"], ["ult", "it glows"]]
    ember_wyrm    = [["ew_breath", "it"], ["ew_coil", "the closing ring"], ["ew_erupt", "between the arms"], ["ult", "never stand still"]]
    frost_witch   = [["fw_shards", null], ["fw_freeze", "free them"], ["fw_mirror", null], ["ult", "the blinking one"]]
    snowbeast     = [["sn_breath", "it"], ["sn_roll", "the red line"], ["sn_presents", "the presents"], ["ult", "in each wall"]]
    orc_warchief  = [["ow_rush", "the red line"], ["ow_fissure", "your red line"], ["ow_axe", "it - twice, it comes back"], ["ult", "of each red line"]]
}
DungeonCartoon.BossCardCfg <- { on = true, delay = 2.5, hold = 7.0, y = 0.30, channel = 4, color = "255 235 200" }

// The action word of attack `id` (BossWords), or null (none: its name shows, as before).
function DungeonCartoon::BossWordOf(id)
{
    return (("BossWords" in DungeonCartoon) && (id in DungeonCartoon.BossWords)) ? DungeonCartoon.BossWords[id] : null
}

// The action word of ultimate `u` of a boss of kind `kind` (BossUltWords), or null.
function DungeonCartoon::BossUltWordOf(kind, u)
{
    local key = ("fn" in u) ? kind + "_" + u.fn : kind
    return (("BossUltWords" in DungeonCartoon) && (key in DungeonCartoon.BossUltWords)) ? DungeonCartoon.BossUltWords[key] : null
}

// (2026-10-20) Attack `id` of boss `s` has picked `marked` (BossTargetCfg): each of them - once an attack - gets its
// warning big on their own screen; everyone else near gets the small line (or nothing), a moment later.
function DungeonCartoon::BossMarked(s, id, marked)
{
    if (!("BossTargetCfg" in DungeonCartoon) || !(id in DungeonCartoon.BossTargetCfg) || s == null || s.dead || !s.h.IsValid())
        return
    local t = DungeonCartoon.BossTargetCfg[id]
    if (!("markId" in s) || s.markId != id || !("markSeen" in s))
    {
        s.markId <- id
        s.markFrom <- Time()
        s.markSeen <- {}
        s.markOthers <- false
    }
    local fresh = []
    foreach (p in marked)
        if (p != null && p.IsValid() && !(p in s.markSeen))
        {
            s.markSeen[p] <- true
            fresh.append(p)
        }
    local gc = DungeonCartoon.GuideCfg
    if (!gc.callouts || DungeonCartoon.CutsceneOn)
        return
    local hold = DungeonCartoon.BossCfg.announceLead + 2.2
    foreach (p in fresh)
    {
        if (DungeonCartoon.IsBot(p) || (p.entindex() in DungeonCartoon.CalloutsOff))
            continue   // (!dc callouts off: the attack's own centre line still tells them)
        DungeonCartoon.ScreenText(p, 3, t.you, gc.ultColor, -1, gc.calloutY, hold, 0.05, 0.6)
        DungeonCartoon.ScreenText(p, 2, t.sub, "255 255 255", -1, gc.hintY, hold, 0.05, 0.6)
        if (gc.sound)
            DungeonCartoon.SoundToPlayer(gc.calloutSound, p, 0.8, 85)
    }
    if (s.markOthers || !("others" in t))
        return
    s.markOthers = true
    // (a moment later: an attack can pick more in the same moment - Shackles' pairs, one at a time)
    local ser = DungeonCartoon.RoundSerial
    DungeonCartoon.Later(0.05, function() {
        if (DungeonCartoon.RoundSerial != ser || s.dead || !s.h.IsValid() || DungeonCartoon.CutsceneOn)
            return
        local seen = ("markSeen" in s) ? s.markSeen : {}
        foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
        {
            if ((p in seen) || DungeonCartoon.IsBot(p) || (p.entindex() in DungeonCartoon.CalloutsOff))
                continue
            // the big word only when they have to act too (Shared Burden: STAND IN) - else the small line under a blank
            DungeonCartoon.ScreenText(p, 3, ("othersWord" in t) ? t.othersWord : " ", gc.calloutColor, -1, gc.calloutY, hold, 0.05, 0.6)
            DungeonCartoon.ScreenText(p, 2, t.others, "255 255 255", -1, gc.hintY, hold, 0.05, 0.6)
        }
    })
}

// Where the attacks pick players (kind: "pick" BossPickSome, "mark" BossMarkOn, "rain" BossRainOn): while boss `s`'s
// announced targeted attack starts (BossAnnounce: from its lead on, a moment), the players it picks there are warned.
function DungeonCartoon::BossMarkHook(s, kind, who)
{
    if (s == null || !("markId" in s) || s.markId == null || !("BossTargetCfg" in DungeonCartoon))
        return
    local tc = DungeonCartoon.BossTargetCfg
    if (!(s.markId in tc) || tc[s.markId].hook != kind)
        return
    local now = Time()
    if (now < s.markFrom - 0.1 || now > s.markFrom + 2.5)
        return
    DungeonCartoon.BossMarked(s, s.markId, who)
}

// The attack card of a boss of kind `kind`: its name, then "Attack - WORD: what to do" a line (BossCards). Always the same
// text for a kind (the string pool sees it once); null when it has none.
function DungeonCartoon::BossCardText(kind)
{
    if (!("BossCards" in DungeonCartoon) || !(kind in DungeonCartoon.BossCards) || !(kind in DungeonCartoon.BossTypes))
        return null
    local bt = DungeonCartoon.BossTypes[kind]
    local txt = bt.name.toupper()
    foreach (e in DungeonCartoon.BossCards[kind])
    {
        local name = null, word = null
        if (e[0] == "ult")
        {
            if ("ult" in bt)
            {
                name = bt.ult.name
                word = DungeonCartoon.BossUltWordOf(kind, bt.ult)
            }
        }
        else if (e[0] in DungeonCartoon.BossMoves)
        {
            name = DungeonCartoon.BossMoves[e[0]].name
            word = DungeonCartoon.BossWordOf(e[0])
        }
        if (name != null && word != null)
            txt += "\n" + name + " - " + word + ((e[1] != null) ? ": " + e[1] : "")
    }
    return txt
}

// (2026-10-20) The card on everyone's screen while the hold before the fight counts down (an arena: RoomEnter; a secret
// lair: SecretBossEnter) - after the room's name has had its moment.
function DungeonCartoon::BossCardShow(kind)
{
    local cc = DungeonCartoon.BossCardCfg
    if (!cc.on || !DungeonCartoon.GuideCfg.callouts)
        return false
    local txt = DungeonCartoon.BossCardText(kind)
    if (txt == null)
        return false
    local ser = DungeonCartoon.RoundSerial
    DungeonCartoon.Later(cc.delay, function() {
        if (DungeonCartoon.RoundSerial != ser || DungeonCartoon.CutsceneOn)
            return
        DungeonCartoon.ScreenText(null, cc.channel, txt, cc.color, -1, cc.y, cc.hold, 0.3, 1.0)
    })
    return true
}

DungeonCartoon.BossSounds <- {
    roar   = DC_Sfx("boss_roar", 3)
    impact = DC_Sfx("ground_slam", 2)
    swing  = DC_Sfx("whoosh_big", 2)
    hit    = DC_Sfx("hit_heavy", 3)
    block  = DC_Sfx("block_clang")
    step   = DC_Sfx("bs_bone_step", 2) // (every boss's own set: BossSoundSets, Bosses2.nut)
    shove  = DC_Sfx("shove")
    erupt  = DC_Sfx("rock_hit", 3)
    death  = DC_Sfx("bs_bone_death")
    bell   = DC_Sfx("amb_bell")    // (the Headsman's bell - The Bell Tolls)
}

// -----------------------------------------------------------------------
// The three bosses. attacks: id, w = how often it's picked, min/max = the
// distance to its target it's used at, cd = cooldown, phase = unlocked from
// (0 = from the start); any = true: it's used on ANY human in that range, not
// just the one it's fighting - the gap-closers go for whoever hangs back;
// when = "X": only while BossWhen_X(s) says so.
// phases: at = health fraction it starts at.
// -----------------------------------------------------------------------
DungeonCartoon.BossTypes <- {
    unarmed = {
        name = "The Bone Colossus", short = "BONE COLOSSUS"
        intro = "WHO DARES WAKE THE COLOSSUS?"
        model = "models/dungeon_cartoon_models/characters/skeleton_boss_unarmed.mdl"
        hpBase = 325.0, hpPerHuman = 292.5   // alone: hpBase; + hpPerHuman for every other human alive when it rises
        // (2026-10-18 - the user: "make all the skeleton bosses a lot less hard - it's stage 1 because you are fighting 3 bosses
        // in 1 stage"): stage 1's three bosses x0.65 health (was 500 / 450) and x0.7 damage on humans (BossHurt)
        dmgScale = 0.7
        scale = 1.0, radius = 48.0, height = 150.0
        speed = 150.0
        keepDist = 120.0                  // walks up to this close before swinging
        gap = [1.4, 2.4]                  // seconds of pause between attacks
        idle = "idle_a", walk = "walking_a", run = "running_a", ready = "melee_unarmed_idle"
        hit = "hit_a", death = "death_a", deathPose = "death_a_pose"
        attacks = [
            { id = "cl_punch",  w = 3, min = 0.0,   max = 170.0,  cd = 0.0,  phase = 0 }
            { id = "cl_kick",   w = 2, min = 0.0,   max = 170.0,  cd = 5.0,  phase = 0 }
            { id = "cl_smash",  w = 2, min = 0.0,   max = 380.0,  cd = 9.0,  phase = 0 }
            { id = "cl_charge", w = 3, min = 280.0, max = 1400.0, cd = 8.0,  phase = 0, any = true }
            { id = "cl_boulder",  w = 3, min = 400.0, max = 1500.0, cd = 7.0,  phase = 0, any = true }
            { id = "cl_rockfall", w = 3, min = 0.0,   max = 1200.0, cd = 13.0, phase = 0 }
            { id = "cl_quake",    w = 3, min = 0.0,   max = 1400.0, cd = 15.0, phase = 0 }
            { id = "cl_boulders", w = 3, min = 0.0,   max = 1500.0, cd = 12.0, phase = 0 }
            { id = "cl_grab",     w = 3, min = 0.0,   max = 200.0,  cd = 12.0, phase = 0 }
            { id = "cl_delay",    w = 3, min = 0.0,   max = 300.0,  cd = 9.0,  phase = 0 }
            { id = "cl_cage",    w = 2, min = 0.0, max = 350.0,  cd = 24.0, phase = 1 }
            { id = "cl_burden",  w = 3, min = 0.0, max = 1600.0, cd = 18.0, phase = 0, crowd = 5 }
            { id = "cl_spires",  w = 3, min = 0.0, max = 800.0,  cd = 13.0, phase = 0 }
            { id = "cl_femurs",  w = 3, min = 0.0, max = 600.0,  cd = 16.0, phase = 0 }
            { id = "cl_tantrum", w = 3, min = 0.0, max = 500.0,  cd = 12.0, phase = 0 }
            { id = "cl_rings",   w = 3, min = 0.0, max = 3000.0, cd = 20.0, phase = 0 }
        ]
        phases = [
            { at = 0.5, scale = 1.2, speed = 1.3, gap = 0.7, rate = 1.1, color = "255 170 140",
              shout = "ENOUGH! I WILL GRIND YOUR BONES TO DUST!" }
            { at = 0.25, scale = 1.35, speed = 1.45, gap = 0.55, rate = 1.25, color = "255 120 80", glow = "255 90 20",
              shout = "I... AM... THE MOUNTAIN!" }
        ]
        // ULTIMATE (at its phase change): green circles around the arena that slowly
        // ORBIT him - everyone outside one when his fists come down gets it. Quick
        // rounds, one after another; the circles turn the other way each round.
        ult    = { name = "Earthshatter", hint = "the floor cracks out from him - stand BETWEEN the cracks, and move when they turn!",
                   // (2026-12-20 - the user: "you stand in a circle and follow it as it spins - that sucks") he slams and
                   // the floor cracks out from him in straight lines (spokes), then erupts; each slam the lines turn by
                   // about half a gap - the last safe wedge is the next crack: step sideways every time. Under him too.
                   // (2026-12-21 - the user: "dont cover the entire arena") each crack runs on to the wall, up to `reach`
                   r0 = 150.0, length = 1150.0, reach = 3200.0, maxBars = 30, half = 48.0, push = 650.0, scale = 1.45, tired = 2.0, gap = 0.6,
                   phases = [null, { times = [3.8, 3.4, 3.2],      spokes = 6, damage = 38.0 },
                                   { times = [3.4, 3.1, 2.9, 2.7], spokes = 8, damage = 48.0 }] }
        // Crushing Grab: grabs someone in front and holds them up - the others have
        // to hit him (breakFrac x his health) to make him drop them, or he slams them.
        grab   = { at = 0.45, range = 210.0, angle = 55.0, hold = 2.2, breakFrac = 0.03, damage = 35.0, toss = 900.0, lift = 450.0 }   // (2026-10-18: x0.7 - was 50; not through BossHurt)
        // Delayed Slam: fists up... and he HOLDS it (a random while), then slams fast.
        delay  = { at = 0.60, holdFrom = 0.30, hold = [0.5, 1.8], fast = 1.6, radius = 280.0, damage = 34.0, push = 650.0 }
        punch  = { range = 170.0, angle = 60.0, damage = 18.0, push = 450.0, at = 0.40 }
        kick   = { range = 185.0, angle = 50.0, damage = 22.0, push = 700.0, at = 0.45 }
        smash  = { radius = 380.0, radius2 = 620.0, damage = 30.0, push = 550.0, at = 0.60 } // jump over the shockwave
        charge = { windup = 0.9, speed = 650.0, time = 1.6, damage = 25.0, push = 700.0, width = 90.0, crashStun = 2.2 }
        boulder  = { at = 0.40, speed = 750.0, arc = 260.0, radius = 170.0, damage = 28.0, push = 500.0 }  // lobbed at someone far away
        reach    = { radius = 110.0, damage = 16.0, push = 300.0, color = "200 140 60", fx = "fireball_impact", sound = "impact", name = "falling rocks" }
        // (2026-12-21 - the user: "a lot of the regular bosses, they just have these rings" - Rockfall was a rock under everyone)
        // Toppling Pillars: bone pillars burst up beside some of them, then topple along a line (shown) - step off it
        rockfall = { at = 0.60, pillars = [2, 3, 4], perHumans = 6, max = 7, side = 200.0, rise = 0.9, fall = 0.9, length = 560.0,
                     width = 80.0, damage = 24.0, push = 380.0, color = "235 225 195" }
        quake    = { at = 0.60, rings = 3, gap = 0.6, speed = 520.0, reach = 1400.0, width = 55.0, damage = 18.0, push = 350.0, // rings rolling out over the whole arena - jump each
                     points = 16, color = "255 120 20", beamWidth = 14.0 } // each ring: a glowing line through `points` glows (no particles - cheap and easy to see)
        boulders = { at = 0.40, min = 2, max = 8, perHumans = 4, stagger = 0.15 } // several at once: 1 per perHumans humans (min..max); the rest from `boulder`
        // Bone Cage: bone walls round him (radius) - inside, you can't get out; outside, you can't get in
        cage    = { warn = 1.2, radius = 430.0, time = [5.0, 6.0, 7.0], push = 420.0, damage = 6.0, color = "235 225 200", points = 20 }
        // Shared Burden: a meteor on the marked one - its damage split between everyone in the ring (at least minEach)
        burden  = { mark = 3.2, radius = 190.0, damage = 110.0, minEach = 14.0, push = 350.0, color = "255 220 40" }
        // Bone Spires: the outer ring (inner..outer) erupts, then the middle (or the other way round)
        spires  = { inner = 270.0, outer = 760.0, warn = 1.3, gap = 0.9, damage = 26.0, push = 450.0, outerColor = "255 50 30", innerColor = "255 50 30" }
        // Orbiting Femurs: bones circling him (they follow him) for `time` s
        femurs  = { count = [3, 3, 4], radius = 230.0, spin = 130.0, time = 6.5, hitR = 60.0, every = 0.7, damage = 15.0, push = 420.0, color = "245 235 205" }
        // (2026-12-22 - the user: "the skeleton boss that had the circle spinning around. What if you had to stay in that circle to
        // avoid being damaged?") Shifting Ground (a regular attack - the ultimate stays Earthshatter): yellow rings round him that
        // slowly CIRCLE him (orbit: degrees a second - ~150 u/s at 500 out, a walk); outside all of them when the floor breaks:
        // hurt every `every` s. More rings with more humans (one per perHumans, count..max).
        rings   = { count = [2, 3, 3], perHumans = 5, max = 7, radius = 140.0, ring = [320.0, 600.0], orbit = [16.0, 19.0, 22.0],
                    warn = 2.2, time = 3.5, every = 0.5, damage = 10.0, slow = 0.75, color = "255 220 40", fx = "shockwave_b",
                    msg = "STAND IN A YELLOW RING - MOVE WITH IT", outMsg = "OUT OF THE RING - GET IN ONE!", cast = "roar", anim = "melee_unarmed_idle" }
        // Tantrum: rocks come down all round him for `time` s (half on people near him)
        tantrum = { time = 3.2, every = 0.17, range = 560.0, radius = 95.0, delay = 0.65, damage = 15.0, push = 300.0 }
    }

    onehand = {
        name = "The Headsman", short = "THE HEADSMAN"
        intro = "THE BLOCK AWAITS. KNEEL."
        model = "models/dungeon_cartoon_models/characters/skeleton_boss.mdl"
        hpBase = 396.5, hpPerHuman = 325.0   // (2026-10-18: x0.65 - was 610 / 500)
        dmgScale = 0.7
        scale = 1.0, radius = 50.0, height = 155.0
        speed = 170.0
        keepDist = 150.0
        gap = [1.1, 2.0]
        idle = "idle_a", walk = "walking_a", run = "running_a", ready = "idle_a"
        hit = "hit_a", death = "death_a", deathPose = "death_a_pose"
        attacks = [
            { id = "hs_slash", w = 3, min = 0.0,   max = 210.0,  cd = 0.0,  phase = 0 }
            { id = "hs_stab",  w = 2, min = 120.0, max = 300.0,  cd = 4.0,  phase = 0 }
            { id = "hs_guard", w = 2, min = 0.0,   max = 500.0,  cd = 14.0, phase = 0 }
            { id = "hs_leap",  w = 3, min = 300.0, max = 1300.0, cd = 9.0,  phase = 0, any = true }
            { id = "hs_whirl", w = 2, min = 0.0,   max = 600.0,  cd = 12.0, phase = 1 }
            { id = "hs_axe",   w = 3, min = 300.0, max = 1000.0, cd = 8.0,  phase = 0, any = true }
            { id = "hs_wave",  w = 2, min = 150.0, max = 750.0,  cd = 7.0,  phase = 0 }
            { id = "hs_judge", w = 3, min = 0.0,   max = 1500.0, cd = 16.0, phase = 1 }
            { id = "hs_mass",  w = 3, min = 0.0,   max = 1500.0, cd = 18.0, phase = 1 }
            { id = "hs_storm", w = 3, min = 0.0,   max = 1000.0, cd = 12.0, phase = 0 }
            { id = "hs_blood", w = 3, min = 0.0,   max = 800.0,  cd = 30.0, phase = 0, when = "NotBuffed" }
            { id = "hs_chain", w = 3, min = 450.0, max = 1300.0, cd = 12.0, phase = 0, any = true }
            { id = "hs_guillotine", w = 3, min = 0.0, max = 1300.0, cd = 13.0, phase = 0 }
            { id = "hs_shackles", w = 2, min = 0.0, max = 1600.0, cd = 22.0, phase = 1, when = "TwoHumans" }
            { id = "hs_spiral",  w = 3, min = 0.0, max = 900.0,  cd = 14.0, phase = 0 }
            { id = "hs_bell",    w = 3, min = 0.0, max = 2000.0, cd = 18.0, phase = 0, crowd = 6 }
            { id = "hs_reap",    w = 3, min = 0.0, max = 330.0,  cd = 9.0,  phase = 0 }
        ]
        phases = [
            { at = 0.6,  scale = 1.15, speed = 1.15, gap = 0.8, rate = 1.1,  color = "255 150 150", glow = "255 40 20",
              shout = "YOUR HEADS WILL LINE MY WALLS!" }
            { at = 0.25, scale = 1.3,  speed = 1.25, gap = 0.6, rate = 1.25, color = "255 110 110", glow = "255 20 0",
              shout = "KNEEL... AND BE JUDGED!" }
        ]
        slash = { range = 205.0, angle = 75.0, damage = 25.0, push = 500.0, at = 0.42 }
        stab  = { range = 270.0, angle = 22.0, damage = 32.0, push = 600.0, at = 0.45, lunge = 160.0 }
        guard = { hold = 2.5, blocked = 0.2, frontAngle = 70.0, riposte = { range = 230.0, angle = 95.0, damage = 40.0, push = 750.0, at = 0.40 } }
        leap  = { windup = 0.5, flight = 1.1, height = 320.0, radius = 260.0, damage = 35.0, push = 600.0, chain = [1, 2, 3] } // leaps per phase
        whirl = { time = 3.0, spin = 900.0, speed = 220.0, every = 0.35, radius = 190.0, damage = 10.0, push = 350.0, dizzy = 1.0 }
        reach = { radius = 110.0, damage = 18.0, push = 350.0, color = "255 70 40", fx = "fireball_impact", sound = "block", name = "spectral axes" }
        // ULTIMATE: Condemned Souls kneel around the arena, chained to him - destroy
        // them all in time, or his axe falls on everyone (harder the more are left).
        ult   = { name = "The Execution", hint = "destroy the Condemned Souls before the axe falls!",
                  souls = 3, perHumans = 6, maxSouls = 6, hpBase = 13.5, hpPerHuman = 5.625,   // (round 48: -55%, then halved again - the user: "way too much at the end" - shipped 60 + 25)
                  ring = 550.0, perSoul = 10.0, push = 600.0, tired = 2.5, color = "255 60 60",
                  // harder at every phase: less time, an extra soul, tougher - and they heal
                  // back (regen x their health a second) if nobody hits them for a moment
                  phases = [null, { time = 15.0, extra = 0, hpMul = 1.0, regen = 0.0,  damage = 30.0 },
                                  { time = 12.0, extra = 1, hpMul = 1.0, regen = 0.05, damage = 40.0 }] }   // (hpMul was 1.3)
        // Bloodflame Blade: his axe burns red for `time` - every hit on you builds
        // BLEED (+bleed, draining `decay` a second); at 100: HEMORRHAGE (burst damage).
        bloodflame = { time = 15.0, cast = 1.2, bleed = 35.0, decay = 10.0, burst = 17.5, color = "255 30 30" }   // (2026-10-18: burst x0.7 - was 25)
        // Chain of Judgment: a spectral chain at someone hanging back - caught: yanked
        // to him, and a slash waiting for them.
        chain = { at = 0.40, speed = 1600.0, range = 1300.0, radius = 70.0, pull = 1100.0, lift = 260.0, slash = 0.55,
                  damage = 28.0, push = 500.0, color = "255 60 60" }
        axe   = { at = 0.40, speed = 850.0, range = 950.0, radius = 75.0, damage = 22.0, push = 450.0 }            // out and back
        wave  = { at = 0.42, speed = 1100.0, length = 750.0, width = 75.0, damage = 24.0, push = 400.0, fan = [0, 0, 30.0] } // along the ground - jump it (last phase: three)
        mass  = { mark = 1.5, swing = 4.8, period = 1.7, span = 520.0, height = 430.0, radius = 80.0, min = 2, max = 5, perHumans = 5, damage = 30.0, push = 450.0,
                  every = 0.6, color = "255 60 40" }   // (2026-12-21: Pendulum Axes - an axe swings to and fro across a lane through each judged one; was a ring under each)
        storm = { axes = 3, fan = 50.0 }                                                                        // three boomerangs (the rest from `axe`)
        judge = { mark = 3.0, windup = 0.4, flight = 0.9, height = 360.0, radius = 150.0, damage = 55.0, push = 800.0 } // the marked one has to get out of the way
        // Guillotine: a blade at neck height sweeps out from him - crouched, it goes over you
        guillotine = { warn = 1.3, speed = 560.0, length = 1500.0, width = 1300.0, z = 58.0, depth = 60.0, damage = 34.0, push = 250.0, color = "255 60 60" }
        // Shackles: pairs of humans chained together for `time` s - further apart than `max`: both are hurt
        shackles = { pairs = [1, 2, 3], time = 6.0, max = 300.0, every = 0.5, damage = 8.0, color = "255 220 40" }
        // Axe Spiral: `arms` spiralling arms of falling axes, out from where he stands
        spiral  = { arms = [2, 3, 3], count = 12, start = 140.0, step = 80.0, turn = 0.42, every = 0.11, delay = 0.9, radius = 90.0, damage = 22.0, push = 350.0 }
        // The Bell Tolls: everyone looking at him (within `cone` deg) when it tolls is stunned and hurt
        bell    = { tolls = [1, 2, 3], warn = 1.6, gap = 1.3, cone = 60.0, stun = 1.5, damage = 16.0, color = "255 230 120" }
        // Double Reap: the half in front of him, then the half behind
        reap    = { range = 340.0, warn = 0.9, gap = 0.6, damage = 30.0, push = 550.0 }
    }

    dual = {
        name = "The Twin-Fang Warlord", short = "TWIN-FANG WARLORD"
        intro = "YOUR BLOOD WILL SING ON MY BLADES!"
        model = "models/dungeon_cartoon_models/characters/skeleton_boss_2hand.mdl"
        hpBase = 468.0, hpPerHuman = 357.5   // (2026-10-18: x0.65 - was 720 / 550)
        dmgScale = 0.7
        scale = 1.05, radius = 52.0, height = 160.0
        speed = 190.0
        keepDist = 150.0
        gap = [0.9, 1.6]
        idle = "idle_a", walk = "walking_a", run = "running_a", ready = "idle_a"
        hit = "hit_a", death = "death_a", deathPose = "death_a_pose"
        attacks = [
            { id = "tf_slash",   w = 3, min = 0.0,   max = 215.0,  cd = 0.0,  phase = 0 }
            { id = "tf_combo",   w = 2, min = 0.0,   max = 260.0,  cd = 5.0,  phase = 0 }
            { id = "tf_cata",    w = 3, min = 150.0, max = 1000.0, cd = 8.0,  phase = 0, any = true }
            { id = "tf_dance",   w = 3, min = 0.0,   max = 1600.0, cd = 13.0, phase = 1 }
            { id = "tf_tempest", w = 4, min = 0.0,   max = 900.0,  cd = 18.0, phase = 2 }
            { id = "tf_barrage", w = 3, min = 250.0, max = 1200.0, cd = 7.0,  phase = 0, any = true }
            { id = "tf_vortex",  w = 3, min = 0.0,   max = 700.0,  cd = 14.0, phase = 1 }
            { id = "tf_shadows", w = 3, min = 0.0,   max = 1500.0, cd = 16.0, phase = 2 }
            { id = "tf_blood",   w = 3, min = 0.0,   max = 1400.0, cd = 14.0, phase = 0 }
            { id = "tf_water",   w = 4, min = 0.0,   max = 700.0,  cd = 22.0, phase = 1 }
            { id = "tf_necros",  w = 6, min = 0.0,   max = 3000.0, cd = 40.0, phase = 1, when = "NoNecros" }   // (2026-10-18: was 25)
            { id = "tf_cross",   w = 3, min = 0.0,   max = 950.0,  cd = 11.0, phase = 0 }
            { id = "tf_leech",   w = 3, min = 0.0,   max = 900.0,  cd = 16.0, phase = 0, crowd = 6 }
            { id = "tf_blink",   w = 3, min = 200.0, max = 1500.0, cd = 12.0, phase = 0, any = true }
            { id = "tf_bath",    w = 2, min = 0.0,   max = 1500.0, cd = 22.0, phase = 1 }
            { id = "tf_orbs",    w = 2, min = 0.0,   max = 3000.0, cd = 26.0, phase = 1 }
        ]
        phases = [
            { at = 0.66, scale = 1.15, speed = 1.15, gap = 0.8, rate = 1.1, color = "255 130 130",
              shout = "TWO FANGS... ONE HUNGER!" }
            { at = 0.33, scale = 1.3,  speed = 1.3,  gap = 0.6, rate = 1.2, color = "255 90 90", glow = "255 0 40", skin = 1,
              shout = "BLEED FOR ME!" }
        ]
        slash   = { range = 215.0, angle = 80.0, damage = 25.0, push = 500.0, at = 0.40 }
        combo   = { range = 205.0, angle = 70.0, damage = 15.0, hits = [0.25, 0.50, 0.78], push = [250.0, 250.0, 650.0], lunge = 70.0 }
        // Cataclysm Slam: a WIDE lane (halfWidth either side) - he tracks you while he
        // winds up, the lane only shows `lock` s before it lands, then erupts almost at once.
        cata    = { length = 950.0, halfWidth = 130.0, spacing = 110.0, delay = 0.025, damage = 35.0, push = 500.0, at = 0.55,
                    lock = 0.8, turn = 220.0, fan = [0, 0, 35.0] } // side lanes per phase (0 = one lane)
        // Waterfowl Dance: he rises... then flurries - dashes onto someone and a storm of
        // cuts around him, again and again. Get FAR away.
        water   = { flurries = [0, 2, 3], rise = 1.0, gap = 1.0, dash = 0.25, flurry = 0.55, every = 0.1, radius = 210.0,
                    damage = 5.0, push = 120.0, warn = 450.0, tired = 1.0 }
        // Scarlet Thirst: from this phase, every hit he lands heals him (heal x his health).
        thirst  = { from = 1, heal = 0.004, minDamage = 10.0, every = 1.0 } // (a real hit - not a flurry's cuts - once a second per person)
        selfHealCap = 0.15  // (2026-10-18 - the user: "cap that too") his own healing - Thirst, Leech, Bloodbath, Orbs - together at most 15% of his max health a fight (BossSelfHeal)
        dance   = { dashes = 3, mark = 0.55, dash = 0.25, radius = 170.0, damage = 30.0, push = 550.0, rest = 0.3 }
        reach   = { radius = 110.0, damage = 18.0, push = 350.0, color = "200 0 30", fx = "fireball_impact", sound = "erupt", name = "blood spikes" }
        // ULTIMATE: blood blades spin out from him across the arena - jump them as
        // they sweep past. They speed up, and turn back halfway.
        ult     = { name = "Crimson Eclipse", hint = "JUMP the blood blades as they sweep past!",
                    time = 11.0, length = 1100.0, grow = 1.2, width = 36.0,
                    spinUp = 1.6, reverseAt = 0.5, damage = 20.0, push = 450.0, hitEvery = 0.8,
                    scale = 1.4, tired = 2.0, color = "255 20 60",
                    // harder at every phase: more blades, faster - and blood rain on top
                    // (a ring under everyone every `rain` s; 0 = none)
                    rainDelay = 1.2, rainRadius = 100.0, rainDamage = 18.0,
                    // (2026-12-21 - the user: those who stay far away must be reached too) past the blades' reach the blood
                    // rain falls on them every rainFar s, every phase
                    rainFar = 2.0,
                    phases = [null, { blades = 3, spin = 50.0, rain = 0.0 },
                                    { blades = 4, spin = 62.0, rain = 2.5 }] }
        barrage = { at = 0.40, blades = 5, fan = 60.0, speed = 950.0, range = 1100.0, radius = 70.0, damage = 16.0, push = 300.0, volleys = [1, 2, 2],
                    perHumans = 6, maxVolleys = 4 } // + a volley for every perHumans humans (up to maxVolleys), each at a different one
        // (2026-12-21: Hemorrhage - was Blood Rain, rings under a few of them) one in every `perHumans` bleeds: for `time` s they
        // leave pools of blood behind them (every `every` s, each lasting `life`) - the pools hurt EVERYONE ELSE standing in them
        blood   = { perHumans = 8, min = 1, max = 5, warn = 0.8, time = [4.0, 4.5, 5.0], every = 0.35, life = 3.0, radius = 75.0, tick = 0.5,
                    damage = 7.0, slow = 0.8, cap = 60, color = "200 0 30" }
                    // (2026-10-13 - the user: "not every human but every 8th player" - a ring under every human made a crowd's
                    // whole area red, nowhere to run)
        vortex  = { pull = 1.6, range = 750.0, force = 300.0, slam = { radius = 270.0, damage = 40.0, push = 850.0 } }
        shadows = { count = 2, perHumans = 8, maxCount = 6, mark = 0.8, dash = 0.3, radius = 160.0, damage = 25.0, push = 500.0, color = "255 60 60", alpha = 140 }
        // Call of the Dead: Necromancer NPCs rise around him (see the NECROMANCERS section)
        // Everything here grows with the humans alive (so one player can win it):
        // (2026-10-18 - the user: "Too many necromancers are spawning during the warlord boss": count was [0, 2, 3], perHumans 4,
        // castEvery 12, raise [1, 3], maxAlive [2, 4], recall 30; the call's cd 25)
        necros  = { count = [0, 1, 2],      // at most this many, by phase...
                    perHumans = 8,          // ...one per this many humans alive (alone: 1; 9+: 2)
                    ring = 420.0,           // how far from him they rise
                    hpBase = 50.0, hpPerHuman = 10.0,   // (round 48 - the user: "Necromancer npcs have too much hp": was 100 / 20)
                    speed = 150.0,          // (a running human is ~250 - you can catch it)
                    flee = 450.0,           // backs away from any human this close...
                    far = 900.0,            // ...and comes forward if everyone is further than this
                    castEvery = 18.0, firstCast = 3.0,
                    raise = [1, 2], maxAlive = [1, 3], // skeletons per cast / alive at once, each: the first number alone...
                    perSkeleton = 5,        // ...+1 for every this many humans alive, up to the second
                    orderEvery = 3.0,       // re-thinks its skeletons' orders this often
                    guardRange = 400.0,     // a human this close: its skeletons FOLLOW (protect it)
                    heal = 0.0025,          // each one heals him this much of his max health a second while it lives
                    backlash = 0.04,        // killing one hurts HIM this much of his max health (the beam snaps back)
                    recall = 45.0,          // after the last one falls, he can't call more for this long
                    // (2026-10-18 - the user: "a cap for how many they can spawn at one point ... and a CAP for how much HP
                    // they actually can regain to the boss")
                    maxSkeletons = 4,       // all his Necromancers' skeletons alive at once, together (each keeps maxAlive too)
                    healCap = 0.10,         // all his Necromancers together give him back at most this much of his max health a fight
                    beamColor = "150 60 255" }
        tempest = { grow = 1.0, time = 3.5, from = 150.0, to = 420.0, every = 0.3, damage = 10.0, push = 400.0,
                    slam = { radius = 430.0, damage = 35.0, push = 700.0 }, tired = 2.0, scale = 1.45 }
        // Crossfang: two lanes in an X through him erupt; it turns `rot` deg and erupts again (turns by phase)
        cross   = { length = 1000.0, halfWidth = 90.0, warn = 1.0, turns = [1, 2, 2], rot = 45.0, damage = 28.0, push = 450.0 }
        // Blood Leech: leeches on the nearest humans - each drains them and heals him; further than breakAt: it snaps
        leech   = { count = [2, 3, 4], perHumans = 4, range = 900.0, breakAt = 760.0, time = 5.0, every = 0.5, damage = 3.5, heal = 0.0003, color = "200 0 30" }   // (round 48: heal -90% - was 0.003; 2026-10-18: damage x0.7 - was 5)
        // Blink Strike: he vanishes and appears behind someone (a ring at their back first) - again, by phase
        blink   = { count = [2, 3, 4], mark = 0.6, behind = 95.0, radius = 140.0, damage = 26.0, push = 500.0 }
        // Bloodbath: the floor round him floods - only the green islands are dry
        bath    = { radius = 950.0, islands = [4, 3, 3], islandR = 130.0, warn = 2.4, time = 4.0, every = 0.5, damage = 4.9, heal = 0.002, color = "200 0 30", safe = "60 255 60",
                    healCap = 3 }   // (round 48: heals for at most this many humans in the blood a tick - 40 of them healed 64% a cast)
        // Blood Offering: he cuts himself (cost) - orbs drift back to him; a human touching one pops it; one that reaches him heals
        orbs    = { count = [3, 4, 5], perHumans = 6, cost = 0.02, ring = 650.0, speed = 115.0, heal = 0.03, touch = 75.0, life = 12.0, color = "255 30 60" }
    }
}

DC_EveryRound(function() { DungeonCartoon.Bosses         <- {} }) // entindex -> the boss's scope (alive ones and ones mid-death)
DC_EveryRound(function() { DungeonCartoon.ZombiePowers   <- true }) // zombies' class powers (see SetZombiePowers)
DC_EveryRound(function() { DungeonCartoon.ZombiePowersBy <- null }) // "boss" when a boss sealed them (the last one dying unseals)

foreach (k, t in DungeonCartoon.BossTypes)
    PrecacheModel(t.model)
PrecacheModel("sprites/laserbeam.vmt")
foreach (m in ["pillar_decorated", "column", "rocks"]) // (the Knight's standard, the Clanker's coils, the Golem's ice tomb)
    PrecacheModel("models/dungeon_cartoon_models/dungeon/" + m + ".mdl")

::DC_BossUnarmed     <- function() { DungeonCartoon.StartBoss("unarmed") }
::DC_BossOneHand     <- function() { DungeonCartoon.StartBoss("onehand") }
::DC_BossDual        <- function() { DungeonCartoon.StartBoss("dual") }
::DC_KillBosses      <- function() { DungeonCartoon.KillBosses() }
::DC_ZombiePowersOn  <- function() { DungeonCartoon.SetZombiePowers(true) }
::DC_ZombiePowersOff <- function() { DungeonCartoon.SetZombiePowers(false, "map") }

// =============================================================================
// Zombie powers - sealed while a boss lives
// =============================================================================
// Sealed: their class's left click and right click abilities, the command key,
// passives (and passive flags like Bone Armor), movement add-ons (R, hover...),
// the double jump, the class's own jump height and speed. Necromancer
// skeletons crumble. Their model stays; their knife still works as usual.

function DungeonCartoon::PowersOn(data)
{
    return DungeonCartoon.ZombiePowers || data.team != DC_ZOMBIE_TEAM
}

// by: who sealed them ("boss", "map", "admin") - only a boss seal is lifted by the last boss dying.
function DungeonCartoon::SetZombiePowers(on, by = null, announce = true)
{
    if (DungeonCartoon.ZombiePowers == on)
        return

    DungeonCartoon.ZombiePowers   = on
    DungeonCartoon.ZombiePowersBy = on ? null : by

    foreach (idx, d in DungeonCartoon.Players)
    {
        if (d.team != DC_ZOMBIE_TEAM || d.player == null || !d.player.IsValid())
            continue
        if (!on)
        {
            if (d.playingDead)
                DungeonCartoon.StopPlayDead(d, null)
            if (d.moveActive)
            {
                d.moveActive = false
                DungeonCartoon.StopMoveFx(d)
            }
            d.hasteUntil = 0.0
            d.rallyUntil = 0.0
        }
        DungeonCartoon.RefreshBaseSpeed(d)
    }

    if (!on)
    {
        local owners = {}
        foreach (idx, e in DungeonCartoon.Summons)
            if (!("boss" in e) && e.ownerIdx >= 0)
                owners[e.ownerIdx] <- true
        foreach (o, t in owners)
            DungeonCartoon.DespawnSummonsOf(o)
    }

    if (announce)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, on ? "\x0766FF66Zombie powers are back."
            : "\x07FF6666Zombie powers are sealed" + ((by == "boss") ? " while the boss lives." : "."))
}

// =============================================================================
// Starting, ending
// =============================================================================

function DungeonCartoon::BossKind(word)
{
    word = word.tolower()
    if (word == "unarmed" || word == "easy" || word == "colossus" || word == "1")
        return "unarmed"
    if (word == "onehand" || word == "1hand" || word == "1h" || word == "headsman" || word == "medium" || word == "2")
        return "onehand"
    if (word == "dual" || word == "2hand" || word == "dualwield" || word == "warlord" || word == "hard" || word == "3")
        return "dual"
    if (word == "frost" || word == "frostgolem" || word == "golem" || word == "ice" || word == "4")
        return "frost"
    if (word == "knight" || word == "blackknight" || word == "black" || word == "5")
        return "knight"
    if (word == "clanker" || word == "robot" || word == "mech" || word == "6")
        return "clanker"
    if (word == "demon" || word == "demonlord" || word == "lord" || word == "rift" || word == "7")
        return "demon"   // (round 40: Stage 5's - Bosses3.nut)
    if (word == "broodmother" || word == "brood" || word == "spider" || word == "8")
        return "broodmother"   // (round 46: the secret boss - Bosses4.nut)
    // (round 47: the other secret bosses - Bosses4.nut)
    if (word == "lich" || word == "drowned" || word == "drownedlich" || word == "drowned_lich" || word == "9")
        return "drowned_lich"
    if (word == "witch" || word == "frostwitch" || word == "frost_witch" || word == "icequeen" || word == "10")
        return "frost_witch"
    if (word == "wyrm" || word == "emberwyrm" || word == "ember_wyrm" || word == "dragon" || word == "serpent" || word == "11")
        return "ember_wyrm"
    if (word == "mimic" || word == "mimicking" || word == "mimic_king" || word == "chest" || word == "12")
        return "mimic_king"
    if (word == "hollow" || word == "hollowknight" || word == "hollow_knight" || word == "armour" || word == "armor" || word == "13")
        return "hollow_knight"
    if (word == "snowbeast" || word == "snow" || word == "snowman" || word == "yeti" || word == "14")
        return "snowbeast"   // (b1)
    if (word == "duet" || word == "tock" || word == "duet_tock" || word == "clockwork" || word == "robots" || word == "15")
        return "duet_tock"   // (2026-12-10: the Clockwork Duet - bosses4.nut; !dc boss: this one alone - the duet itself: !dc secret duet)
    if (word == "tick" || word == "duet_tick" || word == "16")
        return "duet_tick"
    if (word == "orc" || word == "warchief" || word == "orc_warchief" || word == "ogre" || word == "17")
        return "orc_warchief"   // (2026-12-22)
    return null
}

function DungeonCartoon::CountHumansAlive()
{
    local n = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
            n++
    return n
}

// Rises at the map's dc_boss_spawn_<kind> (or at `pos`). Returns the boss prop.
function DungeonCartoon::StartBoss(kind, pos = null, yaw = 0.0)
{
    if (!(kind in DungeonCartoon.BossTypes))
    {
        printl("[DC] no boss kind '" + kind + "'")
        return null
    }
    local t  = DungeonCartoon.BossTypes[kind]
    local bc = DungeonCartoon.BossCfg

    if (pos == null)
    {
        local spot = Entities.FindByName(null, bc.spawnPrefix + kind)
        if (spot == null)
        {
            printl("[DC] boss '" + kind + "': no entity named " + bc.spawnPrefix + kind + " to rise at")
            return null
        }
        pos = spot.GetOrigin()
        yaw = spot.GetAngles().y
    }

    local humans = DungeonCartoon.CountHumansAlive()
    local maxhp  = (t.hpBase + t.hpPerHuman * ((humans > 1) ? humans - 1 : 0)) * DungeonCartoon.BossCfg.hpScale

    local h = SpawnEntityFromTable("prop_dynamic_override", {
        origin = pos, angles = Vector(0, yaw, 0), model = t.model, solid = 0, targetname = "dc_boss_" + kind
    })
    if (h == null)
        return null

    NetProps.SetPropInt(h, "m_takedamage", 0) // only script damage (human abilities) counts
    local lc = DungeonCartoon.BossCfg.light
    local lit = SpawnEntityFromTable("light_dynamic", { targetname = "dc_boss_light", origin = pos + Vector(0, 0, lc.height), _light = lc.color,
                                                       brightness = lc.exponent, distance = lc.distance, _inner_cone = 0, _cone = 0, pitch = -90,
                                                       spotlight_radius = 0, style = 0, spawnflags = 0 })
    if (lit != null)
        EntFireByHandle(lit, "SetParent", "!activator", 0.0, h, h)
    if ("skin" in t)
        h.AcceptInput("Skin", t.skin.tostring(), null, null)
    h.AcceptInput("SetDefaultAnimation", t.idle, null, null)
    h.AcceptInput("SetAnimation", t.hit, null, null)

    local now = Time()
    h.ValidateScriptScope()
    local s = h.GetScriptScope()
    s.isBoss      <- true
    s.h           <- h
    s.kind        <- kind
    s.bt          <- t
    s.idx         <- h.entindex()
    s.hp          <- maxhp
    s.maxhp       <- maxhp
    s.phase       <- 0
    s.speed       <- t.speed
    s.gapMul      <- 1.0
    s.rate        <- 1.0
    s.baseScale   <- t.scale
    s.curScale    <- t.scale
    s.home        <- Vector(pos.x, pos.y, pos.z)   // (where it rose: its area attacks start from here - BossCfg.homeFirst)
    s.goHome      <- null
    s.state       <- "intro"
    s.introEnd    <- now + bc.introTime
    s.invulnUntil <- now + bc.introTime
    s.dead        <- false
    s.light       <- lit
    s.act         <- null
    s.nextActionAt <- now + bc.introTime + 0.5
    s.cd          <- {}
    s.staggerUntil <- 0.0
    s.staggerDmg  <- 0.0   // taken during this stagger (see staggerCap)
    s.nextStaggerAt <- 0.0
    s.posture     <- 0.0   // see BossPosture
    s.postureAt   <- now
    s.staggers    <- 0
    s.guarding    <- false
    s.dmgBy       <- {}
    s.lastFlash   <- 0.0
    s.blockMsgAt  <- {}
    s.retargetAt  <- 0.0
    s.lastThink   <- now
    s.stepAt      <- 0.0
    s.combo       <- 0
    s.threat      <- {}    // player -> damage dealt lately (see BossPickTarget)
    s.ultEnts     <- []    // what its ultimate spawned (cleaned up if it dies mid-way)
    s.dmgTaken    <- 0.0   // all the damage it's taken
    s.cancelling  <- false
    s.nextFarAt   <- now + bc.introTime + DungeonCartoon.BossCfg.far.every[0]
    s.necros      <- []    // the Warlord's Necromancers (their scopes)
    s.popAcc      <- 0.0   // damage not shown yet (BossPopFlush)
    s.popAt       <- 0.0
    s.dbgHits     <- []    // [time, damage] - the last few seconds' (!dc bossdebug)
    s.breatherAt  <- ("breather" in t) ? RandomInt(t.breather[0], t.breather[1]) : RandomInt(bc.breather[0], bc.breather[1])
    s.anim        <- t.hit
    s.yaw         <- yaw
    // what the skeletons' movement code (SummonMove / SummonSteer) uses
    s.cfg         <- { speed = t.speed }
    s.target      <- null
    s.grounded    <- true
    s.vz          <- 0.0
    s.onPath      <- false
    s.dropOK      <- false
    s.path        <- null
    s.pathIdx     <- 0
    s.pathTime    <- 0.0
    s.pathTarget  <- null
    s.pathGoal    <- null
    s.search      <- null
    s.nextPathAt  <- 0.0
    s.moveGoal    <- null
    s.followDir   <- null
    s.followSide  <- 1
    s.followDist  <- 0.0
    s.followUntil <- 0.0
    s.Think       <- DungeonCartoon.BossThink
    AddThinkToEnt(h, "Think")

    // In the skeletons' list, so every human attack that hits skeletons hits it
    // (pad / hpad: how much bigger it is - see the damage sweeps in Summons.nut).
    DungeonCartoon.Summons[s.idx] <- { prop = h, ownerIdx = -1, boss = true, pad = t.radius * t.scale, hpad = t.height * 0.5 * t.scale }
    DungeonCartoon.Bosses[s.idx] <- s

    // Rising out of the ground - filmed, when there's an entrance cutscene
    // (Cutscene.nut stages the rise itself).
    if (!DungeonCartoon.CutsceneFor(s))
    {
        DungeonCartoon.BossSetScale(s, 0.15, 0.0)
        DungeonCartoon.BossSetScale(s, t.scale, bc.introTime)
        DungeonCartoon.Fx(pos + Vector(0, 0, 8), "gnoll_spell", 2.0)
        DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave", 3.0)
        DungeonCartoon.BossShake(pos, 10.0, 1400.0, bc.introTime)
        DungeonCartoon.BossSound("roar", h)
        DungeonCartoon.BossSound("impact", null, pos)
    }
    DungeonCartoon.MusicBoss(s) // its music (Music.nut - a cutscene has started it already)

    local keepZ = ("keepZombiePowers" in t) && t.keepZombiePowers   // (round 46: a secret boss's ambush - the horde keeps theirs)
    if (bc.lockZombies && !keepZ)
        DungeonCartoon.SetZombiePowers(false, "boss", false)

    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444" + t.short + " \x07FFFFFF" + (keepZ ? "appears! \x07AAAAAA(" : "rises! \x07AAAAAA(") + (maxhp.tointeger())
        + (keepZ ? " health - the zombies are still coming!)" : " health - zombie powers are sealed while it lives)"))
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444" + t.name + ": \x07FFFFFF\"" + t.intro + "\"")
    DungeonCartoon.FireRelay("dc_boss_" + kind + "_start")
    if ("AchBossRise" in DungeonCartoon)
        DungeonCartoon.AchBossRise(s)   // (who's there from the start - Untouchable)
    return h
}

function DungeonCartoon::FireRelay(name)
{
    for (local e = null; e = Entities.FindByName(e, name); )
        EntFireByHandle(e, "Trigger", "", 0.0, null, null)
}

function DungeonCartoon::KillBosses()
{
    local list = []
    foreach (idx, s in DungeonCartoon.Bosses)
        list.append(s)
    foreach (s in list)
    {
        s.dead = true // (an ultimate in progress ends quietly)
        DungeonCartoon.NecrosDieWith(s)
        DungeonCartoon.BossUltCleanup(s)
        DungeonCartoon.BossLeftovers(s)
        if (s.idx in DungeonCartoon.Summons)
            delete DungeonCartoon.Summons[s.idx]
        if (s.h.IsValid())
            s.h.Kill()
        if (("light" in s) && s.light != null && s.light.IsValid())
            s.light.Kill()
    }
    DungeonCartoon.Bosses = {}
    DungeonCartoon.MusicBossDown(false) // (removed, not beaten: the background, no fanfare)
    if (!DungeonCartoon.ZombiePowers && DungeonCartoon.ZombiePowersBy == "boss")
        DungeonCartoon.SetZombiePowers(true)
}

function DungeonCartoon::BossDie(s)
{
    if (s.dead)
        return
    s.dead = true
    s.hp   = 0.0
    if ("StatBossSlain" in DungeonCartoon)
        DungeonCartoon.StatBossSlain(s.kind)
    if ("AchBossDown" in DungeonCartoon)
        DungeonCartoon.AchBossDown(s)   // (everyone alive at its fall - achievements.nut)
    if ("SecretBossDown" in DungeonCartoon)
        DungeonCartoon.SecretBossDown(s)   // (round 46: a secret boss's webs fall - bosses4.nut)
    DungeonCartoon.BossCancelAct(s)
    DungeonCartoon.BossUltCleanup(s)
    DungeonCartoon.BossLeftovers(s)
    DungeonCartoon.GlowsOff(s.h)   // (round 45 - the user: floating sprites after a boss's death - its glows go with it)

    if (s.idx in DungeonCartoon.Summons)
        delete DungeonCartoon.Summons[s.idx]
    DungeonCartoon.NecrosDieWith(s)

    // (round 26) a boss with a death film: everyone watches its fall first - the rest comes after (Cutscene.nut)
    if (("CutsceneDeath" in DungeonCartoon) && DungeonCartoon.CutsceneDeath(s, function() { DungeonCartoon.BossDieRest(s, true) }))
        return
    DungeonCartoon.BossDieRest(s, false)
}

// The rest of a boss's death: at once - or once its death film is over (`filmed`: the film showed the fall).
function DungeonCartoon::BossDieRest(s, filmed)
{
    local h = s.h
    local t = s.bt
    if (h == null || !h.IsValid())
        return
    if (DungeonCartoon.RoundEnding)
    {
        h.Kill() // (the round ended mid-film: nothing more happens in it)
        return
    }
    DungeonCartoon.MusicBossDown(true) // the last one down: a victory sting, then the background (Music.nut)
    local pos = h.GetOrigin()
    if (!filmed)
    {
        h.AcceptInput("SetDefaultAnimation", t.deathPose, null, null)
        h.AcceptInput("SetAnimation", t.death, null, null)
        h.AcceptInput("Color", "255 255 255", null, null)
        DungeonCartoon.BossSound("death", h)
        DungeonCartoon.BossSound("impact", null, pos)
        DungeonCartoon.BossShake(pos, 14.0, 1600.0, 2.0)
        DungeonCartoon.Fx(pos + Vector(0, 0, 40), "gnoll_spell", 2.0)
        DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave", 3.0)
    }

    // Who did the most?
    local top = []
    foreach (who, dmg in s.dmgBy)
        top.append([who, dmg])
    top.sort(function(a, b) { return b[1] <=> a[1] })
    local line = ""
    foreach (i, e in top)
    {
        if (i >= 3)
            break
        line += ((i == 0) ? "" : ",  ") + e[0] + " " + e[1].tointeger()
    }
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + t.short + " HAS FALLEN!")
    if (line != "")
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AAAAAATop damage: \x07FFFFFF" + line)

    DungeonCartoon.FireRelay("dc_boss_" + s.kind + "_dead")
    DungeonCartoon.FireRelay("dc_boss_dead")
    if ("stage" in s)
        DungeonCartoon.FireRelay("dc_stage_boss_dead_" + s.stage) // (DC_StageBoss's - Stages.nut)
    if ("room" in s)
        DungeonCartoon.FireRelay("dc_room_" + s.room + "_boss_dead") // (DC_RoomBoss's - Journey.nut)
    if ("SecretBossAfterDeath" in DungeonCartoon)
        DungeonCartoon.SecretBossAfterDeath(s)   // (2026-10-25: a secret lair's zombies down now - after its film - as an arena's)
    EntFireByHandle(h, "Kill", "", DungeonCartoon.BossCfg.corpseTime, null, null)
    if (("light" in s) && s.light != null && s.light.IsValid())
        EntFireByHandle(s.light, "Kill", "", DungeonCartoon.BossCfg.corpseTime, null, null)

    if (s.idx in DungeonCartoon.Bosses)
        delete DungeonCartoon.Bosses[s.idx]
    local alive = 0
    foreach (idx, b in DungeonCartoon.Bosses)
        if (!b.dead && b.h.IsValid())
            alive++
    if (alive == 0 && !DungeonCartoon.ZombiePowers && DungeonCartoon.ZombiePowersBy == "boss")
        DungeonCartoon.SetZombiePowers(true)
}

// Once a second (from the per-player think): a boss that vanished without
// dying (the map removed it, a round restart) is dropped, and if none are
// left the zombies get their powers back.
DC_EveryRound(function() { DungeonCartoon.BossSealCheckAt <- 0.0; DungeonCartoon.RoundEnding <- false }) // (every round)
function DungeonCartoon::CheckBossSeal(now)
{
    if (now < DungeonCartoon.BossSealCheckAt)
        return
    DungeonCartoon.BossSealCheckAt = now + 1.0
    local gone = []
    foreach (idx, s in DungeonCartoon.Bosses)
        if (s.dead || s.h == null || !s.h.IsValid())
            gone.append(idx)
    foreach (idx in gone)
    {
        delete DungeonCartoon.Bosses[idx]
        if (idx in DungeonCartoon.Summons)
            delete DungeonCartoon.Summons[idx]
    }
    if (DungeonCartoon.Bosses.len() == 0 && !DungeonCartoon.ZombiePowers && DungeonCartoon.ZombiePowersBy == "boss")
        DungeonCartoon.SetZombiePowers(true)
}

// =============================================================================
// Taking damage (every human attack that hits skeletons ends up here)
// =============================================================================
function DungeonCartoon::DamageBoss(h, s, damage, attacker)
{
    if (s.dead)
        return
    local now = Time()
    s.dmgTaken += 0.0 // (see below - counted once it lands)
    // (2026-12-21 - the user: the Clockwork Duet "can only do their ultimate if both of them hit the percentage") one at its
    // threshold waits there, unhurt, for its partner (bosses4.nut BossDuetWaits)
    local waits = ("duo" in s) && DungeonCartoon.BossDuetWaits(s)
    if (s.state == "intro" || now < s.invulnUntil || DungeonCartoon.BossHomeForUlt(s) || waits)
    {
        local why = (s.state == "ult") ? "It can't be hurt now - " + (("ultNow" in s) ? s.ultNow : s.bt.ult).hint
                  : (DungeonCartoon.BossHomeForUlt(s) ? "It can't be hurt - it's gathering its power for its ULTIMATE"
                  : (waits ? DungeonCartoon.DuetWaitWhy(s) : null))
        if (why != null && attacker != null && attacker.IsValid() && attacker.GetClassname() == "player")
        {
            local key = attacker.entindex()
            if (!(key in s.blockMsgAt) || now >= s.blockMsgAt[key])
            {
                s.blockMsgAt[key] <- now + 2.0
                DungeonCartoon.CenterMsg(attacker, why)
            }
        }
        return
    }

    local player = (attacker != null && attacker.IsValid() && attacker.GetClassname() == "player") ? attacker : null
    if (player != null && player.GetTeam() != DC_HUMAN_TEAM)
        return // only humans hurt it
    // (round 47: a secret boss's own rule - the Drowned Lich's ward, the Hollow Knight's riposte (bosses4.nut): true - not hurt)
    if (("sbDamaged" in s.bt) && DungeonCartoon["BossOnDamaged_" + s.kind](s, damage, player))
        return

    // The weaker classes' bonus against zombies counts here too, so every class matters.
    if (player != null)
    {
        local d = DungeonCartoon.RecordOf(player)
        if (d != null && (d.role in DungeonCartoon.DamageCfg.classBonus))
            damage *= DungeonCartoon.DamageCfg.classBonus[d.role]
    }

    // The Headsman's guard: hits from in front barely get through - go round him.
    if (s.guarding && player != null)
    {
        local g  = s.bt.guard
        local o  = player.GetOrigin() - h.GetOrigin()
        local ol = sqrt(o.x * o.x + o.y * o.y)
        local f  = DungeonCartoon.BossFwd(s)
        if (ol > 1.0 && (o.x * f.x + o.y * f.y) / ol > cos(g.frontAngle * 0.01745329))
        {
            damage *= g.blocked
            DungeonCartoon.Fx(h.GetOrigin() + f * 40.0 + Vector(0, 0, 70), "sword_impact", 0.6)
            DungeonCartoon.BossSound("block", h)
            local key = player.entindex()
            if (!(key in s.blockMsgAt) || now >= s.blockMsgAt[key])
            {
                s.blockMsgAt[key] <- now + 1.5
                DungeonCartoon.CenterMsg(player, "BLOCKED - hit him from behind!")
            }
        }
    }

    // its own mechanics (the Knight's guard, the Golem's shield...)
    if ("onDamaged" in s.bt)
    {
        damage = DungeonCartoon["BossDamaged_" + s.kind](s, damage, player, now)
        if (damage <= 0.0 || s.dead)
            return
    }
    // the Knight's Dark Standard, his Oath of Vengeance, the Clanker's Capacitor
    damage = DungeonCartoon.BossWards(s, damage, player, now)

    if (now < s.staggerUntil)
    {
        // reeling: extra damage, up to staggerCap - then it recovers at once
        damage *= DungeonCartoon.BossCfg.staggerTaken
        local cap = s.maxhp * DungeonCartoon.BossCfg.staggerCap
        if (s.staggerDmg + damage >= cap)
        {
            damage = cap - s.staggerDmg
            if (damage < 0.0) damage = 0.0
            s.staggerUntil = now // snaps out of it
            s.nextActionAt = now + 0.3
        }
        s.staggerDmg += damage
    }

    // Never past its next phase in one go: it stops at the threshold (the
    // phase change - and its ultimate - happen there).
    if (s.phase < s.bt.phases.len())
    {
        local floor = s.maxhp * s.bt.phases[s.phase].at
        if (s.hp > floor && s.hp - damage < floor)
            damage = s.hp - floor
    }

    s.hp -= damage
    s.dmgTaken += damage // (the Colossus's grab lets go after enough of it)
    if (player != null && ("StatBossDamage" in DungeonCartoon))
        DungeonCartoon.StatBossDamage(player, damage, s.kind)
    if (player != null)
    {
        local who = DungeonCartoon.PlayerName(player)
        s.dmgBy[who] <- ((who in s.dmgBy) ? s.dmgBy[who] : 0.0) + damage
        s.threat[player] <- ((player in s.threat) ? s.threat[player] : 0.0) + damage
    }

    // A short red flash (not on every single hit) - a big hit: white, with a spark (round 16b)
    local pc = DungeonCartoon.BossCfg.pop
    local big = damage >= pc.big
    if (big || now - s.lastFlash > 0.2)
    {
        s.lastFlash = now
        h.AcceptInput("Color", big ? "255 255 255" : "255 90 90", null, null)
        EntFireByHandle(h, "Color", DungeonCartoon.BossTint(s), big ? 0.14 : 0.1, null, null)
        if (big)
            DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, s.bt.height * s.curScale * 0.6), "sword_impact", 0.5)
    }
    // its number (BossPopFlush - from its think) and the debug view's record
    s.popAcc += damage
    s.dbgHits.append([now, damage])

    if (s.hp <= 0.0)
    {
        DungeonCartoon.BossDie(s)
        return
    }

    // Posture.
    local bc = DungeonCartoon.BossCfg
    if (now < s.staggerUntil || now < s.nextStaggerAt || s.state == "phase")
        return
    local fill = ("basicPosture" in s.bt) ? s.bt.basicPosture : bc.basicPosture
    local d = (player != null) ? DungeonCartoon.RecordOf(player) : null
    if (d != null && ("specialAt" in d) && now - d.specialAt <= bc.specialWindow)
        fill = 1.0
    DungeonCartoon.BossPosture(s, now)
    s.posture += damage * fill
    if (s.posture >= DungeonCartoon.BossPostureMax(s))
        DungeonCartoon.BossStagger(s, bc.staggerTime)
}

// The damage it took lately, as a number over it: floats up and fades (BossCfg.pop).
// (round 47 - the server's crash, "CUtlRBTree overflow": every entity a script spawns pools its script ID until the map
// changes, and every different text too - this spawned a point_worldtext per pop, each its exact number) a few of them
// each round, reused (PopPool - SetText / SetColor / SetTextSize: the texts and sizes from a small set), the number coarse
// (BossPopText: ~65 texts), three sizes. All in use: the one shown longest moves on. Its rise: RunOverTime (no entity now).
DungeonCartoon.BossCfg.pop.pool <- 8
DungeonCartoon.BossCfg.pop.idle <- 20.0
DC_EveryRound(function() { DungeonCartoon.PopPool <- [] })   // [{ e, until, text, color, size }] - a round restart takes them

// exact under 10, to 5 under 100, to 50 under 1000, to 500 under 10000, then "10000+" (as HitNumberText - no minus)
function DungeonCartoon::BossPopText(n)
{
    n = (n + 0.5).tointeger()
    if (n >= 10000)
        return "10000+"
    if (n >= 1000)
        n = (n + 250) / 500 * 500
    else if (n >= 100)
        n = (n + 25) / 50 * 50
    else if (n >= 10)
        n = (n + 2) / 5 * 5
    return (n >= 10000) ? "10000+" : n.tostring()
}

function DungeonCartoon::BossPopFlush(s, now)
{
    local c = DungeonCartoon.BossCfg.pop
    local dmg = s.popAcc
    s.popAcc = 0.0
    s.popAt = now + c.every
    if (!c.enabled || dmg < 0.5 || !s.h.IsValid())
        return
    local txt = DungeonCartoon.BossPopText(dmg)
    local k = dmg / c.sizeAt
    k = (k >= 0.75) ? 1.0 : ((k >= 0.35) ? 0.5 : 0.0)   // (three sizes)
    local size = c.minSize + (c.maxSize - c.minSize) * k
    local col = (dmg >= c.big) ? c.hot : ((dmg >= c.mid) ? c.yellow : c.white)
    local at = s.h.GetOrigin() + Vector(RandomFloat(-30.0, 30.0), RandomFloat(-30.0, 30.0), s.bt.height * s.curScale + 10.0)
    if (("PoolOk" in DungeonCartoon) && !DungeonCartoon.PoolOk(txt))
        return   // (round 47: the string pool's budget - Core.nut PoolOk)
    // a free one of the round's few (or the one shown longest), else a new one while there are fewer than `pool`
    local pool = DungeonCartoon.PopPool
    local slot = null, oldest = null
    for (local i = pool.len() - 1; i >= 0; i--)
    {
        local sl = pool[i]
        if (!sl.e.IsValid())
        {
            pool.remove(i)
            continue
        }
        if (sl.until <= now && now - sl.until > c.idle && pool.len() > 1)
        {
            sl.e.Kill()   // (left idle a while: its edict back)
            pool.remove(i)
            continue
        }
        if (sl.until <= now && slot == null)
            slot = sl
        if (oldest == null || sl.until < oldest.until)
            oldest = sl
    }
    if (slot == null && pool.len() >= c.pool)
        slot = oldest
    local e = null
    if (slot != null)
    {
        e = slot.e
        e.SetAbsOrigin(at)
        if (slot.text != txt) { e.AcceptInput("SetText", txt, null, null); slot.text = txt }
        if (slot.color != col) { e.AcceptInput("SetColor", col, null, null); slot.color = col }
        if (slot.size != size) { e.AcceptInput("SetTextSize", size.tostring(), null, null); slot.size = size }
        slot.until = now + c.life
    }
    else
    {
        e = SpawnEntityFromTable("point_worldtext", { message = txt, textsize = size, color = col,
            orientation = 1, font = 8, rainbow = 0, textspacingX = 0, textspacingY = 0, origin = at })
        if (e == null)
            return
        slot = { e = e, until = now + c.life, text = txt, color = col, size = size }
        pool.append(slot)
    }
    DungeonCartoon.RunOverTime(at, c.life + 0.2, { e = e, at = at, sl = slot, until = slot.until }, function(v) {   // (+0.2: its last step blanks it)
        if (!v.e.IsValid() || v.sl.until != v.until)
            return false   // (gone - or taken by a newer number)
        local k = (Time() - v.started) / c.life
        v.e.SetAbsOrigin(v.at + Vector(0, 0, c.rise * k))
        if (k < 1.0)
            return true
        v.e.AcceptInput("SetText", " ", null, null)   // (shown its time: blank until it's used again)
        v.sl.text = " "
        return false
    })
}

// !dc bossdebug (admins / DEV Mode - round 16b): under the boss bar, for those who turned it on, each boss's attack
// right now, its phase and posture, the damage it took in the last few seconds, and what's still cooling down.
DC_Keep("BossDebugFor", {})   // entindex -> true
DungeonCartoon.BossCfg.debugWindow <- 5.0

function DungeonCartoon::BossDebugLines(now)
{
    local out = ""
    local win = DungeonCartoon.BossCfg.debugWindow
    foreach (idx, s in DungeonCartoon.Bosses)
    {
        if (s.dead || !s.h.IsValid())
            continue
        while (s.dbgHits.len() > 0 && now - s.dbgHits[0][0] > win)
            s.dbgHits.remove(0)
        local taken = 0.0
        foreach (h in s.dbgHits)
            taken += h[1]
        local act = (s.act != null) ? s.act.name + " " + format("%.1f", s.act.total - (now - s.act.t0)) + "s"
                  : ((s.goHome != null) ? "going home" : "-")
        local next = s.nextActionAt - now
        out += ((out == "") ? "" : "\n") + format("[DBG] %s  act: %s  phase %d  posture %d%%  last %ds: %d (%d/s)  next %.1fs",
            s.bt.short, act, s.phase, (DungeonCartoon.BossPosture(s, now) * 100.0).tointeger(), win.tointeger(), taken.tointeger(),
            (taken / win).tointeger(), (next > 0.0) ? next : 0.0)
        local cds = []
        foreach (id, until in s.cd)
            if (until > now)
                cds.append([id, until - now])
        cds.sort(function(a, b) { return (a[1] < b[1]) ? -1 : ((a[1] > b[1]) ? 1 : 0) })
        local line = ""
        foreach (i, c in cds)
            if (i < 8)
                line += ((i == 0) ? "" : "  ") + c[0] + " " + c[1].tointeger()
        out += "\n[DBG] cooling down: " + ((line == "") ? "nothing" : line)
    }
    return (out == "") ? null : out
}

// Its whole attack list in the console (turning the debug view on).
function DungeonCartoon::BossDebugDump(hPlayer)
{
    local any = false
    foreach (idx, s in DungeonCartoon.Bosses)
    {
        if (s.dead)
            continue
        any = true
        ClientPrint(hPlayer, 2, format("[DC bossdebug] %s - %d / %d hp, phase %d\n", s.bt.name, s.hp.tointeger(), s.maxhp.tointeger(), s.phase))
        foreach (a in s.bt.attacks)
            ClientPrint(hPlayer, 2, format("    %-14s w %d  range %d-%d  cd %ds  phase %d%s%s\n", a.id, a.w, a.min.tointeger(), a.max.tointeger(),
                a.cd.tointeger(), a.phase, (("any" in a) && a.any) ? "  any" : "", ("when" in a) ? "  when " + a.when : ""))
    }
    if (!any)
        ClientPrint(hPlayer, 2, "[DC bossdebug] no boss alive - its lines show under the boss bar once one rises (!dc boss <name>)\n")
}

// Its posture meter, drained for the time since it was last looked at.
function DungeonCartoon::BossPosture(s, now)
{
    local full = DungeonCartoon.BossPostureMax(s)
    s.posture -= full * DungeonCartoon.BossCfg.postureDecay * (now - s.postureAt)
    if (s.posture < 0.0)
        s.posture = 0.0
    s.postureAt = now
    return s.posture / full
}

function DungeonCartoon::BossPostureMax(s)
{
    local bc = DungeonCartoon.BossCfg
    return s.maxhp * bc.postureFrac * (1.0 + bc.postureGrow * s.staggers)
}

function DungeonCartoon::BossStagger(s, time)
{
    local now = Time()
    DungeonCartoon.BossCancelAct(s)
    s.staggerUntil  = now + time
    s.staggerDmg    = 0.0
    s.nextStaggerAt = now + time + DungeonCartoon.BossCfg.staggerCooldown
    s.posture       = 0.0
    s.postureAt     = now + time
    s.staggers++
    s.h.AcceptInput("SetAnimation", s.bt.hit, null, null)
    s.anim = s.bt.hit
    DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, s.bt.height * s.curScale), "vorti1", time)
    DungeonCartoon.BossSound("roar", s.h)
    s.nextActionAt = now + time + 0.3
}

// =============================================================================
// The think
// =============================================================================
function DungeonCartoon::BossThink()
{
    return DungeonCartoon.BossUpdate(self)
}

// (2026-12-21 - the user: "some bosses like tick tock attempt to target players outside of the boss arena") while a boss
// with a room thinks, BossRoomNow is that room: BossPickTarget and BossHumans leave out a human known to be in another
// room (Journey.room - its triggers; nobody known: still counted, as before). The think's delayed bits are unchanged.
DungeonCartoon.BossRoomNow <- null
function DungeonCartoon::BossElsewhere(p)
{
    local r = DungeonCartoon.RoomOf(p)
    return r != null && r != DungeonCartoon.BossRoomNow
}

function DungeonCartoon::BossUpdate(h)
{
    local s = h.GetScriptScope()
    DungeonCartoon.BossRoomNow = (s != null && ("room" in s)) ? s.room : null
    local out = 1.0
    try { out = DungeonCartoon.BossUpdateNow(h, s) }
    catch (e) { DungeonCartoon.BossRoomNow = null; throw e }
    DungeonCartoon.BossRoomNow = null
    return out
}

function DungeonCartoon::BossUpdateNow(h, s)
{
    if (s == null || s.dead)
        return 1.0

    local now = Time()
    local dt  = now - s.lastThink
    s.lastThink = now
    if (dt > 0.2) dt = 0.2
    if (dt < 0.01) dt = 0.01
    if (s.popAcc > 0.0 && now >= s.popAt)
        DungeonCartoon.BossPopFlush(s, now)

    if (s.state == "intro")
    {
        if (now < s.introEnd)
            return 0.05
        s.state = "fight"
        DungeonCartoon.BossAnim(s, s.bt.idle)
        DungeonCartoon.FireRelay("dc_boss_" + s.kind + "_fight") // the fight begins (after its cutscene, if it had one)
    }

    if ("tick" in s.bt)
    {
        DungeonCartoon["BossTick_" + s.kind](s, now, dt)
        if (s.dead)
            return 1.0
    }

    // Target: the nearest human (re-checked every few seconds).
    local t = s.target
    if (t == null || !t.IsValid() || !t.IsAlive() || t.GetTeam() != DC_HUMAN_TEAM || now >= s.retargetAt)
    {
        s.target     = DungeonCartoon.BossPickTarget(s)
        s.retargetAt = now + DungeonCartoon.BossCfg.retarget
    }

    // Next phase?
    if (s.state != "phase" && s.phase < s.bt.phases.len() && s.hp <= s.maxhp * s.bt.phases[s.phase].at
        && !(("duo" in s) && DungeonCartoon.BossDuetWaits(s, true)))
        DungeonCartoon.BossPhase(s)

    if (now >= s.nextFarAt && s.state == "fight" && now >= s.staggerUntil)
        DungeonCartoon.BossFarReach(s, now)

    if (s.act != null)
    {
        DungeonCartoon.BossRunAct(s, now, dt)
        return 0.05
    }
    if (s.state == "phase" || s.state == "ult")
        s.state = "fight"

    if (s.goHome != null)
    {
        DungeonCartoon.BossHomeStep(s, now, dt)
        return 0.05
    }

    if (now < s.staggerUntil)
        return 0.05

    if (s.target == null)
    {
        DungeonCartoon.BossAnim(s, s.bt.idle)
        return 0.1
    }

    local pos  = h.GetOrigin()
    local tp   = s.target.GetOrigin()
    local dx   = tp.x - pos.x
    local dy   = tp.y - pos.y
    local dist = sqrt(dx * dx + dy * dy)

    if (now >= s.nextActionAt && !(("duo" in s) && DungeonCartoon.DuetRetreating(s, dist)) && DungeonCartoon.BossChooseAttack(s, dist))
        return 0.05

    // (2026-12-21) the Clockwork Duet: one leads the chase, the other keeps back and throws (bosses4.nut DuetMove)
    if (("duo" in s) && DungeonCartoon.DuetMove(s, pos, tp, dist, dt, now))
        return 0.05

    // Close in (or hold at its swinging distance, facing them).
    if (dist > s.bt.keepDist)
        DungeonCartoon.BossWalk(s, s.target, null, s.speed, dt, now)
    else
    {
        DungeonCartoon.BossFace(s, Vector(dx, dy, 0), dt, 360.0)
        DungeonCartoon.BossAnim(s, s.bt.ready)
    }
    return 0.05
}

// Half the time the nearest human; the other half whoever has been hurting
// it most lately - so with a big crowd it keeps turning on different people.
function DungeonCartoon::BossPickTarget(s)
{
    local pos  = s.h.GetOrigin()
    local aggro = DungeonCartoon.BossCfg.aggroRange

    // lately = it fades by half every pick
    local top = null
    local tv  = 0.0
    local fresh = {}
    foreach (p, v in s.threat)
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || v < 1.0)
            continue
        fresh[p] <- v * 0.5
        if (DungeonCartoon.BossRoomNow != null && DungeonCartoon.BossElsewhere(p))
            continue   // (2026-12-21: out of its arena)
        if (v > tv && (p.GetOrigin() - pos).Length() <= aggro)
        {
            tv  = v
            top = p
        }
    }
    s.threat = fresh
    if (top != null && RandomInt(0, 1) == 1)
        return top

    local best = null
    local bd   = aggro
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", pos, bd); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
            continue
        if (DungeonCartoon.BossRoomNow != null && DungeonCartoon.BossElsewhere(p))
            continue   // (2026-12-21: out of its arena)
        local d = (p.GetOrigin() - pos).Length()
        if (d < bd)
        {
            bd   = d
            best = p
        }
    }
    return best
}

// Long reach: a ring under everyone standing far from it, then its `reach`
// lands there. Runs alongside its attacks - nobody's left out of the fight.
function DungeonCartoon::BossFarReach(s, now)
{
    local fc = DungeonCartoon.BossCfg.far
    local ev = fc.every
    local most = fc.max
    if ("pace" in s.bt)
    {
        // (2026-10-25: a type's pace - its own rate and count; it waits while the floor's full of danger rings)
        local pc = s.bt.pace
        if (DungeonCartoon.BossHazards() >= pc.farCap)
        {
            s.nextFarAt = now + 1.0
            return 0
        }
        ev = pc.farEvery
        most = pc.farMax
    }
    s.nextFarAt = now + ev[(s.phase < ev.len()) ? s.phase : ev.len() - 1]
    local r   = s.bt.reach
    local pos = s.h.GetOrigin()
    local far = []
    foreach (p in DungeonCartoon.BossHumans(pos, DungeonCartoon.BossCfg.hudRange))
    {
        local o = p.GetOrigin() - pos
        if (o.x * o.x + o.y * o.y > fc.range * fc.range)
            far.append(p)
    }
    // too many: a random handful this time, others next time
    while (far.len() > most)
        far.remove(RandomInt(0, far.len() - 1))
    foreach (p in far)
    {
        local o  = p.GetOrigin()
        local sp = Vector(o.x + RandomFloat(-fc.jitter, fc.jitter), o.y + RandomFloat(-fc.jitter, fc.jitter), o.z)
        local gz = DungeonCartoon.SummonGroundZ(null, sp.x, sp.y, o.z + 20.0, 600.0) // under them, if they're jumping
        local spot = Vector(sp.x, sp.y, (gz != null) ? gz : o.z)
        DungeonCartoon.BossRing(spot, r.radius, fc.delay, r.color, 10)
        DungeonCartoon.RunOverTime(spot, fc.delay + 0.5, { bs = s, spot = spot }, function(v) {
            if (Time() - v.started < fc.delay)
                return true
            if (v.bs.dead)
                return false
            DungeonCartoon.Fx(v.spot + Vector(0, 0, 10), r.fx, 0.8)
            DungeonCartoon.Fx(v.spot + Vector(0, 0, 8), "shockwave_b", 0.8)
            DungeonCartoon.BossSound(r.sound, null, v.spot)
            if ("farHit" in v.bs.bt)
                DungeonCartoon["BossFarHit_" + v.bs.kind](v.bs, v.spot, r)
            else
                DungeonCartoon.BossHitRadius(v.bs, v.spot, r.radius, r.damage, r.push)
            return false
        })
    }
    return far.len()
}

// How many of something for the crowd around it: 1 per `per` humans near,
// between lo and hi.
function DungeonCartoon::BossForCrowd(s, per, lo, hi)
{
    local n = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1500.0).len() / per
    if (n < lo) n = lo
    if (n > hi) n = hi
    return n
}

// Humans at between min and max from it.
function DungeonCartoon::BossHumansBetween(s, min, max)
{
    local out = []
    local pos = s.h.GetOrigin()
    foreach (p in DungeonCartoon.BossHumans(pos, max))
    {
        local o = p.GetOrigin() - pos
        if (o.x * o.x + o.y * o.y >= min * min)
            out.append(p)
    }
    return out
}

function DungeonCartoon::BossChooseAttack(s, dist)
{
    local now = Time()
    local pool = []
    local total = 0
    local weight = {} // (an attack with crowd = k gets +1 weight for every k humans near - the ones that hit everyone)
    local crowd = null
    local again = null, againW = 0   // (round 42: the attack it just did - only if nothing else fits)
    // (2026-10-25 - the user: the Demon Lord's attacks all at once, "circles everywhere") a type's `pace`: after each special
    // a rest before the next (its plain swings may come in between); no new area attack while its last one's marks
    // linger, or while `cap` danger rings are down already (BossHazards)
    local pace = ("pace" in s.bt) ? s.bt.pace : null
    local rested = true, settled = true
    if (pace != null)
    {
        rested = !("paceUntil" in s) || now >= s.paceUntil
        settled = (!("paceAreaUntil" in s) || now >= s.paceAreaUntil) && DungeonCartoon.BossHazards() < pace.cap
    }
    foreach (a in s.bt.attacks)
    {
        if (s.phase < a.phase)
            continue
        if ((a.id in s.cd) && now < s.cd[a.id])
            continue
        if (pace != null && !((a.id in DungeonCartoon.BossMoves) && ("basic" in DungeonCartoon.BossMoves[a.id]))
            && (!rested || (!settled && (a.id in pace.area))))
            continue
        if (("when" in a) && !DungeonCartoon["BossWhen_" + a.when](s))
            continue
        local fits = (dist >= a.min && dist <= a.max)
        if (!fits && ("any" in a) && a.any)
            fits = DungeonCartoon.BossHumansBetween(s, a.min, a.max).len() > 0
        if (!fits)
            continue
        local w = a.w
        if ("crowd" in a)
        {
            if (crowd == null)
                crowd = DungeonCartoon.BossHumans(s.h.GetOrigin(), 2000.0).len()
            local cb = crowd / a.crowd
            if (("crowdCap" in s.bt) && cb > s.bt.crowdCap)
                cb = s.bt.crowdCap   // (round 42: the Demon Lord's - his crowd attacks drowned out the rest)
            w += cb
        }
        // (round 42 - the user: "the demon lord ... was mostly just spamming the same ones" / "all bosses should be less
        // repeatable") never the one it just did while anything else fits; the one before that weighs a third
        if (("recent" in s) && s.recent.len() > 0 && s.recent.top() == a.id)
        {
            again = a
            againW = w
            continue
        }
        if (("recent" in s) && s.recent.find(a.id) != null)
            w = (w + 2) / 3
        weight[a.id] <- w
        pool.append(a)
        total += w
    }
    if (total == 0 && again != null)
    {
        // (it's the only one that fits right now: then it may)
        weight[again.id] <- againW
        pool.append(again)
        total += againW
    }
    if (total == 0)
        return false

    local r = RandomInt(1, total)
    foreach (a in pool)
    {
        r -= weight[a.id]
        if (r <= 0)
        {
            s.cd[a.id] <- now + a.cd
            if (pace != null && !((a.id in DungeonCartoon.BossMoves) && ("basic" in DungeonCartoon.BossMoves[a.id])))
            {
                s.paceSpecial <- true   // (BossRunAct: its rest when it's done)
                if (a.id in pace.linger)
                    s.paceAreaUntil <- now + pace.linger[a.id]   // (its marks still out after it's done - no new area attack yet)
            }
            if (!("recent" in s))
                s.recent <- []
            s.recent.append(a.id)
            if (s.recent.len() > 2)
                s.recent.remove(0)
            // A gap-closer goes for someone in its range - often whoever is hanging back.
            // (Not during the Black Knight's duel - that's only ever on his challenger.)
            if (("any" in a) && a.any && !(("duel" in s) && s.duel != null))
            {
                local band = DungeonCartoon.BossHumansBetween(s, a.min, a.max)
                if (band.len() > 0)
                    s.target = band[RandomInt(0, band.len() - 1)]
            }
            local id = a.id
            if ((id in DungeonCartoon.BossCfg.homeFirst) && DungeonCartoon.BossGoHome(s, id))
                return true   // (back to the middle first - then the attack)
            if (DungeonCartoon.BossAnnounce(s, id) && DungeonCartoon.BossCfg.announceLead > 0.0)
            {
                // the message now, the attack in a moment: it gathers itself, facing them
                local tg = s.target
                DungeonCartoon.BossTell(s, DungeonCartoon.BossCfg.announceLead)
                DungeonCartoon.BossAct(s, "prep", s.bt.ready, DungeonCartoon.BossCfg.announceLead, [], function(s, t, dt) {
                    if (tg != null && tg.IsValid())
                        DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, 300.0)
                }, function(s) {
                    if (!s.dead && !s.cancelling)
                        DungeonCartoon["Boss_" + id](s)
                })
            }
            else
                DungeonCartoon["Boss_" + id](s)
            return true
        }
    }
    return false
}

// Before an area attack / its ultimate: back to where it rose first. True: it's on its way (`then` runs when it's
// there - "ult", or an attack's id).
function DungeonCartoon::BossGoHome(s, then)
{
    if (!("home" in s) || s.goHome != null || (("homed" in s) && s.homed))
        return false
    local o = s.h.GetOrigin()
    local d = Vector(s.home.x - o.x, s.home.y - o.y, 0).Length()
    if (d <= DungeonCartoon.BossCfg.homeNear)
        return false
    s.goHome = { then = then, t0 = Time() }
    if (DungeonCartoon.BossCfg.homeInvuln)
        s.invulnUntil = Time() + DungeonCartoon.BossCfg.homeMax + 0.5
    if (then == "ult")
        foreach (p in DungeonCartoon.BossHumans(o, DungeonCartoon.BossCfg.hudRange))
            DungeonCartoon.CenterMsg(p, s.bt.short + " GATHERS ITS POWER - its ULTIMATE is coming (it can't be hurt)", 2.0)
    return true
}

// On its way back to the middle for its ultimate (it can't be hurt - BossCfg.homeInvuln).
function DungeonCartoon::BossHomeForUlt(s)
{
    return DungeonCartoon.BossCfg.homeInvuln && ("goHome" in s) && s.goHome != null && s.goHome.then == "ult"
}

function DungeonCartoon::BossHomeStep(s, now, dt)
{
    local bc = DungeonCartoon.BossCfg
    local o = s.h.GetOrigin()
    local d = Vector(s.home.x - o.x, s.home.y - o.y, 0).Length()
    local late = now - s.goHome.t0 > bc.homeMax
    if (d > bc.homeNear * 0.5 && !late)
    {
        DungeonCartoon.BossWalk(s, null, s.home, s.speed * bc.homeSpeed, dt, now)
        return
    }
    if (late && d > bc.homeNear)
    {
        // (stuck on something: moved there - a puff where it leaves and where it lands)
        DungeonCartoon.Fx(o + Vector(0, 0, 8), "dc_dust_burst", 1.0)
        s.h.SetAbsOrigin(s.home)
        DungeonCartoon.Fx(s.home + Vector(0, 0, 8), "dc_dust_burst", 1.0)
    }
    local then = s.goHome.then
    s.goHome = null
    s.invulnUntil = now
    s.homed <- true   // (the attack it came back for runs from here, without going home again)
    if (then == "ult")
        DungeonCartoon.BossUlt(s)
    else
        DungeonCartoon["Boss_" + then](s)
    s.homed = false
}

// "BONE COLOSSUS uses Seismic Rings - jump each ring as it reaches you!"
function DungeonCartoon::BossAnnounce(s, id)
{
    local bc = DungeonCartoon.BossCfg
    if (!bc.announceMoves || !(id in DungeonCartoon.BossMoves))
        return false
    local m = DungeonCartoon.BossMoves[id]
    if (("basic" in m) && m.basic && !bc.announceBasics)
        return false
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444" + s.bt.short + " \x07FFFFFFuses \x07FFAA00" + m.name
        + (("hint" in m) ? " \x07CCCCCC- " + m.hint : ""))
    s.markId <- null   // (the last targeted attack's picks are over)
    if (("BossTargetCfg" in DungeonCartoon) && (id in DungeonCartoon.BossTargetCfg))
    {
        // (2026-10-20) it picks players: no big word for everyone - whoever it picks is warned as it does (BossMarked)
        local t = DungeonCartoon.BossTargetCfg[id]
        s.markId = id
        s.markFrom <- Time() + bc.announceLead
        s.markSeen <- {}
        s.markOthers <- false
        if (t.hook == "target" && s.target != null && s.target.IsValid())
        {
            s.retargetAt = Time() + bc.announceLead + 0.5   // (the same one until it strikes)
            DungeonCartoon.BossMarked(s, id, [s.target])
        }
        return true
    }
    // (2026-10-20) big on screen: ONE word - what to do (BossWords); the name and hint stay in chat
    local w = DungeonCartoon.BossWordOf(id)
    if (w != null)
        DungeonCartoon.Callout(s, w, null)
    else
        DungeonCartoon.Callout(s, m.name, ("hint" in m) ? m.hint : null) // (and big, on screen - Guide.nut)
    return true
}

// Phase change: roars (can't be hurt), throws everyone back, grows, speeds up.
function DungeonCartoon::BossPhase(s)
{
    local p = s.bt.phases[s.phase]
    s.phase++
    if ("DuetMusicPhase" in DungeonCartoon)
        DungeonCartoon.DuetMusicPhase(s)   // (2026-12-21: the Duet's waltz faster each phase - bosses4.nut)
    DungeonCartoon.BossCancelAct(s)
    s.state        = "phase"
    s.staggerUntil = 0.0
    local now = Time()
    local tt  = DungeonCartoon.BossCfg.transitionTime
    s.invulnUntil  = now + tt

    s.speed  = s.bt.speed * p.speed
    s.gapMul = p.gap
    s.rate   = p.rate
    s.h.AcceptInput("SetPlaybackRate", s.rate.tostring(), null, null)
    if ("skin" in p)
        s.h.AcceptInput("Skin", p.skin.tostring(), null, null)
    s.h.AcceptInput("Color", p.color, null, null)
    s.baseScale = p.scale
    DungeonCartoon.BossSetScale(s, p.scale * 1.12, 0.6)

    local pos = s.h.GetOrigin()
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444" + s.bt.name + ": \x07FFFFFF\"" + p.shout + "\"")
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossShake(pos, 12.0, 1500.0, 1.5)
    DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave", 2.5)
    DungeonCartoon.Fx(pos + Vector(0, 0, 60), "gnoll_spell", 2.0)
    if ("glow" in p)
        DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, p.glow, 1.6 * p.scale, 9999.0)
    if (("thirst" in s.bt) && s.phase == s.bt.thirst.from)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444Scarlet Thirst: \x07FFFFFFhis blades drink blood now - every hit he lands HEALS him. Don't get hit!")

    DungeonCartoon.BossAct(s, "phase", s.bt.hit, tt, [
        [0.4, function(s) {
            foreach (e in DungeonCartoon.BossHumans(s.h.GetOrigin(), 520.0))
                DungeonCartoon.ApplyKnockback(s.h, e, 750.0, s.h.GetOrigin())
            DungeonCartoon.BossSound("shove", s.h)
        }],
        [tt - 0.6, function(s) { DungeonCartoon.BossSetScale(s, s.baseScale, 0.5) }],
    ], null, function(s) { if (!s.dead) DungeonCartoon.BossUlt(s) })
    s.nextActionAt = now + tt + 0.4
}

// =============================================================================
// Ultimates - at every phase change, after the roar
// =============================================================================
function DungeonCartoon::BossUlt(s)
{
    if (s.dead || !("ult" in s.bt))
        return
    if (DungeonCartoon.BossGoHome(s, "ult"))
        return   // (back to the middle first - BossHomeStep calls this again when it's there)
    local u = s.bt.ult
    local fn = "BossUlt_" + s.kind
    if ("ults" in s.bt)
    {
        // (round 42 - the user: the Demon Lord used "the same ultimate attack" - a type with several takes them in turn)
        if (!("ultN" in s))
            s.ultN <- 0
        u = s.bt.ults[s.ultN % s.bt.ults.len()]
        s.ultN++
        if ("fn" in u)
            fn += "_" + u.fn
    }
    s.ultNow <- u
    s.state  = "ult"
    s.ultTag <- "INVULNERABLE"
    s.markId <- null   // (no attack's picks warned during it)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + s.bt.short + " ULTIMATE: \x07FF4444" + u.name + " \x07FFFFFF- " + u.hint)
    local word = DungeonCartoon.BossUltWordOf(s.kind, u)   // (2026-10-20: its ONE word big, "Ultimate: <name>" under it)
    if (DungeonCartoon.GuideCfg.callouts)
        DungeonCartoon.Callout(s, (word != null) ? word : "ULTIMATE: " + u.name, (word != null) ? "Ultimate: " + u.name : u.hint, true)
    else
        foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
            DungeonCartoon.CenterMsg(p, "ULTIMATE: " + u.name + " - " + u.hint, 3.0)
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon[fn](s)
    if (s.act != null)
        s.invulnUntil = Time() + s.act.total + 0.2
}

// Worn out after its ultimate: reels, takes extra damage (not a posture stagger).
function DungeonCartoon::BossExhaust(s, time)
{
    local now = Time()
    s.staggerUntil = now + time
    s.staggerDmg   = 0.0
    s.h.AcceptInput("SetAnimation", s.bt.hit, null, null)
    s.anim = s.bt.hit
    DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, s.bt.height * s.curScale), "vorti1", time)
    s.nextActionAt = now + time + 0.3
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
        DungeonCartoon.CenterMsg(p, s.bt.short + " IS EXHAUSTED - HIT IT!", time)
}

function DungeonCartoon::BossUltCleanup(s)
{
    if (!("ultEnts" in s))
        return
    foreach (e in s.ultEnts)
    {
        if (e == null || !e.IsValid())
            continue
        local i = e.entindex()
        if (i in DungeonCartoon.Summons)
            delete DungeonCartoon.Summons[i]
        e.Kill()
    }
    s.ultEnts = []
}

// A column of light at `pos` (a beam between two glows) - seen across the arena.
// (round 47 - the string pool: three entities a pillar) one of the round's beam bundles, reused (bosses2.nut BossBeam)
function DungeonCartoon::BossPillar(s, pos, color, life, height = 400.0)
{
    local es = DungeonCartoon.BossBeam(pos + Vector(0, 0, 8), pos + Vector(0, 0, height), life,
        { color = color, sa = 1.2, sb = 0.6, aa = 255, ab = 200, alpha = 200, width = 24.0, noise = 0.0 })
    foreach (e in es)
        if (e != null)
            s.ultEnts.append(e)   // (cleaned up if it dies mid-way - the pool lets those go)
    return es
}

// ------------------------------------------------------------ Earthshatter
// This phase's numbers for an ultimate (u.phases[phase], the last one past the end).
function DungeonCartoon::UltPhase(s)
{
    local ps = s.bt.ult.phases
    return ps[(s.phase < ps.len()) ? s.phase : ps.len() - 1]
}

function DungeonCartoon::BossUlt_unarmed(s)
{
    // (2026-12-20) EARTHSHATTER: fault lines out from him (BossTypes.unarmed.ult) - the old orbiting green circles are gone
    local u  = s.bt.ult
    local ph = DungeonCartoon.UltPhase(s)
    local n  = ph.spokes
    DungeonCartoon.BossSetScale(s, s.baseScale * u.scale, 1.0)
    local st = { a0 = RandomFloat(0.0, 6.2831853), center = s.h.GetOrigin(), endsAt = 0.0, lens = [] }
    local events = []
    local t = 0.0
    foreach (r, dur in ph.times)
    {
        local rr = r
        local dd = dur
        events.append([t, function(s) {
            st.center = s.h.GetOrigin()
            if (rr > 0)
                st.a0 += (3.14159265 / n) * RandomFloat(0.75, 1.25) * ((RandomInt(0, 1) == 0) ? 1.0 : -1.0)   // (turn ~half a gap)
            local gz = DungeonCartoon.SummonGroundZ(null, st.center.x, st.center.y, st.center.z + 60.0, 300.0)
            local org = Vector(st.center.x, st.center.y, (gz != null) ? gz : st.center.z)
            st.lens = []
            for (local i = 0; i < n; i++)
            {
                local a = st.a0 + i * 6.2831853 / n
                local dir = Vector(cos(a), sin(a), 0)
                local len = DungeonCartoon.EarthCrackLen(s, org, dir, u)
                st.lens.append(len)
                DungeonCartoon.AoeBar(org + dir * u.r0, dir, len, DungeonCartoon.BossCfg.warnColor, dd, u.maxBars)
            }
            DungeonCartoon.BossRing(org, u.r0, dd, null, 10)
            st.endsAt = Time() + dd
            DungeonCartoon.BossAnim(s, "melee_unarmed_smash", true)
            DungeonCartoon.BossSound("roar", s.h)
        }])
        events.append([t + dur, function(s) {
            // the cracks erupt: anyone on one (or under him) is hurt and thrown
            local here = st.center
            DungeonCartoon.BossSound("impact", null, here)
            DungeonCartoon.BossShake(here, 16.0, 3000.0, 1.0)
            DungeonCartoon.Fx(here + Vector(0, 0, 8), "shockwave", 1.5)
            for (local i = 0; i < n; i++)
            {
                local a = st.a0 + i * 6.2831853 / n
                local len = (i < st.lens.len()) ? st.lens[i] : u.length
                foreach (k in [0.2, 0.45, 0.7, 0.95])
                    DungeonCartoon.Fx(here + Vector(cos(a), sin(a), 0) * (u.r0 + len * k) + Vector(0, 0, 10), "fireball_impact", 0.8)
            }
            foreach (p in DungeonCartoon.BossHumans(here, 3000.0))
                if (DungeonCartoon.EarthOnCrack(p.GetOrigin() - here, st.a0, n, u, st.lens))
                    DungeonCartoon.BossHurt(s, p, ph.damage, u.push, here)
        }])
        t += dur + u.gap
    }
    DungeonCartoon.BossAct(s, "ult", null, t, events, function(s, tt, dt) {
        local left = st.endsAt - Time()
        s.ultTag <- "INVULNERABLE - STAND BETWEEN THE CRACKS" + ((left > 0.0) ? " (" + (left + 0.99).tointeger() + "s)" : "")
    }, function(s) {
        if (s.dead)
            return
        DungeonCartoon.BossSetScale(s, s.baseScale, 0.6)
        DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// (2026-12-20) Earthshatter: is a spot (o: from him) on one of n cracks starting at angle a0 - or under him?
function DungeonCartoon::EarthOnCrack(o, a0, n, u, lens = null)
{
    if (fabs(o.z) > 160.0)
        return false
    local d = sqrt(o.x * o.x + o.y * o.y)
    if (d < u.r0)
        return true
    for (local i = 0; i < n; i++)
    {
        local len = (lens != null && i < lens.len()) ? lens[i] : u.length
        local a = a0 + i * 6.2831853 / n
        local c = cos(a), sn = sin(a)
        local along = o.x * c + o.y * sn
        if (along > 0.0 && along <= u.r0 + len + 40.0 && fabs(o.x * sn - o.y * c) <= u.half)
            return true
    }
    return false
}

// (2026-12-21) How long a crack from org along dir runs: on to the first wall, never further than u.reach. Traced
// 96 up, over the rubble and bones on the floor (a crack stopped by a rock would leave the room behind it safe).
function DungeonCartoon::EarthCrackLen(s, org, dir, u)
{
    local from = org + dir * u.r0 + Vector(0, 0, 96)
    local f = DC_TraceLine(from, from + dir * u.reach, s.h)
    local len = u.reach * f - 16.0
    return (len < 100.0) ? 100.0 : len
}

// Does a circle of radius r, d out from `center` at angle a, stay clear of the walls all the way round the arc it
// turns through (sweep radians)? Checked at its middle and both its sides, every few degrees.
function DungeonCartoon::EarthArcClear(center, a, d, sweep, r)
{
    local from = center + Vector(0, 0, 40)
    local steps = 8
    for (local k = 0; k <= steps; k++)
    {
        local ak = a + sweep * k / steps
        local out = Vector(cos(ak), sin(ak), 0)
        local side = Vector(-out.y, out.x, 0)
        local mid = from + out * d
        if (!DungeonCartoon.ClearShot(from, mid + out * r))
            return false
        if (!DungeonCartoon.ClearShot(mid, mid + side * r) || !DungeonCartoon.ClearShot(mid, mid - side * r))
            return false
    }
    return true
}

// One green circle: a pillar of light + a ring of glows (moved by EarthCircleMove).
function DungeonCartoon::EarthCircle(s, spot, z, a, d, radius, u, life)
{
    local c = { a = a, d = d, z = z, ents = [], ring = [] }
    DungeonCartoon.NecroCount++
    local nm = "dc_pillar_" + (DungeonCartoon.NecroCount % 256)
    local lo = SpawnEntityFromTable("env_sprite", { origin = Vector(spot.x, spot.y, z + 8), model = DungeonCartoon.BossCfg.sprite, rendermode = 5,
        rendercolor = u.color, renderamt = 255, scale = 1.2, spawnflags = 1, targetname = nm + "_a" })
    local hi = SpawnEntityFromTable("env_sprite", { origin = Vector(spot.x, spot.y, z + 400), model = DungeonCartoon.BossCfg.sprite, rendermode = 5,
        rendercolor = u.color, renderamt = 200, scale = 0.6, spawnflags = 1, targetname = nm + "_b" })
    local bm = SpawnEntityFromTable("env_beam", { origin = spot, LightningStart = nm + "_a", LightningEnd = nm + "_b",
        texture = "sprites/laserbeam.vmt", rendercolor = u.color, renderamt = 200, BoltWidth = 24.0, NoiseAmplitude = 0.0, life = 0.0, spawnflags = 1 })
    if (bm != null)
        bm.AcceptInput("TurnOn", "", null, null)
    c.lo <- lo
    c.hi <- hi
    foreach (e in [lo, hi, bm])
        if (e != null)
            c.ents.append(e)
    if (DungeonCartoon.AoeCfg.enabled)
    {
        local g = DungeonCartoon.AoeRing(Vector(spot.x, spot.y, z), radius, u.color, 0.0, null, true)   // (round 42: one ring model)
        if (g != null)
        {
            c.ents.append(g)
            c.aoe <- g
        }
    }
    for (local i = 0; i < u.points && !("aoe" in c); i++)
    {
        local g = SpawnEntityFromTable("env_sprite", { origin = Vector(spot.x, spot.y, z + 6), model = DungeonCartoon.BossCfg.sprite, rendermode = 5,
            rendercolor = u.color, renderamt = 255, scale = 0.35, spawnflags = 1 })
        if (g != null)
        {
            c.ents.append(g)
            c.ring.append(g)
        }
    }
    foreach (e in c.ents)
    {
        EntFireByHandle(e, "Kill", "", life, null, null) // (backup)
        s.ultEnts.append(e)
    }
    c.r <- radius
    return c
}

function DungeonCartoon::EarthCirclePos(st, c)
{
    local a = c.a + st.speed * (Time() - st.t0) / c.d
    return Vector(st.center.x + cos(a) * c.d, st.center.y + sin(a) * c.d, c.z)
}

function DungeonCartoon::EarthCircleMove(st, c)
{
    local p = DungeonCartoon.EarthCirclePos(st, c)
    if (c.lo != null && c.lo.IsValid()) c.lo.SetAbsOrigin(p + Vector(0, 0, 8))
    if (c.hi != null && c.hi.IsValid()) c.hi.SetAbsOrigin(p + Vector(0, 0, 400))
    if ("aoe" in c)
        DungeonCartoon.AoeRingSet(c.aoe, p)
    local n = c.ring.len()
    foreach (i, g in c.ring)
    {
        if (!g.IsValid())
            continue
        local a = i * 6.2831853 / n
        g.SetAbsOrigin(p + Vector(cos(a) * c.r, sin(a) * c.r, 6))
    }
}

function DungeonCartoon::EarthCirclesClear(st)
{
    foreach (c in st.circles)
        foreach (e in c.ents)
            if (e != null && e.IsValid())
                e.Kill()
    st.circles = []
}

// ------------------------------------------------------------ The Execution
function DungeonCartoon::BossUlt_onehand(s)
{
    local u    = s.bt.ult
    local pos  = s.h.GetOrigin()
    local ph   = DungeonCartoon.UltPhase(s)
    local T    = ph.time
    local hum  = DungeonCartoon.CountHumansAlive()
    local n    = u.souls + hum / u.perHumans
    if (n > u.maxSouls) n = u.maxSouls
    n += ph.extra
    local hp   = (u.hpBase + u.hpPerHuman * ((hum > 1) ? hum : 1)) * ph.hpMul
    local mcfg = DungeonCartoon.Models.zombie_minion
    local st   = { souls = [], won = false }
    local a0   = s.yaw * 0.01745329
    for (local i = 0; i < n; i++)
    {
        local a = a0 + i * 6.2831853 / n
        local spot = DungeonCartoon.BossLandSpot(s, pos, pos + Vector(cos(a) * u.ring, sin(a) * u.ring, 0))
        local gz = DungeonCartoon.SummonGroundZ(null, spot.x, spot.y, spot.z + 60.0, 300.0)
        if (gz != null)
            spot = Vector(spot.x, spot.y, gz)
        if (!DungeonCartoon.SummonRoom())
            break   // (round 42: the map's full - SummonCapCfg)
        DungeonCartoon.NecroCount++
        local nm = "dc_soul_" + (DungeonCartoon.NecroCount % 256)
        local h = SpawnEntityFromTable("prop_dynamic_override", { origin = spot, angles = Vector(0, a * 57.29578 + 180.0, 0), model = mcfg.model,
            solid = 0, targetname = nm, rendermode = 1, renderamt = 210, rendercolor = "255 110 110" })
        if (h == null)
            continue
        NetProps.SetPropInt(h, "m_takedamage", 0)
        h.AcceptInput("SetDefaultAnimation", mcfg.idleAnim, null, null)
        h.ValidateScriptScope()
        local sc = h.GetScriptScope()
        sc.isSoul <- true
        sc.label  <- "Condemned Soul"
        sc.hp     <- hp
        sc.dying  <- false
        sc.dead   <- false
        sc.cfg    <- { health = hp }
        sc.lastHp <- hp
        sc.hitAt  <- 0.0
        DungeonCartoon.Summons[h.entindex()] <- { prop = h, ownerIdx = -1, soul = true }
        s.ultEnts.append(h)
        st.souls.append(sc)
        sc.h <- h
        local bm = SpawnEntityFromTable("env_beam", { origin = spot, LightningStart = nm, LightningEnd = "dc_boss_" + s.kind,
            texture = "sprites/laserbeam.vmt", rendercolor = u.color, renderamt = 200, BoltWidth = 6.0, NoiseAmplitude = 3.0, life = 0.0, spawnflags = 1 })
        if (bm != null)
        {
            bm.AcceptInput("TurnOn", "", null, null)
            s.ultEnts.append(bm)
            sc.beam <- bm
        }
        DungeonCartoon.Fx(spot + Vector(0, 0, 8), "gnoll_spell", 1.2)
    }
    DungeonCartoon.BossTell(s, T)
    DungeonCartoon.BossAct(s, "ult", "melee_block", T, [], function(s, t, dt) {
        // souls destroyed
        local left = 0
        local now  = Time()
        foreach (sc in st.souls)
        {
            if (sc.dead)
                continue
            if (sc.hp > 0.0)
            {
                left++
                // left alone for a moment: they heal back (later phases)
                if (sc.hp < sc.lastHp)
                    sc.hitAt = now
                else if (ph.regen > 0.0 && now - sc.hitAt > 1.5 && sc.hp < sc.cfg.health)
                {
                    sc.hp += sc.cfg.health * ph.regen * dt
                    if (sc.hp > sc.cfg.health)
                        sc.hp = sc.cfg.health
                }
                sc.lastHp = sc.hp
                continue
            }
            sc.dead  = true
            sc.dying = true
            local i = sc.h.entindex()
            if (i in DungeonCartoon.Summons)
                delete DungeonCartoon.Summons[i]
            if (("beam" in sc) && sc.beam.IsValid())
                sc.beam.Kill()
            DungeonCartoon.Fx(sc.h.GetOrigin() + Vector(0, 0, 40), "gnoll_spell", 1.0)
            DungeonCartoon.BossSound("block", sc.h)
            EntFireByHandle(sc.h, "Kill", "", 0.2, null, null)
        }
        local tl = T - t
        s.ultTag = "INVULNERABLE - DESTROY THE SOULS: " + left + " LEFT (" + ((tl > 0.0) ? (tl + 0.99).tointeger() : 0) + "s)"
        if (left == 0)
        {
            st.won = true
            s.act.total = 0.0 // done early
        }
        else if (t < T - 1.0)
            DungeonCartoon.BossAnim(s, "melee_block") // (holding his guard up, channelling)
    }, function(s) {
        if (s.dead)
            return
        local here = s.h.GetOrigin()
        local left = 0
        foreach (sc in st.souls)
            if (!sc.dead && sc.hp > 0.0)
                left++
        DungeonCartoon.BossUltCleanup(s)
        if (st.won)
        {
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0766FF66The Condemned Souls are freed - the execution FAILS!")
            DungeonCartoon.BossExhaust(s, u.tired)
            return
        }
        DungeonCartoon.BossAnim(s, "melee_1h_slash", true)
        DungeonCartoon.BossSound("impact", null, here)
        DungeonCartoon.BossShake(here, 18.0, 3000.0, 1.5)
        DungeonCartoon.Fx(here + Vector(0, 0, 8), "shockwave", 2.0)
        local dmg = ph.damage + u.perSoul * left
        foreach (p in DungeonCartoon.BossHumans(here, 3000.0))
        {
            DungeonCartoon.Fx(p.GetOrigin() + Vector(0, 0, 20), "fireball_impact", 0.8)
            DungeonCartoon.BossHurt(s, p, dmg, u.push, here)
        }
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444THE AXE FALLS! \x07AAAAAA(" + left + " soul" + ((left == 1) ? "" : "s") + " left: " + dmg.tointeger() + " damage to everyone)")
        s.nextActionAt = Time() + 1.0
    })
}

// ------------------------------------------------------------ Crimson Eclipse
function DungeonCartoon::BossUlt_dual(s)
{
    local u   = s.bt.ult
    local ph  = DungeonCartoon.UltPhase(s)
    local n   = ph.blades
    local spin = ph.spin
    local pos = s.h.GetOrigin()
    local center = pos + Vector(0, 0, 30)
    local st  = { ang = RandomFloat(0.0, 360.0), dir = (RandomInt(0, 1) == 0) ? 1.0 : -1.0, turned = false, tips = [], hitAt = {}, rainAt = 1.5, farAt = 1.5 }
    DungeonCartoon.NecroCount++
    local nm = "dc_eclipse_" + (DungeonCartoon.NecroCount % 256)
    local hub = SpawnEntityFromTable("env_sprite", { origin = center, model = DungeonCartoon.BossCfg.sprite, rendermode = 5,
        rendercolor = u.color, renderamt = 255, scale = 2.0, spawnflags = 1, targetname = nm + "_hub" })
    if (hub != null)
        s.ultEnts.append(hub)
    for (local i = 0; i < n; i++)
    {
        local tip = SpawnEntityFromTable("env_sprite", { origin = center, model = DungeonCartoon.BossCfg.sprite, rendermode = 5,
            rendercolor = u.color, renderamt = 255, scale = 0.8, spawnflags = 1, targetname = nm + "_" + i })
        local bm = SpawnEntityFromTable("env_beam", { origin = center, LightningStart = nm + "_hub", LightningEnd = nm + "_" + i,
            texture = "sprites/laserbeam.vmt", rendercolor = u.color, renderamt = 255, BoltWidth = 22.0, NoiseAmplitude = 1.5, life = 0.0, spawnflags = 1 })
        if (tip != null)
        {
            s.ultEnts.append(tip)
            st.tips.append(tip)
        }
        if (bm != null)
        {
            bm.AcceptInput("TurnOn", "", null, null)
            s.ultEnts.append(bm)
        }
    }
    DungeonCartoon.BossSetScale(s, s.baseScale * u.scale, 1.0)
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, u.color, 2.0 * s.curScale, u.time)
    DungeonCartoon.BossAct(s, "ult", "melee_dualwield_slashcombo", u.time, [], function(s, t, dt) {
        local k = t / u.time
        if (!st.turned && k >= u.reverseAt)
        {
            st.turned = true
            st.dir = -st.dir
            DungeonCartoon.BossSound("roar", s.h)
            foreach (p in DungeonCartoon.BossHumans(center, u.length))
                DungeonCartoon.CenterMsg(p, "THE BLADES TURN BACK!", 1.5)
        }
        st.ang += st.dir * spin * (1.0 + (u.spinUp - 1.0) * k) * dt
        local len = u.length * ((t < u.grow) ? t / u.grow : 1.0) // they reach out at the start - see them coming
        local now = Time()
        local dirs = []
        foreach (i, tip in st.tips)
        {
            local a = (st.ang + i * 360.0 / st.tips.len()) * 0.01745329
            local d = Vector(cos(a), sin(a), 0)
            local f = DC_TraceLine(center, center + d * len, s.h)
            local l = len * f
            dirs.append([d, l])
            if (tip.IsValid())
                tip.SetAbsOrigin(center + d * l)
        }
        // hits: on the ground, on a blade's line
        foreach (p in DungeonCartoon.BossHumans(center, u.length + 40.0))
        {
            if (!(p.GetFlags() & FL_ONGROUND) || ((p in st.hitAt) && now < st.hitAt[p]))
                continue
            local o = p.GetOrigin() - center
            if (fabs(p.GetOrigin().z - pos.z) > 70.0)
                continue
            foreach (dl in dirs)
            {
                local along = o.x * dl[0].x + o.y * dl[0].y
                if (along < 0.0 || along > dl[1] + 16.0)
                    continue
                local px = o.x - dl[0].x * along, py = o.y - dl[0].y * along
                if (px * px + py * py > u.width * u.width)
                    continue
                st.hitAt[p] <- now + u.hitEvery
                DungeonCartoon.BossHurt(s, p, u.damage, u.push, center)
                break
            }
        }
        // blood rain on top (later phases) - and always on those past the blades
        local rainNear = ph.rain > 0.0 && t >= st.rainAt
        local rainFar = t >= st.farAt
        if ((rainNear || rainFar) && t < u.time - u.rainDelay)
        {
            if (rainNear)
                st.rainAt = t + ph.rain
            if (rainFar)
                st.farAt = t + u.rainFar
            local k = 0
            foreach (p in DungeonCartoon.BossHumans(center, DungeonCartoon.BossCfg.hudRange))
            {
                local o = p.GetOrigin() - center
                local out = o.x * o.x + o.y * o.y > u.length * u.length
                if (!(out ? rainFar : rainNear))
                    continue
                if (k++ >= 10)
                    break
                local spot = p.GetOrigin()
                DungeonCartoon.BossRing(spot, u.rainRadius, u.rainDelay, "200 0 30", 10)
                DungeonCartoon.RunOverTime(spot, u.rainDelay + 0.5, { bs = s, spot = spot }, function(v) {
                    if (Time() - v.started < u.rainDelay)
                        return true
                    if (!v.bs.dead)
                    {
                        DungeonCartoon.Fx(v.spot + Vector(0, 0, 10), "fireball_impact", 0.8)
                        DungeonCartoon.BossHitRadius(v.bs, v.spot, u.rainRadius, u.rainDamage, 300.0)
                    }
                    return false
                })
            }
        }
        local tl = u.time - t
        s.ultTag = "INVULNERABLE - JUMP THE BLADES (" + ((tl > 0.0) ? (tl + 0.99).tointeger() : 0) + "s)"
        if (s.anim != "melee_dualwield_slashcombo")
            DungeonCartoon.BossAnim(s, "melee_dualwield_slashcombo")
    }, function(s) {
        DungeonCartoon.BossUltCleanup(s)
        if (s.dead)
            return
        DungeonCartoon.BossAnim(s, s.bt.idle)
        DungeonCartoon.BossSetScale(s, s.baseScale, 0.6)
        DungeonCartoon.BossSound("impact", null, s.h.GetOrigin())
        DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 8), "shockwave", 1.5)
        DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// =============================================================================
// Actions - an animation with timed events (and an optional per-tick function)
// =============================================================================
function DungeonCartoon::BossAct(s, name, anim, total, events, tick = null, fin = null)
{
    s.act = { name = name, t0 = Time(), total = total, events = events, ei = 0, tick = tick, fin = fin }
    if (anim != null)
        DungeonCartoon.BossAnim(s, anim, true)
}

function DungeonCartoon::BossRunAct(s, now, dt)
{
    local a = s.act
    local t = now - a.t0
    while (a.ei < a.events.len() && t >= a.events[a.ei][0])
    {
        local e = a.events[a.ei]
        a.ei++
        e[1](s)
        if (s.act != a || s.dead)
            return
    }
    if (a.tick != null)
    {
        a.tick(s, t, dt)
        if (s.act != a || s.dead)
            return
    }
    if (t >= a.total)
    {
        s.act = null
        if (a.fin != null)
            a.fin(s)
        if (s.act != null)
            return // it chained straight into another (a second charge / leap / dash)
        if (("pace" in s.bt) && ("paceSpecial" in s) && s.paceSpecial && a.name != "rest")
        {
            s.paceSpecial = false
            s.paceUntil <- now + DungeonCartoon.BossByPhase(s.bt.pace.rest, s)   // (2026-10-25: a special done - its rest before the next)
        }

        // Every few attacks it stops to catch its breath.
        if (a.name != "rest" && a.name != "phase")
        {
            s.combo++
            if (s.combo >= s.breatherAt)
            {
                local bc = DungeonCartoon.BossCfg
                local br = ("breather" in s.bt) ? s.bt.breather : bc.breather   // (round 40: a boss type's own - the Demon Lord's)
                s.combo      = 0
                s.breatherAt = RandomInt(br[0], br[1])
                DungeonCartoon.BossAct(s, "rest", ("restAnim" in s.bt) ? s.bt.restAnim : "idle_b", ("breatherTime" in s.bt) ? s.bt.breatherTime : bc.breatherTime, [])   // (round 46: a boss not on the humanoid rig - its own)
                return
            }
        }
        local g = s.bt.gap
        s.nextActionAt = now + RandomFloat(g[0], g[1]) * s.gapMul
        DungeonCartoon.BossAnim(s, s.bt.idle)
    }
}

function DungeonCartoon::BossCancelAct(s)
{
    local a = s.act
    s.act = null
    s.guarding = false
    s.cancelling = true // (a fin can tell it was cut short)
    if (a != null && a.fin != null)
        a.fin(s)
    s.cancelling = false
    DungeonCartoon.BossSetScale(s, s.baseScale, 0.3)
}

// How long `anim` plays (at its current playback rate).
function DungeonCartoon::BossAnimTime(s, anim, fallback = 1.5)
{
    local d = 0.0
    try
    {
        local seq = s.h.LookupSequence(anim)
        if (seq >= 0)
            d = s.h.GetSequenceDuration(seq)
    }
    catch (e) {}
    if (d < 0.2 || d > 15.0)
        d = fallback
    return d / s.rate
}

// once: play it through (the looping default stays underneath).
function DungeonCartoon::BossAnim(s, anim, once = false)
{
    if (once)
    {
        s.h.AcceptInput("SetAnimation", anim, null, null)
        s.anim = anim
        return
    }
    if (s.anim == anim)
        return
    s.anim = anim
    s.h.AcceptInput("SetDefaultAnimation", anim, null, null)
    s.h.AcceptInput("SetAnimation", anim, null, null)
}

// =============================================================================
// Moving, facing, hitting, effects
// =============================================================================
function DungeonCartoon::BossFwd(s)
{
    local a = s.yaw * 0.01745329
    return Vector(cos(a), sin(a), 0)
}

function DungeonCartoon::BossFace(s, dir, dt, rate)
{
    if (dir.x * dir.x + dir.y * dir.y < 0.0001)
        return
    local want = atan2(dir.y, dir.x) * 57.29578
    local diff = want - s.yaw
    while (diff > 180.0) diff -= 360.0
    while (diff < -180.0) diff += 360.0
    local m = rate * dt
    if (diff > m) diff = m
    else if (diff < -m) diff = -m
    s.yaw += diff
    s.h.SetLocalAngles(QAngle(0, s.yaw, 0))
}

function DungeonCartoon::BossFaceNow(s, dir)
{
    if (dir.x * dir.x + dir.y * dir.y < 0.0001)
        return
    s.yaw = atan2(dir.y, dir.x) * 57.29578
    s.h.SetLocalAngles(QAngle(0, s.yaw, 0))
}

// Walks toward `target` (an entity) or `goal` (a spot) with the skeletons'
// steering / pathfinding. Returns the heading it moved along (or null).
function DungeonCartoon::BossWalk(s, target, goal, speed, dt, now)
{
    local h   = s.h
    local pos = h.GetOrigin()
    local to  = (target != null) ? target.GetOrigin() : goal
    local dx  = to.x - pos.x
    local dy  = to.y - pos.y
    local d   = sqrt(dx * dx + dy * dy)
    if (d < 1.0)
        return null
    local dir = Vector(dx / d, dy / d, 0)
    s.cfg.speed = speed
    local wish = DungeonCartoon.SummonSteer(h, s, pos, target, dir, d, now, goal, s)
    local heading = DungeonCartoon.SummonMove(h, s, pos, wish, dt)
    DungeonCartoon.BossFace(s, (heading != null) ? heading : dir, dt, 300.0)
    DungeonCartoon.BossAnim(s, (speed > 230.0) ? s.bt.run : s.bt.walk)
    if (heading != null && now >= s.stepAt)
    {
        s.stepAt = now + ((speed > 230.0) ? 0.35 : 0.6)
        DungeonCartoon.BossSound("step", h)
    }
    return heading
}

// Living humans within `radius` of `center`.
function DungeonCartoon::BossHumans(center, radius)
{
    local out = []
    if (DungeonCartoon.SnapFresh())
    {
        // (round 49) this frame's snapshot - no search, no questions each
        local r2 = (radius + 20.0) * (radius + 20.0)
        foreach (d in DungeonCartoon.Snap.humans)
        {
            if (DungeonCartoon.SnapDist2(d, center) > r2)
                continue
            local dx = d.sOrg.x - center.x, dy = d.sOrg.y - center.y
            if (dx * dx + dy * dy <= radius * radius && (DungeonCartoon.BossRoomNow == null || !DungeonCartoon.BossElsewhere(d.player)))
                out.append(d.player)
        }
        return out
    }
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", center, radius + 20.0); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
            continue
        local d = p.GetOrigin() - center
        if (d.x * d.x + d.y * d.y <= radius * radius && (DungeonCartoon.BossRoomNow == null || !DungeonCartoon.BossElsewhere(p)))
            out.append(p)
    }
    return out
}

// Hurts a human (no attacker - it's a boss, not a zombie's knife) and throws them.
// Boss damage on a player, after their class armour (round 20 - the user: the Knight's Plate Armor and the Soldier's
// Light Armour work against bosses too - Passives.nut ArmoredDamage). Every boss hit on a player goes through here.
function DungeonCartoon::BossDamagePlayer(p, damage)
{
    damage *= DungeonCartoon.BossCfg.dmgMult   // (2026-12-10: every boss hit comes through here - the secret bosses' too)
    p.TakeDamage(DungeonCartoon.ArmoredDamage(p, damage), 0, null)
    if ("AchBossHit" in DungeonCartoon)
        DungeonCartoon.AchBossHit(p)   // (no longer Untouchable this fight)
}

function DungeonCartoon::BossHurt(s, p, damage, push, from)
{
    if (!p.IsValid() || !p.IsAlive())
        return
    // (2026-10-18 - the user: "make all the skeleton bosses a lot less hard") a boss type's dmgScale scales its hits on
    // humans (stage 1's three: x0.7 - fixes/balance.nut); Scarlet Thirst below still reads the unscaled hit
    local raw = damage
    if ("dmgScale" in s.bt)
        damage = damage * s.bt.dmgScale
    DungeonCartoon.BossDamagePlayer(p, damage)
    if (push > 0.0 && p.IsAlive())
        DungeonCartoon.ApplyKnockback(s.h.IsValid() ? s.h : p, p, push, from)
    // its own on-hit mechanics (the Frost Golem's frostbite)
    if (("onHurt" in s.bt) && p.IsAlive())
        DungeonCartoon["BossOnHurt_" + s.kind](s, p, damage)
    // the Headsman's Bloodflame Blade: bleed builds up
    if (("bleedUntil" in s) && Time() < s.bleedUntil && p.IsAlive())
        DungeonCartoon.AddBleed(p, s.bt.bloodflame)
    // the Warlord's Scarlet Thirst: his hits heal him
    if (("thirst" in s.bt) && s.phase >= s.bt.thirst.from && !s.dead && raw >= s.bt.thirst.minDamage)
    {
        // (round 48 - the user: "constantly healing against 40 humans") once a second IN ALL - it was once a second for
        // each human he hit: 20 caught by one swing healed him 8% a second
        local now = Time()
        if (!("thirstNext" in s) || now >= s.thirstNext)
        {
            s.thirstNext <- now + s.bt.thirst.every
            DungeonCartoon.BossSelfHeal(s, s.bt.thirst.heal)   // (2026-10-18: capped a fight - selfHealCap)
        }
    }
    DungeonCartoon.BossSound("hit", p)
}

// An arc in front of it: humans within `range`, within `angle` degrees either side.
function DungeonCartoon::BossHitArc(s, range, angle, damage, push)
{
    local pos = s.h.GetOrigin()
    local f   = DungeonCartoon.BossFwd(s)
    local ca  = cos(angle * 0.01745329)
    local n   = 0
    range *= s.curScale / s.bt.scale
    foreach (p in DungeonCartoon.BossHumans(pos, range))
    {
        local o = p.GetOrigin() - pos
        if (fabs(o.z) > 140.0 * s.curScale)
            continue
        local l = sqrt(o.x * o.x + o.y * o.y)
        if (l > 60.0 && (o.x * f.x + o.y * f.y) / l < ca)
            continue
        DungeonCartoon.BossHurt(s, p, damage, push, pos)
        n++
    }
    return n
}

// A circle: humans between `inner` and `radius` of `center` (groundOnly: a
// shockwave along the floor - jumping over it dodges it).
// (2026-10-13 - the user: "if 2 or 5 circles overlap at the same location that they do not stack the damage") a player
// hurt by `owner`'s `kind` of area at most once in `window` seconds - true: this hit counts
function DungeonCartoon::AreaHitOnce(owner, p, kind, window)
{
    if (!(kind in owner))
        owner[kind] <- {}
    local seen = owner[kind]
    local now = Time()
    if ((p in seen) && now - seen[p] < window)
        return false
    seen[p] <- now
    return true
}

function DungeonCartoon::BossHitRadius(s, center, radius, damage, push, groundOnly = false, inner = 0.0)
{
    local n = 0
    foreach (p in DungeonCartoon.BossHumans(center, radius))
    {
        local o = p.GetOrigin() - center
        if (fabs(o.z) > 160.0)
            continue
        if (inner > 0.0 && o.x * o.x + o.y * o.y < inner * inner)
            continue
        if (groundOnly && !(p.GetFlags() & FL_ONGROUND))
            continue
        // (2026-10-13) its circles bursting together over them: one hit (a flurry's every 0.1 s still each count)
        if (!DungeonCartoon.AreaHitOnce(s, p, "areaHitAt", 0.05))
            continue
        DungeonCartoon.BossHurt(s, p, damage, push, center)
        n++
    }
    return n
}

// Bright warnings (round 16 - the user: red rings on brown floors are hard for some to see): every warning ring and
// line bigger and brighter, with a yellow edge round it that stands out on any floor. One switch for the server (the
// rings are in the world - everyone sees the same ones): !dc warnings bright|normal, or the admin room's button.
DC_Keep("WarnBright", false)
DungeonCartoon.BossCfg.warnEdge <- "255 255 255"   // (the bright warnings' edge colour) (2026-10-20: white - was yellow "255 235 60"; yellow is a soak now)

// (2026-10-25 - the user: "Too many attacks happens at once during the demon boss there were just circles everywhere it
// was impossible to understand") the bosses' danger rings on the floor, counted without asking the engine: when each one
// goes. BossHazards() - how many are down now (a boss type's `pace` reads it: no new area attack while the floor's full).
DungeonCartoon.BossHazardEnds <- []
DungeonCartoon.BossHazardSeen <- 0.0

function DungeonCartoon::BossHazardNote(color, life)
{
    local ac = DungeonCartoon.AoeCfg
    local c = ("AoeTeleColor" in DungeonCartoon) ? DungeonCartoon.AoeTeleColor(color) : color
    if (("palYellow" in ac) && (c == ac.palYellow || c == ac.palGreen || c == ac.palBlue))
        return   // (stand in it / safe / a heal - not a danger)
    if (DungeonCartoon.BossHazardEnds.len() >= 48)
        DungeonCartoon.BossHazards()   // (the gone ones out)
    DungeonCartoon.BossHazardEnds.append(Time() + life)
}

function DungeonCartoon::BossHazards()
{
    local now = Time()
    if (now < DungeonCartoon.BossHazardSeen)
        DungeonCartoon.BossHazardEnds = []   // (the clock went back - a new map)
    DungeonCartoon.BossHazardSeen = now
    local live = []
    foreach (t in DungeonCartoon.BossHazardEnds)
        if (t > now)
            live.append(t)
    DungeonCartoon.BossHazardEnds = live
    return live.len()
}

// A red ring on the ground: something lands here. (round 42: a ring model - core.nut AoeRing - with the side's icon:
// side "boss" here, "creature" from npcs.nut, a class's "human" / "zombie"; the old ring of glows if AoeCfg is off)
// Returns what it spawned (round 43d: a mark tied to something - the Dark Standard's ward - goes when it does).
function DungeonCartoon::BossRing(center, radius, life, color = null, n = 14, side = "boss")
{
    local bc = DungeonCartoon.BossCfg
    if (color == null)
        color = bc.warnColor
    if (side == "boss")
        DungeonCartoon.BossHazardNote(color, life)   // (2026-10-25: counted - a boss type's pace waits while the floor's full)
    local out = []
    if (DungeonCartoon.AoeCfg.enabled)
    {
        out.append(DungeonCartoon.AoeRing(center, radius, color, life, side))
        if (DungeonCartoon.WarnBright && side == "boss")
            out.append(DungeonCartoon.AoeRing(center, radius + 16.0, bc.warnEdge, life, null, false))   // (the bright warnings' yellow edge)
        return out
    }
    local bright = DungeonCartoon.WarnBright
    for (local i = 0; i < n; i++)
    {
        local a = i * 6.2831853 / n
        local p = Vector(center.x + cos(a) * radius, center.y + sin(a) * radius, center.z + 10.0)
        local spr = SpawnEntityFromTable("env_sprite", { origin = p, model = bc.sprite, rendermode = 5, rendercolor = color, renderamt = bright ? 255 : 230, scale = bright ? 0.7 : 0.4, spawnflags = 1 })
        if (spr != null)
            EntFireByHandle(spr, "Kill", "", life, null, null)
        out.append(spr)
        if (bright)
        {
            // (its edge: yellow, just outside - between the red ones)
            local a2 = a + 3.1415927 / n
            local q = Vector(center.x + cos(a2) * (radius + 14.0), center.y + sin(a2) * (radius + 14.0), center.z + 12.0)
            local edge = SpawnEntityFromTable("env_sprite", { origin = q, model = bc.sprite, rendermode = 5, rendercolor = bc.warnEdge, renderamt = 255, scale = 0.45, spawnflags = 1 })
            if (edge != null)
                EntFireByHandle(edge, "Kill", "", life, null, null)
            out.append(edge)
        }
    }
    local mid = SpawnEntityFromTable("env_sprite", { origin = center + Vector(0, 0, 12), model = bc.sprite, rendermode = 5, rendercolor = color, renderamt = bright ? 220 : 160, scale = radius / 150.0, spawnflags = 1 })
    if (mid != null)
        EntFireByHandle(mid, "Kill", "", life, null, null)
    out.append(mid)
    return out
}

function DungeonCartoon::SetWarnBright(on)
{
    DungeonCartoon.WarnBright = on
    return on
}

// A red line of glows: a charge / an eruption runs along here.
function DungeonCartoon::BossLine(start, dir, length, spacing, life)
{
    local bc = DungeonCartoon.BossCfg
    if (DungeonCartoon.AoeCfg.enabled)
    {
        DungeonCartoon.AoeBar(start, dir, length, bc.warnColor, life)   // (round 42: bars - core.nut)
        return
    }
    for (local d = spacing; d <= length; d += spacing)
    {
        local p = start + dir * d + Vector(0, 0, 10)
        local bright = DungeonCartoon.WarnBright
        local spr = SpawnEntityFromTable("env_sprite", { origin = p, model = bc.sprite, rendermode = 5, rendercolor = bc.warnColor, renderamt = bright ? 255 : 220, scale = bright ? 0.8 : 0.45, spawnflags = 1 })
        if (spr != null)
            EntFireByHandle(spr, "Kill", "", life, null, null)
        if (bright)
        {
            local core = SpawnEntityFromTable("env_sprite", { origin = p + Vector(0, 0, 2), model = bc.sprite, rendermode = 5, rendercolor = bc.warnEdge, renderamt = 255, scale = 0.3, spawnflags = 1 })
            if (core != null)
                EntFireByHandle(core, "Kill", "", life, null, null)
        }
    }
}

// The warning flash: a red glow on it for a moment.
function DungeonCartoon::BossTell(s, time)
{
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, DungeonCartoon.BossCfg.warnColor, 1.2 * s.curScale, time)
}

// (round 47 - edicts: a boss's death had 40 shakes alive at once) at most ShakeCfg.max screen shakes at once - a shake on top of
// a shake adds nothing you'd see; past it, skipped
DungeonCartoon.ShakeCfg <- { max = 4 }
DC_EveryRound(function() { DungeonCartoon.ShakeLive <- [] })
function DungeonCartoon::ShakeRoom()
{
    local keep = []
    foreach (e in DungeonCartoon.ShakeLive)
        if (e != null && e.IsValid())
            keep.append(e)
    DungeonCartoon.ShakeLive = keep
    return keep.len() < DungeonCartoon.ShakeCfg.max
}

function DungeonCartoon::BossShake(pos, amp, radius, time)
{
    if (!DungeonCartoon.ShakeRoom())
        return
    local sh = SpawnEntityFromTable("env_shake", { origin = pos, amplitude = amp, radius = radius, duration = time, frequency = 40.0, spawnflags = 0 })
    if (sh == null)
        return
    DungeonCartoon.ShakeLive.append(sh)
    sh.AcceptInput("StartShake", "", null, null)
    EntFireByHandle(sh, "Kill", "", time + 0.5, null, null)
}

function DungeonCartoon::BossSetScale(s, scale, time)
{
    s.curScale = scale
    try { s.h.SetModelScale(scale, time) }
    catch (e) { NetProps.SetPropFloat(s.h, "m_flModelScale", scale) }
    if (s.idx in DungeonCartoon.Summons)
    {
        local e = DungeonCartoon.Summons[s.idx]
        e.pad  = s.bt.radius * scale
        e.hpad = s.bt.height * 0.5 * scale
    }
}

function DungeonCartoon::BossTint(s)
{
    return (s.phase > 0) ? s.bt.phases[s.phase - 1].color : "255 255 255"
}

function DungeonCartoon::BossSound(kind, ent, pos = null)
{
    if (!DungeonCartoon.SoundCfg.enabled)
        return
    // the boss making it: its own sound if it has one (BossSoundSets - Bosses2.nut), else the shared one
    local s = DungeonCartoon.BossSoundOwner(ent, pos)
    local set = (s != null && ("sounds" in s.bt)) ? s.bt.sounds : null
    local name = DungeonCartoon.PickSound((set != null && (kind in set)) ? set[kind] : DungeonCartoon.BossSounds[kind]) // (one file, or one of a list)
    if (name == null)
        return
    name = DungeonCartoon.MusicChanName(name)   // (round 47 - the user: combat sounds on the music volume)
    PrecacheSound(name)
    local big = kind == "roar" || kind == "death" // (heard across the whole arena)
    local p = { sound_name = name, channel = 0, volume = 1.0, sound_level = big ? 105 : 95, pitch = RandomInt(94, 103), filter_type = 5 }
    if (ent != null && ent.IsValid())
    {
        p.entity <- ent
        p.origin <- ent.GetCenter()
    }
    else if (pos != null)
        p.origin <- pos
    EmitSoundEx(p)
}

// Which boss a sound is from: the boss itself, one of its minions / drones,
// or (a sound at a spot) the nearest boss.
function DungeonCartoon::BossSoundOwner(ent, pos)
{
    if (ent != null && ent.IsValid())
    {
        local idx = ent.entindex()
        if (idx in DungeonCartoon.Bosses)
            return DungeonCartoon.Bosses[idx]
        local sc = ent.GetScriptScope()
        if (sc != null && ("boss" in sc) && typeof sc.boss == "table" && ("bt" in sc.boss))
            return sc.boss
        pos = ent.GetOrigin()
    }
    if (pos == null)
        return null
    local best = null, bd = 1e12
    foreach (idx, s in DungeonCartoon.Bosses)
    {
        if (!s.h.IsValid())
            continue
        local d = (s.h.GetOrigin() - pos).LengthSqr()
        if (d < bd)
        {
            bd = d
            best = s
        }
    }
    return best
}

// Where it lands if it goes `dist` toward `dir` from `from` (stops at walls,
// and on the ground).
function DungeonCartoon::BossLandSpot(s, from, to)
{
    local chest = Vector(0, 0, 60)
    local f = DC_TraceLine(from + chest, to + chest, s.h)
    local spot = to
    if (f < 1.0)
    {
        local d = to - from
        local l = d.Length()
        spot = from + d * ((l * f - 70.0 > 0.0) ? (l * f - 70.0) / l : 0.0)
    }
    local gz = DungeonCartoon.SummonGroundZ(s.h, spot.x, spot.y, spot.z + 200.0, 700.0)
    return Vector(spot.x, spot.y, (gz != null) ? gz : spot.z)
}

// =============================================================================
// Shared bits of the round 13 attacks (the user: more attacks for every boss - here and in Bosses2.nut)
// =============================================================================
DC_EveryRound(function() { DungeonCartoon.BossFxCount <- 0 }) // (names for the effects - round 44: 256 of each kind, cycled - the string pool)

// What an attack here spawned that outlives the attack (a cage, a standard, coils): killed with the boss (BossLeftovers).
function DungeonCartoon::BossKeep(s, e)
{
    if (e == null)
        return e
    if (!("leftovers" in s))
        s.leftovers <- []
    s.leftovers.append(e)
    return e
}

// The boss is gone (dead, removed): everything its attacks here left behind goes too.
function DungeonCartoon::BossLeftovers(s)
{
    if ("leftovers" in s)
    {
        foreach (e in s.leftovers)
        {
            if (e == null || !e.IsValid())
                continue
            local i = e.entindex()
            if (i in DungeonCartoon.Summons)
                delete DungeonCartoon.Summons[i]
            e.Kill()
        }
        s.leftovers = []
    }
    DungeonCartoon.BossWhiteoutEnd(s)
}

// A glow riding on a player (over their head) for `life` s - named, so a beam can end on it.
function DungeonCartoon::BossMarkOn(s, p, color, life, scale = 0.5, up = 90.0)
{
    if (s != null && p != s.h)
        DungeonCartoon.BossMarkHook(s, "mark", [p])   // (2026-10-20: a targeted attack marks them - their warning)
    DungeonCartoon.BossFxCount++
    local nm = "dc_markb_" + (DungeonCartoon.BossFxCount % 256)
    local g = SpawnEntityFromTable("env_sprite", { origin = p.GetOrigin() + Vector(0, 0, up), model = DungeonCartoon.BossCfg.sprite, rendermode = 5,
        rendercolor = color, renderamt = 255, scale = scale, spawnflags = 1, targetname = nm })
    if (g == null)
        return null
    g.AcceptInput("SetParent", "!activator", DungeonCartoon.FxHolder(p), null)
    EntFireByHandle(g, "Kill", "", life, null, null)
    return DungeonCartoon.BossKeep(s, g)
}

// A beam between two named entities for `life` s.
function DungeonCartoon::BossTether(s, a, b, color, width, life, noise = 2.0)
{
    local bm = SpawnEntityFromTable("env_beam", { origin = Vector(0, 0, 0), LightningStart = a, LightningEnd = b, texture = "sprites/laserbeam.vmt",
        rendercolor = color, renderamt = 230, BoltWidth = width, NoiseAmplitude = noise, life = 0.0, spawnflags = 1 })
    if (bm == null)
        return null
    bm.AcceptInput("TurnOn", "", null, null)
    EntFireByHandle(bm, "Kill", "", life, null, null)
    return DungeonCartoon.BossKeep(s, bm)
}

// A named glow at a spot (a beam's end, a crystal, an orb).
function DungeonCartoon::BossDot(s, pos, color, scale, life, alpha = 255)
{
    DungeonCartoon.BossFxCount++
    local g = SpawnEntityFromTable("env_sprite", { origin = pos, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = color,
        renderamt = alpha, scale = scale, spawnflags = 1, targetname = "dc_dot_" + (DungeonCartoon.BossFxCount % 256) })
    if (g == null)
        return null
    EntFireByHandle(g, "Kill", "", life, null, null)
    return DungeonCartoon.BossKeep(s, g)
}

// A ring of glows that can be moved and resized (BossRingMove) - a cage, a mark that follows someone.
function DungeonCartoon::BossRingEnts(s, center, radius, color, n, life, scale = 0.4)
{
    local r = { ents = [], radius = radius }
    if (DungeonCartoon.AoeCfg.enabled)
    {
        local g = DungeonCartoon.BossKeep(s, DungeonCartoon.AoeRing(center, radius, color, life, null, false))   // (round 42: one ring model)
        if (g != null)
            r.ents.append(g)
        r.aoe <- true
        return r
    }
    for (local i = 0; i < n; i++)
    {
        local a = i * 6.2831853 / n
        local g = DungeonCartoon.BossDot(s, center + Vector(cos(a) * radius, sin(a) * radius, 10.0), color, scale, life, 230)
        if (g != null)
            r.ents.append(g)
    }
    return r
}

function DungeonCartoon::BossRingMove(r, center, radius = null)
{
    if (radius != null)
        r.radius = radius
    if ("aoe" in r)
    {
        foreach (g in r.ents)
            DungeonCartoon.AoeRingSet(g, center, r.radius)
        return
    }
    local n = r.ents.len()
    foreach (i, g in r.ents)
    {
        if (!g.IsValid())
            continue
        local a = i * 6.2831853 / n
        g.SetAbsOrigin(center + Vector(cos(a) * r.radius, sin(a) * r.radius, 10.0))
    }
}

function DungeonCartoon::BossRingKill(r)
{
    foreach (g in r.ents)
        if (g.IsValid())
            g.Kill()
    r.ents = []
}

// Humans within `width` of the line a -> b (flat), at about its height.
function DungeonCartoon::BossNearSegment(a, b, width, height = 110.0)
{
    local out = []
    local d = Vector(b.x - a.x, b.y - a.y, 0)
    local L = d.Length()
    if (L < 1.0)
        return DungeonCartoon.BossHumans(a, width)
    local ux = d.x / L, uy = d.y / L
    local mid = Vector((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5)
    foreach (p in DungeonCartoon.BossHumans(mid, L * 0.5 + width + 20.0))
    {
        local o = p.GetOrigin()
        local ox = o.x - a.x, oy = o.y - a.y
        local t = ox * ux + oy * uy
        if (t < -width || t > L + width)
            continue
        local px = ox - ux * t, py = oy - uy * t
        if (px * px + py * py > width * width)
            continue
        local k = t / L
        if (k < 0.0) k = 0.0
        if (k > 1.0) k = 1.0
        if (fabs(o.z - (a.z + (b.z - a.z) * k)) > height)
            continue
        out.append(p)
    }
    return out
}

// The point `dist` along `dir` from `from` - or where a wall stops it first (a little short of the wall).
function DungeonCartoon::BossReach(s, from, dir, dist)
{
    local f = DC_TraceLine(from, from + dir * dist, s.h)
    local l = dist * f - ((f < 1.0) ? 30.0 : 0.0)
    if (l < 0.0)
        l = 0.0
    return from + dir * l
}

// Something of a boss's the humans can destroy (a standard, a coil, an ice tomb): a prop in the skeletons' list, so
// every human hit that hurts skeletons hurts it. think(o, now) every 0.1 s while it stands; onDie(o, killed).
function DungeonCartoon::BossObject(s, pos, model, label, hp, scale, color, think = null, onDie = null)
{
    PrecacheModel(model)
    local h = SpawnEntityFromTable("prop_dynamic_override", { origin = pos, angles = Vector(0, RandomFloat(0.0, 360.0), 0), model = model, solid = 0,
        rendermode = 1, renderamt = 235, rendercolor = color })
    if (h == null)
        return null
    NetProps.SetPropInt(h, "m_takedamage", 0) // only script damage (human abilities)
    try { h.SetModelScale(scale, 0.0) } catch (e) {}
    h.ValidateScriptScope()
    local o = h.GetScriptScope()
    o.h      <- h
    o.boss   <- s
    o.label  <- label
    o.hp     <- hp
    o.maxHp  <- hp
    o.cfg    <- { health = hp }
    o.dying  <- false
    o.dead   <- false
    o.idx    <- h.entindex()
    o.tick   <- think
    o.onDie  <- onDie
    o.Think  <- DungeonCartoon.BossObjectThink
    AddThinkToEnt(h, "Think")
    DungeonCartoon.Summons[o.idx] <- { prop = h, ownerIdx = -1, bossMinion = true, keepSkin = true, pad = 24.0 * scale, hpad = 40.0 * scale }
    DungeonCartoon.BossKeep(s, h)
    return o
}

function DungeonCartoon::BossObjectThink()
{
    local o = self.GetScriptScope()
    if (o == null || o.dead)
        return 1.0
    if (o.hp <= 0.0 || o.boss.dead || !o.boss.h.IsValid())
    {
        DungeonCartoon.BossObjectDie(o, o.hp <= 0.0)
        return 1.0
    }
    if (o.tick != null)
        o.tick(o, Time())
    return 0.1
}

function DungeonCartoon::BossObjectDie(o, killed)
{
    if (o.dead)
        return
    o.dead  = true
    o.dying = true
    if (o.idx in DungeonCartoon.Summons)
        delete DungeonCartoon.Summons[o.idx]
    if (o.onDie != null)
        o.onDie(o, killed)
    if (o.h.IsValid())
    {
        DungeonCartoon.Fx(o.h.GetOrigin() + Vector(0, 0, 30), "gnoll_spell", 0.8)
        o.h.Kill()
    }
}

// A ring that lands `delay` s after it shows: c - radius, damage, push (+ frost / fx / color).
function DungeonCartoon::BossDrop(s, spot, c, delay, color = null, fx = "fireball_impact", sound = "impact")
{
    DungeonCartoon.BossRing(spot, c.radius, delay, color, 10)
    DungeonCartoon.RunOverTime(spot, delay + 0.5, { bs = s, spot = spot }, function(v) {
        if (Time() - v.started < delay)
            return true
        if (v.bs.dead)
            return false
        DungeonCartoon.Fx(v.spot + Vector(0, 0, 10), fx, 0.8)
        DungeonCartoon.BossSound(sound, null, v.spot)
        if ("frost" in c)
            v.bs.frostNext <- c.frost
        DungeonCartoon.BossHitRadius(v.bs, v.spot, c.radius, c.damage, c.push)
        return false
    })
}

// The ground under a spot near `z` (or the spot).
function DungeonCartoon::BossFloorAt(x, y, z)
{
    local gz = DungeonCartoon.SummonGroundZ(null, x, y, z + 60.0, 400.0)
    return Vector(x, y, (gz != null) ? gz : z)
}

// Is `p` looking at `pos` (within `cone` degrees of it)?
function DungeonCartoon::LooksAt(p, pos, cone)
{
    local f = p.EyeAngles().Forward()
    local d = pos - p.EyePosition()
    local l = d.Length()
    if (l < 1.0)
        return true
    return (f.x * d.x + f.y * d.y + f.z * d.z) / l >= cos(cone * 0.01745329)
}

// Taken out of a freeze / a root early (the tomb broken): moving and jumping again at once.
function DungeonCartoon::Unroot(p)
{
    if (p == null || !p.IsValid())
        return
    if (p in DungeonCartoon.Frost)
        DungeonCartoon.Frost[p].frozenUntil = Time()
    DungeonCartoon.ApplySlow(p, 1.0, 0.05)
    local d = DungeonCartoon.RecordOf(p)
    if (d != null && ("noJumpUntil" in d))
        d.noJumpUntil = Time()
    DungeonCartoon.CenterMsg(p, "FREE!", 1.0)
}

function DungeonCartoon::BossWhen_TwoHumans(s)
{
    return DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange).len() >= 2
}

// Damage it takes, through what its attacks here put on it (the Knight's standard, the oath, the Clanker's
// capacitor) - from DamageBoss.
function DungeonCartoon::BossWards(s, damage, player, now)
{
    if (("standard" in s) && s.standard != null && !s.standard.dead && s.standard.h.IsValid())
    {
        local c = s.bt.standard
        local o = s.h.GetOrigin() - s.standard.h.GetOrigin()
        if (o.x * o.x + o.y * o.y <= c.radius * c.radius)
        {
            damage *= c.guard
            if (player != null)
            {
                local key = player.entindex()
                if (!(key in s.blockMsgAt) || now >= s.blockMsgAt[key])
                {
                    s.blockMsgAt[key] <- now + 2.0
                    DungeonCartoon.CenterMsg(player, "WARDED by his Dark Standard - destroy it, or lure him away from it!", 1.5)
                }
            }
        }
    }
    if (("oath" in s) && s.oath != null && player != null && player == s.oath.who && now < s.oath.until)
        s.oath.hits++
    if (("capacitor" in s) && s.capacitor != null && now < s.capacitor.until)
        s.capacitor.stored += damage
    return damage
}

// What its health bar adds for these (the standard, the capacitor).
function DungeonCartoon::BossWardTag(s, now)
{
    local tag = ""
    if (("standard" in s) && s.standard != null && !s.standard.dead)
        tag += "   WARDED NEAR HIS STANDARD"
    if (("capacitor" in s) && s.capacitor != null && now < s.capacitor.until)
        tag += "   CHARGING: " + s.capacitor.stored.tointeger()
    if (("oath" in s) && s.oath != null && now < s.oath.until)
        tag += "   OATH: " + s.oath.hits + "/" + s.bt.oath.hits
    return tag
}


// =============================================================================
// THE BONE COLOSSUS
// =============================================================================
function DungeonCartoon::Boss_cl_punch(s)
{
    local c = s.bt.punch
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_punch", 1.6)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "punch", "melee_unarmed_punch", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
        }],
    ], function(s, t, dt) { if (t < T * c.at && s.target != null) DungeonCartoon.BossFace(s, s.target.GetOrigin() - s.h.GetOrigin(), dt, 240.0) })
}

function DungeonCartoon::Boss_cl_kick(s)
{
    local c = s.bt.kick
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_kick", 2.2)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "kick", "melee_unarmed_kick", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
        }],
    ], function(s, t, dt) { if (t < T * c.at && s.target != null) DungeonCartoon.BossFace(s, s.target.GetOrigin() - s.h.GetOrigin(), dt, 200.0) })
}

// Ground Smash: grows as it raises its fists; a red ring shows the shockwave;
// it slams - the shockwave rolls along the floor (JUMP over it). Enraged: a
// second, wider ring follows.
function DungeonCartoon::Boss_cl_smash(s)
{
    local c   = s.bt.smash
    local T   = DungeonCartoon.BossAnimTime(s, "melee_unarmed_smash", 4.4)
    local hit = T * c.at
    local pos = s.h.GetOrigin()
    local two = s.phase >= 1
    DungeonCartoon.BossRing(pos, c.radius, hit)
    if (two)
        DungeonCartoon.BossRing(pos, c.radius2, hit + 0.5, "255 120 20")
    DungeonCartoon.BossSetScale(s, s.baseScale * 1.12, hit * 0.8)
    DungeonCartoon.BossTell(s, hit)
    local events = [
        [hit, function(s) {
            local p = s.h.GetOrigin()
            DungeonCartoon.BossSetScale(s, s.baseScale, 0.25)
            DungeonCartoon.BossSound("impact", null, p)
            DungeonCartoon.BossShake(p, 12.0, 1200.0, 1.0)
            // (round 47 - the user: "a crazy large fog particle" - it was 10 dust clouds at once) 4, round the ring
            for (local i = 0; i < 4; i++)
            {
                local a = i * 1.5707963
                DungeonCartoon.Fx(p + Vector(cos(a) * c.radius * 0.6, sin(a) * c.radius * 0.6, 8), "shockwave_b", 1.2)
            }
            DungeonCartoon.BossHitRadius(s, p, c.radius, c.damage, c.push, true)
        }],
    ]
    if (two)
        events.append([hit + 0.5, function(s) {
            local p = s.h.GetOrigin()
            DungeonCartoon.BossSound("impact", null, p)
            for (local i = 0; i < 14; i++)
            {
                local a = i * 0.4487989
                DungeonCartoon.Fx(p + Vector(cos(a) * c.radius2 * 0.8, sin(a) * c.radius2 * 0.8, 8), "shockwave_b", 1.2)
            }
            DungeonCartoon.BossHitRadius(s, p, c.radius2, c.damage, c.push, true, c.radius - 60.0)
        }])
    DungeonCartoon.BossAct(s, "smash", "melee_unarmed_smash", T + (two ? 0.3 : 0.0), events)
}

// Colossus Rush: stops, glares (a red line shows its path), then charges
// straight along it - through anyone in the way. Hitting a wall stuns it.
// Enraged: charges twice.
function DungeonCartoon::Boss_cl_charge(s)
{
    DungeonCartoon.BossChargeOnce(s, (s.phase >= 1) ? 2 : 1)
}

function DungeonCartoon::BossChargeOnce(s, left)
{
    local c = s.bt.charge
    if (s.target == null)
        return
    local pos = s.h.GetOrigin()
    local d   = s.target.GetOrigin() - pos
    d.z = 0
    if (d.LengthSqr() < 1.0)
        d = DungeonCartoon.BossFwd(s)
    d.Norm()
    DungeonCartoon.BossFaceNow(s, d)
    DungeonCartoon.BossLine(pos, d, c.speed * c.time, 80.0, c.windup + c.time)
    DungeonCartoon.BossTell(s, c.windup)
    DungeonCartoon.BossSound("roar", s.h)
    local hitSet = {}
    DungeonCartoon.BossAct(s, "charge", s.bt.hit, c.windup + c.time, [
        [c.windup, function(s) { DungeonCartoon.BossAnim(s, s.bt.run, true) }],
    ], function(s, t, dt) {
        if (t < c.windup)
            return
        local p0 = s.h.GetOrigin()
        s.cfg.speed = c.speed
        s.onPath = false
        s.dropOK = false
        local heading = DungeonCartoon.SummonMove(s.h, s, p0, d, dt)
        if (heading == null || heading.x * d.x + heading.y * d.y < 0.5) // stopped, or turned hard along a wall
        {
            // Into a wall: stunned.
            DungeonCartoon.BossSound("impact", null, p0)
            DungeonCartoon.BossShake(p0, 10.0, 900.0, 0.8)
            DungeonCartoon.Fx(p0 + d * 50.0 + Vector(0, 0, 60), "sword_impact", 1.0)
            DungeonCartoon.BossStagger(s, c.crashStun)
            return
        }
        local p1 = s.h.GetOrigin()
        foreach (p in DungeonCartoon.BossHumans(p1, c.width))
        {
            if (p in hitSet)
                continue
            hitSet[p] <- true
            DungeonCartoon.BossHurt(s, p, c.damage, c.push, p1 - d * 40.0)
        }
        if (Time() >= s.stepAt)
        {
            s.stepAt = Time() + 0.25
            DungeonCartoon.BossSound("step", s.h)
            DungeonCartoon.Fx(p1 + Vector(0, 0, 6), "dc_dust_puff", 0.8)
        }
    }, function(s) {
        if (left > 1 && !s.dead && Time() >= s.staggerUntil)
            DungeonCartoon.BossChargeOnce(s, left - 1) // enraged: again, re-aimed
    })
}

// =============================================================================
// THE HEADSMAN
// =============================================================================
function DungeonCartoon::Boss_hs_slash(s)
{
    local c = s.bt.slash
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 2.0)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "slash", "melee_1h_slash", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
        }],
    ], function(s, t, dt) { if (t < T * c.at && s.target != null) DungeonCartoon.BossFace(s, s.target.GetOrigin() - s.h.GetOrigin(), dt, 260.0) })
}

// Stab: lunges forward, a long narrow thrust.
function DungeonCartoon::Boss_hs_stab(s)
{
    local c = s.bt.stab
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_stab", 1.8)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "stab", "melee_1h_stab", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
        }],
    ], function(s, t, dt) {
        if (t < T * c.at * 0.6)
        {
            if (s.target != null)
                DungeonCartoon.BossFace(s, s.target.GetOrigin() - s.h.GetOrigin(), dt, 300.0)
        }
        else if (t < T * c.at)
        {
            s.cfg.speed = c.lunge / (T * c.at * 0.4)
            DungeonCartoon.SummonMove(s.h, s, s.h.GetOrigin(), DungeonCartoon.BossFwd(s), dt)
        }
    })
}

// Iron Guard: raises his guard - hits from the front barely hurt (go round
// him!) - then answers with a riposte.
function DungeonCartoon::Boss_hs_guard(s)
{
    local g  = s.bt.guard
    local r  = g.riposte
    local T1 = DungeonCartoon.BossAnimTime(s, "melee_block", 1.4)
    local T3 = DungeonCartoon.BossAnimTime(s, "melee_block_attack", 1.35)
    local hitAt = T1 + g.hold + T3 * r.at
    DungeonCartoon.BossAct(s, "guard", "melee_block", T1 + g.hold + T3, [
        [T1 * 0.6, function(s) {
            s.guarding = true
            DungeonCartoon.BossAnim(s, "melee_blocking")
            DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, "150 200 255", 1.4 * s.curScale, g.hold + T1 * 0.4)
            DungeonCartoon.BossSound("block", s.h)
        }],
        [T1 + g.hold, function(s) {
            s.guarding = false
            DungeonCartoon.BossAnim(s, "melee_block_attack", true)
            DungeonCartoon.BossTell(s, T3 * r.at)
        }],
        [hitAt, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, r.range, r.angle, r.damage, r.push)
        }],
    ], function(s, t, dt) {
        if (t < T1 + g.hold && s.target != null)
            DungeonCartoon.BossFace(s, s.target.GetOrigin() - s.h.GetOrigin(), dt, 150.0) // turns (slowly) to keep his guard on you
    }, function(s) { s.guarding = false })
}

// Executioner's Leap: crouches, leaps high at someone (growing as he comes
// down on them - a red ring marks where), slams. Later phases: again, and again.
function DungeonCartoon::Boss_hs_leap(s)
{
    DungeonCartoon.BossLeapOnce(s, s.bt.leap.chain[(s.phase < 3) ? s.phase : 2], true)
}

function DungeonCartoon::BossLeapOnce(s, left, first = false)
{
    local c = s.bt.leap
    local tgt = s.target
    // the first leap at the one it picked; the next ones at anyone in range
    if (!first || tgt == null)
    {
        local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1300.0)
        if (pool.len() > 0)
            tgt = pool[RandomInt(0, pool.len() - 1)]
    }
    if (tgt == null)
        return
    DungeonCartoon.BossLeapTo(s, "leap", tgt.GetOrigin(), c, function(s) {
        if (left > 1 && !s.dead && Time() >= s.staggerUntil)
            DungeonCartoon.BossLeapOnce(s, left - 1)
    })
}

// Crouch, leap (growing in the air), slam down at `spot` - c: windup, flight,
// height, radius, damage, push.
function DungeonCartoon::BossLeapTo(s, name, spot, c, fin = null)
{
    local from = s.h.GetOrigin()
    local to   = DungeonCartoon.BossLandSpot(s, from, spot)
    DungeonCartoon.BossFaceNow(s, to - from)
    DungeonCartoon.BossRing(to, c.radius, c.windup + c.flight)
    DungeonCartoon.BossSetScale(s, s.baseScale * 0.9, c.windup)
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossAct(s, name, s.bt.hit, c.windup + c.flight + 0.4, [
        [c.windup, function(s) {
            DungeonCartoon.BossAnim(s, ("leapAnim" in s.bt) ? s.bt.leapAnim : "melee_1h_slash", true)   // (round 46: its own - the Broodmother's pounce)
            DungeonCartoon.BossSetScale(s, s.baseScale * 1.25, c.flight * 0.5)
            DungeonCartoon.Fx(from + Vector(0, 0, 8), "dc_dust_burst", 1.0)
        }],
        [c.windup + c.flight * 0.5, function(s) { DungeonCartoon.BossSetScale(s, s.baseScale * 1.1, c.flight * 0.5) }],
        [c.windup + c.flight, function(s) {
            s.h.SetAbsOrigin(to)
            s.grounded = true
            s.vz = 0.0
            DungeonCartoon.BossSetScale(s, s.baseScale, 0.3)
            DungeonCartoon.BossSound("impact", null, to)
            DungeonCartoon.BossShake(to, 12.0, 1000.0, 0.8)
            DungeonCartoon.Fx(to + Vector(0, 0, 8), "shockwave_b", 1.5)
            DungeonCartoon.Fx(to + Vector(0, 0, 20), "fireball_impact", 1.0)
            DungeonCartoon.BossHitRadius(s, to, c.radius, c.damage, c.push)
        }],
    ], function(s, t, dt) {
        if (t < c.windup || t > c.windup + c.flight)
            return
        local k = (t - c.windup) / c.flight
        local p = from + (to - from) * k
        s.h.SetAbsOrigin(Vector(p.x, p.y, p.z + c.height * 4.0 * k * (1.0 - k)))
    }, fin)
}

// Whirlwind: spins, axe out, toward you - everything near him gets hit
// again and again. Dizzy for a moment after.
function DungeonCartoon::Boss_hs_whirl(s)
{
    local c = s.bt.whirl
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 2.0)
    local nextHit = [0.0]
    local nextAnim = [0.0]
    DungeonCartoon.BossTell(s, 0.6)
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossAct(s, "whirl", "melee_1h_slash", 0.6 + c.time + c.dizzy, [
        [0.6 + c.time, function(s) { DungeonCartoon.BossAnim(s, s.bt.hit, true) }],
    ], function(s, t, dt) {
        if (t < 0.6 || t > 0.6 + c.time)
            return
        s.yaw += c.spin * dt
        s.h.SetLocalAngles(QAngle(0, s.yaw, 0))
        if (s.target != null)
        {
            local pos = s.h.GetOrigin()
            local d = s.target.GetOrigin() - pos
            d.z = 0
            if (d.LengthSqr() > 400.0)
            {
                d.Norm()
                s.cfg.speed = c.speed
                DungeonCartoon.SummonMove(s.h, s, pos, d, dt)
            }
        }
        if (t >= nextAnim[0])
        {
            nextAnim[0] = t + T * 0.6
            s.h.AcceptInput("SetAnimation", "melee_1h_slash", null, null)
        }
        if (t >= nextHit[0])
        {
            nextHit[0] = t + c.every
            local p = s.h.GetOrigin()
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.Fx(p + Vector(0, 0, 8), "dc_dust_burst", 0.6)
            DungeonCartoon.BossHitRadius(s, p, c.radius * s.curScale, c.damage, c.push)
        }
    })
}

// =============================================================================
// THE TWIN-FANG WARLORD
// =============================================================================
function DungeonCartoon::Boss_tf_slash(s)
{
    local c = s.bt.slash
    local T = DungeonCartoon.BossAnimTime(s, "melee_dualwield_slash", 1.35)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "slash", "melee_dualwield_slash", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
        }],
    ], function(s, t, dt) { if (t < T * c.at && s.target != null) DungeonCartoon.BossFace(s, s.target.GetOrigin() - s.h.GetOrigin(), dt, 320.0) })
}

// Slash Combo: three blows while stepping in - the last one throws you.
function DungeonCartoon::Boss_tf_combo(s)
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
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, push)
        }])
    }
    DungeonCartoon.BossAct(s, "combo", "melee_dualwield_slashcombo", T, events, function(s, t, dt) {
        if (s.target != null)
            DungeonCartoon.BossFace(s, s.target.GetOrigin() - s.h.GetOrigin(), dt, 200.0)
        s.cfg.speed = c.lunge / T * 3.0
        DungeonCartoon.SummonMove(s.h, s, s.h.GetOrigin(), DungeonCartoon.BossFwd(s), dt)
    })
}

// Cataclysm Slam: a red line shows the way; both weapons slam down and the
// ground erupts along it, pillar after pillar - step aside. Last phase: three lines.
function DungeonCartoon::Boss_tf_cata(s)
{
    local c   = s.bt.cata
    local T   = DungeonCartoon.BossAnimTime(s, "melee_2h_slam", 3.6)
    local hit = T * c.at
    local lockAt = (hit - c.lock > 0.0) ? hit - c.lock : 0.0
    local tg  = s.target
    local fan = c.fan[(s.phase < 3) ? s.phase : 2]
    local st  = { lanes = [], hitSet = {} } // everyone is hit once per slam

    DungeonCartoon.BossSetScale(s, s.baseScale * 1.12, hit * 0.8)
    DungeonCartoon.BossTell(s, hit)

    local n = (c.length / c.spacing).tointeger()
    local events = [
        [lockAt, function(s) {
            // aim locked: the lanes show now - get out of them
            local pos = s.h.GetOrigin()
            local aim = DungeonCartoon.BossFwd(s)
            local dirs = [aim]
            if (fan > 0.0)
            {
                dirs.append(DungeonCartoon.SummonRotate(aim, fan))
                dirs.append(DungeonCartoon.SummonRotate(aim, -fan))
            }
            foreach (d in dirs)
            {
                local f   = DC_TraceLine(pos + Vector(0, 0, 40), pos + d * c.length + Vector(0, 0, 40), s.h)
                local len = c.length * f
                st.lanes.append([pos, d, len])
                local side = Vector(-d.y, d.x, 0)
                local warn = hit - lockAt + n * c.delay + 0.2
                DungeonCartoon.BossLine(pos + side * c.halfWidth, d, len, c.spacing * 0.8, warn)
                DungeonCartoon.BossLine(pos - side * c.halfWidth, d, len, c.spacing * 0.8, warn)
                DungeonCartoon.BossLine(pos, d, len, c.spacing * 1.6, warn)
            }
        }],
        [hit, function(s) {
            DungeonCartoon.BossSetScale(s, s.baseScale, 0.25)
            DungeonCartoon.BossSound("impact", null, s.h.GetOrigin())
            DungeonCartoon.BossShake(s.h.GetOrigin(), 14.0, 1600.0, 1.2)
        }],
    ]
    for (local i = 1; i <= n; i++)
    {
        local step = i
        events.append([hit + step * c.delay, function(s) {
            local dd = step * c.spacing
            foreach (L in st.lanes)
            {
                if (dd > L[2] + c.spacing * 0.5)
                    continue
                local p  = L[0] + L[1] * dd
                local gz = DungeonCartoon.SummonGroundZ(s.h, p.x, p.y, p.z + 80.0, 300.0)
                if (gz != null)
                    p = Vector(p.x, p.y, gz)
                local side = Vector(-L[1].y, L[1].x, 0)
                DungeonCartoon.Fx(p + Vector(0, 0, 10), "fireball_impact", 0.8)
                DungeonCartoon.Fx(p + side * (((step % 2) == 0) ? c.halfWidth * 0.7 : -c.halfWidth * 0.7) + Vector(0, 0, 10), "fireball_impact", 0.8)
                if (step % 3 == 1)
                    DungeonCartoon.BossSound("erupt", null, p)
                // this stretch of the lane: along the line, within halfWidth of it
                foreach (v in DungeonCartoon.BossHumans(p, c.halfWidth + c.spacing))
                {
                    if (v in st.hitSet || fabs(v.GetOrigin().z - p.z) > 160.0)
                        continue
                    local o = v.GetOrigin() - L[0]
                    local along = o.x * L[1].x + o.y * L[1].y
                    if (fabs(along - dd) > c.spacing * 0.5 + 8.0)
                        continue
                    local px = o.x - L[1].x * along, py = o.y - L[1].y * along
                    if (px * px + py * py > c.halfWidth * c.halfWidth)
                        continue
                    st.hitSet[v] <- true
                    DungeonCartoon.BossHurt(s, v, c.damage, c.push, p)
                }
            }
        }])
    }
    local total = (hit + n * c.delay + 0.3 > T) ? hit + n * c.delay + 0.3 : T
    DungeonCartoon.BossAct(s, "cataclysm", "melee_2h_slam", total, events, function(s, t, dt) {
        // tracks you while he winds up
        if (t < lockAt && tg != null && tg.IsValid())
            DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, c.turn)
    })
}

// Blade Dance: a red ring appears under someone - then he's there, blades
// first. Three times, a different victim each time if he can.
function DungeonCartoon::Boss_tf_dance(s)
{
    DungeonCartoon.BossDanceOnce(s, s.bt.dance.dashes, {})
}

function DungeonCartoon::BossDanceOnce(s, left, used)
{
    local c = s.bt.dance
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1600.0)
    local fresh = []
    foreach (p in pool)
        if (!(p in used))
            fresh.append(p)
    if (fresh.len() > 0)
        pool = fresh
    if (pool.len() == 0)
        return
    local tgt = pool[RandomInt(0, pool.len() - 1)]
    used[tgt] <- true

    local from = s.h.GetOrigin()
    local tp   = tgt.GetOrigin()
    local d    = tp - from
    d.z = 0
    local l = d.Length()
    if (l > 1.0)
        d = d * (1.0 / l)
    else
        d = DungeonCartoon.BossFwd(s)
    local to = DungeonCartoon.BossLandSpot(s, from, tp - d * 70.0)
    DungeonCartoon.BossRing(tp, c.radius, c.mark + c.dash)
    DungeonCartoon.BossTell(s, c.mark)
    DungeonCartoon.BossFaceNow(s, d)

    DungeonCartoon.BossAct(s, "dance", s.bt.ready, c.mark + c.dash + c.rest, [
        [c.mark, function(s) {
            DungeonCartoon.BossAnim(s, "melee_dualwield_slash", true)
            DungeonCartoon.BossSound("swing", s.h)
        }],
        [c.mark + c.dash, function(s) {
            s.h.SetAbsOrigin(to)
            s.grounded = true
            s.vz = 0.0
            DungeonCartoon.Fx(to + Vector(0, 0, 40), "sword_impact", 0.8)
            DungeonCartoon.BossHitRadius(s, to, c.radius, c.damage, c.push)
        }],
    ], function(s, t, dt) {
        if (t < c.mark || t > c.mark + c.dash)
            return
        local k = (t - c.mark) / c.dash
        local p = from + (to - from) * k
        s.h.SetAbsOrigin(p)
        DungeonCartoon.Fx(p + Vector(0, 0, 40), "dc_dust_trail", 0.5) // the afterimage trail
    }, function(s) {
        if (left > 1 && !s.dead && Time() >= s.staggerUntil)
            DungeonCartoon.BossDanceOnce(s, left - 1, used)
    })
}

// Crimson Tempest: swells up, glowing red, blades whirling - a ring of death
// grows around him (get OUT), then one huge slam. Worn out for a moment after.
function DungeonCartoon::Boss_tf_tempest(s)
{
    local c = s.bt.tempest
    local nextHit  = [0.0]
    local nextRing = [0.0]
    local nextAnim = [0.0]
    local T = DungeonCartoon.BossAnimTime(s, "melee_dualwield_slashcombo", 2.05)
    local TS = DungeonCartoon.BossAnimTime(s, "melee_2h_slam", 3.6)
    DungeonCartoon.BossSetScale(s, c.scale, c.grow)
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, "255 0 0", 2.0 * c.scale, c.grow + c.time + 1.0)
    DungeonCartoon.BossSound("roar", s.h)
    local slamAt = c.grow + c.time + TS * 0.55
    DungeonCartoon.BossAct(s, "tempest", s.bt.hit, c.grow + c.time + TS + c.tired, [
        [c.grow + c.time, function(s) {
            DungeonCartoon.BossAnim(s, "melee_2h_slam", true)
            DungeonCartoon.BossRing(s.h.GetOrigin(), c.slam.radius, TS * 0.55)
        }],
        [slamAt, function(s) {
            local p = s.h.GetOrigin()
            DungeonCartoon.BossSetScale(s, s.baseScale, 0.4)
            DungeonCartoon.BossSound("impact", null, p)
            DungeonCartoon.BossShake(p, 16.0, 1600.0, 1.5)
            DungeonCartoon.Fx(p + Vector(0, 0, 8), "shockwave", 2.0)
            DungeonCartoon.Fx(p + Vector(0, 0, 20), "fireball_impact", 1.2)
            DungeonCartoon.BossHitRadius(s, p, c.slam.radius, c.slam.damage, c.slam.push)
        }],
        [c.grow + c.time + TS, function(s) { DungeonCartoon.BossAnim(s, s.bt.idle, true) }], // worn out
    ], function(s, t, dt) {
        if (t < c.grow || t > c.grow + c.time)
            return
        local k = (t - c.grow) / c.time
        local r = c.from + (c.to - c.from) * k
        local p = s.h.GetOrigin()
        if (t >= nextAnim[0])
        {
            nextAnim[0] = t + T * 0.9
            s.h.AcceptInput("SetAnimation", "melee_dualwield_slashcombo", null, null)
        }
        if (t >= nextRing[0])
        {
            nextRing[0] = t + 0.5
            DungeonCartoon.BossRing(p, r + 60.0, 0.55, "255 0 0", 16)
        }
        if (t >= nextHit[0])
        {
            nextHit[0] = t + c.every
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitRadius(s, p, r, c.damage, c.push)
        }
        s.yaw += 240.0 * dt
        s.h.SetLocalAngles(QAngle(0, s.yaw, 0))
        if (s.target != null)
        {
            local d = s.target.GetOrigin() - p
            d.z = 0
            if (d.LengthSqr() > 400.0)
            {
                d.Norm()
                s.cfg.speed = 90.0
                DungeonCartoon.SummonMove(s.h, s, p, d, dt)
            }
        }
    })
}

// =============================================================================
// Things it throws: m = { from, to, speed, arc (height of the lob, 0 = straight),
// radius (hits humans it passes, 0 = none), damage, push, explode (radius at
// the end, 0 = none), exDamage, exPush, color, scale, back (flies back to the
// boss after), groundFx (a particle every so often along the way) }
// =============================================================================
function DungeonCartoon::BossMissile(s, m)
{
    local bc  = DungeonCartoon.BossCfg
    local spr = SpawnEntityFromTable("env_sprite", { origin = m.from, model = bc.sprite, rendermode = 5, rendercolor = m.color, renderamt = 255, scale = m.scale, spawnflags = 1 })
    // (round 47 - edicts: the trail is cosmetic - skipped on a busy server; the missile's glow always shows)
    local trail = (("CosmeticRoom" in DungeonCartoon) && !DungeonCartoon.CosmeticRoom()) ? null
        : SpawnEntityFromTable("env_spritetrail", { origin = m.from, spritename = "sprites/laserbeam.vmt", lifetime = 0.35,
        startwidth = 16.0, endwidth = 2.0, rendermode = 5, rendercolor = m.color, renderamt = 200 })
    if (trail != null && ("CosmeticAdd" in DungeonCartoon))
        DungeonCartoon.CosmeticAdd(trail)
    if (trail != null && spr != null)
        trail.AcceptInput("SetParent", "!activator", spr, null)

    local dist = (m.to - m.from).Length()
    local T = dist / m.speed
    if (T < 0.15)
        T = 0.15
    local life = T * (("back" in m && m.back) ? 3.0 : 1.0) + 1.5

    DungeonCartoon.RunOverTime(m.from, life, { bs = s, m = m, spr = spr, trail = trail, T = T, hit = {}, leg = 0, legT = 0.0, legFrom = m.from, fxAt = 0.0 }, function(v) {
        local m   = v.m
        local now = Time()
        local t   = now - v.started
        local p   = null
        local done = false

        if (v.leg == 0)
        {
            local k = t / v.T
            if (k >= 1.0)
            {
                k = 1.0
                done = true
            }
            p = v.legFrom + (m.to - v.legFrom) * k
            if (m.arc > 0.0)
                p = Vector(p.x, p.y, p.z + m.arc * 4.0 * k * (1.0 - k))
        }
        else
        {
            // flying back to the boss
            local home = (v.bs.h.IsValid() ? v.bs.h.GetOrigin() : m.from) + Vector(0, 0, 70)
            local cur  = v.spr.IsValid() ? v.spr.GetOrigin() : home
            local d    = home - cur
            local l    = d.Length()
            local stepL = m.speed * 0.03
            if (l <= stepL + 30.0)
            {
                p = home
                done = true
            }
            else
                p = cur + d * (stepL / l)
        }

        if (v.spr.IsValid())
            v.spr.SetAbsOrigin(p)

        if (m.radius > 0.0)
        {
            foreach (h in DungeonCartoon.BossHumans(p, m.radius))
            {
                if (h in v.hit || fabs(h.GetOrigin().z + 36.0 - p.z) > 64.0 + m.radius)
                    continue
                v.hit[h] <- true
                DungeonCartoon.BossHurt(v.bs, h, m.damage, m.push, p)
                if ("onHit" in m)
                    m.onHit(h)   // (2026-12-20: the Snowbeast's snowballs slow)
            }
        }
        if (("groundFx" in m) && now >= v.fxAt)
        {
            v.fxAt = now + 0.12
            DungeonCartoon.Fx(p, m.groundFx, 0.5)
        }

        if (!done)
            return true

        if (v.leg == 0)
        {
            if (m.explode > 0.0)
            {
                local gz = DungeonCartoon.SummonGroundZ(null, p.x, p.y, p.z + 40.0, 400.0)
                local at = Vector(p.x, p.y, (gz != null) ? gz : p.z)
                DungeonCartoon.Fx(at + Vector(0, 0, 10), "fireball_impact", 1.0)
                if (m.explode >= 150.0)
                    DungeonCartoon.Fx(at + Vector(0, 0, 8), "shockwave_b", 1.2)   // (round 47: only a big one raises a dust cloud - rocks don't)
                DungeonCartoon.BossSound("impact", null, at)
                DungeonCartoon.BossShake(at, 8.0, 700.0, 0.6)
                DungeonCartoon.BossHitRadius(v.bs, at, m.explode, m.exDamage, m.exPush)
            }
            if (("back" in m) && m.back && v.bs.h.IsValid())
            {
                v.leg = 1
                v.hit = {} // it can hit you again on the way back
                return true
            }
        }
        if (v.spr.IsValid())
            v.spr.Kill()
        if (v.trail != null && v.trail.IsValid())
            v.trail.Kill()
        return false
    })
}

// A red phantom copy of a boss (Twin Shadows) - just for show; it's moved by
// the attack that made it.
function DungeonCartoon::BossPhantom(s, pos, color, alpha)
{
    local ph = SpawnEntityFromTable("prop_dynamic_override", { origin = pos, angles = Vector(0, s.yaw, 0), model = s.bt.model, solid = 0,
        rendermode = 1, renderamt = alpha, rendercolor = color })
    if (ph == null)
        return null
    ph.AcceptInput("SetAnimation", s.bt.ready, null, null)
    try { ph.SetModelScale(s.curScale * 0.9, 0.0) } catch (e) {}
    return ph
}

// ------------------------------------------------------------ Bone Colossus, more
// Boulder Toss: rips up the ground and lobs a boulder at someone hanging back.
function DungeonCartoon::Boss_cl_boulder(s)
{
    local c = s.bt.boulder
    if (s.target == null)
        return
    local T  = DungeonCartoon.BossAnimTime(s, "melee_unarmed_punch", 1.6)
    local tg = s.target
    DungeonCartoon.BossFaceNow(s, tg.GetOrigin() - s.h.GetOrigin())
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.Fx(s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 40.0 + Vector(0, 0, 8), "shockwave_b", 1.0) // tearing it out of the floor
    DungeonCartoon.BossAct(s, "boulder", "melee_unarmed_punch", T, [
        [T * c.at, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 120.0 * s.curScale)
            local to   = DungeonCartoon.BossLandSpot(s, s.h.GetOrigin(), tg.IsValid() ? tg.GetOrigin() : s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 600.0)
            DungeonCartoon.BossRing(to, c.radius, (to - from).Length() / c.speed + 0.1)
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossMissile(s, { from = from, to = to, speed = c.speed, arc = c.arc, radius = 0.0, damage = 0.0, push = 0.0,
                explode = c.radius, exDamage = c.damage, exPush = c.push, color = "190 150 100", scale = 1.3, groundFx = "shockwave" })
        }],
    ])
}

// Rockfall: pounds the floor - a red ring under everyone near, and rocks come
// down on them. Keep moving. (Enraged only.)
function DungeonCartoon::Boss_cl_rockfall(s)
{
    // (2026-12-21) TOPPLING PILLARS - see BossTypes.unarmed.rockfall. Was Rockfall (a rock on a ring under everyone).
    local c = s.bt.rockfall
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_smash", 4.4)
    local hit = T * c.at
    local n = DungeonCartoon.BossByPhase(c.pillars, s) + DungeonCartoon.BossHumans(s.h.GetOrigin(), 1200.0).len() / c.perHumans
    if (n > c.max) n = c.max
    local who = DungeonCartoon.BossPickSome(s, n, 1200.0)
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossSound("roar", s.h)
    local cols = []
    DungeonCartoon.BossAct(s, "rockfall", "melee_unarmed_smash", ((T > hit + c.rise + c.fall + 0.3) ? T : hit + c.rise + c.fall + 0.3), [
        [hit, function(s) {
            DungeonCartoon.BossSound("impact", null, s.h.GetOrigin())
            DungeonCartoon.BossShake(s.h.GetOrigin(), 10.0, 1600.0, 0.6)
            // a pillar bursts up beside each - leaning over them
            foreach (p in who)
            {
                if (!p.IsValid() || !p.IsAlive())
                    continue
                local o = p.GetOrigin()
                local a = RandomFloat(0.0, 6.2831853)
                local foot = DungeonCartoon.BossLandSpot(s, o, o + Vector(cos(a) * c.side, sin(a) * c.side, 0))
                local d = Vector(o.x - foot.x, o.y - foot.y, 0)
                if (d.Length() < 1.0) d = Vector(cos(a + 3.1416), sin(a + 3.1416), 0)
                d.Norm()
                DungeonCartoon.BossPillar(s, foot, c.color, c.rise + c.fall, 320.0)
                DungeonCartoon.Fx(foot + Vector(0, 0, 10), "dc_dust_puff", 0.8)
                DungeonCartoon.AoeBar(foot, d, c.length, DungeonCartoon.BossCfg.warnColor, c.rise + c.fall)
                cols.append({ a = foot, d = d })
            }
        }],
        [hit + c.rise + c.fall, function(s) {
            // they come down along their lines
            foreach (k in cols)
            {
                local b = k.a + k.d * c.length
                for (local f = 1; f <= 4; f++)
                    DungeonCartoon.Fx(k.a + k.d * (c.length * f / 4.0) + Vector(0, 0, 10), "dc_dust_puff", 0.6)
                DungeonCartoon.BossSound("erupt", null, b)
                foreach (p in DungeonCartoon.BossNearSegment(k.a, b, c.width))
                    DungeonCartoon.BossHurt(s, p, c.damage, c.push, k.a)
            }
            DungeonCartoon.BossShake(s.h.GetOrigin(), 8.0, 1600.0, 0.4)
        }],
    ])
}

// Seismic Rings: pounds the floor - shockwave rings roll out across the whole
// arena, one after another. Jump each one as it reaches you.
function DungeonCartoon::Boss_cl_quake(s)
{
    local c = s.bt.quake
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_smash", 4.4)
    local hit = T * c.at
    DungeonCartoon.BossSetScale(s, s.baseScale * 1.1, hit * 0.8)
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossRing(s.h.GetOrigin(), 250.0, hit, "255 120 20")
    local events = [
        [hit, function(s) {
            DungeonCartoon.BossSetScale(s, s.baseScale, 0.25)
            DungeonCartoon.BossShake(s.h.GetOrigin(), 12.0, 2000.0, c.rings * c.gap + c.reach / c.speed)
        }],
    ]
    for (local r = 0; r < c.rings; r++)
    {
        events.append([hit + r * c.gap, function(s) {
            local center = s.h.GetOrigin()
            local life   = c.reach / c.speed + 0.5
            DungeonCartoon.BossSound("impact", null, center)
            DungeonCartoon.Fx(center + Vector(0, 0, 8), "shockwave_b", 1.0) // one burst where it starts
            local ring = DungeonCartoon.BossWaveRing(center, c.points, c.color, c.beamWidth, life)
            DungeonCartoon.RunOverTime(center, life, { bs = s, center = center, hit = {}, lastR = 0.0, ring = ring }, function(v) {
                local rad = (Time() - v.started) * c.speed
                if (rad > c.reach)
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
                    local l = sqrt(o.x * o.x + o.y * o.y)
                    if (l < v.lastR - c.width)
                        continue // the ring already passed them (they jumped it)
                    v.hit[p] <- true
                    DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, v.center)
                }
                v.lastR = rad
                return true
            })
        }])
    }
    DungeonCartoon.BossAct(s, "quake", "melee_unarmed_smash", T + (c.rings - 1) * c.gap, events)
}

// A ring on the ground you can move outward: `points` glows, each joined to the
// next by a beam (the beams follow the glows by themselves). Gone after `life`
// even if nothing kills it.
DC_EveryRound(function() { DungeonCartoon.WaveRingCount <- 0 }) // (every round)
function DungeonCartoon::BossWaveRing(center, points, color, width, life)
{
    DungeonCartoon.WaveRingCount++
    local pre = "dc_wring_" + (DungeonCartoon.WaveRingCount % 256) + "_"
    local ring = { pts = [], beams = [] }
    local at = center + Vector(0, 0, 10)
    if (DungeonCartoon.AoeCfg.enabled)
    {
        // (round 42: one thin ring model, grown by BossWaveRingSet - its band is the wave)
        local e = DungeonCartoon.AoeRing(center, 8.0, color, life, null, false, true)
        if (e != null)
            ring.pts.append(e)
        ring.aoe <- true
        return ring
    }
    for (local i = 0; i < points; i++)
    {
        local g = SpawnEntityFromTable("env_sprite", { origin = at, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = color,
            renderamt = 255, scale = 0.35, spawnflags = 1, targetname = pre + i })
        if (g == null)
            continue
        EntFireByHandle(g, "Kill", "", life, null, null)
        ring.pts.append(g)
    }
    for (local i = 0; i < points; i++)
    {
        local bm = SpawnEntityFromTable("env_beam", { origin = at, LightningStart = pre + i, LightningEnd = pre + ((i + 1) % points),
            texture = "sprites/laserbeam.vmt", rendercolor = color, renderamt = 255, BoltWidth = width, NoiseAmplitude = 1.0, life = 0.0, spawnflags = 1 })
        if (bm == null)
            continue
        bm.AcceptInput("TurnOn", "", null, null)
        EntFireByHandle(bm, "Kill", "", life, null, null)
        ring.beams.append(bm)
    }
    return ring
}

function DungeonCartoon::BossWaveRingSet(ring, center, rad)
{
    if ("aoe" in ring)
    {
        foreach (g in ring.pts)
            DungeonCartoon.AoeRingSet(g, center, rad)
        return
    }
    local n = ring.pts.len()
    foreach (i, g in ring.pts)
    {
        if (!g.IsValid())
            continue
        local a = i * 6.2831853 / n
        g.SetAbsOrigin(center + Vector(cos(a) * rad, sin(a) * rad, 10))
    }
}

function DungeonCartoon::BossWaveRingKill(ring)
{
    foreach (e in ring.beams)
        if (e.IsValid())
            e.Kill()
    foreach (e in ring.pts)
        if (e.IsValid())
            e.Kill()
}

// Boulder Barrage: boulders at several people at once - more, the more of you there are.
function DungeonCartoon::Boss_cl_boulders(s)
{
    local c = s.bt.boulders
    local k = s.bt.boulder
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_punch", 1.6)
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1500.0)
    if (pool.len() == 0)
        return
    local n = DungeonCartoon.BossForCrowd(s, c.perHumans, c.min, c.max)
    local picks = []
    for (local i = 0; i < n; i++)
        picks.append(pool[(i < pool.len()) ? i : RandomInt(0, pool.len() - 1)])
    DungeonCartoon.BossMarked(s, "cl_boulders", picks)   // (2026-10-20: "BOULDERS ON YOU - GET OUT" on theirs only)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 8), "shockwave", 1.5)
    local events = []
    foreach (i, tg in picks)
    {
        local victim = tg
        events.append([T * c.at + i * c.stagger, function(s) {
            if (!victim.IsValid())
                return
            local from = s.h.GetOrigin() + Vector(0, 0, 120.0 * s.curScale)
            local o    = victim.GetOrigin()
            local to   = DungeonCartoon.BossLandSpot(s, s.h.GetOrigin(), Vector(o.x + RandomFloat(-60.0, 60.0), o.y + RandomFloat(-60.0, 60.0), o.z))
            DungeonCartoon.BossRing(to, k.radius, (to - from).Length() / k.speed + 0.1, null, 10)
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossMissile(s, { from = from, to = to, speed = k.speed, arc = k.arc, radius = 0.0, damage = 0.0, push = 0.0,
                explode = k.radius, exDamage = k.damage, exPush = k.push, color = "190 150 100", scale = 1.2 })
        }])
    }
    DungeonCartoon.BossAct(s, "boulders", "melee_unarmed_punch", T + picks.len() * c.stagger, events)
}

// Crushing Grab: grabs someone in front and holds them up - hit him to make him
// let go; otherwise he slams them into the ground and throws them.
function DungeonCartoon::Boss_cl_grab(s)
{
    local c = s.bt.grab
    local T = DungeonCartoon.BossAnimTime(s, "melee_unarmed_punch", 1.6)
    local tg = s.target
    local st = { victim = null, from = 0.0, done = false }
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "grab", "melee_unarmed_punch", T * c.at + c.hold + 0.8, [
        [T * c.at, function(s) {
            // who's in his hand
            local pos = s.h.GetOrigin()
            local f   = DungeonCartoon.BossFwd(s)
            local ca  = cos(c.angle * 0.01745329)
            local best = null
            local bd = c.range * s.curScale / s.bt.scale
            foreach (p in DungeonCartoon.BossHumans(pos, bd))
            {
                local o = p.GetOrigin() - pos
                o.z = 0
                local l = o.Length()
                if (l > 1.0 && (o.x * f.x + o.y * f.y) / l < ca)
                    continue
                if (l < bd)
                {
                    bd = l
                    best = p
                }
            }
            if (best == null)
            {
                s.act.total = Time() - s.act.t0 + 0.6 // grabbed nothing
                return
            }
            st.victim = best
            st.from   = s.dmgTaken
            DungeonCartoon.BossSound("roar", s.h)
            DungeonCartoon.CenterMsg(best, "GRABBED! Your team has to hit him to free you!", c.hold)
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444" + s.bt.short + " \x07FFFFFFgrabs \x07FF4444" + DungeonCartoon.PlayerName(best) + "\x07FFFFFF - hit him to make him let go!")
        }],
        [T * c.at + c.hold, function(s) {
            // not freed: slammed down and thrown
            local p = st.victim
            st.victim = null
            if (p == null || !p.IsValid() || !p.IsAlive())
                return
            DungeonCartoon.BossAnim(s, "melee_unarmed_smash", true)
            local pos = s.h.GetOrigin()
            DungeonCartoon.BossSound("impact", null, p.GetOrigin())
            DungeonCartoon.BossShake(pos, 10.0, 900.0, 0.8)
            DungeonCartoon.Fx(p.GetOrigin() + Vector(0, 0, 8), "shockwave_b", 1.0)
            DungeonCartoon.BossDamagePlayer(p, c.damage)
            local d = DungeonCartoon.BossFwd(s)
            p.SetAbsVelocity(Vector(d.x * c.toss, d.y * c.toss, c.lift))
            DungeonCartoon.BossSound("hit", p)
        }],
    ], function(s, t, dt) {
        local p = st.victim
        if (p == null)
            return
        if (!p.IsValid() || !p.IsAlive())
        {
            st.victim = null
            return
        }
        // enough damage from the others: he drops them
        if (s.dmgTaken - st.from >= s.maxhp * c.breakFrac)
        {
            st.victim = null
            p.SetAbsVelocity(Vector(0, 0, 150))
            s.h.AcceptInput("SetAnimation", s.bt.hit, null, null)
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0766FF66" + DungeonCartoon.PlayerName(p) + " is free!")
            DungeonCartoon.CenterMsg(p, "FREED!", 1.0)
            s.act.total = t + 0.8
            return
        }
        // held up in his fist
        local f = DungeonCartoon.BossFwd(s)
        p.SetAbsOrigin(s.h.GetOrigin() + f * (80.0 * s.curScale) + Vector(0, 0, 90.0 * s.curScale))
        p.SetAbsVelocity(Vector(0, 0, 0))
    }, function(s) {
        if (st.victim != null && st.victim.IsValid())
            st.victim.SetAbsVelocity(Vector(0, 0, 100)) // (cut short: let go)
        st.victim = null
    })
}

// Delayed Slam: fists raised... and HELD there for a random moment, then down
// fast. Dodge when they come down, not when they go up.
function DungeonCartoon::Boss_cl_delay(s)
{
    local c    = s.bt.delay
    local T    = DungeonCartoon.BossAnimTime(s, "melee_unarmed_smash", 4.4)
    local hold = RandomFloat(c.hold[0], c.hold[1])
    local up   = T * c.holdFrom
    local slam = up + hold + (T * c.at - up) / c.fast
    local total = slam + (T - T * c.at) / c.fast + 0.2
    local tg = s.target
    DungeonCartoon.BossTell(s, slam)
    DungeonCartoon.BossRing(s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 80.0, c.radius, slam, null, 14)
    DungeonCartoon.BossAct(s, "delay", "melee_unarmed_smash", total, [
        [up, function(s) { s.h.AcceptInput("SetPlaybackRate", "0.05", null, null) }],
        [up + hold, function(s) { s.h.AcceptInput("SetPlaybackRate", (s.rate * c.fast).tostring(), null, null) }],
        [slam, function(s) {
            local at = s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 80.0
            DungeonCartoon.BossSound("impact", null, at)
            DungeonCartoon.BossShake(at, 12.0, 1200.0, 0.8)
            DungeonCartoon.Fx(at + Vector(0, 0, 8), "shockwave", 1.2)
            DungeonCartoon.BossHitRadius(s, at, c.radius, c.damage, c.push)
        }],
    ], function(s, t, dt) { if (t < up && tg != null && tg.IsValid()) DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, 200.0) },
    function(s) { s.h.AcceptInput("SetPlaybackRate", s.rate.tostring(), null, null) })
}

// ------------------------------------------------------------ Bone Colossus, round 13
// Bone Cage: he slams - bone walls rise round him. Inside: you can't get out. Outside: you can't get in.
function DungeonCartoon::Boss_cl_cage(s)
{
    local c = s.bt.cage
    local T = c.warn + 0.6
    DungeonCartoon.BossTell(s, c.warn)
    DungeonCartoon.BossRing(s.h.GetOrigin(), c.radius, c.warn, c.color, c.points)
    DungeonCartoon.BossAct(s, "cage", "melee_unarmed_smash", T, [
        [c.warn, function(s) {
            local center = s.h.GetOrigin()
            local life = DungeonCartoon.BossByPhase(c.time, s)
            DungeonCartoon.BossSound("impact", null, center)
            DungeonCartoon.BossShake(center, 10.0, 1200.0, 0.8)
            local inside = {}
            foreach (p in DungeonCartoon.BossHumans(center, c.radius))
            {
                inside[p] <- true
                DungeonCartoon.CenterMsg(p, "CAGED IN WITH HIM - you can't get out for " + life.tointeger() + "s!", 2.0)
            }
            // the walls: a ring of bone-white pillars of light
            local walls = []
            for (local i = 0; i < c.points; i++)
            {
                local a = i * 6.2831853 / c.points
                local spot = center + Vector(cos(a) * c.radius, sin(a) * c.radius, 0)
                local lo = DungeonCartoon.BossDot(s, spot + Vector(0, 0, 8), c.color, 0.5, life)
                local hi = DungeonCartoon.BossDot(s, spot + Vector(0, 0, 220), c.color, 0.3, life)
                if (lo != null && hi != null)
                    DungeonCartoon.BossTether(s, lo.GetName(), hi.GetName(), c.color, 10.0, life, 0.0)
                DungeonCartoon.Fx(spot + Vector(0, 0, 8), "dc_dust_burst", 0.8)
            }
            DungeonCartoon.RunOverTime(center, life + 0.2, { bs = s, center = center, inside = inside, life = life, at = {} }, function(v) {
                if (v.bs.dead || Time() - v.started >= v.life)
                    return false
                local now = Time()
                foreach (p in DungeonCartoon.BossHumans(v.center, c.radius + 120.0))
                {
                    if ((p in v.at) && now < v.at[p])
                        continue
                    local o = p.GetOrigin() - v.center
                    local d = sqrt(o.x * o.x + o.y * o.y)
                    local inner = p in v.inside
                    if (inner && d > c.radius - 40.0)
                    {
                        // back in (pushed from a point outside them)
                        v.at[p] <- now + 0.4
                        local back = v.center + Vector(o.x, o.y, 0) * ((d + 200.0) / ((d > 1.0) ? d : 1.0))
                        DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, back)
                        DungeonCartoon.CenterMsg(p, "The bone cage throws you back in!", 1.0)
                    }
                    else if (!inner && d < c.radius + 40.0)
                    {
                        v.at[p] <- now + 0.4
                        DungeonCartoon.ApplyKnockback(v.bs.h, p, c.push, v.center)
                        DungeonCartoon.CenterMsg(p, "The bone cage keeps you out!", 1.0)
                    }
                }
                return true
            })
        }],
    ])
}

// Shared Burden: a meteor on one of them - its damage split between everyone standing in the ring with them.
function DungeonCartoon::Boss_cl_burden(s)
{
    local c = s.bt.burden
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1600.0)
    if (pool.len() == 0)
        return
    local who = pool[RandomInt(0, pool.len() - 1)]
    local name = DungeonCartoon.PlayerName(who)
    local ring = DungeonCartoon.BossRingEnts(s, who.GetOrigin(), c.radius, c.color, 16, c.mark + 0.3, 0.5)
    local beam = DungeonCartoon.BossMarkOn(s, who, c.color, c.mark + 0.3, 1.0, 140.0)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFC83CSHARED BURDEN \x07FFFFFFon " + name + " - stand in their ring to split the meteor!")
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
        DungeonCartoon.CenterMsg(p, (p == who) ? "THE METEOR IS ON YOU - get your team into your ring!" : "Stand in " + name + "'s ring - share the meteor!", 2.0)
    DungeonCartoon.BossTell(s, 1.0)
    DungeonCartoon.BossAct(s, "burden", "melee_unarmed_smash", 1.4, [])
    DungeonCartoon.RunOverTime(who.GetOrigin(), c.mark + 0.5, { bs = s, who = who, ring = ring, spot = who.GetOrigin() }, function(v) {
        if (v.bs.dead)
        {
            DungeonCartoon.BossRingKill(v.ring)
            return false
        }
        if (v.who.IsValid() && v.who.IsAlive())
            v.spot = v.who.GetOrigin()
        DungeonCartoon.BossRingMove(v.ring, v.spot)
        if (Time() - v.started < c.mark)
            return true
        DungeonCartoon.BossRingKill(v.ring)
        local at = DungeonCartoon.BossFloorAt(v.spot.x, v.spot.y, v.spot.z)
        local under = []
        foreach (p in DungeonCartoon.BossHumans(at, c.radius + 10.0))
            if (fabs(p.GetOrigin().z - at.z) < 140.0)
                under.append(p)
        local each = (under.len() > 0) ? c.damage / under.len() : c.damage
        if (each < c.minEach)
            each = c.minEach
        DungeonCartoon.Fx(at + Vector(0, 0, 10), "fireball_impact", 1.2)
        DungeonCartoon.Fx(at + Vector(0, 0, 8), "shockwave", 1.5)
        DungeonCartoon.BossSound("impact", null, at)
        DungeonCartoon.BossShake(at, 14.0, 1200.0, 1.0)
        foreach (p in under)
        {
            DungeonCartoon.BossHurt(v.bs, p, each, c.push, at)
            DungeonCartoon.CenterMsg(p, "The meteor split " + under.len() + " ways: -" + each.tointeger(), 1.5)
        }
        return false
    })
}

// Bone Spires: the outer ring erupts, then the middle - or the middle first (a coin toss). In, then out.
function DungeonCartoon::Boss_cl_spires(s)
{
    local c = s.bt.spires
    local center = s.h.GetOrigin()
    local outerFirst = RandomInt(0, 1) == 0
    local first  = outerFirst ? [c.inner, c.outer, c.outerColor] : [0.0, c.inner, c.innerColor]
    local second = outerFirst ? [0.0, c.inner, c.innerColor] : [c.inner, c.outer, c.outerColor]
    // the area that goes first: its rings (two for the outer band) and spikes scattered over it
    local mark = function(band, life) {
        if (band[0] > 0.0 && DungeonCartoon.AoeCfg.enabled)
        {
            // (round 42: the outer band - two bare rings, no fill or icon over the safe middle)
            DungeonCartoon.AoeRing(center, band[0], band[2], life, null, false)
            DungeonCartoon.AoeRing(center, band[1], band[2], life, null, false)
        }
        else
        {
            if (band[0] > 0.0)
                DungeonCartoon.BossRing(center, band[0], life, band[2], 16)
            DungeonCartoon.BossRing(center, band[1], life, band[2], 22)
        }
        for (local i = 0; i < 10; i++)
        {
            local a = RandomFloat(0.0, 6.2831853)
            local d = RandomFloat(band[0] + 30.0, band[1] - 30.0)
            DungeonCartoon.BossGlow(center + Vector(cos(a) * d, sin(a) * d, 10.0), band[2], 0.5, life)
        }
    }
    local erupt = function(s, band) {
        DungeonCartoon.BossSound("erupt", null, center)
        DungeonCartoon.BossShake(center, 8.0, 1200.0, 0.6)
        for (local i = 0; i < 12; i++)
        {
            local a = i * 0.5235988
            local d = (band[0] + band[1]) * 0.5
            DungeonCartoon.Fx(center + Vector(cos(a) * d, sin(a) * d, 8.0), "shockwave_b", 1.0)
        }
        DungeonCartoon.BossHitRadius(s, center, band[1], c.damage, c.push, false, band[0])
    }
    mark(first, c.warn)
    foreach (p in DungeonCartoon.BossHumans(center, c.outer))
        DungeonCartoon.CenterMsg(p, outerFirst ? "BONE SPIRES: get IN close to him - then OUT!" : "BONE SPIRES: get OUT of the middle - then back IN!", 2.0)
    DungeonCartoon.BossTell(s, c.warn)
    DungeonCartoon.BossAct(s, "spires", "melee_unarmed_smash", c.warn + c.gap + 0.4, [
        [c.warn, function(s) {
            erupt(s, first)
            mark(second, c.gap)
        }],
        [c.warn + c.gap, function(s) { erupt(s, second) }],
    ])
}

// Orbiting Femurs: glowing bones circle him for a while (they follow him) - get in between them, or keep away.
// (2026-12-22) Shifting Ground: rings that circle him - stand in one (BossSafeRings)
function DungeonCartoon::Boss_cl_rings(s) { DungeonCartoon.BossSafeRings(s, s.bt.rings) }

// (2026-12-22) Safe rings, as a regular attack (the Colossus' Shifting Ground, the Lich's Air Pockets): `n` yellow rings round
// where it stands (more with more humans), still or circling that spot (c.orbit: degrees a second, by phase; 0/absent: still).
// For c.warn s they only show; then for c.time s every human near who is in none of them is hurt each c.every s (and slowed).
// It casts for a moment only - it fights on while they're up. Its ultimate starting, or its death, ends them.
function DungeonCartoon::BossSafeRings(s, c)
{
    local center = s.h.GetOrigin()
    local near = DungeonCartoon.BossHumans(center, DungeonCartoon.BossCfg.hudRange)
    local n = DungeonCartoon.BossByPhase(c.count, s)
    local need = DungeonCartoon.BossCrowdCount(s, c.max, c.perHumans)   // (every human alive - one ring per perHumans)
    if (need > n)
        n = need
    if (n > c.max)
        n = c.max
    local orbit = ("orbit" in c) ? DungeonCartoon.BossByPhase(c.orbit, s) * 0.01745329 : 0.0
    local life = c.warn + c.time + 0.3
    local rings = []
    local a0 = RandomFloat(0.0, 6.283)
    for (local k = 0; k < n; k++)
    {
        local a = a0 + k * 6.283 / n + RandomFloat(-0.25, 0.25)
        local d = RandomFloat(c.ring[0], c.ring[1])
        local sp = DungeonCartoon.BossGround(center.x + cos(a) * d, center.y + sin(a) * d, center.z)
        if (DC_TraceLine(center + Vector(0, 0, 40), sp + Vector(0, 0, 40), s.h) < 0.95)
        {
            d *= 0.5   // (a wall that way: closer in)
            sp = DungeonCartoon.BossGround(center.x + cos(a) * d, center.y + sin(a) * d, center.z)
        }
        rings.append({ a = a, d = d, pos = sp, r = DungeonCartoon.BossRingEnts(s, sp, c.radius, c.color, 14, life) })
    }
    s.safeRings <- rings   // (where they are now - the tests read it)
    foreach (p in near)
        DungeonCartoon.CenterMsg(p, c.msg, 2.0)
    DungeonCartoon.BossSound(c.cast, s.h)
    DungeonCartoon.BossAct(s, "rings", c.anim, 0.9, [])
    DungeonCartoon.RunOverTime(center, life, { bs = s, next = 0.0 }, function(v) {
        local s = v.bs
        local t = Time() - v.started
        if (s.dead || s.state == "ult" || t >= c.warn + c.time)
        {
            foreach (g in rings)
                DungeonCartoon.BossRingKill(g.r)
            return false
        }
        if (orbit != 0.0)
            foreach (g in rings)
            {
                local a = g.a + orbit * t
                g.pos = Vector(center.x + cos(a) * g.d, center.y + sin(a) * g.d, g.pos.z)
                DungeonCartoon.BossRingMove(g.r, g.pos)
            }
        if (t < c.warn || t < v.next)
            return true
        v.next = t + c.every
        local rr = c.radius * c.radius
        foreach (p in DungeonCartoon.BossHumans(center, DungeonCartoon.BossCfg.hudRange))
        {
            local o = p.GetOrigin()
            local safe = false
            foreach (g in rings)
            {
                local dx = o.x - g.pos.x, dy = o.y - g.pos.y
                if (dx * dx + dy * dy <= rr)
                {
                    safe = true
                    break
                }
            }
            if (safe)
                continue
            DungeonCartoon.BossHurt(s, p, c.damage, 0.0, o)
            DungeonCartoon.ApplySlow(p, c.slow, c.every + 0.2)
            DungeonCartoon.CenterMsg(p, c.outMsg, 0.6)
            if (RandomInt(0, 2) == 0)
                DungeonCartoon.Fx(o + Vector(0, 0, 6), c.fx, 0.6)
        }
        return true
    })
}

function DungeonCartoon::Boss_cl_femurs(s)
{
    local c = s.bt.femurs
    local n = DungeonCartoon.BossByPhase(c.count, s)
    local bones = []
    for (local i = 0; i < n; i++)
    {
        local g = DungeonCartoon.BossDot(s, s.h.GetOrigin(), c.color, 0.9, c.time + 0.2)
        if (g != null)
            bones.append(g)
    }
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossAct(s, "femurs", "melee_unarmed_punch", 1.0, [])
    DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.time + 0.3, { bs = s, bones = bones, ang = RandomFloat(0.0, 360.0), at = {}, dir = (RandomInt(0, 1) == 0) ? 1.0 : -1.0, last = Time() }, function(v) {
        local now = Time()
        if (v.bs.dead || now - v.started >= c.time)
        {
            foreach (g in v.bones)
                if (g.IsValid())
                    g.Kill()
            return false
        }
        local dt = now - v.last
        v.last = now
        v.ang += v.dir * c.spin * dt
        local center = v.bs.h.GetOrigin()
        foreach (i, g in v.bones)
        {
            local a = (v.ang + i * 360.0 / v.bones.len()) * 0.01745329
            local p = center + Vector(cos(a) * c.radius, sin(a) * c.radius, 60.0)
            if (g.IsValid())
                g.SetAbsOrigin(p)
            foreach (h in DungeonCartoon.BossHumans(p, c.hitR))
            {
                if ((h in v.at) && now < v.at[h])
                    continue
                if (fabs(h.GetOrigin().z + 36.0 - p.z) > 80.0)
                    continue
                v.at[h] <- now + c.every
                DungeonCartoon.BossHurt(v.bs, h, c.damage, c.push, center)
            }
        }
        return true
    })
}

// Tantrum: he pounds the floor wildly - rocks come down all round him, many on whoever is near.
function DungeonCartoon::Boss_cl_tantrum(s)
{
    local c = s.bt.tantrum
    local next = [0.0]
    local swing = [0.0]
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossAct(s, "tantrum", "melee_unarmed_smash", c.time + c.delay, [], function(s, t, dt) {
        if (t > c.time)
            return
        if (t >= swing[0])
        {
            swing[0] = t + 0.7
            s.h.AcceptInput("SetAnimation", (RandomInt(0, 1) == 0) ? "melee_unarmed_smash" : "melee_unarmed_punch", null, null)
        }
        if (t < next[0])
            return
        next[0] = t + c.every
        local pos = s.h.GetOrigin()
        local spot = null
        local near = DungeonCartoon.BossHumans(pos, c.range)
        if (near.len() > 0 && RandomInt(0, 1) == 0)
        {
            local o = near[RandomInt(0, near.len() - 1)].GetOrigin()
            spot = Vector(o.x + RandomFloat(-40.0, 40.0), o.y + RandomFloat(-40.0, 40.0), o.z)
        }
        else
        {
            local a = RandomFloat(0.0, 6.2831853)
            local d = RandomFloat(120.0, c.range)
            spot = DungeonCartoon.BossLandSpot(s, pos, pos + Vector(cos(a) * d, sin(a) * d, 0))
        }
        spot = DungeonCartoon.BossFloorAt(spot.x, spot.y, spot.z)
        DungeonCartoon.BossDrop(s, spot, c, c.delay)
    })
}

// ------------------------------------------------------------ Headsman, more
// Bloodflame Blade: his axe burns red - for a while every hit builds up BLEED.
function DungeonCartoon::BossWhen_NotBuffed(s)
{
    return !("bleedUntil" in s) || Time() >= s.bleedUntil
}

function DungeonCartoon::Boss_hs_blood(s)
{
    local c = s.bt.bloodflame
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossAct(s, "blood", "melee_block", c.cast, [
        [c.cast * 0.6, function(s) {
            s.bleedUntil <- Time() + c.time
            DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, c.color, 1.6 * s.curScale, c.time)
            DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 80), "fireball_impact", 1.0)
            DungeonCartoon.BossSound("block", s.h)
        }],
    ])
}

// Bleed build-up (Bloodflame Blade): at 100 it bursts.
DC_EveryRound(function() { DungeonCartoon.Bleed <- {} }) // (every round)
function DungeonCartoon::AddBleed(p, c)
{
    local now = Time()
    local e = (p in DungeonCartoon.Bleed) ? DungeonCartoon.Bleed[p] : { v = 0.0, t = now }
    e.v -= c.decay * (now - e.t)
    if (e.v < 0.0)
        e.v = 0.0
    e.v += c.bleed
    e.t = now
    if (e.v >= 100.0)
    {
        e.v = 0.0
        DungeonCartoon.BossDamagePlayer(p, c.burst)
        DungeonCartoon.Fx(p.GetCenter(), "fireball_impact", 0.8)
        DungeonCartoon.Fx(p.GetCenter(), "gnoll_spell", 1.0)
        DungeonCartoon.CenterMsg(p, "HEMORRHAGE! (-" + c.burst.tointeger() + ")", 1.5)
    }
    else
        DungeonCartoon.CenterMsg(p, "BLEED " + e.v.tointeger() + "% - get away from him!", 1.2)
    DungeonCartoon.Bleed[p] <- e
}

// Chain of Judgment: a spectral chain at someone hanging back - caught: yanked
// to him with a slash waiting.
function DungeonCartoon::Boss_hs_chain(s)
{
    local c = s.bt.chain
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 2.0)
    local tg = s.target
    if (tg == null || !tg.IsValid())
        return
    local st = { caught = null, at = 0.0, slashed = false }
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "chain", "melee_1h_slash", T * c.at + c.range / c.speed + c.slash + 0.8, [
        [T * c.at, function(s) {
            local pos  = s.h.GetOrigin() + Vector(0, 0, 70)
            local aim  = (tg.IsValid() ? tg.GetOrigin() + Vector(0, 0, 40) : pos + DungeonCartoon.BossFwd(s) * 100.0) - pos
            local l    = aim.Length()
            if (l < 1.0)
                return
            aim = aim * (1.0 / l)
            local f    = DC_TraceLine(pos, pos + aim * c.range, s.h)
            local reach = c.range * f
            DungeonCartoon.NecroCount++
            local nm   = "dc_chain_" + (DungeonCartoon.NecroCount % 256)
            local head = SpawnEntityFromTable("env_sprite", { origin = pos, model = DungeonCartoon.BossCfg.sprite, rendermode = 5,
                rendercolor = c.color, renderamt = 255, scale = 0.6, spawnflags = 1, targetname = nm })
            local bm = SpawnEntityFromTable("env_beam", { origin = pos, LightningStart = nm, LightningEnd = "dc_boss_" + s.kind,
                texture = "sprites/laserbeam.vmt", rendercolor = c.color, renderamt = 255, BoltWidth = 8.0, NoiseAmplitude = 0.5, life = 0.0, spawnflags = 1 })
            if (bm != null)
                bm.AcceptInput("TurnOn", "", null, null)
            foreach (e in [head, bm])
                if (e != null)
                {
                    s.ultEnts.append(e) // (cleaned up if he dies)
                    EntFireByHandle(e, "Kill", "", reach / c.speed + 0.3, null, null)
                }
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.RunOverTime(pos, reach / c.speed + 0.3, { bs = s, from = pos, aim = aim, reach = reach, head = head }, function(v) {
                local d = (Time() - v.started) * c.speed
                if (d > v.reach || v.bs.dead || st.caught != null)
                {
                    if (v.head != null && v.head.IsValid())
                        v.head.Kill()
                    return false
                }
                local p = v.from + v.aim * d
                if (v.head != null && v.head.IsValid())
                    v.head.SetAbsOrigin(p)
                foreach (h in DungeonCartoon.BossHumans(p, c.radius))
                {
                    if (fabs(h.GetOrigin().z + 36.0 - p.z) > 64.0 + c.radius)
                        continue
                    // caught: yanked to him
                    st.caught = h
                    st.at = Time()
                    local to = v.bs.h.GetOrigin() - h.GetOrigin()
                    to.z = 0
                    local tl = to.Length()
                    if (tl > 1.0)
                        to = to * (1.0 / tl)
                    h.SetAbsVelocity(Vector(to.x * c.pull, to.y * c.pull, c.lift))
                    DungeonCartoon.CenterMsg(h, "CHAINED!", 1.0)
                    DungeonCartoon.BossSound("block", h)
                    return false
                }
                return true
            })
        }],
    ], function(s, t, dt) {
        if (st.caught != null && !st.slashed && Time() >= st.at + c.slash)
        {
            // the slash waiting for them
            st.slashed = true
            if (st.caught.IsValid())
                DungeonCartoon.BossFaceNow(s, st.caught.GetOrigin() - s.h.GetOrigin())
            DungeonCartoon.BossAnim(s, "melee_1h_slash", true)
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, 230.0, 70.0, c.damage, c.push)
            s.act.total = t + 0.5
        }
        else if (t < T * c.at && tg.IsValid())
            DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, 300.0)
    })
}
// Mass Judgment: marks several people at once - a spectral axe falls on each
// one's spot a few seconds later. Get out from under it.
function DungeonCartoon::Boss_hs_mass(s)
{
    // (2026-12-21) PENDULUM AXES - see BossTypes.onehand.mass. Was Mass Judgment (leave your ring before the axes fall).
    local c = s.bt.mass
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1500.0)
    if (pool.len() == 0)
        return
    local n = DungeonCartoon.BossForCrowd(s, c.perHumans, c.min, c.max)
    local marked = []
    while (marked.len() < n && pool.len() > 0)
    {
        local k = RandomInt(0, pool.len() - 1)
        marked.append(pool[k])
        pool.remove(k)
    }
    DungeonCartoon.BossMarked(s, "hs_mass", marked)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444" + s.bt.name + ": \x07FFFFFF\"SWING, BLADES OF JUDGMENT!\"")
    DungeonCartoon.BossSound("bell", s.h)
    // a lane through each of them, across the way to him; the axe swings to and fro along it
    local pend = []
    local here = s.h.GetOrigin()
    foreach (p in marked)
    {
        local o = p.GetOrigin()
        local to = Vector(o.x - here.x, o.y - here.y, 0)
        if (to.Length() < 1.0) to = DungeonCartoon.BossFwd(s)
        to.Norm()
        local d = Vector(-to.y, to.x, 0)   // (across)
        local a = o - d * c.span
        local top = o + Vector(0, 0, c.height)
        DungeonCartoon.AoeBar(a, d, c.span * 2.0, c.color, c.mark + c.swing)
        local rope = DungeonCartoon.BossBeam(top, a + Vector(0, 0, 40), c.mark + c.swing + 0.2,
            { color = "200 200 210", sa = 0.3, sb = 0.3, aa = 255, ab = 255, alpha = 255, width = 5.0, noise = 0.0 })
        local blade = DungeonCartoon.BossDot(s, a + Vector(0, 0, 40), c.color, 1.6, c.mark + c.swing + 0.2)
        pend.append({ mid = o, d = d, top = top, rope = rope, blade = blade, ph = (pend.len() % 2) * 1.5708, hit = {} })
    }
    DungeonCartoon.BossAct(s, "mass", "melee_block", c.mark + c.swing, [
        [c.mark, function(s) { DungeonCartoon.BossAnim(s, "melee_1h_slash", true); DungeonCartoon.BossSound("swing", s.h) }],
    ], function(s, t, dt) {
        local now = Time()
        foreach (k in pend)
        {
            // raised at one end while it's shown; then it swings (sin - slowest at the ends, fastest through the middle)
            local x = (t < c.mark) ? -1.0 : sin((t - c.mark) * 6.2831853 / c.period - 1.5708 + k.ph)
            local at = k.mid + k.d * (c.span * x) + Vector(0, 0, 40)
            if (k.blade != null && k.blade.IsValid())
                k.blade.SetAbsOrigin(at)
            DungeonCartoon.UltBeamMove(k.rope, k.top, at)
            if (t < c.mark)
                continue
            foreach (p in DungeonCartoon.BossHumans(at, c.radius))
            {
                if ((p in k.hit && now < k.hit[p]) || fabs(p.GetOrigin().z + 36.0 - at.z) > 90.0)
                    continue
                k.hit[p] <- now + c.every
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, at - k.d * 60.0)
                DungeonCartoon.Fx(p.GetCenter(), "sword_impact", 0.5)
                DungeonCartoon.CenterMsg(p, "THE PENDULUM! Cross its lane BETWEEN swings", 1.5)
            }
        }
    })
}

// Axe Storm: three boomerang axes in a fan.
function DungeonCartoon::Boss_hs_storm(s)
{
    local c = s.bt.storm
    local k = s.bt.axe
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 2.0)
    local tg = s.target
    DungeonCartoon.BossTell(s, T * k.at)
    DungeonCartoon.BossAct(s, "storm", "melee_1h_slash", T, [
        [T * k.at, function(s) {
            local aim = DungeonCartoon.BossFwd(s)
            DungeonCartoon.BossSound("swing", s.h)
            for (local i = 0; i < c.axes; i++)
            {
                local ang = -c.fan * 0.5 + c.fan * i / (c.axes - 1)
                DungeonCartoon.BossThrowAxe(s, DungeonCartoon.SummonRotate(aim, ang), (i == (c.axes - 1) / 2) ? tg : null)
            }
        }],
    ], function(s, t, dt) { if (t < T * k.at && tg != null && tg.IsValid()) DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, 300.0) })
}
// Axe Boomerang: hurls his axe - it flies out and comes back to him, cutting
// on both passes.
function DungeonCartoon::Boss_hs_axe(s)
{
    local c = s.bt.axe
    if (s.target == null)
        return
    local T  = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 2.0)
    local tg = s.target
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "axe", "melee_1h_slash", T, [
        [T * c.at, function(s) {
            local pos = s.h.GetOrigin()
            local d = (tg.IsValid() ? tg.GetOrigin() : pos + DungeonCartoon.BossFwd(s)) - pos
            d.z = 0
            if (d.LengthSqr() < 1.0)
                d = DungeonCartoon.BossFwd(s)
            d.Norm()
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossThrowAxe(s, d, tg)
        }],
    ], function(s, t, dt) { if (t < T * c.at && tg.IsValid()) DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, 300.0) })
}

// One boomerang axe along `d` (flat), at chest height (aimed down at `tg` if given).
function DungeonCartoon::BossThrowAxe(s, d, tg = null)
{
    local c    = s.bt.axe
    local pos  = s.h.GetOrigin()
    local from = pos + Vector(0, 0, 48)
    local f    = DC_TraceLine(from, from + d * c.range, s.h)
    local to   = from + d * (c.range * f - 30.0)
    if (tg != null && tg.IsValid())
        to = Vector(to.x, to.y, tg.GetOrigin().z + 40.0) // chest height where they stand
    DungeonCartoon.BossMissile(s, { from = from, to = to, speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage, push = c.push,
        explode = 0.0, color = "255 70 40", scale = 0.9, back = true, groundFx = "dc_dust_trail" })
}

// Cleave Wave: a slash that sends a shockwave racing along the ground - jump it.
function DungeonCartoon::Boss_hs_wave(s)
{
    local c = s.bt.wave
    local T = DungeonCartoon.BossAnimTime(s, "melee_1h_slash", 2.0)
    local tg = s.target
    DungeonCartoon.BossTell(s, T * c.at)
    // (round 8 - the user saw nothing of it: a red line on the floor where it will run, a moment before the slash)
    local warned = [false]
    DungeonCartoon.BossAct(s, "wave", "melee_1h_slash", T, [
        [T * c.at * 0.35, function(s) {
            if (warned[0])
                return
            warned[0] = true
            local fan = c.fan[(s.phase < c.fan.len()) ? s.phase : c.fan.len() - 1]
            local f0 = DungeonCartoon.BossFwd(s)
            foreach (d in (fan > 0.0) ? [f0, DungeonCartoon.SummonRotate(f0, fan), DungeonCartoon.SummonRotate(f0, -fan)] : [f0])
                DungeonCartoon.BossLine(s.h.GetOrigin(), d, DungeonCartoon.BossWaveReach(s, d), 90.0, T * c.at * 0.65 + 0.3)
        }],
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local fan = c.fan[(s.phase < c.fan.len()) ? s.phase : c.fan.len() - 1]
            local dirs = [DungeonCartoon.BossFwd(s)]
            if (fan > 0.0)
            {
                dirs.append(DungeonCartoon.SummonRotate(dirs[0], fan))
                dirs.append(DungeonCartoon.SummonRotate(dirs[0], -fan))
            }
            foreach (d in dirs)
                DungeonCartoon.BossWaveLine(s, d)
        }],
    ], function(s, t, dt) { if (t < T * c.at && tg != null && tg.IsValid()) DungeonCartoon.BossFace(s, tg.GetOrigin() - s.h.GetOrigin(), dt, 280.0) })
}

// How far a Cleave Wave runs along `d` before a wall (traced knee-high, from a little in front of him - from his own
// middle the trace could start inside whatever he stands against and stop at once: a wave of length 0, nothing seen).
function DungeonCartoon::BossWaveReach(s, d)
{
    local c   = s.bt.wave
    local pos = s.h.GetOrigin() + d * 40.0 + Vector(0, 0, 40)
    local f   = DC_TraceLine(pos, pos + d * c.length, s.h)
    return 40.0 + c.length * f
}

// One Cleave Wave shockwave racing along `d`.
function DungeonCartoon::BossWaveLine(s, d)
{
    local c   = s.bt.wave
    local pos = s.h.GetOrigin()
    local len = DungeonCartoon.BossWaveReach(s, d);
    {
            DungeonCartoon.RunOverTime(pos, len / c.speed + 0.5, { bs = s, d = d, pos = pos, len = len, hit = {}, last = 0.0 }, function(v) {
                local reach = (Time() - v.started) * c.speed
                if (reach > v.len)
                    reach = v.len
                // dust along what it has covered since last time
                for (local x = v.last + 60.0; x <= reach; x += 60.0)
                {
                    DungeonCartoon.Fx(v.pos + v.d * x + Vector(0, 0, 8), "shockwave_b", 0.8)
                    DungeonCartoon.Fx(v.pos + v.d * x + Vector(0, 0, 4), "dc_dust_burst", 1.0)   // (the map's own: always there)
                }
                foreach (p in DungeonCartoon.BossHumans(v.pos + v.d * (reach * 0.5), reach * 0.5 + c.width))
                {
                    if (p in v.hit || !(p.GetFlags() & FL_ONGROUND))
                        continue
                    local o = p.GetOrigin() - v.pos
                    local along = o.x * v.d.x + o.y * v.d.y
                    local side  = fabs(o.x * v.d.y - o.y * v.d.x)
                    if (along < v.last - 40.0 || along > reach + 20.0 || side > c.width)
                        continue
                    v.hit[p] <- true
                    DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, p.GetOrigin() - v.d * 50.0)
                }
                v.last = reach
                return reach < v.len
            })
    }
}

// Mark of Judgment: he points his axe at someone - a red glow on them and a
// warning on their screen - and a few seconds later leaps onto wherever
// they are. The judged one has to get out from under him in time.
function DungeonCartoon::Boss_hs_judge(s)
{
    local c = s.bt.judge
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1500.0)
    if (pool.len() == 0)
        return
    local victim = pool[RandomInt(0, pool.len() - 1)]
    DungeonCartoon.GlowOn(victim, DungeonCartoon.BossCfg.sprite, "255 0 0", 1.3, c.mark + c.windup + c.flight)
    DungeonCartoon.CenterMsg(victim, "YOU HAVE BEEN JUDGED - RUN!", c.mark)
    DungeonCartoon.BossMarked(s, "hs_judge", [victim])   // (2026-10-20: "YOU ARE MARKED - RUN" on theirs only)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444" + s.bt.name + " \x07FFFFFFhas judged \x07FF4444" + DungeonCartoon.PlayerName(victim) + "\x07FFFFFF!")
    DungeonCartoon.BossSound("roar", s.h)
    local ringAt = [0.0]
    DungeonCartoon.BossAct(s, "judge", "melee_block", c.mark, [
        [c.mark - 0.05, function(s) {
            if (!victim.IsValid() || !victim.IsAlive())
                return
            DungeonCartoon.BossLeapTo(s, "judge_leap", victim.GetOrigin(), c)
        }],
    ], function(s, t, dt) {
        if (!victim.IsValid() || !victim.IsAlive())
            return
        DungeonCartoon.BossFace(s, victim.GetOrigin() - s.h.GetOrigin(), dt, 300.0)
        if (t >= ringAt[0])
        {
            ringAt[0] = t + 0.5
            DungeonCartoon.BossRing(victim.GetOrigin(), c.radius, 0.55, null, 8) // the mark follows them
        }
    })
}

// ------------------------------------------------------------ Headsman, round 13
// Guillotine: a blade at neck height sweeps out from him across the arena - crouch and it passes over you.
function DungeonCartoon::Boss_hs_guillotine(s)
{
    local c = s.bt.guillotine
    local pos = s.h.GetOrigin()
    local d = (s.target != null && s.target.IsValid()) ? s.target.GetOrigin() - pos : DungeonCartoon.BossFwd(s)
    d.z = 0
    if (d.LengthSqr() < 1.0)
        d = DungeonCartoon.BossFwd(s)
    d.Norm()
    local side = Vector(-d.y, d.x, 0)
    local half = c.width * 0.5
    DungeonCartoon.BossFaceNow(s, d)
    // the blade's line, and its path
    DungeonCartoon.BossLine(pos - side * half, side, c.width, 90.0, c.warn)
    DungeonCartoon.BossLine(pos, d, c.length, 120.0, c.warn)
    foreach (p in DungeonCartoon.BossHumans(pos, c.length))
        DungeonCartoon.CenterMsg(p, "GUILLOTINE - CROUCH under the blade!", c.warn + 1.0)
    DungeonCartoon.BossTell(s, c.warn)
    DungeonCartoon.BossAct(s, "guillotine", "melee_1h_slash", c.warn + 0.5, [
        [c.warn, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local z = pos.z + c.z
            local a = DungeonCartoon.BossDot(s, pos - side * half + Vector(0, 0, c.z), c.color, 0.5, c.length / c.speed + 0.3)
            local b = DungeonCartoon.BossDot(s, pos + side * half + Vector(0, 0, c.z), c.color, 0.5, c.length / c.speed + 0.3)
            if (a != null && b != null)
                DungeonCartoon.BossTether(s, a.GetName(), b.GetName(), c.color, 26.0, c.length / c.speed + 0.3, 0.5)
            DungeonCartoon.RunOverTime(pos, c.length / c.speed + 0.4, { bs = s, a = a, b = b, last = 0.0, hit = {} }, function(v) {
                if (v.bs.dead)
                    return false
                local dist = (Time() - v.started) * c.speed
                if (dist > c.length)
                    dist = c.length
                local mid = pos + d * dist
                if (v.a != null && v.a.IsValid()) v.a.SetAbsOrigin(mid - side * half + Vector(0, 0, c.z))
                if (v.b != null && v.b.IsValid()) v.b.SetAbsOrigin(mid + side * half + Vector(0, 0, c.z))
                // whoever it passed since the last tick, standing (not crouched)
                foreach (p in DungeonCartoon.BossHumans(pos + d * ((v.last + dist) * 0.5), (dist - v.last) * 0.5 + half + 40.0))
                {
                    if (p in v.hit)
                        continue
                    local o = p.GetOrigin() - pos
                    local along = o.x * d.x + o.y * d.y
                    local across = o.x * side.x + o.y * side.y
                    if (along < v.last - c.depth || along > dist + c.depth || fabs(across) > half)
                        continue
                    if (fabs(p.GetOrigin().z - pos.z) > 120.0)
                        continue
                    v.hit[p] <- true
                    if (p.GetFlags() & FL_DUCKING)
                    {
                        DungeonCartoon.CenterMsg(p, "Ducked it!", 0.8)
                        continue
                    }
                    DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, pos)
                    DungeonCartoon.Fx(p.GetCenter() + Vector(0, 0, 20), "sword_impact", 0.6)
                }
                v.last = dist
                return dist < c.length
            })
        }],
    ])
}

// Shackles: pairs of them chained together for a while - pulled further apart than the chain: both are hurt.
function DungeonCartoon::Boss_hs_shackles(s)
{
    local c = s.bt.shackles
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange)
    local pairs = []
    local want = DungeonCartoon.BossByPhase(c.pairs, s)
    while (pairs.len() < want && pool.len() >= 2)
    {
        local a = pool.remove(RandomInt(0, pool.len() - 1))
        local b = pool.remove(RandomInt(0, pool.len() - 1))
        pairs.append([a, b])
    }
    if (pairs.len() == 0)
        return
    DungeonCartoon.BossSound("block", s.h)
    DungeonCartoon.BossAct(s, "shackles", "melee_block_attack", 1.0, [])
    foreach (pr in pairs)
    {
        local ga = DungeonCartoon.BossMarkOn(s, pr[0], c.color, c.time, 0.3, 40.0)
        local gb = DungeonCartoon.BossMarkOn(s, pr[1], c.color, c.time, 0.3, 40.0)
        local beam = (ga != null && gb != null) ? DungeonCartoon.BossTether(s, ga.GetName(), gb.GetName(), c.color, 6.0, c.time, 1.0) : null
        DungeonCartoon.CenterMsg(pr[0], "SHACKLED to " + DungeonCartoon.PlayerName(pr[1]) + " - stay close to them!", 2.5)
        DungeonCartoon.CenterMsg(pr[1], "SHACKLED to " + DungeonCartoon.PlayerName(pr[0]) + " - stay close to them!", 2.5)
        DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.time + 0.2, { bs = s, a = pr[0], b = pr[1], next = 0.0, beam = beam }, function(v) {
            local now = Time()
            if (v.bs.dead || now - v.started >= c.time || !v.a.IsValid() || !v.b.IsValid() || !v.a.IsAlive() || !v.b.IsAlive()
                || v.a.GetTeam() != DC_HUMAN_TEAM || v.b.GetTeam() != DC_HUMAN_TEAM)
            {
                if (v.beam != null && v.beam.IsValid())
                    v.beam.Kill()
                return false
            }
            if (now < v.next)
                return true
            v.next = now + c.every
            local o = v.a.GetOrigin() - v.b.GetOrigin()
            if (o.Length() > c.max)
            {
                foreach (p in [v.a, v.b])
                {
                    DungeonCartoon.BossHurt(v.bs, p, c.damage, 0.0, p.GetOrigin())
                    DungeonCartoon.CenterMsg(p, "THE CHAIN TEARS AT YOU - get back together!", 0.8)
                }
            }
            return true
        })
    }
}

// Axe Spiral: arms of falling spectral axes spiral out from where he stands.
function DungeonCartoon::Boss_hs_spiral(s)
{
    local c = s.bt.spiral
    local center = s.h.GetOrigin()
    local arms = DungeonCartoon.BossByPhase(c.arms, s)
    local a0 = RandomFloat(0.0, 6.2831853)
    local dir = (RandomInt(0, 1) == 0) ? 1.0 : -1.0
    local k = [0]
    local next = [0.0]
    DungeonCartoon.BossTell(s, 0.6)
    DungeonCartoon.BossAct(s, "spiral", "melee_block", c.count * c.every + c.delay + 0.3, [], function(s, t, dt) {
        if (k[0] >= c.count || t < next[0])
            return
        next[0] = t + c.every
        local r = c.start + k[0] * c.step
        for (local i = 0; i < arms; i++)
        {
            local a = a0 + i * 6.2831853 / arms + dir * k[0] * c.turn
            local spot = DungeonCartoon.BossLandSpot(s, center, center + Vector(cos(a) * r, sin(a) * r, 0))
            DungeonCartoon.BossDrop(s, spot, c, c.delay, "255 70 40", "sword_impact", "block")
        }
        k[0]++
    })
}

// The Bell Tolls: a bell tolls (once or more) - whoever is looking at him when it does is stunned and hurt.
function DungeonCartoon::Boss_hs_bell(s)
{
    local c = s.bt.bell
    local n = DungeonCartoon.BossByPhase(c.tolls, s)
    local events = []
    for (local i = 0; i < n; i++)
    {
        local at = c.warn + i * c.gap
        events.append([at - c.warn * 0.6, function(s) {
            foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
                DungeonCartoon.CenterMsg(p, "THE BELL IS ABOUT TO TOLL - LOOK AWAY FROM HIM!", 1.0)
            DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, c.color, 1.8 * s.curScale, c.warn * 0.6)
        }])
        events.append([at, function(s) {
            local here = s.h.GetOrigin() + Vector(0, 0, 100)
            DungeonCartoon.BossSound("bell", null, here)
            DungeonCartoon.BossSound("roar", s.h)
            DungeonCartoon.Fx(here, "gnoll_spell", 1.0)
            foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
            {
                if (!DungeonCartoon.LooksAt(p, here, c.cone) || !DungeonCartoon.ClearShot(p.EyePosition(), here))
                {
                    DungeonCartoon.CenterMsg(p, "You looked away - safe.", 0.8)
                    continue
                }
                DungeonCartoon.BossHurt(s, p, c.damage, 0.0, here)
                DungeonCartoon.Stun(p, c.stun, "YOU MET HIS GAZE - STUNNED!")
            }
        }])
    }
    DungeonCartoon.BossAct(s, "bell", "melee_block", c.warn + (n - 1) * c.gap + 0.5, events)
}

// Double Reap: he reaps the half in front of him, then turns and reaps the half behind.
function DungeonCartoon::Boss_hs_reap(s)
{
    local c = s.bt.reap
    if (s.target != null && s.target.IsValid())
        DungeonCartoon.BossFaceNow(s, s.target.GetOrigin() - s.h.GetOrigin())
    local f = DungeonCartoon.BossFwd(s)
    local pos = s.h.GetOrigin()
    local half = function(sign, life) {
        // a half circle of red glows (the side about to be reaped)
        for (local i = 0; i <= 8; i++)
        {
            local a = atan2(f.y * sign, f.x * sign) + (i / 8.0 - 0.5) * 3.1415927
            for (local r = 90.0; r <= c.range; r += 125.0)
                DungeonCartoon.BossGlow(pos + Vector(cos(a) * r, sin(a) * r, 10.0), DungeonCartoon.BossCfg.warnColor, 0.4, life)
        }
    }
    local reap = function(s, sign) {
        DungeonCartoon.BossSound("swing", s.h)
        local here = s.h.GetOrigin()
        foreach (p in DungeonCartoon.BossHumans(here, c.range))
        {
            local o = p.GetOrigin() - here
            if (fabs(o.z) > 140.0 || (o.x * f.x + o.y * f.y) * sign < 0.0)
                continue
            DungeonCartoon.BossHurt(s, p, c.damage, c.push, here)
        }
    }
    half(1.0, c.warn)
    DungeonCartoon.BossTell(s, c.warn)
    DungeonCartoon.BossAct(s, "reap", "melee_1h_slash", c.warn + c.gap + 0.5, [
        [c.warn, function(s) {
            reap(s, 1.0)
            half(-1.0, c.gap)
        }],
        [c.warn + c.gap * 0.5, function(s) { DungeonCartoon.BossAnim(s, "melee_block_attack", true) }],
        [c.warn + c.gap, function(s) { reap(s, -1.0) }],
    ])
}

// ------------------------------------------------------------ Twin-Fang Warlord, more
// Fang Barrage: throws a fan of spectral blades - later, two volleys.
function DungeonCartoon::Boss_tf_barrage(s)
{
    local c = s.bt.barrage
    if (s.target == null)
        return
    local T  = DungeonCartoon.BossAnimTime(s, "melee_dualwield_slash", 1.35)
    local vol = c.volleys[(s.phase < 3) ? s.phase : 2]
    local crowd = DungeonCartoon.BossForCrowd(s, c.perHumans, 0, c.maxVolleys)
    if (crowd > vol)
        vol = crowd
    local victims = [s.target]                       // the first volley at its target...
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), c.range))
        if (p != s.target)
            victims.append(p)                        // ...the next ones at others
    local events = []
    for (local v = 0; v < vol; v++)
    {
        local tg = victims[v % victims.len()]
        events.append([T * c.at + v * T, function(s) {
            local pos = s.h.GetOrigin()
            local aim = (tg.IsValid() ? tg.GetOrigin() : pos + DungeonCartoon.BossFwd(s)) - pos
            aim.z = 0
            if (aim.LengthSqr() < 1.0)
                aim = DungeonCartoon.BossFwd(s)
            aim.Norm()
            DungeonCartoon.BossFaceNow(s, aim)
            s.h.AcceptInput("SetAnimation", "melee_dualwield_slash", null, null)
            DungeonCartoon.BossSound("swing", s.h)
            local from = pos + Vector(0, 0, 48)
            local endZ = (tg.IsValid() ? tg.GetOrigin().z : pos.z) + 40.0 // chest height where they stand
            for (local i = 0; i < c.blades; i++)
            {
                local ang = -c.fan * 0.5 + c.fan * i / (c.blades - 1)
                local d   = DungeonCartoon.SummonRotate(aim, ang)
                local f   = DC_TraceLine(from, from + d * c.range, s.h)
                local to  = from + d * (c.range * f)
                DungeonCartoon.BossMissile(s, { from = from, to = Vector(to.x, to.y, endZ), speed = c.speed, arc = 0.0, radius = c.radius,
                    damage = c.damage, push = c.push, explode = 0.0, color = "255 40 80", scale = 0.5 })
            }
        }])
    }
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "barrage", "melee_dualwield_slash", T * vol, events)
}

// Blood Rain: red rings under everyone near him (and more around him) - blood
// spikes burst up out of them. Keep moving. Last phase: twice.
function DungeonCartoon::Boss_tf_blood(s)
{
    // (2026-12-21) HEMORRHAGE - see BossTypes.dual.blood. Was Blood Rain (spikes from rings under a few of them).
    local c = s.bt.blood
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1400.0)
    if (pool.len() == 0)
        return
    local n = DungeonCartoon.BossForCrowd(s, c.perHumans, c.min, c.max)
    local marked = []
    while (marked.len() < n && pool.len() > 0)
    {
        local k = RandomInt(0, pool.len() - 1)
        marked.append(pool[k])
        pool.remove(k)
    }
    local time = DungeonCartoon.BossByPhase(c.time, s)
    DungeonCartoon.BossMarked(s, "tf_blood", marked)
    DungeonCartoon.BossTell(s, 0.5)
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 60), "gnoll_spell", 1.5)
    foreach (p in marked)
    {
        DungeonCartoon.GlowOn(p, DungeonCartoon.BossCfg.sprite, c.color, 1.0, c.warn + time)
        DungeonCartoon.CenterMsg(p, "YOU'RE BLEEDING - lead the trail AWAY from your team!", c.warn + 1.5)
    }
    DungeonCartoon.BossAct(s, "blood", "melee_dualwield_slashcombo", 1.0, [])
    DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.warn + time + c.life + 0.3, { bs = s, pools = [], dropAt = c.warn, tickAt = 0.0 }, function(v) {
        local t = Time() - v.started
        if (v.bs.dead)
            return false
        // the bleeding drop a pool where they stand
        if (t >= v.dropAt && t < c.warn + time)
        {
            v.dropAt = t + c.every
            foreach (p in marked)
            {
                if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || v.pools.len() >= c.cap)
                    continue
                local o = p.GetOrigin()
                DungeonCartoon.BossGlow(o + Vector(0, 0, 4), c.color, 0.9, c.life, 220)
                v.pools.append({ pos = o, until = t + c.life, owner = p })
            }
        }
        // the pools hurt everyone else in them
        if (t >= v.tickAt)
        {
            v.tickAt = t + c.tick
            local keep = []
            local hurt = {}
            foreach (pl in v.pools)
            {
                if (t >= pl.until)
                    continue
                keep.append(pl)
                foreach (p in DungeonCartoon.BossHumans(pl.pos, c.radius))
                {
                    if (p == pl.owner || p in hurt || fabs(p.GetOrigin().z - pl.pos.z) > 60.0)
                        continue
                    hurt[p] <- true
                    DungeonCartoon.BossHurt(v.bs, p, c.damage, 0.0, pl.pos)
                    DungeonCartoon.ApplySlow(p, c.slow, c.tick + 0.2)
                    DungeonCartoon.CenterMsg(p, "IN THE BLOOD - get out of the trail!", 0.6)
                }
            }
            v.pools = keep
        }
        return t < c.warn + time + c.life
    })
}

// Waterfowl Dance: he rises... then flurries - dashes onto someone with a storm
// of cuts all around him, two or three times. Get FAR away when he rises.
function DungeonCartoon::Boss_tf_water(s)
{
    local c = s.bt.water
    local n = c.flurries[(s.phase < c.flurries.len()) ? s.phase : c.flurries.len() - 1]
    if (n < 1) n = 1
    local pos = s.h.GetOrigin()
    local st = { from = null, to = null, dashAt = 0.0, cutFrom = 0.0, cutTo = 0.0, nextCut = 0.0 }
    DungeonCartoon.BossTell(s, c.rise)
    DungeonCartoon.BossRing(pos, c.warn, c.rise, null, 18)
    DungeonCartoon.BossSetScale(s, s.baseScale * 1.1, c.rise)
    foreach (p in DungeonCartoon.BossHumans(pos, c.warn + 300.0))
        DungeonCartoon.CenterMsg(p, "WATERFOWL DANCE - RUN!", c.rise + 0.5)
    local events = []
    for (local i = 0; i < n; i++)
    {
        local first = (i == 0)
        events.append([c.rise + i * c.gap, function(s) {
            // onto someone near - the one he was after first
            local here = s.h.GetOrigin()
            local pick = (first && s.target != null && s.target.IsValid() && s.target.IsAlive()) ? s.target : null
            if (pick == null)
            {
                local pool = DungeonCartoon.BossHumans(here, 900.0)
                if (pool.len() > 0)
                    pick = pool[RandomInt(0, pool.len() - 1)]
            }
            local want = here
            if (pick != null)
            {
                local o = pick.GetOrigin() - here
                o.z = 0
                local l = o.Length()
                want = (l > 60.0) ? here + o * ((l - 60.0) / l) : here
                DungeonCartoon.BossFaceNow(s, o)
            }
            st.from   = here
            st.to     = DungeonCartoon.BossLandSpot(s, here, want)
            st.dashAt = Time()
            st.cutFrom = Time() + c.dash
            st.cutTo   = st.cutFrom + c.flurry
            st.nextCut = st.cutFrom
            DungeonCartoon.BossAnim(s, "melee_dualwield_slashcombo", true)
            DungeonCartoon.BossSound("swing", s.h)
        }])
    }
    DungeonCartoon.BossAct(s, "water", null, c.rise + (n - 1) * c.gap + c.dash + c.flurry + c.tired, events, function(s, t, dt) {
        local now = Time()
        if (st.from != null && now < st.cutFrom)
        {
            local k = (now - st.dashAt) / c.dash
            if (k > 1.0) k = 1.0
            s.h.SetAbsOrigin(st.from + (st.to - st.from) * k)
        }
        else if (st.from != null && now < st.cutTo && now >= st.nextCut)
        {
            st.nextCut = now + c.every
            local here = s.h.GetOrigin()
            local a = RandomFloat(0.0, 6.2831853)
            DungeonCartoon.Fx(here + Vector(cos(a) * 90.0, sin(a) * 90.0, 50.0), "sword_impact", 0.3)
            DungeonCartoon.BossHitRadius(s, here, c.radius, c.damage, c.push)
        }
    }, function(s) { DungeonCartoon.BossSetScale(s, s.baseScale, 0.3) })
}

// Vortex: holds his blades out and DRAGS everyone near toward him while a red
// ring closes in - then slams. Fight the pull, or jump away.
function DungeonCartoon::Boss_tf_vortex(s)
{
    local c  = s.bt.vortex
    local TS = DungeonCartoon.BossAnimTime(s, "melee_2h_slam", 3.6)
    local slamAt = c.pull + TS * 0.55
    local ringAt = [0.0]
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 60), "vorti3", c.pull)
    DungeonCartoon.BossAct(s, "vortex", "idle_b", slamAt + 0.6, [
        [c.pull, function(s) {
            DungeonCartoon.BossAnim(s, "melee_2h_slam", true)
            DungeonCartoon.BossRing(s.h.GetOrigin(), c.slam.radius, TS * 0.55)
        }],
        [slamAt, function(s) {
            local p = s.h.GetOrigin()
            DungeonCartoon.BossSound("impact", null, p)
            DungeonCartoon.BossShake(p, 14.0, 1200.0, 1.0)
            DungeonCartoon.Fx(p + Vector(0, 0, 8), "shockwave", 1.5)
            DungeonCartoon.Fx(p + Vector(0, 0, 20), "fireball_impact", 1.0)
            DungeonCartoon.BossHitRadius(s, p, c.slam.radius, c.slam.damage, c.slam.push)
        }],
    ], function(s, t, dt) {
        if (t > c.pull)
            return
        local pos = s.h.GetOrigin()
        if (t >= ringAt[0])
        {
            ringAt[0] = t + 0.3
            local r = c.range - (c.range - c.slam.radius) * (t / c.pull)
            DungeonCartoon.BossRing(pos, r, 0.32, "255 0 60", 16)
        }
        foreach (p in DungeonCartoon.BossHumans(pos, c.range))
        {
            local d = pos - p.GetOrigin()
            d.z = 0
            local l = d.Length()
            if (l < 60.0)
                continue
            d = d * (1.0 / l)
            local v = p.GetAbsVelocity()
            p.SetAbsVelocity(Vector(v.x * 0.5 + d.x * c.force, v.y * 0.5 + d.y * c.force, v.z))
        }
    })
}

// Twin Shadows: two red phantom copies of him appear - each marks someone
// and dashes in to strike. (Last phase.)
function DungeonCartoon::Boss_tf_shadows(s)
{
    local c = s.bt.shadows
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1500.0)
    if (pool.len() == 0)
        return
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 60), "gnoll_spell", 1.5)
    local used = {}
    local count = DungeonCartoon.BossForCrowd(s, c.perHumans, c.count, c.maxCount)
    for (local i = 0; i < count; i++)
    {
        local victim = pool[RandomInt(0, pool.len() - 1)]
        if (victim in used && pool.len() > used.len())
            foreach (p in pool)
                if (!(p in used)) { victim = p; break }
        used[victim] <- true
        DungeonCartoon.BossMarked(s, "tf_shadows", [victim])   // (2026-10-20: "YOU ARE MARKED - GET OUT" on theirs only)

        local side = 45.0 + 270.0 * i / count // spread around him
        local start = s.h.GetOrigin() + DungeonCartoon.SummonRotate(DungeonCartoon.BossFwd(s), side) * 120.0
        local ph = DungeonCartoon.BossPhantom(s, start, c.color, c.alpha)
        if (ph == null)
            continue
        DungeonCartoon.Fx(start + Vector(0, 0, 40), "gnoll_spell", 1.0)
        local tp = victim.GetOrigin()
        DungeonCartoon.BossRing(tp, c.radius, c.mark + c.dash, null, 12)
        DungeonCartoon.RunOverTime(start, c.mark + c.dash + 1.0, { bs = s, ph = ph, from = start, to = tp, hit = false }, function(v) {
            local t = Time() - v.started
            if (!v.ph.IsValid())
                return false
            local d = v.to - v.from
            v.ph.SetLocalAngles(QAngle(0, atan2(d.y, d.x) * 57.29578, 0))
            if (t < c.mark)
                return true
            if (t < c.mark + c.dash)
            {
                local k = (t - c.mark) / c.dash
                local p = v.from + d * k
                v.ph.SetAbsOrigin(p)
                v.ph.AcceptInput("SetAnimation", "melee_dualwield_slash", null, null)
                DungeonCartoon.Fx(p + Vector(0, 0, 40), "dc_dust_trail", 0.4)
                return true
            }
            if (!v.hit)
            {
                v.hit = true
                v.ph.SetAbsOrigin(v.to)
                DungeonCartoon.Fx(v.to + Vector(0, 0, 40), "sword_impact", 0.8)
                DungeonCartoon.BossSound("swing", null, v.to)
                DungeonCartoon.BossHitRadius(v.bs, v.to, c.radius, c.damage, c.push)
                EntFireByHandle(v.ph, "Kill", "", 0.6, null, null)
            }
            return false
        })
    }
    // he poses while his shadows strike
    DungeonCartoon.BossAct(s, "shadows", "idle_b", c.mark + c.dash + 0.4, [])
}

// ------------------------------------------------------------ Twin-Fang Warlord, round 13
// Crossfang: two lanes in an X through him erupt - then the X turns and erupts again.
function DungeonCartoon::Boss_tf_cross(s)
{
    local c = s.bt.cross
    local center = s.h.GetOrigin()
    local turns = DungeonCartoon.BossByPhase(c.turns, s)
    local ang0 = RandomFloat(0.0, 90.0)
    local events = []
    for (local k = 0; k <= turns; k++)
    {
        local ang = ang0 + k * c.rot
        local at = c.warn * (k + 1)
        local dirs = []
        foreach (q in [0.0, 90.0])
        {
            local a = (ang + q) * 0.01745329
            dirs.append(Vector(cos(a), sin(a), 0))
        }
        events.append([at - c.warn, function(s) {
            foreach (d in dirs)
            {
                DungeonCartoon.BossLine(center, d, c.length * 0.5, 110.0, c.warn)
                DungeonCartoon.BossLine(center, d * -1.0, c.length * 0.5, 110.0, c.warn)
            }
        }])
        events.append([at, function(s) {
            DungeonCartoon.BossSound("erupt", null, center)
            foreach (d in dirs)
            {
                for (local l = -c.length * 0.5; l <= c.length * 0.5; l += 180.0)
                    DungeonCartoon.Fx(center + d * l + Vector(0, 0, 8), "fireball_impact", 0.6)
                local a = DungeonCartoon.BossReach(s, center + Vector(0, 0, 40), d * -1.0, c.length * 0.5)
                local b = DungeonCartoon.BossReach(s, center + Vector(0, 0, 40), d, c.length * 0.5)
                foreach (p in DungeonCartoon.BossNearSegment(a - Vector(0, 0, 40), b - Vector(0, 0, 40), c.halfWidth))
                    DungeonCartoon.BossHurt(s, p, c.damage, c.push, center)
            }
            DungeonCartoon.BossAnim(s, "melee_2h_slam", true)
        }])
    }
    DungeonCartoon.BossTell(s, c.warn)
    DungeonCartoon.BossAct(s, "cross", "melee_2h_slam", c.warn * (turns + 1) + 0.4, events)
}

// Blood Leech: leeches on the nearest of them - each drains its human and heals him, until they run far enough to snap it.
function DungeonCartoon::Boss_tf_leech(s)
{
    local c = s.bt.leech
    local pos = s.h.GetOrigin()
    local near = DungeonCartoon.BossHumans(pos, c.range)
    near.sort(function(a, b) { return (a.GetOrigin() - pos).LengthSqr() <=> (b.GetOrigin() - pos).LengthSqr() })
    local n = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.count, s), c.perHumans)
    if (near.len() == 0)
        return
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossAct(s, "leech", "melee_dualwield_slash", 1.0, [])
    local hub = DungeonCartoon.BossMarkOn(s, s.h, c.color, c.time + 0.2, 0.6, 90.0)
    for (local i = 0; i < n && i < near.len(); i++)
    {
        local p = near[i]
        local g = DungeonCartoon.BossMarkOn(s, p, c.color, c.time + 0.2, 0.3, 40.0)
        local beam = (hub != null && g != null) ? DungeonCartoon.BossTether(s, hub.GetName(), g.GetName(), c.color, 8.0, c.time + 0.2, 3.0) : null
        DungeonCartoon.CenterMsg(p, "BLOOD LEECH - it heals him! RUN far away to snap it!", 2.0)
        DungeonCartoon.RunOverTime(pos, c.time + 0.3, { bs = s, p = p, beam = beam, mark = g, next = 0.0 }, function(v) {
            local now = Time()
            local done = v.bs.dead || now - v.started >= c.time || !v.p.IsValid() || !v.p.IsAlive() || v.p.GetTeam() != DC_HUMAN_TEAM
            if (!done)
            {
                local o = v.p.GetOrigin() - v.bs.h.GetOrigin()
                if (o.x * o.x + o.y * o.y > c.breakAt * c.breakAt)
                {
                    done = true
                    DungeonCartoon.CenterMsg(v.p, "The leech SNAPS!", 1.0)
                    DungeonCartoon.Fx(v.p.GetCenter(), "fireball_impact", 0.5)
                }
            }
            if (done)
            {
                foreach (e in [v.beam, v.mark])
                    if (e != null && e.IsValid())
                        e.Kill()
                return false
            }
            if (now >= v.next)
            {
                v.next = now + c.every
                DungeonCartoon.BossDamagePlayer(v.p, c.damage)
                DungeonCartoon.BossSelfHeal(v.bs, c.heal)   // (2026-10-18: capped a fight - selfHealCap)
            }
            return true
        })
    }
}

// Blink Strike: he vanishes and steps out behind one of them - a red ring at their back first. Again, and again.
function DungeonCartoon::Boss_tf_blink(s)
{
    DungeonCartoon.BossBlinkOnce(s, DungeonCartoon.BossByPhase(s.bt.blink.count, s))
}

function DungeonCartoon::BossBlinkOnce(s, left)
{
    local c = s.bt.blink
    local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1500.0)
    if (pool.len() == 0)
        return
    local tg = (left == DungeonCartoon.BossByPhase(c.count, s) && s.target != null && pool.find(s.target) != null) ? s.target : pool[RandomInt(0, pool.len() - 1)]
    local tp = tg.GetOrigin()
    local fy = tg.EyeAngles().y * 0.01745329
    local back = Vector(-cos(fy), -sin(fy), 0)
    local spot = DungeonCartoon.BossLandSpot(s, tp, tp + back * c.behind)
    DungeonCartoon.BossRing(spot, c.radius, c.mark, null, 12)
    DungeonCartoon.CenterMsg(tg, "HE'S BEHIND YOU - move!", c.mark)
    DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 40), "gnoll_spell", 0.6)
    DungeonCartoon.BossAct(s, "blink", s.bt.ready, c.mark + 0.45, [
        [c.mark, function(s) {
            s.h.SetAbsOrigin(spot)
            s.grounded = true
            s.vz = 0.0
            if (tg.IsValid())
                DungeonCartoon.BossFaceNow(s, tg.GetOrigin() - spot)
            DungeonCartoon.Fx(spot + Vector(0, 0, 40), "gnoll_spell", 0.6)
            DungeonCartoon.BossAnim(s, "melee_dualwield_slash", true)
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitRadius(s, spot, c.radius, c.damage, c.push)
        }],
    ], null, function(s) {
        if (left > 1 && !s.dead && !s.cancelling && Time() >= s.staggerUntil)
            DungeonCartoon.BossBlinkOnce(s, left - 1)
    })
}

// Bloodbath: the floor round him floods with blood - only the green islands stay dry.
function DungeonCartoon::Boss_tf_bath(s)
{
    local c = s.bt.bath
    local center = s.h.GetOrigin()
    local n = DungeonCartoon.BossByPhase(c.islands, s)
    local isles = []
    local a0 = RandomFloat(0.0, 6.2831853)
    for (local i = 0; i < n; i++)
    {
        local a = a0 + i * 6.2831853 / n + RandomFloat(-0.3, 0.3)
        local d = RandomFloat(250.0, c.radius - 200.0)
        local spot = DungeonCartoon.BossLandSpot(s, center, center + Vector(cos(a) * d, sin(a) * d, 0))
        isles.append(spot)
        DungeonCartoon.BossRing(spot, c.islandR, c.warn + c.time, c.safe, 12)
        DungeonCartoon.BossPillar(s, spot, c.safe, c.warn + c.time, 300.0)
    }
    DungeonCartoon.BossRing(center, c.radius, c.warn + c.time, c.color, 28)
    foreach (p in DungeonCartoon.BossHumans(center, c.radius))
        DungeonCartoon.CenterMsg(p, "BLOODBATH - get onto a GREEN island!", c.warn)
    DungeonCartoon.BossTell(s, c.warn)
    DungeonCartoon.BossAct(s, "bath", "melee_2h_slam", c.warn + 0.5, [
        [c.warn, function(s) {
            DungeonCartoon.BossSound("impact", null, center)
            for (local i = 0; i < 10; i++)
            {
                local a = i * 0.6283185
                DungeonCartoon.FxTimed(center + Vector(cos(a) * c.radius * 0.6, sin(a) * c.radius * 0.6, 6.0), "fireball", c.time - 0.3, c.time)
            }
        }],
    ])
    DungeonCartoon.RunOverTime(center, c.warn + c.time + 0.3, { bs = s, next = 0.0 }, function(v) {
        local now = Time()
        local t = now - v.started
        if (v.bs.dead || t >= c.warn + c.time)
            return false
        if (t < c.warn || now < v.next)
            return true
        v.next = now + c.every
        local healed = 0   // (round 48: healCap)
        foreach (p in DungeonCartoon.BossHumans(center, c.radius))
        {
            local o = p.GetOrigin()
            if (fabs(o.z - center.z) > 120.0)
                continue
            local dry = false
            foreach (sp in isles)
            {
                local dx = o.x - sp.x, dy = o.y - sp.y
                if (dx * dx + dy * dy <= (c.islandR + 16.0) * (c.islandR + 16.0))
                    dry = true
            }
            if (dry)
                continue
            DungeonCartoon.BossDamagePlayer(p, c.damage)
            DungeonCartoon.CenterMsg(p, "IN THE BLOOD - get to a green island!", 0.6)
            if (healed >= c.healCap)
                continue
            healed++
            DungeonCartoon.BossSelfHeal(v.bs, c.heal)   // (2026-10-18: capped a fight - selfHealCap)
        }
        return true
    })
}

// Blood Offering: he cuts himself - blood orbs drift back to him. Touch one to pop it; one that reaches him heals him.
function DungeonCartoon::Boss_tf_orbs(s)
{
    local c = s.bt.orbs
    local center = s.h.GetOrigin()
    local n = DungeonCartoon.BossCrowdCount(s, DungeonCartoon.BossByPhase(c.count, s), c.perHumans) + 1
    // the cut (never past its next phase's threshold)
    local cost = s.maxhp * c.cost
    if (s.phase < s.bt.phases.len())
    {
        local room = s.hp - s.maxhp * s.bt.phases[s.phase].at - 1.0
        if (cost > room)
            cost = (room > 0.0) ? room : 0.0
    }
    s.hp -= cost
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.Fx(center + Vector(0, 0, 60), "fireball_impact", 0.8)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444BLOOD OFFERING: \x07FFFFFFtouch the blood orbs before they reach him!")
    DungeonCartoon.BossAct(s, "orbs", "melee_dualwield_slash", 1.2, [])
    local a0 = RandomFloat(0.0, 6.2831853)
    for (local i = 0; i < n; i++)
    {
        local a = a0 + i * 6.2831853 / n
        local spot = DungeonCartoon.BossLandSpot(s, center, center + Vector(cos(a) * c.ring, sin(a) * c.ring, 0)) + Vector(0, 0, 40)
        local orb = DungeonCartoon.BossDot(s, spot, c.color, 1.0, c.life)
        if (orb == null)
            continue
        DungeonCartoon.Fx(spot, "fireball_impact", 0.5)
        DungeonCartoon.RunOverTime(spot, c.life, { bs = s, orb = orb, last = Time() }, function(v) {
            local now = Time()
            local dt = now - v.last
            v.last = now
            if (v.bs.dead || !v.orb.IsValid())
                return false
            local p = v.orb.GetOrigin()
            foreach (h in DungeonCartoon.BossHumans(p, c.touch))
            {
                if (fabs(h.GetOrigin().z + 36.0 - p.z) > 90.0)
                    continue
                DungeonCartoon.Fx(p, "fireball_impact", 0.5)
                DungeonCartoon.CenterMsg(h, "You popped a blood orb!", 1.0)
                v.orb.Kill()
                return false
            }
            local to = v.bs.h.GetOrigin() + Vector(0, 0, 40) - p
            local l = to.Length()
            if (l < 50.0)
            {
                local did = DungeonCartoon.BossSelfHeal(v.bs, c.heal)   // (2026-10-18: capped a fight - selfHealCap)
                DungeonCartoon.Fx(p, "gnoll_spell", 0.8)
                DungeonCartoon.Print(null, DC_PRINT_CHAT, (did > 0.0) ? "\x07FF4444A blood orb reached him - he heals!" : "\x07AAAAAAA blood orb reached him - his blood magic is spent.")
                v.orb.Kill()
                return false
            }
            v.orb.SetAbsOrigin(p + to * (c.speed * dt / l))
            return true
        })
    }
}

// =============================================================================
// THE WARLORD'S NECROMANCERS
// =============================================================================
// Call of the Dead: he slams the ground and 2 (then 3) Necromancers rise
// around him. Each one is an NPC with its own mind:
//   - keeps its distance: backs away from humans who get close, comes
//     forward when everyone's far;
//   - raises skeletons every few seconds (the same skeletons a player
//     necromancer raises - Summons.nut) and COMMANDS them with the same
//     orders: a human rushing it -> FOLLOW (protect me); otherwise ATTACK
//     someone - often whoever hangs back;
//   - a purple beam ties it to the Warlord - it HEALS him while it lives.
// Humans kill it like a skeleton (every attack hits it, the mages' bolts too);
// its skeletons crumble with it. They all die with the Warlord.

DC_EveryRound(function() { DungeonCartoon.NecroCount <- 0 }) // (every round)

function DungeonCartoon::BossWhen_NoNecros(s)
{
    if (("necrosBackAt" in s) && Time() < s.necrosBackAt)
        return false // (the last ones only just fell)
    return DungeonCartoon.NecrosAlive(s) == 0 && s.bt.necros.count[(s.phase < 3) ? s.phase : 2] > 0
}

// lo + 1 for every `per` humans alive (at least 1 counted), capped at hi.
function DungeonCartoon::NecroScale(lo, hi, per)
{
    local h = DungeonCartoon.CountHumansAlive()
    local n = lo + ((h > 1) ? h : 1) / per
    return (n > hi) ? hi : n
}

// How many Necromancers he calls: one per perHumans humans alive, up to the phase's most.
function DungeonCartoon::NecroCountFor(s)
{
    local c   = s.bt.necros
    local top = c.count[(s.phase < 3) ? s.phase : 2]
    local h   = DungeonCartoon.CountHumansAlive()
    if (h < 1) h = 1
    local n = (h + c.perHumans - 1) / c.perHumans
    if (n < 1) n = 1
    return (n > top) ? top : n
}

// (2026-10-18 - the user: "Yes you can cap that too") a boss healing itself - the Warlord's Scarlet Thirst, Blood Leech,
// Bloodbath and Blood Orbs: `frac` of his max health, but all of them together at most bt.selfHealCap of it a fight (none
// set: no cap). What it healed (0: full, dead or spent - told once).
function DungeonCartoon::BossSelfHeal(s, frac)
{
    if (s.dead || s.hp >= s.maxhp)
        return 0.0
    local got = ("selfHealed" in s) ? s.selfHealed : 0.0
    local add = s.maxhp * frac
    local capped = ("selfHealCap" in s.bt)
    if (capped)
    {
        local cap = s.maxhp * s.bt.selfHealCap
        if (got >= cap - 0.01)
            return 0.0
        if (add > cap - got)
            add = cap - got
    }
    local was = s.hp
    s.hp += add
    if (s.hp > s.maxhp)
        s.hp = s.maxhp
    s.selfHealed <- got + (s.hp - was)
    if (capped && s.selfHealed >= s.maxhp * s.bt.selfHealCap - 0.01 && !("selfHealTold" in s))
    {
        s.selfHealTold <- true
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07CC88FF" + s.bt.name + "'s blood magic is spent - he can't heal himself any more this fight.")
    }
    return s.hp - was
}

// (2026-10-18) how many more skeletons the Warlord's Necromancers may raise, all together (necros.maxSkeletons)
function DungeonCartoon::NecroSkeletonRoom(boss)
{
    local c = boss.bt.necros
    if (!("maxSkeletons" in c))
        return 99
    local n = 0
    if ("necros" in boss)
        foreach (ns in boss.necros)
            if (!ns.dead && ns.h.IsValid())
                n += DungeonCartoon.CountSummons(ns.idx)
    return c.maxSkeletons - n
}

function DungeonCartoon::NecrosAlive(s)
{
    if (!("necros" in s))
        return 0
    local n = 0
    foreach (ns in s.necros)
        if (!ns.dead && ns.h.IsValid())
            n++
    return n
}

// Call of the Dead.
function DungeonCartoon::Boss_tf_necros(s)
{
    local c  = s.bt.necros
    local n  = DungeonCartoon.NecroCountFor(s)
    local TS = DungeonCartoon.BossAnimTime(s, "melee_2h_slam", 3.6)
    local at = TS * 0.55
    local pos = s.h.GetOrigin()
    local spots = []
    for (local i = 0; i < n; i++)
    {
        local a = s.yaw * 0.01745329 + 3.1415926 + (i - (n - 1) * 0.5) * 1.1
        local want = pos + Vector(cos(a) * c.ring, sin(a) * c.ring, 0)
        local spot = DungeonCartoon.BossLandSpot(s, pos, want)
        spots.append(spot)
        DungeonCartoon.BossRing(spot, 70.0, at, c.beamColor, 10)
    }
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444" + s.bt.name + ": \x07FFFFFF\"RISE, MY SERVANTS!\"")
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossTell(s, at)
    DungeonCartoon.BossAct(s, "necros", "melee_2h_slam", TS, [
        [at, function(s) {
            DungeonCartoon.BossSound("impact", null, s.h.GetOrigin())
            DungeonCartoon.BossShake(s.h.GetOrigin(), 12.0, 1400.0, 1.0)
            foreach (spot in spots)
                DungeonCartoon.SpawnBossNecro(s, spot)
        }],
    ])
}

function DungeonCartoon::SpawnBossNecro(boss, pos)
{
    if (!DungeonCartoon.SummonRoom())
        return null   // (round 42: the map's full - SummonCapCfg)
    local c   = boss.bt.necros
    local cfg = DungeonCartoon.Models.zombie_necromancer
    DungeonCartoon.NecroCount++
    local name = "dc_necro_" + (DungeonCartoon.NecroCount % 256) // (the beam finds it by name)
    local h = SpawnEntityFromTable("prop_dynamic_override", { origin = pos, angles = Vector(0, boss.yaw, 0), model = cfg.model, solid = 0, targetname = name })
    if (h == null)
        return null
    local idx = h.entindex()
    NetProps.SetPropInt(h, "m_takedamage", 0) // only script damage (human abilities)
    try { h.SetTeam(DC_ZOMBIE_TEAM) } catch (e) {} // (a prop may not keep a team in CS:S - its skeletons don't depend on it: IsNpcMaster, Summons.nut)
    h.AcceptInput("SetDefaultAnimation", cfg.idleAnim, null, null)
    h.AcceptInput("SetAnimation", "use_item", null, null)
    DungeonCartoon.ApplySkin(h, DungeonCartoon.GetInverseSkin(DungeonCartoon.ZombieSkin))

    local humans = DungeonCartoon.CountHumansAlive()
    local hp = c.hpBase + c.hpPerHuman * ((humans > 1) ? humans : 1)
    local now = Time()
    h.ValidateScriptScope()
    local s = h.GetScriptScope()
    s.isNecro    <- true
    s.label      <- "Necromancer"
    s.h          <- h
    s.idx        <- idx
    s.boss       <- boss
    s.c          <- c
    s.hp         <- hp
    s.dying      <- false
    s.dead       <- false
    s.cfg        <- { health = hp, speed = c.speed }  // (health: ShowSummonHealth; speed: SummonMove)
    s.necroCfg   <- cfg
    s.yaw        <- boss.yaw
    s.lastThink  <- now
    s.activeAt   <- now + 1.2   // rising
    s.nextCast   <- now + c.firstCast
    s.raise      <- DungeonCartoon.NecroScale(c.raise[0], c.raise[1], c.perSkeleton)
    s.maxAlive   <- DungeonCartoon.NecroScale(c.maxAlive[0], c.maxAlive[1], c.perSkeleton)
    s.castUntil  <- 0.0
    s.nextOrder  <- now + 2.0
    s.nextHeal   <- now + 1.0
    s.anim       <- "use_item"
    // what the skeletons' movement code uses
    s.target <- null; s.grounded <- true; s.vz <- 0.0; s.onPath <- false; s.dropOK <- false
    s.path <- null; s.pathIdx <- 0; s.pathTime <- 0.0; s.pathTarget <- null; s.pathGoal <- null; s.search <- null
    s.nextPathAt <- 0.0; s.moveGoal <- null; s.followDir <- null; s.followSide <- 1; s.followDist <- 0.0; s.followUntil <- 0.0
    s.Think <- DungeonCartoon.NecroThink
    AddThinkToEnt(h, "Think")

    DungeonCartoon.Summons[idx] <- { prop = h, ownerIdx = -1, aiNecro = true }
    boss.necros.append(s)

    // the beam to the Warlord
    s.beam <- SpawnEntityFromTable("env_beam", { origin = pos, LightningStart = name, LightningEnd = "dc_boss_" + boss.kind,
        texture = "sprites/laserbeam.vmt", rendercolor = c.beamColor, renderamt = 170, BoltWidth = 5.0, NoiseAmplitude = 2.0, life = 0.0, spawnflags = 1 })
    if (s.beam != null)
        s.beam.AcceptInput("TurnOn", "", null, null)

    try { h.SetModelScale(0.2, 0.0); h.SetModelScale(1.0, 1.2) } catch (e) {}
    DungeonCartoon.Fx(pos + Vector(0, 0, 8), "gnoll_spell", 1.5)
    DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave_b", 1.2)
    return h
}

function DungeonCartoon::NecroThink()
{
    return DungeonCartoon.NecroUpdate(self)
}

function DungeonCartoon::NecroUpdate(h)
{
    local s = h.GetScriptScope()
    if (s == null || s.dead)
        return 1.0
    local now = Time()
    local dt  = now - s.lastThink
    s.lastThink = now
    if (dt > 0.2) dt = 0.2
    if (dt < 0.01) dt = 0.01

    if (s.hp <= 0.0 || !s.boss.h.IsValid() || s.boss.dead)
    {
        DungeonCartoon.NecroDie(s)
        return 1.0
    }
    if (now < s.activeAt)
        return 0.1

    local c   = s.c
    local pos = h.GetOrigin()

    // Heal the Warlord (the beam).
    if (now >= s.nextHeal)
    {
        s.nextHeal = now + 1.0
        local b = s.boss
        local got = ("necroHealed" in b) ? b.necroHealed : 0.0
        local cap = ("healCap" in c) ? b.maxhp * c.healCap : 1.0e9
        if (!b.dead && b.hp < b.maxhp && got < cap - 0.01)
        {
            local add = b.maxhp * c.heal
            if (add > cap - got)
                add = cap - got
            local was = b.hp
            b.hp += add
            if (b.hp > b.maxhp)
                b.hp = b.maxhp
            b.necroHealed <- got + (b.hp - was)
            if (b.necroHealed >= cap - 0.01)   // (once: the next tick doesn't come in here)
                DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07CC88FFThe Necromancers can't heal the Warlord any more this fight.")
        }
    }

    // The nearest human.
    local near = null
    local nd   = 99999.0
    foreach (p in DungeonCartoon.BossHumans(pos, 3000.0))
    {
        local d = (p.GetOrigin() - pos).Length()
        if (d < nd)
        {
            nd   = d
            near = p
        }
    }

    // Commanding its skeletons.
    if (now >= s.nextOrder)
    {
        s.nextOrder = now + c.orderEvery
        DungeonCartoon.NecroOrders(s, near, nd)
    }

    // Casting: stands still, then they rise.
    if (now < s.castUntil)
        return 0.05
    if (now >= s.nextCast && near != null && DungeonCartoon.CountSummons(s.idx) < s.maxAlive && DungeonCartoon.NecroSkeletonRoom(s.boss) > 0)
    {
        s.nextCast  = now + c.castEvery
        s.castUntil = now + 1.0
        DungeonCartoon.NecroAnim(s, "use_item", true)
        DungeonCartoon.Fx(pos + Vector(0, 0, 60), "gnoll_spell", 1.0)
        EntFireByHandle(h, "RunScriptCode", "DungeonCartoon.NecroRaise(self)", 0.6, null, null)
        return 0.05
    }

    // Keeping its distance.
    local wish = null
    if (near != null)
    {
        local d = near.GetOrigin() - pos
        d.z = 0
        local l = d.Length()
        if (l > 1.0)
            d = d * (1.0 / l)
        if (nd < c.flee)
            wish = Vector(-d.x, -d.y, 0)       // back off
        else if (nd > c.far)
            wish = d                           // come closer
        s.yaw = atan2(d.y, d.x) * 57.29578     // it always faces the humans
    }
    local heading = null
    if (wish != null)
    {
        s.cfg.speed = c.speed
        heading = DungeonCartoon.SummonMove(h, s, pos, wish, dt)
    }
    h.SetLocalAngles(QAngle(0, s.yaw, 0))
    DungeonCartoon.NecroAnim(s, (heading != null) ? s.necroCfg.runAnim : s.necroCfg.idleAnim)
    return 0.05
}

function DungeonCartoon::NecroAnim(s, anim, once = false)
{
    if (once)
    {
        s.h.AcceptInput("SetAnimation", anim, null, null)
        s.anim = anim
        return
    }
    if (s.anim == anim)
        return
    s.anim = anim
    s.h.AcceptInput("SetDefaultAnimation", anim, null, null)
    s.h.AcceptInput("SetAnimation", anim, null, null)
}

// Its skeletons rise around it (the player necromancer's own skeletons).
function DungeonCartoon::NecroRaise(h)
{
    local s = h.GetScriptScope()
    if (s == null || s.dead)
        return
    local c   = s.c
    local pos = h.GetOrigin()
    local room = s.maxAlive - DungeonCartoon.CountSummons(s.idx)
    local all = DungeonCartoon.NecroSkeletonRoom(s.boss)   // (2026-10-18: all of them together - maxSkeletons)
    if (all < room)
        room = all
    local n = (s.raise < room) ? s.raise : room
    for (local i = 0; i < n; i++)
    {
        local a = s.yaw * 0.01745329 + i * 6.2831853 / n
        local spot = pos + Vector(cos(a) * 80.0, sin(a) * 80.0, 0)
        local gz = DungeonCartoon.SummonGroundZ(h, spot.x, spot.y, pos.z + 48.0, 144.0)
        if (gz != null)
            spot = Vector(spot.x, spot.y, gz)
        if (DungeonCartoon.SpawnSummon(h, s.necroCfg, spot, s.yaw) != null)
            DungeonCartoon.Fx(spot + Vector(0, 0, 8), s.necroCfg.summon.spawnParticle, 1.2)
    }
    DungeonCartoon.PlayRoleSound(s.necroCfg, "secondary", h)
}

// Its orders (the same ones a player necromancer gives - Summons.nut):
// someone at it -> FOLLOW (protect me); otherwise ATTACK a human, often one
// hanging back; nobody around -> HUNT.
function DungeonCartoon::NecroOrders(s, near, nd)
{
    local c   = s.c
    local cur = DungeonCartoon.SkeletonOrderOf(s.idx)
    local o   = null
    if (near != null && nd < c.guardRange)
        o = { mode = "follow" }
    else
    {
        local pool = DungeonCartoon.BossHumans(s.h.GetOrigin(), 1600.0)
        if (pool.len() > 0)
        {
            if (cur != null && cur.mode == "attack" && cur.target.IsValid() && cur.target.IsAlive() && Time() < cur.until)
                return // still on it
            o = { mode = "attack", target = pool[RandomInt(0, pool.len() - 1)], until = Time() + 10.0, prev = null }
        }
    }
    local same = (cur == null && o == null) || (cur != null && o != null && cur.mode == o.mode && o.mode != "attack")
    if (same)
        return
    if (o != null)
        DungeonCartoon.SkeletonOrders[s.idx] <- o
    else if (s.idx in DungeonCartoon.SkeletonOrders)
        delete DungeonCartoon.SkeletonOrders[s.idx]
    DungeonCartoon.RefreshSkeletons(s.idx)
}

function DungeonCartoon::NecroDie(s)
{
    if (s.dead)
        return
    s.dead  = true
    s.dying = true
    local h = s.h
    if (s.idx in DungeonCartoon.Summons)
        delete DungeonCartoon.Summons[s.idx]
    if ("beam" in s && s.beam != null && s.beam.IsValid())
        s.beam.Kill()
    try { h.SetTeam(0) } catch (e) {} // (its skeletons crumble: they check s.dead - Summons.nut)
    DungeonCartoon.DespawnSummonsOf(s.idx)
    h.AcceptInput("SetDefaultAnimation", s.necroCfg.summon.deathPoseAnim, null, null)
    h.AcceptInput("SetAnimation", s.necroCfg.summon.deathAnim, null, null)
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 40), "gnoll_spell", 1.2)
    DungeonCartoon.PlaySummonSound("die", h)
    EntFireByHandle(h, "Kill", "", 4.0, null, null)
    local boss = s.boss
    if (!boss.dead)
    {
        local left = DungeonCartoon.NecrosAlive(boss)
        local lash = ""
        if (s.hp <= 0.0) // killed (not just gone with him): the beam snaps back into him
        {
            local dmg = boss.maxhp * s.c.backlash
            boss.hp -= dmg
            if (boss.hp < 1.0)
                boss.hp = 1.0
            if (boss.h.IsValid())
            {
                boss.h.AcceptInput("Color", "180 90 255", null, null)
                EntFireByHandle(boss.h, "Color", DungeonCartoon.BossTint(boss), 0.25, null, null)
                DungeonCartoon.Fx(boss.h.GetOrigin() + Vector(0, 0, 80), "gnoll_spell", 1.0)
            }
            lash = " \x07CC88FFThe backlash hurts the Warlord! (-" + dmg.tointeger() + ")"
        }
        if (left == 0)
            boss.necrosBackAt <- Time() + s.c.recall
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0766FF66A Necromancer falls!" + lash + " \x07AAAAAA" + ((left > 0) ? "(" + left + " left)" : "(the Warlord is on his own again)"))
    }
}

function DungeonCartoon::NecrosDieWith(boss)
{
    if (!("necros" in boss))
        return
    foreach (ns in boss.necros)
        DungeonCartoon.NecroDie(ns)
}

// =============================================================================
// The health bar (at the bottom of the screen of everyone near a boss)
// =============================================================================
// compact (!dc hud - round 47, the user's video: the bar ran off a narrow screen): a 10-wide bar, the long tags short
function DungeonCartoon::BossStatusLines(hPlayer, now, compact = false)
{
    if (DungeonCartoon.Bosses.len() == 0 || hPlayer == null || !hPlayer.IsValid())
        return null
    local bc  = DungeonCartoon.BossCfg
    local me  = hPlayer.GetOrigin()
    local out = ""
    foreach (idx, s in DungeonCartoon.Bosses)
    {
        if (s.dead || !s.h.IsValid())
            continue
        if ((s.h.GetOrigin() - me).LengthSqr() > bc.hudRange * bc.hudRange)
            continue
        local frac = s.hp / s.maxhp
        if (frac < 0.0) frac = 0.0
        local w   = compact ? 10 : 30
        local n   = (frac * w + 0.5).tointeger()
        local bar = ""
        for (local i = 0; i < w; i++)
            bar += (i < n) ? "|" : "."
        local tag = (now < s.staggerUntil) ? "   STAGGERED!" : (s.guarding ? "   GUARDING" : ((s.state == "intro") ? "   RISING" : ""))
        if (s.state == "ult" && ("ultTag" in s))
            tag = "   " + s.ultTag
        else if (("duo" in s) && DungeonCartoon.BossDuetWaits(s))
            tag = "   " + DungeonCartoon.DuetWaitTag(s, compact)
        else if (DungeonCartoon.BossHomeForUlt(s))
            tag = compact ? "   INVULNERABLE" : "   INVULNERABLE - ITS ULTIMATE IS COMING"
        if (tag == "" && now >= s.nextStaggerAt && DungeonCartoon.BossPosture(s, now) >= 0.6)
            tag = "   POSTURE BREAKING!"
        local n = DungeonCartoon.NecrosAlive(s)
        if (n > 0)
            tag += compact ? "   +" + n + " HEALING IT" : "   +" + n + " NECROMANCER" + ((n > 1) ? "S" : "") + " HEALING IT"
        if (("tagFn" in s.bt) && s.state != "ult")
            tag += DungeonCartoon["BossTag_" + s.kind](s, now)
        tag += DungeonCartoon.BossWardTag(s, now)
        out += ((out == "") ? "" : "\n") + s.bt.short + (compact ? " [" : "  [") + bar + (compact ? "] " : "]  ") + (frac * 100.0 + 0.5).tointeger() + "%" + tag
    }
    return (out == "") ? null : out
}
