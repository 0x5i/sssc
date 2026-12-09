local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

-- Parent GUI (gethui/CoreGui fallback ke PlayerGui)
local guiParent = (gethui and gethui()) or CoreGui
if not pcall(function() return guiParent.Name end) then
	guiParent = LocalPlayer:WaitForChild("PlayerGui")
end

-- Hapus GUI lama jika sudah ada
local oldGui = guiParent:FindFirstChild("KemplongXD")
if oldGui then
	oldGui:Destroy()
end

-- State
local isAutoFishing = false
local isFpsBoostActive = false
local isMinimized = false
local isDropdownOpen = false
local miniGameConnection = nil

local EXPANDED_HEIGHT = 268
local MINIMIZED_HEIGHT = 36

-- Sistem Anti-AFK Otomatis
local idledConnection = LocalPlayer.Idled:Connect(function()
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end)

-- ScreenGui
local KemplongXD = Instance.new("ScreenGui")
KemplongXD.Name = "KemplongXD"
KemplongXD.ResetOnSpawn = false
KemplongXD.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
KemplongXD.Parent = guiParent

-- Main Window (macOS Dark Frost)
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(300, EXPANDED_HEIGHT)
MainFrame.Position = UDim2.new(0.5, -150, 0.5, -EXPANDED_HEIGHT / 2)
MainFrame.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
MainFrame.BackgroundTransparency = 0.05
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Active = true
MainFrame.Parent = KemplongXD

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(70, 70, 78)
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

-- Title Bar (macOS style)
local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.fromOffset(300, MINIMIZED_HEIGHT)
TopBar.BackgroundColor3 = Color3.fromRGB(38, 38, 43)
TopBar.BorderSizePixel = 0
TopBar.Active = true
TopBar.ZIndex = 2
TopBar.Parent = MainFrame

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 12)
TopCorner.Parent = TopBar

local TopBottomFill = Instance.new("Frame")
TopBottomFill.Name = "TopBottomFill"
TopBottomFill.Size = UDim2.new(1, 0, 0, 12)
TopBottomFill.Position = UDim2.new(0, 0, 1, -12)
TopBottomFill.BackgroundColor3 = Color3.fromRGB(38, 38, 43)
TopBottomFill.BorderSizePixel = 0
TopBottomFill.ZIndex = 2
TopBottomFill.Parent = TopBar

local TopDivider = Instance.new("Frame")
TopDivider.Size = UDim2.new(1, 0, 0, 1)
TopDivider.Position = UDim2.new(0, 0, 1, -1)
TopDivider.BackgroundColor3 = Color3.fromRGB(58, 58, 66)
TopDivider.BorderSizePixel = 0
TopDivider.ZIndex = 3
TopDivider.Parent = TopBar

local Title = Instance.new("TextLabel")
Title.Name = "Title"
Title.Size = UDim2.new(1, -82, 1, 0)
Title.Position = UDim2.fromOffset(70, 0)
Title.BackgroundTransparency = 1
Title.Font = Enum.Font.GothamMedium
Title.Text = "KemplongXD"
Title.TextColor3 = Color3.fromRGB(235, 235, 240)
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.ZIndex = 3
Title.Parent = TopBar

-- Traffic Light Buttons
local function createTrafficLight(name, color, xOffset)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.fromOffset(12, 12)
	btn.Position = UDim2.new(0, xOffset, 0.5, -6)
	btn.BackgroundColor3 = color
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.ZIndex = 3
	btn.Parent = TopBar

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = btn
	return btn
end

local CloseBtn = createTrafficLight("CloseBtn", Color3.fromRGB(255, 95, 86), 14)
local MinBtn = createTrafficLight("MinBtn", Color3.fromRGB(255, 189, 46), 32)
local MaxBtn = createTrafficLight("MaxBtn", Color3.fromRGB(39, 201, 63), 50)

