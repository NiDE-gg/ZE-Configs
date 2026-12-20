// =====================================================================================================================
// npc_djinn.nut — ce qui est propre à ze_djinn, commun au golem et à l'urkul. Le cœur (npc_v2_core.nut) est celui d'umbra,
// sans changement : les fonctions ci-dessous remplacent les siennes.
// =====================================================================================================================
DoIncludeScript("ze_djinn/npc_v2_core", this);

// boss de l'obélisque : les NPC apparaissent dans sa hitbox. Ses morceaux (hitbox, piliers) n'arrêtent ni les NPC ni leurs
// traits de vue et de sol ; les murs les arrêtent toujours.
COLLISION_GROUP = 10;
if (::NV2_PREFIXES.find("phase3_") == null) ::NV2_PREFIXES.push("phase3_");

// mode extrême : +20 % de vie (une seule fois par NPC). extr_start_relay est activé 1,5 s après le début de la manche.
DJ_EXTREME_HP <- 1.2;
DJ_HP_DONE    <- false;
function DjExtreme()
{
	local r = Entities.FindByName(null, "extr_start_relay");
	return r != null && !NetProps.GetPropBool(r, "m_bDisabled");
}

// modèle, hitbox et trigger_hurt sont tous enfants de l'entité porteuse (dans umbra la hitbox est enfant du modèle)
function FindHitboxes()
{
	MODEL = null; HITBOX = null; HITBOXES = []; HB_HEALTH = [];
	local boost = !DJ_HP_DONE && DjExtreme();
	DJ_HP_DONE = true;
	for (local c = self.FirstMoveChild(); c != null; c = c.NextMovePeer())
	{
		local cl = c.GetClassname();
		if (cl == "prop_dynamic") MODEL = c;
		else if (cl.find("func_physbox") == 0)
		{
			if (boost) c.SetHealth((c.GetHealth() * DJ_EXTREME_HP).tointeger());
			HITBOX = c; HITBOXES.push(c); HB_HEALTH.push(c.GetHealth());
		}
	}
	// groupe « debris », comme les hitbox d'umbra : sinon elle bloque le NPC qui la porte (les balles la touchent toujours)
	foreach (h in HITBOXES) h.SetCollisionGroup(1);
}

// la map joue déjà la mort (animation, son, suppression) sur OnUser1 : ici on arrête seulement le NPC
DJ_FADE_DELAY <- 1.0;     // le temps de voir l'animation de mort
DJ_FADE_TIME  <- 2.0;
function Death()
{
	if (STATE == ST_DEAD) return;
	SetState(ST_DEAD);
	KILLED = true;
	IS_BROKEN = true;
	ENEMY = null;
	self.SetAbsVelocity(Vector(0, 0, 0));
	// animation de mort : la map (FireUser1 du modèle). Ensuite fondu comme les NPC d'umbra, puis suppression.
	// Le modèle est détaché : la map supprime la boîte physique (ce script) à 2 s, le modèle reste et se supprime
	// par sa propre file d'événements.
	if (MODEL != null && MODEL.IsValid())
	{
		SetColor(NORMAL_COLOR);
		EntFireByHandle(MODEL, "ClearParent", "", 0, null, null);
		MODEL.KeyValueFromInt("rendermode", 1);
		FadeOutModel(255, 0, DJ_FADE_TIME, 0.05, DJ_FADE_DELAY);
		EntFireByHandle(MODEL, "Kill", "", DJ_FADE_DELAY + DJ_FADE_TIME + 0.1, null, null);
	}
}

// sol : en plus du décor,
//  - les func_clip_vphysics comptent comme un sol : la map en a un sous l'arène du boss pour que les NPC passent au-dessus
//    des ouvertures du motif (les joueurs, eux, tombent dedans) ;
//  - une fente plus étroite que le NPC ne compte pas comme un trou.
CLIPS <- null;
function FloorAt(x, y, z, up)
{
	if (CLIPS == null)
	{
		CLIPS = [];
		for (local e = null; (e = Entities.FindByClassname(e, "func_clip_vphysics")) != null; )
			CLIPS.push([e.GetOrigin() + e.GetBoundingMins() + Vector(1, 1, 1), e.GetOrigin() + e.GetBoundingMaxs() - Vector(1, 1, 1)]);   // boîte du moteur : 1 u de marge
	}
	local a = Vector(x, y, z + up), b = Vector(x, y, z - PROBE_DOWN);
	local t = Trace(a, b, MASK_GROUND);
	if (t.fraction <= 0.0 || (("startsolid" in t) && t.startsolid)) return null;
	local fz = (t.fraction < 1.0) ? t.pos.z : -1.0e9;
	foreach (c in CLIPS)
		if (x > c[0].x && x < c[1].x && y > c[0].y && y < c[1].y && a.z > c[1].z && c[1].z > fz) { fz = c[1].z; t.pos = Vector(x, y, fz); }
	if (fz < z - DROP_HEIGHT)
	{
		local w = { start = a, end = b, hullmin = Vector(-16, -16, 0), hullmax = Vector(16, 16, 8), mask = MASK_GROUND, ignore = self };
		TraceHull(w);
		if (w.fraction > 0.0 && w.fraction < 1.0 && !(("startsolid" in w) && w.startsolid))
		{
			local hz = a.z + (b.z - a.z) * w.fraction;
			if (hz > fz && hz <= z + STEP_HEIGHT) { fz = hz; t.pos = Vector(x, y, fz); }
		}
	}
	if (fz < -1.0e8) return null;
	t.fraction = (a.z - fz) / (a.z - b.z);
	return t;
}
