// =============================================================================
// Passives.nut - every class's always-on passive. Included by MapManager.nut.
// Each class names its passive in its config (passiveName / passiveDesc - the
// player is told on spawn) and sets it up with EITHER a simple flag the rest
// of the code checks, OR a `passive = { type = ..., numbers... }` table that
// this file acts on.
//
//   class               passive         how
//   human_mage          Kindling        passive.type "kindling": each Fireball hit takes `seconds` off Fire Nova's cooldown
//   human_heal_mage     Blessed Aura    passive.type "blessed_aura": humans within `radius` regain `amount` HP every `interval` s (up to max)
//   human_barbarian     Rage            passive.type "rage": below `below` of max health: speed x`speed`, axe cooldown x`attackRate`; model tinted `tint` + a glow sprite while it lasts
//   human_knight        Plate Armor     flag abilityDamageTaken = 0.75: damage from zombie abilities, skeletons and bosses x0.75
//   human_rogue         Steady Aim      passive.type "steady_aim": every `every`-th crossbow shot deals x`multiplier`
//   human_rogue_hooded  Slippery        flag slowImmune: slows don't apply to her (see ApplySlow)
//   human_ranger        Eagle Eye       passive.type "eagle_eye": an arrow that has flown `range`+ units deals x`multiplier`
//   zombie_warrior      Bone Armor      flags abilityDamageTaken = 0.8 (from human abilities) + knockbackTaken = 0.5 (pushed back half as far)
//   zombie_mage         Arcane Echo     passive.type "arcane_echo": each Fire Bolt hit takes `seconds` off its own cooldown
//   zombie_rogue        Ambush          passive.type "ambush": the first swing after `idle` s without attacking deals x`multiplier`
//   zombie_necromancer  Soul Harvest    passive.type "soul_harvest": heals `heal` HP each time one of their skeletons dies
//   zombie_minion       Bone Shards     passive.type "bone_shards": dying bursts it apart - `damage` to humans within `radius` (never infects)
//   zombie_mummy        The Ankh        passive.type "ankh": once a life, a killing blow leaves him at 1 health, `immune` s untouchable (AnkhDamage)
//   (unused)            Swarm           passive.type "swarm": +`per` speed per other zombie within `radius`, up to +`max`
//
// Showing it: `passiveFx = { particle, time, sparks, gap }` in the class
// config is played where the passive kicks in (the "passive" sound from
// Sounds.nut plays with it): particle for `time` seconds, sparks = a burst of
// engine sparks (env_spark), gap = the least time between two showings.
// Rage instead tints the barbarian red and puts a small red glow on him
// while it lasts (see StartRageFx).
//
// Knife infection is never affected by any of this: any damaging zombie knife
// hit infects. Damage reduction only applies to ability damage, which is
// dealt without counting as a knife hit.
// =============================================================================

// The passive just did something: its particle / sparks at `ent` (or at `pos`)
// and its "passive" sound. Throttled per player by passiveFx.gap.
function DungeonCartoon::ShowPassive(hOwner, cfg, ent, pos = null)
{
    local data = DungeonCartoon.RecordOf(hOwner)
    local fx   = ("passiveFx" in cfg) ? cfg.passiveFx : {}
    local gap  = ("gap" in fx) ? fx.gap : 0.0

    if (data != null)
    {
        if (Time() - data.lastPassiveFx < gap)
            return
        data.lastPassiveFx = Time()
    }

    local at = (ent != null && ent.IsValid()) ? ent.GetCenter() : pos
    if (at == null)
        return

    DungeonCartoon.PassiveParticle(cfg, at)
    if (("sparks" in fx) && fx.sparks)
        DungeonCartoon.FxSparks(at)

    DungeonCartoon.PlayRoleSound(cfg, "passive", ent, pos)
}

// Just the passive's particle (no sound, no throttle) - Blessed Aura shows
// it on every human it heals.
function DungeonCartoon::PassiveParticle(cfg, pos)
{
    if (!("passiveFx" in cfg) || !("particle" in cfg.passiveFx))
        return

    local t = ("time" in cfg.passiveFx) ? cfg.passiveFx.time : 0.5
    DungeonCartoon.FxTimed(pos, cfg.passiveFx.particle, t, t + 1.0)
}

