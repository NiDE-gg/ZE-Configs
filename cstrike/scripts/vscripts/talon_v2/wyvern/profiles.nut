// ============================================================
// talon/wyvern/profiles.nut - per-creature data for the shared flight body (body.nut)
//
// The body picks flight clips by role (flap / bank / climb / dive / glide / fast glide) and times the
// wingbeat thrust from the downstroke; both differ per model. A profile maps the roles to that
// model's clip names and gives its wingbeat (measured from the wingtip bones: the tip's highest point
// = top of the stroke, its lowest = end of the downstroke). Flap clips listed in flapSet share the
// wingbeat phase when the body switches between them. With the mouth open (breathing) the body plays a
// clip's <name>_maw variant when the model has one (open-jaw copies made by the exporter's --jaw-open).
// ============================================================

::Talon.Profiles <- {
    // Irval, the wyvern: 26-frame wingbeat, downstroke 0.6 -> 1.0 (thrust peak 0.8)
    irval = {
        clips = Talon.IrvalClips
        beatSeconds = Talon.Tuning.BEAT_SECONDS
        beatTop = Talon.Tuning.BEAT_TOP
        beatPeak = Talon.Tuning.BEAT_THRUST_PEAK
        flap = "fly_forwards", flapBankLeft = "fly_bank_left", flapBankRight = "fly_bank_right"
        climb = "fly_up", dive = "dive_forward"     // (mapper 2026-10-05: more natural tail than dive_loop)
        ledgeDive = "dive_loop"     // only the dive straight after dive_from_ledge (a perch dive-off); else dive
        glide = "glide_forward", glideBankLeft = "glide_bank_left", glideBankRight = "glide_bank_right"
        glideFast = "glide_fast_forward", glideFastBankLeft = "glide_fast_bank_left", glideFastBankRight = "glide_fast_bank_right"
        flapPrefix = "fly_"           // every fly_* clip shares the wingbeat
        // shared moves
        hover = "fly_up", stoopFold = "dive_forward", rollLeft = "roll_left", rollRight = "roll_right"
        flinchHeavy = "rebalance_left", flinchLight = "rebalance_right"
    }
    // Unka, the guardian dragon: 34-frame wingbeat (1.42 s), wingtip top at 0.09, bottom at 0.41
    // (measured on fly_forward / hover / fly_up); no fast-glide clips - the normal glide serves
    unka = {
        clips = Talon.UnkaClips
        beatSeconds = 34.0 / 24.0
        beatTop = 0.09
        beatPeak = 0.25
        flap = "fly_forward", flapBankLeft = "bank_left", flapBankRight = "bank_right"
        climb = "fly_up", dive = "dive_forwards"
        glide = "glide_forward", glideBankLeft = "glide_bank_left", glideBankRight = "glide_bank_right"
        glideFast = "glide_forward", glideFastBankLeft = "glide_bank_left", glideFastBankRight = "glide_bank_right"
        flapSet = { fly_forward = 1, bank_left = 1, bank_right = 1, fly_up = 1, hover = 1,
                    fly_forward_maw = 1, fly_up_maw = 1, hover_maw = 1 }
        // shared moves (no rebalance clips: the rolls stand in for the stagger)
        hover = "hover", stoopFold = "dive_down", rollLeft = "roll_left", rollRight = "roll_right"
        stunBegin = "fall_begin", stunLoop = "fall_loop", stunExit = "fall_exit"     // dragon.nut stun
        flinchHeavy = "roll_left", flinchLight = "roll_right"
    }
}
