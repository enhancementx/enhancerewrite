if not shared then
	return warn("No shared, no script.")
end

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local REPO_OWNER = "enhancementx"
local REPO_NAME = "enhancerewrite"
local REPO_BRANCH = "main"
local DIRECTORY = shared.enhancementdev and "enhancementdev" or "enhancement"
local TREE_URL = `https://api.github.com/repos/{REPO_OWNER}/{REPO_NAME}/git/trees/{REPO_BRANCH}?recursive=1`
local RAW_URL = `https://raw.githubusercontent.com/{REPO_OWNER}/{REPO_NAME}/{REPO_BRANCH}/`
local IGNORED_FILES = { ["upload.bat"] = true, ["README.md"] = true, [".gitignore"] = true }
local AUTH_URL = "https://keyauth.weikauth.workers.dev/auth"
local AUTH_GAME = "bedwars"

local cloneRef = cloneref or function(reference)
	return reference
end
local httpService = cloneRef(game:GetService("HttpService"))
local analyticsService = cloneRef(game:GetService("RbxAnalyticsService"))

local function trimValue(value)
	if type(value) ~= "string" then
		return nil
	end

	local trimmed = value:match("^%s*(.-)%s*$")
	return trimmed ~= "" and trimmed or nil
end

local function findKey()
	local env = (getgenv and getgenv()) or _G
	local saved = `{DIRECTORY}/key.txt`
	local savedKey = isfile(saved) and trimValue(readfile(saved)) or nil

	return trimValue(env.script_key)
		or trimValue(env.EnhancementKey)
		or trimValue(env.EnhancementV4Key)
		or trimValue(_G.script_key)
		or trimValue(shared.script_key)
		or trimValue(shared.EnhancementKey)
		or trimValue(shared.EnhancementV4Key)
		or savedKey
end

local function getHwid()
	if type(gethwid) == "function" then
		local ok, id = pcall(gethwid)
		if ok and id ~= nil and tostring(id) ~= "" then
			return tostring(id)
		end
	end

	local ok, id = pcall(function()
		return analyticsService:GetClientId()
	end)
	if ok and id ~= nil and tostring(id) ~= "" then
		return tostring(id)
	end

	return nil
end

local function checkKey(key)
	local requestFunction = request or http_request or (syn and syn.request)
	if type(requestFunction) ~= "function" then
		return false, "executor has no request function"
	end

	local hwid = getHwid()
	if not hwid then
		return false, "could not obtain a hardware/client id"
	end

	local encoded, body = pcall(httpService.JSONEncode, httpService, { key = key, hwid = hwid, game = AUTH_GAME })
	if not encoded then
		return false, "could not encode the authentication request"
	end

	local sent, response = pcall(requestFunction, {
		Url = AUTH_URL,
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = body,
	})
	if not sent or type(response) ~= "table" or type(response.Body) ~= "string" then
		return false, "auth server unreachable"
	end

	local decoded, data = pcall(httpService.JSONDecode, httpService, response.Body)
	if not decoded or type(data) ~= "table" then
		return false, "auth returned an invalid response (HTTP " .. tostring(response.StatusCode) .. ")"
	end

	if data.success then
		return true
	end

	return false, tostring(data.message or "unknown reason")
end

local scriptKey = findKey()
if not scriptKey then
	return warn("[enhancement] No key. Set script_key first, then run it again.")
end

local keyOk, keyMessage = checkKey(scriptKey)
if not keyOk then
	return warn("[enhancement] Key check failed: " .. tostring(keyMessage))
end

if not isfolder(DIRECTORY) then
	makefolder(DIRECTORY)
end
pcall(writefile, `{DIRECTORY}/key.txt`, scriptKey)

shared.EnhancementAuthed = true

local function ensureFolders(path)
	local current = ""

	for segment in path:gmatch("([^/]+)/") do
		current = current == "" and segment or `{current}/{segment}`

		if not isfolder(current) then
			makefolder(current)
		end
	end
end

local function httpGet(url)
	local requestFunction = request or http_request or (syn and syn.request)
	local success, response = pcall(requestFunction, { Url = url, Method = "GET" })
	if not success or type(response) ~= "table" or response.StatusCode ~= 200 then
		return nil
	end

	return response.Body
end

local function fetchTree()
	local body = httpGet(TREE_URL)
	if not body then
		return nil
	end

	local success, tree = pcall(httpService.JSONDecode, httpService, body)
	if not success or type(tree) ~= "table" or not tree.sha or not tree.tree then
		return nil
	end

	return tree
end

local function downloadFile(path)
	local body = httpGet(RAW_URL .. path)
	if not body then
		return false
	end

	local localPath = `{DIRECTORY}/{path}`
	ensureFolders(localPath)

	if not isfile(localPath) or readfile(localPath) ~= body then
		writefile(localPath, body)
	end

	return true
end

local function downloadAssets(tree, newUser)
	local pending, failed = 0, 0

	for _, entry in tree.tree do
		if entry.type ~= "blob" or IGNORED_FILES[entry.path] then
			continue
		end

		if not newUser and entry.path:find("^dropdown/profiles/") then
			continue
		end

		if entry.path:find("^dropdown/") and isfile(`{DIRECTORY}/{entry.path}`) then
			continue
		end

		pending += 1

		task.spawn(function()
			if not downloadFile(entry.path) then
				failed += 1
			end

			pending -= 1
		end)
	end

	while pending > 0 do
		task.wait()
	end

	return failed == 0
end

local function updateFiles()
	if not isfolder(DIRECTORY) then
		makefolder(DIRECTORY)
	end

	local tree = fetchTree()
	if not tree then
		return warn("[enhancement] could not reach GitHub, using local files")
	end

	local commitPath = `{DIRECTORY}/commit.txt`
	local newUser = not isfile(commitPath) or not isfile(`{DIRECTORY}/main.lua`)
	if not newUser and readfile(commitPath) == tree.sha then
		return
	end

	if downloadAssets(tree, newUser) then
		writefile(commitPath, tree.sha)
		return warn(`[enhancement] updated to {tree.sha:sub(1, 7)}`)
	end

	warn("[enhancement] some files failed to download")
end

if isfile(`{DIRECTORY}/main.lua`) and isfile(`{DIRECTORY}/games/bedwars.luau`) then
	task.spawn(updateFiles)
else
	updateFiles()
end

if not isfile(`{DIRECTORY}/main.lua`) then
	return warn("[enhancement] main.lua is missing, check your connection and run again")
end

return loadstring(readfile(`{DIRECTORY}/main.lua`), "main")()
