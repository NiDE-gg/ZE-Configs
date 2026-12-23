// =============================================================================
// Journey.nut - a round of an adventure stage: the lobby, the trek across the
// world map, the dungeon's rooms. Included by MapManager.nut (after Music.nut).
//
//   1. THE LOBBY (the spawn room, JourneyCfg.lobbyTime): the quest is drawn
//      (QuestCfg - one of the stage's stories, at random) and told. The mother
//      zombies are picked here - and while the lobby lasts the humans CAN'T BE
//      HURT (no knife, no zombie powers: those are sealed). Class immunities
//      don't mix with it: when the lobby ends every one of them is ended too,
//      so nobody leaves still immune.
//   2. OUT: the humans are sent to the stage's start on the world map (the
//      info_targets dc_start_<stage id>, spread over them) - from that moment
//      they can be hurt - and zombieDelay later the zombies to the same spots.
//   3. THE TREK over the world map to the dungeon's entrance (the map's own
//      holds and gates). Its portal: RunScriptCode DC_RoomExit(0).
//   4. THE DUNGEON: a chain of rooms, drawn at the round's start
//      (JourneyCfg.stages[id].chain: fixed rooms, and slots filled at random
//      from a pool). Each room is its own sealed box; its way out is a trigger
//      -> RunScriptCode DC_RoomExit(<its id>) -> whoever touches it is sent to
//      the next room of THIS round's chain (the info_targets dc_room_<id>_in).
//      The first human into a room: the relay dc_room_<id>_enter, the room's
//      music, and from then on zombies who spawn later go to that room's
//      entrance. Zombies can't go into a room no human has reached yet, nor
//      into a sealed one (a boss arena, for a while):
//          DC_RoomSeal(id) / DC_RoomUnseal(id)   DC_RoomGather(id) (every living
//          human not in it is brought in)   DC_RoomBoss(id) (its boss - the
//          room's `boss` - rises at dc_room_<id>_boss; when it dies: the relay
//          dc_room_<id>_boss_dead)
//
// BOSS FIGHTS: once an arena is sealed (DC_RoomSeal - the humans are all in) the zombies can still come - but
// onto its balcony (the info_targets dc_room_<id>_spec, high over the arena, walled in with playerclip): they
// watch the fight, powerless. When the boss dies (DC_RoomBossDown - the room's dc_room_<id>_boss_dead relay)
// they wait JourneyCfg.releaseDelay more, then are sent down to the arena's way in and get their powers back.
// AFK / LOST ZOMBIES: JourneyCfg.afkDelay after the humans left a room (the next one's first human), any zombie
// still in it is moved on to the next room (a sealed arena: its balcony).
// THE END: the first human into the stage's safe room (its last) - from then on the humans there can't be hurt
// (and the zombies can't follow), and JourneyCfg.winDelay later every zombie dies (DC_StageNuke - with any human
// who didn't make it).
//
// Zombies who spawn later (the spawn room's trigger -> DC_StageSpawn()) go to
// where the humans last were: the start, then DC_SpotTo(n) (the info_targets
// dc_spot_<n> - e.g. the world map's holds), then each room's entrance.
// The rooms, the chains, the holds and the music of each room come from the
// map's generator (MapData.nut). The stories: QuestCfg below.
// =============================================================================

DungeonCartoon.JourneyCfg <- {
    enabled     = true
    warmupTime  = 300.0  // (2026-12-21 - the user: "The first intital map warmup should be 5 minutes" + a vote to skip it: !dc skip - WarmupSkipVote)
                         // (2026-10-30 - the user: "Shorter map warmup stage remove like 2 minutes" - was 300) the Warmup stage: this long in the Tavern (its music, classes picked) - then the first stage starts by itself
    warmupTo    = 1      // (the stage it starts - its index in StageCfg.stages)
    lobbyTime   = 90.0   // (2026-12-21 - the user: "1 min and 30 seconds for stage 1, 2, 3, 4 and 5")
                         // (round 29 - the user: back to 1 minute; round 22 had made it 90) in the Tavern (the spawn room), the quest told, classes picked, humans safe...
    lobbyTimeLater = 90.0   // (2026-12-21: 90 as well - was 40)
                            // (round 47 - the user: 30-45s past stage 1 - they know the map by then) every stage after the first (a marathon's later legs too)
    zombieDelay = 10.0   // ...then the humans are sent out - and the zombies this long after
    startPrefix = "dc_start_"
    spotPrefix  = "dc_spot_"
    afkDelay    = 35.0   // anyone (human or zombie) still in a room this long after the humans moved on: moved on to them
    afkWarn     = 15.0   // ...told this long before it happens
    balconyHumansSafe = false // (2026-10-25) a late human on a boss fight's balcony: the zombies there can hurt / infect them (true: unhurt)
    catchUpToTeam = false // (2026-10-24 - the user: "if humans are behind and they dont catch up they tp with the zombies because then
                          // they were too slow") false: a human left behind goes to the next room's way in, as a zombie (true: beside a teammate)
    catchUpSafe = 3.0    // (round 45) a human moved on: beside a teammate, unhurt for this long...
    catchUpMinGap = 500.0 // ...one with no zombie nearer than this (else the room's way in, as a zombie)
    releaseDelay = 10.0  // a boss dead this long: the balcony's zombies come down (their powers back)
    winDelay    = 12.0   // the first human safe this long: the zombies die
    minGap      = 2      // a quest's `count` never leaves fewer rooms than this before a boss (RoomChain)
    pitDamage   = 25     // a human who falls into a chasm loses this much (and is put back at the room's way in)
    lavaDamage  = 25     // (2026-10-18 - the user: "Falling down should always just do 25 damage": was 50, then 2 for a moment) (round 44) ...into a lava pit (MapData's room "lava": the lava rooms, the Ember Keep's chasms)
    titleColor  = "255 210 90"
    // after a boss: where to go - a golden arrow (and a beam to the floor) over the room's way on (dc_room_<id>_out),
    // with a line on screen, until the humans walk into the next room
    waypoint = { model = "models/dungeon_cartoon_models/fx/waypoint_arrow.mdl", delay = 3.5, height = 90.0,
                 title = "THE WAY ON IS OPEN!", hint = "Follow the golden arrow to the next door" }
    stages = {}          // (MapData.nut) stage id -> { name, chain = [ id or [pool ids...] ], safeRoom }
    rooms  = {}          // (MapData.nut) room id -> { name, stage, music, air, boss }
}

// (kept across the file being read again: a round's journey is started - and reset - by StageRoundStart, once a
// round; the round's other hooks can run after it, and must not wipe it)
DC_Keep("Journey", null)
function DungeonCartoon::JourneyFresh()
{
    return { phase = "off", t0 = 0.0, sentAt = 0.0, quest = null, chain = [], room = {}, entered = {}, sealed = {},
             spot = null, sendN = {}, lastShown = -1, warnAt = {}, fed = {}, talkAt = {},
             spec = {}, leftAt = {}, releaseAt = {}, safeAt = 0.0, nuked = false, afkAt = 0.0, wayAt = {}, warmAt = -1.0, toured = false,
             welcomed = {}, behind = null, behindAt = 0.0, endRoom = 0 }
}
PrecacheModel(DungeonCartoon.JourneyCfg.waypoint.model)
if (DungeonCartoon.Journey == null)
    DungeonCartoon.Journey = DungeonCartoon.JourneyFresh()

// Who called: the activator - or the entity the code runs on (outputs send it to !activator: the player's own scope)
::DC_Caller <- function(env)
{
    if (("activator" in env) && env.activator != null)
        return env.activator
    return (("self" in env) && env.self != null && env.self.GetClassname() == "player") ? env.self : null
}
::DC_RoomExit   <- function(id) { DungeonCartoon.RoomExit(DC_Caller(this), id.tointeger()) }
::DC_RoomSeal   <- function(id) { DungeonCartoon.Journey.sealed[id.tointeger()] <- true }
::DC_RoomUnseal <- function(id) { if (id.tointeger() in DungeonCartoon.Journey.sealed) delete DungeonCartoon.Journey.sealed[id.tointeger()] }
::DC_RoomGather <- function(id) { DungeonCartoon.RoomGather(id.tointeger()) }
::DC_RoomBoss   <- function(id) { return DungeonCartoon.RoomBoss(id.tointeger()) }
::DC_RoomBossDown <- function(id) { DungeonCartoon.RoomBossDown(id.tointeger()) }
::DC_PitFall    <- function() { DungeonCartoon.PitFall(DC_Caller(this)) }

// One trigger for every room's way out, one for every hold's zone (dc_rooms_exit / dc_rooms_zone - a trigger per room
// cost an edict each, and CS:S re-creates them all at a round restart): which one fired, from where the player is.
// MapData.nut fills these.
DungeonCartoon.RoomExits <- []
DungeonCartoon.HoldZones <- []
function DungeonCartoon::BoxAt(list, p)
{
    if (p == null || !p.IsValid())
        return null
    local o = p.GetOrigin()
    local best = null, bd = 1.0e9
    foreach (b in list)
    {
        // (how far the player's hull - 16 round the origin, 72 up from it - is from the box; 0 inside)
        local dx = (o.x + 16 < b.mn.x) ? b.mn.x - o.x - 16 : ((o.x - 16 > b.mx.x) ? o.x - 16 - b.mx.x : 0.0)
        local dy = (o.y + 16 < b.mn.y) ? b.mn.y - o.y - 16 : ((o.y - 16 > b.mx.y) ? o.y - 16 - b.mx.y : 0.0)
        local dz = (o.z + 72 < b.mn.z) ? b.mn.z - o.z - 72 : ((o.z > b.mx.z) ? o.z - b.mx.z : 0.0)
        local d = dx + dy + dz
        if (d < bd)
        {
            bd = d
            best = b
        }
    }
    return (bd <= 48.0) ? best : null
}
::DC_RoomExitAt <- function()
{
    local p = DC_Caller(this)
    local b = DungeonCartoon.BoxAt(DungeonCartoon.RoomExits, p)
    if (b != null)
        DungeonCartoon.RoomExit(p, b.id)
}
::DC_HoldZoneAt <- function()
{
    local b = DungeonCartoon.BoxAt(DungeonCartoon.HoldZones, DC_Caller(this))
    if (b != null)
    {
        DungeonCartoon.HoldFromBox = b   // (its ring goes round this zone - Stages.nut HoldRingShow)
        DungeonCartoon.StageHold(b.n)
        DungeonCartoon.HoldFromBox = null
    }
}

// ---------------------------------------------------------------- the set pieces (round 44 - the user: rooms with their
// own moment; world_build / dungeons.py draw them): the FALLING BRIDGE - when the hold on its far side starts, the bridge
// over the chasm falls (its planks drop, its floor goes - Stages.nut puts the floor back every round); the grapple strips
// are the way over after. The RISING LAVA - the hold is up on a ledge while lava fills the basin below it, all the hold
// long: a human down in it burns, a zombie wades (slowed). MapData: the room's "setpiece", "lavaBottom" / "lavaTop".
DungeonCartoon.SetPieceCfg <- {
    bridgeDelay = 5.0        // the bridge falls this long after the hold starts (a last chance to get over) - (round 45 - the
                             // user: "the bridge should have a warning too before it falls") it creaks and shakes, a red line
                             // along it, a countdown for the humans in the room
    fallTime    = 1.2        // its planks fall for this long, then they're gone
    // (round 45 - the user: "no way other than grappling hook which is a bit too hard ... debris falls down and creates a
    // new path to get across with jumping"; then "some sort of pillars instead so they're not just rocks floating") once
    // it's down, stone columns rise out of the chasm, one under each of its cells along the way across (MapData "stones")
    debrisDelay  = 1.2       // after the planks are gone
    debrisStep   = 0.3       // one column after the other
    columnModel  = "models/dungeon_cartoon_models/dungeon/th_stone_column.mdl"   // (its origin the middle of its top, 720 tall)
    columnRise   = 1.1       // each one rises for this long
    columnDepth  = 690.0     // from the chasm's floor (a room's pit is 690 deep)
    columnTop    = 2.0       // its top this far over the floor (the footing's top is 4 over it)
    lavaTick    = 0.5
    lavaDamage  = 2.0        // a human in it, a tick (2026-10-18 - the user: "a lot less HP like 1 or 2": was 8)
    lavaSlow    = 0.55       // a zombie in it: this slow...
    lavaLife    = 900.0      // (how long it's watched - the round is over by then)
    floodSlowHuman  = 0.7    // (round 45) the flooding crypt's water: a human wading...
    floodSlowZombie = 0.6    // ...a zombie
    // (round 44 - the user: "more new interesting rooms ... gameplay is the most important") the BOULDER RUN: while
    // humans are in it, a boulder rolls down its lane from the hold at the top to the way in - duck into the alcoves
    boulderFirst  = 2.5      // the first one this long after they come in...
    boulderEvery  = 13.0     // ...then one every this long (2026-10-13 - the user: "reduce the frequency", "do 13 sec" - was 5.5)
    boulderSpeed  = 560.0    // units a second
    boulderRadius = 84.0     // it hits whoever is this close to its middle (across)
    boulderDamage = 35.0     // a human it hits
    boulderPush   = 560.0    // anyone it hits: thrown on along its way (a zombie too - it buys the humans time)
    boulderModel  = "models/dungeon_cartoon_models/dungeon/th_boulder.mdl"
    // (round 45 - the user: "a boulder is repeatedly spawning where humans are supposed to go", "they never stop and they
    // just spawn in - they need to be dropped from the top down") each one falls from up under the ceiling at the lane's
    // top (its shadow there first), lands with a thud, then rolls; none drops while a human stands under it; the run
    // ends when the room's hold starts (they've made it up)
    boulderWarn   = 1.0      // its mark on the floor this long before it drops
    boulderHeight = 520.0    // it falls from this high over the floor
    boulderGrav   = 1700.0   // units a second, a second
    boulderClear  = 240.0    // a human this close to where it would land: it doesn't drop
    // the FLAME GAUNTLET: its vents burst in a wave down the hall, over and over while humans are in it
    gauntletPeriod = 3.6     // one wave this often
    gauntletBurst  = 1.1     // a vent burns this long
    gauntletStep   = 0.16    // the wave: a cell further from the hold, this much later
    gauntletTick   = 0.25
    gauntletDamage = 9.0     // a human on a burning vent, a tick
    gauntletSlow   = 0.5     // a zombie on one: slowed
    gauntletWarn   = 0.7     // (round 45) its circle shows (orange) this long before it bursts...
    gauntletRadius = 104.0   // ...this big - it burns inside it (red), the same circle it hurts in (neighbours' overlap: a row reads as one)
    gauntletWarnColor = "255 150 30"
    gauntletShow   = 1500.0  // (edicts) a vent's circle and flame only within this of a human in the hall
    maxRings       = 40      // (round 45 - the edict audit) a gauntlet's circles alive at once, at most
    idleStop       = 4.0     // no human in the room this long: it stops
    // (round 45 - item 20) the COLLAPSING FLOOR: a while after the humans come in, its floor gives way band by band from
    // the way in - chasing them over; whoever's on a falling band drops into the pit (PitFall: back to the way in). It
    // comes back later (the zombies follow then). Once a round
    collapseDelay  = 6.0     // after the first human comes in
    collapseStep   = 0.8     // a band after the one before
    collapseWarn   = 1.1     // its tiles shake this long first
    collapseFall   = 1.0
    collapseDepth  = 520.0
    collapseBack   = 14.0    // after the last band fell: it rises again
    collapseRise   = 1.6
    // (round 45 - item 20) the PENDULUM HALL: great blades swinging across the lane while humans are in it, each its own
    // moment in the swing (a wave down the hall); a blade that catches someone hurts and throws them along its swing
    pendPeriod   = 2.6       // one swing there and back
    pendSwing    = 58.0      // degrees each side
    pendArm      = 312.0     // pivot to the middle of the blade
    pendReach    = 90.0      // the blade's half length across (it hits within this along its swing)...
    pendThick    = 46.0      // ...and this much either side of its plane
    pendDamage   = 30.0
    pendPush     = 520.0
    pendCooldown = 0.9       // one blade can't hit the same one again sooner
}
PrecacheModel(DungeonCartoon.SetPieceCfg.boulderModel)
PrecacheModel(DungeonCartoon.SetPieceCfg.columnModel)
DC_EveryRound(function() { DungeonCartoon.SetPieceRunning <- {} })

// (round 44) a set piece that starts as the humans come in (Journey.nut RoomEntered)
function DungeonCartoon::SetPieceEnter(id)
{
    local rc = DungeonCartoon.JourneyCfg.rooms
    if (!(id in rc) || !("setpiece" in rc[id]))
        return
    local r = rc[id]
    if (r.setpiece == "boulder")
        DungeonCartoon.BoulderRun(id, r)
    else if (r.setpiece == "collapse")
        DungeonCartoon.Collapse(id, r)
    else if (r.setpiece == "pendulum")
        DungeonCartoon.Pendulums(id, r)
    else if (r.setpiece == "gauntlet")
        DungeonCartoon.Gauntlet(id, r)
}

// (round 45) whether a running set piece has a human in it - looked up every 0.25s, kept between
function DungeonCartoon::SetPieceOccupied(v, now)
{
    if (!("inAt" in v) || now >= v.inAt)
    {
        v.inAt <- now + 0.25
        v.inside <- DungeonCartoon.HumansInSetPiece(v.id)
    }
    return v.inside
}

function DungeonCartoon::HumansInSetPiece(id)
{
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.InSetPiece(p, id))
            return true
    return false
}

// a human hurt by a set piece (as a pit hurts - PitFall: its health down, the engine's damage only for the last of it)
function DungeonCartoon::SetPieceHurt(p, amount)
{
    local hp = p.GetHealth() - amount
    if (hp <= 0)
        p.TakeDamage(1000000.0, 0, null)
    else
        p.SetHealth(hp)
}

function DungeonCartoon::BoulderRun(id, r)
{
    if ((id in DungeonCartoon.SetPieceRunning) || !("lane" in r) || r.lane.len() < 2)
        return
    DungeonCartoon.SetPieceRunning[id] <- true
    local c = DungeonCartoon.SetPieceCfg
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07C8A878BOULDERS! \x07FFFFFFThey roll down the hall at you - duck into the alcoves, or outrun them.")
    local top = Vector(r.lane[0][0], r.lane[0][1], r.lane[0][2])
    DungeonCartoon.RunOverTime(top, c.lavaLife, { id = id, lane = r.lane, next = Time() + c.boulderFirst, idle = 0.0, last = Time() }, function(v) {
        local c = DungeonCartoon.SetPieceCfg
        local now = Time()
        local dt = now - v.last
        v.last = now
        if (DungeonCartoon.SetPieceOccupied(v, now))   // (round 45 - the third session's 64-player review: scanned every 0.25s)
            v.idle = 0.0
        else
            v.idle += dt
        if ((v.id in DungeonCartoon.SetPieceRunning) && DungeonCartoon.SetPieceRunning[v.id] == "held")
            return false   // (its hold started: done for the round - kept, so walking back in doesn't start it again)
        if (v.idle > c.idleStop)
        {
            if (v.id in DungeonCartoon.SetPieceRunning)
                delete DungeonCartoon.SetPieceRunning[v.id]
            return false
        }
        if (now >= v.next && v.idle == 0.0)
        {
            v.next = now + c.boulderEvery
            if (!DungeonCartoon.BoulderUnder(v.lane))
                DungeonCartoon.BoulderRoll(v.lane)
        }
        return true
    })
}

// (round 45) a human where the boulder would land - it doesn't drop on them
function DungeonCartoon::BoulderUnder(lane)
{
    local at = Vector(lane[0][0], lane[0][1], lane[0][2])
    local c = DungeonCartoon.SetPieceCfg
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", at, c.boulderClear); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
            return true
    return false
}

// one boulder down the lane ([x, y, z] where it turns): its mark on the floor, it drops from up high, it rolls, it hits,
// it breaks up at the bottom
function DungeonCartoon::BoulderRoll(lane)
{
    local c = DungeonCartoon.SetPieceCfg
    local rad = 67.0
    local at = Vector(lane[0][0], lane[0][1], lane[0][2] + rad)
    local hi = at + Vector(0, 0, c.boulderHeight)
    if ("BossRing" in DungeonCartoon)
        DungeonCartoon.BossRing(Vector(lane[0][0], lane[0][1], lane[0][2]), 90.0, c.boulderWarn + 0.6)
    DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["stone"].breaks, null, at)   // (the rumble overhead)
    local b = SpawnEntityFromTable("prop_dynamic", { origin = hi, model = c.boulderModel, solid = 0, disableshadows = 1, DisableBoneFollowers = 1 })
    if (b == null)
        return
    DungeonCartoon.RunOverTime(at, 30.0, { b = b, lane = lane, seg = 0, pos = hi, ground = at, spin = 0.0, last = Time(), hit = {},
                                           dropAt = Time() + c.boulderWarn, vz = 0.0, landed = false }, function(v) {
        local c = DungeonCartoon.SetPieceCfg
        if (!v.b.IsValid())
            return false
        local now = Time()
        local dt = now - v.last
        v.last = now
        if (!v.landed)
        {
            // (round 45 - the user: "they need to be dropped from the top down") up under the ceiling, then falling
            if (now < v.dropAt)
                return true
            v.vz += c.boulderGrav * dt
            v.pos = v.pos - Vector(0, 0, v.vz * dt)
            if (v.pos.z <= v.ground.z)
            {
                v.pos = v.ground
                v.landed = true
                DungeonCartoon.BossShake(v.pos, 4.0, 900.0, 0.6)
                DungeonCartoon.Fx(v.pos - Vector(0, 0, 60), "dc_dust_puff", 1.0)
                DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["stone"].breaks, null, v.pos)
            }
            v.b.SetAbsOrigin(v.pos)
            return true
        }
        local step = c.boulderSpeed * dt
        local dir = Vector(0, 0, 0)
        while (step > 0.0 && v.seg < v.lane.len() - 1)
        {
            local to = Vector(v.lane[v.seg + 1][0], v.lane[v.seg + 1][1], v.lane[v.seg + 1][2] + 67.0)
            local d = to - v.pos
            local l = d.Length()
            if (l <= step)
            {
                v.pos = to
                step -= l
                v.seg++
                continue
            }
            dir = d * (1.0 / l)
            v.pos = v.pos + dir * step
            step = 0.0
        }
        if (v.seg >= v.lane.len() - 1)
        {
            DungeonCartoon.Fx(v.pos, "dc_dust_puff", 1.0)
            DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["stone"].breaks, null, v.pos)
            v.b.Kill()
            return false
        }
        v.spin += 57.29578 * c.boulderSpeed * 0.03 / 67.0
        v.b.SetAbsOrigin(v.pos)
        v.b.SetLocalAngles(QAngle(v.spin % 360.0, atan2(dir.y, dir.x) * 57.29578, 0.0))
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", v.pos, c.boulderRadius + 40.0); )
        {
            if (!p.IsValid() || !p.IsAlive() || (p in v.hit))
                continue
            local d = p.GetOrigin() - v.pos
            if (d.x * d.x + d.y * d.y > c.boulderRadius * c.boulderRadius || fabs(p.GetOrigin().z + 36.0 - v.pos.z) > 110.0)
                continue
            v.hit[p] <- true
            p.SetAbsVelocity(Vector(dir.x * c.boulderPush, dir.y * c.boulderPush, 260.0))
            if (p.GetTeam() == DC_HUMAN_TEAM)
            {
                DungeonCartoon.SetPieceHurt(p, c.boulderDamage)
                DungeonCartoon.CenterMsg(p, "FLATTENED by a boulder - get into an alcove!", 1.2)
            }
        }
        return true
    })
}

