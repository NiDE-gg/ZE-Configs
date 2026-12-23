// =============================================================================
// Summons.nut - Dungeon Cartoon
//
// Skeleton minions summoned by zombie_necromancer's right-click
// (secondaryType "summon_skeletons" - see ZombieCharacters.nut and
// TrySecondaryAbility() in MapManager.nut). Called "summons" throughout so
// they don't get mixed up with the zombie_minion PLAYER role.
//
// Each summon is a script-driven NPC: a prop_dynamic_override that this file
// moves itself every DC_SUMMON_TICK seconds with SetAbsOrigin (the same way
// the projectiles and hob_cv/skullpet.nut move theirs), using TraceLine for
// the world. Nothing here needs a Hammer prefab.
//
// Orders: the necromancer commands them with Shift + E (see
// CommandSkeletons below) - ATTACK one human, GUARD a spot, FOLLOW him, or
// HUNT freely (the default: chase any human in aggroRange).
//
// Movement: there's no navmesh on this build, so like the hob_cv NPCs they
// walk straight at the nearest human. When a wall is in the way they slide
// along it until the straight path opens up (so they go around the ends of
// walls and pillars), stairs/curbs up to DC_SUMMON_STEP_HEIGHT are walked
// up, and gravity + ground snapping come from downward traces. They can NOT
// plan a route through a maze - a human sealed behind a long detour will
// leave them grinding on the wall - same limitation as every other NPC in
// this vscripts tree.
//
// Damage they take - two paths, on purpose:
//   - Human abilities (melee hitbox, arrows) call DamageSummon() directly
//     (hooked into SpawnAttackHitbox/SpawnLinearProjectile in MapManager.nut).
//   - Everything else that hurts the entity (guns, map triggers) lands on
//     the prop's own engine health, which SummonThink polls for drops.
// The engine health is deliberately set absurdly high
// (DC_SUMMON_ENGINE_HEALTH) so the engine never Break()s the prop and
// deletes it before its death animation gets to play - the real HP lives in
// scope.hp and is what actually decides death.
//
// solid = 2 (bounding box) + collisiongroup 1 (debris) is what makes them
// shootable while players still walk straight through them: debris
// collides with bullets but not with player movement, so they can't block a
// corridor or wedge a player into a wall.
//
// All the tunable numbers live in the "summon" table of the necromancer's
// role config (ZombieCharacters.nut); the constants below are shared
// movement-physics values that aren't per-role.
// =============================================================================

const DC_SUMMON_TICK          = 0.05   // seconds between thinks
const DC_SUMMON_GRAVITY       = 800.0  // units/sec^2, the engine's default sv_gravity
const DC_SUMMON_STEP_HEIGHT   = 18.0   // tallest step/curb it walks straight up - same as a player's
const DC_SUMMON_MAX_RISE      = 26.0   // most the ground may rise over one probe segment (~27 units long) - about a 43 degree slope; steeper or taller than that is a wall
const DC_SUMMON_SEG_LEN       = 27.0   // length of one ground-following probe segment
const DC_SUMMON_NAV_CLIMB     = 60.0   // how much higher than the current cell the neighbouring cell's ground may be (a ramp over one 64 unit cell)
const DC_SUMMON_SNAP_DOWN     = 12.0   // drops smaller than this are walked down instead of fallen
const DC_SUMMON_LEDGE_DROP    = 40.0   // a drop deeper than this is a LEDGE: treated as a wall, unless its route planned that drop
const DC_SUMMON_RADIUS        = 16.0   // clearance it keeps from walls
const DC_SUMMON_BODY_HEIGHT   = 64.0   // rough model height, for the wall probes
const DC_SUMMON_TURN_RATE     = 540.0  // degrees/sec
const DC_SUMMON_RETARGET_TIME  = 0.75  // seconds between checking whether its target is still detectable / looking for a new one
const DC_SUMMON_LOSE_TARGET_TIME = 2.0 // seconds out of sight before it drops its target
const DC_SUMMON_REACH_Z       = 72.0   // biggest height difference it can still hit across
// (DC_SUMMON_HIT_PADDING is in MapManager.nut - Core.nut uses it and is compiled first)
const DC_SUMMON_ENGINE_HEALTH = 100000 // see the header comment
const DC_SUMMON_FOLLOW_PROGRESS = 24.0 // must be this much closer to its target than where it hit a wall before it stops following that wall
const DC_SUMMON_FOLLOW_TIME     = 10.0 // seconds of following one wall before it tries going the other way round
const DC_SUMMON_RUN_LOOKAHEAD   = 160.0 // a clear body-wide run this long toward its target lets it stop wall-following and just run
const DC_SUMMON_NAV_CELL        = 64.0  // pathfinding grid cell size
const DC_SUMMON_NAV_BUDGET      = 10    // A* node expansions per think while a search is running...
const DC_SUMMON_NAV_TRACES      = 36    // ...but at most this many traces (a neighbour check is ~10; a cached one is free) - one think stays well under a millisecond
const DC_SUMMON_NAV_CACHE_TIME  = 15.0  // a cell-to-cell result is re-used this long (by every skeleton), then checked again (doors move)
const DC_SUMMON_SMOOTH_CHECKS   = 8     // straight-line checks spent tidying a new route at once (the rest is tidied as it walks)
const DC_SUMMON_RUN_RECHECK     = 0.25  // "can it just run at its target?" is re-used this long unless one of them moved
const DC_SUMMON_MASK            = 147467 // what blocks a skeleton's walk checks: CONTENTS_SOLID | WINDOW | GRATE | MOVEABLE | MONSTERCLIP - not players
const DC_SUMMON_NAV_MAX_NODES   = 1500  // total expansions before it settles for the best partial route
const DC_SUMMON_NAV_RANGE       = 50    // how many cells out from the start the search may reach
const DC_SUMMON_NAV_REPLAN      = 2.0   // seconds before a route is re-planned, once the target has moved on
const DC_SUMMON_NAV_REACH       = 24.0  // how close to a waypoint counts as "there"
const DC_SUMMON_NAV_MAX_DROP    = 260.0 // biggest drop it will plan a jump down
const DC_SUMMON_NAV_DROP_COST   = 128.0 // extra path cost of a drop, so it prefers stairs/ramps when there are any
const DC_SUMMON_DIRECT_RUN      = 600.0 // it only runs straight at its target (instead of following a route) if this much of the line to it is open, body-wide

DC_Keep("Summons", {}) // entindex -> { prop, ownerIdx }, alive (not dying) summons only
DC_Keep("SkeletonOrders", {}) // necromancer entindex -> his standing order (see CommandSkeletons); none = HUNT

// -----------------------------------------------------------------------
// Registry
// -----------------------------------------------------------------------

// How many summons `ownerIdx` (a player entindex) currently has out. Also
// sweeps out entries whose entity vanished without going through
// SummonDie (round cleanup, the hard-cap Kill) so they can't inflate the count.
// (round 42 - the user: "There needs to be a max limit for how many summons that can spawn also to prevent edict crash
// for bosses that have spawning mechanics") everything that walks and fights - players' summons, bosses' minions, their
// necromancers and souls, the dungeon's creatures - at most maxTotal at once (each is an edict or two). The creatures
// stop `reserve` short, so a boss's mechanics always have room; the bosses and the training dummies don't count.
DungeonCartoon.SummonCapCfg <- { maxTotal = 60, mobReserve = 16 }
function DungeonCartoon::SummonsAlive()
{
    local n = 0
    foreach (idx, e in DungeonCartoon.Summons)
        if (!("boss" in e) && !("dummy" in e) && e.prop != null && e.prop.IsValid())
            n++
    return n
}
function DungeonCartoon::SummonRoom(reserve = 0)
{
    return DungeonCartoon.SummonsAlive() < DungeonCartoon.SummonCapCfg.maxTotal - reserve
}

function DungeonCartoon::CountSummons(ownerIdx)
{
    local count = 0
    local stale = []

    foreach (idx, entry in DungeonCartoon.Summons)
    {
        if (entry.prop == null || !entry.prop.IsValid())
        {
            stale.append(idx)
            continue
        }

        if (entry.ownerIdx == ownerIdx)
            count++
    }

    foreach (idx in stale)
        delete DungeonCartoon.Summons[idx]

    return count
}

// Summons always wear the opposite skin of the zombie team, so they read as
// summons - called on spawn and whenever SetZombieSkin() flips the team's skin.
function DungeonCartoon::ApplySummonSkins()
{
    local skin = DungeonCartoon.GetInverseSkin(DungeonCartoon.ZombieSkin)

    foreach (idx, entry in DungeonCartoon.Summons)
        if (!("boss" in entry) && !("keepSkin" in entry)) // a boss (and its own minions) keep their own skin
            DungeonCartoon.ApplySkin(entry.prop, skin)
}

// -----------------------------------------------------------------------
// Damage - see the header comment for why there are two paths.
// -----------------------------------------------------------------------
// `attacker` (optional): the player who hit it - they're shown its remaining
// health in the middle of their screen.
function DungeonCartoon::DamageSummon(hSummon, damage, attacker = null)
{
    if (hSummon == null || !hSummon.IsValid())
        return

    local s = hSummon.GetScriptScope()
    // (round 41: the dungeon's creatures hunt humans only - a zombie can't hurt them)
    if (s != null && ("isMob" in s) && attacker != null && attacker.IsValid() && attacker.GetClassname() == "player" && attacker.GetTeam() != DC_HUMAN_TEAM)
        return
    if (s != null && ("isMob" in s) && ("MobBlocks" in DungeonCartoon) && DungeonCartoon.MobBlocks(s, attacker))
        return   // (round 41: a creature that shrugs it off - mist, underground, shut, stone, a shield - npcs.nut)
    if (attacker != null && attacker.IsValid() && attacker.GetClassname() == "player")
    {
        damage *= DungeonCartoon.ComboOnHit(attacker, hSummon)[0] // a power hit (Combat.nut)
        damage *= DungeonCartoon.HeroDamageMult(attacker)          // Might, Aerial Ace (Heroes.nut)
        DungeonCartoon.HeroOnHit(attacker)                         // Faith
        if ("GothBeatSummon" in DungeonCartoon)
            damage *= DungeonCartoon.GothBeatSummon(attacker, hSummon) // (2026-12-10) Nightshade's Downbeat on a dummy / boss
        if ("UndeadMult" in DungeonCartoon)
            damage *= DungeonCartoon.UndeadMult(attacker, hSummon, s)   // (round 26: the Paladin's Smite - unlockclasses.nut)
    }
    if (s != null && (("isBoss" in s) || ("isDummy" in s) || (("hp" in s) && !s.dying)))
        DungeonCartoon.HitNumber(attacker, damage)   // (round 45: what they hit for - Combat.nut)
    if (s != null && ("isBoss" in s))
    {
        DungeonCartoon.DamageBoss(hSummon, s, damage, attacker) // Bosses.nut
        return
    }
    if (s != null && ("isDummy" in s))
    {
        DungeonCartoon.DummyHit(hSummon, s, damage, attacker) // the Hall's training dummies (Journey.nut)
        return
    }
    if (s == null || !("hp" in s) || s.dying)
        return

    s.hp -= damage
    DungeonCartoon.ShowSummonHealth(s, attacker)
}

// Whether `h` is a boss's Necromancer (an NPC, not a player) - see Bosses.nut.
function DungeonCartoon::IsNpcMaster(h)
{
    if (h == null || !h.IsValid() || h.GetClassname() == "player")
        return false
    local sc = h.GetScriptScope()
    return sc != null && ("isNecro" in sc)
}

// A skeleton's blow landing: a player necromancer's skeleton hurts as him
// (no attacker - DamageIfEnemy); a boss Necromancer's hurts humans directly.
function DungeonCartoon::SummonHurt(s, victim, damage, owner)
{
    local hit = false
    if (!DungeonCartoon.IsNpcMaster(owner))
        hit = DungeonCartoon.DamageIfEnemy(victim, damage, owner)
    else
    {
        if (victim == null || !victim.IsValid() || !victim.IsAlive() || victim.GetTeam() != s.enemyTeam)
            return false
        DungeonCartoon.BossDamagePlayer(victim, damage)   // (after their armour, as any skeleton's - round 20)
        hit = true
    }
    // (round 42: a skeleton's hit annoys - a short slow, never stacking)
    if (hit && ("cfg" in s) && ("hitSlow" in s.cfg) && ("MobSlow" in DungeonCartoon) && victim.IsValid() && victim.IsAlive())
        DungeonCartoon.MobSlow(victim, s.cfg.hitSlow[0], s.cfg.hitSlow[1])
    return hit
}

