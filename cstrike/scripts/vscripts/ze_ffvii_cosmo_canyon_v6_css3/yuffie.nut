if (!("self" in this) && ("EntityThisFixer" in getroottable()) && ::EntityThisFixer != null) this = ::EntityThisFixer;   // HeavysMapPorter: this entity's own scope (no edict) - CS:S port: game_ui has none, Yuffie and Red XIII shared one script (Red XIII ran Yuffie's)
// Added by HeavysMapPorter: CS:S doesn't have this CS:GO input - these CS:S inputs are fired instead
// (the same as the VMF fixes). target = name or entity, inputs = [[input, parameter, extra delay], ...]
// CS:S: global (::), so class methods (kojima's loader.Destroy ...) find them too
::PortFire <- function(target, inputs, delay = 0.0, activator = null, caller = null)
{
	if ("self" in this && self != null)
	{
		if (activator == null) activator = self;
		if (caller == null) caller = self;
	}
	foreach (i in inputs)
	{
		local d = delay + (i.len() > 2 ? i[2] : 0.0);
		local p = (i.len() > 1 && i[1] != null) ? i[1].tostring() : "";
		if (typeof target == "instance")
			EntFireByHandle(target, i[0], p, d, activator, caller);
		else
			DoEntFire(target.tostring(), i[0], p, d, activator, caller);
	}
}

// Added by HeavysMapPorter: CS:S game_text has no SetText -> the script sets the message and shows it
// (a delayed one: Display 0.03 s after it is set). A point_worldtext keeps SetText (CS:S has it there).
// Not AddOutput "message <text>": CS:S AddOutput turns every ':' into ',' and cuts texts after ~250 characters.
::PortSetText <- function(target, text, delay = 0.0, activator = null, caller = null)
{
	text = text.tostring();
	local e = typeof target == "instance" ? target : Entities.FindByName(null, target.tostring());
	if (e != null && e.GetClassname() == "point_worldtext")
		PortFire(target, [["SetText", text]], delay, activator, caller);
	else if (delay <= 0.0 && e != null)
	{
		// now: straight into the game_text(s) and shown at once (no time for another text to come in between)
		if ("self" in this && self != null)
		{
			if (activator == null) activator = self;
			if (caller == null) caller = self;
		}
		local list = [e];
		if (typeof target != "instance")
			for (local t = e; (t = Entities.FindByName(t, target.tostring())) != null;)
				list.append(t);
		foreach (t in list)
		{
			t.__KeyValueFromString("message", text);
			t.AcceptInput("Display", "", activator, caller);
		}
	}
	else
	{
		// later: a script input at that time (the texts wait in 1024 reused slots)
		if (!("PortTextNext" in getroottable()))
		{
			::PortTextQueue <- array(1024, "");
			::PortTextNext <- 0;
		}
		local i = ::PortTextNext;
		::PortTextNext = (i + 1) % ::PortTextQueue.len();
		::PortTextQueue[i] = text;
		PortFire(target, [["RunScriptCode", "self.__KeyValueFromString(\"message\", ::PortTextQueue[" + i + "])"],
			["Display", "", 0.03]], delay, activator, caller);
	}
}

Forward <- false;
Back <- false;
Right <- false;
Left <- false;
Attack1 <- false;
Attack2 <- false;
bAttack2 <- false;
//TICKRATE    <- 0.05
Owner <- null;

Effect <- null;
Rock <- null;
// Rock_CD <- 0.1;
Rock_CD <- 12.0;
Rock_CAN <- true;
// CS:S (fix41): rope and shuriken have their own cooldown now (before: one shared cooldown), shown in the server's
// EntWatch as "Yuffie [rope|shuriken]". EntWatch has fixed cooldowns in its config (12 / 25), so the shuriken with
// a Materia is 50 s (2 x 25, before 45) - EntWatch shows 25 two times.
Rope_CAN <- true;
Shuriken_CAN <- true;
Shuriken_CD <- 25.0;
Shuriken_CD_Materia <- 50.0;
EwShurikenSlot <- null;    // item_spawner_yuffie: its OnUser3 is the shuriken slot in the EntWatch config
au <- true;
g_bBlockRope <- false;