function DungeonCartoon::Pendulums(id, r)
{
    if ((id in DungeonCartoon.SetPieceRunning) || !("pend" in r) || r.pend.len() == 0)
        return
    DungeonCartoon.SetPieceRunning[id] <- true
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF8040THE BLADES ARE SWINGING! \x07FFFFFFTime your run between them - or wait in an alcove.")
    local blades = []
    for (local e = null; e = Entities.FindByName(e, "dc_room_" + id + "_pend"); )
        blades.append(e)
    local ps = []
    foreach (k, p in r.pend)
    {
        local best = null, bd = 1.0e9
        foreach (e in blades)
        {
            local d = (e.GetOrigin() - Vector(p[0], p[1], p[2])).Length()
            if (d < bd) { bd = d; best = e }
        }
        ps.append({ e = best, at = Vector(p[0], p[1], p[2]), yaw = p[3], phase = k * 0.9, hit = {} })
    }
    DungeonCartoon.RunOverTime(Vector(r.pend[0][0], r.pend[0][1], r.pend[0][2]), DungeonCartoon.SetPieceCfg.lavaLife,
        { id = id, ps = ps, t0 = Time(), idle = 0.0, last = Time(), whooshAt = 0.0 }, function(v) {
        local c = DungeonCartoon.SetPieceCfg
        local now = Time()
        local dt = now - v.last
        v.last = now
        if (DungeonCartoon.SetPieceOccupied(v, now))   // (round 45 - the third session's 64-player review: scanned every 0.25s)
            v.idle = 0.0
        else
            v.idle += dt
        if (v.idle > c.idleStop)
        {
            if (v.id in DungeonCartoon.SetPieceRunning)
                delete DungeonCartoon.SetPieceRunning[v.id]
            return false
        }
        if (!("plAt" in v) || now >= v.plAt)
        {
            // (round 45 - the 64-player review: who's in the hall, every 0.2s - not every player every tick)
            v.plAt <- now + 0.2
            v.players <- []
            for (local p = null; p = Entities.FindByClassname(p, "player"); )
                if (p.IsValid() && p.IsAlive() && (p.GetTeam() == DC_HUMAN_TEAM || p.GetTeam() == DC_ZOMBIE_TEAM) && DungeonCartoon.InSetPiece(p, v.id))
                    v.players.append(p)
        }
        local players = v.players
        local near2 = (c.pendArm + c.pendReach + 60.0) * (c.pendArm + c.pendReach + 60.0)
        foreach (b in v.ps)
        {
            local a = c.pendSwing * sin(6.2831853 * (now - v.t0) / c.pendPeriod + b.phase)
            if (b.e != null && b.e.IsValid())
                b.e.SetLocalAngles(QAngle(a, b.yaw, 0))
            // (the blade's middle: out along its swing - the model's X turned by its yaw - and down)
            local ar = a * 0.0174533, yr = b.yaw * 0.0174533
            local along = Vector(cos(yr), sin(yr), 0)
            local mid = b.at + along * (c.pendArm * sin(ar)) - Vector(0, 0, c.pendArm * cos(ar))
            local dir = along * ((cos(6.2831853 * (now - v.t0) / c.pendPeriod + b.phase) >= 0.0) ? 1.0 : -1.0)
            foreach (p in players)
            {
                if (!p.IsValid() || !p.IsAlive())
                    continue
                local o = p.GetOrigin() + Vector(0, 0, 36)
                local q = o - b.at
                if (q.x * q.x + q.y * q.y > near2)
                    continue   // (nowhere near this blade)
                local d = o - mid
                if (fabs(d.z) > 70.0)
                    continue
                local x = d.x * along.x + d.y * along.y
                local y = -d.x * along.y + d.y * along.x
                if (fabs(x) > c.pendReach || fabs(y) > c.pendThick)
                    continue
                local k = p.entindex()
                if ((k in b.hit) && now < b.hit[k])
                    continue
                b.hit[k] <- now + c.pendCooldown
                p.SetAbsVelocity(Vector(dir.x * c.pendPush, dir.y * c.pendPush, 240.0))
                if (p.GetTeam() == DC_HUMAN_TEAM)
                {
                    DungeonCartoon.SetPieceHurt(p, c.pendDamage)
                    DungeonCartoon.CenterMsg(p, "CAUGHT BY A BLADE - time your run!", 1.2)
                }
                DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["metal"].hit, null, mid)
            }
        }
        return true
    })
}

function DungeonCartoon::Collapse(id, r)
{
    if ((id in DungeonCartoon.SetPieceRunning) || !("fall" in r) || r.fall < 1)
        return
    DungeonCartoon.SetPieceRunning[id] <- true
    local c = DungeonCartoon.SetPieceCfg
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF8040THE FLOOR IS CRUMBLING! \x07FFFFFFIn a moment it falls away from the way in - run for the far side.")
    local bands = []
    for (local k = 0; k < r.fall; k++)
    {
        local nm = "dc_room_" + id + "_fall_" + k
        local tiles = []
        for (local e = null; e = Entities.FindByName(e, nm); )
            tiles.append({ e = e, o = e.GetOrigin(), yaw = e.GetAngles().y })
        bands.append({ nm = nm, tiles = tiles, warned = false, fell = -1.0, up = false })
    }
    local t0 = Time() + c.collapseDelay
    DungeonCartoon.RunOverTime(Vector(0, 0, 0), c.collapseDelay + r.fall * c.collapseStep + c.collapseWarn + c.collapseBack + c.collapseRise + 5.0,
        { id = id, bands = bands, t0 = t0, back = t0 + r.fall * c.collapseStep + c.collapseWarn + c.collapseFall + c.collapseBack }, function(v) {
        local c = DungeonCartoon.SetPieceCfg
        local now = Time()
        local up = 0
        foreach (k, b in v.bands)
        {
            local tw = v.t0 + k * c.collapseStep
            if (now < tw)
                continue
            if (!b.warned)
            {
                b.warned = true
                if (b.tiles.len() > 0)
                    DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["stone"].crack, null, b.tiles[0].o)
            }
            if (b.fell < 0.0 && now < tw + c.collapseWarn)
            {
                foreach (t in b.tiles)
                    if (t.e.IsValid())
                        t.e.SetLocalAngles(QAngle(RandomFloat(-3.0, 3.0), t.yaw, RandomFloat(-3.0, 3.0)))
                continue
            }
            if (b.fell < 0.0)
            {
                b.fell = now
                for (local e = null; e = Entities.FindByName(e, b.nm + "_over"); )
                    EntFireByHandle(e, "Disable", "", 0.0, null, null)
                if (b.tiles.len() > 0)
                {
                    DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["stone"].breaks, null, b.tiles[0].o)
                    DungeonCartoon.Fx(b.tiles[0].o + Vector(0, 0, 10), "dc_dust_puff", 1.0)
                    DungeonCartoon.BossShake(b.tiles[0].o, 4.0, 900.0, 0.5)
                }
            }
            local z = 0.0
            if (now < v.back)
            {
                local f = (now - b.fell) / c.collapseFall
                if (f >= 1.0)
                {
                    // (round 45 - the 64-player review: down, it lies still - no update every tick until it rises)
                    if (("down" in b) && b.down)
                        continue
                    b.down <- true
                }
                z = c.collapseDepth * ((f >= 1.0) ? 1.0 : f * f)
            }
            else if (b.up)
            {
                up++
                continue   // (back, and still)
            }
            else
            {
                local f = (now - v.back) / c.collapseRise
                if (f >= 1.0)
                {
                    if (!b.up)
                    {
                        b.up = true
                        for (local e = null; e = Entities.FindByName(e, b.nm + "_over"); )
                            EntFireByHandle(e, "Enable", "", 0.0, null, null)
                    }
                    up++
                    f = 1.0
                }
                z = c.collapseDepth * (1.0 - f) * (1.0 - f)
            }
            foreach (t in b.tiles)
                if (t.e.IsValid())
                {
                    t.e.SetAbsOrigin(t.o - Vector(0, 0, z))
                    t.e.SetLocalAngles(QAngle(0, t.yaw, 0))
                }
        }
        if (up < v.bands.len())
            return true
        DungeonCartoon.SetPieceRunning[v.id] = "done"   // (once a round)
        return false
    })
}

function DungeonCartoon::Gauntlet(id, r)
{
    if ((id in DungeonCartoon.SetPieceRunning) || !("vents" in r) || r.vents.len() == 0)
        return
    DungeonCartoon.SetPieceRunning[id] <- true
    local c = DungeonCartoon.SetPieceCfg
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF8030THE VENTS ARE ALIVE! \x07FFFFFFFire bursts from the grates in waves: \x07FFA030orange circle\x07FFFFFF = about to burn, \x07FF4040red\x07FFFFFF = burning. Cross behind the wave.")
    local v0 = r.vents[0]
    DungeonCartoon.RunOverTime(Vector(v0[1], v0[2], v0[3]), c.lavaLife, { id = id, vents = r.vents, t0 = Time(), idle = 0.0, last = Time(), lit = {}, warned = {}, hurtAt = 0.0, seen = {}, seenAt = 0.0 }, function(v) {
        local c = DungeonCartoon.SetPieceCfg
        local now = Time()
        local dt = now - v.last
        v.last = now
        if (DungeonCartoon.SetPieceOccupied(v, now))   // (round 45 - the third session's 64-player review: scanned every 0.25s)
            v.idle = 0.0
        else
            v.idle += dt
        if (v.idle > c.idleStop)
        {
            if (v.id in DungeonCartoon.SetPieceRunning)
                delete DungeonCartoon.SetPieceRunning[v.id]
            return false
        }
        local P = c.gauntletPeriod
        local cyc = now - v.t0
        local burning = []
        if (now >= v.seenAt)
        {
            // (edicts - the big halls have ~70 vents: their circles and flames only where a human can see them)
            v.seenAt = now + 0.5
            v.seen = {}
            v.close <- {}
            local eyes = []
            for (local p = null; p = Entities.FindByClassname(p, "player"); )
                if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.InSetPiece(p, v.id))
                    eyes.append(p.GetOrigin())
            foreach (k, vt in v.vents)
                foreach (o in eyes)
                {
                    local d2 = (o.x - vt[1]) * (o.x - vt[1]) + (o.y - vt[2]) * (o.y - vt[2])
                    if (d2 < c.gauntletShow * c.gauntletShow)
                        v.seen[k] <- true
                    if (d2 < 800.0 * 800.0)
                    {
                        v.close[k] <- true
                        break
                    }
                }
        }
        foreach (k, vt in v.vents)
        {
            local ph = cyc - vt[0] * c.gauntletStep
            ph = ph - floor(ph / P) * P
            local on = ph < c.gauntletBurst
            local at = Vector(vt[1], vt[2], vt[3])
            // (round 45 - the user: "I thought the squares were the ones that did damage so I stood in the middle between
            // them and took damage ... really confusing") its whole circle marked on the floor: orange a moment before it
            // bursts, red while it burns - outside the red, safe (the hurt below is that same circle). The fire stays on it
            // (the old "fireball" was a flying one: it drifted off onto the safe floor)
            if (ph >= P - c.gauntletWarn && !(k in v.warned) && (k in v.seen) && v.warned.len() < c.maxRings && !DungeonCartoon.EdictsHigh)
            {
                v.warned[k] <- DungeonCartoon.AoeRing(at, c.gauntletRadius, c.gauntletWarnColor, P - ph + c.gauntletBurst, null, true)   // (its handle: recoloured at the burst)
            }
            if (on)
            {
                burning.append(vt)
                if (!(k in v.lit))
                {
                    v.lit[k] <- true
                    local ring = (k in v.warned) ? v.warned[k] : null
                    if (k in v.warned)
                        delete v.warned[k]
                    if (k in v.seen)
                    {
                        // (round 45 - the 64-player review: one ring a wave - the orange one turns red - and the fire only near)
                        if (ring != null && typeof ring == "instance" && ring.IsValid())
                            ring.AcceptInput("Color", DungeonCartoon.BossCfg.warnColor, null, null)
                        else
                            DungeonCartoon.AoeRing(at, c.gauntletRadius, DungeonCartoon.BossCfg.warnColor, c.gauntletBurst - ph, null, true)
                        if (k in v.close)
                            DungeonCartoon.Fx(at + Vector(0, 0, 10), "fireball_impact", c.gauntletBurst)
                    }
                }
            }
            else if (k in v.lit)
                delete v.lit[k]
        }
        if (now < v.hurtAt || burning.len() == 0)
            return true
        v.hurtAt = now + c.gauntletTick
        for (local p = null; p = Entities.FindByClassname(p, "player"); )
        {
            if (!p.IsValid() || !p.IsAlive() || !DungeonCartoon.InSetPiece(p, v.id))
                continue
            local o = p.GetOrigin()
            foreach (vt in burning)
                if ((o.x - vt[1]) * (o.x - vt[1]) + (o.y - vt[2]) * (o.y - vt[2]) < c.gauntletRadius * c.gauntletRadius && fabs(o.z - vt[3]) < 90.0)
                {
                    if (p.GetTeam() == DC_HUMAN_TEAM)
                    {
                        DungeonCartoon.SetPieceHurt(p, c.gauntletDamage)
                        DungeonCartoon.CenterMsg(p, "BURNING - off the vents!", 0.6)
                    }
                    else if (p.GetTeam() == DC_ZOMBIE_TEAM)
                        DungeonCartoon.ApplySlow(p, c.gauntletSlow, c.gauntletTick + 0.2)
                    break
                }
        }
        return true
    })
}

function DungeonCartoon::SetPieceHold(n, time)
{
    local rc = DungeonCartoon.JourneyCfg.rooms
    local st = DungeonCartoon.StageId()
    foreach (id, r in rc)
        if (("setpiece" in r) && ("hold" in r) && r.hold == n && ("stage" in r) && r.stage == st)
        {
            if (r.setpiece == "fallbridge")
            {
                // (round 45 - the user: it "falls too fast into the timer", and down it "makes it a lot easier for humans to
                // defend") it holds the whole hold - the zombies can come over all of it - and gives way at its end: its
                // warning the last bridgeDelay, down as the barricade can be broken (the humans run, the fall slows the
                // zombies behind them), the pillars right after
                local fid = id
                local ser = DungeonCartoon.RoundSerial   // (round 47: Later's queue outlives a round restart - only this round's)
                local wait = time - DungeonCartoon.SetPieceCfg.bridgeDelay
                if (wait <= 0.0)
                    DungeonCartoon.BridgeFall(fid)
                else
                    DungeonCartoon.Later(wait, function() { if (DungeonCartoon.RoundSerial == ser) DungeonCartoon.BridgeFall(fid) })
            }
            else if (r.setpiece == "lavarise" || r.setpiece == "flood")
                DungeonCartoon.LavaRise(id, r, time)
            else if (r.setpiece == "boulder")
                DungeonCartoon.SetPieceRunning[id] <- "held"   // (round 45: they made it up - the boulders stop) (2026-10-13 - the user:
                // "once you trigger boulders should stop spawning": held for the round whether they were rolling or not - a
                // hold started before the run, or while it had stopped for an empty room, left a later run going for good)
        }
}

// is `p` in set-piece room `id` (its own name - a test can stand someone in one)
function DungeonCartoon::InSetPiece(p, id)
{
    return DungeonCartoon.RoomOf(p) == id
}

function DungeonCartoon::BridgeFall(id)
{
    local c = DungeonCartoon.SetPieceCfg
    local nm = "dc_room_" + id + "_bridge"
    local rc = DungeonCartoon.JourneyCfg.rooms
    local stones = ((id in rc) && ("stones" in rc[id])) ? rc[id].stones : []
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF8040THE BRIDGE IS CRACKING! \x07FFFFFFIt falls as the barricade breaks - run for it! After it, stone pillars rise from the chasm to jump across (or hook over from the strips, E).")
    local planks = []
    for (local e = null; e = Entities.FindByName(e, nm); )
        planks.append({ e = e, yaw = e.GetAngles().y })
    // (round 45 - the user: a warning before it falls) a red line along the way across it...
    for (local k = 0; k + 1 < stones.len(); k++)
    {
        local a = Vector(stones[k][0], stones[k][1], stones[k][2]), b = Vector(stones[k + 1][0], stones[k + 1][1], stones[k + 1][2])
        DungeonCartoon.AoeBar(a, b - a, (b - a).Length(), DungeonCartoon.BossCfg.warnColor, c.bridgeDelay)
    }
    // ...and it creaks and shakes harder and harder, dust off it, a countdown for the humans in the room
    local at0 = (planks.len() > 0) ? planks[0].e.GetOrigin() : Vector(0, 0, 0)
    DungeonCartoon.RunOverTime(at0, c.bridgeDelay + 0.5, { id = id, planks = planks, t0 = Time(), left = -1, dustAt = 0.0 }, function(v) {
        local c = DungeonCartoon.SetPieceCfg
        local t = Time() - v.t0
        if (t >= c.bridgeDelay)
            return false
        local amp = 1.0 + 4.0 * t / c.bridgeDelay
        foreach (pl in v.planks)
            if (pl.e.IsValid())
                pl.e.SetLocalAngles(QAngle(RandomFloat(-amp, amp), pl.yaw, RandomFloat(-amp, amp)))
        local left = ceil(c.bridgeDelay - t).tointeger()
        if (left != v.left)
        {
            v.left = left
            if (v.planks.len() > 0 && v.planks[0].e.IsValid())
                DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["wood"].crack, null, v.planks[0].e.GetOrigin())
            for (local p = null; p = Entities.FindByClassname(p, "player"); )
                if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.InSetPiece(p, v.id))
                    DungeonCartoon.CenterMsg(p, "THE BRIDGE FALLS IN " + left + "!", 1.1)
        }
        if (Time() >= v.dustAt && v.planks.len() > 0)
        {
            v.dustAt = Time() + 0.4
            local pl = v.planks[RandomInt(0, v.planks.len() - 1)]
            if (pl.e.IsValid())
                DungeonCartoon.Fx(pl.e.GetOrigin() + Vector(0, 0, 6), "dc_dust_puff", 0.6)
        }
        return true
    })
    local ser_ = DungeonCartoon.RoundSerial
    DungeonCartoon.Later(c.bridgeDelay, function() {
        if (DungeonCartoon.RoundSerial != ser_)
            return   // (round 47: a new round since - its bridge stays)
        for (local e = null; e = Entities.FindByName(e, nm + "_over"); )
            EntFireByHandle(e, "Disable", "", 0.0, null, null)
        local planks = []
        for (local e = null; e = Entities.FindByName(e, nm); )
            planks.append(e)
        foreach (k, e in planks)
        {
            local at = e.GetOrigin()
            if (k % 2 == 0)
                DungeonCartoon.Fx(at + Vector(0, 0, 10), "dc_dust_puff", 1.0)
            DungeonCartoon.RunOverTime(at, c.fallTime + 0.3, { e = e, z0 = at.z, t0 = Time(), spin = RandomFloat(-90.0, 90.0) }, function(v) {
                if (!v.e.IsValid())
                    return false
                local t = Time() - v.t0
                if (t >= DungeonCartoon.SetPieceCfg.fallTime)
                {
                    v.e.Kill()
                    return false
                }
                local o = v.e.GetOrigin()
                v.e.SetAbsOrigin(Vector(o.x, o.y, v.z0 - 400.0 * t * t))
                v.e.SetLocalAngles(QAngle(v.spin * t, v.e.GetAngles().y, v.spin * 0.5 * t))
                return true
            })
        }
        if (planks.len() > 0)
        {
            local m = DungeonCartoon.BreakCfg.materials["wood"]
            DungeonCartoon.EmitSound(m.breaks, null, planks[0].GetOrigin())
            DungeonCartoon.BossShake(planks[0].GetOrigin(), 6.0, 1200.0, 0.8)
        }
        if (stones.len() > 0)
            DungeonCartoon.Later(c.fallTime + c.debrisDelay, function() { DungeonCartoon.BridgeDebris(id, stones) })
    })
}

// (round 45) the fallen bridge's way across: stone columns rise out of the chasm, one after the other, under its cells
// along the way across (the user: "some sort of pillars instead so they're not just rocks floating"); once they're all up
// their footing (dc_room_<id>_stones) comes on - jump over on them
function DungeonCartoon::BridgeDebris(id, stones)
{
    local c = DungeonCartoon.SetPieceCfg
    local cols = []
    foreach (k, s in stones)
        cols.append({ top = Vector(s[0], s[1], s[2] + c.columnTop), at = Time() + k * c.debrisStep, e = null, t0 = 0.0, up = false })
    local first = Vector(stones[0][0], stones[0][1], stones[0][2])
    DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["stone"].breaks, null, first)
    DungeonCartoon.BossShake(first, 5.0, 1400.0, c.debrisStep * stones.len() + c.columnRise)
    DungeonCartoon.RunOverTime(first, 20.0, { id = id, cols = cols }, function(v) {
        local c = DungeonCartoon.SetPieceCfg
        local now = Time()
        local up = 0
        foreach (r in v.cols)
        {
            if (r.up)
            {
                up++
                continue
            }
            if (now < r.at)
                continue
            if (r.e == null)
            {
                r.t0 = now
                r.e = SpawnEntityFromTable("prop_dynamic", { origin = r.top - Vector(0, 0, c.columnDepth), model = c.columnModel, solid = 0, disableshadows = 1,
                                                             DisableBoneFollowers = 1, angles = Vector(0, RandomInt(0, 3) * 90, 0) })
                DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["stone"].crack, null, r.top)
                if (r.e == null)
                {
                    r.up = true
                    continue
                }
            }
            local f = (now - r.t0) / c.columnRise
            if (f >= 1.0)
            {
                f = 1.0
                r.up = true
                DungeonCartoon.Fx(r.top + Vector(0, 0, 4), "dc_dust_puff", 1.0)
                DungeonCartoon.EmitSound(DungeonCartoon.BreakCfg.materials["stone"].hit, null, r.top)
                DungeonCartoon.BossShake(r.top, 3.0, 900.0, 0.4)
            }
            f = 1.0 - (1.0 - f) * (1.0 - f)   // (fast, then easing in to the top)
            if (r.e.IsValid())
                r.e.SetAbsOrigin(r.top - Vector(0, 0, c.columnDepth * (1.0 - f)))
        }
        if (up < v.cols.len())
            return true
        for (local e = null; e = Entities.FindByName(e, "dc_room_" + v.id + "_stones"); )
            EntFireByHandle(e, "Enable", "", 0.0, null, null)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07C8A878STONE PILLARS RISE FROM THE CHASM! \x07FFFFFFJump across them to the far side.")
        return false
    })
}

