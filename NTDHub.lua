-- NTDHub 0.3.1 - Noob Tower Defense 2 lobby helpers
-- Built from observed lobby interfaces, 2026-12-12.
-- Re-running replaces this UI and stops its previous workers.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HTTP = game:GetService("HttpService")
local player = Players.LocalPlayer
assert(player, "NTDHub: LocalPlayer unavailable")
assert(game.GameId == 10772127386, "NTDHub: wrong game")
assert(game.PlaceId == 107692872394679, "NTDHub: open this in the lobby")
local globals = type(getgenv) == "function" and getgenv() or _G
if globals.NTDHub and type(globals.NTDHub.Destroy) == "function" then
	globals.NTDHub.Destroy()
end

local modules = RS:WaitForChild("Modules", 10)
local remotes = RS:WaitForChild("Remotes", 10)
assert(modules and remotes, "NTDHub: lobby is still loading")
local function config(name)
	local module = modules:FindFirstChild(name)
	assert(module, "NTDHub: missing " .. name)
	return require(module)
end
local Summon = config("SummonConfig")
local Daily = config("DailyRewardConfig")
local Playtime = config("PlaytimeConfig")
local Season = config("SeasonConfig")
local Crates = config("CrateConfig")
local Match = config("MatchConfig")
local function validModifiers(value)
	local result = {}
	if type(value) == "table" then
		for _, modifier in ipairs(Match.Modifiers) do
			if table.find(value, modifier.Id) then
				table.insert(result, modifier.Id)
			end
		end
	end
	return result
end
local DEFAULT_SETTINGS = {
	AutoJoin = false,
	AutoMap = false,
	AutoMode = false,
	AutoModifiers = false,
	AutoStart = false,
	MapId = Match.DefaultMap,
	ModeId = Match.DefaultDifficulty,
	Modifiers = {},
	AutoSummon = false,
	AutoDaily = false,
	AutoPlaytime = false,
	AutoPass = false,
	AutoCrates = false,
	SummonAmount = 1,
	GoldReserve = 0,
	SummonDelay = 5,
	CrateId = "WoodenCrate",
	CrateAmount = 1,
}
local function cloneDefaults()
	local copy = {}
	for k, v in pairs(DEFAULT_SETTINGS) do
		copy[k] = type(v) == "table" and table.clone(v) or v
	end
	return copy
end
local hub = {
	Version = "0.3.1",
	Alive = true,
	Connections = {},
	Status = {},
	Busy = {},
	Next = {},
	Widgets = {},
	Settings = cloneDefaults(),
	Stats = { Summons = 0, Daily = 0, Playtime = 0, Pass = 0, Crates = 0 },
	Log = {},
	Started = os.clock(),
}
globals.NTDHub = hub
local settings = hub.Settings
local configPath = "NTDHub/settings.json"
local fs = type(isfile) == "function"
	and type(readfile) == "function"
	and type(writefile) == "function"
	and type(isfolder) == "function"
	and type(makefolder) == "function"
local function finite(n)
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end
local function number(value, fallback, minimum, maximum)
	local n = tonumber(value)
	return finite(n) and math.clamp(n, minimum, maximum) or fallback
end
local function ensureFolder(path)
	if type(isfolder) ~= "function" or type(makefolder) ~= "function" then
		return false
	end
	local current = ""
	for part in tostring(path):gmatch("[^/\\]+") do
		current = current == "" and part or (current .. "/" .. part)
		local okExists, exists = pcall(isfolder, current)
		if not okExists then
			return false
		end
		if not exists then
			local okMake = pcall(makefolder, current)
			if not okMake then
				return false
			end
		end
	end
	return current ~= ""
end
local function readTextFile(path)
	if type(isfile) ~= "function" or type(readfile) ~= "function" then
		return false, nil
	end
	local okExists, exists = pcall(isfile, path)
	if not okExists or not exists then
		return false, nil
	end
	local okRead, content = pcall(readfile, path)
	if okRead and type(content) == "string" then
		return true, content
	end
	return false, nil
end
local function writeTextFile(path, content)
	if type(writefile) ~= "function" then
		return false
	end
	return pcall(writefile, path, tostring(content or ""))
end
local function deleteTextFile(path)
	if type(delfile) ~= "function" or type(isfile) ~= "function" then
		return false, "delfile unavailable"
	end
	local okExists, exists = pcall(isfile, path)
	if not okExists or not exists then
		return false, "File not found"
	end
	local okDel, err = pcall(delfile, path)
	if not okDel then
		return false, tostring(err)
	end
	return true, nil
