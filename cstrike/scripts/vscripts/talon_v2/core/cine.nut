// ============================================================
// talon/core/cine.nut - cinematics (mapper 2026-10-09): the letterbox, and camera moves recorded in game
//
// Letterbox: the mapper's talon_letterbox.nut (Mjolnir's mj_letterbox). Hammer outputs can't hold commas, so:
//   RunScriptCode Talon.Cine.BarsIn()  /  Talon.Cine.BarsOut()
//
// Camera moves ("sequences", the intro first) are recorded in game, not with path_tracks (those move in straight
// lines and snap at corners):
//   script Talon.Cine.Mark(3)       fly there (noclip), frame the shot with your view: a shot reached 3 s after the
//                                   previous one (the first shot is the start). Mark(3, 2) also holds it 2 s.
//   script Talon.Cine.Undo()        drops the last shot          script Talon.Cine.List()      prints them
//   script Talon.Cine.SetTime(4, 2.5)  shot 4 reached 2.5 s after shot 3    SetHold(4, 1)  holds shot 4 for 1 s
//   script Talon.Cine.SetTitle(2, 4)   the title card from shot 2, 4 s      SetFov(5, 60)  field of view 60 at shot 5
// (Set*: plain Time / Hold would shadow the engine's Time() inside this table)
//   script Talon.Cine.Clear()       starts over                  script Talon.Cine.Draw()      draws the path 30 s
//   script Talon.Cine.Preview()     plays it for you only        script Talon.Cine.Stop()      ends a playback
//   script Talon.Cine.Edit("drake") records / previews another sequence (default "intro")
// Every change is saved at once to scriptdata/talon_cine_<sequence>.txt; pipeline/talon_cine_bake.py bakes it into
// maps/<map>_cine.nut so it ships with the map. A working copy in scriptdata wins over the baked one.
// Map: RunScriptCode Talon.Cine.PlayIntro() plays "intro" for every player.
//
// Hand jitter (mapper: "disregard small changes to the angle unless deliberate"): roll is always 0, and a shot whose
// yaw AND pitch are both within CINE_ANGLE_DEADBAND of the previous shot's kept angle keeps that angle exactly. The
// comparison is with the KEPT angle, so a slow deliberate pan of small steps still adds up and is kept.
//
// Motion: a Catmull-Rom spline through the shots, timed by the shots' own times (Barry-Goldman, knots = time), on
// position and on pitch / unwrapped yaw - smooth through every shot. The camera stops only at holds and the ends,
// easing out and in over CINE_EASE s there. Moved every server tick; clients interpolate between ticks.
// Camera: point_viewcontrol (the engine's own view switch), ONE SHARED camera: Enable once per player at the start and
// Disable once per player at the end, each with that player as activator (the mapper's proven game_zone_player
// setup). Never an extra Enable at the end - that gave "enabled twice in a row" and views that did not return.
// CINE_SHARED_CAMERA false = one camera per player. Freezes them; the HUD hidden.
// HARD RULE (mapper 2026-10-09): a point_viewcontrol is NEVER killed (server crash), nor anything it is parented to.
// The cameras are the map's own (talon_cine_cam) or made once and kept, reused every playback; a round ending
// mid-playback restores every view first (Director.OnRoundEnd -> Stop).
// Cues: a logic_relay (any entity) named talon_cine_<sequence>_<n> gets FireUser1 as the camera reaches shot n.
// ============================================================

// What a cinematic puts on players (HUD bits, the lock) survives talon_main's re-run at a round restart (carried over),
// so RoundStart can still undo it if a restart cut one short without a round_end (critic 2026-10-10)
local _keepC = ("Cine" in Talon) ? Talon.Cine : {}
::Talon.Cine <- { seq = "intro", keys = [], playing = false, preview = false, cams = [], viewers = [], start = 0.0,
                  plan = null, hud = ("hud" in _keepC) ? _keepC.hud : {}, titleOff = 0.0, fired = {}, barsOutSent = false, fovSeg = -1, loaded = false }

// ---------- the letterbox ----------

::Talon.Cine.BarsIn <- function()
{
    if (!("Letterbox" in getroottable())) { Talon.Util.Log("cine: talon_letterbox.nut not loaded - no bars"); return }
    Letterbox(true, Talon.Tuning.CINE_BARS_IN)
}

::Talon.Cine.BarsOut <- function()
{
    if (!("Letterbox" in getroottable())) return
    Letterbox(false, Talon.Tuning.CINE_BARS_OUT)
}

// ---------- recording ----------

// Who records: the listen server's host, else player 1, else any player.
::Talon.Cine.Host <- function()
{
    if ("GetListenServerHost" in getroottable()) { local h = GetListenServerHost(); if (h != null && h.IsValid()) return h }
    if ("PlayerInstanceFromIndex" in getroottable()) { local h = PlayerInstanceFromIndex(1); if (h != null && h.IsValid()) return h }
    return Entities.FindByClassname(null, "player")
}

::Talon.Cine.Wrap <- function(a) { while (a > 180.0) a -= 360.0; while (a <= -180.0) a += 360.0; return a }

// The jitter filter: [pitch, yaw, kept?]
::Talon.Cine.Clean <- function(pitch, yaw)
{
    local db = Talon.Tuning.CINE_ANGLE_DEADBAND
    if (keys.len() == 0) return [pitch, Wrap(yaw), false]
    local k = keys[keys.len() - 1]
    if (fabs(Wrap(yaw - k.yaw)) < db && fabs(pitch - k.pitch) < db) return [k.pitch, k.yaw, true]
    return [pitch, Wrap(yaw), false]
}

::Talon.Cine.Mark <- function(t = null, hold = 0.0)
{
    Ensure()
    local p = Host()
    if (p == null) { Talon.Util.Log("cine: nobody to record from"); return }
    local T = Talon.Tuning
    local eye = p.EyePosition()
    local a = p.EyeAngles()
    local c = Clean(a.x, a.y)
    local key = { p = eye, pitch = c[0], yaw = c[1], time = (keys.len() == 0) ? 0.0 : ((t != null) ? t.tofloat() : T.CINE_DEFAULT_TIME),
                  hold = hold.tofloat(), fov = 0, title = 0.0 }
    keys.append(key)
    Save()
    Talon.Util.Log(format("cine %s: shot %d at %s, pitch %.1f yaw %.1f%s, %.1f s after the last%s", seq, keys.len(),
        eye.tostring(), key.pitch, key.yaw, c[2] ? format(" (your %.1f / %.1f is hand jitter: the last shot's angle kept)", a.x, a.y) : "",
        key.time, (key.hold > 0.0) ? format(", held %.1f s", key.hold) : ""))
}

