// =============================================================================
// Breakables.nut - props the players can break. Included by MapManager.nut.
//
// HAMMER: a prop_dynamic whose name starts with dc_break_ can be broken by the
// players' attacks - their class attacks and specials, and their knives. The
// rest of the name says WHO can break it and what it's called:
//
//     dc_break_<who>[_locked]_<its name>
//
//   <who>     humans    only humans can break it
//             zombies   only zombies can break it
//             all       both teams can
//   _locked   (optional) nobody can break it until it's unlocked (see below)
//   <its name> shown on its health bar, "_" = a space: wooden_barricade ->
//             "Wooden Barricade". Words in it also pick its sounds: wood / crate /
//             barricade / plank / door... = wood; rock / stone / rubble / cave /
//             wall... = stone; metal / iron / gate / bars... = metal; ice /
//             crystal / glass = ice (BreakCfg.words).
//
//   e.g.  dc_break_humans_wooden_barricade
//         dc_break_zombies_rotten_door
//         dc_break_all_locked_cave_rubble   (can't be broken until unlocked)
//
//   Its HEALTH is worked out from the players who are there to break it, the
//   moment it becomes breakable (it's unlocked) - or on its first hit, if it
//   was never locked - so whoever died on the way doesn't count:
//       what ONE of them (an average one) deals in BreakCfg.soloTime seconds
//       with their class's left click (a class deals ~14-20 a second)
//       x (how many of them) ^ BreakCfg.crowd  (4 players: 2x, 16: 4x - they
//         can't all reach it at once, so it doesn't grow as fast as they do)
//       x its TOUGHNESS: the prop's Health keyvalue in Hammer, in percent -
//         100 (or 0 / not set) = normal, 50 = half as long, 300 = three times
//   Only players within BreakCfg.scaleRange of it count (nobody that close:
//   everyone alive who can break it). So one human alone needs ~soloTime
//   seconds, and a full server a few seconds too.
//   (BreakCfg.scaleBy = "players": the old way - Health in Hammer is its health
//   against one player, + BreakCfg.perPlayer for every other one.)
//   It needs collisions (Solid: VPhysics or bounding box) so knives hit it.
//
// WHEN IT BREAKS the prop gets the Break input: its OnBreak output fires (use
// that in Hammer - open a door, trigger a relay...) and it breaks into gibs if
// its model has any, otherwise it just disappears.
//
// CONTROLLING ONE FROM HAMMER - RunScriptCode on the prop itself:
//     BreakUnlock()              it can be broken now (say it in chat)
//     BreakLock()                nobody can break it
//     BreakSetTeam("humans")     "humans" / "zombies" / "all"
//     BreakSetHealth(200)        fresh health: its toughness in percent, like Hammer's (200 = twice as long)
//     BreakNow()                 break it right away
// e.g. a boss dies -> dc_boss_dead relay -> OnTrigger -> dc_break_humans_locked_cave_exit
//      -> RunScriptCode -> BreakUnlock()
// Or by name from anywhere (RunScriptCode on mapmanager); a * at the end
// matches every name starting with what's before it:
//     DC_BreakUnlock("dc_break_humans_locked_cave*")   DC_BreakLock(name)
//     DC_BreakSetTeam(name, "all")   DC_BreakSetHealth(name, 200)   DC_BreakNow(name)
//
// While one is being hit, everyone near it (and whoever hit it) sees its
// health bar at the top of the screen, like a boss's.
// =============================================================================

DungeonCartoon.BreakCfg <- {
    enabled        = true
    prefix         = "dc_break_"
    classes        = ["prop_dynamic", "prop_dynamic_override"]
    scaleBy        = "damage" // "damage": from what the players there deal (see the header) / "players": Health in Hammer + perPlayer
    soloTime       = 2.0      // "damage": seconds one average player needs, alone (round 48 - the user: rubble / barricades too much hp: was 3)
    crowd          = 0.4      // "damage": n players -> x n ^ this (round 48: was 0.5 - 48 players x6.9 -> x4.7)
    scaleRange     = 2500.0   // "damage": the players this close to it count
    minDps         = 6.0      // "damage": (nobody counts for less than this a second...
    fallbackDps    = 15.0     //            ...and someone without a class for this)
    minHealth      = 20.0     // "damage": never less than this
    defaultHealth  = 800.0    // "players": a prop with Health 0 in Hammer
    perPlayer      = 0.2      // "players": x its health more for every other player who can break it (when it's first hit)...
    maxScale       = 8.0      // ...up to this x (both ways)
    knife          = 1.0      // knives / grenades (the engine's damage) x this
    abilities      = 1.0      // class attacks and specials x this (the weaker classes' bonus counts too)
    hudRange       = 700.0    // players this close see its health bar...
    hudTime        = 3.0      // ...for this long after it was last hit
    warnEvery      = 2.0      // "only humans can break this" at most this often per player
    announceUnlock = true     // "The Cave Rubble can be broken now!" when it's unlocked
    announceBreak  = true     // "The Wooden Barricade was destroyed!"
    engineHealth   = 1000000  // (the prop's own health is kept huge so the engine never breaks it itself)
    defaultMaterial = "wood"
    words = {
        wood  = ["wood", "crate", "barricade", "plank", "board", "door", "fence", "barrel", "box", "log", "debris"]
        stone = ["rock", "stone", "rubble", "cave", "wall", "boulder", "brick", "pillar", "statue", "rocks"]
        metal = ["metal", "iron", "gate", "bars", "cage", "grate", "steel", "chain", "pipe"]
        ice   = ["ice", "crystal", "frozen", "glass", "frost"]
    }
    materials = {
        wood  = { hit = DC_Sfx("wood_hit", 3), crack = DC_Sfx("wood_crack", 2), breaks = DC_Sfx("wood_break", 2),
                  hitFx = "sword_impact", breakFx = "shockwave_b", dust = "dc_dust_puff" }
        stone = { hit = DC_Sfx("stone_hit", 2), crack = DC_Sfx("stone_crack"), breaks = [DC_Sfx("stone_break"), DC_Sfx("ground_slam_1")],
                  hitFx = "sword_impact", breakFx = "shockwave", dust = "dc_dust_puff" }
        metal = { hit = DC_Sfx("metal_hit", 2), crack = DC_Sfx("metal_crack"), breaks = DC_Sfx("metal_break"),
                  hitFx = "sword_impact", breakFx = "shockwave_b", dust = null }
        ice   = { hit = DC_Sfx("glass_hit", 2), crack = DC_Sfx("glass_crack"), breaks = DC_Sfx("glass_break", 2),
                  hitFx = "frostbolt_impact", breakFx = "frostbolt_impact", dust = null }
    }
}

DC_EveryRound(function() { DungeonCartoon.Breakables    <- {} }) // entindex -> its record (this round's, unbroken)
DC_EveryRound(function() { DungeonCartoon.BreakLastHit  <- -100.0 }) // when any of them was last hit (the health bar HUD)

::DC_BreakUnlock    <- function(name) { DungeonCartoon.BreakEach(name, function(r) { DungeonCartoon.BreakSetLocked(r, false) }) }
::DC_BreakLock      <- function(name) { DungeonCartoon.BreakEach(name, function(r) { DungeonCartoon.BreakSetLocked(r, true) }) }
::DC_BreakSetTeam   <- function(name, team) { DungeonCartoon.BreakEach(name, function(r) { DungeonCartoon.BreakSetTeam(r, team) }) }
::DC_BreakSetHealth <- function(name, hp) { DungeonCartoon.BreakEach(name, function(r) { DungeonCartoon.BreakSetHealth(r, hp) }) }
::DC_BreakNow       <- function(name) { DungeonCartoon.BreakEach(name, function(r) { DungeonCartoon.BreakableBreak(r, null) }) }

// -----------------------------------------------------------------------
// Finding them (every round - the map re-creates its props)
// -----------------------------------------------------------------------
function DungeonCartoon::SetupBreakables()
{
    local bc = DungeonCartoon.BreakCfg
    local keep = {}
    foreach (cn in bc.classes)
    {
        for (local h = null; h = Entities.FindByClassname(h, cn); )
        {
            local name = h.GetName()
            if (name.find(bc.prefix) != 0)
                continue
            h.ValidateScriptScope()
            local sc = h.GetScriptScope()
            local rec = ("dcBreak" in sc) ? sc.dcBreak : DungeonCartoon.BreakableFrom(h, sc)
            if (rec == null || rec.broken)
                continue
            keep[h.entindex()] <- rec
        }
    }
    DungeonCartoon.Breakables = keep
    return keep.len()
}

