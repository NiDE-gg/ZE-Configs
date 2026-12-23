// =============================================================================
// achievements.nut - achievements, and what they unlock. Included by mapmanager.nut.
//
// (round 22 - the user: "make them look like steam achievements where they appear the bottom right", with sounds)
// Earning one: its popup in the bottom-right corner of that player's screen (SetScriptOverlayMaterial - one small
// picture per achievement, materials/dungeon_cartoon_materials/achievements/<id>, mapped into the corner by its
// $basetexturetransform) with a chime only they hear, and a line in everyone's chat.
//
// Saved per player, apart from the settings (!dc resetsettings never wipes them):
//     cstrike/scriptdata/dungeon_cartoon_ach_STEAM_0_1_12345
//   got=boss_unarmed,stage_1,...      the achievements they have
//   n.heal=1234 (n.<counter>)         progress towards the counted ones
//   rooms=101,102,...                 the dungeon rooms they've walked through (Cartographer)
//   levers=1,2,...                    the stages whose secret lever they've pulled (Secret Keeper - round 45)
//   skin.<class>=<theme>              the skin set they wear on that class (!dc skin)
//   trail=<id> / glow=off / aura=<n>  their trail, the Untouchable glow, Hero aura rounds left
//   fire=off                          Mother of Monsters' green fire trail off (round 37)
//
// What they unlock:
//   a boss each (6)        a themed skin set for every human class (the models' skin families - SkinThemes)
//   Marathon Champion      the Paladin class           Dungeon Conqueror (all 6 bosses)   the Druid class
//   the four stages        a trail in the stage's colour (!dc trail)      Speedrunner   a speed-line trail
//   Untouchable            a gold glow (!dc glow)      Last One Standing   a hero aura for the next 3 rounds
//   Field Medic            golden heal bolts            Cartographer        the waypoint arrows gold (the team's)
//   Hookshot               a gold grapple rope          Pyromaniac          a blue-flame firebomb
//   Dummy Destroyer        bragging rights (round 30: the plaque is gone)   Veteran   a badge on the achievements board
//   Patient Zero           a plague burst on each human it infects (a zombie - round 36: was glowing eyes)
//   Mother of Monsters     a green fire trail (a zombie)
//   Grim Reaper            the Wraith class (a zombie - round 35: 100 humans infected, the same count as Patient Zero's 50)
//   Regular                a berry-purple trail (round 25: was Aton's straw hat - the user: "weird and not nice for this game")
// Nothing counts in DEV Mode (StatsReady). Commands: !dc achievements, !dc skin, !dc trail, !dc glow.
// =============================================================================

DungeonCartoon.AchCfg <- {
    enabled   = true
    prefix    = "dungeon_cartoon_ach_"
    material  = "dungeon_cartoon_materials/achievements/"   // + id
    sound     = DC_Sfx("achievement")
    popupTime = 5.0     // each popup this long...
    popupGap  = 0.6     // ...this far apart when several come at once
    saveEvery = 15.0    // progress written at most this often (an unlock: at once)
    // the counted ones
    heal   = 2000       // Field Medic: health healed (on others)   (round 35 - the user: goals over 100 "crazy" to reach: was 5000)
    hooks  = 100        // Hookshot: grapples   (was 200)
    fire   = 100        // Pyromaniac: zombies caught in a firebomb's burst
    infect = 50         // Patient Zero: humans infected   (was 100 - the step before Grim Reaper)
    xmasMin = 30        // (2026-12-21 - the user: "30 minutes and it has to be in the December month") Christmas Spirit: minutes played in December
    reaper = 100        // Grim Reaper: ...this many (the Wraith class)
    bonks  = 750        // (round 47) Comedy Gold: zombies knocked back by your hits (the Clown class)
    wounds = 100        // (b1) Blood Bank: zombie hits lived through (the Vampire since 2026-12-10 - the user; Nightshade's before) - the user: 150 too high, "100 or 80 ish"
    charged = 300       // (b1) Fully Charged: full-charge left clicks landed on zombies (Ultra Turbo Hero Man)
    stages = 10         // (2026-12-10 - the user: Blood Bank to the Vampire, "a new achievement for goth girl") Headliner: stages
                        // survived, any class (Nightshade) - the id bloodline kept (Night Music, downbeats: only by playing her)
    clean  = 10         // (b1, later) Shinobi: stages got out of without a single zombie hit (the Ninja) - Ghost Protocol is the first
    bolts  = 1000       // (2026-12-10) Starstruck: ranged left clicks landed on zombies (the Magical Girl)
    rounds = 50         // Veteran: rounds played
    meals  = 25         // Regular: Aton and Vanyarin's meals eaten
    mother = 5          // Mother of Monsters: humans infected as a mother zombie before the first room
    dps    = 400.0      // Dummy Destroyer: a go on a training dummy this many DPS...
    hps    = 60.0       // ...or this much healing a second
    speed  = 600.0      // Speedrunner: a stage beaten within this many seconds of setting out
    auraRounds = 3      // Last One Standing: the hero aura this many rounds
    // the cosmetics
    maxFx  = 140        // cosmetic entities alive at once, at most (the edict budget - Edict crash rules)
    gold   = "255 210 70"
    blue   = "90 170 255"
    trailMat = "sprites/laserbeam.vmt"
    // (round 35 - the user: the trail "at head height", the eyes "inside the head") where each sits on the model: its own
    // frame, +X forward, Y to its left, Z up from its feet
    spots  = { trail = Vector(0, 0, 30), glow = Vector(0, 0, 44), aura = Vector(0, 0, 4), fire = Vector(0, 0, 30) }
    // (round 36 - the user: the glowing eyes "feels bad ... not every character is same height") Patient Zero's plague
    // burst: on each human they infect, at that moment - green plague smoke, a flash, the poison sound
    plague = { particle = "poison_impact", time = 1.5, color = "120 255 90", flash = 0.8, sound = DC_Sfx("poison", 2) }
    glowMat  = "sprites/light_glow02_add.vmt"
}

// The skin sets: a boss each - the models' skin families after their own looks (a class's `skins`, 1 if it has none)
DungeonCartoon.SkinThemes <- [
    { id = "bone",     name = "Bonecrusher", boss = "unarmed" }
    { id = "exec",     name = "Executioner", boss = "onehand" }
    { id = "fang",     name = "Twin-Fang",   boss = "dual" }
    { id = "frost",    name = "Frostbound",  boss = "frost" }
    { id = "obsidian", name = "Obsidian",    boss = "knight" }
    { id = "clock",    name = "Clockwork",   boss = "clanker" }
]

// Every achievement: its name, how it's earned, what it gives (the popup pictures say the same - achievements_render.py)
DungeonCartoon.AchList <- [
    { id = "boss_unarmed", name = "Bonebreaker",        how = "Be alive when The Bone Colossus falls",          gives = "the Bonecrusher skin set" }
    { id = "boss_onehand", name = "Off With His Head",  how = "Be alive when The Headsman falls",               gives = "the Executioner skin set" }
    { id = "boss_dual",    name = "Fang Breaker",       how = "Be alive when The Twin-Fang Warlord falls",      gives = "the Twin-Fang skin set" }
    { id = "boss_frost",   name = "Thaw",               how = "Be alive when The Frost Golem falls",            gives = "the Caveman class and the Frostbound skins" }
    { id = "boss_knight",  name = "Dark No More",       how = "Be alive when The Black Knight falls",           gives = "the Black Knight class and the Obsidian skins" }
    { id = "boss_clanker", name = "Scrap Metal",        how = "Be alive when The Clanker falls",                gives = "the Engineer class and the Clockwork skins" }
    { id = "boss_demon",   name = "Demonbane",          how = "Be alive when The Demon Lord falls",             gives = "the Tiefling class" }   // (round 40: Stage 5's raid boss)
    { id = "marathon",     name = "Marathon Champion",  how = "Survive a whole Marathon run",                   gives = "the Paladin class" }
    { id = "raidready",    name = "Server Is Ready for Raids", how = "Be on the server when a whole Marathon run is beaten", gives = "bragging rights - Raids open here in the next version" }   // (2026-12-22 - the user: a server unlock - everyone there gets it; the next version reads Stats mr.full)
    { id = "conqueror",    name = "Dungeon Conqueror",  how = "Beat all six bosses of Stages 1 to 4",           gives = "the Druid class" }
    { id = "bonecollector", name = "Bone Collector",    how = "Beat the three skeleton bosses (Colossus, Headsman, Warlord)", gives = "the Werewolf class (zombie)" }
    { id = "grandtour",    name = "Grand Tour",         how = "Survive Stages 1 to 4",                         gives = "the Mummy class (zombie)" }   // (round 40 - the user: the Tiefling is Demonbane's now)
    { id = "stage_1",      name = "Out of the Crypt",   how = "Survive The Sunken Crypt",                       gives = "a green trail" }
    { id = "stage_2",      name = "Through the Frost",  how = "Survive The Frostbound Keep",                    gives = "an ice-blue trail" }
    { id = "stage_3",      name = "Out of the Fire",    how = "Survive The Ember Keep",                         gives = "an ember trail" }
    { id = "stage_4",      name = "Vault Raider",       how = "Survive The Golden Vault",                       gives = "a golden trail" }
    { id = "untouchable",  name = "Untouchable",        how = "Be there when a boss falls without a hit taken", gives = "a gold glow" }
    { id = "laststand",    name = "Last One Standing",  how = "Be the only human alive when a stage is won",    gives = "a hero aura for 3 rounds" }
    { id = "medic",        name = "Field Medic",        how = "Heal 2,000 health",                              gives = "golden heal bolts" }
    { id = "explorer",     name = "Cartographer",       how = "Walk through every dungeon room",                gives = "golden waypoint arrows" }
    { id = "hookshot",     name = "Hookshot",           how = "Grapple 100 times",                              gives = "a gold grapple rope" }
    { id = "pyro",         name = "Pyromaniac",         how = "Catch 100 zombies in firebombs",                 gives = "a blue-flame firebomb" }
    { id = "speedrun",     name = "Speedrunner",        how = "Beat a stage in under 10 minutes",               gives = "a speed-line trail" }
    { id = "dummy",        name = "Dummy Destroyer",    how = "400 DPS on a training dummy (or 60 healing a second)", gives = "Bragging rights" }   // (round 30: the Hall's plaque is gone from the map - the user didn't need the board)
    { id = "patient",      name = "Patient Zero",       how = "Infect 50 humans",                               gives = "a plague burst on every human you infect (zombie)" }
    { id = "mother",       name = "Mother of Monsters", how = "Infect 5 humans as a mother zombie before the first room", gives = "a green fire trail (zombie)" }
    { id = "veteran",      name = "Veteran",            how = "Play 50 rounds",                                 gives = "a badge on the achievements board" }
    { id = "regular",      name = "Regular",            how = "Eat Aton and Vanyarin's food 25 times",          gives = "A berry-purple trail" }
    { id = "reaper",       name = "Grim Reaper",        how = "Infect 100 humans",                              gives = "the Wraith class (zombie)" }
    { id = "secrets",      name = "Secret Keeper",      how = "Find every stage's secret lever",                gives = "the Wand Witch class" }   // (round 45 - breakables.nut's levers)
    { id = "boss_broodmother", name = "Broodbane",      how = "Be there when the secret Broodmother dies",      gives = "the Spider class (zombie)" }   // (round 46 - bosses4.nut: AchBossDown)
    // (round 47) the other secret bosses (bosses4.nut) - each its zombie class (unlockclasses.nut)
    { id = "boss_drowned_lich",  name = "High Tide",    how = "Be there when the secret Drowned Lich dies",     gives = "the Drowned class (zombie)" }
    { id = "boss_frost_witch",   name = "Shattered Mirror", how = "Be there when the secret Frost Witch dies",  gives = "the Ice Wraith class (zombie)" }   // (round 47 - the user: two were called "Thaw" - change one)
    { id = "boss_ember_wyrm",    name = "Wyrmslayer",   how = "Be there when the secret Ember Wyrm dies",       gives = "the Ember Crawler class (zombie)" }
    { id = "boss_mimic_king",    name = "Fool's Gold",  how = "Be there when the secret Mimic King dies",       gives = "the Mimic class (zombie)" }
    { id = "boss_hollow_knight", name = "Soulbreaker",  how = "Be there when the secret Hollow Knight dies",    gives = "the Hollow class (zombie)" }
    // (round 47 - the user: "The Clown - a funny way to unlock it"; then: "Clumsy" - the first infected - "can be against the
    // rules in a zombie escape server": it rewarded feeding the zombies) Comedy Gold: send zombies flying - defending
    { id = "clumsy",       name = "Comedy Gold",        how = "Knock zombies back 750 times",                   gives = "the Clown class" }
    // (b1 - the user: the new heroes, each its own achievement)
    { id = "bloodbank",    name = "Blood Bank",         how = "Live through 100 zombie hits",                   gives = "the Vampire class" }   // (2026-12-10 - the user: the Vampire's now)
    // (2026-12-21 - the user: "Spy achievement is still in the map lets fix that as that character got removed") Ghost
    // Protocol (the Spy's) is gone - a save that has it keeps nothing of it (its load skips ids not here)
    // (2026-12-10 - the user: Ultra Turbo Hero Man for beating the Knight Man stage - the id kept; the Combat Mech for Knight Man)
    { id = "fullcharge",   name = "Robot Master",       how = "Be there when Tick, of the Clockwork Duet, falls", gives = "the Ultra Turbo Hero Man class" }
    { id = "knightboss",   name = "Clockstopper",       how = "Be there when Tock, of the Clockwork Duet, falls", gives = "the Combat Mech class" }
    { id = "boss_snowbeast", name = "Meltdown",         how = "Be there when the secret Snowbeast dies (December only)", gives = "the Snowbeast class (zombie)" }
    { id = "boss_orc_warchief", name = "Warbreaker",    how = "Be there when the secret Orc Warchief dies",     gives = "the Orc Raider class (zombie)" }
    // (b1, later - the user: the Vampire and the Ninja)
    { id = "bloodline",    name = "Headliner",          how = "Survive 10 stages",                              gives = "the Nightshade class" }   // (2026-12-10 - the user; the id kept)
    { id = "shinobi",      name = "Shinobi",            how = "Get out of 10 stages without a single zombie hit", gives = "the Ninja class" }
    // (2026-12-10 - the user: the elves "obtained only during christmas / december" - and kept; the Magical Girl)
    { id = "xmas",         name = "Christmas Spirit",   how = "Play 30 minutes in December",                    gives = "the Toymaker and Cocoa Elf classes" }
    { id = "starstruck",   name = "Starstruck",         how = "Land 1,000 ranged left clicks on zombies",       gives = "the Magical Girl class" }
]
DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.AchCfg.plague.sound)   // (round 36: the plague burst's)
DungeonCartoon.AchById <- {}
foreach (a in DungeonCartoon.AchList)
    DungeonCartoon.AchById[a.id] <- a

// (2026-12-12 - the user: the achievements organised, the Bestiary's way) the Achievements table's categories - every
// achievement in exactly one; at most 9 a category (its page's rows). One a line: wardrobe_render.py reads them.
// (2026-12-19 - the user: Tick and Tock are a secret boss - one lair, as the others)
DungeonCartoon.AchCats <- [
    { name = "STAGE BOSSES", label = "Stage bosses", blurb = "Be alive when they fall - then beat them all.", ids = ["boss_unarmed", "boss_onehand", "boss_dual", "boss_frost", "boss_knight", "boss_clanker", "boss_demon", "bonecollector", "conqueror"] }
    { name = "SECRET BOSSES", label = "Secret bosses", blurb = "Find the hidden lairs - and what waits in them.", ids = ["boss_broodmother", "boss_drowned_lich", "boss_frost_witch", "boss_ember_wyrm", "boss_mimic_king", "boss_hollow_knight", "boss_snowbeast", "fullcharge", "knightboss", "boss_orc_warchief"] }
    { name = "STAGES", label = "Stages", blurb = "Get out alive - once, all four, or ten times over.", ids = ["stage_1", "stage_2", "stage_3", "stage_4", "grandtour", "marathon", "raidready", "bloodline"] }
    { name = "DARING RUNS", label = "Daring runs", blurb = "Fast, flawless, alone - or never touched.", ids = ["speedrun", "untouchable", "laststand", "shinobi"] }
    { name = "SKILLS", label = "Skills", blurb = "Heal, hook, burn, bonk and shoot - a lot.", ids = ["medic", "hookshot", "pyro", "dummy", "clumsy", "bloodbank", "starstruck"] }
    { name = "ZOMBIE", label = "Zombie", blurb = "For when you're one of them.", ids = ["patient", "mother", "reaper"] }
    { name = "ODDS & ENDS", label = "Odds & ends", blurb = "Levers, rooms, rounds, meals - and December.", ids = ["secrets", "explorer", "veteran", "regular", "xmas"] }
]

