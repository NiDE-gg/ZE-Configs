// =============================================================================
// Guide.nut - making the map easy to understand for someone who has never
// played it. Included by MapManager.nut.
//
// Chat scrolls by and most people never read it, so the important things go
// on the SCREEN (game_text - big, coloured, fading):
//   - Boss callouts: every boss attack's ONE action word, at the top of the
//     screen of everyone near the boss ("GET BEHIND" - Bosses.nut BossWords;
//     its name and how to dodge it in chat); ultimates in red. An attack that
//     picks players warns only them ("YOU ARE MARKED - RUN" - BossTargetCfg).
//     Before each boss fight, its attack card (BossCards).
//   - A welcome for new players: what the map is and their buttons, the first
//     time they ever play it (remembered in their saved settings - Prefs.nut).
//   - One-time tips: the first time a player meets something - a boss, a
//     breakable, frostbite, getting infected, ... - one short tip, never again
//     (also remembered). !dc tips switches them off/on, !dc help shows the welcome
//     and their class's buttons again.
//
// Screen text channels (a new message on a channel replaces the old one):
//   1 welcome title   2 callout hint / cutscene quote   3 callout / cutscene title   4 tips / welcome body
//   5 the attack line under the crosshair (charging, POWER HIT - Combat.nut)
// =============================================================================

DungeonCartoon.GuideCfg <- {
    callouts   = true   // boss attack names + how to dodge them, on screen
    welcome    = true   // the "how this map works" panel, the first time someone plays
    tips       = true   // one-time tips
    tipGap     = 6.0    // at least this long between two tips for one player (the rest wait their turn)
    tipTime    = 7.0    // how long a tip stays up
    welcomeAt  = 1.5    // the welcome shows this long after they first get a class
    welcomeTime = 13.0
    firebombAfter = 40.0 // the firebomb tip, if they haven't thrown one this long after spawning
    tapsBeforeChargeTip = 5 // the charge tip, after this many quick taps without a charged hit
    nearBoss   = 1500.0 // the boss tip: this close to one
    nearBreak  = 400.0  // the breakable tip: this close to one they can break
    sound      = true   // a soft blip with each callout / tip
    tipSound   = DC_Sfx("tip_pop")
    calloutSound = DC_Sfx("callout")
    calloutColor = "255 170 40"
    ultColor   = "255 60 60"
    tipColor   = "140 255 170"
    // where on screen (0-1 from the top-left; -1 = centred)
    calloutY   = 0.12
    hintY      = 0.165
    tipY       = 0.28
    welcomeY   = 0.24
}

DC_Keep("GuideSeen", {}) // entindex -> { tip id = true } - what they've been shown (saved with their settings)
DC_Keep("GuideOff", {})  // entindex -> true: they switched tips off (!dc tips)
DC_Keep("CalloutsOff", {}) // entindex -> true: !dc callouts - no boss attack callouts on their screen (round 18 - saved)
DC_Keep("HudCompact", {})  // entindex -> 2 / 1: !dc hud - their centre text in that many lines (round 47 - saved: Core.nut Print)
// (round 47 - the user's video) compact mode's short forms of long centre lines (a whole line, as it's printed)
DungeonCartoon.CompactWords <- {
    ["Grapple zone - press E to hook onto a wall or ledge"] = "Grapple zone: E to hook"
}
DC_Keep("NumbersOff", {})  // entindex -> true: !dc numbers - no hit readouts on their screen (round 18 - saved)
DC_EveryRound(function() { DungeonCartoon.TextEnts <- {} }) // channel -> its game_text (re-made each round)
DC_EveryRound(function() { DungeonCartoon.TipQueue <- {} }) // entindex -> { q = [[id, arg], ...] waiting their turn, at = no tip before this } (outlives their class record - an infection rebuilds that)

