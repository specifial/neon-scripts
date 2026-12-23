--!nonstrict
--==============================================================
--  NEON FLING + RÔLES — Script autonome (Xeno / LocalScript Studio)
--  v1.2 — Fling PhysicsRepRootRef (Xeno) + repli collision, résultat réel vérifié
--  F (ou bouton 👋 FLING) : geste de la main puis fling du joueur
--  le plus proche (serveur si NeonChristmasFling est installé).
--  G (ou bouton 👁 RÔLES) : affiche MEURTRIER / SHÉRIF au-dessus
--  des joueurs (Highlight + étiquette, détection attributs / outils).
--  À utiliser uniquement sur ton propre jeu.
--==============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local POWER = 2500
local RANGE = 60
local flingBusy = false

-- Nettoie une exécution précédente du script (GUI, ESP, connexions, fling interrompu)
local genv = (typeof(getgenv) == "function" and getgenv()) or _G
if genv and type(genv.__NCP_FlingCleanup) == "function" then
	pcall(genv.__NCP_FlingCleanup)
	genv.__NCP_FlingCleanup = nil
end
for _, pl in ipairs(Players:GetPlayers()) do
	local ch = pl.Character
	if ch then
		for _, d in ipairs(ch:GetDescendants()) do
			if d.Name == "NCP_RoleHighlight" or d.Name == "NCP_RoleBillboard" then
				pcall(function() d:Destroy() end)
			end
		end
	end
end

--========================= OUTILS =========================
local function getHRP()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function playerHRP(pl)
	if not pl then return nil end
	if pl == player then return getHRP() end
	local ch = pl.Character
	return ch and ch:FindFirstChild("HumanoidRootPart")
end

local function getFlingRemote()
	local ok, rs = pcall(function() return game:GetService("ReplicatedStorage") end)
	if not ok or not rs then return nil end
	local remote = rs:FindFirstChild("NeonChristmasFling")
	if remote and remote:IsA("RemoteEvent") then return remote end
	return nil
end

local function uiParent()
	local ok, hui = pcall(function() return gethui() end)
	if ok and typeof(hui) == "Instance" then return hui end
	local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok2 and typeof(cg) == "Instance" then
		local writable = pcall(function()
			local probe = Instance.new("Folder")
			probe.Parent = cg
			probe:Destroy()
		end)
		if writable then return cg end
	end
	return playerGui
end

-- Nettoyage d'un fling interrompu par un ancien lancement du script
pcall(function()
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if hrp then
		local oldVel = hrp:FindFirstChild("NCP_FlingVel")
		if oldVel then oldVel:Destroy() end
		if hrp:GetAttribute("NCP_FlingHold") then
			hrp.Anchored = false
			hrp:SetAttribute("NCP_FlingHold", nil)
		end
		if typeof(getgenv) == "function" then
			local shp = getgenv().sethiddenproperty
			if typeof(shp) == "function" then
				pcall(shp, hrp, "PhysicsRepRootRef", nil)
				pcall(shp, hrp, "PhysicsRepRootPart", nil)
			end
		end
	end
end)

--========================= GESTE DE LA MAIN =========================
local function playHandSwing()
	local char = player.Character
	if not char then return end
	local right, left
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") then
			if d.Name == "RightShoulder" or d.Name == "Right Shoulder" then
				right = d
			elseif d.Name == "LeftShoulder" or d.Name == "Left Shoulder" then
				left = d
			end
		end
	end
	if not (right or left) then return end
	local r0 = right and right.C0
	local l0 = left and left.C0
	local dur = 0.36
	local t0 = tick()
	while tick() - t0 < dur do
		local a = math.clamp((tick() - t0) / dur, 0, 1)
		local s = math.sin(a * math.pi)
		if right and right.Parent and r0 then
			right.C0 = r0 * CFrame.Angles(math.rad(-115) * s, 0, 0) * CFrame.Angles(0, 0, math.rad(-20) * s)
		end
		if left and left.Parent and l0 then
			left.C0 = l0 * CFrame.Angles(math.rad(-70) * s, 0, 0)
		end
		RunService.RenderStepped:Wait()
	end
	if right and right.Parent and r0 then right.C0 = r0 end
	if left and left.Parent and l0 then left.C0 = l0 end
end

