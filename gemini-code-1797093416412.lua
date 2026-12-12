local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local playerGui = player:WaitForChild("PlayerGui")

local existing = playerGui:FindFirstChild("MM2DroneHubUI")
if existing then
	existing:Destroy()
end

local state = {
	espEnabled = false,
	droneEnabled = false,
	droneSpeed = 45,
	menuOpen = true
}

local highlights = {}
local droneModel = nil
local droneCFrame = CFrame.new()
local savedWalkSpeed = 16
local savedJumpPower = 50

-- === ESP НА НОЖ И ПУШКУ ===
local function clearHighlights()
	for plr, hl in pairs(highlights) do
		if hl and hl.Parent then hl:Destroy() end
		highlights[plr] = nil
	end
end

local function hasToolNamed(plr, targetLower)
	local bp = plr:FindFirstChildOfClass("Backpack")
	if bp then
		for _, item in ipairs(bp:GetChildren()) do
			if item:IsA("Tool") and string.find(string.lower(item.Name), targetLower, 1, true) then
				return true
			end
		end
	end
	if plr.Character then
		for _, item in ipairs(plr.Character:GetChildren()) do
			if item:IsA("Tool") and string.find(string.lower(item.Name), targetLower, 1, true) then
				return true
			end
		end
	end
	return false
end

local function refreshESP()
	clearHighlights()
	if not state.espEnabled then return end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and plr.Character then
			local color
			if hasToolNamed(plr, "knife") then
				color = Color3.fromRGB(255, 55, 75)
			elseif hasToolNamed(plr, "gun") then
				color = Color3.fromRGB(65, 150, 255)
			end

			if color then
				local hl = Instance.new("Highlight")
				hl.Name = "MM2RoleHighlight"
				hl.FillColor = color
				hl.OutlineColor = Color3.fromRGB(255, 255, 255)
				hl.FillTransparency = 0.45
				hl.OutlineTransparency = 0
				hl.Adornee = plr.Character
				hl.Parent = plr.Character
				highlights[plr] = hl
			end
		end
	end
end

-- === НОРМАЛЬНАЯ СБОРКА ТАКТИЧЕСКОГО ДРОНА (БЕЗ ЗВУКОВ) ===
local function addDronePart(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function createTacticalDrone(spawnCFrame)
	local model = Instance.new("Model")
	model.Name = "TacticalSilentDrone"

	local origin = CFrame.new(0, 0, 0)
	local oliveBody = Color3.fromRGB(82, 102, 76)
	local darkTrim = Color3.fromRGB(36, 42, 38)
	local sensorGreen = Color3.fromRGB(25, 255, 75)

	-- Центральный корпус
	local core = addDronePart(model, "CoreBody", Vector3.new(1.2, 0.52, 2.3), origin, oliveBody)
	addDronePart(model, "TopDeck", Vector3.new(0.84, 0.16, 1.75), origin * CFrame.new(0, 0.32, 0.05), darkTrim)
	addDronePart(model, "NoseCap", Vector3.new(1.05, 0.46, 0.45), origin * CFrame.new(0, -0.02, -1.2), oliveBody)

	-- Зелёный передний глазок/сенсор
	addDronePart(model, "GreenSensor", Vector3.new(0.42, 0.28, 0.14), origin * CFrame.new(0, -0.02, -1.42), sensorGreen, Enum.Material.Neon)

	-- Нижний модуль и ствол/датчик
	addDronePart(model, "UnderMount", Vector3.new(0.3, 0.24, 0.35), origin * CFrame.new(0, -0.35, -0.65), darkTrim, Enum.Material.Metal)
	addDronePart(model, "UnderBarrel", Vector3.new(0.12, 0.12, 0.85), origin * CFrame.new(0, -0.44, -0.95) * CFrame.Angles(math.rad(-12), 0, 0), darkTrim, Enum.Material.Metal)

	-- 4 защитных кольца по углам + штанги + лопасти
	local rotorOffsets = {
		Vector3.new(-1.75, 0.16, -1.15),
		Vector3.new(1.75, 0.16, -1.15),
		Vector3.new(-1.85, 0.16, 1.25),
		Vector3.new(1.85, 0.16, 1.25)
	}

	for idx, offset in ipairs(rotorOffsets) do
		-- Штанга от корпуса к кольцу
		local startPt = Vector3.new(offset.X * 0.28, 0.05, offset.Z * 0.7)
		local endPt = offset
		local dir = endPt - startPt
		local dist = dir.Magnitude
		local midCf = CFrame.lookAt((startPt + endPt) * 0.5, endPt)
		addDronePart(model, "Arm_" .. idx, Vector3.new(0.16, 0.16, dist), midCf, darkTrim, Enum.Material.Metal)

		-- Кольцо из 16 сегментов
		local radius = 0.95
		local segments = 16
		local segLen = (2 * math.pi * radius / segments) * 1.08
		for s = 1, segments do
			local angle = (s / segments) * math.pi * 2
			local segCf = CFrame.new(offset)
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 0, radius)
			addDronePart(model, "Ring_" .. idx .. "_" .. s, Vector3.new(segLen, 0.24, 0.22), segCf, darkTrim)
		end

		-- Лопасти внутри кольца
		for b = 1, 3 do
			local bAngle = (b / 3) * math.pi
			local bladeCf = CFrame.new(offset) * CFrame.Angles(0, bAngle, 0)
			addDronePart(model, "Blade_" .. idx .. "_" .. b, Vector3.new(radius * 1.72, 0.04, 0.1), bladeCf, oliveBody)
		end
	end

	model.PrimaryPart = core
	model.Parent = workspace
	model:PivotTo(spawnCFrame)
	return model, core
