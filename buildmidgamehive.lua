local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local function getGlobalEnv()
	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and type(env) == "table" then return env end
	end
	return _G
end
local env = getGlobalEnv()

local CLEANUP_KEY = "__midgamehive_cleanup"
if type(env[CLEANUP_KEY]) == "function" then
	pcall(env[CLEANUP_KEY])
end

local function requireModule(name)
	local ok, mod = pcall(function()
		return require(ReplicatedStorage:WaitForChild(name, 10))
	end)
	if ok then return mod end
	return nil
end

local Events = requireModule("Events")
local Cache = requireModule("ClientStatCache")
local BeeTypes = requireModule("BeeTypes")
local ItemPackages = requireModule("ItemPackages")

local GameRefs = {
	Modules = {
		Events = "ReplicatedStorage.Events",
		ClientStatCache = "ReplicatedStorage.ClientStatCache",
		BeeTypes = "ReplicatedStorage.BeeTypes",
		ItemPackages = "ReplicatedStorage.ItemPackages",
	},
	Remotes = {
		Roll = "ConstructHiveCellFromEgg",
		Settings = "PlayerSettingsEvent",
		Purchase = "ItemPackageEvent",
		RefreshSettings = "RetrievePlayerStat",
		RefreshAll = "RetrievePlayerStats",
	},
	CachePaths = {
		RoyalJelly = { "Eggs", "RoyalJelly" },
		Honeycomb = "Honeycomb",
		DiscoveredBees = "DiscoveredBees",
		EggUses = { "Totals", "EggUses" },
		Settings = "Settings",
	},
	SettingsKeys = { "RollToLegendary", "RollToMythic", "RollToGifted", "RollToMutation" },
	CoreStats = {
		Honey = "Honey",
	},
	Workspace = {
		Honeycombs = "Honeycombs",
		HivePlatforms = "HivePlatforms",
		Shops = "Shops",
		RoyalJellyShop = "JellyDispenser",
	},
	Blueprint = {
		Legendaries = { { name = "Music", target = 4 }, { name = "Baby", target = 4 } },
		Utilities = { "Bumble", "Commander", "Looker", "Ninja", "Cool", "Stubborn", "Bucko", "Frosty", "Carpenter" },
		Filler = "Bubble",
	},
	Package = { Category = "Eggs", Type = "RoyalJelly" },
	Probe = {
		verifiedOn = "2026-12-23 live client place 1537690962 (cache/workspace hive shape, settings refresh, no-spend plan and gate tests)",
		unverifiedInGame = {
			"Rolling an empty unlocked workspace cell with RoyalJelly (EggTypes.Get says AutoJelly/Transform, not spend-tested).",
			"Roll distance after direct Character.HumanoidRootPart CFrame snap (settings next, then ConstructHiveCellFromEgg).",
			"Real honey purchase of RoyalJelly via ItemPackageEvent and RollToLegendary auto-jelly spend (can overshoot caps by one call; counted from amountLeft afterward).",
			"Reading mutated cells (Mutas/Mutations/Mutation/Mutated) - probe account had no mutated bee.",
		},
	},
}

local CORE_UTILITIES = GameRefs.Blueprint.Utilities
local CORE_UTILITY_SET = {}
for _, name in ipairs(CORE_UTILITIES) do CORE_UTILITY_SET[name] = true end
local FILLER_BEE = GameRefs.Blueprint.Filler
local BLUEPRINT_SET = { Music = true, Baby = true, Bubble = true }
for _, name in ipairs(CORE_UTILITIES) do BLUEPRINT_SET[name] = true end

local FALLBACK_RARITY = {
	Basic = "Common",
	Bomber = "Rare", Brave = "Rare", Bumble = "Rare", Cool = "Rare", Hasty = "Rare",
	Looker = "Rare", Rad = "Rare", Rascal = "Rare", Stubborn = "Rare",
	Bubble = "Epic", Bucko = "Epic", Commander = "Epic", Demo = "Epic", Exhausted = "Epic",
	Fire = "Epic", Frosty = "Epic", Honey = "Epic", Rage = "Epic", Riley = "Epic", Shocked = "Epic",
	Baby = "Legendary", Carpenter = "Legendary", Demon = "Legendary", Diamond = "Legendary",
	Lion = "Legendary", Music = "Legendary", Ninja = "Legendary", Shy = "Legendary",
	Buoyant = "Mythic", Fuzzy = "Mythic", Precise = "Mythic", Spicy = "Mythic", Tadpole = "Mythic", Vector = "Mythic",
	Bear = "Event", Windy = "Event", Digital = "Event", Gummy = "Event", Puppy = "Event", Photon = "Event",
	Tabby = "Event", Vicious = "Event", Cobalt = "Event", Crimson = "Event", Festive = "Event",
}
local rarityCache = {}
local function rarityOf(bee)
	if not bee or bee == "" then return nil end
	local cached = rarityCache[bee]
	if cached ~= nil then return cached or nil end
	if BeeTypes then
		local ok, def = pcall(function() return BeeTypes:Get(bee) end)
		if ok and type(def) == "table" and type(def.Rarity) == "string" then
			rarityCache[bee] = def.Rarity
			return def.Rarity
		end
	end
	local fallback = FALLBACK_RARITY[bee]
	rarityCache[bee] = fallback or false
	return fallback
end

local beeIdCache = {}
local function beeIdOf(bee)
	if not bee or bee == "" then return nil end
	local cached = beeIdCache[bee]
	if cached ~= nil then return cached or nil end
	local id = nil
	if BeeTypes then
		local ok, def = pcall(function() return BeeTypes:Get(bee) end)
		if ok and type(def) == "table" then
			id = def.ID or def.Id or def.BeeID or def.Name
		end
	end
	beeIdCache[bee] = id or false
	return id
end

local DEFAULTS = {
	Enabled = true,
	MinHiveLevel = 8,
	MinHiveSlots = 35,
	AutoBuyRJ = true,
	MinHoneyReserve = 500000000,
	RJBuyBatchSize = 100,
	MaxRJPerRun = 2000,
	MaxRJPerSlotAttempt = 200,
	KeepAllGifted = true,
	KeepAllMythics = true,
	KeepAllEvents = true,
	ProtectedSlots = {},
	MaxHoneySpentPerSession = math.huge,
	RollDelay = 0.35,
}

local function copyDefaults()
	local out = {}
	for key, value in pairs(DEFAULTS) do
		out[key] = type(value) == "table" and {} or value
	end
	return out
end