// A burst of engine sparks (env_spark) - the armour passives' "deflect".
function DungeonCartoon::FxSparks(pos)
{
    local h = SpawnEntityFromTable("env_spark", {
        origin      = pos
        MaxDelay    = "0"
        Magnitude   = "2"
        TrailLength = "1"
        spawnflags  = 256 // silent - the passive's own sound plays instead
    })

    if (h == null)
        return

    h.AcceptInput("SparkOnce", "", null, null)
    EntFireByHandle(h, "Kill", "", 0.5, null, null)
}

function DungeonCartoon::PassiveOf(cfg, type)
{
    if (cfg == null || !("passive" in cfg) || cfg.passive == null || cfg.passive.type != type)
        return null
    return cfg.passive
}

function DungeonCartoon::RecordOf(hPlayer)
{
    local sd = DungeonCartoon.SnapRec(hPlayer)   // (round 49: this frame's snapshot - valid and its record, not asked)
    if (sd != null)
        return sd.sOk ? sd : null
    if (hPlayer == null || !hPlayer.IsValid())
        return null
    local idx = hPlayer.entindex()
    return (idx in DungeonCartoon.Players) ? DungeonCartoon.Players[idx] : null
}

// (round 49 - a crowd: asked on every hit for the stats) a player's name read once every 5 s
DC_EveryRound(function() { DungeonCartoon.NameSeen <- {} })
function DungeonCartoon::PlayerName(hPlayer)
{
    local now = Time()
    if (("NameSeen" in DungeonCartoon) && (hPlayer in DungeonCartoon.NameSeen) && now < DungeonCartoon.NameSeen[hPlayer][1])
        return DungeonCartoon.NameSeen[hPlayer][0]
    local n = NetProps.GetPropString(hPlayer, "m_szNetname") // same as hob_cv/main.nut and cold_warm_hot_game/init.nut
    n = (n != null && n != "") ? n : "someone"
    if ("NameSeen" in DungeonCartoon)
        DungeonCartoon.NameSeen[hPlayer] <- [n, now + 5.0]
    return n
}

// A player just died (player_death, before their record is torn down).
function DungeonCartoon::OnPlayerDied(data)
{
    if (data.dying || data.team != DC_ZOMBIE_TEAM || !DungeonCartoon.PowersOn(data))
        return

    // ---- Bone Shards (minion): burst apart, hurting humans close by. The
    // damage has no knife behind it, so it never infects.
    local p = DungeonCartoon.PassiveOf(data.cfg, "bone_shards")
    if (p == null)
        return

    local h   = data.player
    local pos = data.lastPos + Vector(0, 0, 36)
    DungeonCartoon.Fx(pos, p.particle, 1.0)
    DungeonCartoon.PlayRoleSound(data.cfg, "passive", null, pos)

    local hit = 0
    foreach (e in DungeonCartoon.EnemiesNear(h, pos, p.radius, 60.0))
    {
        if (DungeonCartoon.DamageIfEnemy(e, p.damage, h))
            hit++
    }
    if (hit > 0)
        DungeonCartoon.CenterMsg(h, format("Bone Shards hit %d human%s", hit, (hit == 1) ? "" : "s"))
}

DC_EveryRound(function() { DungeonCartoon.MealUp <- {} })
// (2026-10-30 - the user: "Aton and Vanyarins health does not always work sometimes it gets reset somehow?"; "you could just
// sethealth and then also set max_health so the extra 25 health is possible to reach with all characters and can be healed up
// by healers") the meal put them OVER their max - and a heal clamps to the max, even downwards (UpdateHeal...: the first heal
// took the 25 away). Now their max goes up with it, for the round (a Marathon's whole run): MealUp - userid -> true,
// JourneySendHumans sets it; a class changed after setting out keeps it. Only a human's: infected, it's gone.
function DungeonCartoon::MealBonus(data)
{
    local d = DungeonCartoon
    if (d.MealUp.len() > 0 && ("userid" in data) && (data.userid in d.MealUp) && ("team" in data) && data.team == DC_HUMAN_TEAM)
        return d.NpcCfg.mealHealth.tofloat()
    return 0.0
}

function DungeonCartoon::MaxHealthOf(data)
{
    if ("maxHealth" in data.cfg)
        return data.cfg.maxHealth + DungeonCartoon.MealBonus(data)
    // a zombie: whatever zombie reloaded gave it (~10k, 20k for a mother zombie) - the most it's had
    if (("peakHealth" in data) && data.peakHealth > 100.0 && data.player != null && data.player.IsValid() && data.player.GetTeam() == DC_ZOMBIE_TEAM)
        return data.peakHealth
    return 100.0 + DungeonCartoon.MealBonus(data)
}

