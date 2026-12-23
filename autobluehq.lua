local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local USERNAME = LocalPlayer.Name

local DONE_DIR = "autobluehq"
local TOKEN_KEY = "__autobluehq_token"
local POLL_WAIT = 0.1

local function getGlobalEnv()
	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and type(env) == "table" then return env end
	end
	return _G
end
local env = getGlobalEnv()

local token = {}
env[TOKEN_KEY] = token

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

local BLUE_BEES = {
	Digital = true, Windy = true, Bear = true, Tabby = true, Vicious = true, Cobalt = true, Basic = true,
	Cool = true, Fuzzy = true, Music = true, Rage = true, Commander = true, Frosty = true, Bubble = true,
	Tadpole = true, Looker = true, Ninja = true, Bomber = true, Buoyant = true, Bucko = true, Bumble = true,
	Shocked = true, Gummy = true, Puppy = true,
}
local EVENT_BEES = {
	Bear = true, Windy = true, Digital = true, Gummy = true, Puppy = true, Photon = true, Tabby = true,
	Vicious = true, Cobalt = true, Crimson = true, Festive = true,
}
local MYTHIC_BEES = { Buoyant = true, Fuzzy = true, Precise = true, Spicy = true, Tadpole = true, Vector = true }
local LEGENDARY_BEES = { Baby = true, Carpenter = true, Demon = true, Diamond = true, Lion = true, Music = true, Ninja = true, Shy = true }
local RARITY_BY_BEE = {}
for name in pairs(MYTHIC_BEES) do RARITY_BY_BEE[name] = "Mythic" end
for name in pairs(LEGENDARY_BEES) do RARITY_BY_BEE[name] = "Legendary" end
for name in pairs(EVENT_BEES) do RARITY_BY_BEE[name] = "Event" end

local function rarityOf(bee)
	local cached = RARITY_BY_BEE[bee]
	if cached then return cached end
	if BeeTypes then
		local ok, def = pcall(function() return BeeTypes:Get(bee) end)
		if ok and type(def) == "table" and type(def.Rarity) == "string" then
			RARITY_BY_BEE[bee] = def.Rarity
			return def.Rarity
		end
	end
	return nil
end

local SETTING_KEYS = { "RollToLegendary", "RollToMythic", "RollToMutation", "RollToGifted" }

local lastPrintedStatus = nil
local function status(text)
	text = tostring(text)
	if text == lastPrintedStatus then return end
	lastPrintedStatus = text
	print("[autobluehq] " .. text)
end

local function readStats()
	if not Cache then return nil end
	local ok, stats = pcall(function() return Cache:Get() end)
	if ok and type(stats) == "table" then return stats end
	return nil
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

local function cellsFromCache(stats)
	local hive = stats and stats.Honeycomb
	if type(hive) ~= "table" then return nil end
	local cells = {}
	for x = 1, 5 do
		local column = hive["x" .. x]
		if type(column) ~= "table" then column = hive[x] end
		if type(column) == "table" then
			for y = 1, 10 do
				local data = column["y" .. y] or column[y]
				if type(data) == "table" and type(data.Type) == "string" and data.Type ~= "" then
					cells[#cells + 1] = {
						x = x,
						y = y,
						key = x .. "," .. y,
						bee = string.gsub(data.Type, "Bee$", ""),
						gifted = traitsGifted(data.Traits),
						locked = data.Locked == true or data.Lock == true or data.IsLocked == true,
					}
				end
			end
		end
	end
	return cells
end

local function cellsFromUi()
	local ok, cells = pcall(function()
		local out = {}
		local honeycomb = LocalPlayer.Honeycomb.Value
		local container = honeycomb and honeycomb:FindFirstChild("Cells")
		if not container then return out end
		for _, cell in ipairs(container:GetChildren()) do
			local sx, sy = cell.Name:match("^C(%d+),(%d+)$")
			if sx then
				local cellType = cell:FindFirstChild("CellType")
				local bee = cellType and tostring(cellType.Value) or nil
				if bee then bee = string.gsub(bee, "Bee$", "") end
				local lockedInst = cell:FindFirstChild("Locked")
				out[#out + 1] = {
					x = tonumber(sx),
					y = tonumber(sy),
					key = sx .. "," .. sy,
					bee = bee,
					gifted = cell:FindFirstChild("GiftedCell") ~= nil,
					locked = lockedInst ~= nil and lockedInst.Value == true,
				}
			end
		end
		return out
	end)
	if ok and type(cells) == "table" then return cells end
	return nil
