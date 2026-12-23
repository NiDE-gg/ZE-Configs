// =============================================================================
// Sounds.nut - sound effects for every class ability, the necromancer's
// skeletons and the infection death animation. Included by MapManager.nut
// after the class files.
//
// EVERYTHING YOU'D WANT TO CHANGE IS IN THE TABLES BELOW. Each entry is:
//   "path/to/sound.wav"          - one sound
//   ["a.wav", "b.wav", ...]      - one picked at random each time (sounds less repetitive)
//   null                         - silent (the same as leaving the entry out)
// Paths are relative to the "sound" folder, without "sound/" in front.
//
// They're the map's own sounds, in cstrike/sound/dungeon_cartoon/sfx/ (made
// from CC0 packs - free to use, no credit needed; the list is in
// sound/dungeon_cartoon/CREDITS.txt). DC_Sfx("swing_heavy", 3) is short for the
// three files swing_heavy_1/2/3.wav in there, DC_Sfx("pop_1") for one.
// PLAYERS NEED THESE FILES: pack sound/dungeon_cartoon/ into the .bsp or put it
// on the FastDL. To use your own:
//   1. put the file in  cstrike/sound/dungeon_cartoon/   e.g. .../sound/dungeon_cartoon/knight_swing.wav
//      (.wav 16-bit PCM, 44100 or 22050 Hz, mono is best for 3D sounds; .mp3 also works)
//   2. set the entry to "dungeon_cartoon/knight_swing.wav"
//   3. players need the file too: pack it into the .bsp (CompilePal / VIDE /
//      Pakrat) or put it on the server's FastDL - otherwise they hear nothing.
//
// Events:
//   attack     LEFT click - the basic attack is used (swing, shot, cast), on the user
//   hit        an enemy (or a skeleton) is struck by the basic attack, on the one struck
//   secondary  RIGHT click - the special is used, on the user
//   impact     the special's explosion / landing / slam / arrow volley, where it happens
//   specialHit an enemy struck by the special (a class without one uses "hit")
//   heal       each ally the heal mage heals (Healing Wave, or a heal-mode Holy Bolt), on that ally
//   mode       the heal mage switches Holy Bolt between heal and damage
//   passive    the class's passive kicks in (Rage, Plate Armor, Steady Aim, ...), where it happens
//   doubleJump the rogues' second jump
//   movement   the class's movement add-on is used (Movement.nut): hover / feather fall starts, dive, dash, ...
//   movementLand  ...its landing / impact, where it happens (Ground Pound, Bone Swap arriving)
// (The grapple zones' sounds are in Zones.nut's GrappleCfg - they're the same for everyone.)
// =============================================================================

// "dungeon_cartoon/sfx/<name>.wav" - or, with n, the n files <name>_1 .. <name>_n (picked at random).
::DC_Sfx <- function(name, n = 0)
{
    if (n <= 0)
        return "dungeon_cartoon/sfx/" + name + ".wav"
    local out = []
    for (local i = 1; i <= n; i++)
        out.append("dungeon_cartoon/sfx/" + name + "_" + i + ".wav")
    return out
}

DungeonCartoon.SoundCfg <- {
    enabled     = true
    volume      = 1.0  // 0..1
    level       = 80   // sound_level in dB - how far it carries (75 = normal, 90 = loud/far, 60 = quiet/near)
    pitchJitter = 8    // random pitch +- this (percent) per play, so repeats don't sound identical; 0 = off
    swingJitter = 15   // ...+- this for the left click's sounds (every class's "attack" and "hit") - they're heard the most
    // (round 47 - the user: "sound effects where people speak should not be pitched" - Sephiroth's lines) speech: never
    // pitched - a sound whose name has one of these in it plays at 100
    voiceMarks  = ["/ff/seph_", "/voice/", "_voice_", "/lotr/shall_not_pass"]   // (round 47 - the user: "dont pitch the shall not pass sound")
    // (round 47 - the user: "put attack sound effects on the music channel") every class's ability sounds (PlayRoleSound -
    // swings, hits, right clicks, movements...) play with Source's "#" in front: on the player's MUSIC volume slider, so
    // anyone can turn the fighting down. Voices stay on the normal volume. false: all back on the normal one
    musicChannel = true
    // (round 47 - the user: "40 humans attacking with all audio hearable" - !dc atksnd) who hears the LEFT CLICK's swing
    // and hit sounds (the most played ones): "all" = everyone in range (sound_level `level`), "near" = only those close by
    // (nearLevel), "self" = only the player attacking (sent to them alone - nothing to anyone else). Abilities, bosses and
    // the rest are untouched
    attackMode  = "self"   // (round 48 - the user: "make !dc atksnd self standard")
    nearLevel   = 66
    attackEvents = { attack = true, healCast = true, hit = true }
    stopAfter   = 4.0  // SAFETY NET for .wav files with loop markers (see below): every sound is force-stopped this
                       // many seconds after it was last played. Keep it longer than your longest sound; 0 = off
    // a class's own feedback - only the player doing it hears these (switching stance / mode, a double jump, a hover,
    // a dash or vault starting, an order to their skeletons, a pickup): the others hear them only as noise
    selfOnly    = { mode = true, stance = true, doubleJump = true, movement = true, command = true, pickup = true }
    // ...except the movements the others should hear coming (a war cry, a bone swap, playing dead)
    sharedMoves = { war_cry = true, bone_swap = true, play_dead = true, wing_leap = true }   // (round 47: the Balrog's wing beat)
}

