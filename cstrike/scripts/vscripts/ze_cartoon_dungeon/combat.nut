// =============================================================================
// Combat.nut - how fighting FEELS for the humans (no guns on this map - their
// left click is their gun). Included by MapManager.nut.
//
//   CHARGE        LEFT CLICK (humans): TAP for a quick hit (every ChargeCfg.tapCooldown
//                 s - light damage, a small shove), or HOLD to charge it and let go
//                 for a strong one (up to full in about the class's old attack
//                 time: more damage, a big shove; a ding only you hear and a glow
//                 on you when it's full). Tapping as fast as you can does ~70% of
//                 the class's old damage per second, full charges ~130%.
//   COMBO         every ComboCfg.hits-th basic hit in a row is a POWER HIT: more
//                 damage, a much bigger shove, a burst and a thump. Each landed
//                 hit also plays a small hit-confirm sound only the attacker hears.
//   NO KNIFE      a human's knife does nothing (KnifeCfg) - only their class's
//                 attacks hurt. (Zombies keep theirs: that's how they infect.)
//   REACH         melee classes: each swing briefly marks how far it reaches (a
//                 few glows at its tip), and a soft tick (only you hear it) when
//                 a zombie comes into your reach (ReachCfg).
//   FIREBOMB      R (humans): a flask lobbed where you aim - it bursts into a
//                 fire patch that slows and burns zombies (FirebombCfg). It
//                 replaces the HE grenade (restricted - MapSettingsCfg).
//   TEAM HEALTH   healers (the Lightbinder, the Skeleton Heal Mage) see their
//                 teammates' health on screen - the one they aim at first (TeamHudCfg).
// =============================================================================

DungeonCartoon.ComboCfg <- {
    enabled  = true
    hits     = 3      // every 3rd landed basic hit in a row is a power hit...
    window   = 2.5    // ...each within this long of the one before
    damage   = 1.5    // x damage
    push     = 1.7    // x the shove
    slow     = 0.7    // and it staggers zombies (x speed)...
    slowTime = 0.6    // ...for this long
    counts   = 1.6    // a hit up to this long after a left click counts as that left click's (projectiles fly)
    particle = "fireball_impact"
    hitMarker = true  // the small hit-confirm sound (only the attacker hears it)...
    notes     = [78, 89, 100, 113, 127] // ...on one of these pitches (%) each time...
    climb     = 12    // ...+ this for every hit of the combo so far
}

DungeonCartoon.ChargeCfg <- {
    enabled     = true
    // (round 47 - the user: "all players have a charge sprite which isn't really needed, hard to see - save 64 edicts") the
    // glow on a charging player: off - the charge bar (your own screen) and the "fully charged" ding stay
    glowOn      = false
    tapCooldown = 0.5   // a quick tap: every this often at most
    grace       = 0.15  // held shorter than this: still a tap
    tapDps      = 0.7   // tapping flat out: this x the class's old damage per second...
    fullDps     = 1.3   // ...holding every hit to full: this x
    tapPush     = 0.6   // x the class's shove on a tap...
    fullPush    = 1.6   // ...on a full charge
    minCharge   = 0.6   // a full charge takes the class's old attack time, but at least this...
    maxCharge   = 1.5   // ...and at most this
    fullSpeed   = 1.3   // a fully charged bolt flies this much faster
    healFull    = 2.0   // a heal bolt (the Lightbinder's heal mode) on a full charge: x its heal - a tap heals as little as
                        // a tap hurts (round 20 - the user: charging a heal should be worth it; with the damage curve it was x1.3)
    glow        = "255 225 140" // the glow on you while you charge: grows...
    fullGlow    = "255 150 40"  // ...and turns this colour when it's full
    bar         = true          // "CHARGING [||||....] 40%" just under YOUR crosshair while you hold it...
    barEvery    = 0.1
    barLength   = 14
    barChannel  = 5             // ...on its own line of screen text - boss messages, frostbite and the rest use
    barY        = 0.56          //    the centre-screen line, and the two used to overwrite each other every 0.1s
    barColor    = "255 225 140"
    fullColor   = "255 150 40"
}

DungeonCartoon.KnifeCfg <- {
    blockHumans = true // a human's knife can't hit (their class attacks are their weapons)
}

DungeonCartoon.ReachCfg <- {
    arc      = true   // melee swings: glows at the tip of the reach, for a moment
    arcColor = "255 240 200"
    arcTime  = 0.18
    arcScale = 0.26   // (one glow - a little bigger than the old middle one, 0.22)
    tick     = true   // a soft tick (only you hear it) when an enemy comes into reach and your swing is ready
    every    = 0.1
}

// (round 48 - the server's "CUtlRBTree overflow" crash: every entity a script spawns pools a script-ID string until the
// map changes - a glow per swing / per charge / per firebomb filled the 65k pool in a few hours) the swing mark, the
// charge glow and the firebomb's flask + glow are made once per player per round and reused: moved, shown, hidden again.
// A round's restart removes them; the tables start over with it.
DC_EveryRound(function() { DungeonCartoon.Reused <- {}; DungeonCartoon.ReusedGen <- {}; DungeonCartoon.ReusedOn <- {}; DungeonCartoon.ReusedBusy <- {} })

// key ("what_entindex") -> its entity, made from cls / kv the first time (or when it's gone)
function DungeonCartoon::ReusedEnt(key, cls, kv)
{
    local e = (key in DungeonCartoon.Reused) ? DungeonCartoon.Reused[key] : null
    if (e != null && e.IsValid())
        return e
    e = SpawnEntityFromTable(cls, kv)
    if (e != null)
        DungeonCartoon.Reused[key] <- e
    return e
}

// a new use of it: its stamp - a hide queued for an older use leaves this one alone
function DungeonCartoon::ReuseStamp(key)
{
    local n = ((key in DungeonCartoon.ReusedGen) ? DungeonCartoon.ReusedGen[key] : 0) + 1
    DungeonCartoon.ReusedGen[key] <- n
    return n
}

// hide a reused sprite (HideSprite) / prop (TurnOff) - if no newer use has taken it since `gen` (null: whatever)
function DungeonCartoon::ReuseHide(key, gen = null, input = "HideSprite")
{
    if (gen != null && (!(key in DungeonCartoon.ReusedGen) || DungeonCartoon.ReusedGen[key] != gen))
        return
    if ((key in DungeonCartoon.Reused) && DungeonCartoon.Reused[key].IsValid())
        DungeonCartoon.Reused[key].AcceptInput(input, "", null, null)
}

// move a reused entity without the client gliding it there from where it was (EF_NOINTERP, cleared after the frame)
function DungeonCartoon::ReuseMove(e, pos)
{
    NetProps.SetPropInt(e, "m_fEffects", NetProps.GetPropInt(e, "m_fEffects") | 8)
    e.SetAbsOrigin(pos)
}

