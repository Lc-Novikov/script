--[[
	BLACKPAIN v2  |  LocalScript  ->  StarterPlayer > StarterPlayerScripts

	Para TU juego en Roblox Studio:
	  • Objetos recolectables: ponles el Tag "Collectible" (o el atributo Collectible = true)
	    y opcionalmente el atributo Value (número).
	  • Estación de farm: ponle el Tag "Station" (o nómbrala "Station").
	  • Guardado de ajustes: agrega también BlackPainServer.lua en ServerScriptService.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ====================== CONSTANTES ======================
local COLLECTIBLE_TAG = "Collectible"
local STATION_TAG = "Station"

local Theme = {
	Bg = Color3.fromRGB(14, 12, 22),
	Bar = Color3.fromRGB(22, 18, 34),
	Panel = Color3.fromRGB(28, 22, 42),
	Off = Color3.fromRGB(42, 35, 58),
	Accent = Color3.fromRGB(135, 75, 220),
	Text = Color3.fromRGB(235, 235, 245),
	Muted = Color3.fromRGB(160, 160, 185),
	Good = Color3.fromRGB(130, 235, 165),
	Warn = Color3.fromRGB(240, 190, 90),
	Danger = Color3.fromRGB(235, 80, 100),
	Title = Color3.fromRGB(195, 125, 255),
}

local MODES = {
	{ key = "TP_TP", label = "TP + TP" },
	{ key = "TP_Walk", label = "TP + Caminar" },
	{ key = "Walk_Walk", label = "Caminar + Caminar" },
	{ key = "TP_Fast", label = "TP + Veloz" },
}
local VALID_MODE = {}
for _, m in MODES do
	VALID_MODE[m.key] = true
end

-- ====================== AJUSTES ======================
local DEFAULTS = {
	AutoMode = false,
	SecondaryMode = false,
	CombatMode = false,
	FarmMode = false,
	MoveMode = "TP_TP",
	MinFilter = 0,
	AutoLoad = true,
	Optimizer = true,
	StepDelay = 1.5,
	Range = 22,
	FastSpeed = 75,
}
local Settings = table.clone(DEFAULTS)

local LIMITS = {
	MinFilter = { 0, 1e9 },
	StepDelay = { 0.1, 10 },
	Range = { 5, 200 },
	FastSpeed = { 16, 150 },
}

-- Persistencia opcional (necesita BlackPainServer.lua)
local remote = ReplicatedStorage:WaitForChild("BlackPainConfig", 3)

local saveToken = 0
local function Save(): boolean
	if not remote then
		return false
	end
	saveToken += 1
	local mine = saveToken
	task.delay(1, function() -- debounce: solo guarda el último cambio
		if mine == saveToken then
			pcall(function()
				remote:InvokeServer("save", Settings)
			end)
		end
	end)
	return true
end

local function Load()
	if not remote then
		return
	end
	local ok, data = pcall(function()
		return remote:InvokeServer("load")
	end)
	if not ok or type(data) ~= "table" then
		return
	end
	for key, value in data do
		local default = DEFAULTS[key]
		if default ~= nil and type(value) == type(default) then
			if key == "MoveMode" and not VALID_MODE[value] then
				continue
			end
			if LIMITS[key] then
				value = math.clamp(value, LIMITS[key][1], LIMITS[key][2])
			end
			Settings[key] = value
		end
	end
	if not Settings.AutoLoad then -- Auto Load apagado: arranca todo en OFF
		Settings.AutoMode, Settings.FarmMode, Settings.CombatMode = false, false, false
	end
end
Load()

-- ====================== ESTADO / UTILIDADES ======================
local UI = {} -- referencias a la interfaz (se llenan más abajo)

local function setStatus(text: string, color: Color3?)
	if UI.Status then
		UI.Status.Text = "Estado: " .. text
		UI.Status.TextColor3 = color or Theme.Good
	end
end

local function getRoot(): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getHumanoid(): Humanoid?
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function resolvePart(obj: Instance): BasePart?
	if obj:IsA("BasePart") then
		return obj
	end
	if obj:IsA("Model") then
		return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

-- Soporte para el atributo Collectible: se convierte en Tag una sola vez (sin escanear en cada ciclo)
local function adopt(obj: Instance)
	if obj:GetAttribute("Collectible") then
		CollectionService:AddTag(obj, COLLECTIBLE_TAG)
	end
end
for _, obj in workspace:GetDescendants() do
	adopt(obj)
end
local adoptConn = workspace.DescendantAdded:Connect(adopt)

local function GetItems()
	local items = {}
	for _, obj in CollectionService:GetTagged(COLLECTIBLE_TAG) do
		local part = resolvePart(obj)
		if part and part:IsDescendantOf(workspace) then
			table.insert(items, {
				Part = part,
				Name = obj.Name,
				Value = tonumber(obj:GetAttribute("Value")) or 0,
			})
		end
	end
	table.sort(items, function(a, b)
		return a.Value > b.Value
	end)
	return items
end

local stationCache: BasePart?
local lastStationScan = 0
local function findStation(): BasePart?
	if stationCache and stationCache.Parent then
		return stationCache
	end
	for _, obj in CollectionService:GetTagged(STATION_TAG) do
		local part = resolvePart(obj)
		if part then
			stationCache = part
			return part
		end
	end
	if os.clock() - lastStationScan > 5 then -- escaneo completo, máximo cada 5 s
		lastStationScan = os.clock()
		for _, obj in workspace:GetDescendants() do
			if obj:IsA("BasePart") and obj.Name:lower():find("station") then
				stationCache = obj
				return obj
			end
		end
	end
	return nil
end

-- ====================== MOVIMIENTO ======================
local loopToken = 0

local function walkTo(position: Vector3, speed: number?, timeout: number, token: number)
	local hum = getHumanoid()
	if not hum then
		return
	end
	local oldSpeed = hum.WalkSpeed
	if speed then
		hum.WalkSpeed = speed
	end
	local finished = false
	local conn = hum.MoveToFinished:Once(function()
		finished = true
	end)
	hum:MoveTo(position)
	local elapsed = 0
	while not finished and elapsed < timeout and loopToken == token and hum.Parent do
		elapsed += task.wait(0.1)
	end
	conn:Disconnect()
	if speed and hum.Parent then
		hum.WalkSpeed = oldSpeed
	end
end

local function goTo(cf: CFrame, mode: string, token: number)
	local char = player.Character
	if not char then
		return
	end
	if mode == "Walk_Walk" then
		walkTo(cf.Position, nil, 12, token)
	else
		char:PivotTo(cf)
	end
end

local function goHome(home: CFrame, mode: string, token: number)
	local char = player.Character
	if not char then
		return
	end
	if mode == "TP_TP" then
		char:PivotTo(home)
	elseif mode == "TP_Fast" then
		walkTo(home.Position, Settings.FastSpeed, 15, token)
	else
		walkTo(home.Position, nil, 15, token)
	end
end

-- ====================== BUCLE PRINCIPAL ======================
local function loopWanted(): boolean
	return Settings.AutoMode or Settings.FarmMode
end

local function StartLoop()
	loopToken += 1 -- invalida cualquier bucle anterior
	local myToken = loopToken
	if not loopWanted() then
		setStatus("Listo")
		return
	end

	task.spawn(function()
		local spawnPart = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		local startRoot = getRoot()
		local home = spawnPart and (spawnPart.CFrame + Vector3.new(0, 5, 0)) or (startRoot and startRoot.CFrame)

		while loopToken == myToken and loopWanted() do
			if not getRoot() then
				task.wait(1) -- esperando respawn
				continue
			end

			if Settings.FarmMode then
				local station = findStation()
				if station then
					setStatus("Estación: " .. station.Name)
					goTo(station.CFrame + Vector3.new(0, 3, 0), Settings.MoveMode, myToken)
					if not Settings.AutoMode then
						task.wait(Settings.StepDelay)
					end
				else
					setStatus("No hay estación", Theme.Warn)
					task.wait(1)
				end
			end

			if Settings.AutoMode then
				for _, data in GetItems() do
					if loopToken ~= myToken or not Settings.AutoMode then
						break
					end
					if data.Part.Parent and data.Value >= Settings.MinFilter then
						setStatus("Procesando: " .. data.Name)
						goTo(data.Part.CFrame + Vector3.new(0, 5, 0), Settings.MoveMode, myToken)
						task.wait(Settings.StepDelay)
						if home and not Settings.SecondaryMode then
							goHome(home, Settings.MoveMode, myToken)
							task.wait(0.6)
						end
					end
				end
			end

			task.wait(0.35)
		end

		if loopToken == myToken then
			setStatus("Listo")
		end
	end)
end

-- ====================== MODO COMBATE (detector de cercanía) ======================
local rangeConn: RBXScriptConnection?
local function ToggleRangeWatcher(state: boolean)
	if rangeConn then
		rangeConn:Disconnect()
		rangeConn = nil
	end
	if UI.Nearby then
		UI.Nearby.Text = "Jugadores cerca: —"
		UI.Nearby.TextColor3 = Theme.Muted
	end
	if not state then
		return
	end

	local acc = 0
	rangeConn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then -- 4 veces por segundo es suficiente
			return
		end
		acc = 0
		local root = getRoot()
		if not root or not UI.Nearby then
			return
		end
		local nearest, nearestDist
		for _, plr in Players:GetPlayers() do
			if plr ~= player then
				local other = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
				if other and other:IsA("BasePart") then
					local d = (other.Position - root.Position).Magnitude
					if d <= Settings.Range and (not nearestDist or d < nearestDist) then
						nearest, nearestDist = plr, d
					end
				end
			end
		end
		if nearest then
			UI.Nearby.Text = ("Cerca: %s (%d studs)"):format(nearest.Name, math.floor(nearestDist))
			UI.Nearby.TextColor3 = Theme.Danger
		else
			UI.Nearby.Text = "Jugadores cerca: ninguno"
			UI.Nearby.TextColor3 = Theme.Muted
		end
	end)
end

-- ====================== OPTIMIZADOR ======================
local originalShadows = Lighting.GlobalShadows
local originalQuality
pcall(function()
	originalQuality = settings().Rendering.QualityLevel
end)

local disabledFx = setmetatable({}, { __mode = "k" })
local fxConn: RBXScriptConnection?

local function isFx(v: Instance): boolean
	return v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Fire") or v:IsA("Smoke")
end

local function ApplyOptimizer(state: boolean)
	if fxConn then
		fxConn:Disconnect()
		fxConn = nil
	end
	pcall(function()
		if state then
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		elseif originalQuality then
			settings().Rendering.QualityLevel = originalQuality
		end
	end)
	if state then
		Lighting.GlobalShadows = false
		for _, v in workspace:GetDescendants() do
			if isFx(v) and v.Enabled then
				v.Enabled = false
				disabledFx[v] = true
			end
		end
		-- también apaga los efectos que aparezcan después
		fxConn = workspace.DescendantAdded:Connect(function(v)
			if isFx(v) then
				v.Enabled = false
				disabledFx[v] = true
			end
		end)
	else
		Lighting.GlobalShadows = originalShadows
		for v in disabledFx do
			if v.Parent then
				v.Enabled = true
			end
		end
		table.clear(disabledFx)
	end
end

-- ====================== HELPERS DE INTERFAZ ======================
local function new(class: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	inst.Parent = props.Parent
	return inst
end

local function round(radius: number)
	return new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(color: Color3, thickness: number?, transparency: number?)
	return new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function tween(inst: Instance, props: { [string]: any }, duration: number?)
	TweenService:Create(inst, TweenInfo.new(duration or 0.15, Enum.EasingStyle.Quad), props):Play()
end

local function makeDraggable(handle: GuiObject, target: GuiObject, scale: UIScale)
	local dragging = false
	local dragStart: Vector3
	local startPos: UDim2

	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
		then
			local delta = (input.Position - dragStart) / scale.Scale
			target.Position =
				UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
end

-- ====================== VENTANA ======================
local old = playerGui:FindFirstChild("BlackPain")
if old then
	old:Destroy() -- evita GUIs duplicados al ejecutar dos veces
end

local gui = new("ScreenGui", {
	Name = "BlackPain",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

local uiScale = new("UIScale", {})
local FULL_SIZE = UDim2.fromOffset(460, 420)
local MINI_SIZE = UDim2.fromOffset(460, 44)

local main = new("Frame", {
	Name = "Main",
	Size = FULL_SIZE,
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Theme.Bg,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Parent = gui,
}, { round(14), stroke(Theme.Accent, 1.5, 0.35), uiScale })

local function fitToScreen() -- se adapta a celular y PC
	local v = gui.AbsoluteSize
	uiScale.Scale = math.clamp(math.min(v.X / 500, v.Y / 460), 0.55, 1)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitToScreen)
fitToScreen()

-- Barra superior
local topBar = new("Frame", {
	Name = "TopBar",
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundColor3 = Theme.Bar,
	BorderSizePixel = 0,
	Parent = main,
})
new("TextLabel", {
	Size = UDim2.new(1, -100, 1, 0),
	Position = UDim2.fromOffset(16, 0),
	BackgroundTransparency = 1,
	Text = "BLACKPAIN",
	TextColor3 = Theme.Title,
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = topBar,
})

local function barButton(text: string, offsetFromRight: number, color: Color3)
	return new("TextButton", {
		Size = UDim2.fromOffset(30, 26),
		Position = UDim2.new(1, offsetFromRight, 0.5, -13),
		BackgroundColor3 = color,
		Text = text,
		TextColor3 = Theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		AutoButtonColor = true,
		Parent = topBar,
	}, { round(7) })
end
local minBtn = barButton("–", -76, Theme.Off)
local closeBtn = barButton("✕", -40, Theme.Danger)

makeDraggable(topBar, main, uiScale)

-- Cuerpo
local body = new("Frame", {
	Name = "Body",
	Size = UDim2.new(1, 0, 1, -44),
	Position = UDim2.fromOffset(0, 44),
	BackgroundTransparency = 1,
	Parent = main,
})

local tabBar = new("Frame", {
	Size = UDim2.new(1, -20, 0, 32),
	Position = UDim2.fromOffset(10, 8),
	BackgroundTransparency = 1,
	Parent = body,
}, {
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local pageHolder = new("Frame", {
	Size = UDim2.new(1, -20, 1, -80),
	Position = UDim2.fromOffset(10, 50),
	BackgroundTransparency = 1,
	Parent = body,
})

UI.Status = new("TextLabel", {
	Size = UDim2.new(1, -20, 0, 22),
	Position = UDim2.new(0, 10, 1, -26),
	BackgroundTransparency = 1,
	Text = "Estado: Listo",
	TextColor3 = Theme.Good,
	Font = Enum.Font.Gotham,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = body,
})

-- ====================== COMPONENTES ======================
local pages: { [string]: Frame } = {}
local tabs: { [string]: TextButton } = {}

local function MakePage(name: string, withLayout: boolean): Frame
	local page = new("Frame", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = pageHolder,
	})
	if withLayout then
		new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = page })
	end
	pages[name] = page
	return page
end

local function Toggle(parent: Instance, label: string, key: string, onColor: Color3, onChange: ((boolean) -> ())?)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundColor3 = Theme.Off,
		TextColor3 = Theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		AutoButtonColor = false,
		Parent = parent,
	}, { round(8) })

	local function refresh()
		local on = Settings[key]
		btn.Text = ("%s  •  %s"):format(label, on and "ON" or "OFF")
		tween(btn, { BackgroundColor3 = on and onColor or Theme.Off })
	end

	btn.MouseButton1Click:Connect(function()
		Settings[key] = not Settings[key]
		refresh()
		if onChange then
			onChange(Settings[key])
		end
		Save()
	end)
	refresh()
	return btn
