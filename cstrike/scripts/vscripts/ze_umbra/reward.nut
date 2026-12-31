// reward.nut - kill, assist and boss rewards, top NPC damage of the last round

::NPCR_TOP <- [];
if (("NPCR" in getroottable()) && ("top" in ::NPCR))
{
	foreach (p, s in ::NPCR.top) if (s.dmg >= 1.0) ::NPCR_TOP.push({ p = p, name = s.name, dmg = s.dmg });
	::NPCR_TOP.sort(@(a, b) b.dmg <=> a.dmg);
}

if ("NPCR_Clear" in getroottable()) ::NPCR_Clear();

::NPCR <- {

	VALUES = {    // points and money per NPC kill
		knight_      = { points = 4, min = 50,  max = 120 }
		mimic_       = { points = 4, min = 50,  max = 120 }
		serpentman_  = { points = 4, min = 50,  max = 120 }
		basalisk_    = { points = 4, min = 50,  max = 120 }
		andre_       = { points = 4, min = 500, max = 500 }
		black_knife_ = { points = 4, min = 200, max = 400 }
		massofsouls_ = { points = 4, min = 80,  max = 160 }
		beast_       = { points = 4, min = 400, max = 600 }
	}
	DEFAULT_VALUE = { points = 4, min = 50, max = 120 }
	ASSIST_MIN   = 30
	ASSIST_MAX   = 80
	ASSISTS = {    // assist money of the big NPCs
		andre_       = { min = 250, max = 250 }
		black_knife_ = { min = 100, max = 200 }
		beast_       = { min = 200, max = 300 }
	}
	ASSIST_POINTS = 2    // scoreboard points per assist
	TOP_X     = 0.015
	TOP_Y     = 0.25
	TOP_DELAY = 4.0
	TOP_HOLD  = 12.0    // top damage display time (s)
	TOP_NAME  = 18
	GAIN         = 1.25    // kill and assist money, every mode
	MODE_GAIN    = 1.5    // extra money in marathon and extreme

	BOSSES = {    // boss rewards, marathon and extreme only
		eidolon      = { name = "Eidolon",         money = 1250, hits = ["skeleton_guardian_Hitbox", "phase_2_sk_phyxbox"], end = "phase2_sk_death_relay", out = "OnTrigger" }
		vermisanguis = { name = "Vermisanguis",    money = 1500, hits = ["vermisanguis_Hitbox"],   end = "vermisanguis_Hitbox",   out = "OnBreak" }
		gundyr       = { name = "Champion Gundyr", money = 1750, hits = ["gundyr_Hitbox"],         end = "gundyr_Hitbox",         out = "OnBreak" }
		mycelar      = { name = "Mycelar",         money = 2000, hits = ["drowned_warden_Hitbox"], end = "drowned_warden_Hitbox", out = "OnBreak" }
		vaelthar     = { name = "Vaelthar",        money = 2250, hits = ["x_dragon_Hitbox"],       end = "x_dragon_Hitbox",       out = "OnBreak" }
		skelvryn     = { name = "Skelvryn",        money = 2500, hits = ["bone_dragon_Hitbox", "bone_dragon_energy_hitbox"], end = "bone_dragon_Hitbox", out = "OnBreak" }
	}
	ASSIST_SHARE = 0.05    // minimum share of the damage for an assist
	FIND_MONEY   = 250
	REWARD_BOTS  = false
	SECRET_DELAY = 1.2
	LEVER_DELAY  = 0.2
	TICK         = 0.1
	DEATH_WAIT   = 0.5
	HOOK_EVERY   = 1.0
	NAMES = {
		knight_      = "a Knight"
		mimic_       = "a Mimic"
		serpentman_  = "a Serpent Acolyte"
		andre_       = "Andre"
		basalisk_    = "a Basilisk"
		beast_       = "an Abyssal Beast"
		black_knife_ = "an Assassin"
		massofsouls_ = "a Mass of Souls"
	}

	FINDS = [ "s1_once_book01", "s1_once_book02", "s1_once_book03",
	          "s2_once_stone01", "s2_once_amber02", "s2_once_flower03", "s2_once_heart04" ]

	SECRETS = {
		s1_trueend_counter          = "found the last mystic book and revealed the secret of the Grim Archive"
		s2_counter_trueending_spawn = "collected the last dragon relic and unlocked the Dragonlords Ruins"
	}

	LEVERS = [ "s1_button", "s2_button", "t_s1_button", "t_s2_button", "s1_underground_path_but" ]

	secrets_hooked = {}
	levers_hooked = {}
	hook_t  = -100.0
	stats   = {}
	top     = {}
	hooked  = {}
	boss_hooked = {}
	boss_by = {}
	finds_hooked = {}
	gt_done = false
	scores  = {}
	mgr     = null
};

