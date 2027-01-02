local environment = getgenv()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local function isHiveSlotPurchase(action, arguments)
    return action == "Purchase"
        and type(arguments) == "table"
        and arguments.Category == "HiveSlot"
        and arguments.Type ~= "Hive Slot"
end

local function cloneArguments(arguments)
    local cloned = {}

    for key, value in pairs(arguments) do
        cloned[key] = value
    end

    cloned.Type = "Hive Slot"

    return cloned
end

local function installHiveSlotFix()
    local installed = false

    if not environment.__hiveSlotFixV2Namecall then
        local originalNamecall

        local success, result = pcall(function()
            originalNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                local method = getnamecallmethod()

                if (method == "InvokeServer" or method == "FireServer")
                    and typeof(self) == "Instance"
                    and self.Name == "ItemPackageEvent"
                then
                    local arguments = table.pack(...)

                    if arguments.n >= 2 and isHiveSlotPurchase(arguments[1], arguments[2]) then
                        arguments[2] = cloneArguments(arguments[2])

                        return originalNamecall(self, table.unpack(arguments, 1, arguments.n))
                    end
                end

                return originalNamecall(self, ...)
            end))
        end)

        if success then
            environment.__hiveSlotFixV2Namecall = true
            installed = true
        end
    end

    if not environment.__hiveSlotFixV2Proto and not environment.__hiveSlotTypeShim2 then
        local originalInvoke

        local success = pcall(function()
            originalInvoke = hookfunction(Instance.new("RemoteFunction").InvokeServer, newcclosure(function(self, action, arguments, ...)
                if typeof(self) == "Instance"
                    and self.Name == "ItemPackageEvent"
                    and isHiveSlotPurchase(action, arguments)
                then
                    arguments = cloneArguments(arguments)
                end

                return originalInvoke(self, action, arguments, ...)
            end))
        end)

        if success then
            environment.__hiveSlotFixV2Proto = true
            installed = true
        end
    end

    return installed
end

installHiveSlotFix()

--=====================================================================
-- ANT FIELD GUARD: stop another script's tween pulling you out
--=====================================================================
local function inAntField(position)
    local toys = Workspace:FindFirstChild("Toys")
    local toy = toys and toys:FindFirstChild("Ant Challenge")
    local first = toy and toy:FindFirstChild("ChallengeBounds1", true)
    local second = toy and toy:FindFirstChild("ChallengeBounds2", true)
    if not first or not second then return false end
    local low = first.WorldPosition:Min(second.WorldPosition)
    local high = first.WorldPosition:Max(second.WorldPosition)
    return position.X >= low.X and position.X <= high.X
        and position.Y >= low.Y and position.Y <= high.Y
        and position.Z >= low.Z and position.Z <= high.Z
end

local function pullsOutOfAntField(mover, parent)
    if typeof(mover) ~= "Instance" or not mover:IsA("AlignPosition") then return false end
    local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    return root ~= nil and parent == root and inAntField(root.Position) and not inAntField(mover.Position)
end

if not environment.__antFieldGuard then
    local fromExecutor = checkcaller or function() return true end
    local originalNewindex
    environment.__antFieldGuard = pcall(function()
        originalNewindex = hookmetamethod(game, "__newindex", newcclosure(function(self, key, value)
            if key == "Parent" and fromExecutor() then
                local ok, blocked = pcall(pullsOutOfAntField, self, value)
                -- Raising here aborts the other script's whole trip, before it noclips.
                if ok and blocked then error("return", 0) end
            end
            return originalNewindex(self, key, value)
        end))
    end)
end

--=====================================================================
-- AUTO BUY HIVE SLOT (at Mountain Top shop, while honey lasts)
--=====================================================================
local MOUNTAINTOP = Vector3.new(-19, 177, -160) -- atlas locations.Mountaintop (fallback)
local SHOP_RADIUS = 12
local SLOT_PACKAGE = { Category = "HiveSlot", Type = "Hive Slot", Amount = 1 }

local function getRoot()
    return LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
end

-- The Hive Slot item sits above the Mountain Top shop; check flat XZ distance to it.
local function getShopTarget()
    local ok, target = pcall(function()
        local shop = Workspace:FindFirstChild("Shops") and Workspace.Shops:FindFirstChild("Mountaintop")
        local items = shop and shop:FindFirstChild("Items")
        local item = items and items:FindFirstChild("Hive Slot")
        return item and item.Position or nil
    end)
    if ok and typeof(target) == "Vector3" then return target end
    return MOUNTAINTOP
end

local function isAtMountainTopShop()
    local ok, at = pcall(function()
        local root = getRoot()
        if not root then return false end
        local target = getShopTarget()
        local dx, dz = root.Position.X - target.X, root.Position.Z - target.Z
        return math.sqrt(dx * dx + dz * dz) <= SHOP_RADIUS
    end)
    return ok and at == true
end

local function getHoney()
    local ok, honey = pcall(function()
        return LocalPlayer.CoreStats.Honey.Value
    end)
    if ok and type(honey) == "number" then return honey end
    local cacheOk, stats = pcall(function()
        local cache = require(ReplicatedStorage:WaitForChild("ClientStatCache", 10))
        return cache:Get()
    end)
    if cacheOk and type(stats) == "table" then
        return stats.Honey or (stats.CoreStats and stats.CoreStats.Honey)
    end
    return nil
end

local function getSlotCost()
    local ok, cost = pcall(function()
        local itemPackages = require(ReplicatedStorage:WaitForChild("ItemPackages", 10))
        local stats = require(ReplicatedStorage:WaitForChild("ClientStatCache", 10)):Get()
        local result = itemPackages.GetCost(SLOT_PACKAGE, stats)
        if type(result) == "table" and result[1] then result = result[1] end
        return result and result.Amount
    end)
    if ok and type(cost) == "number" then return cost end
    return nil
end

local function firePurchase()
    local events = ReplicatedStorage:FindFirstChild("Events")
    local remote = events and events:FindFirstChild("ItemPackageEvent")
    if not remote then return false end
    local ok, result = pcall(function()
        if remote:IsA("RemoteEvent") then
            remote:FireServer("Purchase", SLOT_PACKAGE)
            return true
        end
        return remote:InvokeServer("Purchase", SLOT_PACKAGE)
    end)
    return ok and result ~= false
end

local loopToken = {}
environment.__hiveSlotAutoBuyToken = loopToken

task.spawn(function()
    local lastLog = 0
    local function log(text)
        local now = os.clock()
        if now - lastLog >= 2 then
            lastLog = now
            print("[AutoBuyHiveSlot] " .. text)
        end
    end

    while true do
        if environment.__hiveSlotAutoBuyToken ~= loopToken then break end
        if not isAtMountainTopShop() then
            log("waiting: not at Mountain Top shop")
            task.wait(0.5)
            continue
        end

        local honey = getHoney()
        local cost = getSlotCost()
        if honey == nil or cost == nil then
            log("waiting: cannot read honey/cost")
            task.wait(1)
            continue
        end
        if honey < cost then
            log(string.format("waiting: honey %d < cost %d", honey, cost))
            task.wait(1)
            continue
        end

        local ok = firePurchase()
        log(ok and string.format("bought attempt: honey %d, cost %d", honey, cost) or "purchase failed")
        task.wait(0.6)
        pcall(function()
            require(ReplicatedStorage:WaitForChild("ClientStatCache", 10)):Update()
        end)
        task.wait(0.2)
    end
end)
