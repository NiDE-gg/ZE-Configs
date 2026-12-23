// =============================================================================
// NPCs.nut - (round 41) the dungeon's creatures: the bestiary plan's wave 1 (the user: "Map feels kinda empty ... throughout
// the rooms / levels we would want to see NPC spawns as it is a dungeon game" - every dungeon room has some ("100%"), and
// "we do not want these NPCs to be a crazy strong ones we just need them to make the rooms feel alive but nothing that will
// ruin a whole round so we need to make sure to balance them nicely"). They hunt HUMANS ONLY: zombies walk past them and
// can't hurt them; they never infect anyone.
//
//   * WAKE: the first human into a room (Journey.nut RoomEnter) wakes its pack at its spawn spots (MapData rooms[id].npc,
//     the generator's - no entities in the map); how many grows a little with the humans alive, capped per room and in all
//   * THE ELEMENT of the room's stage (NpcCfg.elements): its skin, and what its hits / its death do (poison, frost, lava,
//     gold, hell); 1 in ~10 an ELITE (bigger, tougher, a glow, told in chat)
//   * HIT like a skeleton: every one is in DungeonCartoon.Summons (Summons.nut) - so every human attack, spell, arrow,
//     firebomb and turret that hits the necromancer's skeletons hits these too; walks with the skeletons' movement code
//   * FAIR: every hit is telegraphed - an attack animation and a glow / ring / line first
//   * GONE when nobody's been near for a while, and at the round's end
// The creatures (NpcTypes) - wave 1: Cave Bat, Blob Slime, Cave Spider, Bone Grunt, Bone Archer, Goblin Bomber, Ghoul, Imp.
// Models: models/dungeon_cartoon_models/npcs/npc_*.mdl (npc_export.py) - a skin per element (the slime: a model each).
// =============================================================================

DungeonCartoon.MobCfg <- {
    enabled     = true
    // (2026-10-18 - the user: "make the rooms also have a lot less NPCs ... reduce this a lot"): maxAlive 24 -> 14, maxPerRoom
    // 8 -> 4, packBase 3 -> 1, perHumans 6 -> 16, nest 8 + 1 per 4 humans up to 16 -> 4 + 1 per 10 up to 8
    maxAlive    = 14          // in the whole map at once (edicts: each is one model, an elite one glow more)
    maxPerRoom  = 4
    nest        = { first = 4, perHumans = 10, max = 8 }   // (round 46: a Spider Nest's swarm - only spiders; the generator gives it 16 spots)
    // (round 47) the room before each of the other secret bosses' lairs: its own swarm (as many as a Nest's), its own creatures
    preRooms    = { ossuary = [["grunt", 3], ["ghoul", 2], ["ghost", 2], ["archer", 1]], garden = [["banshee", 2], ["ghost", 2], ["golem", 1], ["gargoyle", 1]],
                    vents = [["worm", 2], ["imp", 3], ["hound", 1], ["slime", 1]], hoard = [["mimic", 3], ["goblin", 2], ["tgoblin", 1]],
                    armoury = [["knight", 3], ["gargoyle", 1], ["grunt", 2]] }
    packBase    = 1           // a room's pack: packBase + humans alive / perHumans
    perHumans   = 16
    hpPerHuman  = 0.025       // +2.5% health for every human alive past the first (round 42: was 3%; round 48 - the user: "way too much hp": was 5%)
    wake        = 1400.0      // it notices a human this close (and in sight)
    forget      = 2800.0      // ...and gives up on one this far
    idleGone    = 15.0        // nobody within forget this long: it's gone
    lookEvery   = 0.4         // (round 42) how often one without a target looks round (traces - the perf warning)
    seenEvery   = 1.0         // ...and checks anyone's still near
    idleThink   = 0.15        // its think with nobody to chase
    eliteChance = 0.10
    elite       = { hp = 2.0, scale = 1.3, damage = 1.3 }
    spawnStagger = 0.25       // between each of a pack appearing
    // the element of each stage (the room's own stage - the Marathon's rooms keep theirs)
    elements    = { ["1"] = "poison", ["2"] = "frost", ["3"] = "lava", ["4"] = "gold", ["5"] = "hell" }
    skins       = { poison = 0, frost = 1, lava = 2, gold = 3, hell = 4 }
    elColor     = { poison = "120 255 60", frost = "120 210 255", lava = "255 130 30", gold = "255 215 80", hell = "255 50 30" }
    elName      = { poison = "Plague", frost = "Frostbound", lava = "Cinder", gold = "Gilded", hell = "Hellborn" }
    // which creatures live where (weights)
    pools = {
        ["1"] = [["grunt", 3], ["archer", 2], ["bat", 3], ["slime", 3], ["spider", 2], ["ghoul", 1], ["mimic", 1], ["ghost", 2], ["acolyte", 1],
                 ["shroom", 2], ["rat", 2], ["banshee", 1], ["cube", 1]],
        ["2"] = [["grunt", 3], ["archer", 2], ["bat", 3], ["slime", 3], ["ghoul", 1], ["ghost", 2], ["acolyte", 1], ["gargoyle", 1], ["golem", 1],
                 ["banshee", 1], ["knight", 1]],
        ["3"] = [["slime", 3], ["spider", 2], ["imp", 2], ["goblin", 2], ["bat", 2], ["ghoul", 1], ["gargoyle", 1], ["golem", 1], ["shroom", 1],
                 ["rat", 2], ["worm", 1], ["cube", 1]],
        ["4"] = [["grunt", 3], ["archer", 2], ["goblin", 2], ["slime", 2], ["spider", 2], ["mimic", 2], ["golem", 1], ["walleye", 1], ["rat", 1],
                 ["knight", 1], ["cube", 1]],
        ["5"] = [["imp", 3], ["slime", 3], ["grunt", 2], ["goblin", 2], ["bat", 2], ["ghost", 1], ["acolyte", 1], ["gargoyle", 1], ["walleye", 1],
                 ["banshee", 1], ["worm", 1], ["knight", 1], ["hound", 2]]
    }
    // what an element does: on a hit (onHit) and when one dies (onDeath)
    poison = { dot = 2.0, ticks = 2, every = 1.0, puddle = 90.0, puddleLife = 4.0, puddleDamage = 2.0 }   // (2026-10-14 - the user: "poison lasts too long": 2 s - was 4)
    frost  = { slow = 0.75, slowTime = 2.0, burst = 150.0, burstSlow = 0.7 }
    lava   = { dot = 2.0, ticks = 3, every = 1.0, patch = 90.0, patchLife = 4.0, patchDamage = 3.0 }
    gold   = { hp = 1.3, healChance = 0.3, heal = 10, healRadius = 220.0 }
    hell   = { speed = 1.15, blastDelay = 1.0, blast = 130.0, blastDamage = 10.0 }
}

// (round 48 - the user: "all NPCs have way too much hp") every hp below x0.75 (and hpPerHuman 0.05 -> 0.025 - MobCfg)
DungeonCartoon.MobTypes <- {
    bat    = { label = "Cave Bat", model = "models/dungeon_cartoon_models/npcs/npc_bat.mdl", hp = 13.5, speed = 240.0, scale = 0.9,
               fly = 70.0, damage = 4.0, reach = 60.0, windup = 0.45, cooldown = 2.0, dive = 650.0, pad = 10.0, hpad = 0.0,
               anim = { idle = "fly", move = "fly", attack = "attack", death = "death" } }
    slime  = { label = "Blob Slime", model = "models/dungeon_cartoon_models/npcs/npc_slime_%s.mdl", hp = 37.5, speed = 150.0, scale = 0.85,
               damage = 6.0, reach = 70.0, windup = 0.5, cooldown = 1.6, hop = [0.5, 0.35], split = { n = 2, hp = 12.0, scale = 0.45, damage = 3.0 },
               anim = { idle = "idle", move = "walk", attack = "attack", death = "death" } }
    spider = { label = "Cave Spider", model = "models/dungeon_cartoon_models/npcs/npc_spider.mdl", hp = 26.2, speed = 200.0, scale = 0.6,
               damage = 7.0, reach = 60.0, windup = 0.5, cooldown = 3.0, lunge = { range = 300.0, speed = 900.0, time = 0.3 }, zigzag = 0.6,
               anim = { idle = "idle", move = "walk", attack = "attack", death = "death" } }
    grunt  = { label = "Bone Grunt", model = "models/dungeon_cartoon_models/npcs/npc_grunt.mdl", hp = 48.8, speed = 150.0, scale = 0.8,
               damage = 8.0, reach = 80.0, windup = 0.6, cooldown = 1.8, reassemble = { chance = 0.3, after = 4.0, hp = 0.5 },
               anim = { idle = "idle", move = "walk", attack = "attack", death = "death", rise = "spawn" } }
    archer = { label = "Bone Archer", model = "models/dungeon_cartoon_models/npcs/npc_archer.mdl", hp = 30.0, speed = 150.0, scale = 0.8,
               ranged = { min = 420.0, max = 900.0, draw = 1.0, damage = 8.0, speed = 950.0, color = "255 60 40" }, cooldown = 3.2,
               anim = { idle = "idle_b", move = "walk", attack = "attack", death = "death" } }
    goblin = { label = "Goblin Bomber", model = "models/dungeon_cartoon_models/npcs/npc_goblin.mdl", hp = 22.5, speed = 245.0, scale = 0.8,
               bomb = { light = 140.0, fuse = 1.2, radius = 180.0, damage = 20.0, npcDamage = 30.0 },
               anim = { idle = "idle", move = "run", attack = "attack", death = "death" } }
    ghoul  = { label = "Ghoul", model = "models/dungeon_cartoon_models/npcs/npc_ghoul.mdl", hp = 90.0, speed = 115.0, scale = 0.85,
               damage = 4.0, reach = 75.0, windup = 0.7, cooldown = 3.0, grab = { hold = 1.0, every = 0.5, damage = 2.0, hits = 3 },
               anim = { idle = "idle_b", move = "walk", attack = "attack", death = "death" } }
    imp    = { label = "Imp", model = "models/dungeon_cartoon_models/npcs/npc_imp.mdl", hp = 26.2, speed = 210.0, scale = 0.85, fly = 90.0,   // (round 42: its own model - was the Demon Lord's, T-posing)
               ranged = { min = 300.0, max = 700.0, draw = 0.7, damage = 7.0, speed = 650.0, color = "255 120 30" }, cooldown = 3.0, blink = 6.0,
               anim = { idle = "fly", move = "fly", attack = "attack", death = "death" } }
    // ---- (round 41: waves 2 and 3)
    mimic    = { label = "Mimic", model = "models/dungeon_cartoon_models/npcs/npc_mimic.mdl", hp = 82.5, speed = 170.0, scale = 0.85, damage = 8.0, reach = 85.0, windup = 0.45, cooldown = 1.6,
                 wake = 160.0, notice = 300.0, heal = 12, anim = { idle = "idle", move = "walk", attack = "attack", death = "death", twitch = "twitch" } }
    ghost    = { label = "Ghost", model = "models/dungeon_cartoon_models/npcs/npc_ghost.mdl", hp = 45.0, speed = 110.0, scale = 0.9, fly = 20.0, solidFor = 2.0, mistFor = 2.0, drain = 3.0, drainRange = 110.0,
                 translucent = true, anim = { idle = "idle", move = "walk", attack = "attack", death = "death" } }
    acolyte  = { label = "Necro Acolyte", model = "models/dungeon_cartoon_models/npcs/npc_acolyte.mdl", hp = 60.0, speed = 130.0, scale = 0.8, keep = [350.0, 560.0],
                 ranged = { min = 300.0, max = 650.0, draw = 0.8, damage = 6.0, speed = 700.0, color = "170 90 255" }, cooldown = 3.5,
                 shieldEvery = 8.0, shield = 35.0, shieldRange = 600.0, raiseEvery = 12.0, chant = 2.0,
                 anim = { idle = "idle", move = "walk", attack = "attack", death = "death" } }
    gargoyle = { label = "Gargoyle", model = "models/dungeon_cartoon_models/npcs/npc_gargoyle.mdl", hp = 90.0, speed = 230.0, scale = 0.9, fly = 80.0, damage = 10.0, reach = 70.0,
                 windup = 0.5, cooldown = 2.4, dive = 700.0, wakeRange = 260.0, stoneFor = 1.5,
                 anim = { idle = "fly", move = "fly", attack = "attack", death = "death", perch = "idle" } }
    golem    = { label = "Golem Sentry", model = "models/dungeon_cartoon_models/npcs/npc_golem.mdl", hp = 412.5, speed = 90.0, scale = 1.25, damage = 14.0, reach = 200.0, windup = 0.8, cooldown = 3.0,
                 push = 300.0, boulder = { min = 450.0, every = 7.0, damage = 12.0, speed = 650.0 },
                 anim = { idle = "idle_b", move = "walk", attack = "attack", death = "death" } }
    shroom   = { label = "Spore Shroom", model = "models/dungeon_cartoon_models/npcs/npc_shroom.mdl", hp = 18.8, speed = 0.0, scale = 0.9, range = 200.0, swell = 0.6, cooldown = 6.0,
                 cloud = { radius = 150.0, life = 4.0, damage = 2.0 }, anim = { idle = "idle", move = "idle", attack = "attack", death = "death" } }
    walleye  = { label = "Wall Eye", model = "models/dungeon_cartoon_models/npcs/npc_walleye.mdl", hp = 75.0, speed = 0.0, scale = 0.8, range = 1000.0, lock = 1.2, closedFor = 3.0,
                 beam = { width = 40.0, damage = 12.0 }, anim = { idle = "idle", move = "idle", attack = "attack", death = "death", closed = "closed" } }
    rat      = { label = "Plague Rat", model = "models/dungeon_cartoon_models/npcs/npc_rat.mdl", hp = 6.0, speed = 290.0, scale = 0.7, damage = 2.0, reach = 50.0, windup = 0.2, cooldown = 1.0,
                 pack = 5, swarmSlow = 0.8, anim = { idle = "idle", move = "run", attack = "attack", death = "death" },
                 noOnHit = true }   // (2026-10-14 - the user: poison lasts too long, "also the rats": a pack's bites, one a second each,
                                    // kept its element's poison / burn / chill on for good - their bites don't carry it)
    banshee  = { label = "Banshee", model = "models/dungeon_cartoon_models/npcs/npc_banshee.mdl", hp = 67.5, speed = 150.0, scale = 0.85, fly = 30.0, keep = [220.0, 380.0], inhale = 1.0,
                 scream = { radius = 220.0, damage = 6.0, push = 320.0, slow = 0.6, slowTime = 1.0 }, cooldown = 7.0, blink = 400.0,
                 translucent = true, anim = { idle = "idle", move = "walk", attack = "attack", death = "death" } }
    worm     = { label = "Burrower Worm", model = "models/dungeon_cartoon_models/npcs/npc_worm.mdl", hp = 150.0, speed = 220.0, scale = 0.9, mark = 1.0, radius = 110.0, damage = 14.0,
                 launch = 450.0, upFor = 3.0, anim = { idle = "idle", move = "idle", attack = "attack", death = "death", rise = "rise", sink = "sink", hidden = "hidden" } }
    knight   = { label = "Fallen Knight", model = "models/dungeon_cartoon_models/npcs/npc_knight.mdl", hp = 180.0, speed = 120.0, scale = 0.85, damage = 10.0, reach = 85.0, windup = 0.6, cooldown = 2.0,
                 charge = { every = 8.0, min = 200.0, max = 520.0, windup = 0.6, speed = 600.0, time = 0.6, damage = 12.0, push = 400.0, open = 1.5 },
                 anim = { idle = "idle", move = "walk", attack = "attack", death = "death" } }
    cube     = { label = "Gelatinous Cube", model = "models/dungeon_cartoon_models/npcs/npc_cube.mdl", hp = 210.0, speed = 70.0, scale = 0.95, engulf = { range = 75.0, slow = 0.6, damage = 3.0, every = 0.5 },
                 heal = 15, translucent = true, anim = { idle = "idle", move = "walk", attack = "attack", death = "death" } }
    tgoblin  = { label = "Treasure Goblin", model = "models/dungeon_cartoon_models/npcs/npc_tgoblin.mdl", hp = 112.5, speed = 300.0, scale = 0.8, escape = 15.0, heal = 25, healRange = 400.0,
                 chance = 0.06, anim = { idle = "idle", move = "run", attack = "attack", death = "death" } }
    hound    = { label = "Hellhound", model = "models/dungeon_cartoon_models/npcs/npc_hound.mdl", hp = 45.0, speed = 260.0, scale = 0.85, damage = 9.0, reach = 70.0, windup = 0.5, cooldown = 3.0,
                 lunge = { range = 320.0, speed = 950.0, time = 0.35 }, pack = 3, zigzag = 0.3, anim = { idle = "idle", move = "run", attack = "attack", death = "death" } }
}