::NPCR_Human <- function(p)
{
	if (p == null || !p.IsValid() || p.GetClassname() != "player" || p.GetTeam() != 3) return false;
	return ::NPCR.REWARD_BOTS || !IsPlayerABot(p);
}

::NPCR_Name <- function(p)
{
	local n = NetProps.GetPropString(p, "m_szNetname"), out = "";
	for (local i = 0; i < n.len(); i++)
	{
		local c = n[i];
		if (c >= 0 && c < 32) continue;
		out += (c == '%') ? " " : c.tochar();
	}
	return (out == "") ? "A player" : out;
}

::NPCR_Give <- function(p, money, points)
{
	local R = ::NPCR;
	if (points > 0)
	{
		if (!(points in R.scores) || !R.scores[points].IsValid())
			R.scores[points] <- SpawnEntityFromTable("game_score", { targetname = "npcr_score_" + points, points = points, spawnflags = 0 });
		EntFireByHandle(R.scores[points], "ApplyScore", "", 0.0, p, p);
	}
	if (money > 0)
	{
		::NPCR_Stat(p, "money", money);
		local cash = NetProps.GetPropInt(p, "m_iAccount") + money;
		NetProps.SetPropInt(p, "m_iAccount", cash);
	}
}

::NPCR_Stat <- function(p, key, n)
{
	local S = ::NPCR.stats;
	if (!(p in S)) S[p] <- { kills = 0, assists = 0, money = 0 };
	S[p][key] += n;
}

::NPCR_Mode <- function() { return (("MARA" in getroottable()) && ::MARA.active) || (("EXTR_ON" in getroottable()) && ::EXTR_ON); }
::NPCR_Rand <- function(a, b)
{
	local g = RandomInt(a / 10, b / 10) * ::NPCR.GAIN;
	if (::NPCR_Mode()) g *= ::NPCR.MODE_GAIN;
	return (g + 0.5).tointeger() * 10;
}

::NPCR_OnDeath <- function(npc, t)
{
	local R = ::NPCR;
	local what = (t.prefix in R.NAMES) ? R.NAMES[t.prefix] : "an enemy";
	if (!t.scope.KILLED) return;
	local killer = ::NPCR_Human(t.last) ? t.last : null;

	if (killer != null)
	{
		local v = (t.prefix in R.VALUES) ? R.VALUES[t.prefix] : R.DEFAULT_VALUE;
		local gain = ::NPCR_Rand(v.min, v.max);
		::NPCR_Give(killer, gain, v.points);
		::NPCR_Stat(killer, "kills", 1);

		ClientPrint(killer, 3, "\x07DFCE34[KILL]\x07C4C9CF You slew\x07B33A3A " + what
			+ "\x07C4C9CF and earned\x0740FF3D $" + gain + "\x07C4C9CF (+" + v.points + " points)");
	}

	local sum = 0.0;
	foreach (p, d in t.dmg) sum += d;
	if (sum <= 0.0) return;
	foreach (p, d in t.dmg)
	{
		if (p == killer || !::NPCR_Human(p) || d / sum < R.ASSIST_SHARE) continue;
		local v = (t.prefix in R.ASSISTS) ? R.ASSISTS[t.prefix] : { min = R.ASSIST_MIN, max = R.ASSIST_MAX };
		local a = ::NPCR_Rand(v.min, v.max);
		::NPCR_Give(p, a, R.ASSIST_POINTS);
		::NPCR_Stat(p, "assists", 1);
		ClientPrint(p, 3, "\x07DFCE34[ASSIST]\x07C4C9CF You helped slay\x07B33A3A " + what + "\x07C4C9CF :\x0740FF3D +$" + a + "\x07C4C9CF (+" + R.ASSIST_POINTS + " points)");
	}
}