end

local function getCells(stats)
	local cells = stats and cellsFromCache(stats)
	if not cells or #cells == 0 then cells = cellsFromUi() end
	return cells
end

local function analyze(cells)
	local blueTypes = {}
	for _, cell in ipairs(cells) do
		local bee = cell.bee
		if bee and BLUE_BEES[bee] then blueTypes[bee] = true end
	end
	local blueCount = 0
	for _ in pairs(blueTypes) do blueCount += 1 end
	return blueCount
end

local function eligibleForBlueHq(cell)
	if cell.locked then return false end
	local bee = cell.bee
	if not bee or bee == "" then return false end
	if cell.gifted then return false end
	if BLUE_BEES[bee] then return false end
	local rarity = rarityOf(bee)
	if rarity == "Event" or rarity == "Mythic" or rarity == nil then return false end
	-- Rare/Epic/Common go first; non-blue Legendaries are eligible fallback cells.
	return true
end

local function pickCell(cells, slotCooldowns, now)
	local legendaryFallback = nil
	local anyOnCooldown = false
	for _, cell in ipairs(cells) do
		if eligibleForBlueHq(cell) then
			local cooldownUntil = slotCooldowns[cell.key]
			if cooldownUntil and now < cooldownUntil then
				anyOnCooldown = true
			elseif rarityOf(cell.bee) == "Legendary" then
				legendaryFallback = legendaryFallback or cell
			else
				return cell
			end
		end
	end
	return legendaryFallback, anyOnCooldown
end

local function blueGateOpen()
	local ok, open = pcall(function()
		local gates = Workspace:FindFirstChild("Gates")
		local gate = gates and gates:FindFirstChild("Blue HQ Gate")
		local door = gate and gate:FindFirstChild("Door")
		if door then return door.CanCollide == false end
		return false
	end)
	return ok and open == true
end

local SettingsAlign = { startedAt = 0, lastSentAt = 0, gaveUp = false, RETRY_INTERVAL = 2, MAX_WAIT = 5 }

local function allJellyFiltersOff(settings)
	if type(settings) ~= "table" then return false end
	for _, key in ipairs(SETTING_KEYS) do
		if settings[key] == true then return false end
	end
	return true
end

local function resetSettingsAlign()
	SettingsAlign.startedAt = 0
	SettingsAlign.lastSentAt = 0
	SettingsAlign.gaveUp = false
end

local function ensureJellyFiltersOff(stats)
	local settings = stats and stats.Settings
	if type(settings) == "table" and allJellyFiltersOff(settings) then
		resetSettingsAlign()
		return true
	end

	local now = os.clock()
	if SettingsAlign.startedAt == 0 then SettingsAlign.startedAt = now end
	if now - SettingsAlign.startedAt > SettingsAlign.MAX_WAIT then
		SettingsAlign.gaveUp = true
	end
	-- Match loisehub: after MAX_WAIT without cache confirmation, proceed anyway
	-- instead of blocking the whole script forever on stale settings.
	if SettingsAlign.gaveUp then return true end
	if SettingsAlign.lastSentAt > 0 and (now - SettingsAlign.lastSentAt) < SettingsAlign.RETRY_INTERVAL then
		return false
	end
	SettingsAlign.lastSentAt = now

	for _, key in ipairs(SETTING_KEYS) do
		if type(settings) ~= "table" or settings[key] == true then
			pcall(function()
				Events.ClientCall("PlayerSettingsEvent", key, false)
			end)
		end
	end

	task.wait(0.15)
	local okUpdate, refreshed = pcall(function()
		return Cache:Update("Settings")
	end)
	if not okUpdate or type(refreshed) ~= "table" then
		pcall(function() Cache:Update() end)
		local latest = readStats()
		refreshed = latest and latest.Settings
	end
	if allJellyFiltersOff(refreshed) then
		resetSettingsAlign()
		status("auto-jelly filters are off")
		return true
	end
	return false
end

