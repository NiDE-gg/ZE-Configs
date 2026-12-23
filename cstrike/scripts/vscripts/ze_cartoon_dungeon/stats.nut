// =============================================================================
// Stats.nut - the Tavern's records. Included by MapManager.nut (last).
//
// The map keeps its own statistics in one small file on the server
// (cstrike/scriptdata/dungeon_cartoon_stats - StringToFile / FileToString, as
// Prefs.nut does for players' settings), kept across map changes and restarts:
//   - how long people have played it (every player's time added up), how many
//     have, how many rounds
//   - each stage: how often it was beaten, its fastest clear
//   - every boss: how often it was slain
//   - every class: how often it was played (humans and zombies apart)
//   - how many humans were infected
//   - per player (by SteamID, with the name they last had): time played,
//     damage dealt to bosses, stages beaten, marathon stages cleared - the board names the best;
//     (round 18) rounds played, wins per stage, the classes they played, healing and infections in all, and their
//     best round for boss damage, healing and infections - !dc stats shows it, and each round's end their recap
//   - the Marathon (round 14): runs, full runs, the furthest and fastest, each stage's fastest in a run, the last
//     runs - on the board's right half (dc_marathon_line_<n>), with the run going on now
// They're shown behind the bar in the Tavern, on the board the map's generator
// builds there: the point_worldtext lines dc_stats_line_<n> (from 0, top
// down), refreshed every StatsCfg.refresh seconds. Never wiped in game (the server's - only its console: script DC_StatsReset()).
// =============================================================================

DungeonCartoon.StatsCfg <- {
    enabled  = true
    file     = "dungeon_cartoon_stats"
    tick     = 10.0      // time played is counted this often...
    save     = 60.0      // ...and the file written this often (and at every round's end)
    refresh  = 1.0       // (round 46: one of the boards rewritten this often, in turn - each every few seconds; all at
                         //  once, with ~100 entity searches by name, was a spike the server warned about)
    lines    = 15        // dc_stats_line_0 .. 14 (round 42: Stage 5 on it)
    marathonLines = 15   // dc_marathon_line_0 .. 14 (the board's right half - round 42: five stages)
    classLines = 27      // (2026-12-10: 26 heroes - tavern.py CLASS_LINES) dc_class_line_0 .. 26 (class survival on its own board, the Tavern's south wall - round 24: 18 classes)
    testerLines = 12     // dc_tester_line_0 .. 11 (the playtesters, beside it - playtesters.nut)
    testerWidth = 44     // (letters on one of its lines)
    achLines = 49        // (2026-12-10: four columns of 12 - tavern.py ACH_LINES 48) dc_ach_line_0 .. 47, 48: its total; before: (the achievements board - round 46: three columns of 12, tavern.py ACH_LINES), 36: its total
    vetLines = 3         // dc_vet_line_0 .. 2 (its Veterans)
    plaqueLines = 0      // (round 30: the Hall's plaque is gone from the map - was 12, dc_plaque_line_0 .. 11)
    resend   = 60.0      // every line sent again this often, changed or not (the same texts - nothing new pooled)
    // (round 47 - edicts) a board's lines in ONE point_worldtext each (tavern.py MULTILINE_BOARDS): its name and the lines
    // it shows [from, to); a board built the old way (one entity per line - no body entity) is filled line by line
    // (the user: "missing information" - a point_worldtext holds ~255 characters) each body in chunks of boardChunk lines:
    // <body>_0, _1, ... (tavern.py BOARD_CHUNK) - built from these [body, from, to) at load (BoardChunks)
    boardChunk = 3
    // (round 47 - the server's pool crash: a chunk of 3 lines is one text - any line changing made a new one, the time
    // played every minute, the boss slayer's damage every hit) a chunk / a line takes a new text at most this often
    // (until then it keeps the one it shows); and the fast numbers coarse (StatsHoursBoard, the slayer's thousands, the
    // Marathon's NOW line)
    minChange = 60.0
    bodies   = { dc_stats_line_ = [["dc_stats_body", 1, 15]], dc_marathon_line_ = [["dc_marathon_body", 1, 15]],
                 dc_class_line_ = [["dc_class_body", 1, 27]], dc_tester_line_ = [["dc_tester_body", 0, 12]],
                 dc_ach_line_ = [["dc_ach_col_0", 0, 12], ["dc_ach_col_1", 12, 24], ["dc_ach_col_2", 24, 36], ["dc_ach_col_3", 36, 48]],
                 dc_vet_line_ = [["dc_vet_body", 0, 3]] }
    maxNamed = 400       // the players kept (the least played dropped past this)
}

DC_Keep("Stats", null)        // the table (read from the file once)
DC_Keep("StatsDirty", false)
DC_Keep("StatsAt", { tick = 0.0, save = 0.0, board = 0.0 })
DC_Keep("StatsSeen", {})      // SteamIDs counted as players already (this map)
DC_EveryRound(function() { DungeonCartoon.StatsRound <- { sentAt = -1.0, t0 = Time(), dmg = {}, heal = {}, infected = 0, slain = [], told = false,
                                                          me = {}, hitBy = {} } })
// (me: entindex -> this round's own - { dmg, heal, inf, bosses } - their recap; hitBy: a human's entindex -> [the
// zombie that last hurt them, when])

function DungeonCartoon::StatsFresh()
{
    return { seconds = 0.0, rounds = 0, players = 0, infected = 0, won = {}, fastest = {}, bosses = {}, humanClass = {}, zombieClass = {}, people = {},
             marathon = { runs = 0, full = 0, cleared = 0, best = 0, bestSecs = 0.0, fastest = 0.0, legs = {}, last = [] },
             classRuns = {}, classWins = {} }
}

// ---------------------------------------------------------------- the file: key=value lines
//   seconds=1234.5   won.1=3   fastest.1=1301.2   boss.unarmed=4   hc.human_knight=12   zc.zombie_warrior=40
//   p.<steamid>=name|seconds|bossDamage|stagesWon|marathonStages|marathonBestRun|marathonFullRuns|rounds|wins (1:3;2:1)|
//               bestRoundDamage|bestRoundHeal|bestRoundInfections|healed|infected|classes (human_knight:5;zombie_warrior:2)
//   mr.runs=3  mr.full=1  mr.cleared=7  mr.best=4  mr.bestSecs=3700.1  mr.fastest=3700.1  ml.2=812.4 (a stage's fastest in a run)
//   mx.0=Full run in 61:40 (mx.0 the last run, mx.1 the one before...)
function DungeonCartoon::StatsLoad()
{
    local st = DungeonCartoon.StatsFresh()
    local text = null
    try { text = FileToString(DungeonCartoon.StatsCfg.file) } catch (e) { text = null }
    if (text != null)
        foreach (line in split(text, "\n"))
        {
            local eq = line.find("=")
            if (eq == null)
                continue
            local k = line.slice(0, eq), v = line.slice(eq + 1)
            try
            {
                if (k == "seconds") st.seconds = v.tofloat()
                else if (k == "rounds") st.rounds = v.tointeger()
                else if (k == "players") st.players = v.tointeger()
                else if (k == "infected") st.infected = v.tointeger()
                else if (k.find("won.") == 0) st.won[k.slice(4)] <- v.tointeger()
                else if (k.find("fastest.") == 0) st.fastest[k.slice(8)] <- v.tofloat()
                else if (k.find("boss.") == 0) st.bosses[k.slice(5)] <- v.tointeger()
                else if (k.find("hc.") == 0) st.humanClass[k.slice(3)] <- v.tointeger()
                else if (k.find("zc.") == 0) st.zombieClass[k.slice(3)] <- v.tointeger()
                else if (k.find("p.") == 0)
                {
                    local f = split(v, "|")
                    if (f.len() >= 4)
                    {
                        local r = { name = f[0], seconds = f[1].tofloat(), bossDamage = f[2].tofloat(), won = f[3].tointeger(),
                                    ms = (f.len() >= 5) ? f[4].tointeger() : 0, mb = (f.len() >= 6) ? f[5].tointeger() : 0,
                                    mf = (f.len() >= 7) ? f[6].tointeger() : 0 }
                        DungeonCartoon.StatsPersonFields(r)
                        if (f.len() >= 15)
                        {
                            r.rounds = f[7].tointeger()
                            r.sw = DungeonCartoon.StatsCounts(f[8])
                            r.bd = f[9].tofloat()
                            r.bh = f[10].tofloat()
                            r.bi = f[11].tointeger()
                            r.healed = f[12].tofloat()
                            r.inf = f[13].tointeger()
                            r.cls = DungeonCartoon.StatsCounts(f[14])
                        }
                        st.people[k.slice(2)] <- r
                    }
                }
                // (2026-10-20 - the achievements board: its counts kept in the file too - they never were)
                else if (k.find("ach.") == 0)
                {
                    if (!("ach" in st))
                        st.ach <- {}
                    st.ach[k.slice(4)] <- v.tointeger()
                }
                else if (k == "achp") st.achPlayers <- v.tointeger()
                else if (k.find("vet.") == 0)
                {
                    if (!("veterans" in st))
                        st.veterans <- []
                    st.veterans.append(v)
                }
                else if (k.find("acr.") == 0)
                {
                    if (!("achIds" in st))
                        st.achIds <- {}
                    st.achIds[k.slice(4)] <- true   // (counted on the board already - AchRecount)
                }
                else if (k.find("mr.") == 0)
                {
                    local f = k.slice(3)
                    st.marathon[f] = (f == "bestSecs" || f == "fastest") ? v.tofloat() : v.tointeger()
                }
                else if (k.find("ml.") == 0) st.marathon.legs[k.slice(3)] <- v.tofloat()
                else if (k.find("cr.") == 0) st.classRuns[k.slice(3)] <- v.tointeger()
                else if (k.find("cw.") == 0) st.classWins[k.slice(3)] <- v.tointeger()
                else if (k.find("mx.") == 0)
                {
                    local i = k.slice(3).tointeger()
                    while (st.marathon.last.len() <= i)
                        st.marathon.last.append("")
                    st.marathon.last[i] = v
                }
            }
            catch (e) {}
        }
    DungeonCartoon.Stats = st
}

