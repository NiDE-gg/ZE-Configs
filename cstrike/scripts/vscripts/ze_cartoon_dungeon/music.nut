// =============================================================================
// Music.nut - the map's music and the sound of the dungeon around you.
// Included by MapManager.nut.
//
//   - Between bosses: a dark, quiet background track ("bed"), with wind and
//     water drips under it ("air").
//   - A boss rises: its own track takes over (it starts with its cutscene) -
//     alone: the background AND the air stop until it's over.
//   - The last boss falls: a victory sting, then the background comes back.
//   - Now and then, somewhere near each player: a creak, a drip, chains, a far
//     off growl, a bell, a gust of wind (MusicCfg.effects).
//
// It's played to each player on their own (so it can be switched off for one
// player: !dc music - remembered with their settings), as music: the game's own
// music volume slider turns it up / down. Everyone: !dc music on|off.
//
// The tracks are CC0 (public domain) - who made them: sound/dungeon_cartoon/CREDITS.txt.
// They're 44100 Hz MP3s. An MP3 can't loop by itself (only a WAV can carry a
// loop marker), so each player's track is started again the moment it ends -
// MusicCfg.lengths (the build prints them; cross-faded ends, so it's seamless).
// To try a different track for a boss: MusicCfg.bosses (the file names in
// sound/dungeon_cartoon/music/).
//
// A stage can have its own music (MusicCfg.stages): its tracks play instead of
// the dungeon's while that stage is played - e.g. Stage 1 (the Sky Isles) has
// an adventure theme over wind and birds, its own Black Knight battle, and an
// upbeat "after" track once its boss falls (the run to the escape).
// =============================================================================