// Where to measure hits from, and how much bigger than a skeleton it is: a
// boss (Bosses.nut) sits in this same list with its size in pad / hpad, so
// every human attack that hits skeletons hits bosses too.
// (round 48 - the user: "really laggy when there are several necromancers") a summon's validity, origin and hit centre,
// asked of the engine once a frame and kept on its entry - every check of every attack used to ask again. false: gone.
function DungeonCartoon::SummonAt(entry)
{
    local now = Time()
    local h = entry.prop
    if (("_at" in entry) && entry._at == now && entry._h == h)   // (the same prop: a swapped one is asked again)
        return entry._ok
    local ok = h != null && h.IsValid()
    entry._at <- now
    entry._h <- h
    entry._ok <- ok
    if (ok)
    {
        entry._org <- h.GetOrigin()
        entry._ctr <- ("hpad" in entry) ? entry._org + Vector(0, 0, entry.hpad) : h.GetCenter()
    }
    return ok
}

function DungeonCartoon::SummonHitCenter(entry)
{
    if (DungeonCartoon.SummonAt(entry))
        return entry._ctr   // (round 48: this frame's - SummonAt)
    if ("hpad" in entry)
        return entry.prop.GetOrigin() + Vector(0, 0, entry.hpad)
    return entry.prop.GetCenter()
}

// "Skeleton: 25 / 40 HP" (or "Skeleton destroyed!") for whoever just hit one.
function DungeonCartoon::ShowSummonHealth(s, attacker)
{
    if (attacker == null || !attacker.IsValid() || attacker.GetClassname() != "player" || (attacker.entindex() in DungeonCartoon.NumbersOff))
        return   // (!dc numbers - Guide.nut)

    local left  = s.hp.tointeger()
    local label = ("label" in s) ? s.label : "Skeleton" // (a boss's Necromancer: "Necromancer")
    if (left <= 0)
        DungeonCartoon.CenterMsg(attacker, label + " destroyed!")
    else
        DungeonCartoon.CenterMsg(attacker, format("%s: %d / %d HP", label, left, (("maxHp" in s) ? s.maxHp : s.cfg.health).tointeger()))
}

// Melee cylinder (same shape SpawnAttackHitbox uses for players). `touchers`
// is that hitbox's own already-hit table, so one swing only damages each
// summon once.
function DungeonCartoon::DamageSummonsInCylinder(center, width, halfHeight, damage, touchers, attacker = null)
{
    foreach (idx, entry in DungeonCartoon.Summons)
    {
        local h = entry.prop
        if (h == null || !h.IsValid() || h in touchers)
            continue

        local pad  = ("pad" in entry) ? entry.pad : 0.0
        local hpad = ("hpad" in entry) ? entry.hpad : 0.0
        local diff = DungeonCartoon.SummonHitCenter(entry) - center
        if (diff.x * diff.x + diff.y * diff.y > (width + pad) * (width + pad))
            continue
        if (fabs(diff.z) > halfHeight + hpad)
            continue

        touchers[h] <- true
        DungeonCartoon.DamageSummon(h, damage, attacker)
    }
}

// The same, for the melee box that runs from the attacker out to the tip of
// the swing (see SpawnAttackHitbox / InMeleeBox).
function DungeonCartoon::DamageSummonsInBox(start, fwd, length, width, halfHeight, damage, touchers, attacker = null)
{
    local struck = null // the last one hit, for the hit sound (or null)

    foreach (idx, entry in DungeonCartoon.Summons)
    {
        if (!DungeonCartoon.SummonAt(entry))   // (round 48: once a frame)
            continue
        local h = entry.prop
        if (h in touchers)
            continue

        local pad  = ("pad" in entry) ? entry.pad : 0.0
        local hpad = ("hpad" in entry) ? entry.hpad : 0.0
        if (!DungeonCartoon.InMeleeBox(DungeonCartoon.SummonHitCenter(entry) - start, fwd, length + pad, width + pad, halfHeight + hpad))
            continue
        if (!DungeonCartoon.ClearShot(start, DungeonCartoon.SummonHitCenter(entry)))
            continue // (behind a wall)

        touchers[h] <- true
        DungeonCartoon.DamageSummon(h, damage, attacker)
        struck = h
    }

    return struck
}

// A projectile at `pos` with `radius` of hit tolerance. Returns true if it
// hit a summon (the caller then removes the projectile).
// (round 46 - the user: "we overall need to optimize our code") anything of the Summons (skeletons, creatures, bosses)
// within r of pos at all - one look, so a projectile far from every one of them doesn't test each point of its path
// against each of them
function DungeonCartoon::SummonsNear(pos, r)
{
    local r2 = r * r
    foreach (idx, entry in DungeonCartoon.Summons)
    {
        if (!DungeonCartoon.SummonAt(entry))   // (round 48: once a frame)
            continue
        local d = entry._org - pos
        local pad = ("pad" in entry) ? entry.pad + entry.hpad : 0.0
        if (d.LengthSqr() <= (r + pad) * (r + pad))
            return true
    }
    return false
}

function DungeonCartoon::DamageSummonAt(pos, radius, damage, attacker = null)
{
    local reach = radius + DC_SUMMON_HIT_PADDING

    foreach (idx, entry in DungeonCartoon.Summons)
    {
        if (!DungeonCartoon.SummonAt(entry))   // (round 48: once a frame)
            continue
        local h = entry.prop

        if ("pad" in entry)
        {
            // a boss: a tall column, not a point
            local d = entry._ctr - pos
            if (d.x * d.x + d.y * d.y > (reach + entry.pad) * (reach + entry.pad) || fabs(d.z) > entry.hpad + reach)
                continue
        }
        else if ((entry._ctr - pos).LengthSqr() > reach * reach)
            continue

        DungeonCartoon.DamageSummon(h, damage, attacker)
        return true
    }

    return false
}

// -----------------------------------------------------------------------
// Bullets. A summon is made shootable in the engine (bounding box, debris
// collision group) but that doesn't reliably register hits from CS:S bullets
// on this build - so every gunshot a human fires (the weapon_fire event) is
// ALSO resolved here as a hitscan: a ray from the shooter's eye along their
// aim (the third-person camera's crosshair when they have one), stopped by
// walls, and damaging the nearest summon it passes through. Damage per weapon
// is an approximation of CS:S's own (a rough per-shot figure, reduced with
// range); tune it below. If the engine DOES also register a bullet on the
// same shot, SummonThink ignores the engine's damage for a moment after a
// hitscan hit so it isn't counted twice.
//   spread  = random cone (degrees) added to the aim, so it isn't perfectly accurate
//   falloff = damage is multiplied by falloff ^ (distance / 500 units)
// -----------------------------------------------------------------------
DungeonCartoon.HitscanCfg <- {
    enabled = true
    spread  = 0.8
    falloff = 0.97
    radius  = 20.0   // how wide a summon is for this purpose
    damage  = {
        glock = 25.0, usp = 34.0, p228 = 40.0, deagle = 54.0, elite = 45.0, fiveseven = 25.0,
        mac10 = 29.0, tmp = 26.0, mp5navy = 26.0, ump45 = 30.0, p90 = 26.0,
        famas = 30.0, galil = 30.0, ak47 = 36.0, m4a1 = 33.0, sg552 = 33.0, aug = 32.0, m249 = 32.0,
        scout = 75.0, awp = 115.0, g3sg1 = 80.0, sg550 = 70.0,
        m3 = 100.0, xm1014 = 80.0   // shotguns: several pellets landing at once, rolled into one figure
    }
}

function DungeonCartoon::FireHitscan(hShooter, weapon)
{
    local hc = DungeonCartoon.HitscanCfg

    if (!hc.enabled || hShooter == null || !hShooter.IsValid() || !hShooter.IsAlive() || hShooter.GetTeam() != DC_HUMAN_TEAM)
        return

    if (DungeonCartoon.Summons.len() == 0)
        return

    local name = weapon
    if (name.len() > 7 && name.slice(0, 7) == "weapon_")
        name = name.slice(7)

    if (!(name in hc.damage))
        return

    local origin = hShooter.EyePosition()
    local dir    = DungeonCartoon.GetAimDirection(hShooter)

    if (hc.spread > 0.0)
    {
        // a random tilt of up to `spread` degrees around the aim
        local ang  = hc.spread * 0.01745329
        local az   = RandomFloat(0.0, 6.2831853)
        local tilt = RandomFloat(0.0, ang)
        local ax   = fabs(dir.z) < 0.9 ? Vector(0, 0, 1) : Vector(1, 0, 0)
        local u    = Vector(dir.y * ax.z - dir.z * ax.y, dir.z * ax.x - dir.x * ax.z, dir.x * ax.y - dir.y * ax.x)
        u.Norm()
        local v    = Vector(dir.y * u.z - dir.z * u.y, dir.z * u.x - dir.x * u.z, dir.x * u.y - dir.y * u.x)
        dir = dir + u * (sin(tilt) * cos(az)) + v * (sin(tilt) * sin(az))
        dir.Norm()
    }

    local range = 4096.0
    local wallT = range * DC_TraceLine(origin, origin + dir * range, hShooter)

    local best    = null
    local bestT   = wallT
    local radSqr  = hc.radius * hc.radius

    foreach (idx, entry in DungeonCartoon.Summons)
    {
        local h = entry.prop
        if (h == null || !h.IsValid())
            continue

        // same body test as the crosshair aim-assist: the ray must pass through the skeleton's upright body
        local o  = h.GetOrigin()
        local rx = o.x - origin.x
        local ry = o.y - origin.y
        local s2 = dir.x * dir.x + dir.y * dir.y

        if (s2 < 0.0001)
            continue

        local t = (rx * dir.x + ry * dir.y) / s2
        if (t < 0.0 || t >= bestT)
            continue

        local ox = rx - dir.x * t
        local oy = ry - dir.y * t
        if (ox * ox + oy * oy > radSqr)
            continue

        local qz = origin.z + dir.z * t
        if (qz < o.z - 4.0 || qz > o.z + 72.0)
            continue

        best  = h
        bestT = t
    }

    if (best == null)
        return

    local dmg = hc.damage[name] * pow(hc.falloff, bestT / 500.0)
    DungeonCartoon.DamageSummon(best, dmg, hShooter)

    local s = best.GetScriptScope()
    if (s != null && ("hitscanAt" in s))
        s.hitscanAt = Time()
}

// -----------------------------------------------------------------------
// World probes. DC_TraceLine(start, end, ignore) returns the fraction of the
// way along the line it got before hitting something (1.0 = clear) - same
// usage as hob_cv/knight.nut and bshido/moving_npc.nut.
// -----------------------------------------------------------------------

// Height of the ground below (x, y), searching from zFrom down `drop`
// units, or null if there's nothing solid in that span.
function DungeonCartoon::SummonGroundZ(hIgnore, x, y, zFrom, drop)
{
    if (drop <= 0.0)
        return null

    DungeonCartoon.NavTraces++
    local frac = DC_TraceLine(Vector(x, y, zFrom), Vector(x, y, zFrom - drop), hIgnore)
    if (frac >= 1.0)
        return null

    return zFrom - drop * frac
}

