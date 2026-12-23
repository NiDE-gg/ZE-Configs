// =============================================================================
// Bosses4.nut - SECRET BOSSES (round 46 - the user: "a chance for a secret boss room? A giant giant large spider that
// could reward a new spider character for the zombies ... Secret bosses" / "it should not replace a stage boss, it
// should just appear randomly" / "the room before her: a very large intense cobweb design everywhere, lots of spider
// NPCs, only an inside dungeon"). Included by MapManager.nut after Bosses3.nut - on the same fight system.
//
//   THE BROODMOTHER - a giant spider.
//   Each stage has a SPIDER NEST (the generator: an inside room, webs everywhere, a swarm of spiders - npcs.nut). Some
//   rounds (SecretBossCfg.chance) her LAIR (one room, dc_room_<lair>_in, in no stage's chain) comes right after the Nest
//   on the road: the first human in, she drops from the ceiling on a thread, and webs hold its way out shut (RoomExit)
//   until she dies - or webTimeout passes, and she withdraws into the dark. Zombie powers are NOT sealed: an ambush,
//   the horde follows them in. Every human alive near her when she dies: the achievement boss_broodmother
//   (achievements.nut AchBossDown - Third: it unlocks the Spider zombie class).
//
//   Her model: broodmother.mdl (the second session's spider_build.py) - until it's there, the Cave Spider scaled up
//   (BroodCfg.final false: its idle / walk / run / attack / death; BroodAnim maps her moves onto those).
//
//   (round 47) FIVE MORE - the Drowned Lich, the Frost Witch, the Ember Wyrm, the Mimic King, the Hollow Knight (below
//   the Broodmother): SecretBossCfg.bosses - one of them a secret round, by the road's stage, each after its own room.
// =============================================================================

DungeonCartoon.SecretBossCfg <- {
    chance     = 0.1      // a round's roll (2026-10-25 - the user: "Secret bosses should be more secret like less spawning of them" - was 0.3)
    webTimeout = 210.0    // a lair's seal gives way after this long anyway (the boss withdraws) - no round stalls
    dropTime   = 1.8      // the Broodmother's drop from the ceiling (on a thread)
    sealMsg    = "Webs seal the way out - kill the Broodmother!"
    color      = "170 255 140"
    force      = null     // (testing / an admin: this one, whenever a secret boss rolls - !dc secret <name>)
    // (2026-12-22 - the user: "the snow beast ... it's 100% going to be a seasonal boss for December only ... and that it has
    // a higher chance of spawning during December") month: only then (IsDecember - the server's date); weight: its share of the
    // pick among the ones who can come that round (the others 1). An admin's !dc secret <name> (force) still brings it any time
    seasonal   = { snowbeast = { month = "December", weight = 3 } }
    riseDelay  = 10.0     // (round 47 - the user: "it should give that 10 seconds before it starts") entered -> sealed at once, it rises after this
    // (round 47 - the user: "Go ahead and build them") who, where: the stage they haunt (null: any), the room before their
    // lair (nest: a Spider Nest - else the room's "pre" - the generator), their words
    bosses = {
        broodmother   = { stage = null, pre = "nest", title = "THE BROODMOTHER", color = "170 255 140", chat = "AAFF88",
                          seal = "Webs seal the way out - kill the Broodmother!",
                          gone = "The Broodmother withdraws into the dark... \x07FFFFFFthe webs give way - run!",
                          slain = "THE BROODMOTHER IS SLAIN! \x07FFFFFFHer webs fall away - the way on is open." }
        drowned_lich  = { stage = "1", pre = "ossuary", title = "THE DROWNED LICH", color = "90 230 210", chat = "5AE6D2",
                          seal = "Black water floods the way out - destroy the Drowned Lich!",
                          gone = "The Drowned Lich sinks back into the deep... \x07FFFFFFthe water drains - run!",
                          slain = "THE DROWNED LICH IS DESTROYED! \x07FFFFFFThe water drains away - the way on is open." }
        frost_witch   = { stage = "2", pre = "garden", title = "THE FROST WITCH", color = "160 220 255", chat = "A0DCFF",
                          seal = "A wall of ice seals the way out - kill the Frost Witch!",
                          gone = "The Frost Witch fades into the blizzard... \x07FFFFFFthe ice cracks - run!",
                          slain = "THE FROST WITCH IS SLAIN! \x07FFFFFFThe ice shatters - the way on is open." }
        ember_wyrm    = { stage = "3", pre = "vents", title = "THE EMBER WYRM", color = "255 140 50", chat = "FF8C32",
                          seal = "Fire roars across the way out - slay the Ember Wyrm!",
                          gone = "The Ember Wyrm burrows back into the magma... \x07FFFFFFthe fire dies down - run!",
                          slain = "THE EMBER WYRM IS SLAIN! \x07FFFFFFThe fire dies - the way on is open." }
        mimic_king    = { stage = "4", pre = "hoard", title = "THE MIMIC KING", color = "255 205 110", chat = "FFCD6E",
                          seal = "The vault door slams shut - kill the Mimic King!",
                          gone = "The Mimic King scuttles off with its hoard... \x07FFFFFFthe vault door creaks open - run!",
                          slain = "THE MIMIC KING IS SLAIN! \x07FFFFFFThe vault door swings open - the way on is open." }
        hollow_knight = { stage = null, pre = "armoury", title = "THE HOLLOW KNIGHT", color = "170 130 255", chat = "AA82FF",
                          seal = "Ghost-fire bars the way out - break the Hollow Knight!",
                          gone = "The Hollow Knight's armour falls empty... \x07FFFFFFthe ghost-fire gutters out - run!",
                          slain = "THE HOLLOW KNIGHT IS BROKEN! \x07FFFFFFThe ghost-fire gutters out - the way on is open." }
        // (b1) the Frozen Garden's other one - which of the two, a coin toss (SecretBossChain)
        snowbeast     = { stage = "2", pre = "garden", title = "THE SNOWBEAST", color = "200 235 255", chat = "C8EBFF",
                          seal = "A snowdrift buries the way out - melt the Snowbeast!",
                          gone = "The Snowbeast slumps back into a snowdrift... \x07FFFFFFthe snow slides away - run!",
                          slain = "THE SNOWBEAST MELTS! \x07FFFFFFThe snowdrift slides away - the way on is open." }
        // (2026-12-10) the Clockwork Duet - TWO at once (duo: its partner rises beside it - SecretBossRise; SecretBossDown waits
        // for both), after any stage's Hall of Empty Armour (as the Hollow Knight - a coin toss between them)
        duet_tock     = { stage = null, pre = "armoury", duo = "duet_tick", title = "THE CLOCKWORK DUET", color = "255 190 110", chat = "FFBE6E",
                          seal = "Iron shutters slam over the way out - stop the Clockwork Duet!",
                          gone = "The Clockwork Duet winds down and bows out... \x07FFFFFFthe shutters grind open - run!",
                          slain = "THE CLOCKWORK DUET IS SCRAP! \x07FFFFFFThe shutters grind open - the way on is open." }
        // (2026-12-22) the Orc Warchief and his warband - after any stage's Hall of Empty Armour too
        orc_warchief  = { stage = null, pre = "armoury", title = "THE ORC WARCHIEF", color = "140 220 90", chat = "8CDC5A",
                          seal = "War drums pound - a palisade slams over the way out! Bring down the Orc Warchief!",
                          gone = "The Orc Warchief stomps off to rally his warband... \x07FFFFFFthe palisade topples - run!",
                          slain = "THE ORC WARCHIEF FALLS! \x07FFFFFFHis warband scatters - the way on is open." }
    }
}

DungeonCartoon.BroodCfg <- {
    final = true    // (round 46: broodmother.mdl - npc_models/spider_build.py - her own moves; false: the Cave Spider stand-in)
    model = "models/dungeon_cartoon_models/npcs/broodmother.mdl"
    stand = "models/dungeon_cartoon_models/npcs/npc_spider.mdl"
    // the Cave Spider's sequences for her moves (until her own model)
    standAnims = { idle = "idle", walk = "walk", run = "run", bite = "attack", slam = "attack", spit = "attack", screech = "attack",
                   pounce = "run", hit = "attack", death = "death", death_pose = "death_pose", drop = "idle", lay = "idle" }
}

DC_EveryRound(function() {
    // (2026-12-22: an admin's !dc secret <boss> - every round's road has that one until !dc secret off; it only picked WHICH
    // boss before, so a forced test came only on the 10% roll)
    local sc = DungeonCartoon.SecretBossCfg
    DungeonCartoon.SecretBoss <- { roll = sc.force != null || (sc.chance > 0.0 && RandomFloat(0.0, 1.0) < sc.chance), lair = null, nest = null,
                                   kind = null, armed = false, boss = null, at = 0.0, done = false, duo = null }
})

// The words of the one this round (or the Broodmother's).
function DungeonCartoon::SecretBossWords(kind = null)
{
    local b = DungeonCartoon.SecretBossCfg.bosses
    if (kind == null)
        kind = DungeonCartoon.SecretBoss.kind
    return (kind != null && (kind in b)) ? b[kind] : b.broodmother
}

// ------------------------------------------------------------ the road (journey.nut RoomChain's last step)
// A secret-boss round: one of them, by the road's stage - the room before its lair, then the lair (the room before put on
// the road first, if it isn't).
function DungeonCartoon::SecretBossChain(out)
{
    local sb = DungeonCartoon.SecretBoss
    local cfg = DungeonCartoon.SecretBossCfg
    local rc = DungeonCartoon.JourneyCfg.rooms
    if (!sb.roll || out.len() == 0)
        return out
    // the road's stage (its rooms')
    local stage = null
    foreach (id in out)
        if ((id in rc) && ("stage" in rc[id]) && !("lair" in rc[id]))
        {
            stage = rc[id].stage
            break
        }
    // who can come: a lair of theirs, and the room before it on this stage
    local cands = []
    foreach (kind, b in cfg.bosses)
    {
        if ((b.stage != null && b.stage != stage) || (cfg.force != null && kind != cfg.force) || !(kind in DungeonCartoon.BossTypes))
            continue
        local lair = null, pre = null
        foreach (id, r in rc)
        {
            if (("lair" in r) && r.lair && (("secret" in r) ? r.secret : "broodmother") == kind)
                lair = id
            if (("stage" in r) && r.stage == stage && ((b.pre == "nest") ? (("nest" in r) && r.nest) : (("pre" in r) && r.pre == b.pre)))
                pre = id
        }
        if (lair == null || pre == null)
            continue
        local w = 1
        if (kind in cfg.seasonal)
        {
            local se = cfg.seasonal[kind]
            local inSeason = (se.month == "December") && ("IsDecember" in DungeonCartoon) && DungeonCartoon.IsDecember()
            if (!inSeason && cfg.force != kind)
                continue   // (out of season: not this year's December)
            w = se.weight
        }
        for (local k = 0; k < w; k++)
            cands.append([kind, lair, pre])
    }
    if (cands.len() == 0)
        return out
    cands.sort(function(a, b) { return (a[0] > b[0]) ? 1 : ((a[0] < b[0]) ? -1 : 0) })   // (the table's order isn't fixed - the pick is)
    local pick = cands[(cands.len() > 1) ? RandomInt(0, cands.len() - 1) : 0]
    local lair = pick[1], nest = pick[2]
    local at = out.find(nest)
    if (at == null)
    {
        // (not drawn this time: it takes the place of a plain room of the road - never a boss's, the first or the last)
        local can = []
        foreach (i, id in out)
            if (i > 0 && i < out.len() - 1 && (id in rc) && !("boss" in rc[id]) && ("kind" in rc[id]) && rc[id].kind != "vault"
                && !("setpiece" in rc[id]))
                can.append(i)
        if (can.len() == 0)
            return out
        at = can[RandomInt(0, can.len() - 1)]
        out[at] = nest
    }
    out.insert(at + 1, lair)
    sb.kind = pick[0]
    sb.lair = lair
    sb.nest = nest
    sb.armed = true
    return out
}

// (2026-12-22 - the user: "I want the ability to make the next room appear as a secret boss so I can test it") !dc secret
// <boss> next: its lair goes onto this round's road right after the room the humans are furthest in (the rooms are joined
// by teleports - RoomAfter reads the chain at each way out). Any stage. A lair already on the road and not walked comes off
// it first. Returns the lair's room id, or a reason (a string) it can't.
function DungeonCartoon::SecretBossNext(kind)
{
    local d = DungeonCartoon
    local j = d.Journey
    local sb = d.SecretBoss
    local rc = d.JourneyCfg.rooms
    if (!d.JourneyOn() || !("chain" in j) || j.chain == null || j.chain.len() == 0 || j.phase == "invasion" || j.phase == "break")
        return "only while a stage's road is on (its lobby or out in the rooms)"
    if (sb.boss != null || ("waiting" in sb && sb.waiting))
        return "a secret boss is already up this round"
    if (sb.done)
        return "this round's secret boss is done - restart the round for another"
    local lair = null
    foreach (id, r in rc)
        if (("lair" in r) && r.lair && (("secret" in r) ? r.secret : "broodmother") == kind)
            lair = id
    if (lair == null || !(kind in d.BossTypes))
        return "no lair for " + kind
    if (lair in j.entered)
        return "its lair was walked this round already"
    // an earlier lair, not reached yet: off the road
    if (sb.armed && sb.lair != null && !(sb.lair in j.entered))
    {
        local k = j.chain.find(sb.lair)
        if (k != null)
            j.chain.remove(k)
    }
    local k2 = j.chain.find(lair)
    if (k2 != null)
        j.chain.remove(k2)
    local cur = d.RoomFurthest()
    local at = 0
    if (cur != 0)
    {
        local i = j.chain.find(cur)
        if (i == null || i == j.chain.len() - 1)
            return "the humans are in the road's last room"
        at = i + 1
    }
    j.chain.insert(at, lair)
    sb.roll = true
    sb.kind = kind
    sb.lair = lair
    sb.nest = cur
    sb.armed = true
    return lair
}

// ------------------------------------------------------------ the ambush (journey.nut RoomEnter: the first human in)
// (round 47 - the user: "the boss starts instantly when you enter the room ... it should give that 10 seconds before it
// starts") the first human in: the boss's title and a countdown - and it rises riseDelay seconds later (SecretBossRise).
// (2026-10-20 - the user: "secret bosses just instantly start once you enter their room ... I want to have the 10 seconds
// delay before it spawns so people have time to run to the next room before it happens so it works kinda like how the
// regular bosses work") as an arena's hold: NOTHING is sealed while it counts down (it sealed the way out and caged the
// zombies the moment the first human came in) - the zombies fight on, anyone can still come in, or run on through its way
// out. At the end it seals (the zombies in it to its cage) and rises for whoever is in the lair; nobody there: it stays in
// the dark (done - the road goes on).
function DungeonCartoon::SecretBossEnter(id)
{
    local sb = DungeonCartoon.SecretBoss
    if (!sb.armed || id != sb.lair || sb.boss != null || sb.done || ("waiting" in sb && sb.waiting))
        return
    local cfg = DungeonCartoon.SecretBossCfg
    local kind = (sb.kind != null) ? sb.kind : "broodmother"
    local w = DungeonCartoon.SecretBossWords(kind)
    sb.waiting <- true
    local ser = DungeonCartoon.RoundSerial
    local delay = ("riseDelay" in cfg) ? cfg.riseDelay : 0.0
    local secs = delay.tointeger()
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07" + w.chat + "SECRET BOSS! \x07FFFFFFSomething stirs in here - it rises in " + secs
        + "s. Get in - the way on stays shut until it's beaten.")   // (2026-10-25: the way out sealed from the first human in - SecretBossBlocks)
    if ("BossCardShow" in DungeonCartoon)
        DungeonCartoon.BossCardShow(kind)   // (2026-10-20: its attack card while the countdown runs)
    for (local k = secs; k >= 1; k--)
    {
        local n = k
        DungeonCartoon.Later(delay - n, function() {
            if (DungeonCartoon.RoundSerial != ser || DungeonCartoon.SecretBoss.boss != null || DungeonCartoon.SecretBoss.done)
                return
            DungeonCartoon.ScreenText(null, 3, w.title, w.color, -1, DungeonCartoon.GuideCfg.calloutY, 1.2, 0.0, 0.2)
            DungeonCartoon.ScreenText(null, 2, "It rises in " + n + "s", "255 255 255", -1, DungeonCartoon.GuideCfg.calloutY + 0.05, 1.2, 0.0, 0.2)
        })
    }
    DungeonCartoon.Later(delay, function() {
        if (DungeonCartoon.RoundSerial != ser)
            return
        local sb = DungeonCartoon.SecretBoss
        sb.waiting = false
        if (sb.boss != null || sb.done)
            return
        // (2026-10-20) whoever stayed: it seals and rises for them - nobody stayed: it stays in the dark
        local inside = false
        for (local p = null; p = Entities.FindByClassname(p, "player"); )
            if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.RoomOf(p) == id)
                inside = true
        if (!inside)
        {
            sb.done = true
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07" + w.chat + "Nobody stayed to face it. \x07AAAAAAIt stays in the dark.")
            return
        }
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07" + w.chat + "SECRET BOSS! \x07FFFFFF" + w.seal)
        DungeonCartoon.SecretBossRise(id)   // (it seals the lair - SecretBossSeal: the zombies in it to its cage)
    })
}

// The secret boss itself, riseDelay seconds after the first human came in (SecretBossEnter)
function DungeonCartoon::SecretBossRise(id)
{
    local sb = DungeonCartoon.SecretBoss
    if (!sb.armed || id != sb.lair || sb.boss != null || sb.done)
        return
    local r = DungeonCartoon.JourneyCfg.rooms[id]
    local b = r.bossAt
    local cfg = DungeonCartoon.SecretBossCfg
    local kind = (sb.kind != null) ? sb.kind : "broodmother"
    local w = DungeonCartoon.SecretBossWords(kind)
    local floor = Vector(b[0], b[1], b[2])
    local h = DungeonCartoon.StartBoss(kind, floor, b[3])
    if (h == null)
        return
    local s = h.GetScriptScope()
    s.room <- id   // (round 47 - the user: its death film points the way out - cutscene.nut wayRoom - as an arena boss's)
    sb.boss = s
    sb.at = Time()
    if (("duo" in w) && (w.duo in DungeonCartoon.BossTypes))
    {
        local s2 = DungeonCartoon.DuetAddPartner(s, w.duo, floor, b[3])   // (2026-12-10: a duet - its partner beside it)
        if (s2 != null)
        {
            s2.room <- id
            sb.duo = s2
        }
    }
    DungeonCartoon.SecretBossSeal(id)   // (sealed already at the way in - again, for anyone who came in since)
    if (DungeonCartoon.CutsceneOn && DungeonCartoon.CutsceneState != null && DungeonCartoon.CutsceneState.boss == s)
        return   // (its entrance film brings it in - Cutscene.nut films)
    DungeonCartoon.ScreenText(null, 3, w.title, w.color, -1, DungeonCartoon.GuideCfg.calloutY, 3.5, 0.2, 1.0)
    if (kind != "broodmother")
        return   // (StartBoss's own rise)
    // (not StartBoss's rise out of the floor: down from the dark on a thread)
    local top = Vector(floor.x, floor.y, ("ceil" in r) ? r.ceil - 40.0 : floor.z + 700.0)
    DungeonCartoon.BossSetScale(s, s.bt.scale, 0.0)
    h.SetAbsOrigin(top)
    s.introEnd = Time() + cfg.dropTime + 0.6
    s.invulnUntil = s.introEnd
    DungeonCartoon.BroodAnimNow(s, "drop", false)
    local thread = DungeonCartoon.BossTether(s, top + Vector(0, 0, 40), top, "235 245 230", 4.0, cfg.dropTime + 0.3, 0.5)
    DungeonCartoon.RunOverTime(floor, cfg.dropTime + 0.2, { bs = s, top = top, floor = floor, t0 = Time() }, function(v) {
        if (v.bs.dead || !v.bs.h.IsValid())
            return false
        local k = (Time() - v.t0) / DungeonCartoon.SecretBossCfg.dropTime
        if (k >= 1.0)
        {
            v.bs.h.SetAbsOrigin(v.floor)
            DungeonCartoon.BossShake(v.floor, 14.0, 1600.0, 1.0)
            DungeonCartoon.BossSound("impact", null, v.floor)
            DungeonCartoon.Fx(v.floor + Vector(0, 0, 8), "shockwave", 1.5)
            DungeonCartoon.BossHitRadius(v.bs, v.floor, 220.0, 20.0, 600.0)
            DungeonCartoon.BroodAnimNow(v.bs, "screech", true)
            DungeonCartoon.BossSound("roar", v.bs.h)
            return false
        }
        k = k * k   // (falling faster and faster)
        v.bs.h.SetAbsOrigin(v.top + (v.floor - v.top) * k)
        return true
    })
}

// (her entrance film's "rise" shot - Cutscene.nut "call") down from the dark on a thread, onto her spot, over ev[3] s
function DungeonCartoon::BroodFilmDrop(cs, ev)
{
    local s = cs.boss
    if (s == null || s.dead || !s.h.IsValid())
        return
    local feet = cs.feet
    local up = DC_TraceLine(feet + Vector(0, 0, 40), feet + Vector(0, 0, 900), s.h)
    local top = feet + Vector(0, 0, 40 + 860.0 * up - 60.0)
    cs.revealed = true
    s.h.EnableDraw()
    DungeonCartoon.BossSetScale(s, s.baseScale, 0.0)
    s.h.SetAbsOrigin(top)
    DungeonCartoon.BroodAnimNow(s, "drop", false)
    local time = ev[3]   // (the event: [at, "call", "BroodFilmDrop", its time])
    DungeonCartoon.BossTether(s, top + Vector(0, 0, 60), top, "235 245 230", 4.0, time + 0.2, 0.5)
    DungeonCartoon.RunOverTime(feet, time + 0.3, { bs = s, top = top, feet = feet, t0 = Time() }, function(v) {
        if (v.bs.dead || !v.bs.h.IsValid())
            return false
        local k = (Time() - v.t0) / time
        if (k >= 1.0)
        {
            v.bs.h.SetAbsOrigin(v.feet)
            DungeonCartoon.BossSound("impact", null, v.feet)
            DungeonCartoon.BroodAnimNow(v.bs, "screech", true)
            return false
        }
        v.bs.h.SetAbsOrigin(v.top + (v.feet - v.top) * (k * k))
        return true
    })
}

// (journey.nut RoomExit) its seal holds the way out shut - for humans - while it lives
function DungeonCartoon::SecretBossBlocks(p, id)
{
    local sb = DungeonCartoon.SecretBoss
    if (sb.lair != id || sb.done || p.GetTeam() != DC_HUMAN_TEAM)
        return false
    if (sb.boss == null)
    {
        // (2026-10-25 - the user: "You can walk to the next door in a secret boss room and actually going to the next area. There
        // is no grate or door to block it just like the normal bosses") its countdown: the way out shut for humans already,
        // as an arena's gate - the ones behind still come in; the zombies are caged only when it rises (SecretBossRise)
        if (!(("waiting" in sb) && sb.waiting))
            return false
        DungeonCartoon.CenterMsg(p, DungeonCartoon.SecretBossWords().seal, 1.5)
        return true
    }
    if (Time() - sb.at >= DungeonCartoon.SecretBossCfg.webTimeout)
    {
        DungeonCartoon.SecretBossWithdraw()
        return false
    }
    DungeonCartoon.CenterMsg(p, DungeonCartoon.SecretBossWords().seal, 1.5)
    return true
}

// Time's up: it withdraws (no kill, no reward) - the seal gives way.
// (round 47 - the user: "when the zombies teleport to the boss room they're not teleported to the actual boss stage cage
// for the secret bosses") its lair seals for the zombies, as an arena does: any in it go up to its balcony (the generator
// builds one over every lair - world_build.py balcony), later ones arrive up there (journey.nut: a sealed room's
// arrivals, the zombies'). The humans aren't touched - an ambush on the first one in, not a "get inside" hold.
function DungeonCartoon::SecretBossSeal(id)
{
    if (!("Journey" in DungeonCartoon) || DungeonCartoon.StageDests("dc_room_" + id + "_spec").len() == 0)
        return   // (no cage built: an old map)
    DungeonCartoon.Journey.sealed[id] <- true
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_ZOMBIE_TEAM && !(p.entindex() in DungeonCartoon.Journey.spec)
            && DungeonCartoon.RoomOf(p) == id)
            DungeonCartoon.RoomSpectate(p, id)
}

// ...and lets them down when it's over - dead or gone - as an arena's (journey.nut RoomBossDown: releaseDelay later)
function DungeonCartoon::SecretBossUnseal()
{
    local sb = DungeonCartoon.SecretBoss
    // (2026-12-22 - the user: "every single secret boss has an exit gate like the regular bosses") its portcullis
    // (dc_room_<id>_gate - world_build.py, as an arena's) up 4 s from now, as an arena's boss_dead relay does
    if (sb.lair != null)
    {
        local gate = Entities.FindByName(null, "dc_room_" + sb.lair + "_gate")
        if (gate != null)
            EntFireByHandle(gate, "Open", "", 4.0, null, null)
    }
    if (sb.lair != null && ("Journey" in DungeonCartoon) && (sb.lair in DungeonCartoon.Journey.sealed))
        DungeonCartoon.RoomBossDown(sb.lair)
}

function DungeonCartoon::SecretBossWithdraw()
{
    local sb = DungeonCartoon.SecretBoss
    if (sb.boss == null || sb.done)
        return
    sb.done = true
    DungeonCartoon.SecretBossUnseal()
    local w = DungeonCartoon.SecretBossWords()
    foreach (s in [sb.boss, sb.duo])   // (2026-12-10: a duet's partner too)
    if (s != null && !s.dead && s.h.IsValid())
    {
        s.dead = true
        DungeonCartoon.BossCancelAct(s)
        DungeonCartoon.BossUltCleanup(s)
        DungeonCartoon.BossLeftovers(s)
        DungeonCartoon.GlowsOff(s.h)
        if (s.idx in DungeonCartoon.Summons)
            delete DungeonCartoon.Summons[s.idx]
        if (s.idx in DungeonCartoon.Bosses)
            delete DungeonCartoon.Bosses[s.idx]
        local pos = s.h.GetOrigin()
        if (s.kind == "broodmother")
            DungeonCartoon.BossTether(s, pos + Vector(0, 0, 900), pos, "235 245 230", 4.0, 1.2, 0.5)
        else
            DungeonCartoon.Fx(pos + Vector(0, 0, 8), "gnoll_spell", 1.5)
        s.h.Kill()
        if (("light" in s) && s.light != null && s.light.IsValid())
            s.light.Kill()
        DungeonCartoon.MusicBossDown(false)
    }
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07" + w.chat + w.gone)
}

// (Bosses.nut BossDie) it's dead: the seal falls away
function DungeonCartoon::SecretBossDown(s)
{
    local sb = DungeonCartoon.SecretBoss
    // (2026-12-10) a duet: either of the two - the first to fall gives its class, the other rages; done when both are down
    local w0 = (sb.kind != null && (sb.kind in DungeonCartoon.SecretBossCfg.bosses)) ? DungeonCartoon.SecretBossCfg.bosses[sb.kind] : null
    if (!sb.done && w0 != null && ("duo" in w0) && (s.kind == sb.kind || s.kind == w0.duo))
    {
        if (DungeonCartoon.DuetDown(s))
            return
        sb.boss = s
    }
    else if (DungeonCartoon.DuetPartner(s) != null)
    {
        // (2026-12-21 - the user: "I killed 1 of them but I dont hear the sad music" - !dc boss duet, not its road) a duet
        // raised by hand: the same first fall - its class, the other's rage, the lament - but no lair to hand on
        DungeonCartoon.DuetDown(s, false)
        return
    }
    else
    {
        if (!(s.kind in DungeonCartoon.SecretBossCfg.bosses) || sb.done)
            return
        if (sb.kind != null && s.kind != sb.kind)
            return
    }
    sb.done = true
    // (2026-10-25 - the user: "Zombies teleport too fast into the secret boss arena ... so they tp LATE") the zombies come
    // down later - after its death film, as an arena's (SecretBossAfterDeath, from BossDieRest): it was here, as it fell,
    // and the film used most of releaseDelay up
    local w = DungeonCartoon.SecretBossWords(sb.kind != null ? sb.kind : s.kind)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07" + w.chat + w.slain)
}

// (2026-10-25) a secret boss's fall over (its death film too - BossDieRest): the zombies down from its cage releaseDelay
// from now, as an arena's (its relay dc_room_<id>_boss_dead -> DC_RoomBossDown after the film)
function DungeonCartoon::SecretBossAfterDeath(s)
{
    local sb = DungeonCartoon.SecretBoss
    local bs = DungeonCartoon.SecretBossCfg.bosses
    local mine = s != null && ((s.kind in bs) || (sb.kind != null && (sb.kind in bs) && ("duo" in bs[sb.kind]) && bs[sb.kind].duo == s.kind))
    if (!mine || !sb.done || sb.boss != s)
        return   // (2026-12-21: a duet's partner - Tick - falling last counts too: it isn't a road of its own)
    DungeonCartoon.SecretBossUnseal()   // (round 47: the zombies down from its cage)
    // (2026-12-21 - the user: "Secret bosses dont have the outro camera arrow spawn and we need that on every secret boss")
    // a lair has no dc_room_<id>_boss_dead relay (RoomBossDown), so the arrow over its way on came only from its death
    // film - none (another boss still up, a film already running...): no arrow. Now as an arena's: its film put it up, or
    // it comes up now (Journey's wayAt)
    local id = ("room" in s) ? s.room : sb.lair
    if (id != null && ("Journey" in DungeonCartoon))
    {
        if (("WayShown" in DungeonCartoon) && (id in DungeonCartoon.WayShown))
            delete DungeonCartoon.WayShown[id]
        else
            DungeonCartoon.Journey.wayAt[id] <- Time() + 0.5
    }
}

// ------------------------------------------------------------ her moves' animations
function DungeonCartoon::BroodAnimName(name)
{
    if (DungeonCartoon.BroodCfg.final)
        return name
    local m = DungeonCartoon.BroodCfg.standAnims
    return (name in m) ? m[name] : "idle"
}

function DungeonCartoon::BroodAnimNow(s, name, once)
{
    DungeonCartoon.BossAnim(s, DungeonCartoon.BroodAnimName(name), once)
}

// ------------------------------------------------------------ what her attacks are called
foreach (id, m in {
    bm_bite    = { name = "Fang Strike", basic = true }
    bm_sweep   = { name = "Leg Sweep", basic = true }
    bm_slam    = { name = "Leg Slam",      hint = "both front legs come down - get out of the ring!" }
    bm_web     = { name = "Web Lines",     hint = "web strands shoot down the red lines - sidestep them or be stuck!" }
    bm_venom   = { name = "Venom Spray",   hint = "a cone of venom - get BEHIND her!" }
    bm_pools   = { name = "Acid Pools",    hint = "acid on the rings - don't stand in it!" }
    bm_brood   = { name = "Brood",         hint = "her young pour out - kill them before they swarm you!" }
    bm_pounce  = { name = "Pounce",        hint = "she leaps at the one hanging back - move off the ring!" }
    bm_screech = { name = "Screech",       hint = "everyone near her is thrown back and slowed!" }
    bm_cocoon  = { name = "Cocoon",        hint = "someone's being wrapped - HIT HER to make her let go!" }
    bm_swarm   = { name = "Call the Swarm", hint = "Cave Spiders pour out of the walls - kill them, they hunt you down!" }
})
    DungeonCartoon.BossMoves[id] <- m

