--!nocheck

getgenv().hivecfg = {
    ["Honey Reserve"] = 500000000,
    ["Free Slots"] = 8,
    ["Locked Slots"] = {},
}

local env = getgenv()
for _, key in { "AutoBuildHive", "HakkaBSS" } do
	if env[key] and env[key].Stop then pcall(env[key].Stop) end
end
local cfg = env.hivecfg
assert(type(cfg["Honey Reserve"]) == "number" and type(cfg["Free Slots"]) == "number" and type(cfg["Locked Slots"]) == "table", "AutoBuildHive: bad hivecfg")

local STOCK = 1500
local BATCH = 100
local ROLL_DELAY = 0.35
local SLOT_ROLLS = 200
local MAX_VELOCITY = 60
local EVENT_BEES = { "Tabby", "Photon", "Cobalt", "Vicious", "Festive", "Gummy", "Puppy" }

if not game:IsLoaded() then game.Loaded:Wait() end
local function Service(name)
	local s = game:GetService(name)
	return cloneref and cloneref(s) or s
end
local Players, RunService = Service("Players"), Service("RunService")
local ReplicatedStorage = Service("ReplicatedStorage")
local LP = Players.LocalPlayer
local V3 = Vector3.new

local function Path(root, ...)
	local node = root
	for _, name in { ... } do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local App = { alive = true, status = { now = "Starting" }, rolls = 0, left = 0 }
env.AutoBuildHive = App

local Janitor = {}
Janitor.__index = Janitor
function Janitor.new() return setmetatable({ items = {} }, Janitor) end
function Janitor:Add(item) table.insert(self.items, item) return item end
function Janitor:Clean()
	local items = self.items
	self.items = {}
	for i = #items, 1, -1 do
		local item = items[i]
		pcall(function()
			if type(item) == "function" then item()
			elseif typeof(item) == "RBXScriptConnection" then item:Disconnect()
			elseif typeof(item) == "Instance" then item:Destroy()
			elseif type(item) == "thread" then task.cancel(item) end
		end)
	end
end
local Root = Janitor.new()
function App.Stop()
	if not App.alive then return end
	App.alive = false
	Root:Clean()
	if env.AutoBuildHive == App then env.AutoBuildHive = nil end
end
local function Now(text) App.status.now = text end
local function Check() if not App.alive then error("stopped", 0) end end
local function Wait(seconds)
	local stop = os.clock() + (seconds or 0)
	repeat task.wait() Check() until os.clock() >= stop
end
local function WaitUntil(seconds, predicate)
	local stop = os.clock() + seconds
	while os.clock() < stop do
		local result = predicate()
		if result then return result end
		task.wait(0.05)
		Check()
	end
	return nil
end

do
	local gui = Root:Add(Instance.new("ScreenGui"))
	gui.ResetOnSpawn, gui.DisplayOrder = false, 999990
	local panel = Instance.new("Frame")
	panel.AnchorPoint, panel.Position, panel.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 12), UDim2.fromOffset(330, 58)
	panel.BackgroundColor3, panel.BorderSizePixel, panel.Parent = Color3.fromHex("#140d0b"), 0, gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, 10), panel
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = Color3.fromHex("#D97757"), 1.5, panel
	local function Label(y, size, color, font)
		local label = Instance.new("TextLabel")
		label.Position, label.Size, label.BackgroundTransparency = UDim2.fromOffset(14, y), UDim2.new(1, -60, 0, 20), 1
		label.TextXAlignment, label.TextTruncate = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd
		label.TextColor3, label.TextSize, label.Font, label.Parent = Color3.fromHex(color), size, font, panel
		return label
	end
	local title = Label(8, 15, "#FBEFE6", Enum.Font.GothamBold)
	local status = Label(30, 13, "#C9A28F", Enum.Font.GothamMedium)
	local close = Instance.new("TextButton")
	close.AnchorPoint, close.Position, close.Size = Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0), UDim2.fromOffset(34, 34)
	close.BackgroundTransparency, close.Text, close.TextSize = 1, "X", 16
	close.TextColor3, close.Font, close.Parent = Color3.fromHex("#E0704C"), Enum.Font.GothamBold, panel
	close.Activated:Connect(function() App.Stop() end)
	gui.Parent = gethui and gethui() or Service("CoreGui")
	Root:Add(task.spawn(function()
		while true do
			title.Text = ("Auto Build Hive   %d to go   %d rolls"):format(App.left, App.rolls)
			status.Text = App.status.now
			task.wait(0.2)
		end
	end))
