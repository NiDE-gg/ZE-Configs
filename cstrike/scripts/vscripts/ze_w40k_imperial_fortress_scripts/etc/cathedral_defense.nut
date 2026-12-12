IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Cathedral defense — the two-phase ending (tower defense).
// Included by main.nut; the map calls these on main_script via RunScriptCode
// (no parameters, so they are safe in Hammer outputs):
//
//   CathedralQuestStart()   shows the quest on everyone's screen
//   CathedralPhase1Start()  waves of NPCs walk three lanes to the entrance
//   CathedralPhase2Start()  the Bloodthirster walks to the door and breaks it
//   CathedralEndlessStart() endless mode: unlimited, ever harder waves (see below)
//   CathedralStop()         stops everything (e.g. map reset)
//   CathedralZombieEntered() from the trigger inside the cathedral (phase 1:
//                           a T that enters counts as one enemy through)
//
// Map setup (names are fixed, numbers start at 1):
//   Lanes "tau", "orc", "necron":
//     cathedral_<lane>_spawn       where that lane's NPCs appear (optional: the
//                                  first path node is used if it's missing)
//     cathedral_<lane>_path_1..N   path nodes (path_track or info_target), the
//                                  last one is the cathedral entrance
//   Boss:
//     cathedral_boss_spawn, cathedral_boss_path_1..N (last = in front of the door)
//     cathedral_door               the door entity the boss destroys
//   Optional logic_relays (Trigger is fired on them):
//     cathedral_phase1_done        phase 1 survived
//     cathedral_t_win / cathedral_ct_win
//   Without the win relays the losing team is killed off by script.
//
// Phase 1: WAVES waves; every wave sends a stream of NPCs down each lane.
//   NPCs never attack; every one that reaches the end of its lane counts as
//   one "through". LEAK_LIMIT throughs and the T win. Surviving all waves
//   fires cathedral_phase1_done and (if PHASE2_AUTO_DELAY >= 0) starts phase 2.
//   Flying NPCs travel FLY_HEIGHT above their lane, out of melee reach.
// Phase 2: the Bloodthirster walks its path and attacks the door. After
//   DOOR_BREAK_TIME seconds of attacks (stuns pause it) the door explodes and
//   the T win. Killing the boss first wins it for the CT.
// Endless (phase 3): like phase 1, but the waves never stop. Every wave has more
//   enemies (x ENDLESS_COUNT_GROWTH), more HP (x ENDLESS_HP_GROWTH), a little
//   more speed and faster spawns; at most ENDLESS_MAX_ALIVE walk at once. Every
//   SWARM_EVERY waves a drone swarm (3, 6, 10, 10, ...) spawns in the air
//   at "cathedral_drone_path_1", flies via _2 (, _3, ... for routing around
//   corners) and hunts the humans around the last node;
//   a wave is cleared once its NPCs and drones are all dead. The humans can't
//   win: it ends when ENDLESS_LEAK_LIMIT enemies got through or every human is dead,
//   and the run's statistics are printed in chat.
// -----------------------------------------------------------------------

local LANES               = ["tau", "orc", "necron"];
local LEAK_LIMIT          = 20;
local WAVES               = 5;
local WAVE_BASE_SIZE      = 4;     // NPCs per lane in wave 1...
local WAVE_SIZE_GROWTH    = 1;     // ...plus this many more each wave
local SPAWN_INTERVAL      = 2.0;   // seconds between NPCs on the same lane
local WAVE_BREAK          = 12.0;  // pause between waves
local FIRST_WAVE_DELAY    = 5.0;
local PHASE2_AUTO_DELAY   = 10.0;  // phase 2 starts this long after phase 1; -1 = only via CathedralPhase2Start()
local FLY_HEIGHT          = 800.0;

local BOSS_HP_BASE        = 5000;  // + BOSS_HP_PER_CT per CT alive when it spawns
local BOSS_HP_PER_CT      = 20000;
local BOSS_SPEED          = 81.0;   // 10% slower than the original 90
local DOOR_BREAK_TIME     = 30.0;
local BOSS_REVEAL_TIME    = 3.0;   // everyone looks at cathedral_boss_view (frozen) before the boss spawns
local BOSS_LOSE_LINE_DELAY = 2.5;  // its "lose" line plays this long after its death line
local LEVEL_COUNTER_NAME  = "Level_Counter"; // +1 when the Bloodthirster is slain (level 2 = endless)
// T players can't attack (no knife, so no infecting) during both phases;
// zombie item abilities (Khorne etc.) are allowed in phase 1 and blocked in phase 2.
local BLOCK_T_WEAPONS     = true;

// Phase 1: every alive T (also ones that respawn) gets the Khorne item, and
// their HP is set to ZOMBIE_HP_BASE + ZOMBIE_HP_PER_CT * alive CTs, like the NPCs.
// A T entering the cathedral (trigger -> CathedralZombieEntered()) counts as one
// enemy through and is sent back to "cathedral_zombie_return" (or killed if there
// is no such info_target, so they respawn).
local GIVE_KHORNE         = true;
local KHORNE_TEMPLATE     = "khorne_template"; // point_template of the Khorne item (like the CT items)
local WEAPON_STRIP_NAME   = "strip";           // the map's player_weaponstrip, used before the item spawns
local KHORNE_FREEZE_TIME  = 1.0;   // the T is held in place this long while the item spawns on them
local KHORNE_SPAWN_DELAY  = 0.1;   // into the freeze, so they are standing still
local ZOMBIE_HP_BASE      = 1000;
local ZOMBIE_HP_PER_CT    = 100;

// Endless mode, all growing exponentially per wave (N = wave number):
//   enemies: ENDLESS_BASE_COUNT * ENDLESS_COUNT_GROWTH^(N-1)
//            (wave 5: ~37, 10: ~93, 15: ~231, 20: ~575)
//   HP:      ENDLESS_HP_START * ENDLESS_HP_GROWTH^(N-1) times the normal HP
//            (wave 1: x1.5, 5: x3.1, 10: x7.7, 15: x19, 20: x48)
local ENDLESS_FIRST_WAVE_DELAY = 8.0;
local ENDLESS_WAVE_BREAK      = 8.0;
local ENDLESS_LEAK_LIMIT      = 20;    // enemies through until the cathedral falls (phase 1 uses LEAK_LIMIT)
local ENDLESS_BASE_COUNT      = 40;    // wave 1, spread over the lanes
local ENDLESS_COUNT_GROWTH    = 1.20;
local ENDLESS_HP_START        = 1.5;
local ENDLESS_HP_GROWTH       = 1.2;
local ENDLESS_SPEED_GROWTH    = 0.03;  // +3% speed per wave...
local ENDLESS_SPEED_MAX       = 1.8;   // ...up to +80%
local ENDLESS_SPAWN_INTERVAL  = 1.5;   // seconds between NPCs on a lane in wave 1...
local ENDLESS_SPAWN_SHRINK    = 0.90;  // ...times this per wave...
local ENDLESS_SPAWN_MIN       = 0.25;  // ...but never faster than this (= the tick rate)
local ENDLESS_MAX_ALIVE       = 100;   // walking NPCs at once; spawning waits above this

// Endless drone swarms (waves 5, 10, 15, ...): SWARM_BASE_COUNT, doubling each
// time, at most SWARM_MAX. They don't walk a lane or enter the cathedral: they
// fly to cathedral_drone_path_2 and hunt the humans from there.
local SWARM_EVERY         = 5;
local SWARM_BASE_COUNT    = 3;
local SWARM_MAX           = 10;
local SWARM_HP_BASE       = 400;   // normal drones have 120 (+20 per alive CT)...
local SWARM_HP_PER_CT     = 40;    // ...swarm drones this, times the wave's HP multiplier
local SWARM_DAMAGE_BASE   = 2;     // per laser...
local SWARM_DAMAGE_GROWTH = 1.08;  // ...times this per wave (wave 5: 3, 10: 4, 20: 8)
local SWARM_SPAWN_PER_TICK = 4;    // spawned in small batches, not all in one frame
local SWARM_SPREAD        = 300.0; // spawn / route points are scattered this far
local SWARM_AIR_HEIGHT    = 1200.0;
local SWARM_RANGE_MULT    = 2.0;    // spot / chase range vs. a normal drone (1800 / 2400 units) // route height above the ground (below any ceiling / skybox)
local SWARM_THINK         = 0.1;   // slower think than a lone drone (80 of them is a lot of script)
local DRONE_SCRIPT        = "ze_w40k_imperial_fortress_scripts/npcs/drone.nut";

// Best endless run on this map (kept across rounds until map change).
if (!("CATHEDRAL_ENDLESS_BEST" in getroottable()))
    ::CATHEDRAL_ENDLESS_BEST <- 0;

