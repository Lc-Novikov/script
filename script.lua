--[[
    BLACKPAIN - Interfaz y estructura base (Corregida)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local player = Players.LocalPlayer

local character, root, humanoid

local function UpdateCharacter()
	character = player.Character or player.CharacterAdded:Wait()
	root = character:WaitForChild("HumanoidRootPart", 5)
	humanoid = character:WaitForChild("Humanoid", 5)
end
UpdateCharacter()

player.CharacterAdded:Connect(function()
	task.wait(0.5)
	UpdateCharacter()
end)

-- ====================== SETTINGS ======================
local Settings = {
	AutoMode = false,
	SecondaryMode = false,
	CombatMode = false,
	FarmMode = false,
	MoveMode = "TP_TP", -- TP_TP | TP_Walk | Walk_Walk | TP_Fast
	MinFilter = 0,
	AutoLoad = true,
	Optimizer = true,
	StepDelay = 1.5,
	Range = 22,
	FastSpeed = 75
}

local FILE = "BlackPain_Config.json"
local originalShadows = Lighting.GlobalShadows
local originalQuality = settings().Rendering.QualityLevel

local function Save()
	pcall(function()
		if writefile then
			writefile(FILE, HttpService:JSONEncode(Settings))
		end
	end)
end

local function Load()
	pcall(function()
		if isfile and readfile and isfile(FILE) then
			local data = HttpService:JSONDecode(readfile(FILE))
			if type(data) == "table" then
				for k, v in pairs(data) do
					if Settings[k] ~= nil then
						Settings[k] = v
					end
				end
			end
		end
	end)
end
Load()

-- ====================== OPTIMIZER ======================
local function ApplyOptimizer(state: boolean)
	pcall(function()
		if state then
			settings().Rendering.QualityLevel = 1
			Lighting.GlobalShadows = false
			for _, v in ipairs(workspace:GetDescendants()) do
				if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Fire") or v:IsA("Smoke") then
					v.Enabled = false
				end
			end
		else
			settings().Rendering.QualityLevel = originalQuality
			Lighting.GlobalShadows = originalShadows
		end
	end)
end

if Settings.Optimizer then
	ApplyOptimizer(true)
end

-- ====================== GUI ======================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BlackPain"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = player:WaitForChild("PlayerGui")

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 540, 0, 510)
Main.Position = UDim2.new(0.5, -270, 0.5, -255)
Main.BackgroundColor3 = Color3.fromRGB(12, 10, 18)
Main.BorderSizePixel = 0
Main.Parent = ScreenGui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 14)

local Top = Instance.new("Frame")
Top.Size = UDim2.new(1, 0, 0, 46)
Top.BackgroundColor3 = Color3.fromRGB(20, 16, 30)
Top.BorderSizePixel = 0
Top.Parent = Main
Instance.new("UICorner", Top).CornerRadius = UDim.new(0, 14)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 1, 0)
Title.BackgroundTransparency = 1
Title.Text = "BLACKPAIN"
Title.TextColor3 = Color3.fromRGB(195, 125, 255)
Title.Font = Enum.Font.GothamBlack
Title.TextSize = 24
Title.Parent = Top

-- Tabs
local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -16, 0, 32)
TabBar.Position = UDim2.new(0, 8, 0, 54)
TabBar.BackgroundTransparency = 1
TabBar.Parent = Main

local function MakeTab(text: string, x: number): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.19, 0, 1, 0)
	b.Position = UDim2.new(x, 0, 0, 0)
	b.BackgroundColor3 = Color3.fromRGB(32, 26, 48)
	b.Text = text
	b.TextColor3 = Color3.fromRGB(230, 230, 230)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.Parent = TabBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	return b
end

local Tab1 = MakeTab("Principal", 0)
local Tab2 = MakeTab("Jugadores", 0.20)
local Tab3 = MakeTab("Farm", 0.40)
local Tab4 = MakeTab("Lista", 0.60)
local Tab5 = MakeTab("Ajustes", 0.80)

