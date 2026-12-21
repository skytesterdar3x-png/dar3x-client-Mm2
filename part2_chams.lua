-- Dar3x client | part2_chams.lua
-- Enemy-only Chams (white outline + gray fill) + geometric iOS glass ^ Arrows (TeamId safe)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local Module = {
	Version = "2.1.0-chams-arrows",
	-- Chams
	Enabled = false,
	TeamAttribute = "TeamId",
	RefreshInterval = 0.6,
	-- Arrows
	ArrowsEnabled = false,
	ArrowsRadius = 120,
	ArrowSize = 26,
	ArrowsShowDist = true,
	ArrowsMaxUpdateInterval = 0, -- 0 = every RenderStepped frame
}

local conns = {}
local highlights = {}
local arrowPool = {}
local running = true
local cachedMyTeam = nil
local lastArrowStep = 0

local arrowGui, arrowRing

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

----------------------------------------------------------------
-- CHAMS (Ultra-Light Highlight)
----------------------------------------------------------------
local function clearHighlight(plr)
	local hl = highlights[plr]
	if hl then
		pcall(function() hl:Destroy() end)
		highlights[plr] = nil
	end
end

local function applyHighlight(plr, char)
	local hl = highlights[plr]
	if hl and hl.Parent and hl.Adornee == char then
		hl.Enabled = true
		return
	end
	clearHighlight(plr)

	hl = Instance.new("Highlight")
	hl.Name = "Dar3x_EnemyChams"
	hl.FillColor = Color3.fromRGB(165, 165, 175)
	hl.FillTransparency = 0.55
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.OutlineTransparency = 0.05
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Adornee = char
	hl.Parent = char
	highlights[plr] = hl
end

local function syncChams()
	refreshMyTeam()

	if not Module.Enabled then
		for _, hl in pairs(highlights) do
			if hl then hl.Enabled = false end
		end
		return
	end

	local active = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if isEnemy(plr) then
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if char and char.Parent and hum and hum.Health > 0 then
				active[plr] = true
				applyHighlight(plr, char)
			end
		end
	end

	for plr in pairs(highlights) do
		if not active[plr] then
			clearHighlight(plr)
		end
	end
end

----------------------------------------------------------------
-- ARROWS (Invisible center ring, geometric ^ chevron, glass iOS)
----------------------------------------------------------------
local function ensureArrowGui()
	if arrowGui and arrowGui.Parent and arrowRing and arrowRing.Parent then
		return
	end
	local old = PlayerGui:FindFirstChild("Dar3x_ArrowsGui")
	if old then
		pcall(function() old:Destroy() end)
	end

	arrowGui = Instance.new("ScreenGui")
	arrowGui.Name = "Dar3x_ArrowsGui"
	arrowGui.ResetOnSpawn = false
	arrowGui.IgnoreGuiInset = true
	arrowGui.DisplayOrder = 150
	arrowGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	arrowGui.Parent = PlayerGui

	arrowRing = Instance.new("Frame")
	arrowRing.Name = "InvisibleArrowRing"
	arrowRing.AnchorPoint = Vector2.new(0.5, 0.5)
	arrowRing.Position = UDim2.fromScale(0.5, 0.5)
	arrowRing.Size = UDim2.fromScale(1, 1)
	arrowRing.BackgroundTransparency = 1
	arrowRing.Visible = Module.ArrowsEnabled
	arrowRing.Parent = arrowGui
end

local function makeChevronLeg(parent, pos, rot, thickness, length)
	local leg = Instance.new("Frame")
	leg.AnchorPoint = Vector2.new(0.5, 0.5)
	leg.Position = pos
	leg.Size = UDim2.new(length, 0, thickness, 0)
	leg.Rotation = rot
	leg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	leg.BackgroundTransparency = 0.06
	leg.BorderSizePixel = 0
	leg.ZIndex = 3
	leg.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = leg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 0.8
	stroke.Transparency = 0.55
	stroke.Parent = leg

	return leg
end

local function createArrow(plr)
	ensureArrowGui()

	local holder = Instance.new("Frame")
	holder.Name = "Arrow_" .. plr.Name
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(Module.ArrowSize, Module.ArrowSize)
	holder.BackgroundTransparency = 1
	holder.Parent = arrowRing

	local pivot = Instance.new("Frame")
	pivot.AnchorPoint = Vector2.new(0.5, 0.5)
	pivot.Position = UDim2.fromScale(0.5, 0.5)
	pivot.Size = UDim2.fromScale(1, 1)
	pivot.BackgroundTransparency = 1
	pivot.Parent = holder

	-- Subtle frosted glass halo behind the ^ apex (no full circle)
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.new(0.5, 0, 0.48, 0)
	glow.Size = UDim2.new(0.72, 0, 0.72, 0)
	glow.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	glow.BackgroundTransparency = 0.86
	glow.BorderSizePixel = 0
	glow.ZIndex = 1
	glow.Parent = pivot
	Instance.new("UICorner", glow).CornerRadius = UDim.new(1, 0)

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	grad.Parent = glow

	-- Crisp geometric ^ chevron (sharp vertex at top-center, thin legs)
	makeChevronLeg(pivot, UDim2.new(0.32, 0, 0.52, 0), -58, 0.11, 0.66)
	makeChevronLeg(pivot, UDim2.new(0.68, 0, 0.52, 0), 58, 0.11, 0.66)

	local distLbl = Instance.new("TextLabel")
	distLbl.AnchorPoint = Vector2.new(0.5, 0)
	distLbl.Position = UDim2.new(0.5, 0, 1, 1)
	distLbl.Size = UDim2.fromOffset(64, 13)
	distLbl.BackgroundTransparency = 1
	distLbl.Text = ""
	distLbl.Font = Enum.Font.GothamMedium
	distLbl.TextSize = 10
	distLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	distLbl.TextTransparency = 0.12
	distLbl.TextStrokeTransparency = 0.65
	distLbl.Parent = holder

	return { holder = holder, pivot = pivot, dist = distLbl }
