--[[
	GREX HUB  ·  made by Grex
	-----------------------------------------------------------------
	Type:     LocalScript
	Place in: StarterPlayer > StarterPlayerScripts

	Menu:     RightShift  (open / close)
	Features: Fly, Speed, High Jump, Infinite Jump, Noclip, Fling
	Default keybinds (change them in Settings):
	  Fly = F   Speed = G   Noclip = N   Fling = H

	Fly controls: W A S D  ·  Space / E = up  ·  Ctrl / Q = down
	              Hold LeftShift = boost
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

--------------------------------------------------------------------
-- SETTINGS / STATE
--------------------------------------------------------------------
local Settings = {
	FlySpeed = 60,
	FlySmoothness = 8,
	FlyBoost = 2,
	FlyTilt = true,
	WalkSpeed = 50,
	JumpPower = 100,
	FlingPower = 10000,
	FlingNoclip = true,
	Notifications = true,
	Accent = Color3.fromRGB(140, 90, 255),
	MenuKey = Enum.KeyCode.RightShift,
	Keybinds = {
		Fly = Enum.KeyCode.F,
		Speed = Enum.KeyCode.G,
		Noclip = Enum.KeyCode.N,
		Fling = Enum.KeyCode.H,
	},
}

local State = {
	Fly = false,
	Speed = false,
	HighJump = false,
	InfJump = false,
	Noclip = false,
	Fling = false,
}

local DisplayNames = {
	Fly = "Fly",
	Speed = "Speed",
	HighJump = "High Jump",
	InfJump = "Infinite Jump",
	Noclip = "Noclip",
	Fling = "Fling",
}

local Theme = {
	Bg = Color3.fromRGB(14, 14, 20),
	Panel = Color3.fromRGB(20, 20, 28),
	Element = Color3.fromRGB(26, 26, 36),
	ElementHover = Color3.fromRGB(33, 33, 46),
	Stroke = Color3.fromRGB(44, 44, 60),
	Text = Color3.fromRGB(240, 240, 245),
	SubText = Color3.fromRGB(140, 140, 160),
	Off = Color3.fromRGB(46, 46, 62),
	Danger = Color3.fromRGB(255, 70, 85),
}

local connections = {}
local function track(conn)
	table.insert(connections, conn)
	return conn
end

local Defaults = { WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, UseJumpPower = false }

local function getCharacter()
	local char = player.Character
	if not char then
		return nil
	end
	return char, char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
end

do
	local _, hum = getCharacter()
	if hum then
		Defaults.WalkSpeed = hum.WalkSpeed
		Defaults.JumpPower = hum.JumpPower
		Defaults.JumpHeight = hum.JumpHeight
		Defaults.UseJumpPower = hum.UseJumpPower
	end
end

--------------------------------------------------------------------
-- UI HELPERS
--------------------------------------------------------------------
local function create(class, props, children)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(r)
	return create("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function stroke(color, thickness, transparency)
	return create("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function padding(l, r, t, b)
	return create("UIPadding", {
		PaddingLeft = UDim.new(0, l),
		PaddingRight = UDim.new(0, r or l),
		PaddingTop = UDim.new(0, t or l),
		PaddingBottom = UDim.new(0, b or t or l),
	})
end

local function tween(obj, t, props, style, dir)
	local tw = TweenService:Create(
		obj,
		TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out),
		props
	)
	tw:Play()
	return tw
end

local function text(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.Gotham
	props.TextColor3 = props.TextColor3 or Theme.Text
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextSize = props.TextSize or 14
	return create("TextLabel", props)
end

local function keyName(k)
	return k and k.Name or "None"
end

-- things that follow the accent colour
local accentBindings = {}
local accentRenderers = {}
local function bindAccent(obj, prop)
	table.insert(accentBindings, { obj, prop })
	obj[prop] = Settings.Accent
	return obj
end

--------------------------------------------------------------------
-- SCREEN GUI
--------------------------------------------------------------------
local playerGui = player:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("GrexHub")
if old then
	old:Destroy()
end

local gui = create("ScreenGui", {
	Name = "GrexHub",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 100,
	Parent = playerGui,
})

-- frees the mouse in first person while the menu is open
local modalButton = create("TextButton", {
	Parent = gui,
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	Text = "",
	Modal = true,
})

--------------------------------------------------------------------
-- NOTIFICATIONS
--------------------------------------------------------------------
local notifyHolder = create("Frame", {
	Parent = gui,
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -20, 1, -20),
	Size = UDim2.new(0, 260, 1, -40),
	BackgroundTransparency = 1,
}, {
	create("UIListLayout", {
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}),
})

local notifyCount = 0
local function notify(title, body, good)
	if not Settings.Notifications then
		return
	end
	notifyCount += 1
	local color = (good == false) and Theme.Danger or Settings.Accent

	local holder = create("Frame", {
		Parent = notifyHolder,
		Size = UDim2.new(1, 0, 0, 58),
		BackgroundTransparency = 1,
		LayoutOrder = notifyCount,
	})
	local card = create("Frame", {
		Parent = holder,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.new(1, 40, 0, 0),
		BackgroundColor3 = Theme.Panel,
	}, { corner(8), stroke(Theme.Stroke, 1) })
	create("Frame", {
		Parent = card,
		Position = UDim2.new(0, 10, 0, 12),
		Size = UDim2.new(0, 3, 1, -24),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, { corner(2) })
	text({ Parent = card, Position = UDim2.new(0, 22, 0, 10), Size = UDim2.new(1, -32, 0, 18), Font = Enum.Font.GothamBold, Text = title })
	text({ Parent = card, Position = UDim2.new(0, 22, 0, 29), Size = UDim2.new(1, -32, 0, 16), Text = body, TextSize = 13, TextColor3 = Theme.SubText })
	local progress = create("Frame", {
		Parent = card,
		Position = UDim2.new(0, 10, 1, -4),
		Size = UDim2.new(1, -20, 0, 2),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, { corner(1) })

	tween(card, 0.45, { Position = UDim2.new(0, 0, 0, 0) })
	tween(progress, 2.8, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
	task.delay(2.8, function()
		tween(card, 0.35, { Position = UDim2.new(1, 40, 0, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In).Completed:Wait()
		holder:Destroy()
	end)
end

--------------------------------------------------------------------
-- MAIN WINDOW
--------------------------------------------------------------------
local WIDTH, HEIGHT = 580, 400

local Main = create("CanvasGroup", {
	Name = "Main",
	Parent = gui,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(WIDTH + 40, HEIGHT + 40),
	BackgroundTransparency = 1,
})
local mainScale = create("UIScale", { Parent = Main })

-- soft shadow
for i = 1, 4 do
	create("Frame", {
		Parent = Main,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 4),
		Size = UDim2.new(0, WIDTH + i * 7, 0, HEIGHT + i * 7),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.8 + i * 0.045,
		ZIndex = 0,
	}, { corner(14 + i * 3) })
end

local Window = create("Frame", {
	Parent = Main,
	Position = UDim2.fromOffset(20, 20),
	Size = UDim2.fromOffset(WIDTH, HEIGHT),
	BackgroundColor3 = Theme.Bg,
}, { corner(12), stroke(Theme.Stroke, 1) })

-- TOP BAR ---------------------------------------------------------
local TopBar = create("Frame", {
	Parent = Window,
	Size = UDim2.new(1, 0, 0, 50),
	BackgroundTransparency = 1,
	Active = true,
})

local logo = create("Frame", {
	Parent = TopBar,
	Position = UDim2.new(0, 14, 0.5, -15),
	Size = UDim2.fromOffset(30, 30),
}, {
	corner(8),
	create("UIGradient", {
		Rotation = 45,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150)),
	}),
})
bindAccent(logo, "BackgroundColor3")
text({
	Parent = logo,
	Size = UDim2.fromScale(1, 1),
	Text = "G",
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextXAlignment = Enum.TextXAlignment.Center,
})

text({ Parent = TopBar, Position = UDim2.new(0, 54, 0, 8), Size = UDim2.new(0, 200, 0, 20), Text = "Grex Hub", Font = Enum.Font.GothamBold, TextSize = 16 })
local subtitle = text({ Parent = TopBar, Position = UDim2.new(0, 54, 0, 27), Size = UDim2.new(0, 200, 0, 14), Text = "made by Grex  ·  v1.0", TextSize = 12, TextColor3 = Theme.SubText })

local closeBtn = create("TextButton", {
	Parent = TopBar,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = Theme.Element,
	Text = "×",
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = Theme.SubText,
	AutoButtonColor = false,
}, { corner(7) })

local hintPill = create("Frame", {
	Parent = TopBar,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -48, 0.5, 0),
	Size = UDim2.fromOffset(0, 22),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = Theme.Element,
}, { corner(6), padding(8, 8, 0, 0), stroke(Theme.Stroke, 1) })
text({
	Parent = hintPill,
	Size = UDim2.fromScale(0, 1),
	AutomaticSize = Enum.AutomaticSize.X,
	Text = "RSHIFT to toggle",
	Font = Enum.Font.GothamMedium,
	TextSize = 11,
	TextColor3 = Theme.SubText,
})

-- accent divider with faded edges
local divider = create("Frame", {
	Parent = Window,
	Position = UDim2.new(0, 0, 0, 50),
	Size = UDim2.new(1, 0, 0, 1),
	BorderSizePixel = 0,
}, {
	create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}),
})
bindAccent(divider, "BackgroundColor3")

-- SIDEBAR ---------------------------------------------------------
local Sidebar = create("Frame", {
	Parent = Window,
	Position = UDim2.new(0, 0, 0, 51),
	Size = UDim2.new(0, 150, 1, -51),
	BackgroundTransparency = 1,
})
create("Frame", {
	Parent = Window,
	Position = UDim2.new(0, 150, 0, 51),
	Size = UDim2.new(0, 1, 1, -51),
	BackgroundColor3 = Theme.Stroke,
	BorderSizePixel = 0,
})

local tabList = create("Frame", {
	Parent = Sidebar,
	Size = UDim2.new(1, 0, 1, -70),
	BackgroundTransparency = 1,
}, {
	create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	padding(10, 10, 12, 0),
})

-- profile card
local profile = create("Frame", {
	Parent = Sidebar,
	Position = UDim2.new(0, 10, 1, -58),
	Size = UDim2.new(1, -20, 0, 46),
	BackgroundColor3 = Theme.Element,
}, { corner(8), stroke(Theme.Stroke, 1) })
local avatar = create("ImageLabel", {
	Parent = profile,
	Position = UDim2.new(0, 8, 0.5, -15),
	Size = UDim2.fromOffset(30, 30),
	BackgroundColor3 = Theme.Off,
	Image = "",
}, { corner(15) })
local avatarRing = stroke(Settings.Accent, 1.5)
avatarRing.Parent = avatar
bindAccent(avatarRing, "Color")
text({ Parent = profile, Position = UDim2.new(0, 46, 0, 7), Size = UDim2.new(1, -52, 0, 16), Text = player.DisplayName, Font = Enum.Font.GothamBold, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd })
text({ Parent = profile, Position = UDim2.new(0, 46, 0, 24), Size = UDim2.new(1, -52, 0, 14), Text = "@" .. player.Name, TextSize = 11, TextColor3 = Theme.SubText, TextTruncate = Enum.TextTruncate.AtEnd })
task.spawn(function()
	local ok, img = pcall(function()
		return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
	end)
	if ok then
		avatar.Image = img
	end
end)

-- CONTENT ---------------------------------------------------------
local Content = create("Frame", {
	Parent = Window,
	Position = UDim2.new(0, 151, 0, 51),
	Size = UDim2.new(1, -151, 1, -51),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
})

--------------------------------------------------------------------
-- TABS
--------------------------------------------------------------------
local tabs = {}

local function selectTab(target)
	for _, t in ipairs(tabs) do
		local active = t == target
		t.page.Visible = active
		tween(t.button, 0.25, {
			BackgroundTransparency = active and 0 or 1,
			TextColor3 = active and Theme.Text or Theme.SubText,
		})
		tween(t.indicator, 0.25, { Size = UDim2.new(0, 3, 0, active and 16 or 0) })
	end
	target.page.Position = UDim2.fromOffset(0, 12)
	tween(target.page, 0.35, { Position = UDim2.fromOffset(0, 0) })
end

local function Tab(name)
	local page = create("ScrollingFrame", {
		Parent = Content,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		padding(14, 14, 14, 14),
	})
	bindAccent(page, "ScrollBarImageColor3")

	local button = create("TextButton", {
		Parent = tabList,
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 1,
		Text = name,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false,
		LayoutOrder = #tabs + 1,
	}, { corner(7), padding(16, 8, 0, 0) })

	local indicator = create("Frame", {
		Parent = button,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -16, 0.5, 0),
		Size = UDim2.new(0, 3, 0, 0),
		BorderSizePixel = 0,
	}, { corner(2) })
	bindAccent(indicator, "BackgroundColor3")

	local tab = { page = page, button = button, indicator = indicator }
	table.insert(tabs, tab)
	button.MouseButton1Click:Connect(function()
		selectTab(tab)
	end)
	return page
end

--------------------------------------------------------------------
-- COMPONENTS
--------------------------------------------------------------------
local order = 0
local function nextOrder()
	order += 1
	return order
end

local function Section(page, title)
	text({
		Parent = page,
		Size = UDim2.new(1, 0, 0, 18),
		Text = string.upper(title),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = Theme.SubText,
		LayoutOrder = nextOrder(),
	})
end

local function elementFrame(page, height)
	return create("Frame", {
		Parent = page,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = Theme.Element,
		LayoutOrder = nextOrder(),
	}, { corner(8), stroke(Theme.Stroke, 1, 0.3) })
end

local function hover(frame, button)
	button.MouseEnter:Connect(function()
		tween(frame, 0.15, { BackgroundColor3 = Theme.ElementHover })
	end)
	button.MouseLeave:Connect(function()
		tween(frame, 0.15, { BackgroundColor3 = Theme.Element })
	end)
end

local function labels(frame, name, desc, rightPad)
	rightPad = rightPad or 140
	if desc then
		text({ Parent = frame, Position = UDim2.new(0, 14, 0, 8), Size = UDim2.new(1, -rightPad, 0, 18), Text = name, Font = Enum.Font.GothamMedium })
		text({ Parent = frame, Position = UDim2.new(0, 14, 0, 27), Size = UDim2.new(1, -rightPad, 0, 14), Text = desc, TextSize = 12, TextColor3 = Theme.SubText, TextTruncate = Enum.TextTruncate.AtEnd })
	else
		text({ Parent = frame, Position = UDim2.new(0, 14, 0, 0), Size = UDim2.new(1, -rightPad, 1, 0), Text = name, Font = Enum.Font.GothamMedium })
	end
end

local keyTagRenderers = {}

-- Toggle { Name, Desc, Get, Set, Bind? }
local function Toggle(page, opts)
	local frame = elementFrame(page, opts.Desc and 50 or 42)
	labels(frame, opts.Name, opts.Desc)

	local switch = create("Frame", {
		Parent = frame,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(42, 22),
		BackgroundColor3 = Theme.Off,
	}, { corner(11) })
	local knob = create("Frame", {
		Parent = switch,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.fromRGB(190, 190, 205),
	}, { corner(8) })

	if opts.Bind then
		local tag = create("Frame", {
			Parent = frame,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -66, 0.5, 0),
			Size = UDim2.fromOffset(0, 20),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Theme.Off,
		}, { corner(5), padding(7, 7, 0, 0) })
		local tagText = text({
			Parent = tag,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextColor3 = Theme.SubText,
		})
		local function renderTag()
			tagText.Text = keyName(Settings.Keybinds[opts.Bind])
		end
		renderTag()
		table.insert(keyTagRenderers, renderTag)
	end

	local button = create("TextButton", {
		Parent = frame,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
	})

	local function render(instant)
		local on = opts.Get()
		local t = instant and 0 or 0.25
		tween(switch, t, { BackgroundColor3 = on and Settings.Accent or Theme.Off })
		tween(knob, t, {
			Position = on and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
			BackgroundColor3 = on and Color3.new(1, 1, 1) or Color3.fromRGB(190, 190, 205),
		})
	end

	button.MouseButton1Click:Connect(function()
		opts.Set(not opts.Get())
		render()
	end)
	hover(frame, button)
	table.insert(accentRenderers, render)
	render(true)
	return render