g_bTicking <- false;
g_bFlyTime <- 0.0;
g_vecHookOrigin_Start <- Vector();
g_vecHookOrigin_End <- Vector();
g_hArray <- null;

g_fDistance_Grab <- 550.0;
// g_fDistance_Grab <- 2550.0;

g_fSpeed <- 1000.0;
g_fDistance <- 56.0;
g_fTimeMax <- g_fDistance_Grab / g_fSpeed;
g_fDistance_UpBoost <- 300;
g_fUnGrab_Velocity <- 0.75;
// CS:S (fix48): blocked-pull check - less than this much closer to the hook point in one tick = something stops him
g_fHookMinStep <- 8.0;
g_fHookLastDist <- 0.0;
g_fHookCheckTime <- 0.0;

PickupPending <- null;    // CS:S: the player the item knife was just moved to (pickup not confirmed yet)
PickupTrigger <- null;    // CS:S: the touched pickup trigger, destroyed once the pickup is confirmed
KnifeHome <- null;        // CS:S: where the item knife was, to put it back if the pickup is blocked
PickupRefused <- [];      // CS:S: players whose pickup was blocked this round
PickupTries <- 0;

// CS:S port: how to use it, shown to the new holder for a few seconds after the pickup
function ShowItemHint(text, time = 7.0)
{
    ShowTextTo(Owner, text, time);
}
function ShowTextTo(ply, text, time = 7.0)
{
    if (ply == null || !ply.IsValid())
        return;
    local t = Entities.CreateByClassname("game_text");
    t.__KeyValueFromFloat("x", -1.0);
    t.__KeyValueFromFloat("y", 0.32);
    t.__KeyValueFromVector("color", Vector(255, 255, 255));
    t.__KeyValueFromInt("channel", 3);
    t.__KeyValueFromInt("effect", 0);
    t.__KeyValueFromFloat("fadein", 0.1);
    t.__KeyValueFromFloat("fadeout", 0.5);
    t.__KeyValueFromFloat("holdtime", time);
    t.__KeyValueFromInt("spawnflags", 0);
    t.__KeyValueFromString("message", text);
    EntFireByHandle(t, "Display", "", 1.5, ply, ply);
    EntFireByHandle(t, "Kill", "", time + 3.0, null, null);
}

function PickUp()
{
    if(activator.GetTeam() == 2 ||
    MainScript.GetScriptScope().GetItemByOwner(activator) != null)
    {
        printl("[" + self.GetName() + "] pickup refused: team " + activator.GetTeam() + ", already has an item: " +
            (MainScript.GetScriptScope().GetItemByOwner(activator) != null));   // CS:S port: so it shows why
        return;
    }
    // CS:S: the item knife is handed over first, and the player only gets the item once he really holds it.
    // An EntWatch item ban (eban) blocks that knife pickup - before, the banned player still got the model,
    // stayed frozen and the item script errored (Destroy ...). Now he gets his knife back and nothing else.
    if (Owner != null || PickupPending != null || PickupRefused.find(activator) != null)
        return;
    PortFindHandles();     // CS:S port
    if (Knife == null || !Knife.IsValid())
    {
        printl("[" + self.GetName() + "] pickup refused: the item knife is missing");
        return;
    }
    PickupPending = activator;
    PickupTrigger = caller;
    KnifeHome = Knife.GetOrigin();
    ReplaceKnife(activator);
    PickupTries = 0;
    EntFireByHandle(self, "CallScriptFunction", "PickUpCheck", 0.10, null, null);
}

