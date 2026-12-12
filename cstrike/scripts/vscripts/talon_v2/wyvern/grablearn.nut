// ============================================================
// talon/wyvern/grablearn.nut - the grab-line predictor (mapper 2026-10-07: first neural-net experiment)
//
// Adds methods to Talon.Wyvern (included after grab.nut, before dragon.nut).
// A small net scores each clear dive line for a grab: P(catch | features). Off by default:
//   GRAB_LEARN_EXPLORE - data collection (scratch sim copies): a RANDOM clear line, features + outcome logged
//                        (GRABFEAT / GRABOUT lines; pipeline/talon_grabnet.py trains on them)
//   GRAB_NET           - play: the line the net rates best (weights: wyvern/grabnet_weights.nut, ::TalonGrabNet)
// Both off: GrabLine() as before (the first clear line from the approach side).
// ============================================================

Talon.Wyvern.learnSerial <- -1

// every clear dive line onto tp: [[dir, start], ...] (the same checks as GrabLine)
Talon.Wyvern.GrabCandidates <- function(tp)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local tz = tp + Vector(0, 0, 48)
    local hz = tp.z + T.CARRY_HANG + 20.0 + T.GRAB_LINEUP_HEIGHT
    local yaw0 = U.YawTo(body.pos, tp)
    local out = []
    foreach (da in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0])
    {
        local dir = U.YawVector(yaw0 + da)
        local a = tp - dir * T.GRAB_LEAD
        if (!InsideBy(a, T.RUN_FIT_MARGIN)) continue
        local la = Vector(a.x, a.y, hz)
        if (Talon.Util.Trace(la, tz, hitbox) < 1.0) continue
        local lp = a - dir * T.LINEUP_DIST
        if (Talon.Util.Trace(Vector(lp.x, lp.y, hz), la, hitbox) < 1.0) continue
        out.append([dir, a])
    }
    return out
}

// the features of one candidate line (all roughly 0..1; GRABNET_FEATURES names them, in order)
::Talon.GRABNET_FEATURES <- ["dist", "above", "turn", "tspeed", "talong", "bridge", "clear_start", "clear_mid", "clear_end",
                             "open_dirs", "lone", "wspeed"]
Talon.Wyvern.GrabFeatures <- function(line, t, tp, nClear)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local dir = line[0]
    local hz = tp.z + T.CARRY_HANG + 20.0 + T.GRAB_LINEUP_HEIGHT
    local la = Vector(line[1].x, line[1].y, hz)
    local v = ("GetAbsVelocity" in t) ? t.GetAbsVelocity() : Vector(0, 0, 0)     // (GetVelocity is legacy)
    local v2 = Vector(v.x, v.y, 0.0)
    local sp = v2.Length()
    local along = (sp > 20.0) ? (v2.x * dir.x + v2.y * dir.y) / sp : 0.0          // +1: running away down the dive line
    local fc = function(p) { local c = Talon.Field.Clearance(p); return (c != null) ? U.Clamp(c / 1000.0, 0.0, 2.0) : 0.5 }
    local mid = la + (tp + Vector(0, 0, T.CARRY_HANG) - la) * 0.5
    local lone = 2.0
    foreach (h in U.HumansAlive()) if (h != t) { local d = (h.GetOrigin() - tp).Length() / 1000.0; if (d < lone) lone = d }
    local raised = Talon.Util.Trace(tp - Vector(0, 0, 24), tp - Vector(0, 0, 324), hitbox) >= 1.0
    return [
        U.Clamp(U.Dist2D(body.pos, tp) / 3000.0, 0.0, 3.0),
        U.Clamp((body.pos.z - tp.z) / 1500.0, -1.0, 2.0),
        fabs(U.AngleDiff(U.YawTo(body.pos, tp), atan2(dir.y, dir.x) * 57.29578)) / 180.0,
        U.Clamp(sp / 300.0, 0.0, 2.0),
        along,
        raised ? 1.0 : 0.0,
        fc(la), fc(mid), fc(tp + Vector(0, 0, T.CARRY_HANG)),
        nClear / 8.0,
        lone,
        U.Clamp(body.speed / 1000.0, 0.0, 2.0)
    ]
}

// the net's P(catch) for a feature vector (a one-hidden-layer MLP, tanh, sigmoid out; inputs standardised)
::Talon.GrabNetScore <- function(f)
{
    local N = ::TalonGrabNet
    if ("lin" in N)                 // a logistic model (talon_grabnet.py --export-linear)
    {
        local s = N.b
        foreach (i, x in f) s += N.lin[i] * ((x - N.mean[i]) / N.std[i])
        return 1.0 / (1.0 + exp(-s))
    }
    local h = []
    foreach (j, row in N.w1)
    {
        local s = N.b1[j]
        foreach (i, x in f) s += row[i] * ((x - N.mean[i]) / N.std[i])
        local e = exp(2.0 * s)
        h.append((e - 1.0) / (e + 1.0))
    }
    local o = N.b2
    foreach (j, x in h) o += N.w2[j] * x
    return 1.0 / (1.0 + exp(-o))
}

// BeginGrab's line: GrabLine as before, or exploring / the net's choice
Talon.Wyvern.PickGrabLine <- function(t, tp)
{
    local T = Talon.Tuning
    local useNet = T.GRAB_NET && ("TalonGrabNet" in getroottable())
    if (!T.GRAB_LEARN_EXPLORE && !useNet) return GrabLine(tp, null)
    local cands = GrabCandidates(tp)
    if (cands.len() == 0) return null
    local pick = null
    local feats = null
    if (T.GRAB_LEARN_EXPLORE)
    {
        pick = cands[RandomInt(0, cands.len() - 1)]
        feats = GrabFeatures(pick, t, tp, cands.len())
    }
    else
    {
        local best = -1.0
        foreach (c in cands)
        {
            local f = GrabFeatures(c, t, tp, cands.len())
            local p = Talon.GrabNetScore(f)
            if (p > best) { best = p; pick = c; feats = f }
        }
    }
    if (T.GRAB_LEARN_LOG)
    {
        ::TALON_GRAB_SERIAL <- (("TALON_GRAB_SERIAL" in getroottable()) ? TALON_GRAB_SERIAL : 0) + 1
        learnSerial = TALON_GRAB_SERIAL
        local s = format("GRABFEAT %d", learnSerial)
        foreach (x in feats) s += format(" %.4f", x)
        printl(s)
    }
    return pick
}

// outcome of a logged grab (Catch -> 1; any other end of the attack -> 0, from EndAttack)
Talon.Wyvern.GrabLearnOutcome <- function(caught)
{
    if (learnSerial < 0) return
    printl(format("GRABOUT %d %d", learnSerial, caught ? 1 : 0))
    learnSerial = -1
}