// Rage's look: the model tinted (passive.tint) and a small glow sprite at
// the chest (passive.glowSprite / glowScale / glowColor). Both stay until
// the rage ends. Nothing in front of the barbarian's own camera.
function DungeonCartoon::StartRageFx(data, p)
{
    if (("tint" in p) && data.prop != null && data.prop.IsValid())
        data.prop.AcceptInput("Color", p.tint, null, null)

    if (!("glowSprite" in p))
        return

    local h = data.player
    local hGlow = SpawnEntityFromTable("env_sprite", {
        origin      = h.GetCenter() + Vector(0, 0, 10)
        model       = p.glowSprite
        rendermode  = 5 // additive
        rendercolor = ("glowColor" in p) ? p.glowColor : "255 40 40"
        renderamt   = 200
        scale       = ("glowScale" in p) ? p.glowScale : 0.35
        spawnflags  = 1
    })

    if (hGlow != null)
    {
        hGlow.AcceptInput("SetParent", "!activator", DungeonCartoon.FxHolder(h), null)
        data.rageFx = hGlow
    }
}

// (round 22 - the user: healers couldn't tell who needs healing) a human below `below` of their max health glows - a
// soft red light on them until they're healed past it.
// (round 28 - the user: "a little icon above the low player so the healers knows who is low and who isnt when they are
// aiming" - instead of the HURT ALLIES line) ...and a cross floats over their head: orange below half health, bigger and
// red below `critical`. Everyone sees it (a sprite can't be shown to some players only).
DungeonCartoon.HurtGlowCfg <- { below = 0.5, sprite = "sprites/light_glow02_add.vmt", color = "255 70 70", scale = 0.6, alpha = 150,
                                icon = "dungeon_cartoon_materials/sprites/hurt_cross.vmt", iconUp = 22.0,
                                critical = 0.25, tiers = [{ color = "255 150 50", scale = 0.17, alpha = 230 }, { color = "255 35 35", scale = 0.23, alpha = 255 }] }
PrecacheModel(DungeonCartoon.HurtGlowCfg.icon)

function DungeonCartoon::HurtGlowUpdate(data)
{
    local h = data.player
    local c = DungeonCartoon.HurtGlowCfg
    local sn_ = ("sAt" in data) && data.sAt == DungeonCartoon.Snap.at   // (round 49: this frame's snapshot - PlayerThink's caller)
    local hpNow = 0.0
    local want = h != null && (sn_ ? (data.sAlive && data.sTeam == DC_HUMAN_TEAM) : (h.IsValid() && h.IsAlive() && h.GetTeam() == DC_HUMAN_TEAM))
        && !data.dying && (hpNow = h.GetHealth()) < DungeonCartoon.MaxHealthOf(data) * c.below
    if (!want)
    {
        DungeonCartoon.HurtGlowOff(data)
        return
    }
    // the cross over their head: which tier (re-made when it changes)
    local tier = (hpNow < DungeonCartoon.MaxHealthOf(data) * c.critical) ? 1 : 0   // (round 49: its health, asked once)
    if (!("hurtIcon" in data))
    {
        data.hurtIcon <- null
        data.hurtTier <- -1
    }
    if (data.hurtIcon == null || !data.hurtIcon.IsValid() || data.hurtTier != tier)
    {
        if (data.hurtIcon != null && data.hurtIcon.IsValid())
            data.hurtIcon.Kill()
        local t = c.tiers[tier]
        local ic = SpawnEntityFromTable("env_sprite", { origin = h.EyePosition() + Vector(0, 0, c.iconUp), model = c.icon, rendermode = 5,
                                                        rendercolor = t.color, renderamt = t.alpha, scale = t.scale, spawnflags = 1 })
        if (ic != null)   // (round 30: on the model - it only turns left and right; the player's own frame tilts with their view)
            ic.AcceptInput("SetParent", "!activator", (data.prop != null && data.prop.IsValid()) ? data.prop : h, null)
        data.hurtIcon = ic
        data.hurtTier = tier
    }
    if (data.hurtFx != null && data.hurtFx.IsValid())
        return
    local g = SpawnEntityFromTable("env_sprite", { origin = h.GetCenter(), model = c.sprite, rendermode = 5, rendercolor = c.color,
                                                   renderamt = c.alpha, scale = c.scale, spawnflags = 1 })
    if (g == null)
        return
    g.AcceptInput("SetParent", "!activator", (data.prop != null && data.prop.IsValid()) ? data.prop : h, null)
    data.hurtFx = g
}

