--!nonstrict
--==============================================================
--  NEON SILENT AIM - Script autonome (Xeno / LocalScript Studio)
--  v2.1 - Boutons déplaçables, sans menu ni clé :
--    - Silent Aim : la visée du jeu est redirigée vers le joueur le plus
--      proche du centre de l'écran (sans bouger ta caméra sous Xeno).
--      Les coéquipiers sont ignorés (Team Roblox, attributs du jeu,
--      pseudos dans TEAMMATE_NAMES ou amis Roblox).
--    - Tire à travers les murs (wallbang) : les raycasts de tir
--      traversent les murs jusqu'aux joueurs.
--    - ESP à travers les murs : contour + nom + distance sur chaque joueur.
--    - Anti Katana (Rivals) : ton arme se range face à une Katana qui te
--      fait face (anti-Deflect) et tu esquives ses coups à courte portée.
--    - AUTO KILL : second bouton, te téléporte sur les joueurs (hors
--      coéquipiers) et active ton arme automatiquement.
--    - INVINCIBLE : troisième bouton, santé restaurée en continu, état
--      mort désactivé et dégâts TakeDamage bloqués côté client.
--    - Le combat ne s'active QUE pendant un clic gauche/droit maintenu,
--      ou une gâchette L2 / R2 de manette maintenue.
--    - Cible : la visée reste sur la tête (Head) du joueur tant que le tir
--      est maintenu, avec X/Y souris et GetMouseLocation redirigés (PC).
--    - En Play (Studio, sans hooks), la caméra passe en Scriptable seulement
--      pendant le maintien pour viser la tête, puis est rendue au joueur :
--      le viseur ne saute plus.
--  À utiliser uniquement sur ton propre jeu.
--==============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FOV = 120        -- cône de visée en degrés
local RANGE = 1000     -- portée en studs
local KATANA_RADIUS = 28  -- distance où l'anti-Deflect s'active
local SWING_RANGE = 12   -- distance où un coup de katana est esquivé
local SWING_OFFSET = 10  -- studs de bond latéral
local ESP_COLOR = Color3.fromRGB(255, 84, 104)
local ESP_OUTLINE = Color3.fromRGB(103, 232, 255)

--==============================================================
--  ÉTAT PARTAGÉ ENTRE EXÉCUTIONS (les hooks survivent au re-run)
--==============================================================
local genv = (typeof(getgenv) == "function" and getgenv()) or _G
if type(genv.__NSA_Cleanup) == "function" then
	pcall(genv.__NSA_Cleanup)
	genv.__NSA_Cleanup = nil
end
local shared = genv.__NSA_State
if type(shared) ~= "table" then
	shared = { enabled = false, holding = false, autoKill = false, godMode = false, target = nil, targetPart = nil, targetPos = nil, hooksDone = false, hooksOk = false }
	genv.__NSA_State = shared
end
shared.enabled = false
shared.holding = false
shared.autoKill = false
shared.godMode = false
shared.target, shared.targetPart, shared.targetPos = nil, nil, nil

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

-- Supprime l'ancienne interface si elle existe encore.
pcall(function()
	local parent = uiParent()
	local old = parent:FindFirstChild("NeonSilentAim")
	if old then old:Destroy() end
end)

--==============================================================
--  ESP À TRAVERS LES MURS (Highlight AlwaysOnTop + étiquette)
--==============================================================
local espTagName, espHlName = "NSA_Tag", "NSA_Highlight"
local function clearEsp(pl)
	local ch = pl and pl.Character
	if not ch then return end
	for _, name in ipairs({ espTagName, espHlName }) do
		local d = ch:FindFirstChild(name)
		if d then pcall(function() d:Destroy() end) end
	end
end
local function clearAllEsp()
	for _, pl in ipairs(Players:GetPlayers()) do clearEsp(pl) end
end
local function ensureEsp(pl)
	if pl == player then return end
	local ch = pl.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local head = ch and ch:FindFirstChild("Head")
	if not (ch and hum and head) then return end
	local hl = ch:FindFirstChild(espHlName)
	if not hl then
		hl = Instance.new("Highlight")
		hl.Name = espHlName
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.FillTransparency = 0.65
		hl.OutlineTransparency = 0
		hl.Parent = ch
	end
	local isThreat = shared.katanaThreat and shared.katanaThreat.Player == pl
	hl.FillColor = isThreat and Color3.fromRGB(255, 40, 60) or ((pl == shared.target) and Color3.fromRGB(255, 214, 102) or ESP_COLOR)
	hl.OutlineColor = isThreat and Color3.fromRGB(255, 214, 102) or ESP_OUTLINE
	local tag = head:FindFirstChild(espTagName)
	if not tag then
		tag = Instance.new("BillboardGui")
		tag.Name = espTagName
		tag.AlwaysOnTop = true
		tag.Size = UDim2.fromOffset(170, 34)
		tag.StudsOffset = Vector3.new(0, 2.2, 0)
		tag.Parent = head
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, 1, 0)
		t.Font = Enum.Font.GothamBold
		t.TextSize = 13
		t.TextColor3 = Color3.fromRGB(238, 250, 255)
		t.TextStrokeTransparency = 0.35
		t.TextStrokeColor3 = Color3.fromRGB(3, 14, 32)
		t.Parent = tag
	end
	local label = tag:FindFirstChild("Text")
	if label then
		local myHrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local dist = myHrp and math.floor((head.Position - myHrp.Position).Magnitude + 0.5) or 0
		label.Text = ("%s  ·  %d studs"):format(pl.Name, dist)
		label.TextColor3 = (pl == shared.target or isThreat) and Color3.fromRGB(255, 214, 102) or Color3.fromRGB(238, 250, 255)
	end
end

--==============================================================
--  SILENT AIM (hooks Xeno, repli caméra) - actif seulement en visée
--==============================================================
local aimCamIndex
local hookedAimCam
local function rawCamCF(cam)
	if aimCamIndex then
		local ok, cf = pcall(aimCamIndex, cam, "CFrame")
		if ok and typeof(cf) == "CFrame" then return cf end
	end
	return cam.CFrame
