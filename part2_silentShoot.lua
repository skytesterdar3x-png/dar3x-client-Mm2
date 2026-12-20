-- Dar3x client | part2_silentShoot.lua (v2.0.3-respawnfix)
-- Физика DirOnly 360°, StickyLock, строгий TeamId анти-тим, принудительный рестарт после респавна без сброса настроек

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer

local Module = {
	Version = "2.0.3-ss",
	Enabled = false,
	TargetMode = "Tors", -- "Tors" | "Head" (сохраняется при респавне)
	WallCheck = true,
	FallbackClosed = false,
	ShowLine = true,
	MinRayLen = 10,
}

local lockedUserId = nil
local hookInstalled = false
local inHook = false
local oldNamecall
local conns = {}
local diedConn = nil
local respawnToken = 0

local tracerFolder = workspace:FindFirstChild("K9_SilentTracers")
if not tracerFolder then
	tracerFolder = Instance.new("Folder")
	tracerFolder.Name = "K9_SilentTracers"
	tracerFolder.Parent = workspace
end

local function isFiniteVec3(v)
	return typeof(v) == "Vector3"
		and v.X == v.X and math.abs(v.X) ~= math.huge
		and v.Y == v.Y and math.abs(v.Y) ~= math.huge
		and v.Z == v.Z and math.abs(v.Z) ~= math.huge
end

local function isAliveInWorld(plr)
	local char = plr and plr.Character
	if not char or not char:IsDescendantOf(workspace) then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root:IsDescendantOf(workspace) then
		return nil, nil, nil
	end
	return char, hum, root
end

local function getTeamKey(plr)
	if not plr then return nil end
	local attr = plr:GetAttribute("TeamId")
	if attr ~= nil and tostring(attr) ~= "" then
		return "A:" .. tostring(attr)
	end
	if plr.Team ~= nil then
		return "T:" .. tostring(plr.Team.Name)
	end
	return nil
end

local function isEnemyStrict(plr)
	if not plr or plr == LocalPlayer then return false end
	local myKey = getTeamKey(LocalPlayer)
	local theirKey = getTeamKey(plr)
	if myKey == nil or theirKey == nil then return false end
	return myKey ~= theirKey
end

local function pickPart(char)
	if not char then return nil end
	if Module.TargetMode == "Head" then
		local h = char:FindFirstChild("Head")
		return (h and h:IsA("BasePart") and h:IsDescendantOf(char)) and h or nil
	end
	for _, name in ipairs({ "HumanoidRootPart", "UpperTorso", "Torso", "LowerTorso" }) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") and p:IsDescendantOf(char) then
			return p
		end
	end
	return nil
end

local function isOpenFromOrigin(origin, char, part)
	local delta = part.Position - origin
	local dist = delta.Magnitude
	if dist < 2.5 then return true end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { char, tracerFolder }
	local myChar = LocalPlayer.Character
	if myChar then
		table.insert(ignore, myChar)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true

	local ok, hit = pcall(function()
		return workspace:Raycast(origin, delta, params)
	end)
	return ok and hit == nil
end

local function getPlayerByUserId(userId)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.UserId == userId then return plr end
	end
	return nil
end

local function evaluatePlayer(plr, origin, refPos)
	if not isEnemyStrict(plr) then return nil end
	local char, _, root = isAliveInWorld(plr)
	if not char or not root then return nil end

	local part = pickPart(char)
	if not part or not isFiniteVec3(part.Position) then return nil end

	local open = (not Module.WallCheck) or isOpenFromOrigin(origin, char, part)
	local dist = (root.Position - refPos).Magnitude
	return { plr = plr, part = part, open = open, dist = dist }
end

local function findTargetSticky(origin)
	local _, _, myRoot = isAliveInWorld(LocalPlayer)
	local refPos = myRoot and myRoot.Position or origin

	if lockedUserId ~= nil then
		local curPlr = getPlayerByUserId(lockedUserId)
		local curData = curPlr and evaluatePlayer(curPlr, origin, refPos) or nil
		if curData and (not Module.WallCheck or curData.open) then
			return curData.part
		end
		lockedUserId = nil
	end

	local bestOpen, bestClosed
	for _, plr in ipairs(Players:GetPlayers()) do
		local data = evaluatePlayer(plr, origin, refPos)
		if data then
			if data.open then
				if not bestOpen or data.dist < bestOpen.dist then bestOpen = data end
			else
				if not bestClosed or data.dist < bestClosed.dist then bestClosed = data end
			end
		end
	end

	if bestOpen then
		lockedUserId = bestOpen.plr.UserId
		return bestOpen.part
	end
	if Module.FallbackClosed and bestClosed then
		lockedUserId = bestClosed.plr.UserId
		return bestClosed.part
	end
	return nil