function DungeonCartoon::LavaRise(id, r, time)
{
    local c = DungeonCartoon.SetPieceCfg
    local lava = Entities.FindByName(null, "dc_room_" + id + "_lava")
    if (lava == null || !lava.IsValid() || !("lavaTop" in r) || !("lavaBottom" in r))
        return
    local dist = (r.lavaTop - r.lavaBottom).tofloat()
    local speed = (time > 1.0) ? dist / time : dist
    EntFireByHandle(lava, "SetSpeed", format("%.1f", speed), 0.0, null, null)
    EntFireByHandle(lava, "Open", "", 0.0, null, null)
    local water = ("setpiece" in r) && r.setpiece == "flood"
    if (water)   // (round 45 - item 20, the flooding crypt: water - it slows everyone in it, hurts no one)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0750C8B4THE CRYPT IS FLOODING! \x07FFFFFFUp onto the ledge - the water slows everyone in it.")
    else
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF6020THE LAVA IS RISING! \x07FFFFFFUp onto the ledge - it fills the basin.")
    // (2026-10-18) the reminder on screen, right now, to every human in the room (SetPieceReminder)
    if ("SetPieceReminder" in DungeonCartoon)
        for (local p = null; p = Entities.FindByClassname(p, "player"); )
            if (p.IsValid() && p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.InSetPiece(p, id))
                DungeonCartoon.SetPieceReminder(p, r, true)
    local off = r.lavaBottom - lava.GetOrigin().z   // (its top over its middle)
    DungeonCartoon.RunOverTime(lava.GetOrigin(), c.lavaLife, { lava = lava, off = off, id = id, next = 0.0, water = water }, function(v) {
        if (!v.lava.IsValid())
            return false
        local now = Time()
        if (now < v.next)
            return true
        local c = DungeonCartoon.SetPieceCfg
        v.next = now + c.lavaTick
        local top = v.lava.GetOrigin().z + v.off
        for (local p = null; p = Entities.FindByClassname(p, "player"); )
        {
            if (!p.IsValid() || !p.IsAlive() || p.GetOrigin().z > top - 6.0 || !DungeonCartoon.InSetPiece(p, v.id))
                continue
            if (v.water)
            {
                DungeonCartoon.ApplySlow(p, (p.GetTeam() == DC_HUMAN_TEAM) ? c.floodSlowHuman : c.floodSlowZombie, c.lavaTick + 0.2)
                continue
            }
            if (p.GetTeam() == DC_HUMAN_TEAM)
            {
                DungeonCartoon.SetPieceHurt(p, c.lavaDamage)
                DungeonCartoon.CenterMsg(p, "LAVA - get up onto the ledge!", 0.6)
            }
            else if (p.GetTeam() == DC_ZOMBIE_TEAM)
                DungeonCartoon.ApplySlow(p, c.lavaSlow, c.lavaTick + 0.2)
        }
        return true
    })
}

// (2026-10-18 - the user: "Make a TIP appear every time you are in a lava or water rising area because people can forget")
// A rising-lava / flooding room's short reminder, on screen like the guide's tips (GuideShowNext) - to a human each time
// they're sent in through its way in (RoomSend) and as it starts rising (LavaRise; rising = true). Unlike the guide's
// one-time tips it comes every time, tips switched off or not. Fixed texts only (the string pool keeps each one for good).
// Zombies get none (it doesn't hurt them; they're sent through the ways in all the time).
DungeonCartoon.SetPieceTips <- {
    lavarise      = "TIP: The lava rises here - get up onto the ledge when the hold starts!"
    lavarise_rise = "TIP: The lava is rising - get up onto the ledge NOW!"
    flood         = "TIP: This room floods - get up onto the ledge, the water slows you!"
    flood_rise    = "TIP: The room is flooding - get up onto the ledge, the water slows you!"
}

function DungeonCartoon::SetPieceReminder(p, r, rising)
{
    if (p == null || !p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || r == null || !("setpiece" in r))
        return false
    local key = r.setpiece + (rising ? "_rise" : "")
    if (!(key in DungeonCartoon.SetPieceTips))
        return false
    local gc = DungeonCartoon.GuideCfg
    DungeonCartoon.ScreenText(p, 4, DungeonCartoon.SetPieceTips[key], gc.tipColor, -1, gc.tipY, gc.tipTime, 0.2, 0.8)
    if (gc.sound)
        DungeonCartoon.SoundToPlayer(gc.tipSound, p, 0.5)
    // (a guide tip waiting its turn - the room's one-time long one, the first time - comes after it, not over it)
    local tq = DungeonCartoon.TipQueueOf(p)
    if (tq.at < Time() + gc.tipGap)
        tq.at = Time() + gc.tipGap
    return true
}

// Someone fell into a room's chasm (its pit's trigger): back to the room's way in - a human a little hurt for it.
function DungeonCartoon::PitFall(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || !p.IsAlive())
        return false
    local r = DungeonCartoon.RoomOf(p)
    if (r == null || r == 0)
        return false
    local rc = DungeonCartoon.JourneyCfg.rooms
    local lava = (r in rc) && ("lava" in rc[r])
    if (p.GetTeam() == DC_HUMAN_TEAM)
    {
        local hp = p.GetHealth() - (lava ? DungeonCartoon.JourneyCfg.lavaDamage : DungeonCartoon.JourneyCfg.pitDamage)
        if (hp <= 0)
        {
            p.TakeDamage(1000000.0, 0, null)
            return true
        }
        p.SetHealth(hp)
    }
    DungeonCartoon.RoomSend(p, r)
    DungeonCartoon.CenterMsg(p, lava ? "Into the LAVA - burnt, back to the start of the room" : "You fell - back to the start of the room", 2.0)
    return true
}
// Someone got out of bounds - up on a cliff, over the rock of an open room (its trigger: dc_room_<id>_oob): back to the
// room's way in, nothing lost.
function DungeonCartoon::OutOfBounds(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || !p.IsAlive())
        return false
    local r = DungeonCartoon.RoomOf(p)
    if (r == null || r == 0 || (p.entindex() in DungeonCartoon.Journey.spec))
        return false
    DungeonCartoon.RoomSend(p, r)
    DungeonCartoon.CenterMsg(p, "Out of bounds - back to the start of the room", 2.0)
    return true
}
::DC_OutOfBounds <- function() { DungeonCartoon.OutOfBounds(DC_Caller(this)) }
::DC_RoomSealSpec <- function(id) { DungeonCartoon.RoomSealSpec(id.tointeger()) }
::DC_SpotTo     <- function(n) { DungeonCartoon.JourneyMoveSpot(DungeonCartoon.JourneyCfg.spotPrefix + n) }

// The humans moved on: where late players spawn from now (j.spot) - the one before it kept (j.behind), where dead
// zombies come back for a while (round 22 - the user: not in front of the humans, behind them)
function DungeonCartoon::JourneyMoveSpot(name)
{
    local j = DungeonCartoon.Journey
    if (name == j.spot)
        return
    j.behind = j.spot
    j.behindAt = Time()
    j.spot = name
}

function DungeonCartoon::JourneyOn()
{
    return DungeonCartoon.Journey.phase != "off"
}

// Is this stage an adventure (a lobby, a trek, a dungeon)?
function DungeonCartoon::JourneyStage()
{
    local id = DungeonCartoon.StageId()
    return DungeonCartoon.JourneyCfg.enabled && (id in DungeonCartoon.JourneyCfg.stages)
}

// ---------------------------------------------------------------- the round starts (StageRoundStart)
function DungeonCartoon::JourneyStart()
{
    DungeonCartoon.Journey = DungeonCartoon.JourneyFresh()
    local j = DungeonCartoon.Journey
    if (!DungeonCartoon.JourneyStage())
    {
        j.phase = "off"
        if (DungeonCartoon.DevMode())
        {
            DungeonCartoon.DevModeStart()
            return false
        }
        if (DungeonCartoon.StageId() == "warmup" && DungeonCartoon.JourneyCfg.warmupTime > 0)
        {
            // the Warmup: everyone in the Tavern with its music - then the first stage, by itself (WarmupThink).
            // (round 47 - the user: "only set the next stage when the warmup actually finishes - it sets it too early and
            // a server with its own warmup restarts the round": the next stage is set only when the countdown runs out -
            // a round that ends before that is the Warmup again)
            j.warmAt = Time()
            j.warmEnd <- -1.0   // (a skip's own end - WarmupSkipVote; -1: the full warmupTime)
            DungeonCartoon.MusicZone("tavern")
        }
        return false
    }
    local id = DungeonCartoon.StageId()
    j.phase = "lobby"
    j.t0 = Time()
    j.lastShown = -1
    j.spot = DungeonCartoon.JourneyCfg.startPrefix + id
    j.behind = null
    j.quest = DungeonCartoon.QuestPick(id)
    j.chain = DungeonCartoon.RoomChain(id, j.quest) // (the quest decides the dungeon's layout)
    DungeonCartoon.SetZombiePowers(false, "lobby", false)
    DungeonCartoon.MusicZone("tavern")   // (the lobby: the Tavern's own music)
    local q = j.quest
    if (q != null)
    {
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700QUEST: " + q.title.toupper())
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0778FF78Goal: \x07FFFFFF" + q.goal)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AAAAAA(The Lorekeeper in the Tavern tells the whole tale - press E on him. Aton and Vanyarin, the farmers, have food for the road: +25 health.)")
    }
    return true
}

// This round's rooms, in order: the fixed ones, and each slot's pick from its pool (never the same room twice).
// The quest's layout (QuestCfg - all optional) shapes it:
//   rooms  = ["library", "prison", "field"]  its KEY rooms, by kind (JourneyCfg.rooms[id].kind): always on its road, in
//            this order, each at a random place along it. An arena kind ("arena" / "field") picks the boss's arena.
//   count  = 3                               how many rooms between the entrance and the boss (the other slots dropped)
//   bosses = ["onehand", "dual", "unarmed"]  the order the boss arenas come in (the arenas' places in the chain, refilled)
// Every other room is drawn at random - the same quest never quite walks the same road twice.
// Rooms not walked yet this map come first (round 14 - the user: "we have the extra rooms for a reason"): every draw
// takes the unseen ones before any seen one (RoomsSeen - a room counts once a human has walked into it, so the rooms a
// lost round never reached are still unseen), and once a stage's whole pool has been walked it starts over.
DC_Keep("RoomsSeen", {})   // stage id -> { room id -> true } - this map, across its rounds

function DungeonCartoon::RoomSeen(id)
{
    local rc = DungeonCartoon.JourneyCfg.rooms
    local sid = ((id in rc) && ("stage" in rc[id])) ? rc[id].stage : DungeonCartoon.StageId()
    if (!(sid in DungeonCartoon.RoomsSeen))
        DungeonCartoon.RoomsSeen[sid] <- {}
    DungeonCartoon.RoomsSeen[sid][id] <- true
}

function DungeonCartoon::RoomChain(id, quest = null)
{
    local st = DungeonCartoon.JourneyCfg.stages[id]
    local rc = DungeonCartoon.JourneyCfg.rooms
    // (every room of the stage's pools walked already: a fresh start)
    if (!(id in DungeonCartoon.RoomsSeen))
        DungeonCartoon.RoomsSeen[id] <- {}
    local seen = DungeonCartoon.RoomsSeen[id]
    local fresh = false
    foreach (s in st.chain)
        if (typeof s == "array" && !DungeonCartoon.PoolHasBoss(s))
            foreach (r in s)
                if (!(r in seen))
                    fresh = true
    if (!fresh)
        DungeonCartoon.RoomsSeen[id] = seen = {}
    local lay = (quest != null && ("layout" in quest)) ? quest.layout : {}
    local slots = clone st.chain
    // fewer pool rooms (the arenas' slots are never dropped) - but never fewer than minGap rooms before a boss
    // (the stretches between the bosses: the Sunken Crypt's three warlords never come one right after another)
    if ("count" in lay)
    {
        local pools = [], seg = [], cur = 0
        foreach (i, s in slots)
        {
            if (s == null)
                continue
            local boss = (typeof s == "array") ? DungeonCartoon.PoolHasBoss(s) : ((s in rc) && ("boss" in rc[s]))
            if (boss)
                cur++
            else if (typeof s == "array")
            {
                pools.append(i)
                seg.append(cur)
            }
        }
        local left = {}
        foreach (g in seg)
            left[g] <- (g in left) ? left[g] + 1 : 1
        local gap = DungeonCartoon.JourneyCfg.minGap
        while (pools.len() > lay.count)
        {
            local can = []
            foreach (n, i in pools)
                if (left[seg[n]] > gap)
                    can.append(n)
            if (can.len() == 0)
                break
            local n = can[RandomInt(0, can.len() - 1)]
            left[seg[n]]--
            slots[pools[n]] = null
            pools.remove(n)
            seg.remove(n)
        }
    }
    // the bosses' order
    if ("bosses" in lay)
    {
        local at = [], byKind = {}
        foreach (i, s in slots)
            if (s != null && typeof s != "array" && (s in rc) && ("boss" in rc[s]))
            {
                at.append(i)
                byKind[rc[s].boss] <- s
            }
        local order = []
        foreach (k in lay.bosses)
            if (k in byKind)
            {
                order.append(byKind[k])
                delete byKind[k]
            }
        local rest = []
        foreach (i in at)
            if (order.find(slots[i]) == null)
                rest.append(slots[i])
        order.extend(rest)
        foreach (n, i in at)
            slots[i] = order[n]
    }
    local wanted = ("rooms" in lay) ? lay.rooms : []
    local used = {}
    foreach (s in slots)
        if (s != null && typeof s != "array")
            used[s] <- true
    local pools = [], arenas = []
    foreach (i, s in slots)
        if (s != null && typeof s == "array")
            (DungeonCartoon.PoolHasBoss(s) ? arenas : pools).append(i)
    local pick = {}   // slot -> its room
    // the key rooms: found (in their order), then each put at a random slot - the slots taken in order
    local keys = []
    if (pools.len() > 0)
        foreach (k in wanted)
        {
            if (keys.len() >= pools.len())
                break
            local r = DungeonCartoon.PoolKind(slots[pools[0]], k, used, seen)
            if (r != null)
            {
                keys.append(r)
                used[r] <- true
            }
        }
    // (round 44: a pool can hold two rooms of a kind - two forges - the key kinds' others stay out, so the quest's key
    // rooms come in its order and its story's place is the only one of its kind)
    foreach (k in wanted)
        foreach (i in pools)
            foreach (r in slots[i])
                if (!(r in used) && (r in rc) && ("kind" in rc[r]) && rc[r].kind == k)
                    used[r] <- true
    local free = clone pools, at = []
    for (local n = 0; n < keys.len(); n++)
    {
        local k = RandomInt(0, free.len() - 1)
        at.append(free[k])
        free.remove(k)
    }
    at.sort()
    foreach (n, i in at)
        pick[i] <- keys[n]
    // the arenas: the kind the quest wants, or either
    foreach (i in arenas)
    {
        local r = null
        foreach (k in wanted)
            if (r == null)
                r = DungeonCartoon.PoolKind(slots[i], k, used, seen)
        if (r == null)
            r = DungeonCartoon.PoolAny(slots[i], used, seen)
        if (r != null)
        {
            pick[i] <- r
            used[r] <- true
        }
    }
    // every other slot: at random
    foreach (i in free)
    {
        local r = DungeonCartoon.PoolAny(slots[i], used, seen)
        if (r != null)
        {
            pick[i] <- r
            used[r] <- true
        }
    }
    // (round 45 - item 21, the road's rhythm) those drawn at random laid out big, small, big... - a long room, then a quick
    // one (their walking time: secs); the quest's key rooms and the arenas stay where they are
    local filled = []
    foreach (i in free)
        if (i in pick)
            filled.append(i)
    if (filled.len() > 2)
    {
        local rs = []
        foreach (i in filled)
            rs.append(pick[i])
        local secs = function(r) { return ((r in rc) && ("secs" in rc[r])) ? rc[r].secs : 60.0 }
        rs.sort(function(a, b) { local x = secs(a), y = secs(b); return (x > y) ? -1 : ((x < y) ? 1 : 0) })
        local lo = 0, hi = rs.len() - 1, big = RandomInt(0, 1) == 0
        foreach (i in filled)
        {
            pick[i] = big ? rs[lo++] : rs[hi--]
            big = !big
        }
    }
    local out = []
    foreach (i, s in slots)
    {
        if (s == null)
            continue
        if (typeof s != "array")
            out.append(s)
        else if (i in pick)
            out.append(pick[i])
    }
    if ("SecretBossChain" in DungeonCartoon)
        out = DungeonCartoon.SecretBossChain(out)   // (round 46: some rounds the Broodmother's lair after the Spider Nest - bosses4.nut)
    return out
}

function DungeonCartoon::PoolHasBoss(pool)
{
    local rc = DungeonCartoon.JourneyCfg.rooms
    foreach (r in pool)
        if ((r in rc) && ("boss" in rc[r]))
            return true
    return false
}

// A room of that kind in the pool, not used yet - an unseen one (`seen`) first - or null.
function DungeonCartoon::PoolKind(pool, kind, used, seen = null)
{
    local rc = DungeonCartoon.JourneyCfg.rooms
    local best = null
    foreach (r in pool)
        if (!(r in used) && (r in rc) && ("kind" in rc[r]) && rc[r].kind == kind)
        {
            if (seen == null || !(r in seen))
                return r
            if (best == null)
                best = r
        }
    return best
}

// Any room of the pool not used yet, at random - one nobody has walked yet (`seen`) if there is one - or null.
function DungeonCartoon::PoolAny(pool, used, seen = null)
{
    local left = [], unseen = []
    foreach (r in pool)
        if (!(r in used))
        {
            left.append(r)
            if (seen != null && !(r in seen))
                unseen.append(r)
        }
    if (unseen.len() > 0)
        return unseen[RandomInt(0, unseen.len() - 1)]
    return (left.len() > 0) ? left[RandomInt(0, left.len() - 1)] : null
}

// How long a chain of rooms takes, in seconds: the stage's trek (the lobby, the world map) and each room's `secs`
// (MapData.nut - walking it at a ZE pace, its hold, its boss). The quests are made to come out at 10-15 minutes.
function DungeonCartoon::ChainSecs(id, chain)
{
    local st = DungeonCartoon.JourneyCfg.stages[id]
    local rc = DungeonCartoon.JourneyCfg.rooms
    local t = ("trek" in st) ? st.trek : 0.0
    foreach (r in chain)
        if ((r in rc) && ("secs" in rc[r]))
            t += rc[r].secs
    return t
}

function DungeonCartoon::QuestRoad()
{
    local j = DungeonCartoon.Journey
    local st = DungeonCartoon.JourneyCfg.stages[DungeonCartoon.StageId()]
    local rc = DungeonCartoon.JourneyCfg.rooms
    local out = ""
    foreach (i, r in j.chain)
    {
        if (i == 0 || r == st.safeRoom || !(r in rc))
            continue
        out += (out == "" ? "" : " > ") + rc[r].name
    }
    return out
}

// One of the stage's stories, at random (QuestCfg) - from those whose key rooms nobody has walked yet this map (the
// most of them unseen; their rooms are on its road whatever - so the unseen rooms come round sooner: RoomsSeen).
// (round 16 - the user: never the same story twice in a row - the last few of each stage aren't drawn again)
DC_Keep("QuestRecent", {})   // stage id -> [the titles drawn last, newest last]
function DungeonCartoon::QuestPick(id)
{
    local qc = DungeonCartoon.QuestCfg
    if (!(id in qc.stages) || qc.stages[id].len() == 0)
        return null
    local all = qc.stages[id]
    if (!(id in DungeonCartoon.QuestRecent))
        DungeonCartoon.QuestRecent[id] <- []
    local recent = DungeonCartoon.QuestRecent[id]
    local list = []
    foreach (q in all)
        if (recent.find(q.title) == null)
            list.append(q)
    if (list.len() == 0)
        list = all
    local seen = (id in DungeonCartoon.RoomsSeen) ? DungeonCartoon.RoomsSeen[id] : {}
    local rc = DungeonCartoon.JourneyCfg.rooms
    local fresh = [], best = -100
    foreach (q in list)
    {
        local score = 0   // (+1 for each key room still unseen, -1 for each walked already)
        if (("layout" in q) && ("rooms" in q.layout))
            foreach (k in q.layout.rooms)
            {
                if (k == "arena" || k == "field")
                    continue
                local any = false
                foreach (r, v in rc)
                    if (("stage" in v) && v.stage == id && ("kind" in v) && v.kind == k && !(r in seen))
                        any = true
                score += any ? 1 : -1
            }
        if (score > best)
        {
            best = score
            fresh = []
        }
        if (score == best)
            fresh.append(q)
    }
    local pick = fresh[RandomInt(0, fresh.len() - 1)]
    recent.append(pick.title)
    local keep = DungeonCartoon.QuestCfg.noRepeat
    if (keep > all.len() - 1)
        keep = all.len() - 1
    while (recent.len() > keep)
        recent.remove(0)
    return pick
}

// Can't be hurt: a human, in the lobby.
function DungeonCartoon::SpawnSafe(p)
{
    return (DungeonCartoon.Journey.phase == "lobby" || DungeonCartoon.Journey.phase == "invasion") && p.GetTeam() == DC_HUMAN_TEAM
}

// ---------------------------------------------------------------- the safe zones (the Tavern)
// Whoever is inside one can't be hurt - or infected - and can't hurt anyone, the whole round, whatever the phase (the
// user: "the entire zone"). The engine's damage is stopped in its OnTakeDamage hook - zeroed, its attacker dropped,
// early_out: no damage event at all, so no infection either (ze_monkey_mappers3's sticky_pg area does the same) - and
// the scripts' own damage checks it too (DamageIfEnemy). The zones come from the map's generator (MapData.nut).
DungeonCartoon.SafeZones <- []

