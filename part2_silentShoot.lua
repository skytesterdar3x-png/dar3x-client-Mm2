-- Dar3x client | part2_silentShoot.lua (v2.2.0-roster)
-- Архив команд с запуска, жёсткий игнор своей команды, фолбэк по частям тела, стены + порог перехвата

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer

local Module = {
	Version = "2.2.0-roster",
	Enabled = false,
	TargetMode = "Tors", -- "Tors" | "Head"
	WallCheck = true,
	FallbackClosed = false, -- по умолчанию враг за стеной не выбирается
	ShowLine = true,
	MinRayLen = 1,
	MaxRayLen = 1500,
	SwitchMargin = 35, -- если другой открытый враг ближе на эту величину (или текущая цель мертва), переключаемся
	ArchiveInterval = 0.2,
}

local Roster = {} -- [userId] = { plr = Player, teamKey = string|nil, isAlly = boolean, lastSeen = number }
local currentTargetUserId = nil
local currentTargetPart = nil

local hookInstalled = false
local inHook = false
local oldNamecall
local conns = {}
local diedConn = nil
local respawnToken = 0
local archiveRunning = true

local tracerFolder = workspace:FindFirstChild("K9_SilentTracers")
if not tracerFolder then
	tracerFolder = Instance.new("Folder")
	tracerFolder.Name = "K9_SilentTracers"
	tracerFolder.Parent = workspace
end

local function isVec3Ok(v)
	return typeof(v) == "Vector3"
		and v.X == v.X and math.abs(v.X) ~= math.huge
		and v.Y == v.Y and math.abs(v.Y) ~= math.huge
		and v.Z == v.Z and math.abs(v.Z) ~= math.huge
end

local function readTeamKey(plr)
	if not plr or not plr.Parent then return nil end
	local okAttr, attr = pcall(function()
		return plr:GetAttribute("TeamId")
	end)
	if okAttr and attr ~= nil and tostring(attr) ~= "" then
		return "A:" .. tostring(attr)
	end
	local okTeam, team = pcall(function()
		return plr.Team
	end)
	if okTeam and team ~= nil then
		return "T:" .. tostring(team.Name)
	end
	return nil
end

local function rebuildArchive()
	local myTeam = readTeamKey(LocalPlayer)
	local activeIds = {}

	for _, plr in ipairs(Players:GetPlayers()) do
		local uid = plr.UserId
		activeIds[uid] = true
		local tKey = readTeamKey(plr)
		local isSelf = (plr == LocalPlayer)
		local isAlly = isSelf or (myTeam ~= nil and tKey ~= nil and tKey == myTeam)

		local entry = Roster[uid]
		if not entry then
			entry = { plr = plr, teamKey = tKey, isAlly = isAlly, lastSeen = os.clock() }
			Roster[uid] = entry
		else
			entry.plr = plr
			entry.teamKey = tKey
			entry.isAlly = isAlly
			entry.lastSeen = os.clock()
		end
	end

	for uid in pairs(Roster) do
		if not activeIds[uid] then
			Roster[uid] = nil
			if currentTargetUserId == uid then
				currentTargetUserId = nil
				currentTargetPart = nil
			end
		end
	end

	if currentTargetUserId ~= nil then
		local cur = Roster[currentTargetUserId]
		if not cur or cur.isAlly then
			currentTargetUserId = nil
			currentTargetPart = nil
		end
	end
end

local function getCharacterAnchor(char)
	if not char or not char.Parent then return nil end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then return root end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("Head")
	if torso and torso:IsA("BasePart") then return torso end
	for _, d in ipairs(char:GetChildren()) do
		if d:IsA("BasePart") then
			return d
		end
	end
	return nil
end

local function getAimPart(char)
	if not char or not char.Parent then return nil end
	if Module.TargetMode == "Head" then
		local h = char:FindFirstChild("Head")
		if h and h:IsA("BasePart") and isVec3Ok(h.Position) then return h end
	end
	for _, name in ipairs({ "HumanoidRootPart", "UpperTorso", "Torso", "LowerTorso", "Head" }) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") and isVec3Ok(p.Position) then
			return p
		end
	end
	return getCharacterAnchor(char)
end

local function isEnemyAlive(entry)
	if not entry or entry.isAlly then return false end
	local plr = entry.plr
	if not plr or plr == LocalPlayer or not plr.Parent then return false end
	local char = plr.Character
	if not char or not char:IsDescendantOf(workspace) then return false end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return false
	end

	local anchor = getCharacterAnchor(char)
	if not anchor or not isVec3Ok(anchor.Position) then
		return false
	end
	return true, char, anchor
end