DungeonCartoon.FirebombCfg <- {
    enabled   = true
    key       = IN_RELOAD // R - bound by default, and no human class uses it
    carry     = 1         // how many a human gets - a class's own `firebombs` (the Hoarder 3, the rogues 2). Thrown is gone:
                          // that's all they get this life (a Spare Firebomb the Hoarder drops gives one back)
    refill    = false     // true: a thrown one comes back after `cooldown` instead
    cooldown  = 22.0      // (refill only)
    // (2026-10-20 - the user: "prevent people from throwing their R in spawn so they loose their grenades as they dont really
    // know that its a 1 use only") not in the Tavern - the lobby, the Warmup, its safe zones: it isn't used up, it says why
    tavernBlock = true
    speed     = 950.0     // thrown along the aim...
    up        = 220.0     // ...with this much lift (a lob)
    gravity   = 800.0
    maxTime   = 2.5
    radius    = 170.0     // the burst
    damage    = 8.0       // on the burst (a human's damage to zombies is multiplied - DamageCfg)
    slow      = 0.6       // zombies in it: x speed...
    slowTime  = 1.2       // ...for this long (refreshed while they stand in the fire)
    burn      = 3.0       // set on fire this long
    patch     = 3.5       // the fire burns on the ground this long
    tick      = 0.5       // (every this often: slow + burn + tickDamage)
    tickDamage = 2.0
    // Skeletons, bosses and breakable props don't get the x12 zombie PLAYERS
    // get (DamageCfg.humanVsZombie) - 8 raw damage did nothing to a boss.
    // Their own numbers: the burst, and every tick they're in the fire.
    npcDamage     = 60.0
    npcTickDamage = 8.0   // (~7 ticks: about 115 in all to something that stays in it)
    model     = "models/dungeon_cartoon_models/characters/adventurer_smokebomb.mdl" // the flask (the rogue's smoke bomb, tinted)
    tint      = "255 140 60"
    sounds    = { toss = DC_Sfx("throw", 2), burst = [DC_Sfx("glass_toss"), DC_Sfx("glass_break_1")], fire = DC_Sfx("ignite") }
}

DungeonCartoon.NotALeftClick <- 0 // > 0 while fire (not a swing) is doing the damage - ComboOnHit

DungeonCartoon.TeamHudCfg <- {
    enabled = false   // (round 28 - the user: the hurt are marked over their heads now (passives.nut HurtGlowCfg) - not this line)
    every   = 0.5
    range   = 1500.0 // teammates this close
    show    = 4      // at most this many (the most hurt)
}

// =============================================================================
// The charged left click
// =============================================================================
function DungeonCartoon::UsesCharge(data)
{
    return DungeonCartoon.ChargeCfg.enabled && data.team == DC_HUMAN_TEAM && data.cfg.attackType != "heal"
}

// How long a full charge takes for this class.
function DungeonCartoon::ChargeTime(cfg)
{
    local c = DungeonCartoon.ChargeCfg
    local t = cfg.attackCooldown
    return (t < c.minCharge) ? c.minCharge : ((t > c.maxCharge) ? c.maxCharge : t)
}

// [damage x, shove x] for a left click charged `charge` (0 = a tap .. 1 = full).
function DungeonCartoon::ChargeMults(cfg, charge)
{
    local c  = DungeonCartoon.ChargeCfg
    if (charge < 0.0) charge = 0.0
    if (charge > 1.0) charge = 1.0
    local tapD  = c.tapDps * c.tapCooldown / cfg.attackCooldown
    if (tapD < 0.15) tapD = 0.15
    if (tapD > 1.0) tapD = 1.0
    local fullD = c.fullDps * DungeonCartoon.ChargeTime(cfg) / cfg.attackCooldown
    if (fullD < 0.8) fullD = 0.8
    return [tapD + (fullD - tapD) * charge, c.tapPush + (c.fullPush - c.tapPush) * charge]
}

// A heal bolt's x for a charge (0 = a tap .. 1 = full): a tap as the damage curve has it, a full charge ChargeCfg.healFull.
function DungeonCartoon::ChargeHealMult(cfg, charge)
{
    if (charge < 0.0) charge = 0.0
    if (charge > 1.0) charge = 1.0
    local tap = DungeonCartoon.ChargeMults(cfg, 0.0)[0]
    return tap + (DungeonCartoon.ChargeCfg.healFull - tap) * charge
}

// (round 45 - the user: "stronger hit feedback: a small damage number - but do not add flashing lights") what you just
// hit for, on the attack line under your crosshair, only on your screen: the hits of the last `window` added up (a
// sweep through five zombies: one number), sent at most every `every`. Rounded (exact under 100, to 5 under 1000, to 50
// over) - every different text goes into the engine's string pool (65k: the crash), so there are only a few hundred.
// (round 48 - the server's pool crash: coarser - exact under 10, to 5 under 100, to 50 under 1000, to 500 under 10000,
// then "-10000+": ~65 texts, ~130 with POWER HIT)
DungeonCartoon.HitNumCfg <- { enabled = true, window = 0.5, every = 0.12, hold = 0.7, color = "255 255 255", powerColor = "255 200 60" }
DC_EveryRound(function() { DungeonCartoon.HitNums <- {} })   // entindex -> { sum, last, sentAt, dirty, power }

function DungeonCartoon::HitNumber(attacker, damage)
{
    if ("StatDamage" in DungeonCartoon) DungeonCartoon.StatDamage(attacker, damage)   // (the stage card's top damage - stats.nut)
    local c = DungeonCartoon.HitNumCfg
    local sd = DungeonCartoon.SnapRec(attacker)   // (round 49: a player in this frame's snapshot - valid, a player, its slot)
    if (!c.enabled || attacker == null || damage <= 0.0 || ((sd != null) ? !sd.sOk : (!attacker.IsValid() || attacker.GetClassname() != "player"))
        || DungeonCartoon.IsBot(attacker))
        return
    local now = Time()
    local idx = DungeonCartoon.IdxOf(attacker)
    if (!(idx in DungeonCartoon.HitNums))
        DungeonCartoon.HitNums[idx] <- { sum = 0.0, last = -10.0, sentAt = -10.0, dirty = false, power = false, powerAt = -10.0 }
    local st = DungeonCartoon.HitNums[idx]
    if (now - st.last > c.window)
    {
        st.sum = 0.0
        st.power = false
    }
    st.sum += damage
    st.last = now
    st.dirty = true
    if (now - st.powerAt < 0.3)
        st.power = true
    if (now >= st.sentAt + c.every)
        DungeonCartoon.HitNumberSend(attacker, st, now)
}

function DungeonCartoon::HitNumberText(n)
{
    n = (n + 0.5).tointeger()
    if (n >= 10000)
        return "-10000+"
    if (n >= 1000)
        n = (n + 250) / 500 * 500
    else if (n >= 100)
        n = (n + 25) / 50 * 50
    else if (n >= 10)
        n = (n + 2) / 5 * 5
    return (n >= 10000) ? "-10000+" : "-" + n
}

