// =============================================================================
// Stages.nut - the map's stages (levels). Included by MapManager.nut.
//
// The map is played in stages: Warmup -> Stage 1 -> Stage 2 -> ... Beating a
// stage moves the NEXT round on to the next stage; losing a round keeps
// everyone on the stage they're on. It lasts until the map changes (a fresh
// map starts on Warmup again).
//
// HAMMER
//   Every round, just after it starts, the script triggers the logic_relay of
//   the stage being played (StageCfg.stages below):
//       dc_stage_warmup   dc_stage_1   dc_stage_2
//   and then dc_stage_any (every round, whatever the stage). Use them to set
//   the stage up: open its doors, teleport everyone to its area, enable its
//   triggers...
//
//   When the humans BEAT the stage (they escaped, the boss died) - from any
//   output, e.g. the trigger_once at the escape:
//       OnStartTouch -> mapmanager -> CallScriptFunction -> DC_StageComplete
//   The round plays out as usual; the NEXT round starts on the next stage.
//   A second call in the same round does nothing. dc_stage_complete (a relay)
//   is triggered when a stage is beaten.
//   Also (RunScriptCode on mapmanager, or CallScriptFunction without the brackets):
//       DC_StageComplete()     beat this stage
//       DC_StageSet(2)         the next round plays stage 2 (0 = Warmup)
//       DC_StageReset()        the next round is Warmup again
//
//   Helpers for building a stage (CallScriptFunction on mapmanager):
//       DC_StageStart   every living player to the stage's start: the
//                       info_teleport_destinations named dc_stage_start_<id>
//                       (e.g. dc_stage_start_2 - put a dozen or so; players are
//                       spread over them), facing the way they face
//       DC_StageBoss    a random boss (never the same one twice in a row) rises
//                       at the info_target dc_stage_boss_<id>, facing its way
//                       (a stage with `boss` in StageCfg: always that one - once
//                       a round). When it dies: the relay dc_stage_boss_dead_<id>
//                       (as well as dc_boss_dead)
//       DC_StageEscape  (from a trigger's OnStartTouch) the player who touched it
//                       to the next of the destinations dc_stage_escape_<id> -
//                       each escaping human gets their own spot
//
//   HOLDS - "defend here until the gate opens" (RunScriptCode on mapmanager,
//   e.g. from a trigger_once the humans walk into):
//       DC_StageHold(3)     starts this stage's hold 3 (StageCfg.holds): its
//                           countdown on everyone's screen ("HOLD THE RIVER
//                           CROSSING! - The Forest Gate opens in 25s"), and when
//                           it runs out the relay dc_stage_hold_<id>_<n> (e.g.
//                           dc_stage_hold_1_3) - open the door / BreakUnlock()
//                           the barricade from it. Once a round per hold.
//
//   SPAWNS - a trigger_multiple over the spawn room, enabled by the stage's
//   relay: OnStartTouch -> mapmanager -> RunScriptCode -> DC_StageSpawn()
//   sends whoever (re)spawns there on into the stage:
//       zombies to the info_teleport_destinations dc_stage_zombies_<id>_<n>,
//       humans  to dc_stage_humans_<id>_<n> (n = 0: the start, dc_stage_start_<id>)
//       DC_StageZombiesTo(n) / DC_StageHumansTo(n)   moves them on as the humans
//                           get further (both start at 0)
//   DC_StageGather(n)   every living human who isn't near the destinations
//                       dc_stage_gather_<id>_<n> (within StageCfg.gatherRadius of
//                       their middle) is brought to them - nobody's left outside
//                       when a boss arena shuts
//   DC_StageFall()      (a trigger under the way out) a human who jumped lands at
//                       the escape (dc_stage_escape_<id>) and the stage is won;
//                       a zombie who jumped dies
//   DC_StageNuke()      the end: every zombie dies, wherever they are - and so
//                       does any human who isn't near the info_target
//                       dc_stage_safe_<id> (StageCfg.safeRadius): left behind
//
// FOR OTHER SCRIPTS
//   DungeonCartoon.Stage          0 = Warmup, 1 = Stage 1, 2 = Stage 2...
//   DungeonCartoon.StageId()      "warmup", "1", "2" (the stage's id)
//   DungeonCartoon.StageName()    "Warmup", "Stage 1"...
//   DungeonCartoon.StageWon       true once this round's stage has been beaten
//
// Stages that aren't built yet: ready = false. They're skipped - after the
// last ready stage the map goes back to `loopTo` (Stage 1) and says the next
// one is coming soon. To add a stage: add a line to `stages` (and its relay
// in Hammer).
// Admins: !dc stage (where we are) / !dc stage warmup|1|2|next|reset [now]
// =============================================================================