-- Same call/cache pattern as loisehub's placeJelly. No proximity check or teleport.
local function placeJelly(cell)
	if not Events then return false, "Events module missing", false end
	local pcall_ok, amountLeft, success, newHoneycomb, discoveredBees, eggUses = pcall(function()
		return Events.ClientCall("ConstructHiveCellFromEgg", cell.x, cell.y, "RoyalJelly", 1, false)
	end)
	if not pcall_ok then return false, "remote error: " .. tostring(amountLeft), false end
	if not success then return false, "remote rejected (success=" .. tostring(success) .. ")", false end

	local dataComplete = true
	local cacheOk = pcall(function()
		if type(amountLeft) == "number" then Cache:Set({ "Eggs", "RoyalJelly" }, amountLeft) else dataComplete = false end
		if newHoneycomb then Cache:Set("Honeycomb", newHoneycomb) else dataComplete = false end
		if discoveredBees then Cache:Set("DiscoveredBees", discoveredBees) end
		if eggUses then Cache:Set({ "Totals", "EggUses" }, eggUses) end
	end)
	if not cacheOk then dataComplete = false end
	return true, "RoyalJelly", dataComplete
end

local function hasRoyalJelly(stats)
	local amount = stats and stats.Eggs and tonumber(stats.Eggs.RoyalJelly)
	return amount ~= nil and amount > 0
end

local function ensureDoneDir()
	if type(isfolder) == "function" then
		local ok, exists = pcall(isfolder, DONE_DIR)
		if ok and exists then return true end
	end
	if type(makefolder) == "function" then
		local ok = pcall(makefolder, DONE_DIR)
		if ok then return true end
		if type(isfolder) == "function" then
			local ok2, exists = pcall(isfolder, DONE_DIR)
			return ok2 and exists == true
		end
	end
	return false
end

local function hasDoneFileFor(username)
	if type(listfiles) ~= "function" or type(isfolder) ~= "function" then return false end
	local okFolder, exists = pcall(isfolder, DONE_DIR)
	if not okFolder or not exists then return false end
	local okList, files = pcall(listfiles, DONE_DIR)
	if not okList or type(files) ~= "table" then return false end
	local wanted = string.lower(username) .. ".txt"
	for _, path in ipairs(files) do
		local name = tostring(path):match("([^\\/]+)$") or tostring(path)
		if string.lower(name) == wanted then
			return true
		end
	end
	return false
end

local function writeDoneFile(username)
	if type(writefile) ~= "function" then return false end
	ensureDoneDir()
	local ok = pcall(writefile, DONE_DIR .. "/" .. username .. ".txt", "done")
	if ok then return true end
	-- Some executors expect backslash folder paths.
	ok = pcall(writefile, DONE_DIR .. "\\" .. username .. ".txt", "done")
	return ok
end

local function cellBeeAt(stats, x, y)
	local hive = stats and stats.Honeycomb
	local column = hive and (hive["x" .. x] or hive[x])
	local data = column and (column["y" .. y] or column[y])
	if type(data) == "table" and type(data.Type) == "string" then
		local bee = string.gsub(data.Type, "Bee$", "")
		if traitsGifted(data.Traits) then bee ..= "[Gifted]" end
		return bee
	end
	return "?"
end

local state = {
	lastAttemptAt = 0,
	lastConfirmedAt = 0,
	lastFireAt = 0,
	pendingSlot = nil,
	pendingStartedAt = 0,
	failStreak = 0,
	pauseUntil = 0,
	slotCooldowns = {},
	SCAN_INTERVAL = 0.28,
	PENDING_INITIAL_WAIT = 0.5,
	PENDING_MAX_WAIT = 3.0,
	FAIL_THRESHOLD = 3,
	FAIL_PAUSE = 30,
	SLOT_COOLDOWN = 60,
}

local lastRJRefresh = 0