// LOOPING .WAV FILES: a .wav that contains a "cue " chunk (or a loop in its
// "smpl" chunk) plays as a LOOP in Source - it never stops on its own. Many
// downloaded sound effects carry these markers from the editor they were made
// in. Before using a new sound, run
//     python tools/wav_loop_check.py          (lists any that loop)
//     python tools/wav_loop_check.py --fix    (strips the markers from yours)
// SoundCfg.stopAfter above is only the backstop if one slips through.

DungeonCartoon.RoleSounds <- {
    // ------------------------------------------------------------- humans
    human_knight = {
        attack     = DC_Sfx("swing_heavy", 3)
        hit        = DC_Sfx("hit_slice", 2)
        secondary  = DC_Sfx("shield_bash")                  // Shield Charge: the charge starts
        specialHit = DC_Sfx("hit_heavy", 3)                 // a zombie is bowled over
        passive    = null                                   // Plate Armor: sparks, no sound
        movement   = DC_Sfx("armor_clink")                  // Momentum: full speed reached
    }
    human_soldier = {
        attack     = DC_Sfx("swing_med", 3)
        hit        = DC_Sfx("hit_slice", 2)
        secondary  = DC_Sfx("throw", 2)                     // Bola: the throw
        specialHit = DC_Sfx("rope_wrap")                    // Bola: wraps round a zombie
        passive    = null                                   // Light Armour: sparks, no sound
        movement   = DC_Sfx("march")                        // Forced March: kicks in
    }
    human_barbarian = {
        attack     = DC_Sfx("swing_heavy", 3)
        hit        = DC_Sfx("hit_heavy", 3)
        secondary  = DC_Sfx("whoosh_big", 2)                // Leap Slam: the leap
        passive    = DC_Sfx("grunt", 3)                     // Rage kicks in
        movement   = DC_Sfx("whoosh_long")                  // Ground Pound: the dive
        movementLand = DC_Sfx("ground_slam", 2)             // ...and the landing
        impact     = DC_Sfx("ground_slam", 2)               // Leap Slam's landing
    }
    human_rogue_hooded = {
        attack     = DC_Sfx("swing_light", 3)
        hit        = DC_Sfx("hit_slice", 2)
        secondary  = DC_Sfx("pop", 2)                       // Smoke Bomb: the pop
        smoke      = DC_Sfx("smoke_hiss")                   // ...and the smoke hissing where it lies, while it lasts
        passive    = DC_Sfx("slip")                         // Slippery shrugs off a slow
        doubleJump = DC_Sfx("boing", 3)
    }
    human_rogue = {
        attack     = DC_Sfx("bolt_fire")
        hit        = DC_Sfx("hit_thunk", 2)
        secondary  = DC_Sfx("rope_throw")                   // Arrow Fan (each arrow hits with "hit")
        passive    = DC_Sfx("bell_ding")                    // Steady Aim: the doubled bolt hits
        doubleJump = DC_Sfx("boing", 3)
    }
    human_ranger = {
        attack     = DC_Sfx("bow_twang")
        hit        = DC_Sfx("hit_thunk", 2)
        secondary  = DC_Sfx("whoosh_big", 2)                // Arrow Rain: loosed into the sky
        impact     = DC_Sfx("hit_thunk", 2)                 // each volley landing
        passive    = DC_Sfx("bell_ding")                    // Eagle Eye: long shot
        movement   = DC_Sfx("boing_big")                    // Disengage
    }
    human_mage = {
        attack     = DC_Sfx("cast_fire")
        hit        = DC_Sfx("fire_hit", 2)
        secondary  = DC_Sfx("cast_big")                     // Fire Nova: the cast
        passive    = DC_Sfx("chime")                        // Kindling: Fire Nova recharges faster
        movement   = DC_Sfx("hover_1")                      // Hover starts
        impact     = DC_Sfx("explode_big", 3)               // the explosion
    }
    human_heal_mage = {
        attack     = DC_Sfx("cast_holy")                    // Holy Bolt: cast (damage mode)
        healCast   = DC_Sfx("heal_cast")                    // Holy Bolt: cast in HEAL mode
        hit        = DC_Sfx("holy_hit", 2)                  // Holy Bolt: hit (a soft bell)
        secondary  = DC_Sfx("heal_wave")                    // Healing Wave: the cast
        heal       = DC_Sfx("heal_chime")                   // on each human healed
        movement   = DC_Sfx("hover_2")                      // Hover starts
        mode       = DC_Sfx("mode_toggle")                  // Holy Bolt heal / damage mode switched
    }

    human_avian = {
        attack     = DC_Sfx("swing_light", 3)
        hit        = DC_Sfx("hit_slice", 2)
        secondary  = DC_Sfx("whoosh_big", 2)                // Gale Dash
        movement   = DC_Sfx("swing_light", 3)               // a wing flap
    }
    human_cleric = {
        attack     = DC_Sfx("swing_heavy", 3)
        hit        = DC_Sfx("hit_heavy", 3)                 // the mace
        secondary  = DC_Sfx("heal_cast")                    // a blessing cast
        heal       = DC_Sfx("heal_chime")                   // ...landing on someone
        mode       = DC_Sfx("mode_toggle")                  // Shift + E: another blessing
        smite      = DC_Sfx("bell_ding")                    // Smite: called down...
        impact     = DC_Sfx("blast_electric", 2)            // ...and it strikes
        font       = DC_Sfx("stone_hit", 2)                  // the Holy Font set down
        movement   = DC_Sfx("whoosh_long")                  // Holy Retreat
    }
    human_plant_warrior = {
        attack     = DC_Sfx("swing_light", 3)               // the stab / the throw
        hit        = DC_Sfx("hit_thunk", 2)                 // the spear goes in
        stance     = DC_Sfx("armor_clink")                  // right click: the other stance
        movement   = DC_Sfx("whoosh_long")                  // Pole Vault
    }
    human_hoarder = {
        attack     = DC_Sfx("swing_med", 3)
        hit        = DC_Sfx("hit_slice", 2)
        secondary  = DC_Sfx("rope_release")                 // Rummage: digging in the backpack...
        impact     = DC_Sfx("pop", 2)                       // ...and out it pops
        pickup     = DC_Sfx("chime")                        // someone picked it up
        trap       = DC_Sfx("block_clang")                  // a bear trap snaps shut
        movement   = DC_Sfx("march")                        // Momentum at full speed
    }

    // ------------------------------------------------------------ zombies
    zombie_warrior = {
        attack     = DC_Sfx("swing_med", 3)
        hit        = DC_Sfx("hit_punch", 3)
        secondary  = DC_Sfx("grunt", 3)                     // Ground Slam: a roar
        passive    = DC_Sfx("hit_bone", 3)                  // Bone Armor
        movement   = DC_Sfx("roar", 3)                      // War Cry: the roar
        impact     = DC_Sfx("ground_slam", 2)               // the slam
    }
    zombie_mage = {
        attack     = DC_Sfx("cast_dark")
        hit        = DC_Sfx("zap_small", 2)
        secondary  = DC_Sfx("dark", 2)                      // Hex Bolts: the cast
        passive    = DC_Sfx("magic_hit", 2)                 // Arcane Echo
        movement   = DC_Sfx("hover_1")                      // Hover starts
        specialHit = DC_Sfx("poison", 2)                    // a bolt hits: poison
    }
    zombie_heal_mage = {
        attack     = DC_Sfx("cast_dark_2")                  // Grave Bolt: cast (damage mode)
        healCast   = DC_Sfx("heal_cast_dark")               // Grave Bolt: cast in HEAL mode
        hit        = DC_Sfx("zap_small", 2)                 // Grave Bolt: hit
        secondary  = DC_Sfx("mend_dark")                    // Unholy Mending
        heal       = DC_Sfx("heal_dark")                    // on each zombie healed
        movement   = DC_Sfx("hover_1")                      // Hover starts
        mode       = DC_Sfx("mode_toggle")                  // heal / damage mode switched
    }
    zombie_rogue = {
        attack     = DC_Sfx("swing_light", 3)
        hit        = DC_Sfx("hit_slice", 2)
        secondary  = DC_Sfx("grunt", 3)                     // Pounce
        passive    = DC_Sfx("hit_heavy", 3)                 // Ambush
        doubleJump = DC_Sfx("boing", 3)
    }
    zombie_necromancer = {
        attack     = DC_Sfx("swing_med", 3)
        hit        = DC_Sfx("hit_punch", 3)
        secondary  = DC_Sfx("raise")                        // Raise Skeletons
        passive    = DC_Sfx("soul")                         // Soul Harvest
        movement   = DC_Sfx("hover_2")                      // Bone Swap: the channel
        movementLand = DC_Sfx("slip")                       // Bone Swap: arriving
        command    = DC_Sfx("grunt", 3)                     // an order to his skeletons
    }
    zombie_mummy = {
        attack     = DC_Sfx("swing_med", 3)                 // Wrap Lash
        hit        = DC_Sfx("hit_punch", 3)
        secondary  = DC_Sfx("rope_throw")                   // Bandage Snare: the throw
        specialHit = DC_Sfx("rope_wrap")                    // ...a human wrapped
        tomb       = DC_Sfx("stone_crack")                  // the Sarcophagus shuts
        tombOpen   = DC_Sfx("stone_break")                  // ...and bursts open: the sand blast
        passive    = DC_Sfx("cine_gong")                    // the Ankh: death refused
    }
    zombie_minion = {
        attack     = DC_Sfx("swing_light", 3)
        hit        = DC_Sfx("hit_punch", 3)
        secondary  = DC_Sfx("frenzy")                       // Frenzy
        passive    = DC_Sfx("bones_burst")                  // Bone Shards: bursting apart
        movement   = DC_Sfx("bones_collapse")               // Play Dead: collapsing
    }
}

