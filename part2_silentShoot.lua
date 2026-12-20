-- Dar3x client | part2_silentShoot.lua (v2.1.2-safe)
-- Минимальный стабильный DirOnly Raycast-хук: без кэша-ловушек, без зависания inHook, round-safe

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer

local Module = {
	Version = "2.1.2-safe",
	Enabled = false,
	TargetMode = "Tors", -- "Tors" | "Head"
	WallCheck = false, -- в trap-картах лучше тестировать с false, потом включать
	FallbackClosed = true,
	ShowLine = true,
	MinRayLen = 1,
	MaxRayLen = 1200,
}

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

local function isVec3Ok(v)
	return typeof(v) == "Vector3"
		and v.X == v.X and math.abs(v.X) ~= math.huge
		and v.Y == v.Y and math.abs(v.Y) ~= math.huge
		and v.Z == v.Z and math.abs(v.Z) ~= math.huge
end

local function getTeamValue(plr)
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

local function isEnemy(plr)
	if not plr or plr == LocalPlayer then
		return false
	end
	local myTeam = getTeamValue(LocalPlayer)
	local theirTeam = getTeamValue(plr)
	if myTeam ~= nil and theirTeam ~= nil then
		return myTeam ~= theirTeam
	end
	-- Если команды ещё не прогрузились в режиме, не блокируем весь поиск
	return true
end

local function getAliveRootAndPart(plr)
	local char = plr and plr.Character
	if not char or not char.Parent then return nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil, nil
	end

	local part = nil
	if Module.TargetMode == "Head" then
		local h = char:FindFirstChild("Head")
		if h and h:IsA("BasePart") then part = h end
	end
	if not part then
		for _, name in ipairs({ "HumanoidRootPart", "UpperTorso", "Torso", "LowerTorso" }) do
			local p = char:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				part = p
				break
			end
		end
	end
	return root, part
end

local function isClearShot(origin, targetChar, targetPart)
	local delta = targetPart.Position - origin
	if delta.Magnitude < 3 then return true end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { targetChar, tracerFolder }
	if LocalPlayer.Character then
		table.insert(ignore, LocalPlayer.Character)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and not isEnemy(plr) and plr.Character then
			table.insert(ignore, plr.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true

	local ok, hit = pcall(function()
		return workspace:Raycast(origin, delta, params)
	end)
	if not ok or hit == nil then return true end
	return hit.Instance and hit.Instance:IsDescendantOf(targetChar) or false
end

local function pickBestEnemyPart(origin)
	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local refPos = (myRoot and myRoot:IsA("BasePart")) and myRoot.Position or origin

	local bestOpenPart, bestOpenDist = nil, math.huge
	local bestAnyPart, bestAnyDist = nil, math.huge

	for _, plr in ipairs(Players:GetPlayers()) do
		if isEnemy(plr) then
			local root, part = getAliveRootAndPart(plr)
			if root and part and isVec3Ok(part.Position) then
				local d = (root.Position - refPos).Magnitude
				if d < bestAnyDist then
					bestAnyDist = d
					bestAnyPart = part
				end
				if not Module.WallCheck or isClearShot(origin, plr.Character, part) then
					if d < bestOpenDist then
						bestOpenDist = d
						bestOpenPart = part
					end
				end
			end
		end
	end

	if bestOpenPart then return bestOpenPart end
	if Module.FallbackClosed then return bestAnyPart end
	return nil
end

local function spawnTracer(fromPos, toPos)
	if not Module.ShowLine then return end
	if not isVec3Ok(fromPos) or not isVec3Ok(toPos) then return end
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
				if isVec3Ok(origin) and isVec3Ok(dir) then
					local mag = dir.Magnitude
					if mag >= Module.MinRayLen and mag <= Module.MaxRayLen then
						inHook = true
						local okCall, res = pcall(function()
							local part = pickBestEnemyPart(origin)
							if not part then
								return oldNamecall(self, origin, dir, params)
							end
							local delta = part.Position - origin
							local unit = delta.Magnitude > 0.001 and delta.Unit or Vector3.new(0, 0, -1)
							local len = math.max(mag, delta.Magnitude + 8, 120)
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
		end)
	end)
end

function Module.ResetLock()
	inHook = false
	pcall(function() tracerFolder:ClearAllChildren() end)
end

function Module.ForceRestartAfterRespawn(char)
	local m, w, l, f, mn, mx =
		Module.TargetMode, Module.WallCheck, Module.ShowLine,
		Module.FallbackClosed, Module.MinRayLen, Module.MaxRayLen
	inHook = false
	Module.ResetLock()
	bindDied(char)
	Module.TargetMode, Module.WallCheck, Module.ShowLine,
		Module.FallbackClosed, Module.MinRayLen, Module.MaxRayLen = m, w, l, f, mn, mx
	if Module.Enabled then
		ensureHook()
	end
end

function Module.SetTargetMode(mode)
	Module.TargetMode = (mode == "Head") and "Head" or "Tors"
end

function Module.SetWallCheck(on)
	Module.WallCheck = on and true or false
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
	bindDied(LocalPlayer.Character)
end

table.insert(conns, LocalPlayer.CharacterAdded:Connect(function(char)
	Module.ForceRestartAfterRespawn(char)
end))
table.insert(conns, LocalPlayer.CharacterRemoving:Connect(function()
	inHook = false
end))

function Module.Destroy()
	respawnToken += 1
	Module.Enabled = false
	inHook = false
	Module.ResetLock()
	if diedConn then diedConn:Disconnect() diedConn = nil end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
end

print("[SilentShoot] module loaded v" .. Module.Version)
return Module