function DungeonCartoon::HitNumberSend(p, st, now)
{
    local c = DungeonCartoon.HitNumCfg
    st.sentAt = now
    st.dirty = false
    DungeonCartoon.ChargeLine(p, (st.power ? "POWER HIT!  " : "") + DungeonCartoon.HitNumberText(st.sum), st.power ? c.powerColor : c.color, c.hold)
    local d = DungeonCartoon.RecordOf(p)
    if (d != null && ("chargeBarN" in d))
        d.chargeBarN = -1   // (a charge bar under way: drawn again at its next step)
}

// (every think - core.nut) a number held back by `every`: out now
function DungeonCartoon::HitNumberFlush(idx, now)
{
    if (!(idx in DungeonCartoon.HitNums))
        return
    local st = DungeonCartoon.HitNums[idx]
    if (st.dirty && now >= st.sentAt + DungeonCartoon.HitNumCfg.every && (idx in DungeonCartoon.Players))
        DungeonCartoon.HitNumberSend(DungeonCartoon.Players[idx].player, st, now)
}

// The attack line under the crosshair (charging, POWER HIT) - its own screen
// text, so it never fights boss messages for the centre of the screen.
function DungeonCartoon::ChargeLine(h, msg, color, hold)
{
    local c = DungeonCartoon.ChargeCfg
    DungeonCartoon.ScreenText(h, c.barChannel, msg, color, -1, c.barY, hold, 0.0, 0.15)
}

// Every think: pressing starts the charge, letting go attacks. While it's held
// (past a tap): a glow on them that grows (everyone sees it - a strong hit is
// coming) and a charge bar on THEIR screen; full: a ding only they hear.
function DungeonCartoon::UpdateCharge(data, buttons, pressed, trigger)
{
    local c   = DungeonCartoon.ChargeCfg
    local now = Time()
    if (!("chargeFrom" in data))
    {
        data.chargeFrom <- -1.0
        data.chargeCued <- false
        data.chargeGlow <- null
        data.chargeBarAt <- 0.0
        data.chargeBarN <- -1   // (round 45: the bar's step last sent - only a new one goes out)
    }
    if (pressed & trigger)
    {
        data.chargeFrom = now
        data.chargeCued = false
        data.chargeBarAt = 0.0
        data.chargeBarN = -1
    }
    if (data.chargeFrom < 0.0)
        return
    local held = now - data.chargeFrom - c.grace
    local ct   = DungeonCartoon.ChargeTime(data.cfg)
    local frac = (held <= 0.0) ? 0.0 : ((held >= ct) ? 1.0 : held / ct)
    local h    = data.player
    if (buttons & trigger)
    {
        if (held <= 0.0)
            return // (still could be a tap)
        // the glow: small and faint at first, growing as it charges
        local g = data.chargeGlow
        if (c.glowOn && (g == null || !g.IsValid()))
        {
            // (round 48 - the string pool: the player's one glow for the round, shown again - was a new sprite every charge)
            local key = "charge_" + h.entindex()
            local holder = DungeonCartoon.FxHolder(h)
            g = DungeonCartoon.ReusedEnt(key, "env_sprite", { origin = h.GetCenter() + Vector(0, 0, 10), model = "sprites/light_glow02_add.vmt",
                rendermode = 5, rendercolor = c.glow, renderamt = 120, scale = 0.1, spawnflags = 1, targetname = "dungeon_cartoon_temp" })
            if (g != null)
            {
                if (!(key in DungeonCartoon.ReusedOn) || DungeonCartoon.ReusedOn[key] != holder)
                {
                    // (on someone new to carry it - their first charge, or a new body: fixed on it over their middle)
                    g.AcceptInput("ClearParent", "", null, null)
                    DungeonCartoon.ReuseMove(g, h.GetCenter() + Vector(0, 0, 10))
                    g.AcceptInput("SetParent", "!activator", holder, null)
                    DungeonCartoon.ReusedOn[key] <- holder
                }
                g.AcceptInput("Color", c.glow, null, null)   // (the last charge's full glow off it)
                NetProps.SetPropFloat(g, "m_flSpriteScale", 0.1)
                g.AcceptInput("Alpha", "120", null, null)
                g.AcceptInput("ShowSprite", "", null, null)
                local gen = DungeonCartoon.ReuseStamp(key)
                DungeonCartoon.Later(10.0, function() { DungeonCartoon.ReuseHide(key, gen) })   // (backup - it was a Kill)
            }
            data.chargeGlow = g
        }
        if (now >= data.chargeBarAt)
        {
            data.chargeBarAt = now + c.barEvery
            if (g != null && g.IsValid())
            {
                NetProps.SetPropFloat(g, "m_flSpriteScale", 0.1 + 0.3 * frac)
                g.AcceptInput("Alpha", (120 + 100 * frac).tointeger().tostring(), null, null)
            }
            if (c.bar && frac < 1.0)
            {
                local n = (frac * c.barLength).tointeger()
                // (round 45 - the second session: every send takes one of a client's 16 screen-text slots for its hold)
                // only when the bar moves - its percent follows the bar's steps, so at most barLength sends a charge
                if (data.chargeBarN != n)
                {
                    data.chargeBarN = n
                    local bar = ""
                    for (local i = 0; i < c.barLength; i++)
                        bar += (i < n) ? "|" : "."
                    DungeonCartoon.ChargeLine(h, "CHARGING  [" + bar + "]  " + (n * 100 / c.barLength) + "%", c.barColor, 0.6)
                }
            }
        }
        // full: a ding (only you), the glow flares up
        if (!data.chargeCued && frac >= 1.0)
        {
            data.chargeCued = true
            DungeonCartoon.SoundToPlayer(DungeonCartoon.EventSounds.charged, h, 0.7)
            if (g != null && g.IsValid())
            {
                g.AcceptInput("Color", c.fullGlow, null, null)
                NetProps.SetPropFloat(g, "m_flSpriteScale", 0.45)
            }
            if (c.bar)
                DungeonCartoon.ChargeLine(h, "FULLY CHARGED - let go!", c.fullColor, 3.0)
        }
        return
    }
    // let go: attack
    data.chargeFrom = -1.0
    if (c.bar && held > 0.0)
        DungeonCartoon.ChargeLine(h, " ", c.barColor, 0.05) // (the bar goes)
    if (data.chargeGlow != null && data.chargeGlow.IsValid())
        data.chargeGlow.AcceptInput("HideSprite", "", null, null)   // (round 48: kept for their next charge - the string pool)
    data.chargeGlow = null
    data.fullShot <- (frac >= 1.0) ? Time() : 0.0   // (b1: Fully Charged - the first zombie it lands on counts it: heroes.nut HeroOnHit)
    DungeonCartoon.TryAttack(data, frac)
    DungeonCartoon.GuideOnSwing(data, frac) // (the "hold to charge" tip - Guide.nut)
}