// A new record from a freshly found prop (and it's wired up).
function DungeonCartoon::BreakableFrom(h, sc)
{
    local bc   = DungeonCartoon.BreakCfg
    local rest = h.GetName().slice(bc.prefix.len())
    local parts = split(rest, "_")
    local team = "all"
    local i = 0
    if (parts.len() > 0)
    {
        local t = DungeonCartoon.BreakTeamWord(parts[0])
        if (t != null)
        {
            team = t
            i = 1
        }
        else
            printl("[DC] breakable '" + h.GetName() + "': no humans_/zombies_/all_ after " + bc.prefix + " - both teams can break it")
    }
    local locked = false
    if (i < parts.len() && parts[i].tolower() == "locked")
    {
        locked = true
        i++
    }
    local words = []
    for (local k = i; k < parts.len(); k++)
        if (parts[k] != "")
            words.append(parts[k])
    local label = ""
    foreach (w in words)
    {
        local num = true   // (round 45: a number in the name - a room id, dc_break_humans_rubble_wall_123 - isn't shown)
        foreach (ch in w)
            if (ch < '0' || ch > '9')
                num = false
        if (!num)
            label += ((label == "") ? "" : " ") + w.slice(0, 1).toupper() + w.slice(1).tolower()
    }
    if (label == "")
        label = "Barricade"

    local hp0 = h.GetHealth().tofloat()
    local set = hp0 > 1.0 && hp0 < bc.engineHealth * 0.5 // (a Health was set in Hammer)
    local tough = 1.0
    if (bc.scaleBy == "damage")
    {
        tough = set ? hp0 / 100.0 : 1.0
        hp0 = bc.soloTime * bc.fallbackDps * tough // (until it's worked out for the players there - BreakScale)
    }
    else if (!set)
        hp0 = bc.defaultHealth

    local rec = {
        h = h, name = h.GetName(), label = label, team = team, locked = locked, tough = tough,
        hpBase = hp0, hp = hp0, maxHp = hp0, scaled = false, broken = false,
        material = DungeonCartoon.BreakMaterial(words), lastHitAt = -100.0, hitBy = {}, warnAt = {},
        fxAt = 0.0, soundAt = 0.0, crackAt = 1.0, mn = null, mx = null, at = null
    }
    DungeonCartoon.BreakBounds(rec)

    // The engine never breaks it (huge health), but its own damage (knives,
    // grenades) still arrives - OnTakeDamage says who, the health drop how much.
    NetProps.SetPropInt(h, "m_takedamage", 2) // DAMAGE_YES
    h.SetHealth(bc.engineHealth)
    sc.dcBreak <- rec
    sc.DC_BreakHurt    <- function() { DungeonCartoon.BreakEngineHurt(self, activator) }
    sc.BreakUnlock     <- function() { DungeonCartoon.BreakSetLocked(self.GetScriptScope().dcBreak, false) }
    sc.BreakLock       <- function() { DungeonCartoon.BreakSetLocked(self.GetScriptScope().dcBreak, true) }
    sc.BreakSetTeam    <- function(t) { DungeonCartoon.BreakSetTeam(self.GetScriptScope().dcBreak, t) }
    sc.BreakSetHealth  <- function(hp) { DungeonCartoon.BreakSetHealth(self.GetScriptScope().dcBreak, hp) }
    sc.BreakNow        <- function() { DungeonCartoon.BreakableBreak(self.GetScriptScope().dcBreak, null) }
    EntityOutputs.AddOutput(h, "OnTakeDamage", "!self", "CallScriptFunction", "DC_BreakHurt", 0.0, -1)
    return rec
}

function DungeonCartoon::BreakTeamWord(w)
{
    w = w.tolower()
    if (w == "humans" || w == "human" || w == "h" || w == "ct")
        return "humans"
    if (w == "zombies" || w == "zombie" || w == "z" || w == "t")
        return "zombies"
    if (w == "all" || w == "both" || w == "any" || w == "b")
        return "all"
    return null
}

function DungeonCartoon::BreakMaterial(words)
{
    local bc = DungeonCartoon.BreakCfg
    foreach (w in words)
    {
        local lw = w.tolower()
        foreach (mat, list in bc.words)
            foreach (k in list)
                if (lw == k)
                    return mat
    }
    return bc.defaultMaterial
}

// Its box in the world (its model's box, turned the way it's turned).
function DungeonCartoon::BreakBounds(rec)
{
    local h = rec.h
    local o = h.GetOrigin()
    rec.at = o
    local lo = null, hi = null
    try
    {
        lo = h.GetBoundingMins()
        hi = h.GetBoundingMaxs()
    }
    catch (e) {}
    if (lo == null || hi == null || (hi - lo).LengthSqr() < 1.0)
    {
        try
        {
            lo = NetProps.GetPropVector(h, "m_Collision.m_vecMins")
            hi = NetProps.GetPropVector(h, "m_Collision.m_vecMaxs")
        }
        catch (e) {}
    }
    if (lo == null || hi == null || (hi - lo).LengthSqr() < 1.0)
    {
        printl("[DC] breakable '" + rec.name + "': couldn't read its size - hits count within a 64 unit box around its origin")
        lo = Vector(-32, -32, 0)
        hi = Vector(32, 32, 64)
    }
    local a  = h.GetAngles()
    local p  = a.x * 0.01745329, y = a.y * 0.01745329, r = a.z * 0.01745329
    local sp = sin(p), cp = cos(p), sy = sin(y), cy = cos(y), sr = sin(r), cr = cos(r)
    // the prop's own axes in the world (Source's AngleVectors)
    local fwd  = Vector(cp * cy, cp * sy, -sp)
    local left = Vector(-(-sr * sp * cy + cr * sy), -(-sr * sp * sy - cr * cy), -(-sr * cp))
    local up   = Vector(cr * sp * cy + sr * sy, cr * sp * sy - sr * cy, cr * cp)
    local mn = Vector(99999, 99999, 99999), mx = Vector(-99999, -99999, -99999)
    foreach (cx in [lo.x, hi.x])
        foreach (cy2 in [lo.y, hi.y])
            foreach (cz in [lo.z, hi.z])
            {
                local w = o + fwd * cx + left * cy2 + up * cz
                if (w.x < mn.x) mn.x = w.x
                if (w.y < mn.y) mn.y = w.y
                if (w.z < mn.z) mn.z = w.z
                if (w.x > mx.x) mx.x = w.x
                if (w.y > mx.y) mx.y = w.y
                if (w.z > mx.z) mx.z = w.z
            }
    rec.mn = mn
    rec.mx = mx
    rec.mid <- (mn + mx) * 0.5               // (round 29: for the quick "anywhere near?" test - BreakNear)
    rec.rad <- (mx - mn).Length() * 0.5 + 64.0   // (+ a margin: a prop on a moving parent may have moved a little since)
}

// (round 29 - performance) could anything within `reach` of `p` touch it? One subtraction - checked first, so the full
// box tests (and the GetOrigin behind them) run only for the few breakables near a swing or a projectile.
function DungeonCartoon::BreakNear(rec, p, reach)
{
    if (!("mid" in rec))
        return true
    local r = reach + rec.rad
    return (rec.mid - p).LengthSqr() <= r * r
}

// (props on a moving parent: re-measured when they've moved)
function DungeonCartoon::BreakBox(rec)
{
    local o = rec.h.GetOrigin()
    if ((o - rec.at).LengthSqr() > 1.0)
        DungeonCartoon.BreakBounds(rec)
}

// How far `p` is from its box, sideways and up/down.
function DungeonCartoon::BreakGap(rec, p)
{
    local mn = rec.mn, mx = rec.mx
    local dx = (p.x < mn.x) ? mn.x - p.x : ((p.x > mx.x) ? p.x - mx.x : 0.0)
    local dy = (p.y < mn.y) ? mn.y - p.y : ((p.y > mx.y) ? p.y - mx.y : 0.0)
    local dz = (p.z < mn.z) ? mn.z - p.z : ((p.z > mx.z) ? p.z - mx.z : 0.0)
    return [sqrt(dx * dx + dy * dy), dz]
}

function DungeonCartoon::BreakAlive(rec)
{
    return !rec.broken && rec.h != null && rec.h.IsValid()
}

// Can `team` break it right now (not locked, their team allowed)?
function DungeonCartoon::BreakTeamCan(rec, team)
{
    if (rec.locked)
        return false
    if (rec.team == "humans")
        return team == DC_HUMAN_TEAM
    if (rec.team == "zombies")
        return team == DC_ZOMBIE_TEAM
    return team == DC_HUMAN_TEAM || team == DC_ZOMBIE_TEAM
}