foreach (k, t in DungeonCartoon.MobTypes)
{
    if (t.model == null)
        continue
    if (t.model.find("%s") != null)
    {
        foreach (el, i in DungeonCartoon.MobCfg.skins)
            PrecacheModel(format(t.model, el))
    }
    else
        PrecacheModel(t.model)
}

// ---------------------------------------------------------------------- their sounds (round 42)
// (the user: "NPCs also dont have sound effects fix that so that they have attack sound, death and some minor movement
// sound just regular NPCs sounds nothing crazy") - Half-Life 2's creatures (in every CS:S install - hl2/hl2_sound_misc:
// nothing to pack) and the map's own (sound/dungeon_cartoon/sfx). Per kind: attack (its wind-up - the tell), death,
// pain, alert (it spots someone) and move (steps / flaps / squelches while it chases - every `every` seconds, quiet);
// `pitch` its voice (a little one higher, an elite lower). Heard close by only (soundLevel).
local function hl(n, k = 0)
{
    if (k <= 0)
        return ["npc/" + n + ".wav"]
    local out = []
    for (local i = 1; i <= k; i++)
        out.append("npc/" + n + i + ".wav")
    return out
}
local function sx(n, k = 0) { local r = DC_Sfx(n, k); return (typeof r == "array") ? r : [r] }
local function ph(n, k) { local out = []; for (local i = 1; i <= k; i++) out.append("physics/" + n + i + ".wav"); return out }
DungeonCartoon.MobSoundCfg <- {
    volume = 0.7
    level  = { attack = 75, death = 75, pain = 70, alert = 75, move = 62 }
    painGap  = 0.5
    alertGap = 4.0
}
DungeonCartoon.MobSounds <- {
    bat      = { pitch = 135, attack = hl("headcrab_fast/attack", 3), death = hl("headcrab_fast/die", 2), pain = hl("headcrab_fast/pain", 3),
                 alert = hl("headcrab_fast/alert1") }
    slime    = { pitch = 100, attack = hl("barnacle/barnacle_gulp", 2), death = ["physics/flesh/flesh_bloody_break.wav"], pain = ["weapons/bugbait/bugbait_squeeze1.wav", "weapons/bugbait/bugbait_squeeze2.wav", "weapons/bugbait/bugbait_squeeze3.wav"],
                 move = ph("flesh/flesh_squishy_impact_hard", 4), every = 0.55 }
    spider   = { pitch = 115, attack = hl("antlion/attack_single", 3), death = hl("headcrab/die", 2), pain = hl("antlion/pain", 2), alert = hl("antlion/idle", 3),
                 move = hl("antlion/foot", 4), every = 0.3 }
    grunt    = { pitch = 100, attack = sx("swing_med", 3), death = sx("bones_collapse"), pain = sx("hit_bone", 3), alert = hl("headcrab_poison/ph_rattle", 3),
                 move = sx("bs_bone_step", 2), every = 0.45 }
    archer   = { pitch = 108, attack = sx("bow_twang"), death = sx("bones_collapse"), pain = sx("hit_bone", 3), alert = hl("headcrab_poison/ph_rattle", 3),
                 move = sx("bs_bone_step", 2), every = 0.45 }
    goblin   = { pitch = 140, attack = sx("ignite"), death = sx("grunt", 3), pain = sx("grunt", 3), alert = hl("headcrab_poison/ph_talk", 3),
                 move = hl("fast_zombie/foot", 4), every = 0.3 }
    ghoul    = { pitch = 92, attack = hl("zombie/zo_attack", 2), death = hl("zombie/zombie_die", 3), pain = hl("zombie/zombie_pain", 6), alert = hl("zombie/zombie_alert", 3),
                 move = hl("zombie/foot", 3), every = 0.6 }
    imp      = { pitch = 145, attack = hl("headcrab_poison/ph_scream", 3), death = hl("headcrab/die", 2), pain = hl("headcrab/pain", 3), alert = hl("headcrab_poison/ph_talk", 3) }
    mimic    = { pitch = 100, attack = hl("barnacle/barnacle_crunch", 3).slice(1), death = ph("wood/wood_crate_break", 5), pain = ph("wood/wood_box_impact_hard", 3),
                 alert = ph("wood/wood_box_impact_soft", 3), move = ph("wood/wood_box_footstep", 4), every = 0.35 }
    ghost    = { pitch = 100, attack = sx("cast_dark"), death = sx("soul"), pain = sx("dark", 2), alert = hl("stalker/go_alert2") }
    acolyte  = { pitch = 100, attack = sx("cast_dark"), death = sx("soul"), pain = sx("grunt", 3), alert = hl("stalker/go_alert2a"),
                 move = hl("zombie/foot_slide", 3), every = 0.6 }
    gargoyle = { pitch = 90, attack = hl("ichthyosaur/attack_growl", 3), death = ["physics/concrete/concrete_break2.wav", "physics/concrete/concrete_break3.wav"], pain = sx("stone_hit", 2),
                 alert = ph("concrete/rock_impact_hard", 6) }
    golem    = { pitch = 80, attack = hl("antlion_guard/angry", 3), death = ph("concrete/boulder_impact_hard", 4), pain = sx("rock_hit", 3), alert = ph("concrete/boulder_impact_hard", 4),   // (round 42: growl_high LOOPS - it played on after it died)
                 move = hl("antlion_guard/foot_heavy", 2), every = 0.7 }
    shroom   = { pitch = 100, attack = sx("smoke_hiss"), death = sx("pop", 2), pain = ["weapons/bugbait/bugbait_squeeze1.wav", "weapons/bugbait/bugbait_squeeze2.wav"] }
    walleye  = { pitch = 100, attack = sx("charge_up"), death = ["physics/flesh/flesh_bloody_break.wav"], pain = ph("flesh/flesh_impact_hard", 6),
                 alert = hl("barnacle/barnacle_bark", 2) }
    rat      = { pitch = 165, attack = ["npc/headcrab/headbite.wav"], death = hl("headcrab/die", 2), pain = hl("headcrab_fast/pain", 3), alert = hl("headcrab_fast/idle", 3) }
    banshee  = { pitch = 110, attack = ["npc/fast_zombie/fz_scream1.wav"], death = sx("soul"), pain = hl("fast_zombie/idle", 3), alert = ["npc/fast_zombie/fz_alert_close1.wav"] }
    worm     = { pitch = 90, attack = ["npc/antlion/digup1.wav"], death = hl("antlion_guard/antlion_guard_die", 2), pain = hl("antlion/pain", 2), alert = ["npc/antlion/rumble1.wav"],
                 move = ["npc/antlion/digdown1.wav"], every = 1.6 }
    knight   = { pitch = 95, attack = sx("swing_heavy", 3), death = sx("metal_break"), pain = sx("metal_hit", 2), alert = sx("armor_clink"),
                 move = hl("combine_soldier/gear", 6), every = 0.5 }
    cube     = { pitch = 85, attack = hl("barnacle/barnacle_gulp", 2), death = ["physics/flesh/flesh_bloody_break.wav"], pain = ["weapons/bugbait/bugbait_squeeze1.wav", "weapons/bugbait/bugbait_squeeze3.wav"],
                 move = ph("flesh/flesh_squishy_impact_hard", 4), every = 0.8 }
    tgoblin  = { pitch = 150, death = sx("pop", 2), pain = sx("grunt", 3), alert = hl("headcrab_poison/ph_talk", 3), move = hl("fast_zombie/foot", 4), every = 0.28 }
    hound    = { pitch = 115, attack = ["npc/fast_zombie/leap1.wav"], death = hl("antlion_guard/antlion_guard_die", 2), pain = hl("antlion/pain", 2),
                 alert = hl("ichthyosaur/attack_growl", 3), move = hl("antlion/foot", 4), every = 0.28 }
}
foreach (k, set in DungeonCartoon.MobSounds)
    foreach (ev, v in set)
        if (typeof v == "array")
            foreach (n in v)
            {
                PrecacheSound(n)
                PrecacheSound(DungeonCartoon.MusicChanName(n))   // (round 47: the "#" name it plays by)
            }

// (round 42 - the user: "my movement speed got super super slow after some NPCs hit me for a long period") a creature's
// slow: never below `floor` (half speed - a ghoul's grab 35%), and not laid again while one as strong still has a while to
// run (the cube, the rats, a grab re-laid it every think - a timer each, 20 a second)
// (2026-10-14 - the user: "all NPCs that slow should be reduced a lot more ... people get mass slowed near a doorway because
// an NPC was not slain and it creates like a slow zone") every creature's slow: `scale` of its strength, at most `maxTime`,
// never under `floor` - a hold that passes its own floor (the grab) as it was. Was floor 0.5, full strength and time.
DungeonCartoon.MobSlowCfg <- { floor = 0.8, refresh = 0.15, scale = 0.4, maxTime = 1.0 }
function DungeonCartoon::MobSlow(p, mult, dur, floor = null)
{
    if (p == null || !p.IsValid())
        return
    local c = DungeonCartoon.MobSlowCfg
    if (floor == null)
    {
        // (2026-10-14: softer and shorter - see MobSlowCfg; a deliberate hold passes its own floor and stays as it is)
        if ("scale" in c)
            mult = 1.0 - (1.0 - mult) * c.scale
        if (("maxTime" in c) && dur > c.maxTime)
            dur = c.maxTime
    }
    local f = (floor != null) ? floor : c.floor
    if (mult < f)
        mult = f
    p.ValidateScriptScope()
    local sc = p.GetScriptScope()
    local now = Time()
    if (("dcMobSlowUntil" in sc) && now < sc.dcMobSlowUntil - DungeonCartoon.MobSlowCfg.refresh && mult >= sc.dcMobSlowMult)
        return
    sc.dcMobSlowUntil <- now + dur
    sc.dcMobSlowMult <- mult
    DungeonCartoon.ApplySlow(p, mult, dur)
}

// the states that are an attack's wind-up (MobState): its attack sound
DungeonCartoon.MobAttackStates <- { windup = 1, crouch = 1, dive = 1, fuse = 1, inhale = 1, charge = 1, slam = 1, lunge = 1, draw = 1, mark = 1,
                                    grab = 1, swell = 1, lock = 1, chant = 1, twitched = 1 }

function DungeonCartoon::MobSound(s, ev)
{
    if (!(s.kind in DungeonCartoon.MobSounds))
        return
    local set = DungeonCartoon.MobSounds[s.kind]
    if (!(ev in set) || !s.h.IsValid())
        return
    local list = set[ev]
    local c = DungeonCartoon.MobSoundCfg
    local pitch = set.pitch * (s.small ? 1.25 : 1.0) * (s.elite ? 0.85 : 1.0) + RandomInt(-6, 6)
    local nm_ = DungeonCartoon.MusicChanName(list[RandomInt(0, list.len() - 1)])   // (round 47: on the music volume)
    PrecacheSound(nm_)
    EmitSoundEx({ sound_name = nm_, entity = s.h, origin = s.h.GetOrigin(), channel = 0,
                  volume = (ev == "move") ? c.volume * 0.6 : c.volume, sound_level = c.level[ev], pitch = pitch.tointeger() })
}

DC_EveryRound(function() {
    DungeonCartoon.Mobs <- {}         // prop entindex -> its scope
    DungeonCartoon.MobWoken <- {}     // room id -> true
    DungeonCartoon.MobDots <- {}      // player -> { until, el }
})
DungeonCartoon.Mobs <- {}
DungeonCartoon.MobWoken <- {}
DungeonCartoon.MobDots <- {}

// ---------------------------------------------------------------------- waking a room
function DungeonCartoon::MobAlive()
{
    local n = 0
    local stale = []
    foreach (idx, s in DungeonCartoon.Mobs)
    {
        if (!s.dead && s.h.IsValid())
            n++
        else
            stale.append(idx)   // (gone without dying - a round restart, a Kill)
    }
    foreach (idx in stale)
        delete DungeonCartoon.Mobs[idx]
    return n
}

function DungeonCartoon::MobElementOf(stage)
{
    local els = DungeonCartoon.MobCfg.elements
    return (stage in els) ? els[stage] : "poison"
}

function DungeonCartoon::MobPick(pool)
{
    local tot = 0
    foreach (e in pool)
        tot += e[1]
    local r = RandomInt(1, tot)
    foreach (e in pool)
    {
        r -= e[1]
        if (r <= 0)
            return e[0]
    }
    return pool[0][0]
}