// Whether a body can walk from (ax, ay, az) along the horizontal direction
// (dx, dy) for `len` units without hitting a wall. The probes FOLLOW THE
// GROUND: the way is cut into segments of at most DC_SUMMON_SEG_LEN, the
// ground height is sampled at the end of each, and that segment's probes
// (one per height in `heights`, per lane) run from the ground height at its
// start to the ground height at its end. So a ramp - or a stair, or a hill -
// isn't mistaken for a wall the way a fixed-height probe would (which the
// slope climbs into after a few dozen units), while a real wall is still hit,
// and so is ground that rises faster than DC_SUMMON_MAX_RISE per segment.
// `lanes`: lateral offsets in body-radius units (0 = centre, +-1 = sides).
function DungeonCartoon::SummonWalkClear(hIgnore, ax, ay, az, dx, dy, len, lanes, heights, allowDrop = false)
{
    if (len <= 0.0)
        return true

    local nseg   = ceil(len / DC_SUMMON_SEG_LEN)
    if (nseg > 8)
        nseg = 8
    local segLen = len / nseg
    local rise   = segLen
    if (rise > DC_SUMMON_MAX_RISE)
        rise = DC_SUMMON_MAX_RISE
    if (rise < DC_SUMMON_STEP_HEIGHT)
        rise = DC_SUMMON_STEP_HEIGHT

    local px = -dy * DC_SUMMON_RADIUS * 0.85
    local py =  dx * DC_SUMMON_RADIUS * 0.85

    // One box sweep per segment covers every lane and height at once (and
    // the gaps between them) - a quarter of the trace calls of the lines.
    local box = null
    if ("TraceHull" in getroottable())
    {
        local w  = 1.0
        local lo = heights[0]
        local hi = heights[0]
        foreach (lane in lanes)
            if (fabs(lane) * DC_SUMMON_RADIUS * 0.7 > w)
                w = fabs(lane) * DC_SUMMON_RADIUS * 0.7 // axis-aligned, so a bit narrower than the lanes (it's wider on diagonals)
        foreach (h in heights)
        {
            if (h < lo) lo = h
            if (h > hi) hi = h
        }
        box = [Vector(-w, -w, lo), Vector(w, w, hi)]
    }

    local sx   = ax
    local sy   = ay
    local floorZ = az

    for (local i = 1; i <= nseg; i++)
    {
        local ex = ax + dx * segLen * i
        local ey = ay + dy * segLen * i

        // Ground at the end of this segment: within `rise` above where it
        // started, or a bit further below. Nothing there is a LEDGE - as
        // good as a wall (it would walk off and end up somewhere it can't
        // climb back from), unless this is a drop its route planned
        // (allowDrop), which keeps the probes level. Ground at the very top
        // of the span means the trace started inside something solid - a
        // wall too tall to walk up.
        local top  = floorZ + rise
        local down = segLen + 24.0
        if (down < DC_SUMMON_LEDGE_DROP)
            down = DC_SUMMON_LEDGE_DROP
        local gz   = DungeonCartoon.SummonGroundZ(hIgnore, ex, ey, top, rise + down)
        local next = floorZ

        if (gz != null)
        {
            if (gz >= top - 0.5)
                return false

            next = gz
        }
        else if (!allowDrop)
        {
            return false
        }

        // Route and run checks (several lanes) also look halfway along the
        // segment, so a line clipping the corner of a drop between two
        // samples isn't taken for solid floor.
        if (!allowDrop && lanes.len() > 1 && DungeonCartoon.SummonGroundZ(hIgnore, (sx + ex) * 0.5, (sy + ey) * 0.5, top, rise + down) == null)
            return false

        if (box != null)
        {
            DungeonCartoon.NavTraces++
            local t = DC_TraceRun(Vector(sx, sy, floorZ), Vector(ex, ey, next), DC_SUMMON_MASK, hIgnore, box[0], box[1])   // (round 48: the one reused table - see DC_TraceRun)
            if ((("startsolid" in t) && t.startsolid) || (("fraction" in t) && t.fraction < 1.0) || (!("fraction" in t) && ("hit" in t) && t.hit))
                return false
        }
        else
        {
            foreach (lane in lanes)
            {
                foreach (h in heights)
                {
                    local from = Vector(sx + px * lane, sy + py * lane, floorZ + h)
                    local to   = Vector(ex + px * lane, ey + py * lane, next + h)

                    DungeonCartoon.NavTraces++
                    if (DC_TraceLine(from, to, hIgnore) < 1.0)
                        return false
                }
            }
        }

        sx   = ex
        sy   = ey
        floorZ = next
    }

    return true
}

// Whether stepping `step` units along `dir` is free of walls. The lowest
// probe sits just above step height so curbs and stairs don't count as
// walls; the other two catch anything taller. Ground-following (see
// SummonWalkClear), so a ramp isn't a wall.
function DungeonCartoon::SummonPathClear(hSummon, pos, dir, step, allowDrop = false)
{
    return DungeonCartoon.SummonWalkClear(hSummon, pos.x, pos.y, pos.z, dir.x, dir.y, step + DC_SUMMON_RADIUS,
        [0.0], [DC_SUMMON_STEP_HEIGHT + 2.0, DC_SUMMON_BODY_HEIGHT * 0.5, DC_SUMMON_BODY_HEIGHT - 4.0], allowDrop)
}

// Whether a body can run `len` units along `dir` unobstructed: three lanes
// (centre plus one to each side at just under body radius) at two heights,
// following the ground. Wider and longer-ranged than SummonPathClear's
// single-step probe - it's what lets a wall-following summon tell it can
// simply run at its target.
function DungeonCartoon::SummonRunClear(hSummon, pos, dir, len)
{
    return DungeonCartoon.SummonWalkClear(hSummon, pos.x, pos.y, pos.z, dir.x, dir.y, len,
        [0.0, 1.0, -1.0], [DC_SUMMON_STEP_HEIGHT + 2.0, DC_SUMMON_BODY_HEIGHT * 0.6])
}

// wish rotated by `degrees` around the vertical axis.
function DungeonCartoon::SummonRotate(wish, degrees)
{
    local a  = degrees * 0.01745329
    local c  = cos(a)
    local sn = sin(a)

    return Vector(wish.x * c - wish.y * sn, wish.x * sn + wish.y * c, 0)
}

// How far (horizontally) `pos` is from the summon's current target (or the
// spot it's walking to under orders), or 0.
function DungeonCartoon::SummonDistToTarget(s, pos)
{
    local t = null
    if (s.target != null && s.target.IsValid())
        t = s.target.GetOrigin()
    else if (s.moveGoal != null)
        t = s.moveGoal
    else
        return 0.0

    local dx = t.x - pos.x
    local dy = t.y - pos.y

    return sqrt(dx * dx + dy * dy)
}

// One movement step: horizontal steering toward `wish` (a unit XY vector,
// or null to stand still), then ground snapping or gravity. Returns the
// heading it actually moved along, or null if it didn't move horizontally.
//
// Steering is "straight at the target when that's open, otherwise follow
// the wall": on hitting an obstacle it turns to run along it with the wall
// on one side (followSide), hugging it round corners, and switches to
// whatever new wall it runs into - each tick it turns away from anything
// ahead and curves back toward the wall if the wall on its side ends. It
// only leaves the wall once the straight way to the target is open AND it's
// meaningfully closer to the target than where it first hit (so a wall that
// just points it back the way it came doesn't release it). If it's still
// hugging after DC_SUMMON_FOLLOW_TIME it reverses and follows the wall the
// other way round.
function DungeonCartoon::SummonMove(hSummon, s, pos, wish, dt)
{
    local heading = null
    local nx = pos.x
    local ny = pos.y

    // Following a planned route: the route already knows where the way
    // is, so a door frame or corner clipping the short forward probe is
    // handled by nudging around it, staying close to the waypoint
    // direction. Wall-following (below) picks a side at random and would
    // sometimes send it back the way it came.
    if (wish != null && s.onPath)
    {
        local step = s.cfg.speed * dt

        s.followDir = null

        if (DungeonCartoon.SummonPathClear(hSummon, pos, wish, step, s.dropOK))
        {
            heading = wish
        }
        else
        {
            foreach (off in [20.0, -20.0, 40.0, -40.0, 60.0, -60.0, 90.0, -90.0])
            {
                local d = DungeonCartoon.SummonRotate(wish, off)

                if (DungeonCartoon.SummonPathClear(hSummon, pos, d, step, s.dropOK))
                {
                    heading = d
                    break
                }
            }
        }

        if (heading != null)
        {
            nx = pos.x + heading.x * step
            ny = pos.y + heading.y * step
        }
    }
    else if (wish != null)
    {
        local step  = s.cfg.speed * dt
        local now   = Time()
        local clear = DungeonCartoon.SummonPathClear(hSummon, pos, wish, step, s.dropOK)

        if (s.followDir != null)
        {
            local dist = DungeonCartoon.SummonDistToTarget(s, pos)

            // A long, body-wide open run toward the target means it can just
            // go - no need to keep hugging the wall. Otherwise it also lets
            // go once the short-range path is open and it's beaten the
            // distance it hit the wall at.
            local open = DungeonCartoon.SummonRunClear(hSummon, pos, wish, DC_SUMMON_RUN_LOOKAHEAD)

            if (open || (clear && dist < s.followDist - DC_SUMMON_FOLLOW_PROGRESS))
            {
                s.followDir = null
            }
            else if (now > s.followUntil)
            {
                s.followSide  = -s.followSide // this way isn't working - go back the other way round
                s.followDir   = DungeonCartoon.SummonRotate(s.followDir, 180.0)
                s.followDist  = dist
                s.followUntil = now + DC_SUMMON_FOLLOW_TIME
            }
        }
        else if (!clear)
        {
            // Just hit a wall: head along it, wall on followSide's side.
            foreach (side in [s.followSide, -s.followSide])
            {
                foreach (mag in [90.0, 135.0, 45.0])
                {
                    local d = DungeonCartoon.SummonRotate(wish, -mag * side)

                    if (DungeonCartoon.SummonPathClear(hSummon, pos, d, step, s.dropOK))
                    {
                        s.followDir  = d
                        s.followSide = side
                        break
                    }
                }

                if (s.followDir != null)
                    break
            }

            if (s.followDir != null)
            {
                s.followDist  = DungeonCartoon.SummonDistToTarget(s, pos)
                s.followUntil = now + DC_SUMMON_FOLLOW_TIME
            }
        }

        if (s.followDir != null)
        {
            local h    = s.followDir
            local side = s.followSide

            // Nothing beside it any more (the wall ended or turned a
            // convex corner): curve back toward where the wall was.
            if (DungeonCartoon.SummonPathClear(hSummon, pos, DungeonCartoon.SummonRotate(h, 90.0 * side), step, s.dropOK))
            {
                local turned = DungeonCartoon.SummonRotate(h, 45.0 * side)
                if (DungeonCartoon.SummonPathClear(hSummon, pos, turned, step, s.dropOK))
                    h = turned
            }

            // Wall ahead (a corner, or a brand-new wall): turn away from
            // it until there's room - that's what makes it follow the new wall.
            if (!DungeonCartoon.SummonPathClear(hSummon, pos, h, step, s.dropOK))
            {
                local found = false

                for (local i = 0; i < 6; i++)
                {
                    h = DungeonCartoon.SummonRotate(h, -30.0 * side)

                    if (DungeonCartoon.SummonPathClear(hSummon, pos, h, step, s.dropOK))
                    {
                        found = true
                        break
                    }
                }

                if (!found)
                    h = null // boxed in - the stuck handling in SummonThink takes over
            }

            s.followDir = h
            heading     = h
        }
        else if (clear)
        {
            heading = wish
        }

        if (heading != null)
        {
            nx = pos.x + heading.x * step
            ny = pos.y + heading.y * step
        }
    }

    local nz = pos.z

    if (s.grounded)
    {
        local top = pos.z + DC_SUMMON_MAX_RISE + 4.0
        local gz  = DungeonCartoon.SummonGroundZ(hSummon, nx, ny, top, DC_SUMMON_MAX_RISE + 4.0 + DC_SUMMON_SNAP_DOWN)

        if (gz != null)
        {
            nz = gz
        }
        else
        {
            // Nothing within a step below. A small drop (a stair) it just
            // falls down; a real ledge only if its route planned the drop -
            // otherwise it stops at the edge (as if it were a wall) instead
            // of tumbling somewhere it can't climb back from.
            local deep = DungeonCartoon.SummonGroundZ(hSummon, nx, ny, top, DC_SUMMON_MAX_RISE + 4.0 + DC_SUMMON_LEDGE_DROP)
            if (deep == null && !s.dropOK && heading != null)
            {
                // Slide along the edge instead: the first turn (either way,
                // up to 90 degrees) with floor under the next step and no wall.
                local step = s.cfg.speed * dt
                local was  = heading
                nx      = pos.x
                ny      = pos.y
                heading = null
                foreach (off in [30.0, -30.0, 60.0, -60.0, 90.0, -90.0])
                {
                    local d  = DungeonCartoon.SummonRotate(was, off)
                    local tx = pos.x + d.x * step
                    local ty = pos.y + d.y * step
                    local tz = DungeonCartoon.SummonGroundZ(hSummon, tx, ty, top, DC_SUMMON_MAX_RISE + 4.0 + DC_SUMMON_SNAP_DOWN)
                    if (tz != null && tz < top - 0.5 && DungeonCartoon.SummonPathClear(hSummon, pos, d, step))
                    {
                        nx      = tx
                        ny      = ty
                        nz      = tz
                        heading = d
                        break
                    }
                }
                if (heading == null)
                    nz = pos.z
            }
            else
            {
                s.grounded = false // walked off a ledge
                s.vz       = 0.0
            }
        }
    }

    if (!s.grounded)
    {
        s.vz -= DC_SUMMON_GRAVITY * dt
        nz = pos.z + s.vz * dt

        // Probe the whole span it's about to fall through so a fast fall
        // can't skip past the floor.
        local top = pos.z + 4.0
        local gz  = DungeonCartoon.SummonGroundZ(hSummon, nx, ny, top, top - (nz - 2.0))

        if (gz != null)
        {
            nz         = gz
            s.grounded = true
            s.vz       = 0.0
        }
    }

    hSummon.SetAbsOrigin(Vector(nx, ny, nz))
    return heading
}