DungeonCartoon.StageCfg <- {
    stages = [
        { id = "warmup", name = "Warmup",  relay = "dc_stage_warmup", ready = true }
        { id = "1",      name = "The Sunken Crypt",   relay = "dc_stage_1", ready = true } // (the adventure stages - Journey.nut; their maps and holds: MapData.nut)
        { id = "2",      name = "The Frostbound Keep", relay = "dc_stage_2", ready = true }
        { id = "3",      name = "The Ember Keep",     relay = "dc_stage_3", ready = true }
        { id = "4",      name = "The Golden Vault",   relay = "dc_stage_4", ready = true }
        // DEV Mode (round 13 - the user): for testing the map - nothing is played, the warmup never ends, everyone may
        // use the !dc commands (!dc goto ...), nothing counts towards the Tavern's records. Not in the stage loop.
        { id = "dev",    name = "DEV Mode",           relay = "dc_stage_dev", ready = false }
        // The Marathon (round 14 - the user): all four stages in ONE round, the survivors carrying on from one to the
        // next (a break at the Marathon Camp between them - classes changed there), firebombs coming back. Journey.nut.
        { id = "marathon", name = "Marathon",         relay = "dc_stage_marathon", ready = false }
        // (round 40 - the user: "a fifth and final stage" ... then: "stage 5 intead of being voted for we make it part of
        // the main questline ... after stage 5 is beaten we go straight to marathon mode") - STAGE 5 comes after the
        // Golden Vault (its rooms: MapData.nut - lost: played again; won: the Marathon next, by itself - StageComplete).
        // (Here, after DEV Mode and the Marathon: their places in the list - the admin room's buttons - stay as they were)
        { id = "5",        name = "The Infernal Rift", relay = "dc_stage_5", ready = true }
    ]
    // Each stage's holds (DC_StageHold(n)): n -> where to hold, what opens, how long.
    //   kind: "door" (it opens by itself), "break" (a barricade - it can be broken
    //   once the time's up), "jump" (the way out opens)
    //   optional: title (instead of "HOLD <place>!"), line (the countdown, %d = seconds),
    //   doneTitle / doneHint (when it's over), screen = false (chat only - e.g. during
    //   a boss fight, whose callouts use the same screen lines)
    holds = {
        ["1"] = [
            null
            { place = "the camp", what = "Camp Gate", kind = "door", time = 20 }
            { place = "the farm", what = "Farm Barricade", kind = "break", time = 25 }
            { place = "the village", what = "Village Gate", kind = "door", time = 25 }
            { place = "the riverside", what = "Mill Barricade", kind = "break", time = 25 }
            { place = "the forest", what = "Forest Gate", kind = "door", time = 30 }
            { place = "the lakeside", what = "Lakeside Barricade", kind = "break", time = 25 }
            { place = "the ruins", what = "Ruin Gate", kind = "door", time = 25 }
            { place = "the mine", what = "Mine Rubble", kind = "break", time = 30 }
            { place = "the long bridge", what = "Bridge Barricade", kind = "break", time = 20 }
            { place = "the lumber camp", what = "Palisade Gate", kind = "door", time = 25 }
            { place = "the castle gate", what = "Castle Gate", kind = "door", time = 30 }
            { place = "the arena", what = "Arena Gate", kind = "door", time = 10, title = "THE BLACK KNIGHT AWAITS!", line = "The arena gate shuts in %ds - get inside!", doneTitle = "THE ARENA IS SEALED!", doneHint = "Defeat the Black Knight!" }
            { place = "the arena gate", what = "Arena Gate", kind = "door", time = 35, title = "The zombies are at the gate!", line = "They break through in %ds.", doneTitle = "THE ZOMBIES BROKE THROUGH!", doneHint = "They're in the arena - watch your backs!", screen = false }
            { place = "the beacon", what = "Sky Bridge", kind = "door", time = 30, title = "LIGHT THE BEACON - HOLD!", line = "The Sky Bridge rises in %ds", doneTitle = "THE SKY BRIDGE RISES!", doneHint = "Cross it to the far isle - then hold the zombies off!" }
            { place = "the sky bridge", what = "", kind = "final", time = 30, title = "CROSS THE SKY BRIDGE!", line = "The bridge falls in %ds - get across!", doneTitle = "THE BRIDGE FALLS!", doneHint = "The isles are yours." }
        ]
    }
    gatherRadius  = 1600.0 // DC_StageGather: humans farther than this from the destinations' middle are brought in
    safeRadius    = 2000.0 // DC_StageNuke: a human this close to dc_stage_safe_<id> is safe (zombies never are)
    holdColor     = "255 210 60"
    holdDoneColor = "120 255 120"
    holdSound     = DC_Sfx("callout")
    winSound      = DC_Sfx("stage_won")      // the humans won the stage: a fanfare (made for the map - fanfare.py)
    tickSound     = DC_Sfx("reach_tick")     // a hold's last seconds (round 16b)...
    tickFrom      = 5                        // ...from this many seconds left
    loopTo        = 1                    // after the last ready stage: back to this one (index in `stages`)
    anyRelay      = "dc_stage_any"       // triggered every round, after the stage's own relay
    completeRelay = "dc_stage_complete"  // triggered when a stage is beaten
    relayDelay    = 0.3                  // after the round starts (the map's entities have to exist first)
    announce      = true                 // "Stage 1 of 2 - Stage 1" in chat every round
}

// Kept across rounds (this file runs again every round - see MapManager.nut).
DC_Keep("Stage", 0)            // the stage being played
DC_Keep("StageWon", false)     // beaten this round...
DC_Keep("StageNext", 0)        // ...so the next round plays this one
DC_Keep("StageStartedAt", -100.0)