::Talon.Cine.Undo <- function() { Ensure(); if (keys.len() > 0) { keys.pop(); Save(); } Talon.Util.Log(format("cine %s: %d shot(s)", seq, keys.len())) }
::Talon.Cine.Clear <- function() { keys = []; Save(); Talon.Util.Log("cine " + seq + ": cleared") }
::Talon.Cine.Key <- function(n) { Ensure(); if (n < 1 || n > keys.len()) { Talon.Util.Log(format("cine %s: no shot %d (1..%d)", seq, n, keys.len())); return null } return keys[n - 1] }
::Talon.Cine.SetTime <- function(n, s) { local k = Key(n); if (k != null && n > 1) { k.time = s.tofloat(); Save(); List() } }
::Talon.Cine.SetHold <- function(n, s) { local k = Key(n); if (k != null) { k.hold = s.tofloat(); Save(); List() } }
::Talon.Cine.SetTitle <- function(n, s) { local k = Key(n); if (k != null) { k.title = s.tofloat(); Save(); List() } }
::Talon.Cine.SetFov <- function(n, f) { local k = Key(n); if (k != null) { k.fov = f.tointeger(); Save(); List() } }

::Talon.Cine.List <- function()
{
    Ensure()
    local total = 0.0
    foreach (i, k in keys)
    {
        total += k.time
        printl(format("  shot %d  %s  pitch %.1f yaw %.1f  +%.1f s (at %.1f)%s%s%s", i + 1, k.p.tostring(), k.pitch, k.yaw, k.time, total,
            (k.hold > 0.0) ? format("  hold %.1f", k.hold) : "", (k.fov > 0) ? format("  fov %d", k.fov) : "",
            (k.title > 0.0) ? format("  title %.1f s", k.title) : ""))
        total += k.hold
    }
    printl(format("cine %s: %d shot(s), %.1f s", seq, keys.len(), total))
}

::Talon.Cine.Edit <- function(name) { seq = name; Load(); Talon.Util.Log(format("cine: editing \"%s\" (%d shot(s))", seq, keys.len())) }

// ---------- storage: one line per shot "x y z pitch yaw time hold fov title" ----------

::Talon.Cine.Text <- function()
{
    local s = "talon cine 1\n"
    foreach (k in keys) s += format("%.2f %.2f %.2f %.3f %.3f %.3f %.3f %d %.3f\n", k.p.x, k.p.y, k.p.z, k.pitch, k.yaw, k.time, k.hold, k.fov, k.title)
    return s
}

::Talon.Cine.Parse <- function(s)
{
    local out = []
    if (s == null) return out
    foreach (line in split(s, "\r\n"))                    // StringToFile writes CRLF (+ a trailing NUL: a 1-field line, skipped)
    {
        local f = split(line, " ")
        if (f.len() < 9 || f[0] == "talon") continue
        out.append({ p = Vector(f[0].tofloat(), f[1].tofloat(), f[2].tofloat()), pitch = f[3].tofloat(), yaw = f[4].tofloat(),
                     time = f[5].tofloat(), hold = f[6].tofloat(), fov = f[7].tointeger(), title = f[8].tofloat() })
    }
    return out
}

::Talon.Cine.Save <- function() { try { StringToFile("talon_cine_" + seq + ".txt", Text()) } catch (e) {} }

// The working copy (scriptdata) if there is one, else the baked sequence of this map.
::Talon.Cine.Load <- function()
{
    local s = null
    try { s = FileToString("talon_cine_" + seq + ".txt") } catch (e) {}
    if ((s == null || s == "") && ("TalonCineBaked" in getroottable()) && (seq in ::TalonCineBaked)) s = ::TalonCineBaked[seq]
    keys = Parse(s)
    loaded = true
}

// The sequence read once (Load) before any command uses it
::Talon.Cine.Ensure <- function() { if (!loaded) Load() }

// ---------- the path ----------

// Knot times (travel only), the timeline (holds and eased runs between stops) and the spline values.
::Talon.Cine.Plan <- function()
{
    local n = keys.len()
    local tau = [0.0]
    for (local i = 1; i < n; i++) tau.append(tau[i - 1] + ((keys[i].time > 0.05) ? keys[i].time : 0.05))
    // values per shot: x y z pitch yaw (yaw unwrapped: the short way round from the previous)
    local v = []
    local yaw = 0.0
    foreach (i, k in keys)
    {
        yaw = (i == 0) ? k.yaw : yaw + Wrap(k.yaw - yaw)
        v.append([k.p.x, k.p.y, k.p.z, k.pitch, yaw])
    }
    // the timeline: hold at a stop, then a run to the next stop (a shot with a hold, or the last)
    local tl = []
    local at = 0.0
    if (keys[0].hold > 0.0) { tl.append({ hold = true, key = 0, from = at, dur = keys[0].hold }); at += keys[0].hold }
    local a = 0
    for (local i = 1; i < n; i++)
    {
        if (keys[i].hold > 0.0 || i == n - 1)
        {
            tl.append({ hold = false, ta = tau[a], tb = tau[i], from = at, dur = tau[i] - tau[a] })
            at += tau[i] - tau[a]
            if (keys[i].hold > 0.0) { tl.append({ hold = true, key = i, from = at, dur = keys[i].hold }); at += keys[i].hold }
            a = i
        }
    }
    // when each shot is reached (real time), for the cues
    local reach = [0.0]
    foreach (seg in tl) if (!seg.hold) for (local i = 1; i < n; i++) if (tau[i] > seg.ta && tau[i] <= seg.tb) reach.append(seg.from + Unease(tau[i] - seg.ta, seg.dur))
    return { tau = tau, v = v, tl = tl, total = at, reach = reach }
}

// Eased travel: real time r in a run of duration D -> travel time in it (0 speed at both ends, ramps CINE_EASE s).
::Talon.Cine.Ease <- function(r, D)
{
    if (D <= 0.0) return 0.0
    local R = Talon.Tuning.CINE_EASE
    if (R > D * 0.4) R = D * 0.4
    if (R <= 0.0) return r
    local sp = D / (D - R)
    if (r <= 0.0) return 0.0
    if (r >= D) return D
    if (r < R) return sp * r * r / (2.0 * R)
    if (r <= D - R) return sp * (R * 0.5 + (r - R))
    local q = D - r
    return D - sp * q * q / (2.0 * R)
}