// The first human into room `id`: its pack wakes (Journey.nut RoomEnter).
function DungeonCartoon::MobRoomWake(id)
{
    local c = DungeonCartoon.MobCfg
    if (!c.enabled || (id in DungeonCartoon.MobWoken))
        return 0
    DungeonCartoon.MobWoken[id] <- true
    local rooms = DungeonCartoon.JourneyCfg.rooms
    if (!(id in rooms) || !("npc" in rooms[id]) || rooms[id].npc.len() == 0)
        return 0
    local room = rooms[id]
    local stage = ("stage" in room) ? room.stage : "1"
    local pool = (stage in c.pools) ? c.pools[stage] : c.pools["1"]
    local el = DungeonCartoon.MobElementOf(stage)
    local humans = DungeonCartoon.CountHumansAlive()
    // (round 46 - the user: the Spider Nest "lots of spider NPCs") a nest: its swarm - spiders only, more of them
    local nest = ("nest" in room) && room.nest
    if (nest)
        pool = [["spider", 1]]
    else if (("pre" in room) && (room.pre in c.preRooms))
    {
        pool = c.preRooms[room.pre]   // (round 47: a secret boss's room - its swarm)
        nest = true
    }
    local n = nest ? c.nest.first + humans / c.nest.perHumans : c.packBase + humans / c.perHumans
    if (n > (nest ? c.nest.max : c.maxPerRoom))
        n = nest ? c.nest.max : c.maxPerRoom
    local room_ = c.maxAlive - DungeonCartoon.MobAlive()
    if (n > room_)
    {
        DungeonCartoon.MobCull(n - room_, id)   // (round 42: the old, forgotten ones make way)
        room_ = c.maxAlive - DungeonCartoon.MobAlive()
    }
    if (n > room_)
        n = room_
    if (n > room.npc.len())
        n = room.npc.len()
    // (the spots in a shuffled order) (round 47 - the user: "the drinking fountain had an NPC in it" - none on an interactable)
    local spots = []
    local inter = ("InteractList" in DungeonCartoon) ? DungeonCartoon.InteractList() : []
    foreach (sp in room.npc)
    {
        local clear = true
        foreach (it in inter)
        {
            local dx = it.pos.x - sp[0], dy = it.pos.y - sp[1]
            if (dx * dx + dy * dy < 110.0 * 110.0 && fabs(it.pos.z - sp[2]) < 120.0)
            {
                clear = false
                break
            }
        }
        if (clear)
            spots.append(sp)
    }
    if (n > spots.len())
        n = spots.len()
    for (local i = spots.len() - 1; i > 0; i--)
    {
        local j = RandomInt(0, i)
        local t = spots[i]
        spots[i] = spots[j]
        spots[j] = t
    }
    local made = 0
    for (local i = 0; i < n; i++)
    {
        local sp = spots[i]
        local kind = DungeonCartoon.MobPick(pool)
        // (round 41: now and then - once a stage - a Treasure Goblin instead)
        local tgKey = "tgoblin_" + stage
        if (!nest && !(tgKey in DungeonCartoon.MobWoken) && RandomFloat(0.0, 1.0) < DungeonCartoon.MobTypes.tgoblin.chance)
        {
            DungeonCartoon.MobWoken[tgKey] <- true
            kind = "tgoblin"
        }
        local pos = Vector(sp[0], sp[1], sp[2])
        if (c.spawnStagger > 0.0 && i > 0)
            DungeonCartoon.Later(c.spawnStagger * i, DungeonCartoon.MobSpawnLater(kind, pos, el, id))
        else
            DungeonCartoon.MobSpawn(kind, pos, el, id)
        made++
    }
    return made
}

// (a closure with its own copies - one per creature of a pack)
function DungeonCartoon::MobSpawnLater(kind, pos, el, room)
{
    return function() { DungeonCartoon.MobSpawn(kind, pos, el, room) }
}

// ---------------------------------------------------------------------- one creature
function DungeonCartoon::MobModel(t, el)
{
    if (t.model == null)
        return DungeonCartoon.BossTypes.demon.model   // (the imp: the Demon Lord's own, small)
    return (t.model.find("%s") != null) ? format(t.model, el) : t.model
}

DungeonCartoon.MobByBoss <- 0   // (2026-12-21) > 0 while a boss calls creatures up (bosses4.nut): theirs drop no gold
function DungeonCartoon::MobSpawn(kind, pos, el, room, small = false, packed = false)
{
    local c = DungeonCartoon.MobCfg
    if (!c.enabled || DungeonCartoon.MobAlive() >= c.maxAlive || !DungeonCartoon.SummonRoom(DungeonCartoon.SummonCapCfg.mobReserve))
        return null   // (round 42: and never past the map's cap - room kept for the bosses' minions)
    local t = DungeonCartoon.MobTypes[kind]
    // (round 41) a pack (rats, hellhounds): its others round it
    if (("pack" in t) && !packed)
    {
        local first = null
        for (local i = 0; i < t.pack; i++)
        {
            local a = i * 6.2831853 / t.pack
            local m = DungeonCartoon.MobSpawn(kind, pos + Vector(cos(a) * 50.0, sin(a) * 50.0, 0), el, room, small, true)
            if (first == null)
                first = m
        }
        return first
    }
    // (the wall eye: on the nearest wall, looking out - none near: a spore shroom there instead)
    local wallYaw = null
    if (kind == "walleye")
    {
        local w = DungeonCartoon.MobWallSpot(pos)
        if (w == null)
            return DungeonCartoon.MobSpawn("shroom", pos, el, room)
        pos = w[0] - Vector(0, 0, 50)
        wallYaw = w[1]
    }
    local elite = !small && RandomFloat(0.0, 1.0) < c.eliteChance
    local humans = DungeonCartoon.CountHumansAlive()
    local hp = small ? t.split.hp : t.hp
    hp *= 1.0 + c.hpPerHuman * ((humans > 1) ? humans - 1 : 0)
    if (el == "gold")
        hp *= c.gold.hp
    if (elite)
        hp *= c.elite.hp
    local scale = small ? t.split.scale : t.scale
    if (elite)
        scale *= c.elite.scale
    local start = pos + Vector(0, 0, ("fly" in t) ? t.fly : 0.0)
    local h = SpawnEntityFromTable("prop_dynamic_override", { origin = start, angles = Vector(0, (wallYaw != null) ? wallYaw : RandomFloat(0, 360), 0),
                                                             model = DungeonCartoon.MobModel(t, el), solid = 0, disableshadows = 1, rendermode = ("translucent" in t) ? 1 : 0 })
    if (h == null)
        return null
    NetProps.SetPropInt(h, "m_takedamage", 0)   // (only script damage - every human attack, as on the skeletons)
    if (t.model != null && t.model.find("%s") == null)
        DungeonCartoon.ApplySkin(h, c.skins[el])
    try { h.SetModelScale(scale * 0.3, 0.0); h.SetModelScale(scale, 0.5) } catch (e) {}
    local now = Time()
    h.ValidateScriptScope()
    local s = h.GetScriptScope()
    s.isMob <- true
    s.kind <- kind
    s.t <- t
    s.el <- el
    s.elite <- elite
    s.small <- small
    s.scale <- scale
    s.room <- room
    s.label <- (elite ? c.elName[el] + " " : "") + (small ? "Little " : "") + t.label
    s.h <- h
    s.idx <- h.entindex()
    s.hp <- hp
    s.maxHp <- hp
    s.lastHp <- hp
    s.dying <- false
    s.dead <- false
    s.dmgMult <- (elite ? c.elite.damage : 1.0) * (small ? (t.split.damage / t.damage) : 1.0)
    local speed = t.speed * ((el == "hell") ? c.hell.speed : 1.0)
    s.cfg <- { health = hp, speed = speed }
    s.yaw <- h.GetAngles().y
    s.lastThink <- now
    s.activeAt <- now + 0.6
    s.anim <- ""
    s.state <- "idle"
    s.stateAt <- now
    s.nextAttack <- now + RandomFloat(0.8, 1.6)
    s.target <- null
    s.seenAt <- now
    s.lookAt <- now
    s.seenCheckAt <- now + 1.0
    s.hits <- 0
    s.fromBoss <- DungeonCartoon.MobByBoss > 0   // (2026-12-21: a boss called it up - no gold: achievements.nut GoldDrop)
    s.extra <- {}
    s.glow <- null
    // (what the skeletons' movement code needs)
    s.grounded <- true; s.vz <- 0.0; s.onPath <- false; s.dropOK <- false
    s.path <- null; s.pathIdx <- 0; s.pathTime <- 0.0; s.pathTarget <- null; s.pathGoal <- null; s.search <- null
    s.nextPathAt <- 0.0; s.moveGoal <- null; s.followDir <- null; s.followSide <- 1; s.followDist <- 0.0; s.followUntil <- 0.0
    if (elite)
    {
        s.glow = DungeonCartoon.BossGlow(start + Vector(0, 0, 30), c.elColor[el], 0.9, 9999.0, 160)
        if (s.glow != null)
            s.glow.AcceptInput("SetParent", "!activator", h, null)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF9944An elite " + s.label + " stirs...")
    }
    DungeonCartoon.MobAnim(s, (t.anim != null) ? t.anim.idle : null)
    DungeonCartoon.Fx(pos + Vector(0, 0, 8), "dc_dust_puff", 0.6)
    // (round 41: the worm starts underground, the gargoyle on its perch)
    if (kind == "worm")
    {
        s.state = "under"
        h.AcceptInput("Disable", "", null, null)
    }
    else if (kind == "gargoyle")
        s.state = "perch"
    s.Think <- DungeonCartoon.MobThink
    AddThinkToEnt(h, "Think")
    // hit like a skeleton (Summons.nut) - its size for the human attacks' reach
    DungeonCartoon.Summons[s.idx] <- { prop = h, ownerIdx = -1, mob = true, keepSkin = true, pad = 6.0 * scale, hpad = ("fly" in t) ? 0.0 : 30.0 * scale }
    DungeonCartoon.Mobs[s.idx] <- s
    return s
}

function DungeonCartoon::MobAnim(s, name)
{
    if (name == null || s.anim == name || !s.h.IsValid())
        return
    s.anim = name
    if (s.t.anim == null)
        return
    s.h.AcceptInput("SetAnimation", name, null, null)
    if (name == s.t.anim.idle || name == s.t.anim.move)
        s.h.AcceptInput("SetDefaultAnimation", name, null, null)
}

function DungeonCartoon::MobFace(s, dir)
{
    if (dir.x == 0.0 && dir.y == 0.0)
        return
    s.yaw = atan2(dir.y, dir.x) * 57.29578
    // (2026-12-10) a creature with no walk of its own (the Snowbeast's presents) waddles side to side as it goes
    s.h.SetLocalAngles(QAngle(0, s.yaw, ("wobble" in s.t) ? sin(Time() * s.t.wobble) * 10.0 : 0.0))
}