// The breakable record of a prop, or null.
function DungeonCartoon::BreakRecOf(h)
{
    if (h == null || !h.IsValid())
        return null
    local sc = h.GetScriptScope()
    return (sc != null && ("dcBreak" in sc)) ? sc.dcBreak : null
}

// How big it is sideways (half its box) - what aimed bolts allow for.
function DungeonCartoon::BreakPad(rec)
{
    local dx = (rec.mx.x - rec.mn.x) * 0.5, dy = (rec.mx.y - rec.mn.y) * 0.5
    local p = (dx > dy) ? dx : dy
    return (p < 16.0) ? 16.0 : p
}

// -----------------------------------------------------------------------
// Hits - every attack calls one of these (only breakables in reach count)
// -----------------------------------------------------------------------
// A melee swing: the box from `start` out along `fwd` (SpawnAttackHitbox's
// shape). `touchers`: that swing's already-hit table.
function DungeonCartoon::BreakHitBox(start, fwd, length, width, halfHeight, damage, touchers, attacker)
{
    local struck = null
    local mid = start + fwd * (length * 0.5)
    local reach = length * 0.5 + width + halfHeight
    foreach (idx, rec in DungeonCartoon.Breakables)
    {
        if (!DungeonCartoon.BreakNear(rec, mid, reach) || !DungeonCartoon.BreakAlive(rec) || rec.h in touchers)
            continue
        DungeonCartoon.BreakBox(rec)
        for (local d = 0.0; d <= length + 0.1; d += 16.0)
        {
            local g = DungeonCartoon.BreakGap(rec, start + fwd * d)
            if (g[0] > width || g[1] > halfHeight)
                continue
            touchers[rec.h] <- true
            DungeonCartoon.DamageBreakable(rec, damage, attacker, false, start + fwd * d)
            struck = rec.h
            break
        }
    }
    return struck
}

// Area damage (specials, slams): within `radius` sideways, `halfHeight` up/down.
function DungeonCartoon::BreakHitRadius(center, radius, halfHeight, damage, attacker)
{
    local n = 0
    foreach (idx, rec in DungeonCartoon.Breakables)
    {
        if (!DungeonCartoon.BreakNear(rec, center, radius + halfHeight) || !DungeonCartoon.BreakAlive(rec))
            continue
        DungeonCartoon.BreakBox(rec)
        local g = DungeonCartoon.BreakGap(rec, center)
        if (g[0] > radius || g[1] > halfHeight)
            continue
        DungeonCartoon.DamageBreakable(rec, damage, attacker, false, center)
        n++
    }
    return n
}

// A projectile at `pos` (`radius` of tolerance). true = it hit one (whether
// or not it could hurt it - it's solid either way) and should stop.
function DungeonCartoon::BreakHitAt(pos, radius, damage, attacker, among = null)
{
    foreach (idx, rec in ((among != null) ? among : DungeonCartoon.Breakables))
    {
        if (!DungeonCartoon.BreakNear(rec, pos, radius) || !DungeonCartoon.BreakAlive(rec))
            continue
        // (round 43h: a `soft` one - the Engineer's turret - doesn't stop the shots of those who can't break it)
        if (("soft" in rec) && (attacker == null || !attacker.IsValid() || !DungeonCartoon.BreakTeamCan(rec, attacker.GetTeam())))
            continue
        DungeonCartoon.BreakBox(rec)
        local g = DungeonCartoon.BreakGap(rec, pos)
        if (g[0] * g[0] + g[1] * g[1] > radius * radius)
            continue
        DungeonCartoon.DamageBreakable(rec, damage, attacker, false, pos)
        return true
    }
    return false
}

// A projectile flying from a to b this tick: the point where it hit one, or null.
function DungeonCartoon::BreakHitSegment(a, b, radius, damage, attacker)
{
    if (DungeonCartoon.Breakables.len() == 0)
        return null
    local d = b - a
    local l = d.Length()
    local mid = a + d * 0.5
    local near = []
    foreach (idx, rec in DungeonCartoon.Breakables)
        if (DungeonCartoon.BreakNear(rec, mid, l * 0.5 + radius))
            near.append(rec)
    if (near.len() == 0)
        return null   // (nearly always: nothing breakable anywhere near this tick's flight)
    local steps = ceil(l / 16.0)
    if (steps < 1)
        steps = 1
    for (local i = 0; i <= steps; i++)
    {
        local p = a + d * (i.tofloat() / steps)
        if (DungeonCartoon.BreakHitAt(p, radius, damage, attacker, near))
            return p
    }
    return null
}

// Knives, grenades (the engine's own damage - its OnTakeDamage output).
function DungeonCartoon::BreakEngineHurt(h, attacker)
{
    if (h == null || !h.IsValid())
        return
    local sc = h.GetScriptScope()
    if (sc == null || !("dcBreak" in sc))
        return
    local rec  = sc.dcBreak
    local full = DungeonCartoon.BreakCfg.engineHealth
    local took = full - h.GetHealth()
    h.SetHealth(full)
    if (took <= 0 || rec.broken)
        return
    local who = (attacker != null && attacker.IsValid() && attacker.GetClassname() == "player") ? attacker : null
    if (who == null)
        return
    DungeonCartoon.DamageBreakable(rec, took.tofloat() * DungeonCartoon.BreakCfg.knife, who, true, null)
}

// Can `player` break it (team, locked)? Returns null if so, otherwise why not.
function DungeonCartoon::BreakRefusal(rec, player)
{
    if (rec.locked)
        return "This can't be broken yet"
    local t = player.GetTeam()
    if (rec.team == "humans" && t != DC_HUMAN_TEAM)
        return "Only humans can break this"
    if (rec.team == "zombies" && t != DC_ZOMBIE_TEAM)
        return "Only zombies can break this"
    if (t != DC_HUMAN_TEAM && t != DC_ZOMBIE_TEAM)
        return "?"
    return null
}

// engine: it's the knife's (etc.) damage, not a class attack.
function DungeonCartoon::DamageBreakable(rec, damage, attacker, engine = false, at = null)
{
    local bc = DungeonCartoon.BreakCfg
    if (!bc.enabled || !DungeonCartoon.BreakAlive(rec))
        return false
    if (attacker == null || !attacker.IsValid() || attacker.GetClassname() != "player" || !attacker.IsAlive())
        return false
    local now = Time()

    local no = DungeonCartoon.BreakRefusal(rec, attacker)
    if (no != null)
    {
        if (no != "?" && !("soft" in rec) && (!(attacker in rec.warnAt) || now >= rec.warnAt[attacker]))   // (a soft one: no word)
        {
            rec.warnAt[attacker] <- now + bc.warnEvery
            DungeonCartoon.CenterMsg(attacker, no, 1.5)
        }
        return false
    }

    if (!engine)
    {
        damage *= bc.abilities
        if (attacker.GetTeam() == DC_HUMAN_TEAM)
        {
            local d = DungeonCartoon.RecordOf(attacker)
            if (d != null && (d.role in DungeonCartoon.DamageCfg.classBonus))
                damage *= DungeonCartoon.DamageCfg.classBonus[d.role]
        }
    }
    if (damage <= 0.0)
        return false

    // Its health for this crowd, fixed the first time it's hit.
    if (!rec.scaled)
        DungeonCartoon.BreakScale(rec)

    rec.hp -= damage
    rec.lastHitAt = now
    rec.hitBy[attacker] <- now
    DungeonCartoon.BreakLastHit = now
    local d = DungeonCartoon.RecordOf(attacker)
    if (d != null)
        d.skelHudNext = 0.0 // (their health-bar line shows at once)

    local m = bc.materials[rec.material]
    local where = (at != null) ? at : attacker.EyePosition() + attacker.EyeAngles().Forward() * 40.0
    if (now >= rec.fxAt)
    {
        rec.fxAt = now + 0.15
        DungeonCartoon.Fx(where, m.hitFx, 0.4)
    }
    if (now >= rec.soundAt)
    {
        rec.soundAt = now + 0.2
        DungeonCartoon.ClassSound(m.hit, null, where, attacker)   // (round 47: !dc atksnd - a hit on it is the attacker's swing; its cracking / breaking stays everyone's)
    }

    if (rec.hp <= 0.0)
    {
        DungeonCartoon.BreakableBreak(rec, attacker)
        return true
    }

    // it looks the worse for wear (darker), and cracks at every third
    local frac = rec.hp / rec.maxHp
    local c = (140.0 + 115.0 * frac).tointeger()
    rec.h.AcceptInput("Color", c + " " + c + " " + c, null, null)
    if (frac < rec.crackAt - 0.33)
    {
        rec.crackAt = frac
        DungeonCartoon.EmitSound(m.crack, null, where)
        if (m.dust != null)
            DungeonCartoon.Fx(DungeonCartoon.BreakMid(rec), m.dust, 0.8)
    }
    return true
}

