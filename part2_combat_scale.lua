-- Dar3x Client | part2_combat_scale.lua
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Dar3x = _G.Dar3xClient
if not Dar3x then
	warn("[Dar3x] part2_combat_scale требует part1_core")
	return
end

local LocalPlayer = Players.LocalPlayer

local State = {
	HeadEnabled = false,
	HeadScale = 3.0, -- 1 .. 30
	HeadNoclip = true,

	TorsoEnabled = false,
	TorsoScale = 5.0, -- 1 .. 30
	TorsoNoclip = true,

	HitboxEnabled = false,
	HitboxScale = 4.0, -- 1 .. 30
	HitboxShowOutline = false,
}

local baselines: {
	[Model]: {
		sizes: { [BasePart]: Vector3 },
		canCollide: { [BasePart]: boolean },
		canTouch: { [BasePart]: boolean },
		canQuery: { [BasePart]: boolean },
		jointC0: { [Motor6D]: CFrame },
	}
} = {}

local function isOtherChar(char: Model?): boolean
	if not char or not char.Parent then
		return false
	end
	if LocalPlayer.Character and char == LocalPlayer.Character then
		return false -- Свой персонаж никогда не увеличиваем
	end
	local plr = Players:GetPlayerFromCharacter(char)
	return plr ~= nil and plr ~= LocalPlayer
end

local function getOtherChars(): { Model }
	local out = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character and plr.Character.Parent then
			table.insert(out, plr.Character)
		end
	end
	return out
end

local function getHead(char: Model): BasePart?
	local h = char:FindFirstChild("Head")
	return (h and h:IsA("BasePart")) and h or nil
end

local function getTorso(char: Model): BasePart?
	local u = char:FindFirstChild("UpperTorso")
	if u and u:IsA("BasePart") then
		return u
	end
	local t = char:FindFirstChild("Torso")
	if t and t:IsA("BasePart") then
		return t
	end
	return nil
end

local function ensureBaseline(char: Model)
	if not isOtherChar(char) then
		return nil
	end
	local entry = baselines[char]
	if not entry then
		entry = {
			sizes = {},
			canCollide = {},
			canTouch = {},
			canQuery = {},
			jointC0 = {},
		}
		baselines[char] = entry
	end

	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
			if not entry.sizes[desc] then
				entry.sizes[desc] = desc.Size
			end
			if entry.canCollide[desc] == nil then
				entry.canCollide[desc] = desc.CanCollide
			end
			if entry.canTouch[desc] == nil then
				entry.canTouch[desc] = desc.CanTouch
			end
			if entry.canQuery[desc] == nil then
				entry.canQuery[desc] = desc.CanQuery
			end
		elseif desc:IsA("Motor6D") then
			if not entry.jointC0[desc] then
				entry.jointC0[desc] = desc.C0
			end
		end
	end

	return entry
end

local function syncHitboxBox(target: BasePart?, show: boolean)
	if not target then
		return
	end
	local box = target:FindFirstChild("Dar3x_HitboxVisual") :: SelectionBox?
	if not show then
		if box then
			box:Destroy()
		end
		return
	end
	if not box then
		box = Instance.new("SelectionBox")
		box.Name = "Dar3x_HitboxVisual"
		box.Adornee = target
		box.Color3 = Color3.fromRGB(255, 110, 110)
		box.LineThickness = 0.03
		box.SurfaceTransparency = 0.88
		box.SurfaceColor3 = Color3.fromRGB(255, 110, 110)
		box.Parent = target
	end
end

local function restoreChar(char: Model)
	local entry = baselines[char]
	local head = getHead(char)
	local torso = getTorso(char)
	syncHitboxBox(head, false)
	syncHitboxBox(torso, false)

	if not entry then
		return
	end

	for part, baseSz in pairs(entry.sizes) do
		if part and part.Parent then
			part.Size = baseSz
			if entry.canCollide[part] ~= nil then
				part.CanCollide = entry.canCollide[part]
			end
			if entry.canTouch[part] ~= nil then
				part.CanTouch = entry.canTouch[part]
			end
			if entry.canQuery[part] ~= nil then
				part.CanQuery = entry.canQuery[part]
			end
		end
	end

	for joint, origC0 in pairs(entry.jointC0) do
		if joint and joint.Parent and joint:IsA("Motor6D") then
			joint.C0 = origC0
		end
	end
end

