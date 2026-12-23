// =============================================================================
// Cutscene.nut - a boss's entrance, filmed. Included by MapManager.nut.
//
// When a boss rises (StartBoss in Bosses.nut), EVERYONE - humans, zombies,
// spectators and the dead - watches the same short film of it. Every boss has
// its own (CutsceneCfg.films):
//   Bone Colossus  - a low creep across the crypt floor, bones rattling; seen
//                    from above as it bursts out; a hero shot from below
//   Headsman       - a bell tolls three times; a side profile as he rises; the
//                    blade; a high shot of the judgement to come
//   Warlord        - circling a ring of fire; a low push-in; the twin blades
//   Frost Golem    - a blizzard from above, a pale flash; the camera flies BACK
//                    as the ice explodes; circles his head as he slams
//   Black Knight   - darkness and a tolling bell; he's simply THERE in a dark
//                    flash, guard up; a slow circle behind him
//   Clanker        - sparks and power surges; from its feet as it boots up; a
//                    fast pull out
// ...then a white flash, "FIGHT!", and everyone is back in control. The first
// time each boss appears on this map it's the full film (~9-10s); after that
// (the stage is being retried) its short version (~3.5s: its rise and roar
// shots, a bit faster) - see CutsceneCfg.replay.
//
// While it plays nobody can move, attack, use abilities, grapple or be hurt,
// the HUD is hidden, black bars frame the screen, and the boss does nothing
// until it's over. The camera never simply jumps: each shot sweeps into the
// next (a "blend"), shots zoom (field of view: wide bursts, tight close-ups, a
// dolly zoom on the roar), tilt (dutch angles) and punch in on the big hits.
//
// Smooth at any ping:
//   - the camera doesn't follow the planned path exactly - it glides after it
//     on a spring (CutsceneCfg.glide), so it never lurches, stops dead or
//     whips round where one shot hands over to the next
//   - its position reaches each player's game every update and their game
//     smooths it (interpolation), so lag only delays the whole film a little
//   - the zoom is NOT sent frame by frame (whole degrees - it stepped): each
//     stretch (a shot, a punch) is sent once and their own game eases through
//     it, timed ahead by their ping + interpolation so it lines up with the
//     camera they're seeing (CutsceneCfg.lagComp)
//   - the shakes are a slow sway, the punches ease in
// The black bars are a screen overlay. An overlay can outlive a round
// restart on a screen, so it's switched off by switching everyone to an EMPTY
// overlay slot (that clears a screen even if the overlay entity is long gone),
// and each new round does that again after a cutscene was cut short.
//
// Never stuck: the round ending (round_end), a restart (mp_restartgame - CS:S
// keeps point_viewcontrol entities through it, so a camera would otherwise
// keep holding someone's view), the boss being removed, or anything else
// going wrong - every one of those hands the views back and undoes all of the
// above. Each new round also checks for a cutscene the last one left behind
// (CutsceneRecover at the bottom), and it can never run longer than maxTime.
//
// Map cameras (optional): an info_target named dc_cutscene_cam_<boss>_<shot>
// (e.g. dc_cutscene_cam_frost_1) puts that shot's camera there instead - it
// still looks at the boss, drifting slowly towards it. Otherwise the shots
// are placed around the boss's spawn point, facing the way its
// dc_boss_spawn_<boss> faces, and pulled in so no camera ends up in a wall.
//
// DEATH FILMS (round 26 - the user: "a little cutscene once it dies ... music and sounds etc and at the end of this
// cutscene we show the arrow prop appear and then end the cutscene 1 or 2 seconds after ... After all of this the
// original logic continues"): a boss with one in CutsceneCfg.deathFilms (the Black Knight) doesn't simply drop - BossDie
// hands its fall to CutsceneDeath: everyone watches him stagger, fall and be taken by the shadow, to his own music, and
// the last shot is the room's way on (dc_room_<id>_way) as the golden arrow appears there. Then the rest of BossDie runs
// as it always did (BossDieRest: the chat lines, the relays, the corpse...) - also when the film is cut short.
// (2026-10-18 - the user: "if we have beaten the same boss first time cutscene plays but second time we need a shortned
// version of it") the first time each kind falls on this map it's the whole film; after that its short version - the fall
// and the fade away (+ the way on), a bit faster, its music and the opening flash still there - see CutsceneCfg.deathReplay.
//
// THE TAVERN TOUR (round 39 - the user: "Near the end of the warmup stage force a cutscene that takes the players around
// the tavern with small text what it does"): TavernTour() - TourCfg.lead seconds before the Warmup ends - is a film with
// no boss: each shot a stop in the Tavern (TourCfg.stops: its camera's world positions, what it looks at, its caption).
//
// Hammer: dc_boss_<boss>_start still fires when it rises (the cutscene
// starts); dc_boss_<boss>_fight fires when the fight actually begins.
// Admin: !dc cutscene on|off, !dc cutscene reset (next boss plays the full one again)
// =============================================================================