end

local function spawnTracer(fromPos, toPos)
	if not Module.ShowLine then return end
	if not isFiniteVec3(fromPos) or not isFiniteVec3(toPos) then return end
	local delta = toPos - fromPos
	local dist = delta.Magnitude
	if dist > 600 then return end
	if dist < 0.25 then
		toPos = fromPos + Vector3.new(0, 0.25, -0.5)
		delta = toPos - fromPos
		dist = delta.Magnitude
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
				if isFiniteVec3(origin) and isFiniteVec3(dir) and dir.Magnitude >= Module.MinRayLen then
					inHook = true
					local okCall, res = pcall(function()
						local part = findTargetSticky(origin)
						if not part then
							return oldNamecall(self, origin, dir, params)
						end

						local delta = part.Position - origin
						local unitDir = (delta.Magnitude > 0.001) and delta.Unit or Vector3.new(0, 0, -1)
						local rayLen = math.max(dir.Magnitude, delta.Magnitude + 8, 150)
						local newDir = unitDir * rayLen

						local rayRes = oldNamecall(self, origin, newDir, params)
						if Module.ShowLine then
							local targetPos = part.Position
							task.defer(function()
								spawnTracer(origin, targetPos)
							end)
						end
						return rayRes
					end)
					inHook = false

					if okCall then
						return res
					end
					return oldNamecall(self, ...)
				end
			end
			return oldNamecall(self, ...)
		end)
	end)
	hookInstalled = ok
	return hookInstalled
end

local function bindCharacterDeath(char)
	if diedConn then
		diedConn:Disconnect()
		diedConn = nil
	end
	if not char then return end
	respawnToken += 1
	local token = respawnToken
	task.spawn(function()
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 6)
		if token ~= respawnToken or not hum or not char.Parent then return end
		diedConn = hum.Died:Connect(function()
			inHook = false
			lockedUserId = nil
		end)
	end)
end

function Module.ResetLock()
	lockedUserId = nil
	if not tracerFolder or not tracerFolder.Parent then
		tracerFolder = workspace:FindFirstChild("K9_SilentTracers")
		if not tracerFolder then
			tracerFolder = Instance.new("Folder")
			tracerFolder.Name = "K9_SilentTracers"
			tracerFolder.Parent = workspace
		end
	end
	pcall(function() tracerFolder:ClearAllChildren() end)
end

-- Принудительный сброс рантайма после респавна без изменения TargetMode / WallCheck / Line
function Module.ForceRestartAfterRespawn(char)
	local savedMode = Module.TargetMode
	local savedWall = Module.WallCheck
	local savedLine = Module.ShowLine
	local savedFallback = Module.FallbackClosed
	local savedMinRay = Module.MinRayLen

	inHook = false
	Module.ResetLock()
	bindCharacterDeath(char)

	-- Восстанавливаем настройки на случай внешнего изменения
	Module.TargetMode = savedMode
	Module.WallCheck = savedWall
	Module.ShowLine = savedLine
	Module.FallbackClosed = savedFallback
	Module.MinRayLen = savedMinRay

	if Module.Enabled then
		task.defer(function()
			if Module.Enabled then
				ensureHook()
			end
		end)
	end
end

function Module.SetTargetMode(mode)
	Module.TargetMode = (mode == "Head") and "Head" or "Tors"
	lockedUserId = nil
end

function Module.SetWallCheck(on)
	Module.WallCheck = on and true or false
	lockedUserId = nil
end

function Module.SetShowLine(on)
	Module.ShowLine = on and true or false
end

function Module.SetEnabled(on)
	Module.Enabled = on and true or false
	inHook = false
	if Module.Enabled then
		return ensureHook()
	end
	Module.ResetLock()
	return true
end

if LocalPlayer.Character then
	bindCharacterDeath(LocalPlayer.Character)
end

table.insert(conns, LocalPlayer:GetAttributeChangedSignal("TeamId"):Connect(function()
	inHook = false
	lockedUserId = nil
end))
table.insert(conns, LocalPlayer.CharacterAdded:Connect(function(char)
	Module.ForceRestartAfterRespawn(char)
end))
table.insert(conns, LocalPlayer.CharacterRemoving:Connect(function()
	inHook = false
	lockedUserId = nil
end))
table.insert(conns, Players.PlayerRemoving:Connect(function(plr)
	if plr.UserId == lockedUserId then
		lockedUserId = nil
	end
end))

function Module.Destroy()
	respawnToken += 1
	Module.Enabled = false
	inHook = false
	Module.ResetLock()
	if diedConn then
		diedConn:Disconnect()
		diedConn = nil
	end
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
end

print("[SilentShoot] module loaded v" .. Module.Version)
return Module