function DungeonCartoon::BreakMid(rec)
{
    return (rec.mn + rec.mx) * 0.5
}

// What `p` deals a second to a breakable with their class's left click.
function DungeonCartoon::BreakDpsOf(p)
{
    local bc = DungeonCartoon.BreakCfg
    local d  = DungeonCartoon.RecordOf(p)
    if (d == null)
        return bc.fallbackDps
    local cfg = DungeonCartoon.AttackCfgOf(d) // (the stance they're in)
    if (!("attackDamage" in cfg) || !("attackCooldown" in cfg))
        return bc.fallbackDps
    local dps = cfg.attackDamage.tofloat() / ((cfg.attackCooldown > 0.2) ? cfg.attackCooldown : 0.2) * bc.abilities
    if (p.GetTeam() == DC_HUMAN_TEAM && (d.role in DungeonCartoon.DamageCfg.classBonus))
        dps *= DungeonCartoon.DamageCfg.classBonus[d.role]
    return (dps > bc.minDps) ? dps : bc.minDps
}

// Its health for the players who can break it right now (see the header).
function DungeonCartoon::BreakScale(rec)
{
    local bc   = DungeonCartoon.BreakCfg
    local mid  = DungeonCartoon.BreakMid(rec)
    local near = []
    local all  = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive())
            continue
        local t = p.GetTeam()
        if ((rec.team == "humans" && t == DC_HUMAN_TEAM) || (rec.team == "zombies" && t == DC_ZOMBIE_TEAM)
            || (rec.team == "all" && (t == DC_HUMAN_TEAM || t == DC_ZOMBIE_TEAM)))
        {
            all.append(p)
            if ((p.GetOrigin() - mid).Length() <= bc.scaleRange)
                near.append(p)
        }
    }
    local lost = rec.maxHp - rec.hp
    if (bc.scaleBy == "damage")
    {
        local who = (near.len() > 0) ? near : all
        local n   = who.len()
        local dps = 0.0
        foreach (p in who)
            dps += DungeonCartoon.BreakDpsOf(p)
        dps = (n > 0) ? dps / n : bc.fallbackDps
        local k = (n > 1) ? pow(n.tofloat(), bc.crowd) : 1.0
        if (k > bc.maxScale)
            k = bc.maxScale
        rec.hpBase = bc.soloTime * dps * rec.tough
        rec.maxHp  = rec.hpBase * k
        if (rec.maxHp < bc.minHealth)
            rec.maxHp = bc.minHealth
        rec.scaledFor <- n
    }
    else
    {
        local n = all.len()
        local k = 1.0 + bc.perPlayer * ((n > 1) ? n - 1 : 0)
        if (k > bc.maxScale)
            k = bc.maxScale
        rec.maxHp = rec.hpBase * k
    }
    rec.hp = rec.maxHp - lost
    if (rec.hp < 1.0)
        rec.hp = 1.0
    rec.scaled = true
}

function DungeonCartoon::BreakableBreak(rec, who)
{
    DungeonCartoon.NavCache = {} // (the skeletons' routes: a way may have opened - Summons.nut)
    if (rec == null || rec.broken)
        return
    rec.broken = true
    rec.hp = 0.0
    local h = rec.h
    local idx = null
    foreach (i, r in DungeonCartoon.Breakables)
        if (r == rec)
            idx = i
    if (idx != null)
        delete DungeonCartoon.Breakables[idx]
    if (h == null || !h.IsValid())
        return
    local bc  = DungeonCartoon.BreakCfg
    local m   = bc.materials[rec.material]
    local mid = DungeonCartoon.BreakMid(rec)
    DungeonCartoon.EmitSound(m.breaks, null, mid)
    DungeonCartoon.Fx(mid, m.breakFx, 1.2)
    if (m.dust != null)
        DungeonCartoon.Fx(Vector(mid.x, mid.y, rec.mn.z + 8.0), m.dust, 1.0)
    // (round 47 - the user: "a second way through is open" doesn't hold - it just blocks a pit: "just remove the message")
    if (bc.announceBreak && rec.name.find("_rubble_wall") == null)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + rec.label + " \x07FFFFFFwas destroyed!"
            + ((who != null && who.IsValid()) ? " \x07AAAAAA(" + DungeonCartoon.PlayerName(who) + ")" : ""))
    // Break: its OnBreak output, and gibs if the model has any. (Kill: in case
    // the model can't break at all - then it just goes.)
    h.AcceptInput("Break", "", who, who)
    if (h.IsValid())
        EntFireByHandle(h, "Kill", "", 0.1, null, null)
}

// -----------------------------------------------------------------------
// Switching one (Hammer / other scripts)
// -----------------------------------------------------------------------
function DungeonCartoon::BreakSetLocked(rec, locked)
{
    if (rec == null || !DungeonCartoon.BreakAlive(rec) || rec.locked == locked)
        return
    rec.locked = locked
    if (!locked)
        DungeonCartoon.BreakScale(rec) // its health, for the players who are there now
    else
        rec.scaled = false
    if (!locked && DungeonCartoon.BreakCfg.announceUnlock)
    {
        local who = (rec.team == "humans") ? " by the humans" : ((rec.team == "zombies") ? " by the zombies" : "")
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + rec.label + " \x07FFFFFFcan be broken now" + who + "!")
    }
}

function DungeonCartoon::BreakSetTeam(rec, team)
{
    local t = DungeonCartoon.BreakTeamWord(team.tostring())
    if (rec == null || t == null)
        return
    rec.team = t
    rec.scaled = false // (a different crowd - scaled again on its next hit)
    local lost = rec.maxHp - rec.hp
    rec.maxHp = rec.hpBase
    rec.hp = rec.hpBase - lost
    if (rec.hp < 1.0) rec.hp = 1.0
}

function DungeonCartoon::BreakSetHealth(rec, hp)
{
    if (rec == null || !DungeonCartoon.BreakAlive(rec))
        return
    if (DungeonCartoon.BreakCfg.scaleBy == "damage")
    {
        rec.tough  = hp.tofloat() / 100.0 // (a toughness, in percent)
        rec.hpBase = DungeonCartoon.BreakCfg.soloTime * DungeonCartoon.BreakCfg.fallbackDps * rec.tough
    }
    else
        rec.hpBase = hp.tofloat()
    rec.hp     = rec.hpBase
    rec.maxHp  = rec.hpBase
    rec.scaled = false
    if (!rec.locked && DungeonCartoon.BreakCfg.scaleBy == "damage")
        DungeonCartoon.BreakScale(rec)
    rec.crackAt = 1.0
    rec.h.AcceptInput("Color", "255 255 255", null, null)
}

// Every breakable whose name is `name` (or starts with it, for "name*").
function DungeonCartoon::BreakEach(name, fn)
{
    local star = name.len() > 0 && name.slice(name.len() - 1) == "*"
    local pre  = star ? name.slice(0, name.len() - 1) : name
    local list = []
    foreach (idx, rec in DungeonCartoon.Breakables)
        if (star ? rec.name.find(pre) == 0 : rec.name == name)
            list.append(rec)
    foreach (rec in list)
        fn(rec)
    if (list.len() == 0)
        printl("[DC] no breakable named " + name)
    return list.len()
}

// -----------------------------------------------------------------------
// The health bar (with the boss's, at the top of the screen)
// -----------------------------------------------------------------------
function DungeonCartoon::BreakHudLive(now)
{
    return now - DungeonCartoon.BreakLastHit < DungeonCartoon.BreakCfg.hudTime
}

function DungeonCartoon::BreakStatusLines(hPlayer, now)
{
    if (!DungeonCartoon.BreakHudLive(now) || hPlayer == null || !hPlayer.IsValid())
        return null
    local bc  = DungeonCartoon.BreakCfg
    local me  = hPlayer.GetOrigin()
    local out = ""
    foreach (idx, rec in DungeonCartoon.Breakables)
    {
        if (!DungeonCartoon.BreakAlive(rec) || now - rec.lastHitAt > bc.hudTime)
            continue
        local mine = (hPlayer in rec.hitBy) && now - rec.hitBy[hPlayer] <= bc.hudTime
        if (!mine)
        {
            local g = DungeonCartoon.BreakGap(rec, me)
            if (g[0] > bc.hudRange)
                continue
        }
        local frac = rec.hp / rec.maxHp
        if (frac < 0.0) frac = 0.0
        local n   = (frac * 20.0 + 0.5).tointeger()
        local bar = ""
        for (local i = 0; i < 20; i++)
            bar += (i < n) ? "|" : "."
        out += ((out == "") ? "" : "\n") + rec.label.toupper() + "  [" + bar + "]  " + (frac * 100.0 + 0.5).tointeger() + "%"
    }
    return (out == "") ? null : out
}

