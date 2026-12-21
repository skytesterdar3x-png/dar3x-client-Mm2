-- Dar3x client | part2_chams.lua
-- Enemy-only Chams (ViewportFrame X-Ray + optional Highlight fallback, TeamId safe)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local Module = {
	Version = "1.0.0-chams",
	Enabled = false,
	Mode = "XRay", -- "XRay" | "Outline"
	WallCheck = false,
	TeamAttribute = "TeamId",
	RefreshInterval = 0.35,
}

local conns = {}
local clones = {} -- [plr] = { model = Model, parts = { [orig] = clone }, char = Model }
local highlights = {} -- [plr] = Highlight
local running = true

local gui, viewport, vpCamera

local function ensureViewport()
	if gui and gui.Parent then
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
	viewport.Ambient = Color3.fromRGB(220, 220, 220)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(-1, -1, -1)
	viewport.Visible = false
	viewport.Parent = gui

	vpCamera = Instance.new("Camera")
	vpCamera.Parent = viewport
	viewport.CurrentCamera = vpCamera
end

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

local function isEnemy(plr)
	if not plr or plr == LocalPlayer or not plr.Parent then
		return false
	end
	local myKey = readTeamKey(LocalPlayer)
	local theirKey = readTeamKey(plr)
	if myKey == nil or theirKey == nil then
		return false
	end
	return myKey ~= theirKey
end

local function isVisible(part, char)
	local cam = workspace.CurrentCamera
	if not cam or not part then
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

local function clearPlayerClone(plr)
	local entry = clones[plr]
	if entry then
		if entry.model then
			pcall(function() entry.model:Destroy() end)
		end
		clones[plr] = nil
	end
end

local function clearPlayerHighlight(plr)
	local hl = highlights[plr]
	if hl then
		pcall(function() hl:Destroy() end)
		highlights[plr] = nil
	end
end

local function clearPlayerVisuals(plr)
	clearPlayerClone(plr)
	clearPlayerHighlight(plr)
end

local function buildPlayerClone(plr, char)
	clearPlayerClone(plr)
	if not viewport or not char then
		return
	end

	local model = Instance.new("Model")
	model.Name = plr.Name .. "_Chams"
	local partMap = {}

	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
			local ok, pClone = pcall(function()
				return desc:Clone()
			end)
			if ok and pClone then
				for _, child in ipairs(pClone:GetChildren()) do
					if child:IsA("JointInstance") or child:IsA("BaseScript") or child:IsA("Attachment") or child:IsA("Sound") or child:IsA("BillboardGui") then
						child:Destroy()
					end
				end
				pClone.Anchored = true
				pClone.CanCollide = false
				pClone.CastShadow = false
				pClone.Parent = model
				partMap[desc] = pClone
			end
		elseif desc:IsA("Shirt") or desc:IsA("Pants") or desc:IsA("ShirtGraphic") or desc:IsA("BodyColors") then
			local ok, c = pcall(function()
				return desc:Clone()
			end)
			if ok and c then
				c.Parent = model
			end
		end
	end

	model.Parent = viewport
	clones[plr] = { model = model, parts = partMap, char = char }
end

local function buildPlayerHighlight(plr, char)
	clearPlayerHighlight(plr)
	local hl = Instance.new("Highlight")
	hl.Name = "Dar3x_EnemyChams"
	hl.FillColor = Color3.fromRGB(255, 255, 255)
	hl.FillTransparency = 0.85
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.OutlineTransparency = 0.15
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Adornee = char
	hl.Parent = char
	highlights[plr] = hl
end

local function syncPlayers()
	if not Module.Enabled then
		for plr in pairs(clones) do clearPlayerClone(plr) end
		for plr in pairs(highlights) do clearPlayerHighlight(plr) end
		if viewport then viewport.Visible = false end
		return
	end

	ensureViewport()
	if viewport then
		viewport.Visible = (Module.Mode == "XRay")
	end

	local active = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		active[plr] = true
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local validEnemy = isEnemy(plr) and char and char.Parent and hum and hum.Health > 0

		if not validEnemy then
			clearPlayerVisuals(plr)
		elseif Module.Mode == "XRay" then
			clearPlayerHighlight(plr)
			local cur = clones[plr]
			if not cur or cur.char ~= char then
				buildPlayerClone(plr, char)
			end
		else
			clearPlayerClone(plr)
			local hl = highlights[plr]
			if not hl or hl.Adornee ~= char then
				buildPlayerHighlight(plr, char)
			end
		end
	end

	for plr in pairs(clones) do
		if not active[plr] then clearPlayerClone(plr) end
	end
	for plr in pairs(highlights) do
		if not active[plr] then clearPlayerHighlight(plr) end
	end
end

local function hookPlayer(plr)
	table.insert(conns, plr:GetAttributeChangedSignal(Module.TeamAttribute):Connect(syncPlayers))
	table.insert(conns, plr:GetPropertyChangedSignal("Team"):Connect(syncPlayers))
	table.insert(conns, plr.CharacterAdded:Connect(function()
		task.wait(0.25)
		syncPlayers()
	end))
	table.insert(conns, plr.CharacterRemoving:Connect(function()
		clearPlayerVisuals(plr)
	end))
end

for _, plr in ipairs(Players:GetPlayers()) do
	hookPlayer(plr)
end
table.insert(conns, Players.PlayerAdded:Connect(hookPlayer))
table.insert(conns, Players.PlayerRemoving:Connect(clearPlayerVisuals))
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

	vpCamera.CFrame = cam.CFrame
	vpCamera.FieldOfView = cam.FieldOfView

	for plr, entry in pairs(clones) do
		local char = entry.char
		local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
		if not isEnemy(plr) or not char or not char.Parent then
			clearPlayerClone(plr)
		else
			local show = (not Module.WallCheck) or isVisible(root, char)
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
	Module.Mode = (mode == "Outline") and "Outline" or "XRay"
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
	for plr in pairs(clones) do clearPlayerClone(plr) end
	for plr in pairs(highlights) do clearPlayerHighlight(plr) end
	if gui then
		pcall(function() gui:Destroy() end)
		gui = nil
	end
end

print("[Chams] module loaded v" .. Module.Version)
return Module
