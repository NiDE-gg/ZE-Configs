// ============================================================
// talon/wyvern/director.nut - wyvern population and pacing
//
// Wyverns are a POOL of map-placed entities (wyvN_model prop_dynamic +
// wyvN_hitbox func_breakable parented to it). No runtime spawning: a
// "spawn" is activating an offscreen pool member. The director keeps the
// number of active wyverns at the stage's population target.
//
// Population scales with the server: when the zombies are released the director counts the players
// on a team and sets the maximum to round(players / PLAYERS_FOR_MAX * MAX_WYVERNS) (MIN_WYVERNS..pool
// size; 64 players = 12). Each stage flies a share of that maximum (Talon.Map.stageShare).
//
// Map logic: logic_script talon_main -> RunScriptCode "Talon.Director.SetStage(2)"
// Console:   script Talon.Director.SetPopulation(3)        (this stage, until the next SetStage)
//            script Talon.Director.SetMaxPopulation(12)    (override the player-count maximum; 0 = back to counting)
// ============================================================

::Talon.Director <- {
    wyverns = []
    population = 0
    maxPopulation = 2     // from the player count (see header)
    roundPlayers = 0      // players on a team when counted (round start / zombie release)
    maxOverride = 0
    popCounted = false    // counted at zombie release this round
    roundOver = false     // round_end seen: no new looping sounds (the restart would orphan them)
    stage = 1
    nextNodeDraw = 0.0
    nextPopulation = 0.0
    targetCooldown = {}   // player entindex -> time they can be targeted again
    perchOwner = {}       // perch index -> wyvern id
    pathCache = {}        // "node|node" -> highest ground on the way (brain.nut NodePathNeedZ)
    lastCall = 0.0
    carriedSet = {}       // player entindex -> true while carried
    roundStart = 0.0
    lastTick = 0.0
}

// Named think functions (NiDE log audit 13/12/2026). The thinks were anonymous closures, which SCRIPT PERF WARNING
// reports as "<lambda or free run script>" (24 882 of the 25 084 warnings of the 12/12 play): with a name, a warning
// says which creature ran long. Declared in this file's scope, then copied to the root table for dragon.nut,
// drake.nut and drake_stand.nut. The engine calls a think with the entity's scope as `this`, so TalonWyvern is
// found there, as it was by the closures.
function TalonWyvernThink() { return TalonWyvern.Think() }
function TalonGuardianThink() { return TalonWyvern.Think() }
function TalonDrakeAddThink() { return TalonWyvern.Think() }
function TalonDrakeBossThink() { return Talon.Drake.Think() }
function TalonDirectorTick() { return Talon.Director.Tick() }
::TalonWyvernThink <- TalonWyvernThink
::TalonGuardianThink <- TalonGuardianThink
::TalonDrakeAddThink <- TalonDrakeAddThink
::TalonDrakeBossThink <- TalonDrakeBossThink
::TalonDirectorTick <- TalonDirectorTick

// The warm-up round (mapper 2026-10-10: Relay_Level1 -> RunScriptCode Talon.Director.Warmup()): the creatures stay
// "stale" - they fly, patrol and perch as scenery but never attack. This round only (Init clears it).
::Talon.Director.warmup <- false
::Talon.Director.Warmup <- function()
{
    warmup = true
    Talon.Util.Log("warm-up round: the creatures fly but never attack")
}