--========================= CHOIX DE LA CIBLE =========================
local function pickTarget()
	local myHrp = getHRP()
	if not myHrp then return nil end
	local best, bestScore = nil, math.huge
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player then
			local hrp = playerHRP(pl)
			if hrp then
				local delta = hrp.Position - myHrp.Position
				local dist = delta.Magnitude
				if dist <= RANGE then
					local dot = dist > 0.1 and myHrp.CFrame.LookVector:Dot(delta / dist) or 0
					local score = dist - (dot > 0.25 and 18 or 0)
					if score < bestScore then
						best, bestScore = pl, score
					end
				end
			end
		end
	end
	return best
end

--========================= FLING CÔTÉ CLIENT (PhysicsRepRootRef + collision) =========================
-- Détection des capacités de l'exécuteur : sethiddenproperty + InstanceHandle + setsimulationradius.
local repShp, repGet, repIH, repSetsim = nil, nil, nil, nil
do
	local function findFn(globalFn, names)
		if type(globalFn) == "function" then return globalFn end
		local envs = {}
		pcall(function() table.insert(envs, getgenv()) end)
		pcall(function() table.insert(envs, getrenv()) end)
		for _, env in ipairs(envs) do
			if env then
				for _, name in ipairs(names) do
					local ok, fn = pcall(function() return env[name] end)
					if ok and type(fn) == "function" then return fn end
				end
			end
		end
		return nil
	end
	local gShp, gGet, gSim
	pcall(function() gShp = sethiddenproperty or set_hidden_property or set_hidden_prop or sethiddenprop end)
	pcall(function() gGet = gethiddenproperty or get_hidden_property or gethiddenprop end)
	pcall(function() gSim = setsimulationradius end)
	repShp = findFn(gShp, { "sethiddenproperty", "set_hidden_property", "set_hidden_prop", "sethiddenprop" })
	repGet = findFn(gGet, { "gethiddenproperty", "get_hidden_property", "gethiddenprop" })
	repSetsim = findFn(gSim, { "setsimulationradius" })
	local okIH, ih = pcall(function() return InstanceHandle end)
	if not (okIH and ih ~= nil) then
		pcall(function() local e = getrenv(); ih = e and e.InstanceHandle end)
	end
	if ih == nil then
		pcall(function() local e = getgenv(); ih = e and e.InstanceHandle end)
	end
	if ih ~= nil then
		local ok3, usable = pcall(function() return ih.new ~= nil end)
		if ok3 and usable then repIH = ih end
	end
end

local function setPhysicsRep(root, targetRoot)
	if not (repShp and repIH) or not root then return false end
	local done = false
	local okNew, handle = pcall(function()
		if targetRoot ~= nil then return repIH.new(targetRoot) end
		return repIH.new(nil)
	end)
	if okNew and handle ~= nil then
		if pcall(repShp, root, "PhysicsRepRootRef", handle) then done = true end
	elseif targetRoot == nil then
		if pcall(repShp, root, "PhysicsRepRootRef", nil) then done = true end
	end
	if targetRoot ~= nil then
		if pcall(repShp, root, "PhysicsRepRootPart", targetRoot) then done = true end
	else
		if pcall(repShp, root, "PhysicsRepRootPart", nil) then done = true end
	end
	return done
end

-- Élargit le rayon de simulation du client pour que la cible (même lointaine) soit simulée.
local function boostSimRadius()
	if repSetsim and pcall(repSetsim, 1e9) then return { mode = "setsim" } end
	if repShp and player then
		local saved = { mode = "hidden", max = 1000, radius = 1000 }
		if repGet then
			local okM, vM = pcall(repGet, player, "MaximumSimulationRadius")
			if okM and type(vM) == "number" then saved.max = vM end
			local okR, vR = pcall(repGet, player, "SimulationRadius")
			if okR and type(vR) == "number" then saved.radius = vR end
		end
		local ok1 = pcall(repShp, player, "MaximumSimulationRadius", 1e9)
		local ok2 = pcall(repShp, player, "SimulationRadius", 1e9)
		if ok1 or ok2 then return saved end
	end
	return nil
end

local function restoreSimRadius(saved)
	if not saved then return end
	if saved.mode == "setsim" then
		pcall(repSetsim, 1000)
	elseif saved.mode == "hidden" and repShp and player then
		pcall(repShp, player, "MaximumSimulationRadius", saved.max)
		pcall(repShp, player, "SimulationRadius", saved.radius)
	end