local function tick()
	if env[TOKEN_KEY] ~= token then return "stop" end
	if hasDoneFileFor(USERNAME) then
		print("[autobluehq] done file already exists for " .. USERNAME .. "; remove it to rerun")
		return "stop"
	end
	if not Events or not Cache then
		status("Events or ClientStatCache module missing")
		return
	end

	local now = os.clock()
	if now < state.pauseUntil then
		status(string.format("paused (%.0fs) after repeated failures", state.pauseUntil - now))
		return
	end

	local stats = readStats()
	if not stats then
		status("waiting for ClientStatCache")
		return
	end
	local cells = getCells(stats)
	if not cells then
		status("waiting for hive data")
		return
	end

	local blueCount = analyze(cells)
	if blueCount >= 4 or blueGateOpen() then
		local reason = blueGateOpen() and "Blue HQ gate is open" or (tostring(blueCount) .. "/4 distinct blue bee types")
		status("done: " .. reason)
		if writeDoneFile(USERNAME) or hasDoneFileFor(USERNAME) then return "stop" end
		return
	end

	-- After a roll with incomplete return data, verify the cell actually changed.
	if state.pendingSlot then
		local elapsed = now - state.pendingStartedAt
		if elapsed < state.PENDING_INITIAL_WAIT then
			status("verifying replacement")
			return
		end
		local key = state.pendingSlot.x .. "," .. state.pendingSlot.y
		local newBee = cellBeeAt(stats, state.pendingSlot.x, state.pendingSlot.y)
		local changed = newBee ~= "?" and newBee ~= state.pendingSlot.bee
		if changed then
			state.failStreak = 0
			state.pendingSlot = nil
			state.lastConfirmedAt = now
			status("replacement confirmed: " .. tostring(newBee))
		elseif elapsed >= state.PENDING_MAX_WAIT then
			state.failStreak += 1
			state.slotCooldowns[key] = now + state.SLOT_COOLDOWN
			state.pendingSlot = nil
			if state.failStreak >= state.FAIL_THRESHOLD then
				state.pauseUntil = now + state.FAIL_PAUSE
				state.failStreak = 0
				status("paused: no hive change detected")
			else
				status("timeout; slot cooled down")
			end
		end
		return
	end

	if now - state.lastAttemptAt < state.SCAN_INTERVAL then return end
	state.lastAttemptAt = now

	if not hasRoyalJelly(stats) then
		status("waiting for Royal Jelly")
		if now - lastRJRefresh >= 5 then
			lastRJRefresh = now
			pcall(function() Cache:Update() end)
		end
		return
	end

	if not ensureJellyFiltersOff(stats) then
		status("aligning auto-jelly filters off")
		return
	end

	local cell, anyOnCooldown = pickCell(cells, state.slotCooldowns, now)
	if not cell then
		if anyOnCooldown then
			status("waiting: eligible slots on cooldown")
		else
			status("no eligible non-blue slots remain")
		end
		return
	end

	status(string.format("rolling (%d,%d) %s", cell.x, cell.y, cell.bee))
	local ok, msg, dataComplete = placeJelly(cell)
	state.lastFireAt = now
	if not ok then
		state.failStreak += 1
		state.slotCooldowns[cell.key] = now + state.SLOT_COOLDOWN
		status(string.format("roll failed at (%d,%d) %s: %s", cell.x, cell.y, cell.bee, tostring(msg)))
		if state.failStreak >= state.FAIL_THRESHOLD then
			state.pauseUntil = now + state.FAIL_PAUSE
			state.failStreak = 0
			status("paused 30s after repeated roll failures")
		end
		return
	end

	local afterStats = readStats() or stats
	local afterCells = getCells(afterStats) or cells
	local blueAfter = analyze(afterCells)
	local rjLeft = afterStats.Eggs and afterStats.Eggs.RoyalJelly
	print(string.format(
		"[autobluehq] rolled (%d,%d): %s -> %s | blue %d/4 | RJ left %s",
		cell.x, cell.y, cell.bee, cellBeeAt(afterStats, cell.x, cell.y), blueAfter, tostring(rjLeft)
	))

	if dataComplete then
		state.failStreak = 0
		state.lastConfirmedAt = now
		status("replacement confirmed, continuing")
	else
		state.pendingSlot = { x = cell.x, y = cell.y, bee = cell.bee }
		state.pendingStartedAt = now
		status("waiting for server")
	end
end

ensureDoneDir()
print("[autobluehq] started for " .. USERNAME)
pcall(function() Cache:Update() end)

while true do
	if env[TOKEN_KEY] ~= token then break end
	local ok, result = pcall(tick)
	if ok then
		if result == "stop" then break end
	else
		local now = os.clock()
		state.failStreak += 1
		state.pauseUntil = now + 10
		status("error: " .. tostring(result))
	end
	task.wait(POLL_WAIT)
end

if env[TOKEN_KEY] == token then
	env[TOKEN_KEY] = nil
end
