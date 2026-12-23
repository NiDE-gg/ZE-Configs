// =============================================================================
// Heroes.nut - three more human classes. Included by MapManager.nut right
// after HumanCharacters.nut (same fields as the classes there - see its header).
//
//   AVIAN   - a bird with a sword: very fast and agile, a little fragile.
//             Wings: two more jumps in the air, hold Space while falling to glide.
//             Aerial Ace: hits in the air deal +35%.
//             Right click - Gale Dash: two short dashes where you look (up too),
//             cutting every zombie on the way - then the cooldown.
//             (No dust clouds for him - a bird is light on its feet.)
//   PLANT WARRIOR - a spear and a lily-pad shield; two stances (right click):
//             GUARD - stabs with the spear from behind the shield (long reach);
//             THROW - left click hurls the spear (a new one grows in her hand).
//             Entangle: a zombie her spear hits is slowed for a moment.
//             Pole Vault: jump while crouching to vault up and forward.
//   CLERIC  - mace and shield, the team's buffer.
//             Left click: the mace; HOLD it to charge and let go for a SMITE - a
//             pillar of light on whatever you aim at, from afar (zombies,
//             bosses, skeletons, breakables).
//             Shift + E: pick a blessing - Might / Haste / Aegis / Renewal, each
//             with its own cooldown. Right click: BLESSED GROUND where you aim -
//             a glowing circle; every human standing in it gets the blessing for
//             as long as it lasts (zombies get nothing).
//             R - Holy Font (instead of a firebomb): humans near it heal, and any
//             human can press E at it to drink the blessing she had picked.
//             Faith: every hit she lands takes 1s off her blessings.
//   HOARDER - a little slow, sturdy, a backpack full of stuff.
//             Right click - Rummage: tosses out something random for the team:
//             Bandages, a Speed Tonic, a Spare Firebomb, a Lucky Charm, Caltrops,
//             a Bear Trap... or junk. Walk over it to pick it up.
//             Supply Line: Rummage often pulls out two things.
//             Carries 3 firebombs (the most).
//
// All three have two looks (skins) - each player keeps theirs (HeroSkinOf).
// =============================================================================

local anims = { idleAnim = "idle_a", walkAnim = "walking_a", runAnim = "running_a", airAnim = "jump_idle", landAnim = "jump_land", attackAnim = "throw",
                duckOffset = 0.0, viewOffset = 10.0 }
local function WithAnims(t) { foreach (k, v in anims) if (!(k in t)) t[k] <- v; return t }

DungeonCartoon.Models.human_avian <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_avian.mdl"
    skins          = 2
    jumpVelocity   = 330.0
    speedMultiplier = 1.1   // as fast as the rogues (1.2 was too much)
    displayName    = "Avian"
    pushBack       = 330.0
    chatColor      = "4DD0E1" // sky blue
    attackName     = "Feather Blade"
    attackDesc     = "quick sword slashes"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Aerial Ace"
    passiveDesc    = "your hits deal +35% damage while you're in the air"
    aerialBonus    = 1.35
    movementName   = "Wings"
    movementDesc   = "jump twice more in the air - hold Space while falling to glide"
    movement       = { type = "wings", flaps = 2, glideFall = 110.0, particle = null }
    attackType     = "melee"
    attackDamage   = 17.0
    attackCooldown = 0.9
    attackDistance = 305.0   // (round 48: +15% - was 265)
    attackRadius   = 42.0
    attackHeight   = 80.0
    attackDuration = 0.15
    maxHealth      = 90.0  // a little fragile
    maxCount       = 3

    // Right click: TWO short dashes where you look (up to 35 degrees up or
    // down) - the second right after the first (or later), then the cooldown.
    secondaryType     = "gale_dash"
    secondaryName     = "Gale Dash"
    secondaryDesc     = "two quick dashes where you look, cutting every zombie on the way"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 9.0  // (from the first dash - both come back together)
    secondaryCharges  = 2
    secondaryGap      = 0.3  // between the two
    special = {
        speed       = 1100.0
        time        = 0.19   // (~210 units each)
        maxPitch    = 35.0
        radius      = 64.0   // zombies this close to the path are cut...
        damage      = 14.0   // (each dash - 28 if both cut the same one)
        knockback   = 380.0  // ...and flung aside
        keep        = 0.35   // x the dash speed kept afterwards
        particle    = null   // (no dust)
        hitParticle = "sword_impact"
    }
})

DungeonCartoon.Models.human_cleric <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_cleric.mdl"
    skins          = 2
    jumpVelocity   = 300.0
    speedMultiplier = 0.95
    displayName    = "Cleric"
    pushBack       = 470.0 // a mace
    chatColor      = "FFE082" // warm gold
    attackName     = "Mace (charge it for a Smite)"
    attackDesc     = "a mace swing - charge it fully for a holy Smite"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Faith"
    passiveDesc    = "every hit you land takes 1s off your blessings"
    faith          = 1.0
    movementName   = "Holy Retreat"
    movementDesc   = "jump while holding S to leap backwards"
    movement       = { type = "disengage", cooldown = 7.0, backSpeed = 480.0, upSpeed = 300.0, particle = "fulgor" }
    attackType     = "melee"
    attackDamage   = 26.0
    attackCooldown = 1.6
    attackDistance = 295.0   // (round 48: +15% - was 255)
    attackRadius   = 46.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 115.0
    maxCount       = 2

    // A fully charged left click: a pillar of light on what she aims at.
    smite = { range = 1400.0, delay = 0.35, damage = 32.0, slow = 0.35, slowTime = 1.2, lift = 260.0,
              particle = "druid_tranquility", hitParticle = "fulgor", sprite = "sprites/light_glow02_add.vmt", color = "255 240 170" }

    // Right click: BLESSED GROUND where she aims - every human standing in the
    // circle gets the picked blessing while it lasts (`time` s, `radius` units).
    secondaryType     = "bless"
    secondaryName     = "Blessed Ground"
    secondaryDesc     = "blessed ground where you aim - humans standing in it get your picked blessing"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 0.8 // (each blessing has its own - below)
    secondaryAnim     = "use_item"
    blessRange        = 900.0 // how far away she can put it
    blessings = [
        { id = "might",   name = "Blessing of Might", desc = "+30% damage",           time = 8.0, radius = 190.0, cooldown = 24.0, damage = 1.3, color = "255 130 60" }
        { id = "haste",   name = "Blessing of Haste", desc = "+25% speed",            time = 7.0, radius = 190.0, cooldown = 20.0, speed = 1.25, color = "120 220 255" }
        { id = "aegis",   name = "Aegis",             desc = "no damage at all",      time = 3.5, radius = 130.0, cooldown = 40.0,               color = "255 230 120" }
        { id = "renewal", name = "Renewal",           desc = "8 health a second", time = 6.0, radius = 190.0, cooldown = 16.0, heal = 48.0, color = "120 255 150" }
    ]
    blessLinger = 0.6 // it wears off this long after stepping out
    modeHint = "Shift + E: pick a blessing  |  Right click: blessed ground where you aim - humans in it get the blessing"

    // R: the Holy Font (she has no firebomb).
    rAbility = "holy_font"
    rName    = "Holy Font"
    rDesc    = "humans near it heal - anyone can press E at it to drink: +25 health and your blessing"
    // (drink: health the first time someone drinks from it - round 20, the user: drinking did no healing)
    font = { cooldown = 45.0, life = 30.0, radius = 90.0, heal = 3.0, drink = 25.0, place = 120.0, zombieSlow = 0.7, share = 0.5,
             model = "models/dungeon_cartoon_models/characters/adventurer_cleric_font.mdl", particle = "druid_tranquility",
             sprite = "sprites/light_glow02_add.vmt", color = "150 200 255" }
})