// =============================================================================
// Every think, per player (from UpdateAnimation)
// =============================================================================
function DungeonCartoon::UpdateCombat(data, buttons, pressed, powers)
{
    local h   = data.player
    local now = Time()
    // (2026-12-10) a zombie class with an R of its own (the Snowbeast's Snowball Barrage) - powers not sealed by a boss
    if (data.team == DC_ZOMBIE_TEAM && !data.dying && powers && (pressed & IN_RELOAD) && ("rAbility" in data.cfg)
        && (("RAbility_" + data.cfg.rAbility) in DungeonCartoon))
        DungeonCartoon["RAbility_" + data.cfg.rAbility](data)
    if (data.team != DC_HUMAN_TEAM || data.dying)
        return

    // no knife
    if (DungeonCartoon.KnifeCfg.blockHumans)
    {
        if (!("knifeLockAt" in data))
            data.knifeLockAt <- 0.0
        if (now >= data.knifeLockAt)
        {
            data.knifeLockAt = now + 0.25
            DungeonCartoon.SetWeaponsNextAttack(h, now + 0.6)
        }
    }

    // R: the firebomb
    local fb = DungeonCartoon.FirebombCfg
    if (fb.enabled && (pressed & fb.key))
    {
        if ("rAbility" in data.cfg)
        {
            if (data.cfg.rAbility == "holy_font")
                DungeonCartoon.HolyFont(data) // the Cleric's R (Heroes.nut)
            else if (("RAbility_" + data.cfg.rAbility) in DungeonCartoon)
                DungeonCartoon["RAbility_" + data.cfg.rAbility](data)   // (round 25: the Druid's Rejuvenation - unlockclasses.nut)
        }
        else
            DungeonCartoon.TryFirebomb(data, now)
    }

    // melee: the reach tick
    local rc = DungeonCartoon.ReachCfg
    if (rc.tick && DungeonCartoon.AttackCfgOf(data).attackType == "melee")
    {
        if (!("reachAt" in data))
        {
            data.reachAt <- 0.0
            data.inReach <- false
        }
        if (now >= data.reachAt)
        {
            data.reachAt = now + rc.every
            local inReach = now >= data.nextAttackTime && DungeonCartoon.EnemyInReach(h, data.cfg)
            if (inReach && !data.inReach)
                DungeonCartoon.SoundToPlayer(DungeonCartoon.EventSounds.reachTick, h, 0.5, RandomInt(95, 105))
            data.inReach = inReach
        }
    }
}

// Is an enemy (player, skeleton, boss) inside this class's melee swing right now?
function DungeonCartoon::EnemyInReach(h, cfg)
{
    local start  = h.GetCenter()
    local fwd    = QAngle(0, h.EyeAngles().y, 0).Forward()
    fwd = Vector(fwd.x, fwd.y, 0)
    local length = cfg.attackDistance + cfg.attackRadius
    local half   = cfg.attackHeight * 0.5
    local enemy  = DungeonCartoon.GetEnemyTeam(h.GetTeam())
    if (DungeonCartoon.SnapFresh())
    {
        // (round 49) this frame's snapshot - no search, no questions each
        local r2 = (length + 40.0) * (length + 40.0)
        foreach (d in DungeonCartoon.SnapTeam(enemy))
        {
            if (d.player == h || DungeonCartoon.SnapDist2(d, start) > r2)
                continue
            local c = Vector(d.sOrg.x, d.sOrg.y, d.sCz)
            if (DungeonCartoon.InMeleeBox(c - start, fwd, length, cfg.attackRadius, half) && DungeonCartoon.ClearShot(start, c))
                return true
        }
    }
    else for (local p = null; p = Entities.FindByClassnameWithin(p, "player", start, length + 40.0); )
        if (p != h && p.IsAlive() && p.GetTeam() == enemy && DungeonCartoon.InMeleeBox(p.GetCenter() - start, fwd, length, cfg.attackRadius, half)
            && DungeonCartoon.ClearShot(start, p.GetCenter()))
            return true
    if (enemy == DC_ZOMBIE_TEAM)
        foreach (idx, e in DungeonCartoon.Summons)
        {
            if (e.prop == null || !e.prop.IsValid())
                continue
            local pad = ("pad" in e) ? e.pad : 0.0
            local hp  = ("hpad" in e) ? e.hpad : 0.0
            local far = length + pad + hp + 120.0   // (round 46: far off - no need for its hit centre)
            if ((e.prop.GetOrigin() - start).LengthSqr() > far * far)
                continue
            if (DungeonCartoon.InMeleeBox(DungeonCartoon.SummonHitCenter(e) - start, fwd, length + pad, cfg.attackRadius + pad, half + hp))
                return true
        }
    return false
}

// The tip of a melee swing, marked for a moment (from SpawnAttackHitbox). (round 45 - the edict audit: one glow at the
// tip, was three across it - every swing of every melee class; none while the map is short of edicts - core.nut EdictsHigh)
function DungeonCartoon::ShowSwingReach(h, cfg)
{
    local rc = DungeonCartoon.ReachCfg
    if (!rc.arc || (("EdictsHigh" in DungeonCartoon) && DungeonCartoon.EdictsHigh))
        return
    local c   = h.GetCenter()
    local fwd = QAngle(0, h.EyeAngles().y, 0).Forward()
    fwd = Vector(fwd.x, fwd.y, 0)
    // (round 48 - the string pool: one mark per player, reused - was a new sprite every swing)
    local at  = c + fwd * (cfg.attackDistance + cfg.attackRadius)
    local key = "reach_" + h.entindex()
    local g = DungeonCartoon.ReusedEnt(key, "env_sprite", { origin = at, model = "sprites/light_glow02_add.vmt",
        rendermode = 5, rendercolor = rc.arcColor, renderamt = 150, scale = rc.arcScale, spawnflags = 1 })
    if (g == null)
        return
    DungeonCartoon.ReuseMove(g, at)
    g.AcceptInput("ShowSprite", "", null, null)
    local gen = DungeonCartoon.ReuseStamp(key)
    DungeonCartoon.Later(rc.arcTime, function() { DungeonCartoon.ReuseHide(key, gen) })
}

// =============================================================================
// The combo
// =============================================================================
// A left click was used (from TryAttack). boosted: a passive already made it
// hit harder (Steady Aim, Ambush) - a power hit on it only adds the shove.
function DungeonCartoon::ComboAttack(data, boosted = false)
{
    if (!("attackId" in data))
    {
        data.attackId      <- 0
        data.comboAttackId <- -1
        data.powerAttackId <- -1
        data.combo         <- 0
        data.comboLastHit  <- -100.0
        data.boostAttackId <- -1
    }
    data.attackId++
    data.boostAttackId = boosted ? data.attackId : -1
}