end

-- Fling d'une cible : renvoie (true, distance, mode) si la cible a réellement bougé,
-- (false, raison) sinon. La cible est projetée loin de nous, vers le haut, avec rotation.
local function clientFling(pl, power)
	power = math.clamp(tonumber(power) or POWER, 100, 100000)
	local myHrp = getHRP()
	local tchar = pl and pl.Character
	local thrp = tchar and (tchar:FindFirstChild("HumanoidRootPart") or tchar:FindFirstChild("Head"))
	if not (myHrp and tchar and thrp) then return false, "personnage introuvable" end
	local myChar = myHrp.Parent
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
	local thum = tchar:FindFirstChildOfClass("Humanoid")
	if thum and thum.Health <= 0 then return false, "cible déjà morte" end
	if thrp.Anchored then return false, "cible ancrée (anti-fling)" end
	local function targetPart()
		if not tchar or not tchar.Parent then return nil end
		return tchar:FindFirstChild("HumanoidRootPart") or tchar:FindFirstChild("Head")
	end

	local startPos = thrp.Position
	local oldCF = myHrp.CFrame
	local wasAnchored = myHrp.Anchored
	local fallen = Workspace.FallenPartsDestroyHeight
	local simSaved = boostSimRadius()
	local savedRef, savedPart = nil, nil
	if repGet then
		local ok1, v1 = pcall(repGet, myHrp, "PhysicsRepRootRef")
		if ok1 then savedRef = v1 end
		local ok2, v2 = pcall(repGet, myHrp, "PhysicsRepRootPart")
		if ok2 then savedPart = v2 end
	end

	-- Direction : on projette la cible loin de nous (à l'horizontale) + vers le haut.
	local dx, dz = thrp.Position.X - myHrp.Position.X, thrp.Position.Z - myHrp.Position.Z
	local dirH
	if math.abs(dx) + math.abs(dz) > 0.5 then
		dirH = Vector3.new(dx, 0, dz).Unit
	else
		local a = math.random() * math.pi * 2
		dirH = Vector3.new(math.cos(a), 0, math.sin(a))
	end
	local speed = math.clamp(power * 6, 6000, 120000)
	local launch = dirH * speed + Vector3.new(0, speed * 0.8, 0)
	local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (speed * 2.4)

	-- Préparation du personnage local (sans jamais l'ancrer).
	local savedCollide = {}
	pcall(function()
		myHrp.Anchored = false
		for _, part in ipairs(myChar:GetDescendants()) do
			if part:IsA("BasePart") then
				savedCollide[part] = part.CanCollide
				part.CanCollide = false
			end
		end
	end)
	if myHum then pcall(function() myHum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end) end
	pcall(function() Workspace.FallenPartsDestroyHeight = 0/0 end)

	local moved = 0
	local mode = "collision"

	-- ÉTAPE 1 — PhysicsRepRootRef (Xeno) : notre racine physique est liée à celle de la cible,
	-- puis chaque frame on recolle notre position sur la cible et on injecte vitesse + rotation énormes.
	if repShp and repIH and setPhysicsRep(myHrp, thrp) then
		mode = "PhysicsRepRootRef"
		if myHum then
			pcall(function()
				myHum:SetStateEnabled(Enum.HumanoidStateType.Running, false)
				myHum:ChangeState(Enum.HumanoidStateType.Ragdoll)
			end)
		end
		local t0 = os.clock()
		pcall(function()
			while os.clock() - t0 < 0.55 do
				local curMy = getHRP()
				local curT = targetPart()
				if not (curMy and curMy == myHrp and curT) then break end
				if thum and (thum.Health <= 0 or thum.Parent ~= tchar) then break end
				setPhysicsRep(curMy, curT)
				curMy.CFrame = curT.CFrame
				curMy.AssemblyLinearVelocity = launch
				curMy.AssemblyAngularVelocity = spin
				curMy.Velocity = launch
				curMy.RotVelocity = spin
				curT.AssemblyLinearVelocity = Vector3.zero
				curT.AssemblyAngularVelocity = Vector3.zero
				local d = (curT.Position - startPos).Magnitude
				if d > moved then moved = d end
				if moved > 200 then break end
				RunService.Heartbeat:Wait()
			end
		end)
		pcall(function() setPhysicsRep(myHrp, nil) end)
		if myHum then
			pcall(function()
				myHum:SetStateEnabled(Enum.HumanoidStateType.Running, true)
				if myHum.Health > 0 then myHum:ChangeState(Enum.HumanoidStateType.Running) end
			end)
		end
		pcall(function()
			myHrp.AssemblyLinearVelocity = Vector3.zero
			myHrp.AssemblyAngularVelocity = Vector3.zero
			myHrp.Velocity = Vector3.zero
			myHrp.RotVelocity = Vector3.zero
			myHrp.CFrame = oldCF
		end)
	end

	-- ÉTAPE 2 — Repli collision (SkidFling / Fling Deluxe) si la cible n'a pas bougé.
	local aliveTarget = tchar.Parent ~= nil and (not thum or (thum.Parent == tchar and thum.Health > 0))
	if moved < 12 and aliveTarget and myHrp.Parent then
		pcall(function()
			local oldBv = myHrp:FindFirstChild("NCP_FlingVel")
			if oldBv then oldBv:Destroy() end
		end)
		local bv = nil
		local okBv, newBv = pcall(function()
			local b = Instance.new("BodyVelocity")
			b.Name = "NCP_FlingVel"
			b.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
			b.Velocity = Vector3.new(9e8, 9e8, 9e8)
			b.Parent = myHrp
			return b
		end)
		if okBv then
			bv = newBv
			Debris:AddItem(bv, 8)
		end
		local big = 9e8
		local colVel = dirH * big + Vector3.new(0, big * 0.9, 0)
		local colSpin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (big * 2.4)
		local offsets = {
			Vector3.new(0, 1.5, 0), Vector3.new(0, -1.5, 0),
			Vector3.new(2.25, 1.5, -2.25), Vector3.new(-2.25, -1.5, 2.25),
		}
		local t0 = os.clock()
		local i = 0
		pcall(function()
			while os.clock() - t0 < 0.7 do
				local curMy = getHRP()
				local curT = targetPart()
				if not (curMy and curMy == myHrp and curT) then break end
				if thum and (thum.Health <= 0 or thum.Parent ~= tchar) then break end
				i += 1
				local off = offsets[(i % 4) + 1]
				curMy.CFrame = curT.CFrame * CFrame.new(off.X, off.Y, off.Z) * CFrame.Angles(math.rad(100 * i), 0, 0)
				curMy.AssemblyLinearVelocity = colVel
				curMy.AssemblyAngularVelocity = colSpin
				curMy.Velocity = colVel
				curMy.RotVelocity = colSpin
				if bv then pcall(function() bv.Velocity = colVel end) end
				local d = (curT.Position - startPos).Magnitude
				if d > moved then moved = d end
				if moved > 60 then break end
				RunService.Heartbeat:Wait()
			end
		end)
		pcall(function() if bv then bv:Destroy() end end)
		bv = nil
		mode = (mode == "PhysicsRepRootRef") and "PhysicsRepRootRef + collision" or "collision"
	end

	-- Nettoyage : on détache la racine physique AVANT de remettre notre personnage à sa place.
	pcall(function()
		if savedRef ~= nil then
			repShp(myHrp, "PhysicsRepRootRef", savedRef)
			if savedPart ~= nil then repShp(myHrp, "PhysicsRepRootPart", savedPart) end
		else
			setPhysicsRep(myHrp, nil)
		end
	end)
	pcall(function()
		local stopAt = os.clock() + 0.14
		repeat
			local curMy = getHRP()
			if not curMy or curMy ~= myHrp then break end
			curMy.CFrame = oldCF
			curMy.AssemblyLinearVelocity = Vector3.zero
			curMy.AssemblyAngularVelocity = Vector3.zero
			curMy.Velocity = Vector3.zero
			curMy.RotVelocity = Vector3.zero
			RunService.Heartbeat:Wait()
		until os.clock() >= stopAt
	end)
	pcall(function()
		for part, canCollide in pairs(savedCollide) do
			if part and part.Parent then part.CanCollide = canCollide end
		end
	end)
	if myHum then
		pcall(function()
			myHum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
			myHum:SetStateEnabled(Enum.HumanoidStateType.Running, true)
			myHum.PlatformStand = false
			if myHum.Health > 0 then myHum:ChangeState(Enum.HumanoidStateType.GettingUp) end
		end)
	end
	pcall(function() Workspace.FallenPartsDestroyHeight = fallen end)
	restoreSimRadius(simSaved)
	pcall(function()
		if myHrp and myHrp.Parent then myHrp.Anchored = wasAnchored end
	end)

	-- Vérification réelle : on laisse la réplication arriver puis on mesure le déplacement.
	task.wait(0.22)
	local endPart = targetPart()
	local endDist = moved
	if endPart then
		local d = (endPart.Position - startPos).Magnitude
		if d > endDist then endDist = d end
	end
	local goneOrDead = endPart == nil
	if thum and (thum.Parent ~= tchar or thum.Health <= 0) then goneOrDead = true end
	if goneOrDead then
		return true, -1, mode .. " · cible éliminée"
	end
	if endDist >= 25 then
		return true, endDist, mode
	end
	return false, ("aucun effet (%d studs)"):format(math.floor(endDist + 0.5))
end

--========================= RÔLES (MURDERER / SHERIFF) =========================
local ROLE_INFO = {
	murderer = { label = "🔪 MEURTRIER", color = Color3.fromRGB(255, 70, 90), fill = Color3.fromRGB(255, 70, 90) },
	sheriff = { label = "🔫 SHÉRIF", color = Color3.fromRGB(90, 200, 255), fill = Color3.fromRGB(90, 200, 255) },
}
local ROLE_KEYS = { "Role", "role", "RoleName", "TeamRole", "Team", "team", "Metier", "métier" }
local BOOL_MURDER = { "Murderer", "murderer", "IsMurderer", "isMurderer", "Murder", "EstMeurtrier" }
local BOOL_SHERIFF = { "Sheriff", "sheriff", "IsSheriff", "isSheriff", "Sherif", "EstSherif" }
local TOOL_MURDER = { "knife", "couteau", "dagger", "blade", "murder", "meurtrier", "tueur", "assassin", "poignard" }
local TOOL_SHERIFF = { "gun", "pistolet", "revolver", "sherif", "shérif", "pistol", "shotgun", "fusil", "firearm" }

local espEnabled = true
local espEntries = {}
local knownTools = {}
local stopped = false

local function hasAny(t, list)
	for _, w in ipairs(list) do
		if string.find(t, w, 1, true) then return true end
	end
	return false
end

local function roleFromText(s)
	if type(s) ~= "string" or s == "" then return nil end
	local t = string.lower(s)
	if string.find(t, "murder", 1, true) or string.find(t, "meurtrier", 1, true) or string.find(t, "tueur", 1, true) or string.find(t, "assassin", 1, true) or string.find(t, "couteau", 1, true) or string.find(t, "knife", 1, true) then
		return "murderer"
	end
	if string.find(t, "sherif", 1, true) or string.find(t, "shérif", 1, true) then
		return "sheriff"
	end
	if string.find(t, "gun", 1, true) or string.find(t, "pistolet", 1, true) or string.find(t, "revolver", 1, true) or string.find(t, "pistol", 1, true) then
		return "sheriff"
	end
	if string.find(t, "innocent", 1, true) or string.find(t, "citoyen", 1, true) or string.find(t, "civil", 1, true) then
		return "innocent"
	end
	return nil
end

local function detectRoleFromData(pl, char)
	local innocent = false
	local function check(v, allowInnocent)
		local r = roleFromText(v)
		if r == "murderer" or r == "sheriff" then return r end
		if r == "innocent" and allowInnocent then innocent = true end
		return nil
	end
	for _, obj in ipairs({ pl, char }) do
		if obj then
			for _, k in ipairs(BOOL_MURDER) do
				local v = obj:GetAttribute(k)
				if v == true then return "murderer" end
				local r = check(v, true)
				if r then return r end
			end
			for _, k in ipairs(BOOL_SHERIFF) do
				local v = obj:GetAttribute(k)
				if v == true then return "sheriff" end
				local r = check(v, true)
				if r then return r end
			end
			for _, k in ipairs(ROLE_KEYS) do
				local r = check(obj:GetAttribute(k), k ~= "Team" and k ~= "team")
				if r then return r end
			end
		end
	end
	if pl.Team then
		local r = check(pl.Team.Name, false)
		if r then return r end
	end
	local function scan(container)
		if not container then return nil end
		for _, d in ipairs(container:GetChildren()) do
			if d:IsA("BoolValue") and d.Value == true then
				local n = string.lower(d.Name)
				if string.find(n, "murder", 1, true) or string.find(n, "meurtrier", 1, true) or string.find(n, "tueur", 1, true) then
					return "murderer"
				end
				if string.find(n, "sherif", 1, true) or string.find(n, "shérif", 1, true) then
					return "sheriff"
				end
			elseif d:IsA("StringValue") then
				local n = string.lower(d.Name)
				local roleNamed = string.find(n, "role", 1, true) ~= nil or string.find(n, "metier", 1, true) ~= nil or string.find(n, "métier", 1, true) ~= nil
				local r = check(d.Value, roleNamed)
				if r then return r end
			end
		end
		return nil
	end
	local r = scan(pl) or scan(char) or scan(pl:FindFirstChild("leaderstats"))
	if r then return r end
	if innocent then return "innocent" end
	return nil
end

local function toolRole(tool)
	local name = string.lower(tool.Name)
	local known = knownTools[name]
	if known then return known end
	local txt = string.lower(name .. " " .. tostring(tool.ToolTip or ""))
	if hasAny(txt, TOOL_MURDER) then return "murderer" end
	if hasAny(txt, TOOL_SHERIFF) then return "sheriff" end
	return nil
end

local function detectRole(pl, char)
	local r = detectRoleFromData(pl, char)
	if r == "murderer" or r == "sheriff" or r == "innocent" then return r end
	local backpack = pl:FindFirstChild("Backpack")
	for _, c in ipairs({ char, backpack }) do
		if c then
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("Tool") then
					local tr = toolRole(d)
					if tr then return tr end
				end
			end
		end
	end
	return r
end

-- Si le rôle du joueur local est connu (attribut / équipe / valeur), on apprend
-- le nom de son outil pour reconnaître le même outil chez les autres joueurs.
local function learnLocalTools(pl, char, role)
	if role ~= "murderer" and role ~= "sheriff" then return end
	local unknown, total = {}, 0
	for _, c in ipairs({ char, pl:FindFirstChild("Backpack") }) do
		if c then
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("Tool") then
					total += 1
					if toolRole(d) == nil then
						table.insert(unknown, string.lower(d.Name))
					end
				end
			end
		end
	end
	if total > 0 and #unknown == total then
		for _, name in ipairs(unknown) do knownTools[name] = role end
	end
end

local function clearEsp(pl)
	local e = espEntries[pl]
	if e then
		espEntries[pl] = nil
		if e.highlight then pcall(function() e.highlight:Destroy() end) end
		if e.billboard then pcall(function() e.billboard:Destroy() end) end
	end
end

local function createEsp(char, role)
	local info = ROLE_INFO[role]
	if not info then return nil end
	local anchor = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
	if not anchor then return nil end
	local hl = Instance.new("Highlight")
	hl.Name = "NCP_RoleHighlight"
	hl.Adornee = char
	hl.FillColor = info.fill
	hl.FillTransparency = 0.65
	hl.OutlineColor = info.color
	hl.OutlineSize = 2
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = char
	local bb = Instance.new("BillboardGui")
	bb.Name = "NCP_RoleBillboard"
	bb.Adornee = anchor
	bb.Size = UDim2.new(0, 210, 0, 28)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 2000
	bb.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Name = "RoleLabel"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundColor3 = Color3.fromRGB(5, 12, 28)
	label.BackgroundTransparency = 0.25
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = info.color
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextStrokeTransparency = 0.25
	label.Text = info.label
	label.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	return { char = char, role = role, highlight = hl, billboard = bb, label = label }
end

local function refreshRoleEsp()
	if stopped then return nil end
	local myHrp = getHRP()
	local myChar = player.Character
	local myRole = nil
	if myChar then
		myRole = detectRole(player, myChar)
		if myRole == "murderer" or myRole == "sheriff" then
			learnLocalTools(player, myChar, myRole)
		end
	end
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player then
			local char = pl.Character
			local role = nil
			if espEnabled and char then
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 and char:FindFirstChild("HumanoidRootPart") then
					role = detectRole(pl, char)
				end
			end
			if role ~= "murderer" and role ~= "sheriff" then
				if espEntries[pl] then clearEsp(pl) end
			else
				local e = espEntries[pl]
				if e and (e.char ~= char or e.role ~= role) then
					clearEsp(pl)
					e = nil
				end
				if not e then
					local okCreate, created = pcall(createEsp, char, role)
					if okCreate then e = created end
					if e then espEntries[pl] = e end
				end
				if e and e.label then
					local info = ROLE_INFO[role]
					local hrp = char:FindFirstChild("HumanoidRootPart")
					local distTxt = ""
					if hrp and myHrp then
						distTxt = ("  •  %dm"):format(math.floor((hrp.Position - myHrp.Position).Magnitude))
					end
					e.label.Text = info.label .. distTxt
				end
			end
		end
	end
	for pl in pairs(espEntries) do
		if not pl.Parent then clearEsp(pl) end
	end
	return myRole
end

--========================= INTERFACE =========================
local parent = uiParent()
for _, p in ipairs({ playerGui, parent }) do
	local old = p and p:FindFirstChild("NeonFlingOnlyGui")
	if old then pcall(function() old:Destroy() end) end
end

local gui = Instance.new("ScreenGui")
gui.Name = "NeonFlingOnlyGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(156, 102)
panel.Position = UDim2.new(1, -210, 0.5, 50)
panel.BackgroundTransparency = 1
panel.BorderSizePixel = 0
panel.Parent = gui

local btn = Instance.new("TextButton")
btn.Name = "FlingButton"
btn.Size = UDim2.new(1, 0, 0, 50)
btn.Position = UDim2.new(0, 0, 0, 0)
btn.BackgroundColor3 = Color3.fromRGB(10, 27, 58)
btn.TextColor3 = Color3.fromRGB(255, 84, 104)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 15
btn.Text = "👋 FLING (F)"
btn.AutoButtonColor = false
btn.BorderSizePixel = 0
btn.Active = true
btn.Parent = panel

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 13)
corner.Parent = btn

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 84, 104)
stroke.Thickness = 2
stroke.Transparency = 0.15
stroke.Parent = btn