// Quick feet in the Tavern (round 11 - the user): everyone a little faster in the Tavern and the Hall of Heroes - not
// in the grapple yard (its jumps are measured for normal speed) - and back to normal the moment they're anywhere else:
// checked every think and straight after every teleport (StageTeleportAll, StageSendTo).
DungeonCartoon.TavernCfg <- {
    speed = 1.6                                  // (times their normal speed - b1: 1.2 -> 1.6, the user: the bigger Tavern is "a lot of running")
    maxSpeed = 2.0                               // (b1) never past this in there, however fast the class already is
    zones = ["the Tavern", "the Hall of Heroes", "the Information Hall", "the Hall of Achievements"] // (SafeZones by name - b1: the two new halls)
    not   = ["the grapple yard"]                 // (overlaps the Tavern's passage: not there either)
}
// pos: where they are, if the caller knows (round 47: PlayerThink just read it - not asked again)
function DungeonCartoon::InTavernFast(p, pos = null)
{
    if (pos == null && (p == null || !p.IsValid()))
        return false
    local o = (pos != null) ? pos : p.GetOrigin()
    local cfg = DungeonCartoon.TavernCfg
    local fast = false
    foreach (z in DungeonCartoon.SafeZones)
    {
        if (o.x < z.mn.x || o.x > z.mx.x || o.y < z.mn.y || o.y > z.mx.y || o.z < z.mn.z || o.z > z.mx.z)
            continue
        if (cfg.not.find(z.name) != null)
            return false
        if (cfg.zones.find(z.name) != null)
            fast = true
    }
    return fast
}
function DungeonCartoon::TavernSpeedMult(data)
{
    return (("tavernFast" in data) && data.tavernFast) ? DungeonCartoon.TavernCfg.speed : 1.0
}
// In or out since the last look: their speed again at once.
// checked: PlayerThink's call - it has just checked them and read where they are (data.lastPos)
function DungeonCartoon::TavernSpeedCheck(data, checked = false)
{
    if (!checked && (data == null || data.player == null || !data.player.IsValid() || !data.player.IsAlive()))
        return
    local fast = DungeonCartoon.InTavernFast(data.player, checked ? data.lastPos : null)
    if (!("tavernFast" in data))
        data.tavernFast <- false
    if (fast != data.tavernFast)
    {
        data.tavernFast = fast
        DungeonCartoon.RefreshBaseSpeed(data)
    }
}
function DungeonCartoon::TavernSpeedCheckPlayer(p)
{
    if (p != null && p.IsValid() && (p.entindex() in DungeonCartoon.Players))
        DungeonCartoon.TavernSpeedCheck(DungeonCartoon.Players[p.entindex()])
}

function DungeonCartoon::InSafeZone(ent)
{
    // (round 49 - asked twice on every hit) no safe zones: nothing to ask; a player in the snapshot: where from there
    if (DungeonCartoon.SafeZones.len() == 0 || ent == null)
        return false
    local sd = DungeonCartoon.SnapRec(ent)
    if (sd != null && !sd.sOk)
        return false
    if (sd == null && !ent.IsValid())
        return false
    local o = (sd != null && sd.sAlive) ? sd.sOrg : ent.GetOrigin()
    foreach (z in DungeonCartoon.SafeZones)
        if (o.x >= z.mn.x && o.x <= z.mx.x && o.y >= z.mn.y && o.y <= z.mx.y && o.z >= z.mn.z && o.z <= z.mx.z)
            return true
    return false
}

// (the hook - MapManager.nut: OnScriptHook_OnTakeDamage) true: it was stopped
function DungeonCartoon::SafeZoneDamage(dt)
{
    local victim = ("const_entity" in dt) ? dt.const_entity : null
    if (victim == null || !victim.IsValid() || !victim.IsPlayer())
        return false
    local attacker = ("attacker" in dt) ? dt.attacker : null
    local atkIn = attacker != null && attacker.IsValid() && attacker.IsPlayer() && DungeonCartoon.InSafeZone(attacker)
    // (and a boss fight's balcony: the zombies and any human who didn't make it in wait there together - unhurt)
    local spec = DungeonCartoon.Journey.spec
    local onBalcony = (victim.entindex() in spec) || (attacker != null && attacker.IsValid() && attacker.IsPlayer() && (attacker.entindex() in spec))
    // (2026-10-25 - the user: "Humans inside the zombie cage during bosses who are late cannot die or take damage by the
    // zombies") a human who didn't make it in: the zombies up there can hurt and infect them - too slow, as one left behind
    // (JourneyCfg.balconyHumansSafe true: unhurt, as before). The zombies up there still can't be hurt.
    if (onBalcony && !(("balconyHumansSafe" in DungeonCartoon.JourneyCfg) && DungeonCartoon.JourneyCfg.balconyHumansSafe)
        && victim.GetTeam() == DC_HUMAN_TEAM && (DungeonCartoon.ZombieHurting
            || (attacker != null && attacker.IsValid() && attacker.IsPlayer() && attacker.GetTeam() == DC_ZOMBIE_TEAM)))
        onBalcony = false
    if (!DungeonCartoon.InSafeZone(victim) && !atkIn && !onBalcony)
        return false
    dt.damage = 0
    dt.attacker = null
    dt.early_out <- true   // (<-: set it whether or not the table carries it yet)
    return true
}

// ---------------------------------------------------------------- DEV Mode (round 13 - the user)
// A stage for testing the map: everyone stays in the Tavern, no countdown, no quest - and every round after stays in
// it until an admin picks a stage. Everyone may use the !dc commands; !dc goto takes you anywhere.
function DungeonCartoon::DevModeStart()
{
    DungeonCartoon.MusicZone("tavern")
    DungeonCartoon.SetZombiePowers(true)
    local p = function(s) { DungeonCartoon.Print(null, DC_PRINT_CHAT, s) }
    p("\x07FF66FFDEV MODE \x07FFFFFF- nothing is played, the warmup never ends, nothing counts towards the records.")
    p("\x07FFFFFFEveryone can use \x07FF66FF!dc\x07FFFFFF: \x07FF66FF!dc goto <room id | 1-4 | colossus|headsman|warlord|golem|knight|clanker | tavern | a room kind: forge, magma, overlook, fallbridge, lavarise, boulder, gauntlet, collapse, icehall, pendulum, flood, lava>")
    p("\x07FFFFFF  \x07FF66FF!dc boss <name>\x07FFFFFF (rises in front of you)  \x07FF66FF!dc boss kill  !dc setclass <player> <class>  !dc help")
    p("\x07AAAAAA(Leave it: the admin room's stage buttons, or !dc stage 1 now)")
    DungeonCartoon.ScreenText(null, 3, "DEV MODE", "255 100 255", -1, DungeonCartoon.GuideCfg.calloutY, 8.0, 0.3, 1.0)
}

// !dc goto ... - where to (a list of spot names, or a room id to send them to) - null: no such place.
function DungeonCartoon::DevGoto(p, w)
{
    local d = DungeonCartoon
    local rooms = d.JourneyCfg.rooms
    if (w == "tavern" || w == "spawn")
    {
        local list = []
        for (local e = null; e = Entities.FindByClassname(e, (p.GetTeam() == DC_ZOMBIE_TEAM) ? "info_player_terrorist" : "info_player_counterterrorist"); )
            list.append(e)
        if (list.len() == 0)
            return false
        d.StageSendTo(p, list, RandomInt(0, list.len() - 1))
        return true
    }
    if (w in d.JourneyCfg.stages)
    {
        local list = d.StageDests(d.JourneyCfg.startPrefix + w)
        if (list.len() == 0)
            return false
        d.StageSendTo(p, list, RandomInt(0, list.len() - 1))
        return true
    }
    local kind = d.BossKind(w)
    if (kind != null)
    {
        foreach (id, r in rooms)
            if (("boss" in r) && r.boss == kind)
                return d.RoomSend(p, id)
        return false
    }
    local id = null
    try { id = w.tointeger() } catch (e) { id = null }
    if (id != null && (id in rooms))
        return d.DevGotoRoom(p, id)
    return false
}

// (round 47 - the user: "boulder is not spawning when in dev mode - how can I make it spawn?") !dc goto: there, and its set
// piece going (boulders, collapse, pendulums...) - on a played road it starts as the first human walks in; DEV Mode plays none
function DungeonCartoon::DevGotoRoom(p, id)
{
    if (!DungeonCartoon.RoomSend(p, id))
        return false
    if ("SetPieceEnter" in DungeonCartoon)
        DungeonCartoon.SetPieceEnter(id)   // (once - SetPieceRunning)
    // (round 47 - the user: "what about rooms with lava and water ... with rising") the ones that go with a room's hold (its
    // start - DEV Mode never holds): as if its hold began now, devHold seconds long
    local rc = DungeonCartoon.JourneyCfg.rooms
    local r = (id in rc) ? rc[id] : null
    if (r != null && ("setpiece" in r) && !(("DevRose" in DungeonCartoon) && (id in DungeonCartoon.DevRose)))
    {
        if (!("DevRose" in DungeonCartoon))
            DungeonCartoon.DevRose <- {}
        local hold = 20.0
        if (r.setpiece == "lavarise" || r.setpiece == "flood")
        {
            DungeonCartoon.DevRose[id] <- true
            DungeonCartoon.LavaRise(id, r, hold)
        }
        else if (r.setpiece == "fallbridge")
        {
            DungeonCartoon.DevRose[id] <- true
            local ser = DungeonCartoon.RoundSerial
            local wait = hold - DungeonCartoon.SetPieceCfg.bridgeDelay
            DungeonCartoon.Later((wait > 0.0) ? wait : 0.0, function() { if (DungeonCartoon.RoundSerial == ser) DungeonCartoon.BridgeFall(id) })
        }
    }
    return true
}
DC_EveryRound(function() { DungeonCartoon.DevRose <- {} })   // (round 47: !dc goto's rises - once a room, a round)

// ---------------------------------------------------------------- the Marathon (round 14 - the user)
// All four stages in ONE round. It starts like any stage (the Tavern's lobby, then out to the first stage). When a stage
// is won (its safe room, winDelay later) nobody dies: the surviving humans rest at the Marathon Camp (the info_targets
// dc_marathon_camp - nobody hurt there, every class open at its table: replace the ones the team lost), the zombies
// wait in the Tavern - and breakTime later the humans set out on the next stage (its own quest and road), the zombies
// after them. The infected stay zombies: what's lost in one stage is lost for the run. Firebombs come back (Combat.nut
// FirebombRefills). The run ends when the zombies win, or with the last stage won (then the zombies die - a full run).
// Each stage's clock starts again (the round's timer - MarathonClock). The records: Stats.nut (the board's right half).
DungeonCartoon.MarathonCfg <- {
    legs       = ["1", "2", "3", "4", "5"]   // the stages of a run, in order (round 42 - the user: the Infernal Rift too)
    breakTime  = 90.0                   // (2026-12-21: a stage's wait - 90 s, as the lobbies; was 45)
                                        // at the Marathon Camp between two stages
    campPrefix = "dc_marathon_camp"     // its arrival spots (tavern.py)
    roundTime  = 180                    // mp_roundtime (minutes) while the Marathon is on (the user: 180)
    clock      = true                   // every stage: the round's timer starts again (cs_gamerules m_fRoundStartTime)
    titleColor = "255 160 80"
}
DC_Keep("MarathonRun", null)

function DungeonCartoon::MarathonFresh()
{
    local now = Time()
    DungeonCartoon.MarathonRun = { leg = 0, t0 = now, legT0 = now, done = [], breakUntil = -1.0, over = false, lastShown = -1, pcleared = {} }
}

// The stage the run is on (its id - StageId reads this).
function DungeonCartoon::MarathonLegId()
{
    local run = DungeonCartoon.MarathonRun
    local legs = DungeonCartoon.MarathonCfg.legs
    if (run == null)
        return legs[0]
    return legs[(run.leg < legs.len()) ? run.leg : legs.len() - 1]
}

// A break at the camp right now? (Classes.nut: every class can be changed then)
function DungeonCartoon::MarathonBreakOn()
{
    return DungeonCartoon.MarathonOn() && DungeonCartoon.MarathonRun != null && DungeonCartoon.MarathonRun.breakUntil >= 0.0
}

// A human reached the stage's safe islet (DC_StageComplete): the stage is all but won - the end comes winDelay after
// the safe room (MarathonStageWon). Nothing more to do here than say so.
function DungeonCartoon::MarathonStageReached()
{
    local run = DungeonCartoon.MarathonRun
    if (run == null || run.over)
        return false
    if (!("reached" in run))
        run.reached <- {}
    local id = DungeonCartoon.StageId()
    if (id in run.reached)
        return false
    run.reached[id] <- true
    local last = run.leg + 1 >= DungeonCartoon.MarathonCfg.legs.len()
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFA050" + DungeonCartoon.StageName().toupper() + " IS ALL BUT WON! \x07FFFFFF"
        + (last ? "The last stage - hold on for the end!" : "Get to safety - the survivors rest at the Marathon Camp next."))
    return true
}

// The stage is won (the end of its safe room's wait): the next stage after a break at the camp - or, the last one, the run.
function DungeonCartoon::MarathonStageWon(now)
{
    local mc  = DungeonCartoon.MarathonCfg
    local run = DungeonCartoon.MarathonRun
    local j   = DungeonCartoon.Journey
    if (run == null)
        DungeonCartoon.MarathonFresh()
    run = DungeonCartoon.MarathonRun
    local id = DungeonCartoon.StageId()
    local name = DungeonCartoon.StageName()
    local secs = now - ((j.sentAt > 0.0) ? j.sentAt : run.legT0)
    local humans = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
            humans.append(p)
    run.done.append({ id = id, secs = secs, humans = humans.len() })
    if ("StatMarathonLeg" in DungeonCartoon)
        DungeonCartoon.StatMarathonLeg(id, secs, humans)
    if (run.leg + 1 >= mc.legs.len())
    {
        // the last stage: the run is won - the zombies die (the usual end)
        run.over = true
        if ("StatMarathonEnd" in DungeonCartoon)
            DungeonCartoon.StatMarathonEnd(run, true)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFA050THE MARATHON IS RUN! \x07FFFFFFAll five stages in " + DungeonCartoon.StatsClock(now - run.t0) + " - " + humans.len() + " made it to the end.")
        if ("AchRaidReady" in DungeonCartoon)
            DungeonCartoon.AchRaidReady()   // (2026-12-22: Server Is Ready for Raids - achievements.nut)
        DungeonCartoon.StageNuke()
        return
    }
    // the break: the survivors to the camp, the zombies to the Tavern, nobody hurt
    local next = mc.legs[run.leg + 1]
    local nextName = next
    foreach (s in DungeonCartoon.StageCfg.stages)
        if (s.id == next)
            nextName = s.name
    run.breakUntil = now + mc.breakTime
    run.lastShown = -1
    j.phase = "break"
    j.safeAt = 0.0
    j.room = {}
    j.spec = {}
    DungeonCartoon.ClearWaypoints()
    DungeonCartoon.SetZombiePowers(false, "lobby", false)
    local camp = DungeonCartoon.StageDests(mc.campPrefix)
    local n = 0
    foreach (p in humans)
    {
        NetProps.SetPropInt(p, "m_takedamage", 0)
        if (camp.len() > 0)
            DungeonCartoon.StageSendTo(p, camp, n++)
    }
    local lair = []
    for (local e = null; e = Entities.FindByClassname(e, "info_player_terrorist"); )
        lair.append(e)
    n = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_ZOMBIE_TEAM && lair.len() > 0)
            DungeonCartoon.StageSendTo(p, lair, n++)
    DungeonCartoon.FireRelay("dc_stage_" + next)   // (its valley's gate opens now - nobody's there yet)
    DungeonCartoon.MusicZone("tavern")
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFA050" + name.toupper() + " CLEARED \x07FFFFFFin " + DungeonCartoon.StatsClock(secs) + " - "
        + humans.len() + " human" + ((humans.len() == 1) ? "" : "s") + " carry on. \x07AAAAAA(Marathon: " + (run.leg + 1) + " of " + mc.legs.len() + ")")
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFFFFFRest at the Marathon Camp - change your class at its table. \x07FFA050" + nextName + "\x07FFFFFF begins in " + mc.breakTime.tointeger() + "s.")
}

// Every think while the break lasts: the camp is safe, the countdown on screen - then the next stage.
function DungeonCartoon::MarathonBreakThink(now)
{
    local mc  = DungeonCartoon.MarathonCfg
    local run = DungeonCartoon.MarathonRun
    if (run == null || run.breakUntil < 0.0)
        return
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && NetProps.GetPropInt(p, "m_takedamage") != 0)
            NetProps.SetPropInt(p, "m_takedamage", 0)
    if (DungeonCartoon.ZombiePowers)
        DungeonCartoon.SetZombiePowers(false, "lobby", false)
    local next = mc.legs[(run.leg + 1 < mc.legs.len()) ? run.leg + 1 : run.leg]
    local nextName = next
    foreach (s in DungeonCartoon.StageCfg.stages)
        if (s.id == next)
            nextName = s.name
    local left = ceil(run.breakUntil - now).tointeger()
    if (left != run.lastShown && left > 0)
    {
        run.lastShown = left
        DungeonCartoon.ScreenText(null, 3, "MARATHON CAMP", mc.titleColor, -1, DungeonCartoon.GuideCfg.calloutY, 1.3, 0.0, 0.3)
        DungeonCartoon.ScreenText(null, 2, "Change your class at the table - any class\n" + nextName + " begins in " + left + "s", "255 255 255", -1, DungeonCartoon.GuideCfg.hintY, 1.3, 0.0, 0.3)
    }
    if (now >= run.breakUntil)
        DungeonCartoon.MarathonNextLeg(now)
}

// On to the run's next stage: its quest and road drawn, the humans sent out from the camp (the zombies after them).
function DungeonCartoon::MarathonNextLeg(now)
{
    local run = DungeonCartoon.MarathonRun
    run.leg++
    run.breakUntil = -1.0
    run.legT0 = now
    // (round 42 - the user: the alternative arenas' countdowns didn't start in a run - the holds are numbered per stage
    // and every stage's arenas are 21-23: the last stage's, done, still stood in Holds for the whole round. A new stage:
    // its own holds, fresh)
    foreach (n, h in DungeonCartoon.Holds)
        DungeonCartoon.HoldRingKill(h)
    DungeonCartoon.Holds <- {}
    DungeonCartoon.StageBossUp <- false
    local id = DungeonCartoon.StageId()
    DungeonCartoon.Journey = DungeonCartoon.JourneyFresh()
    local j = DungeonCartoon.Journey
    j.t0 = now
    j.spot = DungeonCartoon.JourneyCfg.startPrefix + id
    j.quest = DungeonCartoon.QuestPick(id)
    j.chain = DungeonCartoon.RoomChain(id, j.quest)
    DungeonCartoon.MarathonClock()
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFA050MARATHON - STAGE " + (run.leg + 1) + ": \x07FFD700" + DungeonCartoon.StageName().toupper())
    if (j.quest != null)
    {
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700QUEST: " + j.quest.title.toupper())
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0778FF78Goal: \x07FFFFFF" + j.quest.goal)
    }
    DungeonCartoon.JourneySendHumans(now)   // (out - the zombies follow zombieDelay later, their powers back then)
}

// The round's timer starts again (each stage of a run gets the whole clock). The game rules' own start time - through
// their networked proxy (cs_gamerules); false if this build won't let a script set it (then mp_roundtime is all there is).
function DungeonCartoon::MarathonClock()
{
    if (!DungeonCartoon.MarathonCfg.clock)
        return false
    local gr = Entities.FindByClassname(null, "cs_gamerules")
    if (gr == null)
        return false
    foreach (name in ["m_fRoundStartTime", "cs_gamerules_data.m_fRoundStartTime"])
    {
        try
        {
            if (NetProps.HasProp(gr, name))
            {
                NetProps.SetPropFloat(gr, name, Time())
                return true
            }
        }
        catch (e) {}
    }
    return false
}

// The round ended (round_end): a run the zombies won is over - how far it got goes in the records.
function DungeonCartoon::MarathonRoundEnd()
{
    if (!DungeonCartoon.MarathonOn())
        return
    local run = DungeonCartoon.MarathonRun
    if (run == null || run.over)
        return
    run.over = true
    if ("StatMarathonEnd" in DungeonCartoon)
        DungeonCartoon.StatMarathonEnd(run, false)
}

// ---------------------------------------------------------------- the Warmup stage
// A countdown on screen; when it runs out the round restarts on the first stage (its lobby, its quest).
function DungeonCartoon::WarmupThink(now)
{
    local j  = DungeonCartoon.Journey
    local jc = DungeonCartoon.JourneyCfg
    if (DungeonCartoon.StageId() != "warmup")
    {
        j.warmAt = -1.0   // (an admin moved the stage on)
        return
    }
    if (DungeonCartoon.MusicZoneNow != "tavern")
        DungeonCartoon.MusicZone("tavern")   // (the round's music hook may have reset it)
    local next = DungeonCartoon.StageCfg.stages[jc.warmupTo].name
    local endAt = DungeonCartoon.WarmupEndAt()
    local left = ceil(endAt - now).tointeger()
    // (round 39) the Tavern tour, near the end - once a Warmup
    if (!j.toured && ("TourCfg" in DungeonCartoon) && now >= endAt - DungeonCartoon.TourCfg.lead)
    {
        j.toured = true
        DungeonCartoon.TavernTour()
    }
    if (left != j.lastShown && left > 0 && !DungeonCartoon.CutsceneOn)   // (round 39: not over the tour's captions)
    {
        j.lastShown = left
        DungeonCartoon.ScreenText(null, 3, "WARMUP", jc.titleColor, -1, DungeonCartoon.GuideCfg.calloutY, 1.3, 0.0, 0.3)
        local wait = ceil(j.warmAt + DungeonCartoon.WarmupSkipCfg.after - now).tointeger()
        local hint = (("warmEnd" in j) && j.warmEnd >= 0.0) ? "(skipped)" : (wait > 0 ? "(!dc skip - a vote to skip opens in " + wait + "s)" : "(!dc skip - vote to skip the Warmup)")
        DungeonCartoon.ScreenText(null, 2, "Pick your class at the Class Table\n" + next + " begins in " + left + "s\n" + hint, "255 255 255", -1, DungeonCartoon.GuideCfg.hintY, 1.3, 0.0, 0.3)
    }
    if (now >= endAt)
    {
        j.warmAt = -1.0
        j.warmEnd <- -1.0
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700WARMUP OVER - \x07FFFFFF" + next + " begins!")
        DungeonCartoon.StageSet(jc.warmupTo, true)
    }
}