// One of this human's hits is landing (on a zombie, a skeleton or a boss).
// Returns [damage x, push x] - a power hit's, or 1s. Counts the combo.
function DungeonCartoon::ComboOnHit(attacker, victim)
{
    local cc = DungeonCartoon.ComboCfg
    local one = [1.0, 1.0]
    if (attacker == null || !attacker.IsValid() || attacker.GetTeam() != DC_HUMAN_TEAM)
        return one
    if (DungeonCartoon.NotALeftClick > 0)
        return one // (the firebomb's fire)
    local data = DungeonCartoon.RecordOf(attacker)
    if (data == null || !("attackId" in data))
        return one
    local now = Time()
    if (now - data.lastAttackAt > cc.counts)
        return one // not a left click's hit (a special, a passive...)
    local lp   = ("leftPush" in data) ? data.leftPush : 1.0 // (a tap shoves less, a full charge more)
    local plain = [1.0, lp]
    if (!cc.enabled)
        return plain
    local power = [(data.boostAttackId == data.attackId) ? 1.0 : cc.damage, cc.push * lp] // (no double boost)
    if (data.comboAttackId == data.attackId)
        return (data.powerAttackId == data.attackId) ? power : plain // (the same swing, another victim)

    data.comboAttackId = data.attackId
    if (now - data.comboLastHit > cc.window)
        data.combo = 0
    data.combo++
    data.comboLastHit = now
    if (cc.hitMarker) // (one of three sounds, on one of five notes, higher each hit of the combo)
        DungeonCartoon.SoundToPlayer(DungeonCartoon.EventSounds.hitMarker, attacker, 0.6,
            cc.notes[RandomInt(0, cc.notes.len() - 1)] + (data.combo - 1) * cc.climb)
    if (data.combo < cc.hits)
        return plain

    // POWER HIT
    data.combo = 0
    data.powerAttackId = data.attackId
    local at = (victim != null && victim.IsValid()) ? victim.GetCenter() : attacker.GetCenter()
    DungeonCartoon.Fx(at, cc.particle, 0.6)
    DungeonCartoon.ClassSound(DungeonCartoon.EventSounds.powerHit, null, at)
    DungeonCartoon.ChargeLine(attacker, "POWER HIT!", "255 200 60", 0.8) // (the attack line under the crosshair - not the centre, where boss messages go)
    local aidx_ = attacker.entindex()
    if (aidx_ in DungeonCartoon.HitNums)
        DungeonCartoon.HitNums[aidx_].powerAt = Time()   // (round 45: its number says so)
    else
        DungeonCartoon.HitNums[aidx_] <- { sum = 0.0, last = -10.0, sentAt = -10.0, dirty = false, power = false, powerAt = Time() }
    return power
}

// After a power hit on a zombie player: it staggers.
function DungeonCartoon::ComboStagger(victim)
{
    local cc = DungeonCartoon.ComboCfg
    if (victim != null && victim.IsValid() && victim.IsAlive() && victim.GetClassname() == "player")
        DungeonCartoon.ApplySlow(victim, cc.slow, cc.slowTime)
}

// =============================================================================
// The firebomb (R)
// =============================================================================
// How many a class carries.
function DungeonCartoon::FirebombMaxOf(cfg)
{
    return ("firebombs" in cfg) ? cfg.firebombs : DungeonCartoon.FirebombCfg.carry
}

function DungeonCartoon::FirebombMax(data)
{
    return DungeonCartoon.FirebombMaxOf(data.cfg)
}

// Carried firebombs: full to start with; one comes back every `cooldown`
// after one's thrown (data.firebombAt: when the next one's back).
function DungeonCartoon::FirebombTick(data, now)
{
    local fb  = DungeonCartoon.FirebombCfg
    local max = DungeonCartoon.FirebombMax(data)
    if (!("fbCharges" in data))
        data.fbCharges <- max
    if (!("firebombAt" in data))
        data.firebombAt <- 0.0
    if (data.fbCharges > max)
        data.fbCharges = max
    if (!DungeonCartoon.FirebombRefills())
        return
    while (data.fbCharges < max && now >= data.firebombAt)
    {
        data.fbCharges++
        data.firebombAt = (data.fbCharges < max) ? ((data.firebombAt > 0.0 ? data.firebombAt : now) + fb.cooldown) : 0.0
    }
}

// Do thrown firebombs come back (after `cooldown`)? Only in the Marathon (round 14 - the user: a run is four stages
// long with the same people) - or with FirebombCfg.refill.
function DungeonCartoon::FirebombRefills()
{
    return DungeonCartoon.FirebombCfg.refill || (("MarathonOn" in DungeonCartoon) && DungeonCartoon.MarathonOn())
}

// One more (a Hoarder's Spare Firebomb) - false if they can't carry it.
function DungeonCartoon::FirebombGive(data)
{
    DungeonCartoon.FirebombTick(data, Time())
    if (data.fbCharges >= DungeonCartoon.FirebombMax(data))
        return false
    data.fbCharges++
    if (data.fbCharges >= DungeonCartoon.FirebombMax(data))
        data.firebombAt = 0.0
    return true
}

function DungeonCartoon::TryFirebomb(data, now)
{
    local fb = DungeonCartoon.FirebombCfg
    local h  = data.player
    local max = DungeonCartoon.FirebombMax(data)
    DungeonCartoon.FirebombTick(data, now)
    if (data.fbCharges <= 0)
    {
        if (DungeonCartoon.FirebombRefills() && max > 0)
            DungeonCartoon.CenterMsg(h, format("Firebomb: %ds", (data.firebombAt - now + 0.99).tointeger()), 1.0)
        else
            DungeonCartoon.CenterMsg(h, "No firebombs left", 1.0)
        return
    }
    if (DungeonCartoon.FirebombBlocked(data))
        return   // (2026-10-20: in the Tavern - not used up, no cooldown started; FirebombBlocked said why)
    if (data.fbCharges >= max)
        data.firebombAt = now + fb.cooldown // (the first one gone: it starts coming back)
    data.fbCharges--
    data.firebombReady <- true
    if (max > 1)
        DungeonCartoon.CenterMsg(h, "Firebombs: " + data.fbCharges + "/" + max, 1.2)
    DungeonCartoon.ForceAnimation(h, "throw")
    DungeonCartoon.ClassSound(fb.sounds.toss, h)
    DungeonCartoon.ThrowFirebomb(h)
}