// ------------------------------------------------------------ the Broodmother
DungeonCartoon.BossTypes.broodmother <- {
    name = "The Broodmother", short = "BROODMOTHER"
    intro = "*an ear-splitting screech echoes through the webs*"
    model = DungeonCartoon.BroodCfg.final ? DungeonCartoon.BroodCfg.model : DungeonCartoon.BroodCfg.stand
    keepZombiePowers = false   // (round 47 - the user: "make it behave just like the regular boss rooms" - the zombies, caged, lose theirs)
    secret = true
    // (a mid-sized fight - about two minutes for a full server; webTimeout lets them go after 3.5)
    hpBase = 1125.0, hpPerHuman = 600.0   // (round 47 - the user: "secret bosses might have too much HP": was 1500.0 / 800.0)
    scale = DungeonCartoon.BroodCfg.final ? 1.0 : 3.6, radius = 120.0, height = 150.0
    // her body is ~440 wide but only 150 tall: the film's camera distances x2.4 so no shot ends up inside her (Cutscene.nut)
    filmScale = DungeonCartoon.BroodCfg.final ? 2.4 : 1.0
    speed = 280.0
    keepDist = 200.0
    gap = [0.5, 1.0]
    breather = [4, 6], breatherTime = 1.2
    idle = DungeonCartoon.BroodAnimName("idle"), walk = DungeonCartoon.BroodAnimName("walk"), run = DungeonCartoon.BroodAnimName("run")
    ready = DungeonCartoon.BroodAnimName("idle"), hit = DungeonCartoon.BroodAnimName("hit")
    death = DungeonCartoon.BroodAnimName("death"), deathPose = DungeonCartoon.BroodAnimName("death_pose")
    restAnim = DungeonCartoon.BroodAnimName("idle"), leapAnim = DungeonCartoon.BroodAnimName("pounce")   // (round 46: not the humanoid rig's idle_b / melee_1h_slash)
    attacks = [
        { id = "bm_bite",    w = 4, min = 0.0,   max = 260.0,  cd = 0.0,  phase = 0 }
        { id = "bm_sweep",   w = 3, min = 0.0,   max = 330.0,  cd = 3.0,  phase = 0 }
        { id = "bm_slam",    w = 3, min = 0.0,   max = 420.0,  cd = 7.0,  phase = 0 }
        { id = "bm_web",     w = 3, min = 250.0, max = 1400.0, cd = 8.0,  phase = 0, any = true }
        { id = "bm_venom",   w = 3, min = 0.0,   max = 600.0,  cd = 10.0, phase = 0 }
        { id = "bm_pounce",  w = 2, min = 350.0, max = 1100.0, cd = 10.0, phase = 0, any = true }
        { id = "bm_pools",   w = 3, min = 0.0,   max = 1600.0, cd = 12.0, phase = 1, crowd = 5 }
        { id = "bm_brood",   w = 3, min = 0.0,   max = 2000.0, cd = 20.0, phase = 1 }
        { id = "bm_screech", w = 2, min = 0.0,   max = 600.0,  cd = 14.0, phase = 1 }
        { id = "bm_cocoon",  w = 2, min = 0.0,   max = 320.0,  cd = 16.0, phase = 2 }
        { id = "bm_swarm",   w = 4, min = 0.0,   max = 3000.0, cd = 24.0, phase = 0, when = "BroodSwarmRoom" }
    ]
    phases = [
        { at = 0.70, scale = DungeonCartoon.BroodCfg.final ? 1.06 : 3.8, speed = 1.08, gap = 0.85, rate = 1.08, color = "235 255 225",
          shout = "*she rears up - her brood stirs in the webs*" }
        { at = 0.40, scale = DungeonCartoon.BroodCfg.final ? 1.12 : 4.0, speed = 1.16, gap = 0.72, rate = 1.15, color = "215 255 200", glow = "150 255 90",
          shout = "*a screech - venom drips from her fangs*" }
        { at = 0.15, scale = DungeonCartoon.BroodCfg.final ? 1.18 : 4.2, speed = 1.25, gap = 0.6, rate = 1.22, color = "195 255 175", glow = "120 255 60",
          shout = "*she thrashes in a frenzy!*" }
    ]
    // long reach: web globs fall on whoever hangs back (BossFarHit_broodmother: stuck a moment)
    reach = { radius = 110.0, damage = 12.0, push = 150.0, color = "190 255 140", fx = "poison_impact", sound = "impact", name = "web glob", stuck = 1.2 }
    farHit = true
    bite   = { range = 260.0, angle = 50.0, damage = 26.0, push = 500.0, at = 0.40, poison = 3.0 }
    sweep  = { range = 330.0, angle = 110.0, damage = 18.0, push = 650.0, at = 0.45 }
    slam   = { warn = 0.75, ahead = 170.0, radius = 280.0, damage = 32.0, push = 620.0 }
    web    = { warn = 0.9, width = 50.0, range = 1400.0, stuck = 2.0, damage = 10.0, count = [1, 2, 2, 3] }   // (2026-12-20: strands down lines, not rings)
    venom  = { windup = 0.6, time = 1.4, range = 600.0, half = 30.0, every = 0.25, damage = 5.0, poison = 3.0 }
    pools  = { count = [0, 3, 4, 5], warn = 1.1, radius = 130.0, life = 6.0, every = 0.5, damage = 5.0, slow = 0.7 }
    // (2026-10-30 - the user: "their too small to see during the boss": scale 0.39 - was 0.28)
    brood  = { count = [0, 3, 4, 6], perHumans = 6, hpBase = 50.0, hpPerHuman = 6.0, speed = 330.0, scale = 0.39, damage = 9.0, reach = 70.0,
               every = 0.9, max = 10, color = "200 255 180" }
    pounce = { windup = 0.6, flight = 0.7, height = 260.0, radius = 230.0, damage = 28.0, push = 600.0 }
    screech = { warn = 0.6, radius = 600.0, damage = 8.0, push = 700.0, slow = 0.6, slowTime = 2.5 }
    cocoon = { range = 320.0, hold = 3.0, breakFrac = 0.02, every = 0.5, damage = 5.0 }
    // (round 46 - the user: "the broodmother is missing NPC attacks") the dungeon's own Cave Spiders (npcs.nut), called out of
    // the dark round her - a screech, the ring where each crawls out, then they hunt: by phase, and for the crowd
    swarm  = { count = [3, 4, 5, 6], perHumans = 5, ring = [380.0, 820.0], warn = 1.0, max = 14 }
    // ULTIMATE - CEILING DROP: she climbs into the dark above; (2026-12-20 - the user: no more rings on everyone) web
    // strands drop across the whole lair, wave after wave, each wave turned - stand between them - then she crashes down
    // on one of you
    ult = { name = "Ceiling Drop", hint = "she's in the dark above you - stand BETWEEN the falling web strands, then get away from where she lands!",
            climb = 0.9, waves = [0, 3, 4, 5], gap = 1.2, delay = 1.2, strands = 4, spacing = 300.0, length = 1300.0, width = 45.0,
            damage = 14.0, stuck = 1.0, land = 300.0, landDamage = 40.0, landPush = 800.0, tired = 2.5 }
}
PrecacheModel(DungeonCartoon.BossTypes.broodmother.model)
DungeonCartoon.BossSoundSets.broodmother <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                               death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_fire") }
DungeonCartoon.BossTypes.broodmother.sounds <- DungeonCartoon.BossSoundSets.broodmother
foreach (kind, v in DungeonCartoon.BossSoundSets.broodmother)
    DungeonCartoon.PrecacheSoundEntry(v)
::DC_BossBrood <- function() { DungeonCartoon.StartBoss("broodmother") }

// ------------------------------------------------------------ shared bits
// Venom: a little damage every second for `time` s (a human it touched).
function DungeonCartoon::BroodPoison(s, p, time)
{
    if (!p.IsValid() || !p.IsAlive())
        return
    // (2026-10-14 - the user: "poison lasts too long on someone") one poison a player: a new bite / venom hit refreshes it
    // (to `time` from now) - it used to start ANOTHER one each time: the Venom's spray (a hit every 0.25 s) stacked 5-6
    if (!("poisonUntil" in s))
        s.poisonUntil <- {}
    local running = (p in s.poisonUntil) && Time() < s.poisonUntil[p]
    s.poisonUntil[p] <- Time() + time
    if (running)
        return
    DungeonCartoon.RunOverTime(p.GetOrigin(), 60.0, { bs = s, p = p, t0 = Time(), next = Time() + 1.0 }, function(v) {
        if (!v.p.IsValid() || !v.p.IsAlive() || v.p.GetTeam() != DC_HUMAN_TEAM || v.bs.dead
            || !(v.p in v.bs.poisonUntil) || Time() > v.bs.poisonUntil[v.p])
        {
            // (until its latest refresh runs out - poisonUntil; over for any reason: forgotten, so the next bite starts one)
            if (v.p in v.bs.poisonUntil)
                delete v.bs.poisonUntil[v.p]
            return false
        }
        if (Time() >= v.next)
        {
            v.next = Time() + 1.0
            DungeonCartoon.BossDamagePlayer(v.p, 3.0)
        }
        return true
    })
}

// Stuck in webbing: can hardly move, no jumping.
function DungeonCartoon::BroodStuck(p, time)
{
    if (!p.IsValid() || !p.IsAlive())
        return
    DungeonCartoon.ApplySlow(p, 0.15, time)
    DungeonCartoon.NoJump(p, time)
    DungeonCartoon.CenterMsg(p, "WEBBED!", time)
}

function DungeonCartoon::BossFarHit_broodmother(s, spot, r)
{
    foreach (p in DungeonCartoon.BossHumans(spot, r.radius))
    {
        DungeonCartoon.BossHurt(s, p, r.damage, r.push, spot)
        DungeonCartoon.BroodStuck(p, r.stuck)
    }
}

// ------------------------------------------------------------ her attacks
function DungeonCartoon::Boss_bm_bite(s)
{
    local c = s.bt.bite
    local anim = DungeonCartoon.BroodAnimName("bite")
    local T = DungeonCartoon.BossAnimTime(s, anim, 1.0)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "bite", anim, T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local pos = s.h.GetOrigin()
            foreach (p in DungeonCartoon.BossInCone(pos, DungeonCartoon.BossFwd(s), c.range * s.curScale / s.bt.scale, c.angle))
            {
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
                DungeonCartoon.BroodPoison(s, p, c.poison)
            }
        }],
    ])
}

function DungeonCartoon::Boss_bm_sweep(s)
{
    local c = s.bt.sweep
    local anim = DungeonCartoon.BroodAnimName("slam")
    local T = DungeonCartoon.BossAnimTime(s, anim, 1.1)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "sweep", anim, T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
        }],
    ])
}

function DungeonCartoon::Boss_bm_slam(s)
{
    local c = s.bt.slam
    local f = DungeonCartoon.BossFwd(s)
    local at = s.h.GetOrigin() + f * (c.ahead * s.curScale / s.bt.scale)
    at = DungeonCartoon.BossGround(at.x, at.y, s.h.GetOrigin().z)
    DungeonCartoon.BossRing(at, c.radius, c.warn + 0.2)
    DungeonCartoon.BossAct(s, "slam", DungeonCartoon.BroodAnimName("slam"), c.warn + 0.7, [
        [c.warn, function(s) {
            DungeonCartoon.BossSound("impact", null, at)
            DungeonCartoon.BossShake(at, 10.0, 900.0, 0.6)
            DungeonCartoon.Fx(at + Vector(0, 0, 8), "shockwave_b", 1.2)
            DungeonCartoon.BossHitRadius(s, at, c.radius, c.damage, c.push)
        }],
    ])
}

// Web Lines (2026-12-20 - the user: not rings): a strand down a line through each of a few humans - on it, hurt and stuck.
function DungeonCartoon::Boss_bm_web(s)
{
    local c = s.bt.web
    local n = DungeonCartoon.BossByPhase(c.count, s)
    local victims = DungeonCartoon.BossPickSome(s, n, 1400.0)
    if (victims.len() == 0 && s.target != null)
        victims = [s.target]
    local lines = []
    foreach (p in victims)
        if (p.IsValid())
            lines.append(DungeonCartoon.SbLine(s, p.GetOrigin(), c.range, c.warn + 0.2))
    DungeonCartoon.BossAct(s, "web", DungeonCartoon.BroodAnimName("spit"), c.warn + 0.5, [
        [c.warn, function(s) {
            foreach (L in lines)
            {
                DungeonCartoon.BossTether(s, L[0] + Vector(0, 0, 40), L[1] + Vector(0, 0, 40), "235 245 230", 10.0, 0.6, 0.5)
                foreach (p in DungeonCartoon.BossNearSegment(L[0], L[1], c.width))
                {
                    DungeonCartoon.BossHurt(s, p, c.damage, 0.0, p.GetOrigin())
                    DungeonCartoon.BroodStuck(p, c.stuck)
                }
            }
            DungeonCartoon.BossSound("cast", s.h)
        }],
    ])
}

function DungeonCartoon::Boss_bm_venom(s)
{
    local c = s.bt.venom
    local tick = [0.0]
    local hitBy = {}
    DungeonCartoon.BossTell(s, c.windup)
    DungeonCartoon.BossAct(s, "venom", DungeonCartoon.BroodAnimName("spit"), c.windup + c.time + 0.3, [], function(s, t, dt) {
        if (t < c.windup || t > c.windup + c.time || t < tick[0])
            return
        tick[0] = t + c.every
        local pos = s.h.GetOrigin()
        local f = DungeonCartoon.BossFwd(s)
        DungeonCartoon.Fx(pos + f * 160.0 + Vector(0, 0, 60), "poison_impact", 0.5)
        foreach (p in DungeonCartoon.BossInCone(pos, f, c.range, c.half))
        {
            DungeonCartoon.BossHurt(s, p, c.damage, 0.0, pos)
            if (!(p in hitBy))
            {
                hitBy[p] <- true
                DungeonCartoon.BroodPoison(s, p, c.poison)
            }
        }
        // (it sweeps after its target)
        if (s.target != null && s.target.IsValid())
            DungeonCartoon.BossFace(s, s.target.GetOrigin() - pos, dt, 70.0)
    })
}

function DungeonCartoon::Boss_bm_pools(s)
{
    local c = s.bt.pools
    local n = DungeonCartoon.BossByPhase(c.count, s)
    local victims = DungeonCartoon.BossPickSome(s, n, 1600.0)
    local spots = []
    foreach (p in victims)
    {
        local o = p.GetOrigin()
        local sp = DungeonCartoon.BossGround(o.x, o.y, o.z)
        spots.append(sp)
        DungeonCartoon.BossRing(sp, c.radius, c.warn + 0.2, "150 255 80")
    }
    DungeonCartoon.BossAct(s, "pools", DungeonCartoon.BroodAnimName("spit"), c.warn + 0.4, [
        [c.warn, function(s) {
            foreach (sp in spots)
                DungeonCartoon.BossPatch(s, sp, c.radius, c.life, c.every, "150 255 80", "poison_impact", function(bs, p) {
                    DungeonCartoon.BossHurt(bs, p, c.damage, 0.0, p.GetOrigin())
                    DungeonCartoon.ApplySlow(p, c.slow, 0.6)
                })
        }],
    ])
}

function DungeonCartoon::Boss_bm_brood(s)
{
    local c = s.bt.brood
    local n = DungeonCartoon.BossByPhase(c.count, s) + DungeonCartoon.BossForCrowd(s, c.perHumans, 0, 4)
    local alive = DungeonCartoon.BossMinionsAlive(s, "spiderling")
    if (n > c.max - alive)
        n = c.max - alive
    local humans = DungeonCartoon.CountHumansAlive()
    DungeonCartoon.BossAct(s, "brood", DungeonCartoon.BroodAnimName("lay"), 1.4, [
        [0.6, function(s) {
            local pos = s.h.GetOrigin()
            for (local k = 0; k < n; k++)
            {
                local a = RandomFloat(0.0, 6.283)
                local sp = DungeonCartoon.BossGround(pos.x + cos(a) * 160.0, pos.y + sin(a) * 160.0, pos.z)
                local m = DungeonCartoon.SpawnBossMinion(s, sp, "spiderling", c.hpBase + c.hpPerHuman * humans, c.speed, c.scale * s.curScale, c.color,
                    function(m, now, dt) {
                        local t = DungeonCartoon.BossNearestHuman(m.h.GetOrigin(), 2000.0)
                        if (t == null)
                            return
                        local d = t.GetOrigin() - m.h.GetOrigin()
                        if (d.Length() > c.reach)
                            DungeonCartoon.BossMinionChase(m, t, dt)
                        else if (now >= m.nextHit)
                        {
                            m.nextHit = now + c.every
                            m.h.AcceptInput("SetAnimation", DungeonCartoon.BroodAnimName("bite"), null, null)
                            DungeonCartoon.BossHurt(m.boss, t, c.damage, 120.0, m.h.GetOrigin())
                        }
                    })
            }
        }],
    ])
}

function DungeonCartoon::Boss_bm_pounce(s)
{
    local c = s.bt.pounce
    local t = s.target
    if (t == null || !t.IsValid())
        return
    DungeonCartoon.BroodAnimNow(s, "pounce", true)
    DungeonCartoon.BossLeapTo(s, "pounce", t.GetOrigin(), c)
}

function DungeonCartoon::Boss_bm_screech(s)
{
    local c = s.bt.screech
    local pos = s.h.GetOrigin()
    DungeonCartoon.BossRing(pos, c.radius, c.warn + 0.2, "220 255 200")
    DungeonCartoon.BossAct(s, "screech", DungeonCartoon.BroodAnimName("screech"), c.warn + 0.9, [
        [c.warn, function(s) {
            DungeonCartoon.BossSound("roar", s.h)
            DungeonCartoon.BossShake(s.h.GetOrigin(), 8.0, 1200.0, 0.8)
            DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 8), "shockwave", 1.2)
            foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), c.radius))
            {
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, s.h.GetOrigin())
                DungeonCartoon.ApplySlow(p, c.slow, c.slowTime)
            }
        }],
    ])
}

// Cocoon: the nearest one wrapped up - stuck, hurt every half second - until the others hurt her enough (breakFrac x her
// health) or `hold` runs out.
function DungeonCartoon::Boss_bm_cocoon(s)
{
    local c = s.bt.cocoon
    local t = DungeonCartoon.BossNearestHuman(s.h.GetOrigin(), c.range * s.curScale / s.bt.scale)
    if (t == null)
        return
    local hp0 = s.hp
    local next = [0.0]
    DungeonCartoon.BroodStuck(t, c.hold)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444BROODMOTHER \x07FFFFFFis wrapping someone in a cocoon - \x07FFAA00HIT HER!")
    DungeonCartoon.BossAct(s, "cocoon", DungeonCartoon.BroodAnimName("bite"), c.hold, [], function(s, tt, dt) {
        if (!t.IsValid() || !t.IsAlive() || t.GetTeam() != DC_HUMAN_TEAM || hp0 - s.hp >= s.maxhp * c.breakFrac)
        {
            if (t.IsValid())
            {
                DungeonCartoon.ApplySlow(t, 1.0, 0.1)
                DungeonCartoon.CenterMsg(t, "FREED!", 1.0)
            }
            s.act.total = 0.0   // (let go)
            return
        }
        if (tt >= next[0])
        {
            next[0] = tt + c.every
            DungeonCartoon.BossDamagePlayer(t, c.damage)
        }
    })
}

// Call the Swarm: Cave Spiders - real creatures (npcs.nut MobSpawn) - crawl out round her
function DungeonCartoon::BossWhen_BroodSwarmRoom(s)
{
    return ("MobSpawn" in DungeonCartoon) && DungeonCartoon.MobAlive() < DungeonCartoon.MobCfg.maxAlive - 2
}

function DungeonCartoon::Boss_bm_swarm(s)
{
    local c = s.bt.swarm
    local n = DungeonCartoon.BossByPhase(c.count, s) + DungeonCartoon.BossForCrowd(s, c.perHumans, 0, 4)
    local room = DungeonCartoon.MobCfg.maxAlive - DungeonCartoon.MobAlive()
    if (n > room)
        n = room
    if (n > c.max)
        n = c.max
    local pos = s.h.GetOrigin()
    local stage = DungeonCartoon.StageId()
    local el = DungeonCartoon.MobElementOf(stage)
    local spots = []
    for (local k = 0; k < n; k++)
    {
        local a = RandomFloat(0.0, 6.283)
        local d = RandomFloat(c.ring[0], c.ring[1])
        local sp = DungeonCartoon.BossGround(pos.x + cos(a) * d, pos.y + sin(a) * d, pos.z)
        if (DC_TraceLine(pos + Vector(0, 0, 40), sp + Vector(0, 0, 40), s.h) < 0.95)
            sp = DungeonCartoon.BossGround(pos.x + cos(a) * d * 0.4, pos.y + sin(a) * d * 0.4, pos.z)   // (a wall in the way: nearer)
        spots.append(sp)
        DungeonCartoon.BossRing(sp, 70.0, c.warn + 0.2, "190 255 140")
    }
    DungeonCartoon.BossAct(s, "swarm", DungeonCartoon.BroodAnimName("screech"), c.warn + 0.8, [
        [0.1, function(s) { DungeonCartoon.BossSound("roar", s.h) }],
        [c.warn, function(s) {
            local lair = DungeonCartoon.SecretBoss.lair
            foreach (sp in spots)
            {
                DungeonCartoon.Fx(sp + Vector(0, 0, 8), "dc_dust_burst", 0.8)
                DungeonCartoon.MobByBoss++
                DungeonCartoon.MobSpawn("spider", sp, el, lair)   // (the Broodmother's: no gold - achievements.nut GoldDrop)
                DungeonCartoon.MobByBoss--
            }
        }],
    ])
}

// ULTIMATE - CEILING DROP
function DungeonCartoon::BossUlt_broodmother(s)
{
    local u = s.bt.ult
    local pos = s.h.GetOrigin()
    local sb = DungeonCartoon.SecretBoss
    local rc = DungeonCartoon.JourneyCfg.rooms
    local ceil = (sb.lair != null && (sb.lair in rc) && ("ceil" in rc[sb.lair])) ? rc[sb.lair].ceil - 60.0 : pos.z + 700.0
    local waves = DungeonCartoon.BossByPhase(u.waves, s)
    local total = u.climb + waves * u.gap + u.delay + 0.6
    local last = [pos]
    local a0 = RandomFloat(0.0, 3.1416)
    DungeonCartoon.BossTether(s, Vector(pos.x, pos.y, ceil + 60.0), pos, "235 245 230", 4.0, u.climb + 0.3, 0.5)
    local ev = [[u.climb, function(s) { s.h.SetAbsOrigin(Vector(pos.x, pos.y, ceil)) }]]
    for (local w = 0; w < waves; w++)
    {
        // (2026-12-20) parallel strands across the lair, each wave turned and shifted - stand between them
        local ang = a0 + w * 1.0472 + RandomFloat(-0.25, 0.25)
        local shift = RandomFloat(0.0, u.spacing)
        ev.append([u.climb + w * u.gap, function(s) {
            local d = Vector(cos(ang), sin(ang), 0), side = Vector(-sin(ang), cos(ang), 0)
            local segs = []
            for (local k = 0; k < u.strands; k++)
            {
                local off = (k - (u.strands - 1) * 0.5) * u.spacing + shift - u.spacing * 0.5
                local mid = DungeonCartoon.BossGround(pos.x + side.x * off, pos.y + side.y * off, pos.z)
                local a = mid - d * (u.length * 0.5)
                DungeonCartoon.AoeBar(a, d, u.length, "220 255 200", u.delay)
                segs.append([a, a + d * u.length])
            }
            DungeonCartoon.RunOverTime(pos, u.delay + 0.3, { bs = s, segs = segs }, function(v) {
                if (Time() - v.started < u.delay)
                    return true
                if (v.bs.dead)
                    return false
                local hit = {}
                foreach (sg in v.segs)
                {
                    DungeonCartoon.Fx((sg[0] + sg[1]) * 0.5 + Vector(0, 0, 10), "poison_impact", 0.8)
                    foreach (p in DungeonCartoon.BossNearSegment(sg[0], sg[1], u.width))
                        if (!(p in hit))
                        {
                            hit[p] <- true
                            DungeonCartoon.BossHurt(v.bs, p, u.damage, 0.0, p.GetOrigin())
                            DungeonCartoon.BroodStuck(p, u.stuck)
                        }
                }
                return false
            })
        }])
    }
    // the crash: on one of them
    ev.append([u.climb + waves * u.gap, function(s) {
        local who = DungeonCartoon.BossEveryone(s, 3000.0, 1)
        if (who.len() > 0)
        {
            local o = who[0].GetOrigin()
            last[0] = DungeonCartoon.BossGround(o.x, o.y, o.z)
        }
        DungeonCartoon.BossRing(last[0], u.land, u.delay, DungeonCartoon.BossCfg.warnColor)
    }])
    ev.append([u.climb + waves * u.gap + u.delay, function(s) {
        s.h.SetAbsOrigin(last[0])
        DungeonCartoon.BossSound("impact", null, last[0])
        DungeonCartoon.BossShake(last[0], 16.0, 1800.0, 1.2)
        DungeonCartoon.Fx(last[0] + Vector(0, 0, 8), "shockwave", 1.8)
        DungeonCartoon.BossHitRadius(s, last[0], u.land, u.landDamage, u.landPush)
    }])
    DungeonCartoon.BossAct(s, "ult", DungeonCartoon.BroodAnimName("pounce"), total, ev, null, function(s) {
        if (!s.dead)
            DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// =============================================================================
// (round 47 - the user: "Go ahead and build them") FIVE MORE SECRET BOSSES - on the same road as the Broodmother: some rounds
// (SecretBossCfg) one of them, by the road's stage, waits in its lair after the room before it (the generator: the Flooded
// Ossuary, the Frozen Garden, the Magma Vents, the Treasure Hoard, the Hall of Empty Armour). Their models and moves:
// npc_models/secret_build.py + secret_export.py - every one's sequences: idle walk run swing slam cast roar leap hit death
// death_pose (the Wyrm's rise too). Each: every human near when it dies - the achievement boss_<kind> (its zombie class).
//   THE DROWNED LICH (stage 1)  - trident, tidal bolts, riptide, drowning pools, anchor hook, bubble prison, the deep's
//                                 dead, a coral ward; THE FLOOD
//   THE FROST WITCH (stage 2)   - staff, ice lance, frost nova, shard storm, flash freeze, mirror images, glacial walls,
//                                 hail; HALL OF MIRRORS
//   THE EMBER WYRM (stage 3)    - bite, tail lash, fire breath, burrow, magma spit, molten coil, eruption, lava worms;
//                                 CATACLYSM
//   THE MIMIC KING (stage 4)    - chomp, claws, tongue lash, coin spray, scuttle rush, the hoard wakes, crown toss, gem
//                                 glare; JACKPOT
//   THE HOLLOW KNIGHT (any)     - soul cleave, oathbreaker, soul dash, phantom blades, hollow echo, riposte, shatterplunge;
//                                 DISASSEMBLED
//   THE SNOWBEAST (stage 2, b1) - shiv stab, candy cane sweep, grabber claw, snowball volley, pipe smoke, rolling snowball,
//                                 gift wrapped, snow mimics; AVALANCHE
// =============================================================================

// ------------------------------------------------------------ shared moves
// A bite / a thrust: everyone in a cone in front, at `at` of its swing.
function DungeonCartoon::SbCone(s, name, anim, c)
{
    local T = DungeonCartoon.BossAnimTime(s, anim, 1.0)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, name, anim, T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local pos = s.h.GetOrigin()
            foreach (p in DungeonCartoon.BossInCone(pos, DungeonCartoon.BossFwd(s), c.range * s.curScale / s.bt.scale, c.angle))
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
        }],
    ])
}

// A sweep: the arc in front.
function DungeonCartoon::SbArc(s, name, anim, c)
{
    local T = DungeonCartoon.BossAnimTime(s, anim, 1.1)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, name, anim, T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
        }],
    ])
}

// Pulled toward `to` (on the ground: no lift unless `up`).
function DungeonCartoon::SbPull(p, to, speed, up = 0.0)
{
    if (!p.IsValid() || !p.IsAlive())
        return
    local d = to - p.GetOrigin()
    d.z = 0.0
    local l = d.Length()
    if (l < 1.0)
        return
    local v = p.GetAbsVelocity()
    p.SetAbsVelocity(Vector(v.x * 0.4 + d.x / l * speed, v.y * 0.4 + d.y / l * speed, (up > 0.0) ? up : v.z))
}

// A line from it toward `at` (`len`, stopped short of a wall), warned `warn` s - [start, end, dir].
function DungeonCartoon::SbLine(s, at, len, warn)
{
    local a = s.h.GetOrigin() + Vector(0, 0, 10)
    local d = at - a
    d.z = 0.0
    if (d.LengthSqr() < 1.0)
        d = DungeonCartoon.BossFwd(s)
    d.Norm()
    local b = DungeonCartoon.BossReach(s, a + Vector(0, 0, 40), d, len) - Vector(0, 0, 40)
    DungeonCartoon.BossLine(a, d, (b - a).Length(), 48.0, warn)
    DungeonCartoon.BossFaceNow(s, d)
    return [a, b, d]
}

// Hidden (under the floor / in a mirror / scattered): drawn or not, no damage taken while hidden.
function DungeonCartoon::SbHide(s, hide, time = 0.0)
{
    if (!s.h.IsValid())
        return
    if (hide)
    {
        s.h.DisableDraw()
        s.invulnUntil = Time() + time
    }
    else
        s.h.EnableDraw()
    s.sbHidden <- hide
}

// A hook / a tongue down a line: the first human on it is hurt and dragged back to it.
function DungeonCartoon::SbHook(s, name, anim, c)
{
    local t = s.target
    if (t == null || !t.IsValid())
        return
    local L = DungeonCartoon.SbLine(s, t.GetOrigin(), c.range, c.warn)
    DungeonCartoon.BossAct(s, name, anim, c.warn + 0.6, [
        [c.warn, function(s) {
            DungeonCartoon.BossTether(s, L[0] + Vector(0, 0, 70), L[1] + Vector(0, 0, 40), c.color, 10.0, 0.45, 1.0)
            DungeonCartoon.BossSound("swing", s.h)
            local best = null, bd = 1e9
            foreach (p in DungeonCartoon.BossNearSegment(L[0], L[1], c.width))
            {
                local dd = (p.GetOrigin() - L[0]).Length()
                if (dd < bd)
                {
                    bd = dd
                    best = p
                }
            }
            if (best == null)
                return
            DungeonCartoon.Fx(best.GetOrigin() + Vector(0, 0, 40), c.fx, 0.8)
            DungeonCartoon.BossHurt(s, best, c.damage, 0.0, L[0])
            DungeonCartoon.SbPull(best, s.h.GetOrigin(), c.pull, 220.0)
            DungeonCartoon.ApplySlow(best, 0.3, c.stuck)
            DungeonCartoon.CenterMsg(best, c.msg, 1.2)
        }],
    ])
}

// Its own creatures (npcs.nut MobSpawn) crawl out round it - like the Broodmother's Call the Swarm (when: BroodSwarmRoom).
function DungeonCartoon::SbSwarm(s, name, anim, c, kinds)
{
    if (!("MobSpawn" in DungeonCartoon))
        return
    local n = DungeonCartoon.BossByPhase(c.count, s) + DungeonCartoon.BossForCrowd(s, c.perHumans, 0, 4)
    local room = DungeonCartoon.MobCfg.maxAlive - DungeonCartoon.MobAlive()
    if (n > room)
        n = room
    if (n > c.max)
        n = c.max
    local pos = s.h.GetOrigin()
    local el = DungeonCartoon.MobElementOf(DungeonCartoon.StageId())
    local spots = []
    for (local k = 0; k < n; k++)
    {
        local a = RandomFloat(0.0, 6.283)
        local d = RandomFloat(c.ring[0], c.ring[1])
        local sp = DungeonCartoon.BossGround(pos.x + cos(a) * d, pos.y + sin(a) * d, pos.z)
        if (DC_TraceLine(pos + Vector(0, 0, 40), sp + Vector(0, 0, 40), s.h) < 0.95)
            sp = DungeonCartoon.BossGround(pos.x + cos(a) * d * 0.4, pos.y + sin(a) * d * 0.4, pos.z)
        spots.append(sp)
        DungeonCartoon.BossRing(sp, 70.0, c.warn + 0.2, c.color)
    }
    DungeonCartoon.BossAct(s, name, anim, c.warn + 0.8, [
        [0.1, function(s) { DungeonCartoon.BossSound("roar", s.h) }],
        [c.warn, function(s) {
            local lair = DungeonCartoon.SecretBoss.lair
            foreach (k, sp in spots)
            {
                DungeonCartoon.Fx(sp + Vector(0, 0, 8), "dc_dust_burst", 0.8)
                DungeonCartoon.MobByBoss++
                DungeonCartoon.MobSpawn(kinds[k % kinds.len()], sp, el, lair)   // (a boss's: no gold)
                DungeonCartoon.MobByBoss--
            }
        }],
    ])
}

