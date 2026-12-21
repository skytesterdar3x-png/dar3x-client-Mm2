-- Dar3x client | part2_chams.lua (Ultra-Light Highlight)
-- Enemy-only Chams: white outline + gray fill, TeamId safe

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local Module = {
	Version = "2.0.0-clean",
	Enabled = false,
	TeamAttribute = "TeamId",
	RefreshInterval = 0.6,
}

local conns = {}
local highlights = {}
local running = true
local cachedMyTeam = nil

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
	if cachedMyTeam == nil then
		return false
	end
	local theirKey = readTeamKey(plr)
	if theirKey == nil then
		return false
	end
	return cachedMyTeam ~= theirKey
end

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
	hl.FillColor = Color3.fromRGB(165, 165, 175) -- Gray fill
	hl.FillTransparency = 0.55
	hl.OutlineColor = Color3.fromRGB(255, 255, 255) -- White outline
	hl.OutlineTransparency = 0.05
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Adornee = char
	hl.Parent = char
	highlights[plr] = hl
end

local function syncPlayers()
	cachedMyTeam = readTeamKey(LocalPlayer)

	if not Module.Enabled then
		for plr, hl in pairs(highlights) do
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

local function hookPlayer(plr)
	table.insert(conns, plr:GetAttributeChangedSignal(Module.TeamAttribute):Connect(syncPlayers))
	table.insert(conns, plr:GetPropertyChangedSignal("Team"):Connect(syncPlayers))
	table.insert(conns, plr.CharacterAdded:Connect(function()
		task.wait(0.25)
		syncPlayers()
	end))
	table.insert(conns, plr.CharacterRemoving:Connect(function()
		clearHighlight(plr)
	end))
end

for _, plr in ipairs(Players:GetPlayers()) do
	hookPlayer(plr)
end
table.insert(conns, Players.PlayerAdded:Connect(hookPlayer))
table.insert(conns, Players.PlayerRemoving:Connect(clearHighlight))
table.insert(conns, LocalPlayer:GetAttributeChangedSignal(Module.TeamAttribute):Connect(syncPlayers))
table.insert(conns, LocalPlayer:GetPropertyChangedSignal("Team"):Connect(syncPlayers))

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

function Module.Destroy()
	running = false
	Module.Enabled = false
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	for plr in pairs(highlights) do
		clearHighlight(plr)
	end
end

print("[Chams] module loaded v" .. Module.Version)
return Module
