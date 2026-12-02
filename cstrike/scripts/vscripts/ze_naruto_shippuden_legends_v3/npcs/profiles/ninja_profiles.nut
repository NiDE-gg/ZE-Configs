if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

// Default melee ninja profile used as the base template for all variants.
if (!("NARUTO_NINJA_PROFILE_DEFAULT" in getroottable())) {
    ::NARUTO_NINJA_PROFILE_DEFAULT <- {
        attackSound = NARUTO_CONST.SOUND_NINJA1_ATTACK,
        hitSound = NARUTO_CONST.SOUND_DAGGER_HIT_FLESH,
        deathSound = NARUTO_CONST.SOUND_NINJA1_DEATH,
        moveSpeed = 350.0,
        baseHealth = 400,
        maxHealth = 7000,
        currentHealth = 400,
        attackDamage = 10.0,
        attackCooldown = 0.8,
        attackHitTime = 0.35,
        attackTotalTime = 0.80,
        isSlideProfile = false,
        slideSpeed = 720.0,
        slideStartTime = 0.14,
        slideLoopTime = 0.42,
        slideEndTime = 0.18,
        slideKnockbackXy = 350.0,
        slideKnockbackZ = 120.0
    };
}

// Heavier fist ninja profile that overrides default melee settings.
if (!("NARUTO_NINJA_PROFILE_FIST" in getroottable())) {
    ::NARUTO_NINJA_PROFILE_FIST <- {
        attackSound = NARUTO_CONST.SOUND_NINJA2_ATTACK,
        hitSound = NARUTO_CONST.SOUND_UNARMED_ATTACK_SMALL,
        deathSound = NARUTO_CONST.SOUND_NINJA2_DEATH,
        moveSpeed = 250.0,
        baseHealth = 500,
        maxHealth = 8000,
        currentHealth = 500,
        attackDamage = 12.0,
        attackCooldown = 1.2,
        attackTotalTime = 1.2
    };
}

// Slide-focused ninja profile used by the female slide variant.
if (!("NARUTO_NINJA_PROFILE_SLIDE" in getroottable())) {
    ::NARUTO_NINJA_PROFILE_SLIDE <- {
        attackSound = NARUTO_CONST.SOUND_NINJA3_ATTACK,
        hitSound = NARUTO_CONST.SOUND_UNARMED_ATTACK_SMALL,
        deathSound = NARUTO_CONST.SOUND_NINJA3_DEATH,
        moveSpeed = 320.0,
        baseHealth = 200,
        maxHealth = 6000,
        currentHealth = 200,
        attackDamage = 10.0,
        attackCooldown = 1.35,
        attackHitTime = 0.0,
        isSlideProfile = true,
        attackTotalTime = 0.14 + 0.42 + 0.18
    };
}

// Boar profile used for the heavier wildlife-style slide attacker.
if (!("NARUTO_NINJA_PROFILE_BOAR" in getroottable())) {
    ::NARUTO_NINJA_PROFILE_BOAR <- {
        attackSound = NARUTO_CONST.SOUND_WILD_BOAR_AGGRO,
        hitSound = NARUTO_CONST.SOUND_UNARMED_ATTACK_SMALL,
        deathSound = NARUTO_CONST.SOUND_WILD_BOAR_DEATH,
        slideStartSound = NARUTO_CONST.SOUND_WILD_BOAR_AGGRO,
        slideLoopSound = NARUTO_CONST.SOUND_HEROIC_LEAP,
        slideEndSound = NARUTO_CONST.SOUND_WILD_BOAR_ATTACK,
        moveSpeed = 285.0,
        baseHealth = 400,
        maxHealth = 7000,
        currentHealth = 400,
        attackDamage = 20.0,
        attackCooldown = 1.8,
        attackHitTime = 0.0,
        isSlideProfile = true,
        slideSpeed = 800.0,
        slideStartTime = 1.3,
        slideLoopTime = 1.5,
        slideEndTime = 1.4,
        slideKnockbackXy = 550.0,
        slideKnockbackZ = 250.0,
        attackTotalTime = 1.3 + 1.5 + 1.4
    };
}

// Kama profile used for the lighter slashing ninja variant.
if (!("NARUTO_NINJA_PROFILE_KAMA" in getroottable())) {
    ::NARUTO_NINJA_PROFILE_KAMA <- {
        attackSound = NARUTO_CONST.SOUND_NINJA1_ATTACK,
        hitSound = NARUTO_CONST.SOUND_DAGGER_HIT_FLESH,
        deathSound = NARUTO_CONST.SOUND_NINJA1_DEATH,
        moveSpeed = 300.0,
        baseHealth = 400,
        maxHealth = 7000,
        currentHealth = 400,
        attackDamage = 10.0,
        attackCooldown = 0.9,
        attackHitTime = 0.35,
        attackTotalTime = 0.80
    };
}

// Returns merged ninja profile settings for the provided profile identifier.
if (!("NarutoGetNinjaProfileSettings" in getroottable())) {
    ::NarutoGetNinjaProfileSettings <- function(profileName) {
        local merged = clone NARUTO_NINJA_PROFILE_DEFAULT;
        local overrides = null;

        if (profileName != null && profileName.find("MaleFistNinja") != null) {
            overrides = NARUTO_NINJA_PROFILE_FIST;
        }
        else if (profileName != null && profileName.find("FemaleSlideNinja") != null) {
            overrides = NARUTO_NINJA_PROFILE_SLIDE;
        }
        else if (profileName != null && profileName.find("Boar") != null) {
            overrides = NARUTO_NINJA_PROFILE_BOAR;
        }
        else if (profileName != null && profileName.find("Kama") != null) {
            overrides = NARUTO_NINJA_PROFILE_KAMA;
        }

        if (overrides != null) {
            foreach (key, value in overrides) {
                merged[key] <- value;
            }
        }

        return merged;
    };
}