end

local function aimPartOf(pl)
	local ch = pl and pl.Character
	if not ch then return nil end
	local head = ch:FindFirstChild("Head")
	if head and head:IsA("BasePart") then return head end
	local torso = ch:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then return torso end
	local hrp = ch:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then return hrp end
	return nil
end

local function predictPos(part)
	local pos = part.Position
	local ok, vel = pcall(function() return part.AssemblyLinearVelocity end)
	if ok and typeof(vel) == "Vector3" and vel.Magnitude < 1000 then
		local lead = 0.04
		pcall(function()
			local ping = player:GetNetworkPing()
			if type(ping) == "number" and ping > 0 then lead = math.clamp(ping * 0.5, 0.03, 0.25) end
		end)
		pos += vel * lead
	end
	return pos
end

-- Position de visée recalculée à l'instant du hook (plus fraîche qu'une frame).
shared.aimPos = function()
	local part = shared.targetPart
	if part and part.Parent then return predictPos(part) end
	return shared.targetPos
end
local function hookAimPos()
	local fn = shared.aimPos
	if fn then
		local ok, pos = pcall(fn)
		if ok and typeof(pos) == "Vector3" then return pos end
	end
	return shared.targetPos
end

-- Coéquipier : Team Roblox, attributs d'équipe du jeu, liste manuelle ou amis Roblox.
-- Ajoute les pseudos de tes coéquipiers dans TEAMMATE_NAMES si besoin.
local TEAMMATE_NAMES = {}
local IGNORE_FRIENDS = true
local function isTeammate(pl)
	if not pl or pl == player then return false end
	local myTeam = player.Team
	if myTeam ~= nil and pl.Team == myTeam then return true end
	for _, name in ipairs(TEAMMATE_NAMES) do
		if string.lower(pl.Name) == string.lower(name) then return true end
	end
	-- Certains jeux (dont Rivals) gèrent leurs équipes hors du service Teams :
	-- on compare les attributs "Team" / "TeamId" / "TeamName" du joueur et du personnage.
	local objectsMine = { player, player.Character }
	local objectsTheirs = { pl, pl.Character }
	for i = 1, 2 do
		local a, b = objectsMine[i], objectsTheirs[i]
		if a and b then
			for _, key in ipairs({ "Team", "TeamId", "TeamName", "team", "teamId" }) do
				local va = a:GetAttribute(key)
				if va ~= nil and va == b:GetAttribute(key) then return true end
			end
		end
	end
	if IGNORE_FRIENDS then
		local ok, friend = pcall(function() return player:IsFriendsWith(pl.UserId) end)
		if ok and friend then return true end
	end
	return false
end

local lockedTarget, lockedPart
local function aimFind()
	if not (shared.enabled and shared.holding) then
		lockedTarget, lockedPart = nil, nil
		return nil, nil, nil
	end
	local cam = Workspace.CurrentCamera
	if not cam then return nil, nil, nil end
	local camCF = rawCamCF(cam)
	local camPos, look = camCF.Position, camCF.LookVector
	local halfFov = math.rad(math.clamp(FOV, 10, 180) * 0.5)
	local minDot = math.cos(halfFov)
	local best, bestPart, bestDot = nil, nil, -2
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player and not isTeammate(pl) then
			local ch = pl.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local part = aimPartOf(pl)
				if part then
					local to = part.Position - camPos
					local dist = to.Magnitude
					if dist > 1 and dist <= RANGE then
						local dot = look:Dot(to / dist)
						if dot >= minDot and dot > bestDot then best, bestPart, bestDot = pl, part, dot end
					end
				end
			end
		end
	end
	-- Hystérésis : on garde la cible actuelle tant qu'elle reste vivante, à portée
	-- et presque aussi bien centrée, pour éviter que la visée saute entre joueurs.
	if lockedTarget and lockedPart and lockedPart.Parent then
		local hum = lockedTarget.Character and lockedTarget.Character:FindFirstChildOfClass("Humanoid")
		local to = lockedPart.Position - camPos
		local dist = to.Magnitude
		local dot = (dist > 1) and look:Dot(to / dist) or -2
		if hum and hum.Health > 0 and not isTeammate(lockedTarget) and dist <= RANGE and dot >= minDot * 0.92 and dot >= bestDot - 0.06 then
			best, bestPart, bestDot = lockedTarget, lockedPart, dot
		end
	end
	if not best then
		lockedTarget, lockedPart = nil, nil
		return nil, nil, nil
	end
	lockedTarget, lockedPart = best, bestPart
	return best, bestPart, predictPos(bestPart)
end