end

local function NumberInput(parent: Instance, label: string, key: string)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = Theme.Panel,
		Parent = parent,
	}, { round(8) })
	new("TextLabel", {
		Size = UDim2.new(0.6, 0, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		BackgroundTransparency = 1,
		Text = label,
		TextColor3 = Theme.Muted,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	local box = new("TextBox", {
		Size = UDim2.new(0.3, 0, 0, 26),
		Position = UDim2.new(0.68, 0, 0.5, -13),
		BackgroundColor3 = Theme.Off,
		Text = tostring(Settings[key]),
		TextColor3 = Theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		ClearTextOnFocus = false,
		Parent = row,
	}, { round(6) })

	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then
			local lim = LIMITS[key]
			Settings[key] = lim and math.clamp(n, lim[1], lim[2]) or n
			Save()
		end
		box.Text = tostring(Settings[key])
	end)
	return box
end

local function Hint(parent: Instance, text: string)
	return new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = Theme.Muted,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = parent,
	})
end

local function ActionButton(parent: Instance, text: string, color: Color3, callback: () -> ())
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundColor3 = color,
		Text = text,
		TextColor3 = Theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		Parent = parent,
	}, { round(8) })
	btn.MouseButton1Click:Connect(callback)
	return btn
end

-- ====================== PÁGINAS ======================
-- Principal
local pAuto = MakePage("Auto", true)
Toggle(pAuto, "AUTO CICLO", "AutoMode", Color3.fromRGB(110, 50, 185), function()
	StartLoop()
end)
NumberInput(pAuto, "Filtro mínimo (0 = todos)", "MinFilter")
new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 18),
	BackgroundTransparency = 1,
	Text = "Modo de movimiento",
	TextColor3 = Theme.Muted,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = pAuto,
})