// (2026-10-20 - the user: "prevent people from throwing their R in spawn ... they dont really know that its a 1 use only")
// True - and it tells them why (fixed words: the centre line, the chat at most every 6 s) - while their firebomb can't
// be thrown: it doesn't come back (FirebombRefills - a marathon's does: left alone) and they're in the Tavern - the lobby
// (or the Stage 5 invasion film), a marathon's break, the Warmup, or standing in its safe zones (the Tavern, the Hall of
// Heroes). The other R abilities (Holy Font, Rejuvenation, Sparkle Burst, the Clown's bomb...) are on cooldowns: never.
function DungeonCartoon::FirebombBlocked(data, pos = null, quiet = false)
{
    local fb = DungeonCartoon.FirebombCfg
    if (!("tavernBlock" in fb) || !fb.tavernBlock || DungeonCartoon.FirebombRefills())
        return false
    local j = DungeonCartoon.Journey
    local inTavern = (j != null) && (j.phase == "lobby" || j.phase == "invasion" || j.phase == "break" || (("warmAt" in j) && j.warmAt >= 0.0))
    if (!inTavern)
        inTavern = DungeonCartoon.InTavernFast(data.player, pos)
    if (!inTavern || quiet)
        return inTavern
    local h = data.player
    DungeonCartoon.CenterMsg(h, "Single-use ability - you can't use it in the Tavern.\nIt works once you're out on the road.", 2.5)
    local now = Time()
    if (!("fbBlockChatAt" in data))
        data.fbBlockChatAt <- -100.0
    if (now >= data.fbBlockChatAt)
    {
        data.fbBlockChatAt = now + 6.0
        DungeonCartoon.Print(h, DC_PRINT_CHAT, "\x07FFAA44Single-use ability - you can't use it in the Tavern. \x07FFFFFFIt works once you're out on the road.")
    }
    return true
}

// (round 48 - the string pool) a thrown firebomb's flask and its glow: one of the thrower's three pairs for the round,
// moved to the throw and shown (any of theirs still in the air is skipped). [flask, glow, its key - null: a one-off]
function DungeonCartoon::FirebombFlask(h, eye, at, blue)
{
    local fb   = DungeonCartoon.FirebombCfg
    local col  = blue ? DungeonCartoon.AchCfg.blue : fb.tint
    local gcol = blue ? DungeonCartoon.AchCfg.blue : "255 150 50"
    local now  = Time()
    for (local k = 0; k < 3; k++)
    {
        local key = "fb_" + h.entindex() + "_" + k
        if ((key in DungeonCartoon.ReusedBusy) && DungeonCartoon.ReusedBusy[key] > now)
            continue
        local flask = DungeonCartoon.ReusedEnt(key, "prop_dynamic_override", { origin = at, model = fb.model, solid = 0, disableshadows = 1, rendercolor = col })
        local glow  = DungeonCartoon.ReusedEnt(key + "g", "env_sprite", { origin = eye, model = "sprites/light_glow02_add.vmt", rendermode = 5, rendercolor = gcol,
            renderamt = 220, scale = 0.3, spawnflags = 1 })
        if (flask == null || glow == null)
            break
        DungeonCartoon.ReusedBusy[key] <- now + fb.maxTime + 1.0   // (free again at its burst - or after this, whatever became of it)
        glow.AcceptInput("ClearParent", "", null, null)
        DungeonCartoon.ReuseMove(flask, at)
        DungeonCartoon.ReuseMove(glow, eye)
        flask.AcceptInput("Color", col, null, null)
        glow.AcceptInput("Color", gcol, null, null)
        flask.AcceptInput("TurnOn", "", null, null)
        glow.AcceptInput("ShowSprite", "", null, null)
        glow.AcceptInput("SetParent", "!activator", flask, null)
        return [flask, glow, key]
    }
    local flask = SpawnEntityFromTable("prop_dynamic_override", { origin = at, model = fb.model, solid = 0, disableshadows = 1, rendercolor = col })
    local glow = SpawnEntityFromTable("env_sprite", { origin = eye, model = "sprites/light_glow02_add.vmt", rendermode = 5, rendercolor = gcol,
        renderamt = 220, scale = 0.3, spawnflags = 1 })
    if (glow != null && flask != null)
        glow.AcceptInput("SetParent", "!activator", flask, null)
    return [flask, glow, null]
}

// its burst: a pair of the thrower's hidden till their next throw (a one-off goes)
function DungeonCartoon::FirebombFlaskDone(flask, glow, key)
{
    if (key == null)
    {
        if (glow != null && glow.IsValid())
            glow.Kill()
        if (flask != null && flask.IsValid())
            flask.Kill()
        return
    }
    if (glow != null && glow.IsValid())
        glow.AcceptInput("HideSprite", "", null, null)
    if (flask != null && flask.IsValid())
        flask.AcceptInput("TurnOff", "", null, null)
    if (key in DungeonCartoon.ReusedBusy)
        delete DungeonCartoon.ReusedBusy[key]
}

function DungeonCartoon::ThrowFirebomb(h)
{
    DungeonCartoon.MarkSeen(h, "firebomb") // (they found it - no tip needed)
    local fb  = DungeonCartoon.FirebombCfg
    local eye = h.EyePosition()
    local dir = DungeonCartoon.GetAimDirection(h)
    dir.Norm()
    local vel = dir * fb.speed + Vector(0, 0, fb.up)
    local blue = ("AchBlueFire" in DungeonCartoon) && DungeonCartoon.AchBlueFire(h)   // (Pyromaniac's flask - achievements.nut)
    local fl = DungeonCartoon.FirebombFlask(h, eye, eye + dir * 24.0, blue)
    DungeonCartoon.RunOverTime(eye, fb.maxTime + 0.2, { owner = h, team = h.GetTeam(), pos = eye + dir * 24.0, vel = vel, flask = fl[0], glow = fl[1], slot = fl[2], last = Time() }, function(v) {
        local fb  = DungeonCartoon.FirebombCfg
        local now = Time()
        local dt  = now - v.last
        v.last = now
        v.vel = v.vel - Vector(0, 0, fb.gravity * dt)
        local next = v.pos + v.vel * dt
        local f = DC_TraceLine(v.pos, next, v.owner.IsValid() ? v.owner : null)
        local at = v.pos + (next - v.pos) * f
        local burst = f < 1.0 || now - v.started >= fb.maxTime
        // straight into a zombie: bursts on it
        if (!burst)
            foreach (p in DungeonCartoon.EnemiesNear(v.owner, at, 40.0, 60.0))
                burst = true
        if (!burst && DungeonCartoon.Breakables.len() > 0 && DungeonCartoon.BreakHitSegment(v.pos, at, 20.0, 0.0, null) != null)
            burst = true
        // ...or on a skeleton / a boss it flies into (they aren't solid)
        if (!burst)
            foreach (idx, e in DungeonCartoon.Summons)
            {
                if (e.prop == null || !e.prop.IsValid())
                    continue
                local o = DungeonCartoon.SummonHitCenter(e) - at
                local pad = ("pad" in e) ? e.pad : 16.0
                local hp  = ("hpad" in e) ? e.hpad : 36.0
                if (o.x * o.x + o.y * o.y <= (pad + 24.0) * (pad + 24.0) && fabs(o.z) <= hp + 24.0)
                {
                    burst = true
                    break
                }
            }
        v.pos = at
        if (v.flask != null && v.flask.IsValid())
            v.flask.SetAbsOrigin(at)
        if (!burst)
            return true
        DungeonCartoon.FirebombFlaskDone(v.flask, v.glow, v.slot)
        if (v.owner.IsValid() && v.owner.GetTeam() == v.team)
            DungeonCartoon.FirebombBurst(v.owner, at)
        return false
    })
}