// Turn toward `faceVec` at DC_SUMMON_TURN_RATE instead of snapping, so
// changing headings reads as a turn rather than a twitch.
function DungeonCartoon::SummonTurn(hSummon, s, faceVec, dt)
{
    local desired = atan2(faceVec.y, faceVec.x) * 57.29578
    local diff    = desired - s.yaw

    while (diff > 180.0)
        diff -= 360.0
    while (diff < -180.0)
        diff += 360.0

    local maxTurn = DC_SUMMON_TURN_RATE * dt
    if (diff > maxTurn)
        diff = maxTurn
    else if (diff < -maxTurn)
        diff = -maxTurn

    if (diff == 0.0)
        return

    s.yaw += diff
    hSummon.SetLocalAngles(QAngle(0, s.yaw, 0))
}

// Movement anims only - the attack swing is fired separately in
// SummonAttack and falls back to whichever default anim is set here.
function DungeonCartoon::SummonSetAnim(hSummon, s, anim)
{
    if (s.anim == anim)
        return

    s.anim = anim
    hSummon.AcceptInput("SetDefaultAnimation", anim, null, null)
    hSummon.AcceptInput("SetAnimation", anim, null, null)
}

// -----------------------------------------------------------------------
// Pathfinding. There's no navmesh, so when a summon can't simply run at its
// target it runs an A* search over a temporary grid of DC_SUMMON_NAV_CELL
// cells laid out around where it's standing. A cell is walkable if there's
// ground within a step of the neighbouring cell's height, and a move
// between two cells is allowed if a body-wide bundle of TraceLines (three
// lanes, two heights) between them hits nothing - the same wall test the
// movement itself uses, so it only plans routes it can actually walk. The
// search is spread over several thinks (DC_SUMMON_NAV_BUDGET expansions
// each) so a big maze doesn't cost one big frame, the waypoints are
// smoothed by skipping any that can be reached in a straight line, and if
// the goal is unreachable it settles for the explored cell closest to it.
// -----------------------------------------------------------------------

DungeonCartoon.NavTraces <- 0  // traces the walk checks have made (what a search's budget is counted in)
DC_EveryRound(function() { DungeonCartoon.NavCache  <- {} }) // cell-to-cell step results, shared by every skeleton - see SummonNavStep

// dx, dy, cost multiplier (diagonals cost ~sqrt(2))
DungeonCartoon.NavDirs <- [
    [1, 0, 1.0], [-1, 0, 1.0], [0, 1, 1.0], [0, -1, 1.0],
    [1, 1, 1.414], [1, -1, 1.414], [-1, 1, 1.414], [-1, -1, 1.414]
]

// Whether a body can walk the straight line a -> b: three lanes (centre,
// and one to each side at just under body radius) at two heights each,
// following the ground so ramps and stairs are walkable (see SummonWalkClear).
// Only a's height matters; where the ground goes is read from the world.
function DungeonCartoon::SummonEdgeClear(hIgnore, ax, ay, az, bx, by, bz, allowDrop = false)
{
    local dx  = bx - ax
    local dy  = by - ay
    local len = sqrt(dx * dx + dy * dy)

    if (len < 0.01)
        return true

    return DungeonCartoon.SummonWalkClear(hIgnore, ax, ay, az, dx / len, dy / len, len,
        [0.0, 1.0, -1.0], [DC_SUMMON_STEP_HEIGHT + 2.0, DC_SUMMON_BODY_HEIGHT * 0.6], allowDrop)
}

// Octile-distance estimate to the goal.
function DungeonCartoon::SummonNavH(x, y, gx, gy)
{
    local dx = fabs(x - gx)
    local dy = fabs(y - gy)

    return (dx > dy) ? dx + dy * 0.414 : dy + dx * 0.414
}

function DungeonCartoon::SummonStartSearch(s, pos, goal, target)
{
    local rootKey = 100 * 1000 + 100 // cell (0, 0)
    local root    = { ix = 0, iy = 0, x = pos.x, y = pos.y, z = pos.z, g = 0.0, f = 0.0, parent = null, closed = false }

    // The grid is lined up with the world (cell centres at 32, 96, ...), so
    // every skeleton's searches share their cell-to-cell results (NavCache).
    local cell = DC_SUMMON_NAV_CELL
    local q = {
        ax       = floor(pos.x / cell) * cell + cell * 0.5
        ay       = floor(pos.y / cell) * cell + cell * 0.5
        startPos = Vector(pos.x, pos.y, pos.z)
        goal     = goal
        target   = target
        nodes    = {}
        open     = [rootKey]
        expanded = 0
        best     = rootKey
        bestH    = DungeonCartoon.SummonNavH(pos.x, pos.y, goal.x, goal.y)
    }

    q.nodes[rootKey] <- root
    s.search = q
}

// Turns the finished search into s.path (an array of waypoints). endKey is
// the goal cell, or the closest explored one if the goal was unreachable.
function DungeonCartoon::SummonFinishSearch(hSummon, s, endKey)
{
    local q = s.search
    s.search = null

    local rev = []
    local k   = endKey

    while (k != null)
    {
        local n = q.nodes[k]
        if (n.parent == null)
            break // the start cell isn't a waypoint

        rev.append(Vector(n.x, n.y, n.z))
        k = n.parent
    }

    if (rev.len() == 0)
    {
        s.path       = null
        s.nextPathAt = Time() + 1.0 // nowhere better to go - don't retry every think
        return
    }

    local path = []
    for (local r = rev.len() - 1; r >= 0; r--)
        path.append(rev[r])

    // Smooth: from each point, jump to the farthest of the next few
    // waypoints that can be walked to in a straight line.
    local smooth = []
    local cur    = q.startPos
    local at     = 0
    local checks = DC_SUMMON_SMOOTH_CHECKS
    local t0     = DungeonCartoon.NavTraces

    while (at < path.len())
    {
        local pick = at
        local top  = (at + 3 < path.len()) ? at + 3 : path.len() - 1

        for (local c = top; c > at && checks > 0 && DungeonCartoon.NavTraces - t0 < DC_SUMMON_NAV_TRACES; c--)
        {
            checks--
            if (DungeonCartoon.SummonEdgeClear(hSummon, cur.x, cur.y, cur.z, path[c].x, path[c].y, path[c].z))
            {
                pick = c
                break
            }
        }

        smooth.append(path[pick])
        cur = path[pick]
        at  = pick + 1
    }

    s.path       = smooth
    s.pathIdx    = 0
    s.pathTime   = Time()
    s.pathTarget = q.target
    s.pathGoal   = q.goal
}

// One neighbour check for the route search: from cell `n` to the cell at
// (nx, ny). Returns [its ground height, extra cost] or null if it can't go.
function DungeonCartoon::SummonNavStep(hSummon, n, nx, ny)
{
    // The same step from the same cell (at about the same height) was worked
    // out lately - by this skeleton or another: the answer's the same.
    // (positions to the nearest 8 units, heights to 16 - the start of a search
    // isn't on a cell centre, so it's keyed by where it actually is)
    local key = format("%d %d %d %d %d", (n.x / 8.0).tointeger(), (n.y / 8.0).tointeger(), (n.z / 16.0).tointeger(), (nx / 8.0).tointeger(), (ny / 8.0).tointeger())
    if (key in DungeonCartoon.NavCache)
    {
        local c = DungeonCartoon.NavCache[key]
        if (Time() < c[0])
            return c[1]
    }
    local r = DungeonCartoon.SummonNavStepWork(hSummon, n, nx, ny)
    if (DungeonCartoon.NavCache.len() > 20000)
        DungeonCartoon.NavCache = {} // (a huge map explored all over - start again)
    DungeonCartoon.NavCache[key] <- [Time() + DC_SUMMON_NAV_CACHE_TIME, r]
    return r
}

function DungeonCartoon::SummonNavStepWork(hSummon, n, nx, ny)
{
    // Floor within a step up / a small drop of the current cell...
    local climbTop = n.z + DC_SUMMON_NAV_CLIMB + 4.0
    local gz    = DungeonCartoon.SummonGroundZ(hSummon, nx, ny, climbTop, DC_SUMMON_NAV_CLIMB + 4.0 + 24.0)
    local ez    = gz // height the walk to that cell is checked at
    local extra = 0.0

    // Ground right at the top of the span = the trace started inside
    // something solid (a wall / low ceiling), not a floor.
    if (gz != null && gz >= climbTop - 0.5)
        return null

    // ...or, failing that, a bigger drop it can jump down (a ledge, a
    // pit): allowed, but costed so it only takes one when it has to.
    if (gz == null)
    {
        gz = DungeonCartoon.SummonGroundZ(hSummon, nx, ny, n.z + 4.0, DC_SUMMON_NAV_MAX_DROP + 4.0)
        if (gz == null)
            return null

        ez    = n.z // it walks out to the edge at its current height
        extra = DC_SUMMON_NAV_DROP_COST
    }

    if (!DungeonCartoon.SummonEdgeClear(hSummon, n.x, n.y, n.z, nx, ny, ez, extra > 0.0)) // (a drop step may go over the edge)
        return null

    return [gz, extra]
}

// Runs up to DC_SUMMON_NAV_BUDGET A* expansions on s.search (and at most
// DC_SUMMON_NAV_WORK fresh neighbour checks).
function DungeonCartoon::SummonStepSearch(hSummon, s)
{
    local q       = s.search
    local nodes   = q.nodes
    local goal    = q.goal
    local cell    = DC_SUMMON_NAV_CELL
    local goalSqr = (cell * 0.9) * (cell * 0.9)
    local t0      = DungeonCartoon.NavTraces

    for (local budget = DC_SUMMON_NAV_BUDGET; budget > 0; budget--)
    {
        if (DungeonCartoon.NavTraces - t0 >= DC_SUMMON_NAV_TRACES)
            return // (on with it next think)
        if (q.open.len() == 0)
        {
            DungeonCartoon.SummonFinishSearch(hSummon, s, q.best)
            return
        }

        // Lowest f in the open list (it stays small, so a scan is fine).
        local bi = 0
        for (local i = 1; i < q.open.len(); i++)
        {
            if (nodes[q.open[i]].f < nodes[q.open[bi]].f)
                bi = i
        }

        local key = q.open[bi]
        q.open.remove(bi)

        local n = nodes[key]
        n.closed = true
        q.expanded++

        local gx = n.x - goal.x
        local gy = n.y - goal.y
        if (gx * gx + gy * gy <= goalSqr && fabs(n.z - goal.z) <= DC_SUMMON_REACH_Z)
        {
            DungeonCartoon.SummonFinishSearch(hSummon, s, key)
            return
        }

        if (q.expanded >= DC_SUMMON_NAV_MAX_NODES)
        {
            DungeonCartoon.SummonFinishSearch(hSummon, s, q.best)
            return
        }

        foreach (d in DungeonCartoon.NavDirs)
        {
            if (DungeonCartoon.NavTraces - t0 >= DC_SUMMON_NAV_TRACES)
            {
                // out of budget half way through this cell: it's looked at
                // again next think (the neighbours already done are cached)
                n.closed = false
                q.open.append(key)
                q.expanded--
                return
            }

            local nix = n.ix + d[0]
            local niy = n.iy + d[1]

            if (abs(nix) > DC_SUMMON_NAV_RANGE || abs(niy) > DC_SUMMON_NAV_RANGE)
                continue

            local nk       = (nix + 100) * 1000 + (niy + 100)
            local existing = (nk in nodes) ? nodes[nk] : null

            if (existing != null && existing.closed)
                continue

            local nx = q.ax + nix * cell
            local ny = q.ay + niy * cell

            // Can it get from this cell to that one (and at what height)?
            local step = DungeonCartoon.SummonNavStep(hSummon, n, nx, ny)

            if (step == null)
                continue

            local gz    = step[0]
            local extra = step[1]

            local g2 = n.g + cell * d[2] + extra

            if (existing == null)
            {
                local h = DungeonCartoon.SummonNavH(nx, ny, goal.x, goal.y)

                nodes[nk] <- { ix = nix, iy = niy, x = nx, y = ny, z = gz, g = g2, f = g2 + h, parent = key, closed = false }
                q.open.append(nk)

                if (h < q.bestH)
                {
                    q.bestH = h
                    q.best  = nk
                }
            }
            else if (g2 < existing.g)
            {
                existing.f      = g2 + (existing.f - existing.g)
                existing.g      = g2
                existing.parent = key
                existing.z      = gz
            }
        }
    }
}