local info = Instance.new("TextLabel")
info.Name = "Info"
info.Size = UDim2.new(0, 260, 0, 18)
info.Position = UDim2.new(0.5, 0, 0, -22)
info.AnchorPoint = Vector2.new(0.5, 0)
info.BackgroundTransparency = 1
info.Font = Enum.Font.GothamBold
info.TextScaled = true
info.TextColor3 = Color3.fromRGB(103, 232, 255)
info.TextStrokeTransparency = 0.5
info.Text = "Recherche de cible..."
info.Parent = panel

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(0, 260, 0, 18)
status.Position = UDim2.new(0.5, 0, 0, 52)
status.AnchorPoint = Vector2.new(0.5, 0)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextScaled = true
status.TextColor3 = Color3.fromRGB(238, 250, 255)
status.TextStrokeTransparency = 0.5
status.Text = ""
status.Parent = panel

local espBtn = Instance.new("TextButton")
espBtn.Name = "RolesButton"
espBtn.Size = UDim2.new(1, 0, 0, 28)
espBtn.Position = UDim2.new(0, 0, 0, 74)
espBtn.BackgroundColor3 = Color3.fromRGB(8, 22, 44)
espBtn.TextColor3 = Color3.fromRGB(72, 255, 170)
espBtn.Font = Enum.Font.GothamBold
espBtn.TextSize = 12
espBtn.Text = "👁 RÔLES : ON (G)"
espBtn.AutoButtonColor = false
espBtn.BorderSizePixel = 0
espBtn.Active = true
espBtn.Parent = panel