local function installAimHooks()
	if typeof(hookmetamethod) ~= "function" then return false end
	local cam = Workspace.CurrentCamera
	if not cam then return false end
	if hookedAimCam == cam then return true end
	aimCamIndex = nil -- nouvelle caméra (Play / respawn) : on repart des hooks propres
	local okAny = false
	local function hookMeta(obj, mm, makeHook)
		local prev = nil
		if typeof(getrawmetatable) == "function" then
			local ok, mt = pcall(getrawmetatable, obj)
			if ok and type(mt) == "table" then prev = rawget(mt, mm) end
		end
		local old = type(prev) == "function" and prev or nil
		local function callOld(...)
			if old then return old(...) end
			return nil
		end
		local ok, ret = pcall(hookmetamethod, obj, mm, makeHook(callOld))
		if not ok then return nil end
		if type(ret) == "function" then old = ret end
		return old
	end
	-- Camera.CFrame : les scripts du jeu visent la cible ; le module caméra garde la vraie CFrame.
	aimCamIndex = hookMeta(cam, "__index", function(callOld)
		return function(self, prop)
			local aimPos
			if shared.enabled and shared.holding then aimPos = hookAimPos() end
			if prop == "CFrame" and aimPos and self == Workspace.CurrentCamera then
				local real = callOld(self, prop)
				if not real then return real end
				if debug and debug.info then
					local src = debug.info(2, "s")
					if type(src) == "string" and (string.find(src, "PlayerModule", 1, true) or string.find(src, "CameraModule", 1, true) or string.find(src, "ControlModule", 1, true)) then
						return real
					end
				end
				if (aimPos - real.Position).Magnitude > 0.01 then return CFrame.lookAt(real.Position, aimPos) end
				return real
			end
			return callOld(self, prop)
		end
	end)
	if aimCamIndex then okAny = true end
	local okName = hookMeta(cam, "__namecall", function(callOld)
		return function(self, ...)
			local aimPos
			if shared.enabled and shared.holding then aimPos = hookAimPos() end
			if aimPos and self == Workspace.CurrentCamera then
				local okM, method = pcall(getnamecallmethod)
				if okM and (method == "ViewportPointToRay" or method == "ScreenPointToRay") then
					local origin = rawCamCF(self).Position
					local dir = aimPos - origin
					if dir.Magnitude > 0.001 then return Ray.new(origin, dir.Unit) end
				end
			end
			return callOld(self, ...)
		end
	end)
	if okName then okAny = true end
	-- Souris : Hit, HitPosition, Target, UnitRay, Ray, TargetSurface, X et Y.
	-- Les coordonnées servent à la visée du jeu : sans elles, les tirs ne
	-- restent plus sur la tête de la cible (régression v2.0 corrigée).
	if not shared.globalAimHooksDone then
		shared.globalAimHooksDone = true
		local mouse = player:GetMouse()
		if mouse then
			local okMouse = hookMeta(mouse, "__index", function(callOld)
				return function(self, prop)
					local aimPos
					if shared.enabled and shared.holding then aimPos = hookAimPos() end
					if aimPos and self == mouse then
						local origin = rawCamCF(Workspace.CurrentCamera).Position
						local dir = aimPos - origin
						local mag = dir.Magnitude
						if mag > 0.001 then
							local unit = dir / mag
							if prop == "Hit" then
								return CFrame.lookAt(aimPos, aimPos + unit)
							elseif prop == "HitPosition" then
								return aimPos
							elseif prop == "Target" then
								return shared.targetPart
							elseif prop == "UnitRay" then
								return Ray.new(origin, unit)
							elseif prop == "Ray" then
								return Ray.new(origin, unit * 1000)
							elseif prop == "TargetSurface" then
								return Enum.NormalId.Front
							elseif prop == "X" or prop == "Y" then
								local cam = Workspace.CurrentCamera
								if cam then
									local sp = cam:WorldToViewportPoint(aimPos)
									if prop == "X" then return math.floor(sp.X) end
									return math.floor(sp.Y)
								end
							end
						end
					end
					return callOld(self, prop)
				end
			end)
			if okMouse then okAny = true end
		end
		-- UserInputService:GetMouseLocation() : même redirection vers la cible.
		local uis = UserInputService
		local okUis = hookMeta(uis, "__namecall", function(callOld)
			return function(self, ...)
				if shared.enabled and shared.holding and self == uis then
					local okM, method = pcall(getnamecallmethod)
					if okM and method == "GetMouseLocation" then
						local aimPos = hookAimPos()
						local cam = Workspace.CurrentCamera
						if aimPos and cam then
							local sp = cam:WorldToViewportPoint(aimPos)
							return Vector2.new(sp.X, sp.Y)
						end
					end
				end
				return callOld(self, ...)
			end
		end)
		if okUis then okAny = true end
	end
	-- Le repli caméra reste actif si aucun hook caméra/rayon n'a pu être posé.
	local okCam = (aimCamIndex ~= nil) or okName
	hookedAimCam = (okAny and okCam) and cam or nil
	return hookedAimCam ~= nil
end

--==============================================================
--  TIRER À TRAVERS LES MURS (wallbang)
--==============================================================
local function isCharacterPart(part)
	if not part then return false end
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") then return true end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return false
end

local function wallbangActive()
	return shared.enabled and shared.holding
end

local function throughParams(params)
	local p = RaycastParams.new()
	if params then
		pcall(function() p.CollisionGroup = params.CollisionGroup end)
		pcall(function() p.IgnoreWater = params.IgnoreWater end)
		pcall(function() p.RespectCanCollide = params.RespectCanCollide end)
	end
	local chars = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player and pl.Character then table.insert(chars, pl.Character) end
	end
	if #chars == 0 then return nil end
	pcall(function() p.FilterType = Enum.RaycastFilterType.Include end)
	pcall(function() if p.FilterType ~= Enum.RaycastFilterType.Include then p.FilterType = Enum.RaycastFilterType.Whitelist end end)
	p.FilterDescendantsInstances = chars
	return p
end

