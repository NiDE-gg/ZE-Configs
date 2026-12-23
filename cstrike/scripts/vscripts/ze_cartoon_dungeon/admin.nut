// =============================================================================
// Admin.nut - the admin button and chat commands. Included by MapManager.nut.
//
// Same idea as Pasas' level_system.nut: pressing the admin button (hidden in
// an admin room in the map) gives whoever pressed it admin access to this
// map's commands for the rest of the session - every round until the map
// changes, even if they reconnect (it's kept by SteamID). Pressing it again
// just shows the commands.
//
// Hammer: a func_button (or trigger) with the output
//     OnPressed  ->  mapmanager  ->  CallScriptFunction  ->  DC_GrantAdmin
// (from a trigger: OnStartTouch instead of OnPressed). It has to be pressed
// in the map - that's how the script knows WHO gets access.
//
// Then in chat - all of them start with !dc:
//     !dc                        the list of commands (short pages: !dc help players|round|switches|sound|testing)
//     !dc status                 what's on and off right now
//     !dc camera on|off          third-person camera for everyone
//     !dc classes on|off         !dc class choosing (off = random classes)
//     !dc movement on|off        every class's movement add-on
//     !dc sounds on|off          ability sounds
//     !dc grapple on|off         grapple zones
//     !dc deathanim on|off       the death animation when a human is infected
//     !dc infectmsg on|off       the "INFECTED  Bob the Knight" chat line
//     !dc saving on|off          saving players' settings between sessions
//     !dc skin red|blue          the zombie team's skin
//     !dc hitboxes on|off        draw attack hitboxes (testing)
//     !dc push on|off            human hits throwing zombies back
//     !dc camdebug               camera numbers in your console (testing)
//     !dc cammode viewcontrol|observer   the map's camera, or the engine's own third person (voice chat at full volume)
//     !dc atksnd all|near|self   who hears the left click's swing + hit sounds (everyone in range / close by / the attacker)
//     !dc settings               send the map settings again (weapon rules, round time, ZR class)
//     !dc boss unarmed|onehand|dual|frost|knight|clanker   a boss rises in front of you - !dc boss kill removes them
//     !dc secret lich|witch|wyrm|mimic|hollow|broodmother   (round 47) the next secret boss is that one - !dc secret off
//     !dc zombiepowers on|off    zombies' class powers (sealed automatically while a boss lives)
//     !dc stage                  which stage is being played (Stages.nut)
//     !dc stage warmup|1|2|next|reset [now]   the next round plays that stage ("now": restart the round)
//     !dc killskeletons          remove every necromancer skeleton
//     !dc skelhud up|down        move the necromancer's skeleton status
//     !dc setclass <player> <class>   put a player in a class right now (ignores limits)
//     !dc limit                  how many of each class a team can have
//     !dc limit <class> <n|none> change it (e.g. !dc limit mage 3, !dc limit knight none) - kept every round
//     !dc limit reset            every class back to its own limit
//     !dc admin <player>         give another player admin access too
//     !dc admins                 who has admin access
// <player> is any part of their name.
// =============================================================================

DC_Keep("Admins", {}) // SteamID (or "#userid" without one) -> their name when they got it

function DungeonCartoon::AdminKey(hPlayer)
{
    local id = DungeonCartoon.SteamIdOf(hPlayer)
    return (id != "" && id != "BOT") ? id : "#" + NetProps.GetPropInt(hPlayer, "m_iUserID")
}

function DungeonCartoon::IsAdmin(hPlayer)
{
    return hPlayer != null && hPlayer.IsValid() && (DungeonCartoon.AdminKey(hPlayer) in DungeonCartoon.Admins)
}

function DungeonCartoon::GrantAdmin(hPlayer, by = null)
{
    local key = DungeonCartoon.AdminKey(hPlayer)
    if (key in DungeonCartoon.Admins)
    {
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x079ce1fc[ADMIN] You already have admin access for this session.")
    }
    else
    {
        DungeonCartoon.Admins[key] <- DungeonCartoon.PlayerName(hPlayer)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x0700ff00[ADMIN] You have admin access to this map for the rest of the session"
            + ((by != null) ? " (given by " + DungeonCartoon.PlayerName(by) + ")." : "."))
    }
    DungeonCartoon.AdminHelp(hPlayer)
}

// The button's output (see the header). `activator` is whoever pressed it.
::DC_GrantAdmin <- function()
{
    local h = null
    try { h = activator } catch (e) { h = null }
    if (h == null || !h.IsValid() || h.GetClassname() != "player")
        return
    DungeonCartoon.GrantAdmin(h)
}

// The admin room's buttons (the map's generator builds them - claude_tools/tavern.py): mapmanager RunScriptCode
// DC_AdminDo(n) - 0-4: the next round's stage (0 Warmup), 10 restart the round, 11 music on/off, 12 zombie powers
// on/off, 13 class choice on/off, 14 kill the boss. Anyone who presses them - the room is sealed, only noclip gets
// you in (round 12, the user); "Become admin" (DC_GrantAdmin) is for the !dc chat commands, anywhere in the map.
// A stage button restarts the round straight away (mp_restartgame 1: a second later) into that stage.
// (No way to wipe the Tavern's records in game - round 12, the user: they're the server's. DC_StatsReset stays for the
// server's own console: script DC_StatsReset())
::DC_AdminDo <- function(what)
{
    local h = null
    try { h = activator } catch (e) { h = null }
    if (h == null || !h.IsValid() || h.GetClassname() != "player")
        return
    local d = DungeonCartoon
    local say = null
    what = what.tointeger()
    if (what >= 0 && what < d.StageCfg.stages.len())
    {
        local n = what
        d.StageSet(n, true)
        say = d.StageCfg.stages[n].name + " - the round restarts"
    }
    else if (what == 10) { d.StageSet(d.Stage, true); say = "Round restarted" }
    else if (what == 11) { d.SetMusic(!d.MusicCfg.enabled); say = "Music " + (d.MusicCfg.enabled ? "ON" : "OFF") }
    else if (what == 12) { d.SetZombiePowers(!d.ZombiePowers); say = "Zombie powers " + (d.ZombiePowers ? "ON" : "OFF") }
    else if (what == 13) { if (d.ClassCfg.enabled) ::DC_ClassPickOff(); else ::DC_ClassPickOn(); say = "Class choice " + (d.ClassCfg.enabled ? "ON" : "OFF") }
    else if (what == 14) { d.KillBosses(); say = "Bosses killed" }
    else if (what == 16) { d.SetWarnBright(!d.WarnBright); say = "Bright warnings " + (d.WarnBright ? "ON - bigger rings with a yellow edge" : "OFF") }
    else if (what == 17) { d.FFSwitch(!d.FFMode); say = "Final Fantasy mode " + (d.FFMode ? "ON" : "OFF") }   // (round 41)
    else if (what == 18) { d.LOTRSwitch(!d.LOTRMode); say = "Lord of the Rings mode " + (d.LOTRMode ? "ON" : "OFF") }   // (round 47)
    if (say != null)
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + say + " \x07AAAAAA(" + d.PlayerName(h) + ")")
}

// (round 47 - the user: "make the admin commands easier to read when prompted in chat") short pages instead of one wall:
// !dc help = the index, !dc help <page> (or just !dc <page>) = that page - one command a line, what it does in grey.
// [command, what it does]; a page fits the chat's few lines.
DungeonCartoon.AdminHelpPages <- {
    players = ["Players  (<player> = part of a name, or #userid)", [
        ["setclass <player> <class>", "force a class now - mode ones too (cloud, sephiroth, gandalf, balrog...)"],
        ["restrict <player>", "troll: default class (this map)"],
        ["unrestrict <player>", "lift it"],
        ["restricted", "who is restricted"],
        ["limit [<class> <n|none|block|unblock>|reset]", "class limits - block: nobody may pick it"],
        ["admin <player>", "give admin  -  !dc admins: list"],
    ]]
    round = ["Round & stages", [
        ["stage [<id>|next|reset] [now]", "next stage"],
        ["kb <0.25-4>|reset", "human knockback (1 = normal)"],
        ["knives [on|off|<role|class> <n>]", "knife hits that turn a human"],
        ["portal [on|off|time <s>|kb <0-1>|test [s]]", "zombies hard to push after a portal - test: every zombie, now"],
        ["rooms [<stage> <n>|all <n>|gap <n>|forest on|off|reset]", "rooms per stage, next round - forest: the outdoor rooms"],
        ["zombiepowers on|off", "zombie class powers"],
        ["secret <boss> [next]|off", "next: the very next room"],
        ["boss <name>|kill", "spawn a boss here / remove"],
        ["settings", "send the server settings again"],
    ]]
    switches = ["Switches - on|off, for everyone", [
        ["camera/classes/movement", "3rd person, class menu, moves"],
        ["grapple/push/npcs/marks", "hooks, knockback, NPCs, rings"],
        ["deathanim/infectmsg/saving", "infect anim + chat, saving"],
        ["tips/callouts", "tips, boss callouts"],
        ["skin red|blue", "zombie team skin"],
        ["warnings bright|normal", "bigger warning rings"],
        ["status", "what's on / off now"],
    ]]
    sound = ["Sound, music & camera", [
        ["sounds on|off", "ability sounds"],
        ["atksnd all|near|self", "who hears swings + hits"],
        ["music on|off", "music + ambience, for everyone"],
        ["cammode viewcontrol|observer", "observer: full voice"],
        ["cutscene on|off|reset", "boss films"],
        ["letterbox on|off", "the films' black bars"],
        ["tour new|old|play", "the Warmup's Tavern tour"],
        ["camfloor <ms>", "camera ping floor (0-50)"],
        ["farz <2000-20000>|off|reset", "draw distance (low-end PCs)"],
        ["specview on|off", "players can be spectated"],
    ]]
    testing = ["Testing", [
        ["goto <room|1-4|boss|tavern|kind>", "teleport"],
        ["skiproom  -  hold", "next room / finish the hold"],
        ["god  -  heal [all]", "no damage / full health"],
        ["edicts  -  hitboxes on|off", "entity count / boxes"],
        ["perf", "script state - run twice: what grew"],
        ["giveach|takeach <id|all|list>", "achievements"],
        ["givegold|takegold <n> [<player>|all]  -  unbuy", "gold / the shop's classes back"],
        ["killskeletons  -  skelhud up|down", "skeletons"],
        ["reload  -  stage dev  -  bossdebug  -  camdebug", ""],
    ]]
}
DungeonCartoon.AdminHelpOrder <- ["players", "round", "switches", "sound", "testing"]