local espCorner = Instance.new("UICorner")
espCorner.CornerRadius = UDim.new(0, 10)
espCorner.Parent = espBtn

local espStroke = Instance.new("UIStroke")
espStroke.Color = Color3.fromRGB(72, 255, 170)
espStroke.Thickness = 1.5
espStroke.Transparency = 0.2
espStroke.Parent = espBtn

if not pcall(function() gui.Parent = parent end) then
	parent = playerGui
	gui.Parent = playerGui
end

--========================= ACTION =========================
local statusToken = 0
local function setStatus(msg, secs)
	statusToken += 1
	local token = statusToken
	status.Text = msg or ""
	if msg and msg ~= "" then
		task.delay(secs or 2, function()
			if statusToken == token then status.Text = "" end
		end)
	end
end

local function updateEspButton()
	espBtn.Text = espEnabled and "👁 RÔLES : ON (G)" or "👁 RÔLES : OFF (G)"
	espBtn.TextColor3 = espEnabled and Color3.fromRGB(72, 255, 170) or Color3.fromRGB(150, 186, 220)
	espStroke.Color = espEnabled and Color3.fromRGB(72, 255, 170) or Color3.fromRGB(110, 140, 180)
end

local function toggleEsp()
	espEnabled = not espEnabled
	if not espEnabled then
		for pl in pairs(espEntries) do clearEsp(pl) end
	end
	updateEspButton()
	setStatus(espEnabled and "ESP rôles activé" or "ESP rôles désactivé", 1.2)