// ---------------------------------------------------------------------- hurting humans
function DungeonCartoon::MobHurt(s, p, damage, push = 0.0)
{
    if (p == null || !p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
        return false
    p.TakeDamage(DungeonCartoon.ArmoredDamage(p, damage * s.dmgMult), 0, null)
    if (push > 0.0 && p.IsAlive())
        DungeonCartoon.ApplyKnockback(s.h, p, push, s.h.GetOrigin())
    if (p.IsAlive() && !(("noOnHit" in s.t) && s.t.noOnHit))   // (2026-10-14: not a rat's - MobTypes noOnHit)
        DungeonCartoon.MobOnHit(s.el, p)
    return true
}

// a damage-over-time (poison, lava): one per human at a time
function DungeonCartoon::MobDot(p, el, dmg, ticks, every)
{
    local now = Time()
    if ((p in DungeonCartoon.MobDots) && now < DungeonCartoon.MobDots[p])
        return
    DungeonCartoon.MobDots[p] <- now + ticks * every
    DungeonCartoon.RunOverTime(p.GetOrigin(), ticks * every + 0.5, { p = p, dmg = dmg, left = ticks, every = every, at = now + every, el = el }, function(v) {
        if (!v.p.IsValid() || !v.p.IsAlive() || v.p.GetTeam() != DC_HUMAN_TEAM || v.left <= 0)
            return false
        if (Time() < v.at)
            return true
        v.at = Time() + v.every
        v.left--
        v.p.TakeDamage(v.dmg, 0, null)
        DungeonCartoon.Fx(v.p.GetCenter(), (v.el == "lava") ? "fireball_impact" : "gnoll_spell", 0.5)
        return true
    })
}

function DungeonCartoon::MobOnHit(el, p)
{
    local c = DungeonCartoon.MobCfg
    if (el == "poison")
        DungeonCartoon.MobDot(p, el, c.poison.dot, c.poison.ticks, c.poison.every)
    else if (el == "frost")
        DungeonCartoon.MobSlow(p, c.frost.slow, c.frost.slowTime)
    else if (el == "lava")
        DungeonCartoon.MobDot(p, el, c.lava.dot, c.lava.ticks, c.lava.every)
}

// a patch on the floor that hurts humans standing in it (poison puddle, lava fire)
function DungeonCartoon::MobPatch(pos, radius, life, damage, color, fx)
{
    DungeonCartoon.BossRing(pos, radius, life, color, 10, "creature")
    if (fx != null)
        DungeonCartoon.FxTimed(pos + Vector(0, 0, 6), fx, life - 0.5, life)
    DungeonCartoon.RunOverTime(pos, life, { pos = pos, r = radius, dmg = damage, next = 0.0 }, function(v) {
        local now = Time()
        if (now < v.next)
            return true
        v.next = now + 0.5
        foreach (p in DungeonCartoon.BossHumans(v.pos, v.r))
            if (fabs(p.GetOrigin().z - v.pos.z) < 80.0 && DungeonCartoon.AreaHitOnce(DungeonCartoon, p, "MobPatchHitAt", 0.45))
                p.TakeDamage(v.dmg, 0, null)   // (2026-10-13: the creatures' patches overlapping under them - once a tick)
        return true
    })
}

// a shot (arrow, fireball): flies `from` -> along `dir`, hurts the first human it passes, stops at a wall
function DungeonCartoon::MobShot(s, from, dir, speed, damage, color, range = 1400.0)
{
    local spr = DungeonCartoon.BossGlow(from, color, 0.35, range / speed + 0.5, 255)
    if (spr == null)
        return
    DungeonCartoon.RunOverTime(from, range / speed + 0.4, { s = s, spr = spr, pos = from, dir = dir, speed = speed, dmg = damage, last = Time() }, function(v) {
        if (!v.spr.IsValid())
            return false
        local now = Time()
        local dt = now - v.last
        v.last = now
        local next = v.pos + v.dir * (v.speed * dt)
        if (!DungeonCartoon.ClearShot(v.pos, next))
        {
            DungeonCartoon.Fx(v.pos, "sword_impact", 0.4)
            v.spr.Kill()
            return false
        }
        v.pos = next
        v.spr.SetAbsOrigin(next)
        foreach (p in DungeonCartoon.BossHumans(next, 34.0))
        {
            local o = p.GetCenter() - next
            if (fabs(o.z) < 44.0)
            {
                if (v.s.h.IsValid())
                    DungeonCartoon.MobHurt(v.s, p, v.dmg, 0.0)
                DungeonCartoon.Fx(next, "fireball_impact", 0.4)
                v.spr.Kill()
                return false
            }
        }
        return true
    })
}

// ---------------------------------------------------------------------- the brain
function DungeonCartoon::MobThink()
{
    local s = self.GetScriptScope()
    if (s == null || s.dead)
        return 1.0
    local now = Time()
    local dt = now - s.lastThink
    s.lastThink = now
    if (dt > 0.2) dt = 0.2
    if (dt < 0.01) dt = 0.01
    // hurt since last time? (the Ghoul lets go after enough, the Imp blinks away)
    if (s.hp < s.lastHp && ("shield" in s) && s.shield > 0.0)
    {
        // (round 41: an acolyte's shield soaks it up first)
        local soak = s.lastHp - s.hp
        if (soak > s.shield)
            soak = s.shield
        s.shield -= soak
        s.hp += soak
    }
    if (s.hp < s.lastHp)
    {
        s.hits++
        s.lastHp = s.hp
        DungeonCartoon.MobOnHurt(s, now)
    }
    if (s.hp <= 0.0)
    {
        DungeonCartoon.MobDown(s, now)
        return 0.1
    }
    if (now < s.activeAt)
        return 0.1
    DungeonCartoon["MobBrain_" + s.kind](s, now, dt)
    // (round 42: its steps / flaps while it chases - now and then, quiet)
    if (!s.dead && s.state == "chase" && (s.kind in DungeonCartoon.MobSounds) && ("every" in DungeonCartoon.MobSounds[s.kind])
        && now >= (("stepAt" in s.extra) ? s.extra.stepAt : 0.0))
    {
        s.extra.stepAt <- now + DungeonCartoon.MobSounds[s.kind].every * RandomFloat(0.85, 1.15)
        DungeonCartoon.MobSound(s, "move")
    }
    // (round 42: gone for want of anyone near - only now, after the brain's done with it: the bat crash)
    if (!s.dead && ("gone" in s))
    {
        DungeonCartoon.MobRemove(s)
        return 1.0
    }
    return (s.target == null) ? DungeonCartoon.MobCfg.idleThink : 0.05
}

// its target: the nearest human it can see within wake - kept until it's beyond forget; nobody near for idleGone: gone
// (round 42: the look round only every lookEvery, nearest first and stopping at the first in sight - the traces were
// the perf warning; and it no longer removes the creature itself - MobThink does, after the brain: the bat crash)
function DungeonCartoon::MobTarget(s, now)
{
    local c = DungeonCartoon.MobCfg
    local pos = s.h.GetOrigin()
    if (s.target != null && (!s.target.IsValid() || !s.target.IsAlive() || s.target.GetTeam() != DC_HUMAN_TEAM
        || (s.target.GetOrigin() - pos).Length() > c.forget))
        s.target = null
    if (s.target == null && now >= s.lookAt)
    {
        s.lookAt = now + c.lookEvery * RandomFloat(0.8, 1.2)
        local near = []
        foreach (p in DungeonCartoon.BossHumans(pos, c.wake))
            near.append([(p.GetOrigin() - pos).LengthSqr(), p])
        near.sort(function(x, y) { return (x[0] < y[0]) ? -1 : ((x[0] > y[0]) ? 1 : 0) })
        local tries = 0
        foreach (e in near)
        {
            if (DungeonCartoon.ClearShot(pos + Vector(0, 0, 40), e[1].GetCenter()))
            {
                s.target = e[1]
                if (now >= (("alertAt" in s.extra) ? s.extra.alertAt : 0.0))
                {
                    s.extra.alertAt <- now + DungeonCartoon.MobSoundCfg.alertGap
                    DungeonCartoon.MobSound(s, "alert")
                }
                break
            }
            if (++tries >= 3)
                break
        }
    }
    if (s.target != null)
        s.seenAt = now
    else if (now >= s.seenCheckAt)
    {
        s.seenCheckAt = now + c.seenEvery
        if (DungeonCartoon.BossHumans(pos, c.forget).len() > 0)
            s.seenAt = now
        else if (now - s.seenAt > c.idleGone)
            s.gone <- true
    }
    return s.target
}

// (round 42) room for a new room's pack: the creatures nobody's near - not chasing anyone, not of that room -
// go first, the farthest from every human first. How many went.
function DungeonCartoon::MobCull(n, keepRoom)
{
    local humans = DungeonCartoon.BossHumans(Vector(0, 0, 0), 99999.0)
    local list = []
    foreach (idx, s in DungeonCartoon.Mobs)
    {
        if (s.dead || !s.h.IsValid() || s.room == keepRoom || s.target != null)
            continue
        local pos = s.h.GetOrigin()
        local d = 1e12
        foreach (p in humans)
        {
            local l = (p.GetOrigin() - pos).LengthSqr()
            if (l < d)
                d = l
        }
        list.append([d, s])
    }
    list.sort(function(x, y) { return (x[0] > y[0]) ? -1 : ((x[0] < y[0]) ? 1 : 0) })
    local k = 0
    foreach (e in list)
    {
        if (k >= n)
            break
        DungeonCartoon.MobRemove(e[1])
        k++
    }
    return k
}

// walking it at a point / away (the skeletons' steering)
function DungeonCartoon::MobWalk(s, target, dt, away = false, side = 0.0)
{
    local pos = s.h.GetOrigin()
    local d = target.GetOrigin() - pos
    d.z = 0
    local l = d.Length()
    if (l < 1.0)
        return
    d = d * (1.0 / l)
    if (side != 0.0)
    {
        // (a zigzag: the spider's)
        local sd = Vector(-d.y, d.x, 0)
        d = d + sd * side
        d = d * (1.0 / d.Length())
    }
    local heading = null
    if (away)
    {
        local wish = d * -1.0
        if (DungeonCartoon.SummonPathClear(s.h, pos, wish, s.cfg.speed * dt))
            heading = DungeonCartoon.SummonMove(s.h, s, pos, wish, dt)
        DungeonCartoon.MobFace(s, d)
        return
    }
    s.target = target
    local wish = DungeonCartoon.SummonSteer(s.h, s, pos, target, d, l, Time(), null, s)
    heading = DungeonCartoon.SummonMove(s.h, s, pos, wish, dt)
    DungeonCartoon.MobFace(s, (heading != null) ? heading : d)
}

// flying at a point (bats, imps): straight while it's clear, up / round when not, never into the floor
function DungeonCartoon::MobFly(s, goal, dt, speed)
{
    local pos = s.h.GetOrigin()
    local d = goal - pos
    local l = d.Length()
    if (l < 4.0)
        return
    local step = speed * dt
    if (step > l)
        step = l
    local dir = d * (1.0 / l)
    local next = pos + dir * step
    if (!DungeonCartoon.ClearShot(pos, next))
    {
        local tried = false
        foreach (alt in [Vector(0, 0, step), Vector(-dir.y, dir.x, 0) * step, Vector(dir.y, -dir.x, 0) * step])
        {
            if (DungeonCartoon.ClearShot(pos, pos + alt))
            {
                next = pos + alt
                tried = true
                break
            }
        }
        if (!tried)
            return
    }
    if (!DungeonCartoon.ClearShot(next, next - Vector(0, 0, 30)))
        next = next + Vector(0, 0, step * 0.5)   // (too near the floor: up)
    s.h.SetAbsOrigin(next)
    DungeonCartoon.MobFace(s, Vector(dir.x, dir.y, 0))
}

function DungeonCartoon::MobState(s, st, now)
{
    if (st != s.state && (st in DungeonCartoon.MobAttackStates))
        DungeonCartoon.MobSound(s, "attack")   // (round 42: the tell has a sound)
    s.state = st
    s.stateAt = now
}

// a melee blow at the end of its wind-up: the target (and anyone right there) in front of it
function DungeonCartoon::MobStrike(s, reach, push = 120.0)
{
    local pos = s.h.GetOrigin()
    local fw = Vector(cos(s.yaw * 0.01745329), sin(s.yaw * 0.01745329), 0)
    local n = 0
    foreach (p in DungeonCartoon.BossHumans(pos, reach + 30.0))
    {
        local o = p.GetOrigin() - pos
        if (fabs(o.z) > 80.0)
            continue
        o.z = 0
        local ol = o.Length()
        if (ol > 20.0 && (o.x * fw.x + o.y * fw.y) / ol < 0.2)
            continue   // (behind it)
        if (DungeonCartoon.MobHurt(s, p, s.t.damage, push))
            n++
    }
    DungeonCartoon.Fx(pos + fw * 40.0 + Vector(0, 0, 40), "sword_impact", 0.4)
    return n
}

// the usual: chase, wind up in reach, strike, back off a moment
function DungeonCartoon::MobMelee(s, now, dt, tg, zig = 0.0)
{
    local t = s.t
    local d = (tg.GetOrigin() - s.h.GetOrigin()).Length()
    if (s.state == "windup")
    {
        DungeonCartoon.MobFace(s, tg.GetOrigin() - s.h.GetOrigin())
        if (now - s.stateAt >= t.windup)
        {
            DungeonCartoon.MobStrike(s, t.reach)
            s.nextAttack = now + t.cooldown
            DungeonCartoon.MobState(s, "recover", now)
        }
        return
    }
    if (s.state == "recover" && now - s.stateAt < 0.4)
        return
    if (d <= t.reach && now >= s.nextAttack)
    {
        DungeonCartoon.MobState(s, "windup", now)
        s.anim = ""
        DungeonCartoon.MobAnim(s, t.anim.attack)
        DungeonCartoon.BossGlow(s.h.GetOrigin() + Vector(0, 0, 50 * s.scale), DungeonCartoon.MobCfg.elColor[s.el], 0.5, t.windup, 200)
        return
    }
    DungeonCartoon.MobState(s, "chase", now)
    if (d > t.reach * 0.8)
    {
        DungeonCartoon.MobAnim(s, t.anim.move)
        DungeonCartoon.MobWalk(s, tg, dt, false, zig)
    }
    else
        DungeonCartoon.MobAnim(s, t.anim.idle)
}

// ---------------------------------------------------------------------- each creature's brain
function DungeonCartoon::MobBrain_grunt(s, now, dt)
{
    if (s.state == "bones")
    {
        // (collapsed: it rises again unless someone breaks the pile)
        if (now - s.stateAt >= s.t.reassemble.after)
        {
            s.hp = s.maxHp * s.t.reassemble.hp
            s.lastHp = s.hp
            s.anim = ""
            DungeonCartoon.MobAnim(s, s.t.anim.rise)
            DungeonCartoon.MobState(s, "recover", now)
            s.activeAt = now + 1.2
            DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 20), "gnoll_spell", 0.8)
        }
        return
    }
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, s.t.anim.idle)
        return
    }
    DungeonCartoon.MobMelee(s, now, dt, tg)
}

function DungeonCartoon::MobBrain_ghoul(s, now, dt)
{
    local t = s.t
    if (s.state == "grab")
    {
        local v = s.extra.grabbed
        if (v == null || !v.IsValid() || !v.IsAlive() || now - s.stateAt >= t.grab.hold || s.hits - s.extra.hitsAt >= t.grab.hits)
        {
            s.extra.grabbed <- null
            s.nextAttack = now + t.cooldown
            DungeonCartoon.MobState(s, "recover", now)
            return
        }
        DungeonCartoon.MobSlow(v, 0.35, 0.3, 0.35)   // (held fast - round 42: not frozen)
        if (now >= s.extra.tickAt)
        {
            s.extra.tickAt = now + t.grab.every
            DungeonCartoon.MobHurt(s, v, t.grab.damage, 0.0)
        }
        return
    }
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    if (s.state == "windup" && now - s.stateAt >= t.windup)
    {
        // (its claws close: whoever's still in reach is grabbed)
        local pos = s.h.GetOrigin()
        if ((tg.GetOrigin() - pos).Length() <= t.reach + 30.0 && DungeonCartoon.MobHurt(s, tg, t.damage, 0.0))
        {
            s.extra.grabbed <- tg
            s.extra.hitsAt <- s.hits
            s.extra.tickAt <- now + t.grab.every
            DungeonCartoon.MobState(s, "grab", now)
            DungeonCartoon.CenterMsg(tg, "A GHOUL HAS YOU! Hit it to break free!", 1.5)
            return
        }
        s.nextAttack = now + t.cooldown
        DungeonCartoon.MobState(s, "recover", now)
        return
    }
    if (s.state == "windup")
        return
    DungeonCartoon.MobMelee(s, now, dt, tg)
}

function DungeonCartoon::MobBrain_slime(s, now, dt)
{
    local t = s.t
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    if (s.state == "windup" || s.state == "recover")
    {
        DungeonCartoon.MobMelee(s, now, dt, tg)
        return
    }
    // (it hops: a burst forward, then a pause)
    local cyc = t.hop[0] + t.hop[1]
    local ph = (now - s.stateAt) % cyc
    local d = (tg.GetOrigin() - s.h.GetOrigin()).Length()
    if (d <= t.reach && now >= s.nextAttack)
    {
        DungeonCartoon.MobMelee(s, now, dt, tg)
        return
    }
    if (ph < t.hop[0])
    {
        DungeonCartoon.MobAnim(s, t.anim.move)
        DungeonCartoon.MobWalk(s, tg, dt)
    }
    else
        DungeonCartoon.MobAnim(s, t.anim.idle)
}

function DungeonCartoon::MobBrain_spider(s, now, dt)
{
    local t = s.t
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    local pos = s.h.GetOrigin()
    local to = tg.GetOrigin() - pos
    to.z = 0
    local d = to.Length()
    if (s.state == "crouch")
    {
        DungeonCartoon.MobFace(s, to)
        if (now - s.stateAt >= t.windup)
        {
            s.extra.dir <- (d > 1.0) ? to * (1.0 / d) : Vector(1, 0, 0)
            s.extra.hit <- false
            DungeonCartoon.MobState(s, "lunge", now)
        }
        return
    }
    if (s.state == "lunge")
    {
        if (now - s.stateAt >= t.lunge.time)
        {
            s.nextAttack = now + t.cooldown
            DungeonCartoon.MobState(s, "recover", now)
            return
        }
        local step = t.lunge.speed * dt
        if (DungeonCartoon.SummonPathClear(s.h, pos, s.extra.dir, step))
            s.h.SetAbsOrigin(pos + s.extra.dir * step)
        if (!s.extra.hit && d <= t.reach)
        {
            s.extra.hit = true
            DungeonCartoon.MobHurt(s, tg, t.damage, 160.0)
        }
        return
    }
    if (s.state == "recover" && now - s.stateAt < 0.5)
        return
    if (d <= t.lunge.range && d > 80.0 && now >= s.nextAttack && DungeonCartoon.ClearShot(pos + Vector(0, 0, 20), tg.GetCenter()))
    {
        // (crouches - the tell - then pounces)
        s.anim = ""
        DungeonCartoon.MobAnim(s, t.anim.attack)
        DungeonCartoon.MobState(s, "crouch", now)
        DungeonCartoon.BossGlow(pos + Vector(0, 0, 30), DungeonCartoon.MobCfg.elColor[s.el], 0.45, t.windup, 200)
        return
    }
    DungeonCartoon.MobState(s, "chase", now)
    DungeonCartoon.MobAnim(s, t.anim.move)
    DungeonCartoon.MobWalk(s, tg, dt, false, t.zigzag * sin(now * 4.0 + s.idx))
}