// ------------------------------------------------------------ precache
foreach (mat, m in DungeonCartoon.BreakCfg.materials)
{
    DungeonCartoon.PrecacheSoundEntry(m.hit)
    DungeonCartoon.PrecacheSoundEntry(m.crack)
    DungeonCartoon.PrecacheSoundEntry(m.breaks)
}

// =============================================================================
// (round 45) THE INTERACTABLES - things in the rooms a human uses with E (items 18 / 23 / 24 of the board). Their list:
// DungeonCartoon.Interactables (mapdata.nut, the generator's - { kind, room, pos = the prop's origin on the floor / a
// lever's on the wall line }). No entity of their own: one think (Core.nut PlayerThink -> InteractThink, every
// InteractCfg.every) for the hints, the fuses and the burning patches, and the E press (Core.nut -> InteractUse).
//   brazier   spilled: a burning patch on the floor (radius, time) - zombies in it slowed and burned; humans never hurt.
//             Ready again cooldown seconds later.
//   keg       lit: a fuse, then a blast - zombies thrown back and hurt, breakables in it hit. Once a round.
//   lever     a stage's secret: loot tumbles out, a line in chat, Secret Keeper (achievements.nut). Once a round.
//   fountain  heals a human to full. Once a human, a round.
//   chest     loot (the Hoarder's pickups). Once a round.
// A human uses one within reach (+ its size) of it, looking roughly at it (cone - right by it, any way).
// =============================================================================
DungeonCartoon.InteractCfg <- {
    enabled  = true
    every    = 0.15
    reach    = 90.0
    cone     = 0.55       // (the aim: cos of ~57 degrees off its middle)
    hintGap  = 1.0        // a hint at most this often to a human (centre text, fixed strings)
    cell     = 256.0      // (the lookup grid)
    maxDrops = 24         // (edicts) the Hoarder's things lying about at once (3 entities each) - a chest / lever gives fewer past it (always 1)
    maxFires = 6          // (edicts) burning patches with their flames shown at once - more still burn, as a ring only
    // (round 47 - the user: "the keg I could light did not really have any visual indication that I could interact with it")
    // a soft pulsing glow on each one still to be used while a human is near - gone once it's used; and its hint from
    // further off ("get closer")
    beacon   = { range = 700.0, max = 10, every = 0.6, scale = 0.6, alphas = ["100", "210"], hintFar = 250.0, tipNear = 500.0 }
    kinds = {
        brazier  = { size = 24.0, mid = 40.0,  hint = "[E] Spill the brazier",       spent = "The brazier needs time to flare up again", glow = "255 170 60", glowZ = 90.0 }
        keg      = { size = 50.0, mid = 30.0,  hint = "[E] Light the keg",           spent = "This keg is spent", glow = "255 120 40", glowZ = 85.0 }
        lever    = { size = 30.0, mid = 130.0, hint = "[E] Pull the lever",          spent = "The lever has been pulled", glow = "255 220 120", glowZ = 160.0 }
        fountain = { size = 40.0, mid = 30.0,  hint = "[E] Drink from the fountain", spent = "You have already drunk from this fountain", glow = "120 220 255", glowZ = 120.0 }
        chest    = { size = 30.0, mid = 20.0,  hint = "[E] Open the chest",          spent = "The chest is empty", glow = "255 215 80", glowZ = 65.0 }
    }
    brazier  = { radius = 150.0, time = 8.0, cooldown = 45.0, toss = 90.0, tick = 0.5, slow = 0.6, dps = 10.0, color = "255 120 20",
                 particle = "fire_Lv3", sound = DC_Sfx("ignite") }
    keg      = { fuse = 3.0, radius = 300.0, push = 750.0, damage = 40.0, breakDamage = 400.0, color = "255 60 30",
                 lit = DC_Sfx("smoke_hiss"), sound = DC_Sfx("explode_big", 3) }
    lever    = { items = { bandages = 30, tonic = 25, flask = 25, charm = 20 }, n = 4, sound = DC_Sfx("rope_pull"), chime = DC_Sfx("chime") }
    chest    = { items = { bandages = 40, tonic = 25, flask = 25, charm = 10 }, n = 2, sound = DC_Sfx("wood_break", 2), chime = DC_Sfx("chime"),
                 gold = [12, 20] }   // (2026-12-21 - the user: "Add gold to chests when you open them" - the opener's, saved)
    fountain = { sound = DC_Sfx("heal_chime") }
    // (dps / damage x DamageCfg.humanVsZombie, as every human hit on a zombie player: 10 -> 120 a second; a keg's 40 -> 480)
}
DC_EveryRound(function() { DungeonCartoon.InteractState <- {} })    // the list's index -> { readyAt, used, drank = { entindex } }
DC_EveryRound(function() { DungeonCartoon.InteractFires <- [] })    // burning patches: { pos, until, by, tickAt }
DC_EveryRound(function() { DungeonCartoon.InteractFuses <- [] })    // lit kegs: { i, at, by }
DC_EveryRound(function() { DungeonCartoon.InteractHints <- {} })    // entindex -> [index, when] (the hint last shown them)
DC_EveryRound(function() { DungeonCartoon.InteractAt <- 0.0 })
DC_EveryRound(function() { DungeonCartoon.InteractBeacons <- {}; DungeonCartoon.InteractBeaconAt <- 0.0; DungeonCartoon.InteractPulse <- 0 })   // index -> its glow
DC_Keep("InteractGrid", null)     // cell key -> [indices] (built from the list once)
DC_Keep("InteractGridOf", null)   // (the list it was built from)

foreach (k in ["brazier", "keg", "lever", "chest", "fountain"])
    foreach (s in ["sound", "lit", "chime"])
        if (s in DungeonCartoon.InteractCfg[k])
            DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.InteractCfg[k][s])

function DungeonCartoon::InteractList()
{
    return (("Interactables" in DungeonCartoon) && DungeonCartoon.Interactables != null) ? DungeonCartoon.Interactables : []
}

function DungeonCartoon::InteractKey(x, y)
{
    local c = DungeonCartoon.InteractCfg.cell
    return (floor(x / c).tointeger() + 1000) * 10000 + (floor(y / c).tointeger() + 1000)
}

// the ones near a spot (its grid cell and `rings` of cells round it - 1: the 8 round it, every one within a cell's size)
function DungeonCartoon::InteractNearby(pos, rings = 1)
{
    local list = DungeonCartoon.InteractList()
    if (DungeonCartoon.InteractGridOf != list || DungeonCartoon.InteractGrid == null)
    {
        local g = {}
        foreach (i, it in list)
        {
            local k = DungeonCartoon.InteractKey(it.pos.x, it.pos.y)
            if (!(k in g))
                g[k] <- []
            g[k].append(i)
        }
        DungeonCartoon.InteractGrid = g
        DungeonCartoon.InteractGridOf = list
    }
    local out = []
    local c = DungeonCartoon.InteractCfg.cell
    for (local dx = -rings; dx <= rings; dx++)
        for (local dy = -rings; dy <= rings; dy++)
        {
            local k = DungeonCartoon.InteractKey(pos.x + dx * c, pos.y + dy * c)
            if (k in DungeonCartoon.InteractGrid)
                foreach (i in DungeonCartoon.InteractGrid[k])
                    out.append(i)
        }
    return out
}

function DungeonCartoon::InteractStateOf(i)
{
    local st = DungeonCartoon.InteractState
    if (!(i in st))
        st[i] <- { readyAt = 0.0, used = false, drank = {} }
    return st[i]
}