end

local function stopDrone()
	state.droneEnabled = false
	if droneModel then
		droneModel:Destroy()
		droneModel = nil
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = savedWalkSpeed
		hum.JumpPower = savedJumpPower
		camera.CameraSubject = hum
	end
end

local function startDrone()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return end

	if droneModel then
		droneModel:Destroy()
	end

	savedWalkSpeed = hum.WalkSpeed
	savedJumpPower = hum.JumpPower
	hum.WalkSpeed = 0
	hum.JumpPower = 0

	local startCf = hrp.CFrame * CFrame.new(0, 3.5, -3)
	local model, core = createTacticalDrone(startCf)
	droneCFrame = startCf
	camera.CameraSubject = core
	state.droneEnabled = true
end

-- === GUI ===
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MM2DroneHubUI"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 300, 0, 250)
mainFrame.Position = UDim2.new(0.5, -150, 0.5, -125)
mainFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = mainFrame

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 105, 180)
stroke.Thickness = 1.5
stroke.Parent = mainFrame

local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 36)
topBar.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 12)
topCorner.Parent = topBar

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -16, 1, 0)
title.Position = UDim2.new(0, 12, 0, 0)
title.BackgroundTransparency = 1
title.Text = "MM2 // TACTICAL DRONE & ESP"
title.TextColor3 = Color3.fromRGB(255, 140, 200)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = topBar

local dragging, dragInput, dragStart, startPos
topBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)

topBar.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		dragInput = input
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if input == dragInput and dragging then
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end
end)

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -24, 1, -48)
content.Position = UDim2.new(0, 12, 0, 42)
content.BackgroundTransparency = 1
content.Parent = mainFrame

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = content

local function makeButton(text, order)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 36)
	btn.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
	btn.TextColor3 = Color3.fromRGB(235, 235, 245)
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 13
	btn.Text = text
	btn.LayoutOrder = order
	btn.Parent = content

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = btn
	return btn
end

local droneBtn = makeButton("Silent Drone [V]: OFF", 1)
local function toggleDroneUI()
	if state.droneEnabled then
		stopDrone()
		droneBtn.Text = "Silent Drone [V]: OFF"
		droneBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
	else
		startDrone()
		droneBtn.Text = "Silent Drone [V]: ON"
		droneBtn.BackgroundColor3 = Color3.fromRGB(215, 75, 145)
	end
end
droneBtn.MouseButton1Click:Connect(toggleDroneUI)

local speedPresets = {30, 45, 75}
local speedIdx = 2
local speedBtn = makeButton("Drone Speed: 45", 2)
speedBtn.MouseButton1Click:Connect(function()
	speedIdx = (speedIdx % #speedPresets) + 1
	state.droneSpeed = speedPresets[speedIdx]
	speedBtn.Text = "Drone Speed: " .. tostring(state.droneSpeed)
end)

local espBtn = makeButton("MM2 Role ESP: OFF", 3)
espBtn.MouseButton1Click:Connect(function()
	state.espEnabled = not state.espEnabled
	espBtn.Text = "MM2 Role ESP: " .. (state.espEnabled and "ON" or "OFF")
	espBtn.BackgroundColor3 = state.espEnabled and Color3.fromRGB(215, 75, 145) or Color3.fromRGB(40, 40, 52)
	refreshESP()
end)

local hint = Instance.new("TextLabel")
hint.Size = UDim2.new(1, 0, 0, 20)
hint.BackgroundTransparency = 1
hint.Text = "[V] — дрон | [RightShift] — меню"
hint.TextColor3 = Color3.fromRGB(150, 150, 170)
hint.Font = Enum.Font.Gotham
hint.TextSize = 11
hint.LayoutOrder = 4
hint.Parent = content

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.RightShift then
		state.menuOpen = not state.menuOpen
		mainFrame.Visible = state.menuOpen
	elseif input.KeyCode == Enum.KeyCode.V then
		toggleDroneUI()
	end
end)

RunService.RenderStepped:Connect(function(dt)
	if not state.droneEnabled or not droneModel or not droneModel.Parent then return end

	local moveDir = Vector3.zero
	local look = camera.CFrame.LookVector
	local right = camera.CFrame.RightVector

	if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += look end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= look end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += right end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= right end
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir += Vector3.new(0, 1, 0) end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then moveDir -= Vector3.new(0, 1, 0) end

	local currentPos = droneCFrame.Position
	if moveDir.Magnitude > 0 then
		currentPos += moveDir.Unit * state.droneSpeed * dt
	end

	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude > 0.001 then
		droneCFrame = CFrame.lookAt(currentPos, currentPos + flatLook.Unit)
	else
		droneCFrame = CFrame.new(currentPos)
	end

	droneModel:PivotTo(droneCFrame)
end)

task.spawn(function()
	while true do
		task.wait(2)
		if state.espEnabled then
			refreshESP()
		end
	end
end)

player.CharacterAdded:Connect(function()
	if state.droneEnabled then
		stopDrone()
		droneBtn.Text = "Silent Drone [V]: OFF"
		droneBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
	end
end)