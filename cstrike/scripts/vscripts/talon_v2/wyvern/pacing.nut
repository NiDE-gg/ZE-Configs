// ============================================================
// talon/wyvern/pacing.nut - pacing director + situational attack choice
//
// PACING (Left 4 Dead style). `pressure` rises when humans lose health (wyverns OR zombies -
// if the horde is already hammering them, the sky eases off) and spikes on a human death;
// it decays over time. Phases:
//   BUILD  - attacks as normal, 1 attacker at a time
//   PEAK   - 2 attackers, half cooldowns; entered at PEAK_PRESSURE or after BUILD_MAX_SECONDS
//   RELAX  - no new attacks (wyverns circle and call); ends when pressure is low and the
//            minimum breather time has passed
// Map beats (logic_relay -> RunScriptCode on talon_main):
//   Talon.Director.SetBeat("quiet")  no attacks until "auto" (doors, cutscenes)
//   Talon.Director.SetBeat("peak")   peak until "auto" (holds, defence events)
//   Talon.Director.SetBeat("auto")   back to the pressure-driven cycle
//   Talon.Director.ZombiesReleased() attacks allowed (else: first zombie seen / SPAWN_GRACE)
//
// ATTACK CHOICE. Every feasible attack is scored from the target's situation (alone -> grab,
// group in the open -> strafe, dug in -> hover, far below under open sky -> stoop, perch near ->
// perch), minus a repeat penalty (this wyvern's last attack, the pack's recent ones); a weighted
// random pick keeps it from being predictable. If the chosen attack can't start, the next best.
// ============================================================

::Talon.Pacing <- {
    phase = "BUILD"
    phaseStart = 0.0
    pressure = 0.0
    beat = "auto"
    released = false
    tAtStart = null     // living Ts on the first tick (null = not looked yet)
    teams = {}          // player entindex -> team last tick (living players)
    lastHealth = {}     // player entindex -> health last tick
    trail = {}          // player entindex -> [[time, pos], ...] (stationary detection)
    recentAttacks = []  // pack-wide, most recent last
    nextSample = 0.0
    telemetryAt = 0.0   // round telemetry (TelemetryHumans): next sample
    telemetry = null    // this round's lines (written to scriptdata/talon_telemetry_NNN.txt)
    telemetryFile = null
}

// ---------- round telemetry (mapper 2026-10-07: calibrate the director from real rounds, not the simulator) ----------
// One file per round in the game's scriptdata folder (StringToFile), the last 100 rounds kept via a counter file;
// rewritten on every event (a crash / map change keeps what was there). Also printed (TALON TELEMETRY ...).
// Lines: "t <round s> <kind> ...": round, infection, death (x y z, route progress, humans alive), humans (alive,
// route progress back / median / front), end.
::Talon.Pacing.TelemetryStart <- function()
{
    telemetry = null
    telemetryFile = null
    if (!Talon.Tuning.TELEMETRY || !("StringToFile" in getroottable())) return
    local n = 0
    try { local s = FileToString("talon_telemetry_index.txt"); if (s != null && s != "") n = s.tointeger() + 1 } catch (e) {}
    n = n % 100
    try { StringToFile("talon_telemetry_index.txt", n.tostring()) } catch (e) {}
    telemetryFile = format("talon_telemetry_%03d.txt", n)
    diveFile = format("talon_dives_%03d.txt", n)
    dives = []
    divesSize = 0
    telemetry = []
    TelemetryLine(format("round %s humans %d", GetMapName(), Talon.Util.HumansAlive().len()))
}