DungeonCartoon.MusicCfg <- {
    enabled    = true
    folder     = "dungeon_cartoon/music/"
    bed        = "bed"          // between bosses...
    bedVolume  = 0.45
    air        = "air"          // ...and the wind and drips (not under a boss's music)
    airVolume  = 0.35
    airInBoss  = false          // true: the air keeps going under a boss's music too
    bosses     = { unarmed = "boss_colossus", onehand = "boss_headsman", dual = "boss_warlord",
                   frost = "boss_frost", knight = "boss_knight", clanker = "boss_clanker",
                   // (round 42 - the user: "just use some heavy music and strong boss music": four CC0 tracks from
                   //  OpenGameArt, a playlist - his fight is long: nene's Boss Battle #9 [Metal] and #6 Metal
                   //  [Alternate], HydroGene's JRPG Epic Rock Battle Theme #1, Juhani Junkala's Epic Boss Battle)
                   demon = ["boss_demon_3", "boss_demon_1", "boss_demon_4", "boss_demon_2"],
                   broodmother = "boss_brood",
                   // (round 47: the other secret bosses - CC0, OpenGameArt - music_secret/build_secret.py; music_credits.txt)
                   drowned_lich = "boss_lich", frost_witch = "boss_witch", ember_wyrm = "boss_wyrm", mimic_king = "boss_mimic", hollow_knight = "boss_hollow",
                   snowbeast = "boss_snowbeast",
                   // (2026-12-10) the Clockwork Duet - two robots at once (bosses4.nut): Cogwork Dancers (Silksong OST - used with the user's permission); when one falls, the
                   // other rages to nene's Boss Battle #8 [Retro] (duet_rage: no boss of that name - the track's precache) - CC0, music_build_duet.py
                   duet_tock = "boss_duet_waltz", duet_tick = "boss_duet_waltz", duet_p2 = "boss_duet_waltz_2", duet_p3 = "boss_duet_waltz_3",
                   // (2026-12-21 - the user: "use only the new waltz song" - faster at each phase, sad when one dies: music_build_waltz.py
                   // WALTZ_TIER 2 / 3 / L; duet_p2 / duet_p3 / duet_rage: no bosses of those names - the tracks' precache; bosses4 DuetMusicPhase)
                   duet_rage = "boss_duet_lament",
                   orc_warchief = "boss_warchief" }   // (2026-12-22: the Orc Warchief - "The Final Battle" by skrjablin, CC0 - music_build_warchief.py)   // (2026-12-21: the Clockwork Waltz - made for it, music_build_waltz.py)   // (b1: cynicmusic's Battle Theme B - music_build_b1.py)   // (round 46: the secret boss - MintoDog's Heavy Boss Battle 1, CC0 - music_brood/build_brood.py)
    bossVolume = 0.6
    // (2026-12-21 - the user: "Cogwork Dancers" "might be out of place ... keep it in where it's like rare") a boss's other track, now and then
    // (2026-12-21 later - the user: only the new waltz: Cogwork Dancers is gone - no rare tracks now)
    rare       = {}
    victory    = "victory"      // (a sting, played once)
    victoryVolume = 0.9
    backAfter  = 5.0            // the background comes back this long after the last boss falls
    channel    = 6              // CHAN_STATIC (never cut off by another sound)
    // (2026-12-21 - the user: Nightshade's player hears her song and the map's music at once - "two different songs")
    // while a class's own music plays (MusicDuckFor - Nightshade's song), the map's music drops to this, for that player only
    duck       = 0.3
    // a stage's own music: stage id -> { the dungeon's track name = the stage's track, ...,
    //   after = played once its boss falls (instead of "bed"), effects = its own sounds around you ([] = none) }
    stages = {}   // (the adventure stages' - MapData.nut: stage id -> { after = ..., zones = { world = { bed = ..., air = ... }, <dungeon> = {...} } })
    volumes    = { isles_bed = 0.55, isles_air = 0.2, isles_escape = 0.5, isles_knight = 0.6,
                   world_spring = 0.55, world_summer = 0.5, world_fall = 0.55, world_winter = 0.55,
                   dungeon_crypt = 0.6, dungeon_frost = 0.55, dungeon_ember = 0.55, dungeon_vault = 0.55,
                   air_meadow = 0.2, air_wind = 0.25, tavern = 0.5, tavern_2 = 0.5, tavern_3 = 0.5, tavern_4 = 0.5, tavern_5 = 0.5 } // (tracks not in here: bedVolume / airVolume / bossVolume -
                                                         //  or by their name: world_* 0.55, dungeon_* 0.55)
    prefixVolumes = { world_ = 0.55, dungeon_ = 0.55 }
    // the Tavern (the lobby - Journey.nut sets the zone): its own music, whatever the stage; no air (nothing drips in a tavern)
    // (round 47 - the user: "the same tavern music quickly gets annoying - more variations, new songs") a shuffled
    // playlist: four more CC0 tracks (claude_tools/music_build_tavern.py - music_credits_tavern.txt)
    tavern     = { bed = ["tavern", "tavern_2", "tavern_3", "tavern_4", "tavern_5"], air = null }
    lengths    = { world_summer = 53.278, world_fall = 163.97, world_winter = 163.97, world_spring = 163.97, dungeon_crypt = 112.87, dungeon_frost = 74.06,
                   dungeon_ember = 138.738, dungeon_vault = 43.083, air_wind = 38.48, air_meadow = 38.706,
                   isles_bed = 163.97, isles_air = 38.706, isles_knight = 104.97, isles_escape = 61.835, bed = 143.97, air = 87.97, boss_colossus = 77.822, boss_headsman = 103.026, boss_warlord = 120.4, boss_frost = 113.97, boss_knight = 108.235, boss_clanker = 21.735, boss_demon_1 = 42.478, boss_demon_2 = 50.973, boss_demon_3 = 115.293, boss_demon_4 = 123.429, boss_brood = 108.0, boss_lich = 113.215, boss_witch = 108.0, boss_wyrm = 106.21, boss_mimic = 171.494, boss_hollow = 92.69,
                   // (the playlists' tracks - claude_tools/music_build_r5.py: faded in and out, one after another; world_fall rebuilt there)
                   world_fall = 161.07, world_spring_2 = 113.93, world_spring_3 = 87.447, world_spring_4 = 79.088, world_winter_2 = 111.4, world_winter_3 = 161.77,
                   world_winter_4 = 73.695, world_fall_2 = 62.383, world_fall_3 = 93.032, world_fall_4 = 81.968, world_summer_2 = 80.72, world_summer_3 = 164.274,
                   world_summer_4 = 67.47, dungeon_crypt_2 = 80.254, dungeon_crypt_3 = 109.661, dungeon_crypt_4 = 94.484, dungeon_frost_2 = 177.27,
                   dungeon_frost_3 = 119.97, dungeon_ember_2 = 80.252, dungeon_ember_3 = 87.79, dungeon_vault_2 = 132.719, dungeon_vault_3 = 68.539, tavern = 98.373,
                   tavern_2 = 61.452, tavern_3 = 98.405, tavern_4 = 115.724, tavern_5 = 130.0,   // (round 47: the Tavern's playlist)
                   // (round 28 - more for every stage: claude_tools/music_build_r28.py)
                   world_spring_5 = 149.067, world_spring_6 = 82.364, world_spring_7 = 67.939, world_spring_8 = 73.803, world_spring_9 = 140.2, world_winter_5 = 133.7, world_winter_6 = 82.499, world_winter_7 = 69.828, world_winter_8 = 130.3, world_fall_5 = 145.134, world_fall_6 = 79.118, world_fall_7 = 132.9, world_fall_8 = 79.615, world_summer_5 = 114.333, world_summer_6 = 108.412, world_summer_7 = 149.86, world_summer_8 = 102.855, dungeon_crypt_5 = 61.67, dungeon_crypt_6 = 78.188, dungeon_crypt_7 = 73.079, dungeon_crypt_8 = 149.8, dungeon_frost_4 = 146.7, dungeon_frost_5 = 112.059, dungeon_frost_6 = 67.93, dungeon_frost_7 = 140.2, dungeon_ember_4 = 123.0, dungeon_ember_5 = 72.335, dungeon_ember_6 = 84.9, dungeon_ember_7 = 60.994, dungeon_vault_4 = 66.976, dungeon_vault_5 = 72.0, dungeon_vault_6 = 107.811, dungeon_vault_7 = 64.668,
                   // (b1 - music variety: claude_tools/music_build_b1.py)
                   dungeon_crypt_9 = 120.041, dungeon_crypt_10 = 146.8, dungeon_crypt_11 = 110.102, dungeon_frost_8 = 137.6, dungeon_frost_9 = 148.4, dungeon_frost_10 = 146.648, dungeon_ember_8 = 84.0, dungeon_ember_9 = 61.594, dungeon_ember_10 = 87.394, dungeon_vault_8 = 134.1, dungeon_vault_9 = 135.5, dungeon_vault_10 = 99.565, dungeon_rift = 149.2, dungeon_rift_2 = 66.791, dungeon_rift_3 = 143.5, dungeon_rift_4 = 109.714, dungeon_rift_5 = 149.1, boss_snowbeast = 64.827, boss_duet_waltz = 77.143, boss_duet_waltz_2 = 70.435, boss_duet_waltz_3 = 56.471, boss_duet_lament = 54.0, boss_warchief = 110.309 } // seconds - when to start each again (the tracks' ends are crossfaded into their starts: claude_tools/loop_fix.py)
    check      = 0.5            // everyone's music is checked this often (someone joining gets it)
    effects = {
        every  = [9.0, 22.0]    // one every this many seconds (random), for each player
        near   = [450.0, 1100.0] // this far away from them, in a random direction
        level  = 75             // (how far it carries - quiet, far off)
        volume = 0.6
        // (round 45 - the user: a bell / chime outdoors, "super fast repetitive": no bell; and none of these out in the forest)
        sounds = [DC_Sfx("amb_creak", 3), DC_Sfx("amb_drip", 3), DC_Sfx("amb_growl", 3),
                  DC_Sfx("amb_chains", 2), DC_Sfx("amb_gust", 2)]
    }
}