local function installWallbangHooks()
	local installed = false
	-- 1) Appels directs : Workspace.Raycast(...) et anciennes fonctions de rayon.
	if typeof(hookfunction) == "function" then
		pcall(function()
			local oldRaycast
			oldRaycast = hookfunction(Workspace.Raycast, function(self, origin, direction, params)
				local res = oldRaycast(self, origin, direction, params)
				if not wallbangActive() or not res or isCharacterPart(res.Instance) then return res end
				if direction.Magnitude < 1 then return res end
				local p = throughParams(params)
				if not p then return res end
				return oldRaycast(self, origin, direction, p) or res
			end)
			installed = true
		end)
		local function wrapLegacy(old)
			return function(self, ray, ...)
				local part, pos, normal, mat = old(self, ray, ...)
				if not wallbangActive() or not part or isCharacterPart(part) then return part, pos, normal, mat end
				local unit = ray.Direction.Unit
				local total = ray.Direction.Magnitude
				if unit.Magnitude < 0.5 or total < 1 then return part, pos, normal, mat end
				local lp, lpos, ln, lm = part, pos, normal, mat
				for _ = 1, 12 do
					local travelled = (lpos - ray.Origin).Magnitude + 0.05
					if travelled >= total then break end
					local r2 = Ray.new(ray.Origin + unit * travelled, unit * (total - travelled))
					local p2, pos2, n2, m2 = old(self, r2, ...)
					if not p2 then return nil end
					if isCharacterPart(p2) then return p2, pos2, n2, m2 end
					lp, lpos, ln, lm = p2, pos2, n2, m2
				end
				return lp, lpos, ln, lm
			end
		end
		for _, name in ipairs({ "FindPartOnRay", "FindPartOnRayWithIgnoreList", "FindPartOnRayWithWhitelist" }) do
			pcall(function()
				local old = Workspace[name]
				if type(old) == "function" then hookfunction(old, wrapLegacy(old)); installed = true end
			end)
		end
	end
	-- 2) Appels méthode : workspace:Raycast(...) passe par __namecall.
	if typeof(hookmetamethod) == "function" and typeof(getnamecallmethod) == "function" then
		pcall(function()
			local oldNamecall
			oldNamecall = hookmetamethod(Workspace, "__namecall", function(self, ...)
				local method = getnamecallmethod()
				if self == Workspace and wallbangActive() then
					if method == "Raycast" then
						local origin, direction, params = ...
						local res = oldNamecall(self, origin, direction, params)
						if res and not isCharacterPart(res.Instance) then
							local p = throughParams(params)
							if p then return oldNamecall(self, origin, direction, p) or res end
						end
						return res
					elseif method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist" then
						local args = table.pack(...)
						local ray = args[1]
						local part, pos, normal, mat = oldNamecall(self, ...)
						if not part or isCharacterPart(part) then return part, pos, normal, mat end
						local unit = ray.Direction.Unit
						local total = ray.Direction.Magnitude
						if unit.Magnitude < 0.5 or total < 1 then return part, pos, normal, mat end
						local lp, lpos, ln, lm = part, pos, normal, mat
						for _ = 1, 12 do
							local travelled = (lpos - ray.Origin).Magnitude + 0.05
							if travelled >= total then break end
							local r2 = Ray.new(ray.Origin + unit * travelled, unit * (total - travelled))
							local p2, pos2, n2, m2 = oldNamecall(self, r2, table.unpack(args, 2, args.n))
							if not p2 then return nil end
							if isCharacterPart(p2) then return p2, pos2, n2, m2 end
							lp, lpos, ln, lm = p2, pos2, n2, m2
						end
						return lp, lpos, ln, lm
					end
				end
				return oldNamecall(self, ...)
			end)
			installed = true
		end)
	end
	return installed
end

-- Les hooks ne sont installés qu'une fois, même si le script est relancé.
if not shared.wallHooksDone then
	shared.wallHooksDone = true
	pcall(function() installWallbangHooks() end)
end
do
	local okAim = false
	pcall(function() okAim = installAimHooks() end)
	if okAim then
		shared.aimHooksDone = true
		shared.hooksOk = true
	end
end
-- Repli sans hooks (Studio / Play) : la caméra passe en Scriptable le temps
-- du maintien et vise la position de la tête, sans lutter contre le
-- PlayerModule ni faire sauter le viseur ; elle est rendue au joueur dès
-- le relâchement (plus de rotation imposée hors tir).
local fallbackOrigType
RunService:BindToRenderStep("NSA_AimFallback", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if shared.hooksOk then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local aiming = shared.enabled and shared.holding and shared.targetPos
	if aiming then
		local camPos = cam.CFrame.Position
		if (shared.targetPos - camPos).Magnitude > 0.5 then
			if fallbackOrigType == nil then fallbackOrigType = cam.CameraType end
			pcall(function()
				if cam.CameraType ~= Enum.CameraType.Scriptable then
					cam.CameraType = Enum.CameraType.Scriptable
				end
				local want = CFrame.lookAt(camPos, shared.targetPos)
				local alpha = math.clamp((dt or (1 / 60)) * 16, 0, 0.45)
				cam.CFrame = cam.CFrame:Lerp(want, alpha)
			end)
		end
	elseif fallbackOrigType ~= nil then
		local ct = fallbackOrigType
		fallbackOrigType = nil
		pcall(function() cam.CameraType = ct or Enum.CameraType.Custom end)
	end
end)

--==============================================================
--  ANTI KATANA (Rivals) : anti-Deflect + esquive + surbrillance
--==============================================================
-- La Katana de Rivals peut renvoyer tes balles pendant son Deflect.
-- Tant qu'un porteur de Katana te fait face à moins de KATANA_RADIUS,
-- ton arme est rangée, puis remise dès que la zone est sûre.
local function katanaOf(pl)
	local ch = pl.Character
	if not ch then return nil end
	for _, tool in ipairs(ch:GetChildren()) do
		if tool:IsA("Tool") and string.find(string.lower(tool.Name), "katana", 1, true) then return tool end
	end
	return nil
end

local function nearestKatana()
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	local best, bestDist = nil, nil
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player then
			local tch = pl.Character
			local hum = tch and tch:FindFirstChildOfClass("Humanoid")
			local thrp = tch and tch:FindFirstChild("HumanoidRootPart")
			local tool = katanaOf(pl)
			if hum and hum.Health > 0 and thrp and tool then
				local delta = hrp.Position - thrp.Position
				local dist = delta.Magnitude
				local facing = dist < 1 or thrp.CFrame.LookVector:Dot(delta.Unit) > 0.05
				if facing and dist <= KATANA_RADIUS and (not bestDist or dist < bestDist) then
					best = { Player = pl, Tool = tool, Root = thrp, Dist = dist }
					bestDist = dist
				end
			end
		end
	end
	return best
end

local savedTool, lastThreatAt = nil, 0
local function restoreTool()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local tool = savedTool
	savedTool = nil
	if tool and tool.Parent and hum then pcall(function() hum:EquipTool(tool) end) end
