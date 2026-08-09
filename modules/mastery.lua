-- mastery.lua
-- MasteryAutomation: drive Farm / Catch / Rally / Battle for Loomian Mastery tasks.
local MasteryData = (function()
	-- Loaded as a sibling module by main.lua before this file when named mastery_db.
	-- Fallback require-style: the loader executes each file independently, so data
	-- is stashed on _G by mastery_db.lua.
	return _G.MasteryData
end)()

if type(MasteryData) ~= "table" then
	error("[LLSPLOIT] MasteryData missing - load modules/mastery_db.lua before mastery.lua")
end

local MasteryAutomation = (function()
	local api = {}

	local statusLabel = nil
	local taskLabel = nil
	local tipLabel = nil
	local appliedSnapshot = nil
	local lastApplyKey = nil
	local lastStatusText = "Idle"
	local progressHookInstalled = false

	local TASK_DROPDOWN_OPTIONS = {
		"Auto (next)",
		"Experience",
		"Damage",
		"KnockOut",
		"KnockOutOthers",
		"KnockOutEffective",
		"Capture",
		"Rally",
		"Levels",
		"Critical",
		"Burn",
		"Frostbite",
		"Paralyze",
		"Poison",
		"Sleep",
		"Evolutions",
		"Bond",
	}

	local SOURCE_OPTIONS = { "Wild", "Trainers", "Both" }

	local function setLabelText(label, text)
		text = tostring(text or "")
		if not label then
			return
		end
		if type(label.Set) == "function" then
			pcall(function()
				label:Set(text)
			end)
		end
		pcall(function()
			if type(label.Content) == "userdata" or type(label.Content) == "table" then
				label.Content.Text = text
			end
		end)
	end

	local function notify(content, time)
		pcall(function()
			_G.OrionLib:MakeNotification({
				Name = "Mastery",
				Content = tostring(content),
				Time = time or 4,
			})
		end)
	end

	local function trim(value)
		return string.gsub(tostring(value or ""), "^%s*(.-)%s*$", "%1")
	end

	local function normalizeName(value)
		return string.lower(trim(value))
	end

	local function setStatus(text)
		lastStatusText = tostring(text or "Idle")
		setLabelText(statusLabel, lastStatusText)
	end

	local function refreshTaskLabel(family, taskEntry)
		if not family then
			setLabelText(taskLabel, "Family: (set a Loomian family)")
			setLabelText(tipLabel, "Tip: type a base Loomian name (e.g. Embit, Twilat).")
			return
		end

		local members = table.concat(family.members, ", ")
		if not taskEntry then
			setLabelText(taskLabel, family.base .. " | no matching task")
			setLabelText(tipLabel, "Members: " .. members)
			return
		end

		local mode = MasteryData.taskMode(taskEntry.task)
		setLabelText(taskLabel, string.format(
			"%s | %s | %s | %s MP",
			family.base,
			MasteryData.formatTask(taskEntry),
			mode,
			tostring(taskEntry.reward or 0)
		))

		local tip
		if mode == "Fight" then
			tip = "Put " .. family.base .. " line in your party, stand in grass (or enable Trainers)."
		elseif mode == "Capture" then
			tip = "Stand where " .. family.members[1] .. " spawns. Auto Catch will target the family."
		elseif mode == "Rally" then
			tip = "Set Rally parents to this family, then Auto Rally clears the inbox."
		elseif mode == "Manual" then
			tip = "Manual task (evolve / perfect bond). Auto Mastery will skip or wait."
		else
			tip = "Members: " .. members
		end
		setLabelText(tipLabel, tip)
	end

	function api:getData()
		return MasteryData
	end

	function api:isEnabled()
		return _G.autoMasteryEnabled == true
	end

	function api:getSelectedFamily()
		local name = trim(_G.masteryTargetFamily)
		if name == "" then
			return nil
		end
		return MasteryData.getFamily(name)
	end

	function api:getTaskPreference()
		local pref = trim(_G.masteryTaskPreference)
		if pref == "" then
			pref = "Auto (next)"
		end
		return pref
	end

	function api:getSourceMode()
		local source = trim(_G.masterySourceMode)
		if source ~= "Wild" and source ~= "Trainers" and source ~= "Both" then
			source = "Wild"
		end
		return source
	end

	function api:listFamilyTasks(family)
		if type(family) ~= "table" or type(family.tasks) ~= "table" then
			return {}
		end
		return family.tasks
	end

	function api:isTaskCompleted(familyBase, taskName)
		local key = normalizeName(familyBase) .. "::" .. tostring(taskName)
		local done = _G.masteryCompletedTasks
		return type(done) == "table" and done[key] == true
	end

	function api:markTaskCompleted(familyBase, taskName, completed)
		_G.masteryCompletedTasks = _G.masteryCompletedTasks or {}
		local key = normalizeName(familyBase) .. "::" .. tostring(taskName)
		if completed == false then
			_G.masteryCompletedTasks[key] = nil
		else
			_G.masteryCompletedTasks[key] = true
		end
	end

	function api:clearCompletedForFamily(familyBase)
		_G.masteryCompletedTasks = _G.masteryCompletedTasks or {}
		local prefix = normalizeName(familyBase) .. "::"
		for key in pairs(_G.masteryCompletedTasks) do
			if string.sub(key, 1, #prefix) == prefix then
				_G.masteryCompletedTasks[key] = nil
			end
		end
	end

	function api:resolveTask(family)
		family = family or api:getSelectedFamily()
		if not family then
			return nil, "Set a Loomian family first."
		end

		local pref = api:getTaskPreference()
		local tasks = api:listFamilyTasks(family)

		if pref ~= "Auto (next)" then
			for _, entry in ipairs(tasks) do
				if entry.task == pref then
					return entry
				end
			end
			return nil, family.base .. " has no " .. pref .. " task."
		end

		local skipManual = _G.masterySkipManual ~= false
		for _, entry in ipairs(tasks) do
			if not api:isTaskCompleted(family.base, entry.task) then
				local mode = MasteryData.taskMode(entry.task)
				if not (skipManual and mode == "Manual") then
					return entry
				end
			end
		end

		return nil, family.base .. " mastery tasks are marked complete (or only manual left)."
	end

	local function captureCurrentSettings()
		return {
			autoEncounterEnabled = _G.autoEncounterEnabled,
			autoRunEnabled = _G.autoRunEnabled,
			autoCatchEnabled = _G.autoCatchEnabled,
			autoRallyEnabled = _G.autoRallyEnabled,
			autoBattleEnabled = _G.autoBattleEnabled,
			fastForwardEnabled = _G.fastForwardEnabled,
			disableShowProgressEnabled = _G.disableShowProgressEnabled,
			skipDialogueEnabled = _G.skipDialogueEnabled,
			denyNicknameEnabled = _G.denyNicknameEnabled,
			denyReassignMoveEnabled = _G.denyReassignMoveEnabled,
			denySwitchRequestEnabled = _G.denySwitchRequestEnabled,
			autoPickBestMoveEnabled = _G.autoPickBestMoveEnabled,
			autoEncounterDelay = _G.autoEncounterDelay,
			encounterTargetLoomian = _G.encounterTargetLoomian,
			jackAutoBattleMove = _G.jackAutoBattle and _G.jackAutoBattle.Move or "Disabled",
			jackAutoBattleTrainer = _G.jackAutoBattle and _G.jackAutoBattle.Trainer or "Disabled",
		}
	end

	local function syncToggle(uiKey, value)
		if type(_G.F.setToggleUi) == "function" and _G.configUi and _G.configUi[uiKey] then
			pcall(_G.F.setToggleUi, _G.configUi[uiKey], value and true or false)
		end
	end

	local function restoreSettings(snapshot)
		if type(snapshot) ~= "table" then
			return
		end

		if type(_G.F.setAutoEncounterEnabled) == "function" then
			_G.F.setAutoEncounterEnabled(snapshot.autoEncounterEnabled, true)
			syncToggle("autoEncounterToggle", snapshot.autoEncounterEnabled)
		else
			_G.autoEncounterEnabled = snapshot.autoEncounterEnabled and true or false
		end

		if type(_G.F.setAutoRunEnabled) == "function" then
			_G.F.setAutoRunEnabled(snapshot.autoRunEnabled)
			syncToggle("autoRunToggle", snapshot.autoRunEnabled)
		else
			_G.autoRunEnabled = snapshot.autoRunEnabled and true or false
		end

		if type(_G.F.setAutoCatchEnabled) == "function" then
			_G.F.setAutoCatchEnabled(snapshot.autoCatchEnabled)
			syncToggle("autoCatchToggle", snapshot.autoCatchEnabled)
		else
			_G.autoCatchEnabled = snapshot.autoCatchEnabled and true or false
		end

		_G.autoRallyEnabled = snapshot.autoRallyEnabled and true or false
		syncToggle("autoRallyToggle", _G.autoRallyEnabled)

		if type(_G.F.setAutoBattleEnabled) == "function" then
			_G.F.setAutoBattleEnabled(snapshot.autoBattleEnabled)
			syncToggle("autoBattleToggle", snapshot.autoBattleEnabled)
		end

		_G.disableShowProgressEnabled = snapshot.disableShowProgressEnabled and true or false
		syncToggle("disableShowProgressToggle", _G.disableShowProgressEnabled)

		_G.skipDialogueEnabled = snapshot.skipDialogueEnabled and true or false
		syncToggle("skipDialogueToggle", _G.skipDialogueEnabled)

		_G.denyNicknameEnabled = snapshot.denyNicknameEnabled and true or false
		syncToggle("denyNicknameToggle", _G.denyNicknameEnabled)

		_G.denyReassignMoveEnabled = snapshot.denyReassignMoveEnabled and true or false
		syncToggle("denyReassignMoveToggle", _G.denyReassignMoveEnabled)

		_G.denySwitchRequestEnabled = snapshot.denySwitchRequestEnabled and true or false
		syncToggle("denySwitchRequestToggle", _G.denySwitchRequestEnabled)

		if snapshot.autoPickBestMoveEnabled ~= nil then
			_G.autoPickBestMoveEnabled = snapshot.autoPickBestMoveEnabled and true or false
			syncToggle("autoPickBestMoveToggle", _G.autoPickBestMoveEnabled)
		end

		if snapshot.autoEncounterDelay ~= nil then
			_G.autoEncounterDelay = tonumber(snapshot.autoEncounterDelay) or _G.autoEncounterDelay
			if type(_G.F.setSliderUi) == "function" then
				pcall(_G.F.setSliderUi, _G.configUi and _G.configUi.encounterDelay, _G.autoEncounterDelay)
			end
		end

		if snapshot.fastForwardEnabled ~= nil and type(_G.F.setFastBattleEnabled) == "function" then
			_G.F.setFastBattleEnabled(snapshot.fastForwardEnabled)
			syncToggle("fastForwardToggle", snapshot.fastForwardEnabled)
		end

		_G.encounterTargetLoomian = tostring(snapshot.encounterTargetLoomian or "")
		_G.masteryPreferSuperEffective = false

		if type(_G.F.jackSetAutoMove) == "function" then
			_G.F.jackSetAutoMove(snapshot.jackAutoBattleMove or "Disabled")
			if type(_G.F.jackSyncMoveDropdown) == "function" then
				pcall(_G.F.jackSyncMoveDropdown, snapshot.jackAutoBattleMove or "Disabled")
			end
		end

		if type(_G.F.jackSetAutoTrainer) == "function" then
			_G.F.jackSetAutoTrainer(snapshot.jackAutoBattleTrainer or "Disabled")
			if type(_G.F.jackSyncTrainerDropdown) == "function" then
				pcall(_G.F.jackSyncTrainerDropdown, snapshot.jackAutoBattleTrainer or "Disabled")
			end
		end
	end

	function api:probeMasteryModule()
		if type(_G.F.ensureP) == "function" then
			_G.F.ensureP()
		elseif type(_G.F.findP) == "function" then
			_G._p = _G.F.findP()
		end

		if type(_G._p) ~= "table" then
			return nil
		end

		local menu = type(_G.F.safeTableGet) == "function" and _G.F.safeTableGet(_G._p, "Menu") or _G._p.Menu
		if type(menu) ~= "table" then
			return nil
		end

		return (type(_G.F.safeTableGet) == "function" and _G.F.safeTableGet(menu, "mastery")) or menu.mastery
	end

	function api:tryFetchServerProgress()
		-- Best-effort PDS probes; game may ignore unknown actions.
		if type(_G.F.pdsGet) ~= "function" then
			return nil
		end

		for _, action in ipairs({
			"getMastery",
			"getLoomianMastery",
			"masteryProgress",
			"getMasteryProgress",
			"loomianMastery",
		}) do
			local ok, result = _G.F.pdsGet(action)
			if ok and type(result) == "table" then
				_G.masteryServerProgress = result
				return result
			end
		end

		return nil
	end

	function api:installProgressCaptureHook()
		-- Progress is observed from combat.lua's Menu.mastery.showProgressUpdate wrap.
		-- Re-install combat hooks so the observer is present after reloads.
		if type(_G.F.installJackStyleGameplayHooks) == "function" then
			pcall(_G.F.installJackStyleGameplayHooks)
		end
		progressHookInstalled = true
		return true
	end

	function api:onProgressUpdate(update)
		_G.masteryLastProgressUpdate = update
		_G.masteryLastProgressAt = os.clock()

		-- Try to detect completed tasks from common payload shapes.
		if type(update) ~= "table" then
			return
		end

		local familyName = update.family or update.loomian or update.name or update.species or update.base
		local taskName = update.task or update.taskName or update.requirement or update.id
		local completed = update.completed or update.done or update.finished

		if type(familyName) == "string" and type(taskName) == "string" and completed then
			local family = MasteryData.getFamily(familyName)
			if family then
				api:markTaskCompleted(family.base, taskName, true)
				setStatus("Progress: " .. family.base .. " " .. taskName .. " complete")
			end
		end
	end

	function api:describeCurrent()
		local family = api:getSelectedFamily()
		local taskEntry, reason = api:resolveTask(family)
		refreshTaskLabel(family, taskEntry)
		return family, taskEntry, reason
	end

	function api:applySettingsForTask(family, taskEntry, opts)
		opts = opts or {}
		family = family or api:getSelectedFamily()
		taskEntry = taskEntry or select(1, api:resolveTask(family))
		if not family or not taskEntry then
			return false, "No family/task selected."
		end

		local mode = MasteryData.taskMode(taskEntry.task)
		local source = api:getSourceMode()
		local applyKey = table.concat({
			family.base,
			taskEntry.task,
			mode,
			source,
			tostring(_G.autoMasteryEnabled == true),
		}, "|")

		if not opts.force and applyKey == lastApplyKey and appliedSnapshot then
			return true, "already applied"
		end

		if not appliedSnapshot then
			appliedSnapshot = captureCurrentSettings()
		end

		-- Always suppress mastery report stalls while mastering.
		_G.disableShowProgressEnabled = true
		syncToggle("disableShowProgressToggle", true)

		if mode == "Manual" then
			-- Don't start farm loops for evolve/bond.
			if type(_G.F.setAutoEncounterEnabled) == "function" then
				_G.F.setAutoEncounterEnabled(false, true)
				syncToggle("autoEncounterToggle", false)
			end
			if type(_G.F.setAutoCatchEnabled) == "function" then
				_G.F.setAutoCatchEnabled(false)
				syncToggle("autoCatchToggle", false)
			end
			_G.autoRallyEnabled = false
			syncToggle("autoRallyToggle", false)
			lastApplyKey = applyKey
			return true, "manual"
		end

		local wantWild = source == "Wild" or source == "Both"
		local wantTrainers = source == "Trainers" or source == "Both"

		if mode == "Fight" then
			if type(_G.F.setAutoCatchEnabled) == "function" then
				_G.F.setAutoCatchEnabled(false)
				syncToggle("autoCatchToggle", false)
			end
			_G.encounterTargetLoomian = ""
			_G.autoRallyEnabled = false
			syncToggle("autoRallyToggle", false)

			if type(_G.F.setAutoRunEnabled) == "function" then
				_G.F.setAutoRunEnabled(false)
				syncToggle("autoRunToggle", false)
			end

			-- Prefer best damaging / SE move instead of hard-locking slot 1.
			_G.autoPickBestMoveEnabled = true
			_G.masteryPreferSuperEffective = taskEntry.task == "KnockOutEffective"

			-- Safe-by-default: skip dialogue + mastery reports, but avoid Fast Battle
			-- unless masteryFastBattle is on (FF is what makes mastery feel too quick/brittle).
			_G.skipDialogueEnabled = true
			syncToggle("skipDialogueToggle", true)
			_G.denyReassignMoveEnabled = true
			syncToggle("denyReassignMoveToggle", true)
			_G.denySwitchRequestEnabled = true
			syncToggle("denySwitchRequestToggle", true)
			_G.disableShowProgressEnabled = true
			syncToggle("disableShowProgressToggle", true)

			if _G.masteryFastBattle then
				if type(_G.F.setAutoBattleEnabled) == "function" then
					_G.F.setAutoBattleEnabled(true)
					syncToggle("autoBattleToggle", true)
				elseif type(_G.F.setFastBattleEnabled) == "function" then
					_G.F.setFastBattleEnabled(true)
					syncToggle("fastForwardToggle", true)
				end
			else
				-- IMPORTANT: do not call setAutoBattleEnabled(false) here — that helper
				-- also disables Auto Use Move, which makes Farm flee wilds instead of KO.
				_G.autoBattleEnabled = false
				local wasApplying = _G.applyingConfig
				_G.applyingConfig = true
				syncToggle("autoBattleToggle", false)
				_G.applyingConfig = wasApplying
				if type(_G.F.setFastBattleEnabled) == "function" then
					_G.F.setFastBattleEnabled(false)
					syncToggle("fastForwardToggle", false)
				end
			end

			-- Enable Auto Use Move AFTER battle-toggle sync so Orion callbacks cannot clear it.
			if type(_G.F.jackSetAutoMove) == "function" then
				_G.F.jackSetAutoMove("Move 1") -- fallback slot; resolver overrides
				if type(_G.F.jackSyncMoveDropdown) == "function" then
					local wasApplying = _G.applyingConfig
					_G.applyingConfig = true
					pcall(_G.F.jackSyncMoveDropdown, "Move 1")
					_G.applyingConfig = wasApplying
				end
			end
			_G.autoMoveOneEnabled = true

			if wantWild and type(_G.F.setAutoEncounterEnabled) == "function" then
				_G.F.setAutoEncounterEnabled(true, true)
				syncToggle("autoEncounterToggle", true)
				-- Slow encounter cadence while mastering to reduce race crashes.
				if (tonumber(_G.autoEncounterDelay) or 0) < 2 then
					_G.autoEncounterDelay = 2
					if type(_G.F.setSliderUi) == "function" then
						pcall(_G.F.setSliderUi, _G.configUi and _G.configUi.encounterDelay, 2)
					end
				end
			elseif type(_G.F.setAutoEncounterEnabled) == "function" then
				_G.F.setAutoEncounterEnabled(false, true)
				syncToggle("autoEncounterToggle", false)
			end

			-- Trainers: only enable if a trainer target is already chosen, or leave Battle tab selection.
			if wantTrainers and type(_G.F.jackSetAutoTrainer) == "function" then
				local current = _G.jackAutoBattle and _G.jackAutoBattle.Trainer or "Disabled"
				if current == "Disabled" and _G.masteryTrainerTarget and _G.masteryTrainerTarget ~= "" then
					_G.F.jackSetAutoTrainer(_G.masteryTrainerTarget)
				end
			elseif not wantTrainers and type(_G.F.jackSetAutoTrainer) == "function" then
				-- Leave trainer selection alone if Both; only clear when Wild-only.
				if source == "Wild" then
					_G.F.jackSetAutoTrainer("Disabled")
					if type(_G.F.jackSyncTrainerDropdown) == "function" then
						pcall(_G.F.jackSyncTrainerDropdown, "Disabled")
					end
				end
			end
		elseif mode == "Capture" then
			_G.autoRallyEnabled = false
			syncToggle("autoRallyToggle", false)

			-- Leave Target Loomian empty: shouldCatchWildBattle matches any family member
			-- while Auto Run flees everything else (avoids pause-on-target-found).
			_G.encounterTargetLoomian = ""

			if type(_G.F.setAutoCatchEnabled) == "function" then
				_G.F.setAutoCatchEnabled(true)
				syncToggle("autoCatchToggle", true)
			end

			-- Flee non-targets via Auto Run; CatchAutomation holds matching targets.
			-- Do NOT enable Auto Use Move here or wrong targets get fought instead of fled.
			if type(_G.F.setAutoRunEnabled) == "function" then
				_G.F.setAutoRunEnabled(true)
				syncToggle("autoRunToggle", true)
			end

			if type(_G.F.setAutoEncounterEnabled) == "function" then
				_G.F.setAutoEncounterEnabled(true, true)
				syncToggle("autoEncounterToggle", true)
			end

			if type(_G.F.setAutoBattleEnabled) == "function" then
				_G.F.setAutoBattleEnabled(false)
				syncToggle("autoBattleToggle", false)
			elseif type(_G.F.jackSetAutoMove) == "function" then
				_G.F.jackSetAutoMove("Disabled")
			end

			-- Still skip mastery report stalls / dialogue during catch grind.
			_G.skipDialogueEnabled = true
			syncToggle("skipDialogueToggle", true)
			_G.denyNicknameEnabled = true
			syncToggle("denyNicknameToggle", true)

			if type(_G.F.jackSetAutoTrainer) == "function" and source ~= "Both" then
				_G.F.jackSetAutoTrainer("Disabled")
			end
		elseif mode == "Rally" then
			if type(_G.F.setAutoEncounterEnabled) == "function" then
				_G.F.setAutoEncounterEnabled(false, true)
				syncToggle("autoEncounterToggle", false)
			end
			if type(_G.F.setAutoCatchEnabled) == "function" then
				_G.F.setAutoCatchEnabled(false)
				syncToggle("autoCatchToggle", false)
			end
			_G.autoRallyEnabled = true
			syncToggle("autoRallyToggle", true)
		end

		lastApplyKey = applyKey
		refreshTaskLabel(family, taskEntry)
		return true, mode
	end

	function api:restoreManagedSettings()
		if appliedSnapshot then
			restoreSettings(appliedSnapshot)
			appliedSnapshot = nil
			lastApplyKey = nil
		end
	end

	function api:setEnabled(value, opts)
		opts = opts or {}
		local enabled = value and true or false
		_G.autoMasteryEnabled = enabled

		if enabled then
			api:installProgressCaptureHook()
			local family, taskEntry, reason = api:describeCurrent()
			if not family then
				setStatus("Set a family name first.")
				if not opts.silent then
					notify("Set a Loomian family (e.g. Embit).", 5)
				end
				return false, "missing family"
			end
			if not taskEntry then
				setStatus(tostring(reason))
				if not opts.silent then
					notify(tostring(reason), 5)
				end
				return false, reason
			end

			local ok, mode = api:applySettingsForTask(family, taskEntry, { force = true })
			if not ok then
				setStatus(tostring(mode))
				return false, mode
			end

			if mode == "manual" then
				setStatus("Manual task - evolve/bond this family, then Mark Done.")
			else
				setStatus("Running " .. MasteryData.formatTask(taskEntry) .. " (" .. mode .. ")")
			end

			if not opts.silent then
				notify("Auto Mastery on: " .. family.base .. " / " .. taskEntry.task, 4)
			end
			return true
		end

		api:restoreManagedSettings()
		setStatus("Idle")
		if not opts.silent then
			notify("Auto Mastery disabled.", 3)
		end
		return true
	end

	function api:advanceToNextTask(markCurrentDone)
		local family = api:getSelectedFamily()
		if not family then
			return false, "No family selected."
		end

		local current = select(1, api:resolveTask(family))
		if markCurrentDone and current then
			api:markTaskCompleted(family.base, current.task, true)
		end

		-- If preference is a fixed task type, jump preference back to Auto after mark.
		if api:getTaskPreference() ~= "Auto (next)" and markCurrentDone then
			_G.masteryTaskPreference = "Auto (next)"
			if _G.configUi and _G.configUi.masteryTaskDropdown and type(_G.configUi.masteryTaskDropdown.Set) == "function" then
				pcall(function()
					_G.configUi.masteryTaskDropdown:Set("Auto (next)")
				end)
			end
		end

		local nextTask, reason = api:resolveTask(family)
		refreshTaskLabel(family, nextTask)
		if not nextTask then
			api:setEnabled(false, { silent = true })
			setStatus(tostring(reason))
			return false, reason
		end

		if api:isEnabled() then
			api:applySettingsForTask(family, nextTask, { force = true })
			setStatus("Next: " .. MasteryData.formatTask(nextTask))
		else
			setStatus("Ready: " .. MasteryData.formatTask(nextTask))
		end
		return true, nextTask
	end

	function api:runCycle()
		if not api:isEnabled() then
			return false, "disabled"
		end

		pcall(function()
			if type(_G.F.dismissMasteryReport) == "function" then
				_G.F.dismissMasteryReport()
			end
		end)

		api:installProgressCaptureHook()

		local family, taskEntry, reason = api:describeCurrent()
		if not family or not taskEntry then
			setStatus(tostring(reason or "waiting"))
			return false, reason
		end

		local mode = MasteryData.taskMode(taskEntry.task)
		api:applySettingsForTask(family, taskEntry)

		if mode == "Manual" then
			setStatus("Manual: " .. MasteryData.formatTask(taskEntry) .. " (Mark Done when finished)")
			return false, "manual"
		end

		if mode == "Rally" then
			if type(_G.F.runAutoRally) == "function" then
				local didWork, rallyReason = _G.F.runAutoRally()
				if didWork then
					setStatus("Rally inbox handled for " .. family.base)
					return true
				end
				setStatus("Rally waiting: " .. tostring(rallyReason or "no rallied Loomians"))
				return false, rallyReason
			end
			return false, "rally helper missing"
		end

		-- Fight / Capture: Farm + Battle loops already run in ui.lua.
		-- Do not kick encounters here — double-starts race the Farm loop and break battles.
		local source = api:getSourceMode()
		if source == "Trainers" then
			setStatus("Trainer mastery grind: " .. MasteryData.formatTask(taskEntry))
		else
			setStatus("Battling for " .. MasteryData.formatTask(taskEntry))
		end

		return true
	end

	function api:refreshUi()
		api:describeCurrent()
		if api:isEnabled() then
			setStatus(lastStatusText)
		elseif lastStatusText == "Idle" or lastStatusText == "" then
			setStatus("Idle")
		end
	end

	function api:stopAll()
		api:setEnabled(false, { silent = true })
	end

	function api:attachUi(tab)
		if not tab then
			return
		end

		tab:AddSection({ Name = "Loomian Mastery" })

		_G.configUi.autoMasteryToggle = tab:AddToggle({
			Name = "Auto Mastery",
			Default = _G.autoMasteryEnabled,
			Color = Color3.fromRGB(70, 190, 170),
			Callback = function(value)
				if _G.applyingConfig then
					_G.autoMasteryEnabled = value and true or false
					return
				end
				api:setEnabled(value)
			end
		})

		tab:AddTextbox({
			Name = "Family (base Loomian)",
			Default = _G.masteryTargetFamily or "",
			TextDisappear = false,
			Callback = function(value)
				_G.masteryTargetFamily = trim(value)
				local family = api:getSelectedFamily()
				if _G.masteryTargetFamily ~= "" and not family then
					setStatus("Unknown family: " .. _G.masteryTargetFamily)
					notify("Unknown family. Try Embit, Twilat, Cathorn, ...", 5)
				else
					api:refreshUi()
					if api:isEnabled() then
						api:applySettingsForTask(nil, nil, { force = true })
					end
				end
			end
		})

		_G.configUi.masteryTaskDropdown = tab:AddDropdown({
			Name = "Task",
			Default = _G.masteryTaskPreference or "Auto (next)",
			Options = TASK_DROPDOWN_OPTIONS,
			Callback = function(value)
				_G.masteryTaskPreference = tostring(value or "Auto (next)")
				api:refreshUi()
				if api:isEnabled() then
					api:applySettingsForTask(nil, nil, { force = true })
				end
			end
		})

		_G.configUi.masterySourceDropdown = tab:AddDropdown({
			Name = "Battle Source",
			Default = _G.masterySourceMode or "Wild",
			Options = SOURCE_OPTIONS,
			Callback = function(value)
				_G.masterySourceMode = tostring(value or "Wild")
				if api:isEnabled() then
					api:applySettingsForTask(nil, nil, { force = true })
				end
				api:refreshUi()
			end
		})

		_G.configUi.masterySkipManualToggle = tab:AddToggle({
			Name = "Skip Evolutions / Bond",
			Default = _G.masterySkipManual ~= false,
			Color = Color3.fromRGB(180, 160, 90),
			Callback = function(value)
				_G.masterySkipManual = value and true or false
				api:refreshUi()
			end
		})

		_G.configUi.masteryFastBattleToggle = tab:AddToggle({
			Name = "Mastery Fast Battle (unstable)",
			Default = _G.masteryFastBattle == true,
			Color = Color3.fromRGB(220, 90, 90),
			Callback = function(value)
				_G.masteryFastBattle = value and true or false
				if api:isEnabled() then
					api:applySettingsForTask(nil, nil, { force = true })
				end
			end
		})

		_G.configUi.autoPickBestMoveToggle = tab:AddToggle({
			Name = "Pick Best Move (type chart)",
			Default = _G.autoPickBestMoveEnabled ~= false,
			Color = Color3.fromRGB(90, 190, 255),
			Callback = function(value)
				_G.autoPickBestMoveEnabled = value and true or false
			end
		})

		_G.configUi.masteryDelay = tab:AddSlider({
			Name = "Mastery Loop Delay",
			Min = 0.75,
			Max = 6,
			Default = _G.masteryDelay or 2.5,
			Increment = 0.25,
			ValueName = "s",
			Callback = function(value)
				_G.masteryDelay = value
			end
		})

		taskLabel = tab:AddLabel("Family: (set a Loomian family)")
		tipLabel = tab:AddLabel("Tip: wiki tasks drive Farm / Catch / Rally automatically.")
		statusLabel = tab:AddLabel("Idle")
		_G.masteryTaskLabel = taskLabel
		_G.masteryTipLabel = tipLabel
		_G.masteryStatusLabel = statusLabel

		tab:AddButton({
			Name = "Apply Settings Now",
			Icon = "zap",
			Callback = function()
				local family, taskEntry, reason = api:describeCurrent()
				if not family or not taskEntry then
					notify(tostring(reason or "Nothing to apply."), 4)
					return
				end
				if not appliedSnapshot then
					appliedSnapshot = captureCurrentSettings()
				end
				local ok, mode = api:applySettingsForTask(family, taskEntry, { force = true })
				notify(ok and ("Applied " .. tostring(mode) .. " settings.") or tostring(mode), 4)
			end
		})

		tab:AddButton({
			Name = "Mark Done / Next Task",
			Icon = "check",
			Callback = function()
				local ok, result = api:advanceToNextTask(true)
				if ok then
					notify("Advanced to " .. result.task, 3)
				else
					notify(tostring(result), 4)
				end
			end
		})

		tab:AddButton({
			Name = "Reset Family Progress Marks",
			Icon = "rotate-ccw",
			Callback = function()
				local family = api:getSelectedFamily()
				if not family then
					notify("Set a family first.", 3)
					return
				end
				api:clearCompletedForFamily(family.base)
				api:refreshUi()
				notify("Cleared local completion marks for " .. family.base, 3)
			end
		})

		tab:AddButton({
			Name = "Show Family Tasks",
			Icon = "list",
			Callback = function()
				local family = api:getSelectedFamily()
				if not family then
					notify("Set a family first.", 3)
					return
				end
				local lines = {}
				for index, entry in ipairs(family.tasks) do
					local mark = api:isTaskCompleted(family.base, entry.task) and "[x] " or "[ ] "
					table.insert(lines, mark .. tostring(index) .. ". " .. MasteryData.formatTask(entry))
				end
				notify(family.base .. ":\n" .. table.concat(lines, "\n"), 8)
				print("[LLSPLOIT][Mastery] " .. family.base .. "\n" .. table.concat(lines, "\n"))
			end
		})

		tab:AddButton({
			Name = "Open Mastery App (best effort)",
			Icon = "book-open",
			Callback = function()
				local mastery = api:probeMasteryModule()
				if type(mastery) ~= "table" then
					notify("Menu.mastery not ready yet.", 4)
					return
				end

				local opened = false
				for _, methodName in ipairs({ "open", "Open", "show", "Show", "enable", "Enable" }) do
					local method = mastery[methodName]
					if type(method) == "function" then
						local ok = pcall(method, mastery)
						if ok then
							opened = true
							break
						end
					end
				end

				if opened then
					notify("Tried opening Mastery app.", 3)
				else
					notify("Could not open Mastery app automatically - use LoomiWatch.", 5)
				end
			end
		})

		tab:AddSection({ Name = "Notes" })
		tab:AddLabel("Data: 135 families / 462 tasks from the Loomian Mastery wiki.")
		tab:AddLabel("Fight tasks need that family in your party. Capture needs its grass/route.")
		tab:AddLabel("Best Move uses the type chart (SE preferred for KnockOutEffective).")
		tab:AddLabel("Keep Mastery Fast Battle off unless you want max speed.")
		tab:AddLabel("Evolutions + Bond stay manual (Mark Done to continue).")

		api:refreshUi()
	end

	return api
end)()

_G.MasteryAutomation = MasteryAutomation
if getgenv then
	getgenv().MasteryAutomation = MasteryAutomation
end

return { name = "mastery", MasteryAutomation = MasteryAutomation }