// the counters and the achievement each one fills
DungeonCartoon.AchCounters <- { heal = "medic", hooks = "hookshot", fire = "pyro", infect = "patient", rounds = "veteran", meals = "regular",
                                 bonks = "clumsy", wounds = "bloodbank", stages = "bloodline", clean = "shinobi", bolts = "starstruck", xmasMin = "xmas" }   // (b1: Blood Bank - Nightshade)   // (round 47: Comedy Gold - zombies knocked back - the Clown)
// ...a second achievement on the same counter: [id, its AchCfg goal] (round 35: Grim Reaper - 100 infected)
DungeonCartoon.AchCountersAlso <- { infect = [["reaper", "reaper"]] }

// (the counted ones - !dc achievements shows how far along they are, not in the list still to earn)
DungeonCartoon.AchCounted <- { medic = true, hookshot = true, pyro = true, patient = true, veteran = true, regular = true, explorer = true,
                                reaper = true, secrets = true, clumsy = true, bloodbank = true, bloodline = true, shinobi = true, starstruck = true }

// (round 38) the wardrobe's cosmetics cards, as menus_render.py draws them: two columns of 7 (index = column * 7 + row).
// kind: trail (CLICK: wear / take off), glow / fire (CLICK: on / off), aura (rounds left), always (always on once earned)
// (round 47 - the user: "every cosmetic should be togglable - do not auto apply, the player applies it") every card a
// switch, all OFF until the player turns them on here: aura / always - r.on; glow / fire - r.glow / r.fire
DungeonCartoon.WardrobeCards <- [
    { id = "stage_1",     name = "Green trail",            kind = "trail" }
    { id = "stage_2",     name = "Ice-blue trail",         kind = "trail" }
    { id = "stage_3",     name = "Ember trail",            kind = "trail" }
    { id = "stage_4",     name = "Golden trail",           kind = "trail" }
    { id = "speedrun",    name = "Speed-line trail",       kind = "trail" }
    { id = "untouchable", name = "Gold glow",              kind = "glow" }
    { id = "laststand",   name = "Hero aura",              kind = "aura" }
    { id = "regular",     name = "Berry trail",            kind = "trail" }
    { id = "medic",       name = "Golden heal bolts",      kind = "always" }
    { id = "hookshot",    name = "Gold grapple rope",      kind = "always" }
    { id = "pyro",        name = "Blue-flame firebomb",    kind = "always" }
    { id = "explorer",    name = "Golden waypoint arrows", kind = "always" }
    { id = "patient",     name = "Plague burst",           kind = "always", zombie = true }
    { id = "mother",      name = "Green fire trail",       kind = "fire",   zombie = true }
    // (2026-12-21) bought at the Tavern's shop (ShopCfg) - not earned
    { id = "shop_rose",    name = "Rose trail",             kind = "trail",  shop = true }
    { id = "shop_crimson", name = "Crimson trail",          kind = "trail",  shop = true }
    { id = "shop_ocean",   name = "Ocean trail",            kind = "trail",  shop = true }
    { id = "shop_comet",   name = "Comet trail",            kind = "trail",  shop = true }
]

// (2026-12-12 - the user: the cosmetics their own table, split from the wardrobe - the Bestiary's way) the Cosmetics
// table's first screen: these four (a picture each - wardrobe_coscat_<c>); a category opens on its cosmetics (a page
// each - wardrobe_cos_<WardrobeCards index>), the names and states live text. wardrobe_render.py reads this table (keep
// each entry on one line). Every WardrobeCards one in exactly one.
DungeonCartoon.WardrobeCosCats <- [
    { name = "TRAILS", label = "Trails", blurb = "A ribbon of light behind you as you run.", cards = ["stage_1", "stage_2", "stage_3", "stage_4", "speedrun", "regular"] }
    { name = "GLOWS & AURAS", label = "Glows & Auras", blurb = "A light on you - or round your feet.", cards = ["untouchable", "laststand"] }
    { name = "ABILITY LOOKS", label = "Ability Looks", blurb = "Your powers, dressed in gold and blue fire.", cards = ["medic", "hookshot", "pyro", "explorer"] }
    { name = "FROM THE SHOP", label = "From the shop", blurb = "Bought with gold at the Tavern's shop - yours for good.", cards = ["shop_rose", "shop_crimson", "shop_ocean", "shop_comet"] }
    { name = "ZOMBIE", label = "Zombie", blurb = "For when you're one of them.", cards = ["patient", "mother"] }
]

// the trails a human can wear (!dc trail) - an achievement each
DungeonCartoon.AchTrails <- [
    { id = "stage_1",  name = "crypt",  color = "110 255 140", width = 10.0, life = 0.5 }
    { id = "stage_2",  name = "frost",  color = "120 200 255", width = 10.0, life = 0.5 }
    { id = "stage_3",  name = "ember",  color = "255 120 40",  width = 10.0, life = 0.5 }
    { id = "stage_4",  name = "gold",   color = "255 210 60",  width = 10.0, life = 0.5 }
    { id = "speedrun", name = "speed",  color = "230 240 255", width = 4.0,  life = 0.9 }
    { id = "regular",  name = "berry",  color = "190 80 255",  width = 10.0, life = 0.5 }
    // (2026-12-21) the shop's (ShopCfg)
    { id = "shop_rose",    name = "rose",    color = "255 100 180", width = 10.0, life = 0.5 }
    { id = "shop_crimson", name = "crimson", color = "255 40 55",   width = 10.0, life = 0.5 }
    { id = "shop_ocean",   name = "ocean",   color = "30 230 190",  width = 10.0, life = 0.5 }
    { id = "shop_comet",   name = "comet",   color = "200 225 255", width = 18.0, life = 1.0 }
]

PrecacheSound(DungeonCartoon.AchCfg.sound)
PrecacheModel(DungeonCartoon.AchCfg.trailMat)
PrecacheModel(DungeonCartoon.AchCfg.glowMat)
foreach (fx in ["felball", "frostbolt", "frostbolt_impact", "druid_tranquility"])
    PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = fx })

DC_Keep("Ach", {})           // entindex -> { id, got, n, rooms, skin, trail, glow, aura, dirty, savedAt }
DC_Keep("AchPopups", {})     // entindex -> { queue = [ids], showing = id / null, until, nextAt }
DC_Keep("AchFxCount", 0)     // cosmetic entities alive (maxFx)
DC_Keep("AchLastHit", {})    // entindex -> when a boss last hit them (Untouchable)
DC_Keep("AchRound", { mothers = {}, motherInf = {}, wounded = {} })   // this round: the mother zombies, what they've infected

DC_EveryRound(function() { DungeonCartoon.AchRound = { mothers = {}, motherInf = {}, wounded = {} } })   // (b1: wounded - Ghost Protocol)
if (!("wounded" in DungeonCartoon.AchRound))
    DungeonCartoon.AchRound.wounded <- {}   // (a hotfix load mid-round: the kept one from before)

// ---------------------------------------------------------------- the file
function DungeonCartoon::AchFile(id)
{
    local out = ""
    foreach (ch in id)
        out += ((ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || (ch >= '0' && ch <= '9')) ? ch.tochar() : "_"
    return DungeonCartoon.AchCfg.prefix + out
}

function DungeonCartoon::AchFresh(id)
{
    return { id = id, got = {}, n = {}, rooms = {}, levers = {}, skin = {}, trail = "", glow = false, fire = false, aura = 0, dirty = false, savedAt = 0.0,
             on = {},         // (round 47: the cosmetics switched on in the wardrobe - none until the player does)
             counted = {},    // (round 30: the ones already on the server's achievements board)
             keep = {},       // (round 40: classes kept from before their achievement changed - classes.nut RoleUnlocked)
             best = {} }      // (round 41: the Bestiary - creature -> { k = slain near them, e = "elements,seen", x = an elite seen })
}

// Their record (read from the file the first time this connection). null: a bot, not authenticated, or switched off.
function DungeonCartoon::AchOf(p)
{
    local sd = DungeonCartoon.SnapRec(p)   // (round 49: valid and its slot without asking)
    if (!DungeonCartoon.AchCfg.enabled || p == null || !((sd != null) ? sd.sOk : p.IsValid()))
        return null
    local id = DungeonCartoon.PrefsId(p)
    if (id == null)
        return null
    local idx = DungeonCartoon.IdxOf(p)
    if ((idx in DungeonCartoon.Ach) && DungeonCartoon.Ach[idx].id == id)
        return DungeonCartoon.Ach[idx]
    local r = DungeonCartoon.AchFresh(id)
    local version = 1
    local text = null
    try { text = FileToString(DungeonCartoon.AchFile(id)) } catch (e) { text = null }
    if (text != null)
        foreach (line in split(text, "\n"))
        {
            local eq = line.find("=")
            if (eq == null)
                continue
            local key = DungeonCartoon.TrimText(line.slice(0, eq))
            local val = DungeonCartoon.TrimText(line.slice(eq + 1))
            if (key == "got")
            {
                foreach (a in split(val, ","))
                    if (a in DungeonCartoon.AchById)
                        r.got[a] <- true
            }
            else if (key == "counted")
            {
                foreach (a in split(val, ","))
                    if (a in DungeonCartoon.AchById)
                        r.counted[a] <- true
            }
            else if (key == "rooms")
            {
                foreach (s in split(val, ","))
                    try { r.rooms[s.tointeger()] <- true } catch (e) {}
            }
            else if (key == "levers")
            {
                foreach (s in split(val, ","))
                    r.levers[s] <- true
            }
            else if (key.len() > 2 && key.slice(0, 2) == "n.")
                try { r.n[key.slice(2)] <- val.tofloat() } catch (e) {}
            else if (key.len() > 5 && key.slice(0, 5) == "skin.")
                r.skin[key.slice(5)] <- val
            else if (key == "trail")
                r.trail = val
            else if (key == "glow")
                r.glow = val == "on"   // (round 47: off unless they turned it on - an old save's "nothing" is off now)
            else if (key == "fire")
                r.fire = val == "on"
            else if (key == "on")
            {
                foreach (a in split(val, ","))
                    if (a in DungeonCartoon.AchById)
                        r.on[a] <- true
            }
            else if (key == "aura")
                try { r.aura = val.tointeger() } catch (e) {}
            else if (key == "version")
                try { version = val.tointeger() } catch (e) {}
            else if (key == "keep")
                foreach (k in split(val, ","))
                    r.keep[k] <- true
            else if (key.len() > 5 && key.slice(0, 5) == "best.")
            {
                // (round 41: the Bestiary - kills;elements;elite)
                local f = split(val, ";")
                local b = { k = 0, e = "", x = false }
                try { b.k = f[0].tointeger() } catch (e) {}
                if (f.len() > 1)
                    b.e = f[1]
                if (f.len() > 2)
                    b.x = f[2] == "1"
                r.best[key.slice(5)] <- b
            }
        }
    // (2026-12-21) a cosmetic bought at the shop (kept under its id): theirs, as an earned one is
    if ("ShopCfg" in DungeonCartoon)
        foreach (it in DungeonCartoon.ShopCfg.items)
            if (it.kind != "class" && (it.id in r.keep))
                r.got[it.id] <- true
    // (round 40 - the user: the Tiefling is Demonbane's now; whoever earned Grand Tour while it gave her keeps her)
    if (text != null && version < 2)
    {
        if ("grandtour" in r.got)
            r.keep["human_tiefling"] <- true
        DungeonCartoon.Ach[idx] <- r
        DungeonCartoon.AchSave(r)   // (version 2 from now: Grand Tour earned later gives the Mummy only)
    }
    DungeonCartoon.Ach[idx] <- r
    DungeonCartoon.AchRecount(r, p)   // (2026-10-20: on the board, once per player for good)
    return r
}

// (2026-10-20 - the user: the achievements board "not updated completely. Lots of people have the golden bolts and the
// clown class but never updated here") the board's counts were never saved (StatsSave - every map began them at 0), and a
// player's file marks each achievement `counted` - so it never came back. Once per player for good (Stats.achIds, kept in
// the stats file): their file's counted ones go on the board. Once per record this map (r.recounted).
function DungeonCartoon::AchRecount(r, p = null)
{
    if (r == null || ("recounted" in r) || !DungeonCartoon.StatsReady())
        return
    local st = DungeonCartoon.Stats
    if (st == null)
        return
    r.recounted <- true
    if (!("achIds" in st))
        st.achIds <- {}
    if (r.id in st.achIds)
        return
    st.achIds[r.id] <- true
    if (!("ach" in st))
        st.ach <- {}
    local any = false
    foreach (id, v in r.counted)
        if (id in DungeonCartoon.AchById)
        {
            st.ach[id] <- ((id in st.ach) ? st.ach[id] : 0) + 1
            any = true
        }
    if (any)
        st.achPlayers <- (("achPlayers" in st) ? st.achPlayers : 0) + 1
    if (("veteran" in r.counted) && p != null && p.IsValid())
    {
        if (!("veterans" in st))
            st.veterans <- []
        local nm = DungeonCartoon.PlayerName(p)
        nm = (nm.len() > 20) ? nm.slice(0, 20) : nm
        if (st.veterans.find(nm) == null)
            st.veterans.append(nm)
    }
    DungeonCartoon.StatsDirty = true
}

// a class they keep from before its achievement changed (round 40: the Tiefling, for Grand Tour's old owners)
function DungeonCartoon::AchKeeps(p, role)
{
    local r = DungeonCartoon.AchOf(p)
    return r != null && (role in r.keep)
}

function DungeonCartoon::AchSave(r)
{
    if (r == null)
        return
    local got = [], rooms = []
    foreach (a, v in r.got)
        got.append(a)
    got.sort()
    foreach (k, v in r.rooms)
        rooms.append(k)
    rooms.sort()
    local text = "version=2\n"   // (round 40: 2 - the Tiefling's keep worked out)
    if (got.len() > 0)
        text += "got=" + DungeonCartoon.JoinList(got) + "\n"
    foreach (k, v in r.n)
        text += "n." + k + "=" + v.tointeger() + "\n"
    if (rooms.len() > 0)
        text += "rooms=" + DungeonCartoon.JoinList(rooms) + "\n"
    local levers = []
    foreach (k, v in r.levers)
        levers.append(k)
    levers.sort()
    if (levers.len() > 0)
        text += "levers=" + DungeonCartoon.JoinList(levers) + "\n"
    local counted = []
    foreach (a, v in r.counted)
        counted.append(a)
    counted.sort()
    if (counted.len() > 0)
        text += "counted=" + DungeonCartoon.JoinList(counted) + "\n"
    foreach (k, v in r.skin)
        text += "skin." + k + "=" + v + "\n"
    if (r.trail != "")
        text += "trail=" + r.trail + "\n"
    if (r.glow)
        text += "glow=on\n"
    if (r.fire)
        text += "fire=on\n"
    local on = []
    foreach (k, v in r.on)
        on.append(k)
    on.sort()
    if (on.len() > 0)
        text += "on=" + DungeonCartoon.JoinList(on) + "\n"   // (round 47: the wardrobe's switches)
    if (r.aura > 0)
        text += "aura=" + r.aura + "\n"
    local keep = []
    foreach (k, v in r.keep)
        keep.append(k)
    keep.sort()
    if (keep.len() > 0)
        text += "keep=" + DungeonCartoon.JoinList(keep) + "\n"
    foreach (k, b in r.best)
        text += "best." + k + "=" + b.k + ";" + b.e + ";" + (b.x ? "1" : "0") + "\n"   // (round 41: the Bestiary)
    r.dirty = false
    r.savedAt = Time()
    try { StringToFile(DungeonCartoon.AchFile(r.id), text) }
    catch (e) { printl("[DC] couldn't save achievements for " + r.id + ": " + e) }
}

function DungeonCartoon::AchForget(idx)
{
    if (idx in DungeonCartoon.Ach)
    {
        if (DungeonCartoon.Ach[idx].dirty)
            DungeonCartoon.AchSave(DungeonCartoon.Ach[idx])
        delete DungeonCartoon.Ach[idx]
    }
    if (idx in DungeonCartoon.AchPopups)
        delete DungeonCartoon.AchPopups[idx]
    if (idx in DungeonCartoon.AchLastHit)
        delete DungeonCartoon.AchLastHit[idx]
}

function DungeonCartoon::AchHas(p, id)
{
    local r = DungeonCartoon.AchOf(p)
    return r != null && (id in r.got)
}

// (round 47) a cosmetic they've earned AND switched on in the wardrobe
function DungeonCartoon::AchWears(p, id)
{
    local r = DungeonCartoon.AchOf(p)
    return r != null && (id in r.got) && ("on" in r) && (id in r.on)
}

// ---------------------------------------------------------------- earning one
function DungeonCartoon::AchCounts()
{
    return DungeonCartoon.StatsReady() && DungeonCartoon.AchCfg.enabled
}

// (forced: an admin's !dc giveach - in DEV Mode too, and not on the board's counts)
function DungeonCartoon::AchUnlock(p, id, forced = false)
{
    if ((!forced && !DungeonCartoon.AchCounts()) || !(id in DungeonCartoon.AchById))
        return false
    local r = DungeonCartoon.AchOf(p)
    if (r == null || (id in r.got))
        return false
    r.got[id] <- true
    DungeonCartoon.AchSave(r)
    local a = DungeonCartoon.AchById[id]
    // the server's count (the achievements board - Stats.nut's file): earned in play only - an admin's grant isn't
    // counted (round 31 - the user: "so we dont get admins cheating")
    if (!forced)
        DungeonCartoon.AchCountOne(r, id, p)
    DungeonCartoon.AchPopup(p, id)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + DungeonCartoon.PlayerName(p) + " \x07FFFFFFearned an achievement: \x0766C0F4" + a.name + " \x07AAAAAA(" + a.gives + ")")
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAA" + a.how + ". \x07FFFFFF!dc achievements\x07AAAAAA: all of yours" + DungeonCartoon.AchHowToUse(id))
    // what it unlocks, at once
    local d = DungeonCartoon.RecordOf(p)
    if (d != null)
        DungeonCartoon.AchLook(d)
    // all six bosses: the next one
    if (id.len() > 5 && id.slice(0, 5) == "boss_")
    {
        local all = true
        foreach (t in DungeonCartoon.SkinThemes)
            if (!(("boss_" + t.boss) in r.got))
                all = false
        if (all)
            DungeonCartoon.AchUnlock(p, "conqueror", forced)
        // (round 24) the three skeleton bosses: the Werewolf
        if (("boss_unarmed" in r.got) && ("boss_onehand" in r.got) && ("boss_dual" in r.got))
            DungeonCartoon.AchUnlock(p, "bonecollector", forced)
    }
    // (round 24) all four stages survived: Grand Tour (round 40: the Mummy)
    if (id.len() > 6 && id.slice(0, 6) == "stage_")
    {
        if (("stage_1" in r.got) && ("stage_2" in r.got) && ("stage_3" in r.got) && ("stage_4" in r.got))
            DungeonCartoon.AchUnlock(p, "grandtour", forced)
    }
    return true
}

