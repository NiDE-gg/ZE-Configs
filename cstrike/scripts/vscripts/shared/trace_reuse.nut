// TraceLineEx / TraceHull without the engine leak.
// The engine keeps a reference, until the map change, on every Vector object it reads from the trace table. Its
// reference table doubles when it is full, so a script that builds new Vectors for each trace causes lag spikes that
// get twice as long each time (see #935). Here the engine always gets the same four Vectors, and the caller's table
// gets its own Vectors back right after the trace. Nothing changes for the scripts that call these functions.
//
// Load it once per map:
//   if (!("NIDE_TraceNative" in getroottable())) IncludeScript("shared/trace_reuse.nut", getroottable());
if (!("NIDE_TraceNative" in getroottable()))
{
	::NIDE_TraceNative <- { line = ::TraceLineEx, hull = ::TraceHull };
	::NIDE_TraceVectors <-
	{
		start   = Vector(0, 0, 0),
		end     = Vector(0, 0, 0),
		hullmin = Vector(0, 0, 0),
		hullmax = Vector(0, 0, 0)
	};

	::NIDE_TraceReuse <- function(native, table)
	{
		if (typeof table != "table")
			return native(table);

		local own = {};
		foreach (key, shared in ::NIDE_TraceVectors)
		{
			if (!(key in table) || typeof table[key] != "Vector")
				continue;

			local vec = table[key];
			own[key] <- vec;
			shared.x = vec.x;
			shared.y = vec.y;
			shared.z = vec.z;
			table[key] = shared;
		}

		local result = native(table);

		foreach (key, vec in own)
			table[key] = vec;

		return result;
	};

	::TraceLineEx <- function(table) { return ::NIDE_TraceReuse(::NIDE_TraceNative.line, table); };
	::TraceHull <- function(table) { return ::NIDE_TraceReuse(::NIDE_TraceNative.hull, table); };
}
