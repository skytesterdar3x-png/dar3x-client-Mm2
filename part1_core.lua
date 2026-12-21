-- Dar3x client | part1_core.lua
-- Core modules only: Aspect Ratio, Big head, Hit box (fixed), Chams (bound externally)
-- Settings tab: mobile floating pills for Hit box & Big head + lock toggle (triangle)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

if _G.GlassMenu and _G.GlassMenu.Destroy then
	pcall(_G.GlassMenu.Destroy)
end

local Menu = {
	Version = "2.7.0-core",
	Flags = {},
	Connections = {},
	IsOpen = false,
	Pages = {},
	Modules = {},
}
_G.GlassMenu = Menu

----------------------------------------------------------------
-- CONFIG
----------------------------------------------------------------
local CONFIG = {
	Name = "Dar3x client",
	Logo = 77813700068224,
	Theme = "Mono", -- "Mono" | "BlackPurple" | "WhitePurple"
	Blur = true,
	Width = 600,
	Height = 316,
	Radius = 28,
}

local ICONS = {
	Modules = 130250475069907,
	Settings = 109092703857039,
}

local function C(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Themes = {
	Mono = {
		Bg = C(244, 246, 250), BgT = 0.44,
		Glow1 = C(255, 255, 255), Glow2 = C(215, 220, 230),
		Row = C(248, 250, 253), Text = C(22, 22, 30), Muted = C(110, 114, 128),
		Off = C(208, 208, 218), Accent = C(28, 28, 36), AccentSoft = C(70, 70, 85),
		DockBg = C(250, 252, 255), DockStroke = C(255, 255, 255), DockSel = C(28, 28, 36),
		IconOn = C(255, 255, 255), IconOff = C(120, 124, 138),
	},
	BlackPurple = {
		Bg = C(16, 14, 28), BgT = 0.08,
		Glow1 = C(110, 90, 230), Glow2 = C(70, 50, 160),
		Row = C(34, 30, 54), Text = C(238, 236, 250), Muted = C(140, 136, 170),
		Off = C(56, 52, 80), Accent = C(124, 104, 238), AccentSoft = C(176, 156, 255),
		DockBg = C(20, 18, 34), DockStroke = C(90, 82, 150), DockSel = C(124, 104, 238),
		IconOn = C(255, 255, 255), IconOff = C(150, 150, 175),
	},
	WhitePurple = {
		Bg = C(250, 248, 255), BgT = 0.12,
		Glow1 = C(255, 255, 255), Glow2 = C(206, 194, 250),
		Row = C(240, 236, 252), Text = C(30, 24, 52), Muted = C(125, 118, 160),
		Off = C(212, 206, 232), Accent = C(124, 104, 238), AccentSoft = C(150, 130, 255),
		DockBg = C(255, 255, 255), DockStroke = C(206, 198, 240), DockSel = C(124, 104, 238),
		IconOn = C(255, 255, 255), IconOff = C(150, 146, 180),
	},
}

local themeName = Themes[CONFIG.Theme] and CONFIG.Theme or "Mono"
local T = Themes[themeName]
local GLASS = themeName == "Mono"

local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

local WIN_W, WIN_H = CONFIG.Width, CONFIG.Height
local WIN_RADIUS = CONFIG.Radius
local ROW_H = 46
local PAGE_SLIDE = 26
local ZOOM0 = 0.1

local Quint = Enum.EasingStyle.Quint
local Back = Enum.EasingStyle.Back

----------------------------------------------------------------
-- UTILS
----------------------------------------------------------------
local function New(class, props, children)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function Corner(r)
	return New("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function Round()
	return New("UICorner", { CornerRadius = UDim.new(1, 0) })
end

local function Tween(inst, t, props, style, dir)
	local tw = TweenService:Create(
		inst,
		TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	tw:Play()
	return tw
end

local function Connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(Menu.Connections, c)
	return c
end

local function Smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function Press(hit, visual)
	local sc = visual:FindFirstChildOfClass("UIScale") or New("UIScale", { Parent = visual })
	Connect(hit.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			Tween(sc, 0.12, { Scale = 0.94 })
		end
	end)
	Connect(hit.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			Tween(sc, 0.4, { Scale = 1 }, Back)
		end
	end)
end

local function MakeSpring(x0, onChange)
	local sp = { x = x0, v = 0, target = x0, k = 0, c = 0 }
	local conn

	function sp.Stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
		sp.v = 0
	end

	function sp.Set(x)
		sp.Stop()
		sp.x, sp.target = x, x
		onChange(x)
	end

	function sp.To(target, response, damping)
		sp.target = target
		local w = 2 * math.pi / response
		sp.k = w * w
		sp.c = 2 * damping * w
		if conn then
			return
		end
		conn = RunService.RenderStepped:Connect(function(dt)
			dt = math.min(dt, 1 / 15)
			local steps = math.max(1, math.ceil(dt * 120))
			local h = dt / steps
			for _ = 1, steps do
				local a = sp.k * (sp.target - sp.x) - sp.c * sp.v
				sp.v = sp.v + a * h
				sp.x = sp.x + sp.v * h
			end
			local done = math.abs(sp.target - sp.x) < 0.0005 and math.abs(sp.v) < 0.01
			if done then
				sp.x, sp.v = sp.target, 0
			end
			onChange(sp.x)
			if done and conn then
				conn:Disconnect()
				conn = nil
			end
		end)
	end

	return sp
end

local Tok = setmetatable({}, { __mode = "k" })

local function ShowHolder(h, dir)
	Tok[h] = (Tok[h] or 0) + 1
	h.Visible = true
	h.GroupTransparency = 1
	h.Position = UDim2.fromOffset(dir * PAGE_SLIDE, 0)
	Tween(h, 0.45, { GroupTransparency = 0, Position = UDim2.new() }, Quint)
end

local function HideHolder(h, dir)
	Tok[h] = (Tok[h] or 0) + 1
	local tok = Tok[h]
	Tween(h, 0.22, {
		GroupTransparency = 1,
		Position = UDim2.fromOffset(-dir * PAGE_SLIDE, 0),
	}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.24, function()
		if Tok[h] == tok then
			h.Visible = false
		end
	end)
end

local function NewHolder(parent)
	return New("CanvasGroup", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Visible = false,
		Parent = parent,
	})
end

local function NewScroll(parent)
	return New("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = T.Accent,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = parent,
	}, {
		New("UIGridLayout", {
			CellSize = UDim2.new(0.5, -4, 0, ROW_H),
			CellPadding = UDim2.fromOffset(8, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		New("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8) }),
	})
end

----------------------------------------------------------------
-- TEAM, FRIENDS & VISIBILITY CHECK
----------------------------------------------------------------
local function GetTeamKey(plr)
	if not plr or not plr.Parent then return nil end
	local okAttr, attr = pcall(function() return plr:GetAttribute("TeamId") end)
	if okAttr and attr ~= nil then
		local s = string.lower(tostring(attr))
		if s ~= "" and s ~= "nil" and s ~= "none" then
			return "A:" .. s
		end
	end
	local okTeam, team = pcall(function() return plr.Team end)
	if okTeam and team ~= nil then
		return "T:" .. string.lower(tostring(team.Name))
	end
	return nil
end

local function IsFriendPlayer(plr)
	if not plr or plr == LocalPlayer then return false end
	local ok, res = pcall(function()
		return LocalPlayer:IsFriendsWith(plr.UserId)
	end)
	return ok and res or false
end

local function IsEnemyPlayer(plr)
	if not plr or plr == LocalPlayer or not plr.Parent then
		return false
	end
	if IsFriendPlayer(plr) then
		return false
	end
	local myKey = GetTeamKey(LocalPlayer)
	local theirKey = GetTeamKey(plr)
	if myKey and theirKey then
		return myKey ~= theirKey
	end
	if LocalPlayer.Team and plr.Team and LocalPlayer.Team == plr.Team then
		return false
	end
	return true
end

local function IsTargetVisible(targetPart, targetChar)
	local cam = workspace.CurrentCamera
	if not cam or not targetPart then
		return true
	end
	local origin = cam.CFrame.Position
	local direction = targetPart.Position - origin
	if direction.Magnitude < 0.05 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignoreList = {}
	if LocalPlayer.Character then
		table.insert(ignoreList, LocalPlayer.Character)
	end
	params.FilterDescendantsInstances = ignoreList
	params.IgnoreWater = true
	local result = workspace:Raycast(origin, direction, params)
	if result then
		return targetChar and result.Instance:IsDescendantOf(targetChar) or false
	end
	return true
end

Menu.IsEnemy = IsEnemyPlayer

----------------------------------------------------------------
-- GUI: ROOT, WINDOW, GLASS
----------------------------------------------------------------
local Gui = New("ScreenGui", {
	Name = "GlassMenu",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	IgnoreGuiInset = true,
	DisplayOrder = 999,
	Parent = PlayerGui,
})

local Root = New("Frame", {
	Name = "Root",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(WIN_W, WIN_H),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = Gui,
})

local Scaler = New("Frame", {
	Name = "Scaler",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(WIN_W, WIN_H),
	BackgroundTransparency = 1,
	Parent = Root,
})
local UIScaler = New("UIScale", { Parent = Scaler })

local function Fit()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local s = math.clamp(math.min(vp.X * 0.9 / WIN_W, vp.Y * 0.72 / WIN_H), 0.5, 1)
	UIScaler.Scale = s
	Root.Size = UDim2.fromOffset(WIN_W * s, WIN_H * s)
end
Fit()
if workspace.CurrentCamera then
	Connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), Fit)
end

local Mover = New("Frame", {
	Name = "Mover",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Parent = Scaler,
})

local Shell = New("Frame", {
	Name = "Shell",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Parent = Mover,
})
local ZoomScale = New("UIScale", { Scale = ZOOM0, Parent = Shell })

local WindowCorner = Corner(WIN_RADIUS)
local Window = New("CanvasGroup", {
	Name = "Window",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Parent = Shell,
}, { WindowCorner })

New("UIStroke", {
	Thickness = 1.25,
	Color = C(255, 255, 255),
	Transparency = GLASS and 0.35 or 1,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Parent = Window,
})

New("Frame", {
	Name = "Bg",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = T.Bg,
	BackgroundTransparency = T.BgT,
	BorderSizePixel = 0,
	Parent = Window,
})

New("Frame", {
	Name = "GlassFrost",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = C(255, 255, 255),
	BackgroundTransparency = GLASS and 0.84 or 1,
	BorderSizePixel = 0,
	Parent = Window,
}, {
	New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.62),
			NumberSequenceKeypoint.new(0.5, 0.9),
			NumberSequenceKeypoint.new(1, 0.78),
		}),
		Rotation = 135,
	}),
})