local Pages = {}
local function MakePage(): Frame
	local p = Instance.new("Frame")
	p.Size = UDim2.new(1, -16, 1, -100)
	p.Position = UDim2.new(0, 8, 0, 94)
	p.BackgroundTransparency = 1
	p.Visible = false
	p.Parent = Main
	return p
end

Pages.Auto = MakePage()
Pages.Players = MakePage()
Pages.Farm = MakePage()
Pages.List = MakePage()
Pages.Settings = MakePage()
Pages.Auto.Visible = true

local function BigButton(parent: GuiObject, text: string, y: number, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.94, 0, 0, 42)
	b.Position = UDim2.new(0.03, 0, y, 0)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.Parent = parent
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	return b
end

-- ====================== PRINCIPAL PAGE ======================
local AutoBtn = BigButton(
	Pages.Auto,
	Settings.AutoMode and "AUTO CICLO  •  ON" or "AUTO CICLO  •  OFF",
	0.02,
	Settings.AutoMode and Color3.fromRGB(100, 40, 170) or Color3.fromRGB(55, 25, 45)
)

local MinBox = Instance.new("TextBox")
MinBox.Size = UDim2.new(0.94, 0, 0, 34)
MinBox.Position = UDim2.new(0.03, 0, 0.14, 0)
MinBox.BackgroundColor3 = Color3.fromRGB(28, 22, 42)
MinBox.Text = tostring(Settings.MinFilter)
MinBox.PlaceholderText = "Filtro mínimo (0 = todos)"
MinBox.TextColor3 = Color3.new(1, 1, 1)
MinBox.Font = Enum.Font.Gotham
MinBox.TextSize = 13
MinBox.Parent = Pages.Auto
Instance.new("UICorner", MinBox).CornerRadius = UDim.new(0, 7)

local ModeTitle = Instance.new("TextLabel")
ModeTitle.Size = UDim2.new(0.94, 0, 0, 20)
ModeTitle.Position = UDim2.new(0.03, 0, 0.25, 0)
ModeTitle.BackgroundTransparency = 1
ModeTitle.Text = "Modo de movimiento:"
ModeTitle.TextColor3 = Color3.fromRGB(190, 190, 210)
ModeTitle.Font = Enum.Font.Gotham
ModeTitle.TextSize = 13
ModeTitle.TextXAlignment = Enum.TextXAlignment.Left
ModeTitle.Parent = Pages.Auto

-- Declaramos Status antes de ModeButton para evitar errores de alcance (scope)
local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(0.94, 0, 0, 24)
Status.Position = UDim2.new(0.03, 0, 0.92, 0)
Status.BackgroundTransparency = 1
Status.Text = "Estado: Listo"
Status.TextColor3 = Color3.fromRGB(140, 255, 170)
Status.Font = Enum.Font.Gotham
Status.TextSize = 13
Status.Parent = Pages.Auto

local modeButtons: { [string]: TextButton } = {}

local function RefreshModeButtons(activeMode: string)
	for modeKey, button in pairs(modeButtons) do
		button.BackgroundColor3 = (modeKey == activeMode)
			and Color3.fromRGB(115, 55, 195)
			or Color3.fromRGB(40, 32, 55)
	end
end

local function ModeButton(text: string, mode: string, x: number, y: number)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.45, 0, 0, 30)
	b.Position = UDim2.new(x, 0, y, 0)
	b.BackgroundColor3 = Settings.MoveMode == mode and Color3.fromRGB(115, 55, 195) or Color3.fromRGB(40, 32, 55)
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.Parent = Pages.Auto
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)

	modeButtons[mode] = b

	b.MouseButton1Click:Connect(function()
		Settings.MoveMode = mode
		Save()
		RefreshModeButtons(mode)
		Status.Text = "Modo: " .. text
	end)
end

ModeButton("TP + TP", "TP_TP", 0.03, 0.32)
ModeButton("TP + Caminar", "TP_Walk", 0.52, 0.32)
ModeButton("Caminar + Caminar", "Walk_Walk", 0.03, 0.41)
ModeButton("TP + Veloz", "TP_Fast", 0.52, 0.41)