// The file is capped (~16 KB, VScript). Near the cap the "flight" lines go first (TELEMETRY_RESERVE kept for the
// round's infections / deaths / human samples / end); the end line says how many were dropped (critic r4 M3: they were
// dropped silently). Written at most every TELEMETRY_FLUSH s (Director tick: TelemetryFlush) and at once for the round
// start / end - not rebuilt and rewritten on every event.
::Talon.Pacing.telemetrySize <- 0
::Talon.Pacing.telemetryDirty <- false
::Talon.Pacing.telemetryWritten <- 0.0
::Talon.Pacing.telemetryDropped <- [0, 0]       // flight, other
::Talon.Pacing.TelemetryLine <- function(s)
{
    local T = Talon.Tuning
    local isEnd = s.find("end") == 0
    if (isEnd && telemetry != null)
        s = s + format(" dropped flight %d other %d", telemetryDropped[0], telemetryDropped[1])
    local line = format("t %.1f %s", Time() - Talon.Director.roundStart, s)
    printl("TALON TELEMETRY " + line)
    if (telemetry == null) return
    if (telemetry.len() == 0) { telemetrySize = 0; telemetryDropped = [0, 0] }
    local flight = s.find("flight") == 0
    local room = T.TELEMETRY_CAP - (flight ? T.TELEMETRY_RESERVE : (isEnd ? 0 : 120))
    if (telemetrySize + line.len() + 1 > room) { telemetryDropped[flight ? 0 : 1]++; return }
    telemetry.append(line)
    telemetrySize += line.len() + 1
    telemetryDirty = true
    if (isEnd || telemetry.len() == 1) TelemetryFlush(true)
}

// One grab attempt (grab.nut GrabEnd): "d <serial> <caught 1/0> <12 features> <outcome words>" - the whole file rewritten
// (a few lines a round), capped like the round file; not printed.
::Talon.Pacing.diveFile <- null
::Talon.Pacing.dives <- []
::Talon.Pacing.divesSize <- 0
::Talon.Pacing.DiveLine <- function(s)
{
    if (!Talon.Tuning.TELEMETRY_DIVES || diveFile == null) return
    local line = format("t %.1f %s", Time() - Talon.Director.roundStart, s)
    if (divesSize + line.len() + 1 > Talon.Tuning.TELEMETRY_CAP) return
    dives.append(line)
    divesSize += line.len() + 1
    local body = ""
    foreach (l in dives) body += l + "\n"
    try { StringToFile(diveFile, body) } catch (e) {}
}

::Talon.Pacing.TelemetryFlush <- function(force = false)
{
    if (!telemetryDirty || telemetry == null || telemetryFile == null) return
    if (!force && Time() - telemetryWritten < Talon.Tuning.TELEMETRY_FLUSH) return
    local body = ""
    foreach (l in telemetry) body += l + "\n"
    try { StringToFile(telemetryFile, body) } catch (e) {}
    telemetryDirty = false
    telemetryWritten = Time()
}

::Talon.Pacing.Telemetry <- function(kind, p)
{
    if (!Talon.Tuning.TELEMETRY) return
    local o = (p != null && p.IsValid()) ? p.GetOrigin() : Vector(0, 0, 0)
    local sp = Talon.Route.Progress(o, null, (p != null && p.IsValid()) ? p : null)
    TelemetryLine(format("%s %.0f %.0f %.0f progress %s humans %d", kind, o.x, o.y, o.z, (sp != null) ? format("%.0f", sp) : "-",
        Talon.Util.HumansAlive().len()))
}

// flight outcomes, for tuning movement from real rounds (mapper 2026-10-07): grabs (caught / missed + closest pass /
// lost sight / no line), terrain-alarm break-offs, perch + spire landings (made / aborted), watchdog trips
::Talon.Pacing.Flight <- function(kind, w, detail)
{
    if (!Talon.Tuning.TELEMETRY || w == null) return
    local p = w.body.pos
    TelemetryLine(format("flight %s wyv%d %s at %.0f %.0f %.0f", kind, w.id, detail, p.x, p.y, p.z))
}