end
local function sanitizeConfigName(name)
	local s = tostring(name or ""):gsub("[^%w%-%_%. ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" or s:lower() == "_autoload" or s:sub(1, 1) == "_" then
		return "default"
	end
	return s
end
local function listJsonConfigs(folder)
	if type(listfiles) ~= "function" then
		return {}
	end
	local ok, files = pcall(listfiles, folder)
	if not ok or type(files) ~= "table" then
		return {}
	end
	local out = {}
	for _, fullPath in ipairs(files) do
		local normalized = tostring(fullPath):gsub("\\", "/")
		local fileName = normalized:match("([^/]+)$") or normalized
		local base = fileName:match("^(.+)%.json$")
		if base and base ~= "" and base:sub(1, 1) ~= "_" then
			table.insert(out, base)
		end
	end
	table.sort(out)
	return out
end
-- Fallback session preferences when no Autoload config is set.
if fs then
	pcall(function()
		local okRead, content = readTextFile(configPath)
		if okRead and content then
			local saved = HTTP:JSONDecode(content)
			if type(saved) ~= "table" then
				return
			end
			if type(saved.MapId) == "string" and Match.isPickable(saved.MapId) then
				settings.MapId = saved.MapId
			end
			if type(saved.ModeId) == "string" and Match.getDifficulty(saved.ModeId) then
				settings.ModeId = saved.ModeId
			end
			settings.Modifiers = validModifiers(saved.Modifiers)
			settings.SummonAmount = saved.SummonAmount == 10 and 10 or 1
			settings.GoldReserve = math.floor(number(saved.GoldReserve, 0, 0, 1e12))
			settings.SummonDelay = number(saved.SummonDelay, 5, 2, 30)
			settings.CrateAmount = math.floor(number(saved.CrateAmount, 1, 1, 3))
			if type(saved.CrateId) == "string" and Crates.get(saved.CrateId) then
				settings.CrateId = saved.CrateId
			end
		end
	end)
end
function hub.Save()
	if fs then
		pcall(function()
			if ensureFolder("NTDHub") then
				writeTextFile(
					configPath,
					HTTP:JSONEncode({
						MapId = settings.MapId,
						ModeId = settings.ModeId,
						Modifiers = settings.Modifiers,
						SummonAmount = settings.SummonAmount,
						GoldReserve = settings.GoldReserve,
						SummonDelay = settings.SummonDelay,
						CrateId = settings.CrateId,
						CrateAmount = settings.CrateAmount,
					})
				)
			end
		end)
	end
end
local ConfigManager = {
	Folder = "NTDHub/configs",
	AutoloadFile = "_autoload.txt",
	Active = nil,
}
function ConfigManager:GetConfigPath(name)
	return self.Folder .. "/" .. sanitizeConfigName(name) .. ".json"
end
function ConfigManager:GetAutoloadPath()
	return self.Folder .. "/" .. self.AutoloadFile
end
function ConfigManager:ListConfigs()
	if not ensureFolder(self.Folder) then
		return {}
	end
	return listJsonConfigs(self.Folder)
end
function ConfigManager:GetAutoload()
	local ok, content = readTextFile(self:GetAutoloadPath())
	if not ok or not content then
		return nil
	end
	local trimmed = tostring(content):gsub("^%s+", ""):gsub("%s+$", "")
	if trimmed == "" then
		return nil
	end
	return sanitizeConfigName(trimmed)
end
function ConfigManager:SetAutoload(name)
	if not ensureFolder(self.Folder) then
		return false, "Filesystem unavailable"
	end
	local clean = sanitizeConfigName(name)
	if type(isfile) ~= "function" then
		return false, "Filesystem unavailable"
	end
	local okExists, exists = pcall(isfile, self:GetConfigPath(clean))
	if not okExists or not exists then
		return false, "Save config '" .. clean .. "' first"
	end
	local okWrite = writeTextFile(self:GetAutoloadPath(), clean)
	return okWrite, okWrite and clean or "Failed to write autoload"
end
function ConfigManager:ClearAutoload()
	if type(isfile) == "function" then
		local okExists, exists = pcall(isfile, self:GetAutoloadPath())
		if not okExists or not exists then
			return true, nil
		end
	end
	return deleteTextFile(self:GetAutoloadPath())
end
function ConfigManager:Serialize()
	return {
		AutoJoin = settings.AutoJoin == true,
		AutoMap = settings.AutoMap == true,
		AutoMode = settings.AutoMode == true,
		AutoModifiers = settings.AutoModifiers == true,
		AutoStart = settings.AutoStart == true,
		MapId = settings.MapId,
		ModeId = settings.ModeId,
		Modifiers = table.clone(settings.Modifiers),
		AutoSummon = settings.AutoSummon == true,
		AutoDaily = settings.AutoDaily == true,
		AutoPlaytime = settings.AutoPlaytime == true,
		AutoPass = settings.AutoPass == true,
		AutoCrates = settings.AutoCrates == true,
		SummonAmount = settings.SummonAmount,
		GoldReserve = settings.GoldReserve,
		SummonDelay = settings.SummonDelay,
		CrateId = settings.CrateId,
		CrateAmount = settings.CrateAmount,
	}
end
function ConfigManager:Save(name)
	if not ensureFolder(self.Folder) then
		return false, "Filesystem unavailable"
	end
	local clean = sanitizeConfigName(name)
	local okEnc, encoded = pcall(HTTP.JSONEncode, HTTP, self:Serialize())
	if not okEnc or type(encoded) ~= "string" then
		return false, "JSON encode failed"
	end
	local okWrite = writeTextFile(self:GetConfigPath(clean), encoded)
	if not okWrite then
		return false, "Write failed"
	end
	self.Active = clean
	hub.Save()
	return true, clean
end
function ConfigManager:Load(name)
	local clean = sanitizeConfigName(name)
	local okRead, content = readTextFile(self:GetConfigPath(clean))
	if not okRead or not content then
		return false, "Config not found: " .. clean
	end
	local okDec, data = pcall(HTTP.JSONDecode, HTTP, content)
	if not okDec or type(data) ~= "table" then
		return false, "Invalid JSON in config: " .. clean
	end
	hub.ApplySettings(data, true)
	self.Active = clean
	return true, clean
end
function ConfigManager:Delete(name)
	local clean = sanitizeConfigName(name)
	local okDel, err = deleteTextFile(self:GetConfigPath(clean))
	if not okDel then
		return false, err or ("Delete failed: " .. clean)
	end
	if self:GetAutoload() == clean then
		self:ClearAutoload()
	end
	if self.Active == clean then
		self.Active = nil
	end
	return true, clean
end
hub.Configs = ConfigManager
local function state(key, text)
	if not hub.Alive then
		return
	end
	hub.Status[key] = text
	if hub.Labels and hub.Labels[key] then
		pcall(hub.Labels[key].SetDesc, hub.Labels[key], text)
	end
end
local function log(key, text)
	table.insert(hub.Log, { At = os.time(), Feature = key, Text = tostring(text):sub(1, 250) })
	if #hub.Log > 60 then
		table.remove(hub.Log, 1)
	end
	state(key, text)
end
local function decodeAttribute(name)
	local raw = player:GetAttribute(name)
	if type(raw) ~= "string" then
		return nil
	end
	local ok, data = pcall(HTTP.JSONDecode, HTTP, raw)
	return ok and type(data) == "table" and data or nil
end
function hub.Readiness()
	local now = workspace:GetServerTimeNow()
	local day = player:GetAttribute(Daily.ATTRIBUTES.Day)
	local nextDaily = player:GetAttribute(Daily.ATTRIBUTES.Next)
	local elapsed, bits = Playtime.decode(player:GetAttribute(Playtime.ATTRIBUTE), now, function(s)
		return HTTP:JSONDecode(s)
	end)
	local gifts = {}
	if elapsed then
		for index, gift in ipairs(Playtime.GIFTS) do
			if elapsed >= gift.Time and not Playtime.isClaimed(bits, index) then
				table.insert(gifts, index)
			end
		end
	end
	local pass = 0
	if player:GetAttribute(Season.ATTRIBUTES.Id) == Season.SEASON then
		local tier = Season.tierFor(player:GetAttribute(Season.ATTRIBUTES.XP) or 0)
		local free = player:GetAttribute(Season.ATTRIBUTES.Free) or 0
		local paid = player:GetAttribute(Season.ATTRIBUTES.Paid) or 0
		local premium = player:GetAttribute(Season.ATTRIBUTES.Premium) == true
		for i = 1, math.min(tier, Season.TIERS) do
			if Season.rewardFor(Season.SEASON, "Free", i) and not Season.isClaimed(free, i) then
				pass = pass + 1
			end
			if premium and Season.rewardFor(Season.SEASON, "Premium", i) and not Season.isClaimed(paid, i) then
				pass = pass + 1
			end
		end
	end
	local owned = decodeAttribute(Crates.ATTRIBUTE)
	local crateCount = owned and owned[settings.CrateId] or 0
	local gold = player:GetAttribute("GoldBars")
	local cost = Summon.costOf(settings.SummonAmount)
	return {
		Daily = finite(day) and finite(nextDaily) and nextDaily <= now,
		DailyWait = finite(nextDaily) and math.max(0, math.ceil(nextDaily - now)) or nil,
		Gifts = gifts,
		Elapsed = elapsed,
		Pass = pass,
		CrateCount = tonumber(crateCount) or 0,
		Gold = gold,
		Cost = cost,
		CanSummon = finite(gold) and finite(cost) and gold - cost >= settings.GoldReserve,
	}
end
local function active(key)
	return hub.Alive and settings[key] == true
end
-- No automatic retries after an uncertain RemoteFunction result. The worker
-- stays busy until its pending request finishes, even after a toggle is stopped.
local function invoke(key, remoteName, ...)
	local remote = remotes:FindFirstChild(remoteName)
	if not remote or not remote:IsA("RemoteFunction") then
		return false, "Remote unavailable"
	end
	local args = table.pack(...)
	local done = false
	task.delay(20, function()
		if hub.Alive and not done then
			if remoteName == "PartyAction" and hub.PauseLobby then
				hub.PauseLobby("Request pending; lobby paused")
				return
			end
			settings[key] = false
			if hub.RefreshButtons then
				hub.RefreshButtons()
			end
			state(key, "Request pending; paused")
		end
	end)
	local reply = table.pack(pcall(remote.InvokeServer, remote, table.unpack(args, 1, args.n)))
	done = true
	if not reply[1] then
		settings[key] = false
		if hub.RefreshButtons then
			hub.RefreshButtons()
		end
		return false, "Connection error; paused"
	end
	return reply[2] == true, reply[3]
end
local function resultText(reply, fallback)
	if type(reply) == "string" then
		return reply
	end
	return fallback
end
local function revealBusy()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return true
	end
	local results = gui:FindFirstChild("SummonResults")
	if results and results:IsA("ScreenGui") and results.Enabled then
		for _, v in ipairs(results:GetChildren()) do
			if v:IsA("GuiObject") and v.Visible then
				return true
			end
		end
	end
	return false
end
function hub.StepDaily()
	local ready = hub.Readiness()
	if not ready.Daily then
		state("AutoDaily", ready.DailyWait and ("Next claim in " .. ready.DailyWait .. "s") or "Waiting for daily data")
		return
	end
	local ok, reply = invoke("AutoDaily", "DailyReward", "Claim")
	if ok then
		hub.Stats.Daily = hub.Stats.Daily + 1
	end
	log("AutoDaily", ok and "Daily reward claimed" or resultText(reply, "Daily claim rejected"))
end
function hub.StepPlaytime()
	local ready = hub.Readiness()
	if not ready.Elapsed then
		state("AutoPlaytime", "Waiting for playtime data")
		return
	end
	if #ready.Gifts == 0 then
		state("AutoPlaytime", "No gifts ready")
		return
	end
	for _, index in ipairs(ready.Gifts) do
		if not active("AutoPlaytime") then
			return
		end
		local ok, reply = invoke("AutoPlaytime", "Playtime", "Claim", index)
		if ok then
			hub.Stats.Playtime = hub.Stats.Playtime + 1
		end
		log("AutoPlaytime", ok and ("Gift " .. index .. " claimed") or resultText(reply, "Gift claim rejected"))
		if not ok then
			return
		end
		task.wait(0.8)
	end
end
function hub.StepPass()
	local ready = hub.Readiness()
	if ready.Pass == 0 then
		state("AutoPass", "No pass rewards ready")
		return
	end
	local ok, reply = invoke("AutoPass", "Season", "ClaimAll")
	if ok then
		hub.Stats.Pass = hub.Stats.Pass + 1
	end
	log("AutoPass", ok and "Available pass rewards claimed" or resultText(reply, "Pass claim rejected"))
end
function hub.StepCrates()
	local ready = hub.Readiness()
	if ready.CrateCount < 1 then
		state("AutoCrates", "No selected crates owned")
		return
	end
	if revealBusy() then
		state("AutoCrates", "Waiting for summon reveal")
		return
	end
	local amount = math.min(settings.CrateAmount, math.floor(ready.CrateCount), 3)
	local ok, reply = invoke("AutoCrates", "Crate", "Open", settings.CrateId, amount)
	if ok then
		hub.Stats.Crates = hub.Stats.Crates + amount
	end
	log("AutoCrates", ok and ("Opened " .. amount .. " crate(s)") or resultText(reply, "Crate open rejected"))
	if not ok then
		settings.AutoCrates = false
		hub.RefreshButtons()
	end
end
function hub.StepSummon()
	local ready = hub.Readiness()
	if not ready.CanSummon then
		state("AutoSummon", "Waiting for gold / reserve")
		return
	end
	if revealBusy() then
		state("AutoSummon", "Waiting for summon reveal")
		return
	end
	local amount = settings.SummonAmount
	local ok, reply =
		invoke("AutoSummon", "Summon", amount, HTTP:GenerateGUID(false), Summon.hourOf(workspace:GetServerTimeNow()))
	if ok then
		hub.Stats.Summons = hub.Stats.Summons + amount
	end
	log("AutoSummon", ok and ("Summoned " .. amount .. " tower(s)") or resultText(reply, "Summon rejected"))
	if not ok then
		settings.AutoSummon = false
		hub.RefreshButtons()
	end
end

local lobbyFeatures = { "AutoJoin", "AutoMap", "AutoMode", "AutoModifiers", "AutoStart" }
local function containsPlayer(pad)
	return table.find(string.split(pad:GetAttribute("Members") or "", ","), tostring(player.UserId)) ~= nil
end
local function inZone(pad, root)
	local zone = pad:FindFirstChild("Zone")
	if not zone or not zone:IsA("BasePart") or not root then
		return false
	end
	local p = zone.CFrame:PointToObjectSpace(root.Position)
	local half = zone.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end
function hub.LobbyReadiness()
	local lobby = workspace:FindFirstChild("Lobby")
	local pads = lobby and lobby:FindFirstChild("Pads")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local r = {
		Available = pads ~= nil,
		Root = root,
		Character = character,
		Alive = humanoid ~= nil and humanoid.Health > 0,
		Teleporting = player:GetAttribute("Teleporting") == true,
		PartyLeader = (player:GetAttribute("PartyHost") or 0) == 0 or player:GetAttribute("PartyHost") == player.UserId,
	}
	if not pads then
		return r
	end
	local distance = math.huge
	for _, pad in ipairs(pads:GetChildren()) do
		if pad:IsA("Model") then
			local empty = (pad:GetAttribute("Members") or "") == ""
				and (pad:GetAttribute("LeaderId") or 0) == 0
				and pad:GetAttribute("Phase") == "Idle"
				and pad:GetAttribute("Teleporting") ~= true
			if containsPlayer(pad) then
				r.Pad = pad
			elseif not r.Pad and inZone(pad, root) and empty then
				r.Pad = pad
			end
			local zone = pad:FindFirstChild("Zone")
			if empty and root and zone and zone:IsA("BasePart") then
				local d = (zone.Position - root.Position).Magnitude
				if d < distance then
					distance = d
					r.JoinPad = pad
				end
			end
		end
	end
	if r.Pad then
		local pad = r.Pad
		local leader = pad:GetAttribute("LeaderId") or 0
		r.Leader = leader == player.UserId or (leader == 0 and (pad:GetAttribute("Members") or "") == "")
		r.Phase = pad:GetAttribute("Phase") or "Idle"
		r.Map = pad:GetAttribute("Map")
		r.Difficulty = pad:GetAttribute("Difficulty")
		r.Modifiers = string.split(pad:GetAttribute("Modifiers") or "", ",")
		r.Teleporting = r.Teleporting or pad:GetAttribute("Teleporting") == true
	end
	return r
end
-- A side-effect-free plan is also available for diagnostics and boundary checks.
function hub.PlanLobby(r)
	local function plan(status, key, action, argument)
		return { Status = status, Key = key, Action = action, Argument = argument }
	end
	if not r.Available then
		return plan("Waiting for the lobby elevators")
	elseif r.Teleporting then
		return plan("Teleporting to the match")
	elseif not r.Alive or not r.Root then
		return plan("Waiting for your character")
	elseif not r.PartyLeader then
		return plan("Waiting for your party leader")
	elseif not r.Pad then
		if settings.AutoJoin and r.JoinPad then
			return plan("Joining an empty elevator", "AutoJoin", "Join")
		end
		return plan(
			settings.AutoJoin and "Waiting for an empty elevator" or "Step into an empty elevator, or enable Auto Join"
		)
	elseif not r.Leader then
		return plan("Waiting for the elevator leader")
	end
	local phase = r.Phase
	if phase ~= "Idle" and phase ~= "Map" and phase ~= "Difficulty" and phase ~= "Modifiers" and phase ~= "Ready" then
		return plan("Waiting: " .. tostring(phase))
	end
	if settings.AutoMap then
		if not Match.isPickable(settings.MapId) then
			return plan("Choose an available map")
		end
		if r.Map ~= settings.MapId or phase == "Idle" or phase == "Map" then
			if phase == "Ready" then
				return plan("Elevator already ready; leave and rejoin to change the map")
			elseif phase == "Modifiers" then
				return plan("Returning through mode selection", "AutoMap", "BackToDifficulty")
			elseif phase == "Difficulty" then
				return plan("Returning to map selection", "AutoMap", "BackToMap")
			end
			return plan("Selecting " .. settings.MapId, "AutoMap", "SetMap", settings.MapId)
		end
	end
	if phase == "Idle" or phase == "Map" then
		return plan("Waiting for map selection")
	end
	if settings.AutoMode then
		if not Match.allowsDifficulty(r.Map, settings.ModeId) then
			return plan("Mode unavailable on this map; choose " .. table.concat(Match.difficultiesFor(r.Map), " / "))
		end
		if r.Difficulty ~= settings.ModeId or phase == "Difficulty" then
			if phase == "Ready" then
				return plan("Elevator already ready; leave and rejoin to change the mode")
			elseif phase ~= "Difficulty" then
				return plan("Returning to mode selection", "AutoMode", "BackToDifficulty")
			end
			return plan("Selecting " .. settings.ModeId, "AutoMode", "SetDifficulty", settings.ModeId)
		end
	end
	if phase == "Difficulty" then
		return plan("Waiting for mode selection")
	end
	if settings.AutoModifiers then
		local current = r.Modifiers or {}
		for _, modifier in ipairs(Match.Modifiers) do
			local wanted = table.find(settings.Modifiers, modifier.Id) ~= nil
			local selected = table.find(current, modifier.Id) ~= nil
			if wanted ~= selected then
				if phase == "Ready" then
					return plan("Elevator already ready; leave and rejoin to change modifiers")
				end
				return plan(
					(wanted and "Enabling " or "Disabling ") .. modifier.Id,
					"AutoModifiers",
					"ToggleModifier",
					modifier.Id
				)
			end
		end
	end
	if not settings.AutoStart then
		return plan("Selection ready; Auto Start is off")
	end
	if hub.LobbyStarted == r.Pad then
		return plan("Start requested; waiting for teleport")
	elseif phase == "Modifiers" then
		return plan("Confirming current modifiers", "AutoStart", "ConfirmModifiers")
	elseif phase == "Ready" then
		if not Match.isPickable(r.Map) or not Match.allowsDifficulty(r.Map, r.Difficulty) then
			return plan("Waiting for a valid map and mode")
		end
		return plan("Starting the match", "AutoStart", "Start")
	end
	return plan("Waiting for elevator state")
end
local function pauseLobby(text)
	for _, key in ipairs(lobbyFeatures) do
		if settings[key] then
			settings[key] = false
			log(key, text)
		end
	end
	hub.RefreshButtons()
end
hub.PauseLobby = pauseLobby
function hub.StepLobby()
	local r = hub.LobbyReadiness()
	if not r.Teleporting and (not r.Pad or r.Phase == "Idle") then
		hub.LobbyStarted = nil
	end
	local plan = hub.PlanLobby(r)
	for _, key in ipairs(lobbyFeatures) do
		if active(key) then
			state(key, plan.Status)
		end
	end
	if not plan.Action or not active(plan.Key) then
		return
	end
	if plan.Action == "Join" then
		-- Recheck immediately before moving; never take over an occupied elevator.
		local pad = r.JoinPad
		if
			(pad:GetAttribute("Members") or "") ~= ""
			or (pad:GetAttribute("LeaderId") or 0) ~= 0
			or pad:GetAttribute("Phase") ~= "Idle"
			or pad:GetAttribute("Teleporting") == true
		then
			return
		end
		r.Root.CFrame = pad.Zone.CFrame
		r.Root.AssemblyLinearVelocity = Vector3.zero
		hub.LobbyStarted = nil
		return
	end
	if plan.Action == "Start" then
		-- One start submission per elevator session, even if its reply is uncertain.
		hub.LobbyStarted = r.Pad
	end
	local ok, reply = invoke(plan.Key, "PartyAction", plan.Action, plan.Argument)
	if not hub.Alive then
		return
	end
	if not ok then
		pauseLobby(resultText(reply, "Lobby request rejected; paused"))
		return
	end
	if plan.Action == "Start" then
		log("AutoStart", "Start accepted; waiting for teleport")
		return
	end
	local deadline = os.clock() + 4
	repeat
		if not active(plan.Key) then
			return
		end
		local current = hub.LobbyReadiness()
		if current.Teleporting then
			return
		end
		if current.Pad == r.Pad then
			local confirmed = (
				plan.Action == "SetMap"
				and current.Map == plan.Argument
				and current.Phase == "Difficulty"
			)
				or (plan.Action == "SetDifficulty" and current.Difficulty == plan.Argument and current.Phase == "Modifiers")
				or (plan.Action == "BackToMap" and current.Phase == "Map")
				or (plan.Action == "BackToDifficulty" and current.Phase == "Difficulty")
				or (plan.Action == "ConfirmModifiers" and current.Phase == "Ready")
				or (
					plan.Action == "ToggleModifier"
					and current.Phase == "Modifiers"
					and (table.find(current.Modifiers, plan.Argument) ~= nil)
						~= (table.find(r.Modifiers, plan.Argument) ~= nil)
				)
			if confirmed then
				log(plan.Key, plan.Action .. " confirmed")
				return
			end
		end
		task.wait(0.1)
	until os.clock() >= deadline
	pauseLobby("Elevator state not confirmed; paused")
end

local windUI = globals.__NTDHubWindUI
if not windUI or windUI.Window then
	local text
	if type(isfile) == "function" and isfile("NTDHub/WindUI.lua") then
		text = readfile("NTDHub/WindUI.lua")
	else
		text = game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua")
	end
	local run, err = loadstring(text, "WindUI")
	assert(run, err)
	windUI = run()
	globals.__NTDHubWindUI = windUI
end
hub.UI = windUI
local window = windUI:CreateWindow({
	Title = "NTDHub",
	Author = "Noob Tower Defense 2",
	Folder = "NTDHubUI",
	Icon = "tower-control",
	Size = UDim2.fromOffset(620, 500),
	Theme = "Dark",
	Transparent = false,
	ToggleKey = Enum.KeyCode.RightShift,
	OpenButton = { Title = "NTDHub", Enabled = true, Draggable = true, OnlyMobile = false },
})
hub.Window = window
local tabs = {
	Lobby = window:Tab({ Title = "Lobby", Icon = "map" }),
	Summon = window:Tab({ Title = "Summon", Icon = "sparkles" }),
	Rewards = window:Tab({ Title = "Rewards", Icon = "gift" }),
	Crates = window:Tab({ Title = "Crates", Icon = "package-open" }),
	Settings = window:Tab({ Title = "Settings", Icon = "settings" }),
}
hub.Tabs = tabs
hub.Labels = {}
hub.Toggles = {}
hub.Syncing = true
local features = {
	{ "AutoJoin", "Auto Join Empty Elevator" },
	{ "AutoMap", "Auto Select Map" },
	{ "AutoMode", "Auto Select Mode" },
	{ "AutoModifiers", "Auto Select Modifiers" },
	{ "AutoStart", "Auto Start" },
	{ "AutoSummon", "Auto Summon" },
	{ "AutoDaily", "Auto Claim Daily" },
	{ "AutoPlaytime", "Auto Claim Playtime" },
	{ "AutoPass", "Auto Claim Pass" },
	{ "AutoCrates", "Auto Open Crates" },
}
local function withSyncGuard(fn)
	local prev = hub.Syncing
	hub.Syncing = true
	local ok, err = pcall(fn)
	hub.Syncing = prev
	if not ok then
		warn("[NTDHub] UI sync error: " .. tostring(err))
	end
end
local function notify(title, content, duration)
	if hub.UI and type(hub.UI.Notify) == "function" then
		pcall(hub.UI.Notify, hub.UI, {
			Title = tostring(title),
			Content = tostring(content),
			Duration = duration or 2.5,
		})
	end
end
function hub.RefreshButtons()
	withSyncGuard(function()
		for _, entry in ipairs(features) do
			local toggle = hub.Toggles[entry[1]]
			if toggle and type(toggle.Set) == "function" then
				pcall(toggle.Set, toggle, settings[entry[1]])
			end
		end
	end)
end
function hub.RefreshUI()
	withSyncGuard(function()
		for _, entry in ipairs(features) do
			local toggle = hub.Toggles[entry[1]]
			if toggle and type(toggle.Set) == "function" then
				pcall(toggle.Set, toggle, settings[entry[1]])
			end
		end
		if hub.MapDropdown and type(hub.MapDropdown.Select) == "function" then
			pcall(hub.MapDropdown.Select, hub.MapDropdown, settings.MapId)
		end
		if hub.ModeDropdown and type(hub.ModeDropdown.Select) == "function" then
			pcall(hub.ModeDropdown.Select, hub.ModeDropdown, settings.ModeId)
		end
		if hub.ModifierDropdown and type(hub.ModifierDropdown.Select) == "function" then
			pcall(hub.ModifierDropdown.Select, hub.ModifierDropdown, table.clone(settings.Modifiers))
		end
		if hub.Widgets.SummonAmount and type(hub.Widgets.SummonAmount.Select) == "function" then
			pcall(hub.Widgets.SummonAmount.Select, hub.Widgets.SummonAmount, tostring(settings.SummonAmount))
		end
		if hub.Widgets.GoldReserve and type(hub.Widgets.GoldReserve.Set) == "function" then
			pcall(hub.Widgets.GoldReserve.Set, hub.Widgets.GoldReserve, tostring(settings.GoldReserve))
		end
		if hub.Widgets.SummonDelay and type(hub.Widgets.SummonDelay.Set) == "function" then
			pcall(hub.Widgets.SummonDelay.Set, hub.Widgets.SummonDelay, settings.SummonDelay)
		end
		if hub.Widgets.CrateId and type(hub.Widgets.CrateId.Select) == "function" then
			pcall(hub.Widgets.CrateId.Select, hub.Widgets.CrateId, settings.CrateId)
		end
		if hub.Widgets.CrateAmount and type(hub.Widgets.CrateAmount.Select) == "function" then
			pcall(hub.Widgets.CrateAmount.Select, hub.Widgets.CrateAmount, tostring(settings.CrateAmount))
		end
	end)
end
function hub.ApplySettings(data, includeToggles)
	if type(data) ~= "table" then
		return
	end
	if type(data.MapId) == "string" and Match.isPickable(data.MapId) then
		settings.MapId = data.MapId
	end
	if type(data.ModeId) == "string" and Match.getDifficulty(data.ModeId) then
		settings.ModeId = data.ModeId
	end
	if type(data.Modifiers) == "table" then
		settings.Modifiers = validModifiers(data.Modifiers)
	end
	if data.SummonAmount ~= nil then
		local amt = tonumber(data.SummonAmount)
		if amt == 10 or amt == 1 then
			settings.SummonAmount = amt
		end
	end
	if data.GoldReserve ~= nil then
		settings.GoldReserve = math.floor(number(data.GoldReserve, settings.GoldReserve, 0, 1e12))
	end
	if data.SummonDelay ~= nil then
		settings.SummonDelay = number(data.SummonDelay, settings.SummonDelay, 2, 30)
	end
	if data.CrateAmount ~= nil then
		settings.CrateAmount = math.floor(number(data.CrateAmount, settings.CrateAmount, 1, 3))
	end
	if type(data.CrateId) == "string" and Crates.get(data.CrateId) then
		settings.CrateId = data.CrateId
	end
	if includeToggles then
		for _, entry in ipairs(features) do
			local key = entry[1]
			if type(data[key]) == "boolean" then
				local target = data[key]
				settings[key] = target
				if key == "AutoStart" and target == true then
					hub.LobbyStarted = nil
				end
				hub.Next[key] = 0
				local busy = hub.Busy[key] or (table.find(lobbyFeatures, key) ~= nil and hub.Busy.Lobby)
				state(key, target and "Checking..." or (busy and "Stopping after pending request" or "Off"))
			end
		end
	end
	hub.Save()
	hub.LastOverview = nil
	hub.LastCrates = nil
	hub.RefreshUI()
end
function hub.Set(key, enabled)
	assert(hub.Toggles[key], "Unknown feature")
	settings[key] = enabled == true
	if key == "AutoStart" and enabled == true then
		hub.LobbyStarted = nil
	end
	hub.Next[key] = 0
	state(key, settings[key] and "Checking..." or (hub.Busy[key] and "Stopping after pending request" or "Off"))
	hub.RefreshButtons()
end
local function toggle(tab, key, title, desc)
	hub.Toggles[key] = tab:Toggle({
		Title = title,
		Desc = desc,
		Value = false,
		Callback = function(value)
			if not hub.Syncing then
				hub.Set(key, value)
			end
		end,
	})
	hub.Labels[key] = tab:Paragraph({ Title = "Status", Desc = "Off" })
end
tabs.Lobby:Section({ Title = "Match Setup" })
tabs.Lobby:Paragraph({
	Title = "Lobby automation",
	Desc = "Choose your map, mode and modifiers, then enable their toggles and Auto Start. Auto Join moves you into the nearest empty elevator. Only your own elevator is controlled.",
})
local mapIds = {}
for _, map in ipairs(Match.Maps) do
	if Match.isPickable(map.Id) then
		table.insert(mapIds, map.Id)
	end
end
hub.MapDropdown = tabs.Lobby:Dropdown({
	Title = "Map",
	Values = mapIds,
	Value = settings.MapId,
	Callback = function(value)
		if hub.Syncing then
			return
		end
		if type(value) == "table" then
			value = value[1]
		end
		if Match.isPickable(value) then
			settings.MapId = value
			hub.Save()
		end
	end,
})
local modeIds = {}
for _, mode in ipairs(Match.Difficulties) do
	table.insert(modeIds, mode.Id)
end
hub.ModeDropdown = tabs.Lobby:Dropdown({
	Title = "Mode (difficulty)",
	Desc = "The worker waits if the chosen mode is unavailable on the map.",
	Values = modeIds,
	Value = settings.ModeId,
	Callback = function(value)
		if hub.Syncing then
			return
		end
		if type(value) == "table" then
			value = value[1]
		end
		if Match.getDifficulty(value) then
			settings.ModeId = value
			hub.Save()
		end
	end,
})
local modifierIds = {}
for _, modifier in ipairs(Match.Modifiers) do
	table.insert(modifierIds, modifier.Id)
end
hub.ModifierDropdown = tabs.Lobby:Dropdown({
	Title = "Modifiers",
	Desc = "Choose any combination, or clear all for none. Sandbox gives no rewards.",
	Multi = true,
	AllowNone = true,
	Values = modifierIds,
	Value = table.clone(settings.Modifiers),
	Callback = function(value)
		if not hub.Syncing then
			settings.Modifiers = validModifiers(value)
			hub.Save()
		end
	end,
})
toggle(
	tabs.Lobby,
	"AutoJoin",
	"Auto Join Empty Elevator",
	"Moves your character into a free elevator. Does not join other players' elevators."
)
toggle(tabs.Lobby, "AutoMap", "Auto Select Map", "Selects your chosen map when you lead an elevator.")
toggle(tabs.Lobby, "AutoMode", "Auto Select Mode", "Selects your chosen difficulty after the map is confirmed.")
toggle(
	tabs.Lobby,
	"AutoModifiers",
	"Auto Select Modifiers",
	"Matches the selected modifiers exactly, including removing unchecked ones. Leave off to keep manual modifiers."
)
toggle(
	tabs.Lobby,
	"AutoStart",
	"Auto Start",
	"Confirms the current modifiers and starts the match once selections are ready."
)
tabs.Summon:Section({ Title = "Banner Summoning" })
hub.Overview = tabs.Summon:Paragraph({ Title = "Current balance", Desc = "Loading..." })
toggle(
	tabs.Summon,
	"AutoSummon",
	"Auto Summon",
	"Uses gold on the current banner. Pauses when your gold reserve would be crossed."
)
hub.Widgets.SummonAmount = tabs.Summon:Dropdown({
	Title = "Pull amount",
	Values = { "1", "10" },
	Value = tostring(settings.SummonAmount),
	Callback = function(value)
		if hub.Syncing or hub.Busy.AutoSummon then
			return
		end
		if type(value) == "table" then
			value = value[1]
		end
		settings.SummonAmount = value == "10" and 10 or 1
		hub.Save()
	end,
})
hub.Widgets.GoldReserve = tabs.Summon:Input({
	Title = "Gold reserve",
	Desc = "Gold to keep after each summon.",
	Value = tostring(settings.GoldReserve),
	Placeholder = "0",
	Callback = function(value)
		if hub.Syncing then
			return
		end
		settings.GoldReserve = math.floor(number(value, settings.GoldReserve, 0, 1e12))
		hub.Save()
	end,
})
hub.Widgets.SummonDelay = tabs.Summon:Slider({
	Title = "Summon delay",
	Step = 1,
	Value = { Min = 2, Max = 30, Default = settings.SummonDelay },
	Callback = function(value)
		if hub.Syncing then
			return
		end
		settings.SummonDelay = number(value, 5, 2, 30)
		hub.Save()
	end,
})
tabs.Rewards:Section({ Title = "Daily & Playtime" })
toggle(tabs.Rewards, "AutoDaily", "Auto Claim Daily", "Claims the daily reward when it becomes available.")
toggle(tabs.Rewards, "AutoPlaytime", "Auto Claim Playtime", "Claims earned playtime gifts as their timers finish.")
tabs.Rewards:Section({ Title = "Season Pass" })
toggle(
	tabs.Rewards,
	"AutoPass",
	"Auto Claim Pass",
	"Claims available free rewards and premium rewards you already own."
)
tabs.Crates:Section({ Title = "Owned Crates" })
hub.CrateOverview = tabs.Crates:Paragraph({ Title = "Inventory", Desc = "Loading..." })
toggle(tabs.Crates, "AutoCrates", "Auto Open Crates", "Opens the selected crates from your inventory.")
local crateIds = {}
for _, crate in ipairs(Crates.CRATES) do
	table.insert(crateIds, crate.Id)
end
hub.Widgets.CrateId = tabs.Crates:Dropdown({
	Title = "Crate type",
	Values = crateIds,
	Value = settings.CrateId,
	Callback = function(value)
		if hub.Syncing or hub.Busy.AutoCrates then
			return
		end
		if type(value) == "table" then
			value = value[1]
		end
		if Crates.get(value) then
			settings.CrateId = value
			hub.Save()
		end
	end,
})
hub.Widgets.CrateAmount = tabs.Crates:Dropdown({
	Title = "Crates per opening",
	Values = { "1", "2", "3" },
	Value = tostring(settings.CrateAmount),
	Callback = function(value)
		if hub.Syncing or hub.Busy.AutoCrates then
			return
		end
		if type(value) == "table" then
			value = value[1]
		end
		settings.CrateAmount = math.floor(number(value, 1, 1, 3))
		hub.Save()
	end,
})
function hub.StopAll()
	for _, entry in ipairs(features) do
		hub.Set(entry[1], false)
	end
end
function hub.Destroy()
	if not hub.Alive then
		return
	end
	for _, entry in ipairs(features) do
		settings[entry[1]] = false
	end
	hub.Alive = false
	hub.Save()
	for _, c in ipairs(hub.Connections) do
		c:Disconnect()
	end
	if hub.Window then
		pcall(hub.Window.Destroy, hub.Window)
	end
	if globals.__NTDHubWindUI == hub.UI then
		globals.__NTDHubWindUI = nil
	end
	if globals.NTDHub == hub then
		globals.NTDHub = nil
	end
end
tabs.Settings:Section({ Title = "Configuration" })
local initialConfigs = ConfigManager:ListConfigs()
local initialAutoload = ConfigManager:GetAutoload()
local selectedConfig = initialAutoload or initialConfigs[1] or "default"
local configNameInput = selectedConfig
local function buildConfigStatus()
	return "Active: "
		.. (ConfigManager.Active or "None")
		.. "  |  Autoload: "
		.. (ConfigManager:GetAutoload() or "None")
		.. (fs and "" or "  |  Filesystem unavailable")
end
local configStatusPara = tabs.Settings:Paragraph({
	Title = "Config Status",
	Desc = buildConfigStatus(),
})
local configNameWidget = tabs.Settings:Input({
	Title = "Config Name",
	Desc = "Profile name to save or overwrite.",
	Placeholder = "default",
	Value = configNameInput,
	Callback = function(v)
		if hub.Syncing then
			return
		end
		if type(v) == "string" and v ~= "" then
			configNameInput = sanitizeConfigName(v)
		end
	end,
})
local cfgDropdown = tabs.Settings:Dropdown({
	Title = "Saved Configs",
	Values = initialConfigs,
	Value = table.find(initialConfigs, selectedConfig) and selectedConfig or nil,
	AllowNone = true,
	Callback = function(v)
		if hub.Syncing then
			return
		end
		if type(v) == "table" then
			v = v[1]
		end
		if type(v) == "string" and v ~= "" then
			selectedConfig = v
			configNameInput = v
			if configNameWidget and type(configNameWidget.Set) == "function" then
				withSyncGuard(function()
					pcall(configNameWidget.Set, configNameWidget, v)
				end)
			end
		end
	end,
})
local function refreshConfigUI()
	local list = ConfigManager:ListConfigs()
	if ConfigManager.Active and table.find(list, ConfigManager.Active) then
		selectedConfig = ConfigManager.Active
	elseif not table.find(list, selectedConfig) then
		selectedConfig = list[1] or "default"
	end
	withSyncGuard(function()
		if cfgDropdown and type(cfgDropdown.Refresh) == "function" then
			pcall(cfgDropdown.Refresh, cfgDropdown, list)
		end
		if cfgDropdown and type(cfgDropdown.Select) == "function" then
			pcall(cfgDropdown.Select, cfgDropdown, table.find(list, selectedConfig) and selectedConfig or nil)
		end
		if configNameWidget and type(configNameWidget.Set) == "function" then
			pcall(configNameWidget.Set, configNameWidget, configNameInput)
		end
	end)
	if configStatusPara and type(configStatusPara.SetDesc) == "function" then
		pcall(configStatusPara.SetDesc, configStatusPara, buildConfigStatus())
	end
end
tabs.Settings:Button({
	Title = "Save Config",
	Icon = "save",
	Callback = function()
		local target = (configNameInput ~= "" and configNameInput) or selectedConfig
		local ok, msg = ConfigManager:Save(target)
		if ok then
			selectedConfig = msg
			configNameInput = msg
		end
		refreshConfigUI()
		notify("Configs", ok and ("Saved " .. tostring(msg)) or tostring(msg), 2.5)
	end,
})
tabs.Settings:Button({
	Title = "Load Selected Config",
	Icon = "folder-open",
	Callback = function()
		local target = (selectedConfig ~= "" and selectedConfig) or configNameInput
		local ok, msg = ConfigManager:Load(target)
		if ok then
			selectedConfig = msg
			configNameInput = msg
		end
		refreshConfigUI()
		notify("Configs", ok and ("Loaded " .. tostring(msg)) or tostring(msg), 2.5)
	end,
})
tabs.Settings:Button({
	Title = "Delete Selected Config",
	Icon = "trash-2",
	Callback = function()
		local target = (selectedConfig ~= "" and selectedConfig) or configNameInput
		local ok, msg = ConfigManager:Delete(target)
		if ok then
			local remaining = ConfigManager:ListConfigs()
			selectedConfig = remaining[1] or "default"
			configNameInput = selectedConfig
		end
		refreshConfigUI()
		notify("Configs", ok and ("Deleted " .. tostring(msg)) or tostring(msg), 2.5)
	end,
})
tabs.Settings:Button({
	Title = "Set Selected as Autoload",
	Icon = "check",
	Callback = function()
		local target = (selectedConfig ~= "" and selectedConfig) or configNameInput
		local ok, msg = ConfigManager:SetAutoload(target)
		refreshConfigUI()
		notify("Autoload", ok and ("Autoload set to " .. tostring(msg)) or tostring(msg), 2.5)
	end,
})
tabs.Settings:Button({
	Title = "Clear Autoload",
	Icon = "x",
	Callback = function()
		local ok, err = ConfigManager:ClearAutoload()
		refreshConfigUI()
		notify("Autoload", ok and "Autoload cleared" or tostring(err), 2.5)
	end,
})
tabs.Settings:Button({
	Title = "Refresh Config List",
	Icon = "refresh-cw",
	Callback = function()
		refreshConfigUI()
		local count = #ConfigManager:ListConfigs()
		notify("Configs", "Found " .. count .. " config(s)", 2)
	end,
})
tabs.Settings:Button({
	Title = "Reset to Defaults",
	Icon = "rotate-ccw",
	Callback = function()
		hub.ApplySettings(DEFAULT_SETTINGS, true)
		ConfigManager.Active = nil
		refreshConfigUI()
		notify("Configs", "Reset to default settings", 2.5)
	end,
})
tabs.Settings:Section({ Title = "Session" })
tabs.Settings:Paragraph({
	Title = "NTDHub v" .. hub.Version,
	Desc = "Right Shift toggles the window. The floating button works with touch. Named configs and autoload can be managed above.",
})
tabs.Settings:Button({ Title = "Stop All", Icon = "square", Callback = hub.StopAll })
tabs.Settings:Button({ Title = "Unload NTDHub", Icon = "power", Callback = hub.Destroy })
if type(window.OnDestroy) == "function" then
	window:OnDestroy(hub.Destroy)
end
hub.Syncing = false
task.spawn(function()
	while hub.Alive do
		local enabled = false
		for _, key in ipairs(lobbyFeatures) do
			enabled = enabled or active(key)
		end
		if enabled then
			hub.Busy.Lobby = true
			local ok, err = pcall(hub.StepLobby)
			hub.Busy.Lobby = false
			if not ok and hub.Alive then
				pauseLobby("Paused: " .. tostring(err):sub(1, 130))
			end
		end
		task.wait(0.6)
	end
end)
local jobs = {
	AutoSummon = hub.StepSummon,
	AutoDaily = hub.StepDaily,
	AutoPlaytime = hub.StepPlaytime,
	AutoPass = hub.StepPass,
	AutoCrates = hub.StepCrates,
}
for key, step in pairs(jobs) do
	task.spawn(function()
		while hub.Alive do
			if active(key) and os.clock() >= (hub.Next[key] or 0) then
				hub.Busy[key] = true
				local ok, err = pcall(step)
				hub.Busy[key] = false
				if not ok and hub.Alive then
					settings[key] = false
					log(key, "Paused: " .. tostring(err):sub(1, 130))
					hub.RefreshButtons()
				end
				local delay = key == "AutoSummon" and settings.SummonDelay or key == "AutoCrates" and 4 or 8
				hub.Next[key] = os.clock() + delay
			end
			task.wait(0.3)
		end
	end)
end
task.spawn(function()
	while hub.Alive do
		local ok, r = pcall(hub.Readiness)
		if ok then
			local text = "Gold: " .. tostring(r.Gold or "?") .. "  |  " .. tostring(r.Cost) .. " gold / pull batch"
			if hub.LastOverview ~= text then
				hub.LastOverview = text
				pcall(hub.Overview.SetDesc, hub.Overview, text)
			end
			local ct = settings.CrateId .. ": " .. r.CrateCount .. " owned"
			if hub.LastCrates ~= ct then
				hub.LastCrates = ct
				pcall(hub.CrateOverview.SetDesc, hub.CrateOverview, ct)
			end
		end
		task.wait(1)
	end
end)
local startupAutoload = ConfigManager:GetAutoload()
if startupAutoload then
	local okLoad, loadedMsg = ConfigManager:Load(startupAutoload)
	if okLoad then
		selectedConfig = loadedMsg
		configNameInput = loadedMsg
	end
	refreshConfigUI()
	notify("Autoload", okLoad and ("Loaded config: " .. tostring(loadedMsg)) or tostring(loadedMsg), 3)
else
	hub.RefreshUI()
	refreshConfigUI()
end
return hub
