--[[
    KemplongXD v4.5 - Mount Soreya Ultimate
    Update: Custom TextBox Input untuk Instant Delay & Re-Cast Delay agar bisa diisi angka bebas
]]

local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Hapus GUI lama jika sudah ada
if CoreGui:FindFirstChild("KemplongXD") then
    CoreGui.KemplongXD:Destroy()
end

-- ==========================================
-- AMBIL MODUL NATIVE IN-GAME (OPSIONAL)
-- ==========================================
local AutoFishingModule = nil

pcall(function()
    local fishingFolder = ReplicatedStorage:WaitForChild("Modules", 5):WaitForChild("Fishing", 5)
    if fishingFolder then
        local afm = fishingFolder:FindFirstChild("AutoFishingModule")
        if afm then AutoFishingModule = require(afm) end
    end
end)

-- ==========================================
-- STATE & KONEKSI GLOBAL
-- ==========================================
local state = {
    autoFish = false,
    autoEquip = true,
    skipThrowAnim = true,
    instantDelay = 0.55,
    castDelay = 0.25,
    hideFishingUI = false,
    antiAfk = true,
    antiAfkJump = true,
    antiVoid = false,
    fpsBoost = false,
    fullBright = false,
    hideMyVfx = false,
    hideOthersVfx = false,
    infJump = false,
    noclip = false,
    unlockZoom = false,
    minimized = false,
    currentTab = "Fishing",
    totalCatches = 0,
    totalCasts = 0,
    savedCFrame = nil,
    lastSafeCFrame = nil,
}

local connections = {}
local miniGameConn = nil
local hookedTool = nil
local isCatchingNow = false

local function addConn(conn)
    table.insert(connections, conn)
    return conn
end

local function clearAllConnections()
    if miniGameConn then
        pcall(function() miniGameConn:Disconnect() end)
        miniGameConn = nil
    end
    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(connections)
end

-- ==========================================
-- SISTEM ANTI-AFK GANDA (Idled + Periodic)
-- ==========================================
local lastAfkAction = os.clock()

addConn(LocalPlayer.Idled:Connect(function()
    if state.antiAfk then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
            lastAfkAction = os.clock()
        end)
    end
end))

task.spawn(function()
    while CoreGui:FindFirstChild("KemplongXD") do
        task.wait(15)
        if state.antiAfk and (os.clock() - lastAfkAction >= 480) then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new(0, 0))
                if state.antiAfkJump and not state.autoFish then
                    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                    if hum then hum.Jump = true end
                end
                lastAfkAction = os.clock()
            end)
        end
    end
end)

-- ==========================================
-- PEMBUATAN UI UTAMA (Tab-Based)
-- ==========================================
local KemplongXD = Instance.new("ScreenGui")
KemplongXD.Name = "KemplongXD"
KemplongXD.Parent = CoreGui
KemplongXD.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Parent = KemplongXD
MainFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 27)
MainFrame.Position = UDim2.new(0.5, -155, 0.5, -190)
MainFrame.Size = UDim2.new(0, 310, 0, 380)
MainFrame.Active = true

local UICorner_Main = Instance.new("UICorner")
UICorner_Main.CornerRadius = UDim.new(0, 10)
UICorner_Main.Parent = MainFrame

local UIStroke_Main = Instance.new("UIStroke")
UIStroke_Main.Color = Color3.fromRGB(58, 60, 74)
UIStroke_Main.Thickness = 1
UIStroke_Main.Parent = MainFrame

-- TopBar
local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Parent = MainFrame
TopBar.BackgroundColor3 = Color3.fromRGB(34, 34, 42)
TopBar.Size = UDim2.new(1, 0, 0, 32)
TopBar.Active = true

local UICorner_Top = Instance.new("UICorner")
UICorner_Top.CornerRadius = UDim.new(0, 10)
UICorner_Top.Parent = TopBar