local modeGrid = new("Frame", {
	Size = UDim2.new(1, 0, 0, 76),
	BackgroundTransparency = 1,
	Parent = pAuto,
}, {
	new("UIGridLayout", {
		CellSize = UDim2.new(0.5, -4, 0, 34),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local modeButtons: { [string]: TextButton } = {}
local function refreshModes()
	for key, btn in modeButtons do
		tween(btn, { BackgroundColor3 = key == Settings.MoveMode and Theme.Accent or Theme.Off })
	end
end
for i, m in MODES do
	local btn = new("TextButton", {
		LayoutOrder = i,
		BackgroundColor3 = Theme.Off,
		Text = m.label,
		TextColor3 = Theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		AutoButtonColor = false,
		Parent = modeGrid,
	}, { round(7) })
	modeButtons[m.key] = btn
	btn.MouseButton1Click:Connect(function()
		Settings.MoveMode = m.key
		refreshModes()
		setStatus("Modo: " .. m.label)
		Save()
	end)
end
refreshModes()

-- Jugadores
local pPlayers = MakePage("Players", true)
Toggle(pPlayers, "MODO COMBATE", "CombatMode", Color3.fromRGB(165, 45, 60), ToggleRangeWatcher)
UI.Nearby = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Text = "Jugadores cerca: —",
	TextColor3 = Theme.Muted,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = pPlayers,
})
NumberInput(pPlayers, "Radio de detección (studs)", "Range")
Toggle(pPlayers, "MODO SECUNDARIO", "SecondaryMode", Color3.fromRGB(145, 55, 185))
Hint(pPlayers, "Secundario: el ciclo no regresa al spawn entre objeto y objeto.")

-- Farm
local pFarm = MakePage("Farm", true)
Toggle(pFarm, "AUTO ESTACIÓN", "FarmMode", Color3.fromRGB(40, 115, 165), function()
	StartLoop()
end)
Hint(pFarm, 'Va a la estación (Tag "Station" o parte con "station" en el nombre) en cada ciclo.')

-- Lista
local pList = MakePage("List", false)
UI.Scroll = new("ScrollingFrame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = Theme.Accent,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = pList,
}, {
	new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local rows = {}
local function buildRow(data)
	local frame = new("Frame", {
		Size = UDim2.new(1, -6, 0, 40),
		BackgroundColor3 = Theme.Panel,
		Parent = UI.Scroll,
	}, { round(8) })
	local label = new("TextLabel", {
		Size = UDim2.new(0.68, 0, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		BackgroundTransparency = 1,
		TextColor3 = Theme.Text,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})
	local go = new("TextButton", {
		Size = UDim2.new(0.24, 0, 0, 28),
		Position = UDim2.new(0.74, 0, 0.5, -14),
		BackgroundColor3 = Theme.Accent,
		Text = "IR",
		TextColor3 = Theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		Parent = frame,
	}, { round(6) })
	go.MouseButton1Click:Connect(function()
		local char = player.Character
		if char and data.Part.Parent then
			char:PivotTo(data.Part.CFrame + Vector3.new(0, 5, 0))
			setStatus("Movido → " .. data.Name)
		end
	end)
	return { frame = frame, label = label }
end

local function refreshList() -- actualiza filas sin reconstruir todo (sin parpadeo)
	local seen = {}
	for _, data in GetItems() do
		seen[data.Part] = true
		local row = rows[data.Part]
		if not row then
			row = buildRow(data)
			rows[data.Part] = row
		end
		row.label.Text = ("%s  [%s]"):format(data.Name, tostring(data.Value))
		row.frame.LayoutOrder = -math.floor(data.Value)
	end
	for part, row in rows do
		if not seen[part] then
			row.frame:Destroy()
			rows[part] = nil
		end
	end
end

-- Ajustes
local pSettings = MakePage("Settings", true)
Toggle(pSettings, "Optimizador", "Optimizer", Color3.fromRGB(40, 105, 160), ApplyOptimizer)
Toggle(pSettings, "Auto Load", "AutoLoad", Color3.fromRGB(40, 125, 105))
NumberInput(pSettings, "Espera por paso (s)", "StepDelay")
NumberInput(pSettings, "Velocidad en modo Veloz", "FastSpeed")
ActionButton(pSettings, "Guardar configuración", Theme.Accent, function()
	if Save() then
		setStatus("Configuración guardada")
	else
		setStatus("Sin servidor de guardado (BlackPainServer)", Theme.Warn)
	end
end)

-- ====================== PESTAÑAS ======================
local function showPage(name: string)
	for n, page in pages do
		page.Visible = (n == name)
	end
	for n, tab in tabs do
		tween(tab, { BackgroundColor3 = n == name and Theme.Accent or Theme.Off })
	end
	if name == "List" then
		refreshList()
	end
end

local TAB_DEFS = {
	{ "Auto", "Principal" },
	{ "Players", "Jugadores" },
	{ "Farm", "Farm" },
	{ "List", "Lista" },
	{ "Settings", "Ajustes" },
}
for i, def in TAB_DEFS do
	local tab = new("TextButton", {
		LayoutOrder = i,
		Size = UDim2.new(0.2, -5, 1, 0),
		BackgroundColor3 = Theme.Off,
		Text = def[2],
		TextColor3 = Theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		AutoButtonColor = false,
		Parent = tabBar,
	}, { round(7) })
	tabs[def[1]] = tab
	tab.MouseButton1Click:Connect(function()
		showPage(def[1])
	end)
end

-- ====================== VENTANA: MINIMIZAR / CERRAR ======================
local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	tween(main, { Size = minimized and MINI_SIZE or FULL_SIZE }, 0.2)
end)

closeBtn.MouseButton1Click:Connect(function()
	loopToken += 1
	ToggleRangeWatcher(false)
	if Settings.Optimizer then
		ApplyOptimizer(false) -- restaura gráficos al cerrar
	end
	adoptConn:Disconnect()
	gui:Destroy()
end)

-- ====================== ARRANQUE ======================
showPage("Auto")
ApplyOptimizer(Settings.Optimizer)
ToggleRangeWatcher(Settings.CombatMode)

task.spawn(function() -- refresco periódico de la lista (solo si está visible)
	while gui.Parent do
		if pages.List.Visible then
			pcall(refreshList)
		end
		task.wait(2)
	end
end)

if Settings.AutoLoad and loopWanted() then
	task.delay(2, StartLoop)
end
