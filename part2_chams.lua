-- Dar3x client | part2_chams.lua (FPS-safe)
-- Enemy-only Chams: lightweight Highlight (default) + throttled XRay clone

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local Module = {
	Version = "1.1.0-fps",
	Enabled = false,
	Mode = "Outline", -- "Outline" (best FPS) | "XRay" (lightweight clone)
	WallCheck = false,
	TeamAttribute = "TeamId",
	MaxXRayPlayers = 6,
	XRayUpdateInterval = 1 / 30, -- ~30 Hz sync instead of uncapped RenderStepped
	VisCheckInterval = 0.15,
	RefreshInterval = 0.75,
}

local conns = {}
local clones = {} -- [plr] = { model = Model, parts = { [orig] = clone }, char = Model, lastVis = true, nextVis = 0 }
local highlights = {} -- [plr] = Highlight
local running = true

local cachedMyTeam = nil
local lastXRayStep = 0
local gui, viewport, vpCamera

local CORE_PARTS = {
	Head = true,
	Torso = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	RightUpperArm = true,
	LeftLowerArm = true,
	RightLowerArm = true,
	LeftUpperLeg = true,
	RightUpperLeg = true,
	LeftLowerLeg = true,
	RightLowerLeg = true,
	["Left Arm"] = true,
	["Right Arm"] = true,
	["Left Leg"] = true,
	["Right Leg"] = true,
}