function DungeonCartoon::AdminHelp(hPlayer, page = null)
{
    local p = function(s) { DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, s) }
    local pages = DungeonCartoon.AdminHelpPages
    page = DungeonCartoon.AdminPageName(page)
    if (page != null)
    {
        local num = DungeonCartoon.AdminHelpOrder.find(page) + 1
        p("\x07FFD700[ADMIN] " + num + ". " + pages[page][0])
        foreach (c in pages[page][1])
            DungeonCartoon.PrintEntry(hPlayer, "!dc " + c[0], c[1])
        return
    }
    p("\x07FFD700[ADMIN] Admin commands - type \x07FFFFFF!dc help 1-5\x07FFD700:")
    local blurb = { players = "classes, restrict trolls, limits, admins", round = "stages, knockback, powers, secret bosses",
                    switches = "map features on / off for everyone", sound = "sounds, music, camera, cutscenes",
                    testing = "goto, god, skip room, edicts, achievements" }
    foreach (i, name in DungeonCartoon.AdminHelpOrder)
        DungeonCartoon.PrintEntry(hPlayer, "  " + (i + 1) + "  " + name, blurb[name])
    p("\x07AAAAAAQuick: \x07FFFFFF!dc status\x07AAAAAA  -  your player help: \x07FFFFFF!dc help me")
}

// "3" or "round" -> "round"; null: not a page
function DungeonCartoon::AdminPageName(page)
{
    if (page == null || page == "")
        return null
    if (page in DungeonCartoon.AdminHelpPages)
        return page
    local order = DungeonCartoon.AdminHelpOrder
    if (page.len() == 1 && page[0] >= '1' && page[0] <= '9')
    {
        local n = page[0] - '1'
        return (n < order.len()) ? order[n] : null
    }
    return null
}

// ---------------------------------------------------------------- testing shortcuts (round 17 - the user: check a late
// room or a boss in seconds instead of playing up to it). Admins / DEV Mode, like every !dc command.
DC_Keep("GodMode", {})   // entindex -> true: !dc god - takes no damage (so no infection either) - kept across rounds

// (the damage hook - MapManager.nut) true: it was stopped
function DungeonCartoon::GodDamage(dt)
{
    local victim = ("const_entity" in dt) ? dt.const_entity : null
    if (victim == null || !victim.IsValid() || !victim.IsPlayer() || !(victim.entindex() in DungeonCartoon.GodMode))
        return false
    dt.damage = 0
    dt.attacker = null
    dt.early_out <- true
    return true
}

// ---------------------------------------------------------------- !dc restrict (round 47 - the user)
// A player who trolls with the special classes: marked by an admin, they're only ever the team's default class, on both
// teams. Kept by SteamID in the scripts' memory - a rejoin keeps it, a new map (or the map loaded again) starts clean.
// (Only by a confirmed SteamID - the scripts critic: a slot-number key for a not-yet-confirmed one stuck to the slot, not
// the person: lost when Steam confirmed them, put on whoever took the slot next.)
DC_Keep("Restricted", {})   // SteamID -> the name they had when marked

function DungeonCartoon::RestrictKey(p)
{
    local id = DungeonCartoon.SteamIdOf(p)
    return (id == "" || id == "BOT" || id.find("PENDING") != null || id.find("UNKNOWN") != null || id.find("LAN") != null) ? null : id
}

function DungeonCartoon::IsRestricted(p)
{
    if (p == null || !p.IsValid())
        return false
    local key = DungeonCartoon.RestrictKey(p)
    return key != null && (key in DungeonCartoon.Restricted)
}

// SetupPlayer's class, for a marked player: their team's default (kept if it's one of the defaults already)
function DungeonCartoon::RestrictedRole(p, role)
{
    if (!DungeonCartoon.IsRestricted(p) || !(role in DungeonCartoon.Models))
        return role
    local team = DungeonCartoon.RoleTeam(role)
    if (DungeonCartoon.DefaultRolesFor(team).find(role) != null)
        return role
    return DungeonCartoon.DefaultRoleFor(team)
}

function DungeonCartoon::ForgetGod(idx)
{
    if (idx in DungeonCartoon.GodMode)
        delete DungeonCartoon.GodMode[idx]
}

// The room the humans are furthest on in (its chain), 0: none yet (the world map).
function DungeonCartoon::RoomFurthest()
{
    local j = DungeonCartoon.Journey
    local cur = 0
    foreach (id in j.chain)
        if (id in j.entered)
            cur = id
    return cur
}

// !dc skiproom: every living human to the next room (it counts as entered - its music, title, boss, gate), the
// zombies to the one the humans just left (not on top of them). null: nowhere to go.
function DungeonCartoon::SkipRoom()
{
    local j = DungeonCartoon.Journey
    if (!DungeonCartoon.JourneyOn() || j.phase == "lobby" || j.phase == "invasion" || j.phase == "break")
        return null
    local cur = DungeonCartoon.RoomFurthest()
    local next = DungeonCartoon.RoomAfter(cur)
    if (next == null)
        return null
    local zombies = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive())
            continue
        if (p.GetTeam() == DC_HUMAN_TEAM)
            DungeonCartoon.RoomSend(p, next)
        else if (p.GetTeam() == DC_ZOMBIE_TEAM)
            zombies.append(p)
    }
    if (!(next in j.entered))
        DungeonCartoon.RoomEnter(next)
    foreach (p in zombies)
    {
        if (cur > 0)
            DungeonCartoon.RoomSend(p, cur)
        else if (DungeonCartoon.StageDests(j.spot).len() > 0)
            DungeonCartoon.StageSendTo(p, DungeonCartoon.StageDests(j.spot), 0)
    }
    return next
}

// !dc hold: every hold counting down ends now (its relay fires - the gate opens). How many.
function DungeonCartoon::HoldFinishAll()
{
    local n = 0
    foreach (k, h in DungeonCartoon.Holds)
        if (!h.done)
        {
            DungeonCartoon.HoldDone(h)
            n++
        }
    return n
}

// !dc heal [all]: back to full health (a zombie too).
function DungeonCartoon::HealFull(p)
{
    if (p == null || !p.IsValid() || !p.IsAlive())
        return false
    local data = DungeonCartoon.RecordOf(p)
    local mx = (data != null) ? DungeonCartoon.MaxHealthOf(data) : 100.0
    if (p.GetHealth() < mx)
        p.SetHealth(mx.tointeger())
    return true
}

// ---------------------------------------------------------------- !dc stuck (QoL round, 2026-10-09 - suggested twice
// before, and the new rooms' props have never been walked in game): a player wedged in a room's props asks to go back
// to the room's way in. Not an escape: it waits StuckCfg.delay seconds first and is called off if they're hurt in that
// time or an enemy comes close; then a cooldown. Everyone (both teams) - it's in the players' own commands.
DungeonCartoon.StuckCfg <- {
    delay     = 3.0     // seconds standing it out before they're moved
    cooldown  = 45.0    // before the next one
    enemyNear = 500.0   // not with an enemy this close (at the start, nor when it happens)
}
DC_EveryRound(function() { DungeonCartoon.StuckNext <- {}; DungeonCartoon.StuckPending <- {} }) // entindex -> when / { hp, team }

// An enemy (living, the other team) within StuckCfg.enemyNear of p?
function DungeonCartoon::StuckEnemyNear(p)
{
    local foe = (p.GetTeam() == DC_HUMAN_TEAM) ? DC_ZOMBIE_TEAM : DC_HUMAN_TEAM
    for (local e = null; e = Entities.FindByClassnameWithin(e, "player", p.GetOrigin(), DungeonCartoon.StuckCfg.enemyNear); )
        if (e != p && e.IsValid() && e.IsAlive() && e.GetTeam() == foe)
            return true
    return false
}

// Where p goes: a function that sends them (true: sent), or a string - why not.
function DungeonCartoon::StuckDest(p)
{
    local d = DungeonCartoon
    local j = d.Journey
    if (j.phase == "invasion" || j.phase == "break")
        return "Not now - you're about to be moved anyway"
    if (!d.JourneyOn() || j.phase == "lobby")
        return function() { return d.DevGoto(p, "tavern") }   // (the Tavern: their team's spawn points)
    local r = d.RoomOf(p)
    if (r != null && r > 0)
        return function() { return d.RoomSend(p, r) }
    // (out on the world map: where the team last was, or the stage's start)
    local spots = (j.spot != null) ? d.StageDests(j.spot) : []
    if (spots.len() == 0)
        spots = d.StageDests(d.JourneyCfg.startPrefix + d.StageId())
    if (spots.len() == 0)
        return "Nowhere to send you from here"
    return function() { d.StageSendTo(p, spots, RandomInt(0, spots.len() - 1)); return true }
}

function DungeonCartoon::StuckStart(p)
{
    local d = DungeonCartoon
    local c = d.StuckCfg
    local k = p.entindex()
    local no = function(s) { d.Print(p, DC_PRINT_CHAT, "\x07FF6666!dc stuck: \x07FFFFFF" + s) }
    if (!p.IsAlive() || (p.GetTeam() != DC_HUMAN_TEAM && p.GetTeam() != DC_ZOMBIE_TEAM))
        return no("only while you're alive and playing")
    if (k in d.StuckPending)
        return no("already on its way - stand still")
    if ((k in d.StuckNext) && Time() < d.StuckNext[k])
        return no("again in " + (d.StuckNext[k] - Time() + 0.99).tointeger() + "s")
    if (d.StuckEnemyNear(p))
        return no("not with " + ((p.GetTeam() == DC_HUMAN_TEAM) ? "a zombie" : "a human") + " this close")
    local dest = d.StuckDest(p)
    if (typeof dest == "string")
        return no(dest)
    d.StuckPending[k] <- { hp = p.GetHealth(), team = p.GetTeam() }
    d.CenterMsg(p, "Unsticking in " + c.delay.tointeger() + "s - don't get hit", c.delay)
    d.Later(c.delay, function() { DungeonCartoon.StuckFinish(p, k) })
}

function DungeonCartoon::StuckFinish(p, k)
{
    local d = DungeonCartoon
    if (!(k in d.StuckPending))
        return   // (a new round wiped it)
    local s = d.StuckPending[k]
    delete d.StuckPending[k]
    if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != s.team)
        return
    local why = (p.GetHealth() < s.hp) ? "you were hit" : (d.StuckEnemyNear(p) ? "an enemy came close" : null)
    local dest = (why == null) ? d.StuckDest(p) : null
    if (typeof dest == "string")
        why = dest
    if (why != null)
    {
        d.CenterMsg(p, "Unstuck called off - " + why, 2.0)
        return
    }
    if (dest())
    {
        d.StuckNext[k] <- Time() + d.StuckCfg.cooldown
        d.CenterMsg(p, "Unstuck - back at the way in", 2.0)
    }
}