end

local function doFling()
	if flingBusy then return end
	local target = pickTarget()
	if not target then
		setStatus("Aucun joueur à portée", 1.5)
		return
	end
	if not getHRP() then
		setStatus("Personnage introuvable", 1.5)
		return
	end
	flingBusy = true
	setStatus("Geste de la main...", 1.2)
	task.spawn(function() pcall(playHandSwing) end)
	task.wait(0.12)
	local remote = getFlingRemote()
	if remote then
		local ok = pcall(function() remote:FireServer(target.Name, POWER) end)
		if ok then
			setStatus("Fling serveur → " .. target.Name, 1.5)
			task.wait(0.25)
			flingBusy = false
			return
		end
	end
	setStatus("Fling → " .. target.Name, 1.5)
	local pok, ok, res, mode = pcall(clientFling, target, POWER)
	if not pok then
		warn("[NeonFling] " .. tostring(ok))
		setStatus("Erreur pendant le fling", 1.5)
	elseif not ok then
		setStatus("Fling sans effet : " .. tostring(res), 2)
	elseif type(res) == "number" and res >= 0 then
		setStatus(("%s projeté à %d studs ! (%s)"):format(target.Name, math.floor(res + 0.5), tostring(mode)), 2)
	else
		setStatus(("%s projeté hors de la map ! (%s)"):format(target.Name, tostring(mode)), 2)
	end
	flingBusy = false