DungeonCartoon.Models.human_hoarder <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_hoarder.mdl"
    skins          = 2
    jumpVelocity   = 290.0
    speedMultiplier = 0.95 // that backpack is heavy
    cameraExtraDistance = 45.0 // (the backpack would fill the screen - see Camera.nut)
    displayName    = "Hoarder"
    pushBack       = 420.0
    chatColor      = "A1887F" // leather
    attackName     = "Rusty Sword"
    attackDesc     = "a rusty sword swing"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Supply Line"
    passiveDesc    = "Rummage often pulls out two things (40%)"
    firebombs      = 3 // carries the most (FirebombCfg: everyone else 1-2)
    supply         = { double = 0.4 } // the chance Rummage pulls out a second thing
    movementName   = "Momentum"
    movementDesc   = "keep running to build up to +15% speed"
    movement       = { type = "momentum", rampTime = 3.5, max = 0.15, minSpeed = 130.0, sparks = false }
    attackType     = "melee"
    attackDamage   = 28.0
    attackCooldown = 1.8
    attackDistance = 305.0   // (round 48: +15% - was 265)
    attackRadius   = 48.0
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 130.0
    maxCount       = 2

    // Right click: something from the backpack (HoardItems), tossed in front of him.
    secondaryType     = "rummage"
    secondaryName     = "Rummage"
    secondaryDesc     = "toss something useful out of your backpack - grab it with E"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 12.0
    secondaryAnim     = "throw"
    rummage = { toss = 200.0, life = 25.0, pickup = 52.0,
                scale = 1.8, float = 26.0, bob = 5.0, spin = 140.0 }   // (round 22 - the user: what can be picked up floats over the ground, bigger, turning)
})

// What the Hoarder can pull out. w = how often (out of the total). pickup:
// walk over it; ground / trap: it works where it lands.
DungeonCartoon.HoardItems <- {
    bandages = { name = "Bandages",       w = 30, kind = "pickup", model = "models/healthvial.mdl",                 color = "120 255 150", heal = 35.0 }
    tonic    = { name = "Speed Tonic",    w = 20, kind = "pickup", model = "models/props_junk/glassjug01.mdl",       color = "120 220 255", speed = 1.25, time = 8.0 }
    flask    = { name = "Spare Firebomb", w = 15, kind = "pickup", model = "models/dungeon_cartoon_models/characters/adventurer_smokebomb.mdl", color = "255 140 40" }
    charm    = { name = "Lucky Charm",    w = 5,  kind = "pickup", model = "models/props/cs_assault/dollar.mdl",     color = "255 230 100", immune = 4.0 }
    junk     = { name = "Junk",           w = 5,  kind = "pickup", model = "models/props/cs_italy/bananna.mdl",      color = "200 200 200" }
    caltrops = { name = "Caltrops",       w = 15, kind = "ground", radius = 110.0, slow = 0.5, damage = 3.0, every = 0.5, life = 12.0, color = "200 200 215", npcDamage = 12.0,
                 groundModel = "models/dungeon_cartoon_models/fx/caltrops.mdl" }
    beartrap = { name = "Bear Trap",      w = 10, kind = "trap",   radius = 48.0, root = 2.0, damage = 25.0, life = 30.0, color = "255 90 60", npcDamage = 150.0,
                 groundModel = "models/dungeon_cartoon_models/fx/beartrap.mdl" }
    // (round 47 - the user: "a model for the caltrops and the bear trap, so it is not just a circle") groundModel: on
    // the ground where it works (claude_tools/hoard_traps_build.py) - the ring stays round it; a bear trap snaps shut
    // (npcDamage: to skeletons and bosses - they don't get the x12 zombie PLAYERS do, see FirebombCfg)
}
DungeonCartoon.Models.human_plant_warrior <- WithAnims({
    model          = "models/dungeon_cartoon_models/characters/adventurer_plant_warrior.mdl"
    skins          = 2
    jumpVelocity   = 300.0
    speedMultiplier = 1.0
    displayName    = "Plant Warrior"
    pushBack       = 500.0
    chatColor      = "7CCB5C" // leaf green
    idleAnim       = "melee_blocking" // (Guard: shield up - the Throw stance stands easy: stanceIdle)
    attackName     = "Spear (Guard: stab from behind the shield | Throw: hurl it - it grows back)"
    attackDesc     = "Guard stance: stab from behind your shield; Throw stance: hurl your spear (it grows back)"   // (round 28: what it does - the class menu and the intro)
    passiveName    = "Entangle"
    passiveDesc    = "a zombie your spear hits is tangled up: slowed for a moment"
    entangle       = { slow = 0.55, time = 0.9, particle = "poison_impact" }
    movementName   = "Pole Vault"
    movementDesc   = "jump while crouching to vault up and forward on your spear"
    movement       = { type = "pole_vault", cooldown = 7.0, forward = 430.0, up = 400.0, particle = "dc_dust_puff" }
    attackType     = "melee"
    attackAnim     = "melee_1h_stab"
    attackDamage   = 18.0   // (round 45 balance - the user: was 20 - 240 a second with the longest melee reach; now 216)
    attackCooldown = 1.0
    attackDistance = 375.0 // a spear: the longest reach of the melee classes...   // (round 48: +15% - was 325)
    attackRadius   = 40.0  // ...but narrow
    attackHeight   = 80.0
    attackDuration = 0.2
    maxHealth      = 110.0
    maxCount       = 2
    firebombs      = 1

    // Right click: the other stance - Guard (spear and shield, up close) or
    // Throw (left click hurls the spear; a new one grows in her hand).
    secondaryType     = "stance"
    secondaryName     = "Switch Stance"
    secondaryDesc     = "switch stance: Guard (stab from behind your shield) or Throw (hurl your spear)"   // (round 27: what it does - the class menu and the intro)
    secondaryCooldown = 0.6
    quietSpecial      = true // (no "Switch Stance!" / "...is ready!" in chat every time)
    stanceOrder       = ["guard", "hurl"]
    stances = {
        guard = { label = "GUARD", desc = "spear and shield - stab them from behind it (long reach)", anim = "melee_block" }
        hurl  = { label = "THROW", desc = "left click hurls your spear - a new one grows back", anim = "use_item", idle = "idle_a"
                  attack = { attackType = "linear_projectile", attackAnim = "throw", attackDamage = 30.0, attackCooldown = 1.5, attackRadius = 28.0,
                             projectileModel = "models/dungeon_cartoon_models/characters/adventurer_plant_warrior_spear.mdl",
                             projectileSpeed = 1500.0, projectileLifetime = 1.4, impactParticle = "arrow_impact",
                             projectileLooks = true, throwsWeapon = "spear" } }
    }
})

DungeonCartoon.JunkLines <- ["a rusty spoon", "half a sandwich", "a very old banana", "a rock with a face drawn on it",
                             "someone else's sock", "a map of a different dungeon", "an empty bottle", "a love letter (not for you)"]

// (before the default classes - those always come last in !dc class)
foreach (r in ["human_avian", "human_cleric", "human_hoarder", "human_plant_warrior"])
{
    local at = DungeonCartoon.HumanRoles.len()
    foreach (i, x in DungeonCartoon.HumanRoles)
    {
        if (DungeonCartoon.HumanDefaultRoles.find(x) != null)
        {
            at = i
            break
        }
    }
    DungeonCartoon.HumanRoles.insert(at, r)
}
DC_Keep("HeroSkins", {}) // entindex -> the skin their two-look class uses (picked once, kept)
DC_Keep("HeroSkinNext", 0) // the looks are handed out in turn, so a team always has a mix
DC_EveryRound(function() { DungeonCartoon.Fonts      <- [] }) // the Holy Fonts standing this round
DC_EveryRound(function() { DungeonCartoon.HoardDrops <- [] })
DC_EveryRound(function() { DungeonCartoon.BlessZones <- [] }) // the Cleric's blessed ground standing this round // the Hoarder's things lying around this round

PrecacheModel(DungeonCartoon.Models.human_cleric.font.model)
PrecacheModel(DungeonCartoon.Models.human_plant_warrior.stances.hurl.attack.projectileModel) // (the thrown spear)
foreach (k, it in DungeonCartoon.HoardItems)
{
    if ("model" in it)
        PrecacheModel(it.model)
    if ("groundModel" in it)
        PrecacheModel(it.groundModel)   // (round 47: the caltrops / the bear trap)
}
foreach (fx in ["druid_tranquility", "fulgor", "sword_impact", "tsunade_heal_icon", "dc_dust_puff", "dc_dust_burst", "dc_dust_trail", "poison_impact", "arrow_impact"])
    PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = fx })