-- Resolve the config table at Start. "Enabled" alone is too generic (other scripts
-- use it), so flat CFG is used only when it carries a MidgameHive-specific key.
local MIDGAME_CFG_KEYS = {
	"MinHiveLevel", "MinHiveSlots", "AutoBuyRJ", "MinHoneyReserve", "RJBuyBatchSize",
	"MaxRJPerRun", "MaxRJPerSlotAttempt", "KeepAllGifted", "KeepAllMythics",
	"KeepAllEvents", "ProtectedSlots", "MaxHoneySpentPerSession", "RollDelay",
}
local function resolveConfigTarget()
	local cfg = env.CFG
	if type(cfg) == "table" then
		if type(cfg.AutoMidgameHive) == "table" then return cfg.AutoMidgameHive, "CFG.AutoMidgameHive" end
		if type(cfg.MidgameHive) == "table" then return cfg.MidgameHive, "CFG.MidgameHive" end
		for _, key in ipairs(MIDGAME_CFG_KEYS) do
			if cfg[key] ~= nil then return cfg, "CFG" end
		end
		cfg.AutoMidgameHive = {}
		return cfg.AutoMidgameHive, "CFG.AutoMidgameHive (created)"
	end
	if type(env.AutoMidgameHiveConfig) ~= "table" then env.AutoMidgameHiveConfig = {} end
	return env.AutoMidgameHiveConfig, "getgenv().AutoMidgameHiveConfig"
end

local function finiteNumber(value, default, min, max)
	local n = tonumber(value)
	if not n or n ~= n then n = default end
	if n == math.huge or n == -math.huge then
		if default ~= math.huge then n = default end
	end
	if min and n < min then n = min end
	if max and n > max then n = max end
	return n
end

local function parseSlotString(value)
	if type(value) ~= "string" then return nil end
	local x, y = string.match(value, "^%s*[xX]?%s*(%d+)%s*[,;]%s*[yY]?%s*(%d+)%s*$")
	x, y = tonumber(x), tonumber(y)
	if x and y then return x, y end
	return nil
end

local function buildProtectedSet(raw)
	local set = {}
	if type(raw) ~= "table" then return set end
	local function add(x, y)
		x, y = tonumber(x), tonumber(y)
		if x and y then set[x .. "," .. y] = true end
	end
	for key, value in pairs(raw) do
		local kx, ky = parseSlotString(key)
		if kx and ky then add(kx, ky) end
		if type(value) == "string" then
			local vx, vy = parseSlotString(value)
			if vx and vy then add(vx, vy) end
		elseif type(value) == "table" then
			add(value.x or value.X or value[1] or value.col, value.y or value.Y or value[2] or value.row)
		end
	end
	return set
end

local function normalizeConfig(source)
	local merged = copyDefaults()
	if type(source) == "table" then
		for key, value in pairs(source) do merged[key] = value end
	end
	local cfg = {}
	cfg.Enabled = merged.Enabled == true
	cfg.MinHiveLevel = finiteNumber(merged.MinHiveLevel, DEFAULTS.MinHiveLevel, 0)
	cfg.MinHiveSlots = math.floor(finiteNumber(merged.MinHiveSlots, DEFAULTS.MinHiveSlots, 0))
	cfg.AutoBuyRJ = merged.AutoBuyRJ == true
	cfg.MinHoneyReserve = finiteNumber(merged.MinHoneyReserve, DEFAULTS.MinHoneyReserve, 0)
	cfg.RJBuyBatchSize = math.floor(finiteNumber(merged.RJBuyBatchSize, DEFAULTS.RJBuyBatchSize, 1))
	cfg.MaxRJPerRun = math.floor(finiteNumber(merged.MaxRJPerRun, DEFAULTS.MaxRJPerRun, 1))
	cfg.MaxRJPerSlotAttempt = math.floor(finiteNumber(merged.MaxRJPerSlotAttempt, DEFAULTS.MaxRJPerSlotAttempt, 1))
	cfg.KeepAllGifted = merged.KeepAllGifted == true
	cfg.KeepAllMythics = merged.KeepAllMythics == true
	cfg.KeepAllEvents = merged.KeepAllEvents == true
	cfg.ProtectedSlots = type(merged.ProtectedSlots) == "table" and merged.ProtectedSlots or {}
	cfg.MaxHoneySpentPerSession = finiteNumber(merged.MaxHoneySpentPerSession, math.huge, 0)
	if cfg.MaxHoneySpentPerSession == -math.huge then cfg.MaxHoneySpentPerSession = math.huge end
	cfg.RollDelay = finiteNumber(merged.RollDelay, DEFAULTS.RollDelay, 0.05, 60)
	cfg._protectedSet = buildProtectedSet(cfg.ProtectedSlots)
	return cfg
end

local function ensureDefaultsOnTarget(target)
	for key, value in pairs(DEFAULTS) do
		if target[key] == nil then
			target[key] = type(value) == "table" and {} or value
		end
	end
end

local function formatNumber(value)
	local n = tonumber(value) or 0
	if n == math.huge then return "unlimited" end
	if math.abs(n) >= 1e12 then return string.format("%.2fT", n / 1e12) end
	if math.abs(n) >= 1e9 then return string.format("%.2fB", n / 1e9) end
	if math.abs(n) >= 1e6 then return string.format("%.2fM", n / 1e6) end
	if math.abs(n) >= 1e3 then return string.format("%.1fK", n / 1e3) end
	return string.format("%d", math.floor(n + 0.5))
end

local state = {
	running = false,
	token = nil,
	cfg = nil,
	configTarget = nil,
	configSource = nil,
	status = "idle",
	lastLoggedStatus = nil,
	progress = nil,
	logs = {},
	startedAt = 0,
	rjSpent = 0,
	honeySpent = 0,
	totalBought = 0,
	purchases = 0,
	slotAttempts = {},
	failStreak = 0,
	backoffUntil = 0,
	settingsNextAttempt = 0,
	settingsFailStreak = 0,
	lastGateReason = nil,
	lastDoneLogged = false,
}