end

local EventsFolder = ReplicatedStorage:WaitForChild("Events", 60)
assert(EventsFolder, "AutoBuildHive: this is not a loaded Bee Swarm Simulator client")
local GameRefs = {
	Workspace = {
		Honeycombs = workspace:WaitForChild("Honeycombs", 30),
		FlowerZones = workspace:WaitForChild("FlowerZones", 30),
		Shops = workspace:WaitForChild("Shops", 30),
		Cave = workspace:FindFirstChild("Cave"),
	},
	Remotes = {},
}
for _, name in { "ItemPackageEvent", "ConstructHiveCellFromEgg", "PlayerSettingsEvent", "ClaimHive" } do
	GameRefs.Remotes[name] = EventsFolder:WaitForChild(name, 30)
end

local function Secure(fn, ...)
	if type(fn) ~= "function" then return false, "missing function" end
	local args, result = table.pack(...), nil
	task.spawn(function()
		if setthreadidentity then setthreadidentity(5) end
		result = table.pack(pcall(fn, table.unpack(args, 1, args.n)))
	end)
	local start = os.clock()
	while not result and os.clock() - start < 10 do task.wait() end
	if not result then return false, "timeout" end
	return table.unpack(result, 1, result.n)
end
local function Value(fn, ...)
	local ok, result = Secure(fn, ...)
	if ok then return result end
	return nil
end
local M = {}
for key, name in { Stats = "ClientStatCache", Packages = "ItemPackages", BeeTypes = "BeeTypes" } do
	Wait()
	local ok, result = Secure(require, ReplicatedStorage:WaitForChild(name, 30))
	assert(ok and result, "AutoBuildHive: game module did not load: " .. name)
	M[key] = result
end

local Data = { cached = nil, at = 0 }
function Data.Get()
	if not Data.cached or os.clock() - Data.at > 1 then
		local ok, result = Secure(M.Stats.Get, M.Stats)
		if ok and type(result) == "table" then Data.cached, Data.at = result, os.clock() end
	end
	return Data.cached or {}
end
function Data.Refresh()
	Secure(M.Stats.Update, M.Stats)
	Data.at = 0
	return Data.Get()
end
function Data.Set(path, value)
	if value ~= nil then Secure(M.Stats.Set, M.Stats, path, value) end
	Data.at = 0
end
function Data.Core(name)
	local v = Path(LP, "CoreStats", name)
	return v and v.Value or 0
end
function Data.Honey() return Data.Core("Honey") end
function Data.Item(key) return tonumber((Data.Get().Eggs or {})[key]) or 0 end

local Move = {}
function Move.Char()
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then return char, hum, root end
	return nil
end
function Move.Need()
	Check()
	local char, hum, root = Move.Char()
	if not char then error("character is dead", 0) end
	return char, hum, root
end
function Move.Release()
	if Move.rig then Move.rig:Clean() Move.rig = nil end