function DungeonCartoon::HurtGlowOff(data)
{
    if (data.hurtFx != null && data.hurtFx.IsValid())
        data.hurtFx.Kill()
    data.hurtFx = null
    if (("hurtIcon" in data) && data.hurtIcon != null)
    {
        if (data.hurtIcon.IsValid())
            data.hurtIcon.Kill()
        data.hurtIcon = null
        data.hurtTier = -1
    }
}

function DungeonCartoon::EndRageFx(data)
{
    if (data.rageFx != null && data.rageFx.IsValid())
        data.rageFx.Kill()
    data.rageFx = null

    // Untint (the same model is kept - rebuilds start untinted anyway).
    local p = DungeonCartoon.PassiveOf(data.cfg, "rage")
    if (p != null && ("tint" in p) && data.prop != null && data.prop.IsValid())
        data.prop.AcceptInput("Color", "255 255 255", null, null)
}

// A player's normal speed changed (Rage, Swarm). If a timed slow/boost is on
// right now (ApplySlow), it's what they return to when that wears off;
// otherwise it applies at once.
function DungeonCartoon::SetBaseSpeed(hPlayer, value)
{
    hPlayer.ValidateScriptScope()
    local sc = hPlayer.GetScriptScope()
    value = DungeonCartoon.SpeedCapped(hPlayer, value)   // (2026-12-22: a zombie's speed capped - core.nut ZombieSpeedCfg)

    if (("dcSlowGen" in sc) && sc.dcSlowGen != 0)
        sc.dcSlowOriginal = value
    else
        NetProps.SetPropFloat(hPlayer, "m_flLaggedMovementValue", value)
}

function DungeonCartoon::BaseSpeedOf(cfg)
{
    return ("speedMultiplier" in cfg) ? cfg.speedMultiplier : 1.0
}

// A player's normal speed right now: the class's speedMultiplier with every
// always-on modifier on top - Rage, Swarm (Passives.nut), Momentum and
// Scurry (Movement.nut). Called whenever one of them changes.
function DungeonCartoon::RefreshBaseSpeed(data)
{
    local cfg = data.cfg
    if (!DungeonCartoon.PowersOn(data)) // zombie powers sealed (a boss is up): plain speed
    {
        DungeonCartoon.SetBaseSpeed(data.player, 1.0)
        return
    }
    local v   = DungeonCartoon.BaseSpeedOf(cfg)

    local rage = DungeonCartoon.PassiveOf(cfg, "rage")
    if (rage != null && data.raging)
        v *= rage.speed

    // Swarm and a War Cry don't stack - whichever is the bigger boost counts.
    local group = 1.0 + data.swarmBonus
    if (Time() < data.rallyUntil && data.rallyMult > group) // War Cry (Movement.nut)
        group = data.rallyMult
    v *= group

    v *= 1.0 + data.momentum

    // Forced March (Movement.nut): faster while no zombie is near
    if (("marching" in data) && data.marching && ("movement" in cfg) && cfg.movement != null && cfg.movement.type == "forced_march")
        v *= data.marchMult

    if (data.scurrying && ("movement" in cfg) && cfg.movement != null && ("speed" in cfg.movement))
        v *= cfg.movement.speed

    v *= DungeonCartoon.HeroSpeedMult(data) // Blessing of Haste, a Speed Tonic (Heroes.nut)

    v *= DungeonCartoon.TavernSpeedMult(data) // quick feet in the Tavern and the Hall (Journey.nut)
    if (("tavernFast" in data) && data.tavernFast && ("maxSpeed" in DungeonCartoon.TavernCfg) && v > DungeonCartoon.TavernCfg.maxSpeed)
        v = DungeonCartoon.TavernCfg.maxSpeed   // (b1: the faster classes capped there)

    DungeonCartoon.SetBaseSpeed(data.player, v)
}

