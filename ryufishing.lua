--[[
	Ryu's Fishing - macOS Hub
	Responsive Layout + Cutscene & VFX Control
	Blatant (Fallen Staff) + Equip Fastest Rod + Auto Buy All Weather
	Toggle Keybind Default: RightShift (atau klik tombol Dock macOS saat diminimize)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

--// Safe Parent (CoreGui for executors, fallback to PlayerGui)
local function getGuiParent()
	local ok, res = pcall(function()
		if gethui then return gethui() end
		return CoreGui
	end)
	if ok and res then return res end
	return PlayerGui
end

--// Clean up previous instance
local GUI_NAME = "RyusFishing_macOS_Hub"
for _, parent in ipairs({getGuiParent(), PlayerGui}) do
	local old = parent:FindFirstChild(GUI_NAME)
	if old then old:Destroy() end
end

--// Safe Module & Remote Loaders
local Packages = ReplicatedStorage:WaitForChild("Packages", 10)
local Net = nil
pcall(function()
	if Packages and Packages:FindFirstChild("Net") then
		Net = require(Packages.Net)
	end
end)

local function getRemote(kind, name)
	if Net then
		local ok, rem = pcall(function()
			if kind == "RE" then return Net:RemoteEvent(name)
			elseif kind == "RF" then return Net:RemoteFunction(name)
			elseif kind == "URE" then return Net:UnreliableRemoteEvent(name) end
		end)
		if ok and rem then return rem end
	end
	local prefix = kind .. "/" .. name
	local idx = Packages and Packages:FindFirstChild("_Index")
	if idx then
		local netFolder = idx:FindFirstChild("sleitnick_net@0.2.0")
		if netFolder and netFolder:FindFirstChild("net") then
			return netFolder.net:FindFirstChild(prefix)
		end
	end
	return nil
end

local function fireRE(name, ...)
	local r = getRemote("RE", name)
	if r then
		local args = {...}
		return pcall(function() r:FireServer(table.unpack(args)) end)
	end
	return false, "RemoteEvent not found: " .. name
end

local function invokeRF(name, ...)
	local r = getRemote("RF", name)
	if r then
		local args = {...}
		return pcall(function() return r:InvokeServer(table.unpack(args)) end)
	end
	return false, "RemoteFunction not found: " .. name
end

--// Safe Game Modules
local ReplionData = nil
local ReplionEvents = nil
pcall(function()
	local Replion = require(Packages.Replion)
	ReplionData = Replion.Client:WaitReplion("Data", 5)
	ReplionEvents = Replion.Client:WaitReplion("Events", 5)
end)

local FishingController = nil
pcall(function()
	FishingController = require(ReplicatedStorage.Controllers.FishingController)
end)

local CutsceneController = nil
pcall(function()
	CutsceneController = require(ReplicatedStorage.Controllers.CutsceneController)
end)
local OriginalCutscenePlay = CutsceneController and CutsceneController.Play or nil

local VFXController = nil
pcall(function()
	VFXController = require(ReplicatedStorage.Controllers.VFXController)
end)
local OriginalRenderAtPoint = VFXController and VFXController.RenderAtPoint or nil
local OriginalRenderInstance = VFXController and VFXController.RenderInstance or nil

local EffectsModule = nil
pcall(function()
	EffectsModule = require(ReplicatedStorage.Shared.Effects)
end)
local OriginalTextEffect = EffectsModule and EffectsModule.TextEffect or nil

local ItemUtility = nil
pcall(function()
	ItemUtility = require(ReplicatedStorage.Shared.ItemUtility)
end)

local Constants = nil
pcall(function()
	Constants = require(ReplicatedStorage.Shared.Constants)
end)

--// Device Detection & Responsive Sizing
local function getDeviceProfile()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if vp.X < 680 or vp.Y < 440 or (isTouch and vp.X < 860) then
		return "Mobile", vp
	elseif vp.X < 1050 then
		return "Tablet", vp
	else
		return "Desktop", vp
	end
end

--// State & Config (Default tuned for Fallen Staff: ClickPower 0.18, ReelMultiplier 1.2)
local State = {
	Running = true,
	Minimized = false,
	Visible = true,
	ToggleKey = Enum.KeyCode.RightShift,
	Theme = "Dark",
	CurrentTab = "Dashboard",
	ManualScale = 1.0,

	-- Fishing (Fallen Staff Balanced Defaults)
	NativeAutoFish = false,
	FastAutoFish = false,
	Blatant = false,
	BlatantThreads = 1,
	InstantCatch = false,
	CastDelay = 0.35,
	CatchDelay = 0.45,
	LoopCooldown = 0.20,
	ChargePower = 1,
	FishingRadar = false,
	AutoSell = false,
	AutoSellInterval = 15,
	WalkOnWater = false,
	InfiniteOxygen = false,
	DeleteCutscene = false,
	DeleteVFX = false,

	-- Weather
	AutoBuyWeather = false,
	AutoBuyAllWeather = false,
	SelectedWeather = "Storm",

	-- Player
	WalkSpeed = 16,
	JumpPower = 50,
	InfJump = false,
	Noclip = false,
	Fly = false,
	FlySpeed = 60,
	Fullbright = false,
	AntiAFK = true,
	FOV = 70,

	-- Stats
	SessionCaught = 0,
	LastFish = "Belum ada",
}

local Connections = {}
local function addConn(c)
	table.insert(Connections, c)
	return c
end

--// Themes (macOS Sonoma / Sequoia Palettes)
local Themes = {
	Dark = {
		WindowBg = Color3.fromRGB(28, 28, 32),
		SidebarBg = Color3.fromRGB(22, 22, 26),
		CardBg = Color3.fromRGB(38, 38, 44),
		Border = Color3.fromRGB(62, 62, 70),
		TextPrimary = Color3.fromRGB(245, 245, 247),
		TextSecondary = Color3.fromRGB(160, 160, 170),
		Accent = Color3.fromRGB(10, 132, 255),
		Green = Color3.fromRGB(48, 209, 88),
		Red = Color3.fromRGB(255, 69, 58),
		Yellow = Color3.fromRGB(255, 214, 10),
		InputBg = Color3.fromRGB(20, 20, 24),
		ToggleOff = Color3.fromRGB(72, 72, 80),
	}
}
local T = Themes[State.Theme]

--// UI Helper Constructors
local function create(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	if parent then inst.Parent = parent end
	return inst
end

local function addCorner(parent, radius)
	return create("UICorner", {CornerRadius = UDim.new(0, radius or 10)}, parent)
end

local function addStroke(parent, color, thickness, transparency)
	return create("UIStroke", {
		Color = color or T.Border,
		Thickness = thickness or 1,
		Transparency = transparency or 0.35,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	}, parent)
end

local function tween(obj, props, dur)
	local tw = TweenService:Create(obj, TweenInfo.new(dur or 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

--// Main ScreenGui
local ScreenGui = create("ScreenGui", {
	Name = GUI_NAME,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	IgnoreGuiInset = true
}, getGuiParent())

--// Toast Notification System (macOS Banner Style)
local ToastContainer = create("Frame", {
	Name = "ToastContainer",
	Size = UDim2.new(0, 290, 1, -40),
	Position = UDim2.new(1, -304, 0, 20),
	BackgroundTransparency = 1,
	ZIndex = 100
}, ScreenGui)
create("UIListLayout", {
	SortOrder = Enum.SortOrder.LayoutOrder,
	VerticalAlignment = Enum.VerticalAlignment.Top,
	Padding = UDim.new(0, 8)
}, ToastContainer)

local function notify(title, msg, kind)
	local accent = T.Accent
	if kind == "success" then accent = T.Green
	elseif kind == "error" then accent = T.Red
	elseif kind == "warn" then accent = T.Yellow end

	local toast = create("Frame", {
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundColor3 = T.CardBg,
		BackgroundTransparency = 0.08,
		ClipsDescendants = true,
		ZIndex = 101
	}, ToastContainer)
	addCorner(toast, 12)
	addStroke(toast, T.Border, 1, 0.2)

	local bar = create("Frame", {
		Size = UDim2.new(0, 4, 1, -16),
		Position = UDim2.new(0, 8, 0, 8),
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		ZIndex = 102
	}, toast)
	addCorner(bar, 4)

	create("TextLabel", {
		Size = UDim2.new(1, -26, 0, 18),
		Position = UDim2.new(0, 18, 0, 7),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = title,
		TextColor3 = T.TextPrimary,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 102
	}, toast)

	create("TextLabel", {
		Size = UDim2.new(1, -26, 0, 20),
		Position = UDim2.new(0, 18, 0, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = msg,
		TextColor3 = T.TextSecondary,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 102
	}, toast)

	task.delay(3.0, function()
		if toast and toast.Parent then
			tween(toast, {BackgroundTransparency = 1}, 0.25)
			task.wait(0.26)
			if toast then toast:Destroy() end
		end
	end)
end

--// Main macOS Window (Responsive Anchor Center)
local MainWindow = create("Frame", {
	Name = "MacWindow",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.new(0, 760, 0, 500),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	BackgroundColor3 = T.WindowBg,
	BackgroundTransparency = 0.04,
	ClipsDescendants = true
}, ScreenGui)
addCorner(MainWindow, 14)
addStroke(MainWindow, T.Border, 1, 0.25)

local WindowScale = create("UIScale", {Scale = 1}, MainWindow)

--// Minimized Floating macOS Dock Pill
local DockPill = create("TextButton", {
	Name = "DockPill",
	AnchorPoint = Vector2.new(0.5, 1),
	Size = UDim2.new(0, 180, 0, 36),
	Position = UDim2.new(0.5, 0, 1, -14),
	BackgroundColor3 = T.SidebarBg,
	BackgroundTransparency = 0.08,
	Text = "Ryu's Fishing",
	Font = Enum.Font.GothamBold,
	TextColor3 = T.TextPrimary,
	TextSize = 12,
	Visible = false,
	AutoButtonColor = false,
	ZIndex = 90
}, ScreenGui)
addCorner(DockPill, 18)
addStroke(DockPill, T.Border, 1, 0.2)

--// Sidebar (Left Pane)
local SidebarWidth = 195
local Sidebar = create("Frame", {
	Name = "Sidebar",
	Size = UDim2.new(0, SidebarWidth, 1, 0),
	BackgroundColor3 = T.SidebarBg,
	BackgroundTransparency = 0.02,
	BorderSizePixel = 0
}, MainWindow)

create("Frame", {
	Size = UDim2.new(0, 1, 1, 0),
	Position = UDim2.new(1, -1, 0, 0),
	BackgroundColor3 = T.Border,
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0
}, Sidebar)

local TrafficBar = create("Frame", {
	Name = "TrafficBar",
	Size = UDim2.new(1, 0, 0, 42),
	BackgroundTransparency = 1
}, Sidebar)

local function makeTrafficDot(xPos, color, hoverText, callback)
	local btn = create("TextButton", {
		Size = UDim2.new(0, 13, 0, 13),
		Position = UDim2.new(0, xPos, 0.5, -6),
		BackgroundColor3 = color,
		Text = "",
		AutoButtonColor = false
	}, TrafficBar)
	addCorner(btn, 7)
	btn.MouseEnter:Connect(function() btn.Text = hoverText; btn.TextSize = 9; btn.Font = Enum.Font.GothamBold; btn.TextColor3 = Color3.fromRGB(40,40,40) end)
	btn.MouseLeave:Connect(function() btn.Text = "" end)
	btn.MouseButton1Click:Connect(callback)
	return btn
end

local isMaximized = false
local normalWindowSize = UDim2.new(0, 760, 0, 500)
local savedPos = MainWindow.Position

makeTrafficDot(14, Color3.fromRGB(255, 95, 86), "×", function()
	State.Running = false
	for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
	ScreenGui:Destroy()
end)

makeTrafficDot(34, Color3.fromRGB(255, 189, 46), "−", function()
	State.Minimized = true
	MainWindow.Visible = false
	DockPill.Visible = true
end)

makeTrafficDot(54, Color3.fromRGB(39, 201, 63), "+", function()
	isMaximized = not isMaximized
	if isMaximized then
		savedPos = MainWindow.Position
		tween(MainWindow, {Size = UDim2.new(0.94, 0, 0.90, 0), Position = UDim2.new(0.5, 0, 0.5, 0)}, 0.22)
	else
		tween(MainWindow, {Size = normalWindowSize, Position = savedPos}, 0.22)
	end
end)

local HubLabel = create("TextLabel", {
	Size = UDim2.new(1, -78, 1, 0),
	Position = UDim2.new(0, 74, 0, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "Ryu's Hub",
	TextColor3 = T.TextSecondary,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd
}, TrafficBar)

local SidebarNav = create("ScrollingFrame", {
	Size = UDim2.new(1, -14, 1, -86),
	Position = UDim2.new(0, 7, 0, 44),
	BackgroundTransparency = 1,
	ScrollBarThickness = 2,
	ScrollBarImageColor3 = T.Border,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y
}, Sidebar)
create("UIListLayout", {
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 3)
}, SidebarNav)

local SidebarFooter = create("Frame", {
	Size = UDim2.new(1, -14, 0, 34),
	Position = UDim2.new(0, 7, 1, -40),
	BackgroundColor3 = T.CardBg,
	BackgroundTransparency = 0.25
}, Sidebar)
addCorner(SidebarFooter, 8)
create("TextLabel", {
	Size = UDim2.new(1, -14, 1, 0),
	Position = UDim2.new(0, 8, 0, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	Text = LocalPlayer.DisplayName,
	TextColor3 = T.TextPrimary,
	TextSize = 11,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd
}, SidebarFooter)

--// Right Content Area
local RightPane = create("Frame", {
	Name = "RightPane",
	Size = UDim2.new(1, -SidebarWidth, 1, 0),
	Position = UDim2.new(0, SidebarWidth, 0, 0),
	BackgroundTransparency = 1
}, MainWindow)

local TopToolbar = create("Frame", {
	Name = "TopToolbar",
	Size = UDim2.new(1, 0, 0, 46),
	BackgroundTransparency = 1
}, RightPane)

create("Frame", {
	Size = UDim2.new(1, 0, 0, 1),
	Position = UDim2.new(0, 0, 1, -1),
	BackgroundColor3 = T.Border,
	BackgroundTransparency = 0.4,
	BorderSizePixel = 0
}, TopToolbar)

local PageTitle = create("TextLabel", {
	Size = UDim2.new(0.52, 0, 1, 0),
	Position = UDim2.new(0, 16, 0, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "Dashboard",
	TextColor3 = T.TextPrimary,
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd
}, TopToolbar)

local StatusPill = create("TextLabel", {
	Size = UDim2.new(0.42, -14, 0, 26),
	Position = UDim2.new(0.58, 0, 0.5, -13),
	BackgroundColor3 = T.CardBg,
	Font = Enum.Font.GothamMedium,
	Text = "Memuat...",
	TextColor3 = T.TextSecondary,
	TextSize = 11,
	TextTruncate = Enum.TextTruncate.AtEnd
}, TopToolbar)
addCorner(StatusPill, 13)
addStroke(StatusPill, T.Border, 1, 0.4)

--// Responsive Layout Updater (Desktop / Tablet / Mobile)
local function applyResponsiveLayout()
	local profile, vp = getDeviceProfile()
	local targetW, targetH, sbW, scaleFactor

	if profile == "Mobile" then
		sbW = 132
		targetW = math.clamp(vp.X - 24, 420, 620)
		targetH = math.clamp(vp.Y - 28, 300, 410)
		scaleFactor = math.clamp(math.min(vp.X / 580, vp.Y / 390), 0.72, 0.96)
		DockPill.Position = UDim2.new(0.5, 0, 0, 50)
		DockPill.AnchorPoint = Vector2.new(0.5, 0)
		ToastContainer.Size = UDim2.new(0, 230, 1, -30)
		ToastContainer.Position = UDim2.new(1, -240, 0, 14)
	elseif profile == "Tablet" then
		sbW = 165
		targetW = math.clamp(vp.X * 0.86, 560, 700)
		targetH = math.clamp(vp.Y * 0.84, 380, 470)
		scaleFactor = 0.95
		DockPill.Position = UDim2.new(0.5, 0, 1, -14)
		DockPill.AnchorPoint = Vector2.new(0.5, 1)
	else
		sbW = 195
		targetW = math.min(760, vp.X - 60)
		targetH = math.min(500, vp.Y - 60)
		scaleFactor = 1.0
		DockPill.Position = UDim2.new(0.5, 0, 1, -14)
		DockPill.AnchorPoint = Vector2.new(0.5, 1)
	end

	normalWindowSize = UDim2.new(0, targetW, 0, targetH)
	if not isMaximized then
		MainWindow.Size = normalWindowSize
	end
	SidebarWidth = sbW
	Sidebar.Size = UDim2.new(0, sbW, 1, 0)
	RightPane.Size = UDim2.new(1, -sbW, 1, 0)
	RightPane.Position = UDim2.new(0, sbW, 0, 0)
	WindowScale.Scale = scaleFactor * State.ManualScale
	HubLabel.Text = (profile == "Mobile") and "Ryu" or "Ryu's Hub"
end

applyResponsiveLayout()
if workspace.CurrentCamera then
	addConn(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyResponsiveLayout))
end

DockPill.MouseButton1Click:Connect(function()
	State.Minimized = false
	DockPill.Visible = false
	MainWindow.Visible = true
	MainWindow.Size = UDim2.new(0, normalWindowSize.X.Offset, 0, 40)
	tween(MainWindow, {Size = isMaximized and UDim2.new(0.94, 0, 0.90, 0) or normalWindowSize}, 0.22)
end)

--// Dragging Logic (TrafficBar & TopToolbar)
do
	local dragging, dragStart, startPos = false, nil, nil
	local function beginDrag(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = MainWindow.Position
		end
	end
	TrafficBar.InputBegan:Connect(beginDrag)
	TopToolbar.InputBegan:Connect(beginDrag)
	addConn(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			MainWindow.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
	addConn(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end

--// Pages Container
local PagesContainer = create("Frame", {
	Size = UDim2.new(1, 0, 1, -46),
	Position = UDim2.new(0, 0, 0, 46),
	BackgroundTransparency = 1
}, RightPane)

local Tabs = {}
local NavButtons = {}

local function switchTab(tabId, displayTitle)
	State.CurrentTab = tabId
	PageTitle.Text = displayTitle or tabId
	for id, page in pairs(Tabs) do
		page.Visible = (id == tabId)
	end
	for id, btn in pairs(NavButtons) do
		if id == tabId then
			tween(btn, {BackgroundColor3 = T.Accent, BackgroundTransparency = 0.15}, 0.15)
			btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		else
			tween(btn, {BackgroundColor3 = T.SidebarBg, BackgroundTransparency = 1}, 0.15)
			btn.TextColor3 = T.TextSecondary
		end
	end
end

local function addSectionHeader(text)
	create("TextLabel", {
		Size = UDim2.new(1, -6, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = "  " .. string.upper(text),
		TextColor3 = T.TextSecondary,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left
	}, SidebarNav)
end

local function createTab(id, label)
	local btn = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = T.SidebarBg,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = "  " .. label,
		TextColor3 = T.TextSecondary,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AutoButtonColor = false
	}, SidebarNav)
	addCorner(btn, 8)
	NavButtons[id] = btn

	local page = create("ScrollingFrame", {
		Name = id .. "_Page",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = T.Border,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false
	}, PagesContainer)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 16),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14)
	}, page)
	create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 9)
	}, page)

	Tabs[id] = page
	btn.MouseButton1Click:Connect(function() switchTab(id, label) end)
	return page
end

--// macOS Component Builders
local function addGroupTitle(page, title)
	return create("TextLabel", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = title,
		TextColor3 = T.TextSecondary,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left
	}, page)
end

local function addCard(page, height)
	local card = create("Frame", {
		Size = UDim2.new(1, 0, 0, height or 46),
		BackgroundColor3 = T.CardBg,
		BorderSizePixel = 0
	}, page)
	addCorner(card, 10)
	addStroke(card, T.Border, 1, 0.4)
	return card
end

local function addToggle(page, title, subtitle, defaultVal, callback)
	local val = defaultVal or false
	local card = addCard(page, subtitle and 54 or 44)

	create("TextLabel", {
		Size = UDim2.new(1, -74, 0, 20),
		Position = UDim2.new(0, 14, 0, subtitle and 8 or 12),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = title,
		TextColor3 = T.TextPrimary,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd
	}, card)

	if subtitle then
		create("TextLabel", {
			Size = UDim2.new(1, -74, 0, 16),
			Position = UDim2.new(0, 14, 0, 28),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			Text = subtitle,
			TextColor3 = T.TextSecondary,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd
		}, card)
	end

	local switch = create("TextButton", {
		Size = UDim2.new(0, 44, 0, 24),
		Position = UDim2.new(1, -56, 0.5, -12),
		BackgroundColor3 = val and T.Green or T.ToggleOff,
		Text = "",
		AutoButtonColor = false
	}, card)
	addCorner(switch, 12)

	local knob = create("Frame", {
		Size = UDim2.new(0, 20, 0, 20),
		Position = val and UDim2.new(1, -22, 0.5, -10) or UDim2.new(0, 2, 0.5, -10),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0
	}, switch)
	addCorner(knob, 10)

	local function setVal(newVal, silent)
		val = newVal
		tween(switch, {BackgroundColor3 = val and T.Green or T.ToggleOff}, 0.16)
		tween(knob, {Position = val and UDim2.new(1, -22, 0.5, -10) or UDim2.new(0, 2, 0.5, -10)}, 0.16)
		if not silent and callback then task.spawn(callback, val) end
	end

	switch.MouseButton1Click:Connect(function() setVal(not val) end)
	return {Set = setVal, Get = function() return val end}
end

local function addButton(page, title, btnText, accentColor, callback)
	local card = addCard(page, 44)
	create("TextLabel", {
		Size = UDim2.new(1, -130, 1, 0),
		Position = UDim2.new(0, 14, 0, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = title,
		TextColor3 = T.TextPrimary,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd
	}, card)

	local btn = create("TextButton", {
		Size = UDim2.new(0, 108, 0, 28),
		Position = UDim2.new(1, -120, 0.5, -14),
		BackgroundColor3 = accentColor or T.Accent,
		Font = Enum.Font.GothamBold,
		Text = btnText or "Jalankan",
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextSize = 11,
		AutoButtonColor = false
	}, card)
	addCorner(btn, 7)
	btn.MouseButton1Click:Connect(function()
		tween(btn, {BackgroundTransparency = 0.25}, 0.08)
		task.delay(0.1, function() tween(btn, {BackgroundTransparency = 0}, 0.12) end)
		if callback then task.spawn(callback) end
	end)
	return btn
end

local function addSlider(page, title, minVal, maxVal, defaultVal, step, callback)
	local val = defaultVal or minVal
	local card = addCard(page, 56)

	create("TextLabel", {
		Size = UDim2.new(0.72, 0, 0, 20),
		Position = UDim2.new(0, 14, 0, 7),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = title,
		TextColor3 = T.TextPrimary,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd
	}, card)

	local valLbl = create("TextLabel", {
		Size = UDim2.new(0.28, -14, 0, 20),
		Position = UDim2.new(0.72, 0, 0, 7),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = tostring(val),
		TextColor3 = T.Accent,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right
	}, card)

	local track = create("Frame", {
		Size = UDim2.new(1, -28, 0, 6),
		Position = UDim2.new(0, 14, 0, 36),
		BackgroundColor3 = T.ToggleOff,
		BorderSizePixel = 0
	}, card)
	addCorner(track, 3)

	local pct = math.clamp((val - minVal) / (maxVal - minVal), 0, 1)
	local fill = create("Frame", {
		Size = UDim2.new(pct, 0, 1, 0),
		BackgroundColor3 = T.Accent,
		BorderSizePixel = 0
	}, track)
	addCorner(fill, 3)

	local knob = create("Frame", {
		Size = UDim2.new(0, 14, 0, 14),
		Position = UDim2.new(pct, -7, 0.5, -7),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0
	}, track)
	addCorner(knob, 7)

	local sliding = false
	local function setVisual(newVal, silent)
		local s = step or 1
		local snapped = math.floor(newVal / s + 0.5) * s
		snapped = math.clamp(tonumber(string.format("%.2f", snapped)), minVal, maxVal)
		val = snapped
		local p = (val - minVal) / (maxVal - minVal)
		fill.Size = UDim2.new(p, 0, 1, 0)
		knob.Position = UDim2.new(p, -7, 0.5, -7)
		valLbl.Text = tostring(val)
		if not silent and callback then callback(val) end
	end

	local function updateFromX(x)
		local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		setVisual(minVal + (maxVal - minVal) * rel, false)
	end

	track.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			sliding = true
			updateFromX(inp.Position.X)
		end
	end)
	addConn(UserInputService.InputChanged:Connect(function(inp)
		if sliding and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			updateFromX(inp.Position.X)
		end
	end))
	addConn(UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			sliding = false
		end
	end))

	return {Set = setVisual, Get = function() return val end}