local function buildIgnoreList(targetChar)
	local ignore = { tracerFolder }
	if targetChar then
		table.insert(ignore, targetChar)
	end
	for _, entry in pairs(Roster) do
		if entry.isAlly and entry.plr and entry.plr.Character then
			table.insert(ignore, entry.plr.Character)
		end
	end
	return ignore
end

local function isOpenFromOrigin(origin, char, part)
	local delta = part.Position - origin
	local dist = delta.Magnitude
	if dist < 2.5 then return true end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = buildIgnoreList(char)
	params.IgnoreWater = true

	local ok, hit = pcall(function()
		return workspace:Raycast(origin, delta, params)
	end)
	if not ok then
		return false
	end
	if hit == nil then
		return true
	end
	return hit.Instance and hit.Instance:IsDescendantOf(char) or false
end

local function selectTarget(origin)
	local myEntry = Roster[LocalPlayer.UserId]
	local myChar = myEntry and myEntry.plr and myEntry.plr.Character or LocalPlayer.Character
	local myAnchor = getCharacterAnchor(myChar)
	local refPos = (myAnchor and isVec3Ok(myAnchor.Position)) and myAnchor.Position or origin

	local candidates = {}
	local anyEnemyExists = false

	for uid, entry in pairs(Roster) do
		if uid ~= LocalPlayer.UserId and not entry.isAlly then
			local alive, char, anchor = isEnemyAlive(entry)
			if alive then
				anyEnemyExists = true
				local part = getAimPart(char)
				if part then
					local dist = (anchor.Position - refPos).Magnitude
					local open = (not Module.WallCheck) or isOpenFromOrigin(origin, char, part)
					table.insert(candidates, {
						uid = uid,
						part = part,
						dist = dist,
						open = open,
					})
				end
			end
		end
	end

	if not anyEnemyExists then
		currentTargetUserId = nil
		currentTargetPart = nil
		return nil
	end

	-- 1. Приоритет: только открытые соперники (без стены перед ними)
	local openList = {}
	for _, c in ipairs(candidates) do
		if c.open then
			table.insert(openList, c)
		end
	end

	local pool = (#openList > 0) and openList or (Module.FallbackClosed and candidates or nil)
	if not pool or #pool == 0 then
		currentTargetUserId = nil
		currentTargetPart = nil
		return nil
	end

	table.sort(pool, function(a, b)
		return a.dist < b.dist
	end)

	local best = pool[1]

	-- Проверяем текущую цель: держим её, пока она в пуле и новый лидер не ближе на SwitchMargin
	local currentCandidate = nil
	if currentTargetUserId ~= nil then
		for _, c in ipairs(pool) do
			if c.uid == currentTargetUserId then
				currentCandidate = c
				break
			end
		end
	end

	if currentCandidate then
		if (currentCandidate.dist - best.dist) >= Module.SwitchMargin then
			currentTargetUserId = best.uid
			currentTargetPart = best.part
		else
			currentTargetPart = currentCandidate.part
		end
	else
		currentTargetUserId = best.uid
		currentTargetPart = best.part
	end

	return currentTargetPart
end

local function spawnTracer(fromPos, toPos)
	if not Module.ShowLine then return end
	if not isVec3Ok(fromPos) or not isVec3Ok(toPos) then return end
	local delta = toPos - fromPos
	local dist = delta.Magnitude
	if dist > 800 then return end
	if dist < 0.25 then
		toPos = fromPos + Vector3.new(0, 0.25, -0.5)
		delta = toPos - fromPos
		dist = delta.Magnitude
	end

	pcall(function()
		if not tracerFolder or not tracerFolder.Parent then
			tracerFolder = workspace:FindFirstChild("K9_SilentTracers")
			if not tracerFolder then
				tracerFolder = Instance.new("Folder")
				tracerFolder.Name = "K9_SilentTracers"
				tracerFolder.Parent = workspace
			end
		end
		local beam = Instance.new("Part")
		beam.Name = "Tracer"
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.Material = Enum.Material.Neon
		beam.Color = Color3.fromRGB(0, 215, 255)
		beam.Transparency = 0.35
		beam.Size = Vector3.new(0.08, 0.08, dist)
		beam.CFrame = CFrame.lookAt(fromPos, toPos) * CFrame.new(0, 0, -dist * 0.5)
		beam.Parent = tracerFolder
		Debris:AddItem(beam, 0.2)
	end)
end

local function ensureHook()
	if hookInstalled or not hookmetamethod or not getnamecallmethod then
		return hookInstalled
	end
	local ok = pcall(function()
		oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
			if inHook then
				return oldNamecall(self, ...)
			end
			local method = getnamecallmethod()
			if Module.Enabled and self == workspace and method == "Raycast" then
				local origin, dir, params = ...
				if isVec3Ok(origin) and isVec3Ok(dir) then
					local mag = dir.Magnitude
					if mag >= Module.MinRayLen and mag <= Module.MaxRayLen then
						inHook = true
						local okCall, res = pcall(function()
							local part = selectTarget(origin)
							if not part or not part.Parent then
								return oldNamecall(self, origin, dir, params)
							end
							local delta = part.Position - origin
							local unit = delta.Magnitude > 0.001 and delta.Unit or Vector3.new(0, 0, -1)
							local len = math.max(mag, delta.Magnitude + 10, 150)
							local out = oldNamecall(self, origin, unit * len, params)
							if Module.ShowLine then
								local tp = part.Position
								task.defer(function()
									spawnTracer(origin, tp)
								end)
							end
							return out
						end)
						inHook = false
						if okCall then return res end
						return oldNamecall(self, ...)
					end
				end
			end
			return oldNamecall(self, ...)
		end)
	end)
	hookInstalled = ok
	return hookInstalled