// =============================================================================
// Shared bits
// =============================================================================
// The skin a two-look class uses for this player (the same every time;
// players get the looks in turn).
function DungeonCartoon::HeroSkinOf(h, cfg)
{
    if (!("skins" in cfg) || cfg.skins < 2)
        return 0
    local idx = h.entindex()
    if (!(idx in DungeonCartoon.HeroSkins))
    {
        DungeonCartoon.HeroSkins[idx] <- DungeonCartoon.HeroSkinNext
        DungeonCartoon.HeroSkinNext++
    }
    return DungeonCartoon.HeroSkins[idx] % cfg.skins
}

// x on every hit this player deals: Might, Aerial Ace.
function DungeonCartoon::HeroDamageMult(attacker)
{
    local d = DungeonCartoon.RecordOf(attacker)
    if (d == null)
        return 1.0
    local m = 1.0
    if (("heroMightUntil" in d) && Time() < d.heroMightUntil)
        m *= d.heroMight
    if (("aerialBonus" in d.cfg) && !(attacker.GetFlags() & FL_ONGROUND))
        m *= d.cfg.aerialBonus
    if (("rhythm" in d.cfg) && ("rhyN" in d) && Time() - d.rhyAt <= d.cfg.rhythm.window)
        m *= 1.0 + d.rhyN * d.cfg.rhythm.step   // (round 47: 4GTN's Blade Rhythm)
    return m
}

// (b1) x on a hit by this player on this target: the Spy's Backstab Rounds (his shots in a zombie's back), and any
// human's hit on a zombie the Spy's Laser Watch marked (unlockclasses.nut SpyMarkMult)
function DungeonCartoon::HeroTargetMult(attacker, target)
{
    if (target == null || !target.IsValid() || target.GetClassname() != "player")
        return 1.0
    local m = (("SpyMarks" in DungeonCartoon) && DungeonCartoon.SpyMarks.len() > 0) ? DungeonCartoon.SpyMarkMult(target) : 1.0
    local d = DungeonCartoon.RecordOf(attacker)
    if (d != null && ("backstab" in d.cfg) && DungeonCartoon.NotALeftClick == 0)
    {
        local f = target.EyeAngles().Forward()
        local to = attacker.GetOrigin() - target.GetOrigin()
        local l = sqrt(to.x * to.x + to.y * to.y) * sqrt(f.x * f.x + f.y * f.y)
        if (l > 0.01 && (f.x * to.x + f.y * to.y) / l < d.cfg.backstab.dot)
        {
            m *= d.cfg.backstab.mult
            if (!("stabMsgAt" in d) || Time() - d.stabMsgAt > 1.5)
            {
                d.stabMsgAt <- Time()
                DungeonCartoon.CenterMsg(attacker, "BACKSTAB!", 0.6)
            }
        }
    }
    // (2026-12-11) Nightshade's Power Chord: x`mult` on the left click it rides (GothChordMult;
    // HeroOnHit, right after, counts it)
    if (d != null && ("powerChord" in d.cfg) && DungeonCartoon.NotALeftClick == 0 && DungeonCartoon.GothChordReady(d))
        m *= DungeonCartoon.GothChordMult(d)   // (2026-12-11: her Power Chord - unlockclasses.nut)
    // (2026-12-10) a gift-wrapped zombie unwrapped (the Toymaker - any human's hit); the Magical Girl's Starlight Mark
    if (("ElfWrapped" in DungeonCartoon) && DungeonCartoon.ElfWrapped.len() > 0)
        m *= DungeonCartoon.ElfUnwrap(attacker, target)
    if (d != null && ("starMark" in d.cfg) && ("MagicalMarks" in DungeonCartoon) && DungeonCartoon.MagicalMarks.len() > 0)
        m *= DungeonCartoon.MagicalMarkMult(attacker, target)
    return m
}

// A hit landed (any damage this player dealt): Faith; Entangle (her spear -
// not fire or a trap: NotALeftClick).
function DungeonCartoon::HeroOnHit(attacker, target = null)
{
    local d = DungeonCartoon.RecordOf(attacker)
    if (d == null)
        return
    if (("entangle" in d.cfg) && target != null && target.IsValid() && target.GetClassname() == "player" && DungeonCartoon.NotALeftClick == 0)
    {
        local en = d.cfg.entangle
        DungeonCartoon.ApplySlow(target, en.slow, en.time)
        DungeonCartoon.Fx(target.GetOrigin() + Vector(0, 0, 10), en.particle, 0.5)
    }
    if ("TinkerHit" in DungeonCartoon)
        DungeonCartoon.TinkerHit(d)   // (the Engineer's Tinkerer - unlockclasses.nut)
    // (round 47) the Clown's Slapstick: every `every`-th bonk (his left click, on a zombie) a BIG BONK
    if (("slapstick" in d.cfg) && target != null && target.IsValid() && DungeonCartoon.NotALeftClick == 0)
    {
        local ss = d.cfg.slapstick
        if (!("slapN" in d))
            d.slapN <- 0
        d.slapN++
        if (d.slapN % ss.every == 0)
        {
            DungeonCartoon.ApplyKnockback(attacker, target, ss.push)
            DungeonCartoon.PlayRoleSound(d.cfg, "honk", null, target.GetCenter())
            DungeonCartoon.Fx(target.GetCenter(), "dc_dust_burst", 0.6)
            DungeonCartoon.CenterMsg(attacker, "BIG BONK!", 0.8)
            if (target.GetClassname() == "player")
                DungeonCartoon.ApplySlow(target, ss.slow, ss.slowTime)
        }
    }
    // (round 47) 4GTN's Blade Rhythm: a cut within `window` of the last one stacks (one a swing, up to `max`)
    if (("rhythm" in d.cfg) && DungeonCartoon.NotALeftClick == 0)
    {
        local rh = d.cfg.rhythm
        local now = Time()
        if (!("rhyN" in d))
        {
            d.rhyN <- 0
            d.rhyAt <- -100.0
        }
        if (now - d.rhyAt > rh.window)
            d.rhyN = 0
        if (now - d.rhyAt > 0.05)   // (one stack a swing, however many it cuts)
            d.rhyN = (d.rhyN < rh.max) ? d.rhyN + 1 : rh.max
        d.rhyAt = now
    }
    // ((b1) Fully Charged's count - 300 full-charge left clicks - is gone: 2026-12-10, Ultra Turbo Hero Man is the Knight Man stage's)
    // (2026-12-10) Starstruck (the Magical Girl): a ranged left click landed on a zombie
    if (d != null && ("attackType" in d.cfg) && d.cfg.attackType == "projectile" && DungeonCartoon.NotALeftClick == 0 && target != null && target.IsValid()
        && target.GetClassname() == "player" && ("AchAdd" in DungeonCartoon))
        DungeonCartoon.AchAdd(attacker, "bolts")
    // (b1) the Vampire's blade drinks: `lifesteal` health back a left-click hit on a zombie - twice that below half health
    // with his Bloodthirst (`thirst`). (Nightshade's mic drank too until 2026-12-10 - no blood for her now)
    if (("lifesteal" in d.cfg) && target != null && target.IsValid() && target.GetClassname() == "player" && DungeonCartoon.NotALeftClick == 0)
    {
        local ls = d.cfg.lifesteal
        if (("thirst" in d.cfg) && attacker.GetHealth() < DungeonCartoon.MaxHealthOf(d) * d.cfg.thirst.below)
            ls *= d.cfg.thirst.mult
        DungeonCartoon.HealPlayer(attacker, ls)
    }
    // (2026-12-10) the Vampire's Blood Moon: a human near him drinks with his hits too
    if (target != null && target.IsValid() && target.GetClassname() == "player" && DungeonCartoon.NotALeftClick == 0 && ("BloodMoonHit" in DungeonCartoon))
        DungeonCartoon.BloodMoonHit(attacker)
    // (b1, later) Nightshade's Groove: an on-beat hit - every `every`-th in a row (HeroTargetMult made it x`mult`) a chord
    if (("powerChord" in d.cfg) && target != null && target.IsValid() && target.GetClassname() == "player" && DungeonCartoon.NotALeftClick == 0)
        DungeonCartoon.GothChordHit(d, attacker, target)   // (2026-12-11: her Power Chord spent - unlockclasses.nut)
    // (b1) Ultra Turbo Hero Man's Energy Tank: every `every` buster hits on a zombie, +`heal` health
    if (("eTank" in d.cfg) && target != null && target.IsValid() && target.GetClassname() == "player" && DungeonCartoon.NotALeftClick == 0)
    {
        local et = d.cfg.eTank
        d.eTankN <- (("eTankN" in d) ? d.eTankN : 0) + 1
        if (d.eTankN >= et.every)
        {
            d.eTankN = 0
            DungeonCartoon.HealPlayer(attacker, et.heal)
            DungeonCartoon.PlayRoleSound(d.cfg, "tank", attacker)
            DungeonCartoon.BossGlow(attacker.GetCenter(), "80 200 255", 0.7, 0.4, 230)
            DungeonCartoon.CenterMsg(attacker, "ENERGY TANK! +" + et.heal.tointeger() + " health", 1.0)
        }
    }
    if (!("faith" in d.cfg))
        return
    DungeonCartoon.BlessInit(d)
    foreach (id, t in d.blessReady)
        d.blessReady[id] = t - d.cfg.faith
}