local function stepCombatScale()
	local anyOn = State.HeadEnabled or State.TorsoEnabled or State.HitboxEnabled
	for _, char in ipairs(getOtherChars()) do
		local entry = ensureBaseline(char)
		if entry then
			if not anyOn then
				restoreChar(char)
			else
				local head = getHead(char)
				local torso = getTorso(char)

				-- Вычисляем итоговый множитель головы (Head size + Hitbox)
				local headMult = 1.0
				if State.HeadEnabled then
					headMult = math.max(headMult, math.clamp(State.HeadScale, 1, 30))
				end
				if State.HitboxEnabled then
					headMult = math.max(headMult, math.clamp(State.HitboxScale, 1, 30))
				end

				-- Вычисляем итоговый множитель торса (Tors size)
				local torsoMult = 1.0
				if State.TorsoEnabled then
					torsoMult = math.max(torsoMult, math.clamp(State.TorsoScale, 1, 30))
				end

				if head and entry.sizes[head] then
					local targetH = entry.sizes[head] * headMult
					if (head.Size - targetH).Magnitude > 0.001 then
						head.Size = targetH
					end
					-- Активные хиты (CanQuery/CanTouch = true), ноуклип коллизии при росте (CanCollide = false)
					head.CanQuery = true
					head.CanTouch = true
					head.Massless = true
					if headMult > 1.001 and State.HeadNoclip then
						head.CanCollide = false
					elseif headMult <= 1.001 and entry.canCollide[head] ~= nil then
						head.CanCollide = entry.canCollide[head]
					end
					syncHitboxBox(head, State.HitboxEnabled and State.HitboxShowOutline and headMult > 1.001)
				end

				if torso and entry.sizes[torso] then
					local targetT = entry.sizes[torso] * torsoMult
					if (torso.Size - targetT).Magnitude > 0.001 then
						torso.Size = targetT
					end
					torso.CanQuery = true
					torso.CanTouch = true
					torso.Massless = true
					if torsoMult > 1.001 and State.TorsoNoclip then
						torso.CanCollide = false
					elseif torsoMult <= 1.001 and entry.canCollide[torso] ~= nil then
						torso.CanCollide = entry.canCollide[torso]
					end
				end

				-- Остальные части тела не увеличиваются
				for part, baseSz in pairs(entry.sizes) do
					if part and part.Parent and part ~= head and part ~= torso then
						if (part.Size - baseSz).Magnitude > 0.001 then
							part.Size = baseSz
						end
						if (headMult > 3 and State.HeadNoclip) or (torsoMult > 3 and State.TorsoNoclip) then
							local isLeg = string.find(part.Name, "Leg") or string.find(part.Name, "Foot")
							if not isLeg then
								part.CanCollide = false
							end
						end
					end
				end

				-- Удерживаем исходные суставы, чтобы риг не уводило в геометрию
				for joint, origC0 in pairs(entry.jointC0) do
					if joint and joint.Parent and joint:IsA("Motor6D") and joint.C0 ~= origC0 then
						joint.C0 = origC0
					end
				end
			end
		end
	end
end

Dar3x.Util.Connect(RunService.RenderStepped, function()
	if State.HeadEnabled or State.TorsoEnabled or State.HitboxEnabled then
		stepCombatScale()
	end
end)

Dar3x.Util.Connect(Players.PlayerRemoving, function(plr)
	if plr.Character and baselines[plr.Character] then
		baselines[plr.Character] = nil
	end
end)

----------------------------------------------------------------
-- Вкладка Combat + плашки с мини-меню и слайдерами (1 .. 30)
----------------------------------------------------------------
local CombatTab = Dar3x.AddTab("Combat")

local headRow, torsoRow, hitboxRow

headRow = CombatTab:AddFeatureRow("Head size", {
	Default = false,
	Desc = "Размер головы (1–30x) • Тап по плашке",
	OnToggle = function(on)
		State.HeadEnabled = on
		if not on then
			stepCombatScale()
		end
	end,
	BuildSettings = function(container)
		Dar3x.CreateSlider(container, "Head Size (1-30)", 1, 30, State.HeadScale, 0.5, function(val)
			State.HeadScale = val
		end, 1)
	end,
})

torsoRow = CombatTab:AddFeatureRow("Tors size", {
	Default = false,
	Desc = "Размер торса (1–30x) • Тап по плашке",
	OnToggle = function(on)
		State.TorsoEnabled = on
		if not on then
			stepCombatScale()
		end
	end,
	BuildSettings = function(container)
		Dar3x.CreateSlider(container, "Torso Size (1-30)", 1, 30, State.TorsoScale, 0.5, function(val)
			State.TorsoScale = val
		end, 1)
	end,
})

hitboxRow = CombatTab:AddFeatureRow("Hitbox", {
	Default = false,
	Desc = "Увеличение хитбоксов • Тап по плашке",
	OnToggle = function(on)
		State.HitboxEnabled = on
		if not on then
			stepCombatScale()
		end
	end,
	BuildSettings = function(container)
		Dar3x.CreateSlider(container, "Hitbox Size (1-30)", 1, 30, State.HitboxScale, 0.5, function(val)
			State.HitboxScale = val
		end, 1)

		local outlineBtn = Dar3x.Util.New("TextButton", {
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundColor3 = Dar3x.Theme.Row,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			Text = State.HitboxShowOutline and "Подсветка хитбокса: ON" or "Подсветка хитбокса: OFF",
			Font = Dar3x.Theme.FontBold,
			TextSize = 11,
			TextColor3 = Dar3x.Theme.Text,
			AutoButtonColor = false,
			LayoutOrder = 2,
			ZIndex = 38,
			Parent = container,
		}, { Dar3x.Util.Corner(12) })

		Dar3x.Util.Press(outlineBtn, outlineBtn)
		Dar3x.Util.Connect(outlineBtn.MouseButton1Click, function()
			State.HitboxShowOutline = not State.HitboxShowOutline
			outlineBtn.Text = State.HitboxShowOutline and "Подсветка хитбокса: ON" or "Подсветка хитбокса: OFF"
		end)
	end,
})

print("[Dar3x] part2_combat_scale loaded")