// (2026-12-21 - the user: "The first initial map warmup should be 5 minutes but add an option to skip the warmup for the
// connected players") !dc skip in the Warmup: a vote. Once `share` of the people playing (on a team, not bots) have asked,
// the Warmup ends `left` s later (its Tavern tour skipped with it). A vote counts while its player is still here.
// (2026-12-22 - the user: "I skipped it but it never went to stage 1 after the 10 seconds": the skip used to move warmAt back
// (now + 10 - warmupTime) - in a map's first ~5 minutes that's below 0, which means "no Warmup", and the countdown stopped
// for good. Now warmAt stays its real start and the skip sets its own end, warmEnd. "only allow the skip to take place after
// 1 minute of being inside of the warmup stage": `after` s.)
DungeonCartoon.WarmupSkipCfg <- { share = 0.6, left = 10.0, after = 60.0 }

// when the Warmup ends: a skip's end, else its start + warmupTime
function DungeonCartoon::WarmupEndAt()
{
    local j = DungeonCartoon.Journey
    if (("warmEnd" in j) && j.warmEnd >= 0.0)
        return j.warmEnd
    return j.warmAt + DungeonCartoon.JourneyCfg.warmupTime
}
function DungeonCartoon::WarmupSkipVote(p)
{
    local d = DungeonCartoon, j = d.Journey, jc = d.JourneyCfg, c = d.WarmupSkipCfg
    if (p == null || !p.IsValid())
        return false
    local now = Time()
    if (d.StageId() != "warmup" || j.warmAt < 0.0)
    {
        d.Print(p, DC_PRINT_CHAT, "\x07FF6666!dc skip \x07AAAAAAis for the map's Warmup - there's none to skip now.")
        return false
    }
    if (("warmEnd" in j) && j.warmEnd >= 0.0)
    {
        d.Print(p, DC_PRINT_CHAT, "\x07AAAAAAThe Warmup is skipped already - \x07FFFFFF" + d.StageCfg.stages[jc.warmupTo].name + "\x07AAAAAA begins in " + ceil(j.warmEnd - now).tointeger() + "s.")
        return false
    }
    if (now - j.warmAt < c.after)
    {
        d.Print(p, DC_PRINT_CHAT, "\x07FF6666!dc skip \x07AAAAAAopens after the Warmup's first minute - \x07FFFFFF" + ceil(j.warmAt + c.after - now).tointeger() + "s\x07AAAAAA to go.")
        return false
    }
    if (d.WarmupEndAt() - now <= c.left + 0.5)
    {
        d.Print(p, DC_PRINT_CHAT, "\x07AAAAAAThe Warmup is about to end anyway.")
        return false
    }
    if (!("skipVotes" in j))
        j.skipVotes <- {}
    local who = [], votes = 0
    for (local h = null; h = Entities.FindByClassname(h, "player"); )
        if (h.IsValid() && !d.IsBot(h) && (h.GetTeam() == DC_HUMAN_TEAM || h.GetTeam() == DC_ZOMBIE_TEAM))
            who.append(h)
    local already = p.entindex() in j.skipVotes
    j.skipVotes[p.entindex()] <- true
    foreach (h in who)
        if (h.entindex() in j.skipVotes)
            votes++
    local need = ceil(who.len() * c.share).tointeger()
    if (need < 1)
        need = 1
    if (votes >= need)
    {
        j.warmEnd <- now + c.left
        j.toured = true   // (no tour - they asked to get going)
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700WARMUP SKIPPED \x07AAAAAA(" + votes + "/" + who.len() + " voted) \x07FFFFFF- " + d.StageCfg.stages[jc.warmupTo].name + " begins in " + c.left.tointeger() + "s!")
        return true
    }
    if (already)
        d.Print(p, DC_PRINT_CHAT, "\x07AAAAAAYou've voted already - \x07FFFFFF" + votes + "/" + need + "\x07AAAAAA so far.")
    else
        d.Print(null, DC_PRINT_CHAT, "\x07FFD700" + d.PlayerName(p) + " \x07FFFFFFwants to skip the Warmup \x07AAAAAA(" + votes + "/" + need + " - type \x07FFFFFF!dc skip\x07AAAAAA to vote)")
    return true
}

// ---------------------------------------------------------------- the shared think (Core.nut)
// ---------------------------------------------------------------- the radar (round 19 - the user)
// The map's layers lie over each other, so the radar (resource/overviews/ze_cartoon_dungeon_b1) has six frames - one
// layer each (radar_render.py): 0 the Tavern (the lobby, a marathon's break), 1 the sky isles (setting out), 2-5 stage
// 1-4's rooms (from the first room on). Its material's ToggleTexture proxy takes the frame from the brush it was last
// drawn on - a player's radar only changes when THEIR game draws that brush (the user: "I need as a player to be able
// to see the brush"). So everyone gets their own copy of the admin room's dc_radar (its model), parented in front of
// their eyes, almost see-through and never solid; dc_radar_toggle (env_texturetoggle) sets the frame on all of them.
DungeonCartoon.RadarCfg <- { source = "dc_radar", toggle = "dc_radar_toggle", ahead = 32.0, height = 56.0, every = 0.5,
                             stages = { ["1"] = 2, ["2"] = 3, ["3"] = 4, ["4"] = 5, ["5"] = 6 } }   // (round 41: Stage 5's frame)
DC_Keep("RadarCopies", {})   // entindex -> their copy (func_brushes outlive a round restart in CS:S - re-used)
DC_Keep("RadarState", { frame = -1, at = 0.0 })

// The frame the round is on.
function DungeonCartoon::RadarFrameNow()
{
    local j = DungeonCartoon.Journey
    local rc = DungeonCartoon.RadarCfg
    local roomFrame = function(id) {
        local rs = DungeonCartoon.JourneyCfg.rooms
        return ((id in rs) && ("stage" in rs[id]) && (rs[id].stage in rc.stages)) ? rc.stages[rs[id].stage] : null
    }
    if (DungeonCartoon.DevMode())
    {
        // (DEV Mode: wherever the testers went - !dc goto)
        foreach (k, id in j.room)
        {
            local f = roomFrame(id)
            if (f != null)
                return f
        }
        return 0
    }
    if (!DungeonCartoon.JourneyOn() || j.phase == "lobby" || j.phase == "invasion" || j.phase == "break")
        return 0
    foreach (id, v in j.entered)
        if (id != 0)
            return (DungeonCartoon.StageId() in rc.stages) ? rc.stages[DungeonCartoon.StageId()] : 1
    return 1
}

// Sends the frame to every copy (force: even if it's the same - a new copy starts at 0).
function DungeonCartoon::RadarSet(frame, force = false)
{
    local st = DungeonCartoon.RadarState
    if (frame == st.frame && !force)
        return false
    st.frame = frame
    local t = Entities.FindByName(null, DungeonCartoon.RadarCfg.toggle)
    if (t == null)
        return false
    EntFireByHandle(t, "SetTextureIndex", frame.tostring(), 0.0, null, null)   // (0-5: the same few strings)
    return true
}

function DungeonCartoon::RadarThink(now)
{
    local st = DungeonCartoon.RadarState
    if (now < st.at)
        return
    st.at = now + DungeonCartoon.RadarCfg.every
    // (round 42 - the user: Stage 5's frame came while its cutscene was on - sent again every few seconds, so whoever
    // missed it (in a film, joining) gets it once they see their radar again; the same few strings - no pool growth)
    local again = !("resendAt" in st) || now >= st.resendAt
    if (again)
        st.resendAt <- now + 3.0
    DungeonCartoon.RadarSet(DungeonCartoon.RadarFrameNow(), again)
}

// A player's own copy (SetupPlayer - every spawn): made if they have none, parented in front of their eyes.
function DungeonCartoon::RadarGive(p)
{
    local rc = DungeonCartoon.RadarCfg
    if (p == null || !p.IsValid() || DungeonCartoon.IsBot(p))
        return null
    local k = p.entindex()
    local src = Entities.FindByName(null, rc.source)
    if (src == null)
        return null
    local e = (k in DungeonCartoon.RadarCopies) ? DungeonCartoon.RadarCopies[k] : null
    local fresh = false
    if (e == null || !e.IsValid())
    {
        e = SpawnEntityFromTable("func_brush", { model = src.GetModelName(), targetname = rc.source, Solidity = 1, rendermode = 1, renderamt = 1,
                                                 disableshadows = 1, disablereceiveshadows = 1, spawnflags = 2, origin = p.GetOrigin() })
        if (e == null)
            return null
        DungeonCartoon.RadarCopies[k] <- e
        fresh = true
    }
    local f = p.EyeAngles().Forward()
    f.z = 0.0
    if (f.Length() < 0.1)
        f = Vector(1, 0, 0)
    f.Norm()
    e.AcceptInput("ClearParent", "", null, null)
    e.SetAbsOrigin(p.GetOrigin() + f * rc.ahead + Vector(0, 0, rc.height))
    e.AcceptInput("SetParent", "!activator", p, null)
    if (fresh)
        DungeonCartoon.RadarSet(DungeonCartoon.RadarState.frame >= 0 ? DungeonCartoon.RadarState.frame : DungeonCartoon.RadarFrameNow(), true)
    return e
}

function DungeonCartoon::ForgetRadar(idx)
{
    if (!(idx in DungeonCartoon.RadarCopies))
        return
    local e = DungeonCartoon.RadarCopies[idx]
    delete DungeonCartoon.RadarCopies[idx]
    if (e != null && e.IsValid())
        e.Kill()
}

function DungeonCartoon::JourneyThink(now)
{
    local j  = DungeonCartoon.Journey
    local jc = DungeonCartoon.JourneyCfg
    if (j.warmAt >= 0.0)
        return DungeonCartoon.WarmupThink(now)
    if (j.phase == "break")
        return DungeonCartoon.MarathonBreakThink(now)   // (a marathon's rest between two stages)
    if (!DungeonCartoon.JourneyStage())
    {
        j.phase = "off"   // (the stage changed under it - an admin, a test)
        return
    }
    if (j.phase == "lobby")
    {
        if (DungeonCartoon.ZombiePowers)
            DungeonCartoon.SetZombiePowers(false, "lobby", false) // (the round's hooks may have turned them back on)
        if (DungeonCartoon.MusicZoneNow != "tavern")
            DungeonCartoon.MusicZone("tavern")   // (the same: the round's music hook may have reset it)
        // nobody gets hurt in here: whatever else sets it, it's 0 again every frame
        for (local p = null; p = Entities.FindByClassname(p, "player"); )
            if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && NetProps.GetPropInt(p, "m_takedamage") != 0)
                NetProps.SetPropInt(p, "m_takedamage", 0)
        local left = ceil(j.t0 + DungeonCartoon.LobbyTime() - now).tointeger()
        if (left != j.lastShown && left > 0)
        {
            j.lastShown = left
            local title = (j.quest != null) ? j.quest.title.toupper() : DungeonCartoon.StageName().toupper()
            if (DungeonCartoon.MarathonOn() && DungeonCartoon.MarathonRun != null)   // (round 42 - the user: the run on the top line too)
                title = "THE MARATHON (" + (DungeonCartoon.MarathonRun.leg + 1) + "/" + DungeonCartoon.MarathonCfg.legs.len() + ") - " + title
            DungeonCartoon.ScreenText(null, 3, title, jc.titleColor, -1, DungeonCartoon.GuideCfg.calloutY, 1.3, 0.0, 0.3)
            DungeonCartoon.ScreenText(null, 2, ((j.quest != null) ? j.quest.goal + "\n" : "") + "Setting out in " + left + "s", "255 255 255", -1, DungeonCartoon.GuideCfg.hintY, 1.3, 0.0, 0.3)
        }
        if (now >= j.t0 + DungeonCartoon.LobbyTime())
            DungeonCartoon.JourneyLobbyEnd(now)
    }
    else if (j.phase == "out" && now >= j.sentAt + jc.zombieDelay)
        DungeonCartoon.JourneySendZombies(now)
    if (j.phase == "trek" || j.phase == "out")
    {
        // the balconies: down 10s after their boss
        local done = []
        foreach (id, at in j.releaseAt)
            if (now >= at)
                done.append(id)
        foreach (id in done)
        {
            delete j.releaseAt[id]
            DungeonCartoon.RoomRelease(id)
        }
        // the way on, marked
        foreach (id, at in clone j.wayAt)
            if (now >= at)
            {
                delete j.wayAt[id]
                DungeonCartoon.RoomWaypoint(id)
            }
        // the end: the safe can't be hurt; the zombies die winDelay after the first got there
        if (j.safeAt > 0.0)
        {
            local safe = DungeonCartoon.JourneySafeRoom()   // (round 40: or the room a no-world stage was won in)
            for (local p = null; p = Entities.FindByClassname(p, "player"); )
                if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.RoomOf(p) == safe && NetProps.GetPropInt(p, "m_takedamage") != 0)
                    NetProps.SetPropInt(p, "m_takedamage", 0)
            if (!j.nuked && now >= j.safeAt + jc.winDelay)
            {
                j.nuked = true
                if (DungeonCartoon.MarathonOn())
                    DungeonCartoon.MarathonStageWon(now)   // (a run: the camp, then the next stage - or the run is won)
                else if (!(DungeonCartoon.JourneyNoWorld() && ("DemonCollapse" in DungeonCartoon)
                           && DungeonCartoon.DemonCollapse(function() { DungeonCartoon.StageNuke() })))
                    DungeonCartoon.StageNuke()   // (round 40: Stage 5 - the world falls apart on film first, then the end)
            }
        }
        // the lost / AFK zombies: once a second
        if (now >= j.afkAt)
        {
            j.afkAt = now + 1.0
            DungeonCartoon.JourneyForwardZombies(now)
        }
    }
}

// Zombies still in a room the humans left afkDelay ago: on to the room after it.
function DungeonCartoon::JourneyForwardZombies(now)
{
    local j = DungeonCartoon.Journey
    local jc = DungeonCartoon.JourneyCfg
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        // (zombies - and humans: anyone still in a room the humans left afkDelay ago; the user: "humans that are not in
        // the correct location should also AFK teleport with the zombies")
        if (!p.IsValid() || !p.IsAlive() || (p.GetTeam() != DC_ZOMBIE_TEAM && p.GetTeam() != DC_HUMAN_TEAM))
            continue
        local k = p.entindex()
        if (!(k in j.room) || (k in j.spec))
            continue
        local r = j.room[k]
        if (!(r in j.leftAt))
            continue
        // (a warning first: afkWarn seconds before it happens)
        if (now < j.leftAt[r] + jc.afkDelay)
        {
            local wk = k + ":" + r
            if (now >= j.leftAt[r] + jc.afkDelay - jc.afkWarn && !(wk in j.warnAt) && DungeonCartoon.RoomAfter(r) != null)
            {
                j.warnAt[wk] <- now
                DungeonCartoon.CenterMsg(p, "Catch up! You'll be moved on to the next room in " + jc.afkWarn.tointeger() + "s", 4.0)
            }
            continue
        }
        local next = DungeonCartoon.RoomAfter(r)
        if (next == null || !(next in j.entered))
            continue
        local lairNext = (next in jc.rooms) && ("lair" in jc.rooms[next]) && jc.rooms[next].lair
        if ((next in j.sealed) && !(lairNext && p.GetTeam() == DC_HUMAN_TEAM))
            DungeonCartoon.RoomSpectate(p, next)   // (a boss fight on there: its balcony - a human too)
                                                   // (2026-12-22 - the user: a secret boss's lair - a late human still goes in, not to the cage)
        else if (p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.CatchUpHuman(p))
            DungeonCartoon.CenterMsg(p, "You fell behind - moved to your team (protected " + jc.catchUpSafe.tointeger() + "s)", 2.5)
        else
        {
            DungeonCartoon.RoomSend(p, next)
            DungeonCartoon.CenterMsg(p, "You fell behind - moved on to the others", 2.5)
        }
    }
}

// (round 45 - the user: "when you are moving between room and room ... so humans dont die to AFK teleports") a human left
// behind isn't put at the next room's way in - where the late zombies come in - but beside the teammate (in the furthest
// room the humans have reached) with the most room from any zombie, on clear floor, and can't be hurt for a moment
function DungeonCartoon::CatchUpHuman(p)
{
    local j = DungeonCartoon.Journey
    local jc = DungeonCartoon.JourneyCfg
    if (("catchUpToTeam" in jc) && !jc.catchUpToTeam)
        return false   // (2026-10-24: too slow - the next room's way in, with the zombies)
    local zs = [], hs = []
    for (local q = null; q = Entities.FindByClassname(q, "player"); )
    {
        if (q == p || !q.IsValid() || !q.IsAlive())
            continue
        if (q.GetTeam() == DC_ZOMBIE_TEAM)
            zs.append(q.GetOrigin())
        else if (q.GetTeam() == DC_HUMAN_TEAM && (q.entindex() in j.room) && !(q.entindex() in j.spec) && j.chain.find(j.room[q.entindex()]) != null)
            hs.append(q)
    }
    local far = -1
    foreach (q in hs)
    {
        local i = j.chain.find(j.room[q.entindex()])
        if (i > far)
            far = i
    }
    local best = null, bd = -1.0
    foreach (q in hs)
    {
        if (j.chain.find(j.room[q.entindex()]) != far)
            continue
        local d = 1.0e9
        foreach (z in zs)
        {
            local l = (z - q.GetOrigin()).Length()
            if (l < d)
                d = l
        }
        if (d > bd)
        {
            bd = d
            best = q
        }
    }
    if (best == null || bd < jc.catchUpMinGap)
        return false   // (nobody to go to, or they're in the thick of it: the room's way in as before)
    local o = best.GetOrigin()
    local at = null
    for (local k = 0; k < 8 && at == null; k++)
    {
        local a = k * 0.7853982
        local c = o + Vector(cos(a) * 64.0, sin(a) * 64.0, 0)
        local up = o + Vector(0, 0, 40), cu = c + Vector(0, 0, 40)
        if (DC_TraceLine(up, cu + Vector(cos(a) * 20.0, sin(a) * 20.0, 0), best) < 1.0)
            continue   // (a wall)
        local down = DC_TraceLine(cu, cu - Vector(0, 0, 120), best)
        if (down >= 1.0)
            continue   // (no floor - a ledge, a pit)
        at = cu - Vector(0, 0, 120.0 * down - 2.0)
    }
    if (at == null)
        return false
    p.SetAbsOrigin(at)
    p.SetAbsVelocity(Vector(0, 0, 0))
    try { p.SnapEyeAngles(QAngle(0, best.EyeAngles().y, 0)) } catch (e) {}
    j.room[p.entindex()] <- j.room[best.entindex()]
    DungeonCartoon.GrantImmunity(p, jc.catchUpSafe)
    return true
}

// The lobby's over. (Round 40 - Stage 5, no world map: THE INVASION first - the Demon Lord in the sky over the world map,
// everyone watching (Cutscene.nut DemonInvasion) - then the humans are sent into his realm; the zombies zombieDelay after
// they arrive.) Phase "invasion" while it plays: like the lobby (nobody out yet, nobody hurt).
// (round 47) How long this stage's lobby lasts: the first stage the full lobbyTime, every one after it lobbyTimeLater
// (StageId is the leg's own on a marathon - its later legs are short too).
function DungeonCartoon::LobbyTime()
{
    local jc = DungeonCartoon.JourneyCfg
    local id = DungeonCartoon.StageId()
    return (id == "1" || id == "warmup" || id == "dev") ? jc.lobbyTime : jc.lobbyTimeLater
}

// (2026-12-22 hotfix - the user: "we only want to see it once ... the next [rounds] we just skip it, so we spawn directly
// inside") the invasion film once a map: every stage 5 round after the first sends the humans straight in
DC_Keep("InvasionSeen", false)

function DungeonCartoon::JourneyLobbyEnd(now)
{
    local j = DungeonCartoon.Journey
    if (DungeonCartoon.JourneyNoWorld() && ("DemonInvasion" in DungeonCartoon) && !DungeonCartoon.InvasionSeen)
    {
        j.phase = "invasion"
        if (DungeonCartoon.DemonInvasion(function() {
                if (DungeonCartoon.Journey.phase == "invasion")
                    DungeonCartoon.JourneySendHumans(Time())
            }))
        {
            DungeonCartoon.InvasionSeen = true
            return
        }
    }
    DungeonCartoon.JourneySendHumans(now)
}

// The humans go - and can be hurt from now on (every immunity ends here, so none carries over).
function DungeonCartoon::JourneySendHumans(now)
{
    local j = DungeonCartoon.Journey
    j.phase = "out"
    j.sentAt = now
    local first = (DungeonCartoon.JourneyNoWorld() && j.chain.len() > 0) ? j.chain[0] : 0   // (round 40: no world map)
    if ("StatSetOut" in DungeonCartoon)
        DungeonCartoon.StatSetOut()   // (a quest's time runs from here - Stats.nut)
    local spots = DungeonCartoon.JourneySpots(DungeonCartoon.JourneyCfg.startPrefix + DungeonCartoon.StageId())
    local n = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
            continue
        DungeonCartoon.EndImmunity(p)
        local sc = p.GetScriptScope()
        if (sc != null && ("dcImmuneSave" in sc))
            sc.dcImmuneSave = 2
        NetProps.SetPropInt(p, "m_takedamage", 2) // DAMAGE_YES
        if (p.entindex() in j.fed)
        {
            // the Farmers' meal: extra health for the road (health, not an immunity - it's just more to lose)
            p.SetHealth(p.GetHealth() + DungeonCartoon.NpcCfg.mealHealth)
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0778FF78You ate Aton and Vanyarin's meal on the way out: +" + DungeonCartoon.NpcCfg.mealHealth + " health.")
        }
        if (spots.len() > 0)
            DungeonCartoon.StageSendTo(p, spots, n++)
        j.room[p.entindex()] <- first
    }
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FFD700The humans set out! \x07FFFFFFThe zombies follow in " + DungeonCartoon.JourneyCfg.zombieDelay.tointeger() + "s.")
    if (first != 0)
        DungeonCartoon.RoomEnter(first)   // (round 40: no world map - its spots are in the first room: in it now)
    else
        DungeonCartoon.MusicZone("world")
}

// (round 40) A stage without a world map (Stage 5 - MapData: safeRoom 0): the lobby sends its humans straight into its
// first room, and it's won when the last room's boss dies (JourneyEndRoom)
function DungeonCartoon::JourneyNoWorld()
{
    local id = DungeonCartoon.StageId()
    local js = DungeonCartoon.JourneyCfg.stages
    return (id in js) && ("safeRoom" in js[id]) && js[id].safeRoom == 0
}