function DungeonCartoon::AchHowToUse(id)
{
    if (id.len() > 5 && id.slice(0, 5) == "boss_" && id != "boss_demon")
        return " - wear it with \x07FFFFFF!dc skin\x07AAAAAA"
    foreach (t in DungeonCartoon.AchTrails)
        if (t.id == id)
            return " - \x07FFFFFF!dc trail\x07AAAAAA to wear it"
    if (id == "untouchable")
        return " - \x07FFFFFF!dc glow\x07AAAAAA turns it on"
    foreach (cd in DungeonCartoon.WardrobeCards)   // (round 47: nothing goes on by itself)
        if (cd.id == id)
            return " - switch it on in the \x07FFFFFFWardrobe"
    return ""
}

// A counted one: `amount` more of `key` (AchCounters).
function DungeonCartoon::AchAdd(p, key, amount = 1)
{
    local sd = DungeonCartoon.SnapRec(p)   // (round 49: valid from this frame's snapshot)
    if (!DungeonCartoon.AchCounts() || p == null || amount <= 0 || !((sd != null) ? sd.sOk : p.IsValid()))
        return
    local r = DungeonCartoon.AchOf(p)
    if (r == null)
        return
    local was = (key in r.n) ? r.n[key] : 0.0
    r.n[key] <- was + amount
    r.dirty = true
    local id = (key in DungeonCartoon.AchCounters) ? DungeonCartoon.AchCounters[key] : null
    if (id != null && !(id in r.got) && r.n[key] >= DungeonCartoon.AchCfg[key])
        DungeonCartoon.AchUnlock(p, id)
    if (key in DungeonCartoon.AchCountersAlso)
        foreach (pair in DungeonCartoon.AchCountersAlso[key])
            if (!(pair[0] in r.got) && r.n[key] >= DungeonCartoon.AchCfg[pair[1]])
                DungeonCartoon.AchUnlock(p, pair[0])
}

// Patient Zero's plague burst (round 36): the human they just infected bursts in green plague smoke - a flash, the
// poison sound for everyone near. At that moment only: nothing kept on anyone.
function DungeonCartoon::AchPlague(victim, by)
{
    if (by == null || victim == null || !by.IsValid() || !victim.IsValid() || by.GetClassname() != "player")
        return false
    local r = DungeonCartoon.AchOf(by)
    if (r == null || !("patient" in r.got) || !("patient" in r.on))   // (round 47: only switched on)
        return false
    local pc = DungeonCartoon.AchCfg.plague
    local at = victim.GetOrigin() + Vector(0, 0, 36)
    DungeonCartoon.Fx(at, pc.particle, pc.time)
    DungeonCartoon.BossGlow(at, pc.color, pc.flash, 0.4, 230)
    DungeonCartoon.EmitSound(pc.sound, null, at)
    return true
}

// ---------------------------------------------------------------- the popup
function DungeonCartoon::AchPopup(p, id)
{
    local idx = p.entindex()
    if (!(idx in DungeonCartoon.AchPopups))
        DungeonCartoon.AchPopups[idx] <- { p = p, queue = [], showing = null, until = 0.0, nextAt = 0.0 }
    DungeonCartoon.AchPopups[idx].p = p
    DungeonCartoon.AchPopups[idx].queue.append(id)
    DungeonCartoon.AchPopupTick(Time())
}

function DungeonCartoon::AchPopupTick(now)
{
    local c = DungeonCartoon.AchCfg
    local done = []
    foreach (idx, q in DungeonCartoon.AchPopups)
    {
        local p = q.p
        if (p == null || !p.IsValid())
        {
            done.append(idx)
            continue
        }
        local menu = ("MenuOpenFor" in DungeonCartoon) && DungeonCartoon.MenuOpenFor(p)
        if (q.showing != null)
        {
            if (now >= q.until)
            {
                if (!menu)
                    p.SetScriptOverlayMaterial("")
                q.showing = null
                q.nextAt = now + c.popupGap
            }
            else if (!menu)
                p.SetScriptOverlayMaterial(c.material + q.showing)   // (again - a respawn's clean-up can take it off; the same text: nothing new)
            continue
        }
        if (q.queue.len() == 0)
        {
            done.append(idx)
            continue
        }
        if (menu || now < q.nextAt)
            continue   // (the class menu owns the screen while it's open - the popup waits)
        q.showing = q.queue.remove(0)
        q.until = now + c.popupTime
        p.SetScriptOverlayMaterial(c.material + q.showing)
        EmitSoundEx({ sound_name = c.sound, volume = 0.9, channel = 0, entity = p, filter_type = 4 })   // (RECIPIENT_FILTER_SINGLE_PLAYER: only them)
    }
    foreach (idx in done)
        delete DungeonCartoon.AchPopups[idx]
}

DC_Keep("AchXmasAt", 0.0)   // (the next December minute - AchThink)

// (core.nut's shared think)
function DungeonCartoon::AchThink(now)
{
    if (DungeonCartoon.AchPopups.len() > 0)
        DungeonCartoon.AchPopupTick(now)
    // (2026-12-21 - the user: Christmas Spirit not at once - "30 minutes and it has to be in the December month") a minute
    // more for everyone in the game (on a team) each minute of December
    if (DungeonCartoon.AchXmasAt <= 0.0)
        DungeonCartoon.AchXmasAt = now + 60.0   // (a whole minute first)
    else if (now >= DungeonCartoon.AchXmasAt)
    {
        DungeonCartoon.AchXmasAt = now + 60.0
        if (DungeonCartoon.IsDecember())
            for (local p = null; p = Entities.FindByClassname(p, "player"); )
                if (p.IsValid() && (p.GetTeam() == DC_HUMAN_TEAM || p.GetTeam() == DC_ZOMBIE_TEAM))
                    DungeonCartoon.AchAdd(p, "xmasMin", 1)
    }
    // progress written now and then (an unlock is written at once)
    foreach (idx, r in DungeonCartoon.Ach)
        if (r.dirty && now - r.savedAt >= DungeonCartoon.AchCfg.saveEvery)
            DungeonCartoon.AchSave(r)
}

// ---------------------------------------------------------------- the hooks (bosses, stages, the rest)
// A boss rises (Bosses.nut StartBoss): who's there for the fight from the start (Untouchable).
function DungeonCartoon::AchBossRise(s)
{
    s.achT0 <- Time()
    s.achIn <- {}
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
        s.achIn[p.entindex()] <- true
}

// A boss hit a human (BossDamagePlayer).
function DungeonCartoon::AchBossHit(p)
{
    if (p != null && p.IsValid())
        DungeonCartoon.AchLastHit[p.entindex()] <- Time()
}

// A boss fell (BossDie): every human alive near it has it - and whoever was there from the start, never hit, Untouchable.
function DungeonCartoon::AchBossDown(s)
{
    if (!DungeonCartoon.AchCounts() || s.h == null || !s.h.IsValid())
        return
    local id = "boss_" + s.kind
    local t0 = ("achT0" in s) ? s.achT0 : Time()
    local there = []
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
    {
        if (!p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
            continue
        if (id in DungeonCartoon.AchById)
            DungeonCartoon.AchUnlock(p, id)
        local k = p.entindex()
        if (("achIn" in s) && (k in s.achIn) && (!(k in DungeonCartoon.AchLastHit) || DungeonCartoon.AchLastHit[k] < t0))
            DungeonCartoon.AchUnlock(p, "untouchable")
        there.append(p)
    }
    if ("BestiaryBossDown" in DungeonCartoon)
        DungeonCartoon.BestiaryBossDown(s, there)   // (2026-12-21: its Bestiary page - npcs.nut)
}

// A stage won (Stats.nut StatStageWon / a Marathon stage): the humans alive, how long it took (secs, -1: unknown).
DC_EveryRound(function() { DungeonCartoon.AchStagePend <- null })
// A Marathon run over, all of it (Stats.nut StatMarathonEnd): whoever came through every stage of it.
function DungeonCartoon::AchMarathon(run)
{
    if (!DungeonCartoon.AchCounts() || !("pcleared" in run))
        return
    local legs = DungeonCartoon.MarathonCfg.legs.len()
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        local id = DungeonCartoon.PrefsId(p)
        if (id != null && (id in run.pcleared) && run.pcleared[id] >= legs)
            DungeonCartoon.AchUnlock(p, "marathon")
    }
}

// (2026-12-22 - the user: "Server Is Ready for Raids" when the Marathon is beaten) a server unlock: everyone on the server
// gets it, whichever team, alive or not. The first full run on this server (Stats mr.full - the next version opens Raids
// from it) is announced. Journey.nut MarathonStageWon, after StatMarathonEnd.
function DungeonCartoon::AchRaidReady()
{
    local d = DungeonCartoon
    if (d.StatsReady() && d.Stats.marathon.full == 1)
        d.Print(null, DC_PRINT_CHAT, "\x07FF4D5ETHIS SERVER IS READY FOR RAIDS! \x07FFFFFFThe Marathon has been beaten here - Raids open on this server in the next version.")
    if (!d.AchCounts())
        return
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid())
            d.AchUnlock(p, "raidready")
}

// A human came into a dungeon room (Journey.nut RoomSend).
function DungeonCartoon::AchRoom(p, id)
{
    if (!DungeonCartoon.AchCounts() || p == null || !p.IsValid() || p.GetTeam() != DC_HUMAN_TEAM || id <= 0 || id >= 900)
        return
    local r = DungeonCartoon.AchOf(p)
    if (r == null || (id in r.rooms))
        return
    r.rooms[id] <- true
    r.dirty = true
    if ("explorer" in r.got)
        return
    foreach (rid, rr in DungeonCartoon.JourneyCfg.rooms)
        if (rid > 0 && rid < 900 && !(rid in r.rooms))
            return
    DungeonCartoon.AchUnlock(p, "explorer")
}

// (round 45) A secret lever pulled (breakables.nut Interact_lever - it: its Interactables entry): its stage counted; every
// stage that has one: Secret Keeper.
function DungeonCartoon::AchLever(p, it)
{
    if (!DungeonCartoon.AchCounts() || p == null || !p.IsValid() || p.GetTeam() != DC_HUMAN_TEAM)
        return false
    local r = DungeonCartoon.AchOf(p)
    if (r == null)
        return false
    local st = DungeonCartoon.AchLeverStage(it)
    if (!(st in r.levers))
    {
        r.levers[st] <- true
        r.dirty = true
    }
    if ("secrets" in r.got)
        return false
    local ll = DungeonCartoon.AchLeversOf(r)
    if (ll[1] == 0 || ll[0] < ll[1])
        return false
    return DungeonCartoon.AchUnlock(p, "secrets")
}

// a lever's stage (its room's - by the room, for one not in a stage's rooms)
function DungeonCartoon::AchLeverStage(it)
{
    local rooms = DungeonCartoon.JourneyCfg.rooms
    return ((it.room in rooms) && ("stage" in rooms[it.room])) ? rooms[it.room].stage.tostring() : "r" + it.room
}

// The stages' levers they've pulled, of all of them: [n, all]
function DungeonCartoon::AchLeversOf(r)
{
    local all = {}
    if ("Interactables" in DungeonCartoon)
        foreach (it in DungeonCartoon.Interactables)
            if (it.kind == "lever")
                all[DungeonCartoon.AchLeverStage(it)] <- true
    local n = 0
    foreach (st, v in all)
        if (st in r.levers)
            n++
    return [n, all.len()]
}

// The rooms they've walked through, of all of them (!dc achievements).
function DungeonCartoon::AchRoomsOf(r)
{
    local n = 0, all = 0
    foreach (rid, rr in DungeonCartoon.JourneyCfg.rooms)
        if (rid > 0 && rid < 900)
        {
            all++
            if (rid in r.rooms)
                n++
        }
    return [n, all]
}

// A go on a training dummy over (Journey.nut DummyRunCheck): per second - healing (heal) or damage.
function DungeonCartoon::AchDummy(p, perSec, heal)
{
    if (!DungeonCartoon.AchCounts() || p == null || !p.IsValid())
        return
    local c = DungeonCartoon.AchCfg
    // (the Hall's plaque - the best few, the server's)
    local st = DungeonCartoon.Stats
    if (st != null)
    {
        if (!("plaque" in st))
            st.plaque <- { dps = {}, hps = {} }
        local tab = heal ? st.plaque.hps : st.plaque.dps
        local nm = DungeonCartoon.PlayerName(p)
        if (nm.len() > 20)
            nm = nm.slice(0, 20)
        if (!(nm in tab) || perSec > tab[nm])
        {
            tab[nm] <- perSec
            DungeonCartoon.StatsDirty = true
        }
    }
    if (perSec >= (heal ? c.hps : c.dps))
        DungeonCartoon.AchUnlock(p, "dummy")
}

// A human turned zombie (core.nut OnTeamChanged): `by` the zombie that did it (Stats.nut), null - none (a mother zombie,
// picked at the start).
function DungeonCartoon::AchInfected(victim, by)
{
    DungeonCartoon.AchPlague(victim, by)   // (round 36: Patient Zero's - shown in DEV Mode too: a look, not a count)
    if (!DungeonCartoon.AchCounts())
        return
    local ar = DungeonCartoon.AchRound
    if (by == null)
    {
        // (no zombie's hit - picked: a mother, if the humans haven't reached the first room yet)
        if (DungeonCartoon.AchBeforeFirstRoom())
            ar.mothers[victim.entindex()] <- true
        return
    }
    DungeonCartoon.AchAdd(by, "infect", 1)
    local k = by.entindex()
    if ((k in ar.mothers) && DungeonCartoon.AchBeforeFirstRoom())
    {
        ar.motherInf[k] <- ((k in ar.motherInf) ? ar.motherInf[k] : 0) + 1
        if (ar.motherInf[k] >= DungeonCartoon.AchCfg.mother)
            DungeonCartoon.AchUnlock(by, "mother")
    }
}

function DungeonCartoon::AchBeforeFirstRoom()
{
    local j = DungeonCartoon.Journey
    return j != null && j.phase != "off" && j.entered.len() == 0
}

// ---------------------------------------------------------------- what they unlock: skins
// The skin a class's model shows (core.nut LookSkin): its look (A / B) - or a skin set they wear on it (its families
// after the looks).
function DungeonCartoon::AchSkinFor(p, cfg, look)
{
    // (round 47 - the user: "Druid's animal forms don't follow the skin set picked in the wardrobe") a form wears its
    // class's pick (formSkins: its model has the six sets - druid_forms_skins.py)
    local role = DungeonCartoon.RoleFamily(DungeonCartoon.RoleOfCfg(cfg))
    if (role == null || !DungeonCartoon.HasSkinSets(role) || (("noSkinSets" in cfg) && !("formSkins" in cfg)))
        return look
    local r = DungeonCartoon.AchOf(p)
    if (r == null || !(role in r.skin))
        return look
    foreach (i, t in DungeonCartoon.SkinThemes)
        if (t.id == r.skin[role] && (("boss_" + t.boss) in r.got))
            return (("skins" in cfg) ? cfg.skins : 1) + i
    return look
}