local TICK_INTERVAL       = 0.25;
local HUD_CHANNEL         = 4;     // items use 3, the old quest display 2
local HUD_X               = 0.75;
local HUD_Y               = 0.05;
local HUD_HOLD_TIME       = 10.0;
local HUD_KEEPALIVE       = 9.0;

local PATH_NPC_SCRIPT     = "ze_w40k_imperial_fortress_scripts/npcs/path_npc.nut";

// NPC types that walk the lanes. health = baseHp + perCt * alive CTs.
// Flyers (flying = true) travel FLY_HEIGHT up and fall when killed. Every type
// plays "death" -> "dead" when killed unless it sets deathAnim = "" (no such animation).
local NPC_TYPES = {
    Kroot      = { name = "Kroot",           model = WARCRAFT_CONST.MODEL_NPC_KROOT,       baseHp = 300,  perCt = 40,  speed = 240.0, anim = "run",   flying = false, deathSound = WARCRAFT_CONST.SOUND_KROOT_DEATH },
    Knarloc    = { name = "Knarloc",         model = WARCRAFT_CONST.MODEL_NPC_KNARLOC,     baseHp = 1500, perCt = 150, speed = 140.0, anim = "run",   flying = false, deathSound = WARCRAFT_CONST.SOUND_KNARLOC_DEATH },
    Vespid     = { name = "Vespid",          model = WARCRAFT_CONST.MODEL_NPC_VESPID,      baseHp = 200,  perCt = 30,  speed = 200.0, anim = "run",  flying = true,  deathSound = WARCRAFT_CONST.SOUND_VESPID_DEATH },
    Drone      = { name = "Gun Drone",       model = WARCRAFT_CONST.MODEL_NPC_DRONE,       baseHp = 120,  perCt = 20,  speed = 280.0, anim = "hover", flying = true,  deathSound = WARCRAFT_CONST.SOUND_DRONE_DEATH, deathAnim = "" },
    ChoppaBoy  = { name = "Choppa Boy",      model = WARCRAFT_CONST.MODEL_NPC_CHOPPABOY,   baseHp = 300,  perCt = 40,  speed = 220.0, anim = "run",   flying = false, deathSound = WARCRAFT_CONST.SOUND_CHOPPABOY_DEATH },
    Burnaboy   = { name = "Burna Boy",       model = WARCRAFT_CONST.MODEL_NPC_BURNABOY,    baseHp = 400,  perCt = 50,  speed = 160.0, anim = "run",   flying = false, deathSound = WARCRAFT_CONST.SOUND_BURNABOY_DEATH },
    Nobz       = { name = "Nobz",            model = WARCRAFT_CONST.MODEL_NPC_NOBZ,        baseHp = 600,  perCt = 60,  speed = 180.0, anim = "run",   flying = false, deathSound = WARCRAFT_CONST.SOUND_NOBZ_DEATH },
    GrotBomb   = { name = "Grot Bomb",       model = WARCRAFT_CONST.MODEL_NPC_GROTBOMB,    baseHp = 150,  perCt = 25,  speed = 260.0, anim = "idle",  flying = true,  deathSound = WARCRAFT_CONST.SOUND_GROTBOMB_EXPLOSION, deathAnim = "" },
    Flayed     = { name = "Flayed One",      model = WARCRAFT_CONST.MODEL_NPC_FLAYED,      baseHp = 250,  perCt = 30,  speed = 260.0, anim = "run",   flying = false, deathSound = WARCRAFT_CONST.SOUND_FLAYED_DEATH },
    Wraith     = { name = "Canoptek Wraith", model = WARCRAFT_CONST.MODEL_NPC_WRAITH,      baseHp = 500,  perCt = 60,  speed = 280.0, anim = "run",   flying = false, deathSound = WARCRAFT_CONST.SOUND_WRAITH_DEATH },
    TombSpider = { name = "Tomb Spider",     model = WARCRAFT_CONST.MODEL_NPC_TOMB_SPIDER, baseHp = 800,  perCt = 80,  speed = 150.0, anim = "run",   flying = false, deathSound = WARCRAFT_CONST.SOUND_TOMB_SPIDER_DEATH }
};

// What each lane sends; a type listed twice comes twice as often.
local LANE_TYPES = {
    tau    = ["Kroot", "Kroot", "Knarloc", "Vespid", "Drone"],
    orc    = ["ChoppaBoy", "ChoppaBoy", "Burnaboy", "Nobz", "GrotBomb"],
    necron = ["Flayed", "Flayed", "Wraith", "TombSpider"]
};

local BOSS = {
    name           = "Bloodthirster",
    model          = WARCRAFT_CONST.MODEL_BOSS_BLOODTHIRSTER,
    spawnAnim      = "spawn",  // played on arrival...
    spawnRootTime  = 3.5,      // ...while it stays rooted this long
    moveAnim       = "run",
    idleAnim       = "stand",
    deathAnim      = "death",
    deadAnim       = "dead",
    attackAnims    = ["attack1", "attack2"],
    attackInterval = 1.6,
    attackSound    = WARCRAFT_CONST.SOUND_BLOODTHIRSTER_ATTACK,
    deathSound     = ""  // its death line is played map-wide by the manager instead
};

// -----------------------------------------------------------------------
// State (root table so the NPC callbacks can reach it)
// -----------------------------------------------------------------------

::CATHEDRAL_HOST <- self; // main_script; runs the tick loop

// main.nut runs again every round, so this also clears last round's state.
::CATHEDRAL <- null;

local NewState = function() {
    return {
        token        = 0,
        phase        = 0,      // 0 quest only, 1 waves, 2 boss, 3 endless
        ended        = false,
        result       = "",     // "ct" / "t" once ended
        leaks        = 0,
        wave         = 0,
        waveSpawning = false,
        nextWaveAt   = 0.0,
        lanes        = {},     // lane -> { nodes, spawnPos, queue, nextSpawnAt }
        alive        = {},     // entindex -> path NPC
        boss         = null,
        bossMaxHp    = 1,
        bossAtDoor   = false,
        doorTime     = 0.0,
        bossHpLines  = 0,      // how many of the 75/50/25% voice lines have played
        phase1Done   = false,
        zombies      = {},     // T entindex -> { player, given, giveAt } for the Khorne item
        zombiesStarted = false, // first give of phase 1 done (later ones are delayed)
        revealing    = false,  // boss reveal in progress (players frozen)
        frozen       = [],     // players frozen by the reveal
        hud          = null,
        lastHudText  = null,
        lastHudSend  = 0.0,

        // Endless mode
        waveActive   = false,  // a wave is spawning or still has enemies alive
        hpMult       = 1.0,
        speedMult    = 1.0,
        spawnInterval = SPAWN_INTERVAL,
        swarm        = {},     // entindex -> swarm drone
        swarmQueue   = 0,      // drones still to spawn this wave
        swarmStart   = null,   // cathedral_drone_path_1 (in the air)
        swarmRoute   = [],     // cathedral_drone_path_2, _3, ... (in the air); the last is home
        hadCts       = false,  // there were humans alive (so "all dead" means something)
        startTime    = 0.0,
        stats        = { kills = 0, droneKills = 0, zombieBreaks = 0, byPlayer = {} }
    };
};

// -----------------------------------------------------------------------
// Helpers
// -----------------------------------------------------------------------

local FireRelay = function(name) {
    local found = false;
    for (local e = null; e = Entities.FindByName(e, name); ) {
        EntFireByHandle(e, "Trigger", "", 0.0, null, null);
        found = true;
    }
    return found;
};

local Announce = function(text) {
    ClientPrint(null, WARCRAFT_CONST.HUD_PRINTTALK, "\x07FFD700[Cathedral] \x07FFFFFF" + text);
};

// A sound everyone hears at full volume (quest, phase start, victory, boss lines).
local PlayGlobalSound = function(sound) {
    EmitSoundEx({ sound_name = sound, sound_level = WARCRAFT_CONST.SOUND_LEVEL_GLOBAL, volume = 1.0 });
};

// Same, callable from a delayed RunScriptCode.
::CathedralPlayGlobalSound <- function(sound) {
    PlayGlobalSound(sound);
};

// Path nodes <prefix>_1, <prefix>_2, ... in order.
local FindNodes = function(prefix) {
    local list = [];
    for (local i = 1; ; i++) {
        local node = Entities.FindByName(null, prefix + "_" + i);
        if (!WARCRAFTIsValidEntity(node))
            break;
        list.append(node);
    }
    return list;
};

local GroundBelow = function(pos) {
    local trace = { start = pos + Vector(0, 0, 32), end = pos - Vector(0, 0, 2048), mask = 16513 };
    TraceLineEx(trace);
    return trace.hit ? trace.endpos + Vector(0, 0, 2) : pos;
};