end
local function antiDeflect(threat)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if threat then
		lastThreatAt = os.clock()
		if not savedTool and hum then
			local tool = hum:FindFirstChildOfClass("Tool")
			if tool and not string.find(string.lower(tool.Name), "katana", 1, true) then
				savedTool = tool
				pcall(function() hum:UnequipTools() end)
			end
		end
	elseif savedTool and os.clock() - lastThreatAt > 0.35 then
		restoreTool()
	end
end

local watchedTool, watchConn, lastDodge = nil, nil, 0
local function watchTool(tool)
	if watchedTool == tool then return end
	if watchConn then watchConn:Disconnect(); watchConn = nil end
	watchedTool = tool
	if tool then
		watchConn = tool.Activated:Connect(function()
			if not shared.enabled then return end
			if os.clock() - lastDodge < 0.45 then return end
			local threat = nearestKatana()
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not (threat and hrp and threat.Dist <= SWING_RANGE) then return end
			lastDodge = os.clock()
			local away = hrp.Position - threat.Root.Position
			away = Vector3.new(away.X, 0, away.Z)
			if away.Magnitude < 0.1 then away = Vector3.new(1, 0, 0) end
			away = away.Unit
			local side = Vector3.new(-away.Z, 0, away.X)
			local dest = hrp.Position + side * SWING_OFFSET + away * 4
			pcall(function()
				hrp.CFrame = CFrame.new(dest) * hrp.CFrame.Rotation
				hrp.AssemblyLinearVelocity = side * 60
			end)
		end)
	end
end

local katanaConn = RunService.Heartbeat:Connect(function()
	if not shared.enabled then
		shared.katanaThreat = nil
		antiDeflect(nil)
		watchTool(nil)
		return
	end
	shared.katanaThreat = nearestKatana()
	watchTool(shared.katanaThreat and shared.katanaThreat.Tool or nil)
	antiDeflect(shared.katanaThreat)
end)

--==============================================================
--  INVINCIBLE : santé restaurée en continu, état mort et dégâts bloqués
--==============================================================
local godHookedHum
local function installGodHook()
	if typeof(hookmetamethod) ~= "function" then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum == godHookedHum then return end -- réessaie à la frame suivante / nouveau personnage
	godHookedHum = hum
	-- Humanoid:TakeDamage(...) ignoré pour ton personnage.
	pcall(function()
		local oldNamecall
		oldNamecall = hookmetamethod(hum, "__namecall", function(self, ...)
			if shared.godMode then
				local okM, method = pcall(getnamecallmethod)
				if okM and method == "TakeDamage" and typeof(self) == "Instance" and self:IsA("Humanoid") and self.Parent == player.Character then
					return
				end
			end
			return oldNamecall(self, ...)
		end)
	end)
end

local lastGodHum
local godShown = { hp = -1, max = -1 }
local function applyGod(hum)
	pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false) end)
	pcall(function() hum.RequiresNeck = false end)
	pcall(function() hum.BreakJointsOnDeath = false end)
	-- Vie maximale boostée (si le jeu la laisse faire) + ForceField anti-explosions.
	pcall(function()
		if hum:GetAttribute("NSA_OrigMax") == nil then hum:SetAttribute("NSA_OrigMax", hum.MaxHealth) end
		if hum.MaxHealth < 1000 then hum.MaxHealth = 1000 end
	end)
	pcall(function() hum.Health = hum.MaxHealth end)
	local ch = hum.Parent
	if ch and not ch:FindFirstChild("NSA_ForceField") then
		local ff = Instance.new("ForceField")
		ff.Name = "NSA_ForceField"
		ff.Visible = false
		ff.Parent = ch
	end
end

local function restoreHealth()
	if not shared.godMode then return end
	installGodHook()
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if hum ~= lastGodHum then
		lastGodHum = hum
		applyGod(hum)
	end
	if hum.Health < hum.MaxHealth then
		pcall(function() hum.Health = hum.MaxHealth end)
	end
end

-- Plusieurs moments du pas physique pour repasser avant la réplication.
local godConn = RunService.Heartbeat:Connect(restoreHealth)
local godConn2
pcall(function() godConn2 = RunService.PreSimulation:Connect(restoreHealth) end)
local godConn3
pcall(function() godConn3 = RunService.Stepped:Connect(restoreHealth) end)

--==============================================================
--  INTERFACE : BOUTONS DÉPLAÇABLES
--==============================================================
local gui = Instance.new("ScreenGui")
gui.Name = "NeonSilentAim"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 90
gui.Parent = uiParent()

local btn = Instance.new("TextButton")
btn.Name = "Toggle"
btn.Size = UDim2.fromOffset(164, 54)
btn.Position = UDim2.new(1, -184, 0.5, 0)
btn.BackgroundColor3 = Color3.fromRGB(8, 22, 48)
btn.BackgroundTransparency = 0.05
btn.Text = ""
btn.AutoButtonColor = false
btn.BorderSizePixel = 0
btn.Active = true
btn.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = btn
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(103, 232, 255)
stroke.Thickness = 1.6
stroke.Transparency = 0.15
stroke.Parent = btn

local title = Instance.new("TextLabel")
title.Name = "Title"
title.BackgroundTransparency = 1
title.Size = UDim2.new(1, -16, 0, 20)
title.Position = UDim2.fromOffset(8, 8)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextColor3 = Color3.fromRGB(238, 250, 255)
title.Text = "🎯 SILENT AIM"
title.Parent = btn

local sub = Instance.new("TextLabel")
sub.Name = "Sub"
sub.BackgroundTransparency = 1
sub.Size = UDim2.new(1, -16, 0, 18)
sub.Position = UDim2.fromOffset(8, 28)
sub.Font = Enum.Font.Gotham
sub.TextSize = 11
sub.TextColor3 = Color3.fromRGB(150, 186, 220)
sub.Text = "OFF · clique pour activer"
sub.Parent = btn