function DungeonCartoon::RoleOfCfg(cfg)
{
    foreach (role, c in DungeonCartoon.Models)
        if (c == cfg)
            return role
    return null
}

// !dc skin [name]: the next skin set they have for the class they're playing (or by name; "default": none).
function DungeonCartoon::AchSkinCommand(p, args)
{
    local r = DungeonCartoon.AchOf(p)
    local d = DungeonCartoon.RecordOf(p)
    if (r == null || d == null || d.team != DC_HUMAN_TEAM)
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAASkin sets are for the human classes - play one and try again (they're saved per class).")
        return
    }
    local role = DungeonCartoon.RoleFamily(d.role)   // (round 47: in a Druid's form - the Druid's set)
    if (!DungeonCartoon.HasSkinSets(role))
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAAThe " + DungeonCartoon.ClassName(role) + " has no skin sets.")
        return
    }
    local have = ["default"]
    foreach (t in DungeonCartoon.SkinThemes)
        if (("boss_" + t.boss) in r.got)
            have.append(t.id)
    if (have.len() == 1)
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAANo skin sets yet - beat a boss (be alive when it falls) to earn its set.")
        return
    }
    local cur = (role in r.skin) ? r.skin[role] : "default"
    local want = null
    if (args.len() > 0)
    {
        foreach (h in have)
            if (h == args[0] || DungeonCartoon.SkinThemeName(h).tolower().find(args[0]) == 0)
                want = h
        if (want == null)
        {
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FF6666Not one of yours: \x07FFFFFF" + ((args[0].len() > 20) ? args[0].slice(0, 20) : args[0]) + " \x07AAAAAA- you have: " + DungeonCartoon.AchSkinNames(have))
            return
        }
    }
    else
    {
        local i = have.find(cur)
        want = have[((i == null) ? 0 : i + 1) % have.len()]
    }
    if (want == "default")
    {
        if (role in r.skin)
            delete r.skin[role]
    }
    else
        r.skin[role] <- want
    DungeonCartoon.AchSave(r)
    DungeonCartoon.ApplySkin(d.prop, DungeonCartoon.LookSkin(p, d.cfg, DC_HUMAN_TEAM))
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0766FF66" + DungeonCartoon.ClassName(d.role) + ": \x07FFFFFF" + DungeonCartoon.SkinThemeName(want)
        + " \x07AAAAAA(saved for this class - you have: " + DungeonCartoon.AchSkinNames(have) + ")")
}

// The Class Table (Classes.nut): Shift on a highlighted human class - its next skin set they have (then its own look).
// true: changed.
function DungeonCartoon::AchSkinCycle(p, role)
{
    local r = DungeonCartoon.AchOf(p)
    if (r == null || !DungeonCartoon.HasSkinSets(role))
        return false
    local have = ["default"]
    foreach (t in DungeonCartoon.SkinThemes)
        if (("boss_" + t.boss) in r.got)
            have.append(t.id)
    if (have.len() == 1)
        return false
    local i = have.find((role in r.skin) ? r.skin[role] : "default")
    local want = have[((i == null) ? 0 : i + 1) % have.len()]
    if (want == "default")
    {
        if (role in r.skin)
            delete r.skin[role]
    }
    else
        r.skin[role] <- want
    DungeonCartoon.AchSave(r)
    local d = DungeonCartoon.RecordOf(p)
    if (d != null && DungeonCartoon.RoleFamily(d.role) == role)   // (round 47: a Druid's form too)
        DungeonCartoon.ApplySkin(d.prop, DungeonCartoon.LookSkin(p, d.cfg, DC_HUMAN_TEAM))
    return true
}

// ...its line on the menu's panel (null: no sets yet)
function DungeonCartoon::AchSkinLine(p, role)
{
    local r = DungeonCartoon.AchOf(p)
    if (r == null || !DungeonCartoon.HasSkinSets(role))
        return null
    local n = 0
    foreach (t in DungeonCartoon.SkinThemes)
        if (("boss_" + t.boss) in r.got)
            n++
    if (n == 0)
        return null
    return "SHIFT: skin set - " + DungeonCartoon.SkinThemeName((role in r.skin) ? r.skin[role] : "default")
}

// (round 28 - the user: "you have the option to set skin on the achievement characters but no skin versions exist of
// them") only the classes whose models have the sets - not noSkinSets ones (the Druid's animal forms, FF mode) or zombies.
// (round 47: every human class in the class menu has them now - skins7_build.py)
function DungeonCartoon::HasSkinSets(role)
{
    return role != null && (role in DungeonCartoon.Models) && !("noSkinSets" in DungeonCartoon.Models[role]) && DungeonCartoon.RoleTeam(role) == DC_HUMAN_TEAM
}

function DungeonCartoon::SkinThemeName(id)
{
    foreach (t in DungeonCartoon.SkinThemes)
        if (t.id == id)
            return t.name
    return "Default"
}

function DungeonCartoon::AchSkinNames(have)
{
    local s = ""
    foreach (i, h in have)
        s += ((i > 0) ? ", " : "") + DungeonCartoon.SkinThemeName(h)
    return s
}

// ---------------------------------------------------------------- what they unlock: the looks
// Their cosmetics, as their record is now (SetupPlayer, an unlock, a change): torn down, made again.
function DungeonCartoon::AchLook(data)
{
    DungeonCartoon.AchLookOff(data)
    local p = data.player
    if (p == null || !p.IsValid() || !p.IsAlive() || data.dying)
        return
    local r = DungeonCartoon.AchOf(p)
    if (r == null)
        return
    local c = DungeonCartoon.AchCfg
    if (data.team == DC_HUMAN_TEAM)
    {
        foreach (t in DungeonCartoon.AchTrails)
            if (t.id == r.trail && (t.id in r.got))
                DungeonCartoon.AchFxAdd(data, DungeonCartoon.AchTrail(p, t.color, t.width, t.life, c.spots.trail))
        if (r.glow && ("untouchable" in r.got))
            DungeonCartoon.AchFxAdd(data, DungeonCartoon.AchSprite(p, p.GetCenter() + Vector(0, 0, 8), c.gold, 0.45, 120, c.spots.glow))
        if (r.aura > 0 && ("laststand" in r.on))   // (round 47: only switched on)
            DungeonCartoon.AchFxAdd(data, DungeonCartoon.AchParticle(p, p.GetOrigin() + Vector(0, 0, 4), "druid_tranquility", c.spots.aura))
    }
    else if (data.team == DC_ZOMBIE_TEAM)
    {
        if (("mother" in r.got) && r.fire)   // (round 37: it can be turned off - the wardrobe)
            DungeonCartoon.AchFxAdd(data, DungeonCartoon.AchParticle(p, p.GetOrigin() + Vector(0, 0, 30), "felball", c.spots.fire))
    }
}

function DungeonCartoon::AchLookOff(data)
{
    if (!("achFx" in data))
    {
        data.achFx <- []
        return
    }
    foreach (e in data.achFx)
    {
        if (e != null && e.IsValid())
            e.Kill()
        DungeonCartoon.AchFxCount--   // (round 35: counted even when already gone - they go with the model now)
    }
    data.achFx = []
    if (DungeonCartoon.AchFxCount < 0)
        DungeonCartoon.AchFxCount = 0
}

function DungeonCartoon::AchFxAdd(data, e)
{
    if (e == null)
        return
    data.achFx.append(e)
    DungeonCartoon.AchFxCount++
}

function DungeonCartoon::AchFxRoom()
{
    return DungeonCartoon.AchFxCount < DungeonCartoon.AchCfg.maxFx
}

// (round 35) hung on what FxHolder gives (their model); on the model, at `spot` in its own frame (+X forward, up from its feet)
// - not the world spot it was made at: the model may not have gone to its place yet
function DungeonCartoon::AchHang(e, p, spot)
{
    local on = DungeonCartoon.FxHolder(p)
    e.AcceptInput("SetParent", "!activator", on, null)
    local d = DungeonCartoon.RecordOf(p)
    if (spot != null && d != null && ("prop" in d) && on == d.prop)
        e.SetLocalOrigin(spot)
}

function DungeonCartoon::AchTrail(p, color, width, life, spot = null)
{
    if (!DungeonCartoon.AchFxRoom())
        return null
    local e = SpawnEntityFromTable("env_spritetrail", { origin = p.GetOrigin() + Vector(0, 0, 36), spritename = DungeonCartoon.AchCfg.trailMat, rendermode = 5,
        rendercolor = color, renderamt = 200, lifetime = life, startwidth = width, endwidth = 1.0 })
    if (e != null)
        DungeonCartoon.AchHang(e, p, spot)   // (round 35: on the model, not the view)
    return e
}

function DungeonCartoon::AchSprite(p, at, color, scale, alpha, spot = null)
{
    if (!DungeonCartoon.AchFxRoom())
        return null
    local e = SpawnEntityFromTable("env_sprite", { origin = at, model = DungeonCartoon.AchCfg.glowMat, rendermode = 5, rendercolor = color,
        renderamt = alpha, scale = scale, spawnflags = 1 })
    if (e != null)
        DungeonCartoon.AchHang(e, p, spot)   // (round 35: the eyes stay on the face)
    return e
}

function DungeonCartoon::AchParticle(p, at, effect, spot = null)
{
    if (!DungeonCartoon.AchFxRoom())
        return null
    local e = SpawnEntityFromTable("info_particle_system", { origin = at, effect_name = effect, start_active = 1 })
    if (e != null)
    {
        DungeonCartoon.AchHang(e, p, spot)
        e.AcceptInput("Start", "", null, null)
    }
    return e
}

// The achievements board's count: one earned in play (not an admin's !dc giveach - round 31). Marked `counted` in their
// file, so !dc takeach only ever takes off the board what was on it.
function DungeonCartoon::AchCountOne(r, id, p)
{
    local st = DungeonCartoon.Stats
    if (st == null || r == null || (id in r.counted))
        return
    if (!("ach" in st))
        st.ach <- {}
    if (r.counted.len() == 0)
        st.achPlayers <- (("achPlayers" in st) ? st.achPlayers : 0) + 1   // (their first: one more player on the board's total)
    st.ach[id] <- ((id in st.ach) ? st.ach[id] : 0) + 1
    r.counted[id] <- true
    if (!("achIds" in st))
        st.achIds <- {}
    st.achIds[r.id] <- true   // (2026-10-20: on the board for good - AchRecount)
    if (id == "veteran" && p != null && p.IsValid())
    {
        // (the badge: their name on the board)
        if (!("veterans" in st))
            st.veterans <- []
        local nm = DungeonCartoon.PlayerName(p)
        nm = (nm.len() > 20) ? nm.slice(0, 20) : nm
        if (st.veterans.find(nm) == null)
            st.veterans.append(nm)
    }
    DungeonCartoon.StatsDirty = true
    DungeonCartoon.AchSave(r)
}

// ...and one taken away (!dc takeach): off the board.
function DungeonCartoon::AchUncount(r, id, p)
{
    local st = DungeonCartoon.Stats
    if (st == null || r == null || !(id in r.counted))
        return
    delete r.counted[id]
    if (("ach" in st) && (id in st.ach) && st.ach[id] > 0)
        st.ach[id]--
    if (r.counted.len() == 0 && ("achPlayers" in st) && st.achPlayers > 0)
        st.achPlayers--
    if (id == "veteran" && p != null && p.IsValid() && ("veterans" in st))
    {
        local nm = DungeonCartoon.PlayerName(p)
        nm = (nm.len() > 20) ? nm.slice(0, 20) : nm
        local i = st.veterans.find(nm)
        if (i != null)
            st.veterans.remove(i)
    }
    DungeonCartoon.StatsDirty = true
}

// The hero aura: a round over - one fewer left (Stats.nut RoundRecap).
function DungeonCartoon::AchRoundOver(p)
{
    DungeonCartoon.AchAdd(p, "rounds", 1)
    local r = DungeonCartoon.AchOf(p)
    if (r != null && r.aura > 0 && ("laststand" in r.on) && DungeonCartoon.AchCounts())   // (round 47: worn rounds only)
    {
        r.aura--
        r.dirty = true
    }
}

// (the small rewards, asked by the code that draws them)
function DungeonCartoon::AchHealColor(owner, color)
{
    return DungeonCartoon.AchWears(owner, "medic") ? DungeonCartoon.AchCfg.gold : color
}

function DungeonCartoon::AchRopeColor(p, color)
{
    return DungeonCartoon.AchWears(p, "hookshot") ? DungeonCartoon.AchCfg.gold : color
}

function DungeonCartoon::AchBlueFire(p)
{
    return p != null && p.IsValid() && DungeonCartoon.AchWears(p, "pyro")
}

// A living human Cartographer: the waypoint arrows are gold.
function DungeonCartoon::AchGoldWaypoints()
{
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.AchWears(p, "explorer"))
            return true
    return false
}

// ---------------------------------------------------------------- !dc trail / !dc glow / !dc achievements
function DungeonCartoon::AchTrailCommand(p, args)
{
    local r = DungeonCartoon.AchOf(p)
    if (r == null)
        return
    local have = []
    foreach (t in DungeonCartoon.AchTrails)
        if (t.id in r.got)
            have.append(t)
    if (have.len() == 0)
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAANo trails yet - survive a stage (each has its colour), beat one in under 10 minutes, or eat 25 of the Tavern's meals.")
        return
    }
    local names = "off"
    foreach (t in have)
        names += ", " + t.name
    local want = null
    if (args.len() > 0)
    {
        if (args[0] == "off")
            want = ""
        foreach (t in have)
            if (t.name == args[0])
                want = t.id
        if (want == null)
        {
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FF6666Not one of yours. \x07AAAAAAYour trails: " + names)
            return
        }
    }
    else
    {
        // the next one (then off)
        local i = -1
        foreach (k, t in have)
            if (t.id == r.trail)
                i = k
        want = (i + 1 < have.len()) ? have[i + 1].id : ""
    }
    r.trail = want
    DungeonCartoon.AchSave(r)
    local d = DungeonCartoon.RecordOf(p)
    if (d != null)
        DungeonCartoon.AchLook(d)
    local shown = "off"
    foreach (t in have)
        if (t.id == want)
            shown = t.name
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0766FF66Trail: \x07FFFFFF" + shown + " \x07AAAAAA(yours: " + names + " - !dc trail <name>)")
}

function DungeonCartoon::AchGlowCommand(p)
{
    local r = DungeonCartoon.AchOf(p)
    if (r == null)
        return
    if (!("untouchable" in r.got))
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAAThe gold glow is Untouchable's - be there when a boss falls without taking a hit.")
        return
    }
    r.glow = !r.glow
    DungeonCartoon.AchSave(r)
    local d = DungeonCartoon.RecordOf(p)
    if (d != null)
        DungeonCartoon.AchLook(d)
    DungeonCartoon.Print(p, DC_PRINT_CHAT, r.glow ? "\x0766FF66Your gold glow is on." : "\x07FF6666Your gold glow is off \x07AAAAAA(!dc glow to turn it back on)")
}

// !dc achievements: theirs, and how far along the counted ones are.
function DungeonCartoon::AchListFor(p)
{
    local r = DungeonCartoon.AchOf(p)
    if (r == null)
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAAAchievements are saved by your SteamID - not ready yet, try again in a moment.")
        return
    }
    local got = "", n = 0
    foreach (a in DungeonCartoon.AchList)
        if (a.id in r.got)
        {
            got += ((n > 0) ? ", " : "") + a.name
            n++
        }
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700Your achievements: \x07FFFFFF" + n + " of " + DungeonCartoon.AchList.len() + ((n > 0) ? " \x07AAAAAA- " + got : ""))
    local c = DungeonCartoon.AchCfg
    local prog = ""
    foreach (key, id in DungeonCartoon.AchCounters)
        if (!(id in r.got))
            prog += DungeonCartoon.AchById[id].name + " " + ((key in r.n) ? r.n[key].tointeger() : 0) + "/" + c[key] + "   "
    foreach (key, more in DungeonCartoon.AchCountersAlso)
        foreach (pair in more)
            if (!(pair[0] in r.got))
                prog += DungeonCartoon.AchById[pair[0]].name + " " + ((key in r.n) ? r.n[key].tointeger() : 0) + "/" + c[pair[1]] + "   "
    if (!("explorer" in r.got))
    {
        local rr = DungeonCartoon.AchRoomsOf(r)
        prog += "Cartographer " + rr[0] + "/" + rr[1] + " rooms   "
    }
    if (!("secrets" in r.got) && DungeonCartoon.AchLeversOf(r)[1] > 0)
    {
        local ll = DungeonCartoon.AchLeversOf(r)
        prog += "Secret Keeper " + ll[0] + "/" + ll[1] + " levers"
    }
    if (prog != "")
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAAOn the way: \x07FFFFFF" + prog)
    local left = ""
    foreach (a in DungeonCartoon.AchList)
        if (!(a.id in r.got) && !(a.id in DungeonCartoon.AchCounted))
            left += ((left == "") ? "" : ", ") + a.name
    if (left != "")
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAAStill to earn: \x07FFFFFF" + left + " \x07AAAAAA(the achievements board in the Hall of Heroes says how)")
}

