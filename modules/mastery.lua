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

		local tip = api:formatLiveProgress(family, taskEntry)
		if mode == "Fight" then
			tip = tip .. "  ·  Put " .. family.base .. " line in your party."
		elseif mode == "Capture" then
			tip = tip .. "  ·  Stand where " .. family.members[1] .. " spawns."
		elseif mode == "Rally" then
			tip = tip .. "  ·  Set Rally parents, Auto Rally clears inbox."
		elseif mode == "Manual" then
			tip = tip .. "  ·  Manual evolve/bond (or wait for game completion)."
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

	local LABEL_TO_TASK = {}
	for taskKey, label in pairs(MasteryData.TASK_LABELS or {}) do
		LABEL_TO_TASK[normalizeName(label)] = taskKey
		LABEL_TO_TASK[normalizeName(taskKey)] = taskKey
	end
	-- Extra aliases the game UI / payloads may use.
	local EXTRA_TASK_ALIASES = {
		["earn experience"] = "Experience",
		["gain experience"] = "Experience",
		["experience"] = "Experience",
		["xp"] = "Experience",
		["exp"] = "Experience",
		["deal damage"] = "Damage",
		["damage"] = "Damage",
		["knock out"] = "KnockOut",
		["knock out in battle"] = "KnockOut",
		["knockout"] = "KnockOut",
		["ko"] = "KnockOut",
		["knock out other loomians"] = "KnockOutOthers",
		["knock out others"] = "KnockOutOthers",
		["knockoutothers"] = "KnockOutOthers",
		["knock out with super-effective move"] = "KnockOutEffective",
		["knock out other loomians using a super-effective move"] = "KnockOutEffective",
		["super effective"] = "KnockOutEffective",
		["super-effective"] = "KnockOutEffective",
		["capture"] = "Capture",
		["catch"] = "Capture",
		["rally"] = "Rally",
		["level up"] = "Levels",
		["levels"] = "Levels",
		["deal critical hits"] = "Critical",
		["critical"] = "Critical",
		["critical hits"] = "Critical",
		["burn"] = "Burn",
		["burn other loomians"] = "Burn",
		["frostbite"] = "Frostbite",
		["paralyze"] = "Paralyze",
		["poison"] = "Poison",
		["sleep"] = "Sleep",
		["evolutions"] = "Evolutions",
		["discover evolutionary stages"] = "Evolutions",
		["discover all evolutionary stages"] = "Evolutions",
		["bond"] = "Bond",
		["form a perfect bond"] = "Bond",
		["perfect bond"] = "Bond",
	}
	for alias, taskKey in pairs(EXTRA_TASK_ALIASES) do
		LABEL_TO_TASK[alias] = taskKey
	end

	local function resolveTaskKey(value)
		if value == nil then
			return nil
		end
		if type(value) == "number" then
			return nil
		end
		local text = normalizeName(value)
		if text == "" then
			return nil
		end
		if LABEL_TO_TASK[text] then
			return LABEL_TO_TASK[text]
		end
		-- Substring match against known labels/keys.
		for alias, taskKey in pairs(LABEL_TO_TASK) do
			if string.find(text, alias, 1, true) or string.find(alias, text, 1, true) then
				return taskKey
			end
		end
		return nil
	end

	local function resolveFamilyBase(value)
		if value == nil then
			return nil
		end
		if type(value) == "number" then
			-- Species / Loomipedia id from the game.
			if type(_G.F) == "table" and type(_G.F.getSpeciesNameFromId) == "function" then
				local speciesName = _G.F.getSpeciesNameFromId(value)
				if speciesName then
					local family = MasteryData.getFamily(speciesName)
					if family then
						return family.base
					end
				end
			end
			return nil
		end
		local family = MasteryData.getFamily(tostring(value))
		return family and family.base or nil
	end

	local function resolveFamilyFromMembers(members)
		if type(members) ~= "table" then
			return nil
		end
		for _, entry in ipairs(members) do
			local speciesId = entry
			if type(entry) == "table" then
				speciesId = entry[1] or entry.id or entry.species or entry.speciesId
			end
			local familyBase = resolveFamilyBase(speciesId)
			if familyBase then
				return familyBase
			end
		end
		return nil
	end

	local function sanitizeTaskDescription(text)
		text = tostring(text or "")
		text = text:gsub("%%ICONS%%", " ")
		text = text:gsub("%%s", " ")
		text = text:gsub("%[EMPTY%]", " ")
		text = text:gsub("_+", " ")
		text = text:gsub("%s+", " ")
		return trim(text)
	end

	local function ensureLiveProgressBucket(familyBase)
		_G.masteryLiveProgress = _G.masteryLiveProgress or {}
		local key = normalizeName(familyBase)
		_G.masteryLiveProgress[key] = _G.masteryLiveProgress[key] or {}
		return _G.masteryLiveProgress[key]
	end

	function api:getLiveTaskProgress(familyBase, taskName)
		if not familyBase or not taskName then
			return nil
		end
		local bucket = _G.masteryLiveProgress and _G.masteryLiveProgress[normalizeName(familyBase)]
		if type(bucket) ~= "table" then
			return nil
		end
		return bucket[tostring(taskName)]
	end

	function api:setLiveTaskProgress(familyBase, taskName, current, goal, done)
		if not familyBase or not taskName then
			return
		end
		local bucket = ensureLiveProgressBucket(familyBase)
		local prev = bucket[tostring(taskName)] or {}
		local nextCurrent = tonumber(current)
		if nextCurrent == nil then
			nextCurrent = tonumber(prev.current)
		end
		local nextGoal = tonumber(goal)
		if nextGoal == nil then
			nextGoal = tonumber(prev.goal)
		end
		-- Wiki fallback goal.
		if nextGoal == nil then
			local family = MasteryData.getFamily(familyBase)
			if family then
				for _, entry in ipairs(family.tasks or {}) do
					if entry.task == taskName then
						local wikiGoal = entry.value
						if wikiGoal ~= "all" and wikiGoal ~= "" then
							nextGoal = tonumber(wikiGoal)
						end
						break
					end
				end
			end
		end

		local completed = done
		if completed == nil then
			completed = prev.done == true
		end
		if not completed and nextCurrent ~= nil and nextGoal ~= nil and nextGoal > 0 and nextCurrent >= nextGoal then
			completed = true
		end

		bucket[tostring(taskName)] = {
			current = nextCurrent,
			goal = nextGoal,
			done = completed and true or false,
			updatedAt = os.clock(),
		}

		if completed then
			api:markTaskCompleted(familyBase, taskName, true)
		end

		return bucket[tostring(taskName)]
	end

	local function coerceNumber(value)
		if type(value) == "number" then
			return value
		end
		if type(value) == "string" then
			local a, b = string.match(value, "(%d+)%s*/%s*(%d+)")
			if a and b then
				return tonumber(a), tonumber(b)
			end
			local n = tonumber((value:gsub(",", "")))
			if n then
				return n, nil
			end
		end
		return nil, nil
	end

	local function recordParsedProgress(familyBase, taskKey, current, goal, done, source)
		if not familyBase or not taskKey then
			return false
		end
		local entry = api:setLiveTaskProgress(familyBase, taskKey, current, goal, done)
		_G.masteryLastParsedProgress = {
			family = familyBase,
			task = taskKey,
			current = entry and entry.current,
			goal = entry and entry.goal,
			done = entry and entry.done,
			source = source,
			at = os.clock(),
		}
		return true
	end

	-- Game mastery reports are tagged arrays, not named tables:
	--   report[1] = { currentMP, level, levelStartMP, levelEndMP }
	--   { "ico", iconMap }
	--   { "fam", { {speciesId, unlocked}, ... }, medals }
	--   { "evt", description, oldProgress, newProgress, goal, mpReward }
	--   { "mdl", ?, newMedals }
	--   { "lvl" | "add" | "mp" | "rwd", ... }
	function api:ingestMasteryReport(report, opts)
		opts = opts or {}
		if type(report) ~= "table" then
			return 0
		end

		-- Detect tagged report: first row is a numeric tuple, or any row starts with fam/evt/ico.
		local looksTagged = false
		local header = report[1]
		if type(header) == "table"
			and type(header[1]) == "number"
			and type(header[2]) == "number"
			and #header >= 2
		then
			looksTagged = true
		end
		if not looksTagged then
			for _, row in ipairs(report) do
				if type(row) == "table" and (row[1] == "fam" or row[1] == "evt" or row[1] == "ico") then
					looksTagged = true
					break
				end
			end
		end
		if not looksTagged then
			return 0
		end

		local found = 0
		local activeFamily = opts.defaultFamily
		local source = opts.source or "masteryReport"

		for _, row in ipairs(report) do
			if type(row) == "table" then
				local tag = row[1]
				if tag == "fam" then
					activeFamily = resolveFamilyFromMembers(row[2]) or activeFamily or opts.defaultFamily
				elseif tag == "evt" then
					local description = sanitizeTaskDescription(row[2])
					local oldProgress = tonumber(row[3])
					local newProgress = tonumber(row[4])
					local goal = tonumber(row[5])
					local taskKey = resolveTaskKey(description) or opts.defaultTask
					local familyBase = activeFamily or opts.defaultFamily
					if familyBase and taskKey and newProgress ~= nil then
						local done = goal ~= nil and goal > 0 and newProgress >= goal
						if recordParsedProgress(familyBase, taskKey, newProgress, goal, done, source .. ":evt") then
							found = found + 1
						end
						if done and oldProgress ~= nil and goal ~= nil and oldProgress < goal then
							_G.masteryLastParsedProgress = _G.masteryLastParsedProgress or {}
							_G.masteryLastParsedProgress.justCompleted = true
							_G.masteryLastParsedProgress.old = oldProgress
						end
					elseif familyBase and opts.defaultTask and newProgress ~= nil and not resolveTaskKey(description) then
						local done = goal ~= nil and goal > 0 and newProgress >= goal
						if recordParsedProgress(familyBase, opts.defaultTask, newProgress, goal, done, source .. ":evtDefault") then
							found = found + 1
						end
					end
				end
			end
		end

		return found
	end

	function api:ingestLoomianMasteryList(list, opts)
		opts = opts or {}
		if type(list) ~= "table" then
			return 0
		end

		local found = 0
		local source = opts.source or "getLMastery"
		for _, entry in ipairs(list) do
			if type(entry) == "table" then
				local members = entry[1]
				local tasks = entry[4]
				if members == nil and entry.members then
					members = entry.members
					tasks = entry.tasks or entry.events or entry.list
				end
				local familyBase = resolveFamilyFromMembers(members) or opts.defaultFamily
				if familyBase and type(tasks) == "table" then
					for _, taskRow in ipairs(tasks) do
						if type(taskRow) == "table" then
							local description = sanitizeTaskDescription(taskRow[1] or taskRow.desc or taskRow.description)
							local current = tonumber(taskRow[2] or taskRow.current or taskRow.progress)
							local goal = tonumber(taskRow[3] or taskRow.goal or taskRow.max)
							local taskKey = resolveTaskKey(description)
							if taskKey and current ~= nil then
								local done = goal ~= nil and goal > 0 and current >= goal
								if recordParsedProgress(familyBase, taskKey, current, goal, done, source) then
									found = found + 1
								end
							end
						end
					end
				end
			end
		end
		return found
	end

	-- Recursively walk game payloads for family/task/progress triples.
	function api:ingestProgressPayload(payload, opts)
		opts = opts or {}
		if payload == nil then
			return 0
		end

		local found = 0
		local seen = opts.seen or {}
		if type(payload) == "table" then
			if seen[payload] then
				return 0
			end
			seen[payload] = true
		end

		local function consider(familyHint, taskHint, current, goal, done, source)
			local familyBase = resolveFamilyBase(familyHint) or opts.defaultFamily
			local taskKey = resolveTaskKey(taskHint) or opts.defaultTask
			if not familyBase or not taskKey then
				return
			end
			if recordParsedProgress(familyBase, taskKey, current, goal, done, source) then
				found = found + 1
			end
		end

		if type(payload) ~= "table" then
			local cur, goal = coerceNumber(payload)
			if cur ~= nil and (opts.defaultFamily or opts.defaultTask) then
				consider(opts.defaultFamily, opts.defaultTask, cur, goal, nil, opts.source or "scalar")
			end
			return found
		end

		-- Direct object shape.
		local familyHint = payload.family or payload.Family
			or payload.loomian or payload.Loomian
			or payload.name or payload.Name
			or payload.species or payload.Species
			or payload.base or payload.Base
			or payload.loomianName or payload.monsterName
			or payload.idName
		local taskHint = payload.task or payload.Task
			or payload.taskName or payload.TaskName
			or payload.requirement or payload.Requirement
			or payload.objective or payload.Objective
			or payload.desc or payload.description or payload.Description
			or payload.label or payload.Label
			or payload.type or payload.Type
			or payload.id or payload.Id or payload.key or payload.Key
		local current = payload.current or payload.Current
			or payload.progress or payload.Progress
			or payload.amount or payload.Amount
			or payload.value or payload.Value
			or payload.count or payload.Count
			or payload.num or payload.Num
			or payload.have or payload.Have
			or payload.n or payload.x
		local goal = payload.goal or payload.Goal
			or payload.max or payload.Max
			or payload.target or payload.Target
			or payload.needed or payload.Needed
			or payload.total or payload.Total
			or payload.requirementValue
		local done = payload.completed or payload.Completed
			or payload.done or payload.Done
			or payload.finished or payload.Finished
			or payload.complete or payload.Complete

		local curNum, goalFromCurrent = coerceNumber(current)
		local goalNum = coerceNumber(goal)
		if goalNum == nil then
			goalNum = goalFromCurrent
		end
		-- "12/30" style in a single progress field.
		if type(payload.progressText) == "string" or type(payload.text) == "string" then
			local c2, g2 = coerceNumber(payload.progressText or payload.text)
			curNum = curNum or c2
			goalNum = goalNum or g2
		end

		if (familyHint or opts.defaultFamily) and (taskHint or opts.defaultTask) and (curNum ~= nil or done ~= nil) then
			consider(familyHint, taskHint, curNum, goalNum, done, opts.source or "object")
		end

		-- Dictionary keyed by family/member name.
		for key, value in pairs(payload) do
			if type(key) == "string" or type(key) == "number" then
				local keyFamily = resolveFamilyBase(key)
				local keyTask = resolveTaskKey(key)
				if type(value) == "table" then
					found = found + api:ingestProgressPayload(value, {
						seen = seen,
						defaultFamily = keyFamily or opts.defaultFamily,
						defaultTask = keyTask or opts.defaultTask,
						source = opts.source or "nested",
					})
				elseif keyFamily and opts.defaultTask then
					local c, g = coerceNumber(value)
					if c ~= nil then
						consider(keyFamily, opts.defaultTask, c, g, nil, "map")
					end
				elseif keyTask and opts.defaultFamily then
					local c, g = coerceNumber(value)
					if c ~= nil then
						consider(opts.defaultFamily, keyTask, c, g, nil, "map")
					end
				end
			end
		end

		return found
	end

	function api:scanMasteryModuleProgress()
		local mastery = api:probeMasteryModule()
		if type(mastery) ~= "table" then
			return 0
		end

		local found = 0
		local interestingKeys = {
			"data", "Data", "progress", "Progress", "tasks", "Tasks",
			"loomians", "Loomians", "families", "Families", "mastery", "Mastery",
			"entries", "Entries", "list", "List", "cache", "Cache", "state", "State",
			"info", "Info", "current", "Current",
		}

		for _, key in ipairs(interestingKeys) do
			local value = type(_G.F.safeTableGet) == "function" and _G.F.safeTableGet(mastery, key) or mastery[key]
			if value ~= nil then
				found = found + api:ingestProgressPayload(value, { source = "Menu.mastery." .. key })
			end
		end

		-- Method probes that might return live progress.
		for _, methodName in ipairs({
			"getProgress", "GetProgress", "getData", "GetData",
			"getMastery", "GetMastery", "getLoomianMastery", "GetLoomianMastery",
			"getTasks", "GetTasks", "serialize", "Serialize",
		}) do
			local method = mastery[methodName]
			if type(method) == "function" then
				local ok, result = pcall(method, mastery)
				if ok and result ~= nil then
					found = found + api:ingestProgressPayload(result, { source = "Menu.mastery:" .. methodName })
				end
			end
		end

		return found
	end

	function api:tryFetchServerProgress(family)
		family = family or api:getSelectedFamily()
		if type(_G.F.pdsGet) ~= "function" then
			return nil
		end

		-- Real game APIs (from Menu.mastery):
		--   getLMastery -> Loomian Mastery task list
		--   getOMastery / getTMastery -> overall / trainer mastery level
		local probes = {
			{ "getLMastery" },
			{ "getOMastery" },
			{ "getTMastery" },
			{ "getMastery" },
			{ "getLoomianMastery" },
			{ "masteryProgress" },
			{ "getMasteryProgress" },
			{ "loomianMastery" },
			{ "getMasteryData" },
			{ "masteryData" },
			{ "getMasteryInfo" },
		}
		if family then
			table.insert(probes, { "getLMastery", family.base })
			table.insert(probes, { "getMastery", family.base })
			table.insert(probes, { "getLoomianMastery", family.base })
			table.insert(probes, { "getMasteryProgress", family.base })
			table.insert(probes, { "getMasteryData", family.base })
			if family.members and family.members[1] then
				table.insert(probes, { "getMastery", family.members[1] })
				table.insert(probes, { "getLoomianMastery", family.members[1] })
			end
		end

		for _, probe in ipairs(probes) do
			local action = probe[1]
			local arg = probe[2]
			local ok, result
			if arg ~= nil then
				ok, result = _G.F.pdsGet(action, arg)
			else
				ok, result = _G.F.pdsGet(action)
			end
			if ok and result ~= nil then
				_G.masteryServerProgress = result
				local found = 0
				if action == "getLMastery" then
					-- PDS may return (list, extra) — pdsGet usually yields the first value,
					-- but tolerate { list, extra } wrapping.
					local list = result
					if type(result) == "table" and type(result[1]) == "table" and result[1][1] == nil and result[1].members == nil then
						-- Already a list of family rows.
						list = result
					elseif type(result) == "table" and type(result[1]) == "table" and type(result[1][1]) == "table" then
						list = result
					end
					found = api:ingestLoomianMasteryList(list, {
						source = "PDS:getLMastery",
						defaultFamily = family and family.base or nil,
					})
					-- Also try second return if pdsGet packed multiples (rare).
					if found == 0 and type(result) == "table" and result[1] ~= nil and result[2] ~= nil then
						found = api:ingestLoomianMasteryList(result[1], {
							source = "PDS:getLMastery#1",
							defaultFamily = family and family.base or nil,
						})
					end
				else
					found = api:ingestMasteryReport(result, {
						source = "PDS:" .. action,
						defaultFamily = family and family.base or nil,
					})
					if found == 0 then
						api:ingestProgressPayload(result, {
							source = "PDS:" .. action,
							defaultFamily = family and family.base or nil,
						})
					end
				end
				return result
			end
		end

		return nil
	end

	function api:installProgressCaptureHook()
		if type(_G.F.installJackStyleGameplayHooks) == "function" then
			pcall(_G.F.installJackStyleGameplayHooks)
		end
		progressHookInstalled = true
		return true
	end

	function api:formatLiveProgress(family, taskEntry)
		if not family or not taskEntry then
			return "Progress: —"
		end
		local live = api:getLiveTaskProgress(family.base, taskEntry.task)
		if not live then
			local goal = taskEntry.value
			if goal == "all" or goal == "" or goal == nil then
				return "Progress: waiting for game update…"
			end
			return string.format("Progress: ?/%s (watching game)", tostring(goal))
		end
		if live.done then
			return string.format("Progress: DONE (%s/%s)", tostring(live.current or live.goal or "?"), tostring(live.goal or "?"))
		end
		if live.current ~= nil and live.goal ~= nil then
			return string.format("Progress: %s/%s", tostring(live.current), tostring(live.goal))
		end
		if live.current ~= nil then
			return string.format("Progress: %s", tostring(live.current))
		end
		return "Progress: waiting for game update…"
	end

	function api:maybeAdvanceFromLiveProgress(opts)
		opts = opts or {}
		if not api:isEnabled() and not opts.force then
			return false
		end

		local family = api:getSelectedFamily()
		local taskEntry = select(1, api:resolveTask(family))
		if not family or not taskEntry then
			return false
		end

		local live = api:getLiveTaskProgress(family.base, taskEntry.task)
		local complete = api:isTaskCompleted(family.base, taskEntry.task)
		if live and live.done then
			complete = true
		end
		if live and live.current ~= nil and live.goal ~= nil and live.goal > 0 and live.current >= live.goal then
			complete = true
		end

		if not complete then
			return false
		end

		-- Debounce rapid double-advances from multiple payload paths.
		local gateKey = normalizeName(family.base) .. "::" .. taskEntry.task
		local now = os.clock()
		if _G.masteryLastAutoAdvanceKey == gateKey and (now - (_G.masteryLastAutoAdvanceAt or 0)) < 2.5 then
			return false
		end
		_G.masteryLastAutoAdvanceKey = gateKey
		_G.masteryLastAutoAdvanceAt = now

		api:markTaskCompleted(family.base, taskEntry.task, true)
		notify(family.base .. " " .. taskEntry.task .. " complete — next task", 4)
		local ok, result = api:advanceToNextTask(true)
		if ok then
			setStatus("Auto-advanced to " .. MasteryData.formatTask(result) .. " | " .. api:formatLiveProgress(family, result))
		else
			setStatus(tostring(result))
		end
		return true
	end

	function api:onProgressUpdate(update, ...)
		local extras = { ... }
		_G.masteryLastProgressUpdate = update
		_G.masteryLastProgressArgs = { update }
		for _, extra in ipairs(extras) do
			table.insert(_G.masteryLastProgressArgs, extra)
		end
		_G.masteryLastProgressAt = os.clock()

		local family = api:getSelectedFamily()
		local taskEntry = select(1, api:resolveTask(family))
		local found = 0
		local ingestOpts = {
			source = "showProgressUpdate",
			defaultFamily = family and family.base or nil,
			defaultTask = taskEntry and taskEntry.task or nil,
		}

		-- Hook receives mastery:showProgressUpdate(report, embedded)
		-- so args are often: self/masteryModule, report, bool.
		local candidates = { update }
		for _, extra in ipairs(extras) do
			table.insert(candidates, extra)
		end

		for index, candidate in ipairs(candidates) do
			if type(candidate) == "table" then
				local opts = {
					source = ingestOpts.source .. "#" .. tostring(index),
					defaultFamily = ingestOpts.defaultFamily,
					defaultTask = ingestOpts.defaultTask,
				}
				local tagged = api:ingestMasteryReport(candidate, opts)
				if tagged > 0 then
					found = found + tagged
				else
					found = found + api:ingestProgressPayload(candidate, opts)
				end
			end
		end

		-- If the game sent a bare list of numbers for the active task, keep last.
		if found == 0 and type(update) == "table" and family and taskEntry then
			-- Common pattern: { current, max } or { [1]=current, [2]=max }
			-- Skip if this looks like the mastery module / tagged report header.
			local c = tonumber(update[1] or update.current or update.progress)
			local g = tonumber(update[2] or update.max or update.goal)
			if c ~= nil and type(update[1]) ~= "table" and update.showProgressUpdate == nil then
				recordParsedProgress(family.base, taskEntry.task, c, g, nil, "positional")
				found = found + 1
			end
		end

		if family and taskEntry then
			setStatus(api:formatLiveProgress(family, taskEntry) .. " | " .. MasteryData.formatTask(taskEntry))
			setLabelText(tipLabel, api:formatLiveProgress(family, taskEntry))
		end

		api:maybeAdvanceFromLiveProgress()
	end

	function api:refreshLiveProgress(opts)
		opts = opts or {}
		local family = api:getSelectedFamily()
		api:scanMasteryModuleProgress()
		if opts.fetchServer ~= false then
			api:tryFetchServerProgress(family)
		end
		local taskEntry = select(1, api:resolveTask(family))
		if family and taskEntry then
			setLabelText(tipLabel, api:formatLiveProgress(family, taskEntry))
		end
		api:maybeAdvanceFromLiveProgress()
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
			pcall(function()
				api:refreshLiveProgress({ fetchServer = true })
			end)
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

		-- Periodically re-scan Menu.mastery / PDS and auto-advance if the game says done.
		local now = os.clock()
		if now - (_G.masteryLastProgressScanAt or 0) >= 2.5 then
			_G.masteryLastProgressScanAt = now
			pcall(function()
				api:refreshLiveProgress({ fetchServer = true })
			end)
		end

		if api:maybeAdvanceFromLiveProgress() then
			return true, "advanced"
		end

		local family, taskEntry, reason = api:describeCurrent()
		if not family or not taskEntry then
			setStatus(tostring(reason or "waiting"))
			return false, reason
		end

		local mode = MasteryData.taskMode(taskEntry.task)
		api:applySettingsForTask(family, taskEntry)

		local progressText = api:formatLiveProgress(family, taskEntry)

		if mode == "Manual" then
			setStatus("Manual: " .. MasteryData.formatTask(taskEntry) .. " | " .. progressText)
			return false, "manual"
		end

		if mode == "Rally" then
			if type(_G.F.runAutoRally) == "function" then
				local didWork, rallyReason = _G.F.runAutoRally()
				if didWork then
					setStatus("Rally inbox handled | " .. progressText)
					return true
				end
				setStatus("Rally waiting: " .. tostring(rallyReason or "no rallied Loomians") .. " | " .. progressText)
				return false, rallyReason
			end
			return false, "rally helper missing"
		end

		local source = api:getSourceMode()
		if source == "Trainers" then
			setStatus("Trainer grind: " .. MasteryData.formatTask(taskEntry) .. " | " .. progressText)
		else
			setStatus("Battling: " .. MasteryData.formatTask(taskEntry) .. " | " .. progressText)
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
			Name = "Refresh Live Progress",
			Icon = "refresh-cw",
			Callback = function()
				api:installProgressCaptureHook()
				api:refreshLiveProgress({ fetchServer = true })
				local family, taskEntry = api:describeCurrent()
				local text = api:formatLiveProgress(family, taskEntry)
				setStatus(text)
				notify(text, 4)
				if _G.masteryLastParsedProgress then
					print("[LLSPLOIT][Mastery] last parsed", _G.HttpService and _G.HttpService:JSONEncode(_G.masteryLastParsedProgress) or _G.masteryLastParsedProgress)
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
		tab:AddLabel("Watches Menu.mastery.showProgressUpdate + battle mastery payloads.")
		tab:AddLabel("When a task hits its goal, Auto Mastery marks it done and advances.")
		tab:AddLabel("Best Move uses the type chart (SE preferred for KnockOutEffective).")
		tab:AddLabel("Keep Mastery Fast Battle off unless you want max speed.")
		tab:AddLabel("Evolutions + Bond stay manual unless the game reports them complete.")

		api:refreshUi()
	end

	return api
end)()

_G.MasteryAutomation = MasteryAutomation
if getgenv then
	getgenv().MasteryAutomation = MasteryAutomation
end

return { name = "mastery", MasteryAutomation = MasteryAutomation }