::Talon.Director.Init <- function(scriptEnt)
{
    warmup = false
    wyverns = []
    targetCooldown = {}
    perchOwner = {}
    pathCache = {}
    carriedSet = {}
    roundStart = Time()
    Talon.Pacing.Reset()
    Talon.Pack.Reset()
    lastTick = Time()
    Talon.Fire.Reset()
    Talon.Moments.Reset()
    Talon.Cine.RoundStart()            // the film pass on everyone, the bars out (talon_letterbox.nut CinematicOn)
    Talon.Items.Reset()                // the humans' items: uses, clouds, walls, slows
    Talon.Route.ResetMemory()          // every human back at the start of the route
    Talon.Crumbs.Reset()               // no trails from last round
    Talon.Seals.Reset()
    Talon.Holds.Init()
    Talon.Holds.LoadLethal()            // talon_lethal_<n> markers, if the map has any
    Talon.Fire.Precache()
    Talon.Sound.Precache()
    lastCall = 0.0
    for (local n = 1; n <= 16; n++)
    {
        local model = Entities.FindByName(null, "wyv" + n + "_model")
        if (model == null) break
        local hitbox = Entities.FindByName(null, "wyv" + n + "_hitbox")
        if (hitbox == null)
        {
            Talon.Util.Log("wyv" + n + "_model has no wyv" + n + "_hitbox - skipped")
            continue
        }
        // players walk through the hitbox; bullets (traced as COLLISION_GROUP_NONE) still hit it:
        // in CGameRules::ShouldCollide, DEBRIS collides with NONE but not with PLAYER_MOVEMENT
        hitbox.SetCollisionGroup(1)     // COLLISION_GROUP_DEBRIS
        if (n == 1) Talon.Util.Log("hitbox collision group -> " + hitbox.GetCollisionGroup() + " (1 = debris: no player collision)")
        local w = Talon.Wyvern(n, model, hitbox)
        wyverns.append(w)
        model.ValidateScriptScope()
        model.GetScriptScope().TalonWyvern <- w
        model.GetScriptScope().TalonThink <- ::TalonWyvernThink
        AddThinkToEnt(model, "TalonThink")
    }
    FindGaps()
    Talon.PerchExits.Check()                      // perch.nut: perches with no way out are never used
    roundOver = false
    popCounted = false
    CountPlayers("round start")       // provisional; recounted when the zombies are released
    SetStage(1)
    Talon.Guardians.Init()                        // dragon.nut: the guardian dragons + their guard zones
    Talon.Drake.Init()                            // drake.nut: the end boss (waits for Talon.Drake.Start())
    Talon.Bridge.Init()                           // bridge.nut: the bridge rush (waits for BridgeRush(true))
    local all = []
    foreach (w in wyverns) all.append(w)
    foreach (d in Talon.Guardians.dragons) all.append(d)
    Talon.Damage.Install(scriptEnt, all)          // shooter attribution (grudges, overwatch)
    scriptEnt.ValidateScriptScope()
    scriptEnt.GetScriptScope().TalonDirectorThink <- ::TalonDirectorTick
    AddThinkToEnt(scriptEnt, "TalonDirectorThink")
    Talon.Util.Log("director: " + wyverns.len() + " wyverns in pool, population " + population)
}

// Mapper-marked openings: info_target named talon_gap* at the centre of the opening, yaw = the axis to fly
// through (either way). Each is checked against the real geometry: the wing span (with the clipping
// slack) must clear the opening along its axis, else it is skipped with a warning.
::Talon.Director.FindGaps <- function()
{
    local T = Talon.Tuning
    Talon.Map.gaps <- []
    if (wyverns.len() == 0) return
    local probe = wyverns[0].body
    local e = null
    while ((e = Entities.FindByName(e, "talon_gap*")) != null)
    {
        local yaw = e.GetAngles().y
        local o = e.GetOrigin()
        local back = o - Talon.Util.YawVector(yaw) * 300.0
        local fits = probe.GapFits(Vector(back.x, back.y, o.z - 70.0), yaw, 600.0)      // feet ~70 below the centre
        Talon.Map.gaps.append({ name = e.GetName(), pos = Vector(o.x, o.y, o.z - 70.0), yaw = yaw, fits = fits })
        Talon.Util.Log(format("gap %s at %s yaw %.0f: %s", e.GetName(), o.tostring(), yaw,
            fits ? "fits" : "TOO SMALL for the wing span - skipped (widen it or lower THREAD_CLIP_TOLERANCE's demand)"))
    }
}

// round_end (core/damage.nut listener): stop every loop before the restart deletes the entities
// they play on - a looping sound on a deleted entity never stops.
::Talon.Director.OnRoundEnd <- function(params = null)
{
    if (!roundOver) Talon.Pacing.AdaptRoundEnd(params)        // adaptive difficulty: the next round's level
    if (!roundOver && Talon.Tuning.TELEMETRY) { Talon.Pacing.TelemetryHumans(); Talon.Pacing.TelemetryLine("end") }
    roundOver = true
    Talon.Cine.Stop()                  // views back before the round's cleanup (never a camera in use)
    Talon.Fire.StopAll()
    Talon.Moments.EmbersOff()          // the arena's embers die out
    Talon.Items.Reset()                // slowed zombies back to full speed
    Talon.Holds.RestoreAllNames()      // nobody keeps the carried name into the next round
    Talon.Seals.Reset()                // seal carriers back to full speed
    if ("Drake" in Talon) { Talon.Drake.TickSlowed(Time(), true); Talon.Drake.cracks = [] }   // (his roar's slow; pending cracks)
    foreach (w in wyverns) { w.SetBreath(false); w.SetWings(false) }
    if ("Guardians" in Talon) foreach (d in Talon.Guardians.dragons) { d.SetBreath(false); d.SetWings(false) }
    if (Talon.DEBUG) Talon.Util.Log("round end: loops stopped")
}