end

local function addInputAction(page, title, placeholder, btnText, callback)
	local card = addCard(page, 48)
	create("TextLabel", {
		Size = UDim2.new(0.34, 0, 1, 0),
		Position = UDim2.new(0, 14, 0, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = title,
		TextColor3 = T.TextPrimary,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd
	}, card)

	local box = create("TextBox", {
		Size = UDim2.new(0.42, 0, 0, 30),
		Position = UDim2.new(0.35, 0, 0.5, -15),
		BackgroundColor3 = T.InputBg,
		Font = Enum.Font.Gotham,
		PlaceholderText = placeholder or "Ketik...",
		PlaceholderColor3 = T.TextSecondary,
		Text = "",
		TextColor3 = T.TextPrimary,
		TextSize = 11,
		ClearTextOnFocus = false
	}, card)
	addCorner(box, 7)
	addStroke(box, T.Border, 1, 0.3)

	local btn = create("TextButton", {
		Size = UDim2.new(0.19, 0, 0, 30),
		Position = UDim2.new(0.79, 0, 0.5, -15),
		BackgroundColor3 = T.Accent,
		Font = Enum.Font.GothamBold,
		Text = btnText or "Kirim",
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextSize = 11,
		AutoButtonColor = false
	}, card)
	addCorner(btn, 7)
	btn.MouseButton1Click:Connect(function()
		if callback then task.spawn(callback, box.Text, box) end
	end)
	return box
end

--// Delete Cutscene Logic
local function applyDeleteCutscene(enabled)
	State.DeleteCutscene = enabled
	if CutsceneController then
		if enabled then
			pcall(function() CutsceneController:Stop() end)
			CutsceneController.Play = function() return end
		elseif OriginalCutscenePlay then
			CutsceneController.Play = OriginalCutscenePlay
		end
	end
	if enabled then
		pcall(function() LocalPlayer:SetAttribute("InCutscene", nil) end)
	end
end

local function destroyCutsceneAssets()
	local count = 0
	pcall(function()
		local cc = ReplicatedStorage:FindFirstChild("Controllers") and ReplicatedStorage.Controllers:FindFirstChild("CutsceneController")
		if cc then
			for _, name in ipairs({"Cutscenes", "Internal"}) do
				local f = cc:FindFirstChild(name)
				if f then f:ClearAllChildren(); count += 1 end
			end
		end
		local cu = ReplicatedStorage:FindFirstChild("Shared") and ReplicatedStorage.Shared:FindFirstChild("CutsceneUtility")
		if cu and cu:FindFirstChild("Data") then
			cu.Data:ClearAllChildren()
			count += 1
		end
	end)
	applyDeleteCutscene(true)
	notify("Delete Cutscene", "Cutscene diblokir & " .. count .. " folder aset dibersihkan!", "success")
end

--// Delete VFX Logic
local function clearCosmeticVFX()
	local cf = workspace:FindFirstChild("CosmeticFolder")
	if cf then cf:ClearAllChildren() end
	local mr = workspace:FindFirstChild("!!! MENU RINGS")
	if mr then
		for _, v in ipairs(mr:GetChildren()) do
			if v:IsA("BasePart") or v:IsA("BillboardGui") then
				v:Destroy()
			end
		end
	end
end

local function applyDeleteVFX(enabled)
	State.DeleteVFX = enabled
	if VFXController then
		if enabled then
			VFXController.RenderAtPoint = function() return end
			VFXController.RenderInstance = function() return end
		else
			if OriginalRenderAtPoint then VFXController.RenderAtPoint = OriginalRenderAtPoint end
			if OriginalRenderInstance then VFXController.RenderInstance = OriginalRenderInstance end
		end
	end
	if EffectsModule then
		if enabled then
			EffectsModule.TextEffect = function() return "" end
		elseif OriginalTextEffect then
			EffectsModule.TextEffect = OriginalTextEffect
		end
	end
	if enabled then clearCosmeticVFX() end
end

local function destroyAllVFXAssets()
	applyDeleteVFX(true)
	local removed = 0
	pcall(function()
		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
				obj.Enabled = false
				removed += 1
			end
		end
		local vc = ReplicatedStorage:FindFirstChild("Controllers") and ReplicatedStorage.Controllers:FindFirstChild("VFXController")
		if vc and vc:FindFirstChild("Effects") then
			vc.Effects:ClearAllChildren()
		end
	end)
	notify("Delete VFX", "VFX diblokir & " .. removed .. " efek partikel dimatikan!", "success")
end

--// Equip Fastest Rod in Bag Logic
local function equipFastestRod()
	if not ReplionData then
		return notify("Error", "Data Replion belum siap!", "error")
	end
	local ok, inv = pcall(function() return ReplionData:GetExpect("Inventory") end)
	if not ok or not inv or not inv["Fishing Rods"] or #inv["Fishing Rods"] == 0 then
		return notify("Inventory", "Tidak ada pancing di dalam tas!", "warn")
	end

	local bestRod = nil
	local bestScore = -math.huge
	local bestName = "Unknown Rod"
	local bestCP = 0
	local bestRM = 1

	for _, rod in ipairs(inv["Fishing Rods"]) do
		if rod.UUID then
			local data = nil
			if ItemUtility then
				pcall(function()
					data = ItemUtility:GetItemData(rod.Id) or ItemUtility:GetItemDataFromItemType("Fishing Rods", rod.Id)
				end)
			end
			local cp = (data and data.ClickPower) or 0
			local rm = (data and data.Modifiers and data.Modifiers.ReelMultiplier) or 1
			local wu = 3
			if data and data.Windup then
				if typeof(data.Windup) == "NumberRange" then
					wu = (data.Windup.Min + data.Windup.Max) / 2
				elseif type(data.Windup) == "number" then
					wu = data.Windup
				end
			end
			local score = (cp * rm * 100) - wu
			if score > bestScore then
				bestScore = score
				bestRod = rod
				bestName = (data and data.Data and data.Data.Name) or tostring(rod.Id)
				bestCP = cp
				bestRM = rm
			end
		end
	end

	if bestRod then
		fireRE("EquipItem", bestRod.UUID, "Fishing Rods")
		notify("Fastest Rod", string.format("Equipped: %s (CP: %.2f | Reel: x%.1f)", bestName, bestCP, bestRM), "success")
	else
		notify("Inventory", "Gagal menemukan pancing valid di tas", "error")
	end
end

--// Create Sidebar Sections & Tabs
addSectionHeader("Utama")
local TabDash = createTab("Dashboard", "Dashboard")
local TabFish = createTab("Fishing", "Auto Fishing")
local TabTeleport = createTab("Teleport", "Teleport")

addSectionHeader("Inventaris & Toko")
local TabInv = createTab("Inventory", "Inventory")
local TabShop = createTab("Shop", "Shop & Weather")
local TabUpgrade = createTab("Upgrade", "Upgrade")

addSectionHeader("Lainnya")
local TabRewards = createTab("Rewards", "Rewards")
local TabPlayer = createTab("Player", "Player")
local TabSettings = createTab("Settings", "Settings")

--// ==========================================
--// 1. DASHBOARD TAB
--// ==========================================
addGroupTitle(TabDash, "RINGKASAN AKUN & SESI")

local StatGrid = create("Frame", {
	Size = UDim2.new(1, 0, 0, 76),
	BackgroundTransparency = 1
}, TabDash)
create("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 8)
}, StatGrid)