local killBtn = Instance.new("TextButton")
killBtn.Name = "AutoKill"
killBtn.Size = UDim2.fromOffset(164, 54)
killBtn.Position = UDim2.new(1, -184, 0.5, 74)
killBtn.BackgroundColor3 = Color3.fromRGB(8, 22, 48)
killBtn.BackgroundTransparency = 0.05
killBtn.Text = ""
killBtn.AutoButtonColor = false
killBtn.BorderSizePixel = 0
killBtn.Active = true
killBtn.Parent = gui
local killCorner = Instance.new("UICorner")
killCorner.CornerRadius = UDim.new(0, 14)
killCorner.Parent = killBtn
local killStroke = Instance.new("UIStroke")
killStroke.Color = Color3.fromRGB(255, 84, 104)
killStroke.Thickness = 1.6
killStroke.Transparency = 0.15
killStroke.Parent = killBtn

local killTitle = Instance.new("TextLabel")
killTitle.Name = "Title"
killTitle.BackgroundTransparency = 1
killTitle.Size = UDim2.new(1, -16, 0, 20)
killTitle.Position = UDim2.fromOffset(8, 8)
killTitle.Font = Enum.Font.GothamBold
killTitle.TextSize = 14
killTitle.TextColor3 = Color3.fromRGB(238, 250, 255)
killTitle.Text = "💀 AUTO KILL"
killTitle.Parent = killBtn

local killSub = Instance.new("TextLabel")
killSub.Name = "Sub"
killSub.BackgroundTransparency = 1
killSub.Size = UDim2.new(1, -16, 0, 18)
killSub.Position = UDim2.fromOffset(8, 28)
killSub.Font = Enum.Font.Gotham
killSub.TextSize = 11
killSub.TextColor3 = Color3.fromRGB(150, 186, 220)
killSub.Text = "OFF · TP + attaque auto"
killSub.Parent = killBtn

local godBtn = Instance.new("TextButton")
godBtn.Name = "GodMode"
godBtn.Size = UDim2.fromOffset(164, 54)
godBtn.Position = UDim2.new(1, -184, 0.5, 148)
godBtn.BackgroundColor3 = Color3.fromRGB(8, 22, 48)
godBtn.BackgroundTransparency = 0.05
godBtn.Text = ""
godBtn.AutoButtonColor = false
godBtn.BorderSizePixel = 0
godBtn.Active = true
godBtn.Parent = gui
local godCorner = Instance.new("UICorner")
godCorner.CornerRadius = UDim.new(0, 14)
godCorner.Parent = godBtn
local godStroke = Instance.new("UIStroke")
godStroke.Color = Color3.fromRGB(72, 255, 170)
godStroke.Thickness = 1.6
godStroke.Transparency = 0.15
godStroke.Parent = godBtn

local godTitle = Instance.new("TextLabel")
godTitle.Name = "Title"
godTitle.BackgroundTransparency = 1
godTitle.Size = UDim2.new(1, -16, 0, 20)
godTitle.Position = UDim2.fromOffset(8, 8)
godTitle.Font = Enum.Font.GothamBold
godTitle.TextSize = 14
godTitle.TextColor3 = Color3.fromRGB(238, 250, 255)
godTitle.Text = "🛡 INVINCIBLE"
godTitle.Parent = godBtn

local godSub = Instance.new("TextLabel")
godSub.Name = "Sub"
godSub.BackgroundTransparency = 1
godSub.Size = UDim2.new(1, -16, 0, 18)
godSub.Position = UDim2.fromOffset(8, 28)
godSub.Font = Enum.Font.Gotham
godSub.TextSize = 11
godSub.TextColor3 = Color3.fromRGB(150, 186, 220)
godSub.Text = "OFF · clique pour activer"
godSub.Parent = godBtn

local function updateButton()
	if not btn.Parent then return end
	if shared.enabled then
		btn.BackgroundColor3 = Color3.fromRGB(32, 8, 18)
		stroke.Color = Color3.fromRGB(255, 84, 104)
		title.TextColor3 = Color3.fromRGB(255, 120, 140)
		local threat = shared.katanaThreat
		if threat then
			title.Text = "🛡 SILENT AIM · KATANA"
			sub.Text = ("%s · %d studs · arme rangée"):format(threat.Player.Name, math.floor(threat.Dist + 0.5))
			sub.TextColor3 = Color3.fromRGB(255, 120, 140)
		elseif shared.holding then
			title.Text = "🎯 SILENT AIM · TIR"
			sub.Text = shared.target and ("Cible : " .. shared.target.Name) or "En visée…"
			sub.TextColor3 = Color3.fromRGB(103, 232, 255)
		else
			title.Text = "🎯 SILENT AIM · ON"
			sub.Text = "Maintiens clic ou L2 / R2"
			sub.TextColor3 = Color3.fromRGB(255, 214, 102)
		end
	else
		btn.BackgroundColor3 = Color3.fromRGB(8, 22, 48)
		stroke.Color = Color3.fromRGB(103, 232, 255)
		title.TextColor3 = Color3.fromRGB(238, 250, 255)
		title.Text = "🎯 SILENT AIM"
		sub.Text = "OFF · clique pour activer"
		sub.TextColor3 = Color3.fromRGB(150, 186, 220)
	end
end

local function setEnabled(on)
	shared.enabled = on and true or false
	if not shared.enabled then
		shared.target, shared.targetPart, shared.targetPos = nil, nil, nil
		shared.katanaThreat = nil
		watchTool(nil)
		restoreTool()
		clearAllEsp()
	end
	updateButton()
end