DC_Keep("MusicPlaying", {}) // entindex -> { p, music = the track playing to them (or null), air = the air playing? }
DC_Keep("MusicDucked", {})  // entindex -> { p, until }: their map music is down (MusicCfg.duck) until then - MusicDuckFor
DC_Keep("MusicOff", {})     // entindex -> true: they switched it off (!dc music)
DC_EveryRound(function() {
    DungeonCartoon.MusicWant   <- "bed" // what's playing for everyone - a track name, or null (quiet)
    DungeonCartoon.MusicZoneNow <- null // the part of the stage the humans are in (MusicZone)
    DungeonCartoon.MusicBackAt <- 0.0
    DungeonCartoon.MusicAt     <- 0.0
    DungeonCartoon.MusicFxAt   <- {}    // entindex -> when their next effect plays
    DungeonCartoon.AmbAt       <- {}    // entindex -> when their room's next sound plays (round 45 - AmbienceCfg)
    DungeonCartoon.MusicListPos <- {}   // a playlist (its first track) -> where it is in its order
    DungeonCartoon.MusicListOrd <- {}   // a playlist (its first track) -> its tracks' order, shuffled (round 28)
    DungeonCartoon.MusicRestartAt <- Time() + 2.0   // (round 42: everyone's track once more, 2s in - see MusicUpdate)
    // (a round restart: everyone's music starts over - so nobody's is stuck on a boss track)
    local all = []
    foreach (idx, st in DungeonCartoon.MusicPlaying)
        all.append(idx) // (MusicSilence removes them - not while going through the table)
    foreach (idx in all)
        DungeonCartoon.MusicSilence(idx)
})

// The track a playlist is on now. (round 28 - the user: "I keep getting the same and the same": each list plays in a
// shuffled order - a new one every round, and again whenever it's been through them all - never the same track twice
// in a row.)
function DungeonCartoon::MusicListNow(list)
{
    local k = list[0]
    if (!(k in DungeonCartoon.MusicListPos))
        DungeonCartoon.MusicListPos[k] <- 0
    local o = DungeonCartoon.MusicListOrder(list, null)
    return list[o[DungeonCartoon.MusicListPos[k] % o.len()]]
}

// The list's shuffled order (made when there's none, or anew - `notFirst` (a track) not first: no repeat at the seam)
function DungeonCartoon::MusicListOrder(list, notFirst)
{
    local k = list[0]
    local ord = DungeonCartoon.MusicListOrd
    if ((k in ord) && ord[k].len() == list.len() && notFirst == null)
        return ord[k]
    local o = []
    foreach (i, _ in list)
        o.append(i)
    for (local i = o.len() - 1; i > 0; i--)
    {
        local j = RandomInt(0, i)
        local tmp = o[i]
        o[i] = o[j]
        o[j] = tmp
    }
    if (notFirst != null && o.len() > 1 && list[o[0]] == notFirst)
    {
        local tmp = o[0]
        o[0] = o[o.len() - 1]
        o[o.len() - 1] = tmp
    }
    ord[k] <- o
    return o
}

function DungeonCartoon::MusicPath(name)
{
    return "#" + DungeonCartoon.MusicCfg.folder + name + ".mp3" // (# = music: the music volume slider, no room echo)
}

// The stage being played's music (MusicCfg.stages), or null.
function DungeonCartoon::MusicStage()
{
    local mc = DungeonCartoon.MusicCfg
    local id = ("StageId" in DungeonCartoon) ? DungeonCartoon.StageId() : null
    return (id != null && (id in mc.stages)) ? mc.stages[id] : null
}

// The track that really plays for `name` ("bed", "boss_knight"...) - the zone the humans are in first
// (MusicZone: a room, the world map), then this stage's own, then the dungeon's.
function DungeonCartoon::MusicResolve(name)
{
    if (name == null)
        return null
    local out = DungeonCartoon.MusicResolveMap(name)
    return ("FFMusic" in DungeonCartoon) ? DungeonCartoon.FFMusic(name, out) : out   // (round 41: Final Fantasy mode's - unlockclasses.nut)
}

function DungeonCartoon::MusicResolveMap(name)
{
    local st = DungeonCartoon.MusicStage()
    local z = DungeonCartoon.MusicZoneNow
    if (z == "tavern" && (name in DungeonCartoon.MusicCfg.tavern))
        return DungeonCartoon.MusicCfg.tavern[name]
    if (st != null && z != null && ("zones" in st) && (z in st.zones) && (name in st.zones[z]))
        return st.zones[z][name]
    return (st != null && (name in st)) ? st[name] : name
}

// The humans have reached another part of the stage: its music and air (MusicCfg.stages[id].zones[name]).
function DungeonCartoon::MusicZone(name)
{
    if (DungeonCartoon.MusicZoneNow == name)
        return
    DungeonCartoon.MusicZoneNow = name
    DungeonCartoon.MusicSyncAll()
}

// (round 43e - the user: the music sometimes played twice in the Tavern / DEV Mode) a track is started again when the
// script's clock says it ended (MusicLoops) - the player's own sound can run behind that clock (a hitch, a slow start
// of the MP3), and on CHAN_STATIC a second copy plays on top of the first instead of replacing it. So every start stops
// that track first: one copy at a time, whatever the clocks say.
function DungeonCartoon::MusicEmit(p, name, volume, stop = false)
{
    local path = DungeonCartoon.MusicPath(name)
    local t = { sound_name = path, channel = DungeonCartoon.MusicCfg.channel, entity = p, filter_type = 4 } // (only them)
    if (stop)
        t.flags <- 4 // SND_STOP
    else
    {
        EmitSoundEx({ sound_name = path, channel = t.channel, entity = p, filter_type = 4, flags = 4 })   // (any copy still playing)
        PrecacheSound(path)
        t.volume      <- volume * DungeonCartoon.MusicDuckOf(p)
        t.sound_level <- 0 // heard at the same volume wherever they are
        t.pitch       <- 100
    }
    EmitSoundEx(t)
}