// -----------------------------------------------------------------------
// Screen text. p = one player, or null for everyone.
// -----------------------------------------------------------------------
// Nothing is written over the class menu (Classes.nut): while a player has it open, every other screen text skips
// them (the quest, callouts, tips - the menu's own line goes through: MenuTextNow).
function DungeonCartoon::ScreenText(p, channel, msg, color, x, y, hold, fadeIn = 0.15, fadeOut = 0.6, effect = 0)
{
    if (p != null && (!p.IsValid() || DungeonCartoon.IsBot(p)))
        return
    if (!DungeonCartoon.MenuTextNow)
    {
        if (p != null && DungeonCartoon.MenuOpenFor(p))
            return
        if (p == null && DungeonCartoon.AnyMenuOpen())
        {
            // (to everyone else, one by one)
            for (local q = null; q = Entities.FindByClassname(q, "player"); )
                if (q.IsValid() && !DungeonCartoon.IsBot(q) && !DungeonCartoon.MenuOpenFor(q))
                    DungeonCartoon.ScreenText(q, channel, msg, color, x, y, hold, fadeIn, fadeOut, effect)
            return
        }
    }
    if (msg.len() > 200) // (the engine's limit for one message is 255 bytes, settings included)
        msg = msg.slice(0, 197) + "..."
    if (("PoolOk" in DungeonCartoon) && !DungeonCartoon.PoolOk(msg))
        return   // (round 47: the string pool's budget - Core.nut PoolOk)
    local e = (channel in DungeonCartoon.TextEnts) ? DungeonCartoon.TextEnts[channel] : null
    if (e == null || !e.IsValid())
    {
        e = SpawnEntityFromTable("game_text", { targetname = "dc_text_" + channel, channel = channel, message = " " })
        if (e == null)
            return
        DungeonCartoon.TextEnts[channel] <- e
    }
    e.KeyValueFromString("message", msg)
    e.KeyValueFromString("color", color)
    e.KeyValueFromString("color2", "255 255 255")
    e.KeyValueFromFloat("x", x)
    e.KeyValueFromFloat("y", y)
    e.KeyValueFromFloat("holdtime", hold)
    e.KeyValueFromFloat("fadein", fadeIn)
    e.KeyValueFromFloat("fadeout", fadeOut)
    e.KeyValueFromFloat("fxtime", 0.25)
    e.KeyValueFromInt("effect", effect)
    e.KeyValueFromInt("channel", channel)
    e.KeyValueFromInt("spawnflags", (p == null) ? 1 : 0) // 1 = all players
    e.AcceptInput("Display", "", p, p)
    if ("TextBusy" in DungeonCartoon)
        DungeonCartoon.TextBusy[((p == null) ? "all" : p.entindex().tostring()) + "_" + channel] <- Time() + hold + fadeIn + fadeOut   // (hotbar.nut)
}

// -----------------------------------------------------------------------
// Boss callouts
// -----------------------------------------------------------------------
// The attack's name (big, orange - red for an ultimate) and how to dodge it,
// at the top of the screen of everyone near the boss.
function DungeonCartoon::Callout(s, title, hint, ult = false)
{
    local gc = DungeonCartoon.GuideCfg
    if (!gc.callouts || DungeonCartoon.CutsceneOn || s == null || !s.h.IsValid())
        return
    local pos   = s.h.GetOrigin()
    local range = DungeonCartoon.BossCfg.hudRange
    local hold  = DungeonCartoon.BossCfg.announceLead + (ult ? 3.5 : 2.2)
    if (hint != null && hint != "")
        hint = hint.slice(0, 1).toupper() + hint.slice(1)
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || DungeonCartoon.IsBot(p) || (p.GetOrigin() - pos).LengthSqr() > range * range)
            continue
        if (p.entindex() in DungeonCartoon.CalloutsOff)
        {
            if (ult)   // (an ultimate: still a word in the middle of their screen)
                DungeonCartoon.CenterMsg(p, title + ((hint != null && hint != "") ? " - " + hint : ""), 3.0)
            continue
        }
        DungeonCartoon.ScreenText(p, 3, title.toupper(), ult ? gc.ultColor : gc.calloutColor, -1, gc.calloutY, hold, 0.05, 0.6)
        DungeonCartoon.ScreenText(p, 2, (hint != null) ? hint : "", "255 255 255", -1, gc.hintY, hold, 0.05, 0.6)
        if (gc.sound)
            DungeonCartoon.SoundToPlayer(gc.calloutSound, p, ult ? 0.8 : 0.45, ult ? 85 : 100)
    }
}

