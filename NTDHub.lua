-- NTDHub 0.1.0 - Noob Tower Defense 2 lobby helpers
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
local hub = {
	Version = "0.1.1",
	Alive = true,
	Connections = {},
	Status = {},
	Busy = {},
	Next = {},
	Settings = {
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
	},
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
-- Only preferences persist. Every automation starts OFF on each execution.
if fs then
	pcall(function()
		if isfile(configPath) then
			local saved = HTTP:JSONDecode(readfile(configPath))
			if type(saved) ~= "table" then
				return
			end
			settings.SummonAmount = saved.SummonAmount == 10 and 10 or 1
			settings.GoldReserve = math.floor(number(saved.GoldReserve, 0, 0, 1e12))
			settings.SummonDelay = number(saved.SummonDelay, 5, 2, 60)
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
			if not isfolder("NTDHub") then
				makefolder("NTDHub")
			end
			writefile(
				configPath,
				HTTP:JSONEncode({
					SummonAmount = settings.SummonAmount,
					GoldReserve = settings.GoldReserve,
					SummonDelay = settings.SummonDelay,
					CrateId = settings.CrateId,
					CrateAmount = settings.CrateAmount,
				})
			)
		end)
	end
end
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

local windUI = globals.__NTDHubWindUI
if not windUI then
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
	{ "AutoSummon", "Auto Summon" },
	{ "AutoDaily", "Auto Claim Daily" },
	{ "AutoPlaytime", "Auto Claim Playtime" },
	{ "AutoPass", "Auto Claim Pass" },
	{ "AutoCrates", "Auto Open Crates" },
}
function hub.RefreshButtons()
	hub.Syncing = true
	for _, entry in ipairs(features) do
		local toggle = hub.Toggles[entry[1]]
		if toggle then
			pcall(toggle.Set, toggle, settings[entry[1]])
		end
	end
	hub.Syncing = false
end
function hub.Set(key, enabled)
	assert(hub.Toggles[key], "Unknown feature")
	settings[key] = enabled == true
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
tabs.Summon:Section({ Title = "Banner Summoning" })
hub.Overview = tabs.Summon:Paragraph({ Title = "Current balance", Desc = "Loading..." })
toggle(
	tabs.Summon,
	"AutoSummon",
	"Auto Summon",
	"Uses gold on the current banner. Pauses when your gold reserve would be crossed."
)
tabs.Summon:Dropdown({
	Title = "Pull amount",
	Values = { "1", "10" },
	Value = tostring(settings.SummonAmount),
	Callback = function(value)
		if hub.Syncing or hub.Busy.AutoSummon then
			return
		end
		settings.SummonAmount = value == "10" and 10 or 1
		hub.Save()
	end,
})
tabs.Summon:Input({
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
tabs.Summon:Slider({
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
tabs.Crates:Dropdown({
	Title = "Crate type",
	Values = crateIds,
	Value = settings.CrateId,
	Callback = function(value)
		if hub.Syncing or hub.Busy.AutoCrates then
			return
		end
		if Crates.get(value) then
			settings.CrateId = value
			hub.Save()
		end
	end,
})
tabs.Crates:Dropdown({
	Title = "Crates per opening",
	Values = { "1", "2", "3" },
	Value = tostring(settings.CrateAmount),
	Callback = function(value)
		if hub.Syncing or hub.Busy.AutoCrates then
			return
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
	if globals.NTDHub == hub then
		globals.NTDHub = nil
	end
end
tabs.Settings:Section({ Title = "Session" })
tabs.Settings:Paragraph({
	Title = "NTDHub v" .. hub.Version,
	Desc = "Right Shift toggles the window. The floating button works with touch. Preferences are saved; automation starts off each session.",
})
tabs.Settings:Button({ Title = "Stop All", Icon = "square", Callback = hub.StopAll })
tabs.Settings:Button({ Title = "Unload NTDHub", Icon = "power", Callback = hub.Destroy })
if type(window.OnDestroy) == "function" then
	window:OnDestroy(hub.Destroy)
end
hub.Syncing = false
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
hub.RefreshButtons()
return hub