// The necromancer's skeletons.
DungeonCartoon.SummonSounds <- {
    attack = DC_Sfx("swing_light", 3)
    hit    = DC_Sfx("hit_punch", 3)
    die    = DC_Sfx("bones_collapse")    // bones clattering apart
}

// Not tied to one class.
DungeonCartoon.EventSounds <- {
    infected = DC_Sfx("zombie_alert", 3) // a human starts the infection death animation
    hitMarker = DC_Sfx("hit_marker", 3)  // (only the attacker hears it) your left click landed - 3 of them, and the pitch climbs with the combo
    charged   = DC_Sfx("charged")        // (only you hear it) your left click is fully charged
    chargeRelease = DC_Sfx("charge_release") // a fully charged left click is let go
    powerHit  = DC_Sfx("hit_power")      // a combo's power hit (see ComboCfg)
    reachTick = DC_Sfx("reach_tick")     // (only you hear it) a zombie came into your melee reach
}

// -----------------------------------------------------------------------
// Playing them.
// -----------------------------------------------------------------------

// One path out of an entry (a path, an array of paths, or null).
function DungeonCartoon::PickSound(entry)
{
    if (entry == null)
        return null

    if (typeof entry == "array")
    {
        if (entry.len() == 0)
            return null
        return entry[RandomInt(0, entry.len() - 1)]
    }

    return (entry == "") ? null : entry
}