-- Content Container
local Content = Instance.new("Frame")
Content.Name = "Content"
Content.Size = UDim2.fromOffset(300, EXPANDED_HEIGHT - MINIMIZED_HEIGHT)
Content.Position = UDim2.fromOffset(0, MINIMIZED_HEIGHT)
Content.BackgroundTransparency = 1
Content.Parent = MainFrame

local Padding = Instance.new("UIPadding")
Padding.PaddingTop = UDim.new(0, 12)
Padding.PaddingBottom = UDim.new(0, 12)
Padding.PaddingLeft = UDim.new(0, 16)
Padding.PaddingRight = UDim.new(0, 16)
Padding.Parent = Content

-- Helper: Row Container
local function createRow(yPos)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 36)
	row.Position = UDim2.fromOffset(0, yPos)
	row.BackgroundColor3 = Color3.fromRGB(40, 40, 46)
	row.BorderSizePixel = 0
	row.Parent = Content

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = row
	return row
end

-- Helper: macOS Switch
local function createSwitch(parent, initialState, onToggle)
	local state = initialState

	local switchBg = Instance.new("TextButton")
	switchBg.Size = UDim2.fromOffset(40, 22)
	switchBg.Position = UDim2.new(1, -50, 0.5, -11)
	switchBg.BackgroundColor3 = state and Color3.fromRGB(48, 209, 88) or Color3.fromRGB(72, 72, 80)
	switchBg.Text = ""
	switchBg.AutoButtonColor = false
	switchBg.Parent = parent

	local switchCorner = Instance.new("UICorner")
	switchCorner.CornerRadius = UDim.new(1, 0)
	switchCorner.Parent = switchBg

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(18, 18)
	knob.Position = state and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2)
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.BorderSizePixel = 0
	knob.Parent = switchBg

	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)
	knobCorner.Parent = knob

	local function setVisual(newState)
		state = newState
		local targetColor = state and Color3.fromRGB(48, 209, 88) or Color3.fromRGB(72, 72, 80)
		local targetPos = state and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2)
		TweenService:Create(switchBg, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { BackgroundColor3 = targetColor }):Play()
		TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Position = targetPos }):Play()
	end

	switchBg.MouseButton1Click:Connect(function()
		setVisual(not state)
		onToggle(state)
	end)

	return { setVisual = setVisual }
end

-- Row 1: Auto Fish
local AutoFishRow = createRow(0)
local AutoFishLabel = Instance.new("TextLabel")
AutoFishLabel.Size = UDim2.new(1, -64, 1, 0)
AutoFishLabel.Position = UDim2.fromOffset(12, 0)
AutoFishLabel.BackgroundTransparency = 1
AutoFishLabel.Font = Enum.Font.Gotham
AutoFishLabel.Text = "Auto Fish"
AutoFishLabel.TextColor3 = Color3.fromRGB(240, 240, 245)
AutoFishLabel.TextSize = 13
AutoFishLabel.TextXAlignment = Enum.TextXAlignment.Left
AutoFishLabel.Parent = AutoFishRow

-- Row 2: FPS Booster
local FpsRow = createRow(44)
local FpsLabel = Instance.new("TextLabel")
FpsLabel.Size = UDim2.new(1, -64, 1, 0)
FpsLabel.Position = UDim2.fromOffset(12, 0)
FpsLabel.BackgroundTransparency = 1
FpsLabel.Font = Enum.Font.Gotham
FpsLabel.Text = "FPS Booster"
FpsLabel.TextColor3 = Color3.fromRGB(240, 240, 245)
FpsLabel.TextSize = 13
FpsLabel.TextXAlignment = Enum.TextXAlignment.Left
FpsLabel.Parent = FpsRow

-- Row 3: Teleport Spot (Dropdown)
local TeleportRow = createRow(88)
local TeleportLabel = Instance.new("TextLabel")
TeleportLabel.Size = UDim2.new(1, -110, 1, 0)
TeleportLabel.Position = UDim2.fromOffset(12, 0)
TeleportLabel.BackgroundTransparency = 1
TeleportLabel.Font = Enum.Font.Gotham
TeleportLabel.Text = "Teleport Spot"
TeleportLabel.TextColor3 = Color3.fromRGB(240, 240, 245)
TeleportLabel.TextSize = 13
TeleportLabel.TextXAlignment = Enum.TextXAlignment.Left
TeleportLabel.Parent = TeleportRow