// FLY_HEIGHT above pos, but below any ceiling.
local SkyAbove = function(pos) {
    local trace = { start = pos + Vector(0, 0, 16), end = pos + Vector(0, 0, FLY_HEIGHT), mask = 16513 };
    TraceLineEx(trace);
    return trace.hit ? Vector(pos.x, pos.y, WARCRAFTMaxValue(pos.z + 16.0, trace.endpos.z - 64.0)) : pos + Vector(0, 0, FLY_HEIGHT);
};

// Creates a path NPC at `pos` and starts it on `nodes`. It can't take damage
// until it starts (Begin), so its health is set before anyone can hit it. Only
// the boss waits at "npc_spawn" and is moved to pos when it starts.
local SpawnPathNpc = function(model, pos, nodes, cfg) {
    local npc = Entities.CreateByClassname("prop_dynamic_override");
    if (!WARCRAFTIsValidEntity(npc))
        return null;
    npc.KeyValueFromString("targetname", "cathedral_npc_" + UniqueString());
    npc.KeyValueFromString("model", model);
    npc.KeyValueFromString("DefaultAnim", cfg.spawnAnim != "" ? cfg.spawnAnim : cfg.moveAnim);
    npc.KeyValueFromInt("solid", 2);
    npc.KeyValueFromInt("DisableBoneFollowers", 1);
    npc.KeyValueFromInt("disablereceiveshadows", 1);
    npc.KeyValueFromInt("disableshadows", 1);
    // Placeholder engine health until Begin sets the real (proxy) health.
    npc.KeyValueFromInt("health", ::WARCRAFT_NPC_PLACEHOLDER_HEALTH);
    npc.DispatchSpawn();

    local angles = QAngle(0, 0, 0);
    if (nodes.len() > 0) {
        local d = nodes[0].GetOrigin() - pos;
        angles = QAngle(0, atan2(d.y, d.x) * 180.0 / PI, 0);
    }

    // Shootable once activated, but never blocks players.
    NetProps.SetPropInt(npc, "m_CollisionGroup", 2);
    npc.SetHealth(100000);

    npc.AcceptInput("RunScriptFile", PATH_NPC_SCRIPT, null, null);
    local scope = npc.GetScriptScope();
    if (scope == null || !("Begin" in scope)) {
        printl("[Cathedral] Could not load " + PATH_NPC_SCRIPT);
        npc.AcceptInput("Kill", "", null, null);
        return null;
    }
    WARCRAFTStageNpc(npc, pos, angles, function(activated) {
        activated.GetScriptScope().Begin(cfg);
    }, cfg.isBoss);
    // Enemy logo above the model (path_npc.nut removes it on death/despawn).
    WARCRAFTCreateEnemyLogo(npc, WARCRAFTEnemyLogoHeight(npc), "", cfg.flying);
    return npc;
};

// -----------------------------------------------------------------------
// Player restrictions
// -----------------------------------------------------------------------

// Pushes every alive T's next attack (player and active weapon) a little into
// the future; called every tick, so they can't swing their knife at all.
local BlockTWeapons = function(now) {
    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.TERRORIST)
            continue;
        NetProps.SetPropFloat(p, "m_flNextAttack", now + 0.5);
        local weapon = NetProps.GetPropEntity(p, "m_hActiveWeapon");
        if (WARCRAFTIsValidEntity(weapon)) {
            NetProps.SetPropFloat(weapon, "m_flNextPrimaryAttack", now + 0.5);
            NetProps.SetPropFloat(weapon, "m_flNextSecondaryAttack", now + 0.5);
        }
    }
};

// Zombie item abilities (Khorne etc.) use the boss-fight switch from common.nut.
// Only toggled when it changes, since the switch announces itself in chat.
local SetZombieItemsBlocked = function(blocked) {
    if (!("WARCRAFTSetBossFightZombieItemDisabled" in getroottable()))
        return;
    if (::WARCRAFTIsBossFightZombieItemDisabled() != blocked)
        ::WARCRAFTSetBossFightZombieItemDisabled(blocked);
};

// -----------------------------------------------------------------------
// Phase 1 zombies: Khorne item, scaled HP, instructions
// -----------------------------------------------------------------------

local ZombieMaxHealth = function() {
    return ZOMBIE_HP_BASE + ZOMBIE_HP_PER_CT * WARCRAFTCountAliveCTPlayers();
};

// Gives a T the Khorne item: holds them in place (no gravity, so a falling or
// bhopping zombie stops dead), spawns khorne_template on them shortly after,
// and lets them go again after KHORNE_FREEZE_TIME.
local GiveKhorne = function(p) {
    p.SetAbsVelocity(Vector(0, 0, 0));
    WARCRAFTFreezePlayer(p);
    EntFireByHandle(::CATHEDRAL_HOST, "RunScriptCode", "::CathedralSpawnKhorneOn(activator)", KHORNE_SPAWN_DELAY, p, p);
    EntFireByHandle(p, "RunScriptCode", "::WARCRAFTUnfreezePlayer(self)", KHORNE_FREEZE_TIME, null, null);
};

// Strips the player's weapons, then spawns khorne_template on them
// (env_entity_maker spawns it relative to the point_template's origin, moved to
// the maker's position and angles).
::CathedralSpawnKhorneOn <- function(p) {
    if (!WARCRAFTIsAlivePlayer(p) || p.GetTeam() != WARCRAFT_TEAM.TERRORIST)
        return;
    if (!WARCRAFTIsValidEntity(Entities.FindByName(null, KHORNE_TEMPLATE))) {
        printl("[Cathedral] point_template '" + KHORNE_TEMPLATE + "' not found, can't give the Khorne item.");
        return;
    }

    // Strip everything first (the map's player_weaponstrip "strip"), so the
    // item's own weapon is free to be picked up.
    local strip = Entities.FindByName(null, WEAPON_STRIP_NAME);
    if (WARCRAFTIsValidEntity(strip))
        strip.AcceptInput("Strip", "", p, p);
    else
        printl("[Cathedral] player_weaponstrip '" + WEAPON_STRIP_NAME + "' not found, the T keeps their weapons.");

    local maker = Entities.CreateByClassname("env_entity_maker");
    if (!WARCRAFTIsValidEntity(maker))
        return;
    maker.KeyValueFromString("EntityTemplate", KHORNE_TEMPLATE);
    maker.DispatchSpawn();
    maker.SetAbsOrigin(p.GetOrigin());
    maker.SetAbsAngles(QAngle(0, p.EyeAngles().y, 0));
    maker.AcceptInput("ForceSpawn", "", null, null);
    EntFireByHandle(maker, "Kill", "", 0.1, null, null);
};

