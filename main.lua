if shared.EnhancementAuthed ~= true then
	return warn("[enhancement] main.lua only runs through init.lua with a valid key")
end

local BEDWARS_GAME_ID = 2619619496
local DIRECTORY = shared.enhancementdev and "enhancementdev" or "enhancement"

local queueOnTeleport = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)

if game.GameId ~= BEDWARS_GAME_ID then
	return warn("[enhancement] only BedWars is supported")
end

if shared.vape then
	pcall(function()
		shared.vape:Uninject()
	end)

	shared.vape = nil
end

if queueOnTeleport and not shared.EnhanceTeleportQueued then
	shared.EnhanceTeleportQueued = true

	local script = `loadstring(readfile("{DIRECTORY}/init.lua"), "init")()`
	if shared.enhancementdev then
		script = `shared.enhancementdev = true\n{script}`
	end

	pcall(queueOnTeleport, script)
end

loadstring(readfile(`{DIRECTORY}/games/bedwars.luau`), "bedwars")()