-- ====================== JUGADORES ======================
local CombatBtn = BigButton(
	Pages.Players,
	Settings.CombatMode and "MODO COMBATE  •  ON" or "MODO COMBATE  •  OFF",
	0.05,
	Settings.CombatMode and Color3.fromRGB(160, 40, 55) or Color3.fromRGB(50, 28, 38)
)
local SecondaryBtn = BigButton(
	Pages.Players,
	Settings.SecondaryMode and "MODO SECUNDARIO  •  ON" or "MODO SECUNDARIO  •  OFF",
	0.20,
	Settings.SecondaryMode and Color3.fromRGB(140, 50, 180) or Color3.fromRGB(48, 30, 58)
)

-- ====================== FARM ======================
local FarmBtn = BigButton(
	Pages.Farm,
	Settings.FarmMode and "AUTO ESTACIÓN  •  ON" or "AUTO ESTACIÓN  •  OFF",
	0.08,
	Settings.FarmMode and Color3.fromRGB(40, 110, 160) or Color3.fromRGB(40, 40, 50)
)

-- ====================== LISTA ======================
local Scroll = Instance.new("ScrollingFrame")
Scroll.Size = UDim2.new(1, 0, 1, 0)
Scroll.BackgroundTransparency = 1
Scroll.ScrollBarThickness = 4
Scroll.ScrollBarImageColor3 = Color3.fromRGB(150, 80, 255)
Scroll.Parent = Pages.List
local ListLayout = Instance.new("UIListLayout")
ListLayout.Padding = UDim.new(0, 5)
ListLayout.Parent = Scroll

-- ====================== AJUSTES ======================
local OptBtn = BigButton(
	Pages.Settings,
	Settings.Optimizer and "Optimizador  •  ON" or "Optimizador  •  OFF",
	0.05,
	Settings.Optimizer and Color3.fromRGB(40, 100, 155) or Color3.fromRGB(40, 35, 50)
)
local LoadBtn = BigButton(
	Pages.Settings,
	Settings.AutoLoad and "Auto Load  •  ON" or "Auto Load  •  OFF",
	0.20,
	Settings.AutoLoad and Color3.fromRGB(40, 120, 100) or Color3.fromRGB(40, 35, 50)
)
local SaveBtn = BigButton(Pages.Settings, "Guardar Configuración", 0.35, Color3.fromRGB(100, 50, 165))

-- ====================== FUNCIONES DE NAVEGACIÓN DE MODELO ======================
local function MoveToTarget(targetCF: CFrame, mode: string)
	if not character or not humanoid then
		return
	end
	if mode == "TP_TP" or mode == "TP_Walk" or mode == "TP_Fast" then
		character:PivotTo(targetCF)
	elseif mode == "Walk_Walk" then
		humanoid:MoveTo(targetCF.Position)
		humanoid.MoveToFinished:Wait()
	end
end

local function ReturnToSpawn(mode: string)
	if not character or not humanoid then
		return
	end
	local spawn = workspace:FindFirstChild("SpawnLocation") or workspace:FindFirstChild("Spawn")
	if not spawn or not spawn:IsA("BasePart") then
		return
	end

	if mode == "TP_TP" then
		character:PivotTo(spawn.CFrame + Vector3.new(0, 5, 0))
	elseif mode == "TP_Walk" or mode == "Walk_Walk" then
		humanoid:MoveTo(spawn.Position)
		humanoid.MoveToFinished:Wait()
	elseif mode == "TP_Fast" then
		local oldSpeed = humanoid.WalkSpeed
		humanoid.WalkSpeed = Settings.FastSpeed
		humanoid:MoveTo(spawn.Position)
		humanoid.MoveToFinished:Wait()
		humanoid.WalkSpeed = oldSpeed
	end
end

local function GetWorldItems()
	local items = {}
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("BasePart") and obj:GetAttribute("Collectible") then
			table.insert(items, {
				Part = obj,
				Name = obj.Name,
				Value = tonumber(obj:GetAttribute("Value")) or 0
			})
		elseif obj:IsA("Model") and obj:GetAttribute("Collectible") then
			local part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
			if part then
				table.insert(items, {
					Part = part,
					Name = obj.Name,
					Value = tonumber(obj:GetAttribute("Value")) or 0
				})
			end
		end
	end
	return items