local function pushLog(message)
	local line = os.date("%H:%M:%S") .. "  " .. tostring(message)
	state.logs[#state.logs + 1] = line
	if #state.logs > 80 then table.remove(state.logs, 1) end
	print("[AutoMidgameHive] " .. tostring(message))
end

local refreshProgressText

local function setStatus(text, logNow)
	text = tostring(text)
	if state.status == text then return end
	state.status = text
	if logNow then
		pushLog(text)
		state.lastLoggedStatus = text
	end
	if refreshProgressText then refreshProgressText() end
end

local function getHoney()
	local ok, value = pcall(function()
		local stats = LocalPlayer:FindFirstChild("CoreStats")
		local honey = stats and stats:FindFirstChild(GameRefs.CoreStats.Honey)
		return honey and tonumber(honey.Value) or nil
	end)
	if ok then return value end
	return nil
end

local function readStats()
	if not Cache then return nil end
	local ok, stats = pcall(function() return Cache:Get() end)
	if ok and type(stats) == "table" then return stats end
	return nil
end

local function refreshSettingsCache()
	if not Cache then return nil end
	local ok, result = pcall(function() return Cache:Update(GameRefs.CachePaths.Settings) end)
	if ok and type(result) == "table" then return result end
	local okFull, stats = pcall(function() return Cache:Update() end)
	if okFull and type(stats) == "table" then return stats.Settings end
	return nil
end

local function refreshAllStats()
	if not Cache then return nil end
	local ok, stats = pcall(function() return Cache:Update() end)
	if ok and type(stats) == "table" then return stats end
	return readStats()
end

local function traitsGifted(traits)
	if type(traits) ~= "table" then return false end
	for _, trait in ipairs(traits) do
		if trait == "Gifted" then return true end
	end
	for key, value in pairs(traits) do
		if key == "Gifted" or value == "Gifted" then return true end
	end
	return false
end

local function valuePosition(value)
	if typeof(value) == "Vector3" then return value end
	if typeof(value) == "CFrame" then return value.Position end
	local ok, pos = pcall(function() return value and value.Position end)
	if ok and typeof(pos) == "Vector3" then return pos end
	return nil
end

local function findOwnHive()
	local direct = LocalPlayer:FindFirstChild("Honeycomb")
	local directHive = direct and direct.Value
	if typeof(directHive) == "Instance" and directHive:IsA("Model") then
		return directHive, "LocalPlayer.Honeycomb.Value"
	end
	local root = Workspace:FindFirstChild(GameRefs.Workspace.Honeycombs)
	if not root then return nil, nil end
	local hives = root:GetChildren()
	for _, hive in ipairs(hives) do
		local owner = hive:FindFirstChild("Owner")
		if owner and owner.Value == LocalPlayer then
			return hive, "hive.Owner"
		end
	end
	local platforms = Workspace:FindFirstChild(GameRefs.Workspace.HivePlatforms)
	if platforms then
		for _, platform in ipairs(platforms:GetChildren()) do
			local playerRef = platform:FindFirstChild("PlayerRef")
			local hiveRef = platform:FindFirstChild("Hive")
			local hive = hiveRef and hiveRef.Value
			if playerRef and playerRef.Value == LocalPlayer and typeof(hive) == "Instance" and hive:IsA("Model") then
				return hive, "HivePlatforms.PlayerRef"
			end
		end
	end
	for _, hive in ipairs(hives) do
		local display = hive:FindFirstChild("Display")
		local ownerName = display and display:FindFirstChild("OwnerName", true)
		if ownerName and type(ownerName.Text) == "string" and ownerName.Text == LocalPlayer.Name then
			return hive, "hive.Display.OwnerName"
		end
	end
	local character = LocalPlayer.Character
	local humanoidRoot = character and character:FindFirstChild("HumanoidRootPart")
	local pos = humanoidRoot and humanoidRoot.Position
	if pos then
		local bestHive, bestDist = nil, nil
		for _, hive in ipairs(hives) do
			local owner = hive:FindFirstChild("Owner")
			local ownerValue = owner and owner.Value
			if ownerValue == nil or ownerValue == LocalPlayer then
				local spawnPos = hive:FindFirstChild("SpawnPos")
				local p = valuePosition(spawnPos and spawnPos.Value)
				if p and p.Y > -1000 then
					local dist = (p - pos).Magnitude
					if dist <= 60 and (not bestDist or dist < bestDist) then
						bestHive, bestDist = hive, dist
					end
				end
			end
		end
		if bestHive then
			return bestHive, string.format("nearest_hive_spawn(%.1f studs)", bestDist)
		end
	end
	return nil, nil
end

local function readHiveWorkspace(hive)
	local result = { unlocked = 0, total = 0, cells = {} }
	if not hive then return nil end
	local folder = hive:FindFirstChild("Cells")
	if not folder then return nil end
	for _, inst in ipairs(folder:GetChildren()) do
		local xNode = inst:FindFirstChild("CellX")
		local yNode = inst:FindFirstChild("CellY")
		local x = xNode and tonumber(xNode.Value) or tonumber(string.match(inst.Name, "C(%d+),"))
		local y = yNode and tonumber(yNode.Value) or tonumber(string.match(inst.Name, ",(%d+)$"))
		if x and y then
			local lockedNode = inst:FindFirstChild("CellLocked")
			local locked = lockedNode ~= nil and lockedNode.Value == true
			result.total += 1
			if not locked then result.unlocked += 1 end
			local cellType = inst:FindFirstChild("CellType")
			result.cells[x .. "," .. y] = {
				x = x,
				y = y,
				locked = locked,
				bee = cellType and tostring(cellType.Value) or nil,
			}
		end
	end
	if result.total == 0 then return nil end
	return result
end
local function mutationOf(data)
	local raw = data.Mutas or data.Mutations or data.Mutation or data.Mutated
	if type(raw) == "table" then
		local names = {}
		for key, value in pairs(raw) do
			if type(key) == "string" then
				names[#names + 1] = key .. (type(value) == "number" and value > 1 and ("x" .. tostring(value)) or "")
			elseif type(value) == "string" then
				names[#names + 1] = value
			end
		end
		if #names == 0 then return nil end
		table.sort(names)
		return table.concat(names, ",")
	end
	if raw ~= nil and raw ~= false then return tostring(raw) end
	return nil
end

local function buildSnapshot(stats, cfg)
	local honeycomb = stats and stats.Honeycomb
	if type(honeycomb) ~= "table" then return nil end

	local ownHive, hiveSource = findOwnHive()
	local workspaceHive = readHiveWorkspace(ownHive)
	local hivePos = nil
	if ownHive then
		local spawnNode = ownHive:FindFirstChild("SpawnPos")
		local p = spawnNode and valuePosition(spawnNode.Value)
		if p and p.Y > -1000 then hivePos = p end
	end
	local protectedSlots = cfg._protectedSet or {}
	local cells, occupied = {}, {}
	local levelSum = 0

	for x = 1, 5 do
		local column = honeycomb["x" .. x] or honeycomb[x]
		if type(column) == "table" then
			for y = 1, 10 do
				local data = column["y" .. y] or column[y]
				if type(data) == "table" and type(data.Type) == "string" and data.Type ~= "" then
					local key = x .. "," .. y
					local bee = string.gsub(data.Type, "Bee$", "")
					local level = tonumber(data.Lvl or data.Level) or 0
					local wsCell = workspaceHive and workspaceHive.cells[key]
					local cell = {
						x = x,
						y = y,
						key = key,
						bee = bee,
						beeId = beeIdOf(bee),
						rarity = rarityOf(bee),
						gifted = traitsGifted(data.Traits),
						mutation = mutationOf(data),
						level = level,
						slotLocked = wsCell ~= nil and wsCell.locked == true,
						protectedSlot = protectedSlots[key] == true,
						empty = false,
					}
					if wsCell == nil and workspaceHive == nil then
						cell.slotLocked = data.Locked == true or data.Lock == true or data.IsLocked == true
					end
					cells[#cells + 1] = cell
					occupied[key] = true
					levelSum += level
				end
			end
		end
	end

	local emptyCells = {}
	if workspaceHive then
		for key, wsCell in pairs(workspaceHive.cells) do
			local wsType = wsCell.bee
			local emptyInWorkspace = not wsType or wsType == "" or wsType == "Empty" or wsType == "EmptyCell"
			if not wsCell.locked and not occupied[key] and emptyInWorkspace and not protectedSlots[key] then
				emptyCells[#emptyCells + 1] = {
					x = wsCell.x,
					y = wsCell.y,
					key = key,
					bee = "Empty",
					rarity = nil,
					gifted = false,
					level = 0,
					slotLocked = false,
					protectedSlot = false,
					empty = true,
				}
			end
		end
	end

	local function byGrid(a, b)
		if a.x == b.x then return a.y < b.y end
		return a.x < b.x
	end
	table.sort(cells, byGrid)
	table.sort(emptyCells, byGrid)
	for index, cell in ipairs(cells) do cell.index = index end

	local unlockedKnown = workspaceHive ~= nil
	local unlockedSlots = workspaceHive and workspaceHive.unlocked or #cells
	local honey = getHoney()
	if honey == nil then honey = tonumber(stats.Honey) end

	return {
		cells = cells,
		emptyCells = emptyCells,
		occupiedCount = #cells,
		unlockedSlots = unlockedSlots,
		unlockedKnown = unlockedKnown,
		avgLevel = #cells > 0 and (levelSum / #cells) or 0,
		ownHiveName = ownHive and ownHive.Name or nil,
		hiveSource = hiveSource,
		hivePos = hivePos,
		rj = tonumber(stats.Eggs and stats.Eggs.RoyalJelly),
		honey = honey or 0,
		settings = stats.Settings,
	}
end

local function markBaseProtection(cell, cfg)
	if cell.slotLocked then
		cell.protected = true
		cell.protectionReason = "locked"
	elseif cell.protectedSlot then
		cell.protected = true
		cell.protectionReason = "ProtectedSlots"
	elseif cell.rarity == "Event" and cfg.KeepAllEvents then
		cell.protected = true
		cell.protectionReason = "event"
	elseif cell.rarity == "Mythic" and cfg.KeepAllMythics then
		cell.protected = true
		cell.protectionReason = "mythic"
	elseif cell.gifted and (cfg.KeepAllGifted or BLUEPRINT_SET[cell.bee]) then
		cell.protected = true
		cell.protectionReason = "gifted"
	end
	cell.baseProtected = cell.protected
end

local function preferKept(a, b)
	if a.gifted ~= b.gifted then return a.gifted end
	if a.level ~= b.level then return a.level > b.level end
	if a.x ~= b.x then return a.x < b.x end
	return a.y < b.y
end

local function buildPlan(snap, cfg)
	local cells = {}
	local byKey, groups = {}, {}
	for index, raw in ipairs(snap.cells) do
		local cell = {}
		for key, value in pairs(raw) do cell[key] = value end
		cell.index = index
		cell.targetKept = false
		markBaseProtection(cell, cfg)
		cells[#cells + 1] = cell
		byKey[cell.key] = cell
		local group = groups[cell.bee]
		if not group then group = {}; groups[cell.bee] = group end
		group[#group + 1] = cell
	end

	local function sortedGroup(name)
		local group = groups[name]
		if not group then return nil end
		table.sort(group, preferKept)
		return group
	end
	local function lockNeeded(cell, reason)
		cell.targetKept = true
		cell.protected = true
		if not cell.protectionReason then cell.protectionReason = reason end
	end

	local function keepTop(name, quota)
		local group = sortedGroup(name)
		if not group then return end
		for i = 1, math.min(quota, #group) do lockNeeded(group[i], "needed:" .. name) end
	end

	keepTop("Music", 4)
	keepTop("Baby", 4)
	for _, utility in ipairs(CORE_UTILITIES) do keepTop(utility, 1) end

	local extraProtectedNonBubble = 0
	for _, cell in ipairs(cells) do
		if cell.baseProtected and not cell.targetKept and cell.bee ~= FILLER_BEE then
			extraProtectedNonBubble += 1
		end
	end
	local bubbleTarget = math.max(0, snap.unlockedSlots - 4 - 4 - #CORE_UTILITIES - extraProtectedNonBubble)
	local bubbleGroup = sortedGroup(FILLER_BEE)
	if bubbleGroup then
		for i = 1, math.min(bubbleTarget, #bubbleGroup) do lockNeeded(bubbleGroup[i], "needed:Bubble") end
	end

	local function countOf(name)
		local group = groups[name]
		return group and #group or 0
	end
	local musicCount, babyCount, bubbleCount = countOf("Music"), countOf("Baby"), countOf(FILLER_BEE)
	local missingUtilities, utilityPresent = {}, 0
	for _, utility in ipairs(CORE_UTILITIES) do
		if countOf(utility) > 0 then
			utilityPresent += 1
		else
			missingUtilities[#missingUtilities + 1] = utility
		end
	end
	local musicMissing = math.max(0, 4 - musicCount)
	local babyMissing = math.max(0, 4 - babyCount)
	local bubbleMissing = math.max(0, bubbleTarget - bubbleCount)
	local higherPriorityMissing = musicMissing > 0 or babyMissing > 0 or #missingUtilities > 0
	local goal = nil
	if musicMissing > 0 then
		goal = { bee = "Music", kind = "Music" }
	elseif babyMissing > 0 then
		goal = { bee = "Baby", kind = "Baby" }
	elseif #missingUtilities > 0 then
		goal = { bee = missingUtilities[1], kind = "Utility" }
	elseif bubbleMissing > 0 then
		goal = { bee = FILLER_BEE, kind = "Bubble" }
	end

	return {
		cells = cells,
		byKey = byKey,
		emptyCells = snap.emptyCells,
		occupiedCount = snap.occupiedCount,
		unlockedSlots = snap.unlockedSlots,
		unlockedKnown = snap.unlockedKnown,
		avgLevel = snap.avgLevel,
		ownHiveName = snap.ownHiveName,
		hiveSource = snap.hiveSource,
		rj = snap.rj,
		honey = snap.honey,
		music = { have = musicCount, need = 4, missing = musicMissing },
		baby = { have = babyCount, need = 4, missing = babyMissing },
		utility = { have = utilityPresent, need = #CORE_UTILITIES, missing = missingUtilities },
		bubble = { have = bubbleCount, shown = math.min(bubbleCount, bubbleTarget), target = bubbleTarget, missing = bubbleMissing },
		extraProtectedNonBubble = extraProtectedNonBubble,
		higherPriorityMissing = higherPriorityMissing,
		done = not higherPriorityMissing and bubbleMissing <= 0,
		goal = goal,
	}
end

-- Empty unlocked slots are rank 0 (no bee destroyed). Outside-blueprint Rare/Epic
-- is first to overwrite, then other outside-blueprint bees, then surplus core bees,
-- and extra Bubble only while a higher-priority bee is still missing.
local function selectCandidate(plan, cfg, attempts)
	attempts = attempts or {}
	for _, cell in ipairs(plan.emptyCells or {}) do
		if (attempts[cell.key] or 0) < cfg.MaxRJPerSlotAttempt then
			local candidate = {}
			for key, value in pairs(cell) do candidate[key] = value end
			candidate.rank = 0
			return candidate, nil, { exhausted = 0, fromEmpty = true }
		end
	end

	local best, bestRank, exhausted = nil, nil, 0
	for _, cell in ipairs(plan.cells) do
		if not cell.protected then
			local rank = nil
			if not BLUEPRINT_SET[cell.bee] then
				if cell.rarity == "Rare" or cell.rarity == "Epic" then rank = 1 else rank = 2 end
			elseif cell.bee == FILLER_BEE then
				if plan.higherPriorityMissing then rank = 4 end
			else
				rank = 3
			end
			if rank then
				local used = attempts[cell.key] or 0
				if used >= cfg.MaxRJPerSlotAttempt then
					exhausted += 1
				elseif not best or rank < bestRank
					or (rank == bestRank and (cell.level < best.level
						or (cell.level == best.level and (cell.x < best.x or (cell.x == best.x and cell.y < best.y))))) then
					best, bestRank = cell, rank
				end
			end
		end
	end

	if best then
		local candidate = {}
		for key, value in pairs(best) do candidate[key] = value end
		candidate.rank = bestRank
		return candidate, nil, { exhausted = exhausted }
	end
	if exhausted > 0 then
		return nil, string.format("all %d expendable slot(s) hit MaxRJPerSlotAttempt (%d)", exhausted, cfg.MaxRJPerSlotAttempt)
	end
	return nil, "no expendable unlocked slot"
end

-- Auto-jelly modes:
-- * Legendary targets (Music, Baby, Carpenter, Ninja): RollToLegendary + RollToMythic
--   stop only at Legendary/Mythic (+ Gifted if KeepAllGifted), then the next snapshot
--   keeps the result if it is needed. Wrong Legendaries are rerolled.
-- * Bubble/Rare/Epic targets: every filter is off so each call spends exactly one RJ;
--   the next snapshot keeps target, any missing blueprint bee, Mythic or worthy Gifted.
local function desiredSettingsFor(goalBee, cfg)
	if rarityOf(goalBee) == "Legendary" then
		return {
			RollToLegendary = true,
			RollToMythic = cfg.KeepAllMythics == true,
			RollToGifted = cfg.KeepAllGifted == true,
			RollToMutation = false,
		}
	end
	return {
		RollToLegendary = false,
		RollToMythic = false,
		RollToGifted = false,
		RollToMutation = false,
	}
end

local function checkGates(snap, cfg)
	if not snap then return false, "waiting for hive data", "NoHive" end
	if snap.avgLevel < cfg.MinHiveLevel then
		return false, string.format("paused: MinHiveLevel gate failed (avg %.2f < %s)", snap.avgLevel, tostring(cfg.MinHiveLevel)), "MinHiveLevel"
	end
	if snap.unlockedSlots < cfg.MinHiveSlots then
		local suffix = snap.unlockedKnown and "" or " (hive model not resolved; using occupied slots)"
		return false, string.format("paused: MinHiveSlots gate failed (%d < %d)%s", snap.unlockedSlots, cfg.MinHiveSlots, suffix), "MinHiveSlots"
	end
	return true
end
local function settingsMatch(settings, desired)
	if type(settings) ~= "table" then return false, "Settings table unavailable" end
	local mismatch = {}
	for _, key in ipairs(GameRefs.SettingsKeys) do
		if (settings[key] == true) ~= (desired[key] == true) then
			mismatch[#mismatch + 1] = key
		end
	end
	return #mismatch == 0, mismatch
end

-- PlayerSettingsEvent is fire-and-forget and does not refresh ClientStatCache.
-- Send mismatches, wait briefly, then Cache:Update("Settings") to read the real value.
local function alignSettings(desired)
	local stats = readStats()
	local settings = stats and stats.Settings
	local ok, mismatch = settingsMatch(settings, desired)
	if ok then
		state.settingsFailStreak = 0
		state.settingsNextAttempt = 0
		return true
	end
	if type(settings) ~= "table" then
		settings = refreshSettingsCache()
		ok, mismatch = settingsMatch(settings, desired)
		if ok then
			state.settingsFailStreak = 0
			state.settingsNextAttempt = 0
			return true
		end
		if type(settings) ~= "table" then return false, "auto-jelly settings unavailable" end
	end

	local now = os.clock()
	if now < state.settingsNextAttempt then
		local key = type(mismatch) == "table" and mismatch[1] or "Settings"
		return false, "aligning auto-jelly settings (" .. tostring(key) .. ")"
	end

	local sendErrors = {}
	for _, key in ipairs(GameRefs.SettingsKeys) do
		if (settings[key] == true) ~= (desired[key] == true) then
			local sent, err = pcall(function()
				Events.ClientCall(GameRefs.Remotes.Settings, key, desired[key] == true)
			end)
			if not sent then sendErrors[#sendErrors + 1] = key .. ": " .. tostring(err) end
		end
	end

	task.wait(0.15)
	local refreshed = refreshSettingsCache()
	ok, mismatch = settingsMatch(refreshed, desired)
	if ok then
		state.settingsFailStreak = 0
		state.settingsNextAttempt = 0
		return true
	end

	state.settingsFailStreak += 1
	local backoff = math.min(10, 0.6 + state.settingsFailStreak * 0.4)
	state.settingsNextAttempt = os.clock() + backoff
	if #sendErrors > 0 then
		return false, "auto-jelly setting send error: " .. sendErrors[1]
	end
	local key = type(mismatch) == "table" and mismatch[1] or "Settings"
	return false, string.format("auto-jelly setting did not apply yet (%s; retry %.1fs)", tostring(key), backoff)
end

local function honeyCostOf(cost)
	if type(cost) ~= "table" then return nil end
	local total, found = 0, false
	local function addPart(part)
		if type(part) == "table" and part.Category == "Honey" then
			local amount = tonumber(part.Amount)
			if amount and amount >= 0 then
				total += amount
				found = true
			end
		end
	end
	if cost.Category ~= nil then
		addPart(cost)
	else
		for _, part in ipairs(cost) do addPart(part) end
		if not found then
			for _, part in pairs(cost) do addPart(part) end
		end
	end
	if not found then return nil end
	return total
end

local function getPackageCost(package, stats)
	if not ItemPackages then return nil, "ItemPackages module missing" end
	local ok, cost = pcall(function() return ItemPackages.GetCost(package, stats or readStats()) end)
	if not ok then return nil, "GetCost error: " .. tostring(cost) end
	local total = honeyCostOf(cost)
	if total == nil then return nil, "cost is not Honey" end
	return total
end

local function packageCanPurchase(package, stats)
	if not ItemPackages then return false, "ItemPackages module missing" end
	local ok, result = pcall(function() return ItemPackages.CanPurchase(package, stats or readStats()) end)
	if not ok then return false, "CanPurchase error: " .. tostring(result) end
	if result == true then return true end
	return false, "CanPurchase returned " .. tostring(result)
end

local function statsRJ(stats)
	return stats and stats.Eggs and tonumber(stats.Eggs.RoyalJelly) or nil
end

-- Buy a Royal Jelly package while keeping the honey reserve and session cap intact.
local function tryBuyRoyalJelly(stats, currentRJ, desiredAmount, cfg)
	if cfg.AutoBuyRJ ~= true then return false, "AutoBuyRJ disabled" end
	local runLeft = cfg.MaxRJPerRun - state.rjSpent
	local want = math.floor(math.min(desiredAmount or 0, runLeft))
	if want < 1 then return false, "MaxRJPerRun cap reached" end

	local honey = getHoney()
	if honey == nil then honey = tonumber(stats and stats.Honey) or 0 end
	local reserve = cfg.MinHoneyReserve
	local reserveRoom = math.max(0, honey - reserve)
	local sessionLeft = math.max(0, cfg.MaxHoneySpentPerSession - state.honeySpent)
	local spendable = math.min(reserveRoom, sessionLeft)
	if spendable <= 0 then
		if reserveRoom <= 0 then
			return false, string.format("honey %s is at/below MinHoneyReserve %s", formatNumber(honey), formatNumber(reserve))
		end
		return false, string.format("MaxHoneySpentPerSession reached (%s)", formatNumber(cfg.MaxHoneySpentPerSession))
	end

	local package = {
		Category = GameRefs.Package.Category,
		Type = GameRefs.Package.Type,
		Amount = want,
	}
	local cost, costErr = getPackageCost(package, stats)
	if not cost then return false, "Royal Jelly cost unavailable: " .. tostring(costErr) end
	if cost > spendable then
		local affordable = cost > 0 and math.floor(want * spendable / cost) or want
		if affordable < 1 then
			local why = reserveRoom <= sessionLeft and "MinHoneyReserve" or "MaxHoneySpentPerSession"
			return false, string.format("cannot afford RJ (%d costs %s honey; spendable %s; %s)", want, formatNumber(cost), formatNumber(spendable), why)
		end
		want = math.min(want, affordable)
		package.Amount = want
		cost, costErr = getPackageCost(package, stats)
		if not cost then return false, "Royal Jelly cost unavailable: " .. tostring(costErr) end
		if cost > spendable then
			return false, string.format("cannot afford scaled RJ purchase (%d costs %s honey; spendable %s)", want, formatNumber(cost), formatNumber(spendable))
		end
	end

	local can, canErr = packageCanPurchase(package, stats)
	if not can then return false, tostring(canErr) end

	local beforeHoney = getHoney() or honey
	local beforeRJ = statsRJ(stats) or currentRJ or 0
	local sent, result = pcall(function()
		return Events.ClientCall(GameRefs.Remotes.Purchase, "Purchase", package)
	end)
	if not sent then return false, "purchase remote error: " .. tostring(result) end

	task.wait(0.25)
	local refreshed = refreshAllStats()
	local afterHoney = getHoney() or beforeHoney
	local afterRJ = statsRJ(refreshed)
	local honeyDelta = math.max(0, beforeHoney - afterHoney)
	local rjGain = afterRJ and (afterRJ - beforeRJ) or 0
	if rjGain > 0 then
		state.honeySpent += honeyDelta
		state.totalBought += rjGain
		state.purchases += 1
		return true, string.format(
			"bought %d RJ for %s honey (session honey spent %s)",
			rjGain, formatNumber(honeyDelta), formatNumber(state.honeySpent)
		)
	end
	if result == true then
		return false, "purchase returned true but Royal Jelly increase was not confirmed by Cache:Update"
	end
	return false, "purchase rejected (" .. tostring(result) .. ")"
end

refreshProgressText = function()
	local p = state.progress
	if not p then return end
	p.rjSpent = state.rjSpent
	p.honeySpent = state.honeySpent
	p.currentStatus = state.status
	p.formatted = string.format(
		"Music: %d/%d | Baby: %d/%d | Utility: %d/%d | Bubble: %d/%d | RJ Spent: %d/%d | Honey Spent: %s | Current Status: %s",
		p.music, p.musicNeed, p.baby, p.babyNeed, p.utility, p.utilityNeed,
		p.bubble, p.bubbleTarget, state.rjSpent, p.maxRJPerRun or 0,
		formatNumber(state.honeySpent), tostring(state.status)
	)
end

local function updateProgress(plan, cfg, snap)
	local p = state.progress or {}
	p.music = math.min(plan.music.have, plan.music.need)
	p.musicNeed = plan.music.need
	p.baby = math.min(plan.baby.have, plan.baby.need)
	p.babyNeed = plan.baby.need
	p.utility = plan.utility.have
	p.utilityNeed = plan.utility.need
	p.bubble = plan.bubble.shown
	p.bubbleTarget = plan.bubble.target
	p.bubbleHave = plan.bubble.have
	p.maxRJPerRun = cfg.MaxRJPerRun
	p.rjOnHand = tonumber(snap.rj) or 0
	p.avgLevel = snap.avgLevel
	p.unlockedSlots = snap.unlockedSlots
	p.unlockedKnown = snap.unlockedKnown
	p.honey = snap.honey
	state.progress = p
	refreshProgressText()
	return p
end

local function rollCell(cell, beforeRJ, cfg)
	if not Events then return false, "Events module missing", "error" end
	local ok, amountLeft, success, newHoneycomb, discoveredBees, eggUses = pcall(function()
		return Events.ClientCall(
			GameRefs.Remotes.Roll,
			cell.x, cell.y, "RoyalJelly", 1, false
		)
	end)
	if not ok then return false, "roll remote error: " .. tostring(amountLeft), "error" end
	if not success then return false, "roll rejected (success=" .. tostring(success) .. ")", "rejected" end

	local cacheOk, cacheErr = pcall(function()
		if type(amountLeft) == "number" then
			Cache:Set(GameRefs.CachePaths.RoyalJelly, amountLeft)
		end
		if newHoneycomb ~= nil then Cache:Set(GameRefs.CachePaths.Honeycomb, newHoneycomb) end
		if discoveredBees ~= nil then Cache:Set(GameRefs.CachePaths.DiscoveredBees, discoveredBees) end
		if eggUses ~= nil then Cache:Set(GameRefs.CachePaths.EggUses, eggUses) end
	end)
	if not cacheOk then
		refreshAllStats()
		pushLog("cache update warning after roll: " .. tostring(cacheErr))
	end

	local spent = 1
	if type(amountLeft) == "number" then
		spent = math.max(0, beforeRJ - amountLeft)
		if spent == 0 then spent = 1 end
	end
	state.rjSpent += spent
	state.slotAttempts[cell.key] = (state.slotAttempts[cell.key] or 0) + spent

	local outcome = "?"
	local maybe = type(newHoneycomb) == "table"
		and newHoneycomb["x" .. cell.x]
		and newHoneycomb["x" .. cell.x]["y" .. cell.y]
	if type(maybe) == "table" and type(maybe.Type) == "string" then
		outcome = string.gsub(maybe.Type, "Bee$", "")
		if traitsGifted(maybe.Traits) then outcome ..= " [Gifted]" end
		local lvl = tonumber(maybe.Lvl or maybe.Level)
		if lvl then outcome ..= " L" .. tostring(lvl) end
	end
	local slotUsed = state.slotAttempts[cell.key] or 0
	return true, string.format(
		"%s (-%d RJ; slot %d/%d; run %d/%d)",
		outcome, spent, slotUsed, cfg.MaxRJPerSlotAttempt, state.rjSpent, cfg.MaxRJPerRun
	)
end

local function ensureNearHive(hivePos)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not hivePos then return false end
	local function distance()
		local ok, d = pcall(function() return (root.Position - hivePos).Magnitude end)
		return (ok and type(d) == "number") and d or math.huge
	end
	if distance() > 9 then
		-- shortcut: direct client CFrame snap, server distance check may reject on strict anti-cheat builds
		pcall(function()
			root.CFrame = CFrame.new(hivePos + Vector3.new(0, 3, 0))
			root.AssemblyLinearVelocity = Vector3.zero
		end)
		task.wait(0.35)
	end
	return distance() <= 12
end

local function tick()
	if not state.running or state.token == nil then return end
	local cfg = state.cfg
	if type(cfg) ~= "table" then return end
	if not cfg.Enabled then
		setStatus("paused: Enabled=false in config", false)
		return
	end
	if not Events or not Cache then
		state.running = false
		state.token = nil
		setStatus("stopped: Events or ClientStatCache module missing", true)
		return
	end

	local now = os.clock()
	if now < state.backoffUntil then
		setStatus(string.format("backoff %.1fs: %s", state.backoffUntil - now, tostring(state.lastBackoffReason or "retrying")), false)
		return
	end

	local stats = readStats()
	if not stats then
		setStatus("waiting for ClientStatCache", false)
		return
	end
	local snap = buildSnapshot(stats, cfg)
	if not snap then
		setStatus("waiting for hive data (Honeycomb missing)", false)
		return
	end
	local plan = buildPlan(snap, cfg)
	updateProgress(plan, cfg, snap)

	local gateOk, gateReason = checkGates(snap, cfg)
	if not gateOk then
		local logNow = state.lastGateReason ~= gateReason
		state.lastGateReason = gateReason
		setStatus(gateReason, logNow)
		return
	end
	state.lastGateReason = nil

	if plan.done then
		setStatus("complete: blueprint filled", not state.lastDoneLogged)
		state.lastDoneLogged = true
		return
	end
	state.lastDoneLogged = false

	local goal = plan.goal
	if not goal then
		setStatus("blocked: no next target", false)
		return
	end
	local candidate, candidateErr = selectCandidate(plan, cfg, state.slotAttempts)
	if not candidate then
		local text = "blocked: " .. tostring(candidateErr) .. " for " .. goal.bee
		setStatus(text, state.status ~= text)
		return
	end

	local rj = tonumber(snap.rj) or 0
	local runLeft = cfg.MaxRJPerRun - state.rjSpent
	if runLeft <= 0 then
		local text = string.format("paused: MaxRJPerRun reached (%d/%d)", state.rjSpent, cfg.MaxRJPerRun)
		setStatus(text, state.lastLoggedStatus ~= text)
		return
	end
	if state.rjSpent + 1 > cfg.MaxRJPerRun then
		local text = string.format("paused: MaxRJPerRun reached (%d/%d)", state.rjSpent, cfg.MaxRJPerRun)
		setStatus(text, state.lastLoggedStatus ~= text)
		return
	end

	local buyNote = nil
	if cfg.AutoBuyRJ then
		local want = math.min(cfg.RJBuyBatchSize - rj, runLeft)
		if want > 0 then
			local bought, buyMsg = tryBuyRoyalJelly(stats, rj, want, cfg)
			if bought then
				setStatus("purchased: " .. buyMsg, true)
				refreshProgressText()
				return
			end
			buyNote = buyMsg
			if rj <= 0 then
				local text = "waiting for Royal Jelly: " .. tostring(buyMsg)
				setStatus(text, state.status ~= text)
				return
			end
		end
	elseif rj <= 0 then
		setStatus("waiting for Royal Jelly: AutoBuyRJ disabled", false)
		return
	end
	if rj <= 0 then
		setStatus("waiting for Royal Jelly: none on hand", false)
		return
	end

	if snap.hivePos and not ensureNearHive(snap.hivePos) then
		local text = "waiting: character cannot reach own hive roll range"
		setStatus(text, state.status ~= text)
		return
	end

	local desired = desiredSettingsFor(goal.bee, cfg)
	local ready, alignMsg = alignSettings(desired)
	if not ready then
		alignMsg = tostring(alignMsg or "aligning auto-jelly settings")
		local logNow = string.find(alignMsg, "did not apply", 1, true) ~= nil
			or string.find(alignMsg, "send error", 1, true) ~= nil
			or string.find(alignMsg, "unavailable", 1, true) ~= nil
		setStatus(alignMsg, logNow)
		return
	end

	local beforeRJ = statsRJ(stats) or rj
	local ok, rollMsg, failKind = rollCell(candidate, beforeRJ, cfg)
	if ok then
		state.failStreak = 0
		state.backoffUntil = 0
		state.lastBackoffReason = nil
		local text = string.format(
			"rolled (%d,%d)%s for %s: %s%s",
			candidate.x, candidate.y, candidate.empty and " [empty]" or "", goal.bee, rollMsg,
			buyNote and (" | buy: " .. tostring(buyNote)) or ""
		)
		setStatus(text, true)
	else
		state.failStreak += 1
		local delay = math.min(30, 2 ^ math.min(state.failStreak - 1, 5))
		state.backoffUntil = os.clock() + delay
		state.lastBackoffReason = rollMsg
		local text = string.format("backoff %ds after %s: %s", delay, tostring(failKind or "roll"), tostring(rollMsg))
		setStatus(text, true)
	end
	refreshProgressText()
end

local function configForRead(override)
	if override ~= nil then return normalizeConfig(override) end
	if state.cfg and override == nil then return state.cfg end
	local target = resolveConfigTarget()
	ensureDefaultsOnTarget(target)
	return normalizeConfig(target)
end

local MidgameHive = {
	Defaults = DEFAULTS,
	GameRefs = GameRefs,
}

function MidgameHive.Snapshot()
	local cfg = configForRead(nil)
	local stats = readStats()
	if not stats then return nil end
	return buildSnapshot(stats, cfg)
end

function MidgameHive.Inspect(a, b)
	-- Support both MidgameHive.Inspect(cfg) and MidgameHive:Inspect(cfg).
	local overrideConfig = a
	if a == MidgameHive then overrideConfig = b end
	local cfg = configForRead(overrideConfig)
	local stats = readStats()
	if not stats then
		return { ok = false, status = "ClientStatCache unavailable", configSource = state.configSource }
	end
	local snap = buildSnapshot(stats, cfg)
	if not snap then
		return { ok = false, status = "Honeycomb unavailable in ClientStatCache", configSource = state.configSource }
	end
	local plan = buildPlan(snap, cfg)
	local gateOk, gateReason, gateKey = checkGates(snap, cfg)
	local candidate, candidateErr, candidateInfo = selectCandidate(plan, cfg, state.slotAttempts)
	local desired = plan.goal and desiredSettingsFor(plan.goal.bee, cfg) or nil

	local cellCounts = { protected = 0, expendable = 0, emptyUnlocked = #plan.emptyCells }
	local protectedByReason = {}
	for _, cell in ipairs(plan.cells) do
		if cell.protected then
			cellCounts.protected += 1
			local reason = cell.protectionReason or "protected"
			protectedByReason[reason] = (protectedByReason[reason] or 0) + 1
		else
			cellCounts.expendable += 1
		end
	end

	local candidateSummary = nil
	if candidate then
		candidateSummary = {
			x = candidate.x,
			y = candidate.y,
			key = candidate.key,
			index = candidate.index,
			bee = candidate.bee,
			beeId = candidate.beeId,
			rarity = candidate.rarity,
			gifted = candidate.gifted,
			mutation = candidate.mutation,
			level = candidate.level,
			empty = candidate.empty == true,
			rank = candidate.rank,
		}
	end

	return {
		ok = true,
		configSource = state.configSource,
		enabled = cfg.Enabled,
		config = {
			MinHiveLevel = cfg.MinHiveLevel,
			MinHiveSlots = cfg.MinHiveSlots,
			AutoBuyRJ = cfg.AutoBuyRJ,
			MinHoneyReserve = cfg.MinHoneyReserve,
			RJBuyBatchSize = cfg.RJBuyBatchSize,
			MaxRJPerRun = cfg.MaxRJPerRun,
			MaxRJPerSlotAttempt = cfg.MaxRJPerSlotAttempt,
			KeepAllGifted = cfg.KeepAllGifted,
			KeepAllMythics = cfg.KeepAllMythics,
			KeepAllEvents = cfg.KeepAllEvents,
			MaxHoneySpentPerSession = cfg.MaxHoneySpentPerSession == math.huge and "unlimited" or cfg.MaxHoneySpentPerSession,
			RollDelay = cfg.RollDelay,
		},
		snapshot = {
			occupied = snap.occupiedCount,
			unlockedSlots = snap.unlockedSlots,
			unlockedKnown = snap.unlockedKnown,
			avgLevel = snap.avgLevel,
			ownHive = snap.ownHiveName,
			hiveSource = snap.hiveSource,
			rjOnHand = snap.rj,
			honey = snap.honey,
			emptyUnlocked = #snap.emptyCells,
		},
		plan = {
			music = plan.music,
			baby = plan.baby,
			utility = plan.utility,
			bubble = plan.bubble,
			extraProtectedNonBubble = plan.extraProtectedNonBubble,
			higherPriorityMissing = plan.higherPriorityMissing,
			done = plan.done,
			goal = plan.goal,
		},
		cells = cellCounts,
		protectedByReason = protectedByReason,
		gate = { ok = gateOk, reason = gateReason, key = gateKey },
		desiredSettings = desired,
		candidate = candidateSummary,
		candidateError = candidateErr,
		activeCellCaps = candidateInfo,
		running = state.running,
	}
end

function MidgameHive.GetProgress()
	if state.progress then
		local out = {}
		for key, value in pairs(state.progress) do out[key] = value end
		out.currentStatus = state.status
		out.rjSpent = state.rjSpent
		out.honeySpent = state.honeySpent
		return out
	end
	local text = string.format(
		"Music: 0/4 | Baby: 0/4 | Utility: 0/%d | Bubble: 0/0 | RJ Spent: %d/0 | Honey Spent: %s | Current Status: %s",
		#CORE_UTILITIES, state.rjSpent, formatNumber(state.honeySpent), tostring(state.status)
	)
	return {
		music = 0, musicNeed = 4,
		baby = 0, babyNeed = 4,
		utility = 0, utilityNeed = #CORE_UTILITIES,
		bubble = 0, bubbleTarget = 0,
		rjSpent = state.rjSpent,
		honeySpent = state.honeySpent,
		currentStatus = state.status,
		formatted = text,
	}
end

function MidgameHive.GetLogs()
	local out = {}
	for i, line in ipairs(state.logs) do out[i] = line end
	return out
end

function MidgameHive.IsRunning()
	return state.running == true
end

function MidgameHive.Stop(a, b)
	local reason = a
	if a == MidgameHive then reason = b end
	local wasRunning = state.running
	state.running = false
	state.token = nil
	local text = "stopped: " .. tostring(reason or "requested")
	if wasRunning or state.status ~= text then setStatus(text, wasRunning) end
	refreshProgressText()
end

env[CLEANUP_KEY] = function()
	pcall(function() MidgameHive:Stop("replaced by newer execution") end)
end

function MidgameHive.Start(a, b)
	-- Support both MidgameHive.Start(cfg) and MidgameHive:Start(cfg).
	local overrideConfig = a
	if a == MidgameHive then overrideConfig = b end
	local cfg, target, source
	if overrideConfig ~= nil then
		cfg = normalizeConfig(overrideConfig)
		target, source = nil, "override"
	else
		target, source = resolveConfigTarget()
		ensureDefaultsOnTarget(target)
		cfg = normalizeConfig(target)
	end

	-- Stop any previous loop before replacing its token and counters.
	state.running = false
	state.token = nil
	state.cfg = cfg
	state.configTarget = target
	state.configSource = source
	state.startedAt = os.clock()
	state.rjSpent = 0
	state.honeySpent = 0
	state.totalBought = 0
	state.purchases = 0
	state.slotAttempts = {}
	state.failStreak = 0
	state.backoffUntil = 0
	state.lastBackoffReason = nil
	state.settingsNextAttempt = 0
	state.settingsFailStreak = 0
	state.lastGateReason = nil
	state.lastDoneLogged = false
	state.lastLoggedStatus = nil
	state.progress = nil
	state.logs = {}

	if not Events or not Cache then
		setStatus("cannot start: Events or ClientStatCache module missing", true)
		return false
	end
	if not cfg.Enabled then
		setStatus("paused: Enabled=false in config", true)
		return false
	end

	refreshAllStats()
	pushLog("started (config: " .. tostring(source) .. ")")
	state.status = "starting"
	local token = {}
	local loopConfig = cfg
	state.token = token
	state.running = true
	state.lastLoggedStatus = state.status

	task.spawn(function()
		while state.running and state.token == token do
			local ok, err = pcall(tick)
			if ok then
				local delay = loopConfig.RollDelay or 0.35
				task.wait(delay)
			else
				if not state.running or state.token ~= token then break end
				state.failStreak += 1
				local delay = math.min(30, 2 ^ math.min(state.failStreak - 1, 5))
				state.backoffUntil = os.clock() + delay
				state.lastBackoffReason = "error: " .. tostring(err)
				setStatus(string.format("backoff %ds after error: %s", delay, tostring(err)), true)
				task.wait(delay)
			end
		end
	end)
	return true
end

env.MidgameHive = MidgameHive
env.AutoMidgameHive = MidgameHive

if env.AUTO_MIDGAME_NO_AUTORUN ~= true then
	local ok, err = pcall(MidgameHive.Start)
	if not ok then
		warn("[AutoMidgameHive] start failed: " .. tostring(err))
	end
end

return MidgameHive