::DC_StageComplete <- function() { DungeonCartoon.StageComplete() }
::DC_StageStart    <- function() { DungeonCartoon.StageTeleportAll("dc_stage_start_" + DungeonCartoon.StageId()) }
::DC_StageBoss     <- function() { DungeonCartoon.StageBoss() }
::DC_StageEscape   <- function() { DungeonCartoon.StageEscape(("activator" in this) ? this.activator : null) }
DC_EveryRound(function() { DungeonCartoon.StageEscapeN <- 0; DungeonCartoon.StageBossUp <- false; DungeonCartoon.Holds <- {} })
::DC_StageHold     <- function(n) { DungeonCartoon.StageHold(n) }
// A barricade's blocker (the func_brush over it: nobody jumps its crates) is switched off when the barricade breaks -
// and CS:S keeps func_brush over a round restart as it was: every round, all of them back on.
DC_EveryRound(function() {
    for (local e = null; e = Entities.FindByClassname(e, "func_brush"); )
    {
        local n = e.GetName()
        if (n.find("dc_over_") == 0 || (n.find("dc_room_") == 0 && n.find("_over") != null))
            EntFireByHandle(e, "Enable", "", 0.0, null, null)
        else if (n.find("dc_room_") == 0 && n.find("_stones") != null)
            EntFireByHandle(e, "Disable", "", 0.0, null, null)   // (round 45: a fallen bridge's stepping stones - gone again)
    }
})
DC_EveryRound(function() { DungeonCartoon.StageSpots <- { zombies = 0, humans = 0 }; DungeonCartoon.StageSpawnN <- {}; DungeonCartoon.StageNuked <- false })
::DC_StageSpawn     <- function() { DungeonCartoon.StageSpawn(DC_Caller(this)) } // (from !activator or mapmanager - Journey.nut)
::DC_StageZombiesTo <- function(n) { DungeonCartoon.StageSpots.zombies = n.tointeger() }
::DC_StageHumansTo  <- function(n) { DungeonCartoon.StageSpots.humans = n.tointeger() }
::DC_StageGather    <- function(n) { DungeonCartoon.StageGather(n) }
::DC_StageFall      <- function() { DungeonCartoon.StageFall(DC_Caller(this)) }
::DC_StageNuke      <- function() { DungeonCartoon.StageNuke() }
DC_Keep("StageLastBoss", null) // (DC_StageBoss: not the same one twice in a row)
::DC_StageSet      <- function(n) { DungeonCartoon.StageSet(n) }
::DC_StageReset    <- function() { DungeonCartoon.StageSet(0) }

// (the Marathon: the stage its run is on now - everything that plays a stage reads this)
function DungeonCartoon::StageId()
{
    local id = DungeonCartoon.StageCfg.stages[DungeonCartoon.Stage].id
    return (id == "marathon") ? DungeonCartoon.MarathonLegId() : id
}
function DungeonCartoon::StageName()
{
    local st = DungeonCartoon.StageCfg.stages[DungeonCartoon.Stage]
    if (st.id != "marathon")
        return st.name
    local id = DungeonCartoon.MarathonLegId()
    foreach (s in DungeonCartoon.StageCfg.stages)
        if (s.id == id)
            return s.name
    return st.name
}
function DungeonCartoon::MarathonOn() { return DungeonCartoon.StageCfg.stages[DungeonCartoon.Stage].id == "marathon" }
function DungeonCartoon::DevMode()   { return DungeonCartoon.StageId() == "dev" } // (see StageCfg - the DEV Mode stage)

// How many stages are playable (not counting Warmup).
function DungeonCartoon::StagesReady()
{
    local n = 0
    foreach (i, st in DungeonCartoon.StageCfg.stages)
        if (i > 0 && st.ready)
            n++
    return n
}

// The stage after `i` that's ready - or loopTo if there isn't one.
function DungeonCartoon::StageAfter(i)
{
    local list = DungeonCartoon.StageCfg.stages
    for (local k = i + 1; k < list.len(); k++)
        if (list[k].ready)
            return k
    return DungeonCartoon.StageCfg.loopTo
}

// "warmup", "1", "next"... -> an index, or null.
function DungeonCartoon::StageFromWord(w)
{
    w = w.tostring().tolower()
    local list = DungeonCartoon.StageCfg.stages
    if (w == "next")
        return DungeonCartoon.StageAfter(DungeonCartoon.Stage)
    if (w == "reset" || w == "0" || w == "w")
        return 0
    foreach (i, st in list)
        if (st.id.tolower() == w || st.name.tolower() == w)
            return i
    return null
}

// Every living player to the destinations named `name`, spread over them.
function DungeonCartoon::StageTeleportAll(name)
{
    local dests = []
    for (local e = null; e = Entities.FindByName(e, name); )
        dests.append(e)
    if (dests.len() == 0)
    {
        printl("[DC] stage: no entity named " + name + " to send the players to")
        return 0
    }
    local n = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsAlive())
            continue
        local d = dests[n % dests.len()]
        p.SetAbsVelocity(Vector(0, 0, 0))
        p.SetAbsOrigin(d.GetOrigin())   // (right on it - round 20, the user: an offset put players in walls and props)
        try { p.SnapEyeAngles(QAngle(0, d.GetAngles().y, 0)) } catch (e) {}
        DungeonCartoon.TavernSpeedCheckPlayer(p) // (out of the Tavern: normal speed at once)
        n++
    }
    return n
}

// One player to the next escape spot (dc_stage_escape_<id>).
function DungeonCartoon::StageEscape(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || !p.IsAlive())
        return false
    local dests = DungeonCartoon.StageDests("dc_stage_escape_" + DungeonCartoon.StageId())
    if (dests.len() == 0)
        return false
    DungeonCartoon.StageSendTo(p, dests, DungeonCartoon.StageEscapeN++)
    return true
}

// Every entity named `name`.
function DungeonCartoon::StageDests(name)
{
    local out = []
    for (local e = null; e = Entities.FindByName(e, name); )
        out.append(e)
    return out
}