// the stage's safe room: its own (the safe islet) - or, with no world map, the room where it was won
function DungeonCartoon::JourneySafeRoom()
{
    local id = DungeonCartoon.StageId()
    local js = DungeonCartoon.JourneyCfg.stages
    if (!(id in js) || !("safeRoom" in js[id]))
        return -1
    return (js[id].safeRoom != 0) ? js[id].safeRoom : DungeonCartoon.Journey.endRoom
}

// (round 40) Stage 5: the Demon Lord is dead - his realm is coming down: everyone told, the ground shakes, the way on is
// the last room (THE COLLAPSING RIFT - its hold opens the portal home)
function DungeonCartoon::JourneyRiftCollapse()
{
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF5A3CTHE RIFT IS COLLAPSING! \x07FFFFFFRun for the portal home - through the last chamber, before it all falls!")
    DungeonCartoon.ScreenText(null, 3, "THE RIFT IS COLLAPSING!", "255 90 60", -1, DungeonCartoon.GuideCfg.calloutY, 4.0, 0.2, 1.0)
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive())
            DungeonCartoon.BossShake(p.GetOrigin(), 8.0, 400.0, 3.0)
}

// (round 40) Stage 5: through the portal home - back in the Tavern (a safe zone: nobody hurt there). The first one: the
// stage is all but won - the rest have winDelay to make it, then the Rift falls (the collapse film, then the end).
function DungeonCartoon::JourneyRiftHome(p)
{
    local j = DungeonCartoon.Journey
    local home = []
    for (local e = null; e = Entities.FindByClassname(e, "info_player_counterterrorist"); )
        home.append(e)
    if (home.len() == 0)
        return false
    if (!("homeN" in j))
        j.homeN <- 0
    DungeonCartoon.StageSendTo(p, home, j.homeN++)
    j.room[p.entindex()] <- -1   // (out of the Rift)
    if (!("home" in j))
        j.home <- {}
    j.home[p.entindex()] <- true   // (round 42: came through the portal - only they stay in the Tavern; a !ztele doesn't count)
    DungeonCartoon.CenterMsg(p, "HOME - you made it out of the Rift!", 3.0)
    if (j.safeAt <= 0.0)
    {
        j.safeAt = Time()
        DungeonCartoon.StageComplete()
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0778FF78" + DungeonCartoon.PlayerName(p) + " made it through the portal! \x07FFFFFFThe Rift falls in "
            + DungeonCartoon.JourneyCfg.winDelay.tointeger() + "s - everyone still in it, RUN!")
        DungeonCartoon.ScreenText(null, 3, "THE PORTAL HOME!", DungeonCartoon.JourneyCfg.titleColor, -1, DungeonCartoon.GuideCfg.calloutY, 3.0, 0.2, 0.8)
    }
    return true
}

// (round 40, its first version - the stage won at the boss's death; kept for a no-world stage whose last room is its
// arena) The last room's boss is dead - a stage with no world map is won: that room is the safe room now (the humans
// in it can't be hurt), the zombies die winDelay from now
function DungeonCartoon::JourneyEndRoom(id)
{
    local j = DungeonCartoon.Journey
    if (j.safeAt > 0.0)
        return false
    j.endRoom = id
    j.safeAt = Time()
    DungeonCartoon.StageComplete()
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0778FF78" + DungeonCartoon.StageName() + " is won! \x07FFFFFFNobody here can be hurt now - the zombies are banished in "
        + DungeonCartoon.JourneyCfg.winDelay.tointeger() + "s.")
    return true
}

function DungeonCartoon::JourneySendZombies(now)
{
    local j = DungeonCartoon.Journey
    j.phase = "trek"
    local spots = DungeonCartoon.JourneySpots(DungeonCartoon.JourneyCfg.startPrefix + DungeonCartoon.StageId())
    local n = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_ZOMBIE_TEAM)
            continue
        if (spots.len() > 0)
            DungeonCartoon.StageSendTo(p, spots, n++)
        j.room[p.entindex()] <- 0
        DungeonCartoon.PortalArrive(p, 0)   // (2026-10-24: the first release - its resistance too)
    }
    if (!DungeonCartoon.ZombiePowers && DungeonCartoon.ZombiePowersBy == "lobby")
        DungeonCartoon.SetZombiePowers(true, null, false)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF6666The zombies are loose!")
}

function DungeonCartoon::JourneySpots(name)
{
    local out = DungeonCartoon.StageDests(name)
    if (out.len() == 0)
        printl("[DC] journey: no entity named " + name)
    return out
}

// Someone spawned late (the spawn room's trigger - DC_StageSpawn): after the humans (never while the lobby lasts).
function DungeonCartoon::JourneySpawn(p)
{
    local j = DungeonCartoon.Journey
    if (j.phase == "lobby" || j.phase == "invasion" || j.phase == "break" || (j.phase == "out" && p.GetTeam() == DC_ZOMBIE_TEAM))
        return false // (they go with the others - a marathon's break: they wait in the Tavern)
    if (j.safeAt > 0.0 && DungeonCartoon.JourneyNoWorld() && p.GetTeam() == DC_HUMAN_TEAM && ("home" in j) && (p.entindex() in j.home))
        return false // (round 42 - the user: Stage 5 won - through the portal home they're IN the Tavern's spawn: they stay,
                     //  safe - this trigger used to send them straight back to the Rift's last room)
    if (p.entindex() in j.spec)
        delete j.spec[p.entindex()]
    local late = !(p.entindex() in j.room)   // (never out with the others this round: they just joined)
    if (p.GetTeam() == DC_ZOMBIE_TEAM)
        foreach (id, v in j.sealed)
            if (j.spot == "dc_room_" + id + "_in" && DungeonCartoon.RoomSpectate(p, id))
                return true   // (a boss fight on: they watch from its balcony)
    // (a zombie: where the humans were before - the room they just left - for afkDelay after they moved on; then where
    // they are, as everyone else)
    local spot = j.spot
    local back = p.GetTeam() == DC_ZOMBIE_TEAM && j.behind != null && Time() < j.behindAt + DungeonCartoon.JourneyCfg.afkDelay
        && DungeonCartoon.StageDests(j.behind).len() > 0
    if (back)
        spot = j.behind
    local spots = DungeonCartoon.StageDests(spot)
    if (spots.len() == 0)
    {
        printl("[DC] journey: no entity named " + spot + " to send a late player to")
        return false
    }
    if (!(spot in j.sendN))
        j.sendN[spot] <- 0
    DungeonCartoon.StageSendTo(p, spots, j.sendN[spot]++)
    local roomOf = function(s) { foreach (id, r in DungeonCartoon.JourneyCfg.rooms) if (s == "dc_room_" + id + "_in") return id; return 0 }
    j.room[p.entindex()] <- roomOf(spot)
    DungeonCartoon.PortalArrive(p, j.room[p.entindex()])   // (2026-10-24: a zombie respawned in through the way in - its resistance too)
    if (late)
        DungeonCartoon.LateWelcome(p, roomOf(j.spot), back)
    return true
}

// A late joiner is told where the others are (round 17 - the user): "Your team is in The Cells (room 4) - you'll
// spawn at its entrance." Once a round each (ClientPrint - nothing new in the string pool).
function DungeonCartoon::LateWelcome(p, id, behind = false)
{
    local j = DungeonCartoon.Journey
    local k = p.entindex()
    if (DungeonCartoon.IsBot(p) || (k in j.welcomed))
        return false
    j.welcomed[k] <- true
    local who = (p.GetTeam() == DC_ZOMBIE_TEAM) ? "The humans are" : "Your team is"
    local rc = DungeonCartoon.JourneyCfg.rooms
    if (id <= 0 || !(id in rc) || !("name" in rc[id]))
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700Welcome! \x07FFFFFF" + ((who == "Your team is") ? "Your team has" : "The humans have")
            + " just set out - you'll spawn where they started.")
        return true
    }
    local i = j.chain.find(id)
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700Welcome! \x07FFFFFF" + who + " in \x07FFD700" + rc[id].name + ((i != null) ? " (room " + (i + 1) + ")" : "")
        + (behind ? "\x07FFFFFF - you'll spawn a room behind them." : "\x07FFFFFF - you'll spawn at its entrance."))
    return true
}

// ---------------------------------------------------------------- the rooms
// The room after `id` in this round's chain (0 = the world map: the first room). null: the last.
function DungeonCartoon::RoomAfter(id)
{
    local chain = DungeonCartoon.Journey.chain
    if (id == 0)
        return (chain.len() > 0) ? chain[0] : null
    local i = chain.find(id)
    return (i != null && i + 1 < chain.len()) ? chain[i + 1] : null
}

// Someone touched room id's way out.
function DungeonCartoon::RoomExit(p, id)
{
    local j = DungeonCartoon.Journey
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || !p.IsAlive() || !DungeonCartoon.JourneyOn())
        return false
    local next = DungeonCartoon.RoomAfter(id)
    if (next == null)
    {
        // (round 40: Stage 5 - the last room's way out is the portal home)
        if (p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.JourneyNoWorld() && j.chain.len() > 0 && id == j.chain.top())
            return DungeonCartoon.JourneyRiftHome(p)
        return false
    }
    local human = p.GetTeam() == DC_HUMAN_TEAM
    if (!human)
    {
        if ((next in j.sealed) && DungeonCartoon.RoomSpectate(p, next))
            return true   // (a boss fight: up on its balcony, to watch)
        local why = (next in j.sealed) ? "The way is sealed - it opens soon" : (!(next in j.entered) ? "No human has gone that way yet" : null)
        if (why != null)
        {
            local k = p.entindex()
            if (!(k in j.warnAt) || Time() >= j.warnAt[k])
            {
                j.warnAt[k] <- Time() + 2.0
                DungeonCartoon.CenterMsg(p, why, 1.5)
            }
            return false
        }
    }
    if (("SecretBossBlocks" in DungeonCartoon) && DungeonCartoon.SecretBossBlocks(p, id))
        return false   // (round 46: the Broodmother's webs hold her lair's way out - bosses4.nut)
    DungeonCartoon.RoomSend(p, next)
    if (human && !(next in j.entered))
        DungeonCartoon.RoomEnter(next)
    return true
}

// (2026-10-16) a zombie through a portal: hard to push back for a moment (passives.nut KnockbackTaken / ApplyKnockback).
// (2026-10-20 - the user: "should not be active on segments where you go through a door portal to a boss room") a boss
// arena or a secret lair: none. (2026-10-24 - the user: "I am not sure that portal kb is working for the resistance of
// zombies") it was given only through a room's way out (RoomSend) - not to the zombies who respawn and come in at the
// room's way in (JourneySpawn - most of them), nor at the first release (JourneySendZombies): every zombie teleport now.
// true: given.
function DungeonCartoon::PortalArrive(p, id)
{
    if (p == null || !p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_ZOMBIE_TEAM || !("PortalArrivalCfg" in DungeonCartoon))
        return false
    local pc = DungeonCartoon.PortalArrivalCfg
    if (!pc.on || pc.time <= 0.0)
        return false   // (!dc portal off / time 0: nothing)
    local rc = DungeonCartoon.JourneyCfg.rooms
    local rr = (id != null && (id in rc)) ? rc[id] : null
    if (rr != null && (("boss" in rr) || ("lair" in rr)))
        return false
    local d = DungeonCartoon.RecordOf(p)
    if (d == null || ("standIn" in d))
        return false
    d.arriveUntil <- Time() + pc.time
    if (("slows" in pc) && pc.slows)
    {
        // (2026-12-22 hotfix) a slow / stun / jump lock it brought through the door: gone
        p.ValidateScriptScope()
        local sc = p.GetScriptScope()
        if (("dcSlowGen" in sc) && sc.dcSlowGen != 0 && NetProps.GetPropFloat(p, "m_flLaggedMovementValue") < sc.dcSlowOriginal)
            DungeonCartoon.ClearSlow(p, sc.dcSlowGen)
        if ("noJumpUntil" in d)
            d.noJumpUntil = 0.0
    }
    DungeonCartoon.CenterMsg(p, "Through the door - " + ((pc.taken <= 0.0) ? "can't be pushed" : "hard to push back")
        + ((("slows" in pc) && pc.slows) ? " or slowed" : "") + " for " + DungeonCartoon.TuneSecs(pc.time) + "s: GO!", 1.5)
    return true
}

function DungeonCartoon::RoomSend(p, id)
{
    local j = DungeonCartoon.Journey
    local name = "dc_room_" + id + "_in"
    local spots = DungeonCartoon.StageDests(name)
    if (spots.len() == 0)
    {
        printl("[DC] journey: no entity named " + name)
        return false
    }
    if (!(name in j.sendN))
        j.sendN[name] <- 0
    DungeonCartoon.StageSendTo(p, spots, j.sendN[name]++)
    j.room[p.entindex()] <- id
    if (p.GetTeam() == DC_HUMAN_TEAM && ("SetPieceReminder" in DungeonCartoon) && (id in DungeonCartoon.JourneyCfg.rooms))
        DungeonCartoon.SetPieceReminder(p, DungeonCartoon.JourneyCfg.rooms[id], false)   // (2026-10-18: a rising-lava / flooding room's TIP, every time)
    DungeonCartoon.PortalArrive(p, id)   // (2026-10-16: a zombie through the way in - hard to push back for a moment)
    if ("AchRoom" in DungeonCartoon)
        DungeonCartoon.AchRoom(p, id)   // (Cartographer - achievements.nut)
    if (p.entindex() in j.spec)
        delete j.spec[p.entindex()]   // (off the balcony)
    return true
}

// The first human is in: its relay, its music, and late zombies come in by its door from now on.
function DungeonCartoon::RoomEnter(id)
{
    local j = DungeonCartoon.Journey
    j.entered[id] <- true
    if ("MobRoomWake" in DungeonCartoon)
        DungeonCartoon.MobRoomWake(id)   // (round 41: its creatures wake - npcs.nut)
    DungeonCartoon.RoomSeen(id)   // (walked: the next roads draw the rooms nobody has seen yet first)
    DungeonCartoon.JourneyMoveSpot("dc_room_" + id + "_in")
    DungeonCartoon.ClearWaypoints()   // (they found the way on)
    // the room before it (or the world map) is left behind from now: its zombies are moved on after afkDelay
    local i = j.chain.find(id)
    local prev = (i == null || i == 0) ? 0 : j.chain[i - 1]
    if (!(prev in j.leftAt))
        j.leftAt[prev] <- Time()
    // the stage's safe room: the end - nobody follows them in, the zombies die winDelay from now
    local st = DungeonCartoon.JourneyCfg.stages[DungeonCartoon.StageId()]
    if (id == st.safeRoom && j.safeAt <= 0.0)
    {
        j.safeAt = Time()
        j.sealed[id] <- true
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0778FF78The first of you made it out! \x07FFFFFFEveryone who reaches safety can't be hurt - the dungeon takes the zombies in "
            + DungeonCartoon.JourneyCfg.winDelay.tointeger() + "s.")
        DungeonCartoon.ScreenText(null, 3, "SAFE AT LAST!", DungeonCartoon.JourneyCfg.titleColor, -1, DungeonCartoon.GuideCfg.calloutY, 3.0, 0.2, 0.8)
    }
    local rc = DungeonCartoon.JourneyCfg.rooms
    if (id in rc)
    {
        local r = rc[id]
        if ("music" in r)
            DungeonCartoon.MusicZone(r.music)
        if ("name" in r)
        {
            // (round 44 - the user: a room counter) under its name: how far along, and how far to the next boss
            local line = "- " + r.name.toupper() + " -"
            local count = DungeonCartoon.RoomCount(id)
            if (count != null)
                line += "\n" + count
            DungeonCartoon.ScreenText(null, 4, line, DungeonCartoon.JourneyCfg.titleColor, -1, 0.34, 2.5, 0.4, 1.2)
        }
    }
    DungeonCartoon.FireRelay("dc_room_" + id + "_enter")
    if ("SetPieceEnter" in DungeonCartoon)
        DungeonCartoon.SetPieceEnter(id)   // (round 44: the boulder run, the flame gauntlet)
    if ("SecretBossEnter" in DungeonCartoon)
        DungeonCartoon.SecretBossEnter(id)   // (round 46: the Broodmother drops in - bosses4.nut)
    if (("BossCardShow" in DungeonCartoon) && (id in rc) && ("boss" in rc[id]))
        DungeonCartoon.BossCardShow(rc[id].boss)   // (2026-10-20: a boss arena - its attack card while the hold counts down)
}

// (round 44) "Room 5 of 11  |  boss in 2" for room id on this road (its rooms - not the safe islet at its end), or null.
// A bounded set of texts (the roads' lengths) - the string pool is fine.
function DungeonCartoon::RoomCount(id)
{
    local j = DungeonCartoon.Journey
    local rc = DungeonCartoon.JourneyCfg.rooms
    if (!("chain" in j) || j.chain == null)
        return null
    local rooms = []
    foreach (x in j.chain)
        if ((x in rc) && ("kind" in rc[x]))
            rooms.append(x)
    local i = rooms.find(id)
    if (i == null)
        return null
    local s = "Room " + (i + 1) + " of " + rooms.len()
    for (local k = i; k < rooms.len(); k++)
        if ("boss" in rc[rooms[k]])
        {
            local m = k - i
            s += (m == 0) ? "  |  BOSS" : ((m == 1) ? "  |  boss next" : "  |  boss in " + m)
            break
        }
    return s
}

// Every living human who isn't in room id is brought in (a boss arena shutting).
function DungeonCartoon::RoomGather(id)
{
    local j = DungeonCartoon.Journey
    local n = 0
    // (an arena: its stragglers watch from the cage with the zombies instead - RoomSealSpec; the user: "all humans
    // that are not in the boss room should be teleported to the zombie cage")
    if (DungeonCartoon.StageDests("dc_room_" + id + "_spec").len() > 0)
        return 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM)
            continue
        local k = p.entindex()
        if ((k in j.room) && j.room[k] == id)
            continue
        if (DungeonCartoon.RoomSend(p, id))
            n++
    }
    if (n > 0)
        DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07AAAAAA(" + n + " straggler" + ((n == 1) ? "" : "s") + " pulled in)")
    return n
}

// A zombie up on room id's balcony (dc_room_<id>_spec) to watch its fight - false if it has none.
function DungeonCartoon::RoomSpectate(p, id)
{
    local j = DungeonCartoon.Journey
    local name = "dc_room_" + id + "_spec"
    local spots = DungeonCartoon.StageDests(name)
    if (spots.len() == 0)
        return false
    if (!(name in j.sendN))
        j.sendN[name] <- 0
    DungeonCartoon.StageSendTo(p, spots, j.sendN[name]++)
    j.room[p.entindex()] <- id
    j.spec[p.entindex()] <- id
    DungeonCartoon.CenterMsg(p, "A boss fight! Watch from up here - you're let down when it's over", 3.0)
    return true
}

// The arena seals: it's the humans' - any zombie in it goes up to the balcony.
function DungeonCartoon::RoomSealSpec(id)
{
    local j = DungeonCartoon.Journey
    j.sealed[id] <- true
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive() || (p.entindex() in j.spec))
            continue
        if (p.GetTeam() == DC_ZOMBIE_TEAM && DungeonCartoon.RoomOf(p) == id)
            DungeonCartoon.RoomSpectate(p, id)
        else if (p.GetTeam() == DC_HUMAN_TEAM && DungeonCartoon.RoomOf(p) != id)
            DungeonCartoon.RoomSpectate(p, id)   // (a human who didn't make it in: the balcony - down first when it's over)
    }
}

// Its boss is dead: the zombies' powers stay off (the arena's), the balcony comes down releaseDelay from now.
function DungeonCartoon::RoomBossDown(id)
{
    local j = DungeonCartoon.Journey
    j.releaseAt[id] <- Time() + DungeonCartoon.JourneyCfg.releaseDelay
    local down = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && (p.entindex() in j.spec) && j.spec[p.entindex()] == id)
            down.append(p)
    foreach (p in down)
    {
        delete j.spec[p.entindex()]
        DungeonCartoon.RoomSend(p, id)   // (humans first - the zombies come down releaseDelay later)
    }
    if (("WayShown" in DungeonCartoon) && (id in DungeonCartoon.WayShown))
        delete DungeonCartoon.WayShown[id]   // (round 26: its death film already put the arrow up)
    else
        j.wayAt[id] <- Time() + DungeonCartoon.JourneyCfg.waypoint.delay   // (as its gate opens: the arrow over the way on)
    if (DungeonCartoon.JourneyNoWorld() && j.chain.len() > 1 && DungeonCartoon.RoomAfter(id) == j.chain.top())
        DungeonCartoon.JourneyRiftCollapse()   // (round 40: Stage 5 - the Demon Lord dead: his realm comes down)
    if (DungeonCartoon.ZombiePowers)
        DungeonCartoon.SetZombiePowers(false, "arena", false)
    else if (DungeonCartoon.ZombiePowersBy == "boss")
        DungeonCartoon.ZombiePowersBy = "arena"   // (round 47: already off by its boss - SetZombiePowers does nothing then: the arena's
                                                   //  now, so its release gives them back - a secret boss withdrawn never lifted its seal)
}

// The way on out of room `id` (its dc_room_<id>_out), marked for everyone: a golden arrow bobbing over it, a beam of
// light down to the floor - and the line on screen. Gone once the humans are in the next room (RoomEnter).
function DungeonCartoon::RoomWaypoint(id)
{
    local w = DungeonCartoon.JourneyCfg.waypoint
    // (on the floor in front of the way out - dc_room_<id>_way, from the map's generator; else the door itself)
    local spot = Entities.FindByName(null, "dc_room_" + id + "_way")
    if (spot == null)
        spot = Entities.FindByName(null, "dc_room_" + id + "_out")
    if (spot == null)
    {
        printl("[DC] journey: no dc_room_" + id + "_out to mark the way on")
        return null
    }
    DungeonCartoon.ClearWaypoints()
    local e = SpawnEntityFromTable("prop_dynamic", { targetname = "dc_waypoint", model = w.model, solid = 0, disableshadows = 1,
                                                     DefaultAnim = "idle", origin = spot.GetOrigin() + Vector(0, 0, w.height), angles = Vector(0, 0, 0) })
    if (e != null && ("AchGoldWaypoints" in DungeonCartoon) && DungeonCartoon.AchGoldWaypoints())
        e.AcceptInput("Color", DungeonCartoon.AchCfg.gold, null, null)   // (a Cartographer among the humans - achievements.nut)
    DungeonCartoon.ScreenText(null, 3, w.title, "120 255 120", -1, DungeonCartoon.GuideCfg.calloutY, 4.0, 0.3, 1.0)
    DungeonCartoon.ScreenText(null, 2, w.hint, "255 255 255", -1, DungeonCartoon.GuideCfg.hintY, 4.0, 0.3, 1.0)
    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x0778FF78The way on is open! \x07FFFFFF" + w.hint + ".")
    return e
}

