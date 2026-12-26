-- [[ hakka build hive lol ahahahahahahhaahahaaah ]]

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local HttpService       = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then warn("[AutoBuildHive] no LocalPlayer"); return end

if _G.__AUTO_BUILD_HIVE_CLEANUP then pcall(_G.__AUTO_BUILD_HIVE_CLEANUP) end
local INSTANCE_ID = HttpService:GenerateGUID(false)
_G.__AUTO_BUILD_HIVE_INSTANCE = INSTANCE_ID

local TARGETS = {
    { name = "Hasty",  count = 1  },
    { name = "Ninja",  count = 2  },
    { name = "Music",  count = 4  },
    { name = "Baby",   count = 4  },
    { name = "Bubble", count = 9  },
    { name = "Frosty", count = 11 },
    { name = "Bucko",  count = 5  },
}
local TARGET_BY_NAME = {}
local TOTAL_TARGET = 0
for _, t in ipairs(TARGETS) do
    TARGET_BY_NAME[t.name] = t.count
    TOTAL_TARGET = TOTAL_TARGET + t.count
end

local EVENT_BEES = {
    Bear = true, Photon = true, Tabby = true, Gummy = true, Cobalt = true,
    Crimson = true, Puppy = true, Vicious = true, Festive = true, Windy = true,
    Digital = true,
}

local function tryRequire(name, timeout)
    local ok, mod = pcall(function()
        local m = ReplicatedStorage:WaitForChild(name, timeout or 10)
        if not m then return nil end
        return require(m)
    end)
    if ok then return mod end
    return nil
end

local Cache    = tryRequire("ClientStatCache")
local Events   = tryRequire("Events")
local BeeTypes = tryRequire("BeeTypes")

local function isEventBee(beeName)
    if not beeName then return false end
    if BeeTypes and type(BeeTypes.Get) == "function" then
        local ok, def = pcall(function() return BeeTypes:Get(beeName) end)
        if ok and type(def) == "table" and def.Rarity ~= nil then
            return def.Rarity == "Event"
        end
    end
    return EVENT_BEES[beeName] == true
end

local function scanHive()
    local stats = Cache and Cache:Get()
    if not stats or not stats.Honeycomb then return nil end
    local cells = {}
    for x = 1, 5 do
        local col = stats.Honeycomb["x" .. x]
        for y = 1, 10 do
            local cell = col and col["y" .. y]
            cells[x .. "," .. y] = { x = x, y = y, beeType = cell and cell.Type or nil }
        end
    end
    return cells
end

local function sortByXY(a, b)
    if a.x ~= b.x then return a.x < b.x end
    return a.y < b.y
end