// Is `name` ("boss_knight"...) a boss's track?
function DungeonCartoon::MusicIsBoss(name)
{
    if (name == null)
        return false
    foreach (k, v in DungeonCartoon.MusicCfg.bosses)
        if (v == name)
            return true
    return false
}

// Everything playing to player `idx` stopped (and forgotten).
function DungeonCartoon::MusicSilence(idx)
{
    if (!(idx in DungeonCartoon.MusicPlaying))
        return
    local st = DungeonCartoon.MusicPlaying[idx]
    delete DungeonCartoon.MusicPlaying[idx]
    if (st.p == null || !st.p.IsValid())
        return
    if (st.music != null)
        DungeonCartoon.MusicEmit(st.p, st.music, 0.0, true)
    if (st.air)
        DungeonCartoon.MusicEmit(st.p, st.airName, 0.0, true)
}

function DungeonCartoon::MusicVolumeOf(name)
{
    local mc = DungeonCartoon.MusicCfg
    if (name in mc.volumes) return mc.volumes[name]
    foreach (pre, v in mc.prefixVolumes)
        if (name.find(pre) == 0) return v
    if (name == mc.bed) return mc.bedVolume
    if (name == mc.air) return mc.airVolume
    return mc.bossVolume
}

// Player p hears what everyone should hear now (or nothing, if they switched it off).
function DungeonCartoon::MusicSync(p)
{
    local mc  = DungeonCartoon.MusicCfg
    local idx = DungeonCartoon.IdxOf(p)   // (round 49: IdxOf)
    local on  = mc.enabled && !(idx in DungeonCartoon.MusicOff)
    local wantL = on ? DungeonCartoon.MusicResolve(DungeonCartoon.MusicWant) : null
    local air  = DungeonCartoon.MusicResolve(mc.air)
    local airOn = on && air != null && (mc.airInBoss || !DungeonCartoon.MusicIsBoss(DungeonCartoon.MusicWant)) // (a boss's music plays on its own)
    local st = (idx in DungeonCartoon.MusicPlaying) ? DungeonCartoon.MusicPlaying[idx] : null
    if (st != null && st.p != p) // (someone new in that slot)
    {
        DungeonCartoon.MusicSilence(idx)
        st = null
    }
    if (st == null)
    {
        if (!on)
            return
        st = { p = p, music = null, list = null, air = false, airName = (air != null) ? air : mc.air, musicAt = 0.0, airAt = 0.0 }
        DungeonCartoon.MusicPlaying[idx] <- st
    }
    // a playlist (several tracks for one part of the stage): the one playing goes on; coming into it, the one the
    // others are on now (MusicListNow) - so everyone hears the same, and no one track loops the whole stage
    local want = wantL
    if (typeof wantL == "array")
        want = (st.list != null && st.list[0] == wantL[0] && wantL.find(st.music) != null) ? st.music : DungeonCartoon.MusicListNow(wantL)
    st.list = (typeof wantL == "array") ? wantL : null
    if (st.music != want)
    {
        if (st.music != null)
            DungeonCartoon.MusicEmit(p, st.music, 0.0, true)
        if (want != null)
            DungeonCartoon.MusicEmit(p, want, DungeonCartoon.MusicVolumeOf(want))
        st.music   = want
        st.musicAt = Time()
    }
    if (st.air && st.airName != air) // (another stage's air)
    {
        DungeonCartoon.MusicEmit(p, st.airName, 0.0, true)
        st.air = false
    }
    if (st.air != airOn)
    {
        if (airOn)
            st.airName = air
        DungeonCartoon.MusicEmit(p, st.airName, DungeonCartoon.MusicVolumeOf(st.airName), !airOn)
        st.air   = airOn
        st.airAt = Time()
    }
}

// The tracks that have come to their end start again (checked every frame,
// so there's no gap between the end and the start).
// (2026-12-21) The map's music for `p` turned down (MusicCfg.duck) for `secs` more from now - called again and again while
// their own music plays (Nightshade's song); it comes back up by itself (MusicDuckEnd, from MusicLoops) once the calls stop.
function DungeonCartoon::MusicDuckFor(p, secs)
{
    local idx = DungeonCartoon.IdxOf(p)
    local d = (idx in DungeonCartoon.MusicDucked) ? DungeonCartoon.MusicDucked[idx] : null
    if (d != null && d.p == p)
    {
        d.until = Time() + secs
        return
    }
    DungeonCartoon.MusicDucked[idx] <- { p = p, until = Time() + secs }
    DungeonCartoon.MusicVolumeNow(p, DungeonCartoon.MusicCfg.duck)
}

// How far `p`'s map music is turned down now (1: not at all).
function DungeonCartoon::MusicDuckOf(p)
{
    if (DungeonCartoon.MusicDucked.len() == 0)
        return 1.0
    local idx = DungeonCartoon.IdxOf(p)
    if (!(idx in DungeonCartoon.MusicDucked))
        return 1.0
    local d = DungeonCartoon.MusicDucked[idx]
    return (d.p == p && Time() < d.until) ? DungeonCartoon.MusicCfg.duck : 1.0
}

// The tracks playing to `p` set to `mult` x their own volumes, where they are (SND_CHANGE_VOL - not restarted).
function DungeonCartoon::MusicVolumeNow(p, mult)
{
    local idx = DungeonCartoon.IdxOf(p)
    if (!(idx in DungeonCartoon.MusicPlaying) || p == null || !p.IsValid())
        return
    local st = DungeonCartoon.MusicPlaying[idx]
    if (st.p != p)
        return
    local ch = DungeonCartoon.MusicCfg.channel
    foreach (name in [st.music, st.air ? st.airName : null])
        if (name != null)
            EmitSoundEx({ sound_name = DungeonCartoon.MusicPath(name), channel = ch, entity = p, filter_type = 4, flags = 1,
                          volume = DungeonCartoon.MusicVolumeOf(name) * mult, sound_level = 0, pitch = 100 })
}