// ---------------------------------------------------------------- !dc edicts (QoL round): the live entity count, for a
// full-server test - running out of edicts (2048) is the map's real crash risk. Server-only entities (logic_relay...)
// have no edict: counted apart. (A freed edict can't be reused for a second, so a burst can need more than this.)
function DungeonCartoon::EdictReport(hp)
{
    local d = DungeonCartoon
    local used = 0, top = 0, logical = 0, by = {}, models = {}, names = {}
    for (local e = Entities.First(); e != null; e = Entities.Next(e))
    {
        local i = e.entindex()
        local cn = e.GetClassname()
        if (i <= 0 && cn != "worldspawn")
        {
            logical++
            continue
        }
        used++
        if (i > top)
            top = i
        by[cn] <- ((cn in by) ? by[cn] : 0) + 1
        // (2026-12-22 hotfix - the edicts at the Demon Lord) which models and names: what's piling up
        if (cn.find("prop_") == 0 || cn == "env_sprite")
        {
            local m = e.GetModelName()
            local sl = m.find("/")
            while (sl != null) { m = m.slice(sl + 1); sl = m.find("/") }
            m = cn + " " + m
            models[m] <- ((m in models) ? models[m] : 0) + 1
        }
        local nm = e.GetName()
        if (nm == "")
            nm = "(unnamed " + cn + ")"
        else
        {
            // a name's number part off (dc_room_12_in -> dc_room_#_in): one line a kind
            local out = "", dig = false
            foreach (ch in nm)
            {
                if (ch >= '0' && ch <= '9') { if (!dig) out += "#"; dig = true }
                else { out += ch.tochar(); dig = false }
            }
            nm = out
        }
        names[nm] <- ((nm in names) ? names[nm] : 0) + 1
    }
    local topOf = function(t, k) {
        local l = []
        foreach (x, n in t)
            l.append([n, x])
        l.sort(function(a, b) { return b[0] - a[0] })
        local s = ""
        foreach (i, x in l)
        {
            if (i >= k)
                break
            s += ((i > 0) ? ", " : "") + x[1] + " " + x[0]
        }
        return s
    }
    printl("[DC] !dc edicts: " + used + " in use, highest #" + top + " (estimate " + (("EdictCount" in d) ? d.EdictCount : -1)
        + ", cosmetics held back: " + (("EdictsHigh" in d) && d.EdictsHigh) + ")")
    printl("[DC]   classes: " + topOf(by, 30))
    printl("[DC]   models: " + topOf(models, 30))
    printl("[DC]   names: " + topOf(names, 30))
    local list = []
    foreach (cn, n in by)
        list.append([n, cn])
    list.sort(function(a, b) { return b[0] - a[0] })
    local most = ""
    foreach (i, x in list)
    {
        if (i >= 8)
            break
        most += ((i > 0) ? ", " : "") + x[1] + " " + x[0]
    }
    local col = (top >= 1800) ? "\x07FF4444" : ((top >= 1500) ? "\x07FFAA00" : "\x0766FF66")
    d.Print(hp, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFEdicts: " + col + used + "\x07FFFFFF in use, highest #" + col + top
        + "\x07FFFFFF of 2048 \x07AAAAAA(+" + logical + " server-only entities)")
    d.Print(hp, DC_PRINT_CHAT, "\x07AAAAAAMost: \x07FFFFFF" + most)
    d.Print(hp, DC_PRINT_CHAT, "\x07AAAAAAModels: \x07FFFFFF" + topOf(models, 6))
    d.Print(hp, DC_PRINT_CHAT, "\x07AAAAAANames: \x07FFFFFF" + topOf(names, 6) + " \x07AAAAAA(all of it: the server console)")
}

// ---------------------------------------------------------------- !dc goto <room kind> (QoL round): the next room of
// that kind - forge, magma, overlook, fallbridge, lavarise, boulder, gauntlet, collapse, icehall, pendulum, flood, lava (any lava room), ... - this round's road first, then
// the stage's, then any. Asked again: the one after. false: no room of that kind (DevGoto has the other places).
DC_Keep("GotoKindN", {})   // kind -> how many times it was asked (which one is next)

function DungeonCartoon::GotoKind(p, w)
{
    local d = DungeonCartoon
    local rooms = d.JourneyCfg.rooms
    local is = function(r) { return (("kind" in r) && r.kind == w) || (("setpiece" in r) && r.setpiece == w) || (w == "lava" && ("lava" in r)) }
    local pick = []
    foreach (id in d.Journey.chain)
        if ((id in rooms) && is(rooms[id]))
            pick.append(id)
    if (pick.len() == 0)
    {
        local st = d.StageId(), all = []
        foreach (id, r in rooms)
            if (is(r))
            {
                if (("stage" in r) && r.stage == st)
                    pick.append(id)
                all.append(id)
            }
        if (pick.len() == 0)
            pick = all
        pick.sort()
    }
    if (pick.len() == 0)
        return false
    local n = (w in d.GotoKindN) ? d.GotoKindN[w] : 0
    d.GotoKindN[w] <- n + 1
    return d.DevGotoRoom(p, pick[n % pick.len()])   // (round 47: its set piece going too - journey.nut)
}

function DungeonCartoon::OnOff(b) { return b ? "\x0766FF66ON\x07FFFFFF" : "\x07FF6666OFF\x07FFFFFF" }

function DungeonCartoon::AdminStatus(hPlayer)
{
    local d = DungeonCartoon
    d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFcamera " + d.OnOff(d.CameraOn) + "  classes " + d.OnOff(d.ClassCfg.enabled)
        + "  movement " + d.OnOff(d.MovementOn) + "  sounds " + d.OnOff(d.SoundCfg.enabled) + "  grapple " + d.OnOff(d.GrappleCfg.enabled))
    d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFFFFFdeathanim " + d.OnOff(d.DeathCfg.enabled) + "  infectmsg " + d.OnOff(d.InfectionMsgCfg.enabled)
        + "  saving " + d.OnOff(d.PrefsCfg.enabled) + "  hitboxes " + d.OnOff(d.DebugDraw)
        + "  skin " + ((d.ZombieSkin == DC_SKIN_DEFAULT) ? "red" : "blue"))
}

// Players whose name contains `part` (lowercase).
function DungeonCartoon::FindPlayersByName(part)
{
    local out = []
    for (local h = null; h = Entities.FindByClassname(h, "player"); )
    {
        if (h.IsValid() && DungeonCartoon.PlayerName(h).tolower().find(part) != null)
            out.append(h)
    }
    return out
}

// One player from a name part, or null (and the admin is told why).
function DungeonCartoon::AdminPickPlayer(hAdmin, part)
{
    // (round 47 - the scripts critic: two players with the same name couldn't be picked at all) "#<userid>" picks exactly one
    if (part.len() > 1 && part[0] == '#')
    {
        local uid = null
        try { uid = part.slice(1).tointeger() } catch (e) { uid = null }
        local h = (uid != null) ? GetPlayerFromUserID(uid) : null
        if (h != null && h.IsValid())
            return h
        DungeonCartoon.Print(hAdmin, DC_PRINT_CHAT, "\x07FF6666[ADMIN] No player with userid " + part + ".")
        return null
    }
    local found = DungeonCartoon.FindPlayersByName(part)
    if (found.len() == 1)
        return found[0]

    if (found.len() == 0)
        DungeonCartoon.Print(hAdmin, DC_PRINT_CHAT, "\x07FF6666[ADMIN] No player with '" + part + "' in their name.")
    else
    {
        local names = ""
        foreach (i, h in found)
            names += (i ? ", " : "") + DungeonCartoon.PlayerName(h) + " #" + NetProps.GetPropInt(h, "m_iUserID")
        DungeonCartoon.Print(hAdmin, DC_PRINT_CHAT, "\x07FF6666[ADMIN] '" + part + "' matches " + found.len() + " players (" + names + ") - type more of the name, or #userid.")
    }
    return null
}

// words: what came after "!dc" (lowercase).
// ---------------------------------------------------------------- !dc <word> (round 19 - the user)
// Every chat command is "!dc <word>". The players' own (below) for everyone; any other word is an admin command
// (OnAdminCommand - admins / DEV Mode). Four words are both: on their own they're the player's own switch
// ("!dc music": your music), with on/off after them an admin's for the server ("!dc music off").
DungeonCartoon.PlayerCommands <- ["help", "class", "camera", "shoulder", "swap", "stats", "marathon", "callouts", "numbers", "tips", "music",
                                  "mode", "follow", "hunt", "guard", "resetsettings", "achievements", "ach", "skin", "trail", "glow", "hotbar",
                                  "stuck", "hud", "info", "skip"]   // (b1: info - your class's info board, as Shift + R; skip - the Warmup's vote)
DungeonCartoon.SharedCommands <- ["camera", "music", "tips", "callouts"]   // (also the admins' on|off switches)

