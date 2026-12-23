// version.nut - which build of the scripts this is. mapmanager.nut reads it every round: a build other than the one
// loaded -> every script file is read again that round (a server upload works from the next round, no map change).
// The project's copy says "dev"; claude_tools/make_server_scripts.py writes the server copy's (the time it was built).
::DC_Build <- "2026-12-22 19:34"