function DungeonCartoon::MobBrain_bat(s, now, dt)
{
    local t = s.t
    local tg = DungeonCartoon.MobTarget(s, now)
    local pos = s.h.GetOrigin()
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    if (s.state == "windup")
    {
        // (a screech, hovering - then the dive at where they were)
        if (now - s.stateAt >= t.windup)
        {
            s.extra.goal <- tg.GetOrigin() + Vector(0, 0, 40)
            s.extra.hit <- false
            DungeonCartoon.MobState(s, "dive", now)
        }
        return
    }
    if (s.state == "dive")
    {
        DungeonCartoon.MobFly(s, s.extra.goal, dt, t.dive)
        if (!s.extra.hit && (tg.GetCenter() - s.h.GetOrigin()).Length() <= t.reach)
        {
            s.extra.hit = true
            DungeonCartoon.MobHurt(s, tg, t.damage, 0.0)
        }
        if (now - s.stateAt >= 0.45 || (s.extra.goal - s.h.GetOrigin()).Length() < 10.0)
        {
            s.nextAttack = now + t.cooldown
            DungeonCartoon.MobState(s, "recover", now)
            s.anim = ""
            DungeonCartoon.MobAnim(s, t.anim.move)
        }
        return
    }
    // (circling over them)
    local a = now * 1.6 + s.idx
    local goal = tg.GetOrigin() + Vector(cos(a) * 140.0, sin(a) * 140.0, t.fly + 40.0 + 15.0 * sin(now * 3.0))
    DungeonCartoon.MobFly(s, goal, dt, s.cfg.speed)
    DungeonCartoon.MobAnim(s, t.anim.move)
    if (now >= s.nextAttack && (tg.GetOrigin() - pos).Length() < 260.0 && DungeonCartoon.ClearShot(pos, tg.GetCenter()))
    {
        DungeonCartoon.MobState(s, "windup", now)
        s.anim = ""
        DungeonCartoon.MobAnim(s, t.anim.attack)
        DungeonCartoon.BossGlow(pos, DungeonCartoon.MobCfg.elColor[s.el], 0.4, t.windup, 220)
    }
}

// keeps its distance (min..max), draws - a red line shows where - and shoots
function DungeonCartoon::MobRanged(s, now, dt, tg, fly)
{
    local t = s.t
    local r = t.ranged
    local pos = s.h.GetOrigin()
    local d = (tg.GetOrigin() - pos).Length()
    if (s.state == "draw")
    {
        DungeonCartoon.MobFace(s, tg.GetOrigin() - pos)
        if (now - s.stateAt >= r.draw)
        {
            local from = pos + Vector(0, 0, fly ? 10.0 : 50.0 * s.scale)
            local dir = s.extra.aim
            DungeonCartoon.MobShot(s, from, dir, r.speed, r.damage, r.color)
            s.nextAttack = now + t.cooldown
            DungeonCartoon.MobState(s, "recover", now)
        }
        return
    }
    if (s.state == "recover" && now - s.stateAt < 0.5)
        return
    local see = DungeonCartoon.ClearShot(pos + Vector(0, 0, 40), tg.GetCenter())
    if (see && d >= r.min * 0.7 && d <= r.max && now >= s.nextAttack)
    {
        // (the shot's line is set now and shown: step out of it)
        local from = pos + Vector(0, 0, fly ? 10.0 : 50.0 * s.scale)
        local aim = tg.GetCenter() - from
        aim = aim * (1.0 / aim.Length())
        s.extra.aim <- aim
        DungeonCartoon.BossLine(from, aim, (d < 700.0) ? d : 700.0, 60.0, r.draw)
        s.anim = ""
        DungeonCartoon.MobAnim(s, (t.anim != null) ? t.anim.attack : null)
        DungeonCartoon.MobState(s, "draw", now)
        return
    }
    DungeonCartoon.MobState(s, "chase", now)
    if (fly)
    {
        local a = now * 0.9 + s.idx
        local want = (d < r.min) ? r.min + 60.0 : ((d > r.max || !see) ? r.min + 100.0 : d)
        local goal = tg.GetOrigin() + Vector(cos(a) * want, sin(a) * want, t.fly)
        DungeonCartoon.MobFly(s, goal, dt, s.cfg.speed)
        DungeonCartoon.MobFace(s, tg.GetOrigin() - pos)
        return
    }
    if (d < r.min)
    {
        DungeonCartoon.MobAnim(s, t.anim.move)
        DungeonCartoon.MobWalk(s, tg, dt, true)
    }
    else if (d > r.max || !see)
    {
        DungeonCartoon.MobAnim(s, t.anim.move)
        DungeonCartoon.MobWalk(s, tg, dt)
    }
    else
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        DungeonCartoon.MobFace(s, tg.GetOrigin() - pos)
    }
}

function DungeonCartoon::MobBrain_archer(s, now, dt)
{
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, s.t.anim.idle)
        return
    }
    DungeonCartoon.MobRanged(s, now, dt, tg, false)
}

function DungeonCartoon::MobBrain_imp(s, now, dt)
{
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
        return
    DungeonCartoon.MobRanged(s, now, dt, tg, true)
}

// runs at the thickest crowd of humans, lights its fuse close to them, and blows up
function DungeonCartoon::MobBrain_goblin(s, now, dt)
{
    local t = s.t
    local b = t.bomb
    if (s.state == "fuse")
    {
        if (now - s.stateAt >= b.fuse)
        {
            DungeonCartoon.MobBlowUp(s)
            return
        }
        local tg = s.target
        if (tg != null && tg.IsValid() && tg.IsAlive())
        {
            s.cfg.speed = t.speed * 0.6
            DungeonCartoon.MobWalk(s, tg, dt)
        }
        return
    }
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    // (the human with the most other humans round them - once a second, from one list: round 42, the perf warning)
    local best = tg
    if (!("crowdAt" in s.extra) || now >= s.extra.crowdAt)
    {
        s.extra.crowdAt <- now + 1.0
        local hs = DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.MobCfg.wake)
        local bn = -1
        foreach (p in hs)
        {
            local o = p.GetOrigin()
            local n = 0
            foreach (q in hs)
                if ((q.GetOrigin() - o).LengthSqr() <= 62500.0)
                    n++
            if (n > bn)
            {
                bn = n
                best = p
            }
        }
    }
    s.target = best
    if ((best.GetOrigin() - s.h.GetOrigin()).Length() <= b.light)
    {
        DungeonCartoon.MobState(s, "fuse", now)
        s.anim = ""
        DungeonCartoon.MobAnim(s, t.anim.attack)
        DungeonCartoon.BossRing(s.h.GetOrigin(), b.radius, b.fuse, "255 120 30", 12, "creature")
        DungeonCartoon.BossGlow(s.h.GetOrigin() + Vector(0, 0, 60), "255 200 60", 0.6, b.fuse, 255)
        foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), b.radius + 200.0))
            DungeonCartoon.CenterMsg(p, "A GOBLIN'S FUSE IS LIT - GET AWAY!", 1.0)
        return
    }
    DungeonCartoon.MobAnim(s, t.anim.move)
    DungeonCartoon.MobWalk(s, best, dt)
}

function DungeonCartoon::MobBlowUp(s)
{
    if (s.dead)
        return
    local b = s.t.bomb
    local pos = s.h.GetOrigin() + Vector(0, 0, 20)
    DungeonCartoon.Fx(pos, "fireball_impact", 1.2)
    DungeonCartoon.Fx(pos, "shockwave", 1.2)
    foreach (p in DungeonCartoon.BossHumans(pos, b.radius))
        if (fabs(p.GetOrigin().z - pos.z) < 120.0 && DungeonCartoon.ClearShot(pos, p.GetCenter()))
            DungeonCartoon.MobHurt(s, p, b.damage, 260.0)
    // (it hurts the other creatures too)
    foreach (idx, o in DungeonCartoon.Mobs)
        if (o != s && !o.dead && o.h.IsValid() && (o.h.GetOrigin() - pos).Length() <= b.radius)
            o.hp -= b.npcDamage
    s.hp = 0.0
    DungeonCartoon.MobDie(s, true)
}

// ---------------------------------------------------------------------- hurt / down / gone
function DungeonCartoon::MobOnHurt(s, now)
{
    if (s.hp > 0.0 && now >= (("painAt" in s.extra) ? s.extra.painAt : 0.0))
    {
        s.extra.painAt <- now + DungeonCartoon.MobSoundCfg.painGap
        DungeonCartoon.MobSound(s, "pain")
    }
    if (s.kind == "imp" && s.hp > 0.0 && now >= (("blinkAt" in s.extra) ? s.extra.blinkAt : 0.0))
    {
        // (a puff of smoke - it's somewhere else)
        s.extra.blinkAt <- now + s.t.blink
        local pos = s.h.GetOrigin()
        DungeonCartoon.Fx(pos, "gnoll_spell", 0.6)
        foreach (a in [0, 120, 240, 60, 180, 300])
        {
            local r = (a + RandomInt(0, 40)) * 0.01745329
            local to = pos + Vector(cos(r) * 280.0, sin(r) * 280.0, 0)
            if (DungeonCartoon.ClearShot(pos, to))
            {
                s.h.SetAbsOrigin(to)
                DungeonCartoon.Fx(to, "gnoll_spell", 0.6)
                break
            }
        }
    }
}

// health gone: a grunt may collapse into a pile that rises again; anything else dies
function DungeonCartoon::MobDown(s, now)
{
    if (s.kind == "grunt" && s.state != "bones" && !("reassembled" in s.extra) && RandomFloat(0.0, 1.0) < s.t.reassemble.chance)
    {
        s.extra.reassembled <- true
        s.hp = 1.0
        s.lastHp = 1.0
        s.anim = ""
        DungeonCartoon.MobAnim(s, s.t.anim.death)
        DungeonCartoon.MobSound(s, "death")   // (round 42: the collapse sounds like its death)
        DungeonCartoon.MobState(s, "bones", now)
        DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 20), "sword_impact", 0.5)
        return
    }
    if (s.kind == "goblin")
    {
        DungeonCartoon.MobBlowUp(s)   // (shot before it got there: it blows up where it stands)
        return
    }
    DungeonCartoon.MobDie(s, true)
}

// (round 45 - the user, of the Treasure Goblin's "Loot for everyone near it": "Nothing actually spawns??") its loot on the
// floor round it: the Hoarder's things (heroes.nut HoardItems - floating, turning, glowing; a human walks over one to take
// it), `n` of them in a ring `ring` out (+ up to `spread`), never through a wall. items: how often each (out of the total).
DungeonCartoon.MobLootCfg <- {
    tgoblin = { n = 5, ring = 70.0, spread = 60.0, items = { bandages = 4, tonic = 3, flask = 2, charm = 1 } }
    mimic   = { n = 2, ring = 60.0, spread = 30.0, items = { bandages = 3, tonic = 2, flask = 2, charm = 1 } }
}

function DungeonCartoon::MobLoot(s, pos)
{
    if (!(s.kind in DungeonCartoon.MobLootCfg) || !("HoardItems" in DungeonCartoon) || !("human_hoarder" in DungeonCartoon.Models))
        return []
    local c = DungeonCartoon.MobLootCfg[s.kind]
    local humans = DungeonCartoon.BossHumans(pos, 4000.0)   // (whose they are: the humans' - any of them can take one)
    if (humans.len() == 0)
        return []
    local rm = DungeonCartoon.Models.human_hoarder.rummage
    local total = 0
    foreach (k, w in c.items)
        total += w
    local out = []
    local from = pos + Vector(0, 0, 40)
    local a0 = RandomFloat(0.0, 360.0)
    for (local i = 0; i < c.n; i++)
    {
        local r = RandomInt(1, total), id = null
        foreach (k, w in c.items)
        {
            r -= w
            if (id == null && r <= 0)
                id = k
        }
        local a = (a0 + i * 360.0 / c.n) * 0.0174533
        local to = from + Vector(cos(a), sin(a), 0) * (c.ring + RandomFloat(0.0, c.spread))
        local fr = DC_TraceLine(from, to, s.h)
        local p = from + (to - from) * ((fr < 1.0) ? fr * 0.7 : 1.0)   // (short of a wall)
        local down = DC_TraceLine(p, p - Vector(0, 0, 400), s.h)
        p = p - Vector(0, 0, 400.0 * down - 2.0)
        DungeonCartoon.MobSoon(DungeonCartoon.MobLootOne(id, p, humans[0], rm))   // (one a tick - MobSoon)
        out.append(id)
    }
    DungeonCartoon.Fx(from, "dc_dust_puff", 0.6)
    return out
}

function DungeonCartoon::MobLootOne(id, p, owner, rm)
{
    return function() { DungeonCartoon.SpawnHoardItem(id, p, owner.IsValid() ? owner : DungeonCartoon.BossHumans(p, 99999.0).top(), rm) }
}

// (round 45 - the user: "SCRIPT PERF WARNING --- MobThink ran long at 16.279270ms") what a creature's death, split or
// chant makes - other creatures, its loot - is made a little at a time, one a tick (EffectThink: 0.03s), not every
// entity of it in the think that ran it
DC_EveryRound(function() { DungeonCartoon.MobQueue <- []; DungeonCartoon.MobQueueRunner <- null })
function DungeonCartoon::MobSoon(fn)
{
    DungeonCartoon.MobQueue.append(fn)
    local r = DungeonCartoon.MobQueueRunner
    if (r != null && r.IsValid())
        return
    DungeonCartoon.MobQueueRunner = DungeonCartoon.RunOverTime(Vector(0, 0, 0), 60.0, {}, function(v) {
        local q = DungeonCartoon.MobQueue
        if (q.len() == 0)
        {
            DungeonCartoon.MobQueueRunner = null
            return false
        }
        local f = q.remove(0)
        try { f() } catch (err) { printl("[DC] MobSoon: " + err) }
        return true
    })
}