end

local function bindDied(char)
	if diedConn then
		diedConn:Disconnect()
		diedConn = nil
	end
	if not char then return end
	respawnToken += 1
	local tok = respawnToken
	task.spawn(function()
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 6)
		if tok ~= respawnToken or not hum or not char.Parent then return end
		diedConn = hum.Died:Connect(function()
			inHook = false
			currentTargetUserId = nil
			currentTargetPart = nil
			rebuildArchive()
		end)
	end)
end

local function hookPlayerTeamSignals(plr)
	table.insert(conns, plr:GetAttributeChangedSignal("TeamId"):Connect(rebuildArchive))
	table.insert(conns, plr:GetPropertyChangedSignal("Team"):Connect(rebuildArchive))
end

for _, plr in ipairs(Players:GetPlayers()) do
	hookPlayerTeamSignals(plr)
end
table.insert(conns, Players.PlayerAdded:Connect(function(plr)
	hookPlayerTeamSignals(plr)
	rebuildArchive()
end))
table.insert(conns, Players.PlayerRemoving:Connect(function(plr)
	Roster[plr.UserId] = nil
	if currentTargetUserId == plr.UserId then
		currentTargetUserId = nil
		currentTargetPart = nil
	end
end))

rebuildArchive()

task.spawn(function()
	while archiveRunning do
		task.wait(Module.ArchiveInterval)
		if not archiveRunning then break end
		pcall(rebuildArchive)
	end
end)

function Module.ResetLock()
	inHook = false
	currentTargetUserId = nil
	currentTargetPart = nil
	rebuildArchive()
	pcall(function()
		if tracerFolder and tracerFolder.Parent then
			tracerFolder:ClearAllChildren()
		end
	end)
end

function Module.ForceRestartAfterRespawn(char)
	local m, w, l, f, mn, mx, sw =
		Module.TargetMode, Module.WallCheck, Module.ShowLine,
		Module.FallbackClosed, Module.MinRayLen, Module.MaxRayLen, Module.SwitchMargin
	inHook = false
	Module.ResetLock()
	bindDied(char)
	Module.TargetMode, Module.WallCheck, Module.ShowLine,
		Module.FallbackClosed, Module.MinRayLen, Module.MaxRayLen, Module.SwitchMargin = m, w, l, f, mn, mx, sw
	if Module.Enabled then
		ensureHook()
	end
end

function Module.SetTargetMode(mode)
	Module.TargetMode = (mode == "Head") and "Head" or "Tors"
	currentTargetPart = nil
end

function Module.SetWallCheck(on)
	Module.WallCheck = on and true or false
	currentTargetUserId = nil
	currentTargetPart = nil
end

function Module.SetShowLine(on)
	Module.ShowLine = on and true or false
end

function Module.SetEnabled(on)
	Module.Enabled = on and true or false
	inHook = false
	rebuildArchive()
	if Module.Enabled then
		return ensureHook()
	end
	Module.ResetLock()
	return true
end

if LocalPlayer.Character then
	bindDied(LocalPlayer.Character)
end

table.insert(conns, LocalPlayer.CharacterAdded:Connect(function(char)
	Module.ForceRestartAfterRespawn(char)
end))
table.insert(conns, LocalPlayer.CharacterRemoving:Connect(function()
	inHook = false
	currentTargetUserId = nil
	currentTargetPart = nil
end))

function Module.Destroy()
	archiveRunning = false
	respawnToken += 1
	Module.Enabled = false
	inHook = false
	currentTargetUserId = nil
	currentTargetPart = nil
	if diedConn then diedConn:Disconnect() diedConn = nil end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
end

print("[SilentShoot] module loaded v" .. Module.Version)
return Module
