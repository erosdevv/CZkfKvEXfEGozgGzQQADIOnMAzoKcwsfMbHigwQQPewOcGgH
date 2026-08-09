-- combat.lua
-- Heal, trainer/auto-move, prompts, camera hooks, servers.
_G.F.ensureP = function()
	if type(_G._p) ~= "table" then
		_G._findPFailedAt = nil
		local ok, found = pcall(_G.F.findP)
		_G._p = ok and found or nil
	end

	return type(_G._p) == "table"
end

_G.F.pdsTryGetAny = function(actionSpecs)
	if not _G.F.ensureP() then
		return false, "Hook is not ready."
	end

	local network = _G.F.safeTableGet(_G._p, "Network")
	local getMethod = type(network) == "table" and _G.F.safeTableGet(network, "get") or nil
	if type(getMethod) ~= "function" then
		return false, "Network.get is not ready."
	end

	local lastErr = nil
	for _, spec in ipairs(actionSpecs or {}) do
		local actionName = spec[1]
		local args = spec.args or {}
		local ok, result = pcall(function()
			return getMethod(network, "PDS", actionName, unpack(args))
		end)

		if ok and result ~= false and result ~= nil then
			return true, result, actionName
		end

		lastErr = ok and tostring(result) or tostring(result)
	end

	return false, lastErr or "No PDS action succeeded."
end

-- Jack-style direct Network:get helpers (heal uses "heal", not "PDS").
_G.F.networkGet = function(actionName, ...)
	if not _G.F.ensureP() then
		return false, "Hook is not ready."
	end

	local args = { ... }
	local network = _G.F.safeTableGet(_G._p, "Network")
	local getMethod = type(network) == "table" and _G.F.safeTableGet(network, "get") or nil
	if type(getMethod) ~= "function" then
		return false, "Network.get is not ready."
	end

	local ok, result = pcall(function()
		return getMethod(network, actionName, unpack(args))
	end)
	return ok, result
end

_G.F.isPartyFullHealth = function()
	local ok, result = _G.F.networkGet("PDS", "areFullHealth")
	return ok and result == true
end

-- Jack calls Utilities as plain functions: Utilities.FadeOut(1), not :FadeOut(1).
_G.F.callUtilities = function(methodName, ...)
	local utilities = type(_G._p) == "table" and _G.F.safeTableGet(_G._p, "Utilities") or nil
	if type(utilities) ~= "table" then
		return false
	end
	local fn = utilities[methodName]
	if type(fn) ~= "function" then
		return false
	end
	local args = { ... }
	local ok = pcall(function()
		fn(unpack(args))
	end)
	if ok then
		return true
	end
	ok = pcall(function()
		fn(utilities, unpack(args))
	end)
	return ok
end

_G.F.jackClearStuckIndoors = function(chunk)
	local currentChunk = chunk
	if type(currentChunk) ~= "table" then
		local dataManager = _G.F.safeTableGet(_G._p, "DataManager")
		currentChunk = type(dataManager) == "table" and _G.F.safeTableGet(dataManager, "currentChunk") or nil
	end
	if type(currentChunk) ~= "table" or currentChunk.indoors ~= true then
		return false
	end

	-- Failed HealthCenter getRoom can leave indoors=true and block every heal.
	currentChunk.indoors = false
	local roomStack = currentChunk.roomStack
	if type(roomStack) == "table" then
		for i = #roomStack, 1, -1 do
			roomStack[i] = nil
		end
	end

	local masterControl = _G.F.safeTableGet(_G._p, "MasterControl")
	if type(masterControl) == "table" and type(masterControl.SetIndoors) == "function" then
		pcall(function()
			masterControl:SetIndoors(false)
		end)
	end
	if type(currentChunk.unbindIndoorCam) == "function" then
		pcall(function()
			currentChunk:unbindIndoorCam()
		end)
	end

	return true
end

_G.F.jackForceHealControls = function()
	pcall(_G.F.ensureWalkEnabled)
	if type(_G.F.jackSoftAdvanceTrainerChat) == "function" then
		pcall(_G.F.jackSoftAdvanceTrainerChat)
	end
	pcall(_G.F.jackClearStuckIndoors)
end

_G.F.jackIsInActiveBattle = function()
	-- Heal must not run mid-fight, but leftover currentBattle objects with
	-- done/ended unset (or done=true without ended) used to block forever.
	local battle = nil
	if type(_G.F.jackGetBattle) == "function" then
		local okBattle, result = pcall(_G.F.jackGetBattle)
		if okBattle then
			battle = result
		end
	end
	if type(battle) ~= "table" and type(_G.F.getCurrentBattle) == "function" then
		local okBattle, result = pcall(_G.F.getCurrentBattle)
		if okBattle then
			battle = result
		end
	end
	if type(battle) ~= "table" then
		return false
	end

	local ended = false
	local done = false
	pcall(function()
		ended = battle.ended == true
		done = battle.done == true
	end)
	if ended or done then
		return false
	end

	-- Prefer battle markers over PlayerGui scans. Instance Gui walks can throw
	-- "lacking capability Plugin" on some executors / threads.
	if type(_G.F.isRealBattle) == "function" then
		local okReal, isReal = pcall(_G.F.isRealBattle, battle)
		if okReal and isReal then
			return true
		end
	end

	local hasGui = false
	if type(_G.F.jackHasBattleGuiInstance) == "function" then
		local okGui, gui = pcall(_G.F.jackHasBattleGuiInstance)
		hasGui = okGui and gui ~= nil
	end
	return hasGui
end

_G.F.jackAutoHealBlockReason = function()
	if not _G.F.ensureP() then
		return "Hook is not ready."
	end
	if _G.jackOutdoorHealRunning then
		return "Outdoor heal in progress."
	end
	if _G.F.jackIsInActiveBattle() then
		return "In battle."
	end
	if _G.F.jackIsLoomianCareDisabled() then
		return "Loomian Care disabled controls."
	end

	local masterControl = _G.F.safeTableGet(_G._p, "MasterControl")
	if type(masterControl) == "table" and masterControl.WalkEnabled == false then
		return "WalkEnabled is false."
	end

	local menu = _G.F.safeTableGet(_G._p, "Menu")
	if type(menu) == "table" and menu.enabled == false then
		return "Menu.enabled is false."
	end

	local currentChunk = _G.F.safeTableGet(_G._p, "DataManager")
	currentChunk = type(currentChunk) == "table" and _G.F.safeTableGet(currentChunk, "currentChunk") or nil
	if type(currentChunk) == "table" and currentChunk.indoors then
		return "chunk.indoors is true."
	end

	return nil
end

_G.F.runAutoHealOnce = function(force)
	if not _G.F.ensureP() then
		return false, "Hook is not ready."
	end

	if not force and _G.F.isPartyFullHealth() then
		return true, "Party already at full health."
	end

	-- UI ticks during an outdoor blackout heal; don't fail the gate noisily.
	if _G.jackOutdoorHealRunning then
		return true, "Outdoor heal in progress."
	end

	-- Always clear leftover Walk/Menu/indoors locks before Jack's can-heal gate.
	-- Prior failed outdoor heals (and rematch dialogue) can leave these stuck.
	_G.F.jackForceHealControls()

	local trainerSelected = type(_G.jackAutoBattle) == "table"
		and _G.jackAutoBattle.Trainer
		and _G.jackAutoBattle.Trainer ~= "Disabled"

	if not force and not _G.F.jackCanAutoHealNow() then
		_G.F.jackForceHealControls()
		if not _G.F.jackCanAutoHealNow() then
			return false, _G.F.jackAutoHealBlockReason() or "Auto heal conditions are not met."
		end
	end

	local dataManager = _G.F.safeTableGet(_G._p, "DataManager")
	local currentChunk = type(dataManager) == "table" and _G.F.safeTableGet(dataManager, "currentChunk") or nil
	local chunkData = type(currentChunk) == "table" and _G.F.safeTableGet(currentChunk, "data") or nil
	local regionData = type(currentChunk) == "table" and _G.F.safeTableGet(currentChunk, "regionData") or nil
	local blackOutTo = type(regionData) == "table" and regionData.BlackOutTo or nil
	if not blackOutTo and type(chunkData) == "table" then
		blackOutTo = chunkData.blackOutTo
	end

	-- Jack Auto Heal[Outdoor Only]:
	--   HasOutsideHealers + blackOutTo -> HealthCenter blackout heal
	--   else -> Network:get("heal", nil, "HealMachine1")
	local canOutdoorHeal = (not force)
		and (not trainerSelected)
		and type(chunkData) == "table"
		and chunkData.HasOutsideHealers
		and blackOutTo ~= nil

	if canOutdoorHeal then
		if not _G.jackOutdoorHealRunning then
			_G.jackOutdoorHealRunning = true
			task.spawn(function()
				local ok, err = pcall(_G.F.jackPerformOutdoorHeal)
				_G.jackOutdoorHealRunning = false
				_G.F.jackForceHealControls()
				if not ok then
					warn("[Auto Heal] " .. tostring(err))
				elseif err == false then
					warn("[Auto Heal] Outdoor heal failed.")
				end
			end)
		end
		return true, "Outdoor heal started."
	end

	local ok, result = _G.F.networkGet("heal", nil, "HealMachine1")
	_G.F.jackForceHealControls()
	if ok and result ~= false then
		return true, result
	end

	return false, tostring(result or "Heal request failed.")
end

_G.F.jackIsLoomianCareDisabled = function()
	local objectiveManager = _G.F.safeTableGet(_G._p, "ObjectiveManager")
	if type(objectiveManager) ~= "table" then
		return false
	end

	local disabledBy = objectiveManager.disabledBy
	if disabledBy == "LoomianCare" then
		return true
	end

	if type(disabledBy) == "table" and disabledBy.LoomianCare then
		return true
	end

	return false
end

_G.F.jackCanAutoHealNow = function()
	return _G.F.jackAutoHealBlockReason() == nil
end

_G.F.jackAnnounceAutoHeal = function()
	local chat = _G.F.safeTableGet(_G._p, "NPCChat")
	if type(chat) ~= "table" or type(chat.Say) ~= "function" then
		return
	end

	pcall(function()
		chat:Say("[ma][LLSPLOIT]Auto healing...")
	end)
end

-- Port of Jacks_dis.lua func_926e4a4e outdoor branch.
_G.F.jackPerformOutdoorHeal = function()
	if not _G.F.ensureP() then
		return false
	end

	local dataManager = _G.F.safeTableGet(_G._p, "DataManager")
	local currentChunk = type(dataManager) == "table" and _G.F.safeTableGet(dataManager, "currentChunk") or nil
	if type(currentChunk) ~= "table" then
		return false
	end

	local regionData = _G.F.safeTableGet(currentChunk, "regionData")
	local blackOutTo = type(regionData) == "table" and regionData.BlackOutTo or nil
	if not blackOutTo then
		local chunkData = _G.F.safeTableGet(currentChunk, "data")
		blackOutTo = type(chunkData) == "table" and chunkData.blackOutTo or nil
	end

	if not blackOutTo then
		local ok, result = _G.F.networkGet("heal", nil, "HealMachine1")
		return ok and result ~= false
	end

	local originalChunkId = currentChunk.id
	local savedCFrame = nil
	local character = _G.Player and (_G.Player.Character or _G.Player.character)
	local root = character and (character.PrimaryPart or character:FindFirstChild("HumanoidRootPart"))
	if root then
		savedCFrame = root.CFrame
	end

	local function restoreAfterHeal()
		pcall(_G.F.jackClearStuckIndoors)

		local menu = _G.F.safeTableGet(_G._p, "Menu")
		if type(menu) == "table" and type(menu.enable) == "function" then
			pcall(function()
				menu:enable()
			end)
		end

		local chat = _G.F.safeTableGet(_G._p, "NPCChat")
		if type(chat) == "table" and type(chat.manualAdvance) == "function" then
			pcall(function()
				chat:manualAdvance()
			end)
		end

		_G.F.callUtilities("FadeIn", 1)

		local masterControl = _G.F.safeTableGet(_G._p, "MasterControl")
		if type(masterControl) == "table" then
			masterControl.WalkEnabled = true
			pcall(function()
				if type(masterControl.SetIndoors) == "function" then
					masterControl:SetIndoors(false)
				end
			end)
		end
		pcall(_G.F.ensureWalkEnabled)
		pcall(_G.F.jackClearStuckIndoors)
	end

	local ok, err = pcall(function()
		local masterControl = _G.F.safeTableGet(_G._p, "MasterControl")
		if type(masterControl) == "table" then
			masterControl.WalkEnabled = false
		end

		local menu = _G.F.safeTableGet(_G._p, "Menu")
		if type(menu) == "table" then
			pcall(function()
				if type(menu.disable) == "function" then
					menu:disable()
				end
				if type(menu.fastClose) == "function" then
					menu:fastClose(3)
				end
			end)
		end

		_G.F.callUtilities("FadeOut", 1)
		task.spawn(_G.F.jackAnnounceAutoHeal)
		_G.F.callUtilities("TeleportToSpawnBox")

		if type(currentChunk.unbindIndoorCam) == "function" then
			pcall(function()
				currentChunk:unbindIndoorCam()
			end)
		end
		if type(currentChunk.destroy) == "function" then
			pcall(function()
				currentChunk:destroy()
			end)
		end

		-- Jack waits 2s after destroy before loading the blackout chunk.
		task.wait(2)

		dataManager = _G.F.safeTableGet(_G._p, "DataManager")
		if type(dataManager) ~= "table" or type(dataManager.loadChunk) ~= "function" then
			error("DataManager.loadChunk is not ready.", 0)
		end

		local okLoad, loaded = pcall(function()
			return dataManager:loadChunk(blackOutTo)
		end)
		if okLoad and type(loaded) == "table" then
			currentChunk = loaded
		else
			currentChunk = dataManager.currentChunk
		end
		if type(currentChunk) ~= "table" then
			error("Heal chunk failed to load.", 0)
		end

		local door = type(currentChunk.getDoor) == "function" and currentChunk:getDoor("HealthCenter") or nil
		local room = nil
		if type(currentChunk.getRoom) == "function" then
			local okRoom, roomOrErr = pcall(function()
				return currentChunk:getRoom("HealthCenter", door, 1)
			end)
			if okRoom then
				room = roomOrErr
			else
				warn("[Auto Heal] getRoom failed: " .. tostring(roomOrErr))
			end
		end

		task.wait()
		local okHealer, healerId = _G.F.networkGet("getHealer", "HealthCenter")
		if not okHealer or not healerId then
			task.wait()
			okHealer, healerId = _G.F.networkGet("getHealer", "HealthCenter")
		end

		if okHealer and healerId then
			_G.F.networkGet("heal", "HealthCenter", healerId)
		else
			_G.F.networkGet("heal", nil, "HealMachine1")
		end

		if type(room) == "table" and type(room.Destroy) == "function" then
			pcall(function()
				room:Destroy()
			end)
		elseif typeof(room) == "Instance" then
			pcall(function()
				room:Destroy()
			end)
		end
		pcall(_G.F.jackClearStuckIndoors, currentChunk)

		if originalChunkId then
			if type(currentChunk.destroy) == "function" then
				pcall(function()
					currentChunk:destroy()
				end)
			end

			dataManager = _G.F.safeTableGet(_G._p, "DataManager")
			if type(dataManager) == "table" and type(dataManager.loadChunk) == "function" then
				pcall(function()
					dataManager:loadChunk(originalChunkId)
				end)
			end

			if savedCFrame then
				_G.F.callUtilities("Teleport", savedCFrame)
			end
		end
	end)

	-- Always restore Menu / walk / fade like Jack's tail (even on failure).
	restoreAfterHeal()
	_G.jackOutdoorHealRunning = false

	if not ok then
		warn("[Auto Heal] " .. tostring(err))
		return false
	end

	return true
end

_G.jackAutoBattle = _G.jackAutoBattle or { Move = "Disabled", Trainer = "Disabled" }
_G.jackSyncingDropdownUi = false
_G.jackLastTrainerListSignature = ""
-- Concrete catalog for the current chunk, keyed by #Battle id string.
-- Each entry: { id, name, label, rematch, trainer, npc, live }
_G.jackBattleableTrainers = _G.jackBattleableTrainers or {}
_G.jackTrainerById = _G.jackTrainerById or {}
_G.jackTrainerDropdownOptions = _G.jackTrainerDropdownOptions or { "Disabled" }
-- Legacy aliases kept so older hooks / dumps don't nil-index.
_G.jackTrainerList = _G.jackTrainerList or {}
_G.jackTrainerConfigs = _G.jackTrainerConfigs or {}
_G.jackTrainerBattleKeys = _G.jackTrainerBattleKeys or {}
_G.jackBattleLoopsStarted = _G.jackBattleLoopsStarted or false
_G.jackLastTrainerFailReason = _G.jackLastTrainerFailReason or nil
_G.jackLastTrainerFailNoticeAt = _G.jackLastTrainerFailNoticeAt or 0
_G.jackLastTrainerCatalogChunkId = _G.jackLastTrainerCatalogChunkId or nil
_G.jackTrainerWalkMenuGateAt = _G.jackTrainerWalkMenuGateAt or 0

-- Trainer start state machine.
-- phase: idle | healing | starting | awaiting_battle | in_battle | cooldown
_G.jackTrainerRuntime = _G.jackTrainerRuntime or {
	phase = "idle",
	battleId = nil,
	phaseAt = 0,
	cooldownUntil = 0,
	lastStatus = nil,
}

-- Legacy pending flag kept in sync for older callers / chat guards.
_G.jackTrainerStartPending = _G.jackTrainerStartPending or false
_G.jackTrainerStartAt = _G.jackTrainerStartAt or 0

_G.F.jackGetBattle = function()
	if not _G.F.ensureP() then
		return nil
	end

	local battleModule = _G.F.safeTableGet(_G._p, "Battle")
	local battle = type(battleModule) == "table" and _G.F.safeTableGet(battleModule, "currentBattle") or nil
	if type(battle) == "table" and battle.ended ~= true and battle.done ~= true then
		return battle
	end

	battle = _G.F.getCurrentBattle()
	if type(battle) == "table" and (battle.ended == true or battle.done == true) then
		return nil
	end

	return battle
