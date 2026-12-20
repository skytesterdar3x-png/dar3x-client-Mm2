-- Dar3x client | part2_silentShoot.lua (v2.1.1-teamignore)
-- Оценка врагов по близости и видимости без залипания, строгий игнор своей команды, защита FPS

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer

local Module = {
	Version = "2.1.1-ss",
	Enabled = false,
	TargetMode = "Tors", -- "Tors" | "Head"
	WallCheck = true,
	FallbackClosed = true,
	ShowLine = true,
	MinRayLen = 8,
	CloseRange = 22,
	CacheTTL = 0.035,
}

local hookInstalled = false
local inHook = false
local oldNamecall
local conns = {}
local diedConn = nil
local respawnToken = 0

local cachedBestPart = nil
local cachedAt = 0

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

-- Строгий анти-тим: союзники полностью игнорируются, как будто их нет
local function isEnemyStrict(plr)
	if not plr or plr == LocalPlayer then
		return false
	end

	local myAttr = LocalPlayer:GetAttribute("TeamId")
	local theirAttr = plr:GetAttribute("TeamId")
	if myAttr ~= nil and tostring(myAttr) ~= "" and theirAttr ~= nil and tostring(theirAttr) ~= "" then
		return tostring(myAttr) ~= tostring(theirAttr)
	end

	if LocalPlayer.Team ~= nil and plr.Team ~= nil then
		return LocalPlayer.Team ~= plr.Team
	end

	local myKey = getTeamKey(LocalPlayer)
	local theirKey = getTeamKey(plr)
	if myKey == nil or theirKey == nil then
		return false
	end
	return myKey ~= theirKey
end

local function collectTeammateCharacters()
	local ignored = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == LocalPlayer or not isEnemyStrict(plr) then
			if plr.Character then
				table.insert(ignored, plr.Character)
			end
		end
	end
	return ignored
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

local function checkLineOfSight(origin, char, part, params, teammateChars)
	local delta = part.Position - origin
	local dist = delta.Magnitude
	if dist < 3.0 then
		return true, 0
	end

	local ignore = { char, tracerFolder }
	for _, tChar in ipairs(teammateChars) do
		table.insert(ignore, tChar)
	end
	params.FilterDescendantsInstances = ignore

	local ok, hit = pcall(function()
		return workspace:Raycast(origin, delta, params)
	end)
	if not ok then
		return true, dist * 0.5
	end
	if hit == nil then
		return true, 0
	end
	if hit.Instance and hit.Instance:IsDescendantOf(char) then
		return true, 0
	end
	return false, (hit.Position - origin).Magnitude
end

local function evaluateAllEnemies(origin)
	local _, _, myRoot = isAliveInWorld(LocalPlayer)
	local refPos = myRoot and myRoot.Position or origin
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or origin
	local camLook = cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)

	local teammateChars = collectTeammateCharacters()

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true

	local bestScore = -math.huge
	local bestPart = nil

	for _, plr in ipairs(Players:GetPlayers()) do
		if isEnemyStrict(plr) then
			local char, hum, root = isAliveInWorld(plr)
			if char and root then
				local part = pickPart(char)
				if part and isFiniteVec3(part.Position) then
					local toTarget = part.Position - refPos
					local dist = toTarget.Magnitude
					local dirNorm = (dist > 0.001) and (toTarget / dist) or camLook

					local theirLook = root.CFrame.LookVector
					local toMe = (refPos - root.Position)
					local theirFacing = (toMe.Magnitude > 0.001) and math.max(0, theirLook:Dot(toMe.Unit)) or 0
					local myFacing = math.max(0, camLook:Dot(dirNorm))

					local visible = true
					local wallPenalty = 0
					if Module.WallCheck then
						local okVis, hitDist = checkLineOfSight(camPos, char, part, rayParams, teammateChars)
						visible = okVis
						if not okVis then
							wallPenalty = 140 + math.max(0, dist - hitDist)
						end
					end

					local closeBonus = (dist <= Module.CloseRange) and (180 - dist * 4) or 0
					local sightBonus = visible and 220 or 0
					local mutualBonus = (myFacing * 45) + (theirFacing * 35)
					local hpFactor = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0.1, 1)

					local score = sightBonus + closeBonus + mutualBonus - (dist * 1.35) - wallPenalty + (hpFactor * 10)

					if visible or Module.FallbackClosed or dist < 5 then
						if score > bestScore then
							bestScore = score
							bestPart = part
						end
					end
				end
			end
		end
	end

	return bestPart
end

local function findTarget(origin)
	local now = os.clock()
	if cachedBestPart and cachedBestPart.Parent and (now - cachedAt) <= Module.CacheTTL then
		local owner = Players:GetPlayerFromCharacter(cachedBestPart:FindFirstAncestorOfClass("Model"))
		if owner and isEnemyStrict(owner) then
			return cachedBestPart
		end
		cachedBestPart = nil
	end
	local part = evaluateAllEnemies(origin)
	cachedBestPart = part
	cachedAt = now
	return part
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
						local part = findTarget(origin)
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
			cachedBestPart = nil
			cachedAt = 0
		end)
	end)
end

function Module.ResetLock()
	cachedBestPart = nil
	cachedAt = 0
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

function Module.ForceRestartAfterRespawn(char)
	local savedMode = Module.TargetMode
	local savedWall = Module.WallCheck
	local savedLine = Module.ShowLine
	local savedFallback = Module.FallbackClosed
	local savedMinRay = Module.MinRayLen

	inHook = false
	Module.ResetLock()
	bindCharacterDeath(char)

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
	cachedBestPart = nil
	cachedAt = 0
end

function Module.SetWallCheck(on)
	Module.WallCheck = on and true or false
	cachedBestPart = nil
	cachedAt = 0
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
	Module.ResetLock()
end))
table.insert(conns, LocalPlayer.CharacterAdded:Connect(function(char)
	Module.ForceRestartAfterRespawn(char)
end))
table.insert(conns, LocalPlayer.CharacterRemoving:Connect(function()
	inHook = false
	cachedBestPart = nil
	cachedAt = 0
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