function DungeonCartoon::OnDcCommand(hp, words, userid = null)
{
    local d = DungeonCartoon
    local cmd = (words.len() > 0) ? words[0] : "help"
    local admin = d.IsAdmin(hp) || d.DevMode()
    if (admin && words.len() > 1 && d.SharedCommands.find(cmd) != null)
        return d.OnAdminCommand(hp, words)   // ("!dc music off" - the server's)
    if (admin && cmd == "skin" && words.len() > 1 && (words[1] == "red" || words[1] == "blue"))
        return d.OnAdminCommand(hp, words)   // (the zombies' red / blue - not a player's skin set)
    if (d.PlayerCommands.find(cmd) == null)
    {
        if (admin)
            return d.OnAdminCommand(hp, words)
        d.Print(hp, DC_PRINT_CHAT, "\x07FF6666Not one of your commands: \x07FFFFFF!dc " + ((cmd.len() > 20) ? cmd.slice(0, 20) : cmd) + " \x07AAAAAA- \x07FFFFFF!dc help\x07AAAAAA lists yours (the COMMANDS board in the Tavern too). Admin commands: the admin button first.")
        return
    }
    local idx = d.FindPlayerIdx(userid, hp)
    local data = (idx != null && (idx in d.Players)) ? d.Players[idx] : null
    if (cmd == "help")
    {
        local sub = (words.len() > 1) ? words[1] : ""
        if (admin && d.AdminPageName(sub) != null)
            return d.AdminHelp(hp, sub)   // (round 47: one page - by name or number)
        if (sub == "game")
            return d.ShowHelp(hp)         // (round 47: the welcome + their class's buttons)
        if (admin && sub != "me")
            return d.AdminHelp(hp)        // (round 47: an admin's !dc help - the index alone; theirs as a player: !dc help me)
        d.ShowCommands(hp)                // (round 47: a player's !dc / !dc help - their commands, one a line)
    }
    else if (cmd == "class")
    {
        d.OnClassCommand(hp, words.slice(1))
        d.SavePrefs(hp) // remembered for next time (Prefs.nut)
    }
    else if (cmd == "camera")
        d.ToggleOwnCamera(hp)
    else if (cmd == "shoulder" || cmd == "swap")
    {
        if (data != null)
            d.SwapShoulder(data)
        else
        {
            d.SetShoulderSign(hp.entindex(), -d.ShoulderSignOf(hp.entindex()))
            d.SavePrefs(hp)
        }
    }
    else if (cmd == "stats")
        d.StatsRecordFor(hp)
    else if (cmd == "marathon")
        d.MarathonRecordFor(hp)
    else if (cmd == "callouts")
        d.ToggleCallouts(hp)
    else if (cmd == "numbers")
        d.ToggleNumbers(hp)
    else if (cmd == "hud")
        d.ToggleHudCompact(hp)   // (round 47: centre text on one line - Guide.nut)
    else if (cmd == "tips")
        d.ToggleTips(hp)
    else if (cmd == "music")
        d.ToggleMusic(hp)
    else if (cmd == "resetsettings")
        d.ResetPrefs(hp)
    else if (cmd == "achievements" || cmd == "ach")
        d.AchListFor(hp)          // (achievements.nut)
    else if (cmd == "gold" || cmd == "shop")
        d.GoldCommand(hp)         // (2026-12-21: achievements.nut - the Tavern's shop)
    else if (cmd == "skin")
        d.AchSkinCommand(hp, words.slice(1))
    else if (cmd == "trail")
        d.AchTrailCommand(hp, words.slice(1))
    else if (cmd == "glow")
        d.AchGlowCommand(hp)
    else if (cmd == "hotbar")
        d.HotbarToggle(hp)        // (hotbar.nut)
    else if (cmd == "info")
    {
        local rec = d.RecordOf(hp)   // (b1: your class's info board - classes.nut, Shift + R)
        if (rec != null)
            d.InfoBoardToggle(rec)
    }
    else if (cmd == "stuck")
        d.StuckStart(hp)
    else if (cmd == "skip")
        d.WarmupSkipVote(hp)   // (2026-12-21 - journey.nut)
    else if (cmd == "mode")
    {
        if (data != null)
            d.ToggleHealMode(data)
    }
    else // follow / hunt / guard - the Necromancer's orders (Summons.nut)
    {
        if (data == null || !("summon" in data.cfg))
            d.Print(hp, DC_PRINT_CHAT, "\x07FF6666Only the Necromancer commands skeletons.")
        else if (!d.PowersOn(data))
            d.Print(hp, DC_PRINT_CHAT, "\x07FF6666Zombie powers are sealed right now.")
        else
            d.CommandSkeletons(data, cmd)
    }
}

// (2026-10-16 - the user: "add the 2 immunity kb thing and the knife damage so I can manually also adjust it per class via
// the admin commands ... enable and disable and adjust the timers for how long the immunity lasts + the amount of knifes
// each class can take") !dc knives / !dc portal - each lasts the map, like !dc kb.

// (2026-10-16 - the user: "make sure that the !dc tour play and the other commands you added is only locked to the admin
// button") knives / portal / farz / tour: admins only - the admin button (or an admin's !dc admin <player>), never DEV
// Mode's everyone-may. false: not one (and told so).
function DungeonCartoon::AdminOnly(hPlayer)
{
    if (DungeonCartoon.IsAdmin(hPlayer))
        return true
    DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] Access denied - press the admin button first.")
    return false
}

// "1,5" / "2" / "0.25" -> the number; anything else -> null
function DungeonCartoon::TuneNum(s)
{
    local t = ""
    foreach (ch in s)
        t += (ch == ',') ? "." : ch.tochar()
    if (t.len() == 0)
        return null
    foreach (ch in t)
        if (!((ch >= '0' && ch <= '9') || ch == '.'))
            return null
    try { return t.tofloat() } catch (e) { return null }
}

// 2.0 -> "2", 1.5 -> "1.5"
function DungeonCartoon::TuneSecs(x)
{
    return (x == x.tointeger()) ? x.tointeger().tostring() : format("%.1f", x)
}

// a human class from what an admin typed: its menu name / number / alias, or its id (human_druid_bear)
function DungeonCartoon::TuneRole(word)
{
    if (("human_" + word) in DungeonCartoon.Models)
        return "human_" + word
    if ((word in DungeonCartoon.Models) && word.find("human_") == 0)
        return word
    return DungeonCartoon.RoleByName(word, DC_HUMAN_TEAM)
}

// the knife hits, as one chat line
function DungeonCartoon::KnifeLine()
{
    local c = DungeonCartoon.KnifeWoundCfg
    local s = "\x07FFFFFFKnife hits: " + (c.on ? "\x0766FF66ON" : "\x07FF6666OFF (every hit infects)") + "\x07FFFFFF - "
    foreach (i, tag in ["Tank", "DPS", "Ranged", "Support", "Healer"])
        s += ((i > 0) ? ", " : "") + tag + " " + ((tag in c.hits) ? c.hits[tag] : c.other)
    s += ", other " + c.other
    local own = ""
    foreach (role, n in c.perClass)
        own += ((own == "") ? "" : ", ") + DungeonCartoon.ClassName(role) + ((role.find("_bear") != null) ? " (bear)" : "") + " " + n
    if (own != "")
        s += " \x07AAAAAA| own: \x07FFFFFF" + own
    return s + " \x07AAAAAA| grace " + DungeonCartoon.TuneSecs(c.grace) + "s"
}

// !dc knives [on|off | <tank|dps|ranged|support|healer|other> <n> | <class> <n>|reset | grace <s> | reset]
function DungeonCartoon::AdminKnives(hPlayer, words)
{
    if (!DungeonCartoon.AdminOnly(hPlayer))
        return
    local d = DungeonCartoon
    local c = d.KnifeWoundCfg
    local who = d.PlayerName(hPlayer)
    local a1 = (words.len() > 1) ? words[1].tolower() : ""
    local a2 = (words.len() > 2) ? words[2].tolower() : ""
    local tell = function(what) { d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] " + what + " \x07AAAAAA(" + who + ")") }
    local usage = "\x07AAAAAA!dc knives on|off  |  !dc knives tank|dps|ranged|support|healer|other <1-20>  |  !dc knives <class> <1-20>|reset  |  !dc knives grace <0-3>  |  !dc knives reset"
    if (a1 == "")
    {
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] " + d.KnifeLine())
        d.Print(hPlayer, DC_PRINT_CHAT, usage)
        return
    }
    if (a1 == "on" || a1 == "off")
    {
        c.on = (a1 == "on")
        tell(c.on ? "\x07FFFFFFKnife hits ON - a zombie's hit costs health first (by class)" : "\x07FFFFFFKnife hits OFF - every zombie hit infects")
        return
    }
    if (a1 == "reset")
    {
        d.KnifeWoundCfg = d.KnifeWoundDefault()
        tell(d.KnifeLine() + " \x07AAAAAA(the map's own)")
        return
    }
    if (a1 == "grace")
    {
        local x = d.TuneNum(a2)
        if (x == null || x > 3.0)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] !dc knives grace takes 0 to 3 (seconds after a hit when no zombie hit lands)")
            return
        }
        c.grace = x
        tell("\x07FFFFFFKnife hits: grace " + d.TuneSecs(x) + "s after a hit")
        return
    }
    local tags = { tank = "Tank", dps = "DPS", ranged = "Ranged", support = "Support", healer = "Healer", other = "other" }
    local role = (a1 in tags) ? null : d.TuneRole(a1)
    if (!(a1 in tags) && role == null)
    {
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] Not a role or a human class: \x07FFFFFF" + a1)
        d.Print(hPlayer, DC_PRINT_CHAT, usage)
        return
    }
    if (role != null && a2 == "reset")
    {
        if (role in c.perClass)
            delete c.perClass[role]
        tell("\x07FFFFFF" + d.ClassName(role) + ": knife hits by its role again (" + d.KnifeHitsOf({ role = role }) + ")")
        return
    }
    local n = d.TuneNum(a2)
    if (n == null || n != n.tointeger() || n < 1 || n > 20)
    {
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] How many hits turn them: a whole number 1 to 20 (1 = the first hit infects)")
        return
    }
    n = n.tointeger()
    if (role != null)
    {
        c.perClass[role] <- n
        tell("\x07FFFFFF" + d.ClassName(role) + ((role.find("_bear") != null) ? " (bear)" : "") + ": the " + n + (n == 1 ? "st" : n == 2 ? "nd" : n == 3 ? "rd" : "th") + " knife hit infects")
    }
    else if (a1 == "other")
    {
        c.other = n
        tell("\x07FFFFFFClasses without a role: the " + n + (n == 1 ? "st" : n == 2 ? "nd" : n == 3 ? "rd" : "th") + " knife hit infects")
    }
    else
    {
        c.hits[tags[a1]] <- n
        tell("\x07FFFFFF" + tags[a1] + " classes: the " + n + (n == 1 ? "st" : n == 2 ? "nd" : n == 3 ? "rd" : "th") + " knife hit infects")
    }
}

// (b1, later) !dc setclass: the classes on `team` that aren't on its list - the Final Fantasy / Lord of the Rings modes'
// (no forms - a Druid's bear, the Vampire's bat: their own class's Shift + E makes them)
function DungeonCartoon::AdminModeRoles(team)
{
    local own = DungeonCartoon.RolesFor(team)
    local out = []
    foreach (role, c in DungeonCartoon.Models)
        if (("model" in c) && !("formOf" in c) && own.find(role) == null && DungeonCartoon.RoleTeam(role) == team)
            out.append(role)
    out.sort()
    return out
}

// The words (already split) as one of those: its id (human_cloud), the id without the team (cloud), its name without
// spaces (whiteknight), any one word of its name (gandalf) - or null
function DungeonCartoon::AdminModeRole(words, team)
{
    local w = ""
    foreach (x in words)
        w += DungeonCartoon.CleanWord(x)
    if (w == "")
        return null
    foreach (role in DungeonCartoon.AdminModeRoles(team))
    {
        local bare = role.slice(role.find("_") + 1)
        if (w == role || w == bare || w == DungeonCartoon.CleanWord(bare) || w == DungeonCartoon.ShortName(role))
            return role
        local nm = DungeonCartoon.ClassName(role).tolower()
        foreach (part in split(nm, " -"))
            if (part.len() >= 4 && DungeonCartoon.CleanWord(part) == w)
                return role
    }
    return null
}