// Player p to the n-th of `dests` (more players than spots: a little around them), facing its way.
function DungeonCartoon::StageSendTo(p, dests, n)
{
    local d = dests[n % dests.len()]
    // right on the spot's origin, every player (round 20 - the user: the 3 x 3 spread round it put players in walls and
    // props and they got stuck; the spot itself is checked clear by the map's generator - vmflib place_spots)
    p.SetAbsVelocity(Vector(0, 0, 0))
    p.SetAbsOrigin(d.GetOrigin())
    try { p.SnapEyeAngles(QAngle(0, d.GetAngles().y, 0)) } catch (e) {}
    DungeonCartoon.TavernSpeedCheckPlayer(p) // (out of the Tavern: normal speed at once)
}

// Someone (re)spawned in the spawn room: on into the stage (zombies behind the humans).
function DungeonCartoon::StageSpawn(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || !p.IsAlive())
        return false
    if (DungeonCartoon.JourneyOn())
        return DungeonCartoon.JourneySpawn(p) // (an adventure stage - Journey.nut)
    local id = DungeonCartoon.StageId()
    local sp = DungeonCartoon.StageSpots
    local name = (p.GetTeam() == DC_ZOMBIE_TEAM) ? "dc_stage_zombies_" + id + "_" + sp.zombies
        : ((sp.humans == 0) ? "dc_stage_start_" + id : "dc_stage_humans_" + id + "_" + sp.humans)
    local dests = DungeonCartoon.StageDests(name)
    if (dests.len() == 0)
    {
        printl("[DC] stage: no entity named " + name + " to send a spawning player to")
        return false
    }
    if (!(name in DungeonCartoon.StageSpawnN))
        DungeonCartoon.StageSpawnN[name] <- 0 // (each spot fills up on its own)
    DungeonCartoon.StageSendTo(p, dests, DungeonCartoon.StageSpawnN[name]++)
    return true
}

// Every living human who isn't near dc_stage_gather_<id>_<n> is brought there.
function DungeonCartoon::StageGather(n)
{
    local dests = DungeonCartoon.StageDests("dc_stage_gather_" + DungeonCartoon.StageId() + "_" + n)
    if (dests.len() == 0)
        return 0
    local mid = Vector(0, 0, 0)
    foreach (d in dests)
        mid += d.GetOrigin()
    mid = mid * (1.0 / dests.len())
    local r = DungeonCartoon.StageCfg.gatherRadius
    local k = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
            continue
        local o = p.GetOrigin()
        if ((o - mid).Length2D() <= r && fabs(o.z - mid.z) < 600.0)
            continue
        DungeonCartoon.StageSendTo(p, dests, k++)
    }
    if (k > 0)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AAAAAA(" + k + " straggler" + ((k == 1) ? "" : "s") + " pulled in)")
    return k
}

// Someone jumped off the way out.
function DungeonCartoon::StageFall(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || !p.IsAlive())
        return
    if (p.GetTeam() == DC_HUMAN_TEAM)
    {
        if (DungeonCartoon.StageEscape(p))
            DungeonCartoon.StageComplete()
    }
    else
        p.TakeDamage(1000000.0, 0, null)
}

// A human the nuke spares: near dc_stage_safe_<id> - or in the stage's safe room (Journey.nut).
function DungeonCartoon::NukeSafe(p, safe, r)
{
    if (safe != null && (p.GetOrigin() - safe.GetOrigin()).Length() <= r)
        return true
    local sr = DungeonCartoon.JourneySafeRoom()   // (round 40: or the room a no-world stage was won in)
    if (sr > 0 && DungeonCartoon.RoomOf(p) == sr)
        return true
    // (round 40: Stage 5 - through the portal home: back in the Tavern)
    // (round 42 - the user: humans can !ztele to the spawn - only those who came through the portal count as home)
    local j = DungeonCartoon.Journey
    return DungeonCartoon.JourneyNoWorld() && ("InSafeZone" in DungeonCartoon) && DungeonCartoon.InSafeZone(p)
        && ("home" in j) && (p.entindex() in j.home)
}

// The end: every zombie dies; so does a human who isn't near dc_stage_safe_<id> (or in the safe room).
// (round 47 - the user: "every single zombie no matter where they are needs to die when a stage is won") a zombie dies
// WHEREVER it is and whatever it carries: in a safe zone (the Tavern - where the round's dead come back as zombies), on a
// boss fight's balcony, with an Ankh, in god mode, or with m_takedamage 0 left over from a human's Aegis / Immunity /
// cutscene - NukeKill. And again a moment later: any zombie still standing (or come back since) goes too.
DC_EveryRound(function() { DungeonCartoon.Nuking <- false })
function DungeonCartoon::NukeKill(p)
{
    DungeonCartoon.Nuking = true
    try
    {
        NetProps.SetPropInt(p, "m_takedamage", 2)
        p.TakeDamage(1000000.0, 0, null)
        if (p.IsAlive() && p.GetTeam() == DC_ZOMBIE_TEAM)
        {
            p.SetHealth(1)
            p.TakeDamage(1000000.0, 0, null)
        }
    }
    catch (e) {}
    DungeonCartoon.Nuking = false
}

// (the damage hook - mapmanager.nut: first) true while the nuke kills a zombie: nothing may stop that damage
function DungeonCartoon::NukeDamage(dt)
{
    if (!DungeonCartoon.Nuking)
        return false
    local victim = ("const_entity" in dt) ? dt.const_entity : null
    return victim != null && victim.IsValid() && victim.IsPlayer() && victim.GetTeam() == DC_ZOMBIE_TEAM
}