local TellZombie = function(p, phase) {
    if (phase == 1 || phase == 3) {
        ClientPrint(p, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x07CC2222[Cathedral] \x07FFFFFFYou have been gifted the power of Khorne! Run into the cathedral to break through (+1 for your side), or slay the humans with your Khorne abilities.");
        ClientPrint(p, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x07CC2222[Cathedral] \x07FF9999You can't infect humans and your knife is useless during this phase — only your abilities work.");
        ClientPrint(p, WARCRAFT_CONST.HUD_PRINTCENTER, "Break into the cathedral or kill the humans with your abilities!");
    } else {
        ClientPrint(p, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x07CC2222[Cathedral] \x07FFFFFFThe Bloodthirster is breaking down the cathedral door — keep the humans away from it!");
        ClientPrint(p, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x07CC2222[Cathedral] \x07FF9999You can't infect humans and your Khorne abilities are sealed during this phase.");
        ClientPrint(p, WARCRAFT_CONST.HUD_PRINTCENTER, "Protect the Bloodthirster!");
    }
};

// Called from main.nut's player_spawn handler: a respawned zombie is forgotten
// so the next tick gives them the item and scaled HP again, even if they
// respawned between two ticks.
::CathedralOnPlayerSpawn <- function(p) {
    local s = ::CATHEDRAL;
    if (s == null || !WARCRAFTIsValidEntity(p))
        return;
    local idx = p.GetEntityIndex();
    if (idx in s.zombies)
        delete s.zombies[idx];
};

// Every tick in both phases: alive Ts without the item get it (with
// instructions), dead ones are forgotten (they get a new one on respawn), and
// everyone's HP is kept in line with the alive CTs.
// The first give of phase 1 is immediate; zombies that show up later (respawn,
// newly joined) get theirs RESPAWN_GIVE_DELAY later, after the zombie plugin
// has finished setting them up (it could strip a freshly given item).
local RESPAWN_GIVE_DELAY = 1.0;

local TickZombies = function(now) {
    local s = ::CATHEDRAL;
    local maxHp = ZombieMaxHealth();

    local gone = [];
    foreach (idx, z in s.zombies) {
        if (!WARCRAFTIsValidEntity(z.player) || !z.player.IsAlive() || z.player.GetTeam() != WARCRAFT_TEAM.TERRORIST)
            gone.append(idx);
    }
    foreach (idx in gone)
        delete s.zombies[idx];

    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.TERRORIST)
            continue;
        local idx = p.GetEntityIndex();
        if (!(idx in s.zombies))
            s.zombies[idx] <- { player = p, given = false, giveAt = s.zombiesStarted ? now + RESPAWN_GIVE_DELAY : now };

        local z = s.zombies[idx];
        if (!z.given) {
            // The 1s give-freeze would cut the boss reveal short, so wait for it to end.
            if (now < z.giveAt || s.revealing)
                continue;
            z.given = true;
            // Zombies already holding a Khorne item (e.g. from the Khorne raid
            // before phase 1) keep theirs instead of getting a second one.
            if (::WARCRAFTGetEnemyLogo(p) == null)
                GiveKhorne(p);
            p.SetMaxHealth(maxHp);
            p.SetHealth(maxHp);
            TellZombie(p, s.phase);
            continue;
        }

        // Map HP (e.g. 50000 while traversing) is capped to the scaled value.
        p.SetMaxHealth(maxHp);
        if (p.GetHealth() > maxHp)
            p.SetHealth(maxHp);
    }
    s.zombiesStarted = true;
};

// Snaps every alive player's view to `pos`, then freezes them (FL_FROZEN keeps
// the view where it is and blocks moving and shooting).
local FreezeViewsOn = function(pos) {
    local s = ::CATHEDRAL;
    s.frozen = [];
    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (!p.IsAlive())
            continue;
        local d = pos - p.EyePosition();
        local yaw = atan2(d.y, d.x) * 180.0 / PI;
        local pitch = -atan2(d.z, sqrt(d.x * d.x + d.y * d.y)) * 180.0 / PI;
        p.SnapEyeAngles(QAngle(pitch, yaw, 0));
        p.SetAbsVelocity(Vector(0, 0, 0));
        NetProps.SetPropInt(p, "m_fFlags", NetProps.GetPropInt(p, "m_fFlags") | WARCRAFT_CONST.FL_FROZEN);
        s.frozen.append(p);
    }
};

local UnfreezeViews = function() {
    local s = ::CATHEDRAL;
    if (s == null)
        return;
    foreach (p in s.frozen) {
        if (WARCRAFTIsValidEntity(p))
            NetProps.SetPropInt(p, "m_fFlags", NetProps.GetPropInt(p, "m_fFlags") & ~WARCRAFT_CONST.FL_FROZEN);
    }
    s.frozen = [];
    s.revealing = false;
};

// Last round may have ended mid-phase-2 with zombie items still blocked.
SetZombieItemsBlocked(false);

// -----------------------------------------------------------------------
// Khorne raid (level 1, before the defense): every RAID_INTERVAL seconds,
// RAID_PER_WAVE random zombies become Khorne (same freeze + khorne_template as
// in phase 1), up to RAID_MAX_ALIVE Khorne alive at once. Their HP is set to
// RAID_HP_BASE + RAID_HP_PER_CT per alive CT. It starts RAID_FIRST_DELAY after
// RAID_RELAY fires (Level_Case triggers it when Level_Counter is 1, every round)
// and stops when phase 1 (or endless mode) begins, where every zombie gets one.
// -----------------------------------------------------------------------

local RAID_RELAY          = "Relay_Level1";
local RAID_FIRST_DELAY    = 60.0;
local RAID_INTERVAL       = 60.0;
local RAID_PER_WAVE       = 2;
local RAID_MAX_ALIVE      = 10;
local RAID_HP_BASE        = 3000;
local RAID_HP_PER_CT      = 250;
local RAID_GIVE_PENDING   = 5.0;   // a just-chosen zombie counts as Khorne this long (item still spawning)

// Recreated every round (main.nut runs again), which also cancels last round's timer.
::KHORNE_RAID <- { token = 0, active = false, pending = {} };

local IsKhorne = function(p) {
    return ::WARCRAFTGetEnemyLogo(p) != null; // the Khorne item registers its logo for the holder
};

local RaidWave = function() {
    local r = ::KHORNE_RAID;
    local now = Time();

    // Forget chosen zombies whose item should have spawned by now.
    local done = [];
    foreach (idx, at in r.pending) {
        if (now - at >= RAID_GIVE_PENDING)
            done.append(idx);
    }
    foreach (idx in done)
        delete r.pending[idx];

    local khornes = r.pending.len();
    local candidates = [];
    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.TERRORIST || (p.GetEntityIndex() in r.pending))
            continue;
        if (IsKhorne(p))
            khornes++;
        else
            candidates.append(p);
    }

    local slots = WARCRAFTMinValue(RAID_PER_WAVE, RAID_MAX_ALIVE - khornes);
    local chosen = [];
    while (slots > 0 && candidates.len() > 0) {
        local p = candidates.remove(RandomInt(0, candidates.len() - 1));
        chosen.append(p);
        slots--;
    }
    if (chosen.len() == 0)
        return;

    local hp = RAID_HP_BASE + RAID_HP_PER_CT * WARCRAFTCountAliveCTPlayers();
    local names = "";
    foreach (p in chosen) {
        r.pending[p.GetEntityIndex()] <- now;
        GiveKhorne(p);
        p.SetMaxHealth(hp);
        p.SetHealth(hp);
        ClientPrint(p, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x07CC2222[Khorne] \x07FFFFFFThe Blood God has chosen you! Slay the humans with your Khorne abilities.");
        ClientPrint(p, WARCRAFT_CONST.HUD_PRINTCENTER, "Khorne has chosen you!");
        local name = "A zombie";
        try { name = NetProps.GetPropString(p, "m_szNetname"); } catch (e) {}
        names += (names == "" ? "" : " and ") + name;
    }
    ClientPrint(null, WARCRAFT_CONST.HUD_PRINTTALK,
        "\x07CC2222[Khorne] \x07FFFFFF" + names + (chosen.len() > 1 ? " have" : " has") + " been chosen by the Blood God!");
};

::KhorneRaidTick <- function(token) {
    local r = ::KHORNE_RAID;
    if (token != r.token || !r.active)
        return;
    // The defense gives every zombie a Khorne item from phase 1 on.
    if (::CATHEDRAL != null && ::CATHEDRAL.phase >= 1) {
        r.active = false;
        return;
    }
    RaidWave();
    EntFireByHandle(::CATHEDRAL_HOST, "RunScriptCode", "::KhorneRaidTick(" + token + ")", RAID_INTERVAL, null, null);
};

::KhorneRaidStart <- function() {
    local r = ::KHORNE_RAID;
    if (r.active)
        return;
    r.active = true;
    r.token++;
    EntFireByHandle(::CATHEDRAL_HOST, "RunScriptCode", "::KhorneRaidTick(" + r.token + ")", RAID_FIRST_DELAY, null, null);
};

::KhorneRaidStop <- function() {
    ::KHORNE_RAID.active = false;
    ::KHORNE_RAID.token++;
};

// Hooks RAID_RELAY's OnTrigger. Done on the next frame so every map entity of
// the new round exists; the map's level check fires it a little later.
::KhorneRaidHookRelay <- function() {
    local relay = Entities.FindByName(null, RAID_RELAY);
    if (!WARCRAFTIsValidEntity(relay)) {
        printl("[Khorne raid] '" + RAID_RELAY + "' not found, the raid won't start.");
        return;
    }
    relay.ValidateScriptScope();
    relay.GetScriptScope().KhorneRaidOnLevel1 <- function() { ::KhorneRaidStart(); };
    relay.ConnectOutput("OnTrigger", "KhorneRaidOnLevel1");
};
EntFireByHandle(::CATHEDRAL_HOST, "RunScriptCode", "::KhorneRaidHookRelay()", 0.0, null, null);

// -----------------------------------------------------------------------
// HUD (one game_text shown to everyone)
// -----------------------------------------------------------------------

