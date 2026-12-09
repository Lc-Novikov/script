--!strict
-- AntiCheat universal (Server Script) → ServerScriptService

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CONFIG = {
    MAX_WALK_SPEED     = 40,
    MAX_JUMP_POWER     = 60,
    MAX_TELEPORT_STUDS = 60,
    FLY_VERTICAL_LIMIT = 15,
    REMOTE_RATE_LIMIT  = 25,
    SUSPICION_DECAY    = 1,
    SUSPICION_KICK     = 100,
    SUSPICION_WARN     = 40,
    DEBUG              = true,
}

local state = {}

local function log(...)
    if CONFIG.DEBUG then print("[AntiCheat]", ...) end
end

local function addSuspicion(player, amount, reason)
    local s = state[player]
    if not s then return end
    s.suspicion += amount
    log(string.format("%s +%d (%s) → %d", player.Name, amount, reason, s.suspicion))
    if s.suspicion >= CONFIG.SUSPICION_KICK then
        player:Kick("Anti-Cheat: comportamiento anómalo detectado.")
    elseif s.suspicion >= CONFIG.SUSPICION_WARN then
        warn(string.format("[AntiCheat] %s sospecha=%d", player.Name, s.suspicion))
    end
end

Players.PlayerAdded:Connect(function(player)
    state[player] = {
        suspicion = 0,
        lastPos = nil,
        lastCheck = os.clock(),
        remoteCalls = {},
        flyCounter = 0,
    }
    player.CharacterAdded:Connect(function(char)
        local humanoid = char:WaitForChild("Humanoid")
        humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
            if humanoid.WalkSpeed > CONFIG.MAX_WALK_SPEED then
                addSuspicion(player, 25, "WalkSpeed " .. humanoid.WalkSpeed)
                humanoid.WalkSpeed = 16
            end
        end)
        humanoid:GetPropertyChangedSignal("JumpPower"):Connect(function()
            if humanoid.JumpPower > CONFIG.MAX_JUMP_POWER then
                addSuspicion(player, 15, "JumpPower " .. humanoid.JumpPower)
                humanoid.JumpPower = 50
            end
        end)
    end)
end)

Players.PlayerRemoving:Connect(function(player)
    state[player] = nil
end)

RunService.Heartbeat:Connect(function(dt)
    for player, s in pairs(state) do
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        if not (hrp and humanoid and humanoid.Health > 0) then
            s.lastPos = nil
            continue
        end
        local now = os.clock()
        local pos = hrp.Position
        s.suspicion = math.max(0, s.suspicion - CONFIG.SUSPICION_DECAY * dt)
        if s.lastPos then
            local delta = (pos - s.lastPos).Magnitude
            local elapsed = now - s.lastCheck
            if elapsed > 0 then
                local speed = delta / elapsed
                if delta > CONFIG.MAX_TELEPORT_STUDS then
                    addSuspicion(player, 40, ("Teleport %.0f"):format(delta))
                elseif speed > CONFIG.MAX_WALK_SPEED then
                    addSuspicion(player, 20, ("Speed %.0f/s"):format(speed))
                end
            end
            if pos.Y > s.lastPos.Y + 0.5 and humanoid.FloorMaterial == Enum.Material.Air then
                s.flyCounter += 1
                if s.flyCounter > CONFIG.FLY_VERTICAL_LIMIT then
                    addSuspicion(player, 30, "Fly")
                    s.flyCounter = 0
                end
            else
                s.flyCounter = math.max(0, s.flyCounter - 1)
            end
        end
        s.lastPos = pos
        s.lastCheck = now
    end
end)

local AntiCheat = {}
_G.AntiCheat = AntiCheat

function AntiCheat.throttle(player, remoteName)
    local s = state[player]
    if not s then return true end
    local now = os.clock()
    local bucket = s.remoteCalls[remoteName]
    if not bucket then
        bucket = {count = 0, window = now}
        s.remoteCalls[remoteName] = bucket
    end
    if now - bucket.window >= 1 then
        bucket.count = 0
        bucket.window = now
    end
    bucket.count += 1
    if bucket.count > CONFIG.REMOTE_RATE_LIMIT then
        addSuspicion(player, 15, "Spam " .. remoteName)
        return false
    end
    return true
end

function AntiCheat.protect(remoteName, handler)
    return function(player, ...)
        if not AntiCheat.throttle(player, remoteName) then return end
        handler(player, ...)
    end
end

function AntiCheat.honeypot(parent, name)
    parent = parent or game:GetService("ReplicatedStorage")
    local remote = Instance.new("RemoteEvent")
    remote.Name = name
    remote.Parent = parent
    remote.OnServerEvent:Connect(function(player)
        addSuspicion(player, 80, "Honeypot " .. name)
    end)
    return remote
end

function AntiCheat.checkDamage(player, damage, maxAllowed)
    if damage > maxAllowed then
        addSuspicion(player, 30, ("Daño %.0f"):format(damage))
        return false
    end
    return true
end