// The turned-down music whose time is up comes back up (every frame, from MusicLoops - nothing to do when none is down).
function DungeonCartoon::MusicDuckEnd(now)
{
    if (DungeonCartoon.MusicDucked.len() == 0)
        return
    local done = []
    foreach (idx, d in DungeonCartoon.MusicDucked)
        if (now >= d.until || d.p == null || !d.p.IsValid())
            done.append(idx)
    foreach (idx in done)
    {
        local d = DungeonCartoon.MusicDucked[idx]
        delete DungeonCartoon.MusicDucked[idx]
        if (d.p != null && d.p.IsValid())
            DungeonCartoon.MusicVolumeNow(d.p, 1.0)
    }
}

function DungeonCartoon::MusicLoops(now)
{
    DungeonCartoon.MusicDuckEnd(now)
    local mc = DungeonCartoon.MusicCfg
    foreach (idx, st in DungeonCartoon.MusicPlaying)
    {
        if (st.p == null || !st.p.IsValid())
            continue
        if (st.music != null && (st.music in mc.lengths) && now >= st.musicAt + mc.lengths[st.music])
        {
            if (st.list != null && st.list.len() > 1)
            {
                // its playlist: on to the next track in its shuffled order (and the list's place moves on for whoever
                // comes in now); through them all: shuffled again
                local k = st.list[0]
                local o = DungeonCartoon.MusicListOrder(st.list, null)
                local pos = (k in DungeonCartoon.MusicListPos) ? DungeonCartoon.MusicListPos[k] : 0
                local here = o.find(st.list.find(st.music))
                if (here != null)
                    pos = here
                pos++
                if (pos >= o.len())
                {
                    o = DungeonCartoon.MusicListOrder(st.list, st.music)
                    pos = 0
                }
                local next = st.list[o[pos]]
                DungeonCartoon.MusicEmit(st.p, st.music, 0.0, true)
                st.music = next
                DungeonCartoon.MusicListPos[k] <- pos
            }
            DungeonCartoon.MusicEmit(st.p, st.music, DungeonCartoon.MusicVolumeOf(st.music))
            st.musicAt = now
        }
        if (st.air && (st.airName in mc.lengths) && now >= st.airAt + mc.lengths[st.airName])
        {
            DungeonCartoon.MusicEmit(st.p, st.airName, DungeonCartoon.MusicVolumeOf(st.airName))
            st.airAt = now
        }
    }
}

// Everyone, now.
function DungeonCartoon::MusicSyncAll()
{
    // (round 49) the players from this frame's snapshot (every one there - Snap.all)
    if (DungeonCartoon.SnapFresh())
    {
        foreach (p in DungeonCartoon.Snap.all)
            if (!DungeonCartoon.IsBot(p))
                DungeonCartoon.MusicSync(p)
        return
    }
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && !DungeonCartoon.IsBot(p))
            DungeonCartoon.MusicSync(p)
}

// From the shared per-player think: newcomers get the music, the background
// comes back after a boss, and the dungeon makes its noises.
function DungeonCartoon::MusicUpdate(now)
{
    DungeonCartoon.MusicLoops(now)
    // (round 42 - the user: no music in the Tavern at a Marathon's start - a round restart (the Marathon's button) stops
    // every sound on the players' side just after it began: the scripts thought it played on. 2s into a round: started
    // again for everyone)
    if (("MusicRestartAt" in DungeonCartoon) && DungeonCartoon.MusicRestartAt > 0.0 && now >= DungeonCartoon.MusicRestartAt)
    {
        DungeonCartoon.MusicRestartAt = 0.0
        local all = []
        foreach (idx, st in DungeonCartoon.MusicPlaying)
            all.append(idx)
        foreach (idx in all)
            DungeonCartoon.MusicSilence(idx)
        DungeonCartoon.MusicAt = 0.0
    }
    if (now < DungeonCartoon.MusicAt)
        return
    local mc = DungeonCartoon.MusicCfg
    DungeonCartoon.MusicAt = now + mc.check
    if (DungeonCartoon.MusicBackAt > 0.0 && now >= DungeonCartoon.MusicBackAt)
    {
        DungeonCartoon.MusicBackAt = 0.0
        local st = DungeonCartoon.MusicStage()
        // (a stage's run to the escape - but an adventure goes on through its rooms: back to their own music)
        DungeonCartoon.MusicWant   = (st != null && ("after" in st) && !("zones" in st)) ? "after" : mc.bed
    }
    DungeonCartoon.MusicSyncAll()
    // (round 45 - item 2; the third session's review: fog for everyone - music on or off, the Tavern too)
    // (round 49) the players from this frame's snapshot (every one there - Snap.all), their slots from its map
    if (DungeonCartoon.SnapFresh())
    {
        foreach (p in DungeonCartoon.Snap.all)
            if (!DungeonCartoon.IsBot(p))
                DungeonCartoon.AmbienceFog(p, DungeonCartoon.IdxOf(p))
    }
    else for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && !DungeonCartoon.IsBot(p))
            DungeonCartoon.AmbienceFog(p, p.entindex())
    if (mc.enabled && !DungeonCartoon.CutsceneOn)
    {
        DungeonCartoon.MusicEffects(now)
        if (DungeonCartoon.MusicZoneNow != "tavern" && !(("ModeMusicCfg" in DungeonCartoon) && DungeonCartoon.ModeMusicCfg() != null))
            DungeonCartoon.Ambience(now)   // (round 45: their room's own sounds)
    }
}

