local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local USERNAME = LocalPlayer.Name

local DONE_DIR = "autobluehq"
local TOKEN_KEY = "__autobluehq_token"
local POLL_WAIT = 0.4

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
						bee = data.Type,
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
				local lockedInst = cell:FindFirstChild("CellLocked")
				out[#out + 1] = {
					x = tonumber(sx),
					y = tonumber(sy),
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
	local typeCounts = {}
	local blueTypes = {}
	for _, cell in ipairs(cells) do
		local bee = cell.bee
		if bee and bee ~= "" then
			typeCounts[bee] = (typeCounts[bee] or 0) + 1
			if BLUE_BEES[bee] then blueTypes[bee] = true end
		end
	end
	local blueCount = 0
	for _ in pairs(blueTypes) do blueCount += 1 end
	return typeCounts, blueCount
end

local function eligibleForBlueHq(cell, typeCounts)
	if cell.locked then return false end
	local bee = cell.bee
	if not bee or bee == "" then return false end
	if cell.gifted then return false end
	if BLUE_BEES[bee] then return false end
	local rarity = rarityOf(bee)
	if rarity == "Event" or rarity == "Mythic" or rarity == nil then return false end
	if rarity == "Legendary" and (typeCounts[bee] or 0) > 1 then return false end
	return true
end

local function pickCell(cells, typeCounts)
	for _, cell in ipairs(cells) do
		if eligibleForBlueHq(cell, typeCounts) then return cell end
	end
	return nil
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

local function getHivePos()
	local ok, value = pcall(function()
		local spawnPos = LocalPlayer:FindFirstChild("SpawnPos")
		return spawnPos and spawnPos.Value or nil
	end)
	if not ok or value == nil then return nil end
	if typeof(value) == "Vector3" then return value end
	if typeof(value) == "CFrame" then return value.Position end
	local okPos, pos = pcall(function() return value.Position end)
	if okPos and typeof(pos) == "Vector3" then return pos end
	return nil
end

local function ensureNearHive()
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hivePos = getHivePos()
	if not root or not hivePos then return false end
	local function distance()
		local ok, d = pcall(function() return (root.Position - hivePos).Magnitude end)
		return (ok and type(d) == "number") and d or math.huge
	end
	if distance() > 9 then
		pcall(function()
			root.CFrame = CFrame.new(hivePos + Vector3.new(0, 3, 0))
			root.AssemblyLinearVelocity = Vector3.zero
		end)
		task.wait(0.35)
	end
	return distance() <= 12
end

local function ensureJellyFiltersOff(stats)
	local settings = stats and stats.Settings
	if type(settings) ~= "table" then return true end
	local changed = false
	for _, key in ipairs(SETTING_KEYS) do
		if settings[key] == true then
			local ok = pcall(function()
				Events.ClientCall("PlayerSettingsEvent", key, false)
			end)
			if ok then changed = true end
			task.wait(1.0)
		end
	end
	return not changed
end

local function rollCell(cell)
	local ok, amountLeft, success, newHoneycomb, discoveredBees, eggUses = pcall(function()
		return Events.ClientCall("ConstructHiveCellFromEgg", cell.x, cell.y, "RoyalJelly", 1, false)
	end)
	if not ok or not success then return false end
	pcall(function()
		if type(amountLeft) == "number" then Cache:Set({ "Eggs", "RoyalJelly" }, amountLeft) end
		if newHoneycomb then Cache:Set("Honeycomb", newHoneycomb) end
		if discoveredBees then Cache:Set("DiscoveredBees", discoveredBees) end
		if eggUses then Cache:Set({ "Totals", "EggUses" }, eggUses) end
	end)
	return true
end

local function hasRoyalJelly(stats)
	local amount = stats and stats.Eggs and tonumber(stats.Eggs.RoyalJelly)
	return amount == nil or amount > 0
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
	ok = pcall(writefile, DONE_DIR .. "\\" .. username .. ".txt", "done")
	return ok
end

ensureDoneDir()

while true do
	if env[TOKEN_KEY] ~= token then break end
	if hasDoneFileFor(USERNAME) then break end

	if not Events or not Cache then
		task.wait(1)
		continue
	end

	local stats = readStats()
	if not stats then
		task.wait(POLL_WAIT)
		continue
	end

	local cells = getCells(stats)
	if not cells then
		task.wait(POLL_WAIT)
		continue
	end

	local typeCounts, blueCount = analyze(cells)

	if blueCount >= 4 or blueGateOpen() then
		if writeDoneFile(USERNAME) or hasDoneFileFor(USERNAME) then
			break
		end
		task.wait(1)
		continue
	end

	if not hasRoyalJelly(stats) then
		task.wait(1)
		continue
	end

	local cell = pickCell(cells, typeCounts)
	if not cell then
		task.wait(1)
		continue
	end

	if not ensureNearHive() then
		task.wait(1)
		continue
	end

	if not ensureJellyFiltersOff(stats) then
		task.wait(0.4)
		continue
	end

	local ok, rolled = pcall(rollCell, cell)
	if ok and rolled then
		task.wait(0.6)
	else
		task.wait(1)
	end
end

if env[TOKEN_KEY] == token then
	env[TOKEN_KEY] = nil
end