local function plan(cells)
    local counts = {}
    for _, t in ipairs(TARGETS) do counts[t.name] = 0 end
    for _, cell in pairs(cells) do
        if cell.beeType and counts[cell.beeType] ~= nil then
            counts[cell.beeType] = counts[cell.beeType] + 1
        end
    end

    -- skips event bees haha lol
    local byType = {}
    for key, cell in pairs(cells) do
        if not isEventBee(cell.beeType) then
            local t = cell.beeType
            if t and TARGET_BY_NAME[t] then
                byType[t] = byType[t] or {}
                byType[t][#byType[t] + 1] = { key = key, cell = cell }
            end
        end
    end

    local protected = {}
    local matched = 0
    for _, t in ipairs(TARGETS) do
        local list = byType[t.name]
        if list then
            table.sort(list, function(a, b) return sortByXY(a.cell, b.cell) end)
            local keep = math.min(t.count, #list)
            for i = 1, keep do protected[list[i].key] = true end
            matched = matched + keep
        end
    end

    local candidates = {}
    for key, cell in pairs(cells) do
        if not protected[key] and not isEventBee(cell.beeType) then
            candidates[#candidates + 1] = { key = key, cell = cell }
        end
    end
    table.sort(candidates, function(a, b) return sortByXY(a.cell, b.cell) end)

    return protected, candidates, matched
end

local function placeJelly(cell, jellyType)
    if not Events then return false, "Events module not loaded", false end
    local ok, amountLeft, success, newHoneycomb, discoveredBees, eggUses = pcall(function()
        return Events.ClientCall("ConstructHiveCellFromEgg", cell.x, cell.y, jellyType, 1, false)
    end)
    if not ok then return false, "remote error: " .. tostring(amountLeft), false end
    if not success then return false, "remote rejected", false end
    local dataComplete = true
    pcall(function()
        if type(amountLeft) == "number" then Cache:Set({ "Eggs", jellyType }, amountLeft) else dataComplete = false end
        if newHoneycomb then Cache:Set("Honeycomb", newHoneycomb) else dataComplete = false end
        if discoveredBees then Cache:Set("DiscoveredBees", discoveredBees) end
        if eggUses then Cache:Set({ "Totals", "EggUses" }, eggUses) end
    end)
    return true, jellyType, dataComplete
end

local function getRoyalJelly()
    local stats = Cache and Cache:Get()
    if not stats or not stats.Eggs then return nil end
    return stats.Eggs.RoyalJelly or 0
end
-- loop idk
local S = {
    enabled = false,
    status = "Idle",
    progress = "0 / " .. TOTAL_TARGET,
    running = true,
    scanInterval = 0.3,
    pendingWait = 0.1,
    pendingMaxWait = 1.5,
    failPause = 30,
    slotCooldown = 60,
    failThreshold = 3,

    lastAttemptAt = 0,
    pendingSlot = nil,
    pendingStartedAt = 0,
    failStreak = 0,
    pauseUntil = 0,
    slotCooldowns = {},
}

local function tickBuild()
    if not S.enabled then return end
    if not Cache then S.status = "Cache unavailable"; return end
    if _G.__AUTO_BUILD_HIVE_INSTANCE ~= INSTANCE_ID then return end

    local now = os.clock()
    if now < S.pauseUntil then
        S.status = string.format("Paused (%.0fs)", S.pauseUntil - now)
        return
    end

    if S.pendingSlot then
        local elapsed = now - S.pendingStartedAt
        if elapsed < S.pendingWait then S.status = "Verifying replacement"; return end
        local fresh = scanHive()
        if not fresh then return end
        local key = S.pendingSlot.x .. "," .. S.pendingSlot.y
        local newCell = fresh[key]
        local changed = newCell and newCell.beeType ~= S.pendingSlot.beeType
        if changed then
            S.failStreak = 0
            S.pendingSlot = nil
        elseif elapsed >= S.pendingMaxWait then
            S.failStreak = S.failStreak + 1
            S.slotCooldowns[key] = now + S.slotCooldown
            S.pendingSlot = nil
            if S.failStreak >= S.failThreshold then
                S.pauseUntil = now + S.failPause
                S.failStreak = 0
                S.status = "Paused: no hive change detected"
            else
                S.status = "Timeout; slot cooled down"
            end
        end
        return
    end

    if now - S.lastAttemptAt < S.scanInterval then return end
    S.lastAttemptAt = now

    local cells = scanHive()
    if not cells then S.status = "Cannot read hive"; return end

    local _, candidates, matched = plan(cells)
    S.progress = matched .. " / " .. TOTAL_TARGET

    if #candidates == 0 then
        S.enabled = false
        S.status = "Build Complete"
        return
    end

    local rj = getRoyalJelly()
    if rj ~= nil and rj < 1 then
        S.enabled = false
        S.status = "Out of Royal Jelly"
        return
    end

    local pick = nil
    local anyOnCooldown = false
    for _, c in ipairs(candidates) do
        local cd = S.slotCooldowns[c.key]
        if not cd or now >= cd then
            pick = c
            break
        else
            anyOnCooldown = true
        end
    end
    if not pick then
        if anyOnCooldown then S.status = "Waiting for slot cooldowns" end
        return
    end

    S.status = string.format("Rolling (%d,%d)", pick.cell.x, pick.cell.y)
    local ok, msg, dataComplete = placeJelly(pick.cell, "RoyalJelly")
    if not ok then
        S.failStreak = S.failStreak + 1
        S.slotCooldowns[pick.key] = now + S.slotCooldown
        S.status = "Remote failed: " .. tostring(msg)
        if S.failStreak >= S.failThreshold then
            S.pauseUntil = now + S.failPause
            S.failStreak = 0
        end
        return
    end

    if dataComplete then
        S.failStreak = 0
        S.status = "Rolling: confirmed"
    else
        S.pendingSlot = pick.cell
        S.pendingStartedAt = now
        S.status = "Waiting for server"
    end
end

-- ui
local C = {
    bg = Color3.fromRGB(15, 18, 26),
    panel = Color3.fromRGB(25, 30, 41),
    panelAlt = Color3.fromRGB(32, 38, 52),
    stroke = Color3.fromRGB(52, 61, 79),
    text = Color3.fromRGB(232, 237, 246),
    muted = Color3.fromRGB(148, 158, 178),
    green = Color3.fromRGB(66, 196, 128),
    red = Color3.fromRGB(228, 92, 92),
}
local FONT = Enum.Font.Gotham
local FONT_BOLD = Enum.Font.GothamBold

local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    if parent then inst.Parent = parent end
    return inst
end
local function corner(gui, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, gui) end
local function stroke(gui, color, thickness)
    return new("UIStroke", { Color = color, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, gui)
end

local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local gui = new("ScreenGui", {
    Name = "AutoBuildHiveGui", ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 101,
}, playerGui)
_G.__AUTO_BUILD_HIVE_GUI = gui

local W, H = 280, 150
local root = new("Frame", {
    Size = UDim2.fromOffset(W, H), Position = UDim2.fromOffset(180, 160),
    BackgroundColor3 = C.bg, BorderSizePixel = 0,
}, gui)
corner(root, 10); stroke(root, C.stroke, 1)

local titleBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C.panel, BorderSizePixel = 0,
}, root)
corner(titleBar, 10)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -10),
    BackgroundColor3 = C.panel, BorderSizePixel = 0,
}, titleBar)
new("TextLabel", {
    Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(12, 0),
    BackgroundTransparency = 1, Text = "Auto Build Hive", TextColor3 = C.text,
    Font = FONT_BOLD, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
}, titleBar)
local closeBtn = new("TextButton", {
    Size = UDim2.fromOffset(24, 20), Position = UDim2.new(1, -30, 0, 5),
    BackgroundColor3 = C.panelAlt, Text = "x", TextColor3 = C.text, Font = FONT_BOLD,
    TextSize = 14, AutoButtonColor = false, BorderSizePixel = 0,
}, titleBar)
corner(closeBtn, 4)