local function makeStatBox(label, initVal)
	local f = create("Frame", {
		Size = UDim2.new(0.32, 0, 1, 0),
		BackgroundColor3 = T.CardBg
	}, StatGrid)
	addCorner(f, 10)
	addStroke(f, T.Border, 1, 0.4)
	create("TextLabel", {
		Size = UDim2.new(1, -16, 0, 18),
		Position = UDim2.new(0, 10, 0, 8),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = label,
		TextColor3 = T.TextSecondary,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd
	}, f)
	local v = create("TextLabel", {
		Size = UDim2.new(1, -16, 0, 28),
		Position = UDim2.new(0, 10, 0, 32),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = initVal,
		TextColor3 = T.TextPrimary,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd
	}, f)
	return v
end

local LblCoins = makeStatBox("Koin", "...")
local LblLevel = makeStatBox("Level", "...")
local LblCaught = makeStatBox("Tangkapan", "0")

local LblBagInfo = addCard(TabDash, 42)
local BagText = create("TextLabel", {
	Size = UDim2.new(1, -24, 1, 0),
	Position = UDim2.new(0, 12, 0, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	Text = "Tas: Memuat...  |  Terakhir: Belum ada",
	TextColor3 = T.TextPrimary,
	TextSize = 11,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd
}, LblBagInfo)

addGroupTitle(TabDash, "AKSI CEPAT")
addButton(TabDash, "Equip Rod Tercepat", "Equip", T.Accent, equipFastestRod)

addButton(TabDash, "Sell All", "Jual", T.Green, function()
	local ok = invokeRF("SellAllItems")
	notify("Vendor", ok and "Semua ikan berhasil dijual!" or "Gagal menjual ikan", ok and "success" or "error")
end)

addButton(TabDash, "Klaim Hadiah Login Harian", "Klaim", T.Accent, function()
	local ok = invokeRF("ClaimDailyLogin")
	notify("Daily Login", ok and "Permintaan klaim dikirim!" or "Tidak tersedia / gagal", ok and "success" or "warn")
end)

addButton(TabDash, "Spin Wheel", "Spin", T.Accent, function()
	local ok = invokeRF("RequestSpin")
	if not ok then fireRE("SpinWheel") end
	notify("Spin Wheel", "Permintaan spin dikirim!", "success")
end)

--// ==========================================
--// 2. AUTO FISHING TAB (TUNED FOR FALLEN STAFF)
--// ==========================================
addGroupTitle(TabFish, "MODE MEMANCING OTOMATIS")

addToggle(TabFish, "Blatant", "Timing seimbang untuk Fallen Staff (ClickPower 0.18, ReelMultiplier 1.2)", false, function(v)
	State.Blatant = v
	notify("Blatant", v and "Blatant aktif" or "Blatant nonaktif", v and "success" or "warn")
end)

addToggle(TabFish, "Auto Fish", "Loop berurutan lempar kail, charge, dan selesaikan minigame", false, function(v)
	State.FastAutoFish = v
	notify("Auto Fish", v and "Auto Fish aktif" or "Auto Fish nonaktif", v and "success" or "warn")
end)

addToggle(TabFish, "Native Auto Fish", "Mengaktifkan state AutoFishing bawaan server", false, function(v)
	State.NativeAutoFish = v
	local ok = invokeRF("UpdateAutoFishingState", v)
	notify("Native Auto Fish", v and "Aktif" or "Nonaktif", ok and "success" or "warn")
end)

addToggle(TabFish, "Instant Catch", "Otomatis selesaikan minigame saat ikan menggigit", false, function(v)
	State.InstantCatch = v
end)

addToggle(TabFish, "Delete Cutscene", "Memblokir animasi cutscene saat menangkap ikan langka", false, function(v)
	applyDeleteCutscene(v)
	notify("Cutscene", v and "Delete Cutscene aktif" or "Cutscene normal", v and "success" or "warn")
end)

addToggle(TabFish, "Delete VFX", "Memblokir VFXController dan membersihkan CosmeticFolder", false, function(v)
	applyDeleteVFX(v)
	notify("VFX", v and "Delete VFX aktif" or "VFX normal", v and "success" or "warn")
end)

addButton(TabFish, "Cancel Fishing", "Reset", T.Yellow, function()
	invokeRF("CancelFishingInputs")
	notify("Fishing", "Input pancing di-reset!", "success")
end)

addGroupTitle(TabFish, "PENGATURAN BLATANT")
local SlThreads = addSlider(TabFish, "Thread Blatant", 1, 3, 1, 1, function(v) State.BlatantThreads = v end)
local SlCast = addSlider(TabFish, "Cast Delay (detik)", 0.05, 1.5, 0.35, 0.05, function(v) State.CastDelay = v end)
local SlCatch = addSlider(TabFish, "Catch Delay (detik)", 0.10, 1.5, 0.45, 0.05, function(v) State.CatchDelay = v end)
local SlCool = addSlider(TabFish, "Loop Cooldown (detik)", 0.05, 1.0, 0.20, 0.05, function(v) State.LoopCooldown = v end)
addSlider(TabFish, "Charge Power", 0.1, 1.0, 1.0, 0.1, function(v) State.ChargePower = v end)

addButton(TabFish, "Preset Fallen Staff", "Terapkan", T.Accent, function()
	SlThreads.Set(1, false)
	SlCast.Set(0.35, false)
	SlCatch.Set(0.45, false)
	SlCool.Set(0.20, false)
	notify("Fallen Staff", "Timing optimal diterapkan (1 Thread | 0.35s | 0.45s | 0.20s)", "success")
end)

addToggle(TabFish, "Fishing Radar", "Aktifkan radar ikan melalui UpdateFishingRadar", false, function(v)
	State.FishingRadar = v
	invokeRF("UpdateFishingRadar", v)
end)

addGroupTitle(TabFish, "AUTO SELL & SURVIVAL AIR")
addToggle(TabFish, "Auto Sell Ikan Otomatis", "Otomatis menjual semua ikan secara berkala", false, function(v)
	State.AutoSell = v
end)
addSlider(TabFish, "Interval Auto Sell (detik)", 3, 120, 15, 1, function(v) State.AutoSellInterval = v end)

addToggle(TabFish, "Infinite Oxygen", "Mencegah kehabisan napas saat menyelam", false, function(v)
	State.InfiniteOxygen = v
end)

addToggle(TabFish, "Walk on Water", "Platform transparan di bawah kaki saat di atas air", false, function(v)
	State.WalkOnWater = v
end)

--// ==========================================
--// 3. TELEPORT & ISLANDS TAB
--// ==========================================
addGroupTitle(TabTeleport, "DAFTAR PULAU & AREA (23 LOKASI)")

local IslandList = {
	"Fisherman Island", "Ocean", "Kohana", "Kohana Volcano", "Coral Reefs",
	"Esoteric Depths", "Tropical Grove", "Crater Island", "Lost Isle",
	"Treasure Room", "Sisyphus Statue", "Ancient Jungle", "Sacred Temple",
	"Underground Cellar", "Ancient Ruin", "Classic Island", "Iron Cavern",
	"Iron Cafe", "Underwater City", "Planetary Observatory", "Pirate's Cove",
	"Leviathan Room", "Sewers"
}

local function teleportToCFrame(cf)
	local char = LocalPlayer.Character
	if char and char:FindFirstChild("HumanoidRootPart") then
		char:PivotTo(cf + Vector3.new(0, 5, 0))
		return true
	end
	return false
end

local function findIslandCFrame(name)
	local searchContainers = {
		workspace:FindFirstChild("Locations"),
		workspace:FindFirstChild("Islands"),
		workspace:FindFirstChild("FakeIslands"),
		ReplicatedStorage:FindFirstChild("ReplicatedIslands"),
		workspace
	}
	local lowerName = string.lower(name)
	for _, container in ipairs(searchContainers) do
		if container then
			for _, desc in ipairs(container:GetDescendants()) do
				if string.lower(desc.Name) == lowerName or string.find(string.lower(desc.Name), lowerName, 1, true) then
					if desc:IsA("BasePart") then return desc.CFrame
					elseif desc:IsA("Model") then return desc:GetPivot() end
				end
			end
		end
	end
	return nil
end

addInputAction(TabTeleport, "Cari / Teleport Pulau", "Nama pulau...", "Teleport", function(txt)
	if txt == "" then return end
	local cf = findIslandCFrame(txt)
	if cf and teleportToCFrame(cf) then
		notify("Teleport", "Berhasil pindah ke " .. txt, "success")
	else
		notify("Teleport", "Lokasi '" .. txt .. "' tidak ditemukan", "error")
	end
end)

local IslandGrid = create("Frame", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1
}, TabTeleport)
create("UIGridLayout", {
	CellSize = UDim2.new(0.32, 0, 0, 32),
	CellPadding = UDim2.new(0.02, 0, 0, 7)
}, IslandGrid)