// Safe ground (the Flood, the Cataclysm): rings round it - everyone outside all of them is hurt, over and over.
function DungeonCartoon::SbSafeZones(s, u, anim)
{
    local pos = s.h.GetOrigin()
    local spots = []
    local n = DungeonCartoon.BossByPhase(u.zones, s)
    local a0 = RandomFloat(0.0, 6.283)
    for (local k = 0; k < n; k++)
    {
        local a = a0 + k * 6.283 / n
        local d = RandomFloat(u.ring[0], u.ring[1])
        local sp = DungeonCartoon.BossGround(pos.x + cos(a) * d, pos.y + sin(a) * d, pos.z)
        if (DC_TraceLine(pos + Vector(0, 0, 40), sp + Vector(0, 0, 40), s.h) < 0.95)
            sp = DungeonCartoon.BossGround(pos.x + cos(a) * d * 0.45, pos.y + sin(a) * d * 0.45, pos.z)
        spots.append(sp)
        DungeonCartoon.BossRing(sp, u.zoneRadius, u.warn + u.time, u.safeColor)
        DungeonCartoon.BossGlow(sp + Vector(0, 0, 30), u.safeColor, 1.2, u.warn + u.time, 220)
    }
    foreach (p in DungeonCartoon.BossHumans(pos, DungeonCartoon.BossCfg.hudRange))
        DungeonCartoon.CenterMsg(p, u.msg, 2.5)
    local st = { next = 0.0 }
    DungeonCartoon.BossAct(s, "ult", anim, u.warn + u.time + 0.4, [
        [0.0, function(s) { DungeonCartoon.BossSound("roar", s.h) }],
        [u.warn, function(s) { DungeonCartoon.BossShake(pos, 6.0, 2400.0, u.time) }],
    ], function(s, tt, dt) {
        if (tt < u.warn || tt > u.warn + u.time || tt < st.next)
            return
        st.next = tt + u.every
        foreach (p in DungeonCartoon.BossHumans(pos, 3000.0))
        {
            local o = p.GetOrigin()
            local safe = false
            foreach (sp in spots)
            {
                local dx = o.x - sp.x, dy = o.y - sp.y
                if (dx * dx + dy * dy <= u.zoneRadius * u.zoneRadius)
                {
                    safe = true
                    break
                }
            }
            if (safe)
                continue
            DungeonCartoon.BossHurt(s, p, u.damage, 0.0, o)
            DungeonCartoon.ApplySlow(p, u.slow, u.every + 0.2)
            if (RandomInt(0, 2) == 0)
                DungeonCartoon.Fx(o + Vector(0, 0, 6), u.fx, 0.6)
        }
    }, function(s) {
        if (!s.dead)
            DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// =============================================================================
// (2026-12-11 - the user: "So many green circles ... doing the same ultimate is so bad - make it more unique") the Lich,
// the Wyrm, the Snowbeast and the Clockwork Duet all had SbSafeZones (get onto a GREEN ring). Each has its own now:
// The Undertow (run against the pull), Searing Sky (keep moving), Snow Walls (find the gap), Clockwork (jump / duck).
// =============================================================================

// A pooled beam (BossBeam) it moves itself - its ends follow; cleaned up with the ultimate.
function DungeonCartoon::UltBeam(s, a, b, life, color, width)
{
    if (!("ultEnts" in s))
        s.ultEnts <- []
    local es = DungeonCartoon.BossBeam(a, b, life, { color = color, sa = 0.5, sb = 0.9, aa = 255, ab = 255, alpha = 255, width = width, noise = 0.0 })
    foreach (e in es)
        if (e != null)
            s.ultEnts.append(e)
    return es
}
function DungeonCartoon::UltBeamMove(es, a, b)
{
    if (es[0] != null && es[0].IsValid())
        es[0].SetAbsOrigin(a)
    if (es[1] != null && es[1].IsValid())
        es[1].SetAbsOrigin(b)
    if (es[2] != null && es[2].IsValid())
        es[2].SetAbsOrigin(a)
}
function DungeonCartoon::UltSecs(left)
{
    return ((left > 0.0) ? (left + 0.99).tointeger() : 0) + "s"
}
function DungeonCartoon::UltDone(s, u)
{
    DungeonCartoon.BossUltCleanup(s)
    if (s.dead)
        return
    DungeonCartoon.BossAnim(s, s.bt.idle)
    DungeonCartoon.BossExhaust(s, u.tired)
}

// ------------------------------------------------------------ The Undertow (the Drowned Lich)
function DungeonCartoon::UltUndertow(s, u)
{
    local c = s.h.GetOrigin()
    local total = u.warn + u.time
    local pull = DungeonCartoon.BossByPhase(u.pull, s)
    DungeonCartoon.BossRing(c, u.eye, total, u.eyeColor)
    DungeonCartoon.BossRing(c, 480.0, total, u.color, 18)
    DungeonCartoon.BossRing(c, 900.0, total, u.color, 24)
    local st = { spin = RandomFloat(0.0, 6.283), fxAt = 0.0, hurtAt = 0.0 }
    DungeonCartoon.BossAct(s, "ult", "cast", total, [
        [0.0, function(s) { DungeonCartoon.BossSound("roar", s.h) }],
        [u.warn, function(s) { DungeonCartoon.BossShake(c, 5.0, 2400.0, u.time) }],
    ], function(s, t, dt) {
        s.ultTag <- "INVULNERABLE - RUN AGAINST THE PULL (" + DungeonCartoon.UltSecs(total - t) + ")"
        // the swirl: three arms of spray turning in
        st.spin += 2.6 * dt
        if (t >= st.fxAt)
        {
            st.fxAt = t + 0.25
            for (local k = 0; k < 3; k++)
            {
                local a = st.spin + k * 2.094
                local r = 260.0 + 260.0 * ((t * 1.7 + k * 0.33) % 1.0)
                DungeonCartoon.Fx(c + Vector(cos(a) * r, sin(a) * r, 8.0), "frostbolt_impact", 0.5)
            }
        }
        if (t < u.warn)
            return
        local ramp = 0.85 + 0.15 * ((t - u.warn) / u.time)   // (it pulls harder as it goes - 2026-12-22: from 0.85, was 0.75; 0.6 before)
        local hurt = t >= st.hurtAt
        if (hurt)
            st.hurtAt = t + u.every
        foreach (p in DungeonCartoon.BossHumans(c, u.reach))
        {
            local o = p.GetOrigin()
            local dx = c.x - o.x, dy = c.y - o.y
            local d = sqrt(dx * dx + dy * dy)
            if (d <= u.eye)
            {
                if (hurt)
                {
                    DungeonCartoon.BossHurt(s, p, u.damage, 0.0, c)
                    DungeonCartoon.ApplySlow(p, u.slow, u.every + 0.2)
                    DungeonCartoon.Fx(o + Vector(0, 0, 6), "frostbolt_impact", 0.6)
                }
                continue
            }
            // dragged in - like a conveyor: the ground's friction holds a standing player at about `pull` u/s
            local v = p.GetAbsVelocity()
            local k = pull * 4.0 * ramp * dt * (((p.GetFlags() & FL_ONGROUND) != 0) ? 1.0 : u.air)   // (in the air: no friction - was 0.4)
            p.SetAbsVelocity(Vector(v.x + dx / d * k, v.y + dy / d * k, v.z))
        }
    }, function(s) { DungeonCartoon.UltDone(s, u) })
}

// ------------------------------------------------------------ Searing Sky (the Ember Wyrm)
function DungeonCartoon::UltSearingSky(s, u)
{
    local c = s.h.GetOrigin()
    local total = u.warn + u.time
    local st = { at = 0.0, seen = {} }   // seen[player] = [where they were a sample ago, two samples ago]
    DungeonCartoon.BossAct(s, "ult", "roar", total, [
        [0.0, function(s) { DungeonCartoon.BossSound("roar", s.h) }],
        [u.warn, function(s) { DungeonCartoon.BossShake(c, 4.0, 2400.0, u.time) }],
    ], function(s, t, dt) {
        s.ultTag <- "INVULNERABLE - KEEP MOVING (" + DungeonCartoon.UltSecs(total - t) + ")"
        if (t < st.at)
            return
        st.at = t + u.sample
        local strikes = 0
        foreach (p in DungeonCartoon.BossHumans(c, DungeonCartoon.BossCfg.hudRange))
        {
            local o = p.GetOrigin()
            local was = (p in st.seen) ? st.seen[p] : null
            st.seen[p] <- [o, (was != null) ? was[0] : null]
            if (t < u.warn || was == null || was[1] == null || strikes >= u.max)
                continue
            local dx = o.x - was[1].x, dy = o.y - was[1].y
            if (dx * dx + dy * dy > u.still * u.still)
                continue
            // stood (about) still a whole second: an ember comes down on that spot
            strikes++
            st.seen[p] <- [o, null]   // (a fresh second before the next)
            local spot = o
            DungeonCartoon.BossRing(spot, u.radius, u.delay, u.color, 10)
            DungeonCartoon.CenterMsg(p, "EMBER ON YOU - MOVE!", u.delay)
            DungeonCartoon.RunOverTime(spot, u.delay + 0.5, { bs = s, spot = spot }, function(v) {
                if (Time() - v.started < u.delay)
                    return true
                if (!v.bs.dead)
                {
                    DungeonCartoon.Fx(v.spot + Vector(0, 0, 10), "fireball_impact", 0.9)
                    DungeonCartoon.BossHitRadius(v.bs, v.spot, u.radius, u.damage, u.push)
                }
                return false
            })
        }
    }, function(s) { DungeonCartoon.UltDone(s, u) })
}

// ------------------------------------------------------------ Snow Walls (the Snowbeast)
function DungeonCartoon::UltSnowWalls(s, u)
{
    local c = s.h.GetOrigin()
    local n = DungeonCartoon.BossByPhase(u.waves, s)
    local speed = DungeonCartoon.BossByPhase(u.speed, s)
    local gap = DungeonCartoon.BossByPhase(u.gap, s)
    // (2026-12-21 - the user: "does it stretch long enough for the arena that he has?" - no: 1800 wide, swept 950 either
    // side of him, in a grotto ~3200 across - you walked round its ends) each wave measured on the room: traced to the
    // walls behind, ahead and to both sides (the farthest of three parallel lines - a pillar doesn't cut it short), capped
    // at u.reach; the wall starts at the wall behind, ends at the one ahead and spans side wall to side wall
    local eye = c + Vector(0, 0, 40)
    local far = function(dir, side) {
        local best = 0.0
        foreach (off in [-u.probe, 0.0, u.probe])
        {
            local o = eye + side * off
            local l = u.reach * DC_TraceLine(o, o + dir * u.reach, s.h)
            if (l > best)
                best = l
        }
        return (best > u.minReach) ? best : u.minReach
    }
    local waves = []
    local a0 = RandomFloat(0.0, 6.283)
    local at = 0.0, most = 0.0
    for (local i = 0; i < n; i++)
    {
        local a = a0 + i * 2.4 + RandomFloat(-0.4, 0.4)   // (each from a new side)
        local dir = Vector(cos(a), sin(a), 0.0), side = Vector(-sin(a), cos(a), 0.0)
        local back = far(dir * -1.0, side), ahead = far(dir, side), left = far(side * -1.0, dir), right = far(side, dir)
        // the gap: anywhere across, but not hard against a wall, nor farther than gapRange from where he stands
        local g0 = -left + gap * 0.5 + u.gapEdge, g1 = right - gap * 0.5 - u.gapEdge
        if (g0 < -u.gapRange) g0 = -u.gapRange
        if (g1 > u.gapRange) g1 = u.gapRange
        local run = (back + ahead) / speed
        waves.append({ start = at, dir = dir, side = side, from = back, to = ahead, left = left, right = right, run = run,
                       gap = (g1 > g0) ? RandomFloat(g0, g1) : 0.0 })
        at += u.warn + run + u.between
        foreach (r in [back, ahead, left, right])
            if (r > most)
                most = r
    }
    local total = at
    // the wall: two halves (low and high) either side of the gap, and two posts at the gap's edges
    local bm = []
    foreach (k in [0, 1, 2, 3])
        bm.append(DungeonCartoon.UltBeam(s, c, c, total, u.color, 34.0))
    local posts = [DungeonCartoon.UltBeam(s, c, c, total, u.gapColor, 16.0), DungeonCartoon.UltBeam(s, c, c, total, u.gapColor, 16.0)]
    local st = { w = -1, wx = -1, x = -waves[0].from, hit = {} }
    DungeonCartoon.BossAct(s, "ult", "roar", total, [[0.0, function(s) { DungeonCartoon.BossSound("roar", s.h) }]], function(s, t, dt) {
        local w = 0
        while (w + 1 < waves.len() && t >= waves[w + 1].start)
            w++
        local wv = waves[w]
        local tw = t - wv.start
        if (w != st.w)
        {
            st.w = w
            st.hit = {}
            DungeonCartoon.BossSound("roar", s.h)
            foreach (p in DungeonCartoon.BossHumans(c, DungeonCartoon.BossCfg.hudRange))
                DungeonCartoon.CenterMsg(p, "A WALL OF SNOW - GET TO THE GAP!", u.warn)
        }
        if (w != st.wx)
        {
            st.wx = w
            st.x = -wv.from
        }
        local prev = st.x
        local x = -wv.from + speed * ((tw > u.warn) ? (tw - u.warn) : 0.0)
        if (x > wv.to)
            x = wv.to
        st.x = x
        local g0 = wv.gap - gap * 0.5, g1 = wv.gap + gap * 0.5
        local mid = c + wv.dir * x
        foreach (k, z in [22.0, 70.0])
        {
            DungeonCartoon.UltBeamMove(bm[k * 2], mid + wv.side * -wv.left + Vector(0, 0, z), mid + wv.side * g0 + Vector(0, 0, z))
            DungeonCartoon.UltBeamMove(bm[k * 2 + 1], mid + wv.side * g1 + Vector(0, 0, z), mid + wv.side * wv.right + Vector(0, 0, z))
        }
        DungeonCartoon.UltBeamMove(posts[0], mid + wv.side * g0, mid + wv.side * g0 + Vector(0, 0, 160.0))
        DungeonCartoon.UltBeamMove(posts[1], mid + wv.side * g1, mid + wv.side * g1 + Vector(0, 0, 160.0))
        s.ultTag <- "INVULNERABLE - FIND THE GAP (" + DungeonCartoon.UltSecs(total - t) + ")"
        if (tw <= u.warn || prev >= wv.to)
            return
        local lo = ((prev < x) ? prev : x) - u.depth, hi = ((prev < x) ? x : prev) + u.depth
        foreach (p in DungeonCartoon.BossHumans(c, most + 300.0))
        {
            if (p in st.hit)
                continue
            local o = p.GetOrigin()
            if (fabs(o.z - c.z) > 140.0)
                continue
            local r = o - c
            local along = r.x * wv.dir.x + r.y * wv.dir.y
            local lat = r.x * wv.side.x + r.y * wv.side.y
            if (along < lo || along > hi || lat < -wv.left - 16.0 || lat > wv.right + 16.0 || (lat >= g0 && lat <= g1))
                continue
            st.hit[p] <- true
            DungeonCartoon.BossHurt(s, p, u.damage, u.push, o - wv.dir * 100.0)
            DungeonCartoon.ApplySlow(p, u.slow, u.slowTime)
            DungeonCartoon.Fx(o + Vector(0, 0, 20), "frostbolt_impact", 0.8)
        }
    }, function(s) { DungeonCartoon.UltDone(s, u) })
}

// ------------------------------------------------------------ Clockwork (the Clockwork Duet - one for the pair)
function DungeonCartoon::UltClockwork(s, u)
{
    local now = Time()
    local total = u.warn + u.time
    // the partner's clock is already ticking: this one keeps it - holds till it's over
    local busy = DungeonCartoon.DuetUltBusy()   // (2026-12-21: or the Waltz - one ultimate at a time for the pair)
    if (busy > now)
    {
        DungeonCartoon.BossAct(s, "ult", "cast", busy - now + 0.1, [], null, function(s) { DungeonCartoon.UltDone(s, u) })
        return
    }
    DungeonCartoon.ClockUntil <- now + total
    local home = ("home" in s) ? s.home : s.h.GetOrigin()
    local o = DungeonCartoon.DuetPartner(s)
    local c = home
    if (o != null)
    {
        local oh = ("home" in o) ? o.home : o.h.GetOrigin()
        c = Vector((home.x + oh.x) * 0.5, (home.y + oh.y) * 0.5, home.z)
        // the partner stops what it was doing and keeps the clock with it
        if (o.state != "ult" && o.state != "phase")
        {
            if (o.act != null)
                DungeonCartoon.BossCancelAct(o)
            o.state = "ult"
            o.ultTag <- "INVULNERABLE"
            DungeonCartoon.BossAct(o, "ult", "cast", total + 0.1, [], null, function(o) { DungeonCartoon.UltDone(o, u) })
            o.invulnUntil = now + total + 0.3
        }
    }
    local hourSpin = DungeonCartoon.BossByPhase(u.hourSpin, s)
    local minuteSpin = DungeonCartoon.BossByPhase(u.minuteSpin, s)
    local hands = [
        { len = u.length * u.hourLen, z = u.lowZ, spin = hourSpin, low = true, ang = RandomFloat(0.0, 360.0), hitAt = {},
          es = DungeonCartoon.UltBeam(s, c, c, total, u.hourColor, 30.0) },
        { len = u.length, z = u.highZ, spin = minuteSpin, low = false, ang = RandomFloat(0.0, 360.0), hitAt = {},
          es = DungeonCartoon.UltBeam(s, c, c, total, u.minuteColor, 20.0) },
    ]
    // (2026-12-21 - the user: "this double red zone is really annoying and I dont even know what it does") no clock-face
    // rings any more (a floor ring scaled to 820 came up as red slabs at head height) - the hands are the whole attack, and
    // both now reach the walls (length 2400, cut at the first wall / pillar by the trace: "lasers dont reach far enough")
    DungeonCartoon.BossHazardNote(u.minuteColor, total)
    DungeonCartoon.BossAct(s, "ult", "cast", total, [
        [0.0, function(s) { DungeonCartoon.BossSound("roar", s.h) }],
        [u.warn, function(s) { DungeonCartoon.BossSound("impact", null, c) }],
    ], function(s, t, dt) {
        local going = t >= u.warn
        local grow = going ? 1.0 : t / u.warn
        local now = Time()
        foreach (hd in hands)
        {
            hd.ang -= hd.spin * (going ? 1.0 : 0.25) * dt   // (clockwise)
            local a = hd.ang * 0.01745329
            hd.dir <- Vector(cos(a), sin(a), 0.0)
            local from = c + Vector(0, 0, hd.z)
            local l = hd.len * grow * DC_TraceLine(from, from + hd.dir * hd.len * grow, s.h)
            hd.reach <- l
            DungeonCartoon.UltBeamMove(hd.es, from, from + hd.dir * l)
        }
        s.ultTag <- "INVULNERABLE - JUMP THE LOW HAND, DUCK THE HIGH ONE (" + DungeonCartoon.UltSecs(total - t) + ")"
        if (!going)
            return
        // (2026-12-21: both hands the room's length) where they cross no one can jump the one and duck the other at once:
        // there neither hurts, for the few tenths of a second they overlap
        local crossing = ("cross" in u) && hands[0].dir.x * hands[1].dir.x + hands[0].dir.y * hands[1].dir.y > cos(u.cross * 0.01745329)
        if (crossing)
            return
        foreach (p in DungeonCartoon.BossHumans(c, u.length + 40.0))
        {
            local po = p.GetOrigin()
            local feet = po.z - c.z
            if (feet < -40.0 || feet > 140.0)
                continue
            local r = po - c
            foreach (hd in hands)
            {
                if ((p in hd.hitAt) && now < hd.hitAt[p])
                    continue
                local along = r.x * hd.dir.x + r.y * hd.dir.y
                if (along < 0.0 || along > hd.reach + 16.0)
                    continue
                local px = r.x - hd.dir.x * along, py = r.y - hd.dir.y * along
                if (px * px + py * py > u.width * u.width)
                    continue
                if (hd.low)
                {
                    if (feet >= hd.z)
                        continue   // (jumped it)
                }
                else
                {
                    local hull = ((p.GetFlags() & 2) != 0) ? 54.0 : 72.0   // (2: FL_DUCKING)
                    if (feet > hd.z || feet + hull < hd.z)
                        continue   // (ducked under it - or over it)
                }
                hd.hitAt[p] <- now + u.hitEvery
                DungeonCartoon.BossHurt(s, p, u.damage, u.push, c)
                DungeonCartoon.ApplySlow(p, u.slow, 0.8)
            }
        }
    }, function(s) { DungeonCartoon.DuetSyncUlts(s); DungeonCartoon.UltDone(s, u) })
}

// Someone held fast in something the others break (the Lich's Bubble Prison, the Witch's Flash Freeze): it follows them,
// hurts them every `every` s, lets go after `hold` s or when broken.
function DungeonCartoon::SbPrison(s, c, label, msg, freed)
{
    local pool = DungeonCartoon.BossPickSome(s, 1, 1500.0)
    if (pool.len() == 0)
        return
    local t = pool[0]
    local humans = DungeonCartoon.CountHumansAlive()
    local o = DungeonCartoon.BossObject(s, t.GetOrigin() + Vector(0, 0, 4), c.model, label, c.hpBase + c.hpPerHuman * humans, c.scale, c.color,
        function(o, now) {
            if (!o.victim.IsValid() || !o.victim.IsAlive() || o.victim.GetTeam() != DC_HUMAN_TEAM || now >= o.until)
            {
                DungeonCartoon.BossObjectDie(o, false)
                return
            }
            o.h.SetAbsOrigin(o.victim.GetOrigin() + Vector(0, 0, 4))
            DungeonCartoon.ApplySlow(o.victim, 0.05, 0.3)
            DungeonCartoon.NoJump(o.victim, 0.3)
            if (now >= o.nextHurt)
            {
                o.nextHurt = now + o.every
                DungeonCartoon.BossDamagePlayer(o.victim, o.damage)
            }
        },
        function(o, killed) {
            if (o.victim.IsValid() && o.victim.IsAlive())
            {
                DungeonCartoon.ApplySlow(o.victim, 1.0, 0.1)
                if (killed)
                    DungeonCartoon.CenterMsg(o.victim, freed, 1.0)
            }
        })
    if (o == null)
        return
    o.victim   <- t
    o.until    <- Time() + c.hold
    o.nextHurt <- Time() + c.every
    o.every    <- c.every
    o.damage   <- c.damage
    DungeonCartoon.CenterMsg(t, msg, 2.0)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444" + s.bt.short + " \x07FFFFFF" + c.chat)
}

// Its achievement's class card / everything else knows it by its kind; its prison's model.
PrecacheModel("models/dungeon_cartoon_models/npcs/npc_slime_frost.mdl")
PrecacheModel("models/dungeon_cartoon_models/dungeon/th_ice_crystals.mdl")
PrecacheModel("models/dungeon_cartoon_models/dungeon/chest_gold.mdl")
PrecacheModel("models/dungeon_cartoon_models/hex/unit_helmet.mdl")
PrecacheModel("models/dungeon_cartoon_models/dungeon/sword_shield.mdl")

// ------------------------------------------------------------ what their attacks are called
foreach (id, m in {
    mk_chomp   = { name = "Chomp", basic = true }
    mk_claws   = { name = "Grasping Claws", basic = true }
    mk_tongue  = { name = "Tongue Lash",    hint = "the tongue whips down the red line - the first one on it is dragged in!" }
    mk_coins   = { name = "Coin Spray",     hint = "a fan of red-hot coins - get out of the spray!" }
    mk_rush    = { name = "Scuttle Rush",   hint = "it charges down the red line - get off it!" }
    mk_hoard   = { name = "Wake the Hoard", hint = "the treasure wakes up - kill the mimics!" }
    mk_crown   = { name = "Crown Toss",     hint = "its crown flies out and back - dodge it twice!" }
    mk_glare   = { name = "Gold Leash",     hint = "golden leashes on a few of you - get CLOSE to it before it yanks you in!" }
    dr_thrust  = { name = "Trident Thrust", basic = true }
    dr_lash    = { name = "Tentacle Lash", basic = true }
    dr_bolt    = { name = "Tidal Bolt",     hint = "water bolts at you - break line of sight!" }
    dr_riptide = { name = "Riptide",        hint = "the water drags you in - run AGAINST it, get out of the ring!" }
    dr_pools   = { name = "Drowning Curse", hint = "a few of you are drowning - stand next to ANOTHER human to share air!" }
    dr_anchor  = { name = "Anchor Hook",    hint = "the anchor flies down the red line - the first one on it is dragged in!" }
    dr_bubble  = { name = "Bubble Prison",  hint = "someone's sealed in a bubble - HIT THE BUBBLE to pop it!" }
    dr_deep    = { name = "Call of the Deep", hint = "the drowned dead rise - kill them!" }
    dr_ward    = { name = "Phylactery Ward", hint = "he can't be hurt while the coral totems stand - BREAK THEM!" }
    dr_air     = { name = "Air Pockets",    hint = "the water floods in - get into an AIR POCKET (a yellow ring) or drown!" }
    hk_cleave  = { name = "Soul Cleave", basic = true }
    hk_oath    = { name = "Oathbreaker",    hint = "an overhead slam down the red line - get off it!" }
    hk_dash    = { name = "Soul Dash",      hint = "he dashes down the red line, leaving ghost-fire - get off it!" }
    hk_blades  = { name = "Phantom Cross",  hint = "ghost blades slash an X over each of you - step off both lines!" }
    hk_echo    = { name = "Hollow Echo",    hint = "his ghost repeats the swing a moment later - stay out of it!" }
    hk_riposte = { name = "Riposte",        hint = "while he glows violet, your hits come back at you - STOP ATTACKING!" }
    hk_plunge  = { name = "Shatterplunge",  hint = "shockwaves roll out - JUMP each one!" }
    ew_bite    = { name = "Searing Bite", basic = true }
    ew_tail    = { name = "Tail Lash",      hint = "the tail sweeps behind it - don't stand at its back!" }
    ew_breath  = { name = "Fire Breath",    hint = "a sweeping cone of fire - get BEHIND it!" }
    ew_burrow  = { name = "Burrow",         hint = "it's under the floor - get off the ring before it bursts out!" }
    ew_spit    = { name = "Magma Spit",     hint = "magma lands on the rings and burns there - move!" }
    ew_coil    = { name = "Molten Coil",    hint = "a ring of fire closes in - JUMP it or be outside it!" }
    ew_erupt   = { name = "Fire Spiral",    hint = "geysers burst in spiral arms out from it - stand between the arms!" }
    ew_brood   = { name = "Ember Brood",    hint = "lava worms crawl out of the cracks - kill them!" }
    fw_staff   = { name = "Frozen Staff", basic = true }
    fw_lance   = { name = "Ice Lance",      hint = "a lance of ice straight at you - sidestep!" }
    fw_nova    = { name = "Frost Nova",     hint = "the ice bursts out round her - get out of the ring!" }
    fw_shards  = { name = "Shard Storm",    hint = "her shards fly out in every direction - find the gaps!" }
    fw_freeze  = { name = "Flash Freeze",   hint = "someone's frozen solid - HIT THE ICE to free them!" }
    fw_mirror  = { name = "Mirror Images",  hint = "her ice copies throw lances too - keep moving!" }
    fw_wall    = { name = "Glacial Wall",   hint = "walls of ice burst up along the red lines - get off them!" }
    fw_hail    = { name = "Icicle Lines",   hint = "icicles march out from her down the lines - sidestep!" }
    sn_stab      = { name = "Shiv Stab", basic = true }
    sn_sweep     = { name = "Snow Shove", basic = true }
    sn_toss      = { name = "Snowball", basic = true }   // (2026-12-10 - the user: ranged, throwing snowballs - not the candy cane)
    sn_barrage   = { name = "Snowball Barrage", hint = "snowball after snowball at you - keep moving!" }
    sn_claw      = { name = "Grabber Claw",     hint = "the candy cane hooks down the red line - the first one on it is dragged in!" }
    sn_snowballs = { name = "Snowball Bowling", hint = "a fan of snowballs rolls out - find a gap, then the next one!" }
    sn_breath    = { name = "Pipe Smoke",       hint = "a cone of frost from its pipe - get BEHIND it!" }
    sn_roll      = { name = "Rolling Snowball", hint = "a snowball rolls down the red line, growing - get off it!" }
    sn_presents  = { name = "Gift Wrapped",     hint = "the presents are mimics - BREAK THEM before they snap open!" }
    sn_mimics    = { name = "Naughty Presents", hint = "its presents come alive and bite - break them!" }   // (2026-12-10 - the user: its presents, not the dungeon's mimics)
})
    DungeonCartoon.BossMoves[id] <- m

// ------------------------------------------------------------ their common animations (secret_export.py)
DungeonCartoon.SecretAnims <- { idle = "idle", walk = "walk", run = "run", ready = "idle", hit = "hit", death = "death", deathPose = "death_pose",
                                restAnim = "idle", leapAnim = "leap" }

function DungeonCartoon::SecretBossType(t)
{
    foreach (k, v in DungeonCartoon.SecretAnims)
        if (!(k in t))
            t[k] <- v
    t.keepZombiePowers <- false   // (round 47 - the user: just like the regular boss rooms - sealed while it fights, the zombies caged)
    t.secret <- true
    if (!("scale" in t))
        t.scale <- 1.0
    PrecacheModel(t.model)
    return t
}

// ================================================================= THE MIMIC KING
DungeonCartoon.BossTypes.mimic_king <- DungeonCartoon.SecretBossType({
    name = "The Mimic King", short = "MIMIC KING"
    intro = "*the great chest's lid creaks open - rows of teeth, and eyes, in the dark inside*"
    model = "models/dungeon_cartoon_models/npcs/mimic_king.mdl"
    hpBase = 1125.0, hpPerHuman = 600.0   // (round 47 - the user: "secret bosses might have too much HP": was 1500.0 / 800.0)
    radius = 120.0, height = 140.0
    filmScale = 1.4   // a wide chest (~290): film shots pulled back (Cutscene.nut)
    speed = 270.0, keepDist = 190.0
    gap = [0.5, 1.0], breather = [4, 6], breatherTime = 1.2
    attacks = [
        { id = "mk_chomp",  w = 4, min = 0.0,   max = 250.0,  cd = 0.0,  phase = 0 }
        { id = "mk_claws",  w = 3, min = 0.0,   max = 320.0,  cd = 3.0,  phase = 0 }
        { id = "mk_tongue", w = 3, min = 200.0, max = 900.0,  cd = 8.0,  phase = 0, any = true }
        { id = "mk_coins",  w = 3, min = 0.0,   max = 900.0,  cd = 9.0,  phase = 0 }
        { id = "mk_rush",   w = 2, min = 300.0, max = 1100.0, cd = 11.0, phase = 0, any = true }
        { id = "mk_crown",  w = 2, min = 250.0, max = 1200.0, cd = 12.0, phase = 1, any = true }
        { id = "mk_glare",  w = 3, min = 0.0,   max = 1600.0, cd = 13.0, phase = 1, crowd = 5 }
        { id = "mk_hoard",  w = 3, min = 0.0,   max = 3000.0, cd = 24.0, phase = 0, when = "BroodSwarmRoom" }
    ]
    phases = [
        { at = 0.70, scale = 1.06, speed = 1.08, gap = 0.85, rate = 1.08, color = "255 240 210", shout = "*it rattles - coins pour out of its mouth*" }
        { at = 0.40, scale = 1.12, speed = 1.16, gap = 0.72, rate = 1.15, color = "255 225 170", glow = "255 200 80", shout = "*its eyes blaze gold*" }
        { at = 0.15, scale = 1.18, speed = 1.28, gap = 0.6, rate = 1.22, color = "255 205 140", glow = "255 170 40", shout = "*RAVENOUS - it lunges at everything!*" }
    ]
    reach = { radius = 110.0, damage = 12.0, push = 160.0, color = "255 205 110", fx = "fireball_impact", sound = "impact", name = "gold coin" }
    chomp  = { range = 250.0, angle = 50.0, damage = 26.0, push = 480.0, at = 0.42 }
    claws  = { range = 320.0, angle = 100.0, damage = 18.0, push = 600.0, at = 0.45 }
    tongue = { range = 900.0, warn = 0.8, width = 60.0, damage = 12.0, pull = 900.0, stuck = 1.0, color = "255 120 170", fx = "poison_impact",
               msg = "LASHED BY THE TONGUE!" }
    coins  = { at = 0.5, count = [5, 6, 7, 9], spread = 70.0, range = 900.0, speed = 900.0, radius = 45.0, damage = 11.0, push = 200.0, color = "255 215 80" }
    rush   = { range = 1000.0, warn = 0.9, time = 0.7, radius = 130.0, damage = 22.0, push = 650.0 }
    crown  = { at = 0.4, range = 1100.0, speed = 800.0, radius = 70.0, damage = 16.0, push = 300.0, color = "255 220 90" }
    glare  = { count = [0, 3, 4, 5], time = 3.5, near = 380.0, damage = 22.0, yank = 700.0, color = "255 215 80" }   // (2026-12-20: Gold Leash - stay close)
    hoard  = { count = [2, 3, 4, 5], perHumans = 6, ring = [300.0, 700.0], warn = 1.0, max = 10, color = "255 215 80" }
    // ULTIMATE - JACKPOT: six chests drop round the room - one glows gold, the real one: stand by it; the rest bite, and the
    // coins come down on everyone else
    ult = { name = "Jackpot", hint = "six chests - stand by the one that GLOWS GOLD, the rest bite!",
            chests = 6, ring = 520.0, time = 4.5, safe = 155.0,   /* (2026-12-20: was 170 - one safe chest for everyone: only a little smaller) */ bite = 150.0, biteDamage = 40.0, damage = 34.0, push = 600.0, tired = 3.0,
            model = "models/dungeon_cartoon_models/dungeon/chest_gold.mdl", gold = "255 205 40" }
})
DungeonCartoon.BossSoundSets.mimic_king <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                             death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_fire") }

function DungeonCartoon::Boss_mk_chomp(s) { DungeonCartoon.SbCone(s, "chomp", "swing", s.bt.chomp) }
function DungeonCartoon::Boss_mk_claws(s) { DungeonCartoon.SbArc(s, "claws", "slam", s.bt.claws) }
function DungeonCartoon::Boss_mk_tongue(s) { DungeonCartoon.SbHook(s, "tongue", "cast", s.bt.tongue) }
function DungeonCartoon::Boss_mk_hoard(s) { DungeonCartoon.SbSwarm(s, "hoard", "roar", s.bt.hoard, ["mimic", "mimic", "tgoblin"]) }

function DungeonCartoon::Boss_mk_coins(s)
{
    local c = s.bt.coins
    local n = DungeonCartoon.BossByPhase(c.count, s)
    DungeonCartoon.BossTell(s, c.at)
    DungeonCartoon.BossAct(s, "coins", "cast", c.at + 0.7, [
        [c.at, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 90)
            local f = DungeonCartoon.BossFwd(s)
            local yaw0 = atan2(f.y, f.x)
            local step = c.spread / ((n > 1) ? (n - 1) : 1)
            for (local k = 0; k < n; k++)
            {
                local a = yaw0 + (k - (n - 1) * 0.5) * step * 0.01745
                local to = DungeonCartoon.BossReach(s, from, Vector(cos(a), sin(a), 0), c.range)
                DungeonCartoon.BossMissile(s, { from = from, to = to, speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage, push = c.push,
                                                explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.45 })
            }
            DungeonCartoon.BossSound("cast", s.h)
        }],
    ])
}

function DungeonCartoon::Boss_mk_rush(s)
{
    local c = s.bt.rush
    local t = s.target
    if (t == null || !t.IsValid())
        return
    local L = DungeonCartoon.SbLine(s, t.GetOrigin(), c.range, c.warn)
    local hit = {}
    DungeonCartoon.BossAct(s, "rush", "run", c.warn + c.time + 0.3, [
        [c.warn, function(s) { DungeonCartoon.BossSound("roar", s.h) }],
    ], function(s, tt, dt) {
        if (tt < c.warn || tt > c.warn + c.time + 0.05)
            return
        local k = (tt - c.warn) / c.time
        if (k > 1.0)
            k = 1.0
        local p = L[0] + (L[1] - L[0]) * k
        s.h.SetAbsOrigin(DungeonCartoon.BossGround(p.x, p.y, p.z + 20.0))
        foreach (h in DungeonCartoon.BossHumans(s.h.GetOrigin(), c.radius))
            if (!(h in hit))
            {
                hit[h] <- true
                DungeonCartoon.BossHurt(s, h, c.damage, c.push, s.h.GetOrigin())
            }
    })
}

function DungeonCartoon::Boss_mk_crown(s)
{
    local c = s.bt.crown
    local t = s.target
    if (t == null || !t.IsValid())
        return
    DungeonCartoon.BossTell(s, c.at)
    DungeonCartoon.BossAct(s, "crown", "cast", c.at + 0.6, [
        [c.at, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 160)
            local aim = t.IsValid() ? t.GetOrigin() + Vector(0, 0, 40) : from + DungeonCartoon.BossFwd(s) * 800.0
            local d = aim - from
            d.Norm()
            DungeonCartoon.BossMissile(s, { from = from, to = DungeonCartoon.BossReach(s, from, d, c.range), speed = c.speed, arc = 0.0, radius = c.radius,
                                            damage = c.damage, push = c.push, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.9, back = true })
            DungeonCartoon.BossSound("swing", s.h)
        }],
    ])
}

// Gold Leash (2026-12-20 - the user: not rings): a few humans leashed to it (a gold glow over them) - when the leash
// snaps tight, anyone still far from it is yanked in and hurt. Get CLOSE to the Mimic King (and its teeth).
function DungeonCartoon::Boss_mk_glare(s)
{
    local c = s.bt.glare
    local who = DungeonCartoon.BossPickSome(s, DungeonCartoon.BossByPhase(c.count, s), 1600.0)
    if (who.len() == 0)
        return
    local marks = []
    foreach (p in who)
    {
        marks.append({ p = p, g = DungeonCartoon.BossGlow(p.GetOrigin() + Vector(0, 0, 95), c.color, 1.2, c.time + 0.2, 230) })
        DungeonCartoon.BossTether(s, s.h.GetOrigin() + Vector(0, 0, 120), p.GetOrigin() + Vector(0, 0, 40), c.color, 6.0, 0.8, 1.0)
    }
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossAct(s, "glare", "cast", 0.8, [])
    DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.time + 0.3, { bs = s, marks = marks, msgAt = 0.0 }, function(v) {
        local now = Time()
        local bs = v.bs
        if (bs.dead || !bs.h.IsValid())
            return false
        local home = bs.h.GetOrigin()
        local tell = now >= v.msgAt
        if (tell)
            v.msgAt = now + 0.5
        local end = now - v.started >= c.time
        foreach (m in v.marks)
        {
            if (!m.p.IsValid() || !m.p.IsAlive())
                continue
            local o = m.p.GetOrigin()
            if (m.g != null && m.g.IsValid())
                m.g.SetAbsOrigin(o + Vector(0, 0, 95))
            local d = Vector(home.x - o.x, home.y - o.y, 0)
            local far = d.Length()
            if (!end)
            {
                if (tell)
                    DungeonCartoon.CenterMsg(m.p, (far <= c.near) ? "LEASHED - close enough, HOLD IT" : format("LEASHED - get CLOSE to it! (%d s)", (c.time - (now - v.started) + 0.99).tointeger()), 0.6)
                continue
            }
            if (far > c.near)
            {
                DungeonCartoon.BossHurt(bs, m.p, c.damage, 0.0, home)
                d.Norm()
                m.p.SetAbsVelocity(Vector(d.x * c.yank, d.y * c.yank, 220.0))
                DungeonCartoon.CenterMsg(m.p, "YANKED - stay close when you're leashed!", 1.2)
            }
            if (m.g != null && m.g.IsValid())
                m.g.Kill()
        }
        return !end
    })
}