::NPCR_Hook <- function(npc, sc)
{
	local h = sc.HITBOX;
	h.ValidateScriptScope();
	local hs = h.GetScriptScope();
	local first = !("NPCR_Hit" in hs);
	hs.NPCR_NPC <- npc;
	hs.NPCR_Hit <- function()
	{
		if (!(NPCR_NPC in ::NPCR.hooked)) return;
		local t = ::NPCR.hooked[NPCR_NPC];

		local hp = (self != null && self.IsValid()) ? self.GetHealth() : 0;
		if (hp < 0) hp = 0;
		local d = t.hp - hp;
		t.hp = hp;
		if (!::NPCR_Human(activator)) return;
		t.last = activator;
		if (d <= 0) return;
		t.dmg[activator] <- ((activator in t.dmg) ? t.dmg[activator] : 0.0) + d;
		local T = ::NPCR.top;
		if (!(activator in T)) T[activator] <- { name = ::NPCR_Name(activator), dmg = 0.0 };
		T[activator].dmg += d;
	};
	if (first) h.ConnectOutput("OnHealthChanged", "NPCR_Hit");
	::NPCR.hooked[npc] <- { prefix = sc.NAME_PREFIX, last = null, hitbox = h, scope = sc, hp = h.GetHealth(), dmg = {}, gone_t = -1.0 };
}

::NPCR_IsDead <- function(npc, t)
{
	if (t.scope.KILLED) return true;
	if (npc.IsValid() && t.hitbox.IsValid()) return false;

	if (t.gone_t < 0.0) t.gone_t = Time();
	return Time() - t.gone_t >= ::NPCR.DEATH_WAIT || Time() < t.gone_t;
}

::NPCR_HookBosses <- function()
{
	local R = ::NPCR;
	if (!::NPCR_Mode()) return;
	foreach (id, b in R.BOSSES)
	{
		foreach (n in b.hits)
		{
			local h = null;
			while ((h = Entities.FindByName(h, n)) != null)
			{
				if (h in R.boss_hooked) continue;
				R.boss_hooked[h] <- true;
				h.ValidateScriptScope();
				local hs = h.GetScriptScope();
				hs.NPCR_BID <- id;
				hs.NPCR_BossHit <- function()
				{
					if (!::NPCR_Human(activator)) return;
					if (!(NPCR_BID in ::NPCR.boss_by)) ::NPCR.boss_by[NPCR_BID] <- {};
					::NPCR.boss_by[NPCR_BID][activator] <- true;
				};
				h.ConnectOutput("OnHealthChanged", "NPCR_BossHit");
			}
		}

		local key = "end_" + id, e = null;
		if (key in R.boss_hooked) continue;
		while ((e = Entities.FindByName(e, b.end)) != null)
		{
			if (EntityOutputs.GetNumElements(e, b.out) <= 0) continue;
			R.boss_hooked[key] <- true;
			EntityOutputs.AddOutput(e, b.out, "npcr_manager", "RunScriptCode", "::NPCR_BossDead(`" + id + "`)", 0.5, 1);
			break;
		}
	}
}

::NPCR_BossDead <- function(id)
{
	local R = ::NPCR;
	if (!(id in R.boss_by)) return;
	local b = R.BOSSES[id], who = R.boss_by[id];
	delete R.boss_by[id];
	foreach (p, x in who)
	{
		if (!::NPCR_Human(p)) continue;
		::NPCR_Give(p, b.money, 0);
		ClientPrint(p, 3, "\x07DFCE34[BOSS]\x07C4C9CF You helped defeat\x07B33A3A " + b.name + "\x07C4C9CF and earned\x0740FF3D $" + b.money);
	}
}

::NPCR_HookFinds <- function()
{
	local R = ::NPCR;
	foreach (name in R.FINDS)
	{
		if (name in R.finds_hooked) continue;
		local e = Entities.FindByName(null, name);
		if (e == null) continue;
		R.finds_hooked[name] <- true;
		e.ValidateScriptScope();
		local first = !("NPCR_Found" in e.GetScriptScope());
		e.GetScriptScope().NPCR_Found <- function()
		{
			if (::NPCR_Human(activator)) ::NPCR_Give(activator, ::NPCR.FIND_MONEY, 0);
		};
		if (first) e.ConnectOutput("OnStartTouch", "NPCR_Found");
	}
}