// The one this human would use now: in reach, looked at (the nearest the aim) - its index, or null
function DungeonCartoon::InteractFor(p, extra = 0.0, d = null)
{
    local c = DungeonCartoon.InteractCfg
    // (round 49) d: its record, in this frame's snapshot - its answers from there (InteractThink's)
    local sn_ = d != null && ("sAt" in d) && d.sAt == DungeonCartoon.Snap.at && d.sAlive && d.sEyePos != null
    if (!c.enabled || p == null || (sn_ ? d.sTeam != DC_HUMAN_TEAM : (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)))
        return null
    local list = DungeonCartoon.InteractList()
    if (list.len() == 0)
        return null
    local o = sn_ ? d.sOrg : p.GetOrigin()
    local eye = sn_ ? d.sEyePos : p.EyePosition()
    local fwd = (sn_ ? d.sAng : p.EyeAngles()).Forward()
    local best = null, bestDot = -2.0
    // (the scripts critic: one ring only covers a cell's size - the far hint reaches further)
    foreach (i in DungeonCartoon.InteractNearby(o, 1 + ((c.reach + 60.0 + extra) / c.cell).tointeger()))
    {
        local it = list[i]
        if (!(it.kind in c.kinds))
            continue
        local k = c.kinds[it.kind]
        local dx = it.pos.x - o.x, dy = it.pos.y - o.y
        local flat = sqrt(dx * dx + dy * dy)
        if (flat > c.reach + k.size + extra || fabs(it.pos.z + k.mid - eye.z) > 200.0)
            continue
        local to = it.pos + Vector(0, 0, k.mid) - eye
        local len = to.Length()
        local dot = (len > 1.0) ? (to.x * fwd.x + to.y * fwd.y + to.z * fwd.z) / len : 1.0
        if (flat > k.size + 20.0 && dot < ((extra > 0.0) ? 0.85 : c.cone))
            continue   // (right by it: any way they look - from further off (the far hint): looked right at)
        if (dot > bestDot)
        {
            best = i
            bestDot = dot
        }
    }
    return best
}

// whether it can be used now (by p)
function DungeonCartoon::InteractReady(i, p, now)
{
    local it = DungeonCartoon.InteractList()[i]
    local st = DungeonCartoon.InteractStateOf(i)
    if (it.kind == "brazier")
        return now >= st.readyAt
    if (it.kind == "fountain")
        return !(p.entindex() in st.drank)
    return !st.used
}

// Core.nut's E press: true - a human used one (the press taken: no grapple)
function DungeonCartoon::InteractUse(data)
{
    local p = data.player
    local i = DungeonCartoon.InteractFor(p)
    if (i == null)
        return false
    local now = Time()
    local it = DungeonCartoon.InteractList()[i]
    local k = DungeonCartoon.InteractCfg.kinds[it.kind]
    DungeonCartoon.InteractHints[p.entindex()] <- [i, now]   // (no hint over what it says now)
    if (!DungeonCartoon.InteractReady(i, p, now))
    {
        DungeonCartoon.CenterMsg(p, k.spent, 1.2)
        return false   // (spent: said so, and the press still grapples)
    }
    if (it.kind == "fountain" && p.GetHealth() >= DungeonCartoon.InteractMaxHp(p))
    {
        DungeonCartoon.CenterMsg(p, "You are already at full health", 1.2)
        return true   // (not used up)
    }
    DungeonCartoon["Interact_" + it.kind](i, it, p, now)
    return true
}

function DungeonCartoon::InteractMaxHp(p)
{
    local d = DungeonCartoon.RecordOf(p)
    return (d != null) ? DungeonCartoon.MaxHealthOf(d) : 100.0
}

// flat direction from a to b (a fallback when they're on top of each other)
function DungeonCartoon::InteractDir(a, b)
{
    local d = Vector(b.x - a.x, b.y - a.y, 0)
    if (d.Length() < 1.0)
        return Vector(1, 0, 0)
    d.Norm()
    return d
}

function DungeonCartoon::Interact_brazier(i, it, p, now)
{
    local c = DungeonCartoon.InteractCfg.brazier
    DungeonCartoon.InteractStateOf(i).readyAt = now + c.cooldown
    // kicked over away from the one who kicked it - short of a wall
    local d = DungeonCartoon.InteractDir(p.GetOrigin(), it.pos)
    local from = it.pos + Vector(0, 0, 24)
    local fr = DC_TraceLine(from, from + d * c.toss, p)
    local at = it.pos + d * (c.toss * ((fr < 1.0) ? fr * 0.8 : 1.0))
    DungeonCartoon.InteractFires.append({ pos = at, until = now + c.time, by = p, tickAt = now })
    DungeonCartoon.AoeRing(at, c.radius, c.color, c.time, null, true)
    if (DungeonCartoon.InteractFires.len() <= DungeonCartoon.InteractCfg.maxFires)
        DungeonCartoon.FxTimed(at + Vector(0, 0, 4), c.particle, c.time - 1.0, c.time + 1.5)
    DungeonCartoon.Fx(from, "fireball_impact", 1.0)
    DungeonCartoon.EmitSound(c.sound, null, from)
    DungeonCartoon.CenterMsg(p, "The coals spill - zombies burn in them", 1.5)
}

function DungeonCartoon::Interact_keg(i, it, p, now)
{
    local c = DungeonCartoon.InteractCfg.keg
    DungeonCartoon.InteractStateOf(i).used = true
    DungeonCartoon.InteractFuses.append({ i = i, at = now + c.fuse, by = p })
    DungeonCartoon.AoeRing(it.pos, c.radius, c.color, c.fuse, null, false)   // (where the blast reaches)
    DungeonCartoon.FxTimed(it.pos + Vector(0, 0, 60), "fireball", c.fuse, c.fuse + 0.5)
    DungeonCartoon.EmitSound(c.lit, null, it.pos + Vector(0, 0, 40))
    DungeonCartoon.CenterMsg(p, "The fuse is lit - get clear!", 1.5)
}

function DungeonCartoon::InteractBlast(f)
{
    local c = DungeonCartoon.InteractCfg.keg
    local it = DungeonCartoon.InteractList()[f.i]
    local by = (f.by != null && f.by.IsValid()) ? f.by : null
    local mid = it.pos + Vector(0, 0, 30)
    DungeonCartoon.Fx(mid, "fireball_impact", 1.5)
    for (local a = 0; a < 3; a++)
        DungeonCartoon.Fx(it.pos + Vector(cos(a * 2.094) * 90.0, sin(a * 2.094) * 90.0, 20), "fireball_impact", 1.2)
    DungeonCartoon.EmitSound(c.sound, null, mid)
    local hit = 0
    for (local z = null; z = Entities.FindByClassnameWithin(z, "player", mid, c.radius); )
    {
        if (!z.IsValid() || !z.IsAlive() || z.GetTeam() != DC_ZOMBIE_TEAM)
            continue
        if (!DungeonCartoon.InteractHurt(z, c.damage, by))
            continue
        DungeonCartoon.ApplyKnockback((by != null) ? by : z, z, c.push, it.pos)
        hit++
    }
    if (by != null && DungeonCartoon.Breakables.len() > 0)
        DungeonCartoon.BreakHitRadius(it.pos, c.radius, 120.0, c.breakDamage, by)   // (a cracked wall in it - item 19)
    return hit
}

// A zombie player hurt by a brazier / keg: as a human's ability (x humanVsZombie, the human the attacker) - no push of
// its own, nothing in a safe zone
function DungeonCartoon::InteractHurt(z, damage, by)
{
    if (DungeonCartoon.InSafeZone(z))
        return false
    damage *= DungeonCartoon.DamageCfg.humanVsZombie
    if (by == null)
    {
        z.TakeDamage(damage, 0, null)
        return true
    }
    local inflictor = DungeonCartoon.ThinkEnt
    if (inflictor == null || !inflictor.IsValid())
        inflictor = Entities.First()
    try { z.TakeDamageEx(inflictor, by, null, Vector(0, 0, 0), z.GetOrigin(), damage, 0) }
    catch (e) { z.TakeDamage(damage, 0, null) }
    if ("HitNumber" in DungeonCartoon)
        DungeonCartoon.HitNumber(by, damage)
    return true
}