// -----------------------------------------------------------------------
// One-time tips
// -----------------------------------------------------------------------
DungeonCartoon.Tips <- {
    boss      = "BOSS FIGHT! The TOP of your screen names each attack and how to dodge it.\nRED rings and lines = get out!  Keep hitting it to STAGGER it."
    boss_z    = "A BOSS is fighting the humans - your zombie powers are SEALED until it dies.\nYour knife still infects!"
    stagger   = "It's STAGGERED - everyone hit it NOW, it takes extra damage!"
    breakable = "You can BREAK the %s! Hit it - its health bar shows while you do."
    usable    = "Things that GLOW can be USED - kegs, braziers, levers, chests, fountains.\nWalk up to one and press E."   // (round 47 - the user: "I did not even know about it")
    frost     = "FROSTBITE builds with every ice hit - at 100%% you FREEZE solid.\nAvoid his ice for a few seconds and it thaws."
    infected  = "You've been INFECTED - you're a zombie now!\nHit a human ONCE to infect them. Your new buttons are in chat."
    charge    = "HOLD left click to charge a much stronger hit -\nlet go when it says FULLY CHARGED."
    firebomb  = "Press R to throw a FIREBOMB at zombies - it slows and burns them."
    font      = "A HOLY FONT! Stand by it to heal - press E next to it to drink its blessing."
    items     = "The Hoarder dropped something! Walk over it to pick it up."
    // (QoL round, 2026-10-09: the new rooms' moments - the first time someone walks into one)
    lava       = "LAVA in this room! Falling in burns %s HP and puts you back at the room's way in."
    lavarise   = "RISING LAVA: when this room's hold starts, lava fills the basin.\nGet UP onto the ledge and hold there - down in it you burn."
    lavarise_z = "RISING LAVA here - it doesn't burn zombies, it only SLOWS you.\nWade in after the humans!"
    fallbridge = "This BRIDGE GIVES WAY as the hold ends! Hold the far side, then run as it falls -\nstone pillars rise from the chasm after it to jump across (or hook over from the strips, E)."
    boulder    = "BOULDERS roll down this hall from the top - each hit is %s damage!\nDuck into the ALCOVES on the sides until one has rolled past."
    boulder_z  = "BOULDERS roll down this hall - one throws you back down the lane.\nDuck into the alcoves, or run up in the gap between two."
    gauntlet   = "FLAME GAUNTLET: the grates burst in a WAVE down the hall.\nOrange circle = about to burn, red = burning - step only where it's dark, right behind the wave."
    gauntlet_z = "FLAME VENTS here don't burn zombies - they only SLOW you.\nRun through after the humans!"
    // (round 45: Main's new set pieces - the strings from the third session)
    collapse   = "THE FLOOR COLLAPSES a few seconds after you come in - band by band from the way in!\nKEEP MOVING forward. Fall in and you're back at the way in (it rises again later)."
    collapse_z = "This FLOOR COLLAPSES after the humans run in - it rises again a little later.\nFall into the pit and you're back at the way in."
    icehall    = "SOLID ICE: the whole floor is slippery - you SLIDE!\nStart moving early, steer gently, and tap the other way to stop."
    icehall_z  = "SOLID ICE - you slide here too.\nBuild up speed and slide into the humans!"
    pendulum   = "PENDULUM BLADES swing across this hall - each hit is %s damage and throws you aside!\nWait in the ALCOVES and run right after a blade passes."
    pendulum_z = "PENDULUM BLADES swing across this hall - one throws you aside.\nTime your run between the swings."
    dark       = "It's DARK in here - stay close to your team's lights.\nZombies can come out of the shadows."
    dark_z     = "It's DARK in here - the humans carry the only light.\nFollow it."
}

// Which new-room tip a room has for a team (null: none). (The room data: MapData.nut - JourneyCfg.rooms)
function DungeonCartoon::RoomTip(r, human)
{
    local sp = ("setpiece" in r) ? r.setpiece : null
    if (sp == "lavarise")
        return human ? ["lavarise", null] : ["lavarise_z", null]
    if (sp == "boulder")
        return human ? ["boulder", DungeonCartoon.SetPieceCfg.boulderDamage.tointeger().tostring()] : ["boulder_z", null]
    if (sp == "gauntlet")
        return human ? ["gauntlet", null] : ["gauntlet_z", null]
    if (sp == "collapse")
        return human ? ["collapse", null] : ["collapse_z", null]
    if (sp == "icehall")
        return human ? ["icehall", null] : ["icehall_z", null]
    if (sp == "pendulum")
        return human ? ["pendulum", DungeonCartoon.SetPieceCfg.pendDamage.tointeger().tostring()] : ["pendulum_z", null]
    if (human && sp == "fallbridge")
        return ["fallbridge", null]
    if (human && ("lava" in r))
        return ["lava", DungeonCartoon.JourneyCfg.lavaDamage.tostring()]
    // (a dark room's tip only when nothing above spoke - a room can have a set piece AND be dark)
    if (("dark" in r) && r.dark)
        return human ? ["dark", null] : ["dark_z", null]
    return null
}

function DungeonCartoon::GuideSeenOf(p)
{
    local idx = p.entindex()
    if (!(idx in DungeonCartoon.GuideSeen))
        DungeonCartoon.GuideSeen[idx] <- {}
    return DungeonCartoon.GuideSeen[idx]
}

function DungeonCartoon::HasSeen(p, id)
{
    return id in DungeonCartoon.GuideSeenOf(p)
}

// Remembered (and saved with their settings - Prefs.nut).
function DungeonCartoon::MarkSeen(p, id)
{
    local seen = DungeonCartoon.GuideSeenOf(p)
    if (id in seen)
        return
    seen[id] <- true
    DungeonCartoon.SavePrefs(p)
}