::NPCR_SecretMsg <- function(p, name)
{
	if (!::NPCR_Human(p) || !(name in ::NPCR.SECRETS)) return;
	ClientPrint(null, 3, "\x07DFCE34[SECRET]\x07FFFFFF " + ::NPCR_Name(p) + "\x07DFCE34 " + ::NPCR.SECRETS[name]);
}

::NPCR_HookSecrets <- function()
{
	local R = ::NPCR;
	foreach (name, txt in R.SECRETS)
	{
		if (name in R.secrets_hooked) continue;
		local e = Entities.FindByName(null, name);
		if (e == null) continue;
		R.secrets_hooked[name] <- true;
		e.ValidateScriptScope();
		local es = e.GetScriptScope();
		local first = !("NPCR_Secret" in es);
		es.NPCR_SNAME <- name;
		es.NPCR_Secret <- function()
		{
			if (!::NPCR_Human(activator) || ::NPCR.mgr == null || !::NPCR.mgr.IsValid()) return;
			EntFireByHandle(::NPCR.mgr, "RunScriptCode", "::NPCR_SecretMsg(activator, \"" + NPCR_SNAME + "\")", ::NPCR.SECRET_DELAY, activator, activator);
		};
		if (first) e.ConnectOutput("OnHitMax", "NPCR_Secret");
	}
}

::NPCR_NameMsg <- function(msg, who)
{
	if (msg.find("mystic book") == null && msg.find("dragon relic") == null) return msg;
	local i = msg.find("A player");
	if (i == null) return msg;

	local col = "";
	local j = msg.find("\x07");
	while (j != null && j < i) { col = msg.slice(j, j + 7); j = msg.find("\x07", j + 1); }
	return msg.slice(0, i) + "\x07FFFFFF" + who + col + msg.slice(i + 8) + "\x0740FF3D (+$" + ::NPCR.FIND_MONEY + ")";
}

::NPCR_LeverMsg <- function(p)
{
	if (!::NPCR_Human(p)) return;
	ClientPrint(null, 3, "\x07C4A75A[LEVER]\x07FFFFFF " + ::NPCR_Name(p) + "\x07C4C9CF activated a lever");
}

::NPCR_HookLevers <- function()
{
	local R = ::NPCR;
	local e = null;
	while ((e = Entities.FindByClassname(e, "func_button")) != null)
	{
		if (e in R.levers_hooked) continue;
		local n = e.GetName(), ok = false;
		foreach (pre in R.LEVERS) if (n.find(pre) == 0) { ok = true; break; }
		R.levers_hooked[e] <- ok;
		if (!ok) continue;
		e.ValidateScriptScope();
		local first = !("NPCR_Lever" in e.GetScriptScope());
		e.GetScriptScope().NPCR_LDONE <- false;
		e.GetScriptScope().NPCR_Lever <- function()
		{
			if (NPCR_LDONE) return;
			if (!::NPCR_Human(activator) || ::NPCR.mgr == null || !::NPCR.mgr.IsValid()) return;
			NPCR_LDONE = true;

			EntFireByHandle(::NPCR.mgr, "RunScriptCode", "::NPCR_LeverMsg(activator)", ::NPCR.LEVER_DELAY, activator, activator);
		};
		if (first) e.ConnectOutput("OnPressed", "NPCR_Lever");
	}
}

::NPCR_RoundEnd <- function()
{
	foreach (p, s in ::NPCR.stats)
	{
		if (p == null || !p.IsValid() || (s.kills == 0 && s.assists == 0 && s.money == 0)) continue;
		ClientPrint(p, 3, "\x07DFCE34[ROUND]\x07C4C9CF This round:\x07FFFFFF " + s.kills + "\x07C4C9CF "
			+ (s.kills == 1 ? "enemy" : "enemies") + " slain,\x07FFFFFF " + s.assists + "\x07C4C9CF "
			+ (s.assists == 1 ? "assist" : "assists") + "," + "\x0740FF3D $" + s.money + "\x07C4C9CF earned");
	}
	::NPCR.stats = {};
}

if (!("NPCR_EV_ROUND" in getroottable()))
{
	::NPCR_EV_ROUND <- { OnGameEvent_round_end = function(params) { if ("NPCR_RoundEnd" in getroottable()) ::NPCR_RoundEnd(); } };
	__CollectGameEventCallbacks(::NPCR_EV_ROUND);
}