// ULTIMATE - JACKPOT
function DungeonCartoon::BossUlt_mimic_king(s)
{
    local u = s.bt.ult
    local pos = s.h.GetOrigin()
    local spots = []
    local chests = []
    local a0 = RandomFloat(0.0, 6.283)
    for (local k = 0; k < u.chests; k++)
    {
        local a = a0 + k * 6.283 / u.chests
        local sp = DungeonCartoon.BossGround(pos.x + cos(a) * u.ring, pos.y + sin(a) * u.ring, pos.z)
        if (DC_TraceLine(pos + Vector(0, 0, 40), sp + Vector(0, 0, 40), s.h) < 0.95)
            sp = DungeonCartoon.BossGround(pos.x + cos(a) * u.ring * 0.5, pos.y + sin(a) * u.ring * 0.5, pos.z)
        spots.append(sp)
        local e = SpawnEntityFromTable("prop_dynamic_override", { origin = sp, angles = Vector(0, a * 57.3 + 180.0, 0), model = u.model, solid = 0 })
        if (e != null)
        {
            try { e.SetModelScale(1.6, 0.0) } catch (ex) {}
            DungeonCartoon.BossKeep(s, e)
            chests.append(e)
            DungeonCartoon.Fx(sp + Vector(0, 0, 8), "dc_dust_burst", 0.8)
        }
    }
    local real = RandomInt(0, spots.len() - 1)
    // (round 47 - the user: "it does not glow gold but green?" - its safe ring was green round the gold glow) all gold: the
    // ring, the glow (over the big chest, not inside it) and the chest itself
    DungeonCartoon.BossGlow(spots[real] + Vector(0, 0, 95), u.gold, 2.4, u.time + 0.3, 255)
    DungeonCartoon.BossRing(spots[real], u.safe, u.time + 0.2, u.gold)
    if (real < chests.len() && chests[real].IsValid())
        chests[real].AcceptInput("Color", u.gold, null, null)
    foreach (p in DungeonCartoon.BossHumans(pos, DungeonCartoon.BossCfg.hudRange))
        DungeonCartoon.CenterMsg(p, "JACKPOT - get to the chest that GLOWS GOLD!", 2.5)
    DungeonCartoon.BossAct(s, "ult", "roar", u.time + 1.0, [
        [u.time, function(s) {
            foreach (k, sp in spots)
            {
                if (k == real)
                    continue
                DungeonCartoon.Fx(sp + Vector(0, 0, 20), "fireball_impact", 1.0)
                DungeonCartoon.BossSound("impact", null, sp)
                foreach (p in DungeonCartoon.BossHumans(sp, u.bite))
                    DungeonCartoon.BossHurt(s, p, u.biteDamage, u.push, sp)
            }
            local safeAt = spots[real]
            foreach (p in DungeonCartoon.BossHumans(pos, 3000.0))
            {
                local o = p.GetOrigin()
                local dx = o.x - safeAt.x, dy = o.y - safeAt.y
                if (dx * dx + dy * dy > u.safe * u.safe)
                {
                    DungeonCartoon.Fx(o + Vector(0, 0, 60), "fireball_impact", 0.5)
                    DungeonCartoon.BossHurt(s, p, u.damage, u.push * 0.5, o)
                }
            }
            DungeonCartoon.BossShake(pos, 12.0, 2000.0, 1.0)
            foreach (e in chests)
                if (e.IsValid())
                    e.Kill()
        }],
    ], null, function(s) {
        foreach (e in chests)
            if (e.IsValid())
                e.Kill()
        if (!s.dead)
            DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// ================================================================= THE DROWNED LICH
DungeonCartoon.BossTypes.drowned_lich <- DungeonCartoon.SecretBossType({
    name = "The Drowned Lich", short = "DROWNED LICH"
    intro = "*bubbles rise from the black water - a crowned skull lifts out of it*"
    model = "models/dungeon_cartoon_models/npcs/drowned_lich.mdl"
    hpBase = 1050.0, hpPerHuman = 565.0   // (round 47 - the user: "secret bosses might have too much HP": was 1400.0 / 750.0)
    radius = 110.0, height = 260.0
    speed = 240.0, keepDist = 260.0
    gap = [0.5, 1.0], breather = [4, 6], breatherTime = 1.2
    sbDamaged = true
    attacks = [
        { id = "dr_thrust",  w = 4, min = 0.0,   max = 320.0,  cd = 0.0,  phase = 0 }
        { id = "dr_lash",    w = 3, min = 0.0,   max = 260.0,  cd = 3.0,  phase = 0 }
        { id = "dr_bolt",    w = 4, min = 200.0, max = 1600.0, cd = 6.0,  phase = 0, any = true }
        { id = "dr_anchor",  w = 3, min = 250.0, max = 950.0,  cd = 9.0,  phase = 0, any = true }
        { id = "dr_pools",   w = 3, min = 0.0,   max = 1600.0, cd = 11.0, phase = 0, crowd = 4 }
        { id = "dr_riptide", w = 2, min = 0.0,   max = 1300.0, cd = 15.0, phase = 1 }
        { id = "dr_bubble",  w = 2, min = 0.0,   max = 1500.0, cd = 16.0, phase = 1, any = true }
        { id = "dr_ward",    w = 3, min = 0.0,   max = 3000.0, cd = 28.0, phase = 1, when = "LichNoWard" }
        { id = "dr_deep",    w = 3, min = 0.0,   max = 3000.0, cd = 24.0, phase = 0, when = "BroodSwarmRoom" }
        { id = "dr_air",     w = 3, min = 0.0,   max = 3000.0, cd = 18.0, phase = 0 }
    ]
    phases = [
        { at = 0.70, scale = 1.05, speed = 1.06, gap = 0.85, rate = 1.08, color = "215 255 245", shout = "*the water around him starts to churn*" }
        { at = 0.40, scale = 1.1, speed = 1.12, gap = 0.72, rate = 1.15, color = "190 255 240", glow = "90 230 210", shout = "*his phylactery blazes - the tide answers*" }
        { at = 0.15, scale = 1.15, speed = 1.2, gap = 0.6, rate = 1.22, color = "160 255 230", glow = "60 255 200", shout = "*THE DEEP CALLS - he rages!*" }
    ]
    reach = { radius = 110.0, damage = 12.0, push = 150.0, color = "90 230 210", fx = "frostbolt_impact", sound = "impact", name = "tidal splash" }
    thrust  = { range = 330.0, angle = 22.0, damage = 26.0, push = 450.0, at = 0.45 }
    lash    = { range = 270.0, angle = 150.0, damage = 15.0, push = 550.0, at = 0.5 }
    bolt    = { count = [2, 2, 3, 4], speed = 700.0, radius = 50.0, damage = 13.0, push = 150.0, explode = 110.0, exDamage = 9.0, color = "90 230 210" }
    anchor  = { range = 950.0, warn = 0.8, width = 60.0, damage = 14.0, pull = 950.0, stuck = 1.0, color = "200 140 90", fx = "sword_impact",
                msg = "HOOKED BY THE ANCHOR!" }
    pools   = { count = [1, 2, 3, 4], time = 4.0, share = 170.0, damage = 34.0, shared = 8.0, slow = 0.6, slowTime = 2.0, color = "70 190 255" }   // (2026-12-20: Drowning Curse - pair up)
    riptide = { warn = 0.8, time = 1.8, range = 1400.0, pull = 230.0, radius = 280.0, damage = 22.0, push = 600.0, color = "90 230 210" }
    bubble  = { hold = 4.0, every = 0.5, damage = 4.0, hpBase = 60.0, hpPerHuman = 10.0, scale = 1.6, color = "120 220 255",
                model = "models/dungeon_cartoon_models/npcs/npc_slime_frost.mdl", chat = "seals someone in a bubble - \x07FFAA00HIT THE BUBBLE!" }
    ward    = { count = 3, ring = 420.0, hpBase = 90.0, hpPerHuman = 18.0, scale = 1.5, color = "255 120 110",
                model = "models/dungeon_cartoon_models/dungeon/th_ice_crystals.mdl" }
    deep    = { count = [2, 3, 4, 5], perHumans = 6, ring = [300.0, 700.0], warn = 1.0, max = 10, color = "90 230 210" }
    // (2026-12-22 - the user: "the lich having these circles you have to stand in ... why can't that just be a regular attack ...
    // randomly puts a circle on the ground. Not one, but maybe like a bit more ... that circle gives you air") Air Pockets: the
    // old Flood's rings as a regular attack (bosses.nut BossSafeRings) - still rings; outside all of them: drowning
    air     = { count = [2, 3, 3, 4], perHumans = 5, max = 7, radius = 150.0, ring = [300.0, 650.0],
                warn = 2.2, time = 3.0, every = 0.5, damage = 8.0, slow = 0.7, color = "255 220 40", fx = "frostbolt_impact",
                msg = "THE WATER RISES - GET INTO AN AIR POCKET!", outMsg = "DROWNING - GET INTO AN AIR POCKET!", cast = "cast", anim = "cast" }
    // ULTIMATE - THE UNDERTOW (2026-12-11 - was The Flood's green rings): a whirlpool drags everyone towards its eye -
    // run against the pull; the eye itself hurts
    ult = { name = "The Undertow", hint = "a whirlpool drags everyone to its eye - RUN against the pull!",
            // (2026-12-21 - the user: "very very weak - humans can walk or just stand still ... base speed is 255 running") a
            // standing player drifts in at about pull x ramp u/s: was 90 at the start of phase 1. Now 160-210 in phase 1 (standing
            // still: dragged in within ~5 s), up to 215-285 in the last (running flat out only just holds) - was 150 / 170 / 190 / 210
            // (2026-12-22 - the user, as the Paladin: "the first phase does not pull me at all, almost, while the second and third
            // also doesn't really affect me much") ~45% more, from a stronger start: standing, ~265-310 u/s in phase 1 (a run - 250,
            // the Paladin ~290 - barely holds), up to ~375-415 in the last (running loses ground) - was 210 / 235 / 260 / 285
            warn = 2.0, time = 7.0, pull = [310.0, 340.0, 375.0, 415.0], eye = 170.0, reach = 1500.0, every = 0.5, damage = 10.0, slow = 0.6, air = 0.6,
            color = "60 150 255", eyeColor = "255 60 60", tired = 3.0 }
})
DungeonCartoon.BossSoundSets.drowned_lich <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                               death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_holy") }

function DungeonCartoon::Boss_dr_thrust(s) { DungeonCartoon.SbCone(s, "thrust", "swing", s.bt.thrust) }
function DungeonCartoon::Boss_dr_lash(s) { DungeonCartoon.SbArc(s, "lash", "slam", s.bt.lash) }
function DungeonCartoon::Boss_dr_anchor(s) { DungeonCartoon.SbHook(s, "anchor", "swing", s.bt.anchor) }
function DungeonCartoon::Boss_dr_deep(s) { DungeonCartoon.SbSwarm(s, "deep", "roar", s.bt.deep, ["grunt", "ghoul", "grunt"]) }
function DungeonCartoon::Boss_dr_bubble(s)
{
    DungeonCartoon.BossAct(s, "bubble", "cast", 0.9, [[0.4, function(s) {
        DungeonCartoon.SbPrison(s, s.bt.bubble, "Bubble", "SEALED IN A BUBBLE - they have to pop it!", "POPPED!")
    }]])
}

function DungeonCartoon::Boss_dr_bolt(s)
{
    local c = s.bt.bolt
    local victims = DungeonCartoon.BossPickSome(s, DungeonCartoon.BossByPhase(c.count, s), 1600.0)
    DungeonCartoon.BossAct(s, "bolt", "cast", 1.0, [
        [0.45, function(s) {
            local from = s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 60.0 + Vector(0, 0, 180)
            foreach (p in victims)
                if (p.IsValid() && p.IsAlive())
                    DungeonCartoon.BossMissile(s, { from = from, to = p.GetOrigin() + Vector(0, 0, 30), speed = c.speed, arc = 60.0, radius = c.radius,
                                                    damage = c.damage, push = c.push, explode = c.explode, exDamage = c.exDamage, exPush = 200.0, color = c.color, scale = 0.7 })
            DungeonCartoon.BossSound("cast", s.h)
        }],
    ])
}

// Drowning Curse (2026-12-20 - the user: not rings): a few humans start drowning (a bubble over them) - when it runs
// out, one with another human beside them shares the air (a little damage to each); one alone takes it all, slowed.
// (2026-12-22) Air Pockets: the water floods in - stand in a ring (bosses.nut BossSafeRings)
function DungeonCartoon::Boss_dr_air(s) { DungeonCartoon.BossSafeRings(s, s.bt.air) }

function DungeonCartoon::Boss_dr_pools(s)
{
    local c = s.bt.pools
    local who = DungeonCartoon.BossPickSome(s, DungeonCartoon.BossByPhase(c.count, s), 1600.0)
    if (who.len() == 0)
        return
    local marks = []
    foreach (p in who)
        marks.append({ p = p, g = DungeonCartoon.BossGlow(p.GetOrigin() + Vector(0, 0, 95), c.color, 1.3, c.time + 0.2, 230) })
    DungeonCartoon.BossSound("cast", s.h)
    DungeonCartoon.BossAct(s, "pools", "cast", 0.8, [])
    DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.time + 0.3, { bs = s, marks = marks, msgAt = 0.0 }, function(v) {
        local now = Time()
        if (v.bs.dead)
            return false
        local tell = now >= v.msgAt
        if (tell)
            v.msgAt = now + 0.5
        local end = now - v.started >= c.time
        foreach (m in v.marks)
        {
            if (!m.p.IsValid() || !m.p.IsAlive())
                continue
            local o = m.p.GetOrigin()
            if (m.g != null && m.g.IsValid())
                m.g.SetAbsOrigin(o + Vector(0, 0, 95))
            local mates = []
            foreach (h in DungeonCartoon.BossHumans(o, c.share))
                if (h != m.p)
                    mates.append(h)
            if (!end)
            {
                if (tell)
                    DungeonCartoon.CenterMsg(m.p, (mates.len() > 0) ? "DROWNING - sharing air, STAY TOGETHER" : format("DROWNING - stand next to another human! (%d s)", (c.time - (now - v.started) + 0.99).tointeger()), 0.6)
                continue
            }
            DungeonCartoon.Fx(o + Vector(0, 0, 40), "frostbolt_impact", 0.8)
            if (mates.len() > 0)
            {
                DungeonCartoon.BossHurt(v.bs, m.p, c.shared, 0.0, o)
                DungeonCartoon.BossHurt(v.bs, mates[0], c.shared, 0.0, o)
            }
            else
            {
                DungeonCartoon.BossHurt(v.bs, m.p, c.damage, 0.0, o)
                DungeonCartoon.ApplySlow(m.p, c.slow, c.slowTime)
                DungeonCartoon.CenterMsg(m.p, "OUT OF AIR - pair up next time!", 1.2)
            }
            if (m.g != null && m.g.IsValid())
                m.g.Kill()
        }
        return !end
    })
}

// Riptide: the water drags everyone in toward him, then bursts out of the ring round him.
function DungeonCartoon::Boss_dr_riptide(s)
{
    local c = s.bt.riptide
    local pos = s.h.GetOrigin()
    local st = { next = 0.0 }
    DungeonCartoon.BossRing(pos, c.radius, c.warn + c.time + 0.2, c.color)
    DungeonCartoon.BossAct(s, "riptide", "roar", c.warn + c.time + 0.5, [
        [c.warn + c.time, function(s) {
            DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave", 1.4)
            DungeonCartoon.Fx(pos + Vector(0, 0, 20), "frostbolt_impact", 1.2)
            DungeonCartoon.BossSound("impact", null, pos)
            DungeonCartoon.BossHitRadius(s, pos, c.radius, c.damage, c.push)
        }],
    ], function(s, tt, dt) {
        if (tt < c.warn || tt > c.warn + c.time || tt < st.next)
            return
        st.next = tt + 0.1
        foreach (p in DungeonCartoon.BossHumans(pos, c.range))
            DungeonCartoon.SbPull(p, pos, c.pull)
    })
}

// Phylactery Ward: coral totems round the room - he can't be hurt while one stands (BossOnDamaged_drowned_lich).
function DungeonCartoon::BossWhen_LichNoWard(s)
{
    if (!("ward" in s))
        return true
    foreach (o in s.ward)
        if (!o.dead)
            return false
    return true
}

function DungeonCartoon::Boss_dr_ward(s)
{
    local c = s.bt.ward
    local pos = s.h.GetOrigin()
    local humans = DungeonCartoon.CountHumansAlive()
    s.ward <- []
    local a0 = RandomFloat(0.0, 6.283)
    DungeonCartoon.BossAct(s, "ward", "roar", 1.2, [[0.5, function(s) {
        for (local k = 0; k < c.count; k++)
        {
            local a = a0 + k * 6.283 / c.count
            local sp = DungeonCartoon.BossGround(pos.x + cos(a) * c.ring, pos.y + sin(a) * c.ring, pos.z)
            if (DC_TraceLine(pos + Vector(0, 0, 40), sp + Vector(0, 0, 40), s.h) < 0.95)
                sp = DungeonCartoon.BossGround(pos.x + cos(a) * c.ring * 0.5, pos.y + sin(a) * c.ring * 0.5, pos.z)
            local o = DungeonCartoon.BossObject(s, sp, c.model, "Coral Totem", c.hpBase + c.hpPerHuman * humans, c.scale, c.color)
            if (o != null)
            {
                s.ward.append(o)
                DungeonCartoon.BossTether(s, s.h.GetOrigin() + Vector(0, 0, 150), sp + Vector(0, 0, 40), c.color, 4.0, 1.0, 1.0)
                DungeonCartoon.Fx(sp + Vector(0, 0, 8), "frostbolt_impact", 0.8)
            }
        }
        DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, "90 230 210", 2.0 * s.curScale, 1.0)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444DROWNED LICH \x07FFFFFFis warded by his coral totems - \x07FFAA00BREAK THEM!")
    }]])
}

function DungeonCartoon::BossOnDamaged_drowned_lich(s, damage, player)
{
    if (DungeonCartoon.BossWhen_LichNoWard(s))
        return false
    if (player != null && player.IsValid())
    {
        local key = player.entindex()
        if (!(key in s.blockMsgAt) || Time() >= s.blockMsgAt[key])
        {
            s.blockMsgAt[key] <- Time() + 2.0
            DungeonCartoon.CenterMsg(player, "WARDED - break the coral totems first!")
        }
    }
    return true
}

function DungeonCartoon::BossUlt_drowned_lich(s) { DungeonCartoon.UltUndertow(s, s.bt.ult) }   // (2026-12-11: its own - bosses4 UltUndertow)

// ================================================================= THE HOLLOW KNIGHT
DungeonCartoon.BossTypes.hollow_knight <- DungeonCartoon.SecretBossType({
    name = "The Hollow Knight", short = "HOLLOW KNIGHT"
    intro = "*an empty suit of armour stands up - ghost-fire fills it from the inside*"
    model = "models/dungeon_cartoon_models/npcs/hollow_knight.mdl"
    hpBase = 1125.0, hpPerHuman = 600.0   // (round 47 - the user: "secret bosses might have too much HP": was 1500.0 / 800.0)
    radius = 90.0, height = 270.0
    speed = 290.0, keepDist = 180.0
    gap = [0.45, 0.9], breather = [4, 6], breatherTime = 1.1
    sbDamaged = true
    attacks = [
        { id = "hk_cleave",  w = 5, min = 0.0,   max = 330.0,  cd = 0.0,  phase = 0 }
        { id = "hk_oath",    w = 3, min = 0.0,   max = 850.0,  cd = 6.0,  phase = 0 }
        { id = "hk_dash",    w = 3, min = 300.0, max = 1100.0, cd = 9.0,  phase = 0, any = true }
        { id = "hk_blades",  w = 3, min = 0.0,   max = 1800.0, cd = 11.0, phase = 0, crowd = 4 }
        { id = "hk_echo",    w = 2, min = 0.0,   max = 330.0,  cd = 10.0, phase = 1 }
        { id = "hk_plunge",  w = 2, min = 0.0,   max = 1400.0, cd = 14.0, phase = 1 }
        { id = "hk_riposte", w = 2, min = 0.0,   max = 900.0,  cd = 20.0, phase = 1, when = "KnightNoRiposte" }
    ]
    phases = [
        { at = 0.70, scale = 1.05, speed = 1.08, gap = 0.85, rate = 1.08, color = "235 225 255", shout = "*the ghost-fire inside him roars up*" }
        { at = 0.40, scale = 1.1, speed = 1.16, gap = 0.72, rate = 1.15, color = "215 200 255", glow = "170 130 255", shout = "*his crown blazes - the oath is broken*" }
        { at = 0.15, scale = 1.15, speed = 1.26, gap = 0.6, rate = 1.22, color = "195 175 255", glow = "150 100 255", shout = "*NOTHING LEFT TO LOSE - he fights like a storm!*" }
    ]
    reach = { radius = 110.0, damage = 12.0, push = 150.0, color = "170 130 255", fx = "vorti1", sound = "impact", name = "ghost blade" }
    cleave = { range = 330.0, angle = 110.0, damage = 26.0, push = 560.0, at = 0.48 }
    oath   = { range = 850.0, warn = 0.85, width = 75.0, damage = 34.0, push = 620.0 }
    dash   = { range = 1000.0, warn = 0.75, time = 0.35, radius = 110.0, damage = 22.0, push = 600.0, patch = 110.0, life = 3.5, every = 0.5,
               patchDamage = 4.0, color = "170 130 255" }
    blades = { waves = [1, 2, 2, 3], max = 8, gap = 1.0, length = 420.0, width = 40.0, delay = 1.1, damage = 20.0, push = 250.0, color = "190 150 255" }   // (2026-12-20: an X on each)
    echo   = { at = 0.48, delay = 1.1, range = 330.0, angle = 110.0, damage = 20.0, push = 500.0, color = "170 130 255" }
    riposte = { time = 2.8, reflect = 14.0, push = 450.0, color = "170 130 255" }
    plunge = { at = 0.6, rings = 3, gap = 0.6, speed = 520.0, reach = 1300.0, width = 55.0, damage = 18.0, push = 350.0, points = 16,
               color = "170 130 255", beamWidth = 14.0 }
    // ULTIMATE - DISASSEMBLED: he bursts into armour circling the room - only the helm with the burning visor is him
    ult = { name = "Disassembled", hint = "his armour flies round the room - HIT THE GLOWING HELM before it comes back together!",
            pieces = 6, ring = 380.0, time = 9.0, turn = 0.55, hpBase = 110.0, hpPerHuman = 22.0, touch = 95.0, touchDamage = 10.0, every = 0.6,
            burst = 450.0, burstDamage = 40.0, burstPush = 750.0, stagger = 3.0, chunk = 0.07, tired = 2.5,
            helm = "models/dungeon_cartoon_models/hex/unit_helmet.mdl", fake = "models/dungeon_cartoon_models/dungeon/sword_shield.mdl" }
})
DungeonCartoon.BossSoundSets.hollow_knight <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                                death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_holy") }

function DungeonCartoon::Boss_hk_cleave(s) { DungeonCartoon.SbArc(s, "cleave", "swing", s.bt.cleave) }

function DungeonCartoon::Boss_hk_oath(s)
{
    local c = s.bt.oath
    local t = s.target
    local L = DungeonCartoon.SbLine(s, (t != null && t.IsValid()) ? t.GetOrigin() : s.h.GetOrigin() + DungeonCartoon.BossFwd(s) * 400.0, c.range, c.warn)
    DungeonCartoon.BossAct(s, "oath", "slam", c.warn + 0.6, [
        [c.warn, function(s) {
            DungeonCartoon.BossSound("impact", null, L[0])
            DungeonCartoon.BossShake(L[0], 10.0, 1200.0, 0.6)
            local len = (L[1] - L[0]).Length()
            for (local d = 60.0; d <= len; d += 140.0)
                DungeonCartoon.Fx(L[0] + L[2] * d + Vector(0, 0, 6), "shockwave_b", 0.8)
            foreach (p in DungeonCartoon.BossNearSegment(L[0], L[1], c.width))
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, L[0])
        }],
    ])
}

function DungeonCartoon::Boss_hk_dash(s)
{
    local c = s.bt.dash
    local t = s.target
    if (t == null || !t.IsValid())
        return
    local L = DungeonCartoon.SbLine(s, t.GetOrigin(), c.range, c.warn)
    local hit = {}
    DungeonCartoon.BossAct(s, "dash", "leap", c.warn + c.time + 0.4, [
        [c.warn, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local len = (L[1] - L[0]).Length()
            for (local d = 120.0; d < len; d += 240.0)
                DungeonCartoon.BossPatch(s, L[0] + L[2] * d, c.patch, c.life, c.every, c.color, "vorti1", function(bs, p) {
                    DungeonCartoon.BossHurt(bs, p, c.patchDamage, 0.0, p.GetOrigin())
                })
        }],
    ], function(s, tt, dt) {
        if (tt < c.warn || tt > c.warn + c.time + 0.05)
            return
        local k = (tt - c.warn) / c.time
        if (k > 1.0)
            k = 1.0
        local p = L[0] + (L[1] - L[0]) * k
        s.h.SetAbsOrigin(DungeonCartoon.BossGround(p.x, p.y, p.z + 20.0))
        foreach (h in DungeonCartoon.BossHumans(s.h.GetOrigin(), c.radius))
            if (!(h in hit))
            {
                hit[h] <- true
                DungeonCartoon.BossHurt(s, h, c.damage, c.push, s.h.GetOrigin())
            }
    })
}

// Phantom Cross (2026-12-20 - the user: not rings): two ghost blades slash an X over each human - step off both lines.
function DungeonCartoon::Boss_hk_blades(s)
{
    local c = s.bt.blades
    local waves = DungeonCartoon.BossByPhase(c.waves, s)
    local ev = []
    for (local w = 0; w < waves; w++)
        ev.append([0.4 + w * c.gap, function(s) {
            foreach (p in DungeonCartoon.BossEveryone(s, 1800.0, c.max))
            {
                local o = p.GetOrigin()
                local sp = DungeonCartoon.BossGround(o.x, o.y, o.z)
                local a = RandomFloat(0.0, 3.1416)
                local segs = []
                foreach (aa in [a, a + 1.5708])
                {
                    local d = Vector(cos(aa), sin(aa), 0)
                    local st = sp - d * (c.length * 0.5)
                    DungeonCartoon.AoeBar(st, d, c.length, c.color, c.delay)
                    segs.append([st, st + d * c.length])
                }
                DungeonCartoon.RunOverTime(sp, c.delay + 0.3, { bs = s, sp = sp, segs = segs }, function(v) {
                    if (Time() - v.started < c.delay)
                        return true
                    if (v.bs.dead)
                        return false
                    DungeonCartoon.Fx(v.sp + Vector(0, 0, 10), "vorti1", 0.8)
                    local hit = {}
                    foreach (sg in v.segs)
                        foreach (h in DungeonCartoon.BossNearSegment(sg[0], sg[1], c.width))
                            if (!(h in hit))
                            {
                                hit[h] <- true
                                DungeonCartoon.BossHurt(v.bs, h, c.damage, c.push, v.sp)
                            }
                    return false
                })
            }
            DungeonCartoon.BossSound("swing", s.h)
        }])
    DungeonCartoon.BossAct(s, "blades", "cast", 0.4 + waves * c.gap + 0.4, ev)
}

// Hollow Echo: his swing - and his ghost, left where he stood, swings again a moment later.
function DungeonCartoon::Boss_hk_echo(s)
{
    local c = s.bt.echo
    local pos = s.h.GetOrigin()
    local f = DungeonCartoon.BossFwd(s)
    local T = DungeonCartoon.BossAnimTime(s, "swing", 1.1)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "echo", "swing", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            DungeonCartoon.BossHitArc(s, c.range, c.angle, c.damage, c.push)
            local ph = DungeonCartoon.BossPhantom(s, pos, c.color, 140)
            if (ph == null)
                return
            DungeonCartoon.BossKeep(s, ph)
            DungeonCartoon.BossRing(pos, c.range, c.delay, c.color)
            DungeonCartoon.Later(c.delay, function() {
                if (!ph.IsValid())
                    return
                ph.AcceptInput("SetAnimation", "swing", null, null)
                local ca = cos(c.angle * 0.01745)
                foreach (p in DungeonCartoon.BossHumans(pos, c.range))
                {
                    local o = p.GetOrigin() - pos
                    o.z = 0.0
                    local l = o.Length()
                    if (l < 1.0 || (o.x * f.x + o.y * f.y) / l >= ca)
                        DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
                }
                DungeonCartoon.Fx(pos + Vector(0, 0, 60), "vorti1", 0.8)
                EntFireByHandle(ph, "Kill", "", 0.8, null, null)
            })
        }],
    ])
}

// Riposte: he glows violet - what you hit him with now comes back at you (BossOnDamaged_hollow_knight).
function DungeonCartoon::BossWhen_KnightNoRiposte(s)
{
    return !("riposteUntil" in s) || Time() >= s.riposteUntil + 4.0
}

function DungeonCartoon::Boss_hk_riposte(s)
{
    local c = s.bt.riposte
    s.riposteUntil <- Time() + c.time
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, c.color, 2.2 * s.curScale, c.time)
    foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
        DungeonCartoon.CenterMsg(p, "RIPOSTE - your hits come back at you - STOP ATTACKING!", 2.0)
    DungeonCartoon.BossAct(s, "riposte", "cast", 0.9, [])
}

function DungeonCartoon::BossOnDamaged_hollow_knight(s, damage, player)
{
    if (!("riposteUntil" in s) || Time() >= s.riposteUntil || player == null || !player.IsValid())
        return false
    local c = s.bt.riposte
    if (!("ripAt" in s))
        s.ripAt <- {}
    local key = player.entindex()
    if (!(key in s.ripAt) || Time() >= s.ripAt[key])
    {
        s.ripAt[key] <- Time() + 0.5
        DungeonCartoon.BossZap(s.h.GetOrigin() + Vector(0, 0, 150), player.GetCenter(), c.color, 6.0, 0.3)
        DungeonCartoon.BossHurt(s, player, c.reflect, c.push, s.h.GetOrigin())
    }
    return true
}

// Shatterplunge: his sword into the floor - rings roll out (as the Colossus' Seismic Rings).
function DungeonCartoon::Boss_hk_plunge(s)
{
    local c = s.bt.plunge
    local T = DungeonCartoon.BossAnimTime(s, "slam", 1.2)
    local hit = T * c.at
    DungeonCartoon.BossTell(s, hit)
    DungeonCartoon.BossRing(s.h.GetOrigin(), 220.0, hit, c.color)
    local events = []
    for (local r = 0; r < c.rings; r++)
        events.append([hit + r * c.gap, function(s) {
            local center = s.h.GetOrigin()
            local life = c.reach / c.speed + 0.5
            DungeonCartoon.BossSound("impact", null, center)
            DungeonCartoon.Fx(center + Vector(0, 0, 8), "shockwave_b", 1.0)
            local ring = DungeonCartoon.BossWaveRing(center, c.points, c.color, c.beamWidth, life)
            DungeonCartoon.RunOverTime(center, life, { bs = s, center = center, hit = {}, lastR = 0.0, ring = ring }, function(v) {
                local rad = (Time() - v.started) * c.speed
                if (rad > c.reach)
                {
                    DungeonCartoon.BossWaveRingKill(v.ring)
                    return false
                }
                DungeonCartoon.BossWaveRingSet(v.ring, v.center, rad)
                foreach (p in DungeonCartoon.BossHumans(v.center, rad + c.width))
                {
                    if (p in v.hit || !(p.GetFlags() & FL_ONGROUND))
                        continue
                    local o = p.GetOrigin() - v.center
                    local l = sqrt(o.x * o.x + o.y * o.y)
                    if (l < v.lastR - c.width)
                        continue
                    v.hit[p] <- true
                    DungeonCartoon.BossHurt(v.bs, p, c.damage, c.push, v.center)
                }
                v.lastR = rad
                return true
            })
        }])
    DungeonCartoon.BossAct(s, "plunge", "slam", T + (c.rings - 1) * c.gap, events)
}