::Talon.Director.CountPlayers <- function(why)
{
    local T = Talon.Tuning
    local n = 0
    local p = null
    while ((p = Entities.FindByClassname(p, "player")) != null)
        if (p.GetTeam() == 2 || p.GetTeam() == 3) n++
    local m = (maxOverride > 0) ? maxOverride : (n * T.MAX_WYVERNS / T.PLAYERS_FOR_MAX.tofloat() + 0.5).tointeger()
    if (m < T.MIN_WYVERNS) m = T.MIN_WYVERNS
    if (m > T.MAX_WYVERNS && maxOverride == 0) m = T.MAX_WYVERNS
    if (m > wyverns.len() && wyverns.len() > 0) m = wyverns.len()
    maxPopulation = m
    roundPlayers = n
    Talon.Util.Log(format("population: %d players (%s) -> up to %d wyverns%s", n, why, m, (maxOverride > 0) ? " (override)" : ""))
}

// "Spare the last k humans" (no grabs / no lethal drops) only in rounds that started with more than
// k + 2 players: in a small test round it would switch the attack off for good.
::Talon.Director.Protects <- function(k)
{
    return roundPlayers > k + 2 && Talon.Util.HumansAlive().len() <= k
}

::Talon.Director.SetStage <- function(n)
{
    stage = n
    local table = Talon.Map.stageShare
    local share = (n in table) ? table[n] : table[table.len()]
    population = (maxPopulation * share + 0.5).tointeger()
    if (population < Talon.Tuning.MIN_WYVERNS) population = Talon.Tuning.MIN_WYVERNS
    if (population > maxPopulation) population = maxPopulation
}

::Talon.Director.SetMaxPopulation <- function(n)
{
    maxOverride = n
    CountPlayers("override")
    SetStage(stage)
    Talon.Util.Log("population -> " + population + " (stage " + stage + ")")
}

::Talon.Director.SetPopulation <- function(n)
{
    population = n
    Talon.Util.Log("population -> " + n)
}

::Talon.Director.RetreatAll <- function()
{
    foreach (w in wyverns)
        if (w.state == Talon.WyvernState.PATROL || w.state == Talon.WyvernState.ENTER) w.Retreat()
}

// Patrol calls: at most one every CALL_SPACING seconds across all wyverns.
::Talon.Director.MayCall <- function()
{
    if (Time() - lastCall < Talon.Tuning.CALL_SPACING) return false
    lastCall = Time()
    return true
}

::Talon.Director.IsCarried <- function(p) { return p.entindex() in carriedSet }
// by entity index (critic r1 M2: never call methods on a possibly-disconnected player handle)
::Talon.Director.SetCarried <- function(idx, on, ent = null)
{
    if (idx < 0) return
    Talon.Pacing.MarkCreatureHit(idx)              // caught / dropped: a death soon after is the creature's doing
    if (on) carriedSet[idx] <- true; else if (idx in carriedSet) delete carriedSet[idx]
    if (on) Talon.Holds.MarkCarried(ent); else Talon.Holds.UnmarkCarried(ent)     // the carried name (anti-skip filters)
}
::Talon.Director.grabsActive <- function()
{
    local n = 0
    foreach (w in wyverns) if (w.state == Talon.WyvernState.GRAB) n++
    if ("Guardians" in Talon) foreach (d in Talon.Guardians.dragons) if (d.state == Talon.WyvernState.SWEEP) n++
    return n
}

::Talon.Director.PerchFree <- function(i) { return !(i in perchOwner) }
::Talon.Director.ClaimPerch <- function(i, w) { perchOwner[i] <- w.id }
::Talon.Director.ReleasePerch <- function(i) { if (i in perchOwner) delete perchOwner[i] }