function DungeonCartoon::StatsSave()
{
    local st = DungeonCartoon.Stats
    if (st == null)
        return
    // (too many players kept: the least played go)
    if (st.people.len() > DungeonCartoon.StatsCfg.maxNamed)
    {
        local ids = []
        foreach (id, p in st.people) ids.append(id)
        ids.sort(function(a, b) { return (st.people[a].seconds < st.people[b].seconds) ? -1 : ((st.people[a].seconds > st.people[b].seconds) ? 1 : 0) })
        for (local i = 0; i < ids.len() - DungeonCartoon.StatsCfg.maxNamed; i++)
            delete st.people[ids[i]]
    }
    local out = "seconds=" + st.seconds + "\nrounds=" + st.rounds + "\nplayers=" + st.players + "\ninfected=" + st.infected + "\n"
    foreach (k, v in st.won) out += "won." + k + "=" + v + "\n"
    foreach (k, v in st.fastest) out += "fastest." + k + "=" + v + "\n"
    foreach (k, v in st.bosses) out += "boss." + k + "=" + v + "\n"
    foreach (k, v in st.humanClass) out += "hc." + k + "=" + v + "\n"
    foreach (k, v in st.zombieClass) out += "zc." + k + "=" + v + "\n"
    foreach (id, p in st.people)
    {
        local name = ""
        foreach (ch in p.name) if (ch != '|' && ch != '\n' && ch != '=') name += ch.tochar()
        DungeonCartoon.StatsPersonFields(p)
        out += "p." + id + "=" + name + "|" + p.seconds + "|" + p.bossDamage + "|" + p.won + "|" + p.ms + "|" + p.mb + "|" + p.mf
            + "|" + p.rounds + "|" + DungeonCartoon.StatsCountsText(p.sw) + "|" + p.bd + "|" + p.bh + "|" + p.bi + "|" + p.healed + "|" + p.inf
            + "|" + DungeonCartoon.StatsCountsText(p.cls) + "\n"
    }
    local m = st.marathon
    foreach (f in ["runs", "full", "cleared", "best", "bestSecs", "fastest"])
        out += "mr." + f + "=" + m[f] + "\n"
    foreach (k, v in m.legs) out += "ml." + k + "=" + v + "\n"
    foreach (k, v in st.classRuns) out += "cr." + k + "=" + v + "\n"
    foreach (k, v in st.classWins) out += "cw." + k + "=" + v + "\n"
    foreach (i, v in m.last) out += "mx." + i + "=" + v + "\n"
    // (2026-10-20 - the user: the achievements board showed 0 though lots of players have them - its counts were never
    // saved: every map began it at 0) how many have each, how many players, the Veterans' names, and who's counted already
    if ("ach" in st)
        foreach (k, v in st.ach)
            out += "ach." + k + "=" + v + "\n"
    if ("achPlayers" in st)
        out += "achp=" + st.achPlayers + "\n"
    if ("veterans" in st)
        foreach (i, v in st.veterans)
        {
            local nm = ""
            foreach (ch in v) if (ch != '\n' && ch != '\r') nm += ch.tochar()
            out += "vet." + i + "=" + nm + "\n"
        }
    if ("achIds" in st)
        foreach (k, v in st.achIds)
            out += "acr." + k + "=1\n"
    try { StringToFile(DungeonCartoon.StatsCfg.file, out) } catch (e) { printl("[DC] stats: couldn't save - " + e) }
    DungeonCartoon.StatsDirty = false
}

function DungeonCartoon::StatsReady()
{
    if (!DungeonCartoon.StatsCfg.enabled || DungeonCartoon.DevMode()) // (DEV Mode: testing - nothing counts)
        return false
    if (DungeonCartoon.Stats == null)
        DungeonCartoon.StatsLoad()
    return true
}

// A player's record (null: a bot, not yet authenticated)
function DungeonCartoon::StatsPerson(p)
{
    if (!DungeonCartoon.StatsReady())
        return null
    local id = DungeonCartoon.PrefsId(p)
    if (id == null)
        return null
    local st = DungeonCartoon.Stats
    if (!(id in st.people))
        st.people[id] <- { name = "", seconds = 0.0, bossDamage = 0.0, won = 0, ms = 0, mb = 0, mf = 0 }
    local r = st.people[id]
    DungeonCartoon.StatsPersonFields(r)
    r.name = DungeonCartoon.PlayerName(p)
    if (!(id in DungeonCartoon.StatsSeen))
    {
        DungeonCartoon.StatsSeen[id] <- true
        if (r.seconds <= 0.0)
            st.players++   // (someone new to the map)
    }
    return r
}

// (round 18) the record's newer fields - a record from an older file gets them at 0
function DungeonCartoon::StatsPersonFields(r)
{
    foreach (k, v in { ms = 0, mb = 0, mf = 0, rounds = 0, bd = 0.0, bh = 0.0, bi = 0, healed = 0.0, inf = 0 })
        if (!(k in r))
            r[k] <- v
    if (!("sw" in r))
        r.sw <- {}
    if (!("cls" in r))
        r.cls <- {}
    return r
}

// "1:3;2:1" <-> { ["1"] = 3, ["2"] = 1 }
function DungeonCartoon::StatsCounts(text)
{
    local out = {}
    foreach (part in split(text, ";"))
    {
        local c = part.find(":")
        if (c != null)
            try { out[part.slice(0, c)] <- part.slice(c + 1).tointeger() } catch (e) {}
    }
    return out
}

function DungeonCartoon::StatsCountsText(t)
{
    local keys = []
    foreach (k, v in t)
        keys.append(k)
    keys.sort()
    local out = ""
    foreach (i, k in keys)
        out += ((i == 0) ? "" : ";") + k + ":" + t[k]
    return out
}

// This round's own numbers for a player (their recap)
function DungeonCartoon::StatsMine(p)
{
    local sr = DungeonCartoon.StatsRound
    if (!("me" in sr))
        sr.me <- {}
    local me = sr.me
    local k = DungeonCartoon.IdxOf(p)   // (round 49: IdxOf)
    if (!(k in me))
        me[k] <- { dmg = 0.0, heal = 0.0, inf = 0, bosses = [] }
    return me[k]
}