// -----------------------------------------------------------------------
// Checked a few times a second per player, from the shared think.
// -----------------------------------------------------------------------
function DungeonCartoon::UpdatePassives(data, now)
{
    if (now < data.nextPassive)
        return
    data.nextPassive = now + 0.25

    // A War Cry wore off: back to normal speed.
    if (data.rallyUntil > 0.0 && now >= data.rallyUntil)
    {
        data.rallyUntil = 0.0
        DungeonCartoon.RefreshBaseSpeed(data)
    }

    local cfg = data.cfg
    local h   = data.player
    local p   = null

    // ---- Harmony (the Lorekeeper - unlockclasses.nut, 2026-12-21)
    if ((p = DungeonCartoon.PassiveOf(cfg, "harmony")) && ("LoreHarmony" in DungeonCartoon))
    {
        DungeonCartoon.LoreHarmony(data, now, p)
        return
    }

    // ---- Rage (barbarian)
    if (p = DungeonCartoon.PassiveOf(cfg, "rage"))
    {
        local raging = h.GetHealth() < DungeonCartoon.MaxHealthOf(data) * p.below
        if (raging != data.raging)
        {
            data.raging = raging
            DungeonCartoon.RefreshBaseSpeed(data)
            if (raging)
            {
                DungeonCartoon.CenterMsg(h, "RAGE!")
                DungeonCartoon.PlayRoleSound(cfg, "passive", h)
                DungeonCartoon.StartRageFx(data, p)
            }
            else
            {
                DungeonCartoon.EndRageFx(data)
            }
        }
        return
    }

    // ---- Swarm (minion)
    if (p = DungeonCartoon.PassiveOf(cfg, "swarm"))
    {
        local n = 0
        local sd = DungeonCartoon.SnapRec(h)   // (round 49 - every tick a minion: a search and questions each) the snapshot's
        if (sd != null && sd.sAlive)
        {
            local r2 = p.radius * p.radius
            foreach (d in DungeonCartoon.Snap.zombies)
                if (d.player != h && DungeonCartoon.SnapDist2(d, sd.sOrg) <= r2)
                    n++
        }
        else for (local o = null; o = Entities.FindByClassnameWithin(o, "player", h.GetOrigin(), p.radius); )
        {
            if (o != h && o.IsAlive() && o.GetTeam() == DC_ZOMBIE_TEAM)
                n++
        }

        local bonus = n * p.per
        if (bonus > p.max)
            bonus = p.max

        if (bonus != data.swarmBonus)
        {
            data.swarmBonus = bonus
            DungeonCartoon.RefreshBaseSpeed(data)
        }
        return
    }

    // ---- Blessed Aura (heal mage)
    if (p = DungeonCartoon.PassiveOf(cfg, "blessed_aura"))
    {
        if (now < data.nextAura)
            return
        data.nextAura = now + p.interval

        local sd    = DungeonCartoon.SnapRec(h)   // (round 49: this frame's snapshot - the team near, each health asked once)
        local team  = (sd != null && sd.sAlive) ? sd.sTeam : h.GetTeam()
        local names = []
        local near  = []
        if (sd != null && sd.sAlive)
        {
            local r2 = p.radius * p.radius
            foreach (d in DungeonCartoon.SnapTeam(team))
                if (DungeonCartoon.ZoneHas(d.sOrg, sd.sOrg, p.radius))   // (2026-10-18: up and down the same - ZoneHas)
                    near.append([d.player, ("standIn" in d) ? null : d, Vector(d.sOrg.x, d.sOrg.y, d.sCz)])
        }
        else for (local o = null; o = Entities.FindByClassnameWithin(o, "player", h.GetOrigin(), DungeonCartoon.ZoneSearch(p.radius)); )
        {
            if (o.IsAlive() && o.GetTeam() == team && DungeonCartoon.ZoneHas(o.GetOrigin(), h.GetOrigin(), p.radius))
                near.append([o, DungeonCartoon.RecordOf(o), null])
        }

        foreach (on in near)
        {
            local o  = on[0]
            local od = on[1]
            if (od != null && od.dying)
                continue

            local max    = (od != null) ? DungeonCartoon.MaxHealthOf(od) : 100.0
            local hpO    = o.GetHealth()
            local healed = hpO < max

            if (healed)
            {
                local to_ = (hpO + p.amount < max) ? hpO + p.amount : max
                DungeonCartoon.StatHealBy(h, to_ - hpO, o)   // (the round's MVP - Stats.nut)
                o.SetHealth(to_)
                DungeonCartoon.PassiveParticle(cfg, (on[2] != null) ? on[2] : o.GetCenter())
            }

            if (o != h)
                names.append(DungeonCartoon.PlayerName(o) + (healed ? " +" + p.amount : " (full)"))
        }

        if (team == DC_HUMAN_TEAM && ("DummiesNear" in DungeonCartoon))
            foreach (d in DungeonCartoon.DummiesNear(h.GetOrigin(), p.radius))
                DungeonCartoon.DummyHeal(d, p.amount, h)   // (round 30: the Hall's training dummies show it)

        // How many others are in her aura: on her hotbar's passive slot (hotbar.nut - round 26, the user: "only use the
        // new method we added so their UI is more clear" - the names used to fill the middle of her screen)
        data.auraCount <- names.len()
        data.auraCountAt <- now
    }
}

