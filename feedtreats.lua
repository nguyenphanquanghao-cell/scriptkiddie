-- feed treats script hi gay hi yes
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Events = require(RS.Events)
local ClientStatCache = require(RS.ClientStatCache)

local LocalPlayer = Players.LocalPlayer

local HIVE_RADIUS = 45
local function isAtHive()
	local ok, at = pcall(function()
		local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		local spawnPos = LocalPlayer:FindFirstChild("SpawnPos")
		local value = spawnPos and spawnPos.Value
		if not root or value == nil then return false end
		local hive = typeof(value) == "Vector3" and value
			or (typeof(value) == "CFrame" and value.Position)
			or value.Position
		if typeof(hive) ~= "Vector3" then return false end
		local dx, dz = root.Position.X - hive.X, root.Position.Z - hive.Z
		return math.sqrt(dx * dx + dz * dz) <= HIVE_RADIUS
	end)
	return ok and at == true
end

local FEED_ITEM = "Treat"   -- item fed to bees
local TREAT_VALUE = 10      -- bond per treat (Treat = 10)
local MIN_LEVEL = 1         -- skip bees below this level
local MAX_LEVEL = 25        -- never level past this
local TICK = 0.4            -- seconds between bees

local function pickTarget()
	local hc = ClientStatCache:Get("Honeycomb")
	if not hc then
		return nil
	end

	local best, bestLvl, bestBond
	for xk, col in pairs(hc) do
		local x = tonumber(xk:match("^x(%d+)$"))
		if x then
			for yk, cell in pairs(col) do
				local y = tonumber(yk:match("^y(%d+)$"))
				local lvl = cell.Lvl
				if y and cell.Type and cell.Type ~= "Empty"
					and lvl and lvl >= MIN_LEVEL and lvl < MAX_LEVEL then
					local bond = cell.Bond or 0
					if not bestLvl or lvl < bestLvl or (lvl == bestLvl and bond > bestBond) then
						best, bestLvl, bestBond = { x = x, y = y }, lvl, bond
					end
				end
			end
		end
	end

	return best
end

local function bondToLevel(x, y)
	local ok, need, mult = pcall(function()
		return Events.ClientCall("GetBondToLevel", x, y)
	end)
	if not ok or not need or need <= 0 then
		return nil
	end
	return need, (mult and mult > 0) and mult or 1
end

local function treatsLeft()
	local eggs = ClientStatCache:Get("Eggs")
	return (eggs and eggs[FEED_ITEM]) or 0
end

local function feedBatch(x, y, qty)
	local ok, _, success = pcall(function()
		return Events.ClientCall("ConstructHiveCellFromEgg", x, y, FEED_ITEM, qty, false, nil)
	end)
	return ok and success == true
end

task.spawn(function()
	while true do
		local stock = treatsLeft()
		if stock <= 0 then
			task.wait(2)
			continue
		end

		if not isAtHive() then
			task.wait(0.5)
			continue
		end

		local target = pickTarget()
		if not target then
			task.wait(2)
			continue
		end

		local need, mult = bondToLevel(target.x, target.y)
		if not need then
			task.wait(0.5)
			continue
		end

		local qty = math.ceil(need / (TREAT_VALUE * mult))
		if qty < 1 then
			qty = 1
		end
		if qty > stock then
			qty = stock
		end

		task.wait(feedBatch(target.x, target.y, qty) and TICK or 0.8)
	end
end)