function DungeonCartoon::NukeZombies()
{
    local list = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_ZOMBIE_TEAM)
            list.append(p)
    foreach (p in list)
        DungeonCartoon.NukeKill(p)
    return list.len()
}

function DungeonCartoon::StageNuke()
{
    local safe = Entities.FindByName(null, "dc_stage_safe_" + DungeonCartoon.StageId())
    local r = DungeonCartoon.StageCfg.safeRadius
    local n = DungeonCartoon.NukeZombies()
    local list = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && !DungeonCartoon.NukeSafe(p, safe, r))
            list.append(p)
    foreach (p in list)
    {
        p.TakeDamage(1000000.0, 0, null)
        n++
    }
    foreach (d in [0.3, 1.0, 2.5])
        DungeonCartoon.Later(d, function() { DungeonCartoon.NukeZombies() })   // (the stragglers - and anyone back since)
    if (!DungeonCartoon.StageNuked)
    {
        DungeonCartoon.StageNuked = true
        DungeonCartoon.StageVictory()
    }
    return n
}

// The humans won the stage (StageNuke - the zombies die): the news, a title on everyone's screen, the fanfare.
// (round 13 - the user: no bridge in this map - the zombies are left trapped in the dungeon, lost)
function DungeonCartoon::StageVictory()
{
    local name = DungeonCartoon.MarathonOn() ? "The Marathon" : DungeonCartoon.StageName()
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700VICTORY! \x07FFFFFFThe zombies are trapped in the dungeon - lost in its dark forever. \x07FFD700" + name + " is won!")
    DungeonCartoon.ScreenText(null, 3, "VICTORY!", "255 215 0", -1, DungeonCartoon.GuideCfg.calloutY, 5.0, 0.2, 1.2)
    DungeonCartoon.ScreenText(null, 2, "The zombies are trapped in the dungeon, lost forever\n" + name + " is won!", "255 255 255", -1, DungeonCartoon.GuideCfg.hintY, 5.0, 0.4, 1.2)
    local snd = DungeonCartoon.PickSound(DungeonCartoon.StageCfg.winSound)
    if (snd == null)
        return
    PrecacheSound(snd)
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid())
            EmitSoundEx({ sound_name = snd, channel = 0, volume = 1.0, sound_level = 0, pitch = 100, filter_type = 4, entity = p })
}

// A hold's last seconds: a tick to everyone, a little higher each second.
function DungeonCartoon::HoldTick(left)
{
    local snd = DungeonCartoon.PickSound(DungeonCartoon.StageCfg.tickSound)
    if (snd == null)
        return
    PrecacheSound(snd)
    local pitch = 100 + (DungeonCartoon.StageCfg.tickFrom - left) * 9
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && !DungeonCartoon.IsBot(p))
            EmitSoundEx({ sound_name = snd, channel = 0, volume = 0.9, sound_level = 0, pitch = pitch, filter_type = 4, entity = p })
}

// A random boss at this stage's dc_stage_boss_<id>.
function DungeonCartoon::StageBoss()
{
    local name = "dc_stage_boss_" + DungeonCartoon.StageId()
    local spot = Entities.FindByName(null, name)
    if (spot == null)
    {
        printl("[DC] stage: no entity named " + name + " for the boss to rise at")
        return null
    }
    local st = DungeonCartoon.StageCfg.stages[DungeonCartoon.Stage]
    local kind = null
    if (("boss" in st) && (st.boss in DungeonCartoon.BossTypes))
    {
        if (DungeonCartoon.StageBossUp)
            return null // (its boss, once a round)
        kind = st.boss
    }
    else
    {
        local kinds = []
        foreach (k, t in DungeonCartoon.BossTypes)
            if (k != DungeonCartoon.StageLastBoss)
                kinds.append(k)
        kinds.sort()
        kind = kinds[RandomInt(0, kinds.len() - 1)]
    }
    DungeonCartoon.StageLastBoss = kind
    local h = DungeonCartoon.StartBoss(kind, spot.GetOrigin(), spot.GetAngles().y)
    if (h != null)
    {
        DungeonCartoon.StageBossUp = true
        h.GetScriptScope().stage <- DungeonCartoon.StageId() // (its death fires dc_stage_boss_dead_<id> - Bosses.nut)
    }
    return h
}

// -----------------------------------------------------------------------
// Holds
// -----------------------------------------------------------------------
function DungeonCartoon::HoldCfgOf(n)
{
    local all = DungeonCartoon.StageCfg.holds
    local id  = DungeonCartoon.StageId()
    if (!(id in all))
        return null
    local list = all[id]
    n = n.tointeger()
    return (n >= 0 && n < list.len()) ? list[n] : null
}

// "The Forest Gate opens in 12s"
function DungeonCartoon::HoldLine(c, left)
{
    if ("line" in c)
        return format(c.line, left)
    if (c.kind == "break")
        return "The " + c.what + " can be broken in " + left + "s"
    return "The " + c.what + " opens in " + left + "s"
}

function DungeonCartoon::HoldTitle(c)
{
    return ("title" in c) ? c.title : "HOLD " + c.place.toupper() + "!"
}