// The inverse (travel -> real time in the run), for the cue times: bisection is plenty (once per playback).
::Talon.Cine.Unease <- function(x, D)
{
    local lo = 0.0, hi = D
    for (local k = 0; k < 30; k++) { local m = (lo + hi) * 0.5; if (Ease(m, D) < x) lo = m; else hi = m }
    return (lo + hi) * 0.5
}

// Catmull-Rom (Barry-Goldman, time knots) through the shots at travel time t: [x, y, z, pitch, yaw]
::Talon.Cine.Spline <- function(plan, t)
{
    local tau = plan.tau, v = plan.v
    local n = v.len()
    if (n == 1) return v[0]
    if (t <= 0.0) return v[0]
    if (t >= tau[n - 1]) return v[n - 1]
    local i = 0
    while (i < n - 2 && t > tau[i + 1]) i++
    // the four shots around the segment i..i+1 (mirrored past the ends)
    local P = [], K = []
    for (local j = i - 1; j <= i + 2; j++)
    {
        if (j < 0) { local m = []; for (local c = 0; c < 5; c++) m.append(2.0 * v[0][c] - v[1][c]); P.append(m); K.append(-tau[1]) }
        else if (j >= n) { local m = []; for (local c = 0; c < 5; c++) m.append(2.0 * v[n - 1][c] - v[n - 2][c]); P.append(m); K.append(tau[n - 1] + (tau[n - 1] - tau[n - 2])) }
        else { P.append(v[j]); K.append(tau[j]) }
    }
    local t0 = K[0], t1 = K[1], t2 = K[2], t3 = K[3]
    local out = []
    for (local c = 0; c < 5; c++)
    {
        local a1 = P[0][c] * (t1 - t) / (t1 - t0) + P[1][c] * (t - t0) / (t1 - t0)
        local a2 = P[1][c] * (t2 - t) / (t2 - t1) + P[2][c] * (t - t1) / (t2 - t1)
        local a3 = P[2][c] * (t3 - t) / (t3 - t2) + P[3][c] * (t - t2) / (t3 - t2)
        local b1 = a1 * (t2 - t) / (t2 - t0) + a2 * (t - t0) / (t2 - t0)
        local b2 = a2 * (t3 - t) / (t3 - t1) + a3 * (t - t1) / (t3 - t1)
        out.append(b1 * (t2 - t) / (t2 - t1) + b2 * (t - t1) / (t2 - t1))
    }
    return out
}

// Real time since the start -> [x, y, z, pitch, yaw]
::Talon.Cine.At <- function(plan, r)
{
    foreach (seg in plan.tl)
    {
        if (r > seg.from + seg.dur) continue
        if (seg.hold) return plan.v[seg.key]
        return Spline(plan, seg.ta + Ease(r - seg.from, seg.dur))
    }
    return plan.v[plan.v.len() - 1]
}

::Talon.Cine.Draw <- function()
{
    Ensure()
    if (keys.len() < 2) { Talon.Util.Log("cine: need 2 shots"); return }
    local plan = Plan()
    local prev = null
    for (local r = 0.0; r <= plan.total + 0.001; r += 0.1)
    {
        local s = At(plan, r)
        local q = Vector(s[0], s[1], s[2])
        if (prev != null) DebugDrawLine(prev, q, 255, 200, 0, true, 30.0)
        prev = q
    }
    foreach (i, k in keys) DebugDrawText(k.p, "" + (i + 1), false, 30.0)
}

// ---------- playback ----------

::Talon.Cine.PlayIntro <- function() { seq = "intro"; Load(); local all = []; local p = null; while ((p = Entities.FindByClassname(p, "player")) != null) all.append(p); Play(all, false) }

::Talon.Cine.Preview <- function() { Ensure(); local h = Host(); if (h == null) return; Play([h], true) }

::Talon.Cine.Play <- function(who, isPreview)
{
    local T = Talon.Tuning
    if (playing) Stop()
    if (keys.len() < 2) { Talon.Util.Log(format("cine %s: %d shot(s) - record at least 2 (Talon.Cine.Mark)", seq, keys.len())); return }
    plan = Plan()
    mode = "path"
    preview = isPreview
    viewers = who
    fired = {}
    barsOutSent = false
    fovSeg = -1
    titleOff = 0.0
    local s0 = plan.v[0]
    local o = Vector(s0[0], s0[1], s0[2])
    local ang = format("%.2f %.2f 0", s0[3], s0[4])
    local flags = 4 | 8                                        // freeze the player + hold until disabled
    cams = []
    local qa = QAngle(s0[3], Wrap(s0[4]), 0.0)
    // one shared camera, Enable fired once per player with that player as activator (as the mapper's game_zone_player
    // OnPlayerOutZone setup does); CINE_SHARED_CAMERA false: one per player instead. Reused, never killed.
    if (T.CINE_SHARED_CAMERA) cams.append(Camera("talon_cine_cam", o, ang, qa, flags))
    else foreach (i, p in viewers) cams.append(Camera("talon_cine_cam_" + p.entindex(), o, ang, qa, flags))
    foreach (i, p in viewers)
    {
        local cam = cams[T.CINE_SHARED_CAMERA ? 0 : i]
        Lock(p)                                                                  // (before the camera: see Lock)
        if (cam != null) ViewOn(cam, p)                                          // once per player
        HideHud(p)
    }
    playing = true
    start = Time()
    if (!preview) Calm()                                                         // attacks under way end
    // the opening (preview too, so the timing can be judged): fade in from black, the bars, the music
    FadeIn(T.CINE_FADE_IN)
    BarsIn()
    if (T.CINE_MUSIC != "") EntFire(T.CINE_MUSIC, "PlaySound", "", 0.0, null)
    local drv = cams[0]
    if (drv != null)
    {
        drv.ValidateScriptScope()
        drv.GetScriptScope().TalonCineThink <- function() { return Talon.Cine.Tick() }
        AddThinkToEnt(drv, "TalonCineThink")
    }
    Talon.Util.Log(format("cine %s: playing %.1f s for %d player(s)%s", seq, plan.total, viewers.len(), preview ? " (preview)" : ""))
}