// A shot: `time` seconds; the camera either glides from -> to (in the boss's
// own frame, in multiples of its height: [forward (the way it faces), right,
// up]) looking at look (-> lookTo), or circles it: orbit = [from, to] degrees
// round from its front, `dist` away, `h` up. `ev`: what happens when -
// [0-1 of the way through the shot, what, ...]:
//   sound <key> <volume>      one of CutsceneCfg.sounds, heard by everyone
//   shake <amount> <time>     everyone's screen
//   fx <particle> <feet|mid|head> <time>
//   fxring <particle> <radius> <count> <time>    particles in a circle round it
//   ring <radius> <time>      a glowing circle on the ground, in its colour
//   flash <colour> <time>     everyone's screen fades in from that colour
//   sparks <where>            electric sparks
//   reveal <time>             it bursts out of the ground, growing to full size
//   appear                    it's simply there, full size
//   anim <sequence>           it plays that
//   roar                      it roars (+ a gong)
//   title                     its name and its line on screen
//   bosssound <kind>          one of its own sounds (BossSounds)
// ...and in a death film: music (its track, to everyone - the boss music stops), hitanim, die (its death animation),
// dissolve <time> (taken by the shadow: shrinks away), text line|name (its last words / its name has fallen),
// waypoint (the golden arrow over the way on - Journey.nut RoomWaypoint).
DungeonCartoon.CutsceneCfg <- {
    enabled     = true
    // (round 47 - the user: "whenever a cutscene starts or changes the camera the voice chat gets stuck at a very low volume")
    // Source plays team voice from the listener's VIEW ENTITY and a voice stream keeps the one it started on - a new camera
    // left voices on the old, gone one (far off, very quiet). true: the film borrows each player's own camera (the same
    // entity - moved along the shots, put back behind them after); false: a camera of the film's own, as before
    keepCamera  = true
    replay      = "short"   // after a boss's first entrance on this map: "short", "full" again, or "none" (no cutscene - it just rises)
    shortShots  = ["rise", "roar"] // the short version: these shots of its film...
    shortPace   = 0.8                // ...this much of their length
    // (2026-10-18) a death film after that kind's first fall on this map: "short", "full" again, or "none" (no film - it drops)
    deathReplay = "short"
    deathKeep   = ["die", "dissolve", "waypoint"] // the short version: only the shots with one of these (the fall, the fade, the way on)...
    deathCarry  = ["music", "flash"]  // ...these of the shots cut move to the start of the first one kept (its song, the white flash)...
    deathPace   = 0.8                 // ...each shot this much of its length, its events at the same seconds as far as they fit
    spectators  = true      // the dead (on a team, waiting to respawn) watch too - (round 40) never the unassigned or spectators
    letterbox   = true      // black bars top and bottom (!dc letterbox on|off)
    overlay     = "dungeon_cartoon_materials/overlays/letterbox" // a screen overlay: ~11% black at the top and bottom
    blend       = 0.7       // seconds a shot takes to sweep in from where the last one ended (a shot's own `blend`, or `cut = true` for a hard cut)
    glide       = 0.24      // s: the camera glides after its planned path on a spring - no jolt anywhere (0 = follows it exactly)
    lookGlide   = 0.2       // s: the same for where it looks (no whip-pans between shots)
    shakeScale  = 0.45      // the shakes, softened (a camera on a crane, not in a shaking hand)...
    shakeFreq   = 12.0      // ...and slow: a sway, not a buzz
    punchScale  = 0.65      // the punch-ins, softened...
    punchIn     = 0.12      // ...and eased in over this long instead of snapping
    lagComp     = true      // each player's zoom is timed for their ping + interpolation, so it lines up with the camera they see
    fov         = 90        // the normal field of view (the shots zoom from / to their own)
    hideHud     = 329       // HUD parts hidden while it plays: weapon selection 1 + health 8 + misc status 64 + crosshair 256
    fadeIn      = 0.8       // the film fades in from black
    flash       = "255 255 255" // the white flash as control comes back...
    flashTime   = 0.6
    lockPad     = 0.5       // ...and attacks / abilities come back this much later (no accidental swing on the way out)
    fightDelay  = 0.9       // the boss's first move comes this long after it ends
    maxTime     = 16.0      // a safety net: whatever happens, it's over this long after it started
    titleY      = 0.66      // its name (and its line under it) on screen, 0-1 from the top
    camPrefix   = "dc_cutscene_cam_"
    sounds = {
        rumble = DC_Sfx("cine_rumble"), riser = DC_Sfx("cine_riser"), boom = DC_Sfx("cine_boom"), whoosh = DC_Sfx("cine_whoosh")
        gong = DC_Sfx("cine_gong"), sting = DC_Sfx("cine_sting"), toll = DC_Sfx("cine_toll"), power = DC_Sfx("cine_power")
        bones = DC_Sfx("bones_burst"), collapse = DC_Sfx("bones_collapse"), rock = DC_Sfx("rock_hit", 3), explode = DC_Sfx("explode_big", 3)
        wind = DC_Sfx("wind", 2), freeze = DC_Sfx("freeze"), shatter = DC_Sfx("ice_shatter", 3), armor = DC_Sfx("armor_clink")
        clang = DC_Sfx("block_clang"), swish = DC_Sfx("whoosh_big", 2), zap = DC_Sfx("zap_big"), servo = DC_Sfx("servo", 2)
        swordfall = DC_Sfx("sword_fall")
    }
    // (round 26) a boss's fall, filmed - see the header. `music`: a track in MusicCfg.folder. The way shot is added at
    // the end when the boss had a room with a way on: `dist` / `h` units from the arrow, towards the arena.
    deathFilms = {
        // The Black Knight: the oath is ended
        knight = { color = "190 170 255", music = "knight_fall", musicVolume = 1.0,
                   line = "\"My oath... is ended...\"", name = "THE BLACK KNIGHT HAS FALLEN", shots = [
            { name = "stagger", time = 2.4, from = [1.5, 0.55, 0.4], to = [1.15, 0.4, 0.5], look = [0.0, 0.0, 0.7], fov = [62, 50], roll = [0, 4],
              ev = [[0.0, "music"], [0.0, "flash", "255 255 255", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 9.0, 1.0], [0.0, "fx", "sword_impact", "mid", 0.8], [0.0, "bosssound", "impact"], [0.15, "sound", "toll", 0.9],
                    [0.35, "text", "line"]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-35.0, 55.0], dist = 1.5, h = 0.55, look = [0.0, 0.0, 0.35], fov = [58, 46],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.1, "sound", "armor", 1.0], [0.3, "sound", "swordfall", 1.0], [0.55, "shake", 8.0, 0.8],
                    [0.55, "punch", 10, 0.4], [0.55, "fx", "dc_dust_burst", "feet", 1.5], [0.55, "bosssound", "impact"], [0.6, "sound", "toll", 0.7]] }
            { name = "shadow", time = 2.8, blend = 0.7, from = [1.1, -0.9, 1.0], to = [2.4, -1.8, 3.0], look = [0.0, 0.0, 0.15], fov = [60, 82], roll = [3, -4],
              ev = [[0.0, "fx", "vorti3", "feet", 2.6], [0.1, "fxring", "vorti1", 0.7, 6, 2.0], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9],
                    [0.3, "text", "name"], [0.8, "flash", "190 170 255", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (round 28 - every boss falls on film)
        // The Bone Colossus: the mountain crumbles
        unarmed = { color = "235 215 170", music = "boss_fall_unarmed", musicVolume = 1.0,
                    line = "\"The mountain... falls...\"", name = "THE BONE COLOSSUS HAS FALLEN", shots = [
            { name = "stagger", time = 2.4, from = [1.6, 0.6, 0.35], to = [1.2, 0.45, 0.45], look = [0.0, 0.0, 0.7], fov = [64, 52], roll = [0, -4],
              ev = [[0.0, "music"], [0.0, "flash", "255 255 255", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "dc_dust_burst", "mid", 1.0], [0.0, "bosssound", "impact"], [0.2, "sound", "bones", 0.9],
                    [0.35, "text", "line"]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-40.0, 50.0], dist = 1.6, h = 0.5, look = [0.0, 0.0, 0.35], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.15, "sound", "collapse", 1.0], [0.4, "sound", "rock", 1.0], [0.55, "shake", 12.0, 1.0],
                    [0.55, "punch", 12, 0.4], [0.55, "fxring", "dc_dust_burst", 0.8, 6, 1.5], [0.55, "bosssound", "impact"], [0.7, "sound", "bones", 0.8]] }
            { name = "crumble", time = 2.8, blend = 0.7, from = [1.2, -0.9, 1.0], to = [2.5, -1.7, 3.0], look = [0.0, 0.0, 0.15], fov = [60, 82], roll = [3, -4],
              ev = [[0.0, "fx", "dc_dust_burst", "feet", 2.0], [0.1, "sound", "rumble", 0.8], [0.25, "dissolve", 1.9, "dc_dust_burst"], [0.3, "sound", "collapse", 0.9],
                    [0.3, "text", "name"], [0.8, "flash", "235 215 170", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // The Headsman: the last execution
        onehand = { color = "255 110 80", music = "boss_fall_onehand", musicVolume = 1.0,
                    line = "\"The block... is mine now...\"", name = "THE HEADSMAN HAS FALLEN", shots = [
            { name = "stagger", time = 2.4, from = [1.5, -0.5, 0.45], to = [1.15, -0.35, 0.55], look = [0.0, 0.0, 0.75], fov = [62, 50], roll = [0, 5],
              ev = [[0.0, "music"], [0.0, "flash", "255 255 255", 0.7], [0.0, "hitanim"], [0.0, "sound", "clang", 1.0], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 9.0, 1.0], [0.0, "fx", "sword_impact", "mid", 0.8], [0.0, "bosssound", "impact"], [0.15, "sound", "toll", 1.0],
                    [0.35, "text", "line"]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [30.0, -50.0], dist = 1.5, h = 0.55, look = [0.0, 0.0, 0.35], fov = [58, 46],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "swordfall", 1.0], [0.4, "sound", "toll", 0.8], [0.55, "shake", 8.0, 0.8],
                    [0.55, "punch", 10, 0.4], [0.55, "fx", "dc_dust_burst", "feet", 1.5], [0.55, "bosssound", "impact"], [0.75, "sound", "toll", 0.6]] }
            { name = "silence", time = 2.8, blend = 0.7, from = [-1.0, 1.0, 1.1], to = [-2.2, 2.2, 3.0], look = [0.0, 0.0, 0.15], fov = [60, 80], roll = [-3, 4],
              ev = [[0.0, "fx", "gnoll_spell", "feet", 2.4], [0.15, "sound", "riser", 0.7], [0.25, "dissolve", 1.9, "gnoll_spell"], [0.3, "text", "name"],
                    [0.8, "flash", "255 110 80", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // The Twin-Fang Warlord: the blades go quiet
        dual = { color = "255 60 60", music = "boss_fall_dual", musicVolume = 1.0,
                 line = "\"My blades... thirst... still...\"", name = "THE TWIN-FANG WARLORD HAS FALLEN", shots = [
            { name = "stagger", time = 2.4, from = [1.4, 0.5, 0.5], to = [1.1, 0.35, 0.6], look = [0.0, 0.0, 0.75], fov = [64, 50], roll = [0, -5],
              ev = [[0.0, "music"], [0.0, "flash", "255 255 255", 0.7], [0.0, "hitanim"], [0.0, "sound", "explode", 0.8], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "fireball_impact", "mid", 0.8], [0.0, "bosssound", "impact"], [0.2, "sound", "swish", 0.8],
                    [0.35, "text", "line"]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-30.0, 60.0], dist = 1.5, h = 0.5, look = [0.0, 0.0, 0.35], fov = [58, 46],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "swordfall", 1.0], [0.35, "sound", "swordfall", 0.8], [0.55, "shake", 9.0, 0.8],
                    [0.55, "punch", 10, 0.4], [0.55, "fxring", "fireball_impact", 0.8, 6, 1.0], [0.55, "bosssound", "impact"]] }
            { name = "embers", time = 2.8, blend = 0.7, from = [1.0, -1.0, 1.0], to = [2.4, -2.0, 3.0], look = [0.0, 0.0, 0.15], fov = [60, 82], roll = [4, -3],
              ev = [[0.0, "fx", "fireball", "feet", 2.4], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9, "fireball_impact"], [0.3, "text", "name"],
                    [0.8, "flash", "255 120 60", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // The Frost Golem: the thaw
        frost = { color = "150 220 255", music = "boss_fall_frost", musicVolume = 1.0,
                  line = "\"The cold... lets... go...\"", name = "THE FROST GOLEM HAS FALLEN", shots = [
            { name = "stagger", time = 2.4, from = [1.7, 0.6, 0.5], to = [1.3, 0.45, 0.6], look = [0.0, 0.0, 0.75], fov = [66, 52], roll = [0, 4],
              ev = [[0.0, "music"], [0.0, "flash", "200 230 255", 0.8], [0.0, "hitanim"], [0.0, "sound", "shatter", 1.0], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "frostbolt_impact", "mid", 0.8], [0.0, "bosssound", "impact"], [0.2, "sound", "wind", 0.7],
                    [0.35, "text", "line"]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-50.0, 40.0], dist = 1.6, h = 0.6, look = [0.0, 0.0, 0.4], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "freeze", 0.9], [0.55, "shake", 12.0, 1.0], [0.55, "punch", 12, 0.4],
                    [0.55, "fxring", "frostbolt_impact", 0.8, 6, 1.0], [0.55, "sound", "shatter", 1.0], [0.55, "bosssound", "impact"]] }
            { name = "thaw", time = 2.8, blend = 0.7, from = [1.3, -0.9, 1.2], to = [2.6, -1.6, 3.2], look = [0.0, 0.0, 0.2], fov = [62, 84], roll = [3, -3],
              ev = [[0.0, "fx", "dc_dust_puff", "feet", 2.0], [0.1, "sound", "wind", 0.6], [0.25, "dissolve", 1.9, "frostbolt_impact"], [0.3, "sound", "shatter", 0.8],
                    [0.3, "text", "name"], [0.8, "flash", "170 220 255", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // The Clanker: systems failing
        clanker = { color = "255 220 60", music = "boss_fall_clanker", musicVolume = 1.0,
                    line = "\"CRITICAL... FAILURE... SHUTTING... DOWN...\"", name = "THE CLANKER HAS FALLEN", shots = [
            { name = "stagger", time = 2.4, from = [1.4, -0.6, 0.6], to = [1.1, -0.45, 0.7], look = [0.0, 0.0, 0.75], fov = [64, 52], roll = [0, -6],
              ev = [[0.0, "music"], [0.0, "flash", "255 245 200", 0.6], [0.0, "hitanim"], [0.0, "sound", "zap", 1.0], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "sparks", "mid"], [0.0, "bosssound", "impact"], [0.3, "sparks", "head"], [0.35, "text", "line"],
                    [0.6, "sparks", "feet"]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [20.0, -70.0], dist = 1.5, h = 0.6, look = [0.0, 0.0, 0.4], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.1, "sound", "servo", 1.0], [0.3, "sparks", "mid"], [0.55, "shake", 12.0, 1.0],
                    [0.55, "punch", 12, 0.4], [0.55, "fx", "fulgor", "mid", 1.0], [0.55, "sound", "explode", 1.0], [0.75, "sparks", "head"]] }
            { name = "shutdown", time = 2.8, blend = 0.7, from = [1.1, 1.0, 1.0], to = [2.4, 2.0, 3.0], look = [0.0, 0.0, 0.2], fov = [60, 84], roll = [-4, 3],
              ev = [[0.0, "sound", "power", 0.6], [0.2, "sparks", "mid"], [0.25, "dissolve", 1.6, "fireball_impact"], [0.3, "sound", "explode", 1.0],
                    [0.3, "text", "name"], [0.8, "flash", "255 220 60", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (2026-12-10) the Clockwork Duet: whichever falls last gets the film (CutsceneDeath skips while the other dances)
        duet_tock = { color = "255 190 110", music = "boss_fall_clanker", musicVolume = 1.0,
                    line = "*the last dancer grinds to a halt - one hand still reaching for its partner*", name = "THE CLOCKWORK DUET IS SCRAP", shots = [
            { name = "stagger", time = 2.4, from = [1.4, -0.6, 0.6], to = [1.1, -0.45, 0.7], look = [0.0, 0.0, 0.75], fov = [64, 52], roll = [0, -6],
              ev = [[0.0, "music"], [0.0, "flash", "255 245 200", 0.6], [0.0, "hitanim"], [0.0, "sound", "zap", 1.0], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "sparks", "mid"], [0.0, "bosssound", "impact"], [0.3, "sparks", "head"], [0.35, "text", "line"],
                    [0.6, "sparks", "feet"]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [20.0, -70.0], dist = 1.5, h = 0.6, look = [0.0, 0.0, 0.4], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.1, "sound", "servo", 1.0], [0.3, "sparks", "mid"], [0.55, "shake", 12.0, 1.0],
                    [0.55, "punch", 12, 0.4], [0.55, "fx", "fulgor", "mid", 1.0], [0.55, "sound", "explode", 1.0], [0.75, "sparks", "head"]] }
            { name = "shutdown", time = 2.8, blend = 0.7, from = [1.1, 1.0, 1.0], to = [2.4, 2.0, 3.0], look = [0.0, 0.0, 0.2], fov = [60, 84], roll = [-4, 3],
              ev = [[0.0, "sound", "power", 0.6], [0.2, "sparks", "mid"], [0.25, "dissolve", 1.6, "fireball_impact"], [0.3, "sound", "explode", 1.0],
                    [0.3, "text", "name"], [0.8, "flash", "255 190 110", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        duet_tick = { color = "255 190 110", music = "boss_fall_clanker", musicVolume = 1.0,
                    line = "*the last dancer grinds to a halt - one hand still reaching for its partner*", name = "THE CLOCKWORK DUET IS SCRAP", shots = [
            { name = "stagger", time = 2.4, from = [1.4, -0.6, 0.6], to = [1.1, -0.45, 0.7], look = [0.0, 0.0, 0.75], fov = [64, 52], roll = [0, -6],
              ev = [[0.0, "music"], [0.0, "flash", "255 245 200", 0.6], [0.0, "hitanim"], [0.0, "sound", "zap", 1.0], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "sparks", "mid"], [0.0, "bosssound", "impact"], [0.3, "sparks", "head"], [0.35, "text", "line"],
                    [0.6, "sparks", "feet"]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [20.0, -70.0], dist = 1.5, h = 0.6, look = [0.0, 0.0, 0.4], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.1, "sound", "servo", 1.0], [0.3, "sparks", "mid"], [0.55, "shake", 12.0, 1.0],
                    [0.55, "punch", 12, 0.4], [0.55, "fx", "fulgor", "mid", 1.0], [0.55, "sound", "explode", 1.0], [0.75, "sparks", "head"]] }
            { name = "shutdown", time = 2.8, blend = 0.7, from = [1.1, 1.0, 1.0], to = [2.4, 2.0, 3.0], look = [0.0, 0.0, 0.2], fov = [60, 84], roll = [-4, 3],
              ev = [[0.0, "sound", "power", 0.6], [0.2, "sparks", "mid"], [0.25, "dissolve", 1.6, "fireball_impact"], [0.3, "sound", "explode", 1.0],
                    [0.3, "text", "name"], [0.8, "flash", "255 190 110", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (round 46) The Broodmother: her brood scatters
        broodmother = { color = "170 255 140", music = "boss_fall_dual", musicVolume = 1.0,
                        line = "*a last shrieking hiss - her brood scatters into the dark*", name = "THE BROODMOTHER HAS FALLEN", shots = [
            { name = "stagger", time = 2.4, from = [1.6, 0.6, 0.45], to = [1.25, 0.45, 0.55], look = [0.0, 0.0, 0.5], fov = [64, 50], roll = [0, -5],
              ev = [[0.0, "music"], [0.0, "flash", "190 255 140", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "poison_impact", "mid", 1.0], [0.0, "bosssound", "impact"], [0.35, "text", "line"],
                    [0.5, "fxring", "poison_impact", 0.7, 6, 1.0]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-40.0, 50.0], dist = 1.7, h = 0.6, look = [0.0, 0.0, 0.3], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "collapse", 0.8], [0.55, "shake", 12.0, 1.0], [0.55, "punch", 12, 0.4],
                    [0.55, "fxring", "dc_dust_burst", 0.9, 6, 1.5], [0.55, "bosssound", "impact"]] }
            { name = "webs", time = 2.8, blend = 0.7, from = [1.2, -1.0, 1.0], to = [2.6, -2.0, 3.2], look = [0.0, 0.0, 0.15], fov = [60, 84], roll = [3, -4],
              ev = [[0.0, "fx", "poison_impact", "feet", 2.0], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9, "poison_impact"],
                    [0.3, "text", "name"], [0.8, "flash", "170 255 140", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (round 47) drowned_lich
        drowned_lich = { color = "90 230 210", music = "boss_fall_frost", musicVolume = 1.0,
                        line = "*the phylactery cracks - black water pours out of him*", name = "THE DROWNED LICH IS DESTROYED", shots = [
            { name = "stagger", time = 2.4, from = [1.6, 0.6, 0.45], to = [1.25, 0.45, 0.55], look = [0.0, 0.0, 0.5], fov = [64, 50], roll = [0, -5],
              ev = [[0.0, "music"], [0.0, "flash", "90 230 210", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "frostbolt_impact", "mid", 1.0], [0.0, "bosssound", "impact"], [0.35, "text", "line"],
                    [0.5, "fxring", "frostbolt_impact", 0.7, 6, 1.0]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-40.0, 50.0], dist = 1.7, h = 0.6, look = [0.0, 0.0, 0.3], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "collapse", 0.8], [0.55, "shake", 12.0, 1.0], [0.55, "punch", 12, 0.4],
                    [0.55, "fxring", "dc_dust_burst", 0.9, 6, 1.5], [0.55, "bosssound", "impact"]] }
            { name = "end", time = 2.8, blend = 0.7, from = [1.2, -1.0, 1.0], to = [2.6, -2.0, 3.2], look = [0.0, 0.0, 0.15], fov = [60, 84], roll = [3, -4],
              ev = [[0.0, "fx", "frostbolt_impact", "feet", 2.0], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9, "frostbolt_impact"],
                    [0.3, "text", "name"], [0.8, "flash", "90 230 210", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (round 47) frost_witch
        frost_witch = { color = "160 220 255", music = "boss_fall_frost", musicVolume = 1.0,
                        line = "\"The long night... ends...\"", name = "THE FROST WITCH HAS FALLEN", shots = [
            { name = "stagger", time = 2.4, from = [1.6, 0.6, 0.45], to = [1.25, 0.45, 0.55], look = [0.0, 0.0, 0.5], fov = [64, 50], roll = [0, -5],
              ev = [[0.0, "music"], [0.0, "flash", "160 220 255", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "frostbolt_impact", "mid", 1.0], [0.0, "bosssound", "impact"], [0.35, "text", "line"],
                    [0.5, "fxring", "frostbolt_impact", 0.7, 6, 1.0]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-40.0, 50.0], dist = 1.7, h = 0.6, look = [0.0, 0.0, 0.3], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "collapse", 0.8], [0.55, "shake", 12.0, 1.0], [0.55, "punch", 12, 0.4],
                    [0.55, "fxring", "dc_dust_burst", 0.9, 6, 1.5], [0.55, "bosssound", "impact"]] }
            { name = "end", time = 2.8, blend = 0.7, from = [1.2, -1.0, 1.0], to = [2.6, -2.0, 3.2], look = [0.0, 0.0, 0.15], fov = [60, 84], roll = [3, -4],
              ev = [[0.0, "fx", "frostbolt_impact", "feet", 2.0], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9, "frostbolt_impact"],
                    [0.3, "text", "name"], [0.8, "flash", "160 220 255", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (b1) snowbeast
        snowbeast = { color = "200 235 255", music = "boss_fall_frost", musicVolume = 1.0,
                        line = "*it slumps - a puddle, a pipe, a scarf*", name = "THE SNOWBEAST HAS MELTED", shots = [
            { name = "stagger", time = 2.4, from = [1.6, 0.6, 0.45], to = [1.25, 0.45, 0.55], look = [0.0, 0.0, 0.5], fov = [64, 50], roll = [0, -5],
              ev = [[0.0, "music"], [0.0, "flash", "200 235 255", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "frostbolt_impact", "mid", 1.0], [0.0, "bosssound", "impact"], [0.35, "text", "line"],
                    [0.5, "fxring", "frostbolt_impact", 0.7, 6, 1.0]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-40.0, 50.0], dist = 1.7, h = 0.6, look = [0.0, 0.0, 0.3], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "collapse", 0.8], [0.55, "shake", 12.0, 1.0], [0.55, "punch", 12, 0.4],
                    [0.55, "fxring", "dc_dust_burst", 0.9, 6, 1.5], [0.55, "bosssound", "impact"]] }
            { name = "end", time = 2.8, blend = 0.7, from = [1.2, -1.0, 1.0], to = [2.6, -2.0, 3.2], look = [0.0, 0.0, 0.15], fov = [60, 84], roll = [3, -4],
              ev = [[0.0, "fx", "frostbolt_impact", "feet", 2.0], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9, "frostbolt_impact"],
                    [0.3, "text", "name"], [0.8, "flash", "200 235 255", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (2026-12-22) orc_warchief
        orc_warchief = { color = "140 220 90", music = "boss_fall_dual", musicVolume = 1.0,
                        line = "*he drops to one knee - the great axe thuds into the floor*", name = "THE ORC WARCHIEF HAS FALLEN", shots = [
            { name = "stagger", time = 2.4, from = [1.6, 0.6, 0.45], to = [1.25, 0.45, 0.55], look = [0.0, 0.0, 0.5], fov = [64, 50], roll = [0, -5],
              ev = [[0.0, "music"], [0.0, "flash", "140 220 90", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "dc_dust_burst", "mid", 1.0], [0.0, "bosssound", "impact"], [0.35, "text", "line"],
                    [0.5, "fxring", "dc_dust_burst", 0.7, 6, 1.0]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-40.0, 50.0], dist = 1.7, h = 0.6, look = [0.0, 0.0, 0.3], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "collapse", 0.8], [0.55, "shake", 12.0, 1.0], [0.55, "punch", 12, 0.4],
                    [0.55, "fxring", "dc_dust_burst", 0.9, 6, 1.5], [0.55, "bosssound", "impact"]] }
            { name = "end", time = 2.8, blend = 0.7, from = [1.2, -1.0, 1.0], to = [2.6, -2.0, 3.2], look = [0.0, 0.0, 0.15], fov = [60, 84], roll = [3, -4],
              ev = [[0.0, "fx", "dc_dust_burst", "feet", 2.0], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9, "dc_dust_burst"],
                    [0.3, "text", "name"], [0.8, "flash", "140 220 90", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (round 47) ember_wyrm
        ember_wyrm = { color = "255 140 50", music = "boss_fall_clanker", musicVolume = 1.0,
                        line = "*a last roar of fire - the magma in it goes dark*", name = "THE EMBER WYRM IS SLAIN", shots = [
            { name = "stagger", time = 2.4, from = [1.6, 0.6, 0.45], to = [1.25, 0.45, 0.55], look = [0.0, 0.0, 0.5], fov = [64, 50], roll = [0, -5],
              ev = [[0.0, "music"], [0.0, "flash", "255 140 50", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "fireball_impact", "mid", 1.0], [0.0, "bosssound", "impact"], [0.35, "text", "line"],
                    [0.5, "fxring", "fireball_impact", 0.7, 6, 1.0]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-40.0, 50.0], dist = 1.7, h = 0.6, look = [0.0, 0.0, 0.3], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "collapse", 0.8], [0.55, "shake", 12.0, 1.0], [0.55, "punch", 12, 0.4],
                    [0.55, "fxring", "dc_dust_burst", 0.9, 6, 1.5], [0.55, "bosssound", "impact"]] }
            { name = "end", time = 2.8, blend = 0.7, from = [1.2, -1.0, 1.0], to = [2.6, -2.0, 3.2], look = [0.0, 0.0, 0.15], fov = [60, 84], roll = [3, -4],
              ev = [[0.0, "fx", "fireball_impact", "feet", 2.0], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9, "fireball_impact"],
                    [0.3, "text", "name"], [0.8, "flash", "255 140 50", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (round 47) mimic_king
        mimic_king = { color = "255 205 110", music = "boss_fall_dual", musicVolume = 1.0,
                        line = "*its lid slams shut for good - gold spills everywhere*", name = "THE MIMIC KING IS SLAIN", shots = [
            { name = "stagger", time = 2.4, from = [1.6, 0.6, 0.45], to = [1.25, 0.45, 0.55], look = [0.0, 0.0, 0.5], fov = [64, 50], roll = [0, -5],
              ev = [[0.0, "music"], [0.0, "flash", "255 205 110", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "fireball_impact", "mid", 1.0], [0.0, "bosssound", "impact"], [0.35, "text", "line"],
                    [0.5, "fxring", "fireball_impact", 0.7, 6, 1.0]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-40.0, 50.0], dist = 1.7, h = 0.6, look = [0.0, 0.0, 0.3], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "collapse", 0.8], [0.55, "shake", 12.0, 1.0], [0.55, "punch", 12, 0.4],
                    [0.55, "fxring", "dc_dust_burst", 0.9, 6, 1.5], [0.55, "bosssound", "impact"]] }
            { name = "end", time = 2.8, blend = 0.7, from = [1.2, -1.0, 1.0], to = [2.6, -2.0, 3.2], look = [0.0, 0.0, 0.15], fov = [60, 84], roll = [3, -4],
              ev = [[0.0, "fx", "fireball_impact", "feet", 2.0], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9, "fireball_impact"],
                    [0.3, "text", "name"], [0.8, "flash", "255 205 110", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (round 47) hollow_knight
        hollow_knight = { color = "170 130 255", music = "boss_fall_onehand", musicVolume = 1.0,
                        line = "*the ghost-fire gutters out - the armour falls empty*", name = "THE HOLLOW KNIGHT IS BROKEN", shots = [
            { name = "stagger", time = 2.4, from = [1.6, 0.6, 0.45], to = [1.25, 0.45, 0.55], look = [0.0, 0.0, 0.5], fov = [64, 50], roll = [0, -5],
              ev = [[0.0, "music"], [0.0, "flash", "170 130 255", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 0.9], [0.0, "punch", 16, 0.5],
                    [0.0, "shake", 10.0, 1.0], [0.0, "fx", "vorti1", "mid", 1.0], [0.0, "bosssound", "impact"], [0.35, "text", "line"],
                    [0.5, "fxring", "vorti1", 0.7, 6, 1.0]] }
            { name = "fall", time = 3.2, blend = 0.6, orbit = [-40.0, 50.0], dist = 1.7, h = 0.6, look = [0.0, 0.0, 0.3], fov = [60, 48],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "sound", "collapse", 0.8], [0.55, "shake", 12.0, 1.0], [0.55, "punch", 12, 0.4],
                    [0.55, "fxring", "dc_dust_burst", 0.9, 6, 1.5], [0.55, "bosssound", "impact"]] }
            { name = "end", time = 2.8, blend = 0.7, from = [1.2, -1.0, 1.0], to = [2.6, -2.0, 3.2], look = [0.0, 0.0, 0.15], fov = [60, 84], roll = [3, -4],
              ev = [[0.0, "fx", "vorti1", "feet", 2.0], [0.15, "sound", "riser", 0.8], [0.25, "dissolve", 1.9, "vorti1"],
                    [0.3, "text", "name"], [0.8, "flash", "170 130 255", 0.7], [0.8, "sound", "sting", 0.8]] }
        ]}
        // (round 40) The Demon Lord: the Rift takes its lord back (his own fall music comes with his tracks - Music.nut)
        demon = { color = "255 80 40", music = "boss_fall_clanker", musicVolume = 1.0,
                  line = "\"No... the fire... it was MINE...\"", name = "THE DEMON LORD HAS FALLEN", shots = [
            { name = "stagger", time = 2.6, from = [1.5, 0.6, 0.45], to = [1.2, 0.45, 0.55], look = [0.0, 0.0, 0.75], fov = [64, 50], roll = [0, 6],
              ev = [[0.0, "music"], [0.0, "flash", "255 120 60", 0.7], [0.0, "hitanim"], [0.0, "sound", "boom", 1.0], [0.0, "punch", 18, 0.5],
                    [0.0, "shake", 12.0, 1.2], [0.0, "fx", "fireball_impact", "mid", 1.0], [0.0, "bosssound", "impact"], [0.35, "text", "line"],
                    [0.6, "fx", "fireball_impact", "head", 0.8]] }
            { name = "fall", time = 3.4, blend = 0.6, orbit = [-40.0, 60.0], dist = 1.6, h = 0.6, look = [0.0, 0.0, 0.35], fov = [60, 46],
              ev = [[0.0, "die"], [0.0, "bosssound", "death"], [0.2, "fxring", "fireball", 0.8, 6, 2.5], [0.55, "shake", 14.0, 1.0], [0.55, "punch", 14, 0.4],
                    [0.55, "fx", "shockwave", "feet", 1.5], [0.55, "sound", "explode", 1.0]] }
            { name = "consumed", time = 3.0, blend = 0.7, from = [1.2, 1.0, 1.0], to = [2.6, 2.2, 3.2], look = [0.0, 0.0, 0.2], fov = [60, 88], roll = [-4, 4],
              ev = [[0.0, "sound", "rumble", 0.8], [0.25, "dissolve", 1.8, "fireball_impact"], [0.3, "sound", "explode", 1.0],
                    [0.3, "text", "name"], [0.8, "flash", "255 90 30", 0.8], [0.8, "sound", "sting", 0.8]] }
        ]}
    }
    wayShot = { name = "way", time = 3.0, blend = 0.9, way = true, dist = 260.0, h = 110.0, fov = [70, 60],
                ev = [[0.4, "waypoint"], [0.4, "sound", "gong", 0.5]] }   // (the arrow at 1.2s - the film ends 1.8s later)
    // Every shot can also have: fov = [from, to] (zoom), roll = [from, to]
    // (a tilt, degrees), blend = s (how long it sweeps in from the last shot),
    // cut = true (a hard cut instead), and the event
    //   punch <degrees> <time>   the view kicks in and eases back (a big hit)
    films = {
        // The Bone Colossus: the crypt awakens
        unarmed = { color = "235 215 170", shots = [
            { name = "omen", time = 2.6, from = [6.5, 1.4, 0.18], to = [3.8, 0.8, 0.15], look = [0.0, 0.0, 0.1], lookTo = [0.0, 0.0, 0.3], fov = [75, 65],
              ev = [[0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 2.6], [0.0, "ring", 1.0, 3.0], [0.1, "fx", "gnoll_spell", "feet", 2.4],
                    [0.3, "sound", "bones", 0.8], [0.55, "sound", "riser", 0.9], [0.65, "sound", "collapse", 0.8]] }
            { name = "rise", time = 2.4, blend = 0.8, from = [0.9, 0.3, 3.6], to = [0.5, 0.1, 2.4], look = [0.0, 0.0, 0.0], lookTo = [0.0, 0.0, 0.4], fov = [100, 80], roll = [0, -6],
              ev = [[0.0, "reveal", 1.8], [0.0, "sound", "boom", 1.0], [0.0, "sound", "rock", 1.0], [0.0, "shake", 14.0, 1.4], [0.0, "punch", 18, 0.5],
                    [0.0, "fx", "shockwave", "feet", 2.0], [0.0, "fx", "dc_dust_burst", "feet", 2.0], [0.4, "fxring", "dc_dust_burst", 1.2, 6, 1.5]] }
            { name = "roar", time = 2.8, blend = 0.6, from = [1.0, -0.4, 0.12], to = [1.7, -0.6, 0.15], look = [0.0, 0.0, 0.95], fov = [80, 48], roll = [-4, 4],
              ev = [[0.0, "anim", "melee_unarmed_smash"], [0.0, "roar"], [0.0, "title"], [0.4, "shake", 10.0, 0.8], [0.4, "punch", 14, 0.4],
                    [0.4, "fx", "shockwave_b", "feet", 1.2], [0.4, "bosssound", "impact"]] }
            { name = "standoff", time = 2.0, blend = 0.7, orbit = [150.0, 215.0], dist = 1.4, h = 1.2, look = [4.0, 0.0, 0.3], fov = [70, 85], ev = [[0.0, "shake", 2.0, 2.0]] }
        ]}
        // The Headsman: the execution
        onehand = { color = "255 110 80", shots = [
            { name = "omen", time = 2.8, from = [7.0, 0.0, 0.8], to = [4.8, 0.0, 0.75], look = [0.0, 0.0, 0.5], fov = [60, 50],
              ev = [[0.0, "sound", "toll", 1.0], [0.33, "sound", "toll", 0.8], [0.66, "sound", "toll", 0.7], [0.0, "ring", 0.9, 3.2],
                    [0.0, "fx", "gnoll_spell", "feet", 2.7], [0.0, "shake", 1.5, 2.8]] }
            { name = "rise", time = 2.2, blend = 0.7, from = [0.1, 2.2, 0.5], to = [0.1, 1.5, 0.6], look = [0.0, 0.0, 0.5], fov = [85, 75], roll = [8, 4],
              ev = [[0.0, "reveal", 1.4], [0.0, "sound", "boom", 1.0], [0.0, "sound", "bones", 1.0], [0.0, "fx", "shockwave", "feet", 2.0], [0.0, "punch", 15, 0.45],
                    [0.0, "fx", "sword_impact", "mid", 0.6], [0.0, "shake", 12.0, 1.2]] }
            { name = "roar", time = 2.6, blend = 0.5, from = [1.1, -0.5, 0.95], to = [0.95, -0.35, 0.92], look = [0.0, 0.0, 0.85], fov = [65, 55],
              ev = [[0.0, "anim", "melee_1h_slash"], [0.0, "roar"], [0.0, "title"], [0.35, "sound", "swish", 0.9],
                    [0.45, "fx", "sword_impact", "mid", 0.6], [0.45, "shake", 8.0, 0.6], [0.45, "punch", 12, 0.35]] }
            { name = "judgement", time = 2.1, blend = 0.9, from = [-2.2, 2.2, 2.6], to = [-2.8, 2.8, 3.0], look = [2.5, 0.0, 0.0], fov = [80, 95], roll = [0, -10],
              ev = [[0.0, "sound", "toll", 0.6]] }
        ]}
        // The Twin-Fang Warlord: blood and fire
        dual = { color = "255 60 60", shots = [
            { name = "omen", time = 2.8, orbit = [-70.0, 70.0], dist = 3.0, h = 1.0, look = [0.0, 0.0, 0.3], fov = [70, 60],
              ev = [[0.0, "sound", "rumble", 1.0], [0.0, "fxring", "fireball", 1.3, 6, 2.8], [0.0, "shake", 3.0, 2.8],
                    [0.5, "sound", "riser", 0.9], [0.5, "fxring", "fireball_impact", 1.3, 6, 0.8]] }
            { name = "rise", time = 2.0, blend = 0.6, from = [2.2, 0.0, 0.25], to = [1.4, 0.0, 0.3], look = [0.0, 0.0, 0.5], fov = [95, 75],
              ev = [[0.0, "reveal", 1.5], [0.0, "sound", "boom", 1.0], [0.0, "sound", "explode", 1.0], [0.0, "fx", "fireball_impact", "feet", 1.0], [0.0, "punch", 20, 0.5],
                    [0.0, "fx", "shockwave", "feet", 2.0], [0.0, "shake", 14.0, 1.3]] }
            { name = "roar", time = 2.8, blend = 0.5, from = [1.0, 0.25, 0.88], to = [1.8, 0.45, 0.95], look = [0.0, 0.0, 0.85], fov = [85, 50], roll = [6, -6],
              ev = [[0.0, "anim", "melee_dualwield_slashcombo"], [0.0, "roar"], [0.0, "title"], [0.3, "sound", "swish", 0.9], [0.3, "punch", 10, 0.3],
                    [0.3, "fx", "fireball_impact", "mid", 0.6], [0.6, "sound", "swish", 0.9], [0.6, "punch", 12, 0.35], [0.6, "fx", "fireball_impact", "mid", 0.6], [0.6, "shake", 9.0, 0.6]] }
            { name = "standoff", time = 1.8, blend = 0.6, from = [-0.9, 0.9, 1.25], to = [-1.3, 1.0, 1.4], look = [3.5, 0.0, 0.3], fov = [70, 80], ev = [[0.0, "shake", 2.0, 1.8]] }
        ]}
        // The Frost Golem: the cold takes everything
        frost = { color = "150 220 255", shots = [
            { name = "omen", time = 2.6, from = [4.5, -3.0, 3.2], to = [3.6, -2.2, 2.6], look = [0.0, 0.0, 0.2], fov = [85, 70],
              ev = [[0.0, "sound", "wind", 1.0], [0.0, "sound", "rumble", 0.7], [0.0, "fxring", "dc_dust_burst", 1.5, 5, 2.4],
                    [0.3, "fxring", "frostbolt_impact", 1.0, 6, 1.0], [0.55, "sound", "riser", 0.9], [0.6, "flash", "170 210 255", 0.6], [0.6, "sound", "freeze", 0.9]] }
            { name = "rise", time = 2.4, blend = 0.8, from = [0.8, 0.45, 0.4], to = [2.4, 1.3, 0.9], look = [0.0, 0.0, 0.5], fov = [70, 95], roll = [0, 5],
              ev = [[0.0, "reveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "sound", "shatter", 1.0], [0.0, "fx", "frostbolt_impact", "mid", 1.0], [0.0, "punch", 16, 0.5],
                    [0.0, "fx", "shockwave", "feet", 2.0], [0.0, "shake", 13.0, 1.3]] }
            { name = "roar", time = 3.0, blend = 0.6, orbit = [-50.0, 50.0], dist = 1.1, h = 0.95, look = [0.0, 0.0, 0.85], fov = [70, 52], roll = [-5, 5],
              ev = [[0.0, "anim", "melee_2h_slam"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 11.0, 0.8], [0.45, "punch", 16, 0.45],
                    [0.45, "fxring", "frostbolt_impact", 0.8, 6, 1.0], [0.45, "bosssound", "impact"]] }
            { name = "frostfall", time = 1.6, blend = 0.5, from = [1.6, -1.0, 0.05], to = [1.3, -0.8, 0.08], look = [0.0, 0.0, 1.0], fov = [95, 100],
              ev = [[0.0, "fx", "dc_dust_puff", "feet", 1.5], [0.0, "sound", "wind", 0.6]] }
        ]}
        // The Black Knight: the last of the Fallen Order
        knight = { color = "190 170 255", shots = [
            { name = "omen", time = 3.0, from = [3.0, 1.5, 2.5], to = [2.2, 1.1, 0.9], look = [0.0, 0.0, 0.3], fov = [65, 55],
              ev = [[0.0, "flash", "0 0 0", 1.6], [0.0, "sound", "toll", 1.0], [0.5, "sound", "toll", 0.8], [0.0, "fx", "vorti3", "feet", 3.0],
                    [0.0, "ring", 0.9, 3.2], [0.6, "sound", "riser", 0.9]] }
            { name = "rise", time = 2.2, cut = true, from = [2.4, 0.0, 0.6], to = [2.0, 0.0, 0.62], look = [0.0, 0.0, 0.55], fov = [55, 50],
              ev = [[0.0, "flash", "0 0 0", 0.5], [0.0, "appear"], [0.0, "anim", "melee_blocking"], [0.0, "sound", "armor", 1.0], [0.0, "sound", "boom", 0.8],
                    [0.0, "fx", "shockwave_b", "feet", 1.5], [0.0, "fx", "vorti1", "head", 1.5], [0.0, "shake", 8.0, 1.0]] }
            { name = "roar", time = 2.8, blend = 0.55, from = [1.0, 0.1, 0.93], to = [1.7, 0.15, 0.98], look = [0.0, 0.0, 0.85], fov = [85, 48],
              ev = [[0.0, "anim", "melee_block_attack"], [0.0, "roar"], [0.0, "title"], [0.4, "sound", "clang", 1.0], [0.4, "punch", 14, 0.4],
                    [0.45, "fx", "shockwave", "mid", 1.0], [0.45, "shake", 8.0, 0.6]] }
            { name = "standoff", time = 2.2, blend = 0.8, orbit = [160.0, 215.0], dist = 1.4, h = 1.15, look = [4.0, 0.0, 0.3], fov = [60, 80], roll = [0, -6], ev = [] }
        ]}
        // The Clanker: systems online
        clanker = { color = "255 220 60", shots = [
            { name = "omen", time = 2.4, from = [3.2, -1.8, 1.6], to = [2.6, -1.3, 1.2], look = [0.0, 0.0, 0.4], fov = [75, 65],
              ev = [[0.0, "sound", "power", 1.0], [0.0, "fxring", "fulgor", 0.9, 5, 2.2], [0.25, "flash", "255 245 200", 0.25], [0.25, "sparks", "mid"],
                    [0.5, "flash", "255 245 200", 0.2], [0.5, "sparks", "head"], [0.6, "sound", "riser", 0.9], [0.75, "flash", "255 245 200", 0.2], [0.75, "sparks", "feet"]] }
            { name = "rise", time = 2.0, blend = 0.6, from = [0.55, 0.55, 0.05], to = [0.7, 0.7, 0.1], look = [0.0, 0.0, 1.0], fov = [105, 90], roll = [10, 0],
              ev = [[0.0, "reveal", 1.4], [0.0, "sound", "zap", 1.0], [0.0, "sound", "boom", 1.0], [0.0, "sparks", "mid"], [0.0, "fx", "fulgor", "mid", 1.0], [0.0, "punch", 18, 0.45],
                    [0.0, "fx", "shockwave", "feet", 2.0], [0.0, "shake", 12.0, 1.2]] }
            { name = "roar", time = 2.4, blend = 0.5, from = [1.3, 0.0, 0.95], to = [0.9, 0.0, 0.93], look = [0.0, 0.0, 0.88], fov = [70, 50],
              ev = [[0.0, "anim", "melee_unarmed_smash"], [0.0, "roar"], [0.0, "sound", "servo", 1.0], [0.0, "title"], [0.45, "punch", 15, 0.4],
                    [0.45, "fx", "fulgor", "feet", 1.0], [0.45, "shake", 10.0, 0.7], [0.45, "sparks", "feet"]] }
            { name = "pullout", time = 1.8, blend = 0.55, from = [1.0, 0.3, 0.9], to = [4.4, 1.6, 2.4], look = [0.0, 0.0, 0.5], fov = [60, 100], roll = [0, -8],
              ev = [[0.0, "sound", "swish", 1.0]] }
        ]}
        // (round 46) The Broodmother: something moves in the webs overhead - she drops on a thread, rears up and screams
        broodmother = { color = "170 255 140", shots = [
            { name = "omen", time = 3.0, from = [3.2, 0.9, 0.3], to = [2.6, 0.7, 0.35], look = [0.0, 0.0, 0.6], lookTo = [0.0, 0.0, 3.4], fov = [80, 68],
              ev = [[0.0, "flash", "0 0 0", 1.0], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 2.0, 3.0], [0.2, "sound", "riser", 0.8],
                    [0.3, "fxring", "poison_impact", 1.4, 6, 2.4], [0.55, "sound", "toll", 0.7], [0.75, "fxring", "dc_dust_puff", 0.9, 5, 1.2]] }
            { name = "rise", time = 2.4, blend = 0.4, from = [1.9, -0.7, 0.15], to = [1.6, -0.55, 0.2], look = [0.0, 0.0, 3.0], lookTo = [0.0, 0.0, 0.5], fov = [96, 80],
              ev = [[0.0, "call", "BroodFilmDrop", 1.7], [0.0, "sound", "swish", 0.9], [0.72, "sound", "boom", 1.0], [0.72, "shake", 15.0, 1.3],
                    [0.72, "punch", 20, 0.5], [0.72, "fx", "shockwave", "feet", 1.8], [0.72, "fx", "dc_dust_burst", "feet", 1.6],
                    [0.75, "fxring", "dc_dust_burst", 1.0, 6, 1.4]] }
            { name = "roar", time = 2.8, blend = 0.5, from = [1.5, 0.35, 0.45], to = [1.0, 0.2, 0.55], look = [0.0, 0.0, 0.55], fov = [78, 46], roll = [-5, 5],
              ev = [[0.0, "anim", "screech"], [0.0, "roar"], [0.0, "title"], [0.3, "shake", 9.0, 0.9], [0.3, "punch", 14, 0.45],
                    [0.3, "fxring", "poison_impact", 0.7, 6, 1.0], [0.6, "sound", "riser", 0.6]] }
            { name = "standoff", time = 2.0, blend = 0.7, orbit = [150.0, 215.0], dist = 1.7, h = 1.0, look = [3.0, 0.0, 0.3], fov = [70, 86],
              ev = [[0.0, "shake", 2.0, 2.0], [0.0, "sound", "swish", 0.7]] }
        ]}
        // (round 47) drowned_lich: the room darkens, it rises out of the floor, roars
        drowned_lich = { color = "90 230 210", shots = [
            { name = "omen", time = 3.0, orbit = [-80.0, 40.0], dist = 3.2, h = 0.9, look = [0.0, 0.0, 0.2], fov = [75, 62],
              ev = [[0.0, "flash", "0 0 0", 1.2], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 3.0], [0.0, "fxring", "frostbolt_impact", 1.0, 5, 3.0],
                    [0.0, "ring", 1.0, 3.2], [0.45, "sound", "riser", 1.0], [0.8, "sound", "toll", 0.8]] }
            { name = "rise", time = 2.4, blend = 0.6, from = [1.6, 0.0, 0.08], to = [1.1, 0.0, 0.12], look = [0.0, 0.0, 0.2], lookTo = [0.0, 0.0, 0.85], fov = [100, 78],
              ev = [[0.0, "reveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "fx", "frostbolt_impact", "feet", 1.2], [0.0, "fx", "shockwave", "feet", 2.0],
                    [0.0, "punch", 20, 0.5], [0.0, "shake", 14.0, 1.4], [0.3, "fxring", "frostbolt_impact", 0.8, 6, 1.0]] }
            { name = "roar", time = 3.0, blend = 0.5, from = [1.0, -0.35, 0.95], to = [1.6, -0.5, 1.0], look = [0.0, 0.0, 0.85], fov = [80, 46], roll = [-5, 5],
              ev = [[0.0, "anim", "roar"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 12.0, 0.9], [0.45, "punch", 16, 0.45],
                    [0.45, "fx", "shockwave_b", "feet", 1.2], [0.45, "fx", "frostbolt_impact", "feet", 1.0], [0.45, "bosssound", "impact"], [0.5, "flash", "90 230 210", 0.4]] }
            { name = "standoff", time = 2.2, blend = 0.7, orbit = [155.0, 215.0], dist = 1.5, h = 1.25, look = [4.0, 0.0, 0.3], fov = [64, 84], roll = [0, -8],
              ev = [[0.0, "shake", 3.0, 2.2], [0.0, "sound", "swish", 0.8]] }
        ]}
        // (round 47) frost_witch: the room darkens, it rises out of the floor, roars
        frost_witch = { color = "160 220 255", shots = [
            { name = "omen", time = 3.0, orbit = [-80.0, 40.0], dist = 3.2, h = 0.9, look = [0.0, 0.0, 0.2], fov = [75, 62],
              ev = [[0.0, "flash", "0 0 0", 1.2], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 3.0], [0.0, "fxring", "frostbolt_impact", 1.0, 5, 3.0],
                    [0.0, "ring", 1.0, 3.2], [0.45, "sound", "riser", 1.0], [0.8, "sound", "toll", 0.8]] }
            { name = "rise", time = 2.4, blend = 0.6, from = [1.6, 0.0, 0.08], to = [1.1, 0.0, 0.12], look = [0.0, 0.0, 0.2], lookTo = [0.0, 0.0, 0.85], fov = [100, 78],
              ev = [[0.0, "reveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "fx", "frostbolt_impact", "feet", 1.2], [0.0, "fx", "shockwave", "feet", 2.0],
                    [0.0, "punch", 20, 0.5], [0.0, "shake", 14.0, 1.4], [0.3, "fxring", "frostbolt_impact", 0.8, 6, 1.0]] }
            { name = "roar", time = 3.0, blend = 0.5, from = [1.0, -0.35, 0.95], to = [1.6, -0.5, 1.0], look = [0.0, 0.0, 0.85], fov = [80, 46], roll = [-5, 5],
              ev = [[0.0, "anim", "roar"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 12.0, 0.9], [0.45, "punch", 16, 0.45],
                    [0.45, "fx", "shockwave_b", "feet", 1.2], [0.45, "fx", "frostbolt_impact", "feet", 1.0], [0.45, "bosssound", "impact"], [0.5, "flash", "160 220 255", 0.4]] }
            { name = "standoff", time = 2.2, blend = 0.7, orbit = [155.0, 215.0], dist = 1.5, h = 1.25, look = [4.0, 0.0, 0.3], fov = [64, 84], roll = [0, -8],
              ev = [[0.0, "shake", 3.0, 2.2], [0.0, "sound", "swish", 0.8]] }
        ]}
        // (2026-12-10) the Clockwork Duet: gears grind in the dark, both rise at once, bow - roar (centred between them: Tock's
        // spot before DuetAddPartner moved it aside; Tick appears with it - DuetFilmReveal)
        duet_tock = { color = "255 190 110", shots = [
            { name = "omen", time = 3.0, orbit = [-80.0, 40.0], dist = 3.6, h = 0.9, look = [0.0, 0.0, 0.2], fov = [75, 62],
              ev = [[0.0, "flash", "0 0 0", 1.2], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 3.0], [0.0, "fxring", "fireball_impact", 1.3, 6, 3.0],
                    [0.0, "ring", 1.3, 3.2], [0.4, "sound", "toll", 0.9], [0.9, "sound", "riser", 1.0], [1.6, "sound", "toll", 0.9]] }
            { name = "rise", time = 2.6, blend = 0.6, from = [2.8, 0.0, 0.12], to = [2.2, 0.0, 0.18], look = [0.0, 0.0, 0.2], lookTo = [0.0, 0.0, 0.5], fov = [100, 84],
              ev = [[0.0, "reveal", 1.6], [0.0, "call", "DuetFilmReveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "punch", 20, 0.5], [0.0, "shake", 14.0, 1.4],
                    [0.3, "fxring", "fireball_impact", 1.1, 8, 1.0]] }
            { name = "roar", time = 3.0, blend = 0.5, from = [2.0, -0.4, 0.6], to = [2.6, -0.5, 0.7], look = [0.0, 0.0, 0.55], fov = [82, 60], roll = [-4, 4],
              ev = [[0.0, "anim", "roar"], [0.0, "call", "DuetFilmRoar"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 12.0, 0.9], [0.45, "punch", 16, 0.45],
                    [0.45, "fx", "shockwave_b", "feet", 1.2], [0.45, "bosssound", "impact"], [0.5, "flash", "255 190 110", 0.4]] }
            { name = "standoff", time = 2.2, blend = 0.7, orbit = [155.0, 215.0], dist = 2.4, h = 1.0, look = [3.0, 0.0, 0.3], fov = [70, 88], roll = [0, -8],
              ev = [[0.0, "shake", 3.0, 2.2], [0.0, "sound", "swish", 0.8]] }
        ]}
        // (b1) snowbeast: the room darkens, it rises out of the floor, roars
        snowbeast = { color = "200 235 255", shots = [
            { name = "omen", time = 3.0, orbit = [-80.0, 40.0], dist = 3.2, h = 0.9, look = [0.0, 0.0, 0.2], fov = [75, 62],
              ev = [[0.0, "flash", "0 0 0", 1.2], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 3.0], [0.0, "fxring", "frostbolt_impact", 1.0, 5, 3.0],
                    [0.0, "ring", 1.0, 3.2], [0.45, "sound", "riser", 1.0], [0.8, "sound", "toll", 0.8]] }
            { name = "rise", time = 2.4, blend = 0.6, from = [1.6, 0.0, 0.08], to = [1.1, 0.0, 0.12], look = [0.0, 0.0, 0.2], lookTo = [0.0, 0.0, 0.85], fov = [100, 78],
              ev = [[0.0, "reveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "fx", "frostbolt_impact", "feet", 1.2], [0.0, "fx", "shockwave", "feet", 2.0],
                    [0.0, "punch", 20, 0.5], [0.0, "shake", 14.0, 1.4], [0.3, "fxring", "frostbolt_impact", 0.8, 6, 1.0]] }
            { name = "roar", time = 3.0, blend = 0.5, from = [1.0, -0.35, 0.95], to = [1.6, -0.5, 1.0], look = [0.0, 0.0, 0.85], fov = [80, 46], roll = [-5, 5],
              ev = [[0.0, "anim", "roar"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 12.0, 0.9], [0.45, "punch", 16, 0.45],
                    [0.45, "fx", "shockwave_b", "feet", 1.2], [0.45, "fx", "frostbolt_impact", "feet", 1.0], [0.45, "bosssound", "impact"], [0.5, "flash", "200 235 255", 0.4]] }
            { name = "standoff", time = 2.2, blend = 0.7, orbit = [155.0, 215.0], dist = 1.5, h = 1.25, look = [4.0, 0.0, 0.3], fov = [64, 84], roll = [0, -8],
              ev = [[0.0, "shake", 3.0, 2.2], [0.0, "sound", "swish", 0.8]] }
        ]}
        // (2026-12-22) orc_warchief: war drums, he rises, roars
        orc_warchief = { color = "140 220 90", shots = [
            { name = "omen", time = 3.0, orbit = [-80.0, 40.0], dist = 3.2, h = 0.9, look = [0.0, 0.0, 0.2], fov = [75, 62],
              ev = [[0.0, "flash", "0 0 0", 1.2], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 3.0], [0.0, "fxring", "dc_dust_burst", 1.0, 5, 3.0],
                    [0.0, "ring", 1.0, 3.2], [0.45, "sound", "riser", 1.0], [0.8, "sound", "toll", 0.8]] }
            { name = "rise", time = 2.4, blend = 0.6, from = [1.6, 0.0, 0.08], to = [1.1, 0.0, 0.12], look = [0.0, 0.0, 0.2], lookTo = [0.0, 0.0, 0.85], fov = [100, 78],
              ev = [[0.0, "reveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "fx", "dc_dust_burst", "feet", 1.2], [0.0, "fx", "shockwave", "feet", 2.0],
                    [0.0, "punch", 20, 0.5], [0.0, "shake", 14.0, 1.4], [0.3, "fxring", "dc_dust_burst", 0.8, 6, 1.0]] }
            { name = "roar", time = 3.0, blend = 0.5, from = [1.0, -0.35, 0.95], to = [1.6, -0.5, 1.0], look = [0.0, 0.0, 0.85], fov = [80, 46], roll = [-5, 5],
              ev = [[0.0, "anim", "roar"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 12.0, 0.9], [0.45, "punch", 16, 0.45],
                    [0.45, "fx", "shockwave_b", "feet", 1.2], [0.45, "fx", "dc_dust_burst", "feet", 1.0], [0.45, "bosssound", "impact"], [0.5, "flash", "140 220 90", 0.4]] }
            { name = "standoff", time = 2.2, blend = 0.7, orbit = [155.0, 215.0], dist = 1.5, h = 1.25, look = [4.0, 0.0, 0.3], fov = [64, 84], roll = [0, -8],
              ev = [[0.0, "shake", 3.0, 2.2], [0.0, "sound", "swish", 0.8]] }
        ]}
        // (round 47) ember_wyrm: the room darkens, it rises out of the floor, roars
        ember_wyrm = { color = "255 140 50", shots = [
            { name = "omen", time = 3.0, orbit = [-80.0, 40.0], dist = 3.2, h = 0.9, look = [0.0, 0.0, 0.2], fov = [75, 62],
              ev = [[0.0, "flash", "0 0 0", 1.2], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 3.0], [0.0, "fxring", "fireball_impact", 1.0, 5, 3.0],
                    [0.0, "ring", 1.0, 3.2], [0.45, "sound", "riser", 1.0], [0.8, "sound", "toll", 0.8]] }
            { name = "rise", time = 2.4, blend = 0.6, from = [1.6, 0.0, 0.08], to = [1.1, 0.0, 0.12], look = [0.0, 0.0, 0.2], lookTo = [0.0, 0.0, 0.85], fov = [100, 78],
              ev = [[0.0, "reveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "fx", "fireball_impact", "feet", 1.2], [0.0, "fx", "shockwave", "feet", 2.0],
                    [0.0, "punch", 20, 0.5], [0.0, "shake", 14.0, 1.4], [0.3, "fxring", "fireball_impact", 0.8, 6, 1.0]] }
            { name = "roar", time = 3.0, blend = 0.5, from = [1.0, -0.35, 0.95], to = [1.6, -0.5, 1.0], look = [0.0, 0.0, 0.85], fov = [80, 46], roll = [-5, 5],
              ev = [[0.0, "anim", "roar"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 12.0, 0.9], [0.45, "punch", 16, 0.45],
                    [0.45, "fx", "shockwave_b", "feet", 1.2], [0.45, "fx", "fireball_impact", "feet", 1.0], [0.45, "bosssound", "impact"], [0.5, "flash", "255 140 50", 0.4]] }
            { name = "standoff", time = 2.2, blend = 0.7, orbit = [155.0, 215.0], dist = 1.5, h = 1.25, look = [4.0, 0.0, 0.3], fov = [64, 84], roll = [0, -8],
              ev = [[0.0, "shake", 3.0, 2.2], [0.0, "sound", "swish", 0.8]] }
        ]}
        // (round 47) mimic_king: the room darkens, it rises out of the floor, roars
        mimic_king = { color = "255 205 110", shots = [
            { name = "omen", time = 3.0, orbit = [-80.0, 40.0], dist = 3.2, h = 0.9, look = [0.0, 0.0, 0.2], fov = [75, 62],
              ev = [[0.0, "flash", "0 0 0", 1.2], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 3.0], [0.0, "fxring", "fireball_impact", 1.0, 5, 3.0],
                    [0.0, "ring", 1.0, 3.2], [0.45, "sound", "riser", 1.0], [0.8, "sound", "toll", 0.8]] }
            { name = "rise", time = 2.4, blend = 0.6, from = [1.6, 0.0, 0.08], to = [1.1, 0.0, 0.12], look = [0.0, 0.0, 0.2], lookTo = [0.0, 0.0, 0.85], fov = [100, 78],
              ev = [[0.0, "reveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "fx", "fireball_impact", "feet", 1.2], [0.0, "fx", "shockwave", "feet", 2.0],
                    [0.0, "punch", 20, 0.5], [0.0, "shake", 14.0, 1.4], [0.3, "fxring", "fireball_impact", 0.8, 6, 1.0]] }
            { name = "roar", time = 3.0, blend = 0.5, from = [1.0, -0.35, 0.95], to = [1.6, -0.5, 1.0], look = [0.0, 0.0, 0.85], fov = [80, 46], roll = [-5, 5],
              ev = [[0.0, "anim", "roar"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 12.0, 0.9], [0.45, "punch", 16, 0.45],
                    [0.45, "fx", "shockwave_b", "feet", 1.2], [0.45, "fx", "fireball_impact", "feet", 1.0], [0.45, "bosssound", "impact"], [0.5, "flash", "255 205 110", 0.4]] }
            { name = "standoff", time = 2.2, blend = 0.7, orbit = [155.0, 215.0], dist = 1.5, h = 1.25, look = [4.0, 0.0, 0.3], fov = [64, 84], roll = [0, -8],
              ev = [[0.0, "shake", 3.0, 2.2], [0.0, "sound", "swish", 0.8]] }
        ]}
        // (round 47) hollow_knight: the room darkens, it rises out of the floor, roars
        hollow_knight = { color = "170 130 255", shots = [
            { name = "omen", time = 3.0, orbit = [-80.0, 40.0], dist = 3.2, h = 0.9, look = [0.0, 0.0, 0.2], fov = [75, 62],
              ev = [[0.0, "flash", "0 0 0", 1.2], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 3.0], [0.0, "fxring", "vorti1", 1.0, 5, 3.0],
                    [0.0, "ring", 1.0, 3.2], [0.45, "sound", "riser", 1.0], [0.8, "sound", "toll", 0.8]] }
            { name = "rise", time = 2.4, blend = 0.6, from = [1.6, 0.0, 0.08], to = [1.1, 0.0, 0.12], look = [0.0, 0.0, 0.2], lookTo = [0.0, 0.0, 0.85], fov = [100, 78],
              ev = [[0.0, "reveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "fx", "vorti1", "feet", 1.2], [0.0, "fx", "shockwave", "feet", 2.0],
                    [0.0, "punch", 20, 0.5], [0.0, "shake", 14.0, 1.4], [0.3, "fxring", "vorti1", 0.8, 6, 1.0]] }
            { name = "roar", time = 3.0, blend = 0.5, from = [1.0, -0.35, 0.95], to = [1.6, -0.5, 1.0], look = [0.0, 0.0, 0.85], fov = [80, 46], roll = [-5, 5],
              ev = [[0.0, "anim", "roar"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 12.0, 0.9], [0.45, "punch", 16, 0.45],
                    [0.45, "fx", "shockwave_b", "feet", 1.2], [0.45, "fx", "vorti1", "feet", 1.0], [0.45, "bosssound", "impact"], [0.5, "flash", "170 130 255", 0.4]] }
            { name = "standoff", time = 2.2, blend = 0.7, orbit = [155.0, 215.0], dist = 1.5, h = 1.25, look = [4.0, 0.0, 0.3], fov = [64, 84], roll = [0, -8],
              ev = [[0.0, "shake", 3.0, 2.2], [0.0, "sound", "swish", 0.8]] }
        ]}
        // (round 40) The Demon Lord: the Rift opens - fire round the pentagram, he bursts up out of it, roars
        demon = { color = "255 80 40", shots = [
            { name = "omen", time = 3.0, orbit = [-80.0, 40.0], dist = 3.2, h = 0.9, look = [0.0, 0.0, 0.2], fov = [75, 62],
              ev = [[0.0, "flash", "120 0 0", 1.2], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 4.0, 3.0], [0.0, "fxring", "fireball", 1.0, 5, 3.0],
                    [0.0, "ring", 1.0, 3.2], [0.45, "sound", "riser", 1.0], [0.6, "fxring", "fireball_impact", 0.6, 5, 0.8], [0.8, "sound", "toll", 0.8]] }
            { name = "rise", time = 2.4, blend = 0.6, from = [1.6, 0.0, 0.08], to = [1.1, 0.0, 0.12], look = [0.0, 0.0, 0.2], lookTo = [0.0, 0.0, 0.85], fov = [100, 78],
              ev = [[0.0, "reveal", 1.6], [0.0, "sound", "boom", 1.0], [0.0, "sound", "explode", 1.0], [0.0, "fx", "fireball_impact", "feet", 1.2],
                    [0.0, "fx", "shockwave", "feet", 2.0], [0.0, "punch", 22, 0.55], [0.0, "shake", 16.0, 1.6], [0.3, "fxring", "fireball_impact", 0.8, 6, 1.0]] }
            { name = "roar", time = 3.0, blend = 0.5, from = [1.0, -0.35, 0.95], to = [1.6, -0.5, 1.0], look = [0.0, 0.0, 0.88], fov = [80, 46], roll = [-5, 5],
              ev = [[0.0, "anim", "melee_2h_slam"], [0.0, "roar"], [0.0, "title"], [0.45, "shake", 14.0, 0.9], [0.45, "punch", 18, 0.45],
                    [0.45, "fx", "shockwave_b", "feet", 1.2], [0.45, "fx", "fireball_impact", "feet", 1.0], [0.45, "bosssound", "impact"], [0.5, "flash", "255 90 30", 0.4]] }
            { name = "standoff", time = 2.2, blend = 0.7, orbit = [155.0, 215.0], dist = 1.5, h = 1.25, look = [4.0, 0.0, 0.3], fov = [64, 84], roll = [0, -8],
              ev = [[0.0, "shake", 3.0, 2.2], [0.0, "sound", "swish", 0.8]] }
        ]}
    }
}

DC_Keep("CutsceneSeen", {})     // boss kind -> true once its full entrance has played on this map
DC_Keep("CutsceneBeaten", {})   // (2026-10-18) boss kind -> true once its death film has played on this map
DC_Keep("CutsceneState", null)  // the one playing - kept across a round restart so the next round can clean up after it
DC_Keep("RoundSerial", 0)   // (+1 every round - see the bottom)
DungeonCartoon.CutsceneOn <- false

// -----------------------------------------------------------------------
// Starting one (from StartBoss)
// -----------------------------------------------------------------------
// true: the cutscene stages the boss's rise itself. false: no cutscene (the
// boss rises the normal way) - or another one is already playing, in which
// case this boss simply waits until that one is over.
// (round 39) The Warmup's Tavern tour. Each stop: the camera glides from -> to (world positions) looking at `look`;
// `name` and `line` on screen (the film's title lines). The Tavern's places: the hall and its spawn (dc_tavern_spawn),
// Aton and Vanyarin (dc_npc_farmer_a / b), the Lorekeeper, the achievements board (dc_ach_line_*), the Hall of Heroes
// and its three tables (dc_class_booth, dc_wardrobe_table, dc_achievements_table), the training dummies, the Grapple Yard.
DungeonCartoon.TourCfg <- {
    enabled = true
    lead    = 52.0              // it starts this long before the Warmup ends (it lasts ~43s - round 42: the Bestiary too)
    color   = "255 210 90"
    fov     = [72, 64]          // each stop eases in a little
    stops = [
        { name = "THE TAVERN", line = "Everyone starts here - and comes back here between quests.", time = 4.2,
          from = Vector(4440, 420, 600), to = Vector(4560, 520, 540), look = Vector(5056, 928, 380) }
        { name = "ATON & VANYARIN", line = "The farmers - press E on them for a meal: +25 health when you set out.", time = 4.0,
          from = Vector(4768, 820, 470), to = Vector(4768, 700, 440), look = Vector(4768, 377, 380) }
        { name = "THE LOREKEEPER", line = "Press E on him - he tells this round's quest and the road ahead.", time = 4.0,
          from = Vector(4614, 1200, 470), to = Vector(4614, 1310, 440), look = Vector(4614, 1609, 380) }
        { name = "THE ACHIEVEMENTS BOARD", line = "Every achievement - and how many players have earned it.", time = 4.0,
          from = Vector(5040, 1240, 560), to = Vector(5040, 1380, 548), look = Vector(5040, 1744, 540) }
        { name = "THE HALL OF HEROES", line = "Every class on show - walk among them.", time = 4.2,
          from = Vector(6440, 1024, 640), to = Vector(6600, 1024, 560), look = Vector(7072, 1024, 400) }
        { name = "THE CLASS TABLE", line = "Press E: choose your class (and your order for later rounds).", time = 3.8,
          from = Vector(6800, 1100, 470), to = Vector(6880, 1060, 440), look = Vector(7072, 1024, 370) }
        { name = "THE WARDROBE", line = "Press E: the skins and cosmetics you've earned.", time = 3.6,
          from = Vector(6820, 840, 460), to = Vector(6900, 800, 436), look = Vector(7072, 758, 370) }
        { name = "THE ACHIEVEMENTS TABLE", line = "Press E: every achievement, how to earn it, your progress.", time = 3.6,
          from = Vector(6820, 1210, 460), to = Vector(6900, 1250, 436), look = Vector(7072, 1290, 370) }
        { name = "THE BESTIARY", line = "Press E: every creature you were there to see fall - how it fights, how to beat it.", time = 3.8,
          from = Vector(6010, 560, 470), to = Vector(6090, 525, 440), look = Vector(6291, 482, 380) }   // (round 42 - where the user put it)
        { name = "THE TRAINING DUMMIES", line = "Hit them to test your damage - heal them to test your healing.", time = 3.8,
          from = Vector(7180, 900, 470), to = Vector(7240, 960, 440), look = Vector(7456, 1024, 360) }
        { name = "THE GRAPPLE YARD", line = "Practise the grappling hook before the real climbs.", time = 4.0,
          from = Vector(5456, 2360, 760), to = Vector(5456, 2520, 700), look = Vector(5456, 2944, 560) }
    ]
}

// (2026-10-16 - the user: "cook a better tavern introduction cutscene but have the old one as a backup incase the new one
// fails ... sometimes the cutscene really zooms too much in and its hard to tell what is what without seeing the text ...
// show the wardrobe and achievements from the correct side so you can read the text ... add also missing locations like
// the bestiary, classes overall and the commands area", "show also the overworld that explains how it works from using the
// overworld traveling into the dungeons", "quickly visit the admin room") THE NEW TOUR. Every sign is filmed from the side
// its text reads (a point_worldtext reads looking along its own facing - `face`, the yaw the camera looks), far enough back
// for the whole board (`dist`), looking at a point 24 units in front of it - never into the wall or the table (the old
// stops looked at points on the boards: the camera's wall check started inside them and pulled it to 48 units away - the
// zoom). The world map: the start and the dungeon door of the stage the Warmup leads to (dc_start_<id>, wm<n>_door). The
// map's places are checked first (`checks` - where the generator put them); anything not there, or any error: the old tour
// (TourCfg.stops) instead. !dc tour new|old|play.
// (b1 - the user: the boards "move them to a new section in spawn called information ... we also need to update our intro
// cutscene") the stops name their places (`spot`): MapData's TourSpots, written by the generator where it put them
// (tavern.py) - so a new layout moves the tour with it. Its checks: MapData's TourChecks (the list below if there are none).
DungeonCartoon.TourNewCfg <- {
    fov    = [74, 70]
    lookIn = 24.0        // the point looked at: this far in front of the sign
    checks = [["dc_class_booth", Vector(7072, 1024, 366)], ["dc_wardrobe_table", Vector(7072, 758, 366)],
              ["dc_achievements_table", Vector(7072, 1290, 366)], ["dc_bestiary_table", Vector(6291.3, 482.3, 366)],
              ["dc_class_line_0", Vector(5708, 112, 684)], ["dc_stats_line_0", Vector(4006, 426, 690)],
              ["dc_ach_col_0_0", Vector(4906, 1744, 628)], ["dc_npc_lorekeeper", Vector(4614.4, 1609.6, 320)],
              ["dc_admin_button_0", Vector(8480, 150.4, 400)]]
    stops = [
        { name = "THE TAVERN", line = "Everyone starts here - and comes back here between quests.", time = 4.0, spot = "tavern" }
        { name = "THE LOREKEEPER", line = "Press E on him - he tells this round's quest and the road ahead.", time = 3.2, spot = "lorekeeper" }
        { name = "ATON & VANYARIN", line = "The farmers - press E on them for a meal: +25 health when you set out.", time = 3.2, spot = "farmers" }
        { name = "THE INFORMATION HALL", line = "South of the Tavern: the records, the commands, the classes - and the Bestiary.", time = 3.4, spot = "info" }
        { name = "THE RECORDS", line = "The Tavern's records and the Marathon - the best runs on this server.", time = 3.6, spot = "records" }
        { name = "THE COMMANDS", line = "Type !dc in chat - every command you have, explained here.", time = 3.8, spot = "commands" }
        { name = "THE CLASSES BOARD", line = "How often each class is played - and how often its heroes live to a stage's end.", time = 3.4, spot = "classes" }
        { name = "THE BESTIARY", line = "Press E: every creature you were there to see fall - how it fights, how to beat it.", time = 3.2, spot = "bestiary" }
        { name = "THE HALL OF ACHIEVEMENTS", line = "West of the Tavern: every achievement - and how many players have earned it.", time = 3.6, spot = "achboard" }
        { name = "THE ACHIEVEMENTS TABLE", line = "Press E: every achievement, how to earn it, your progress.", time = 3.0, spot = "achtable" }
        { name = "THE WARDROBE", line = "Press E: the looks you've earned - the Cosmetics table beside it.", time = 3.0, spot = "wardrobe" }
        { name = "THE GRAPPLE YARD", line = "Practise the grappling hook before the real climbs.", time = 3.2, spot = "yard" }
        { name = "THE HALL OF HEROES", line = "Every class on show - walk among them.", time = 3.2, spot = "hall" }
        { name = "THE CLASS TABLE", line = "Press E: choose your class (and your order for later rounds).", time = 3.2, spot = "classtable" }
        { name = "THE TRAINING DUMMIES", line = "Hit them to test your damage - heal them to test your healing.", time = 3.0, spot = "dummies" }
        { name = "THE ADMIN ROOM", line = "Admins only: the stages, the special modes and the map's switches.", time = 3.4, spot = "admin" }
        { name = "THE WORLD MAP", line = "Setting out brings you here - follow your quest's road across the world map.", time = 5.0,
          world = "start" }   // (2026-10-16: the whole area from high up - 5 s)
        { name = "THE DUNGEON DOOR", line = "Every road ends at a door: through it, room after room - holds, traps, a boss - to the vault.", time = 4.2,
          world = "door" }
    ]
}
if (!("style" in DungeonCartoon.TourCfg))
    DungeonCartoon.TourCfg.style <- "new"   // (!dc tour old: the round-39 one)
if (DungeonCartoon.TourCfg.lead == 52.0)
    DungeonCartoon.TourCfg.lead = 70.0      // (the new one lasts ~61 s - it starts 70 s before the Warmup ends; the old ~43 s)

// The stage the Warmup leads to: its world-map start and the dungeon door at the end of its road (the wm<n>_door nearest
// that start) - [start, door] positions, or null (no world map in this map / that stage: Stage 5 - then Stage 1's).
function DungeonCartoon::TourWorld()
{
    local id = "1"
    try { id = DungeonCartoon.StageCfg.stages[DungeonCartoon.JourneyCfg.warmupTo].id } catch (e) {}
    if (["1", "2", "3", "4"].find(id) == null)
        id = "1"
    local st = Entities.FindByName(null, DungeonCartoon.JourneyCfg.startPrefix + id)
    if (st == null)
        st = Entities.FindByName(null, DungeonCartoon.JourneyCfg.startPrefix + "1")
    if (st == null)
        return null
    local s = st.GetOrigin()
    local door = null, best = 1.0e12
    foreach (n in ["wm0_door", "wm1_door", "wm2_door", "wm3_door"])
    {
        local e = Entities.FindByName(null, n)
        if (e == null)
            continue
        local d = (e.GetOrigin() - s).LengthSqr()
        if (d < best)
        {
            best = d
            door = e.GetOrigin()
        }
    }
    return (door == null) ? null : [s, door]
}

// A stop's [from, to, look] in the world: given (from / to / look), a sign (at / face / dist / h) or the world map (world =
// "start" / "door"). null: it can't be placed (that stop is left out).
function DungeonCartoon::TourPlace(st)
{
    local c = DungeonCartoon.TourNewCfg
    if ("spot" in st)
    {
        // (b1) its place from MapData's TourSpots - none there: left out
        if (!("TourSpots" in DungeonCartoon) || !(st.spot in DungeonCartoon.TourSpots))
            return null
        local m = {}
        foreach (k, v in st)
            m.rawset(k, v)
        foreach (k, v in DungeonCartoon.TourSpots[st.spot])
            m.rawset(k, v)
        m.rawdelete("spot")
        return DungeonCartoon.TourPlace(m)
    }
    if ("from" in st)
        return [st.from, st.to, st.look]
    if ("at" in st)
    {
        local a = st.face * 0.01745329
        local f = Vector(cos(a), sin(a), 0)   // (the way the camera looks - the way the text reads)
        local r = Vector(f.y, -f.x, 0)
        local up = Vector(0, 0, st.h)
        local look = st.at - f * (("lookIn" in st) ? st.lookIn : c.lookIn)
        return [st.at - f * (st.dist * 1.18) + r * (st.dist * 0.12) + up + Vector(0, 0, 20), st.at - f * st.dist + up, look]
    }
    if ("world" in st)
    {
        local w = DungeonCartoon.TourWorld()
        if (w == null)
            return null
        local d = w[1] - w[0]
        d = Vector(d.x, d.y, 0)
        if (d.Length() < 100.0)
            return null
        d.Norm()
        local r = Vector(d.y, -d.x, 0)
        if (st.world == "start")
        {
            // (2026-10-16 - the user: "a larger view of the whole area") high over the world map's middle, pulling back and
            // rising - from ~1500 to ~2700 up (its sky: 8200, the ground ~4000) - looking over the hub down the stage's road
            local hub = DungeonCartoon.WorldHub()
            if (hub == null)
                hub = w[0]
            return [hub - d * 1500.0 + r * 300.0 + Vector(0, 0, 1500), hub - d * 2600.0 + r * 600.0 + Vector(0, 0, 2700), hub + d * 300.0 + Vector(0, 0, 40)]
        }
        return [w[1] - d * 950.0 + r * 160.0 + Vector(0, 0, 300), w[1] - d * 650.0 + Vector(0, 0, 220), w[1] - d * 80.0 + Vector(0, 0, 30)]
    }
    return null
}

// The new tour's shots - null: the map isn't as it expects (a place missing / moved) - the old tour then.
function DungeonCartoon::TourNewShots()
{
    local c = DungeonCartoon.TourNewCfg
    foreach (ck in (("TourChecks" in DungeonCartoon) ? DungeonCartoon.TourChecks : c.checks))
    {
        local e = Entities.FindByName(null, ck[0])
        if (e == null || (e.GetOrigin() - ck[1]).Length() > 64.0)
        {
            printl("[DC] tour: " + ck[0] + ((e == null) ? " missing" : " moved") + " - the old tour instead")
            return null
        }
    }
    local shots = []
    foreach (k, st in c.stops)
    {
        local p = DungeonCartoon.TourPlace(st)
        if (p == null)
        {
            printl("[DC] tour: '" + st.name + "' left out (not in this map)")
            continue
        }
        shots.append({ name = "tour_" + k, time = st.time, wfrom = p[0], wto = p[1], wlook = p[2], fov = c.fov,
                       ev = [[0.06, "caption", st.name, st.line]] })
    }
    return (shots.len() >= 3) ? shots : null
}


// (round 40) STAGE 5's INVASION - the user: "instead of going somewhere on the world map we get invaded where a
// cutscene appears of the demon lord appearing in the skybox teleporting us to his realm". When Stage 5's lobby ends
// (Journey.nut JourneyLobbyEnd) everyone watches: over the world map the sky darkens and tears open, the Demon Lord
// rises in it - a giant (InvasionCfg.scale) - roars, and pulls them in; the screen goes dark. `after`: then the humans
// are sent into his realm. Its shots are placed round the world map's middle (the hub - its dc_start_<n> spots).
DungeonCartoon.InvasionCfg <- {
    enabled = true
    scale   = 9.0                           // the giant in the sky
    giant   = Vector(0.0, 2300.0, 250.0)    // where he stands: from the hub - x / y across, z up (his feet)
    look    = Vector(0.0, 2300.0, 1300.0)   // what the camera looks at (his chest)
    // (round 40c - the user: "add some fire that appears in the skybox etc burning the world up")
    skyFire   = { count = 26, every = 0.3, height = [1500.0, 2600.0], spread = 2600.0, scale = [3.0, 6.0], life = 14.0 }   // red glows across the sky
    fireRain  = { every = 0.35, each = 2, spread = 1900.0, height = 2000.0 }                                               // fireballs falling all film long
    burn      = { count = 18, every = 0.45, spread = 1900.0, particle = "fuego_area", life = 13.0 }                         // the world catching fire
}

PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = DungeonCartoon.InvasionCfg.burn.particle })   // (round 40c)

// The world map's middle: where the stages set out from (their dc_start_<n> spots) - null: none in this map.
function DungeonCartoon::WorldHub()
{
    local sum = Vector(0, 0, 0), n = 0
    foreach (id in ["1", "2", "3", "4"])
    {
        local e = Entities.FindByName(null, DungeonCartoon.JourneyCfg.startPrefix + id)
        if (e != null)
        {
            sum = sum + e.GetOrigin()
            n++
        }
    }
    return (n > 0) ? sum * (1.0 / n) : null
}

function DungeonCartoon::DemonInvasion(after)
{
    local cfg = DungeonCartoon.CutsceneCfg
    local ic  = DungeonCartoon.InvasionCfg
    if (!ic.enabled || !cfg.enabled || DungeonCartoon.CutsceneState != null)
        return false
    local hub = DungeonCartoon.WorldHub()
    if (hub == null)
        return false
    foreach (idx, d in DungeonCartoon.Players)
        if (("menu" in d) && d.player != null && d.player.IsValid() && DungeonCartoon.MenuOpenFor(d.player))
            DungeonCartoon.ClassMenuClose(d)
    local anchor = SpawnEntityFromTable("info_target", { origin = hub, targetname = "dc_tour_anchor" })
    if (anchor == null)
        return false
    local giant = SpawnEntityFromTable("prop_dynamic_override", { origin = hub + ic.giant, angles = Vector(0, 270, 0), solid = 0, disableshadows = 1,
        model = DungeonCartoon.BossTypes.demon.model, targetname = "dc_invasion_giant" })
    if (giant != null)
    {
        try { giant.SetModelScale(ic.scale, 0.0) } catch (e) {}
        giant.AcceptInput("SetAnimation", "melee_unarmed_idle", null, null)
        giant.DisableDraw()
    }
    local look = hub + ic.look
    local shots = [
        { name = "inv_sky", time = 3.2, wfrom = hub + Vector(-600, -900, 250), wto = hub + Vector(-420, -700, 330), wlook = hub + Vector(0, 1500, 900), fov = [80, 70],
          ev = [[0.0, "sound", "rumble", 1.0], [0.0, "shake", 3.0, 3.2], [0.06, "caption", "THE SKY TEARS OPEN", "Something is coming through..."],
                [0.1, "call", "DemonSkyFire"], [0.3, "flash", "90 0 0", 1.2], [0.55, "sound", "riser", 1.0]] }
        // (round 40c) the sky on fire, fire falling, the world burning
        { name = "inv_burn", time = 3.4, wfrom = hub + Vector(900, -1400, 1500), wto = hub + Vector(500, -900, 1100), wlook = hub + Vector(0, 300, 0), fov = [85, 75],
          ev = [[0.0, "sound", "boom", 1.0], [0.0, "shake", 6.0, 3.4], [0.04, "caption", "THE WORLD BURNS", "Fire falls from a burning sky..."],
                [0.0, "call", "DemonWorldBurn"], [0.3, "flash", "255 70 20", 0.4], [0.45, "sound", "explode", 1.0], [0.7, "sound", "explode", 1.0]] }
        { name = "inv_giant", time = 4.2, wfrom = hub + Vector(-300, -600, 300), wto = hub + Vector(-200, -320, 520), wlook = look, fov = [70, 58],
          ev = [[0.0, "call", "DemonInvasionShow"], [0.0, "flash", "255 90 30", 0.6], [0.0, "sound", "boom", 1.0], [0.0, "shake", 12.0, 1.6],
                [0.05, "caption", "THE DEMON LORD", "\"Your seals are broken. Come - see my realm.\""], [0.35, "sound", "gong", 1.0],
                [0.4, "call", "DemonInvasionRoar"], [0.45, "shake", 14.0, 1.2]] }
        { name = "inv_pull", time = 2.8, wfrom = hub + Vector(-200, -320, 520), wto = hub + Vector(0, 900, 900), wlook = look, fov = [58, 95],
          ev = [[0.0, "sound", "whoosh", 1.0], [0.0, "shake", 8.0, 2.8], [0.06, "caption", "PULLED INTO THE RIFT", "Into his realm..."],
                [0.72, "flash", "0 0 0", 1.4], [0.75, "sound", "boom", 1.0]] }
    ]
    local s = { kind = "tour", tour = true, shots = shots, h = anchor, yaw = 0.0, dead = false, bt = { height = 100.0, scale = 1.0 }, giant = giant }
    DungeonCartoon.CutsceneStart(s, "tour", function() {
        if (giant != null && giant.IsValid())
            giant.Kill()
        after()
    })
    return true
}

// (round 40) STAGE 5's END - the user: "the cutscene to pan out to the world map again and you seeing it fall apart and
// then the world / screen fully darkens and the stage ends". Over the world map: quakes, fire raining from a red sky,
// explosions across it - the camera pulls up and away - the screen goes black. `after`: the end (StageNuke).
function DungeonCartoon::DemonCollapse(after)
{
    local cfg = DungeonCartoon.CutsceneCfg
    if (!cfg.enabled || DungeonCartoon.CutsceneState != null)
        return false
    local hub = DungeonCartoon.WorldHub()
    if (hub == null)
        return false
    foreach (idx, d in DungeonCartoon.Players)
        if (("menu" in d) && d.player != null && d.player.IsValid() && DungeonCartoon.MenuOpenFor(d.player))
            DungeonCartoon.ClassMenuClose(d)
    local anchor = SpawnEntityFromTable("info_target", { origin = hub, targetname = "dc_tour_anchor" })
    if (anchor == null)
        return false
    local shots = [
        { name = "fall_quake", time = 3.4, wfrom = hub + Vector(-700, -900, 380), wto = hub + Vector(-600, -700, 520), wlook = hub + Vector(0, 300, 0), fov = [75, 68],
          ev = [[0.0, "flash", "120 0 0", 1.0], [0.0, "sound", "rumble", 1.0], [0.0, "shake", 10.0, 3.4], [0.04, "caption", "THE RIFT COLLAPSES", "...and it is tearing the world apart with it"],
                [0.1, "call", "DemonCollapseBurst"], [0.45, "sound", "explode", 1.0], [0.5, "call", "DemonCollapseBurst"], [0.8, "call", "DemonCollapseBurst"]] }
        { name = "fall_rain", time = 3.6, wfrom = hub + Vector(-400, 600, 700), wto = hub + Vector(200, 900, 900), wlook = hub + Vector(0, 0, 0), fov = [70, 80],
          ev = [[0.0, "sound", "boom", 1.0], [0.0, "shake", 14.0, 1.5], [0.05, "caption", "THE WORLD FALLS APART", ""], [0.0, "call", "DemonCollapseRain"],
                [0.35, "call", "DemonCollapseRain"], [0.4, "sound", "explode", 1.0], [0.7, "call", "DemonCollapseRain"], [0.75, "flash", "255 80 30", 0.5]] }
        { name = "fall_away", time = 4.0, wfrom = hub + Vector(0, -600, 1200), wto = hub + Vector(0, -1800, 3400), wlook = hub, fov = [80, 100],
          ev = [[0.0, "sound", "rumble", 1.0], [0.0, "call", "DemonCollapseBurst"], [0.04, "caption", "THE INFERNAL RIFT IS WON", "The Demon Lord is no more - and nothing will ever be the same."],
                [0.3, "call", "DemonCollapseRain"], [0.55, "flash", "0 0 0", 2.2], [0.6, "sound", "boom", 1.0]] }
    ]
    local s = { kind = "tour", tour = true, shots = shots, h = anchor, yaw = 0.0, dead = false, bt = { height = 100.0, scale = 1.0 }, hub = hub }
    DungeonCartoon.CutsceneStart(s, "tour", function() {
        DungeonCartoon.CutsceneFade("0 0 0", 2.0)   // (the screen fully dark - then the end)
        after()
    })
    return true
}

// (the collapse's events) explosions across the world map...
function DungeonCartoon::DemonCollapseBurst(cs, ev)
{
    local hub = cs.boss.hub
    for (local k = 0; k < 5; k++)
    {
        local at = hub + Vector(RandomFloat(-1800.0, 1800.0), RandomFloat(-1800.0, 1800.0), RandomFloat(0.0, 200.0))
        DungeonCartoon.Fx(at, "fireball_impact", 1.5)
        DungeonCartoon.Fx(at, "shockwave", 1.5)
    }
}

// ...and fire raining out of a red sky
function DungeonCartoon::DemonCollapseRain(cs, ev)
{
    local hub = cs.boss.hub
    for (local k = 0; k < 6; k++)
    {
        local to = hub + Vector(RandomFloat(-1600.0, 1600.0), RandomFloat(-1600.0, 1600.0), 0.0)
        local from = to + Vector(RandomFloat(-400.0, 400.0), RandomFloat(-400.0, 400.0), 1800.0)
        DungeonCartoon.BossMissileFx(from, to, "255 90 30")
    }
}

// a falling fireball for a film (no boss, no damage): a glow flying from -> to, bursting there
function DungeonCartoon::BossMissileFx(from, to, color)
{
    local g = DungeonCartoon.BossGlow(from, color, 1.4, 3.0, 255)
    if (g == null)
        return
    local T = (to - from).Length() / 1500.0
    DungeonCartoon.RunOverTime(from, T + 0.3, { g = g, from = from, to = to, T = T }, function(v) {
        local k = (Time() - v.started) / v.T
        if (k >= 1.0 || !v.g.IsValid())
        {
            if (v.g.IsValid())
                v.g.Kill()
            DungeonCartoon.Fx(v.to + Vector(0, 0, 10), "fireball_impact", 1.0)
            return false
        }
        v.g.SetAbsOrigin(v.from + (v.to - v.from) * k)
        return true
    })
}

// (round 40c - the invasion's events) the sky catches fire: red glows spreading across it, and fireballs fall all film long
function DungeonCartoon::DemonSkyFire(cs, ev)
{
    local ic = DungeonCartoon.InvasionCfg
    local hub = DungeonCartoon.WorldHub()
    if (hub == null)
        return
    local sf = ic.skyFire, fr = ic.fireRain
    DungeonCartoon.RunOverTime(hub, sf.life, { hub = hub, sf = sf, fr = fr, n = 0, at = 0.0, rainAt = 0.0 }, function(v) {
        if (DungeonCartoon.CutsceneState == null)
            return false
        local now = Time()
        if (v.n < v.sf.count && now >= v.at)
        {
            v.at = now + v.sf.every
            v.n++
            // (outward from the tear as it goes: the fire spreads across the sky)
            local r = v.sf.spread * (0.25 + 0.75 * v.n / v.sf.count)
            local a = RandomFloat(0.0, 6.2832)
            local at = v.hub + Vector(cos(a) * r, 2300.0 + sin(a) * r * 0.6, RandomFloat(v.sf.height[0], v.sf.height[1]))
            DungeonCartoon.BossGlow(at, (RandomInt(0, 2) == 0) ? "255 60 10" : "255 130 30", RandomFloat(v.sf.scale[0], v.sf.scale[1]), v.sf.life - (now - v.started), 230)
            if (v.n % 3 == 0)
                DungeonCartoon.Fx(at, "fireball_impact", 1.2)
        }
        if (now >= v.rainAt)
        {
            v.rainAt = now + v.fr.every
            for (local k = 0; k < v.fr.each; k++)
            {
                local to = v.hub + Vector(RandomFloat(-v.fr.spread, v.fr.spread), RandomFloat(-v.fr.spread, v.fr.spread), 0.0)
                DungeonCartoon.BossMissileFx(to + Vector(RandomFloat(-500.0, 500.0), RandomFloat(-500.0, 500.0), v.fr.height), to, "255 90 30")
            }
        }
        return true
    })
}

// ...and the world map catches fire where it lands: burning patches spreading across it
function DungeonCartoon::DemonWorldBurn(cs, ev)
{
    local ic = DungeonCartoon.InvasionCfg
    local hub = DungeonCartoon.WorldHub()
    if (hub == null)
        return
    local b = ic.burn
    DungeonCartoon.RunOverTime(hub, b.count * b.every + 1.0, { hub = hub, b = b, n = 0, at = 0.0 }, function(v) {
        if (DungeonCartoon.CutsceneState == null || v.n >= v.b.count)
            return false
        if (Time() < v.at)
            return true
        v.at = Time() + v.b.every
        v.n++
        local r = v.b.spread * (0.2 + 0.8 * v.n / v.b.count)
        local a = RandomFloat(0.0, 6.2832)
        local at = v.hub + Vector(cos(a) * r, sin(a) * r, 8.0)
        local left = v.b.life - (Time() - v.started)
        DungeonCartoon.FxTimed(at, v.b.particle, left - 1.0, left)
        DungeonCartoon.BossGlow(at + Vector(0, 0, 60), "255 90 20", 2.2, left, 200)
        DungeonCartoon.Fx(at, "fireball_impact", 1.0)
        return true
    })
}

// (the invasion's events) the giant appears in the sky - fire bursting round him...
function DungeonCartoon::DemonInvasionShow(cs, ev)
{
    local g = ("giant" in cs.boss) ? cs.boss.giant : null
    if (g == null || !g.IsValid())
        return
    g.EnableDraw()
    local at = g.GetOrigin()
    foreach (o in [Vector(0, 0, 400), Vector(-500, 0, 900), Vector(500, 0, 900), Vector(0, 0, 1400)])
        DungeonCartoon.Fx(at + o, "fireball_impact", 1.5)
}

// ...and roars
function DungeonCartoon::DemonInvasionRoar(cs, ev)
{
    local g = ("giant" in cs.boss) ? cs.boss.giant : null
    if (g == null || !g.IsValid())
        return
    g.AcceptInput("SetAnimation", "melee_2h_slam", null, null)
    DungeonCartoon.CutsceneSound(DungeonCartoon.BossSoundSets.demon.roar, 1.0)
    DungeonCartoon.Fx(g.GetOrigin() + Vector(0, 0, 200), "shockwave", 2.0)
}

// (round 39) The Warmup's Tavern tour - everyone watches. False: it can't play now (off, another film on).
// (2026-10-16) the new one (TourNewShots) unless !dc tour old - or it can't be made: then the round-39 one (TourCfg.stops)
function DungeonCartoon::TavernTour()
{
    local cfg = DungeonCartoon.CutsceneCfg
    local tc  = DungeonCartoon.TourCfg
    if (!tc.enabled || !cfg.enabled || DungeonCartoon.CutsceneState != null)
        return false
    // (anyone in a menu is closed out of it first - the film takes their screen)
    foreach (idx, d in DungeonCartoon.Players)
        if (("menu" in d) && d.player != null && d.player.IsValid() && DungeonCartoon.MenuOpenFor(d.player))
            DungeonCartoon.ClassMenuClose(d)
    local shots = null
    if (!("style" in tc) || tc.style != "old")
    {
        try { shots = DungeonCartoon.TourNewShots() }
        catch (e) { printl("[DC] tour: the new one failed (" + e + ") - the old one instead"); shots = null }
    }
    if (shots == null)
    {
        shots = []
        foreach (k, st in tc.stops)
            shots.append({ name = "tour_" + k, time = st.time, wfrom = st.from, wto = st.to, wlook = st.look, fov = tc.fov,
                           ev = [[0.06, "caption", st.name, st.line]] })
    }
    local anchor = SpawnEntityFromTable("info_target", { origin = shots[0].wlook, targetname = "dc_tour_anchor" })
    if (anchor == null)
        return false
    local s = { kind = "tour", tour = true, shots = shots, h = anchor, yaw = 0.0, dead = false, bt = { height = 100.0, scale = 1.0 } }
    // (2026-10-16 - the user: "a larger view of the whole area") the draw distance (far_z) lifted while the tour plays - its
    // world map is seen from far above; the setting back when it ends (however it ends - and every round start anyway)
    local fz = ("FarZCfg" in DungeonCartoon) && DungeonCartoon.FarZCfg.farz > 0
    if (fz)
        DungeonCartoon.ApplyFarZ(-1)
    DungeonCartoon.CutsceneStart(s, "tour", function() { if (fz) DungeonCartoon.ApplyFarZ() })
    return true
}

function DungeonCartoon::CutsceneFor(s)
{
    local cfg = DungeonCartoon.CutsceneCfg
    if (!cfg.enabled || !(s.kind in cfg.films))
        return false
    local cs = DungeonCartoon.CutsceneState
    if (cs != null && DungeonCartoon.CutsceneOn)
    {
        DungeonCartoon.CutsceneHoldBoss(s, cs.end)
        return false
    }
    local mode = (s.kind in DungeonCartoon.CutsceneSeen) ? cfg.replay : "full"
    if (mode != "full" && mode != "short")
        return false
    DungeonCartoon.CutsceneSeen[s.kind] <- true
    DungeonCartoon.CutsceneStart(s, mode)
    return true
}

// The shots of a boss's film in this mode.
function DungeonCartoon::CutsceneShots(kind, mode)
{
    local cfg  = DungeonCartoon.CutsceneCfg
    local film = cfg.films[kind].shots
    if (mode == "full")
        return film
    local out = []
    foreach (sh in film)
    {
        if (cfg.shortShots.find(sh.name) == null)
            continue
        local c = clone sh
        c.time = sh.time * cfg.shortPace
        out.append(c)
    }
    return (out.len() > 0) ? out : film
}

// The boss stands still (and can't be hurt) until `until`.
function DungeonCartoon::CutsceneHoldBoss(s, until)
{
    s.introEnd    = until + 0.1
    s.invulnUntil = until + 0.1
    s.nextActionAt = until + DungeonCartoon.CutsceneCfg.fightDelay
    s.nextFarAt   = until + DungeonCartoon.BossCfg.far.every[0]
}

// (round 26) A boss's fall, filmed (BossDie - the header): false = it has none, or it can't play now (another boss is
// still fighting, a cutscene is already on). `after` runs when it's over, however it ends.
function DungeonCartoon::CutsceneDeath(s, after)
{
    local cfg = DungeonCartoon.CutsceneCfg
    if (!cfg.enabled || !(s.kind in cfg.deathFilms) || DungeonCartoon.CutsceneState != null || s.h == null || !s.h.IsValid())
        return false
    foreach (idx, b in DungeonCartoon.Bosses)
        if (b != s && !b.dead && b.h != null && b.h.IsValid())
            return false
    // (2026-10-18) the first time this kind falls on this map: the whole film; after that deathReplay's
    local cut = (s.kind in DungeonCartoon.CutsceneBeaten) ? cfg.deathReplay : "full"
    if (cut != "full" && cut != "short")
        return false
    DungeonCartoon.CutsceneBeaten[s.kind] <- true
    DungeonCartoon.CutsceneStart(s, "death", after, cut)
    return true
}

// (2026-10-18) A death film's shots ("full" / "short" - CutsceneCfg.deathReplay), the way-on shot last if `way`. The
// short one: only the shots with one of deathKeep's events (the fall, the fade away, the way on - so the death itself is
// never cut); deathCarry's events of the shots cut (its music, the white flash) start the first one kept. Every shot is
// deathPace of its length, its events at the same seconds into it where they still fit (the thud still lands with the
// body), else just before its end; a dissolve is still over inside its shot.
function DungeonCartoon::CutsceneDeathShots(kind, cut, way)
{
    local cfg  = DungeonCartoon.CutsceneCfg
    local film = clone cfg.deathFilms[kind].shots
    if (way)
        film.append(cfg.wayShot)
    if (cut != "short")
        return film
    local pace  = (cfg.deathPace > 0.05) ? cfg.deathPace : 1.0
    local carry = []
    local kept  = []
    foreach (sh in film)
    {
        local keep = false
        foreach (ev in sh.ev)
            if (cfg.deathKeep.find(ev[1]) != null)
                keep = true
        if (keep)
        {
            kept.append(sh)
            continue
        }
        foreach (ev in sh.ev)
            if (cfg.deathCarry.find(ev[1]) != null)
            {
                local c = clone ev
                c[0] = 0.0
                carry.append(c)
            }
    }
    if (kept.len() == 0)
        return film
    local out = []
    foreach (i, sh in kept)
    {
        local c = clone sh
        c.time = sh.time * pace
        c.ev = (i == 0) ? clone carry : []
        foreach (ev in sh.ev)
        {
            local e  = clone ev
            local at = ev[0] / pace
            if (at > 0.9)
                at = (ev[0] > 0.9) ? ev[0] : 0.9
            e[0] = at
            if (ev[1] == "dissolve")
            {
                local room = c.time * (1.0 - at) - 0.05
                if (e[2] > room)
                    e[2] = (room > 0.3) ? room : 0.3
            }
            c.ev.append(e)
        }
        out.append(c)
    }
    return out
}

// Where a death film's last shot looks: the golden arrow's place over the room's way on (null: none).
function DungeonCartoon::CutsceneWayPos(s)
{
    if (!("room" in s))
        return null
    local spot = Entities.FindByName(null, "dc_room_" + s.room + "_way")
    if (spot == null)
        spot = Entities.FindByName(null, "dc_room_" + s.room + "_out")
    return (spot == null) ? null : spot.GetOrigin() + Vector(0, 0, DungeonCartoon.JourneyCfg.waypoint.height)
}

function DungeonCartoon::CutsceneStart(s, mode, after = null, cut = "full")
{
    local cfg = DungeonCartoon.CutsceneCfg
    local now = Time()
    local death = mode == "death"
    local tour  = mode == "tour"   // (round 39: the Tavern tour - no boss)
    local wayPos = death ? DungeonCartoon.CutsceneWayPos(s) : null
    // (a death film: its whole film or its short one - cut, CutsceneDeath - the way on last)
    local shots = death ? DungeonCartoon.CutsceneDeathShots(s.kind, cut, wayPos != null) : (tour ? s.shots : DungeonCartoon.CutsceneShots(s.kind, mode))
    local total = 0.0
    foreach (sh in shots)
        total += sh.time

    local cs = {
        boss = s, kind = s.kind, mode = mode, shots = shots, pts = []
        started = now, end = now + total, hardEnd = now + (tour ? total + 2.0 : cfg.maxTime)
        shot = -1, shotStart = now, shotEnd = now, done = {}
        serial = DungeonCartoon.RoundSerial, viewers = {}, scanAt = 0.0, lockAt = 0.0
        feet = s.h.GetOrigin(), yaw = s.yaw
        size = s.bt.height * s.bt.scale
        film = ("filmScale" in s.bt) ? s.bt.filmScale : 1.0 // wide bosses: camera distances (not heights or look points) times this
        color = death ? cfg.deathFilms[s.kind].color : (tour ? DungeonCartoon.TourCfg.color : cfg.films[s.kind].color)
        revealed = death || tour, overlay = null, director = null
        death = death, after = after, wayPos = wayPos, wayRoom = ("room" in s) ? s.room : null, cut = cut
        cam = null, snap = false, snapped = false // the gliding camera (CutsceneGlide)
        zoom = null, zoomQ = []                    // the zoom being eased through, and what comes next (CutsceneZoomStep)
    }
    if (cs.size < 120.0)
        cs.size = 120.0
    foreach (i, sh in shots)
        cs.pts.append(DungeonCartoon.CutscenePlace(cs, i, sh))

    DungeonCartoon.CutsceneState = cs
    DungeonCartoon.CutsceneOn    = true

    // The boss: hidden and tiny until it's revealed, and still until it's over. (A death film: he's there, falling.)
    if (tour)
        DungeonCartoon.CutsceneFade("0 0 0", cfg.fadeIn)
    else if (!death)
    {
        DungeonCartoon.CutsceneHoldBoss(s, cs.end)
        s.h.DisableDraw()
        DungeonCartoon.BossSetScale(s, 0.15, 0.0)
        DungeonCartoon.CutsceneFade("0 0 0", cfg.fadeIn)
    }
    cs.overlay = null   // (round 42: the bars go on each viewer's own screen - CutsceneAddViewer)

    cs.director = SpawnEntityFromTable("info_target", { targetname = "dc_cutscene_director" })
    cs.director.ValidateScriptScope()
    cs.director.GetScriptScope().Think <- DungeonCartoon.CutsceneThink
    AddThinkToEnt(cs.director, "Think")

    DungeonCartoon.CutsceneNextShot(cs, now)
    DungeonCartoon.CutsceneScan(cs, now)
    if (!death && !tour && ("MusicBoss" in DungeonCartoon))
        DungeonCartoon.MusicBoss(s) // its music starts with its film (Music.nut)
}

// A point in the boss's frame ([forward, right, up] x its height) in the world.
// cam = true for camera positions: the flat distance is also multiplied by the boss's filmScale
// (BossTypes.<kind>.filmScale, e.g. the Broodmother is far wider than she is tall).
function DungeonCartoon::CutsceneAt(cs, v, cam = false)
{
    local f = Vector(cos(cs.yaw * 0.01745329), sin(cs.yaw * 0.01745329), 0)
    local r = Vector(f.y, -f.x, 0)
    local k = (cam && ("film" in cs)) ? cs.film : 1.0
    return cs.feet + f * (v[0] * cs.size * k) + r * (v[1] * cs.size * k) + Vector(0, 0, v[2] * cs.size)
}

// Shot i's camera: [from, to, look, lookTo] in the world - or, for an orbit,
// [null, null, look, lookTo, how much the circle is pulled in (walls)].
function DungeonCartoon::CutscenePlace(cs, i, sh)
{
    // (round 39: a tour stop - world positions, pulled in off walls)
    if ("wfrom" in sh)
        return [DungeonCartoon.CutsceneClear(cs, sh.wlook, sh.wfrom), DungeonCartoon.CutsceneClear(cs, sh.wlook, sh.wto), sh.wlook, sh.wlook, 1.0]
    // (a death film's last shot: the way on - from the arena's side of it, looking at where the arrow appears)
    if (("way" in sh) && cs.wayPos != null)
    {
        local look = cs.wayPos
        local d = cs.feet - look
        d = Vector(d.x, d.y, 0)
        if (d.Length() < 1.0)
            d = Vector(1, 0, 0)
        d.Norm()
        local from = DungeonCartoon.CutsceneClear(cs, look, look + d * sh.dist + Vector(0, 0, sh.h))
        local to   = DungeonCartoon.CutsceneClear(cs, look, look + d * (sh.dist * 0.75) + Vector(0, 0, sh.h * 0.7))
        return [from, to, look - Vector(0, 0, 20), look, 1.0]
    }
    local look   = DungeonCartoon.CutsceneAt(cs, sh.look)
    local lookTo = ("lookTo" in sh) ? DungeonCartoon.CutsceneAt(cs, sh.lookTo) : look

    // a camera the map placed for this shot
    local mapCam = Entities.FindByName(null, DungeonCartoon.CutsceneCfg.camPrefix + cs.kind + "_" + (i + 1))
    if (mapCam != null)
    {
        local from = mapCam.GetOrigin()
        return [from, from + (look - from) * 0.12, look, lookTo, 1.0]
    }
    if ("orbit" in sh)
    {
        // as far out as the whole circle allows
        local k = 1.0
        for (local j = 0; j <= 4; j++)
        {
            local a = sh.orbit[0] + (sh.orbit[1] - sh.orbit[0]) * j / 4.0
            local p = DungeonCartoon.CutsceneOrbitPoint(cs, sh, a, 1.0)
            local c = DungeonCartoon.CutsceneClear(cs, look, p)
            local l = (p - look).Length()
            if (l > 1.0 && (c - look).Length() / l < k)
                k = (c - look).Length() / l
        }
        return [null, null, look, lookTo, k]
    }
    return [DungeonCartoon.CutsceneClear(cs, look, DungeonCartoon.CutsceneAt(cs, sh.from, true)),
            DungeonCartoon.CutsceneClear(cs, lookTo, DungeonCartoon.CutsceneAt(cs, sh.to, true)), look, lookTo, 1.0]
}

function DungeonCartoon::CutsceneOrbitPoint(cs, sh, a, k)
{
    local r = (cs.yaw + a) * 0.01745329
    local film = ("film" in cs) ? cs.film : 1.0
    return cs.feet + Vector(cos(r), sin(r), 0) * (sh.dist * cs.size * film * k) + Vector(0, 0, sh.h * cs.size)
}

// Pulled in towards what it looks at until there's no wall in between.
function DungeonCartoon::CutsceneClear(cs, look, cam)
{
    local d = cam - look
    local l = d.Length()
    if (l < 1.0)
        return cam
    local f = DC_TraceLine(look, cam, cs.boss.h)
    if (f >= 1.0)
        return cam
    local keep = l * f - 24.0
    if (keep < 48.0)
        keep = 48.0
    return look + d * (keep / l)
}

// Shot i's camera at `u` (0-1 through it): [position, where it looks, field
// of view, tilt]. The first shot eases in, the last eases out, the ones in
// between keep moving (so one shot sweeps straight into the next).
function DungeonCartoon::CutsceneShotPose(cs, i, u)
{
    local cfg = DungeonCartoon.CutsceneCfg
    local sh  = cs.shots[i]
    local p   = cs.pts[i]
    u = (u < 0.0) ? 0.0 : ((u > 1.0) ? 1.0 : u)
    local s = u * u * (3.0 - 2.0 * u)
    local last = cs.shots.len() - 1
    local t = (i == 0 || i == last) ? s : 0.5 * u + 0.5 * s
    local look = p[2] + (p[3] - p[2]) * t
    local pos  = (p[0] == null) ? DungeonCartoon.CutsceneOrbitPoint(cs, sh, sh.orbit[0] + (sh.orbit[1] - sh.orbit[0]) * t, p[4]) : p[0] + (p[1] - p[0]) * t
    local fov  = ("fov" in sh) ? sh.fov[0] + (sh.fov[1] - sh.fov[0]) * t : cfg.fov
    local roll = ("roll" in sh) ? sh.roll[0] + (sh.roll[1] - sh.roll[0]) * t : 0.0
    return [pos, look, fov.tofloat(), roll.tofloat()]
}

// Where the camera should be right now: [position, where it looks, field of
// view, tilt] - sweeping in from the last shot for the first `blend` seconds
// of a shot. (The camera itself glides after this - CutsceneGlide.)
function DungeonCartoon::CutscenePose(cs, now)
{
    local cfg = DungeonCartoon.CutsceneCfg
    local sh  = cs.shots[cs.shot]
    local el  = now - cs.shotStart
    local cur = DungeonCartoon.CutsceneShotPose(cs, cs.shot, el / sh.time)
    local blend = ("blend" in sh) ? sh.blend : cfg.blend
    if (cs.shot > 0 && !(("cut" in sh) && sh.cut) && el < blend && blend > 0.0)
    {
        local w = el / blend
        w = w * w * w * (w * (w * 6.0 - 15.0) + 10.0) // (smootherstep - no jolt at either end)
        local prev = DungeonCartoon.CutsceneShotPose(cs, cs.shot - 1, 1.0)
        // it TURNS from the last shot's view to this one's (sliding the point
        // it looks at instead could sweep it right past the lens - a whip-pan)
        local a0 = DungeonCartoon.CutsceneDir(prev[1] - prev[0]), a1 = DungeonCartoon.CutsceneDir(cur[1] - cur[0])
        local pos = prev[0] + (cur[0] - prev[0]) * w
        local yaw = a0[1] + DungeonCartoon.AngleDiff(a1[1], a0[1]) * w
        local pit = a0[0] + (a1[0] - a0[0]) * w
        local far = a0[2] + (a1[2] - a0[2]) * w
        cur = [pos, pos + QAngle(pit, yaw, 0).Forward() * far,
               prev[2] + (cur[2] - prev[2]) * w, prev[3] + (cur[3] - prev[3]) * w]
    }
    return cur
}

// A direction as [pitch, yaw, length].
function DungeonCartoon::CutsceneDir(d)
{
    local flat = sqrt(d.x * d.x + d.y * d.y)
    return [-atan2(d.z, flat) * 57.29578, atan2(d.y, d.x) * 57.29578, d.Length()]
}

// b - a in degrees, the short way round (-180..180).
function DungeonCartoon::AngleDiff(b, a)
{
    local d = b - a
    while (d > 180.0) d -= 360.0
    while (d < -180.0) d += 360.0
    return d
}

// A spring towards `want` (critically damped - it never overshoots): `vel`
// is how fast it's going, `time` roughly how long it takes to catch up.
// Works for numbers and Vectors alike. -> [new value, new velocity]
function DungeonCartoon::Damp(cur, want, vel, time, dt)
{
    if (time <= 0.0)
        return [want, vel * 0.0]
    local w = 2.0 / time
    local x = w * dt
    local e = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
    local ch  = cur - want
    local tmp = (vel + ch * w) * dt
    return [want + (ch + tmp) * e, (vel - tmp * w) * e]
}

// The camera right now: gliding after CutscenePose on a spring, so its speed
// and turning never change in a jolt. A hard cut (`cut = true`) snaps.
function DungeonCartoon::CutsceneGlide(cs, now)
{
    local cfg  = DungeonCartoon.CutsceneCfg
    local want = DungeonCartoon.CutscenePose(cs, now)
    local c = cs.cam
    if (c == null || cs.snap)
    {
        cs.snapped = c != null // (a cut: their game mustn't smooth that jump either)
        cs.snap = false
        local a = DungeonCartoon.CutsceneDir(want[1] - want[0])
        cs.cam  = { pos = want[0], pitch = a[0], yaw = a[1], roll = want[3], vp = Vector(0, 0, 0), vpitch = 0.0, vyaw = 0.0, vr = 0.0, t = now }
        cs.cam.look <- want[0] + QAngle(a[0], a[1], 0).Forward() * 100.0
        return cs.cam
    }
    local dt = now - c.t
    if (dt <= 0.0)
        return c
    c.t = now
    local r = DungeonCartoon.Damp(c.pos, want[0], c.vp, cfg.glide, dt)
    c.pos = r[0]; c.vp = r[1]
    // where it looks: its angles glide (the short way round), from where the lens now is
    local a = DungeonCartoon.CutsceneDir(want[1] - c.pos)
    r = DungeonCartoon.Damp(c.yaw, c.yaw + DungeonCartoon.AngleDiff(a[1], c.yaw), c.vyaw, cfg.lookGlide, dt)
    c.yaw = r[0]; c.vyaw = r[1]
    r = DungeonCartoon.Damp(c.pitch, a[0], c.vpitch, cfg.lookGlide, dt)
    c.pitch = r[0]; c.vpitch = r[1]
    c.look = c.pos + QAngle(c.pitch, c.yaw, 0).Forward() * 100.0
    r = DungeonCartoon.Damp(c.roll, want[3], c.vr, cfg.glide, dt)
    c.roll = r[0]; c.vr = r[1]
    return c
}

function DungeonCartoon::CutsceneAim(cam, pos, look, roll = 0.0)
{
    local d = look - pos
    local flat = sqrt(d.x * d.x + d.y * d.y)
    cam.SetAbsOrigin(pos)
    cam.SetLocalAngles(QAngle(-atan2(d.z, flat) * 57.29578, atan2(d.y, d.x) * 57.29578, roll))
    NetProps.SetPropFloat(cam, "m_flSimulationTime", Time()) // (moved this tick - their game interpolates between these)
}

// -----------------------------------------------------------------------
// The zoom. A player's field of view eases by itself on their own machine:
// from m_iFOVStart to m_iFOV over m_flFOVRate seconds, starting at
// m_flFOVTime (an ease in and out). So instead of a new whole-number field of
// view every frame (it stepped - and lagged), each stretch of zoom (a shot, a
// punch) is sent ONCE and their game glides through it.
// -----------------------------------------------------------------------
function DungeonCartoon::CutsceneFovInt(f)
{
    local i = (f + 0.5).tointeger()
    return (i < 20) ? 20 : ((i > 130) ? 130 : i)
}

// The zoom stretch z's field of view at time t (the engine's own ease).
function DungeonCartoon::CutsceneZoomAt(z, t)
{
    if (z == null)
        return DungeonCartoon.CutsceneCfg.fov.tofloat()
    local k = (z.rate > 0.0) ? (t - z.at) / z.rate : 1.0
    if (k <= 0.0) return z.from
    if (k >= 1.0) return z.to
    return z.from + (z.to - z.from) * k * k * (3.0 - 2.0 * k)
}

// What the zoom does next: [[at, to, over (, from)], ...] - each starts from
// wherever the one before has got to (or `from`).
function DungeonCartoon::CutsceneZoomPlan(cs, now, plan)
{
    cs.zoomQ = plan
    DungeonCartoon.CutsceneZoomStep(cs, now)
}

function DungeonCartoon::CutsceneZoomStep(cs, now)
{
    local changed = false
    while (cs.zoomQ.len() > 0 && now >= cs.zoomQ[0][0] - 0.001)
    {
        local q = cs.zoomQ.remove(0)
        local from = (q.len() > 3) ? q[3].tofloat() : DungeonCartoon.CutsceneZoomAt(cs.zoom, q[0])
        cs.zoom = { from = from, to = q[1].tofloat(), at = q[0], rate = (q[2] > 0.05) ? q[2] : 0.05 }
        changed = true
    }
    if (changed)
        foreach (v in cs.viewers)
            DungeonCartoon.CutsceneZoomSend(v, cs.zoom)
}

// One viewer's game gets a stretch of zoom - moved later by their ping and
// their interpolation (what they see of the camera is that far behind the
// server), so the zoom and the camera move together on their screen.
function DungeonCartoon::CutsceneZoomSend(v, z)
{
    local p = v.p
    if (v.cam == null || z == null || p == null || !p.IsValid())
        return
    local to = DungeonCartoon.CutsceneFovInt(z.to)
    NetProps.SetPropInt(p, "m_iFOVStart", DungeonCartoon.CutsceneFovInt(z.from))
    NetProps.SetPropInt(p, "m_iFOV", to)
    NetProps.SetPropFloat(p, "m_flFOVTime", z.at + v.lead)
    DungeonCartoon.SetFovRate(p, z.rate)
    v.fov = to
}

// m_flFOVRate lives in the player's m_Local block.
function DungeonCartoon::SetFovRate(p, rate)
{
    foreach (n in ["m_Local.m_flFOVRate", "m_flFOVRate"])
        if (!("HasProp" in NetProps) || NetProps.HasProp(p, n))
            NetProps.SetPropFloat(p, n, rate)
}

// How far behind the server a player sees things: their ping (there and
// back) + their game's interpolation (cl_interp, or cl_interp_ratio /
// cl_updaterate if that's longer).
function DungeonCartoon::CutsceneLead(p)
{
    if (!DungeonCartoon.CutsceneCfg.lagComp)
        return 0.0
    local lerp = 0.1
    try
    {
        local i  = Convars.GetClientConvarValue("cl_interp", p.entindex())
        local r  = Convars.GetClientConvarValue("cl_interp_ratio", p.entindex())
        local ur = Convars.GetClientConvarValue("cl_updaterate", p.entindex())
        if (i != null && i != "")
        {
            lerp = i.tofloat()
            if (r != null && ur != null && r != "" && ur != "" && ur.tofloat() > 0.0 && r.tofloat() / ur.tofloat() > lerp)
                lerp = r.tofloat() / ur.tofloat()
        }
    }
    catch (e) {}
    if (lerp < 0.0) lerp = 0.0
    if (lerp > 0.5) lerp = 0.5
    local lead = DungeonCartoon.GetPing(p) + lerp
    return (lead > 0.8) ? 0.8 : lead
}

// Back to their normal view, eased (from `from`, where the zoom had got to).
function DungeonCartoon::CutsceneFovBack(v, from = null)
{
    local p = v.p
    if (p == null || !p.IsValid())
        return
    NetProps.SetPropInt(p, "m_iFOVStart", (from != null) ? DungeonCartoon.CutsceneFovInt(from) : v.fov)
    NetProps.SetPropInt(p, "m_iFOV", 0) // (0 = their default)
    NetProps.SetPropFloat(p, "m_flFOVTime", Time() + (("lead" in v) ? v.lead : 0.0))
    DungeonCartoon.SetFovRate(p, 0.3)
}

// -----------------------------------------------------------------------
// The black bars (round 42: each viewer's own screen overlay - SetScriptOverlayMaterial - the hotbar's slot, which it
// leaves alone during a cutscene; the shared one, env_screenoverlay, holds the grade below now)
// -----------------------------------------------------------------------
DC_Keep("LetterboxFor", {}) // entindex -> the player whose screen has the bars (cleared when they're handed back, and at a round start)

function DungeonCartoon::LetterboxShow(p)
{
    if (!DungeonCartoon.CutsceneCfg.letterbox || DungeonCartoon.IsBot(p))
        return
    DungeonCartoon.LetterboxFor[p.entindex()] <- p
    if (!DungeonCartoon.OverlayTaken(p))
        p.SetScriptOverlayMaterial(DungeonCartoon.CutsceneCfg.overlay)   // (again every scan - the same name sends nothing new)
}

function DungeonCartoon::LetterboxHide(p)
{
    local idx = p.entindex()
    if (!(idx in DungeonCartoon.LetterboxFor))
        return
    delete DungeonCartoon.LetterboxFor[idx]
    if (!DungeonCartoon.OverlayTaken(p))
        p.SetScriptOverlayMaterial("")
}

// every screen off the bars (a cutscene's end, a round start)
function DungeonCartoon::LetterboxClear()
{
    foreach (idx, p in DungeonCartoon.LetterboxFor)
        if (p != null && p.IsValid() && !DungeonCartoon.OverlayTaken(p))
            p.SetScriptOverlayMaterial("")
    DungeonCartoon.LetterboxFor = {}
}

// a menu or an achievement popup has the player's overlay just now (hotbar.nut asks the same, and the bars too)
function DungeonCartoon::OverlayTaken(p)
{
    if (("MenuOpenFor" in DungeonCartoon) && DungeonCartoon.MenuOpenFor(p))
        return true
    local idx = p.entindex()
    return ("AchPopups" in DungeonCartoon) && (idx in DungeonCartoon.AchPopups) && DungeonCartoon.AchPopups[idx].showing != null
}

// -----------------------------------------------------------------------
// The grade (round 42 - the user: the map too bright - the snow stage's white floors hide the attacks - "we use the
// colorcorrection ... force it on every stage, mode etc" the way ficool2 forces one (tf2maps.net thread 44656):
//   * a global color_correction (its lookup: claude_tools/ff_mode/ff_colorcorrection.py) - its weight held at almost
//     nothing, so the engine's own pass (which mat_colorcorrection 0 turns off) does nothing visible, but every client
//     still loads its lookup
//   * a screen overlay with the ColorCorrection shader (hud/colorcorrect.vmt) that draws the screen through that lookup
//     at full weight - for everyone, whatever their settings
// Always on: the map's own (a little dimmer, the brightest whites pulled down most); the Final Fantasy mode: dimmer and
// Mako green. Only one color_correction exists at a time (the overlay takes the first lookup) - the other is removed.
// -----------------------------------------------------------------------
DungeonCartoon.GradeCfg <- {
    enabled = true
    overlay = "dungeon_cartoon_materials/hud/colorcorrect"
    weight  = 0.000001
    normal  = { name = "dc_cc_grade", file = "materials/correctionmaps/dc_grade.raw" }
    ff      = { name = "dc_cc_ff",    file = "materials/correctionmaps/dc_ff_mako.raw" }
}

function DungeonCartoon::GradeFF()
{
    return ("FFMode" in DungeonCartoon) && DungeonCartoon.FFMode
}

// (re)starts the grade on every screen - a new round, the mode switched. Returns the color_correction.
function DungeonCartoon::GradeApply()
{
    local g = DungeonCartoon.GradeCfg
    local want = DungeonCartoon.GradeFF() ? g.ff : g.normal
    foreach (k in [g.normal, g.ff])
        if (k != want || !g.enabled)
            for (local e = null; e = Entities.FindByName(e, k.name); )
                if (e.IsValid())
                    e.Kill()
    for (local e = null; e = Entities.FindByName(e, "dc_grade_overlay"); )
        if (e.IsValid())
            e.Kill()
    if (!g.enabled)
        return null
    local cc = Entities.FindByName(null, want.name)   // (tavern.py's - or one made here, if a mode switch removed it)
    if (cc == null || !cc.IsValid())
        cc = SpawnEntityFromTable("color_correction", { targetname = want.name, filename = want.file, minfalloff = -1, maxfalloff = -1,
                                                        maxweight = 1.0, fadeInDuration = 0, fadeOutDuration = 0 })
    if (cc == null)
        return null
    cc.AcceptInput("Enable", "", null, null)
    NetProps.SetPropFloat(cc, "m_flCurWeight", g.weight)
    local ov = SpawnEntityFromTable("env_screenoverlay", { targetname = "dc_grade_overlay", OverlayName1 = g.overlay, OverlayTime1 = -1 })
    if (ov != null)
        ov.AcceptInput("StartOverlays", "", null, null)
    return cc
}
DC_EveryRound(function() { DungeonCartoon.GradeApply() })

// // -----------------------------------------------------------------------
// The people watching
// -----------------------------------------------------------------------
// Everyone not watching yet: the players in the game, and (CutsceneCfg.
// spectators) spectators and the dead. Run every quarter second, so someone
// joining or respawning mid-way is caught too.
function DungeonCartoon::CutsceneScan(cs, now)
{
    cs.scanAt = now + 0.25
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid())
            continue
        if (p.entindex() in cs.viewers)
        {
            if (p.entindex() in DungeonCartoon.LetterboxFor)
                DungeonCartoon.LetterboxShow(p)   // (back after a popup / menu / respawn took the overlay)
            continue
        }
        // (round 40 - the user: "only if they join a team and not spectate so we prevent crashing") someone just
        // connected, still choosing, or spectating isn't taken in - when they join a team, the next scan adds them
        if (p.GetTeam() != DC_HUMAN_TEAM && p.GetTeam() != DC_ZOMBIE_TEAM)
            continue
        if (p.IsAlive() || DungeonCartoon.CutsceneCfg.spectators)
            DungeonCartoon.CutsceneAddViewer(cs, p, now)
    }
}

function DungeonCartoon::CutsceneAddViewer(cs, p, now)
{
    local cfg = DungeonCartoon.CutsceneCfg
    local playing = p.IsAlive() && (p.GetTeam() == DC_HUMAN_TEAM || p.GetTeam() == DC_ZOMBIE_TEAM)
    local v = { p = p, cam = null, td = NetProps.GetPropInt(p, "m_takedamage"), hud = 0, playing = playing, fov = cfg.fov, lead = 0.0 }
    cs.viewers[p.entindex()] <- v

    local d = DungeonCartoon.RecordOf(p)
    if (d != null && DungeonCartoon.CutsceneCfg.keepCamera && d.camera != null && d.camera.IsValid() && !DungeonCartoon.IsBot(p))
    {
        // (round 47 - voice chat: see CutsceneCfg.keepCamera) their own camera IS the film's - lent, not replaced
        v.own <- d
        v.cam = d.camera
        d.camera = null   // (the camera think leaves it alone while it's lent - CutsceneRelease gives it back)
        d.camPos = null
        d.camFwd = null
        v.cam.AcceptInput("ClearParent", "", null, null)
    }
    else if (d != null)
        DungeonCartoon.CameraDisable(d) // their third-person camera - back when it's over
    if (d != null)
    {
        if (("chargeFrom" in d) && d.chargeFrom >= 0.0)
        {
            d.chargeFrom = -1.0 // a charge they were holding is dropped, not released
            if (d.chargeGlow != null && d.chargeGlow.IsValid())
                d.chargeGlow.Kill()
            d.chargeGlow = null
        }
        if (d.hooking)
            d.grappleCancel = true
    }
    if (playing)
    {
        p.AddFlag(FL_FROZEN)
        local vel = p.GetAbsVelocity()
        p.SetAbsVelocity(Vector(0, 0, (vel.z < 0.0) ? vel.z : 0.0))
        DungeonCartoon.CutsceneLock(p, cs.end + cfg.lockPad)
    }

    if (!DungeonCartoon.IsBot(p))
    {
        DungeonCartoon.LetterboxShow(p)
        if ("own" in v)
        {
            // (their own camera - already their view: just moved onto the film's shot)
            local c = DungeonCartoon.CutsceneGlide(cs, now)
            DungeonCartoon.CutsceneAim(v.cam, c.pos, c.look, c.roll)
            v.lead = DungeonCartoon.CutsceneLead(p)
            DungeonCartoon.CutsceneZoomSend(v, cs.zoom)
        }
        local cam = ("own" in v) ? null : SpawnEntityFromTable("point_viewcontrol", { targetname = "dc_cutscene_cam", spawnflags = 8 }) // 8 = hold until told
        if (cam != null)
        {
            cam.SetMoveType(0, 0)
            local c = DungeonCartoon.CutsceneGlide(cs, now)
            DungeonCartoon.CutsceneAim(cam, c.pos, c.look, c.roll)
            cam.ValidateScriptScope()
            cam.GetScriptScope().viewer <- p
            cam.AcceptInput("Enable", "", p, p)
            v.cam  = cam
            v.lead = DungeonCartoon.CutsceneLead(p)
            DungeonCartoon.CutsceneZoomSend(v, cs.zoom) // (the zoom so far)
        }
        local hh = NetProps.GetPropInt(p, "m_Local.m_iHideHUD")
        v.hud = cfg.hideHud & ~hh // (only the bits it didn't already have)
        NetProps.SetPropInt(p, "m_Local.m_iHideHUD", hh | cfg.hideHud)
    }
    if (playing)
        NetProps.SetPropInt(p, "m_takedamage", 0) // nobody gets hurt while they can't move
}

// Weapons and the player's own next attack pushed out to `until`.
function DungeonCartoon::CutsceneLock(p, until)
{
    DungeonCartoon.SetWeaponsNextAttack(p, until)
    NetProps.SetPropFloat(p, "m_flNextAttack", until)
}

// Hands one viewer back: their view, HUD, movement, damage, attacks.
function DungeonCartoon::CutsceneRelease(v, now)
{
    local cfg = DungeonCartoon.CutsceneCfg
    local p   = v.p
    local ok  = p != null && p.IsValid()
    // (the scripts critic: a player rebuilt during the film - a class pick, an infection - has a NEW record: the camera goes to
    // that one, the one they have now)
    local cur = ok ? DungeonCartoon.RecordOf(p) : null
    if (v.cam != null && v.cam.IsValid() && ("own" in v) && ok && p.IsAlive() && cur != null && cur.player == p
        && (cur.camera == null || !cur.camera.IsValid()) && DungeonCartoon.CameraOn && !(p.entindex() in DungeonCartoon.CameraFirst)
        && !(("obsCam" in cur) && cur.obsCam))
    {
        // (round 47) their own camera back behind them - the same entity all along: their voice chat never moved. Set up
        // as a fresh third-person camera (CameraEnable's reuse) on the record they have NOW
        local was = DungeonCartoon.CutsceneOn
        DungeonCartoon.CutsceneOn = false   // (CameraEnable waits out a film - this one's over for them)
        DungeonCartoon.CameraEnable(p, cur, v.cam)
        DungeonCartoon.CutsceneOn = was
        if (cur.camera != v.cam)
        {
            DungeonCartoon.CutsceneViewBack(v.cam, p)   // (it couldn't be given back after all: the old way)
            v.cam.Kill()
        }
    }
    else if (v.cam != null && v.cam.IsValid())
    {
        if (ok)
            DungeonCartoon.CutsceneViewBack(v.cam, p)
        v.cam.Kill()
    }
    v.cam = null
    if (!ok)
        return
    DungeonCartoon.LetterboxHide(p)
    DungeonCartoon.CutsceneFovBack(v, ("zoomNow" in v) ? v.zoomNow : null)

    if (v.hud != 0)
        NetProps.SetPropInt(p, "m_Local.m_iHideHUD", NetProps.GetPropInt(p, "m_Local.m_iHideHUD") & ~v.hud)

    if (!p.IsAlive())
    {
        NetProps.SetPropInt(p, "m_takedamage", v.td)
        return
    }
    local d = DungeonCartoon.RecordOf(p)
    if (d == null || !(d.dying || d.playingDead || d.swapping)) // (those keep their own freeze)
        p.RemoveFlag(FL_FROZEN)
    if (d != null)
    {
        DungeonCartoon.CameraEnable(p, d) // third person again
        local ready = now + cfg.lockPad
        if (d.nextAttackTime < ready)
            d.nextAttackTime = ready
        if (d.nextSecondaryTime < ready)
            d.nextSecondaryTime = ready
        d.lastButtons = NetProps.GetPropInt(p, "m_nButtons") // (a button held through it isn't a fresh press)
    }
    DungeonCartoon.CutsceneLock(p, now + cfg.lockPad)
    // damage back on - unless an Immunity is still running
    if (!DungeonCartoon.IsImmune(p))
        NetProps.SetPropInt(p, "m_takedamage", (v.td != 0) ? v.td : 2)
}

// point_viewcontrol's Disable only works on a "living" player (see Camera.nut).
function DungeonCartoon::CutsceneViewBack(cam, p)
{
    local td   = NetProps.GetPropInt(p, "m_takedamage")
    local life = NetProps.GetPropInt(p, "m_lifeState")
    NetProps.SetPropInt(p, "m_lifeState", 0)
    NetProps.SetPropEntity(cam, "m_hPlayer", p)
    cam.AcceptInput("Disable", "", p, p)
    NetProps.SetPropInt(p, "m_lifeState", life)
    NetProps.SetPropInt(p, "m_takedamage", td)
}

// -----------------------------------------------------------------------
// Every frame while it plays
// -----------------------------------------------------------------------
function DungeonCartoon::CutsceneThink()
{
    return DungeonCartoon.CutsceneTick(self)
}

function DungeonCartoon::CutsceneTick(ent)
{
    local cs = DungeonCartoon.CutsceneState
    if (cs == null || cs.director != ent || cs.serial != DungeonCartoon.RoundSerial)
    {
        ent.Kill() // (left over from another round / an ended one)
        return 1.0
    }
    local now = Time()
    local s   = cs.boss
    if ((s.dead && !cs.death) || !s.h.IsValid())
    {
        DungeonCartoon.CutsceneEnd(false)
        return 1.0
    }
    if (now >= cs.end || now >= cs.hardEnd)
    {
        DungeonCartoon.CutsceneEnd(true)
        return 1.0
    }
    if (now >= cs.shotEnd)
        DungeonCartoon.CutsceneNextShot(cs, now)
    DungeonCartoon.CutsceneEvents(cs, now)
    if (now >= cs.scanAt)
        DungeonCartoon.CutsceneScan(cs, now)

    local c = DungeonCartoon.CutsceneGlide(cs, now)
    local cut = cs.snapped
    cs.snapped = false
    DungeonCartoon.CutsceneZoomStep(cs, now)
    local relock = now >= cs.lockAt
    if (relock)
        cs.lockAt = now + 0.25
    local gone = []
    foreach (idx, v in cs.viewers)
    {
        if (!v.p.IsValid())
        {
            gone.append(idx)
            continue
        }
        if (v.p.GetTeam() != DC_HUMAN_TEAM && v.p.GetTeam() != DC_ZOMBIE_TEAM)
        {
            // (round 40) gone to spectator mid-way: their view back now - nothing of the film left on them
            try { DungeonCartoon.CutsceneRelease(v, now) }
            catch (e) { printl("[DC] cutscene: couldn't hand back a view: " + e) }
            gone.append(idx)
            continue
        }
        if (v.cam != null && v.cam.IsValid())
        {
            DungeonCartoon.CutsceneAim(v.cam, c.pos, c.look, c.roll)
            if (cut) // a hard cut: straight there on their screen too (EF_NOINTERP)
                NetProps.SetPropInt(v.cam, "m_fEffects", NetProps.GetPropInt(v.cam, "m_fEffects") | 8)
        }
        if (!v.playing && v.p.IsAlive() && (v.p.GetTeam() == DC_HUMAN_TEAM || v.p.GetTeam() == DC_ZOMBIE_TEAM))
        {
            v.playing = true // (respawned while it plays - frozen like everyone else)
            v.td = NetProps.GetPropInt(v.p, "m_takedamage")
            relock = true
        }
        if (v.playing && v.p.IsAlive())
        {
            v.p.AddFlag(FL_FROZEN) // (nothing else may unfreeze them mid-way)
            NetProps.SetPropInt(v.p, "m_takedamage", 0)
            if (relock)
                DungeonCartoon.CutsceneLock(v.p, cs.end + DungeonCartoon.CutsceneCfg.lockPad)
        }
    }
    foreach (idx in gone)
    {
        local v = cs.viewers[idx]
        if (v.cam != null && v.cam.IsValid())
            v.cam.Kill()
        delete cs.viewers[idx]
    }
    return -1
}

function DungeonCartoon::CutsceneNextShot(cs, now)
{
    cs.shot++
    if (cs.shot >= cs.shots.len())
    {
        cs.shot = cs.shots.len() - 1
        cs.shotEnd = cs.end
        return
    }
    cs.shotStart = now
    cs.shotEnd   = now + cs.shots[cs.shot].time
    cs.done      = {}
    // its zoom: from where it is (or, on a cut, the shot's own start) to where the shot ends
    local sh  = cs.shots[cs.shot]
    local cut = ("cut" in sh) && sh.cut
    if (cut)
        cs.snap = true
    local endFov = DungeonCartoon.CutsceneShotPose(cs, cs.shot, 1.0)[2]
    if (cs.zoom == null || cut)
        DungeonCartoon.CutsceneZoomPlan(cs, now, [[now, endFov, sh.time, DungeonCartoon.CutsceneShotPose(cs, cs.shot, 0.0)[2]]])
    else
        DungeonCartoon.CutsceneZoomPlan(cs, now, [[now, endFov, sh.time]])
    if (cs.shot > 0)
        DungeonCartoon.CutsceneSound(DungeonCartoon.CutsceneCfg.sounds.whoosh, 0.7)
    // (a boss that hasn't come out by its last shot - a short version, a map camera - does now)
    if (cs.shot == cs.shots.len() - 1 && !cs.revealed)
        DungeonCartoon.CutsceneDo(cs, [0.0, "appear"])
}

// This shot's events that are due.
function DungeonCartoon::CutsceneEvents(cs, now)
{
    local sh = cs.shots[cs.shot]
    local t  = (now - cs.shotStart) / sh.time
    foreach (i, ev in sh.ev)
    {
        if (t >= ev[0] && !(i in cs.done))
        {
            cs.done[i] <- true
            DungeonCartoon.CutsceneDo(cs, ev)
        }
    }
}

// One event (see the list at the top).
function DungeonCartoon::CutsceneDo(cs, ev)
{
    local s   = cs.boss
    local cfg = DungeonCartoon.CutsceneCfg
    local what = ev[1]
    local where = function(w) {
        if (w == "head") return cs.feet + Vector(0, 0, cs.size * 0.9)
        if (w == "mid")  return cs.feet + Vector(0, 0, cs.size * 0.5)
        return cs.feet + Vector(0, 0, 8)
    }
    if (what == "sound")
        DungeonCartoon.CutsceneSound(cfg.sounds[ev[2]], ev[3])
    else if (what == "shake")
        DungeonCartoon.CutsceneShake(ev[2], ev[3])
    else if (what == "fx")
        DungeonCartoon.Fx(where(ev[3]), ev[2], ev[4])
    else if (what == "fxring")
    {
        for (local i = 0; i < ev[4]; i++)
        {
            local a = i * 6.2831853 / ev[4]
            DungeonCartoon.Fx(cs.feet + Vector(cos(a), sin(a), 0) * (ev[3] * cs.size) + Vector(0, 0, 8), ev[2], ev[5])
        }
    }
    else if (what == "ring")
        DungeonCartoon.BossRing(cs.feet, cs.size * ev[2], ev[3], cs.color)
    else if (what == "flash")
        DungeonCartoon.CutsceneFade(ev[2], ev[3])
    else if (what == "sparks")
        DungeonCartoon.FxSparks(where(ev[2]))
    else if (what == "reveal")
    {
        cs.revealed = true
        s.h.EnableDraw()
        DungeonCartoon.BossSetScale(s, 0.15, 0.0)
        DungeonCartoon.BossSetScale(s, s.baseScale, ev[2])
        DungeonCartoon.BossAnim(s, s.bt.hit)
        DungeonCartoon.BossSound("impact", null, cs.feet)
    }
    else if (what == "appear")
    {
        cs.revealed = true
        s.h.EnableDraw()
        DungeonCartoon.BossSetScale(s, s.baseScale, 0.0)
    }
    else if (what == "anim")
        DungeonCartoon.BossAnim(s, ev[2], true)
    else if (what == "roar")
    {
        DungeonCartoon.BossSound("roar", s.h)
        DungeonCartoon.CutsceneSound(cfg.sounds.gong, 0.9)
    }
    else if (what == "title")
    {
        if (!cs.revealed)
            DungeonCartoon.CutsceneDo(cs, [0.0, "appear"])
        local rest = cs.end - Time()
        DungeonCartoon.ScreenText(null, 3, ("filmTitle" in s.bt) ? s.bt.filmTitle : s.bt.name.toupper(), cs.color, -1, cfg.titleY, rest - 0.2, 0.3, 0.5, 2)   // (2026-12-10: the duet's - both of theirs)
        DungeonCartoon.ScreenText(null, 2, "\"" + s.bt.intro + "\"", "230 230 230", -1, cfg.titleY + 0.05, rest - 0.4, 0.6, 0.5)
    }
    else if (what == "bosssound")
        DungeonCartoon.BossSound(ev[2], null, cs.feet)
    else if (what == "call")
        DungeonCartoon[ev[2]](cs, ev)   // (round 40: the invasion's giant - DemonInvasion)
    // (round 26 - death films)
    else if (what == "music")
    {
        local film = cfg.deathFilms[cs.kind]
        DungeonCartoon.MusicWant   = null   // (the boss music stops - BossDieRest's victory sting and the background come after)
        DungeonCartoon.MusicBackAt = 0.0
        DungeonCartoon.MusicSyncAll()
        local path = DungeonCartoon.MusicPath(film.music)
        PrecacheSound(path)
        for (local p = null; p = Entities.FindByClassname(p, "player"); )
            if (p.IsValid() && !DungeonCartoon.IsBot(p) && !(p.entindex() in DungeonCartoon.MusicOff))
                EmitSoundEx({ sound_name = path, channel = 0, volume = film.musicVolume, sound_level = 0, pitch = 100, filter_type = 4, entity = p })
    }
    else if (what == "hitanim")
        DungeonCartoon.BossAnim(s, s.bt.hit, true)
    else if (what == "die")
    {
        s.h.AcceptInput("SetDefaultAnimation", s.bt.deathPose, null, null)
        s.h.AcceptInput("SetAnimation", s.bt.death, null, null)
        s.h.AcceptInput("Color", "255 255 255", null, null)
    }
    else if (what == "dissolve")
    {
        DungeonCartoon.BossSetScale(s, s.curScale * 0.03, ev[2])
        DungeonCartoon.Fx(where("mid"), (ev.len() > 3) ? ev[3] : "vorti1", ev[2])   // (round 28: each boss its own - dust, fire, ice...)
    }
    else if (what == "text")
    {
        local film = cfg.deathFilms[cs.kind]
        local rest = cs.end - Time()
        if (ev[2] == "name")
            DungeonCartoon.ScreenText(null, 3, film.name, cs.color, -1, cfg.titleY, (rest < 2.6) ? rest : 2.6, 0.3, 0.6, 2)
        else
            DungeonCartoon.ScreenText(null, 2, film.line, "230 230 230", -1, cfg.titleY + 0.05, 2.4, 0.5, 0.6)
    }
    else if (what == "caption")
    {
        // (round 39 - a tour stop: its name and what it's for, for as long as the stop lasts)
        local hold = cs.shots[cs.shot].time * 0.88
        DungeonCartoon.ScreenText(null, 3, ev[2], cs.color, -1, cfg.titleY, hold, 0.3, 0.4, 2)
        DungeonCartoon.ScreenText(null, 2, ev[3], "235 235 235", -1, cfg.titleY + 0.05, hold - 0.2, 0.5, 0.4)
    }
    else if (what == "waypoint")
    {
        if (cs.wayRoom != null && ("RoomWaypoint" in DungeonCartoon) && DungeonCartoon.RoomWaypoint(cs.wayRoom) != null)
            DungeonCartoon.WayShown[cs.wayRoom] <- true   // (RoomBossDown doesn't put it up a second time)
    }
    else if (what == "punch")
    {
        // a quick zoom in (eased), back out to the shot's own zoom, then on as before
        local now  = Time()
        local len  = (ev[3] > cfg.punchIn + 0.1) ? ev[3] : cfg.punchIn + 0.1
        local sh   = cs.shots[cs.shot]
        local cur  = DungeonCartoon.CutsceneZoomAt(cs.zoom, now)
        local back = DungeonCartoon.CutsceneShotPose(cs, cs.shot, (now + len - cs.shotStart) / sh.time)[2]
        local plan = [[now, cur - ev[2] * cfg.punchScale, cfg.punchIn], [now + cfg.punchIn, back, len - cfg.punchIn]]
        if (cs.shotEnd - now - len > 0.1)
            plan.append([now + len, DungeonCartoon.CutsceneShotPose(cs, cs.shot, 1.0)[2], cs.shotEnd - now - len])
        DungeonCartoon.CutsceneZoomPlan(cs, now, plan)
    }
}

// -----------------------------------------------------------------------
// Ending
// -----------------------------------------------------------------------
// normal: it played to the end (the flash, "FIGHT!"). Otherwise it was cut
// short (round over, boss gone, ...) - everything is handed back quietly.
function DungeonCartoon::CutsceneEnd(normal = false)
{
    local cs = DungeonCartoon.CutsceneState
    DungeonCartoon.CutsceneState = null
    DungeonCartoon.CutsceneOn    = false
    if (cs == null)
        return
    local cfg = DungeonCartoon.CutsceneCfg
    local now = Time()

    local zoomNow = DungeonCartoon.CutsceneZoomAt(cs.zoom, now)
    foreach (idx, v in cs.viewers)
    {
        v.zoomNow <- zoomNow
        try { DungeonCartoon.CutsceneRelease(v, now) }
        catch (e) { printl("[DC] cutscene: couldn't hand back a view: " + e) }
    }
    cs.viewers = {}
    DungeonCartoon.LetterboxClear()
    if (cs.director != null && cs.director.IsValid())
        cs.director.Kill()
    // (a death film: the rest of the boss's death, as it always was - however the film ended)
    if (("after" in cs) && cs.after != null)
    {
        try { cs.after() }
        catch (e) { printl("[DC] cutscene: after a death film: " + e) }
    }

    local s = cs.boss
    if ("tour" in s)
    {
        s.dead = true
        if (s.h.IsValid())
            s.h.Kill()   // (the tour's anchor)
        return
    }
    if (!s.dead && s.h.IsValid())
    {
        s.h.EnableDraw()
        DungeonCartoon.BossSetScale(s, s.baseScale, 0.2)
        DungeonCartoon.BossAnim(s, s.bt.idle)
        DungeonCartoon.CutsceneHoldBoss(s, now)
        // (2026-12-10) a duet's partner, hidden till its film showed it - out too, however the film ended
        local s2 = ("duo" in s) ? s.duo : null
        if (s2 != null && !s2.dead && s2.h.IsValid())
        {
            s2.h.EnableDraw()
            DungeonCartoon.BossSetScale(s2, s2.baseScale, 0.2)
            DungeonCartoon.CutsceneHoldBoss(s2, now)
        }
        if (normal)
        {
            DungeonCartoon.CutsceneFade(cfg.flash, cfg.flashTime)
            DungeonCartoon.CutsceneSound(cfg.sounds.sting, 1.0)
            DungeonCartoon.ScreenText(null, 3, "FIGHT!", "255 70 50", -1, 0.4, 1.0, 0.05, 0.6)
            DungeonCartoon.ScreenText(null, 2, " ", "255 255 255", -1, 0.45, 0.1, 0.0, 0.0)
        }
    }
}

// Safety net, from the shared per-player think.
function DungeonCartoon::CutsceneWatch(now)
{
    local cs = DungeonCartoon.CutsceneState
    if (cs == null)
    {
        DungeonCartoon.CutsceneOn = false
        return
    }
    if (now > cs.hardEnd + 0.5 || cs.director == null || !cs.director.IsValid())
        DungeonCartoon.CutsceneEnd(false)
}

// A new round started while one was playing (or right after a restart that
// skipped round_end): the cameras CS:S kept are switched off and removed, and
// every player it touched gets their HUD, movement and damage back.
function DungeonCartoon::CutsceneRecover()
{
    local cs = DungeonCartoon.CutsceneState
    DungeonCartoon.CutsceneState = null
    DungeonCartoon.CutsceneOn    = false
    local found = false
    // (round 47) a player's own camera the film had borrowed (CutsceneCfg.keepCamera): their view back, then gone - their next
    // spawn makes them a fresh one
    if (cs != null && ("viewers" in cs))
        foreach (v in cs.viewers)
            if (("own" in v) && v.cam != null && v.cam.IsValid())
            {
                found = true
                if (v.p != null && v.p.IsValid())
                    DungeonCartoon.CutsceneViewBack(v.cam, v.p)
                v.cam.Kill()
            }
    for (local c = null; c = Entities.FindByName(c, "dc_cutscene_cam"); )
    {
        found = true
        local sc = c.GetScriptScope()
        local p  = (sc != null && ("viewer" in sc)) ? sc.viewer : null
        if (p != null && p.IsValid())
            DungeonCartoon.CutsceneViewBack(c, p)
    }
    foreach (name in ["dc_cutscene_cam", "dc_cutscene_director", "dc_tour_anchor", "dc_invasion_giant"])   // (round 40: the Tavern tour's anchor too)
        for (local e = null; e = Entities.FindByName(e, name); )
            e.Kill()
    // bars a restart left on the screens
    DungeonCartoon.LetterboxClear()
    if (cs == null && !found)
        return

    if (cs != null)
    {
        foreach (idx, v in cs.viewers)
        {
            local p = v.p
            if (p == null || !p.IsValid())
                continue
            if (v.hud != 0)
                NetProps.SetPropInt(p, "m_Local.m_iHideHUD", NetProps.GetPropInt(p, "m_Local.m_iHideHUD") & ~v.hud)
            if ("fov" in v)
                DungeonCartoon.CutsceneFovBack(v)
            if (v.playing)
            {
                p.RemoveFlag(FL_FROZEN)
                DungeonCartoon.CutsceneLock(p, 0.0)
                if (p.IsAlive())
                    NetProps.SetPropInt(p, "m_takedamage", (v.td != 0) ? v.td : 2)
            }
        }
    }
    printl("[DC] cutscene: cleaned up after one the last round left behind")
}

// -----------------------------------------------------------------------
// Effects everyone gets, wherever their camera is
// -----------------------------------------------------------------------
// Heard at full volume by everyone (no distance falloff - it's the film's sound).
function DungeonCartoon::CutsceneSound(entry, volume)
{
    if (!DungeonCartoon.SoundCfg.enabled)
        return
    local name = DungeonCartoon.PickSound(entry)
    if (name == null)
        return
    PrecacheSound(name)
    local cs = DungeonCartoon.CutsceneState
    EmitSoundEx({ sound_name = name, channel = 0, volume = volume, sound_level = 0, pitch = 100, filter_type = 5,
                  origin = (cs != null) ? cs.feet : Vector(0, 0, 0) })
}

function DungeonCartoon::CutsceneShake(amp, time)
{
    local cs = DungeonCartoon.CutsceneState
    local cfg = DungeonCartoon.CutsceneCfg
    if (("ShakeRoom" in DungeonCartoon) && !DungeonCartoon.ShakeRoom())
        return   // (round 47 - edicts: bosses.nut ShakeCfg)
    local sh = SpawnEntityFromTable("env_shake", { origin = (cs != null) ? cs.feet : Vector(0, 0, 0), amplitude = amp * cfg.shakeScale, radius = 8000.0,
                                                   duration = time, frequency = cfg.shakeFreq, spawnflags = 1 }) // 1 = everyone
    if (sh == null)
        return
    if ("ShakeLive" in DungeonCartoon)
        DungeonCartoon.ShakeLive.append(sh)
    sh.AcceptInput("StartShake", "", null, null)
    EntFireByHandle(sh, "Kill", "", time + 0.5, null, null)
}

// Everyone's screen fades in from `color` over `time`.
function DungeonCartoon::CutsceneFade(color, time)
{
    local f = SpawnEntityFromTable("env_fade", { duration = time, holdtime = 0.0, renderamt = 255, rendercolor = color, spawnflags = 1 }) // 1 = fade FROM the colour
    if (f == null)
        return
    f.AcceptInput("Fade", "", null, null)
    EntFireByHandle(f, "Kill", "", time + 0.5, null, null)
}

// ::DC_CutsceneReset() - the next boss of each kind plays the full cutscene again (its entrance and its fall).
::DC_CutsceneReset <- function()
{
    DungeonCartoon.CutsceneSeen   = {}
    DungeonCartoon.CutsceneBeaten = {}
}

foreach (k, film in DungeonCartoon.CutsceneCfg.films)
    foreach (sh in film.shots)
        foreach (ev in sh.ev)
        {
            if (ev[1] == "fx" || ev[1] == "fxring")
                PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = ev[2] })
            if (ev[1] == "sound" && !(ev[2] in DungeonCartoon.CutsceneCfg.sounds))
                printl("[DC] cutscene: " + k + " uses a sound that isn't in CutsceneCfg.sounds: " + ev[2])
        }
foreach (k, film in DungeonCartoon.CutsceneCfg.deathFilms)
    foreach (sh in film.shots)
        foreach (ev in sh.ev)
            if (ev[1] == "fx" || ev[1] == "fxring")
                PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = ev[2] })
foreach (fx in ["vorti1", "dc_dust_burst", "gnoll_spell", "fireball_impact", "frostbolt_impact"])
    PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = fx })
foreach (k, snd in DungeonCartoon.CutsceneCfg.sounds)
    DungeonCartoon.PrecacheSoundEntry(snd)
DC_Keep("WayShown", {})   // room id -> its arrow already put up by a death film

// Every round: a new round number (a leftover director knows it's stale), and
// the clean-up after a cutscene the last round left playing.
DC_EveryRound(function() {
    DungeonCartoon.RoundSerial++
    DungeonCartoon.CutsceneOn <- false
    DungeonCartoon.CutsceneRecover()
})
