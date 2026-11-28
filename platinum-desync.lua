-- PLATINUM DESYNC | Compact Tabbed UI + Close/Reopen + 10s Desync Cycle + Anchor Dot & Line + Anti-Ragdoll + Speed 23

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait(0.05)
	LocalPlayer = Players.LocalPlayer
end

local function resolveUiParent()
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
	if pg then return pg end
	if typeof(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then return hui end
	end
	local okCore, core = pcall(function() return CoreGui end)
	if okCore and core then return core end
	return LocalPlayer
end

local UiParent = resolveUiParent()

pcall(function()
	for _, container in ipairs({ UiParent, LocalPlayer:FindFirstChildOfClass("PlayerGui"), CoreGui }) do
		if container then
			local old = container:FindFirstChild("PlatinumDesyncHub")
			if old then old:Destroy() end
		end
	end
end)

--// STATE
local State = {
	DesyncEnabled = true,
	DesyncDuration = 10, -- Resets every 10 seconds
	ShowDotAndLine = true,
	SpeedBoost23 = true,
	BoostSpeedValue = 23,
	AntiRagdoll = true,
	ActiveTab = "MAIN",
	Open = true,
}

local desyncAnchorPos = nil
local desyncCycleStart = os.clock()
local lastResetStamp = 0
local anchorDotPart = nil
local linePart = nil
local hasDrawing = (typeof(Drawing) == "function")
local drawLine = nil

if hasDrawing then
	pcall(function()
		drawLine = Drawing.new("Line")
		drawLine.Visible = false
		drawLine.Thickness = 2
		drawLine.Color = Color3.fromRGB(115, 215, 255)
	end)
end

--// CHARACTER HELPERS
local function getChar()
	return LocalPlayer.Character
end

local function getRoot()
	local c = getChar()
	return c and (c:FindFirstChild("HumanoidRootPart") or c:FindFirstChildWhichIsA("BasePart")) or nil
end

local function getHum()
	local c = getChar()
	return c and c:FindFirstChildOfClass("Humanoid") or nil
end

--// DOT + LINE VISUALS
local function clearDesyncVisuals()
	if anchorDotPart and anchorDotPart.Parent then
		pcall(function() anchorDotPart:Destroy() end)
	end
	anchorDotPart = nil

	if linePart and linePart.Parent then
		pcall(function() linePart:Destroy() end)
	end
	linePart = nil

	if drawLine then
		pcall(function() drawLine.Visible = false end)
	end
end

local function ensureDesyncVisuals(pos)
	if not State.ShowDotAndLine or not pos then
		clearDesyncVisuals()
		return
	end

	if not anchorDotPart or not anchorDotPart.Parent then
		local dot = Instance.new("Part")
		dot.Name = "PlatinumDesyncDot"
		dot.Shape = Enum.PartType.Ball
		dot.Size = Vector3.new(1.15, 1.15, 1.15)
		dot.Material = Enum.Material.Neon
		dot.Color = Color3.fromRGB(90, 200, 255)
		dot.Anchored = true
		dot.CanCollide = false
		dot.CanTouch = false
		dot.CastShadow = false
		dot.Parent = Workspace
		anchorDotPart = dot
	end
	anchorDotPart.Position = pos

	if not linePart or not linePart.Parent then
		local beam = Instance.new("Part")
		beam.Name = "PlatinumDesyncLine"
		beam.Material = Enum.Material.Neon
		beam.Color = Color3.fromRGB(165, 228, 255)
		beam.Transparency = 0.2
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanTouch = false
		beam.CastShadow = false
		beam.Parent = Workspace
		linePart = beam
	end
end

local function updateLineToCharacter(realPos)
	if not State.ShowDotAndLine or not desyncAnchorPos or not realPos then
		if linePart then linePart.Transparency = 1 end
		if drawLine then pcall(function() drawLine.Visible = false end) end
		return
	end

	ensureDesyncVisuals(desyncAnchorPos)

	if linePart and linePart.Parent then
		local dist = (realPos - desyncAnchorPos).Magnitude
		if dist > 0.05 then
			linePart.Transparency = 0.15
			linePart.Size = Vector3.new(0.14, 0.14, dist)
			linePart.CFrame = CFrame.lookAt(desyncAnchorPos:Lerp(realPos, 0.5), realPos)
		else
			linePart.Transparency = 1
		end
	end

	if drawLine then
		local cam = Workspace.CurrentCamera
		if cam then
			pcall(function()
				local pA, onA = cam:WorldToViewportPoint(desyncAnchorPos)
				local pB, onB = cam:WorldToViewportPoint(realPos)
				if onA or onB then
					drawLine.From = Vector2.new(pA.X, pA.Y)
					drawLine.To = Vector2.new(pB.X, pB.Y)
					drawLine.Visible = true
				else
					drawLine.Visible = false
				end
			end)
		end
	end
end

--// DESYNC + RESET LOGIC (EVERY 10 SECONDS + MANUAL RESET)
local function captureDesyncSnapshot()
	local root = getRoot()
	if root then
		desyncAnchorPos = root.Position
		desyncCycleStart = os.clock()
		ensureDesyncVisuals(desyncAnchorPos)
	end
end

local function resetDesyncState()
	lastResetStamp = os.clock()
	desyncCycleStart = os.clock()
	local root = getRoot()
	desyncAnchorPos = root and root.Position or nil
	if State.DesyncEnabled and desyncAnchorPos then
		ensureDesyncVisuals(desyncAnchorPos)
	else
		clearDesyncVisuals()
	end
end

local function resetCharacterAndDesync()
	resetDesyncState()
	local char = getChar()
	local hum = getHum()
	if hum then
		pcall(function()
			hum.PlatformStand = false
			hum.Sit = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
	end
	if char then
		pcall(function()
			char:BreakJoints()
		end)
	end
end

--// ANTI-RAGDOLL
local function stepAntiRagdoll()
	if not State.AntiRagdoll then return end
	local char = getChar()
	local hum = getHum()
	local root = getRoot()
	if not char or not hum or hum.Health <= 0 then return end

	pcall(function()
		if hum.PlatformStand then hum.PlatformStand = false end
		if hum.Sit then hum.Sit = false end
		local st = hum:GetState()
		if st == Enum.HumanoidStateType.Ragdoll
			or st == Enum.HumanoidStateType.FallingDown
			or st == Enum.HumanoidStateType.Physics
		then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)

	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BallSocketConstraint") or desc:IsA("HingeConstraint") then
			pcall(function() desc.Enabled = false end)
		end
	end

	if root and root.AssemblyAngularVelocity.Magnitude > 14 then
		pcall(function() root.AssemblyAngularVelocity = Vector3.zero end)
	end
end

--// TINY PLATINUM DESYNC GUI
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "PlatinumDesyncHub"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = UiParent

local Palette = {
	Bg = Color3.fromRGB(10, 13, 20),
	Card = Color3.fromRGB(18, 24, 36),
	Header = Color3.fromRGB(24, 34, 52),
	Accent = Color3.fromRGB(92, 186, 255),
	AccentDark = Color3.fromRGB(34, 66, 108),
	Text = Color3.fromRGB(242, 248, 255),
	Muted = Color3.fromRGB(145, 166, 198),
}

local function decorate(obj, bg, strokeCol, radius)
	obj.BackgroundColor3 = bg
	local st = Instance.new("UIStroke")
	st.Color = strokeCol
	st.Thickness = 1.15
	st.Parent = obj
	if radius then
		Instance.new("UICorner", obj).CornerRadius = UDim.new(0, radius)
	end
	return st
end

local function makeDraggable(handle, target)
	local activeInp = nil
	local startPos = nil
	local startTarget = nil

	handle.InputBegan:Connect(function(inp)
		if not activeInp and (inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1) then
			activeInp = inp
			startPos = inp.Position
			startTarget = target.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(inp)
		if activeInp and inp == activeInp then
			if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseMovement then
				local d = inp.Position - startPos
				target.Position = UDim2.new(
					startTarget.X.Scale,
					startTarget.X.Offset + d.X,
					startTarget.Y.Scale,
					startTarget.Y.Offset + d.Y
				)
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(inp)
		if activeInp and inp == activeInp then
			activeInp = nil
		end
	end)
end

-- Tiny Main Window (196x214)
local MainFrame = Instance.new("Frame")
MainFrame.Name = "PlatinumDesyncWindow"
MainFrame.Size = UDim2.new(0, 196, 0, 214)
MainFrame.Position = UDim2.new(0, 14, 0.5, -107)
MainFrame.Active = true
MainFrame.Parent = ScreenGui
decorate(MainFrame, Palette.Bg, Palette.Accent, 10)

-- Reopen Pill when Closed
local ReopenBtn = Instance.new("TextButton")
ReopenBtn.Name = "ReopenPlatinumDesync"
ReopenBtn.Size = UDim2.new(0, 122, 0, 26)
ReopenBtn.Position = UDim2.new(0, 14, 0.5, -13)
ReopenBtn.Visible = false
ReopenBtn.Font = Enum.Font.GothamBlack
ReopenBtn.TextSize = 9
ReopenBtn.TextColor3 = Palette.Text
ReopenBtn.Text = "PLATINUM DESYNC"
ReopenBtn.Parent = ScreenGui
decorate(ReopenBtn, Palette.Header, Palette.Accent, 8)
makeDraggable(ReopenBtn, ReopenBtn)

-- Top Bar + Close ("X") Button
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 28)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame
decorate(TopBar, Palette.Header, Palette.AccentDark, 10)
makeDraggable(TopBar, MainFrame)

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -54, 1, 0)
TitleLbl.Position = UDim2.new(0, 8, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Font = Enum.Font.GothamBlack
TitleLbl.TextSize = 9
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.TextColor3 = Palette.Text
TitleLbl.Text = "PLATINUM DESYNC"
TitleLbl.Parent = TopBar

local TimerBadge = Instance.new("TextLabel")
TimerBadge.Size = UDim2.new(0, 26, 0, 16)
TimerBadge.Position = UDim2.new(1, -48, 0.5, -8)
TimerBadge.BackgroundColor3 = Palette.Card
TimerBadge.Font = Enum.Font.GothamBold
TimerBadge.TextSize = 8
TimerBadge.TextColor3 = Palette.Accent
TimerBadge.Text = "10s"
TimerBadge.Parent = TopBar
Instance.new("UICorner", TimerBadge).CornerRadius = UDim.new(0, 5)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 18, 0, 18)
CloseBtn.Position = UDim2.new(1, -22, 0.5, -9)
CloseBtn.Font = Enum.Font.GothamBlack
CloseBtn.TextSize = 9
CloseBtn.TextColor3 = Palette.Bg
CloseBtn.Text = "X"
CloseBtn.Parent = TopBar
decorate(CloseBtn, Palette.Accent, Palette.Text, 5)