// x on their speed: Haste / a Speed Tonic.
function DungeonCartoon::HeroSpeedMult(data)
{
    return (("heroSpeedUntil" in data) && Time() < data.heroSpeedUntil) ? data.heroSpeedMult : 1.0
}

// (2026-12-10 - the user: "the blood attacks dont work on the training dummies") a left click on a summon (a dummy, a
// boss, a skeleton) counts as one on a zombie: Nightshade's beat (x on the hit: the downbeat's mult, else 1), the
// Vampire's drink, a Blood Moon's
function DungeonCartoon::GothBeatSummon(attacker, hSummon)
{
    local d = DungeonCartoon.RecordOf(attacker)
    if (d == null || DungeonCartoon.NotALeftClick != 0)
        return 1.0
    if ("lifesteal" in d.cfg)
    {
        local ls = d.cfg.lifesteal
        if (("thirst" in d.cfg) && attacker.GetHealth() < DungeonCartoon.MaxHealthOf(d) * d.cfg.thirst.below)
            ls *= d.cfg.thirst.mult
        DungeonCartoon.HealPlayer(attacker, ls)
    }
    if ("BloodMoonHit" in DungeonCartoon)
        DungeonCartoon.BloodMoonHit(attacker)
    if (!("powerChord" in d.cfg) || !DungeonCartoon.GothChordReady(d))
        return 1.0
    local m = DungeonCartoon.GothChordMult(d)   // (2026-12-11: her Power Chord on a dummy / boss)
    DungeonCartoon.GothChordHit(d, attacker, null)
    return m
}

// Slows on a Hoarder only half stick.
function DungeonCartoon::SlowResisted(target, multiplier)
{
    local d = DungeonCartoon.RecordOf(target)
    if (d == null || !("slowResist" in d.cfg) || multiplier >= 1.0)
        return multiplier
    return 1.0 - (1.0 - multiplier) * d.cfg.slowResist
}

// Per player, from the shared think: buffs running out, Renewal's healing.
function DungeonCartoon::HeroUpdate(data, now)
{
    if ("batUntil" in data)
        DungeonCartoon.VampireBatCheck(data, now)   // (b1, later: the Vampire's bat lands a Vampire - unlockclasses.nut)
    if ("aura" in data.cfg)
        DungeonCartoon.GothAuraTick(data, now)      // (2026-12-11: Nightshade's song round her - unlockclasses.nut)
    if (("heroAegisUntil" in data) && data.heroAegisUntil > 0.0 && now >= data.heroAegisUntil)
    {
        data.heroAegisUntil = 0.0
        if (!DungeonCartoon.IsImmune(data.player) && data.player.IsAlive())
            NetProps.SetPropInt(data.player, "m_takedamage", 2) // (out of the Aegis circle)
    }
    if (("heroSpeedUntil" in data) && data.heroSpeedUntil > 0.0 && now >= data.heroSpeedUntil)
    {
        data.heroSpeedUntil = 0.0
        DungeonCartoon.RefreshBaseSpeed(data)
    }
    if (("weaponBackAt" in data) && data.weaponBackAt > 0.0 && now >= data.weaponBackAt)
        DungeonCartoon.WeaponBack(data)
    if (("heroRegenUntil" in data) && now < data.heroRegenUntil + 0.01 && now >= data.heroRegenAt)
    {
        data.heroRegenAt = now + 1.0
        if (DungeonCartoon.HealPlayer(data.player, data.heroRegenPer) > 0)
            DungeonCartoon.Fx(data.player.GetCenter() + Vector(0, 0, 30), "tsunade_heal_icon", 0.3)
    }
}

function DungeonCartoon::HeroBuffInit(d)
{
    if ("heroSpeedUntil" in d)
        return
    d.heroSpeedUntil <- 0.0
    d.heroSpeedMult  <- 1.0
    d.heroMightUntil <- 0.0
    d.heroMight      <- 1.0
    d.heroRegenUntil <- 0.0
    d.heroRegenAt    <- 0.0
    d.heroRegenPer   <- 0.0
    d.heroRegenAcc   <- 0.0
    d.heroAegisUntil <- 0.0
    d.heroFxAt       <- 0.0
}

// Where something tossed / placed `dist` ahead of them lands (on the floor).
function DungeonCartoon::FloorAhead(h, dist)
{
    local eye = h.EyePosition()
    local f   = QAngle(0, h.EyeAngles().y, 0).Forward()
    local fr  = DC_TraceLine(eye, eye + f * dist, h)
    local p   = eye + f * (dist * fr - ((fr < 1.0) ? 20.0 : 0.0))
    local down = DC_TraceLine(p, p - Vector(0, 0, 400), h)
    return p - Vector(0, 0, 400.0 * down - 2.0)
}

// =============================================================================
// AVIAN
// =============================================================================
// Wings (from UpdateMovement): two more jumps in the air; hold Space falling to glide.
function DungeonCartoon::HeroWings(data, buttons, pressed, onGround, wasOnGround, m)
{
    local h = data.player
    if (!("flapsLeft" in data))
        data.flapsLeft <- m.flaps
    if (onGround)
    {
        data.flapsLeft = m.flaps
        return
    }
    if (data.hooking)
        return
    local v = h.GetAbsVelocity()
    if (!wasOnGround && (pressed & IN_JUMP) && data.flapsLeft > 0)
    {
        data.flapsLeft--
        h.SetAbsVelocity(Vector(v.x, v.y, data.cfg.jumpVelocity))
        DungeonCartoon.ForceAnimation(h, "jump_start")
        DungeonCartoon.PlayRoleSound(data.cfg, "movement", h)
        DungeonCartoon.Fx(h.GetOrigin(), m.particle, 0.5)
        return
    }
    if ((buttons & IN_JUMP) && v.z < -m.glideFall)
        h.SetAbsVelocity(Vector(v.x, v.y, -m.glideFall)) // gliding
}

// Gale Dash: where they look, cutting every zombie on the way.
function DungeonCartoon::GaleDash(data, cfg, sp)
{
    local h   = data.player
    local ang = h.EyeAngles()
    local pitch = ang.x
    if (pitch > sp.maxPitch) pitch = sp.maxPitch
    if (pitch < -sp.maxPitch) pitch = -sp.maxPitch
    local dir = QAngle(pitch, ang.y, 0).Forward()
    local flat = Vector(dir.x, dir.y, 0)
    flat.Norm()
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), sp.particle, 0.8)
    if ("flapsLeft" in data)
        data.flapsLeft = cfg.movement.flaps // (a dash refills the wings)
    DungeonCartoon.RunOverTime(h.GetOrigin(), sp.time + 0.5, { owner = h, team = h.GetTeam(), dir = dir, flat = flat, sp = sp, cfg = cfg, hit = {}, until = Time() + sp.time }, function(s)
    {
        local o = s.owner
        if (!o.IsValid() || !o.IsAlive() || o.GetTeam() != s.team)
            return false
        if (Time() >= s.until)
        {
            local v = o.GetAbsVelocity()
            o.SetAbsVelocity(v * s.sp.keep)
            return false
        }
        o.SetAbsVelocity(s.dir * s.sp.speed)
        local c = o.GetCenter()
        foreach (z in DungeonCartoon.EnemiesNear(o, c, s.sp.radius, 60.0))
        {
            if (z in s.hit)
                continue
            s.hit[z] <- true
            if (DungeonCartoon.DamageIfEnemy(z, s.sp.damage, o))
            {
                DungeonCartoon.ApplyKnockback(o, z, s.sp.knockback)
                DungeonCartoon.PlayRoleSound(s.cfg, "hit", z)
                DungeonCartoon.Fx(z.GetCenter(), s.sp.hitParticle, 0.4)
            }
        }
        DungeonCartoon.DamageSummonsInBox(c - s.flat * s.sp.radius, s.flat, s.sp.radius * 2.0, s.sp.radius, 60.0, s.sp.damage, s.hit, o)
        if (DungeonCartoon.Breakables.len() > 0)
            DungeonCartoon.BreakHitBox(c - s.flat * s.sp.radius, s.flat, s.sp.radius * 2.0, s.sp.radius, 60.0, s.sp.damage, s.hit, o)
        return true
    })
    return true
}