local function updateKillButton()
	if not killBtn.Parent then return end
	if shared.autoKill then
		killBtn.BackgroundColor3 = Color3.fromRGB(32, 8, 18)
		killStroke.Color = Color3.fromRGB(255, 84, 104)
		killTitle.TextColor3 = Color3.fromRGB(255, 120, 140)
		killTitle.Text = "💀 AUTO KILL · ON"
		killSub.Text = shared.target and ("TP sur " .. shared.target.Name) or "TP + attaque automatiques"
		killSub.TextColor3 = Color3.fromRGB(255, 120, 140)
	else
		killBtn.BackgroundColor3 = Color3.fromRGB(8, 22, 48)
		killStroke.Color = Color3.fromRGB(255, 84, 104)
		killTitle.TextColor3 = Color3.fromRGB(238, 250, 255)
		killTitle.Text = "💀 AUTO KILL"
		killSub.Text = "OFF · TP + attaque auto"
		killSub.TextColor3 = Color3.fromRGB(150, 186, 220)
	end
end

local function setAutoKill(on)
	shared.autoKill = on and true or false
	updateKillButton()
end

local function updateGodButton()
	if not godBtn.Parent then return end
	if shared.godMode then
		godBtn.BackgroundColor3 = Color3.fromRGB(8, 32, 22)
		godStroke.Color = Color3.fromRGB(72, 255, 170)
		godTitle.TextColor3 = Color3.fromRGB(72, 255, 170)
		godTitle.Text = "🛡 INVINCIBLE · ON"
		godSub.Text = "Santé et état mort bloqués"
		godSub.TextColor3 = Color3.fromRGB(72, 255, 170)
	else
		godBtn.BackgroundColor3 = Color3.fromRGB(8, 22, 48)
		godStroke.Color = Color3.fromRGB(72, 255, 170)
		godTitle.TextColor3 = Color3.fromRGB(238, 250, 255)
		godTitle.Text = "🛡 INVINCIBLE"
		godSub.Text = "OFF · clique pour activer"
		godSub.TextColor3 = Color3.fromRGB(150, 186, 220)
	end
end

local function setGodMode(on)
	shared.godMode = on and true or false
	if shared.godMode then
		installGodHook()
		restoreHealth()
	elseif lastGodHum and lastGodHum.Parent then
		local hum = lastGodHum
		local orig = hum:GetAttribute("NSA_OrigMax")
		pcall(function() hum:SetAttribute("NSA_OrigMax", nil) end)
		if orig then pcall(function() hum.MaxHealth = orig end) end
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true) end)
		pcall(function() hum.RequiresNeck = true end)
		pcall(function() hum.BreakJointsOnDeath = true end)
		local ch = hum.Parent
		local ff = ch and ch:FindFirstChild("NSA_ForceField")
		if ff then pcall(function() ff:Destroy() end) end
	end
	updateGodButton()
end