// ULTIMATE - DISASSEMBLED
function DungeonCartoon::BossUlt_hollow_knight(s)
{
    local u = s.bt.ult
    local pos = s.h.GetOrigin()
    local humans = DungeonCartoon.CountHumansAlive()
    local st = { broken = false, at = pos, pieces = [], t0 = Time() }
    local real = RandomInt(0, u.pieces - 1)
    DungeonCartoon.Fx(pos + Vector(0, 0, 80), "vorti1", 1.5)
    DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave", 1.5)
    DungeonCartoon.BossSound("impact", null, pos)
    DungeonCartoon.SbHide(s, true, u.time + 1.0)
    for (local k = 0; k < u.pieces; k++)
    {
        local isReal = k == real
        local o = DungeonCartoon.BossObject(s, pos + Vector(0, 0, 60), isReal ? u.helm : ((k % 2 == 0) ? u.fake : u.helm), isReal ? "The Hollow Helm" : "Empty Armour",
            isReal ? u.hpBase + u.hpPerHuman * humans : 99999.0, isReal ? 2.2 : 1.8, isReal ? "200 160 255" : "90 80 110",
            function(o, now) {
                local a = o.a0 + (now - o.t0) * u.turn
                local r = u.ring * ((now - o.t0 < 1.0) ? (now - o.t0) : 1.0)
                o.h.SetAbsOrigin(o.c + Vector(cos(a) * r, sin(a) * r, 70.0 + 20.0 * sin(a * 3.0)))
                if (now >= o.nextTouch)
                {
                    o.nextTouch = now + u.every
                    foreach (p in DungeonCartoon.BossHumans(o.h.GetOrigin() - Vector(0, 0, 60), u.touch))
                        DungeonCartoon.BossHurt(o.boss, p, u.touchDamage, 200.0, o.h.GetOrigin())
                }
            },
            function(o, killed) {
                if (killed && o.isReal)
                {
                    o.st.broken = true
                    o.st.at = o.h.GetOrigin()
                }
            })
        if (o == null)
            continue
        o.a0 <- k * 6.283 / u.pieces
        o.t0 <- Time()
        o.c <- pos
        o.nextTouch <- Time() + 1.0
        o.isReal <- isReal
        o.st <- st
        st.pieces.append(o)
        if (isReal)
            DungeonCartoon.GlowOn(o.h, DungeonCartoon.BossCfg.sprite, "190 140 255", 1.4, u.time)
    }
    foreach (p in DungeonCartoon.BossHumans(pos, DungeonCartoon.BossCfg.hudRange))
        DungeonCartoon.CenterMsg(p, "DISASSEMBLED - hit the GLOWING HELM!", 2.5)
    DungeonCartoon.BossAct(s, "ult", "idle", u.time, [], function(s, tt, dt) {
        if (st.broken)
            s.act.total = 0.0
    }, function(s) {
        foreach (o in st.pieces)
            if (!o.dead)
                DungeonCartoon.BossObjectDie(o, false)
        if (s.dead || !s.h.IsValid())
            return
        local at = DungeonCartoon.BossGround(st.at.x, st.at.y, pos.z)
        s.h.SetAbsOrigin(at)
        DungeonCartoon.SbHide(s, false)
        s.invulnUntil = Time()
        if (st.broken)
        {
            DungeonCartoon.Fx(at + Vector(0, 0, 80), "vorti1", 1.2)
            local chunk = s.maxhp * u.chunk
            s.hp = (s.hp > chunk + 1.0) ? s.hp - chunk : 1.0
            DungeonCartoon.BossStagger(s, u.stagger)
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AA82FFThe Hollow Helm cracks! \x07FFFFFFHe staggers back together.")
            return
        }
        DungeonCartoon.BossSound("impact", null, at)
        DungeonCartoon.BossShake(at, 14.0, 2000.0, 1.0)
        DungeonCartoon.Fx(at + Vector(0, 0, 8), "shockwave", 1.8)
        DungeonCartoon.BossHitRadius(s, at, u.burst, u.burstDamage, u.burstPush)
        DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// ================================================================= THE EMBER WYRM
DungeonCartoon.BossTypes.ember_wyrm <- DungeonCartoon.SecretBossType({
    name = "The Ember Wyrm", short = "EMBER WYRM"
    intro = "*the magma heaves - a horned head rises out of it, fire pouring from its jaws*"
    model = "models/dungeon_cartoon_models/npcs/ember_wyrm.mdl"
    hpBase = 1200.0, hpPerHuman = 615.0   // (round 47 - the user: "secret bosses might have too much HP": was 1600.0 / 820.0)
    radius = 140.0, height = 220.0
    filmScale = 1.15  // coiled, ~250 wide: a little more room for the close film shots
    speed = 220.0, keepDist = 230.0
    gap = [0.55, 1.05], breather = [4, 6], breatherTime = 1.2
    attacks = [
        { id = "ew_bite",   w = 4, min = 0.0,   max = 290.0,  cd = 0.0,  phase = 0 }
        { id = "ew_tail",   w = 3, min = 0.0,   max = 360.0,  cd = 4.0,  phase = 0, any = true }
        { id = "ew_breath", w = 3, min = 0.0,   max = 650.0,  cd = 9.0,  phase = 0 }
        { id = "ew_spit",   w = 3, min = 200.0, max = 1600.0, cd = 10.0, phase = 0, crowd = 4 }
        { id = "ew_burrow", w = 3, min = 300.0, max = 1600.0, cd = 13.0, phase = 0, any = true }
        { id = "ew_erupt",  w = 2, min = 0.0,   max = 1600.0, cd = 14.0, phase = 1 }
        { id = "ew_coil",   w = 2, min = 0.0,   max = 900.0,  cd = 16.0, phase = 1 }
        { id = "ew_brood",  w = 3, min = 0.0,   max = 3000.0, cd = 24.0, phase = 0, when = "BroodSwarmRoom" }
    ]
    phases = [
        { at = 0.70, scale = 1.05, speed = 1.06, gap = 0.85, rate = 1.08, color = "255 235 215", shout = "*its seams blaze brighter*" }
        { at = 0.40, scale = 1.1, speed = 1.12, gap = 0.72, rate = 1.15, color = "255 215 180", glow = "255 140 50", shout = "*the magma boils - the cracks spread*" }
        { at = 0.15, scale = 1.15, speed = 1.2, gap = 0.6, rate = 1.22, color = "255 190 150", glow = "255 100 20", shout = "*MOLTEN FURY - it thrashes in the fire!*" }
    ]
    reach = { radius = 110.0, damage = 12.0, push = 150.0, color = "255 140 50", fx = "fireball_impact", sound = "impact", name = "magma glob" }
    bite   = { range = 290.0, angle = 45.0, damage = 28.0, push = 500.0, at = 0.45 }
    tail   = { range = 360.0, behind = -0.2, damage = 22.0, push = 680.0, at = 0.45 }
    breath = { windup = 0.6, time = 1.6, range = 650.0, half = 30.0, every = 0.25, damage = 6.0 }
    spit   = { count = [2, 3, 4, 5], delay = 1.2, radius = 120.0, damage = 14.0, push = 250.0, life = 5.0, every = 0.5, burn = 5.0, color = "255 120 30" }
    burrow = { dive = 0.8, under = 1.4, radius = 240.0, damage = 34.0, push = 720.0 }
    erupt  = { arms = [0, 3, 3, 4], points = 10, start = 170.0, step = 85.0, curl = 0.3, delay = 1.0, stagger = 0.14, radius = 80.0, damage = 18.0, push = 400.0 }   // (2026-12-20: a fire spiral)
    coil   = { warn = 0.6, from = 760.0, to = 120.0, time = 2.8, width = 60.0, damage = 22.0, push = 400.0, burst = 170.0, burstDamage = 30.0,
               points = 18, color = "255 120 30", beamWidth = 14.0 }
    brood  = { count = [2, 3, 4, 5], perHumans = 6, ring = [300.0, 700.0], warn = 1.0, max = 10, color = "255 140 50" }
    // ULTIMATE - SEARING SKY (2026-12-11 - was Cataclysm's green rings): embers fall on anyone who stands still - keep moving
    ult = { name = "Searing Sky", hint = "embers fall on anyone who stands still - KEEP MOVING!",
            warn = 2.0, time = 7.0, sample = 0.5, still = 90.0, delay = 0.8, radius = 110.0, damage = 14.0, push = 250.0, max = 14,
            color = "255 120 30", tired = 3.0 }
})
DungeonCartoon.BossSoundSets.ember_wyrm <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                             death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_fire") }

function DungeonCartoon::Boss_ew_bite(s) { DungeonCartoon.SbCone(s, "bite", "swing", s.bt.bite) }
function DungeonCartoon::Boss_ew_brood(s) { DungeonCartoon.SbSwarm(s, "brood", "roar", s.bt.brood, ["worm", "imp", "worm"]) }

function DungeonCartoon::Boss_ew_tail(s)
{
    local c = s.bt.tail
    local T = DungeonCartoon.BossAnimTime(s, "slam", 1.1)
    DungeonCartoon.BossTell(s, T * c.at)
    DungeonCartoon.BossAct(s, "tail", "slam", T, [
        [T * c.at, function(s) {
            DungeonCartoon.BossSound("swing", s.h)
            local pos = s.h.GetOrigin()
            local f = DungeonCartoon.BossFwd(s)
            foreach (p in DungeonCartoon.BossHumans(pos, c.range))
            {
                local o = p.GetOrigin() - pos
                o.z = 0.0
                local l = o.Length()
                if (l > 1.0 && (o.x * f.x + o.y * f.y) / l < c.behind)
                    DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
            }
        }],
    ])
}

function DungeonCartoon::Boss_ew_breath(s)
{
    local c = s.bt.breath
    local tick = [0.0]
    DungeonCartoon.BossTell(s, c.windup)
    DungeonCartoon.BossAct(s, "breath", "cast", c.windup + c.time + 0.3, [], function(s, t, dt) {
        if (t < c.windup || t > c.windup + c.time || t < tick[0])
            return
        tick[0] = t + c.every
        local pos = s.h.GetOrigin()
        local f = DungeonCartoon.BossFwd(s)
        DungeonCartoon.Fx(pos + f * 220.0 + Vector(0, 0, 120), "fireball_impact", 0.5)
        DungeonCartoon.Fx(pos + f * 420.0 + Vector(0, 0, 60), "fireball_impact", 0.5)
        foreach (p in DungeonCartoon.BossInCone(pos, f, c.range, c.half))
            DungeonCartoon.BossHurt(s, p, c.damage, 0.0, pos)
        if (s.target != null && s.target.IsValid())
            DungeonCartoon.BossFace(s, s.target.GetOrigin() - pos, dt, 60.0)
    })
}

function DungeonCartoon::Boss_ew_spit(s)
{
    local c = s.bt.spit
    local victims = DungeonCartoon.BossPickSome(s, DungeonCartoon.BossByPhase(c.count, s), 1600.0)
    DungeonCartoon.BossAct(s, "spit", "cast", c.delay + 0.3, [
        [0.0, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 220)
            DungeonCartoon.BossRainOn(s, victims, c.radius, c.delay, c.color, function(bs, spot) {
                DungeonCartoon.Fx(spot + Vector(0, 0, 10), "fireball_impact", 0.9)
                DungeonCartoon.BossSound("impact", null, spot)
                DungeonCartoon.BossHitRadius(bs, spot, c.radius, c.damage, c.push)
                DungeonCartoon.BossPatch(bs, spot, c.radius, c.life, c.every, c.color, "fireball_impact", function(bs2, p) {
                    if (bs2.state == "ult")
                        return   // (2026-10-13: not during his Cataclysm - get to the rings without it on top)
                    DungeonCartoon.BossHurt(bs2, p, c.burn, 0.0, p.GetOrigin())
                })
            })
            foreach (p in victims)
                if (p.IsValid())
                    DungeonCartoon.BossMissile(s, { from = from, to = p.GetOrigin(), speed = ((p.GetOrigin() - from).Length() / c.delay), arc = 260.0, radius = 0.0,
                                                    damage = 0.0, push = 0.0, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.8 })
            DungeonCartoon.BossSound("cast", s.h)
        }],
    ])
}

// Burrow: it dives into the floor - a ring under its prey - and bursts up out of it.
function DungeonCartoon::Boss_ew_burrow(s)
{
    local c = s.bt.burrow
    local t = s.target
    if (t == null || !t.IsValid())
        return
    local st = { spot = s.h.GetOrigin() }
    DungeonCartoon.BossAct(s, "burrow", "leap", c.dive + c.under + 0.9, [
        [c.dive * 0.85, function(s) {
            DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 8), "dc_dust_burst", 1.2)
            DungeonCartoon.SbHide(s, true, c.under + 0.4)
        }],
        [c.dive, function(s) {
            local o = t.IsValid() ? t.GetOrigin() : s.h.GetOrigin()
            st.spot = DungeonCartoon.BossGround(o.x, o.y, o.z)
            DungeonCartoon.BossRing(st.spot, c.radius, c.under, DungeonCartoon.BossCfg.warnColor)
            DungeonCartoon.BossShake(st.spot, 4.0, 900.0, c.under)
        }],
        [c.dive + c.under, function(s) {
            s.h.SetAbsOrigin(st.spot)
            DungeonCartoon.SbHide(s, false)
            DungeonCartoon.BossAnim(s, "rise", true)
            DungeonCartoon.BossSound("impact", null, st.spot)
            DungeonCartoon.BossShake(st.spot, 14.0, 1600.0, 0.8)
            DungeonCartoon.Fx(st.spot + Vector(0, 0, 8), "shockwave", 1.5)
            DungeonCartoon.Fx(st.spot + Vector(0, 0, 20), "fireball_impact", 1.2)
            DungeonCartoon.BossHitRadius(s, st.spot, c.radius, c.damage, c.push)
        }],
    ])
}

// Fire Spiral (2026-12-20 - the user: not rings): geysers burst out from it along curling arms, one after another -
// stand between the arms.
function DungeonCartoon::Boss_ew_erupt(s)
{
    local c = s.bt.erupt
    local arms = DungeonCartoon.BossByPhase(c.arms, s)
    if (arms < 1)
        return
    local pos = s.h.GetOrigin()
    local a0 = RandomFloat(0.0, 6.283)
    local turn = (RandomInt(0, 1) == 0) ? c.curl : -c.curl
    local pts = []
    for (local m = 0; m < arms; m++)
        for (local k = 0; k < c.points; k++)
        {
            local a = a0 + m * 6.283 / arms + k * turn
            local r = c.start + k * c.step
            pts.append({ at = DungeonCartoon.BossGround(pos.x + cos(a) * r, pos.y + sin(a) * r, pos.z), t = c.delay + k * c.stagger, done = false })
        }
    // each arm drawn as short bars from point to point, each gone as its geyser bursts
    for (local m = 0; m < arms; m++)
        for (local k = 1; k < c.points; k++)
        {
            local a = pts[m * c.points + k - 1].at, b = pts[m * c.points + k].at
            DungeonCartoon.AoeBar(a, b - a, (b - a).Length(), "255 120 30", pts[m * c.points + k].t)
        }
    DungeonCartoon.BossShake(pos, 6.0, 1800.0, 1.5)
    DungeonCartoon.BossAct(s, "erupt", "roar", c.delay + c.points * c.stagger + 0.3, [])
    DungeonCartoon.RunOverTime(pos, c.delay + c.points * c.stagger + 0.5, { bs = s, pts = pts, left = pts.len() }, function(v) {
        if (v.bs.dead)
            return false
        local t = Time() - v.started
        local hit = {}
        foreach (pt in v.pts)
        {
            if (pt.done || t < pt.t)
                continue
            pt.done = true
            v.left--
            DungeonCartoon.Fx(pt.at + Vector(0, 0, 10), "fireball_impact", 0.8)
            foreach (h in DungeonCartoon.BossHumans(pt.at, c.radius))
                if (!(h in hit))
                {
                    hit[h] <- true
                    DungeonCartoon.BossHurt(v.bs, h, c.damage, c.push, pt.at)
                }
        }
        return v.left > 0
    })
}

// Molten Coil: a ring of fire closes in on it - jump it, or be outside it - then bursts where it closes.
function DungeonCartoon::Boss_ew_coil(s)
{
    local c = s.bt.coil
    local center = s.h.GetOrigin()
    local ring = DungeonCartoon.BossWaveRing(center, c.points, c.color, c.beamWidth, c.warn + c.time + 0.4)
    DungeonCartoon.BossWaveRingSet(ring, center, c.from)
    local st = { hit = {} }
    DungeonCartoon.BossAct(s, "coil", "slam", c.warn + c.time + 0.4, [
        [c.warn + c.time, function(s) {
            DungeonCartoon.BossWaveRingKill(ring)
            DungeonCartoon.Fx(center + Vector(0, 0, 8), "shockwave", 1.2)
            DungeonCartoon.Fx(center + Vector(0, 0, 20), "fireball_impact", 1.2)
            DungeonCartoon.BossHitRadius(s, center, c.burst, c.burstDamage, 600.0)
        }],
    ], function(s, tt, dt) {
        if (tt < c.warn || tt > c.warn + c.time)
            return
        local rad = c.from - (c.from - c.to) * ((tt - c.warn) / c.time)
        DungeonCartoon.BossWaveRingSet(ring, center, rad)
        foreach (p in DungeonCartoon.BossHumans(center, rad + c.width))
        {
            if (p in st.hit || !(p.GetFlags() & FL_ONGROUND))
                continue
            local o = p.GetOrigin() - center
            local l = sqrt(o.x * o.x + o.y * o.y)
            if (l < rad - c.width)
                continue
            st.hit[p] <- true
            DungeonCartoon.BossHurt(s, p, c.damage, c.push, center)
        }
    }, function(s) { DungeonCartoon.BossWaveRingKill(ring) })
}

function DungeonCartoon::BossUlt_ember_wyrm(s) { DungeonCartoon.UltSearingSky(s, s.bt.ult) }   // (2026-12-11: its own)

// ================================================================= THE FROST WITCH
DungeonCartoon.BossTypes.frost_witch <- DungeonCartoon.SecretBossType({
    name = "The Frost Witch", short = "FROST WITCH"
    intro = "*the air freezes - a tall figure in a crown of ice steps out of the frost*"
    model = "models/dungeon_cartoon_models/npcs/frost_witch.mdl"
    hpBase = 1050.0, hpPerHuman = 570.0   // (round 47 - the user: "secret bosses might have too much HP": was 1400.0 / 760.0)
    radius = 90.0, height = 250.0
    speed = 250.0, keepDist = 320.0
    gap = [0.5, 1.0], breather = [4, 6], breatherTime = 1.2
    attacks = [
        { id = "fw_staff",  w = 4, min = 0.0,   max = 290.0,  cd = 0.0,  phase = 0 }
        { id = "fw_lance",  w = 4, min = 200.0, max = 1500.0, cd = 4.0,  phase = 0, any = true }
        { id = "fw_nova",   w = 3, min = 0.0,   max = 450.0,  cd = 9.0,  phase = 0 }
        { id = "fw_hail",   w = 3, min = 0.0,   max = 1800.0, cd = 11.0, phase = 0, crowd = 4 }
        { id = "fw_shards", w = 2, min = 0.0,   max = 900.0,  cd = 12.0, phase = 1 }
        { id = "fw_wall",   w = 2, min = 200.0, max = 1400.0, cd = 13.0, phase = 1, any = true }
        { id = "fw_freeze", w = 2, min = 0.0,   max = 1500.0, cd = 16.0, phase = 1, any = true }
        { id = "fw_mirror", w = 3, min = 0.0,   max = 3000.0, cd = 24.0, phase = 1, when = "WitchNoMirrors" }
    ]
    phases = [
        { at = 0.70, scale = 1.05, speed = 1.08, gap = 0.85, rate = 1.08, color = "225 240 255", shout = "*her shards spin faster - frost creeps over the floor*" }
        { at = 0.40, scale = 1.1, speed = 1.14, gap = 0.72, rate = 1.15, color = "200 230 255", glow = "160 220 255", shout = "*her crown blazes - the long night falls*" }
        { at = 0.15, scale = 1.15, speed = 1.22, gap = 0.6, rate = 1.22, color = "180 220 255", glow = "120 200 255", shout = "*ETERNAL WINTER - she unleashes the storm!*" }
    ]
    reach = { radius = 110.0, damage = 12.0, push = 150.0, color = "160 220 255", fx = "frostbolt_impact", sound = "impact", name = "frost shard" }
    staff  = { range = 290.0, angle = 90.0, damage = 22.0, push = 460.0, at = 0.45 }
    lance  = { at = 0.4, range = 1500.0, speed = 1600.0, radius = 55.0, damage = 20.0, push = 300.0, color = "170 230 255" }
    nova   = { warn = 1.0, radius = 450.0, damage = 26.0, push = 520.0, slow = 0.5, slowTime = 2.0, color = "170 230 255" }
    hail   = { count = [2, 3, 4, 5], range = 1500.0, step = 90.0, width = 55.0, warn = 0.8, stagger = 0.06, damage = 16.0, push = 200.0, color = "200 235 255" }   // (2026-12-20: icicle lines)
    shards = { waves = 2, count = 12, gap = 0.5, range = 900.0, speed = 900.0, radius = 45.0, damage = 12.0, push = 200.0, color = "170 230 255" }
    wall   = { count = [0, 2, 2, 3], warn = 1.0, half = 450.0, width = 60.0, damage = 24.0, push = 500.0, slow = 0.5, slowTime = 2.0 }
    freeze = { hold = 5.0, every = 1.0, damage = 4.0, hpBase = 80.0, hpPerHuman = 12.0, scale = 1.5, color = "170 230 255",
               model = "models/dungeon_cartoon_models/dungeon/th_ice_crystals.mdl", chat = "freezes someone solid - \x07FFAA00HIT THE ICE!" }
    mirror = { count = 3, ring = 380.0, time = 6.0, every = 1.3, speed = 1300.0, radius = 45.0, damage = 12.0, color = "170 230 255" }
    // ULTIMATE - HALL OF MIRRORS: she vanishes into one of six ice mirrors - break the one where her reflection blinks
    ult = { name = "Hall of Mirrors", hint = "she's hiding in one of the ice mirrors - break the one where her reflection BLINKS!",
            mirrors = 6, ring = 440.0, time = 8.0, hpBase = 90.0, hpPerHuman = 20.0, fakeHp = 30.0, scale = 2.4, blink = 1.1,
            wrongRadius = 170.0, wrongDamage = 15.0, storm = 35.0, slow = 0.4, slowTime = 3.0, stagger = 3.0, chunk = 0.06, tired = 2.5,
            model = "models/dungeon_cartoon_models/dungeon/th_ice_crystals.mdl", color = "190 235 255" }
})
DungeonCartoon.BossSoundSets.frost_witch <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                              death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_holy") }

function DungeonCartoon::Boss_fw_staff(s) { DungeonCartoon.SbArc(s, "staff", "swing", s.bt.staff) }
function DungeonCartoon::Boss_fw_freeze(s)
{
    DungeonCartoon.BossAct(s, "freeze", "cast", 0.9, [[0.4, function(s) {
        DungeonCartoon.SbPrison(s, s.bt.freeze, "Ice", "FROZEN SOLID - they have to break the ice!", "THAWED!")
    }]])
}

function DungeonCartoon::Boss_fw_lance(s)
{
    local c = s.bt.lance
    local t = s.target
    if (t == null || !t.IsValid())
        return
    DungeonCartoon.BossTell(s, c.at)
    DungeonCartoon.BossAct(s, "lance", "cast", c.at + 0.5, [
        [c.at, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 160)
            local aim = t.IsValid() ? t.GetOrigin() + Vector(0, 0, 40) : from + DungeonCartoon.BossFwd(s) * 800.0
            local d = aim - from
            d.Norm()
            DungeonCartoon.BossMissile(s, { from = from, to = DungeonCartoon.BossReach(s, from, d, c.range), speed = c.speed, arc = 0.0, radius = c.radius,
                                            damage = c.damage, push = c.push, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.8 })
            DungeonCartoon.BossSound("cast", s.h)
        }],
    ])
}

function DungeonCartoon::Boss_fw_nova(s)
{
    local c = s.bt.nova
    local pos = s.h.GetOrigin()
    DungeonCartoon.BossRing(pos, c.radius, c.warn + 0.2, c.color)
    DungeonCartoon.BossAct(s, "nova", "slam", c.warn + 0.8, [
        [c.warn, function(s) {
            DungeonCartoon.BossSound("impact", null, pos)
            DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave", 1.4)
            DungeonCartoon.Fx(pos + Vector(0, 0, 30), "frostbolt_impact", 1.4)
            foreach (p in DungeonCartoon.BossHumans(pos, c.radius))
            {
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
                DungeonCartoon.ApplySlow(p, c.slow, c.slowTime)
            }
        }],
    ])
}

// Icicle Lines (2026-12-20 - the user: not rings): a line out from her through each of a few humans - icicles crash
// down it one after another, marching outward. Sidestep.
function DungeonCartoon::Boss_fw_hail(s)
{
    local c = s.bt.hail
    local who = DungeonCartoon.BossPickSome(s, DungeonCartoon.BossByPhase(c.count, s), 1800.0)
    local lines = []
    foreach (p in who)
        if (p.IsValid())
            lines.append(DungeonCartoon.SbLine(s, p.GetOrigin(), c.range, c.warn))
    if (lines.len() == 0)
        return
    local steps = (c.range / c.step).tointeger()
    DungeonCartoon.BossAct(s, "hail", "roar", c.warn + steps * c.stagger + 0.3, [])
    DungeonCartoon.RunOverTime(s.h.GetOrigin(), c.warn + steps * c.stagger + 0.5, { bs = s, k = 1, hit = {} }, function(v) {
        if (v.bs.dead)
            return false
        local t = Time() - v.started
        while (v.k <= steps && t >= c.warn + v.k * c.stagger)
        {
            foreach (L in lines)
            {
                local len = (L[1] - L[0]).Length()
                local d = v.k * c.step
                if (d > len)
                    continue
                local sp = L[0] + L[2] * d
                if ((v.k % 2) == 0)
                    DungeonCartoon.Fx(sp + Vector(0, 0, 10), "frostbolt_impact", 0.6)
                foreach (h in DungeonCartoon.BossHumans(sp, c.width))
                    if (!(h in v.hit))
                    {
                        v.hit[h] <- true
                        DungeonCartoon.BossHurt(v.bs, h, c.damage, c.push, sp)
                    }
            }
            v.k++
        }
        return v.k <= steps
    })
}

function DungeonCartoon::Boss_fw_shards(s)
{
    local c = s.bt.shards
    local ev = []
    for (local w = 0; w < c.waves; w++)
        ev.append([0.5 + w * c.gap, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 120)
            local off = RandomFloat(0.0, 6.283)
            for (local k = 0; k < c.count; k++)
            {
                local a = off + k * 6.283 / c.count
                local to = DungeonCartoon.BossReach(s, from, Vector(cos(a), sin(a), 0), c.range)
                DungeonCartoon.BossMissile(s, { from = from, to = to, speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage, push = c.push,
                                                explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.5 })
            }
            DungeonCartoon.BossSound("cast", s.h)
        }])
    DungeonCartoon.BossAct(s, "shards", "roar", 0.5 + c.waves * c.gap + 0.4, ev)
}

// Glacial Wall: across each of a few of them, a line - ice bursts up along it.
function DungeonCartoon::Boss_fw_wall(s)
{
    local c = s.bt.wall
    local lines = []
    local pos = s.h.GetOrigin()
    foreach (p in DungeonCartoon.BossPickSome(s, DungeonCartoon.BossByPhase(c.count, s), 1400.0))
    {
        local o = p.GetOrigin()
        local d = o - pos
        d.z = 0.0
        if (d.LengthSqr() < 1.0)
            continue
        d.Norm()
        local side = Vector(-d.y, d.x, 0)
        local g = DungeonCartoon.BossGround(o.x, o.y, o.z)
        local a = g - side * c.half, b = g + side * c.half
        DungeonCartoon.BossLine(a, side, c.half * 2.0, 48.0, c.warn)
        lines.append([a, b, side])
    }
    DungeonCartoon.BossAct(s, "wall", "slam", c.warn + 0.6, [
        [c.warn, function(s) {
            foreach (L in lines)
            {
                for (local d = 0.0; d <= c.half * 2.0; d += 150.0)
                    DungeonCartoon.Fx(L[0] + L[2] * d + Vector(0, 0, 10), "frostbolt_impact", 0.7)
                foreach (p in DungeonCartoon.BossNearSegment(L[0], L[1], c.width))
                {
                    DungeonCartoon.BossHurt(s, p, c.damage, c.push, p.GetOrigin() - L[2] * 10.0)
                    DungeonCartoon.ApplySlow(p, c.slow, c.slowTime)
                }
            }
            DungeonCartoon.BossSound("impact", null, pos)
        }],
    ])
}

// Mirror Images: her ice copies round the room throw lances too, for a while.
function DungeonCartoon::BossWhen_WitchNoMirrors(s)
{
    return !("mirrorsUntil" in s) || Time() >= s.mirrorsUntil + 2.0
}

function DungeonCartoon::Boss_fw_mirror(s)
{
    local c = s.bt.mirror
    local pos = s.h.GetOrigin()
    local phs = []
    local a0 = RandomFloat(0.0, 6.283)
    for (local k = 0; k < c.count; k++)
    {
        local a = a0 + k * 6.283 / c.count
        local sp = DungeonCartoon.BossGround(pos.x + cos(a) * c.ring, pos.y + sin(a) * c.ring, pos.z)
        if (DC_TraceLine(pos + Vector(0, 0, 40), sp + Vector(0, 0, 40), s.h) < 0.95)
            sp = DungeonCartoon.BossGround(pos.x + cos(a) * c.ring * 0.5, pos.y + sin(a) * c.ring * 0.5, pos.z)
        local ph = DungeonCartoon.BossPhantom(s, sp, c.color, 150)
        if (ph != null)
        {
            DungeonCartoon.BossKeep(s, ph)
            EntFireByHandle(ph, "Kill", "", c.time, null, null)
            phs.append(ph)
            DungeonCartoon.Fx(sp + Vector(0, 0, 20), "frostbolt_impact", 0.8)
        }
    }
    s.mirrorsUntil <- Time() + c.time
    DungeonCartoon.BossAct(s, "mirror", "leap", 0.9, [])
    DungeonCartoon.RunOverTime(pos, c.time, { bs = s, phs = phs, next = Time() + 0.8 }, function(v) {
        if (v.bs.dead)
        {
            foreach (ph in v.phs)
                if (ph.IsValid())
                    ph.Kill()
            return false
        }
        if (Time() < v.next)
            return true
        v.next = Time() + c.every
        foreach (ph in v.phs)
        {
            if (!ph.IsValid())
                continue
            local from = ph.GetOrigin() + Vector(0, 0, 150)
            local p = DungeonCartoon.BossNearestHuman(ph.GetOrigin(), 1600.0)
            if (p == null)
                continue
            ph.AcceptInput("SetAnimation", "cast", null, null)
            local d = p.GetOrigin() + Vector(0, 0, 40) - from
            d.Norm()
            DungeonCartoon.BossMissile(v.bs, { from = from, to = DungeonCartoon.BossReach(v.bs, from, d, 1600.0), speed = c.speed, arc = 0.0, radius = c.radius,
                                               damage = c.damage, push = 150.0, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.6 })
        }
        return true
    })
}

// ULTIMATE - HALL OF MIRRORS
function DungeonCartoon::BossUlt_frost_witch(s)
{
    local u = s.bt.ult
    local pos = s.h.GetOrigin()
    local humans = DungeonCartoon.CountHumansAlive()
    local st = { broken = false, at = pos, mirrors = [], next = 0.0 }
    local real = RandomInt(0, u.mirrors - 1)
    DungeonCartoon.Fx(pos + Vector(0, 0, 40), "frostbolt_impact", 1.5)
    DungeonCartoon.SbHide(s, true, u.time + 1.0)
    local a0 = RandomFloat(0.0, 6.283)
    for (local k = 0; k < u.mirrors; k++)
    {
        local a = a0 + k * 6.283 / u.mirrors
        local sp = DungeonCartoon.BossGround(pos.x + cos(a) * u.ring, pos.y + sin(a) * u.ring, pos.z)
        if (DC_TraceLine(pos + Vector(0, 0, 40), sp + Vector(0, 0, 40), s.h) < 0.95)
            sp = DungeonCartoon.BossGround(pos.x + cos(a) * u.ring * 0.5, pos.y + sin(a) * u.ring * 0.5, pos.z)
        local isReal = k == real
        local o = DungeonCartoon.BossObject(s, sp, u.model, isReal ? "Ice Mirror" : "Ice Mirror", isReal ? u.hpBase + u.hpPerHuman * humans : u.fakeHp,
            u.scale, u.color, null,
            function(o, killed) {
                if (!killed)
                    return
                if (o.isReal)
                {
                    o.st.broken = true
                    o.st.at = o.h.GetOrigin()
                    return
                }
                // a false one: a burst of frost on whoever broke it
                local at = o.h.GetOrigin()
                DungeonCartoon.Fx(at + Vector(0, 0, 30), "frostbolt_impact", 1.0)
                foreach (p in DungeonCartoon.BossHumans(at, u.wrongRadius))
                {
                    DungeonCartoon.BossHurt(o.boss, p, u.wrongDamage, 300.0, at)
                    DungeonCartoon.ApplySlow(p, u.slow, 1.5)
                }
            })
        if (o == null)
            continue
        o.isReal <- isReal
        o.st <- st
        st.mirrors.append(o)
    }
    foreach (p in DungeonCartoon.BossHumans(pos, DungeonCartoon.BossCfg.hudRange))
        DungeonCartoon.CenterMsg(p, "HALL OF MIRRORS - break the mirror where her reflection BLINKS!", 2.5)
    DungeonCartoon.BossAct(s, "ult", "idle", u.time, [], function(s, tt, dt) {
        if (st.broken)
        {
            s.act.total = 0.0
            return
        }
        if (tt < st.next)
            return
        st.next = tt + u.blink
        foreach (o in st.mirrors)
            if (o.isReal && !o.dead && o.h.IsValid())
                DungeonCartoon.BossGlow(o.h.GetOrigin() + Vector(0, 0, 110), "220 245 255", 1.5, 0.35, 255)
    }, function(s) {
        foreach (o in st.mirrors)
            if (!o.dead)
                DungeonCartoon.BossObjectDie(o, false)
        if (s.dead || !s.h.IsValid())
            return
        local at = DungeonCartoon.BossGround(st.at.x, st.at.y, pos.z)
        s.h.SetAbsOrigin(at)
        DungeonCartoon.SbHide(s, false)
        s.invulnUntil = Time()
        DungeonCartoon.Fx(at + Vector(0, 0, 40), "frostbolt_impact", 1.4)
        if (st.broken)
        {
            local chunk = s.maxhp * u.chunk
            s.hp = (s.hp > chunk + 1.0) ? s.hp - chunk : 1.0
            DungeonCartoon.BossStagger(s, u.stagger)
            DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07A0DCFFHer mirror shatters! \x07FFFFFFThe Frost Witch staggers out of it.")
            return
        }
        DungeonCartoon.BossShake(at, 10.0, 2400.0, 1.2)
        foreach (p in DungeonCartoon.BossHumans(at, 3000.0))
        {
            DungeonCartoon.Fx(p.GetOrigin() + Vector(0, 0, 50), "frostbolt_impact", 0.6)
            DungeonCartoon.BossHurt(s, p, u.storm, 0.0, p.GetOrigin())
            DungeonCartoon.ApplySlow(p, u.slow, u.slowTime)
        }
        DungeonCartoon.BossExhaust(s, u.tired)
    })
}

// ================================================================= THE SNOWBEAST
// (b1 - the user: "a new Snowbeast secret boss in the snow stage" / "finish the snowman boss or snowbeast") a hulking snow
// beast with a pipe (2026-12-12 - the user: no candy shiv in its paw - it throws snowballs), in the Frozen Garden's other lair (the Frost Witch's the other half of the time).
// npc_models: newchars_snow_build.py - npcs/snowbeast.mdl (Rig_Large; idle walk run swing slam cast roar leap hit death
// death_pose) and its presents fx/present_mimic_a / _b. Every human near when it dies: boss_snowbeast ("Meltdown") - the
// Snowbeast zombie class (unlockclasses.nut).
//   Shiv Stab, Candy Cane Sweep, Grabber Claw (a hook), Snowball Bowling (a fan along the floor, slows), Pipe Smoke (a frost
//   cone, slows), Rolling Snowball (down the red line, it grows), Gift Wrapped (presents round the room: break them before
//   they snap open), Snow Mimics; ULTIMATE AVALANCHE (green rings - the rest of the floor is buried)
DungeonCartoon.SnowCfg <- {
    presentModels = ["models/dungeon_cartoon_models/fx/present_mimic_a.mdl", "models/dungeon_cartoon_models/fx/present_mimic_b.mdl"]
    // (2026-12-10 - the user: a snowball model the boss throws, scaled down for the zombie class) snowball_build.py: 120
    // across at modelscale 1, its middle at its origin - `ballRadius` at 1
    ballModel     = "models/dungeon_cartoon_models/fx/snowball.mdl"
    ballRadius    = 60.0
    volleyScale   = 0.45   // (a volley's snowballs - 54 across)
    volleyKeep    = 12     // (as many reused for them - snowballs.max)
}