// CS:S: every 0.1 s for up to 0.8 s: does the player hold the item knife yet?
function PickUpCheck()
{
    local ply = PickupPending;
    if (ply == null)
        return;
    local alive = ply.IsValid() && ply.GetHealth() > 0 && ply.GetTeam() == 3;
    local held = alive && Knife != null && Knife.IsValid() && (Knife.GetOwner() == ply || Knife.GetMoveParent() == ply);
    if (!held && alive && PickupTries < 7)
    {
        PickupTries++;
        EntFireByHandle(self, "CallScriptFunction", "PickUpCheck", 0.10, null, null);
        return;
    }
    PickupPending = null;
    if (!held)
        return PickUpRefused(ply, alive);

    Owner = ply;
    Owner.SetHealth(225);
    Owner.SetMaxHealth(225);
    EntFireByHandle(MainScript, "RunScriptCode", "GetOrAddItemByButton(caller).NewOwner(GetPlayerClassByHandle(activator));", 0.00, Owner, self);   // CS:S port: was GetItemByButton
    if (PickupTrigger != null && PickupTrigger.IsValid())
        PickupTrigger.Destroy();

    SetSkinParametr();

    Freeze();
    SetAnimation(anim_Ultimate);
    Spawning = true;

    ShowItemHint("YUFFIE\nRIGHT CLICK: grappling hook (where you aim, 550 units)\nS + RIGHT CLICK: 4 homing shurikens");
    Tick();
}

// CS:S: the knife wasn't picked up (item ban): knife back on its spot, the player gets his own knife back,
// and he's ignored by this item for the rest of the round (no knife destroying every time he touches it)
function PickUpRefused(ply, alive)
{
    printl("[" + self.GetName() + "] pickup refused: the item knife wasn't picked up (EntWatch item ban?)");
    if (Knife != null && Knife.IsValid() && Knife.GetMoveParent() == null && KnifeHome != null)
        Knife.SetOrigin(KnifeHome);
    if (!alive)
        return;
    PickupRefused.append(ply);
    local eq = Entities.CreateByClassname("game_player_equip");
    eq.__KeyValueFromInt("spawnflags", 1);
    eq.__KeyValueFromString("weapon_knife", "1");
    EntFireByHandle(eq, "Use", "", 0.00, ply, ply);
    EntFireByHandle(eq, "Kill", "", 0.20, null, null);
    ShowTextTo(ply, "YOU CAN'T PICK UP YUFFIE\n(item ban)", 4.0);
}

function Tick()
{
    try
    {
        if(Owner == null || !Owner.IsValid() || Owner.GetHealth() <= 0 || Owner.GetTeam() != 3)
            return SetDeath();

        if(!Spawning && !Casting)
        {
            if(!Jumping)
            {
                // if(TraceLine(Owner.GetOrigin(),GVO(Owner.GetOrigin(),0,0,-48),Hbox)!=1.00)
                //     SetJumpEnd()
                // else
                //     SetFalling()

                if(!g_bTicking)
                {
                    if(Forward || Back || Right || Left)
                    {
                        SetRun();
                    }
                    else
                    {
                        SetIdel();
                    }
                }
            }
        }

        if (g_bTicking)
        {
            local dist = GetDistance3D(g_vecHookOrigin_Start, Owner.GetOrigin());
            // CS:S (fix48): is the pull still getting him closer? (measured once per ~tick, by time)
            local blocked = false;
            if (Time() - g_fHookCheckTime >= 0.04)
            {
                blocked = (g_bFlyTime >= 0.05 && g_fHookLastDist - dist < g_fHookMinStep);
                g_fHookLastDist = dist;
                g_fHookCheckTime = Time();
            }

            if (dist < g_fDistance)
            {
                Owner.SetVelocity(Vector(0, 0, g_fDistance_UpBoost));
                UnHook();
            }
            // CS:S (fix48): out of time, or something he can't pass stops the pull (an invisible clip, a door, an overhang,
            // the ceiling). Before, the full 1000 u/s pull kept pushing him up along it and was let go at full speed:
            // he was thrown high into the air on the spot. Now he's let go with at most the normal arrival boost.
            else if (blocked || g_bFlyTime > g_fTimeMax)
            {
                local vel = Owner.GetVelocity();
                vel.x = vel.x * g_fUnGrab_Velocity;
                vel.y = vel.y * g_fUnGrab_Velocity;
                if (vel.z > g_fDistance_UpBoost)
                    vel.z = g_fDistance_UpBoost;
                Owner.SetVelocity(vel);
                UnHook();
            }
            else
            {
                local dir = (g_vecHookOrigin_Start - Owner.GetOrigin());
                dir.Norm();
                local vel = (dir * g_fSpeed);
                Owner.SetVelocity(vel);

                g_bFlyTime += 0.05;
            }
        }
        // CS:S (fix46): keep the holder hidden like Red XIII - other code (the spawn trigger's human reset, perks,
        // plugins) switched him back, so he was seen next to Yuffie
        if(NetProps.GetPropInt(Owner, "m_nRenderMode") != 10)
            Owner.__KeyValueFromInt("rendermode", 10);
        PortSetText(g_hText, "HP: " + Hbox.GetHealth(), 0, Owner, Owner);
        EntFireByHandle(g_hText, "Display", "", 0, Owner, Owner);
        //printDebug();
        EntFireByHandle(self, "CallScriptFunction", "Tick", 0.05, null, null);
    }
    catch(error)
    {
        printl("[" + self.GetName() + "] Tick error, the item dies: " + error);   // CS:S port: so it shows why
        return SetDeath();
    }
}