local DropdownMain = Instance.new("TextButton")
DropdownMain.Name = "DropdownMain"
DropdownMain.Size = UDim2.fromOffset(88, 24)
DropdownMain.Position = UDim2.new(1, -98, 0.5, -12)
DropdownMain.BackgroundColor3 = Color3.fromRGB(56, 56, 64)
DropdownMain.Font = Enum.Font.GothamMedium
DropdownMain.Text = "Pilih v"
DropdownMain.TextColor3 = Color3.fromRGB(235, 235, 240)
DropdownMain.TextSize = 11
DropdownMain.Parent = TeleportRow

local DropMainCorner = Instance.new("UICorner")
DropMainCorner.CornerRadius = UDim.new(0, 6)
DropMainCorner.Parent = DropdownMain

-- Dropdown Menu List
local DropdownList = Instance.new("Frame")
DropdownList.Name = "DropdownList"
DropdownList.Size = UDim2.new(1, 0, 0, 92)
DropdownList.Position = UDim2.fromOffset(0, 128)
DropdownList.BackgroundColor3 = Color3.fromRGB(34, 34, 40)
DropdownList.BorderSizePixel = 0
DropdownList.Visible = false
DropdownList.ZIndex = 10
DropdownList.Parent = Content

local DropListCorner = Instance.new("UICorner")
DropListCorner.CornerRadius = UDim.new(0, 8)
DropListCorner.Parent = DropdownList

local DropListStroke = Instance.new("UIStroke")
DropListStroke.Color = Color3.fromRGB(72, 72, 82)
DropListStroke.Thickness = 1
DropListStroke.Parent = DropdownList

local function createSpotButton(text, yOffset, x, y, z)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -10, 0, 26)
	btn.Position = UDim2.fromOffset(5, yOffset)
	btn.BackgroundColor3 = Color3.fromRGB(46, 46, 54)
	btn.Font = Enum.Font.Gotham
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(230, 230, 235)
	btn.TextSize = 12
	btn.ZIndex = 11
	btn.Parent = DropdownList

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = btn

	btn.MouseButton1Click:Connect(function()
		pcall(function()
			local char = LocalPlayer.Character
			if char and char:FindFirstChild("HumanoidRootPart") then
				char.HumanoidRootPart.CFrame = CFrame.new(x, y, z)
			end
		end)
		isDropdownOpen = false
		DropdownList.Visible = false
		DropdownMain.Text = "Pilih v"
	end)
end

createSpotButton("Spot Sell", 4, -6682, 1327, -9908)
createSpotButton("Spot Mancing", 33, -8211, 1282, -6454)
createSpotButton("Spot Core", 62, -8793, 1228, -6429)

-- Row 4: Reset Graphics
local ResetGfxBtn = Instance.new("TextButton")
ResetGfxBtn.Name = "ResetGfxBtn"
ResetGfxBtn.Size = UDim2.new(1, 0, 0, 34)
ResetGfxBtn.Position = UDim2.fromOffset(0, 132)
ResetGfxBtn.BackgroundColor3 = Color3.fromRGB(52, 52, 60)
ResetGfxBtn.Font = Enum.Font.GothamMedium
ResetGfxBtn.Text = "Reset Graphics"
ResetGfxBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
ResetGfxBtn.TextSize = 13
ResetGfxBtn.Parent = Content

local ResetGfxCorner = Instance.new("UICorner")
ResetGfxCorner.CornerRadius = UDim.new(0, 8)
ResetGfxCorner.Parent = ResetGfxBtn