end

--========================= CONTRÔLES =========================
local conns = {}
local dragging, dragStart, startPos, moved = false, nil, nil, false

local function startDrag(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		moved = false
		dragStart = input.Position
		startPos = panel.Position
		local ended
		ended = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
				if ended then ended:Disconnect() end
			end
		end)
	end
end

conns[#conns + 1] = btn.InputBegan:Connect(startDrag)
conns[#conns + 1] = espBtn.InputBegan:Connect(startDrag)

conns[#conns + 1] = UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		if delta.Magnitude > 6 then moved = true end
		panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)

conns[#conns + 1] = btn.Activated:Connect(function()
	if moved then
		moved = false
		return
	end
	doFling()
end)

conns[#conns + 1] = espBtn.Activated:Connect(function()
	if moved then
		moved = false
		return
	end
	toggleEsp()
end)

conns[#conns + 1] = UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.F then
		doFling()
	elseif input.KeyCode == Enum.KeyCode.G then
		toggleEsp()
	end
end)

-- Mise à jour des rôles (ESP), de la cible et du mode (serveur / client)
task.spawn(function()
	while not stopped and gui.Parent do
		local okRole, myRole = pcall(refreshRoleEsp)
		if not okRole then myRole = nil end
		local t = pickTarget()
		local mode = getFlingRemote() and "serveur ✓" or "client"
		local roleTxt = ""
		if myRole == "murderer" then
			roleTxt = "  •  Toi : MEURTRIER"
		elseif myRole == "sheriff" then
			roleTxt = "  •  Toi : SHÉRIF"
		elseif myRole == "innocent" then
			roleTxt = "  •  Toi : INNOCENT"
		end
		info.Text = (t and ("Cible : " .. t.Name) or "Aucun joueur à portée") .. "  •  " .. mode .. roleTxt
		task.wait(0.35)
	end
end)

local function cleanup()
	stopped = true
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for pl in pairs(espEntries) do clearEsp(pl) end
	pcall(function() gui:Destroy() end)
end
if genv then genv.__NCP_FlingCleanup = cleanup end
