-- Run after NTDHub loads. Synchronous planning checks: no movement or remote calls.
local hub = assert(getgenv().NTDHub, "Load NTDHub first")
local saved = table.clone(hub.Settings)
local started = hub.LobbyStarted
local count = 0
local ok, err = pcall(function()
	local function check(name, settings, readiness, action, status, sent)
		for _, key in ipairs({ "AutoJoin", "AutoMap", "AutoMode", "AutoModifiers", "AutoStart" }) do
			hub.Settings[key] = settings[key] == true
		end
		hub.Settings.MapId = settings.MapId or "Baseplate"
		hub.Settings.ModeId = settings.ModeId or "Easy"
		hub.Settings.Modifiers = settings.Modifiers or {}
		hub.LobbyStarted = sent
		local r = {
			Available = true,
			Alive = true,
			Root = true,
			PartyLeader = true,
			Leader = true,
			Pad = "fixture",
			Phase = "Ready",
			Map = "Baseplate",
			Difficulty = "Easy",
			Modifiers = {},
		}
		for key, value in pairs(readiness) do
			r[key] = value
		end
		local result = hub.PlanLobby(r)
		assert(result.Action == action, name .. ": unexpected action " .. tostring(result.Action))
		if status then
			assert(result.Status:find(status, 1, true), name .. ": unexpected status " .. result.Status)
		end
		count += 1
	end
	local all = { AutoJoin = true, AutoMap = true, AutoMode = true, AutoModifiers = true, AutoStart = true }
	check("off means off", {}, {}, nil, "Auto Start is off")
	check("lobby absent", all, { Available = false }, nil, "Waiting for the lobby")
	check("teleport in progress", all, { Teleporting = true }, nil, "Teleporting")
	check("dead character", all, { Alive = false }, nil, "character")
	check("party follower", all, { PartyLeader = false }, nil, "party leader")
	check("elevator follower", all, { Leader = false }, nil, "elevator leader")
	check("empty elevator entry", all, { Pad = false, JoinPad = "empty" }, "Join")
	check("all elevators occupied", all, { Pad = false }, nil, "empty elevator")
	check("manual elevator entry", {}, { Pad = false, JoinPad = "empty" }, nil, "Step into")
	check("idle map even if default matches", all, { Phase = "Idle" }, "SetMap")
	check("map page advances", all, { Phase = "Map" }, "SetMap")
	check("changed map rewinds from modifiers", all, { Map = "Plains", Phase = "Modifiers" }, "BackToDifficulty")
	check("changed map rewinds from difficulty", all, { Map = "Plains", Phase = "Difficulty" }, "BackToMap")
	check("ready map change blocks start", all, { Map = "Plains" }, nil, "already ready")
	check("manual map required", { AutoMode = true, AutoStart = true }, { Phase = "Map" }, nil, "map selection")
	check("difficulty page advances", all, { Phase = "Difficulty" }, "SetDifficulty")
	check("changed mode rewinds first", all, { Difficulty = "Hard", Phase = "Modifiers" }, "BackToDifficulty")
	check("ready mode change blocks start", all, { Difficulty = "Hard" }, nil, "already ready")
	check(
		"unsupported map-mode blocks start",
		{ AutoMode = true, AutoStart = true, ModeId = "Medium" },
		{ Map = "Christmas" },
		nil,
		"Mode unavailable"
	)
	check("manual mode required", { AutoStart = true }, { Phase = "Difficulty" }, nil, "mode selection")
	check(
		"modifiers wait with start off",
		{ AutoMap = true, AutoMode = true },
		{ Phase = "Modifiers" },
		nil,
		"Auto Start is off"
	)
	check("confirm modifiers", all, { Phase = "Modifiers" }, "ConfirmModifiers")
	check(
		"enable selected modifier",
		{ AutoModifiers = true, Modifiers = { "Swarm" } },
		{ Phase = "Modifiers" },
		"ToggleModifier",
		"Enabling Swarm"
	)
	check(
		"clear unchecked modifier",
		{ AutoModifiers = true },
		{ Phase = "Modifiers", Modifiers = { "HalfCash" } },
		"ToggleModifier",
		"Disabling HalfCash"
	)
	check(
		"exact modifier match",
		{ AutoModifiers = true, AutoStart = true, Modifiers = { "Swarm" } },
		{ Phase = "Modifiers", Modifiers = { "Swarm" } },
		"ConfirmModifiers"
	)
	check(
		"ready modifier change blocks start",
		{ AutoModifiers = true, AutoStart = true, Modifiers = { "Swarm" } },
		{},
		nil,
		"already ready"
	)
	check(
		"manual modifiers kept",
		{ AutoStart = true },
		{ Phase = "Modifiers", Modifiers = { "HalfCash" } },
		"ConfirmModifiers"
	)
	check("ready starts", all, {}, "Start")
	check("manual choices supported", { AutoStart = true }, { Map = "Plains", Difficulty = "Hard" }, "Start")
	check("start not duplicated", all, {}, nil, "Start requested", "fixture")
	check("invalid map stops start", { AutoStart = true }, { Map = "MissingMap" }, nil, "valid map")
	check("unknown phase waits", all, { Phase = "Launching" }, nil, "Launching")
end)
for key, value in pairs(saved) do
	hub.Settings[key] = value
end
hub.LobbyStarted = started
assert(ok, err)
return { Passed = count, Movement = false, RemoteCalls = false }