local function readTeamKey(plr)
	if not plr or not plr.Parent then
		return nil
	end
	local okAttr, attr = pcall(function()
		return plr:GetAttribute(Module.TeamAttribute)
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

local function refreshMyTeam()
	cachedMyTeam = readTeamKey(LocalPlayer)
end

local function isEnemy(plr)
	if not plr or plr == LocalPlayer or not plr.Parent then
		return false
	end
	if cachedMyTeam == nil then
		return false
	end
	local theirKey = readTeamKey(plr)
	if theirKey == nil then
		return false
	end
	return cachedMyTeam ~= theirKey
end

local function ensureViewport()
	if gui and gui.Parent and viewport and vpCamera then
		return
	end
	local old = PlayerGui:FindFirstChild("Dar3x_ChamsGui")
	if old then
		pcall(function() old:Destroy() end)
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "Dar3x_ChamsGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 120
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = PlayerGui

	viewport = Instance.new("ViewportFrame")
	viewport.Name = "ChamsViewport"
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.Ambient = Color3.fromRGB(225, 225, 225)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(-1, -1, -1)
	viewport.Visible = false
	viewport.Parent = gui

	vpCamera = Instance.new("Camera")
	vpCamera.Parent = viewport
	viewport.CurrentCamera = vpCamera
end

local function clearClone(plr)
	local entry = clones[plr]
	if entry then
		if entry.model then
			pcall(function() entry.model:Destroy() end)
		end
		clones[plr] = nil
	end
end

local function clearHighlight(plr)
	local hl = highlights[plr]
	if hl then
		pcall(function() hl:Destroy() end)
		highlights[plr] = nil
	end
end

local function clearVisuals(plr)
	clearClone(plr)
	clearHighlight(plr)
end

local function isVisible(part, char)
	local cam = workspace.CurrentCamera
	if not cam or not part then
		return false
	end
	local _, onScreen = cam:WorldToViewportPoint(part.Position)
	if not onScreen then
		return false
	end
	local origin = cam.CFrame.Position
	local delta = part.Position - origin
	if delta.Magnitude < 0.05 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { char }
	if LocalPlayer.Character then
		table.insert(ignore, LocalPlayer.Character)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true

	local ok, hit = pcall(function()
		return workspace:Raycast(origin, delta, params)
	end)
	if not ok then
		return true
	end
	return hit == nil or (hit.Instance and hit.Instance:IsDescendantOf(char))
end

local function buildLightClone(plr, char)
	clearClone(plr)
	if not viewport or not char then
		return
	end

	local model = Instance.new("Model")
	model.Name = plr.Name .. "_Chams"
	local partMap = {}

	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("BasePart") and CORE_PARTS[child.Name] then
			local p = Instance.new("Part")
			p.Name = child.Name
			p.Size = child.Size
			p.Color = child.Color
			p.Material = Enum.Material.SmoothPlastic
			p.Transparency = 0.25
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.CFrame = child.CFrame
			p.Parent = model
			partMap[child] = p
		elseif child:IsA("BodyColors") then
			pcall(function()
				child:Clone().Parent = model
			end)
		end
	end

	model.Parent = viewport
	clones[plr] = { model = model, parts = partMap, char = char, lastVis = true, nextVis = 0 }
end

local function buildHighlight(plr, char)
	local hl = highlights[plr]
	if hl and hl.Parent and hl.Adornee == char then
		hl.Enabled = true
		return
	end
	clearHighlight(plr)

	hl = Instance.new("Highlight")
	hl.Name = "Dar3x_EnemyChams"
	hl.FillColor = Color3.fromRGB(255, 255, 255)
	hl.FillTransparency = 1 -- no heavy fill, cleaner silhouette
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.OutlineTransparency = 0.1
	hl.DepthMode = Module.WallCheck and Enum.HighlightDepthMode.Occluded or Enum.HighlightDepthMode.AlwaysOnTop
	hl.Adornee = char
	hl.Parent = char
	highlights[plr] = hl
end

local function syncPlayers()
	refreshMyTeam()

	if not Module.Enabled then
		for plr in pairs(clones) do clearClone(plr) end
		for plr, hl in pairs(highlights) do
			if hl then hl.Enabled = false end
		end
		if viewport then viewport.Visible = false end
		return
	end

	local enemies = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if isEnemy(plr) then
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if char and char.Parent and hum and hum.Health > 0 then
				table.insert(enemies, { plr = plr, char = char })
			end
		end
	end

	local enemySet = {}
	for _, item in ipairs(enemies) do
		enemySet[item.plr] = item.char
	end

	for plr in pairs(clones) do
		if not enemySet[plr] then clearClone(plr) end
	end
	for plr, hl in pairs(highlights) do
		if not enemySet[plr] then
			clearHighlight(plr)
		end
	end

	if Module.Mode == "Outline" then
		for plr in pairs(clones) do clearClone(plr) end
		if viewport then viewport.Visible = false end

		for _, item in ipairs(enemies) do
			buildHighlight(item.plr, item.char)
		end
		return
	end

	-- XRay mode: cap cloned enemies so 4+ players do not choke mobile GPU
	for _, hl in pairs(highlights) do clearHighlight(hl and hl.Parent and Players:GetPlayerFromCharacter(hl.Parent) or nil) end
	for _, hl in pairs(highlights) do
		pcall(function() hl:Destroy() end)
	end
	table.clear(highlights)

	ensureViewport()
	if viewport then viewport.Visible = true end

	local cam = workspace.CurrentCamera
	local origin = cam and cam.CFrame.Position or Vector3.zero
	table.sort(enemies, function(a, b)
		local ra = a.char:FindFirstChild("HumanoidRootPart") or a.char:FindFirstChild("Head")
		local rb = b.char:FindFirstChild("HumanoidRootPart") or b.char:FindFirstChild("Head")
		local da = ra and (ra.Position - origin).Magnitude or math.huge
		local db = rb and (rb.Position - origin).Magnitude or math.huge
		return da < db
	end)

	local allowed = {}
	for i = 1, math.min(#enemies, Module.MaxXRayPlayers) do
		local item = enemies[i]
		allowed[item.plr] = true
		local cur = clones[item.plr]
		if not cur or cur.char ~= item.char then
			buildLightClone(item.plr, item.char)
		end
	end

	for plr in pairs(clones) do
		if not allowed[plr] then clearClone(plr) end
	end
end

local function hookPlayer(plr)
	table.insert(conns, plr:GetAttributeChangedSignal(Module.TeamAttribute):Connect(syncPlayers))
	table.insert(conns, plr:GetPropertyChangedSignal("Team"):Connect(syncPlayers))
	table.insert(conns, plr.CharacterAdded:Connect(function()
		task.wait(0.3)
		syncPlayers()
	end))
	table.insert(conns, plr.CharacterRemoving:Connect(function()
		clearVisuals(plr)
	end))
end

for _, plr in ipairs(Players:GetPlayers()) do
	hookPlayer(plr)
end
table.insert(conns, Players.PlayerAdded:Connect(hookPlayer))
table.insert(conns, Players.PlayerRemoving:Connect(clearVisuals))
table.insert(conns, LocalPlayer:GetAttributeChangedSignal(Module.TeamAttribute):Connect(syncPlayers))
table.insert(conns, LocalPlayer:GetPropertyChangedSignal("Team"):Connect(syncPlayers))

table.insert(conns, RunService.RenderStepped:Connect(function()
	if not Module.Enabled or Module.Mode ~= "XRay" then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam or not viewport or not vpCamera then
		return
	end

	local now = os.clock()
	if now - lastXRayStep < Module.XRayUpdateInterval then
		return
	end
	lastXRayStep = now

	vpCamera.CFrame = cam.CFrame
	vpCamera.FieldOfView = cam.FieldOfView

	for plr, entry in pairs(clones) do
		local char = entry.char
		if not char or not char.Parent or not isEnemy(plr) then
			clearClone(plr)
		else
			local anchor = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
			if Module.WallCheck and anchor and now >= entry.nextVis then
				entry.nextVis = now + Module.VisCheckInterval
				entry.lastVis = isVisible(anchor, char)
			end
			local show = (not Module.WallCheck) or entry.lastVis
			if entry.model then
				entry.model.Parent = show and viewport or nil
			end
			if show then
				for orig, pClone in pairs(entry.parts) do
					if orig and orig.Parent and pClone and pClone.Parent then
						pClone.CFrame = orig.CFrame
					end
				end
			end
		end
	end
end))

task.spawn(function()
	while running do
		task.wait(Module.RefreshInterval)
		if not running then break end
		pcall(syncPlayers)
	end
end)

function Module.SetEnabled(on)
	Module.Enabled = on and true or false
	syncPlayers()
	return true
end

function Module.SetMode(mode)
	Module.Mode = (mode == "XRay") and "XRay" or "Outline"
	syncPlayers()
end

function Module.SetWallCheck(on)
	Module.WallCheck = on and true or false
	syncPlayers()
end

function Module.Destroy()
	running = false
	Module.Enabled = false
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	for plr in pairs(clones) do clearClone(plr) end
	for plr in pairs(highlights) do clearHighlight(plr) end
	if gui then
		pcall(function() gui:Destroy() end)
		gui = nil
	end
end

print("[Chams] module loaded v" .. Module.Version)
return Module
