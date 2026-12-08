--[[
	BlackPainServer  |  Script  ->  ServerScriptService
	Guarda y carga los ajustes de BLACKPAIN por jugador (DataStore).
	En Studio: Game Settings > Security > "Enable Studio Access to API Services".
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local store = DataStoreService:GetDataStore("BlackPainConfig_v1")

local remote = Instance.new("RemoteFunction")
remote.Name = "BlackPainConfig"
remote.Parent = ReplicatedStorage

local SCHEMA = {
	AutoMode = "boolean",
	SecondaryMode = "boolean",
	CombatMode = "boolean",
	FarmMode = "boolean",
	AutoLoad = "boolean",
	Optimizer = "boolean",
	MoveMode = "string",
	MinFilter = "number",
	StepDelay = "number",
	Range = "number",
	FastSpeed = "number",
}

local LIMITS = {
	MinFilter = { 0, 1e9 },
	StepDelay = { 0.1, 10 },
	Range = { 5, 200 },
	FastSpeed = { 16, 150 },
}

local VALID_MODES = { TP_TP = true, TP_Walk = true, Walk_Walk = true, TP_Fast = true }

-- Nunca confíes en lo que manda el cliente: se valida todo antes de guardar
local function sanitize(data)
	local clean = {}
	if type(data) ~= "table" then
		return clean
	end
	for key, kind in SCHEMA do
		local value = data[key]
		if type(value) == kind then
			if key == "MoveMode" and not VALID_MODES[value] then
				continue
			end
			if LIMITS[key] then
				value = math.clamp(value, LIMITS[key][1], LIMITS[key][2])
			end
			clean[key] = value
		end
	end
	return clean
end

remote.OnServerInvoke = function(plr: Player, action: string, data: any)
	local key = "user_" .. plr.UserId

	if action == "load" then
		local ok, result = pcall(function()
			return store:GetAsync(key)
		end)
		if ok and type(result) == "table" then
			return sanitize(result)
		end
		return nil
	elseif action == "save" then
		local clean = sanitize(data)
		local ok = pcall(function()
			store:SetAsync(key, clean)
		end)
		return ok
	end

	return nil
end