end
Root:Add(Move.Release)
function Move.Flat(a, b) return (V3(a.X, 0, a.Z) - V3(b.X, 0, b.Z)).Magnitude end
function Move.Tween(goal)
	local char, hum, root = Move.Need()
	Move.Release()
	local attachment = root:FindFirstChild("RootAttachment") or root:FindFirstChildOfClass("Attachment")
	if not attachment then error("character has no root attachment", 0) end
	local rig = Janitor.new()
	Move.rig = rig
	rig:Add(function() if hum.Parent then hum:ChangeState(Enum.HumanoidStateType.Freefall) end end)

	local wasSolid = {}
	local function Ghost(part)
		if part:IsA("BasePart") then
			wasSolid[part] = part.CanCollide
			part.CanCollide = false
		end
	end
	for _, d in char:GetDescendants() do Ghost(d) end
	rig:Add(function()
		for part, solid in wasSolid do if part.Parent then part.CanCollide = solid end end
	end)
	rig:Add(char.DescendantAdded:Connect(Ghost))
	rig:Add(RunService.Stepped:Connect(function()
		for part in wasSolid do part.CanCollide = false end
	end))

	local position = rig:Add(Instance.new("AlignPosition"))
	position.Mode = Enum.PositionAlignmentMode.OneAttachment
	position.Attachment0 = attachment
	position.Responsiveness = 20
	position.MaxForce = math.huge
	position.MaxVelocity = MAX_VELOCITY
	position.Position = goal
	position.Parent = root
	local orientation = rig:Add(Instance.new("AlignOrientation"))
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.Attachment0 = attachment
	orientation.RigidityEnabled = true
	orientation.CFrame = root.CFrame.Rotation
	orientation.Parent = root
	hum:ChangeState(Enum.HumanoidStateType.Physics)

	local deadline = os.clock() + (root.Position - goal).Magnitude / MAX_VELOCITY + 4
	while App.alive and hum.Health > 0 and root.Parent and (root.Position - goal).Magnitude > 4 and os.clock() < deadline do
		RunService.Heartbeat:Wait()
	end
	Move.Release()
	Move.Need()
	return (root.Position - goal).Magnitude <= 8
end
function Move.AvoidCave(goal)
	local cave = GameRefs.Workspace.Cave
	local _, _, root = Move.Need()
	if not cave then return end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { cave }
	if not workspace:Raycast(root.Position, goal - root.Position, params) then return end
	local high = (Data.bees or 0) >= 25
	local zone = GameRefs.Workspace.FlowerZones:FindFirstChild(high and "Mountain Top Field" or "Spider Field")
	if zone then Move.Tween(zone.Position + V3(0, high and 20 or 60, 0)) end
end
function Move.GoTo(pos, radius)
	radius = radius or 10
	local _, body, at = Move.Need()
	if at.Position.Y > 20000 and pos.Y < 5000 then
		body.Health = 0
		error("left the Gummy Bear's lair", 0)
	end
	for _ = 1, 3 do
		Move.AvoidCave(pos)
		Move.Tween(pos + V3(0, 5, 0))
		local _, hum, root = Move.Need()
		WaitUntil(2, function() return hum.FloorMaterial ~= Enum.Material.Air end)
		if Move.Flat(root.Position, pos) <= radius and math.abs(root.Position.Y - pos.Y) < 25 then return true end
	end
	error(("could not reach %d, %d, %d"):format(pos.X, pos.Y, pos.Z), 0)
end

local Place = {}
function Place.At(name, pos, radius) return { name = name, pos = pos, radius = radius or 10 } end
function Place.Hive()
	local spawn = LP:FindFirstChild("SpawnPos")
	if not LP:FindFirstChild("Honeycomb") or not spawn then error("no hive claimed", 0) end
	return Place.At("Hive", spawn.Value.Position, 8)
end
function Place.Shop(name)
	local pos
	local shop = GameRefs.Workspace.Shops:FindFirstChild(name)
	local floor = shop and shop:FindFirstChild("Floor")
	local part = floor and floor:IsA("ObjectValue") and floor.Value
	if part and part:IsA("BasePart") then
		pos = part.Position + V3(0, part.Size.Y / 2, 0)
	else
		local item = shop and shop:FindFirstChild("Items") and shop.Items:FindFirstChildWhichIsA("BasePart", true)
		if not item then error("shop has no known position: " .. name, 0) end
		pos = item.Position
	end
	return Place.At(name, pos, 10)
end