::Talon.Pacing.TelemetryHumans <- function()
{
    local ps = []
    local hs = Talon.Util.HumansAlive()
    foreach (h in hs) { local s = Talon.Route.Progress(h.GetOrigin(), null, h); if (s != null) ps.append(s) }
    ps.sort()
    TelemetryLine(format("humans %d progress %s", hs.len(),
        (ps.len() > 0) ? format("%.0f %.0f %.0f", ps[0], ps[ps.len() / 2], ps[ps.len() - 1]) : "- - -"))
}

::Talon.Pacing.Reset <- function()
{
    phase = "BUILD"
    phaseStart = Time()
    pressure = 0.0
    beat = "auto"
    released = false
    tAtStart = null
    teams = {}
    lastHealth = {}
    trail = {}
    recentAttacks = []
    creatureDeaths = 0
    peakHumans = 0
    releasedAt = 0.0
    telemetryAt = 0.0
    TelemetryStart()
}

::Talon.Pacing.SetPhase <- function(p)
{
    if (p == phase) return
    if (Talon.DEBUG) Talon.Util.Log(format("pacing: %s -> %s (pressure %.2f)", phase, p, pressure))
    phase = p
    phaseStart = Time()
}

// Director tick (0.1 s): pressure from human health, phase changes, position trails.
::Talon.Pacing.Tick <- function(dt)
{
    local T = Talon.Tuning
    local now = Time()
    // zombies released? The map's ZombiesReleased(), SPAWN_GRACE, or seen in the teams:
    //  - nobody alive on T at round start (zombies spawn later): the first living T;
    //  - humans on both teams at round start (ZombieReloaded: everyone is human until the mother
    //    zombies are picked, then humans go CT / zombies T): the first living player to switch
    //    CT <-> T (critic r2 M3: "first living T" fired at second 0 there).
    local wasReleased = released
    local nowTeams = {}
    local livingT = 0
    local swapped = false
    local p = null
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (NetProps.GetPropInt(p, "m_lifeState") != 0) continue
        local tm = p.GetTeam()
        local idx = p.entindex()
        nowTeams[idx] <- tm
        if (tm == 2) livingT++
        if ((idx in teams) && (tm == 2 || tm == 3) && (teams[idx] == 2 || teams[idx] == 3) && teams[idx] != tm) swapped = true
    }
    teams = nowTeams
    if (tAtStart == null) tAtStart = livingT
    if (!released)
    {
        if (now - Talon.Director.roundStart >= T.SPAWN_GRACE) released = true
        else if (tAtStart == 0 ? livingT > 0 : swapped) released = true
        if (released) releasedAt = now
        if (released && Talon.DEBUG) Talon.Util.Log("pacing: zombies released - attacks allowed")
    }
    // pressure: health lost by humans, deaths; an infection (CT -> T) counts as a death (critic r2 m4) - per human
    // (2026-10-13, demo replay: a real 55-human server kept pressure at its 2.0 cap - the wyverns sat in RELAX 80% of the
    // round): every bit counts PRESSURE_REF_HUMANS / humans alive, never more than in full
    local nAlive = Talon.Util.HumansAlive().len()
    if (released && nAlive > peakHumans) peakHumans = nAlive
    local per = (nAlive > T.PRESSURE_REF_HUMANS) ? T.PRESSURE_REF_HUMANS.tofloat() / nAlive : 1.0
    local seen = {}
    foreach (idx, hp in lastHealth)
        if (hp > 0 && (idx in nowTeams) && nowTeams[idx] == 2 && wasReleased)
        {
            // (an infection is the zombies' doing, not the creatures': PRESSURE_PER_INFECTION - 0 since 2026-10-13: a real
            // round's mother zombies alone pinned pressure at its cap and the wyverns in RELAX)
            pressure += T.PRESSURE_PER_INFECTION * per
            lastHealth[idx] = 0
            local who = null
            local e = null
            while ((e = Entities.FindByClassname(e, "player")) != null) if (e.entindex() == idx) { who = e; break }
            Telemetry("infection", who)
        }
    p = null
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (p.GetTeam() != 3) continue
        local idx = p.entindex()
        seen[idx] <- true
        local alive = NetProps.GetPropInt(p, "m_lifeState") == 0
        local hp = alive ? p.GetHealth() : 0
        if (idx in lastHealth)
        {
            local lost = lastHealth[idx] - hp
            // the creatures' pressure only (2026-10-13: a real round's map / fall / zombie deaths kept the wyverns in RELAX):
            // health lost within PRESSURE_HIT_WINDOW of a creature's hit, a death within PRESSURE_DEATH_WINDOW of one
            local hitAgo = (idx in creatureHitAt) ? now - creatureHitAt[idx] : 1.0e9
            if (lost > 0 && hitAgo <= T.PRESSURE_HIT_WINDOW) pressure += lost * T.PRESSURE_PER_HP * per
            if (!alive && lastHealth[idx] > 0)
            {
                if (hitAgo <= T.PRESSURE_DEATH_WINDOW) { pressure += T.PRESSURE_PER_DEATH * per; creatureDeaths++ }
                Telemetry("death", p)
            }
        }
        lastHealth[idx] <- hp
    }
    pressure = Talon.Util.Clamp(pressure - T.PRESSURE_DECAY * dt, 0.0, 2.0)
    if (T.TELEMETRY && wasReleased && now >= telemetryAt) { telemetryAt = now + T.TELEMETRY_EVERY; TelemetryHumans() }
    // phases
    local inPhase = now - phaseStart
    if (beat == "quiet") SetPhase("RELAX")
    else if (beat == "peak") SetPhase("PEAK")
    // (BUILD_MIN / PEAK_MIN_SECONDS, 2026-10-13: a breather that ran out under high pressure flipped BUILD -> PEAK -> RELAX
    // in 0.2 s - the breather never really ended)
    else if (phase == "BUILD" && inPhase >= T.BUILD_MIN_SECONDS && (pressure >= T.PEAK_PRESSURE || inPhase >= T.BUILD_MAX_SECONDS)) SetPhase("PEAK")
    else if (phase == "PEAK" && (inPhase >= T.PEAK_SECONDS || (pressure >= T.PEAK_CAP_PRESSURE && inPhase >= T.PEAK_MIN_SECONDS))) SetPhase("RELAX")
    else if (phase == "RELAX" && inPhase >= T.RELAX_MIN_SECONDS && (pressure <= T.RELAX_EXIT_PRESSURE || inPhase >= T.RELAX_MAX_SECONDS)) SetPhase("BUILD")
    // position trails (1 Hz) for "dug in" detection
    if (now >= nextSample)
    {
        nextSample = now + 1.0
        foreach (h in Talon.Util.HumansAlive())
        {
            local idx = h.entindex()
            if (!(idx in trail)) trail[idx] <- []
            trail[idx].append([now, h.GetOrigin()])
            local keep = (T.ATTACK_CAMPER_SECONDS > T.DUGIN_SECONDS) ? T.ATTACK_CAMPER_SECONDS : T.DUGIN_SECONDS
            while (trail[idx].len() > 0 && now - trail[idx][0][0] > keep + 1.0) trail[idx].remove(0)
        }
    }
}