// Hold n of this stage starts (once a round).
function DungeonCartoon::StageHold(n)
{
    local c = DungeonCartoon.HoldCfgOf(n)
    n = n.tointeger()
    if (c == null)
    {
        printl("[DC] stage " + DungeonCartoon.StageId() + ": no hold " + n + " (StageCfg.holds)")
        return false
    }
    if (n in DungeonCartoon.Holds)
        return false
    local now = Time()
    DungeonCartoon.Holds[n] <- { n = n, c = c, ends = now + c.time, left = -1, done = false, ring = [] }
    if ("SetPieceHold" in DungeonCartoon)
        DungeonCartoon.SetPieceHold(n, c.time)   // (round 44: a set-piece room's moment - Journey.nut)
    DungeonCartoon.HoldRingShow(DungeonCartoon.Holds[n], DungeonCartoon.HoldFromBox)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + DungeonCartoon.HoldTitle(c) + " \x07FFFFFF" + DungeonCartoon.HoldLine(c, c.time) + (("line" in c) ? "" : "."))
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && !DungeonCartoon.IsBot(p))
            DungeonCartoon.SoundToPlayer(DungeonCartoon.StageCfg.holdSound, p, 0.7, 90)
    DungeonCartoon.HoldThink(now)
    return true
}

// The countdowns (from the shared think): the one ending first on screen, every
// second; a hold that has run out fires its relay.
function DungeonCartoon::HoldThink(now)
{
    local cfg  = DungeonCartoon.StageCfg
    local show = null
    foreach (n, h in DungeonCartoon.Holds)
    {
        if (h.done)
            continue
        if (now >= h.ends)
        {
            DungeonCartoon.HoldDone(h)
            continue
        }
        if (("screen" in h.c) && !h.c.screen)
            continue
        if (show == null || h.ends < show.ends)
            show = h
    }
    if (show == null)
        return
    local left = ceil(show.ends - now).tointeger()
    if (left == show.left)
        return
    show.left = left
    if (DungeonCartoon.CutsceneOn)
        return
    if (left >= 1 && left <= cfg.tickFrom)
        DungeonCartoon.HoldTick(left)   // (the last seconds: a tick, higher each second)
    DungeonCartoon.ScreenText(null, 3, DungeonCartoon.HoldTitle(show.c), cfg.holdColor, -1, DungeonCartoon.GuideCfg.calloutY, 1.3, 0.0, 0.3)
    DungeonCartoon.ScreenText(null, 2, DungeonCartoon.HoldLine(show.c, left), "255 255 255", -1, DungeonCartoon.GuideCfg.hintY, 1.3, 0.0, 0.3)
}

function DungeonCartoon::HoldDone(h)
{
    h.done = true
    DungeonCartoon.HoldRingKill(h)
    local c   = h.c
    local cfg = DungeonCartoon.StageCfg
    local title = ("doneTitle" in c) ? c.doneTitle : ((c.kind == "break") ? "BREAK THE " + c.what.toupper() + "!" : "THE " + c.what.toupper() + " IS OPEN - GO!")
    local hint  = ("doneHint" in c) ? c.doneHint : ((c.kind == "break") ? "It can be broken now - smash it and keep running!" : "Keep moving - the zombies are right behind you!")
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0778FF78" + title + " \x07FFFFFF" + hint)
    if (!("screen" in c) || c.screen)
    {
        DungeonCartoon.ScreenText(null, 3, title, cfg.holdDoneColor, -1, DungeonCartoon.GuideCfg.calloutY, 3.5, 0.05, 0.8)
        DungeonCartoon.ScreenText(null, 2, hint, "255 255 255", -1, DungeonCartoon.GuideCfg.hintY, 3.5, 0.05, 0.8)
    }
    DungeonCartoon.FireRelay("dc_stage_hold_" + DungeonCartoon.StageId() + "_" + h.n)
}

// The hold's zone, shown while it counts down (round 17 - the user: so new players know where to defend): a ring of
// gold glows on the floor round the zone that started it (its boxes - MapData HoldZones; a box next to another of the
// same hold is the same zone), a rounded rectangle just outside it. Gone when the hold is over. Not for "final" (a run, not a hold)
// or a chat-only one (screen = false).
// (round 45 - the user: "I have a timer in this room but I dont see the zone" - the dots were 8 over the zone's floor, inside
// the flagstone floors' stones (up to 26 high): lift - over any floor's tiles; a little bigger)
DungeonCartoon.StageCfg.holdRing <- { enabled = true, color = "255 210 60", spacing = 60.0, minDots = 12, maxDots = 30, scale = 0.6, pad = 24.0, corner = 48.0, near = 400.0, lift = 34.0 }
DungeonCartoon.HoldFromBox <- null   // (DC_HoldZoneAt: the box that started it)

// The boxes of hold n's zone - the one nearest `from` (a box), or the one a living human is nearest.
function DungeonCartoon::HoldZoneBoxes(n, from)
{
    local all = []
    foreach (b in DungeonCartoon.HoldZones)
        if (b.n == n)
            all.append(b)
    if (all.len() == 0)
        return []
    local gap = function(a, b) {
        local dx = (a.mx.x < b.mn.x) ? b.mn.x - a.mx.x : ((b.mx.x < a.mn.x) ? a.mn.x - b.mx.x : 0.0)
        local dy = (a.mx.y < b.mn.y) ? b.mn.y - a.mx.y : ((b.mx.y < a.mn.y) ? a.mn.y - b.mx.y : 0.0)
        local dz = (a.mx.z < b.mn.z) ? b.mn.z - a.mx.z : ((b.mx.z < a.mn.z) ? a.mn.z - b.mx.z : 0.0)
        return dx + dy + dz
    }
    local seed = (from != null && all.find(from) != null) ? from : null
    if (seed == null)
    {
        local bd = 1.0e12
        for (local p = null; p = Entities.FindByClassname(p, "player"); )
        {
            if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
                continue
            local o = p.GetOrigin()
            foreach (b in all)
            {
                local d = gap(b, { mn = o, mx = o })
                if (d < bd)
                {
                    bd = d
                    seed = b
                }
            }
        }
    }
    if (seed == null)
        seed = all[0]
    local out = [seed]
    local grew = true
    while (grew)
    {
        grew = false
        foreach (b in all)
            if (out.find(b) == null)
                foreach (g in out)
                    if (gap(b, g) <= DungeonCartoon.StageCfg.holdRing.near)
                    {
                        out.append(b)
                        grew = true
                        break
                    }
    }
    return out
}