// -----------------------------------------------------------------------
// The basic (left click) attack about to be made: what it deals and what the
// attacker is told if it lands with a bonus. Called from TryAttack.
// Returns { damage, msg } - msg null when it's an ordinary attack.
// -----------------------------------------------------------------------
function DungeonCartoon::PassiveAttack(data)
{
    local cfg = data.cfg
    local out = { damage = ("attackDamage" in cfg) ? cfg.attackDamage : 0.0, msg = null }
    local p   = null

    if (p = DungeonCartoon.PassiveOf(cfg, "steady_aim"))
    {
        data.shotCount++
        if (data.shotCount % p.every == 0)
        {
            out.damage *= p.multiplier
            out.msg     = "Steady Aim!"
        }
    }
    else if (p = DungeonCartoon.PassiveOf(cfg, "ambush"))
    {
        if (Time() - data.lastAttackAt >= p.idle)
        {
            out.damage *= p.multiplier
            out.msg     = "Ambush!"
        }
    }

    return out
}

// Attack cooldown multiplier from passives (Rage).
function DungeonCartoon::PassiveAttackRate(data)
{
    local p = DungeonCartoon.PassiveOf(data.cfg, "rage")
    return (p != null && data.raging) ? p.attackRate : 1.0
}

// A basic homing bolt (Fireball / Fire Bolt) just hit an enemy player.
function DungeonCartoon::OnBoltHit(owner, cfg)
{
    local data = DungeonCartoon.RecordOf(owner)
    if (data == null || data.cfg != cfg)
        return

    local now = Time()
    local p   = null

    if (p = DungeonCartoon.PassiveOf(cfg, "kindling"))
    {
        if (data.nextSecondaryTime > now)
        {
            data.nextSecondaryTime = (data.nextSecondaryTime - p.seconds > now) ? data.nextSecondaryTime - p.seconds : now
            DungeonCartoon.ShowPassive(owner, cfg, owner)
        }
    }
    else if (p = DungeonCartoon.PassiveOf(cfg, "arcane_echo"))
    {
        if (data.nextAttackTime > now)
        {
            data.nextAttackTime = (data.nextAttackTime - p.seconds > now) ? data.nextAttackTime - p.seconds : now
            DungeonCartoon.ShowPassive(owner, cfg, owner)
        }
    }
}

// An arrow that has flown `travelled` units hits: Eagle Eye's bonus, if any.
// Returns the multiplier (1.0 = none).
function DungeonCartoon::ArrowRangeBonus(owner, cfg, travelled)
{
    local p = DungeonCartoon.PassiveOf(cfg, "eagle_eye")
    return (p != null && travelled >= p.range) ? p.multiplier : 1.0
}

// -----------------------------------------------------------------------
// Flags checked by the damage / knockback code.
// -----------------------------------------------------------------------

// Ability damage to `target` after its armour (Plate Armor / Bone Armor).
function DungeonCartoon::ArmoredDamage(target, damage)
{
    if ("DevotionMult" in DungeonCartoon)
        damage *= DungeonCartoon.DevotionMult(target)   // (a Paladin's Devotion Aura - unlockclasses.nut)
    local data = DungeonCartoon.RecordOf(target)
    if (data == null || !("abilityDamageTaken" in data.cfg) || !DungeonCartoon.PowersOn(data))
        return damage

    if (damage > 0.0 && data.cfg.abilityDamageTaken < 1.0)
        DungeonCartoon.ShowPassive(target, data.cfg, target) // sparks + clang (armour - not for the frail heal mage)
    return damage * data.cfg.abilityDamageTaken
}