local Net = { last = 0 }
function Net.Near(place)
	if place.anywhere then return true end
	local _, _, root = Move.Char()
	return root ~= nil and Move.Flat(root.Position, place.pos) <= place.radius and math.abs(root.Position.Y - place.pos.Y) < 25
end
function Net.Go(place)
	if Net.Near(place) then return end
	local before = App.status.now
	Now("Travelling to " .. place.name)
	Move.GoTo(place.pos, place.radius)
	Now(before)
	Wait(0.4)
end
function Net.At(place, name, ...)
	local remote = GameRefs.Remotes[name]
	if not remote then error("remote missing: " .. name, 0) end
	Net.Go(place)
	local gap = 0.2 - (os.clock() - Net.last)
	if gap > 0 then Wait(gap) end
	if not Net.Near(place) then Net.Go(place) end
	if not Net.Near(place) then error("moved away from " .. place.name .. " before " .. name, 0) end
	Net.last = os.clock()
	if remote:IsA("RemoteFunction") then
		local args, result = table.pack(...), nil
		task.spawn(function() result = table.pack(pcall(remote.InvokeServer, remote, table.unpack(args, 1, args.n))) end)
		WaitUntil(10, function() return result end)
		if not result then error(name .. " timed out", 0) end
		if not result[1] then error(name .. ": " .. tostring(result[2]), 0) end
		return table.unpack(result, 2, result.n)
	end
	remote:FireServer(...)
	return true
end

local HIVE_TARGET = { Hasty = 2, Ninja = 2, Music = 4, Baby = 4, Bubble = 7, Frosty = 7, Carpenter = 4, Shocked = 2, Diamond = 5 }
local HIVE_ORDER = {}
do
	local function Add(name, count) for _ = 1, count do table.insert(HIVE_ORDER, name) end end
	Add("Music", 4)
	Add("Baby", 4)
	for _ = 1, 2 do for _, name in { "Carpenter", "Shocked", "Ninja", "Hasty" } do Add(name, 1) end end
	for i = 1, 7 do
		Add("Bubble", 1)
		Add("Frosty", 1)
		if i <= HIVE_TARGET.Diamond then Add("Diamond", 1) end
	end
	Add("Carpenter", 2)
end

local Logic = {}
local function LowestFirst(a, b) return a.level < b.level or (a.level == b.level and a.index < b.index) end
local function Locked(cell, userSlots)
	return cell.rarity == "Event" or cell.rarity == "Mythic" or table.find(userSlots, cell.index) ~= nil