// Plays `entry` from `ent` (the sound moves with it), or at `pos` when there
// is no entity. Heard by everyone in range - EmitSoundEx with the same
// global-filter + origin pattern heavy_touhou.nut uses, attenuated by
// SoundCfg.level so it's positional (far-away players don't hear it).
// Speech (SoundCfg.voiceMarks): a voice is never pitched up or down.
function DungeonCartoon::IsVoiceSound(name)
{
    foreach (m in DungeonCartoon.SoundCfg.voiceMarks)
        if (name.find(m) != null)
            return true
    return false
}

// (round 47) A class's ability sound on the music volume (SoundCfg.musicChannel): "#" + its path - voices left as they are.
function DungeonCartoon::MusicChanName(name)
{
    if (!DungeonCartoon.SoundCfg.musicChannel || name.len() == 0 || name[0] == '#' || DungeonCartoon.IsVoiceSound(name))
        return name
    return "#" + name
}

function DungeonCartoon::EmitSound(entry, ent, pos = null, jitter = null, music = false, level = null)
{
    local sc = DungeonCartoon.SoundCfg
    if (!sc.enabled)
        return

    local name = DungeonCartoon.PickSound(entry)
    if (name == null)
        return

    local j = (jitter != null) ? jitter : sc.pitchJitter
    if (DungeonCartoon.IsVoiceSound(name))
        j = 0   // (round 47: speech is never pitched)
    name = DungeonCartoon.MusicChanName(name)   // (round 47 - the user: every combat sound on the music volume - voices excepted)
    local params = {
        sound_name  = name
        channel     = 0 // CHAN_AUTO - never cuts off another sound on the same entity
        volume      = sc.volume
        sound_level = (level != null) ? level : sc.level
        pitch       = (j > 0) ? RandomInt(100 - j, 100 + j) : 100
        filter_type = 5 // RECIPIENT_FILTER_GLOBAL - see warcraft/constants.nut
    }

    if (ent != null && ent.IsValid())
    {
        params.entity <- ent
        params.origin <- ent.GetCenter()
    }
    else if (pos != null)
    {
        params.origin <- pos
    }
    else
    {
        return
    }

    PrecacheSound(name) // cheap if already precached; covers a path changed live from the console
    EmitSoundEx(params)
    DungeonCartoon.ScheduleSoundStop(name, ("entity" in params) ? params.entity : null)
}