// Where the summon should head this think to get to `target`: straight at
// it when a body-wide run toward it is open, otherwise along a route from
// the pathfinder. Returns a unit XY vector, or null to stand still while
// the first route is still being worked out.
// With target null it heads for the spot `goalPos` instead (orders);
// `goalKey` tells its routes apart (a new order = a new route).
function DungeonCartoon::SummonSteer(hSummon, s, pos, target, dirToTarget, dist, now, goalPos = null, goalKey = null)
{
    if (!("runCache" in s))
    {
        s.runCache    <- null
        s.skipCheckAt <- 0.0
    }

    // Line of sight alone isn't enough (a corner can be visible but not
    // walkable), so the body-wide run has to be open too.
    s.onPath = false
    s.dropOK = false

    local runLen = (dist < DC_SUMMON_DIRECT_RUN) ? dist : DC_SUMMON_DIRECT_RUN
    local center = (target != null) ? target.GetCenter() : goalPos + Vector(0, 0, 36)
    local key    = (target != null) ? target : goalKey

    if (DungeonCartoon.SummonCanRun(hSummon, s, pos, center, key, dirToTarget, runLen, now))
    {
        s.path   = null
        s.search = null
        return dirToTarget
    }

    local tpos = (target != null) ? target.GetOrigin() : goalPos

    if (s.path != null && s.pathTarget != key)
        s.path = null

    local stale = (s.path == null)
    if (!stale && now - s.pathTime > DC_SUMMON_NAV_REPLAN)
    {
        local mx = tpos.x - s.pathGoal.x
        local my = tpos.y - s.pathGoal.y
        stale = (mx * mx + my * my > 100.0 * 100.0) // target moved off the route's end
    }

    if (stale && s.search == null && now >= s.nextPathAt)
    {
        local gz = DungeonCartoon.SummonGroundZ(hSummon, tpos.x, tpos.y, tpos.z + 16.0, 300.0)
        DungeonCartoon.SummonStartSearch(s, pos, Vector(tpos.x, tpos.y, (gz != null) ? gz : tpos.z), key)
    }

    if (s.search != null)
        DungeonCartoon.SummonStepSearch(hSummon, s)

    if (s.path != null)
    {
        // Tidying the route as it goes: now and then, if the waypoint after
        // the next one can be walked to straight, the next one is skipped.
        if (now >= s.skipCheckAt && s.pathIdx + 1 < s.path.len())
        {
            s.skipCheckAt = now + 0.3
            local w2 = s.path[s.pathIdx + 1]
            if (DungeonCartoon.SummonEdgeClear(hSummon, pos.x, pos.y, pos.z, w2.x, w2.y, w2.z))
                s.pathIdx++
        }
        while (s.pathIdx < s.path.len())
        {
            local wp = s.path[s.pathIdx]
            local dx = wp.x - pos.x
            local dy = wp.y - pos.y
            local d2 = dx * dx + dy * dy

            if (d2 > DC_SUMMON_NAV_REACH * DC_SUMMON_NAV_REACH)
            {
                local len = sqrt(d2)
                s.onPath = true // SummonMove steers this heading locally instead of wall-following
                s.dropOK = wp.z < pos.z - DC_SUMMON_LEDGE_DROP * 0.5 // the route's planned drop down to this waypoint
                return Vector(dx / len, dy / len, 0)
            }

            s.pathIdx++
        }

        s.path = null // walked the whole route; a fresh one gets planned if it still can't run at the target
    }

    if (s.search != null)
        return null // first route still being computed - wait for it

    return dirToTarget // no route to be had; head straight at it and let the wall-following cope
}

// Whether it can simply run at `center` (in sight, a body-wide run open).
// The answer is re-used for DC_SUMMON_RUN_RECHECK seconds unless it or its
// target moved - it's the costliest check a chasing skeleton makes.
function DungeonCartoon::SummonCanRun(hSummon, s, pos, center, key, dir, runLen, now)
{
    local rc = s.runCache
    if (rc != null && rc.key == key && now < rc.until)
    {
        local mx = pos.x - rc.px, my = pos.y - rc.py
        local tx = center.x - rc.tx, ty = center.y - rc.ty
        if (mx * mx + my * my < 24.0 * 24.0 && tx * tx + ty * ty < 32.0 * 32.0)
            return rc.ok
    }
    local ok = DC_TraceLine(pos + Vector(0, 0, 40), center, hSummon) >= 1.0 && DungeonCartoon.SummonRunClear(hSummon, pos, dir, runLen)
    s.runCache = { key = key, until = now + DC_SUMMON_RUN_RECHECK, ok = ok, px = pos.x, py = pos.y, tx = center.x, ty = center.y }
    return ok
}

// -----------------------------------------------------------------------
// Behaviour
// -----------------------------------------------------------------------

// Every human a sibling summon (same necromancer) is currently chasing, as
// a table keyed by player handle.
function DungeonCartoon::SummonSiblingTargets(hSummon, ownerIdx)
{
    local taken = {}

    foreach (idx, entry in DungeonCartoon.Summons)
    {
        if (entry.ownerIdx != ownerIdx || entry.prop == hSummon || !entry.prop.IsValid())
            continue

        local other = entry.prop.GetScriptScope()
        if (other != null && ("target" in other) && other.target != null)
            taken[other.target] <- true
    }

    return taken
}

// A random human within aggroRange, so a group of skeletons spreads out
// instead of all dogpiling the nearest player. Humans it can see are
// preferred over ones behind walls (it can't path around walls anyway),
// and humans its siblings are already chasing - or the one it just gave up
// on after getting stuck - are skipped, unless they're the only ones left.
// Under a FOLLOW / GUARD order only humans within `radius` of `anchor` (the
// necromancer / the spot) count.
function DungeonCartoon::SummonPickTarget(hSummon, s, pos, anchor = null, radius = 0.0)
{
    local aggroSqr = s.cfg.aggroRange * s.cfg.aggroRange
    local eye      = pos + Vector(0, 0, 40)
    local seen     = []
    local hidden   = []

    for (local h = null; h = Entities.FindByClassname(h, "player"); )
    {
        if (!h.IsValid() || !h.IsAlive() || h.GetTeam() != s.enemyTeam)
            continue

        if ((h.GetOrigin() - pos).LengthSqr() > aggroSqr)
            continue

        if (anchor != null)
        {
            local ho = h.GetOrigin()
            local ax = ho.x - anchor.x
            local ay = ho.y - anchor.y
            if (ax * ax + ay * ay > radius * radius)
                continue
        }

        if (DC_TraceLine(eye, h.GetCenter(), hSummon) < 1.0)
            hidden.append(h)
        else
            seen.append(h)
    }

    local pool = (seen.len() > 0) ? seen : hidden
    if (pool.len() == 0)
        return null

    local taken = DungeonCartoon.SummonSiblingTargets(hSummon, s.ownerIdx)
    local fresh = []
    local other = []

    foreach (h in pool)
    {
        if (h == s.avoidTarget)
            continue

        other.append(h)

        if (!(h in taken))
            fresh.append(h)
    }

    if (fresh.len() > 0)
        pool = fresh
    else if (other.len() > 0)
        pool = other

    return pool[RandomInt(0, pool.len() - 1)]
}

// -----------------------------------------------------------------------
// Barricades (Breakables.nut): a skeleton with nobody to fight breaks what
// the zombies can break - or what its necromancer sends it at.
// -----------------------------------------------------------------------
// Whether this skeleton can hurt `rec` (its necromancer's team may break it;
// a boss's skeletons don't).
function DungeonCartoon::SummonCanBreak(s, rec)
{
    local o = s.owner
    return DungeonCartoon.BreakAlive(rec) && o != null && o.IsValid() && o.GetClassname() == "player"
        && DungeonCartoon.BreakTeamCan(rec, o.GetTeam())
}

// The nearest barricade it could break, within its aggroRange (and, under a
// FOLLOW / GUARD order, within `radius` of `anchor`) - or null.
function DungeonCartoon::SummonPickBreakable(s, pos, anchor, radius)
{
    if (DungeonCartoon.Breakables.len() == 0)
        return null
    local best = null
    local bd   = s.cfg.aggroRange
    foreach (idx, rec in DungeonCartoon.Breakables)
    {
        if (!DungeonCartoon.SummonCanBreak(s, rec))
            continue
        DungeonCartoon.BreakBox(rec)
        local g = DungeonCartoon.BreakGap(rec, pos)
        if (g[0] >= bd || g[1] > 200.0)
            continue
        if (anchor != null && DungeonCartoon.BreakGap(rec, anchor)[0] > radius)
            continue
        best = rec
        bd   = g[0]
    }
    return best
}

// Where to stand to hit it: just outside its box, on the side nearest `pos`.
function DungeonCartoon::BreakApproach(rec, pos)
{
    local cx = (pos.x < rec.mn.x) ? rec.mn.x : ((pos.x > rec.mx.x) ? rec.mx.x : pos.x)
    local cy = (pos.y < rec.mn.y) ? rec.mn.y : ((pos.y > rec.mx.y) ? rec.mx.y : pos.y)
    local ox = pos.x - cx
    local oy = pos.y - cy
    local ol = sqrt(ox * ox + oy * oy)
    if (ol < 1.0)
        return Vector(pos.x, pos.y, rec.mn.z)
    local out = DC_SUMMON_RADIUS + 12.0
    return Vector(cx + ox / ol * out, cy + oy / ol * out, rec.mn.z)
}

// A swing at a barricade (the hit lands like a swing at a human - SummonThink).
function DungeonCartoon::SummonAttackBreak(hSummon, s, rec)
{
    DungeonCartoon.SummonAttack(hSummon, s, null)
    s.pendingBreak = rec
}

// The barricade his crosshair is on (one his skeletons could break), or null.
function DungeonCartoon::AimedBreakable(h, range)
{
    if (DungeonCartoon.Breakables.len() == 0)
        return null
    local eye  = h.EyePosition()
    local dir  = DungeonCartoon.GetAimDirection(h)
    dir.Norm()
    local reach = range * DC_TraceLine(eye, eye + dir * range, h) + 32.0
    foreach (idx, rec in DungeonCartoon.Breakables)
    {
        if (!DungeonCartoon.BreakAlive(rec) || !DungeonCartoon.BreakTeamCan(rec, h.GetTeam()))
            continue
        DungeonCartoon.BreakBox(rec)
        for (local d = 16.0; d <= reach; d += 16.0)
        {
            local g = DungeonCartoon.BreakGap(rec, eye + dir * d)
            if (g[0] <= 12.0 && g[1] <= 12.0)
                return rec
        }
    }
    return null
}