end
function Logic.HiveTargets(cells, userSlots)
	local room, kept, special = #cells, {}, 0
	for _, cell in cells do
		if HIVE_TARGET[cell.name] and (cell.gifted or Locked(cell, userSlots)) then kept[cell.name] = (kept[cell.name] or 0) + 1 end
		if table.find(EVENT_BEES, cell.name) or (cell.name == "Basic" and cell.gifted) then special += 1
		elseif not HIVE_TARGET[cell.name] and Locked(cell, userSlots) then room -= 1 end
	end
	room -= math.max(special, cfg["Free Slots"])
	for take = math.clamp(room, 0, #HIVE_ORDER), 1, -1 do
		local targets, over = {}, 0
		for i = 1, take do targets[HIVE_ORDER[i]] = (targets[HIVE_ORDER[i]] or 0) + 1 end
		for name, count in kept do over += math.max(count - (targets[name] or 0), 0) end
		if take + over <= room then return targets end
	end
	return {}
end
function Logic.HivePlan(cells, userSlots)
	local targets, ordered, count, missing, total = Logic.HiveTargets(cells, userSlots), table.clone(cells), {}, {}, 0
	local function Rank(cell) return Locked(cell, userSlots) and 2 or cell.gifted and 1 or 0 end
	table.sort(ordered, function(a, b)
		if Rank(a) ~= Rank(b) then return Rank(a) > Rank(b) end
		if a.level ~= b.level then return a.level > b.level end
		return a.index < b.index
	end)
	local victims = {}
	for _, cell in ordered do
		local kept = Locked(cell, userSlots) or (cell.gifted and (HIVE_TARGET[cell.name] or cell.name == "Basic"))
		if (count[cell.name] or 0) < (targets[cell.name] or 0) then count[cell.name] = (count[cell.name] or 0) + 1
		elseif not kept then table.insert(victims, cell) end
	end
	for name, quota in targets do
		local short = quota - (count[name] or 0)
		if short > 0 then missing[name] = short total += short end
	end
	table.sort(victims, function(a, b)
		if (a.gifted == true) ~= (b.gifted == true) then return not a.gifted end
		if (HIVE_TARGET[a.name] == nil) ~= (HIVE_TARGET[b.name] == nil) then return HIVE_TARGET[a.name] == nil end
		return LowestFirst(a, b)
	end)
	return missing, victims, total
end
function Logic.Backoff(fails) return math.min(2 ^ fails, 300) end
do
	local keep, cells = cfg["Free Slots"], {}
	cfg["Free Slots"] = 8
	for i = 1, 34 do cells[i] = { index = i, name = "Rad", level = i, rarity = "Rare", gifted = i == 2 } end
	local missing, victims, total = Logic.HivePlan(cells, { 1 })
	assert(total == 25 and missing.Music == 4 and missing.Baby == 4 and #victims == 33 and victims[1].index == 3 and victims[33].gifted)
	cfg["Free Slots"] = keep
end

local Hive = {}
local beeTypes
local function BeeInfo(name)
	beeTypes = beeTypes or Value(M.BeeTypes and M.BeeTypes.GetTypes) or {}
	return beeTypes[name] or {}
end
function Hive.Model()
	local ref = LP:FindFirstChild("Honeycomb")
	return ref and ref.Value
end
function Hive.CellModel(x, y) return Path(Hive.Model(), "Cells", ("C%d,%d"):format(x, y)) end
function Hive.Snapshot()
	local cells = {}
	for xKey, column in Data.Get().Honeycomb or {} do
		local x = tonumber(tostring(xKey):match("%d+"))
		for yKey, bee in column do
			local y = tonumber(tostring(yKey):match("%d+"))
			if type(bee) == "table" and bee.Type then
				local model = Hive.CellModel(x, y)
				local level = tonumber(bee.Lvl) or 1
				table.insert(cells, {
					x = x, y = y, index = (y - 1) * 5 + x, name = bee.Type, level = level,
					rarity = BeeInfo(bee.Type).Rarity,
					gifted = bee.Gifted == true or (type(bee.Traits) == "table" and (bee.Traits.Gifted ~= nil or table.find(bee.Traits, "Gifted") ~= nil))
						or (model ~= nil and model:FindFirstChild("GiftedCell") ~= nil),
				})
			end
		end
	end
	table.sort(cells, function(a, b) return a.index < b.index end)
	Data.bees = #cells
	return cells
end
function Hive.Filter()
	if Hive.filtered then return end
	for _, key in { "RollToLegendary", "RollToMythic", "RollToMutation", "RollToGifted" } do Net.At(Place.Hive(), "PlayerSettingsEvent", key, false) end
	Hive.filtered = true
end
function Hive.Jelly(cell)
	Hive.Filter()
	local count, ok, honeycomb, discovered, uses =
		Net.At(Place.Hive(), "ConstructHiveCellFromEgg", cell.x, cell.y, "RoyalJelly", 1, false)
	if not ok then Data.Refresh() error("the hive refused Royal Jelly", 0) end
	Data.Set({ "Eggs", "RoyalJelly" }, count)
	Data.Set("Honeycomb", honeycomb)
	Data.Set("DiscoveredBees", discovered)
	Data.Set({ "Totals", "EggUses" }, uses)
	Wait(0.3)
	local column = type(honeycomb) == "table" and honeycomb["x" .. cell.x]
	return column and column["y" .. cell.y]
end
function Hive.Claim()
	Now("Claiming a hive")
	for i = 6, 1, -1 do
		local hive = GameRefs.Workspace.Honeycombs:FindFirstChild("Hive" .. i)
		local owner, id, base = Path(hive, "Owner"), Path(hive, "HiveID"), Path(hive, "patharrow", "Base")
		if owner and id and base and owner.Value == nil then
			Net.At(Place.At("free hive", base.Position, 8), "ClaimHive", id.Value)
			if WaitUntil(3, function() return LP:FindFirstChild("Honeycomb") end) then
				WaitUntil(10, function()
					local spawn = LP:FindFirstChild("SpawnPos")
					return spawn and spawn.Value.Position.Y >= 0
				end)
				return
			end
		end
	end
	error("no free hive in this server", 0)
end

local function JellyCost(package)
	local raw = Value(M.Packages.GetCost, package, Data.Get())
	if type(raw) ~= "table" then return nil end
	local honey = 0
	for _, part in raw[1] and raw or { raw } do
		if part.Category ~= "Honey" then return nil end
		honey += part.Amount
	end
	return honey
end
local function Stock()
	local used = ((Data.Refresh().Totals or {}).EggUses or {}).RoyalJelly or 0
	local floor = used < STOCK and 0 or cfg["Honey Reserve"]
	while Data.Item("RoyalJelly") < STOCK do
		local before = Data.Item("RoyalJelly")
		local package = { Type = "RoyalJelly", Category = "Eggs", Amount = math.min(BATCH, STOCK - before) }
		local honey = JellyCost(package)
		if not honey then error("Royal Jelly price unknown", 0) end
		if Data.Honey() - honey < floor then return end
		Now(("Buying Royal Jelly (%d / %d)"):format(before, STOCK))
		Net.At(Place.Shop("JellyDispenser"), "ItemPackageEvent", "Purchase", package)
		Wait(0.3)
		Data.Refresh()
		if Data.Item("RoyalJelly") <= before then error("Royal Jelly purchase was refused", 0) end
	end
end

local attempts = {}
local function Pick()
	local missing, victims, total = Logic.HivePlan(Hive.Snapshot(), cfg["Locked Slots"])
	App.left = math.min(total, #victims)
	if App.left == 0 then return nil end
	for _, cell in victims do
		if (attempts[cell.index] or 0) < SLOT_ROLLS then return cell, missing end
	end
	attempts = {}
	return victims[1], missing
end

Root:Add(LP.Idled:Connect(function()
	pcall(function()
		local user = game:GetService("VirtualUser")
		user:CaptureController()
		user:ClickButton2(Vector2.new())
	end)
end))

local fails = 0
local function Build()
	if not LP:FindFirstChild("Honeycomb") then Hive.Claim() end
	Data.Refresh()
	while true do
		local cell, missing = Pick()
		if not cell then
			return Data.bees > cfg["Free Slots"] and "Done: the build is complete" or "Nothing to roll: only the free slots have bees"
		end
		if Data.Item("RoyalJelly") < 1 then
			Stock()
			if Data.Item("RoyalJelly") < 1 then return "Stopped: no Royal Jelly, and honey is at the reserve" end
		else
			Now(("Rolling slot %d, %s Bee, roll %d"):format(cell.index, cell.name, (attempts[cell.index] or 0) + 1))
			local bee = Hive.Jelly(cell)
			fails = 0
			App.rolls += 1
			attempts[cell.index] = bee and missing[bee.Type] and 0 or (attempts[cell.index] or 0) + 1
			Wait(ROLL_DELAY)
		end
	end
end

Root:Add(task.spawn(function()
	repeat
		local ok, result = pcall(Build)
		Move.Release()
		if not App.alive then return end
		if ok then Now(result) return end
		fails += 1
		Now(("%s, trying again (%d / 8)"):format(tostring(result), fails))
		task.wait(Logic.Backoff(math.min(fails, 5)))
	until fails >= 8
	Now("Stopped after 8 failures in a row")
end))