end

_G.F.jackHasBattleGuiInstance = function()
	local ok, gui = pcall(function()
		local player = _G.Player
		local playerGui = player and player:FindFirstChildOfClass("PlayerGui") or nil
		local mainGui = playerGui and playerGui:FindFirstChild("MainGui") or nil
		return mainGui and mainGui:FindFirstChild("BattleGui", true) or nil
	end)
	if ok then
		return gui
	end
	return nil
end

_G.F.jackGetTrainerRuntime = function()
	local rt = _G.jackTrainerRuntime
	if type(rt) ~= "table" then
		rt = {
			phase = "idle",
			battleId = nil,
			phaseAt = 0,
			cooldownUntil = 0,
			lastStatus = nil,
		}
		_G.jackTrainerRuntime = rt
	end
	return rt
end

_G.F.jackSetTrainerPhase = function(phase, status)
	local rt = _G.F.jackGetTrainerRuntime()
	local prev = rt.phase
	rt.phase = phase or "idle"
	rt.phaseAt = os.clock()
	if status ~= nil then
		rt.lastStatus = status
	end
	if phase == "starting" then
		-- Snapshot leftover BattleGui so post-fight UI cannot fake "in_battle".
		rt.hadGuiAtStart = _G.F.jackHasBattleGuiInstance() ~= nil
		rt.sawBattleObject = false
	elseif phase == "idle" or phase == "cooldown" then
		rt.hadGuiAtStart = false
	end
	local pending = (rt.phase == "starting" or rt.phase == "awaiting_battle")
	_G.jackTrainerStartPending = pending
	if pending and (prev ~= "starting" and prev ~= "awaiting_battle") then
		_G.jackTrainerStartAt = rt.phaseAt
	elseif not pending then
		_G.jackTrainerStartAt = 0
	end
end

_G.F.jackTrainerPhaseAge = function()
	local rt = _G.F.jackGetTrainerRuntime()
	return os.clock() - (tonumber(rt.phaseAt) or 0)
end

_G.F.jackIsTrainerStartBusy = function()
	if _G.jackTrainerStartInFlight then
		return true
	end
	if _G.F.jackGetBattle() then
		return true
	end

	local rt = _G.F.jackGetTrainerRuntime()
	local phase = rt.phase
	-- Do not treat leftover BattleGui alone as busy — that caused ~10s gaps
	-- between rematch fights while the previous GUI tore down.
	if phase == "starting" or phase == "awaiting_battle" or phase == "healing" then
		return true
	end
	if phase == "in_battle" then
		return true
	end

	-- Legacy pending latch with hard timeout escape.
	if _G.jackTrainerStartPending then
		local age = os.clock() - (tonumber(_G.jackTrainerStartAt) or 0)
		if age < 8.0 then
			return true
		end
		_G.F.jackSetTrainerPhase("idle", "start_timeout")
	end
	return false
end

_G.F.jackMarkTrainerStartPending = function()
	_G.F.jackSetTrainerPhase("starting", "starting")
end

_G.F.jackClearTrainerStartPending = function()
	local rt = _G.F.jackGetTrainerRuntime()
	if rt.phase == "starting" or rt.phase == "awaiting_battle" or rt.phase == "healing" then
		_G.F.jackSetTrainerPhase("idle", nil)
	else
		_G.jackTrainerStartPending = false
		_G.jackTrainerStartAt = 0
	end
end

_G.F.jackCanStartTrainerBattle = function()
	if _G.jackOutdoorHealRunning then
		return false
	end

	if _G.autoHealEnabled then
		if _G.F.isPartyFullHealth() then
			return true
		end
		return false
	end

	return true
end

_G.F.jackEnsureReadyForTrainer = function()
	-- When farming a trainer with Auto Heal, heal immediately once the party
	-- is not full HP rather than waiting on the heal slider delay.
	if not _G.autoHealEnabled then
		return true, nil
	end
	if _G.F.isPartyFullHealth() then
		return true, nil
	end
	if _G.jackOutdoorHealRunning then
		return false, "healing"
	end

	pcall(_G.F.ensureWalkEnabled)
	pcall(_G.F.jackSoftAdvanceTrainerChat)
	_G.F.jackSetTrainerPhase("healing", "healing")
	local ok, reason = _G.F.runAutoHealOnce(false)
	if ok then
		-- Network heal is synchronous. If the party is already full, continue.
		if _G.F.isPartyFullHealth() then
			_G.F.jackSetTrainerPhase("idle", "healed")
			return true, nil
		end
		return false, "healing"
	end
	_G.F.jackSetTrainerPhase("idle", reason or "heal_failed")
	return false, reason or "heal_failed"
end

_G.F.jackReportTrainerFail = function(reason)
	if type(reason) ~= "string" or reason == "" then
		return
	end

	_G.jackLastTrainerFailReason = reason
	local rt = _G.F.jackGetTrainerRuntime()
	rt.lastStatus = reason

	local now = os.clock()
	if now - (tonumber(_G.jackLastTrainerFailNoticeAt) or 0) < 6 then
		return
	end

	-- Skip noisy transient gates. Walk/Menu/npc_unloaded are rate-limited below
	-- so rematch stalls are visible instead of silent forever.
	local quiet = {
		["healing"] = true,
		["Waiting for outdoor heal."] = true,
		["Healing before next trainer."] = true,
		["start_busy"] = true,
		["Trainer start already pending."] = true,
		["cooldown"] = true,
		["chat_gate"] = true,
	}
	if quiet[reason] then
		return
	end

	local pretty = reason
	if reason == "npc_unloaded" then
		pretty = "Trainer NPC is not loaded yet."
	elseif reason == "not_in_chunk" then
		pretty = "Trainer is not in this chunk."
	elseif reason == "heal_failed" then
		pretty = "Auto Heal failed."
	elseif reason == "start_timeout" then
		pretty = "Trainer battle start timed out."
	elseif reason == "beginner" then
		pretty = "Beginner not chosen yet."
	elseif reason == "Walk is disabled." or reason == "walk_menu_gate" then
		pretty = "Walk/menu blocked — advancing chat, then retrying."
	elseif reason == "Menu is disabled." then
		pretty = "Menu blocked — advancing chat, then retrying."
	end

	_G.jackLastTrainerFailNoticeAt = now
	task.defer(function()
		pcall(function()
			_G.F.jackEnterExecutorContext()
			if _G.OrionLib and type(_G.OrionLib.MakeNotification) == "function" then
				_G.OrionLib:MakeNotification({
					Name = "Auto Trainer",
					Content = pretty,
					Time = 4,
				})
			end
		end)
	end)
end

_G.F.jackGetThreadIdentity = function()
	local identity = nil
	pcall(function()
		if type(getthreadidentity) == "function" then
			identity = getthreadidentity()
		elseif type(get_thread_identity) == "function" then
			identity = get_thread_identity()
		elseif type(getthreadcontext) == "function" then
			identity = getthreadcontext()
		elseif type(syn) == "table" and type(syn.get_thread_identity) == "function" then
			identity = syn.get_thread_identity()
		end
	end)
	return tonumber(identity)
end

_G.F.jackSetThreadIdentity = function(level)
	level = tonumber(level)
	if not level then
		return false
	end
	local ok = false
	if type(setthreadidentity) == "function" then
		ok = pcall(setthreadidentity, level) or ok
	end
	if type(set_thread_identity) == "function" then
		ok = pcall(set_thread_identity, level) or ok
	end
	if type(setthreadcontext) == "function" then
		ok = pcall(setthreadcontext, level) or ok
	end
	if type(syn) == "table" and type(syn.set_thread_identity) == "function" then
		ok = pcall(syn.set_thread_identity, level) or ok
	end
	return ok
end

-- Capture the executor identity once while still on the load thread.
do
	local current = _G.F.jackGetThreadIdentity()
	if current and current >= 3 then
		_G.jackExecutorThreadIdentity = current
	else
		_G.jackExecutorThreadIdentity = _G.jackExecutorThreadIdentity or 8
	end
end

_G.F.jackEnterGameContext = function()
	_G.F.jackSetThreadIdentity(2)
end

_G.F.jackEnterExecutorContext = function()
	local level = tonumber(_G.jackExecutorThreadIdentity) or 8
	if level < 3 then
		level = 8
	end
	_G.F.jackSetThreadIdentity(level)
end

-- Force Walk + Menu back on. Rematch leftover dialogue / post-battle fades
-- leave these false and silently block the next doTrainerBattle / heal.
_G.F.ensureWalkEnabled = function()
	if not _G.F.ensureP() then
		return false
	end

	local masterControl = _G.F.safeTableGet(_G._p, "MasterControl")
	if type(masterControl) == "table" then
		masterControl.WalkEnabled = true
		pcall(function()
			if type(masterControl.Enable) == "function" then
				masterControl:Enable()
			elseif type(masterControl.enable) == "function" then
				masterControl:enable()
			end
		end)
	end

	local menu = _G.F.safeTableGet(_G._p, "Menu")
	if type(menu) == "table" then
		pcall(function()
			if type(menu.enable) == "function" then
				menu:enable()
			end
		end)
		pcall(function()
			menu.enabled = true
		end)
	end

	return true
end

_G.F.jackIsTrainerSelected = function()
	local battleId = _G.F.jackNormalizeTrainerTarget(_G.jackAutoBattle and _G.jackAutoBattle.Trainer)
	return battleId ~= "Disabled"
end

_G.jackMoveBusy = _G.jackMoveBusy or false
_G.jackMoveBusyToken = _G.jackMoveBusyToken or 0
_G.jackLastMoveInputKey = _G.jackLastMoveInputKey or nil
_G.jackLastMoveInputBattle = _G.jackLastMoveInputBattle or nil

_G.F.jackMarkMoveBusy = function(duration)
	_G.jackMoveBusy = true
	_G.jackMoveBusyToken = (_G.jackMoveBusyToken or 0) + 1
	local token = _G.jackMoveBusyToken
	task.delay(tonumber(duration) or 0.55, function()
		if _G.jackMoveBusyToken == token then
			_G.jackMoveBusy = false
		end
	end)
end

_G.F.jackIsMoveBusy = function()
	return _G.jackMoveBusy == true or _G.jackOutdoorHealRunning == true
end

-- Key that changes each new input turn. Fast Battle can skip the non-input
-- window between our polls, so we must not rely on observing state ~= "input".
_G.F.jackGetMoveInputKey = function(battle, battleGui)
	if type(battle) ~= "table" then
		return "none"
	end

	local hp, energy, foeHp = "?", "?", "?"
	if type(battleGui) == "table" and type(battleGui.activeMonster) == "table" then
		local mon = battleGui.activeMonster
		hp = tostring(mon.hp or mon.HP or mon.currentHP or mon.health or "")
		energy = tostring(mon.energy or "")
	end

	local foe = _G.F.jackGetBattleFoe(battle, battleGui)
	if type(foe) == "table" then
		foeHp = tostring(foe.hp or foe.HP or foe.currentHP or foe.health or "")
	end

	return table.concat({
		tostring(battle.turn or battle.Turn or ""),
		tostring(battle.request or battle.Request or ""),
		hp,
		energy,
		foeHp,
	}, "|")
end

_G.F.setDropdownUiValue = function(dropdown, value)
	if type(dropdown) ~= "table" or type(dropdown.Set) ~= "function" then
		return
	end

	_G.jackSyncingDropdownUi = true
	pcall(function()
		dropdown:Set(value)
	end)
	_G.jackSyncingDropdownUi = false
end

_G.F.jackIsNpcModel = function(model)
	if model == nil then
		return false
	end
	local modelType = type(model)
	if modelType == "userdata" then
		return true
	end
	-- Some executors report Instances via typeof only.
	local ok, kind = pcall(typeof, model)
	return ok and kind == "Instance"
end

_G.F.jackNpcInWorkspace = function(npc)
	if type(npc) ~= "table" or not _G.F.jackIsNpcModel(npc.model) then
		return false
	end
	local inWorkspace = false
	pcall(function()
		inWorkspace = npc.model:IsDescendantOf(workspace)
	end)
	return inWorkspace == true
end

_G.F.jackReadNpcBattleId = function(npc)
	if type(npc) ~= "table" or not _G.F.jackIsNpcModel(npc.model) then
		return nil
	end

	local okBattle, battleValue = pcall(function()
		return npc.model:FindFirstChild("#Battle")
	end)
	if not okBattle or not battleValue then
		return nil
	end

	local okValue, value = pcall(function()
		return battleValue.Value
	end)
	if not okValue or value == nil or value == "" then
		return nil
	end

	return value
end

_G.F.jackLookupChunkBattle = function(battles, battleId)
	if type(battles) ~= "table" or battleId == nil then
		return nil
	end
	return battles[battleId] or battles[tostring(battleId)] or battles[tonumber(battleId)]
end

_G.F.jackGetCurrentChunkInfo = function()
	if not _G.F.ensureP() then
		return nil, nil, nil
	end
	local dataManager = _G.F.safeTableGet(_G._p, "DataManager")
	local currentChunk = type(dataManager) == "table" and _G.F.safeTableGet(dataManager, "currentChunk") or nil
	if type(currentChunk) ~= "table" then
		return nil, nil, nil
	end
	local battles = _G.F.safeTableGet(currentChunk, "battles")
	local chunkId = currentChunk.id or currentChunk.Id or currentChunk.name or currentChunk.Name
	return currentChunk, battles, chunkId
end

-- Normalize UI/config values down to a bare #Battle id string, or "Disabled".
-- Accepts: "", "Disabled", "43", 43, "#43 Rival", "#43 Rival (Rematch)"
_G.F.jackNormalizeTrainerTarget = function(value)
	local text = string.gsub(tostring(value or ""), "^%s*(.-)%s*$", "%1")
	if text == "" or string.lower(text) == "disabled" or text == "0" or text == "..." then
		return "Disabled"
	end

	local fromLabel = string.match(text, "^#(%S+)")
	if fromLabel and fromLabel ~= "" then
		return fromLabel
	end

	return text
end

_G.F.jackFormatTrainerOption = function(entry)
	if type(entry) ~= "table" then
		return "Disabled"
	end
	local id = tostring(entry.id or "")
	local name = tostring(entry.name or "Trainer")
	if entry.rematch then
		return string.format("#%s %s (Rematch)", id, name)
	end
	return string.format("#%s %s", id, name)
end

_G.F.jackFindTrainerOptionForId = function(battleId)
	battleId = _G.F.jackNormalizeTrainerTarget(battleId)
	if battleId == "Disabled" then
		return "Disabled"
	end

	for _, option in ipairs(_G.jackTrainerDropdownOptions or {}) do
		if option ~= "Disabled" then
			local optionId = string.match(tostring(option), "^#(%S+)")
			if optionId and tostring(optionId) == tostring(battleId) then
				return option
			end
		end
	end

	local cached = _G.jackTrainerById and _G.jackTrainerById[tostring(battleId)]
	if type(cached) == "table" and type(cached.label) == "string" then
		return cached.label
	end

	return nil
end

_G.F.getJackTrainerListSignature = function()
	local parts = {}
	for _, entry in ipairs(_G.jackBattleableTrainers or {}) do
		-- Signature is chunk-static (id/name/rematch). Live NPC presence must
		-- not thrash the dropdown when GetNPCs briefly misses.
		table.insert(parts, tostring(entry.id) .. "=" .. tostring(entry.name or "") .. (entry.rematch and ":R" or ""))
	end
	return table.concat(parts, "\31")
end

-- Map live Workspace NPCs with #Battle -> battle id string.
_G.F.jackIndexLiveTrainerNpcs = function()
	local byId = {}
	if not _G.F.ensureP() then
		return byId, false
	end

	local collectionManager = _G.F.safeTableGet(_G._p, "CollectionManager")
	if type(collectionManager) ~= "table" or type(collectionManager.GetNPCs) ~= "function" then
		return byId, false
	end

	local ok, npcs = pcall(function()
		return collectionManager:GetNPCs()
	end)
	if not ok or type(npcs) ~= "table" then
		return byId, false
	end

	local seenNpcs = {}
	for _, npc in pairs(npcs) do
		if type(npc) == "table" and not seenNpcs[npc] and _G.F.jackNpcInWorkspace(npc) then
			seenNpcs[npc] = true
			local battleId = _G.F.jackReadNpcBattleId(npc)
			if battleId ~= nil then
				local idText = tostring(battleId)
				if not byId[idText] then
					byId[idText] = npc
				end
			end
		end
	end

	return byId, true
end

-- Build the trainer catalog from currentChunk.battles (chunk-static), then
-- enrich with live NPCs when GetNPCs cooperates. Never depend on a brief NPC
-- scan succeeding for the dropdown to stay populated.
_G.F.jackCollectBattleableTrainers = function()
	local found = {}
	local currentChunk, battles, chunkId = _G.F.jackGetCurrentChunkInfo()
	if type(battles) ~= "table" or next(battles) == nil then
		return found, chunkId, false
	end

	local liveById, liveOk = _G.F.jackIndexLiveTrainerNpcs()
	local prevById = _G.jackTrainerById or {}

	local seenIds = {}
	for battleKey, trainerData in pairs(battles) do
		if type(trainerData) == "table" then
			local trainerName = trainerData.Name or trainerData.name
			if type(trainerName) == "string" and trainerName ~= "" then
				local idText = tostring(battleKey)
				if not seenIds[idText] then
					seenIds[idText] = true
					local npc = liveById[idText]
					-- Soft-keep a previously resolved NPC across brief GetNPCs misses.
					if not npc then
						local prev = prevById[idText]
						if type(prev) == "table" and _G.F.jackNpcInWorkspace(prev.npc) then
							local liveId = _G.F.jackReadNpcBattleId(prev.npc)
							if liveId ~= nil and tostring(liveId) == idText then
								npc = prev.npc
							end
						end
					end

					local entry = {
						id = idText,
						name = trainerName,
						rematch = trainerData.RematchQuestion and true or false,
						trainer = trainerData,
						npc = npc,
						live = npc ~= nil,
					}
					entry.label = _G.F.jackFormatTrainerOption(entry)
					table.insert(found, entry)
				end
			end
		end
	end

	table.sort(found, function(a, b)
		local aNum, bNum = tonumber(a.id), tonumber(b.id)
		if aNum and bNum and aNum ~= bNum then
			return aNum < bNum
		end
		if a.id ~= b.id then
			return tostring(a.id) < tostring(b.id)
		end
		return tostring(a.name) < tostring(b.name)
	end)

	return found, chunkId, liveOk