function DungeonCartoon::FirebombBurst(h, at)
{
    local fb = DungeonCartoon.FirebombCfg
    local gz = DungeonCartoon.SummonGroundZ(null, at.x, at.y, at.z + 20.0, 400.0)
    local spot = Vector(at.x, at.y, (gz != null) ? gz : at.z)
    DungeonCartoon.ClassSound(fb.sounds.burst, null, spot, h)   // (round 47: atksnd - the thrower's)
    DungeonCartoon.ClassSound(fb.sounds.fire, null, spot, h)
    // (Pyromaniac's: a blue flame - the same fire - achievements.nut)
    local blue = ("AchBlueFire" in DungeonCartoon) && DungeonCartoon.AchBlueFire(h)
    local flame = blue ? "frostbolt" : "fireball"
    DungeonCartoon.Fx(spot + Vector(0, 0, 20), blue ? "frostbolt_impact" : "fireball_impact", 1.0)
    // the fire on the ground: a few small flames inside its ring - (2026-10-14 - the user: "grenades from humans during boss
    // fight") in a boss fight one flame for a moment (it burns the same - only less to see over the boss's warnings)
    local qf = DungeonCartoon.QuietFx(fb.patch - 0.3, fb.patch)
    DungeonCartoon.FxTimed(spot + Vector(0, 0, 16), flame, qf[0], qf[1])
    for (local i = 0; i < ((qf[1] < fb.patch) ? 0 : 4); i++)
    {
        local a = i * 1.5707963 + 0.5
        DungeonCartoon.FxTimed(spot + Vector(cos(a) * fb.radius * 0.5, sin(a) * fb.radius * 0.5, 12), flame, fb.patch - 0.3, fb.patch)
    }
    DungeonCartoon.BossRing(spot, fb.radius, fb.patch, blue ? DungeonCartoon.AchCfg.blue : "255 120 30", 10, DungeonCartoon.AoeSide(h))
    // the burst itself: zombies, skeletons, bosses, breakables
    local center = spot + Vector(0, 0, 36)
    local caught = 0
    foreach (e in DungeonCartoon.EnemiesNear(h, center, fb.radius, 80.0))
    {
        DungeonCartoon.FirebombBurn(h, e, fb.damage)
        if (e.IsValid() && e.GetClassname() == "player" && e.GetTeam() == DC_ZOMBIE_TEAM)
            caught++
    }
    if (caught > 0 && ("AchAdd" in DungeonCartoon))
        DungeonCartoon.AchAdd(h, "fire", caught)   // (Pyromaniac - achievements.nut)
    DungeonCartoon.FirebombNpcs(h, center, fb.npcDamage)
    // ...and it keeps burning
    DungeonCartoon.RunOverTime(spot, fb.patch, { owner = h, team = h.GetTeam(), center = center, next = Time() + fb.tick }, function(v) {
        local fb = DungeonCartoon.FirebombCfg
        if (Time() < v.next)
            return true
        v.next = Time() + fb.tick
        if (!v.owner.IsValid() || v.owner.GetTeam() != v.team)
            return false
        foreach (e in DungeonCartoon.EnemiesNear(v.owner, v.center, fb.radius, 80.0))
            DungeonCartoon.FirebombBurn(v.owner, e, fb.tickDamage)
        DungeonCartoon.FirebombNpcs(v.owner, v.center, fb.npcTickDamage)
        return true
    })
}

// The fire on skeletons, bosses and breakable props in it.
function DungeonCartoon::FirebombNpcs(h, center, damage)
{
    local fb = DungeonCartoon.FirebombCfg
    DungeonCartoon.NotALeftClick++ // (fire isn't a swing - the combo leaves it alone)
    try
    {
        foreach (idx, e in DungeonCartoon.Summons)
        {
            if (e.prop == null || !e.prop.IsValid())
                continue
            local pad = ("pad" in e) ? e.pad : 0.0
            local hp  = ("hpad" in e) ? e.hpad : 0.0
            local d = DungeonCartoon.SummonHitCenter(e) - center
            if (d.x * d.x + d.y * d.y <= (fb.radius + pad) * (fb.radius + pad) && fabs(d.z) <= 80.0 + hp)
            {
                DungeonCartoon.DamageSummon(e.prop, damage, h)
                DungeonCartoon.Fx(DungeonCartoon.SummonHitCenter(e), "fireball_impact", 0.4) // (it burns)
            }
        }
        if (DungeonCartoon.Breakables.len() > 0)
            DungeonCartoon.BreakHitRadius(center, fb.radius, 80.0, damage, h)
    }
    catch (err)
    {
        DungeonCartoon.NotALeftClick--
        throw err
    }
    DungeonCartoon.NotALeftClick--
}

function DungeonCartoon::FirebombBurn(h, z, damage)
{
    local fb = DungeonCartoon.FirebombCfg
    if (damage > 0.0)
    {
        DungeonCartoon.NotALeftClick++
        DungeonCartoon.DamageIfEnemy(z, damage, h)
        DungeonCartoon.NotALeftClick--
    }
    if (!z.IsAlive())
        return
    DungeonCartoon.ApplySlow(z, fb.slow, fb.slowTime)
    EntFireByHandle(z, "IgniteLifeTime", fb.burn.tostring(), 0.0, null, null)
}

// "Firebomb is ready!" once its cooldown runs out (from the per-player think).
function DungeonCartoon::CheckFirebombReady(data, now)
{
    if (!("firebombReady" in data) || !data.firebombReady)
        return
    local had = data.fbCharges
    DungeonCartoon.FirebombTick(data, now)
    if (data.fbCharges <= had)
        return
    local max = DungeonCartoon.FirebombMax(data)
    if (data.fbCharges >= max)
        data.firebombReady = false
    if (data.team == DC_HUMAN_TEAM)
        ClientPrint(data.player, DC_PRINT_CHAT, "\x0766FF66Firebomb is ready! \x07AAAAAA(R" + ((max > 1) ? " - " + data.fbCharges + "/" + max : "") + ")")
}

// =============================================================================
// Team health (healers)
// =============================================================================
function DungeonCartoon::IsHealer(cfg)
{
    return ("healBolt" in cfg) || (("attackType" in cfg) && cfg.attackType == "heal") || ("blessings" in cfg)
}