-- Row 5: Delete Cutscene
local DelCutsceneBtn = Instance.new("TextButton")
DelCutsceneBtn.Name = "DelCutsceneBtn"
DelCutsceneBtn.Size = UDim2.new(1, 0, 0, 34)
DelCutsceneBtn.Position = UDim2.fromOffset(0, 174)
DelCutsceneBtn.BackgroundColor3 = Color3.fromRGB(10, 132, 255)
DelCutsceneBtn.Font = Enum.Font.GothamMedium
DelCutsceneBtn.Text = "Delete Cutscene"
DelCutsceneBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
DelCutsceneBtn.TextSize = 13
DelCutsceneBtn.Parent = Content

local DelCutsceneCorner = Instance.new("UICorner")
DelCutsceneCorner.CornerRadius = UDim.new(0, 8)
DelCutsceneCorner.Parent = DelCutsceneBtn

-- Logic: Auto Fish
local function executeCast()
	pcall(function()
		local currentRod = LocalPlayer.Character and (LocalPlayer.Character:FindFirstChild("Starter Rod") or LocalPlayer.Character:FindFirstChildOfClass("Tool"))
		if currentRod and currentRod:FindFirstChild("Mechanics") then
			local castEvent = currentRod.Mechanics.Remotes:FindFirstChild("CastEvent")
			if castEvent then
				castEvent:FireServer(true)
				castEvent:FireServer(false, 100, nil)
			end

			local tandaSeru = ReplicatedStorage:FindFirstChild("TandaSeruBersama")
			if tandaSeru then
				tandaSeru:FireServer(
					Color3.new(0.33333334326744, 0.63529413938522, 1),
					Color3.new(0.078431375324726, 0.078431375324726, 0.078431375324726),
					ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(0.33333334326744, 0.63529413938522, 1)),
						ColorSequenceKeypoint.new(1, Color3.new(0.33333334326744, 0.63529413938522, 1))
					}),
					1.5
				)
			end
		end
	end)
end

createSwitch(AutoFishRow, isAutoFishing, function(state)
	isAutoFishing = state
	if isAutoFishing then
		task.spawn(function()
			local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
			local rod = char:FindFirstChild("Starter Rod") or char:FindFirstChildOfClass("Tool")
			if rod and rod:FindFirstChild("Mechanics") then
				local miniGame = rod.Mechanics.Remotes:FindFirstChild("MiniGame")
				if miniGame then
					if miniGameConnection then
						miniGameConnection:Disconnect()
					end
					miniGameConnection = miniGame.OnClientEvent:Connect(function()
						if isAutoFishing then
							task.wait(0.6)
							miniGame:FireServer(true)
						end
					end)
				end
			end
		end)

		task.spawn(function()
			while isAutoFishing and KemplongXD.Parent do
				executeCast()
				task.wait(0.8)
			end
		end)
	end
end)

-- Logic: FPS Booster
local fpsSwitch = createSwitch(FpsRow, isFpsBoostActive, function(state)
	isFpsBoostActive = state
	if isFpsBoostActive then
		pcall(function()
			local terrain = workspace:FindFirstChildOfClass("Terrain")
			if terrain then
				terrain.WaterWaveSize = 0
				terrain.WaterWaveSpeed = 0
				terrain.WaterReflectance = 0
				terrain.WaterTransparency = 0
			end

			Lighting.GlobalShadows = false
			Lighting.FogEnd = 9e9
			Lighting.Brightness = 2

			for _, v in ipairs(Lighting:GetChildren()) do
				if v:IsA("PostEffect") or v:IsA("Sky") or v:IsA("Atmosphere") or v:IsA("BlurEffect") or v:IsA("SunRaysEffect") or v:IsA("ColorCorrectionEffect") then
					v.Enabled = false
				end
			end

			for _, v in ipairs(workspace:GetDescendants()) do
				if v:IsA("BasePart") then
					v.Material = Enum.Material.SmoothPlastic
					v.Reflectance = 0
					v.CastShadow = false
				elseif v:IsA("Decal") or v:IsA("Texture") then
					v.Transparency = 1
				elseif v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Fire") or v:IsA("Smoke") or v:IsA("Sparkles") or v:IsA("Beam") then
					v.Enabled = false
				end
			end

			collectgarbage("collect")
		end)
	end
end)