// =============================================================================
// CLERIC
// =============================================================================
function DungeonCartoon::BlessInit(d)
{
    if ("blessReady" in d)
        return
    d.blessPick  <- 0
    d.blessReady <- {}
    foreach (b in d.cfg.blessings)
        d.blessReady[b.id] <- 0.0
    d.fontReadyAt <- 0.0
}

function DungeonCartoon::BlessingOf(d)
{
    DungeonCartoon.BlessInit(d)
    return d.cfg.blessings[d.blessPick]
}

// Shift + E: the next blessing.
function DungeonCartoon::CycleBlessing(d)
{
    if (!("blessings" in d.cfg))
        return
    DungeonCartoon.BlessInit(d)
    d.blessPick = (d.blessPick + 1) % d.cfg.blessings.len()
    local b    = d.cfg.blessings[d.blessPick]
    local left = d.blessReady[b.id] - Time()
    DungeonCartoon.CenterMsg(d.player, "BLESSING: " + b.name + " (" + b.desc + ")  " + ((left > 0.0) ? format("- ready in %ds", (left + 0.99).tointeger()) : "- READY"), 2.0)
    DungeonCartoon.PlayRoleSound(d.cfg, "mode", d.player)
    d.skelHudNext = 0.0
}

// Right click: the picked blessing on who she aims at (or herself).
function DungeonCartoon::CastBlessing(data, cfg)
{
    DungeonCartoon.BlessInit(data)
    local h   = data.player
    local b   = DungeonCartoon.BlessingOf(data)
    local now = Time()
    if (now < data.blessReady[b.id])
    {
        DungeonCartoon.CenterMsg(h, format("%s: %ds  (Shift + E for another blessing)", b.name, (data.blessReady[b.id] - now + 0.99).tointeger()), 1.5)
        return false
    }
    data.blessReady[b.id] = now + b.cooldown
    DungeonCartoon.BlessedGround(h, b, DungeonCartoon.GetAimPoint(h, cfg.blessRange), cfg)
    return true
}

// A circle of blessed ground: every human standing in it has blessing `b`
// (topped up a few times a second, wearing off blessLinger s after leaving).
function DungeonCartoon::BlessedGround(owner, b, pos, cfg)
{
    local until = Time() + b.time
    DungeonCartoon.BossRing(pos, b.radius, b.time, b.color, 18, DungeonCartoon.AoeSideHelp(owner))   // (2026-10-14: it helps - AoeSideHelp)
    local qf = DungeonCartoon.QuietFx(b.time - 0.5, b.time + 0.5)   // (2026-10-14: a boss fight - a short puff)
    DungeonCartoon.FxTimed(pos + Vector(0, 0, 4), "druid_tranquility", qf[0], qf[1])
    DungeonCartoon.PlayRoleSound(cfg, "secondary", null, pos)
    DungeonCartoon.CenterMsg(owner, b.name + " - on the ground for " + b.time.tointeger() + "s", 1.5)
    local zone = { b = b, pos = pos, owner = owner, team = owner.GetTeam(), until = until, told = {}, tickAt = 0.0, linger = cfg.blessLinger }
    DungeonCartoon.BlessZones.append(zone)
    DungeonCartoon.RunOverTime(pos, b.time + 0.5, { zone = zone }, function(s)
    {
        local z   = s.zone
        local now = Time()
        if (now >= z.until)
        {
            local i = DungeonCartoon.BlessZones.find(z)
            if (i != null)
                DungeonCartoon.BlessZones.remove(i)
            return false
        }
        if (now < z.tickAt)
            return true
        local dt = (z.tickAt > 0.0) ? now - z.tickAt + 0.25 : 0.25
        z.tickAt = now + 0.25
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", z.pos, DungeonCartoon.ZoneSearch(z.b.radius)); )
        {
            if (!p.IsAlive() || p.GetTeam() != z.team)
                continue
            local o = p.GetOrigin()
            if (!DungeonCartoon.ZoneHas(o, z.pos, z.b.radius))   // (2026-10-18: up and down the same - ZoneHas) - was 100 up and down
                continue
            DungeonCartoon.BlessedGroundOn(p, z, now, (dt > 0.5) ? 0.5 : dt)
        }
        if (z.b.id == "renewal" && z.team == DC_HUMAN_TEAM)   // (round 22: the Hall's training dummies show it)
            foreach (d in DungeonCartoon.DummiesNear(z.pos, z.b.radius))
                DungeonCartoon.DummyHeal(d, z.b.heal / z.b.time * ((dt > 0.5) ? 0.5 : dt), z.owner)
        return true
    })
}

// Someone standing in blessed ground: its blessing, for a moment more.
function DungeonCartoon::BlessedGroundOn(p, z, now, dt)
{
    local d = DungeonCartoon.RecordOf(p)
    if (d == null)
        return
    DungeonCartoon.HeroBuffInit(d)
    local b    = z.b
    local till = now + z.linger
    if (b.id == "might")
    {
        d.heroMightUntil = (d.heroMightUntil > till) ? d.heroMightUntil : till
        d.heroMight      = b.damage
    }
    else if (b.id == "haste")
    {
        local was = now < d.heroSpeedUntil
        d.heroSpeedUntil = (d.heroSpeedUntil > till) ? d.heroSpeedUntil : till
        d.heroSpeedMult  = b.speed
        if (!was)
            DungeonCartoon.RefreshBaseSpeed(d)
    }
    else if (b.id == "aegis")
    {
        if (!DungeonCartoon.IsImmune(p)) // (a running Immunity looks after itself)
            NetProps.SetPropInt(p, "m_takedamage", 0)
        d.heroAegisUntil = till
    }
    else if (b.id == "renewal")
    {
        d.heroRegenAcc += b.heal / b.time * dt
        local whole = d.heroRegenAcc.tointeger()
        if (whole > 0)
        {
            d.heroRegenAcc -= whole
            if (DungeonCartoon.HealPlayer(p, whole) > 0 && now >= d.heroFxAt)
            {
                d.heroFxAt = now + 1.0
                DungeonCartoon.Fx(p.GetCenter() + Vector(0, 0, 30), "tsunade_heal_icon", 0.3)
            }
        }
        DungeonCartoon.Cleanse(p)
    }
    if (!(p in z.told))
    {
        z.told[p] <- true
        DungeonCartoon.GlowOn(p, "sprites/light_glow02_add.vmt", b.color, 0.5, 0.8)
        DungeonCartoon.PlayRoleSound(DungeonCartoon.Models.human_cleric, "heal", p, null, z.owner)   // (round 47: atksnd - the cleric's)
        DungeonCartoon.CenterMsg(p, "BLESSED GROUND: " + b.name + " (" + b.desc + ") while you stand in it", 2.0)
    }
}

// Puts blessing `b` on `p` (from cleric `by`), `share` x its length.
function DungeonCartoon::Bless(p, b, by, share)
{
    local d = DungeonCartoon.RecordOf(p)
    if (d == null)
        return
    DungeonCartoon.HeroBuffInit(d)
    local now  = Time()
    local time = b.time * share
    if (b.id == "might")
    {
        d.heroMightUntil = now + time
        d.heroMight      = b.damage
    }
    else if (b.id == "haste")
    {
        d.heroSpeedUntil = now + time
        d.heroSpeedMult  = b.speed
        DungeonCartoon.RefreshBaseSpeed(d)
    }
    else if (b.id == "aegis")
        DungeonCartoon.GrantImmunity(p, time)
    else if (b.id == "renewal")
    {
        d.heroRegenUntil = now + time
        d.heroRegenAt    = now
        d.heroRegenPer   = b.heal * share / time
        DungeonCartoon.Cleanse(p)
    }
    DungeonCartoon.GlowOn(p, "sprites/light_glow02_add.vmt", b.color, 0.6, time)
    DungeonCartoon.Fx(p.GetCenter(), "tsunade_heal_icon", 0.5)
    DungeonCartoon.PlayRoleSound(DungeonCartoon.Models.human_cleric, "heal", p, null, (by != null) ? by : p)   // (round 47: atksnd - the blesser's)
    local from = (by != null && by != p) ? " - from " + DungeonCartoon.PlayerName(by) : ""
    DungeonCartoon.CenterMsg(p, "BLESSED: " + b.name + " (" + b.desc + ", " + time.tointeger() + "s)" + from, 2.5)
    if (by != null && by != p)
        DungeonCartoon.CenterMsg(by, b.name + " -> " + DungeonCartoon.PlayerName(p), 1.5)
}