end

local function UpdateList()
	for _, child in ipairs(Scroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local items = GetWorldItems()
	Scroll.CanvasSize = UDim2.new(0, 0, 0, #items * 48)

	for _, data in ipairs(items) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, 42)
		row.BackgroundColor3 = Color3.fromRGB(28, 22, 42)
		row.Parent = Scroll
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 7)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.67, 0, 1, 0)
		lbl.Position = UDim2.new(0.03, 0, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = data.Name .. " [" .. tostring(data.Value) .. "]"
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local go = Instance.new("TextButton")
		go.Size = UDim2.new(0.26, 0, 0.7, 0)
		go.Position = UDim2.new(0.71, 0, 0.15, 0)
		go.BackgroundColor3 = Color3.fromRGB(120, 55, 200)
		go.Text = "IR"
		go.TextColor3 = Color3.new(1, 1, 1)
		go.Font = Enum.Font.GothamBold
		go.TextSize = 12
		go.Parent = row
		Instance.new("UICorner", go).CornerRadius = UDim.new(0, 6)

		go.MouseButton1Click:Connect(function()
			if data.Part and data.Part.Parent and character then
				character:PivotTo(data.Part.CFrame + Vector3.new(0, 5, 0))
				Status.Text = "Movido → " .. data.Name
			end
		end)
	end
end

-- Detector de proximidad (operador ~= corregido, sin barra invertida)
local rangeConn: RBXScriptConnection?
local function ToggleRangeWatcher(state: boolean)
	if rangeConn then
		rangeConn:Disconnect()
		rangeConn = nil
	end
	if state then
		rangeConn = RunService.Heartbeat:Connect(function()
			if not root then
				return
			end
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= player and plr.Character then
					local otherRoot = plr.Character:FindFirstChild("HumanoidRootPart")
					if otherRoot and otherRoot:IsA("BasePart") then
						local dist = (otherRoot.Position - root.Position).Magnitude
						if dist <= Settings.Range then
							Status.Text = "Cerca de: " .. plr.Name
						end
					end
				end
			end
		end)
	end
end

-- Bucle principal de estado
local mainLoop: thread?
local function StartLoop()
	if mainLoop then
		task.cancel(mainLoop)
		mainLoop = nil
	end
	mainLoop = task.spawn(function()
		while Settings.AutoMode or Settings.SecondaryMode or Settings.FarmMode do
			if not root or not humanoid then
				task.wait(1)
				UpdateCharacter()
			end

			if Settings.FarmMode then
				for _, v in ipairs(workspace:GetDescendants()) do
					if v:IsA("BasePart") and v.Name:lower():find("station") then
						MoveToTarget(v.CFrame + Vector3.new(0, 3, 0), Settings.MoveMode)
						break
					end
				end
			end

			if Settings.AutoMode then
				local items = GetWorldItems()
				for _, data in ipairs(items) do
					if not Settings.AutoMode then
						break
					end
					if data.Part and data.Part.Parent and data.Value >= Settings.MinFilter then
						Status.Text = "Procesando: " .. data.Name
						MoveToTarget(data.Part.CFrame + Vector3.new(0, 5, 0), Settings.MoveMode)
						task.wait(Settings.StepDelay)
						ReturnToSpawn(Settings.MoveMode)
						task.wait(0.6)
					end
				end
			end

			task.wait(0.35)
		end
		Status.Text = "Estado: Listo"
	end)
end

-- ====================== BOTONES ======================
AutoBtn.MouseButton1Click:Connect(function()
	Settings.AutoMode = not Settings.AutoMode
	AutoBtn.BackgroundColor3 = Settings.AutoMode and Color3.fromRGB(100, 40, 170) or Color3.fromRGB(55, 25, 45)
	AutoBtn.Text = Settings.AutoMode and "AUTO CICLO  •  ON" or "AUTO CICLO  •  OFF"
	Save()
	if Settings.AutoMode or Settings.SecondaryMode or Settings.FarmMode then
		StartLoop()
	end
end)

SecondaryBtn.MouseButton1Click:Connect(function()
	Settings.SecondaryMode = not Settings.SecondaryMode
	SecondaryBtn.BackgroundColor3 = Settings.SecondaryMode and Color3.fromRGB(140, 50, 180) or Color3.fromRGB(48, 30, 58)
	SecondaryBtn.Text = Settings.SecondaryMode and "MODO SECUNDARIO  •  ON" or "MODO SECUNDARIO  •  OFF"
	Save()
	if Settings.AutoMode or Settings.SecondaryMode or Settings.FarmMode then
		StartLoop()
	end
end)

CombatBtn.MouseButton1Click:Connect(function()
	Settings.CombatMode = not Settings.CombatMode
	CombatBtn.BackgroundColor3 = Settings.CombatMode and Color3.fromRGB(160, 40, 55) or Color3.fromRGB(50, 28, 38)
	CombatBtn.Text = Settings.CombatMode and "MODO COMBATE  •  ON" or "MODO COMBATE  •  OFF"
	ToggleRangeWatcher(Settings.CombatMode)
	Save()
end)

FarmBtn.MouseButton1Click:Connect(function()
	Settings.FarmMode = not Settings.FarmMode
	FarmBtn.BackgroundColor3 = Settings.FarmMode and Color3.fromRGB(40, 110, 160) or Color3.fromRGB(40, 40, 50)
	FarmBtn.Text = Settings.FarmMode and "AUTO ESTACIÓN  •  ON" or "AUTO ESTACIÓN  •  OFF"
	Save()
	if Settings.AutoMode or Settings.SecondaryMode or Settings.FarmMode then
		StartLoop()
	end
end)

OptBtn.MouseButton1Click:Connect(function()
	Settings.Optimizer = not Settings.Optimizer
	OptBtn.BackgroundColor3 = Settings.Optimizer and Color3.fromRGB(40, 100, 155) or Color3.fromRGB(40, 35, 50)
	OptBtn.Text = Settings.Optimizer and "Optimizador  •  ON" or "Optimizador  •  OFF"
	ApplyOptimizer(Settings.Optimizer)
	Save()
end)

LoadBtn.MouseButton1Click:Connect(function()
	Settings.AutoLoad = not Settings.AutoLoad
	LoadBtn.BackgroundColor3 = Settings.AutoLoad and Color3.fromRGB(40, 120, 100) or Color3.fromRGB(40, 35, 50)
	LoadBtn.Text = Settings.AutoLoad and "Auto Load  •  ON" or "Auto Load  •  OFF"
	Save()
end)

SaveBtn.MouseButton1Click:Connect(function()
	Save()
	Status.Text = "Configuración guardada"
end)

MinBox.FocusLost:Connect(function()
	local n = tonumber(MinBox.Text)
	if n then
		Settings.MinFilter = n
		Save()
	else
		MinBox.Text = tostring(Settings.MinFilter)
	end
end)

-- Tabs
local function Show(page: Frame)
	for _, p in pairs(Pages) do
		p.Visible = false
	end
	page.Visible = true
	if page == Pages.List then
		UpdateList()
	end
end

Tab1.MouseButton1Click:Connect(function() Show(Pages.Auto) end)
Tab2.MouseButton1Click:Connect(function() Show(Pages.Players) end)
Tab3.MouseButton1Click:Connect(function() Show(Pages.Farm) end)
Tab4.MouseButton1Click:Connect(function() Show(Pages.List) end)
Tab5.MouseButton1Click:Connect(function() Show(Pages.Settings) end)

-- Refresco periódico de la pestaña Lista
task.spawn(function()
	while true do
		if Pages.List.Visible then
			pcall(UpdateList)
		end
		task.wait(3.5)
	end
end)

-- Auto Load
if Settings.AutoLoad and (Settings.AutoMode or Settings.SecondaryMode or Settings.FarmMode) then
	task.wait(2)
	StartLoop()
end
if Settings.CombatMode then
	ToggleRangeWatcher(true)
end

print("Script base cargado correctamente")