// ---------------------------------------------------------------- admins: !dc giveach / !dc takeach (round 24 - testing)
// !dc giveach <id | all> [<player>]   !dc takeach <id | all> [<player>]   (no player: themselves; ids: !dc giveach list)
function DungeonCartoon::AchAdminCommand(admin, words)
{
    local give = words[0] == "giveach"
    local what = (words.len() > 1) ? words[1] : ""
    if (what == "" || what == "list")
    {
        local ids = ""
        foreach (i, a in DungeonCartoon.AchList)
            ids += ((i > 0) ? " " : "") + a.id
        DungeonCartoon.Print(admin, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc " + words[0] + " <id | all> [<player>]\x07AAAAAA - ids: " + ids)
        return
    }
    if (what != "all" && !(what in DungeonCartoon.AchById))
    {
        DungeonCartoon.Print(admin, DC_PRINT_CHAT, "\x07FF6666[ADMIN] No achievement '" + ((what.len() > 24) ? what.slice(0, 24) : what) + "' - \x07FFFFFF!dc " + words[0] + " list")
        return
    }
    local target = (words.len() > 2) ? DungeonCartoon.AdminPickPlayer(admin, words[2]) : admin
    if (target == null)
        return
    local r = DungeonCartoon.AchOf(target)
    if (r == null)
    {
        DungeonCartoon.Print(admin, DC_PRINT_CHAT, "\x07FF6666[ADMIN] " + DungeonCartoon.PlayerName(target) + " has no SteamID yet (a bot?) - achievements are saved by it.")
        return
    }
    local n = 0
    foreach (a in DungeonCartoon.AchList)
    {
        if (what != "all" && a.id != what)
            continue
        if (give)
        {
            if (DungeonCartoon.AchUnlock(target, a.id, true))
                n++
        }
        else if (a.id in r.got)
        {
            delete r.got[a.id]
            DungeonCartoon.AchUncount(r, a.id, target)   // (round 30: off the achievements board too)
            n++
        }
    }
    if (!give)
    {
        // (what the taken ones gave: off them)
        foreach (role, th in clone r.skin)
        {
            local keep = false
            foreach (t in DungeonCartoon.SkinThemes)
                if (t.id == th && (("boss_" + t.boss) in r.got))
                    keep = true
            if (!keep)
                delete r.skin[role]
        }
        if (r.trail != "" && !(r.trail in r.got))
            r.trail = ""
        DungeonCartoon.AchSave(r)
        local d = DungeonCartoon.RecordOf(target)
        if (d != null)
        {
            DungeonCartoon.AchLook(d)
            DungeonCartoon.ApplySkin(d.prop, DungeonCartoon.LookSkin(target, d.cfg, d.team))
        }
    }
    DungeonCartoon.Print(admin, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + (give ? "Gave " : "Took ") + n + " achievement" + ((n == 1) ? "" : "s")
        + (give ? " to " : " from ") + DungeonCartoon.PlayerName(target) + " \x07AAAAAA(testing - not counted on the board)")
}

// ---------------------------------------------------------------- the Hall's tables (round 24 - the user: "a new table and a
// tab for the cosmetics and a new menu and even a table for where you can see all the achievements")
// Both are menus like the Class Table's (Classes.nut - the same hold, the same hidden HUD, E or right click closes; its
// pictures pre-rendered: menus_render.py), only for the player using them:
//   THE ACHIEVEMENTS TABLE  (2026-12-12) its categories (AchCats), then a category's achievements - a page each, yours
//                           or not yet and the progress live
//   THE WARDROBE            SKINS: a picture per class, its seven looks (A / D: the look, W / S: the class, CLICK: wear
//                           it - on the worn one: take it off)   R: COSMETICS - what each unlocks, yours (W / S, CLICK: change it)
DungeonCartoon.AchMenuCfg <- {
    // (2026-12-12 - the user: organised, option B: was ach_p<page>_<n>, a full frame per highlighted card - 44 MB)
    // wardrobe_render.py, all 2048 x 1024 (2026-12-19 - the user: full quality): the categories (AchCats), the chosen
    // one highlighted; a category's page - every achievement of it in a row, the chosen one marked by a live arrow
    achCat     = "dungeon_cartoon_materials/menu/ach_cat_%d"
    achList    = "dungeon_cartoon_materials/menu/ach_list_%d"
    achCatXY   = [0.767, 0.600]   // their counts: under the right panel (0-1 of the screen)
    achStatXY  = [0.755, 0.400]   // a category's page: the chosen one's name, yours or not yet, the progress - its right panel
    // the category pages' rows (wardrobe_render.py rows(): in 1024ths of the height) and the arrow's place
    listTop    = 130.0
    listBottom = 994.0
    listGap    = 10.0
    listMaxH   = 150.0
    listArrowX = 0.016
    wardrobe  = "dungeon_cartoon_materials/menu/wardrobe_%s"    // + "class_<n>" (the skins tab - round 47) or "cosmetics_<n>"
    // (round 47) the skins tab: a picture per class (WardrobeRoles' order), its seven looks side by side - the live text
    // goes under the chosen one: its left edge (0-1 of the screen) for each look, and how far down
    skinTextX = [0.022, 0.161, 0.300, 0.440, 0.579, 0.718, 0.858]
    skinTextY = 0.855
    panelX    = 0.735
    cardY     = 0.73      // (round 38: the card menus - the live text under the frame's own detail panel)
    // (2026-12-12 - option B: was best_<n>_<known>, a full frame per highlighted creature - 44 MB) npcs.nut BestiaryCats
    bestCat   = "dungeon_cartoon_materials/menu/bestcat_%d"     // the categories, the chosen one highlighted (2048 x 1024)
    bestPage  = "dungeon_cartoon_materials/menu/bestpage_%d"    // a creature they know (BestiaryList index - 1024 x 512)
    bestUnk   = "dungeon_cartoon_materials/menu/bestunk_%d"     // a category's shared ??? page (1024 x 512)
    bestBoss  = "dungeon_cartoon_materials/menu/bestboss_%s"    // (2026-12-21) a boss they've beaten (its Bestiary kind)
    // where the live text goes (0-1 of the screen - bestiary_render.py draws the pictures round these)
    bestCatXY  = [0.767, 0.655]   // the counts: under the first screen's right panel
    bestListXY = [0.035, 0.245]   // the category's names: the page's left panel
    bestStatXY = [0.684, 0.625]   // what they've seen of it: under the creature
    // (2026-12-12 - the user: the wardrobe and the cosmetics split, the Bestiary's way - wardrobe_render.py; 2048 x 1024)
    wardRole   = "dungeon_cartoon_materials/menu/wardrobe_role_%d"     // the Wardrobe's roles, the chosen one highlighted
    cosCat     = "dungeon_cartoon_materials/menu/wardrobe_coscat_%d"   // the Cosmetics table's categories (WardrobeCosCats)
    cosList    = "dungeon_cartoon_materials/menu/wardrobe_coslist_%d"  // a category's page - its cosmetics in rows (as achList)
    roleTextXY = [0.767, 0.655]   // the roles' live text: under the right panel
    cosCatXY   = [0.767, 0.655]
    cosStatXY  = [0.755, 0.400]   // the chosen one's name, its state, what a click does
    // (2026-12-21 - the user: "It does not have a menu for the shop. I want that") the shopkeeper's: what's on sale in
    // rows (wardrobe_render.py shop_frame - and how gold is earned under them), the live arrow, the right panel live
    shop       = "dungeon_cartoon_materials/menu/shop_list"
    shopStatXY = [0.755, 0.400]
    shopAgain  = 4.0              // a click asks; a second within this long buys
}

::DC_AchBook  <- function() { DungeonCartoon.AchMenuToggle(DC_Caller(this), "ach") }
::DC_Wardrobe <- function() { DungeonCartoon.AchMenuToggle(DC_Caller(this), "wardrobe") }
::DC_Cosmetics <- function() { DungeonCartoon.AchMenuToggle(DC_Caller(this), "cosmetics") }   // (2026-12-12: its own table, split from the Wardrobe)
::DC_Bestiary <- function() { DungeonCartoon.AchMenuToggle(DC_Caller(this), "best") }   // (round 41: the Bestiary table)

// The classes the wardrobe dresses (the human classes with skin sets - the order its pictures show them in)
function DungeonCartoon::WardrobeRoles()
{
    local out = []
    foreach (r in DungeonCartoon.HumanRoles)
        if (!("noSkinSets" in DungeonCartoon.Models[r]))
            out.append(r)
    return out
}

function DungeonCartoon::AchMenuToggle(p, kind)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || !p.IsAlive())
        return false
    local data = DungeonCartoon.RecordOf(p)
    if (data == null)
        return false
    if (DungeonCartoon.ClassMenuIsOpen(data))
    {
        if (Time() - data.menu.t0 >= 0.3)
            DungeonCartoon.ClassMenuClose(data)
        return false
    }
    if (Time() - DungeonCartoon.ClassMenuShutAt(p) < 0.5)
        return false
    if (DungeonCartoon.AchOf(p) == null)
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAAAchievements are saved by your SteamID - not ready yet, try again in a moment.")
        return false
    }
    local eye = p.EyeAngles()
    local roles = DungeonCartoon.WardrobeRoles()
    local cls = (data.team == DC_HUMAN_TEAM) ? roles.find(data.role) : null
    cls = (cls != null) ? cls : 0
    data.menu <- { kind = kind, tab = "skins", set = DungeonCartoon.WardrobeWornIndex(p, roles[cls]), cls = cls, card = 0, yaw = eye.y, pitch = eye.x, t0 = Time(),
                   at = p.GetOrigin(), move = p.GetMoveType(), team = data.team,
                   bview = "cat", bcat = 0,    // (2026-12-12: the Bestiary - its categories first, then a category's creatures)
                   aview = "cat", acat = 0,    // (2026-12-12: the Achievements table the same - its categories, then one's)
                   // (2026-12-12) the Wardrobe: on the class they play (R: the roles) - else the roles; the Cosmetics table:
                   // its categories first
                   wview = ((data.team == DC_HUMAN_TEAM && roles.find(data.role) != null) ? "class" : "role"),
                   wrole = DungeonCartoon.ClassGroupOf(DC_HUMAN_TEAM, roles[cls]), cview = "cat", ccat = 0, cpos = 0,
                   spos = 0, sask = 0.0, sjust = false }   // (2026-12-21: the shop - the chosen row, a click's "again to buy" until when, just bought)
    p.SetAbsVelocity(Vector(0, 0, 0))
    p.SetMoveType(0, 0)
    DungeonCartoon.ClassMenuSound(p, "soundOpen")
    local hh = NetProps.GetPropInt(p, "m_Local.m_iHideHUD")
    data.menu.hud <- DungeonCartoon.ClassMenuCfg.hideHud & ~hh
    NetProps.SetPropInt(p, "m_Local.m_iHideHUD", hh | DungeonCartoon.ClassMenuCfg.hideHud)
    foreach (ch in [1, 2, 3, 4, 5])
    {
        DungeonCartoon.MenuTextNow = true
        DungeonCartoon.ScreenText(p, ch, " ", "255 255 255", -1, 0.5, 0.05, 0.0, 0.0)
        DungeonCartoon.MenuTextNow = false
    }
    ClientPrint(p, DC_PRINT_CENTER, " ")
    if (kind == "ach" || kind == "cosmetics")
        DungeonCartoon.AchCountChat(p, kind)   // (round 47: the count in chat - not in the panel's text)
    DungeonCartoon.AchMenuShow(data)
    return true
}

// (Classes.nut ClassMenuThink hands these menus over: every think while one is open)
function DungeonCartoon::AchMenuThink(data, buttons, pressed)
{
    local m = data.menu
    local p = data.player
    if (!p.IsAlive() || (p.GetOrigin() - m.at).Length() > DungeonCartoon.ClassMenuCfg.leaveDist)
    {
        DungeonCartoon.ClassMenuClose(data)
        return
    }
    if (Time() - m.t0 < 0.3)
        pressed = 0
    // (2026-12-21 - the user: "right click does not allow you to go back") inside a category / a class RIGHT CLICK goes
    // back out, as A (the wardrobe's R) does; on the first screen it closes, as before. E always closes.
    local inside = (m.kind == "ach" && m.aview != "cat") || (m.kind == "best" && m.bview != "cat")
                || (m.kind == "cosmetics" && m.cview != "cat") || (m.kind == "wardrobe" && m.wview != "role")
    if ((pressed & IN_USE) || ((pressed & IN_ATTACK2) && !inside))
    {
        DungeonCartoon.ClassMenuClose(data)
        return
    }
    local back = (pressed & IN_ATTACK2) != 0
    local dx = 0, dy = 0
    if (pressed & IN_MOVELEFT) dx = -1
    if (pressed & IN_MOVERIGHT) dx = 1
    if (pressed & IN_FORWARD) dy = -1
    if (pressed & IN_BACK) dy = 1
    // the mouse: a step for every 10 degrees
    local eye = p.EyeAngles()
    local turn = eye.y - m.yaw
    while (turn > 180.0) turn -= 360.0
    while (turn < -180.0) turn += 360.0
    if (fabs(turn) >= DungeonCartoon.ClassMenuCfg.stepYaw)
    {
        m.yaw = eye.y
        dx = (turn > 0.0) ? -1 : 1
    }
    if (fabs(eye.x - m.pitch) >= DungeonCartoon.ClassMenuCfg.stepPitch)
    {
        dy = (eye.x > m.pitch) ? 1 : -1
        m.pitch = eye.x
    }
    local changed = false
    if (m.kind == "shop")
    {
        // (2026-12-21) W / S the item, a click: buy it - a second click within shopAgain s (1000 gold on one misclick: no)
        local n = DungeonCartoon.ShopCfg.items.len()
        if (dy != 0) { m.spos = ((m.spos + dy) % n + n) % n; m.sask = 0.0; m.sjust = false; changed = true }
        if (pressed & IN_ATTACK1) { DungeonCartoon.ShopClick(data); changed = true }
        if (m.sask > 0.0 && Time() > m.sask) { m.sask = 0.0; changed = true }   // (the ask ran out: the panel back)
    }
    else if (m.kind == "ach")
    {
        // (2026-12-12 - option B, as the Bestiary) the categories: W / S choose, D / SPACE / a click opens one; in a
        // category W / S its achievements, A back
        local nc = DungeonCartoon.AchCats.len()
        if (m.aview == "cat")
        {
            if (dy != 0) { m.acat = ((m.acat + dy) % nc + nc) % nc; changed = true }
            if (pressed & (IN_MOVERIGHT | IN_JUMP | IN_ATTACK1)) { m.aview = "list"; m.card = 0; changed = true }
        }
        else
        {
            local n = DungeonCartoon.AchCats[m.acat].ids.len()
            if (dy != 0) { m.card = ((m.card + dy) % n + n) % n; changed = true }
            if (back || (pressed & IN_MOVELEFT)) { m.aview = "cat"; m.card = 0; changed = true }
        }
    }
    else if (m.kind == "best")
    {
        // (2026-12-12 - option B) the categories: W / S choose, D / SPACE / a click opens one; in a category W / S its
        // creatures, A back. (The mouse's up / down as W / S; turning doesn't open or leave - by keys only.)
        local nc = DungeonCartoon.BestiaryCats.len()
        if (m.bview == "cat")
        {
            if (dy != 0) { m.bcat = ((m.bcat + dy) % nc + nc) % nc; changed = true }
            if (pressed & (IN_MOVERIGHT | IN_JUMP | IN_ATTACK1)) { m.bview = "list"; m.card = 0; changed = true }
        }
        else
        {
            local n = DungeonCartoon.BestiaryCats[m.bcat].kinds.len()
            if (dy != 0) { m.card = ((m.card + dy) % n + n) % n; changed = true }
            if (back || (pressed & IN_MOVELEFT)) { m.bview = "cat"; m.card = 0; changed = true }
        }
    }
    else if (m.kind == "wardrobe")
    {
        // (2026-12-12 - the user: the wardrobe the Bestiary's way) the roles: W / S choose, D / SPACE / a click opens one
        // on its first class; a class: A / D its looks, W / S the role's other classes, a click wears it, R the roles
        local roles = DungeonCartoon.WardrobeRoles()
        local ng = DungeonCartoon.ClassGroups(DC_HUMAN_TEAM).len()
        if (m.wview == "role")
        {
            if (dy != 0) { m.wrole = ((m.wrole + dy) % ng + ng) % ng; changed = true }
            local mem = DungeonCartoon.WardrobeGroup(m.wrole)
            if ((pressed & (IN_MOVERIGHT | IN_JUMP | IN_ATTACK1)) && mem.len() > 0)
            {
                m.wview = "class"
                m.cls = mem[0]
                m.set = DungeonCartoon.WardrobeWornIndex(p, roles[m.cls])
                changed = true
            }
        }
        else
        {
            local ns = DungeonCartoon.SkinThemes.len() + 1
            local g = DungeonCartoon.ClassGroupOf(DC_HUMAN_TEAM, roles[m.cls])
            if (back || (pressed & IN_RELOAD))
            {
                m.wview = "role"
                m.wrole = g
                changed = true
            }
            else
            {
                if (dx != 0) { m.set = ((m.set + dx) % ns + ns) % ns; changed = true }
                local mem = DungeonCartoon.WardrobeGroup(g)
                if (dy != 0 && mem.len() > 0)
                {
                    local at = mem.find(m.cls)
                    at = (at == null) ? 0 : ((at + dy) % mem.len() + mem.len()) % mem.len()
                    m.cls = mem[at]
                    m.set = DungeonCartoon.WardrobeWornIndex(p, roles[m.cls])   // (round 47: each class opens on the look it wears)
                    changed = true
                }
                if (pressed & IN_ATTACK1)
                {
                    DungeonCartoon.WardrobeWear(data)
                    changed = true
                }
            }
        }
    }
    else if (m.kind == "cosmetics")
    {
        // (2026-12-12) the categories: W / S choose, D / SPACE / a click opens one; in one: W / S its cosmetics, a click
        // changes the chosen one, A back
        local cats = DungeonCartoon.WardrobeCosCats
        if (m.cview == "cat")
        {
            if (dy != 0) { m.ccat = ((m.ccat + dy) % cats.len() + cats.len()) % cats.len(); changed = true }
            if (pressed & (IN_MOVERIGHT | IN_JUMP | IN_ATTACK1)) { m.cview = "list"; m.cpos = 0; changed = true }
        }
        else
        {
            local n = cats[m.ccat].cards.len()
            if (dy != 0) { m.cpos = ((m.cpos + dy) % n + n) % n; changed = true }
            if (back || (pressed & IN_MOVELEFT)) { m.cview = "cat"; changed = true }
            else if (pressed & IN_ATTACK1)
            {
                DungeonCartoon.WardrobeUseCard(data, DungeonCartoon.WardrobeCards[DungeonCartoon.WardrobeCardIndex(cats[m.ccat].cards[m.cpos])])
                changed = true
            }
        }
    }
    if (changed)
    {
        DungeonCartoon.ClassMenuSound(p, "soundMove", 100)
        DungeonCartoon.AchMenuShow(data)
    }
}