// ---------------------------------------------------------------- what's counted (called from the other files)
function DungeonCartoon::StatClass(p, role)
{
    if (!DungeonCartoon.StatsReady() || p == null || !p.IsValid() || DungeonCartoon.IsBot(p))
        return
    local t = (DungeonCartoon.RoleTeam(role) == DC_ZOMBIE_TEAM) ? DungeonCartoon.Stats.zombieClass : DungeonCartoon.Stats.humanClass
    t[role] <- ((role in t) ? t[role] : 0) + 1
    local r = DungeonCartoon.StatsPerson(p)   // (their own: the favourite - !dc stats)
    if (r != null)
        r.cls[role] <- ((role in r.cls) ? r.cls[role] : 0) + 1
    DungeonCartoon.StatsDirty = true
}

function DungeonCartoon::StatBossDamage(p, damage, kind = null)
{
    if (p != null && p.IsValid() && damage > 0.0)
    {
        // (this round's - the summary at its end - whatever the stage)
        local who = DungeonCartoon.PlayerName(p)
        local rd = DungeonCartoon.StatsRound.dmg
        rd[who] <- ((who in rd) ? rd[who] : 0.0) + damage
        local mine = DungeonCartoon.StatsMine(p)   // (their recap)
        mine.dmg += damage
        if (kind != null && mine.bosses.find(kind) == null)
            mine.bosses.append(kind)
    }
    local r = DungeonCartoon.StatsPerson(p)
    if (r == null || damage <= 0.0)
        return
    r.bossDamage += damage
    DungeonCartoon.StatsDirty = true
}

function DungeonCartoon::StatBossSlain(kind)
{
    DungeonCartoon.StatsRound.slain.append(kind)
    if (!DungeonCartoon.StatsReady())
        return
    local b = DungeonCartoon.Stats.bosses
    b[kind] <- ((kind in b) ? b[kind] : 0) + 1
    DungeonCartoon.StatsDirty = true
}

// (the damage hook - MapManager.nut) a zombie player's hit on a human that landed: theirs if that human turns
function DungeonCartoon::StatZombieHit(dt)
{
    local v = ("const_entity" in dt) ? dt.const_entity : null
    local a = ("attacker" in dt) ? dt.attacker : null
    if (v == null || a == null || !v.IsValid() || !a.IsValid() || !v.IsPlayer() || !a.IsPlayer() || v == a
        || v.GetTeam() != DC_HUMAN_TEAM || a.GetTeam() != DC_ZOMBIE_TEAM || dt.damage <= 0)
        return false
    local sr = DungeonCartoon.StatsRound
    if (!("hitBy" in sr))
        sr.hitBy <- {}
    sr.hitBy[v.entindex()] <- [a, Time()]
    return true
}

// A human turned (Core.nut OnTeamChanged): the zombie that hurt them last (within 2s) infected them - their recap,
// their record. (A mother zombie's pick: nobody.)
function DungeonCartoon::StatInfectedBy(victim)
{
    local hb = ("hitBy" in DungeonCartoon.StatsRound) ? DungeonCartoon.StatsRound.hitBy : {}
    local k = victim.entindex()
    if (!(k in hb))
        return null
    local a = hb[k][0], at = hb[k][1]
    delete hb[k]
    if (Time() - at > 2.0 || !a.IsValid() || DungeonCartoon.IsBot(a))
        return null
    DungeonCartoon.StatsMine(a).inf++
    local r = DungeonCartoon.StatsPerson(a)
    if (r != null)
    {
        r.inf++
        DungeonCartoon.StatsDirty = true
    }
    return a
}

function DungeonCartoon::StatInfected()
{
    DungeonCartoon.StatsRound.infected++
    if (!DungeonCartoon.StatsReady())
        return
    DungeonCartoon.Stats.infected++
    DungeonCartoon.StatsDirty = true
}

function DungeonCartoon::StatSetOut()
{
    DungeonCartoon.StatsRound.sentAt = Time()
    local out = 0   // (the stage card's "humans lost - of n")
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
            out++
    DungeonCartoon.StatsRound.setOut <- out
    // (class survival: every human setting out, by class - round 16b)
    if (!DungeonCartoon.StatsReady())
        return
    local cr = DungeonCartoon.Stats.classRuns
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || DungeonCartoon.IsBot(p))
            continue
        local d = DungeonCartoon.RecordOf(p)
        if (d != null && ("role" in d) && d.role != null)
            cr[d.role] <- ((d.role in cr) ? cr[d.role] : 0) + 1
    }
    DungeonCartoon.StatsDirty = true
}

// A stage won (or a marathon's stage): every human alive at its end survived it - by class.
function DungeonCartoon::StatClassWins(humans)
{
    if (!DungeonCartoon.StatsReady())
        return
    local cw = DungeonCartoon.Stats.classWins
    foreach (p in humans)
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || DungeonCartoon.IsBot(p))
            continue
        local d = DungeonCartoon.RecordOf(p)
        if (d != null && ("role" in d) && d.role != null)
            cw[d.role] <- ((d.role in cw) ? cw[d.role] : 0) + 1
    }
    DungeonCartoon.StatsDirty = true
}

// A heal by `by` (not on themselves): the round's MVP counts it. Returns the amount (to chain).
function DungeonCartoon::StatHealBy(by, amount, target = null)
{
    local bd = DungeonCartoon.SnapRec(by)   // (round 49: a player in this frame's snapshot - valid, a player)
    if (amount > 0 && by != null && target != by && ((bd != null) ? bd.sOk : (by.IsValid() && by.GetClassname() == "player")))
    {
        local who = DungeonCartoon.PlayerName(by)
        local rh = DungeonCartoon.StatsRound.heal
        rh[who] <- ((who in rh) ? rh[who] : 0.0) + amount
        DungeonCartoon.StatsMine(by).heal += amount   // (their recap)
        if ("AchAdd" in DungeonCartoon)
            DungeonCartoon.AchAdd(by, "heal", amount)   // (Field Medic - achievements.nut)
    }
    return amount
}

// The stage is beaten: counted, its time (from the humans setting out), every living human credited.
function DungeonCartoon::StatStageWon(id)
{
    if (!DungeonCartoon.StatsReady())
        return
    local st = DungeonCartoon.Stats
    st.won[id] <- ((id in st.won) ? st.won[id] : 0) + 1
    local t0 = DungeonCartoon.StatsRound.sentAt
    if (t0 >= 0.0)
    {
        local secs = Time() - t0
        if (!(id in st.fastest) || secs < st.fastest[id])
            st.fastest[id] <- secs
    }
    // (2026-10-30 - the user: only who got out) each human's own win comes as they get out (AchStageWon -> StatStageOut); the
    // stage's own count and time above stay the server's
    local alive = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
            alive.append(p)
    if ("AchStageWon" in DungeonCartoon)
        DungeonCartoon.AchStageWon(id, alive, (t0 >= 0.0) ? Time() - t0 : -1.0)   // (achievements.nut)
    DungeonCartoon.StatsSave()
}

// ---------------------------------------------------------------- the Marathon (Journey.nut)
// A stage of a run won: its time (a stage's fastest in a run), every survivor credited.
function DungeonCartoon::StatMarathonLeg(id, secs, humans)
{
    if (!DungeonCartoon.StatsReady())
        return
    local m = DungeonCartoon.Stats.marathon
    if (!(id in m.legs) || secs < m.legs[id])
        m.legs[id] <- secs
    m.cleared++
    // (2026-10-30 - the user: only who got out) a stage of a run counts as the stage - each human's own part as they get out
    // (StatStageOut - achievements.nut); whoever just reached the camp without getting out: nothing for this stage
    if ("AchStageWon" in DungeonCartoon)
        DungeonCartoon.AchStageWon(id, humans, secs, true)
    DungeonCartoon.StatsSave()
}

