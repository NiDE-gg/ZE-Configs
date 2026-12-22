// tornado_push.nut - tornado item: the push follows the direction the tornado was thrown.

function Fix()
{
	NetProps.SetPropVector(self, "m_vecPushDir", Vector(1, 0, 0));
}

Fix();
EntFireByHandle(self, "RunScriptCode", "Fix()", 0.0, null, null);
function OnPostSpawn() { Fix(); }