for _, islandName in ipairs(IslandList) do
	local b = create("TextButton", {
		BackgroundColor3 = T.CardBg,
		Font = Enum.Font.GothamMedium,
		Text = islandName,
		TextColor3 = T.TextPrimary,
		TextSize = 10,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AutoButtonColor = false
	}, IslandGrid)
	addCorner(b, 8)
	addStroke(b, T.Border, 1, 0.35)
	b.MouseButton1Click:Connect(function()
		local cf = findIslandCFrame(islandName)
		if cf and teleportToCFrame(cf) then
			notify("Teleport", "Pindah ke " .. islandName, "success")
		else
			notify("Teleport", islandName .. " belum dimuat di map!", "warn")
		end
	end)
end

addGroupTitle(TabTeleport, "TELEPORT PEMAIN")
addInputAction(TabTeleport, "Teleport ke Pemain", "Username / DisplayName...", "Teleport", function(txt)
	local targetName = string.lower(txt)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and (string.find(string.lower(p.Name), targetName, 1, true) or string.find(string.lower(p.DisplayName), targetName, 1, true)) then
			if p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
				teleportToCFrame(p.Character.HumanoidRootPart.CFrame)
				notify("Teleport", "Berpindah ke " .. p.DisplayName, "success")
				return
			end
		end
	end
	notify("Teleport", "Pemain tidak ditemukan", "error")
end)