// (2026-10-16 - the user: "whenever zombies get teleported ... they do recieve KB but their resistance is super high for 2
// seconds after they just exitted a portal to a new room ... to prevent defending that first corridor into a room") a
// zombie sent into a room by its way in (Journey.nut RoomSend) takes `taken` of every push for `time` s
// (the map's own - !dc portal reset; !dc portal changes the live one, kept for the map)
function DungeonCartoon::PortalArrivalDefault()
{
    // (2026-12-22 hotfix - the user: zombies "being pushed back instantly ... they just stand still in the corridor") 5 s,
    // no push at all, and no slow / stun / jump lock either (slows: core.nut ApplySlow, abilities.nut NoJump; one already
    // on them is cleared at the door - journey.nut PortalArrive). Were 3 s, 0.1 of every push, slows went through.
    // v: a newer default replaces the live one at the per-round reload (the cfg is otherwise kept for the map)
    return { v = 2, on = true, time = 5.0, taken = 0.0, slows = true, tellEvery = 2.0 }
}
if (!("PortalArrivalCfg" in DungeonCartoon) || !("v" in DungeonCartoon.PortalArrivalCfg) || DungeonCartoon.PortalArrivalCfg.v < 2)
    DungeonCartoon.PortalArrivalCfg <- DungeonCartoon.PortalArrivalDefault()

// a zombie fresh through a door: slows, stuns and jump locks don't take hold (PortalArrivalCfg.slows)
function DungeonCartoon::ArrivalUnslowable(p)
{
    return p != null && p.IsValid() && p.GetTeam() == DC_ZOMBIE_TEAM && DungeonCartoon.PortalArrivalCfg.slows
        && DungeonCartoon.JustArrived(DungeonCartoon.RecordOf(p))
}

// a zombie fresh through a room's way in: true
function DungeonCartoon::JustArrived(data)
{
    return data != null && ("arriveUntil" in data) && Time() < data.arriveUntil && DungeonCartoon.PortalArrivalCfg.on   // (!dc portal off)
}

// (2026-12-20 - the user: a zombie at the start of a new room's corridor "just gets instantly shot back") abilities kept
// to `taken` already (KnockbackTaken / core.nut's fresh velocity put back), but a plain knife slash didn't: Zombie Reloaded
// throws the zombie by the damage right after this hook. Its run from before the hit is kept and put back a tick later,
// with only `taken` of the throw left. (the hook - MapManager.nut: OnScriptHook_OnTakeDamage; never stops the damage)
function DungeonCartoon::ArrivalKnifeDamage(dt)
{
    local v = ("const_entity" in dt) ? dt.const_entity : null
    local a = ("attacker" in dt) ? dt.attacker : null
    if (v == null || a == null || v == a || !v.IsValid() || !a.IsValid() || !v.IsPlayer() || !a.IsPlayer()
        || v.GetTeam() != DC_ZOMBIE_TEAM || a.GetTeam() != DC_HUMAN_TEAM)
        return
    local inf = ("inflictor" in dt) ? dt.inflictor : null
    if (inf != null && ("ThinkEnt" in DungeonCartoon) && inf == DungeonCartoon.ThinkEnt)
        return   // (an ability's hit - core.nut puts that one back itself)
    local d = DungeonCartoon.RecordOf(v)
    if (!DungeonCartoon.JustArrived(d) || ("arriveV0" in d))
        return   // (several slashes in one tick: the first one's run is the one to keep)
    local u = v.GetAbsVelocity()
    d.arriveV0 <- Vector(u.x, u.y, u.z)
    EntFireByHandle(v, "RunScriptCode", "DungeonCartoon.ArrivalKnifeUndo(self)", 0.0, null, null)   // (a fixed text: no new pooled string)
}

function DungeonCartoon::ArrivalKnifeUndo(p)
{
    if (p == null || !p.IsValid())
        return
    local d = DungeonCartoon.RecordOf(p)
    if (d == null || !("arriveV0" in d))
        return
    local v0 = d.arriveV0
    delete d.arriveV0
    if (!p.IsAlive() || p.GetTeam() != DC_ZOMBIE_TEAM)
        return
    local k = DungeonCartoon.PortalArrivalCfg.taken
    local u = p.GetAbsVelocity()
    p.SetAbsVelocity(Vector(v0.x + (u.x - v0.x) * k, v0.y + (u.y - v0.y) * k, v0.z + (u.z - v0.z) * k))
}