// A wyvern asks to attack. Returns a target player or null.
// Limits: pacing (spawn grace, breather, phase attacker cap), per-player cooldown, range, line of sight.
// May `w` start an attack now? (pacing, the attacker cap, a slot kept for a pack partner)
::Talon.Director.MayAttack <- function(w)
{
    if (warmup || roundOver) return false                     // the warm-up round: stale; the round is over
    if (!Talon.Pacing.AttacksAllowed()) return false         // spawn grace / breather / quiet beat
    if (Talon.Cine.playing && !Talon.Cine.preview) return false   // the intro is playing (cine.nut)
    local attacking = 0
    foreach (o in wyverns) if (o.IsAttacking()) attacking++
    local cap = Talon.Pacing.MaxAttackers()
    if (attacking >= cap) return false
    if (Talon.Pack.ReservesSlot(w) && attacking + 1 >= cap) return false     // kept for a pack play's partner
    return true
}

::Talon.Director.RequestAttack <- function(w)
{
    local T = Talon.Tuning
    if (!MayAttack(w)) return null
    local now = Time()
    local eye = w.body.pos + Vector(0, 0, 60)
    if (Talon.Bridge.active) return Talon.Bridge.Target(w, eye)          // the rush: the bridge, then near it
    // a grudge, then a pack play's target, ignore the per-player cooldown
    local preferred = Talon.Pack.PartnerTargets(w)
    local g = w.GrudgeTarget()
    if (g != null) preferred.insert(0, g)
    foreach (h in preferred)
    {
        if (Talon.Items.Hidden(h)) continue                                // in a sand veil (items.nut)
        if (!w.isAdd && Talon.Drake.FightNear(h.GetOrigin())) continue     // Drake's fight is his (mapper 2026-10-12)
        local hp = h.GetOrigin() + Vector(0, 0, 48)
        if ((hp - eye).Length() > T.ATTACK_RANGE || Talon.Util.Trace(eye, hp, w.hitbox) < 0.97) continue
        targetCooldown[h.entindex()] <- now + T.TARGET_COOLDOWN
        return h
    }
    if (Talon.Pack.PartnerWaits(w)) return null
    if (g != null) return null      // a grudge holder hunts THAT player first: it waits for a sight line (the grudge expires)
    local choices = []
    foreach (h in Talon.Util.HumansAlive())
    {
        local idx = h.entindex()
        if ((idx in targetCooldown) && now < targetCooldown[idx]) continue
        if (Talon.Items.Hidden(h)) continue
        if (!w.isAdd && Talon.Drake.FightNear(h.GetOrigin())) continue     // Drake's fight is his (mapper 2026-10-12)
        local hp = h.GetOrigin() + Vector(0, 0, 48)
        if ((hp - eye).Length() > T.ATTACK_RANGE) continue
        if (Talon.Util.Trace(eye, hp, w.hitbox) < 0.97) continue
        choices.append(h)
    }
    if (choices.len() == 0) return null
    local t = PickTarget(w, choices)
    targetCooldown[t.entindex()] <- now + T.TARGET_COOLDOWN
    return t
}