// Starts a swing. The damage itself lands attackHitDelay seconds later (see
// SummonThink) so it syncs with the animation instead of hitting instantly,
// and it stands still for attackLockTime so it doesn't slide through the swing.
function DungeonCartoon::SummonAttack(hSummon, s, target)
{
    local sm  = s.cfg
    local now = Time()

    s.nextAttackAt    = now + sm.attackCooldown
    s.attackLockUntil = now + sm.attackLockTime
    s.pendingHitAt    = now + sm.attackHitDelay
    s.pendingTarget   = target

    hSummon.AcceptInput("SetAnimation", sm.attackAnim, null, null)
    DungeonCartoon.PlaySummonSound("attack", hSummon, s.owner)   // (round 47: atksnd - its Necromancer's)
}

// Death, whether from damage, its lifetime running out, or its necromancer
// dying: leaves the registry immediately (so the necromancer can summon
// again right away), plays the death animation, holds the fallen pose, then
// removes the prop after deathLingerTime.
function DungeonCartoon::SummonDie(hSummon, s)
{
    if (s.dying)
        return

    s.dying = true

    if (s.regIdx in DungeonCartoon.Summons)
        delete DungeonCartoon.Summons[s.regIdx]

    local sm = s.cfg

    hSummon.AcceptInput("DisableCollision", "", null, null)
    hSummon.AcceptInput("SetDefaultAnimation", sm.deathPoseAnim, null, null) // so it stays down instead of reverting to idle
    hSummon.AcceptInput("SetAnimation", sm.deathAnim, null, null)
    DungeonCartoon.PlaySummonSound("die", hSummon, s.owner)
    DungeonCartoon.OnSummonDied(s) // Soul Harvest
    EntFireByHandle(hSummon, "Kill", "", sm.deathLingerTime, null, null)
}

function DungeonCartoon::SummonThink(hSummon)
{
    local s = hSummon.GetScriptScope()
    if (s.dying)
        return 1.0
    if (!("breakTarget" in s))
    {
        s.breakTarget   <- null // a barricade it's going for (Breakables.nut)
        s.pendingBreak  <- null
        s.nextBreakPick <- 0.0
    }

    local sm  = s.cfg
    local now = Time()
    local dt  = now - s.lastThink
    s.lastThink = now

    // Real elapsed time, not the nominal tick - the engine doesn't hit
    // DC_SUMMON_TICK exactly, and movement speed shouldn't wobble with it.
    if (dt > 0.2)
        dt = 0.2
    else if (dt < 0.01)
        dt = 0.01

    // Damage from anything hitting the entity directly (guns, map
    // triggers) shows up as a drop in engine health. The upper bound just
    // ignores a nonsense read (e.g. health suddenly reading 0) rather than
    // instantly killing it.
    local cur  = hSummon.GetHealth()
    local lost = s.lastHealth - cur
    if (lost > 0 && lost < DC_SUMMON_ENGINE_HEALTH / 2 && now - s.hitscanAt > 0.15)
        s.hp -= lost // (a bullet the hitscan already counted isn't counted again)
    s.lastHealth = cur

    local owner     = s.owner
    local ownerGone = DungeonCartoon.IsNpcMaster(owner) ? owner.GetScriptScope().dead // a boss's Necromancer: gone when it dies
        : (owner == null || !owner.IsValid() || !owner.IsAlive() || owner.GetTeam() != DC_ZOMBIE_TEAM)

    if (s.hp <= 0 || now >= s.expireAt || ownerGone)
    {
        DungeonCartoon.SummonDie(hSummon, s)
        return 1.0
    }

    local pos     = hSummon.GetOrigin()
    local wish    = null
    local faceDir = null

    s.moveGoal = null

    // Idles in place until activeAt - the short "summoning" pause after it appears.
    if (now >= s.activeAt)
    {
        local target = s.target
        if (target != null && (!target.IsValid() || !target.IsAlive() || target.GetTeam() != s.enemyTeam))
            target = null

        // The necromancer's standing order (CommandSkeletons).
        local oc     = ("orders" in sm) ? sm.orders : null
        local order  = (oc != null) ? DungeonCartoon.SkeletonOrderOf(s.ownerIdx) : null
        local mode   = (order != null) ? order.mode : "hunt"
        local anchor = null
        local radius = 0.0
        local leash  = 0.0

        local brk      = null // the barricade it's going for, if any
        local brkOrder = false
        if (mode == "attack" && ("brk" in order))
        {
            if (DungeonCartoon.BreakAlive(order.brk) && now < order.until)
            {
                brk      = order.brk // sent at it: breaks it, whoever's around
                brkOrder = true
                target   = null
            }
            else
            {
                local broke = !DungeonCartoon.BreakAlive(order.brk)
                order  = DungeonCartoon.EndAttackOrder(owner, s.ownerIdx, order, broke ? "Broken!" : "Your skeletons gave up on it")
                mode   = (order != null) ? order.mode : "hunt"
                s.nextRetarget = 0.0
            }
        }
        else if (mode == "attack")
        {
            local ft = order.target
            if (ft != null && ft.IsValid() && ft.IsAlive() && ft.GetTeam() == s.enemyTeam && now < order.until)
            {
                target     = ft // chased wherever he goes (no aggroRange, no losing sight) until the order ends
                s.lastSeen = now
            }
            else
            {
                local gaveUp = (ft != null && ft.IsValid() && ft.IsAlive() && ft.GetTeam() == s.enemyTeam)
                order  = DungeonCartoon.EndAttackOrder(owner, s.ownerIdx, order, gaveUp ? "Your skeletons gave up the chase" : "Target down")
                mode   = (order != null) ? order.mode : "hunt"
                target = null
                s.nextRetarget = 0.0
            }
        }

        if (mode == "follow")
        {
            anchor = owner.GetOrigin()
            radius = oc.followRadius
            leash  = oc.followLeash
        }
        else if (mode == "guard")
        {
            anchor = order.point
            radius = oc.guardRadius
            leash  = oc.guardLeash
        }

        // Following / guarding: a chase that's dragged the human too far
        // from the necromancer / the spot is dropped, and they head back.
        if (anchor != null && target != null)
        {
            local to = target.GetOrigin()
            local lx = to.x - anchor.x
            local ly = to.y - anchor.y
            if (lx * lx + ly * ly > leash * leash)
            {
                target         = null
                s.nextRetarget = now + DC_SUMMON_RETARGET_TIME
            }
        }

        // It keeps its target for as long as it can still detect it, and
        // drops it once it can't: out of aggroRange, or out of sight for
        // longer than DC_SUMMON_LOSE_TARGET_TIME (a corner or a short gap
        // in cover shouldn't make it give up).
        if (target != null && mode != "attack" && now >= s.nextRetarget)
        {
            local inRange = (target.GetOrigin() - pos).LengthSqr() <= sm.aggroRange * sm.aggroRange

            if (s.path != null || s.search != null || DC_TraceLine(pos + Vector(0, 0, 40), target.GetCenter(), hSummon) >= 1.0)
                s.lastSeen = now // seeing it, or having a route to it, both count as still detecting it

            if (!inRange || now - s.lastSeen > DC_SUMMON_LOSE_TARGET_TIME)
                target = null
            else
                s.nextRetarget = now + DC_SUMMON_RETARGET_TIME
        }

        if (target == null && !brkOrder && now >= s.nextRetarget)
        {
            target         = DungeonCartoon.SummonPickTarget(hSummon, s, pos, anchor, radius)
            s.lastSeen     = now
            s.nextRetarget = now + DC_SUMMON_RETARGET_TIME
        }

        s.target = target

        // Nobody to fight: a barricade the zombies can break, if there's one
        // near (a human always comes first).
        if (target != null)
            s.breakTarget = null
        else if (!brkOrder)
        {
            if (now >= s.nextBreakPick)
            {
                s.nextBreakPick = now + DC_SUMMON_RETARGET_TIME
                s.breakTarget   = DungeonCartoon.SummonPickBreakable(s, pos, anchor, radius)
            }
            if (s.breakTarget != null && !DungeonCartoon.SummonCanBreak(s, s.breakTarget))
                s.breakTarget = null
            brk = s.breakTarget
        }

        // The swing started in SummonAttack connects here, if the victim
        // is still in reach by then.
        if (s.pendingHitAt != null && now >= s.pendingHitAt)
        {
            local victim = s.pendingTarget
            local pb     = s.pendingBreak
            s.pendingHitAt  = null
            s.pendingTarget = null
            s.pendingBreak  = null

            if (pb != null && DungeonCartoon.SummonCanBreak(s, pb))
            {
                DungeonCartoon.BreakBox(pb)
                local g = DungeonCartoon.BreakGap(pb, pos)
                if (g[0] <= sm.attackRange + DC_SUMMON_RADIUS && g[1] <= DC_SUMMON_REACH_Z)
                    DungeonCartoon.DamageBreakable(pb, ("damage" in s) ? s.damage : sm.attackDamage, owner, false, hSummon.GetCenter() + hSummon.GetForwardVector() * 24.0)
            }

            if (victim != null && victim.IsValid() && victim.IsAlive())
            {
                local d = victim.GetOrigin() - pos
                if (sqrt(d.x * d.x + d.y * d.y) <= sm.attackRange + DC_SUMMON_RADIUS && fabs(d.z) <= DC_SUMMON_REACH_Z
                    && DungeonCartoon.SummonHurt(s, victim, ("damage" in s) ? s.damage : sm.attackDamage, owner))
                    DungeonCartoon.PlaySummonSound("hit", victim, owner)
            }
        }

        local attacking = (now < s.attackLockUntil)

        if (target != null)
        {
            local tpos = target.GetOrigin()
            local dx   = tpos.x - pos.x
            local dy   = tpos.y - pos.y
            local dist = sqrt(dx * dx + dy * dy)

            faceDir = (dist > 0.01) ? Vector(dx / dist, dy / dist, 0) : Vector(1, 0, 0)

            if (dist <= sm.attackRange && fabs(tpos.z - pos.z) <= DC_SUMMON_REACH_Z)
            {
                if (!attacking && now >= s.nextAttackAt)
                    DungeonCartoon.SummonAttack(hSummon, s, target)
            }
            else if (!attacking)
            {
                wish = DungeonCartoon.SummonSteer(hSummon, s, pos, target, faceDir, dist, now)
            }
        }
        else if (brk != null)
        {
            DungeonCartoon.BreakBox(brk)
            local g   = DungeonCartoon.BreakGap(brk, pos)
            local mid = DungeonCartoon.BreakMid(brk)
            local mx  = mid.x - pos.x
            local my  = mid.y - pos.y
            local md  = sqrt(mx * mx + my * my)
            faceDir = (md > 0.01) ? Vector(mx / md, my / md, 0) : Vector(1, 0, 0)

            if (g[0] <= sm.attackRange && g[1] <= DC_SUMMON_REACH_Z)
            {
                if (!attacking && now >= s.nextAttackAt)
                    DungeonCartoon.SummonAttackBreak(hSummon, s, brk)
            }
            else if (!attacking)
            {
                local spot = DungeonCartoon.BreakApproach(brk, pos)
                local sx   = spot.x - pos.x
                local sy   = spot.y - pos.y
                local sd   = sqrt(sx * sx + sy * sy)
                local dir  = (sd > 0.01) ? Vector(sx / sd, sy / sd, 0) : faceDir
                wish = DungeonCartoon.SummonSteer(hSummon, s, pos, null, dir, sd, now, spot, brk)
                if (wish == null && s.search == null)
                    wish = dir
            }
        }
        else if (anchor != null && !attacking)
        {
            // Nobody to fight: back to its place - around the necromancer
            // (each at its own slot, so they don't stack) or at the spot.
            local a    = s.slot * 1.0471976 // 60 degrees apart
            local ring = (mode == "follow") ? oc.followDist + (s.slot % 2) * 40.0 : 48.0
            local goal = Vector(anchor.x + cos(a) * ring, anchor.y + sin(a) * ring, anchor.z)

            // Its place hangs over a drop (he's standing by a ledge): stand
            // right by him instead - never go down there to reach it.
            local gz = DungeonCartoon.SummonGroundZ(hSummon, goal.x, goal.y, anchor.z + DC_SUMMON_STEP_HEIGHT + 8.0, DC_SUMMON_STEP_HEIGHT * 2.0 + 8.0)
            if (gz == null || gz >= anchor.z + DC_SUMMON_STEP_HEIGHT + 7.5)
                goal = Vector(anchor.x, anchor.y, anchor.z)
            else
                goal.z = gz

            local gx   = goal.x - pos.x
            local gy   = goal.y - pos.y
            local gd   = sqrt(gx * gx + gy * gy)

            if (gd > 40.0)
            {
                s.moveGoal = goal
                local dir  = Vector(gx / gd, gy / gd, 0)
                wish = DungeonCartoon.SummonSteer(hSummon, s, pos, null, dir, gd, now, goal, order)
                if (wish == null && s.search == null)
                    wish = dir
            }
            else if (mode == "follow")
            {
                faceDir = QAngle(0, (owner.GetClassname() == "player") ? owner.EyeAngles().y : owner.GetAngles().y, 0).Forward() // standing by him: look where he looks
                faceDir.z = 0
            }
        }
    }

    local heading = DungeonCartoon.SummonMove(hSummon, s, pos, wish, dt)

    // Face the way it's actually travelling, or at its target when standing still.
    local look = (heading != null) ? heading : faceDir
    if (look != null)
        DungeonCartoon.SummonTurn(hSummon, s, look, dt)

    // Every heading was blocked: flip the side it prefers to slide around
    // and re-pick a target, so it doesn't grind against one wall forever.
    if (wish != null && heading == null)
    {
        s.stuckTicks++

        if (s.stuckTicks >= 8 && s.onPath)
        {
            s.stuckTicks = 0
            s.path       = null // the route led into something it can't pass - plan a fresh one
            s.search     = null
            s.nextPathAt = 0.0
        }
        else if (s.stuckTicks >= 8)
        {
            s.stuckTicks   = 0
            s.followDir    = null
            s.followSide   = -s.followSide
            s.avoidTarget  = s.target // give up on this human and pick another if there is one
            s.target       = null
            s.path         = null
            s.search       = null
            s.nextRetarget = 0.0
        }
    }
    else
    {
        s.stuckTicks = 0
    }

    if (now >= s.attackLockUntil)
        DungeonCartoon.SummonSetAnim(hSummon, s, (heading != null) ? sm.runAnim : sm.idleAnim)

    return DC_SUMMON_TICK
}