-- Clic = activer / couper ; glisser = déplacer le bouton.
local dragConns = {}
local function makeDraggable(button, onToggle)
	local dragging, dragStart, startPos, moved = false, nil, nil, false
	table.insert(dragConns, button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			dragStart = input.Position
			startPos = button.Position
		end
	end))
	table.insert(dragConns, button.InputEnded:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if not moved then onToggle() end
			dragging = false
		end
	end))
	table.insert(dragConns, UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			if math.abs(delta.X) + math.abs(delta.Y) > 6 then moved = true end
			button.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
end
makeDraggable(btn, function() setEnabled(not shared.enabled) end)
makeDraggable(killBtn, function() setAutoKill(not shared.autoKill) end)
makeDraggable(godBtn, function() setGodMode(not shared.godMode) end)

--==============================================================
--  MANETTE : L2 / R2 maintenus = clic gauche / droit maintenu
--==============================================================
local GAMEPAD_TRIGGERS = {
	[Enum.KeyCode.ButtonL2] = true,
	[Enum.KeyCode.ButtonR2] = true,
}
local gamepadHeld = {}

local function isTriggerCode(code)
	if typeof(code) ~= "EnumItem" then return false end
	local name = code.Name
	return name == "ButtonL2" or name == "ButtonR2" or name == "ButtonLT" or name == "ButtonRT"
end
local function isGamepadInput(input)
	local t = tostring(input.UserInputType)
	return string.find(t, "Gamepad", 1, true) ~= nil
end

-- Vrai tant que L2 ou R2 est maintenue (valeur analogique suivie par
-- InputChanged + polling des manettes) : relâcher désactive aussitôt,
-- exactement comme le clic gauche/droit sur PC.
local function isGamepadTriggerHeld()
	for _, held in pairs(gamepadHeld) do
		if held then return true end
	end
	if typeof(UserInputService.IsGamepadButtonPressed) == "function" then
		local pads = {}
		if typeof(UserInputService.GetConnectedGamepads) == "function" then
			local ok, list = pcall(function() return UserInputService:GetConnectedGamepads() end)
			if ok and type(list) == "table" then
				for _, pad in ipairs(list) do table.insert(pads, pad) end
			end
		end
		if #pads == 0 then
			-- Repli : certaines versions/exploits ne listent pas les manettes.
			for i = 1, 8 do
				local okCode, padCode = pcall(function() return Enum.UserInputType["Gamepad" .. i] end)
				if okCode and padCode then table.insert(pads, padCode) end
			end
		end
		for _, pad in ipairs(pads) do
			for code in pairs(GAMEPAD_TRIGGERS) do
				local okP, pressed = pcall(function()
					return UserInputService:IsGamepadButtonPressed(pad, code)
				end)
				if okP and pressed then return true end
			end
		end
	end
	return false
end

local gamepadBeganConn = UserInputService.InputBegan:Connect(function(input)
	if isTriggerCode(input.KeyCode) and isGamepadInput(input) then
		gamepadHeld[input.KeyCode] = true
	end
end)
local gamepadEndedConn = UserInputService.InputEnded:Connect(function(input)
	if isTriggerCode(input.KeyCode) then
		gamepadHeld[input.KeyCode] = nil
	end
end)
-- Gâchettes analogiques : Position.Z varie de 0 à 1 pendant l'appui.
local gamepadChangedConn = UserInputService.InputChanged:Connect(function(input)
	if isTriggerCode(input.KeyCode) and isGamepadInput(input) then
		local z = (input.Position and input.Position.Z) or 0
		gamepadHeld[input.KeyCode] = (z > 0.05) or input.UserInputState == Enum.UserInputState.Begin
	end
end)
local gamepadFocusConn = UserInputService.WindowFocusReleased:Connect(function()
	for code in pairs(gamepadHeld) do gamepadHeld[code] = nil end
end)

--==============================================================
--  BOUCLE : cible, maintien souris / manette, ESP
--==============================================================
local espClock = 0
local lastArmed = nil
local lastKatanaShown = nil
local aimConn = RunService.RenderStepped:Connect(function(dt)
	-- La caméra peut apparaître après le lancement ou changer après Play/respawn :
	-- on réinstalle les hooks sur la nouvelle caméra sans empiler les anciens.
	local camNow = Workspace.CurrentCamera
	if not shared.aimHooksDone or (camNow and hookedAimCam ~= camNow) then
		local okAim = false
		pcall(function() okAim = installAimHooks() end)
		if okAim then shared.aimHooksDone = true; shared.hooksOk = true end
	end
	shared.holding = shared.enabled and (
		UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or isGamepadTriggerHeld()
	)
	local pl, part, pos = aimFind()
	shared.target, shared.targetPart, shared.targetPos = pl, part, pos
	local armed = shared.enabled and shared.holding
	if armed ~= lastArmed then
		lastArmed = armed
		updateButton()
	end
	local kp = shared.katanaThreat and shared.katanaThreat.Player
	if kp ~= lastKatanaShown then
		lastKatanaShown = kp
		updateButton()
	end
	-- ESP rafraîchi régulièrement (seulement quand c'est activé).
	espClock += dt or 0
	if shared.enabled and espClock >= 0.15 then
		espClock = 0
		for _, p in ipairs(Players:GetPlayers()) do ensureEsp(p) end
		for _, p in ipairs(Players:GetPlayers()) do
			if not p.Character then clearEsp(p) end
		end
	end
	-- INVINCIBLE : santé affichée en direct sur le bouton.
	if shared.godMode then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			local hp, mx = math.floor(hum.Health + 0.5), math.floor(hum.MaxHealth + 0.5)
			if hp ~= godShown.hp or mx ~= godShown.max then
				godShown.hp, godShown.max = hp, mx
				if godSub and godSub.Parent then godSub.Text = ("HP %d / %d"):format(hp, mx) end
			end
		end
	end
end)

--==============================================================
--  AUTO KILL : téléportation sur le joueur + activation de l'arme
--==============================================================
local lastKill = 0
local killConn = RunService.Heartbeat:Connect(function()
	if not shared.autoKill then return end
	local now = os.clock()
	if now - lastKill < 0.15 then return end
	lastKill = now
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum and hum.Health > 0) then return end
	-- Cible : celle du silent aim si elle est valide, sinon la plus proche.
	local dest = shared.targetPart
	if not (dest and dest.Parent) then
		local bestDist
		for _, pl in ipairs(Players:GetPlayers()) do
			if pl ~= player and not isTeammate(pl) then
				local tch = pl.Character
				local thum = tch and tch:FindFirstChildOfClass("Humanoid")
				local thrp = tch and tch:FindFirstChild("HumanoidRootPart")
				if thum and thum.Health > 0 and thrp then
					local d = (thrp.Position - hrp.Position).Magnitude
					if not bestDist or d < bestDist then dest, bestDist = thrp, d end
				end
			end
		end
	end
	if not dest then return end
	pcall(function()
		hrp.CFrame = CFrame.lookAt(dest.Position - dest.CFrame.LookVector * 2, dest.Position)
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
	end)
	-- Active l'arme SEULEMENT si elle est déjà équipée : une arme qui vient
	-- d'être rééquipée n'est prête qu'à la frame suivante (sinon Activate ne fait rien).
	local tool = hum:FindFirstChildOfClass("Tool")
	if tool then
		pcall(function() tool.Enabled = true end)
		pcall(function() tool:Activate() end)
		if typeof(firesignal) == "function" then pcall(firesignal, tool.Activated) end
		if typeof(mouse1click) == "function" then pcall(mouse1click) end
	elseif not savedTool then
		local bp = player:FindFirstChild("Backpack")
		if bp then
			for _, t in ipairs(bp:GetChildren()) do
				if t:IsA("Tool") then
					pcall(function() hum:EquipTool(t) end)
					break
				end
			end
		end
	end
end)

local function cleanup()
	pcall(function() aimConn:Disconnect() end)
	pcall(function() katanaConn:Disconnect() end)
	pcall(function() killConn:Disconnect() end)
	pcall(function() godConn:Disconnect() end)
	if godConn2 then pcall(function() godConn2:Disconnect() end) end
	if godConn3 then pcall(function() godConn3:Disconnect() end) end
	for _, c in ipairs(dragConns) do pcall(function() c:Disconnect() end) end
	pcall(function() if watchConn then watchConn:Disconnect() end end)
	pcall(function() gamepadBeganConn:Disconnect() end)
	pcall(function() gamepadEndedConn:Disconnect() end)
	pcall(function() gamepadChangedConn:Disconnect() end)
	pcall(function() gamepadFocusConn:Disconnect() end)
	for code in pairs(gamepadHeld) do gamepadHeld[code] = nil end
	-- Repli caméra : on retire le binding et on rend la caméra au joueur.
	pcall(function() RunService:UnbindFromRenderStep("NSA_AimFallback") end)
	if fallbackOrigType ~= nil then
		local cam = Workspace.CurrentCamera
		local ct = fallbackOrigType
		fallbackOrigType = nil
		if cam then pcall(function() cam.CameraType = ct or Enum.CameraType.Custom end) end
	end
	shared.autoKill = false
	if shared.godMode then setGodMode(false) end
	shared.godMode = false
	pcall(restoreTool)
	clearAllEsp()
	pcall(function() gui:Destroy() end)
end
genv.__NSA_Cleanup = cleanup
updateButton()
updateKillButton()
updateGodButton()