// The view handed to / back from a camera, as the proven reference does it (ze_tob reference/camera.nut, after
// ficool's fixes), with immediate inputs (AcceptInput), not queued ones:
//  - Enable clobbers the player's m_takedamage (they would stay invulnerable): saved and put straight back.
//  - Disable acts on the camera's m_hPlayer only - for a shared camera the LAST player enabled - so it is pointed at
//    this player first (queued Disables all ran on that last player: nobody else's view came back, 2026-10-10);
//    and Disable only works on a living player, so m_lifeState is 0 for the call and put back.
::Talon.Cine.ViewOn <- function(cam, p)
{
    if (p == null || !p.IsValid()) return
    local td = NetProps.GetPropInt(p, "m_takedamage")
    cam.AcceptInput("Enable", "", p, p)
    NetProps.SetPropInt(p, "m_takedamage", td)
}

::Talon.Cine.ViewOff <- function(cam, p)
{
    if (p == null || !p.IsValid()) return
    local td = NetProps.GetPropInt(p, "m_takedamage")
    local life = NetProps.GetPropInt(p, "m_lifeState")
    NetProps.SetPropInt(p, "m_lifeState", 0)
    NetProps.SetPropEntity(cam, "m_hPlayer", p)
    cam.AcceptInput("Disable", "", p, p)
    NetProps.SetPropInt(p, "m_lifeState", life)
    NetProps.SetPropInt(p, "m_takedamage", td)
}

// A camera by name: the map's own if it has one, else made once and kept. NEVER killed (that crashes the server),
// and never parented to anything that could be.
::Talon.Cine.Camera <- function(name, o, ang, qa, flags)
{
    local c = Entities.FindByName(null, name)
    if (c == null) c = SpawnEntityFromTable("point_viewcontrol", { targetname = name, origin = o, angles = ang, spawnflags = flags, wait = 1 })
    else { c.SetAbsOrigin(o); c.SetAbsAngles(qa) }
    return c
}

::Talon.Cine.Tick <- function()
{
    if (!playing) return 1.0                                  // idle (the camera is kept, so is its think)
    if (mode == "drake") return DrakeTick()
    local T = Talon.Tuning
    local r = Time() - start
    local s = At(plan, r)
    local o = Vector(s[0], s[1], s[2])
    local ang = QAngle(s[3], Wrap(s[4]), 0.0)
    foreach (c in cams) if (c != null && c.IsValid()) { c.SetAbsOrigin(o); c.SetAbsAngles(ang) }
    KeepLocked()                                              // nobody moves or attacks (every tick)
    // the intro's flyby at the money shot (placed while still out of view above the frame)
    if (seq == "intro" && T.CINE_FLYBY_COUNT > 0 && !("flyby" in fired) && r >= T.CINE_FLYBY_AT) { fired.flyby <- true; FlybyStart() }
    if (flyers.len() > 0) FlybyTick(r)
    // shots reached: cues, the title card, the field of view to the next shot
    foreach (i, at in plan.reach)
    {
        if (r < at || (i in fired)) continue
        fired[i] <- true
        EntFire("talon_cine_" + seq + "_" + (i + 1), "FireUser1", "", 0.0, null)
        local k = keys[i]
        if (k.title > 0.0) { Overlay(T.CINE_TITLE_MATERIAL); titleOff = Time() + k.title }
        if (i + 1 < keys.len()) FovTo(keys[i + 1].fov, plan.reach[i + 1] - at)
    }
    if (titleOff > 0.0 && Time() >= titleOff) { Overlay(""); titleOff = 0.0 }
    // the intro's music-timed cues (seconds from the start, mapper 2026-10-10): the title text, then the bars out from
    // CINE_INTRO_BARS_OUT_AT to the end; other sequences: the bars go out CINE_BARS_OUT before the end
    local intro = seq == "intro"
    if (intro && T.CINE_INTRO_TITLE != "" && !("title" in fired) && r >= T.CINE_INTRO_TITLE_AT)
    {
        fired.title <- true
        // the mapper's animated title card (talon_titlecard.nut, mj_titlecard, 9.5 s, everyone); the text if it's missing
        if ("TitleCard" in getroottable()) { TitleCard(); Talon.Util.Log("cine " + seq + ": title card") }
        else TitleText(T.CINE_INTRO_TITLE, T.CINE_INTRO_BARS_OUT_AT - T.CINE_INTRO_TITLE_AT)
    }
    local barsAt = (intro && T.CINE_INTRO_BARS_OUT_AT > 0.0) ? T.CINE_INTRO_BARS_OUT_AT : plan.total - T.CINE_BARS_OUT
    if (!barsOutSent && r >= barsAt)
    {
        barsOutSent = true
        local d = plan.total - r
        if ("Letterbox" in getroottable()) Letterbox(false, (d > 0.3) ? d : 0.3)
    }
    // the end (mapper 2026-10-10): fade to black over the last CINE_END_FADE s; Stop hands the views back while it is
    // black, then fades in from black - the switch to each player's own view is never seen
    if (T.CINE_END_FADE > 0.0 && !("endFade" in fired) && r >= plan.total - T.CINE_END_FADE) { fired.endFade <- true; Fade(T.CINE_END_FADE, false) }
    if (r >= plan.total) { Stop(); return 1.0 }
    return 0.0
}

// ---------- the intro's wyvern flyby (mapper 2026-10-10: at the money shot, 32 s) ----------
// CINE_FLYBY_COUNT wyverns come from above the camera's view, fly across it toward the camera and pass over the lens -
// never closer than CINE_FLYBY_CLEAR (no clipping) - then out behind it. Borrowed: sent offscreen first (attacks end),
// flown on a scripted, timed path (their brain idle meanwhile: Owns), then handed back offscreen (they re-enter).

::Talon.Cine.flyers <- {}

::Talon.Cine.Owns <- function(id) { return id in flyers }

// The camera's frame at real time r: [pos, forward, right, up]
::Talon.Cine.Frame <- function(r)
{
    local s = At(plan, r)
    local f = QAngle(s[3], Wrap(s[4]), 0.0).Forward()
    local rt = Vector(f.y, -f.x, 0.0)                                   // forward x world up
    if (rt.Length() < 0.01) rt = Vector(0.0, -1.0, 0.0)
    rt = rt * (1.0 / rt.Length())
    local up = Vector(rt.y * f.z - rt.z * f.y, rt.z * f.x - rt.x * f.z, rt.x * f.y - rt.y * f.x)   // right x forward
    return [Vector(s[0], s[1], s[2]), f, rt, up]
}