--// ==========================================
--// 4. INVENTORY & GEAR TAB
--// ==========================================
addGroupTitle(TabInv, "MANAJEMEN PERALATAN & KAPAL")

addButton(TabInv, "Equip Rod Tercepat di Tas", "Equip", T.Green, equipFastestRod)

addButton(TabInv, "Equip Pancing Pertama di Tas", "Equip Rod", T.Accent, function()
	if not ReplionData then return notify("Error", "Data Replion belum siap", "error") end
	local ok, inv = pcall(function() return ReplionData:GetExpect("Inventory") end)
	if ok and inv and inv["Fishing Rods"] then
		for _, rod in ipairs(inv["Fishing Rods"]) do
			if rod.UUID then
				fireRE("EquipItem", rod.UUID, "Fishing Rods")
				notify("Inventory", "Memakai pancing: " .. tostring(rod.Id or rod.UUID), "success")
				return
			end
		end
	end
	notify("Inventory", "Tidak ada pancing ditemukan", "warn")
end)

addButton(TabInv, "Spawn Kapal Pertama yang Dimiliki", "Spawn Boat", T.Accent, function()
	if not ReplionData then return end
	local ok, inv = pcall(function() return ReplionData:GetExpect("Inventory") end)
	if ok and inv and inv["Boats"] then
		for _, boat in ipairs(inv["Boats"]) do
			if boat.Id then
				invokeRF("SpawnBoat", boat.Id)
				notify("Boat", "Memanggil kapal: " .. tostring(boat.Id), "success")
				return
			end
		end
	end
	notify("Boat", "Belum memiliki kapal", "warn")
end)