// (2026-12-10) a snowball seen flying from `from` to `to` in `time` s - an arc `arc` high, turning as it goes; one reused
// prop a `key` (no new entity a throw - the string pool), hidden when it lands
function DungeonCartoon::SnowballFly(key, from, to, time, scale, arc = 120.0)
{
    local e = DungeonCartoon.ReusedEnt(key, "prop_dynamic_override", { origin = from, model = DungeonCartoon.SnowCfg.ballModel, solid = 0,
                                                                      disableshadows = 1 })
    if (e == null || !e.IsValid())
        return
    DungeonCartoon.ReuseMove(e, from)
    try { e.SetModelScale(scale, 0.0) } catch (x) {}
    e.EnableDraw()
    local gen = DungeonCartoon.ReuseStamp(key)
    DungeonCartoon.RunOverTime(from, time + 0.2, { e = e, from = from, to = to, time = time, arc = arc, key = key, gen = gen }, function(v) {
        if (!v.e.IsValid() || DungeonCartoon.ReusedGen[v.key] != v.gen)
            return false   // (gone, or thrown again since - the newer throw has it)
        local k = (Time() - v.started) / v.time
        if (k >= 1.0)
        {
            v.e.DisableDraw()
            return false
        }
        v.e.SetAbsOrigin(v.from + (v.to - v.from) * k + Vector(0, 0, 4.0 * v.arc * k * (1.0 - k)))
        v.e.SetLocalAngles(QAngle(k * 540.0, 0, k * 200.0))
        return true
    })
}
DungeonCartoon.BossTypes.snowbeast <- DungeonCartoon.SecretBossType({
    name = "The Snowbeast", short = "SNOWBEAST"
    intro = "*a snowdrift in the corner shudders - and stands up, grinning, a snowball already in its paw*"
    model = "models/dungeon_cartoon_models/npcs/snowbeast.mdl"
    hpBase = 1050.0, hpPerHuman = 570.0   // (as the Frost Witch - the same stage's other secret boss)
    radius = 100.0, height = 270.0
    speed = 255.0, keepDist = 520.0   // (2026-12-10: it keeps its distance and throws - was 230)
    gap = [0.5, 1.0], breather = [4, 6], breatherTime = 1.2
    attacks = [
        // (2026-12-10 - the user: "more focused on ranged throwing snowballs" - the Shiv Stab and the candy cane's Grabber
        // Claw out; a shove only for whoever's on top of it)
        { id = "sn_toss",      w = 5, min = 0.0,   max = 1500.0, cd = 0.0,  phase = 0 }
        { id = "sn_sweep",     w = 2, min = 0.0,   max = 260.0,  cd = 4.0,  phase = 0 }
        { id = "sn_barrage",   w = 3, min = 150.0, max = 1500.0, cd = 7.0,  phase = 0 }
        { id = "sn_snowballs", w = 3, min = 0.0,   max = 1800.0, cd = 10.0, phase = 0, crowd = 4 }
        { id = "sn_breath",    w = 3, min = 0.0,   max = 500.0,  cd = 10.0, phase = 0 }
        { id = "sn_roll",      w = 2, min = 300.0, max = 1400.0, cd = 12.0, phase = 1, any = true }
        { id = "sn_presents",  w = 2, min = 0.0,   max = 3000.0, cd = 20.0, phase = 1, when = "SnowNoPresents" }
        { id = "sn_mimics",    w = 2, min = 0.0,   max = 3000.0, cd = 24.0, phase = 0, when = "BroodSwarmRoom" }
    ]
    phases = [
        { at = 0.70, scale = 1.05, speed = 1.08, gap = 0.85, rate = 1.08, color = "235 245 255", shout = "*it packs more snow onto itself - and grins wider*" }
        { at = 0.40, scale = 1.1, speed = 1.15, gap = 0.72, rate = 1.15, color = "215 235 255", glow = "200 235 255", shout = "*its pipe glows blue - the air turns to frost*" }
        { at = 0.15, scale = 1.04, speed = 1.3, gap = 0.6, rate = 1.24, color = "190 225 255", glow = "140 210 255", shout = "*MELTDOWN - it's melting, and it's FURIOUS!*" }
    ]
    reach = { radius = 110.0, damage = 12.0, push = 160.0, color = "220 240 255", fx = "frostbolt_impact", sound = "impact", name = "snowball" }
    stab     = { range = 260.0, angle = 45.0, damage = 26.0, push = 460.0, at = 0.45 }
    sweep    = { range = 330.0, angle = 110.0, damage = 18.0, push = 620.0, at = 0.5 }
    // (2026-12-10) a snowball at its target (a ring at their feet first), and a barrage of them one after another
    toss     = { delay = 0.6, radius = 90.0, damage = 16.0, push = 160.0, slow = 0.7, slowTime = 1.0, arc = 140.0, color = "230 245 255" }
    barrage  = { shots = [4, 5, 5, 6], gap = 0.35, delay = 0.55, radius = 100.0, damage = 11.0, push = 140.0, slow = 0.7, slowTime = 1.0,
                 arc = 120.0, color = "230 245 255" }
    claw     = { range = 900.0, warn = 0.8, width = 60.0, damage = 12.0, pull = 900.0, stuck = 1.0, color = "255 90 90", fx = "frostbolt_impact",
                 msg = "HOOKED BY THE CANDY CANE!" }
    snowballs = { waves = [2, 2, 3, 3], balls = [5, 5, 6, 7], spread = 70.0, gap = 1.0, speed = 650.0, range = 1400.0, radius = 55.0, damage = 14.0,
                  push = 200.0, slow = 0.6, slowTime = 1.5, color = "230 245 255" }   // (2026-12-20: bowled in a fan - the next wave fills the gaps)
    breath   = { windup = 0.7, time = 1.8, range = 520.0, half = 32.0, every = 0.25, damage = 5.0, slow = 0.55, slowTime = 0.6 }
    roll     = { range = 1300.0, warn = 1.0, time = 1.5, scale = [1.0, 2.2],   // (2026-12-10: the snowball model - 60 .. 132 round; was [0.7, 1.7] on the boulder)
                  radius = [70.0, 140.0], damage = 24.0, push = 560.0,
                 slow = 0.5, slowTime = 2.0, burst = 180.0, burstDamage = 14.0, color = "235 245 255" }
    presents = { count = [0, 3, 3, 4], ring = [250.0, 650.0], fuse = 6.0, hpBase = 35.0, hpPerHuman = 6.0, scale = 1.2, radius = 210.0,
                 damage = 20.0, push = 360.0, slow = 0.5, slowTime = 2.0, color = "255 255 255" }
    mimics   = { count = [2, 3, 4, 5], perHumans = 6, ring = [300.0, 700.0], warn = 1.0, max = 10, color = "220 240 255" }
    // ULTIMATE - SNOW WALLS (2026-12-11 - was Avalanche's green rings): walls of snow sweep across the grotto, one after
    // another from new sides - each with one GAP to stand in
    ult = { name = "Snow Walls", hint = "walls of snow sweep the room - get to the GAP in each one!",
            warn = 1.6, waves = [2, 3, 3, 4], speed = [420.0, 440.0, 460.0, 480.0], gap = [260.0, 240.0, 220.0, 200.0],
            // (2026-12-21) the walls measured on the room each wave (UltSnowWalls): traced up to `reach` every way, three lines
            // `probe` apart, never under `minReach`; the gap kept `gapEdge` off the side walls and within `gapRange` of him
            reach = 2000.0, minReach = 600.0, probe = 260.0, gapEdge = 120.0,
            gapRange = 900.0, depth = 40.0, between = 0.5, damage = 18.0, push = 520.0, slow = 0.6, slowTime = 1.5,
            color = "235 245 255", gapColor = "120 200 255", tired = 3.0 }
})
DungeonCartoon.BossSoundSets.snowbeast <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                            death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_holy") }
foreach (m in DungeonCartoon.SnowCfg.presentModels)
    PrecacheModel(m)
PrecacheModel(DungeonCartoon.SnowCfg.ballModel)

function DungeonCartoon::Boss_sn_stab(s) { DungeonCartoon.SbCone(s, "stab", "swing", s.bt.stab) }
function DungeonCartoon::Boss_sn_sweep(s) { DungeonCartoon.SbArc(s, "sweep", "slam", s.bt.sweep) }
function DungeonCartoon::Boss_sn_claw(s) { DungeonCartoon.SbHook(s, "claw", "cast", s.bt.claw) }
function DungeonCartoon::Boss_sn_mimics(s) { DungeonCartoon.SbSwarm(s, "mimics", "roar", s.bt.mimics, ["gift_a", "gift_b"]) }   // (2026-12-10: its own presents - npcs.nut)

// (2026-12-10) one snowball at its target: a ring at their feet, the snowball (one reused prop a `key`) on its way there
function DungeonCartoon::SnowShot(s, c, key)
{
    local t = s.target
    if (t == null || !t.IsValid() || !t.IsAlive())
        return
    DungeonCartoon.BossRainOn(s, [t], c.radius, c.delay, c.color, function(bs, spot) {
        DungeonCartoon.Fx(spot + Vector(0, 0, 10), "frostbolt_impact", 0.6)
        foreach (p in DungeonCartoon.BossHumans(spot, c.radius))
        {
            DungeonCartoon.BossHurt(bs, p, c.damage, c.push, spot)
            DungeonCartoon.ApplySlow(p, c.slow, c.slowTime)
        }
    }, function(bs, spot, i) {
        local sc = DungeonCartoon.SnowCfg
        if (bs.h.IsValid())
            DungeonCartoon.SnowballFly(key, bs.h.GetOrigin() + Vector(0, 0, 150) + DungeonCartoon.BossFwd(bs) * 40.0,
                spot + Vector(0, 0, sc.ballRadius * sc.volleyScale), c.delay, sc.volleyScale, c.arc)
    })
    DungeonCartoon.BossSound("swing", s.h)
}

// Snowball: its plain attack now - one at its target
function DungeonCartoon::Boss_sn_toss(s)
{
    local c = s.bt.toss
    DungeonCartoon.BossAct(s, "toss", "swing", 0.25 + c.delay + 0.2, [[0.25, function(s) { DungeonCartoon.SnowShot(s, c, "sn_toss") }]])
}

// Snowball Barrage: one after another at its target - each where they are as it throws
function DungeonCartoon::Boss_sn_barrage(s)
{
    local c = s.bt.barrage
    local n = DungeonCartoon.BossByPhase(c.shots, s)
    local ev = []
    local shot = function(k) { return function(s) { DungeonCartoon.SnowShot(s, c, "sn_bar_" + k) } }
    for (local k = 0; k < n; k++)
        ev.append([0.3 + k * c.gap, shot(k)])
    DungeonCartoon.BossAct(s, "barrage", "cast", 0.3 + n * c.gap + c.delay, ev)
}
function DungeonCartoon::BossUlt_snowbeast(s) { DungeonCartoon.UltSnowWalls(s, s.bt.ult) }   // (2026-12-11: its own)

// Snowball Bowling (2026-12-20 - the user: not rings): a fan of snowballs rolled out along the floor - find a gap; the
// next fan is turned half a gap, so step into the last one's gap again.
function DungeonCartoon::Boss_sn_snowballs(s)
{
    local c = s.bt.snowballs
    local waves = DungeonCartoon.BossByPhase(c.waves, s)
    local n = DungeonCartoon.BossByPhase(c.balls, s)
    local ev = []
    for (local w = 0; w < waves; w++)
    {
        local half = (w % 2 == 1)
        local ww = w
        ev.append([0.4 + w * c.gap, function(s) {
            local sc = DungeonCartoon.SnowCfg
            local from = s.h.GetOrigin() + Vector(0, 0, 30)
            local aim = (s.target != null && s.target.IsValid()) ? s.target.GetOrigin() - from : DungeonCartoon.BossFwd(s)
            local a0 = atan2(aim.y, aim.x)
            local gap = c.spread / (n - 1) * 0.01745329
            local lift = Vector(0, 0, sc.ballRadius * sc.volleyScale - 30.0)
            for (local k = 0; k < n; k++)
            {
                local a = a0 + (k - (n - 1) * 0.5) * gap + (half ? gap * 0.5 : 0.0)
                local d = Vector(cos(a), sin(a), 0)
                local to = DungeonCartoon.BossReach(s, from, d, c.range)
                local T = (to - from).Length() / c.speed
                DungeonCartoon.SnowballFly("sn_vol_" + ((k + ww * n) % sc.volleyKeep), from + lift, to + lift, T, sc.volleyScale, 0.0)
                DungeonCartoon.BossMissile(s, { from = from, to = to, speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage, push = c.push,
                    explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.25,
                    onHit = function(p) { DungeonCartoon.ApplySlow(p, c.slow, c.slowTime) } })
            }
            DungeonCartoon.BossSound("swing", s.h)
        }])
    }
    DungeonCartoon.BossAct(s, "snowballs", "cast", 0.4 + waves * c.gap + 0.4, ev)
}

// Pipe Smoke: a long puff of frost from its pipe - a cone in front that slows, turning after its target.
function DungeonCartoon::Boss_sn_breath(s)
{
    local c = s.bt.breath
    local tick = [0.0]
    DungeonCartoon.BossTell(s, c.windup)
    DungeonCartoon.BossAct(s, "breath", "roar", c.windup + c.time + 0.3, [], function(s, t, dt) {
        if (t < c.windup || t > c.windup + c.time || t < tick[0])
            return
        tick[0] = t + c.every
        local pos = s.h.GetOrigin()
        local f = DungeonCartoon.BossFwd(s)
        DungeonCartoon.Fx(pos + f * 200.0 + Vector(0, 0, 150), "frostbolt_impact", 0.5)
        DungeonCartoon.Fx(pos + f * 400.0 + Vector(0, 0, 70), "frostbolt_impact", 0.5)
        foreach (p in DungeonCartoon.BossInCone(pos, f, c.range, c.half))
        {
            DungeonCartoon.BossHurt(s, p, c.damage, 0.0, pos)
            DungeonCartoon.ApplySlow(p, c.slow, c.slowTime)
        }
        if (s.target != null && s.target.IsValid())
            DungeonCartoon.BossFace(s, s.target.GetOrigin() - pos, dt, 55.0)
    })
}

// Rolling Snowball: a snowball rolls down the red line, growing as it goes - whoever it runs over is knocked flat and
// slowed; it bursts where it stops. One snowball a round, reused (the string pool).
function DungeonCartoon::Boss_sn_roll(s)
{
    local c = s.bt.roll
    local t = s.target
    if (t == null || !t.IsValid())
        return
    local L = DungeonCartoon.SbLine(s, t.GetOrigin(), c.range, c.warn)
    local hit = {}
    local st = { ball = null, burst = false, ang = 0.0 }
    DungeonCartoon.BossAct(s, "roll", "cast", c.warn + c.time + 0.3, [
        [c.warn * 0.6, function(s) { DungeonCartoon.BossSound("swing", s.h) }],
    ], function(s, tt, dt) {
        if (tt < c.warn)
            return
        local k = (tt - c.warn) / c.time
        if (k > 1.0)
            k = 1.0
        local p = L[0] + (L[1] - L[0]) * k
        local g = DungeonCartoon.BossGround(p.x, p.y, p.z + 20.0)
        local sc = c.scale[0] + (c.scale[1] - c.scale[0]) * k
        local rad = c.radius[0] + (c.radius[1] - c.radius[0]) * k
        if (st.ball == null)
        {
            st.ball = DungeonCartoon.ReusedEnt("sn_ball", "prop_dynamic_override", { origin = g, model = DungeonCartoon.SnowCfg.ballModel, solid = 0,
                                                                                    disableshadows = 1 })   // (2026-12-10: the snowball - its own white, no tint)
            if (st.ball != null)
            {
                DungeonCartoon.ReuseMove(st.ball, g)
                st.ball.EnableDraw()
            }
        }
        if (st.ball != null && st.ball.IsValid() && !st.burst)
        {
            st.ang += dt * 400.0 / sc
            st.ball.SetAbsOrigin(g + Vector(0, 0, DungeonCartoon.SnowCfg.ballRadius * sc))   // (2026-12-10: the snowball's middle at its origin - on the ground)
            st.ball.SetLocalAngles(QAngle(st.ang % 360.0, atan2(L[2].y, L[2].x) * 57.2958, 0))
            try { st.ball.SetModelScale(sc, 0.0) } catch (e) {}
        }
        if (!st.burst)
            foreach (h in DungeonCartoon.BossHumans(g, rad))
                if (!(h in hit))
                {
                    hit[h] <- true
                    DungeonCartoon.BossHurt(s, h, c.damage, c.push, g)
                    DungeonCartoon.ApplySlow(h, c.slow, c.slowTime)
                }
        if (k >= 1.0 && !st.burst)
        {
            st.burst = true
            DungeonCartoon.Fx(g + Vector(0, 0, 30), "frostbolt_impact", 1.4)
            DungeonCartoon.Fx(g + Vector(0, 0, 8), "dc_dust_burst", 1.2)
            DungeonCartoon.BossSound("impact", null, g)
            foreach (h in DungeonCartoon.BossHumans(g, c.burst))
                if (!(h in hit))
                    DungeonCartoon.BossHurt(s, h, c.burstDamage, c.push * 0.6, g)
            if (st.ball != null && st.ball.IsValid())
                st.ball.DisableDraw()
        }
    }, function(s) {
        if (st.ball != null && st.ball.IsValid())
            st.ball.DisableDraw()
    })
}

// Gift Wrapped: presents drop round the room - each one a mimic: break it before its fuse runs out, or it snaps open on
// whoever's near (hurt, slowed).
function DungeonCartoon::BossWhen_SnowNoPresents(s)
{
    if (!("snowPresents" in s))
        return true
    foreach (o in s.snowPresents)
        if (!o.dead)
            return false
    return true
}

function DungeonCartoon::Boss_sn_presents(s)
{
    local c = s.bt.presents
    local n = DungeonCartoon.BossByPhase(c.count, s)
    if (n < 1)
        n = 1
    local pos = s.h.GetOrigin()
    local humans = DungeonCartoon.CountHumansAlive()
    local a0 = RandomFloat(0.0, 6.283)
    s.snowPresents <- []
    DungeonCartoon.BossAct(s, "presents", "roar", 1.2, [[0.5, function(s) {
        for (local k = 0; k < n; k++)
        {
            local a = a0 + k * 6.283 / n
            local d = RandomFloat(c.ring[0], c.ring[1])
            local sp = DungeonCartoon.BossGround(pos.x + cos(a) * d, pos.y + sin(a) * d, pos.z)
            if (DC_TraceLine(pos + Vector(0, 0, 40), sp + Vector(0, 0, 40), s.h) < 0.95)
                sp = DungeonCartoon.BossGround(pos.x + cos(a) * d * 0.45, pos.y + sin(a) * d * 0.45, pos.z)
            local o = DungeonCartoon.BossObject(s, sp, DungeonCartoon.SnowCfg.presentModels[k % 2], "Present", c.hpBase + c.hpPerHuman * humans,
                c.scale, c.color,
                function(o, now) {
                    if (now < o.fuse)
                        return
                    // its fuse is out: it snaps open
                    local at = o.h.GetOrigin()
                    DungeonCartoon.Fx(at + Vector(0, 0, 30), "frostbolt_impact", 1.1)
                    DungeonCartoon.BossSound("impact", null, at)
                    foreach (p in DungeonCartoon.BossHumans(at, o.c.radius))
                    {
                        DungeonCartoon.BossHurt(o.boss, p, o.c.damage, o.c.push, at)
                        DungeonCartoon.ApplySlow(p, o.c.slow, o.c.slowTime)
                    }
                    DungeonCartoon.BossObjectDie(o, false)
                },
                function(o, killed) {
                    if (killed && o.h.IsValid())
                        DungeonCartoon.Fx(o.h.GetOrigin() + Vector(0, 0, 20), "dc_dust_burst", 0.8)
                })
            if (o == null)
                continue
            o.fuse <- Time() + c.fuse
            o.c    <- c
            DungeonCartoon.BossRing(sp, c.radius, c.fuse, "255 90 90")
            DungeonCartoon.Fx(sp + Vector(0, 0, 8), "dc_dust_burst", 0.7)
            s.snowPresents.append(o)
        }
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444SNOWBEAST \x07FFFFFFhands out presents - \x07FFAA00BREAK THEM before they snap open!")
    }]])
}

// ================================================================= THE CLOCKWORK DUET
// (2026-12-10 - the user: "the 2 robots you made ... function as a duo boss. So both bosses are being fought at the same time,
// but it will be a secret boss" / "if you kill one of the robots, the other robot will be much stronger. So you have to kind of
// like kill the bosses at the same time" / "One boss drops one of the classes, and the other boss drops the other class")
// TOCK (big, orange - Robot One) and TICK (small, quick, blue - Robot Two) dance together: each has its own moves, and three
// they do TOGETHER (DUET_MOVES: Crossing Step, Pirouette, Mirror Leap). The first to fall gives its class at once (bt.reward -
// every human near), and the other GRIEVES (DuetRage: it heals, hits harder but slower, and takes its partner's volley); the music
// turns. Their lair: the Clockwork Ballroom (world_build.py SECRET_LAIRS duet_tock - a workshop), after a Hall of Empty Armour.
// SecretBossCfg.bosses.duet_tock (duo = "duet_tick") - SecretBossRise brings both up, SecretBossDown waits for both.
// npcs/robot_one.mdl, npcs/robot_two.mdl - robots_build.py (the medium rig: idle walk run swing slam cast roar leap hit death
// death_pose, shoot shooting aim kick dodge_l dodge_r dodge_b); skin 0 orange, 1 blue
DungeonCartoon.BossTypes.duet_tock <- DungeonCartoon.SecretBossType({
    name = "Tock", short = "TOCK"
    intro = "*gears grind in the dark - two robots bow to each other... and the dance begins*"
    reward = "knightboss"   // (Clockstopper: the Combat Mech class - its fall)
    filmTitle = "THE CLOCKWORK DUET"   // (its entrance film is both of theirs - cutscene.nut films.duet_tock)
    model = "models/dungeon_cartoon_models/npcs/robot_one.mdl"
    skin = 0, scale = 2.6   // (72 tall at 1: ~187 - 2026-12-21 - the user: "about the same size and bigger than human models" - was 3.4, ~245)
    hpBase = 950.0, hpPerHuman = 494.0   // (2026-12-21, later - the user: "reduce the HP on Tick tock by like 5%" - was 1000 / 520)
    // (2026-12-21 - the user: "too weak ... they should have their own HP": each nearly a whole
                                           //  secret boss now - was 560 / 300, half of one; and the last one rages)
    radius = 32.0, height = 72.0   // (2026-12-21 - the user: "weird different sizes ... fucks the intro camera and outro ... the hitbox is not
                                   //  the same as the prop_dynamic": these are at scale 1 and get x scale - they were 110 / 250, already
                                   //  scaled: a hitbox 375 wide and 850 tall, and the films framed a robot 850 tall)
    filmScale = 1.3
    speed = 150.0, keepDist = 260.0
    gap = [0.7, 1.2], breather = [4, 6], breatherTime = 1.4
    // (2026-12-21 - the user: "I only want one boss to chase at the same time ... the other one doing something else in the
    // background ... throwing gears") the LEAD chases and fights up close, the one BEHIND keeps away and throws (DuetRole -
    // they swap every so often); alone, it has them all
    attacks = [
        { id = "tock_punch",   w = 4, min = 0.0,   max = 320.0,  cd = 0.0,  phase = 0, when = "DuetLead" }
        { id = "tock_stomp",   w = 3, min = 0.0,   max = 420.0,  cd = 5.0,  phase = 0, when = "DuetLead" }
        { id = "tock_leap",    w = 2, min = 400.0, max = 1400.0, cd = 12.0, phase = 1, any = true, when = "DuetLead" }
        { id = "tock_cog",     w = 4, min = 0.0,   max = 1800.0, cd = 0.0,  phase = 0, when = "DuetBack" }
        { id = "tock_rockets", w = 3, min = 0.0,   max = 1800.0, cd = 11.0, phase = 0, crowd = 3, when = "DuetBack" }
        { id = "tock_laser",   w = 3, min = 200.0, max = 1500.0, cd = 9.0,  phase = 0, any = true, when = "DuetBack" }
        { id = "tock_spiral",  w = 3, min = 0.0,   max = 2000.0, cd = 10.0, phase = 0, when = "DuetBack" }
        { id = "duet_spin",    w = 3, min = 0.0,   max = 2000.0, cd = 14.0, phase = 0, any = true, when = "DuetTogether" }
    ]
    phases = [
        // (2026-12-21 - the user: "it shifts him to 2 different sizes but never resizes him back": a phase's scale is the size
        // itself, not times the boss's - these were 1.03 / 1.06 / 1.08: from 3.4 down to human size at 70%, for good)
        { at = 0.70, scale = 2.68, speed = 1.08, gap = 0.85, rate = 1.08, color = "255 230 210", shout = "*its servos whine - faster now*" }
        { at = 0.40, scale = 2.76, speed = 1.15, gap = 0.72, rate = 1.15, color = "255 200 170", glow = "255 120 60", shout = "*WARNING - its core overheats, glowing red*" }
        { at = 0.15, scale = 2.84, speed = 1.3, gap = 0.6, rate = 1.24, color = "255 160 130", glow = "255 60 30", shout = "*CRITICAL - it stomps at everything!*" }
    ]
    reach = { radius = 110.0, damage = 12.0, push = 180.0, color = "255 140 60", fx = "fireball_impact", sound = "impact", name = "rocket" }
    punch   = { range = 330.0, angle = 60.0, damage = 24.0, push = 560.0, at = 0.45 }
    stomp   = { range = 440.0, angle = 150.0, damage = 18.0, push = 680.0, at = 0.5 }
    rockets = { count = [2, 2, 3, 4], lock = 0.9, speed = 235.0, turn = 2.2, life = 5.0, touch = 60.0, explode = 150.0, damage = 26.0, push = 450.0, color = "255 140 60" }   // (2026-12-20: homing)
    laser   = { range = 1500.0, warn = 1.0, width = 70.0, damage = 26.0, push = 300.0, color = "255 40 40" }
    leap    = { windup = 0.8, flight = 1.0, height = 320.0, radius = 320.0, damage = 26.0, push = 700.0 }
    cog     = { speed = 950.0, radius = 60.0, damage = 14.0, push = 280.0, color = "255 170 70", scale = 0.95, at = 0.45 }   // (2026-12-21: behind - a gear at you)
    spiral  = { time = 2.7, every = 0.3, arms = [3, 3, 4, 4], turn = 38.0, speed = 520.0, range = 1150.0, radius = 45.0, damage = 12.0, push = 240.0,
                color = "255 150 50", scale = 0.6 }   // (2026-12-21: behind - it spins on the spot, gears pouring out in turning arms)
    // ULTIMATES (2026-12-21 - the user: "dancing in a pattern ... a board of chess"), taken in turn: the CLOCKWORK WALTZ, then
    // CLOCKWORK; ONE for the pair - they both reach their threshold first (BossDuetWaits), whichever starts it leads it
    ults = [{ name = "Clockwork Waltz", fn = "waltz", hint = "they dance across the hall like chess pieces - get off the lanes before they move!",
              warn = 1.6, tile = 220.0, board = 1300.0, beats = [10, 11, 12, 13], beat = [1.75, 1.65, 1.55, 1.45], tell = [1.0, 0.9, 0.85, 0.8], faster = 0.7, fastMin = 0.5,
              move = 0.5, rook = [2, 4], bishop = [2, 3], knight = 0.4, hunt = 0.65, tockR = 85.0, tickR = 80.0, lane = 80.0, land = 170.0,
              damage = 18.0, push = 420.0, spin = 900.0, tired = 3.0, tockColor = "255 150 50", tickColor = "90 190 255" }]
    // ULTIMATE - CLOCKWORK (2026-12-11 - was Overload's green rings; ONE for the pair - whichever starts it, the other keeps
    // the clock): two clock hands sweep the floor round the middle of the hall - the short HOUR hand is low (jump it), the
    // long MINUTE hand high (duck it)
    ult = { name = "Clockwork", hint = "two clock hands sweep the floor - JUMP the low one, DUCK the high one!",
            warn = 1.8, time = 9.0, length = 2400.0, hourLen = 1.0, cross = 14.0, hourSpin = [45.0, 55.0, 65.0, 75.0], minuteSpin = [110.0, 125.0, 140.0, 160.0],
            lowZ = 18.0, highZ = 62.0, width = 34.0, hitEvery = 0.7, damage = 18.0, push = 300.0, slow = 0.6,
            hourColor = "255 150 50", minuteColor = "90 190 255", tired = 3.0 }
})
DungeonCartoon.BossSoundSets.duet_tock <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                               death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_fire") }

DungeonCartoon.BossTypes.duet_tick <- DungeonCartoon.SecretBossType({
    name = "Tick", short = "TICK"
    intro = "*the small one twirls on one foot - its arm cannon already humming*"
    reward = "fullcharge"   // (Robot Master: the Ultra Turbo Hero Man class - its fall)
    model = "models/dungeon_cartoon_models/npcs/robot_two.mdl"
    skin = 1, scale = 2.4   // (74 tall at 1: ~178 - 2026-12-21 - the user: the pair about the same size, bigger than a human - was 1.55, ~112)
    hpBase = 836.0, hpPerHuman = 437.0   // (2026-12-21: was 480 / 260; later -5%: was 880 / 460)
    radius = 29.0, height = 74.0   // (2026-12-21: at scale 1 - was 45 / 115, already scaled: x1.55 again)
    filmScale = 0.8
    speed = 330.0, keepDist = 420.0
    gap = [0.4, 0.8], breather = [4, 6], breatherTime = 1.0
    attacks = [   // (2026-12-21: the lead's and the one behind's - Tock's comment)
        { id = "tick_kick",   w = 4, min = 0.0,   max = 230.0,  cd = 0.0,  phase = 0, when = "DuetLead" }
        { id = "tick_buster", w = 4, min = 0.0,   max = 1600.0, cd = 0.0,  phase = 0 }
        { id = "tick_jump",   w = 4, min = 150.0, max = 1400.0, cd = 5.0,  phase = 0, any = true, when = "DuetLead" }
        { id = "tick_slide",  w = 3, min = 250.0, max = 1100.0, cd = 7.0,  phase = 0, any = true, when = "DuetLead" }
        { id = "tick_charge", w = 3, min = 200.0, max = 1600.0, cd = 6.0,  phase = 0, any = true, when = "DuetBack" }
        { id = "tick_bones",  w = 3, min = 0.0,   max = 1800.0, cd = 9.0,  phase = 0, crowd = 3, when = "DuetBack" }
        { id = "tick_twirl",  w = 3, min = 0.0,   max = 2000.0, cd = 10.0, phase = 0, when = "DuetBack" }
        { id = "duet_cross",  w = 3, min = 0.0,   max = 2000.0, cd = 12.0, phase = 0, any = true, when = "DuetTogether" }
        { id = "duet_leap",   w = 2, min = 0.0,   max = 2000.0, cd = 16.0, phase = 1, any = true, when = "DuetTogether" }
    ]
    phases = [
        { at = 0.70, scale = 2.47, speed = 1.08, gap = 0.85, rate = 1.1, color = "220 235 255", shout = "*TICK whirs faster - its spring wound tight*" }   // (the size itself - were 1.02 / 1.05 / 1.08: Tock's note)
        { at = 0.40, scale = 2.54, speed = 1.16, gap = 0.72, rate = 1.18, color = "190 215 255", glow = "80 180 255", shout = "*its eyes flare green - FULL WIND!*" }
        { at = 0.15, scale = 2.62, speed = 1.3, gap = 0.58, rate = 1.28, color = "160 200 255", glow = "60 255 200", shout = "*TICK spins wildly - its gears screaming!*" }
    ]
    reach = { radius = 90.0, damage = 11.0, push = 160.0, color = "120 220 255", fx = "frostbolt_impact", sound = "impact", name = "buster shot" }
    buster = { shots = [3, 3, 4, 5], gap = 0.22, speed = 1300.0, radius = 40.0, damage = 10.0, push = 160.0, color = "120 255 220", scale = 0.35 }
    charge = { windup = 0.9, speed = 900.0, radius = 70.0, damage = 22.0, push = 420.0, explode = 170.0, exDamage = 14.0, exPush = 380.0,
               color = "80 255 200", scale = 0.9 }
    jump   = { windup = 0.35, flight = 0.75, height = 380.0, radius = 190.0, damage = 18.0, push = 520.0 }
    slide  = { range = 1000.0, warn = 0.7, time = 0.45, radius = 80.0, damage = 18.0, push = 600.0 }
    kick   = { range = 230.0, angle = 70.0, damage = 14.0, push = 460.0, at = 0.35 }   // (2026-12-21: leading - up close)
    twirl  = { rings = [3, 3, 4, 4], gap = 0.7, shots = 14, hole = 3, speed = 620.0, range = 1100.0, radius = 40.0, damage = 10.0, push = 200.0,
               color = "120 255 220", scale = 0.35 }   // (2026-12-21: behind - it twirls, rings of shots, each with a gap to step through)
    // ULTIMATES (2026-12-21 - the user: "dancing in a pattern ... a board of chess"), taken in turn: the CLOCKWORK WALTZ, then
    // CLOCKWORK; ONE for the pair - they both reach their threshold first (BossDuetWaits), whichever starts it leads it
    ults = [{ name = "Clockwork Waltz", fn = "waltz", hint = "they dance across the hall like chess pieces - get off the lanes before they move!",
              warn = 1.6, tile = 220.0, board = 1300.0, beats = [10, 11, 12, 13], beat = [1.75, 1.65, 1.55, 1.45], tell = [1.0, 0.9, 0.85, 0.8], faster = 0.7, fastMin = 0.5,
              move = 0.5, rook = [2, 4], bishop = [2, 3], knight = 0.4, hunt = 0.65, tockR = 85.0, tickR = 80.0, lane = 80.0, land = 170.0,
              damage = 18.0, push = 420.0, spin = 900.0, tired = 3.0, tockColor = "255 150 50", tickColor = "90 190 255" }]
    bones  = { count = [3, 3, 4, 5], spread = 22.0, speed = 1000.0, range = 950.0, radius = 50.0, damage = 13.0, push = 200.0, color = "230 230 200" }   // (2026-12-20: boomerang gears)
    // ULTIMATE - CLOCKWORK (2026-12-11 - was Wind-Up's green rings; ONE for the pair - whichever starts it, the other keeps
    // the clock): two clock hands sweep the floor round the middle of the hall - the short HOUR hand is low (jump it), the
    // long MINUTE hand high (duck it)
    ult = { name = "Clockwork", hint = "two clock hands sweep the floor - JUMP the low one, DUCK the high one!",
            warn = 1.8, time = 9.0, length = 2400.0, hourLen = 1.0, cross = 14.0, hourSpin = [45.0, 55.0, 65.0, 75.0], minuteSpin = [110.0, 125.0, 140.0, 160.0],
            lowZ = 18.0, highZ = 62.0, width = 34.0, hitEvery = 0.7, damage = 18.0, push = 300.0, slow = 0.6,
            hourColor = "255 150 50", minuteColor = "90 190 255", tired = 3.0 }
})
DungeonCartoon.BossSoundSets.duet_tick <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                                death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_holy") }

foreach (id, m in {
    tock_punch   = { name = "Piston Punch", basic = true }
    tock_stomp   = { name = "Stomp", basic = true }
    tock_rockets = { name = "Homing Rockets", hint = "slow rockets hunt a few of you - outrun them or lead them into a wall!" }
    tock_laser   = { name = "Visor Laser",   hint = "a laser fires down the red line - get off it!" }
    tock_leap    = { name = "Quake Jump",    hint = "it jumps - and the whole hall shakes where it lands!" }
    tick_buster  = { name = "Spring Shot", basic = true }
    tick_charge  = { name = "Charge Shot",   hint = "its cannon charges - a big blast at you, dodge sideways!" }
    tick_jump    = { name = "Robot Jump",    hint = "it jumps onto someone - get out of the ring!" }
    tick_slide   = { name = "Slide",         hint = "it slides down the red line - get off it!" }
    tick_bones   = { name = "Boomerang Gears", hint = "gears fly out and come back - dodge them twice!" }
    tock_cog     = { name = "Cog Throw", basic = true }
    tock_spiral  = { name = "Gear Spiral",   hint = "it spins on the spot - gears pour out in turning arms, walk between them!" }
    tick_kick    = { name = "Spring Kick", basic = true }
    tick_twirl   = { name = "Spring Twirl",  hint = "rings of shots fly out - find the GAP in each one!" }
    duet_cross   = { name = "Crossing Step", hint = "they dash at each other down the red line - get off it!" }
    duet_spin    = { name = "Pirouette",     hint = "both spin across the floor - keep away from them!" }
    duet_leap    = { name = "Mirror Leap",   hint = "they leap together, one onto each of you - get out of the rings!" }
})
    DungeonCartoon.BossMoves[id] <- m