function DungeonCartoon::MobSpawnSoon(kind, pos, el, room, small = false)
{
    DungeonCartoon.MobSoon(function() { DungeonCartoon.MobSpawn(kind, pos, el, room, small) })
}

function DungeonCartoon::MobDie(s, killed)
{
    if (s.dead)
        return
    s.dead = true
    s.dying = true
    if (s.idx in DungeonCartoon.Summons)
        delete DungeonCartoon.Summons[s.idx]
    if (s.idx in DungeonCartoon.Mobs)
        delete DungeonCartoon.Mobs[s.idx]
    local pos = s.h.IsValid() ? s.h.GetOrigin() : Vector(0, 0, 0)
    if (killed)
    {
        DungeonCartoon.MobSound(s, "death")
        DungeonCartoon.MobOnDeath(s, pos)
        if ("heal" in s.t)
        {
            // (round 41: the mimic, the cube, the treasure goblin - loot for the humans near)
            DungeonCartoon.Fx(pos + Vector(0, 0, 40), "fulgor", 1.0)
            foreach (p in DungeonCartoon.BossHumans(pos, ("healRange" in s.t) ? s.t.healRange : 220.0))
            {
                DungeonCartoon.HealPlayer(p, s.t.heal)
                DungeonCartoon.CenterMsg(p, "+" + s.t.heal + " health - loot!", 1.2)
            }
            DungeonCartoon.MobLoot(s, pos)
            if (s.kind == "tgoblin")
                DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700The Treasure Goblin burst! \x07FFFFFFIts loot is on the floor - grab it!")
        }
        if (s.kind == "slime" && !s.small)
            for (local i = 0; i < s.t.split.n; i++)
                DungeonCartoon.MobSpawnSoon("slime", pos + Vector(RandomFloat(-40, 40), RandomFloat(-40, 40), 0), s.el, s.room, true)
        if ("BestiaryCredit" in DungeonCartoon)
            DungeonCartoon.BestiaryCredit(s.kind, s.el, s.elite)
        if ("GoldDrop" in DungeonCartoon)
            DungeonCartoon.GoldDrop(s, pos)   // (2026-12-21: gold for every human - achievements.nut, not a boss's creature)
    }
    if (s.glow != null && s.glow.IsValid())
        s.glow.Kill()
    DungeonCartoon.GlowsOff(s.h)   // (round 45: any other glow on it - they'd float on where it fell)
    if (s.h.IsValid())
    {
        if (s.t.anim != null)
        {
            s.h.AcceptInput("SetAnimation", s.t.anim.death, null, null)
            if (!("noPose" in s.t))   // (2026-12-10: a present has no death_pose)
                s.h.AcceptInput("SetDefaultAnimation", "death_pose", null, null)
        }
        EntFireByHandle(s.h, "Kill", "", (s.t.anim != null) ? 2.0 : 0.3, null, null)
    }
}

// quietly (nobody near): no death effects, no credit
function DungeonCartoon::MobRemove(s)
{
    if (s.dead)
        return
    s.dead = true
    if (s.idx in DungeonCartoon.Summons)
        delete DungeonCartoon.Summons[s.idx]
    if (s.idx in DungeonCartoon.Mobs)
        delete DungeonCartoon.Mobs[s.idx]
    if (s.glow != null && s.glow.IsValid())
        s.glow.Kill()
    DungeonCartoon.GlowsOff(s.h)   // (round 45: any other glow on it - they'd float on where it fell)
    if (s.h.IsValid())
        s.h.Kill()
}

// what dying does, by element
function DungeonCartoon::MobOnDeath(s, pos)
{
    local c = DungeonCartoon.MobCfg
    if (s.small)
        return
    if (s.el == "poison")
        DungeonCartoon.MobPatch(pos, c.poison.puddle, c.poison.puddleLife, c.poison.puddleDamage, c.elColor.poison, "gnoll_spell")
    else if (s.el == "lava")
        DungeonCartoon.MobPatch(pos, c.lava.patch, c.lava.patchLife, c.lava.patchDamage, c.elColor.lava, "fuego_area")
    else if (s.el == "frost")
    {
        DungeonCartoon.Fx(pos + Vector(0, 0, 20), "frostbolt_impact", 0.8)
        foreach (p in DungeonCartoon.BossHumans(pos, c.frost.burst))
            DungeonCartoon.MobSlow(p, c.frost.burstSlow, c.frost.slowTime)
    }
    else if (s.el == "gold")
    {
        DungeonCartoon.Fx(pos + Vector(0, 0, 30), "fulgor", 0.8)
        if (RandomFloat(0.0, 1.0) < c.gold.healChance)
            foreach (p in DungeonCartoon.BossHumans(pos, c.gold.healRadius))
            {
                DungeonCartoon.HealPlayer(p, c.gold.heal)
                DungeonCartoon.CenterMsg(p, "+" + c.gold.heal + " - gold from the fallen!", 1.0)
            }
    }
    else if (s.el == "hell")
    {
        // (a red flash - then it bursts: don't stand on the corpse)
        DungeonCartoon.BossRing(pos, c.hell.blast, c.hell.blastDelay, c.elColor.hell, 10, "creature")
        DungeonCartoon.Later(c.hell.blastDelay, DungeonCartoon.MobHellBlast(pos))
    }
}

function DungeonCartoon::MobHellBlast(pos)
{
    return function() {
        local c = DungeonCartoon.MobCfg
        DungeonCartoon.Fx(pos + Vector(0, 0, 20), "fireball_impact", 1.0)
        foreach (p in DungeonCartoon.BossHumans(pos, c.hell.blast))
            if (fabs(p.GetOrigin().z - pos.z) < 100.0)
                p.TakeDamage(c.hell.blastDamage, 0, null)
    }
}


// ================================================================================ (round 41) waves 2 and 3
// a hit it shrugs off (summons.nut DamageSummon asks): mist (a ghost), underground (the worm), shut (the wall eye), stone
// (a perched gargoyle), a raised shield from the front (the knight)
function DungeonCartoon::MobBlocks(s, attacker)
{
    local st = s.state
    if ((s.kind == "ghost" && st == "mist") || (s.kind == "worm" && (st == "under" || st == "mark")) || (s.kind == "walleye" && st == "closed")
        || (s.kind == "gargoyle" && (st == "perch" || st == "stone")))
        return true
    if (s.kind == "knight" && st != "exposed" && st != "charge" && attacker != null && attacker.IsValid())
    {
        local d = attacker.GetOrigin() - s.h.GetOrigin()
        d.z = 0
        local l = d.Length()
        local fw = Vector(cos(s.yaw * 0.01745329), sin(s.yaw * 0.01745329), 0)
        if (l > 1.0 && (d.x * fw.x + d.y * fw.y) / l > 0.35)
        {
            if (attacker.GetClassname() == "player" && Time() >= (("blockMsg" in s.extra) ? s.extra.blockMsg : 0.0))
            {
                s.extra.blockMsg <- Time() + 2.0
                DungeonCartoon.CenterMsg(attacker, "BLOCKED - hit it from the side or behind!", 1.2)
                DungeonCartoon.Fx(s.h.GetOrigin() + fw * 30.0 + Vector(0, 0, 50), "sword_impact", 0.3)
            }
            return true
        }
    }
    return false
}

function DungeonCartoon::MobBrain_mimic(s, now, dt)
{
    local t = s.t
    local tg = DungeonCartoon.MobTarget(s, now)
    if (s.state == "idle" || s.state == "twitched")
    {
        // (a chest - until someone comes close: a twitch, then it wakes)
        if (tg == null)
            return
        local d = (tg.GetOrigin() - s.h.GetOrigin()).Length()
        if (s.hits > 0 || d <= t.wake)
        {
            DungeonCartoon.MobState(s, "chase", now)
            s.nextAttack = now + 0.3
            return
        }
        if (s.state == "idle" && d <= t.notice)
        {
            DungeonCartoon.MobState(s, "twitched", now)
            s.anim = ""
            DungeonCartoon.MobAnim(s, t.anim.twitch)
        }
        return
    }
    if (tg == null)
        return
    DungeonCartoon.MobMelee(s, now, dt, tg)
}

function DungeonCartoon::MobBrain_ghost(s, now, dt)
{
    local t = s.t
    // (solid / mist by turns: only solid can it be hurt)
    local cyc = t.solidFor + t.mistFor
    local mist = ((now - s.stateAt) % cyc) >= t.solidFor
    if (s.state != "mist" && s.state != "solid")
        DungeonCartoon.MobState(s, "solid", now)
    local want = mist ? "mist" : "solid"
    if (("phase" in s.extra) ? s.extra.phase != want : true)
    {
        s.extra.phase <- want
        s.h.AcceptInput("Alpha", mist ? "60" : "230", null, null)
    }
    s.state = want
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
        return
    // (it drifts straight at them - through walls)
    local goal = tg.GetOrigin() + Vector(0, 0, t.fly)
    local pos = s.h.GetOrigin()
    local d = goal - pos
    local l = d.Length()
    if (l > 30.0)
    {
        local step = s.cfg.speed * dt
        s.h.SetAbsOrigin(pos + d * ((step < l ? step : l) / l))
        DungeonCartoon.MobFace(s, Vector(d.x, d.y, 0))
    }
    if (l <= t.drainRange && now >= (("drainAt" in s.extra) ? s.extra.drainAt : 0.0))
    {
        s.extra.drainAt <- now + 1.0
        DungeonCartoon.MobHurt(s, tg, t.drain, 0.0)
    }
}

function DungeonCartoon::MobBrain_acolyte(s, now, dt)
{
    local t = s.t
    if (s.state == "chant")
    {
        if (s.hits > s.extra.chantHits)
        {
            DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 60), "sword_impact", 0.4)
            DungeonCartoon.MobState(s, "recover", now)   // (interrupted)
            return
        }
        if (now - s.stateAt >= t.chant)
        {
            local pos = s.h.GetOrigin()
            DungeonCartoon.MobSpawnSoon("grunt", pos + Vector(RandomFloat(-60, 60), RandomFloat(-60, 60), 0), s.el, s.room)
            DungeonCartoon.MobState(s, "recover", now)
        }
        return
    }
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    // shields on the creatures round it
    if (now >= (("shieldAt" in s.extra) ? s.extra.shieldAt : now + 2.0))
    {
        s.extra.shieldAt <- now + t.shieldEvery
        local n = 0
        foreach (idx, o in DungeonCartoon.Mobs)
        {
            if (o == s || o.dead || !o.h.IsValid() || n >= 3 || (o.h.GetOrigin() - s.h.GetOrigin()).Length() > t.shieldRange)
                continue
            o.shield <- t.shield
            local g = DungeonCartoon.BossGlow(o.h.GetOrigin() + Vector(0, 0, 40), "170 90 255", 0.8, 6.0, 140)
            if (g != null)
                g.AcceptInput("SetParent", "!activator", o.h, null)
            n++
        }
    }
    if (!("shieldAt" in s.extra))
        s.extra.shieldAt <- now + 2.0
    // raises a grunt (a chant - hit it to stop it)
    if (now >= (("raiseAt" in s.extra) ? s.extra.raiseAt : now + 4.0) && DungeonCartoon.MobAlive() < DungeonCartoon.MobCfg.maxAlive)
    {
        s.extra.raiseAt <- now + t.raiseEvery
        s.extra.chantHits <- s.hits
        DungeonCartoon.MobState(s, "chant", now)
        s.anim = ""
        DungeonCartoon.MobAnim(s, t.anim.attack)
        DungeonCartoon.BossRing(s.h.GetOrigin(), 80.0, t.chant, "170 90 255", 8, "creature")
        return
    }
    if (!("raiseAt" in s.extra))
        s.extra.raiseAt <- now + 4.0
    DungeonCartoon.MobRanged(s, now, dt, tg, false)
}

function DungeonCartoon::MobBrain_gargoyle(s, now, dt)
{
    local t = s.t
    if (s.state == "idle" || s.state == "perch")
    {
        // (a statue on its perch - until someone passes under it)
        if (s.state != "perch")
        {
            DungeonCartoon.MobState(s, "perch", now)
            s.anim = ""
            DungeonCartoon.MobAnim(s, t.anim.perch)
        }
        local pos = s.h.GetOrigin()
        foreach (p in DungeonCartoon.BossHumans(pos, t.wakeRange))
        {
            s.target = p
            DungeonCartoon.MobState(s, "recover", now)
            s.nextAttack = now
            DungeonCartoon.Fx(pos + Vector(0, 0, 40), "dc_dust_puff", 0.6)
            return
        }
        return
    }
    if (s.state == "stone")
    {
        if (now - s.stateAt >= t.stoneFor)
            DungeonCartoon.MobState(s, "recover", now)
        return
    }
    local was = s.state
    DungeonCartoon.MobBrain_bat(s, now, dt)
    if (was == "dive" && s.state == "recover")
    {
        DungeonCartoon.MobState(s, "stone", now)   // (after a dive: stone a moment - hits bounce off)
        DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 30), "dc_dust_puff", 0.5)
    }
}

function DungeonCartoon::MobBrain_golem(s, now, dt)
{
    local t = s.t
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    local pos = s.h.GetOrigin()
    local d = (tg.GetOrigin() - pos).Length()
    if (s.state == "slam")
    {
        if (now - s.stateAt >= t.windup)
        {
            DungeonCartoon.Fx(pos + Vector(0, 0, 10), "shockwave", 1.0)
            foreach (p in DungeonCartoon.BossHumans(pos, t.reach))
                if ((p.GetFlags() & FL_ONGROUND) && fabs(p.GetOrigin().z - pos.z) < 80.0)   // (jump it)
                    DungeonCartoon.MobHurt(s, p, t.damage, t.push)
            s.nextAttack = now + t.cooldown
            DungeonCartoon.MobState(s, "recover", now)
        }
        return
    }
    if (s.state == "recover" && now - s.stateAt < 0.6)
        return
    if (d <= t.reach * 0.8 && now >= s.nextAttack)
    {
        DungeonCartoon.MobState(s, "slam", now)
        s.anim = ""
        DungeonCartoon.MobAnim(s, t.anim.attack)
        DungeonCartoon.BossRing(pos, t.reach, t.windup, DungeonCartoon.MobCfg.elColor[s.el], 14, "creature")
        return
    }
    local b = t.boulder
    if (d >= b.min && now >= (("boulderAt" in s.extra) ? s.extra.boulderAt : 0.0) && DungeonCartoon.ClearShot(pos + Vector(0, 0, 80), tg.GetCenter()))
    {
        s.extra.boulderAt <- now + b.every
        local from = pos + Vector(0, 0, 90 * s.scale)
        local aim = tg.GetCenter() - from
        DungeonCartoon.MobShot(s, from, aim * (1.0 / aim.Length()), b.speed, b.damage, "150 120 90", 1600.0)
    }
    DungeonCartoon.MobState(s, "chase", now)
    DungeonCartoon.MobAnim(s, t.anim.move)
    DungeonCartoon.MobWalk(s, tg, dt)
}