function DungeonCartoon::HoldRingShow(h, from = null)
{
    local rc = DungeonCartoon.StageCfg.holdRing
    if (!rc.enabled || h.c.kind == "final" || (("screen" in h.c) && !h.c.screen))
        return 0
    local boxes = DungeonCartoon.HoldZoneBoxes(h.n, from)
    if (boxes.len() == 0)
        return 0
    local mn = Vector(boxes[0].mn.x, boxes[0].mn.y, boxes[0].mn.z), mx = Vector(boxes[0].mx.x, boxes[0].mx.y, boxes[0].mx.z)
    foreach (b in boxes)
    {
        if (b.mn.x < mn.x) mn.x = b.mn.x
        if (b.mn.y < mn.y) mn.y = b.mn.y
        if (b.mn.z < mn.z) mn.z = b.mn.z
        if (b.mx.x > mx.x) mx.x = b.mx.x
        if (b.mx.y > mx.y) mx.y = b.mx.y
    }
    // a rounded rectangle round it, a little outside it - dots evenly along its edge
    local cx = (mn.x + mx.x) * 0.5, cy = (mn.y + mx.y) * 0.5
    local hx = (mx.x - mn.x) * 0.5 + rc.pad, hy = (mx.y - mn.y) * 0.5 + rc.pad
    local r = rc.corner
    if (r > hx) r = hx
    if (r > hy) r = hy
    local sx = 2.0 * (hx - r), sy = 2.0 * (hy - r), arc = 1.5707963 * r
    local segs = [sy, arc, sx, arc, sy, arc, sx, arc]   // (up the east side, round, west along the north, round, ...)
    local around = 2.0 * (sx + sy) + 4.0 * arc
    local n = (around / rc.spacing).tointeger()
    if (n < rc.minDots) n = rc.minDots
    if (n > rc.maxDots) n = rc.maxDots
    local life = h.c.time + 5.0   // (in case it's never ended - a restart kills them anyway)
    for (local i = 0; i < n; i++)
    {
        local s = i * around / n, k = 0
        while (k < 7 && s > segs[k])
            s -= segs[k++]
        local x = 0.0, y = 0.0
        if (k % 2 == 0)
        {
            local side = [[cx + hx, cy - hy + r, 0.0, 1.0], [cx + hx - r, cy + hy, -1.0, 0.0], [cx - hx, cy + hy - r, 0.0, -1.0], [cx - hx + r, cy - hy, 1.0, 0.0]][k / 2]
            x = side[0] + side[2] * s
            y = side[1] + side[3] * s
        }
        else
        {
            local q = (k - 1) / 2   // (its corner: NE, NW, SW, SE)
            local a = q * 1.5707963 + ((r > 0.0) ? s / r : 0.0)
            x = ((q == 0 || q == 3) ? cx + hx - r : cx - hx + r) + cos(a) * r
            y = ((q == 0 || q == 1) ? cy + hy - r : cy - hy + r) + sin(a) * r
        }
        local spr = SpawnEntityFromTable("env_sprite", { origin = Vector(x, y, mn.z + rc.lift), model = DungeonCartoon.BossCfg.sprite,
            rendermode = 5, rendercolor = rc.color, renderamt = 235, scale = rc.scale, spawnflags = 1 })
        if (spr == null)
            continue
        EntFireByHandle(spr, "Kill", "", life, null, null)
        h.ring.append(spr)
    }
    return h.ring.len()
}

function DungeonCartoon::HoldRingKill(h)
{
    if (!("ring" in h))
        return
    foreach (e in h.ring)
        if (e.IsValid())
            e.Kill()
    h.ring = []
}

// The humans beat the stage: the next round moves on.
function DungeonCartoon::StageComplete()
{
    if (DungeonCartoon.MarathonOn())
        return DungeonCartoon.MarathonStageReached()   // (a run goes on - Journey.nut)
    if (DungeonCartoon.StageWon)
        return false
    local cfg  = DungeonCartoon.StageCfg
    local cur  = DungeonCartoon.Stage
    local next = DungeonCartoon.StageAfter(cur)
    // (round 40) after Stage 5 (the Golden Vault's next - the loop): the Marathon, by itself
    if (cfg.stages[cur].id == "5" && DungeonCartoon.StageIndexOf("marathon") != null)
        next = DungeonCartoon.StageIndexOf("marathon")
    DungeonCartoon.StageWon  = true
    DungeonCartoon.StageNext = next
    if (cur > 0 && ("StatStageWon" in DungeonCartoon))
        DungeonCartoon.StatStageWon(cfg.stages[cur].id)

    local list = cfg.stages
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + list[cur].name.toupper() + " COMPLETE!")
    if ("StageSummary" in DungeonCartoon)
        DungeonCartoon.StageSummary(cur)   // (round 45: the stage's summary card - stats.nut, the third session)
    // was there a stage after this one that just isn't built yet?
    local soon = null
    if (next <= cur)
        for (local k = cur + 1; k < list.len(); k++)
            if (!list[k].ready) { soon = list[k].name; break }
    if (soon != null)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFFFFF" + soon + " is coming soon - the journey goes back to \x07FFD700" + list[next].name + "\x07FFFFFF.")
    else   // (round 45 - the user: not "Next round" - "Next stage is" / "the journey continues")
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFFFFFThe journey continues - next stage: \x07FFD700" + list[next].name)
    DungeonCartoon.FireRelay(cfg.completeRelay)
    return true
}