function DungeonCartoon::Boss_tock_punch(s) { DungeonCartoon.SbCone(s, "punch", "swing", s.bt.punch) }
function DungeonCartoon::Boss_tock_stomp(s) { DungeonCartoon.SbArc(s, "stomp", "slam", s.bt.stomp) }
function DungeonCartoon::BossUlt_duet_tock(s) { DungeonCartoon.UltClockwork(s, s.bt.ult) }   // (2026-12-11: one for the pair)
function DungeonCartoon::BossUlt_duet_tick(s) { DungeonCartoon.UltClockwork(s, s.bt.ult) }

// Homing Rockets (Tock - 2026-12-20, the user: not rings): a slow rocket locks on to each of a few humans and chases
// them, turning only so fast - outrun it, juke it, or lead it into a wall. It bursts on touching anyone.
function DungeonCartoon::Boss_tock_rockets(s)
{
    local c = s.bt.rockets
    local who = DungeonCartoon.BossPickSome(s, DungeonCartoon.BossByPhase(c.count, s), 1800.0)
    if (who.len() == 0)
        return
    local from = s.h.GetOrigin() + Vector(0, 0, 170)
    foreach (p in who)
        DungeonCartoon.BossTether(s, from, p.GetOrigin() + Vector(0, 0, 40), "255 60 40", 4.0, c.lock, 0.0)
    DungeonCartoon.BossSound("cast", s.h)
    DungeonCartoon.BossAct(s, "rockets", "cast", c.lock + 0.4, [[c.lock, function(s) {
        foreach (p in who)
            if (p.IsValid() && p.IsAlive())
                DungeonCartoon.RoboHomer(s, c, s.h.GetOrigin() + Vector(0, 0, 170), p)
        DungeonCartoon.BossSound("cast", s.h)
    }]])
}

function DungeonCartoon::RoboHomer(s, c, from, p)
{
    local spr = SpawnEntityFromTable("env_sprite", { origin = from, model = DungeonCartoon.BossCfg.sprite, rendermode = 5, rendercolor = c.color, renderamt = 255, scale = 0.6, spawnflags = 1 })
    // (2026-12-21 - the user: "a lot of smoke during the duet": a fireball puff every 0.15 s per rocket left ~130 smoke
    // clouds a cast - now a glowing streak like the other bosses' missiles, cosmetic, skipped on a busy server)
    local trail = !DungeonCartoon.CosmeticRoom() ? null
        : SpawnEntityFromTable("env_spritetrail", { origin = from, spritename = "sprites/laserbeam.vmt", lifetime = 0.45,
        startwidth = 18.0, endwidth = 2.0, rendermode = 5, rendercolor = c.color, renderamt = 220 })
    if (trail != null)
    {
        DungeonCartoon.CosmeticAdd(trail)
        if (spr != null)
            trail.AcceptInput("SetParent", "!activator", spr, null)
    }
    local o = p.GetOrigin()
    DungeonCartoon.RunOverTime(from, c.life + 0.5, { bs = s, p = p, spr = spr, trail = trail, pos = from, yaw = atan2(o.y - from.y, o.x - from.x), last = Time(), fxAt = 0.0 }, function(v) {
        local now = Time()
        local dt = now - v.last
        v.last = now
        local boom = v.bs.dead || now - v.started >= c.life
        if (!boom && v.p.IsValid() && v.p.IsAlive())
        {
            local tg = v.p.GetOrigin() + Vector(0, 0, 40)
            local want = atan2(tg.y - v.pos.y, tg.x - v.pos.x)
            local da = want - v.yaw
            while (da > 3.1416) da -= 6.2832
            while (da < -3.1416) da += 6.2832
            local mx = c.turn * dt
            v.yaw += (da > mx) ? mx : ((da < -mx) ? -mx : da)
            local step = c.speed * dt
            local kz = (dt * 3.0 > 1.0) ? 1.0 : dt * 3.0
            local np = Vector(v.pos.x + cos(v.yaw) * step, v.pos.y + sin(v.yaw) * step, v.pos.z + (tg.z - v.pos.z) * kz)
            if (DC_TraceLine(v.pos, np, v.bs.h.IsValid() ? v.bs.h : null) < 1.0)
                boom = true   // (into a wall)
            else
                v.pos = np
            if (!boom)
                foreach (h in DungeonCartoon.BossHumans(v.pos, c.touch))
                    if (fabs(h.GetOrigin().z + 36.0 - v.pos.z) < 80.0)
                        boom = true
        }
        if (v.spr != null && v.spr.IsValid())
            v.spr.SetAbsOrigin(v.pos)
        if (!boom)
            return true
        if (v.trail != null && v.trail.IsValid())
            v.trail.Kill()
        if (v.spr != null && v.spr.IsValid())
            v.spr.Kill()
        if (!v.bs.dead)
        {
            DungeonCartoon.Fx(v.pos, "fireball_impact", 1.2)
            DungeonCartoon.BossSound("impact", null, v.pos)
            DungeonCartoon.BossHitRadius(v.bs, v.pos - Vector(0, 0, 40), c.explode, c.damage, c.push)
        }
        return false
    })
}

// Boomerang Gears (Tick - 2026-12-20, the user: not rings): a fan of gears thrown at its target - out, and back to it.
function DungeonCartoon::Boss_tick_bones(s)
{
    local c = s.bt.bones
    local n = DungeonCartoon.BossByPhase(c.count, s)
    DungeonCartoon.BossAct(s, "bones", "cast", 0.9, [[0.35, function(s) {
        local from = s.h.GetOrigin() + Vector(0, 0, 60)
        local aim = (s.target != null && s.target.IsValid()) ? s.target.GetOrigin() - from : DungeonCartoon.BossFwd(s)
        local a0 = atan2(aim.y, aim.x)
        for (local k = 0; k < n; k++)
        {
            local a = a0 + (k - (n - 1) * 0.5) * c.spread * 0.01745329
            local to = DungeonCartoon.BossReach(s, from, Vector(cos(a), sin(a), 0), c.range)
            DungeonCartoon.BossMissile(s, { from = from, to = to, speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage, push = c.push,
                explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = 0.6, back = true })
        }
        DungeonCartoon.BossSound("swing", s.h)
    }]])
}

// Visor Laser: a red line toward its target, then the beam - everyone on it hurt
function DungeonCartoon::Boss_tock_laser(s)
{
    local c = s.bt.laser
    local t = s.target
    if (t == null || !t.IsValid())
        return
    local L = DungeonCartoon.SbLine(s, t.GetOrigin(), c.range, c.warn)
    DungeonCartoon.BossAct(s, "laser", "shoot", c.warn + 0.6, [
        [c.warn, function(s) {
            DungeonCartoon.BossTether(s, L[0] + Vector(0, 0, 200), L[1] + Vector(0, 0, 40), c.color, 24.0, 0.5, 1.0)
            DungeonCartoon.BossSound("cast", s.h)
            foreach (p in DungeonCartoon.BossNearSegment(L[0], L[1], c.width))
            {
                DungeonCartoon.Fx(p.GetOrigin() + Vector(0, 0, 40), "fireball_impact", 0.6)
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, L[0])
            }
        }],
    ])
}

function DungeonCartoon::Boss_tock_leap(s)
{
    local t = s.target
    if (t == null || !t.IsValid())
        return
    DungeonCartoon.BossLeapTo(s, "leap", t.GetOrigin(), s.bt.leap)
}

function DungeonCartoon::Boss_tick_jump(s)
{
    local t = s.target
    if (t == null || !t.IsValid())
        return
    DungeonCartoon.BossLeapTo(s, "jump", t.GetOrigin(), s.bt.jump)
}

// Spring Shot: a few quick shots from its arm cannon at its target
function DungeonCartoon::Boss_tick_buster(s)
{
    local c = s.bt.buster
    local n = DungeonCartoon.BossByPhase(c.shots, s)
    local ev = []
    local shot = function(k) {
        return function(s) {
            local t = s.target
            if (t == null || !t.IsValid() || !t.IsAlive())
                return
            local from = s.h.GetOrigin() + Vector(0, 0, 70) + DungeonCartoon.BossFwd(s) * 30.0
            local dir = t.GetOrigin() + Vector(0, 0, 40) - from
            dir.Norm()
            local to = DungeonCartoon.BossReach(s, from, dir, 1600.0)
            DungeonCartoon.BossFaceNow(s, t.GetOrigin() - s.h.GetOrigin())
            DungeonCartoon.BossMissile(s, { from = from, to = to, speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage, push = c.push,
                                            explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = c.scale })
            DungeonCartoon.BossSound("cast", s.h)
        }
    }
    for (local k = 0; k < n; k++)
        ev.append([0.2 + k * c.gap, shot(k)])
    DungeonCartoon.BossAct(s, "buster", "shoot", 0.2 + n * c.gap + 0.3, ev)
}

// Charge Shot: it charges up (a glow), then one big slow shot that bursts
function DungeonCartoon::Boss_tick_charge(s)
{
    local c = s.bt.charge
    DungeonCartoon.BossTell(s, c.windup)
    DungeonCartoon.BossAct(s, "charge", "aim", c.windup + 0.6, [
        [c.windup, function(s) {
            local t = s.target
            if (t == null || !t.IsValid() || !t.IsAlive())
                return
            local from = s.h.GetOrigin() + Vector(0, 0, 70) + DungeonCartoon.BossFwd(s) * 30.0
            local dir = t.GetOrigin() + Vector(0, 0, 30) - from
            dir.Norm()
            local to = DungeonCartoon.BossReach(s, from, dir, 1600.0)
            DungeonCartoon.BossAnim(s, "shoot", true)
            DungeonCartoon.BossMissile(s, { from = from, to = to, speed = c.speed, arc = 0.0, radius = c.radius, damage = c.damage, push = c.push,
                                            explode = c.explode, exDamage = c.exDamage, exPush = c.exPush, color = c.color, scale = c.scale })
            DungeonCartoon.BossSound("roar", s.h)
        }],
    ])
}

// Slide: down the red line, quick - whoever's on it is hit and thrown
function DungeonCartoon::Boss_tick_slide(s)
{
    local c = s.bt.slide
    local t = s.target
    if (t == null || !t.IsValid())
        return
    local L = DungeonCartoon.SbLine(s, t.GetOrigin(), c.range, c.warn)
    local hit = {}
    DungeonCartoon.BossAct(s, "slide", "dodge_r", c.warn + c.time + 0.3, [], function(s, tt, dt) {
        if (tt < c.warn || tt > c.warn + c.time)
            return
        local k = (tt - c.warn) / c.time
        local p = L[0] + (L[1] - L[0]) * k
        s.h.SetAbsOrigin(DungeonCartoon.BossGround(p.x, p.y, p.z + 20.0))
        foreach (h in DungeonCartoon.BossHumans(s.h.GetOrigin(), c.radius))
            if (!(h in hit))
            {
                hit[h] <- true
                DungeonCartoon.BossHurt(s, h, c.damage, c.push, s.h.GetOrigin())
            }
    })
}


// ---------------------------------------------------------------- the duet: two at once
DungeonCartoon.DuetCfg <- {
    apart     = 230.0    // they rise this far either side of the lair's boss spot
    together  = 9.0      // a duet move: neither starts another for this long
    // (2026-12-21 - the user: "when 1 of the robots dies make the other robot slower so it fits the sad music") the survivor
    // GRIEVES, it doesn't rage: slower steps and swings, longer pauses - but each blow lands heavier (was speed 1.25, gap 0.65,
    // rate 1.15, dmg 1.35)
    rage      = { heal = 0.2, dmg = 1.45, speed = 0.8, gap = 1.15, rate = 0.75, scale = 1.12, color = "170 180 230", glow = "110 140 255",
                  steal = { duet_tock = ["tick_bones", "duet_tick", "bones"], duet_tick = ["tock_rockets", "duet_tock", "rockets"] } }   // (the survivor takes its partner's volley: [its move, whose, its settings])
    cross     = { warn = 1.0, time = 0.55, over = 260.0, radius = 85.0, damage = 20.0, push = 560.0 }
    spin      = { time = 2.6, turn = 900.0, radius = 160.0, every = 0.45, damage = 10.0, push = 420.0, drift = 1.0, reach = 900.0 }   // (drift: of the way to a human, up to reach)
    leap      = { windup = 0.6, flight = 0.9, height = 360.0, radius = 230.0, damage = 22.0, push = 600.0 }
}

// The partner up beside it (the road's rise, !dc boss duet): the two either side of `floor`, across the way they face - its
// film (Tock's) centred between them; the partner hidden and held till the film shows it (DuetFilmReveal)
function DungeonCartoon::DuetAddPartner(s, kind, floor, yaw)
{
    local yr = (yaw - 90.0) * 0.0174533
    local side = Vector(cos(yr), sin(yr), 0.0) * DungeonCartoon.DuetCfg.apart
    s.h.SetAbsOrigin(floor + side)
    s.home <- floor + side
    local h2 = DungeonCartoon.StartBoss(kind, floor - side, yaw)
    if (h2 == null)
        return null
    local s2 = h2.GetScriptScope()
    s.duo <- s2
    DungeonCartoon.DuetLeadKind <- "duet_tock"   // (2026-12-21: Tock leads first - DuetRole)
    DungeonCartoon.DuetSwapAt <- Time() + 30.0
    s2.duo <- s
    local cs = DungeonCartoon.CutsceneState
    if (DungeonCartoon.CutsceneOn && cs != null && cs.boss == s)
    {
        DungeonCartoon.CutsceneHoldBoss(s2, cs.end)
        h2.DisableDraw()
        DungeonCartoon.BossSetScale(s2, 0.15, 0.0)
    }
    return s2
}

// (its film's "rise" shot - cutscene.nut films.duet_tock, a "call") the partner appears with it
function DungeonCartoon::DuetFilmReveal(cs, ev)
{
    local s2 = DungeonCartoon.DuetPartner(cs.boss)
    if (s2 == null)
        return
    s2.h.EnableDraw()
    DungeonCartoon.BossSetScale(s2, 0.15, 0.0)
    DungeonCartoon.BossSetScale(s2, s2.baseScale, ev[3])
    DungeonCartoon.BossAnim(s2, s2.bt.hit)
    local p = s2.h.GetOrigin()
    DungeonCartoon.Fx(p + Vector(0, 0, 8), "shockwave", 2.0)
    DungeonCartoon.Fx(p + Vector(0, 0, 8), "fireball_impact", 1.2)
    local p1 = cs.boss.h.GetOrigin()
    DungeonCartoon.Fx(p1 + Vector(0, 0, 8), "shockwave", 2.0)
    DungeonCartoon.Fx(p1 + Vector(0, 0, 8), "fireball_impact", 1.2)
}

// (the title shot - a "call") both roar together
function DungeonCartoon::DuetFilmRoar(cs, ev)
{
    local s2 = DungeonCartoon.DuetPartner(cs.boss)
    if (s2 != null)
    {
        DungeonCartoon.BossAnim(s2, "roar", true)
        DungeonCartoon.BossSound("roar", s2.h)
    }
}

// Its partner, if it's still dancing (null: alone)
function DungeonCartoon::DuetPartner(s)
{
    if (!("duo" in s) || s.duo == null || s.duo.dead || !s.duo.h.IsValid())
        return null
    return s.duo
}

// (an attack's "when") both up, the partner free to join in, no duet just now
function DungeonCartoon::BossWhen_DuetTogether(s)
{
    local o = DungeonCartoon.DuetPartner(s)
    local now = Time()
    if (o == null || o.state == "phase" || o.state == "intro" || now < o.invulnUntil)
        return false
    return !("duetUntil" in s) || now >= s.duetUntil
}

// a duet move starts: the partner drops what it's doing to join in
function DungeonCartoon::DuetJoin(s)
{
    local o = DungeonCartoon.DuetPartner(s)
    if (o == null)
        return null
    local until = Time() + DungeonCartoon.DuetCfg.together
    s.duetUntil <- until
    o.duetUntil <- until
    DungeonCartoon.BossCancelAct(o)
    return o
}

// one dash down a line (warned), whoever it passes hit once
function DungeonCartoon::DuetDash(s, L, c, name)
{
    local hit = {}
    DungeonCartoon.BossAct(s, name, "dodge_r", c.warn + c.time + 0.3, [], function(s, tt, dt) {
        if (tt < c.warn || tt > c.warn + c.time)
            return
        local k = (tt - c.warn) / c.time
        local p = L[0] + (L[1] - L[0]) * k
        s.h.SetAbsOrigin(DungeonCartoon.BossGround(p.x, p.y, p.z + 20.0))
        foreach (h in DungeonCartoon.BossHumans(s.h.GetOrigin(), c.radius))
            if (!(h in hit))
            {
                hit[h] <- true
                DungeonCartoon.BossHurt(s, h, c.damage, c.push, s.h.GetOrigin())
            }
    })
}

// CROSSING STEP: they dash at each other and through - each ends where the other began
function DungeonCartoon::DuetCrossFrom(s, o, c)
{
    local a = s.h.GetOrigin(), b = o.h.GetOrigin()
    local dir = b - a
    dir.z = 0.0
    local len = dir.Norm()
    return DungeonCartoon.SbLine(s, a + dir * (len + c.over), len + c.over, c.warn)
}
function DungeonCartoon::Boss_duet_cross(s)
{
    local c = DungeonCartoon.DuetCfg.cross
    local o = DungeonCartoon.DuetJoin(s)
    if (o == null)
        return
    local L1 = DungeonCartoon.DuetCrossFrom(s, o, c), L2 = DungeonCartoon.DuetCrossFrom(o, s, c)
    DungeonCartoon.DuetDash(s, L1, c, "cross")
    DungeonCartoon.DuetDash(o, L2, c, "cross")
    DungeonCartoon.BossSound("swing", s.h)
}

// PIROUETTE: both spin across the floor, each towards a human (two of them - or both at the one)
function DungeonCartoon::DuetSpinAt(s, to, c)
{
    local from = s.h.GetOrigin()
    local next = {}
    DungeonCartoon.BossAct(s, "spin", "dodge_l", c.time + 0.3, [], function(s, tt, dt) {
        if (tt > c.time)
            return
        local k = (tt / c.time) * c.drift
        local p = from + (to - from) * k
        s.h.SetAbsOrigin(DungeonCartoon.BossGround(p.x, p.y, p.z + 20.0))
        s.h.SetAbsAngles(QAngle(0, (s.h.GetAngles().y + c.turn * dt) % 360.0, 0))
        local now = Time()
        foreach (h in DungeonCartoon.BossHumans(s.h.GetOrigin(), c.radius))
            if (!(h in next) || now >= next[h])
            {
                next[h] <- now + c.every
                DungeonCartoon.BossHurt(s, h, c.damage, c.push, s.h.GetOrigin())
            }
    })
}
function DungeonCartoon::Boss_duet_spin(s)
{
    local c = DungeonCartoon.DuetCfg.spin
    local o = DungeonCartoon.DuetJoin(s)
    if (o == null)
        return
    local who = DungeonCartoon.BossEveryone(s, 2000.0, 2)
    local to = function(b, p) {
        local f = b.h.GetOrigin()
        if (p == null)
            return f
        local v = p.GetOrigin() - f
        v.z = 0.0
        local l = v.Norm()
        return f + v * ((l < c.reach) ? l : c.reach)
    }
    DungeonCartoon.DuetSpinAt(s, to(s, (who.len() > 0) ? who[0] : null), c)
    DungeonCartoon.DuetSpinAt(o, to(o, (who.len() > 0) ? who[who.len() - 1] : null), c)
    DungeonCartoon.BossSound("swing", s.h)
}

// MIRROR LEAP: both leap at once - one onto each of two humans (or both onto the one)
function DungeonCartoon::Boss_duet_leap(s)
{
    local c = DungeonCartoon.DuetCfg.leap
    local o = DungeonCartoon.DuetJoin(s)
    if (o == null)
        return
    local who = DungeonCartoon.BossEveryone(s, 2000.0, 2)
    if (who.len() == 0)
        return
    DungeonCartoon.BossLeapTo(s, "leap", who[0].GetOrigin(), c)
    DungeonCartoon.BossLeapTo(o, "leap", who[who.len() - 1].GetOrigin(), c)
}

// The first of them is down: the other GRIEVES - heals some, hits harder but slower, steals its partner's volley; the music turns.
function DungeonCartoon::DuetRage(s)
{
    local r = DungeonCartoon.DuetCfg.rage
    local bt = clone s.bt
    bt.dmgScale <- (("dmgScale" in s.bt) ? s.bt.dmgScale : 1.0) * r.dmg
    bt.speed = s.bt.speed * r.speed
    bt.gap = [s.bt.gap[0] * r.gap, s.bt.gap[1] * r.gap]
    local ph = []
    foreach (p in s.bt.phases)
    {
        local q = clone p
        q.rate = p.rate * r.rate
        q.gap = p.gap * r.gap
        q.scale = p.scale * r.scale
        ph.append(q)
    }
    bt.phases = ph
    local at = []
    foreach (a in s.bt.attacks)
        if (!("when" in a) || a.when != "DuetTogether")
            at.append(a)
    if (s.kind in r.steal)
    {
        local st = r.steal[s.kind]
        at.append({ id = st[0], w = 4, min = 0.0, max = 1800.0, cd = 8.0, phase = 0, crowd = 2 })
        bt[st[2]] <- DungeonCartoon.BossTypes[st[1]][st[2]]
    }
    bt.attacks = at
    s.bt = bt
    s.raged <- true   // (the name kept - the tests and the music read it; it grieves now)
    s.speed = s.speed * r.speed
    s.gapMul = s.gapMul * r.gap
    s.rate = s.rate * r.rate
    s.h.AcceptInput("SetPlaybackRate", s.rate.tostring(), null, null)
    s.hp = (s.hp + s.maxhp * r.heal < s.maxhp) ? s.hp + s.maxhp * r.heal : s.maxhp
    s.baseScale = s.baseScale * r.scale
    DungeonCartoon.BossSetScale(s, s.baseScale, 0.6)
    s.h.AcceptInput("Color", r.color, null, null)
    DungeonCartoon.GlowOn(s.h, DungeonCartoon.BossCfg.sprite, r.glow, 1.6 * s.baseScale, 9999.0)
    local pos = s.h.GetOrigin()
    DungeonCartoon.BossSound("roar", s.h)
    DungeonCartoon.BossShake(pos, 12.0, 1500.0, 1.5)
    DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave", 2.5)
    DungeonCartoon.ScreenText(null, 3, s.bt.short + " GRIEVES...", "150 170 255", -1, DungeonCartoon.GuideCfg.calloutY, 3.0, 0.1, 0.8)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0799AAFF" + s.bt.short + " \x07FFFFFFis alone - slow with grief, but every blow lands heavier \x07AAAAAA(slower, harder hits - and its partner's volley)")
    DungeonCartoon.MusicWant = DungeonCartoon.MusicCfg.bosses.duet_rage
    DungeonCartoon.MusicSyncAll()
}

// (2026-12-21 - the user: "every time you go to a new phase, the music speeds up ... slow pace, normal pace, then increased
// pace, and then one of them dies and it has like a slow segment, like kind of sad") a robot's phase: the waltz's next take
// (MusicCfg.bosses duet_p2 at its first, duet_p3 from its second) - only ever up, and never once the lament has begun
function DungeonCartoon::DuetMusicPhase(s)
{
    if (s.kind != "duet_tock" && s.kind != "duet_tick")
        return
    local mb = DungeonCartoon.MusicCfg.bosses
    local order = [mb.duet_tock, mb.duet_p2, mb.duet_p3]
    local now = order.find(DungeonCartoon.MusicWant)
    if (now == null)
        return   // (the lament - or not the duet's music at all)
    local want = (s.phase >= 2) ? 2 : (s.phase >= 1) ? 1 : 0
    if (want <= now)
        return
    DungeonCartoon.MusicWant = order[want]
    DungeonCartoon.MusicSyncAll()
}

// One of them has fallen (SecretBossDown): its class for every human near, at once - and the other rages.
// true: the other still stands (the fight goes on)
function DungeonCartoon::DuetDown(s, road = true)
{
    if (("reward" in s.bt) && s.h.IsValid())
        foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
            if (p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
                DungeonCartoon.AchUnlock(p, s.bt.reward)
    local o = DungeonCartoon.DuetPartner(s)
    if (o == null)
        return false
    s.duo = null
    o.duo = null
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + s.bt.short + " FALLS! \x07FFFFFF" + o.bt.short + " is still standing...")
    DungeonCartoon.DuetRage(o)
    if (road)
        DungeonCartoon.SecretBoss.boss = o   // (the one left: its timeout, its fall)
    return true
}


// =================================================================== (2026-12-21) the Duet, reworked
// - the user: "I only want one boss to chase at the same time. I want another boss to do something else ... in the background"
//   ROLES: one LEADS (chases, fights up close), the other keeps BACK (away from the fight, circling, throwing gears); they swap
//   every DuetCfg.roles.swap seconds and after each ultimate. Tock leads first.
// - "they can only do their ultimate if both of them hit the percentage needed ... that guy cannot take damage anymore until the
//   other guy reaches that moment": BossDuetWaits - one at its threshold can't be hurt till its partner's at its own.
// - the ultimate: the CLOCKWORK WALTZ (UltWaltz) - they dance over the hall as chess pieces.
DungeonCartoon.DuetCfg.roles <- { swap = [14.0, 20.0], backDist = 650.0, band = 180.0, tickLead = 190.0, backSpeed = 0.85 }

// "lead", "back" or "solo" (no partner: everything's its own)
function DungeonCartoon::DuetRole(s)
{
    local o = DungeonCartoon.DuetPartner(s)
    if (o == null)
        return "solo"
    local now = Time()
    if (!("DuetLeadKind" in DungeonCartoon) || (DungeonCartoon.DuetLeadKind != s.kind && DungeonCartoon.DuetLeadKind != o.kind))
    {
        DungeonCartoon.DuetLeadKind <- "duet_tock"
        DungeonCartoon.DuetSwapAt <- now + RandomFloat(DungeonCartoon.DuetCfg.roles.swap[0], DungeonCartoon.DuetCfg.roles.swap[1])
    }
    if (now >= DungeonCartoon.DuetSwapAt && s.state == "fight" && o.state == "fight")
    {
        local r = DungeonCartoon.DuetCfg.roles
        DungeonCartoon.DuetSwapAt <- now + RandomFloat(r.swap[0], r.swap[1])
        local lead = (DungeonCartoon.DuetLeadKind == s.kind) ? o : s
        local back = (lead == s) ? o : s
        DungeonCartoon.DuetLeadKind <- lead.kind
        lead.target = DungeonCartoon.BossPickTarget(lead)
        DungeonCartoon.BossSound("roar", lead.h)
        foreach (p in DungeonCartoon.BossHumans(lead.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
            DungeonCartoon.CenterMsg(p, lead.bt.short + " TAKES THE LEAD - " + back.bt.short + " falls back to throw gears", 2.5)
    }
    return (DungeonCartoon.DuetLeadKind == s.kind) ? "lead" : "back"
}
function DungeonCartoon::BossWhen_DuetLead(s) { return DungeonCartoon.DuetRole(s) != "back" }
function DungeonCartoon::BossWhen_DuetBack(s) { return DungeonCartoon.DuetRole(s) != "lead" }

// Its walking for its role (BossThink): true - done here. The one behind keeps DuetCfg.roles.backDist from its target, circling;
// Tick leading closes right in (its own keepDist is a shooter's); Tock leading, and either alone: as any boss.
function DungeonCartoon::DuetMove(s, pos, tp, dist, dt, now)
{
    local role = DungeonCartoon.DuetRole(s)
    local r = DungeonCartoon.DuetCfg.roles
    if (role == "solo" || (role == "lead" && s.kind != "duet_tick"))
        return false
    if (role == "lead")
    {
        if (dist > r.tickLead)
            DungeonCartoon.BossWalk(s, s.target, null, s.speed, dt, now)
        else
        {
            DungeonCartoon.BossFace(s, Vector(tp.x - pos.x, tp.y - pos.y, 0), dt, 360.0)
            DungeonCartoon.BossAnim(s, s.bt.ready)
        }
        return true
    }
    local away = Vector(pos.x - tp.x, pos.y - tp.y, 0.0)
    if (away.Norm() < 1.0)
        away = DungeonCartoon.BossFwd(s) * -1.0
    if (dist > r.backDist + r.band)
    {
        DungeonCartoon.BossWalk(s, s.target, null, s.speed, dt, now)
        return true
    }
    if (!("orbit" in s))
        s.orbit <- (RandomInt(0, 1) == 0) ? 1.0 : -1.0
    local step = (dist < r.backDist - r.band) ? away * 240.0 : Vector(-away.y, away.x, 0.0) * (200.0 * s.orbit) + away * ((r.backDist - dist) * 0.5)
    local eye = pos + Vector(0, 0, 40)
    if (DC_TraceLine(eye, eye + step, s.h) < 0.9)
    {
        s.orbit = -s.orbit   // (a wall: round the other way)
        step = Vector(-away.y, away.x, 0.0) * (200.0 * s.orbit)
    }
    DungeonCartoon.BossWalk(s, null, pos + step, s.speed * r.backSpeed, dt, now)
    return true
}

// The one behind, too close to the fight: it gets back first, then throws (BossThink - no attack while this is true)
function DungeonCartoon::DuetRetreating(s, dist)
{
    local r = DungeonCartoon.DuetCfg.roles
    return dist < r.backDist - r.band - 120.0 && DungeonCartoon.DuetRole(s) == "back"
}

// At its threshold and waiting for its partner (it can't be hurt, it doesn't change phase). `say`: the first time, tell everyone.
function DungeonCartoon::BossDuetWaits(s, say = false)
{
    local o = DungeonCartoon.DuetPartner(s)
    if (o == null || s.phase >= s.bt.phases.len() || s.hp > s.maxhp * s.bt.phases[s.phase].at + 0.5)
        return false
    if (o.phase > s.phase || (o.phase == s.phase && o.phase < o.bt.phases.len() && o.hp <= o.maxhp * o.bt.phases[o.phase].at + 0.5))
        return false
    if (say && (!("duetSaid" in s) || s.duetSaid != s.phase))
    {
        s.duetSaid <- s.phase
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFBE6E" + s.bt.short + " \x07FFFFFFis wound up to its limit and can't be hurt - bring \x07FFBE6E" + o.bt.short
            + " \x07FFFFFFdown to " + (o.bt.phases[o.phase].at * 100.0 + 0.5).tointeger() + "% too!")
        DungeonCartoon.Fx(s.h.GetOrigin() + Vector(0, 0, 60), "gnoll_spell", 1.4)
    }
    return true
}
function DungeonCartoon::DuetWaitWhy(s)
{
    local o = DungeonCartoon.DuetPartner(s)
    return "It's wound up and waiting - hit " + ((o != null) ? o.bt.short : "its partner") + " until it's as low!"
}
function DungeonCartoon::DuetWaitTag(s, compact)
{
    local o = DungeonCartoon.DuetPartner(s)
    local who = (o != null) ? o.bt.short : "ITS PARTNER"
    return compact ? "WAITING - HIT " + who : "WOUND UP - WAITING FOR " + who + " (hit " + who + ")"
}

// ------------------------------------------------------------ the one behind's moves, and Tick's up close
// Cog Throw (Tock, basic): one big gear at its target
function DungeonCartoon::Boss_tock_cog(s)
{
    local c = s.bt.cog
    DungeonCartoon.BossAct(s, "cog", "swing", 0.95, [[c.at, function(s) {
        local t = s.target
        if (t == null || !t.IsValid() || !t.IsAlive())
            return
        local from = s.h.GetOrigin() + Vector(0, 0, 150)
        local dir = t.GetOrigin() + Vector(0, 0, 40) - from
        dir.Norm()
        DungeonCartoon.BossFaceNow(s, t.GetOrigin() - s.h.GetOrigin())
        DungeonCartoon.BossMissile(s, { from = from, to = DungeonCartoon.BossReach(s, from, dir, 1800.0), speed = c.speed, arc = 0.0, radius = c.radius,
            damage = c.damage, push = c.push, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = c.scale })
        DungeonCartoon.BossSound("swing", s.h)
    }]])
}

// Gear Spiral (Tock, behind): it plants itself and spins, gears pouring out in arms that turn as it spins - walk between them
function DungeonCartoon::Boss_tock_spiral(s)
{
    local c = s.bt.spiral
    local arms = DungeonCartoon.BossByPhase(c.arms, s)
    local st = { at = 0.0, a = RandomFloat(0.0, 360.0) }
    DungeonCartoon.BossSound("cast", s.h)
    DungeonCartoon.BossAct(s, "spiral", "dodge_l", c.time + 0.3, [], function(s, t, dt) {
        s.h.SetAbsAngles(QAngle(0, (s.h.GetAngles().y + 540.0 * dt) % 360.0, 0))
        if (t > c.time || t < st.at)
            return
        st.at = t + c.every
        st.a += c.turn
        // (2026-12-21 - the user: "Gear spiral is too high so it does not do anything": at 110 up the gears flew over
        // everyone's heads - a missile hits within 64 + its radius of a player's middle, 36 up) at chest height now
        local from = s.h.GetOrigin() + Vector(0, 0, 48)
        for (local k = 0; k < arms; k++)
        {
            local a = (st.a + k * 360.0 / arms) * 0.01745329
            local dir = Vector(cos(a), sin(a), 0.0)
            DungeonCartoon.BossMissile(s, { from = from, to = DungeonCartoon.BossReach(s, from, dir, c.range), speed = c.speed, arc = 0.0, radius = c.radius,
                damage = c.damage, push = c.push, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = c.scale })
        }
        DungeonCartoon.BossSound("swing", s.h)
    })
}

// Spring Kick (Tick, basic - leading)
function DungeonCartoon::Boss_tick_kick(s) { DungeonCartoon.SbCone(s, "kick", "kick", s.bt.kick) }

// Spring Twirl (Tick, behind): it twirls; rings of shots fly out, each with a gap (somewhere new) to step through
function DungeonCartoon::Boss_tick_twirl(s)
{
    local c = s.bt.twirl
    local n = DungeonCartoon.BossByPhase(c.rings, s)
    local ev = []
    for (local k = 0; k < n; k++)
        ev.append([0.4 + k * c.gap, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 60)
            local hole = RandomInt(0, c.shots - 1)
            for (local i = 0; i < c.shots; i++)
            {
                if ((i - hole + c.shots) % c.shots < c.hole)
                    continue
                local a = (i * 360.0 / c.shots) * 0.01745329
                local dir = Vector(cos(a), sin(a), 0.0)
                DungeonCartoon.BossMissile(s, { from = from, to = DungeonCartoon.BossReach(s, from, dir, c.range), speed = c.speed, arc = 0.0, radius = c.radius,
                    damage = c.damage, push = c.push, explode = 0.0, exDamage = 0.0, exPush = 0.0, color = c.color, scale = c.scale })
            }
            DungeonCartoon.BossSound("cast", s.h)
        }])
    DungeonCartoon.BossAct(s, "twirl", "dodge_r", 0.4 + n * c.gap + 0.3, ev, function(s, t, dt) {
        s.h.SetAbsAngles(QAngle(0, (s.h.GetAngles().y + 720.0 * dt) % 360.0, 0))
    })
}