function SetDeath()
{
    if(Owner != null && Owner.IsValid() && Owner.GetHealth() > 0)
    {
        UnFreeze();
        EntFireByHandle(self,"Deactivate","",0,null,null);
        EntFire("speedMod", "ModifySpeed", "1", 0, Owner);   // CS:S port: was EntFireByHandle(Freeze ...) - Freeze is a function, not the speedmod
        EntFireByHandle(Owner, "SetDamageFilter", "", 0.00, null, null);
        EntFireByHandle(Owner, "AddOutput", "rendermode 0", 0.00, null, null);
        EntFireByHandle(Owner, "SetHealth", "-1", 0.02, null, null);
    }
    RemoveHook();
    // for (local i = 0; i < Model.len(); i++)
    // {
    //     if(Model[i].IsValid())
    //         Model[i].Destroy();
    // }
    if(Hbox != null && Hbox.IsValid())       // CS:S: may be gone already when the holder dies ("Accessed null instance")
        Hbox.Destroy();
}

ShurikenData <- [];

function ShurikenDataInit()
{
    CreateShuriken(ShurikenData[0][0], ShurikenData[0][1], ShurikenData[0][2], ShurikenData[0][3]);
    ShurikenData.remove(0);
    MainScript.GetScriptScope().Boss_Damage_Item("shuriken");
}

// CS:S: tells the server's EntWatch that a cooldown started (the config hooks OnUser3 of that entity)
function EwSlot(ent, delay = 0.0)
{
    if (ent != null && ent.IsValid() && Owner != null && Owner.IsValid())
        EntFireByHandle(ent, "FireUser3", "", delay, Owner, Owner);
}
function EwShuriken()
{
    if (EwShurikenSlot == null || !EwShurikenSlot.IsValid())
    {
        // the template renames its parts (item_spawner_yuffie&0001 ...) - same suffix as this game_ui's name
        local pre = self.GetPreTemplateName();
        local suf = self.GetName().slice(pre.len());
        EwShurikenSlot = Entities.FindByName(null, "item_spawner_" + pre.slice("item_button_".len()) + suf);
        if (EwShurikenSlot == null)
            EwShurikenSlot = Entities.FindByName(null, "item_spawner_yuffie*");
    }
    return EwShurikenSlot;
}
// the screen flash when an ability is ready again (StartCD did it before)
function ReadyFade()
{
    if (Owner == null || !Owner.IsValid() || Owner.GetHealth() <= 0 || Owner.GetTeam() != 3)
        return;
    if (("g_hFadeItem" in getroottable()) && ::g_hFadeItem != null && ::g_hFadeItem.IsValid())
        EntFireByHandle(::g_hFadeItem, "Fade", "", 0, Owner, Owner);
}