// Frostbite, slows: gone.
function DungeonCartoon::Cleanse(p)
{
    if (("Frost" in DungeonCartoon) && (p in DungeonCartoon.Frost))
    {
        local e = DungeonCartoon.Frost[p]
        e.v = 0.0
        e.frozenUntil = 0.0
    }
    local sc = p.GetScriptScope()
    if (sc != null && ("dcSlowGen" in sc) && sc.dcSlowGen != 0)
        DungeonCartoon.ClearSlow(p, sc.dcSlowGen)
}

// Her status line: the blessings (the picked one marked), the font.
// compact (!dc hud - round 47, the user's video: the line ran off a narrow screen): only the picked one and the Font
// (Shift + E names each as she cycles)
function DungeonCartoon::BlessingLine(d, now, compact = false)
{
    DungeonCartoon.BlessInit(d)
    local out = ""
    foreach (i, b in d.cfg.blessings)
    {
        if (compact && i != d.blessPick)
            continue
        local left = d.blessReady[b.id] - now
        local st   = (left > 0.0) ? ((left + 0.99).tointeger() + "s") : "ready"
        local nm   = b.name.slice((b.name.find("of ") != null) ? b.name.find("of ") + 3 : 0)
        out += (((out != "") ? "   " : "") + ((i == d.blessPick) ? "> " + nm.toupper() + " " + st + " <" : nm + " " + st))
    }
    local f = d.fontReadyAt - now
    return out + (compact ? "  FONT " : "      FONT ") + ((f > 0.0) ? (f + 0.99).tointeger() + "s" : "ready")
}

// A fully charged mace: Smite, on what she aims at. false: nothing in sight
// (the mace swings as normal).
function DungeonCartoon::CastSmite(data)
{
    local h  = data.player
    local sm = data.cfg.smite
    local t  = DungeonCartoon.FindAimTarget(h, sm.range, false)
    if (t == null || !t.IsValid())
        return false
    local at = t.GetCenter()
    DungeonCartoon.FlashSprite(at + Vector(0, 0, 60), sm.sprite, 1.4, sm.delay + 0.1, sm.color)
    DungeonCartoon.PlayRoleSound(data.cfg, "smite", h)
    DungeonCartoon.CenterMsg(h, "SMITE!", 0.8)
    DungeonCartoon.RunOverTime(at, sm.delay + 0.5, { owner = h, t = t, sm = sm, at = Time() + sm.delay, cfg = data.cfg }, function(s)
    {
        if (Time() < s.at)
            return true
        local o = s.owner
        local t = s.t
        if (!o.IsValid() || !t.IsValid())
            return false
        local pos = t.GetOrigin()
        DungeonCartoon.Fx(pos, s.sm.particle, 1.2)
        DungeonCartoon.Fx(t.GetCenter(), s.sm.hitParticle, 0.6)
        DungeonCartoon.PlayRoleSound(s.cfg, "impact", null, pos)
        if (t.GetClassname() == "player")
        {
            if (t.IsAlive() && DungeonCartoon.DamageIfEnemy(t, s.sm.damage, o))
            {
                DungeonCartoon.ApplySlow(t, s.sm.slow, s.sm.slowTime)
                local v = t.GetAbsVelocity()
                t.SetAbsVelocity(Vector(v.x * 0.3, v.y * 0.3, s.sm.lift))
            }
        }
        else
        {
            local rec = DungeonCartoon.BreakRecOf(t)
            if (rec != null)
                DungeonCartoon.DamageBreakable(rec, s.sm.damage, o, false, t.GetCenter())
            else if (t.entindex() in DungeonCartoon.Summons)
                DungeonCartoon.DamageSummon(t, s.sm.damage, o)
        }
        return false
    })
    return true
}

// R: the Holy Font.
function DungeonCartoon::HolyFont(data)
{
    DungeonCartoon.BlessInit(data)
    local h   = data.player
    local f   = data.cfg.font
    local now = Time()
    if (now < data.fontReadyAt)
    {
        DungeonCartoon.CenterMsg(h, format("Holy Font: %ds", (data.fontReadyAt - now + 0.99).tointeger()), 1.0)
        return false
    }
    data.fontReadyAt = now + f.cooldown
    // one font each - the old one goes
    foreach (ft in DungeonCartoon.Fonts)
        if (ft.owner == h)
            ft.until = 0.0
    local pos = DungeonCartoon.FloorAhead(h, f.place)
    local e = SpawnEntityFromTable("prop_dynamic_override", { origin = pos, angles = Vector(0, h.EyeAngles().y, 0), model = f.model, solid = 0,
                                                              targetname = "dungeon_cartoon_temp" })
    if (e != null)
        e.AcceptInput("Skin", DungeonCartoon.HeroSkinOf(h, data.cfg).tostring(), null, null)
    local b = DungeonCartoon.BlessingOf(data)
    local ft = { h = e, pos = pos, owner = h, team = h.GetTeam(), bless = b, until = now + f.life, drank = {}, f = f, tickAt = 0.0 }
    DungeonCartoon.Fonts.append(ft)
    ft.ring <- DungeonCartoon.AoeRing(pos, f.radius, f.color, f.life, DungeonCartoon.AoeSideHelp(h))   // (round 42: where it heals) (2026-10-14: AoeSideHelp)
    DungeonCartoon.GlowOn(e, f.sprite, f.color, 0.9, f.life)
    DungeonCartoon.FxTimed(pos + Vector(0, 0, 4), f.particle, 1.5, 3.0)
    DungeonCartoon.PlayRoleSound(data.cfg, "font", null, pos)
    DungeonCartoon.ForceAnimation(h, "use_item")
    DungeonCartoon.CenterMsg(h, "Holy Font placed - it carries " + b.name, 2.0)
    DungeonCartoon.RunOverTime(pos, f.life + 1.0, { ft = ft }, function(s)
    {
        local ft = s.ft
        local now = Time()
        if (now >= ft.until || ft.h == null || !ft.h.IsValid())
        {
            if (ft.h != null && ft.h.IsValid())
            {
                DungeonCartoon.Fx(ft.pos, "dc_dust_puff", 0.6)
                ft.h.Kill()
            }
            if (("ring" in ft) && ft.ring != null && ft.ring.IsValid())
                ft.ring.Kill()
            local i = DungeonCartoon.Fonts.find(ft)
            if (i != null)
                DungeonCartoon.Fonts.remove(i)
            return false
        }
        if (now < ft.tickAt)
            return true
        ft.tickAt = now + 1.0
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", ft.pos, DungeonCartoon.ZoneSearch(ft.f.radius)); )
        {
            if (!p.IsAlive() || !DungeonCartoon.ZoneHas(p.GetOrigin(), ft.pos, ft.f.radius))   // (2026-10-18: up and down the same - ZoneHas)
                continue
            if (p.GetTeam() == ft.team)
                DungeonCartoon.StatHealBy(ft.owner, DungeonCartoon.HealPlayer(p, ft.f.heal), p)
            else if (p.GetTeam() == DC_ZOMBIE_TEAM)
                DungeonCartoon.ApplySlow(p, ft.f.zombieSlow, 1.2) // holy ground
        }
        if (ft.team == DC_HUMAN_TEAM)
            foreach (d in DungeonCartoon.DummiesNear(ft.pos, ft.f.radius))
                DungeonCartoon.DummyHeal(d, ft.f.heal, ft.owner)   // (round 22: the Hall's training dummies)
        return true
    })
    return true
}

