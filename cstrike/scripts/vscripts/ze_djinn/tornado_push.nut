// tornado_push.nut — direction des push de l'item tornade (ksdk_push, template_ksdk).
// Le trigger_push garde sa direction dans son propre repère (m_vecPushDir), calculée au spawn depuis "pushdir" (angles
// monde). Le stripper NiDE met "pushdir" "0 0 0" : la tornade poussait donc toujours vers +X du monde, quel que soit
// l'endroit visé. La tornade (ksdk_door) avance vers l'avant de l'env_entity_maker, donc vers l'avant de chaque push :
// on met la direction locale à (1, 0, 0) -> les zombies sont poussés dans le sens où la tornade a été lancée.
// Aucun dégât, aucune autre modification.

function Fix()
{
	NetProps.SetPropVector(self, "m_vecPushDir", Vector(1, 0, 0));
}

Fix();                                                        // tout de suite
EntFireByHandle(self, "RunScriptCode", "Fix()", 0.0, null, null);  // et après le Spawn du trigger_push (qui la recalcule)
function OnPostSpawn() { Fix(); }