// (2026-10-30 - the user: "Yes" - the win stats, the class stats and the Marathon's full run: only who got out) these humans just
// got out of stage id: their own win, their class's. In a run (marathon): its stage count instead (pcleared - their best run,
// the Marathon Champion at its end). Saved with the rest (StatsDirty - StatsThink): not once for each of them.
function DungeonCartoon::StatStageOut(out, id, marathon)
{
    local d = DungeonCartoon
    if (!d.StatsReady())
        return
    d.StatClassWins(out)
    local run = (marathon && ("MarathonRun" in d)) ? d.MarathonRun : null
    foreach (p in out)
    {
        if (!p.IsValid())
            continue
        local r = d.StatsPerson(p)
        if (r == null)
            continue
        if (!marathon)
        {
            r.won++
            r.sw[id] <- ((id in r.sw) ? r.sw[id] : 0) + 1   // (by stage - !dc stats)
            continue
        }
        r.ms = (("ms" in r) ? r.ms : 0) + 1
        // (this run: how many stages they've come through themselves - their best run, at its end)
        local pid = d.PrefsId(p)
        if (run != null && pid != null)
        {
            if (!("pcleared" in run))
                run.pcleared <- {}
            run.pcleared[pid] <- ((pid in run.pcleared) ? run.pcleared[pid] : 0) + 1
        }
    }
    d.StatsDirty = true
}

// A run over: how far it got (full: all of it), how long it took.
function DungeonCartoon::StatMarathonEnd(run, full)
{
    if (!DungeonCartoon.StatsReady())
        return
    local m = DungeonCartoon.Stats.marathon
    local secs = Time() - run.t0
    local n = run.done.len()
    m.runs++
    if (full)
    {
        m.full++
        if ("AchMarathon" in DungeonCartoon)
            DungeonCartoon.AchMarathon(run)   // (Marathon Champion - achievements.nut)
        if (m.fastest <= 0.0 || secs < m.fastest)
            m.fastest = secs
    }
    if (n > m.best || (n == m.best && n > 0 && (m.bestSecs <= 0.0 || secs < m.bestSecs)))
    {
        m.best = n
        m.bestSecs = secs
    }
    local legs = DungeonCartoon.MarathonCfg.legs
    local at = legs[(n < legs.len()) ? n : legs.len() - 1]
    local nm = at
    foreach (s in DungeonCartoon.StageCfg.stages) if (s.id == at) nm = s.name
    // each runner's own: their furthest run (stages they came through in it), their full runs
    if ("pcleared" in run)
        foreach (id, n_ in run.pcleared)
        {
            if (!(id in DungeonCartoon.Stats.people))
                continue
            local r = DungeonCartoon.Stats.people[id]
            if (!("mb" in r)) r.mb <- 0
            if (!("mf" in r)) r.mf <- 0
            if (n_ > r.mb)
                r.mb = n_
            if (full && n_ >= legs.len())
                r.mf++
        }
    m.last.insert(0, full ? "Full run in " + DungeonCartoon.StatsClock(secs) : "Fell in " + nm + " (" + n + " cleared, " + DungeonCartoon.StatsClock(secs) + ")")
    while (m.last.len() > 3)
        m.last.pop()
    DungeonCartoon.StatsSave()
}

function DungeonCartoon::StatRoundStart()
{
    if (!DungeonCartoon.StatsReady())
        return
    DungeonCartoon.Stats.rounds++
    DungeonCartoon.StatsSave()
}

// ---------------------------------------------------------------- every think (Core.nut)
function DungeonCartoon::StatsThink(now)
{
    local at = DungeonCartoon.StatsAt
    local sc = DungeonCartoon.StatsCfg
    if (!DungeonCartoon.StatsReady())
    {
        // (DEV Mode: nothing counted - but the board still shows what's there)
        if (sc.enabled && now >= at.board)
        {
            at.board = now + sc.refresh
            if (DungeonCartoon.Stats == null)
                DungeonCartoon.StatsLoad()
            DungeonCartoon.StatsBoard()
        }
        return
    }
    if (now >= at.tick)
    {
        local dt = (at.tick > 0.0 && now - at.tick < sc.tick * 3.0) ? (now - at.tick + sc.tick) : sc.tick
        at.tick = now + sc.tick
        for (local p = null; p = Entities.FindByClassname(p, "player"); )
        {
            if (!p.IsValid() || DungeonCartoon.IsBot(p) || p.GetTeam() < 2)
                continue
            local r = DungeonCartoon.StatsPerson(p)
            if (r == null)
                continue
            r.seconds += dt
            DungeonCartoon.Stats.seconds += dt
            DungeonCartoon.StatsDirty = true
        }
    }
    if (now >= at.save)
    {
        at.save = now + sc.save
        if (DungeonCartoon.StatsDirty)
            DungeonCartoon.StatsSave()
    }
    if (now >= at.board)
    {
        at.board = now + sc.refresh
        DungeonCartoon.BoardTurn = (DungeonCartoon.BoardTurn + 1) % 6
        DungeonCartoon.StatsBoard(DungeonCartoon.BoardTurn)
    }
}
DC_Keep("BoardTurn", 0)   // (round 46: which board is rewritten next - StatsBoard)
DC_Keep("BoardEnts", {})  // (round 46: the boards' lines by name, found once - FindByName walks every entity)

// ---------------------------------------------------------------- the board
function DungeonCartoon::StatsHours(secs)
{
    local m = (secs / 60.0).tointeger()
    return (m >= 60) ? (m / 60) + "h " + (m % 60) + "m" : m + "m"
}

// (round 47 - the string pool) the boards' time: whole hours ("under 1h", "12h") - StatsHours (to the minute) stays for chat
function DungeonCartoon::StatsHoursBoard(secs)
{
    local h = (secs / 3600.0).tointeger()
    return (h < 1) ? "under 1h" : h + "h"
}

function DungeonCartoon::StatsClock(secs)
{
    local s = secs.tointeger()
    local ss = s % 60
    return (s / 60) + ":" + ((ss < 10) ? "0" : "") + ss
}

// The biggest entry of a table name -> count: [name, count, share 0..1] (or null)
function DungeonCartoon::StatsTop(t)
{
    local best = null, n = 0, total = 0
    foreach (k, v in t)
    {
        total += v
        if (v > n) { best = k; n = v }
    }
    return (best == null) ? null : [best, n, (total > 0) ? n.tofloat() / total : 0.0]
}

function DungeonCartoon::StatsBest(field)
{
    local best = null
    foreach (id, p in DungeonCartoon.Stats.people)
        if (p[field] > 0 && (best == null || p[field] > best[field]))
            best = p
    return best
}

function DungeonCartoon::StatsLines()
{
    local st = DungeonCartoon.Stats
    local L = ["~ TAVERN RECORDS ~"]
    // (round 14: short lines - the board's right half is the Marathon's)
    L.append("Time adventuring: " + DungeonCartoon.StatsHoursBoard(st.seconds) + "  (" + st.players + " players, " + st.rounds + " rounds)")
    local won = 0
    foreach (k, v in st.won) won += v
    local slain = 0
    foreach (k, v in st.bosses) slain += v
    L.append("Quests: " + won + "   Bosses slain: " + slain + "   Infected: " + st.infected)
    local hc = DungeonCartoon.StatsTop(st.humanClass), zc = DungeonCartoon.StatsTop(st.zombieClass)
    L.append("Favourite hero: " + ((hc == null) ? "-" : DungeonCartoon.ClassName(hc[0]) + " (" + (hc[2] * 100).tointeger() + "%)"))
    L.append("Favourite monster: " + ((zc == null) ? "-" : DungeonCartoon.ClassName(zc[0]) + " (" + (zc[2] * 100).tointeger() + "%)"))
    local bk = DungeonCartoon.StatsTop(st.bosses)
    L.append("Most slain boss: " + ((bk == null) ? "-" : ((bk[0] in DungeonCartoon.BossTypes) ? DungeonCartoon.BossTypes[bk[0]].name : bk[0]) + " (" + bk[1] + "x)"))
    L.append("FASTEST QUESTS")
    foreach (i, sid in ["1", "2", "3", "4", "5"])   // (round 42: the Infernal Rift too)
    {
        local nm = sid
        foreach (s in DungeonCartoon.StageCfg.stages) if (s.id == sid) nm = s.name
        L.append(nm + ": " + ((sid in st.fastest) ? DungeonCartoon.StatsClock(st.fastest[sid]) + "  (beaten " + st.won[sid] + "x)" : "not yet beaten"))
    }
    local a = DungeonCartoon.StatsBest("seconds"), b = DungeonCartoon.StatsBest("bossDamage"), c = DungeonCartoon.StatsBest("won")
    L.append("Most travelled: " + ((a == null) ? "-" : a.name + " (" + DungeonCartoon.StatsHoursBoard(a.seconds) + ")"))
    L.append("Boss slayer: " + ((b == null) ? "-" : b.name + " (" + ((b.bossDamage < 1000.0) ? "under 1k" : (b.bossDamage / 1000.0).tointeger() + "k") + " dmg)"))
    L.append("Most quests survived: " + ((c == null) ? "-" : c.name + " (" + c.won + ")"))
    return L
}