function DungeonCartoon::AdminModeRoleNames(team)
{
    local out = ""
    foreach (role in DungeonCartoon.AdminModeRoles(team))
        out += ((out == "") ? "" : ", ") + DungeonCartoon.ShortName(role)
    return out
}
// (2026-10-25 - the user: "How to exclude zombie characters?") a class switched off: !dc limit <class> block - nobody may
// pick it (the warmup and DEV Mode too); whoever plays it changes class on their next life. unblock: its own limit back.
// The default classes (what everyone gets when the rest are full) can't be. And !dc limit on its own: OFF where one is.
function DungeonCartoon::AdminClassBlock(hPlayer, words)
{
    if (!DungeonCartoon.AdminOnly(hPlayer))
        return
    local d = DungeonCartoon
    local who = d.PlayerName(hPlayer)
    if (words.len() == 1)
    {
        foreach (team in [DC_HUMAN_TEAM, DC_ZOMBIE_TEAM])
        {
            local line = "\x07FFD700[ADMIN] \x07FFFFFF" + ((team == DC_ZOMBIE_TEAM) ? "Zombie" : "Human") + " limits:"
            foreach (role in d.RolesFor(team))
            {
                local cfg = d.Models[role]
                line += "  " + d.ClassName(role) + " " + (("maxCount" in cfg) ? ((cfg.maxCount <= 0) ? "OFF" : cfg.maxCount.tostring()) : "-")
            }
            d.Print(hPlayer, DC_PRINT_CHAT, line)
        }
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAA!dc limit <class> <n|none>   !dc limit <class> block|unblock (off for everyone / back)   !dc limit reset")
        return
    }
    local verb = words[words.len() - 1].tolower()
    local names = words.slice(1, words.len() - 1)
    local role = null
    foreach (team in [DC_HUMAN_TEAM, DC_ZOMBIE_TEAM])
    {
        local parsed = d.ParseClassWords(names, team)
        if (role == null && ("roles" in parsed) && parsed.roles.len() > 0)
            role = parsed.roles[0]
    }
    if (role == null)
    {
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] No class called '" + d.JoinList(names) + "'.")
        return
    }
    if (verb == "block")
    {
        if (d.DefaultRolesFor(d.RoleTeam(role)).find(role) != null)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] " + d.ClassName(role) + " is a default class - everyone gets it when the rest are full, so it can't be switched off.")
            return
        }
        d.SetClassLimit(role, -1)
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + d.ClassName(role) + " is OFF - nobody can pick it (anyone playing it changes class on their next life). \x07AAAAAA(" + who + ")")
        return
    }
    if (role in d.ClassLimits)
        delete d.ClassLimits[role]
    d.ApplyClassLimits()
    d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + d.ClassName(role) + " is back - its own limit. \x07AAAAAA(" + who + ")")
}

// (2026-10-18 - the user: "add an admin command so I can dynamiicaly change how many rooms can be in a stage + set a max
// limit") one stage's line: its rooms, what they may be, the walk without the bosses (fixes/rooms.nut)
function DungeonCartoon::RoomsLine(id)
{
    local d = DungeonCartoon
    local lim = d.RoomsLimits(id)
    if (lim == null)
        return ""
    if (lim.max == 0)
        return "FFFFFFStage " + id + ": AAAAAA" + lim.fixed + " rooms, a fixed road (no pools) - about " + (lim.mins(0) + 0.5).tointeger() + " min"
    local n = d.RoomsCount(id)
    local own = (n == null)
    if (own)
    {
        n = lim.max
        local qs = ("stages" in d.QuestCfg && id in d.QuestCfg.stages) ? d.QuestCfg.stages[id] : []
        if (qs.len() > 0 && ("layout" in qs[0]) && ("count" in qs[0].layout))
            n = (qs[0].layout.count < lim.max) ? qs[0].layout.count : lim.max
    }
    return "FFFFFFStage " + id + ": FFD700" + n + "FFFFFF rooms" + (own ? " (the quests' own)" : "") + " + " + lim.fixed
        + " fixed - about " + (lim.mins(n) + 0.5).tointeger() + " min without bosses AAAAAA(" + lim.min + " to " + lim.max + ")"
}

// !dc rooms [<stage> <n> | all <n> | gap <1-3> | on | off | reset] - from the next round (a road is drawn at its start)
function DungeonCartoon::AdminRooms(hPlayer, words)
{
    if (!DungeonCartoon.AdminOnly(hPlayer))
        return
    local d = DungeonCartoon
    local c = d.RoomsCfg
    local who = d.PlayerName(hPlayer)
    local a1 = (words.len() > 1) ? words[1].tolower() : ""
    local a2 = (words.len() > 2) ? words[2].tolower() : ""
    local ids = []
    foreach (id in ["1", "2", "3", "4", "5"])
        if (id in d.JourneyCfg.stages)
            ids.append(id)
    local tell = function(what) { d.Print(null, DC_PRINT_CHAT, "FFD700[ADMIN] " + what + " AAAAAA(" + who + ")") }
    local show = function(to) { foreach (id in ids) d.Print(to, DC_PRINT_CHAT, d.RoomsLine(id)) }
    local x = d.TuneNum(a2)
    if (a1 == "" || a1 == "show")
    {
        d.Print(hPlayer, DC_PRINT_CHAT, "FFD700[ADMIN] Rooms per stage: " + (c.on ? "66FF66ON" : "FF6666OFF (the quests' own)") + "FFFFFF, at least " + c.gap + " before each boss"
            + ((("noForest" in c) && c.noForest) ? ", dungeon rooms only (no forests)" : ", forest rooms too"))
        show(hPlayer)
        d.Print(hPlayer, DC_PRINT_CHAT, "AAAAAA!dc rooms <stage> <n> | all <n> | gap <1-3> | forest on|off | on | off | reset - from the next round")
        return
    }
    if (a1 == "on" || a1 == "off")
    {
        c.on = (a1 == "on")
        tell("Rooms per stage " + (c.on ? "ON" : "OFF - the quests' own counts") + ", from the next round")
        show(null)
        return
    }
    if (a1 == "reset")
    {
        d.RoomsCfg = d.RoomsDefault()
        tell("Rooms per stage: the map's own (from the next round)")
        show(null)
        return
    }
    if (a1 == "forest")
    {
        // (2026-10-24) the outdoor rooms: "!dc rooms forest off" - dungeon rooms only (the default), "on" - the forests too
        if (a2 != "on" && a2 != "off")
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] !dc rooms forest on|off - the outdoor rooms on the roads (off: dungeon rooms only)")
            return
        }
        c.noForest = (a2 == "off")
        tell(c.noForest ? "Forest rooms OFF - dungeon rooms only, from the next round" : "Forest rooms ON - the outdoor rooms back on the roads, from the next round")
        return
    }
    if (a1 == "gap")
    {
        if (x == null || x < 1.0 || x > 3.0)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "FF6666[ADMIN] !dc rooms gap takes 1 to 3 (the fewest rooms before each boss)")
            return
        }
        c.gap = x.tointeger()
        tell("At least " + c.gap + " rooms before each boss, from the next round")
        show(null)
        return
    }
    if (a1 == "all" || a1 in d.JourneyCfg.stages)
    {
        if (x == null)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "FF6666[ADMIN] !dc rooms " + a1 + " <n> - how many rooms (!dc rooms shows each stage's limits)")
            return
        }
        local n = x.tointeger()
        local set = (a1 == "all") ? ids : [a1]
        local done = []
        foreach (id in set)
        {
            local lim = d.RoomsLimits(id)
            if (lim == null || lim.max == 0)
            {
                if (a1 != "all")
                    d.Print(hPlayer, DC_PRINT_CHAT, "FF6666[ADMIN] Stage " + id + "'s road is fixed - it has no rooms to drop")
                continue
            }
            if (a1 != "all" && (n < lim.min || n > lim.max))
            {
                d.Print(hPlayer, DC_PRINT_CHAT, "FF6666[ADMIN] Stage " + id + " takes " + lim.min + " to " + lim.max + " rooms (the map has places for " + lim.max + ")")
                return
            }
            c.count[id] <- (n < lim.min) ? lim.min : (n > lim.max) ? lim.max : n   // (all: each stage held to its own limits)
            done.append(id)
        }
        if (done.len() == 0)
            return
        c.on = true
        tell("Rooms set, from the next round:")
        foreach (id in done)
            d.Print(null, DC_PRINT_CHAT, d.RoomsLine(id))
        return
    }
    d.Print(hPlayer, DC_PRINT_CHAT, "FF6666[ADMIN] !dc rooms [<stage> <n> | all <n> | gap <1-3> | on | off | reset]")
}


// the portal arrival, as one chat line
function DungeonCartoon::PortalLine()
{
    local c = DungeonCartoon.PortalArrivalCfg
    return "\x07FFFFFFPortal arrival: " + (c.on ? "\x0766FF66ON" : "\x07FF6666OFF") + "\x07FFFFFF - " + DungeonCartoon.TuneSecs(c.time)
        + "s after a zombie comes through, it takes " + (c.taken * 100.0 + 0.5).tointeger() + " percent of every push (resists "
        + ((1.0 - c.taken) * 100.0 + 0.5).tointeger() + " percent)" + ((("slows" in c) && c.slows) ? ", no slows or stuns" : "")   // (2026-10-18: a "%" in chat is eaten - Source formats the message)
}

// !dc portal [on|off | time <s> | kb <0-1> | reset]
function DungeonCartoon::AdminPortal(hPlayer, words)
{
    if (!DungeonCartoon.AdminOnly(hPlayer))
        return
    local d = DungeonCartoon
    local c = d.PortalArrivalCfg
    local who = d.PlayerName(hPlayer)
    local a1 = (words.len() > 1) ? words[1].tolower() : ""
    local a2 = (words.len() > 2) ? words[2].tolower() : ""
    local tell = function(what) { d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] " + what + " \x07AAAAAA(" + who + ")") }
    if (a1 == "on" || a1 == "off")
    {
        c.on = (a1 == "on")
        tell(d.PortalLine())
        return
    }
    if (a1 == "reset")
    {
        d.PortalArrivalCfg = d.PortalArrivalDefault()
        tell(d.PortalLine() + " \x07AAAAAA(the map's own)")
        return
    }
    if (a1 == "time" || a1 == "kb")
    {
        local x = d.TuneNum(a2)
        if (a1 == "time" && (x == null || x > 10.0))
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] !dc portal time takes 0 to 10 (seconds)")
            return
        }
        if (a1 == "kb" && (x == null || x > 1.0))
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] !dc portal kb takes 0 to 1 (0.2 = a fifth of every push, 1 = all of it)")
            return
        }
        if (a1 == "time")
            c.time = x
        else
            c.taken = x
        tell(d.PortalLine())
        return
    }
    if (a1 == "test")
    {
        // (2026-10-24 - the user: "Can you set it up so I can test it during dev mode?") every living zombie as if fresh through
        // a portal, for `s` seconds (default 10 - time to walk up and hit them): a hit barely moves them, a power hit doesn't
        // send them flying (the plugin's knockback undone - DamageIfEnemy); after it, pushed as ever. Any stage, DEV Mode too.
        local secs = (a2 != "") ? d.TuneNum(a2) : 10.0
        if (secs == null || secs < 1.0 || secs > 60.0)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] !dc portal test [1-60] - every zombie hard to push for that long (default 10 s)")
            return
        }
        local n = 0
        for (local p = null; p = Entities.FindByClassname(p, "player"); )
        {
            if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_ZOMBIE_TEAM)
                continue
            local zd = d.RecordOf(p)
            if (zd == null || ("standIn" in zd))
                continue
            zd.arriveUntil <- Time() + secs
            d.CenterMsg(p, "Portal test - hard to push back for " + d.TuneSecs(secs) + "s", 1.5)
            n++
        }
        tell("Portal test: " + n + " zombie" + ((n == 1) ? "" : "s") + " hard to push for " + d.TuneSecs(secs) + "s - each takes "
            + (c.taken * 100.0 + 0.5).tointeger() + " percent of a push" + (c.on ? "" : " \x07FF6666(the resistance is OFF - !dc portal on first)"))
        return
    }
    d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] " + d.PortalLine())
    d.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAA!dc portal on|off  |  !dc portal time <0-10>  |  !dc portal kb <0-1> (share of a push taken)  |  !dc portal test [s]  |  !dc portal reset")
}

