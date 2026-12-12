// ============================================================
// talon/core/debug.nut - console diagnostics
//
//   script Talon.TestClip("tailswipe_left")
//     Parks wyvern 1 on the ground in front of the first living CT, plays the clip and
//     prints what the ENGINE reports every 0.25 s: the sequence actually playing, its
//     name and cycle. Shows whether a clip starts, gets replaced, or stays frozen.
//   script Talon.TestClip("bite_forward")   // a clip that plays fine, for comparison
// ============================================================

::Talon.TestClip <- function(name, wyvIndex = 0)
{
    local w = Talon.Director.wyverns[wyvIndex]
    local m = w.body.model
    local seq = m.LookupSequence(name)
    printl("[Talon][test] LookupSequence(\"" + name + "\") = " + seq)
    if (seq < 0) return
    local h = Talon.Util.HumansAlive()
    local origin = (h.len() > 0) ? h[0].GetOrigin() : Vector(0, -1200, 0)
    local spot = origin + Vector(0, 600, 0)
    w.EndAttack()
    w.state = "TEST"
    w.body.kinematic = true
    w.body.Show(true)
    w.body.SetGround(Vector(spot.x, spot.y, Talon.Fire.GroundZ(spot + Vector(0, 0, 200))), 270.0)
    w.body.ForceClip(name, 0.0)
    local dur = (name in Talon.IrvalClips) ? Talon.IrvalClips[name].dur : 3.0
    local t0 = Time()
    printl("[Talon][test] after ResetSequence: GetSequence() = " + m.GetSequence() + "  cycle " + m.GetCycle())
    local scope = m.GetScriptScope()
    scope.TalonTestNext <- t0
    scope.TalonThink <- function()
    {
        local now = Time()
        if (now >= TalonTestNext)
        {
            TalonTestNext = now + 0.25
            local s = self.GetSequence()
            local sname = "?"
            try { sname = self.GetSequenceName(s) } catch (e) {}
            printl(format("[Talon][test] t=%.2f  seq %d (%s)  cycle %.3f  rate %.2f", now - t0, s, sname, self.GetCycle(), self.GetPlaybackRate()))
        }
        if (now - t0 > dur + 1.0)
        {
            printl("[Talon][test] done - restoring")
            TalonThink = function() { return TalonWyvern.Think() }
            TalonWyvern.body.kinematic = false
            TalonWyvern.GoOffscreen(now + 2.0)
        }
        return -1
    }
}

// ------------------------------------------------------------
//   script Talon.TestCarry("none")      // MOVETYPE_NONE + position every tick
//   script Talon.TestCarry("none_vel")  // ...plus the carrier's velocity (client can smooth)
// ("parent" was tried and removed: the player ended up in the void on release - never parent players)
// Proof test for grab-and-drop: wyvern 1 picks up the first living CT, flies a rising
// circle for 6 s, then drops them with its momentum. Mouse/buttons stay live (MOVETYPE_NONE,
// not FL_FROZEN - ToB lesson), so the carried player can still aim and shoot.
// ------------------------------------------------------------
::Talon.TestCarry <- function(mode = "none", wyvIndex = 0)
{
    local h = Talon.Util.HumansAlive()
    if (h.len() == 0) { printl("[Talon][carry] no living CT"); return }
    local ply = h[0]
    local w = Talon.Director.wyverns[wyvIndex]
    local m = w.body.model
    local T = Talon.Tuning
    w.EndAttack()
    w.state = "TEST"
    w.body.kinematic = true
    w.body.Show(true)
    local start = ply.GetOrigin()
    local center = start + Vector(0, 450, 0)
    local a0 = atan2(start.y - center.y, start.x - center.x)
    local t0 = Time()
    local carryOffset = Vector(0, 0, -T.CARRY_HANG)     // player origin relative to the wyvern origin
    w.body.ForceClip("fly_forwards", 0.0)
    ply.SetMoveType(0, 0)                                // MOVETYPE_NONE: holds them, input still reaches them
    if (mode != "none" && mode != "none_vel") { printl("[Talon][carry] modes: none, none_vel"); return }
    printl("[Talon][carry] mode " + mode + ": carrying " + ply + " for 6 s")
    local scope = m.GetScriptScope()
    scope.TalonCarryLast <- start
    scope.TalonThink <- function()
    {
        local now = Time()
        local t = now - t0
        local dt = FrameTime()
        // rising circle at flight-ish speed
        local ang = a0 + t * 0.9
        local p = center + Vector(cos(ang) * 450.0, sin(ang) * 450.0, 0.0) + Vector(0, 0, Talon.Util.Clamp(t * 90.0, 0.0, 320.0) + T.CARRY_HANG)
        local vel = (p - TalonCarryLast) * (1.0 / (dt > 0.0 ? dt : 0.015))
        TalonCarryLast = p
        local yaw = ang * 57.29578 + 90.0
        self.SetAbsOrigin(p)
        self.SetAbsAngles(QAngle(0, yaw, 0))
        ply.SetAbsOrigin(p + carryOffset)
        if (mode == "none_vel") ply.SetAbsVelocity(vel)
        if (t >= 6.0)
        {
            ply.SetMoveType(2, 0)                        // MOVETYPE_WALK
            ply.SetAbsVelocity(vel * 0.6)                // falls with some of the carrier's momentum
            printl("[Talon][carry] released at height " + (p.z - start.z).tointeger())
            TalonThink = function() { return TalonWyvern.Think() }
            TalonWyvern.body.kinematic = false
            TalonWyvern.GoOffscreen(now + 2.0)
        }
        return -1
    }
}