// E next to a Holy Font: drink its blessing (once per font). true: E was used.
function DungeonCartoon::HeroUse(data)
{
    local p = data.player
    local o = p.GetOrigin()
    foreach (ft in DungeonCartoon.Fonts)
    {
        if (ft.team != p.GetTeam() || !DungeonCartoon.ZoneHas(o, ft.pos, ft.f.radius + 20.0))   // (2026-10-18: up and down the same - ZoneHas)
            continue
        if (p in ft.drank)
        {
            DungeonCartoon.CenterMsg(p, "You've already drunk from this font", 1.2)
            return true
        }
        ft.drank[p] <- true
        local by = ft.owner.IsValid() ? ft.owner : null
        local healed = DungeonCartoon.HealPlayer(p, ft.f.drink)   // (round 20: a drink heals too)
        if (by != null)
            DungeonCartoon.StatHealBy(by, healed, p)
        if (healed > 0)
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0778FF78You drink from the Holy Font: +" + healed.tointeger() + " health.")
        DungeonCartoon.PlayRoleSound(data.cfg, "drink", p)   // (round 42: a class's own - Cloud's Cure)
        DungeonCartoon.Bless(p, ft.bless, by, ft.f.share)
        return true
    }
    return false
}

// =============================================================================
// HOARDER
// =============================================================================
function DungeonCartoon::PickHoardItem()
{
    local total = 0
    foreach (k, it in DungeonCartoon.HoardItems)
        total += it.w
    local r = RandomInt(0, total - 1)
    local keys = []
    foreach (k, it in DungeonCartoon.HoardItems)
        keys.append(k)
    keys.sort() // (the same order every time)
    foreach (k in keys)
    {
        r -= DungeonCartoon.HoardItems[k].w
        if (r < 0)
            return k
    }
    return keys[0]
}

// Right click: something from the backpack.
function DungeonCartoon::Rummage(data, cfg, forced = null)
{
    local h   = data.player
    local rm  = cfg.rummage
    local id  = (forced != null) ? forced : DungeonCartoon.PickHoardItem()
    local it  = DungeonCartoon.HoardItems[id]
    local pos = DungeonCartoon.FloorAhead(h, rm.toss)
    DungeonCartoon.PlayRoleSound(cfg, "impact", null, pos)
    DungeonCartoon.Fx(pos + Vector(0, 0, 6), "dc_dust_puff", 0.5)
    DungeonCartoon.CenterMsg(h, "You pulled out: " + it.name + ((id == "junk") ? " (" + DungeonCartoon.JunkLines[RandomInt(0, DungeonCartoon.JunkLines.len() - 1)] + ")" : ""), 2.0)
    DungeonCartoon.SpawnHoardItem(id, pos, h, rm)
    // Supply Line: now and then, a second thing tumbles out
    if (forced == null && ("supply" in cfg) && RandomFloat(0.0, 1.0) < cfg.supply.double)
    {
        local id2 = DungeonCartoon.PickHoardItem()
        local p2  = pos + QAngle(0, h.EyeAngles().y + 90.0, 0).Forward() * 60.0
        DungeonCartoon.SpawnHoardItem(id2, p2, h, rm)
        DungeonCartoon.CenterMsg(h, "You pulled out: " + it.name + " AND " + DungeonCartoon.HoardItems[id2].name + "!", 2.0)
    }
    return true
}

function DungeonCartoon::SpawnHoardItem(id, pos, owner, rm)
{
    local it  = DungeonCartoon.HoardItems[id]
    local e   = null
    if ("model" in it)
    {
        local up = (it.kind == "pickup" && ("float" in rm)) ? rm.float : 4.0
        e = SpawnEntityFromTable("prop_dynamic_override", { origin = pos + Vector(0, 0, up), angles = Vector(0, RandomInt(0, 359), 0), model = it.model, solid = 0,
                                                            targetname = "dungeon_cartoon_temp" })
        if (e != null)
        {
            if (it.kind == "pickup" && ("scale" in rm))
                try { e.SetModelScale(rm.scale, 0.0) } catch (err) {}
            e.AcceptInput("Color", it.color, null, null)
            DungeonCartoon.GlowOn(e, "sprites/light_glow02_add.vmt", it.color, 0.5, ("life" in it) ? it.life : rm.life)
        }
    }
    local rings = null
    if (!("model" in it))
    {
        rings = DungeonCartoon.BossRing(pos, it.radius * 0.9, it.life, it.color, 10, DungeonCartoon.AoeSideHelp(owner))   // (2026-10-14: AoeSideHelp)
        if ("groundModel" in it)   // (round 47: the caltrops / the bear trap themselves)
            e = SpawnEntityFromTable("prop_dynamic_override", { origin = pos + Vector(0, 0, 2.0), angles = Vector(0, RandomInt(0, 359), 0),
                                                                model = it.groundModel, solid = 0, disableshadows = 1, targetname = "dungeon_cartoon_temp",
                                                                DefaultAnim = (it.kind == "trap") ? "open" : "idle" })
    }
    local drop = { id = id, it = it, h = e, pos = pos, owner = owner, team = owner.GetTeam(), until = Time() + (("life" in it) ? it.life : rm.life),
                   pickup = rm.pickup, tickAt = 0.0, yaw = (e != null) ? e.GetAngles().y : 0.0, rm = rm, rings = rings, held = 0.0 }
    DungeonCartoon.HoardDrops.append(drop)
    DungeonCartoon.RunOverTime(pos, drop.until - Time() + 1.0, { drop = drop }, function(s)
    {
        local d = s.drop
        local now = Time()
        local done = now >= d.until
        if (!done && d.it.kind == "pickup")
        {
            // (floating a little over the ground, bobbing and turning - easy to see)
            local rm = d.rm
            if (d.h != null && d.h.IsValid() && ("spin" in rm))
            {
                local t = now - s.started
                d.h.SetAbsOrigin(d.pos + Vector(0, 0, rm.float + sin(t * 2.5) * rm.bob))
                d.h.SetLocalAngles(QAngle(0, (d.yaw + t * rm.spin) % 360.0, 0))
            }
            for (local p = null; p = Entities.FindByClassnameWithin(p, "player", d.pos + Vector(0, 0, 20), d.pickup); )
            {
                if (p.IsAlive() && p.GetTeam() == d.team && DungeonCartoon.TakeHoardItem(p, d))
                {
                    done = true
                    break
                }
            }
        }
        else if (!done && now >= d.tickAt)
        {
            d.tickAt = now + (("every" in d.it) ? d.it.every : 0.1)
            local o = d.owner.IsValid() ? d.owner : null
            if (d.it.kind == "ground") // caltrops: skeletons and bosses on them too
                DungeonCartoon.HoardHitNpcs(d.pos, d.it.radius, d.it.npcDamage, o, false)
            else if (DungeonCartoon.HoardHitNpcs(d.pos, d.it.radius, d.it.npcDamage, o, true).len() > 0) // a bear trap bites a skeleton / a boss
            {
                DungeonCartoon.Fx(d.pos + Vector(0, 0, 8), "sword_impact", 0.5)
                DungeonCartoon.PlayRoleSound(DungeonCartoon.Models.human_hoarder, "trap", null, d.pos)
                d.held = 1.0   // (round 47: shut for a second)
                done = true
            }
            for (local z = null; !done && (z = Entities.FindByClassnameWithin(z, "player", d.pos + Vector(0, 0, 20), d.it.radius)); )
            {
                if (!z.IsAlive() || z.GetTeam() != DC_ZOMBIE_TEAM)
                    continue
                if (d.it.kind == "ground") // caltrops
                {
                    DungeonCartoon.ApplySlow(z, d.it.slow, d.it.every + 0.6)
                    if (o != null)
                    {
                        DungeonCartoon.NotALeftClick++ // (not a swing)
                        DungeonCartoon.DamageIfEnemy(z, d.it.damage, o)
                        DungeonCartoon.NotALeftClick--
                    }
                }
                else // bear trap: the first one in is caught
                {
                    DungeonCartoon.ApplySlow(z, 0.02, d.it.root)
                    DungeonCartoon.NoJump(z, d.it.root)
                    if (o != null)
                    {
                        DungeonCartoon.NotALeftClick++
                        DungeonCartoon.DamageIfEnemy(z, d.it.damage, o)
                        DungeonCartoon.NotALeftClick--
                    }
                    DungeonCartoon.Fx(z.GetOrigin(), "sword_impact", 0.5)
                    DungeonCartoon.PlayRoleSound(DungeonCartoon.Models.human_hoarder, "trap", null, d.pos)
                    DungeonCartoon.CenterMsg(z, "CAUGHT IN A BEAR TRAP!", d.it.root)
                    d.held = d.it.root   // (round 47: shut on them while they're held)
                    done = true
                    break
                }
            }
        }
        if (!done)
            return true
        if (d.rings != null)   // (round 47: the ring goes with it - a sprung trap's didn't)
            foreach (r in d.rings)
                if (r != null && r.IsValid())
                    r.Kill()
        if (d.h != null && d.h.IsValid())
        {
            if (d.held > 0.0)
            {
                // (round 47) the bear trap snaps shut - and stays shut while it holds them
                d.h.AcceptInput("SetAnimation", "snap", null, null)
                d.h.AcceptInput("SetDefaultAnimation", "closed", null, null)
                EntFireByHandle(d.h, "Kill", "", d.held, null, null)
            }
            else
                d.h.Kill()
        }
        local i = DungeonCartoon.HoardDrops.find(d)
        if (i != null)
            DungeonCartoon.HoardDrops.remove(i)
        return false
    })
    return drop
}