::Talon.Pacing.AttacksAllowed <- function() { return released && phase != "RELAX" }
// a creature hurt / caught / dropped human idx (core/damage.nut OnHit, Director.SetCarried): their losses count as pressure
::Talon.Pacing.creatureHitAt <- {}
::Talon.Pacing.MarkCreatureHit <- function(idx) { creatureHitAt[idx] <- Time() }
// Attackers at once scale with the population (12 wyverns: 3 in BUILD, 6 in PEAK); the *_MAX_ATTACKERS are minimums.
::Talon.Pacing.MaxAttackers <- function()
{
    local T = Talon.Tuning
    local pop = Talon.Bridge.active ? Talon.Bridge.Population() : Talon.Director.population     // the rush: its wave size
    local peak = phase == "PEAK"
    local n = ceil(pop * (peak ? T.PEAK_ATTACKER_SHARE : T.BUILD_ATTACKER_SHARE) * AdaptFactor()).tointeger()
    local lo = peak ? T.PEAK_MAX_ATTACKERS : T.BUILD_MAX_ATTACKERS
    return (n > lo) ? n : lo
}
::Talon.Pacing.CooldownScale <- function() { return ((phase == "PEAK") ? Talon.Tuning.PEAK_COOLDOWN_SCALE : 1.0) / AdaptFactor() }