function DungeonCartoon::AchMenuShow(data)
{
    local m = data.menu
    local p = data.player
    local c = DungeonCartoon.AchMenuCfg
    local r = DungeonCartoon.AchOf(p)
    local line = ""
    if (m.kind == "shop")
    {
        local items = DungeonCartoon.ShopCfg.items
        if (m.spos >= items.len())
            m.spos = 0
        p.SetScriptOverlayMaterial(c.shop)
        DungeonCartoon.MenuArrow(p, DungeonCartoon.MenuRowY(DungeonCartoon.ShopCfg.rows, m.spos))   // (2026-12-21: rows sized for 8)
        DungeonCartoon.MenuText(p, DungeonCartoon.ShopPanelText(p, m), "255 210 90", c.shopStatXY[0], c.shopStatXY[1], 30.0, 0.0, 0.1)
        return
    }
    if (m.kind == "ach")
    {
        // (2026-12-12 - option B) the categories' picture and their counts - or a category's: the achievement's page, the
        // names (yours marked) down the left, yours / not yet / the progress under it
        local cats = DungeonCartoon.AchCats
        if (!("aview" in m) || m.acat >= cats.len())
        {
            m.aview <- "cat"
            m.acat <- 0
        }
        local list = " ", xy = c.achCatXY
        if (m.aview == "cat")
        {
            p.SetScriptOverlayMaterial(format(c.achCat, m.acat))
            line = DungeonCartoon.AchCatText(r)
        }
        else
        {
            local ids = cats[m.acat].ids
            if (m.card >= ids.len())
                m.card = ids.len() - 1
            local i = DungeonCartoon.AchIndex(ids[m.card])
            p.SetScriptOverlayMaterial(format(c.achList, m.acat))
            list = ">>"
            line = DungeonCartoon.AchPageText(p, m.acat, m.card)
            xy = c.achStatXY
        }
        DungeonCartoon.MenuArrow(p, (list == " ") ? null : DungeonCartoon.MenuRowY(cats[m.acat].ids.len(), m.card))
        DungeonCartoon.MenuText(p, line, "255 210 90", xy[0], xy[1], 30.0, 0.0, 0.1)
        return
    }
    else if (m.kind == "best")
    {
        // (2026-12-12 - option B) the categories' picture and their counts - or a category's: the creature's page if they
        // know it (its shared ??? page if not), the names down the left, what they've seen of it under it
        local cats = DungeonCartoon.BestiaryCats
        if (!("bview" in m) || m.bcat >= cats.len())
        {
            m.bview <- "cat"
            m.bcat <- 0
        }
        local list = " ", xy = c.bestCatXY
        if (m.bview == "cat")
        {
            p.SetScriptOverlayMaterial(format(c.bestCat, m.bcat))
            line = DungeonCartoon.BestiaryCatText(r)
        }
        else
        {
            local kinds = cats[m.bcat].kinds
            if (m.card >= kinds.len())
                m.card = kinds.len() - 1
            local kind = kinds[m.card]
            p.SetScriptOverlayMaterial(!DungeonCartoon.BestiaryKnows(r, kind) ? format(c.bestUnk, m.bcat)
                                       : DungeonCartoon.BestiaryIsBoss(kind) ? format(c.bestBoss, kind)
                                       : format(c.bestPage, DungeonCartoon.BestiaryList.find(kind)))
            list = DungeonCartoon.BestiaryListText(r, m.bcat, m.card)
            line = DungeonCartoon.BestiaryCardText(r, kind)
            xy = c.bestStatXY
        }
        DungeonCartoon.MenuTextNow = true   // (channel 1: the names - ClassMenuClose clears it, as the class menu's order line)
        try { DungeonCartoon.ScreenText(p, 1, list, "255 210 90", c.bestListXY[0], c.bestListXY[1], (list == " ") ? 0.05 : 30.0, 0.0, (list == " ") ? 0.0 : 0.1) }
        catch (err) { DungeonCartoon.MenuTextNow = false; throw err }
        DungeonCartoon.MenuTextNow = false
        DungeonCartoon.MenuText(p, line, "255 210 90", xy[0], xy[1], 30.0, 0.0, 0.1)
        return
    }
    else if (m.kind == "cosmetics")
    {
        // (2026-12-12) the categories' picture and their counts - or a category's: the cosmetic's page, the names (and
        // their states) down the left, its state and what a click does under it
        local cats = DungeonCartoon.WardrobeCosCats
        if (m.ccat >= cats.len())
            m.ccat = 0
        local list = " ", xy = c.cosCatXY
        if (m.cview == "cat")
        {
            p.SetScriptOverlayMaterial(format(c.cosCat, m.ccat))
            line = DungeonCartoon.WardrobeCosCatText(r)
        }
        else
        {
            local ids = cats[m.ccat].cards
            if (m.cpos >= ids.len())
                m.cpos = ids.len() - 1
            local i = DungeonCartoon.WardrobeCardIndex(ids[m.cpos])
            p.SetScriptOverlayMaterial(format(c.cosList, m.ccat))
            list = ">>"
            line = DungeonCartoon.WardrobeCards[i].name + "\n\n" + DungeonCartoon.WardrobeCardText(p, i)
            xy = c.cosStatXY
        }
        DungeonCartoon.MenuArrow(p, (list == " ") ? null : DungeonCartoon.MenuRowY(cats[m.ccat].cards.len(), m.cpos))
        DungeonCartoon.MenuText(p, line, "255 210 90", xy[0], xy[1], 30.0, 0.0, 0.1)
        return
    }
    else if (m.wview == "role")
    {
        // (2026-12-12) the Wardrobe's roles - the chosen one highlighted; their sets under the panel
        if (m.wrole >= DungeonCartoon.ClassGroups(DC_HUMAN_TEAM).len())
            m.wrole = 0
        p.SetScriptOverlayMaterial(format(c.wardRole, m.wrole))
        line = DungeonCartoon.WardrobeRoleText(r)
        DungeonCartoon.MenuText(p, line, "255 210 90", c.roleTextXY[0], c.roleTextXY[1], 30.0, 0.0, 0.1)
        return
    }
    else
    {
        // (round 47) the picture for this class: its seven looks side by side (the keys, each look's name and where it
        // comes from on it); the live text under the chosen look - which it is to them, what a click does. A fixed set of
        // texts (each pooled once).
        local sets = ["default"]
        foreach (t in DungeonCartoon.SkinThemes)
            sets.append(t.id)
        local set = sets[m.set]
        local roles = DungeonCartoon.WardrobeRoles()
        local ci = m.cls % roles.len()
        local role = roles[ci]
        p.SetScriptOverlayMaterial(format(c.wardrobe, "class_" + ci))
        local wearing = (r != null && (role in r.skin)) ? r.skin[role] : "default"
        line = "^  ^  ^  ^\n"
        if (set == wearing)
            line += (set == "default") ? "WEARING IT\n(its own look)" : "WEARING IT\nCLICK: take it off"
        else if (DungeonCartoon.WardrobeHas(r, set))
            line += ((set == "default") ? "CLICK: back to\nits own look" : "YOURS\nCLICK: wear it") + "\n(wearing: " + DungeonCartoon.SkinThemeName(wearing) + ")"
        else
        {
            foreach (t in DungeonCartoon.SkinThemes)
                if (t.id == set)
                    line += "LOCKED\nearn " + DungeonCartoon.AchById["boss_" + t.boss].name
        }
        DungeonCartoon.MenuText(p, line, "255 210 90", c.skinTextX[m.set % c.skinTextX.len()], c.skinTextY, 30.0, 0.0, 0.1)
        return
    }
}

// (2026-12-12) an achievement's place in AchList (its page's number)
function DungeonCartoon::AchIndex(id)
{
    foreach (i, a in DungeonCartoon.AchList)
        if (a.id == id)
            return i
    return 0
}

// the Achievements table's first screen, live: how many they have, in each category
function DungeonCartoon::AchCatText(r)
{
    local all = 0, lines = ""
    foreach (cat in DungeonCartoon.AchCats)
    {
        local n = 0
        foreach (id in cat.ids)
            if (r != null && (id in r.got))
                n++
        all += n
        lines += "\n" + cat.label + ": " + n + " / " + cat.ids.len()
    }
    return "YOURS: " + all + " / " + DungeonCartoon.AchList.len() + "\n" + lines
}

// (2026-12-19) a category page's row: the middle of row i of n, 0-1 of the screen (wardrobe_render.py rows() - the same sums)
function DungeonCartoon::MenuRowY(n, i)
{
    local c = DungeonCartoon.AchMenuCfg
    local h = (c.listBottom - c.listTop - (n - 1) * c.listGap) / n
    if (h > c.listMaxH)
        h = c.listMaxH
    return (c.listTop + i * (h + c.listGap) + h * 0.5) / 1024.0
}

// the arrow by the chosen row (channel 1 - ClassMenuClose clears it); y null: none (a category screen)
function DungeonCartoon::MenuArrow(p, y)
{
    DungeonCartoon.MenuTextNow = true
    try { DungeonCartoon.ScreenText(p, 1, (y == null) ? " " : ">>", "255 210 90", DungeonCartoon.AchMenuCfg.listArrowX, (y == null) ? 0.5 : y - 0.014,
                                    (y == null) ? 0.05 : 30.0, 0.0, 0.0) }
    catch (err) { DungeonCartoon.MenuTextNow = false; throw err }
    DungeonCartoon.MenuTextNow = false
}

// a category page's live panel: the chosen one's name, yours or not yet (its progress), how many of the category are theirs
function DungeonCartoon::AchPageText(p, c, sel)
{
    local r = DungeonCartoon.AchOf(p)
    local ids = DungeonCartoon.AchCats[c].ids
    local n = 0
    foreach (id in ids)
        if (r != null && (id in r.got))
            n++
    return DungeonCartoon.AchById[ids[sel]].name + "\n\n" + DungeonCartoon.AchCardText(p, DungeonCartoon.AchIndex(ids[sel])) + "\n" + DungeonCartoon.AchCats[c].label + ": " + n + " / " + ids.len()
}

function DungeonCartoon::WardrobeHas(r, set)
{
    if (set == "default")
        return true
    if (r == null)
        return false
    foreach (t in DungeonCartoon.SkinThemes)
        if (t.id == set)
            return ("boss_" + t.boss) in r.got
    return false
}

// (2026-12-12) a role page's wardrobe classes: their places in WardrobeRoles, in its order (the switched-off ones left out
// - wardrobe_render.py's ROLE_MEMBERS: the "class n of m" on each class's picture)
function DungeonCartoon::WardrobeGroup(g)
{
    local out = []
    foreach (i, r in DungeonCartoon.WardrobeRoles())
        if (DungeonCartoon.ClassGroupOf(DC_HUMAN_TEAM, r) == g && !DungeonCartoon.RoleOff(r))
            out.append(i)
    return out
}

function DungeonCartoon::WardrobeCardIndex(id)
{
    foreach (i, c in DungeonCartoon.WardrobeCards)
        if (c.id == id)
            return i
    return 0
}

// the Wardrobe's roles screen, live: the skin sets they've earned
function DungeonCartoon::WardrobeRoleText(r)
{
    local n = 0, names = ""
    foreach (t in DungeonCartoon.SkinThemes)
        if (DungeonCartoon.WardrobeHas(r, t.id))
        {
            n++
            names += "\n" + DungeonCartoon.SkinThemeName(t.id)
        }
    return "SKIN SETS: " + n + " / " + DungeonCartoon.SkinThemes.len() + ((n > 0) ? "\n" + names : "\n\nBeat the bosses to earn them")
}

// a cosmetic's state, a word (the Cosmetics table's list)
function DungeonCartoon::WardrobeCardState(r, card)
{
    if (r == null || !(card.id in r.got))
        return "locked"
    if (card.kind == "trail")
        return (r.trail == card.id) ? "WORN" : "yours"
    if (card.kind == "glow")
        return r.glow ? "ON" : "off"
    if (card.kind == "fire")
        return r.fire ? "ON" : "off"
    if (card.kind == "aura")
        return (r.aura <= 0) ? "used up" : (("laststand" in r.on) ? "ON" : "off")
    return (card.id in r.on) ? "ON" : "off"
}

// the Cosmetics table's first screen, live: how many they have, in each category
function DungeonCartoon::WardrobeCosCatText(r)
{
    local all = 0, lines = ""
    foreach (cat in DungeonCartoon.WardrobeCosCats)
    {
        local n = 0
        foreach (id in cat.cards)
            if (r != null && (id in r.got))
                n++
        all += n
        lines += "\n" + cat.label + ": " + n + " / " + cat.cards.len()
    }
    return "YOURS: " + all + " / " + DungeonCartoon.WardrobeCards.len() + "\n" + lines
}


// (round 47) which look a class wears for them: 0 its own, 1.. a set (SkinThemes' order) - the skins tab opens on it
function DungeonCartoon::WardrobeWornIndex(p, role)
{
    local r = DungeonCartoon.AchOf(p)
    if (r == null || !(role in r.skin))
        return 0
    foreach (i, t in DungeonCartoon.SkinThemes)
        if (t.id == r.skin[role])
            return i + 1
    return 0
}

// CLICK on the skins tab: the highlighted set on the highlighted class (theirs - saved); (round 47) a click on the set
// it already wears takes it off (back to its own look - like the cosmetics' switches). Nothing is ever worn by itself.
function DungeonCartoon::WardrobeWear(data)
{
    local m = data.menu
    local p = data.player
    local r = DungeonCartoon.AchOf(p)
    local sets = ["default"]
    foreach (t in DungeonCartoon.SkinThemes)
        sets.append(t.id)
    local set = sets[m.set]
    local role = DungeonCartoon.WardrobeRoles()[m.cls]
    if (r == null || !DungeonCartoon.WardrobeHas(r, set))
    {
        DungeonCartoon.ClassMenuSound(p, "soundMove", 60)
        return
    }
    if (set != "default" && (role in r.skin) && r.skin[role] == set)
        set = "default"   // (worn: off again)
    if (set == "default")
    {
        if (role in r.skin)
            delete r.skin[role]
    }
    else
        r.skin[role] <- set
    DungeonCartoon.AchSave(r)
    if (DungeonCartoon.RoleFamily(data.role) == role && data.team == DC_HUMAN_TEAM)   // (round 47: a Druid's form too)
        DungeonCartoon.ApplySkin(data.prop, DungeonCartoon.LookSkin(p, data.cfg, DC_HUMAN_TEAM))
    DungeonCartoon.ClassMenuSound(p, "soundPick", 130)
}