// A timed path [start, swoop, pass, end] -> position at time t (Catmull-Rom, time knots, mirrored ends)
::Talon.Cine.FlyPath <- function(fp, t)
{
    local pts = fp.pts, ks = fp.knots
    local v = []
    foreach (p in pts) v.append([p.x, p.y, p.z, 0.0, 0.0])
    local q = Spline({ tau = ks, v = v }, t)
    return Vector(q[0], q[1], q[2])
}

::Talon.Cine.FlybyStart <- function()
{
    local T = Talon.Tuning
    flyers = {}
    // the wyverns: offscreen (ready) ones first, then any that isn't busy carrying someone
    local pick = []
    foreach (w in Talon.Director.wyverns) if (!w.isDragon && !w.isAdd && w.state == Talon.WyvernState.OFFSCREEN) pick.append(w)
    foreach (w in Talon.Director.wyverns) if (!w.isDragon && !w.isAdd && w.state != Talon.WyvernState.OFFSCREEN && w.carried == null) pick.append(w)
    local at = T.CINE_FLYBY_AT
    for (local k = 0; k < pick.len() && k < T.CINE_FLYBY_COUNT; k++)
    {
        local w = pick[k]
        local t0 = at + k * T.CINE_FLYBY_STAGGER
        local tp = t0 + T.CINE_FLYBY_PASS
        local te = tp + T.CINE_FLYBY_OUT
        local side = (k == 0) ? 0.0 : ((k % 2 == 1) ? 1.0 : -1.0) * T.CINE_FLYBY_SPREAD * ((k + 1) / 2)
        local tm = t0 + T.CINE_FLYBY_PASS * T.CINE_FLYBY_SWOOP_AT
        local fe = Frame(t0), fm = Frame(tm), fpz = Frame(tp)
        local d = T.CINE_FLYBY_START_DIST
        local start = fe[0] + fe[1] * d + fe[3] * (d * T.CINE_FLYBY_ABOVE + 300.0) + fe[2] * side * 2.0
        local endp = fpz[0] - fpz[1] * T.CINE_FLYBY_EXIT_DIST + fpz[3] * 700.0 + fpz[2] * side * 2.0
        // the swoop: down into the upper part of the picture in front of the camera (a straight line from above the frame
        // to the lens never enters the shot)
        local mid = fm[0] + fm[1] * T.CINE_FLYBY_SWOOP_DIST + fm[3] * (T.CINE_FLYBY_SWOOP_DIST * T.CINE_FLYBY_SWOOP_UP) + fm[2] * side * 1.5
        // the pass over the lens: lifted until the whole path keeps CINE_FLYBY_CLEAR from the moving camera
        local lift = T.CINE_FLYBY_CLEAR
        local fp = null
        for (local tries = 0; tries < 12; tries++)
        {
            local pass = fpz[0] + fpz[3] * lift + fpz[2] * side
            fp = { pts = [start, mid, pass, endp], knots = [t0, tm, tp, te] }
            local closest = 1.0e9
            for (local t = t0; t <= te; t += 0.05)
            {
                local c = Frame(t)[0]
                local dd = (FlyPath(fp, t) - c).Length()
                if (dd < closest) closest = dd
            }
            if (closest >= T.CINE_FLYBY_CLEAR) break
            lift += T.CINE_FLYBY_CLEAR - closest + 40.0
        }
        w.GoOffscreen(Time() + 9999.0)                       // attacks end, hidden; the Director won't send it in
        w.readyAt = 1.0e9
        w.body.kinematic = true
        flyers[w.id] <- { w = w, fp = fp, t0 = t0, te = te, shown = false, prev = start }
    }
    if (Talon.DEBUG) Talon.Util.Log(format("cine flyby: %d wyvern(s) from %.1f s", flyers.len(), at))
}

// Every camera tick while the flyby runs: place each flyer on its path, facing its motion; done -> handed back.
::Talon.Cine.FlybyTick <- function(r)
{
    local done = []
    foreach (id, f in flyers)
    {
        local w = f.w
        if (r < f.t0) continue
        if (r >= f.te) { done.append(id); continue }
        local p = FlyPath(f.fp, r)
        local ahead = FlyPath(f.fp, (r + 0.05 < f.te) ? r + 0.05 : f.te)
        local v = ahead - p
        local h = sqrt(v.x * v.x + v.y * v.y)
        local yaw = (h > 0.01) ? atan2(v.y, v.x) * 57.29578 : w.body.yaw
        local climb = atan2(v.z, (h > 0.01) ? h : 0.01) * 57.29578
        if (!f.shown)
        {
            f.shown = true
            w.body.Show(true)
            local P = w.body.profile
            w.body.PlayClip(("glideFast" in P) ? P.glideFast : P.glide, 30.0)
        }
        w.body.pos = p
        w.body.yaw = yaw
        w.body.model.SetAbsOrigin(p)
        w.body.model.SetAbsAngles(QAngle(-climb, yaw, 0.0))
        f.prev = p
    }
    foreach (id in done) FlybyRelease(id)
}

::Talon.Cine.FlybyRelease <- function(id)
{
    if (!(id in flyers)) return
    local w = flyers[id].w
    delete flyers[id]
    w.body.kinematic = false
    w.body.clipLockUntil = 0.0
    w.GoOffscreen(Time() + 3.0)                              // hidden again; re-enters the normal way
}

// Fade in from black over `secs` for the viewers (env_fade: Fade From (1); a preview = the host only (+4, activator)).
// A plain env_fade, removed after - never anything a camera is parented to.
::Talon.Cine.FadeIn <- function(secs) { Fade(secs, true) }