// -----------------------------------------------------------------------
// The stopAfter safety net. A stop is the same sound name on the same
// entity (or the world, for a sound at a position) with flags = 4
// (SND_STOP) - the pattern heavy_touhou.nut uses to stop its music. It stops
// every copy of that sound on that entity, so it's only sent once the sound
// hasn't been played there again for stopAfter seconds: a knight swinging
// every second never has a swing cut short, and a sound stuck looping is
// still silenced stopAfter seconds after its last play.
// -----------------------------------------------------------------------
DC_Keep("SoundGen", {})   // "entindex|name" -> how many times it has been played (newest play's number)
DC_Keep("SoundPending", {})   // id -> the stop waiting to be sent
DC_Keep("SoundNextId", 0)
DC_Keep("SoundTimer", null) // helper entity the delayed stops run on

function DungeonCartoon::ScheduleSoundStop(name, ent)
{
    local delay = DungeonCartoon.SoundCfg.stopAfter
    if (delay <= 0.0)
        return

    local t = DungeonCartoon.SoundTimer
    if (t == null || !t.IsValid())
    {
        // (Re)created after a round restart removed it - stops queued on the
        // old one went with it, so their records go too.
        t = SpawnEntityFromTable("info_target", { targetname = "dungeon_cartoon_sounds" })
        if (t == null)
            return
        DungeonCartoon.SoundTimer   = t
        DungeonCartoon.SoundPending = {}
        DungeonCartoon.SoundGen     = {}
    }

    local key = ((ent != null) ? ent.entindex() : 0) + "|" + name
    local gen = ((key in DungeonCartoon.SoundGen) ? DungeonCartoon.SoundGen[key] : 0) + 1
    DungeonCartoon.SoundGen[key] <- gen

    local id = DungeonCartoon.SoundNextId++
    DungeonCartoon.SoundPending[id] <- { key = key, gen = gen, name = name, ent = ent }
    // (on the scripts' timer, only while this timer entity lives - as its EntFire did; an EntFire with the id in its
    // text would fill the game string pool: Later)
    DungeonCartoon.Later(delay, function() { if (t.IsValid() && DungeonCartoon.SoundTimer == t) DungeonCartoon.StopSoundIfLast(id) })
}

function DungeonCartoon::StopSoundIfLast(id)
{
    if (!(id in DungeonCartoon.SoundPending))
        return

    local p = DungeonCartoon.SoundPending[id]
    delete DungeonCartoon.SoundPending[id]

    // Played again since - that newer play's own stop takes care of it.
    if (!(p.key in DungeonCartoon.SoundGen) || DungeonCartoon.SoundGen[p.key] != p.gen)
        return

    delete DungeonCartoon.SoundGen[p.key]

    local params = { sound_name = p.name, channel = 0, flags = 4, filter_type = 5 }

    if (p.ent != null)
    {
        if (!p.ent.IsValid())
            return // the entity was removed - there's no handle left to address the stop to
        params.entity <- p.ent
    }

    EmitSoundEx(params)
}