// Shows tip `id` to `p` if they've never had it (queued if one was just shown
// or a cutscene is playing). arg: fills a %s in the text (a breakable's name).
function DungeonCartoon::Tip(p, id, arg = null)
{
    local gc = DungeonCartoon.GuideCfg
    if (!gc.tips || p == null || !p.IsValid() || DungeonCartoon.IsBot(p) || !(id in DungeonCartoon.Tips))
        return false
    if ((p.entindex() in DungeonCartoon.GuideOff) || DungeonCartoon.HasSeen(p, id))
        return false
    local tq = DungeonCartoon.TipQueueOf(p)
    foreach (q in tq.q)
        if (q[0] == id)
            return false
    tq.q.append([id, arg])
    DungeonCartoon.GuideShowNext(p, Time())
    return true
}

function DungeonCartoon::TipQueueOf(p)
{
    local idx = p.entindex()
    if (!(idx in DungeonCartoon.TipQueue))
        DungeonCartoon.TipQueue[idx] <- { q = [], at = 0.0 }
    return DungeonCartoon.TipQueue[idx]
}

function DungeonCartoon::GuideInit(d)
{
    if ("guideAt" in d)
        return
    d.guideAt     <- 0.0
    d.guideStart  <- Time()
    d.taps        <- 0
    d.charged     <- false
}

function DungeonCartoon::GuideShowNext(p, now)
{
    local tq = DungeonCartoon.TipQueueOf(p)
    if (tq.q.len() == 0 || now < tq.at || DungeonCartoon.CutsceneOn || !p.IsAlive())
        return
    local q = tq.q.remove(0)
    if (DungeonCartoon.HasSeen(p, q[0]))
        return
    local gc  = DungeonCartoon.GuideCfg
    local txt = DungeonCartoon.Tips[q[0]]
    txt = (q[1] != null) ? format(txt, q[1]) : format(txt) // (format also turns %% into %)
    tq.at = now + gc.tipGap
    DungeonCartoon.ScreenText(p, 4, "TIP: " + txt, gc.tipColor, -1, gc.tipY, gc.tipTime, 0.2, 0.8)
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x078CFFAATIP: \x07FFFFFF" + DungeonCartoon.OneLine(txt))
    if (gc.sound)
        DungeonCartoon.SoundToPlayer(gc.tipSound, p, 0.5)
    DungeonCartoon.MarkSeen(p, q[0])
}

function DungeonCartoon::OneLine(s)
{
    local out = ""
    foreach (part in split(s, "\n"))
        out += ((out == "") ? "" : " ") + part
    return out
}

// A tapped (frac 0) or charged (frac > 0) left click - for the charge tip.
function DungeonCartoon::GuideOnSwing(d, frac)
{
    DungeonCartoon.GuideInit(d)
    if (frac >= 0.99)
        d.charged = true
    else if (frac <= 0.0)
        d.taps++
    if (!d.charged && d.taps >= DungeonCartoon.GuideCfg.tapsBeforeChargeTip)
        DungeonCartoon.Tip(d.player, "charge")
    if (d.charged)
        DungeonCartoon.MarkSeen(d.player, "charge") // (they found it themselves)
}