// How much of a push from a human ability `target` takes (Bone Armor: 0.5).
function DungeonCartoon::KnockbackTaken(target)
{
    local data = DungeonCartoon.RecordOf(target)
    local k = DungeonCartoon.KnockbackTakenOwn(data)
    return DungeonCartoon.JustArrived(data) ? k * DungeonCartoon.PortalArrivalCfg.taken : k
}

// the class's own (and its abilities')
function DungeonCartoon::KnockbackTakenOwn(data)
{
    if (data == null || !DungeonCartoon.PowersOn(data))
        return 1.0
    if (("phaseUntil" in data) && Time() < data.phaseUntil)
        return 0.0   // (round 35: the Wraith's Phase - unlockclasses.nut)
    if (("tombUntil" in data) && Time() < data.tombUntil)
        return 0.0   // (round 40: the Mummy in his sarcophagus - abilities.nut MummyTomb)
    if (("rootUntil" in data) && Time() < data.rootUntil)
        return 0.0   // (round 47: the Balrog planted, roaring - unlockclasses.nut DemonRoar)
    if ("knockbackTaken" in data.cfg)
        return (Time() < data.rallyUntil) ? 1.0 : data.cfg.knockbackTaken // War Cry: charging in, guard down
    return (("knockbackImmune" in data.cfg) && data.cfg.knockbackImmune) ? 0.0 : 1.0
}

function DungeonCartoon::IsKnockbackImmune(target)
{
    return DungeonCartoon.KnockbackTaken(target) <= 0.0
}

// MUMMY - the Ankh (round 40; the damage hook - mapmanager.nut): once a life, a blow that would kill him leaves him at 1
// health instead - a golden flash, the ankh over his head, `immune` s untouchable. true: it saved him.
function DungeonCartoon::AnkhDamage(dt)
{
    local victim = ("const_entity" in dt) ? dt.const_entity : null
    if (victim == null || !victim.IsValid() || !victim.IsPlayer() || !victim.IsAlive() || victim.GetTeam() != DC_ZOMBIE_TEAM)
        return false
    local d = DungeonCartoon.RecordOf(victim)
    local a = (d != null && !d.dying) ? DungeonCartoon.PassiveOf(d.cfg, "ankh") : null
    if (a == null || (("ankhUsed" in d) && d.ankhUsed))
        return false
    local hp = victim.GetHealth()
    if (dt.damage < hp)
        return false
    d.ankhUsed <- true
    dt.damage = (hp > 1) ? hp - 1 : 0
    DungeonCartoon.GrantImmunity(victim, a.immune)
    DungeonCartoon.GlowOn(victim, "sprites/light_glow02_add.vmt", a.color, 1.4, a.time)
    DungeonCartoon.BossGlow(victim.GetCenter(), a.color, 1.2, 0.5, 255)
    local ankh = SpawnEntityFromTable("prop_dynamic_override", { origin = victim.GetOrigin() + Vector(0, 0, 98), angles = QAngle(0, victim.EyeAngles().y, 0),
                                                                 model = a.model, solid = 0, disableshadows = 1 })
    if (ankh != null)
    {
        ankh.AcceptInput("SetParent", "!activator", victim, null)
        EntFireByHandle(ankh, "Kill", "", a.time, null, null)
    }
    DungeonCartoon.PlayRoleSound(d.cfg, "passive", null, victim.GetOrigin(), victim)   // (round 47: atksnd - the mummy's own, not whoever hit him)
    DungeonCartoon.CenterMsg(victim, "THE ANKH - death refused! (once a life)", 2.5)
    return true
}

// One of a necromancer's skeletons died (Soul Harvest).
function DungeonCartoon::OnSummonDied(s)
{
    local owner = s.owner
    if (owner == null || !owner.IsValid() || !owner.IsAlive())
        return

    local data = DungeonCartoon.RecordOf(owner)
    if (data == null)
        return

    local p = DungeonCartoon.PassiveOf(data.cfg, "soul_harvest")
    if (p == null)
        return

    // No cap: a zombie's health is whatever the server gives it.
    owner.SetHealth(owner.GetHealth() + p.heal)
    DungeonCartoon.ShowPassive(owner, data.cfg, owner)
}