// -----------------------------------------------------------------------
// Spawning
// -----------------------------------------------------------------------

// The think each skeleton runs (`self` is the skeleton - it's called on its scope).
function DungeonCartoon::SkeletonThink()
{
    return DungeonCartoon.SummonThink(self)
}

// Creates one summon at `pos` facing `yaw`, owned by hOwner. cfg is the
// necromancer's role config (its "summon" table holds every number used).
function DungeonCartoon::SpawnSummon(hOwner, cfg, pos, yaw)
{
    if (!DungeonCartoon.SummonRoom())
        return null   // (round 42: the map's full - SummonCapCfg)
    local sm = cfg.summon

    local hSummon = SpawnEntityFromTable("prop_dynamic_override", {
        origin         = pos
        angles         = Vector(0, yaw, 0)
        model          = sm.model
        solid          = 2 // bounding box - see the header comment
        collisiongroup = 1 // debris: bullets hit it, players walk through it
        health         = DC_SUMMON_ENGINE_HEALTH
    })

    if (hSummon == null)
        return null

    hSummon.SetHealth(DC_SUMMON_ENGINE_HEALTH)
    hSummon.AcceptInput("SetDefaultAnimation", sm.idleAnim, null, null)
    hSummon.AcceptInput("SetAnimation", sm.idleAnim, null, null)
    DungeonCartoon.ApplySkin(hSummon, DungeonCartoon.GetInverseSkin(DungeonCartoon.ZombieSkin))

    local now = Time()

    hSummon.ValidateScriptScope()
    local s = hSummon.GetScriptScope()
    s.owner           <- hOwner
    s.cfg             <- sm
    s.enemyTeam       <- DungeonCartoon.GetEnemyTeam(hOwner.GetTeam())
    if (DungeonCartoon.IsNpcMaster(hOwner))
        s.enemyTeam = DC_HUMAN_TEAM // a boss's Necromancer (a prop has no team to go by)
    s.regIdx          <- hSummon.entindex()
    // tougher and harder-hitting with more humans alive (the player necromancer's
    // and the Warlord's Necromancers' alike)
    local humans = DungeonCartoon.CountHumansAlive() - 1
    if (humans < 0) humans = 0
    local hm = 1.0 + (("healthPerHuman" in sm) ? sm.healthPerHuman : 0.0) * humans
    local dm = 1.0 + (("damagePerHuman" in sm) ? sm.damagePerHuman : 0.0) * humans
    if (("healthMax" in sm) && hm > sm.healthMax) hm = sm.healthMax
    if (("damageMax" in sm) && dm > sm.damageMax) dm = sm.damageMax
    s.hp              <- sm.health * hm
    s.maxHp           <- sm.health * hm
    s.damage          <- sm.attackDamage * dm
    s.lastHealth      <- DC_SUMMON_ENGINE_HEALTH
    s.dying           <- false
    s.hitscanAt       <- -10.0 // when the script-side bullet check last hit it - see FireHitscan
    s.activeAt        <- now + sm.spawnDelay
    s.expireAt        <- now + sm.spawnDelay + sm.lifetime // lifetime counts from when it starts moving
    s.lastThink       <- now
    s.ownerIdx        <- hOwner.entindex()
    s.target          <- null
    s.avoidTarget     <- null
    s.lastSeen        <- now
    s.path            <- null // waypoints from the pathfinder - see SummonSteer
    s.pathIdx         <- 0
    s.pathTime        <- 0.0
    s.pathTarget      <- null
    s.pathGoal        <- null
    s.search          <- null // A* search in progress, if any
    s.onPath          <- false // true while wish comes from following a planned route
    s.dropOK          <- false // true while heading for a waypoint the route drops down to - the only time it may step off a ledge
    s.nextPathAt      <- 0.0
    s.nextRetarget    <- 0.0
    s.nextAttackAt    <- 0.0
    s.attackLockUntil <- 0.0
    s.pendingHitAt    <- null
    s.pendingTarget   <- null
    s.grounded        <- true
    s.vz              <- 0.0
    s.yaw             <- yaw
    s.followDir       <- null // heading along the wall it's currently following, if any
    s.followSide      <- (RandomInt(0, 1) == 0) ? 1 : -1 // which side the followed wall is on (1 = left, -1 = right)
    s.followDist      <- 0.0  // distance to target when it hit the wall - it must beat this to let go
    s.followUntil     <- 0.0
    s.stuckTicks      <- 0
    s.anim            <- sm.idleAnim
    s.slot            <- DungeonCartoon.CountSummons(hOwner.entindex()) % 6 // its place around him when following (counted before it's registered)
    s.moveGoal        <- null // the spot it's walking to under orders (see SummonThink)

    s.Think <- DungeonCartoon.SkeletonThink // named, so a SCRIPT PERF WARNING says which think it was

    AddThinkToEnt(hSummon, "Think")

    DungeonCartoon.Summons[s.regIdx] <- { prop = hSummon, ownerIdx = hOwner.entindex() }

    // Hard cap in case Think ever stops running, same as the projectiles.
    EntFireByHandle(hSummon, "Kill", "", sm.spawnDelay + sm.lifetime + sm.deathLingerTime + 5.0, null, null)

    return hSummon
}

// The necromancer's right-click: fans up to summon.count skeletons out in a
// ring around them (first one straight ahead), capped at summon.maxAlive
// alive at once per necromancer. Returns how many actually spawned -
// 0 means the cap was already reached.
function DungeonCartoon::SummonSkeletons(hOwner, cfg)
{
    local sm       = cfg.summon
    local ownerIdx = hOwner.entindex()

    local room  = sm.maxAlive - DungeonCartoon.CountSummons(ownerIdx)
    local count = (sm.count < room) ? sm.count : room

    if (count <= 0)
        return 0

    local origin  = hOwner.GetOrigin()
    local chest   = origin + Vector(0, 0, 32)
    local baseYaw = hOwner.EyeAngles().y
    local spawned = 0

    for (local i = 0; i < count; i++)
    {
        local yaw = baseYaw + (360.0 / count) * i
        local a   = yaw * 0.01745329
        local dir = Vector(cos(a), sin(a), 0)

        // Pull in toward the necromancer if a wall is in the way, rather
        // than spawning a skeleton inside it.
        local reach = sm.spawnRadius
        local frac  = DC_TraceLine(chest, chest + dir * reach, hOwner)
        if (frac < 1.0)
        {
            reach = reach * frac - DC_SUMMON_RADIUS
            if (reach < 24.0)
                reach = 24.0
        }

        local x  = origin.x + dir.x * reach
        local y  = origin.y + dir.y * reach
        local gz = DungeonCartoon.SummonGroundZ(hOwner, x, y, origin.z + 48.0, 48.0 + 96.0)

        local spot = Vector(x, y, (gz != null) ? gz : origin.z)

        if (DungeonCartoon.SpawnSummon(hOwner, cfg, spot, yaw) != null)
        {
            spawned++

            // A burst of dark magic where each one rises.
            if ("spawnParticle" in sm)
                DungeonCartoon.Fx(spot + Vector(0, 0, 8), sm.spawnParticle, 1.5)
        }
    }

    return spawned
}

// -----------------------------------------------------------------------
// Cleanup
// -----------------------------------------------------------------------

// Collapses everything `ownerIdx` summoned - called from TeardownPlayer, so
// it covers the necromancer dying, disconnecting, or respawning.
function DungeonCartoon::DespawnSummonsOf(ownerIdx)
{
    if (ownerIdx in DungeonCartoon.SkeletonOrders)
        delete DungeonCartoon.SkeletonOrders[ownerIdx] // a new life starts with them hunting freely

    local doomed = []

    foreach (idx, entry in DungeonCartoon.Summons)
    {
        if (entry.ownerIdx == ownerIdx)
            doomed.append(entry)
    }

    // Collected first: SummonDie removes entries from the table being walked above.
    foreach (entry in doomed)
    {
        if (entry.prop != null && entry.prop.IsValid())
            DungeonCartoon.SummonDie(entry.prop, entry.prop.GetScriptScope())
    }
}

// Hard removal of every summon, no death animation - round start, where
// they're leftovers from the previous round.
function DungeonCartoon::KillAllSummons()
{
    foreach (idx, entry in DungeonCartoon.Summons)
    {
        if (entry.prop != null && entry.prop.IsValid() && !("dummy" in entry))   // (the training dummies are the map's)
            entry.prop.Kill()
    }

    DungeonCartoon.Summons = {}
    DungeonCartoon.SkeletonOrders = {}
    DungeonCartoon.Bosses = {} // (bosses are in the list above too)
    if ("DummySetup" in DungeonCartoon)
        DungeonCartoon.DummySetup()   // (the Hall's training dummies back in it - Journey.nut)
}

// -----------------------------------------------------------------------
// Orders - the necromancer's command key: hold Shift and press E
// -----------------------------------------------------------------------
// One click, aimed like everything else:
//   crosshair on a human      -> ATTACK: every skeleton goes after him, wherever
//                                he runs, until he's down or attackTime passes -
//                                then they go back to their previous order.
//   crosshair on a spot       -> GUARD: they walk there and fight any human who
//                                comes near it (guardRadius), returning after.
//   crosshair at his own feet -> FOLLOW: they stay around him and fight humans
//                                who come near HIM; clicking there again while
//                                they follow -> HUNT: free again (the default).
// Orders cover the skeletons he has out AND the ones he raises later, until
// he dies. Chat works too: !dc follow, !dc hunt, !dc guard (guard where he stands).

function DungeonCartoon::SkeletonOrderOf(ownerIdx)
{
    return (ownerIdx in DungeonCartoon.SkeletonOrders) ? DungeonCartoon.SkeletonOrders[ownerIdx] : null
}

function DungeonCartoon::SkeletonOrderName(o)
{
    local mode = (o != null) ? o.mode : "hunt"
    if (mode == "follow") return "FOLLOW you"
    if (mode == "guard")  return "GUARD their spot"
    if (mode == "attack") return "ATTACK"
    return "HUNT freely"
}