// Per player, from the shared think: the welcome, the tips that come from
// being somewhere (near a boss / a breakable), and the queue.
function DungeonCartoon::GuideUpdate(d, now)
{
    DungeonCartoon.GuideInit(d)
    if (now < d.guideAt || DungeonCartoon.CutsceneOn)
        return
    d.guideAt = now + 0.5
    local gc = DungeonCartoon.GuideCfg
    local p  = d.player
    if (DungeonCartoon.IsBot(p))
        return

    if (gc.welcome && !DungeonCartoon.HasSeen(p, "welcome") && now - d.guideStart >= gc.welcomeAt)
    {
        DungeonCartoon.ShowWelcome(p)
        DungeonCartoon.MarkSeen(p, "welcome")
        DungeonCartoon.TipQueueOf(p).at = now + gc.welcomeTime * 0.7 // (no tip on top of it)
    }

    DungeonCartoon.GuideShowNext(p, now)
    if (!gc.tips || (p.entindex() in DungeonCartoon.GuideOff))
        return

    local human = d.team == DC_HUMAN_TEAM
    local me    = p.GetOrigin()
    DungeonCartoon.GuideNewbie(d, p, me, now)   // (2026-10-20: the charge hint, the Hall of Heroes' explainer - once a map)

    // near a boss
    foreach (idx, s in DungeonCartoon.Bosses)
    {
        if (s.dead || !s.h.IsValid() || (s.h.GetOrigin() - me).LengthSqr() > gc.nearBoss * gc.nearBoss)
            continue
        DungeonCartoon.Tip(p, human ? "boss" : "boss_z")
        if (human && now < s.staggerUntil)
            DungeonCartoon.Tip(p, "stagger")
    }

    // near something they can break
    if (!DungeonCartoon.HasSeen(p, "breakable"))
    {
        foreach (idx, rec in DungeonCartoon.Breakables)
        {
            if (!DungeonCartoon.BreakAlive(rec) || !DungeonCartoon.BreakTeamCan(rec, d.team))
                continue
            DungeonCartoon.BreakBox(rec)
            local g = DungeonCartoon.BreakGap(rec, me)
            if (g[0] <= gc.nearBreak && g[1] <= 200.0)
            {
                DungeonCartoon.Tip(p, "breakable", rec.label)
                break
            }
        }
    }

    // the room they're in: lava, a rising lava hold, a falling bridge, a boulder run, a flame gauntlet, a collapsing floor,
    // an ice hall, pendulums, a dark room (once each - RoomTip)
    if (DungeonCartoon.JourneyOn())
    {
        local rid = DungeonCartoon.RoomOf(p)
        if (rid != null && (rid in DungeonCartoon.JourneyCfg.rooms))
        {
            local t = DungeonCartoon.RoomTip(DungeonCartoon.JourneyCfg.rooms[rid], human)
            if (t != null)
                DungeonCartoon.Tip(p, t[0], t[1])
        }
    }

    // a Holy Font, the Hoarder's things (Heroes.nut)
    if (human)
    {
        foreach (ft in DungeonCartoon.Fonts)
            if ((ft.pos - me).LengthSqr() < 250.0 * 250.0)
                DungeonCartoon.Tip(p, "font")
        foreach (dr in DungeonCartoon.HoardDrops)
            if (dr.it.kind == "pickup" && dr.owner != p && (dr.pos - me).LengthSqr() < 300.0 * 300.0)
                DungeonCartoon.Tip(p, "items")
    }

    // the firebomb, if they haven't found it (2026-10-20: not while it can't be thrown - the Tavern: FirebombBlocked)
    if (human && DungeonCartoon.FirebombCfg.enabled && !("rAbility" in d.cfg) && now - d.guideStart >= gc.firebombAfter
        && !DungeonCartoon.HasSeen(p, "firebomb") && !DungeonCartoon.FirebombBlocked(d, me, true))
        DungeonCartoon.Tip(p, "firebomb")
}

// -----------------------------------------------------------------------
// (2026-10-20 - the user) Two things new players miss, each once a map per player (kept by SteamID through the rounds -
// not saved: the next map tells them again). Tips: a player with them off (!dc tips) gets neither.
//   - "not knowing how to charge attacks": the first time they're a class whose left click charges (UsesCharge), one line.
//   - "explained in the class selection area or next to the training dummies as people spend time there": a human who
//     stays a few seconds near the Class Table, the FF / LOTR tables or the dummies gets the boss fights' colours, the
//     charge and the single-use R (5 lines - two screen texts: one message has room for 200 letters).
// Every text here is fixed (each different game_text message stays in the string pool for good). The places: read once
// a round from the map (FindByName); where the player is: what GuideUpdate already read (no search, no new entity).
// -----------------------------------------------------------------------
DungeonCartoon.NewbieTipCfg <- {
    charge  = true
    tavern  = true
    near    = 300.0   // this close (flat) to a table / a dummy...
    nearZ   = 200.0   // ...and this close in height...
    linger  = 3.0     // ...for this long, all told
    places  = ["dc_class_booth", "dc_class_booth_camp", "dc_ff_table", "dc_lotr_table", "dc_dummy_0", "dc_dummy_1", "dc_dummy_2"]
    chargeLine = "TIP: Hold LEFT CLICK to charge - release when it says FULLY CHARGED"
    // (the boss colours, the charge, the R: 2 + 3 lines on screen)
    keyLines   = "BOSS FIGHTS:  RED ring - get out  |  YELLOW - stand in / share\nGREEN - safe spot  |  BLUE - a human's heal"
    restLines  = "Hold LEFT CLICK to charge - release when it says FULLY CHARGED\nR: Single-use ability - you can't use it in the Tavern.\nIt works once you're out on the road."
    keyColor   = "255 215 0"
    keyY       = 0.30
    restY      = 0.375
    time       = 10.0
}
DungeonCartoon.NewbiePlaces <- null   // (this round's: [Vector, ...] - read the first time someone's checked)
if (!("DC_NewbieSeen" in getroottable()))
    ::DC_NewbieSeen <- {}   // SteamID (or "u" + userid while it's not known) -> { charge = true, tavern = true } - the map's

function DungeonCartoon::NewbieSeenOf(d)
{
    local id = ("PrefsId" in DungeonCartoon) ? DungeonCartoon.PrefsId(d.player) : null
    if (id == null)
        id = "u" + d.userid
    if (!(id in ::DC_NewbieSeen))
        ::DC_NewbieSeen[id] <- {}
    return ::DC_NewbieSeen[id]
}

