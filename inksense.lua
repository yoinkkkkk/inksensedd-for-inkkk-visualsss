local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local LocalPlayer = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
local ConfigState
local ScriptActive = true
local OwnedConnections = {}
local OwnedThreads = {}
local DisabledExternalConnections = {}
local DisabledExternalConnectionSet = {}
local function TrackConn(conn)
	if conn then table.insert(OwnedConnections, conn) end
	return conn
end
local function TrackThread(thread)
	if thread then table.insert(OwnedThreads, thread) end
	return thread
end
local function DisconnectAllOwned()
	ScriptActive = false
	pcall(function() RunService:UnbindFromRenderStep("InksenseFog") end)
	pcall(function() RunService:UnbindFromRenderStep("InksenseFogLate") end)
	for _, thread in ipairs(OwnedThreads) do
		pcall(function() task.cancel(thread) end)
	end
	OwnedThreads = {}
	for _, conn in ipairs(OwnedConnections) do
		pcall(function() if conn.Connected then conn:Disconnect() end end)
	end
	OwnedConnections = {}
	for _, conn in ipairs(DisabledExternalConnections) do
		pcall(function() conn:Enable() end)
	end
	DisabledExternalConnections = {}
	DisabledExternalConnectionSet = {}
end
if type(env._InksenseUnload) == "function" then
	pcall(function() env._InksenseUnload(false) end)
end
if env._InksenseESP and env._InksenseESP.Parent then
	pcall(function() env._InksenseESP:Destroy() end)
end
env._InksenseESP = nil
if env._InksenseUI and env._InksenseUI.Parent then
	pcall(function() env._InksenseUI:Destroy() end)
end
env._InksenseUI = nil
local OriginalCamera = workspace.CurrentCamera
local OriginalCameraSettings = {
	FieldOfView = OriginalCamera and OriginalCamera.FieldOfView or 70,
	CameraType = OriginalCamera and OriginalCamera.CameraType or Enum.CameraType.Custom,
	DevCameraOcclusionMode = LocalPlayer.DevCameraOcclusionMode,
	CameraMaxZoomDistance = LocalPlayer.CameraMaxZoomDistance,
}
local function RandomName(len)
	local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	local res = ""
	for i = 1, (len or 16) do
		local r = math.random(1, #chars)
		res = res .. chars:sub(r, r)
	end
	return res
end
local function ProtectAndParent(gui)
	local p = (syn and syn.protect_gui) or protect_gui or protectgui
	if type(p) == "function" then pcall(p, gui) end
	local ok, hui = pcall(function() return gethui and gethui() end)
	if ok and hui then gui.Parent = hui else gui.Parent = CoreGui end
	env._InksenseUI = gui
end
local function ShieldTextBox(tb)
	if type(getconnections) == "function" then
		for _, conn in ipairs(getconnections(UserInputService.TextBoxFocused)) do
			pcall(function()
				if conn.Function and not isexecutorclosure(conn.Function) then
					if not DisabledExternalConnectionSet[conn] then
						DisabledExternalConnectionSet[conn] = true
						table.insert(DisabledExternalConnections, conn)
					end
					conn:Disable()
				end
			end)
		end
	end
	return tb
end
local layoutOrderCounters = setmetatable({}, { __mode = "k" })
local function Create(class, props)
	local inst = Instance.new(class)
	inst.Name = RandomName(14)
	for k, v in pairs(props or {}) do if k ~= "Parent" then inst[k] = v end end
	local parent = props and props.Parent
	if parent and inst:IsA("GuiObject") and parent:FindFirstChildOfClass("UIListLayout") then
		local nextOrder = layoutOrderCounters[parent] or 0
		if props.LayoutOrder == nil then
			inst.LayoutOrder = nextOrder
		else
			nextOrder = math.max(nextOrder, tonumber(props.LayoutOrder) or 0)
		end
		layoutOrderCounters[parent] = math.max(nextOrder + 1, inst.LayoutOrder + 1)
	end
	if class == "TextBox" then ShieldTextBox(inst) end
	if parent then inst.Parent = parent end
	return inst
end
local function MakeDraggable(frame, header)
	local dragging = false
	local dragInput, dragStart, startPos
	TrackConn(header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
			local conn
			conn = TrackConn(input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					conn:Disconnect()
				end
			end))
		end
	end))
	TrackConn(header.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then dragInput = input end
	end))
	TrackConn(UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
end
local function MakeOmniResizable(frame)
	local resizing = false
	local direction = ""
	local dragStart = Vector3.new()
	local startSize = UDim2.new()
	local startPos = UDim2.new()
	local MIN_X, MIN_Y = 500, 380
	local thickness = 6
	local zones = {
		T  = Create("TextButton", { Text = "", Size = UDim2.new(1, -thickness*2, 0, thickness), Position = UDim2.new(0, thickness, 0, 0), BackgroundTransparency = 1, ZIndex = 65, Parent = frame }),
		B  = Create("TextButton", { Text = "", Size = UDim2.new(1, -thickness*2, 0, thickness), Position = UDim2.new(0, thickness, 1, -thickness), BackgroundTransparency = 1, ZIndex = 65, Parent = frame }),
		L  = Create("TextButton", { Text = "", Size = UDim2.new(0, thickness, 1, -thickness*2), Position = UDim2.new(0, 0, 0, thickness), BackgroundTransparency = 1, ZIndex = 65, Parent = frame }),
		R  = Create("TextButton", { Text = "", Size = UDim2.new(0, thickness, 1, -thickness*2), Position = UDim2.new(1, -thickness, 0, thickness), BackgroundTransparency = 1, ZIndex = 65, Parent = frame }),
		TL = Create("TextButton", { Text = "", Size = UDim2.fromOffset(thickness, thickness), Position = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1, ZIndex = 66, Parent = frame }),
		TR = Create("TextButton", { Text = "", Size = UDim2.fromOffset(thickness, thickness), Position = UDim2.new(1, -thickness, 0, 0), BackgroundTransparency = 1, ZIndex = 66, Parent = frame }),
		BL = Create("TextButton", { Text = "", Size = UDim2.fromOffset(thickness, thickness), Position = UDim2.new(0, 0, 1, -thickness), BackgroundTransparency = 1, ZIndex = 66, Parent = frame }),
		BR = Create("TextButton", { Text = "", Size = UDim2.fromOffset(thickness, thickness), Position = UDim2.new(1, -thickness, 1, -thickness), BackgroundTransparency = 1, ZIndex = 66, Parent = frame })
	}
	TrackConn(frame:GetPropertyChangedSignal("Size"):Connect(function()
		zones.B.Position = UDim2.new(0, thickness, 1, -thickness)
		zones.R.Position = UDim2.new(1, -thickness, 0, thickness)
		zones.TR.Position = UDim2.new(1, -thickness, 0, 0)
		zones.BL.Position = UDim2.new(0, 0, 1, -thickness)
		zones.BR.Position = UDim2.new(1, -thickness, 1, -thickness)
	end))
	local function bindZone(dir, inst)
		TrackConn(inst.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				resizing = true
				direction = dir
				dragStart = input.Position
				startSize = frame.Size
				startPos = frame.Position
				local conn
				conn = TrackConn(UserInputService.InputEnded:Connect(function(ended)
					if ended.UserInputType == Enum.UserInputType.MouseButton1 then
						resizing = false
						direction = ""
						conn:Disconnect()
					end
				end))
			end
		end))
	end
	for dir, inst in pairs(zones) do bindZone(dir, inst) end
	TrackConn(UserInputService.InputChanged:Connect(function(input)
		if resizing and input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - dragStart
			local newW, newH = startSize.X.Offset, startSize.Y.Offset
			local posW, posH = startPos.X.Offset, startPos.Y.Offset
			if direction:find("R") then newW = math.max(MIN_X, startSize.X.Offset + delta.X)
			elseif direction:find("L") then
				local potW = startSize.X.Offset - delta.X
				if potW >= MIN_X then newW = potW; posW = startPos.X.Offset + delta.X
				else posW = startPos.X.Offset + (startSize.X.Offset - MIN_X); newW = MIN_X end
			end
			if direction:find("B") then newH = math.max(MIN_Y, startSize.Y.Offset + delta.Y)
			elseif direction:find("T") then
				local potH = startSize.Y.Offset - delta.Y
				if potH >= MIN_Y then newH = potH; posH = startPos.Y.Offset + delta.Y
				else posH = startPos.Y.Offset + (startSize.Y.Offset - MIN_Y); newH = MIN_Y end
			end
			frame.Size = UDim2.new(startSize.X.Scale, newW, startSize.Y.Scale, newH)
			frame.Position = UDim2.new(startPos.X.Scale, posW, startPos.Y.Scale, posH)
		end
	end))
end
local Theme = {
	Black = Color3.fromRGB(12, 12, 12),
	OuterBorder = Color3.fromRGB(48, 48, 48),
	MidBorder = Color3.fromRGB(28, 28, 28),
	MainBg = Color3.fromRGB(20, 20, 20),
	GroupBg = Color3.fromRGB(16, 16, 16),
	SidebarBg = Color3.fromRGB(12, 12, 12),
	Accent = Color3.fromRGB(161, 207, 47),
	AccentDark = Color3.fromRGB(115, 150, 32),
	UIAccent = Color3.fromRGB(161, 207, 47),
	UIAccentDark = Color3.fromRGB(115, 150, 32),
	Text = Color3.fromRGB(215, 215, 215),
	TextDim = Color3.fromRGB(130, 130, 130),
	ControlTop = Color3.fromRGB(35, 35, 35),
	ControlBottom = Color3.fromRGB(25, 25, 25),
	CheckOffTop = Color3.fromRGB(50, 50, 50),
	CheckOffBottom = Color3.fromRGB(36, 36, 36)
}
local GUI_FONT = Enum.Font.Arial
local GUI_FONT_BOLD = Enum.Font.ArialBold
local Library = {}
Library.__index = Library
local function BuildTabIcon(parent, kind)
	local holder = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.42, 0), Size = UDim2.fromOffset(36, 36), BackgroundTransparency = 1, ZIndex = 25, Parent = parent })
	local parts = { frames = {}, strokes = {} }
	local grey = Color3.fromRGB(130, 130, 130)
	local function line(x, y, w, h, rot)
		local f = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = grey, BorderSizePixel = 0, Rotation = rot or 0, ZIndex = 26, Parent = holder })
		table.insert(parts.frames, f)
		return f
	end
	local function ring(x, y, w, h, thickness)
		local r = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ZIndex = 26, Parent = holder })
		Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = r })
		local st = Create("UIStroke", { Color = grey, Thickness = thickness or 1.6, Parent = r })
		table.insert(parts.strokes, st)
		return r
	end
	if kind == "Rebell" then
		local outer = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(18, 18), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, ZIndex = 26, Parent = holder })
		Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = outer })
		local outerSt = Create("UIStroke", { Color = grey, Thickness = 2.2, Parent = outer })
		table.insert(parts.strokes, outerSt)
		local inner = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(18, 18), Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 1, ZIndex = 26, Parent = holder })
		Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = inner })
		local innerSt = Create("UIStroke", { Color = grey, Thickness = 1.8, Parent = inner })
		table.insert(parts.strokes, innerSt)
		line(18, 5, 2.2, 7, 0)   
		line(18, 31, 2.2, 7, 0)  
		line(5, 18, 7, 2.2, 0)   
		line(31, 18, 7, 2.2, 0)  
	elseif kind == "Visuals" then
		ring(18, 18, 12, 12, 1.8)
		for angle = 0, 7 do local a = math.rad(angle * 45); line(18 + math.cos(a) * 11.5, 18 + math.sin(a) * 11.5, 5, 1.8, angle * 45) end
	elseif kind == "Settings" then
		ring(18, 18, 15, 15, 1.8); ring(18, 18, 6, 6, 1.5)
		for angle = 0, 7 do local a = math.rad(angle * 45); line(18 + math.cos(a) * 10.5, 18 + math.sin(a) * 10.5, 4.5, 2.2, angle * 45) end
	elseif kind == "Configs" then
		for i = 0, 2 do local card = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 15 + i * 2.5, 0, 15 + i * 2.5), Size = UDim2.fromOffset(15, 18), BackgroundColor3 = Theme.SidebarBg, BorderSizePixel = 0, Rotation = -5 + i * 5, ZIndex = 26 + i, Parent = holder }); local st = Create("UIStroke", { Color = grey, Thickness = 1.4, Parent = card }); table.insert(parts.strokes, st) end
		line(19, 17, 8, 1.5, 5); line(19, 20, 8, 1.5, 5)
	elseif kind == "Player" then
		local head = Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(18, 9.5),
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = grey,
			BorderSizePixel = 0,
			ZIndex = 28,
			Parent = holder
		})
		Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = head })
		table.insert(parts.frames, head)
		local body = Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(18, 14),
			Size = UDim2.fromOffset(23, 17),
			BackgroundColor3 = grey,
			BorderSizePixel = 0,
			ZIndex = 27,
			Parent = holder
		})
		Create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = body })
		table.insert(parts.frames, body)
	elseif kind == "Misc" then
		line(18, 9, 22, 1.6, 0); line(18, 18, 22, 1.6, 0); line(18, 27, 22, 1.6, 0)
		for _, spec in ipairs({{11,9},{23,18},{15,27}}) do
			local knob = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(spec[1], spec[2]), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = Theme.SidebarBg, BorderSizePixel = 0, ZIndex = 27, Parent = holder })
			Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = knob })
			local knobStroke = Create("UIStroke", { Color = grey, Thickness = 1.5, Parent = knob })
			table.insert(parts.strokes, knobStroke)
		end
	elseif kind == "Games" then
		local body = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(18, 18), Size = UDim2.fromOffset(26, 16), BackgroundTransparency = 1, ZIndex = 26, Parent = holder }); Create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = body }); local st = Create("UIStroke", { Color = grey, Thickness = 1.8, Parent = body }); table.insert(parts.strokes, st); line(11, 18, 6, 2, 0); line(11, 18, 2, 6, 0); local b1 = line(24, 16, 3, 3, 0); Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = b1 }); local b2 = line(27, 20, 3, 3, 0); Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = b2 })
	end
	return parts
end
function Library.new()
	local self = setmetatable({}, Library); self.Tabs = {}; self.ActiveTab = nil; self.OpenPicker = nil
	local gui = Create("ScreenGui", { ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Global, DisplayOrder = 2147483647, IgnoreGuiInset = true }); ProtectAndParent(gui); self.Gui = gui
	local outerFrame = Create("Frame", { Size = UDim2.new(0, 740, 0, 590), Position = UDim2.new(0.5, -370, 0.5, -295), BackgroundColor3 = Theme.Black, BorderSizePixel = 0, Visible = true, ZIndex = 10, Parent = gui }); self.MainFrame = outerFrame
	local border1 = Create("Frame", { Size = UDim2.new(1, -2, 1, -2), Position = UDim2.new(0, 1, 0, 1), BackgroundColor3 = Theme.OuterBorder, BorderSizePixel = 0, ZIndex = 11, Parent = outerFrame })
	local border2 = Create("Frame", { Size = UDim2.new(1, -2, 1, -2), Position = UDim2.new(0, 1, 0, 1), BackgroundColor3 = Theme.MidBorder, BorderSizePixel = 0, ZIndex = 12, Parent = border1 })
	local border3 = Create("Frame", { Size = UDim2.new(1, -6, 1, -6), Position = UDim2.new(0, 3, 0, 3), BackgroundColor3 = Theme.OuterBorder, BorderSizePixel = 0, ZIndex = 13, Parent = border2 })
	local mainInner = Create("Frame", { Size = UDim2.new(1, -2, 1, -2), Position = UDim2.new(0, 1, 0, 1), BackgroundColor3 = Theme.MainBg, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 14, Parent = border3 })
	local rainbowClip = Create("Frame", { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1, ClipsDescendants = true, BorderSizePixel = 0, ZIndex = 50, Parent = mainInner })
	local rainbowStrip = Create("Frame", { Position = UDim2.new(-1, 0, 0, 0), Size = UDim2.new(2, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 51, Parent = rainbowClip })
	Create("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0.00, Color3.fromRGB(55, 177, 218)), ColorSequenceKeypoint.new(0.16, Color3.fromRGB(204, 70, 188)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(204, 227, 53)), ColorSequenceKeypoint.new(0.50, Color3.fromRGB(55, 177, 218)), ColorSequenceKeypoint.new(0.66, Color3.fromRGB(204, 70, 188)), ColorSequenceKeypoint.new(0.83, Color3.fromRGB(204, 227, 53)), ColorSequenceKeypoint.new(1.00, Color3.fromRGB(55, 177, 218)) }), Parent = rainbowStrip })
	Create("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 0, 2), BackgroundColor3 = Theme.Black, BorderSizePixel = 0, ZIndex = 52, Parent = mainInner })
	local dragHeaderArea = Create("Frame", { Size = UDim2.new(1, 0, 0, 28), Position = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1, ZIndex = 15, Parent = mainInner })
	local rbProgress = 0; TrackConn(RunService.RenderStepped:Connect(function(dt) if outerFrame and outerFrame.Parent and outerFrame.Visible then rbProgress = (rbProgress + dt * 0.25) % 1; rainbowStrip.Position = UDim2.new(-1 + rbProgress, 0, 0, 0) end end))
	MakeDraggable(outerFrame, dragHeaderArea)
	MakeOmniResizable(outerFrame)
	local modalBypassBtn = nil
	local function SetModalUnlock(state)
		if state then
			if not modalBypassBtn then
				modalBypassBtn = Instance.new("TextButton")
				modalBypassBtn.Size = UDim2.fromOffset(0, 0)
				modalBypassBtn.Position = UDim2.fromOffset(0, 0)
				modalBypassBtn.Text = ""
				modalBypassBtn.BackgroundTransparency = 1
				modalBypassBtn.Modal = true
				modalBypassBtn.Parent = outerFrame
			end
		else
			if modalBypassBtn then modalBypassBtn:Destroy() modalBypassBtn = nil end
		end
	end

	-- Minimize / restore system -------------------------------------------------
	-- The floating badge is a single TextButton. Keeping the rich text on the
	-- button itself means mouse/touch input is never lost to child labels.
	local minimizeButton = Create("TextButton", {
		Size = UDim2.fromOffset(25, 20),
		Position = UDim2.new(1, -34, 0, 4),
		BackgroundColor3 = Theme.GroupBg,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "−",
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 70,
		Parent = mainInner
	})
	Create("UICorner", { CornerRadius = UDim.new(0, 4), Parent = minimizeButton })
	Create("UIStroke", { Color = Color3.fromRGB(58, 58, 58), Thickness = 1, Parent = minimizeButton })

	local ICON_SIZE = 50
	local ICON_EDGE_PADDING = 10
	local DRAG_THRESHOLD = 7
	local floatingButton = Create("TextButton", {
		Name = "InksenseFloatingButton",
		AnchorPoint = Vector2.new(0, 0),
		Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
		Position = UDim2.fromOffset(ICON_EDGE_PADDING, ICON_EDGE_PADDING),
		BackgroundColor3 = Color3.fromRGB(16, 20, 28),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = true,
		Selectable = false,
		RichText = true,
		Text = '<font color="#F2F2F2">I</font><font color="#8CC14D">S</font>',
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = false,
		Visible = false,
		ZIndex = 2000,
		Parent = gui
	})
	-- The reference uses a near-square radius (about 18% of the side),
	-- a dark flat center, and a stronger cyan -> violet -> lime outline.
	Create("UICorner", { CornerRadius = UDim.new(0, 10), Parent = floatingButton })
	local floatingStroke = Create("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Thickness = 2.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = floatingButton
	})
	-- Keep the top-strip cyan, pink and lime hues, arranged as one reference-style sweep.
	local floatingGradient = Create("UIGradient", {
		Rotation = 0,
		Color = ColorSequence.new({
			-- One clean cyan -> violet/pink -> lime sweep, closer to the reference icon.
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(55, 177, 218)),
			ColorSequenceKeypoint.new(0.28, Color3.fromRGB(126, 128, 198)),
			ColorSequenceKeypoint.new(0.52, Color3.fromRGB(204, 70, 188)),
			ColorSequenceKeypoint.new(0.78, Color3.fromRGB(218, 183, 70)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(204, 227, 53))
		}),
		Parent = floatingStroke
	})

	-- Rotate the stroke gradient continuously while the floating icon is shown.
	-- The loop closes at 360 degrees, so the movement has no reset/jump.
	local floatingGradientRotation = 0
	TrackConn(RunService.RenderStepped:Connect(function(dt)
		if not floatingButton.Visible then return end
		floatingGradientRotation = (floatingGradientRotation + dt * 42) % 360
		floatingGradient.Rotation = floatingGradientRotation
	end))

	local floatingDragState = nil

	local function GetViewportSize()
		local camera = workspace.CurrentCamera
		if camera then return camera.ViewportSize end
		return Vector2.new(1920, 1080)
	end

	local function ClampFloatingPosition(position)
		local viewport = GetViewportSize()
		local minX = math.min(ICON_EDGE_PADDING, math.max(0, viewport.X - ICON_SIZE))
		local minY = math.min(ICON_EDGE_PADDING, math.max(0, viewport.Y - ICON_SIZE))
		local maxX = math.max(minX, viewport.X - ICON_SIZE - ICON_EDGE_PADDING)
		local maxY = math.max(minY, viewport.Y - ICON_SIZE - ICON_EDGE_PADDING)
		return Vector2.new(
			math.clamp(position.X, minX, maxX),
			math.clamp(position.Y, minY, maxY)
		)
	end

	local function SetFloatingPosition(position)
		local clamped = ClampFloatingPosition(position)
		-- Always use offset-only coordinates. Never mix AbsolutePosition with
		-- ScreenGui offsets: that was the source of the previous jump on drag.
		floatingButton.Position = UDim2.fromOffset(
			math.floor(clamped.X + 0.5),
			math.floor(clamped.Y + 0.5)
		)
	end

	local function PlaceFloatingButtonAtMenuCenter()
		-- Place the floating icon exactly over the center of the window being
		-- minimized. Recalculate on every minimize so moving/resizing the GUI
		-- before closing is always reflected in the icon's initial position.
		local menuTopLeft = outerFrame.AbsolutePosition
		local menuSize = outerFrame.AbsoluteSize
		local menuCenter = menuTopLeft + (menuSize / 2)
		SetFloatingPosition(menuCenter - Vector2.new(ICON_SIZE / 2, ICON_SIZE / 2))
	end

	local function SetMenuVisible(isVisible)
		isVisible = (isVisible == true)
		if isVisible then
			-- Cancel an in-progress drag if the keyboard opens the menu.
			floatingDragState = nil
		else
			PlaceFloatingButtonAtMenuCenter()
			if self.OpenPicker then self.OpenPicker.Visible = false end
			if self.OpenDropdown and self.OpenDropdown.Close then
				pcall(self.OpenDropdown.Close)
			end
		end
		outerFrame.Visible = isVisible
		floatingButton.Visible = not isVisible
		SetModalUnlock(isVisible)
	end

	TrackConn(minimizeButton.Activated:Connect(function()
		if outerFrame.Visible then SetMenuVisible(false) end
	end))

	local function BeginFloatingDrag(input)
		if not floatingButton.Visible or floatingDragState then return end
		local inputType = input.UserInputType
		if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
			return
		end
		local currentPosition = floatingButton.Position
		local pointerPosition
		if inputType == Enum.UserInputType.MouseButton1 then
			-- MouseButton1.Position can be zero on some clients; use the live
			-- mouse location for both the start and all later movement samples.
			pointerPosition = UserInputService:GetMouseLocation()
		else
			pointerPosition = Vector2.new(input.Position.X, input.Position.Y)
		end
		floatingDragState = {
			inputType = inputType,
			inputObject = input,
			startPointer = pointerPosition,
			startButton = Vector2.new(currentPosition.X.Offset, currentPosition.Y.Offset),
			moved = false
		}
	end

	local function UpdateFloatingDrag(screenPosition)
		local state = floatingDragState
		if not state then return end
		local pointer = Vector2.new(screenPosition.X, screenPosition.Y)
		local delta = pointer - state.startPointer
		if not state.moved then
			if delta.Magnitude < DRAG_THRESHOLD then return end
			state.moved = true
		end
		SetFloatingPosition(state.startButton + delta)
	end

	local function EndFloatingDrag(input, expectedType)
		local state = floatingDragState
		if not state then return end
		if state.inputType ~= expectedType then return end
		if expectedType == Enum.UserInputType.MouseButton1 then
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		elseif expectedType == Enum.UserInputType.Touch then
			if input.UserInputType ~= Enum.UserInputType.Touch then return end
			if state.inputObject and input ~= state.inputObject then return end
		end
		floatingDragState = nil
		-- Only a stationary press/release restores the window. A drag never does.
		if not state.moved then SetMenuVisible(true) end
	end

	TrackConn(floatingButton.InputBegan:Connect(BeginFloatingDrag))

	-- Mouse movement is global so releasing outside the icon still ends cleanly.
	TrackConn(UserInputService.InputChanged:Connect(function(input)
		local state = floatingDragState
		if state and state.inputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement then
			UpdateFloatingDrag(UserInputService:GetMouseLocation())
		end
	end))
	TrackConn(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			EndFloatingDrag(input, Enum.UserInputType.MouseButton1)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			EndFloatingDrag(input, Enum.UserInputType.Touch)
		end
	end))

	-- Touch has its own movement signal; the original touch object is matched
	-- so a second finger cannot hijack the current drag.
	TrackConn(UserInputService.TouchMoved:Connect(function(input)
		local state = floatingDragState
		if state and state.inputType == Enum.UserInputType.Touch
			and input == state.inputObject then
			UpdateFloatingDrag(input.Position)
		end
	end))
	TrackConn(UserInputService.TouchEnded:Connect(function(input)
		EndFloatingDrag(input, Enum.UserInputType.Touch)
	end))

	TrackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not gameProcessed and (input.KeyCode == Enum.KeyCode.Insert or input.KeyCode == Enum.KeyCode.Delete) then
			SetMenuVisible(not outerFrame.Visible)
		end
	end))
	SetModalUnlock(outerFrame.Visible)
	local sidebar = Create("Frame", { Size = UDim2.new(0, 96, 1, -3), Position = UDim2.new(0, 0, 0, 3), BackgroundColor3 = Theme.SidebarBg, BorderSizePixel = 0, ZIndex = 15, Parent = mainInner }); self.Sidebar = sidebar
	Create("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BackgroundColor3 = Theme.OuterBorder, BorderSizePixel = 0, ZIndex = 16, Parent = sidebar }); Create("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -2, 0, 0), BackgroundColor3 = Theme.Black, BorderSizePixel = 0, ZIndex = 16, Parent = sidebar })
	local pagesHolder = Create("Frame", { Size = UDim2.new(1, -96, 1, -3), Position = UDim2.new(0, 96, 0, 3), BackgroundTransparency = 1, ZIndex = 14, Parent = mainInner }); self.PagesHolder = pagesHolder
	self:CreateColorPickerPopup(); self:ShowLoadNotification(); return self
end
function Library:ShowLoadNotification()
	local enabled = true
	local duration = 18
	if type(ConfigState) == "table" then
		if ConfigState.UI_NotifEnabled == false then return end
		duration = math.clamp(tonumber(ConfigState.UI_NotifDuration) or 18, 1, 30)
	end
	local notification = Create("CanvasGroup", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 330, 0, 18), Size = UDim2.fromOffset(292, 70), BackgroundColor3 = Color3.fromRGB(16, 17, 17), BorderSizePixel = 0, ZIndex = 300, Parent = self.Gui }); Create("UICorner", { CornerRadius = UDim.new(0, 3), Parent = notification }); Create("UIStroke", { Color = Color3.fromRGB(61, 64, 63), Thickness = 1, Parent = notification }); Create("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = Theme.UIAccent, BorderSizePixel = 0, ZIndex = 302, Parent = notification })
	local notifIcon = Create("Frame", { Position = UDim2.fromOffset(16, 20), Size = UDim2.fromOffset(29, 29), BackgroundColor3 = Color3.fromRGB(31, 40, 23), BorderSizePixel = 0, ZIndex = 302, Parent = notification }); Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = notifIcon }); Create("UIStroke", { Color = Color3.fromRGB(87, 118, 49), Thickness = 1, Parent = notifIcon }); Create("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 15, TextColor3 = Theme.UIAccent, Text = "✓", ZIndex = 303, Parent = notifIcon })
	Create("TextLabel", { Position = UDim2.fromOffset(56, 10), Size = UDim2.new(1, -65, 0, 19), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.UIAccent, Text = "inksense", ZIndex = 303, Parent = notification }); Create("TextLabel", { Position = UDim2.fromOffset(56, 30), Size = UDim2.new(1, -65, 0, 15), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.Text, Text = "script has loaded!", ZIndex = 303, Parent = notification })
	TweenService:Create(notification, TweenInfo.new(0.48, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.new(1, -18, 0, 18) }):Play()
	TrackThread(task.delay(duration, function() if notification and notification.Parent then TweenService:Create(notification, TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Position = UDim2.new(1, 330, 0, 18), GroupTransparency = 1 }):Play() end end))
end
function Library:ShowUnloadNotification(parent)
	local notificationGui = Instance.new("ScreenGui")
	notificationGui.Name = "InksenseUnloadNotification"
	notificationGui.ResetOnSpawn = false
	notificationGui.IgnoreGuiInset = true
	notificationGui.DisplayOrder = 2147483647
	local protect = (syn and syn.protect_gui) or protect_gui or protectgui
	if type(protect) == "function" then pcall(protect, notificationGui) end
	pcall(function() notificationGui.Parent = parent or CoreGui end)
	if not notificationGui.Parent then
		pcall(function() notificationGui.Parent = CoreGui end)
	end
	if not notificationGui.Parent then return end
	local notification = Create("CanvasGroup", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 330, 0, 18), Size = UDim2.fromOffset(292, 70), BackgroundColor3 = Color3.fromRGB(16, 17, 17), BorderSizePixel = 0, ZIndex = 300, Parent = notificationGui })
	Create("UICorner", { CornerRadius = UDim.new(0, 3), Parent = notification })
	Create("UIStroke", { Color = Color3.fromRGB(61, 64, 63), Thickness = 1, Parent = notification })
	Create("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = Theme.UIAccent, BorderSizePixel = 0, ZIndex = 302, Parent = notification })
	local notifIcon = Create("Frame", { Position = UDim2.fromOffset(16, 20), Size = UDim2.fromOffset(29, 29), BackgroundColor3 = Color3.fromRGB(43, 24, 24), BorderSizePixel = 0, ZIndex = 302, Parent = notification })
	Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = notifIcon })
	Create("UIStroke", { Color = Color3.fromRGB(132, 62, 62), Thickness = 1, Parent = notifIcon })
	Create("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 18, TextColor3 = Color3.fromRGB(231, 91, 91), Text = "×", ZIndex = 303, Parent = notifIcon })
	Create("TextLabel", { Position = UDim2.fromOffset(56, 10), Size = UDim2.new(1, -65, 0, 19), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.UIAccent, Text = "inksense", ZIndex = 303, Parent = notification })
	Create("TextLabel", { Position = UDim2.fromOffset(56, 28), Size = UDim2.new(1, -65, 0, 31), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, TextWrapped = true, TextColor3 = Theme.Text, Text = "you unloaded the script.\nbye bye...", ZIndex = 303, Parent = notification })
	TweenService:Create(notification, TweenInfo.new(0.48, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.new(1, -18, 0, 18) }):Play()
	task.delay(18, function()
		if notification and notification.Parent then
			TweenService:Create(notification, TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Position = UDim2.new(1, 330, 0, 18), GroupTransparency = 1 }):Play()
			task.delay(0.4, function() pcall(function() notificationGui:Destroy() end) end)
		else
			pcall(function() notificationGui:Destroy() end)
		end
	end)
end
function Library:CreateColorPickerPopup()
	local popup = Create("Frame", { Size = UDim2.fromOffset(250, 525), Position = UDim2.fromOffset(350, 250), BackgroundColor3 = Color3.fromRGB(8, 8, 8), BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(52, 52, 52), Visible = false, ZIndex = 2000000, Parent = self.Gui })
	self.OpenPicker = popup
	local pBorder = Create("Frame", { Size = UDim2.new(1, -2, 1, -2), Position = UDim2.fromOffset(1, 1), BackgroundColor3 = Color3.fromRGB(42, 42, 42), BorderSizePixel = 0, ZIndex = 2000001, Parent = popup })
	local pInner = Create("Frame", { Size = UDim2.new(1, -2, 1, -2), Position = UDim2.fromOffset(1, 1), BackgroundColor3 = Color3.fromRGB(13, 13, 13), BorderSizePixel = 0, ZIndex = 2000002, Parent = pBorder })
	local pHeader = Create("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Color3.fromRGB(10, 10, 10), BorderSizePixel = 0, ZIndex = 2000003, Parent = pInner })
	Create("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = Color3.fromRGB(56, 56, 56), BorderSizePixel = 0, ZIndex = 2000004, Parent = pHeader })
	Create("TextLabel", { Size = UDim2.new(1, -10, 1, 0), Position = UDim2.fromOffset(8, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.Text, Text = "Color Picker", ZIndex = 2000004, Parent = pHeader })
	MakeDraggable(popup, pHeader)
	local svBox = Create("ImageButton", { Size = UDim2.fromOffset(232, 110), Position = UDim2.fromOffset(9, 30), BackgroundColor3 = Color3.fromHSV(0, 1, 1), AutoButtonColor = false, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(58, 58, 58), ZIndex = 2000003, Parent = pInner })
	local satGradFrame = Create("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 2000004, Parent = svBox })
	Create("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }), Parent = satGradFrame })
	local valGradFrame = Create("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 2000005, Parent = svBox })
	Create("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1,1,1), Color3.new(0,0,0)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }), Parent = valGradFrame })
	local svMarker = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 1, ZIndex = 2000007, Parent = svBox })
	Create("UIStroke", { Color = Color3.fromRGB(255, 255, 255), Thickness = 1, Parent = svMarker })
	local hueBar = Create("ImageButton", { Size = UDim2.fromOffset(232, 10), Position = UDim2.fromOffset(9, 147), BackgroundColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(58, 58, 58), ZIndex = 2000003, Parent = pInner })
	Create("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255,0,0)), ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255,255,0)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0,255,0)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0,255,255)), ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0,0,255)), ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255,0,255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255,0,0)) }), Parent = hueBar })
	local hueMarker = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(3, 14), Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = Color3.fromRGB(255,255,255), BorderSizePixel = 0, ZIndex = 2000006, Parent = hueBar })
	Create("UIStroke", { Color = Color3.fromRGB(0,0,0), Thickness = 1, Parent = hueMarker })
	local function CreatePickSlider(txt, posY, defaultVal)
		local holder = Create("Frame", { Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(9, posY), BackgroundTransparency = 1, ZIndex = 2000003, Parent = pInner })
		Create("TextLabel", { Size = UDim2.new(0, 125, 1, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Left, Text = txt, ZIndex = 2000004, Parent = holder })
		local sBar = Create("TextButton", { Size = UDim2.new(1, -157, 0, 7), Position = UDim2.fromOffset(128, 6), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), Text = "", AutoButtonColor = false, ZIndex = 2000004, Parent = holder })
		local sFill = Create("Frame", { Size = UDim2.fromScale(defaultVal / 100, 1), BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 2000005, Parent = sBar })
		local sFillGrad = Create("UIGradient", { Rotation = 90, Parent = sFill })
		local sVal = Create("TextLabel", { Size = UDim2.new(0, 26, 1, 0), Position = UDim2.new(1, -26, 0, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Right, Text = tostring(defaultVal).."%", ZIndex = 2000004, Parent = holder })
		return sBar, sFillGrad, function(v) sFill.Size = UDim2.fromScale(v/100, 1) sVal.Text = tostring(v).."%" end, holder
	end
	local alphaBar, alphaGrad, setAlphaVal = CreatePickSlider("Color Transparency", 167, 100)
	local textDimBar, dimGrad, setTextDimVal = CreatePickSlider("Text Shadow Dim", 190, 50)
	local textLightBar, lightGrad, setTextLightVal = CreatePickSlider("Text Brightness", 213, 85)
	local previewBox = Create("Frame", { Position = UDim2.fromOffset(9, 239), Size = UDim2.fromOffset(26, 20), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), ZIndex = 2000003, Parent = pInner })
	Create("TextLabel", { Position = UDim2.fromOffset(40, 239), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.TextDim, Text = "HEX", ZIndex = 2000003, Parent = pInner })
	local hexBox = Create("TextBox", { Size = UDim2.fromOffset(56, 20), Position = UDim2.fromOffset(62, 239), BackgroundColor3 = Color3.fromRGB(12, 12, 12), BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0, 0, 0), Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.Text, Text = "#FFFFFF", ClearTextOnFocus = false, ZIndex = 2000003, Parent = pInner })
	local function MakeRgbField(lbl, posX)
		Create("TextLabel", { Position = UDim2.fromOffset(posX, 239), Size = UDim2.fromOffset(8, 20), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.TextDim, Text = lbl, ZIndex = 2000003, Parent = pInner })
		local b = Create("TextBox", { Position = UDim2.fromOffset(posX + 8, 239), Size = UDim2.fromOffset(22, 20), BackgroundColor3 = Color3.fromRGB(12, 12, 12), BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0, 0, 0), Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.Text, Text = "255", ClearTextOnFocus = false, ZIndex = 2000003, Parent = pInner })
		return b
	end
	local rBox = MakeRgbField("R", 126); local gBox = MakeRgbField("G", 160); local bBox = MakeRgbField("B", 194); local rgbList = { rBox, gBox, bBox }
	local textPreviewLabel = Create("TextLabel", { Position = UDim2.fromOffset(9, 267), Size = UDim2.new(1, -18, 0, 22), BackgroundColor3 = Color3.fromRGB(14, 14, 14), BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), Font = GUI_FONT, TextSize = 11, Text = "Sample Text (Dim / Light)", ZIndex = 2000003, Parent = pInner })
	local rbHolder = Create("Frame", { Size = UDim2.new(1, -18, 0, 140), Position = UDim2.fromOffset(9, 296), BackgroundTransparency = 1, ZIndex = 2000003, Parent = pInner })
	local rbBtn = Create("TextButton", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = "", ZIndex = 2000004, Parent = rbHolder })
	local rbOuter = Create("Frame", { Size = UDim2.fromOffset(8, 8), Position = UDim2.new(0, 2, 0.5, -4), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), ZIndex = 2000005, Parent = rbBtn })
	local rbFill = Create("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(36, 36, 36), BorderSizePixel = 0, ZIndex = 2000006, Parent = rbOuter })
	Create("TextLabel", { Size = UDim2.new(1, -18, 1, 0), Position = UDim2.new(0, 18, 0, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.Text, Text = "Rainbow Mode", ZIndex = 2000005, Parent = rbBtn })
	local speedBar, speedFill, setSpeedVisual = nil, nil, nil
	local sHolder = Create("Frame", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 20), BackgroundTransparency = 1, ZIndex = 2000004, Parent = rbHolder })
	Create("TextLabel", { Size = UDim2.new(0, 125, 1, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Left, Text = "Rainbow Speed", ZIndex = 2000005, Parent = sHolder })
	local sbOuter = Create("TextButton", { Size = UDim2.new(1, -147, 0, 7), Position = UDim2.fromOffset(128, 6), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), Text = "", AutoButtonColor = false, ZIndex = 2000005, Parent = sHolder })
	speedFill = Create("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Theme.UIAccent, BorderSizePixel = 0, ZIndex = 2000006, Parent = sbOuter })
	local svTxt = Create("TextLabel", { Size = UDim2.new(0, 26, 1, 0), Position = UDim2.new(1, -26, 0, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Right, Text = "50%", ZIndex = 2000005, Parent = sHolder })
	local mHolder = Create("Frame", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 46), BackgroundTransparency = 1, ZIndex = 2000004, Parent = rbHolder })
	Create("TextLabel", { Size = UDim2.new(0, 125, 1, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.TextDim, Text = "Rainbow Mode", ZIndex = 2000005, Parent = mHolder })
	local mbBox = Create("TextButton", { Size = UDim2.new(1, -147, 0, 16), Position = UDim2.fromOffset(128, 2), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.Text, Text = "Full Cyclic", AutoButtonColor = false, ZIndex = 2000005, Parent = mHolder })
	local mbList = Create("Frame", { Size = UDim2.fromOffset(95, 34), Position = UDim2.new(0, 0, 1, 1), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), Visible = false, ZIndex = 2000010, Parent = mbBox })
	local m1 = Create("TextButton", { Size = UDim2.new(1, 0, 0, 16), BackgroundColor3 = Color3.fromRGB(25,25,25), BorderSizePixel = 0, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.UIAccent, Text = "Full Cyclic", ZIndex = 2000011, Parent = mbList })
	local m2 = Create("TextButton", { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 17), BackgroundColor3 = Color3.fromRGB(25,25,25), BorderSizePixel = 0, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.Text, Text = "Custom Seq", ZIndex = 2000011, Parent = mbList })
	local seqHolder = Create("Frame", { Size = UDim2.new(1, 0, 0, 45), Position = UDim2.fromOffset(0, 72), BackgroundTransparency = 1, ZIndex = 2000004, Parent = rbHolder })
	Create("TextLabel", { Size = UDim2.new(1, 0, 0, 12), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Left, Text = "Custom Sequence Colors (1-6):", ZIndex = 2000005, Parent = seqHolder })
	local customSequenceColors = {Color3.fromRGB(255,0,0), Color3.fromRGB(255,255,0), Color3.fromRGB(0,255,0), Color3.fromRGB(0,255,255), Color3.fromRGB(0,0,255), Color3.fromRGB(255,0,255)}
	local customSwatches = {}
	for i = 1, 6 do
		local swOuter = Create("Frame", { Size = UDim2.fromOffset(20, 12), Position = UDim2.fromOffset((i-1)*34 + 2, 16), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), ZIndex = 2000005, Parent = seqHolder })
		local swBtn = Create("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = customSequenceColors[i], BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 2000006, Parent = swOuter })
		TrackConn(swBtn.MouseButton1Click:Connect(function()
			local col = Color3.fromHSV(h, s, v)
			customSequenceColors[i] = col
			swBtn.BackgroundColor3 = col
		end))
		table.insert(customSwatches, swBtn)
	end
	local applyBtn = Create("TextButton", { Size = UDim2.fromOffset(108, 24), Position = UDim2.fromOffset(9, 442), BackgroundColor3 = Theme.UIAccent, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(70, 90, 28), Font = GUI_FONT_BOLD, TextSize = 10, TextColor3 = Color3.new(0, 0, 0), Text = "Apply", AutoButtonColor = false, ZIndex = 2000004, Parent = pInner })
	local cancelBtn = Create("TextButton", { Size = UDim2.fromOffset(108, 24), Position = UDim2.fromOffset(125, 442), BackgroundColor3 = Color3.fromRGB(22, 22, 22), BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(58, 58, 58), Font = GUI_FONT_BOLD, TextSize = 10, TextColor3 = Color3.fromRGB(220, 220, 220), Text = "Cancel", AutoButtonColor = false, ZIndex = 2000004, Parent = pInner })
	local h, s, v, alpha, textDim, textLight = 0, 1, 1, 100, 50, 85
	local isRainbow, rainbowSpeed, rainbowMode = false, 50, "Full Cyclic"
	local backupState = {}
	local currentCallback, currentSwatch = nil, nil
	local activePickersData = {}
	local function UpdateColor(isInteractive)
		local baseCol = Color3.fromHSV(h, s, v)
		local r, g, b = math.floor(baseCol.R * 255 + 0.5), math.floor(baseCol.G * 255 + 0.5), math.floor(baseCol.B * 255 + 0.5)
		svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svMarker.Position = UDim2.fromScale(s, 1 - v)
		hueMarker.Position = UDim2.new(h, 0, 0.5, 0)
		previewBox.BackgroundColor3 = baseCol
		previewBox.BackgroundTransparency = (100 - alpha) / 100
		setAlphaVal(alpha); setTextDimVal(textDim); setTextLightVal(textLight)
		if not hexBox:IsFocused() then hexBox.Text = string.format("#%02X%02X%02X", r, g, b) end
		if not rBox:IsFocused() then rBox.Text = tostring(r) end
		if not gBox:IsFocused() then gBox.Text = tostring(g) end
		if not bBox:IsFocused() then bBox.Text = tostring(b) end
		alphaGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, baseCol), ColorSequenceKeypoint.new(1, baseCol:Lerp(Color3.new(0,0,0), 0.4)) })
		dimGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, baseCol), ColorSequenceKeypoint.new(1, Color3.new(0,0,0)) })
		lightGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1,1,1)), ColorSequenceKeypoint.new(1, baseCol) })
		local dimColor = Color3.new(baseCol.R * (textDim/100), baseCol.G * (textDim/100), baseCol.B * (textDim/100))
		local lightColor = Color3.new(math.clamp(baseCol.R + (1 - baseCol.R) * (textLight/100), 0, 1), math.clamp(baseCol.G + (1 - baseCol.G) * (textLight/100), 0, 1), math.clamp(baseCol.B + (1 - baseCol.B) * (textLight/100), 0, 1))
		textPreviewLabel.TextColor3 = lightColor; textPreviewLabel.TextStrokeColor3 = dimColor; textPreviewLabel.TextStrokeTransparency = 0
		rbFill.BackgroundColor3 = isRainbow and Theme.UIAccent or Color3.fromRGB(36, 36, 36)
		speedFill.Size = UDim2.fromScale(rainbowSpeed / 100, 1); svTxt.Text = tostring(rainbowSpeed) .. "%"
		mbBox.Text = rainbowMode
		if currentSwatch then currentSwatch.BackgroundColor3 = baseCol; currentSwatch.BackgroundTransparency = (100 - alpha) / 100 end
		if currentSwatch and activePickersData[currentSwatch] then
			activePickersData[currentSwatch].IsRainbow = isRainbow; activePickersData[currentSwatch].Speed = rainbowSpeed; activePickersData[currentSwatch].Mode = rainbowMode
		end
		if currentCallback then
			currentCallback(baseCol, (100 - alpha) / 100, textDim, textLight)
		end
	end
	TrackConn(rbBtn.MouseButton1Click:Connect(function() isRainbow = not isRainbow UpdateColor() end))
	TrackConn(mbBox.MouseButton1Click:Connect(function() mbList.Visible = not mbList.Visible end))
	TrackConn(m1.MouseButton1Click:Connect(function() rainbowMode = "Full Cyclic" mbBox.Text = rainbowMode mbList.Visible = false m1.TextColor3 = Theme.UIAccent m2.TextColor3 = Theme.Text end))
	TrackConn(m2.MouseButton1Click:Connect(function() rainbowMode = "Custom Seq" mbBox.Text = rainbowMode mbList.Visible = false m2.TextColor3 = Theme.UIAccent m1.TextColor3 = Theme.Text end))
	local dragSV, dragHue = false, false
	local activeSlider = nil
	local function HandleSliderInput(sliderObj, inputObj, calcType)
		activeSlider = calcType
		local function track(inObj)
			local pct = math.clamp((inObj.Position.X - sliderObj.AbsolutePosition.X) / sliderObj.AbsoluteSize.X, 0, 1)
			local finalVal = math.floor(pct * 100 + 0.5)
			if activeSlider == "Alpha" then alpha = finalVal
			elseif activeSlider == "Dim" then textDim = finalVal
			elseif activeSlider == "Light" then textLight = finalVal
			elseif activeSlider == "RainbowSpeed" then rainbowSpeed = finalVal end
			UpdateColor(true)
		end
		track(inputObj)
		local connChanged, connEnded
		connChanged = TrackConn(UserInputService.InputChanged:Connect(function(change) if change.UserInputType == Enum.UserInputType.MouseMovement then track(change) end end))
		connEnded = TrackConn(UserInputService.InputEnded:Connect(function(ended) if ended.UserInputType == Enum.UserInputType.MouseButton1 then activeSlider = nil connChanged:Disconnect() connEnded:Disconnect() end end))
	end
	TrackConn(alphaBar.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then HandleSliderInput(alphaBar, i, "Alpha") end end))
	TrackConn(textDimBar.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then HandleSliderInput(textDimBar, i, "Dim") end end))
	TrackConn(textLightBar.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then HandleSliderInput(textLightBar, i, "Light") end end))
	TrackConn(sbOuter.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then HandleSliderInput(sbOuter, i, "RainbowSpeed") end end))
	TrackConn(svBox.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragSV = true s = math.clamp((i.Position.X - svBox.AbsolutePosition.X)/svBox.AbsoluteSize.X,0,1) v = 1 - math.clamp((i.Position.Y - svBox.AbsolutePosition.Y)/svBox.AbsoluteSize.Y,0,1) UpdateColor() end end))
	TrackConn(hueBar.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragHue = true h = math.clamp((i.Position.X - hueBar.AbsolutePosition.X)/hueBar.AbsoluteSize.X,0,1) UpdateColor() end end))
	TrackConn(UserInputService.InputChanged:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseMovement then
			if dragSV then s = math.clamp((i.Position.X - svBox.AbsolutePosition.X)/svBox.AbsoluteSize.X,0,1) v = 1 - math.clamp((i.Position.Y - svBox.AbsolutePosition.Y)/svBox.AbsoluteSize.Y,0,1) UpdateColor()
			elseif dragHue then h = math.clamp((i.Position.X - hueBar.AbsolutePosition.X)/hueBar.AbsoluteSize.X,0,1) UpdateColor() end
		end
	end))
	TrackConn(UserInputService.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragSV = false dragHue = false end end))
	TrackConn(hexBox.FocusLost:Connect(function() local txt = hexBox.Text:gsub("#", ""); if #txt == 6 then local r, g, b = tonumber(txt:sub(1, 2), 16), tonumber(txt:sub(3, 4), 16), tonumber(txt:sub(5, 6), 16); if r and g and b then h, s, v = Color3.fromRGB(r, g, b):ToHSV(); UpdateColor(true) end end end))
	local function applyRgbFromBoxes()
		local r = math.clamp(tonumber(rBox.Text) or 0, 0, 255)
		local g = math.clamp(tonumber(gBox.Text) or 0, 0, 255)
		local b = math.clamp(tonumber(bBox.Text) or 0, 0, 255)
		h, s, v = Color3.fromRGB(r, g, b):ToHSV()
		UpdateColor(true)
	end
	TrackConn(rBox.FocusLost:Connect(applyRgbFromBoxes))
	TrackConn(gBox.FocusLost:Connect(applyRgbFromBoxes))
	TrackConn(bBox.FocusLost:Connect(applyRgbFromBoxes))
	local pickerGlobalTick = 0
	TrackConn(RunService.Heartbeat:Connect(function(dt)
		pickerGlobalTick = pickerGlobalTick + dt
		local ok, visible = pcall(function() return popup and popup.Visible end)
		if ok and visible and isRainbow then
			local curTick = pickerGlobalTick * (rainbowSpeed / 20)
			if rainbowMode == "Full Cyclic" then h = (curTick * 0.1) % 1; s = 1; v = 1
			else
				local length = math.max(1, #customSequenceColors)
				local progress = (curTick * 0.2) % length
				local currentIdx = math.floor(progress) + 1
				local nextIdx = (currentIdx % length) + 1
				local t = progress - math.floor(progress)
				h, s, v = customSequenceColors[currentIdx]:Lerp(customSequenceColors[nextIdx], t):ToHSV()
			end
			UpdateColor(false)
		end
		for swatch, data in pairs(activePickersData) do
			if data and data.IsRainbow and data.Callback and (not visible or swatch ~= currentSwatch) then
				local spd = data.Speed or 50
				local curTick = pickerGlobalTick * (spd / 20)
				local rh, rs, rv
				if (data.Mode or "Full Cyclic") == "Full Cyclic" then
					rh, rs, rv = (curTick * 0.1) % 1, 1, 1
				else
					local length = math.max(1, #customSequenceColors)
					local progress = (curTick * 0.2) % length
					local currentIdx = math.floor(progress) + 1
					local nextIdx = (currentIdx % length) + 1
					local t = progress - math.floor(progress)
					rh, rs, rv = customSequenceColors[currentIdx]:Lerp(customSequenceColors[nextIdx], t):ToHSV()
				end
				local col = Color3.fromHSV(rh, rs, rv)
				pcall(function()
					swatch.BackgroundColor3 = col
					data.Callback(col, data.Transparency or 0, data.TextDim or 50, data.TextLight or 85)
				end)
			end
		end
	end))
	TrackConn(applyBtn.MouseButton1Click:Connect(function()
		popup.Visible = false
		if currentSwatch and activePickersData[currentSwatch] then
			local data = activePickersData[currentSwatch]
			data.IsRainbow = isRainbow; data.Speed = rainbowSpeed; data.Mode = rainbowMode; data.Transparency = (100 - alpha)/100; data.TextDim = textDim; data.TextLight = textLight
		end
		if currentCallback then currentCallback(Color3.fromHSV(h, s, v), (100 - alpha)/100, textDim, textLight) end
	end))
	TrackConn(cancelBtn.MouseButton1Click:Connect(function()
		popup.Visible = false
		if currentSwatch and backupState.Color then
			currentSwatch.BackgroundColor3 = backupState.Color
			currentSwatch.BackgroundTransparency = backupState.Transparency or 0
			if activePickersData[currentSwatch] then
				activePickersData[currentSwatch].IsRainbow = backupState.IsRainbow
				activePickersData[currentSwatch].Speed = backupState.Speed
				activePickersData[currentSwatch].Mode = backupState.Mode
			end
			if currentCallback then
				currentCallback(backupState.Color, backupState.Transparency or 0, 50, 85)
			end
			h, s, v = backupState.Color:ToHSV()
			alpha = math.floor((1 - (backupState.Transparency or 0)) * 100 + 0.5)
			isRainbow = backupState.IsRainbow or false
		end
	end))
	self.BindPicker = function(swatchBtn, initialColor, callback)
		activePickersData[swatchBtn] = { IsRainbow = false, Speed = 50, Mode = "Full Cyclic", Transparency = 0, TextDim = 50, TextLight = 85, Callback = callback }
		TrackConn(swatchBtn.MouseButton1Click:Connect(function()
			if popup.Visible and currentSwatch == swatchBtn then popup.Visible = false return end
			currentSwatch = swatchBtn; currentCallback = callback
			local data = activePickersData[swatchBtn]
			backupState.Color = swatchBtn.BackgroundColor3; backupState.Transparency = swatchBtn.BackgroundTransparency
			backupState.IsRainbow = data.IsRainbow; backupState.Speed = data.Speed; backupState.Mode = data.Mode
			isRainbow = data.IsRainbow; rainbowSpeed = data.Speed; rainbowMode = data.Mode
			h, s, v = swatchBtn.BackgroundColor3:ToHSV(); alpha = math.floor((1 - swatchBtn.BackgroundTransparency) * 100 + 0.5)
            UpdateColor(false)
            local guiPos, guiSize = self.Gui.AbsolutePosition, self.Gui.AbsoluteSize
            local swPos, swSize = swatchBtn.AbsolutePosition, swatchBtn.AbsoluteSize
            local popupSize = popup.AbsoluteSize
            local px = swPos.X + swSize.X - popupSize.X
            if px < guiPos.X + 4 then px = swPos.X end
            px = math.clamp(px, guiPos.X + 4, math.max(guiPos.X + 4, guiPos.X + guiSize.X - popupSize.X - 4))
            local py = swPos.Y + swSize.Y + 4
            if py + popupSize.Y > guiPos.Y + guiSize.Y - 4 then py = swPos.Y - popupSize.Y - 4 end
            py = math.clamp(py, guiPos.Y + 4, math.max(guiPos.Y + 4, guiPos.Y + guiSize.Y - popupSize.Y - 4))
            popup.Position = UDim2.fromOffset(px - guiPos.X, py - guiPos.Y)
            popup.Visible = true
		end))
	end
end
function Library:AddTab(name, iconType)
	local libRef = self; local tabIdx = #self.Tabs + 1; local tabHeight = 80; local yOffset = 8 + (tabIdx - 1) * 82
	local tabBtn = Create("TextButton", { Size = UDim2.new(1, -2, 0, tabHeight), Position = UDim2.new(0, 0, 0, yOffset), BackgroundColor3 = Theme.SidebarBg, BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 20, Parent = self.Sidebar })
	local topLine = Create("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 0, 0), BackgroundColor3 = Theme.OuterBorder, BorderSizePixel = 0, Visible = false, ZIndex = 22, Parent = tabBtn }); local botLine = Create("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = Theme.OuterBorder, BorderSizePixel = 0, Visible = false, ZIndex = 22, Parent = tabBtn }); local iconParts = BuildTabIcon(tabBtn, iconType)
	local hoverLabel = Create("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -8, 0, 14), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 10, TextColor3 = Theme.UIAccent, TextTransparency = 1, Text = name, ZIndex = 30, Parent = tabBtn })
	TrackConn(tabBtn.MouseEnter:Connect(function() TweenService:Create(hoverLabel, TweenInfo.new(0.14), { TextTransparency = 0 }):Play() end)); TrackConn(tabBtn.MouseLeave:Connect(function() TweenService:Create(hoverLabel, TweenInfo.new(0.14), { TextTransparency = 1 }):Play() end))
	local page = Create("ScrollingFrame", { Size = UDim2.new(1, -12, 1, -28), Position = UDim2.new(0, 12, 0, 18), BackgroundTransparency = 1, Visible = false, ZIndex = 14, Parent = self.PagesHolder, ScrollBarThickness = 0, CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ClipsDescendants = false, BorderSizePixel = 0, Active = true })
	local leftCol = Create("Frame", { Size = UDim2.new(0.5, -10, 0, 0), Position = UDim2.new(0, 0, 0, 8), BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 14, ClipsDescendants = false, Parent = page }); Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 14), Parent = leftCol })
	local rightCol = Create("Frame", { Size = UDim2.new(0.5, -10, 0, 0), Position = UDim2.new(0.5, 10, 0, 8), BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 14, ClipsDescendants = false, Parent = page }); Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 14), Parent = rightCol })
	local tabData = { Button = tabBtn, TopLine = topLine, BotLine = botLine, Page = page, Left = leftCol, Right = rightCol, IconParts = iconParts }; table.insert(self.Tabs, tabData)
	local function SelectTab()
		for _, t in ipairs(self.Tabs) do t.Page.Visible = false; t.Button.BackgroundColor3 = Theme.SidebarBg; t.Button.Size = UDim2.new(1, -2, 0, tabHeight); t.TopLine.Visible = false; t.BotLine.Visible = false; for _, f in ipairs(t.IconParts.frames) do f.BackgroundColor3 = Color3.fromRGB(130, 130, 130) end; for _, s in ipairs(t.IconParts.strokes) do s.Color = Color3.fromRGB(130, 130, 130) end end
		page.Visible = true; tabBtn.BackgroundColor3 = Theme.MainBg; tabBtn.Size = UDim2.new(1, 0, 0, tabHeight); topLine.Visible = true; botLine.Visible = true; for _, f in ipairs(iconParts.frames) do f.BackgroundColor3 = Color3.fromRGB(240, 240, 240) end; for _, s in ipairs(iconParts.strokes) do s.Color = Color3.fromRGB(240, 240, 240) end; self.ActiveTab = tabData; if self.OpenPicker then self.OpenPicker.Visible = false end; if self.OpenDropdown and self.OpenDropdown.Close then self.OpenDropdown.Close() end
	end
	TrackConn(tabBtn.MouseButton1Click:Connect(SelectTab)); if tabIdx == 1 then SelectTab() end; local TabMethods = { Select = SelectTab }
	function TabMethods:AddGroupbox(title, side)
		local parentCol = (side == "Right") and rightCol or leftCol
		local gOuter = Create("Frame", { Size = UDim2.new(1, 0, 0, 359), BackgroundColor3 = Theme.Black, BorderSizePixel = 0, ZIndex = 15, ClipsDescendants = false, Parent = parentCol })
		local gBorder = Create("Frame", { Size = UDim2.new(1, -2, 1, -2), Position = UDim2.new(0, 1, 0, 1), BackgroundColor3 = Theme.OuterBorder, BorderSizePixel = 0, ZIndex = 16, Parent = gOuter })
		local gInner = Create("Frame", { Size = UDim2.new(1, -2, 1, -2), Position = UDim2.new(0, 1, 0, 1), BackgroundColor3 = Theme.GroupBg, BorderSizePixel = 0, ZIndex = 17, Parent = gBorder })
		local titleUpper = string.upper(tostring(title or ""))
		local titleBg = Create("Frame", { Size = UDim2.new(0, #titleUpper * 7 + 12, 0, 2), Position = UDim2.new(0, 12, 0, 0), BackgroundColor3 = Theme.MainBg, BorderSizePixel = 0, ZIndex = 30, ClipsDescendants = false, Parent = gOuter })
		Create("TextLabel", { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, -8), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 9, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 31, Text = titleUpper, Parent = titleBg })
		local scroll = Create("ScrollingFrame", { Size = UDim2.new(1, -30, 1, -24), Position = UDim2.new(0, 6, 0, 18), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.None, ZIndex = 18, Parent = gInner, ClipsDescendants = true, Active = true, ScrollingEnabled = true, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never })
		local listLayout = Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), Parent = scroll })
		local scrollTrack = Create("Frame", {
			Size = UDim2.new(0, 5, 1, -2),
			Position = UDim2.new(1, -6, 0, 1),
			BackgroundColor3 = Color3.fromRGB(18, 18, 18),
			BorderSizePixel = 1,
			BorderColor3 = Color3.fromRGB(48, 48, 48),
			Active = true,
			ZIndex = 19,
			Parent = gInner,
		})
		local scrollThumb = Create("Frame", {
			Size = UDim2.new(1, -1, 0, 18),
			Position = UDim2.fromOffset(0, 0),
			BackgroundColor3 = Color3.fromRGB(126, 126, 126),
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 20,
			Parent = scrollTrack,
		})
		Create("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.fromRGB(155, 155, 155), BorderSizePixel = 0, ZIndex = 21, Parent = scrollThumb })
		Create("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = Color3.fromRGB(64, 64, 64), BorderSizePixel = 0, ZIndex = 21, Parent = scrollThumb })
		local scrollArrowColor = Color3.fromRGB(105, 105, 105)
		local scrollUp = Create("TextButton", {
			Size = UDim2.fromOffset(8, 8),
			Position = UDim2.new(1, -23, 0, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "▲",
			TextColor3 = scrollArrowColor,
			TextTransparency = 0,
			TextSize = 7,
			Font = Enum.Font.ArialBold,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextWrapped = false,
			AutoButtonColor = false,
			ZIndex = 22,
			Parent = gInner,
		})
		local scrollDown = Create("TextButton", {
			Size = UDim2.fromOffset(8, 8),
			Position = UDim2.new(1, -23, 1, -9),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "▼",
			TextColor3 = scrollArrowColor,
			TextTransparency = 0,
			TextSize = 7,
			Font = Enum.Font.ArialBold,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextWrapped = false,
			AutoButtonColor = false,
			ZIndex = 22,
			Parent = gInner,
		})
		local function UpdateGroupScrollVisual()
			if not scroll.Parent or not scrollTrack.Parent then return end
			local viewport = math.max(1, scroll.AbsoluteSize.Y)
			local canvasHeight = math.max(viewport, scroll.CanvasSize.Y.Offset)
			local trackHeight = math.max(1, scrollTrack.AbsoluteSize.Y)
			local maxScroll = math.max(0, canvasHeight - viewport)
			if maxScroll <= 1 or trackHeight <= 1 then
				scrollTrack.Visible = false
				scrollUp.Visible = false
				scrollDown.Visible = false
				return
			end
			scrollTrack.Visible = true
			scrollUp.Visible = true
			scrollDown.Visible = true
			local minThumb = math.min(16, trackHeight)
			local thumbHeight = math.clamp(math.floor(trackHeight * viewport / canvasHeight), minThumb, trackHeight)
			local travel = math.max(0, trackHeight - thumbHeight)
			local pct = math.clamp(scroll.CanvasPosition.Y / maxScroll, 0, 1)
			scrollThumb.Size = UDim2.new(1, -1, 0, thumbHeight)
			scrollThumb.Position = UDim2.fromOffset(0, pct * travel)
		end
		local function UpdateGroupCanvas()
			if not scroll.Parent then return end
			local contentHeight = math.ceil(listLayout.AbsoluteContentSize.Y + 4)
			local viewport = math.max(1, scroll.AbsoluteSize.Y)
			local canvasHeight = math.max(viewport, contentHeight)
			if math.abs(scroll.CanvasSize.Y.Offset - canvasHeight) > 1 then
				scroll.CanvasSize = UDim2.new(0, 0, 0, canvasHeight)
			end
			local maxScroll = math.max(0, canvasHeight - viewport)
			if scroll.CanvasPosition.Y > maxScroll then
				scroll.CanvasPosition = Vector2.new(0, maxScroll)
			end
			UpdateGroupScrollVisual()
		end
		local scrollDragging = false
		local scrollDragStartY, scrollDragStartCanvas = 0, 0
		TrackConn(scrollThumb.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				scrollDragging = true
				scrollDragStartY = input.Position.Y
				scrollDragStartCanvas = scroll.CanvasPosition.Y
			end
		end))
		TrackConn(UserInputService.InputChanged:Connect(function(input)
			if not scrollDragging then return end
			if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
			local trackHeight = scrollTrack.AbsoluteSize.Y
			local thumbHeight = scrollThumb.AbsoluteSize.Y
			local travel = math.max(1, trackHeight - thumbHeight)
			local maxScroll = math.max(0, scroll.CanvasSize.Y.Offset - scroll.AbsoluteSize.Y)
			local delta = input.Position.Y - scrollDragStartY
			local nextY = math.clamp(scrollDragStartCanvas + (delta / travel) * maxScroll, 0, maxScroll)
			scroll.CanvasPosition = Vector2.new(0, nextY)
		end))
		TrackConn(UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				scrollDragging = false
			end
		end))
		TrackConn(scrollTrack.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
			local point = Vector2.new(input.Position.X, input.Position.Y)
			local thumbPos, thumbSize = scrollThumb.AbsolutePosition, scrollThumb.AbsoluteSize
			if point.X >= thumbPos.X and point.X <= thumbPos.X + thumbSize.X and point.Y >= thumbPos.Y and point.Y <= thumbPos.Y + thumbSize.Y then return end
			local step = math.max(24, scroll.AbsoluteSize.Y * 0.8)
			local direction = point.Y > thumbPos.Y + thumbSize.Y and 1 or -1
			local maxScroll = math.max(0, scroll.CanvasSize.Y.Offset - scroll.AbsoluteSize.Y)
			scroll.CanvasPosition = Vector2.new(0, math.clamp(scroll.CanvasPosition.Y + direction * step, 0, maxScroll))
		end))
		TrackConn(scrollUp.MouseButton1Click:Connect(function()
			scroll.CanvasPosition = Vector2.new(0, math.max(0, scroll.CanvasPosition.Y - 24))
		end))
		TrackConn(scrollDown.MouseButton1Click:Connect(function()
			local maxScroll = math.max(0, scroll.CanvasSize.Y.Offset - scroll.AbsoluteSize.Y)
			scroll.CanvasPosition = Vector2.new(0, math.min(maxScroll, scroll.CanvasPosition.Y + 24))
		end))
		TrackConn(scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(UpdateGroupScrollVisual))
		TrackConn(scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(UpdateGroupCanvas))
		TrackConn(scrollTrack:GetPropertyChangedSignal("AbsoluteSize"):Connect(UpdateGroupScrollVisual))
		TrackConn(listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(UpdateGroupCanvas))
		TrackThread(task.defer(UpdateGroupCanvas))
		local GroupMethods = {}
		function GroupMethods:AddCheckbox(text, default, callback, colorOptions)
			local state = default or false
			local row = Create("Frame", { Size = UDim2.new(1, -8, 0, 13), BackgroundTransparency = 1, ZIndex = 19, Parent = scroll })
			local btn = Create("TextButton", { Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 20, Parent = row })
			local boxOuter = Create("Frame", { Size = UDim2.fromOffset(6, 6), Position = UDim2.new(0, 3, 0.5, -3), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(40,40,40), ZIndex = 21, Parent = btn })
			local boxFill = Create("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 22, Parent = boxOuter })
			local boxGrad = Create("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, default and Theme.UIAccent or Theme.CheckOffTop), ColorSequenceKeypoint.new(1, default and Theme.UIAccentDark or Theme.CheckOffBottom) }), Parent = boxFill })
			Create("TextLabel", { Size = UDim2.new(1, -18, 1, 0), Position = UDim2.new(0, 18, 0, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, TextColor3 = Theme.Text, Text = tostring(text), ZIndex = 21, Parent = btn })
			TrackConn(btn.MouseButton1Click:Connect(function()
				state = not state
				boxGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, state and Theme.UIAccent or Theme.CheckOffTop), ColorSequenceKeypoint.new(1, state and Theme.UIAccentDark or Theme.CheckOffBottom) })
				if callback then callback(state) end
			end))
			if colorOptions then
				local cOuter = Create("Frame", { Size = UDim2.fromOffset(13, 7), Position = UDim2.new(1, -15, 0.5, -3), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), ZIndex = 21, Parent = row })
				local cBtn = Create("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = colorOptions.Default or Color3.new(1, 1, 1), BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 22, Parent = cOuter })
				libRef.BindPicker(cBtn, colorOptions.Default, function(col, trans, dVal, lVal)
					cBtn.BackgroundColor3 = col
					cBtn.BackgroundTransparency = trans
					if colorOptions.Callback then colorOptions.Callback(col, trans, dVal, lVal) end
				end)
			end
		end
		function GroupMethods:AddSlider(text, min, max, default, suffix, callback)
            local range = math.max(1, max - min)
            local val = math.clamp(default or min, min, max)
            local holder = Create("Frame", { Size = UDim2.new(1, -8, 0, 30), BackgroundTransparency = 1, ZIndex = 19, Parent = scroll })
            Create("TextLabel", { Size = UDim2.new(1, -18, 0, 12), Position = UDim2.fromOffset(18, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, TextColor3 = Theme.Text, Text = tostring(text), ZIndex = 20, Parent = holder })
            local barOuter = Create("TextButton", { Size = UDim2.new(1, -36, 0, 4), Position = UDim2.fromOffset(18, 24), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(40,40,40), Text = "", AutoButtonColor = false, ZIndex = 20, Parent = holder })
            local barBg = Create("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Theme.CheckOffBottom, BorderSizePixel = 0, ZIndex = 21, Parent = barOuter })
            local fill = Create("Frame", { Size = UDim2.new((val - min) / range, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 22, Parent = barBg })
            Create("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Theme.UIAccent), ColorSequenceKeypoint.new(1, Theme.UIAccentDark) }), Parent = fill })
            local valueWidth = 48
            local valText = Create("TextLabel", {
                AnchorPoint = Vector2.new(0.5, 1),
                Size = UDim2.fromOffset(valueWidth, 12),
                Position = UDim2.new((val - min) / range, 0, 0, -1),
                BackgroundTransparency = 1,
                Font = GUI_FONT,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Center,
                TextYAlignment = Enum.TextYAlignment.Center,
                TextColor3 = Theme.Text,
                TextStrokeColor3 = Theme.Black,
                TextStrokeTransparency = 0,
                Text = tostring(val) .. (suffix or ""),
                ZIndex = 23,
                Parent = barOuter
            })
            local dragging = false
            local function update(inputPos)
                local width = barBg.AbsoluteSize.X
                if width <= 0 then return end
                local pct = math.clamp((inputPos.X - barBg.AbsolutePosition.X) / width, 0, 1)
                val = math.floor(min + (max - min) * pct + 0.5)
                local fillPct = (val - min) / range
                fill.Size = UDim2.new(fillPct, 0, 1, 0)
                valText.Position = UDim2.new(fillPct, 0, 0, -1)
                valText.Text = tostring(val) .. (suffix or "")
                if callback then callback(val) end
            end
            TrackConn(barOuter.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    dragging = true
                    update(input.Position)
                end
            end))
            TrackConn(UserInputService.InputChanged:Connect(function(input)
                if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                    update(input.Position)
                end
            end))
            TrackConn(UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
            end))
        end
		function GroupMethods:AddDropdown(text, optionsList, default, callback)
			optionsList = type(optionsList) == "table" and optionsList or {}
			local selected = default
			if selected == nil then selected = optionsList[1] or "None" end
			local open = false
			local itemHeight, maxPopupHeight = 16, 192
			local totalHeight = math.max(itemHeight + 2, (#optionsList * itemHeight) + 2)
			local holder = Create("Frame", { Size = UDim2.new(1, -8, 0, 35), BackgroundTransparency = 1, ZIndex = 25, Parent = scroll })
			Create("TextLabel", { Size = UDim2.new(1, -18, 0, 12), Position = UDim2.fromOffset(18, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, TextColor3 = Theme.Text, Text = tostring(text), ZIndex = 26, Parent = holder })
			local boxOuter = Create("TextButton", { Size = UDim2.new(1, -36, 0, 16), Position = UDim2.fromOffset(18, 14), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(40,40,40), Text = "", AutoButtonColor = false, Active = true, ZIndex = 26, Parent = holder })
			local boxInner = Create("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 27, Parent = boxOuter })
			Create("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Theme.ControlTop), ColorSequenceKeypoint.new(1, Theme.ControlBottom) }), Parent = boxInner })
			local selLabel = Create("TextLabel", { Size = UDim2.new(1, -22, 1, 0), Position = UDim2.fromOffset(6, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, TextColor3 = Theme.Text, Text = tostring(selected), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 28, Parent = boxInner })
			Create("TextLabel", { Size = UDim2.fromOffset(14, 17), Position = UDim2.new(1, -16, 0, 0), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 9, TextColor3 = Theme.TextDim, Text = "▼", ZIndex = 28, Parent = boxInner })
			local popup = Create("Frame", {
				Size = UDim2.fromOffset(180, math.min(totalHeight, maxPopupHeight)),
				Position = UDim2.fromOffset(0, 0),
				BackgroundColor3 = Theme.Black,
				BorderColor3 = Color3.fromRGB(48,48,48),
				BorderSizePixel = 1,
				Visible = false,
				ClipsDescendants = true,
				ZIndex = 2000100,
				Parent = libRef.Gui,
			})
			local dropList = Create("ScrollingFrame", {
				Size = UDim2.new(1, -7, 1, -2),
				Position = UDim2.fromOffset(1, 1),
				BackgroundColor3 = Theme.ControlBottom,
				BorderSizePixel = 0,
				Visible = true,
				Active = true,
				ScrollingEnabled = true,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ElasticBehavior = Enum.ElasticBehavior.Never,
				ClipsDescendants = true,
				ScrollBarThickness = 0,
				CanvasSize = UDim2.fromOffset(0, totalHeight),
				ZIndex = 2000101,
				Parent = popup,
			})
			local dropTrack = Create("Frame", {
				Size = UDim2.new(0, 4, 1, -4), Position = UDim2.new(1, -5, 0, 2),
				BackgroundColor3 = Color3.fromRGB(27,27,27), BorderSizePixel = 0,
				Visible = totalHeight > maxPopupHeight, Active = true, ZIndex = 2000103, Parent = popup,
			})
			local dropThumb = Create("Frame", {
				Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 0),
				BackgroundColor3 = Color3.fromRGB(82,82,82), BorderSizePixel = 0,
				Active = true, ZIndex = 2000104, Parent = dropTrack,
			})
			Create("Frame", { Size = UDim2.new(1,0,0,1), BackgroundColor3 = Color3.fromRGB(118,118,118), BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 2000105, Parent = dropThumb })
			Create("Frame", { Size = UDim2.new(1,0,0,1), Position = UDim2.new(0,0,1,-1), BackgroundColor3 = Color3.fromRGB(35,35,35), BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 2000105, Parent = dropThumb })
			local itemButtons = {}
			local function closeDropdown()
				popup.Visible = false
				dropList.CanvasPosition = Vector2.new(0, 0)
				open = false
				if libRef.OpenDropdown and libRef.OpenDropdown.Close == closeDropdown then libRef.OpenDropdown = nil end
			end
			local function isInside(guiObject, point)
				if not guiObject or not guiObject.Visible then return false end
				local pos, size = guiObject.AbsolutePosition, guiObject.AbsoluteSize
				return point.X >= pos.X and point.X <= pos.X + size.X and point.Y >= pos.Y and point.Y <= pos.Y + size.Y
			end
			local function updateDropScroll()
				local windowH, canvasH = dropList.AbsoluteWindowSize.Y, dropList.AbsoluteCanvasSize.Y
				local trackH = dropTrack.AbsoluteSize.Y
				if canvasH <= windowH + 1 or trackH < 1 then dropTrack.Visible = false; return end
				dropTrack.Visible = true
				local thumbH = math.clamp(math.floor(trackH * (windowH / canvasH)), 16, trackH)
				local maxY = math.max(1, canvasH - windowH)
				local pct = math.clamp(dropList.CanvasPosition.Y / maxY, 0, 1)
				dropThumb.Size = UDim2.new(1, 0, 0, thumbH)
				dropThumb.Position = UDim2.new(0, 0, 0, pct * (trackH - thumbH))
			end
			local function positionDropdown()
				if not open then return end
				local mainFrame = libRef.MainFrame
				if not mainFrame or not mainFrame.Visible then closeDropdown(); return end
				local mainPos, mainSize = mainFrame.AbsolutePosition, mainFrame.AbsoluteSize
				local leftBound, rightBound = mainPos.X + 4, mainPos.X + mainSize.X - 4
				local topBound, bottomBound = mainPos.Y + 4, mainPos.Y + mainSize.Y - 4
				local anchorPos, anchorSize = boxOuter.AbsolutePosition, boxOuter.AbsoluteSize
				if anchorPos.X + anchorSize.X < leftBound or anchorPos.X > rightBound or anchorPos.Y + anchorSize.Y < topBound or anchorPos.Y > bottomBound then
					closeDropdown()
					return
				end
				local maxWidth = math.max(140, mainSize.X - 8)
				local width = math.min(math.max(140, anchorSize.X), maxWidth)
				local wantedHeight = math.min(totalHeight, maxPopupHeight)
				local minHeight = itemHeight + 2
				local below = math.max(0, bottomBound - (anchorPos.Y + anchorSize.Y) - 4)
				local above = math.max(0, anchorPos.Y - topBound - 4)
				local placeBelow = (below >= wantedHeight) or (below >= above)
				local available = placeBelow and below or above
				if available < minHeight then
					placeBelow = not placeBelow
					available = placeBelow and below or above
				end
				local actualHeight = math.min(wantedHeight, available)
				if actualHeight < minHeight then closeDropdown(); return end
				local x = math.clamp(anchorPos.X, leftBound, math.max(leftBound, rightBound - width))
				local y = placeBelow and (anchorPos.Y + anchorSize.Y + 2) or (anchorPos.Y - actualHeight - 2)
				y = math.clamp(y, topBound, math.max(topBound, bottomBound - actualHeight))
				popup.Size = UDim2.fromOffset(width, actualHeight)
				popup.Position = UDim2.fromOffset(x, y)
				TrackThread(task.defer(updateDropScroll))
			end
			if #optionsList == 0 then
				Create("TextLabel", { Size = UDim2.new(1, -8, 0, itemHeight), Position = UDim2.fromOffset(4, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.TextDim, Text = "  No options", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2000102, Parent = dropList })
			else
				for index, optValue in ipairs(optionsList) do
					local optText = tostring(optValue)
					local optBtn = Create("TextButton", {
						Size = UDim2.new(1, -2, 0, itemHeight), Position = UDim2.fromOffset(1, (index - 1) * itemHeight),
						BackgroundColor3 = Theme.ControlBottom, BorderSizePixel = 0,
						Font = GUI_FONT, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Center,
						TextColor3 = (optValue == selected) and Theme.UIAccent or Theme.Text,
						Text = "  " .. optText, TextTruncate = Enum.TextTruncate.AtEnd,
						AutoButtonColor = false, Active = true, ZIndex = 2000102, Parent = dropList,
					})
					table.insert(itemButtons, {Value = optValue, Button = optBtn})
					TrackConn(optBtn.MouseEnter:Connect(function() optBtn.BackgroundColor3 = Theme.ControlTop end))
					TrackConn(optBtn.MouseLeave:Connect(function() optBtn.BackgroundColor3 = Theme.ControlBottom end))
					TrackConn(optBtn.MouseButton1Click:Connect(function()
						selected = optValue
						 selLabel.Text = optText
						for _, entry in ipairs(itemButtons) do
							entry.Button.TextColor3 = (entry.Value == selected) and Theme.UIAccent or Theme.Text
						end
						closeDropdown()
						if callback then callback(selected) end
					end))
				end
			end
			TrackConn(dropList:GetPropertyChangedSignal("CanvasPosition"):Connect(updateDropScroll))
			TrackConn(dropList:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(updateDropScroll))
			TrackConn(dropList:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updateDropScroll))
			local draggingDrop = false
			local dragStartY, dragStartCanvas = 0, 0
			TrackConn(dropThumb.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					draggingDrop = true
					dragStartY = input.Position.Y
					dragStartCanvas = dropList.CanvasPosition.Y
				end
			end))
			TrackConn(dropTrack.InputBegan:Connect(function(input)
				if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
				local point = Vector2.new(input.Position.X, input.Position.Y)
				local thumbPos, thumbSize = dropThumb.AbsolutePosition, dropThumb.AbsoluteSize
				if point.X >= thumbPos.X and point.X <= thumbPos.X + thumbSize.X and point.Y >= thumbPos.Y and point.Y <= thumbPos.Y + thumbSize.Y then return end
				local trackH = math.max(1, dropTrack.AbsoluteSize.Y)
				local thumbH = dropThumb.AbsoluteSize.Y
				local pct = math.clamp((input.Position.Y - dropTrack.AbsolutePosition.Y - thumbH / 2) / math.max(1, trackH - thumbH), 0, 1)
				dropList.CanvasPosition = Vector2.new(0, pct * math.max(0, dropList.AbsoluteCanvasSize.Y - dropList.AbsoluteWindowSize.Y))
			end))
			TrackConn(UserInputService.InputChanged:Connect(function(input)
				if not draggingDrop then return end
				if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
				local trackH, thumbH = dropTrack.AbsoluteSize.Y, dropThumb.AbsoluteSize.Y
				local travel = math.max(1, trackH - thumbH)
				local delta = input.Position.Y - dragStartY
				local maxY = math.max(0, dropList.AbsoluteCanvasSize.Y - dropList.AbsoluteWindowSize.Y)
				dropList.CanvasPosition = Vector2.new(0, math.clamp(dragStartCanvas + (delta / travel) * maxY, 0, maxY))
			end))
			TrackConn(UserInputService.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then draggingDrop = false end
			end))
			local dropdownState = {Close = closeDropdown}
			TrackConn(boxOuter.MouseButton1Click:Connect(function()
				if open then closeDropdown(); return end
				if libRef.OpenDropdown and libRef.OpenDropdown.Close then libRef.OpenDropdown.Close() end
				open = true
				libRef.OpenDropdown = dropdownState
				popup.Visible = true
				positionDropdown()
			end))
			TrackConn(UserInputService.InputBegan:Connect(function(input)
				if not open then return end
				if input.KeyCode == Enum.KeyCode.Escape then closeDropdown(); return end
				if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
				local point = Vector2.new(input.Position.X, input.Position.Y)
				if not isInside(boxOuter, point) and not isInside(popup, point) then closeDropdown() end
			end))
			TrackConn(boxOuter:GetPropertyChangedSignal("AbsolutePosition"):Connect(positionDropdown))
			TrackConn(boxOuter:GetPropertyChangedSignal("AbsoluteSize"):Connect(positionDropdown))
			local scrollAncestor = holder.Parent
			while scrollAncestor do
				if scrollAncestor:IsA("ScrollingFrame") then
					TrackConn(scrollAncestor:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
						if open then closeDropdown() end
					end))
				end
				scrollAncestor = scrollAncestor.Parent
			end
		end
		function GroupMethods:AddButton(text, callback)
			local holder = Create("Frame", { Size = UDim2.new(1, -8, 0, 22), BackgroundTransparency = 1, ZIndex = 19, Parent = scroll }); local btnOuter = Create("TextButton", { Size = UDim2.new(1, -36, 0, 17), Position = UDim2.new(0, 18, 0, 2), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(40,40,40), Text = "", AutoButtonColor = false, ZIndex = 20, Parent = holder }); local btnInner = Create("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 21, Parent = btnOuter }); local btnGrad = Create("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Theme.ControlTop), ColorSequenceKeypoint.new(1, Theme.ControlBottom) }), Parent = btnInner }); Create("TextLabel", { Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, -1), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextColor3 = Theme.Text, Text = text, ZIndex = 22, Parent = btnInner })
			TrackConn(btnOuter.MouseButton1Click:Connect(function() if callback then callback() end end))
		end
		GroupMethods._scroll = scroll
		GroupMethods._libRef = libRef
		return GroupMethods
	end
	return TabMethods
end
ConfigState = {
	FogEnabled = false, FogColor = Color3.fromRGB(155, 165, 180), FogTransparency = 70, FogHeight = 60,
	FogGlare = 20, FogStartDist = 0, FogEndDist = 200,
	RainEnabled = false, RainColor = Color3.fromRGB(160, 210, 255), RainTransparency = 30, RainAmount = 250, RainSpeed = 110, RainSize = 12,
	SnowEnabled = false, SnowColor = Color3.fromRGB(255, 255, 255), SnowTransparency = 15, SnowAmount = 180, SnowSpeed = 35, SnowSize = 12,
	RainGlow = false, RainGlowColor = Color3.fromRGB(0, 255, 255),
	SnowGlow = false, SnowGlowColor = Color3.fromRGB(255, 0, 255),
	GlowIntensity = 50,
	WorldChangerEnabled = false, WorldColor = Color3.fromRGB(255, 255, 255), WorldMaterial = Enum.Material.Plastic,
	LightingEnabled = false, LightingColor = Color3.fromRGB(128, 128, 128),
	SunlightEnabled = false, SunlightColor = Color3.fromRGB(255, 255, 255),
	NightMode = false, NightInt = 80, NightColor = Color3.fromRGB(10, 12, 22), Fullbright = false, FullbrightColor = Color3.fromRGB(255, 255, 255),
	ExposureValue = 0, ContrastValue = 0, SaturationValue = 0, TintEnabled = false, TintColor = Color3.fromRGB(255, 255, 255),
	VignetteEnabled = false, VignetteColor = Color3.fromRGB(0,0,0), VignetteStrength = 50, VignetteTransp = 40,
	FOVEnabled = false, FOVValue = 70,
	UnlockMaxZoom = false, MaxZoomDistance = 400,
	CameraNoclip = false,
	UI_ToggleKey = Enum.KeyCode.Insert, UI_NotifEnabled = true, UI_NotifDuration = 18, UI_AccentHue = 0.2145833333,
	ESP_Master = false,
	ESP_TextScale = 100,
	ESP_TextAutoStack = true, GESP_TextAutoStack = true,
	GuardESP_Master = false,
	ESP_TextScale = 100,
	GuardESP_IncludePlayers = true,
	GuardESP_IncludeNPCs = false,
	GESP_NPCChams = false,
	GESP_NPCHBar = false,
	GESP_NPCHBarColor = Color3.fromRGB(255, 55, 55),
	GESP_NPCHBarThick = 3,
	GESP_NPCHBarPos = "Vertical Left",
	ESP_PrevMode = "Player",
	GESP_Box2D = false,
	GESP_Box2DStyle = "Bounding Full",
	GESP_Box2DGradient = false,
	GESP_Box2DGradientColor1 = Color3.fromRGB(255, 82, 92),
	GESP_Box2DGradientColor2 = Color3.fromRGB(255, 164, 86),
	GESP_Box2DGradientColor3 = Color3.fromRGB(190, 84, 180),
	GESP_Box2DGradientColor4 = Color3.fromRGB(75, 145, 232),
	GESP_Box2DGradientMode = "Clockwise",
	GESP_CornerBoxEnabled = false,
	GESP_CornerBoxType = "Default",
	GESP_Box2DThick = 1,
	GESP_Box2DCornerLen = 28,
	GESP_Box2DTransp = 0,
	GESP_Box2DRoundness = 0,
	GESP_Box2DWidthOffset = 0,
	GESP_Box2DHeightOffset = 0,
	GESP_Box2DColor = Color3.fromRGB(255, 55, 55),
	GESP_Box2DOutline = true,
	GESP_Box2DOutlineColor = Color3.fromRGB(0, 0, 0),
	GESP_Box2DOutlineMode = "Both",
	GESP_Box2DOutlineSides = 2,
	GESP_Box2DOutlineThick = 1,
	GESP_Box2DOutlineTransp = 0,
	GESP_Box2DFill = false,
	GESP_Box2DFillColor = Color3.fromRGB(255, 55, 55),
	GESP_Box2DFillTransp = 0.8,
	GESP_Box2DRainbow = false,
	GESP_Box2DRainbowSpeed = 50,
	GESP_Box3D = false,
	GESP_Box3DColor = Color3.fromRGB(255, 55, 55),
	GESP_Box3DThick = 1,
	GESP_Box3DOutline = false,
	GESP_Box3DOutlineColor = Color3.fromRGB(0, 0, 0),
	GESP_Box3DRainbow = false,
	GESP_Box3DRainbowSpeed = 50,
	GESP_Nick = false,
	GESP_NickUsername = true,
	GESP_NickDisplay = false,
	GESP_NickSize = 14,
	GESP_NickPos = "Top",
	GESP_NickShowHP = false,
	GESP_NickHPLayout = "Same Line",
	ESP_NickHPLayout = "Same Line",
	GESP_NickHPChip = false,
	GESP_NickHPChipOutline = true,
	GESP_NickHPChipOutlineMode = "Outside",
	GESP_NickHPChipOutlineThick = 1,
	GESP_NickHPChipRound = 0,
	GESP_NickHPChipTransp = 0,
	GESP_NickHPChipPadX = 3,
	GESP_NickHPChipPadY = 1,
	GESP_NickColor = Color3.fromRGB(255, 220, 220),
	GESP_NickStrokeColor = Color3.fromRGB(0, 0, 0),
	GESP_NickOutline = true,
	GESP_NickRainbow = false,
	GESP_NickRainbowSpeed = 50,
	GESP_NickOffsetX = 0,
	GESP_NickOffsetY = 0,
	GESP_NickMaxDist = 300,
	GESP_HBar = false,
	GESP_HBarOrient = "Vertical",
	GESP_HBarPos = "Vertical Left",
	GESP_HBarThick = 3,
	GESP_HBarRoundness = 0,
	GESP_HBarOffsetX = 0,
	GESP_HBarOffsetY = 0,
	GESP_HBarNumber = false,
	GESP_HBarNumberPos = "Top",
	GESP_HBarNumberColor = Color3.fromRGB(255, 220, 220),
	GESP_HBarNumberOutline = true,
	GESP_HBarNumberOutlineColor = Color3.fromRGB(0, 0, 0),
	GESP_HBarNumberSize = 11,
	GESP_HBarBgColor = Color3.fromRGB(0, 0, 0),
	GESP_HBarBgTransp = 1,
	GESP_HBarMode = "Gradient",
	ESP_HBarColor = Color3.fromRGB(161, 207, 47),
	GESP_HBarColLow = Color3.fromRGB(161, 207, 47),
	GESP_HBarColMid = Color3.fromRGB(0, 0, 0),
	GESP_HBarColHigh = Color3.fromRGB(161, 207, 47),
	GESP_HBarGrad1 = Color3.fromRGB(255, 55, 55),
	GESP_HBarGrad2 = Color3.fromRGB(0, 0, 0),
	GESP_HBarGrad3 = Color3.fromRGB(255, 180, 80),
	GESP_HBarGradDir = "Vertical",
	GESP_HBarOutline = true,
	GESP_HBarOutlineColor = Color3.fromRGB(0, 0, 0),
	GESP_HBarOutlineThick = 1,
	GESP_HBarGlow = false,
	GESP_HBarShadow = false,
	GESP_HBarGlowColor = Color3.fromRGB(255, 55, 55),
	GESP_HBarShadowColor = Color3.fromRGB(0, 0, 0),
	GESP_HBarGlowIntensity = 50,
	GESP_HBarShadowIntensity = 50,
	GESP_HBarGlowTransp = 0.35,
	GESP_HBarRainbow = false,
	GESP_HBarRainbowSpeed = 50,
	GESP_Dist = false,
	GESP_DistSize = 12,
	GESP_DistPos = "Bottom",
	GESP_DistOffsetX = 0,
	GESP_DistOffsetY = 0,
	GESP_DistMaxDist = 500,
	GESP_DistDecimals = 0,
	GESP_DistColor = Color3.fromRGB(255, 120, 120),
	GESP_DistStrokeColor = Color3.fromRGB(0, 0, 0),
	GESP_DistRainbow = false,
	GESP_DistRainbowSpeed = 50,
	GESP_Skel = false,
	GESP_SkelHead = false,
	GESP_SkelHeadSize = 15,
	GESP_SkelThick = 1,
	GESP_SkelTransp = 0,
	GESP_SkelColor = Color3.fromRGB(255, 200, 200),
	GESP_SkelRainbow = false,
	GESP_SkelRainbowSpeed = 50,
	GESP_Tracer = false,
	GESP_TracerOrigin = "Center",
	GESP_TracerThick = 1,
	GESP_TracerTransp = 0,
	GESP_TracerMaxDist = 5000,
	GESP_TracerColor = Color3.fromRGB(255, 55, 55),
	GESP_TracerRainbow = false,
	GESP_TracerRainbowSpeed = 50,
	GESP_HLChams = false,
	GESP_HLFillOn = true,
	GESP_HLOutOn = false,
	GESP_HLFillColor = Color3.fromRGB(255, 55, 55),
	GESP_HLOutColor = Color3.fromRGB(0, 0, 0),
	GESP_HLFillTransp = 0.55,
	GESP_HLOutTransp = 0,
	GESP_HLRainbow = false,
	GESP_HLRainbowSpeed = 50,
	GESP_MatChams = false, 
	GESP_MatChamsColor = Color3.fromRGB(255, 55, 55),
	GESP_MatChamsTransp = 0.5,
	GESP_MatChamsMaterial = "ForceField",
	GESP_MatChamsRainbow = false,
	GESP_MatChamsRainbowSpeed = 50,
	GESP_Tool = false,
	GESP_ToolMode = "Held Only",
	GESP_ToolMaxItems = 32,
	ESP_ToolMode = "Held Only",
	ESP_ToolMaxItems = 32,
	GESP_ToolSize = 11,
	GESP_ToolPos = "Bottom",
	GESP_ToolColor = Color3.fromRGB(255, 200, 180),
	GESP_ToolStrokeColor = Color3.fromRGB(0, 0, 0),
	GESP_ToolOutline = true,
	GESP_ToolRainbow = false,
	GESP_ToolRainbowSpeed = 50,
	GESP_HeadDot = false,
	GESP_HeadDotSize = 6,
	GESP_HeadDotColor = Color3.fromRGB(255, 55, 55),
	GESP_Arrows = false,
	GESP_ArrowColor = Color3.fromRGB(255, 55, 55),
	GESP_ArrowSize = 32,
	GESP_ArrowDist = 60,
	GESP_ArrowMaxDist = 500,
	GESP_ArrowTransp = 0,
	GESP_ArrowBlink = false,
	GESP_ArrowBlinkSpeed = 50,
	ESP_ArrowOutline = true,
	ESP_ArrowOutlineColor = Color3.fromRGB(0, 0, 0),
	GESP_ArrowOutline = true,
	GESP_ArrowOutlineColor = Color3.fromRGB(0, 0, 0),
	GESP_ArrowRainbow = false,
	GESP_ArrowRainbowSpeed = 50,
	GESP_State = false,
	GESP_StateSize = 10,
	GESP_StateColor = Color3.fromRGB(255, 180, 180),
	GESP_Rig = false,
	GESP_RigSize = 10,
	GESP_RigColor = Color3.fromRGB(255, 160, 160),
	GESP_MaxDist = 500,
	GESP_GlobalMaxDist = 151488,
	GESP_GlobalFont = "Code",
	ESP_Box2D = false, ESP_Box2DStyle = "Bounding Full", ESP_Box2DGradient = false,
	ESP_Box2DGradientColor1 = Color3.fromRGB(161, 207, 47),
	ESP_Box2DGradientColor2 = Color3.fromRGB(0, 0, 0),
	ESP_Box2DGradientColor3 = Color3.fromRGB(161, 207, 47),
	ESP_Box2DGradientColor4 = Color3.fromRGB(0, 0, 0),
	ESP_Box2DGradientMode = "Clockwise",
	ESP_CornerBoxEnabled = false, ESP_CornerBoxType = "Default",
	ESP_Box2DColor = Color3.fromRGB(161, 207, 47), ESP_Box2DOutlineColor = Color3.fromRGB(0, 0, 0), ESP_Box2DFillColor = Color3.fromRGB(161, 207, 47),
	ESP_Box2DThick = 1, ESP_Box2DTransp = 0, ESP_Box2DFill = false, ESP_Box2DFillTransp = 0.8, ESP_Box2DOutline = true,
	ESP_Box2DCornerLen = 28,
	ESP_Box2DOutlineSides = 2,
	ESP_Box2DOutlineMode = "Both",
	ESP_Box2DOutlineThick = 1,
	ESP_Box2DOutlineTransp = 0,
	ESP_OutlineSides = 2,
	ESP_Box2DRainbow = false, ESP_Box2DRainbowSpeed = 50, ESP_Box2DGlow = false, ESP_Box2DGlowColor = Color3.fromRGB(161,207,47), ESP_Box2DGlowInt = 40,
	ESP_Box2DRoundness = 0, ESP_Box2DWidthOffset = 0, ESP_Box2DHeightOffset = 0,
	ESP_Box3D = false,
	ESP_Box3DColor = Color3.fromRGB(161, 207, 47), ESP_Box3DOutlineColor = Color3.fromRGB(0, 0, 0), ESP_Box3DFillColor = Color3.fromRGB(161, 207, 47),
	ESP_Box3DThick = 1, ESP_Box3DTransp = 0, ESP_Box3DFill = false, ESP_Box3DFillTransp = 0.9,
	ESP_Box3DRainbow = false, ESP_Box3DRainbowSpeed = 50, ESP_Box3DGlow = false, ESP_Box3DGlowColor = Color3.fromRGB(161,207,47), ESP_Box3DGlowInt = 40,
	ESP_HBar = false, ESP_HBarOrient = "Vertical", ESP_HBarPos = "Vertical Left", ESP_HBarThick = 2,
	ESP_HBarBgColor = Color3.fromRGB(0, 0, 0), ESP_HBarBgTransp = 1,
	ESP_HBarSolidColor = Color3.fromRGB(161, 207, 47),
	ESP_HBarMode = "Gradient",
	ESP_HBarColLow = Color3.fromRGB(161, 207, 47), ESP_HBarColMid = Color3.fromRGB(0, 0, 0), ESP_HBarColHigh = Color3.fromRGB(161, 207, 47),
	ESP_HBarGrad1 = Color3.fromRGB(161, 207, 47), ESP_HBarGrad2 = Color3.fromRGB(0, 0, 0), ESP_HBarGrad3 = Color3.fromRGB(161, 207, 47),
	ESP_HBarGradDir = "Vertical",
	ESP_HBarRainbow = false, ESP_HBarRainbowSpeed = 50, ESP_HBarGlow = false, ESP_HBarNumber = false,
	ESP_HBarNumberPos = "Top",
	ESP_HBarNumberColor = Color3.fromRGB(161, 207, 47),
	ESP_HBarNumberOutline = true,
	ESP_HBarNumberOutlineColor = Color3.fromRGB(0, 0, 0),
	ESP_HBarNumberSize = 11,
	ESP_GlobalFont = "Code",
	ESP_NickShowHP = false,
	ESP_NickHPChip = false, ESP_NickHPChipOutline = true, ESP_NickHPChipRound = 0, ESP_NickHPChipTransp = 0,
	ESP_NickHPChipOutlineThick = 1, ESP_NickHPChipOutlineMode = "Outside", ESP_NickHPChipPadX = 3, ESP_NickHPChipPadY = 1,
	ESP_HBarRoundness = 0,
	ESP_HBarOffsetX = 0, ESP_HBarOffsetY = 0,
	ESP_HBarOutline = true, ESP_HBarOutlineColor = Color3.fromRGB(0, 0, 0), ESP_HBarOutlineThick = 1,
	ESP_HBarShadow = false, ESP_HBarShadowColor = Color3.fromRGB(0, 0, 0), ESP_HBarShadowIntensity = 50,
	ESP_NickStrokeColor = Color3.fromRGB(0, 0, 0),
	ESP_DistStrokeColor = Color3.fromRGB(0, 0, 0),
	ESP_ToolStrokeColor = Color3.fromRGB(0, 0, 0),
	ESP_ToolOutline = true,
	ESP_Tool = false,
	ESP_GlobalMaxDist = 151488,
	ESP_ToolColor = Color3.fromRGB(161, 207, 47), ESP_ToolSize = 11, ESP_ToolPos = "Bottom",
	ESP_ToolRainbow = false, ESP_ToolRainbowSpeed = 50, ESP_ToolGlow = false,
	ESP_Nick = false, ESP_NickUsername = true, ESP_NickDisplay = false,
	ESP_NickColor = Color3.fromRGB(161, 207, 47), ESP_NickSize = 11, ESP_NickOutline = true, ESP_NickPos = "Top", ESP_NickMaxDist = 300,
	ESP_NickOffsetX = 0, ESP_NickOffsetY = 0, ESP_NickFont = "Code",
	ESP_NickRainbow = false, ESP_NickRainbowSpeed = 50, ESP_NickGlow = false,
	ESP_Dist = false,
	ESP_DistColor = Color3.fromRGB(161, 207, 47), ESP_DistSize = 10, ESP_DistMaxDist = 500,
	ESP_DistOffsetX = 0, ESP_DistOffsetY = 0, ESP_DistFont = "Code", ESP_DistPos = "Bottom",
	ESP_DistRainbow = false, ESP_DistRainbowSpeed = 50, ESP_DistGlow = false, ESP_DistDecimals = 0,
	ESP_Tracer = false,
	ESP_TracerColor = Color3.fromRGB(161, 207, 47), ESP_TracerThick = 1, ESP_TracerTransp = 0,
	ESP_TracerOrigin = "Center", ESP_TracerMaxDist = 5000,
	ESP_TracerRainbow = false, ESP_TracerRainbowSpeed = 50, ESP_TracerGlow = false,
	ESP_Skel = false,
	ESP_SkelColor = Color3.fromRGB(161, 207, 47), ESP_SkelThick = 1, ESP_SkelTransp = 0,
	ESP_SkelRainbow = false, ESP_SkelRainbowSpeed = 50, ESP_SkelGlow = false,
	ESP_SkelHead = false, ESP_SkelHeadSize = 15,
	ESP_HLChams = false,
	ESP_HLFillColor = Color3.fromRGB(161, 207, 47), ESP_HLOutColor = Color3.fromRGB(0, 0, 0),
	ESP_HLFillTransp = 0.7, ESP_HLOutTransp = 0, ESP_HLFillOn = true, ESP_HLOutOn = false,
	ESP_HLRainbow = false, ESP_HLRainbowSpeed = 50,
	ESP_MatChams = false, 
	ESP_MatChamsColor = Color3.fromRGB(161, 207, 47), ESP_MatChamsTransp = 0.5,
	ESP_MatChamsMaterial = "ForceField",
	ESP_MatChamsRainbow = false, ESP_MatChamsRainbowSpeed = 50,
	ESP_ChamsOutlineEnabled = false, ESP_ChamsOutlineColor = Color3.fromRGB(0, 0, 0), ESP_ChamsOutlineTransp = 0,
	ESP_PrevAutoRot = false, ESP_PrevRotSpeed = 40,
	ESP_HeadDot = false, ESP_HeadDotColor = Color3.fromRGB(161, 207, 47), ESP_HeadDotSize = 6,
	ESP_State = false, ESP_StateColor = Color3.fromRGB(161, 207, 47), ESP_StateSize = 10, ESP_StatePos = "Top",
	ESP_Friend = false, ESP_FriendColor = Color3.fromRGB(161, 207, 47),
	ESP_Rig = false, ESP_RigColor = Color3.fromRGB(161, 207, 47), ESP_RigSize = 10, ESP_RigPos = "Top",
	-- Sound ESP (Neverlose-style ground rings)
	ESP_Sound = false,
	ESP_SoundMaxDist = 150,
	ESP_SoundColor = Color3.fromRGB(161, 207, 47),
	ESP_SoundTransp = 0,
	ESP_SoundSize = 18,
	ESP_SoundIgnoreSelf = true,
	ESP_SoundFade = true,
	ESP_SoundPulseDelay = 0.4,
	ESP_SoundAnimSpeed = 38,
	GESP_Sound = false,
	GESP_SoundMaxDist = 150,
	GESP_SoundColor = Color3.fromRGB(255, 55, 55),
	GESP_SoundTransp = 0,
	GESP_SoundSize = 18,
	GESP_SoundFade = true,
	GESP_SoundPulseDelay = 0.4,
	GESP_SoundAnimSpeed = 38,
}
local SavedWorldStates = {}; local Local3DWeatherFolder = nil; local Local3DParticles = {}
local OriginalLightingSettings = {
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	ClockTime = Lighting.ClockTime,
	ColorShift_Top = Lighting.ColorShift_Top,
	FogStart = Lighting.FogStart,
	FogEnd = Lighting.FogEnd,
	FogColor = Lighting.FogColor
}
local OriginalAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local OriginalAtmosphereData = nil
local FogUsingOriginal = false
local FogAppliedOnce = false
if OriginalAtmosphere and OriginalAtmosphere.Name ~= "InksenseEverywhereAtmosphere" then
	OriginalAtmosphereData = {
		Density = OriginalAtmosphere.Density,
		Haze = OriginalAtmosphere.Haze,
		Color = OriginalAtmosphere.Color,
		Decay = OriginalAtmosphere.Decay,
		Glare = OriginalAtmosphere.Glare,
		Offset = OriginalAtmosphere.Offset
	}
end
do
	local leftover = Lighting:FindFirstChild("InksenseEverywhereAtmosphere")
	if leftover then pcall(function() leftover:Destroy() end) end
end
local function GetLocalWeatherFolder()
	if not ScriptActive then return Local3DWeatherFolder end
	if not Local3DWeatherFolder or not Local3DWeatherFolder.Parent then
		Local3DWeatherFolder = workspace:FindFirstChild("Inksense3DClientWeather")
		if not Local3DWeatherFolder then
			Local3DWeatherFolder = Instance.new("Folder", workspace)
			Local3DWeatherFolder.Name = "Inksense3DClientWeather"
		end
	end
	return Local3DWeatherFolder
end
local function UpdateColorCorrection()
	local cc = Lighting:FindFirstChild("InksenseWorldColorCorrection")
	local need = (ConfigState.ExposureValue ~= 0) or (ConfigState.ContrastValue ~= 0) or (ConfigState.SaturationValue ~= 0)
		or (ConfigState.TintEnabled == true)
	if need then
		if not cc then
			cc = Instance.new("ColorCorrectionEffect", Lighting)
			cc.Name = "InksenseWorldColorCorrection"
		end
		cc.Brightness = ConfigState.ExposureValue / 15
		cc.Contrast = ConfigState.ContrastValue / 15
		cc.Saturation = ConfigState.SaturationValue / 15
		if ConfigState.TintEnabled then
			cc.TintColor = ConfigState.TintColor or Color3.fromRGB(255,255,255)
		else
			cc.TintColor = Color3.fromRGB(255,255,255)
		end
		cc.Enabled = true
	else
		if cc then
			cc.Brightness = 0
			cc.Contrast = 0
			cc.Saturation = 0
			cc.TintColor = Color3.fromRGB(255,255,255)
			cc.Enabled = false
		end
	end
end
local VignetteGui = nil
local function UpdateVignette()
	if ConfigState.VignetteEnabled then
		if not VignetteGui or not VignetteGui.Parent then
			VignetteGui = Instance.new("ScreenGui")
			VignetteGui.Name = "InksenseVignette"
			VignetteGui.IgnoreGuiInset = true
			VignetteGui.DisplayOrder = 50
			VignetteGui.ResetOnSpawn = false
			pcall(function() VignetteGui.Parent = game:GetService("CoreGui") end)
			if not VignetteGui.Parent then
				pcall(function()
					VignetteGui.Parent = LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui")
				end)
			end
			local function edge(name, rot)
				local f = Instance.new("Frame")
				f.Name = name
				f.BorderSizePixel = 0
				f.BackgroundColor3 = Color3.new(0, 0, 0)
				f.Parent = VignetteGui
				local g = Instance.new("UIGradient")
				g.Rotation = rot
				g.Parent = f
				return f
			end
			edge("Top", 90)
			edge("Bottom", 270)
			edge("Left", 0)
			edge("Right", 180)
		end
		local strength = math.clamp((ConfigState.VignetteStrength or 50) / 100, 0, 1)
		local baseT = math.clamp((ConfigState.VignetteTransp or 40) / 100, 0, 1)
		local edgeAlpha = math.clamp(strength * (1 - baseT * 0.85), 0.05, 0.95)
		local col = ConfigState.VignetteColor or Color3.new(0, 0, 0)
		local bandH = 0.12 + strength * 0.28
		local bandW = 0.10 + strength * 0.22
		local layout = {
			Top = { UDim2.new(1, 0, bandH, 0), UDim2.new(0, 0, 0, 0) },
			Bottom = { UDim2.new(1, 0, bandH, 0), UDim2.new(0, 0, 1 - bandH, 0) },
			Left = { UDim2.new(bandW, 0, 1, 0), UDim2.new(0, 0, 0, 0) },
			Right = { UDim2.new(bandW, 0, 1, 0), UDim2.new(1 - bandW, 0, 0, 0) },
		}
		for name, geom in pairs(layout) do
			local f = VignetteGui:FindFirstChild(name)
			if f then
				f.Size = geom[1]
				f.Position = geom[2]
				f.BackgroundColor3 = col
				f.BackgroundTransparency = 0
				local g = f:FindFirstChildOfClass("UIGradient")
				if g then
					g.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1 - edgeAlpha),
						NumberSequenceKeypoint.new(0.5, 1 - edgeAlpha * 0.4),
						NumberSequenceKeypoint.new(1, 1),
					})
				end
				f.Visible = true
			end
		end
		local legacy = VignetteGui:FindFirstChild("Vig")
		if legacy then legacy.Visible = false end
		VignetteGui.Enabled = true
	else
		if VignetteGui then VignetteGui.Enabled = false end
	end
end
local FogAppliedOnce = FogAppliedOnce or false
local StashedAtmospheres = StashedAtmospheres or {}
local function UpdateEverywhereFog()
	if ConfigState.FogEnabled then
		local opacity = math.clamp((ConfigState.FogTransparency or 70) / 100, 0, 1)
		local heightPct = math.clamp((ConfigState.FogHeight or 60) / 100, 0, 1)
		local col = ConfigState.FogColor or Color3.fromRGB(155, 165, 180)
		local decay = Color3.new(
			math.clamp(col.R * 0.4, 0, 1),
			math.clamp(col.G * 0.4, 0, 1),
			math.clamp(col.B * 0.45, 0, 1)
		)
		local fogEnd = math.clamp(tonumber(ConfigState.FogEndDist) or 200, 20, 600)
		local distFactor = 1 - math.clamp((fogEnd - 20) / 580, 0, 1)
		pcall(function()
			Lighting.FogColor = col
			Lighting.FogStart = math.clamp(fogEnd * 0.05, 0, fogEnd * 0.3)
			Lighting.FogEnd = fogEnd
		end)
		FogAppliedOnce = true
		local atm = Lighting:FindFirstChild("InksenseEverywhereAtmosphere")
		if not atm or not atm.Parent then
			atm = Instance.new("Atmosphere")
			atm.Name = "InksenseEverywhereAtmosphere"
			atm.Parent = Lighting
		end
		local dens = math.clamp(0.08 + opacity * 0.55 + distFactor * 0.4, 0.05, 0.99)
		local haze = math.clamp(heightPct * 12, 0, 12)
		local offset = math.clamp(heightPct * 0.9, 0, 1)
		pcall(function()
			atm.Density = dens
			atm.Haze = haze
			atm.Color = col
			atm.Decay = decay
			atm.Glare = math.clamp(opacity * 0.15, 0, 0.35)
			atm.Offset = offset
		end)
		for _, child in ipairs(Lighting:GetChildren()) do
			if child:IsA("Atmosphere") and child ~= atm then
				if StashedAtmospheres[child] == nil then
					StashedAtmospheres[child] = {
						Density = child.Density,
						Haze = child.Haze,
						Glare = child.Glare,
						Offset = child.Offset,
						Color = child.Color,
						Decay = child.Decay,
					}
				end
				pcall(function()
					child.Density = 0
					child.Haze = 0
					child.Glare = 0
					child.Offset = 0
				end)
			end
		end
	else
		if FogAppliedOnce then
			pcall(function()
				if OriginalLightingSettings then
					Lighting.FogStart = OriginalLightingSettings.FogStart or 0
					Lighting.FogEnd = OriginalLightingSettings.FogEnd or 100000
					Lighting.FogColor = OriginalLightingSettings.FogColor or Color3.fromRGB(192, 192, 192)
				else
					Lighting.FogStart = 0
					Lighting.FogEnd = 100000
				end
			end)
			FogAppliedOnce = false
		end
		for child, snap in pairs(StashedAtmospheres) do
			if child and child.Parent then
				pcall(function()
					child.Density = snap.Density
					child.Haze = snap.Haze
					child.Glare = snap.Glare
				end)
			end
		end
		StashedAtmospheres = {}
		local atm = Lighting:FindFirstChild("InksenseEverywhereAtmosphere")
		if atm then pcall(function() atm:Destroy() end) end
	end
end
local function UpdateCustomParticles(dt)
	if not ScriptActive then return end
	dt = math.clamp(tonumber(dt) or (1/60), 0.001, 0.1)
	if not ConfigState.RainEnabled and not ConfigState.SnowEnabled then
		if #Local3DParticles > 0 then
			for _, data in ipairs(Local3DParticles) do
				if data.Obj then pcall(function() data.Obj:Destroy() end) end
			end
			Local3DParticles = {}
		end
		local folder = workspace:FindFirstChild("Inksense3DClientWeather")
		if folder then pcall(function() folder:Destroy() end) end
		Local3DWeatherFolder = nil
		return
	end
	local folder = GetLocalWeatherFolder()
	local cam = workspace.CurrentCamera
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local centerPos = (root and root.Position) or (cam and cam.CFrame.Position)
	if not folder or not centerPos then return end
	local maxCount = 0
	if ConfigState.RainEnabled then maxCount = maxCount + ConfigState.RainAmount end
	if ConfigState.SnowEnabled then maxCount = maxCount + ConfigState.SnowAmount end
	if ConfigState.RainEnabled and #Local3DParticles < maxCount then
		for i = 1, 4 do
			local p = Instance.new("Part", folder) p.Anchored = true; p.CanCollide = false; p.CastShadow = false
			p.Position = centerPos + Vector3.new(math.random(-120, 120), math.random(35, 65), math.random(-120, 120))
			table.insert(Local3DParticles, {Obj = p, IsSnow = false, FallSpeed = (ConfigState.RainSpeed or 110) / 40})
		end
	end
	if ConfigState.SnowEnabled and #Local3DParticles < maxCount then
		for i = 1, 2 do
			local p = Instance.new("Part", folder) p.Shape = Enum.PartType.Ball; p.Anchored = true; p.CanCollide = false; p.CastShadow = false
			p.Position = centerPos + Vector3.new(math.random(-120, 120), math.random(35, 65), math.random(-120, 120))
			table.insert(Local3DParticles, {Obj = p, IsSnow = true, FallSpeed = (ConfigState.SnowSpeed or 35) / 40, Drift = math.random(-20, 20) / 100})
		end
	end
	local glowMultiplier = (ConfigState.GlowIntensity / 100)
	for i = #Local3DParticles, 1, -1 do
		local data = Local3DParticles[i]
		if data.Obj and data.Obj.Parent then
			if data.IsSnow then
				data.FallSpeed = (ConfigState.SnowSpeed or 35) / 40
				data.Obj.Size = Vector3.new(ConfigState.SnowSize * 0.1, ConfigState.SnowSize * 0.1, ConfigState.SnowSize * 0.1)
				if ConfigState.SnowGlow then
					data.Obj.Material = Enum.Material.Neon
					data.Obj.Color = ConfigState.SnowGlowColor
					data.Obj.Transparency = math.clamp((ConfigState.SnowTransparency / 100) * (1 - glowMultiplier * 0.5), 0, 1)
				else
					data.Obj.Material = Enum.Material.SmoothPlastic
					data.Obj.Color = ConfigState.SnowColor
					data.Obj.Transparency = ConfigState.SnowTransparency / 100
				end
				data.Obj.Position = data.Obj.Position - Vector3.new((data.Drift or 0) * dt * 60, data.FallSpeed * dt * 60, 0)
			else
				data.FallSpeed = (ConfigState.RainSpeed or 110) / 40
				data.Obj.Size = Vector3.new(0.04, ConfigState.RainSize * 0.18, 0.04)
				if ConfigState.RainGlow then
					data.Obj.Material = Enum.Material.Neon
					data.Obj.Color = ConfigState.RainGlowColor
					data.Obj.Transparency = math.clamp((ConfigState.RainTransparency / 100) * (1 - glowMultiplier * 0.5), 0, 1)
				else
					data.Obj.Material = Enum.Material.Glass
					data.Obj.Color = ConfigState.RainColor
					data.Obj.Transparency = ConfigState.RainTransparency / 100
				end
				data.Obj.Position = data.Obj.Position - Vector3.new(0, data.FallSpeed * dt * 60, 0)
			end
			if data.Obj.Position.Y < centerPos.Y - 25 or (centerPos - data.Obj.Position).Magnitude > 160 then
				data.Obj:Destroy()
				table.remove(Local3DParticles, i)
			end
		else
			table.remove(Local3DParticles, i)
		end
	end
end
TrackThread(task.spawn(function()
	while ScriptActive and task.wait(2) do
		if not ScriptActive then break end
		if ConfigState.WorldChangerEnabled then
			for _, obj in ipairs(workspace:GetDescendants()) do
				if obj:IsA("BasePart") and not obj:IsDescendantOf(LocalPlayer.Character) and not obj:IsDescendantOf(GetLocalWeatherFolder()) then
					if not SavedWorldStates[obj] then SavedWorldStates[obj] = {Color = obj.Color, Material = obj.Material} end
					obj.Color = ConfigState.WorldColor; obj.Material = ConfigState.WorldMaterial
				end
			end
		else
			if next(SavedWorldStates) ~= nil then
				for obj, state in pairs(SavedWorldStates) do if obj and obj.Parent then obj.Color = state.Color; obj.Material = state.Material end end
				SavedWorldStates = {}
			end
		end
	end
end))
pcall(function()
	pcall(function() RunService:UnbindFromRenderStep("InksenseFog") end)
	pcall(function() RunService:UnbindFromRenderStep("InksenseFogLate") end)
	RunService:BindToRenderStep("InksenseFog", Enum.RenderPriority.Last.Value, function()
		if ScriptActive then pcall(UpdateEverywhereFog) end
	end)
end)
TrackConn(RunService.RenderStepped:Connect(function(dt)
	if not ScriptActive then return end
	UpdateColorCorrection(); UpdateCustomParticles(dt); pcall(UpdateVignette); pcall(UpdateEverywhereFog)
	if ConfigState.Fullbright then
		Lighting.Ambient = ConfigState.FullbrightColor; Lighting.OutdoorAmbient = ConfigState.FullbrightColor; Lighting.ClockTime = 14
	elseif ConfigState.NightMode then
		local factor = (101 - ConfigState.NightInt) / 100
		local blendedNight = Color3.new(ConfigState.NightColor.R * factor, ConfigState.NightColor.G * factor, ConfigState.NightColor.B * factor)
		Lighting.Ambient = blendedNight; Lighting.OutdoorAmbient = blendedNight; Lighting.ClockTime = 0
	elseif ConfigState.LightingEnabled then
		Lighting.Ambient = ConfigState.LightingColor; Lighting.OutdoorAmbient = ConfigState.LightingColor; Lighting.ClockTime = 14
	else
		Lighting.Ambient = OriginalLightingSettings.Ambient; Lighting.OutdoorAmbient = OriginalLightingSettings.OutdoorAmbient; Lighting.ClockTime = OriginalLightingSettings.ClockTime
	end
	if ConfigState.SunlightEnabled then Lighting.ColorShift_Top = ConfigState.SunlightColor
	else Lighting.ColorShift_Top = OriginalLightingSettings.ColorShift_Top end
	local cam = workspace.CurrentCamera
	if cam then
		if ConfigState.FOVEnabled then
			cam.FieldOfView = math.clamp(ConfigState.FOVValue or 70, 1, 120)
		end
		if ConfigState.CameraNoclip then
			pcall(function()
				LocalPlayer.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Invisicam
				cam.CameraType = Enum.CameraType.Custom
			end)
		else
			pcall(function()
				LocalPlayer.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Zoom
			end)
		end
	end
	if ConfigState.UnlockMaxZoom then
		pcall(function()
			LocalPlayer.CameraMaxZoomDistance = ConfigState.MaxZoomDistance or 400
		end)
	else
		pcall(function()
			LocalPlayer.CameraMaxZoomDistance = OriginalCameraSettings.CameraMaxZoomDistance or 128
		end)
	end
end))
pcall(function() RunService:UnbindFromRenderStep("InksenseFogLate") end)
RunService:BindToRenderStep("InksenseFogLate", Enum.RenderPriority.Last.Value, function()
	if not ScriptActive then return end
	pcall(UpdateEverywhereFog)
end)
local function RunRest()
local Window = Library.new()
local VisualsTab = Window:AddTab("Visuals", "Visuals")
local PlayerListTab = Window:AddTab("Player List", "Player")
local PlayerTab = VisualsTab
local RebellTab = Window:AddTab("Rebell", "Rebell")
local MiscTab = Window:AddTab("Misc", "Misc")
local SettingsTab = Window:AddTab("Settings", "Settings")
local ConfigsTab = Window:AddTab("Configs", "Configs")
local GamesTab = Window:AddTab("Games", "Games")
local WorldGroup = VisualsTab:AddGroupbox("WORLD & LOCAL PLAYER", "Right")
Create("TextLabel", { Size = UDim2.new(1, -12, 0, 14), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.UIAccent, Text = "  MATERIAL", ZIndex = 19, Parent = WorldGroup._scroll })
WorldGroup:AddCheckbox("Change Materials", false, function(state) ConfigState.WorldChangerEnabled = state end, { Default = ConfigState.WorldColor, Callback = function(c) ConfigState.WorldColor = c end })
local materialNames = {"Plastic", "Wood", "Slate", "Neon", "Glass", "ForceField", "Foil", "Brick", "SmoothPlastic", "Marble", "Ice", "Granite", "Grass", "Sand", "Fabric", "Pebble", "Cobblestone", "Concrete", "Rust", "DiamondPlate", "Metal", "WoodPlanks", "CorrodedMetal", "Carpet", "CeramicTiles", "Mud", "Snow", "Rock", "Roofing", "Rubber"}
WorldGroup:AddDropdown("World Material", materialNames, "Plastic", function(s)
	local ok, mat = pcall(function() return Enum.Material[s] end)
	ConfigState.WorldMaterial = (ok and mat) or Enum.Material.Plastic
end)
Create("TextLabel", { Size = UDim2.new(1, -12, 0, 14), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.UIAccent, Text = "  LIGHTING", ZIndex = 19, Parent = WorldGroup._scroll })
WorldGroup:AddCheckbox("Ambient", false, function(state) ConfigState.LightingEnabled = state end, { Default = ConfigState.LightingColor, Callback = function(c) ConfigState.LightingColor = c end })
WorldGroup:AddCheckbox("Sunlight", false, function(state) ConfigState.SunlightEnabled = state end, { Default = ConfigState.SunlightColor, Callback = function(c) ConfigState.SunlightColor = c end })
WorldGroup:AddSlider("Exposure", -100, 100, 0, "%", function(v) ConfigState.ExposureValue = v end)
WorldGroup:AddSlider("Contrast", -100, 100, 0, "%", function(v) ConfigState.ContrastValue = v end)
WorldGroup:AddSlider("Saturation", -100, 100, 0, "%", function(v) ConfigState.SaturationValue = v end)
WorldGroup:AddCheckbox("Tint", false, function(state) ConfigState.TintEnabled = state end, { Default = ConfigState.TintColor, Callback = function(c) ConfigState.TintColor = c end })
WorldGroup:AddCheckbox("Fullbright", false, function(state) ConfigState.Fullbright = state end, { Default = ConfigState.FullbrightColor, Callback = function(c) ConfigState.FullbrightColor = c end })
WorldGroup:AddCheckbox("Night", false, function(state) ConfigState.NightMode = state end, { Default = ConfigState.NightColor, Callback = function(c) ConfigState.NightColor = c end })
WorldGroup:AddSlider("Night Strength", 1, 100, 80, "%", function(v) ConfigState.NightInt = v end)
Create("TextLabel", { Size = UDim2.new(1, -12, 0, 14), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.UIAccent, Text = "  FOG", ZIndex = 19, Parent = WorldGroup._scroll })
WorldGroup:AddCheckbox("Fog", false, function(state)
	ConfigState.FogEnabled = state
	pcall(UpdateEverywhereFog)
end, { Default = ConfigState.FogColor, Callback = function(c)
	ConfigState.FogColor = c
	pcall(UpdateEverywhereFog)
end })
WorldGroup:AddSlider("Fog Opacity", 5, 100, 70, "%", function(v)
	ConfigState.FogTransparency = v
	pcall(UpdateEverywhereFog)
end)
WorldGroup:AddSlider("Fog Height", 1, 100, 60, "%", function(v)
	ConfigState.FogHeight = v
	pcall(UpdateEverywhereFog)
end)
WorldGroup:AddSlider("Fog Distance", 20, 600, 200, "st", function(v)
	ConfigState.FogEndDist = v
	pcall(UpdateEverywhereFog)
end)
Create("TextLabel", { Size = UDim2.new(1, -12, 0, 14), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.UIAccent, Text = "  SCREEN", ZIndex = 19, Parent = WorldGroup._scroll })
WorldGroup:AddCheckbox("Vignette", false, function(state) ConfigState.VignetteEnabled = state; pcall(UpdateVignette) end, { Default = ConfigState.VignetteColor, Callback = function(c) ConfigState.VignetteColor = c; pcall(UpdateVignette) end })
WorldGroup:AddSlider("Vignette Strength", 0, 100, 50, "%", function(v) ConfigState.VignetteStrength = v; pcall(UpdateVignette) end)
WorldGroup:AddSlider("Vignette Transparency", 0, 100, 40, "%", function(v) ConfigState.VignetteTransp = v; pcall(UpdateVignette) end)
Create("TextLabel", { Size = UDim2.new(1, -12, 0, 14), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.UIAccent, Text = "  CAMERA", ZIndex = 19, Parent = WorldGroup._scroll })
WorldGroup:AddCheckbox("Custom FOV", false, function(state) ConfigState.FOVEnabled = state end)
WorldGroup:AddSlider("FOV", 1, 120, 70, "°", function(v) ConfigState.FOVValue = v end)
WorldGroup:AddCheckbox("Unlock Zoom", false, function(state) ConfigState.UnlockMaxZoom = state end)
WorldGroup:AddSlider("Max Zoom Distance", 50, 2000, 400, "st", function(v) ConfigState.MaxZoomDistance = v end)
WorldGroup:AddCheckbox("Camera Through Walls", false, function(state) ConfigState.CameraNoclip = state end)
Create("TextLabel", { Size = UDim2.new(1, -12, 0, 14), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.UIAccent, Text = "  RAIN", ZIndex = 19, Parent = WorldGroup._scroll })
WorldGroup:AddCheckbox("Rain System", false, function(state)
	ConfigState.RainEnabled = state
	if not state then
		for i = #Local3DParticles, 1, -1 do
			local d = Local3DParticles[i]
			if d and not d.IsSnow then
				if d.Obj then pcall(function() d.Obj:Destroy() end) end
				table.remove(Local3DParticles, i)
			end
		end
	end
end, { Default = ConfigState.RainColor, Callback = function(c) ConfigState.RainColor = c end })
WorldGroup:AddSlider("Rain Amount", 10, 500, 250, "x", function(v) ConfigState.RainAmount = v end)
WorldGroup:AddSlider("Rain Size", 1, 100, 12, "%", function(v) ConfigState.RainSize = v end)
WorldGroup:AddSlider("Rain Speed", 10, 300, 110, "", function(v) ConfigState.RainSpeed = v end)
WorldGroup:AddSlider("Rain Transparency", 0, 100, 30, "%", function(v) ConfigState.RainTransparency = v end)
WorldGroup:AddCheckbox("Rain Glow Effect", false, function(state) ConfigState.RainGlow = state end, { Default = ConfigState.RainGlowColor, Callback = function(c) ConfigState.RainGlowColor = c end })
Create("TextLabel", { Size = UDim2.new(1, -12, 0, 14), BackgroundTransparency = 1, Font = GUI_FONT_BOLD, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.UIAccent, Text = "  SNOW", ZIndex = 19, Parent = WorldGroup._scroll })
WorldGroup:AddCheckbox("Snow System", false, function(state)
	ConfigState.SnowEnabled = state
	if not state then
		for i = #Local3DParticles, 1, -1 do
			local d = Local3DParticles[i]
			if d and d.IsSnow then
				if d.Obj then pcall(function() d.Obj:Destroy() end) end
				table.remove(Local3DParticles, i)
			end
		end
	end
end, { Default = ConfigState.SnowColor, Callback = function(c) ConfigState.SnowColor = c end })
WorldGroup:AddSlider("Snow Amount", 10, 500, 180, "x", function(v) ConfigState.SnowAmount = v end)
WorldGroup:AddSlider("Snow Size", 1, 100, 12, "%", function(v) ConfigState.SnowSize = v end)
WorldGroup:AddSlider("Snow Speed", 5, 150, 35, "", function(v) ConfigState.SnowSpeed = v end)
WorldGroup:AddSlider("Snow Transparency", 0, 100, 15, "%", function(v) ConfigState.SnowTransparency = v end)
WorldGroup:AddCheckbox("Snow Glow Effect", false, function(state) ConfigState.SnowGlow = state end, { Default = ConfigState.SnowGlowColor, Callback = function(c) ConfigState.SnowGlowColor = c end })
WorldGroup:AddSlider("Glow Brightness", 0, 100, 50, "%", function(v) ConfigState.GlowIntensity = v end)
WorldGroup:AddButton("Remove all effects", function()
	ConfigState.FogEnabled = false
	ConfigState.RainEnabled = false
	ConfigState.SnowEnabled = false
	ConfigState.RainGlow = false
	ConfigState.SnowGlow = false
	ConfigState.WorldChangerEnabled = false
	ConfigState.Fullbright = false
	ConfigState.NightMode = false
	ConfigState.LightingEnabled = false
	ConfigState.SunlightEnabled = false
	ConfigState.ExposureValue = 0
	ConfigState.ContrastValue = 0
	UpdateEverywhereFog()
	UpdateColorCorrection()
	for _, pData in ipairs(Local3DParticles) do if pData.Obj then pcall(function() pData.Obj:Destroy() end) end end
	Local3DParticles = {}
	local folder = workspace:FindFirstChild("Inksense3DClientWeather")
	if folder then pcall(function() folder:Destroy() end) end
	Local3DWeatherFolder = nil
	local namedAtm = Lighting:FindFirstChild("InksenseEverywhereAtmosphere")
	if namedAtm then pcall(function() namedAtm:Destroy() end) end
	local cc = Lighting:FindFirstChild("InksenseWorldColorCorrection")
	if cc then pcall(function() cc:Destroy() end) end
	if OriginalAtmosphere and OriginalAtmosphere.Parent and OriginalAtmosphereData then
		OriginalAtmosphere.Density = OriginalAtmosphereData.Density
		OriginalAtmosphere.Haze = OriginalAtmosphereData.Haze
		OriginalAtmosphere.Color = OriginalAtmosphereData.Color
		OriginalAtmosphere.Decay = OriginalAtmosphereData.Decay
		OriginalAtmosphere.Glare = OriginalAtmosphereData.Glare
		if OriginalAtmosphereData.Offset ~= nil then
			pcall(function() OriginalAtmosphere.Offset = OriginalAtmosphereData.Offset end)
		end
	end
	FogUsingOriginal = false
	if next(SavedWorldStates) ~= nil then
		for obj, state in pairs(SavedWorldStates) do
			if obj and obj.Parent then
				pcall(function() obj.Color = state.Color; obj.Material = state.Material end)
			end
		end
		SavedWorldStates = {}
	end
	Lighting.Ambient = OriginalLightingSettings.Ambient
	Lighting.OutdoorAmbient = OriginalLightingSettings.OutdoorAmbient
	Lighting.ClockTime = OriginalLightingSettings.ClockTime
	Lighting.ColorShift_Top = OriginalLightingSettings.ColorShift_Top
	Lighting.FogStart = OriginalLightingSettings.FogStart
	Lighting.FogEnd = OriginalLightingSettings.FogEnd
	Lighting.FogColor = OriginalLightingSettings.FogColor
	FogAppliedOnce = false
end)
local BindPicker = Window.BindPicker
local function ESPColorRow(scroll, label, defaultColor, callback)
	local row = Create("Frame", { Size = UDim2.new(1, -8, 0, 14), BackgroundTransparency = 1, ZIndex = 19, Parent = scroll })
	Create("TextLabel", { Size = UDim2.new(1, -26, 1, 0), Position = UDim2.new(0, 2, 0, 0), BackgroundTransparency = 1, Font = GUI_FONT, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.Text, Text = label, ZIndex = 21, Parent = row })
	local cOuter = Create("Frame", { Size = UDim2.fromOffset(14, 7), Position = UDim2.new(1, -18, 0.5, -3), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(0,0,0), ZIndex = 21, Parent = row })
	local cBtn = Create("TextButton", { Size = UDim2.new(1,0,1,0), BackgroundColor3 = defaultColor, BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 22, Parent = cOuter })
	BindPicker(cBtn, defaultColor, function(col, trans) cBtn.BackgroundColor3 = col; cBtn.BackgroundTransparency = trans; if callback then callback(col, trans) end end)
	return cBtn
end
local function ESPSectionLabel(scroll, text)
	Create("TextLabel", {
		Size = UDim2.new(1, -12, 0, 14),
		BackgroundTransparency = 1,
		Font = GUI_FONT_BOLD,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.UIAccent,
		Text = "  " .. text,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 19,
		Parent = scroll
	})
end
local function ESPDivider(scroll)
	Create("Frame", { Size = UDim2.new(1, -8, 0, 1), BackgroundColor3 = Theme.OuterBorder, BorderSizePixel = 0, ZIndex = 19, Parent = scroll })
end
local _ESPTextSlots = {}
local function AutoStackTextLabels(pool, enabled)
	if not enabled or not pool then return end
	local bounds = pool._bounds
	if not bounds then return end
	-- ~25% tighter than before (gap 2→1, line pad +4→+1)
	local gap = 1
	local cx = bounds.cx
	local function labH(label)
		if not label then return 12 end
		return math.max(11, (tonumber(label.TextSize) or 11) + 1)
	end
	local function placeCentered(label, y, h, yAlign)
		if not label then return end
		local w = math.max(160, label.Size.X.Offset)
		label.Size = UDim2.fromOffset(w, h)
		label.Position = UDim2.fromOffset(math.floor(cx - w * 0.5 + 0.5), math.floor(y + 0.5))
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextYAlignment = yAlign or Enum.TextYAlignment.Center
	end

	-- TOP stack grows upward from box top (and anything already above it)
	local topY = bounds.y - gap
	if pool.hbar_bg and pool.hbar_bg.Visible then
		local barY = pool.hbar_bg.Position.Y.Offset
		if barY < bounds.y then
			topY = math.min(topY, barY - gap)
		end
	end
	-- HP number above/on top of bar: reserve its vertical space, then stack nick above it
	if pool.hbar_text and pool.hbar_text.Visible then
		local ty = pool.hbar_text.Position.Y.Offset
		local th = math.max(12, pool.hbar_text.Size.Y.Offset)
		local mid = bounds.y + bounds.h * 0.55
		if ty + th * 0.5 <= mid then
			topY = math.min(topY, ty - gap)
		end
	end

	if pool.nick and pool.nick.Visible then
		local h = labH(pool.nick)
		local layout = pool._nickHPLayout or "Same Line"
		local groupH = h
		if pool.nickHP and pool.nickHP.Visible and layout == "Above Name" then
			groupH = h + labH(pool.nickHP) + gap
		end
		topY = topY - groupH
		local baseY = topY
		if pool.nickHP and pool.nickHP.Visible and layout == "Above Name" then
			local hpH = labH(pool.nickHP)
			local hpW = math.max(20, pool.nickHP.Size.X.Offset)
			pool.nickHP.Position = UDim2.fromOffset(math.floor(cx - hpW * 0.5 + 0.5), math.floor(baseY + 0.5))
			pool.nickHP.Size = UDim2.fromOffset(hpW, hpH)
			if pool.nickHPChip and pool.nickHPChip.Visible then
				local chipW = pool.nickHPChip.Size.X.Offset
				local chipH = pool.nickHPChip.Size.Y.Offset
				local chipY = baseY + math.floor((hpH - chipH) * 0.5)
				local chipX = math.floor(cx - chipW * 0.5 + 0.5)
				pool.nickHPChip.Position = UDim2.fromOffset(chipX, math.floor(chipY + 0.5))
				if pool.nickHPChipShadow and pool.nickHPChipShadow.Visible then
					pool.nickHPChipShadow.Position = UDim2.fromOffset(chipX + 1, math.floor(chipY + 1.5))
				end
				if pool.nickHPChipHi and pool.nickHPChipHi.Visible then
					pool.nickHPChipHi.Position = UDim2.fromOffset(chipX + 1, math.floor(chipY + 1.5))
				end
			end
			placeCentered(pool.nick, baseY + hpH + 1, h)
		elseif pool.nickHP and pool.nickHP.Visible then
			-- Same Line: HP + name stay one row, centered as a group
			local hpW = math.max(16, pool.nickHP.Size.X.Offset)
			local nameW = math.max(40, pool.nick.Size.X.Offset)
			local totalW = hpW + 2 + nameW
			local left = math.floor(cx - totalW * 0.5 + 0.5)
			pool.nickHP.Position = UDim2.fromOffset(left, math.floor(baseY + 0.5))
			pool.nickHP.Size = UDim2.fromOffset(hpW, h)
			pool.nick.Position = UDim2.fromOffset(left + hpW + 2, math.floor(baseY + 0.5))
			pool.nick.Size = UDim2.fromOffset(nameW, h)
			pool.nick.TextXAlignment = Enum.TextXAlignment.Left
			if pool.nickHPChip and pool.nickHPChip.Visible then
				local chipW = pool.nickHPChip.Size.X.Offset
				local chipH = pool.nickHPChip.Size.Y.Offset
				local chipY = baseY + math.floor((h - chipH) * 0.5)
				local chipX = left + math.floor((hpW - chipW) * 0.5)
				pool.nickHPChip.Position = UDim2.fromOffset(chipX, math.floor(chipY + 0.5))
				if pool.nickHPChipShadow and pool.nickHPChipShadow.Visible then
					pool.nickHPChipShadow.Position = UDim2.fromOffset(chipX + 1, math.floor(chipY + 1.5))
				end
				if pool.nickHPChipHi and pool.nickHPChipHi.Visible then
					pool.nickHPChipHi.Position = UDim2.fromOffset(chipX + 1, math.floor(chipY + 1.5))
				end
			end
		else
			placeCentered(pool.nick, baseY, h)
		end
		topY = topY - gap
	end
	if pool.state and pool.state.Visible then
		local h = labH(pool.state)
		topY = topY - h
		placeCentered(pool.state, topY, h)
		topY = topY - gap
	end
	if pool.rig and pool.rig.Visible then
		local h = labH(pool.rig)
		topY = topY - h
		placeCentered(pool.rig, topY, h)
		topY = topY - gap
	end
	local toolPos = (pool._toolPos) or (ConfigState.ESP_ToolPos) or "Bottom"
	if pool.tool and pool.tool.Visible and toolPos == "Top" then
		local h = pool._toolH or labH(pool.tool)
		topY = topY - h
		placeCentered(pool.tool, topY, h, Enum.TextYAlignment.Bottom)
	end

	-- BOTTOM stack
	local botY = bounds.y + bounds.h + gap
	if pool.hbar_bg and pool.hbar_bg.Visible then
		local bottom = pool.hbar_bg.Position.Y.Offset + pool.hbar_bg.Size.Y.Offset
		if bottom + gap > botY then botY = bottom + gap end
	end
	if pool.hbar_text and pool.hbar_text.Visible then
		local ty = pool.hbar_text.Position.Y.Offset
		local th = math.max(12, pool.hbar_text.Size.Y.Offset)
		local mid = bounds.y + bounds.h * 0.55
		if ty >= mid then
			local bottom = ty + th
			if bottom + gap > botY then botY = bottom + gap end
		end
	end
	if pool.dist and pool.dist.Visible then
		local h = labH(pool.dist)
		placeCentered(pool.dist, botY, h)
		botY = botY + h + gap
	end
	if pool.tool and pool.tool.Visible and toolPos ~= "Top" then
		local h = pool._toolH or labH(pool.tool)
		placeCentered(pool.tool, botY, h, Enum.TextYAlignment.Top)
	end
end
local function WireESPControls(api, scroll, P, opts)
	opts = opts or {}
	local function K(name) return P .. name end
	local function set(name, v) ConfigState[K(name)] = v end
	local function get(name, default)
		local v = ConfigState[K(name)]
		if v == nil then return default end
		return v
	end
	local function cb(name) return function(v) set(name, v) end end
	local function cb100(name) return function(v) set(name, v / 100) end end
	local LIME = Color3.fromRGB(161, 207, 47) -- #A1CF2F player only
	local BLACK = Color3.fromRGB(0, 0, 0)
	local RED = Color3.fromRGB(255, 55, 55)
	local playerDefaults = {
		Box2DColor = LIME, Box2DOutlineColor = BLACK, Box2DFillColor = LIME,
		Box2DGradientColor1 = LIME, Box2DGradientColor2 = BLACK,
		Box2DGradientColor3 = LIME, Box2DGradientColor4 = BLACK,
		Box3DColor = LIME, Box3DOutlineColor = BLACK, Box3DFillColor = LIME,
		NickColor = LIME, NickStrokeColor = BLACK,
		DistColor = LIME, DistStrokeColor = BLACK,
		HBarColor = LIME, HBarGrad1 = LIME, HBarGrad2 = BLACK, HBarGrad3 = LIME,
		HBarBgColor = BLACK, HBarOutlineColor = BLACK, HBarGlowColor = LIME,
		HBarShadowColor = BLACK, HBarNumberColor = LIME, HBarNumberOutlineColor = BLACK,
		HBarColLow = LIME, HBarColMid = BLACK, HBarColHigh = LIME, HBarSolidColor = LIME,
		SkelColor = LIME, TracerColor = LIME,
		ArrowColor = LIME, ArrowOutlineColor = BLACK,
		HLFillColor = LIME, HLOutColor = BLACK, ChamsOutlineColor = BLACK, MatChamsColor = LIME,
		ToolColor = LIME, ToolStrokeColor = BLACK,
		StateColor = LIME, RigColor = LIME, HeadDotColor = LIME, FriendColor = LIME,
		SoundColor = LIME,
	}
	local guardDefaults = {
		Box2DColor = RED, Box2DOutlineColor = BLACK, Box2DFillColor = RED,
		Box2DGradientColor1 = Color3.fromRGB(255, 82, 92),
		Box2DGradientColor2 = Color3.fromRGB(255, 164, 86),
		Box2DGradientColor3 = Color3.fromRGB(190, 84, 180),
		Box2DGradientColor4 = Color3.fromRGB(75, 145, 232),
		Box3DColor = RED, Box3DOutlineColor = BLACK, Box3DFillColor = RED,
		NickColor = Color3.fromRGB(255, 220, 220), NickStrokeColor = BLACK,
		DistColor = Color3.fromRGB(255, 120, 120), DistStrokeColor = BLACK,
		HBarColor = RED, HBarGrad1 = RED, HBarGrad2 = BLACK, HBarGrad3 = Color3.fromRGB(255, 180, 80),
		HBarBgColor = BLACK, HBarOutlineColor = BLACK, HBarGlowColor = RED,
		HBarShadowColor = BLACK, HBarNumberColor = Color3.fromRGB(255, 220, 220), HBarNumberOutlineColor = BLACK,
		HBarColLow = RED, HBarColMid = Color3.fromRGB(255, 180, 80), HBarColHigh = Color3.fromRGB(80, 220, 120),
		SkelColor = Color3.fromRGB(255, 200, 200), TracerColor = RED,
		ArrowColor = RED, ArrowOutlineColor = BLACK,
		HLFillColor = RED, HLOutColor = BLACK, ChamsOutlineColor = BLACK, MatChamsColor = RED,
		ToolColor = Color3.fromRGB(255, 200, 180), ToolStrokeColor = BLACK,
		StateColor = Color3.fromRGB(255, 180, 180), RigColor = Color3.fromRGB(255, 160, 160),
		HeadDotColor = RED, FriendColor = Color3.fromRGB(120, 220, 120),
		SoundColor = RED,
	}
	local defaultColors = (P == "ESP_") and playerDefaults or guardDefaults
	local fallback = (P == "ESP_") and LIME or RED
	local function color(label, name)
		local def = defaultColors[name] or fallback
		local cur = get(name, def)
		if typeof(cur) ~= "Color3" then cur = def end
		ESPColorRow(scroll, label, cur, function(c) set(name, c) end)
	end
	if opts.masterKey then
		api:AddCheckbox(opts.masterLabel or "Enable ESP", false, function(v) ConfigState[opts.masterKey] = v end)
	end
	if opts.extraTop then opts.extraTop(api, scroll) end
	if P == "ESP_" then
		api:AddSlider("Text Scale", 50, 200, 100, "%", cb("TextScale"))
	end
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "2D BOX")
	api:AddCheckbox("Box", false, cb("Box2D"))
	api:AddDropdown("Box Style", {"Bounding Full", "Bounding Corner", "Corner Default", "Full Default"}, "Bounding Full", function(v)
		set("Box2DStyle", v)
		set("CornerBoxEnabled", (v == "Corner Default" or v == "Bounding Corner" or v == "Corner Bounding"))
		set("CornerBoxType", (v == "Bounding Corner" or v == "Corner Bounding") and "Bounding" or "Default")
	end)
	api:AddSlider("Thickness", 1, 6, 1, "px", cb("Box2DThick"))
	api:AddSlider("Corner Length", 10, 60, 28, "%", cb("Box2DCornerLen"))
	api:AddSlider("Transparency", 0, 100, 0, "%", cb100("Box2DTransp"))
	api:AddSlider("Roundness", 0, 35, 0, "px", function(v) set("Box2DRoundness", math.floor(v)) end)
	api:AddSlider("Width Offset", -50, 50, 0, "px", cb("Box2DWidthOffset"))
	api:AddSlider("Height Offset", -50, 50, 0, "px", cb("Box2DHeightOffset"))
	color("Box Color", "Box2DColor")
	api:AddCheckbox("Box Gradient", get("Box2DGradient", false), cb("Box2DGradient"))
	api:AddDropdown("Gradient Style", {"Clockwise", "Counter Clockwise", "Horizontal", "Vertical", "Diagonal Down", "Diagonal Up"}, get("Box2DGradientMode", "Clockwise"), cb("Box2DGradientMode"))
	color("Gradient Color 1", "Box2DGradientColor1")
	color("Gradient Color 2", "Box2DGradientColor2")
	color("Gradient Color 3", "Box2DGradientColor3")
	color("Gradient Color 4", "Box2DGradientColor4")
	api:AddCheckbox("Outline", true, cb("Box2DOutline"))
	color("Outline Color", "Box2DOutlineColor")
	api:AddDropdown("Outline Mode", {"Outside", "Inside", "Both"}, "Both", function(v)
		set("Box2DOutlineMode", v)
		set("Box2DOutlineSides", (v == "Outside" and 1) or (v == "Inside" and 0) or 2)
	end)
	api:AddSlider("Outline Thickness", 1, 5, 1, "px", cb("Box2DOutlineThick"))
	api:AddSlider("Outline Transparency", 0, 100, 0, "%", cb100("Box2DOutlineTransp"))
	api:AddCheckbox("Fill", false, cb("Box2DFill"))
	color("Fill Color", "Box2DFillColor")
	api:AddSlider("Fill Transparency", 0, 100, 80, "%", cb100("Box2DFillTransp"))
	api:AddCheckbox("Rainbow Box", false, cb("Box2DRainbow"))
	api:AddSlider("Rainbow Speed", 1, 100, 50, "%", cb("Box2DRainbowSpeed"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "NAME")
	api:AddCheckbox("Name", false, cb("Nick"))
	api:AddCheckbox("Username", true, cb("NickUsername"))
	api:AddCheckbox("Display Name", false, cb("NickDisplay"))
	api:AddSlider("Name Size", 8, 28, 14, "px", cb("NickSize"))
	api:AddDropdown("Name Position", {"Top", "Bottom"}, "Top", cb("NickPos"))
	api:AddCheckbox("HP on Name", false, cb("NickShowHP"))
	api:AddDropdown("HP on Name Layout", {"Same Line", "Above Name"}, get("NickHPLayout", "Same Line"), cb("NickHPLayout"))
	api:AddCheckbox("HP Background", false, cb("NickHPChip"))
	api:AddCheckbox("HP Chip Outline", true, cb("NickHPChipOutline"))
	api:AddDropdown("HP Chip Outline Mode", {"Outside", "Inside", "Both"}, "Outside", cb("NickHPChipOutlineMode"))
	api:AddSlider("HP Chip Outline Thick", 1, 4, 1, "px", cb("NickHPChipOutlineThick"))
	api:AddSlider("HP Chip Roundness", 0, 12, 0, "px", cb("NickHPChipRound"))
	api:AddSlider("HP Chip Transparency", 0, 100, 0, "%", cb100("NickHPChipTransp"))
	api:AddSlider("Name Offset X", -100, 100, 0, "px", cb("NickOffsetX"))
	api:AddSlider("Name Offset Y", -100, 100, 0, "px", cb("NickOffsetY"))
	api:AddCheckbox("Name Outline", true, cb("NickOutline"))
	color("Nickname Color", "NickColor")
	color("Outline Color", "NickStrokeColor")
	api:AddCheckbox("Rainbow Name", false, cb("NickRainbow"))
	api:AddSlider("Rainbow Speed Nick", 1, 100, 50, "%", cb("NickRainbowSpeed"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "HEALTH BAR")
	api:AddCheckbox("Health Bar", false, cb("HBar"))
	api:AddDropdown("HB Position", {"Vertical Left","Vertical Right","Horizontal Top","Horizontal Bottom"}, "Vertical Left", cb("HBarPos"))
	api:AddSlider("Bar Thickness", 1, 24, 4, "px", cb("HBarThick"))
	api:AddSlider("Roundness", 0, 20, 0, "px", function(v) set("HBarRoundness", math.floor(v)) end)
	api:AddSlider("HBar Offset X", -20, 20, 0, "px", cb("HBarOffsetX"))
	api:AddSlider("HBar Offset Y", -30, 30, 0, "px", cb("HBarOffsetY"))
	api:AddCheckbox("HP Number", false, cb("HBarNumber"))
	api:AddDropdown("HP Number Side", {"Top", "Bottom"}, "Top", cb("HBarNumberPos"))
	color("HP Number Color", "HBarNumberColor")
	api:AddCheckbox("HP Number Outline", true, cb("HBarNumberOutline"))
	color("HP Number Outline Color", "HBarNumberOutlineColor")
	api:AddSlider("HP Number Size", 8, 28, 11, "px", cb("HBarNumberSize"))
	color("Bar Background", "HBarBgColor")
	api:AddSlider("Bar BG Transparency", 0, 100, 100, "%", cb100("HBarBgTransp"))
	api:AddDropdown("Health Bar Color", {"Health", "Gradient"}, "Gradient", cb("HBarMode"))
	color("Low HP Color", "HBarColLow")
	color("Mid HP Color", "HBarColMid")
	color("Full HP Color", "HBarColHigh")
	color("Gradient Color 1", "HBarGrad1")
	color("Gradient Color 2", "HBarGrad2")
	color("Gradient Color 3", "HBarGrad3")
	api:AddCheckbox("Bar Outline", true, cb("HBarOutline"))
	color("Outline Color", "HBarOutlineColor")
	api:AddCheckbox("Bar Glow", false, function(v) set("HBarGlow", v); set("HBarShadow", v) end)
	color("Glow Color", "HBarGlowColor")
	api:AddSlider("Glow Intensity", 1, 20, 6, "px", cb("HBarGlowIntensity"))
	api:AddSlider("Glow Transparency", 0, 100, 55, "%", cb100("HBarGlowTransp"))
	api:AddSlider("Outline Thickness", 1, 5, 1, "px", cb("HBarOutlineThick"))
	api:AddCheckbox("Rainbow Health Bar", false, cb("HBarRainbow"))
	api:AddSlider("Rainbow Speed HBar", 1, 100, 50, "%", cb("HBarRainbowSpeed"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "DISTANCE")
	api:AddCheckbox("Distance", false, cb("Dist"))
	api:AddSlider("Distance Size", 8, 20, 10, "px", cb("DistSize"))
	api:AddDropdown("Distance Position", {"Bottom","Top"}, "Bottom", cb("DistPos"))
	api:AddSlider("Dist Offset X", -50, 50, 0, "px", cb("DistOffsetX"))
	api:AddSlider("Dist Offset Y", -50, 50, 0, "px", cb("DistOffsetY"))
	api:AddSlider("Distance Decimals", 0, 2, 0, "", cb("DistDecimals"))
	color("Distance Color", "DistColor")
	api:AddCheckbox("Rainbow Distance", false, cb("DistRainbow"))
	api:AddSlider("Rainbow Speed Dst", 1, 100, 50, "%", cb("DistRainbowSpeed"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "SKELETON")
	api:AddCheckbox("Skeleton", false, cb("Skel"))
	api:AddCheckbox("Head Circle", false, cb("SkelHead"))
	api:AddSlider("Head Circle Size", 5, 40, 15, "%", cb("SkelHeadSize"))
	api:AddSlider("Skeleton Thickness", 1, 6, 1, "px", cb("SkelThick"))
	api:AddSlider("Skeleton Transparency", 0, 100, 0, "%", cb100("SkelTransp"))
	color("Skeleton Color", "SkelColor")
	api:AddCheckbox("Rainbow Skeleton", false, cb("SkelRainbow"))
	api:AddSlider("Rainbow Speed Skel", 1, 100, 50, "%", cb("SkelRainbowSpeed"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "TRACERS")
	api:AddCheckbox("Tracers", false, cb("Tracer"))
	api:AddDropdown("Tracer Start", {"Bottom","Center","Top","Mouse"}, "Bottom", cb("TracerOrigin"))
	api:AddSlider("Tracer Thickness", 1, 6, 1, "px", cb("TracerThick"))
	api:AddSlider("Tracer Transparency", 0, 100, 0, "%", cb100("TracerTransp"))
	color("Tracer Color", "TracerColor")
	api:AddCheckbox("Rainbow Tracers", false, cb("TracerRainbow"))
	api:AddSlider("Rainbow Speed Trc", 1, 100, 50, "%", cb("TracerRainbowSpeed"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "CHAMS")
	api:AddCheckbox("Chams", false, cb("HLChams"))
	api:AddCheckbox("Fill", true, cb("HLFillOn"))
	api:AddSlider("Fill Transparency", 0, 100, 70, "%", cb100("HLFillTransp"))
	api:AddCheckbox("Outline", false, cb("HLOutOn"))
	api:AddSlider("Outline Transparency", 0, 100, 0, "%", cb100("HLOutTransp"))
	color("Fill Color", "HLFillColor")
	color("Outline Color", "HLOutColor")
	api:AddCheckbox("Rainbow Chams", false, cb("HLRainbow"))
	api:AddSlider("Rainbow Speed HL", 1, 100, 50, "%", cb("HLRainbowSpeed"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "OFFSCREEN ARROWS")
	api:AddCheckbox("Arrows", false, cb("Arrows"))
	api:AddSlider("Arrow Size", 8, 40, 16, "px", cb("ArrowSize"))
	api:AddSlider("Arrow Edge Padding", 10, 80, 30, "px", cb("ArrowDist"))
	api:AddSlider("Arrow Transparency", 0, 100, 0, "%", cb100("ArrowTransp"))
	color("Arrow Color", "ArrowColor")
	api:AddCheckbox("Rainbow Arrows", false, cb("ArrowRainbow"))
	api:AddSlider("Rainbow Speed Arw", 1, 100, 50, "%", cb("ArrowRainbowSpeed"))
	api:AddCheckbox("Arrow Blink", false, cb("ArrowBlink"))
	api:AddSlider("Blink Speed", 1, 20, 5, "", cb("ArrowBlinkSpeed"))
	api:AddCheckbox("Arrow Outline", true, cb("ArrowOutline"))
	color("Arrow Outline Color", "ArrowOutlineColor")
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "3D BOX")
	api:AddCheckbox("3D Box", false, cb("Box3D"))
	api:AddCheckbox("3D Box Outline", false, cb("Box3DOutline"))
	api:AddDropdown("3D Outline Mode", {"Outside", "Inside", "Both"}, "Both", function(v)
		set("Box3DOutlineMode", v)
		set("Box3DOutlineSides", (v == "Outside" and 1) or (v == "Inside" and 0) or 2)
	end)
	api:AddSlider("3D Outline Thickness", 1, 5, 1, "px", cb("Box3DOutlineThick"))
	api:AddSlider("3D Outline Transparency", 0, 100, 0, "%", cb100("Box3DOutlineTransp"))
	api:AddSlider("3D Thickness", 1, 6, 1, "px", cb("Box3DThick"))
	api:AddSlider("3D Transparency", 0, 100, 0, "%", cb100("Box3DTransp"))
	api:AddCheckbox("Fill 3D Box", false, cb("Box3DFill"))
	api:AddSlider("3D Fill Transparency", 0, 100, 80, "%", cb100("Box3DFillTransp"))
	color("3D Box Color", "Box3DColor")
	color("3D Outline Color", "Box3DOutlineColor")
	color("3D Fill Color", "Box3DFillColor")
	api:AddCheckbox("Rainbow 3D Box", false, cb("Box3DRainbow"))
	api:AddSlider("Rainbow Speed 3D", 1, 100, 50, "%", cb("Box3DRainbowSpeed"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "WEAPON")
	api:AddCheckbox("Weapon / Items", false, cb("Tool"))
	api:AddDropdown("Show", {"Held Only", "Inventory All"}, get("ToolMode", "Held Only"), cb("ToolMode"))
	api:AddSlider("Max Items", 1, 64, get("ToolMaxItems", 32), "", cb("ToolMaxItems"))
	api:AddSlider("Text Size", 8, 18, 11, "px", cb("ToolSize"))
	api:AddDropdown("Position", {"Bottom","Top"}, "Bottom", cb("ToolPos"))
	color("Text Color", "ToolColor")
	api:AddCheckbox("Outline", true, cb("ToolOutline"))
	color("Outline Color", "ToolStrokeColor")
	api:AddCheckbox("Rainbow", false, cb("ToolRainbow"))
	api:AddSlider("Rainbow Speed", 1, 100, 50, "%", cb("ToolRainbowSpeed"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "FRIEND")
	api:AddCheckbox("Friend", false, cb("Friend"))
	color("Friend Color", "FriendColor")
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "HEAD DOT")
	api:AddCheckbox("Head Dot", false, cb("HeadDot"))
	color("Dot Color", "HeadDotColor")
	api:AddSlider("Dot Size", 2, 20, 6, "px", cb("HeadDotSize"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "STATE")
	api:AddCheckbox("State (Idle / Jump / Run)", false, cb("State"))
	color("State Color", "StateColor")
	api:AddSlider("Text Size", 8, 20, 10, "px", cb("StateSize"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "RIG")
	api:AddCheckbox("Rig (R6 / R15)", false, cb("Rig"))
	color("Rig Color", "RigColor")
	api:AddSlider("Text Size", 8, 20, 10, "px", cb("RigSize"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "FONT")
	api:AddDropdown("ESP Font (all text)", {"Code","SourceSans","SourceSansBold","Gotham","GothamBold","Arial","ArialBold","Ubuntu","Legacy","Roboto","RobotoMono"}, "Code", cb("GlobalFont"))
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "FOOTSTEPS")
	api:AddCheckbox("Footstep Rings", false, cb("Sound"))
	api:AddSlider("Sound Max Distance", 20, 500, 150, "st", cb("SoundMaxDist"))
	api:AddSlider("Sound Ring Size", 8, 64, 18, "", cb("SoundSize"))
	api:AddSlider("Sound Transparency", 0, 90, 0, "%", cb100("SoundTransp"))
	api:AddSlider("Sound Pulse Delay", 50, 1500, 400, "ms", function(v) set("SoundPulseDelay", v / 1000) end)
	api:AddSlider("Ring Anim Speed", 25, 300, 38, "%", cb("SoundAnimSpeed"))
	color("Sound Color", "SoundColor")
	if opts.soundIgnoreSelf then
		api:AddCheckbox("Sound Ignore Self", true, cb("SoundIgnoreSelf"))
	end
	api:AddCheckbox("Sound Distance Fade", true, cb("SoundFade"))
	api:AddCheckbox("Auto Stack Text ESP", true, cb("TextAutoStack"))
	if opts.extraBottom then opts.extraBottom(api, scroll) end
	ESPDivider(scroll)
	ESPSectionLabel(scroll, "DRAW DISTANCE")
	api:AddSlider("Max Distance", 50, 151488, 151488, " st", cb("GlobalMaxDist"))
end
local playerESP = PlayerTab:AddGroupbox("Player ESP", "Left")
local espScroll = playerESP._scroll
WireESPControls(playerESP, espScroll, "ESP_", {
	masterKey = "ESP_Master",
	masterLabel = "Enable ESP",
	soundIgnoreSelf = true,
})
local guardESP = PlayerTab:AddGroupbox("GUARD ESP", "Left")
local guardScroll = guardESP._scroll
WireESPControls(guardESP, guardScroll, "GESP_", {
	masterKey = "GuardESP_Master",
	masterLabel = "Enable Guard ESP",
	extraTop = function(api, scroll)
		api:AddCheckbox("Playable Guards", true, function(v) ConfigState.GuardESP_IncludePlayers = v end)
	end,
	extraBottom = function(api, scroll)
		ESPDivider(scroll)
		ESPSectionLabel(scroll, "NPC GUARDS")
		api:AddCheckbox("NPC Chams", false, function(v) ConfigState.GESP_NPCChams = v end)
		api:AddCheckbox("NPC Health Bar", false, function(v) ConfigState.GESP_NPCHBar = v end)
		api:AddDropdown("NPC HB Position", {"Vertical Left","Vertical Right","Horizontal Top","Horizontal Bottom"}, "Vertical Left", function(v) ConfigState.GESP_NPCHBarPos = v end)
		api:AddSlider("NPC Bar Thickness", 1, 24, 3, "px", function(v) ConfigState.GESP_NPCHBarThick = v end)
		ESPColorRow(scroll, "NPC Bar Color", ConfigState.GESP_NPCHBarColor, function(c) ConfigState.GESP_NPCHBarColor = c end)
	end,
})
local previewGroup = PlayerTab:AddGroupbox("Player Looks Like...", "Right")
local prevScroll = previewGroup._scroll
local vpfOuter = Create("Frame", { Size = UDim2.new(1, -8, 0, 240), BackgroundColor3 = Theme.Black, BorderSizePixel = 1, BorderColor3 = Color3.fromRGB(50,50,50), ZIndex = 19, Parent = prevScroll })
local vpf = Instance.new("ViewportFrame")
vpf.Size = UDim2.new(1, -2, 1, -2)
vpf.Position = UDim2.fromOffset(1, 1)
vpf.BackgroundColor3 = Color3.fromRGB(14, 14, 14)
vpf.BackgroundTransparency = 0
vpf.ZIndex = 20
vpf.Ambient = Color3.fromRGB(180, 180, 180)
vpf.LightColor = Color3.fromRGB(255, 255, 255)
vpf.LightDirection = Vector3.new(-0.5, -1, -0.5)
vpf.Parent = vpfOuter
local vpcam = Instance.new("Camera")
vpcam.Parent = vpf
vpf.CurrentCamera = vpcam
vpcam.CFrame = CFrame.new(Vector3.new(0, 2.0, -8.5), Vector3.new(0, 1.5, 0))
vpcam.FieldOfView = 50
local prevModel = nil
local prevSkelParts = {}
local prevBoxRoot = Create("Frame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	Position = UDim2.fromScale(0, 0),
	ZIndex = 30,
	Visible = true,
	Parent = vpf,
})
local prevBox2d = Create("Frame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 31,
	Parent = prevBoxRoot,
})
local prevBox2dStroke = Create("UIStroke", { Thickness = 1, Color = Theme.Accent, Parent = prevBox2d })
local prevBox2dCorner = Create("UICorner", { Parent = prevBox2d })
local prevBox2dGradientEdges = {}
local prevGradClip = Create("CanvasGroup", { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 40, Parent = prevBoxRoot })
local prevGradClipCorner = Create("UICorner", { Parent = prevGradClip })
for i = 1, 4 do
	local edge = Create("Frame", { BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 41, Parent = prevGradClip })
	Create("UIGradient", { Rotation = 0, Color = ColorSequence.new(Color3.new(1,1,1), Color3.new(0.5,0.5,0.5)), Parent = edge })
	prevBox2dGradientEdges[i] = edge
end
local prevOutClip = Create("CanvasGroup", { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 39, Parent = prevBoxRoot })
local prevOutClipCorner = Create("UICorner", { Parent = prevOutClip })
local prevOutEdges = {}
for i = 1, 4 do
	prevOutEdges[i] = Create("Frame", { BorderSizePixel = 0, BackgroundColor3 = Color3.new(0,0,0), Visible = false, ZIndex = 40, Parent = prevOutClip })
end
local prevInClip = Create("CanvasGroup", { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 42, Parent = prevBoxRoot })
local prevInClipCorner = Create("UICorner", { Parent = prevInClip })
local prevInEdges = {}
for i = 1, 4 do
	prevInEdges[i] = Create("Frame", { BorderSizePixel = 0, BackgroundColor3 = Color3.new(0,0,0), Visible = false, ZIndex = 43, Parent = prevInClip })
end
local prevBox2dOutline = Create("Frame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 30,
	Parent = prevBoxRoot,
})
local prevBox2dOutlineStroke = Create("UIStroke", { Thickness = 1, Color = Color3.fromRGB(0,0,0), Parent = prevBox2dOutline })
local prevBox2dOutlineInner = Create("Frame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 34,
	Parent = prevBoxRoot,
})
local prevBox2dOutlineInnerStroke = Create("UIStroke", { Thickness = 1, Color = Color3.fromRGB(0,0,0), Parent = prevBox2dOutlineInner })
local prevBox2dFill = Create("Frame", {
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 29,
	Parent = prevBoxRoot,
})
local prevBox2dFillGradient = Create("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255,255,255), Color3.fromRGB(80,80,80)), Parent = prevBox2dFill })
local prevBoxCorners = {}
for i = 1, 8 do
	prevBoxCorners[i] = Create("Frame", {
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 32,
		Parent = prevBoxRoot,
	})
	Create("UIGradient", { Rotation = (i % 2 == 1) and 0 or 90, Color = ColorSequence.new(Color3.new(1,1,1), Color3.new(0.5,0.5,0.5)), Parent = prevBoxCorners[i] })
end
local prevNickL = Create("TextLabel", { BackgroundTransparency = 1, Visible = false, ZIndex = 40, Parent = prevBoxRoot, TextStrokeTransparency = 0, Font = Enum.Font.Code })
local prevNickHP = Create("TextLabel", { BackgroundTransparency = 1, Visible = false, ZIndex = 44, Parent = prevBoxRoot, TextStrokeTransparency = 0, Font = Enum.Font.Code, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })
local prevHPChipShadow = Create("Frame", { BorderSizePixel = 0, Visible = false, ZIndex = 41, Parent = prevBoxRoot, BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.45 })
local prevHPChip = Create("Frame", { BorderSizePixel = 0, Visible = false, ZIndex = 42, Parent = prevBoxRoot, BackgroundColor3 = Color3.fromRGB(12, 14, 12) })
local prevHPChipCorner = nil 
local prevHPChipStroke = Create("UIStroke", { Thickness = 1, Color = Color3.fromRGB(0, 0, 0), Transparency = 0, Parent = prevHPChip })
local prevHPChipHi = Create("Frame", { BorderSizePixel = 0, Visible = false, ZIndex = 43, Parent = prevBoxRoot, BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.72 })
local prevDistL = Create("TextLabel", { BackgroundTransparency = 1, Visible = false, ZIndex = 40, Parent = prevBoxRoot, TextStrokeTransparency = 0, Font = Enum.Font.Code })
local prevStateL = Create("TextLabel", { BackgroundTransparency = 1, Visible = false, ZIndex = 40, Parent = prevBoxRoot, TextStrokeTransparency = 0, Font = Enum.Font.Code })
local prevRigL = Create("TextLabel", { BackgroundTransparency = 1, Visible = false, ZIndex = 40, Parent = prevBoxRoot, TextStrokeTransparency = 0, Font = Enum.Font.Code })
local prevHeadDot = Create("Frame", { BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, Visible = false, ZIndex = 41, Parent = prevBoxRoot })
Create("UICorner", { CornerRadius = UDim.new(1,0), Parent = prevHeadDot })
local prevSkelHead = Create("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 43, Parent = prevBoxRoot })
Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = prevSkelHead })
local prevSkelHeadStroke = Create("UIStroke", { Thickness = 1.5, Color = Color3.new(1,1,1), Transparency = 0, Parent = prevSkelHead })
local prevHBarBg = Create("Frame", { BorderSizePixel = 0, Visible = false, ZIndex = 39, Parent = prevBoxRoot, BackgroundColor3 = Color3.fromRGB(12,12,12) })
local prevHBarBgStroke = Create("UIStroke", { Thickness = 1, Color = Color3.fromRGB(0,0,0), Enabled = false, Parent = prevHBarBg })
local prevHBarFill = Create("Frame", { BorderSizePixel = 0, Visible = false, ZIndex = 40, Parent = prevBoxRoot })
local prevHBarFillGrad = Create("UIGradient", { Enabled = false, Parent = prevHBarFill })
local prevHBarNumber = Create("TextLabel", { BackgroundTransparency = 1, Visible = false, ZIndex = 44, Parent = prevBoxRoot, Font = Enum.Font.Code, TextSize = 11, TextColor3 = Color3.fromRGB(240,240,240), TextStrokeColor3 = Color3.fromRGB(0,0,0), TextStrokeTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })
local prevTracer = Create("Frame", { BorderSizePixel = 0, Visible = false, ZIndex = 38, Parent = prevBoxRoot, AnchorPoint = Vector2.new(0.5, 0.5) })
local prev3dLines = {}
for i = 1, 12 do
	prev3dLines[i] = Create("Frame", { BorderSizePixel = 0, Visible = false, ZIndex = 33, Parent = prevBoxRoot, AnchorPoint = Vector2.new(0.5, 0.5) })
end
local prevSkel2d = {}
for i = 1, 24 do
	prevSkel2d[i] = Create("Frame", { BorderSizePixel = 0, Visible = false, ZIndex = 34, Parent = prevBoxRoot, AnchorPoint = Vector2.new(0.5, 0.5) })
end
local function HidePreviewBox()
	prevBox2d.Visible = false
	prevBox2dOutline.Visible = false
	if prevBox2dOutlineInner then prevBox2dOutlineInner.Visible = false end
	prevBox2dFill.Visible = false
	if prevGradClip then prevGradClip.Visible = false end
	if prevOutClip then prevOutClip.Visible = false end
	if prevInClip then prevInClip.Visible = false end
	for _, edge in ipairs(prevBox2dGradientEdges) do edge.Visible = false end
	for i = 1, 8 do prevBoxCorners[i].Visible = false end
	prevNickL.Visible = false
	if prevNickHP then prevNickHP.Visible = false end
	if prevHPChip then prevHPChip.Visible = false end
	if prevHPChipShadow then prevHPChipShadow.Visible = false end
	if prevHPChipHi then prevHPChipHi.Visible = false end
	prevDistL.Visible = false
	prevStateL.Visible = false
	prevRigL.Visible = false
	prevHeadDot.Visible = false
	prevSkelHead.Visible = false
	prevHBarBg.Visible = false
	prevHBarFill.Visible = false
	prevHBarNumber.Visible = false
	prevTracer.Visible = false
	for i = 1, 12 do prev3dLines[i].Visible = false end
	for i = 1, 24 do if prevSkel2d[i] then prevSkel2d[i].Visible = false end end
end
local function PrevIsGuardMode()
	return ConfigState.ESP_PrevMode == "Guard"
end
local function PrevCol(playerKey, guardKey, fallback)
	if PrevIsGuardMode() then
		return ConfigState[guardKey] or ConfigState[playerKey] or fallback
	end
	return ConfigState[playerKey] or fallback
end
local function PrevFlag(playerKey, guardKey)
	if PrevIsGuardMode() then
		local v = ConfigState[guardKey]
		if v == nil then return ConfigState[playerKey] end
		return v
	end
	return ConfigState[playerKey]
end
local function GetRainbowCol(speed, offset)
	local t = (tick() * math.max(speed, 1) * 0.015 + (offset or 0)) % 1
	return Color3.fromHSV(t, 1, 1)
end
local previewOriginalVisuals = setmetatable({}, {__mode = "k"})
local previewOutlineModel = nil
local previewOutlineOwner = nil
local previewOutlineParts = {}
local function ClearPreviewOutline()
	if previewOutlineModel then pcall(function() previewOutlineModel:Destroy() end) end
	previewOutlineModel = nil
	previewOutlineOwner = nil
	table.clear(previewOutlineParts)
end
local function RestorePreviewVisuals()
	for part, saved in pairs(previewOriginalVisuals) do
		if part and part.Parent then
			pcall(function()
				part.Material = saved.Material
				part.Color = saved.Color
				part.Transparency = saved.Transparency
				part.LocalTransparencyModifier = saved.LocalTransparencyModifier
				for surface, originalColor in pairs(saved.SurfaceColors or {}) do
					if surface and surface.Parent then pcall(function() surface.Color = originalColor end) end
				end
				for decal, originalColor in pairs(saved.DecalColors or {}) do
					if decal and decal.Parent then pcall(function() decal.Color3 = originalColor end) end
				end
			end)
		end
		previewOriginalVisuals[part] = nil
	end
end
local function GetPreviewOutlinePart(sourcePart)
	local clone = previewOutlineParts[sourcePart]
	if clone and clone.Parent then return clone end
	pcall(function() sourcePart.Archivable = true end)
	local ok, newClone = pcall(function() return sourcePart:Clone() end)
	if not ok or not newClone then return nil end
	for _, child in ipairs(newClone:GetDescendants()) do
		if child:IsA("Script") or child:IsA("LocalScript") or child:IsA("ModuleScript")
		or child:IsA("SurfaceAppearance") or child:IsA("Decal") or child:IsA("Texture")
		or child:IsA("JointInstance") or child:IsA("WeldConstraint") or child:IsA("Attachment") then
			pcall(function() child:Destroy() end)
		end
	end
	newClone.Name = "PreviewChamsOutline"
	newClone.Anchored = true
	newClone.CanCollide = false
	newClone.CanTouch = false
	newClone.CanQuery = false
	newClone.Massless = true
	newClone.CastShadow = false
	newClone.Material = Enum.Material.ForceField
	newClone.Color = Color3.new(1, 1, 1)
	newClone.Transparency = 0.5
	newClone.Parent = previewOutlineModel
	previewOutlineParts[sourcePart] = newClone
	return newClone
end
local function UpdatePreviewChams()
	if not prevModel or not prevModel.Parent then
		RestorePreviewVisuals()
		ClearPreviewOutline()
		return
	end
	local highlightEnabled = PrevFlag("ESP_HLChams", "GESP_HLChams") == true
	local fillEnabled = highlightEnabled and PrevFlag("ESP_HLFillOn", "GESP_HLFillOn") ~= false
	local fillColor = PrevCol("ESP_HLFillColor", "GESP_HLFillColor", Theme.Accent)
	if PrevFlag("ESP_HLRainbow", "GESP_HLRainbow") then
		fillColor = GetRainbowCol(PrevCol("ESP_HLRainbowSpeed", "GESP_HLRainbowSpeed", 50) or 50)
	end
	local fillTransparency = math.clamp(tonumber(PrevCol("ESP_HLFillTransp", "GESP_HLFillTransp", 0.5)) or 0.5, 0, 1)
	local materialEnabled = false 
	local materialColor = PrevCol("ESP_MatChamsColor", "GESP_MatChamsColor", Theme.Accent)
	if PrevFlag("ESP_MatChamsRainbow", "GESP_MatChamsRainbow") then
		materialColor = GetRainbowCol(PrevCol("ESP_MatChamsRainbowSpeed", "GESP_MatChamsRainbowSpeed", 50) or 50)
	end
	local materialTransparency = math.clamp(tonumber(PrevCol("ESP_MatChamsTransp", "GESP_MatChamsTransp", 0.5)) or 0.5, 0, 1)
	local materialName = PrevCol("ESP_MatChamsMaterial", "GESP_MatChamsMaterial", "ForceField") or "ForceField"
	local materialEnum = Enum.Material[materialName] or Enum.Material.ForceField
	local anyChams = fillEnabled or materialEnabled
	for _, part in ipairs(prevModel:GetDescendants()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			local saved = previewOriginalVisuals[part]
			if not saved then
				saved = {
					Material = part.Material,
					Color = part.Color,
					Transparency = part.Transparency,
					LocalTransparencyModifier = part.LocalTransparencyModifier,
					SurfaceColors = {},
					DecalColors = {},
				}
				for _, child in ipairs(part:GetDescendants()) do
					if child:IsA("SurfaceAppearance") then
						saved.SurfaceColors[child] = child.Color
					elseif child:IsA("Decal") or child:IsA("Texture") then
						saved.DecalColors[child] = child.Color3
					end
				end
				previewOriginalVisuals[part] = saved
			end
			if materialEnabled then
				part.Material = materialEnum
				part.Color = materialColor
				part.Transparency = materialTransparency
				part.LocalTransparencyModifier = 0
				for surface, originalColor in pairs(saved.SurfaceColors or {}) do
					if surface and surface.Parent then pcall(function() surface.Color = materialColor end) end
				end
				for decal, originalColor in pairs(saved.DecalColors or {}) do
					if decal and decal.Parent then pcall(function() decal.Color3 = materialColor end) end
				end
			elseif fillEnabled then
				part.Material = Enum.Material.ForceField
				part.Color = fillColor
				part.Transparency = math.clamp(fillTransparency, 0, 0.92)
				part.LocalTransparencyModifier = 0
				for surface, _ in pairs(saved.SurfaceColors or {}) do
					if surface and surface.Parent then pcall(function() surface.Color = fillColor end) end
				end
				for decal, _ in pairs(saved.DecalColors or {}) do
					if decal and decal.Parent then pcall(function()
						decal.Color3 = fillColor
						decal.Transparency = math.clamp(fillTransparency, 0, 0.92)
					end) end
				end
			else
				part.Material = saved.Material
				part.Color = saved.Color
				part.Transparency = saved.Transparency
				part.LocalTransparencyModifier = saved.LocalTransparencyModifier
				for surface, originalColor in pairs(saved.SurfaceColors or {}) do
					if surface and surface.Parent then pcall(function() surface.Color = originalColor end) end
				end
				for decal, originalColor in pairs(saved.DecalColors or {}) do
					if decal and decal.Parent then pcall(function()
						decal.Color3 = originalColor
						decal.Transparency = 0
					end) end
				end
			end
		end
	end
	local outlineEnabled = highlightEnabled and PrevFlag("ESP_HLOutOn", "GESP_HLOutOn") == true
	local outlineColor = PrevCol("ESP_HLOutColor", "GESP_HLOutColor", Color3.fromRGB(0, 0, 0))
	local outlineTransparency = math.clamp(tonumber(PrevCol("ESP_HLOutTransp", "GESP_HLOutTransp", 0)) or 0, 0, 1)
	if not outlineEnabled or outlineTransparency >= 0.98 then
		ClearPreviewOutline()
		return
	end
	if previewOutlineOwner ~= prevModel or not previewOutlineModel or previewOutlineModel.Parent ~= prevModel.Parent then
		ClearPreviewOutline()
		previewOutlineOwner = prevModel
		previewOutlineModel = Instance.new("Model")
		previewOutlineModel.Name = "PreviewChamsOutlineModel"
		previewOutlineModel.Parent = prevModel.Parent
	end
	for _, sourcePart in ipairs(prevModel:GetDescendants()) do
		if sourcePart:IsA("BasePart") and sourcePart.Name ~= "HumanoidRootPart" then
			local outlinePart = GetPreviewOutlinePart(sourcePart)
			if outlinePart then
				pcall(function()
					outlinePart.CFrame = sourcePart.CFrame
					outlinePart.Size = sourcePart.Size * 1.045
					outlinePart.Anchored = true
					outlinePart.CanCollide = false
					outlinePart.CanTouch = false
					outlinePart.CanQuery = false
					outlinePart.CastShadow = false
					outlinePart.Material = Enum.Material.ForceField
					outlinePart.Color = outlineColor
					outlinePart.Transparency = math.clamp(outlineTransparency, 0, 0.92)
					outlinePart.LocalTransparencyModifier = 0
				end)
			end
		end
	end
	if not anyChams and not outlineEnabled then
		RestorePreviewVisuals()
		ClearPreviewOutline()
	end
end
local function PrevProject(worldPos, abs)
	if not vpcam or not abs or abs.X < 2 or abs.Y < 2 then
		return Vector2.new(0, 0), false
	end
	local camCF = vpcam.CFrame
	local rel = camCF:PointToObjectSpace(worldPos)
	if rel.Z >= -0.05 then
		return Vector2.new(0, 0), false
	end
	local fov = math.rad(vpcam.FieldOfView or 70)
	local tanHalf = math.tan(fov * 0.5)
	local aspect = abs.X / abs.Y
	local ndcX = (rel.X / -rel.Z) / (tanHalf * aspect)
	local ndcY = (rel.Y / -rel.Z) / tanHalf
	local x = (ndcX + 1) * 0.5 * abs.X
	local y = (1 - ndcY) * 0.5 * abs.Y
	return Vector2.new(x, y), true
end
local function PrevDrawLine(frame, p1, p2, color, thick)
	if not frame then return end
	local d = p2 - p1
	local len = d.Magnitude
	if len < 0.5 then frame.Visible = false return end
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset((p1.X + p2.X) * 0.5, (p1.Y + p2.Y) * 0.5)
	frame.Size = UDim2.fromOffset(len, math.max(1, thick or 1))
	frame.Rotation = math.deg(math.atan2(d.Y, d.X))
	frame.BackgroundColor3 = color or Color3.new(1,1,1)
	frame.BackgroundTransparency = 0
	frame.Visible = true
end
local CharacterAdapterCache = setmetatable({}, { __mode = "k" })
local AdapterIgnoredNameTokens = { "weapon", "rifle", "pistol", "gun", "sword", "knife", "projectile", "bullet", "hitbox", "hurtbox", "collision", "collider", "trigger", "sensor", "viewmodel", "previewSkeleton", "inksensepreviewskeleton", "effect", "vfx" }
local function IsWearablePart(part, model)
	local ancestor = part and part.Parent
	while ancestor and ancestor ~= model do
		if ancestor:IsA("Accessory") or ancestor:IsA("Tool") then return true end
		ancestor = ancestor.Parent
	end
	local lower = string.lower(part and part.Name or "")
	for _, token in ipairs(AdapterIgnoredNameTokens) do
		if lower:find(string.lower(token), 1, true) then return true end
	end
	return false
end
local function GetCharacterAdapter(model)
	if not model or not model:IsA("Model") then return nil end
	local now = os.clock()
	local cached = CharacterAdapterCache[model]
	if cached and now - cached.scannedAt < 0.45 then
		local valid = cached.parts and #cached.parts > 0
		if valid then
			for _, part in ipairs(cached.parts) do
				if not part or not part.Parent or not part:IsDescendantOf(model) then valid = false break end
			end
		end
		if valid and cached.humanoid and not cached.humanoid:IsDescendantOf(model) then valid = false end
		if valid then
			cached.position = (cached.root and cached.root.Parent and cached.root.Position) or cached.center
			return cached
		end
	end
	local descendants = model:GetDescendants()
	local parts, named = {}, {}
	local rootPriority = -1
	local headPriority = -1
	local torsoPriority = -1
	local rootNames = {
		humanoidrootpart = 120, hrp = 118, rootpart = 116, characterroot = 114,
		mainroot = 112, root = 108, pelvis = 98, hips = 94,
		lowertorso = 90, torso = 86, uppertorso = 82, center = 78,
	}
	local headNames = { head = 160, headpart = 120, skull = 112, cranium = 105, face = 80 }
	local torsoNames = { uppertorso = 120, torso = 116, lowertorso = 112, pelvis = 108, chest = 104, body = 100, abdomen = 96 }
	local hum
	pcall(function() hum = model:FindFirstChildWhichIsA("Humanoid", true) end)
	for _, desc in ipairs(descendants) do
		if desc:IsA("BasePart") and not IsWearablePart(desc, model) then
			local lower = string.lower(desc.Name):gsub("[%s_%-]", "")
			table.insert(parts, desc)
			local rp = rootNames[lower]
			if not rp and (lower:find("root", 1, true) or lower:find("pelvis", 1, true) or lower == "hips") then rp = 84 end
			if rp and rp > rootPriority then rootPriority = rp; named.root = desc end
			local hp = headNames[lower]
			if not hp and (lower:find("head", 1, true) or lower:find("skull", 1, true)) then hp = 90 end
			if hp and hp > headPriority then headPriority = hp; named.head = desc end
			local tp = torsoNames[lower]
			if not tp and (lower:find("torso", 1, true) or lower:find("spine", 1, true) or lower:find("chest", 1, true)) then tp = 80 end
			if tp and tp > torsoPriority then torsoPriority = tp; named.torso = desc end
		end
	end
	if #parts == 0 then return nil end
	local minBody = Vector3.new(math.huge, math.huge, math.huge)
	local maxBody = Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, part in ipairs(parts) do
		local cf, half = part.CFrame, part.Size * 0.5
		local extent = Vector3.new(
			math.abs(cf.RightVector.X) * half.X + math.abs(cf.UpVector.X) * half.Y + math.abs(cf.LookVector.X) * half.Z,
			math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z,
			math.abs(cf.RightVector.Z) * half.X + math.abs(cf.UpVector.Z) * half.Y + math.abs(cf.LookVector.Z) * half.Z
		)
		minBody = Vector3.new(math.min(minBody.X, part.Position.X - extent.X), math.min(minBody.Y, part.Position.Y - extent.Y), math.min(minBody.Z, part.Position.Z - extent.Z))
		maxBody = Vector3.new(math.max(maxBody.X, part.Position.X + extent.X), math.max(maxBody.Y, part.Position.Y + extent.Y), math.max(maxBody.Z, part.Position.Z + extent.Z))
	end
	local center = (minBody + maxBody) * 0.5
	local boxSize = maxBody - minBody
	local root = named.root
	if not root and model.PrimaryPart and model.PrimaryPart:IsA("BasePart") then root = model.PrimaryPart end
	if not root then root = named.torso end
	if not root then
		local best, bestDist = nil, math.huge
		for _, part in ipairs(parts) do
			local d = (part.Position - center).Magnitude
			if d < bestDist then best, bestDist = part, d end
		end
		root = best
	end
	local torso = named.torso or root
	local head = named.head
	local function findHighestBodyPart()
		local best, bestY = nil, -math.huge
		for _, part in ipairs(parts) do
			local top = part.Position.Y + part.Size.Y * 0.5
			if top > bestY then bestY = top; best = part end
		end
		return best
	end
	if head and torso and head ~= torso and head.Position.Y < torso.Position.Y + math.max(0.05, torso.Size.Y * 0.18) then
		head = nil
	end
	if not head then head = findHighestBodyPart() end
	local rigType = "Custom"
	if model:FindFirstChild("UpperTorso", true) then rigType = "R15"
	elseif model:FindFirstChild("Torso", true) then rigType = "R6" end
	local info = {
		model = model,
		parts = parts,
		root = root,
		head = head,
		torso = torso,
		humanoid = hum,
		center = center,
		boxSize = boxSize,
		rigType = rigType,
		scannedAt = now,
	}
	info.position = (root and root.Position) or center
	CharacterAdapterCache[model] = info
	return info
end
local function GetCharacterBonePairs(model, info, maxLinks)
	info = info or GetCharacterAdapter(model)
	maxLinks = math.clamp(tonumber(maxLinks) or 18, 1, 24)
	if not info then return {} end
	if not info.bonePairs then
		local byName = {}
		for _, part in ipairs(info.parts or {}) do
			byName[string.lower(part.Name)] = part
		end
		local function partOf(...)
			for i = 1, select("#", ...) do
				local n = select(i, ...)
				local p = byName[string.lower(n)]
				if p then return p end
			end
			return nil
		end
		-- Priority classic skeleton (neck is #2) so it never gets truncated
		local priority = {
			{"HumanoidRootPart", "UpperTorso"},
			{"UpperTorso", "Head"}, -- neck
			{"UpperTorso", "LowerTorso"},
			{"HumanoidRootPart", "LowerTorso"},
			{"UpperTorso", "LeftUpperArm"}, {"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"},
			{"UpperTorso", "RightUpperArm"}, {"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"},
			{"LowerTorso", "LeftUpperLeg"}, {"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"},
			{"LowerTorso", "RightUpperLeg"}, {"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"},
			{"HumanoidRootPart", "LeftUpperLeg"}, {"HumanoidRootPart", "RightUpperLeg"},
			{"Torso", "Head"}, -- R6 neck
			{"Torso", "Left Arm"}, {"Torso", "Right Arm"}, {"Torso", "Left Leg"}, {"Torso", "Right Leg"},
		}
		local pairsOut, seen = {}, {}
		local function addPair(a, b)
			if not a or not b or a == b then return end
			local k1, k2 = tostring(a), tostring(b)
			if seen[k1 .. k2] or seen[k2 .. k1] then return end
			seen[k1 .. k2] = true
			table.insert(pairsOut, { a, b })
		end
		for _, pair in ipairs(priority) do
			addPair(partOf(pair[1]), partOf(pair[2]))
		end
		-- Neck guarantee: torso/upper -> head even if names differ
		local head = info.head or partOf("Head")
		local torso = partOf("UpperTorso") or partOf("Torso") or info.torso
		if head and torso then
			addPair(torso, head)
		elseif head and info.root then
			addPair(info.root, head)
		end
		-- Extra motor joints (skip accessories / tools)
		local bodySet = {}
		for _, part in ipairs(info.parts or {}) do bodySet[part] = true end
		for _, joint in ipairs(model:GetDescendants()) do
			if #pairsOut >= 24 then break end
			if joint:IsA("Motor6D") then
				local p0, p1
				pcall(function() p0 = joint.Part0; p1 = joint.Part1 end)
				if p0 and p1 and bodySet[p0] and bodySet[p1] then
					local jn = string.lower(joint.Name)
					-- skip face/accessory motors that aren't body
					if not (jn:find("accessory") or jn:find("handle") or jn:find("att")) then
						addPair(p0, p1)
					end
				end
			end
		end
		info.bonePairs = pairsOut
	end
	if #info.bonePairs <= maxLinks then return info.bonePairs end
	local limited = {}
	for i = 1, maxLinks do limited[i] = info.bonePairs[i] end
	return limited
end
local function PrevModelBounds(abs)
	if not prevModel or not prevModel.Parent or not vpcam then return nil end
	local bodyNames = {
		"Head", "Torso", "UpperTorso", "LowerTorso", "HumanoidRootPart",
		"LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand",
		"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot",
		"Left Arm", "Right Arm", "Left Leg", "Right Leg",
	}
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	local any = false
	local function addPoint(worldPos)
		local sp, inFront = PrevProject(worldPos, abs)
		if inFront then
			any = true
			if sp.X < minX then minX = sp.X end
			if sp.Y < minY then minY = sp.Y end
			if sp.X > maxX then maxX = sp.X end
			if sp.Y > maxY then maxY = sp.Y end
		end
	end
	local function sample(part)
		if not part or not part:IsA("BasePart") then return end
		if part:FindFirstAncestorOfClass("Accessory") then return end
		local cf, sz = part.CFrame, part.Size
		for _, ox in ipairs({-0.5, 0.5}) do
			for _, oy in ipairs({-0.5, 0.5}) do
				for _, oz in ipairs({-0.5, 0.5}) do
					addPoint((cf * CFrame.new(sz.X * ox, sz.Y * oy, sz.Z * oz)).Position)
				end
			end
		end
		addPoint(part.Position)
	end
	for _, name in ipairs(bodyNames) do
		sample(prevModel:FindFirstChild(name))
	end
	if not any then
		local root = prevModel:FindFirstChild("HumanoidRootPart") or prevModel:FindFirstChild("Torso") or prevModel:FindFirstChild("UpperTorso")
		local head = prevModel:FindFirstChild("Head")
		if not root then return nil end
		addPoint(root.Position)
		if head then addPoint(head.Position) end
		addPoint(root.Position - Vector3.new(0, 3, 0))
	end
	if not any then return nil end
	local w = math.max(8, maxX - minX)
	local h = math.max(12, maxY - minY)
	local pad = 2
	local x = (minX + maxX) * 0.5 - w * 0.5 - pad
	local y = minY - pad
	w = w + pad * 2
	h = h + pad * 2
	return { x = x, y = y, w = w, h = h, cx = x + w * 0.5, cy = y + h * 0.5 }
end
local function ResolveBoxMode(style, legacyCornerEnabled, legacyCornerType)
	style = tostring(style or "Bounding Full")
	if style == "Corner Bounding" or style == "Bounding Corner" then
		return "Bounding Corner"
	end
	if style == "Corner Default" then
		return "Corner Default"
	end
	if style == "Full Default" then
		return "Full Default"
	end
	if style == "Bounding Full" or style == "Bounding" or style == "Full" then
		return "Bounding Full"
	end
	if style == "Corner" or legacyCornerEnabled == true then
		return (legacyCornerType == "Bounding") and "Bounding Corner" or "Corner Default"
	end
	return "Bounding Full"
end
local function ApplyFixedBoxRatio(bx, by, bw, bh, mode)
	if mode == "Corner Default" or mode == "Full Default" then
		local centerX = bx + bw * 0.5
		bw = math.max(18, math.floor(bh * 0.42 + 0.5))
		bx = math.floor(centerX - bw * 0.5)
	end
	return bx, by, bw, bh
end
local function GetBoxGradientColors(prefix)
	prefix = prefix or "ESP_"
	local c1 = ConfigState[prefix .. "Box2DGradientColor1"] or Theme.Accent
	local c2 = ConfigState[prefix .. "Box2DGradientColor2"] or c1:Lerp(Color3.new(1, 1, 1), 0.35)
	local c3 = ConfigState[prefix .. "Box2DGradientColor3"] or c2:Lerp(Color3.new(0, 0, 0), 0.25)
	local c4 = ConfigState[prefix .. "Box2DGradientColor4"] or c3:Lerp(c1, 0.5)
	local mode = ConfigState[prefix .. "Box2DGradientMode"] or "Clockwise"
	return c1, c2, c3, c4, mode
end
local function GetBoxGradientCornerColors(prefix, c1, c2, c3, c4, mode)
	if mode == "Counter Clockwise" then
		return c2, c1, c4, c3
	elseif mode == "Horizontal" then
		return c1, c4, c4, c1
	elseif mode == "Vertical" then
		return c1, c1, c4, c4
	elseif mode == "Diagonal Down" then
		return c1, c2, c4, c3
	elseif mode == "Diagonal Up" then
		return c4, c1, c2, c3
	end
	return c1, c2, c3, c4
end
local function MakeBoxGradientSequence(a, b, c, d)
	if c and d then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, a),
			ColorSequenceKeypoint.new(1 / 3, b),
			ColorSequenceKeypoint.new(2 / 3, c),
			ColorSequenceKeypoint.new(1, d)
		})
	end
	return ColorSequence.new(a, b)
end
local function GetBoxGradientSequence(prefix, segment, cornerMode)
	local c1, c2, c3, c4, mode = GetBoxGradientColors(prefix)
	if cornerMode then
		local tl, tr, br, bl = GetBoxGradientCornerColors(prefix, c1, c2, c3, c4, mode)
		local topMid = tl:Lerp(tr, 0.5)
		local rightMid = tr:Lerp(br, 0.5)
		local bottomMid = bl:Lerp(br, 0.5)
		local leftMid = tl:Lerp(bl, 0.5)
		local pairs = {
			[1] = {tl, topMid},
			[2] = {tl, leftMid},
			[3] = {topMid, tr},
			[4] = {tr, rightMid},
			[5] = {bl, bottomMid},
			[6] = {leftMid, bl},
			[7] = {bottomMid, br},
			[8] = {rightMid, br}
		}
		local pair = pairs[segment] or {c1, c2}
		return MakeBoxGradientSequence(pair[1], pair[2])
	end
	if mode == "Horizontal" then
		if segment == 1 or segment == 3 then
			return MakeBoxGradientSequence(c1, c2, c3, c4)
		end
		local side = segment == 2 and c4 or c1
		return MakeBoxGradientSequence(side, side)
	elseif mode == "Vertical" then
		if segment == 2 or segment == 4 then
			return MakeBoxGradientSequence(c1, c2, c3, c4)
		end
		local side = segment == 1 and c1 or c4
		return MakeBoxGradientSequence(side, side)
	elseif mode == "Counter Clockwise" then
		local pairs = {
			[1] = {c2, c1},
			[2] = {c1, c4},
			[3] = {c3, c4},
			[4] = {c2, c3}
		}
		local pair = pairs[segment] or {c1, c2}
		return MakeBoxGradientSequence(pair[1], pair[2])
	elseif mode == "Diagonal Down" then
		local pairs = {
			[1] = {c1, c2},
			[2] = {c2, c4},
			[3] = {c3, c4},
			[4] = {c1, c3}
		}
		local pair = pairs[segment] or {c1, c2}
		return MakeBoxGradientSequence(pair[1], pair[2])
	elseif mode == "Diagonal Up" then
		local pairs = {
			[1] = {c4, c1},
			[2] = {c1, c2},
			[3] = {c3, c2},
			[4] = {c4, c3}
		}
		local pair = pairs[segment] or {c1, c2}
		return MakeBoxGradientSequence(pair[1], pair[2])
	end
	local pairs = {
		[1] = {c1, c2},
		[2] = {c2, c3},
		[3] = {c4, c3},
		[4] = {c1, c4}
	}
	local pair = pairs[segment] or {c1, c2}
	return MakeBoxGradientSequence(pair[1], pair[2])
end
local function ApplyBoxGradientSegment(frame, prefix, segment, direction, transparency, cornerMode)
	if not frame then return end
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = math.clamp(tonumber(transparency) or 0, 0, 1)
	local gradient = frame:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Enabled = true
		gradient.Rotation = type(direction) == "number" and direction or (direction and 90 or 0)
		gradient.Color = GetBoxGradientSequence(prefix, segment, cornerMode == true)
		gradient.Transparency = NumberSequence.new(0)
	end
	frame.Visible = true
end
local function DrawSolidEdges(edges, x, y, w, h, thickness, color, transparency)
	if not edges then return end
	local t = math.max(1, math.floor(thickness or 1))
	t = math.min(t, math.max(1, math.floor(math.min(w, h) * 0.45)))
	local innerH = math.max(1, h - t * 2)
	local specs = {
		{x, y, math.max(1, w), t},
		{x + w - t, y + t, t, innerH},
		{x, y + h - t, math.max(1, w), t},
		{x, y + t, t, innerH},
	}
	for i = 1, 4 do
		local edge = edges[i]
		local spec = specs[i]
		if edge then
			edge.Position = UDim2.fromOffset(spec[1], spec[2])
			edge.Size = UDim2.fromOffset(spec[3], spec[4])
			edge.BackgroundColor3 = color or Color3.new(0, 0, 0)
			edge.BackgroundTransparency = math.clamp(tonumber(transparency) or 0, 0, 1)
			edge.BorderSizePixel = 0
			edge.Visible = true
		end
	end
end
local function ShowRoundClip(clip, corner, x, y, w, h, radius)
	if not clip then return end
	clip.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	clip.Size = UDim2.fromOffset(math.max(2, math.floor(w)), math.max(2, math.floor(h)))
	-- CanvasGroup must stay pure-white + fully transparent bg or it paints a gray disk
	clip.BackgroundColor3 = Color3.new(1, 1, 1)
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	pcall(function()
		clip.GroupColor3 = Color3.new(1, 1, 1)
		clip.GroupTransparency = 0
	end)
	clip.Visible = true
	if corner then
		corner.CornerRadius = UDim.new(0, math.max(0, math.floor(radius or 0)))
	end
end
local function HideRoundClip(clip, edges)
	if clip then clip.Visible = false end
	if edges then
		for _, edge in ipairs(edges) do
			if edge then edge.Visible = false end
		end
	end
end
local function DrawBoxGradientEdges(edges, x, y, w, h, thickness, transparency, prefix)
	if not edges then return end
	local t = math.max(1, math.floor(thickness or 1))
	t = math.min(t, math.max(1, math.floor(math.min(w, h) * 0.25)))
	local innerH = math.max(1, h - t * 2)
	local specs = {
		{x, y, math.max(1, w), t, 1, 0},
		{x + w - t, y + t, t, innerH, 2, 90},
		{x, y + h - t, math.max(1, w), t, 3, 0},
		{x, y + t, t, innerH, 4, 90},
	}
	for i = 1, 4 do
		local spec = specs[i]
		local edge = edges[i]
		if edge then
			edge.Position = UDim2.fromOffset(spec[1], spec[2])
			edge.Size = UDim2.fromOffset(spec[3], spec[4])
			ApplyBoxGradientSegment(edge, prefix, spec[5], spec[6], transparency, false)
		end
	end
end
local function UpdatePreviewBox2D()
	if not PrevFlag("ESP_Box2D", "GESP_Box2D") or not prevModel or not prevModel.Parent or not vpcam then
		HidePreviewBox()
		return
	end
	local abs = vpf.AbsoluteSize
	if abs.X < 4 or abs.Y < 4 then HidePreviewBox() return end
	local bounds = PrevModelBounds(abs)
	if not bounds then HidePreviewBox() return end
	local bx, by, bw, bh = bounds.x, bounds.y, bounds.w, bounds.h
	local boxType = ResolveBoxMode(
		PrevCol("ESP_Box2DStyle", "GESP_Box2DStyle", "Bounding Full"),
		PrevFlag("ESP_CornerBoxEnabled", "GESP_CornerBoxEnabled"),
		PrevCol("ESP_CornerBoxType", "GESP_CornerBoxType", "Default")
	)
	local cornerBoxEnabled = (boxType == "Corner Default" or boxType == "Bounding Corner" or boxType == "Corner Bounding")
	bx, by, bw, bh = ApplyFixedBoxRatio(bx, by, bw, bh, boxType)
	local bc
	if PrevFlag("ESP_Box2DRainbow", "GESP_Box2DRainbow") then
		local ok, col = pcall(GetRainbowCol, ConfigState.ESP_Box2DRainbowSpeed or ConfigState.GESP_Box2DRainbowSpeed or 50)
		bc = ok and col or Color3.fromHSV((tick() * 0.5) % 1, 1, 1)
	else
		bc = PrevCol("ESP_Box2DColor", "GESP_Box2DColor", Theme.Accent)
	end
	local thick = math.max(1, PrevCol("ESP_Box2DThick", "GESP_Box2DThick", 1) or 1)
	if type(thick) ~= "number" then thick = 1 end
	local gradientEnabled = PrevFlag("ESP_Box2DGradient", "GESP_Box2DGradient") == true
	local gradientPrefix = PrevIsGuardMode() and "GESP_" or "ESP_"
	local previewCornerLen = PrevCol("ESP_Box2DCornerLen", "GESP_Box2DCornerLen", 28)
	local style = boxType
	local transp = PrevCol("ESP_Box2DTransp", "GESP_Box2DTransp", 0) or 0
	if type(transp) ~= "number" then transp = 0 end
	if ConfigState.ESP_Box2DFill then
		prevBox2dFill.Position = UDim2.fromOffset(bx, by)
		prevBox2dFill.Size = UDim2.fromOffset(bw, bh)
		prevBox2dFill.BackgroundColor3 = ConfigState.ESP_Box2DFillColor or bc
		prevBox2dFillGradient.Color = ColorSequence.new(bc:Lerp(Color3.new(1,1,1), 0.35), bc:Lerp(Color3.new(0,0,0), 0.45))
		prevBox2dFill.BackgroundTransparency = ConfigState.ESP_Box2DFillTransp or 0.8
		prevBox2dFill.Visible = true
	else
		prevBox2dFill.Visible = false
	end
	if cornerBoxEnabled or style == "Corner" then
		prevBox2d.Visible = false
		HideRoundClip(prevGradClip, prevBox2dGradientEdges)
		HideRoundClip(prevOutClip, prevOutEdges)
		HideRoundClip(prevInClip, prevInEdges)
		prevBox2dOutline.Visible = false
		for _, edge in ipairs(prevBox2dGradientEdges) do edge.Visible = false end
		local ratio = math.clamp((tonumber(previewCornerLen) or 28) / 100, 0.08, 0.7)
		local len = math.clamp(math.floor(math.min(bw, bh) * ratio), 4, math.floor(math.min(bw, bh) * 0.5))
		local function seg(i, px, py, sw, sh, col, useGradient, vertical)
			local f = prevBoxCorners[i]
			f.Position = UDim2.fromOffset(px, py)
			f.Size = UDim2.fromOffset(math.max(1, sw), math.max(1, sh))
			f.BackgroundColor3 = col
			f.BackgroundTransparency = transp
			local gradient = f:FindFirstChildOfClass("UIGradient")
			if gradient then
				gradient.Enabled = useGradient == true
				if useGradient then ApplyBoxGradientSegment(f, gradientPrefix, i, vertical, transp, true) end
			end
			f.Visible = true
		end
		local oc = ConfigState.ESP_Box2DOutline and (ConfigState.ESP_Box2DOutlineColor or Color3.fromRGB(0,0,0)) or bc
		local ot = thick + (ConfigState.ESP_Box2DOutline and 1 or 0)
		if ConfigState.ESP_Box2DOutline then
			seg(1, bx - 1, by - 1, len + 2, ot, oc); seg(2, bx - 1, by - 1, ot, len + 2, oc)
			seg(3, bx + bw - len - 1, by - 1, len + 2, ot, oc); seg(4, bx + bw - ot, by - 1, ot, len + 2, oc)
			seg(5, bx - 1, by + bh - ot, len + 2, ot, oc); seg(6, bx - 1, by + bh - len - 1, ot, len + 2, oc)
			seg(7, bx + bw - len - 1, by + bh - ot, len + 2, ot, oc); seg(8, bx + bw - ot, by + bh - len - 1, ot, len + 2, oc)
		else
			for i = 1, 8 do prevBoxCorners[i].Visible = false end
		end
		seg(1, bx, by, len, thick, bc, gradientEnabled, false); seg(2, bx, by, thick, len, bc, gradientEnabled, true)
		seg(3, bx + bw - len, by, len, thick, bc, gradientEnabled, false); seg(4, bx + bw - thick, by, thick, len, bc, gradientEnabled, true)
		seg(5, bx, by + bh - thick, len, thick, bc, gradientEnabled, false); seg(6, bx, by + bh - len, thick, len, bc, gradientEnabled, true)
		seg(7, bx + bw - len, by + bh - thick, len, thick, bc, gradientEnabled, false); seg(8, bx + bw - thick, by + bh - len, thick, len, bc, gradientEnabled, true)
	else
		for i = 1, 8 do prevBoxCorners[i].Visible = false end
		if ConfigState.ESP_Box2DOutline then
			local oMode = ConfigState.ESP_Box2DOutlineMode or "Both"
			local oThick = math.max(1, ConfigState.ESP_Box2DOutlineThick or 1)
			local oCol = ConfigState.ESP_Box2DOutlineColor or Color3.fromRGB(0,0,0)
			local oTrans = ConfigState.ESP_Box2DOutlineTransp or 0
			local exp = oThick
			if oMode == "Outside" or oMode == "Both" then
				prevBox2dOutline.Position = UDim2.fromOffset(bx - exp, by - exp)
				prevBox2dOutline.Size = UDim2.fromOffset(bw + exp * 2, bh + exp * 2)
				prevBox2dOutlineStroke.Color = oCol
				prevBox2dOutlineStroke.Thickness = oThick
				prevBox2dOutlineStroke.Transparency = oTrans
				prevBox2dOutline.Visible = true
			else
				prevBox2dOutline.Visible = false
			end
			if oMode == "Inside" or oMode == "Both" then
				local inset = oThick + math.max(1, thick)
				local iw, ih = bw - inset * 2, bh - inset * 2
				if iw >= 4 and ih >= 4 and prevBox2dOutlineInner then
					prevBox2dOutlineInner.Position = UDim2.fromOffset(bx + inset, by + inset)
					prevBox2dOutlineInner.Size = UDim2.fromOffset(iw, ih)
					prevBox2dOutlineInnerStroke.Color = oCol
					prevBox2dOutlineInnerStroke.Thickness = math.min(oThick, 2)
					prevBox2dOutlineInnerStroke.Transparency = oTrans
					prevBox2dOutlineInner.Visible = true
				elseif prevBox2dOutlineInner then
					prevBox2dOutlineInner.Visible = false
				end
			elseif prevBox2dOutlineInner then
				prevBox2dOutlineInner.Visible = false
			end
		else
			prevBox2dOutline.Visible = false
			if prevBox2dOutlineInner then prevBox2dOutlineInner.Visible = false end
		end
		prevBox2d.Position = UDim2.fromOffset(bx, by)
		prevBox2d.Size = UDim2.fromOffset(bw, bh)
		local roundR = math.max(0, math.floor(PrevCol("ESP_Box2DRoundness", "GESP_Box2DRoundness", 0) or 0))
		roundR = math.min(roundR, math.floor(math.min(bw, bh) * 0.5))
		if prevBox2dCorner then prevBox2dCorner.CornerRadius = UDim.new(0, roundR) end
		prevBox2dStroke.Color = bc
		prevBox2dStroke.Thickness = thick
		prevBox2dStroke.Transparency = transp
		pcall(function() prevBox2dStroke.LineJoinMode = Enum.LineJoinMode.Round end)
		prevBox2d.Visible = true
		if gradientEnabled then
			prevBox2dStroke.Enabled = false
			HideRoundClip(prevOutClip, prevOutEdges)
			HideRoundClip(prevInClip, prevInEdges)
			if prevGradClip then
				prevGradClip.Position = UDim2.fromOffset(bx, by)
				prevGradClip.Size = UDim2.fromOffset(bw, bh)
				prevGradClip.BackgroundColor3 = Color3.new(1,1,1)
				prevGradClip.BackgroundTransparency = 1
				pcall(function()
					prevGradClip.GroupColor3 = Color3.new(1,1,1)
					prevGradClip.GroupTransparency = 0
				end)
				if prevGradClipCorner then prevGradClipCorner.CornerRadius = UDim.new(0, roundR) end
				-- ensure edges parented to mask
				for _, edge in ipairs(prevBox2dGradientEdges or {}) do
					if edge and edge.Parent ~= prevGradClip then edge.Parent = prevGradClip end
				end
				prevGradClip.Visible = true
			end
			DrawBoxGradientEdges(prevBox2dGradientEdges, 0, 0, bw, bh, thick, transp, gradientPrefix)
			local exp = math.max(1, ConfigState.ESP_Box2DOutlineThick or 1)
			local oCol = ConfigState.ESP_Box2DOutlineColor or Color3.fromRGB(0, 0, 0)
			local oTrans = ConfigState.ESP_Box2DOutlineTransp or 0
			local oMode = ConfigState.ESP_Box2DOutlineMode or "Both"
			if ConfigState.ESP_Box2DOutline and (oMode == "Outside" or oMode == "Both") then
				prevBox2dOutline.Position = UDim2.fromOffset(bx - exp, by - exp)
				prevBox2dOutline.Size = UDim2.fromOffset(bw + exp * 2, bh + exp * 2)
				prevBox2dOutlineStroke.Color = oCol
				prevBox2dOutlineStroke.Thickness = exp
				prevBox2dOutlineStroke.Transparency = oTrans
				pcall(function() prevBox2dOutlineStroke.LineJoinMode = Enum.LineJoinMode.Round end)
				local oc = prevBox2dOutline:FindFirstChildOfClass("UICorner")
				if oc then oc.CornerRadius = UDim.new(0, roundR + exp) end
				prevBox2dOutline.Visible = true
			else
				prevBox2dOutline.Visible = false
			end
			if ConfigState.ESP_Box2DOutline and (oMode == "Inside" or oMode == "Both") and prevBox2dOutlineInner then
				local inset = exp + math.max(1, thick)
				local iw, ih = bw - inset * 2, bh - inset * 2
				if iw >= 4 and ih >= 4 then
					prevBox2dOutlineInner.Position = UDim2.fromOffset(bx + inset, by + inset)
					prevBox2dOutlineInner.Size = UDim2.fromOffset(iw, ih)
					prevBox2dOutlineInnerStroke.Color = oCol
					prevBox2dOutlineInnerStroke.Thickness = math.max(1, math.min(exp, 2))
					prevBox2dOutlineInnerStroke.Transparency = oTrans
					local c = prevBox2dOutlineInner:FindFirstChildOfClass("UICorner")
					if c then c.CornerRadius = UDim.new(0, math.max(0, roundR - inset)) end
					prevBox2dOutlineInner.Visible = true
				else
					prevBox2dOutlineInner.Visible = false
				end
			elseif prevBox2dOutlineInner then
				prevBox2dOutlineInner.Visible = false
			end
		else
			prevBox2dStroke.Enabled = true
			for _, edge in ipairs(prevBox2dGradientEdges or {}) do if edge then edge.Visible = false end end
			HideRoundClip(prevGradClip, prevBox2dGradientEdges)
			HideRoundClip(prevOutClip, prevOutEdges)
			HideRoundClip(prevInClip, prevInEdges)
		end
	end
end
local function AnchorModel(model)
	for _, v in ipairs(model:GetDescendants()) do
		if v:IsA("BasePart") then
			v.Anchored = true
			v.CanCollide = false
			v.CastShadow = false
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.Physics) end)
		hum.PlatformStand = true
	end
end
local function CenterModel(model)
	pcall(function()
		if not model then return end
		local root = model:FindFirstChild("HumanoidRootPart")
			or model:FindFirstChild("UpperTorso")
			or model:FindFirstChild("Torso")
			or model:FindFirstChild("Head")
		if root then
			pcall(function() model.PrimaryPart = root end)
		end
		model:PivotTo(CFrame.new(0, 1.5, 0))
		if root and root.Parent then
			local off = Vector3.new(0, 1.5, 0) - root.Position
			if off.Magnitude > 0.01 then
				model:PivotTo(model:GetPivot() + off)
			end
			if root.CFrame.LookVector.Z > 0.1 then
				local p = model:GetPivot().Position
				model:PivotTo(CFrame.new(p) * CFrame.Angles(0, math.pi, 0))
			end
		end
	end)
end
local function BuildSkelLines(model)
	for _, sp in ipairs(prevSkelParts) do pcall(function() sp:Destroy() end) end
	prevSkelParts = {}
	if not model then return end
	local info = GetCharacterAdapter and GetCharacterAdapter(model) or nil
	local pairsList = {}
	if GetCharacterBonePairs and info then
		pairsList = GetCharacterBonePairs(model, info, 16)
	end
	if #pairsList == 0 then
		local PREV_BONES_R15 = {
			{"HumanoidRootPart","UpperTorso"}, {"UpperTorso","Head"},
			{"UpperTorso","LeftUpperArm"}, {"LeftUpperArm","LeftLowerArm"}, {"LeftLowerArm","LeftHand"},
			{"UpperTorso","RightUpperArm"}, {"RightUpperArm","RightLowerArm"}, {"RightLowerArm","RightHand"},
			{"HumanoidRootPart","LeftUpperLeg"}, {"LeftUpperLeg","LeftLowerLeg"}, {"LeftLowerLeg","LeftFoot"},
			{"HumanoidRootPart","RightUpperLeg"}, {"RightUpperLeg","RightLowerLeg"}, {"RightLowerLeg","RightFoot"},
		}
		local PREV_BONES_R6 = {
			{"HumanoidRootPart","Torso"}, {"Torso","Head"},
			{"Torso","Left Arm"}, {"Torso","Right Arm"},
			{"HumanoidRootPart","Left Leg"}, {"HumanoidRootPart","Right Leg"},
		}
		local bones = model:FindFirstChild("UpperTorso") and PREV_BONES_R15 or PREV_BONES_R6
		for _, bone in ipairs(bones) do
			local pA = model:FindFirstChild(bone[1], true)
			local pB = model:FindFirstChild(bone[2], true)
			if pA and pB then table.insert(pairsList, {pA, pB}) end
		end
	end
	for i, bone in ipairs(pairsList) do
		local pA, pB = bone[1], bone[2]
		if pA and pB then
			local len = math.max((pA.Position - pB.Position).Magnitude, 0.05)
			local mid = pA.Position:Lerp(pB.Position, 0.5)
			local cf = CFrame.new(mid, pB.Position) * CFrame.Angles(math.pi/2, 0, 0)
			local sp = Instance.new("Part")
			sp.Size = Vector3.new(0.07, len, 0.07)
			sp.CFrame = cf; sp.Anchored = true; sp.CanCollide = false; sp.CastShadow = false
			sp.Material = Enum.Material.Neon; sp.Color = ConfigState.ESP_SkelColor
			sp.Transparency = 1
			sp.Parent = model
			prevSkelParts[i] = sp
		end
	end
	local head = (info and info.head) or model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local ring = Instance.new("Part")
		ring.Name = "InksensePrevSkelHead"
		ring.Shape = Enum.PartType.Cylinder
		local diam = math.max(head.Size.X, head.Size.Z) * 0.95
		ring.Size = Vector3.new(0.07, diam, diam)
		ring.CFrame = head.CFrame * CFrame.Angles(0, 0, math.rad(90))
		ring.Anchored = true
		ring.CanCollide = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Color = ConfigState.ESP_SkelColor or Color3.fromRGB(240, 240, 240)
		ring.Transparency = 1
		ring.Parent = model
		prevSkelParts[#prevSkelParts + 1] = ring
	end
end
local prevHBGui, prevHBBg, prevHBFill = nil, nil, nil
local prevNGui, prevNLabel = nil, nil
local prevDGui, prevDLabel = nil, nil
local prevTGui, prevTLabel = nil, nil
local prevIdleTrack = nil
local function StopPreviewIdle()
	if prevIdleTrack then
		pcall(function() prevIdleTrack:Stop() end)
		prevIdleTrack = nil
	end
end
local function PlayPreviewIdle(model)
	StopPreviewIdle()
	local hum = model and model:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	local isR6 = hum.RigType == Enum.HumanoidRigType.R6 or model:FindFirstChild("Torso")
	local anim = Instance.new("Animation")
	anim.AnimationId = isR6 and "rbxassetid://180435571" or "rbxassetid://507766666"
	local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
	if ok and track then
		track.Looped = true
		pcall(function() track.Priority = Enum.AnimationPriority.Idle end)
		track:Play()
		prevIdleTrack = track
	end
end
local function BuildBillboards(model)
	if prevHBGui then pcall(function() prevHBGui:Destroy() end) end
	if prevNGui then pcall(function() prevNGui:Destroy() end) end
	if prevDGui then pcall(function() prevDGui:Destroy() end) end
	if prevTGui then pcall(function() prevTGui:Destroy() end) end
	prevHBGui, prevNGui, prevDGui, prevTGui = nil, nil, nil, nil
	local function board(adornee, size, offset)
		local g = Instance.new("BillboardGui")
		g.AlwaysOnTop = true
		g.LightInfluence = 0
		g.MaxDistance = 1000
		g.Size = size
		g.StudsOffset = offset
		g.Adornee = adornee
		g.Parent = model
		return g
	end
	local hbAdornee = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")
	if hbAdornee then
		prevHBGui = board(hbAdornee, UDim2.fromOffset(8, 70), Vector3.new(-1.6, 0.2, 0))
		prevHBBg = Instance.new("Frame"); prevHBBg.Size = UDim2.fromScale(1,1); prevHBBg.BackgroundColor3 = ConfigState.ESP_HBarBgColor or Color3.fromRGB(20,20,20); prevHBBg.BorderSizePixel = 0; prevHBBg.Parent = prevHBGui
		prevHBFill = Instance.new("Frame"); prevHBFill.Size = UDim2.new(1,0,0.75,0); prevHBFill.AnchorPoint = Vector2.new(0,1); prevHBFill.Position = UDim2.fromScale(0,1); prevHBFill.BorderSizePixel = 0; prevHBFill.BackgroundColor3 = ConfigState.ESP_HBarColHigh; prevHBFill.Parent = prevHBBg
	end
	local nkAdornee = model:FindFirstChild("Head") or hbAdornee
	if nkAdornee then
		prevNGui = board(nkAdornee, UDim2.fromOffset(160, 22), Vector3.new(0, 1.6, 0))
		prevNLabel = Instance.new("TextLabel"); prevNLabel.Size = UDim2.fromScale(1,1); prevNLabel.BackgroundTransparency = 1; prevNLabel.Font = Enum.Font.Code; prevNLabel.TextSize = 14; prevNLabel.TextColor3 = ConfigState.ESP_NickColor; prevNLabel.TextStrokeTransparency = 0; prevNLabel.Text = "inksense"; prevNLabel.Parent = prevNGui
	end
	local dtAdornee = model:FindFirstChild("LowerTorso") or model:FindFirstChild("Torso") or hbAdornee
	if dtAdornee then
		prevDGui = board(dtAdornee, UDim2.fromOffset(100, 18), Vector3.new(0, -2.4, 0))
		prevDLabel = Instance.new("TextLabel"); prevDLabel.Size = UDim2.fromScale(1,1); prevDLabel.BackgroundTransparency = 1; prevDLabel.Font = Enum.Font.Code; prevDLabel.TextSize = 12; prevDLabel.TextColor3 = ConfigState.ESP_DistColor; prevDLabel.TextStrokeTransparency = 0; prevDLabel.Text = "12 st"; prevDLabel.Parent = prevDGui
		prevTGui = board(dtAdornee, UDim2.fromOffset(120, 18), Vector3.new(0, -3.2, 0))
		prevTLabel = Instance.new("TextLabel"); prevTLabel.Size = UDim2.fromScale(1,1); prevTLabel.BackgroundTransparency = 1; prevTLabel.Font = Enum.Font.Code; prevTLabel.TextSize = 12; prevTLabel.TextColor3 = ConfigState.ESP_ToolColor or Color3.new(1,1,1); prevTLabel.TextStrokeTransparency = 0; prevTLabel.Text = "Tool"; prevTLabel.Parent = prevTGui
	end
end
local vpfLoadLabel = Create("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	TextSize = 11,
	TextColor3 = Theme.TextDim,
	Text = "Loading avatar...",
	ZIndex = 25,
	Parent = vpf,
})
local function HidePreviewLoading()
	if vpfLoadLabel then
		vpfLoadLabel.Visible = false
		pcall(function() vpfLoadLabel:Destroy() end)
		vpfLoadLabel = nil
	end
end
local function PreparePreviewModel(model)
	if not model then return end
	for _, v in ipairs(model:GetDescendants()) do
		if v:IsA("Script") or v:IsA("LocalScript") or v:IsA("ModuleScript") then
			pcall(function() v:Destroy() end)
		elseif v:IsA("BasePart") then
			v.CanCollide = false
			v.CastShadow = false
			v.Anchored = true
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = false
		hum.AutoRotate = false
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.RunningNoPhysics) end)
	end
	local world = vpf:FindFirstChildOfClass("WorldModel")
	if not world then
		world = Instance.new("WorldModel")
		world.Parent = vpf
	end
	RestorePreviewVisuals()
	ClearPreviewOutline()
	if prevModel then pcall(function() prevModel:Destroy() end) end
	for _, ch in ipairs(world:GetChildren()) do
		pcall(function() ch:Destroy() end)
	end
	prevModel = model
	prevModel.Parent = world
	CenterModel(prevModel)
	for _, v in ipairs(prevModel:GetDescendants()) do
		if v:IsA("BasePart") then
			v.CanCollide = false
			v.CastShadow = false
			v.Anchored = true
			v.LocalTransparencyModifier = 0
			if v.Name == "HumanoidRootPart" then
				v.Transparency = 1
			end
		elseif v:IsA("Decal") or v:IsA("Texture") then
			v.Transparency = 0
		end
	end
	CenterModel(prevModel)
	BuildSkelLines(prevModel)
	BuildBillboards(prevModel)
	pcall(function() PlayPreviewIdle(prevModel) end)
	pcall(function()
		local root = prevModel:FindFirstChild("HumanoidRootPart")
			or prevModel:FindFirstChild("Torso")
			or prevModel:FindFirstChild("UpperTorso")
			or prevModel:FindFirstChild("Head")
		local lookY = (root and root.Position.Y) or 1.5
		prevAngleH = -math.pi * 0.5
		prevAngleV = 0
		prevDist = 8.5
		vpcam.FieldOfView = 50
		vpcam.CFrame = CFrame.new(Vector3.new(0, lookY + 0.3, -8.5), Vector3.new(0, lookY, 0))
		vpf.CurrentCamera = vpcam
	end)
	HidePreviewLoading()
end
TrackThread(task.spawn(function()
	if not ScriptActive then return end
	local function countAcc(m)
		if not m then return 0 end
		local n = 0
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("Accessory") or d:IsA("LayeredClothing") then n = n + 1 end
		end
		return n
	end
	local function cloneLive()
		local char = LocalPlayer.Character
		if not char then
			local okw, c = pcall(function() return LocalPlayer.CharacterAdded:Wait() end)
			if okw then char = c end
		end
		if not char or not ScriptActive then return nil end
		pcall(function() char:WaitForChild("Humanoid", 5) end)
		pcall(function() char:WaitForChild("Head", 5) end)
		if not ScriptActive then return nil end
		task.wait(0.15)
		if not ScriptActive then return nil end
		for _, d in ipairs(char:GetDescendants()) do
			pcall(function() d.Archivable = true end)
		end
		pcall(function() char.Archivable = true end)
		local ok, cloned = pcall(function() return char:Clone() end)
		return (ok and cloned) or nil
	end
	local quick = cloneLive()
	if not ScriptActive then
		if quick then pcall(function() quick:Destroy() end) end
		return
	end
	if quick then
		PreparePreviewModel(quick)
	end
	local needCatalog = not prevModel or not prevModel:FindFirstChild("Head")
	if needCatalog then
		local ok, model = pcall(function()
			if type(Players.CreateHumanoidModelFromUserIdAsync) == "function" then
				return Players:CreateHumanoidModelFromUserIdAsync(LocalPlayer.UserId)
			end
			if type(Players.CreateHumanoidModelFromUserId) == "function" then
				return Players:CreateHumanoidModelFromUserId(LocalPlayer.UserId)
			end
			local desc
			if type(Players.GetHumanoidDescriptionFromUserIdAsync) == "function" then
				desc = Players:GetHumanoidDescriptionFromUserIdAsync(LocalPlayer.UserId)
			else
				desc = Players:GetHumanoidDescriptionFromUserId(LocalPlayer.UserId)
			end
			local rig = Enum.HumanoidRigType.R15
			if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Torso") and not LocalPlayer.Character:FindFirstChild("UpperTorso") then
				rig = Enum.HumanoidRigType.R6
			end
			return Players:CreateHumanoidModelFromDescription(desc, rig)
		end)
		if not ScriptActive then
			if ok and model then pcall(function() model:Destroy() end) end
			return
		end
		if ok and model then
			PreparePreviewModel(model)
		end
	end
	if not ScriptActive then return end
	if not prevModel then
		local dummy = Instance.new("Model")
		local function mkPart(name, size, pos, color)
			local part = Instance.new("Part")
			part.Name = name; part.Size = size; part.Position = pos; part.Color = color
			part.Anchored = true; part.Parent = dummy
			return part
		end
		mkPart("HumanoidRootPart", Vector3.new(2,2,1), Vector3.new(0,0,0), Color3.new(1,1,1))
		mkPart("Torso", Vector3.new(2,2,1), Vector3.new(0,0,0), Color3.fromRGB(50,50,100))
		mkPart("Head", Vector3.new(1.2,1.2,1.2), Vector3.new(0,1.6,0), Color3.fromRGB(255,200,150))
		mkPart("Left Arm", Vector3.new(1,2,1), Vector3.new(-1.5,0,0), Color3.fromRGB(255,200,150))
		mkPart("Right Arm", Vector3.new(1,2,1), Vector3.new(1.5,0,0), Color3.fromRGB(255,200,150))
		mkPart("Left Leg", Vector3.new(1,2,1), Vector3.new(-0.5,-2,0), Color3.fromRGB(50,100,50))
		mkPart("Right Leg", Vector3.new(1,2,1), Vector3.new(0.5,-2,0), Color3.fromRGB(50,100,50))
		PreparePreviewModel(dummy)
	end
	HidePreviewLoading()
end))
local prevAngleH = -math.pi * 0.5  
local prevAngleV = 0 
local prevDist   = 8.5
local prevDragging = false
local prevDragLast = Vector2.new()
local prevHover = false
local previewScrollStates = {}
local function IsMouseOverPreview()
	local m = UserInputService:GetMouseLocation()
	local pos = vpfOuter.AbsolutePosition
	local size = vpfOuter.AbsoluteSize
	return m.X >= pos.X and m.X <= pos.X + size.X and m.Y >= pos.Y and m.Y <= pos.Y + size.Y
end
local function SetPreviewScrollLock(locked)
	if locked then
		local ancestor = vpfOuter.Parent
		while ancestor do
			if ancestor:IsA("ScrollingFrame") and previewScrollStates[ancestor] == nil then
				previewScrollStates[ancestor] = ancestor.ScrollingEnabled
				ancestor.ScrollingEnabled = false
			end
			ancestor = ancestor.Parent
		end
	else
		for frame, wasEnabled in pairs(previewScrollStates) do
			if frame and frame.Parent then frame.ScrollingEnabled = wasEnabled end
		end
		table.clear(previewScrollStates)
	end
end
vpfOuter.Active = true
vpf.Active = true
TrackConn(vpfOuter.MouseEnter:Connect(function()
	prevHover = true
	SetPreviewScrollLock(true)
end))
TrackConn(vpfOuter.MouseLeave:Connect(function()
	prevHover = false
	if not prevDragging then SetPreviewScrollLock(false) end
end))
TrackConn(vpfOuter.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 and IsMouseOverPreview() then
		prevDragging = true
		prevHover = true
		prevDragLast = Vector2.new(input.Position.X, input.Position.Y)
		SetPreviewScrollLock(true)
	end
end))
TrackConn(vpfOuter.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		prevDragging = false
		if not IsMouseOverPreview() then
			prevHover = false
			SetPreviewScrollLock(false)
		end
	end
end))
TrackConn(UserInputService.InputChanged:Connect(function(input)
	if prevDragging and input.UserInputType == Enum.UserInputType.MouseMovement then
		local cur = Vector2.new(input.Position.X, input.Position.Y)
		local delta = cur - prevDragLast; prevDragLast = cur
		prevAngleH = prevAngleH + delta.X * 0.012
		prevAngleV = math.clamp(prevAngleV - delta.Y * 0.008, -0.65, 0.65)
	elseif input.UserInputType == Enum.UserInputType.MouseWheel then
		if IsMouseOverPreview() then
			prevDist = math.clamp(prevDist - input.Position.Z * 0.45, 3.5, 14)
		end
	end
end))
previewGroup:AddCheckbox("Auto Rotate", false, function(v) ConfigState.ESP_PrevAutoRot = v end)
previewGroup:AddSlider("Rotate Speed", 1, 100, 40, "%", function(v) ConfigState.ESP_PrevRotSpeed = v end)
previewGroup:AddButton("Reset Camera", function() prevAngleH = -math.pi * 0.5; prevAngleV = 0; prevDist = 8.5 end)
previewGroup:AddDropdown("Preview Mode", {"Player", "Guard"}, "Player", function(v)
	ConfigState.ESP_PrevMode = v
end)
local MainGroup = RebellTab:AddGroupbox("INKSENSE v50", "Left")
local PerformFullUnload
MainGroup:AddButton("Unload Script", function()
	if PerformFullUnload then PerformFullUnload(true) end
end)
MainGroup:AddButton("Remove All World Effects", function()
	ConfigState.FogEnabled = false; ConfigState.RainEnabled = false; ConfigState.SnowEnabled = false
	ConfigState.WorldChangerEnabled = false; ConfigState.Fullbright = false; ConfigState.NightMode = false
	ConfigState.LightingEnabled = false; ConfigState.SunlightEnabled = false
	ConfigState.ExposureValue = 0; ConfigState.ContrastValue = 0; ConfigState.SaturationValue = 0
	pcall(UpdateEverywhereFog); pcall(UpdateColorCorrection)
end)
local function ApplyMenuAccent(hue)
    hue = math.clamp(tonumber(hue) or 0.20, 0, 1)
    local oldMain, oldDark = Theme.UIAccent, Theme.UIAccentDark
    local newMain = Color3.fromHSV(hue, 0.77294686, 0.81176471)
    local newDark = Color3.fromHSV(hue, 0.78666667, 0.58823529)
    Theme.UIAccent, Theme.UIAccentDark = newMain, newDark
    Theme.Accent, Theme.AccentDark = newMain, newDark
    local guiRoot = env._InksenseUI
    if not guiRoot then return end
    for _, obj in ipairs(guiRoot:GetDescendants()) do
        if obj:IsA("GuiObject") then
            if obj.BackgroundColor3 == oldMain then obj.BackgroundColor3 = newMain end
            if obj.BackgroundColor3 == oldDark then obj.BackgroundColor3 = newDark end
            if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                if obj.TextColor3 == oldMain then obj.TextColor3 = newMain end
                if obj.TextColor3 == oldDark then obj.TextColor3 = newDark end
            end
        elseif obj:IsA("UIGradient") then
            local oldSeq = obj.Color
            local points = {}
            for _, kp in ipairs(oldSeq.Keypoints) do
                local c = kp.Value
                if c == oldMain then c = newMain elseif c == oldDark then c = newDark end
                table.insert(points, ColorSequenceKeypoint.new(kp.Time, c))
            end
            obj.Color = ColorSequence.new(points)
        end
    end
end
local InfoGroup = MiscTab:AddGroupbox("Info", "Right")
InfoGroup:AddButton("v50 Skeet UI + Fog hybrid fix", function() end)
InfoGroup:AddButton("Fog / Weather / ESP / Preview ready", function() end)
local MiscGroup = MiscTab:AddGroupbox("UI UTILITIES", "Left")
MiscGroup:AddButton("Close All Popups", function()
	if Window.OpenDropdown and Window.OpenDropdown.Close then Window.OpenDropdown.Close() end
	if Window.OpenPicker then Window.OpenPicker.Visible = false end
end)
MiscGroup:AddButton("Center / Reset Window", function()
	if Window and Window.MainFrame then
		Window.MainFrame.Size = UDim2.fromOffset(740, 590)
		Window.MainFrame.Position = UDim2.new(0.5, -370, 0.5, -295)
	end
end)
local UISetGroup = SettingsTab:AddGroupbox("Interface", "Left")
UISetGroup:AddSlider("Notification Duration", 1, 30, 18, "s", function(v) ConfigState.UI_NotifDuration = v end)
UISetGroup:AddSlider("Menu Accent Hue", 0, 100, 21.46, "%", function(v) ConfigState.UI_AccentHue = v / 100; ApplyMenuAccent(v / 100) end)
UISetGroup:AddCheckbox("Notifications", true, function(v) ConfigState.UI_NotifEnabled = v end)
UISetGroup:AddButton("Reset UI Position", function()
	if Window and Window.MainFrame then
		Window.MainFrame.Position = UDim2.new(0.5, -370, 0.5, -295)
		Window.MainFrame.Size = UDim2.new(0, 740, 0, 590)
	end
end)
ApplyMenuAccent(ConfigState.UI_AccentHue)
local BehGroup = SettingsTab:AddGroupbox("Behavior", "Right")
BehGroup:AddButton("Reset All World Settings", function()
	ConfigState.FogEnabled = false; ConfigState.FogTransparency = 75; ConfigState.FogHeight = 90; ConfigState.FogGlare = 0
	ConfigState.RainEnabled = false; ConfigState.SnowEnabled = false
	ConfigState.WorldChangerEnabled = false; ConfigState.Fullbright = false; ConfigState.NightMode = false
	ConfigState.LightingEnabled = false; ConfigState.SunlightEnabled = false
	ConfigState.ExposureValue = 0; ConfigState.ContrastValue = 0; ConfigState.SaturationValue = 0
	ConfigState.TintColor = Color3.fromRGB(255,255,255)
	pcall(UpdateEverywhereFog); pcall(UpdateColorCorrection)
end)
BehGroup:AddButton("Reset All ESP Settings", function()
	ConfigState.ESP_Master = false
	ConfigState.ESP_Box2D = false; ConfigState.ESP_Box3D = false; ConfigState.ESP_HBar = false
	ConfigState.ESP_Skel = false; ConfigState.ESP_Tracer = false; ConfigState.ESP_Arrows = false
	ConfigState.ESP_Nick = false; ConfigState.ESP_Dist = false; ConfigState.ESP_Tool = false
	ConfigState.ESP_HLChams = false; ConfigState.ESP_MatChams = false
	ConfigState.ESP_HeadDot = false; ConfigState.ESP_State = false; ConfigState.ESP_Rig = false
end)
local CfgGroup = ConfigsTab:AddGroupbox("Configuration", "Left")
local function SerializeColor(c)
	if typeof(c) ~= "Color3" then return nil end
	return {R = c.R, G = c.G, B = c.B}
end
local function DeserializeColor(t)
	if type(t) ~= "table" or not t.R then return Color3.new(1,1,1) end
	return Color3.new(t.R, t.G, t.B)
end
local function BuildSaveTable()
	local out = {}
	for k, v in pairs(ConfigState) do
		if typeof(v) == "Color3" then out[k] = SerializeColor(v)
		elseif typeof(v) == "EnumItem" then out[k] = tostring(v)
		elseif type(v) == "number" or type(v) == "boolean" or type(v) == "string" then out[k] = v
		end
	end
	return out
end
local function ApplySaveTable(data)
	if type(data) ~= "table" then return end
	for k, v in pairs(data) do
		if ConfigState[k] ~= nil then
			if typeof(ConfigState[k]) == "Color3" and type(v) == "table" then
				ConfigState[k] = DeserializeColor(v)
			elseif type(ConfigState[k]) == type(v) then
				ConfigState[k] = v
			end
		end
	end
	pcall(UpdateEverywhereFog)
	pcall(UpdateColorCorrection)
end
CfgGroup:AddButton("Save Config (getgenv)", function()
	local ok, enc = pcall(function()
		local data = BuildSaveTable()
		if game:GetService("HttpService") then
			return game:GetService("HttpService"):JSONEncode(data)
		end
		return nil
	end)
	if ok and enc then
		env._InksenseConfig = enc
		if writefile then pcall(writefile, "inksense_config.json", enc) end
	else
		env._InksenseConfig = BuildSaveTable()
	end
end)
CfgGroup:AddButton("Load Config (getgenv)", function()
	local raw = env._InksenseConfig
	if type(raw) == "string" and game:GetService("HttpService") then
		local ok, data = pcall(function() return game:GetService("HttpService"):JSONDecode(raw) end)
		if ok then ApplySaveTable(data) end
	elseif type(raw) == "table" then
		ApplySaveTable(raw)
	elseif isfile and isfile("inksense_config.json") and readfile then
		local ok, data = pcall(function()
			return game:GetService("HttpService"):JSONDecode(readfile("inksense_config.json"))
		end)
		if ok then ApplySaveTable(data) end
	end
end)
CfgGroup:AddButton("Reset Config to Defaults", function()
	ConfigState.FogEnabled = false; ConfigState.FogTransparency = 75; ConfigState.FogHeight = 90; ConfigState.FogGlare = 0
	ConfigState.RainEnabled = false; ConfigState.SnowEnabled = false
	ConfigState.ESP_Master = false
	ConfigState.ExposureValue = 0; ConfigState.ContrastValue = 0; ConfigState.SaturationValue = 0
	pcall(UpdateEverywhereFog); pcall(UpdateColorCorrection)
end)
local CfgInfo = ConfigsTab:AddGroupbox("Notes", "Right")
CfgInfo:AddButton("Saves Color3 / numbers / bools", function() end)
CfgInfo:AddButton("writefile if available", function() end)
local GamesInfo = GamesTab:AddGroupbox("Games", "Left")
GamesInfo:AddButton("Per-game profiles — extend here", function() end)
local PlayerRowsGroup = PlayerListTab:AddGroupbox("PLAYERS", "Left")
local PlayerDetailsGroup = PlayerListTab:AddGroupbox("PLAYER INFO", "Right")
local playerListScroll = PlayerRowsGroup._scroll
local playerDetailsScroll = PlayerDetailsGroup._scroll
local playerListRows = {}
local selectedListPlayer = nil
local selectedHealthConnection = nil
local playerInfoFields = {}
local function AddPlayerInfoField(labelText)
	local holder = Create("Frame", {
		Size = UDim2.new(1, -8, 0, 18),
		BackgroundTransparency = 1,
		ZIndex = 19,
		Parent = playerDetailsScroll,
	})
	Create("TextLabel", {
		Size = UDim2.new(0.42, 0, 1, 0),
		Position = UDim2.fromOffset(4, 0),
		BackgroundTransparency = 1,
		Font = GUI_FONT_BOLD,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.TextDim,
		Text = labelText,
		ZIndex = 20,
		Parent = holder,
	})
	local value = Create("TextLabel", {
		Size = UDim2.new(0.58, -4, 1, 0),
		Position = UDim2.new(0.42, 0, 0, 0),
		BackgroundTransparency = 1,
		Font = GUI_FONT,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.Text,
		Text = "-",
		ZIndex = 20,
		Parent = holder,
	})
	playerInfoFields[labelText] = value
	return value
end
AddPlayerInfoField("Username")
AddPlayerInfoField("Display name")
AddPlayerInfoField("Team")
AddPlayerInfoField("User ID")
AddPlayerInfoField("Rig type")
AddPlayerInfoField("Health")
AddPlayerInfoField("Guard")
local selectedPlayerHint = Create("TextLabel", {
	Size = UDim2.new(1, -8, 0, 28),
	BackgroundTransparency = 1,
	Font = GUI_FONT,
	TextSize = 9,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextColor3 = Theme.TextDim,
	Text = "Select a player from the list.",
	ZIndex = 20,
	Parent = playerDetailsScroll,
})
local function SetPlayerInfo(player)
	selectedListPlayer = player
	if selectedHealthConnection then
		pcall(function() selectedHealthConnection:Disconnect() end)
		selectedHealthConnection = nil
	end
	local function setField(key, value)
		if playerInfoFields[key] then playerInfoFields[key].Text = tostring(value or "-") end
	end
	if not player then
		setField("Username", "-")
		setField("Display name", "-")
		setField("Team", "-")
		setField("User ID", "-")
		setField("Rig type", "-")
		setField("Health", "-")
		setField("Guard", "-")
		selectedPlayerHint.Text = "Select a player from the list."
	else
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local rig = humanoid and tostring(humanoid.RigType):match("R6") and "R6"
			or (humanoid and "R15" or "Unknown")
		setField("Username", "@" .. player.Name)
		setField("Display name", player.DisplayName)
		setField("Team", player.Team and player.Team.Name or "None")
		setField("User ID", player.UserId)
		setField("Rig type", rig)
		setField("Health", humanoid and (math.floor(humanoid.Health + 0.5) .. " / " .. math.floor(humanoid.MaxHealth + 0.5)) or "Unknown")
		setField("Guard", player:GetAttribute("IsGuard") and "Yes" or "No")
		selectedPlayerHint.Text = "Selected player information"
		if humanoid then
			selectedHealthConnection = TrackConn(humanoid.HealthChanged:Connect(function()
				if selectedListPlayer == player then
					setField("Health", math.floor(humanoid.Health + 0.5) .. " / " .. math.floor(humanoid.MaxHealth + 0.5))
				end
			end))
		end
	end
	for target, row in pairs(playerListRows) do
		if row and row.Parent then
			row.BackgroundColor3 = (target == selectedListPlayer) and Color3.fromRGB(36, 43, 26) or Theme.ControlBottom
			local marker = row:FindFirstChild("SelectionMarker")
			if marker then marker.BackgroundTransparency = (target == selectedListPlayer) and 0 or 1 end
		end
	end
end
local function RefreshPlayerList()
	for player, row in pairs(playerListRows) do
		if row then pcall(function() row:Destroy() end) end
		playerListRows[player] = nil
	end
	local players = Players:GetPlayers()
	table.sort(players, function(a, b)
		local an = string.lower(a.DisplayName .. a.Name)
		local bn = string.lower(b.DisplayName .. b.Name)
		return an < bn
	end)
	if #players == 0 then
		Create("TextLabel", {
			Size = UDim2.new(1, -8, 0, 20),
			BackgroundTransparency = 1,
			Font = GUI_FONT,
			TextSize = 10,
			TextColor3 = Theme.TextDim,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "  No players found",
			ZIndex = 20,
			Parent = playerListScroll,
		})
	else
		for index, player in ipairs(players) do
			local row = Create("TextButton", {
				Size = UDim2.new(1, -8, 0, 22),
				BackgroundColor3 = (player == selectedListPlayer) and Color3.fromRGB(36, 43, 26) or Theme.ControlBottom,
				BorderSizePixel = 1,
				BorderColor3 = Theme.MidBorder,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 20,
				Parent = playerListScroll,
			})
			row.LayoutOrder = index + 10
			local marker = Create("Frame", {
				Name = "SelectionMarker",
				Size = UDim2.new(0, 2, 1, -4),
				Position = UDim2.fromOffset(2, 2),
				BackgroundColor3 = Theme.UIAccent,
				BackgroundTransparency = (player == selectedListPlayer) and 0 or 1,
				BorderSizePixel = 0,
				ZIndex = 22,
				Parent = row,
			})
			Create("TextLabel", {
				Size = UDim2.new(0.62, -10, 1, 0),
				Position = UDim2.fromOffset(9, 0),
				BackgroundTransparency = 1,
				Font = GUI_FONT,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Theme.Text,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = player.DisplayName,
				ZIndex = 21,
				Parent = row,
			})
			Create("TextLabel", {
				Size = UDim2.new(0.38, -8, 1, 0),
				Position = UDim2.new(0.62, 0, 0, 0),
				BackgroundTransparency = 1,
				Font = GUI_FONT,
				TextSize = 9,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = Theme.TextDim,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = "@" .. player.Name,
				ZIndex = 21,
				Parent = row,
			})
			TrackConn(row.MouseEnter:Connect(function()
				if selectedListPlayer ~= player then row.BackgroundColor3 = Theme.ControlTop end
			end))
			TrackConn(row.MouseLeave:Connect(function()
				if selectedListPlayer ~= player then row.BackgroundColor3 = Theme.ControlBottom end
			end))
			TrackConn(row.MouseButton1Click:Connect(function() SetPlayerInfo(player) end))
			playerListRows[player] = row
		end
	end
	if selectedListPlayer and not selectedListPlayer.Parent then SetPlayerInfo(nil) end
end
PlayerRowsGroup:AddButton("Refresh players", RefreshPlayerList)
PlayerDetailsGroup:AddButton("Clear selection", function() SetPlayerInfo(nil) end)
RefreshPlayerList()
TrackThread(task.defer(function()
	task.wait()
	RefreshPlayerList()
end))
TrackConn(Players.PlayerAdded:Connect(function()
	TrackThread(task.defer(RefreshPlayerList))
end))
TrackConn(Players.PlayerRemoving:Connect(function(player)
	if player == selectedListPlayer then SetPlayerInfo(nil) end
	TrackThread(task.defer(RefreshPlayerList))
end))
VisualsTab.Select()
local espGui = Create("ScreenGui", { Parent = Window.Gui.Parent, ResetOnSpawn = false, DisplayOrder = 2147483647, IgnoreGuiInset = true })
espGui.Name = "InksenseLiveESP"
env._InksenseESP = espGui
local espObjects  = {}
local drawPools   = {}
local entityData = {}
local function GetHealthColor(pct)
	if ConfigState.ESP_HBarRainbow then return GetRainbowCol(ConfigState.ESP_HBarRainbowSpeed) end
	pct = math.clamp(pct, 0, 1)
	local low = ConfigState.ESP_HBarColLow or Color3.fromRGB(220,50,50)
	local mid = ConfigState.ESP_HBarColMid or Color3.fromRGB(220,180,0)
	local high = ConfigState.ESP_HBarColHigh or Color3.fromRGB(80,200,80)
	if pct <= 0.5 then return low:Lerp(mid, pct * 2)
	else return mid:Lerp(high, (pct - 0.5) * 2) end
end
local function GetESPTextSize(base)
	local b = tonumber(base) or 12
	local scale = math.clamp((ConfigState.ESP_TextScale or 100) / 100, 0.5, 2.5)
	return math.clamp(math.floor(b * scale + 0.5), 6, 72)
end
local function GetESPFont()
	local name = ConfigState.ESP_GlobalFont or "Code"
	local ok, font = pcall(function() return Enum.Font[name] end)
	if ok and font then return font end
	return Enum.Font.Code
end

local function CollectPlayerItems(player, char, mode, maxItems)
	maxItems = math.clamp(tonumber(maxItems) or 32, 1, 64)
	local names, seen = {}, {}
	local heldName = nil
	local function add(n, front)
		if not n or n == "" or seen[n] then return end
		seen[n] = true
		if front then
			table.insert(names, 1, n)
		else
			table.insert(names, n)
		end
	end
	if char then
		local held = char:FindFirstChildOfClass("Tool")
		if held then
			heldName = held.Name
			add(held.Name, true)
		end
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("Tool") then add(ch.Name, false) end
		end
	end
	if mode == "Inventory All" and player then
		local bp = player:FindFirstChild("Backpack")
		if bp then
			for _, t in ipairs(bp:GetChildren()) do
				if t:IsA("Tool") then add(t.Name, false) end
			end
		end
		for _, folderName in ipairs({"Inventory", "Items", "Gear", "BackpackFolder", "PlayerItems"}) do
			local folder = player:FindFirstChild(folderName)
			if folder then
				for _, t in ipairs(folder:GetDescendants()) do
					if t:IsA("Tool") then
						add(t.Name, false)
					elseif t:IsA("StringValue") and t.Value ~= "" then
						add(t.Value, false)
					end
				end
			end
		end
		pcall(function()
			for _, d in ipairs(player:GetDescendants()) do
				if #names >= maxItems * 2 then break end
				if d:IsA("Tool") then add(d.Name, false) end
			end
		end)
	end
	-- force held first if present
	if heldName then
		for i = #names, 1, -1 do
			if names[i] == heldName then table.remove(names, i) end
		end
		table.insert(names, 1, heldName)
	end
	if #names == 0 then return "None", nil end
	local shown = names
	local extra = 0
	if #names > maxItems then
		shown = {}
		for i = 1, maxItems do shown[i] = names[i] end
		extra = #names - maxItems
	end
	return shown, heldName, extra
end

local function FormatToolItemsText(items, heldName, extra, useRich)
	if type(items) == "string" then return items end
	if type(items) ~= "table" or #items == 0 then return "None" end
	local function esc(s)
		s = tostring(s or "")
		s = s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
		return s
	end
	-- lime fill + blue outline for held; plain for rest
	local function fmtOne(name, isHeld)
		name = esc(name)
		if useRich and isHeld then
			return string.format('<font color="rgb(161,207,47)"><stroke color="rgb(77,184,255)" thickness="0.6" transparency="0.15">%s</stroke></font>', name)
		elseif useRich then
			return name
		end
		return name
	end
	local lines, row = {}, {}
	for i, name in ipairs(items) do
		row[#row + 1] = fmtOne(name, heldName ~= nil and name == heldName and i == 1)
		if #row >= 3 then
			lines[#lines + 1] = table.concat(row, " ")
			row = {}
		end
	end
	if #row > 0 then
		lines[#lines + 1] = table.concat(row, " ")
	end
	if extra and extra > 0 then
		local last = lines[#lines] or ""
		lines[#lines] = last .. " +" .. tostring(extra)
	end
	-- RichText needs explicit line breaks
	local sep = "<br/>"
	return table.concat(lines, sep)
end

-- Sound ESP: CS2 / Neverlose style — expanding ground rings, outline only, on real movement
local soundRingLines = {}
local soundPulses = {} -- { pos, t }
local soundSample = {} -- [userId] = { pos, t, lastPulse }
local RING_SEGS = 28
local MAX_SOUND_PULSES = 16
local MAX_SOUND_LINES = MAX_SOUND_PULSES * RING_SEGS
local function GetSoundLine(i)
	local f = soundRingLines[i]
	if f and f.Parent then return f end
	f = Create("Frame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
		ZIndex = 48, Parent = espGui, AnchorPoint = Vector2.new(0.5, 0.5)
	})
	soundRingLines[i] = f
	return f
end
local function HideAllSoundLines()
	for _, f in pairs(soundRingLines) do
		if f then f.Visible = false end
	end
end
-- Draw line segment without depending on UpdateLine (defined later in file)
local function SoundDrawSeg(frame, p1, p2, color, thickness, transp)
	if not frame then return end
	local dx = p2.X - p1.X
	local dy = p2.Y - p1.Y
	local length = math.sqrt(dx * dx + dy * dy)
	if length < 0.75 then
		frame.Visible = false
		return
	end
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset((p1.X + p2.X) * 0.5, (p1.Y + p2.Y) * 0.5)
	frame.Size = UDim2.fromOffset(length, math.max(1, thickness))
	frame.Rotation = math.deg(math.atan2(dy, dx))
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = math.clamp(transp, 0, 0.98)
	frame.Visible = true
end
local function DrawGroundRing(centerPos, radius, color, thickness, transp, lineBase)
	local cam = workspace.CurrentCamera
	if not cam or typeof(centerPos) ~= "Vector3" or radius < 0.05 then return 0 end
	local pts = {}
	for i = 0, RING_SEGS do
		local a = (i / RING_SEGS) * math.pi * 2
		local wp = centerPos + Vector3.new(math.cos(a) * radius, 0.02, math.sin(a) * radius)
		local ok, sp = pcall(function()
			return cam:WorldToViewportPoint(wp)
		end)
		if ok and sp and sp.Z > 0.05 then
			pts[i + 1] = Vector2.new(sp.X, sp.Y)
		else
			pts[i + 1] = false
		end
	end
	local used = 0
	for i = 1, RING_SEGS do
		local p1 = pts[i]
		local p2 = pts[i + 1]
		if p1 and p2 then
			local d = (p2 - p1).Magnitude
			if d >= 0.75 and d < 1200 then
				used = used + 1
				local idx = lineBase + used
				if idx > MAX_SOUND_LINES then break end
				SoundDrawSeg(GetSoundLine(idx), p1, p2, color, thickness, transp)
			end
		end
	end
	return used
end
local function UpdateSoundESP()
	local playerOn = ConfigState.ESP_Sound == true
	local guardOn = ConfigState.GESP_Sound == true
	if not playerOn and not guardOn then
		HideAllSoundLines()
		table.clear(soundPulses)
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then HideAllSoundLines(); return end
	if not espGui or not espGui.Parent then return end
	local now = os.clock()
	local localChar = LocalPlayer.Character
	local localRoot = localChar and (localChar:FindFirstChild("HumanoidRootPart") or localChar:FindFirstChild("Torso"))
	-- shared pulse emitter for a character/model
	local function tryPulse(char, key, maxD, pulseDelay, sizeMulIgnored)
		if not char then return end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
		if not hum or not root or hum.Health <= 0 then return end
		local dist = localRoot and (root.Position - localRoot.Position).Magnitude
			or (cam.CFrame.Position - root.Position).Magnitude
		if dist > maxD then return end
		local sample = soundSample[key]
		local dt = sample and math.max(1 / 120, now - (sample.t or now)) or 0.05
		-- horizontal-only displacement (ignore jump/fall Y so pure jumps don't pulse)
		local deltaSpd = 0
		if sample and sample.pos then
			local d = root.Position - sample.pos
			deltaSpd = Vector3.new(d.X, 0, d.Z).Magnitude / dt
		end
		local vel = root.AssemblyLinearVelocity
		if typeof(vel) ~= "Vector3" then
			local okv, v2 = pcall(function() return root.Velocity end)
			if okv then vel = v2 end
		end
		local horiz = 0
		if typeof(vel) == "Vector3" then
			horiz = Vector3.new(vel.X, 0, vel.Z).Magnitude
		end
		local moveDir = 0
		pcall(function() moveDir = hum.MoveDirection.Magnitude end)
		local state = hum:GetState()
		local inAir = state == Enum.HumanoidStateType.Jumping
			or state == Enum.HumanoidStateType.Freefall
			or state == Enum.HumanoidStateType.Flying
		-- footsteps only: ground horizontal motion, not jump/land vertical
		local moving = (not inAir) and (horiz > 2.2 or deltaSpd > 2.8 or (moveDir > 0.15 and horiz > 1.2))
		local lastPulse = sample and sample.lastPulse or -100
		soundSample[key] = { pos = root.Position, t = now, lastPulse = lastPulse }
		if moving and (now - lastPulse) >= pulseDelay then
			soundSample[key].lastPulse = now
			local hip = tonumber(hum.HipHeight) or 2
			local footY = (root.Size.Y * 0.5) + math.clamp(hip, 0, 4)
			local footPos = Vector3.new(root.Position.X, root.Position.Y - footY, root.Position.Z)
			local rayOk, hit = pcall(function()
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { char }
				return workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params)
			end)
			if rayOk and hit then
				footPos = hit.Position + Vector3.new(0, 0.05, 0)
			end
			table.insert(soundPulses, {
				pos = footPos,
				t = now,
				col = nil, -- filled by caller via upvalue later
				maxD = maxD,
				fade = nil,
				sizeMul = nil,
				baseTransp = nil,
			})
			-- stash style on last pulse
			return soundPulses[#soundPulses]
		end
		return nil
	end
	-- Players
	if playerOn then
		local maxD = ConfigState.ESP_SoundMaxDist or 150
		local col = ConfigState.ESP_SoundColor or Color3.fromRGB(161, 207, 47)
		local baseTransp = ConfigState.ESP_SoundTransp or 0
		local sizeMul = math.clamp((ConfigState.ESP_SoundSize or 18) / 18, 0.35, 3.5)
		local pulseDelay = math.clamp(tonumber(ConfigState.ESP_SoundPulseDelay) or 0.4, 0.05, 2)
		local animSpeed = math.clamp(tonumber(ConfigState.ESP_SoundAnimSpeed) or 38, 25, 300)
		local fadeOn = ConfigState.ESP_SoundFade ~= false
		for _, plr in ipairs(Players:GetPlayers()) do
			if not (ConfigState.ESP_SoundIgnoreSelf and plr == LocalPlayer) then
				-- playable guards handled by GESP_Sound to avoid double rings
				if guardOn and plr:GetAttribute("IsGuard") == true then
					-- skip
				else
				local char = plr.Character
				if char then
					local pulse = tryPulse(char, "p:" .. tostring(plr.UserId), maxD, pulseDelay)
					if pulse then
						pulse.col = col
						pulse.maxD = maxD
						pulse.fade = fadeOn
						pulse.sizeMul = sizeMul
						pulse.baseTransp = baseTransp
						pulse.animSpeed = animSpeed
					end
				end
				end
			end
		end
	end
	-- Guards (NPC + playable IsGuard) — independent toggle, always scans when on
	if guardOn then
		local maxD = ConfigState.GESP_SoundMaxDist or 150
		local col = ConfigState.GESP_SoundColor or Color3.fromRGB(255, 55, 55)
		local baseTransp = ConfigState.GESP_SoundTransp or 0
		local sizeMul = math.clamp((ConfigState.GESP_SoundSize or 18) / 18, 0.35, 3.5)
		local pulseDelay = math.clamp(tonumber(ConfigState.GESP_SoundPulseDelay) or 0.4, 0.05, 2)
		local animSpeed = math.clamp(tonumber(ConfigState.GESP_SoundAnimSpeed) or 38, 25, 300)
		local fadeOn = ConfigState.GESP_SoundFade ~= false
		local function isGuardModel(model)
			if not model or not model:IsA("Model") then return false end
			if model == LocalPlayer.Character then return false end
			local hrp = model:FindFirstChild("HumanoidRootPart")
			if not hrp then return false end
			local plr = Players:GetPlayerFromCharacter(model)
			if plr then
				return plr:GetAttribute("IsGuard") == true
			end
			local n = tostring(model.Name)
			if n:match("Guard") or n:match("guard") then return true end
			if model:FindFirstChild("TypeOfGuard") then return true end
			if model:FindFirstChild("GuardCanKill") then return true end
			if hrp:FindFirstChild("GuardCanKillLockOut") or hrp:FindFirstChild("GuardCanKillLockOn") then return true end
			return false
		end
		local seen = {}
		local function consider(model)
			if not model or seen[model] then return end
			if not isGuardModel(model) then return end
			local hum = model:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 then return end
			seen[model] = true
			local key = "g:" .. tostring(model)
			local pulse = tryPulse(model, key, maxD, pulseDelay)
			if pulse then
				pulse.col = col
				pulse.maxD = maxD
				pulse.fade = fadeOn
				pulse.sizeMul = sizeMul
				pulse.baseTransp = baseTransp
				pulse.animSpeed = animSpeed
			end
		end
		local live = workspace:FindFirstChild("Live")
		if live then
			for _, ch in ipairs(live:GetChildren()) do consider(ch) end
		end
		local chars = workspace:FindFirstChild("Characters")
		if chars then
			for _, ch in ipairs(chars:GetChildren()) do consider(ch) end
		end
		-- also workspace direct children (some games parent NPCs there)
		for _, ch in ipairs(workspace:GetChildren()) do
			if ch:IsA("Model") then consider(ch) end
		end
		-- playable guards
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and plr.Character and plr:GetAttribute("IsGuard") == true then
				consider(plr.Character)
			end
		end
	end
	while #soundPulses > MAX_SOUND_PULSES do
		table.remove(soundPulses, 1)
	end
	local lineCursor = 0
	local alive = {}
	for _, pulse in ipairs(soundPulses) do
		local spd = math.clamp(tonumber(pulse.animSpeed) or 38, 25, 300)
		-- 100% => 0.7s ring life; higher % = faster expand/fade
		local life = 0.7 * (100 / spd)
		local age = now - pulse.t
		if age >= 0 and age < life then
			table.insert(alive, pulse)
			local k = age / life
			local sizeMul = pulse.sizeMul or 1
			local radius = (0.7 + k * 4.2) * sizeMul
			local thick = math.max(1.2, 2.6 * (1 - k * 0.5))
			local baseTransp = pulse.baseTransp or 0.25
			local transp = math.clamp(baseTransp * 0.5 + k * 0.7, 0, 0.95)
			local maxD = pulse.maxD or 150
			local col = pulse.col or Color3.fromRGB(161, 207, 47)
			if pulse.fade then
				local d = localRoot and (pulse.pos - localRoot.Position).Magnitude
					or (cam.CFrame.Position - pulse.pos).Magnitude
				local fade = 0.4 + (1 - math.clamp(d / maxD, 0, 1)) * 0.6
				transp = math.clamp(transp + (1 - fade) * 0.3, 0, 0.97)
			end
			local n = DrawGroundRing(pulse.pos, radius, col, thick, transp, lineCursor)
			lineCursor = lineCursor + n
		end
	end
	soundPulses = alive
	for i = lineCursor + 1, math.max(#soundRingLines, lineCursor) do
		local f = soundRingLines[i]
		if f then f.Visible = false end
	end
end
local function UpdatePreviewOverlays()
	if not prevModel or not prevModel.Parent or not vpcam then
		HidePreviewBox()
		return
	end
	UpdatePreviewChams()
	local abs = vpf.AbsoluteSize
	if abs.X < 4 or abs.Y < 4 then return end
	local bounds = PrevModelBounds(abs)
	if not bounds then return end
	local bx, by, bw, bh = bounds.x, bounds.y, bounds.w, bounds.h
	local bcx, bcy = bounds.cx, bounds.cy
	local head = prevModel:FindFirstChild("Head")
	local root = prevModel:FindFirstChild("HumanoidRootPart") or prevModel:FindFirstChild("UpperTorso") or prevModel:FindFirstChild("Torso")
	local previewHumanoid = prevModel:FindFirstChildOfClass("Humanoid")
	local previewHP = previewHumanoid and math.max(0, math.floor(previewHumanoid.Health + 0.5)) or 100
	local previewMaxHP = previewHumanoid and math.max(1, math.floor(previewHumanoid.MaxHealth + 0.5)) or 100
	local previewHPPct = math.clamp(previewHP / previewMaxHP, 0, 1)
	local font = (GetESPFont and GetESPFont()) or Enum.Font.Code
	if PrevFlag("ESP_Nick", "GESP_Nick") then
		local nc
		if PrevFlag("ESP_NickRainbow", "GESP_NickRainbow") then
			nc = GetRainbowCol(ConfigState.ESP_NickRainbowSpeed or 50)
		else
			nc = PrevCol("ESP_NickColor", "GESP_NickColor", Color3.fromRGB(240,240,240))
		end
		local nm = PrevIsGuardMode() and "INKSENSEDD" or "inksense"
		local ts = PrevCol("ESP_NickSize", "GESP_NickSize", 14) or 14
		local rowY = by - ts - math.max(6, math.floor(ts * 0.45) + 4)
		if ConfigState.ESP_NickShowHP then
			local hpCol = Color3.fromRGB(50, 210, 75)
			if type(GetNickHPColor) == "function" then
				local c1 = GetNickHPColor(previewHP, previewMaxHP)
				if typeof(c1) == "Color3" then hpCol = c1 end
			elseif type(GetHealthColor) == "function" then
				hpCol = GetHealthColor(previewHPPct) or hpCol
			end
			local useChip = ConfigState.ESP_NickHPChip == true
			local hpStr = string.format("%d", previewHP)
			local widthSample = useChip and "999" or "[999]"
			local chipW = math.clamp(math.ceil(ts * (#widthSample * 0.56) + 4), 12, 36)
			local chipH = math.max(10, math.floor(ts * 0.9))
			local nameW = math.clamp(math.floor(#tostring(nm) * ts * 0.62) + 10, 36, 160)
			local gap = 3
			local totalW = chipW + gap + nameW
			local left = math.floor(bcx - totalW * 0.5)
			local rowH = math.max(12, ts + 2)
			chipH = useChip and math.max(10, ts) or rowH
			if prevHPChip then
				if useChip then
					if prevHPChipShadow then
						prevHPChipShadow.Position = UDim2.fromOffset(left + 1, rowY + 1)
						prevHPChipShadow.Size = UDim2.fromOffset(chipW, chipH)
						prevHPChipShadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
						prevHPChipShadow.BackgroundTransparency = 0.55
						prevHPChipShadow.Visible = true
					end
					prevHPChip.Position = UDim2.fromOffset(left, rowY)
					prevHPChip.Size = UDim2.fromOffset(chipW, chipH)
					prevHPChip.BackgroundColor3 = hpCol:Lerp(Color3.fromRGB(0, 0, 0), 0.55)
					prevHPChip.BackgroundTransparency = math.clamp(ConfigState.ESP_NickHPChipTransp or 0, 0, 0.85)
					prevHPChip.Visible = true
					if prevHPChipStroke then
						prevHPChipStroke.Enabled = ConfigState.ESP_NickHPChipOutline ~= false
						prevHPChipStroke.Color = Color3.fromRGB(0, 0, 0)
						prevHPChipStroke.Thickness = math.clamp(ConfigState.ESP_NickHPChipOutlineThick or 1, 1, 2)
						prevHPChipStroke.Transparency = 0
					end
					if prevHPChipHi then
						prevHPChipHi.Position = UDim2.fromOffset(left + 1, rowY + 1)
						prevHPChipHi.Size = UDim2.fromOffset(math.max(2, chipW - 2), 1)
						prevHPChipHi.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
						prevHPChipHi.BackgroundTransparency = 0.72
						prevHPChipHi.Visible = true
					end
				else
					prevHPChip.Visible = false
					if prevHPChipShadow then prevHPChipShadow.Visible = false end
					if prevHPChipHi then prevHPChipHi.Visible = false end
				end
			end
			if prevNickHP then
				prevNickHP.RichText = false
				prevNickHP.Text = hpStr
				prevNickHP.TextColor3 = hpCol
				prevNickHP.TextSize = ts
				prevNickHP.Font = font
				prevNickHP.Position = UDim2.fromOffset(left, rowY)
				prevNickHP.Size = UDim2.fromOffset(chipW, rowH)
				prevNickHP.TextXAlignment = Enum.TextXAlignment.Center
				prevNickHP.TextYAlignment = Enum.TextYAlignment.Center
				prevNickHP.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
				prevNickHP.TextStrokeTransparency = 0.35
				prevNickHP.Visible = true
			end
			prevNickL.Text = nm
			prevNickL.Position = UDim2.fromOffset(left + chipW + gap, rowY)
			prevNickL.Size = UDim2.fromOffset(nameW, rowH)
			prevNickL.TextXAlignment = Enum.TextXAlignment.Left
			prevNickL.TextYAlignment = Enum.TextYAlignment.Center
		else
			if prevHPChip then prevHPChip.Visible = false end
			if prevHPChipShadow then prevHPChipShadow.Visible = false end
			if prevHPChipHi then prevHPChipHi.Visible = false end
			if prevNickHP then prevNickHP.Visible = false end
			prevNickL.Text = nm
			local nameW = math.clamp(math.floor(#tostring(nm) * ts * 0.62) + 12, 42, 200)
			prevNickL.Position = UDim2.fromOffset(math.floor(bcx - nameW * 0.5), rowY)
			prevNickL.Size = UDim2.fromOffset(nameW, 22)
			prevNickL.TextXAlignment = Enum.TextXAlignment.Center
		end
		prevNickL.TextSize = GetESPTextSize(ts)
		prevNickL.Font = font
		prevNickL.TextColor3 = nc
		prevNickL.TextStrokeColor3 = Color3.fromRGB(0,0,0)
		prevNickL.TextStrokeTransparency = ConfigState.ESP_NickOutline and 0 or 1
		prevNickL.Visible = true
	else
		prevNickL.Visible = false
		if prevHPChip then prevHPChip.Visible = false end
	if prevHPChipShadow then prevHPChipShadow.Visible = false end
	if prevHPChipHi then prevHPChipHi.Visible = false end
		if prevNickHP then prevNickHP.Visible = false end
	end
	if PrevFlag("ESP_Dist", "GESP_Dist") then
		local dc = ConfigState.ESP_DistRainbow and GetRainbowCol(ConfigState.ESP_DistRainbowSpeed) or (ConfigState.ESP_DistColor or Color3.fromRGB(200,200,200))
		prevDistL.Text = "12 st"
		prevDistL.TextSize = ConfigState.ESP_DistSize or 12
		prevDistL.Font = font
		prevDistL.TextColor3 = dc
		prevDistL.TextStrokeTransparency = 0
		prevDistL.TextXAlignment = Enum.TextXAlignment.Center
		prevDistL.Size = UDim2.fromOffset(100, 18)
		prevDistL.Position = UDim2.fromOffset(bcx - 50, by + bh + 4)
		prevDistL.Visible = true
	else prevDistL.Visible = false end
	if PrevFlag("ESP_HBar", "GESP_HBar") then
		local thick = math.max(2, ConfigState.ESP_HBarThick or 4)
		local gap = 4
		local pos = ConfigState.ESP_HBarPos or "Vertical Left"
		local orient = (pos == "Horizontal Top" or pos == "Horizontal Bottom" or pos == "Top" or pos == "Bottom") and "Horizontal" or "Vertical"
		local offX = ConfigState.ESP_HBarOffsetX or 0
		local offY = ConfigState.ESP_HBarOffsetY or 0
		local hpPct = previewHPPct
		local barX, barY, barW, barH
		if orient == "Horizontal" then
			barW = bw
			barH = thick
			barX = bx + offX
			if pos == "Horizontal Bottom" or pos == "Bottom" then
				barY = by + bh + gap + offY
			else
				barY = by - thick - gap + offY
			end
		else
			barW = thick
			barH = bh
			if pos == "Vertical Right" or pos == "Right" then
				barX = bx + bw + gap + offX
			else
				barX = bx - thick - gap + offX
			end
			barY = by + offY
		end
		prevHBarBg.Position = UDim2.fromOffset(barX, barY)
		prevHBarBg.Size = UDim2.fromOffset(barW, barH)
		prevHBarBg.BackgroundColor3 = ConfigState.ESP_HBarBgColor or Color3.fromRGB(12,12,12)
		prevHBarBg.BackgroundTransparency = ConfigState.ESP_HBarBgTransp or 0.35
		prevHBarBg.Visible = true
		if prevHBarBgStroke then
			prevHBarBgStroke.Enabled = ConfigState.ESP_HBarOutline == true
			prevHBarBgStroke.Color = ConfigState.ESP_HBarOutlineColor or Color3.fromRGB(0,0,0)
			prevHBarBgStroke.Thickness = math.max(1, ConfigState.ESP_HBarOutlineThick or 1)
		end
		if orient == "Horizontal" then
			local fillW = barW * hpPct
			prevHBarFill.Position = UDim2.fromOffset(barX, barY)
			prevHBarFill.Size = UDim2.fromOffset(fillW, barH)
		else
			local fillH = barH * hpPct
			prevHBarFill.Position = UDim2.fromOffset(barX, barY + barH - fillH)
			prevHBarFill.Size = UDim2.fromOffset(barW, fillH)
		end
		prevHBarFill.BackgroundTransparency = 0
		prevHBarFill.Visible = true
		if PrevFlag("ESP_HBarNumber", "GESP_HBarNumber") then
			prevHBarNumber.Text = tostring(previewHP)
			prevHBarNumber.Font = font
			prevHBarNumber.TextSize = PrevCol("ESP_HBarNumberSize", "GESP_HBarNumberSize", 11) or 11
			prevHBarNumber.TextColor3 = PrevCol("ESP_HBarNumberColor", "GESP_HBarNumberColor", Color3.fromRGB(240,240,240))
			prevHBarNumber.TextStrokeColor3 = PrevCol("ESP_HBarNumberOutlineColor", "GESP_HBarNumberOutlineColor", Color3.fromRGB(0,0,0))
			prevHBarNumber.TextStrokeTransparency = PrevFlag("ESP_HBarNumberOutline", "GESP_HBarNumberOutline") and 0 or 1
			local nsz = PrevCol("ESP_HBarNumberSize", "GESP_HBarNumberSize", 11) or 11
			local tw, th = 48, math.max(14, nsz + 2)
			local nx, ny
			local side = PrevCol("ESP_HBarNumberPos", "GESP_HBarNumberPos", "Top") or "Top"
			nx = barX + barW * 0.5 - tw * 0.5
			if orient == "Vertical" then
				if side == "Bottom" then
					ny = barY + barH + 1
				else
					local fillH = barH * hpPct
					ny = barY + barH - fillH - th - 1
				end
			else
				if side == "Bottom" then ny = barY + barH + 1 else ny = barY - th - 1 end
			end
			prevHBarNumber.Position = UDim2.fromOffset(math.floor(nx + 0.5), math.floor(ny + 0.5))
			prevHBarNumber.Size = UDim2.fromOffset(tw, th)
			prevHBarNumber.TextXAlignment = Enum.TextXAlignment.Center
			prevHBarNumber.TextYAlignment = Enum.TextYAlignment.Center
			prevHBarNumber.Visible = true
		else
			prevHBarNumber.Visible = false
		end
		local hbarMode = PrevCol("ESP_HBarMode", "GESP_HBarMode", "Gradient")
		if (hbarMode == "Gradient" or hbarMode == "PermanentGradient") and prevHBarFillGrad then
			prevHBarFill.BackgroundColor3 = Color3.new(1,1,1)
			prevHBarFillGrad.Enabled = true
			prevHBarFillGrad.Rotation = (orient == "Horizontal") and 0 or 90  
			local g1 = PrevCol("ESP_HBarGrad1", "GESP_HBarGrad1", Color3.fromRGB(80,200,255))
			local g2 = PrevCol("ESP_HBarGrad2", "GESP_HBarGrad2", Color3.fromRGB(255,255,255))
			local g3 = PrevCol("ESP_HBarGrad3", "GESP_HBarGrad3", Color3.fromRGB(255,55,55))
			prevHBarFillGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, g1),
				ColorSequenceKeypoint.new(0.5, g2),
				ColorSequenceKeypoint.new(1, g3),
			})
		else
			if prevHBarFillGrad then prevHBarFillGrad.Enabled = false end
			if PrevFlag("ESP_HBarRainbow", "GESP_HBarRainbow") then
				prevHBarFill.BackgroundColor3 = GetRainbowCol(ConfigState.ESP_HBarRainbowSpeed or 50)
			elseif PrevIsGuardMode() then
				prevHBarFill.BackgroundColor3 = PrevCol("ESP_HBarColHigh", "GESP_HBarColHigh", Color3.fromRGB(80, 200, 255))
			else
				prevHBarFill.BackgroundColor3 = (GetHealthColor and GetHealthColor(hpPct)) or Color3.fromRGB(160,210,50)
			end
		end
	else
		prevHBarBg.Visible = false
		prevHBarFill.Visible = false
		prevHBarNumber.Visible = false
	end
	if PrevFlag("ESP_HeadDot", "GESP_HeadDot") and head then
		local sp, on = PrevProject(head.Position + Vector3.new(0, head.Size.Y * 0.65, 0), abs)
		if on then
			local sz = ConfigState.ESP_HeadDotSize or 6
			prevHeadDot.Size = UDim2.fromOffset(sz, sz)
			prevHeadDot.Position = UDim2.fromOffset(sp.X - sz/2, sp.Y - sz/2)
			prevHeadDot.BackgroundColor3 = ConfigState.ESP_HeadDotColor or Color3.new(1,1,1)
			prevHeadDot.Visible = true
		else prevHeadDot.Visible = false end
	else prevHeadDot.Visible = false end
	if ConfigState.ESP_State then
		prevStateL.Text = "Idle"
		prevStateL.TextSize = ConfigState.ESP_StateSize or 10
		prevStateL.Font = font
		prevStateL.TextColor3 = ConfigState.ESP_StateColor or Color3.fromRGB(200,200,200)
		prevStateL.TextStrokeTransparency = 0
		prevStateL.TextXAlignment = Enum.TextXAlignment.Center
		prevStateL.Size = UDim2.fromOffset(120, 16)
		prevStateL.Position = UDim2.fromOffset(bcx - 60, by - 42)
		prevStateL.Visible = true
	else prevStateL.Visible = false end
	if ConfigState.ESP_Rig then
		prevRigL.Text = prevModel:FindFirstChild("UpperTorso") and "R15" or "R6"
		prevRigL.TextSize = ConfigState.ESP_RigSize or 10
		prevRigL.Font = font
		prevRigL.TextColor3 = ConfigState.ESP_RigColor or Color3.fromRGB(200,200,200)
		prevRigL.TextStrokeTransparency = 0
		prevRigL.TextXAlignment = Enum.TextXAlignment.Center
		prevRigL.Size = UDim2.fromOffset(80, 16)
		prevRigL.Position = UDim2.fromOffset(bcx - 40, by - 56)
		prevRigL.Visible = true
	else prevRigL.Visible = false end
	if PrevFlag("ESP_Tracer", "GESP_Tracer") and root then
		local sp, on = PrevProject(root.Position, abs)
		local origin
		if ConfigState.ESP_TracerOrigin == "Top" then origin = Vector2.new(abs.X * 0.5, 2)
		elseif ConfigState.ESP_TracerOrigin == "Center" then origin = Vector2.new(abs.X * 0.5, abs.Y * 0.5)
		else origin = Vector2.new(abs.X * 0.5, abs.Y - 2) end
		local tc = ConfigState.ESP_TracerRainbow and GetRainbowCol(ConfigState.ESP_TracerRainbowSpeed) or (ConfigState.ESP_TracerColor or Theme.Accent)
		PrevDrawLine(prevTracer, origin, on and sp or Vector2.new(bcx, bcy), tc, ConfigState.ESP_TracerThick or 1)
	else prevTracer.Visible = false end
	if PrevFlag("ESP_Box3D", "GESP_Box3D") and root then
		local minP = root.Position + Vector3.new(-1.2, -2.5, -1.2)
		local maxP = root.Position + Vector3.new(1.2, (head and (head.Position.Y - root.Position.Y + 0.8) or 2.8), 1.2)
		local corners = {
			Vector3.new(minP.X,minP.Y,minP.Z), Vector3.new(maxP.X,minP.Y,minP.Z), Vector3.new(maxP.X,minP.Y,maxP.Z), Vector3.new(minP.X,minP.Y,maxP.Z),
			Vector3.new(minP.X,maxP.Y,minP.Z), Vector3.new(maxP.X,maxP.Y,minP.Z), Vector3.new(maxP.X,maxP.Y,maxP.Z), Vector3.new(minP.X,maxP.Y,maxP.Z),
		}
		local sc, allOn = {}, true
		for i, c in ipairs(corners) do
			local s, on = PrevProject(c, abs)
			sc[i] = s
			if not on then allOn = false end
		end
		local col3 = ConfigState.ESP_Box3DRainbow and GetRainbowCol(ConfigState.ESP_Box3DRainbowSpeed) or (ConfigState.ESP_Box3DColor or Theme.Accent)
		local t3 = ConfigState.ESP_Box3DThick or 1
		local edges = {{1,2},{2,3},{3,4},{4,1},{5,6},{6,7},{7,8},{8,5},{1,5},{2,6},{3,7},{4,8}}
		local onFlags = {}
		for i = 1, 8 do
			local _, on = PrevProject(
				(function()
					local hx,hy,hz = (maxP.X-minP.X)*0.5, (maxP.Y-minP.Y)*0.5, (maxP.Z-minP.Z)*0.5
					return corners[i]
				end)(), abs)
			onFlags[i] = sc[i] ~= nil
		end
		for i, e in ipairs(edges) do
			local a, b = e[1], e[2]
			if sc[a] and sc[b] then
				PrevDrawLine(prev3dLines[i], sc[a], sc[b], col3, t3)
			else
				prev3dLines[i].Visible = false
			end
		end
	else
		for i = 1, 12 do prev3dLines[i].Visible = false end
	end
	if ConfigState.ESP_Tool then
		local tc = ConfigState.ESP_ToolRainbow and GetRainbowCol(ConfigState.ESP_ToolRainbowSpeed or 50) or (ConfigState.ESP_ToolColor or Color3.fromRGB(200,200,200))
		local tsize = ConfigState.ESP_ToolSize or 11
		local ty
		if ConfigState.ESP_ToolPos == "Top" then
			ty = by - tsize - 22
		else
			ty = by + bh + 4 + (ConfigState.ESP_Dist and 16 or 0)
		end
		prevDistL.Text = "None"
		if not ConfigState.ESP_State then
			prevStateL.Text = "None"
			prevStateL.TextSize = tsize
			prevStateL.Font = font
			prevStateL.TextColor3 = tc
			prevStateL.TextStrokeTransparency = 0
			prevStateL.TextXAlignment = Enum.TextXAlignment.Center
			prevStateL.Size = UDim2.fromOffset(120, 16)
			prevStateL.Position = UDim2.fromOffset(bcx - 60, ty)
			prevStateL.Visible = true
		end
	end
	if PrevFlag("ESP_Skel", "GESP_Skel") then
		local isR15 = prevModel:FindFirstChild("UpperTorso") ~= nil
		local bones
		if isR15 then
			bones = {
				{"Head","UpperTorso"},
				{"UpperTorso","LowerTorso"},
				{"UpperTorso","LeftUpperArm"}, {"LeftUpperArm","LeftLowerArm"}, {"LeftLowerArm","LeftHand"},
				{"UpperTorso","RightUpperArm"}, {"RightUpperArm","RightLowerArm"}, {"RightLowerArm","RightHand"},
				{"LowerTorso","LeftUpperLeg"}, {"LeftUpperLeg","LeftLowerLeg"}, {"LeftLowerLeg","LeftFoot"},
				{"LowerTorso","RightUpperLeg"}, {"RightUpperLeg","RightLowerLeg"}, {"RightLowerLeg","RightFoot"},
			}
		else
			bones = {
				{"Head","Torso"},
				{"Torso","Left Arm"}, {"Torso","Right Arm"},
				{"Torso","Left Leg"}, {"Torso","Right Leg"},
			}
		end
		local skelColor = PrevCol("ESP_SkelColor", "GESP_SkelColor", Color3.new(1,1,1))
		if PrevFlag("ESP_SkelRainbow", "GESP_SkelRainbow") then
			skelColor = GetRainbowCol(PrevCol("ESP_SkelRainbowSpeed", "GESP_SkelRainbowSpeed", 50) or 50)
		end
		local thick = math.max(1, tonumber(PrevCol("ESP_SkelThick", "GESP_SkelThick", 1)) or 1)
		local lineIdx = 0
		for _, pair in ipairs(bones) do
			local a = prevModel:FindFirstChild(pair[1], true)
			local b = prevModel:FindFirstChild(pair[2], true)
			if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
				local pa, oa = PrevProject(a.Position, abs)
				local pb, ob = PrevProject(b.Position, abs)
				if oa and ob then
					lineIdx = lineIdx + 1
					local fr = prevSkel2d[lineIdx]
					if fr then PrevDrawLine(fr, pa, pb, skelColor, thick) end
				end
			end
		end
		for i = lineIdx + 1, 24 do
			if prevSkel2d[i] then prevSkel2d[i].Visible = false end
		end
		local headCircleEnabled = PrevFlag("ESP_SkelHead", "GESP_SkelHead") == true
		if headCircleEnabled and head then
			local hp, on = PrevProject(head.Position, abs)
			if on then
				local configuredSize = math.clamp(tonumber(PrevCol("ESP_SkelHeadSize", "GESP_SkelHeadSize", 15)) or 15, 4, 48)
				local userMul = configuredSize / 15
				local hTop, onTop = PrevProject((head.CFrame * CFrame.new(0, head.Size.Y * 0.5, 0)).Position, abs)
				local hBot, onBot = PrevProject((head.CFrame * CFrame.new(0, -head.Size.Y * 0.5, 0)).Position, abs)
				local headScr = (onTop and onBot) and math.abs(hTop.Y - hBot.Y) or 12
				local diameter = math.clamp(headScr * 0.9 * userMul, 3, 28)
				prevSkelHead.Position = UDim2.fromOffset(hp.X - diameter * 0.5, hp.Y - diameter * 0.5)
				prevSkelHead.Size = UDim2.fromOffset(diameter, diameter)
				prevSkelHead.BackgroundTransparency = 1
				prevSkelHeadStroke.Color = skelColor
				prevSkelHeadStroke.Thickness = math.clamp(math.floor(diameter * 0.12 + 0.5), 1, 2)
				prevSkelHeadStroke.Transparency = 0
				prevSkelHead.Visible = true
			else
				prevSkelHead.Visible = false
			end
		else
			prevSkelHead.Visible = false
		end
		for _, sp in ipairs(prevSkelParts) do
			if sp and sp.Parent then sp.Transparency = 1 end
		end
	else
		for i = 1, 24 do if prevSkel2d[i] then prevSkel2d[i].Visible = false end end
		prevSkelHead.Visible = false
		for _, sp in ipairs(prevSkelParts) do
			if sp and sp.Parent then sp.Transparency = 1 end
		end
	end
end
local function GetNickHPColor(hp, maxHp)
	local maxValue = math.max(tonumber(maxHp) or 100, 1)
	local hpValue = math.clamp(tonumber(hp) or 0, 0, maxValue)
	local pct = hpValue / maxValue
	if hpValue > 0 and hpValue <= 8 then
		return Color3.fromRGB(0, 0, 0), Color3.fromRGB(220, 30, 30), true
	elseif pct <= 0.20 then
		return Color3.fromRGB(220, 40, 40), Color3.fromRGB(0, 0, 0), false
	elseif pct <= 0.40 then
		return Color3.fromRGB(230, 120, 30), Color3.fromRGB(0, 0, 0), false
	elseif pct <= 0.60 then
		return Color3.fromRGB(235, 210, 45), Color3.fromRGB(0, 0, 0), false
	elseif pct <= 0.80 then
		return Color3.fromRGB(200, 225, 50), Color3.fromRGB(0, 0, 0), false
	else
		return Color3.fromRGB(50, 210, 75), Color3.fromRGB(0, 0, 0), false
	end
end
local function GetScreenPos(pos)
	local cam = workspace.CurrentCamera
	if not cam or typeof(pos) ~= "Vector3" then
		return Vector2.new(0, 0), false
	end
	local ok, sp, on = pcall(function()
		return cam:WorldToViewportPoint(pos)
	end)
	if not ok or not sp then
		return Vector2.new(0, 0), false
	end
	return Vector2.new(sp.X, sp.Y), on and sp.Z > 0
end
local function ClipToViewport(origin, target, vp)
	local x0, y0 = origin.X, origin.Y
	local x1, y1 = target.X, target.Y
	if x1 >= 0 and x1 <= vp.X and y1 >= 0 and y1 <= vp.Y then
		return target
	end
	local dx, dy = x1 - x0, y1 - y0
	if math.abs(dx) < 1e-8 and math.abs(dy) < 1e-8 then
		return origin
	end
	local tEnter, tExit = 0, 1
	local function clipAxis(p, d, minB, maxB)
		if math.abs(d) < 1e-8 then
			if p < minB or p > maxB then tEnter = 1; tExit = 0 end
			return
		end
		local t1 = (minB - p) / d
		local t2 = (maxB - p) / d
		if t1 > t2 then t1, t2 = t2, t1 end
		if t1 > tEnter then tEnter = t1 end
		if t2 < tExit then tExit = t2 end
	end
	clipAxis(x0, dx, 0, vp.X)
	clipAxis(y0, dy, 0, vp.Y)
	if tEnter > tExit or tExit < 0 or tEnter > 1 then
		local sx, sy = dx, dy
		local mag = math.sqrt(sx * sx + sy * sy)
		if mag < 1e-6 then return origin end
		sx, sy = sx / mag, sy / mag
		local margin = 2
		local scaleX = (vp.X/2 - margin) / math.max(1e-4, math.abs(sx))
		local scaleY = (vp.Y/2 - margin) / math.max(1e-4, math.abs(sy))
		local scale = math.min(scaleX, scaleY)
		return Vector2.new(vp.X/2 + sx * scale, vp.Y/2 + sy * scale)
	end
	local t = math.clamp(tExit, 0, 1)
	return Vector2.new(x0 + dx * t, y0 + dy * t)
end
local function GetCharacterRoot(char)
	if not char then return nil end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then return root end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		local ok, rp = pcall(function() return hum.RootPart end)
		if ok and rp and rp:IsA("BasePart") then return rp end
	end
	for _, name in ipairs({"Torso", "UpperTorso", "LowerTorso", "Head"}) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then return p end
	end
	for _, d in ipairs(char:GetChildren()) do
		if d:IsA("BasePart") then return d end
	end
	return nil
end
local function GetCharBounds(char)
	local root = GetCharacterRoot(char)
	if not root then return nil end
	local cam = workspace.CurrentCamera
	if not cam then return nil end
	local rootV = cam:WorldToViewportPoint(root.Position)
	if not rootV or rootV.Z <= 0 then return nil end
	local rootSP = Vector2.new(rootV.X, rootV.Y)
	local vp = cam.ViewportSize
	local bodyNames = {
		"Head", "Torso", "UpperTorso", "LowerTorso",
		"HumanoidRootPart",
		"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
		"LeftFoot", "RightFoot", "Left Leg", "Right Leg",
		"LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
		"LeftHand", "RightHand", "Left Arm", "Right Arm"
	}
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	local any = false
	local seen = {}
	local function samplePart(part)
		if not part or not part:IsA("BasePart") or seen[part] then return end
		seen[part] = true
		local cf, sz = part.CFrame, part.Size
		local corners = {
			cf * Vector3.new(-sz.X*0.5, -sz.Y*0.5, -sz.Z*0.5),
			cf * Vector3.new( sz.X*0.5, -sz.Y*0.5, -sz.Z*0.5),
			cf * Vector3.new(-sz.X*0.5,  sz.Y*0.5, -sz.Z*0.5),
			cf * Vector3.new( sz.X*0.5,  sz.Y*0.5, -sz.Z*0.5),
			cf * Vector3.new(-sz.X*0.5, -sz.Y*0.5,  sz.Z*0.5),
			cf * Vector3.new( sz.X*0.5, -sz.Y*0.5,  sz.Z*0.5),
			cf * Vector3.new(-sz.X*0.5,  sz.Y*0.5,  sz.Z*0.5),
			cf * Vector3.new( sz.X*0.5,  sz.Y*0.5,  sz.Z*0.5),
			part.Position,
		}
		for _, wp in ipairs(corners) do
			local ok, v = pcall(function() return cam:WorldToViewportPoint(wp) end)
			if ok and v and v.Z > 0 then
				any = true
				if v.X < minX then minX = v.X end
				if v.Y < minY then minY = v.Y end
				if v.X > maxX then maxX = v.X end
				if v.Y > maxY then maxY = v.Y end
			end
		end
	end
	for _, name in ipairs(bodyNames) do
		samplePart(char:FindFirstChild(name))
	end
	if not any then
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") and not d:FindFirstAncestorOfClass("Accessory") and not d:FindFirstAncestorOfClass("Tool") then
				samplePart(d)
				if any then break end
			end
		end
	end
	if not any then
		local head = char:FindFirstChild("Head")
		local headSP = nil
		if head then
			local okh, hv = pcall(function() return cam:WorldToViewportPoint(head.Position) end)
			if okh and hv and hv.Z > 0 then headSP = Vector2.new(hv.X, hv.Y) end
		end
		local okf, fv = pcall(function() return cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0)) end)
		local footSP = (okf and fv and fv.Z > 0) and Vector2.new(fv.X, fv.Y) or nil
		if headSP and footSP then
			minY = math.min(headSP.Y, footSP.Y)
			maxY = math.max(headSP.Y, footSP.Y)
		elseif headSP then
			minY, maxY = headSP.Y - 20, headSP.Y + 40
		elseif footSP then
			minY, maxY = footSP.Y - 60, footSP.Y
		else
			minY, maxY = rootSP.Y - 60, rootSP.Y + 20
		end
		local h0 = math.max(maxY - minY, 24)
		local w0 = h0 * 0.55
		minX = rootSP.X - w0 * 0.5
		maxX = rootSP.X + w0 * 0.5
	end
	local w = math.max(8, maxX - minX)
	local h = math.max(16, maxY - minY)
	local minW = h * 0.42
	if w < minW then
		local cx0 = (minX + maxX) * 0.5
		w = minW
		minX = cx0 - w * 0.5
		maxX = cx0 + w * 0.5
	end
	local wOff = ConfigState.ESP_Box2DWidthOffset or 0
	local hOff = ConfigState.ESP_Box2DHeightOffset or 0
	w = math.max(4, w + wOff)
	h = math.max(4, h + hOff)
	if vp.X > 0 and w > vp.X * 1.5 then
		local cx0 = (minX + maxX) * 0.5
		w = vp.X * 1.5
		minX, maxX = cx0 - w * 0.5, cx0 + w * 0.5
	end
	if vp.Y > 0 and h > vp.Y * 1.5 then
		local cy0 = (minY + maxY) * 0.5
		h = vp.Y * 1.5
		minY, maxY = cy0 - h * 0.5, cy0 + h * 0.5
	end
	local x = (minX + maxX) * 0.5 - w * 0.5
	local up = hOff * 0.6
	local y = minY - up
	return { x = x, y = y, w = w, h = h, cx = x + w * 0.5, cy = y + h * 0.5 }
end
local function HidePool(pool)
	if not pool then return end
	local function hideOne(d) if d then d.Visible = false end end
	hideOne(pool.box2d); hideOne(pool.box2dGradMask); hideOne(pool.boxGradClip); hideOne(pool.boxOutClip); hideOne(pool.boxInClip); if pool.box2dGradientEdges then for _, edge in ipairs(pool.box2dGradientEdges) do hideOne(edge) end end; hideOne(pool.box2dOutline); hideOne(pool.box2dOutlineInner); hideOne(pool.box2dFill)
	if pool.corners then for i = 1, 8 do hideOne(pool.corners[i]) end end
	if pool.cornerOut then for i = 1, 8 do hideOne(pool.cornerOut[i]) end end
	if pool.cornerIn then for i = 1, 8 do hideOne(pool.cornerIn[i]) end end
	for i = 1, 12 do hideOne(pool.box3d[i]) end
	if pool.box3dFill then for i = 1, 6 do hideOne(pool.box3dFill[i]) end end
	for i = 1, 18 do hideOne(pool.skel[i]) end
	hideOne(pool.tracer); hideOne(pool.arrow); hideOne(pool.hbar_shadow); hideOne(pool.hbar_bg); hideOne(pool.hbar_text)
	hideOne(pool.nick); hideOne(pool.nickHP); hideOne(pool.nickHPChip); hideOne(pool.nickHPChipShadow); hideOne(pool.nickHPChipHi); hideOne(pool.dist); hideOne(pool.tool); hideOne(pool.state); hideOne(pool.rig)
	hideOne(pool.headDot)
	hideOne(pool.skelHead)
end
local function MakePool()
	local pool = { skel = {}, box3d = {}, corners = {} }
	pool.box2dOutline = Create("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 24, Parent = espGui, Visible = false })
	pool.box2dOutlineStroke = Create("UIStroke", { Parent = pool.box2dOutline, Thickness = 3, Color = Color3.fromRGB(0,0,0) })
	pool.box2dOutlineCorner = Create("UICorner", { Parent = pool.box2dOutline })
	pool.box2dOutlineInner = Create("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 27, Parent = espGui, Visible = false })
	pool.box2dOutlineInnerStroke = Create("UIStroke", { Parent = pool.box2dOutlineInner, Thickness = 3, Color = Color3.fromRGB(0,0,0) })
	pool.box2dOutlineInnerCorner = Create("UICorner", { Parent = pool.box2dOutlineInner })
	pool.box2d = Create("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 25, Parent = espGui, Visible = false })
	pool.box2dStroke = Create("UIStroke", { Parent = pool.box2d, Thickness = 1, Enabled = true, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	pool.box2dGradMask = Create("CanvasGroup", { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 32, Parent = espGui })
	pool.box2dGradMaskCorner = Create("UICorner", { Parent = pool.box2dGradMask })
	pcall(function()
		pool.box2dGradMask.GroupColor3 = Color3.new(1, 1, 1)
		pool.box2dGradMask.GroupTransparency = 0
	end)
	pool.box2dGradientEdges = {}
	for i = 1, 4 do
		local edge = Create("Frame", { BorderSizePixel = 0, BackgroundColor3 = Color3.new(1,1,1), BackgroundTransparency = 1, Visible = false, ZIndex = 33, Parent = pool.box2dGradMask })
		Create("UIGradient", { Rotation = 0, Color = ColorSequence.new(Color3.fromRGB(255,255,255), Color3.fromRGB(70,70,70)), Parent = edge })
		pool.box2dGradientEdges[i] = edge
	end
	-- keep aliases so older hide paths don't error
	pool.boxGradClip = pool.box2dGradMask
	pool.boxGradClipCorner = pool.box2dGradMaskCorner
	pool.boxGradCornerClips = {}
	pool.boxGradCornerRings = {}
	local function makeOutlineClip(z)
		local clip = Create("CanvasGroup", { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = z, Parent = espGui })
		local corner = Create("UICorner", { Parent = clip })
		local edges = {}
		for i = 1, 4 do
			edges[i] = Create("Frame", { BorderSizePixel = 0, BackgroundColor3 = Color3.new(0, 0, 0), Visible = false, ZIndex = z + 1, Parent = clip })
		end
		return clip, corner, edges
	end
	pool.boxOutClip, pool.boxOutClipCorner, pool.boxOutEdges = makeOutlineClip(28)
	pool.boxInClip, pool.boxInClipCorner, pool.boxInEdges = makeOutlineClip(34)
	pool.box2dCorner = Create("UICorner", { Parent = pool.box2d })
	pool.box2dFill = Create("Frame", { BorderSizePixel = 0, Parent = espGui, Visible = false })
	pool.box2dFillCorner = Create("UICorner", { Parent = pool.box2dFill })
	pool.box2dFillGradient = Create("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255,255,255), Color3.fromRGB(80,80,80)), Parent = pool.box2dFill })
	for i = 1, 8 do
		pool.corners[i] = Create("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0), ZIndex = 25, Parent = espGui, Visible = false })
		Create("UIGradient", { Rotation = (i % 2 == 1) and 0 or 90, Color = ColorSequence.new(Color3.new(1,1,1), Color3.new(0.5,0.5,0.5)), Parent = pool.corners[i] })
	end
	pool.cornerOut = {}
	pool.cornerIn = {}
	for i = 1, 8 do
		pool.cornerOut[i] = Create("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0), ZIndex = 24, Parent = espGui, Visible = false })
		pool.cornerIn[i] = Create("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0), ZIndex = 27, Parent = espGui, Visible = false })
	end
	for i = 1, 12 do pool.box3d[i] = Create("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Parent = espGui, Visible = false }) end
	pool.box3dFill = {}
	for i = 1, 6 do
		pool.box3dFill[i] = Create("Frame", { BorderSizePixel = 0, BackgroundTransparency = 0.85, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 20, Parent = espGui, Visible = false })
	end
	for i = 1, 18 do pool.skel[i] = Create("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Parent = espGui, Visible = false }) end
	pool.tracer = Create("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Parent = espGui, Visible = false })
	pool.arrow = Create("TextLabel", { BackgroundTransparency = 1, Text = "▼", Font = Enum.Font.GothamBold, TextStrokeTransparency = 0, TextStrokeColor3 = Color3.fromRGB(0,0,0), Parent = espGui, Visible = false })
	pool.hbar_shadow = Create("Frame", { BorderSizePixel = 0, Parent = espGui, Visible = false, ZIndex = 1 })
	pool.hbar_shadowCorner = Create("UICorner", { Parent = pool.hbar_shadow })
	pool.hbar_bg = Create("Frame", { BorderSizePixel = 0, Parent = espGui, Visible = false, ZIndex = 2 })
	pool.hbar_bgCorner = Create("UICorner", { Parent = pool.hbar_bg })
	pool.hbar_bgStroke = Create("UIStroke", { Thickness = 1, Color = Color3.fromRGB(0,0,0), Transparency = 1, Parent = pool.hbar_bg })
	pool.hbar_fill = Create("Frame", { BorderSizePixel = 0, Parent = pool.hbar_bg, Size = UDim2.fromScale(1, 1) })
	pool.hbar_fillCorner = Create("UICorner", { Parent = pool.hbar_fill })
	pool.hbar_fillGrad = Create("UIGradient", { Enabled = false, Parent = pool.hbar_fill })
	pool.hbar_text = Create("TextLabel", { BackgroundTransparency = 1, Parent = espGui, Visible = false })
	pool.nick = Create("TextLabel", { BackgroundTransparency = 1, Parent = espGui, Visible = false, TextStrokeTransparency = 0 })
	pool.nickHPChipShadow = Create("Frame", { BorderSizePixel = 0, Parent = espGui, Visible = false, BackgroundColor3 = Color3.fromRGB(0,0,0), BackgroundTransparency = 0.45, ZIndex = 48 })
	pool.nickHPChip = Create("Frame", { BorderSizePixel = 0, Parent = espGui, Visible = false, BackgroundColor3 = Color3.fromRGB(10,12,10), ZIndex = 49 })
	pool.nickHPChipCorner = nil
	pool.nickHPChipStroke = Create("UIStroke", { Thickness = 1, Color = Color3.fromRGB(0,0,0), Parent = pool.nickHPChip })
	pool.nickHPChipHi = Create("Frame", { BorderSizePixel = 0, Parent = espGui, Visible = false, BackgroundColor3 = Color3.fromRGB(255,255,255), BackgroundTransparency = 0.7, ZIndex = 50 })
	pool.nickHP = Create("TextLabel", { BackgroundTransparency = 1, Parent = espGui, Visible = false, TextStrokeTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 51 })
	pool.dist = Create("TextLabel", { BackgroundTransparency = 1, Parent = espGui, Visible = false, TextStrokeTransparency = 0 })
	pool.tool = Create("TextLabel", { BackgroundTransparency = 1, Parent = espGui, Visible = false, TextStrokeTransparency = 0 })
	pool.state = Create("TextLabel", { BackgroundTransparency = 1, Parent = espGui, Visible = false, TextStrokeTransparency = 0 })
	pool.rig = Create("TextLabel", { BackgroundTransparency = 1, Parent = espGui, Visible = false, TextStrokeTransparency = 0 })
	pool.headDot = Create("Frame", { BorderSizePixel = 0, Parent = espGui, Visible = false })
	pool.headDotCorner = Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = pool.headDot })
	pool.skelHead = Create("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Parent = espGui, Visible = false })
	Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = pool.skelHead })
	pool.skelHeadStroke = Create("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = pool.skelHead })
	return pool
end
local function TracerAimPoint(cam, worldPos, vp, origin)
	local ok, sp = pcall(function() return cam:WorldToViewportPoint(worldPos) end)
	if ok and sp and sp.Z > 0.01 then
		local projected = Vector2.new(sp.X, sp.Y)
		if sp.X >= -2 and sp.X <= vp.X + 2 and sp.Y >= -2 and sp.Y <= vp.Y + 2 then
			return projected
		end
		return ClipToViewport(origin, projected, vp)
	end
	local rel = cam.CFrame:PointToObjectSpace(worldPos)
	local dx, dy = rel.X, -rel.Y
	local mag = math.sqrt(dx * dx + dy * dy)
	if mag < 1e-4 then
		return Vector2.new(origin.X, 2)
	end
	dx, dy = dx / mag, dy / mag
	local tHit = math.huge
	if dx > 1e-6 then tHit = math.min(tHit, (vp.X - 2 - origin.X) / dx)
	elseif dx < -1e-6 then tHit = math.min(tHit, (2 - origin.X) / dx) end
	if dy > 1e-6 then tHit = math.min(tHit, (vp.Y - 2 - origin.Y) / dy)
	elseif dy < -1e-6 then tHit = math.min(tHit, (2 - origin.Y) / dy) end
	if tHit == math.huge or tHit < 0 then
		local scale = math.max(vp.X, vp.Y)
		return Vector2.new(
			math.clamp(origin.X + dx * scale, 2, math.max(2, vp.X - 2)),
			math.clamp(origin.Y + dy * scale, 2, math.max(2, vp.Y - 2))
		)
	end
	return Vector2.new(
		math.clamp(origin.X + dx * tHit, 2, math.max(2, vp.X - 2)),
		math.clamp(origin.Y + dy * tHit, 2, math.max(2, vp.Y - 2))
	)
end
local function UpdateLine(frame, p1, p2, color, thickness)
	if not frame then return end
	local delta = p2 - p1
	local length = delta.Magnitude
	if length < 0.5 then
		frame.Visible = false
		return
	end
	local angle = math.deg(math.atan2(delta.Y, delta.X))
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	local midX = (p1.X + p2.X) * 0.5
	local midY = (p1.Y + p2.Y) * 0.5
	frame.Position = UDim2.fromOffset(midX, midY)
	frame.Size = UDim2.fromOffset(length, math.max(1, thickness))
	frame.Rotation = angle
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 0
	frame.Visible = true
end
local function UpdateCornerBoxOn(frames, x, y, w, h, color, thickness, transparency, gradientEnabled, gradientPrefix, cornerLength)
	if not frames then return end
	local t = math.max(1, thickness or 1)
	local ratio = math.clamp((tonumber(cornerLength) or ConfigState.ESP_Box2DCornerLen or 28) / 100, 0.08, 0.7)
	local len = math.clamp(math.floor(math.min(w, h) * ratio), 4, math.max(4, math.floor(math.min(w, h) * 0.5)))
	local function seg(i, px, py, sw, sh, vertical)
		local f = frames[i]
		if not f then return end
		f.Rotation = 0
		f.AnchorPoint = Vector2.new(0, 0)
		f.Position = UDim2.fromOffset(px, py)
		f.Size = UDim2.fromOffset(math.max(1, sw), math.max(1, sh))
		f.BackgroundColor3 = color
		f.BackgroundTransparency = transparency or 0
		local gradient = f:FindFirstChildOfClass("UIGradient")
		if gradient then
			gradient.Enabled = gradientEnabled == true
			if gradientEnabled then ApplyBoxGradientSegment(f, gradientPrefix, i, vertical, transparency, true) end
		end
		f.Visible = true
	end
	seg(1, x, y, len, t, false)
	seg(2, x, y, t, len, true)
	seg(3, x + w - len, y, len, t, false)
	seg(4, x + w - t, y, t, len, true)
	seg(5, x, y + h - t, len, t, false)
	seg(6, x, y + h - len, t, len, true)
	seg(7, x + w - len, y + h - t, len, t, false)
	seg(8, x + w - t, y + h - len, t, len, true)
end
local function HideCorners(pool)
	if not pool then return end
	if pool.corners then for i = 1, 8 do if pool.corners[i] then pool.corners[i].Visible = false end end end
	if pool.cornerOut then for i = 1, 8 do if pool.cornerOut[i] then pool.cornerOut[i].Visible = false end end end
	if pool.cornerIn then for i = 1, 8 do if pool.cornerIn[i] then pool.cornerIn[i].Visible = false end end end
end
local modelPools = {}
local function EnsurePoolModel(model)
	local key = tostring(model)
	if modelPools[key] then return modelPools[key] end
	local fake = { UserId = -math.abs(#modelPools + 1000), Name = model.Name, Character = model }
	local pool = EnsurePool(fake)
	modelPools[key] = pool
	pool._modelKey = key
	return pool
end
local function EnsurePool(player)
	if not drawPools[player] then drawPools[player] = MakePool() end
	return drawPools[player]
end
local R15_SKEL = {
	{"HumanoidRootPart","UpperTorso"}, {"UpperTorso","Head"},
	{"UpperTorso","LeftUpperArm"}, {"LeftUpperArm","LeftLowerArm"}, {"LeftLowerArm","LeftHand"},
	{"UpperTorso","RightUpperArm"}, {"RightUpperArm","RightLowerArm"}, {"RightLowerArm","RightHand"},
	{"HumanoidRootPart","LeftUpperLeg"}, {"LeftUpperLeg","LeftLowerLeg"}, {"LeftLowerLeg","LeftFoot"},
	{"HumanoidRootPart","RightUpperLeg"}, {"RightUpperLeg","RightLowerLeg"}, {"RightLowerLeg","RightFoot"},
}
local R6_SKEL = {
	{"Torso", "Head"},
	{"Torso", "Left Arm"},
	{"Torso", "Right Arm"},
	{"Torso", "Left Leg"},
	{"Torso", "Right Leg"},
}
local function GetSkelTable(char)
	if char:FindFirstChild("UpperTorso") then return R15_SKEL
	elseif char:FindFirstChild("Torso") then return R6_SKEL end
	return {}
end
local friendIds = {}
TrackThread(task.spawn(function()
	local ok, pages = pcall(function() return Players:GetFriendsAsync(LocalPlayer.UserId) end)
	if ok and pages then
		while ScriptActive do
			for _, item in ipairs(pages:GetCurrentPage()) do
				if not ScriptActive then break end
				friendIds[item.Id] = true
			end
			if pages.IsFinished or not ScriptActive then break end
			pages:AdvanceToNextPageAsync()
		end
	end
end))
local function GetStateString(humanoid)
	if not humanoid then return "Unknown" end
	local state = humanoid:GetState()
	local moveMag = humanoid.MoveDirection.Magnitude
	if state == Enum.HumanoidStateType.Dead then return "Dead"
	elseif state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall then return "Jumping"
	elseif state == Enum.HumanoidStateType.Climbing then return "Climbing"
	elseif state == Enum.HumanoidStateType.Swimming then return "Swimming"
	elseif state == Enum.HumanoidStateType.Seated then return "Sitting"
	elseif state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.Physics then return "Ragdoll"
	elseif moveMag > 0.1 then return "Running"
	else return "Idle" end
end
local function InitESP(player)
	if espObjects[player] then return end
	local data = { hl = nil, connections = {}, matSaved = {} }
	espObjects[player] = data
	local function setupHL(char)
		if not ScriptActive then return end
		if data.hl then pcall(function() data.hl:Destroy() end); data.hl = nil end
		if ConfigState.ESP_HLChams and char then
			local ok, hl = pcall(function()
				local h = Instance.new("Highlight"); h.Name = "InksensePlayerHighlight"; h.Adornee = char; h.Parent = char
				h.FillColor = ConfigState.ESP_HLFillColor; h.OutlineColor = ConfigState.ESP_HLOutColor
				h.FillTransparency    = ConfigState.ESP_HLFillOn  and ConfigState.ESP_HLFillTransp or 1
				h.OutlineTransparency = ConfigState.ESP_HLOutOn   and ConfigState.ESP_HLOutTransp  or 1
				return h
			end)
			if ok then data.hl = hl end
		end
	end
	local function onChar(char)
		if not ScriptActive then return end
		pcall(function() char:WaitForChild("HumanoidRootPart", 4) end)
		if not ScriptActive then return end
		setupHL(char)
	end
	if player.Character then TrackThread(task.spawn(onChar, player.Character)) end
	local cc = TrackConn(player.CharacterAdded:Connect(function(c) TrackThread(task.spawn(onChar, c)) end))
	table.insert(data.connections, cc)
end
local function RemoveESP(player)
	local data = espObjects[player]
	if data then
		for _, c in ipairs(data.connections) do pcall(function() c:Disconnect() end) end
		if data.hl then pcall(function() data.hl:Destroy() end) end
		if data.matHl then pcall(function() data.matHl:Destroy() end) end
		if data.matAdorn then
			for _, ad in pairs(data.matAdorn) do pcall(function() ad:Destroy() end) end
			data.matAdorn = nil
		end
		espObjects[player] = nil
	end
	local pool = drawPools[player]
	if pool then
		HidePool(pool)
		for k, v in pairs(pool) do
			if typeof(v) == "Instance" then pcall(function() v:Destroy() end)
			elseif type(v) == "table" then
				for _, inst in pairs(v) do
					if typeof(inst) == "Instance" then pcall(function() inst:Destroy() end) end
				end
			end
		end
		drawPools[player] = nil
	end
end
for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer then InitESP(p) end end
TrackConn(Players.PlayerAdded:Connect(function(p) if p ~= LocalPlayer then InitESP(p) end end))
TrackConn(Players.PlayerRemoving:Connect(RemoveESP))
TrackConn(RunService.RenderStepped:Connect(function(dt)
	if not ScriptActive then return end
	do
		if ConfigState.ESP_PrevAutoRot then prevAngleH = prevAngleH + dt * (ConfigState.ESP_PrevRotSpeed * 0.001) end
		local cosH = math.cos(prevAngleH); local sinH = math.sin(prevAngleH)
		local cosV = math.cos(prevAngleV); local sinV = math.sin(prevAngleV)
		local pivotY = 1.5
		if prevModel and prevModel.Parent then
			local root = prevModel:FindFirstChild("HumanoidRootPart")
				or prevModel:FindFirstChild("Torso")
				or prevModel:FindFirstChild("UpperTorso")
				or prevModel:FindFirstChild("Head")
			if root then
				pivotY = root.Position.Y
			end
		end
		local dist = math.clamp(prevDist or 8.5, 3.5, 14)
		vpcam.FieldOfView = 50
		vpcam.CFrame = CFrame.new(
			Vector3.new(cosH * cosV * dist, sinV * dist + pivotY, sinH * cosV * dist),
			Vector3.new(0, pivotY, 0)
		)
		if vpf.CurrentCamera ~= vpcam then
			vpf.CurrentCamera = vpcam
		end
		if ConfigState.ESP_Skel and prevModel and (#prevSkelParts == 0 or not (prevSkelParts[1] and prevSkelParts[1].Parent)) then
			pcall(function() BuildSkelLines(prevModel) end)
		end
		for _, sp in ipairs(prevSkelParts) do
			if sp and sp.Parent then
				sp.Transparency = 1
			end
		end
		pcall(UpdatePreviewBox2D)
		pcall(UpdatePreviewOverlays)
		if prevModel and prevModel.Parent and (not prevHBGui or not prevHBGui.Parent) then
			pcall(function() BuildBillboards(prevModel) end)
		end
		if prevHBGui then
			prevHBGui.Enabled = ConfigState.ESP_HBar == true
			if ConfigState.ESP_HBar and prevHBBg and prevHBFill then
				prevHBBg.BackgroundColor3 = ConfigState.ESP_HBarBgColor or Color3.fromRGB(12,12,12)
				prevHBFill.BackgroundColor3 = GetHealthColor(0.75)
			end
		end
		if prevNGui then
			prevNGui.Enabled = ConfigState.ESP_Nick == true
			if ConfigState.ESP_Nick and prevNLabel then
				local nc = ConfigState.ESP_NickRainbow and GetRainbowCol(ConfigState.ESP_NickRainbowSpeed) or ConfigState.ESP_NickColor
				local nm = "inksense"
				if ConfigState.ESP_NickShowHP then
					local hpCol = GetNickHPColor(100, 100)
					if type(hpCol) == "table" or typeof(hpCol) == "Color3" then end
					local hc = GetNickHPColor(100, 100)
					local hpc = select(1, GetNickHPColor(100, 100))
					prevNLabel.Text = string.format("%d %s", 100, nm)
					prevNLabel.TextColor3 = nc
					prevNLabel.TextStrokeColor3 = hpc
					prevNLabel.TextStrokeTransparency = 0
				else
					prevNLabel.Text = nm
					prevNLabel.TextColor3 = nc
					prevNLabel.TextStrokeTransparency = ConfigState.ESP_NickOutline and 0 or 1
				end
			end
		end
		if prevDGui then
			prevDGui.Enabled = ConfigState.ESP_Dist == true
			if ConfigState.ESP_Dist and prevDLabel then
				prevDLabel.TextColor3 = ConfigState.ESP_DistRainbow and GetRainbowCol(ConfigState.ESP_DistRainbowSpeed) or ConfigState.ESP_DistColor
				prevDLabel.Text = "12 st"
			end
		end
		if prevTGui then
			prevTGui.Enabled = ConfigState.ESP_Tool == true
			if ConfigState.ESP_Tool and prevTLabel then
				prevTLabel.TextColor3 = ConfigState.ESP_ToolRainbow and GetRainbowCol(ConfigState.ESP_ToolRainbowSpeed) or (ConfigState.ESP_ToolColor or Color3.new(1,1,1))
				prevTLabel.Text = "Tool"
			end
		end
	end
	if not ConfigState.ESP_Master and not ConfigState.GuardESP_Master then
		for _, pool in pairs(drawPools) do HidePool(pool) end
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local localChar = LocalPlayer.Character
	local localRoot = localChar and GetCharacterRoot(localChar)
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local char = player.Character
			local pool = EnsurePool(player)
			local isGuardPlr = player:GetAttribute("IsGuard") == true
			local showThis = false
			if isGuardPlr then
				showThis = ConfigState.GuardESP_Master or ConfigState.ESP_Master
			else
				showThis = ConfigState.ESP_Master
			end
			local cfgP = (isGuardPlr and ConfigState.GuardESP_Master) and "GESP_" or "ESP_"
			local function CF(name)
				local v = ConfigState[cfgP .. name]
				if v ~= nil then return v end
				return ConfigState["ESP_" .. name]
			end
			if not char or not char.Parent then HidePool(pool)
			elseif not showThis then
				HidePool(pool)
			else
				local root = GetCharacterRoot(char)
				if not root then HidePool(pool)
				else
					local humanoid = char:FindFirstChildOfClass("Humanoid")
					local hp    = humanoid and humanoid.Health    or 100
					local maxHp = humanoid and humanoid.MaxHealth or 100
					local hpPct = maxHp > 0 and math.clamp(hp / maxHp, 0, 1) or 0
					local distance = localRoot and (root.Position - localRoot.Position).Magnitude or 0
					local globalMax = tonumber(CF("GlobalMaxDist")) or 151488
					local inRange = distance <= globalMax
					local bounds = GetCharBounds(char)
					local onScreen = bounds ~= nil and inRange
					if not onScreen then
						HidePool(pool)
					end
					local isFriend = CF("Friend") and friendIds[player.UserId]
					local mainColor
					if isGuardPlr and ConfigState.GuardESP_Master then
						mainColor = ConfigState.GESP_Box2DColor or Color3.fromRGB(255, 55, 55)
					else
						mainColor = isFriend and CF("FriendColor") or CF("Box2DColor")
					end
					if humanoid and humanoid.Health <= 0 and humanoid:GetState() == Enum.HumanoidStateType.Dead then
						HidePool(pool)
						onScreen = false
					end
					if CF("Box2D") and onScreen then
						local bx,by,bw,bh = bounds.x, bounds.y, bounds.w, bounds.h
						local bc = CF("Box2DRainbow") and GetRainbowCol(CF("Box2DRainbowSpeed")) or mainColor
						local gradientPrefix = (isGuardPlr and ConfigState.GuardESP_Master) and "GESP_" or "ESP_"
						local gradientEnabled = ConfigState[gradientPrefix .. "Box2DGradient"] == true
						local strokeCol = CF("Box2DOutline") and (CF("Box2DOutlineColor") or Color3.fromRGB(0,0,0)) or bc
						local strokeThick = math.max(1, CF("Box2DThick") or 1)
						local style = ResolveBoxMode(CF("Box2DStyle"), CF("CornerBoxEnabled"), CF("CornerBoxType"))
						local cornerBoxEnabled = (style == "Corner Default" or style == "Bounding Corner" or style == "Corner Bounding")
						bx, by, bw, bh = ApplyFixedBoxRatio(bx, by, bw, bh, style)
						if CF("Box2DFill") then
							pool.box2dFill.Position = UDim2.fromOffset(bx, by)
							pool.box2dFill.Size = UDim2.fromOffset(bw, bh)
							pool.box2dFill.BackgroundColor3 = CF("Box2DFillColor") or bc
							pool.box2dFillGradient.Color = ColorSequence.new(bc:Lerp(Color3.new(1,1,1), 0.35), bc:Lerp(Color3.new(0,0,0), 0.45))
							pool.box2dFill.BackgroundTransparency = CF("Box2DFillTransp") or 0.8
							pool.box2dFillCorner.CornerRadius = UDim.new(0, CF("Box2DRoundness") or 0)
							pool.box2dFill.Visible = true
						else
							pool.box2dFill.Visible = false
						end
						if cornerBoxEnabled then
							HideRoundClip(pool.boxGradClip, pool.box2dGradientEdges)
							HideRoundClip(pool.boxOutClip, pool.boxOutEdges)
							HideRoundClip(pool.boxInClip, pool.boxInEdges)
							pool.box2d.Visible = false
							if pool.box2dOutline then pool.box2dOutline.Visible = false end
							if pool.box2dOutlineInner then pool.box2dOutlineInner.Visible = false end
							local oMode = CF("Box2DOutlineMode") or "Both"
							local oThickReq = math.clamp(math.floor(CF("Box2DOutlineThick") or 1), 1, 5)
							local oThick = math.min(oThickReq, math.max(1, math.floor(math.min(bw, bh) * 0.12)))
							local oTrans = CF("Box2DOutlineTransp") or 0
							local oCol = CF("Box2DOutlineColor") or Color3.fromRGB(0,0,0)
							if CF("Box2DOutline") then
								local exp = math.max(1, oThick)
								if oMode == "Outside" or oMode == "Both" then
									UpdateCornerBoxOn(pool.cornerOut, bx - exp, by - exp, bw + exp * 2, bh + exp * 2, oCol, oThick, oTrans)
								elseif pool.cornerOut then
									for i = 1, 8 do if pool.cornerOut[i] then pool.cornerOut[i].Visible = false end end
								end
								if oMode == "Inside" or oMode == "Both" then
									local iw = math.max(1, bw - exp * 2)
									local ih = math.max(1, bh - exp * 2)
									UpdateCornerBoxOn(pool.cornerIn or pool.cornerOut, bx + exp, by + exp, iw, ih, oCol, oThick, oTrans)
								elseif pool.cornerIn then
									for i = 1, 8 do if pool.cornerIn[i] then pool.cornerIn[i].Visible = false end end
								end
							else
								if pool.cornerOut then for i = 1, 8 do if pool.cornerOut[i] then pool.cornerOut[i].Visible = false end end end
								if pool.cornerIn then for i = 1, 8 do if pool.cornerIn[i] then pool.cornerIn[i].Visible = false end end end
							end
							UpdateCornerBoxOn(pool.corners, bx, by, bw, bh, bc, strokeThick, CF("Box2DTransp") or 0, gradientEnabled, gradientPrefix, ConfigState[gradientPrefix .. "Box2DCornerLen"])
						else
							HideCorners(pool)
							local oMode = CF("Box2DOutlineMode") or "Both"
							local oThickReq = math.clamp(math.floor(CF("Box2DOutlineThick") or 1), 1, 5)
							local oThick = math.min(oThickReq, math.max(1, math.floor(math.min(bw, bh) * 0.12)))
							local oTrans = CF("Box2DOutlineTransp") or 0
							local oCol = CF("Box2DOutlineColor") or Color3.fromRGB(0,0,0)
							local roundR = math.max(0, math.floor(CF("Box2DRoundness") or 0))
							roundR = math.min(roundR, math.floor(math.min(bw, bh) * 0.4))
							pool.box2d.Position = UDim2.fromOffset(bx, by)
							pool.box2d.Size = UDim2.fromOffset(bw, bh)
							pool.box2dCorner.CornerRadius = UDim.new(0, roundR)
							pool.box2dStroke.Color = bc
							pool.box2dStroke.Thickness = strokeThick
							pool.box2dStroke.Transparency = CF("Box2DTransp") or 0
							pcall(function() pool.box2dStroke.LineJoinMode = Enum.LineJoinMode.Round end)
							pcall(function() pool.box2dStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
							pool.box2d.Visible = true
							if gradientEnabled then
								pool.box2dStroke.Enabled = false
								HideRoundClip(pool.boxOutClip, pool.boxOutEdges)
								HideRoundClip(pool.boxInClip, pool.boxInEdges)
								if pool.box2dGradMask then
									pool.box2dGradMask.Position = UDim2.fromOffset(bx, by)
									pool.box2dGradMask.Size = UDim2.fromOffset(bw, bh)
									pool.box2dGradMask.BackgroundColor3 = Color3.new(1,1,1)
									pool.box2dGradMask.BackgroundTransparency = 1
									pcall(function()
										pool.box2dGradMask.GroupColor3 = Color3.new(1,1,1)
										pool.box2dGradMask.GroupTransparency = 0
									end)
									if pool.box2dGradMaskCorner then
										pool.box2dGradMaskCorner.CornerRadius = UDim.new(0, roundR)
									end
									pool.box2dGradMask.Visible = true
								end
								-- edges in mask local space = full continuous gradient (hi-2 look)
								DrawBoxGradientEdges(pool.box2dGradientEdges, 0, 0, bw, bh, strokeThick, CF("Box2DTransp") or 0, gradientPrefix)
								local exp = math.max(1, oThick)
								if CF("Box2DOutline") then
									local function applyStroke(st)
										if not st then return end
										st.Color = oCol
										st.Thickness = oThick
										st.Transparency = oTrans
										pcall(function()
											st.LineJoinMode = Enum.LineJoinMode.Round
											st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
										end)
									end
									if oMode == "Outside" or oMode == "Both" then
										if pool.box2dOutline then
											pool.box2dOutline.Position = UDim2.fromOffset(bx - exp, by - exp)
											pool.box2dOutline.Size = UDim2.fromOffset(bw + exp * 2, bh + exp * 2)
											if pool.box2dOutlineCorner then pool.box2dOutlineCorner.CornerRadius = UDim.new(0, roundR + exp) end
											applyStroke(pool.box2dOutlineStroke)
											pool.box2dOutline.Visible = true
										end
									elseif pool.box2dOutline then
										pool.box2dOutline.Visible = false
									end
									if oMode == "Inside" or oMode == "Both" then
										local inset = exp + math.max(1, strokeThick)
										local iw, ih = bw - inset * 2, bh - inset * 2
										if iw >= 4 and ih >= 4 and pool.box2dOutlineInner then
											pool.box2dOutlineInner.Position = UDim2.fromOffset(bx + inset, by + inset)
											pool.box2dOutlineInner.Size = UDim2.fromOffset(iw, ih)
											if pool.box2dOutlineInnerCorner then pool.box2dOutlineInnerCorner.CornerRadius = UDim.new(0, math.max(0, roundR - inset)) end
											applyStroke(pool.box2dOutlineInnerStroke)
											pool.box2dOutlineInner.Visible = true
										elseif pool.box2dOutlineInner then
											pool.box2dOutlineInner.Visible = false
										end
									elseif pool.box2dOutlineInner then
										pool.box2dOutlineInner.Visible = false
									end
								else
									if pool.box2dOutline then pool.box2dOutline.Visible = false end
									if pool.box2dOutlineInner then pool.box2dOutlineInner.Visible = false end
								end
							else
								if pool.box2dGradMask then pool.box2dGradMask.Visible = false end
								for _, edge in ipairs(pool.box2dGradientEdges or {}) do if edge then edge.Visible = false end end
								HideRoundClip(pool.boxOutClip, pool.boxOutEdges)
								HideRoundClip(pool.boxInClip, pool.boxInEdges)
								pool.box2dStroke.Enabled = true
								HideRoundClip(pool.boxOutClip, pool.boxOutEdges)
								HideRoundClip(pool.boxInClip, pool.boxInEdges)
								local exp = math.max(1, oThick)
								if CF("Box2DOutline") then
									local function applyStroke(st)
										if not st then return end
										st.Color = oCol
										st.Thickness = oThick
										st.Transparency = oTrans
										pcall(function() st.LineJoinMode = Enum.LineJoinMode.Round end)
										pcall(function() st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
									end
									if oMode == "Outside" or oMode == "Both" then
										if pool.box2dOutline then
											pool.box2dOutline.Position = UDim2.fromOffset(bx - exp, by - exp)
											pool.box2dOutline.Size = UDim2.fromOffset(bw + exp * 2, bh + exp * 2)
											if pool.box2dOutlineCorner then pool.box2dOutlineCorner.CornerRadius = UDim.new(0, roundR + exp) end
											applyStroke(pool.box2dOutlineStroke)
											pool.box2dOutline.Visible = true
										end
									else
										if pool.box2dOutline then pool.box2dOutline.Visible = false end
									end
									if oMode == "Inside" or oMode == "Both" then
										local inset = exp + math.max(1, strokeThick)
										local iw, ih = bw - inset * 2, bh - inset * 2
										if iw >= 4 and ih >= 4 and pool.box2dOutlineInner then
											pool.box2dOutlineInner.Position = UDim2.fromOffset(bx + inset, by + inset)
											pool.box2dOutlineInner.Size = UDim2.fromOffset(iw, ih)
											if pool.box2dOutlineInnerCorner then pool.box2dOutlineInnerCorner.CornerRadius = UDim.new(0, math.max(0, roundR - inset)) end
											applyStroke(pool.box2dOutlineInnerStroke)
											pool.box2dOutlineInner.Visible = true
										elseif pool.box2dOutlineInner then
											pool.box2dOutlineInner.Visible = false
										end
									else
										if pool.box2dOutlineInner then pool.box2dOutlineInner.Visible = false end
									end
								else
									if pool.box2dOutline then pool.box2dOutline.Visible = false end
									if pool.box2dOutlineInner then pool.box2dOutlineInner.Visible = false end
								end
							end
						end
					else
						pool.box2d.Visible = false
						HideRoundClip(pool.boxGradClip, pool.box2dGradientEdges)
						HideRoundClip(pool.boxOutClip, pool.boxOutEdges)
						HideRoundClip(pool.boxInClip, pool.boxInEdges)
						if pool.box2dOutline then pool.box2dOutline.Visible = false end
						if pool.box2dOutlineInner then pool.box2dOutlineInner.Visible = false end
						pool.box2dFill.Visible = false
						HideCorners(pool)
					end
					if CF("Box3D") and onScreen then
						local head3 = char:FindFirstChild("Head")
						local torso3 = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
						local rcf = root.CFrame
						local halfW, halfD = 1.25, 1.05
						if torso3 then
							halfW = math.clamp(torso3.Size.X * 0.55, 0.7, 2.2)
							halfD = math.clamp(torso3.Size.Z * 0.55, 0.5, 1.8)
						end
						local yTop, yBot = 2.2, -3.0
						if head3 then
							local localHead = rcf:PointToObjectSpace(head3.Position)
							yTop = localHead.Y + head3.Size.Y * 0.55
						end
						local localCorners = {
							Vector3.new(-halfW, yBot, -halfD), Vector3.new( halfW, yBot, -halfD),
							Vector3.new( halfW, yBot,  halfD), Vector3.new(-halfW, yBot,  halfD),
							Vector3.new(-halfW, yTop, -halfD), Vector3.new( halfW, yTop, -halfD),
							Vector3.new( halfW, yTop,  halfD), Vector3.new(-halfW, yTop,  halfD),
						}
						local sc3 = {}
						local onFlags = {}
						local visCount = 0
						local minSX, minSY, maxSX, maxSY = math.huge, math.huge, -math.huge, -math.huge
						for i, lc in ipairs(localCorners) do
							local wp = rcf:PointToWorldSpace(lc)
							local sp, on = GetScreenPos(wp)
							sc3[i] = sp
							onFlags[i] = on
							if on then
								visCount = visCount + 1
								if sp.X < minSX then minSX = sp.X end
								if sp.Y < minSY then minSY = sp.Y end
								if sp.X > maxSX then maxSX = sp.X end
								if sp.Y > maxSY then maxSY = sp.Y end
							end
						end
						local vis3 = visCount >= 2
						local col3 = CF("Box3DRainbow") and GetRainbowCol(CF("Box3DRainbowSpeed")) or (CF("Box3DColor") or mainColor)
						local t3 = math.max(1, CF("Box3DThick") or 1)
						local edges3 = { {1,2},{2,3},{3,4},{4,1}, {5,6},{6,7},{7,8},{8,5}, {1,5},{2,6},{3,7},{4,8} }
						for i, e in ipairs(edges3) do
							if vis3 and (onFlags[e[1]] or onFlags[e[2]]) then
								UpdateLine(pool.box3d[i], sc3[e[1]], sc3[e[2]], col3, t3)
								local stroke = pool.box3d[i]:FindFirstChild("EdgeOutline")
								if CF("Box3DOutline") then
									if not stroke then
										stroke = Instance.new("UIStroke")
										stroke.Name = "EdgeOutline"
										stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
										stroke.Parent = pool.box3d[i]
									end
									local oMode3 = CF("Box3DOutlineMode") or "Both"
									local ot3 = math.max(1, CF("Box3DOutlineThick") or 1)
									local thick3 = ot3
									if oMode3 == "Both" then
										thick3 = ot3 + 1
									elseif oMode3 == "Inside" then
										thick3 = math.max(1, ot3)
									end
									stroke.Enabled = true
									stroke.Color = CF("Box3DOutlineColor") or Color3.fromRGB(0, 0, 0)
									stroke.Thickness = thick3
									stroke.Transparency = CF("Box3DOutlineTransp") or CF("Box3DTransp") or 0
								elseif stroke then
									stroke.Enabled = false
								end
							else
								pool.box3d[i].Visible = false
							end
						end
						if pool.box3dFill then
							for i = 2, 6 do if pool.box3dFill[i] then pool.box3dFill[i].Visible = false end end
						end
						if CF("Box3DFill") and pool.box3dFill and pool.box3dFill[1] and vis3 and maxSX > minSX and maxSY > minSY then
							local fr = pool.box3dFill[1]
							local fcol = CF("Box3DFillColor") or col3
							local ftr = CF("Box3DFillTransp")
							if ftr == nil then ftr = 0.9 end
							local fw = math.max(2, maxSX - minSX)
							local fh = math.max(2, maxSY - minSY)
							fr.AnchorPoint = Vector2.new(0, 0)
							fr.Position = UDim2.fromOffset(minSX, minSY)
							fr.Size = UDim2.fromOffset(fw, fh)
							fr.BackgroundColor3 = fcol
							fr.BackgroundTransparency = math.clamp(ftr, 0.05, 0.98)
							fr.ZIndex = 19
							fr.Visible = true
						elseif pool.box3dFill and pool.box3dFill[1] then
							pool.box3dFill[1].Visible = false
						end
					else
						for i = 1, 12 do pool.box3d[i].Visible = false end
						if pool.box3dFill then for i = 1, 6 do if pool.box3dFill[i] then pool.box3dFill[i].Visible = false end end end
					end
					if CF("HBar") and onScreen and humanoid then
						local thick = math.max(1, CF("HBarThick"))
						local pos = CF("HBarPos") or "Vertical Left"
						local orient
						if pos == "Horizontal Top" or pos == "Horizontal Bottom" or pos == "Top" or pos == "Bottom" then
							orient = "Horizontal"
						else
							orient = "Vertical"
						end
						local hcol = GetHealthColor(hpPct)
						local offX = CF("HBarOffsetX") or 0
						local offY = CF("HBarOffsetY") or 0
						local gap = 6
						local barX, barY, barW, barH
						if pool.hbar_bgStroke then
							pool.hbar_bgStroke.Enabled = CF("HBarOutline")
							pool.hbar_bgStroke.Color = CF("HBarOutlineColor")
							pool.hbar_bgStroke.Thickness = math.max(1, CF("HBarOutlineThick"))
							pool.hbar_bgStroke.Transparency = CF("HBarOutline") and 0 or 1
						end
						if orient == "Vertical" then
							barW = thick
							barH = bounds.h
							if pos == "Vertical Right" or pos == "Right" then
								barX = bounds.x + bounds.w + gap + offX
							else
								barX = bounds.x - thick - gap + offX
							end
							barY = bounds.y + offY
							pool.hbar_bg.Position = UDim2.fromOffset(barX, barY)
							pool.hbar_bg.Size = UDim2.fromOffset(barW, barH)
							pool.hbar_bg.BackgroundColor3 = CF("HBarBgColor")
							pool.hbar_bg.BackgroundTransparency = CF("HBarBgTransp")
							pool.hbar_bg.Visible = true
							local fillH = barH * hpPct
							pool.hbar_fill.Position = UDim2.fromOffset(0, barH - fillH)
							pool.hbar_fill.Size = UDim2.fromOffset(barW, fillH)
							pool.hbar_fill.BackgroundTransparency = 0
							pool.hbar_fill.Visible = true
							if (CF("HBarMode") == "Gradient" or CF("HBarMode") == "PermanentGradient") and pool.hbar_fillGrad then
								pool.hbar_fill.BackgroundColor3 = Color3.new(1,1,1)
								pool.hbar_fillGrad.Enabled = true
								pool.hbar_fillGrad.Rotation = (orient == "Horizontal") and 0 or 90  
								local g1 = CF("HBarGrad1") or Color3.fromRGB(80,200,80)
								local g2 = CF("HBarGrad2") or Color3.fromRGB(220,180,0)
								local g3 = CF("HBarGrad3") or Color3.fromRGB(220,50,50)
								pool.hbar_fillGrad.Color = ColorSequence.new({
									ColorSequenceKeypoint.new(0, g1),
									ColorSequenceKeypoint.new(0.5, g2),
									ColorSequenceKeypoint.new(1, g3)
								})
							else
								if pool.hbar_fillGrad then pool.hbar_fillGrad.Enabled = false end
								pool.hbar_fill.BackgroundColor3 = hcol
							end
						else
							barW = bounds.w
							barH = thick
							barX = bounds.x + offX
							if pos == "Horizontal Top" or pos == "Top" then
								barY = bounds.y - thick - 4 + offY
							else
								barY = bounds.y + bounds.h + 4 + offY
							end
							pool.hbar_bg.Position = UDim2.fromOffset(barX, barY)
							pool.hbar_bg.Size = UDim2.fromOffset(barW, barH)
							pool.hbar_bg.BackgroundColor3 = CF("HBarBgColor")
							pool.hbar_bg.BackgroundTransparency = CF("HBarBgTransp")
							pool.hbar_bg.Visible = true
							pool.hbar_fill.Position = UDim2.fromOffset(0, 0)
							pool.hbar_fill.Size = UDim2.fromOffset(barW * hpPct, barH)
							pool.hbar_fill.BackgroundTransparency = 0
							pool.hbar_fill.Visible = true
							if (CF("HBarMode") == "Gradient" or CF("HBarMode") == "PermanentGradient") and pool.hbar_fillGrad then
								pool.hbar_fill.BackgroundColor3 = Color3.new(1,1,1)
								pool.hbar_fillGrad.Enabled = true
								pool.hbar_fillGrad.Rotation = (orient == "Horizontal") and 0 or 90  
								local g1 = CF("HBarGrad1") or Color3.fromRGB(80,200,80)
								local g2 = CF("HBarGrad2") or Color3.fromRGB(220,180,0)
								local g3 = CF("HBarGrad3") or Color3.fromRGB(220,50,50)
								pool.hbar_fillGrad.Color = ColorSequence.new({
									ColorSequenceKeypoint.new(0, g1),
									ColorSequenceKeypoint.new(0.5, g2),
									ColorSequenceKeypoint.new(1, g3)
								})
							else
								if pool.hbar_fillGrad then pool.hbar_fillGrad.Enabled = false end
								pool.hbar_fill.BackgroundColor3 = hcol
							end
						end
						local hr = math.max(0, math.floor(CF("HBarRoundness") or 0))
						local maxR = math.max(0, math.floor(math.min(barW, barH) * 0.5))
						hr = math.min(hr, maxR)
						pool.hbar_bg.ClipsDescendants = true
						pool.hbar_bgCorner.CornerRadius = UDim.new(0, hr)
						pool.hbar_fillCorner.CornerRadius = UDim.new(0, hr)
						if pool.hbar_shadowCorner then pool.hbar_shadowCorner.CornerRadius = UDim.new(0, hr + 1) end
						if pool.hbar_bgStroke then
							pcall(function() pool.hbar_bgStroke.LineJoinMode = Enum.LineJoinMode.Round end)
						end
						if pool.hbar_shadow then pool.hbar_shadow.Visible = false end
						if (CF("HBarGlow") or CF("HBarShadow")) and pool.hbar_shadow then
							local inten = math.clamp((CF("HBarGlowIntensity") or CF("HBarShadowIntensity") or 50) / 100, 0.05, 1)
							local gcol = CF("HBarGlowColor") or CF("HBarShadowColor") or Color3.fromRGB(161, 207, 47)
							local pad = math.clamp(math.floor(2 + inten * 6), 2, 10)
							pool.hbar_shadow.Position = UDim2.fromOffset(barX - pad, barY - pad)
							pool.hbar_shadow.Size = UDim2.fromOffset(barW + pad * 2, barH + pad * 2)
							pool.hbar_shadow.BackgroundColor3 = gcol
							pool.hbar_shadow.BackgroundTransparency = math.clamp(CF("HBarGlowTransp") or (1 - inten * 0.65), 0.15, 0.9)
							pool.hbar_shadow.Visible = true
							if pool.hbar_shadowCorner then
								pool.hbar_shadowCorner.CornerRadius = UDim.new(0, (CF("HBarRoundness") or 0) + 1)
							end
						elseif pool.hbar_shadow then
							pool.hbar_shadow.Visible = false
						end
						if CF("HBarNumber") then
							local nsz = CF("HBarNumberSize") or 11
							local tw = math.clamp(math.ceil(nsz * 2.8), 20, 56)
							local th = math.max(12, nsz + 2)
							local nx, ny
							local side = CF("HBarNumberPos") or "Top"
							local pad = 3
							if orient == "Vertical" then
								nx = barX + barW * 0.5 - tw * 0.5
								if side == "Bottom" then
									ny = barY + barH + pad
								else
									local fillH = barH * hpPct
									local fillTopY = barY + barH - fillH
									ny = fillTopY - th - pad
								end
							else
								nx = barX + barW * 0.5 - tw * 0.5
								if side == "Bottom" then
									ny = barY + barH + pad
								else
									ny = barY - th - pad
								end
							end
							pool.hbar_text.Text = tostring(math.floor(hp + 0.5))
							pool.hbar_text.Position = UDim2.fromOffset(math.floor(nx + 0.5), math.floor(ny + 0.5))
							pool.hbar_text.Size = UDim2.fromOffset(tw, th)
							pool.hbar_text.TextSize = nsz
							pool.hbar_text.Font = GetESPFont()
							pool.hbar_text.TextXAlignment = Enum.TextXAlignment.Center
							pool.hbar_text.TextYAlignment = Enum.TextYAlignment.Center
							pool.hbar_text.TextColor3 = CF("HBarNumberColor") or Color3.fromRGB(230,230,230)
							pool.hbar_text.TextStrokeColor3 = CF("HBarNumberOutlineColor") or Color3.fromRGB(0,0,0)
							pool.hbar_text.TextStrokeTransparency = CF("HBarNumberOutline") and 0 or 1
							pool.hbar_text.ZIndex = 8
							pool.hbar_text.Visible = true
						else
							pool.hbar_text.Visible = false
						end
					else
						if pool.hbar_shadow then pool.hbar_shadow.Visible = false end
						pool.hbar_bg.Visible = false
						pool.hbar_fill.Visible = false
						pool.hbar_text.Visible = false
					end
					if CF("Skel") then
						local rigInfo = GetCharacterAdapter(char)
						local bones = GetCharacterBonePairs(char, rigInfo, #pool.skel)
						local sc = CF("SkelRainbow") and GetRainbowCol(CF("SkelRainbowSpeed")) or CF("SkelColor")
						for i, bone in ipairs(bones) do
							local pA, pB = bone[1], bone[2]
							if pA and pB and pA:IsA("BasePart") and pB:IsA("BasePart") and pool.skel[i] then
								local spA, onA = GetScreenPos(pA.Position)
								local spB, onB = GetScreenPos(pB.Position)
								if onA and onB then
									UpdateLine(pool.skel[i], spA, spB, sc, math.max(1, CF("SkelThick") or 1.5))
									pool.skel[i].BackgroundTransparency = CF("SkelTransp") or 0
								else
									pool.skel[i].Visible = false
								end
							else
								if pool.skel[i] then pool.skel[i].Visible = false end
							end
						end
						for i = #bones + 1, #pool.skel do
							if pool.skel[i] then pool.skel[i].Visible = false end
						end
					else
						for _, d in ipairs(pool.skel) do d.Visible = false end
					end
					if CF("Skel") and CF("SkelHead") and onScreen and pool.skelHead then
						local _ri = GetCharacterAdapter(char)
						local head = (_ri and _ri.head) or char:FindFirstChild("Head")
						if head then
							local sp, on = GetScreenPos(head.Position)
							if on then
								local topSp, onT = GetScreenPos((head.CFrame * CFrame.new(0, head.Size.Y * 0.5, 0)).Position)
								local botSp, onB = GetScreenPos((head.CFrame * CFrame.new(0, -head.Size.Y * 0.5, 0)).Position)
								local headScr = (onT and onB) and math.abs(topSp.Y - botSp.Y) or 10
								local userMul = math.clamp((CF("SkelHeadSize") or 15) / 15, 0.25, 2.5)
								local hs = math.clamp(headScr * 0.9 * userMul, 3, 28)
								pool.skelHead.Position = UDim2.fromOffset(sp.X - hs/2, sp.Y - hs/2)
								pool.skelHead.Size = UDim2.fromOffset(hs, hs)
								pool.skelHead.BackgroundTransparency = 1
								local col = CF("SkelRainbow") and GetRainbowCol(CF("SkelRainbowSpeed")) or (CF("SkelColor") or Color3.new(1,1,1))
								if pool.skelHeadStroke then
									pool.skelHeadStroke.Color = col
									pool.skelHeadStroke.Thickness = math.clamp(math.floor(hs * 0.12 + 0.5), 1, 2)
									pool.skelHeadStroke.Transparency = CF("SkelTransp") or 0
								end
								pool.skelHead.Visible = true
							else
								pool.skelHead.Visible = false
							end
						else
							pool.skelHead.Visible = false
						end
					elseif pool.skelHead then
						pool.skelHead.Visible = false
					end
					if CF("Tracer") and inRange then
						local tc = CF("TracerRainbow") and GetRainbowCol(CF("TracerRainbowSpeed"))
							or (CF("TracerColor") or mainColor)
						local orig
						if CF("TracerOrigin") == "Top" then
							orig = Vector2.new(vp.X/2, 0)
						elseif CF("TracerOrigin") == "Center" then
							orig = Vector2.new(vp.X/2, vp.Y/2)
						else
							orig = Vector2.new(vp.X/2, vp.Y)
						end
						local aimPos = root.Position
						local enemyHead = char:FindFirstChild("Head")
						local upper = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
						if enemyHead then
							aimPos = enemyHead.Position
						elseif upper then
							aimPos = upper.Position
						end
						local cam = workspace.CurrentCamera
						local target = cam and TracerAimPoint(cam, aimPos, vp, orig) or nil
						if not target and onScreen and bounds then
							target = Vector2.new(bounds.cx, bounds.cy)
						end
						if not target then
							target = Vector2.new(vp.X/2, 2)
						end
						UpdateLine(pool.tracer, orig, target, tc, math.max(1, CF("TracerThick") or 1))
						pool.tracer.BackgroundTransparency = CF("TracerTransp") or 0
					else
						pool.tracer.Visible = false
					end
					if CF("Arrows") and inRange then
						local cam = workspace.CurrentCamera
						local ac = CF("ArrowRainbow") and GetRainbowCol(CF("ArrowRainbowSpeed")) or (CF("ArrowColor") or mainColor)
						if not cam then
							pool.arrow.Visible = false
						else
							local aimWorld = root.Position
							local hd = char:FindFirstChild("Head")
							if hd then aimWorld = hd.Position end
							local sp3, _ = cam:WorldToViewportPoint(aimWorld)
							local sx, sy, sz = sp3.X, sp3.Y, sp3.Z
							if sz <= 0 then
								sx = vp.X - sx
								sy = vp.Y - sy
							end
							local cx2, cy2 = vp.X * 0.5, vp.Y * 0.5
							local dx, dy = sx - cx2, sy - cy2
							local mag = math.sqrt(dx * dx + dy * dy)
							if mag < 1e-4 then
								pool.arrow.Visible = false
							else
								dx, dy = dx / mag, dy / mag
								local margin = math.clamp(CF("ArrowDist") or 60, 12, 200)
								local scaleX = (cx2 - margin) / math.max(1e-4, math.abs(dx))
								local scaleY = (cy2 - margin) / math.max(1e-4, math.abs(dy))
								local scale = math.min(scaleX, scaleY)
								local edgeX = math.clamp(cx2 + dx * scale, margin, vp.X - margin)
								local edgeY = math.clamp(cy2 + dy * scale, margin, vp.Y - margin)
								local onScr = sz > 0 and sx >= margin and sx <= vp.X - margin and sy >= margin and sy <= vp.Y - margin
								if onScr then
									pool.arrow.Visible = false
								else
									local szA = math.clamp(CF("ArrowSize") or 32, 10, 96)
									local ang = math.deg(math.atan2(dy, dx)) - 90
									pool.arrow.AnchorPoint = Vector2.new(0.5, 0.5)
									pool.arrow.Position = UDim2.fromOffset(edgeX, edgeY)
									pool.arrow.Size = UDim2.fromOffset(szA, szA)
									pool.arrow.Rotation = ang
									pool.arrow.Text = "▼"
									pool.arrow.TextSize = szA
									pool.arrow.TextColor3 = ac
									local baseT = CF("ArrowTransp") or 0
									if CF("ArrowBlink") then
										local spd = math.clamp((CF("ArrowBlinkSpeed") or 50) / 50, 0.25, 3)
										local pulse = (math.sin(os.clock() * spd * 8) + 1) * 0.5
										pool.arrow.TextTransparency = math.clamp(baseT + (1 - baseT) * (0.15 + pulse * 0.85), 0, 1)
									else
										pool.arrow.TextTransparency = baseT
									end
									if CF("ArrowOutline") ~= false then
										pool.arrow.TextStrokeTransparency = 0
										pool.arrow.TextStrokeColor3 = CF("ArrowOutlineColor") or Color3.fromRGB(0, 0, 0)
									else
										pool.arrow.TextStrokeTransparency = 1
									end
									pool.arrow.Visible = true
								end
							end
						end
					else
						pool.arrow.Visible = false
					end
					if CF("Nick") and onScreen then
						local nm = ""; if CF("NickUsername") then nm = player.Name end
						if CF("NickDisplay") then nm = nm ~= "" and (nm .. " (" .. player.DisplayName .. ")") or player.DisplayName end
						if nm == "" then nm = player.Name end
						local nc = CF("NickRainbow") and GetRainbowCol(CF("NickRainbowSpeed")) or (CF("NickColor") or mainColor)
						local strokeCol = CF("NickStrokeColor") or Color3.fromRGB(0,0,0)
						local strokeTrans = CF("NickOutline") and 0 or 1
						local ts = CF("NickSize") or 14
						local font = GetESPFont()
						local npos = CF("NickPos") or "Top"
						local offX = CF("NickOffsetX") or 0
						local offY = CF("NickOffsetY") or 0
						local plateW = 220
						local nx, ny, align
						if npos == "Bottom" then
							nx = bounds.cx - plateW * 0.5 + offX
							ny = bounds.y + bounds.h + 6 + offY
							align = Enum.TextXAlignment.Center
						elseif npos == "Left" then
							nx = bounds.x - plateW - 6 + offX
							ny = bounds.y + bounds.h * 0.28 - ts * 0.5 + offY
							align = Enum.TextXAlignment.Right
						elseif npos == "Right" then
							nx = bounds.x + bounds.w + 6 + offX
							ny = bounds.y + bounds.h * 0.28 - ts * 0.5 + offY
							align = Enum.TextXAlignment.Left
						else
							local head = char:FindFirstChild("Head")
							local topY = bounds.y
							local cx = bounds.cx
							local extra = 0
							if head then
								local topSp, topOn = GetScreenPos(head.CFrame * Vector3.new(0, head.Size.Y * 0.55, 0))
								local botSp, botOn = GetScreenPos(head.CFrame * Vector3.new(0, -head.Size.Y * 0.45, 0))
								if topOn then
									topY = math.min(topY, topSp.Y)
									cx = topSp.X
								end
								if topOn and botOn then
									extra = math.clamp(math.abs(botSp.Y - topSp.Y) * 0.35, 4, 28)
								end
							end
							local gap = math.max(8, math.floor(ts * 0.5) + 6)
							nx = cx - plateW * 0.5 + offX
							ny = topY - ts - gap - extra + offY
							align = Enum.TextXAlignment.Center
						end
						if CF("NickShowHP") and pool.nickHP then
							local hpCol = select(1, GetNickHPColor(hp, maxHp))
							if typeof(hpCol) ~= "Color3" then hpCol = Color3.fromRGB(50, 210, 75) end
							local useChip = CF("NickHPChip") == true
							local hpVal = math.floor(hp + 0.5)
							local hpStr = string.format("%d", hpVal)
							local padX = useChip and math.clamp(tonumber(CF("NickHPChipPadX")) or 2, 1, 4) or 0
							local padY = useChip and math.clamp(tonumber(CF("NickHPChipPadY")) or 0, 0, 2) or 0
							local rowH = math.max(12, ts + 2)
							local widthSample = useChip and "999" or "[999]"
							local hpW = math.clamp(math.ceil(ts * (#widthSample * 0.56) + 2 + padX * 2), 12, 36)
							local hpH = useChip and math.max(10, ts + padY * 2) or rowH
							local nameStr = nm or player.DisplayName or player.Name or ""
							local nameW = math.clamp(math.ceil(ts * (#nameStr * 0.58 + 0.5)), 30, 160)
							local gapHP = useChip and 3 or 2
							local layout = CF("NickHPLayout") or "Same Line"
							pool._nickHPLayout = layout
							local hpX, hpY
							if layout == "Above Name" then
								-- HP centered above nickname (same column)
								pool.nick.Position = UDim2.fromOffset(nx, ny)
								pool.nick.Size = UDim2.fromOffset(plateW, rowH)
								pool.nick.TextXAlignment = Enum.TextXAlignment.Center
								hpX = math.floor(nx + plateW * 0.5 - hpW * 0.5 + 0.5)
								hpY = ny - math.max(10, rowH - 1)
							elseif align == Enum.TextXAlignment.Center then
								local totalW = hpW + gapHP + nameW
								local headCx = nx + plateW * 0.5
								local left = math.floor(headCx - totalW * 0.5 + 0.5)
								hpX, hpY = left, ny
								pool.nick.Position = UDim2.fromOffset(left + hpW + gapHP, ny)
								pool.nick.TextXAlignment = Enum.TextXAlignment.Left
								pool.nick.Size = UDim2.fromOffset(nameW + 8, rowH)
							elseif align == Enum.TextXAlignment.Right then
								hpX, hpY = nx + plateW - hpW, ny
								pool.nick.Position = UDim2.fromOffset(nx, ny)
								pool.nick.Size = UDim2.fromOffset(plateW - hpW - gapHP, rowH)
								pool.nick.TextXAlignment = Enum.TextXAlignment.Right
							else
								hpX, hpY = nx, ny
								pool.nick.Position = UDim2.fromOffset(nx + hpW + gapHP, ny)
								pool.nick.Size = UDim2.fromOffset(plateW - hpW - gapHP, rowH)
								pool.nick.TextXAlignment = Enum.TextXAlignment.Left
							end
							pool.nickHP.RichText = false
							pool.nickHP.Text = hpStr
							pool.nickHP.Size = UDim2.fromOffset(hpW, rowH)
							pool.nickHP.Position = UDim2.fromOffset(hpX, hpY)
							pool.nickHP.TextSize = ts
							pool.nickHP.Font = font
							pool.nickHP.TextColor3 = hpCol
							pool.nickHP.TextTransparency = 0
							pool.nickHP.TextXAlignment = Enum.TextXAlignment.Center
							pool.nickHP.TextYAlignment = Enum.TextYAlignment.Center
							pool.nickHP.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
							pool.nickHP.TextStrokeTransparency = 0
							pool.nickHP.ZIndex = 51
							pool.nickHP.Visible = true
							if useChip and pool.nickHPChip then
								local chipY = hpY + math.floor((rowH - hpH) * 0.5)
								if pool.nickHPChipShadow then
									pool.nickHPChipShadow.Position = UDim2.fromOffset(hpX + 1, chipY + 1)
									pool.nickHPChipShadow.Size = UDim2.fromOffset(hpW, hpH)
									pool.nickHPChipShadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
									pool.nickHPChipShadow.BackgroundTransparency = 0.55
									pool.nickHPChipShadow.BorderSizePixel = 0
									pool.nickHPChipShadow.ZIndex = 48
									pool.nickHPChipShadow.Visible = true
								end
								pool.nickHPChip.Position = UDim2.fromOffset(hpX, chipY)
								pool.nickHPChip.Size = UDim2.fromOffset(hpW, hpH)
								pool.nickHPChip.BackgroundColor3 = hpCol:Lerp(Color3.fromRGB(0, 0, 0), 0.55)
								pool.nickHPChip.BackgroundTransparency = math.clamp(CF("NickHPChipTransp") or 0, 0, 0.85)
								pool.nickHPChip.BorderSizePixel = 0
								pool.nickHPChip.ZIndex = 49
								pool.nickHPChip.Visible = true
								if pool.nickHPChipCorner then
									pool.nickHPChipCorner.CornerRadius = UDim.new(0, 0)
								end
								if pool.nickHPChipStroke then
									if CF("NickHPChipOutline") ~= false then
										local ot = math.clamp(CF("NickHPChipOutlineThick") or 1, 1, 2)
										pool.nickHPChipStroke.Enabled = true
										pool.nickHPChipStroke.Color = Color3.fromRGB(0, 0, 0)
										pool.nickHPChipStroke.Thickness = ot
										pool.nickHPChipStroke.Transparency = 0
										pool.nickHPChipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
									else
										pool.nickHPChipStroke.Enabled = false
									end
								end
								if pool.nickHPChipHi then
									pool.nickHPChipHi.Position = UDim2.fromOffset(hpX + 1, chipY + 1)
									pool.nickHPChipHi.Size = UDim2.fromOffset(math.max(2, hpW - 2), 1)
									pool.nickHPChipHi.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
									pool.nickHPChipHi.BackgroundTransparency = 0.72
									pool.nickHPChipHi.BorderSizePixel = 0
									pool.nickHPChipHi.ZIndex = 50
									pool.nickHPChipHi.Visible = true
								end
								pool.nickHP.TextStrokeTransparency = 0.35
							else
								if pool.nickHPChip then pool.nickHPChip.Visible = false end
								if pool.nickHPChipShadow then pool.nickHPChipShadow.Visible = false end
								if pool.nickHPChipHi then pool.nickHPChipHi.Visible = false end
							end
							pool.nick.Text = nm
							pool.nick.TextYAlignment = Enum.TextYAlignment.Center
						else
							if pool.nickHP then pool.nickHP.Visible = false; pool._nickHPLayout = nil end
							if pool.nickHPChip then pool.nickHPChip.Visible = false end
							if pool.nickHPChipShadow then pool.nickHPChipShadow.Visible = false end
							if pool.nickHPChipHi then pool.nickHPChipHi.Visible = false end
							pool.nick.Text = nm
							pool.nick.Position = UDim2.fromOffset(nx, ny)
							pool.nick.Size = UDim2.fromOffset(plateW, math.max(12, ts + 2))
							pool.nick.TextXAlignment = align
							pool.nick.TextYAlignment = Enum.TextYAlignment.Center
						end
						pool.nick.TextSize = GetESPTextSize(ts)
						pool.nick.Font = font
						pool.nick.TextColor3 = nc
						pool.nick.TextStrokeColor3 = strokeCol
						pool.nick.TextStrokeTransparency = strokeTrans
						pool.nick.Visible = true
					else
						pool.nick.Visible = false
						if pool.nickHP then pool.nickHP.Visible = false end
						if pool.nickHPChip then pool.nickHPChip.Visible = false end
						if pool.nickHPChipShadow then pool.nickHPChipShadow.Visible = false end
						if pool.nickHPChipHi then pool.nickHPChipHi.Visible = false end
					end
					if CF("Dist") and onScreen then
						local fmt = "%." .. tostring(CF("DistDecimals")) .. "f"
						local dc = CF("DistRainbow") and GetRainbowCol(CF("DistRainbowSpeed")) or (CF("DistColor") or mainColor)
						local dpos = CF("DistPos") or "Bottom"
						local dx, dy = bounds.cx - 100 + (CF("DistOffsetX") or 0), bounds.y + bounds.h + 2 + (CF("DistOffsetY") or 0)
						if dpos == "Top" then
							dy = bounds.y - (CF("DistSize") or 12) - 4 + (CF("DistOffsetY") or 0)
						elseif dpos == "Left" then
							dx = bounds.x - 200 + (CF("DistOffsetX") or 0)
							dy = bounds.cy + (CF("DistOffsetY") or 0)
						elseif dpos == "Right" then
							dx = bounds.x + bounds.w + 4 + (CF("DistOffsetX") or 0)
							dy = bounds.cy + (CF("DistOffsetY") or 0)
						end
						pool.dist.Text = string.format(fmt, distance) .. " st"
						pool.dist.Position = UDim2.fromOffset(dx, dy)
						pool.dist.Size = UDim2.fromOffset(200, 20)
						pool.dist.TextSize = CF("DistSize")
						pool.dist.Font = GetESPFont()
						pool.dist.TextColor3 = dc
						pool.dist.TextStrokeColor3 = CF("DistStrokeColor")
						pool.dist.TextStrokeTransparency = 0
						pool.dist.Visible = true
					else pool.dist.Visible = false end
					if CF("Tool") and onScreen then
						local mode = CF("ToolMode") or "Held Only"
						local itemText = "None"
						local heldName = nil
						local itemsOrStr, held, extra = CollectPlayerItems(player, char, mode, CF("ToolMaxItems") or 32)
						heldName = held
						local invAll = mode == "Inventory All"
						itemText = FormatToolItemsText(itemsOrStr, heldName, extra, invAll)
						if type(itemText) ~= "string" or itemText == "" then itemText = "None" end
						pool.tool.RichText = invAll == true
						local tc = CF("ToolRainbow") and GetRainbowCol(CF("ToolRainbowSpeed")) or (CF("ToolColor") or mainColor)
						local tyOff
						if CF("ToolPos") == "Top" then
							tyOff = bounds.y - 4
						else
							tyOff = bounds.y + bounds.h + 2
						end
						local _, nBr = itemText:gsub("<br/>", "")
						local lineCount = 1 + nBr
						local tsTool = CF("ToolSize") or 11
						local lineH = tsTool + 3
						local boxH = lineCount * lineH + 2
						pool.tool.Text = itemText
						pool._toolPos = CF("ToolPos") or "Bottom"
						pool._toolH = boxH
						pool.tool.Position = UDim2.fromOffset(bounds.cx - 160, tyOff)
						pool.tool.Size = UDim2.fromOffset(320, boxH)
						pool.tool.TextSize = tsTool
						pool.tool.TextXAlignment = Enum.TextXAlignment.Center
						pool.tool.TextYAlignment = Enum.TextYAlignment.Top
						pool.tool.Font = GetESPFont()
						pool.tool.TextColor3 = tc
						local outlineOn = CF("ToolOutline") ~= false
						pool.tool.TextStrokeColor3 = CF("ToolStrokeColor") or Color3.new(0, 0, 0)
						-- Inventory All: blue stroke is only on the held name. Held Only: your outline color.
						pool.tool.TextStrokeTransparency = (invAll or not outlineOn) and 1 or 0
						pool.tool.TextWrapped = false
						pool.tool.ZIndex = 60
						pool.tool.Visible = true
					else pool.tool.Visible = false end
					local headPos = char:FindFirstChild("Head")
					if CF("HeadDot") and onScreen and headPos then
						local sp, on = GetScreenPos(headPos.Position + Vector3.new(0, headPos.Size.Y/2 + 0.5, 0))
						if on then
							local sz = CF("HeadDotSize")
							pool.headDot.Position = UDim2.fromOffset(sp.X - sz/2, sp.Y - sz/2)
							pool.headDot.Size = UDim2.fromOffset(sz, sz)
							pool.headDot.BackgroundColor3 = CF("HeadDotColor")
							pool.headDot.Visible = true
						else pool.headDot.Visible = false end
					else pool.headDot.Visible = false end
					if CF("State") and onScreen and humanoid then
						local stateStr = GetStateString(humanoid)
						pool.state.Text = stateStr
						pool.state.Position = UDim2.fromOffset(bounds.cx - 100, bounds.y - 30)
						pool.state.Size = UDim2.fromOffset(200, 20)
						pool.state.TextSize = CF("StateSize")
						pool.state.Font = GetESPFont()
						pool.state.TextColor3 = CF("StateColor")
						pool.state.Visible = true
					else pool.state.Visible = false end
					if CF("Rig") and onScreen then
						local rigStr = (char:FindFirstChild("LowerTorso") or char:FindFirstChild("UpperTorso")) and "R15" or "R6"
						pool.rig.Text = rigStr
						pool.rig.Position = UDim2.fromOffset(bounds.cx - 100, bounds.y - 45)
						pool.rig.Size = UDim2.fromOffset(200, 20)
						pool.rig.TextSize = CF("RigSize")
						pool.rig.Font = GetESPFont()
						pool.rig.TextColor3 = CF("RigColor")
						pool.rig.Visible = true
					else pool.rig.Visible = false end
					pool._bounds = bounds; AutoStackTextLabels(pool, CF("TextAutoStack") ~= false)
					local edata = espObjects[player]
					if edata then
						if CF("HLChams") and inRange then
							if not edata.hl and char then pcall(function() local h = Instance.new("Highlight"); h.Name = "InksensePlayerHighlight"; h.Adornee = char; h.Parent = char; edata.hl = h end) end
							if edata.hl then
								local fc = isFriend and CF("FriendColor") or (CF("HLRainbow") and GetRainbowCol(CF("HLRainbowSpeed")) or CF("HLFillColor"))
								local outCol = CF("HLOutColor") or CF("ChamsOutlineColor") or Color3.fromRGB(0,0,0)
								local outOn = CF("HLOutOn")
								if outOn == nil then outOn = CF("ChamsOutlineEnabled") end
								local outTr = CF("HLOutTransp")
								if outTr == nil then outTr = CF("ChamsOutlineTransp") or 0 end
								edata.hl.FillColor = fc
								edata.hl.OutlineColor = outCol
								edata.hl.FillTransparency    = CF("HLFillOn") and CF("HLFillTransp") or 1
								edata.hl.OutlineTransparency  = outOn and outTr or 1
							end
						elseif edata.hl then edata.hl.FillTransparency = 1; edata.hl.OutlineTransparency = 1 end
					end
					if false and CF("MatChams") and char then 
						local matEnum = Enum.Material.ForceField
						local mc = isFriend and CF("FriendColor") or (CF("MatChamsRainbow") and GetRainbowCol(CF("MatChamsRainbowSpeed")) or CF("MatChamsColor"))
						local mt = CF("MatChamsTransp") or 0.5
						if edata and not edata.matAdorn then edata.matAdorn = {} end
						local seen = {}
						for _, part in ipairs(char:GetDescendants()) do
							if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and not part:FindFirstAncestorOfClass("Accessory") then
								if not part:GetAttribute("OrigMaterial") then
									pcall(function()
										part:SetAttribute("OrigMaterial", part.Material.Name)
										part:SetAttribute("OrigColor", part.Color)
										part:SetAttribute("OrigTransp", part.Transparency)
									end)
								end
								pcall(function()
									part.Material = matEnum
									part.Color = mc
									part.Transparency = mt
								end)
								if edata and edata.matAdorn then
									local ad = edata.matAdorn[part]
									if not ad or not ad.Parent then
										pcall(function()
											ad = Instance.new("BoxHandleAdornment")
											ad.Name = "InksenseMatXray"
											ad.Adornee = part
											ad.AlwaysOnTop = true
											ad.ZIndex = 10
											ad.Size = part.Size
											ad.Parent = part
											edata.matAdorn[part] = ad
										end)
									end
									if ad then
										ad.Color3 = mc
										ad.Transparency = math.clamp(mt * 0.55 + 0.2, 0.15, 0.75)
										ad.Visible = true
										ad.Size = part.Size
										seen[part] = true
									end
								end
							end
						end
						if edata and edata.matAdorn then
							for part, ad in pairs(edata.matAdorn) do
								if not seen[part] then
									pcall(function() ad:Destroy() end)
									edata.matAdorn[part] = nil
								end
							end
						end
						if edata then
							if not edata.matHl or not edata.matHl.Parent then
								pcall(function()
									local h = Instance.new("Highlight")
									h.Name = "InksenseMatChams"
									h.Adornee = char
									h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
									h.Parent = char
									edata.matHl = h
								end)
							end
							if edata.matHl then
								edata.matHl.Adornee = char
								edata.matHl.FillColor = mc
								edata.matHl.OutlineColor = mc
								edata.matHl.FillTransparency = math.clamp(0.45 + mt * 0.4, 0.4, 0.9)
								edata.matHl.OutlineTransparency = math.clamp(0.2 + mt * 0.3, 0.15, 0.7)
								pcall(function() edata.matHl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop end)
							end
						end
					else
						if char then
							for _, part in ipairs(char:GetDescendants()) do
								if part:IsA("BasePart") and part:GetAttribute("OrigMaterial") then
									pcall(function()
										local matName = part:GetAttribute("OrigMaterial")
										part.Material = Enum.Material[matName] or Enum.Material.Plastic
										part.Color = part:GetAttribute("OrigColor") or part.Color
										part.Transparency = part:GetAttribute("OrigTransp") or 0
										part:SetAttribute("OrigMaterial", nil)
										part:SetAttribute("OrigColor", nil)
										part:SetAttribute("OrigTransp", nil)
									end)
								end
							end
						end
						if edata then
							if edata.matAdorn then
								for part, ad in pairs(edata.matAdorn) do
									pcall(function() ad:Destroy() end)
								end
								edata.matAdorn = nil
							end
							if edata.matHl then
								pcall(function() edata.matHl:Destroy() end)
								edata.matHl = nil
							end
						end
					end
				end
			end
		end
	end
	do
		local npcChamsOn = ConfigState.GESP_NPCChams == true
		local npcHBarOn = ConfigState.GESP_NPCHBar == true
		local function isNpcGuard(model)
			if not model or not model:IsA("Model") then return false end
			if model == LocalPlayer.Character then return false end
			if Players:GetPlayerFromCharacter(model) then return false end
			local hrp = model:FindFirstChild("HumanoidRootPart")
			if not hrp then return false end
			local n = tostring(model.Name)
			if n:match("Guard") or n:match("guard") then return true end
			if model:FindFirstChild("TypeOfGuard") or model:FindFirstChild("GuardCanKill") then return true end
			if hrp:FindFirstChild("GuardCanKillLockOut") or hrp:FindFirstChild("GuardCanKillLockOn") then return true end
			return false
		end
		local function ensureNpcChams(model)
			entityData = entityData or {}
			local ed = entityData[model]
			if not ed then entityData[model] = {}; ed = entityData[model] end
			if not ed.hl or not ed.hl.Parent then
				local hl = Instance.new("Highlight")
				hl.Name = "InksenseGuardHighlight"
				hl.Adornee = model
				hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				hl.Parent = espGui or model
				ed.hl = hl
			end
			ed.hl.FillColor = ConfigState.GESP_HLFillColor or Color3.fromRGB(255, 55, 55)
			ed.hl.OutlineColor = ConfigState.GESP_HLOutColor or Color3.fromRGB(0, 0, 0)
			ed.hl.FillTransparency = ConfigState.GESP_HLFillTransp or 0.55
			ed.hl.OutlineTransparency = ConfigState.GESP_HLOutTransp or 0
			ed.hl.Enabled = true
		end
		local activePools = {}
		if npcChamsOn or npcHBarOn then
			local seen = {}
			local function consider(model)
				if not model or seen[model] then return end
				if not isNpcGuard(model) then return end
				local hum = model:FindFirstChildOfClass("Humanoid")
				if not hum or hum.Health <= 0 then return end
				local root = model:FindFirstChild("HumanoidRootPart")
				local dist = (root and localRoot) and (root.Position - localRoot.Position).Magnitude or 0
				if dist > (tonumber(ConfigState.GESP_GlobalMaxDist) or 151488) then return end
				seen[model] = true
				if npcChamsOn then
					ensureNpcChams(model)
				end
				if npcHBarOn then
					local pool = EnsurePoolModel(model)
					activePools[pool._modelKey or tostring(model)] = true
					local bounds = GetCharBounds(model)
					if bounds and pool.hbar_bg and pool.hbar_fill then
						local thick = math.max(1, ConfigState.GESP_NPCHBarThick or ConfigState.GESP_HBarThick or 3)
						local gap = 6
						local pos = ConfigState.GESP_NPCHBarPos or ConfigState.GESP_HBarPos or "Vertical Left"
						local hpPct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
						local barX, barY, barW, barH
						if pos == "Vertical Right" then
							barW, barH = thick, bounds.h
							barX = bounds.x + bounds.w + gap
							barY = bounds.y
						elseif pos == "Horizontal Top" then
							barW, barH = bounds.w, thick
							barX = bounds.x
							barY = bounds.y - thick - gap
						elseif pos == "Horizontal Bottom" then
							barW, barH = bounds.w, thick
							barX = bounds.x
							barY = bounds.y + bounds.h + gap
						else
							barW, barH = thick, bounds.h
							barX = bounds.x - thick - gap
							barY = bounds.y
						end
						local col = ConfigState.GESP_NPCHBarColor or ConfigState.GESP_HBarColor or Color3.fromRGB(255, 55, 55)
						pool.hbar_bg.Position = UDim2.fromOffset(barX, barY)
						pool.hbar_bg.Size = UDim2.fromOffset(barW, barH)
						pool.hbar_bg.BackgroundColor3 = Color3.fromRGB(12, 12, 12)
						pool.hbar_bg.BackgroundTransparency = 0.35
						pool.hbar_bg.Visible = true
						if tostring(pos):find("Horizontal") then
							pool.hbar_fill.Position = UDim2.fromOffset(0, 0)
							pool.hbar_fill.Size = UDim2.fromOffset(math.max(1, barW * hpPct), barH)
						else
							local fillH = barH * hpPct
							pool.hbar_fill.Position = UDim2.fromOffset(0, barH - fillH)
							pool.hbar_fill.Size = UDim2.fromOffset(barW, math.max(1, fillH))
						end
						pool.hbar_fill.BackgroundColor3 = col
						pool.hbar_fill.Visible = true
						if pool.hbar_text then pool.hbar_text.Visible = false end
						if pool.hbar_shadow then pool.hbar_shadow.Visible = false end
					elseif pool then
						if pool.hbar_bg then pool.hbar_bg.Visible = false end
						if pool.hbar_fill then pool.hbar_fill.Visible = false end
					end
				end
			end
			local live = workspace:FindFirstChild("Live")
			if live then for _, ch in ipairs(live:GetChildren()) do consider(ch) end end
			local chars = workspace:FindFirstChild("Characters")
			if chars then for _, ch in ipairs(chars:GetChildren()) do consider(ch) end end
			for _, ch in ipairs(workspace:GetChildren()) do
				if ch:IsA("Model") then consider(ch) end
			end
			if entityData then
				for model, ed in pairs(entityData) do
					if typeof(model) == "Instance" and not Players:GetPlayerFromCharacter(model) then
						if not seen[model] and ed.hl then
							pcall(function() ed.hl:Destroy() end)
							ed.hl = nil
						end
					end
				end
			end
		else
			if entityData then
				for model, ed in pairs(entityData) do
					if typeof(model) == "Instance" and not Players:GetPlayerFromCharacter(model) then
						if ed.hl then pcall(function() ed.hl:Destroy() end); ed.hl = nil end
					end
				end
			end
		end
		if modelPools then
			for key, pool in pairs(modelPools) do
				if not activePools[key] then HidePool(pool) end
			end
		end
	end
	for player in pairs(drawPools) do
		if typeof(player) == "Instance" and not player.Parent then HidePool(drawPools[player]); drawPools[player] = nil end
	end
	pcall(UpdateSoundESP)
end))
PerformFullUnload = function(showNotification)
	if not ScriptActive then return end
	local toastParent = nil
	pcall(function() toastParent = Window and Window.Gui and Window.Gui.Parent end)
	DisconnectAllOwned()
	pcall(function() RunService:UnbindFromRenderStep("InksenseFog") end)
	pcall(function() RunService:UnbindFromRenderStep("InksenseFogLate") end)
	for key, value in pairs(ConfigState) do
		if type(value) == "boolean" and (key:match("^ESP_") or key:match("^GESP_") or key == "GuardESP_Master") then
			ConfigState[key] = false
		end
	end
	ConfigState.ESP_Master = false
	ConfigState.GuardESP_Master = false
	ConfigState.FogEnabled = false
	ConfigState.RainEnabled = false
	ConfigState.SnowEnabled = false
	ConfigState.WorldChangerEnabled = false
	ConfigState.Fullbright = false
	ConfigState.NightMode = false
	ConfigState.LightingEnabled = false
	ConfigState.SunlightEnabled = false
	ConfigState.VignetteEnabled = false
	ConfigState.FOVEnabled = false
	ConfigState.CameraNoclip = false
	ConfigState.UnlockMaxZoom = false
	ConfigState.ExposureValue = 0
	ConfigState.ContrastValue = 0
	ConfigState.SaturationValue = 0
	pcall(function() StopPreviewIdle() end)
	pcall(function() RestorePreviewVisuals() end)
	pcall(function() ClearPreviewOutline() end)
	for _, guiObject in ipairs({prevHBGui, prevNGui, prevDGui, prevTGui}) do
		if guiObject then pcall(function() guiObject:Destroy() end) end
	end
	if prevModel then pcall(function() prevModel:Destroy() end); prevModel = nil end
	if previewOutlineModel then pcall(function() previewOutlineModel:Destroy() end); previewOutlineModel = nil end
	for player in pairs(espObjects) do
		pcall(function() RemoveESP(player) end)
	end
	for _, pool in pairs(drawPools) do
		if type(pool) == "table" then
			for _, key in ipairs({"nickHP", "nickHPChip", "nickHPChipShadow", "nickHPChipHi", "nick", "dist", "tool", "state", "rig", "arrow", "tracer", "headDot", "skelHead", "hbar_bg", "hbar_fill", "hbar_shadow", "hbar_text", "box2d", "box2dOutline", "box2dOutlineInner", "box2dFill"}) do
				local inst = pool[key]
				if typeof(inst) == "Instance" then pcall(function() inst:Destroy() end) end
			end
			for _, item in pairs(pool) do
				if typeof(item) == "Instance" then
					pcall(function() item:Destroy() end)
				elseif type(item) == "table" then
					for _, inst in pairs(item) do
						if typeof(inst) == "Instance" then pcall(function() inst:Destroy() end) end
					end
				end
			end
		end
	end
	table.clear(drawPools)
	if modelPools then
		for _, pool in pairs(modelPools) do
			if type(pool) == "table" then
				for _, item in pairs(pool) do
					if typeof(item) == "Instance" then
						pcall(function() item:Destroy() end)
					elseif type(item) == "table" then
						for _, inst in pairs(item) do
							if typeof(inst) == "Instance" then pcall(function() inst:Destroy() end) end
						end
					end
				end
			end
		end
	end
	table.clear(modelPools)
	for model, data in pairs(entityData) do
		if type(data) == "table" then
			for _, key in ipairs({"hl", "matHl"}) do
				if data[key] then pcall(function() data[key]:Destroy() end); data[key] = nil end
			end
			if type(data.matAdorn) == "table" then
				for _, adornment in pairs(data.matAdorn) do pcall(function() adornment:Destroy() end) end
				data.matAdorn = nil
			end
		end
	end
	table.clear(entityData)
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("BasePart") and obj:GetAttribute("OrigMaterial") ~= nil then
			pcall(function()
				local materialName = obj:GetAttribute("OrigMaterial")
				local originalColor = obj:GetAttribute("OrigColor")
				local originalTransparency = obj:GetAttribute("OrigTransp")
				obj.Material = Enum.Material[materialName] or obj.Material
				if typeof(originalColor) == "Color3" then obj.Color = originalColor end
				if originalTransparency ~= nil then obj.Transparency = originalTransparency end
				obj:SetAttribute("OrigMaterial", nil)
				obj:SetAttribute("OrigColor", nil)
				obj:SetAttribute("OrigTransp", nil)
			end)
		end
		if obj.Name == "InksenseMatXray" or obj.Name == "InksenseMatChams" or obj.Name == "InksensePlayerHighlight" or obj.Name == "InksenseGuardHighlight" then
			pcall(function() obj:Destroy() end)
		end
	end
	for _, pData in ipairs(Local3DParticles) do
		if pData.Obj then pcall(function() pData.Obj:Destroy() end) end
	end
	Local3DParticles = {}
	local weatherFolder = workspace:FindFirstChild("Inksense3DClientWeather")
	if weatherFolder then pcall(function() weatherFolder:Destroy() end) end
	Local3DWeatherFolder = nil
	for obj, state in pairs(SavedWorldStates) do
		if obj and obj.Parent and state then
			pcall(function() obj.Color = state.Color; obj.Material = state.Material end)
		end
	end
	SavedWorldStates = {}
	for atmosphere, snap in pairs(StashedAtmospheres) do
		if atmosphere and atmosphere.Parent and snap then
			pcall(function()
				atmosphere.Density = snap.Density
				atmosphere.Haze = snap.Haze
				atmosphere.Glare = snap.Glare
				atmosphere.Offset = snap.Offset
				atmosphere.Color = snap.Color
				atmosphere.Decay = snap.Decay
			end)
		end
	end
	StashedAtmospheres = {}
	pcall(function() UpdateEverywhereFog() end)
	pcall(function() UpdateColorCorrection() end)
	if VignetteGui then pcall(function() VignetteGui:Destroy() end); VignetteGui = nil end
	local namedAtmosphere = Lighting:FindFirstChild("InksenseEverywhereAtmosphere")
	if namedAtmosphere then pcall(function() namedAtmosphere:Destroy() end) end
	if OriginalAtmosphere and OriginalAtmosphere.Parent and OriginalAtmosphereData then
		pcall(function()
			OriginalAtmosphere.Density = OriginalAtmosphereData.Density
			OriginalAtmosphere.Haze = OriginalAtmosphereData.Haze
			OriginalAtmosphere.Color = OriginalAtmosphereData.Color
			OriginalAtmosphere.Decay = OriginalAtmosphereData.Decay
			OriginalAtmosphere.Glare = OriginalAtmosphereData.Glare
			OriginalAtmosphere.Offset = OriginalAtmosphereData.Offset
		end)
	end
	pcall(function()
		Lighting.Ambient = OriginalLightingSettings.Ambient
		Lighting.OutdoorAmbient = OriginalLightingSettings.OutdoorAmbient
		Lighting.ClockTime = OriginalLightingSettings.ClockTime
		Lighting.ColorShift_Top = OriginalLightingSettings.ColorShift_Top
		Lighting.FogStart = OriginalLightingSettings.FogStart
		Lighting.FogEnd = OriginalLightingSettings.FogEnd
		Lighting.FogColor = OriginalLightingSettings.FogColor
	end)
	local colorCorrection = Lighting:FindFirstChild("InksenseWorldColorCorrection")
	if colorCorrection then pcall(function() colorCorrection:Destroy() end) end
	local camera = workspace.CurrentCamera or OriginalCamera
	if camera then
		pcall(function() camera.FieldOfView = OriginalCameraSettings.FieldOfView end)
		pcall(function() camera.CameraType = OriginalCameraSettings.CameraType end)
	end
	pcall(function() LocalPlayer.DevCameraOcclusionMode = OriginalCameraSettings.DevCameraOcclusionMode end)
	pcall(function() LocalPlayer.CameraMaxZoomDistance = OriginalCameraSettings.CameraMaxZoomDistance end)
	if espGui then pcall(function() espGui:Destroy() end) end
	if env._InksenseESP == espGui then env._InksenseESP = nil end
	if Window and Window.Gui then pcall(function() Window.Gui:Destroy() end) end
	if env._InksenseUI then pcall(function() env._InksenseUI:Destroy() end); env._InksenseUI = nil end
	env._InksenseUnload = nil
	if showNotification ~= false then
		pcall(function() Window:ShowUnloadNotification(toastParent) end)
	end
end
env._InksenseUnload = function(showNotification)
	if PerformFullUnload then PerformFullUnload(showNotification) end
end
end
RunRest()