// ------------------------------------------------------------
//   script Talon.ForceGrab()           // next patrolling wyvern grabs the first living CT
//   script Talon.ForceGrab(true)       // ...and picks a lethal drop
// Skips the chance roll and the director's attack slot; still needs a drop node in range.
// ------------------------------------------------------------
::Talon.ForceGrab <- function(lethal = false)
{
    local h = Talon.Util.HumansAlive()
    if (h.len() == 0) { printl("[Talon][grab] no living CT"); return }
    local keepAfter = Talon.Map.lethalAfter
    local keepChance = Talon.Map.lethalChance
    Talon.Map.lethalAfter = lethal ? 0.0 : 1.0e9
    Talon.Map.lethalChance = lethal ? 1.0 : 0.0
    local done = false
    foreach (w in Talon.Director.wyverns)
    {
        if (w.state != Talon.WyvernState.PATROL && w.state != Talon.WyvernState.RECOVER) continue
        // lone check is skipped for the test: temporarily treat the target as alone
        local keepLone = Talon.Tuning.GRAB_LONE_RADIUS
        Talon.Tuning.GRAB_LONE_RADIUS = 0.0
        done = w.BeginGrab(h[0])
        Talon.Tuning.GRAB_LONE_RADIUS = keepLone
        if (done) { printl("[Talon][grab] wyv" + w.id + " is coming for " + h[0]); break }
    }
    Talon.Map.lethalAfter = keepAfter
    Talon.Map.lethalChance = keepChance
    if (!done) printl("[Talon][grab] no patrolling wyvern could start a grab (none patrolling, or no drop node in range)")
}


//   script Talon.TraceProbe()
//     The engine's answer for the collision loader's probe segments (talon_collision.py --probe): traces every
//     segment in maps/<map>_probe.nut with TraceLine and prints "TPROBE <i> <fraction>". Run `condump` after it
//     and give the dump to pipeline/vscript_mock/probe_check.nut - the mock's tracer is compared to the engine.
::Talon.TraceProbe <- function()
{
    if ("TalonProbe" in getroottable()) delete getroottable().TalonProbe
    IncludeScript("talon_v2/maps/" + Talon.MapData() + "_probe.nut")
    if (!("TalonProbe" in getroottable())) { printl("[Talon] no maps/" + Talon.MapData() + "_probe.nut - run talon_collision.py --probe"); return }
    foreach (i, seg in TalonProbe) printl(format("TPROBE %d %.4f", i, TraceLine(seg[0], seg[1], null)))
    printl(format("[Talon] TraceProbe: %d segments traced - now type: condump", TalonProbe.len()))
}


//   script Talon.Bench("down", 500)     500 ground probes as GroundBelow traced them (from the ceiling, 12000 down)
//   script Talon.Bench("feeler", 500)   500 look-ahead feelers (1800 long, level, at flight height)
//   script Talon.Bench("grid", 500)     500 ground-grid lookups (core/ground.nut) - what replaces most "down" probes
//   script Talon.Bench("vm", 100)       100 x 1000 plain script loop steps (the script VM's own speed)
//     The engine times every console script call: read the "SCRIPT PERF WARNING ... ran long at X ms" line it prints
//     and divide by the count. Same fixed points every time (comparable runs).
::Talon.Bench <- function(kind = "down", n = 500)
{
    local b0 = Talon.Map.boundsMins, b1 = Talon.Map.boundsMaxs
    local rnd = 12345
    local hits = 0
    local acc = 0.0
    for (local i = 0; i < n; i++)
    {
        // a small fixed LCG: the same points every run
        rnd = (rnd * 1103515245 + 12345) & 0x7fffffff
        local x = b0.x + (rnd % 10000) / 10000.0 * (b1.x - b0.x)
        rnd = (rnd * 1103515245 + 12345) & 0x7fffffff
        local y = b0.y + (rnd % 10000) / 10000.0 * (b1.y - b0.y)
        if (kind == "down")
        {
            local s = Vector(x, y, Talon.Map.maxZ)
            if (Talon.Util.Trace(s, s - Vector(0, 0, Talon.Tuning.TERRAIN_DEPTH), null) < 1.0) hits++
        }
        else if (kind == "feeler")
        {
            local s = Vector(x, y, 3000.0 + (i % 7) * 500.0)
            if (Talon.Util.Trace(s, s + Talon.Util.YawVector(i * 37.0) * 1800.0, null) < 1.0) hits++
        }
        else if (kind == "grid")
        {
            if (Talon.Ground.FlatTop(x, y) != null) hits++
        }
        else
            for (local k = 0; k < 1000; k++) acc += k * 0.5
    }
    printl(format("[Talon] Bench %s x %d done (%d hits / answered) - the time is in the SCRIPT PERF WARNING line", kind, n, hits))
}

//   script Talon.NoGrabs(true)   wyverns never pick a grab (testing breath / particles alone: a lone human is otherwise
//                                the prime grab target). Talon.NoGrabs(false) restores the scores.
::Talon.NoGrabs <- function(on = true)
{
    local T = Talon.Tuning
    if (!("_grabScores" in Talon)) ::Talon._grabScores <- [T.SCORE_GRAB_LONE, T.SCORE_GRAB_GROUP]
    T.SCORE_GRAB_LONE = on ? 0.0 : Talon._grabScores[0]
    T.SCORE_GRAB_GROUP = on ? 0.0 : Talon._grabScores[1]
    printl("[Talon] grabs " + (on ? "OFF (breath attacks only)" : "back on"))
}