// env_fade over `secs`: from black (Fade From, 1), or to black and STAYING black (Stay Out, 8) until a fade from
// black clears it; a preview: the host only (4 + activator). A one-player fade is never purged, so a preview's fade to
// black holds a moment instead of staying (critic 2026-10-10: the host stayed black). No edict; removed after.
::Talon.Cine.Fade <- function(secs, fromBlack)
{
    if (secs <= 0.0) return
    local fl = (fromBlack ? 1 : (preview ? 0 : 8)) | (preview ? 4 : 0)
    local f = SpawnEntityFromTable("env_fade", { targetname = "talon_cine_fade", rendercolor = "0 0 0", renderamt = 255,
        duration = secs, holdtime = (!fromBlack && preview) ? 0.4 : 0.0, spawnflags = fl })
    if (f == null) return
    local who = (preview && viewers.len() > 0) ? viewers[0] : null
    EntFireByHandle(f, "Fade", "", 0.0, who, who)
    EntFireByHandle(f, "Kill", "", secs + 1.0, null, null)
}

// The title as text (game_text, for now): fades in, holds `secs` in all (its fade-out starts when they end), centred.
// Everyone; a preview only the host. A plain game_text, removed after.
::Talon.Cine.TitleText <- function(text, secs)
{
    local T = Talon.Tuning
    local fin = T.CINE_TITLE_FADE
    local hold = secs - fin
    if (hold < 0.1) hold = 0.1
    local g = SpawnEntityFromTable("game_text", { targetname = "talon_cine_title", message = text, x = -1, y = T.CINE_TITLE_Y,
        effect = 0, color = T.CINE_TITLE_COLOR, color2 = T.CINE_TITLE_COLOR, fadein = fin, fadeout = T.CINE_TITLE_FADE,
        holdtime = hold, channel = T.CINE_TITLE_CHANNEL, spawnflags = preview ? 0 : 1 })
    if (g == null) return
    local who = (preview && viewers.len() > 0) ? viewers[0] : null
    EntFireByHandle(g, "Display", "", 0.0, who, who)
    EntFireByHandle(g, "Kill", "", secs + T.CINE_TITLE_FADE + 1.0, null, null)
    Talon.Util.Log(format("cine %s: title \"%s\" for %.1f s", seq, text, secs))
}

// The title card on the script overlay layer (shows together with the letterbox's r_screenoverlay).
::Talon.Cine.Overlay <- function(mat)
{
    if (mat == "" && titleOff == 0.0) return
    // the script overlay slot belongs to the film pass (mj_cinematic): clearing it means putting the film pass back
    if (mat == "" && ("CinematicOn" in getroottable())) mat = Talon.Tuning.CINE_FILM_MATERIAL
    foreach (p in viewers) if (p != null && p.IsValid() && ("SetScriptOverlayMaterial" in p)) p.SetScriptOverlayMaterial(mat)
}

// The film pass (talon_letterbox.nut): CinematicOn() every round start (the film pass on everyone, the bars reset out);
// a player spawning later gets the film pass alone - re-running CinematicOn would snap the bars out mid-intro.
::Talon.Cine.RoundStart <- function()
{
    // a restart that cut a cinematic short with no round_end (critic 2026-10-10): nobody stays locked or without a HUD
    if (!playing)
    {
        local ps = []
        foreach (idx, p in locked) ps.append(p)
        foreach (p in ps) Unlock(p)
        ps = []
        foreach (idx, e in hud) ps.append(e[0])
        foreach (p in ps) ShowHud(p)
        hud = {}
    }
    if ("CinematicOn" in getroottable()) CinematicOn()
}

// HUD bits off while watching; back on after: only the bits the cinematic added (anything set meanwhile - the zombie
// plugin's - stays; critic 2026-10-10)
::Talon.Cine.HideHud <- function(p)
{
    if (Talon.Tuning.CINE_HIDEHUD == 0) return          // (off: the HUD is never touched)
    local h = NetProps.GetPropInt(p, "m_Local.m_iHideHUD")
    hud[p.entindex()] <- [p, h]
    NetProps.SetPropInt(p, "m_Local.m_iHideHUD", h | Talon.Tuning.CINE_HIDEHUD)
}
::Talon.Cine.ShowHud <- function(p)
{
    if (Talon.Tuning.CINE_HIDEHUD == 0 && !(p != null && p.IsValid() && (p.entindex() in hud))) return
    if (p == null || !p.IsValid()) return
    local idx = p.entindex()
    if (!(idx in hud)) return
    local added = Talon.Tuning.CINE_HIDEHUD & ~hud[idx][1]
    NetProps.SetPropInt(p, "m_Local.m_iHideHUD", NetProps.GetPropInt(p, "m_Local.m_iHideHUD") & ~added)
    delete hud[idx]
}

// Attacks already under way end as a cinematic starts (critic 2026-10-10: a strafe kept burning frozen players who
// couldn't see): a carry sets its catch down (as a harpoon hit does), any other attack run breaks off.
::Talon.Cine.Calm <- function()
{
    local now = Time()
    foreach (w in Talon.Items.Creatures())
    {
        if (Talon.Items.Carrying(w)) Talon.Items.pulls[w.id] <- now
        else if (Talon.Items.Attacking(w)) Talon.Items.BreakOff(w, now)
    }
}
::Talon.Cine.OnSpawn <- function(params)
{
    if (!("userid" in params) || !("GetPlayerFromUserID" in getroottable())) return
    local p = GetPlayerFromUserID(params.userid)
    if (p == null || !p.IsValid()) return
    if ("CinematicOn" in getroottable()) p.SetScriptOverlayMaterial(Talon.Tuning.CINE_FILM_MATERIAL)
    // spawned during the intro: on the camera and locked like everyone (shared camera)
    if (playing && !preview && Talon.Tuning.CINE_SHARED_CAMERA && cams.len() > 0 && cams[0] != null && cams[0].IsValid())
    {
        foreach (v in viewers) if (v == p) return
        viewers.append(p)
        Lock(p)
        ViewOn(cams[0], p)
        HideHud(p)
    }
}