addButton(TabInv, "Despawn Kapal Aktif", "Despawn", T.Red, function()
	invokeRF("DespawnBoat")
	notify("Boat", "Kapal disimpan kembali", "success")
end)

addButton(TabInv, "Gunakan Semua Potion di Tas", "Minum Potion", T.Green, function()
	if not ReplionData then return end
	local ok, inv = pcall(function() return ReplionData:GetExpect("Inventory") end)
	if ok and inv and inv["Potions"] then
		local used = 0
		for _, pot in ipairs(inv["Potions"]) do
			if pot.UUID then
				invokeRF("ConsumePotion", pot.UUID)
				used += 1
			end
		end
		notify("Potions", "Mencoba memakai " .. used .. " potion!", "success")
	else
		notify("Potions", "Tidak ada potion di tas", "warn")
	end
end)

addButton(TabInv, "Pasang Totem Pertama di Tas", "Spawn Totem", T.Accent, function()
	if not ReplionData then return end
	local ok, inv = pcall(function() return ReplionData:GetExpect("Inventory") end)
	if ok and inv and inv["Totems"] then
		for _, totem in ipairs(inv["Totems"]) do
			if totem.UUID then
				fireRE("SpawnTotem", totem.UUID)
				notify("Totem", "Totem dipasang!", "success")
				return
			end
		end
	end
	notify("Totem", "Tidak ada totem di tas", "warn")
end)

--// ==========================================
--// 5. SHOP & WEATHER TAB (ALL 15 WEATHER EVENTS + AUTO BUY ALL)
--// ==========================================
addGroupTitle(TabShop, "BELI ITEM JARAK JAUH (REMOTE SHOP)")

addInputAction(TabShop, "Beli Pancing (Rod)", "Carbon Rod, Astral Rod...", "Beli Rod", function(txt)
	if txt == "" then return end
	local ok, res = invokeRF("PurchaseFishingRod", txt)
	notify("Rod Shop", ok and ("Berhasil beli " .. txt) or ("Gagal: " .. tostring(res)), ok and "success" or "error")
end)

addInputAction(TabShop, "Beli Umpan (Bait)", "Topwater Bait...", "Beli Bait", function(txt)
	if txt == "" then return end
	local ok, res = invokeRF("PurchaseBait", txt)
	notify("Bait Shop", ok and ("Berhasil beli " .. txt) or ("Gagal: " .. tostring(res)), ok and "success" or "error")
end)

addInputAction(TabShop, "Beli Kapal (Boat)", "Speed Boat, Jetski...", "Beli Boat", function(txt)
	if txt == "" then return end
	local ok, res = invokeRF("PurchaseBoat", txt)
	notify("Boat Shop", ok and ("Berhasil beli " .. txt) or ("Gagal: " .. tostring(res)), ok and "success" or "error")
end)

addGroupTitle(TabShop, "CUACA (15 EVENT)")

local WeatherEvents = {
	{Name = "Wind", Price = "10K"},
	{Name = "Snow", Price = "15K"},
	{Name = "Cloudy", Price = "20K"},
	{Name = "Mutated", Price = "25K"},
	{Name = "Storm", Price = "35K"},
	{Name = "Radiant", Price = "45K"},
	{Name = "Present Rain", Price = "50K"},
	{Name = "Sparkling Cove", Price = "60K"},
	{Name = "Worm Hunt", Price = "60K"},
	{Name = "Ghost Shark Hunt", Price = "65K"},
	{Name = "Increased Luck", Price = "75K"},
	{Name = "Treasure Hunt", Price = "75K"},
	{Name = "Megalodon Hunt", Price = "100K"},
	{Name = "Valentines Event", Price = "120K"},
	{Name = "Shark Hunt", Price = "300K"},
}

local function isWeatherActive(name)
	if not ReplionEvents then return false end
	local active = false
	pcall(function()
		if ReplionEvents:Find("Events", name) or ReplionEvents:Find("WeatherMachine", name) then
			active = true
		end
	end)
	return active
end

local function buyAllWeathersOnce(silent)
	local bought = 0
	for _, w in ipairs(WeatherEvents) do
		if not State.Running then break end
		if not isWeatherActive(w.Name) then
			local ok = invokeRF("PurchaseWeatherEvent", w.Name)
			if ok then bought += 1 end
			task.wait(0.25)
		end
	end
	if not silent then
		notify("Weather Machine", "Selesai memproses semua cuaca (" .. bought .. " dibeli)", "success")
	end
end

local WeatherGrid = create("Frame", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1
}, TabShop)
create("UIGridLayout", {
	CellSize = UDim2.new(0.32, 0, 0, 36),
	CellPadding = UDim2.new(0.02, 0, 0, 7)
}, WeatherGrid)