local Title = Instance.new("TextLabel")
Title.Parent = TopBar
Title.BackgroundTransparency = 1
Title.Position = UDim2.new(0, 68, 0, 0)
Title.Size = UDim2.new(1, -74, 1, 0)
Title.Font = Enum.Font.GothamBold
Title.Text = "KemplongXD v4.5 | Soreya"
Title.TextColor3 = Color3.fromRGB(235, 235, 245)
Title.TextSize = 12
Title.TextXAlignment = Enum.TextXAlignment.Left

local function makeCircleBtn(name, color, xPos, isButton)
    local obj = Instance.new(isButton and "TextButton" or "Frame")
    obj.Name = name
    obj.Parent = TopBar
    obj.BackgroundColor3 = color
    obj.Position = UDim2.new(0, xPos, 0.5, -6)
    obj.Size = UDim2.new(0, 12, 0, 12)
    if isButton then obj.Text = "" end
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(1, 0)
    c.Parent = obj
    return obj
end

local CloseBtn = makeCircleBtn("CloseBtn", Color3.fromRGB(255, 95, 86), 10, true)
local MinBtn = makeCircleBtn("MinBtn", Color3.fromRGB(255, 189, 46), 28, true)
local MaxBtn = makeCircleBtn("MaxBtn", Color3.fromRGB(39, 201, 63), 46, false)

-- Status Bar
local StatusLabel = Instance.new("TextLabel")
StatusLabel.Name = "StatusLabel"
StatusLabel.Parent = MainFrame
StatusLabel.BackgroundTransparency = 1
StatusLabel.Position = UDim2.new(0, 12, 0, 36)
StatusLabel.Size = UDim2.new(1, -24, 0, 18)
StatusLabel.Font = Enum.Font.GothamMedium
StatusLabel.Text = "Status: Idle | Catch: 0 | AFK: ON"
StatusLabel.TextColor3 = Color3.fromRGB(165, 175, 195)
StatusLabel.TextSize = 11

local function updateStatus(statusText)
    StatusLabel.Text = string.format(
        "Status: %s | Catch: %d | AFK: %s",
        statusText,
        state.totalCatches,
        state.antiAfk and "ON" or "OFF"
    )
end

-- Tab Bar
local TabBar = Instance.new("Frame")
TabBar.Name = "TabBar"
TabBar.Parent = MainFrame
TabBar.BackgroundColor3 = Color3.fromRGB(30, 30, 37)
TabBar.Position = UDim2.new(0, 10, 0, 58)
TabBar.Size = UDim2.new(1, -20, 0, 28)

local UICorner_TabBar = Instance.new("UICorner")
UICorner_TabBar.CornerRadius = UDim.new(0, 6)
UICorner_TabBar.Parent = TabBar

local TabLayout = Instance.new("UIListLayout")
TabLayout.Parent = TabBar
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
TabLayout.Padding = UDim.new(0, 4)

-- Content Area
local ContentArea = Instance.new("Frame")
ContentArea.Name = "ContentArea"
ContentArea.Parent = MainFrame
ContentArea.BackgroundTransparency = 1
ContentArea.Position = UDim2.new(0, 10, 0, 92)
ContentArea.Size = UDim2.new(1, -20, 1, -102)

local tabNames = { "Fishing", "Teleport", "Player", "Visual" }
local tabButtons = {}
local tabPages = {}

local function createTabPage(name)
    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "Page_" .. name
    scroll.Parent = ContentArea
    scroll.BackgroundTransparency = 1
    scroll.Size = UDim2.new(1, 0, 1, 0)
    scroll.ScrollBarThickness = 4
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.Visible = (name == state.currentTab)

    local layout = Instance.new("UIListLayout")
    layout.Parent = scroll
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 7)

    local pad = Instance.new("UIPadding")
    pad.Parent = scroll
    pad.PaddingTop = UDim.new(0, 4)
    pad.PaddingLeft = UDim.new(0, 2)
    pad.PaddingRight = UDim.new(0, 6)
    pad.PaddingBottom = UDim.new(0, 6)

    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        scroll.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 12)
    end)

    return scroll
