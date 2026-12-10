// NiDE entWatch support for ze_atix_panic_on_steroids_v1a
// Included into the "manager" scope (deez.nut) by the map stripper every round.
// entWatch-4 registers items by m_iHammerID at spawn, so every tracked item has to
// spawn with its hammerid already set:
//   - CT pistols: hammerid injected into the SpawnEntityFromTable call of CreateCtItem
//   - powerups:   the buyer's knife is swapped for a fresh knife spawned with the
//                 powerup hammerid before the powerup is applied to it
// Items with a use key also get a logic_relay "button" (hammerid + 100) that is
// triggered with the holder as activator whenever the map runs the item's use.

local S = this;

::atx_mgr <- self;
::atx_jobs <- {};
::atx_jobid <- 0;
::atx_mismatch <- {};
::atx_hid <- null;
::atx_last <- null;

::ATX_PU_MIN <- 11111000;
::ATX_PU_MAX <- 11111007;
::ATX_BTN_OFFSET <- 100;

if(!("atx_sef" in getroottable()))
{
    ::atx_sef <- ::SpawnEntityFromTable;
}

if(!("atx_cc" in getroottable()) || ::atx_cc == null || !::atx_cc.IsValid())
{
    ::atx_cc <- Entities.CreateByClassname("point_clientcommand");
}

::SpawnEntityFromTable <- function(cls, tbl)
{
    local tag = (::atx_hid != null && cls == ::ct_item_class);
    if(tag)
    {
        tbl.hammerid <- ::atx_hid.tointeger();
    }
    local ent = ::atx_sef(cls, tbl);
    if(tag)
    {
        ::atx_last = ent;
    }
    return ent;
}

::AtxSpawnButton <- function(hid, weapon)
{
    local btn = ::atx_sef("logic_relay", {
        targetname = "atx_ew_btn"
        hammerid = hid.tointeger() + ::ATX_BTN_OFFSET
        spawnflags = 0
    });
    btn.ValidateScriptScope();
    btn.GetScriptScope().atx_w <- weapon;
    return btn;
}

::AtxDestroyButton <- function(weapon)
{
    if(!weapon || !weapon.IsValid()) return;
    local sc = weapon.GetScriptScope();
    if(sc && ("atx_btn" in sc) && sc.atx_btn && sc.atx_btn.IsValid())
    {
        sc.atx_btn.Destroy();
    }
}

foreach(it in ::item_list)
{
    if(it.ON_USE && it.ON_USE.find("AtxUsed") == null)
    {
        it.ON_USE = "AtxUsed();" + it.ON_USE;
    }
}

S.AtxUsed <- function()
{
    local w = activator;
    if(!w || !w.IsValid()) return;
    local sc = w.GetScriptScope();
    if(!sc || !("atx_btn" in sc) || !sc.atx_btn || !sc.atx_btn.IsValid()) return;
    local p = w.GetOwner();
    if(!p || !p.IsValid()) return;
    local ps = p.GetScriptScope();
    if(ps && ("use_freeze" in ps) && ps.use_freeze != 0) return;
    EntFireByHandle(sc.atx_btn, "Trigger", "", 0, p, p);
}

local atxOrigCreate = S.CreateCtItem;
S.CreateCtItem = function(holster, item_table)
{
    ::atx_hid = (("HAMMERID" in item_table) && item_table.HAMMERID) ? item_table.HAMMERID : null;
    ::atx_last = null;
    local r = atxOrigCreate.call(this, holster, item_table);
    local pistol = ::atx_last;
    local hid = ::atx_hid;
    ::atx_hid = null;
    ::atx_last = null;
    if(hid != null && item_table.ON_USE && pistol && pistol.IsValid())
    {
        pistol.ValidateScriptScope();
        pistol.GetScriptScope().atx_btn <- ::AtxSpawnButton(hid, pistol);
    }
    return r;
}

S.AtxWouldSucceed <- function(player, name, limit, score)
{
    if(!player || !player.IsValid() || !player.IsPlayer()) return false;
    if(player.GetClassname() != "player") return false;

    local lim = limit;
    if(::SkyboxesTime[::skyIdx] == "extinction" && player.GetTeam() == 3) lim *= 2;
    if((name in ::PowerUpLimitTab) && ::PowerUpLimitTab[name] == lim) return false;

    player.ValidateScriptScope();
    local ps = player.GetScriptScope();
    if(!("level" in ps) || ps.level < score) return false;

    local knife = GetPlayerKnife(player);
    if(!knife) return false;
    knife.ValidateScriptScope();
    local ks = knife.GetScriptScope();
    if(("item_history" in ks) && ("roundcount" in ks) && ks.roundcount == ::roundcount
        && (name in ks.item_history) && ks.item_history[name] > 0) return false;
    if(("item" in ks) && ks.item == name) return false;

    return true;
}

local atxOrigSetup = S.SetupPowerupUser;
::atx_orig_setup <- atxOrigSetup;

