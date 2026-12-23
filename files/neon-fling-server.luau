--!nonstrict
--==============================================================
--  NEON CHRISTMAS PANEL — AIDE SERVEUR POUR LE FLING
--  Emplacement : ServerScriptService (Script)
--  Optionnel : sans ce script, le panneau tente le fling côté client.
--  Avec ce script, le fling des autres joueurs est fait par le serveur
--  (fiable, visible par tout le monde, fonctionne même si les collisions
--  entre joueurs sont désactivées ou si le jeu a un anti-fling).
--  Méthode : impulsion directionnelle répétée plusieurs frames + BodyVelocity,
--  humanoid mis en PlatformStand le temps du vol puis remis debout.
--  À utiliser uniquement sur ton propre jeu.
--==============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = ReplicatedStorage:FindFirstChild("NeonChristmasFling")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "NeonChristmasFling"
	remote.Parent = ReplicatedStorage
end

local active = {}

local function flingCharacter(character, power, dirX, dirZ)
	if not character or not character.Parent then return false end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp or hrp.Anchored then return false end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then return false end
	power = math.clamp(tonumber(power) or 2500, 100, 100000)

	local dirH = Vector3.new(dirX or 0, 0, dirZ or 0)
	if dirH.Magnitude < 0.01 then
		local a = math.random() * math.pi * 2
		dirH = Vector3.new(math.cos(a), 0, math.sin(a))
	else
		dirH = dirH.Unit
	end
	local speed = math.clamp(power * 8, 6000, 250000)
	local vel = dirH * speed + Vector3.new(0, speed * 0.85, 0)
	local rot = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (speed * 2.4)

	-- Libère la cible d'un siège / du contrôle du humanoid avant l'impulsion.
	if hum then
		if hum.Sit then
			pcall(function() hum.Sit = false end)
			RunService.Heartbeat:Wait()
		end
		pcall(function() hum.PlatformStand = true end)
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Running, false) end)
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.Physics) end)
	end

	local bv = Instance.new("BodyVelocity")
	bv.Name = "NCP_FlingVel"
	bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
	bv.Velocity = vel
	bv.Parent = hrp
	local bav = Instance.new("BodyAngularVelocity")
	bav.Name = "NCP_FlingSpin"
	bav.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
	bav.AngularVelocity = rot
	bav.Parent = hrp

	-- Impulsion répétée : la vitesse est réappliquée à chaque pas physique pendant 0,4 s.
	local t0 = os.clock()
	pcall(function()
		while os.clock() - t0 < 0.4 do
			if not hrp.Parent or (hum and hum.Health <= 0) then break end
			hrp.AssemblyLinearVelocity = vel
			hrp.AssemblyAngularVelocity = rot
			hrp.Velocity = vel
			hrp.RotVelocity = rot
			RunService.Heartbeat:Wait()
		end
	end)
	pcall(function() if bv and bv.Parent then bv:Destroy() end end)
	pcall(function() if bav and bav.Parent then bav:Destroy() end end)

	-- Nettoyage : le joueur récupère le contrôle de son personnage.
	task.delay(0.35, function()
		if hum and hum.Parent and hum.Health > 0 then
			pcall(function() hum.PlatformStand = false end)
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Running, true) end)
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
		end
	end)
	return true
end

remote.OnServerEvent:Connect(function(caller, targetName, power)
	if typeof(targetName) ~= "string" then return end
	local target = Players:FindFirstChild(targetName)
	if not target or target == caller then return end
	if active[target.Name] then return end
	local tchar = target.Character
	if not (tchar and tchar.Parent) then return end
	local thrp = tchar:FindFirstChild("HumanoidRootPart")
	if not thrp then return end

	-- Direction : du lanceur vers la cible (pour l'envoyer loin), sinon aléatoire.
	local dirX, dirZ = 0, 0
	local callerChar = caller.Character
	local chrp = callerChar and callerChar:FindFirstChild("HumanoidRootPart")
	if chrp then
		dirX = thrp.Position.X - chrp.Position.X
		dirZ = thrp.Position.Z - chrp.Position.Z
	end

	active[target.Name] = true
	task.spawn(function()
		local okCall, err = pcall(flingCharacter, tchar, power, dirX, dirZ)
		if not okCall then
			warn("[NeonFlingServer] " .. tostring(err))
		end
		active[target.Name] = nil
	end)
end)