end

local function switchTab(tabName)
    state.currentTab = tabName
    for name, btn in pairs(tabButtons) do
        if name == tabName then
            btn.BackgroundColor3 = Color3.fromRGB(58, 120, 215)
            btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        else
            btn.BackgroundColor3 = Color3.fromRGB(44, 44, 52)
            btn.TextColor3 = Color3.fromRGB(185, 190, 200)
        end
    end
    for name, page in pairs(tabPages) do
        page.Visible = (name == tabName)
    end
end

for _, name in ipairs(tabNames) do
    local btn = Instance.new("TextButton")
    btn.Name = "Tab_" .. name
    btn.Parent = TabBar
    btn.Size = UDim2.new(0, 68, 0, 22)
    btn.Font = Enum.Font.GothamBold
    btn.Text = name
    btn.TextSize = 11
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 5)
    c.Parent = btn

    tabButtons[name] = btn
    tabPages[name] = createTabPage(name)

    addConn(btn.MouseButton1Click:Connect(function()
        switchTab(name)
    end))
end
switchTab("Fishing")

-- Helper UI Builders
local function addButton(parent, text, bgColor, callback)
    local btn = Instance.new("TextButton")
    btn.Parent = parent
    btn.BackgroundColor3 = bgColor or Color3.fromRGB(46, 46, 56)
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.Font = Enum.Font.GothamBold
    btn.Text = text
    btn.TextColor3 = Color3.fromRGB(240, 240, 245)
    btn.TextSize = 11
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = btn

    addConn(btn.MouseButton1Click:Connect(function()
        callback(btn)
    end))
    return btn
end

local function addToggle(parent, label, initial, callback)
    local current = initial
    local btn = addButton(
        parent,
        label .. " : " .. (current and "ON" or "OFF"),
        current and Color3.fromRGB(39, 175, 72) or Color3.fromRGB(46, 46, 56),
        function(selfBtn)
            current = not current
            selfBtn.Text = label .. " : " .. (current and "ON" or "OFF")
            selfBtn.BackgroundColor3 = current and Color3.fromRGB(39, 175, 72) or Color3.fromRGB(46, 46, 56)
            callback(current, selfBtn)
        end
    )
    return btn
end

local function addInputRow(parent, labelText, defaultVal, minVal, maxVal, onChange)
    local row = Instance.new("Frame")
    row.Parent = parent
    row.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
    row.Size = UDim2.new(1, 0, 0, 34)
    local rc = Instance.new("UICorner")
    rc.CornerRadius = UDim.new(0, 6)
    rc.Parent = row

    local lbl = Instance.new("TextLabel")
    lbl.Parent = row
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.Size = UDim2.new(1, -96, 1, 0)
    lbl.Font = Enum.Font.GothamBold
    lbl.Text = labelText
    lbl.TextColor3 = Color3.fromRGB(230, 232, 240)
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local box = Instance.new("TextBox")
    box.Parent = row
    box.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
    box.Position = UDim2.new(1, -82, 0.5, -12)
    box.Size = UDim2.new(0, 74, 0, 24)
    box.Font = Enum.Font.GothamBold
    box.Text = tostring(defaultVal)
    box.PlaceholderText = tostring(defaultVal)
    box.TextColor3 = Color3.fromRGB(110, 220, 140)
    box.TextSize = 11
    box.ClearTextOnFocus = false
    local bc = Instance.new("UICorner")
    bc.CornerRadius = UDim.new(0, 5)
    bc.Parent = box

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(70, 75, 92)
    stroke.Thickness = 1
    stroke.Parent = box

    local currentVal = defaultVal
    addConn(box.FocusLost:Connect(function()
        local num = tonumber(box.Text)
        if num then
            currentVal = math.clamp(num, minVal or 0.01, maxVal or 30)
            box.Text = tostring(currentVal)
            onChange(currentVal)
        else
            box.Text = tostring(currentVal)
        end
    end))

    return row, box
