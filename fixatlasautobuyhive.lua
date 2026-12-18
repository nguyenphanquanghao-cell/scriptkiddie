local environment = getgenv()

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