// The cosmetics tab's lines: what they have that can be switched (a trail - each, off; the gold glow)
// (round 38) the panel for the highlighted cosmetics card: its name, yours or not (how to earn it), its state, what a
// click does; then how many of them they have; the keys. (A fixed set of texts - each one pooled once.)
function DungeonCartoon::WardrobeCardText(p, i)
{
    local r = DungeonCartoon.AchOf(p)
    local card = DungeonCartoon.WardrobeCards[i]
    local mine = r != null && (card.id in r.got)
    local s = ""
    if (!mine)
        s += ("shop" in card) ? "LOCKED - buy it at the\nTavern's shop\n" : "LOCKED - earn " + DungeonCartoon.AchById[card.id].name + "\n"
    else if (card.kind == "trail")
        s += (r.trail == card.id) ? "WORN\n\nCLICK: take it off\n" : "Yours\n\nCLICK: wear it\n"
    else if (card.kind == "glow")
        s += r.glow ? "ON\n\nCLICK: turn it off\n" : "OFF\n\nCLICK: turn it on\n"
    else if (card.kind == "fire")
        s += r.fire ? "ON\n\nCLICK: turn it off\n" : "OFF\n\nCLICK: turn it on\n"
    else if (card.kind == "aura")
        s += (r.aura > 0) ? (("laststand" in r.on) ? "ON" : "OFF") + " - " + r.aura + " round" + ((r.aura == 1) ? "" : "s") + " left\n\nCLICK: turn it " + (("laststand" in r.on) ? "off" : "on") + "\n"
                          : "Used up - be the last one\nstanding again\n"
    else
        s += (card.id in r.on) ? "ON\n\nCLICK: turn it off\n" : "OFF\n\nCLICK: turn it on\n"   // (round 47: a switch, off until turned on)
    // (round 47 - the string pool: how many they have - every count a new text - is in chat when the tab opens: WardrobeCountChat)
    return s   // (2026-12-12: the keys are on the picture)
}

// (round 47 - the string pool) a count in a menu: in chat (not pooled), once as the menu / tab opens
function DungeonCartoon::AchCountChat(p, kind)
{
    local r = DungeonCartoon.AchOf(p)
    if (r == null)
        return
    local list = (kind == "cosmetics") ? DungeonCartoon.WardrobeCards : DungeonCartoon.AchList
    local n = 0
    foreach (x in list)
        if (x.id in r.got)
            n++
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700" + ((kind == "cosmetics") ? "Your cosmetics: " : "Your achievements: ") + "\x07FFFFFF" + n + " of " + list.len())
}

// (round 47 - the string pool) progress on a menu card: in 10% steps (a few texts - not every count)
function DungeonCartoon::AchPct(have, goal)
{
    if (goal <= 0)
        return "0%"
    local k = (have * 10.0 / goal).tointeger()
    if (k > 9)
        k = 9   // (not done yet - 100% is the achievement itself)
    if (k < 0)
        k = 0
    return (k * 10) + "%"
}

// (round 38) the achievements table's panel for the chosen achievement - what's theirs (its page shows the achievement):
// yours or not yet, their progress on a counted one
function DungeonCartoon::AchCardText(p, i)
{
    local r = DungeonCartoon.AchOf(p)
    local a = DungeonCartoon.AchList[i]
    local s = (r != null && (a.id in r.got)) ? "YOURS\n" : "NOT YET\n"
    if (r != null && !(a.id in r.got))
    {
        local c = DungeonCartoon.AchCfg
        // (round 47 - the string pool: in 10% steps - AchPct; the exact count: !dc achievements, in chat)
        foreach (key, id in DungeonCartoon.AchCounters)
            if (id == a.id)
                s += "Progress: " + DungeonCartoon.AchPct((key in r.n) ? r.n[key] : 0, c[key]) + "\n"
        foreach (key, more in DungeonCartoon.AchCountersAlso)
            foreach (pair in more)
                if (pair[0] == a.id)
                    s += "Progress: " + DungeonCartoon.AchPct((key in r.n) ? r.n[key] : 0, c[pair[1]]) + "\n"
        if (a.id == "explorer")
        {
            local rr = DungeonCartoon.AchRoomsOf(r)
            s += "Rooms: " + DungeonCartoon.AchPct(rr[0], rr[1]) + "\n"
        }
        if (a.id == "secrets")
        {
            local ll = DungeonCartoon.AchLeversOf(r)
            s += "Levers: " + ll[0] + " / " + ll[1] + "\n"
        }
    }
    // (round 47 - the string pool: how many they have - in chat as the table opens: AchCountChat)
    return s   // (2026-12-12: the keys are on the picture)
}

// (round 38) CLICK on a cosmetics card: a trail worn (or taken off), the glow / fire trail on or off; the rest: nothing to do
function DungeonCartoon::WardrobeUseCard(data, card)
{
    local p = data.player
    local r = DungeonCartoon.AchOf(p)
    if (r == null || !(card.id in r.got))
        return false
    if (card.kind == "trail")
    {
        local name = "off"
        foreach (tr in DungeonCartoon.AchTrails)
            if (tr.id == card.id && r.trail != card.id)
                name = tr.name
        DungeonCartoon.AchTrailCommand(p, [name])
    }
    else if (card.kind == "glow" || card.kind == "fire")
        DungeonCartoon.WardrobeToggle(data, card.kind)
    else if (card.kind == "aura" || card.kind == "always")
    {
        // (round 47) a switch: on / off - saved
        if (card.kind == "aura" && r.aura <= 0)
            return false
        if (card.id in r.on)
            delete r.on[card.id]
        else
            r.on[card.id] <- true
        DungeonCartoon.AchSave(r)
        DungeonCartoon.AchLook(data)
    }
    else
        return false
    DungeonCartoon.ClassMenuSound(p, "soundPick", 120)
    return true
}

function DungeonCartoon::WardrobeToggle(data, id)
{
    local p = data.player
    if (id == "trail")
    {
        DungeonCartoon.AchTrailCommand(p, [])   // (the next one - then off)
        DungeonCartoon.ClassMenuSound(p, "soundPick", 120)
    }
    else if (id == "glow")
    {
        DungeonCartoon.AchGlowCommand(p)
        DungeonCartoon.ClassMenuSound(p, "soundPick", 120)
    }
    else if (id == "fire")
    {
        // (round 37) Mother of Monsters' green fire trail on / off
        local r = DungeonCartoon.AchOf(p)
        if (r == null || !("mother" in r.got))
            return
        r.fire = !r.fire
        DungeonCartoon.AchSave(r)
        DungeonCartoon.AchLook(data)
        DungeonCartoon.ClassMenuSound(p, "soundPick", 120)
    }
}

// ---------------------------------------------------------------- the boards (Stats.nut StatsBoard sends them)
// The achievements board: each one and how many players have it - two columns - then the Veterans.
function DungeonCartoon::AchBoardLines()
{
    local st = DungeonCartoon.Stats
    local counts = (st != null && ("ach" in st)) ? st.ach : {}
    local L = []
    local total = 0
    foreach (a in DungeonCartoon.AchList)
    {
        local n = (a.id in counts) ? counts[a.id] : 0
        L.append(a.name + "  " + n)
        total += n
    }
    // (round 35: the board has StatsCfg.achLines - 1 lines for them - round 46: three columns of 12, 36 - past that, the last ones share its last line)
    local room = DungeonCartoon.StatsCfg.achLines - 1
    while (L.len() > room)
        L[room - 1] = L[room - 1] + "   " + L.remove(room)
    while (L.len() < room)
        L.append(" ")   // (round 46: fewer than its lines - the rest blank, the total on its own line under the title)
    // (its last line goes under the title: the server's total - Stats.nut counts the players)
    local players = (st != null && ("achPlayers" in st)) ? st.achPlayers : 0
    L.append(total + " earned in all, by " + players + " player" + ((players == 1) ? "" : "s"))
    return L
}

// ...and its Veterans (the badge - 50 rounds), a few names a line.
function DungeonCartoon::VeteranLines(n, width)
{
    local st = DungeonCartoon.Stats
    local names = (st != null && ("veterans" in st)) ? st.veterans : []
    local L = []
    local line = ""
    foreach (i, nm in names)
    {
        if (line != "" && line.len() + 3 + nm.len() > width)
        {
            if (L.len() == n - 1)
            {
                line += "  ...and " + (names.len() - i) + " more"
                break
            }
            L.append(line)
            line = ""
        }
        line += ((line == "") ? "" : ",  ") + nm
    }
    if (line != "")
        L.append(line)
    if (L.len() == 0)
        L.append("none yet - play 50 rounds")
    return L
}

// The Hall's plaque: the best on the training dummies (damage, then healing).
function DungeonCartoon::PlaqueLines()
{
    local st = DungeonCartoon.Stats
    local pl = (st != null && ("plaque" in st)) ? st.plaque : { dps = {}, hps = {} }
    local L = ["~ HALL OF RECORDS ~", "the training dummies' best"]
    foreach (part in [["DAMAGE A SECOND", pl.dps, 5, " DPS"], ["HEALING A SECOND", pl.hps, 3, " HPS"]])
    {
        L.append(part[0])
        local rows = []
        foreach (nm, v in part[1])
            rows.append([nm, v])
        rows.sort(function(a, b) { return (b[1] > a[1]) ? 1 : ((b[1] < a[1]) ? -1 : 0) })
        for (local i = 0; i < part[2]; i++)
            L.append((i < rows.len()) ? (i + 1) + ". " + rows[i][0] + "  " + (rows[i][1] + 0.5).tointeger() + part[3] : " ")
    }
    return L
}

// (2026-10-30 - the user: "winning a stage as a human for the achievement should only be given if the specific user exits the
// door I noticed it gives the achievement to all living humans if 1 guy goes out of the door") who of them got out: as the
// end judges it (NukeSafe - at the safe islet, in the room it was won in, through the portal home)
function DungeonCartoon::AchStageOut(humans)
{
    local d = DungeonCartoon
    if (!d.JourneyOn())
        return humans
    local safe = Entities.FindByName(null, "dc_stage_safe_" + d.StageId())
    local r = d.StageCfg.safeRadius
    local out = []
    foreach (p in humans)
        if (p.IsValid() && d.NukeSafe(p, safe, r))
            out.append(p)
    return out
}

function DungeonCartoon::AchStageGive(id, out, alive, secs)
{
    if (!DungeonCartoon.AchCounts())
        return
    foreach (p in out)
    {
        if (!p.IsValid() || DungeonCartoon.IsBot(p))
            continue
        DungeonCartoon.AchUnlock(p, "stage_" + id)
        if (!(p.entindex() in DungeonCartoon.AchRound.wounded) && p.GetTeam() == DC_HUMAN_TEAM)
        {
            DungeonCartoon.AchAdd(p, "clean")      // (b1, later: Shinobi - ten of them; 2026-12-21: Ghost Protocol, the Spy's, gone)
        }
        if (p.GetTeam() == DC_HUMAN_TEAM)
            DungeonCartoon.AchAdd(p, "stages")         // (2026-12-10: Headliner - Nightshade)
        if (secs > 0.0 && secs < DungeonCartoon.AchCfg.speed)
            DungeonCartoon.AchUnlock(p, "speedrun")
    }
    if (alive == 1 && out.len() == 1 && out[0].IsValid())
    {
        local p = out[0]
        DungeonCartoon.AchUnlock(p, "laststand")
        local r = DungeonCartoon.AchOf(p)
        if (r != null && DungeonCartoon.AchCounts())
        {
            r.aura = DungeonCartoon.AchCfg.auraRounds   // (every time it happens: the next rounds)
            DungeonCartoon.AchSave(r)
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700The last one standing! \x07FFFFFFA hero's aura for " + r.aura + " rounds \x07AAAAAA- switch it on in the Wardrobe (it counts down only while it's on)")
        }
    }
}

// (2026-10-30 - the user: "Why dont you add it per human player for when they exit ?") each human's own moment: everyone out
// since the last look gets the stage now, on their own time. From the first one out (AchStagePend) twice a second
// (JourneyThink), and once more at the end, before it kills whoever didn't make it. `final`: that last look - the last one
// standing is only known then. A human whose pick is already made (pd.done) isn't looked at again.
function DungeonCartoon::AchStageCheck(now, final)
{
    local d = DungeonCartoon
    local pd = d.AchStagePend
    if (pd == null)
        return
    if (!d.StatsReady())
    {
        if (final)
            d.AchStagePend = null
        return
    }
    pd.next = now + 0.5
    local alive = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
            alive.append(p)
    local out = d.AchStageOut(alive), fresh = []
    foreach (p in out)
        if (!(p.entindex() in pd.done))
        {
            pd.done[p.entindex()] <- true
            fresh.append(p)
        }
    local secs = (pd.t0 >= 0.0) ? now - pd.t0 : -1.0
    if (fresh.len() > 0)
    {
        d.StatStageOut(fresh, pd.id, pd.marathon)   // (2026-10-30: their own win, their class's, their run's stage - stats.nut)
        d.AchStageGive(pd.id, fresh, 0, secs)
    }
    if (final)
    {
        d.AchStagePend = null
        if (alive.len() == 1 && out.len() == 1)
            d.AchStageGive(pd.id, out, 1, secs)
    }
}

// The stage is won (StatStageWon: the first one out; StatMarathonLeg: the run's end of it - the looks began at its first one
// out, MarathonStageReached). Only one human left: nobody else to wait for.
function DungeonCartoon::AchStageWon(id, humans, secs, marathon = false)
{
    local d = DungeonCartoon
    if (!d.StatsReady())
        return
    if (!d.JourneyOn())
    {
        d.StatStageOut(humans, id, marathon)
        d.AchStageGive(id, humans, humans.len(), secs)
        return
    }
    if (d.AchStagePend == null || d.AchStagePend.id != id)
        d.AchStagePend = { id = id, t0 = (secs > 0.0) ? Time() - secs : -1.0, next = 0.0, done = {}, marathon = marathon }
    d.AchStageCheck(Time(), d.Journey.nuked || humans.len() == 1)
}

// (a Marathon's stage: StageComplete stops at MarathonStageReached - the first one out starts the looks here)
if (!("MarathonStageReachedAchOwn" in DungeonCartoon))
    DungeonCartoon.MarathonStageReachedAchOwn <- DungeonCartoon.MarathonStageReached
function DungeonCartoon::MarathonStageReached()
{
    local d = DungeonCartoon
    local r = d.MarathonStageReachedAchOwn()
    if (r)
    {
        local j = d.Journey
        d.AchStagePend = { id = d.StageId(), t0 = (j.sentAt > 0.0) ? j.sentAt : d.MarathonRun.legT0, next = 0.0, done = {}, marathon = true }
        d.AchStageCheck(Time(), false)
    }
    return r
}

// Kept once: this file runs every round.
if (!("JourneyThinkAchOwn" in DungeonCartoon))
    DungeonCartoon.JourneyThinkAchOwn <- DungeonCartoon.JourneyThink
function DungeonCartoon::JourneyThink(now)
{
    local d = DungeonCartoon
    if (d.AchStagePend != null && now >= d.AchStagePend.next)
        d.AchStageCheck(now, false)
    return d.JourneyThinkAchOwn(now)
}

// (the end, before it kills whoever didn't make it)
if (!("StageNukeAchOwn" in DungeonCartoon))
    DungeonCartoon.StageNukeAchOwn <- DungeonCartoon.StageNuke
function DungeonCartoon::StageNuke()
{
    DungeonCartoon.AchStageCheck(Time(), true)
    return DungeonCartoon.StageNukeAchOwn()
}

// ================================================================================================= GOLD AND THE SHOP
// (2026-12-21 - the user: "kill NPCs that are not spawned from bosses can give you coins / gold as a currency which you
// can use in the shop at the tavern ... gold is earned for all players that is human ... Each [creature] has a chance to
// drop gold and not everyone does"; "the lorekeeper costs ... 1000g for now"; "a feature that we might expand on later")
// A creature a room spawned (npcs.nut MobDie - not one a boss called up: s.fromBoss) drops gold now and then, and every
// living human gets it - kept in their achievements file (n.gold). The shopkeeper behind the Tavern's bar (DC_ShopTalk)
// sells ShopCfg.items: a class bought goes into their record's `keep` (classes.nut RoleUnlocked - AchKeeps).
DungeonCartoon.GoldCfg <- {
    chance    = 0.20    // a creature's chance to drop any (2026-12-21 - the user: "the chance of getting gold should be reduced" - was 0.35)
    min       = 3       // how much, a plain one (2026-12-21 - the user: "reducing the gold gained is also a bit smart" - was 4-10)
    max       = 7
    eliteMult = 3       // an elite drops this many times as much (and always drops)
    smallMult = 0.5     // a little one (a split slime)
    goblin    = 40      // the Treasure Goblin: always, this much (was 50)
}
DungeonCartoon.ShopCfg <- {
    // (more to come - the user: "a feature that we might expand on later")
    // (2026-12-21 - the user: the Lorekeeper earned over several sessions, not on a first visit - 3000, was 1000)
    // (2026-12-21, later - the user: "Add more things to purchase from the shop like cosmetics and change the lorekeeper to
    // 1500gold and have trails and other stuff there aswell") kind: class (role - kept in the record's `keep`) or trail (its
    // id - kept the same way, and worn from the Cosmetics table's FROM THE SHOP page: AchTrails / WardrobeCards below).
    // One a line: wardrobe_render.py reads them (shop_list) - and achievements_render.py has a PURCHASED popup for each
    items   = [
        { id = "lorekeeper", kind = "class", role = "human_lorekeeper", name = "The Lorekeeper", price = 1600, what = "a Support class - an aura that makes the humans near him hit harder and run faster" }
        { id = "shop_rose", kind = "trail", name = "Rose trail", price = 200, what = "a rose-pink ribbon of light behind you as a human" }
        { id = "shop_crimson", kind = "trail", name = "Crimson trail", price = 200, what = "a blood-red ribbon of light behind you as a human" }
        { id = "shop_ocean", kind = "trail", name = "Ocean trail", price = 200, what = "a sea-green ribbon of light behind you as a human" }
        { id = "shop_comet", kind = "trail", name = "Comet trail", price = 500, what = "a wide, long-lasting comet's tail of starlight behind you as a human" }
    ]
    rows    = 8   // (the menu's rows are sized for this many - the earn-gold box sits under the wares: wardrobe_render.py)
}
// what a bought thing is kept under in their record (a class: its role; a cosmetic: its id)
function DungeonCartoon::ShopKey(it)
{
    return (it.kind == "class") ? it.role : it.id
}