local BuildHudText = function() {
    local s = ::CATHEDRAL;
    local text = s.phase == 3 ? "[Endless Defense]\n" : "[Defend the Cathedral]\n";

    if (s.ended) {
        if (s.phase == 3)
            text += " The cathedral has fallen at wave " + s.wave + "!";
        else
            text += s.result == "ct" ? " The cathedral holds! The Emperor protects!" : " The cathedral has fallen!";
        return text;
    }

    if (s.phase == 3) {
        if (s.wave == 0 || !s.waveActive) {
            local next = (s.nextWaveAt - Time() + 0.99).tointeger();
            text += " - Wave " + (s.wave + 1) + " in " + WARCRAFTMaxValue(0, next) + "s\n";
        } else {
            local left = s.alive.len();
            foreach (_lane, data in s.lanes)
                left += data.queue.len();
            text += " - Wave " + s.wave + "   Enemies left: " + left + "\n";
            if (s.swarm.len() + s.swarmQueue > 0)
                text += " - Drone swarm: " + (s.swarm.len() + s.swarmQueue) + " left\n";
        }
        text += " - Enemies through: " + s.leaks + "/" + ENDLESS_LEAK_LIMIT + "\n";
        text += " - Enemies slain: " + s.stats.kills;
        return text;
    }

    if (s.phase <= 1) {
        text += " - Hold the cathedral entrance\n";
        text += " - Enemies through: " + s.leaks + "/" + LEAK_LIMIT;
        if (s.phase == 1) {
            if (s.phase1Done)
                text += "\n - All waves repelled!";
            else
                text += "\n - Wave " + WARCRAFTMaxValue(1, s.wave) + "/" + WAVES + "   Enemies left: " + s.alive.len();
        }
        return text;
    }

    text += " - Slay the Bloodthirster before it breaks the door\n";
    local hpText = "arriving...";
    if (WARCRAFTIsValidEntity(s.boss)) {
        try {
            // null while the boss is still being staged: full health.
            local info = s.boss.GetScriptScope().GetHealthInfo();
            hpText = info == null ? "100%"
                : ((info.current.tofloat() / s.bossMaxHp.tofloat()) * 100.0 + 0.99).tointeger().tostring() + "%";
        } catch (e) {}
    }
    text += " - Bloodthirster: " + hpText + "\n";
    if (s.bossAtDoor)
        text += " - Door breaking: " + (DOOR_BREAK_TIME - s.doorTime + 0.99).tointeger().tostring() + "s left";
    else
        text += " - Door: holding";
    return text;
};

local RefreshHud = function(force) {
    local s = ::CATHEDRAL;
    if (s == null)
        return;
    if (!WARCRAFTIsValidEntity(s.hud)) {
        s.hud = Entities.CreateByClassname("game_text");
        if (!WARCRAFTIsValidEntity(s.hud))
            return;
        s.hud.KeyValueFromString("targetname", "cathedral_hud");
        s.hud.KeyValueFromFloat("x", HUD_X);
        s.hud.KeyValueFromFloat("y", HUD_Y);
        s.hud.KeyValueFromInt("channel", HUD_CHANNEL);
        s.hud.KeyValueFromInt("effect", 0);
        s.hud.KeyValueFromString("color", "255 220 120");
        s.hud.KeyValueFromString("color2", "255 220 120");
        s.hud.KeyValueFromFloat("fadein", 0.0);
        s.hud.KeyValueFromFloat("fadeout", 0.0);
        s.hud.KeyValueFromFloat("holdtime", HUD_HOLD_TIME);
        s.hud.KeyValueFromInt("spawnflags", 1); // all players
        s.hud.DispatchSpawn();
    }

    // Resending unchanged text makes the client flicker, so only send on change
    // (or shortly before the message would expire).
    local text = BuildHudText();
    local now = Time();
    if (!force && text == s.lastHudText && now - s.lastHudSend < HUD_KEEPALIVE)
        return;
    s.lastHudText = text;
    s.lastHudSend = now;
    s.hud.KeyValueFromString("message", text);
    s.hud.AcceptInput("Display", "", null, null);
};

// -----------------------------------------------------------------------
// Ending
// -----------------------------------------------------------------------

local KillTeam = function(team) {
    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (p.IsAlive() && p.GetTeam() == team)
            ::HurtPlayer(p, true);
    }
};

// The endless run's statistics: at most 7 chat lines, so it stays readable in
// the default chat box (which shows about 8 lines before scrolling).
local PrintEndlessSummary = function(reason) {
    local s = ::CATHEDRAL;
    local Say = function(text) { ClientPrint(null, WARCRAFT_CONST.HUD_PRINTTALK, text); };
    local gold = "\x07FFD700", white = "\x07FFFFFF", grey = "\x07AAAAAA";

    local secs = WARCRAFTMaxValue(0, (Time() - s.startTime).tointeger());
    local record = s.wave > ::CATHEDRAL_ENDLESS_BEST;
    if (record)
        ::CATHEDRAL_ENDLESS_BEST = s.wave;
    local best = record ? "\x0700FF00NEW RECORD!" : white + "wave " + ::CATHEDRAL_ENDLESS_BEST;

    Say("\x07FF4444[Endless Defense] " + white + reason);
    Say(gold + "Reached wave " + white + s.wave + gold + "  |  Time survived " + white
        + format("%d:%02d", secs / 60, secs % 60) + gold + "  |  Best " + best);
    Say(gold + "Enemies slain " + white + s.stats.kills + grey + " (" + s.stats.droneKills + " drones)"
        + gold + "  |  Got through " + white + s.leaks + grey + " (" + s.stats.zombieBreaks + " zombies)");

    local slayers = [];
    foreach (entry in s.stats.byPlayer)
        slayers.append(entry);
    slayers.sort(function(a, b) { return b.kills <=> a.kills; });
    if (slayers.len() == 0) {
        Say(gold + "Top slayers " + grey + "- nobody slew a single enemy...");
        return;
    }
    Say(gold + "Top slayers:");
    // The line must start with a colour code: the chat only parses \x07 colours
    // when the message begins with a control character (a leading space breaks it).
    local medals = ["\x07FFD700#1 ", "\x07C0C0C0#2 ", "\x07CD7F32#3 "];
    for (local i = 0; i < slayers.len() && i < medals.len(); i++)
        Say(white + "  " + medals[i] + white + slayers[i].name + grey + " - " + slayers[i].kills + " kills");
};

local EndDefense = function(ctWon, message) {
    local s = ::CATHEDRAL;
    if (s == null || s.ended)
        return;
    s.ended = true;
    s.result = ctWon ? "ct" : "t";
    s.token++;
    UnfreezeViews();
    SetZombieItemsBlocked(false);

    if (s.phase == 3) {
        PrintEndlessSummary(message);
    } else {
        Announce(message);
        ClientPrint(null, WARCRAFT_CONST.HUD_PRINTTALK, ctWon
            ? "\x0799CCFF[Victory] \x07FFFFFFThe Humans have won! The cathedral of the Imperium stands!"
            : "\x07FF4444[Defeat] \x07FFFFFFThe Zombies have won! The cathedral has fallen to the enemy!");
    }
    ClientPrint(null, WARCRAFT_CONST.HUD_PRINTCENTER, message);
    PlayGlobalSound(ctWon ? WARCRAFT_CONST.SOUND_VICTORY_HUMANS : WARCRAFT_CONST.SOUND_VICTORY_ZOMBIES);
    RefreshHud(true);

    // Slaying the Bloodthirster unlocks the next level (Relay_Level2 starts
    // endless mode next round). Level_Counter survives round restarts and is
    // clamped to its max, so winning again on the last level changes nothing.
    if (ctWon) {
        local counter = Entities.FindByName(null, LEVEL_COUNTER_NAME);
        if (WARCRAFTIsValidEntity(counter))
            counter.AcceptInput("Add", "1", null, null);
        else
            printl("[Cathedral] math_counter '" + LEVEL_COUNTER_NAME + "' not found, the level stays the same.");
    }

    // The map decides what a win means; without relays the losing team is killed off.
    // The zombies may legitimately be wiped now, so the last-zombie guard steps aside.
    if (ctWon && ("WARCRAFTAllowZombieWipe" in getroottable()))
        ::WARCRAFTAllowZombieWipe();
    if (!FireRelay(ctWon ? "cathedral_ct_win" : "cathedral_t_win"))
        KillTeam(ctWon ? WARCRAFT_TEAM.TERRORIST : WARCRAFT_TEAM.CT);
};

// -----------------------------------------------------------------------
// Phase 1 — waves
// -----------------------------------------------------------------------

local StartWave = function() {
    local s = ::CATHEDRAL;
    s.wave++;
    s.waveSpawning = true;
    local size = WAVE_BASE_SIZE + (s.wave - 1) * WAVE_SIZE_GROWTH;
    foreach (lane, data in s.lanes) {
        data.queue = [];
        local types = LANE_TYPES[lane];
        for (local i = 0; i < size; i++)
            data.queue.append(types[RandomInt(0, types.len() - 1)]);
        data.nextSpawnAt = Time() + RandomFloat(0.0, SPAWN_INTERVAL);
    }
    Announce("Wave " + s.wave + "/" + WAVES + " is coming! Hold the entrance!");
};

// HP as an integer. There's no gameplay cap; this only stops values beyond what
// a Squirrel integer can hold (~2.1 billion) from wrapping around to negative HP.
local SafeHp = function(hp) {
    return WARCRAFTMinValue(hp.tofloat(), 2000000000.0).tointeger();
};