// From GuideUpdate (every 0.5 s a player, tips on): me = where they are.
function DungeonCartoon::GuideNewbie(d, p, me, now)
{
    local nc = DungeonCartoon.NewbieTipCfg
    if (d.team != DC_HUMAN_TEAM || d.dying)
        return
    local dt = ("newbieAt" in d) ? now - d.newbieAt : 0.0
    d.newbieAt <- now
    local seen = null
    // near a table / a dummy: how long, all told
    if (nc.tavern)
    {
        if (DungeonCartoon.NewbiePlaces == null)
        {
            DungeonCartoon.NewbiePlaces = []
            foreach (n in nc.places)
            {
                local e = Entities.FindByName(null, n)
                if (e != null && e.IsValid())
                    DungeonCartoon.NewbiePlaces.append(e.GetOrigin())
            }
        }
        local near = false
        foreach (at in DungeonCartoon.NewbiePlaces)
        {
            local dx = at.x - me.x, dy = at.y - me.y
            if (dx * dx + dy * dy <= nc.near * nc.near && fabs(at.z - me.z) <= nc.nearZ)
            {
                near = true
                break
            }
        }
        if (!("newbieNear" in d))
            d.newbieNear <- 0.0
        d.newbieNear = near ? d.newbieNear + ((dt > 0.0 && dt < 1.0) ? dt : 0.0) : 0.0
    }
    local gc = DungeonCartoon.GuideCfg
    local tq = DungeonCartoon.TipQueueOf(p)
    if (now < tq.at || (gc.welcome && !DungeonCartoon.HasSeen(p, "welcome")) || DungeonCartoon.MenuOpenFor(p))
        return   // (a tip / the welcome is up or about to be, or the class menu - nothing is written over it: next time)
    if (nc.tavern && d.newbieNear >= nc.linger)
    {
        seen = DungeonCartoon.NewbieSeenOf(d)
        if (!("tavern" in seen))
        {
            seen.tavern <- true
            seen.charge <- true   // (it says the charge too)
            tq.at = now + nc.time
            DungeonCartoon.ScreenText(p, 1, nc.keyLines, nc.keyColor, -1, nc.keyY, nc.time, 0.3, 1.0)
            DungeonCartoon.ScreenText(p, 4, nc.restLines, "255 255 255", -1, nc.restY, nc.time, 0.3, 1.0)
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700BOSS FIGHTS: \x07FF5050RED ring\x07FFFFFF - get out  |  \x07FFE040YELLOW\x07FFFFFF - stand in / share  |  \x0750FF50GREEN\x07FFFFFF - safe spot  |  \x0750A0FFBLUE\x07FFFFFF - a human's heal")
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFFFFFHold LEFT CLICK to charge - release when it says FULLY CHARGED")
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFAA44R: Single-use ability - you can't use it in the Tavern. \x07FFFFFFIt works once you're out on the road.")
            if (gc.sound)
                DungeonCartoon.SoundToPlayer(gc.tipSound, p, 0.5)
            return
        }
    }
    if (nc.charge && DungeonCartoon.UsesCharge(d))
    {
        if (seen == null)
            seen = DungeonCartoon.NewbieSeenOf(d)
        if (!("charge" in seen))
        {
            seen.charge <- true
            tq.at = now + gc.tipGap
            DungeonCartoon.ScreenText(p, 4, nc.chargeLine, gc.tipColor, -1, gc.tipY, gc.tipTime, 0.2, 0.8)
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x078CFFAATIP: \x07FFFFFFHold LEFT CLICK to charge - release when it says FULLY CHARGED")
            if (gc.sound)
                DungeonCartoon.SoundToPlayer(gc.tipSound, p, 0.5)
        }
    }
}

// -----------------------------------------------------------------------
// The welcome, and !dc help
// -----------------------------------------------------------------------
function DungeonCartoon::WelcomeLines(team)
{
    if (team == DC_ZOMBIE_TEAM)
        return ["You're a ZOMBIE. Hit a human ONCE and they become a zombie too.",
                "LEFT CLICK attack   |   RIGHT CLICK your class's special",
                "Some classes also use R or crouch   |   A living boss seals your powers",
                "SHIFT + R: what your class does   |   Type !dc help any time"]   // (b1: the info board)
    return ["You're a HERO. Zombie hits wear you down - your class decides how many you can take!",
            "LEFT CLICK attack (HOLD it to charge)   |   RIGHT CLICK your special",
            "R firebomb   |   E grappling hook (at hook spots)   |   Some barricades can be broken",
            "SHIFT + R: what your class does   |   Type !dc help any time"]   // (b1: the info board)
}

function DungeonCartoon::ShowWelcome(p)
{
    local gc    = DungeonCartoon.GuideCfg
    local lines = DungeonCartoon.WelcomeLines(p.GetTeam())
    local body  = ""
    foreach (l in lines)
        body += ((body == "") ? "" : "\n") + l
    DungeonCartoon.ScreenText(p, 1, "WELCOME TO DUNGEON CARTOON", "255 215 0", -1, gc.welcomeY, gc.welcomeTime, 0.4, 1.0, 0)
    DungeonCartoon.ScreenText(p, 4, body, "255 255 255", -1, gc.welcomeY + 0.045, gc.welcomeTime, 0.6, 1.0)
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700WELCOME TO DUNGEON CARTOON")
    foreach (l in lines)
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFFFFF" + l)
}