New("Frame", {
	Name = "Shade",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BorderSizePixel = 0,
	Parent = Window,
}, {
	New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0.88),
		}),
		Rotation = 90,
	}),
})

New("Frame", {
	Name = "GlowTop",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = T.Glow1,
	BorderSizePixel = 0,
	Parent = Window,
}, {
	New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.45, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 45,
	}),
})

New("Frame", {
	Name = "GlowBottom",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = T.Glow2,
	BorderSizePixel = 0,
	Parent = Window,
}, {
	New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.65, 1),
			NumberSequenceKeypoint.new(1, 0.6),
		}),
		Rotation = 90,
	}),
})

----------------------------------------------------------------
-- CONTENT & DOCK
----------------------------------------------------------------
local ContentLayer = New("CanvasGroup", {
	Name = "ContentLayer",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Visible = false,
	Parent = Window,
})

local Content = New("Frame", {
	Name = "Content",
	Position = UDim2.fromOffset(24, 18),
	Size = UDim2.new(1, -48, 1, -84),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	Parent = ContentLayer,
})

local SLOT = 56
local Dock = New("Frame", {
	Name = "Dock",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.fromOffset(SLOT, 52),
	ZIndex = 10,
	BackgroundColor3 = T.DockBg,
	BackgroundTransparency = GLASS and 0.36 or 0.25,
	BorderSizePixel = 0,
	Parent = ContentLayer,
}, {
	Corner(26),
	New("UIStroke", {
		Thickness = 1,
		Color = T.DockStroke,
		Transparency = GLASS and 0.35 or 0.3,
	}),
})

local DockHighlight = New("Frame", {
	Position = UDim2.fromOffset(7, 5),
	Size = UDim2.fromOffset(42, 42),
	BackgroundColor3 = T.DockSel,
	BorderSizePixel = 0,
	Parent = Dock,
}, { Round() })

local CurrentPage
local DockButtons = {}
local PageOrder = {}
local PageCount = 0

----------------------------------------------------------------
-- SECTIONS
----------------------------------------------------------------
local Section = {}
Section.__index = Section