function DungeonCartoon::GoldOf(p)
{
    local r = DungeonCartoon.AchOf(p)
    return (r != null && ("gold" in r.n)) ? r.n.gold.tointeger() : 0
}

// n gold to them (a creature's drop) - saved with their achievements; told in chat now and then
function DungeonCartoon::GoldAdd(p, n)
{
    local r = DungeonCartoon.AchOf(p)
    if (r == null || n <= 0)
        return false
    r.n.gold <- (("gold" in r.n) ? r.n.gold : 0) + n
    r.dirty = true
    DungeonCartoon.GoldHudGain(p, n)   // (2026-12-21: on screen, bottom right - not chat)
    return true
}

// -----------------------------------------------------------------------
// The gold display (2026-12-21 - the user picked both): bottom right of the screen,
//  - "+N GOLD" for a few seconds whenever they get some (gains close together add up),
//  - "GOLD X" when they spawn, and all the time while they're in the Tavern and its halls (where the shop is).
// It shares channel 4 with the tips and the hotbar's third number: the hotbar steps aside while it's up (TextBusy), and
// it waits for anyone else's text there. Kept to a small set of texts for the string pool: the running total only
// at spawn / in the Tavern (where it hardly changes), out on a run just the "+N".
// -----------------------------------------------------------------------
DungeonCartoon.GoldHudCfg <- { channel = 4, x = 0.86, y = 0.80, color = "255 205 50", popColor = "255 235 130",
                               popHold = 3.0, spawnHold = 4.0, spawnAfter = 2.5, tavHold = 1.6, tavRefresh = 0.4, wait = 12.0 }
DC_Keep("GoldHud", {})   // entindex -> { until, txt, add, popUntil, pend, pendUntil, round }

function DungeonCartoon::GoldHudRec(idx)
{
    if (!(idx in DungeonCartoon.GoldHud))
        DungeonCartoon.GoldHud[idx] <- { until = 0.0, txt = "", add = 0, popUntil = 0.0, pend = false, pendUntil = 0.0, round = -1, seenRound = -1, seenAt = 0.0 }
    return DungeonCartoon.GoldHud[idx]
}

// is channel 4 theirs to use - nobody else's text up there for them now?
function DungeonCartoon::GoldHudFree(idx, now)
{
    local busy = DungeonCartoon.TextBusy, ch = DungeonCartoon.GoldHudCfg.channel
    local mine = (idx in DungeonCartoon.GoldHud) ? DungeonCartoon.GoldHud[idx].until : 0.0
    local k1 = idx + "_" + ch, k2 = "all_" + ch
    if ((k1 in busy) && now < busy[k1] && busy[k1] - now < 30.0 && busy[k1] > mine + 0.01)
        return false
    if ((k2 in busy) && now < busy[k2] && busy[k2] - now < 30.0)
        return false
    return true
}

function DungeonCartoon::GoldHudShow(p, txt, color, hold, fadeIn = 0.1)
{
    local idx = p.entindex(), now = Time(), c = DungeonCartoon.GoldHudCfg
    if (!DungeonCartoon.GoldHudFree(idx, now))
        return false
    DungeonCartoon.ScreenText(p, c.channel, txt, color, c.x, c.y, hold, fadeIn, 0.4)
    local k = idx + "_" + c.channel, busy = DungeonCartoon.TextBusy
    if (!(k in busy) || busy[k] < now + hold)
        return false   // (ScreenText let it go: a menu open, the string budget)
    local h = DungeonCartoon.GoldHudRec(idx)
    h.until = busy[k]
    h.txt = txt
    return true
}

// (GoldAdd) they got n: "+N GOLD" - added to the one still up
function DungeonCartoon::GoldHudGain(p, n)
{
    if (p == null || !p.IsValid() || DungeonCartoon.IsBot(p))
        return
    local h = DungeonCartoon.GoldHudRec(p.entindex()), now = Time(), c = DungeonCartoon.GoldHudCfg
    if (now >= h.popUntil && !h.pend)
        h.add = 0
    h.add += n
    if (DungeonCartoon.GoldHudShow(p, "+" + h.add + " GOLD", c.popColor, c.popHold, (now < h.popUntil) ? 0.0 : 0.1))
    {
        h.popUntil = h.until
        h.pend = false
    }
    else if (!h.pend)
    {
        h.pend = true   // (someone else's text is up: GoldHudTick shows it when the channel's free)
        h.pendUntil = now + c.wait
    }
}

// every hotbar tick, per player (hotbar.nut HotbarThink)
function DungeonCartoon::GoldHudTick(p, d, now)
{
    if (DungeonCartoon.IsBot(p) || DungeonCartoon.AchOf(p) == null || !p.IsAlive())
        return
    local c = DungeonCartoon.GoldHudCfg, h = DungeonCartoon.GoldHudRec(p.entindex())
    if (h.pend)
    {
        if (now > h.pendUntil)
            h.pend = false
        else if (DungeonCartoon.GoldHudShow(p, "+" + h.add + " GOLD", c.popColor, c.popHold))
        {
            h.popUntil = h.until
            h.pend = false
        }
        return
    }
    if (now < h.popUntil)
        return   // (the "+N" is up)
    local txt = "GOLD " + DungeonCartoon.GoldOf(p)
    local round = DungeonCartoon.RoundSerial
    if (h.round != round)
    {
        // (once a round, when they spawn - a moment in, so the welcome and the first tip, which come up just after a
        // spawn on the same channel, go first; then as soon as they're gone)
        if (h.seenRound != round)
        {
            h.seenRound = round
            h.seenAt = now
        }
        if (now - h.seenAt >= c.spawnAfter && DungeonCartoon.GoldHudShow(p, txt, c.color, c.spawnHold))
            h.round = round
        else if (now - h.seenAt > 40.0)
            h.round = round   // (never free: let it go)
        if (h.round != round || !(("tavernFast" in d) && d.tavernFast))
            return
    }
    if (("tavernFast" in d) && d.tavernFast && (h.txt != txt || h.until - now < c.tavRefresh))
        DungeonCartoon.GoldHudShow(p, txt, c.color, c.tavHold, (h.txt == txt && now < h.until) ? 0.0 : 0.1)   // (in the Tavern: always up)
}

// (npcs.nut MobDie) a creature fell: maybe gold, for every living human
function DungeonCartoon::GoldDrop(s, pos)
{
    local c = DungeonCartoon.GoldCfg
    if (("fromBoss" in s) && s.fromBoss)
        return 0   // (the user: "NPCs that are not spawned from bosses")
    local n = 0
    if (s.kind == "tgoblin")
        n = c.goblin
    else if (s.elite)
        n = RandomInt(c.min, c.max) * c.eliteMult
    else if (RandomFloat(0.0, 1.0) < c.chance)
        n = RandomInt(c.min, c.max)
    if (s.small)
        n = (n * c.smallMult + 0.5).tointeger()
    if (n <= 0)
        return 0
    DungeonCartoon.Fx(pos + Vector(0, 0, 30), "fulgor", 0.8)
    DungeonCartoon.BossGlow(pos + Vector(0, 0, 30), "255 210 60", 0.6, 0.6, 220)
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
            DungeonCartoon.GoldAdd(p, n)
    return n
}

// the first thing on sale they don't have yet (null: they have it all)
function DungeonCartoon::ShopNext(p)
{
    local r = DungeonCartoon.AchOf(p)
    foreach (it in DungeonCartoon.ShopCfg.items)
        if (r == null || !(DungeonCartoon.ShopKey(it) in r.keep))
            return it
    return null
}

// E on the shopkeeper: the shop menu (2026-12-21 - was: E twice)
::DC_ShopTalk <- function() { DungeonCartoon.ShopTalk(DC_Caller(this)) }
function DungeonCartoon::ShopTalk(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player")
        return false
    // (2026-12-21 - the user: a menu for the shop) E on her opens it - AchMenuToggle (the table menus' way)
    if (DungeonCartoon.AchMenuToggle(p, "shop"))
    {
        DungeonCartoon.NpcAnim("dc_npc_shopkeeper", "interact")
        return true
    }
    return false
}

// (2026-12-21) the shop menu's right panel, live: their gold, the chosen item, what a click does
function DungeonCartoon::ShopPanelText(p, m)
{
    local it = DungeonCartoon.ShopCfg.items[m.spos]
    local r = DungeonCartoon.AchOf(p)
    local gold = DungeonCartoon.GoldOf(p)
    // (2026-12-22 - the user: "when I already bought the Lorekeeper ... it doesn't say that I bought it") what they own,
    // counted under their gold, and an owned item's panel led by OWNED (no price - nothing left to pay)
    local own = 0
    foreach (x in DungeonCartoon.ShopCfg.items)
        if (r != null && (DungeonCartoon.ShopKey(x) in r.keep))
            own++
    local out = "YOUR GOLD: " + gold + "\nOwned: " + own + " / " + DungeonCartoon.ShopCfg.items.len() + "\n\n" + it.name + "\n"
    if (r != null && (DungeonCartoon.ShopKey(it) in r.keep))
        return out + (m.sjust ? "BOUGHT - IT'S YOURS!" : "OWNED - you bought this") + ((it.kind == "class") ? "\n\nPick it at the class table\n(" + DungeonCartoon.ClassRoleTags[it.role] + ")"
                                                                                       : "\n\nWear it from the Cosmetics table\n(From the shop)")
    out += "Price: " + it.price + " gold\n\n"
    if (gold < it.price)
        return out + "NOT ENOUGH GOLD\n" + (it.price - gold) + " more to go"
    if (m.sask > Time())
        return out + "CLICK AGAIN TO BUY\n(" + gold + " -> " + (gold - it.price) + " gold)"
    return out + "CLICK: buy it"
}

// (2026-12-21) a click in the shop menu: ask, then buy
function DungeonCartoon::ShopClick(data)
{
    local m = data.menu, p = data.player
    local it = DungeonCartoon.ShopCfg.items[m.spos]
    local r = DungeonCartoon.AchOf(p)
    if (r == null || (DungeonCartoon.ShopKey(it) in r.keep))
        return false
    local gold = DungeonCartoon.GoldOf(p)
    local now = Time()
    if (gold < it.price)
    {
        m.sask = 0.0
        return false
    }
    if (m.sask <= now)
    {
        m.sask = now + DungeonCartoon.AchMenuCfg.shopAgain
        return false
    }
    m.sask = 0.0
    r.n.gold <- gold - it.price
    r.keep[DungeonCartoon.ShopKey(it)] <- true
    if (it.kind != "class")
        r.got[it.id] <- true   // (a cosmetic: the wardrobe's own test - this map; the file keeps it under keep)
    DungeonCartoon.AchSave(r)   // (at once - paid for)
    m.sjust = true
    DungeonCartoon.ClassMenuSound(p, "soundPick")
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700The Shopkeeper: \x07FFFFFF\"A fine choice! " + it.name + " is yours.\" \x0778FF78(" + ((it.kind == "class") ? "the class table, " + DungeonCartoon.ClassRoleTags[it.role] : "wear it from the Cosmetics table - From the shop") + ")")
    // (2026-12-21 - the user: "does it give you an achievement pop up the moment you buy it? And then announce it ... just like
    // the other achievements?") its popup (achievements_render.py shop_<id>: PURCHASED) and the line in everyone's chat as an
    // achievement's. The menu closes a moment later (the caller still draws it this tick) - a popup waits while a menu's up
    DungeonCartoon.AchPopup(p, "shop_" + it.id)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + DungeonCartoon.PlayerName(p) + " \x07FFFFFFbought at the Tavern's shop: \x0766C0F4" + it.name + " \x07AAAAAA(" + ((it.kind == "class") ? DungeonCartoon.ClassName(it.role) + " class, " + DungeonCartoon.ClassRoleTags[it.role] : "a cosmetic") + ")")
    DungeonCartoon.Later(0.1, function() {
        if (p.IsValid() && data.menu == m)
            DungeonCartoon.ClassMenuClose(data)
    })
    return true
}

// ---------------------------------------------------------------- admins: !dc givegold / takegold / unbuy (2026-12-21 - the
// user: "make it possible for people that have the admin ability in the map to give gold to players ... so I can test buying
// the Lorekeeper"). <who>: a player (part of a name / #userid), "all", or nobody - themselves. Saved at once.
//   !dc givegold <amount> [<who>]   !dc takegold <amount|all> [<who>]   !dc unbuy [<who>] (the shop's classes taken back)
function DungeonCartoon::GoldAdminCommand(admin, words)
{
    local cmd = words[0]
    local d = DungeonCartoon
    local amt = null
    local whoAt = 1
    if (cmd != "unbuy")
    {
        whoAt = 2
        local a = (words.len() > 1) ? words[1] : ""
        if (cmd == "takegold" && a == "all")
            amt = 1000000000
        else
            try { amt = a.tointeger() } catch (e) { amt = null }
        if (amt == null || amt <= 0 || amt > 1000000000)
        {
            d.Print(admin, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc " + cmd + " <amount" + ((cmd == "takegold") ? "|all" : "") + "> [<player>|all]  \x07AAAAAA(no player: you)")
            return
        }
    }
    local targets = []
    local who = (words.len() > whoAt) ? words[whoAt] : ""
    if (who == "all")
    {
        for (local h = null; h = Entities.FindByClassname(h, "player"); )
            if (h.IsValid() && d.AchOf(h) != null)
                targets.append(h)
    }
    else
    {
        local t = (who != "") ? d.AdminPickPlayer(admin, who) : admin
        if (t == null)
            return
        if (d.AchOf(t) == null)
        {
            d.Print(admin, DC_PRINT_CHAT, "\x07FF6666[ADMIN] " + d.PlayerName(t) + " has no SteamID yet (a bot?) - gold is saved by it.")
            return
        }
        targets.append(t)
    }
    foreach (p in targets)
    {
        local r = d.AchOf(p)
        local had = d.GoldOf(p)
        if (cmd == "givegold")
            d.GoldAdd(p, amt)   // (its "+N GOLD" on their screen, as a find)
        else if (cmd == "takegold")
            r.n.gold <- (had > amt) ? had - amt : 0
        else
            foreach (it in d.ShopCfg.items)
            {
                if (d.ShopKey(it) in r.keep)
                    delete r.keep[d.ShopKey(it)]
                if (it.kind != "class" && (it.id in r.got))
                    delete r.got[it.id]
                if (r.trail == it.id)
                    r.trail = ""
            }
        d.AchSave(r)
        local now = d.GoldOf(p)
        local line = (cmd == "unbuy") ? "everything from the shop taken back - buy it again to test" : "gold " + had + " -> " + now
        if (p != admin)
            d.Print(p, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + d.PlayerName(admin) + ": your " + line)
        if (targets.len() <= 4)
            d.Print(admin, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + d.PlayerName(p) + ": " + line)
    }
    if (targets.len() > 4)
        d.Print(admin, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + cmd + " - done for " + targets.len() + " players")
    else if (targets.len() == 0)
        d.Print(admin, DC_PRINT_CHAT, "\x07FF6666[ADMIN] Nobody with a SteamID to do that for.")
}

// !dc gold
function DungeonCartoon::GoldCommand(p)
{
    local r = DungeonCartoon.AchOf(p)
    if (r == null)
        return DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700Gold: \x07FFFFFFnot loaded yet (no Steam ID) - try again in a moment")
    local it = DungeonCartoon.ShopNext(p)
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700Gold: \x07FFFFFF" + DungeonCartoon.GoldOf(p) + ((it != null) ? " \x07AAAAAA(" + it.name + ": " + it.price + " at the shop behind the Tavern's bar)" : " \x07AAAAAA(you own everything the shop sells)"))
}