-- Logic: Reset Graphics
ResetGfxBtn.MouseButton1Click:Connect(function()
	isFpsBoostActive = false
	fpsSwitch.setVisual(false)

	pcall(function()
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			terrain.WaterWaveSize = 0.15
			terrain.WaterWaveSpeed = 8
			terrain.WaterReflectance = 1
			terrain.WaterTransparency = 0.8
		end

		Lighting.GlobalShadows = true
		Lighting.FogEnd = 100000

		for _, v in ipairs(Lighting:GetChildren()) do
			if v:IsA("PostEffect") or v:IsA("Sky") or v:IsA("Atmosphere") or v:IsA("BlurEffect") or v:IsA("SunRaysEffect") or v:IsA("ColorCorrectionEffect") then
				v.Enabled = true
			end
		end

		for _, v in ipairs(workspace:GetDescendants()) do
			if v:IsA("Decal") or v:IsA("Texture") then
				v.Transparency = 0
			elseif v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Fire") or v:IsA("Smoke") or v:IsA("Sparkles") or v:IsA("Beam") then
				v.Enabled = true
			end
		end
	end)
end)

-- Logic: Delete Cutscene
DelCutsceneBtn.MouseButton1Click:Connect(function()
	pcall(function()
		local fishingModules = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Fishing")
		if fishingModules then
			local cutscenes = { "CutsceneForgotten", "CutsceneKitsune", "CutsceneSecret", "CutsceneTangkapan" }
			for _, name in ipairs(cutscenes) do
				local target = fishingModules:FindFirstChild(name)
				if target then
					target:Destroy()
				end
			end
		end

		local efekLempar = ReplicatedStorage:FindFirstChild("EfekLemparKenyal")
		if efekLempar then
			local vfx = efekLempar:FindFirstChild("VFX")
			if vfx then
				vfx:Destroy()
			end
		end

		DelCutsceneBtn.Text = "Deleted!"
		DelCutsceneBtn.BackgroundColor3 = Color3.fromRGB(48, 209, 88)
		task.wait(1.5)
		if DelCutsceneBtn.Parent then
			DelCutsceneBtn.Text = "Delete Cutscene"
			DelCutsceneBtn.BackgroundColor3 = Color3.fromRGB(10, 132, 255)
		end
	end)
end)

-- Logic: Dropdown Teleport
DropdownMain.MouseButton1Click:Connect(function()
	if isMinimized then return end
	isDropdownOpen = not isDropdownOpen
	DropdownList.Visible = isDropdownOpen
	DropdownMain.Text = isDropdownOpen and "Tutup ^" or "Pilih v"
end)

-- Window Controls (Close & Minimize)
CloseBtn.MouseButton1Click:Connect(function()
	isAutoFishing = false
	if miniGameConnection then
		miniGameConnection:Disconnect()
	end
	if idledConnection then
		idledConnection:Disconnect()
	end
	KemplongXD:Destroy()
end)

local sizeTween = nil
MinBtn.MouseButton1Click:Connect(function()
	isMinimized = not isMinimized
	isDropdownOpen = false
	DropdownList.Visible = false
	DropdownMain.Text = "Pilih v"

	if sizeTween then
		sizeTween:Cancel()
	end

	if not isMinimized then
		Content.Visible = true
		TopBottomFill.Visible = true
		TopDivider.Visible = true
	end

	local targetSize = UDim2.fromOffset(300, isMinimized and MINIMIZED_HEIGHT or EXPANDED_HEIGHT)
	sizeTween = TweenService:Create(MainFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = targetSize })
	sizeTween.Completed:Connect(function(playbackState)
		if playbackState == Enum.PlaybackState.Completed and isMinimized then
			Content.Visible = false
			TopBottomFill.Visible = false
			TopDivider.Visible = false
		end
	end)
	sizeTween:Play()
end)

-- Draggable TopBar
local dragging = false
local dragStart, startPos

TopBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = MainFrame.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)