function TryToHook()
{
    if(Spawning ||
    Casting ||
    g_bTicking)
    {
        return;
    }

    if (Back)
    {
        if (!Shuriken_CAN)
            return;
        Shuriken_CAN = false
        local item = GetItemNameIndexByOwner(Owner);
        local delay = 1.4;
        local dir = g_hEye.GetForwardVector();
        for (local i = 0; i < 4; i++)
        {
            ShurikenData.push([Owner, Hbox, dir - Vector(RandomFloat(-0.1, 0.1), RandomFloat(-0.1, 0.1), RandomFloat(-0.1, 0.1)), item]);
            EntFireByHandle(self, "CallScriptFunction", "ShurikenDataInit", 0 + delay, null, null);
            delay += RandomFloat(0.05, 0.1);
        }

        Casting = true;
        ::HeavyGlowFire(Model, "SetAnimation", "suricen", 0, null, null);
        ::HeavyGlowFire(Model, "SetAnimation", "suricen2", 0.55, null, null);
        ::HeavyGlowFire(Model, "SetAnimation", "suricen3", 1.0, null, null);
        EntFireByHandle(Owner, "AddOutPut", "movetype 5", 0, null, null);
        EntFireByHandle(Owner, "AddOutPut", "movetype 2", 2.6, null, null);

        EntFireByHandle(self, "RunScriptCode", "Casting = false;", 3.0, null, null);
        local cd = (item == -1) ? Shuriken_CD : Shuriken_CD_Materia;
        EntFireByHandle(self, "RunScriptCode", "Shuriken_CAN = true; ReadyFade();", cd, null, null);
        EwSlot(EwShuriken());
        if (cd > Shuriken_CD)
            EwSlot(EwShuriken(), Shuriken_CD + 0.05);   // EntWatch: the 2nd 25 s
        return;
    }

    if (!Rope_CAN)
    {
        return;
    }

    if (g_bBlockRope)
    {
        return;
    }

    // Freeze();
    // SetAnimation(anim_Ultimate);
    // Spawning = true;

    // EntFireByHandle(Effect,"Start","",0,null,null);
    // EntFireByHandle(Rock,"Forcespawn","",2,null,null);
    // EntFireByHandle(Effect,"Stop","",3,null,null);

    local vecOrigin = HookTrace(Owner.EyePosition(), g_hEye.GetForwardVector());
    if (vecOrigin == null)      // CS:S (fix49): invisible wall or sky - no hook, no cooldown
        return;
    if (GetDistance3D(vecOrigin, Owner.EyePosition()) > g_fDistance_Grab)
    {
        return;
    }
    Rope_CAN = false

    Idling = false;
    Running = false;


    SetAnimation("jump1");
    SetDefAnimation("jump1");

    g_vecHookOrigin_Start = vecOrigin;
    g_vecHookOrigin_End = Owner.EyePosition();
    CreateRope(self);

    local vel = Owner.GetVelocity();
    local dir = g_hEye.GetForwardVector();
    dir.Norm();
    if (vel.z < 10)
    {
        Owner.SetVelocity(Vector(dir.x, dir.y, 320));
    }

    g_bTicking = true;
    g_bFlyTime = 0.0;
    g_fHookLastDist = GetDistance3D(g_vecHookOrigin_Start, Owner.GetOrigin());   // CS:S (fix48)
    g_fHookCheckTime = Time();
}