end

local function addSectionLabel(parent, text)
    local lbl = Instance.new("TextLabel")
    lbl.Parent = parent
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.new(1, 0, 0, 18)
    lbl.Font = Enum.Font.GothamBold
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(130, 165, 230)
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    return lbl
end

-- ==========================================
-- DRAGGING & WINDOW CONTROLS
-- ==========================================
local dragging, dragInput, mousePos, framePos

addConn(TopBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        mousePos = input.Position
        framePos = MainFrame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end))

addConn(TopBar.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end))

addConn(UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - mousePos
        MainFrame.Position = UDim2.new(framePos.X.Scale, framePos.X.Offset + delta.X, framePos.Y.Scale, framePos.Y.Offset + delta.Y)
    end
end))

addConn(MinBtn.MouseButton1Click:Connect(function()
    state.minimized = not state.minimized
    if state.minimized then
        MainFrame.Size = UDim2.new(0, 310, 0, 32)
        StatusLabel.Visible = false
        TabBar.Visible = false
        ContentArea.Visible = false
    else
        MainFrame.Size = UDim2.new(0, 310, 0, 380)
        StatusLabel.Visible = true
        TabBar.Visible = true
        ContentArea.Visible = true
    end
end))

CloseBtn.MouseButton1Click:Connect(function()
    state.autoFish = false
    if AutoFishingModule and AutoFishingModule.IsEnabled and AutoFishingModule.IsEnabled() then
        pcall(AutoFishingModule.Toggle)
    end
    state.antiAfk = false
    state.infJump = false
    state.noclip = false
    clearAllConnections()
    KemplongXD:Destroy()
end)

-- ==========================================
-- TAB 1: FAST CAST + INSTANT CATCH
-- ==========================================
local fishPage = tabPages["Fishing"]
addSectionLabel(fishPage, "Fast Cast + Instant Catch")

local function findFishingRod()
    local char = LocalPlayer.Character
    if char then
        for _, item in ipairs(char:GetChildren()) do
            if item:IsA("Tool") and item:FindFirstChild("Mechanics") then
                return item, true
            end
        end
    end
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if item:IsA("Tool") and item:FindFirstChild("Mechanics") then
                return item, false
            end
        end
    end
    return nil, false
end

local function equipFishingRod()
    local rod, isEquipped = findFishingRod()
    if not rod then return nil end
    if isEquipped then return rod end

    if state.autoEquip then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            pcall(function() hum:EquipTool(rod) end)
            task.wait(0.25)
            if rod.Parent == char then
                return rod
            end
        end
    end
    return nil
end

local function getRodStatus(rod)
    if not rod then return false, false end
    local mech = rod:FindFirstChild("Mechanics")
    local status = mech and mech:FindFirstChild("Status")
    if not status then return false, false end
    local fishingActive = status:FindFirstChild("FishingActive")
    local miniGameActive = status:FindFirstChild("MiniGameActive")
    return (fishingActive and fishingActive.Value or false), (miniGameActive and miniGameActive.Value or false)
end

local function stopThrowAnimation()
    if not state.skipThrowAnim then return end
    pcall(function()
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        local anim = hum and hum:FindFirstChildOfClass("Animator")
        if anim then
            for _, track in ipairs(anim:GetPlayingAnimationTracks()) do
                local n = track.Animation and track.Animation.Name or ""
                if n == "PowerHold" or n == "PowerRelease" or n == "ReelRod" then
                    track:Stop(0)
                end
            end
        end
    end)
end