// Now and then, somewhere near each player: a sound of the dungeon (only they hear it).
function DungeonCartoon::MusicEffects(now)
{
    if (DungeonCartoon.MusicZoneNow == "tavern")
        return   // (nothing drips or growls in the Tavern - the warmup, the lobby)
    if (("ModeMusicCfg" in DungeonCartoon) && DungeonCartoon.ModeMusicCfg() != null)
        return   // (round 42 - the user: no environment sounds in the Final Fantasy mode - round 47: nor the LOTR one)
    local fx = DungeonCartoon.MusicCfg.effects
    local st = DungeonCartoon.MusicStage()
    local sounds = (st != null && ("effects" in st)) ? st.effects : fx.sounds // (a stage's own - outdoors: no dungeon drips)
    if (sounds.len() == 0)
        return
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || DungeonCartoon.IsBot(p) || (p.entindex() in DungeonCartoon.MusicOff))
            continue
        local idx = p.entindex()
        if (DungeonCartoon.AmbienceThemeOf(p) == "world")
            continue   // (outdoors: the wind and the leaves only - Ambience)
        if (!(idx in DungeonCartoon.MusicFxAt))
        {
            DungeonCartoon.MusicFxAt[idx] <- now + RandomFloat(fx.every[0], fx.every[1])
            continue
        }
        if (now < DungeonCartoon.MusicFxAt[idx])
            continue
        DungeonCartoon.MusicFxAt[idx] = now + RandomFloat(fx.every[0], fx.every[1])
        local a    = RandomFloat(0.0, 6.2831853)
        local dist = RandomFloat(fx.near[0], fx.near[1])
        local pos  = p.GetOrigin() + Vector(cos(a) * dist, sin(a) * dist, RandomFloat(0.0, 160.0))
        local name = DungeonCartoon.PickSound(sounds[RandomInt(0, sounds.len() - 1)])
        PrecacheSound(name)
        EmitSoundEx({ sound_name = name, channel = 0, volume = fx.volume, sound_level = fx.level, pitch = RandomInt(88, 108),
                      filter_type = 4, entity = p, origin = pos })
    }
}

// (round 45 - the user: "ambient sound per theme: bubbling lava in the ember rooms, wind and creaking ice in frost, drips
// in the crypt - rooms feel alive") each player hears their own room's sounds round them, quietly, every few seconds -
// played to them alone (no map entities: edicts). The room's theme is its music (MapData); a lava room bubbles whatever
// its stage. Base game sounds (Half-Life 2's, in every CS:S install - nothing to pack).
local function amb(dir, stem, n, first = 1) { local o = []; for (local i = first; i < first + n; i++) o.append(dir + stem + i + ".wav"); return o }
// (only one-shots: a looping wav - lightwind, fire_small1 - played again and again never stops and piles up)
DungeonCartoon.AmbienceCfg <- {
    enabled = true
    near    = [180.0, 650.0]   // this far from them, in a random direction
    level   = 70               // (how far it carries)
    themes  = {
        crypt = { every = [2.5, 6.0], volume = [0.35, 0.6], sounds = [amb("ambient/water/", "drip", 4), amb("ambient/water/", "distant_drip", 4), amb("ambient/water/", "distant_drip", 4),
                  amb("ambient/materials/", "wood_creak", 6)] }
        frost = { every = [3.0, 6.5], volume = [0.3, 0.55], sounds = [amb("ambient/wind/", "wind_snippet", 5), ["ambient/wind/wind_moan1.wav", "ambient/wind/wind_moan2.wav", "ambient/wind/wind_moan4.wav"],
                  ["ambient/wind/smallgust.wav", "ambient/wind/smallgust2.wav"], amb("ambient/misc/", "creak", 5), ["ambient/materials/creaking.wav", "ambient/materials/creak5.wav"]] }
        ember = { every = [2.0, 4.5], volume = [0.35, 0.6], sounds = [amb("ambient/levels/canals/", "toxic_slime_gurgle", 7, 2), amb("ambient/levels/canals/", "toxic_slime_gurgle", 7, 2),
                  amb("ambient/levels/canals/", "toxic_slime_sizzle", 4), amb("ambient/levels/canals/", "toxic_slime_gurgle", 7, 2)] }
        vault = { every = [4.0, 8.0], volume = [0.3, 0.5], sounds = [amb("ambient/water/", "distant_drip", 4), amb("ambient/materials/", "wood_creak", 6), amb("ambient/atmosphere/", "cave_hit", 6)] }
        rift  = { every = [3.0, 6.0], volume = [0.35, 0.6], sounds = [amb("ambient/atmosphere/", "cave_hit", 6), amb("ambient/levels/canals/", "toxic_slime_gurgle", 7, 2),
                  amb("ambient/levels/canals/", "toxic_slime_sizzle", 4)] }
        world = { every = [5.0, 10.0], volume = [0.25, 0.45], sounds = [["ambient/nature/wind_leaves_mild_gust_1.wav", "ambient/wind/smallgust.wav", "ambient/wind/smallgust2.wav"]] }
    }
    lavaTheme = "ember"        // (a room with lava in its pit, any stage)
}
foreach (k, th in DungeonCartoon.AmbienceCfg.themes)
    foreach (set in th.sounds)
        foreach (n in set)
            PrecacheSound(n)

// the theme of the room `p` is in (null: none - the Tavern, between rooms)
function DungeonCartoon::AmbienceThemeOf(p)
{
    local id = ("RoomOf" in DungeonCartoon) ? DungeonCartoon.RoomOf(p) : null
    local rc = DungeonCartoon.JourneyCfg.rooms
    if (id == null || !(id in rc))
        return null
    local r = rc[id]
    local ac = DungeonCartoon.AmbienceCfg
    if (("lava" in r) && r.lava)
        return ac.lavaTheme
    return (("music" in r) && (r.music in ac.themes)) ? r.music : null
}