// !dc help game: the welcome again and their class's buttons (round 47: the commands are !dc / !dc help - ShowCommands).
function DungeonCartoon::ShowHelp(p)
{
    DungeonCartoon.ShowWelcome(p)
    local d = DungeonCartoon.RecordOf(p)
    if (d != null)
        DungeonCartoon.ShowClassIntro(p, d.cfg)
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07AAAAAAYour commands: \x07FFFFFF!dc")
}

// (round 47 - the user: "what about normal player chat setup as well - for when they use !dc") a player's !dc / !dc help:
// one command a line, what it does in grey - short enough for the chat (like the Tavern's COMMANDS board).
// [command, what it does]; `only`: shown to that class alone (a cfg key it has).
DungeonCartoon.PlayerHelpLines <- [
    ["class", "your class order (or [E] at the Class Table)"],
    ["info", "what your class does - every ability, how many zombie hits it takes (or SHIFT + R)"],   // (b1 - the user)
    ["camera  -  shoulder", "1st / 3rd person, swap shoulder"],
    ["stats  -  marathon  -  achievements", "your records"],
    ["gold", "your gold - creatures drop it; spend it at the shop behind the Tavern's bar"],   // (2026-12-21)
    ["skin  -  trail  -  glow", "wear your unlocks"],
    ["music/tips/callouts/numbers", "on / off, just for you"],
    ["hud", "compact centre text: 2 lines, 1 line, normal (if yours is cut off)"],
    ["stuck", "stuck in scenery? back to the way in"],
    ["skip", "during the map's Warmup: vote to skip it"],   // (2026-12-21 - the user)
    ["mode", "Holy Bolt heals or hurts (Shift + E)", "healBolt"],
    ["follow  -  hunt  -  guard", "your skeletons' orders", "summon"],
    ["help game", "how to play + your class's buttons"],
]

function DungeonCartoon::ShowCommands(p)
{
    local d = DungeonCartoon.RecordOf(p)
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700DUNGEON CARTOON \x07AAAAAA- your commands, type \x07FFFFFF!dc <word>\x07AAAAAA:")
    foreach (c in DungeonCartoon.PlayerHelpLines)
    {
        if (c.len() > 2 && (d == null || d.cfg == null || !(c[2] in d.cfg)))
            continue   // (a class's own: theirs alone)
        DungeonCartoon.PrintEntry(p, "!dc " + c[0], c[1])   // (wrapped to the chat box)
    }
}

// !dc tips: switches their tips off / back on (saved).
// !dc callouts / !dc numbers (round 18 - the user): their own screen only - the warning rings and the numbers over a boss
// are in the world, the same for everyone.
// !dc hud (round 47): compact centre text - for a screen where the tall blocks (a boss's bar, the Cleric's blessing,
// the grapple hint) get cut off. It cycles: normal -> 2 short lines -> 1 line -> normal (saved)
function DungeonCartoon::ToggleHudCompact(p)
{
    local idx = p.entindex()
    local n = DungeonCartoon.HudLinesFor(p)
    if (n == 0)
    {
        DungeonCartoon.HudCompact[idx] <- 2
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0766FF66Compact centre text: 2 LINES \x07AAAAAA- just for you: boss bar + blessing on top, messages under it. \x07FFFFFF!dc hud\x07AAAAAA again: all on ONE line")
    }
    else if (n == 2)
    {
        DungeonCartoon.HudCompact[idx] <- 1
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0766FF66Compact centre text: ONE LINE \x07AAAAAA- messages first. \x07FFFFFF!dc hud\x07AAAAAA again: back to normal")
    }
    else
    {
        delete DungeonCartoon.HudCompact[idx]
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0766FF66Centre text back to normal.")
    }
    DungeonCartoon.SavePrefs(p)
    return DungeonCartoon.HudLinesFor(p)
}

function DungeonCartoon::ToggleCallouts(p)
{
    local idx = p.entindex()
    local off = !(idx in DungeonCartoon.CalloutsOff)
    if (off)
        DungeonCartoon.CalloutsOff[idx] <- true
    else
        delete DungeonCartoon.CalloutsOff[idx]
    DungeonCartoon.Print(p, DC_PRINT_CHAT, off ? "\x07FF6666Boss callouts OFF \x07AAAAAA- just for you: an ultimate still shows in the middle of your screen (!dc callouts to turn them back on)"
        : "\x0766FF66Boss callouts are ON again.")
    DungeonCartoon.SavePrefs(p)
    return off
}