// The lock (mapper 2026-10-10: "crucial" - nobody moves or attacks during the intro), on top of the camera's own
// freeze: FL_FROZEN (64) on the player, and every attack held off - the player's m_flNextAttack and the active
// weapon's next primary / secondary attack pushed ahead, re-asserted every tick (a weapon switch resets them).
// Items refuse while it plays (items.nut). Undone at the end, and on a round end mid-intro (Stop).
::Talon.Cine.locked <- ("locked" in _keepC) ? _keepC.locked : {}
::Talon.Cine.preFrozen <- ("preFrozen" in _keepC) ? _keepC.preFrozen : {}   // frozen before the lock: stays frozen
::Talon.Cine.fovSet <- {}        // player entindex -> the m_iFOV the cinematic set
::Talon.Cine.Lock <- function(p)
{
    if (p == null || !p.IsValid()) return
    local idx = p.entindex()
    // frozen already (the map's / a plugin's freeze): it stays frozen after (critic 2026-10-10). Read before the
    // camera's Enable, which freezes too.
    if (!(idx in locked)) { if ((p.GetFlags() & Talon.Tuning.CINE_FL_FROZEN) != 0) preFrozen[idx] <- true; else if (idx in preFrozen) delete preFrozen[idx] }
    locked[idx] <- p
    p.AddFlag(Talon.Tuning.CINE_FL_FROZEN)
    p.SetAbsVelocity(Vector(0, 0, 0))
    HoldAttacks(p, Time() + 1.0)
}
::Talon.Cine.HoldAttacks <- function(p, until)
{
    NetProps.SetPropFloat(p, "m_flNextAttack", until)
    local w = NetProps.GetPropEntity(p, "m_hActiveWeapon")
    if (w != null && w.IsValid())
    {
        NetProps.SetPropFloat(w, "m_flNextPrimaryAttack", until)
        NetProps.SetPropFloat(w, "m_flNextSecondaryAttack", until)
    }
}
::Talon.Cine.Unlock <- function(p)
{
    if (p == null || !p.IsValid()) return
    local idx = p.entindex()
    if (!(idx in locked)) return
    delete locked[idx]
    if (idx in preFrozen) delete preFrozen[idx]
    else p.RemoveFlag(Talon.Tuning.CINE_FL_FROZEN)
    HoldAttacks(p, Time())
}
::Talon.Cine.KeepLocked <- function()
{
    local gone = []
    foreach (idx, p in locked)
    {
        if (p == null || !p.IsValid()) { gone.append(idx); continue }
        if ((p.GetFlags() & Talon.Tuning.CINE_FL_FROZEN) == 0) p.AddFlag(Talon.Tuning.CINE_FL_FROZEN)
        HoldAttacks(p, Time() + 1.0)
    }
    foreach (idx in gone) delete locked[idx]
}

// The field of view eases to `fov` (0 = the player's own) over `dur` s, client-side (m_iFOV + rate).
::Talon.Cine.FovTo <- function(fov, dur)
{
    foreach (p in viewers)
    {
        if (p == null || !p.IsValid()) continue
        local cur = NetProps.GetPropInt(p, "m_iFOV")
        if (cur == fov) continue
        NetProps.SetPropInt(p, "m_iFOVStart", (cur > 0) ? cur : 90)
        NetProps.SetPropFloat(p, "m_flFOVTime", Time())
        NetProps.SetPropFloat(p, "m_flFOVRate", (dur > 0.05) ? dur : 0.05)
        NetProps.SetPropInt(p, "m_iFOV", fov)
        fovSet[p.entindex()] <- fov
    }
}

::Talon.Cine.Stop <- function()
{
    if (!playing) return
    local T = Talon.Tuning
    playing = false
    local ids = []
    foreach (id, f in flyers) ids.append(id)
    foreach (id in ids) FlybyRelease(id)      // borrowed wyverns handed back
    foreach (i, p in viewers)
    {
        if (p == null || !p.IsValid()) continue
        local cam = (T.CINE_SHARED_CAMERA || i >= cams.len()) ? cams[0] : cams[i]      // (the Drake cinematic: always one camera)
        // Disable once per player, the player as activator: their view comes back (never an Enable here)
        if (cam != null && cam.IsValid()) ViewOff(cam, p)
        local idx = p.entindex()
        ShowHud(p)
        Unlock(p)
        // the zoom back only if it is still the one we set (a scoped AWP keeps its own - critic 2026-10-10)
        if ((idx in fovSet) && NetProps.GetPropInt(p, "m_iFOV") == fovSet[idx]) NetProps.SetPropInt(p, "m_iFOV", 0)
    }
    // anyone still locked (left the viewer list somehow): released too
    local rest = []
    foreach (idx, p in locked) rest.append(p)
    foreach (p in rest) Unlock(p)
    if (titleOff > 0.0) { titleOff = 1.0; Overlay(""); titleOff = 0.0 }
    // the cameras stay (NEVER killed: killing a point_viewcontrol crashes the server - mapper 2026-10-09); reused next time
    cams = []
    local left = []
    foreach (idx, e in hud) left.append(e[0])
    foreach (p in left) ShowHud(p)
    hud = {}
    fovSet = {}
    if (!barsOutSent) BarsOut()
    if ("endFade" in fired) Fade(Talon.Tuning.CINE_END_FADE, true)      // views are back: fade in from black
    Talon.Util.Log("cine " + ((mode == "drake") ? "drake" : seq) + ": done")
}

// ---------- Drake's arrival (mapper 2026-10-10) ----------
// Three views with hard cuts, everyone watching and locked like the intro, driven by Drake's own fly-in:
//   (only the two shots' POSITIONS are used - their angles are worked out from Drake's own spawn and path)
//   1. "far"   the first recorded shot of the "drake" sequence, fixed: he enters the frame and flies across it -
//              until he has passed over the arena centre (or CINE_DRAKE_FAR_MAX s)
//   2. "back"  riding his back (CINE_DRAKE_BACK_* behind / above, facing his flight) - until his landing begins
//   3. "floor" the second recorded shot, on the arena floor: starts at its recorded angle (looking up), then pans to
//              follow him down to the impact (land_inplace's end); then fade to black, the views back, fade in, and
//              the fight starts (his first attack waits for that)
// Record:  script Talon.Cine.Edit("drake")  then  script Talon.Cine.Mark()  at the far spot and at the floor spot.
// Without two recorded shots Drake simply arrives with no cinematic.
::Talon.Cine.mode <- "path"
::Talon.Cine.drakeShots <- null
::Talon.Cine.shot <- ""
::Talon.Cine.shotAt <- 0.0
::Talon.Cine.endAt <- 0.0
::Talon.Cine.look <- null
::Talon.Cine.farAng <- null

// The far camera's position (the first recorded "drake" shot), or null without the shots / the cinematic
::Talon.Cine.DrakeFarCam <- function()
{
    if (!Talon.Tuning.CINE_DRAKE_ON) return null
    local keepSeq = seq
    seq = "drake"; Load()
    local shots = keys
    seq = keepSeq; Load()
    return (shots.len() >= 2) ? shots[0].p : null
}

