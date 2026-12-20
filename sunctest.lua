--!nonstrict
-- sUNC Console Checker
-- Checks every API actively tested by sUNC (list taken from docs.sunc.io)
-- and prints PASS/FAIL for each one plus a final score to the console.
--
-- Run inside an executor: paste into the console or drop it in your autoexec folder.
-- Running it as a plain game LocalScript (no executor) will just report everything
-- as missing, because the executor globals won't exist there.

local checks = {
	{ category = "Closures", entries = {
		"checkcaller",
		"clonefunction",
		"getfunctionhash",
		"hookfunction",
		"hookmetamethod",
		"iscclosure",
		"isexecutorclosure",
		"islclosure",
		"loadstring",
		"newcclosure",
		"restorefunction",
	}},
	{ category = "Debug", entries = {
		"debug.getconstant",
		"debug.getconstants",
		"debug.getproto",
		"debug.getprotos",
		"debug.getstack",
		"debug.getupvalue",
		"debug.getupvalues",
		"debug.setconstant",
		"debug.setstack",
		"debug.setupvalue",
	}},
	{ category = "Drawing", entries = {
		"Drawing.new",
		"cleardrawcache",
		"getrenderproperty",
		"isrenderobj",
		"setrenderproperty",
	}},
	{ category = "Encoding", entries = {
		"base64decode",
		"base64encode",
		"lz4compress",
		"lz4decompress",
	}},
	{ category = "Environment", entries = {
		"filtergc",
		"getgc",
		"getgenv",
		"getreg",
		"getrenv",
	}},
	{ category = "Filesystem", entries = {
		"appendfile",
		"delfile",
		"delfolder",
		"getcustomasset",
		"isfile",
		"isfolder",
		"listfiles",
		"loadfile",
		"makefolder",
		"readfile",
		"writefile",
	}},
	{ category = "Instances", entries = {
		"cloneref",
		"compareinstances",
		"fireclickdetector",
		"fireproximityprompt",
		"firetouchinterest",
		"getcallbackvalue",
		"gethui",
		"getinstances",
		"getnilinstances",
	}},
	{ category = "Metatable", entries = {
		"getnamecallmethod",
		"getrawmetatable",
		"isreadonly",
		"setrawmetatable",
		"setreadonly",
	}},
	{ category = "Miscellaneous", entries = {
		"identifyexecutor",
		"request",
	}},
	{ category = "Reflection", entries = {
		"gethiddenproperty",
		"getthreadidentity",
		"isscriptable",
		"sethiddenproperty",
		"setscriptable",
		"setthreadidentity",
	}},
	{ category = "Scripts", entries = {
		"getcallingscript",
		"getloadedmodules",
		"getrunningscripts",
		"getscriptbytecode",
		"getscriptclosure",
		"getscriptfromthread",
		"getscripthash",
		"getscripts",
		"getsenv",
	}},
	{ category = "Signals", entries = {
		"firesignal",
		"getconnections",
		"replicatesignal",
	}},
	{ category = "WebSocket", entries = {
		"WebSocket.connect",
	}},
}

-- Collect every environment the executor may hide globals in.
local envs = {}
local seenEnvs = {}

local function addEnv(env)
	if typeof(env) ~= "table" or seenEnvs[env] then
		return
	end
	seenEnvs[env] = true
	table.insert(envs, env)
end

if getfenv then
	local ok, env = pcall(getfenv, 0)
	if ok then
		addEnv(env)
	end
	ok, env = pcall(getfenv)
	if ok then
		addEnv(env)
	end
end

if getgenv then
	local ok, env = pcall(getgenv)
	if ok then
		addEnv(env)
	end
end

addEnv(_G)

-- Safe index so a hostile metatable or missing field never kills the run.
local function index(obj, key)
	local ok, value = pcall(function()
		return obj[key]
	end)
	if ok then
		return value
	end
	return nil
end

-- Resolves both plain globals ("request") and dotted paths ("debug.getconstant").
local function resolve(path)
	local parts = {}
	for part in path:gmatch("[^%.]+") do
		table.insert(parts, part)
	end

	for _, env in ipairs(envs) do
		local value = env
		for _, part in ipairs(parts) do
			local kind = typeof(value)
			if kind ~= "table" and kind ~= "userdata" then
				value = nil
				break
			end
			value = index(value, part)
		end
		if value ~= nil then
			return value
		end
	end

	return nil
end

-- Header: show who we are testing.
local executorName, executorVersion = "unknown", ""
if type(identifyexecutor) == "function" then
	local ok, name, version = pcall(identifyexecutor)
	if ok then
		executorName = tostring(name or "unknown")
		executorVersion = version and (" " .. tostring(version)) or ""
	end
end

local total = 0
for _, group in ipairs(checks) do
	total += #group.entries
end

print(("=== sUNC check: %s%s | %d APIs ==="):format(executorName, executorVersion, total))

local passed = 0
local failed = 0
local failedNames = {}

for _, group in ipairs(checks) do
	print(("-- %s --"):format(group.category))
	for _, path in ipairs(group.entries) do
		local value = resolve(path)
		local kind = typeof(value)

		if kind == "function" then
			passed += 1
			print(("[PASS] %s"):format(path))
		else
			failed += 1
			table.insert(failedNames, path)
			if value == nil then
				warn(("[FAIL] %s -- missing"):format(path))
			else
				warn(("[FAIL] %s -- expected function, got %s"):format(path, kind))
			end
		end
	end
end

local percent = total > 0 and (passed / total * 100) or 0
print(("=== sUNC result: %d/%d (%.1f%%) ==="):format(passed, total, percent))

if #failedNames > 0 then
	print(("Missing/invalid (%d): %s"):format(failed, table.concat(failedNames, ", ")))
end