local function hookInstantCatch(rod)
    if not rod or rod == hookedTool then return end
    if miniGameConn then
        pcall(function() miniGameConn:Disconnect() end)
        miniGameConn = nil
    end

    local mech = rod:FindFirstChild("Mechanics")
    local remotes = mech and mech:FindFirstChild("Remotes")
    local miniGameRemote = remotes and remotes:FindFirstChild("MiniGame")
    if not miniGameRemote then return end

    hookedTool = rod
    miniGameConn = miniGameRemote.OnClientEvent:Connect(function()
        if not state.autoFish or isCatchingNow then return end
        isCatchingNow = true
        updateStatus("Instant Catch...")

        task.wait(state.instantDelay)

        if state.autoFish and miniGameRemote and miniGameRemote.Parent then
            pcall(function()
                miniGameRemote:FireServer(true)
            end)
            state.totalCatches = state.totalCatches + 1
            updateStatus("Caught!")
        end

        task.wait(0.2)
        isCatchingNow = false
    end)
end

local function executeFastCast(rod)
    pcall(function()
        local mech = rod and rod:FindFirstChild("Mechanics")
        local remotes = mech and mech:FindFirstChild("Remotes")
        local castEvent = remotes and remotes:FindFirstChild("CastEvent")
        if castEvent then
            updateStatus("Fast Casting...")
            castEvent:FireServer(true)
            castEvent:FireServer(false, 100, nil)
            state.totalCasts = state.totalCasts + 1
            stopThrowAnimation()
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
    end)
end

addToggle(fishPage, "AUTO FISH (FAST CAST + INSTANT)", false, function(enabled)
    state.autoFish = enabled
    isCatchingNow = false

    if AutoFishingModule and AutoFishingModule.IsEnabled and AutoFishingModule.IsEnabled() then
        pcall(AutoFishingModule.Toggle)
    end

    if enabled then
        updateStatus("Starting...")
        task.spawn(function()
            local waitStart = 0
            while state.autoFish do
                local rod = equipFishingRod()
                if not rod then
                    updateStatus("No Rod Found")
                    task.wait(1)
                else
                    hookInstantCatch(rod)
                    local isFishing, isMiniGame = getRodStatus(rod)

                    if state.hideFishingUI then
                        pcall(function()
                            local pb = PlayerGui:FindFirstChild("PowerBarGUI")
                            if pb then pb.Enabled = false end
                            local mg = PlayerGui:FindFirstChild("MinigameUI") or PlayerGui:FindFirstChild("FishingMinigameGUI")
                            if mg and mg:IsA("ScreenGui") then mg.Enabled = false end
                        end)
                    end

                    if isCatchingNow or isMiniGame then
                        waitStart = os.clock()
                        task.wait(0.15)
                    elseif isFishing then
                        updateStatus("Waiting Bite...")
                        if waitStart == 0 then waitStart = os.clock() end
                        if os.clock() - waitStart > 28 then
                            updateStatus("Resetting...")
                            pcall(function()
                                local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                                if hum then hum:UnequipTools() end
                            end)
                            waitStart = 0
                            task.wait(0.4)
                        else
                            task.wait(0.15)
                        end
                    else
                        waitStart = os.clock()
                        executeFastCast(rod)
                        task.wait(state.castDelay)
                    end
                end
            end
            updateStatus("Idle")
        end)
    else
        updateStatus("Idle")
    end
end)

addToggle(fishPage, "SKIP THROW ANIMATION", true, function(enabled)
    state.skipThrowAnim = enabled
end)

addToggle(fishPage, "AUTO EQUIP ROD", true, function(enabled)
    state.autoEquip = enabled
end)

addSectionLabel(fishPage, "Custom Delay (Detik)")

addInputRow(fishPage, "Instant Catch Delay (s)", state.instantDelay, 0.05, 10, function(val)
    state.instantDelay = val
end)

addInputRow(fishPage, "Re-Cast Delay (s)", state.castDelay, 0.05, 10, function(val)
    state.castDelay = val
end)

addToggle(fishPage, "HIDE POWERBAR / MINIGAME UI", false, function(enabled)
    state.hideFishingUI = enabled
end)