end

_G.F.jackBuildTrainerDropdownOptions = function(entries)
	local options = { "Disabled" }
	for _, entry in ipairs(entries or _G.jackBattleableTrainers or {}) do
		if type(entry) == "table" and type(entry.label) == "string" then
			table.insert(options, entry.label)
		end
	end
	return options
end

_G.F.jackApplyBattleableCatalog = function(entries)
	entries = entries or {}
	_G.jackBattleableTrainers = entries
	_G.jackTrainerById = {}
	_G.jackTrainerList = {}
	_G.jackTrainerConfigs = {}
	_G.jackTrainerBattleKeys = {}

	for _, entry in ipairs(entries) do
		local idText = tostring(entry.id)
		_G.jackTrainerById[idText] = entry
		table.insert(_G.jackTrainerList, entry.label or entry.name)
		_G.jackTrainerBattleKeys[entry.name] = idText
		_G.jackTrainerConfigs[entry.name] = {
			trainer = entry.trainer,
			opponentBaseNPC = entry.npc,
			battleKey = idText,
		}
		_G.jackTrainerConfigs[idText] = _G.jackTrainerConfigs[entry.name]
	end

	_G.jackTrainerDropdownOptions = _G.F.jackBuildTrainerDropdownOptions(entries)
	return _G.jackTrainerDropdownOptions
end

_G.F.jackSyncTrainerDropdown = function(forceValue)
	local selected = _G.F.jackNormalizeTrainerTarget(forceValue or _G.jackAutoBattle.Trainer)
	_G.jackAutoBattle.Trainer = selected
	_G.autoTrainerEnabled = selected ~= "Disabled"

	local dropdown = _G.configUi and (_G.configUi.jackTrainerDropdown or _G.configUi.jackTrainerIdTextbox)
	if type(dropdown) ~= "table" or type(dropdown.Set) ~= "function" then
		return
	end

	if selected == "Disabled" then
		_G.F.setDropdownUiValue(dropdown, "Disabled")
		return
	end

	local option = _G.F.jackFindTrainerOptionForId(selected)
	if option then
		_G.F.setDropdownUiValue(dropdown, option)
		return
	end

	-- Trainer id is saved but not in this chunk yet. Push a non-option value so
	-- Orion shows "..." without firing Callback / clearing the id.
	_G.F.setDropdownUiValue(dropdown, selected)
end

_G.F.jackRefreshTrainerDropdownUi = function()
	local dropdown = _G.configUi and _G.configUi.jackTrainerDropdown
	if type(dropdown) ~= "table" or type(dropdown.Refresh) ~= "function" then
		return
	end

	local options = _G.jackTrainerDropdownOptions or { "Disabled" }
	_G.jackSyncingDropdownUi = true
	pcall(function()
		-- Delete=true is required; Orion appends options when false and duplicates the list.
		dropdown:Refresh(options, true)
	end)
	_G.jackSyncingDropdownUi = false
	_G.F.jackSyncTrainerDropdown(_G.jackAutoBattle.Trainer)
end