// CS:S (fix48/49): where the hook catches. TraceLine only sees the world: it went through invisible player clips
// (88 in this map) and doors / brush walls, so the hook caught the wall behind them and the pull pressed him into
// something he can't pass. Now it catches on what he can see (world, props, doors, brush walls), never on players.
// fix49: an invisible wall (a player clip with nothing visible right behind it) or the sky: no hook at all, so the
// rope can't be used to climb clips or the skybox. A clip hugging a visible surface (around rocks / props) still counts
// as that surface. null = can't hook there.
g_fHookClipGap <- 48.0;
function HookTrace(origin, dir)
{
    if (!("TraceLineEx" in getroottable()))
        return Trace(origin, dir, 10000, Hbox);

    local end = origin + dir * 10000;
    local vis = { start = origin, end = end, mask = 0x400B, ignore = Hbox };    // SOLID | WINDOW | GRATE | MOVEABLE
    local all = { start = origin, end = end, mask = 0x1400B, ignore = Hbox };   // the same + PLAYERCLIP
    TraceLineEx(vis);
    TraceLineEx(all);
    if (!("pos" in vis) || !("pos" in all))
        return Trace(origin, dir, 10000, Hbox);
    if (("startsolid" in all) && all.startsolid)
        return vis.pos;

    // the sky / skybox walls (SURF_SKY2D | SURF_SKY) and invisible solid walls (SURF_NODRAW: toolsinvisible, nodraw)
    if (("surface_flags" in vis) && (vis.surface_flags & 0x86))
        return null;
    // a player clip in front of what he sees, not right on it = an invisible wall
    if ((vis.pos - origin).Length() - (all.pos - origin).Length() > g_fHookClipGap)
        return null;
    return all.pos;
}

function UnHookPre()
{
    if (Spawning)
    {
        return;
    }

	if (g_bTicking)
	{
		local vel = Owner.GetVelocity();
		vel.x = vel.x * g_fUnGrab_Velocity;
		vel.y = vel.y * g_fUnGrab_Velocity;
		vel.z = vel.z * g_fUnGrab_Velocity;
		Owner.SetVelocity(vel);
        UnHook();
	}

}

function RemoveHook()
{
    if (g_hArray == null)       // CS:S port: no rope was thrown yet ("cannot iterate null" when the holder dies)
        return;
    foreach (enitity in g_hArray)
    {
        if (enitity != null &&
        enitity.IsValid())
        {
            EntFireByHandle(enitity, "Kill", "", 0, null, null);
        }
    }
}

function UnHook()
{
    RemoveHook();
    EntFireByHandle(self, "RunScriptCode", "Rope_CAN = true; ReadyFade();", Rock_CD, null, null);
    EwSlot(self);    // EntWatch: rope slot (OnUser3 of this game_ui)

    if(!Spawning && !Casting)
    {
        SetIdel();
    }

	g_bTicking = false;
}
//////////////////////
//    Anims Block   //
//////////////////////
Casting <- false;
Running  <- false;
Idling  <- false;
Spawning<- false;
FlyIng  <- false;
Jumping <- false;
FlyEnd <- true;

anim_Attack         <- "attack";

anim_Idle           <- "idle";
anim_Run_Start      <- "run1";
anim_Run_Idle       <- "run2";

anim_Jump_Start     <- "jump2";
anim_Jump_Idle      <- "falling";
anim_Jump_End       <- "jump3";

anim_Ultimate       <- "item";
/*
attack - атака

jump
fall_up - призимление
falling - падение зацикленное

idle

run - старт анимки
run01 - бег зацикленное
takedamage
voi - ульта
*/
function AnimComplete()
{
    if(Owner == null)return;
    if(Spawning)
    {
        Spawning = false;
        UnFreeze();
        return;
    }
    if(Jumping)
    {
        Jumping = false;
        return;
    }
    if(FlyEnd && FlyIng)
    {
        Running = false;
        Idling = false;
        FlyIng = false;
        return;
    }
}

function SetRun()
{
    Idling = false;
    if(!Running)
    {
        SetDefAnimation(anim_Run_Idle);
        SetAnimation(anim_Run_Start);
    }
    Running = true;
}

function SetJumpStart()
{
    //FlyIng = true;
    //FlyEnd = false;

    if(!Jumping)
    {
        SetDefAnimation(anim_Jump_Idle);
        SetAnimation(anim_Jump_Start);
    }
    Jumping = true;
}