// ---------- adaptive difficulty (mapper 2026-10-14) ----------
// The level lives in Talon (kept over round restarts, new at each map - the VM starts over).
if (!("adapt" in Talon)) ::Talon.adapt <- { level = 0, rounds = 0, last = "" }
::Talon.Pacing.creatureDeaths <- 0
::Talon.Pacing.peakHumans <- 0
::Talon.Pacing.releasedAt <- 0.0
::Talon.Pacing.AdaptFactor <- function() { return Talon.Tuning.FEATURE_ADAPTIVE ? 1.0 + Talon.adapt.level * Talon.Tuning.ADAPT_STEP : 1.0 }
::Talon.Pacing.AdaptRoundEnd <- function(params)
{
    local T = Talon.Tuning, A = Talon.adapt
    if (!T.FEATURE_ADAPTIVE) return
    local len = released ? Time() - releasedAt : 0.0
    if (len < T.ADAPT_MIN_ROUND || peakHumans < T.ADAPT_MIN_HUMANS) { A.last = format("round not counted (%.0f s, %d humans)", len, peakHumans); Talon.Util.Log("adaptive: " + A.last); return }
    local won = (params != null && ("winner" in params)) ? params.winner == 3 : Talon.Util.HumansAlive().len() > 0
    local d = creatureDeaths * 10.0 / peakHumans
    local was = A.level
    if (won && d < T.ADAPT_EASY_DEATHS && A.level < T.ADAPT_MAX) A.level++
    else if (!won && d >= T.ADAPT_HARD_DEATHS && A.level > T.ADAPT_MIN) A.level--
    A.rounds++
    A.last = format("humans %s, creature kills %.1f per 10 humans: level %d -> %d (x%.2f)", won ? "won" : "lost", d, was, A.level, AdaptFactor())
    Talon.Util.Log("adaptive: " + A.last)
    if (T.TELEMETRY) TelemetryLine("adapt " + A.last)
}

// Barely moved over DUGIN_SECONDS: holding a position.
::Talon.Pacing.IsDugIn <- function(h)
{
    local idx = h.entindex()
    if (!(idx in trail) || trail[idx].len() < Talon.Tuning.DUGIN_SECONDS) return false
    local first = trail[idx][trail[idx].len() - Talon.Tuning.DUGIN_SECONDS][1]
    return (h.GetOrigin() - first).Length() < Talon.Tuning.DUGIN_RADIUS
}

// Stood within DUGIN_RADIUS for ATTACK_CAMPER_SECONDS: camping a spot (target choice, director.nut PickTarget).
::Talon.Pacing.IsCamper <- function(h)
{
    local idx = h.entindex()
    local n = Talon.Tuning.ATTACK_CAMPER_SECONDS
    if (!(idx in trail) || trail[idx].len() < n) return false
    local o = h.GetOrigin()
    for (local i = trail[idx].len() - n; i < trail[idx].len(); i++) if ((o - trail[idx][i][1]).Length() >= Talon.Tuning.DUGIN_RADIUS) return false
    return true
}

::Talon.Pacing.NoteAttack <- function(kind)
{
    recentAttacks.append(kind)
    if (recentAttacks.len() > 4) recentAttacks.remove(0)
}