function DungeonCartoon::ClearWaypoints()
{
    local old = []
    for (local e = null; e = Entities.FindByName(e, "dc_waypoint"); )
        old.append(e)
    foreach (e in old)
        e.Kill()
}

// The balcony comes down: its zombies to the arena's way in, the arena open, their powers back.
function DungeonCartoon::RoomRelease(id)
{
    local j = DungeonCartoon.Journey
    if (id in j.sealed)
        delete j.sealed[id]
    local down = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && (p.entindex() in j.spec) && j.spec[p.entindex()] == id)
            down.append(p)
    foreach (p in down)
    {
        delete j.spec[p.entindex()]
        if (p.IsAlive() && p.GetTeam() == DC_ZOMBIE_TEAM)
            DungeonCartoon.RoomSend(p, id)
    }
    foreach (k, r in clone j.spec)
        if (r == id)
            delete j.spec[k]   // (gone meanwhile)
    if (!DungeonCartoon.ZombiePowers && DungeonCartoon.ZombiePowersBy == "arena")
        DungeonCartoon.SetZombiePowers(true)
    return down.len()
}

// Room id's boss rises (its `boss` kind) at dc_room_<id>_boss.
function DungeonCartoon::RoomBoss(id)
{
    local rc = DungeonCartoon.JourneyCfg.rooms
    if (!(id in rc) || !("boss" in rc[id]))
        return null
    local spot = Entities.FindByName(null, "dc_room_" + id + "_boss")
    if (spot == null)
    {
        printl("[DC] journey: no entity named dc_room_" + id + "_boss")
        return null
    }
    local kind = rc[id].boss
    DungeonCartoon.StageLastBoss = kind
    local h = DungeonCartoon.StartBoss(kind, spot.GetOrigin(), spot.GetAngles().y)
    if (h != null)
        h.GetScriptScope().room <- id // (its death fires dc_room_<id>_boss_dead - Bosses.nut)
    return h
}

// The room a player is in (0: the world map, null: not out yet).
function DungeonCartoon::RoomOf(p)
{
    local k = DungeonCartoon.IdxOf(p)   // (round 49: its slot from the snapshot's map)
    return (k in DungeonCartoon.Journey.room) ? DungeonCartoon.Journey.room[k] : null
}

// ---------------------------------------------------------------- the spawn room's NPCs
// (their use-buttons, from the map: !activator RunScriptCode DC_LoreTalk() / DC_FarmerTalk())
//   The Lorekeeper: this round's quest - its story, its goal and the road through the dungeon it leads down.
//   The Farmers: a meal for the road - once a round, humans, in the lobby: mealHealth extra health when they set out.
DungeonCartoon.NpcCfg <- {
    mealHealth = 25
    talkGap    = 3.0    // seconds before the same player gets the same talk again
    textY      = 0.64   // the Lorekeeper's words on screen (channel 5)
    idleLore   = [      // (no quest this round - the warmup, a stage that isn't an adventure)
        "Every road on the world map ends at a door, and behind every door is a story. Pick a stage - I'll tell you yours.",
        "Four lands, four dungeons. The crypt of spring, the frozen keep, the ember keep, the golden vault. None of them sleep well.",
        "I've written down every adventurer who went into the Sunken Crypt. The book is thinner than you'd hope."
    ]
    // the farmers - each answers for themselves (zombie: a zombie presses E; later: not in the lobby; fed: had theirs)
    aton = { zombie = "Aton raises his pitchfork. \x07FFFFFF\"Off our land, you rotten thing!\"",
             later  = "Meals are for those setting out. Come back before the next quest.",
             fed    = "You've had yours, friend. Leave some for the rest.",
             meal   = "Here - carrots and a bit of bread. Eat it on the road." }
    vanyarin = { zombie = "Vanyarin ducks behind the cart. \x07FFFFFF\"Aton! It's one of THEM!\"",
                 later  = "Come back before you set out on a quest - we'll have food for the road.",
                 fed    = "You've had yours! Save some for the others.",
                 meal   = "Fresh from the field this morning. Mind you eat it before the crypt eats you." }
}
::DC_LoreTalk   <- function() { DungeonCartoon.LoreTalk(DC_Caller(this)) }

// ---------------------------------------------------------------- the training dummies (round 18 - the user)
// Three in the Hall of Heroes (tavern.py: the prop_dynamics dc_dummy_<n>), in the summons list like a boss - so every
// human attack that hits skeletons hits them too. A hit pops its number over the dummy (BossPopFlush - Bosses.nut), it
// flashes and rocks, and whoever hit it sees their damage in the middle of their screen: the hit, their DPS and their
// total since they started. A pause of `reset` ends their go - its result goes in their chat. (round 22 - the user: the
// healers' too - a heal bolt aimed at one, a Healing Wave, a Renewal or a Holy Font over it: their healing, the same way)
DungeonCartoon.DummyCfg <- { prefix = "dc_dummy_", count = 3, pad = 22.0, hpad = 44.0, height = 85.0, reset = 4.0, tilt = 6.0,
                             flash = "255 150 150", healFlash = "150 255 150", plain = "255 255 255",
                             recordSecs = 5.0 }   // (a go this long or longer counts for the Hall's plaque and Dummy Destroyer)

// (every round - KillAllSummons calls it, the summons list just emptied)
function DungeonCartoon::DummySetup()
{
    local c = DungeonCartoon.DummyCfg
    local n = 0
    for (local i = 0; i < c.count; i++)
    {
        local h = Entities.FindByName(null, c.prefix + i)
        if (h == null || !h.IsValid())
            continue
        h.ValidateScriptScope()
        local s = h.GetScriptScope()
        s.isDummy  <- true
        s.h        <- h
        s.bt       <- { height = c.height }   // (what BossPopFlush reads: where the numbers start)
        s.curScale <- 1.0
        s.popAcc   <- 0.0
        s.popAt    <- 0.0
        s.popWait  <- false
        s.flashAt  <- 0.0
        s.yaw      <- h.GetAngles().y
        s.runs     <- {}      // entindex -> their go: { t0, last, total, hits, best, waiting }
        s.healRuns <- {}      // (the same, healing it)
        s.dying    <- false
        DungeonCartoon.Summons[h.entindex()] <- { prop = h, ownerIdx = -1, dummy = true, keepSkin = true, pad = c.pad, hpad = c.hpad }
        n++
    }
    return n
}

// A hit on one (DamageSummon - the hit's power and the attacker's bonuses already in `damage`).
function DungeonCartoon::DummyHit(h, s, damage, attacker)
{
    local c = DungeonCartoon.DummyCfg
    local now = Time()
    if (damage <= 0.0 || !h.IsValid())
        return
    // its number over it (hits close together added up - as on a boss)
    s.popAcc += damage
    if (!s.popWait)
    {
        s.popWait = true
        DungeonCartoon.Later(DungeonCartoon.BossCfg.pop.every, function() {
            s.popWait = false
            if (s.h.IsValid())
                DungeonCartoon.BossPopFlush(s, Time())
        })
    }
    // a flash and a rock
    if (now - s.flashAt > 0.15)
    {
        s.flashAt = now
        h.AcceptInput("Color", c.flash, null, null)
        EntFireByHandle(h, "Color", c.plain, 0.1, null, null)
        h.SetLocalAngles(QAngle(0, s.yaw, c.tilt))
        DungeonCartoon.Later(0.09, function() { if (s.h.IsValid()) s.h.SetLocalAngles(QAngle(0, s.yaw, -c.tilt * 0.5)) })
        DungeonCartoon.Later(0.2, function() { if (s.h.IsValid()) s.h.SetLocalAngles(QAngle(0, s.yaw, 0)) })
    }
    DungeonCartoon.DummyScore(s, attacker, damage, false)
}

// Healing on one (round 22): `amount` from `healer` - nothing happens to the dummy, the healer sees what it would have
// healed (all of it: a dummy is never full).
function DungeonCartoon::DummyHeal(h, amount, healer)
{
    if (amount <= 0.0 || h == null || !h.IsValid())
        return
    local s = h.GetScriptScope()
    if (s == null || !("isDummy" in s))
        return
    local now = Time()
    if (now - s.flashAt > 0.15)
    {
        s.flashAt = now
        h.AcceptInput("Color", DungeonCartoon.DummyCfg.healFlash, null, null)
        EntFireByHandle(h, "Color", DungeonCartoon.DummyCfg.plain, 0.15, null, null)
        DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, DungeonCartoon.DummyCfg.height), "tsunade_heal_icon", 0.3)
    }
    DungeonCartoon.DummyScore(s, healer, amount, true)
}

// The dummies within `radius` of pos (round 22: the healers' area heals reach them) - their handles.
function DungeonCartoon::DummiesNear(pos, radius)
{
    local out = []
    foreach (idx, entry in DungeonCartoon.Summons)
        if (("dummy" in entry) && entry.prop != null && entry.prop.IsValid())
        {
            local d = entry.prop.GetOrigin() - pos
            if (d.x * d.x + d.y * d.y <= radius * radius && fabs(d.z) < 120.0)
                out.append(entry.prop)
        }
    return out
}

// Whoever hit (or healed) it: their go's readout - a heal and a hit are separate goes.
function DungeonCartoon::DummyScore(s, attacker, amount, heal)
{
    local c = DungeonCartoon.DummyCfg
    local now = Time()
    if (attacker == null || !attacker.IsValid() || attacker.GetClassname() != "player")
        return
    local k = attacker.entindex()
    local runs = heal ? s.healRuns : s.runs
    local r = (k in runs) ? runs[k] : null
    if (r == null || now - r.last > c.reset)
    {
        r = { t0 = now, last = now, total = 0.0, hits = 0, best = 0.0, waiting = false, who = attacker, heal = heal }
        runs[k] <- r
    }
    r.total += amount
    r.hits++
    r.last = now
    if (amount > r.best)
        r.best = amount
    local secs = now - r.t0
    local dps = (secs >= 1.0) ? r.total / secs : r.total
    // (the dummy's readout is what it's for - !dc numbers leaves it on)
    if (heal)
        DungeonCartoon.CenterMsg(attacker, format("TRAINING DUMMY    heal +%d    %d HPS    %d in %.1fs", (amount + 0.5).tointeger(),
            (dps + 0.5).tointeger(), (r.total + 0.5).tointeger(), secs))
    else
        DungeonCartoon.CenterMsg(attacker, format("TRAINING DUMMY    hit %d    %d DPS    %d in %.1fs", (amount + 0.5).tointeger(),
            (dps + 0.5).tointeger(), (r.total + 0.5).tointeger(), secs))
    if (!r.waiting)
    {
        r.waiting = true
        DungeonCartoon.Later(c.reset + 0.05, function() { DungeonCartoon.DummyRunCheck(s, k, r) })
    }
}

// Their go over (no hit for `reset` seconds): its result in their chat.
function DungeonCartoon::DummyRunCheck(s, k, r)
{
    local c = DungeonCartoon.DummyCfg
    local left = r.last + c.reset - Time()
    if (left > 0.0)
    {
        DungeonCartoon.Later(left + 0.05, function() { DungeonCartoon.DummyRunCheck(s, k, r) })
        return
    }
    r.waiting = false
    local runs = r.heal ? s.healRuns : s.runs
    if ((k in runs) && runs[k] == r)
        delete runs[k]
    local p = r.who
    if (p == null || !p.IsValid() || r.hits < 2)
        return
    local secs = r.last - r.t0
    if (secs < 1.0)
        secs = 1.0
    local d = DungeonCartoon.RecordOf(p)
    local asWhat = (d != null && ("role" in d) && d.role != null) ? " as the " + DungeonCartoon.ClassName(d.role) : ""
    if (r.last - r.t0 >= DungeonCartoon.DummyCfg.recordSecs && ("AchDummy" in DungeonCartoon))
        DungeonCartoon.AchDummy(p, r.total / secs, r.heal)   // (a go long enough to count: the plaque, Dummy Destroyer)
    if (r.heal)
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0778FF78Training dummy: \x07FFFFFF" + (r.total + 0.5).tointeger() + " healing in " + format("%.1f", secs) + "s = \x0778FF78"
            + (r.total / secs + 0.5).tointeger() + " HPS \x07AAAAAA(" + r.hits + " heals, the biggest " + (r.best + 0.5).tointeger() + asWhat + ")")
        return
    }
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700Training dummy: \x07FFFFFF" + (r.total + 0.5).tointeger() + " damage in " + format("%.1f", secs) + "s = \x07FFD700"
        + (r.total / secs + 0.5).tointeger() + " DPS \x07AAAAAA(" + r.hits + " hits, the biggest " + (r.best + 0.5).tointeger() + asWhat + ")")
}
::DC_FarmerTalk <- function() { DungeonCartoon.FarmerTalk(DC_Caller(this)) }    // (Aton - the old single button)
::DC_AtonTalk     <- function() { DungeonCartoon.FarmerTalk(DC_Caller(this), "aton") }
::DC_VanyarinTalk <- function() { DungeonCartoon.FarmerTalk(DC_Caller(this), "vanyarin") }

function DungeonCartoon::NpcBusy(p, what)
{
    local t = DungeonCartoon.Journey.talkAt
    local k = what + p.entindex()
    if ((k in t) && Time() < t[k])
        return true
    t[k] <- Time() + DungeonCartoon.NpcCfg.talkGap
    return false
}

function DungeonCartoon::NpcAnim(name, anim)
{
    local e = Entities.FindByName(null, name)
    if (e != null)
        EntFireByHandle(e, "SetAnimation", anim, 0.0, null, null) // (back to its idle when it's done)
}

function DungeonCartoon::LoreTalk(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || DungeonCartoon.NpcBusy(p, "lore"))
        return false
    local nc = DungeonCartoon.NpcCfg
    local q = DungeonCartoon.Journey.quest
    DungeonCartoon.NpcAnim("dc_npc_lorekeeper", "interact")
    if (q == null || !DungeonCartoon.JourneyOn())
    {
        local line = nc.idleLore[RandomInt(0, nc.idleLore.len() - 1)]
        DungeonCartoon.ScreenText(p, 5, "The Lorekeeper:\n" + line, "255 235 190", -1, nc.textY, 7.0, 0.3, 1.0)
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700The Lorekeeper: \x07FFFFFF" + line)
        return true
    }
    // (round 42 - the user: "Questgivers text kinda overlaps the chat and gets messy") on screen: its name and the short
    // goal; in chat: the story, then the goal with the road's length - not every room's name
    DungeonCartoon.ScreenText(p, 5, q.title.toupper() + "\n" + q.goal, "255 235 190", -1, nc.textY, 7.0, 0.3, 1.0)
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD700" + q.title + ": \x07FFFFFF" + q.story)
    local chain = DungeonCartoon.Journey.chain
    local mins = (chain.len() > 0) ? (DungeonCartoon.ChainSecs(DungeonCartoon.StageId(), chain) / 60.0 + 0.5).tointeger() : 0
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0778FF78Goal: \x07FFFFFF" + q.goal + ((chain.len() > 0) ? " \x07AAAAAA(" + chain.len() + " rooms, about " + mins + " min)" : ""))
    return true
}

// who: "aton" or "vanyarin" - the one pressed on answers
function DungeonCartoon::FarmerTalk(p, who = "aton")
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || DungeonCartoon.NpcBusy(p, "farm"))
        return false
    local j = DungeonCartoon.Journey
    local hp = DungeonCartoon.NpcCfg.mealHealth
    local aton = (who != "vanyarin")
    local name = aton ? "Aton" : "Vanyarin"
    local lines = aton ? DungeonCartoon.NpcCfg.aton : DungeonCartoon.NpcCfg.vanyarin
    local say = null
    if (p.GetTeam() != DC_HUMAN_TEAM)
        say = "\x07FF6666" + lines.zombie
    else if (j.phase != "lobby")
        say = "\x07FFD700" + name + ": \x07FFFFFF\"" + lines.later + "\" \x07AAAAAA(+" + hp + " health, on quests)"
    else if (p.entindex() in j.fed)
        say = "\x07FFD700" + name + ": \x07FFFFFF\"" + lines.fed + "\""
    else
    {
        j.fed[p.entindex()] <- true
        if ("AchAdd" in DungeonCartoon)
            DungeonCartoon.AchAdd(p, "meals", 1)   // (Regular - achievements.nut)
        say = "\x07FFD700" + name + ": \x07FFFFFF\"" + lines.meal + "\" \x0778FF78(+" + hp + " health when you set out)"
        DungeonCartoon.NpcAnim(aton ? "dc_npc_farmer_a" : "dc_npc_farmer_b", aton ? "use_item" : "interact")
    }
    DungeonCartoon.Print(p, DC_PRINT_CHAT, say)
    return true
}