function SetFalling()
{
    FlyEnd = false;
    if(!FlyIng)
    {
        SetDefAnimation(anim_Jump_Idle);
        SetAnimation(anim_Jump_Idle);
    }
    FlyIng = true;
}

function SetJumpEnd()
{
    if(!FlyEnd && FlyIng)
    {
        SetDefAnimation(anim_Idle);
        SetAnimation(anim_Jump_End);
    }
    FlyEnd = true;
}

function SetIdel()
{
    Running = false;
    if(!Idling)
    {
        SetDefAnimation(anim_Idle);
        SetAnimation(anim_Idle);
    }
    Idling = true;
}

function Freeze()
{
   Owner.__KeyValueFromInt("movetype" 5);
}

function UnFreeze()
{
   Owner.__KeyValueFromInt("movetype" 2);    // CS:S port: 2 = walk (1 = isometric skips the stuck check)
}

function ReplaceKnife(ply = null)
{
    if (ply == null)
        ply = Owner;
    local knife = null;
    while((knife = Entities.FindByClassname(knife,"weapon_knife")) != null)
    {
        if(knife.GetOwner() == ply && knife != Knife)
        {
            knife.Destroy();
            break;
        }
    }
    Knife.SetOrigin(ply.GetOrigin() + Vector(0, 0, 32));    // CS:S: weapons 32 units higher
}

function GetStatus()
{
    if(!au)
    {
        return false;
    }
    else
    {
        return true;
    }
}

function CreateRopeCallBack(entities)
{
    g_hArray = entities;
    EntFireByHandle(g_hArray[0], "Toggle", "", 0, null, null);
    g_hArray[1].SetOrigin(g_vecHookOrigin_Start);
    ::HeavyParentFire(g_hArray[2], "SetParent", "!activator", 0.05, Model, Model);
    g_hArray[2].SetOrigin(g_vecHookOrigin_End);
}

function SetSkinParametr()
{
    Owner.__KeyValueFromInt("rendermode" 10);

    // for (local i = 0; i < Model.len(); i++)
    // {
        EntFireByHandle(Model, "RunScriptCode", "HeavyGlowSet(0)", 0, null, null);
    // }
    Hbox.SetOwner(Owner);
    // CS:S port: the hitbox was debris - zombie knives (and grenades) went through it and hit the holder.
    // Interactive debris: knives and bullets hit it, players still walk through it.
    try { Hbox.SetCollisionGroup(3); } catch (e) { NetProps.SetPropInt(Hbox, "m_CollisionGroup", 3); }
    EntFireByHandle(Hbox, "SetDamageFilter", "filter_zombies", 0, null, null);
    EntFireByHandle(Owner, "SetDamageFilter", "filter_no_zombie", 0, null, null);
    EntFireByHandle(self, "Activate", "", 0, Owner, Owner);

    g_hText = Entities.CreateByClassname("game_text");
    g_hText.__KeyValueFromFloat("x", -1.0);    // CS:S port: centered, halfway between the top and the middle
    g_hText.__KeyValueFromFloat("y", 0.25);
    g_hText.__KeyValueFromVector("color", Vector(255, 128, 0));
    g_hText.__KeyValueFromFloat("holdtime", 0.2);
    g_hText.__KeyValueFromInt("channel", 1);
}

function printDebug()
{
    local message = "Forward ";
    message += (Forward) ? "+" : "-";
    message += "\nBack "
    message += (Back) ? "+" : "-";
    message += "\nRight "
    message += (Right) ? "+" : "-";
    message += "\nLeft "
    message += (Left) ? "+" : "-";
    message += "\nIdling "
    message += (Idling) ? "+" : "-";
    message += "\nRunning "
    message += (Running) ? "+" : "-";
    message += "\nFlyIng "
    message += (FlyIng) ? "+" : "-";
    message += "\nJumping "
    message += (Jumping) ? "+" : "-";
    message += "\nFlyEnd "
    message += (FlyEnd) ? "+" : "-";
    ClientPrint(null, 4, message);
}