S.SetupPowerupUser = function(player, name, hammerid, description, indicatorName, limit, score, hp, damage, model, speed, grav, tp_dest, cd, tick, init_call, use_call, tick_call = null, isMotherZM = null)
{
    local args = [this, player, name, hammerid, description, indicatorName, limit, score, hp, damage, model, speed, grav, tp_dest, cd, tick, init_call, use_call, tick_call, isMotherZM];

    if(!hammerid || !AtxWouldSucceed(player, name, limit, score))
    {
        return atxOrigSetup.acall(args);
    }

    local ps = player.GetScriptScope();
    if(("atx_pending" in ps) && ps.atx_pending) return false;

    local shouldtp = true;
    if("donttp" in ps) shouldtp = !ps.donttp;
    if(shouldtp)
    {
        player.SetAbsOrigin(tp_dest);
        player.SetVelocity(Vector(0, 0, 0));
    }
    ps.donttp <- true;

    local old = GetPlayerKnife(player);
    local keep = {};
    local os = old.GetScriptScope();
    foreach(k in ["item", "item_history", "item_history_count", "roundcount"])
    {
        if(k in os) keep[k] <- os[k];
    }
    ::AtxDestroyButton(old);
    NetProps.SetPropString(old, "m_iszScriptThinkFunction", "");
    old.Destroy();

    local nk = ::atx_sef("weapon_knife", {
        origin = player.GetOrigin() + Vector(0, 0, 32)
        hammerid = hammerid.tointeger()
    });
    nk.ValidateScriptScope();
    local ns = nk.GetScriptScope();
    foreach(k, v in keep) ns[k] <- v;
    if("item" in ns) ns["ItemUpdate"] <- function(){};

    local btn = null;
    if(use_call && cd)
    {
        btn = ::AtxSpawnButton(hammerid, nk);
        ns.atx_btn <- btn;
        args[17] = "AtxUsed();" + use_call;
    }

    ps.atx_pending <- true;
    ::atx_jobid++;
    ::atx_jobs[::atx_jobid] <- {
        player = player
        team = player.GetTeam()
        knife = nk
        btn = btn
        args = args
        tries = 0
    };
    EntFireByHandle(::atx_mgr, "RunScriptCode", "AtxPoll(" + ::atx_jobid + ")", 0.03, null, null);
    return true;
}

S.AtxFailJob <- function(j)
{
    if(j.knife && j.knife.IsValid() && j.knife.GetOwner() == null) j.knife.Destroy();
    if(j.btn && j.btn.IsValid()) j.btn.Destroy();
    local p = j.player;
    if(p && p.IsValid())
    {
        local ps = p.GetScriptScope();
        ps.atx_pending <- false;
        ps.donttp <- false;
        if(p.IsAlive())
        {
            EntFireByHandle(::atx_mgr, "RunScriptCode", "AtxGivePlainKnife()", 0.05, p, null);
            ::SoundManager.PlaySoundClient("common/stuck2.wav", p);
        }
    }
}

S.AtxPoll <- function(id)
{
    if(!(id in ::atx_jobs)) return;
    local j = ::atx_jobs[id];
    local p = j.player;
    local alive = p && p.IsValid() && p.IsAlive() && p.GetTeam() == j.team;

    if(alive && j.knife.IsValid() && j.knife.GetOwner() == p)
    {
        delete ::atx_jobs[id];
        p.GetScriptScope().atx_pending <- false;
        if(p.GetTeam() == 2)
        {
            EntFireByHandle(::atx_cc, "Command", "use weapon_knife", 0, p, p);
        }
        if(!::atx_orig_setup.acall(j.args))
        {
            ::AtxDestroyButton(j.knife);
            j.knife.Destroy();
            EntFireByHandle(::atx_mgr, "RunScriptCode", "AtxGivePlainKnife()", 0.05, p, null);
        }
        return;
    }

    j.tries++;
    if(!alive || !j.knife.IsValid() || j.tries > 50)
    {
        delete ::atx_jobs[id];
        AtxFailJob(j);
        return;
    }

    EntFireByHandle(::atx_mgr, "RunScriptCode", "AtxPoll(" + id + ")", 0.03, null, null);
}

S.AtxGivePlainKnife <- function()
{
    local p = activator;
    if(!p || !p.IsValid() || !p.IsAlive()) return;
    if(GetPlayerKnife(p)) return;
    GivePlayerWeapon(p, "weapon_knife");
    if(p.GetTeam() == 2)
    {
        EntFireByHandle(::atx_cc, "Command", "use weapon_knife", 0.1, p, p);
    }
}

S.AtxTick <- function()
{
    for(local b; b = Entities.FindByName(b, "atx_ew_btn");)
    {
        local sc = b.GetScriptScope();
        if(!sc || !("atx_w" in sc) || !sc.atx_w || !sc.atx_w.IsValid())
        {
            b.Destroy();
        }
    }

    local seen = {};
    for(local k; k = Entities.FindByClassname(k, "weapon_knife");)
    {
        local hid = NetProps.GetPropInt(k, "m_iHammerID");
        if(hid < ::ATX_PU_MIN || hid > ::ATX_PU_MAX) continue;

        local owner = k.GetOwner();
        local sc = k.GetScriptScope();
        if(!owner || !owner.IsValid() || !sc || !("team" in sc)) continue;

        local idx = k.entindex();
        if(owner.GetTeam() == sc.team)
        {
            continue;
        }

        seen[idx] <- true;
        if(!(idx in ::atx_mismatch)) ::atx_mismatch[idx] <- Time();

        if(IsMotherZM(owner) && Time() - ::atx_mismatch[idx] < 2.0) continue;
        if(("atx_pending" in owner.GetScriptScope()) && owner.GetScriptScope().atx_pending) continue;

        ::AtxDestroyButton(k);
        NetProps.SetPropString(k, "m_iszScriptThinkFunction", "");
        k.Destroy();
        EntFireByHandle(::atx_mgr, "RunScriptCode", "AtxGivePlainKnife()", 0.05, owner, null);
    }

    local stale = [];
    foreach(idx, t in ::atx_mismatch)
    {
        if(!(idx in seen)) stale.append(idx);
    }
    foreach(idx in stale) delete ::atx_mismatch[idx];

    EntFireByHandle(::atx_mgr, "RunScriptCode", "AtxTick()", 0.5, null, null);
}

EntFireByHandle(::atx_mgr, "RunScriptCode", "AtxTick()", 1.0, null, null);