-- Tab Bar (MAIN / RESET)
local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -12, 0, 22)
TabBar.Position = UDim2.new(0, 6, 0, 32)
TabBar.Parent = MainFrame
decorate(TabBar, Palette.Card, Palette.AccentDark, 6)

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tabLayout.Padding = UDim.new(0, 4)
tabLayout.Parent = TabBar

-- Content Scroll
local ContentScroll = Instance.new("ScrollingFrame")
ContentScroll.Size = UDim2.new(1, -12, 1, -62)
ContentScroll.Position = UDim2.new(0, 6, 0, 58)
ContentScroll.BackgroundTransparency = 1
ContentScroll.ScrollBarThickness = 2
ContentScroll.ScrollBarImageColor3 = Palette.Accent
ContentScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
ContentScroll.Parent = MainFrame

local contentLayout = Instance.new("UIListLayout")
contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
contentLayout.Padding = UDim.new(0, 4)
contentLayout.Parent = ContentScroll

contentLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	ContentScroll.CanvasSize = UDim2.new(0, 0, 0, contentLayout.AbsoluteContentSize.Y + 6)
end)

local tabButtons = {}
local rebuildTabRows

local function setTab(tabName)
	State.ActiveTab = tabName
	for name, btn in pairs(tabButtons) do
		local active = (name == tabName)
		btn.BackgroundColor3 = active and Palette.Accent or Palette.Card
		btn.TextColor3 = active and Palette.Bg or Palette.Muted
	end
	if rebuildTabRows then rebuildTabRows() end