// hpMult / speedMult: endless mode's per-wave scaling (1 = normal).
local SpawnLaneNpc = function(lane, typeKey, hpMult = 1.0, speedMult = 1.0) {
    local s = ::CATHEDRAL;
    local data = s.lanes[lane];
    local t = NPC_TYPES[typeKey];
    local pos = t.flying ? SkyAbove(data.spawnPos) : GroundBelow(data.spawnPos);
    local cfg = {
        name = t.name, nodes = data.nodes, speed = t.speed * speedMult,
        health = SafeHp((t.baseHp + t.perCt * WARCRAFTCountAliveCTPlayers()) * hpMult),
        moveAnim = t.anim, idleAnim = t.anim, deathAnim = ("deathAnim" in t) ? t.deathAnim : "death", deadAnim = "dead",
        deathSound = t.deathSound, flying = t.flying, flyHeight = FLY_HEIGHT,
        isBoss = false, attackAnims = [], attackInterval = 1.0, attackSound = "", yawOffset = 0.0,
        spawnAnim = "", spawnRootTime = 0.0
    };
    local npc = SpawnPathNpc(t.model, pos, data.nodes, cfg);
    if (npc != null)
        s.alive[npc.GetEntityIndex()] <- npc;
};

local TickPhase1 = function(now) {
    local s = ::CATHEDRAL;

    // Forget NPCs that are gone.
    local stale = [];
    foreach (idx, npc in s.alive) {
        if (!WARCRAFTIsValidEntity(npc))
            stale.append(idx);
    }
    foreach (idx in stale)
        delete s.alive[idx];

    if (s.phase1Done)
        return;

    if (s.waveSpawning) {
        local anyLeft = false;
        foreach (lane, data in s.lanes) {
            if (data.queue.len() == 0)
                continue;
            anyLeft = true;
            if (now >= data.nextSpawnAt) {
                data.nextSpawnAt = now + SPAWN_INTERVAL;
                SpawnLaneNpc(lane, data.queue.remove(0));
            }
        }
        if (!anyLeft) {
            s.waveSpawning = false;
            s.nextWaveAt = now + WAVE_BREAK;
        }
        return;
    }

    if (s.wave < WAVES) {
        if (now >= s.nextWaveAt)
            StartWave();
        return;
    }

    // Last wave fully spawned: done once every NPC is dead or through.
    if (s.alive.len() == 0) {
        s.phase1Done = true;
        Announce("All waves repelled! Something terrible approaches...");
        FireRelay("cathedral_phase1_done");
        if (PHASE2_AUTO_DELAY >= 0.0)
            EntFireByHandle(::CATHEDRAL_HOST, "RunScriptCode", "CathedralPhase2Start()", PHASE2_AUTO_DELAY, null, null);
    }
};

// -----------------------------------------------------------------------
// Endless mode (phase 3) — unlimited waves, drone swarms every SWARM_EVERY
// -----------------------------------------------------------------------

// A swarm route point high in the air: SWARM_AIR_HEIGHT above the ground under
// the node (below any ceiling / the skybox), whatever height the node itself is
// placed at, so the swarm flies over walls and big props.
local AirPoint = function(pos) {
    local down = { start = pos + Vector(0, 0, 8), end = pos - Vector(0, 0, 8192), mask = 16513 };
    TraceLineEx(down);
    local ground = down.hit ? down.endpos : pos;
    local up = { start = ground + Vector(0, 0, 16), end = ground + Vector(0, 0, SWARM_AIR_HEIGHT), mask = 16513 };
    TraceLineEx(up);
    return up.hit ? Vector(pos.x, pos.y, WARCRAFTMaxValue(ground.z + 16.0, up.endpos.z - 64.0))
                  : ground + Vector(0, 0, SWARM_AIR_HEIGHT);
};

// A point up to SWARM_SPREAD away from `pos`, so a swarm doesn't spawn or fly
// inside itself; pulled back in front of any wall between the two.
local Scatter = function(pos) {
    local yaw = RandomFloat(0.0, 2.0 * PI);
    local dist = RandomFloat(0.0, SWARM_SPREAD);
    local spot = pos + Vector(cos(yaw) * dist, sin(yaw) * dist, RandomFloat(-48.0, 48.0));
    local trace = { start = pos, end = spot, mask = 16513 };
    TraceLineEx(trace);
    if (trace.hit) {
        local back = trace.endpos - pos;
        local len = back.Length();
        spot = len > 48.0 ? pos + back * ((len - 48.0) / len) : pos;
    }
    return spot;
};

// One swarm drone: a normal Gun Drone with more (fixed) HP and a slower think,
// spawning near cathedral_drone_path_1 and flying through _2 (, _3, ...) before
// it starts hunting around the last one.
local SpawnSwarmDrone = function() {
    local s = ::CATHEDRAL;
    local pos = Scatter(s.swarmStart);
    local npc = Entities.CreateByClassname("prop_dynamic_override");
    if (!WARCRAFTIsValidEntity(npc))
        return;
    local name = "cathedral_drone_" + UniqueString();
    npc.KeyValueFromString("targetname", name);
    npc.KeyValueFromString("model", WARCRAFT_CONST.MODEL_NPC_DRONE);
    npc.KeyValueFromString("DefaultAnim", "hover");
    npc.KeyValueFromInt("solid", 2);
    npc.KeyValueFromInt("DisableBoneFollowers", 1);
    npc.KeyValueFromInt("disablereceiveshadows", 1);
    npc.KeyValueFromInt("disableshadows", 1);
    npc.KeyValueFromInt("health", ::WARCRAFT_NPC_PLACEHOLDER_HEALTH);
    npc.DispatchSpawn();
    NetProps.SetPropInt(npc, "m_CollisionGroup", 2);
    npc.SetHealth(100000);

    npc.AcceptInput("RunScriptFile", DRONE_SCRIPT, null, null);
    local scope = npc.GetScriptScope();
    if (scope == null || !("SetArrival" in scope)) {
        printl("[Cathedral] Could not load " + DRONE_SCRIPT);
        npc.AcceptInput("Kill", "", null, null);
        return;
    }

    local hp = SafeHp((SWARM_HP_BASE + SWARM_HP_PER_CT * WARCRAFTCountAliveCTPlayers()) * s.hpMult);
    local damage = (SWARM_DAMAGE_BASE * pow(SWARM_DAMAGE_GROWTH, s.wave - 1) + 0.5).tointeger();
    local arrival = [];
    foreach (point in s.swarmRoute)
        arrival.append(Scatter(point));
    local d = arrival[0] - pos;
    WARCRAFTStageNpc(npc, pos, QAngle(0, atan2(d.y, d.x) * 180.0 / PI, 0), function(activated) {
        local sc = activated.GetScriptScope();
        sc.SetNpcName("Swarm Drone");
        sc.SetMarkerName(name + "_logo");
        sc.SetFixedHealth(hp);
        sc.SetShootDamage(damage);
        sc.SetRangeMultiplier(SWARM_RANGE_MULT);
        sc.SetThinkInterval(SWARM_THINK);
        sc.SetArrival(arrival);
        sc.Start();
    });
    // Logo kept above it by the drone's think; the drone kills it (marker name) on death.
    WARCRAFTCreateEnemyLogo(npc, WARCRAFTEnemyLogoHeight(npc), name + "_logo", true);
    s.swarm[npc.GetEntityIndex()] <- npc;
};

local StartEndlessWave = function(now) {
    local s = ::CATHEDRAL;
    s.wave++;
    local n = s.wave - 1;
    s.hpMult = ENDLESS_HP_START * pow(ENDLESS_HP_GROWTH, n);
    s.speedMult = WARCRAFTMinValue(ENDLESS_SPEED_MAX, 1.0 + ENDLESS_SPEED_GROWTH * n);
    s.spawnInterval = WARCRAFTMaxValue(ENDLESS_SPAWN_MIN, ENDLESS_SPAWN_INTERVAL * pow(ENDLESS_SPAWN_SHRINK, n));

    // Split the wave over the lanes.
    local total = (ENDLESS_BASE_COUNT * pow(ENDLESS_COUNT_GROWTH, n) + 0.5).tointeger();
    local laneCount = WARCRAFTMaxValue(1, s.lanes.len());
    local perLane = (total + laneCount - 1) / laneCount;
    foreach (lane, data in s.lanes) {
        data.queue = [];
        local types = LANE_TYPES[lane];
        for (local i = 0; i < perLane; i++)
            data.queue.append(types[RandomInt(0, types.len() - 1)]);
        data.nextSpawnAt = now + RandomFloat(0.0, s.spawnInterval);
    }
    s.waveSpawning = true;
    s.waveActive = true;

    Announce("Wave " + s.wave + "! " + (perLane * laneCount) + " enemies are coming (HP x"
        + format("%.1f", s.hpMult) + ")!");

    // Drone swarm: 3, 6, 10 (SWARM_MAX), 10, ...
    if (s.wave % SWARM_EVERY == 0 && s.swarmStart != null) {
        local k = s.wave / SWARM_EVERY;
        s.swarmQueue = WARCRAFTMinValue(SWARM_MAX, (SWARM_BASE_COUNT * pow(2, k - 1)).tointeger());
        Announce("\x07FF4444A swarm of " + s.swarmQueue + " Tau gun drones is approaching!");
    }
    RefreshHud(true);
};