::Talon.Cine.PlayDrake <- function()
{
    local T = Talon.Tuning
    if (!T.CINE_DRAKE_ON) return
    local keepSeq = seq
    seq = "drake"; Load()
    local shots = keys
    seq = keepSeq; Load()
    if (shots.len() < 2) { Talon.Util.Log(format("cine drake: %d shot(s) recorded - Drake arrives without a cinematic", shots.len())); return }
    if (playing) Stop()
    drakeShots = [shots[0], shots[1]]
    mode = "drake"
    preview = false
    viewers = []
    local p = null
    while ((p = Entities.FindByClassname(p, "player")) != null) viewers.append(p)
    fired = {}
    barsOutSent = false
    titleOff = 0.0
    endAt = 0.0
    local k = drakeShots[0]
    // the far shot's aim (mapper 2026-10-10: "I do not know where Drake comes in" - only the position is recorded):
    // aimed once at a point CINE_DRAKE_FAR_AIM along his first leg (spawn -> the arena's edge), then fixed - he
    // spawns just off-frame and flies into it and across. No fly-in (a drop from above): aimed at him.
    local D = Talon.Drake
    local aim = D.pos
    if (D.entrance != null) aim = D.pos + (D.entrance.pts[0] - D.pos) * T.CINE_DRAKE_FAR_AIM
    farAng = LookAt(k.p, aim)
    local qa = QAngle(farAng[0], farAng[1], 0.0)
    cams = [Camera("talon_cine_cam", k.p, format("%.2f %.2f 0", farAng[0], farAng[1]), qa, 4 | 8)]
    foreach (v in viewers)
    {
        Lock(v)
        ViewOn(cams[0], v)
        HideHud(v)
    }
    playing = true
    start = Time()
    Calm()                                                                       // attacks under way end
    Cut("far")
    BarsIn()
    Fade(T.CINE_DRAKE_FADE_IN, true)                                            // in from black (mapper 2026-10-11)
    local drv = cams[0]
    drv.ValidateScriptScope()
    drv.GetScriptScope().TalonCineThink <- function() { return Talon.Cine.Tick() }
    AddThinkToEnt(drv, "TalonCineThink")
    Talon.Util.Log(format("cine drake: playing for %d player(s)", viewers.len()))
}

// A hard cut: the camera's next move is not smoothed by the clients (EF_NOINTERP, as the reference camera does)
::Talon.Cine.Cut <- function(name)
{
    shot = name
    shotAt = Time()
    look = null
    foreach (c in cams) if (c != null && c.IsValid()) NetProps.SetPropInt(c, "m_fEffects", NetProps.GetPropInt(c, "m_fEffects") | 8)
    Talon.Util.Log(format("cine drake: %s (%.1f s)", name, Time() - start))
}

// Angles [pitch, yaw] from a to b
::Talon.Cine.LookAt <- function(a, b)
{
    local d = b - a
    local h = sqrt(d.x * d.x + d.y * d.y)
    return [-atan2(d.z, (h > 0.01) ? h : 0.01) * 57.29578, atan2(d.y, d.x) * 57.29578]
}

::Talon.Cine.DrakeTick <- function()
{
    local T = Talon.Tuning
    local D = Talon.Drake
    local now = Time()
    KeepLocked()
    local c = cams[0]
    if (c == null || !c.IsValid() || now - start > T.CINE_DRAKE_MAX || !D.active || D.dead) { Stop(); mode = "path"; return 1.0 }
    if (shot == "far")
    {
        local k = drakeShots[0]
        c.SetAbsOrigin(k.p); c.SetAbsAngles(QAngle(farAng[0], farAng[1], 0.0))
        local passed = D.entrance == null || D.entrance.i > D.entrance.passAt
        if (passed || now - shotAt >= T.CINE_DRAKE_FAR_MAX)
        {
            if (D.entrance != null) Cut("back")
            else { if (T.CINE_DRAKE_SHORT) D.CineDrop(); Cut("floor") }
        }
    }
    if (shot == "back")
    {
        local f = Talon.Util.YawVector(D.yaw)
        c.SetAbsOrigin(D.pos - f * T.CINE_DRAKE_BACK_DIST + Vector(0, 0, T.CINE_DRAKE_BACK_UP))
        c.SetAbsAngles(QAngle(T.CINE_DRAKE_BACK_PITCH, D.yaw, 0.0))
        // short (mapper 2026-10-11): about a second behind him, then the drop from his VMF spot
        if (T.CINE_DRAKE_SHORT && (D.entrance == null || now - shotAt >= T.CINE_DRAKE_BACK_MAX)) { D.CineDrop(); Cut("floor") }
        else if (D.entrance == null) Cut("floor")
    }
    if (shot == "floor")
    {
        local k = drakeShots[1]
        c.SetAbsOrigin(k.p)
        // from the recorded angle (looking up), turning to follow him down
        local want = LookAt(k.p, D.pos + Vector(0, 0, T.CINE_DRAKE_LOOK_UP))
        if (look == null) look = [want[0], want[1]]            // at the cut: straight at him (the recorded angle is not used)
        local a = 1.0 - exp(-T.CINE_DRAKE_PAN * FrameTime())
        look[0] += (want[0] - look[0]) * a
        look[1] += Wrap(want[1] - look[1]) * a
        c.SetAbsAngles(QAngle(look[0], Wrap(look[1]), 0.0))
        // the impact: his touchdown (Drake.Impact) or his landing clip's end -> fade to black, then the views come back;
        // and never past CINE_DRAKE_MAX (the fade starts in time)
        if (endAt == 0.0 && (D.mode == "ground" || D.impactAt >= start || now - start >= T.CINE_DRAKE_MAX - T.CINE_END_FADE))
        {
            endAt = now + T.CINE_END_FADE
            fired.endFade <- true
            Fade(T.CINE_END_FADE, false)
            BarsOut(); barsOutSent = true
            D.nextAttackAt = now + T.CINE_END_FADE * 2.0 + T.CINE_DRAKE_FIGHT_DELAY     // he waits for the players' eyes
            Talon.Util.Log(format("cine drake: impact (%.1f s)", now - start))
        }
    }
    if (endAt > 0.0 && now >= endAt) { Stop(); mode = "path"; return 1.0 }
    return 0.0
}
