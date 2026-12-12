-- Dar3x Client | part1_core.lua (v1.2.0 Glass + Feature Drawers & Sliders)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

if _G.Dar3xClient and _G.Dar3xClient.Destroy then
	pcall(_G.Dar3xClient.Destroy)
end

local Dar3x = {
	Version = "1.2.0",
	Flags = {},
	Values = {},
	Tabs = {},
	Connections = {},
	IsOpen = false,
	ThemeName = "Mono",
}
_G.Dar3xClient = Dar3x

----------------------------------------------------------------
-- Хранилище (Dar3x/*.json)
----------------------------------------------------------------
local STORE_DIR = "Dar3x"

local Store = { Pending = {}, Scheduled = false }
Dar3x.Store = Store

function Store.Available()
	return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
end

function Store.Read(name)
	if not Store.Available() then
		return nil
	end
	local ok, data = pcall(function()
		local path = STORE_DIR .. "/" .. name .. ".json"
		if not isfile(path) then
			return nil
		end
		return HttpService:JSONDecode(readfile(path))
	end)
	if ok then
		return data
	end
	return nil
end

local function FlushStore()
	Store.Scheduled = false
	for n, t in pairs(Store.Pending) do
		Store.Pending[n] = nil
		pcall(function()
			if makefolder and isfolder and not isfolder(STORE_DIR) then
				makefolder(STORE_DIR)
			end
			writefile(STORE_DIR .. "/" .. n .. ".json", HttpService:JSONEncode(t))
		end)
	end
end
Store.Flush = FlushStore

function Store.Write(name, tbl)
	if not Store.Available() then
		return
	end
	Store.Pending[name] = tbl
	if not Store.Scheduled then
		Store.Scheduled = true
		task.delay(1, FlushStore)
	end
end

local Saved = Store.Read("settings")
if type(Saved) ~= "table" then
	Saved = {}
end
if type(Saved.flags) ~= "table" then
	Saved.flags = {}
end
if type(Saved.values) ~= "table" then
	Saved.values = {}
end
Dar3x.Values = Saved.values

local savedTriggerMode = (Saved.menuTriggerMode == "water mark") and "water mark" or "ios strip"
local savedTriggerOn = (type(Saved.menuTriggerEnabled) == "boolean") and Saved.menuTriggerEnabled or true
Saved.flags["Settings.iOS Strip"] = savedTriggerOn and (savedTriggerMode == "ios strip")
Saved.flags["Settings.Water mark"] = savedTriggerOn and (savedTriggerMode == "water mark")

function Dar3x.SaveSettings()
	Store.Write("settings", {
		flags = Dar3x.Flags,
		values = Dar3x.Values,
		theme = Dar3x.ThemeName,
		menuTriggerMode = Dar3x.MenuTriggerMode or "ios strip",
		menuTriggerEnabled = Dar3x.MenuTriggerEnabled ~= false,
	})
end

----------------------------------------------------------------
-- Иконки и темы (Glassmorphism в Mono)
----------------------------------------------------------------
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
		Star = C(40, 40, 52),
	},
	BlackPurple = {
		Bg = C(16, 14, 28), BgT = 0.08,
		Glow1 = C(110, 90, 230), Glow2 = C(70, 50, 160),
		Row = C(34, 30, 54), Text = C(238, 236, 250), Muted = C(140, 136, 170),
		Off = C(56, 52, 80), Accent = C(124, 104, 238), AccentSoft = C(176, 156, 255),
		DockBg = C(20, 18, 34), DockStroke = C(90, 82, 150), DockSel = C(124, 104, 238),
		IconOn = C(255, 255, 255), IconOff = C(150, 150, 175),
		Star = C(176, 156, 255),
	},
	WhitePurple = {
		Bg = C(250, 248, 255), BgT = 0.12,
		Glow1 = C(255, 255, 255), Glow2 = C(206, 194, 250),
		Row = C(240, 236, 252), Text = C(30, 24, 52), Muted = C(125, 118, 160),
		Off = C(212, 206, 232), Accent = C(124, 104, 238), AccentSoft = C(150, 130, 255),
		DockBg = C(255, 255, 255), DockStroke = C(206, 198, 240), DockSel = C(124, 104, 238),
		IconOn = C(255, 255, 255), IconOff = C(150, 146, 180),
		Star = C(110, 92, 215),
	},
}

local Theme = {
	Font = Enum.Font.GothamMedium,
	FontBold = Enum.Font.GothamBold,
}
local startTheme = (type(Saved.theme) == "string" and Themes[Saved.theme]) and Saved.theme or "Mono"
Dar3x.ThemeName = startTheme
for k, v in pairs(Themes[startTheme]) do
	Theme[k] = v
end
Dar3x.Theme = Theme

local function IsMonoGlass()
	return Dar3x.ThemeName == "Mono"
end

local WIN_W, WIN_H = 600, 316
local WIN_RADIUS = 28
local ROW_H = 46
local PAGE_SLIDE = 26
local WAVE_TIME = 0.8

local Quint = Enum.EasingStyle.Quint
local Back = Enum.EasingStyle.Back

----------------------------------------------------------------
-- Утилиты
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
	table.insert(Dar3x.Connections, c)
	return c
end

local function ImgId(id)
	return "rbxassetid://" .. tostring(id)
end

local Painters = {}
local function Paint(inst, fn, snap, late)
	if snap then
		fn(Theme)
	else
		for k, v in pairs(fn(Theme)) do
			inst[k] = v
		end
	end
	table.insert(Painters, { inst = inst, fn = fn, snap = snap, late = late })
end

local function Icon(parent, id, size)
	local img = New("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = size,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Image = ImgId(id),
		ImageColor3 = Theme.IconOff,
		ScaleType = Enum.ScaleType.Fit,
		Parent = parent,
	}, { Round() })
	return img
end

local function SnakeBorder(frame, thickness, duration)
	local stroke = New("UIStroke", {
		Thickness = thickness or 2,
		Color = Color3.new(1, 1, 1),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = frame,
	})
	local grad = New("UIGradient", {
		Color = ColorSequence.new(Theme.AccentSoft),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.45, 1),
			NumberSequenceKeypoint.new(0.8, 0.2),
			NumberSequenceKeypoint.new(0.95, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = stroke,
	})
	TweenService:Create(
		grad,
		TweenInfo.new(duration or 3, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1),
		{ Rotation = 360 }
	):Play()
	return stroke
end

local function Press(hit, visual)
	local sc = visual:FindFirstChildOfClass("UIScale") or New("UIScale", { Parent = visual })
	Connect(hit.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			Tween(sc, 0.12, { Scale = 0.95 }, Enum.EasingStyle.Quad)
		end
	end)
	Connect(hit.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			Tween(sc, 0.35, { Scale = 1 }, Back)
		end
	end)
end

----------------------------------------------------------------
-- Плавное появление/скрытие страниц
----------------------------------------------------------------
local Tok = setmetatable({}, { __mode = "k" })

local function ShowHolder(h, dir, base)
	base = base or UDim2.new()
	Tok[h] = (Tok[h] or 0) + 1
	h.Visible = true
	h.GroupTransparency = 1
	h.Position = base + UDim2.fromOffset(dir * PAGE_SLIDE, 0)
	Tween(h, 0.45, { GroupTransparency = 0, Position = base }, Quint)
end

local function HideHolder(h, dir, base)
	base = base or UDim2.new()
	Tok[h] = (Tok[h] or 0) + 1
	local tok = Tok[h]
	Tween(h, 0.22, {
		GroupTransparency = 1,
		Position = base + UDim2.fromOffset(-dir * PAGE_SLIDE, 0),
	}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.24, function()
		if Tok[h] == tok then
			h.Visible = false
		end
	end)
end

----------------------------------------------------------------
-- GUI: корень, окно и Glassmorphism для Mono
----------------------------------------------------------------
local Gui = New("ScreenGui", {
	Name = "Dar3xClient",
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
local UIScale = New("UIScale", { Parent = Scaler })

local function Fit()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local s = math.clamp(math.min(vp.X * 0.92 / WIN_W, vp.Y * 0.76 / WIN_H), 0.5, 1)
	UIScale.Scale = s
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
local ZoomScale = New("UIScale", { Scale = 0.1, Parent = Shell })

local WindowCorner = Corner(WIN_RADIUS)
local Window = New("CanvasGroup", {
	Name = "Window",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Parent = Shell,
}, { WindowCorner })

local GlassBorder = New("UIStroke", {
	Thickness = 1.25,
	Color = C(255, 255, 255),
	Transparency = IsMonoGlass() and 0.35 or 1,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Parent = Window,
})
Paint(GlassBorder, function()
	return { Transparency = IsMonoGlass() and 0.35 or 1 }
end)

local Bg = New("Frame", {
	Name = "Bg",
	Size = UDim2.fromScale(1, 1),
	BorderSizePixel = 0,
	Parent = Window,
})
Paint(Bg, function(T)
	return { BackgroundColor3 = T.Bg, BackgroundTransparency = T.BgT }
end, false, true)

local GlassFrost = New("Frame", {
	Name = "GlassFrost",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = C(255, 255, 255),
	BackgroundTransparency = IsMonoGlass() and 0.84 or 1,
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
Paint(GlassFrost, function()
	return { BackgroundTransparency = IsMonoGlass() and 0.84 or 1 }
end)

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

local GlowTop = New("Frame", {
	Name = "GlowTop",
	Size = UDim2.fromScale(1, 1),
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
Paint(GlowTop, function(T)
	return { BackgroundColor3 = T.Glow1 }
end, false, true)

local GlowBottom = New("Frame", {
	Name = "GlowBottom",
	Size = UDim2.fromScale(1, 1),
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
Paint(GlowBottom, function(T)
	return { BackgroundColor3 = T.Glow2 }
end, false, true)

local WaveHost = New("Frame", {
	Name = "WaveHost",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Parent = Window,
})

----------------------------------------------------------------
-- ЗВЁЗДНОЕ ПОЛЕ
----------------------------------------------------------------
local StarField = New("Frame", {
	Name = "StarField",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	Parent = Window,
})

local STAR_COUNT = 26
local LINK_DIST = 75
local LINK_SQ = LINK_DIST * LINK_DIST
local LINE_POOL = 50
local STEP = 1 / 30
local stars, lines = {}, {}
local prevUsed = 0
local acc = 0

for i = 1, LINE_POOL do
	lines[i] = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(1, 1),
		Visible = false,
		Parent = StarField,
	})
end

for i = 1, STAR_COUNT do
	local size = math.random(2, 4)
	local dot = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 0.15 + math.random() * 0.3,
		BorderSizePixel = 0,
		Parent = StarField,
	}, { Round() })
	stars[i] = {
		frame = dot,
		x = math.random(),
		y = math.random(),
		vx = (math.random() - 0.5) * 0.06,
		vy = (math.random() - 0.5) * 0.06,
		px = 0,
		py = 0,
	}
end

Paint(StarField, function(T)
	for _, s in ipairs(stars) do
		s.frame.BackgroundColor3 = T.Star
	end
	for _, ln in ipairs(lines) do
		ln.BackgroundColor3 = T.Star
	end
end, true)

local function UpdateStars(dt)
	local W, H = StarField.AbsoluteSize.X, StarField.AbsoluteSize.Y
	if W < 2 or H < 2 then
		return
	end

	local n = #stars
	for i = 1, n do
		local s = stars[i]
		s.x += s.vx * dt
		s.y += s.vy * dt
		if s.x < 0.04 then
			s.x = 0.04
			s.vx = math.abs(s.vx)
		elseif s.x > 0.96 then
			s.x = 0.96
			s.vx = -math.abs(s.vx)
		end
		if s.y < 0.06 then
			s.y = 0.06
			s.vy = math.abs(s.vy)
		elseif s.y > 0.94 then
			s.y = 0.94
			s.vy = -math.abs(s.vy)
		end
		s.px = s.x * W
		s.py = s.y * H
		s.frame.Position = UDim2.fromOffset(s.px, s.py)
	end

	local used = 0
	for i = 1, n - 1 do
		local a = stars[i]
		local ax, ay = a.px, a.py
		for j = i + 1, n do
			local b = stars[j]
			local dx, dy = ax - b.px, ay - b.py
			local d2 = dx * dx + dy * dy
			if d2 < LINK_SQ and used < LINE_POOL then
				used += 1
				local d = math.sqrt(d2)
				local ln = lines[used]
				ln.Position = UDim2.fromOffset((ax + b.px) * 0.5, (ay + b.py) * 0.5)
				ln.Size = UDim2.fromOffset(d, 1)
				ln.Rotation = math.deg(math.atan2(dy, dx))
				ln.BackgroundTransparency = 0.15 + (d / LINK_DIST) * 0.85
				if not ln.Visible then
					ln.Visible = true
				end
			end
		end
	end
	for k = used + 1, prevUsed do
		lines[k].Visible = false
	end
	prevUsed = used
end

Connect(RunService.RenderStepped, function(dt)
	if not Root.Visible or Dar3x.Flags["Settings.Starfield"] == false then
		acc = 0
		return
	end
	acc += dt
	if acc < STEP then
		return
	end
	local step = acc
	acc = 0
	UpdateStars(step)
end)

local OutlineCorner = Corner(WIN_RADIUS)
local Outline = New("Frame", {
	Name = "Outline",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Parent = Shell,
}, { OutlineCorner })
local OutlineStroke = SnakeBorder(Outline, 2, 3.2)
OutlineStroke.Transparency = 1
local SnakeGrad = OutlineStroke:FindFirstChildOfClass("UIGradient")
Paint(Outline, function(T)
	SnakeGrad.Color = ColorSequence.new(T.AccentSoft)
end, true)

----------------------------------------------------------------
-- Шапка, контент, док + Вложенное Glass-меню функции
----------------------------------------------------------------
local ContentLayer = New("CanvasGroup", {
	Name = "ContentLayer",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Parent = Window,
})

local Header = New("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 48),
	BackgroundTransparency = 1,
	Parent = ContentLayer,
})

local TabBar = New("CanvasGroup", {
	Name = "TabBar",
	Position = UDim2.fromOffset(24, 0),
	Size = UDim2.new(1, -48, 1, 0),
	BackgroundTransparency = 1,
	Parent = Header,
}, {
	New("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local TabBarBase = TabBar.Position

local Content = New("Frame", {
	Name = "Content",
	Position = UDim2.fromOffset(24, 54),
	Size = UDim2.new(1, -48, 1, -120),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	Parent = ContentLayer,
})

-- Стилизованное Glassmorphism мини-меню настроек конкретной функции (открывается при клике по плашке)
local DrawerOverlay = New("CanvasGroup", {
	Name = "FeatureDrawerOverlay",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 24, 0, 0),
	Size = UDim2.new(0.66, 0, 1, 0),
	BackgroundTransparency = IsMonoGlass() and 0.22 or 0.1,
	GroupTransparency = 1,
	Visible = false,
	ZIndex = 35,
	Parent = ContentLayer,
}, {
	Corner(22),
	New("UIStroke", {
		Color = C(255, 255, 255),
		Thickness = 1.2,
		Transparency = 0.45,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}),
})
Paint(DrawerOverlay, function(T)
	return {
		BackgroundColor3 = T.Bg,
		BackgroundTransparency = IsMonoGlass() and 0.22 or 0.1,
	}
end)

local DrawerHeader = New("Frame", {
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	ZIndex = 36,
	Parent = DrawerOverlay,
})

local DrawerTitle = New("TextLabel", {
	Position = UDim2.fromOffset(14, 0),
	Size = UDim2.new(1, -76, 1, 0),
	BackgroundTransparency = 1,
	Text = "Настройки",
	Font = Theme.FontBold,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 36,
	Parent = DrawerHeader,
})
Paint(DrawerTitle, function(T)
	return { TextColor3 = T.Text }
end)

local DrawerCloseBtn = New("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -10, 0.5, 0),
	Size = UDim2.fromOffset(54, 26),
	BorderSizePixel = 0,
	Text = "Назад",
	Font = Theme.FontBold,
	TextSize = 11,
	AutoButtonColor = false,
	ZIndex = 37,
	Parent = DrawerHeader,
}, { Corner(10) })
Paint(DrawerCloseBtn, function(T)
	return { BackgroundColor3 = T.Accent, TextColor3 = T.IconOn }
end)
Press(DrawerCloseBtn, DrawerCloseBtn)

local DrawerBody = New("ScrollingFrame", {
	Position = UDim2.fromOffset(10, 42),
	Size = UDim2.new(1, -20, 1, -50),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 2,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ZIndex = 36,
	Parent = DrawerOverlay,
}, {
	New("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
Paint(DrawerBody, function(T)
	return { ScrollBarImageColor3 = T.Accent }
end)

local drawerToken = 0
local function CloseFeatureDrawer()
	if not DrawerOverlay.Visible then
		return
	end
	drawerToken += 1
	local tok = drawerToken
	Tween(DrawerOverlay, 0.24, {
		GroupTransparency = 1,
		Position = UDim2.new(1, 28, 0, 0),
	}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.26, function()
		if drawerToken == tok then
			DrawerOverlay.Visible = false
		end
	end)
end

Connect(DrawerCloseBtn.MouseButton1Click, CloseFeatureDrawer)

local function OpenFeatureDrawer(titleText, buildFn)
	drawerToken += 1
	for _, child in ipairs(DrawerBody:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	DrawerTitle.Text = titleText .. " • Настройки"
	if type(buildFn) == "function" then
		buildFn(DrawerBody)
	end
	DrawerOverlay.Visible = true
	DrawerOverlay.GroupTransparency = 1
	DrawerOverlay.Position = UDim2.new(1, 32, 0, 0)
	Tween(DrawerOverlay, 0.36, {
		GroupTransparency = 0,
		Position = UDim2.new(1, -6, 0, 0),
	}, Quint)
end

Dar3x.OpenFeatureDrawer = OpenFeatureDrawer
Dar3x.CloseFeatureDrawer = CloseFeatureDrawer

local function NewHolder(parent)
	return New("CanvasGroup", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Visible = false,
		Parent = parent,
	})
end

local function NewScroll(parent, grid)
	local layout
	if grid then
		layout = New("UIGridLayout", {
			CellSize = UDim2.new(0.5, -4, 0, ROW_H),
			CellPadding = UDim2.fromOffset(8, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
	else
		layout = New("UIListLayout", {
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
	end
	local scroll = New("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = parent,
	}, {
		layout,
		New("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8) }),
	})
	Paint(scroll, function(T)
		return { ScrollBarImageColor3 = T.Accent }
	end)
	return scroll
end

local SLOT = 56
local DockStroke = New("UIStroke", { Thickness = 1, Transparency = 0.3 })
local Dock = New("Frame", {
	Name = "Dock",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.fromOffset(SLOT * 2, 52),
	ZIndex = 10,
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
	Parent = ContentLayer,
}, { Corner(26), DockStroke })
Paint(Dock, function(T)
	return {
		BackgroundColor3 = T.DockBg,
		BackgroundTransparency = IsMonoGlass() and 0.36 or 0.25,
	}
end)
Paint(DockStroke, function(T)
	return {
		Color = T.DockStroke,
		Transparency = IsMonoGlass() and 0.35 or 0.3,
	}
end)

local DockHighlight = New("Frame", {
	Position = UDim2.fromOffset(7, 5),
	Size = UDim2.fromOffset(42, 42),
	BorderSizePixel = 0,
	Parent = Dock,
}, { Round() })
Paint(DockHighlight, function(T)
	return { BackgroundColor3 = T.DockSel }
end)

local CurrentPage
local DockButtons = {}
local function DockButton(name, slot, iconId, page)
	local b = New("TextButton", {
		Position = UDim2.fromOffset((slot - 1) * SLOT, 0),
		Size = UDim2.fromOffset(SLOT, 52),
		BackgroundTransparency = 1,
		Text = "",
		Parent = Dock,
	})
	local img = Icon(b, iconId, UDim2.fromOffset(34, 34))
	Press(b, img)
	Paint(img, function(T)
		return { ImageColor3 = (CurrentPage == name) and T.IconOn or T.IconOff }
	end)
	DockButtons[name] = { Button = b, Icon = img, X = (slot - 1) * SLOT + 7, Page = page }
	return b
end

local PageOrder = {}
local PageCount = 0
local PageListeners = {}

function Dar3x.ShowPage(name)
	if name == CurrentPage or not PageOrder[name] then
		return
	end
	CloseFeatureDrawer()
	local old = CurrentPage
	CurrentPage = name
	local dir = (PageOrder[name] > (old and PageOrder[old] or 0)) and 1 or -1

	for n, d in pairs(DockButtons) do
		local on = n == name
		Tween(d.Icon, 0.25, { ImageColor3 = on and Theme.IconOn or Theme.IconOff })
		if on then
			Tween(DockHighlight, 0.45, { Position = UDim2.fromOffset(d.X, 5) }, Back)
			ShowHolder(d.Page, dir)
		elseif n == old then
			HideHolder(d.Page, dir)
		end
	end

	if name == "Modules" then
		ShowHolder(TabBar, 0, TabBarBase)
	elseif old then
		HideHolder(TabBar, 0, TabBarBase)
	end

	for _, fn in ipairs(PageListeners) do
		task.spawn(fn, name, old)
	end
end

function Dar3x.OnPage(fn)
	table.insert(PageListeners, fn)
end

function Dar3x.GetPage()
	return CurrentPage
end

function Dar3x.AddPage(name, iconId, opts)
	opts = opts or {}
	PageCount += 1
	local holder = NewHolder(opts.Full and ContentLayer or Content)
	PageOrder[name] = PageCount
	Dock.Size = UDim2.fromOffset(SLOT * PageCount, 52)
	local b = DockButton(name, PageCount, iconId, holder)
	Connect(b.MouseButton1Click, function()
		Dar3x.ShowPage(name)
	end)
	return holder
end

function Dar3x.SetBadge(name, text)
	local d = DockButtons[name]
	if not d then
		return
	end
	if not d.Badge then
		local badge = New("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -3, 0, 1),
			Size = UDim2.fromOffset(28, 16),
			BackgroundColor3 = C(46, 204, 113),
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 3,
			Parent = d.Button,
		}, { Round() })
		d.BadgeLabel = New("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Theme.FontBold,
			TextSize = 11,
			TextColor3 = Color3.new(1, 1, 1),
			Text = "",
			Parent = badge,
		})
		d.BadgeScale = New("UIScale", { Scale = 1, Parent = badge })
		d.Badge = badge
	end
	if text then
		d.BadgeLabel.Text = text
		if not d.Badge.Visible then
			d.Badge.Visible = true
			d.BadgeScale.Scale = 0.4
			Tween(d.BadgeScale, 0.4, { Scale = 1 }, Back)
		end
	else
		d.Badge.Visible = false
	end
end

local ModulesPage = Dar3x.AddPage("Modules", ICONS.Modules)
local SettingsPage = Dar3x.AddPage("Settings", ICONS.Settings)
local SettingsScroll = NewScroll(SettingsPage, true)

----------------------------------------------------------------
-- Секции: переключатели, плашки с меню, слайдеры, кнопки, темы
----------------------------------------------------------------
local Section = {}
Section.__index = Section
Dar3x.Section = Section

local function Row(section, height)
	section.Count = (section.Count or 0) + 1
	local glass = IsMonoGlass()
	local row = New("Frame", {
		Size = UDim2.new(1, 0, 0, height or ROW_H),
		BackgroundTransparency = glass and 0.62 or 0.55,
		BorderSizePixel = 0,
		LayoutOrder = section.Count,
		Parent = section.Page,
	}, { Corner(18) })
	Paint(row, function(T)
		return {
			BackgroundColor3 = T.Row,
			BackgroundTransparency = IsMonoGlass() and 0.62 or 0.55,
		}
	end)
	local rStroke = New("UIStroke", {
		Color = C(255, 255, 255),
		Thickness = 1,
		Transparency = glass and 0.52 or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = row,
	})
	Paint(rStroke, function()
		return { Transparency = IsMonoGlass() and 0.52 or 1 }
	end)
	return row
end

local function RowLabels(row, text, desc, rightPad)
	rightPad = rightPad or -84
	local title = New("TextLabel", {
		Position = UDim2.fromOffset(14, desc and 6 or 0),
		Size = UDim2.new(1, rightPad, 0, desc and 19 or ROW_H),
		BackgroundTransparency = 1,
		Text = text,
		Font = Theme.Font,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	if desc then
		local d = New("TextLabel", {
			Position = UDim2.fromOffset(14, 25),
			Size = UDim2.new(1, rightPad, 0, 14),
			BackgroundTransparency = 1,
			Text = desc,
			Font = Theme.Font,
			TextSize = 10,
			TextTransparency = 0.2,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		Paint(d, function(T)
			return { TextColor3 = T.Muted }
		end)
	end
	return title
end

local function CreateSwitch(parent, initialState, zBase)
	zBase = zBase or 6
	local track = New("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(36, 20),
		BorderSizePixel = 0,
		ZIndex = zBase,
		Parent = parent,
	}, { Corner(10) })
	Paint(track, function(T)
		return { BackgroundColor3 = initialState and T.Accent or T.Off }
	end)

	local knob = New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = initialState and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = zBase + 1,
		Parent = track,
	}, { Corner(8) })

	local hit = New("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.fromOffset(48, 38),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = zBase + 2,
		Parent = parent,
	})
	Press(hit, track)

	return track, knob, hit
end

function Section:AddToggle(name, default, callback, desc, guard)
	local key = self.Name .. "." .. name
	if type(Saved.flags[key]) == "boolean" then
		default = Saved.flags[key]
	end
	local state = default and true or false
	Dar3x.Flags[key] = state

	local row = Row(self)
	local title = RowLabels(row, name, desc)
	Paint(title, function(T)
		return { TextColor3 = state and T.Text or T.Muted }
	end)

	local track, knob, hit = CreateSwitch(row, state, 6)

	local obj = {}
	function obj:Set(v, silent)
		state = v and true or false
		Dar3x.Flags[key] = state
		Dar3x.SaveSettings()
		Tween(track, 0.25, { BackgroundColor3 = state and Theme.Accent or Theme.Off })
		Tween(knob, 0.35, {
			Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
		}, Back)
		Tween(title, 0.25, { TextColor3 = state and Theme.Text or Theme.Muted })
		Tween(row, 0.25, { BackgroundTransparency = state and 0.3 or (IsMonoGlass() and 0.62 or 0.55) })
		if callback and not silent then
			task.spawn(function()
				local ok, err = pcall(callback, state)
				if not ok then
					warn("[Dar3x] " .. key .. ": " .. tostring(err))
				end
			end)
		end
	end
	function obj:Get()
		return state
	end

	Connect(hit.MouseButton1Click, function()
		local want = not state
		if want and guard then
			local ok, message = guard(want)
			if not ok then
				Dar3x.ShowError(message or "404")
				return
			end
		end
		obj:Set(want)
	end)
	if state then
		row.BackgroundTransparency = 0.3
		if callback then
			task.spawn(function()
				pcall(callback, state)
			end)
		end
	end
	return obj
end

-- Плашка функции: тумблер вкл/выкл справа, а нажатие по остальной части плашки открывает мини-меню настроек
function Section:AddFeatureRow(name, opts)
	opts = opts or {}
	local defaultState = opts.Default and true or false
	local desc = opts.Desc or "Нажми на плашку для настроек"
	local onToggle = opts.OnToggle
	local buildSettings = opts.BuildSettings

	local key = self.Name .. "." .. name
	if type(Saved.flags[key]) == "boolean" then
		defaultState = Saved.flags[key]
	end
	local state = defaultState
	Dar3x.Flags[key] = state

	local row = Row(self)
	row.ClipsDescendants = true

	local title = RowLabels(row, name, desc, -96)
	Paint(title, function(T)
		return { TextColor3 = state and T.Text or T.Muted }
	end)

	local gearHint = New("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -54, 0.5, 0),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1,
		Text = "›",
		Font = Theme.FontBold,
		TextSize = 18,
		ZIndex = 5,
		Parent = row,
	})
	Paint(gearHint, function(T)
		return { TextColor3 = T.AccentSoft }
	end)

	local track, knob, hitSwitch = CreateSwitch(row, state, 8)

	-- Кнопка по всей плашке кроме зоны тумблера (справа 54px)
	local hitCard = New("TextButton", {
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -54, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 6,
		Parent = row,
	})
	Press(hitCard, row)

	local api = {}
	function api:Set(v, silent)
		state = v and true or false
		Dar3x.Flags[key] = state
		Dar3x.SaveSettings()
		Tween(track, 0.25, { BackgroundColor3 = state and Theme.Accent or Theme.Off })
		Tween(knob, 0.35, {
			Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
		}, Back)
		Tween(title, 0.25, { TextColor3 = state and Theme.Text or Theme.Muted })
		Tween(row, 0.25, { BackgroundTransparency = state and 0.3 or (IsMonoGlass() and 0.62 or 0.55) })
		if onToggle and not silent then
			task.spawn(function()
				local ok, err = pcall(onToggle, state)
				if not ok then
					warn("[Dar3x] " .. key .. ": " .. tostring(err))
				end
			end)
		end
	end
	function api:Get()
		return state
	end
	function api:OpenDrawer()
		OpenFeatureDrawer(name, buildSettings)
	end

	Connect(hitSwitch.MouseButton1Click, function()
		api:Set(not state)
	end)

	Connect(hitCard.MouseButton1Click, function()
		OpenFeatureDrawer(name, buildSettings)
	end)

	if state then
		row.BackgroundTransparency = 0.3
		if onToggle then
			task.spawn(function()
				pcall(onToggle, state)
			end)
		end
	end

	return api
end

-- Интерактивный слайдер (в т.ч. диапазон 1..30) для вложенного меню или секции
function Dar3x.CreateSlider(parent, labelText, minVal, maxVal, defaultVal, stepVal, onChanged, order)
	minVal = minVal or 1
	maxVal = maxVal or 30
	stepVal = stepVal or 1

	local storageKey = "Slider." .. labelText
	local current = defaultVal or minVal
	if type(Dar3x.Values[storageKey]) == "number" then
		current = Dar3x.Values[storageKey]
	end

	local function quantize(v)
		v = math.clamp(v, minVal, maxVal)
		local snapped = minVal + math.floor(((v - minVal) / stepVal) + 0.5) * stepVal
		return math.clamp(math.floor(snapped * 100 + 0.5) / 100, minVal, maxVal)
	end

	current = quantize(current)
	Dar3x.Values[storageKey] = current

	local card = New("Frame", {
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundTransparency = IsMonoGlass() and 0.58 or 0.45,
		BorderSizePixel = 0,
		LayoutOrder = order or 1,
		ZIndex = 37,
		Parent = parent,
	}, {
		Corner(14),
		New("UIStroke", {
			Color = C(255, 255, 255),
			Thickness = 1,
			Transparency = 0.55,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})
	Paint(card, function(T)
		return { BackgroundColor3 = T.Row }
	end)

	local lbl = New("TextLabel", {
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -84, 0, 18),
		BackgroundTransparency = 1,
		Text = labelText,
		Font = Theme.Font,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 38,
		Parent = card,
	})
	Paint(lbl, function(T)
		return { TextColor3 = T.Text }
	})

	local valBadge = New("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(62, 18),
		BackgroundTransparency = 1,
		Text = tostring(current) .. "x",
		Font = Theme.FontBold,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 38,
		Parent = card,
	})
	Paint(valBadge, function(T)
		return { TextColor3 = T.Accent }
	})

	local rail = New("Frame", {
		Position = UDim2.new(0, 12, 0, 36),
		Size = UDim2.new(1, -24, 0, 8),
		BorderSizePixel = 0,
		ZIndex = 38,
		Parent = card,
	}, { Round() })
	Paint(rail, function(T)
		return { BackgroundColor3 = T.Off }
	})

	local fill = New("Frame", {
		Size = UDim2.fromScale(0, 1),
		BorderSizePixel = 0,
		ZIndex = 39,
		Parent = rail,
	}, { Round() })
	Paint(fill, function(T)
		return { BackgroundColor3 = T.Accent }
	})

	local thumb = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 40,
		Parent = rail,
	}, {
		Round(),
		New("UIStroke", { Color = C(30, 30, 40), Thickness = 1.5 }),
	})

	local function applyVisual(val, fireCallback)
		current = quantize(val)
		Dar3x.Values[storageKey] = current
		local ratio = (maxVal > minVal) and ((current - minVal) / (maxVal - minVal)) or 0
		ratio = math.clamp(ratio, 0, 1)
		fill.Size = UDim2.fromScale(ratio, 1)
		thumb.Position = UDim2.fromScale(ratio, 0.5)
		valBadge.Text = string.format("%.1fx", current)
		if fireCallback and type(onChanged) == "function" then
			task.spawn(pcall, onChanged, current)
		end
	end

	applyVisual(current, true)

	local dragging = false
	local function updateFromPosX(posX)
		local absPos = rail.AbsolutePosition.X
		local absW = math.max(rail.AbsoluteSize.X, 1)
		local ratio = math.clamp((posX - absPos) / absW, 0, 1)
		local raw = minVal + ratio * (maxVal - minVal)
		applyVisual(raw, true)
		Dar3x.SaveSettings()
	end

	local hitArea = New("TextButton", {
		Position = UDim2.new(0, 6, 0, 24),
		Size = UDim2.new(1, -12, 0, 28),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 41,
		Parent = card,
	})

	Connect(hitArea.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			updateFromPosX(input.Position.X)
		end
	end)

	Connect(UserInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
			updateFromPosX(input.Position.X)
		end
	end)

	Connect(UserInputService.InputEnded, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = false
		end
	end)

	return {
		Get = function() return current end,
		Set = function(v) applyVisual(v, true) end,
	}
end

function Section:AddButton(name, callback, desc)
	local row = Row(self)
	local title = RowLabels(row, name, desc)
	Paint(title, function(T)
		return { TextColor3 = T.Text }
	end)
	local arrow = New("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 1,
		Text = ">",
		Font = Theme.FontBold,
		TextSize = 14,
		Parent = row,
	})
	Paint(arrow, function(T)
		return { TextColor3 = T.Accent }
	end)
	local hit = New("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		Parent = row,
	})
	Press(hit, row)
	Connect(hit.MouseButton1Click, function()
		Tween(row, 0.1, { BackgroundTransparency = 0.15 })
		task.delay(0.12, function()
			Tween(row, 0.3, { BackgroundTransparency = IsMonoGlass() and 0.62 or 0.55 })
		end)
		if callback then
			task.spawn(function()
				local ok, err = pcall(callback)
				if not ok then
					warn("[Dar3x] " .. name .. ": " .. tostring(err))
				end
			end)
		end
	end)
end

local ThemeListeners = {}
local SWATCHES = {
	{ "Mono", C(20, 20, 26), C(246, 246, 250) },
	{ "BlackPurple", C(14, 12, 24), C(124, 104, 238) },
	{ "WhitePurple", C(246, 246, 250), C(124, 104, 238) },
}

function Section:AddThemes()
	local row = Row(self)
	local title = RowLabels(row, "Color theme", "Цвет клиента")
	Paint(title, function(T)
		return { TextColor3 = T.Text }
	end)

	local holder = New("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(102, 28),
		BackgroundTransparency = 1,
		Parent = row,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local rings = {}
	for i, sw in ipairs(SWATCHES) do
		local name, colA, colB = sw[1], sw[2], sw[3]
		local btn = New("TextButton", {
			Size = UDim2.fromOffset(26, 26),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = i,
			Parent = holder,
		}, { Round() })

		local ring = New("UIStroke", {
			Thickness = 2,
			Transparency = (name == Dar3x.ThemeName) and 0 or 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = btn,
		})
		Paint(ring, function(T)
			return { Color = T.Accent }
		end)
		rings[name] = ring

		local disc = New("CanvasGroup", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = colA,
			BorderSizePixel = 0,
			Parent = btn,
		}, {
			Round(),
			New("UIStroke", {
				Color = C(120, 120, 135),
				Transparency = 0.55,
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
		})
		New("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.5, 1),
			BackgroundColor3 = colB,
			BorderSizePixel = 0,
			Parent = disc,
		})

		Press(btn, btn)
		Connect(btn.MouseButton1Click, function()
			Dar3x.SetTheme(name, btn.AbsolutePosition + btn.AbsoluteSize / 2)
		end)
	end

	table.insert(ThemeListeners, function()
		for n, r in pairs(rings) do
			Tween(r, 0.25, { Transparency = (n == Dar3x.ThemeName) and 0 or 1 })
		end
	end)
end

----------------------------------------------------------------
-- Вкладки
----------------------------------------------------------------
local ActiveTab

local function SelectTab(tab)
	if tab == ActiveTab then
		return
	end
	CloseFeatureDrawer()
	local old = ActiveTab
	ActiveTab = tab
	local dir = (not old or tab.Index > old.Index) and 1 or -1
	for _, t in ipairs(Dar3x.Tabs) do
		local on = t == tab
		Tween(t.Button, 0.25, { TextColor3 = on and Theme.Text or Theme.Muted })
		Tween(t.Underline, 0.4, {
			Size = on and UDim2.new(1, -20, 0, 2) or UDim2.new(0, 0, 0, 2),
			BackgroundTransparency = on and 0 or 1,
		}, Quint)
		if on then
			ShowHolder(t.Holder, dir)
		elseif t == old then
			HideHolder(t.Holder, dir)
		end
	end
end

function Dar3x.AddTab(name)
	local tab = setmetatable({ Name = name, Index = #Dar3x.Tabs + 1 }, Section)
	tab.Holder = NewHolder(ModulesPage)
	tab.Page = NewScroll(tab.Holder, true)
	tab.Button = New("TextButton", {
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = name,
		Font = Theme.Font,
		TextSize = 14,
		LayoutOrder = tab.Index,
		Parent = TabBar,
	}, {
		New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
	})
	Paint(tab.Button, function(T)
		return { TextColor3 = (ActiveTab == tab) and T.Text or T.Muted }
	end)
	Press(tab.Button, tab.Button)
	tab.Underline = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(0, 0, 0, 2),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = tab.Button,
	}, { Corner(1) })
	Paint(tab.Underline, function(T)
		return { BackgroundColor3 = T.AccentSoft }
	end)

	table.insert(Dar3x.Tabs, tab)
	Connect(tab.Button.MouseButton1Click, function()
		SelectTab(tab)
	end)
	if not ActiveTab then
		SelectTab(tab)
	end
	return tab
end

----------------------------------------------------------------
-- Смена темы: волна нового цвета от точки нажатия
----------------------------------------------------------------
local ThemeToken = 0

function Dar3x.SetTheme(name, origin)
	local T = Themes[name]
	if not T or name == Dar3x.ThemeName then
		return
	end
	Dar3x.ThemeName = name
	Dar3x.SaveSettings()
	ThemeToken += 1
	local token = ThemeToken
	for k, v in pairs(T) do
		Theme[k] = v
	end

	local sc = UIScale.Scale
	local winPos, winSize = Window.AbsolutePosition, Window.AbsoluteSize
	origin = origin or (winPos + winSize / 2)

	local maxR = 1
	local corners = {
		winPos,
		winPos + Vector2.new(winSize.X, 0),
		winPos + Vector2.new(0, winSize.Y),
		winPos + winSize,
	}
	for _, corner in ipairs(corners) do
		maxR = math.max(maxR, (corner - origin).Magnitude)
	end

	local lx, ly = (origin.X - winPos.X) / sc, (origin.Y - winPos.Y) / sc
	local full = (maxR / sc) * 2 + 8
	local function Wave(fillT)
		local c = New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(lx, ly),
			Size = UDim2.fromOffset(0, 0),
			BackgroundColor3 = T.Bg,
			BackgroundTransparency = fillT,
			BorderSizePixel = 0,
			Parent = WaveHost,
		}, { Round() })
		Tween(c, WAVE_TIME, { Size = UDim2.fromOffset(full, full) },
			Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(WAVE_TIME, function()
			Tween(c, 0.3, { BackgroundTransparency = 1 })
			task.delay(0.35, function()
				c:Destroy()
			end)
		end)
	end
	Wave(0.12)

	for _, e in ipairs(Painters) do
		local inst = e.inst
		local pos = inst:IsA("GuiObject") and inst or inst.Parent
		local delay = WAVE_TIME * 0.9
		if not e.late and pos and pos:IsA("GuiObject") then
			local center = pos.AbsolutePosition + pos.AbsoluteSize / 2
			local f = math.clamp((center - origin).Magnitude / maxR, 0, 1)
			delay = WAVE_TIME * (1 - math.sqrt(1 - f))
		end
		task.delay(delay, function()
			if token ~= ThemeToken or not inst.Parent then
				return
			end
			if e.snap then
				e.fn(Theme)
			else
				Tween(inst, 0.35, e.fn(Theme))
			end
		end)
	end

	for _, fn in ipairs(ThemeListeners) do
		fn()
	end
end

----------------------------------------------------------------
-- Настройки и общие ссылки
----------------------------------------------------------------
local Prog, ApplyProgress

local Settings = setmetatable({ Name = "Settings", Page = SettingsScroll }, Section)
Settings:AddThemes()
Settings:AddToggle("Background blur", true, function()
	if Prog and ApplyProgress then
		ApplyProgress(Prog.Value)
	end
end, "Размытие игры за меню")

Dar3x.Settings = Settings
Dar3x.Paint = Paint
Dar3x.Gui = Gui
Dar3x.ContentLayer = ContentLayer
Dar3x.Util = {
	New = New,
	Corner = Corner,
	Round = Round,
	Tween = Tween,
	Press = Press,
	Connect = Connect,
	Quint = Quint,
	Back = Back,
}

----------------------------------------------------------------
-- Мини-окно ошибки
----------------------------------------------------------------
local ERROR_ICON = "rbxassetid://106758343042574"
local ERR_TEXT_SIZE = 14
local ERR_ICON_SIZE = 18
local ErrToken = 0

local ErrFade = New("CanvasGroup", {
	Name = "ErrorPopup",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(200, 48),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Visible = false,
	Parent = Gui,
})
local ErrScale = New("UIScale", { Parent = ErrFade })
local ErrStroke = New("UIStroke", {
	Thickness = 1,
	Transparency = 0.3,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
})
local ErrPanel = New("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Parent = ErrFade,
}, { Corner(18), ErrStroke })
local ErrBox = New("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -16, 1, -16),
	BorderSizePixel = 0,
	Parent = ErrPanel,
}, { Corner(12) })
New("ImageLabel", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, 0),
	Size = UDim2.fromOffset(ERR_ICON_SIZE, ERR_ICON_SIZE),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0,
	BorderSizePixel = 0,
	Image = ERROR_ICON,
	ScaleType = Enum.ScaleType.Crop,
	Parent = ErrBox,
}, { Round() })
local ErrText = New("TextLabel", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12 + ERR_ICON_SIZE + 8, 0.5, 0),
	Size = UDim2.fromOffset(100, 20),
	BackgroundTransparency = 1,
	Font = Theme.FontBold,
	TextSize = ERR_TEXT_SIZE,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = ErrBox,
})

function Dar3x.ShowError(text)
	ErrToken += 1
	local token = ErrToken
	text = tostring(text)

	local tw = TextService:GetTextSize(text, ERR_TEXT_SIZE, Theme.FontBold, Vector2.new(420, 30)).X
	ErrText.Text = text
	ErrText.Size = UDim2.fromOffset(tw + 2, 20)
	ErrFade.Size = UDim2.fromOffset(12 + ERR_ICON_SIZE + 8 + tw + 14 + 16, 48)

	ErrPanel.BackgroundColor3 = Theme.Bg
	ErrStroke.Color = Theme.DockStroke
	ErrBox.BackgroundColor3 = Theme.Row
	ErrText.TextColor3 = Theme.Text

	ErrFade.Visible = true
	ErrFade.GroupTransparency = 1
	ErrScale.Scale = 0.88
	Tween(ErrFade, 0.3, { GroupTransparency = 0 }, Quint)
	Tween(ErrScale, 0.45, { Scale = 1 }, Back)

	task.delay(2.6, function()
		if token ~= ErrToken or not ErrFade.Parent then
			return
		end
		Tween(ErrFade, 0.25, { GroupTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Tween(ErrScale, 0.25, { Scale = 0.95 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.28, function()
			if token == ErrToken and ErrFade.Parent then
				ErrFade.Visible = false
			end
		end)
	end)
end

----------------------------------------------------------------
-- Полоска внизу (iOS-система)
----------------------------------------------------------------
local BAR_W, BAR_H = 175, 3
local BAR_IDLE, BAR_ACTIVE = 0.65, 0.35

local Bar = New("Frame", {
	Name = "ToggleBar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.fromOffset(BAR_W, BAR_H),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Parent = Gui,
}, { Round() })

local Hit = New("TextButton", {
	Name = "ToggleHit",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, 0),
	Size = UDim2.fromOffset(BAR_W + 40, 36),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
	Parent = Gui,
})
Tween(Bar, 0.8, { BackgroundTransparency = BAR_IDLE })

----------------------------------------------------------------
-- ЭКРАН ЧАСОВ
----------------------------------------------------------------
local USE_24H = false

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
				sp.v += a * h
				sp.x += sp.v * h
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

local UnlockVal = Instance.new("NumberValue")
local UnlockSpring = MakeSpring(0, function(x)
	UnlockVal.Value = x
end)

local LockLayer = New("CanvasGroup", {
	Name = "LockLayer",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Parent = Window,
})

local DW, CW, DH = 46, 18, 80
local TIME_TEXT = 70

local WEEKDAYS = { "Воскресенье", "Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота" }
local MONTHS = {
	"января", "февраля", "марта", "апреля", "мая", "июня",
	"июля", "августа", "сентября", "октября", "ноября", "декабря",
}

local DateLabel = New("TextLabel", {
	Name = "SmallText",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, -88),
	Size = UDim2.fromOffset(400, 24),
	BackgroundTransparency = 1,
	Font = Theme.Font,
	TextSize = 17,
	Text = "",
	Parent = LockLayer,
})

local TimeRow = New("Frame", {
	Name = "TimeRow",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, -20),
	Size = UDim2.fromOffset(0, DH),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	Parent = LockLayer,
}, {
	New("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local function MakeSlot(order)
	local frame = New("Frame", {
		Size = UDim2.fromOffset(DW, DH),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		LayoutOrder = order,
		Parent = TimeRow,
	})
	return { frame = frame, ch = nil, label = nil }
end

local function MakeDigit(ch)
	return New("TextLabel", {
		Name = "TimeText",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Theme.FontBold,
		TextSize = TIME_TEXT,
		Text = ch,
		TextColor3 = Theme.Text,
	})
end

local function SetSlot(slot, ch, animate)
	if slot.ch == ch then
		return
	end
	slot.ch = ch
	local old = slot.label
	local new = MakeDigit(ch)
	new.Parent = slot.frame
	slot.label = new
	if old then
		if animate then
			new.Position = UDim2.fromScale(0, 0.6)
			new.TextTransparency = 1
			Tween(new, 0.55, { Position = UDim2.new(), TextTransparency = 0 }, Quint)
			Tween(old, 0.4, { Position = UDim2.fromScale(0, -0.6), TextTransparency = 1 }, Quint)
			task.delay(0.6, function()
				old:Destroy()
			end)
		else
			old:Destroy()
		end
	end
end

local H1 = MakeSlot(1)
local H2 = MakeSlot(2)
local ColonLabel = New("TextLabel", {
	Name = "TimeText",
	Size = UDim2.fromOffset(CW, DH),
	BackgroundTransparency = 1,
	Font = Theme.FontBold,
	TextSize = TIME_TEXT,
	Text = ":",
	LayoutOrder = 3,
	Parent = TimeRow,
})
local M1 = MakeSlot(4)
local M2 = MakeSlot(5)

TweenService:Create(
	ColonLabel,
	TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ TextTransparency = 0.6 }
):Play()

local AmPmLabel = New("TextLabel", {
	Name = "SmallText",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0.5, 120, 0.5, -48),
	Size = UDim2.fromOffset(40, 22),
	BackgroundTransparency = 1,
	Font = Theme.FontBold,
	TextSize = 18,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Parent = LockLayer,
})

local PartLabel = New("TextLabel", {
	Name = "TimeText",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 46),
	Size = UDim2.fromOffset(300, 26),
	BackgroundTransparency = 1,
	Font = Theme.FontBold,
	TextSize = 20,
	Text = "",
	Parent = LockLayer,
})

local Hint = New("Frame", {
	Name = "Hint",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -22),
	Size = UDim2.fromOffset(220, 44),
	BackgroundTransparency = 1,
	Parent = LockLayer,
})
local HintBar = New("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.fromOffset(40, 4),
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	Parent = Hint,
}, { Round() })
New("TextLabel", {
	Name = "SmallText",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 16),
	Size = UDim2.fromOffset(220, 20),
	BackgroundTransparency = 1,
	Font = Theme.Font,
	TextSize = 13,
	Text = "Проведите вверх",
	Parent = Hint,
})
TweenService:Create(
	Hint,
	TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ Position = UDim2.new(0.5, 0, 1, -30) }
):Play()

Paint(LockLayer, function(T)
	for _, d in ipairs(LockLayer:GetDescendants()) do
		if d:IsA("TextLabel") then
			if d.Name == "TimeText" then
				d.TextColor3 = T.Text
			elseif d.Name == "SmallText" then
				d.TextColor3 = T.Muted
			end
		end
	end
	HintBar.BackgroundColor3 = T.Text
end, true)

local function PartOfDay(h)
	if h >= 5 and h <= 10 then
		return "Утро"
	elseif h >= 11 and h <= 13 then
		return "Обед"
	elseif h >= 14 and h <= 17 then
		return "День"
	elseif h >= 18 and h <= 22 then
		return "Вечер"
	end
	return "Ночь"
end

local lastKey
local function UpdateClock(animate)
	local y, mo, d, h, m
	local ok, lt = pcall(function()
		return DateTime.now():ToLocalTime()
	end)
	if ok and type(lt) == "table" then
		y, mo, d, h, m = lt.Year, lt.Month, lt.Day, lt.Hour, lt.Minute
	else
		local t = os.date("*t")
		y, mo, d, h, m = t.year, t.month, t.day, t.hour, t.min
	end

	local key = (((y * 12 + mo) * 31 + d) * 24 + h) * 60 + m
	if key == lastKey then
		return
	end
	lastKey = key

	local wday = os.date("*t", os.time({ year = y, month = mo, day = d, hour = 12 })).wday

	local hh, suffix
	if USE_24H then
		hh, suffix = string.format("%02d", h), ""
	else
		local h12 = h % 12
		if h12 == 0 then
			h12 = 12
		end
		hh, suffix = tostring(h12), (h >= 12) and "PM" or "AM"
	end
	local mm = string.format("%02d", m)

	local two = #hh == 2
	H1.frame.Visible = two
	if two then
		SetSlot(H1, hh:sub(1, 1), animate)
	end
	SetSlot(H2, hh:sub(#hh, #hh), animate)
	SetSlot(M1, mm:sub(1, 1), animate)
	SetSlot(M2, mm:sub(2, 2), animate)

	local rowW = (#hh + 2) * DW + CW
	AmPmLabel.Text = suffix
	AmPmLabel.Position = UDim2.new(0.5, rowW / 2 + 6, 0.5, -48)

	DateLabel.Text = WEEKDAYS[wday] .. ", " .. d .. " " .. MONTHS[mo]
	PartLabel.Text = PartOfDay(h)
end
UpdateClock(false)

local clockAcc = 0
Connect(RunService.Heartbeat, function(dt)
	if not LockLayer.Visible or not Root.Visible then
		return
	end
	clockAcc += dt
	if clockAcc < 0.5 then
		return
	end
	clockAcc = 0
	UpdateClock(true)
end)

local LockHit = New("TextButton", {
	Name = "LockHit",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
	Parent = LockLayer,
})

local lockDrag = nil
local UNLOCK_DIST = 140

Connect(LockHit.InputBegan, function(input)
	if input.UserInputType == Enum.UserInputType.Touch and not lockDrag then
		UnlockSpring.Stop()
		lockDrag = { startY = input.Position.Y, lastY = input.Position.Y, lastT = os.clock(), v = 0 }
	end
end)

Connect(UserInputService.InputChanged, function(input)
	if lockDrag and input.UserInputType == Enum.UserInputType.Touch then
		local y = input.Position.Y
		local now = os.clock()
		local dt = math.max(now - lockDrag.lastT, 1 / 120)
		lockDrag.v = lockDrag.v * 0.6 + ((lockDrag.lastY - y) / dt) * 0.4
		lockDrag.lastY, lockDrag.lastT = y, now
		UnlockSpring.Set(math.clamp((lockDrag.startY - y) / UNLOCK_DIST, 0, 1))
	end
end)

Connect(UserInputService.InputEnded, function(input)
	if lockDrag and input.UserInputType == Enum.UserInputType.Touch then
		local u, v = UnlockSpring.x, lockDrag.v
		lockDrag = nil
		if u > 0.35 or v > 500 then
			UnlockSpring.To(1, 0.45, 0.9)
		else
			UnlockSpring.To(0, 0.4, 0.85)
		end
	end
end)

local Blur
local ZOOM0 = 0.1

local function Smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

ApplyProgress = function(p)
	local pc = math.clamp(p, 0, 1)
	local snakeOn = Dar3x.Flags["Settings.Outline snake"] ~= false and not IsMonoGlass()
	Root.Visible = p > 0.002
	Outline.Visible = snakeOn and pc > 0.02

	ZoomScale.Scale = math.max(ZOOM0 + (1 - ZOOM0) * p, 0.02)
	local useWatermarkAnim = Dar3x.Flags["Settings.Water mark"] == true
	local dy
	if useWatermarkAnim then
		dy = -(Gui.AbsoluteSize.Y / 2 - 28) / UIScale.Scale
	else
		dy = (Gui.AbsoluteSize.Y / 2 - 12) / UIScale.Scale
	end
	Mover.Position = UDim2.new(0.5, 0, 0.5, dy * (1 - p))

	local radius = WIN_RADIUS + (1 - pc) * 160
	WindowCorner.CornerRadius = UDim.new(0, radius)
	OutlineCorner.CornerRadius = UDim.new(0, radius)

	Window.GroupTransparency = 1 - Smooth(pc / 0.22)
	local show = Smooth((pc - 0.3) / 0.45)
	local u = Smooth(UnlockVal.Value)
	ContentLayer.GroupTransparency = 1 - show * u
	ContentLayer.Position = UDim2.fromOffset(0, 18 * (1 - u))
	ContentLayer.Visible = u > 0.02
	LockLayer.GroupTransparency = 1 - show * (1 - u)
	LockLayer.Position = UDim2.fromOffset(0, -34 * u)
	LockLayer.Visible = u < 0.98
	OutlineStroke.Transparency = snakeOn and (1 - Smooth((pc - 0.15) / 0.85)) or 1

	local want = pc > 0.002 and Dar3x.Flags["Settings.Background blur"]
	if want then
		if not Blur then
			Blur = New("BlurEffect", { Name = "Dar3xBlur", Size = 0, Parent = Lighting })
		end
		Blur.Size = 18 * pc
	elseif Blur then
		Blur:Destroy()
		Blur = nil
	end
end

Prog = Instance.new("NumberValue")
Prog.Value = 0
Connect(Prog.Changed, ApplyProgress)
ApplyProgress(0)

Connect(UnlockVal.Changed, function()
	ApplyProgress(Prog.Value)
end)

local ProgSpring = MakeSpring(0, function(x)
	Prog.Value = x
end)

function Dar3x.Open()
	if Dar3x.IsOpen then
		return
	end
	Dar3x.IsOpen = true
	local useLock = Dar3x.Flags["Settings.Lock screen"] ~= false
	if useLock then
		if Prog.Value < 0.35 and UnlockVal.Value > 0 then
			UnlockSpring.Set(0)
		end
	else
		UnlockSpring.Set(1)
	end
	UpdateClock(false)
	if Dar3x.Flags["Settings.iOS Strip"] ~= false then
		Tween(Bar, 0.2, { Size = UDim2.fromOffset(BAR_W - 15, BAR_H), BackgroundTransparency = BAR_ACTIVE })
	end
	ProgSpring.To(1, 0.5, 0.86)
end

function Dar3x.Close()
	if not Dar3x.IsOpen then
		return
	end
	CloseFeatureDrawer()
	Dar3x.IsOpen = false
	if Dar3x.Flags["Settings.iOS Strip"] ~= false then
		Tween(Bar, 0.2, { Size = UDim2.fromOffset(BAR_W, BAR_H), BackgroundTransparency = BAR_IDLE })
	end
	ProgSpring.To(0, 0.42, 1)
end

function Dar3x.Toggle()
	if Dar3x.IsOpen then
		Dar3x.Close()
	else
		Dar3x.Open()
	end
end

function Dar3x.OpenPage(name)
	Dar3x.Open()
	Dar3x.ShowPage(name)
	UnlockSpring.To(1, 0.45, 0.9)
end

Connect(Hit.MouseButton1Click, Dar3x.Toggle)

----------------------------------------------------------------
-- Единый контроллер "Открытье меню" (ios strip / water mark)
----------------------------------------------------------------
local watermarkCallback = nil
local currentMode = savedTriggerMode
local currentEnabled = savedTriggerOn
Dar3x.MenuTriggerMode = currentMode
Dar3x.MenuTriggerEnabled = currentEnabled

local function ApplyStripState(on)
	Hit.Visible = on
	if on then
		Bar.Visible = true
		Tween(Bar, 0.3, { BackgroundTransparency = Dar3x.IsOpen and BAR_ACTIVE or BAR_IDLE })
	else
		local tw = Tween(Bar, 0.25, { BackgroundTransparency = 1 })
		tw.Completed:Connect(function()
			if not Dar3x.Flags["Settings.iOS Strip"] then
				Bar.Visible = false
			end
		end)
	end
end

local function SyncTriggerHardware()
	local stripOn = currentEnabled and (currentMode == "ios strip")
	local wmOn = currentEnabled and (currentMode == "water mark")

	Dar3x.Flags["Settings.iOS Strip"] = stripOn
	Dar3x.Flags["Settings.Water mark"] = wmOn
	Dar3x.MenuTriggerMode = currentMode
	Dar3x.MenuTriggerEnabled = currentEnabled

	ApplyStripState(stripOn)
	if type(watermarkCallback) == "function" then
		pcall(watermarkCallback, wmOn)
	end
end

local DROP_H = 66
local triggerRow = Row(Settings, ROW_H)
triggerRow.ClipsDescendants = false
triggerRow.ZIndex = 4

local triggerTitle = New("TextLabel", {
	Position = UDim2.fromOffset(14, 6),
	Size = UDim2.new(1, -108, 0, 20),
	BackgroundTransparency = 1,
	Text = "Открытье меню " .. currentMode,
	Font = Theme.Font,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Parent = triggerRow,
})
Paint(triggerTitle, function(T)
	return { TextColor3 = currentEnabled and T.Text or T.Muted }
end)

local triggerDesc = New("TextLabel", {
	Position = UDim2.fromOffset(14, 25),
	Size = UDim2.new(1, -108, 0, 14),
	BackgroundTransparency = 1,
	Text = "Выбор способа открытия меню",
	Font = Theme.Font,
	TextSize = 10,
	TextTransparency = 0.2,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Parent = triggerRow,
})
Paint(triggerDesc, function(T)
	return { TextColor3 = T.Muted }
end)

local chevronBtn = New("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -52, 0.5, 0),
	Size = UDim2.fromOffset(22, 22),
	BackgroundTransparency = 1,
	Text = "v",
	Font = Theme.FontBold,
	TextSize = 13,
	AutoButtonColor = false,
	ZIndex = 6,
	Parent = triggerRow,
})
Paint(chevronBtn, function(T)
	return { TextColor3 = T.Accent }
end)
Press(chevronBtn, chevronBtn)

local trigTrack, trigKnob, trigHit = CreateSwitch(triggerRow, currentEnabled, 6)

local dropPanel = New("CanvasGroup", {
	Position = UDim2.fromOffset(4, ROW_H + 4),
	Size = UDim2.new(1, -8, 0, DROP_H),
	BackgroundTransparency = 0.14,
	GroupTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 20,
	Parent = triggerRow,
}, {
	Corner(14),
	New("UIStroke", {
		Color = C(120, 120, 135),
		Transparency = 0.45,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}),
	New("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
	New("UIPadding", {
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
	}),
})
Paint(dropPanel, function(T)
	return { BackgroundColor3 = T.Bg }
end)

local optionViews = {}
local function RefreshOptionHighlight(animated)
	for modeName, view in pairs(optionViews) do
		local selected = (modeName == currentMode)
		local dur = animated and 0.25 or 0
		if dur > 0 then
			Tween(view.pill, dur, {
				BackgroundColor3 = selected and Theme.Accent or Theme.Row,
				BackgroundTransparency = selected and 0.12 or 0.65,
			}, Quint)
			Tween(view.label, dur, {
				TextColor3 = selected and Color3.new(1, 1, 1) or Theme.Muted,
			}, Quint)
		else
			view.pill.BackgroundColor3 = selected and Theme.Accent or Theme.Row
			view.pill.BackgroundTransparency = selected and 0.12 or 0.65
			view.label.TextColor3 = selected and Color3.new(1, 1, 1) or Theme.Muted
		end
	end
end
table.insert(ThemeListeners, function()
	RefreshOptionHighlight(true)
end)

local function MakeOptionItem(modeName, order)
	local pill = New("TextButton", {
		Size = UDim2.new(1, 0, 0, 24),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = order,
		ZIndex = 21,
		Parent = dropPanel,
	}, { Corner(9) })

	local label = New("TextLabel", {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 1, 0),
		BackgroundTransparency = 1,
		Text = modeName,
		Font = Theme.FontBold,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 22,
		Parent = pill,
	})

	Press(pill, pill)
	optionViews[modeName] = { pill = pill, label = label }

	Connect(pill.MouseButton1Click, function()
		if currentMode == modeName then
			return
		end
		local prevOn = currentEnabled
		if prevOn then
			currentEnabled = false
			SyncTriggerHardware()
		end
		currentMode = modeName
		triggerTitle.Text = "Открытье меню " .. currentMode
		RefreshOptionHighlight(true)
		if prevOn then
			currentEnabled = true
			SyncTriggerHardware()
		end
		Dar3x.SaveSettings()
	end)
end

MakeOptionItem("ios strip", 1)
MakeOptionItem("water mark", 2)
RefreshOptionHighlight(false)

local expanded = false
local expandToken = 0

local function SetExpanded(open)
	if expanded == open then
		return
	end
	expanded = open
	expandToken += 1
	local tok = expandToken

	if open then
		dropPanel.Visible = true
		dropPanel.GroupTransparency = 1
		dropPanel.Position = UDim2.fromOffset(4, ROW_H - 2)
		Tween(dropPanel, 0.3, { GroupTransparency = 0, Position = UDim2.fromOffset(4, ROW_H + 4) }, Quint)
		Tween(chevronBtn, 0.25, { Rotation = 180 }, Quint)
	else
		Tween(dropPanel, 0.18, { GroupTransparency = 1, Position = UDim2.fromOffset(4, ROW_H - 2) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Tween(chevronBtn, 0.25, { Rotation = 0 }, Quint)
		task.delay(0.2, function()
			if expandToken == tok and not expanded then
				dropPanel.Visible = false
			end
		end)
	end
end

Connect(chevronBtn.MouseButton1Click, function()
	SetExpanded(not expanded)
end)

local function SetMenuTriggerEnabled(on)
	currentEnabled = on and true or false
	SyncTriggerHardware()
	Dar3x.SaveSettings()
	Tween(trigTrack, 0.25, { BackgroundColor3 = currentEnabled and Theme.Accent or Theme.Off })
	Tween(trigKnob, 0.35, {
		Position = currentEnabled and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
	}, Back)
	Tween(triggerTitle, 0.25, { TextColor3 = currentEnabled and Theme.Text or Theme.Muted })
	Tween(triggerRow, 0.25, { BackgroundTransparency = currentEnabled and 0.3 or (IsMonoGlass() and 0.62 or 0.55) })
end

Connect(trigHit.MouseButton1Click, function()
	SetMenuTriggerEnabled(not currentEnabled)
end)

Dar3x.MenuTrigger = {
	SetWatermarkCallback = function(fn)
		watermarkCallback = fn
		SyncTriggerHardware()
	end,
	GetMode = function()
		return currentMode
	end,
	IsEnabled = function()
		return currentEnabled
	end,
}

SyncTriggerHardware()

Settings:AddToggle("Outline snake", true, function()
	if Prog and ApplyProgress then
		ApplyProgress(Prog.Value)
	end
end, "Бегущая подсветка по контуру меню")

Settings:AddToggle("Lock screen", true, function(on)
	if not on and UnlockVal.Value < 1 then
		UnlockSpring.To(1, 0.45, 0.9)
	end
end, "Экран часов со свайпом при открытии меню")

Settings:AddToggle("Starfield", true, function(on)
	StarField.Visible = on and true or false
	acc = 0
end, "Анимированное звёздное поле в меню")

----------------------------------------------------------------
-- Старт и выгрузка
----------------------------------------------------------------
function Dar3x.Start()
	if not Dar3x.UnloadAdded then
		Dar3x.UnloadAdded = true
		Settings:AddButton("Unload Dar3x", function()
			Dar3x.Destroy()
		end, "Полностью выгрузить клиент")
	end
	Dar3x.ShowPage("Modules")
	Dar3x.Open()
end

function Dar3x.Destroy()
	ThemeToken += 1
	for _, c in ipairs(Dar3x.Connections) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(Dar3x.Connections)
	pcall(function()
		ProgSpring.Stop()
		UnlockSpring.Stop()
	end)
	if Blur then
		pcall(function()
			Blur:Destroy()
		end)
		Blur = nil
	end
	pcall(function()
		Prog:Destroy()
	end)
	pcall(function()
		Gui:Destroy()
	end)
	if _G.Dar3xClient == Dar3x then
		_G.Dar3xClient = nil
	end
end

Dar3x.ShowPage("Modules")
print("[Dar3x] core loaded v" .. Dar3x.Version)
