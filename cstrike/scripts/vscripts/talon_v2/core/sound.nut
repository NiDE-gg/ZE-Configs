// ============================================================
// talon/core/sound.nut - positional dragon audio
//
// Every creature sound is ATTACHED to an entity (EmitSoundEx `entity`), so it is
// spatialised and travels with the wyvern. Fire-patch loops attach to their env_fire.
// The files are mono 44.1 kHz 16-bit WAV (Source only spatialises mono) - converted by
// pipeline/talon_sounds_convert.py; the *_loop_* files carry a cue point (Source loops them).
//
// sound_level = how far it carries (dB style: higher = audible further).
// Channels: one VOICE per wyvern (a new roar cuts the old one), BODY = wings,
// ITEM = footsteps, WEAPON = fire bursts, STATIC = the breath fire loop.
// ============================================================

::Talon.Sound <- {
    DIR = "talon/sfx/"
    CHAN_WEAPON = 1
    CHAN_VOICE = 2
    CHAN_ITEM = 3
    CHAN_BODY = 4
    CHAN_STATIC = 6
    SND_STOP = 4
    lastPick = {}       // bank -> last index (no immediate repeats)
}

// name -> list of files (without extension)
::Talon.Sound.Banks <- {
    roar = [], scream = ["dragon_large_scream", "dragon_large_scream_02", "dragon_large_roar_and_scream"]
    pain = ["dragon_scream_pain_01", "dragon_scream_pain_02", "dragon_scream_pain_03", "dragon_breath_pain_01"]
    fire_blow = [], fire_loop = ["dragon_fire_loop_01", "dragon_fire_loop_02", "dragon_fire_loop_03"]
    breath = ["dragon_breath"]
    wings = [], step = [], purr = ["dragon_purring_01", "dragon_purring_02", "dragon_purring_03"]
    quake = ["dragon_earthquake_01", "dragon_earthquake_02"]
    ult = ["drake_pyrotorrent"]          // Drake's ultimate, channel to fade (14.4 s; mapper 2026-10-12)
    destruction = ["dragon_destruction_01"]
}
for (local i = 1; i <= 22; i++) Talon.Sound.Banks.roar.append(format("dragon_large_roar_%02d", i))
Talon.Sound.Banks.roar.append("dragon_large_roars_01")
for (local i = 1; i <= 12; i++) Talon.Sound.Banks.fire_blow.append(format("dragon_fire_blow_%02d", i))
for (local i = 1; i <= 5; i++) Talon.Sound.Banks.wings.append(format("dragon_wings_flapping_%02d", i))
for (local i = 1; i <= 17; i++) Talon.Sound.Banks.step.append(format("dragon_large_step_%02d", i))

// how each kind plays: channel, sound_level (carry), volume, pitch spread
::Talon.Sound.Kinds <- {
    roar = { chan = 2, level = 150, vol = 1.0, spread = 6 }
    scream = { chan = 2, level = 150, vol = 1.0, spread = 5 }
    pain = { chan = 2, level = 135, vol = 0.9, spread = 6 }
    purr = { chan = 2, level = 85, vol = 0.8, spread = 6 }
    fire_blow = { chan = 1, level = 115, vol = 0.9, spread = 8 }
    breath = { chan = 1, level = 105, vol = 0.9, spread = 5 }
    fire_loop = { chan = 6, level = 100, vol = 0.8, spread = 4 }
    wings = { chan = 4, level = 110, vol = 0.85, spread = 6 }
    step = { chan = 3, level = 105, vol = 0.9, spread = 10 }
    quake = { chan = 3, level = 125, vol = 1.0, spread = 4 }
    destruction = { chan = 0, level = 140, vol = 1.0, spread = 0 }
    ult = { chan = 5, level = 140, vol = 1.0, spread = 0 }
}

::Talon.Sound.Precache <- function()
{
    foreach (bank, files in Banks)
        foreach (f in files) PrecacheSound(DIR + f + ".wav")
}

::Talon.Sound.Pick <- function(bank)
{
    local files = Banks[bank]
    local i = RandomInt(0, files.len() - 1)
    if (files.len() > 1 && (bank in lastPick) && lastPick[bank] == i) i = (i + 1) % files.len()
    lastPick[bank] <- i
    return DIR + files[i] + ".wav"
}

// Play a random sound from `bank` attached to `ent` (positional, follows it).
// basePitch: per-wyvern voice pitch (100 = as recorded). Returns the file played.
::Talon.Sound.On <- function(bank, ent, basePitch = 100, volScale = 1.0)
{
    if (ent == null || !ent.IsValid()) return null
    if (Talon.Director.roundOver) return null       // the restart would orphan it
    local k = Kinds[bank]
    local name = Pick(bank)
    EmitSoundEx({
        sound_name = name
        entity = ent
        channel = k.chan
        sound_level = k.level
        volume = k.vol * volScale
        pitch = basePitch + RandomInt(-k.spread, k.spread)
    })
    return name
}

::Talon.Sound.Stop <- function(name, ent, bank)
{
    if (name == null || ent == null || !ent.IsValid()) return
    EmitSoundEx({ sound_name = name, entity = ent, channel = Kinds[bank].chan, flags = SND_STOP })
}