// (2026-10-16 - the user: "we need to have updated our class pickrate board and maybe we should extend it for zombie classes
// aswell ... compact this further") every class on it - it had room for 18 of the 21 heroes, no monsters: the heroes two to
// a line (how often picked, how often they live to the end of a stage), the monsters three to a line (how often picked),
// most picked first. The board's 20 lines, under 60 letters each (dc_class_line_0 + dc_class_body, chunks of 3).
function DungeonCartoon::ClassSurvivalLines()
{
    local st = DungeonCartoon.Stats
    local pad = function(s, n) { if (s.len() > n) s = s.slice(0, n); while (s.len() < n) s += " "; return s }
    local pct = function(x) { local s = (x < 0.0) ? "-" : (x * 100.0 + 0.5).tointeger() + "%"; while (s.len() < 4) s = " " + s; return s }
    local short = function(role) { local nm = DungeonCartoon.ClassName(role); return (nm.find("Skeleton ") == 0) ? "Sk. " + nm.slice(9) : nm }
    local rowsOf = function(roles, picked)
    {
        local all = 0
        foreach (r in roles)
            if (r in picked)
                all += picked[r]
        local rows = []
        foreach (r in roles)
        {
            local n = (r in picked) ? picked[r] : 0
            local runs = (r in st.classRuns) ? st.classRuns[r] : 0
            local wins = (r in st.classWins) ? st.classWins[r] : 0
            rows.append([short(r), (all > 0) ? n.tofloat() / all : -1.0, (runs > 0) ? wins.tofloat() / runs : -1.0, n])
        }
        rows.sort(function(a, b) { return (b[3] != a[3]) ? b[3] <=> a[3] : a[0] <=> b[0] })
        return rows
    }
    local L = ["~ CLASSES ~", pad("HEROES", 13) + " pick live    " + pad("", 13) + " pick live"]
    local h = rowsOf(DungeonCartoon.HumanRoles, st.humanClass)
    for (local i = 0; i < h.len(); i += 2)
    {
        local line = pad(h[i][0], 13) + " " + pct(h[i][1]) + " " + pct(h[i][2])
        if (i + 1 < h.len())
            line += "    " + pad(h[i + 1][0], 13) + " " + pct(h[i + 1][1]) + " " + pct(h[i + 1][2])
        L.append(line)
    }
    L.append(pad("MONSTERS", 13) + " pick  " + pad("", 13) + " pick  " + pad("", 13) + " pick")
    local z = rowsOf(DungeonCartoon.ZombieRoles, st.zombieClass)
    for (local i = 0; i < z.len(); i += 3)
    {
        local line = ""
        for (local k = i; k < i + 3 && k < z.len(); k++)
            line += ((k > i) ? "  " : "") + pad(z[k][0], 13) + " " + pct(z[k][1])
        L.append(line)
    }
    L.append("pick: share of all picks   live: alive at a stage's end")
    return L
}

// The board's right half: the Marathon - its records, and the run going on now.
function DungeonCartoon::MarathonLines()
{
    local st = DungeonCartoon.Stats
    local m = st.marathon
    local legs = DungeonCartoon.MarathonCfg.legs
    local name = function(id) { foreach (s in DungeonCartoon.StageCfg.stages) if (s.id == id) return s.name; return id }
    local L = ["~ MARATHON ~"]
    L.append("All four stages in one run - the survivors carry on")
    L.append("Runs: " + m.runs + "   Full runs: " + m.full + "   Stages cleared: " + m.cleared)
    L.append("Furthest: " + ((m.best <= 0) ? "no stage cleared yet" : ((m.best >= legs.len()) ? "the whole run" : m.best + " of " + legs.len() + " stages"))
        + ((m.bestSecs > 0.0 && m.best > 0) ? " (" + DungeonCartoon.StatsClock(m.bestSecs) + ")" : ""))
    L.append("Fastest full run: " + ((m.fastest > 0.0) ? DungeonCartoon.StatsClock(m.fastest) : "-"))
    L.append("FASTEST STAGES IN A RUN")
    foreach (id in legs)
        L.append(name(id) + ": " + ((id in m.legs) ? DungeonCartoon.StatsClock(m.legs[id]) : "-"))
    // (round 16: the best runners - each one's furthest run, in stages)
    local runners = []
    foreach (pid, p in st.people)
        if (("mb" in p) && p.mb > 0)
            runners.append(p)
    runners.sort(function(a, b) { return (b.mb != a.mb) ? b.mb <=> a.mb : ((("ms" in b) ? b.ms : 0) <=> (("ms" in a) ? a.ms : 0)) })
    local line = ""
    foreach (i, p in runners)
    {
        if (i >= 3)
            break
        local nm = (p.name.len() > 12) ? p.name.slice(0, 12) : p.name
        line += ((i == 0) ? "" : ", ") + nm + " " + p.mb
    }
    L.append("Best runs: " + ((line == "") ? "-" : line))
    // the run going on now
    local run = ("MarathonRun" in DungeonCartoon) ? DungeonCartoon.MarathonRun : null
    if (DungeonCartoon.MarathonOn() && run != null && !run.over)
    {
        local hum = DungeonCartoon.CountHumansAlive()
        if (run.breakUntil >= 0.0)
            L.append("NOW: resting at the camp - " + run.done.len() + " of " + legs.len() + " cleared, " + DungeonCartoon.StatsFewMany(hum) + " humans")
        else
            L.append("NOW: stage " + (run.leg + 1) + ", " + (((Time() - run.t0) / 300.0).tointeger() * 5) + "+ min in, " + DungeonCartoon.StatsFewMany(hum) + " humans left")   // (round 47: 5 minutes, a few counts - fewer strings)
    }
    else
        L.append("")
    L.append("Last run: " + ((m.last.len() > 0) ? m.last[0] : "-"))
    L.append("Before: " + ((m.last.len() > 1) ? m.last[1] : "-"))
    return L
}

// ---------------------------------------------------------------- the stage summary card (round 45)
// The stage is complete (Stages.nut StageComplete): a card on everyone's screen for StageCardCfg.hold seconds - its
// time, who hit hardest, who healed most, the bosses slain, the fastest room and the humans lost. One message, built
// once a stage (numbers rounded - the string pool).
DungeonCartoon.StageCardCfg <- {
    enabled  = true
    channel  = 1          // (the welcome title's - once a spawn; the hotbar's number there steps aside while it shows)
    y        = 0.30
    hold     = 6.0
    color    = "255 215 0"
    minRoom  = 5.0        // a room passed quicker than this (walked through) isn't the fastest
}

// (Combat.nut HitNumber) a player's hit that landed - a human's counts for the card's top damage
function DungeonCartoon::StatDamage(p, damage)
{
    local sd = DungeonCartoon.SnapRec(p)   // (round 49: a player in this frame's snapshot - its team from there)
    if (damage <= 0.0 || p == null || ((sd != null) ? (!sd.sAlive || sd.sTeam != DC_HUMAN_TEAM)
                                                    : (!p.IsValid() || p.GetClassname() != "player" || p.GetTeam() != DC_HUMAN_TEAM)))
        return
    local sr = DungeonCartoon.StatsRound
    if (!("hits" in sr))
        sr.hits <- {}
    local who = DungeonCartoon.PlayerName(p)
    sr.hits[who] <- ((who in sr.hits) ? sr.hits[who] : 0.0) + damage
}

// (unlockclasses.nut BubbleDamage) a zombie's hit stopped by `by`'s bubble - a save, on the card
function DungeonCartoon::StatSave(by)
{
    if (by == null || !by.IsValid() || by.GetClassname() != "player")
        return
    local sr = DungeonCartoon.StatsRound
    if (!("saves" in sr))
        sr.saves <- {}
    local who = DungeonCartoon.PlayerName(by)
    sr.saves[who] <- ((who in sr.saves) ? sr.saves[who] : 0.0) + 1.0
}