// loot: n of the cfg's items round a spot (the Hoarder's pickups - any of the humans takes one)
function DungeonCartoon::InteractLoot(c, at, p)
{
    if (!("SpawnHoardItem" in DungeonCartoon) || !("HoardItems" in DungeonCartoon))
        return 0
    local rm = (("human_hoarder" in DungeonCartoon.Models) && ("rummage" in DungeonCartoon.Models.human_hoarder)) ? DungeonCartoon.Models.human_hoarder.rummage
             : { toss = 200.0, life = 25.0, pickup = 52.0, scale = 1.8, float = 26.0, bob = 5.0, spin = 140.0 }
    local ids = []
    foreach (id, w in c.items)
        if (id in DungeonCartoon.HoardItems)
            ids.append(id)
    ids.sort()   // (the same order every time)
    local total = 0
    foreach (id in ids)
        total += c.items[id]
    if (total <= 0)
        return 0
    local count = DungeonCartoon.InteractCfg.maxDrops - DungeonCartoon.HoardDrops.len()
    count = (count < 1) ? 1 : ((count > c.n) ? c.n : count)
    // (2026-10-24 - the user: the loot "sometimes spawns inside the chest prop or in the non playable area") an arc facing
    // the player who opened it (it was a full ring round `at` - its far side in the chest, or in / behind the wall), each
    // spot checked from where they stand (LootSafeSpot)
    local to = (p != null && p.IsValid()) ? p.GetOrigin() - at : Vector(0, 0, 0)
    local face = (to.x * to.x + to.y * to.y > 1.0) ? atan2(to.y, to.x) : RandomFloat(0.0, 6.2831853)
    for (local n = 0; n < count; n++)
    {
        local r = RandomInt(1, total), pick = ids[0]
        foreach (id in ids)
        {
            r -= c.items[id]
            if (r <= 0)
            {
                pick = id
                break
            }
        }
        local a = face + ((count > 1) ? (n / (count - 1.0) - 0.5) * 2.4 : 0.0)   // (within 69 degrees either side of them)
        local want = at + Vector(cos(a) * 36.0, sin(a) * 36.0, 0)
        DungeonCartoon.SpawnHoardItem(pick, (p != null && p.IsValid()) ? DungeonCartoon.LootSafeSpot(p, want) : want, p, rm)
    }
    return count
}

// (2026-10-24) a loot spot the player can reach: on the line from where they stand (they just opened it - they're on
// playable floor) towards `want` - not through a wall, a prop or the chest itself, with floor under it near their height;
// the first of `want`, 3/4, 1/2, 1/4 of the way that is - else at their feet
function DungeonCartoon::LootSafeSpot(p, want)
{
    local o = p.GetOrigin()
    local eye = o + Vector(0, 0, 36.0)
    foreach (k in [1.0, 0.75, 0.5, 0.25])
    {
        local c = Vector(o.x + (want.x - o.x) * k, o.y + (want.y - o.y) * k, o.z)
        local top = c + Vector(0, 0, 36.0)
        if (DC_TraceLine(eye, top, p) < 1.0)
            continue   // (something between: a wall, the chest - nearer)
        local down = DC_TraceLine(top, top - Vector(0, 0, 100.0), p)
        if (down >= 1.0)
            continue   // (no floor within 64 under their feet's height - a pit, the void: nearer)
        return Vector(c.x, c.y, top.z - 100.0 * down + 2.0)
    }
    return o + Vector(0, 0, 2.0)
}

function DungeonCartoon::Interact_chest(i, it, p, now)
{
    local c = DungeonCartoon.InteractCfg.chest
    DungeonCartoon.InteractStateOf(i).used = true
    local at = it.pos + DungeonCartoon.InteractDir(it.pos, p.GetOrigin()) * 60.0
    DungeonCartoon.InteractLoot(c, at, p)
    DungeonCartoon.Fx(it.pos + Vector(0, 0, 30), "dc_dust_puff", 0.6)
    DungeonCartoon.EmitSound(c.sound, null, it.pos + Vector(0, 0, 20))
    DungeonCartoon.EmitSound(c.chime, null, it.pos + Vector(0, 0, 20))
    DungeonCartoon.CenterMsg(p, "The chest creaks open - loot!", 1.5)
    if (("gold" in c) && ("GoldAdd" in DungeonCartoon))
        DungeonCartoon.GoldAdd(p, RandomInt(c.gold[0], c.gold[1]))   // (its "+N GOLD" on their screen - achievements.nut)
}

function DungeonCartoon::Interact_lever(i, it, p, now)
{
    local c = DungeonCartoon.InteractCfg.lever
    DungeonCartoon.InteractStateOf(i).used = true
    // (its pos is on the wall's line: the loot comes out in front of it, on the floor they stand on)
    local o = p.GetOrigin()
    local at = Vector(it.pos.x, it.pos.y, o.z) + DungeonCartoon.InteractDir(it.pos, o) * 80.0
    DungeonCartoon.InteractLoot(c, at, p)
    DungeonCartoon.Fx(at + Vector(0, 0, 20), "dc_dust_puff", 0.8)
    DungeonCartoon.EmitSound(c.sound, null, it.pos + Vector(0, 0, 130))
    DungeonCartoon.EmitSound(c.chime, null, at)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + DungeonCartoon.PlayerName(p) + " \x07FFFFFFfound a secret lever - a hidden stash tumbles out!")
    if ("AchLever" in DungeonCartoon)
        DungeonCartoon.AchLever(p, it)   // (Secret Keeper - achievements.nut)
}

function DungeonCartoon::Interact_fountain(i, it, p, now)
{
    local c = DungeonCartoon.InteractCfg.fountain
    DungeonCartoon.InteractStateOf(i).drank[p.entindex()] <- true
    DungeonCartoon.HealPlayer(p, DungeonCartoon.InteractMaxHp(p))
    DungeonCartoon.EmitSound(c.sound, null, it.pos + Vector(0, 0, 30))
    DungeonCartoon.CenterMsg(p, "The cool water heals you to full", 1.5)
}

// Core.nut PlayerThink: the burning patches, the fuses, the hints - every InteractCfg.every
function DungeonCartoon::InteractThink(now)
{
    local c = DungeonCartoon.InteractCfg
    if (!c.enabled || now < DungeonCartoon.InteractAt)
        return
    DungeonCartoon.InteractAt = now + c.every
    DungeonCartoon.DarkThink(now)   // (the dark rooms' lantern bearers - below)
    if (DungeonCartoon.InteractFires.len() > 0)
    {
        local b = c.brazier
        local keep = []
        foreach (f in DungeonCartoon.InteractFires)
        {
            if (now >= f.until)
                continue
            keep.append(f)
            if (now < f.tickAt)
                continue
            f.tickAt = now + b.tick
            local by = (f.by != null && f.by.IsValid()) ? f.by : null
            // (round 49) the zombies from this frame's snapshot (InteractThink runs in a think - it's there)
            local zs = []
            if (DungeonCartoon.SnapFresh())
            {
                foreach (d in DungeonCartoon.Snap.zombies)
                    if (DungeonCartoon.SnapDist2(d, f.pos) <= (b.radius + 40.0) * (b.radius + 40.0))
                        zs.append([d.player, d.sOrg])
            }
            else for (local z = null; z = Entities.FindByClassnameWithin(z, "player", f.pos, b.radius + 40.0); )
            {
                if (z.IsValid() && z.IsAlive() && z.GetTeam() == DC_ZOMBIE_TEAM)
                    zs.append([z, z.GetOrigin()])
            }
            foreach (zo in zs)
            {
                local z = zo[0]
                local o = zo[1]
                local dx = o.x - f.pos.x, dy = o.y - f.pos.y
                if (dx * dx + dy * dy > b.radius * b.radius || fabs(o.z - f.pos.z) > 64.0)
                    continue   // (in its circle, on its floor - not jumping over it)
                if (DungeonCartoon.InteractHurt(z, b.dps * b.tick, by))
                    DungeonCartoon.ApplySlow(z, b.slow, b.tick + 0.2)
            }
        }
        DungeonCartoon.InteractFires = keep
    }
    if (DungeonCartoon.InteractFuses.len() > 0)
    {
        local wait = []
        foreach (f in DungeonCartoon.InteractFuses)
        {
            if (now >= f.at)
                DungeonCartoon.InteractBlast(f)
            else
                wait.append(f)
        }
        DungeonCartoon.InteractFuses = wait
    }
    if (DungeonCartoon.InteractList().len() == 0)
        return
    // the hints: a human by one, looking at it - what E does (or that it's spent), at most every hintGap
    local fresh = DungeonCartoon.SnapFresh()   // (round 49: this frame's snapshot - its answers, not asked again)
    foreach (idx, d in DungeonCartoon.Players)
    {
        local p = d.player
        if (p == null || (fresh && ("sAt" in d) && d.sAt == DungeonCartoon.Snap.at ? (!d.sAlive || d.sTeam != DC_HUMAN_TEAM)
                                                                                  : (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM))
            || DungeonCartoon.IsBot(p))
            continue
        local i = DungeonCartoon.InteractFor(p, 0.0, d)
        local far = false
        if (i == null)
        {
            i = DungeonCartoon.InteractFor(p, c.beacon.hintFar, d)   // (round 47: seen from further off - what it is, and to come closer)
            if (i == null || !DungeonCartoon.InteractReady(i, p, now))
                continue
            far = true
        }
        local h = (idx in DungeonCartoon.InteractHints) ? DungeonCartoon.InteractHints[idx] : null
        local ready = DungeonCartoon.InteractReady(i, p, now)
        if (h != null && h[0] == i && (now < h[1] + c.hintGap || !ready))
            continue   // (a spent one: said once as they come to it, not over and over)
        DungeonCartoon.InteractHints[idx] <- [i, now]
        local k = c.kinds[DungeonCartoon.InteractList()[i].kind]
        DungeonCartoon.CenterMsg(p, far ? k.hint + " - get closer" : (ready ? k.hint : k.spent), c.hintGap + 0.2)
    }
    DungeonCartoon.InteractBeaconThink(now)
}