end

local function clearArrow(plr)
	local item = arrowPool[plr]
	if item then
		pcall(function() item.holder:Destroy() end)
		arrowPool[plr] = nil
	end
end

local function clearPlayerAll(plr)
	clearHighlight(plr)
	clearArrow(plr)
end

local function hookPlayer(plr)
	table.insert(conns, plr:GetAttributeChangedSignal(Module.TeamAttribute):Connect(syncChams))
	table.insert(conns, plr:GetPropertyChangedSignal("Team"):Connect(syncChams))
	table.insert(conns, plr.CharacterAdded:Connect(function()
		task.wait(0.25)
		syncChams()
	end))
	table.insert(conns, plr.CharacterRemoving:Connect(function()
		clearHighlight(plr)
	end))
end

for _, plr in ipairs(Players:GetPlayers()) do
	hookPlayer(plr)
end
table.insert(conns, Players.PlayerAdded:Connect(hookPlayer))
table.insert(conns, Players.PlayerRemoving:Connect(clearPlayerAll))
table.insert(conns, LocalPlayer:GetAttributeChangedSignal(Module.TeamAttribute):Connect(syncChams))
table.insert(conns, LocalPlayer:GetPropertyChangedSignal("Team"):Connect(syncChams))

table.insert(conns, RunService.RenderStepped:Connect(function()
	if not Module.ArrowsEnabled then
		if arrowRing and arrowRing.Visible then
			arrowRing.Visible = false
		end
		return
	end

	if Module.ArrowsMaxUpdateInterval > 0 then
		local now = os.clock()
		if now - lastArrowStep < Module.ArrowsMaxUpdateInterval then
			return
		end
		lastArrowStep = now
	end

	local cam = workspace.CurrentCamera
	if not cam then return end

	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if not myRoot then
		if arrowRing then arrowRing.Visible = false end
		return
	end

	ensureArrowGui()
	arrowRing.Visible = true

	local vp = cam.ViewportSize
	local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
	local radius = tonumber(Module.ArrowsRadius) or 120
	local size = tonumber(Module.ArrowSize) or 26
	local active = {}

	for _, plr in ipairs(Players:GetPlayers()) do
		if isEnemy(plr) then
			local char = plr.Character
			local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health > 0 then
				active[plr] = true
				local item = arrowPool[plr]
				if not item then
					item = createArrow(plr)
					arrowPool[plr] = item
				end

				local rel = cam.CFrame:PointToObjectSpace(root.Position)
				local angle = math.atan2(rel.X, -rel.Z)
				local deg = math.deg(angle)

				local ox = math.sin(angle) * radius
				local oy = -math.cos(angle) * radius

				item.holder.Size = UDim2.fromOffset(size, size)
				item.holder.Position = UDim2.fromOffset(center.X + ox, center.Y + oy)
				item.holder.Visible = true
				item.pivot.Rotation = deg

				if Module.ArrowsShowDist then
					local dist = math.floor((root.Position - myRoot.Position).Magnitude)
					item.dist.Visible = true
					item.dist.Text = dist .. "m"
				else
					item.dist.Visible = false
				end
			end
		end
	end

	for plr, item in pairs(arrowPool) do
		if not active[plr] then
			item.holder.Visible = false
		end
	end
end))

task.spawn(function()
	while running do
		task.wait(Module.RefreshInterval)
		if not running then break end
		pcall(syncChams)
	end
end)

-- Public API
function Module.SetEnabled(on)
	Module.Enabled = on and true or false
	syncChams()
	return true
end

function Module.SetArrowsEnabled(on)
	Module.ArrowsEnabled = on and true or false
	if arrowRing then
		arrowRing.Visible = Module.ArrowsEnabled
	end
	return true
end

function Module.SetArrowsRadius(val)
	Module.ArrowsRadius = math.clamp(math.floor((tonumber(val) or 120) + 0.5), 50, 260)
end

function Module.SetArrowSize(val)
	Module.ArrowSize = math.clamp(math.floor((tonumber(val) or 26) + 0.5), 16, 48)
end

function Module.SetArrowsShowDist(on)
	Module.ArrowsShowDist = on and true or false
end

function Module.Destroy()
	running = false
	Module.Enabled = false
	Module.ArrowsEnabled = false
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	for plr in pairs(highlights) do clearHighlight(plr) end
	for plr in pairs(arrowPool) do clearArrow(plr) end
	if arrowGui then
		pcall(function() arrowGui:Destroy() end)
		arrowGui = nil
		arrowRing = nil
	end
end

print("[Chams+Arrows] module loaded v" .. Module.Version)
return Module