-- Rebuild the chunk-static trainer list. Wipe only on chunk id change. Never
-- wipe on a brief GetNPCs/workspace miss (that caused Auto Trainer flicker).
_G.F.jackRefreshTrainerTargetFromChunk = function(forceUi)
	local entries, chunkId, liveOk = _G.F.jackCollectBattleableTrainers()
	local prevChunkId = _G.jackLastTrainerCatalogChunkId
	local chunkChanged = chunkId ~= nil and prevChunkId ~= nil and tostring(chunkId) ~= tostring(prevChunkId)

	if chunkId ~= nil then
		_G.jackLastTrainerCatalogChunkId = chunkId
	end

	-- Empty scan while still in a known chunk with battles: keep prior catalog
	-- unless the chunk itself changed or the caller forced a rebuild.
	if (not entries or #entries == 0)
		and type(_G.jackBattleableTrainers) == "table"
		and #_G.jackBattleableTrainers > 0
		and not chunkChanged
		and forceUi ~= true then
		local _, battles = _G.F.jackGetCurrentChunkInfo()
		if type(battles) == "table" and next(battles) ~= nil then
			-- Still try to re-attach live NPCs onto the existing catalog.
			if liveOk then
				local liveById = select(1, _G.F.jackIndexLiveTrainerNpcs())
				local touched = false
				for _, entry in ipairs(_G.jackBattleableTrainers) do
					local npc = liveById[tostring(entry.id)]
					if npc then
						entry.npc = npc
						entry.live = true
						touched = true
					elseif entry.npc and not _G.F.jackNpcInWorkspace(entry.npc) then
						entry.npc = nil
						entry.live = false
						touched = true
					end
				end
				if touched then
					_G.F.jackApplyBattleableCatalog(_G.jackBattleableTrainers)
				end
			end
			return _G.jackBattleableTrainers
		end
	end

	-- Chunk changed to empty / unknown: allow wipe.
	_G.F.jackApplyBattleableCatalog(entries or {})

	local signature = _G.F.getJackTrainerListSignature()
	local changed = forceUi == true or signature ~= _G.jackLastTrainerListSignature or chunkChanged
	_G.jackLastTrainerListSignature = signature

	if changed then
		_G.F.jackRefreshTrainerDropdownUi()
	end

	return entries
end

-- Legacy name kept for older callers.
_G.F.jackScanTrainerNpcs = function()
	return _G.F.jackRefreshTrainerTargetFromChunk(false)
end

_G.F.jackProcessTrainerNpc = function(npc)
	-- Legacy path: attach a single live NPC onto the chunk-static catalog entry.
	if type(npc) ~= "table" then
		return
	end
	local battleId = _G.F.jackReadNpcBattleId(npc)
	if battleId == nil then
		return
	end
	local idText = tostring(battleId)
	local _, battles = _G.F.jackGetCurrentChunkInfo()
	local trainerData = _G.F.jackLookupChunkBattle(battles, battleId)
	if type(trainerData) ~= "table" then
		return
	end
	local trainerName = trainerData.Name or trainerData.name
	if type(trainerName) ~= "string" or trainerName == "" then
		return
	end

	local entry = _G.jackTrainerById and _G.jackTrainerById[idText]
	if type(entry) == "table" then
		entry.npc = npc
		entry.live = true
		entry.trainer = trainerData
	end

	_G.jackTrainerBattleKeys[trainerName] = idText
	_G.jackTrainerConfigs[trainerName] = {
		trainer = trainerData,
		opponentBaseNPC = npc,
		battleKey = idText,
	}
	_G.jackTrainerConfigs[idText] = _G.jackTrainerConfigs[trainerName]
end

_G.F.jackInstallDoTrainerBattleHook = function()
	if _G.jackDoTrainerBattleHooked or not _G.F.ensureP() then
		return
	end

	local battleModule = _G.F.safeTableGet(_G._p, "Battle")
	if type(battleModule) ~= "table" or type(battleModule.doTrainerBattle) ~= "function" then
		return
	end

	if battleModule.__jackDoTrainerBattleHooked then
		_G.jackDoTrainerBattleHooked = true
		return
	end

	local original = battleModule.doTrainerBattle
	battleModule.doTrainerBattle = function(self, config, ...)
		-- Short heal gate only. Long waits here stacked with rematch downtime.
		local deadline = os.clock() + 0.5
		while not _G.F.jackCanStartTrainerBattle() do
			if os.clock() >= deadline then
				break
			end
			task.wait(0.05)
		end

		_G.F.jackEnterGameContext()
		local results = table.pack(pcall(original, self, config, ...))
		_G.F.jackEnterExecutorContext()
		if not results[1] then
			error(tostring(results[2]))
		end
		return table.unpack(results, 2, results.n)
	end

	battleModule.__jackDoTrainerBattleHooked = true
	_G.jackDoTrainerBattleHooked = true
end

_G.F.jackGetBattleGuiMoveName = function(moveData)
	if type(moveData) ~= "table" then
		return nil
	end

	local name = moveData.move or moveData.name or moveData.Name
	if type(name) == "string" and name ~= "" then
		return name
	end

	return nil
end

_G.F.jackFindMoveSlotByName = function(battleGui, moveName)
	if type(battleGui) ~= "table" or type(moveName) ~= "string" then
		return nil
	end

	local moves = battleGui.moves
	if type(moves) ~= "table" then
		return nil
	end

	for slot = 1, 4 do
		local moveData = moves[slot]
		if _G.F.jackGetBattleGuiMoveName(moveData) == moveName and not moveData.disabled then
			return slot
		end
	end

	for slot, moveData in pairs(moves) do
		local numeric = tonumber(slot)
		if numeric and _G.F.jackGetBattleGuiMoveName(moveData) == moveName and not moveData.disabled then
			return numeric
		end
	end

	return nil
end

_G.F.jackGetBattleFoe = function(battle, battleGui)
	if type(battleGui) == "table" then
		for _, key in ipairs({ "foe", "opponent", "activeFoe", "enemyMonster" }) do
			local foe = battleGui[key]
			if type(foe) == "table" then
				return foe
			end
		end
	end

	if type(battle) ~= "table" then
		return nil
	end

	local side = battle.p2 or battle.opponent or battle.foeSide
	if type(side) == "table" then
		local active = side.active or side.monsters and side.monsters[side.activeIndex or 1]
		if type(active) == "table" then
			return active
		end
		if type(side.monsters) == "table" then
			for _, monster in ipairs(side.monsters) do
				if type(monster) == "table" then
					return monster
				end
			end
		end
	end

	return nil
end

_G.F.jackGetFoeHpRatio = function(foe)
	if type(foe) ~= "table" then
		return nil
	end

	local hp, maxHp
	for _, key in ipairs({ "hp", "cHp", "chp", "curHp", "currentHp", "curHP", "health", "HP" }) do
		local value = foe[key]
		if type(value) == "number" then
			hp = value
			break
		end
	end

	for _, key in ipairs({ "maxhp", "maxHp", "maxHP", "mhp", "maxHealth", "MaxHP" }) do
		local value = foe[key]
		if type(value) == "number" and value > 0 then
			maxHp = value
			break
		end
	end

	if type(hp) == "number" and type(maxHp) == "number" and maxHp > 0 then
		return hp / maxHp
	end

	return nil
end

-- Loomian Legacy type chart (attacking -> defending multipliers; 1x omitted).
_G.F.TYPE_CHART = {
	Fire = { Fire = 0.5, Water = 0.5, Plant = 2, Light = 0.5, Dark = 2, Ice = 2, Metal = 2, Ancient = 0.5 },
	Water = { Fire = 2, Water = 0.5, Plant = 0.5, Electric = 2, Earth = 2, Ancient = 0.5 },
	Plant = { Fire = 0.5, Water = 2, Plant = 0.5, Bug = 0.5, Earth = 2, Toxic = 0.5, Ancient = 0.5 },
	Light = { Plant = 0, Light = 0.5, Dark = 2, Ancient = 2, Spirit = 2, Mind = 0.5 },
	Dark = { Plant = 2, Light = 2, Dark = 0.5, Bug = 0.5, Spirit = 0.5, Mind = 2 },
	Ice = { Fire = 0.5, Water = 0.5, Plant = 2, Ice = 0.5, Air = 2, Bug = 2, Earth = 2, Metal = 0.5, Brawler = 0.5 },
	Electric = { Water = 2, Plant = 0.5, Electric = 0.5, Air = 2, Earth = 0, Metal = 2, Ancient = 0.5, Spirit = 0.5 },
	Air = { Fire = 2, Ice = 0.5, Electric = 0.5, Bug = 2, Metal = 0.5, Brawler = 2 },
	Bug = { Fire = 0.5, Plant = 2, Dark = 2, Air = 0.5, Bug = 0.5, Metal = 0.5, Brawler = 0.5, Mind = 2 },
	Earth = { Fire = 2, Plant = 0.5, Electric = 2, Air = 0, Bug = 0.5, Toxic = 2, Metal = 2 },
	Toxic = { Water = 2, Plant = 2, Earth = 0.5, Toxic = 0.5, Spirit = 0.5, Brawler = 2 },
	Metal = { Fire = 0.5, Water = 0.5, Light = 2, Ice = 2, Electric = 0.5, Metal = 0.5, Ancient = 2 },
	Ancient = { Light = 0.5, Metal = 0.5, Ancient = 2, Spirit = 2 },
	Spirit = { Light = 0, Dark = 0.5, Ancient = 0.5, Spirit = 2, Brawler = 2, Mind = 2, Simple = 0.5 },
	Brawler = { Ice = 2, Air = 0.5, Bug = 2, Toxic = 0.5, Metal = 2, Spirit = 0, Mind = 0.5, Simple = 2 },
	Mind = { Dark = 0.5, Toxic = 2, Metal = 0.5, Brawler = 2, Mind = 0.5, Simple = 2 },
	Simple = { Ice = 0.5, Metal = 0.5, Spirit = 0.5 },
}

_G.F.normalizeTypeName = function(value)
	if type(value) == "table" then
		value = value.name or value.Name or value.type or value.Type or value[1]
	end
	local text = tostring(value or "")
	text = string.gsub(text, "^%s*(.-)%s*$", "%1")
	if text == "" then
		return nil
	end
	-- Strip trailing " Type" and normalize case.
	text = string.gsub(text, "%s*[Tt]ype%s*$", "")
	local lower = string.lower(text)
	for name in pairs(_G.F.TYPE_CHART) do
		if string.lower(name) == lower then
			return name
		end
	end
	-- Title-case fallback for unknown labels.
	return string.upper(string.sub(lower, 1, 1)) .. string.sub(lower, 2)
end

_G.F.getTypeEffectiveness = function(attackType, defendType)
	attackType = _G.F.normalizeTypeName(attackType)
	defendType = _G.F.normalizeTypeName(defendType)
	if not attackType or not defendType then
		return 1
	end
	local row = _G.F.TYPE_CHART[attackType]
	if type(row) ~= "table" then
		return 1
	end
	local mult = row[defendType]
	if type(mult) == "number" then
		return mult
	end
	return 1
end

_G.F.collectTypeNames = function(value, into, seen)
	into = into or {}
	seen = seen or {}
	if value == nil then
		return into
	end
	if type(value) == "string" or type(value) == "number" then
		local name = _G.F.normalizeTypeName(value)
		if name and not seen[name] then
			seen[name] = true
			table.insert(into, name)
		end
		return into
	end
	if type(value) ~= "table" then
		return into
	end
	-- Prefer explicit type fields before scanning arbitrarily.
	for _, key in ipairs({
		"types", "Types", "type", "Type", "type1", "Type1", "type2", "Type2",
		"t1", "t2", "primaryType", "secondaryType",
	}) do
		local nested = _G.F.safeTableGet(value, key)
		if nested ~= nil and nested ~= value then
			_G.F.collectTypeNames(nested, into, seen)
		end
	end
	-- Array-like type lists.
	for index, nested in ipairs(value) do
		if type(nested) == "string" or type(nested) == "number" or (type(nested) == "table" and nested ~= value) then
			_G.F.collectTypeNames(nested, into, seen)
		end
		if index >= 4 then
			break
		end
	end
	return into
end

_G.F.getMonsterTypes = function(monster)
	local types = {}
	local seen = {}
	if type(monster) ~= "table" then
		return types
	end

	_G.F.collectTypeNames(monster, types, seen)
	local summary = _G.F.safeTableGet(monster, "summ") or _G.F.safeTableGet(monster, "summary")
	if type(summary) == "table" then
		_G.F.collectTypeNames(summary, types, seen)
	end
	local modelData = _G.F.safeTableGet(monster, "modelData")
	if type(modelData) == "table" then
		_G.F.collectTypeNames(modelData, types, seen)
	end

	-- Cap to two types (Loomians are mono/dual).
	while #types > 2 do
		table.remove(types)
	end
	return types
end

_G.F.getMoveTypeName = function(moveData)
	if type(moveData) ~= "table" then
		return nil
	end
	for _, key in ipairs({ "type", "Type", "etype", "moveType", "typing" }) do
		local value = _G.F.safeTableGet(moveData, key)
		local name = _G.F.normalizeTypeName(value)
		if name then
			return name
		end
	end
	local types = _G.F.collectTypeNames(_G.F.safeTableGet(moveData, "types"))
	return types[1]
end

_G.F.getMovePower = function(moveData)
	if type(moveData) ~= "table" then
		return 0
	end
	for _, key in ipairs({ "power", "Power", "bp", "basePower", "BasePower", "strength", "dmg", "damage" }) do
		local value = tonumber(_G.F.safeTableGet(moveData, key))
		if value and value > 0 then
			return value
		end
	end
	return 0
end

_G.F.isSupportMoveData = function(moveData)
	if type(moveData) ~= "table" then
		return true
	end
	local category = tostring(_G.F.safeTableGet(moveData, "category") or _G.F.safeTableGet(moveData, "Category") or "")
	category = string.lower(category)
	if category == "support" or category == "status" or category == "non-damaging" then
		return true
	end
	local name = string.lower(tostring(_G.F.jackGetBattleGuiMoveName(moveData) or ""))
	if name == "spare" or name == "rest" or name == "wait" then
		return true
	end
	return _G.F.getMovePower(moveData) <= 0 and category == ""
end

_G.F.getMoveEffectivenessAgainst = function(moveData, foeTypes)
	local moveType = _G.F.getMoveTypeName(moveData)
	if not moveType or type(foeTypes) ~= "table" or #foeTypes == 0 then
		return 1
	end
	local mult = 1
	for _, defendType in ipairs(foeTypes) do
		mult = mult * _G.F.getTypeEffectiveness(moveType, defendType)
	end
	return mult
end

_G.F.canAffordMoveData = function(battleGui, moveData)
	if type(moveData) ~= "table" then
		return false
	end
	local energyCost = tonumber(moveData.energy)
	if not energyCost or energyCost <= 0 then
		return true
	end
	local active = type(battleGui) == "table" and battleGui.activeMonster or nil
	if type(active) ~= "table" then
		return true
	end
	if active.bypassEnergy then
		return true
	end
	local energy = tonumber(active.energy)
	if energy == nil then
		return true
	end
	return energy >= energyCost
end

_G.F.safeFireSignal = function(signal, ...)
	if signal == nil then
		return false
	end
	local args = { ... }

	-- Never read .fire/.Fire directly outside pcall: custom Signal __index
	-- errors on missing members (e.g. "Attempt to get Signal::fire").
	local okFire = pcall(function()
		signal:Fire(table.unpack(args))
	end)
	if okFire then
		return true
	end

	local okLower = pcall(function()
		signal:fire(table.unpack(args))
	end)
	if okLower then
		return true
	end

	if type(firesignal) == "function" then
		local ok = pcall(function()
			firesignal(signal, table.unpack(args))
		end)
		if ok then
			return true
		end
	end

	return false
end

_G.F.jackScoreBattleMoveSlot = function(battleGui, moveData, foeTypes, opts)
	opts = opts or {}
	if type(moveData) ~= "table" or moveData.disabled then
		return nil
	end
	if not _G.F.canAffordMoveData(battleGui, moveData) then
		return nil
	end

	local name = string.lower(tostring(_G.F.jackGetBattleGuiMoveName(moveData) or ""))
	if name == "spare" then
		return nil
	end

	local support = _G.F.isSupportMoveData(moveData)
	local power = _G.F.getMovePower(moveData)
	local effectiveness = _G.F.getMoveEffectivenessAgainst(moveData, foeTypes)

	if support and power <= 0 then
		-- Keep a tiny score so an all-status moveset still acts.
		return 0.05
	end

	if effectiveness <= 0 then
		return -1
	end

	local score = math.max(power, 1) * effectiveness
	if opts.preferSuperEffective then
		if effectiveness >= 2 then
			score = score + 1000
		elseif effectiveness > 1 then
			score = score + 250
		elseif effectiveness < 1 then
			score = score - 100
		end
	end

	-- Slight preference for higher BP when effectiveness ties.
	score = score + (power * 0.01)
	return score
end

_G.F.jackPickBestMoveSlot = function(battle, battleGui, fallbackSlot, opts)
	opts = opts or {}
	fallbackSlot = math.clamp(math.floor(tonumber(fallbackSlot) or 1), 1, 4)
	if type(battleGui) ~= "table" or type(battleGui.moves) ~= "table" then
		return fallbackSlot
	end

	local foe = _G.F.jackGetBattleFoe(battle, battleGui)
	local foeTypes = _G.F.getMonsterTypes(foe)
	local bestSlot = nil
	local bestScore = -math.huge

	for slot = 1, 4 do
		local moveData = battleGui.moves[slot]
		local score = _G.F.jackScoreBattleMoveSlot(battleGui, moveData, foeTypes, opts)
		if type(score) == "number" and score > bestScore then
			bestScore = score
			bestSlot = slot
		end
	end

	if bestSlot and bestScore >= 0 then
		return bestSlot
	end

	-- If everything is 0x / unaffordable, fall back.
	return fallbackSlot
end

_G.F.jackResolveWildAutoMoveSlot = function(battle, battleGui, fallbackSlot)
	fallbackSlot = math.clamp(math.floor(tonumber(fallbackSlot) or 1), 1, 4)
	if type(battle) ~= "table" or type(battleGui) ~= "table" then
		return fallbackSlot
	end

	local foe = _G.F.jackGetBattleFoe(battle, battleGui)
	if _G.useSpareEnabled then
		local ratio = _G.F.jackGetFoeHpRatio(foe)
		if type(ratio) == "number" and ratio <= 0.2 then
			local spareSlot = _G.F.jackFindMoveSlotByName(battleGui, "Spare")
			if spareSlot then
				return spareSlot
			end
		end
	end

	local corruptMove = tostring(_G.corruptMove or "Disabled")
	if foe and foe.corrupt and string.find(corruptMove, "Move", 1, true) then
		local corruptSlot = tonumber(string.match(corruptMove, "(%d+)"))
		if corruptSlot then
			return math.clamp(math.floor(corruptSlot), 1, 4)
		end
	end

	local preferSE = _G.masteryPreferSuperEffective == true
		or (_G.autoMasteryEnabled == true and tostring(_G.masteryTaskPreference or "") == "KnockOutEffective")
	local wantBest = _G.autoPickBestMoveEnabled ~= false
		or preferSE
		or _G.autoMasteryEnabled == true

	if wantBest then
		return _G.F.jackPickBestMoveSlot(battle, battleGui, fallbackSlot, {
			preferSuperEffective = preferSE,
		})
	end

	return fallbackSlot
end

_G.F.jackUseBattleGuiMove = function(moveSlot)
	if not _G.F.ensureP() then
		return false
	end

	if _G.F.jackIsMoveBusy() then
		return false
	end

	if not _G.F.jackHasBattleGuiInstance() then
		return false
	end

	moveSlot = math.clamp(math.floor(tonumber(moveSlot) or 1), 1, 4)

	local battle = _G.F.jackGetBattle()
	if type(battle) ~= "table" then
		_G.jackLastMoveInputKey = nil
		_G.jackLastMoveInputBattle = nil
		return false
	end

	if _G.jackLastMoveInputBattle ~= battle then
		_G.jackLastMoveInputBattle = battle
		_G.jackLastMoveInputKey = nil
	end

	local battleGui = _G.F.getBattleGuiModule()
	if type(battleGui) ~= "table" then
		return false
	end

	if battle.state ~= "input" then
		if _G.F.isBattleMainMenuOpen() and type(battleGui.mainButtonClicked) == "function" then
			pcall(function()
				battleGui:mainButtonClicked(1)
			end)
			_G.F.jackMarkMoveBusy(0.2)
		end
		return false
	end

	local inputKey = _G.F.jackGetMoveInputKey(battle, battleGui)
	-- Same turn/request already handled — blocks double-submit freezes without
	-- getting stuck when Fast Battle skips the non-input observation window.
	if _G.jackLastMoveInputKey == inputKey then
		return false
	end

	local moves = battleGui.moves
	local moveData = type(moves) == "table" and moves[moveSlot] or nil
	if type(moveData) ~= "table" then
		if type(battleGui.mainButtonClicked) == "function" then
			_G.F.jackMarkMoveBusy(0.25)
			pcall(function()
				battleGui:mainButtonClicked(1)
			end)
		end
		return false
	end

	if type(battleGui.onMoveClicked) ~= "function" then
		if type(battleGui.mainButtonClicked) == "function" then
			_G.F.jackMarkMoveBusy(0.25)
			pcall(function()
				battleGui:mainButtonClicked(1)
			end)
		end
		return false
	end

	if moveData.energy and moveData.energy > 0 then
		local activeMonster = battleGui.activeMonster
		if type(activeMonster) == "table"
			and type(activeMonster.energy) == "number"
			and activeMonster.energy < moveData.energy
			and not activeMonster.bypassEnergy then
			_G.jackLastMoveInputKey = inputKey
			_G.F.jackMarkMoveBusy(0.55)
			if type(battleGui.fightSelectionGroup) == "table" and type(battleGui.fightSelectionGroup.LoseFocus) == "function" then
				pcall(function()
					battleGui.fightSelectionGroup:LoseFocus()
				end)
			end
			_G.F.jackEnterGameContext()
			-- Signal __index errors on missing members; never probe .fire directly.
			_G.F.safeFireSignal(battleGui.inputEvent, "rest 0")
			if type(battleGui.exitButtonsMoveChosen) == "function" then
				pcall(function()
					battleGui:exitButtonsMoveChosen()
				end)
			end
			return true
		end
	end

	if moveData.disabled then
		return false
	end

	-- Latch key BEFORE the click so overlapping ticks cannot double-submit.
	_G.jackLastMoveInputKey = inputKey
	local busyFor = 0.55
	if _G.autoMasteryEnabled and not _G.masteryFastBattle then
		busyFor = 0.9
	end
	_G.F.jackMarkMoveBusy(busyFor)
	_G.F.jackEnterGameContext()
	local ok = pcall(function()
		battleGui:onMoveClicked(moveSlot)
	end)
	if not ok then
		_G.jackLastMoveInputKey = nil
		_G.jackMoveBusy = false
		return false
	end

	return true
end

_G.F.jackRunAutoMoveTick = function(allowWild)
	if _G.jackAutoBattle.Move == "Disabled" then
		return false
	end

	if string.find(_G.jackAutoBattle.Move, "Move", 1, true) == nil then
		return false
	end

	local battle = _G.F.jackGetBattle()
	if type(battle) == "table" and battle.kind == "wild" and not allowWild then
		return false
	end

	local moveSlot = tonumber(string.match(_G.jackAutoBattle.Move, "(%d+)")) or 1
	local battleGui = _G.F.getBattleGuiModule()
	-- Always run resolver for Spare/Corrupt/best-move (wild + trainers).
	moveSlot = _G.F.jackResolveWildAutoMoveSlot(battle, battleGui, moveSlot)

	return _G.F.jackUseBattleGuiMove(moveSlot)
end

_G.F.jackFindNpcByBattleId = function(battleId)
	battleId = _G.F.jackNormalizeTrainerTarget(battleId)
	if battleId == "Disabled" or not _G.F.ensureP() then
		return nil
	end

	local cached = _G.jackTrainerById and _G.jackTrainerById[tostring(battleId)]
	if type(cached) == "table" and _G.F.jackNpcInWorkspace(cached.npc) then
		local liveId = _G.F.jackReadNpcBattleId(cached.npc)
		if liveId ~= nil and tostring(liveId) == tostring(battleId) then
			return cached.npc
		end
	end

	local liveById = select(1, _G.F.jackIndexLiveTrainerNpcs())
	local npc = liveById[tostring(battleId)]
	if npc then
		return npc
	end

	-- Numeric / mixed key fallback when the live index only saw one form.
	local wantText = tostring(battleId)
	local wantNum = tonumber(battleId)
	local collectionManager = _G.F.safeTableGet(_G._p, "CollectionManager")
	if type(collectionManager) ~= "table" or type(collectionManager.GetNPCs) ~= "function" then
		return nil
	end

	local ok, npcs = pcall(function()
		return collectionManager:GetNPCs()
	end)
	if not ok or type(npcs) ~= "table" then
		return nil
	end

	local seen = {}
	for _, candidate in pairs(npcs) do
		if type(candidate) == "table" and not seen[candidate] and _G.F.jackNpcInWorkspace(candidate) then
			seen[candidate] = true
			local value = _G.F.jackReadNpcBattleId(candidate)
			if value ~= nil then
				if tostring(value) == wantText
					or (wantNum ~= nil and tonumber(value) == wantNum)
					or value == battleId then
					return candidate
				end
			end
		end
	end

	return nil
end

-- Resolve a trainer target for battle start.
-- Returns resolved table, or nil + status:
--   no_selection | no_chunk | not_in_chunk | npc_unloaded
_G.F.jackResolveTrainerTarget = function(battleId)
	battleId = _G.F.jackNormalizeTrainerTarget(battleId)
	if battleId == "Disabled" or not _G.F.ensureP() then
		return nil, "no_selection"
	end

	local currentChunk, battles = _G.F.jackGetCurrentChunkInfo()
	if type(battles) ~= "table" then
		return nil, "no_chunk"
	end

	local cached = _G.jackTrainerById and _G.jackTrainerById[tostring(battleId)]
	local trainerData = (type(cached) == "table" and cached.trainer)
		or _G.F.jackLookupChunkBattle(battles, battleId)
	if type(trainerData) ~= "table" then
		return nil, "not_in_chunk"
	end

	local npc = (type(cached) == "table" and _G.F.jackNpcInWorkspace(cached.npc) and cached.npc)
		or _G.F.jackFindNpcByBattleId(battleId)
	if not npc then
		return nil, "npc_unloaded"
	end

	-- Keep the catalog entry warm so the next tick does not re-scan needlessly.
	if type(cached) == "table" then
		cached.npc = npc
		cached.live = true
		cached.trainer = trainerData
	end

	return {
		battleKey = tostring(battleId),
		trainer = trainerData,
		opponentBaseNPC = npc,
		currentChunk = currentChunk,
		battles = battles,
	}
end

_G.F.jackBeginTrainerCooldown = function()
	local delay = tonumber(_G.autoTrainerDelay) or 0
	if delay < 0 then
		delay = 0
	end
	local rt = _G.F.jackGetTrainerRuntime()
	-- Default is instant requeue; only enter cooldown when a delay is set.
	if delay <= 0 then
		rt.cooldownUntil = 0
		_G.F.jackSetTrainerPhase("idle", nil)
		return
	end
	rt.cooldownUntil = os.clock() + delay
	_G.F.jackSetTrainerPhase("cooldown", "cooldown")
end

_G.F.jackObserveTrainerBattleState = function(trainerSelected)
	local rt = _G.F.jackGetTrainerRuntime()
	local battle = _G.F.jackGetBattle()
	local hasGui = _G.F.jackHasBattleGuiInstance() ~= nil

	if battle then
		rt.sawBattleObject = true
		if rt.phase ~= "in_battle" then
			_G.F.jackSetTrainerPhase("in_battle", "in_battle")
		end
		return battle, true
	end

	-- doTrainerBattle is one full farm cycle (intro → fight → outro). Never
	-- start another while the previous call is still yielding.
	if _G.jackTrainerStartInFlight then
		if rt.phase ~= "starting" and rt.phase ~= "awaiting_battle" and rt.phase ~= "in_battle" then
			_G.F.jackSetTrainerPhase("starting", "starting")
		end
		return nil, true
	end

	if rt.phase == "in_battle" then
		-- Brief grace for GUI teardown, then requeue immediately (or after delay).
		local age = _G.F.jackTrainerPhaseAge()
		if hasGui and age < 0.15 then
			return nil, true
		end
		_G.F.jackBeginTrainerCooldown()
		pcall(_G.F.ensureWalkEnabled)
		return nil, false
	end

	if rt.phase == "awaiting_battle" or rt.phase == "starting" then
		if hasGui then
			-- Promote only when GUI is new for this start attempt.
			local leftover = rt.hadGuiAtStart == true and rt.sawBattleObject ~= true
			if not leftover then
				_G.F.jackSetTrainerPhase("in_battle", "in_battle")
				return nil, true
			end
		end
		-- Hung start without an in-flight call — fail fast.
		local age = _G.F.jackTrainerPhaseAge()
		if age >= 2.5 then
			_G.F.jackSetTrainerPhase("idle", "start_timeout")
			_G.F.jackReportTrainerFail("start_timeout")
			pcall(_G.F.ensureWalkEnabled)
			return nil, false
		end
		return nil, true
	end

	if rt.phase == "cooldown" then
		if os.clock() >= (tonumber(rt.cooldownUntil) or 0) then
			_G.F.jackSetTrainerPhase("idle", nil)
		end
		return nil, false
	end

	if not trainerSelected and rt.phase ~= "idle" then
		_G.F.jackSetTrainerPhase("idle", nil)
	end

	return nil, false
end

_G.F.jackRunAutoTrainerTick = function()
	local battleId = _G.F.jackNormalizeTrainerTarget(_G.jackAutoBattle.Trainer)
	_G.jackAutoBattle.Trainer = battleId
	if battleId == "Disabled" then
		local rt = _G.F.jackGetTrainerRuntime()
		if rt.phase ~= "idle" then
			_G.F.jackSetTrainerPhase("idle", nil)
		end
		return false, "no_selection"
	end

	if not _G.F.ensureP() then
		return false, "hook_not_ready"
	end

	local rt = _G.F.jackGetTrainerRuntime()
	rt.battleId = battleId

	local battle, busy = _G.F.jackObserveTrainerBattleState(true)
	if battle or busy then
		return false, "start_busy"
	end

	if rt.phase == "cooldown" then
		return false, "cooldown"
	end

	if rt.phase == "healing" and _G.jackOutdoorHealRunning then
		return false, "healing"
	end

	local ready, healReason = _G.F.jackEnsureReadyForTrainer()
	if not ready then
		_G.F.jackReportTrainerFail(healReason)
		return false, healReason
	end

	if _G.F.jackGetTrainerRuntime().phase == "healing" then
		_G.F.jackSetTrainerPhase("idle", nil)
	end

	local resolved, reason = _G.F.jackResolveTrainerTarget(battleId)
	if not resolved then
		-- Catalog/NPC can briefly unload; refresh once then retry resolve.
		pcall(_G.F.jackRefreshTrainerTargetFromChunk, false)
		resolved, reason = _G.F.jackResolveTrainerTarget(battleId)
		if not resolved then
			_G.F.jackReportTrainerFail(reason or "not_in_chunk")
			return false, reason
		end
	end

	local opponentBaseNPC = resolved.opponentBaseNPC
	if not _G.F.jackNpcInWorkspace(opponentBaseNPC) then
		opponentBaseNPC = _G.F.jackFindNpcByBattleId(battleId)
		if not opponentBaseNPC then
			_G.F.jackReportTrainerFail("npc_unloaded")
			return false, "npc_unloaded"
		end
		resolved.opponentBaseNPC = opponentBaseNPC
	end

	-- Force controls + soft-advance before every start. Rematch leftover
	-- dialogue leaves Walk/Menu false; waiting on that was a major flake.
	_G.jackTrainerWalkMenuGateAt = 0
	pcall(_G.F.ensureWalkEnabled)
	pcall(_G.F.jackSoftAdvanceTrainerChat)

	local playerData = _G.F.safeTableGet(_G._p, "PlayerData")
	local completedEvents = type(playerData) == "table" and _G.F.safeTableGet(playerData, "completedEvents") or nil
	if type(completedEvents) == "table" and not completedEvents.ChooseBeginner then
		_G.F.jackReportTrainerFail("beginner")
		return false, "beginner"
	end

	if not _G.F.jackCanStartTrainerBattle() then
		_G.F.jackReportTrainerFail("healing")
		return false, "healing"
	end

	local trainerData = resolved.trainer
	local battleConfig = {
		trainer = trainerData,
		opponentBaseNPC = opponentBaseNPC,
	}

	local currentChunk = resolved.currentChunk
	if trainerData.Name == "Tamyra" and type(currentChunk) == "table" and currentChunk.id == "chunk20" then
		battleConfig.fshPct = 0.9
	end

	local battleModule = _G.F.safeTableGet(_G._p, "Battle")
	if type(battleModule) ~= "table" or type(battleModule.doTrainerBattle) ~= "function" then
		_G.F.jackReportTrainerFail("Battle.doTrainerBattle is not ready.")
		return false, "Battle.doTrainerBattle is not ready."
	end

	-- Latch + spawn so the trainer loop keeps soft-advancing chat / FF / mastery
	-- while doTrainerBattle yields through the whole fight.
	_G.F.jackSetTrainerPhase("starting", "starting")
	_G.F.jackInstallDoTrainerBattleHook()
	_G.jackTrainerStartInFlight = true
	_G.jackLastTrainerFailReason = nil

	task.spawn(function()
		_G.F.jackEnterGameContext()
		local ok, err = pcall(function()
			battleModule:doTrainerBattle(battleConfig)
		end)
		_G.jackTrainerStartInFlight = false
		_G.F.jackEnterExecutorContext()
		pcall(_G.F.ensureWalkEnabled)

		if not ok then
			_G.F.jackSetTrainerPhase("idle", tostring(err))
			_G.F.jackReportTrainerFail(tostring(err))
			return
		end

		-- doTrainerBattle is synchronous through the fight. When it returns with
		-- no live battle, the cycle is done — requeue immediately. The old path
		-- set awaiting_battle and stalled ~8s every rematch under Fast Battle.
		if _G.F.jackGetBattle() then
			local rt = _G.F.jackGetTrainerRuntime()
			rt.sawBattleObject = true
			_G.F.jackSetTrainerPhase("in_battle", "in_battle")
		else
			_G.F.jackBeginTrainerCooldown()
		end
	end)

	return true, "started"
end

_G.F.jackStartBattleLoops = function()
	if _G.jackBattleLoopsStarted then
		return
	end

	_G.jackBattleLoopsStarted = true

	-- Keep the battleable-trainer catalog in sync with the loaded chunk.
	task.spawn(function()
		while _G.uiAlive do
			pcall(_G.F.jackRefreshTrainerTargetFromChunk, false)
			task.wait(0.5)
		end
	end)

	-- Keep battle.fastForward latched hard while Fast Battle is on.
	task.spawn(function()
		while _G.uiAlive do
			if _G.fastForwardEnabled then
				local battle = _G.F.jackGetBattle() or _G.F.getCurrentBattle()
				if type(battle) == "table" then
					_G.F.setBattleFastForward(true, battle)
					pcall(function()
						local chat = type(_G._p) == "table" and _G._p.NPCChat or nil
						if type(chat) == "table" then
							chat.fastForward = true
						end
					end)
				end
			end
			task.wait(0.05)
		end
	end)

	task.spawn(function()
		while _G.uiAlive do
			if _G.jackAutoBattle.Move ~= "Disabled" then
				-- MrJack Auto Move is trainer/non-wild only. Wild moves are owned
				-- by the Farm encounter loop via useMoveOne(allowWild=true).
				pcall(_G.F.jackRunAutoMoveTick, false)
			end
			task.wait(0.1)
		end
	end)

	task.spawn(function()
		while _G.uiAlive do
			local trainerSelected = _G.jackAutoBattle.Trainer ~= "Disabled"
			local battle, busy = nil, false
			if trainerSelected then
				battle, busy = _G.F.jackObserveTrainerBattleState(true)
			else
				_G.F.jackObserveTrainerBattleState(false)
			end

			if battle and trainerSelected then
				if _G.fastForwardEnabled then
					_G.F.setBattleFastForward(true, battle)
				end
				_G.F.skipEncounterCutscene(battle)
				pcall(function()
					_G.F.dismissTrainerSwitchPrompt()
				end)
				pcall(function()
					_G.F.dismissMasteryReport()
				end)
			elseif trainerSelected and not busy then
				pcall(_G.F.jackRunAutoTrainerTick)
			end

			-- Soft-advance dialogue during start/await so rematch [y/n] is not
			-- cancelled by choose-No / clear. Full skip only when idle/cooldown.
			if trainerSelected then
				pcall(function()
					_G.F.clickThroughNpcChat()
				end)
			end

			-- Keep the loop on executor identity so Orion UI / notifications work.
			pcall(_G.F.jackEnterExecutorContext)

			task.wait(0.1)
		end
	end)
end

_G.F.jackSyncMoveDropdown = function(forceValue)
	local dropdown = _G.configUi and _G.configUi.jackMoveDropdown
	if not dropdown then
		return
	end

	_G.F.setDropdownUiValue(dropdown, forceValue or _G.jackAutoBattle.Move or "Disabled")
end

_G.F.jackSetAutoMove = function(value)
	_G.jackAutoBattle.Move = value or "Disabled"
	_G.autoMoveOneEnabled = _G.jackAutoBattle.Move ~= "Disabled"
end

_G.F.jackSetAutoTrainer = function(value)
	local selected = _G.F.jackNormalizeTrainerTarget(value)
	_G.jackAutoBattle.Trainer = selected
	_G.autoTrainerEnabled = selected ~= "Disabled"

	if selected == "Disabled" then
		_G.jackTrainerStartInFlight = false
		_G.jackTrainerWalkMenuGateAt = 0
		_G.F.jackSetTrainerPhase("idle", nil)
	end

	-- Farm owns wild Auto Encounter. Selecting a trainer only affects the
	-- trainer tick; the Farm loop already skips grass while a trainer is set.
end

-- Legacy wrappers kept for encounter automation.
_G.F.jackSetAutoMoveEnabled = function(value)
	if value then
		_G.F.jackSetAutoMove(_G.jackAutoBattle.Move ~= "Disabled" and _G.jackAutoBattle.Move or "Move 1")
	else
		_G.F.jackSetAutoMove("Disabled")
	end
end

_G.F.jackSetAutoTrainerEnabled = function(value)
	if value then
		local current = _G.F.jackNormalizeTrainerTarget(_G.jackAutoBattle.Trainer)
		if current == "Disabled" then
			return
		end
		_G.F.jackSetAutoTrainer(current)
		return
	end
	_G.F.jackSetAutoTrainer("Disabled")
end

_G.F.jackRunAutoMoveOnce = _G.F.jackRunAutoMoveTick
_G.F.jackRunAutoTrainerOnce = _G.F.jackRunAutoTrainerTick

_G.F.getRepelModule = function()
	if not _G.F.ensureP() then
		return nil
	end

	return _G.F.safeTableGet(_G._p, "Repel")
end

_G.F.useActiveRepellentOnce = function(force)
	if not _G.F.ensureP() then
		return false, "Hook is not ready."
	end

	local repel = _G.F.getRepelModule()
	if type(repel) ~= "table" then
		return false, "Repel module is not ready."
	end

	local beforeSteps = tonumber(repel.steps) or 0
	if not force and beforeSteps >= 10 then
		return true, "Repellent still active (" .. tostring(beforeSteps) .. " steps)."
	end

	local ok, err = pcall(function()
		repel.steps = 100
	end)
	if not ok then
		return false, tostring(err or "Failed to refresh repellent.")
	end

	local afterSteps = tonumber(repel.steps) or 0
	if afterSteps < 10 then
		return false, "Repellent steps did not update (still " .. tostring(afterSteps) .. ")."
	end

	return true, "Repellent refreshed to " .. tostring(afterSteps) .. " steps."
end

_G.F.setFastBattleEnabled = function(value)
	_G.F.setFastForwardEnabled(value)
end

_G.F.setAutoBattleEnabled = function(value)
	_G.autoBattleEnabled = value and true or false

	-- Trainer Assist only. Farm / Auto Encounter stays under the Farm tab.
	if _G.autoBattleEnabled then
		if _G.jackAutoBattle.Move == "Disabled" then
			_G.F.jackSetAutoMove("Move 1")
		end
	else
		_G.F.jackSetAutoMove("Disabled")
	end
	_G.autoMoveOneEnabled = _G.jackAutoBattle.Move ~= "Disabled"
	_G.F.setFastBattleEnabled(_G.autoBattleEnabled)
	_G.skipDialogueEnabled = _G.autoBattleEnabled
	_G.denyReassignMoveEnabled = _G.autoBattleEnabled
	_G.denySwitchRequestEnabled = _G.autoBattleEnabled
	_G.disableShowProgressEnabled = _G.autoBattleEnabled

	if _G.configUi.jackMoveDropdown then
		_G.F.jackSyncMoveDropdown(_G.jackAutoBattle.Move)
	end
	if _G.configUi.fastForwardToggle then _G.F.setToggleUi(_G.configUi.fastForwardToggle, _G.fastForwardEnabled) end
	if _G.configUi.skipDialogueToggle then _G.F.setToggleUi(_G.configUi.skipDialogueToggle, _G.skipDialogueEnabled) end
	if _G.configUi.denyReassignMoveToggle then _G.F.setToggleUi(_G.configUi.denyReassignMoveToggle, _G.denyReassignMoveEnabled) end
	if _G.configUi.denySwitchRequestToggle then _G.F.setToggleUi(_G.configUi.denySwitchRequestToggle, _G.denySwitchRequestEnabled) end
	if _G.configUi.disableShowProgressToggle then _G.F.setToggleUi(_G.configUi.disableShowProgressToggle, _G.disableShowProgressEnabled) end
end

_G.F.openRallyTeam = function()
	if not _G.F.ensureP() then
		return false, "Hook is not ready."
	end

	local rally, reason = _G.F.getRallyModule()
	if not rally then
		return false, reason or "Rally module is not ready."
	end

	if type(rally.openRallyTeamMenu) ~= "function" then
		return false, "Rally team menu opener was not found."
	end

	local ok, err = pcall(function()
		if type(_G._p.Menu) == "table" and type(_G._p.Menu.disable) == "function" then
			_G._p.Menu:disable()
		end
		rally:openRallyTeamMenu()
		if type(_G._p.Menu) == "table" and type(_G._p.Menu.enable) == "function" then
			_G._p.Menu:enable()
		end
	end)

	return ok, ok and nil or tostring(err)
end

_G.F.openRallied = function()
	if not _G.F.ensureP() then
		return false, "Hook is not ready."
	end

	local rally, reason = _G.F.getRallyModule()
	if not rally then
		return false, reason or "Rally module is not ready."
	end

	if type(rally.openRalliedMonstersMenu) ~= "function" then
		return false, "Rallied menu opener was not found."
	end

	local ok, err = pcall(function()
		if type(_G._p.Menu) == "table" and type(_G._p.Menu.disable) == "function" then
			_G._p.Menu:disable()
		end
		rally:openRalliedMonstersMenu()
		if type(_G._p.Menu) == "table" and type(_G._p.Menu.enable) == "function" then
			_G._p.Menu:enable()
		end
	end)

	return ok, ok and nil or tostring(err)
end

_G.F.openPcMenu = function()
	if not _G.F.ensureP() then
		return false, "Hook is not ready."
	end

	local menu = _G.F.safeTableGet(_G._p, "Menu")
	local pc = type(menu) == "table" and _G.F.safeTableGet(menu, "pc") or nil
	if type(pc) == "table" and type(pc.bootUp) == "function" then
		local ok, err = pcall(function()
			pc:bootUp()
		end)
		if ok then
			return true
		end
		return false, tostring(err)
	end

	return false, "Menu.pc:bootUp() is not ready."
end

_G.F.denyBattlePromptByKeywords = function(keywords)
	local promptOpen, yesNoSignal, noButton, promptFrame = _G.F.getBattleYesOrNoLiveState()
	if not promptOpen and not promptFrame then
		return false
	end

	local text = string.lower(_G.F.getVisibleBattlePromptTextSnapshot() or "")
	if text == "" then
		return false
	end

	for _, keyword in ipairs(keywords or {}) do
		if string.find(text, string.lower(keyword), 1, true) then
			return _G.F.fireBattleYesOrNoAnswer(false, yesNoSignal, noButton)
		end
	end

	return false
end

_G.F.servicePromptDenials = function()
	if _G.denySwitchRequestEnabled then
		_G.F.denyBattlePromptByKeywords({ "switch", "will you switch" })
	end
	if _G.denyNicknameEnabled then
		_G.F.denyBattlePromptByKeywords({ "nickname", "give a nickname" })
	end
	if _G.denyReassignMoveEnabled then
		_G.F.denyBattlePromptByKeywords({ "forget", "replace", "reassign", "learn a new", "learned" })
	end
end

_G.F.skipBattleTheaterPuzzles = function()
	if not _G.F.ensureP() then
		return false, "Hook is not ready."
	end

	local candidates = {
		_G.F.safeTableGet(_G._p, "BattleTheater"),
		_G.F.safeTableGet(_G._p, "Theater"),
		type(_G._p.Menu) == "table" and _G.F.safeTableGet(_G._p.Menu, "battleTheater") or nil,
		type(_G._p.DataManager) == "table" and _G.F.safeTableGet(_G._p.DataManager, "currentChunk") or nil,
	}

	for _, module in ipairs(candidates) do
		if type(module) == "table" then
			for _, methodName in ipairs({ "skipPuzzle", "SkipPuzzle", "completePuzzle", "CompletePuzzle", "solvePuzzle", "SolvePuzzle", "skipPuzzles", "SkipPuzzles" }) do
				local method = _G.F.safeTableGet(module, methodName)
				if type(method) == "function" then
					local ok, result = pcall(method, module)
					if ok and result ~= false then
						return true, result
					end
				end
			end
		end
	end

	local ok, result, actionName = _G.F.pdsTryGetAny({
		{ "skipBattleTheaterPuzzle" },
		{ "skipTheaterPuzzle" },
		{ "completeBattleTheaterPuzzle" },
		{ "completeTheaterPuzzle" },
	})
	if ok then
		return true, result, actionName
	end

	return false, "No Battle Theater puzzle skipper was found in this area."
end

_G.showProgressHookOriginal = _G.showProgressHookOriginal or nil
_G.resetLastUnstuckHookOriginal = _G.resetLastUnstuckHookOriginal or nil
_G.battleTheatrePuzzleHookOriginals = _G.battleTheatrePuzzleHookOriginals or {}
_G.jackNpcChatHookOriginals = _G.jackNpcChatHookOriginals or {}
_G.jackMiscSettings = _G.jackMiscSettings or {}
_G.jackIgnoreNpcSession = _G.jackIgnoreNpcSession or {}
_G.jackBitBufferGetBitOriginal = _G.jackBitBufferGetBitOriginal or nil

_G.F.syncJackMiscSettings = function()
	_G.jackMiscSettings.NoNick = _G.denyNicknameEnabled and true or false
	_G.jackMiscSettings.NoSwitch = _G.denySwitchRequestEnabled and true or false
	_G.jackMiscSettings.NoNewMoves = _G.denyReassignMoveEnabled and true or false
	_G.jackMiscSettings.NoProgress = _G.disableShowProgressEnabled and true or false
	_G.jackMiscSettings["Skip Dialogue"] = _G.skipDialogueEnabled and true or false
end

-- MrJack Ignore NPC Battle: wrap BitBuffer.GetBit so trainers already seen on
-- this map are treated as defeated while the toggle is on.
_G.F.jackIgnoreNpcGetBit = function(...)
	local packed = { ... }
	local session = _G.jackIgnoreNpcSession
	if type(session) ~= "table" then
		session = {}
		_G.jackIgnoreNpcSession = session
	end

	local currentChunk = type(_G._p) == "table" and _G.F.safeTableGet(_G._p, "DataManager") or nil
	currentChunk = type(currentChunk) == "table" and _G.F.safeTableGet(currentChunk, "currentChunk") or nil
	local map = type(currentChunk) == "table" and currentChunk.map or nil
	if map ~= nil and not table.find(session, map) then
		if type(table.clear) == "function" then
			table.clear(session)
		else
			for i = #session, 1, -1 do
				session[i] = nil
			end
		end
		table.insert(session, map)
	end

	local playerData = type(_G._p) == "table" and _G.F.safeTableGet(_G._p, "PlayerData") or nil
	local defeatedTrainers = type(playerData) == "table" and playerData.defeatedTrainers or nil
	local target = packed[1]
	local trainerId = packed[2]

	-- Only intercept real defeated-trainer bit reads. Never rewrite other BitBuffer
	-- consumers (Shop / inventory decode), which must keep their original bits.
	if _G.ignoreNpcBattleEnabled
		and defeatedTrainers ~= nil
		and type(defeatedTrainers) == "table"
		and target == defeatedTrainers
		and trainerId ~= nil then
		if table.find(session, trainerId) then
			return true
		end

		if not table.find(session, trainerId) then
			table.insert(session, trainerId)
		end

		_G.F.jackEnterGameContext()
	elseif target == defeatedTrainers and trainerId ~= nil and defeatedTrainers ~= nil then
		if not table.find(session, trainerId) then
			table.insert(session, trainerId)
		end
		_G.F.jackEnterGameContext()
	end

	local original = _G.jackBitBufferGetBitOriginal
	if type(original) == "function" then
		return original(...)
	end

	return false
end

_G.F.jackInstallIgnoreNpcBattleHook = function()
	if not _G.F.ensureP() then
		return false
	end

	local bitBuffer = _G.F.safeTableGet(_G._p, "BitBuffer")
	if type(bitBuffer) ~= "table" or type(bitBuffer.GetBit) ~= "function" then
		return false
	end

	if bitBuffer.__jackIgnoreNpcHooked then
		return true
	end

	_G.jackBitBufferGetBitOriginal = bitBuffer.GetBit
	bitBuffer.GetBit = function(...)
		return _G.F.jackIgnoreNpcGetBit(...)
	end
	bitBuffer.__jackIgnoreNpcHooked = true
	return true
end

_G.F.endCurrentBattleForce = function()
	if not _G.F.ensureP() then
		return false, "Hook is not ready."
	end

	local battle = _G.F.jackGetBattle() or _G.F.getCurrentBattle()
	if type(battle) ~= "table" then
		return false, "No active battle."
	end

	if battle.CanRun == false then
		return false, "This battle cannot be force-ended (CanRun is false)."
	end

	local battleGui = _G.F.getBattleGuiModule()
	local idle = type(battleGui) == "table" and battleGui.IdleCameraController or nil
	if type(idle) == "table" and type(idle.quit) == "function" then
		pcall(function()
			idle:quit(battle)
		end)
	end

	pcall(function()
		_G.F.callBattleCameraMethod("stopIdleCamera", battle)
		_G.F.callBattleCameraMethod("StopIdleCamera", battle)
	end)

	pcall(function()
		battle.ended = true
		if battle.BattleEnded and type(battle.BattleEnded.Fire) == "function" then
			battle.BattleEnded:Fire()
		end
	end)

	return true, "Battle ended."
end

_G.F.processJackNpcChatSay = function(args)
	if type(args) ~= "table" then
		args = { args }
	end

	_G.F.syncJackMiscSettings()

	local text = args[2]
	if type(text) ~= "string" then
		-- MrJack: non-string still ends as "call original" when Skip is off.
		if not _G.jackMiscSettings["Skip Dialogue"] then
			return args, true
		end
		return args, false
	end

	-- [NoSkip] bypass: strip tag and always show.
	if string.sub(text, 1, 8) == "[NoSkip]" then
		local stripped = { args[1], string.sub(text, 9) }
		for i = 3, #args do
			stripped[#stripped + 1] = args[i]
		end
		return stripped, true
	end

	local isYn = string.lower(string.sub(text, 1, 5)) == "[y/n]"
	if isYn then
		local lowerText = string.lower(text)
		-- Auto-accept rematch / battle-again prompts while a trainer is selected.
		-- Clearing these mid-start was a major Auto Trainer inconsistency source.
		local trainerSelected = type(_G.jackAutoBattle) == "table"
			and _G.jackAutoBattle.Trainer
			and _G.jackAutoBattle.Trainer ~= "Disabled"
		local startPending = trainerSelected and _G.F.jackTrainerChatNeedsSoftAdvance()
		local looksLikeRematch = string.find(lowerText, "rematch", 1, true)
			or string.find(lowerText, "battle again", 1, true)
			or string.find(lowerText, "fight again", 1, true)
			or string.find(lowerText, "want to battle", 1, true)
			or string.find(lowerText, "battle me", 1, true)
			or string.find(lowerText, "ready to battle", 1, true)
			or string.find(lowerText, "challenge", 1, true)
		local isDenyPrompt = string.find(lowerText, "switch loomians", 1, true)
			or string.find(lowerText, "nickname", 1, true)
			or string.find(lowerText, "reassign its moves", 1, true)
			or string.find(lowerText, "give up on learning", 1, true)
		if trainerSelected and not isDenyPrompt and (looksLikeRematch or startPending) then
			return "Y/N", true
		end

		-- MrJack deny: rewrite away from [y/n] so the prompt is no longer interactive.
		if _G.jackMiscSettings.NoSwitch and string.find(text, "Will you switch Loomians", 1, true) then
			args[2] = "Auto Deny Swicth Question Enabled!"
		elseif _G.jackMiscSettings.NoNick and string.find(text, "Give a nickname to the", 1, true) then
			args[2] = "Auto Deny Nickname Enabled!"
		elseif _G.jackMiscSettings.NoNewMoves then
			if string.find(text, "reassign its moves", 1, true) then
				args[2] = "Auto Deny Reassign Move Enabled!"
			elseif string.find(text, " to give up on learning ", 1, true) then
				-- Instant auto-answer; wrapper returns true without calling original.
				return "Y/N", true
			end
		end
	end

	if not _G.jackMiscSettings["Skip Dialogue"] then
		-- Skip off: always invoke original (deny rewrites already applied).
		return args, true
	end

	-- Skip Dialogue on (MrJack rebuild):
	-- - strip [y/n] / [gamepad]
	-- - drop [pma] lines
	-- - keep [ma] lines and force call
	-- - normal lines: collect but leave callOriginal false so wrapper suppresses original
	local out = {}
	local callOriginal = false
	for i = 1, #args do
		local value = args[i]
		if type(value) ~= "string" then
			out[#out + 1] = value
		else
			local s = value
			local lower5 = string.lower(string.sub(s, 1, 5))
			local lower9 = string.lower(string.sub(s, 1, 9))

			if lower5 == "[y/n]" then
				s = string.sub(s, 6)
				callOriginal = true
			elseif lower9 == "[gamepad]" then
				s = string.sub(s, 10)
				callOriginal = true
			end

			local prefix4 = string.lower(string.sub(s, 1, 4))
			local prefix5 = string.lower(string.sub(s, 1, 5))
			if prefix4 == "[ma]" and prefix5 ~= "[pma]" then
				out[#out + 1] = value
				callOriginal = true
			elseif prefix5 == "[pma]" then
				-- Drop MrJack private/meta lines.
			else
				out[#out + 1] = s
			end
		end
	end

	return out, callOriginal
end

_G.F.jackNpcChatHandlerInvoke = function(original, ...)
	_G.F.syncJackMiscSettings()
	local packed = { ... }
	local first, callOriginal = _G.F.processJackNpcChatSay(packed)

	-- MrJack: return the boolean auto-answer without showing the prompt.
	if first == "Y/N" then
		return callOriginal
	end

	-- MrJack: when Skip Dialogue swallows a line, do not call original.
	if not callOriginal then
		return
	end

	local chat = type(_G._p) == "table" and _G._p.NPCChat or nil
	if type(chat) == "table" and _G.jackMiscSettings["Skip Dialogue"] then
		chat.fastForward = true
	end

	_G.F.jackEnterGameContext()
	if type(first) == "table" then
		return original(unpack(first))
	end
	return original(...)
end

_G.F.wrapJackNpcChatHandler = function(host, methodName)
	if type(host) ~= "table" then
		return
	end

	local originals = _G.jackNpcChatHookOriginals[host]
	local original = (type(originals) == "table" and originals[methodName]) or host[methodName]
	if type(original) ~= "function" then
		return
	end

	_G.jackNpcChatHookOriginals[host] = _G.jackNpcChatHookOriginals[host] or {}
	_G.jackNpcChatHookOriginals[host][methodName] = original
	host[methodName] = function(...)
		return _G.F.jackNpcChatHandlerInvoke(original, ...)
	end
end

_G.F.jackInstallSwitchMonsterBusyHook = function()
	if not _G.F.ensureP() then
		return false
	end

	local battleGui = _G.F.safeTableGet(_G._p, "BattleGui")
	if type(battleGui) ~= "table" or type(battleGui.switchMonster) ~= "function" then
		return false
	end

	if battleGui.__jackSwitchMonsterHooked then
		return true
	end

	local original = battleGui.switchMonster
	battleGui.switchMonster = function(self, ...)
		local packed = { ... }
		local latch = packed[3] ~= false
		if latch then
			_G.jackMoveBusy = true
		end

		_G.F.jackEnterGameContext()
		local results = { pcall(original, self, ...) }

		if latch then
			_G.jackMoveBusy = false
		end

		if results[1] then
			return unpack(results, 2)
		end

		-- Propagate real switchMonster failures so callers don't treat them as success.
		error(results[2], 0)
	end

	battleGui.__jackSwitchMonsterHooked = true
	_G.jackSwitchMonsterOriginal = original
	return true
end

_G.jackFastBattleHookOriginals = _G.jackFastBattleHookOriginals or {}

_G.F.jackWrapNamedMethod = function(host, methodName, wrapperFactory)
	if type(host) ~= "table" or type(methodName) ~= "string" then
		return false
	end

	_G.jackFastBattleHookOriginals[host] = _G.jackFastBattleHookOriginals[host] or {}
	local original = _G.jackFastBattleHookOriginals[host][methodName] or host[methodName]
	if type(original) ~= "function" then
		return false
	end

	_G.jackFastBattleHookOriginals[host][methodName] = original
	host[methodName] = wrapperFactory(original)
	return true
end

_G.F.jackInstallFastBattleHooks = function()
	if not _G.F.ensureP() then
		return false
	end

	local battleGui = _G.F.safeTableGet(_G._p, "BattleGui")
	if type(battleGui) == "table" then
		for _, methodName in ipairs({
			"animWeather", "animStatus", "animAbility", "animBoost", "animHit", "animMove",
		}) do
			_G.F.jackWrapNamedMethod(battleGui, methodName, function(original)
				return function(...)
					if _G.fastForwardEnabled then
						return
					end
					_G.F.jackEnterGameContext()
					return original(...)
				end
			end)
		end

		_G.F.jackWrapNamedMethod(battleGui, "setCameraIfLookingAway", function(original)
			return function(self, battle, ...)
				if type(battle) == "table" and _G.fastForwardEnabled then
					battle.fastForward = true
				end
				_G.F.jackEnterGameContext()
				return original(self, battle, ...)
			end
		end)
	end

	local roundedFrame = _G.F.safeTableGet(_G._p, "RoundedFrame")
	if type(roundedFrame) == "table" then
		_G.F.jackWrapNamedMethod(roundedFrame, "setFillbarRatio", function(original)
			return function(self, a, b, animate, ...)
				if _G.fastForwardEnabled and (_G.F.jackGetBattle() or _G.F.getCurrentBattle()) then
					animate = false
				end
				_G.F.jackEnterGameContext()
				return original(self, a, b, animate, ...)
			end
		end)
	end

	local function wrapFastForwardBracket(host, methodName, battleIndex)
		_G.F.jackWrapNamedMethod(host, methodName, function(original)
			return function(...)
				local packed = { ... }
				local owner = packed[battleIndex]
				local battle = type(owner) == "table" and (owner.battle or owner) or nil
				if type(battle) == "table" and _G.fastForwardEnabled then
					-- Keep fastForward latched for the whole battle while Fast Battle
					-- is on. Restoring false after every anim was killing turbo speed.
					battle.fastForward = true
				end
				_G.F.jackEnterGameContext()
				local results = { pcall(original, ...) }
				if results[1] then
					return unpack(results, 2)
				end
			end
		end)
	end

	local sprite = _G.F.safeTableGet(_G._p, "BattleClientSprite")
	if type(sprite) == "table" then
		for _, methodName in ipairs({
			"animFaint", "animSummon", "animUnsummon", "monsterIn", "monsterOut",
			"animEmulate", "animScapegoat", "animScapegoatIn", "animScapegoatOut",
			"animScapegoatFade", "animRecolor",
		}) do
			wrapFastForwardBracket(sprite, methodName, 1)
		end
	end

	local side = _G.F.safeTableGet(_G._p, "BattleClientSide")
	if type(side) == "table" then
		for _, methodName in ipairs({ "switchOut", "faint", "swapTo", "dragIn" }) do
			wrapFastForwardBracket(side, methodName, 1)
		end
	end

	return true
end

_G.F.installJackStyleGameplayHooks = function()
	if not _G.F.ensureP() then
		return false
	end

	_G.F.syncJackMiscSettings()
	_G.F.jackInstallIgnoreNpcBattleHook()
	_G.F.jackInstallSwitchMonsterBusyHook()
	_G.F.jackInstallFastBattleHooks()

	local menu = _G.F.safeTableGet(_G._p, "Menu")
	local mastery = type(menu) == "table" and _G.F.safeTableGet(menu, "mastery") or nil
	if type(mastery) == "table" and type(mastery.showProgressUpdate) == "function" then
		if not _G.showProgressHookOriginal then
			_G.showProgressHookOriginal = mastery.showProgressUpdate
		end
		mastery.showProgressUpdate = function(...)
			local args = { ... }
			-- Always feed MasteryAutomation even when the report UI is suppressed.
			pcall(function()
				local automation = _G.MasteryAutomation
				if type(automation) == "table" and type(automation.onProgressUpdate) == "function" then
					-- Game calls mastery:showProgressUpdate(report, embedded) → first arg is self.
					local report = args[1]
					local embedded = args[2]
					if report == mastery or (type(report) == "table" and type(report.showProgressUpdate) == "function") then
						report = args[2]
						embedded = args[3]
					end
					automation:onProgressUpdate(report, embedded)
				end
			end)
			_G.F.syncJackMiscSettings()
			if _G.jackMiscSettings.NoProgress or _G.disableShowProgressEnabled then
				return
			end
			_G.F.jackEnterGameContext()
			return _G.showProgressHookOriginal(...)
		end
	end

	local chat = _G.F.safeTableGet(_G._p, "NPCChat")
	if type(chat) == "table" then
		for _, methodName in ipairs({ "Say", "say" }) do
			_G.F.wrapJackNpcChatHandler(chat, methodName)
		end
	end

	local battleGui = _G.F.safeTableGet(_G._p, "BattleGui")
	if type(battleGui) == "table" then
		_G.F.wrapJackNpcChatHandler(battleGui, "message")
	end

	return true
end

_G.F.restoreJackStyleGameplayHooks = function()
	if not _G.F.ensureP() then
		return
	end

	local menu = _G.F.safeTableGet(_G._p, "Menu")
	local mastery = type(menu) == "table" and _G.F.safeTableGet(menu, "mastery") or nil
	if type(mastery) == "table" and _G.showProgressHookOriginal then
		pcall(function()
			mastery.showProgressUpdate = _G.showProgressHookOriginal
		end)
		_G.showProgressHookOriginal = nil
	end

	for host, methods in pairs(_G.jackNpcChatHookOriginals) do
		if type(host) == "table" and type(methods) == "table" then
			for methodName, original in pairs(methods) do
				if type(original) == "function" then
					pcall(function()
						host[methodName] = original
					end)
				end
			end
		end
	end
	_G.jackNpcChatHookOriginals = {}

	for host, methods in pairs(_G.jackFastBattleHookOriginals) do
		if type(host) == "table" and type(methods) == "table" then
			for methodName, original in pairs(methods) do
				if type(original) == "function" then
					pcall(function()
						host[methodName] = original
					end)
				end
			end
		end
	end
	_G.jackFastBattleHookOriginals = {}

	local battleGui = _G.F.safeTableGet(_G._p, "BattleGui")
	if type(battleGui) == "table" and type(_G.jackSwitchMonsterOriginal) == "function" then
		pcall(function()
			battleGui.switchMonster = _G.jackSwitchMonsterOriginal
			battleGui.__jackSwitchMonsterHooked = nil
		end)
		_G.jackSwitchMonsterOriginal = nil
	end

	local bitBuffer = _G.F.safeTableGet(_G._p, "BitBuffer")
	if type(bitBuffer) == "table" and type(_G.jackBitBufferGetBitOriginal) == "function" then
		pcall(function()
			bitBuffer.GetBit = _G.jackBitBufferGetBitOriginal
			bitBuffer.__jackIgnoreNpcHooked = nil
		end)
		_G.jackBitBufferGetBitOriginal = nil
	end

	local options = type(menu) == "table" and _G.F.safeTableGet(menu, "options") or nil
	if type(options) == "table" and _G.resetLastUnstuckHookOriginal then
		pcall(function()
			options.resetLastUnstuckTick = _G.resetLastUnstuckHookOriginal
		end)
		_G.resetLastUnstuckHookOriginal = nil
	end

	for module, originals in pairs(_G.battleTheatrePuzzleHookOriginals) do
		if type(module) == "table" and type(originals) == "table" then
			pcall(function()
				if originals.enablePuzzleControls then
					module.enablePuzzleControls = originals.enablePuzzleControls
				end
				if originals.EnablePuzzleControls then
					module.EnablePuzzleControls = originals.EnablePuzzleControls
				end
			end)
		end
	end
	_G.battleTheatrePuzzleHookOriginals = {}
end

_G.F.applyNoUnstuckCooldown = function()
	if not _G.F.ensureP() then
		return false
	end

	for _, module in ipairs({
		_G.F.safeTableGet(_G._p, "MasterControl"),
		type(_G._p.Menu) == "table" and _G.F.safeTableGet(_G._p.Menu, "unstuck") or nil,
		_G.F.safeTableGet(_G._p, "Unstuck"),
	}) do
		if type(module) == "table" then
			for _, key in ipairs({ "unstuckCooldown", "UnstuckCooldown", "lastUnstuck", "LastUnstuck", "unstuckAt", "nextUnstuckAt", "_unstuckCooldown" }) do
				pcall(function()
					module[key] = 0
				end)
			end
		end
	end

	return true
end

_G.F.rejoinServer = function()
	local teleportService = game:GetService("TeleportService")
	local ok, err = pcall(function()
		teleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, _G.Player)
	end)
	return ok, ok and nil or tostring(err)
end

_G.F.getPublicServers = function(cursor)
	local url = string.format(
		"https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Asc&limit=100%s",
		tostring(game.PlaceId),
		cursor and ("&cursor=" .. _G.HttpService:UrlEncode(cursor)) or ""
	)

	local ok, body = pcall(function()
		return game:HttpGet(url)
	end)
	if not ok then
		return nil, tostring(body)
	end

	local decodeOk, data = pcall(function()
		return _G.HttpService:JSONDecode(body)
	end)
	if not decodeOk or type(data) ~= "table" then
		return nil, "Could not decode server list."
	end

	return data
end

_G.F.teleportToServer = function(serverId)
	local teleportService = game:GetService("TeleportService")
	local ok, err = pcall(function()
		teleportService:TeleportToPlaceInstance(game.PlaceId, serverId, _G.Player)
	end)
	return ok, ok and nil or tostring(err)
end

_G.F.switchServer = function(findMostEmpty)
	local bestServer = nil
	local cursor = nil

	for _ = 1, findMostEmpty and 5 or 1 do
		local data, reason = _G.F.getPublicServers(cursor)
		if not data then
			return false, reason
		end

		for _, server in ipairs(data.data or {}) do
			if server.id ~= game.JobId and tonumber(server.playing) and tonumber(server.maxPlayers)
				and tonumber(server.playing) < tonumber(server.maxPlayers) then
				if not bestServer
					or (findMostEmpty and tonumber(server.playing) < tonumber(bestServer.playing))
					or (not findMostEmpty and math.random() < 0.35) then
					bestServer = server
				end
			end
		end

		cursor = data.nextPageCursor
		if not cursor then
			break
		end
	end

	if not bestServer then
		return false, "No joinable server found."
	end

	return _G.F.teleportToServer(bestServer.id)
end

-- "Disable Saving" rides the game's cutscene state: while a cutscene is marked
-- active the game suppresses saving. Toggle ON = StartCutscene, OFF = EndCutscene.
_G.F.setSavingDisabled = function(value)
	local enabled = value and true or false

	-- Early return matters: OrionLib fires toggle callbacks during AddToggle
	-- (creation), and an error thrown there aborts building the rest of the
	-- tab. With Default=false this makes the creation-time call a no-op.
	if _G.savingDisabled == enabled then
		return true
	end

	if type(_G._p) ~= "table" then
		local ok, found = pcall(_G.F.findP)
		_G._p = ok and found or nil
	end

	local cutsceneManager = type(_G._p) == "table" and _G.F.safeTableGet(_G._p, "CutsceneManager") or nil
	local methodName = enabled and "StartCutscene" or "EndCutscene"
	local method = type(cutsceneManager) == "table" and _G.F.safeTableGet(cutsceneManager, methodName) or nil

	if type(method) ~= "function" then
		return false, "CutsceneManager." .. methodName .. " is not available."
	end

	local ok, err = pcall(function()
		method(cutsceneManager)
	end)

	if not ok then
		return false, tostring(err)
	end

	_G.savingDisabled = enabled
	return true
end

_G.F.callBattleCameraMethod = function(methodName, battle)
	if type(_G._p) ~= "table" then
		return
	end

	local battleCamera = _G.F.safeTableGet(_G._p, "BattleCamera")
	local method = type(battleCamera) == "table" and _G.F.safeTableGet(battleCamera, methodName) or nil
	if type(method) ~= "function" then
		return
	end

	if pcall(function()
		method(battleCamera, battle)
	end) then
		return
	end

	if pcall(function()
		method(battleCamera)
	end) then
		return
	end

	pcall(function()
		method(battle)
	end)
end

-- The game's idle battle camera (BattleCamera.startIdleCamera) pans between the
-- battlers with cinematic tweens that keep reading battle.CoordinateFrame1/2 and
-- the side sprites every frame. Our automations end/tear down battles the instant
-- they're runnable, so those fields go nil underneath the camera and its
-- render-step callbacks spam "attempt to index nil with 'p'/'Position'/'Y'".
--
-- One hook on _p.BattleCamera covers every battle mode (static, encounter,
-- trainer, fishing, catch). We (1) pcall-guard setCamera/setCameraIfLookingAway
-- so a torn-down battle can never error inside a render step, and (2) skip the
-- purely-cosmetic idle camera entirely while automation is active.
_G.battleCameraHooked = false

_G.F.shouldSuppressBattleCameraIdle = function()
	if _G.fastForwardEnabled
		or _G.autoEncounterEnabled
		or _G.autoEncounterPausedBattle ~= nil
		or _G.autoFishingEnabled
		or _G.autoTrainerEnabled
		or _G.autoCatchEnabled then
		return true
	end

	local staticActive = false
	pcall(function()
		staticActive = _G.StaticAutomation and _G.StaticAutomation:isAutomationActive() or false
	end)

	return staticActive
end

_G.F.installBattleCameraSafetyHooks = function()
	if _G.battleCameraHooked then
		return
	end

	if type(_G._p) ~= "table" then
		_G._p = _G.F.findP()
	end

	local battleCamera = type(_G._p) == "table" and _G.F.safeTableGet(_G._p, "BattleCamera") or nil
	if type(battleCamera) ~= "table" then
		return
	end

	local originalSetCamera = _G.F.safeTableGet(battleCamera, "setCamera")
	if type(originalSetCamera) == "function" and not battleCamera.__llsploitSetCameraGuard then
		_G.F.safeTableSet(battleCamera, "setCamera", function(...)
			pcall(originalSetCamera, ...)
		end)
		battleCamera.__llsploitSetCameraGuard = true
	end

	local originalLookAway = _G.F.safeTableGet(battleCamera, "setCameraIfLookingAway")
	if type(originalLookAway) == "function" and not battleCamera.__llsploitLookAwayGuard then
		_G.F.safeTableSet(battleCamera, "setCameraIfLookingAway", function(...)
			pcall(originalLookAway, ...)
		end)
		battleCamera.__llsploitLookAwayGuard = true
	end

	local originalStartIdle = _G.F.safeTableGet(battleCamera, "startIdleCamera")
	if type(originalStartIdle) == "function" and not battleCamera.__llsploitStartIdleGuard then
		_G.F.safeTableSet(battleCamera, "startIdleCamera", function(...)
			if _G.F.shouldSuppressBattleCameraIdle() then
				return
			end
			pcall(originalStartIdle, ...)
		end)
		battleCamera.__llsploitStartIdleGuard = true
	end

	_G.battleCameraHooked = true
end

_G.F.clearCurrentBattleReference = function(battle)
	if type(_G._p) ~= "table" or type(battle) ~= "table" then
		return
	end

	for _, containerName in ipairs({ "Battle", "BattleClient" }) do
		local container = _G.F.safeTableGet(_G._p, containerName)
		if type(container) == "table" and _G.F.safeTableGet(container, "currentBattle") == battle then
			_G.F.safeTableSet(container, "currentBattle", nil)
		end
	end
end

_G.F.releaseFinishedBattle = function(battle)
	if type(battle) ~= "table" then
		return
	end

	if _G.F.getCurrentBattle() == battle and battle.ended ~= true then
		return
	end

	_G.F.clearBattleRunTiming(battle)
	if type(_G.F.clearEncounterFastForward) == "function" then
		_G.F.clearEncounterFastForward(battle)
	else
		_G.F.setBattleFastForward(false, battle)
	end

	_G.F.callBattleCameraMethod("stopIdleCamera", battle)
	_G.F.callBattleCameraMethod("StopIdleCamera", battle)

	pcall(function()
		_G.RunService:UnbindFromRenderStep("BattleCamera")
	end)

	_G.F.clearCurrentBattleReference(battle)

	if type(_G.F.ensureWalkEnabled) == "function" then
		pcall(_G.F.ensureWalkEnabled)
	end
end

_G.F.releaseBattleAutomationForCapture = function(battle)
	if type(battle) ~= "table" then
		return
	end

	_G.F.clearBattleRunTiming(battle)
	if type(_G.F.clearEncounterFastForward) == "function" then
		_G.F.clearEncounterFastForward(battle)
	else
		_G.F.applyBattleAnimationFastForward(battle, false, false)
		_G.F.setBattleFastForward(false, battle)
	end
end

_G.F.setAutoEncounterToggleState = function(value)
	if _G.configUi.autoEncounterToggle and type(_G.configUi.autoEncounterToggle.Set) == "function" then
		pcall(function()
			_G.configUi.autoEncounterToggle:Set(value and true or false)
		end)
	end
end

_G.F.pauseAutoEncounterForBattle = function(battle, displayName, reason, notificationTitle)
	if type(battle) ~= "table" then
		return false
	end

	if _G.autoEncounterPausedBattle == battle then
		return true
	end

	_G.autoEncounterPausedBattle = battle
	_G.autoEncounterPausedDisplayName = displayName
	_G.autoEncounterPausedReason = reason

	_G.F.releaseBattleAutomationForCapture(battle)
	_G.autoEncounterEnabled = false
	_G.F.setAutoEncounterToggleState(false)

	pcall(function()
		local content
		if reason and reason ~= "" and reason ~= "Target" then
			content = string.format(
				"Found %s (%s). Auto Encounter paused until this encounter ends.",
				tostring(displayName),
				tostring(reason)
			)
		else
			content = string.format(
				"Found %s. Auto Encounter paused until this encounter ends.",
				tostring(displayName)
			)
		end

		_G.OrionLib:MakeNotification({
			Name = notificationTitle or "Auto Encounter Paused",
			Content = content,
			Time = 8,
		})
	end)

	return true
end

_G.F.resumeAutoEncounterAfterPausedBattle = function(battle)
	if not _G.autoEncounterPausedBattle then
		return false
	end

	if battle and _G.autoEncounterPausedBattle ~= battle then
		return false
	end

	local displayName = _G.autoEncounterPausedDisplayName or "encounter"
	_G.autoEncounterPausedBattle = nil
	_G.autoEncounterPausedDisplayName = nil
	_G.autoEncounterPausedReason = nil

	-- Match Farm reference: leave Auto Encounter off so the player can deal
	-- with the special manually and re-enable when ready.
	pcall(function()
		_G.OrionLib:MakeNotification({
			Name = "Special Encounter Ended",
			Content = string.format(
				"%s encounter finished. Auto Encounter stays off until you turn it on.",
				tostring(displayName)
			),
			Time = 5,
		})
	end)

	return true
end

_G.F.pauseNaturalRunForSpecialBattle = function(battle)
	if type(battle) ~= "table" or not _G.F.hasWildFoeLoaded(battle) then
		return false
	end

	if _G.naturalRunPausedSpecialBattle == battle then
		return true
	end

	local foe, specialValue, specialReason = _G.F.getWildSpecialFoeForStop(battle)
	if not foe then
		return false
	end

	_G.naturalRunPausedSpecialBattle = battle

	local displayName = _G.F.getEncounterFoeSpeciesName(foe)
	if displayName == "" then
		displayName = tostring(foe.name or foe.species or "wild Loomian")
	end

	return _G.F.pauseAutoEncounterForBattle(battle, displayName, specialReason, "Auto Encounter Paused")
end

_G.F.clearNaturalRunSpecialPause = function(battle)
	if not battle or _G.naturalRunPausedSpecialBattle == battle then
		_G.naturalRunPausedSpecialBattle = nil
	end

	if not battle or _G.encounterTargetStopBattle == battle then
		_G.encounterTargetStopBattle = nil
	end
end

_G.F.setTemporaryBattleFlag = function(object, key, value, resetDelay)
	if type(object) ~= "table" then
		return
	end

	if not _G.F.safeTableSet(object, key, value) then
		return
	end

	task.delay(resetDelay or 0.35, function()
		if _G.F.safeTableGet(object, key) == value then
			_G.F.safeTableSet(object, key, false)
		end
	end)
end

_G.F.skipEncounterCutscene = function(battle)
	if type(battle) ~= "table" then
		return
	end

	if type(_G.F.isEncounterAutomationActive) == "function" and _G.F.isEncounterAutomationActive() then
		return
	end

	if type(_G.F.shouldProtectWildEncounterIntro) == "function" and _G.F.shouldProtectWildEncounterIntro(battle) then
		return
	end

	if type(_G.F.shouldSkipWildEncounterIntro) == "function" and not _G.F.shouldSkipWildEncounterIntro(battle) then
		return
	end

	_G.F.applyBattleAnimationFastForward(battle, false)
	_G.F.setTemporaryBattleFlag(battle, "skipping", true, 0.35)
	_G.F.setTemporaryBattleFlag(battle, "skipRequested", true, 0.35)
	_G.F.setTemporaryBattleFlag(battle, "skipIntroRequested", true, 0.35)

	_G.F.callMethodsIfPresent(battle, {
		"skipIntro", "SkipIntro",
		"skipCutscene", "SkipCutscene",
		"skip", "Skip",
		"finishIntro", "FinishIntro"
	})

	local scene = _G.F.safeTableGet(battle, "scene")
	if type(scene) == "table" then
		_G.F.applyFastForwardFlagsToTable(scene, true)
		_G.F.setTemporaryBattleFlag(scene, "skipping", true, 0.35)

		_G.F.callMethodsIfPresent(scene, {
			"skip", "Skip",
			"finish", "Finish",
			"skipIntro", "SkipIntro"
		})
	end

	if type(_G._p) == "table" and type(_G._p.NPCChat) == "table" then
		pcall(function()
			_G._p.NPCChat.fastForward = true
			_G._p.NPCChat.skipping = true
		end)

		_G.F.callMethodsIfPresent(_G._p.NPCChat, {
			"advance", "Advance",
			"next", "Next",
			"skip", "Skip",
			"close", "Close",
			"finish", "Finish"
		})
	end
end

_G.F.jackTrainerChatNeedsSoftAdvance = function()
	-- While any Battleable Trainer is selected, never choose-No / clear chat.
	-- That cancelled rematch [y/n] between fights (isChatting flicker) and was
	-- a major Auto Trainer flake source.
	if _G.F.jackIsTrainerSelected and _G.F.jackIsTrainerSelected() then
		return true
	end

	local phase = _G.F.jackGetTrainerRuntime().phase
	return phase == "starting"
		or phase == "awaiting_battle"
		or phase == "healing"
		or phase == "cooldown"
		or _G.jackTrainerStartPending == true
		or _G.jackTrainerStartInFlight == true
end

-- Advance NPC chat without answering [y/n] or clearing the prompt. Rematch
-- accept is owned by the dialogue rewrite hook (returns "Y/N").
_G.F.jackSoftAdvanceTrainerChat = function()
	if type(_G._p) ~= "table" then
		_G._p = _G.F.findP()
	end
	if type(_G._p) ~= "table" or type(_G._p.NPCChat) ~= "table" then
		return
	end

	pcall(function()
		_G._p.NPCChat.fastForward = true
		_G._p.NPCChat.skipping = true
		_G._p.NPCChat.TextSpeedMultiplier = 100
	end)

	pcall(function()
		if type(_G._p.NPCChat.manualAdvance) == "function"
			and (type(_G._p.NPCChat.isAwaitingManualAdvance) ~= "function" or _G._p.NPCChat:isAwaitingManualAdvance()) then
			_G._p.NPCChat:manualAdvance()
		end
	end)

	_G.F.callMethodsIfPresent(_G._p.NPCChat, {
		"manualAdvance", "ManualAdvance",
		"advance", "Advance",
		"next", "Next",
		"skip", "Skip",
		"continue", "Continue"
	})
end

_G.F.skipTrainerText = function(opts)
	opts = type(opts) == "table" and opts or {}
	local soft = opts.soft == true or _G.F.jackTrainerChatNeedsSoftAdvance()

	if soft then
		_G.F.jackSoftAdvanceTrainerChat()
		return
	end

	if type(_G._p) ~= "table" then
		_G._p = _G.F.findP()
	end

	if type(_G._p) ~= "table" or type(_G._p.NPCChat) ~= "table" then
		return
	end

	pcall(function()
		_G._p.NPCChat.fastForward = true
		_G._p.NPCChat.skipping = true
	end)

	-- Only auto-answer No outside rematch/start windows. Choosing No during a
	-- rematch [y/n] was a major Auto Trainer flake source.
	pcall(function()
		for _, methodName in ipairs({
			"choose", "Choose",
			"answer", "Answer",
			"respond", "Respond",
			"select", "Select",
			"selectOption", "SelectOption",
			"optionChosen", "OptionChosen"
		}) do
			local method = _G.F.safeTableGet(_G._p.NPCChat, methodName)
			if type(method) == "function" then
				pcall(function()
					method(_G._p.NPCChat, false)
				end)
				pcall(function()
					method(_G._p.NPCChat, "No")
				end)
				pcall(function()
					method(_G._p.NPCChat, 2)
				end)
			end
		end
	end)

	pcall(function()
		if type(_G._p.NPCChat.isChatting) == "function" and _G._p.NPCChat:isChatting() then
			_G._p.NPCChat:clear()
		end
	end)

	pcall(function()
		if type(_G._p.NPCChat.manualAdvance) == "function"
			and (type(_G._p.NPCChat.isAwaitingManualAdvance) ~= "function" or _G._p.NPCChat:isAwaitingManualAdvance()) then
			_G._p.NPCChat:manualAdvance()
		end
	end)

	_G.F.callMethodsIfPresent(_G._p.NPCChat, {
		"manualAdvance", "ManualAdvance",
		"advance", "Advance",
		"next", "Next",
		"skip", "Skip",
		"close", "Close",
		"finish", "Finish",
		"continue", "Continue"
	})
end

_G.F.clickThroughNpcChat = function()
	if _G.F.jackTrainerChatNeedsSoftAdvance() then
		_G.F.jackSoftAdvanceTrainerChat()
		return
	end

	_G.F.skipTrainerText()

	pcall(function()
		if type(_G._p) ~= "table" then
			_G._p = _G.F.findP()
		end

		if type(_G._p) == "table" and type(_G._p.NPCChat) == "table" then
			_G._p.NPCChat.TextSpeedMultiplier = 100

			if type(_G._p.NPCChat.isChatting) == "function" and _G._p.NPCChat:isChatting() and type(_G._p.NPCChat.clear) == "function" then
				_G._p.NPCChat:clear()
			end
		end
	end)
end

-- Mastery report ("Mastery Progress") appears after a battle grants a mastery
-- level-up. In doTrainerBattle the game calls mastery:showProgressUpdate(...)
-- synchronously and blocks on the report's OK button, so a level-up would
-- otherwise freeze Auto Trainer until the user clicks OK manually.
--
-- The report text is rendered per-glyph (Utilities.Write), so it has no readable
-- .Text to match on. We key off the report's fake-watch ImageButton
-- (rbxassetid://1935359631, created only by Menu:createFakeWatch, which is used
-- only by the mastery report), then look for a visible "OK" label when present
-- and otherwise click the bottom-right actionable button inside the report.
_G.MASTERY_WATCH_IMAGE = "rbxassetid://1935359631"
_G.MASTERY_SCROLL_TOP_IMAGE = "rbxassetid://3763595294"
_G.masteryReportLastClickAt = 0
_G.masteryReportOkFirstSeenAt = 0
_G.masteryReportOkButton = nil

_G.F.normalizeGuiSearchText = function(value)
	local text = string.lower(tostring(value or ""))
	text = string.gsub(text, "%s+", " ")
	text = string.gsub(text, "[^%w%s]", "")
	return string.gsub(text, "^%s*(.-)%s*$", "%1")
end

_G.F.guiTextLooksLikeOk = function(value)
	local normalized = _G.F.normalizeGuiSearchText(value)
	if normalized == "" then
		return false
	end

	if normalized == "ok" or normalized == "buttona ok" then
		return true
	end

	return string.find(normalized, " ok", 1, true) ~= nil
		or string.find(normalized, "ok ", 1, true) ~= nil
		or string.find(normalized, "buttona ok", 1, true) ~= nil
end

_G.F.findAncestorGuiButton = function(item)
	local current = item

	while current do
		if current:IsA("GuiButton") then
			return current
		end

		current = current.Parent
	end

	return nil
end

_G.F.collectGuiTextSnapshot = function(root)
	if typeof(root) ~= "Instance" then
		return ""
	end

	local parts = {}
	local ok, descendants = pcall(function()
		return root:GetDescendants()
	end)

	if not ok then
		return ""
	end

	for _, item in ipairs(descendants) do
		if _G.F.isGuiChainVisible(item) then
			if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
				local okText, text = pcall(function()
					return item.Text
				end)

				if okText and type(text) == "string" and text ~= "" then
					table.insert(parts, text)
				end
			end

			local okContent, contentText = pcall(function()
				return item.ContentText
			end)

			if okContent and type(contentText) == "string" and contentText ~= "" then
				table.insert(parts, contentText)
			end
		end
	end

	return table.concat(parts, " ")
end

_G.F.getMasteryGuiContainers = function()
	local containers = {}
	local seen = {}

	local function add(container)
		if typeof(container) == "Instance" and not seen[container] then
			seen[container] = true
			table.insert(containers, container)
		end
	end

	if type(_G._p) ~= "table" then
		_G._p = _G.F.findP()
	end

	if type(_G._p) == "table" then
		local utilities = _G.F.safeTableGet(_G._p, "Utilities")
		add(type(utilities) == "table" and _G.F.safeTableGet(utilities, "frontGui") or nil)

		local menu = _G.F.safeTableGet(_G._p, "Menu")
		add(type(menu) == "table" and _G.F.safeTableGet(menu, "frontContainer") or nil)
	end

	pcall(function()
		local playerGui = _G.Player and _G.Player:FindFirstChildOfClass("PlayerGui")
		add(playerGui)
	end)

	return containers
end

_G.F.getMasteryReportRoot = function()
	for _, container in ipairs(_G.F.getMasteryGuiContainers()) do
		local ok, descendants = pcall(function()
			return container:GetDescendants()
		end)

		if ok then
			for _, item in ipairs(descendants) do
				if item:IsA("ImageButton") and item.Image == _G.MASTERY_WATCH_IMAGE and _G.F.isGuiChainVisible(item) then
					return item
				end
			end
		end
	end

	for _, container in ipairs(_G.F.getMasteryGuiContainers()) do
		local ok, descendants = pcall(function()
			return container:GetDescendants()
		end)

		if ok then
			for _, item in ipairs(descendants) do
				if item:IsA("ScrollingFrame")
					and item.TopImage == _G.MASTERY_SCROLL_TOP_IMAGE
					and _G.F.isGuiChainVisible(item) then
					local current = item.Parent

					while current do
						if current:IsA("ImageButton") and current.Image == _G.MASTERY_WATCH_IMAGE then
							return current
						end

						current = current.Parent
					end
				end
			end
		end
	end

	return nil
end

_G.F.findMasteryReportOkButtonByText = function(reportRoot)
	local roots = {}

	if typeof(reportRoot) == "Instance" then
		table.insert(roots, reportRoot)
	else
		for _, container in ipairs(_G.F.getMasteryGuiContainers()) do
			table.insert(roots, container)
		end
	end

	for _, root in ipairs(roots) do
		local ok, descendants = pcall(function()
			return root:GetDescendants()
		end)

		if ok then
			for _, item in ipairs(descendants) do
				if _G.F.isGuiChainVisible(item) then
					local itemText = nil

					if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
						local okText, text = pcall(function()
							return item.Text
						end)

						if okText then
							itemText = text
						end
					end

					if not itemText then
						local okContent, contentText = pcall(function()
							return item.ContentText
						end)

						if okContent then
							itemText = contentText
						end
					end

					if _G.F.guiTextLooksLikeOk(itemText) then
						local button = item:IsA("GuiButton") and item or _G.F.findAncestorGuiButton(item)
						if button then
							return button
						end
					end
				end
			end
		end
	end

	return nil
end

_G.F.findMasteryReportOkButton = function(reportRoot)
	if typeof(reportRoot) ~= "Instance" then
		return _G.F.findMasteryReportOkButtonByText(nil)
	end

	local textButton = _G.F.findMasteryReportOkButtonByText(reportRoot)
	if textButton then
		return textButton
	end

	local ok, descendants = pcall(function()
		return reportRoot:GetDescendants()
	end)

	if not ok then
		return nil
	end

	local reportPos = reportRoot.AbsolutePosition
	local reportSize = reportRoot.AbsoluteSize
	local reportBottom = reportPos.Y + reportSize.Y
	local bestButton = nil
	local bestScore = -math.huge

	for _, item in ipairs(descendants) do
		if item ~= reportRoot and item:IsA("GuiButton") and _G.F.isGuiChainVisible(item) then
			local itemText = _G.F.collectGuiTextSnapshot(item)
			if _G.F.guiTextLooksLikeOk(itemText) then
				return item
			end

			local pos = item.AbsolutePosition
			local size = item.AbsoluteSize
			if size.X > 0 and size.Y > 0 then
				local centerX = pos.X + (size.X / 2)
				local centerY = pos.Y + (size.Y / 2)
				local inLowerHalf = centerY >= reportPos.Y + (reportSize.Y * 0.5)
				local inRightSide = centerX >= reportPos.X + (reportSize.X * 0.45)
				local nearReportBottom = pos.Y + size.Y >= reportBottom - math.max(reportSize.Y * 0.2, 24)

				if inLowerHalf and inRightSide and nearReportBottom then
					local score = centerX + (centerY * 0.01)
					if score > bestScore then
						bestScore = score
						bestButton = item
					end
				end
			end
		end
	end

	if bestButton then
		return bestButton
	end

	local fallbackY = -math.huge

	for _, item in ipairs(descendants) do
		if item ~= reportRoot and item:IsA("GuiButton") and _G.F.isGuiChainVisible(item) then
			local y = item.AbsolutePosition.Y
			if y > fallbackY then
				fallbackY = y
				bestButton = item
			end
		end
	end

	return bestButton
end

_G.F.isMasteryReportVisible = function()
	local reportRoot = _G.F.getMasteryReportRoot()
	if reportRoot then
		return true
	end

	for _, container in ipairs(_G.F.getMasteryGuiContainers()) do
		local snapshot = _G.F.collectGuiTextSnapshot(container)
		if string.find(_G.F.normalizeGuiSearchText(snapshot), "mastery progress", 1, true) then
			return true
		end
	end

	return false
end

_G.F.dismissMasteryReport = function()
	if not _G.F.isMasteryReportVisible() then
		_G.masteryReportOkFirstSeenAt = 0
		_G.masteryReportOkButton = nil
		return false
	end

	local reportRoot = _G.F.getMasteryReportRoot()
	local okButton = _G.F.findMasteryReportOkButton(reportRoot)
	if not okButton then
		_G.masteryReportOkFirstSeenAt = 0
		_G.masteryReportOkButton = nil
		return false
	end

	local now = os.clock()
	if okButton ~= _G.masteryReportOkButton then
		_G.masteryReportOkButton = okButton
		_G.masteryReportOkFirstSeenAt = now
		return false
	end

	if now - _G.masteryReportOkFirstSeenAt < 0.2 then
		return false
	end

	if now - _G.masteryReportLastClickAt < 0.4 then
		return false
	end
	_G.masteryReportLastClickAt = now

	return _G.F.activateGuiButton(okButton) and true or false
end

_G.F.isTrainerSwitchPromptText = function(text)
	local lower = string.lower(tostring(text or ""))
	if lower == "" then
		return false
	end

	if string.find(lower, "switch loomian", 1, true) then
		return true
	end

	return string.find(lower, "send in", 1, true) ~= nil
		and string.find(lower, "will you", 1, true) ~= nil
end

_G.F.isCaptureNicknamePromptText = function(text)
	local lower = string.lower(tostring(text or ""))
	if lower == "" then
		return false
	end

	if string.find(lower, "nickname", 1, true)
		or string.find(lower, "give a nickname", 1, true)
		or string.find(lower, "no nickname", 1, true) then
		return true
	end

	return string.find(lower, "captured", 1, true) ~= nil
		and string.find(lower, "nickname", 1, true) ~= nil
end

_G.F.getVisibleBattlePromptTextSnapshot = function()
	local parts = {}
	local seen = {}

	local function addContainer(container)
		if container and not seen[container] then
			seen[container] = true
			table.insert(parts, container)
		end
	end

	pcall(function()
		if type(_G._p) ~= "table" then
			_G._p = _G.F.findP()
		end

		local utilities = type(_G._p) == "table" and _G._p.Utilities or nil
		addContainer(utilities and utilities.frontGui or nil)
	end)

	pcall(function()
		local playerGui = _G.Player and _G.Player:FindFirstChildOfClass("PlayerGui")
		addContainer(playerGui)
	end)

	local texts = {}

	for _, container in ipairs(parts) do
		local ok, descendants = pcall(function()
			return container:GetDescendants()
		end)

		if ok then
			for _, item in ipairs(descendants) do
				if _G.F.isGuiChainVisible(item) then
					if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
						local okText, text = pcall(function()
							return item.Text
						end)

						if okText and type(text) == "string" and text ~= "" then
							table.insert(texts, text)
						end
					end

					local okContent, contentText = pcall(function()
						return item.ContentText
					end)

					if okContent and type(contentText) == "string" and contentText ~= "" then
						table.insert(texts, contentText)
					end
				end
			end
		end
	end

	return string.lower(table.concat(texts, " "))
end

_G.F.findVisibleBattleYesOrNoPrompt = function()
	local function findIn(container)
		if not container then
			return nil
		end

		local ok, descendants = pcall(function()
			return container:GetDescendants()
		end)

		if not ok then
			return nil
		end

		for _, item in ipairs(descendants) do
			if item.Name == "YesOrNoPrompt" and _G.F.isGuiChainVisible(item) then
				return item
			end
		end

		return nil
	end

	pcall(function()
		if type(_G._p) ~= "table" then
			_G._p = _G.F.findP()
		end
	end)

	local utilities = type(_G._p) == "table" and _G._p.Utilities or nil
	local promptFrame = findIn(utilities and utilities.frontGui or nil)
	if promptFrame then
		return promptFrame
	end

	local playerGui = _G.Player and _G.Player:FindFirstChildOfClass("PlayerGui")
	promptFrame = findIn(playerGui)
	if promptFrame then
		return promptFrame
	end

	local battleGui = type(_G._p) == "table" and _G._p.BattleGui or nil
	if type(battleGui) == "table" then
		for _, value in pairs(battleGui) do
			if typeof(value) == "Instance" and value.Name == "YesOrNoPrompt" and _G.F.isGuiChainVisible(value) then
				return value
			end
		end
	end

	return nil
end

_G.F.getBattleYesOrNoPromptButtons = function(promptRoot)
	if typeof(promptRoot) ~= "Instance" then
		if type(promptRoot) == "table" and typeof(promptRoot.gui) == "Instance" then
			promptRoot = promptRoot.gui.Parent or promptRoot.gui
		else
			return nil, nil
		end
	end

	if not promptRoot then
		return nil, nil
	end

	local buttons = {}
	local ok, descendants = pcall(function()
		return promptRoot:GetDescendants()
	end)

	if not ok then
		return nil, nil
	end

	for _, item in ipairs(descendants) do
		if item:IsA("ImageButton") and _G.F.isGuiChainVisible(item) then
			table.insert(buttons, item)
		end
	end

	table.sort(buttons, function(left, right)
		local leftY = left.Position.Y.Scale + (left.Position.Y.Offset / math.max(left.AbsoluteSize.Y, 1))
		local rightY = right.Position.Y.Scale + (right.Position.Y.Offset / math.max(right.AbsoluteSize.Y, 1))
		return leftY < rightY
	end)

	return buttons[1], buttons[2]
end

_G.F.getBattleYesOrNoLiveState = function()
	local promptFrame = nil
	local yesNoSignal = nil
	local noButton = nil

	pcall(function()
		if type(_G._p) ~= "table" then
			_G._p = _G.F.findP()
		end

		local battleGui = type(_G._p) == "table" and _G._p.BattleGui or nil
		local promptYesOrNo = battleGui
			and (_G.F.safeTableGet(battleGui, "promptYesOrNo") or _G.F.safeTableGet(battleGui, "PromptYesOrNo"))
			or nil

		if type(promptYesOrNo) == "function" and type(debug) == "table" and type(debug.getupvalues) == "function" then
			local ok, upvalues = pcall(function()
				return { debug.getupvalues(promptYesOrNo) }
			end)

			if ok then
				for _, upvalue in ipairs(upvalues) do
				if type(upvalue) == "table" then
						local hasFire = false
						local hasWait = false
						pcall(function()
							hasFire = type(upvalue.Fire) == "function"
						end)
						pcall(function()
							hasWait = type(upvalue.Wait) == "function"
						end)
						if hasFire and hasWait then
							yesNoSignal = upvalue
						end
					end

					if type(upvalue) == "table" and upvalue.Visible == true then
						promptFrame = upvalue
						if typeof(upvalue.gui) == "Instance" then
							local _, foundNo = _G.F.getBattleYesOrNoPromptButtons(upvalue.gui.Parent or upvalue.gui)
							noButton = foundNo or noButton
						end
					end

					if typeof(upvalue) == "Instance" and upvalue:IsA("ImageButton") and _G.F.isGuiChainVisible(upvalue) then
						local y = upvalue.Position.Y.Scale + (upvalue.Position.Y.Offset / math.max(upvalue.AbsoluteSize.Y, 1))
						if y >= 0.5 then
							noButton = upvalue
						end
					end
				end
			end
		end
	end)

	if not promptFrame then
		promptFrame = _G.F.findVisibleBattleYesOrNoPrompt()
	end

	if promptFrame and not noButton then
		local searchRoot = promptFrame
		if type(promptFrame) == "table" and typeof(promptFrame.gui) == "Instance" then
			searchRoot = promptFrame.gui.Parent or promptFrame.gui
		end
		_, noButton = _G.F.getBattleYesOrNoPromptButtons(searchRoot)
	end

	local promptOpen = false
	if type(promptFrame) == "table" and promptFrame.Visible == true then
		promptOpen = true
	elseif typeof(promptFrame) == "Instance" and _G.F.isGuiChainVisible(promptFrame) then
		promptOpen = true
	end

	return promptOpen, yesNoSignal, noButton, promptFrame
end

_G.F.fireBattleYesOrNoAnswer = function(answer, yesNoSignal, noButton)
	local clicked = false

	if yesNoSignal then
		clicked = _G.F.safeFireSignal(yesNoSignal, answer and true or false) or clicked
	end

	if noButton then
		clicked = _G.F.activateGuiButton(noButton) or clicked
		clicked = _G.F.clickGuiButtonOnce(noButton) or clicked
	end

	return clicked
end

-- Trainer battles ask "Will you switch Loomians?" when the foe sends out a new
-- Loomian. BattleGui.message skips the prompt while battle.fastForward is true,
-- but if fast-forward is off for even one frame the prompt blocks on Wait().
-- Auto-click No so trainer farming never stalls on this dialog.
_G.F.dismissTrainerSwitchPrompt = function()
	if _G.jackAutoBattle.Trainer == "Disabled" then
		return false
	end

	local battle = _G.F.getCurrentBattle()
	if type(battle) ~= "table" or battle.ended or battle.done then
		_G.trainerSwitchPromptFirstSeenAt = 0
		_G.trainerSwitchPromptLastText = nil
		_G.trainerSwitchPromptClickedInstance = nil
		return false
	end

	if battle.kind ~= "trainer" then
		return false
	end

	_G.F.setBattleFastForward(true, battle)

	local promptOpen, yesNoSignal, noButton, promptFrame = _G.F.getBattleYesOrNoLiveState()
	if not promptOpen and not promptFrame then
		_G.trainerSwitchPromptFirstSeenAt = 0
		_G.trainerSwitchPromptLastText = nil
		return false
	end

	local promptText = _G.F.getVisibleBattlePromptTextSnapshot()
	if _G.F.isCaptureNicknamePromptText(promptText) then
		return false
	end

	local now = os.clock()
	if promptText ~= _G.trainerSwitchPromptLastText or _G.trainerSwitchPromptFirstSeenAt == 0 then
		_G.trainerSwitchPromptLastText = promptText
		_G.trainerSwitchPromptFirstSeenAt = now
		return false
	end

	if now - _G.trainerSwitchPromptFirstSeenAt < 0.15 then
		return false
	end

	if _G.trainerSwitchPromptClickedInstance ~= nil
		and _G.trainerSwitchPromptClickedInstance == promptFrame
		and now - _G.trainerSwitchPromptLastClickAt < 0.8 then
		return false
	end

	if now - _G.trainerSwitchPromptLastClickAt < 0.35 then
		return false
	end

	_G.trainerSwitchPromptLastClickAt = now
	_G.trainerSwitchPromptClickedInstance = promptFrame

	return _G.F.fireBattleYesOrNoAnswer(false, yesNoSignal, noButton)
end

_G.F.startAutoTrainer = function()
	return _G.F.jackRunAutoTrainerTick()
end

_G.F.useMoveOne = function(_battle)
	return _G.F.jackRunAutoMoveTick(_G.autoEncounterEnabled and true or false)
end

return { name = "combat" }