// a number for the card: exact under 100, then 10s, 50s over 1000
function DungeonCartoon::StatsRoundNum(n)
{
    n = (n + 0.5).tointeger()
    if (n >= 1000)
        return ((n + 25) / 50) * 50
    if (n >= 100)
        return ((n + 5) / 10) * 10
    return n
}

// the most of a table (name -> amount): [name, amount] - null: nobody
function DungeonCartoon::StatsTopOf(t)
{
    local best = null
    foreach (who, v in t)
        if (v >= 1.0 && (best == null || v > best[1]))
            best = [who, v]
    return best
}

// The fastest room of this road: from the first human in it to the first in the next (Journey leftAt) - [id, secs]
function DungeonCartoon::StatsFastestRoom()
{
    if (!("Journey" in DungeonCartoon) || DungeonCartoon.Journey == null)
        return null
    local j = DungeonCartoon.Journey
    local st = DungeonCartoon.JourneyCfg.stages[DungeonCartoon.StageId()]
    local best = null
    foreach (i, r in j.chain)
    {
        local prev = (i == 0) ? 0 : j.chain[i - 1]
        if (r == 0 || r == st.safeRoom || !(r in j.leftAt) || !(prev in j.leftAt))
            continue
        local secs = j.leftAt[r] - j.leftAt[prev]
        if (secs >= DungeonCartoon.StageCardCfg.minRoom && (best == null || secs < best[1]))
            best = [r, secs]
    }
    return best
}

// The card's text (null: nothing to show - a stage never set out on)
function DungeonCartoon::StageSummaryText(stage)
{
    local sr = DungeonCartoon.StatsRound
    local list = DungeonCartoon.StageCfg.stages
    local name = (stage in list) ? list[stage].name : DungeonCartoon.StageName()
    local L = [name.toupper() + " CLEARED" + ((sr.sentAt >= 0.0) ? " IN " + DungeonCartoon.StatsClock(Time() - sr.sentAt) : "")]
    local top = DungeonCartoon.StatsTopOf(("hits" in sr) ? sr.hits : {})
    if (top == null)
        top = DungeonCartoon.StatsTopOf(sr.dmg)   // (boss damage - every hit should be in hits)
    if (top != null)
        L.append("Top damage: " + top[0] + " (" + DungeonCartoon.StatsRoundNum(top[1]) + ")")
    local heal = DungeonCartoon.StatsTopOf(sr.heal)
    if (heal != null)
        L.append("Top healer: " + heal[0] + " (" + DungeonCartoon.StatsRoundNum(heal[1]) + ")")
    local save = DungeonCartoon.StatsTopOf(("saves" in sr) ? sr.saves : {})
    if (save != null)
        L.append("Most saves: " + save[0] + " (" + save[1].tointeger() + ")")
    if (sr.slain.len() > 0)
    {
        local names = ""
        foreach (i, k in sr.slain)
            names += ((i == 0) ? "" : ", ") + ((k in DungeonCartoon.BossTypes) ? DungeonCartoon.BossTypes[k].short : k)
        L.append("Bosses slain: " + names)
    }
    local fr = DungeonCartoon.StatsFastestRoom()
    if (fr != null)
    {
        local rooms = DungeonCartoon.JourneyCfg.rooms
        L.append("Fastest room: " + (((fr[0] in rooms) && ("name" in rooms[fr[0]])) ? rooms[fr[0]].name : "Room " + fr[0])
            + " (" + DungeonCartoon.StatsClock(fr[1]) + ")")
    }
    local alive = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
            alive++
    local out = ("setOut" in sr) ? sr.setOut : 0
    local lost = (out > alive) ? out - alive : 0
    if (sr.infected > lost)
        lost = sr.infected
    L.append("Humans lost: " + lost + ((out > 0) ? " of " + out : ""))
    local s = ""
    foreach (i, l in L)
        s += ((i == 0) ? "" : "\n") + l
    return s
}

// Stages.nut StageComplete (stage: its index in StageCfg.stages): the card, once a round
function DungeonCartoon::StageSummary(stage)
{
    local c = DungeonCartoon.StageCardCfg
    local sr = DungeonCartoon.StatsRound
    if (!c.enabled || ("carded" in sr) || stage == 0)
        return false
    sr.carded <- true
    local s = DungeonCartoon.StageSummaryText(stage)
    if (s == null)
        return false
    DungeonCartoon.ScreenText(null, c.channel, s, c.color, -1, c.y, c.hold, 0.3, 1.0)
    return true
}

// ---------------------------------------------------------------- the round's summary (round 16 - the user)
// When a round of a stage ends (round_end): how it went, its time, the rooms cleared, the bosses slain, how many were
// infected, and the three who hurt the bosses most - in chat, for everyone.
function DungeonCartoon::RoundSummary(winner = null)
{
    local sr = DungeonCartoon.StatsRound
    if (sr.told || !("Journey" in DungeonCartoon) || DungeonCartoon.Journey == null)
        return false
    local j = DungeonCartoon.Journey
    if (!DungeonCartoon.JourneyStage() || DungeonCartoon.DevMode() || (j.sentAt <= 0.0 && j.phase != "break"))
        return false   // (the warmup, DEV Mode, a round that never set out)
    sr.told = true
    local p = function(s) { DungeonCartoon.Print(null, DC_PRINT_CHAT, s) }
    local secs = Time() - ((j.sentAt > 0.0) ? j.sentAt : sr.t0)
    local won = (winner != null) ? winner == DC_HUMAN_TEAM : (j.nuked || DungeonCartoon.StageWon)
    local title = DungeonCartoon.MarathonOn() ? "THE MARATHON" : DungeonCartoon.StageName().toupper()
    p("\x07FFD700== ROUND OVER: " + title + " - " + (won ? "\x0766FF66WON" : "\x07FF6666the zombies won") + " \x07FFFFFFafter " + DungeonCartoon.StatsClock(secs) + " \x07FFD700==")
    // the rooms: entered (the safe room and the world map not counted) of this road's
    local st = DungeonCartoon.JourneyCfg.stages[DungeonCartoon.StageId()]
    local entered = 0, total = 0
    foreach (r in j.chain)
        if (r != st.safeRoom && r != 0)
            total++
    foreach (r, v in j.entered)
        if (r != st.safeRoom && r != 0)
            entered++
    local line = "\x07FFFFFFRooms: " + entered + " of " + total + "   Infected: " + sr.infected
    if (sr.slain.len() > 0)
    {
        local names = ""
        foreach (i, k in sr.slain)
            names += ((i == 0) ? "" : ", ") + ((k in DungeonCartoon.BossTypes) ? DungeonCartoon.BossTypes[k].short : k)
        line += "   Slain: " + names
    }
    if (DungeonCartoon.MarathonOn() && ("MarathonRun" in DungeonCartoon) && DungeonCartoon.MarathonRun != null)
        line += "   Marathon: " + DungeonCartoon.MarathonRun.done.len() + " of " + DungeonCartoon.MarathonCfg.legs.len() + " stages"
    p(line)
    local top = []
    foreach (who, d in sr.dmg)
        top.append([who, d])
    if (top.len() > 0)
    {
        top.sort(function(a, b) { return b[1] <=> a[1] })
        local t = ""
        foreach (i, e in top)
        {
            if (i >= 3)
                break
            t += ((i == 0) ? "" : ",  ") + e[0] + " \x07FFD700" + e[1].tointeger() + "\x07FFFFFF"
        }
        p("\x07AAAAAATop boss damage: \x07FFFFFF" + t)
    }
    local mvp = DungeonCartoon.RoundMvp(won)
    if (mvp != null)
        p("\x07FFD700MVP: \x07FFFFFF" + mvp)
    DungeonCartoon.RoundRecap()
    return true
}

