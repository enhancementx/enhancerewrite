-- Check for table that is shared between executions.
if not shared then
	return warn("No shared, no script.")
end

if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- Constants.
local REPO_OWNER = "enhancementx"
local REPO_NAME = "enhancerewrite"
local REPO_BRANCH = "main"
local DIRECTORY = shared.enhancementdev and "enhancementdev" or "enhancement"
local TREE_URL = `https://api.github.com/repos/{REPO_OWNER}/{REPO_NAME}/git/trees/{REPO_BRANCH}?recursive=1`
local RAW_URL = `https://raw.githubusercontent.com/{REPO_OWNER}/{REPO_NAME}/{REPO_BRANCH}/`
local IGNORED_FILES = { ["upload.bat"] = true, ["README.md"] = true, [".gitignore"] = true }

-- Services.
local cloneRef = cloneref or function(reference)
	return reference
end
local httpService = cloneRef(game:GetService("HttpService"))

---Send a GET request and return the body on success.
---@param url string
---@return string?
local function httpGet(url)
	local success, response = pcall(request, { Url = url, Method = "GET" })
	if not success or type(response) ~= "table" or response.StatusCode ~= 200 then
		return nil
	end

	return response.Body
end

---Create every missing folder leading up to a file path.
---@param path string
local function ensureFolders(path)
	local current = ""

	for segment in path:gmatch("([^/]+)/") do
		current = current == "" and segment or `{current}/{segment}`

		if not isfolder(current) then
			makefolder(current)
		end
	end
end

---Fetch the repository file list.
---@return table?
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

---Download a single repository file into the local directory.
---@param path string
---@return boolean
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

---Download every file in the tree, skipping user data that already exists.
---@param tree table
---@param newUser boolean
---@return boolean
local function downloadAssets(tree, newUser)
	local pending, failed = 0, 0

	for _, entry in tree.tree do
		if entry.type ~= "blob" or IGNORED_FILES[entry.path] then
			continue
		end

		-- Keep the user's own profiles and GUI settings.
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

---Update the local files when the repository has changed.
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

updateFiles()

if not isfile(`{DIRECTORY}/main.lua`) then
	return warn("[enhancement] main.lua is missing, check your connection and run again")
end

return loadstring(readfile(`{DIRECTORY}/main.lua`), "main")()