function DungeonCartoon::TeamHealthLine(data)
{
    local tc = DungeonCartoon.TeamHudCfg
    local h  = data.player
    local me = h.GetOrigin()
    local list = []
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", me, tc.range); )
    {
        if (p == h || !p.IsAlive() || p.GetTeam() != h.GetTeam())
            continue
        local d = DungeonCartoon.RecordOf(p)
        if (d != null && d.dying)
            continue
        local mx = (d != null) ? DungeonCartoon.MaxHealthOf(d) : 100.0
        local frac = p.GetHealth() / mx
        if (frac < 0.999)
            list.append([frac, p, mx])
    }
    list.sort(function(a, b) { return (a[0] < b[0]) ? -1 : ((a[0] > b[0]) ? 1 : 0) })
    local line = "HURT ALLIES:"
    if (list.len() == 0)
        line += " none - everyone's at full health"
    foreach (i, e in list)
    {
        if (i >= tc.show)
            break
        local nm = DungeonCartoon.PlayerName(e[1])
        if (nm.len() > 12)
            nm = nm.slice(0, 12)
        line += "  " + nm + " " + (e[0] * 100.0 + 0.5).tointeger() + "%"
    }
    // the one they're aiming at
    local aim = DungeonCartoon.FindAimTarget(h, ("attackRange" in data.cfg) ? data.cfg.attackRange : 1200.0, true)
    if (aim != null && aim.GetClassname() == "player")
    {
        local d = DungeonCartoon.RecordOf(aim)
        local mx = (d != null) ? DungeonCartoon.MaxHealthOf(d) : 100.0
        line = "AIMING AT: " + DungeonCartoon.PlayerName(aim) + " " + aim.GetHealth() + "/" + mx.tointeger() + "\n" + line
    }
    return line
}

// ------------------------------------------------------------ knife hits (2026-10-16)
// (the user: "tanks ... tank 3 - 4 zombie knife hits while healers maybe its an insta hit kill and then dps 2 hits",
// "tanks can also be healed from the damage they recieve by the zombies" - ze_vermintide's HeroKnifeDamage way) a zombie
// player's hit on a human costs 1/hits of their max health instead of infecting; the hit that would take them to 0 goes
// through as the knife hit it is - it infects (the server's immunity_mode kill). Health is the buffer, so every heal
// gives hits back, and boss / creature damage takes them away. hits: by the class's role tag (Classes.nut), a class
// of its own in perClass (a Druid's forms: their own); 1 = the first hit infects, as before.
// (the map's own - !dc knives reset; !dc knives changes the live one, kept for the map)
function DungeonCartoon::KnifeWoundDefault()
{
    return {
        on       = true
        hits     = { Tank = 16, DPS = 8, Ranged = 2, Support = 6, Healer = 3 }   // (2026-12-21 - the user: "Healers cant be 1 shot should be like 3 hits from a zm" - was 1)
          // (2026-10-18 - the user: "New KNIFE values - DPS 8, Tank 16, Support 6" - were 4 / 2 / 2)
        other    = 2      // a class without a role tag
        perClass = { human_druid_bear = 16 }   // (bear form: a Tank's)
        grace    = 0.5    // s after a hit that cost health: no zombie hit lands (a crowd's swings in one moment cost one hit)
    }
}
if (!("KnifeWoundCfg" in DungeonCartoon))
    DungeonCartoon.KnifeWoundCfg <- DungeonCartoon.KnifeWoundDefault()

// how many zombie hits turn this human (from full health)
function DungeonCartoon::KnifeHitsOf(data)
{
    local c = DungeonCartoon.KnifeWoundCfg
    local role = ("role" in data) ? data.role : null
    if (role != null && (role in c.perClass))
        return c.perClass[role]
    local tag = (role != null) ? DungeonCartoon.ClassRoleTag(role) : null
    if (tag == null && role != null && ("RoleFamily" in DungeonCartoon))
        tag = DungeonCartoon.ClassRoleTag(DungeonCartoon.RoleFamily(role))
    return (tag != null && (tag in c.hits)) ? c.hits[tag] : c.other
}

// (the damage hook - MapManager.nut) a zombie player's hit on a human: true - it cost health instead (the hit itself
// cancelled whole, the way a bubble cancels one: zero damage, no attacker, so Zombie Reloaded never sees it; the health
// is taken a moment later with no attacker - ze_vermintide's KnifeHitAsDamage)
function DungeonCartoon::KnifeWoundDamage(dt)
{
    local c = DungeonCartoon.KnifeWoundCfg
    if (!c.on || dt.damage <= 0)
        return false
    local v = ("const_entity" in dt) ? dt.const_entity : null
    local a = ("attacker" in dt) ? dt.attacker : null
    if (v == null || a == null || v == a || !v.IsValid() || !a.IsValid() || !v.IsPlayer() || !a.IsPlayer()
        || v.GetTeam() != DC_HUMAN_TEAM || a.GetTeam() != DC_ZOMBIE_TEAM)
        return false
    local d = DungeonCartoon.RecordOf(v)
    if (d == null || d.dying || ("standIn" in d))
        return false
    local now = Time()
    if ("AchRound" in DungeonCartoon)
        DungeonCartoon.AchRound.wounded[v.entindex()] <- true   // (b1: Ghost Protocol - a zombie hit this round)
    local graced = ("woundGrace" in d) && now < d.woundGrace
    local cost = 0.0
    if (!graced)
    {
        local hits = DungeonCartoon.KnifeHitsOf(d)
        if (hits <= 1)
            return false
        cost = ceil((DungeonCartoon.MaxHealthOf(d) - DungeonCartoon.MealBonus(d)) / hits.tofloat())   // (2026-10-30: the meal's 25 is hits to spare)
        local hp = v.GetHealth()
        if (hp <= cost)
            return false   // the last one: it infects
        d.woundGrace <- now + c.grace
        if ("AchAdd" in DungeonCartoon)
            DungeonCartoon.AchAdd(v, "wounds")   // (b1: Blood Bank - a zombie hit lived through)
        local left = ceil((hp - cost) / cost).tointeger()
        DungeonCartoon.CenterMsg(v, (left == 1) ? "WOUNDED! One more hit and you turn - get healed!"
            : format("WOUNDED! %d more hits and you turn", left), 1.5)
        DungeonCartoon.CenterMsg(a, (left == 1) ? "Wounded - one more hit turns them!" : format("Wounded - %d more hits to turn them", left), 1.0)
    }
    dt.damage = 0
    dt.attacker = null
    dt.early_out <- true
    if (cost > 0.0)
    {
        local victim = v, amount = cost
        DungeonCartoon.Later(0.0, function()
        {
            if (!victim.IsValid() || !victim.IsAlive() || victim.GetTeam() != DC_HUMAN_TEAM)
                return
            local take = victim.GetHealth() - 1
            if (amount < take)
                take = amount
            if (take > 0)
                DungeonCartoon.ZombieHurt(victim, take)   // (no attacker: never an infection - the flinch and the hurt sound)
        })
    }
    return true
}

// ------------------------------------------------------------ precache
PrecacheModel(DungeonCartoon.FirebombCfg.model)
foreach (k, v in DungeonCartoon.FirebombCfg.sounds)
    DungeonCartoon.PrecacheSoundEntry(v)
foreach (fx in ["fireball", "fireball_impact"])
    PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = fx })