// (2026-10-16 - the user: "enable something called far_z to help people in spectate when their flying around not to insta
// crash ... a value of 6000 - 7000 ... meant to help people with low end hardware") nothing past `farz` units is drawn -
// on every one of the map's fog controllers (each room's fog is one: music.nut), so whichever a player sees through.
// 7000: where the open world's fog ends anyway (dc_fog_world). -1 = no limit (as the map shipped). !dc farz changes it -
// kept for the map.
if (!("FarZCfg" in DungeonCartoon))
    DungeonCartoon.FarZCfg <- { farz = 7000 }

function DungeonCartoon::ApplyFarZ(over = null)
{
    // (over: for a while instead of the setting - the Tavern tour's world map: -1, the whole of it)
    local v = ((over != null) ? over : DungeonCartoon.FarZCfg.farz).tointeger().tostring()   // (one fixed text per value - nothing new pooled a round)
    local n = 0
    for (local e = null; e = Entities.FindByClassname(e, "env_fog_controller"); )
    {
        e.AcceptInput("SetFarZ", v, null, null)
        n++
    }
    return n
}
DC_EveryRound(function() { DungeonCartoon.ApplyFarZ() })   // (the map's entities are there when a round's scripts run - FFShowTable; the controllers live through a restart - set again anyway)

// (round 45 - item 2) each player sees their room's fog: the map's dc_fog_<theme> controllers (fixed names), set again
// only when their theme changes. A lava room keeps its stage's fog (not ember's): the music's theme. Off in the Tavern.
DC_EveryRound(function() { DungeonCartoon.AmbFog <- {} })
function DungeonCartoon::AmbienceFog(p, idx)
{
    local id = ("RoomOf" in DungeonCartoon) ? DungeonCartoon.RoomOf(p) : null
    local rc = DungeonCartoon.JourneyCfg.rooms
    local th = (id != null && (id in rc) && ("music" in rc[id])) ? rc[id].music : "off"
    if (!(th in DungeonCartoon.AmbienceCfg.themes) || DungeonCartoon.MusicZoneNow == "tavern")
        th = "off"
    local key = th + ":" + NetProps.GetPropInt(p, "m_iUserID")   // (a new player in the slot: set again)
    if ((idx in DungeonCartoon.AmbFog) && DungeonCartoon.AmbFog[idx] == key)
        return
    DungeonCartoon.AmbFog[idx] <- key
    EntFireByHandle(p, "SetFogController", "dc_fog_" + th, 0.0, null, null)
}

function DungeonCartoon::Ambience(now)
{
    local ac = DungeonCartoon.AmbienceCfg
    if (!ac.enabled)
        return
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid() || DungeonCartoon.IsBot(p) || (p.entindex() in DungeonCartoon.MusicOff))
            continue
        local idx = p.entindex()
        if ((idx in DungeonCartoon.AmbAt) && now < DungeonCartoon.AmbAt[idx])
            continue
        local th = DungeonCartoon.AmbienceThemeOf(p)
        if (th == null)
        {
            DungeonCartoon.AmbAt[idx] <- now + 2.0
            continue
        }
        local c = ac.themes[th]
        DungeonCartoon.AmbAt[idx] <- now + RandomFloat(c.every[0], c.every[1])
        local set = c.sounds[RandomInt(0, c.sounds.len() - 1)]
        local name = set[RandomInt(0, set.len() - 1)]
        local a = RandomFloat(0.0, 6.2831853)
        local d = RandomFloat(ac.near[0], ac.near[1])
        local pos = p.GetOrigin() + Vector(cos(a) * d, sin(a) * d, RandomFloat(0.0, 140.0))
        EmitSoundEx({ sound_name = name, channel = 0, volume = RandomFloat(c.volume[0], c.volume[1]), sound_level = ac.level, pitch = RandomInt(90, 110),
                      filter_type = 4, entity = p, origin = pos })
    }
}

// A boss rises: its music (from its cutscene - Cutscene.nut, or StartBoss).
function DungeonCartoon::MusicBoss(s)
{
    local mc = DungeonCartoon.MusicCfg
    DungeonCartoon.MusicBackAt = 0.0
    local want = (s.kind in mc.bosses) ? mc.bosses[s.kind] : mc.bed // (a stage can play its own for it - MusicResolve)
    if (("rare" in mc) && (s.kind in mc.rare))
    {
        // (its rare track now and then - a duet's second robot keeps what the first one rolled)
        local r = mc.rare[s.kind]
        if (DungeonCartoon.MusicWant == r.track || DungeonCartoon.MusicWant == want)
            want = DungeonCartoon.MusicWant
        else if (RandomFloat(0.0, 1.0) < r.chance)
            want = r.track
    }
    DungeonCartoon.MusicWant   = want
    DungeonCartoon.MusicSyncAll()
}