// The next round plays stage `n` (0 = Warmup). restart: restart the round now.
function DungeonCartoon::StageSet(n, restart = false)
{
    n = n.tointeger()
    if (n < 0 || n >= DungeonCartoon.StageCfg.stages.len())
        return false
    DungeonCartoon.StageWon  = true // (so the next round starts it)
    DungeonCartoon.StageNext = n
    if (restart)
    {
        local sc = DungeonCartoon.ServerCommandEnt()
        if (sc != null && DungeonCartoon.StageCfg.stages[n].id == "marathon")
            sc.AcceptInput("Command", "mp_roundtime " + DungeonCartoon.MarathonCfg.roundTime, null, null)   // (before the restart: its round is long)
        if (sc != null)
            sc.AcceptInput("Command", "mp_restartgame 1", null, null)
    }
    return true
}

// a stage's index in StageCfg.stages by its id - null: none (round 40)
function DungeonCartoon::StageIndexOf(id)
{
    foreach (i, st in DungeonCartoon.StageCfg.stages)
        if (st.id == id)
            return i
    return null
}

// A round starts: move on if the last one was won, trigger this stage's relays.
// Called from round_start and when this file runs - only once a round.
function DungeonCartoon::StageRoundStart()
{
    local now = Time()
    if (now - DungeonCartoon.StageStartedAt < 2.0)
        return
    DungeonCartoon.StageStartedAt = now

    if (DungeonCartoon.StageWon)
    {
        DungeonCartoon.Stage    = DungeonCartoon.StageNext
        DungeonCartoon.StageWon = false
    }
    local cfg = DungeonCartoon.StageCfg
    if (DungeonCartoon.Stage < 0 || DungeonCartoon.Stage >= cfg.stages.len())
        DungeonCartoon.Stage = 0
    local st = cfg.stages[DungeonCartoon.Stage]
    if (st.id == "marathon")
        DungeonCartoon.MarathonFresh()   // (a new run - from its first stage)
    local relay = (st.id == "marathon") ? "dc_stage_" + DungeonCartoon.StageId() : st.relay   // (a run: its stage's own relay)

    local world = Entities.FindByClassname(null, "worldspawn")
    local fire = "DungeonCartoon.FireRelay(\"" + relay + "\"); DungeonCartoon.FireRelay(\"" + cfg.anyRelay + "\")"
    if (world != null)
        EntFireByHandle(world, "RunScriptCode", fire, cfg.relayDelay, null, null)
    else
    {
        DungeonCartoon.FireRelay(relay)
        DungeonCartoon.FireRelay(cfg.anyRelay)
    }

    DungeonCartoon.JourneyStart() // an adventure stage: its lobby, quest and rooms (Journey.nut)
    if ("StatRoundStart" in DungeonCartoon)
        DungeonCartoon.StatRoundStart()

    if (cfg.announce && st.id == "marathon")
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFA050MARATHON \x07FFFFFF- all four stages in one run. Survive a stage and you carry on to the next.")
    else if (cfg.announce)
    {
        // (round 40: by its own number - Stage 5 sits after DEV Mode and the Marathon in the list)
        local num = (st.id.len() == 1 && st.id >= "1" && st.id <= "9") ? st.id : DungeonCartoon.Stage.tostring()
        local of = (DungeonCartoon.Stage > 0) ? " \x07AAAAAA(stage " + num + " of " + DungeonCartoon.StagesReady() + ")" : ""
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700" + st.name.toupper() + of)
    }
}

// !dc stage ...
function DungeonCartoon::StageAdmin(hPlayer, words)
{
    local d = DungeonCartoon
    local list = d.StageCfg.stages
    if (words.len() < 2)
    {
        local line = "\x07FFD700[ADMIN] \x07FFFFFFPlaying: \x07FFD700" + d.StageName()
        if (d.StageWon)
            line += "\x07FFFFFF (beaten - next round: " + list[d.StageNext].name + ")"
        d.Print(hPlayer, DC_PRINT_CHAT, line)
        local ids = ""
        foreach (st in list)
            ids += ((ids == "") ? "" : "|") + st.id + (st.ready ? "" : "(not ready)")
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAA!dc stage " + ids + "|next|reset - add 'now' to restart the round straight away")
        return
    }
    local n = d.StageFromWord(words[1])
    if (n == null)
    {
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666[ADMIN] No stage '" + words[1] + "'.")
        return
    }
    local now = words.len() > 2 && words[2] == "now"
    d.StageSet(n, now)
    d.Print(null, DC_PRINT_CHAT, "\x07FFD700[ADMIN] \x07FFFFFF" + (now ? "Restarting on " : "Next round: ") + list[n].name
        + (list[n].ready ? "" : " \x07FF6666(not marked ready)") + " \x07AAAAAA(" + d.PlayerName(hPlayer) + ")")
}
DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.StageCfg.winSound)
DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.StageCfg.tickSound)