//////////////////////
//   Handle block   //
//////////////////////
Model <- null;
Hbox <- null;
Knife <- null;
g_hText <- null;
g_hEye <- null;

// CS:S (HeavysMapPorter): prop_dynamic_glow doesn't exist - it became a prop_dynamic + a glow outline copy
// (same name, *_glowshell model). True for the prop that was a prop_dynamic_glow, not for its outline copy.
function IsGlowProp(e)
{
	if (e == null || !e.IsValid())
		return false;
	local c = e.GetClassname();
	if (c == "prop_dynamic_glow")
		return true;
	if (c != "prop_dynamic" || !("HeavyGlowClassOk" in getroottable()))
		return false;
	return ::HeavyGlowClassOk(e, "prop_dynamic_glow");
}

// CS:S port: the item's parts by name if their FireUser1 -> SetHandle didn't come (Knife / Hbox / Model were null:
// "Accessed null instance", and Red XIII killed his holder - every error in Tick kills him)
function PortFindHandles()
{
    local pre = self.GetPreTemplateName();
    local item = pre.slice("item_button_".len());
    local suf = self.GetName().slice(pre.len());
    local find = ("HeavyGlowFindByName" in getroottable()) ? ::HeavyGlowFindByName : function(s, n) { return Entities.FindByName(s, n); };
    if (Knife == null || !Knife.IsValid())
        Knife = find(null, "item_gun_" + item + suf);
    if (Hbox == null || !Hbox.IsValid())
        Hbox = find(null, "item_hbox_" + item + suf);
    if (Effect == null || !Effect.IsValid())
        Effect = find(null, "item_effect_trigger_" + item + suf);
    if (Model == null || !Model.IsValid())
        for (local e = null; (e = Entities.FindByName(e, "item_model_" + item + suf)) != null;)
            if (IsGlowProp(e))
            {
                Model = e;
                break;
            }
    if (g_hEye == null || !g_hEye.IsValid())
        g_hEye = Entities.FindByName(null, "item_center_" + item + suf);
}

function SetHandle()
{
    local name = caller.GetName();
    local clas = caller.GetClassname();
    if(IsGlowProp(caller))   // CS:S: was clas == "prop_dynamic_glow"
    {
        Model = caller;
    }
    else if(clas == "func_physbox_multiplayer")
    {
        Hbox = caller;
    }
    else if(clas == "weapon_knife")
    {
        Knife = caller;
    }
    else if(clas == "func_door")
    {
        g_hEye = caller;
    }
}
function SetDefAnimation(animationName)
{
    // for (local i = 0; i < Model.len(); i++)
    // {
        ::HeavyGlowFire(Model, "SetDefaultAnimation", animationName.tostring(), 0.01, null, null);
    // }
}

function SetAnimation(animationName)
{
    // for (local i = 0; i < Model.len(); i++)
    // {
        ::HeavyGlowFire(Model, "SetAnimation", animationName.tostring(), 0.00, null, null);
    // }
}


function InSight(start,target){if(TraceLine(start,target,self)<1.00)return false;return true;}
function GVO(vec,_x,_y,_z){return Vector(vec.x+_x,vec.y+_y,vec.z+_z);}
::Trace <- function(origin, dir, distance = 4096, filter = null)
{
	return  origin + (dir * (distance * TraceLine(origin, origin + dir * distance, filter)));
}

::GetDistance3D <- function(v1, v2){return sqrt((v1.x-v2.x)*(v1.x-v2.x)+(v1.y-v2.y)*(v1.y-v2.y)+(v1.z-v2.z)*(v1.z-v2.z));}

function OnPostSpawn()
{
    EntFireByHandle(MainScript, "RunScriptCode", "ITEM_OWNER.push(ItemOwner(caller))", 0.05, self, self);
}