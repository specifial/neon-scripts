--!nonstrict
--==============================================================
--  NEON CHRISTMAS PANEL — AIDE SERVEUR POUR LE FLING
--  Emplacement : ServerScriptService (Script)
--  Optionnel : sans ce script, le panneau tente le fling côté client.
--  Avec ce script, le fling des autres joueurs est fait par le serveur
--  (fiable, visible par tout le monde, fonctionne même si les collisions
--  entre joueurs sont désactivées ou si le jeu a un anti-fling).
--  À utiliser uniquement sur ton propre jeu.
--==============================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = ReplicatedStorage:FindFirstChild("NeonChristmasFling")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "NeonChristmasFling"
	remote.Parent = ReplicatedStorage
end

local function flingCharacter(character, power)
	if not character then return false end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function() hum.Sit = false end)
		pcall(function() hum.PlatformStand = true end)
		task.delay(1.6, function()
			if hum and hum.Parent then pcall(function() hum.PlatformStand = false end) end
		end)
	end
	local sign = (math.random(0, 1) == 1) and 1 or -1
	local vel = Vector3.new(power * 0.35 * sign, power, power * 0.25 * sign)
	local rot = Vector3.new(math.random(-power, power) * 2, math.random(-power, power) * 2, math.random(-power, power) * 2)
	pcall(function()
		hrp.AssemblyLinearVelocity = vel
		hrp.AssemblyAngularVelocity = rot
		hrp.Velocity = vel
		hrp.RotVelocity = rot
	end)
	-- BodyVelocity / BodyAngularVelocity : force maximale, répliquée au client propriétaire.
	local bv = Instance.new("BodyVelocity")
	bv.Name = "NCP_FlingVel"
	bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
	bv.Velocity = vel * 3
	bv.Parent = hrp
	local bav = Instance.new("BodyAngularVelocity")
	bav.Name = "NCP_FlingSpin"
	bav.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
	bav.AngularVelocity = rot * 3
	bav.P = 1e6
	bav.Parent = hrp
	task.delay(1.2, function()
		if bv and bv.Parent then pcall(function() bv:Destroy() end) end
		if bav and bav.Parent then pcall(function() bav:Destroy() end) end
	end)
	return true
end

remote.OnServerEvent:Connect(function(caller, targetName, power)
	if typeof(targetName) ~= "string" then return end
	local target = Players:FindFirstChild(targetName)
	if not target or target == caller then return end
	power = math.clamp(tonumber(power) or 2500, 100, 100000)
	flingCharacter(target.Character, power)
end)