local function Row(section)
	section.Count = (section.Count or 0) + 1
	return New("Frame", {
		Size = UDim2.new(1, 0, 0, ROW_H),
		BackgroundColor3 = T.Row,
		BackgroundTransparency = GLASS and 0.62 or 0.55,
		BorderSizePixel = 0,
		LayoutOrder = section.Count,
		Parent = section.Page,
	}, {
		Corner(18),
		New("UIStroke", {
			Color = C(255, 255, 255),
			Thickness = 1,
			Transparency = GLASS and 0.52 or 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})
end

local function RowLabels(row, text, desc, rightReserve)
	local reserve = rightReserve or 84
	local title = New("TextLabel", {
		Position = UDim2.fromOffset(16, desc and 6 or 0),
		Size = UDim2.new(1, -reserve, 0, desc and 20 or ROW_H),
		BackgroundTransparency = 1,
		Text = text,
		Font = FONT,
		TextSize = 13,
		TextColor3 = T.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	local dlabel
	if desc then
		dlabel = New("TextLabel", {
			Position = UDim2.fromOffset(16, 25),
			Size = UDim2.new(1, -reserve, 0, 14),
			BackgroundTransparency = 1,
			Text = desc,
			Font = FONT,
			TextSize = 10,
			TextColor3 = T.Muted,
			TextTransparency = 0.2,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
	end
	return title, dlabel
end

local function RowRest()
	return GLASS and 0.62 or 0.55
end

local G_ON, G_OFF = C(30, 30, 36), C(206, 208, 216)

function Section:AddExpandable(name, default, callback, desc, onOpen)
	local key = self.Name .. "." .. name
	local state = default and true or false
	Menu.Flags[key] = state

	local row = Row(self)
	local title, descLbl = RowLabels(row, name, desc)
	title.TextColor3 = state and T.Text or T.Muted

	local rowHit = New("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 2,
		Parent = row,
	})
	if onOpen then
		Press(rowHit, row)
	end

	local track = New("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(42, 24),
		BackgroundColor3 = state and G_ON or G_OFF,
		BackgroundTransparency = state and 0.08 or 0.3,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = row,
	}, {
		Round(),
		New("UIStroke", { Color = C(255, 255, 255), Thickness = 1, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		New("Frame", {
			Name = "Gloss",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C(255, 255, 255),
			BorderSizePixel = 0,
			ZIndex = 4,
		}, {
			Round(),
			New("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.5),
					NumberSequenceKeypoint.new(0.5, 1),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Rotation = 90,
			}),
		}),
	})

	local knob = New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = state and UDim2.new(1, -21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = C(255, 255, 255),
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = track,
	}, {
		Round(),
		New("UIStroke", { Color = C(150, 154, 166), Thickness = 1, Transparency = 0.55, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})

	local tHit = New("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.fromOffset(54, ROW_H),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 6,
		Parent = row,
	})
	Press(tHit, track)

	local obj = {}

	local function apply(v, silent)
		state = v
		Menu.Flags[key] = state
		Tween(track, 0.25, {
			BackgroundColor3 = state and G_ON or G_OFF,
			BackgroundTransparency = state and 0.08 or 0.3,
		})
		Tween(knob, 0.35, {
			Position = state and UDim2.new(1, -21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
		}, Back)
		Tween(title, 0.25, { TextColor3 = state and T.Text or T.Muted })
		Tween(row, 0.25, { BackgroundTransparency = state and 0.3 or RowRest() })
		if callback and not silent then
			task.spawn(function()
				local ok, err = pcall(callback, state)
				if not ok then
					warn("[GlassMenu] " .. key .. ": " .. tostring(err))
				end
			end)
		end
	end

	function obj:Set(v, silent) apply(v and true or false, silent) end
	function obj:Get() return state end
	function obj:SetDesc(text) if descLbl then descLbl.Text = text end end

	Connect(tHit.MouseButton1Click, function() apply(not state) end)
	Connect(rowHit.MouseButton1Click, function()
		if onOpen then
			task.spawn(function()
				local ok, err = pcall(onOpen, row)
				if not ok then
					warn("[GlassMenu] " .. key .. " (settings): " .. tostring(err))
				end
			end)
		else
			apply(not state)
		end
	end)

	return obj
end

function Section:AddFloatingRow(name, defaultPill, onPillChange, onLockChange)
	local pillState = defaultPill and true or false
	local locked = false

	local row = Row(self)
	local title = RowLabels(row, name, nil, 108)
	title.TextColor3 = T.Text

	local lockBtn = New("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -62, 0.5, 0),
		Size = UDim2.fromOffset(30, 26),
		BackgroundColor3 = C(255, 255, 255),
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Text = "∆",
		Font = FONT_BOLD,
		TextSize = 14,
		TextColor3 = C(22, 22, 30),
		ZIndex = 4,
		Parent = row,
	}, {
		Corner(9),
		New("UIStroke", { Color = C(22, 22, 30), Thickness = 1, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	Press(lockBtn, lockBtn)

	local track = New("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(42, 24),
		BackgroundColor3 = pillState and G_ON or G_OFF,
		BackgroundTransparency = pillState and 0.08 or 0.3,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = row,
	}, {
		Round(),
		New("UIStroke", { Color = C(255, 255, 255), Thickness = 1, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})

	local knob = New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = pillState and UDim2.new(1, -21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = C(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = track,
	}, { Round() })

	local tHit = New("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.fromOffset(54, ROW_H),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 6,
		Parent = row,
	})
	Press(tHit, track)

	local function applyPill(v, silent)
		pillState = v and true or false
		Tween(track, 0.22, {
			BackgroundColor3 = pillState and G_ON or G_OFF,
			BackgroundTransparency = pillState and 0.08 or 0.3,
		})
		Tween(knob, 0.3, {
			Position = pillState and UDim2.new(1, -21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
		}, Back)
		if onPillChange and not silent then
			pcall(onPillChange, pillState)
		end
	end

	local function applyLock(v, silent)
		locked = v and true or false
		Tween(lockBtn, 0.2, {
			BackgroundColor3 = locked and C(16, 16, 20) or C(255, 255, 255),
			TextColor3 = locked and C(255, 255, 255) or C(22, 22, 30),
		})
		if onLockChange and not silent then
			pcall(onLockChange, locked)
		end
	end

	Connect(tHit.MouseButton1Click, function() applyPill(not pillState) end)
	Connect(lockBtn.MouseButton1Click, function() applyLock(not locked) end)

	return {
		SetPill = function(v, silent) applyPill(v, silent) end,
		GetPill = function() return pillState end,
		SetLock = function(v, silent) applyLock(v, silent) end,
		GetLock = function() return locked end,
	}
end

----------------------------------------------------------------
-- PAGES & DOCK
----------------------------------------------------------------
local Page = {}
Page.__index = Page

function Page:_Default()
	if not self.Default then
		local sec = setmetatable({ Name = self.Name }, Section)
		sec.Holder = NewHolder(self.Body)
		sec.Holder.Visible = true
		sec.Holder.GroupTransparency = 0
		sec.Page = NewScroll(sec.Holder)
		self.Default = sec
	end
	return self.Default
end

function Page:AddExpandable(...)
	return self:_Default():AddExpandable(...)
end

function Page:AddFloatingRow(...)
	return self:_Default():AddFloatingRow(...)
end

local function DockButton(name, slot, iconId, label)
	local b = New("TextButton", {
		Position = UDim2.fromOffset((slot - 1) * SLOT, 0),
		Size = UDim2.fromOffset(SLOT, 52),
		BackgroundTransparency = 1,
		Text = "",
		Parent = Dock,
	})
	local img = New("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Image = iconId and ("rbxassetid://" .. tostring(iconId)) or "",
		ImageColor3 = T.IconOff,
		ScaleType = Enum.ScaleType.Fit,
		Parent = b,
	}, { Round() })
	local txt
	if not iconId then
		img.BackgroundColor3 = T.Accent
		txt = New("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = string.upper(string.sub(label, 1, 1)),
			Font = FONT_BOLD,
			TextSize = 16,
			TextColor3 = T.IconOff,
			Parent = img,
		})
	end
	Press(b, img)
	DockButtons[name] = { Button = b, Icon = img, Text = txt, X = (slot - 1) * SLOT + 7 }
	return b
end

local CloseAllMinis

function Menu.ShowPage(name)
	if name == CurrentPage or not PageOrder[name] then return end
	if CloseAllMinis then CloseAllMinis() end
	local old = CurrentPage
	CurrentPage = name
	local dir = (PageOrder[name] > (old and PageOrder[old] or 0)) and 1 or -1

	for n, d in pairs(DockButtons) do
		local on = n == name
		local col = on and T.IconOn or T.IconOff
		Tween(d.Icon, 0.25, { ImageColor3 = col })
		if d.Text then Tween(d.Text, 0.25, { TextColor3 = col }) end
		if on then
			Tween(DockHighlight, 0.45, { Position = UDim2.fromOffset(d.X, 5) }, Back)
			ShowHolder(Menu.Pages[n].Holder, dir)
		elseif n == old then
			HideHolder(Menu.Pages[n].Holder, dir)
		end
	end
end

function Menu.AddPage(name, iconId)
	iconId = iconId or ICONS[name]
	local page = setmetatable({ Name = name, Tabs = {} }, Page)
	page.Holder = NewHolder(Content)
	page.Body = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = page.Holder })
	PageCount = PageCount + 1
	PageOrder[name] = PageCount
	Menu.Pages[name] = page
	Dock.Size = UDim2.fromOffset(SLOT * PageCount, 52)
	local b = DockButton(name, PageCount, iconId, name)
	Connect(b.MouseButton1Click, function() Menu.ShowPage(name) end)
	return page
end

----------------------------------------------------------------
-- MINI WINDOWS
----------------------------------------------------------------
local MINI_POS = UDim2.new(0.5, 0, 0.5, -24)
local M_SEL, M_UNSEL = C(28, 28, 36), C(255, 255, 255)

local MiniDim = New("TextButton", {
	Name = "MiniDim",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
	Active = true,
	Visible = false,
	ZIndex = 50,
	Parent = ContentLayer,
})

local AllMinis = {}

local function CreateMiniWindow(name, titleText, subText, width, height)
	local scale = New("UIScale", { Scale = 0.25 })
	local group = New("CanvasGroup", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = MINI_POS,
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = C(247, 248, 251),
		BackgroundTransparency = 0.1,
		GroupTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 51,
		Parent = ContentLayer,
	}, {
		Corner(24),
		New("UIStroke", { Color = C(255, 255, 255), Thickness = 1.25, Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		scale,
	})

	New("TextLabel", {
		Position = UDim2.fromOffset(18, 12),
		Size = UDim2.new(1, -70, 0, 20),
		BackgroundTransparency = 1,
		Text = titleText,
		Font = FONT_BOLD,
		TextSize = 15,
		TextColor3 = C(22, 22, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
		Parent = group,
	})
	New("TextLabel", {
		Position = UDim2.fromOffset(18, 32),
		Size = UDim2.new(1, -70, 0, 16),
		BackgroundTransparency = 1,
		Text = subText,
		Font = FONT,
		TextSize = 11,
		TextColor3 = C(110, 114, 128),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
		Parent = group,
	})

	local closeBtn = New("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 12),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = C(150, 154, 166),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
		Parent = group,
	}, {
		Round(),
		New("UIStroke", { Color = C(255, 255, 255), Thickness = 1, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	for _, rot in ipairs({ 45, -45 }) do
		New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(12, 2),
			Rotation = rot,
			BackgroundColor3 = C(40, 40, 50),
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = closeBtn,
		}, { Round() })
	end
	Press(closeBtn, closeBtn)

	local api = { Group = group, Scale = scale, IsOpen = false, Token = 0, Origin = MINI_POS }

	function api.Open(sourceRow)
		CloseAllMinis(api)
		if api.IsOpen then return end
		api.IsOpen = true
		api.Token = api.Token + 1

		api.Origin = MINI_POS
		local f = ContentLayer.AbsoluteSize.X / WIN_W
		if sourceRow and f > 0.01 then
			local c = sourceRow.AbsolutePosition + sourceRow.AbsoluteSize / 2 - ContentLayer.AbsolutePosition
			api.Origin = UDim2.fromOffset(c.X / f, c.Y / f)
		end

		MiniDim.Visible = true
		group.Visible = true
		group.Position = api.Origin
		group.GroupTransparency = 1
		scale.Scale = 0.25
		Tween(MiniDim, 0.4, { BackgroundTransparency = 0.72 })
		Tween(group, 0.55, { Position = MINI_POS }, Quint)
		Tween(group, 0.3, { GroupTransparency = 0 })
		Tween(scale, 0.55, { Scale = 1 }, Quint)
	end

	function api.Close()
		if not api.IsOpen then return end
		api.IsOpen = false
		api.Token = api.Token + 1
		local tok = api.Token
		Tween(group, 0.4, { Position = api.Origin }, Quint)
		Tween(scale, 0.4, { Scale = 0.25 }, Quint)
		Tween(group, 0.28, { GroupTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.45, function()
			if api.Token == tok and not api.IsOpen then
				group.Visible = false
			end
		end)
	end

	Connect(closeBtn.MouseButton1Click, function() CloseAllMinis(nil) end)
	table.insert(AllMinis, api)
	return api
end

CloseAllMinis = function(exceptApi)
	local anyLeft = false
	for _, m in ipairs(AllMinis) do
		if m ~= exceptApi then m.Close() elseif m.IsOpen then anyLeft = true end
	end
	if not anyLeft then
		Tween(MiniDim, 0.35, { BackgroundTransparency = 1 })
		task.delay(0.45, function()
			local still = false
			for _, m in ipairs(AllMinis) do if m.IsOpen then still = true break end end
			if not still then MiniDim.Visible = false end
		end)
	end
end

Connect(MiniDim.MouseButton1Click, function() CloseAllMinis(nil) end)

local function MakeMiniTogglePill(parent, label, pos, size, initial, onChanged)
	local state = initial and true or false
	local btn = New("TextButton", {
		Position = pos,
		Size = size,
		BackgroundColor3 = state and M_SEL or M_UNSEL,
		BackgroundTransparency = state and 0.08 or 0.45,
		BorderSizePixel = 0,
		Text = label .. ": " .. (state and "ON" or "OFF"),
		Font = FONT_BOLD,
		TextSize = 12,
		TextColor3 = state and Color3.new(1, 1, 1) or C(50, 52, 66),
		AutoButtonColor = false,
		ZIndex = 6,
		Parent = parent,
	}, {
		Corner(12),
		New("UIStroke", { Color = C(255, 255, 255), Thickness = 1, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	Press(btn, btn)

	local function setVisual(v)
		state = v and true or false
		btn.Text = label .. ": " .. (state and "ON" or "OFF")
		Tween(btn, 0.22, {
			BackgroundColor3 = state and M_SEL or M_UNSEL,
			BackgroundTransparency = state and 0.08 or 0.45,
			TextColor3 = state and Color3.new(1, 1, 1) or C(50, 52, 66),
		})
	end

	Connect(btn.MouseButton1Click, function()
		local nextState = not state
		setVisual(nextState)
		if onChanged then onChanged(nextState) end
	end)

	return { Button = btn, Set = setVisual, Get = function() return state end }
end

----------------------------------------------------------------
-- FLOATING PILLS (Hit box & Big head)
----------------------------------------------------------------
local FloatingGui = New("ScreenGui", {
	Name = "Dar3x_FloatingPills",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 950,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = PlayerGui,
})

local function CreateFloatingPill(name, label, defaultPos, onTap, getActiveFn)
	local locked = false
	local btn = New("TextButton", {
		Name = name,
		Position = defaultPos,
		Size = UDim2.fromOffset(104, 36),
		BackgroundColor3 = C(24, 26, 34),
		BackgroundTransparency = 0.22,
		BorderSizePixel = 0,
		Text = label,
		Font = FONT_BOLD,
		TextSize = 12,
		TextColor3 = C(255, 255, 255),
		Visible = false,
		AutoButtonColor = false,
		Parent = FloatingGui,
	}, {
		Round(),
		New("UIStroke", { Color = C(255, 255, 255), Thickness = 1.1, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})

	local dragging = false
	local moved = false
	local dragStart = Vector2.zero
	local startPos = btn.Position

	Connect(btn.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			startPos = btn.Position
		end
	end)

	Connect(UserInputService.InputChanged, function(input)
		if dragging and not locked and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
			if delta.Magnitude > 6 then
				moved = true
			end
			if moved then
				btn.Position = UDim2.fromOffset(
					math.max(8, startPos.X.Offset + delta.X),
					math.max(8, startPos.Y.Offset + delta.Y)
				)
			end
		end
	end)

	Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if dragging then
				dragging = false
				if not moved and onTap then
					pcall(onTap)
				end
			end
		end
	end)

	local function refreshVisual()
		local active = getActiveFn and getActiveFn() or false
		btn.BackgroundColor3 = active and C(255, 255, 255) or C(24, 26, 34)
		btn.TextColor3 = active and C(20, 22, 30) or C(255, 255, 255)
		btn.Text = label .. (active and " ON" or "")
	end

	return {
		SetVisible = function(v)
			btn.Visible = v and true or false
			refreshVisual()
		end,
		SetLocked = function(v)
			locked = v and true or false
		end,
		Refresh = refreshVisual,
	}
end

----------------------------------------------------------------
-- 1. ASPECT RATIO
----------------------------------------------------------------
local AR_PRESETS = {
	{ "Default", nil }, { "32:9", 32 / 9 }, { "21:9", 21 / 9 }, { "16:9", 16 / 9 }, { "16:10", 16 / 10 },
	{ "3:2", 3 / 2 }, { "4:3", 4 / 3 }, { "5:4", 5 / 4 }, { "1:1", 1 }, { "5:9", 5 / 9 },
}
local AR = { Enabled = false, Name = "Default", Ratio = nil, X = 1, Y = 1 }
local AR_BIND = "GlassMenuAspect"
local arBound = false
local ARToggle

local function ARActive() return AR.Enabled and AR.Ratio ~= nil end
local function ARTarget()
	if not ARActive() then return 1, 1 end
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(16, 9)
	if vp.Y <= 0 then return 1, 1 end
	local screen = vp.X / vp.Y
	if AR.Ratio <= screen then return 1, AR.Ratio / screen end
	return screen / AR.Ratio, 1
end
local function ARUnbind()
	if arBound then
		arBound = false
		pcall(function() RunService:UnbindFromRenderStep(AR_BIND) end)
	end
end
local function ARStep(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local tx, ty = ARTarget()
	local a = 1 - math.exp(-math.min(dt, 0.1) * 9)
	AR.X = AR.X + (tx - AR.X) * a
	AR.Y = AR.Y + (ty - AR.Y) * a
	if not ARActive() and math.abs(AR.X - 1) < 0.001 and math.abs(AR.Y - 1) < 0.001 then
		AR.X, AR.Y = 1, 1
		task.defer(function() if not ARActive() then ARUnbind() end end)
		return
	end
	cam.CFrame = cam.CFrame * CFrame.new(0, 0, 0, AR.X, 0, 0, 0, AR.Y, 0, 0, 0, 1)
end
local function ARBind()
	if not arBound then
		arBound = true
		RunService:BindToRenderStep(AR_BIND, Enum.RenderPriority.Camera.Value + 1, ARStep)
	end
end

local AspectMini = CreateMiniWindow("AspectMini", "Aspect Ratio", "Screen aspect ratio", 380, 154)
local ChipHolder = New("Frame", {
	Position = UDim2.fromOffset(16, 62),
	Size = UDim2.new(1, -32, 0, 74),
	BackgroundTransparency = 1,
	ZIndex = 5,
	Parent = AspectMini.Group,
}, {
	New("UIGridLayout", {
		CellSize = UDim2.new(0.2, -5, 0, 34),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local ChipViews = {}
local function RefreshChips(animated)
	for name, chip in pairs(ChipViews) do
		local sel = name == AR.Name
		local props = {
			BackgroundColor3 = sel and M_SEL or M_UNSEL,
			BackgroundTransparency = sel and 0.06 or 0.5,
			TextColor3 = sel and Color3.new(1, 1, 1) or C(60, 62, 74),
		}
		if animated then Tween(chip, 0.3, props, Quint) else for k, v in pairs(props) do chip[k] = v end end
	end
end
for i, preset in ipairs(AR_PRESETS) do
	local name, ratio = preset[1], preset[2]
	local chip = New("TextButton", {
		BackgroundColor3 = M_UNSEL, BackgroundTransparency = 0.5, BorderSizePixel = 0,
		Text = name, Font = FONT_BOLD, TextSize = 12, TextColor3 = C(60, 62, 74),
		AutoButtonColor = false, LayoutOrder = i, ZIndex = 6, Parent = ChipHolder,
	}, {
		Corner(12),
		New("UIStroke", { Color = C(255, 255, 255), Thickness = 1, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	Press(chip, chip)
	ChipViews[name] = chip
	Connect(chip.MouseButton1Click, function()
		AR.Name, AR.Ratio = name, ratio
		RefreshChips(true)
		if ARToggle then
			ARToggle:SetDesc(ratio and ("Aspect ratio - " .. name) or "Screen aspect ratio")
			if ratio and not ARToggle:Get() then ARToggle:Set(true) end
		end
		if AR.Enabled then ARBind() end
	end)
end
RefreshChips(false)

----------------------------------------------------------------
-- 2. BIG HEAD (1x-17x + Box + Wall check)
----------------------------------------------------------------
local BH = { Enabled = false, Multiplier = 1, ShowBox = true, WallCheck = true }
local BHToggle
local headOriginals = {}
local bhRejectTok = 0
local BigHeadPill

local function ClampBH(v) return math.clamp(math.floor((tonumber(v) or 1) + 0.5), 1, 17) end
local function ClearHeadBox(head) local box = head and head:FindFirstChild("K9_HeadBox") if box then box:Destroy() end end
local function RestoreHead(head)
	local data = headOriginals[head]
	if data and head and head.Parent then
		head.Size = data.Size
		head.CanCollide = data.CanCollide
		head.Massless = data.Massless
	end
	ClearHeadBox(head)
	headOriginals[head] = nil
end
local function RestoreAllHeads() for head in pairs(headOriginals) do RestoreHead(head) end end

local function ApplyHeadForPlayer(plr)
	if plr == LocalPlayer then return end
	local char = plr.Character
	local head = char and char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end
	if not headOriginals[head] then
		headOriginals[head] = { Size = head.Size, CanCollide = head.CanCollide, Massless = head.Massless }
	end
	if not BH.Enabled or not IsEnemyPlayer(plr) then
		RestoreHead(head)
		return
	end
	local visible = (not BH.WallCheck) or IsTargetVisible(head, char)
	local scale = visible and ClampBH(BH.Multiplier) or 1
	if scale <= 1 then RestoreHead(head) return end

	head.CanCollide = false
	head.Massless = true
	local targetSize = headOriginals[head].Size * scale
	if (head.Size - targetSize).Magnitude > 0.01 then head.Size = targetSize end

	if BH.ShowBox then
		if not head:FindFirstChild("K9_HeadBox") then
			New("SelectionBox", {
				Name = "K9_HeadBox", Adornee = head, LineThickness = 0.03,
				Color3 = C(255, 80, 95), SurfaceTransparency = 0.85, SurfaceColor3 = C(255, 80, 95), Parent = head,
			})
		end
	else
		ClearHeadBox(head)
	end
end

local BigHeadMini = CreateMiniWindow("BigHeadMini", "Big head", "Enemy heads (1x-17x)", 340, 184)
local StepHolder = New("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.fromOffset(220, 52),
	BackgroundColor3 = M_UNSEL, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 5, Parent = BigHeadMini.Group,
}, {
	Corner(16),
	New("UIStroke", { Color = C(255, 255, 255), Thickness = 1, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
})

local MinusBtn = New("TextButton", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(8, 26), Size = UDim2.fromOffset(48, 36),
	BackgroundColor3 = M_SEL, BackgroundTransparency = 0.1, BorderSizePixel = 0,
	Text = "-", Font = FONT_BOLD, TextSize = 20, TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, ZIndex = 6, Parent = StepHolder,
}, { Corner(12) })
Press(MinusBtn, MinusBtn)

local ValueCard = New("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(92, 36),
	BackgroundColor3 = C(28, 28, 36), BackgroundTransparency = 0.12, BorderSizePixel = 0, ZIndex = 6, Parent = StepHolder,
}, { Corner(12) })
local ValueLabel = New("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "1", Font = FONT_BOLD, TextSize = 18, TextColor3 = Color3.new(1, 1, 1), ZIndex = 7, Parent = ValueCard })

local PlusBtn = New("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(48, 36),
	BackgroundColor3 = M_SEL, BackgroundTransparency = 0.1, BorderSizePixel = 0,
	Text = "+", Font = FONT_BOLD, TextSize = 20, TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, ZIndex = 6, Parent = StepHolder,
}, { Corner(12) })
Press(PlusBtn, PlusBtn)

MakeMiniTogglePill(BigHeadMini.Group, "Box", UDim2.new(0.5, -138, 0, 126), UDim2.fromOffset(132, 36), BH.ShowBox, function(on)
	BH.ShowBox = on
	if not on then for head in pairs(headOriginals) do ClearHeadBox(head) end end
end)
MakeMiniTogglePill(BigHeadMini.Group, "Wall check", UDim2.new(0.5, 6, 0, 126), UDim2.fromOffset(132, 36), BH.WallCheck, function(on)
	BH.WallCheck = on
end)

local function SetBigHeadMultiplier(val, animated)
	local clamped = ClampBH(val)
	BH.Multiplier = clamped
	ValueLabel.Text = tostring(clamped)
	if animated then
		local sc = ValueLabel:FindFirstChildOfClass("UIScale") or New("UIScale", { Parent = ValueLabel })
		sc.Scale = 0.72
		Tween(sc, 0.28, { Scale = 1 }, Back)
	end
	if BHToggle then BHToggle:SetDesc(string.format("Enemy heads - %dx", BH.Multiplier)) end
	if BH.Enabled and clamped <= 1 then RestoreAllHeads() end
end

Connect(MinusBtn.MouseButton1Click, function()
	if BH.Multiplier <= 1 then
		bhRejectTok = bhRejectTok + 1
		local tok = bhRejectTok
		Tween(ValueCard, 0.14, { BackgroundColor3 = C(215, 55, 65) }, Quint)
		task.delay(0.32, function()
			if bhRejectTok == tok then Tween(ValueCard, 0.35, { BackgroundColor3 = C(28, 28, 36) }, Quint) end
		end)
		return
	end
	SetBigHeadMultiplier(BH.Multiplier - 1, true)
end)
Connect(PlusBtn.MouseButton1Click, function()
	if BH.Multiplier >= 17 then return end
	SetBigHeadMultiplier(BH.Multiplier + 1, true)
	if BHToggle and not BHToggle:Get() then BHToggle:Set(true) end
end)

----------------------------------------------------------------
-- 3. HIT BOX (FIXED: BoxHandleAdornment, zero stuck + aim helper)
----------------------------------------------------------------
local HB = { Enabled = false, Size = 1, WallCheck = false }
local HBToggle
local hbAdornments = {}
local HitboxPill

Menu.Hitbox = HB

local function ClampHB(v)
	return math.clamp(math.floor((tonumber(v) or 1) + 0.5), 1, 75)
end

local function ClearAdornmentForChar(char)
	local rec = char and hbAdornments[char]
	if rec then
		if rec.box then pcall(function() rec.box:Destroy() end) end
		hbAdornments[char] = nil
	end
end

local function RestoreAllHitboxes()
	for char in pairs(hbAdornments) do
		ClearAdornmentForChar(char)
	end
end

local function EnsureAdornment(char, hrp, sizeVal)
	local rec = hbAdornments[char]
	local targetSize = Vector3.new(sizeVal, sizeVal, sizeVal)

	if not rec or not rec.box or not rec.box.Parent or rec.char ~= char then
		ClearAdornmentForChar(char)

		local box = Instance.new("BoxHandleAdornment")
		box.Name = "Dar3x_HitboxVisual"
		box.Adornee = hrp
		box.AlwaysOnTop = false
		box.ZIndex = 1
		box.Size = targetSize
		box.Color3 = C(255, 255, 255)
		box.Transparency = 0.82
		box.Parent = hrp

		hbAdornments[char] = { char = char, hrp = hrp, box = box }
		return
	end

	if rec.box.Adornee ~= hrp then
		rec.box.Adornee = hrp
	end
	if (rec.box.Size - targetSize).Magnitude > 0.05 then
		rec.box.Size = targetSize
	end
end

local function ApplyHitboxForPlayer(plr)
	if plr == LocalPlayer then return end
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
		ClearAdornmentForChar(char)
		return
	end

	if not HB.Enabled or not IsEnemyPlayer(plr) then
		ClearAdornmentForChar(char)
		return
	end

	if HB.WallCheck and not IsTargetVisible(hrp, char) then
		ClearAdornmentForChar(char)
		return
	end

	EnsureAdornment(char, hrp, ClampHB(HB.Size))
end

function Menu.GetAimTarget(fovRadius, partMode, wallCheck, teamHelper)
	local cam = workspace.CurrentCamera
	if not cam then return nil end

	local radius = tonumber(fovRadius) or 150
	local center = cam.ViewportSize * 0.5
	local bestPart = nil
	local bestDist = radius

	for _, plr in ipairs(Players:GetPlayers()) do
		local valid = teamHelper and IsEnemyPlayer(plr) or (plr ~= LocalPlayer)
		local char = valid and plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			local targetPart
			if partMode == "Head" then
				targetPart = char:FindFirstChild("Head")
			else
				targetPart = char:FindFirstChild("HumanoidRootPart")
					or char:FindFirstChild("UpperTorso")
					or char:FindFirstChild("Torso")
			end
			if targetPart then
				local screenPos, onScreen = cam:WorldToScreenPoint(targetPart.Position)
				if onScreen then
					local d = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
					if d <= bestDist then
						if (not wallCheck) or IsTargetVisible(targetPart, char) then
							bestDist = d
							bestPart = targetPart
						end
					end
				end
			end
		end
	end

	return bestPart
end

local HitBoxMini = CreateMiniWindow("HitBoxMini", "Hit box", "Enemy hitbox (1-75, no physics)", 340, 184)
local SliderValLabel = New("TextLabel", {
	Position = UDim2.fromOffset(18, 60), Size = UDim2.new(1, -36, 0, 18), BackgroundTransparency = 1,
	Text = "Size: 1", Font = FONT_BOLD, TextSize = 13, TextColor3 = C(22, 22, 30), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5, Parent = HitBoxMini.Group,
})
local SliderTrack = New("Frame", {
	Position = UDim2.fromOffset(18, 86), Size = UDim2.new(1, -36, 0, 16), BackgroundColor3 = G_OFF, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 5, Parent = HitBoxMini.Group,
}, { Round() })
local SliderFill = New("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = M_SEL, BorderSizePixel = 0, ZIndex = 6, Parent = SliderTrack }, { Round() })
local SliderKnob = New("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(22, 22),
	BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 7, Parent = SliderTrack,
}, { Round(), New("UIStroke", { Color = M_SEL, Thickness = 1.5, Transparency = 0.35 }) })
local SliderHit = New("TextButton", { Position = UDim2.fromOffset(0, -12), Size = UDim2.new(1, 0, 1, 24), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 8, Parent = SliderTrack })

local function SetHitBoxSize(val)
	local v = ClampHB(val)
	HB.Size = v
	local frac = (v - 1) / 74
	SliderFill.Size = UDim2.new(frac, 0, 1, 0)
	SliderKnob.Position = UDim2.new(frac, 0, 0.5, 0)
	SliderValLabel.Text = "Size: " .. tostring(v)
	if HBToggle then HBToggle:SetDesc(string.format("Enemy hitbox - %d", v)) end
end

local draggingHB = false
local function UpdateSliderFromInput(input)
	local absPos = SliderTrack.AbsolutePosition.X
	local absSize = SliderTrack.AbsoluteSize.X
	if absSize <= 0 then return end
	SetHitBoxSize(1 + math.clamp((input.Position.X - absPos) / absSize, 0, 1) * 74)
end
Connect(SliderHit.InputBegan, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		draggingHB = true
		UpdateSliderFromInput(input)
	end
end)
Connect(UserInputService.InputChanged, function(input)
	if draggingHB and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		UpdateSliderFromInput(input)
	end
end)
Connect(UserInputService.InputEnded, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		draggingHB = false
	end
end)
MakeMiniTogglePill(HitBoxMini.Group, "Wall check", UDim2.new(0.5, -80, 0, 126), UDim2.fromOffset(160, 36), HB.WallCheck, function(on) HB.WallCheck = on end)
SetHitBoxSize(1)

Connect(RunService.Heartbeat, function()
	if not BH.Enabled and not HB.Enabled then
		if next(hbAdornments) ~= nil then RestoreAllHitboxes() end
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			if BH.Enabled then
				ApplyHeadForPlayer(plr)
			else
				local h = plr.Character and plr.Character:FindFirstChild("Head")
				if h and headOriginals[h] then RestoreHead(h) end
			end
			if HB.Enabled then
				ApplyHitboxForPlayer(plr)
			else
				ClearAdornmentForChar(plr.Character)
			end
		end
	end
end)

Connect(Players.PlayerRemoving, function(plr)
	if plr.Character then
		ClearAdornmentForChar(plr.Character)
		local h = plr.Character:FindFirstChild("Head")
		if h then headOriginals[h] = nil end
	end
end)

----------------------------------------------------------------
-- WATERMARK & OPEN/CLOSE
----------------------------------------------------------------
local WM_H, WM_TOP = 30, 10
local WM_CY = WM_TOP + WM_H / 2
local WM_FILL_IDLE, WM_FILL_ACTIVE = 0.25, 0.1
local WM_STROKE_IDLE, WM_STROKE_ACTIVE = 0.86, 0.6

local nameW = math.ceil(TextService:GetTextSize(CONFIG.Name, 12, FONT_BOLD, Vector2.new(1000, 100)).X) + 2
local LOGO_W, MS_W, FPS_W, GAP = 20, 40, 56, 8
local WM_W = 12 + LOGO_W + GAP + nameW + GAP + MS_W + GAP + FPS_W + 12

local WmStroke = New("UIStroke", { Color = C(255, 255, 255), Thickness = 1, Transparency = WM_STROKE_IDLE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
local Watermark = New("CanvasGroup", {
	Name = "Watermark", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, WM_TOP), Size = UDim2.fromOffset(WM_W, WM_H),
	BackgroundColor3 = C(18, 18, 24), BackgroundTransparency = WM_FILL_IDLE, GroupTransparency = 1, BorderSizePixel = 0, Parent = Gui,
}, {
	Round(), WmStroke,
	New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }),
	New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
})

local function WmLabel(text, w, font, color, order)
	return New("TextLabel", { Size = UDim2.fromOffset(w, WM_H), BackgroundTransparency = 1, Text = text, Font = font, TextSize = 12, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Parent = Watermark })
end
local LogoHolder = New("Frame", { Size = UDim2.fromOffset(LOGO_W, WM_H), BackgroundTransparency = 1, LayoutOrder = 1, Parent = Watermark })
if CONFIG.Logo then
	New("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(LOGO_W, LOGO_W),
		BackgroundTransparency = 1, Image = "rbxassetid://" .. tostring(CONFIG.Logo), ScaleType = Enum.ScaleType.Crop, Parent = LogoHolder,
	}, { Round(), New("UIStroke", { Color = C(255, 255, 255), Thickness = 1, Transparency = 0.7, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
end
WmLabel(CONFIG.Name, nameW, FONT_BOLD, C(255, 255, 255), 2)
local MsLabel = WmLabel("0 ms", MS_W, FONT, C(190, 192, 205), 3)
local FpsLabel = WmLabel("0 FPS", FPS_W, FONT, C(190, 192, 205), 4)

local Hit = New("TextButton", {
	Name = "ToggleHit", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, WM_TOP - 6),
	Size = UDim2.fromOffset(WM_W + 24, WM_H + 12), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = Gui,
})
Press(Hit, Watermark)
Tween(Watermark, 0.6, { GroupTransparency = 0 })

local wmFrames, wmAcc = 0, 0
Connect(RunService.RenderStepped, function(dt)
	wmFrames += 1
	wmAcc += dt
	if wmAcc >= 0.5 then
		local fps = math.floor(wmFrames / wmAcc + 0.5)
		wmFrames, wmAcc = 0, 0
		local ping = 0
		pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
		FpsLabel.Text = fps .. " FPS"
		MsLabel.Text = ping .. " ms"
	end
end)

local Blur
local function ApplyProgress(p)
	local pc = math.clamp(p, 0, 1)
	Root.Visible = p > 0.002
	ZoomScale.Scale = math.max(ZOOM0 + (1 - ZOOM0) * p, 0.02)
	local dy = -(Gui.AbsoluteSize.Y / 2 - WM_CY) / UIScaler.Scale
	Mover.Position = UDim2.new(0.5, 0, 0.5, dy * (1 - p))
	WindowCorner.CornerRadius = UDim.new(0, WIN_RADIUS + (1 - pc) * 160)
	Window.GroupTransparency = 1 - Smooth(pc / 0.22)
	local show = Smooth((pc - 0.3) / 0.45)
	ContentLayer.GroupTransparency = 1 - show
	ContentLayer.Visible = show > 0.02
	if CONFIG.Blur and pc > 0.002 then
		if not Blur then Blur = New("BlurEffect", { Name = "GlassMenuBlur", Size = 0, Parent = Lighting }) end
		Blur.Size = 18 * pc
	elseif Blur then
		Blur:Destroy()
		Blur = nil
	end
end
ApplyProgress(0)
local ProgSpring = MakeSpring(0, ApplyProgress)

function Menu.Open()
	if Menu.IsOpen then return end
	Menu.IsOpen = true
	Tween(Watermark, 0.25, { BackgroundTransparency = WM_FILL_ACTIVE })
	Tween(WmStroke, 0.25, { Transparency = WM_STROKE_ACTIVE })
	ProgSpring.To(1, 0.5, 0.86)
end
function Menu.Close()
	if not Menu.IsOpen then return end
	Menu.IsOpen = false
	CloseAllMinis(nil)
	Tween(Watermark, 0.25, { BackgroundTransparency = WM_FILL_IDLE })
	Tween(WmStroke, 0.25, { Transparency = WM_STROKE_IDLE })
	ProgSpring.To(0, 0.42, 1)
end
function Menu.Toggle() if Menu.IsOpen then Menu.Close() else Menu.Open() end end
Connect(Hit.MouseButton1Click, Menu.Toggle)

function Menu.Start(firstPage)
	if firstPage then Menu.ShowPage(firstPage) end
	Menu.Open()
end

function Menu.Destroy()
	for _, c in ipairs(Menu.Connections) do pcall(function() c:Disconnect() end) end
	table.clear(Menu.Connections)
	ARUnbind()
	BH.Enabled = false
	HB.Enabled = false
	RestoreAllHeads()
	RestoreAllHitboxes()
	if Menu.Modules and Menu.Modules.Chams and Menu.Modules.Chams.Destroy then
		pcall(Menu.Modules.Chams.Destroy)
	end
	pcall(function() ProgSpring.Stop() end)
	if Blur then pcall(function() Blur:Destroy() end) Blur = nil end
	pcall(function() Gui:Destroy() end)
	pcall(function() FloatingGui:Destroy() end)
	if _G.GlassMenu == Menu then _G.GlassMenu = nil end
end

Menu.Gui = Gui
Menu.Util = { New = New, Corner = Corner, Round = Round, Tween = Tween, Connect = Connect, Press = Press }

----------------------------------------------------------------
-- PAGES & MODULES (4 core modules + 2 Settings floating pills)
----------------------------------------------------------------
local Modules = Menu.AddPage("Modules")
local SettingsPage = Menu.AddPage("Settings")

ARToggle = Modules:AddExpandable("Aspect Ratio", false, function(on)
	AR.Enabled = on
	if on then ARBind() end
end, "Screen aspect ratio", function(row) AspectMini.Open(row) end)

BHToggle = Modules:AddExpandable("Big head", false, function(on)
	BH.Enabled = on
	if not on then RestoreAllHeads() end
	if BigHeadPill then BigHeadPill.Refresh() end
end, "Enemy heads - 1x", function(row) BigHeadMini.Open(row) end)

HBToggle = Modules:AddExpandable("Hit box", false, function(on)
	HB.Enabled = on
	if not on then RestoreAllHitboxes() end
	if HitboxPill then HitboxPill.Refresh() end
end, "Enemy hitbox - 1", function(row) HitBoxMini.Open(row) end)

local ChamsToggle
local boundChams
ChamsToggle = Modules:AddExpandable("Chams", false, function(on)
	if boundChams and boundChams.SetEnabled then
		boundChams.SetEnabled(on)
	end
end, "White outline - Gray fill")

function Menu.BindChams(api)
	boundChams = api
	Menu.Modules.Chams = api
	if api and ChamsToggle and ChamsToggle:Get() and api.SetEnabled then
		api.SetEnabled(true)
	end
end

HitboxPill = CreateFloatingPill("HitboxPill", "Hitbox", UDim2.fromOffset(24, 220), function()
	if HBToggle then
		HBToggle:Set(not HBToggle:Get())
	end
end, function()
	return HB.Enabled
end)

BigHeadPill = CreateFloatingPill("BigHeadPill", "Big head", UDim2.fromOffset(24, 266), function()
	if BHToggle then
		BHToggle:Set(not BHToggle:Get())
	end
end, function()
	return BH.Enabled
end)

SettingsPage:AddFloatingRow("Hit box", false, function(on)
	HitboxPill.SetVisible(on)
end, function(locked)
	HitboxPill.SetLocked(locked)
end)

SettingsPage:AddFloatingRow("Big head", false, function(on)
	BigHeadPill.SetVisible(on)
end, function(locked)
	BigHeadPill.SetLocked(locked)
end)

Menu.Start("Modules")
print("[GlassMenu] core loaded v" .. Menu.Version)
return Menu