end

-- Slider { Name, Min, Max, Step, Suffix, Get, Set }
local function Slider(page, opts)
	local frame = elementFrame(page, 58)
	local step = opts.Step or 1
	local value = opts.Get()

	text({ Parent = frame, Position = UDim2.new(0, 14, 0, 9), Size = UDim2.new(1, -120, 0, 18), Text = opts.Name, Font = Enum.Font.GothamMedium })
	local valueLabel = text({
		Parent = frame,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 9),
		Size = UDim2.fromOffset(100, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local bar = create("Frame", {
		Parent = frame,
		Position = UDim2.new(0, 14, 0, 38),
		Size = UDim2.new(1, -28, 0, 6),
		BackgroundColor3 = Theme.Off,
	}, { corner(3) })
	local fill = create("Frame", { Parent = bar, Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, { corner(3) })
	local knob = create("Frame", {
		Parent = bar,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 2,
	}, { corner(7) })
	local knobStroke = stroke(Settings.Accent, 2)
	knobStroke.Parent = knob

	local hit = create("TextButton", {
		Parent = bar,
		Position = UDim2.new(0, -7, 0.5, -12),
		Size = UDim2.new(1, 14, 0, 24),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 3,
	})

	local function format(v)
		if step < 1 then
			return string.format("%.1f", v)
		end
		return tostring(math.floor(v + 0.5))
	end

	local function render(instant)
		local a = (value - opts.Min) / (opts.Max - opts.Min)
		local t = instant and 0 or 0.12
		tween(fill, t, { Size = UDim2.fromScale(a, 1) })
		tween(knob, t, { Position = UDim2.fromScale(a, 0.5) })
		valueLabel.Text = format(value) .. (opts.Suffix or "")
		fill.BackgroundColor3 = Settings.Accent
		knobStroke.Color = Settings.Accent
	end

	local function setFromX(x)
		local a = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		local v = opts.Min + (opts.Max - opts.Min) * a
		v = math.clamp(math.floor(v / step + 0.5) * step, opts.Min, opts.Max)
		if v ~= value then
			value = v
			opts.Set(v)
		end
		render()
	end

	local dragging = false
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	track(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

	hover(frame, hit)
	table.insert(accentRenderers, render)
	render(true)
end

-- Keybind { Name, Key }
local capturingKey = false
local function Keybind(page, opts)
	local frame = elementFrame(page, 42)
	labels(frame, opts.Name, nil, 120)

	local button = create("TextButton", {
		Parent = frame,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(96, 26),
		BackgroundColor3 = Theme.Off,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = Theme.Text,
		AutoButtonColor = false,
	}, { corner(6) })

	local listening = false
	local function render()
		button.Text = listening and "press a key..." or keyName(Settings.Keybinds[opts.Key])
		tween(button, 0.2, { BackgroundColor3 = listening and Settings.Accent or Theme.Off })
	end

	button.MouseButton1Click:Connect(function()
		listening = true
		capturingKey = true
		render()
	end)

	track(UserInputService.InputBegan:Connect(function(input)
		if not listening or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		listening = false
		task.defer(function()
			capturingKey = false
		end)
		local k = input.KeyCode
		if k == Settings.MenuKey then
			notify("Keybind", "That key opens the menu", false)
		elseif k == Enum.KeyCode.Backspace then
			Settings.Keybinds[opts.Key] = nil
		elseif k ~= Enum.KeyCode.Escape then
			Settings.Keybinds[opts.Key] = k
			notify("Keybind", DisplayNames[opts.Key] .. " is now " .. k.Name, true)
		end
		render()
		for _, r in ipairs(keyTagRenderers) do
			r()
		end
	end))

	render()
end

-- Button { Name, Danger, Callback }
local function Button(page, opts)
	local frame = elementFrame(page, 40)
	local button = create("TextButton", {
		Parent = frame,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = opts.Name,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = opts.Danger and Theme.Danger or Theme.Text,
	})
	hover(frame, button)
	button.MouseButton1Click:Connect(function()
		tween(frame, 0.08, { BackgroundColor3 = Theme.Off }).Completed:Wait()
		tween(frame, 0.2, { BackgroundColor3 = Theme.Element })
		opts.Callback()
	end)
end

local function InfoCard(page, body)
	local frame = elementFrame(page, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	padding(14, 14, 10, 10).Parent = frame
	text({
		Parent = frame,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = body,
		TextSize = 13,
		TextColor3 = Theme.SubText,
		TextWrapped = true,
	})
end

--------------------------------------------------------------------
-- FEATURES
--------------------------------------------------------------------
local Handlers = {}
local ToggleRender = {}

local function setFeature(name, on)
	if State[name] == on then
		return
	end
	State[name] = on
	local handler = Handlers[name]
	if handler and handler(on) == false then
		State[name] = false
		notify(DisplayNames[name], "Couldn't start (no character)", false)
	else
		notify(DisplayNames[name], on and "Enabled" or "Disabled", on)
	end
	if ToggleRender[name] then
		ToggleRender[name]()
	end
end

-- FLY -------------------------------------------------------------
local Fly = { conn = nil, att = nil, lv = nil, ao = nil, vel = Vector3.zero, flat = Vector3.new(0, 0, -1) }

local function isDown(key)
	return UserInputService:IsKeyDown(key)
end

local function cleanupFly()
	if Fly.conn then
		Fly.conn:Disconnect()
		Fly.conn = nil
	end
	for _, k in ipairs({ "lv", "ao", "att" }) do
		if Fly[k] then
			Fly[k]:Destroy()
			Fly[k] = nil
		end
	end
end

local function startFly()
	cleanupFly()
	local _, hum, root = getCharacter()
	if not (hum and root) or hum.Health <= 0 then
		return false
	end

	local att = create("Attachment", { Name = "GrexFlyAttachment", Parent = root })
	local lv = create("LinearVelocity", {
		Name = "GrexFlyVelocity",
		Attachment0 = att,
		MaxForce = math.huge,
		VelocityConstraintMode = Enum.VelocityConstraintMode.Vector,
		RelativeTo = Enum.ActuatorRelativeTo.World,
		VectorVelocity = Vector3.zero,
		Parent = root,
	})
	local ao = create("AlignOrientation", {
		Name = "GrexFlyGyro",
		Attachment0 = att,
		Mode = Enum.OrientationAlignmentMode.OneAttachment,
		MaxTorque = math.huge,
		Responsiveness = 45,
		CFrame = root.CFrame,
		Parent = root,
	})
	Fly.att, Fly.lv, Fly.ao = att, lv, ao
	Fly.vel = root.AssemblyLinearVelocity
	hum.PlatformStand = true

	Fly.conn = RunService.RenderStepped:Connect(function(dt)
		if not (root.Parent and hum.Parent) then
			return
		end
		local cf = workspace.CurrentCamera.CFrame
		local dir = Vector3.zero

		if not UserInputService:GetFocusedTextBox() then
			if isDown(Enum.KeyCode.W) then dir += cf.LookVector end
			if isDown(Enum.KeyCode.S) then dir -= cf.LookVector end
			if isDown(Enum.KeyCode.D) then dir += cf.RightVector end
			if isDown(Enum.KeyCode.A) then dir -= cf.RightVector end
			if isDown(Enum.KeyCode.Space) or isDown(Enum.KeyCode.E) then dir += Vector3.yAxis end
			if isDown(Enum.KeyCode.LeftControl) or isDown(Enum.KeyCode.Q) then dir -= Vector3.yAxis end
		end

		-- mobile / gamepad fallback: use the humanoid's move input, steered by the camera
		local md = hum.MoveDirection
		if dir.Magnitude < 0.01 and md.Magnitude > 0 then
			local flatLook = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
			local flatRight = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
			if flatLook.Magnitude > 0 and flatRight.Magnitude > 0 then
				dir = cf.LookVector * md:Dot(flatLook.Unit) + cf.RightVector * md:Dot(flatRight.Unit)
			end
		end
		if dir.Magnitude > 0 then
			dir = dir.Unit
		end

		local speed = Settings.FlySpeed * (isDown(Enum.KeyCode.LeftShift) and Settings.FlyBoost or 1)
		local alpha = 1 - math.exp(-Settings.FlySmoothness * dt)
		Fly.vel = Fly.vel:Lerp(dir * speed, alpha)
		lv.VectorVelocity = Fly.vel

		-- face where the camera looks, lean into movement
		local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		if flat.Magnitude > 0.01 then
			Fly.flat = flat.Unit
		end
		local goal = CFrame.lookAt(Vector3.zero, Fly.flat)
		if Settings.FlyTilt then
			local rel = goal:VectorToObjectSpace(Fly.vel) / math.max(Settings.FlySpeed, 1)
			local maxTilt = math.rad(30)
			local pitch = math.clamp(rel.Z, -1, 1) * maxTilt
			local roll = math.clamp(-rel.X, -1, 1) * maxTilt * 0.5
			goal *= CFrame.Angles(pitch, 0, roll)
		end
		ao.CFrame = goal
	end)
	return true
end

local function stopFly()
	cleanupFly()
	local _, hum = getCharacter()
	if hum then
		hum.PlatformStand = false
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

Handlers.Fly = function(on)
	if on then
		return startFly()
	end
	stopFly()
end

-- SPEED / JUMP ----------------------------------------------------
Handlers.Speed = function(on)
	if not on then
		local _, hum = getCharacter()
		if hum then
			hum.WalkSpeed = Defaults.WalkSpeed
		end
	end
end

Handlers.HighJump = function(on)
	if not on then
		local _, hum = getCharacter()
		if hum then
			hum.UseJumpPower = Defaults.UseJumpPower
			hum.JumpPower = Defaults.JumpPower
			hum.JumpHeight = Defaults.JumpHeight
		end
	end
end

track(RunService.Heartbeat:Connect(function()
	local _, hum = getCharacter()
	if not hum then
		return
	end
	if State.Speed and hum.WalkSpeed ~= Settings.WalkSpeed then
		hum.WalkSpeed = Settings.WalkSpeed
	end
	if State.HighJump then
		hum.UseJumpPower = true
		hum.JumpPower = Settings.JumpPower
	end
end))

track(UserInputService.JumpRequest:Connect(function()
	if not State.InfJump then
		return
	end
	local _, hum = getCharacter()
	if hum and hum.Health > 0 then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

-- NOCLIP ----------------------------------------------------------
local collideCache = setmetatable({}, { __mode = "k" })

local function restoreCollisions()
	for part in pairs(collideCache) do
		if part.Parent then
			part.CanCollide = true
		end
	end
	table.clear(collideCache)
end

track(RunService.Stepped:Connect(function()
	local wants = State.Noclip or (State.Fling and Settings.FlingNoclip)
	local char = player.Character
	if wants and char then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				collideCache[part] = true
				part.CanCollide = false
			end
		end
	elseif next(collideCache) then
		restoreCollisions()
	end
end))

-- FLING -----------------------------------------------------------
local flingToken = 0
Handlers.Fling = function(on)
	flingToken += 1
	if not on then
		local _, _, root = getCharacter()
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		return
	end

	local token = flingToken
	task.spawn(function()
		local nudge = 0.1
		while State.Fling and token == flingToken do
			RunService.Heartbeat:Wait()
			local _, _, root = getCharacter()
			if root and root.Parent and token == flingToken then
				local vel = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = vel * Settings.FlingPower + Vector3.new(0, Settings.FlingPower, 0)
				RunService.RenderStepped:Wait()
				if root.Parent then
					root.AssemblyLinearVelocity = vel
				end
				RunService.Stepped:Wait()
				if root.Parent then
					root.AssemblyLinearVelocity = vel + Vector3.new(0, nudge, 0)
					nudge = -nudge
				end
			end
		end
	end)
end

-- RESPAWN ---------------------------------------------------------
track(player.CharacterAdded:Connect(function(char)
	table.clear(collideCache)
	cleanupFly()
	local hum = char:WaitForChild("Humanoid", 10)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not (hum and root) then
		return
	end
	if State.Fly then
		task.wait(0.1)
		if not startFly() then
			setFeature("Fly", false)
		end
	end
end))

--------------------------------------------------------------------
-- BUILD PAGES
--------------------------------------------------------------------
local function featureToggle(page, name, desc, bind)
	ToggleRender[name] = Toggle(page, {
		Name = DisplayNames[name],
		Desc = desc,
		Bind = bind and name or nil,
		Get = function()
			return State[name]
		end,
		Set = function(v)
			setFeature(name, v)
		end,
	})
end

local function settingSlider(page, name, key, min, max, step, suffix)
	Slider(page, {
		Name = name,
		Min = min,
		Max = max,
		Step = step,
		Suffix = suffix,
		Get = function()
			return Settings[key]
		end,
		Set = function(v)
			Settings[key] = v
		end,
	})
end

local function settingToggle(page, name, desc, key)
	Toggle(page, {
		Name = name,
		Desc = desc,
		Get = function()
			return Settings[key]
		end,
		Set = function(v)
			Settings[key] = v
		end,
	})
end

-- MOVEMENT
local movement = Tab("Movement")
Section(movement, "Fly")
featureToggle(movement, "Fly", "WASD · Space/E up · Ctrl/Q down · Shift boost", true)
settingSlider(movement, "Fly Speed", "FlySpeed", 10, 500, 1, " sps")
Section(movement, "Speed")
featureToggle(movement, "Speed", "Locks your walk speed to the value below", true)
settingSlider(movement, "Walk Speed", "WalkSpeed", 16, 300, 1, "")
Section(movement, "Jump")
featureToggle(movement, "HighJump", "Jump higher using the value below", false)
settingSlider(movement, "Jump Power", "JumpPower", 50, 500, 5, "")
featureToggle(movement, "InfJump", "Jump again while in the air", false)
Section(movement, "Collision")
featureToggle(movement, "Noclip", "Walk through walls and parts", true)

-- FLING
local fling = Tab("Fling")
Section(fling, "Touch Fling")
InfoCard(fling, "While Fling is on, walk into players to launch them. Noclip turns on with it so you don't get stuck in walls. Works best on players whose physics you touch directly.")
featureToggle(fling, "Fling", "Spin your velocity to launch anything you touch", true)
settingSlider(fling, "Fling Power", "FlingPower", 1000, 50000, 500, "")
settingToggle(fling, "Auto Noclip", "Enable noclip while flinging", "FlingNoclip")

-- SETTINGS
local settings = Tab("Settings")
Section(settings, "Fly")
settingSlider(settings, "Smoothness", "FlySmoothness", 1, 20, 1, "")
settingSlider(settings, "Boost Multiplier", "FlyBoost", 1, 5, 0.5, "x")
settingToggle(settings, "Fly Tilt", "Lean into the direction you fly", "FlyTilt")

Section(settings, "Keybinds")
do
	local frame = elementFrame(settings, 42)
	labels(frame, "Toggle Menu", nil, 120)
	local pill = create("Frame", {
		Parent = frame,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(96, 26),
		BackgroundColor3 = Theme.Off,
	}, { corner(6) })
	text({ Parent = pill, Size = UDim2.fromScale(1, 1), Text = "RightShift", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Center })
end
Keybind(settings, { Name = "Fly", Key = "Fly" })
Keybind(settings, { Name = "Speed", Key = "Speed" })
Keybind(settings, { Name = "Noclip", Key = "Noclip" })
Keybind(settings, { Name = "Fling", Key = "Fling" })
InfoCard(settings, "Click a key, then press the new one. Backspace clears it, Escape cancels.")

Section(settings, "Interface")
do
	local frame = elementFrame(settings, 50)
	labels(frame, "Accent Color", "Theme colour for the whole menu", 230)
	local row = create("Frame", {
		Parent = frame,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})

	local swatches = {}
	local colors = {
		Color3.fromRGB(140, 90, 255),
		Color3.fromRGB(60, 140, 255),
		Color3.fromRGB(0, 200, 200),
		Color3.fromRGB(60, 210, 120),
		Color3.fromRGB(255, 80, 160),
		Color3.fromRGB(255, 140, 50),
		Color3.fromRGB(255, 70, 85),
	}

	local function setAccent(c)
		Settings.Accent = c
		for _, b in ipairs(accentBindings) do
			if b[1].Parent then
				tween(b[1], 0.3, { [b[2]] = c })
			end
		end
		for _, r in ipairs(accentRenderers) do
			r(true)
		end
		for _, s in ipairs(swatches) do
			tween(s.ring, 0.2, { Transparency = s.color == c and 0 or 1 })
		end
	end

	for _, c in ipairs(colors) do
		local sw = create("TextButton", {
			Parent = row,
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = c,
			Text = "",
			AutoButtonColor = false,
		}, { corner(9) })
		local ring = stroke(Color3.new(1, 1, 1), 2, c == Settings.Accent and 0 or 1)
		ring.Parent = sw
		table.insert(swatches, { color = c, ring = ring })
		sw.MouseButton1Click:Connect(function()
			setAccent(c)
		end)
	end
end
settingToggle(settings, "Notifications", "Show pop-ups when things change", "Notifications")

local function unload() end -- forward declared, filled in below
Button(settings, {
	Name = "Unload Grex Hub",
	Danger = true,
	Callback = function()
		unload()
	end,
})
text({
	Parent = settings,
	Size = UDim2.new(1, 0, 0, 24),
	Text = "Grex Hub v1.0  ·  made by Grex",
	TextSize = 12,
	TextColor3 = Theme.SubText,
	TextXAlignment = Enum.TextXAlignment.Center,
	LayoutOrder = nextOrder(),
})

selectTab(tabs[1])

--------------------------------------------------------------------
-- MENU OPEN / CLOSE + DRAGGING
--------------------------------------------------------------------
local menuOpen = false
local function setMenu(open)
	menuOpen = open
	modalButton.Modal = open
	if open then
		Main.Visible = true
		mainScale.Scale = 0.9
		Main.GroupTransparency = 1
		tween(mainScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		tween(Main, 0.3, { GroupTransparency = 0 })
	else
		tween(mainScale, 0.25, { Scale = 0.92 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		tween(Main, 0.25, { GroupTransparency = 1 }).Completed:Connect(function()
			if not menuOpen then
				Main.Visible = false
			end
		end)
	end
end

closeBtn.MouseButton1Click:Connect(function()
	setMenu(false)
end)
closeBtn.MouseEnter:Connect(function()
	tween(closeBtn, 0.15, { BackgroundColor3 = Theme.Danger, TextColor3 = Color3.new(1, 1, 1) })
end)
closeBtn.MouseLeave:Connect(function()
	tween(closeBtn, 0.15, { BackgroundColor3 = Theme.Element, TextColor3 = Theme.SubText })
end)

do
	local dragging, dragStart, startPos = false, nil, nil
	TopBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = Main.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	track(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			tween(Main, 0.08, {
				Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y),
			})
		end
	end))
end

--------------------------------------------------------------------
-- KEYBOARD
--------------------------------------------------------------------
track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard or capturingKey then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Settings.MenuKey then
		setMenu(not menuOpen)
		return
	end
	if gameProcessed then
		return
	end
	for name, key in pairs(Settings.Keybinds) do
		if key == input.KeyCode then
			setFeature(name, not State[name])
		end
	end
end))

--------------------------------------------------------------------
-- UNLOAD
--------------------------------------------------------------------
unload = function()
	Settings.Notifications = false
	for name in pairs(State) do
		setFeature(name, false)
	end
	restoreCollisions()
	cleanupFly()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	gui:Destroy()
end

--------------------------------------------------------------------
-- START
--------------------------------------------------------------------
Main.Visible = false
setMenu(true)
notify("Grex Hub loaded", "Press RightShift to toggle the menu", true)