// !dc specview [on|off]: living players hidden so the engine can spectate them (SpecShow) - off: as shipped - lasts the map
function DungeonCartoon::AdminSpecView(hPlayer, words)
{
    if (!DungeonCartoon.AdminOnly(hPlayer))
        return
    local d = DungeonCartoon
    local a1 = (words.len() > 1) ? words[1].tolower() : ""
    if (a1 != "on" && a1 != "off")
    {
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFSpectating players is " + (d.SpecFreeCfg.show ? "on" : "off") + " \x07AAAAAA- !dc specview on|off")
        return
    }
    d.SpecFreeCfg.show = (a1 == "on")
    d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFSpectating players: " + a1 + " \x07AAAAAA(" + d.PlayerName(hPlayer) + ")")
}

// !dc farz [<2000-20000> | off | reset]: how far anyone sees (spectators flying about the map: low-end PCs) - lasts the map
function DungeonCartoon::AdminFarZ(hPlayer, words)
{
    if (!DungeonCartoon.AdminOnly(hPlayer))
        return
    local d = DungeonCartoon
    local c = d.FarZCfg
    local a1 = (words.len() > 1) ? words[1].tolower() : ""
    local say = function() { return "\x07FFFFFFDraw distance (far_z): " + ((c.farz < 0) ? "no limit" : c.farz + " units") }
    if (a1 == "")
    {
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] " + say() + " \x07AAAAAA- !dc farz <2000-20000> | off (no limit) | reset (7000)")
        return
    }
    local x = (a1 == "off") ? -1 : (a1 == "reset") ? 7000 : d.TuneNum(a1)
    if (x == null || (x >= 0 && (x < 2000 || x > 20000)))
    {
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] !dc farz takes 2000 to 20000 (units), off or reset")
        return
    }
    c.farz = x.tointeger()
    local n = d.ApplyFarZ()
    d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] " + say() + " \x07AAAAAA(" + n + " fog controllers - " + d.PlayerName(hPlayer) + ")")
}

// !dc tour [new|old|play]: which Tavern tour the Warmup plays (new: 2026-10-16; old: the round-39 one) - play: now
function DungeonCartoon::AdminTour(hPlayer, words)
{
    if (!DungeonCartoon.AdminOnly(hPlayer))
        return
    local d = DungeonCartoon
    local tc = d.TourCfg
    local a1 = (words.len() > 1) ? words[1].tolower() : ""
    if (a1 == "new" || a1 == "old")
    {
        tc.style = a1
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFThe Tavern tour: the " + a1 + " one \x07AAAAAA(" + d.PlayerName(hPlayer) + ")")
        return
    }
    if (a1 == "play")
    {
        if (!d.TavernTour())
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] The tour can't play now (cutscenes off, or a film is on)")
        return
    }
    d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFThe Tavern tour: the " + (("style" in tc) ? tc.style : "new")
        + " one \x07AAAAAA- !dc tour new|old (which one the Warmup plays) | !dc tour play (now)")
}

// (2026-10-18 - the user: "it starts slow and then it builds up over time with just lagging and lagging", "are we sure the
// map is cleaning stuff up") !dc perf: what the scripts keep on the LIVE server - and how much each grew since the last
// !dc perf: the entities, the round hooks, the timers, the creatures / skeletons, the game-event callbacks, every list
// and table in DungeonCartoon (the biggest named). Run it early on and again when it lags: what grew is what's piling up.
DC_Keep("PerfLast", null)

function DungeonCartoon::PerfSample()
{
    local d = DungeonCartoon, rt = getroottable()
    local s = { t = Time(), lists = {}, total = 0 }
    foreach (k, v in d)
    {
        local ty = typeof v
        if (ty == "table" || ty == "array")
        {
            s.lists[k] <- v.len()
            s.total += v.len()
        }
    }
    local ents = 0
    for (local e = Entities.First(); e != null; e = Entities.Next(e))
        ents++
    s.ents <- ents
    s.hooks <- ("DC_RoundHooks" in rt) ? rt.DC_RoundHooks.len() : -1
    local root = 0
    foreach (k, v in rt)
        root++
    s.root <- root
    s.cb <- 0
    foreach (name in ["GameEventCallbacks", "ScriptHookCallbacks"])
        if (name in rt)
            foreach (ev, arr in rt[name])
                s.cb += arr.len()
    s.later <- d.LaterQueue.len()
    s.over <- ("OverTime" in d) ? d.OverTime.len() : 0
    s.mobs <- ("Mobs" in d) ? d.Mobs.len() : 0
    s.summons <- d.Summons.len()
    s.players <- d.Players.len()
    return s
}

function DungeonCartoon::AdminPerf(hPlayer, words)
{
    if (!DungeonCartoon.AdminOnly(hPlayer))
        return
    local d = DungeonCartoon
    local s = d.PerfSample()
    local was = d.PerfLast
    d.PerfLast = s
    local dl = function(k) { if (was == null) return ""; local n = s[k] - was[k]; return (n == 0) ? "" : ((n > 0) ? " (+" + n + ")" : " (" + n + ")") }
    local p = function(m) { d.Print(hPlayer, DC_PRINT_CHAT, m) }
    p("\x07FFD700[ADMIN] Script state" + ((was == null) ? " (first sample - run it again later to see what grew)" : " - since " + (s.t - was.t).tointeger() + " s ago:"))
    p("\x07FFFFFFEntities " + s.ents + dl("ents") + "  round hooks " + s.hooks + dl("hooks") + "  timers " + s.later + dl("later")
        + "  over-time " + s.over + dl("over") + "  creatures " + s.mobs + dl("mobs") + "  skeletons/bosses " + s.summons + dl("summons")
        + "  players " + s.players + dl("players"))
    p("\x07FFFFFFKept in all: " + s.total + dl("total") + " entries  -  global names " + s.root + dl("root") + "  event callbacks " + s.cb + dl("cb"))
    local rows = []
    foreach (k, n in s.lists)
        rows.append([k, n, (was != null && (k in was.lists)) ? n - was.lists[k] : 0])
    if (was != null)
        rows.sort(@(a, b) b[2] <=> a[2])   // (what grew most)
    else
        rows.sort(@(a, b) b[1] <=> a[1])   // (the biggest)
    local line = ""
    foreach (i, r in rows)
        if (i < 8 && (was == null || r[2] > 0))
            line += r[0] + " " + r[1] + ((was != null) ? " (+" + r[2] + ")" : "") + "  "
    p("\x07AAAAAA" + ((was == null) ? "Biggest: " : "Grew most: ") + ((line == "") ? "nothing" : line))
    printl("[DC] !dc perf: entities " + s.ents + ", hooks " + s.hooks + ", timers " + s.later + ", kept " + s.total + ", root " + s.root + ", callbacks " + s.cb)
}