::NPCR_HookGlobalText <- function()
{
	local R = ::NPCR;
	if (R.gt_done) return;
	local e = Entities.FindByName(null, "global_text");
	if (e == null) return;
	e.ValidateScriptScope();
	R.gt_done = true;
	e.GetScriptScope().ClientPrint <- function(p, dest, msg)
	{
		local who = ("activator" in this) ? activator : null;
		if (::NPCR_Human(who) && typeof msg == "string")
			msg = ::NPCR_NameMsg(msg, ::NPCR_Name(who));
		::ClientPrint(p, dest, msg);
	};
}

::NPCR_ShowTop <- function()
{
	local R = ::NPCR, msg = "NPC DAMAGE - LAST ROUND";
	foreach (i, s in ::NPCR_TOP)
	{
		if (i >= 5)
		{
			if (s.p != null && s.p.IsValid())
				ClientPrint(s.p, 3, "\x07DFCE34[NPC DAMAGE]\x07C4C9CF You:\x07FFFFFF #" + (i + 1) + "\x07C4C9CF -\x07FFFFFF " + s.dmg.tointeger() + "\x07C4C9CF damage last round");
			continue;
		}
		local n = s.name;
		if (n.len() > R.TOP_NAME)
		{
			local k = R.TOP_NAME;
			while (k > 1 && (n[k] & 0xC0) == 0x80) k--;
			n = n.slice(0, k);
		}
		msg += "\n" + (i + 1) + ". " + n + " : " + s.dmg.tointeger();
	}
	local t = SpawnEntityFromTable("game_text", { targetname = "npcr_top", message = msg, x = R.TOP_X, y = R.TOP_Y,
		color = "223 206 52", color2 = "255 255 255", effect = 0, channel = 5,
		fadein = 0.5, fadeout = 1.0, holdtime = R.TOP_HOLD, fxtime = 0.1, spawnflags = 1 });
	EntFireByHandle(t, "Display", "", 0.0, null, null);
	EntFireByHandle(t, "Kill", "", R.TOP_HOLD + 2.0, null, null);
}

::NPCR_Think <- function()
{
	local R = ::NPCR;
	if ("KNIGHT_V2" in getroottable())
		foreach (npc in ::KNIGHT_V2.list)
		{
			if (npc == null || !npc.IsValid() || (npc in R.hooked)) continue;
			local sc = npc.GetScriptScope();
			if (sc == null || !("NAME_PREFIX" in sc) || !("HITBOX" in sc) || !("KILLED" in sc)) continue;
			if (sc.HITBOX == null || !sc.HITBOX.IsValid()) continue;
			if (("STATE" in sc) && sc.STATE == sc.ST_DEAD) continue;
			::NPCR_Hook(npc, sc);
		}

	foreach (npc, t in R.hooked)
		if (t.hitbox.IsValid() && t.hitbox.GetHealth() > t.hp) t.hp = t.hitbox.GetHealth();
	local gone = [];
	foreach (npc, t in R.hooked) if (::NPCR_IsDead(npc, t)) gone.push(npc);
	foreach (npc in gone) { ::NPCR_OnDeath(npc, R.hooked[npc]); delete R.hooked[npc]; }

	local now = Time();
	if (now < R.hook_t || now - R.hook_t >= R.HOOK_EVERY)
	{
		R.hook_t = now;
		::NPCR_HookFinds();
		::NPCR_HookSecrets();
		::NPCR_HookGlobalText();
		::NPCR_HookLevers();
		::NPCR_HookBosses();
	}
	return R.TICK;
}

::NPCR_Clear <- function()
{
	if (::NPCR.mgr != null && ::NPCR.mgr.IsValid()) ::NPCR.mgr.Kill();
	foreach (k, e in ::NPCR.scores) if (e.IsValid()) e.Kill();
}

::NPCR.mgr = SpawnEntityFromTable("info_target", { targetname = "npcr_manager" });
::NPCR.mgr.ValidateScriptScope();
::NPCR.mgr.GetScriptScope().NPCR_Tick <- function() { return ::NPCR_Think(); };
AddThinkToEnt(::NPCR.mgr, "NPCR_Tick");
if (::NPCR_TOP.len() > 0) EntFireByHandle(::NPCR.mgr, "RunScriptCode", "::NPCR_ShowTop()", ::NPCR.TOP_DELAY, null, null);