// Someone walked over it. false: not for them (e.g. Bandages on someone unhurt).
function DungeonCartoon::TakeHoardItem(p, drop)
{
    local it = drop.it
    local d  = DungeonCartoon.RecordOf(p)
    if (d == null)
        return false
    local msg = null
    if (drop.id == "bandages")
    {
        if (p.GetHealth() >= DungeonCartoon.MaxHealthOf(d))
            return false
        DungeonCartoon.HealPlayer(p, it.heal)
        msg = "+" + it.heal.tointeger() + " health"
    }
    else if (drop.id == "tonic")
    {
        DungeonCartoon.HeroBuffInit(d)
        d.heroSpeedUntil = Time() + it.time
        d.heroSpeedMult  = it.speed
        DungeonCartoon.RefreshBaseSpeed(d)
        msg = "+25% speed for " + it.time.tointeger() + "s"
    }
    else if (drop.id == "flask")
    {
        if ("rAbility" in d.cfg)
            return false // (the Cleric has no firebomb)
        if (!DungeonCartoon.FirebombGive(d))
            return false // (already carrying all they can)
        msg = "+1 firebomb (R) - " + d.fbCharges + "/" + DungeonCartoon.FirebombMax(d)
    }
    else if (drop.id == "charm")
    {
        DungeonCartoon.GrantImmunity(p, it.immune)
        msg = "no damage for " + it.immune.tointeger() + "s"
    }
    else
        msg = "it's " + DungeonCartoon.JunkLines[RandomInt(0, DungeonCartoon.JunkLines.len() - 1)] + ". Why?"
    DungeonCartoon.PlayRoleSound(DungeonCartoon.Models.human_hoarder, "pickup", p)
    DungeonCartoon.CenterMsg(p, it.name.toupper() + ": " + msg, 2.0)
    return true
}


// =============================================================================
// PLANT WARRIOR
// =============================================================================
DC_Keep("StanceCfgs", {}) // "class:stance" -> the class's settings with that stance's attack

// Her stance now (the first one to start with).
function DungeonCartoon::StanceOf(data)
{
    if (!("stances" in data.cfg))
        return null
    if (!("stance" in data))
        data.stance <- data.cfg.stanceOrder[0]
    return data.stance
}

// What her left click is right now: the class's own settings, or (a stance
// with an `attack`) a copy of them with that stance's attack.
function DungeonCartoon::AttackCfgOf(data)
{
    local st = DungeonCartoon.StanceOf(data)
    if (st == null || !("attack" in data.cfg.stances[st]))
        return data.cfg
    local key = data.role + ":" + st
    if (!(key in DungeonCartoon.StanceCfgs) || DungeonCartoon.StanceCfgs[key].of != data.cfg)
    {
        local c = clone data.cfg
        foreach (k, v in data.cfg.stances[st].attack)
            c[k] <- v
        DungeonCartoon.StanceCfgs[key] <- { of = data.cfg, cfg = c }
    }
    return DungeonCartoon.StanceCfgs[key].cfg
}

// Right click: the next stance.
function DungeonCartoon::SwitchStance(data, cfg)
{
    local order = cfg.stanceOrder
    local i = order.find(DungeonCartoon.StanceOf(data))
    data.stance = order[(i + 1) % order.len()]
    local st = cfg.stances[data.stance]
    if ("stanceIdle" in data)
        delete data.stanceIdle
    if ("idle" in st)
        data.stanceIdle <- st.idle
    DungeonCartoon.ForceAnimation(data.player, st.anim)
    DungeonCartoon.PlayRoleSound(cfg, "stance", data.player)
    DungeonCartoon.CenterMsg(data.player, st.label + " STANCE - " + st.desc, 2.5)
    return true
}

// A thrown weapon: gone from her hand until her next attack is ready (it grows back).
function DungeonCartoon::WeaponThrown(data, part)
{
    DungeonCartoon.SetBodygroup(data.prop, part, 1)
    if (!("weaponBackAt" in data))
        data.weaponBackAt <- 0.0
    data.weaponBackAt = data.nextAttackTime
}

function DungeonCartoon::WeaponBack(data)
{
    data.weaponBackAt = 0.0
    DungeonCartoon.SetBodygroup(data.prop, "spear", 0)
    if (data.prop != null && data.prop.IsValid())
        DungeonCartoon.Fx(data.prop.GetOrigin() + Vector(0, 0, 40), "druid_heal_icon", 0.4) // (it sprouts)
}

// A model's bodygroup by name (0 = its first part, 1 = the next - "blank" for the spear).
function DungeonCartoon::SetBodygroup(ent, name, value)
{
    if (ent == null || !ent.IsValid())
        return
    try
    {
        local g = ent.FindBodygroupByName(name)
        if (g >= 0)
            ent.SetBodygroup(g, value)
    }
    catch (e) {}
}

// Pole Vault (from UpdateMovement): jump while crouching - up and forward on her spear.
function DungeonCartoon::PoleVault(data, buttons, pressed, onGround, wasOnGround, m)
{
    local h = data.player
    local now = Time()
    if (!(pressed & IN_JUMP) || !(onGround || wasOnGround) || !(buttons & IN_DUCK))
        return
    if (now < data.moveReadyAt)
    {
        DungeonCartoon.CenterMsg(h, format("Pole Vault: %ds", (data.moveReadyAt - now + 0.99).tointeger()), 1.0)
        return
    }
    data.moveReadyAt = now + m.cooldown
    local f = QAngle(0, h.EyeAngles().y, 0).Forward()
    h.SetAbsVelocity(Vector(f.x * m.forward, f.y * m.forward, m.up))
    DungeonCartoon.ForceAnimation(h, "jump_start")
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 4), m.particle, 0.6)
    DungeonCartoon.PlayRoleSound(data.cfg, "movement", h)
}

// The Hoarder's caltrops and bear traps on skeletons and bosses (props, not
// players - Summons.nut): the NPCs within `radius` (or the first one), hurt.
function DungeonCartoon::HoardHitNpcs(pos, radius, damage, owner, first)
{
    local hit = []
    foreach (idx, e in DungeonCartoon.Summons)
    {
        if (e.prop == null || !e.prop.IsValid())
            continue
        local pad = ("pad" in e) ? e.pad : 0.0
        local hp  = ("hpad" in e) ? e.hpad : 0.0
        local d = DungeonCartoon.SummonHitCenter(e) - pos
        if (d.x * d.x + d.y * d.y <= (radius + pad) * (radius + pad) && fabs(d.z) <= 80.0 + hp)
        {
            hit.append(e.prop)
            if (first)
                break
        }
    }
    if (owner == null || !owner.IsValid())
        return hit
    DungeonCartoon.NotALeftClick++ // (a trap isn't a swing - Combat.nut)
    try
    {
        foreach (p in hit) // (after the loop: a hit can end a skeleton or a boss)
            DungeonCartoon.DamageSummon(p, damage, owner)
    }
    catch (err)
    {
        DungeonCartoon.NotALeftClick--
        throw err
    }
    DungeonCartoon.NotALeftClick--
    return hit
}