local statsLabel = Instance.new("TextLabel")
statsLabel.Parent = fishPage
statsLabel.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
statsLabel.Size = UDim2.new(1, 0, 0, 38)
statsLabel.Font = Enum.Font.GothamMedium
statsLabel.Text = "Stats: Casts 0 | Catches 0"
statsLabel.TextColor3 = Color3.fromRGB(185, 195, 210)
statsLabel.TextSize = 11
statsLabel.TextWrapped = true
local sc = Instance.new("UICorner")
sc.CornerRadius = UDim.new(0, 6)
sc.Parent = statsLabel

task.spawn(function()
    while CoreGui:FindFirstChild("KemplongXD") do
        statsLabel.Text = string.format(
            "Total Casts: %d | Total Catches: %d",
            state.totalCasts, state.totalCatches
        )
        task.wait(0.8)
    end
end)

-- ==========================================
-- TAB 2: TELEPORT (Spot + AutoFind + Player TP + Save)
-- ==========================================
local tpPage = tabPages["Teleport"]
addSectionLabel(tpPage, "Lokasi Utama & Event")

local function teleportTo(cframeOrX, y, z)
    pcall(function()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            if typeof(cframeOrX) == "CFrame" then
                hrp.CFrame = cframeOrX + Vector3.new(0, 4, 0)
            else
                hrp.CFrame = CFrame.new(cframeOrX, y, z)
            end
        end
    end)
end

local function findObjectInWorkspace(targetName)
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == targetName then
            if obj:IsA("BasePart") then
                return obj.CFrame
            elseif obj:IsA("Model") then
                local primary = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
                if primary then return primary.CFrame end
            end
        end
    end
    return nil
end

addButton(tpPage, "Spot Sell (-6682, 1327, -9908)", nil, function() teleportTo(-6682, 1327, -9908) end)
addButton(tpPage, "Spot Mancing (-8211, 1282, -6454)", nil, function() teleportTo(-8211, 1282, -6454) end)
addButton(tpPage, "Spot Core (Koordinat)", nil, function() teleportTo(-8793, 1228, -6429) end)
addButton(tpPage, "Spot Core (Auto Find)", nil, function()
    local cf = findObjectInWorkspace("SpotCore")
    if cf then teleportTo(cf) else teleportTo(-8793, 1228, -6429) end
end)
addButton(tpPage, "Telaga Rahasia (Portal)", nil, function()
    local cf = findObjectInWorkspace("PadTeleport") or findObjectInWorkspace("PintuTelaga") or findObjectInWorkspace("DariTelaga")
    if cf then teleportTo(cf) end
end)
addButton(tpPage, "Summit (Auto Find)", nil, function()
    local cf = findObjectInWorkspace("Summit")
    if cf then teleportTo(cf) end
end)
addButton(tpPage, "Basecamp / BC (Auto Find)", nil, function()
    local cf = findObjectInWorkspace("BC")
    if cf then teleportTo(cf) end
end)
addButton(tpPage, "Ice Skating Area (Auto Find)", nil, function()
    local cf = findObjectInWorkspace("ice")
    if cf then teleportTo(cf) end
end)

addSectionLabel(tpPage, "Posisi Kustom & Pemain")
addButton(tpPage, "SAVE CURRENT POSITION", Color3.fromRGB(52, 72, 105), function(btn)
    pcall(function()
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            state.savedCFrame = hrp.CFrame
            btn.Text = "POSITION SAVED!"
            task.delay(1.2, function()
                if btn and btn.Parent then btn.Text = "SAVE CURRENT POSITION" end
            end)
        end
    end)
end)

addButton(tpPage, "TP TO SAVED POSITION", Color3.fromRGB(52, 95, 72), function()
    if state.savedCFrame then teleportTo(state.savedCFrame) end
end)