// A class's sound for `event` (see the tables above) - `cfg` is the class
// config (DungeonCartoon.Models[role]), which carries its table as .sounds.
// `by`: the player whose left click it is (a "hit" - for SoundCfg.attackMode "self"; the swing is its own `ent`).
function DungeonCartoon::PlayRoleSound(cfg, event, ent, pos = null, by = null)
{
    if (cfg == null || !("sounds" in cfg) || cfg.sounds == null || !(event in cfg.sounds))
        return

    local sc = DungeonCartoon.SoundCfg
    // (round 47: !dc atksnd) the left click's swing / hit - (the user: "beeps, bubble, mage fire...") every class sound
    // now: to the player whose it is alone, or only heard close by. Whose: `by`, the player it's on, else the one whose
    // think is running (SoundBy)
    if (sc.attackMode != "all")
    {
        // (round 49: a player in this frame's snapshot - SnapRec - is a valid player, not asked)
        if (by == null && event != "hit" && ent != null && (DungeonCartoon.SnapRec(ent) != null || (ent.IsValid() && ent.GetClassname() == "player")))
            by = ent
        if (by == null && ("SoundBy" in DungeonCartoon))
            by = DungeonCartoon.SoundBy
        local byd  = DungeonCartoon.SnapRec(by)
        local mine = by != null && ((byd != null) ? byd.sOk : (by.IsValid() && by.GetClassname() == "player"))
        if (sc.attackMode == "self" && mine)
        {
            local nm = DungeonCartoon.PickSound(cfg.sounds[event])
            if (nm == null)
                return
            nm = DungeonCartoon.MusicChanName(nm)
            DungeonCartoon.PrecacheOnce(nm)   // (round 49: once a name)
            local jj = (event == "hit" || event == "attack") ? (("soundJitter" in cfg) ? cfg.soundJitter : sc.swingJitter) : sc.pitchJitter
            DungeonCartoon.SoundToPlayer(nm, by, sc.volume, (jj > 0 && !DungeonCartoon.IsVoiceSound(nm)) ? RandomInt(100 - jj, 100 + jj) : 100)
            return
        }
        if (sc.attackMode == "near")
        {
            DungeonCartoon.EmitSound(cfg.sounds[event], ent, pos,
                (event == "attack" || event == "hit") ? (("soundJitter" in cfg) ? cfg.soundJitter : sc.swingJitter) : null, true, sc.nearLevel)
            return
        }
    }
    if ((event in sc.selfOnly) && ent != null && ent.IsValid() && ent.GetClassname() == "player"
        && !(event == "movement" && ("movement" in cfg) && typeof cfg.movement == "table" && ("type" in cfg.movement) && (cfg.movement.type in sc.sharedMoves)))
    {
        local name = DungeonCartoon.PickSound(cfg.sounds[event])
        if (name != null)
        {
            name = DungeonCartoon.MusicChanName(name)   // (round 47)
            PrecacheSound(name)
            DungeonCartoon.SoundToPlayer(name, ent, sc.volume, (sc.pitchJitter > 0 && !DungeonCartoon.IsVoiceSound(name)) ? RandomInt(100 - sc.pitchJitter, 100 + sc.pitchJitter) : 100)
        }
        return
    }
    local j = null
    if (event == "attack" || event == "hit")
        j = ("soundJitter" in cfg) ? cfg.soundJitter : DungeonCartoon.SoundCfg.swingJitter // (casters: a narrower spread)
    DungeonCartoon.EmitSound(cfg.sounds[event], ent, pos, j, true)
}