end

for _, name in ipairs({ "MAIN", "RESET" }) do
	local tb = Instance.new("TextButton")
	tb.Size = UDim2.new(0, 86, 0, 16)
	tb.Font = Enum.Font.GothamBlack
	tb.TextSize = 8
	tb.Text = name
	tb.Parent = TabBar
	decorate(tb, Palette.Card, Palette.AccentDark, 5)
	tabButtons[name] = tb
	tb.MouseButton1Click:Connect(function()
		setTab(name)
	end)
end

local function clearContent()
	for _, child in ipairs(ContentScroll:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function addToggle(label, getter, setter, order)
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, 0, 0, 26)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 8
	btn.Parent = ContentScroll
	local st = decorate(btn, Palette.Card, Palette.AccentDark, 6)

	local function sync()
		local on = getter()
		btn.BackgroundColor3 = on and Palette.AccentDark or Palette.Card
		btn.TextColor3 = on and Palette.Text or Palette.Muted
		st.Color = on and Palette.Accent or Palette.AccentDark
		btn.Text = string.format("%s : [%s]", label, on and "ON" or "OFF")
	end
	sync()

	btn.MouseButton1Click:Connect(function()
		setter(not getter())
		sync()
	end)
end

local function addAction(label, order, fn)
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, 0, 0, 28)
	btn.Font = Enum.Font.GothamBlack
	btn.TextSize = 8
	btn.TextColor3 = Palette.Text
	btn.Text = label
	btn.Parent = ContentScroll
	decorate(btn, Palette.Header, Palette.Accent, 6)

	btn.MouseButton1Click:Connect(function()
		local msg = fn()
		if type(msg) == "string" then
			btn.Text = msg
			task.delay(1.1, function()
				if btn and btn.Parent then
					btn.Text = label
				end
			end)
		end
	end)