for _, w in ipairs(WeatherEvents) do
	local b = create("TextButton", {
		BackgroundColor3 = T.CardBg,
		Font = Enum.Font.GothamMedium,
		Text = string.format("%s (%s)", w.Name, w.Price),
		TextColor3 = T.TextPrimary,
		TextSize = 10,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AutoButtonColor = false
	}, WeatherGrid)
	addCorner(b, 8)
	addStroke(b, T.Border, 1, 0.35)
	b.MouseButton1Click:Connect(function()
		State.SelectedWeather = w.Name
		local ok, res = invokeRF("PurchaseWeatherEvent", w.Name)
		notify("Weather Machine", ok and ("Cuaca " .. w.Name .. " dibeli!") or ("Gagal: " .. tostring(res)), ok and "success" or "warn")
	end)
end

addToggle(TabShop, "Auto Buy All Weather", "Otomatis membeli semua cuaca yang belum aktif secara bergilir", false, function(v)
	State.AutoBuyAllWeather = v
	notify("Auto Weather", v and "Auto Buy All Weather aktif" or "Auto Buy All Weather nonaktif", v and "success" or "warn")
end)

addButton(TabShop, "Buy All Weather", "Beli Semua", T.Green, function()
	buyAllWeathersOnce(false)
end)

addToggle(TabShop, "Auto Buy Selected Weather", "Otomatis beli ulang cuaca (" .. State.SelectedWeather .. ") jika habis", false, function(v)
	State.AutoBuyWeather = v
	notify("Auto Weather", v and ("Auto Buy: " .. State.SelectedWeather) or "Auto Buy dimatikan", v and "success" or "warn")
end)

addInputAction(TabShop, "Beli Event Cuaca Kustom", "Nama event (mis: Storm)...", "Beli", function(txt)
	if txt == "" then return end
	State.SelectedWeather = txt
	local ok, res = invokeRF("PurchaseWeatherEvent", txt)
	notify("Weather Machine", ok and ("Cuaca " .. txt .. " dibeli!") or ("Gagal: " .. tostring(res)), ok and "success" or "warn")
end)

--// ==========================================
--// 6. UPGRADE, ENCHANT & ATLANTIS TAB
--// ==========================================
addGroupTitle(TabUpgrade, "ENCHANTING ALTAR")
addButton(TabUpgrade, "Aktifkan Altar Enchanting 1", "Aktifkan", T.Accent, function()
	fireRE("ActivateEnchantingAltar")
	notify("Enchant", "Altar 1 diaktifkan!", "success")
end)
addButton(TabUpgrade, "Aktifkan Altar Enchanting 2", "Aktifkan", T.Accent, function()
	fireRE("ActivateSecondEnchantingAltar")
	notify("Enchant", "Altar 2 diaktifkan!", "success")
end)
addButton(TabUpgrade, "Roll Enchant pada Pancing Aktif", "Roll Enchant", T.Green, function()
	fireRE("RollEnchant")
	notify("Enchant", "Roll Enchant dikirim!", "success")
end)
addButton(TabUpgrade, "Buat Transcended Stone", "Craft Stone", T.Accent, function()
	local ok = invokeRF("CreateTranscendedStone")
	notify("Enchant", ok and "Transcended Stone dibuat!" or "Syarat belum terpenuhi", ok and "success" or "warn")
end)

addGroupTitle(TabUpgrade, "ATLANTIS MACHINE & BOUNTY")
addButton(TabUpgrade, "Korbankan Semua Ikan ke Atlantis Machine", "Sacrifice All", T.Red, function()
	local ok = invokeRF("SacrificeAtlantisSellAll")
	notify("Atlantis", ok and "Ikan dikorbankan!" or "Gagal / mesin tidak aktif", ok and "success" or "warn")
end)
addButton(TabUpgrade, "Klaim Bounty Aktif (Claim Bounty)", "Klaim Bounty", T.Green, function()
	local ok = invokeRF("ClaimBounty")
	notify("Bounty", ok and "Bounty diklaim!" or "Bounty belum selesai", ok and "success" or "warn")
end)
addButton(TabUpgrade, "Klaim Quest Megalodon", "Klaim Quest", T.Accent, function()
	local ok = invokeRF("RF_ClaimMegalodonQuest")
	notify("Quest", ok and "Megalodon Quest diklaim!" or "Quest belum siap", ok and "success" or "warn")
end)

--// ==========================================
--// 7. REWARDS & CODES TAB
--// ==========================================
addGroupTitle(TabRewards, "REDEEM KODE PROMO")
addInputAction(TabRewards, "Kode Promo", "Masukkan kode...", "Redeem", function(code, box)
	if code == "" then return end
	local ok, res = invokeRF("RedeemCode", code)
	notify("Redeem Code", ok and ("Kode '" .. code .. "' berhasil!") or ("Gagal: " .. tostring(res)), ok and "success" or "error")
	box.Text = ""
end)

addGroupTitle(TabRewards, "HADIAH GRUP & EVENT")
addButton(TabRewards, "Klaim Hadiah Grup & Like", "Klaim", T.Green, function()
	invokeRF("TryClaimLikeAndGroup")
	fireRE("VerifyGroupReward")
	notify("Rewards", "Permintaan klaim hadiah grup dikirim!", "success")
end)

--// ==========================================
--// 8. PLAYER & VISUALS TAB
--// ==========================================
addGroupTitle(TabPlayer, "PERGERAKAN KARAKTER")
addSlider(TabPlayer, "Kecepatan Jalan (WalkSpeed)", 16, 200, 16, 1, function(v)
	State.WalkSpeed = v
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = v end
end)

addSlider(TabPlayer, "Tinggi Lompatan (JumpPower)", 50, 250, 50, 5, function(v)
	State.JumpPower = v
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.UseJumpPower = true; hum.JumpPower = v end
end)

addToggle(TabPlayer, "Infinite Jump", "Tekan Spasi untuk melompat di udara", false, function(v)
	State.InfJump = v
end)

addToggle(TabPlayer, "Noclip", "Menonaktifkan kolisi karakter secara real-time", false, function(v)
	State.Noclip = v
end)

addToggle(TabPlayer, "Fly", "Terbang menggunakan WASD + Spasi/Shift", false, function(v)
	State.Fly = v
end)
addSlider(TabPlayer, "Fly Speed", 20, 200, 60, 5, function(v) State.FlySpeed = v end)

addGroupTitle(TabPlayer, "CUTSCENE, VFX & ANTI-AFK")
addButton(TabPlayer, "Hapus Permanen Asset Cutscene", "Delete Cutscene", T.Red, destroyCutsceneAssets)
addButton(TabPlayer, "Hapus & Matikan Semua VFX / Partikel", "Delete VFX", T.Red, destroyAllVFXAssets)

addToggle(TabPlayer, "Fullbright", "Menghilangkan kabut dan area gelap", false, function(v)
	State.Fullbright = v
	if v then
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.FogEnd = 100000
		Lighting.GlobalShadows = false
	else
		Lighting.GlobalShadows = true
	end
end)

addToggle(TabPlayer, "Anti-AFK", "Mencegah kick saat idle", true, function(v)
	State.AntiAFK = v
end)

addToggle(TabPlayer, "Disable Shadows", "Mematikan bayangan melalui ChangeSetting", false, function(v)
	fireRE("ChangeSetting", "Disable Shadows", v)
end)

addSlider(TabPlayer, "Field of View", 50, 120, 70, 1, function(v)
	State.FOV = v
	if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = v end
end)

--// ==========================================
--// 9. GUI SETTINGS TAB
--// ==========================================
addGroupTitle(TabSettings, "UKURAN & TAMPILAN MACOS")
addSlider(TabSettings, "Skala Manual GUI (UI Scale)", 0.6, 1.3, 1.0, 0.05, function(v)
	State.ManualScale = v
	applyResponsiveLayout()
end)

addButton(TabSettings, "Sesuaikan Ulang Ukuran ke Device", "Auto-Fit", T.Accent, function()
	State.ManualScale = 1.0
	isMaximized = false
	applyResponsiveLayout()
	MainWindow.Position = UDim2.new(0.5, 0, 0.5, 0)
	local prof = getDeviceProfile()
	notify("Layout", "Ukuran disesuaikan untuk device: " .. prof, "success")
end)

addButton(TabSettings, "Tutup & Hapus GUI (Unload)", "Unload GUI", T.Red, function()
	State.Running = false
	for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
	ScreenGui:Destroy()
end)

--// ==========================================
--// RUNTIME LOOPS & EVENT LISTENERS
--// ==========================================