// ---------- map beats ----------
::Talon.Director.SetBeat <- function(b)
{
    Talon.Pacing.beat = b
    if (b == "auto") Talon.Pacing.SetPhase("BUILD")
    Talon.Util.Log("beat -> " + b)
}
::Talon.Director.ZombiesReleased <- function() { Talon.Pacing.released = true }
// the beats without quotes (Hammer outputs can't hold them): RunScriptCode Talon.Director.BeatQuiet() etc.
::Talon.Director.BeatQuiet <- function() { SetBeat("quiet") }
::Talon.Director.BeatPeak <- function() { SetBeat("peak") }
::Talon.Director.BeatAuto <- function() { SetBeat("auto") }

// ---------- situational attack choice ----------

// Scores for each attack against target t; 0 = not suitable.
Talon.Wyvern.ScoreAttacks <- function(t)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local o = t.GetOrigin()
    local group = 0
    foreach (h in U.HumansAlive()) if (h != t && (h.GetOrigin() - o).Length() < T.GROUP_RADIUS) group++
    local lone = IsLone(t)
    local openSky = Talon.Util.Trace(o + Vector(0, 0, 64), o + Vector(0, 0, T.OPEN_SKY_CHECK), null) >= 1.0
    local above = body.pos.z - o.z
    local s = {}
    // only score what can actually start (else a high score just falls through to the next attack)
    // (a group can be grabbed too - from its edge, rarer; a lone human is prime. Mapper 2026-10-07: "grabs should
    // happen even if players are clustered, at a lower rate... breaking up groups is also important")
    // (guardian dragons keep the lone rule: they have their own group attack, the sweep - group GRAB scores broke
    // their attack-run rhythm, 2026-10-07)
    local canGrab = (lone || !(("Dragon" in Talon) && (this instanceof Talon.Dragon))) && Talon.Director.grabsActive() < T.GRAB_MAX_ACTIVE
        && !Talon.Director.Protects(T.GRAB_PROTECT_LAST) && PickDrop(t) != null
    local d2 = U.Dist2D(body.pos, o)
    // ...and room for the dive: no steeper than STOOP_COMMIT_ANGLE from here
    local canStoop = above >= T.STOOP_MIN_HEIGHT && d2 >= T.STOOP_MIN_DIST && d2 <= T.STOOP_MAX_DIST
        && atan2(above - T.STOOP_PASS_HEIGHT, d2) * 57.29578 <= T.STOOP_COMMIT_ANGLE
        && Talon.Util.Trace(body.pos + Vector(0, 0, 60), o + Vector(0, 0, 48), hitbox) >= 1.0
        && DivePathClear(body.pos, o + Vector(0, 0, T.STOOP_PASS_HEIGHT), T.DIVE_PATH_CLEAR, T.DIVE_PATH_SKIP_END)
        && StoopRunwayClear(o)
    s.GRAB <- !canGrab ? 0.0 : (lone ? T.SCORE_GRAB_LONE : T.SCORE_GRAB_GROUP / ((group > 1) ? group : 1))
    s.STRAFE <- openSky ? T.SCORE_STRAFE_BASE + T.SCORE_STRAFE_PER_GROUP * (group < 4 ? group : 4) : 0.0
    s.HOVER <- T.SCORE_HOVER_BASE + (Talon.Pacing.IsDugIn(t) ? T.SCORE_HOVER_DUGIN : 0.0) + (group >= 2 ? 0.5 : 0.0)
    s.STOOP <- (openSky && canStoop) ? T.SCORE_STOOP_HIGH : 0.0
    s.PERCH <- (!isAdd && FindPerch(t) >= 0) ? T.SCORE_PERCH_BASE + T.SCORE_PERCH_PER_GROUP * (group < 4 ? group : 4) : 0.0     // Drake's adds stay airborne
    // repeat penalty: this wyvern's last attack, the pack's recent ones
    foreach (k, v in s)
    {
        if (v <= 0.0) continue
        if (k == lastAttackKind) s[k] = v - T.REPEAT_PENALTY_SELF
        foreach (r in Talon.Pacing.recentAttacks) if (r == k) s[k] = s[k] - T.REPEAT_PENALTY_PACK
    }
    Talon.Pack.ScoreBonus(this, t, s)      // pack.nut: a play's partner on the play's target
    return s
}