// Each player's own round (round 18 - the user), in their chat after the summary: their boss damage, healing,
// infections and the bosses they hit - each against their best round (a new best said so). Their record counts the
// round and keeps the bests.
function DungeonCartoon::RoundRecap()
{
    local sr = DungeonCartoon.StatsRound
    local n = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || DungeonCartoon.IsBot(p) || p.GetTeam() < 2)
            continue
        local k = p.entindex()
        local m = (("me" in sr) && (k in sr.me)) ? sr.me[k] : { dmg = 0.0, heal = 0.0, inf = 0, bosses = [] }
        local r = DungeonCartoon.StatsPerson(p)
        local parts = []
        local part = function(v, best, what) {
            local s = (v + 0.5).tointeger() + " " + what
            if (r == null)
                return s
            if (v > best)
                return s + " \x0766FF66(NEW BEST!)\x07FFFFFF"
            return s + " \x07AAAAAA(best " + (best + 0.5).tointeger() + ")\x07FFFFFF"
        }
        if (m.dmg >= 1.0)
            parts.append(part(m.dmg, (r != null) ? r.bd : 0.0, "boss damage"))
        if (m.heal >= 1.0)
            parts.append(part(m.heal, (r != null) ? r.bh : 0.0, "healed"))
        if (m.inf > 0)
            parts.append(part(m.inf.tofloat(), (r != null) ? r.bi.tofloat() : 0.0, "infected"))
        if (m.bosses.len() > 0)
        {
            local names = ""
            foreach (i, kind in m.bosses)
                names += ((i == 0) ? "" : ", ") + ((kind in DungeonCartoon.BossTypes) ? DungeonCartoon.BossTypes[kind].short : kind)
            parts.append("hit " + names)
        }
        local line = ""
        foreach (i, s in parts)
            line += ((i == 0) ? "" : "   ") + s
        if (line == "")
            line = "\x07AAAAAAno boss damage, healing or infections this round"
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700Your round: \x07FFFFFF" + line)
        if (r != null)
        {
            r.rounds++
            if ("AchRoundOver" in DungeonCartoon)
                DungeonCartoon.AchRoundOver(p)   // (Veteran, the hero aura's rounds - achievements.nut)
            if (m.dmg > r.bd) r.bd = m.dmg
            if (m.heal > r.bh) r.bh = m.heal
            if (m.inf > r.bi) r.bi = m.inf
            r.healed += m.heal
            DungeonCartoon.StatsDirty = true
        }
        n++
    }
    if (DungeonCartoon.StatsDirty && DungeonCartoon.StatsReady())
        DungeonCartoon.StatsSave()
    return n
}

// !dc stats (round 18 - the user): their all-time record - time and rounds played, stages won (by stage), their
// favourite class, boss damage / healing / infections in all and their best round of each, their marathon.
function DungeonCartoon::StatsRecordFor(hPlayer)
{
    if (DungeonCartoon.Stats == null)
        DungeonCartoon.StatsLoad()
    local id = DungeonCartoon.PrefsId(hPlayer)
    local r = (id != null && (id in DungeonCartoon.Stats.people)) ? DungeonCartoon.Stats.people[id] : null
    local p = function(s) { DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, s) }
    if (r == null)
    {
        p("\x07FFD700Your record: \x07FFFFFFnothing yet - it starts with your first round on the map.")
        return false
    }
    DungeonCartoon.StatsPersonFields(r)
    p("\x07FFD700Your record: \x07FFFFFFplayed " + DungeonCartoon.StatsHours(r.seconds) + ", " + r.rounds + " round" + ((r.rounds == 1) ? "" : "s")
        + ", " + r.won + " stage" + ((r.won == 1) ? "" : "s") + " won")
    local wins = ""
    foreach (st in DungeonCartoon.StageCfg.stages)
        if (st.id in DungeonCartoon.JourneyCfg.stages)
            wins += ((wins == "") ? "" : "   ") + st.name + " \x07FFD700" + ((st.id in r.sw) ? r.sw[st.id] : 0) + "\x07FFFFFF"
    if (wins != "")
        p("\x07AAAAAAWins: \x07FFFFFF" + wins)
    local fav = function(team) {
        local best = null, bn = 0
        foreach (role, n in r.cls)
            if (n > bn && (role in DungeonCartoon.Models) && DungeonCartoon.RoleTeam(role) == team)
            {
                best = role
                bn = n
            }
        return best
    }
    local fh = fav(DC_HUMAN_TEAM), fz = fav(DC_ZOMBIE_TEAM)
    if (fh != null || fz != null)
        p("\x07AAAAAAFavourite class: \x07FFFFFF" + ((fh != null) ? DungeonCartoon.ClassName(fh) : "-") + ((fz != null) ? "   \x07AAAAAAas a zombie: \x07FFFFFF" + DungeonCartoon.ClassName(fz) : ""))
    p("\x07AAAAAABoss damage: \x07FFFFFF" + (r.bossDamage + 0.5).tointeger() + " \x07AAAAAA(best round " + (r.bd + 0.5).tointeger() + ")   Healed: \x07FFFFFF"
        + (r.healed + 0.5).tointeger() + " \x07AAAAAA(best " + (r.bh + 0.5).tointeger() + ")   Infected: \x07FFFFFF" + r.inf + " \x07AAAAAA(best " + r.bi + ")")
    if (r.ms > 0)
        p("\x07AAAAAAMarathon: \x07FFFFFFfurthest run " + r.mb + " of " + DungeonCartoon.MarathonCfg.legs.len() + " stages, " + r.ms + " cleared in all \x07AAAAAA(!dc marathon)")
    return true
}

// The round's MVP (round 16b): boss damage, healing done for others, and living to the end of a won stage -
// score = damage + 1.5 x healing (+ survivalBonus). The line's text, or null (nobody did anything).
DungeonCartoon.MvpCfg <- { healWeight = 1.5, survivalBonus = 300.0 }
function DungeonCartoon::RoundMvp(won)
{
    local sr = DungeonCartoon.StatsRound
    local mc = DungeonCartoon.MvpCfg
    local score = {}, alive = {}
    foreach (who, d in sr.dmg) score[who] <- d
    foreach (who, h in sr.heal) score[who] <- ((who in score) ? score[who] : 0.0) + h * mc.healWeight
    if (won)
        for (local q = null; q = Entities.FindByClassname(q, "player"); )
            if (q.IsValid() && q.IsAlive() && q.GetTeam() == DC_HUMAN_TEAM)
            {
                local who = DungeonCartoon.PlayerName(q)
                alive[who] <- true
                if (who in score)
                    score[who] += mc.survivalBonus
            }
    local best = null, bs = 0.0
    foreach (who, v in score)
        if (v > bs)
        {
            bs = v
            best = who
        }
    if (best == null)
        return null
    local parts = []
    if ((best in sr.dmg) && sr.dmg[best] >= 1.0)
        parts.append(sr.dmg[best].tointeger() + " boss damage")
    if ((best in sr.heal) && sr.heal[best] >= 1.0)
        parts.append(sr.heal[best].tointeger() + " healed")
    if (best in alive)
        parts.append("survived")
    local s = best + " ("
    foreach (i, x in parts)
        s += ((i == 0) ? "" : ", ") + x
    return s + ")"
}

// !dc marathon - your own marathon record (and the map's best run)
function DungeonCartoon::MarathonRecordFor(hPlayer)
{
    if (DungeonCartoon.Stats == null)
        DungeonCartoon.StatsLoad()
    local id = DungeonCartoon.PrefsId(hPlayer)
    local m = DungeonCartoon.Stats.marathon
    local r = (id != null && (id in DungeonCartoon.Stats.people)) ? DungeonCartoon.Stats.people[id] : null
    local legs = DungeonCartoon.MarathonCfg.legs.len()
    if (r == null || !("ms" in r) || r.ms <= 0)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07FFA050Your marathon: \x07FFFFFFno stage cleared yet - the admin room's Marathon button starts a run.")
    else
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07FFA050Your marathon: \x07FFFFFFfurthest run " + (("mb" in r) ? r.mb : 0) + " of " + legs + " stages, "
            + r.ms + " stages cleared in all, " + (("mf" in r) ? r.mf : 0) + " full run" + (((("mf" in r) ? r.mf : 0) == 1) ? "" : "s") + ".")
    DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAAThe map's: " + m.runs + " runs, " + m.full + " full" + ((m.fastest > 0.0) ? ", the fastest " + DungeonCartoon.StatsClock(m.fastest) : "") + ".")
}