// ------------------------------------------------------------ THE CLOCKWORK WALTZ (their ultimate - both)
// The hall's a chessboard round the middle between them (tiles u.tile wide, out to u.board). Every beat each picks its move and
// its lane lights up on the floor in its colour: TOCK goes like a ROOK (straight, 2-4 squares - a wide lane, it stamps where it
// stops), TICK like a BISHOP (diagonal) or now and then a KNIGHT (an L - it leaps over, and lands hard). Then they whirl down
// their lanes, spinning; whoever's on a lane is hit. Most moves go where people are (u.hunt), the rest anywhere.
function DungeonCartoon::BossUlt_duet_tock_waltz(s) { DungeonCartoon.UltWaltz(s, s.ultNow) }
function DungeonCartoon::BossUlt_duet_tick_waltz(s) { DungeonCartoon.UltWaltz(s, s.ultNow) }

function DungeonCartoon::UltWaltz(s, u)
{
    local now = Time()
    local beats = DungeonCartoon.BossByPhase(u.beats, s), B = DungeonCartoon.BossByPhase(u.beat, s), T = DungeonCartoon.BossByPhase(u.tell, s)
    // (2026-12-21) the lower their health (the two's together), the faster they dance: x(1 - faster x what's gone), down to fastMin
    local hf = s.hp / s.maxhp, o0 = DungeonCartoon.DuetPartner(s)
    if (o0 != null && !o0.dead)
        hf = (s.hp + o0.hp) / (s.maxhp + o0.maxhp)
    local tempo = 1.0 - u.faster * (1.0 - hf)
    if (tempo < u.fastMin) tempo = u.fastMin
    if (tempo > 1.0) tempo = 1.0
    B *= tempo
    T *= tempo
    local mv = u.move * tempo
    local total = u.warn + beats * B + 0.4
    if (tempo < 0.85 && DungeonCartoon.DuetUltBusy() <= now)
        foreach (p in DungeonCartoon.BossHumans(s.h.GetOrigin(), DungeonCartoon.BossCfg.hudRange))
            DungeonCartoon.CenterMsg(p, "THE WALTZ QUICKENS - their gears are slipping!", 2.0)
    // the partner's dance is on already: this one is in it - holds till it's over
    local busy = DungeonCartoon.DuetUltBusy()
    if (busy > now)
    {
        DungeonCartoon.BossAct(s, "ult", "cast", busy - now + 0.1, [], null, function(s) { DungeonCartoon.UltDone(s, u) })
        return
    }
    DungeonCartoon.WaltzUntil <- now + total
    local o = DungeonCartoon.DuetPartner(s)
    local home = ("home" in s) ? s.home : s.h.GetOrigin()
    local c = home
    if (o != null)
    {
        local oh = ("home" in o) ? o.home : o.h.GetOrigin()
        c = Vector((home.x + oh.x) * 0.5, (home.y + oh.y) * 0.5, home.z)
        // it dances too, whatever it was doing (its phase change cut short - its own ultimate finds this one on, and keeps it)
        if (o.act == null || o.act.name != "ult")
        {
            if (o.act != null)
                DungeonCartoon.BossCancelAct(o)
            o.goHome = null
            o.state = "ult"
            o.ultNow <- u
            DungeonCartoon.BossAct(o, "ult", "cast", total + 0.1, [], null, function(o) { DungeonCartoon.UltDone(o, u) })
        }
        o.ultTag <- "INVULNERABLE"
        o.invulnUntil = now + total + 0.3
    }
    // on the board: each to its nearest square
    local dancers = []
    foreach (b in [s, o])
    {
        if (b == null)
            continue
        local p = b.h.GetOrigin()
        local i = ((p.x - c.x) / u.tile + ((p.x >= c.x) ? 0.5 : -0.5)).tointeger(), j = ((p.y - c.y) / u.tile + ((p.y >= c.y) ? 0.5 : -0.5)).tointeger()
        local tock = b.kind == "duet_tock"
        local d = { b = b, i = i, j = j, ni = i, nj = j, tock = tock, from = null, to = null, mid = null, leap = false, hit = {}, landed = true,
                    r = tock ? u.tockR : u.tickR, color = tock ? u.tockColor : u.tickColor }
        local at = DungeonCartoon.WaltzAt(c, u, i, j)
        if (DC_TraceLine(c + Vector(0, 0, 40), at + Vector(0, 0, 40), b.h) < 0.98)
        {
            d.i = 0; d.j = (dancers.len() == 0) ? -1 : 1
            at = DungeonCartoon.WaltzAt(c, u, d.i, d.j)
        }
        DungeonCartoon.Fx(p + Vector(0, 0, 8), "dc_dust_burst", 1.0)
        b.h.SetAbsOrigin(at)
        DungeonCartoon.Fx(at + Vector(0, 0, 8), "dc_dust_burst", 1.0)
        dancers.append(d)
    }
    DungeonCartoon.BossHazardNote(u.tockColor, total)
    local st = { k = -1 }
    DungeonCartoon.BossAct(s, "ult", "roar", total, [[0.0, function(s) { DungeonCartoon.BossSound("roar", s.h) }]], function(s, t, dt) {
        s.ultTag <- "INVULNERABLE - THE WALTZ: OFF THE LANES (" + DungeonCartoon.UltSecs(total - t) + ")"
        if (t < u.warn)
            return
        local tt = t - u.warn
        local k = (tt / B).tointeger()
        if (k >= beats)
            return
        local bt = tt - k * B
        if (k != st.k)
        {
            st.k = k
            local taken = []
            foreach (d in dancers)
                if (!d.b.dead && d.b.h.IsValid())
                {
                    DungeonCartoon.WaltzPlan(d, c, u, taken, T + mv)
                    taken.append([d.ni, d.nj])
                }
        }
        foreach (d in dancers)
        {
            if (d.b.dead || !d.b.h.IsValid() || d.to == null)
                continue
            if (bt < T)
            {
                DungeonCartoon.BossFace(d.b, d.to - d.b.h.GetOrigin(), dt, 540.0)
                continue
            }
            local f = (bt - T) / mv
            if (f > 1.0)
                f = 1.0
            local p = null
            if (d.leap)
                p = d.from + (d.to - d.from) * f + Vector(0, 0, 260.0 * 4.0 * f * (1.0 - f))
            else if (d.mid != null)
                p = (f < 0.5) ? d.from + (d.mid - d.from) * (f * 2.0) : d.mid + (d.to - d.mid) * ((f - 0.5) * 2.0)
            else
                p = d.from + (d.to - d.from) * f
            d.b.h.SetAbsOrigin(p)
            d.b.h.SetAbsAngles(QAngle(0, (d.b.h.GetAngles().y + u.spin * dt) % 360.0, 0))
            if (!d.leap)
                foreach (h in DungeonCartoon.BossHumans(p, d.r + 16.0))
                    if (!(h in d.hit) && fabs(h.GetOrigin().z - p.z) < 120.0)
                    {
                        d.hit[h] <- true
                        DungeonCartoon.BossHurt(s, h, u.damage, u.push, p)
                    }
            if (f >= 1.0 && !d.landed)
            {
                d.landed = true
                DungeonCartoon.BossSound("impact", null, d.to)
                DungeonCartoon.Fx(d.to + Vector(0, 0, 8), d.tock ? "shockwave_b" : "dc_dust_burst", d.tock ? 1.3 : 1.0)
                if (d.tock || d.leap)
                    foreach (h in DungeonCartoon.BossHumans(d.to, u.land))
                        if (!(h in d.hit))
                        {
                            d.hit[h] <- true
                            DungeonCartoon.BossHurt(s, h, u.damage, u.push, d.to)
                        }
            }
        }
    }, function(s) {
        DungeonCartoon.WaltzUntil <- 0.0
        DungeonCartoon.DuetSwapAt <- 0.0   // (a new lead after it)
        DungeonCartoon.DuetSyncUlts(s)
        DungeonCartoon.UltDone(s, u)
    })
}

function DungeonCartoon::WaltzAt(c, u, i, j)
{
    return DungeonCartoon.BossGround(c.x + i * u.tile, c.y + j * u.tile, c.z + 20.0)
}

// This beat's move for dancer `d`: its lane drawn for `life`; d.from / d.to (/ d.mid: a knight's corner), d.ni / d.nj its square after
function DungeonCartoon::WaltzPlan(d, c, u, taken, life)
{
    local moves = []
    if (d.tock)
    {
        foreach (dv in [[1, 0], [-1, 0], [0, 1], [0, -1]])
            for (local n = u.rook[0]; n <= u.rook[1]; n++)
                moves.append({ di = dv[0] * n, dj = dv[1] * n, knight = false })
    }
    else
    {
        foreach (dv in [[1, 1], [1, -1], [-1, 1], [-1, -1]])
            for (local n = u.bishop[0]; n <= u.bishop[1]; n++)
                moves.append({ di = dv[0] * n, dj = dv[1] * n, knight = false })
        if (RandomFloat(0.0, 1.0) < u.knight)
            foreach (dv in [[2, 1], [2, -1], [-2, 1], [-2, -1], [1, 2], [1, -2], [-1, 2], [-1, -2]])
                moves.append({ di = dv[0], dj = dv[1], knight = true })
    }
    local from = d.b.h.GetOrigin()
    local fromAt = DungeonCartoon.WaltzAt(c, u, d.i, d.j)
    local humans = DungeonCartoon.BossHumans(c, u.board + 600.0)
    local ok = []
    foreach (m in moves)
    {
        local ni = d.i + m.di, nj = d.j + m.dj
        if (sqrt(ni * ni + nj * nj) * u.tile > u.board)
            continue
        local busy = false
        foreach (q in taken)
            if (abs(q[0] - ni) <= 1 && abs(q[1] - nj) <= 1)
                busy = true
        if (busy)
            continue
        local to = DungeonCartoon.WaltzAt(c, u, ni, nj)
        local eye = Vector(0, 0, m.knight ? 120.0 : 40.0)
        if (DC_TraceLine(fromAt + eye, to + eye, d.b.h) < 0.98)
            continue
        // its score: the people on its lane (or by where a knight lands)
        local score = 0
        foreach (h in humans)
        {
            local hp = h.GetOrigin()
            if (m.knight)
            {
                if ((hp - to).Length() < u.land + 40.0)
                    score++
                continue
            }
            local ab = to - fromAt, ap = hp - fromAt
            ab.z = 0.0; ap.z = 0.0
            local L2 = ab.LengthSqr()
            local k = (L2 > 1.0) ? (ab.x * ap.x + ab.y * ap.y) / L2 : 0.0
            if (k < 0.0) k = 0.0
            if (k > 1.0) k = 1.0
            local px = ap.x - ab.x * k, py = ap.y - ab.y * k
            if (px * px + py * py < (d.r + 60.0) * (d.r + 60.0))
                score++
        }
        ok.append({ m = m, ni = ni, nj = nj, to = to, score = score })
    }
    d.from = from
    d.hit = {}
    d.landed = false
    d.mid = null
    if (ok.len() == 0)
    {
        d.to = from   // (boxed in: it spins on the spot)
        d.leap = false
        d.ni = d.i; d.nj = d.j
        return
    }
    local pick = ok[RandomInt(0, ok.len() - 1)]
    if (RandomFloat(0.0, 1.0) < u.hunt)
        foreach (x in ok)
            if (x.score > pick.score || (x.score == pick.score && RandomInt(0, 1) == 0))
                pick = x
    d.to = pick.to
    d.leap = pick.m.knight
    d.ni = pick.ni; d.nj = pick.nj
    d.i = pick.ni; d.j = pick.nj
    local dir = d.to - fromAt
    dir.z = 0.0
    local len = dir.Norm()
    if (d.leap)
    {
        // a knight: its L drawn (the long leg, then the short), it jumps straight over to the end
        local long = (abs(pick.m.di) == 2) ? Vector(pick.m.di * u.tile, 0, 0) : Vector(0, pick.m.dj * u.tile, 0)
        local corner = fromAt + long
        local a = corner - fromAt, b = d.to - corner
        local la = a.Norm(), lb = b.Norm()
        DungeonCartoon.AoeBar(fromAt, a, la, d.color, life)
        DungeonCartoon.AoeBar(corner, b, lb, d.color, life)
        return
    }
    if (d.tock)
    {
        // a rook's lane: its two edges
        local side = Vector(-dir.y, dir.x, 0.0) * u.lane
        DungeonCartoon.AoeBar(fromAt + side, dir, len, d.color, life)
        DungeonCartoon.AoeBar(fromAt - side, dir, len, d.color, life)
    }
    else
        DungeonCartoon.AoeBar(fromAt, dir, len, d.color, life)
}


// (2026-12-21) the Duet's ultimates: one at a time for the pair - till when one's on (0: none)
function DungeonCartoon::DuetUltBusy()
{
    local a = ("ClockUntil" in DungeonCartoon) ? DungeonCartoon.ClockUntil : 0.0
    local b = ("WaltzUntil" in DungeonCartoon) ? DungeonCartoon.WaltzUntil : 0.0
    return (a > b) ? a : b
}
// both take the same ultimate next time (the one who only kept its partner's moved its count on too - or didn't)
function DungeonCartoon::DuetSyncUlts(s)
{
    local o = DungeonCartoon.DuetPartner(s)
    if (o == null || !("ultN" in s))
        return
    local n = s.ultN
    if (("ultN" in o) && o.ultN > n)
        n = o.ultN
    s.ultN = n
    o.ultN <- n
}
// (2026-12-21 - the user: "They should only have 1 boss ultimate instead of the 2 ... just the dancing segment ... make it last
// longer and the lower HP it has the faster the dance") the Waltz only (10-13 beats; its tempo from their health - UltWaltz).
// Clockwork (UltClockwork) is no longer used.

// ================================================================= THE ORC WARCHIEF (2026-12-22)
// (the user: "Add the Orc ogre and the Orc model for zombies as a reward" - an Orc Warchief duo: a huge Orc Brute with his
// Orc Raiders called in; after any stage's Hall of Empty Armour, as the Hollow Knight and the Clockwork Duet - a coin toss
// between them). npcs/orc_warchief.mdl - newchars_orc_build.py (the large rig). Nothing of his is a ring you stand in: a
// cleave and a chop up close, a Bull Rush and a boomerang axe at range, cracks in the floor run out at everyone (the far
// ones too), a war cry that throws you off him, his warband; ULTIMATE - RAMPAGE: wall-to-wall charges, each at someone.
DungeonCartoon.BossTypes.orc_warchief <- DungeonCartoon.SecretBossType({
    name = "The Orc Warchief", short = "WARCHIEF"
    intro = "*war drums - a huge orc ducks under the palisade, drags a great axe off his back and grins*"
    model = "models/dungeon_cartoon_models/npcs/orc_warchief.mdl"
    hpBase = 1050.0, hpPerHuman = 570.0   // (as the Snowbeast)
    radius = 110.0, height = 260.0
    filmScale = 1.3
    speed = 250.0, keepDist = 200.0
    gap = [0.5, 1.0], breather = [4, 6], breatherTime = 1.2
    attacks = [
        { id = "ow_cleave",  w = 5, min = 0.0,   max = 340.0,  cd = 0.0,  phase = 0 }
        { id = "ow_chop",    w = 3, min = 0.0,   max = 300.0,  cd = 4.0,  phase = 0 }
        { id = "ow_axe",     w = 3, min = 300.0, max = 1400.0, cd = 7.0,  phase = 0, any = true }
        { id = "ow_rush",    w = 3, min = 350.0, max = 1300.0, cd = 10.0, phase = 0, any = true }
        { id = "ow_fissure", w = 3, min = 0.0,   max = 3000.0, cd = 12.0, phase = 0, crowd = 3 }
        { id = "ow_warcry",  w = 2, min = 0.0,   max = 420.0,  cd = 14.0, phase = 1 }
        { id = "ow_warband", w = 2, min = 0.0,   max = 3000.0, cd = 24.0, phase = 0, when = "BroodSwarmRoom" }
    ]
    phases = [
        { at = 0.70, scale = 1.05, speed = 1.08, gap = 0.85, rate = 1.08, color = "235 255 225", shout = "*he spits, rolls his shoulders - and laughs*" }
        { at = 0.40, scale = 1.1, speed = 1.16, gap = 0.72, rate = 1.15, color = "220 255 200", glow = "255 120 60", shout = "*he beats his chest - the war drums quicken*" }
        { at = 0.15, scale = 1.15, speed = 1.3, gap = 0.6, rate = 1.24, color = "255 210 190", glow = "255 60 40", shout = "*BLOOD RAGE - he's seeing red!*" }
    ]
    reach = { radius = 110.0, damage = 12.0, push = 200.0, color = "255 140 60", fx = "dc_dust_burst", sound = "impact", name = "thrown axe" }
    cleave  = { range = 340.0, angle = 120.0, damage = 20.0, push = 620.0, at = 0.5 }
    chop    = { range = 300.0, angle = 40.0, damage = 28.0, push = 480.0, at = 0.45 }
    // Axe Throw: his axe (axes, later) flies out at you - and COMES BACK, through anyone in its way
    axe     = { at = 0.45, count = [1, 1, 2, 3], spread = 22.0, range = 1300.0, speed = 950.0, radius = 75.0, damage = 18.0, push = 320.0,
                color = "255 140 60" }
    // Bull Rush: down a red line at someone, and a shockwave where he stops
    rush    = { range = 1200.0, warn = 0.9, time = 0.75, radius = 130.0, damage = 24.0, push = 700.0, crash = 260.0, crashDamage = 10.0,
                crashPush = 420.0 }
    // Earthsplitter: he slams the floor - a crack runs out down a red line at each of a few of you, wherever you are; on it,
    // you're thrown up and slowed
    fissure = { count = [2, 3, 4, 5], warn = 1.1, reach = 2200.0, width = 70.0, damage = 18.0, pop = 330.0, slow = 0.6, slowTime = 1.5 }
    // War Cry: he roars - anyone close is thrown off him and slowed
    warcry  = { at = 0.9, radius = 420.0, damage = 8.0, push = 760.0, slow = 0.7, slowTime = 1.5 }
    // Call the Warband: his Orc Raiders (npcs.nut orc_raider) run in from round him
    warband = { count = [1, 2, 2, 3], perHumans = 8, ring = [300.0, 700.0], warn = 1.0, max = 6, color = "255 140 60" }
    // ULTIMATE - RAMPAGE: wall-to-wall charges, each down a red line at one of you (anyone in the room) - dive aside; where
    // he hits the wall, a shockwave
    ult = { name = "Rampage", hint = "he charges wall to wall - each one down a RED LINE at one of you: DIVE ASIDE!",
            charges = [3, 4, 5, 6], warn = [1.1, 1.0, 0.9, 0.8], speed = [1150.0, 1250.0, 1350.0, 1450.0], reach = 2800.0,
            width = 115.0, damage = 30.0, push = 760.0, crash = 300.0, crashDamage = 12.0, crashPush = 450.0, between = 0.45,
            tired = 3.0 }
})
DungeonCartoon.BossSoundSets.orc_warchief <- { roar = DC_Sfx("boss_roar", 3), impact = DC_Sfx("explode_big", 3), swing = DC_Sfx("whoosh_big", 2),
                                               death = DC_Sfx("boss_death", 2), cast = DC_Sfx("cast_fire") }
foreach (id, m in {
    ow_cleave  = { name = "Axe Cleave", basic = true }
    ow_chop    = { name = "Overhead Chop", basic = true }
    ow_axe     = { name = "Axe Throw",      hint = "his axe flies at you - and COMES BACK: dodge it twice!" }
    ow_rush    = { name = "Bull Rush",      hint = "he charges down the red line - get off it!" }
    ow_fissure = { name = "Earthsplitter",  hint = "cracks race down the red lines at you - step off yours!" }
    ow_warcry  = { name = "War Cry",        hint = "he roars - anyone close is thrown off him: back off!" }
    ow_warband = { name = "Call the Warband", hint = "his orc raiders charge in - kill them!" }
})
    DungeonCartoon.BossMoves[id] <- m

function DungeonCartoon::Boss_ow_cleave(s) { DungeonCartoon.SbArc(s, "cleave", "slam", s.bt.cleave) }
function DungeonCartoon::Boss_ow_chop(s) { DungeonCartoon.SbCone(s, "chop", "swing", s.bt.chop) }
function DungeonCartoon::Boss_ow_warband(s) { DungeonCartoon.SbSwarm(s, "warband", "roar", s.bt.warband, ["orc_raider"]) }

// Axe Throw: one axe (more, later, fanned out) at its target - out to a wall or its range, and back (BossMissile back).
function DungeonCartoon::Boss_ow_axe(s)
{
    local c = s.bt.axe
    local t = s.target
    if (t == null || !t.IsValid())
        return
    local n = DungeonCartoon.BossByPhase(c.count, s)
    DungeonCartoon.BossTell(s, c.at)
    DungeonCartoon.BossAct(s, "axe", "throw", c.at + 0.6, [
        [c.at, function(s) {
            local from = s.h.GetOrigin() + Vector(0, 0, 150)
            local aim = t.IsValid() ? t.GetOrigin() + Vector(0, 0, 40) : from + DungeonCartoon.BossFwd(s) * 800.0
            local d = aim - from
            local flat = sqrt(d.x * d.x + d.y * d.y)
            if (flat < 1.0)
                return
            local yaw0 = atan2(d.y, d.x)
            local dz = d.z / flat
            for (local k = 0; k < n; k++)
            {
                local yaw = yaw0 + (k - (n - 1) * 0.5) * c.spread * 0.01745
                local dd = Vector(cos(yaw), sin(yaw), dz)
                dd.Norm()
                DungeonCartoon.BossMissile(s, { from = from, to = DungeonCartoon.BossReach(s, from, dd, c.range), speed = c.speed, arc = 0.0,
                                                radius = c.radius, damage = c.damage, push = c.push, explode = 0.0, exDamage = 0.0, exPush = 0.0,
                                                color = c.color, scale = 1.0, back = true })
            }
            DungeonCartoon.BossSound("swing", s.h)
        }],
    ])
}

// Where he stops a charge: a shockwave round him.
function DungeonCartoon::OrcCrash(s, radius, damage, push)
{
    local pos = s.h.GetOrigin()
    DungeonCartoon.Fx(pos + Vector(0, 0, 8), "dc_dust_burst", 1.0)
    DungeonCartoon.BossShake(pos, 7.0, radius * 3.0, 0.8)
    DungeonCartoon.BossSound("impact", null, pos)
    foreach (p in DungeonCartoon.BossHumans(pos, radius))
        DungeonCartoon.BossHurt(s, p, damage, push, pos)
}

// Bull Rush: down a red line at its target (stopped short of a wall), hurting whoever's on it once; a shockwave at the end.
function DungeonCartoon::Boss_ow_rush(s)
{
    local c = s.bt.rush
    local t = s.target
    if (t == null || !t.IsValid())
        return
    local L = DungeonCartoon.SbLine(s, t.GetOrigin(), c.range, c.warn)
    local hit = {}
    local crashed = false
    DungeonCartoon.BossTell(s, c.warn)
    DungeonCartoon.BossAct(s, "rush", "run", c.warn + c.time + 0.4, [
        [c.warn, function(s) { DungeonCartoon.BossSound("roar", s.h) }],
    ], function(s, tt, dt) {
        if (tt < c.warn || crashed)
            return
        local k = (tt - c.warn) / c.time
        if (k > 1.0)
            k = 1.0
        local p = L[0] + (L[1] - L[0]) * k
        s.h.SetAbsOrigin(DungeonCartoon.BossGround(p.x, p.y, p.z + 20.0))
        foreach (h in DungeonCartoon.BossHumans(s.h.GetOrigin(), c.radius))
            if (!(h in hit))
            {
                hit[h] <- true
                DungeonCartoon.BossHurt(s, h, c.damage, c.push, s.h.GetOrigin())
            }
        if (k >= 1.0)
        {
            crashed = true
            DungeonCartoon.OrcCrash(s, c.crash, c.crashDamage, c.crashPush)
            DungeonCartoon.BossAnim(s, s.bt.idle)
        }
    })
}

// Earthsplitter: a crack down a red line at each of a few of them (the far ones too - anyone in the room), out to the wall.
function DungeonCartoon::Boss_ow_fissure(s)
{
    local c = s.bt.fissure
    local n = DungeonCartoon.BossByPhase(c.count, s)
    local pos = s.h.GetOrigin()
    local hs = []
    foreach (p in DungeonCartoon.BossHumans(pos, DungeonCartoon.BossCfg.hudRange))
        if (p.IsAlive())
            hs.append(p)
    local lines = []
    local a = pos + Vector(0, 0, 10)
    local tries = 0
    while (lines.len() < n && tries < n * 3)
    {
        tries++
        local d = null
        if (hs.len() > 0)
        {
            local i = RandomInt(0, hs.len() - 1)
            d = hs[i].GetOrigin() - pos
            hs.remove(i)
        }
        else
        {
            local yaw = RandomFloat(0.0, 6.283)
            d = Vector(cos(yaw), sin(yaw), 0.0)
        }
        d.z = 0.0
        if (d.LengthSqr() < 1.0)
            d = DungeonCartoon.BossFwd(s)
        d.Norm()
        local b = DungeonCartoon.BossReach(s, a + Vector(0, 0, 40), d, c.reach) - Vector(0, 0, 40)
        local len = (b - a).Length()
        if (len < 80.0)
            continue
        DungeonCartoon.BossLine(a, d, len, 48.0, c.warn + 0.1)
        lines.append([a, b, d, len])
    }
    DungeonCartoon.BossTell(s, c.warn)
    DungeonCartoon.BossAct(s, "fissure", "slam", c.warn + 0.7, [
        [c.warn, function(s) {
            DungeonCartoon.BossSound("impact", null, a)
            DungeonCartoon.BossShake(a, 6.0, 1400.0, 0.8)
            local hit = {}
            foreach (L in lines)
            {
                local steps = (L[3] / 320.0).tointeger()
                if (steps > 5)
                    steps = 5
                for (local k = 1; k <= steps; k++)
                    DungeonCartoon.Fx(L[0] + L[2] * (L[3] * k / (steps + 1.0)), "dc_dust_burst", 0.8)
                foreach (p in DungeonCartoon.BossNearSegment(L[0], L[1], c.width))
                    if (!(p in hit))
                    {
                        hit[p] <- true
                        DungeonCartoon.BossHurt(s, p, c.damage, 0.0, L[0])
                        if (p.IsValid() && p.IsAlive())
                        {
                            local v = p.GetAbsVelocity()
                            p.SetAbsVelocity(Vector(v.x * 0.3, v.y * 0.3, c.pop))
                            DungeonCartoon.ApplySlow(p, c.slow, c.slowTime)
                        }
                    }
            }
        }],
    ])
}

// War Cry: a roar - everyone close is thrown off him and slowed.
function DungeonCartoon::Boss_ow_warcry(s)
{
    local c = s.bt.warcry
    DungeonCartoon.BossTell(s, c.at)
    DungeonCartoon.BossAct(s, "warcry", "roar", c.at + 0.8, [
        [0.1, function(s) { DungeonCartoon.BossSound("cast", s.h) }],
        [c.at, function(s) {
            local pos = s.h.GetOrigin()
            DungeonCartoon.BossSound("roar", s.h)
            DungeonCartoon.Fx(pos + Vector(0, 0, 8), "shockwave", 1.2)
            DungeonCartoon.BossShake(pos, 8.0, c.radius * 2.5, 1.0)
            foreach (p in DungeonCartoon.BossHumans(pos, c.radius))
            {
                DungeonCartoon.BossHurt(s, p, c.damage, c.push, pos)
                DungeonCartoon.ApplySlow(p, c.slow, c.slowTime)
            }
        }],
    ])
}

// ULTIMATE - RAMPAGE: `charges` charges, each down a red line (warned `warn`) at a random human in the room - wall to wall,
// at `speed`; whoever's on it is hit once; a shockwave where he hits the wall; then the next.
function DungeonCartoon::BossUlt_orc_warchief(s) { DungeonCartoon.UltRampage(s, s.bt.ult) }
function DungeonCartoon::UltRampage(s, u)
{
    local n = DungeonCartoon.BossByPhase(u.charges, s)
    local W = DungeonCartoon.BossByPhase(u.warn, s), V = DungeonCartoon.BossByPhase(u.speed, s)
    local st = { k = 0, stage = 0, t0 = Time(), L = null, T = 0.25, hit = {}, done = false }
    local aim = function(s) {
        local pos = s.h.GetOrigin()
        local hs = []
        foreach (p in DungeonCartoon.BossHumans(pos, DungeonCartoon.BossCfg.hudRange))
            if (p.IsAlive())
                hs.append(p)
        local d = null
        if (hs.len() > 0)
            d = hs[RandomInt(0, hs.len() - 1)].GetOrigin() - pos
        else
        {
            local yaw = RandomFloat(0.0, 6.283)
            d = Vector(cos(yaw), sin(yaw), 0.0)
        }
        d.z = 0.0
        if (d.LengthSqr() < 1.0)
            d = DungeonCartoon.BossFwd(s)
        d.Norm()
        local a = pos + Vector(0, 0, 10)
        local b = DungeonCartoon.BossReach(s, a + Vector(0, 0, 40), d, u.reach) - Vector(0, 0, 40)
        st.L = [a, b, d]
        st.T = (b - a).Length() / V
        if (st.T < 0.25)
            st.T = 0.25
        st.hit = {}
        st.stage = 0
        st.t0 = Time()
        DungeonCartoon.BossLine(a, d, (b - a).Length(), 48.0, W)
        DungeonCartoon.BossFaceNow(s, d)
        DungeonCartoon.BossTell(s, W)
        DungeonCartoon.BossAnim(s, s.bt.idle)
    }
    aim(s)
    DungeonCartoon.BossAct(s, "ult", null, n * (W + 3.5 + u.between) + 1.0, [], function(s, tt, dt) {
        if (st.done)
        {
            s.act.total = 0.0
            return
        }
        local now = Time()
        local t = now - st.t0
        if (st.stage == 0)
        {
            if (t >= W)
            {
                st.stage = 1
                st.t0 = now
                DungeonCartoon.BossAnim(s, "run", true)
                DungeonCartoon.BossSound("roar", s.h)
            }
            return
        }
        if (st.stage == 1)
        {
            local k = t / st.T
            if (k > 1.0)
                k = 1.0
            local p = st.L[0] + (st.L[1] - st.L[0]) * k
            s.h.SetAbsOrigin(DungeonCartoon.BossGround(p.x, p.y, p.z + 20.0))
            foreach (h in DungeonCartoon.BossHumans(s.h.GetOrigin(), u.width))
                if (!(h in st.hit))
                {
                    st.hit[h] <- true
                    DungeonCartoon.BossHurt(s, h, u.damage, u.push, s.h.GetOrigin())
                }
            if (k >= 1.0)
            {
                DungeonCartoon.OrcCrash(s, u.crash, u.crashDamage, u.crashPush)
                DungeonCartoon.BossAnim(s, s.bt.idle)
                st.k++
                st.stage = 2
                st.t0 = now
            }
            return
        }
        if (t >= u.between)
        {
            if (st.k >= n)
            {
                st.done = true
                s.act.total = 0.0
            }
            else
                aim(s)
        }
    }, function(s) { DungeonCartoon.UltDone(s, u) })
}

// ------------------------------------------------------------ their sounds, their admin words
foreach (kind in ["mimic_king", "drowned_lich", "hollow_knight", "ember_wyrm", "frost_witch", "snowbeast", "duet_tock", "duet_tick", "orc_warchief"])
{
    DungeonCartoon.BossTypes[kind].sounds <- DungeonCartoon.BossSoundSets[kind]
    foreach (k, v in DungeonCartoon.BossSoundSets[kind])
        DungeonCartoon.PrecacheSoundEntry(v)
}

// (2026-10-25 - the user: "I do not want the secret bosses to spawn during stage 1"; a marathon: "prevent humans fighting the
// same secret boss twice so once defeated in that specific round then that marathon boss cannot appear later") the road's
// secret boss: none on SecretBossCfg.noStages (the Sunken Crypt - three warlords already); in a Marathon run, none it has
// beaten already (MarathonRun.secretBeaten - SecretBossDown). Kept once: this file runs every round.
if (!("noStages" in DungeonCartoon.SecretBossCfg))
    DungeonCartoon.SecretBossCfg.noStages <- ["1"]
if (!("SecretBossChainOwn" in DungeonCartoon))
    DungeonCartoon.SecretBossChainOwn <- DungeonCartoon.SecretBossChain
function DungeonCartoon::SecretBossChain(out)
{
    local d = DungeonCartoon
    local cfg = d.SecretBossCfg
    local rc = d.JourneyCfg.rooms
    local stage = null
    foreach (id in out)
        if ((id in rc) && ("stage" in rc[id]) && !("lair" in rc[id]))
        {
            stage = rc[id].stage
            break
        }
    if (stage != null && cfg.noStages.find(stage) != null && cfg.force == null)
        return out
    local run = (("MarathonOn" in d) && d.MarathonOn() && d.MarathonRun != null) ? d.MarathonRun : null
    if (run == null || !("secretBeaten" in run) || run.secretBeaten.len() == 0)
        return d.SecretBossChainOwn(out)
    local all = cfg.bosses, keep = {}
    foreach (k, v in all)
        if (!(k in run.secretBeaten) || k == cfg.force)
            keep[k] <- v
    if (keep.len() == 0)
        return out
    cfg.bosses = keep
    local res = null
    try
    {
        res = d.SecretBossChainOwn(out)
    }
    catch (e)
    {
        cfg.bosses = all
        throw e
    }
    cfg.bosses = all
    return res
}

// (2026-10-25) a Marathon run: the secret boss it just beat, never again this run
if (!("SecretBossDownMarathonOwn" in DungeonCartoon))
    DungeonCartoon.SecretBossDownMarathonOwn <- DungeonCartoon.SecretBossDown
function DungeonCartoon::SecretBossDown(s)
{
    local d = DungeonCartoon
    local was = d.SecretBoss.done
    d.SecretBossDownMarathonOwn(s)
    local k = (d.SecretBoss.kind != null) ? d.SecretBoss.kind : ((s != null) ? s.kind : null)   // (2026-12-10: a duet's partner falls last)
    if (!was && d.SecretBoss.done && k != null && (k in d.SecretBossCfg.bosses) && ("MarathonOn" in d) && d.MarathonOn() && d.MarathonRun != null)
    {
        if (!("secretBeaten" in d.MarathonRun))
            d.MarathonRun.secretBeaten <- {}
        d.MarathonRun.secretBeaten[k] <- true
    }
}
