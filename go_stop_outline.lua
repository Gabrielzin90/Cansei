--[[
	Go! / Stop  •  FOV 70 + contorno RGB
	Apenas visual, do lado do cliente.
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
while not player do
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	player = Players.LocalPlayer
end
local playerGui = player:WaitForChild("PlayerGui")

local GUI_NAME = "GoStopOutlineGui"
local STEP_NAME = "GoStopOutlineStep"
local CLEANUP_KEY = "__GoStopOutlineCleanup"
local TARGET_FOV = 70
local BUTTON_SIZE = 70
local DRAG_THRESHOLD = 10     -- pixels: abaixo disso conta como toque
local RGB_SPEED = 0.25        -- voltas de cor por segundo
local COLOR_INTERVAL = 1 / 30 -- atualiza o RGB 30x por segundo

-- evita duplicatas: encerra a execução anterior
local env = (getgenv and getgenv()) or _G
if env[CLEANUP_KEY] then
	pcall(env[CLEANUP_KEY])
end
local oldGui = playerGui:FindFirstChild(GUI_NAME)
if oldGui then
	oldGui:Destroy()
end

-- interface
local gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = playerGui

local button = Instance.new("TextButton")
button.Size = UDim2.fromOffset(BUTTON_SIZE, BUTTON_SIZE)
button.AnchorPoint = Vector2.new(0.5, 0.5)
button.Position = UDim2.fromScale(0.85, 0.45)
button.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
button.TextColor3 = Color3.new(1, 1, 1)
button.Font = Enum.Font.GothamBold
button.TextSize = 22
button.Text = "Go!"
button.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = button

local stroke = Instance.new("UIStroke")
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stroke.Color = Color3.new(1, 1, 1)
stroke.Thickness = 2
stroke.Parent = button

-- estado
local active = false
local originalFov
local elapsed = 0
local highlights = {} -- [Player] = Highlight
local connections = {}

local function removeHighlight(target)
	local highlight = highlights[target]
	if highlight then
		highlight:Destroy()
		highlights[target] = nil
	end
end

local function createHighlight(character)
	local highlight = Instance.new("Highlight")
	highlight.Name = "GoStopOutline"
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Adornee = character
	highlight.Parent = character
	return highlight
end

-- o mesmo passo que anima o RGB cobre respawn e jogadores novos
local function updateHighlights()
	local color = Color3.fromHSV((os.clock() * RGB_SPEED) % 1, 1, 1)
	for _, target in ipairs(Players:GetPlayers()) do
		local character = target.Character
		if character then
			local highlight = highlights[target]
			if not highlight or highlight.Parent ~= character then
				removeHighlight(target)
				highlight = createHighlight(character)
				highlights[target] = highlight
			end
			highlight.OutlineColor = color
		end
	end
end

local function step(dt)
	local camera = workspace.CurrentCamera
	if camera and camera.FieldOfView ~= TARGET_FOV then
		camera.FieldOfView = TARGET_FOV
	end

	elapsed = elapsed + dt
	if elapsed >= COLOR_INTERVAL then
		elapsed = 0
		updateHighlights()
	end
end

local function enable()
	if active then return end
	active = true
	local camera = workspace.CurrentCamera
	originalFov = camera and camera.FieldOfView
	elapsed = COLOR_INTERVAL -- contorno já no primeiro frame
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	button.Text = "Stop"
end

local function disable()
	if not active then return end
	active = false
	RunService:UnbindFromRenderStep(STEP_NAME)

	for target in pairs(highlights) do
		removeHighlight(target)
	end

	local camera = workspace.CurrentCamera
	if camera and originalFov then
		camera.FieldOfView = originalFov
	end
	button.Text = "Go!"
end

-- toque e arraste
local dragInput, dragStart, startCenter
local dragged = false

table.insert(connections, button.InputBegan:Connect(function(input)
	local kind = input.UserInputType
	if dragInput or input.UserInputState ~= Enum.UserInputState.Begin then return end
	if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then return end

	dragInput = input
	dragged = false
	dragStart = input.Position
	startCenter = button.AbsolutePosition + button.AbsoluteSize / 2 - gui.AbsolutePosition
end))

table.insert(connections, UserInputService.InputChanged:Connect(function(input)
	if not dragInput then return end
	local mouseDrag = dragInput.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseMovement
	if input ~= dragInput and not mouseDrag then return end

	local delta = input.Position - dragStart
	if not dragged and delta.Magnitude < DRAG_THRESHOLD then return end
	dragged = true

	local screen = gui.AbsoluteSize
	local half = BUTTON_SIZE / 2
	local x = math.clamp(startCenter.X + delta.X, half, screen.X - half)
	local y = math.clamp(startCenter.Y + delta.Y, half, screen.Y - half)
	button.Position = UDim2.fromScale(x / screen.X, y / screen.Y)
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if not dragInput then return end
	local sameMouse = dragInput.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseButton1
	if input ~= dragInput and not sameMouse then return end
	dragInput = nil

	if not dragged and input.UserInputState ~= Enum.UserInputState.Cancel then
		if active then
			disable()
		else
			enable()
		end
	end
end))

table.insert(connections, Players.PlayerRemoving:Connect(removeHighlight))

env[CLEANUP_KEY] = function()
	disable()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	gui:Destroy()
	env[CLEANUP_KEY] = nil
end