// The enemy his crosshair line passes closest to (within pickRadius, in
// front of whatever wall it hits), or null.
function DungeonCartoon::CommandAimTarget(hOwner, oc)
{
    local eye = hOwner.EyePosition()
    local dir = DungeonCartoon.GetAimDirection(hOwner)
    dir.Norm()

    local wallT = oc.range * DC_TraceLine(eye, eye + dir * oc.range, hOwner)
    local enemy = DungeonCartoon.GetEnemyTeam(hOwner.GetTeam())
    local best  = null
    local bestD = oc.pickRadius

    for (local h = null; h = Entities.FindByClassname(h, "player"); )
    {
        if (h == hOwner || !h.IsValid() || !h.IsAlive() || h.GetTeam() != enemy)
            continue

        local c = h.GetCenter() - eye
        local t = c.x * dir.x + c.y * dir.y + c.z * dir.z
        if (t < 0.0 || t > wallT + 48.0)
            continue

        local off = c - dir * t
        local lat = off.Length()
        if (lat < bestD)
        {
            best  = h
            bestD = lat
        }
    }

    return best
}

// Makes his skeletons drop what they're doing and follow the new order now.
function DungeonCartoon::RefreshSkeletons(ownerIdx)
{
    foreach (idx, entry in DungeonCartoon.Summons)
    {
        if (entry.ownerIdx != ownerIdx || entry.prop == null || !entry.prop.IsValid())
            continue

        local ss = entry.prop.GetScriptScope()
        if (ss == null || ss.dying)
            continue

        ss.target       = null
        ss.avoidTarget  = null
        ss.path         = null
        ss.search       = null
        ss.onPath       = false
        ss.followDir    = null
        ss.nextRetarget = 0.0
        ss.nextPathAt   = 0.0
    }
}

// An ATTACK order is over (target down / out of time): back to the order
// they had before it. Returns the order now in force (null = HUNT).
function DungeonCartoon::EndAttackOrder(hOwner, ownerIdx, o, why)
{
    local back = ("prev" in o) ? o.prev : null
    if (back != null)
        DungeonCartoon.SkeletonOrders[ownerIdx] <- back
    else if (ownerIdx in DungeonCartoon.SkeletonOrders)
        delete DungeonCartoon.SkeletonOrders[ownerIdx]

    DungeonCartoon.RefreshSkeletons(ownerIdx)
    if (hOwner != null && hOwner.IsValid() && hOwner.GetClassname() == "player") // (an NPC necromancer isn't told)
        DungeonCartoon.CenterMsg(hOwner, why + " - skeletons: " + DungeonCartoon.SkeletonOrderName(back))
    return back
}

// The command key, Shift + E (or a chat command: how = "follow" / "hunt" /
// "guard"). Does nothing for classes without skeletons.
function DungeonCartoon::CommandSkeletons(data, how = null)
{
    local cfg = data.cfg
    if (!("summon" in cfg) || !("orders" in cfg.summon))
        return false

    local h = data.player
    if (h == null || !h.IsValid() || !h.IsAlive() || data.dying)
        return false

    local oc  = cfg.summon.orders
    local now = Time()
    if (now < data.nextOrderAt)
        return false
    data.nextOrderAt = now + oc.cooldown

    local idx     = h.entindex()
    local cur     = DungeonCartoon.SkeletonOrderOf(idx)
    local curMode = (cur != null) ? cur.mode : "hunt"
    local stance  = (cur != null && cur.mode == "attack") ? cur.prev : cur // what an ATTACK falls back to
    local o       = null
    local target  = null
    local point   = null

    local brk = null
    if (how == null)
    {
        target = DungeonCartoon.CommandAimTarget(h, oc)
        if (target == null)
            brk = DungeonCartoon.AimedBreakable(h, oc.range) // (aimed at a barricade: break it)
        if (brk != null)
            how = "attack"
        else if (target == null)
        {
            point = DungeonCartoon.GetAimPoint(h, oc.range)
            local d = point - h.GetOrigin()
            if (d.x * d.x + d.y * d.y <= oc.selfRadius * oc.selfRadius && fabs(d.z) < 96.0)
                how = (curMode == "follow") ? "hunt" : "follow"
            else
                how = "guard"
        }
        else
            how = "attack"
    }
    else if (how == "guard")
        point = h.GetOrigin()

    if (how == "attack" && brk != null)
        o = { mode = "attack", target = null, brk = brk, until = now + oc.attackTime * 2.0, prev = stance }
    else if (how == "attack")
        o = { mode = "attack", target = target, until = now + oc.attackTime, prev = stance }
    else if (how == "guard")
        o = { mode = "guard", point = point }
    else if (how == "follow")
        o = { mode = "follow" }
    // "hunt": no order

    if (o != null)
        DungeonCartoon.SkeletonOrders[idx] <- o
    else if (idx in DungeonCartoon.SkeletonOrders)
        delete DungeonCartoon.SkeletonOrders[idx]

    DungeonCartoon.RefreshSkeletons(idx)

    // Show it: a mark on the human, magic on the spot / on him.
    local msg = "Skeletons: " + DungeonCartoon.SkeletonOrderName(o)
    if (how == "attack" && brk != null)
    {
        msg += " the " + brk.label
        DungeonCartoon.FlashSprite(DungeonCartoon.BreakMid(brk), oc.markSprite, oc.markScale * 2.0, oc.markTime, oc.markColor)
    }
    else if (how == "attack")
    {
        msg += " " + DungeonCartoon.PlayerName(target)
        DungeonCartoon.GlowOn(target, oc.markSprite, oc.markColor, oc.markScale, oc.markTime)
    }
    else if (how == "guard")
        DungeonCartoon.Fx(point + Vector(0, 0, 8), oc.particle, 1.5)
    else if (how == "follow")
        DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), oc.particle, 1.0)

    if (DungeonCartoon.CountSummons(idx) == 0)
        msg += " (none out - right-click raises them)"

    DungeonCartoon.CenterMsg(h, msg)
    DungeonCartoon.PlayRoleSound(cfg, "command", h)
    return true
}

// -----------------------------------------------------------------------
// Status on the necromancer's screen
// -----------------------------------------------------------------------
// While he has skeletons out, the bottom of his screen shows each one's
// health and seconds left (soonest to crumble first) and their order:
//     Skeletons (FOLLOW):  12hp 4s  |  40hp 21s  |  33hp 25s
// It's centre text (ClientPrint - never game_text), so his other centre
// messages are put on the line above it instead of replacing it (see
// CenterMsg in MapManager.nut).

::DC_SkeletonHudLower  <- function() { DungeonCartoon.MoveSkeletonHud(1) }
::DC_SkeletonHudHigher <- function() { DungeonCartoon.MoveSkeletonHud(-1) }

function DungeonCartoon::MoveSkeletonHud(delta)
{
    local oc = DungeonCartoon.Models.zombie_necromancer.summon.orders
    oc.statusLines += delta
    if (oc.statusLines < 0)
        oc.statusLines = 0
    ClientPrint(null, DC_PRINT_CHAT, "\x0766FF66Skeleton status: statusLines = " + oc.statusLines)
    foreach (idx, d in DungeonCartoon.Players)
        d.skelHudNext = 0.0
}

// "Skeletons (FOLLOW):  12hp 4s  |  40hp 21s", or null if he has none out.
function DungeonCartoon::SkeletonStatusLine(ownerIdx, now)
{
    local rows = []
    foreach (idx, entry in DungeonCartoon.Summons)
    {
        if (entry.ownerIdx != ownerIdx || entry.prop == null || !entry.prop.IsValid())
            continue

        local ss = entry.prop.GetScriptScope()
        if (ss == null || ss.dying)
            continue

        local hp   = ceil(ss.hp).tointeger()
        local left = ceil(ss.expireAt - now).tointeger()
        rows.append([(left > 0) ? left : 0, (hp > 0) ? hp : 0])
    }

    if (rows.len() == 0)
        return null

    rows.sort(function(a, b) { return a[0] <=> b[0] })

    local o    = DungeonCartoon.SkeletonOrderOf(ownerIdx)
    local mode = (o != null) ? o.mode.toupper() : "HUNT"
    local line = "Skeletons (" + mode + "):"
    foreach (i, r in rows)
    {
        if (i == 3)
            line += "\n" // six of them: two rows of three
        line += ((i == 0 || i == 3) ? "  " : "  |  ") + r[1] + "hp " + r[0] + "s"
    }
    return line
}

// From the per-player think: re-sends his status (and his latest centre
// message above it) every statusEvery seconds while he has skeletons out.
// (Also shows the health bar of any boss near them - Bosses.nut.)
function DungeonCartoon::UpdateSkeletonHud(data, now)
{
    if (DungeonCartoon.CutsceneOn)
        return // (a boss cutscene - Cutscene.nut)
    local cfg     = data.cfg
    local skel    = ("summon" in cfg) && ("orders" in cfg.summon) && cfg.summon.orders.statusHud && DungeonCartoon.PowersOn(data)
    local bossNow = DungeonCartoon.Bosses.len() > 0 || DungeonCartoon.BreakHudLive(now) // (a breakable's health bar too - Breakables.nut)
    local healer  = DungeonCartoon.TeamHudCfg.enabled && DungeonCartoon.IsHealer(cfg) && DungeonCartoon.PowersOn(data) // (teammates' health - Combat.nut)
    local bless   = ("blessings" in cfg) && DungeonCartoon.PowersOn(data)   // (the Cleric's blessing line - on its own since round 28)
    if (!skel && !bossNow && !healer && !bless)
    {
        data.skelHud = false
        return
    }

    if (now < data.skelHudNext || data.player == null || !data.player.IsValid() || !data.player.IsAlive())
        return
    data.skelHudNext = now + (skel ? cfg.summon.orders.statusEvery : (bossNow ? DungeonCartoon.BossCfg.hudEvery : DungeonCartoon.TeamHudCfg.every))

    local lines = []
    local compact = ("HudCompactFor" in DungeonCartoon) && DungeonCartoon.HudCompactFor(data.player)   // (!dc hud - round 47)
    local boss  = bossNow ? DungeonCartoon.BossStatusLines(data.player, now, compact) : null
    local brk   = bossNow ? DungeonCartoon.BreakStatusLines(data.player, now) : null
    if (boss != null)
        lines.append(boss)
    if (bossNow && (data.player.entindex() in DungeonCartoon.BossDebugFor))
    {
        local dbg = DungeonCartoon.BossDebugLines(now)   // (!dc bossdebug - Bosses.nut)
        if (dbg != null)
            lines.append(dbg)
    }
    if (brk != null)
    {
        lines.append(brk)
        boss = brk // (laid out like a boss's bar)
    }
    if (skel)
    {
        local st = DungeonCartoon.SkeletonStatusLine(data.player.entindex(), now)
        if (st != null)
            lines.append(st)
    }
    if (healer)
        lines.append(DungeonCartoon.TeamHealthLine(data))
    if ("blessings" in cfg)
        lines.append(DungeonCartoon.BlessingLine(data, now, compact)) // the Cleric (Heroes.nut)
    if (lines.len() == 0)
    {
        data.skelHud = false
        return
    }
    data.skelHud = true

    // Their latest message and the status, with `gap` empty lines between:
    // gap > 0 = message on top, status below it; gap < 0 = status on top
    // (a boss's health bar - BossCfg.hudLines), message below it.
    local gap  = (boss != null || !skel) ? DungeonCartoon.BossCfg.hudLines : cfg.summon.orders.statusLines
    local msg  = (data.hudMsg != null && now < data.hudMsgUntil) ? data.hudMsg : " " // (a space: leading blank lines can get dropped)
    local all = ""
    foreach (i, l in lines)
        all += (i ? "\n" : "") + l
    if (compact)
    {
        // (round 47 - the user's videos) 2 lines: the status on top (on one line), the message under it - no gap; one
        // line: the message FIRST (last, it got cut off a narrow screen). Core.nut Print lays it out
        if (DungeonCartoon.HudLinesFor(data.player) == 1)
            DungeonCartoon.Print(data.player, DC_PRINT_CENTER, ((msg != " ") ? msg + "\n" : "") + all)
        else
            DungeonCartoon.Print(data.player, DC_PRINT_CENTER, DungeonCartoon.CenterFlat(all, 1) + ((msg != " ") ? "\n" + msg : ""))
        return
    }
    local between = ""
    for (local i = 0; i <= ((gap < 0) ? -gap : gap); i++)
        between += "\n"
    DungeonCartoon.Print(data.player, DC_PRINT_CENTER, (gap < 0) ? all + between + msg : msg + between + all)
}