// Weighted random order (higher score = more likely first); then start the first that can.
Talon.Wyvern.ChooseAndStartAttack <- function(t)
{
    if (Talon.Director.warmup) return false        // the warm-up round: no attack of any kind (director.nut Warmup)
    // Drake's fight is his: no wild creature attacks anyone in or near it, by any path - the attack request, a perch
    // ambush (watch.nut), a pack play (mapper 2026-10-12: they watch it, they don't join it); his adds may
    if (!isAdd && !isDragon && ("FightNear" in Talon.Drake) && Talon.Drake.FightNear(t.GetOrigin())) return false
    local s = ScoreAttacks(t)
    // no grabs while Drake's fight is on (mapper 2026-10-12) - his adds included: no grab, no dragon sweep
    local noGrab = Talon.Drake.present && Talon.Drake.active && !Talon.Drake.dead
    local pool = []
    foreach (k, v in s) if (v > 0.05 && !(noGrab && (k == "GRAB" || k == "SWEEP"))) pool.append([k, pow(v, Talon.Tuning.SCORE_SHARPNESS)])   // sharper = more situational
    local order = []
    while (pool.len() > 0)
    {
        local total = 0.0
        foreach (e in pool) total += e[1]
        local r = RandomFloat(0.0, total)
        local i = 0
        while (i < pool.len() - 1 && r > pool[i][1]) { r -= pool[i][1]; i++ }
        order.append(pool[i][0])
        pool.remove(i)
    }
    if (order.find("STRAFE") == null) order.append("STRAFE")       // last resort (not a second try: critic r2 M4)
    if (failCache == null) failCache = {}
    local now = Time()
    local idx = t.entindex()
    local pincer = Talon.Pack.PincerYaw(this, t)      // pack.nut: this wyvern is a pincer partner on t
    foreach (k in order)
    {
        // the line / spot searches cost hundreds of traces: one that just failed on this player isn't redone
        local fk = k + "|" + idx
        if ((fk in failCache) && now < failCache[fk] && !(k == "STRAFE" && pincer != null)) continue
        local ok = false
        if (k == "GRAB") ok = BeginGrab(t)
        else if (k == "PERCH") { local pi = FindPerch(t); if (pi >= 0) { BeginPerch(pi, t); ok = true } }
        else if (k == "HOVER") ok = BeginHover(t)
        else if (k == "STOOP") ok = BeginStoop(t)
        else if (k == "SWEEP") ok = BeginSweep(t)          // dragons only (dragon.nut)
        else if (k == "STRAFE") { runYawPref = pincer; ok = BeginStrafe(t) }
        // (a pincer try is not remembered: its crossing angle changes as the partner moves - retried every ATTACK_RETRY)
        if (!ok && (k == "HOVER" || k == "STOOP" || k == "SWEEP" || (k == "STRAFE" && pincer == null))) failCache[fk] <- now + Talon.Tuning.ATTACK_FAIL_MEMORY
        if (ok)
        {
            lastAttackKind = k
            attackSerial++
            Talon.Pacing.NoteAttack(k)
            GrudgeAttackStart(t)
            Talon.Pack.OnAttackStarted(this, k, t)
            if (Talon.DEBUG)
            {
                local txt = ""
                foreach (kk, vv in s) txt += format(" %s=%.1f", kk, vv)
                Talon.Util.Log("wyv" + id + ": attack " + k + " (scores" + txt + ", phase " + Talon.Pacing.phase + ") on player " + t.entindex())
            }
            return true
        }
    }
    return false
}