-- Keybind Toggle (RightShift)
addConn(UserInputService.InputBegan:Connect(function(input, gp)
	if not gp and input.KeyCode == State.ToggleKey then
		State.Visible = not State.Visible
		MainWindow.Visible = State.Visible and not State.Minimized
		DockPill.Visible = State.Visible and State.Minimized
	end
end))

-- Anti-AFK
addConn(LocalPlayer.Idled:Connect(function()
	if State.AntiAFK and State.Running then
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end
end))

-- Cutscene Blocker Attribute Watcher
addConn(LocalPlayer:GetAttributeChangedSignal("InCutscene"):Connect(function()
	if State.DeleteCutscene and LocalPlayer:GetAttribute("InCutscene") then
		pcall(function()
			if CutsceneController then CutsceneController:Stop() end
			LocalPlayer:SetAttribute("InCutscene", nil)
		end)
	end
end))

pcall(function()
	local repCutscene = getRemote("RE", "ReplicateCutscene")
	if repCutscene then
		addConn(repCutscene.OnClientEvent:Connect(function()
			if State.DeleteCutscene then
				task.defer(function()
					pcall(function()
						if CutsceneController then CutsceneController:Stop() end
						LocalPlayer:SetAttribute("InCutscene", nil)
					end)
				end)
			end
		end))
	end
end)

-- VFX CosmeticFolder Auto-Cleaner
pcall(function()
	local cf = workspace:FindFirstChild("CosmeticFolder")
	if cf then
		addConn(cf.ChildAdded:Connect(function(child)
			if State.DeleteVFX then
				task.defer(function() pcall(function() child:Destroy() end) end)
			end
		end))
	end
end)

-- Infinite Jump
addConn(UserInputService.JumpRequest:Connect(function()
	if State.InfJump and State.Running then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end))

-- WalkSpeed, Noclip, WalkOnWater Loop
local WaterPlatform = nil
addConn(RunService.Stepped:Connect(function()
	if not State.Running then return end
	local char = LocalPlayer.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")

	if hum then
		if State.WalkSpeed ~= 16 then hum.WalkSpeed = State.WalkSpeed end
		if State.JumpPower ~= 50 then hum.UseJumpPower = true; hum.JumpPower = State.JumpPower end
	end

	if State.Noclip then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then part.CanCollide = false end
		end
	end

	if State.WalkOnWater and hrp then
		if not WaterPlatform or not WaterPlatform.Parent then
			WaterPlatform = create("Part", {
				Name = "MacOS_WaterWalk",
				Size = Vector3.new(12, 1, 12),
				Anchored = true,
				Transparency = 0.85,
				Material = Enum.Material.Glass,
				Color = T.Accent
			}, workspace)
		end
		WaterPlatform.Position = Vector3.new(hrp.Position.X, -0.5, hrp.Position.Z)
	elseif WaterPlatform then
		WaterPlatform:Destroy()
		WaterPlatform = nil
	end
end))

-- Fly Loop
addConn(RunService.RenderStepped:Connect(function(dt)
	if not State.Running or not State.Fly then return end
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	if hrp and cam then
		local dir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.new(0, 1, 0) end
		if dir.Magnitude > 0 then
			hrp.CFrame += dir.Unit * State.FlySpeed * dt
		end
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
end))

-- Listen to FishCaught for Live Session Counter
pcall(function()
	local fishCaughtRE = getRemote("RE", "FishCaught")
	if fishCaughtRE then
		addConn(fishCaughtRE.OnClientEvent:Connect(function(fishData)
			State.SessionCaught += 1
			LblCaught.Text = tostring(State.SessionCaught)
			local name = type(fishData) == "table" and (fishData.Name or fishData.Id) or tostring(fishData)
			State.LastFish = tostring(name)
		end))
	end
end)

-- Blatant (Tuned for Fallen Staff: respects OnCooldown & controlled async)
local function runOneBlatantCycle()
	local char = LocalPlayer.Character
	local y = char and char:FindFirstChild("HumanoidRootPart") and char.HumanoidRootPart.Position.Y or 0
	local okCharge = invokeRF("ChargeFishingRod", nil, nil, nil, State.ChargePower)
	if not okCharge then return end
	if State.CastDelay > 0 then task.wait(State.CastDelay) end
	invokeRF("RequestFishingMinigameStarted", y, State.ChargePower, workspace:GetServerTimeNow())
	if State.CatchDelay > 0 then task.wait(State.CatchDelay) end
	fireRE("FishingCompleted")
end

task.spawn(function()
	while State.Running do
		if State.Blatant then
			if FishingController and FishingController.OnCooldown and FishingController:OnCooldown() then
				task.wait(0.08)
			else
				local threads = math.clamp(State.BlatantThreads or 1, 1, 3)
				if threads == 1 then
					pcall(runOneBlatantCycle)
				else
					for _ = 1, threads do
						task.spawn(function() pcall(runOneBlatantCycle) end)
					end
				end
				task.wait(math.max(State.LoopCooldown, 0.05))
			end
		elseif State.FastAutoFish then
			pcall(function()
				invokeRF("ChargeFishingRod", nil, nil, nil, State.ChargePower)
				if State.CastDelay > 0 then task.wait(State.CastDelay) end
				local char = LocalPlayer.Character
				local y = char and char:FindFirstChild("HumanoidRootPart") and char.HumanoidRootPart.Position.Y or 0
				invokeRF("RequestFishingMinigameStarted", y, State.ChargePower, workspace:GetServerTimeNow())
				if State.CatchDelay > 0 then task.wait(State.CatchDelay) end
				fireRE("FishingCompleted")
			end)
			task.wait(math.max(State.LoopCooldown, 0.05))
		else
			task.wait(0.25)
		end
	end
end)

-- Instant Catch Loop
task.spawn(function()
	while State.Running do
		if State.InstantCatch and FishingController then
			pcall(function()
				if FishingController.GetCurrentGUID and FishingController:GetCurrentGUID() then
					fireRE("FishingCompleted")
				end
			end)
		end
		task.wait(0.08)
	end
end)

-- Auto Sell Loop
task.spawn(function()
	while State.Running do
		if State.AutoSell then
			invokeRF("SellAllItems")
			task.wait(State.AutoSellInterval)
		else
			task.wait(1)
		end
	end
end)

-- Auto Buy Weather & Auto Buy All Weather Loop
task.spawn(function()
	while State.Running do
		if State.AutoBuyAllWeather then
			buyAllWeathersOnce(true)
			task.wait(8)
		elseif State.AutoBuyWeather and State.SelectedWeather ~= "" then
			if not isWeatherActive(State.SelectedWeather) then
				invokeRF("PurchaseWeatherEvent", State.SelectedWeather)
			end
			task.wait(8)
		else
			task.wait(2)
		end
	end
end)

-- Infinite Oxygen Loop
task.spawn(function()
	while State.Running do
		if State.InfiniteOxygen then
			pcall(function()
				local ure = getRemote("URE", "UpdateOxygen")
				if ure then ure:FireServer(100) end
			end)
		end
		task.wait(0.5)
	end
end)

-- Live Stats & Location Updater Loop
task.spawn(function()
	while State.Running do
		pcall(function()
			local loc = LocalPlayer:GetAttribute("LocationName") or "Ocean"
			StatusPill.Text = tostring(loc)

			if ReplionData then
				local okC, coins = pcall(function() return ReplionData:GetExpect("Coins") end)
				if okC and coins then LblCoins.Text = tostring(coins) end

				local okL, lvl = pcall(function() return ReplionData:GetExpect("Level") end)
				if okL and lvl then LblLevel.Text = tostring(lvl) end

				if Constants and Constants.CountInventorySize then
					local bagCount = Constants:CountInventorySize(ReplionData)
					local maxBag = Constants.MaxInventorySize or 0
					BagText.Text = string.format("Tas: %s / %s  |  Terakhir: %s", tostring(bagCount), tostring(maxBag), State.LastFish)
				end
			end
		end)
		task.wait(1)
	end
end)

-- Activate Default Tab
switchTab("Dashboard", "Dashboard")
local devProfile = getDeviceProfile()
notify("KemplongXD", "Dimuat untuk " .. devProfile .. "! Tekan RightShift untuk hide/show.", "success")