// Of the possible targets (mapper 2026-10-10): preferably one nobody else is attacking (nor within ATTACK_SPREAD_RADIUS
// of such a target - two creatures on one spot read as a dogpile), weighted ATTACK_FRONT_WEIGHT toward humans who have
// this creature in front of them (most attacks can be seen coming; the rest screech - brain.nut WarnIfBehind).
::Talon.Director.PickTarget <- function(w, choices)
{
    local T = Talon.Tuning
    local taken = []
    foreach (o in wyverns) if (o != w && o.IsAttacking() && o.target != null && o.target.IsValid()) taken.append(o.target.GetOrigin())
    if ("Guardians" in Talon) foreach (d in Talon.Guardians.dragons) if (d.IsAttacking() && d.target != null && d.target.IsValid()) taken.append(d.target.GetOrigin())
    if (taken.len() > 0)
    {
        local free = []
        foreach (h in choices)
        {
            local ok = true
            foreach (q in taken) if (Talon.Util.Dist2D(h.GetOrigin(), q) < T.ATTACK_SPREAD_RADIUS) { ok = false; break }
            if (ok) free.append(h)
        }
        if (free.len() > 0) { if (free.len() < choices.len()) spreadPicks++; choices = free }
    }
    local total = 0.0, ws = []
    local all = Talon.Util.HumansAlive()
    foreach (h in choices)
    {
        local x = InFront(h, w.body.pos, T.ATTACK_FRONT_ANGLE) ? T.ATTACK_FRONT_WEIGHT : 1.0
        // (mapper 2026-10-14) a straggler - nobody else within GROUP_RADIUS - and a camper weigh more
        local alone = true
        foreach (o in all) if (o != h && (o.GetOrigin() - h.GetOrigin()).Length() < T.GROUP_RADIUS) { alone = false; break }
        if (alone) x *= T.ATTACK_STRAGGLER_WEIGHT
        if (Talon.Pacing.IsCamper(h)) x *= T.ATTACK_CAMPER_WEIGHT
        if (T.ATTACK_FRONTRUNNER_WEIGHT != 1.0 && IsFrontRunner(h)) x *= T.ATTACK_FRONTRUNNER_WEIGHT
        ws.append(x); total += x
    }
    local r = RandomFloat(0.0, total)
    foreach (i, h in choices) { r -= ws[i]; if (r <= 0.0) return h }
    return choices[choices.len() - 1]
}
::Talon.Director.spreadPicks <- 0
// HuntNode's outcomes (brain.nut): asks, points found, rounds with none, and each refusal by kind
::Talon.HuntStats <- { ask = 0, found = 0, none = 0, nohuman = 0, bounds = 0, field = 0, crowded = 0, ridge = 0, lifted = 0, high = 0, picks = 0, sky = 0, overhead = 0, overheadNone = 0 }

// Front-runners (mapper 2026-10-14): route progress ATTACK_FRONT_GAP or more ahead of the humans' median - rushing ahead /
// holding the next door. Worked out at most once a second (no route: nobody). They draw more attacks (PickTarget) but
// no grabs (grab.nut BeginGrab hands a grab on to another human): moving fast into new ground, grabs on them failed.
::Talon.Director.frontAt <- -1.0
::Talon.Director.front <- {}
::Talon.Director.IsFrontRunner <- function(h)
{
    local now = Time()
    if (now - frontAt >= 1.0)
    {
        frontAt = now
        front = {}
        if (("Route" in Talon) && ("Progress" in Talon.Route))
        {
            local prog = {}, ps = []
            // (no memory: the per-human reading belongs to the crumbs / drops - not moved by this)
            foreach (q in Talon.Util.HumansAlive()) { local s = Talon.Route.Progress(q.GetOrigin(), null, null); if (s != null) { prog[q.entindex()] <- s; ps.append(s) } }
            if (ps.len() >= 3)
            {
                ps.sort()
                local med = ps[ps.len() / 2]
                foreach (idx, s in prog) if (s >= med + Talon.Tuning.ATTACK_FRONT_GAP) front[idx] <- true
            }
        }
    }
    return h.entindex() in front
}

// Is p within `ang` degrees (2D, half angle) of human h's view?
::Talon.Director.InFront <- function(h, p, ang)
{
    local f = h.EyeAngles().Forward()
    local d = p - h.GetOrigin()
    local f2 = Vector(f.x, f.y, 0.0), d2 = Vector(d.x, d.y, 0.0)
    local a = f2.Length() * d2.Length()
    if (a < 0.001) return true
    return f2.Dot(d2) / a >= cos(ang / 57.29578)
}

::Talon.Director.tickErrors <- 0
::Talon.Director.sectionErrors <- {}
::Talon.Director.Tick <- function()
{
    try { return TickInner() }
    catch (e)
    {
        tickErrors++
        if (tickErrors <= 3) Talon.Util.Log("SCRIPT ERROR director: " + e)
        return 0.5
    }
}

// One part of the tick: an error in it is logged (3 times per part) and the other parts still run (critic 2026-10-10:
// with one try around the whole tick, a part throwing every tick skipped everything after it - the Fire Ward's filter
// removal included - for the rest of the round).
::Talon.Director.Safe <- function(name, t, fn, arg = null)
{
    try { if (arg == null) t[fn].call(t); else t[fn].call(t, arg) }
    catch (e)
    {
        tickErrors++
        local n = (name in sectionErrors) ? sectionErrors[name] + 1 : 1
        sectionErrors[name] <- n
        if (n <= 3) Talon.Util.Log("SCRIPT ERROR director " + name + ": " + e)
    }
}