end

rebuildTabRows = function()
	clearContent()
	if State.ActiveTab == "MAIN" then
		addToggle("Desync (10s Cycle)", function() return State.DesyncEnabled end, function(v)
			State.DesyncEnabled = v
			if v then
				captureDesyncSnapshot()
			else
				clearDesyncVisuals()
			end
		end, 1)

		addToggle("Dot + Line Visual", function() return State.ShowDotAndLine end, function(v)
			State.ShowDotAndLine = v
			if not v then clearDesyncVisuals() end
		end, 2)

		addToggle("Speed Boost (23)", function() return State.SpeedBoost23 end, function(v)
			State.SpeedBoost23 = v
		end, 3)

		addToggle("Anti Ragdoll", function() return State.AntiRagdoll end, function(v)
			State.AntiRagdoll = v
		end, 4)

	elseif State.ActiveTab == "RESET" then
		addAction("Reset Desync Now", 1, function()
			resetDesyncState()
			return "DESYNC RESET"
		end)

		addAction("Reset Character & Desync", 2, function()
			resetCharacterAndDesync()
			return "CHAR RESET"
		end)
	end
end

-- Close & Reopen Handlers
CloseBtn.MouseButton1Click:Connect(function()
	State.Open = false
	MainFrame.Visible = false
	ReopenBtn.Visible = true
end)

ReopenBtn.MouseButton1Click:Connect(function()
	State.Open = true
	MainFrame.Visible = true
	ReopenBtn.Visible = false
end)

LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.25)
	resetDesyncState()
end)

--// MAIN LOOP
RunService.Heartbeat:Connect(function()
	stepAntiRagdoll()

	local hum = getHum()
	local root = getRoot()
	if hum and hum.Health > 0 then
		pcall(function()
			hum.WalkSpeed = State.SpeedBoost23 and State.BoostSpeedValue or 16
		end)
	end

	if State.DesyncEnabled and root then
		local elapsed = os.clock() - desyncCycleStart
		local rem = math.max(0, math.ceil(State.DesyncDuration - elapsed))
		TimerBadge.Text = tostring(rem) .. "s"

		if not desyncAnchorPos or elapsed >= State.DesyncDuration then
			resetDesyncState()
		end

		updateLineToCharacter(root.Position)
	else
		TimerBadge.Text = "OFF"
		clearDesyncVisuals()
	end
end)

setTab("MAIN")
captureDesyncSnapshot()