function DungeonCartoon::MobBrain_shroom(s, now, dt)
{
    local t = s.t
    local pos = s.h.GetOrigin()
    if (s.state == "swell")
    {
        if (now - s.stateAt >= t.swell)
        {
            local c = t.cloud
            DungeonCartoon.MobPatch(pos, c.radius, c.life, c.damage, DungeonCartoon.MobCfg.elColor[s.el], "gnoll_spell")
            s.nextAttack = now + t.cooldown
            DungeonCartoon.MobState(s, "idle", now)
        }
        return
    }
    if (now < s.nextAttack)
        return
    foreach (p in DungeonCartoon.BossHumans(pos, t.range))
    {
        DungeonCartoon.MobState(s, "swell", now)
        s.anim = ""
        DungeonCartoon.MobAnim(s, t.anim.attack)
        return
    }
}

function DungeonCartoon::MobBrain_walleye(s, now, dt)
{
    local t = s.t
    local pos = s.h.GetOrigin()
    if (s.state == "idle" || s.state == "closed")
    {
        if (s.state == "idle")
        {
            DungeonCartoon.MobState(s, "closed", now)
            s.anim = ""
            DungeonCartoon.MobAnim(s, t.anim.closed)
        }
        if (now - s.stateAt >= t.closedFor)
        {
            DungeonCartoon.MobState(s, "open", now)
            s.anim = ""
            DungeonCartoon.MobAnim(s, t.anim.move)
        }
        return
    }
    if (s.state == "lock")
    {
        if (now - s.stateAt >= t.lock)
        {
            // the beam: whoever is still in its line
            local a = s.extra.from, dir = s.extra.dir, len = s.extra.len
            foreach (p in DungeonCartoon.BossHumans(a, len + 40.0))
            {
                local o = p.GetCenter() - a
                local k = o.x * dir.x + o.y * dir.y + o.z * dir.z
                if (k < 0.0 || k > len)
                    continue
                local off = o - dir * k
                if (off.Length() <= t.beam.width)
                    DungeonCartoon.MobHurt(s, p, t.beam.damage, 0.0)
            }
            DungeonCartoon.BossLine(a, dir, len, 40.0, 0.3)
            DungeonCartoon.MobState(s, "idle", now)
        }
        return
    }
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null || (tg.GetOrigin() - pos).Length() > t.range)
        return
    local from = pos + Vector(0, 0, 50 * s.scale)
    if (!DungeonCartoon.ClearShot(from, tg.GetCenter()))
        return
    // (its stare locks on: the line shows where the beam goes)
    local aim = tg.GetCenter() - from
    local l = aim.Length()
    s.extra.from <- from
    s.extra.dir <- aim * (1.0 / l)
    s.extra.len <- DC_TraceLine(from, from + s.extra.dir * t.range, s.h) * t.range
    DungeonCartoon.BossLine(from, s.extra.dir, s.extra.len, 50.0, t.lock)
    DungeonCartoon.MobState(s, "lock", now)
    s.anim = ""
    DungeonCartoon.MobAnim(s, t.anim.attack)
}

function DungeonCartoon::MobBrain_rat(s, now, dt)
{
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, s.t.anim.idle)
        return
    }
    // (several on one human: they slow them)
    if ((tg.GetOrigin() - s.h.GetOrigin()).Length() < 90.0)
    {
        local n = 0
        foreach (idx, o in DungeonCartoon.Mobs)
            if (o.kind == "rat" && !o.dead && o.h.IsValid() && (o.h.GetOrigin() - tg.GetOrigin()).Length() < 90.0)
                n++
        if (n >= 2)
            DungeonCartoon.MobSlow(tg, s.t.swarmSlow, 0.5)
    }
    DungeonCartoon.MobMelee(s, now, dt, tg, 0.4 * sin(now * 6.0 + s.idx))
}

function DungeonCartoon::MobBrain_banshee(s, now, dt)
{
    local t = s.t
    local pos = s.h.GetOrigin()
    if (s.state == "inhale")
    {
        if (now - s.stateAt >= t.inhale)
        {
            local c = t.scream
            DungeonCartoon.Fx(pos + Vector(0, 0, 60), "shockwave", 1.0)
            foreach (p in DungeonCartoon.BossHumans(pos, c.radius))
                if (fabs(p.GetOrigin().z - pos.z) < 140.0 && DungeonCartoon.MobHurt(s, p, c.damage, c.push))
                    DungeonCartoon.MobSlow(p, c.slow, c.slowTime)
            // (then it fades - and is somewhere else)
            foreach (a in [0, 72, 144, 216, 288])
            {
                local r = (a + RandomInt(0, 50)) * 0.01745329
                local to = pos + Vector(cos(r) * t.blink, sin(r) * t.blink, 0)
                if (DungeonCartoon.ClearShot(pos, to))
                {
                    s.h.SetAbsOrigin(to)
                    DungeonCartoon.Fx(to + Vector(0, 0, 40), "gnoll_spell", 0.6)
                    break
                }
            }
            s.nextAttack = now + t.cooldown
            DungeonCartoon.MobState(s, "recover", now)
        }
        return
    }
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
        return
    local d = (tg.GetOrigin() - pos).Length()
    if (now >= s.nextAttack && d <= t.scream.radius * 0.9)
    {
        DungeonCartoon.MobState(s, "inhale", now)
        s.anim = ""
        DungeonCartoon.MobAnim(s, t.anim.attack)
        DungeonCartoon.BossRing(pos, t.scream.radius, t.inhale, DungeonCartoon.MobCfg.elColor[s.el], 16, "creature")
        return
    }
    local a = now * 0.7 + s.idx
    local want = (now >= s.nextAttack) ? t.scream.radius * 0.6 : t.keep[1]
    DungeonCartoon.MobFly(s, tg.GetOrigin() + Vector(cos(a) * want, sin(a) * want, t.fly), dt, s.cfg.speed)
    DungeonCartoon.MobFace(s, tg.GetOrigin() - pos)
}

function DungeonCartoon::MobBrain_worm(s, now, dt)
{
    local t = s.t
    local pos = s.h.GetOrigin()
    if (s.state == "idle")
    {
        DungeonCartoon.MobState(s, "under", now)
        s.h.AcceptInput("Disable", "", null, null)
    }
    if (s.state == "under")
    {
        local tg = DungeonCartoon.MobTarget(s, now)
        if (tg == null)
            return
        // (a trail of dust through the floor toward them)
        local goal = tg.GetOrigin()
        local d = goal - pos
        d.z = 0
        local l = d.Length()
        if (now >= (("dustAt" in s.extra) ? s.extra.dustAt : 0.0))
        {
            s.extra.dustAt <- now + 0.3
            DungeonCartoon.Fx(pos + Vector(0, 0, 4), "dc_dust_puff", 0.5)
        }
        if (l <= 40.0)
        {
            DungeonCartoon.MobState(s, "mark", now)
            DungeonCartoon.BossRing(pos, t.radius, t.mark, DungeonCartoon.MobCfg.elColor[s.el], 12, "creature")
            return
        }
        local wish = d * (1.0 / l)
        local step = s.cfg.speed * dt
        if (DungeonCartoon.SummonPathClear(s.h, pos, wish, step))
            s.h.SetAbsOrigin(pos + wish * ((step < l) ? step : l))
        return
    }
    if (s.state == "mark")
    {
        if (now - s.stateAt >= t.mark)
        {
            s.h.AcceptInput("Enable", "", null, null)
            s.anim = ""
            DungeonCartoon.MobAnim(s, t.anim.rise)
            DungeonCartoon.Fx(pos + Vector(0, 0, 10), "dc_dust_puff", 1.0)
            foreach (p in DungeonCartoon.BossHumans(pos, t.radius))
                if (fabs(p.GetOrigin().z - pos.z) < 60.0 && DungeonCartoon.MobHurt(s, p, t.damage, 0.0))
                    p.SetAbsVelocity(p.GetAbsVelocity() + Vector(0, 0, t.launch))
            DungeonCartoon.MobState(s, "up", now)
        }
        return
    }
    if (s.state == "up")
    {
        if (now - s.stateAt >= t.upFor)
        {
            s.anim = ""
            DungeonCartoon.MobAnim(s, t.anim.sink)
            DungeonCartoon.MobState(s, "sinking", now)
        }
        else if (now - s.stateAt > 0.5)
            DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    if (s.state == "sinking" && now - s.stateAt >= 0.5)
    {
        s.h.AcceptInput("Disable", "", null, null)
        DungeonCartoon.MobState(s, "under", now)
    }
}

function DungeonCartoon::MobBrain_knight(s, now, dt)
{
    local t = s.t
    local c = t.charge
    local pos = s.h.GetOrigin()
    if (s.state == "brace")
    {
        if (now - s.stateAt >= c.windup)
        {
            DungeonCartoon.MobState(s, "charge", now)
            s.extra.hit <- {}
        }
        return
    }
    if (s.state == "charge")
    {
        if (now - s.stateAt >= c.time)
        {
            DungeonCartoon.MobState(s, "exposed", now)   // (its guard down a moment)
            return
        }
        local step = c.speed * dt
        if (DungeonCartoon.SummonPathClear(s.h, pos, s.extra.dir, step))
            s.h.SetAbsOrigin(pos + s.extra.dir * step)
        else
        {
            DungeonCartoon.MobState(s, "exposed", now)
            return
        }
        foreach (p in DungeonCartoon.BossHumans(pos, 70.0))
            if (!(p in s.extra.hit))
            {
                s.extra.hit[p] <- true
                DungeonCartoon.MobHurt(s, p, c.damage, c.push)
            }
        return
    }
    if (s.state == "exposed" && now - s.stateAt < c.open)
        return
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    local to = tg.GetOrigin() - pos
    to.z = 0
    local d = to.Length()
    if (d >= c.min && d <= c.max && now >= (("chargeAt" in s.extra) ? s.extra.chargeAt : now + 3.0) && DungeonCartoon.ClearShot(pos + Vector(0, 0, 40), tg.GetCenter()))
    {
        s.extra.chargeAt <- now + c.every
        s.extra.dir <- to * (1.0 / d)
        DungeonCartoon.MobFace(s, to)
        DungeonCartoon.MobState(s, "brace", now)
        DungeonCartoon.BossGlow(pos + Vector(0, 0, 60), DungeonCartoon.MobCfg.elColor[s.el], 0.6, c.windup, 220)
        DungeonCartoon.BossLine(pos + Vector(0, 0, 10), s.extra.dir, c.speed * c.time, 60.0, c.windup)
        return
    }
    if (!("chargeAt" in s.extra))
        s.extra.chargeAt <- now + 3.0
    if (s.state == "exposed")
        DungeonCartoon.MobState(s, "chase", now)
    DungeonCartoon.MobMelee(s, now, dt, tg)
}

function DungeonCartoon::MobBrain_cube(s, now, dt)
{
    local t = s.t
    local e = t.engulf
    local tg = DungeonCartoon.MobTarget(s, now)
    local pos = s.h.GetOrigin()
    // (inside it: slowed, stung)
    foreach (p in DungeonCartoon.BossHumans(pos, e.range))
    {
        DungeonCartoon.MobSlow(p, e.slow, 0.6)
        if (now >= (("stingAt" in s.extra) ? s.extra.stingAt : 0.0))
        {
            s.extra.stingAt <- now + e.every
            DungeonCartoon.MobHurt(s, p, e.damage, 0.0)
        }
    }
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    DungeonCartoon.MobAnim(s, t.anim.move)
    DungeonCartoon.MobWalk(s, tg, dt)
}

function DungeonCartoon::MobBrain_tgoblin(s, now, dt)
{
    local t = s.t
    local tg = DungeonCartoon.MobTarget(s, now)
    if (tg == null)
    {
        DungeonCartoon.MobAnim(s, t.anim.idle)
        return
    }
    if (!("seen" in s.extra))
    {
        s.extra.seen <- now
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700A TREASURE GOBLIN! \x07FFFFFFCatch it before it escapes!")
    }
    if (now - s.extra.seen >= t.escape)
    {
        // (a portal - gone with its loot)
        DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 40), "vorti3", 1.0)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AAAAAAThe Treasure Goblin escaped with its loot.")
        DungeonCartoon.MobRemove(s)
        return
    }
    DungeonCartoon.MobAnim(s, t.anim.move)
    DungeonCartoon.MobWalk(s, tg, dt, true)
}

function DungeonCartoon::MobBrain_hound(s, now, dt)
{
    DungeonCartoon.MobBrain_spider(s, now, dt)
}

// a creature's spot on a wall (the wall eye): the nearest wall within 500 at eye height - looking out from it; null: none
function DungeonCartoon::MobWallSpot(pos)
{
    local best = null
    local bd = 500.0
    foreach (a in [0, 45, 90, 135, 180, 225, 270, 315])
    {
        local r = a * 0.01745329
        local dir = Vector(cos(r), sin(r), 0)
        local from = pos + Vector(0, 0, 90)
        local f = DC_TraceLine(from, from + dir * 500.0, null)
        if (f < 1.0 && f * 500.0 < bd)
        {
            bd = f * 500.0
            best = [from + dir * (bd - 10.0), a + 180.0]
        }
    }
    return best
}

// ---------------------------------------------------------------------- the Bestiary (round 41 - the user: "a new table labeled
// bestiary ... shows all NPCs but only shows if the human have been alive once the specific NPC was killed", "with a menu")
// Every human alive when a creature is slain learns it (anywhere on the map): its page opens for them at the Hall's
// Bestiary table (achievements.nut AchMenuShow "best"), saved with their achievements (r.best). The menu's order:
DungeonCartoon.BestiaryList <- ["bat", "slime", "spider", "grunt", "archer", "goblin", "ghoul", "imp",
                                 "mimic", "ghost", "acolyte", "gargoyle", "golem", "shroom", "walleye", "rat", "banshee", "worm", "knight", "cube",
                                 "tgoblin", "hound"]