// (round 47) The glows: on each one not yet used (a brazier: ready again) within beacon.range of a living human - the
// nearest first, at most beacon.max (edicts); pulsing between two alphas. Gone when it's used or nobody's near.
function DungeonCartoon::InteractBeaconThink(now)
{
    local c = DungeonCartoon.InteractCfg
    local b = c.beacon
    if (now < DungeonCartoon.InteractBeaconAt)
        return
    DungeonCartoon.InteractBeaconAt = now + b.every
    local list = DungeonCartoon.InteractList()
    local want = {}   // index -> its distance to the nearest human
    local anyone = null
    local fresh = DungeonCartoon.SnapFresh()   // (round 49: the humans from this frame's snapshot)
    foreach (idx, d in DungeonCartoon.Players)
    {
        local p = d.player
        local sn_ = fresh && ("sAt" in d) && d.sAt == DungeonCartoon.Snap.at
        if (p == null || (sn_ ? (!d.sAlive || d.sTeam != DC_HUMAN_TEAM) : (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)))
            continue
        anyone = p
        local o = sn_ ? d.sOrg : p.GetOrigin()
        foreach (i in DungeonCartoon.InteractNearby(o, 1 + (b.range / c.cell).tointeger()))   // (every one within the range)
        {
            local it = list[i]
            if (!(it.kind in c.kinds) || !("glow" in c.kinds[it.kind]))
                continue
            local dx = it.pos.x - o.x, dy = it.pos.y - o.y, dz = it.pos.z - o.z
            local dist = sqrt(dx * dx + dy * dy + dz * dz)
            if (dist > b.range || (i in want && want[i] <= dist))
                continue
            local st = DungeonCartoon.InteractStateOf(i)
            local ready = (it.kind == "brazier") ? now >= st.readyAt : (it.kind == "fountain") ? !(DungeonCartoon.IdxOf(p) in st.drank) : !st.used
            if (ready)
            {
                want[i] <- dist
                if (dist < b.tipNear && ("Tip" in DungeonCartoon))
                    DungeonCartoon.Tip(p, "usable")   // (once a player: the glow means E - guide.nut)
            }
        }
    }
    // the nearest beacon.max of them
    local order = []
    foreach (i, dist in want)
        order.append([dist, i])
    order.sort(@(a, z) a[0] <=> z[0])
    local keep = {}
    foreach (n, e in order)
        if (n < b.max)
            keep[e[1]] <- true
    local bs = DungeonCartoon.InteractBeacons
    foreach (i, g in clone bs)
        if (!(i in keep) || g == null || !g.IsValid())
        {
            if (g != null && g.IsValid())
                g.Kill()
            delete bs[i]
        }
    DungeonCartoon.InteractPulse = (DungeonCartoon.InteractPulse + 1) % 2
    local alpha = b.alphas[DungeonCartoon.InteractPulse]
    foreach (i, _ in keep)
    {
        if (i in bs)
        {
            bs[i].AcceptInput("Alpha", alpha, null, null)   // (two fixed strings - the pulse)
            continue
        }
        if (("EdictsHigh" in DungeonCartoon) && DungeonCartoon.EdictsHigh)
            continue
        local it = list[i]
        local k = c.kinds[it.kind]
        // (round 47 - the user: "not even glowing" - at its middle it was inside the model: above its top now)
        local g = SpawnEntityFromTable("env_sprite", { origin = it.pos + Vector(0, 0, ("glowZ" in k) ? k.glowZ : k.mid + 12.0), model = DungeonCartoon.BossCfg.sprite,
            rendermode = 5, rendercolor = k.glow, renderamt = 140, scale = b.scale, spawnflags = 1 })
        if (g != null)
            bs[i] <- g
    }
}

// =============================================================================
// (round 45) DARK ROOMS (MapData rooms with dark = true): the humans carry the light. A soft warm light_dynamic over a
// human's head - not on every human (edicts, and the client draws only so many dynamic lights): "lantern bearers", at
// most perRoom in a dark room and total in all, each at least `spacing` from the others in that room (a crowd shares
// one; spread out, the team is lit along its length). A bearer keeps theirs while they stay in the dark (no churn);
// it goes when they leave the room, die or turn. Runs in InteractThink, every `every`.
// =============================================================================
DungeonCartoon.DarkCfg <- {
    enabled  = true
    every    = 0.5
    perRoom  = 6
    total    = 12
    spacing  = 380.0
    color    = "255 190 120 200"
    distance = 380.0
    exponent = 2
    height   = 72.0
}
DC_EveryRound(function() { DungeonCartoon.DarkLights <- {} })   // entindex -> { e, p, room }
DC_EveryRound(function() { DungeonCartoon.DarkAt <- 0.0 })

// the dark room a human is in (null: none)
function DungeonCartoon::DarkRoomOf(p)
{
    if (!("Journey" in DungeonCartoon) || DungeonCartoon.Journey == null)
        return null
    local sd = DungeonCartoon.SnapRec(p)   // (round 49: alive / team from this frame's snapshot)
    if ((sd != null) ? (!sd.sAlive || sd.sTeam != DC_HUMAN_TEAM) : (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM))
        return null
    local id = DungeonCartoon.RoomOf(p)
    local rc = DungeonCartoon.JourneyCfg.rooms
    return (id != null && (id in rc) && ("dark" in rc[id]) && rc[id].dark) ? id : null
}

function DungeonCartoon::DarkLightOff(k)
{
    if (!(k in DungeonCartoon.DarkLights))
        return
    local l = DungeonCartoon.DarkLights[k]
    delete DungeonCartoon.DarkLights[k]
    if (l.e != null && l.e.IsValid())
        l.e.Kill()
}

function DungeonCartoon::DarkThink(now)
{
    local c = DungeonCartoon.DarkCfg
    if (!c.enabled || now < DungeonCartoon.DarkAt)
        return
    DungeonCartoon.DarkAt = now + c.every
    // the humans in dark rooms, by room
    local rooms = {}
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        local id = DungeonCartoon.DarkRoomOf(p)
        if (id == null)
            continue
        if (!(id in rooms))
            rooms[id] <- []
        rooms[id].append(p)
    }
    // the bearers still in the dark keep theirs (in the same room); the rest go out
    local gone = []
    foreach (k, l in DungeonCartoon.DarkLights)
        if (l.e == null || !l.e.IsValid() || !l.p.IsValid() || DungeonCartoon.DarkRoomOf(l.p) != l.room)
            gone.append(k)
    foreach (k in gone)
        DungeonCartoon.DarkLightOff(k)
    if (rooms.len() == 0)
        return
    local n = DungeonCartoon.DarkLights.len()
    foreach (id, list in rooms)
    {
        local lit = []
        foreach (k, l in DungeonCartoon.DarkLights)
            if (l.room == id)
                lit.append(l.p)
        foreach (p in list)
        {
            if (n >= c.total || lit.len() >= c.perRoom)
                break
            if (p.entindex() in DungeonCartoon.DarkLights)
                continue
            local o = p.GetOrigin()
            local near = false
            foreach (q in lit)
                if ((q.GetOrigin() - o).LengthSqr() < c.spacing * c.spacing)
                {
                    near = true
                    break
                }
            if (near)
                continue
            local e = SpawnEntityFromTable("light_dynamic", { origin = o + Vector(0, 0, c.height), _light = c.color, brightness = c.exponent,
                                                             distance = c.distance, _inner_cone = 0, _cone = 0, pitch = -90, spotlight_radius = 0,
                                                             style = 0, spawnflags = 0 })
            if (e == null)
                continue
            EntFireByHandle(e, "SetParent", "!activator", 0.0, p, p)
            DungeonCartoon.DarkLights[p.entindex()] <- { e = e, p = p, room = id }
            lit.append(p)
            n++
        }
    }
}