local TickEndless = function(now) {
    local s = ::CATHEDRAL;

    // Forget NPCs and drones that are gone (killed, through, or removed).
    local stale = [];
    foreach (idx, npc in s.alive) {
        if (!WARCRAFTIsValidEntity(npc))
            stale.append(idx);
    }
    foreach (idx in stale)
        delete s.alive[idx];
    stale = [];
    foreach (idx, drone in s.swarm) {
        local dead = !WARCRAFTIsValidEntity(drone);
        if (!dead) {
            try { dead = drone.GetScriptScope().IsNpcDead(); } catch (e) {}
        }
        if (dead)
            stale.append(idx);
    }
    foreach (idx in stale)
        delete s.swarm[idx];

    // The humans can't win: the run also ends once every human is dead.
    if (WARCRAFTCountAliveCTPlayers() > 0) {
        s.hadCts = true;
    } else if (s.hadCts) {
        EndDefense(false, "Every defender has fallen!");
        return;
    }

    if (s.waveSpawning) {
        local anyLeft = false;
        foreach (lane, data in s.lanes) {
            if (data.queue.len() == 0)
                continue;
            anyLeft = true;
            // At most ENDLESS_MAX_ALIVE walk at once; the rest wait their turn.
            if (now >= data.nextSpawnAt && s.alive.len() < ENDLESS_MAX_ALIVE) {
                data.nextSpawnAt = now + s.spawnInterval;
                SpawnLaneNpc(lane, data.queue.remove(0), s.hpMult, s.speedMult);
            }
        }
        for (local i = 0; i < SWARM_SPAWN_PER_TICK && s.swarmQueue > 0; i++) {
            s.swarmQueue--;
            SpawnSwarmDrone();
        }
        if (!anyLeft && s.swarmQueue == 0)
            s.waveSpawning = false;
        return;
    }

    if (s.waveActive) {
        // Cleared once every NPC and drone of the wave is dead or through.
        if (s.alive.len() == 0 && s.swarm.len() == 0) {
            s.waveActive = false;
            s.nextWaveAt = now + ENDLESS_WAVE_BREAK;
            Announce("Wave " + s.wave + " survived! The next one comes in " + ENDLESS_WAVE_BREAK.tointeger() + " seconds...");
        }
        return;
    }

    if (now >= s.nextWaveAt)
        StartEndlessWave(now);
};

// Credits a kill to the CT who dealt the last damage (endless statistics).
local CreditKill = function(attacker, isDrone) {
    local s = ::CATHEDRAL;
    s.stats.kills++;
    if (isDrone)
        s.stats.droneKills++;
    if (!WARCRAFTIsValidEntity(attacker) || !attacker.IsPlayer())
        return;
    local idx = attacker.GetEntityIndex();
    if (!(idx in s.stats.byPlayer)) {
        local name = "Unknown";
        try { name = NetProps.GetPropString(attacker, "m_szNetname"); } catch (e) {}
        s.stats.byPlayer[idx] <- { name = name, kills = 0 };
    }
    s.stats.byPlayer[idx].kills++;
};

// -----------------------------------------------------------------------
// Phase 2 — the Bloodthirster
// -----------------------------------------------------------------------

local DestroyDoor = function() {
    local door = Entities.FindByName(null, "cathedral_door");
    local pos = WARCRAFTIsValidEntity(door) ? door.GetCenter() : ::CATHEDRAL.boss.GetOrigin();
    foreach (fx in [WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_G, WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_H, WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_J])
        DispatchParticleEffect(fx, pos, Vector(0, 0, 0));
    EmitSoundEx({ sound_name = WARCRAFT_CONST.SOUND_CATHEDRAL_DOOR_EXPLOSION, origin = pos, sound_level = 110, volume = 1.0 });
    ScreenShake(pos, 16.0, 30.0, 1.5, 3000.0, 0, true);
    for (local d = null; d = Entities.FindByName(d, "cathedral_door"); ) {
        d.AcceptInput("Break", "", null, null);
        EntFireByHandle(d, "Kill", "", 0.1, null, null);
    }
};

// Plays the Bloodthirster's 75% / 50% / 25% HP lines (each once, map-wide).
local BOSS_HP_LINES = [
    { pct = 75.0, sound = WARCRAFT_CONST.SOUND_BLOODTHIRSTER_HP75 },
    { pct = 50.0, sound = WARCRAFT_CONST.SOUND_BLOODTHIRSTER_HP50 },
    { pct = 25.0, sound = WARCRAFT_CONST.SOUND_BLOODTHIRSTER_HP25 }
];

local CheckBossHpLines = function() {
    local s = ::CATHEDRAL;
    if (s.bossHpLines >= BOSS_HP_LINES.len())
        return;
    local info = null;
    try { info = s.boss.GetScriptScope().GetHealthInfo(); } catch (e) {}
    if (info == null || info.current <= 0)
        return;
    local pct = info.current.tofloat() / s.bossMaxHp.tofloat() * 100.0;
    // Only the deepest threshold crossed plays, so a big burst doesn't stack lines.
    local line = null;
    while (s.bossHpLines < BOSS_HP_LINES.len() && pct <= BOSS_HP_LINES[s.bossHpLines].pct) {
        line = BOSS_HP_LINES[s.bossHpLines];
        s.bossHpLines++;
    }
    if (line != null)
        PlayGlobalSound(line.sound);
};

local TickPhase2 = function(now) {
    local s = ::CATHEDRAL;
    if (WARCRAFTIsValidEntity(s.boss))
        CheckBossHpLines();
    if (!s.bossAtDoor || !WARCRAFTIsValidEntity(s.boss))
        return;
    local stunned = false;
    try { stunned = s.boss.GetScriptScope().IsStunned(); } catch (e) {}
    if (!stunned)
        s.doorTime += TICK_INTERVAL;
    if (s.doorTime >= DOOR_BREAK_TIME) {
        DestroyDoor();
        // The door is gone: the Bloodthirster stops attacking and just stands there.
        try { s.boss.GetScriptScope().StopAttacking(); } catch (e) {}
        EndDefense(false, "The Bloodthirster has broken into the cathedral!");
    }
};

// -----------------------------------------------------------------------
// Callbacks from path NPCs
// -----------------------------------------------------------------------

// One enemy got through (an NPC at the end of its lane or a T in the cathedral).
local AddLeak = function() {
    local s = ::CATHEDRAL;
    s.leaks++;
    RefreshHud(true);
    if (s.leaks >= (s.phase == 3 ? ENDLESS_LEAK_LIMIT : LEAK_LIMIT))
        EndDefense(false, "The enemy has overrun the cathedral entrance!");
};

::CathedralNpcLeaked <- function(npc) {
    local s = ::CATHEDRAL;
    if (s == null || s.ended)
        return;
    local idx = npc.GetEntityIndex();
    if (idx in s.alive)
        delete s.alive[idx];
    // Only the wave phases (1 and endless) count enemies through; in phase 2 only
    // the Bloodthirster at the door can win it for the Zombies.
    if (s.phase != 1 && s.phase != 3)
        return;
    AddLeak();
};

// Map call from the trigger inside the cathedral (activator = the player):
// RunScriptCode on main_script -> CathedralZombieEntered()
// During phase 1 and endless mode a T counts as one enemy through and is sent
// back out, so the same zombie can't raise the counter again by standing in the
// trigger. In phase 2 (or after the defense ended) it does nothing.
::CathedralZombieEntered <- function() {
    local s = ::CATHEDRAL;
    local p = activator;
    if (s == null || s.ended || (s.phase != 1 && s.phase != 3))
        return;
    if (!WARCRAFTIsAlivePlayer(p) || p.GetTeam() != WARCRAFT_TEAM.TERRORIST)
        return;

    local name = "A zombie";
    try { name = NetProps.GetPropString(p, "m_szNetname"); } catch (e) {}
    Announce("\x07FF4444" + name + " \x07FFFFFFbroke into the cathedral!");
    s.stats.zombieBreaks++;
    AddLeak();
    if (s.ended)
        return;

    local back = Entities.FindByName(null, "cathedral_zombie_return");
    if (WARCRAFTIsValidEntity(back)) {
        p.SetAbsOrigin(back.GetOrigin());
        p.SetAbsVelocity(Vector(0, 0, 0));
    } else {
        ::HurtPlayer(p, true);
    }
};