DC_Keep("BoardShown", {})      // line name -> the text it shows (StatsBoard sends only changes)
DC_Keep("BoardShownEnt", {})   // line name -> the entity it was sent to (re-made every round)

// The playtesters board's lines (playtesters.nut's names, a few to a line)
function DungeonCartoon::TesterLines()
{
    local names = ("Playtesters" in DungeonCartoon) ? DungeonCartoon.Playtesters : []
    local cfg = DungeonCartoon.StatsCfg
    local L = []
    local line = ""
    foreach (i, n in names)
    {
        if (line != "" && line.len() + 7 + n.len() > cfg.testerWidth)
        {
            if (L.len() == cfg.testerLines - 1)
            {
                line += "   ...and " + (names.len() - i) + " more"
                break
            }
            L.append(line)
            line = ""
        }
        line += ((line == "") ? "" : "   -   ") + n
    }
    if (line != "")
        L.append(line)
    return L
}

DC_Keep("BoardSentAt", 0.0)   // when every line was last sent again

// only: just that one of the six boards (round 46 - StatsThink takes them in turn); null: all of them
function DungeonCartoon::StatsBoard(only = null)
{
    // (round 22: the records always on the left - class survival has its own board now)
    if (Time() >= DungeonCartoon.BoardSentAt + DungeonCartoon.StatsCfg.resend || Time() < DungeonCartoon.BoardSentAt)
    {
        DungeonCartoon.BoardSentAt = Time()
        DungeonCartoon.BoardShown.clear()
    }
    // (each board's lines made only when it's its turn)
    local sets = [["dc_stats_line_", function() { return DungeonCartoon.StatsLines() }, DungeonCartoon.StatsCfg.lines],
                  ["dc_marathon_line_", function() { return DungeonCartoon.MarathonLines() }, DungeonCartoon.StatsCfg.marathonLines],
                  ["dc_class_line_", function() { return DungeonCartoon.ClassSurvivalLines() }, DungeonCartoon.StatsCfg.classLines],
                  ["dc_tester_line_", function() { return DungeonCartoon.TesterLines() }, DungeonCartoon.StatsCfg.testerLines],
                  // (round 23: the achievements board - every one and how many have it, its Veterans - achievements.nut)
                  ["dc_ach_line_", function() { return ("AchBoardLines" in DungeonCartoon) ? DungeonCartoon.AchBoardLines() : [] }, DungeonCartoon.StatsCfg.achLines],
                  ["dc_vet_line_", function() { return ("VeteranLines" in DungeonCartoon) ? DungeonCartoon.VeteranLines(DungeonCartoon.StatsCfg.vetLines, 52) : [] }, DungeonCartoon.StatsCfg.vetLines]]   // (round 30: the plaque's gone)
    foreach (k, set in sets)
    {
        if (only != null && k != only)
            continue
        local lines = set[1]()
        local inBody = {}
        if (set[0] in DungeonCartoon.StatsCfg.bodies)
            foreach (b in DungeonCartoon.BoardChunks(set[0]))
            {
                local be = (b[0] in DungeonCartoon.BoardEnts) ? DungeonCartoon.BoardEnts[b[0]] : null
                if (be == null || !be.IsValid())
                {
                    be = Entities.FindByName(null, b[0])
                    DungeonCartoon.BoardEnts[b[0]] <- be
                }
                if (be == null)
                    continue   // (built the old way: its lines below)
                local txt = ""
                for (local i = b[1]; i < b[2]; i++)
                {
                    inBody[i] <- true
                    txt += ((i > b[1]) ? "\n" : "") + ((i < lines.len() && lines[i] != "") ? lines[i] : " ")
                }
                if (txt.len() > 250)
                    txt = txt.slice(0, 250)   // (a point_worldtext's limit - never cut mid-board again: a chunk is a few lines)
                txt = DungeonCartoon.BoardText(b[0], txt)   // (round 47: a new text at most once a minute)
                if ((b[0] in DungeonCartoon.BoardShown) && DungeonCartoon.BoardShown[b[0]] == txt && DungeonCartoon.BoardShownEnt[b[0]] == be)
                    continue
                if (("PoolOk" in DungeonCartoon) && !DungeonCartoon.PoolOk(txt))
                    continue   // (round 47: the string pool's budget - Core.nut PoolOk)
                DungeonCartoon.BoardShown[b[0]] <- txt
                DungeonCartoon.BoardShownEnt[b[0]] <- be
                be.KeyValueFromString("message", txt)
                be.AcceptInput("SetText", txt, null, null)
            }
        for (local i = 0; i < set[2]; i++)
        {
            if (i in inBody)
                continue
            local name = set[0] + i
            local e = (name in DungeonCartoon.BoardEnts) ? DungeonCartoon.BoardEnts[name] : null
            if (e == null || !e.IsValid())
            {
                e = Entities.FindByName(null, name)
                DungeonCartoon.BoardEnts[name] <- e
            }
            if (e == null)
                continue   // (round 47: a line the board's body shows - or one this board doesn't have)
            local msg = (i < lines.len() && lines[i] != "") ? lines[i] : " "
            msg = DungeonCartoon.BoardText(set[0] + i, msg)   // (round 47: a new text at most once a minute)
            // (only when it changed - or once a minute: every new text sent is kept in the server's game string pool
            // until the map changes; the same one again adds nothing)
            local key = set[0] + i
            if ((key in DungeonCartoon.BoardShown) && DungeonCartoon.BoardShown[key] == msg && DungeonCartoon.BoardShownEnt[key] == e)
                continue
            if (("PoolOk" in DungeonCartoon) && !DungeonCartoon.PoolOk(msg))
                continue   // (round 47: the string pool's budget - Core.nut PoolOk)
            DungeonCartoon.BoardShown[key] <- msg
            DungeonCartoon.BoardShownEnt[key] <- e
            // (its keyvalue - and its input, which reaches the players' screens after it's spawned)
            e.KeyValueFromString("message", msg)
            e.AcceptInput("SetText", msg, null, null)
        }
    }
}

// (round 47 - the string pool) a count on a board: exact to 10, then 10+ 20+ 30+ 40+ 50+
function DungeonCartoon::StatsFewMany(n)
{
    return (n <= 10) ? n.tostring() : (n / 10 * 10) + "+"
}

// (round 47 - the string pool) the text a board chunk / line may show now: `txt` - or, if what it shows changed less than
// minChange ago, still that (one new text a minute at most)
DC_Keep("BoardChangedAt", {})   // name -> when it last took a new text
DC_Keep("BoardLastText", {})    // name -> that text
function DungeonCartoon::BoardText(key, txt)
{
    local now = Time()
    if ((key in DungeonCartoon.BoardLastText) && DungeonCartoon.BoardLastText[key] != txt && (key in DungeonCartoon.BoardChangedAt)
        && now - DungeonCartoon.BoardChangedAt[key] < DungeonCartoon.StatsCfg.minChange && now >= DungeonCartoon.BoardChangedAt[key])
        return DungeonCartoon.BoardLastText[key]
    if (!(key in DungeonCartoon.BoardLastText) || DungeonCartoon.BoardLastText[key] != txt)
    {
        DungeonCartoon.BoardLastText[key] <- txt
        DungeonCartoon.BoardChangedAt[key] <- now
    }
    return txt
}

// (round 47) a board's bodies as their chunks: [name_k, from, to) - boardChunk lines each
DC_Keep("BoardChunkCache", {})
function DungeonCartoon::BoardChunks(prefix)
{
    if (prefix in DungeonCartoon.BoardChunkCache)
        return DungeonCartoon.BoardChunkCache[prefix]
    local out = []
    local per = DungeonCartoon.StatsCfg.boardChunk
    foreach (b in DungeonCartoon.StatsCfg.bodies[prefix])
        for (local k = 0; b[1] + k * per < b[2]; k++)
        {
            local from = b[1] + k * per
            local to = from + per
            out.append([b[0] + "_" + k, from, (to < b[2]) ? to : b[2]])
        }
    DungeonCartoon.BoardChunkCache[prefix] <- out
    return out
}

::DC_StatsReset <- function()
{
    DungeonCartoon.Stats = DungeonCartoon.StatsFresh()
    DungeonCartoon.StatsSeen = {}
    DungeonCartoon.StatsSave()
    DungeonCartoon.StatsBoard()
}