// (round 47 - the user: atksnd "self" left the bubble's pop, the clown's honks, firebombs... heard by all) a class's sound
// played straight (not one of its cfg.sounds events): by the !dc atksnd mode, as PlayRoleSound's
function DungeonCartoon::ClassSound(entry, ent, pos = null, by = null)
{
    local sc = DungeonCartoon.SoundCfg
    if (sc.attackMode != "all")
    {
        if (by == null && ent != null && ent.IsValid() && ent.GetClassname() == "player")
            by = ent
        if (by == null && ("SoundBy" in DungeonCartoon))
            by = DungeonCartoon.SoundBy
        if (sc.attackMode == "self" && by != null && by.IsValid() && by.GetClassname() == "player")
        {
            local nm = DungeonCartoon.PickSound(entry)
            if (nm == null)
                return
            nm = DungeonCartoon.MusicChanName(nm)
            PrecacheSound(nm)
            DungeonCartoon.SoundToPlayer(nm, by, sc.volume, (sc.pitchJitter > 0 && !DungeonCartoon.IsVoiceSound(nm)) ? RandomInt(100 - sc.pitchJitter, 100 + sc.pitchJitter) : 100)
            return
        }
        if (sc.attackMode == "near")
        {
            DungeonCartoon.EmitSound(entry, ent, pos, null, true, sc.nearLevel)
            return
        }
    }
    DungeonCartoon.EmitSound(entry, ent, pos)
}

// (b1, later) a musical note: ClassSound's who-hears-it (!dc atksnd), at exactly `pitch` % - no random jitter (a riff
// out of tune is noise): Nightshade's riff (unlockclasses.nut GothRiffNote)
function DungeonCartoon::ClassNote(entry, p, pitch)
{
    local sc = DungeonCartoon.SoundCfg
    if (!sc.enabled || p == null || !p.IsValid())
        return
    local nm = DungeonCartoon.PickSound(entry)
    if (nm == null)
        return
    if (sc.attackMode == "self")
    {
        DungeonCartoon.SoundToPlayer(nm, p, sc.volume, pitch)
        return
    }
    nm = DungeonCartoon.MusicChanName(nm)
    DungeonCartoon.PrecacheOnce(nm)
    EmitSoundEx({ sound_name = nm, channel = 0, volume = sc.volume, pitch = pitch, entity = p, origin = p.GetCenter(), filter_type = 5,
                  sound_level = (sc.attackMode == "near") ? sc.nearLevel : sc.level })
}

// (round 47: !dc atksnd) a summoned skeleton's sound - `by`: its Necromancer (a player: his, by the mode; a boss's: everyone's)
function DungeonCartoon::PlaySummonSound(event, ent, by = null)
{
    if (!(event in DungeonCartoon.SummonSounds))
        return
    if (by != null && by.IsValid() && by.GetClassname() == "player")
        DungeonCartoon.ClassSound(DungeonCartoon.SummonSounds[event], ent, null, by)
    else
        DungeonCartoon.EmitSound(DungeonCartoon.SummonSounds[event], ent)
}

function DungeonCartoon::PlayEventSound(event, ent)
{
    if (event in DungeonCartoon.EventSounds)
        DungeonCartoon.EmitSound(DungeonCartoon.EventSounds[event], ent)
}

DungeonCartoon.SoundBy <- null   // (round 47: the player whose think / ability is running - atksnd routes class sounds to them)
::DC_SoundsOn  <- function() { DungeonCartoon.SoundCfg.enabled = true }
::DC_SoundsOff <- function() { DungeonCartoon.SoundCfg.enabled = false }

// -----------------------------------------------------------------------
// Hand each class its table, and precache everything at load (map spawn is
// precache-safe timing - same as the model precache in MapManager.nut).
// -----------------------------------------------------------------------
function DungeonCartoon::PrecacheSoundEntry(entry, music = false)
{
    if (entry == null)
        return

    if (typeof entry == "array")
    {
        foreach (e in entry)
            DungeonCartoon.PrecacheSoundEntry(e, music)
        return
    }

    if (entry != "")
    {
        PrecacheSound(entry)
        PrecacheSound(DungeonCartoon.MusicChanName(entry))   // (round 47: the "#" name every combat sound plays by)
    }
}

foreach (role, cfg in DungeonCartoon.Models)
    cfg.sounds <- (role in DungeonCartoon.RoleSounds) ? DungeonCartoon.RoleSounds[role] : null

foreach (tbl in [DungeonCartoon.SummonSounds, DungeonCartoon.EventSounds])
{
    foreach (event, entry in tbl)
        DungeonCartoon.PrecacheSoundEntry(entry)
}

foreach (role, events in DungeonCartoon.RoleSounds)
{
    foreach (event, entry in events)
        DungeonCartoon.PrecacheSoundEntry(entry, true)
}