function DungeonCartoon::OnAdminCommand(hPlayer, words)
{
    if (!DungeonCartoon.IsAdmin(hPlayer) && !DungeonCartoon.DevMode()) // (DEV Mode: everyone may - it's for testing)
    {
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] Access denied - press the admin button first. \x07AAAAAA(\x07FFFFFF!dc help\x07AAAAAA: the players' commands)")
        return
    }

    if (words.len() == 0 || words[0] == "help")
    {
        DungeonCartoon.AdminHelp(hPlayer, (words.len() > 1) ? words[1] : null)
        return
    }
    if (words[0] in DungeonCartoon.AdminHelpPages)
    {
        DungeonCartoon.AdminHelp(hPlayer, words[0])   // (round 47: "!dc testing" = "!dc help testing")
        return
    }

    local d   = DungeonCartoon
    local cmd = words[0]
    local arg = (words.len() > 1) ? words[1] : ""
    local on  = (arg == "on" || arg == "1" || arg == "true" || arg == "yes")
    local off = (arg == "off" || arg == "0" || arg == "false" || arg == "no")
    local who = d.PlayerName(hPlayer)

    // on|off switches: [what it's called, how to read it, how to set it]
    local switches = {
        camera    = ["Third-person camera", function() { return d.CameraOn },           function(v) { d.SetCameraEnabled(v) }]
        classes   = ["Class choosing",      function() { return d.ClassCfg.enabled },   function(v) { d.ClassCfg.enabled = v }]
        movement  = ["Movement add-ons",    function() { return d.MovementOn },         function(v) { d.MovementOn = v }]
        sounds    = ["Ability sounds",      function() { return d.SoundCfg.enabled },   function(v) { d.SoundCfg.enabled = v }]
        grapple   = ["Grapple zones",       function() { return d.GrappleCfg.enabled }, function(v) { d.GrappleCfg.enabled = v }]
        deathanim = ["Infection death animation", function() { return d.DeathCfg.enabled }, function(v) { d.DeathCfg.enabled = v }]
        infectmsg = ["Infection chat messages",   function() { return d.InfectionMsgCfg.enabled }, function(v) { d.InfectionMsgCfg.enabled = v }]
        saving    = ["Saving players' settings",  function() { return d.PrefsCfg.enabled }, function(v) { d.PrefsCfg.enabled = v }]
        hitboxes  = ["Hitbox drawing",      function() { return d.DebugDraw },          function(v) { d.SetDebugDraw(v) }]
        push      = ["Push back on human hits", function() { return d.PushCfg.enabled }, function(v) { d.PushCfg.enabled = v }]
        cutscene  = ["Boss entrance cutscenes", function() { return d.CutsceneCfg.enabled }, function(v) { d.CutsceneCfg.enabled = v }]
        letterbox = ["Black bars in the cutscenes", function() { return d.CutsceneCfg.letterbox }, function(v) { d.CutsceneCfg.letterbox = v }]
        music     = ["Music and dungeon ambience", function() { return d.MusicCfg.enabled }, function(v) { d.SetMusic(v) }]
        tips      = ["First-time tips",     function() { return d.GuideCfg.tips },      function(v) { d.GuideCfg.tips = v }]
        callouts  = ["Boss attack callouts on screen", function() { return d.GuideCfg.callouts }, function(v) { d.GuideCfg.callouts = v }]
        npcs      = ["Dungeon creatures (NPCs)", function() { return d.MobCfg.enabled }, function(v) { d.MobSwitch(v) }]
        marks     = ["Area marks (ring props, not glows)", function() { return d.AoeCfg.enabled }, function(v) { d.AoeCfg.enabled = v }]
    }

    // The scripts are compiled once per map (MapManager.nut) - after editing
    // them, this reads them again (and restarts the round to do it).
    if (cmd == "skiproom")
    {
        local next = d.SkipRoom()
        if (next == null)
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] No room to skip to \x07AAAAAA(only once the humans are out on a stage, and not in its last room)")
        else
        {
            local i = d.Journey.chain.find(next)
            local rc = d.JourneyCfg.rooms
            d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFSkipped ahead to " + (((next in rc) && ("name" in rc[next])) ? rc[next].name : "room " + next)
                + " (room " + (i + 1) + " of " + d.Journey.chain.len() + ") \x07AAAAAA(" + who + ")")
        }
        return
    }
    if (cmd == "hold")
    {
        local n = d.HoldFinishAll()
        d.Print((n > 0) ? null : hPlayer, DC_PRINT_CHAT, (n > 0) ? "\x07FFD700[ADMIN] \x07FFFFFFHold finished \x07AAAAAA(" + who + ")"
            : "\x07FF6666[ADMIN] No hold is counting down")
        return
    }
    if (cmd == "god")
    {
        local k = hPlayer.entindex()
        if (k in d.GodMode)
            delete d.GodMode[k]
        else
            d.GodMode[k] <- true
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFGod mode " + d.OnOff(k in d.GodMode)
            + ((k in d.GodMode) ? " \x07AAAAAA- you take no damage (and can't be infected) until you turn it off or leave" : ""))
        return
    }
    if (cmd == "heal")
    {
        local n = 0
        if (arg == "all")
        {
            for (local p = null; p = Entities.FindByClassname(p, "player"); )
                if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && d.HealFull(p))
                    n++
        }
        else if (d.HealFull(hPlayer))
            n++
        d.Print(hPlayer, DC_PRINT_CHAT, (n > 0) ? "\x07FFD700[ADMIN] \x07FFFFFFHealed" + ((arg == "all") ? " every human (" + n + ")" : "")
            : "\x07FF6666[ADMIN] Nobody to heal \x07AAAAAA(you're dead)")
        return
    }
    if (cmd == "edicts")
    {
        d.EdictReport(hPlayer)
        return
    }
    if (cmd == "bossdebug")
    {
        local k = hPlayer.entindex()
        if (k in d.BossDebugFor)
            delete d.BossDebugFor[k]
        else
        {
            d.BossDebugFor[k] <- true
            d.BossDebugDump(hPlayer)
        }
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFBoss debug " + d.OnOff(k in d.BossDebugFor)
            + ((k in d.BossDebugFor) ? " \x07AAAAAA- under the boss bar: its attack, phase, posture, damage taken, cooldowns (its attack list: your console)" : ""))
        return
    }
    if (cmd == "warnings")
    {
        if (arg == "bright" || on)
            d.SetWarnBright(true)
        else if (arg == "normal" || off)
            d.SetWarnBright(false)
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFBright warnings: " + d.OnOff(d.WarnBright) + " \x07AAAAAA(" + who + ")")
        return
    }
    if (cmd == "goto")
    {
        if (!d.DevGoto(hPlayer, arg) && !d.GotoKind(hPlayer, arg))
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] !dc goto <room id | 1-4 | a boss: colossus, headsman, warlord, golem, knight, clanker | tavern"
                + " | a room kind: forge, magma, overlook, fallbridge, lavarise, boulder, gauntlet, collapse, icehall, pendulum, flood, lava, ...>")
        else
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFgoto " + arg)
        return
    }
    if (cmd == "reload")
    {
        ::DC_Loaded <- false
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFReloading the map's scripts - the round restarts. \x07AAAAAA(" + who + ")")
        local sc = d.ServerCommandEnt()
        if (sc != null)
            sc.AcceptInput("Command", "mp_restartgame 1", null, null)
        return
    }

    if (cmd == "camfloor")
    {
        if (arg != "")
        {
            try { d.CameraCfg.pingFloor = arg.tofloat() / 1000.0 }
            catch (e) {}
        }
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFCamera ping floor: " + (d.CameraCfg.pingFloor * 1000.0 + 0.5).tointeger() + "ms \x07AAAAAA(!dc camfloor <ms> - try 0, 20, 30, 50)")
        return
    }

    if (cmd == "cutscene" && arg == "reset")
    {
        d.CutsceneSeen = {}
        if ("CutsceneBeaten" in d)
            d.CutsceneBeaten = {}   // (2026-10-18: the death films too)
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFThe next boss of each kind plays its full entrance and death cutscenes again.")
        return
    }

    if (cmd in switches)
    {
        local sw = switches[cmd]
        if (!on && !off)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + sw[0] + " is " + d.OnOff(sw[1]()) + " - !dc " + cmd + " on|off")
            return
        }
        sw[2](on)
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + sw[0] + ": " + d.OnOff(on) + " \x07AAAAAA(" + who + ")")
        return
    }

    if (cmd == "status")
    {
        d.AdminStatus(hPlayer)
        return
    }

    if (cmd == "skin")
    {
        if (arg == "blue")
            d.SetZombieSkinBlue()
        else if (arg == "red")
            d.SetZombieSkinDefault()
        else
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc skin red|blue")
            return
        }
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFZombie skin: " + arg + " \x07AAAAAA(" + who + ")")
        return
    }

    // (round 47) !dc secret <boss>: the next secret-boss road is that one's (and this round rolls one) - !dc secret off
    if (cmd == "secret")
    {
        local cfg = d.SecretBossCfg
        if (arg == "off" || arg == "")
        {
            cfg.force = null
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFSecret bosses: back to chance. !dc secret broodmother|lich|witch|wyrm|mimic|hollow|snowbeast|duet|orc [next]")
            return
        }
        local kind = d.BossKind(arg)
        if (kind == null || !(kind in cfg.bosses))
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc secret broodmother|lich|witch|wyrm|mimic|hollow|snowbeast|duet|orc [next] (next: the very next room) - !dc secret off")
            return
        }
        cfg.force = kind
        d.SecretBoss.roll = true
        // (2026-12-22) !dc secret <boss> next: its lair is the very next room of this round's road
        if (words.len() > 2 && words[2].tolower() == "next")
        {
            local got = d.SecretBossNext(kind)
            if (typeof got == "string")
                d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] Can't put " + kind + " next: " + got + " \x07AAAAAA(forced from the next round on anyway)")
            else
                d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFThe next room: " + d.JourneyCfg.rooms[got].name + " - " + kind + " \x07AAAAAA(" + who + ")")
            return
        }
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFSecret boss forced: " + kind + " - from the next round, every round until !dc secret off \x07AAAAAA(" + who + ")")
        local st = cfg.bosses[kind].stage
        if (st != null)
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAAOnly on stage " + st + " - !dc stage " + st + " now")
        return
    }

    if (cmd == "boss")
    {
        if (arg == "kill")
        {
            d.KillBosses()
            d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFBosses removed \x07AAAAAA(" + who + ")")
            return
        }
        local kind = (arg == "") ? null : d.BossKind(arg)
        if (kind == null)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc boss unarmed|onehand|dual|frost|knight|clanker|demon|broodmother|lich|witch|wyrm|mimic|hollow|snowbeast|duet|tick|orc (rises in front of you) - !dc boss kill")
            return
        }
        // In front of them, on the ground.
        local f    = QAngle(0, hPlayer.EyeAngles().y, 0).Forward()
        local eye  = hPlayer.EyePosition()
        local frac = DC_TraceLine(eye, eye + f * 400.0, hPlayer)
        local spot = eye + f * (400.0 * frac - 80.0)
        local gz   = d.SummonGroundZ(hPlayer, spot.x, spot.y, spot.z, 600.0)
        if (gz != null)
            spot = Vector(spot.x, spot.y, gz)
        local hb = d.StartBoss(kind, spot, hPlayer.EyeAngles().y + 180.0)
        // (2026-12-10) a duet's leader (!dc boss duet): its partner up beside it, as on the road
        if (hb != null && (kind in d.SecretBossCfg.bosses) && ("duo" in d.SecretBossCfg.bosses[kind]))
            d.DuetAddPartner(hb.GetScriptScope(), d.SecretBossCfg.bosses[kind].duo, spot, hPlayer.EyeAngles().y + 180.0)
        return
    }

    // (no "!dc stats reset" - round 12: the Tavern's records are the server's, never wiped in game)
    if (cmd == "stage")
    {
        d.StageAdmin(hPlayer, words) // Stages.nut
        return
    }

    if (cmd == "zombiepowers")
    {
        if (!on && !off)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFZombie powers are " + d.OnOff(d.ZombiePowers) + " - !dc zombiepowers on|off")
            return
        }
        d.SetZombiePowers(on, "admin")
        return
    }

    // (round 47 - the user: "admin commands to buff the KB for humans for the map session so a better playtest can be
    // done") !dc kb <x>: every human push on a zombie x this on top of the normal (1 = normal, 2 = twice as far) - it lasts
    // the map (the scripts are compiled once per map); !dc kb reset puts it back
    if (cmd == "perf")
        return d.AdminPerf(hPlayer, words)   // (2026-10-18: the live script state, what grew)
    if (cmd == "tour")
        return d.AdminTour(hPlayer, words)   // (2026-10-16: which Tavern tour)
    if (cmd == "farz")
        return d.AdminFarZ(hPlayer, words)   // (2026-10-16: the draw distance)
    if (cmd == "specview")
        return d.AdminSpecView(hPlayer, words)   // (2026-10-30: players can be spectated)
    if (cmd == "rooms")
        return d.AdminRooms(hPlayer, words)   // (2026-10-18: how many rooms per stage)
    if (cmd == "limit" && (words.len() == 1 || (words.len() >= 3 && (words.top().tolower() == "block" || words.top().tolower() == "unblock"))))
        return d.AdminClassBlock(hPlayer, words)   // (2026-10-25: a class switched off)
    if (cmd == "knives")
        return d.AdminKnives(hPlayer, words)   // (2026-10-16: knife hits by class)
    if (cmd == "portal")
        return d.AdminPortal(hPlayer, words)   // (2026-10-16: a zombie fresh through a portal)
    if (cmd == "kb")
    {
        local pc = d.PushCfg
        if (!("humansDefault" in pc))
            pc.humansDefault <- pc.humans
        local now = pc.humans / pc.humansDefault
        if (arg == "")
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFHuman knockback is x" + (now * 100.0 + 0.5).tointeger() / 100.0
                + " \x07AAAAAA- !dc kb <0.25-4> (1 = normal) | !dc kb reset")
            return
        }
        local x = 1.0
        if (arg != "reset")
        {
            // (the scripts critic: "1,5" read as 1 - a comma is a decimal point; anything else not a number is refused)
            local s_ = ""
            foreach (ch in arg)
                s_ += (ch == ',') ? "." : ch.tochar()
            local okNum = s_.len() > 0
            foreach (ch in s_)
                if (!((ch >= '0' && ch <= '9') || ch == '.'))
                    okNum = false
            try { x = okNum ? s_.tofloat() : -1.0 } catch (e) { x = -1.0 }
            if (x < 0.25 || x > 4.0)
            {
                d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] !dc kb takes 0.25 to 4 (1 = normal, 2 = twice as far)")
                return
            }
        }
        pc.humans = pc.humansDefault * x
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFHuman knockback set to x" + (x * 100.0 + 0.5).tointeger() / 100.0
            + ((x == 1.0) ? " (normal)" : " for this map") + " \x07AAAAAA(" + who + ")")
        return
    }

    // (round 47 - the user: "40 humans attacking with all audio hearable" / "put attack sound effects on the clientside" -
    // "just an admin command") !dc atksnd all|near|self: who hears the left click's swing + hit - lasts the map
    if (cmd == "atksnd")
    {
        local sc = d.SoundCfg
        local what = { all = "everyone in range", near = "only players close by", self = "only the player attacking" }
        if (!(arg in what))
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFAttack sounds: " + sc.attackMode + " (" + what[sc.attackMode]
                + ") \x07AAAAAA- !dc atksnd all|near|self (the left click's swing + hit; abilities unchanged)")
            return
        }
        sc.attackMode = arg
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFAttack sounds: " + arg + " - heard by " + what[arg] + " \x07AAAAAA(" + who + ")")
        return
    }

    if (cmd == "settings")
    {
        d.ApplyMapSettings(true)
        local list = ""
        foreach (c in d.MapSettingsCfg.commands)
            list += ((list == "") ? "" : ", ") + c[1]
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFMap settings sent again \x07AAAAAA(" + who + ")")
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAA" + list)
        return
    }

    if (cmd == "cammode")
    {
        if (!d.SetCameraMode(arg))
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFCamera mode is " + d.CameraCfg.mode + " - !dc cammode viewcontrol|observer \x07AAAAAA(observer: the engine's own third person - voice chat at full volume, no shoulder view)")
            return
        }
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFCamera mode: " + arg + " \x07AAAAAA(" + who + ")")
        return
    }

    if (cmd == "camdebug")
    {
        ::DC_CameraDebug()
        return
    }

    if (cmd == "killskeletons")
    {
        d.KillAllSummons()
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFAll skeletons removed \x07AAAAAA(" + who + ")")
        return
    }

    if (cmd == "skelhud")
    {
        if (arg == "up")
            ::DC_SkeletonHudHigher()
        else if (arg == "down")
            ::DC_SkeletonHudLower()
        else
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc skelhud up|down")
        return
    }

    if (cmd == "admin")
    {
        if (arg == "")
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc admin <player>")
            return
        }
        local target = d.AdminPickPlayer(hPlayer, arg)
        if (target == null)
            return
        if (d.IsBot(target))
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] That's a bot.")
            return
        }
        d.GrantAdmin(target, hPlayer)
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + d.PlayerName(target) + " has admin access now.")
        return
    }

    if (cmd == "admins")
    {
        local names = ""
        foreach (k, n in d.Admins)
            names += ((names == "") ? "" : ", ") + n
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFAdmins this session: " + names)
        return
    }

    if (cmd == "limit")
    {
        if (words.len() == 1)
        {
            foreach (team in [DC_HUMAN_TEAM, DC_ZOMBIE_TEAM])
            {
                local line = "\x07FFD700[ADMIN] \x07FFFFFF" + ((team == DC_ZOMBIE_TEAM) ? "Zombie" : "Human") + " limits:"
                foreach (role in d.RolesFor(team))
                {
                    local cfg = d.Models[role]
                    line += "  " + d.ClassName(role) + " " + (("maxCount" in cfg) ? cfg.maxCount : "-")
                }
                d.Print(hPlayer, DC_PRINT_CHAT, line)
            }
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAA!dc limit <class> <n|none>   !dc limit reset")
            return
        }
        if (arg == "reset")
        {
            d.ResetClassLimits()
            d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFEvery class is back to its own limit.")
            return
        }
        if (words.len() < 3)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc limit <class> <n|none>  (e.g. !dc limit mage 3)")
            return
        }
        local nw = words[words.len() - 1].tolower()
        local n = null
        if (nw == "none" || nw == "off" || nw == "0" || nw == "-")
            n = 0
        else
            try { n = nw.tointeger() } catch (e) { n = null }
        if (n == null || n < 0)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] '" + nw + "' isn't a number (or none).")
            return
        }
        local names = words.slice(1, words.len() - 1)
        local role = null
        foreach (team in [DC_HUMAN_TEAM, DC_ZOMBIE_TEAM])
        {
            local parsed = d.ParseClassWords(names, team)
            if (role == null && ("roles" in parsed) && parsed.roles.len() > 0)
                role = parsed.roles[0]
        }
        if (role == null)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] No class called '" + d.JoinList(names) + "'.")
            return
        }
        if (d.DefaultRolesFor(d.RoleTeam(role)).find(role) != null && n > 0)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] " + d.ClassName(role) + " is a default class - there's always room in it (what everyone gets when the rest are full).")
            return
        }
        d.SetClassLimit(role, n)
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + d.ClassName(role) + ": " + ((n > 0) ? "up to " + n + " per team" : "no limit") + " now.")
        return
    }

    if (cmd == "givegold" || cmd == "takegold" || cmd == "unbuy")
    {
        d.GoldAdminCommand(hPlayer, words)   // (2026-12-21: testing the shop - achievements.nut)
        return
    }
    if (cmd == "giveach" || cmd == "takeach")
    {
        d.AchAdminCommand(hPlayer, words)   // (round 24: testing - achievements.nut)
        return
    }
    // (round 47) !dc restrict <player> / !dc unrestrict <player> / !dc restricted
    if (cmd == "restrict" || cmd == "unrestrict")
    {
        if (arg == "")
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc " + cmd + " <player>  \x07AAAAAA(restricted: the default class only, both teams, until the map changes - !dc restricted lists them)")
            return
        }
        local target = d.AdminPickPlayer(hPlayer, arg)
        if (target == null)
            return
        local key = d.RestrictKey(target)
        local name = d.PlayerName(target)
        if (key == null)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] " + name + "'s SteamID isn't confirmed yet (or it's a bot) - try again in a moment.")
            return
        }
        if (cmd == "restrict")
        {
            if (key in d.Restricted)
            {
                d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + name + " is restricted already.")
                return
            }
            d.Restricted[key] <- name
            local tidx = target.entindex()
            local data = (tidx in d.Players) ? d.Players[tidx] : null
            if (data != null && !data.dying && target.IsAlive())
            {
                local to = d.RestrictedRole(target, data.role)
                if (to != data.role)
                    d.SwitchClass(data, to)
            }
            d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + name + " is restricted to the default classes until the map changes \x07AAAAAA(" + who + ")")
            d.Print(target, DC_PRINT_CHAT, "\x07FF6666An admin restricted you: you can only be the default class (on both teams) until the map changes.")
        }
        else
        {
            if (!(key in d.Restricted))
            {
                d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + name + " isn't restricted.")
                return
            }
            delete d.Restricted[key]
            d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + name + " may pick any class again \x07AAAAAA(" + who + ")")
            d.Print(target, DC_PRINT_CHAT, "\x0766FF66An admin lifted your restriction - every class is open to you again (from your next class).")
        }
        return
    }
    if (cmd == "restricted")
    {
        if (d.Restricted.len() == 0)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFNobody is restricted on this map.")
            return
        }
        local names = []
        foreach (k, n in d.Restricted)
            names.append(n)
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFRestricted until the map changes: " + d.JoinList(names))
        return
    }

    if (cmd == "setclass")
    {
        if (words.len() < 3)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF!dc setclass <player> <class>  (e.g. !dc setclass bob knight)")
            return
        }
        local target = d.AdminPickPlayer(hPlayer, arg)
        if (target == null)
            return

        local tidx = target.entindex()
        local data = (tidx in d.Players) ? d.Players[tidx] : null
        if (data == null || data.dying || !target.IsAlive())
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] " + d.PlayerName(target) + " isn't alive with a class right now.")
            return
        }

        local team   = d.ClassTeamOf(target)
        // (b1, later - the user: "As an admin ... set people the special modes classes like sephiroth to zombies and cloud to
        // humans same goes for the lotr mode") a class off the team's list - a mode's (Cloud, Sephiroth, the White Knight,
        // Gandalf, the Balrog, the Troll) - by its name first; then the team's own classes as before
        local modeRole = d.AdminModeRole(words.slice(2), team)
        local parsed = (modeRole != null) ? { roles = [modeRole] } : d.ParseClassWords(words.slice(2), team)
        if (!("roles" in parsed) || parsed.roles.len() == 0)
        {
            d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] Not a " + d.TeamWord(team) + " class: " + d.JoinList(words.slice(2)))
            foreach (line in d.ClassLines(team))
                d.Print(hPlayer, DC_PRINT_CHAT, line)
            local extra = d.AdminModeRoleNames(team)
            if (extra != "")
                d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFMode classes: " + extra)
            return
        }

        local role = parsed.roles[0]
        if (role != data.role)
            d.SwitchClass(data, role)
        d.Print(target, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFFAn admin made you a " + d.ClassName(role) + ".")
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + d.PlayerName(target) + " is now a " + d.ClassName(role) + ".")
        return
    }

    d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] Unknown command '" + cmd + "'.")
    d.AdminHelp(hPlayer)
}