// (2026-12-12 - the user: the Bestiary by sub-category, for fewer megabytes - option B) its first screen: these five
// (one picture each, the chosen one highlighted - bestcat_<c>); a category opens on its creatures: a page each it knows
// (bestpage_<BestiaryList index>, half size), one shared "???" page a category for the rest (bestunk_<c>). The list of
// names, the counts and the numbers are live text (each player's own). bestiary_render.py reads this table (keep each
// entry on one line). Every BestiaryList creature in exactly one.
DungeonCartoon.BestiaryCats <- [
    { name = "BEASTS", label = "Beasts", blurb = "Things with teeth, wings and too many legs.", kinds = ["bat", "spider", "rat", "worm", "hound"] }
    { name = "UNDEAD", label = "Undead", blurb = "The dungeon's dead don't stay down.", kinds = ["grunt", "archer", "ghoul", "ghost", "banshee", "knight"] }
    { name = "GOBLINS & FIENDS", label = "Goblins & Fiends", blurb = "Bombs, loot, fire - and the ones who call them.", kinds = ["goblin", "tgoblin", "imp", "acolyte"] }
    { name = "OOZES & ODDITIES", label = "Oozes & Oddities", blurb = "Squishy, spore-y, staring.", kinds = ["slime", "cube", "shroom", "walleye"] }
    { name = "CONSTRUCTS & TRICKSTERS", label = "Constructs & Tricksters", blurb = "Stone, steel - and a chest that bites.", kinds = ["golem", "gargoyle", "mimic"] }
    { name = "STAGE BOSSES", label = "Stage Bosses", blurb = "The ones waiting at the end of each stage.", boss = true, kinds = ["unarmed", "onehand", "dual", "frost", "knight", "clanker", "demon"] }
    { name = "SECRET BOSSES", label = "Secret Bosses", blurb = "Found only behind the hidden lairs.", boss = true, kinds = ["broodmother", "drowned_lich", "frost_witch", "ember_wyrm", "mimic_king", "hollow_knight", "snowbeast", "duet", "orc_warchief"] }
]

// (2026-12-21 - the user: "We dont really have a way to see which bosses you defeated from the beastiary") the two boss
// categories above: a boss's page opens once you were there when it fell (the same as its achievement - and earlier
// falls count through it), r.best["b_<kind>"].k = how many times since. The Clockwork Duet is one entry: both down.
DungeonCartoon.BestiaryBossCfg <- {
    names = { unarmed = "The Bone Colossus", onehand = "The Headsman", dual = "The Twin-Fang Warlord", frost = "The Frost Golem",
              knight = "The Black Knight", clanker = "The Clanker", demon = "The Demon Lord", broodmother = "The Broodmother",
              drowned_lich = "The Drowned Lich", frost_witch = "The Frost Witch", ember_wyrm = "The Ember Wyrm", mimic_king = "The Mimic King",
              hollow_knight = "The Hollow Knight", snowbeast = "The Snowbeast", duet = "Tick & Tock",
              orc_warchief = "The Orc Warchief" }
    // the achievements that mean "was there when it fell" (an old save's falls)
    ach   = { unarmed = ["boss_unarmed"], onehand = ["boss_onehand"], dual = ["boss_dual"], frost = ["boss_frost"], knight = ["boss_knight"],
              clanker = ["boss_clanker"], demon = ["boss_demon"], broodmother = ["boss_broodmother"], drowned_lich = ["boss_drowned_lich"],
              frost_witch = ["boss_frost_witch"], ember_wyrm = ["boss_ember_wyrm"], mimic_king = ["boss_mimic_king"],
              hollow_knight = ["boss_hollow_knight"], snowbeast = ["boss_snowbeast"], duet = ["fullcharge", "knightboss"],
              orc_warchief = ["boss_orc_warchief"] }
    where = { unarmed = "THE CRYPT", onehand = "THE CRYPT", dual = "THE CRYPT", frost = "FROST KEEP", knight = "EMBER KEEP",
              clanker = "GOLDEN VAULT", demon = "THE RIFT", broodmother = "A SPIDER NEST'S LAIR", drowned_lich = "THE CRYPT'S OSSUARY",
              frost_witch = "THE FROZEN GARDEN", ember_wyrm = "EMBER KEEP'S VENTS", mimic_king = "THE GOLDEN VAULT'S HOARD",
              hollow_knight = "THE HALL OF EMPTY ARMOUR", snowbeast = "THE FROZEN GARDEN", duet = "THE HALL OF EMPTY ARMOUR",
              orc_warchief = "THE HALL OF EMPTY ARMOUR" }
}

// a boss's Bestiary kind (the Duet's two robots are one)
function DungeonCartoon::BestiaryBossKind(kind)
{
    if (kind == "duet_tock" || kind == "duet_tick")
        return "duet"
    return (kind in DungeonCartoon.BestiaryBossCfg.names) ? kind : null
}

function DungeonCartoon::BestiaryIsBoss(kind) { return kind in DungeonCartoon.BestiaryBossCfg.names }

// how many bosses the Bestiary has (both categories)
function DungeonCartoon::BestiaryBossCount() { return DungeonCartoon.BestiaryBossCfg.names.len() }
DungeonCartoon.BestiaryStages <- [["1", "The Crypt"], ["2", "Frost Keep"], ["3", "Ember Keep"], ["4", "Golden Vault"], ["5", "The Rift"]]

function DungeonCartoon::BestiaryKnows(r, kind)
{
    if (r == null)
        return false
    if (!(kind in DungeonCartoon.BestiaryBossCfg.names))
        return kind in r.best
    if (("b_" + kind) in r.best)
        return true
    foreach (a in DungeonCartoon.BestiaryBossCfg.ach[kind])
        if (!(a in r.got))
            return false
    return true   // (2026-12-21: fell before the Bestiary counted bosses - its achievement says so)
}

// (2026-12-21) a boss fell (achievements.nut AchBossDown): one more for everyone counted there. A duet counts when its
// second robot falls.
function DungeonCartoon::BestiaryBossDown(s, players)
{
    local kind = DungeonCartoon.BestiaryBossKind(s.kind)
    if (kind == null)
        return
    if (kind == "duet")
        foreach (idx, o in DungeonCartoon.Bosses)
            if (o != s && !o.dead && DungeonCartoon.BestiaryBossKind(o.kind) == "duet")
                return
    foreach (p in players)
    {
        local r = DungeonCartoon.AchOf(p)
        if (r == null)
            continue
        local key = "b_" + kind
        if (!(key in r.best))
        {
            r.best[key] <- { k = 0, e = "", x = false }
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0799E07ANew in your Bestiary: \x07FFFFFF" + DungeonCartoon.BestiaryBossCfg.names[kind] + "\x07AAAAAA - read it at the Hall of Heroes' Bestiary table")
        }
        r.best[key].k++
        r.dirty = true
    }
}

// where it lurks (MobCfg.pools - one not in any pool turns up anywhere, rarely: the Treasure Goblin)
function DungeonCartoon::BestiaryLurks(kind)
{
    local out = ""
    foreach (st in DungeonCartoon.BestiaryStages)
    {
        if (!(st[0] in DungeonCartoon.MobCfg.pools))
            continue
        foreach (e in DungeonCartoon.MobCfg.pools[st[0]])
            if (e[0] == kind)
            {
                out += ((out == "") ? "" : ", ") + st[1]
                break
            }
    }
    return (out == "") ? "anywhere - rarely" : out
}

// the first screen's live text: how many they know, in all and in each category
function DungeonCartoon::BestiaryCatText(r)
{
    local all = 0, bosses = 0, lines = ""
    foreach (cat in DungeonCartoon.BestiaryCats)
    {
        local n = 0
        foreach (k in cat.kinds)
            if (DungeonCartoon.BestiaryKnows(r, k))
                n++
        if ("boss" in cat)
            bosses += n
        else
            all += n
        lines += "\n" + cat.label + ": " + n + " / " + cat.kinds.len()
    }
    return "CREATURES: " + all + " / " + DungeonCartoon.BestiaryList.len() + "\nBOSSES BEATEN: " + bosses + " / " + DungeonCartoon.BestiaryBossCount() + "\n" + lines
}

// a category's list (live, at the page's left): a name for each one they know, ??? for the rest, "> " on the chosen one
function DungeonCartoon::BestiaryListText(r, c, sel)
{
    local out = ""
    foreach (i, k in DungeonCartoon.BestiaryCats[c].kinds)
        out += ((i == 0) ? "" : "\n\n") + ((i == sel) ? "> " : "   ") + (DungeonCartoon.BestiaryKnows(r, k)
            ? ((k in DungeonCartoon.BestiaryBossCfg.names) ? DungeonCartoon.BestiaryBossCfg.names[k] : DungeonCartoon.MobTypes[k].label) : "???")
    return out
}

function DungeonCartoon::BestiaryCredit(kind, el, elite)
{
    if (!("AchOf" in DungeonCartoon) || DungeonCartoon.BestiaryList.find(kind) == null)   // (2026-12-10: a boss's own - the Snowbeast's presents - not in it)
        return
    local label = DungeonCartoon.MobTypes[kind].label
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
            continue
        local r = DungeonCartoon.AchOf(p)
        if (r == null)
            continue
        if (!(kind in r.best))
        {
            r.best[kind] <- { k = 0, e = "", x = false }
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0799E07ANew in your Bestiary: \x07FFFFFF" + label + "\x07AAAAAA - read it at the Hall of Heroes' Bestiary table")
        }
        local b = r.best[kind]
        b.k++
        if (split(b.e, ",").find(el) == null)
            b.e = (b.e == "") ? el : b.e + "," + el
        if (elite)
            b.x = true
        r.dirty = true
    }
}

// the live text under the Bestiary's picture: what they've seen of it
function DungeonCartoon::BestiaryCardText(r, kind)
{
    // (round 42 - the user: the list's other cards can't say what's yours (one picture for everyone) - so how many you
    // know is here; counts in bands, few different texts: the string pool)
    if (kind in DungeonCartoon.BestiaryBossCfg.names)
        return DungeonCartoon.BestiaryBossCardText(r, kind)
    local c = DungeonCartoon.MobCfg
    local n = 0
    if (r != null)
        foreach (k in DungeonCartoon.BestiaryList)
            if (k in r.best)
                n++
    local head = "DISCOVERED: " + n + " / " + DungeonCartoon.BestiaryList.len() + "\n\n"
    if (r == null || !(kind in r.best))
        return head + "THIS ONE: UNDISCOVERED\nLURKS IN: " + DungeonCartoon.BestiaryLurks(kind)   // (2026-12-12: the ??? page is shared - where it lurks, here)
    local b = r.best[kind]
    local seen = ""
    foreach (el in split(b.e, ","))
        if (el in c.elName)
            seen += ((seen == "") ? "" : ", ") + c.elName[el]
    local k = b.k.tointeger()
    local slain = (k >= 100) ? "100+" : (k >= 50) ? "50+" : (k >= 25) ? "25+" : (k >= 10) ? "10+" : k.tostring()
    return head + "SLAIN NEAR YOU: " + slain + "\nSEEN AS: " + ((seen == "") ? "-" : seen) + (b.x ? "\nAN ELITE ONE FELL" : "") + ""
}

// (2026-12-21) a boss's: how many bosses they've beaten, how often this one fell with them there - or where it waits
function DungeonCartoon::BestiaryBossCardText(r, kind)
{
    local n = 0
    foreach (k, v in DungeonCartoon.BestiaryBossCfg.names)
        if (DungeonCartoon.BestiaryKnows(r, k))
            n++
    local head = "BOSSES BEATEN: " + n + " / " + DungeonCartoon.BestiaryBossCount() + "\n\n"
    if (!DungeonCartoon.BestiaryKnows(r, kind))
        return head + "THIS ONE: NOT YET BEATEN\nWAITS IN: " + DungeonCartoon.BestiaryBossCfg.where[kind]
    local key = "b_" + kind
    local k = (key in r.best) ? r.best[key].k.tointeger() : 0
    local times = (k >= 50) ? "50+" : (k >= 25) ? "25+" : (k >= 10) ? "10+" : (k > 0) ? k.tostring() : "1+"   // (1+: from before it counted)
    return head + "THIS ONE: BEATEN\nTIMES YOU SAW IT FALL: " + times + "\nWAITS IN: " + DungeonCartoon.BestiaryBossCfg.where[kind]
}

// !dc npcs on|off (admin) and the admin room's switch
function DungeonCartoon::MobSwitch(on)
{
    DungeonCartoon.MobCfg.enabled = on
    if (!on)
        foreach (idx, s in clone DungeonCartoon.Mobs)
            DungeonCartoon.MobRemove(s)
}

// (2026-12-10 - the user: "the boss itself should use the presents instead of the existing NPCs - it's more christmas
// themed") the Snowbeast's Naughty Presents (bosses4.nut Boss_sn_mimics): a mimic's ways in its present models
// (fx/present_mimic_a / _b - static: every "animation" their one idle, and they waddle - MobFace); not in the Bestiary
foreach (k, m in { gift_a = "present_mimic_a", gift_b = "present_mimic_b" })
{
    local g = clone DungeonCartoon.MobTypes.mimic
    g.label = "Naughty Present"
    g.model = "models/dungeon_cartoon_models/fx/" + m + ".mdl"
    g.anim = { idle = "idle", move = "idle", attack = "idle", death = "idle", twitch = "idle", rise = "idle" }
    g.scale = 1.3
    g.hp = 60.0
    g.speed = 210.0
    g.wobble <- 14.0
    g.noPose <- true
    g.wake = 4000.0     // (no sitting as a chest: it comes for you as soon as it's out)
    g.notice = 4000.0
    DungeonCartoon.MobTypes[k] <- g
    DungeonCartoon["MobBrain_" + k] <- DungeonCartoon.MobBrain_mimic   // (the brain is by kind - npcs.nut MobThink)
    if ("mimic" in DungeonCartoon.MobSounds)
        DungeonCartoon.MobSounds[k] <- DungeonCartoon.MobSounds.mimic   // (a crate's crunch and break - a box all the same)
    PrecacheModel(g.model)
}

// (2026-12-22) the Orc Warchief's warband (bosses4.nut Boss_ow_warband): Orc Raiders - a Fallen Knight's ways (a sword, a
// charge) in the zombie class's model (characters/zombie_orc_raider.mdl); not in the Bestiary
{
    local g = clone DungeonCartoon.MobTypes.knight
    g.label = "Orc Raider"
    g.model = "models/dungeon_cartoon_models/characters/zombie_orc_raider.mdl"
    g.anim = { idle = "idle", move = "run", attack = "attack", death = "death" }
    g.scale = 1.0
    g.hp = 120.0
    g.speed = 190.0
    g.damage = 9.0
    g.charge = clone g.charge
    g.charge.speed = 650.0
    DungeonCartoon.MobTypes.orc_raider <- g
    DungeonCartoon.MobBrain_orc_raider <- DungeonCartoon.MobBrain_knight
    if ("knight" in DungeonCartoon.MobSounds)
    {
        local snd = clone DungeonCartoon.MobSounds.knight
        snd.pitch = 80
        DungeonCartoon.MobSounds.orc_raider <- snd
    }
    PrecacheModel(g.model)
}