::Talon.Director.TickInner <- function()
{
    local now = Time()
    // the round is over: nothing more is put on anyone - seal slows, items, carried names (critic 2026-10-10: a seal
    // slow re-applied after round_end outlived the restart, which rebuilds these tables)
    if (roundOver) { lastTick = now; return 0.5 }
    Safe("ward", Talon.Items, "UpdateAuras")          // first: the Fire Ward's filter comes off the moment it should
    Safe("holds", Talon.Holds, "Tick")                 // carried names coming back
    Safe("telemetry", Talon.Pacing, "TelemetryFlush")  // the round's telemetry file, at most every TELEMETRY_FLUSH s
    Safe("seals", Talon.Seals, "Tick")                 // seal carriers: slowed, no fall damage
    Safe("crumbs", Talon.Crumbs, "Tick")               // breadcrumbs for the grab drops
    Safe("items", Talon.Items, "Tick", 0.1)            // the humans' items (springs, flares, veils, quicksand, barricades)
    Safe("move", Talon.Move, "Tick", Time())         // the humans' 10 Hz history (core/movepredict.nut)
    Safe("effects", Talon.Effects, "Tick", Time())     // the extra particles: seal carriers, sand trickles, sea spray
    Safe("pacing", Talon.Pacing, "Tick", now - lastTick)
    if (Talon.Pacing.released && !popCounted)
    {
        popCounted = true
        CountPlayers("zombies released")
        SetStage(stage)
    }
    Safe("pack", Talon.Pack, "Tick", now)
    Safe("guardians", Talon.Guardians, "Tick", now)
    Safe("bridge", Talon.Bridge, "Tick", now)
    lastTick = now
    Safe("fire", Talon.Fire, "Tick")
    if (Time() < nextPopulation) return 0.1
    nextPopulation = Time() + 0.5
    local active = 0
    foreach (w in wyverns) if (w.IsActive() && !w.isAdd) active++       // Drake's adds are his, not the population's
    local population = Talon.Bridge.active ? Talon.Bridge.Population() : this.population     // the rush sets its own
    if (active < population)
    {
        // a wyvern holding a grudge gets the slot back (else a fresh pool member would take it and the
        // grudge would never return); the slot waits for it while it is still cooling down
        local grudger = null
        foreach (w in wyverns)
            if (w.state == Talon.WyvernState.OFFSCREEN && !w.isAdd && w.readyAt < 1.0e8 && Talon.Util.HumanByIndex(w.grudgeIdx) != null) { grudger = w; break }
        if (grudger != null) { if (grudger.IsReady()) grudger.Enter() }
        else foreach (w in wyverns)
        {
            // (a slot never waits on a wyvern parked for the round - critic r3 H1; Drake re-enters his own adds)
            if (!w.isAdd && w.IsReady()) { w.Enter(); break }  // one per tick keeps entries staggered
        }
    }
    else if (active > population)
    {
        foreach (w in wyverns)
        {
            if (w.state == Talon.WyvernState.PATROL && !w.isAdd) { w.Retreat(); break }
        }
    }

    if (Talon.DEBUG && Time() >= nextNodeDraw)
    {
        nextNodeDraw = Time() + 1.0
        local b = Vector(24, 24, 24)
        foreach (n in Talon.Map.sky) DebugDrawBox(n, b * -1.0, b, 0, 255, 0, 40, 1.05)
        foreach (n in Talon.Map.entries) DebugDrawBox(n, b * -1.0, b, 0, 120, 255, 40, 1.05)
        local P = Talon.Pacing
        DebugDrawText(Vector(0, 0, Talon.Map.maxZ - 200.0), format("PACING %s  pressure %.2f  beat %s%s", P.phase, P.pressure,
            P.beat, P.released ? "" : "  (spawn grace)"), false, 1.05)
    }
    return 0.1
}

// the bridge rush (bridge.nut): true = start (after the fourth seal), false = end by hand (it also ends by itself)
::Talon.Director.BridgeRush <- function(on) { if (on) Talon.Bridge.Start(); else Talon.Bridge.Stop("ended by the map") }