// !dc music: off / back on, for them (saved).
function DungeonCartoon::ToggleMusic(p)
{
    local idx = p.entindex()
    if (idx in DungeonCartoon.MusicOff)
    {
        delete DungeonCartoon.MusicOff[idx]
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0766FF66Music ON. \x07AAAAAA(your game's music volume sets how loud)")
    }
    else
    {
        DungeonCartoon.MusicOff[idx] <- true
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FF6666Music OFF. \x07AAAAAA(!dc music to turn it back on)")
    }
    DungeonCartoon.MusicSync(p)
    DungeonCartoon.SavePrefs(p)
}

// !dc music on|off: for everyone.
function DungeonCartoon::SetMusic(on)
{
    DungeonCartoon.MusicCfg.enabled = on
    DungeonCartoon.MusicSyncAll()
}

// A player left: their slot starts fresh.
function DungeonCartoon::ForgetMusic(idx)
{
    DungeonCartoon.MusicSilence(idx)
    if (idx in DungeonCartoon.MusicOff)
        delete DungeonCartoon.MusicOff[idx]
    if (idx in DungeonCartoon.MusicFxAt)
        delete DungeonCartoon.MusicFxAt[idx]
}

{
    local mc = DungeonCartoon.MusicCfg
    local names = [mc.bed, mc.air, mc.victory]
    foreach (k, v in mc.bosses)
        if (typeof v == "array")
            names.extend(v)   // (round 42: a boss with a playlist - the Demon Lord)
        else
            names.append(v)
    if ("rare" in mc)
        foreach (k, r in mc.rare)
            if (names.find(r.track) == null)
                names.append(r.track)   // (2026-12-21: a boss's rare track)
    foreach (id, st in mc.stages)
    {
        foreach (k, v in st)
            if (typeof v == "string")
                names.append(v)
        if ("zones" in st)
            foreach (z, zt in st.zones)
                foreach (k, v in zt)
                    names.append(v)
    }
    foreach (n in names)
    {
        PrecacheSound(DungeonCartoon.MusicPath(n))
        PrecacheSound(mc.folder + n + ".mp3")
    }
    foreach (e in mc.effects.sounds)
        DungeonCartoon.PrecacheSoundEntry(e)
    foreach (id, st in mc.stages)
        if ("effects" in st)
            foreach (e in st.effects)
                DungeonCartoon.PrecacheSoundEntry(e)
}

// (2026-10-18 - the user: "a secret boss straight into a regular boss where there was played double music overlapping" -
// the Mimic King, then the Clanker next door, the Minas Tirith (LOTR) mode on) the one-off tracks - a death film's song,
// the victory song after the last boss (the LOTR mode's: 42 s) - played on CHAN_AUTO and nothing ever stopped them: the
// next boss's music, and the background 5 s later, came in on top. Now: on the music's own channel (stopped by name,
// like the tracks - MusicEmit), remembered, and stopped as a boss's music starts; the background waits for the victory
// song to end. Kept once: this file runs every round.
if (!("MusicOneShots" in DungeonCartoon))
    DungeonCartoon.MusicOneShots <- []   // the one-off tracks' paths played since the last boss's music

// `path` once to everyone with music on (a one-off: not looped - MusicOneShotsStop stops it)
function DungeonCartoon::MusicOneShot(path, volume)
{
    PrecacheSound(path)
    if (DungeonCartoon.MusicOneShots.find(path) == null)
        DungeonCartoon.MusicOneShots.append(path)
    local ch = DungeonCartoon.MusicCfg.channel
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && !DungeonCartoon.IsBot(p) && !(p.entindex() in DungeonCartoon.MusicOff))
            EmitSoundEx({ sound_name = path, channel = ch, volume = volume, sound_level = 0, pitch = 100, filter_type = 4, entity = p })
}

// every one-off track still playing: stopped, for everyone
function DungeonCartoon::MusicOneShotsStop()
{
    if (DungeonCartoon.MusicOneShots.len() == 0)
        return
    local ch = DungeonCartoon.MusicCfg.channel
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid() && !DungeonCartoon.IsBot(p))
            foreach (path in DungeonCartoon.MusicOneShots)
                EmitSoundEx({ sound_name = path, channel = ch, entity = p, filter_type = 4, flags = 4 })   // (SND_STOP)
    DungeonCartoon.MusicOneShots.clear()
}

// a boss rises: the last one's victory song / death film's song stops first
if (!("MusicBossOwn" in DungeonCartoon))
    DungeonCartoon.MusicBossOwn <- DungeonCartoon.MusicBoss
function DungeonCartoon::MusicBoss(s)
{
    DungeonCartoon.MusicOneShotsStop()
    DungeonCartoon.MusicBossOwn(s)
}

// A boss is down. The last one: a victory sting, quiet, then the background - once the sting has played out.
// victory = false: removed (not beaten) - straight back to the background.
function DungeonCartoon::MusicBossDown(victory = true)
{
    foreach (idx, s in DungeonCartoon.Bosses)
        if (!s.dead)
            return // (another one still up - its music goes on)
    local mc = DungeonCartoon.MusicCfg
    if (!victory)
    {
        DungeonCartoon.MusicWant = mc.bed
        DungeonCartoon.MusicSyncAll()
        return
    }
    local mm = ("ModeMusicCfg" in DungeonCartoon) ? DungeonCartoon.ModeMusicCfg() : null   // (round 47: FF's or LOTR's)
    local name = (mm != null) ? mm.victory : mc.victory
    local wait = ((name in mc.lengths) && mc.lengths[name] > mc.backAfter) ? mc.lengths[name] : mc.backAfter   // (2026-10-18: LOTR's 42 s)
    DungeonCartoon.MusicWant   = null
    DungeonCartoon.MusicBackAt = Time() + wait
    DungeonCartoon.MusicSyncAll()
    DungeonCartoon.MusicOneShotsStop()   // (its death film's song: the victory sting takes over, never both - the short film ends sooner)
    if (!mc.enabled)
        return
    DungeonCartoon.MusicOneShot(DungeonCartoon.MusicPath(name), mc.victoryVolume)
}

// a death film's "music": its song as a one-off too (the rest of the film's events as before - cutscene.nut)
if (!("CutsceneDoOwn" in DungeonCartoon))
    DungeonCartoon.CutsceneDoOwn <- DungeonCartoon.CutsceneDo
function DungeonCartoon::CutsceneDo(cs, ev)
{
    if (ev[1] != "music")
        return DungeonCartoon.CutsceneDoOwn(cs, ev)
    local film = DungeonCartoon.CutsceneCfg.deathFilms[cs.kind]
    DungeonCartoon.MusicWant   = null   // (the boss music stops - BossDieRest's victory sting and the background come after)
    DungeonCartoon.MusicBackAt = 0.0
    DungeonCartoon.MusicSyncAll()
    DungeonCartoon.MusicOneShot(DungeonCartoon.MusicPath(film.music), film.musicVolume)
}