function DungeonCartoon::ToggleNumbers(p)
{
    local idx = p.entindex()
    local off = !(idx in DungeonCartoon.NumbersOff)
    if (off)
        DungeonCartoon.NumbersOff[idx] <- true
    else
        delete DungeonCartoon.NumbersOff[idx]
    DungeonCartoon.Print(p, DC_PRINT_CHAT, off ? "\x07FF6666Hit readouts OFF \x07AAAAAA- just for you (the health of what you hit, in the middle of your screen). !dc numbers to turn them back on"
        : "\x0766FF66Hit readouts are ON again.")
    DungeonCartoon.SavePrefs(p)
    return off
}

function DungeonCartoon::ForgetDisplayPrefs(idx)
{
    foreach (t in [DungeonCartoon.CalloutsOff, DungeonCartoon.NumbersOff])
        if (idx in t)
            delete t[idx]
}

function DungeonCartoon::ToggleTips(p)
{
    local idx = p.entindex()
    if (idx in DungeonCartoon.GuideOff)
    {
        delete DungeonCartoon.GuideOff[idx]
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0766FF66Tips are ON again.")
    }
    else
    {
        DungeonCartoon.GuideOff[idx] <- true
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FF6666Tips are OFF. \x07AAAAAA(!dc tips to turn them back on)")
    }
    DungeonCartoon.SavePrefs(p)
}

// A player left: their slot starts fresh for whoever gets it next.
function DungeonCartoon::ForgetGuide(idx)
{
    if (idx in DungeonCartoon.GuideSeen)
        delete DungeonCartoon.GuideSeen[idx]
    if (idx in DungeonCartoon.GuideOff)
        delete DungeonCartoon.GuideOff[idx]
    if (idx in DungeonCartoon.TipQueue)
        delete DungeonCartoon.TipQueue[idx]
    if (idx in DungeonCartoon.HudCompact)
        delete DungeonCartoon.HudCompact[idx]
}

foreach (snd in [DungeonCartoon.GuideCfg.tipSound, DungeonCartoon.GuideCfg.calloutSound])
    PrecacheSound(snd)

// -----------------------------------------------------------------------
// (2026-10-20 - the user: "Consistent colours: red means get out, yellow means stand in or share, green means safe, blue
// means a human heal. Show the key once at the first arena but only for bosses") the boss fight colour key (the colours:
// core.nut AoeCfg pal* / AoeTeleColor). Server copy: ze_dungeon_cartoon/fixes/telegraphs.nut.
// -----------------------------------------------------------------------
// The key: once a map (DungeonCartoon's own keys outlive a round; a new map a new VM), as the first boss rises - big on
// everyone's screen (2 lines - word for word the Tavern's colour key, NewbieTipCfg.keyLines: one string in the pool) and
// one line in chat
if (!("TeleKeyShown" in DungeonCartoon))
    DungeonCartoon.TeleKeyShown <- false
if (!("TeleKeyCfg" in DungeonCartoon))
    DungeonCartoon.TeleKeyCfg <- {
        enabled = true
        channel = 1        // (the welcome title's / the hotbar's R - the hotbar steps aside while it's up: TextBusy)
        y       = 0.56     // (under the crosshair: clear of the callouts 0.12-0.17, a tip 0.28, the arena's attack card 0.30-0.45
                           // - BossCardCfg - and the boss's name in its film 0.66)
        hold    = 8.0
        color   = "255 215 0"   // (the Tavern key's - NewbieTipCfg.keyColor)
        text    = "BOSS FIGHTS:  RED ring - get out  |  YELLOW - stand in / share\nGREEN - safe spot  |  BLUE - a human's heal"
        chat    = "\x07FFFFFFBoss fight colours: \x07FF321ERED\x07FFFFFF get out, \x07FFDC28YELLOW\x07FFFFFF stand in / share, \x073CFF3CGREEN\x07FFFFFF safe spot, \x073282FFBLUE\x07FFFFFF a human's heal"
    }

if (!("StartBossOwn" in DungeonCartoon))
    DungeonCartoon.StartBossOwn <- DungeonCartoon.StartBoss

function DungeonCartoon::StartBoss(kind, pos = null, yaw = 0.0)
{
    local h = DungeonCartoon.StartBossOwn(kind, pos, yaw)
    if (h != null)
        DungeonCartoon.TeleKey()
    return h
}

function DungeonCartoon::TeleKey()
{
    local k = DungeonCartoon.TeleKeyCfg
    if (DungeonCartoon.TeleKeyShown || !k.enabled)
        return false
    DungeonCartoon.TeleKeyShown = true
    DungeonCartoon.ScreenText(null, k.channel, k.text, k.color, -1, k.y, k.hold, 0.3, 1.0)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, k.chat)
    return true
}