::CathedralNpcKilled <- function(npc) {
    local s = ::CATHEDRAL;
    if (s == null || s.ended)
        return;
    local idx = npc.GetEntityIndex();
    if (idx in s.alive)
        delete s.alive[idx];
    if (s.phase == 3) {
        local attacker = null;
        try { attacker = npc.GetScriptScope().GetLastAttacker(); } catch (e) {}
        CreditKill(attacker, false);
    }
    if (s.phase == 2 && npc == s.boss) {
        // Death line now, its defeat line ("lose") right after.
        PlayGlobalSound(WARCRAFT_CONST.SOUND_BLOODTHIRSTER_DEATH);
        EntFireByHandle(::CATHEDRAL_HOST, "RunScriptCode",
            "::CathedralPlayGlobalSound(::WARCRAFT_CONST.SOUND_BLOODTHIRSTER_LOSE)", BOSS_LOSE_LINE_DELAY, null, null);
        EndDefense(true, "The Bloodthirster has been slain! The cathedral holds!");
    }
};

// Called by every drone on death (npcs/drone.nut); only swarm drones count.
::CathedralDroneKilled <- function(drone, attacker) {
    local s = ::CATHEDRAL;
    if (s == null || s.ended || s.phase != 3)
        return;
    local idx = drone.GetEntityIndex();
    if (!(idx in s.swarm) || s.swarm[idx] != drone)
        return;
    delete s.swarm[idx];
    CreditKill(attacker, true);
};

::CathedralBossAtDoor <- function(npc) {
    local s = ::CATHEDRAL;
    if (s == null || s.ended)
        return;
    s.bossAtDoor = true;
    Announce("The Bloodthirster is breaking down the door! Kill it!");
    RefreshHud(true);
};

// -----------------------------------------------------------------------
// Tick
// -----------------------------------------------------------------------

::CathedralTick <- function(token) {
    local s = ::CATHEDRAL;
    if (s == null || token != s.token || s.ended)
        return;
    local now = Time();
    if (BLOCK_T_WEAPONS && s.phase >= 1)
        BlockTWeapons(now);
    if (GIVE_KHORNE && s.phase >= 1)
        TickZombies(now);
    if (s.phase == 1)
        TickPhase1(now);
    else if (s.phase == 2)
        TickPhase2(now);
    else if (s.phase == 3)
        TickEndless(now);
    if (!s.ended)
        RefreshHud(false);
    if (!s.ended && token == s.token)
        EntFireByHandle(::CATHEDRAL_HOST, "RunScriptCode", "::CathedralTick(" + token + ")", TICK_INTERVAL, null, null);
};

local StartTicking = function() {
    local s = ::CATHEDRAL;
    s.token++;
    ::CathedralTick(s.token);
};

// -----------------------------------------------------------------------
// Map API (RunScriptCode on main_script, no parameters)
// -----------------------------------------------------------------------

::CathedralQuestStart <- function() {
    if (::CATHEDRAL == null || ::CATHEDRAL.ended)
        ::CATHEDRAL = NewState();
    PlayGlobalSound(WARCRAFT_CONST.SOUND_QUEST_START);
    RefreshHud(true);
};

// Fresh state for a wave phase (keeps the HUD entity from an earlier quest
// start) with the lanes found in the map.
local NewWaveState = function(phase) {
    local hud = ::CATHEDRAL != null ? ::CATHEDRAL.hud : null;
    ::CATHEDRAL = NewState();
    local s = ::CATHEDRAL;
    s.hud = hud;
    s.phase = phase;

    foreach (lane in LANES) {
        local nodes = FindNodes("cathedral_" + lane + "_path");
        if (nodes.len() == 0) {
            printl("[Cathedral] Lane '" + lane + "' has no path nodes (cathedral_" + lane + "_path_1...), skipping it.");
            continue;
        }
        local spawn = Entities.FindByName(null, "cathedral_" + lane + "_spawn");
        s.lanes[lane] <- {
            nodes       = nodes,
            spawnPos    = WARCRAFTIsValidEntity(spawn) ? spawn.GetOrigin() : nodes[0].GetOrigin(),
            queue       = [],
            nextSpawnAt = 0.0
        };
    }
    return s;
};

::CathedralPhase1Start <- function() {
    ::KhorneRaidStop(); // from here on every zombie gets a Khorne item
    local s = NewWaveState(1);
    s.nextWaveAt = Time() + FIRST_WAVE_DELAY;
    Announce("Defend the entrance of the cathedral! Don't let " + LEAK_LIMIT + " enemies through!");
    PlayGlobalSound(WARCRAFT_CONST.SOUND_PHASE1_START);
    // Force Commander -> Space Marines -> chant loop (music system in main.nut).
    if ("WARCRAFTMusicDefense" in getroottable())
        ::WARCRAFTMusicDefense();
    StartTicking();
    RefreshHud(true);
};

// Endless mode: unlimited waves until the humans are overrun (see the top).
// Map call: RunScriptCode on main_script -> CathedralEndlessStart()
::CathedralEndlessStart <- function() {
    ::KhorneRaidStop(); // from here on every zombie gets a Khorne item
    local s = NewWaveState(3);
    SetZombieItemsBlocked(false); // in case it follows phase 2
    s.startTime = Time();
    s.nextWaveAt = Time() + ENDLESS_FIRST_WAVE_DELAY;

    local route = FindNodes("cathedral_drone_path");
    if (route.len() >= 2) {
        s.swarmStart = AirPoint(route[0].GetOrigin());
        for (local i = 1; i < route.len(); i++)
            s.swarmRoute.append(AirPoint(route[i].GetOrigin()));
    } else {
        printl("[Cathedral] Endless: cathedral_drone_path_1 / _2 not found, there will be no drone swarms.");
    }

    Announce("Endless defense! Hold the entrance against waves that never stop - don't let "
        + ENDLESS_LEAK_LIMIT + " enemies through!");
    PlayGlobalSound(WARCRAFT_CONST.SOUND_PHASE1_START);
    if ("WARCRAFTMusicDefense" in getroottable())
        ::WARCRAFTMusicDefense();
    StartTicking();
    RefreshHud(true);
};

::CathedralPhase2Start <- function() {
    if (::CATHEDRAL == null)
        ::CATHEDRAL = NewState();
    local s = ::CATHEDRAL;
    if (s.ended || s.phase == 2)
        return;
    s.phase = 2;
    SetZombieItemsBlocked(true);
    StartTicking();

    // Everyone looks at the boss's arrival spot, frozen, before it spawns.
    local view = Entities.FindByName(null, "cathedral_boss_view");
    if (WARCRAFTIsValidEntity(view) && BOSS_REVEAL_TIME > 0.0) {
        s.revealing = true;
        FreezeViewsOn(view.GetOrigin());
        Announce("Something is coming...");
        EntFireByHandle(::CATHEDRAL_HOST, "RunScriptCode", "::CathedralSpawnBoss()", BOSS_REVEAL_TIME, null, null);
    } else {
        ::CathedralSpawnBoss();
    }
    RefreshHud(true);
};

// Second half of phase 2: ends the reveal and spawns the Bloodthirster.
::CathedralSpawnBoss <- function() {
    local s = ::CATHEDRAL;
    UnfreezeViews();
    if (s == null || s.ended || s.phase != 2 || s.boss != null)
        return;

    local nodes = FindNodes("cathedral_boss_path");
    local spawn = Entities.FindByName(null, "cathedral_boss_spawn");
    if (nodes.len() == 0 && !WARCRAFTIsValidEntity(spawn)) {
        printl("[Cathedral] Phase 2: no cathedral_boss_spawn / cathedral_boss_path_1... found.");
        return;
    }
    local spawnPos = WARCRAFTIsValidEntity(spawn) ? spawn.GetOrigin() : nodes[0].GetOrigin();

    s.bossMaxHp = BOSS_HP_BASE + WARCRAFTCountAliveCTPlayers() * BOSS_HP_PER_CT;
    local cfg = {
        name = BOSS.name, nodes = nodes, speed = BOSS_SPEED, health = s.bossMaxHp,
        moveAnim = BOSS.moveAnim, idleAnim = BOSS.idleAnim, deathAnim = BOSS.deathAnim, deadAnim = BOSS.deadAnim,
        deathSound = BOSS.deathSound, flying = false, flyHeight = 0.0,
        isBoss = true, attackAnims = BOSS.attackAnims, attackInterval = BOSS.attackInterval,
        attackSound = BOSS.attackSound, yawOffset = 0.0,
        spawnAnim = BOSS.spawnAnim, spawnRootTime = BOSS.spawnRootTime
    };
    s.boss = SpawnPathNpc(BOSS.model, GroundBelow(spawnPos), nodes, cfg);
    if (s.boss == null)
        return;

    Announce("A Bloodthirster of Khorne has arrived! Stop it before it breaks the cathedral door!");
    PlayGlobalSound(WARCRAFT_CONST.SOUND_BLOODTHIRSTER_SPAWN);
    ScreenShake(spawnPos, 10.0, 20.0, 2.0, 4000.0, 0, true);
    RefreshHud(true);
};

::CathedralStop <- function() {
    if (::CATHEDRAL == null)
        return;
    ::CATHEDRAL.token++;
    ::CATHEDRAL.ended = true;
    UnfreezeViews();
    SetZombieItemsBlocked(false);
};