// ---------------------------------------------------------------- the stories
// Each stage: several, one drawn at random every round. title / story (what the
// lore master tells) / goal (the task, short - on screen in the lobby).
DungeonCartoon.QuestCfg <- {
    noRepeat = 3   // a stage's last this many stories aren't drawn again (round 16)
    // Every quest shapes its stage's road (`layout` - see RoomChain):
    //   rooms  = its KEY rooms, by kind - always on its road, in this order, each at a random place along it
    //            (below ground: hall gallery ring library terrace prison cavern courtyard - above ground: glade ravine
    //            switchback cliffclimb ruins - and the boss's arena: arena / field (round 47: both halls now - 'field' is the second one)
    //   count  = how many rooms between the entrance and the boss(es): the ones not named are drawn at random
    //            (never fewer than JourneyCfg.minGap before each boss - the Sunken Crypt: 2 or 3 before each warlord)
    //   bosses = (the Sunken Crypt) the order the three warlords come in: unarmed = the Bone Colossus,
    //            onehand = the Headsman, dual = the Skeleton Warlord - always that order (each one harder)
    // A road walks 10 of the stage's 17 pool rooms (stages 2-3: 9 - round 14c, the user: more of each pool), drawn in
    // any order: about 26-31 minutes for the Sunken Crypt (three warlords), 19-23 for stages 2-3, 22-26 for stage 4
    // with its Sanctum (the rooms' `secs`, MapData.nut - the tests check every quest, every draw).
    stages = {
        ["1"] = [
            { title = "The Bone Lords", story = "Three skeleton warlords have woken beneath the old crypt, and the dead march at their call through the whispering glade.",
              goal = "Cross the glade and defeat all three warlords.",
              layout = { rooms = ["glade"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
            { title = "The Stolen Relic", story = "Grave robbers took the Saint's Relic into the Sunken Crypt. Their trail runs through the Forbidden Library.",
              goal = "Track the robbers and take the relic back.",
              layout = { rooms = ["library"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
            { title = "Silence the Bells", story = "Every night the chapel bells ring and more of the village rise. The bell ropes hang in the ruins above the crypt - and the Headsman keeps watch below.",
              goal = "Climb the chapel and silence the bells.",
              layout = { rooms = ["ruins"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
            { title = "The Headsman's Due", story = "The Headsman has sent his axe to the village square. He wants three heads by nightfall - his prisoners' first.",
              goal = "Free the prisoners and face the three warlords.",
              layout = { rooms = ["prison"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
            { title = "Into the Deep Mine", story = "The miners dug too deep and broke into the crypt from below. The dead came up the shafts - the miners never did.",
              goal = "Go down the mine and bury the warlords.",
              layout = { rooms = ["cavern"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
            { title = "The Broken Bridge", story = "The crypt's floor gave way in the night, and the Skeleton Warlord holds court on the far side of the chasm.",
              goal = "Cross the chasm to the Warlord.",
              layout = { rooms = ["fallbridge"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
            { title = "The Lost Patrol", story = "Six guards went down into the crypt last night. One came back, and all he says is 'the stairs, the endless stairs'.",
              goal = "Find the lost patrol in the crypt.",
              layout = { rooms = ["overlook"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
            { title = "The Colossus Stirs", story = "Something enormous has woken at the crypt's door, and the old furnaces under it burn again. The Headsman and the Warlord wait past the magma.",
              goal = "Beat the Colossus and cross the burning depths.",
              layout = { rooms = ["magma"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
            { title = "The Forbidden Pages", story = "A page is missing from my own book - the page about the crypt. Someone tore it out and hid it in the Great Hall.",
              goal = "Find the page and take it from the Warlord.",
              layout = { rooms = ["greathall"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
            { title = "The Long Night", story = "The sun hasn't come up over the crypt in three days. The dead pour out of the old forge faster than we can count.",
              goal = "Cross the forge and end all three warlords.",
              layout = { rooms = ["forge"], count = 10, bosses = ["unarmed", "onehand", "dual"] } }
        ],
        ["2"] = [
            { title = "The Frozen Heart", story = "A golem of living ice has taken the Frostbound Keep, and the winter it brings has not ended in a year.",
              goal = "Storm the keep and shatter the Frost Golem.",
              layout = { rooms = ["cavern", "hall", "arena"], count = 9 } }
            { title = "Lost Expedition", story = "The last expedition to the north sent one message: 'It is awake - down in the ice vault.' Nothing since.",
              goal = "Follow the expedition to the Ice Vault.",
              layout = { rooms = ["ravine", "cliffclimb", "field"], count = 9 } }
            { title = "The Last Fire", story = "The keep's great hearth was the only fire the north had left. The way to relight it is written in the library.",
              goal = "Carry the fire-writ to the Frost Golem.",
              layout = { rooms = ["library", "greathall", "arena"], count = 9 } }
            { title = "Avalanche Pass", story = "The pass above the keep is the only way round the golem's gate - if the snow holds. It won't hold for long.",
              goal = "Climb the pass and meet the golem in its vault.",
              layout = { rooms = ["boulder", "cliffclimb", "field"], count = 9 } }
            { title = "The Ice Road", story = "The old ice road runs from the ravine down into the keep's caverns. Smugglers used it. Now something else does.",
              goal = "Follow the ice road to the Frozen Heart.",
              layout = { rooms = ["ravine", "cavern", "arena"], count = 9 } }
            { title = "The Silent Garrison", story = "The keep's garrison stopped answering the horn a week ago. Their banners still fly. Nobody walks the walls.",
              goal = "Search the garrison - find what froze them.",
              layout = { rooms = ["prison", "hall", "arena"], count = 9 } }
            { title = "Wolves at the Wall", story = "The golem's cold has driven everything with teeth down from the mountains - and the dead with them.",
              goal = "Hold the walls and meet the golem in its vault.",
              layout = { rooms = ["gallery", "ravine", "field"], count = 9 } }
            { title = "The Glacier Crossing", story = "The glacier moved in the night and cut the keep in two. The only way to the golem is over the ice.",
              goal = "Climb the glacier and reach the Ice Vault.",
              layout = { rooms = ["cliffclimb", "gallery", "field"], count = 9 } }
            { title = "The Frozen Library", story = "The keep's scholars wrote down how the golem was made. The pages are in its library - and the rest in the caverns below.",
              goal = "Find the scholars' pages, then face the golem.",
              layout = { rooms = ["library", "cavern", "arena"], count = 9 } }
            { title = "Heart of Winter", story = "Everything the winter touches answers to the golem. To reach it you'll have to cross all of it.",
              goal = "Head north to the golem in its vault.",
              layout = { rooms = ["chasmhall", "greathall", "field"], count = 9 } }
        ],
        ["3"] = [
            { title = "The Black Knight", story = "A knight in black armour has taken the Ember Keep and challenges any who dare the autumn road. None have returned.",
              goal = "Breach the keep and defeat the Black Knight.",
              layout = { rooms = ["forge", "hall", "arena"], count = 9 } }
            { title = "The Burning Harvest", story = "The fields of the Ember Wilds burn every night, set alight by riders from the Black Knight's keep.",
              goal = "Ride through the ashes to the burning tourney.",
              layout = { rooms = ["magma", "gorge", "field"], count = 9 } }
            { title = "A Knight's Wager", story = "The Black Knight has sent his gauntlet to the village: face him in his hall, or he comes for the village himself.",
              goal = "Answer the challenge and win the duel.",
              layout = { rooms = ["hall", "library", "arena"], count = 9 } }
            { title = "The Tourney of Ash", story = "Every autumn the Black Knight holds a tourney. The prize is your life. The entry fee is getting there alive.",
              goal = "Run the fire gauntlet to the Tourney Hall.",
              layout = { rooms = ["gauntlet", "gallery", "field"], count = 9 } }
            { title = "The Squire's Escape", story = "The Black Knight's squire escaped his cells with a map of the keep - and a price on his head. He's waiting past the burning chasm.",
              goal = "Break out of the cells, then turn and fight.",
              layout = { rooms = ["prison", "chasmhall", "arena"], count = 9 } }
            { title = "Siege of the Ember Keep", story = "The village has had enough. Tonight it storms the Ember Keep - through the flooding magma vaults, since the gate is death.",
              goal = "Outlast the rising lava and storm the Knight's hall.",
              layout = { rooms = ["lavarise", "ring", "arena"], count = 9 } }
            { title = "The Cinder Road", story = "The cinder road is the Black Knight's own. He rides it every dawn, and he doesn't like company.",
              goal = "Take the cinder road to the Tourney Hall.",
              layout = { rooms = ["forge", "ring", "field"], count = 9 } }
            { title = "Oathbreaker", story = "The Black Knight once swore to protect these lands. The oath is still in the keep's library - and he wants it burnt.",
              goal = "Save the oath and hold the Knight to it.",
              layout = { rooms = ["library", "prison", "arena"], count = 9 } }
            { title = "Smoke on the Hills", story = "Smoke over the Ember Wilds means the Black Knight's riders are out. Follow the smoke and you'll find the Knight.",
              goal = "Chase the smoke to the Tourney Hall.",
              layout = { rooms = ["gorge", "magma", "field"], count = 9 } }
            { title = "The Last Joust", story = "This is it - the Black Knight has named the day. The whole keep will be watching, and so will every zombie in the Wilds.",
              goal = "Cross the gorge to the last joust.",
              layout = { rooms = ["greathall", "gorge", "field"], count = 9 } }
        ],
        ["4"] = [
            { title = "The Clockwork Vault", story = "Deep under the golden hills the old artificers built a vault, and a machine to guard it. It has started to move.",
              goal = "Break the Clanker before it wakes the rest.",
              layout = { rooms = ["hall", "gallery", "arena"], count = 10 } }
            { title = "Gears of War", story = "The Golden Vault's forges have lit themselves. Something inside is building - and it isn't building for us.",
              goal = "Stop the forges in the engine room.",
              layout = { rooms = ["forge", "cavern", "arena"], count = 10 } }
            { title = "The Artificer's Key", story = "The key to the Golden Vault was lost for a hundred years. It turned up in the tavern yesterday, and the vault has been humming since.",
              goal = "Find the key and defeat the vault's guardian.",
              layout = { rooms = ["library", "forge", "arena"], count = 10 } }
            { title = "Sun-Scorched Road", story = "The Clanker has climbed out of the vault and is marching across the golden hills, and the dead follow the noise.",
              goal = "Follow the sun road to the Clanker's foundry.",
              layout = { rooms = ["highlands", "switchback", "field"], count = 10 } }
            { title = "The Runaway Engine", story = "The vault's great engine broke loose and rolled up into the hills. It's still running - and still angry.",
              goal = "Chase the runaway engine to the Scrap Foundry.",
              layout = { rooms = ["switchback", "magma", "field"], count = 10 } }
            { title = "Gold Fever", story = "Word got out that the vault is open. Half the county went in for the gold. None of them came back out.",
              goal = "Follow the gold-diggers to the engine room.",
              layout = { rooms = ["boulder", "cavern", "arena"], count = 10 } }
            { title = "The Brass Sentinels", story = "Brass sentinels guard every hall of the Golden Vault. They don't stop the dead - they stop you.",
              goal = "Get past the sentinels to the Clanker.",
              layout = { rooms = ["greathall", "library", "arena"], count = 10 } }
            { title = "The Lost Prospectors", story = "Three prospectors staked a claim down in the magma vents. Their mules came home. They didn't.",
              goal = "Find what guards the prospectors' claim.",
              layout = { rooms = ["magma", "cavern", "field"], count = 10 } }
            { title = "Sparks in the Hills", story = "At night the golden hills flash with sparks. Something up there is welding - and it's welding the dead together.",
              goal = "Follow the sparks to the Scrap Foundry.",
              layout = { rooms = ["highlands", "chasmhall", "field"], count = 10 } }
            { title = "The Great Machine", story = "The Clanker was only the key. Below it, the artificers built something far bigger - and it is turning over.",
              goal = "Reach the engine room - stop the Great Machine.",
              layout = { rooms = ["forge", "ring", "arena"], count = 10 } }
        ],
        // (round 40 / 41) Stage 5 - the Infernal Rift: one fixed road, ten rooms to the Pentagram Arena - no layout
        ["5"] = [
            { title = "The Demon Lord", story = "Every boss you beat was a seal. With the last one broken, the Rift has opened under the Golden Vault - and its Lord is climbing out.",
              goal = "Fight through the Rift and slay the Demon Lord." }
            { title = "Close the Rift", story = "The lava is rising through the old dungeons. Something at the bottom of the Rift is calling the dead up to meet it.",
              goal = "Close the Rift in the Pentagram Arena." }
            { title = "The Burning Crown", story = "The four bosses wore crowns of bone, ice, iron and gold. The fifth crown burns - and its wearer wants yours.",
              goal = "Take the burning crown from the Demon Lord." }
        ]
    }
}

// (2026-10-18 - the user: "Map atm has too many rooms per area and level we need to reduce this number down so a round is
// about 10 - 12 minutes without including bosses ... add an admin command so I can dynamiicaly change how many rooms can be
// in a stage + set a max limit")
//   count = stage id -> the pool rooms between the entrance and the boss(es); null: the quest's own (10 / 9 / 9 / 10)
//   gap   = never fewer than this before each boss (JourneyCfg.minGap - shipped 2: the Sunken Crypt's three warlords
//           needed 6 rooms at least, ~13 min; 1 lets it walk 4)
// Was (the quests' own): stage 1 17 rooms ~18.4 min, stage 2 14 ~16.8, stage 3 14 ~18.0, stage 4 16 ~20.6 (the trek, the
// entrance, the vault included; the boss rooms not). Stage 5's road is fixed (no pools): 13 rooms ~15.7 min, as before.
function DungeonCartoon::RoomsDefault()
{
    return {
        on    = true
        count = { ["1"] = 6, ["2"] = 6, ["3"] = 6, ["4"] = 5 }   // (2026-10-24 - the user, counting the interior rooms only - the entrance hall to the vault: "11 / 9 / 9 / 9" - stage 4 has its Treasure Hoard too; were 5 / 5 / 5 / 4)
        gap   = 1
        noForest = true   // (2026-10-24 - the user: "not include any of the forest biomes ... only dungeon areas") the outdoor rooms left out
    }
}
if (!("RoomsCfg" in DungeonCartoon))   // (kept: this file runs every round - an admin's counts stay until the map changes)
    DungeonCartoon.RoomsCfg <- DungeonCartoon.RoomsDefault()
if (!("noForest" in DungeonCartoon.RoomsCfg))
    DungeonCartoon.RoomsCfg.noForest <- true

// A stage's road: { max = its pool slots (the rooms the map has places for - never more), min = the fewest the gap
// allows, fixed = its fixed rooms (entrance, bosses, vault), bosses, mins = the walk at `n` rooms (a function) }.
// null: no such stage.
function DungeonCartoon::RoomsLimits(id, gap = null)
{
    local js = DungeonCartoon.JourneyCfg
    if (!(id in js.stages))
        return null
    local st = js.stages[id], rc = js.rooms
    if (gap == null)
        gap = DungeonCartoon.RoomsCfg.gap
    local seg = {}, cur = 0, max = 0, fixed = 0, bosses = 0, walk = 0.0, poolSecs = 0.0, poolN = 0, inPool = {}
    foreach (s in st.chain)
    {
        local boss = (typeof s == "array") ? DungeonCartoon.PoolHasBoss(s) : ((s in rc) && ("boss" in rc[s]))
        if (boss)
        {
            cur++
            bosses++
            fixed++
        }
        else if (typeof s == "array")
        {
            max++
            seg[cur] <- (cur in seg) ? seg[cur] + 1 : 1
            foreach (r in s)
                if (!(r in inPool) && (r in rc) && ("secs" in rc[r]))
                {
                    inPool[r] <- true
                    poolSecs += rc[r].secs
                    poolN++
                }
        }
        else
        {
            fixed++
            if ((s in rc) && ("secs" in rc[s]))
                walk += rc[s].secs
        }
    }
    local min = 0
    foreach (g, n in seg)
        min += (n < gap) ? n : gap
    walk += ("trek" in st) ? st.trek : 0.0
    local avg = (poolN > 0) ? poolSecs / poolN : 0.0
    return { max = max, min = min, fixed = fixed, bosses = bosses, mins = @(n) (walk + n * avg) / 60.0 }
}

// The pool rooms stage `id` walks this round: the admin's / the default count, clamped to the stage's limits - or null
// (the quest's own: off, not set, or a stage with no pools).
function DungeonCartoon::RoomsCount(id)
{
    local c = DungeonCartoon.RoomsCfg
    if (!c.on || !(id in c.count) || c.count[id] == null)
        return null
    local lim = DungeonCartoon.RoomsLimits(id)
    if (lim == null || lim.max == 0)
        return null
    local n = c.count[id]
    return (n < lim.min) ? lim.min : (n > lim.max) ? lim.max : n
}

// RoomChain with the stage's count: the quest's layout cloned with it (the quest itself - its key rooms, its bosses'
// order, its text - untouched), minGap set to RoomsCfg.gap for the draw. Kept once: this file runs every round.
// (2026-10-24 - the user: "not include any of the forest biomes ... so its only dungeon areas") an outdoor room: the ones
// out under the sky (their music the world map's - the Whispering Glade, the Chapel Ruins, the Ice Ravine, the Glacier
// Wall, the Smoking Gorge, the Golden Highlands, the Golden Terraces)
function DungeonCartoon::RoomIsForest(r)
{
    local rc = DungeonCartoon.JourneyCfg.rooms
    return (r in rc) && ("music" in rc[r]) && rc[r].music == "world" && ("kind" in rc[r])   // (not the safe islets at the ends - no kind)
}

// a quest built round an outdoor room (one of its key kinds only an outdoor room of its stage has)
function DungeonCartoon::QuestIsForest(id, q)
{
    if (q == null || !("layout" in q) || !("rooms" in q.layout))
        return false
    local rc = DungeonCartoon.JourneyCfg.rooms
    foreach (k in q.layout.rooms)
    {
        if (k == "arena" || k == "field")
            continue
        local indoor = false, outdoor = false
        foreach (r, v in rc)
            if (("stage" in v) && v.stage == id && ("kind" in v) && v.kind == k && !("boss" in v) && !("lair" in v))
            {
                if (DungeonCartoon.RoomIsForest(r))
                    outdoor = true
                else
                    indoor = true
            }
        if (outdoor && !indoor)
            return true
    }
    return false
}

// the stage's chain with the outdoor rooms out of its pools (a pool left empty keeps its own)
function DungeonCartoon::RoomsIndoorChain(id)
{
    local out = []
    foreach (s in DungeonCartoon.JourneyCfg.stages[id].chain)
    {
        if (typeof s != "array")
        {
            out.append(s)
            continue
        }
        local keep = []
        foreach (r in s)
            if (!DungeonCartoon.RoomIsForest(r))
                keep.append(r)
        out.append((keep.len() > 0) ? keep : s)
    }
    return out
}

// The quest: none built round an outdoor room while noForest is on (if the stage has others). Kept once: this file runs
// every round.
if (!("QuestPickOwn" in DungeonCartoon))
    DungeonCartoon.QuestPickOwn <- DungeonCartoon.QuestPick
function DungeonCartoon::QuestPick(id)
{
    local d = DungeonCartoon
    local qc = d.QuestCfg
    if (!d.RoomsCfg.noForest || !(id in qc.stages))
        return d.QuestPickOwn(id)
    local all = qc.stages[id]
    local indoor = []
    foreach (q in all)
        if (!d.QuestIsForest(id, q))
            indoor.append(q)
    if (indoor.len() == 0 || indoor.len() == all.len())
        return d.QuestPickOwn(id)
    qc.stages[id] = indoor
    local out = null
    try
    {
        out = d.QuestPickOwn(id)
    }
    catch (e)
    {
        qc.stages[id] = all
        throw e
    }
    qc.stages[id] = all
    return out
}

// RoomChain with the stage's count: the quest's layout cloned with it (the quest itself - its key rooms, its bosses'
// order, its text - untouched), minGap set to RoomsCfg.gap for the draw; and (noForest) the outdoor rooms out of its pools
// for the draw. Kept once: this file runs every round.
if (!("RoomChainOwn" in DungeonCartoon))
    DungeonCartoon.RoomChainOwn <- DungeonCartoon.RoomChain
function DungeonCartoon::RoomChain(id, quest = null)
{
    local d = DungeonCartoon
    local n = d.RoomsCount(id)
    local indoor = d.RoomsCfg.noForest && (id in d.JourneyCfg.stages)
    if (n == null && !indoor)
        return d.RoomChainOwn(id, quest)
    local q = quest
    if (n != null)
    {
        q = (quest != null) ? clone quest : {}
        q.layout <- ("layout" in q) ? clone q.layout : {}
        q.layout.count <- n
    }
    local st = indoor ? d.JourneyCfg.stages[id] : null
    local chain = (st != null) ? st.chain : null
    local gap = d.JourneyCfg.minGap
    if (n != null)
        d.JourneyCfg.minGap = d.RoomsCfg.gap
    if (st != null)
        st.chain = d.RoomsIndoorChain(id)
    local out = null
    try
    {
        out = d.RoomChainOwn(id, q)
    }
    catch (e)
    {
        d.JourneyCfg.minGap = gap
        if (st != null)
            st.chain = chain
        throw e
    }
    d.JourneyCfg.minGap = gap
    if (st != null)
        st.chain = chain
    return out
}

// (2026-10-25 - the user: "During marathon mode place zombies in the spawn so they also can pickup characters when a stage
// ends ... zombies just stay AFK at the previous dungeon so we tp them to spawn during the little break") the break sends
// them to the Tavern at its start (MarathonStageWon) - every 2 s of it now too, any zombie still out of it (a late
// respawn, one moved back, one the start missed): to their spawn, where the class booth is. Kept once (this file - every round).
if (!("MarathonZombieAt" in DungeonCartoon))
    DungeonCartoon.MarathonZombieAt <- 0.0
function DungeonCartoon::MarathonZombiesHome(now)
{
    local d = DungeonCartoon
    if (now < d.MarathonZombieAt)
        return 0
    d.MarathonZombieAt = now + 2.0
    // (2026-10-30 - the user: never sent, 32 s into a break. Logic right offline, end to end - and the one silent way out was no
    // terrorist spawn to find on the server, which stopped the map's own send too: the humans' spawn - the same room - then)
    local spawns = [], ts = 0, cts = 0
    for (local e = null; e = Entities.FindByClassname(e, "info_player_terrorist"); )
    {
        spawns.append(e)
        ts++
    }
    if (ts == 0)
        for (local e = null; e = Entities.FindByClassname(e, "info_player_counterterrorist"); )
        {
            spawns.append(e)
            cts++
        }
    if (spawns.len() == 0)
    {
        printl("[DC] marathon break: no spawn points found - the zombies stay where they are")
        return 0
    }
    local n = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_ZOMBIE_TEAM || d.InTavernFast(p))
            continue
        local o = p.GetOrigin(), near = false
        foreach (s in spawns)
            if ((s.GetOrigin() - o).Length() < 400.0)
                near = true
        if (near)
            continue
        d.StageSendTo(p, spawns, n++)
        d.CenterMsg(p, "Marathon break - back to the Tavern: pick a new class at the booth", 3.0)
    }
    if (n > 0 || ts == 0)
    {
        // (to everyone's console too: what the break found, on a server a test can't see)
        local line = "[DC] marathon break: " + ts + " T spawns, " + cts + " CT spawns, " + n + " zombies sent to the Tavern"
        printl(line)
        ClientPrint(null, 2, line + "\n")
    }
    return n
}
if (!("MarathonBreakThinkOwn" in DungeonCartoon))
    DungeonCartoon.MarathonBreakThinkOwn <- DungeonCartoon.MarathonBreakThink
function DungeonCartoon::MarathonBreakThink(now)
{
    local run = DungeonCartoon.MarathonRun
    // (2026-10-30 - the user: "a zombie should not be teleported to spawn if its the last marathon stage 5 ending") a break is
    // always before a next stage - the last one's end is the run's: never here
    if (run != null && run.breakUntil >= 0.0 && now < run.breakUntil && !run.over && run.leg + 1 < DungeonCartoon.MarathonCfg.legs.len())
        DungeonCartoon.MarathonZombiesHome(now)
    return DungeonCartoon.MarathonBreakThinkOwn(now)
}

// (2026-10-30 - the user: "set max_health so the extra 25 health is possible to reach with all characters") the meal's +25, on
// their max too (MealBonus). Kept once: this file runs every round.
if (!("JourneySendHumansOwn" in DungeonCartoon))
    DungeonCartoon.JourneySendHumansOwn <- DungeonCartoon.JourneySendHumans
function DungeonCartoon::JourneySendHumans(now)
{
    local d = DungeonCartoon
    d.JourneySendHumansOwn(now)
    local fed = d.Journey.fed
    if (fed.len() == 0)
        return
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || !(p.entindex() in fed))
            continue
        local r = d.RecordOf(p)
        if (r == null || (r.userid in d.MealUp))
            continue
        d.MealUp[r.userid] <- true
        p.SetMaxHealth(d.MaxHealthOf(r))
    }
}

// (2026-10-30 - the user: "humans in marathon mode not going through the door was still AFK teleported to the marathon camp and I
// actually want humans who did not make it out of the dungeon ... they die and become zombies instead") a stage of a run ends as
// a stage does: whoever isn't out (NukeSafe) dies, like the zombies' end - nothing they carry saves them (NukeHuman, NukeDamage)
// - and comes back a zombie, in the Tavern (the break). Before MarathonStageWon: it sends the living to the camp, and only
// survivors count. The last stage's end has its own: StageNuke.
if (!("NukeHuman" in DungeonCartoon))
    DungeonCartoon.NukeHuman <- null
function DungeonCartoon::NukeDamage(dt)
{
    if (!DungeonCartoon.Nuking)
        return false
    local victim = ("const_entity" in dt) ? dt.const_entity : null
    return victim != null && victim.IsValid() && victim.IsPlayer()
        && (victim.GetTeam() == DC_ZOMBIE_TEAM || victim == DungeonCartoon.NukeHuman)
}

function DungeonCartoon::MarathonLeftBehind()
{
    local d = DungeonCartoon
    local run = d.MarathonRun
    if (run != null && run.leg + 1 >= d.MarathonCfg.legs.len())
        return 0
    local safe = Entities.FindByName(null, "dc_stage_safe_" + d.StageId())
    local r = d.StageCfg.safeRadius
    local list = []
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM && !d.NukeSafe(p, safe, r))
            list.append(p)
    foreach (p in list)
    {
        d.CenterMsg(p, "You didn't make it out - the dungeon took you", 3.0)
        d.NukeHuman = p
        d.NukeKill(p)
        if (p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
        {
            p.SetHealth(1)
            d.NukeKill(p)
        }
        d.NukeHuman = null
    }
    if (list.len() > 0)
        d.Print(null, DC_PRINT_CHAT, "\x07FF6666" + list.len() + " human" + ((list.len() == 1) ? "" : "s") + " didn't make it out of the dungeon.")
    return list.len()
}

// Kept once: this file runs every round.
if (!("MarathonStageWonLeftOwn" in DungeonCartoon))
    DungeonCartoon.MarathonStageWonLeftOwn <- DungeonCartoon.MarathonStageWon
function DungeonCartoon::MarathonStageWon(now)
{
    DungeonCartoon.MarathonLeftBehind()
    return DungeonCartoon.MarathonStageWonLeftOwn(now)
}

// (the first one out: a warning - the map's line says the survivors rest at the camp; getting there alive means getting out)
if (!("MarathonStageReachedWarnOwn" in DungeonCartoon))
    DungeonCartoon.MarathonStageReachedWarnOwn <- DungeonCartoon.MarathonStageReached
function DungeonCartoon::MarathonStageReached()
{
    local d = DungeonCartoon
    local r = d.MarathonStageReachedWarnOwn()
    if (r)
        d.Print(null, DC_PRINT_CHAT, "\x07FF6666Get out! \x07FFFFFFAnyone still in the dungeon in " + d.JourneyCfg.winDelay.tointeger() + "s dies.")
    return r
}