local selectedPlayerIdx = 1
local tpPlayerBtn = addButton(tpPage, "SELECT PLAYER : (Klik Cycle)", Color3.fromRGB(60, 52, 82), function(btn)
    local list = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then table.insert(list, plr) end
    end
    if #list == 0 then
        btn.Text = "SELECT PLAYER : No Players"
        return
    end
    selectedPlayerIdx = (selectedPlayerIdx % #list) + 1
    btn.Text = "PLAYER : " .. list[selectedPlayerIdx].Name
end)

addButton(tpPage, "TP TO SELECTED PLAYER", Color3.fromRGB(72, 62, 105), function()
    local targetName = string.gsub(tpPlayerBtn.Text, "^PLAYER : ", "")
    local target = Players:FindFirstChild(targetName)
    if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") then
        teleportTo(target.Character.HumanoidRootPart.CFrame)
    end
end)

-- ==========================================
-- TAB 3: PLAYER, ANTI-AFK & SERVER
-- ==========================================
local playerPage = tabPages["Player"]
addSectionLabel(playerPage, "Sistem Anti-AFK & Keamanan")

addToggle(playerPage, "ANTI-AFK (Dual Mode)", true, function(enabled)
    state.antiAfk = enabled
    updateStatus(state.autoFish and "Fishing" or "Idle")
end)

addToggle(playerPage, "ANTI-AFK AUTO JUMP", true, function(enabled)
    state.antiAfkJump = enabled
end)

addToggle(playerPage, "ANTI-VOID (Auto Rescue)", false, function(enabled)
    state.antiVoid = enabled
end)

task.spawn(function()
    while CoreGui:FindFirstChild("KemplongXD") do
        pcall(function()
            local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                if hrp.Position.Y > 10 then
                    state.lastSafeCFrame = hrp.CFrame
                elseif state.antiVoid and hrp.Position.Y < -50 then
                    teleportTo(state.savedCFrame or state.lastSafeCFrame or CFrame.new(-8211, 1282, -6454))
                end
            end
        end)
        task.wait(0.5)
    end
end)

addSectionLabel(playerPage, "Gerakan & Fisika")

local walkSpeeds = { 16, 32, 50, 80, 120 }
local wsIdx = 1
addButton(playerPage, "WALKSPEED : 16 (Normal)", nil, function(btn)
    wsIdx = (wsIdx % #walkSpeeds) + 1
    local spd = walkSpeeds[wsIdx]
    btn.Text = "WALKSPEED : " .. tostring(spd)
    pcall(function()
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = spd end
    end)
end)

local jumpPowers = { 50, 80, 120, 160 }
local jpIdx = 1
addButton(playerPage, "JUMPPOWER : 50 (Normal)", nil, function(btn)
    jpIdx = (jpIdx % #jumpPowers) + 1
    local jp = jumpPowers[jpIdx]
    btn.Text = "JUMPPOWER : " .. tostring(jp)
    pcall(function()
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.UseJumpPower = true
            hum.JumpPower = jp
        end
    end)
end)

addToggle(playerPage, "INFINITE JUMP", false, function(enabled)
    state.infJump = enabled
end)

addConn(UserInputService.JumpRequest:Connect(function()
    if state.infJump then
        pcall(function()
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
        end)
    end
end))

addToggle(playerPage, "NOCLIP", false, function(enabled)
    state.noclip = enabled
end)

addConn(RunService.Stepped:Connect(function()
    if state.noclip then
        pcall(function()
            local char = LocalPlayer.Character
            if char then
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then
                        part.CanCollide = false
                    end
                end
            end
        end)
    end
end))

addSectionLabel(playerPage, "Server Utility")

addButton(playerPage, "REJOIN SERVER", Color3.fromRGB(95, 55, 55), function()
    pcall(function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
    end)
end)

addButton(playerPage, "SERVER HOP (Low/Random)", Color3.fromRGB(85, 65, 45), function()
    pcall(function()
        local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=50", game.PlaceId)
        local data = HttpService:JSONDecode(game:HttpGet(url))
        if data and data.data then
            for _, srv in ipairs(data.data) do
                if srv.id ~= game.JobId and srv.playing < srv.maxPlayers then
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
                    break
                end
            end
        end
    end)
end)

-- ==========================================
-- TAB 4: VISUAL, FPS & CUTSCENE
-- ==========================================
local visualPage = tabPages["Visual"]
addSectionLabel(visualPage, "Optimasi Performa & Grafik")

addToggle(visualPage, "FPS BOOSTER", false, function(enabled)
    state.fpsBoost = enabled
    if enabled then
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
            LocalPlayer:SetAttribute("SembunyiEfekLemparSendiri", true)
            LocalPlayer:SetAttribute("SembunyiEfekLemparOrangLain", true)
            collectgarbage("collect")
        end)
    end
end)

addButton(visualPage, "RESET GRAPHICS", nil, function()
    state.fpsBoost = false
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
        LocalPlayer:SetAttribute("SembunyiEfekLemparSendiri", false)
        LocalPlayer:SetAttribute("SembunyiEfekLemparOrangLain", false)
    end)
end)

addToggle(visualPage, "FULLBRIGHT + NO FOG", false, function(enabled)
    state.fullBright = enabled
    pcall(function()
        if enabled then
            Lighting.Brightness = 3
            Lighting.ClockTime = 14
            Lighting.FogEnd = 9e9
            Lighting.GlobalShadows = false
            Lighting.Ambient = Color3.fromRGB(200, 200, 200)
        else
            Lighting.Brightness = 2
            Lighting.FogEnd = 100000
            Lighting.GlobalShadows = true
            Lighting.Ambient = Color3.fromRGB(70, 70, 70)
        end
    end)
end)

addToggle(visualPage, "UNLOCK MAX ZOOM (500)", false, function(enabled)
    state.unlockZoom = enabled
    pcall(function()
        LocalPlayer.CameraMaxZoomDistance = enabled and 500 or 128
    end)
end)

addToggle(visualPage, "HIDE MY THROW VFX", false, function(enabled)
    state.hideMyVfx = enabled
    pcall(function() LocalPlayer:SetAttribute("SembunyiEfekLemparSendiri", enabled) end)
end)

addToggle(visualPage, "HIDE OTHERS THROW VFX", false, function(enabled)
    state.hideOthersVfx = enabled
    pcall(function() LocalPlayer:SetAttribute("SembunyiEfekLemparOrangLain", enabled) end)
end)

addSectionLabel(visualPage, "Cutscene & Efek Lempar")

addButton(visualPage, "DELETE ALL CUTSCENE & VFX", Color3.fromRGB(115, 50, 50), function(btn)
    pcall(function()
        local fishingModules = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Fishing")
        if fishingModules then
            local cutscenes = {
                "CutsceneForgotten",
                "CutsceneKitsune",
                "CutsceneSecret",
                "CutsceneTangkapan",
                "CutsceneEvolusiKitsune",
                "CutsceneEvolusiGolden",
                "CutsceneEvolusiAether"
            }
            for _, name in ipairs(cutscenes) do
                local target = fishingModules:FindFirstChild(name)
                if target then target:Destroy() end
            end
        end

        local efekLempar = ReplicatedStorage:FindFirstChild("EfekLemparKenyal")
        if efekLempar then
            local vfx = efekLempar:FindFirstChild("VFX")
            if vfx then vfx:Destroy() end
        end

        LocalPlayer:SetAttribute("SembunyiEfekLemparSendiri", true)
        LocalPlayer:SetAttribute("SembunyiEfekLemparOrangLain", true)

        btn.Text = "DELETED!"
        btn.BackgroundColor3 = Color3.fromRGB(39, 175, 72)
        task.delay(1.5, function()
            if btn and btn.Parent then
                btn.Text = "DELETE ALL CUTSCENE & VFX"
                btn.BackgroundColor3 = Color3.fromRGB(115, 50, 50)
            end
        end)
    end)
end)