local toggleBtn = new("TextButton", {
    Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 42),
    BackgroundColor3 = C.panelAlt, Text = "Auto Build Hive: OFF", TextColor3 = C.text,
    Font = FONT_BOLD, TextSize = 12, AutoButtonColor = false, BorderSizePixel = 0,
}, root)
corner(toggleBtn, 6); stroke(toggleBtn, C.stroke, 1)

local statusLbl = new("TextLabel", {
    Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(12, 82),
    BackgroundTransparency = 1, Text = "Status: Idle", TextColor3 = C.muted,
    Font = FONT, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, root)

local progressLbl = new("TextLabel", {
    Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(12, 100),
    BackgroundTransparency = 1, Text = "Comp: 0 / " .. TOTAL_TARGET, TextColor3 = C.muted,
    Font = FONT, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
}, root)

local compLbl = new("TextLabel", {
    Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(12, 120),
    BackgroundTransparency = 1, Text = "1 Hasty, 2 Ninja, 4 Music, 4 Baby, 9 Bubble, 11 Frosty, 5 Bucko",
    TextColor3 = C.muted, Font = FONT, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, root)

local function refreshToggle()
    toggleBtn.Text = S.enabled and "Auto Build Hive: ON" or "Auto Build Hive: OFF"
    toggleBtn.BackgroundColor3 = S.enabled and C.green or C.panelAlt
end
refreshToggle()

toggleBtn.MouseButton1Click:Connect(function()
    S.enabled = not S.enabled
    if S.enabled then
        S.status = "Starting..."
        S.pauseUntil = 0
        S.failStreak = 0
    else
        S.status = "Stopped"
        S.pendingSlot = nil
    end
    refreshToggle()
end)

-- Drag window
local dragging, dragStart, dragStartPos = false, nil, nil
titleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        dragStartPos = root.Position
    end
end)
titleBar.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        root.Position = UDim2.fromOffset(
            math.floor(dragStartPos.X.Offset + delta.X),
            math.floor(dragStartPos.Y.Offset + delta.Y)
        )
    end
end)

closeBtn.MouseButton1Click:Connect(function()
    if _G.__AUTO_BUILD_HIVE_CLEANUP then pcall(_G.__AUTO_BUILD_HIVE_CLEANUP) end
    gui:Destroy()
end)

local lastUi = 0
local heartbeatConn
_G.__AUTO_BUILD_HIVE_CLEANUP = function()
    S.running = false
    S.enabled = false
    if heartbeatConn then pcall(function() heartbeatConn:Disconnect() end); heartbeatConn = nil end
    if gui then pcall(function() gui:Destroy() end) end
    _G.__AUTO_BUILD_HIVE_GUI = nil
    _G.__AUTO_BUILD_HIVE_INSTANCE = nil
end

heartbeatConn = RunService.Heartbeat:Connect(function()
    if not S.running then return end
    if _G.__AUTO_BUILD_HIVE_INSTANCE ~= INSTANCE_ID then return end
    if S.enabled then pcall(tickBuild) end

    local now = os.clock()
    if now - lastUi >= 0.25 then
        lastUi = now
        statusLbl.Text = "Status: " .. tostring(S.status)
        statusLbl.TextColor3 = S.enabled and C.green or C.muted
        progressLbl.Text = "Comp: " .. tostring(S.progress)
        refreshToggle()
    end
end)

S.status = "Ready"
