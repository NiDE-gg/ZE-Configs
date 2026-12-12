// ============================================================
// talon/core/movepredict.nut - where will a human be in t seconds? (mapper 2026-10-13: learned from real players)
//
// A 10 Hz position history of every living human (Director tick). Talon.Move.Lead(h, t, mode) - the 2D displacement a
// diving creature should lead its target by:
//   mode 1  their velocity over the last 0.2 s x t
//   mode 2  the net (wyvern/movenet_weights.nut, ::TalonMoveNet - pipeline/talon_move_predict.py on SourceTV demos of
//           real rounds): the inputs in the player's own frame (x = their move direction) exactly as the trainer makes them
// null = not enough history (the caller keeps its own lead). GRAB_LEAD_MODE picks the mode for grab dives (0 = as before).
// ============================================================

::Talon.Move <- { hist = {}, nextAt = 0.0 }

::Talon.Move.Tick <- function(now)
{
    if (now < nextAt) return
    nextAt = now + 0.1
    local seen = {}
    foreach (h in Talon.Util.HumansAlive())
    {
        local idx = h.entindex()
        seen[idx] <- true
        if (!(idx in hist)) hist[idx] <- []
        local a = hist[idx]
        a.append([now, h.GetOrigin(), h.EyeAngles().y])
        if (a.len() > 13) a.remove(0)
    }
    local gone = []
    foreach (idx, a in hist) if (!(idx in seen)) gone.append(idx)
    foreach (idx in gone) delete hist[idx]
}

// the history sample nearest `back` s ago (null if none within 0.06 s of it)
::Talon.Move.Back <- function(a, now, back)
{
    local best = null, bd = 0.06
    foreach (e in a) { local d = fabs(now - back - e[0]); if (d <= bd) { bd = d; best = e } }
    return best
}

::Talon.Move.Lead <- function(h, t, mode)
{
    if (h == null || !h.IsValid()) return null
    local idx = h.entindex()
    if (!(idx in hist)) return null
    local a = hist[idx]
    if (a.len() < 3) return null
    local now = a[a.len() - 1][0]
    local p = h.GetOrigin()
    local p2 = Back(a, now, 0.2)
    if (p2 == null) return null
    local vx = (p.x - p2[1].x) / 0.2, vy = (p.y - p2[1].y) / 0.2
    if (mode == 1) return Vector(vx * t, vy * t, 0.0)
    if (!("TalonMoveNet" in getroottable())) return null
    local p5 = Back(a, now, 0.5), p10 = Back(a, now, 1.0)
    if (p5 == null || p10 == null) return null
    local N = ::TalonMoveNet
    local sp = sqrt(vx * vx + vy * vy)
    local yaw = h.EyeAngles().y * 0.0174533
    local ang = (sp > 20.0) ? atan2(vy, vx) : yaw
    local c = cos(ang), s = sin(ang)
    local f = [sp / 300.0]
    foreach (q in [p2, p5, p10])
    {
        local dx = p.x - q[1].x, dy = p.y - q[1].y
        f.append((dx * c + dy * s) / 300.0)
        f.append((-dx * s + dy * c) / 300.0)
    }
    f.append((p.z - p2[1].z) / 0.2 / 300.0)
    f.append(cos(yaw - ang))
    f.append(sin(yaw - ang))
    local n = 0, cx = 0.0, cy = 0.0
    foreach (o in Talon.Util.HumansAlive())
    {
        if (o == h) continue
        local op = o.GetOrigin()
        if (Talon.Util.Dist2D(op, p) > 500.0) continue
        n++; cx += op.x; cy += op.y
    }
    f.append(n / 10.0)
    if (n > 0)
    {
        local dx = cx / n - p.x, dy = cy / n - p.y
        f.append((dx * c + dy * s) / 500.0)
        f.append((-dx * s + dy * c) / 500.0)
    }
    else { f.append(0.0); f.append(0.0) }
    f.append(t)
    if (f.len() != N.inputs) return null
    // the net: inputs standardised, tanh hidden layer, 2 outputs (fwd, side) x scale
    local H = N.hidden
    local hid = array(H, 0.0)
    for (local j = 0; j < H; j++)
    {
        local z = N.b1[j]
        for (local i = 0; i < N.inputs; i++) z += (f[i] - N.mu[i]) / N.sd[i] * N.W1[i * H + j]
        if (z > 15.0) z = 15.0; else if (z < -15.0) z = -15.0
        hid[j] = 1.0 - 2.0 / (exp(2.0 * z) + 1.0)          // tanh (Squirrel has none)
    }
    local fwd = N.b2[0], side = N.b2[1]
    for (local j = 0; j < H; j++) { fwd += hid[j] * N.W2[j * 2]; side += hid[j] * N.W2[j * 2 + 1] }
    fwd *= N.scale; side *= N.scale
    return Vector(fwd * c - side * s, fwd * s + side * c, 0.0)
}
