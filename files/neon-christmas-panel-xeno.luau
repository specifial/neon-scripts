--!nonstrict
--==============================================================
--  NEON CHRISTMAS PANEL — Script Luau unique
--  Compatible : Xeno Executor (colle le script dans l'exécuteur et lance-le)
--  et LocalScript Studio (StarterPlayer > StarterPlayerScripts).
--  À utiliser uniquement sur ton propre jeu.
--  Comptes de démo, clés et réglages : voir CONFIG ci-dessous.
--  Compte démo : admin / Noel2026   |   Clés : NOEL-2026-NEON, CIEL-NOEL-2026, XMAS-VIP1-2026
--==============================================================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Compatibilité Xeno / exécuteurs : l'interface va dans gethui() ou CoreGui si
-- l'environnement le permet, sinon dans PlayerGui (Studio / LocalScript classique).
local ENV = nil
do
	local ok, env = pcall(function() return getgenv() end)
	if ok and type(env) == "table" then ENV = env end
end
local function getHiddenUi()
	local ok, hui = pcall(function() return gethui() end)
	if ok and typeof(hui) == "Instance" then return hui end
	return nil
end
local function getCoreGui()
	local ok, cg = pcall(function() return game:GetService("CoreGui") end)
	if not (ok and typeof(cg) == "Instance") then return nil end
	-- Vérifie que CoreGui est réellement utilisable ici (bloqué dans un LocalScript classique)
	local usable = pcall(function() cg:FindFirstChild("Chat") end)
	if usable then return cg end
	return nil
end
local guiParent = getHiddenUi() or getCoreGui() or playerGui

-- Nettoyage d'une exécution précédente (relancer le script dans Xeno remplace l'ancien panneau)
do
	if ENV then
		local prev = rawget(ENV, "NeonChristmasPanelGui")
		if prev then pcall(function() prev:Destroy() end) end
		rawset(ENV, "NeonChristmasPanelGui", nil)
	end
	local function destroyOldIn(place)
		if not place then return end
		local ok, old = pcall(function() return place:FindFirstChild("NeonChristmasPanel") end)
		if ok and old then pcall(function() old:Destroy() end) end
	end
	destroyOldIn(playerGui)
	destroyOldIn(getHiddenUi())
	destroyOldIn(getCoreGui())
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
		end
	end)
	local oldMusic = SoundService:FindFirstChild("NCP_Music")
	if oldMusic then pcall(function() oldMusic:Destroy() end) end
end

-- Anti-kick local (Xeno) : bloque les appels Player:Kick / Kick côté client.
-- Ne protège pas d'un kick décidé par le serveur ni d'une fermeture de Roblox.
do
	pcall(function()
		if typeof(hookmetamethod) == "function" and typeof(getnamecallmethod) == "function" then
			local oldNamecall
			oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
				local method = getnamecallmethod()
				if (method == "Kick" or method == "kick") and (self == player or self == Players) then
					return nil
				end
				return oldNamecall(self, ...)
			end)
		end
	end)
end

local CONFIG = {
	Version = "1.9.0",
	DemoAccounts = { { username = "admin", password = "Noel2026", role = "Admin" } },
	Keys = {
		{ key = "NOEL-2026-NEON", tier = "Neon", maxUses = math.huge },
		{ key = "CIEL-NOEL-2026", tier = "Sky VIP", maxUses = math.huge },
		{ key = "XMAS-VIP1-2026", tier = "VIP Doré", maxUses = 1 },
	},
	MusicId = "rbxassetid://1840798546", -- Jingle Bells (APM) — remplace par l'ID d'une musique publique de ton choix.
	FlySpeed = 60,
	SnowMax = 90,
	-- Fond de l'interface : 0 = voile opaque, 0.55 = jeu visible à 45 %, 1 = aucun voile.
	BackdropTransparency = 0.55,
	-- true = réaffiche les grands cercles colorés décoratifs derrière la fenêtre.
	BackdropOrbs = false,
}

local C = {
	cyan = Color3.fromRGB(103, 232, 255), blue = Color3.fromRGB(0, 170, 255),
	ice = Color3.fromRGB(214, 248, 255), navy = Color3.fromRGB(5, 12, 30),
	card = Color3.fromRGB(10, 27, 58), card2 = Color3.fromRGB(14, 38, 80),
	text = Color3.fromRGB(238, 250, 255), dim = Color3.fromRGB(150, 186, 220),
	red = Color3.fromRGB(255, 84, 104), green = Color3.fromRGB(72, 255, 170),
	gold = Color3.fromRGB(255, 214, 102), dark = Color3.fromRGB(3, 14, 32),
}

-- Utilitaires génériques
local function tw(o, t, p, style, dir, rep, rev, delay)
	local ti = TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out, rep or 0, rev or false, delay or 0)
	local tween = TweenService:Create(o, ti, p)
	tween:Play()
	return tween
end
local function new(class, props, children)
	local i = Instance.new(class)
	if props then for k, v in pairs(props) do i[k] = v end end
	if children then for _, c in ipairs(children) do c.Parent = i end end
	return i
end
local function corner(p, r) return new("UICorner", { CornerRadius = UDim.new(0, r), Parent = p }) end
local function stroke(p, color, th, trans)
	return new("UIStroke", { Color = color, Thickness = th or 1, Transparency = trans or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p })
end
local function grad(p, c1, c2, rot)
	return new("UIGradient", { Color = ColorSequence.new(c1, c2), Rotation = rot or 0, Parent = p })
end
local function pad(p, l, t, r, b)
	return new("UIPadding", { PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t), PaddingRight = UDim.new(0, r), PaddingBottom = UDim.new(0, b), Parent = p })
end
local function lbl(parent, text, size, color, font, props)
	local p = { Text = text, TextSize = size, TextColor3 = color or C.text, Font = font or Enum.Font.GothamMedium,
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Parent = parent }
	for k, v in pairs(props or {}) do p[k] = v end
	return new("TextLabel", p)
end
local function getHum() local c = player.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function getHRP() local c = player.Character; return c and c:FindFirstChild("HumanoidRootPart") end

local State = {
	speed = 16, jump = 50, fov = 70, gravity = Workspace.Gravity,
	time = Lighting.ClockTime, fog = math.clamp(Lighting.FogEnd, 30, 5000),
	fullbright = false, fly = false, noclip = false, infJump = false, ghost = false,
	snow = 2, music = false, trail = false, aura = false,
	silentAim = false, silentAimFov = 70, silentAimRange = 400, silentAimHead = true, silentAimHold = false, wallbang = false,
}
local Orig = {
	clock = Lighting.ClockTime, fogEnd = Lighting.FogEnd, fogStart = Lighting.FogStart, fogColor = Lighting.FogColor,
	brightness = Lighting.Brightness, ambient = Lighting.Ambient, outdoor = Lighting.OutdoorAmbient,
	shadows = Lighting.GlobalShadows, diffuse = Lighting.EnvironmentDiffuseScale, specular = Lighting.EnvironmentSpecularScale,
	gravity = Workspace.Gravity, fov = (Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView) or 70,
}

-- Déclarations anticipées (remplies plus bas)
local UI = {}
local Aim = {}
local refreshUI, toast, runCommand, pushLog, clearLog, flashScreen, stopFollow, refreshPlayersPage, flingAllPlayers
local doLogout, tryLogin, tryRegister, tryActivateKey, minimizePanel, restorePanel, updateAccountUI
local statAccount, statKey, statNoel, noelBig, noelSub

--==============================================================
--  EFFETS / CONTRÔLEURS
--==============================================================
local function applySpeed(v)
	v = math.clamp(tonumber(v) or 16, 0, 500); State.speed = v
	local h = getHum(); if h then h.WalkSpeed = v end
	return true, ("Vitesse réglée sur %d."):format(v)
end
local function applyJump(v)
	v = math.clamp(tonumber(v) or 50, 0, 800); State.jump = v
	local h = getHum(); if h then h.UseJumpPower = true; h.JumpPower = v end
	return true, ("Saut réglé sur %d."):format(v)
end
local function applyFov(v)
	v = math.clamp(tonumber(v) or 70, 30, 120); State.fov = v
	if Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView = v end
	return true, ("Champ de vision réglé sur %d degrés."):format(v)
end
local function applyGravity(v)
	v = math.clamp(tonumber(v) or 196.2, 0, 500); State.gravity = v; Workspace.Gravity = v
	return true, ("Gravité réglée sur %.1f."):format(v)
end
local function applyTime(v)
	v = math.clamp(tonumber(v) or 14, 0, 24); State.time = v; Lighting.ClockTime = v
	return true, ("Heure réglée sur %.1f h."):format(v)
end
local function applyFog(v)
	v = math.clamp(tonumber(v) or 1000, 30, 5000); State.fog = v
	Lighting.FogEnd = v; Lighting.FogStart = math.min(Orig.fogStart, v * 0.25)
	return true, ("Brouillard réglé sur %d."):format(v)
end
local function applyFullbright(on)
	on = on and true or false; State.fullbright = on
	if on then
		Lighting.Brightness = 2; Lighting.Ambient = Color3.fromRGB(170, 170, 170)
		Lighting.OutdoorAmbient = Color3.fromRGB(170, 170, 170); Lighting.GlobalShadows = false
		Lighting.EnvironmentDiffuseScale = 0.5; Lighting.EnvironmentSpecularScale = 0.5
	else
		Lighting.Brightness = Orig.brightness; Lighting.Ambient = Orig.ambient; Lighting.OutdoorAmbient = Orig.outdoor
		Lighting.GlobalShadows = Orig.shadows; Lighting.EnvironmentDiffuseScale = Orig.diffuse; Lighting.EnvironmentSpecularScale = Orig.specular
	end
	return true, on and "Fullbright activé." or "Fullbright désactivé."
end

-- Caméra réelle : le hook du Silent Aim (Xeno) redirige Camera.CFrame pour les scripts du jeu.
local aimCamIndex
local function rawCamCF(cam)
	if aimCamIndex then
		local ok, cf = pcall(aimCamIndex, cam, "CFrame")
		if ok and typeof(cf) == "CFrame" then return cf end
	end
	return cam.CFrame
end

local flyConn, flyBV, flyBG
local function applyFly(on)
	on = on and true or false
	if on == State.fly then return true, on and "Le vol est déjà activé." or "Le vol est déjà désactivé." end
	if on then
		local hrp, hum = getHRP(), getHum()
		if not (hrp and hum) then return false, "Personnage introuvable." end
		State.fly = true; hum.PlatformStand = true
		flyBV = new("BodyVelocity", { MaxForce = Vector3.new(1e5, 1e5, 1e5), Velocity = Vector3.zero, Parent = hrp })
		flyBG = new("BodyGyro", { MaxTorque = Vector3.new(1e5, 1e5, 1e5), P = 1e4, D = 500, Parent = hrp })
		flyConn = RunService.RenderStepped:Connect(function()
			local cam, h2 = Workspace.CurrentCamera, getHRP()
			if not (cam and h2 and flyBV and flyBV.Parent) then return end
			local camCF = rawCamCF(cam)
			local dir = Vector3.zero
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += camCF.LookVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= camCF.LookVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += camCF.RightVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= camCF.RightVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
			flyBV.Velocity = dir.Magnitude > 0 and dir.Unit * CONFIG.FlySpeed or Vector3.zero
			flyBG.CFrame = CFrame.new(h2.Position, h2.Position + camCF.LookVector)
		end)
		return true, "Vol activé ! Utilise WASD + Espace / Ctrl gauche."
	else
		State.fly = false
		if flyConn then flyConn:Disconnect(); flyConn = nil end
		if flyBV then flyBV:Destroy(); flyBV = nil end
		if flyBG then flyBG:Destroy(); flyBG = nil end
		local hum = getHum(); if hum then hum.PlatformStand = false end
		return true, "Vol désactivé."
	end
end

local noclipConn, noclipSaved = nil, {}
local function applyNoclip(on)
	on = on and true or false; State.noclip = on
	if on and not noclipConn then
		noclipConn = RunService.Stepped:Connect(function()
			local ch = player.Character; if not ch then return end
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then noclipSaved[p] = true; p.CanCollide = false end
			end
		end)
	elseif not on and noclipConn then
		noclipConn:Disconnect(); noclipConn = nil
		for p in pairs(noclipSaved) do if p and p.Parent then p.CanCollide = true end end
		table.clear(noclipSaved)
	end
	return true, on and "Noclip activé : tu traverses les murs." or "Noclip désactivé."
end

local infJumpConn
local function applyInfJump(on)
	on = on and true or false; State.infJump = on
	if on and not infJumpConn then
		infJumpConn = UserInputService.JumpRequest:Connect(function()
			if State.infJump then local h = getHum(); if h and h.Health > 0 then h.Jump = true end end
		end)
	elseif not on and infJumpConn then
		infJumpConn:Disconnect(); infJumpConn = nil
	end
	return true, on and "Saut infini activé." or "Saut infini désactivé."
end

local ghostSaved = {}
local function setGhostOn(ch)
	if not ch then return end
	for _, p in ipairs(ch:GetDescendants()) do
		if p:IsA("BasePart") then
			if State.ghost then
				if ghostSaved[p] == nil then ghostSaved[p] = p.LocalTransparencyModifier end
				p.LocalTransparencyModifier = 1
			elseif ghostSaved[p] ~= nil then
				p.LocalTransparencyModifier = ghostSaved[p]; ghostSaved[p] = nil
			end
		end
	end
end
local function applyGhost(on)
	on = on and true or false; State.ghost = on
	setGhostOn(player.Character)
	if not on then
		for p in pairs(ghostSaved) do if p and p.Parent then p.LocalTransparencyModifier = 0 end end
		table.clear(ghostSaved)
	end
	return true, on and "Mode fantôme activé (visible seulement par toi)." or "Mode fantôme désactivé."
end

local music = new("Sound", { Name = "NCP_Music", SoundId = CONFIG.MusicId, Looped = true, Volume = 0.3, Parent = SoundService })
local function applyMusic(on)
	on = on and true or false; State.music = on
	music.SoundId = CONFIG.MusicId
	if on then
		local ok = pcall(function() music:Play() end)
		if not ok then return false, "Impossible de lire la musique (ID audio invalide ?)." end
		return true, "Musique de Noël activée."
	end
	pcall(function() music:Stop() end)
	return true, "Musique désactivée."
end

local flakes = {}
local SNOW_COUNTS = { 0, 26, 50, CONFIG.SnowMax }
local function applySnow(level)
	level = math.clamp(math.floor(tonumber(level) or 2), 0, 3); State.snow = level
	local n = SNOW_COUNTS[level + 1] or 0
	for i, f in ipairs(flakes) do
		f.on = i <= n; f.el.Visible = f.on
		if f.on and f.y == nil then f.y = math.random(-40, 560) end
	end
	local names = { "Neige arrêtée.", "Neige douce activée.", "Neige forte activée.", "Blizzard activé !" }
	return true, names[level + 1]
end

local function attachTrail()
	local hrp = getHRP(); if not hrp or hrp:FindFirstChild("NCP_Trail") then return end
	local a0 = new("Attachment", { Name = "NCP_A0", Position = Vector3.new(0, 0.65, 0), Parent = hrp })
	local a1 = new("Attachment", { Name = "NCP_A1", Position = Vector3.new(0, -0.65, 0), Parent = hrp })
	new("Trail", {
		Name = "NCP_Trail", Attachment0 = a0, Attachment1 = a1, Lifetime = 0.45, MinLength = 0.1, FaceCamera = true,
		LightEmission = 1, WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.cyan), ColorSequenceKeypoint.new(0.5, C.ice), ColorSequenceKeypoint.new(1, C.blue) }),
		Parent = hrp,
	})
end
local function detachTrail()
	local hrp = getHRP(); if not hrp then return end
	for _, n in ipairs({ "NCP_Trail", "NCP_A0", "NCP_A1" }) do
		local d = hrp:FindFirstChild(n); if d then d:Destroy() end
	end
end
local function applyTrail(on)
	on = on and true or false; State.trail = on
	if on then attachTrail() else detachTrail() end
	return true, on and "Traînée néon activée." or "Traînée néon désactivée."
end

local function attachAura()
	local hrp = getHRP(); if not hrp or hrp:FindFirstChild("NCP_Aura") then return end
	local em = new("ParticleEmitter", {
		Name = "NCP_Aura", Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 22,
		Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(0.5, 1.8), SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.cyan), ColorSequenceKeypoint.new(0.5, C.gold), ColorSequenceKeypoint.new(1, C.ice) }),
		LightEmission = 1, Parent = hrp,
	})
	em:Emit(20)
end
local function detachAura()
	local hrp = getHRP(); if not hrp then return end
	local d = hrp:FindFirstChild("NCP_Aura"); if d then d:Destroy() end
end
local function applyAura(on)
	on = on and true or false; State.aura = on
	if on then attachAura() else detachAura() end
	return true, on and "Aura de Noël activée." or "Aura de Noël désactivée."
end

--==============================================================
--  SILENT AIM : redirige la visée des scripts du jeu vers la cible
--==============================================================
-- Sous Xeno (hookmetamethod) : les lectures Camera.CFrame / Mouse.Hit /
-- Camera:ViewportPointToRay des scripts du jeu visent la cible sans bouger la
-- caméra ("silencieux"). Sans hooks (Studio) : la caméra est orientée vers la cible.
do
	local aimTarget, aimTargetPart, aimTargetPos
	local aimArmed, aimHooksOk, aimBindDone, aimHooksTried = false, false, false, false
	local aimOldIdxCam, aimOldIdxMouse, aimOldNamecallCam, aimMouse

	local function aimPartOf(pl)
		local ch = pl and pl.Character
		if not ch then return nil end
		local head = ch:FindFirstChild("Head")
		if State.silentAimHead and head and head:IsA("BasePart") then return head end
		local hrp = ch:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then return hrp end
		if head and head:IsA("BasePart") then return head end
		return nil
	end

	local function aimFind()
		local cam = Workspace.CurrentCamera
		if not (cam and State.silentAim) then return nil, nil, nil end
		local camCF = rawCamCF(cam)
		local camPos, look = camCF.Position, camCF.LookVector
		local maxDist = math.max(1, tonumber(State.silentAimRange) or 400)
		local halfFov = math.rad(math.clamp(tonumber(State.silentAimFov) or 70, 10, 180) * 0.5)
		local bestDot = math.cos(halfFov)
		local best, bestPart, bestPos = nil, nil, nil
		for _, pl in ipairs(Players:GetPlayers()) do
			if pl ~= player then
				local ch = pl.Character
				local hum = ch and ch:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					local part = aimPartOf(pl)
					if part then
						local to = part.Position - camPos
						local dist = to.Magnitude
						if dist > 1 and dist <= maxDist then
							local dot = look:Dot(to / dist)
							if dot >= bestDot then best, bestPart, bestPos, bestDot = pl, part, part.Position, dot end
						end
					end
				end
			end
		end
		return best, bestPart, bestPos
	end

	local function aimIsArmed()
		if not (State.silentAim and aimTargetPos) then return false end
		if State.silentAimHold then
			local held = false
			pcall(function()
				held = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
					or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			end)
			if not held then pcall(function() held = UserInputService:IsMouseButtonPressed(Enum.UserInputType.Touch) end) end
			if not held then return false end
		end
		return true
	end

	-- Un hook par metamethod, avec récupération de l'ancien via getrawmetatable
	-- (ou via la valeur retournée par hookmetamethod) et repli silencieux si indisponible.
	local function aimHookMeta(obj, mm, makeHook)
		if typeof(hookmetamethod) ~= "function" then return nil end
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
		local hookFn = makeHook(callOld)
		local ok, ret = pcall(hookmetamethod, obj, mm, hookFn)
		if not ok then return nil end
		if type(ret) == "function" and ret ~= hookFn then old = ret end
		if not old then return nil end
		return old
	end

	local function aimTrySetup()
		if aimHooksTried then return end
		local cam = Workspace.CurrentCamera
		if not cam then return end
		aimHooksTried = true
		if typeof(hookmetamethod) == "function" then
			-- Camera.CFrame : les scripts du jeu lisent la visée vers la cible. Le contrôle
			-- caméra de Roblox (PlayerModule / CameraModule / ControlModule) garde la vraie CFrame.
			local oldIdx = aimHookMeta(cam, "__index", function(callOld)
				return function(self, prop)
					if prop == "CFrame" and aimArmed and aimTargetPos and self == Workspace.CurrentCamera then
						local real = callOld(self, prop)
						if not real then return real end
						if debug and debug.info then
							local src = debug.info(2, "s")
							if type(src) == "string" and (string.find(src, "PlayerModule", 1, true) or string.find(src, "CameraModule", 1, true) or string.find(src, "ControlModule", 1, true)) then
								return real
							end
						end
						if (aimTargetPos - real.Position).Magnitude > 0.01 then return CFrame.lookAt(real.Position, aimTargetPos) end
						return real
					end
					return callOld(self, prop)
				end
			end)
			if oldIdx then aimOldIdxCam = oldIdx; aimCamIndex = oldIdx end
			-- Camera:ViewportPointToRay / ScreenPointToRay : rayon redirigé vers la cible.
			aimOldNamecallCam = aimHookMeta(cam, "__namecall", function(callOld)
				return function(self, ...)
					if aimArmed and aimTargetPos and self == Workspace.CurrentCamera then
						local okM, method = pcall(getnamecallmethod)
						if okM and (method == "ViewportPointToRay" or method == "ScreenPointToRay") then
							local origin = rawCamCF(self).Position
							local dir = aimTargetPos - origin
							if dir.Magnitude > 0.001 then return Ray.new(origin, dir.Unit) end
						end
					end
					return callOld(self, ...)
				end
			end)
			-- Souris : Hit, HitPosition, Target, UnitRay, Ray et TargetSurface visent la cible.
			aimMouse = player:GetMouse()
			if aimMouse then
				aimOldIdxMouse = aimHookMeta(aimMouse, "__index", function(callOld)
					return function(self, prop)
						if aimArmed and aimTargetPos and self == aimMouse then
							local cam = Workspace.CurrentCamera
							local origin = cam and rawCamCF(cam).Position
							if origin then
								local dir = aimTargetPos - origin
								local mag = dir.Magnitude
								if mag > 0.001 then
									local unit = dir / mag
									if prop == "Hit" then
										return CFrame.lookAt(aimTargetPos, aimTargetPos + unit)
									elseif prop == "HitPosition" then
										return aimTargetPos
									elseif prop == "Target" then
										return aimTargetPart
									elseif prop == "UnitRay" then
										return Ray.new(origin, unit)
									elseif prop == "Ray" then
										return Ray.new(origin, unit * 1000)
									elseif prop == "TargetSurface" then
										return Enum.NormalId.Front
									end
								end
							end
						end
						return callOld(self, prop)
					end
				end)
			end
			aimHooksOk = (aimOldIdxCam ~= nil) or (aimOldNamecallCam ~= nil) or (aimOldIdxMouse ~= nil)
		end
		if not aimBindDone then
			aimBindDone = true
			-- Repli sans hooks (Studio) : orientation de la caméra vers la cible.
			pcall(function()
				RunService:BindToRenderStep("NCP_SilentAim", Enum.RenderPriority.Camera.Value + 1, function()
					if aimHooksOk or not (aimArmed and aimTargetPos) then return end
					local cam = Workspace.CurrentCamera
					if not cam then return end
					local cp = rawCamCF(cam).Position
					if (aimTargetPos - cp).Magnitude > 0.01 then
						pcall(function() cam.CFrame = CFrame.lookAt(cp, aimTargetPos) end)
					end
				end)
			end)
		end
	end
	aimTrySetup()

	local function aimTick()
		local pl, part, pos = aimFind()
		aimTarget, aimTargetPart, aimTargetPos = pl, part, pos
		aimArmed = aimIsArmed()
		local txt
		if not State.silentAim then
			txt = "Silent Aim désactivé."
		elseif aimTarget and aimTargetPos then
			local cam = Workspace.CurrentCamera
			local dist = 0
			if cam then dist = (aimTargetPos - rawCamCF(cam).Position).Magnitude end
			txt = ("Cible : %s (%d studs)%s"):format(aimTarget.Name, math.floor(dist + 0.5), aimHooksOk and "" or " — mode caméra")
		else
			txt = "Aucune cible dans le cône."
		end
		local st = UI.silentAimStatus
		if st and st.Text ~= txt then
			st.Text = txt
			st.TextColor3 = (State.silentAim and aimTargetPos) and C.cyan or C.dim
		end
	end
	RunService.RenderStepped:Connect(function()
		if not aimHooksTried then aimTrySetup() end
		aimTick()
	end)

	Aim.toggle = function(on)
		on = on and true or false
		State.silentAim = on
		if not on then aimArmed = false; aimTarget, aimTargetPart, aimTargetPos = nil, nil, nil end
		return true, on and "Silent Aim activé." or "Silent Aim désactivé."
	end
	Aim.setFov = function(v)
		v = math.clamp(tonumber(v) or 70, 10, 180); State.silentAimFov = v
		return true, ("Cône de visée du Silent Aim réglé sur %d°."):format(math.floor(v + 0.5))
	end
	Aim.setRange = function(v)
		v = math.clamp(tonumber(v) or 400, 30, 2000); State.silentAimRange = v
		return true, ("Portée du Silent Aim réglée sur %d studs."):format(math.floor(v + 0.5))
	end
	Aim.toggleHead = function(on)
		on = on and true or false; State.silentAimHead = on
		return true, on and "Silent Aim : vise la tête." or "Silent Aim : vise le torse."
	end
	Aim.toggleHold = function(on)
		on = on and true or false; State.silentAimHold = on
		return true, on and "Silent Aim : actif seulement pendant un clic maintenu." or "Silent Aim : actif en permanence."
	end
end

--==============================================================
--  TIRER À TRAVERS LES MURS (wallbang)
--==============================================================
-- Sous Xeno (hookfunction) : les raycasts de tir traversent les murs
-- jusqu'aux joueurs tant que l'option est active ET qu'une arme est
-- équipée. Sans hookfunction (Studio), l'option est indisponible.
local applyWallbang
do
	local installed = false
	local canHook = typeof(hookfunction) == "function"

	local function isCharacterPart(part)
		if not part then return false end
		local model = part:FindFirstAncestorOfClass("Model")
		while model do
			if model:FindFirstChildOfClass("Humanoid") then return true end
			model = model:FindFirstAncestorOfClass("Model")
		end
		return false
	end

	local function active()
		if not State.wallbang then return false end
		local ch = player.Character
		if not ch then return false end
		return ch:FindFirstChildOfClass("Tool") ~= nil
	end

	local function install()
		if installed or not canHook then return installed end
		installed = true

		-- Workspace:Raycast(origine, direction, params) : recast en n'autorisant que
		-- les personnages des autres joueurs quand le rayon tape un mur.
		local oldRaycast
		pcall(function()
			oldRaycast = hookfunction(Workspace.Raycast, function(self, origin, direction, params)
				local res = oldRaycast(self, origin, direction, params)
				if not active() or not res or isCharacterPart(res.Instance) then return res end
				if direction.Magnitude < 1 then return res end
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
				if #chars == 0 then return res end
				pcall(function() p.FilterType = Enum.RaycastFilterType.Include end)
				pcall(function() if p.FilterType ~= Enum.RaycastFilterType.Include then p.FilterType = Enum.RaycastFilterType.Whitelist end end)
				p.FilterDescendantsInstances = chars
				local res2 = oldRaycast(self, origin, direction, p)
				return res2 or res
			end)
		end)

		-- Anciennes fonctions de rayon (jeux plus vieux) : on avance au-delà du mur.
		local function wrapLegacy(old)
			return function(self, ray, ...)
				local part, pos, normal, mat = old(self, ray, ...)
				if not active() or not part or isCharacterPart(part) then return part, pos, normal, mat end
				local unit = ray.Direction.Unit
				local total = ray.Direction.Magnitude
				if unit.Magnitude < 0.5 or total < 1 then return part, pos, normal, mat end
				local lastPart, lastPos, lastNormal, lastMat = part, pos, normal, mat
				for _ = 1, 12 do
					local travelled = (lastPos - ray.Origin).Magnitude + 0.05
					if travelled >= total then break end
					local r2 = Ray.new(ray.Origin + unit * travelled, unit * (total - travelled))
					local p2, pos2, n2, m2 = old(self, r2, ...)
					if not p2 then return nil end
					if isCharacterPart(p2) then return p2, pos2, n2, m2 end
					lastPart, lastPos, lastNormal, lastMat = p2, pos2, n2, m2
				end
				return lastPart, lastPos, lastNormal, lastMat
			end
		end
		for _, name in ipairs({ "FindPartOnRay", "FindPartOnRayWithIgnoreList", "FindPartOnRayWithWhitelist" }) do
			pcall(function()
				local old = Workspace[name]
				if type(old) == "function" then hookfunction(old, wrapLegacy(old)) end
			end)
		end
	end

	applyWallbang = function(on)
		on = on and true or false
		if on and not canHook then
			return false, "Tirer à travers les murs nécessite Xeno (hookfunction indisponible en Studio)."
		end
		if on then install() end
		State.wallbang = on
		if on then
			return true, "Tirs à travers les murs activés : garde une arme équipée."
		end
		return true, "Tirs à travers les murs désactivés."
	end
end

local function teleportTo(x, y, z)
	local hrp = getHRP(); if not hrp then return false, "Personnage introuvable." end
	x, y, z = tonumber(x), tonumber(y), tonumber(z)
	if not (x and y and z) then return false, "Coordonnées invalides. Utilise : tp <x> <y> <z> ou tp <joueur>" end
	if math.abs(x) > 1e5 or math.abs(y) > 1e5 or math.abs(z) > 1e5 then return false, "Coordonnées trop éloignées." end
	hrp.CFrame = CFrame.new(x, y, z) * hrp.CFrame.Rotation
	return true, ("Téléporté en %.1f, %.1f, %.1f."):format(x, y, z)
end
local function teleportSpawn()
	local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
	if not spawn then
		for _, d in ipairs(Workspace:GetDescendants()) do if d:IsA("SpawnLocation") then spawn = d; break end end
	end
	if not spawn then return false, "Aucun SpawnLocation trouvé dans le Workspace." end
	return teleportTo(spawn.Position.X, spawn.Position.Y + 4, spawn.Position.Z)
end
local function healPlayer()
	local h = getHum(); if not h then return false, "Personnage introuvable." end
	h.Health = h.MaxHealth
	return true, "Personnage soigné."
end
local function resetCharacter()
	local h = getHum(); if not h then return false, "Personnage introuvable." end
	h.Health = 0
	return true, "Personnage réinitialisé."
end

local function spawnFirework(pos, colors)
	local p = new("Part", { Size = Vector3.new(0.2, 0.2, 0.2), Position = pos, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Parent = Workspace })
	local em = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = colors, LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.35, 1.4), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.25), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(28, 46), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -22, 0), Drag = 1.2, Rate = 0, Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-180, 180), ZOffset = 2, Parent = p,
	})
	em:Emit(110)
	new("PointLight", { Color = colors.Keypoints[1].Value, Brightness = 4, Range = 26, Parent = p })
	Debris:AddItem(p, 2.5)
end
local function spawnFireworks(n)
	n = math.clamp(math.floor(tonumber(n) or 6), 1, 12)
	local hrp = getHRP(); if not hrp then return false, "Personnage introuvable." end
	local base = hrp.Position
	local palettes = {
		ColorSequence.new({ ColorSequenceKeypoint.new(0, C.cyan), ColorSequenceKeypoint.new(0.5, C.ice), ColorSequenceKeypoint.new(1, C.blue) }),
		ColorSequence.new({ ColorSequenceKeypoint.new(0, C.gold), ColorSequenceKeypoint.new(0.5, C.red), ColorSequenceKeypoint.new(1, C.gold) }),
		ColorSequence.new({ ColorSequenceKeypoint.new(0, C.green), ColorSequenceKeypoint.new(0.5, C.ice), ColorSequenceKeypoint.new(1, C.green) }),
	}
	for i = 1, n do
		local off = Vector3.new(math.random(-26, 26), math.random(14, 32), math.random(-26, 26))
		task.delay((i - 1) * 0.18, function() spawnFirework(base + off, palettes[(i - 1) % #palettes + 1]) end)
	end
	return true, ("%d feux d'artifice lancés !"):format(n)
end

local function spawnGift()
	local hrp = getHRP(); if not hrp then return false, "Personnage introuvable." end
	local cf = hrp.CFrame * CFrame.new(0, 1.5, -7)
	local m = new("Model", { Name = "NCP_Gift" })
	local function part(size, color, offset)
		return new("Part", { Size = size, Color = color, Material = Enum.Material.Neon, Anchored = true, CanCollide = false, CanQuery = false, CFrame = cf * offset, Parent = m })
	end
	local box = part(Vector3.new(2.4, 2, 2.4), C.red, CFrame.new())
	local lid = part(Vector3.new(2.7, 0.4, 2.7), C.cyan, CFrame.new(0, 1.1, 0))
	local r1 = part(Vector3.new(0.4, 2.1, 2.5), C.gold, CFrame.new())
	local r2 = part(Vector3.new(2.5, 2.1, 0.4), C.gold, CFrame.new())
	new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 18, Lifetime = NumberRange.new(0.6, 1.2),
		Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(C.cyan, C.gold), LightEmission = 1, Parent = lid,
	})
	new("PointLight", { Color = C.cyan, Brightness = 3, Range = 14, Parent = lid })
	m.PrimaryPart = box; m.Parent = Workspace
	task.spawn(function()
		for _ = 1, 480 do
			if not m.Parent then break end
			local t = tick()
			local base = cf * CFrame.new(0, math.sin(t * 2) * 0.25, 0) * CFrame.Angles(0, t * 1.2, 0)
			box.CFrame = base; r1.CFrame = base; r2.CFrame = base
			lid.CFrame = base * CFrame.new(0, 1.1, 0)
			task.wait(1 / 30)
		end
	end)
	Debris:AddItem(m, 18)
	return true, "Un cadeau de Noël néon est apparu devant toi !"
end

local function applyChristmas()
	applyFullbright(false)
	applyTime(0)
	Lighting.FogColor = Color3.fromRGB(150, 210, 255)
	applyFog(260); Lighting.FogStart = 0
	applySnow(3)
	pcall(applyMusic, true)
	if getHRP() then applyTrail(true); applyAura(true) end
	return true, "Ambiance de Noël activée : nuit, neige, musique et néons !"
end

local function resetAllEffects()
	if stopFollow then stopFollow() end
	applyFly(false); applyNoclip(false); applyInfJump(false); applyGhost(false)
	applyTrail(false); applyAura(false); applyFullbright(false); applyMusic(false)
	Aim.toggle(false); Aim.setFov(70); Aim.setRange(400); Aim.toggleHead(true); Aim.toggleHold(false); applyWallbang(false)
	applySpeed(16); applyJump(50); applyFov(70); applyGravity(Orig.gravity)
	applyTime(Orig.clock); applySnow(2)
	Lighting.FogEnd = Orig.fogEnd; Lighting.FogStart = Orig.fogStart; Lighting.FogColor = Orig.fogColor
	State.fog = math.clamp(Orig.fogEnd, 30, 5000)
	return true, "Tous les réglages ont été réinitialisés."
end

local function onCharacter(ch)
	local hum = ch:WaitForChild("Humanoid", 5)
	if not hum then return end
	hum.WalkSpeed = State.speed; hum.UseJumpPower = true; hum.JumpPower = State.jump
	if State.fly then applyFly(false) end
	if State.ghost then setGhostOn(ch) end
	if State.trail then task.delay(0.15, function() if State.trail then attachTrail() end end) end
	if State.aura then task.delay(0.15, function() if State.aura then attachAura() end end) end
	if refreshUI then refreshUI() end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.defer(function() onCharacter(player.Character) end) end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView = State.fov end
end)

--==============================================================
--  INTERFACE : BASE, FOND, NEIGE, TOASTS
--==============================================================
-- Les blocs "do ... end" gardent chaque section sous la limite de 200 registres des anciens Luau (Xeno).
local root, wrap, uiScale, content, bg
do
local gui = new("ScreenGui", { Name = "NeonChristmasPanel", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50 })
-- Attache l'interface au parent prévu, avec repli automatique sur PlayerGui si besoin.
local function attachGui(parent)
	if not parent then return false end
	local ok = pcall(function() gui.Parent = parent end)
	return ok and gui.Parent == parent
end
if not attachGui(guiParent) then attachGui(playerGui) end
-- Protection facultative (Xeno et autres exécuteurs) : sans effet si indisponible.
pcall(function() if typeof(protect_gui) == "function" then protect_gui(gui) end end)
pcall(function() if typeof(protectgui) == "function" then protectgui(gui) end end)
pcall(function() if typeof(syn) == "table" and typeof(syn.protect_gui) == "function" then syn.protect_gui(gui) end end)
if ENV then rawset(ENV, "NeonChristmasPanelGui", gui) end
root = new("Frame", { Name = "Root", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Parent = gui })
bg = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(4, 10, 26), BackgroundTransparency = CONFIG.BackdropTransparency, BorderSizePixel = 0, ZIndex = 1, Parent = root })
grad(bg, Color3.fromRGB(9, 24, 56), Color3.fromRGB(2, 6, 16), 90)
-- Grands cercles colorés du fond (désactivés par défaut pour laisser voir le jeu).
if CONFIG.BackdropOrbs then
	for _, g in ipairs({
		{ 0.10, 0.05, 480, C.blue, 0.86, 7 }, { 0.88, 0.90, 540, C.cyan, 0.88, 9 },
		{ 0.55, -0.05, 300, C.red, 0.94, 6 }, { 0.02, 0.78, 280, C.green, 0.95, 8 },
	}) do
		local f = new("Frame", { Size = UDim2.new(0, g[3], 0, g[3]), Position = UDim2.fromScale(g[1], g[2]), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = g[4], BackgroundTransparency = g[5], BorderSizePixel = 0, ZIndex = 1, Parent = root })
		corner(f, 999)
		tw(f, g[6], { BackgroundTransparency = g[5] + 0.05 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	end
end

local snowLayer = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3, Parent = root })
for i = 1, CONFIG.SnowMax do
	local el = new("TextLabel", {
		Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1,
		Text = (i % 4 == 0) and "•" or "❄", Font = Enum.Font.GothamBold, TextSize = math.random(10, 20),
		TextColor3 = (i % 3 == 0) and Color3.new(1, 1, 1) or C.ice, TextTransparency = math.random(25, 60) / 100,
		Rotation = math.random(0, 360), Visible = false, ZIndex = 3, Parent = snowLayer,
	})
	flakes[i] = { el = el, spd = math.random(28, 95), drift = math.random(10, 38), ph = math.random(5, 15) / 10, rotSpd = math.random(-50, 50), y = math.random(-40, 700) }
end
local snowT = 0
RunService.Heartbeat:Connect(function(dt)
	snowT += dt
	local vp = snowLayer.AbsoluteSize
	for i, f in ipairs(flakes) do
		if f.on then
			f.y += f.spd * dt
			if f.y > vp.Y + 24 then f.y = -24; f.x = math.random(0, math.max(1, vp.X)) end
			if f.x == nil then f.x = math.random(0, math.max(1, vp.X)) end
			local x = f.x + math.sin(snowT * f.ph + i) * f.drift
			f.el.Position = UDim2.fromOffset(x, f.y)
			f.el.Rotation += f.rotSpd * dt
		end
	end
end)

-- Fenêtre principale (lueur néon + fond + contenu)
wrap = new("Frame", { Name = "WindowWrap", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(900, 580), BackgroundTransparency = 1, ZIndex = 5, Parent = root })
uiScale = new("UIScale", { Scale = 1, Parent = wrap })
for _, g in ipairs({ { 26, C.cyan, 0.88, 30 }, { 12, C.blue, 0.78, 24 } }) do
	local f = new("Frame", { Size = UDim2.new(1, g[1], 1, g[1]), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = g[2], BackgroundTransparency = g[3], BorderSizePixel = 0, ZIndex = 1, Parent = wrap })
	corner(f, g[4])
end
local mainBg = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = C.navy, BorderSizePixel = 0, ZIndex = 2, Parent = wrap })
corner(mainBg, 20); stroke(mainBg, C.cyan, 1.6, 0.2); grad(mainBg, Color3.fromRGB(11, 28, 60), Color3.fromRGB(4, 10, 24), 90)
content = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = 3, Parent = wrap })
-- Guirlande de lumières néon sur le bord supérieur
local lightCols = { C.cyan, C.gold, C.red, C.green, C.ice }
for i = 1, 19 do
	local col = lightCols[(i - 1) % #lightCols + 1]
	local outer = new("Frame", { Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(i / 20, 0, 0, 0), BackgroundColor3 = col, BackgroundTransparency = 0.78, BorderSizePixel = 0, ZIndex = 6, Parent = wrap })
	corner(outer, 99)
	local inner = new("Frame", { Size = UDim2.fromOffset(7, 7), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 7, Parent = outer })
	corner(inner, 99)
	local ti = TweenInfo.new(1.1 + (i % 5) * 0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, (i % 5) * 0.14)
	TweenService:Create(inner, ti, { BackgroundTransparency = 0.55 }):Play()
	TweenService:Create(outer, ti, { BackgroundTransparency = 0.92 }):Play()
end
local flash = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = C.cyan, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20, Parent = content })
flashScreen = function()
	flash.BackgroundTransparency = 0.78
	tw(flash, 0.45, { BackgroundTransparency = 1 })
end

-- Toasts
local toastHolder = new("Frame", { Size = UDim2.new(0, 320, 0, 0), Position = UDim2.new(1, -20, 0, 20), BackgroundTransparency = 1, ZIndex = 22, Parent = root })
local toastList = {}
local function reflowToasts()
	for i, t in ipairs(toastList) do tw(t.frame, 0.18, { Position = UDim2.fromOffset(0, (i - 1) * 60) }) end
end
toast = function(message, kind)
	kind = kind or "info"
	local cols = { info = C.cyan, success = C.green, error = C.red, gift = C.gold }
	local icons = { info = "✦", success = "✓", error = "✕", gift = "★" }
	local col = cols[kind] or C.cyan
	local idx = #toastList + 1
	local f = new("Frame", { Size = UDim2.new(1, 0, 0, 52), Position = UDim2.fromOffset(340, (idx - 1) * 60), BackgroundColor3 = C.card, BackgroundTransparency = 0.03, BorderSizePixel = 0, ZIndex = 22, Parent = toastHolder })
	corner(f, 12); stroke(f, col, 1.4, 0.2)
	local bar = new("Frame", { Size = UDim2.new(0, 4, 1, -16), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = col, BorderSizePixel = 0, Parent = f }); corner(bar, 2)
	lbl(f, icons[kind] or "✦", 18, col, Enum.Font.GothamBold, { Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0, 20, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), TextXAlignment = Enum.TextXAlignment.Center })
	lbl(f, message, 13, C.text, Enum.Font.GothamMedium, { Size = UDim2.new(1, -84, 1, 0), Position = UDim2.new(0, 50, 0, 0), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center })
	local entry = { frame = f }
	table.insert(toastList, entry)
	reflowToasts()
	tw(f, 0.28, { Position = UDim2.fromOffset(0, (idx - 1) * 60), BackgroundTransparency = 0.04 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	-- le tween de position ci-dessus écrase légèrement le reflow : on refait un reflow propre
	task.delay(0.05, function() for i, t in ipairs(toastList) do tw(t.frame, 0.2, { Position = UDim2.fromOffset(0, (i - 1) * 60) }) end end)
	task.delay(3.4, function()
		local i = table.find(toastList, entry); if not i then return end
		table.remove(toastList, i)
		tw(f, 0.22, { Position = UDim2.fromOffset(340, (i - 1) * 60), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.25, function() f:Destroy() end)
		reflowToasts()
	end)
end
end

--==============================================================
--  WIDGETS
--==============================================================
local function makeInput(parent, placeholder, opts)
	opts = opts or {}
	local boxWrap = new("Frame", { Size = opts.Size or UDim2.new(1, 0, 0, 42), BackgroundColor3 = Color3.fromRGB(7, 20, 46), BorderSizePixel = 0, Parent = parent })
	corner(boxWrap, 10)
	local st = stroke(boxWrap, C.cyan, 1.2, 0.55)
	local box = new("TextBox", {
		Size = UDim2.new(1, -24, 1, 0), Position = UDim2.new(0, 12, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1, Text = "", PlaceholderText = placeholder, PlaceholderColor3 = C.dim,
		TextColor3 = C.text, Font = opts.Font or Enum.Font.GothamMedium, TextSize = opts.TextSize or 15,
		TextXAlignment = opts.Align or Enum.TextXAlignment.Left, ClearTextOnFocus = false, TextEditable = true, BorderSizePixel = 0, Parent = boxWrap,
	})
	box.Focused:Connect(function() tw(st, 0.15, { Transparency = 0.05, Thickness = 1.8, Color = C.cyan }) end)
	box.FocusLost:Connect(function() tw(st, 0.2, { Transparency = 0.55, Thickness = 1.2, Color = C.cyan }) end)
	return boxWrap, box, st
end

local function makeButton(parent, text, opts)
	opts = opts or {}
	local primary = opts.Primary
	local base = primary and Color3.fromRGB(112, 228, 255) or (opts.Color or C.card2)
	local btn = new("TextButton", {
		Size = opts.Size or UDim2.new(0, 160, 0, 42), Position = opts.Position, AnchorPoint = opts.AnchorPoint,
		BackgroundColor3 = base, AutoButtonColor = false, Text = text,
		TextColor3 = primary and C.dark or (opts.TextColor or C.text), Font = opts.Font or Enum.Font.GothamBold,
		TextSize = opts.TextSize or 14, BorderSizePixel = 0, ZIndex = opts.ZIndex or 2, Parent = parent,
	})
	corner(btn, opts.Radius or 10)
	local st = stroke(btn, opts.Stroke or (primary and C.ice or C.cyan), opts.Thickness or 1.3, primary and 0.1 or 0.42)
	local hover = primary and Color3.fromRGB(160, 242, 255) or Color3.fromRGB(math.min(base.R * 255 + 16, 255), math.min(base.G * 255 + 24, 255), math.min(base.B * 255 + 34, 255))
	btn.MouseEnter:Connect(function() tw(btn, 0.14, { BackgroundColor3 = hover }); tw(st, 0.14, { Transparency = 0.05, Thickness = 1.9 }) end)
	btn.MouseLeave:Connect(function() tw(btn, 0.18, { BackgroundColor3 = base }); tw(st, 0.18, { Transparency = primary and 0.1 or 0.42, Thickness = opts.Thickness or 1.3 }) end)
	return btn, st
end

local function makeToggle(parent, order, title, desc, initial, onChange)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, desc and 42 or 30), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	lbl(row, title, 14, C.text, Enum.Font.GothamMedium, { Size = UDim2.new(1, -64, 0, 20) })
	if desc then lbl(row, desc, 11, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, -64, 0, 16), Position = UDim2.new(0, 0, 0, 20) }) end
	local pill = new("TextButton", { Size = UDim2.fromOffset(48, 26), Position = UDim2.new(1, 0, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(16, 40, 78), AutoButtonColor = false, Text = "", BorderSizePixel = 0, Parent = row })
	corner(pill, 13)
	local pst = stroke(pill, C.cyan, 1.2, 0.55)
	local knob = new("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(4, 4), BackgroundColor3 = C.ice, BorderSizePixel = 0, Active = false, Parent = pill })
	corner(knob, 10)
	local obj = { value = initial and true or false }
	local function visual(on, instant)
		if instant then
			knob.Position = on and UDim2.fromOffset(26, 4) or UDim2.fromOffset(4, 4)
			knob.BackgroundColor3 = on and C.navy or C.ice
			pill.BackgroundColor3 = on and C.cyan or Color3.fromRGB(16, 40, 78)
			pst.Transparency = on and 0.05 or 0.55
		else
			tw(knob, 0.16, { Position = on and UDim2.fromOffset(26, 4) or UDim2.fromOffset(4, 4), BackgroundColor3 = on and C.navy or C.ice }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			tw(pill, 0.16, { BackgroundColor3 = on and C.cyan or Color3.fromRGB(16, 40, 78) })
			tw(pst, 0.16, { Transparency = on and 0.05 or 0.55 })
		end
	end
	pill.MouseButton1Click:Connect(function()
		local nv = not obj.value
		local ok = onChange(nv)
		if ok == false then return end
		obj.value = nv; visual(nv)
	end)
	obj.set = function(v, instant) obj.value = v and true or false; visual(obj.value, true) end
	visual(obj.value, true)
	return obj
end

local function makeSlider(parent, order, title, min, max, step, value, fmt, onChange)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	lbl(row, title, 14, C.text, Enum.Font.GothamMedium, { Size = UDim2.new(1, -100, 0, 20) })
	local valLbl = lbl(row, fmt(value), 13, C.cyan, Enum.Font.GothamBold, { Size = UDim2.new(0, 100, 0, 20), Position = UDim2.new(1, -100, 0, 0), TextXAlignment = Enum.TextXAlignment.Right })
	local hit = new("TextButton", { Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 0, 0, 24), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = row })
	local track = new("Frame", { Size = UDim2.new(1, 0, 0, 6), Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Color3.fromRGB(12, 30, 64), BorderSizePixel = 0, Parent = hit })
	corner(track, 3)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.cyan, BorderSizePixel = 0, Parent = track }); corner(fill, 3)
	local knob = new("Frame", { Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = C.ice, BorderSizePixel = 0, Parent = track }); corner(knob, 8); stroke(knob, C.cyan, 2, 0.1)
	local function setVisual(v)
		local a = math.clamp((v - min) / (max - min), 0, 1)
		fill.Size = UDim2.new(a, 0, 1, 0)
		knob.Position = UDim2.new(a, 0, 0.5, 0)
		valLbl.Text = fmt(v)
	end
	local dragging = false
	local function fromInput(pos)
		local a = math.clamp((pos.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local v = math.clamp(math.floor((min + (max - min) * a) / step + 0.5) * step, min, max)
		setVisual(v); onChange(v)
	end
	hit.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then dragging = true; fromInput(inp.Position) end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then fromInput(inp.Position) end
	end)
	UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
	setVisual(value)
	return { set = function(v) setVisual(math.clamp(v, min, max)) end }
end

local function makeCard(parent, order, title, desc)
	local card = new("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.card, BackgroundTransparency = 0.06, BorderSizePixel = 0, LayoutOrder = order, Parent = parent })
	corner(card, 14); stroke(card, C.cyan, 1, 0.82); pad(card, 14, 12, 14, 12)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10), Parent = card })
	if title then
		local head = new("Frame", { Size = UDim2.new(1, 0, 0, desc and 40 or 22), BackgroundTransparency = 1, LayoutOrder = 0, Parent = card })
		local bar = new("Frame", { Size = UDim2.new(0, 4, 0, 16), Position = UDim2.new(0, 0, 0, 3), BackgroundColor3 = C.cyan, BorderSizePixel = 0, Parent = head }); corner(bar, 2)
		lbl(head, title, 16, C.text, Enum.Font.FredokaOne, { Size = UDim2.new(1, -14, 0, 22), Position = UDim2.new(0, 12, 0, 0) })
		if desc then lbl(head, desc, 11, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, -14, 0, 16), Position = UDim2.new(0, 12, 0, 23) }) end
	end
	return card
end

local function buttonRow(parent, order, specs, height)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, height or 42), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	local n, gap = #specs, 8
	for i, s in ipairs(specs) do
		local opts = table.clone(s.opts or {})
		opts.Size = UDim2.new(1 / n, -gap * (n - 1) / n, 0, height or 42)
		opts.Position = UDim2.new((i - 1) / n, gap * (i - 1) / n, 0, 0)
		local btn = makeButton(row, s.text, opts)
		if s.fn then
			btn.MouseButton1Click:Connect(function()
				local ok, msg = s.fn()
				if msg then toast(msg, ok and "success" or "error") end
			end)
		end
	end
	return row
end

--==============================================================
--  ÉCRAN 1 : CONNEXION / CRÉATION DE COMPTE
--==============================================================
-- Écran 1 : seules les variables réutilisées plus loin sont déclarées hors du bloc.
local loginScreen, loginUserBox, loginPass, loginPass2, loginError, setLoginTab
do
loginScreen = new("Frame", { Name = "Login", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = 1, Parent = content })
-- Panneau artistique gauche (sapin néon)
local art = new("Frame", { Position = UDim2.new(0, 36, 0, 40), Size = UDim2.fromOffset(352, 500), BackgroundColor3 = C.card, BackgroundTransparency = 0.2, BorderSizePixel = 0, Parent = loginScreen })
corner(art, 20); stroke(art, C.cyan, 1.3, 0.45)
lbl(art, "❄", 170, C.cyan, Enum.Font.GothamBold, { Size = UDim2.fromOffset(180, 180), Position = UDim2.new(1, 12, 0, -18), AnchorPoint = Vector2.new(1, 0), TextTransparency = 0.93, TextXAlignment = Enum.TextXAlignment.Right })
lbl(art, "✦  ÉDITION LIMITÉE NOËL 2026  ✦", 11, C.gold, Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center })
lbl(art, "★", 38, C.gold, Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0, 54), TextXAlignment = Enum.TextXAlignment.Center })
for i, t in ipairs({ { 100, 108, C.green }, { 132, 146, Color3.fromRGB(96, 255, 196) }, { 164, 198, C.green } }) do
	local tri = lbl(art, "▲", t[1], t[3], Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, t[1] + 10), Position = UDim2.new(0, 0, 0, t[2]), TextXAlignment = Enum.TextXAlignment.Center })
	new("UIStroke", { Color = C.cyan, Thickness = 2, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = tri })
end
local trunk = new("Frame", { Size = UDim2.fromOffset(26, 30), Position = UDim2.new(0.5, 0, 0, 342), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = C.gold, BorderSizePixel = 0, Parent = art }); corner(trunk, 6)
for _, o in ipairs({
	{ 126, 156, C.red }, { 230, 156, C.gold }, { 150, 196, C.ice }, { 206, 202, C.red }, { 122, 244, C.gold },
	{ 236, 246, C.cyan }, { 176, 256, C.ice }, { 148, 290, C.red }, { 212, 292, C.gold }, { 178, 312, C.cyan },
}) do
	local d = new("Frame", { Size = UDim2.fromOffset(10, 10), Position = UDim2.fromOffset(o[1], o[2]), BackgroundColor3 = o[3], BorderSizePixel = 0, Parent = art }); corner(d, 99)
	local gl = new("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = o[3], BackgroundTransparency = 0.82, BorderSizePixel = 0, Parent = d }); corner(gl, 99)
end
local artTitle = lbl(art, "NEON CHRISTMAS", 31, C.ice, Enum.Font.FredokaOne, { Size = UDim2.new(1, 0, 0, 38), Position = UDim2.new(0, 0, 0, 392), TextXAlignment = Enum.TextXAlignment.Center })
grad(artTitle, C.cyan, C.ice, 0)
lbl(art, "PANNEAU DE CONTRÔLE • ÉDITION NOËL", 11, C.dim, Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 432), TextXAlignment = Enum.TextXAlignment.Center })
lbl(art, "44 commandes  •  TP, suivi, fling & wallbang  •  100% festif", 11, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 454), TextXAlignment = Enum.TextXAlignment.Center })

-- Carte formulaire droite
local form = new("Frame", { Position = UDim2.new(0, 418, 0, 46), Size = UDim2.fromOffset(446, 488), BackgroundColor3 = C.card, BackgroundTransparency = 0.04, BorderSizePixel = 0, Parent = loginScreen })
corner(form, 20); stroke(form, C.cyan, 1.3, 0.35)
lbl(form, "Espace membre", 26, C.text, Enum.Font.FredokaOne, { Size = UDim2.new(1, -64, 0, 30), Position = UDim2.new(0, 32, 0, 24) })
lbl(form, "Connecte-toi ou crée ton compte pour accéder au panneau.", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, -64, 0, 18), Position = UDim2.new(0, 32, 0, 58) })

local loginMode = "login"
local loginTabs = {}
for i, def in ipairs({ { "login", "Connexion" }, { "register", "Créer un compte" } }) do
	local btn = new("TextButton", { Size = UDim2.new(0.5, -36, 0, 38), Position = UDim2.new(0, i == 1 and 32 or 228, 0, 90), BackgroundColor3 = C.card2, AutoButtonColor = false, Text = def[2], TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 13, BorderSizePixel = 0, Parent = form })
	corner(btn, 10)
	local st = stroke(btn, C.cyan, 1.3, 0.65)
	loginTabs[def[1]] = { btn = btn, st = st }
end
local uWrap
uWrap, loginUserBox = makeInput(form, "Nom d'utilisateur", { Size = UDim2.new(1, -64, 0, 42) })
uWrap.Position = UDim2.new(0, 32, 0, 142)
local pWrap, loginPassBox = makeInput(form, "Mot de passe", { Size = UDim2.new(1, -64, 0, 42) })
pWrap.Position = UDim2.new(0, 32, 0, 194)
-- Masquage des mots de passe (pastilles)
local function maskPassword(box)
	local real, updating = "", false
	box.Text = ""
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if updating then return end
		local shown = box.Text
		local stripped, bullets = string.gsub(shown, "•", "")
		if #stripped > 0 then
			if bullets == 0 and #real > 0 then real = stripped else real = real .. stripped end
		else
			real = string.sub(real, 1, math.min(#real, bullets))
		end
		real = string.sub(real, 1, 48)
		updating = true; box.Text = string.rep("•", #real); updating = false
	end)
	return { box = box, get = function() return real end, clear = function() updating = true; real = ""; box.Text = ""; updating = false end }
end
loginPass = maskPassword(loginPassBox)
local confirmWrap, confirmBox = makeInput(form, "Confirmer le mot de passe", { Size = UDim2.new(1, -64, 0, 42) })
confirmWrap.Position = UDim2.new(0, 32, 0, 246)
loginPass2 = maskPassword(confirmBox)
local loginPrimary = makeButton(form, "Se connecter", { Primary = true, Size = UDim2.new(1, -64, 0, 44), Position = UDim2.new(0, 32, 0, 306), TextSize = 15 })
loginError = lbl(form, "", 12, C.red, Enum.Font.GothamMedium, { Size = UDim2.new(1, -64, 0, 32), Position = UDim2.new(0, 32, 0, 340), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })
local hintBox = new("Frame", { Position = UDim2.new(0, 32, 0, 404), Size = UDim2.new(1, -64, 0, 62), BackgroundColor3 = Color3.fromRGB(7, 20, 46), BackgroundTransparency = 0.2, BorderSizePixel = 0, Parent = form })
corner(hintBox, 10); stroke(hintBox, C.gold, 1, 0.65)
lbl(hintBox, "✦  Compte démo : admin / Noel2026", 12, C.gold, Enum.Font.GothamBold, { Size = UDim2.new(1, -20, 0, 18), Position = UDim2.new(0, 12, 0, 8) })
lbl(hintBox, "Clé de démo (étape suivante) : NOEL-2026-NEON", 11, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, -20, 0, 16), Position = UDim2.new(0, 12, 0, 30) })

setLoginTab = function(mode)
	loginMode = mode
	local reg = mode == "register"
	confirmWrap.Visible = reg
	loginPrimary.Text = reg and "Créer mon compte" or "Se connecter"
	loginPrimary.Position = UDim2.new(0, 32, 0, reg and 300 or 260)
	loginError.Position = UDim2.new(0, 32, 0, reg and 352 or 314)
	loginError.Text = ""
	for k, t in pairs(loginTabs) do
		local on = k == mode
		t.btn.BackgroundColor3 = on and C.cyan or C.card2
		t.btn.TextColor3 = on and C.dark or C.dim
		t.st.Transparency = on and 0.05 or 0.65
	end
end
for k, t in pairs(loginTabs) do t.btn.MouseButton1Click:Connect(function() setLoginTab(k) end) end

local function submitLoginForm()
	loginError.Text = ""
	if loginMode == "login" then
		tryLogin(loginUserBox.Text, loginPass.get())
	else
		tryRegister(loginUserBox.Text, loginPass.get(), loginPass2.get())
	end
end
loginPrimary.MouseButton1Click:Connect(submitLoginForm)
for _, b in ipairs({ loginUserBox, loginPassBox, confirmBox }) do
	b.FocusLost:Connect(function(enter) if enter then submitLoginForm() end end)
	b:GetPropertyChangedSignal("Text"):Connect(function() if loginError.Text ~= "" then loginError.Text = "" end end)
end
setLoginTab("login")
end

--==============================================================
--  ÉCRAN 2 : SYSTÈME DE CLÉ
--==============================================================
-- Écran 2 : variables réutilisées plus loin (déclarées hors du bloc).
local keyScreen, keyInputBox, normalizeKey, keyError, shakeKeyCard
do
keyScreen = new("Frame", { Name = "Key", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = 1, Visible = false, Parent = content })
local keyCard = new("Frame", { Position = UDim2.new(0.5, 0, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(470, 420), BackgroundColor3 = C.card, BackgroundTransparency = 0.04, BorderSizePixel = 0, Parent = keyScreen })
corner(keyCard, 20); stroke(keyCard, C.cyan, 1.4, 0.3)
local keyIcon = new("Frame", { Size = UDim2.fromOffset(76, 76), Position = UDim2.new(0.5, 0, 0, 24), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(8, 24, 52), BorderSizePixel = 0, Parent = keyCard })
corner(keyIcon, 99); stroke(keyIcon, C.cyan, 1.4, 0.25)
new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "❄", Font = Enum.Font.GothamBold, TextSize = 38, TextColor3 = C.cyan, Parent = keyIcon })
tw(keyIcon, 14, { Rotation = 360 }, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, false)
lbl(keyCard, "Vérification de la clé", 26, C.text, Enum.Font.FredokaOne, { Size = UDim2.new(1, -40, 0, 32), Position = UDim2.new(0, 20, 0, 112), TextXAlignment = Enum.TextXAlignment.Center })
lbl(keyCard, "Entre ta clé d'accès pour débloquer le panneau.", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, -40, 0, 18), Position = UDim2.new(0, 20, 0, 148), TextXAlignment = Enum.TextXAlignment.Center })
local kWrap
kWrap, keyInputBox = makeInput(keyCard, "XXXX-XXXX-XXXX", { Size = UDim2.new(1, -88, 0, 46), Font = Enum.Font.Code, TextSize = 18, Align = Enum.TextXAlignment.Center })
kWrap.Position = UDim2.new(0, 44, 0, 186)
local function formatKey(raw)
	local clean = string.upper((string.gsub(raw, "[^%w]", "")))
	clean = string.sub(clean, 1, 12)
	local parts = {}
	for i = 1, #clean, 4 do table.insert(parts, string.sub(clean, i, i + 3)) end
	return table.concat(parts, "-")
end
normalizeKey = function(raw) return string.upper((string.gsub(raw or "", "[^%w]", ""))) end
keyError = lbl(keyCard, "", 12, C.red, Enum.Font.GothamMedium, { Size = UDim2.new(1, -60, 0, 20), Position = UDim2.new(0, 30, 0, 336), TextXAlignment = Enum.TextXAlignment.Center })
local keyUpdating = false
keyInputBox:GetPropertyChangedSignal("Text"):Connect(function()
	if keyUpdating then return end
	keyUpdating = true
	keyInputBox.Text = formatKey(keyInputBox.Text)
	keyUpdating = false
	if keyError.Text ~= "" then keyError.Text = "" end
end)
local keyPrimary = makeButton(keyCard, "Activer la clé", { Primary = true, Size = UDim2.new(1, -88, 0, 46), Position = UDim2.new(0, 44, 0, 248), TextSize = 15 })
local keyLogoutBtn = makeButton(keyCard, "← Se déconnecter", { Size = UDim2.fromOffset(170, 26), Position = UDim2.new(0.5, 0, 0, 304), AnchorPoint = Vector2.new(0.5, 0), TextSize = 12, Radius = 8, Transparency = 1 })
keyLogoutBtn.BackgroundTransparency = 1
lbl(keyCard, "Clé de démo : NOEL-2026-NEON  •  VIP (1 place) : XMAS-VIP1-2026", 11, C.gold, Enum.Font.Gotham, { Size = UDim2.new(1, -40, 0, 16), Position = UDim2.new(0, 20, 0, 368), TextXAlignment = Enum.TextXAlignment.Center })
shakeKeyCard = function()
	task.spawn(function()
		for _, dx in ipairs({ 9, -8, 6, -5, 3, 0 }) do
			keyCard.Position = UDim2.new(0.5, dx, 0.5, 0)
			task.wait(0.045)
		end
	end)
end
local function submitKey()
	keyError.Text = ""
	tryActivateKey(keyInputBox.Text)
end
keyPrimary.MouseButton1Click:Connect(submitKey)
keyInputBox.FocusLost:Connect(function(enter) if enter then submitKey() end end)
keyLogoutBtn.MouseButton1Click:Connect(function() doLogout() end)
end

--==============================================================
--  ÉCRAN 3 : PANNEAU PRINCIPAL
--==============================================================
UI.toggles = {}; UI.sliders = {}; UI.nav = {}; UI.pages = {}; UI.snowBtns = {}
-- Écran 3 : variables réutilisées plus loin (déclarées hors du bloc).
local panelScreen, header, avatarLbl, chipName, chipTier, showPage, welcomeLbl, floatWrap, updateStatus
do
panelScreen = new("Frame", { Name = "Panel", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = 1, Visible = false, Parent = content })

-- Barre supérieure (déplaçable)
header = new("Frame", { Position = UDim2.new(0, 18, 0, 12), Size = UDim2.new(1, -36, 0, 62), BackgroundColor3 = C.card, BackgroundTransparency = 0.12, BorderSizePixel = 0, Active = true, Parent = panelScreen })
corner(header, 16); stroke(header, C.cyan, 1.2, 0.45)
local logo = new("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(0, 14, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Color3.fromRGB(8, 24, 52), BorderSizePixel = 0, Active = false, Parent = header })
corner(logo, 99); stroke(logo, C.cyan, 1.3, 0.25)
lbl(logo, "❄", 22, C.cyan, Enum.Font.GothamBold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
local headTitle = lbl(header, "NEON CHRISTMAS", 21, C.ice, Enum.Font.FredokaOne, { Size = UDim2.fromOffset(300, 24), Position = UDim2.new(0, 66, 0, 8) })
grad(headTitle, C.cyan, C.ice, 0)
lbl(header, "PANNEAU DE CONTRÔLE  •  ÉDITION NOËL 2026", 10, C.dim, Enum.Font.GothamBold, { Size = UDim2.fromOffset(320, 14), Position = UDim2.new(0, 66, 0, 34) })
local chip = new("Frame", { Size = UDim2.fromOffset(198, 40), Position = UDim2.new(1, -58, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = C.card2, BackgroundTransparency = 0.08, BorderSizePixel = 0, Active = false, Parent = header })
corner(chip, 12); stroke(chip, C.cyan, 1, 0.72)
local avatar = new("Frame", { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = C.cyan, BorderSizePixel = 0, Parent = chip })
corner(avatar, 99)
avatarLbl = lbl(avatar, "A", 14, C.dark, Enum.Font.GothamBold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
chipName = lbl(chip, "admin", 13, C.text, Enum.Font.GothamBold, { Size = UDim2.new(1, -44, 0, 16), Position = UDim2.new(0, 40, 0, 4), TextTruncate = Enum.TextTruncate.AtEnd })
chipTier = lbl(chip, "Clé : —", 10, C.gold, Enum.Font.GothamMedium, { Size = UDim2.new(1, -44, 0, 14), Position = UDim2.new(0, 40, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd })
local minBtn = makeButton(header, "–", { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), TextSize = 20, Radius = 10 })
minBtn.MouseButton1Click:Connect(function() minimizePanel() end)

-- Barre latérale (navigation)
local sidebar = new("Frame", { Position = UDim2.new(0, 18, 0, 86), Size = UDim2.fromOffset(178, 446), BackgroundColor3 = C.card, BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = panelScreen })
corner(sidebar, 16); stroke(sidebar, C.cyan, 1, 0.72)
local currentPageId = "home"
local function styleNav()
	for pid, n in pairs(UI.nav) do
		local on = pid == currentPageId
		n.btn.BackgroundColor3 = on and Color3.fromRGB(15, 48, 98) or Color3.fromRGB(8, 23, 50)
		n.btn.BackgroundTransparency = on and 0 or 0.38
		n.btn.TextColor3 = on and C.ice or C.dim
		n.st.Transparency = on and 0.12 or 0.8
		n.bar.Visible = on
	end
end
showPage = function(id)
	if not UI.pages[id] then return end
	currentPageId = id
	for pid, page in pairs(UI.pages) do page.Visible = (pid == id) end
	styleNav()
	local p = UI.pages[id]
	if p:IsA("ScrollingFrame") then p.CanvasPosition = Vector2.Zero end
	if id == "players" and refreshPlayersPage then refreshPlayersPage() end
end
for i, d in ipairs({ { "home", "✦  Accueil" }, { "player", "◆  Joueur" }, { "players", "☃  Joueurs" }, { "world", "◉  Monde" }, { "christmas", "❄  Noël" }, { "console", "›_  Console" }, { "settings", "⚙  Paramètres" } }) do
	local btn = new("TextButton", { Size = UDim2.fromOffset(154, 42), Position = UDim2.fromOffset(12, 14 + (i - 1) * 48), BackgroundColor3 = Color3.fromRGB(8, 23, 50), BackgroundTransparency = 0.38, AutoButtonColor = false, Text = "  " .. d[2], TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, Parent = sidebar })
	corner(btn, 10)
	local st = stroke(btn, C.cyan, 1.3, 0.8)
	local bar = new("Frame", { Size = UDim2.fromOffset(3, 22), Position = UDim2.fromOffset(0, 10), BackgroundColor3 = C.cyan, BorderSizePixel = 0, Visible = false, Parent = btn })
	corner(bar, 2)
	UI.nav[d[1]] = { btn = btn, st = st, bar = bar }
	btn.MouseButton1Click:Connect(function() showPage(d[1]) end)
	btn.MouseEnter:Connect(function()
		if currentPageId ~= d[1] then tw(btn, 0.14, { BackgroundColor3 = Color3.fromRGB(11, 36, 74), BackgroundTransparency = 0.18 }); tw(st, 0.14, { Transparency = 0.45 }) end
	end)
	btn.MouseLeave:Connect(function()
		if currentPageId ~= d[1] then tw(btn, 0.16, { BackgroundColor3 = Color3.fromRGB(8, 23, 50), BackgroundTransparency = 0.38 }); tw(st, 0.16, { Transparency = 0.8 }) end
	end)
end
new("Frame", { Size = UDim2.new(1, -24, 0, 1), Position = UDim2.new(0, 12, 0, 388), BackgroundColor3 = C.cyan, BackgroundTransparency = 0.82, BorderSizePixel = 0, Parent = sidebar })
lbl(sidebar, "❄  Joyeux Noël !  ❄", 12, C.gold, Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 400), TextXAlignment = Enum.TextXAlignment.Center })
lbl(sidebar, "Session locale • v" .. CONFIG.Version, 10, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 0, 418), TextXAlignment = Enum.TextXAlignment.Center })

local pages = new("Frame", { Position = UDim2.new(0, 206, 0, 86), Size = UDim2.new(1, -224, 0, 446), BackgroundTransparency = 1, Parent = panelScreen })

local function tgl(fn, withToast)
	return function(v)
		local ok, msg = fn(v)
		if not ok then toast(msg, "error") elseif withToast then toast(msg, "info") end
		refreshUI()
		return ok, msg
	end
end

-- Outils pages
local function makePage(parent)
	local page = new("ScrollingFrame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.cyan, ScrollBarImageTransparency = 0.35, CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false, Parent = parent })
	pad(page, 18, 12, 18, 20)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12), Parent = page })
	return page
end
local function pageHeader(page, title, sub, order)
	local head = new("Frame", { Size = UDim2.new(1, -6, 0, 46), BackgroundTransparency = 1, LayoutOrder = order, Parent = page })
	lbl(head, title, 26, C.text, Enum.Font.FredokaOne, { Size = UDim2.new(1, 0, 0, 30) })
	lbl(head, sub, 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 30) })
	return head
end
local function yBtn(fn, msgOk)
	return function() local ok, msg = fn(); return ok, msg or msgOk end
end

--========================= PAGE ACCUEIL =========================
local home = makePage(pages); UI.pages.home = home
pageHeader(home, "Accueil", "Vue d'ensemble et actions rapides", 1)
local cWelcome = makeCard(home, 2, "Bienvenue à bord")
welcomeLbl = lbl(cWelcome, "Ho ho ho !", 24, C.ice, Enum.Font.FredokaOne, { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1 })
grad(welcomeLbl, C.cyan, C.ice, 0)
lbl(cWelcome, "Ton panneau néon est prêt. Navigue avec les onglets à gauche ou tape des commandes dans la Console.", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 2 })
local statsRow = new("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, LayoutOrder = 3, Parent = cWelcome })
local function miniStat(i, title)
	local box = new("Frame", { Size = UDim2.new(1 / 3, -6, 1, 0), Position = UDim2.new((i - 1) / 3, 0, 0, 0), BackgroundColor3 = C.card2, BackgroundTransparency = 0.1, BorderSizePixel = 0, Parent = statsRow })
	corner(box, 10); stroke(box, C.cyan, 1, 0.82)
	lbl(box, title, 10, C.dim, Enum.Font.GothamBold, { Size = UDim2.new(1, -16, 0, 14), Position = UDim2.new(0, 10, 0, 8) })
	return lbl(box, "—", 14, C.cyan, Enum.Font.GothamBold, { Size = UDim2.new(1, -16, 0, 20), Position = UDim2.new(0, 10, 0, 27), TextTruncate = Enum.TextTruncate.AtEnd })
end
statAccount = miniStat(1, "COMPTE"); statKey = miniStat(2, "CLÉ"); statNoel = miniStat(3, "NOËL")
local cQuick = makeCard(home, 3, "Actions rapides", "Raccourcis festifs en un clic")
buttonRow(cQuick, 1, {
	{ text = "Ambiance de Noël", opts = { Primary = true, TextSize = 13 }, fn = yBtn(function() local ok, msg = applyChristmas(); refreshUI(); return ok, msg end) },
	{ text = "Feux d'artifice", opts = { TextSize = 13 }, fn = yBtn(function() return spawnFireworks(6) end) },
	{ text = "Cadeau surprise", opts = { TextSize = 13, Stroke = C.gold, TextColor = C.gold }, fn = spawnGift },
})
local cTip = makeCard(home, 4, "Astuce", "Commandes & navigation")
lbl(cTip, "• Onglet Joueurs : TP, Suivre et Fling en un clic sur chaque joueur.\n• Silent Aim : onglet Joueur ou commande silentaim on, la visée suit la cible dans le cône.\n• Console : tape help pour afficher toutes les commandes disponibles.\n• Clic sur la barre du haut pour déplacer la fenêtre, bouton – pour la réduire.\n• Les comptes créés et les clés sont conservés jusqu'au rechargement du jeu.\n• Personnalise comptes démo, clés et musique dans CONFIG (en tête de script).", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 1 })

--========================= PAGE JOUEUR =========================
local playerPage = makePage(pages); UI.pages.player = playerPage
pageHeader(playerPage, "Joueur", "Déplacements, caméra, Silent Aim et apparence", 1)
local cMove = makeCard(playerPage, 2, "Déplacements & vol", "Vitesse, saut et modes spéciaux")
UI.sliders.speed = makeSlider(cMove, 1, "Vitesse de marche", 0, 300, 1, State.speed, function(v) return ("%d"):format(v) end, function(v) applySpeed(v); refreshUI() end)
local presetsRow = new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = 2, Parent = cMove })
for i, pv in ipairs({ 16, 32, 64, 100, 200, 300 }) do
	local b = makeButton(presetsRow, tostring(pv), { Size = UDim2.new(1 / 6, -6, 1, 0), Position = UDim2.new((i - 1) / 6, 0, 0, 0), TextSize = 12, Radius = 8 })
	b.MouseButton1Click:Connect(function() applySpeed(pv); refreshUI() end)
end
UI.sliders.jump = makeSlider(cMove, 3, "Puissance de saut", 0, 600, 1, State.jump, function(v) return ("%d"):format(v) end, function(v) applyJump(v); refreshUI() end)
UI.toggles.fly = makeToggle(cMove, 4, "Vol", "WASD + Espace / Ctrl gauche pour monter et descendre", State.fly, tgl(applyFly, true))
UI.toggles.noclip = makeToggle(cMove, 5, "Noclip", "Traverse les murs et les objets", State.noclip, tgl(applyNoclip))
UI.toggles.infJump = makeToggle(cMove, 6, "Saut infini", "Saute autant de fois que tu veux en l'air", State.infJump, tgl(applyInfJump))
local cCam = makeCard(playerPage, 3, "Caméra & apparence", "Champ de vision et discrétion")
UI.sliders.fov = makeSlider(cCam, 1, "Champ de vision (FOV)", 40, 120, 1, State.fov, function(v) return ("%d°"):format(v) end, function(v) applyFov(v); refreshUI() end)
UI.toggles.ghost = makeToggle(cCam, 2, "Mode fantôme", "Rends ton personnage invisible pour toi uniquement", State.ghost, tgl(applyGhost))
buttonRow(cCam, 3, {
	{ text = "Soigner", opts = { TextSize = 13, Stroke = C.green, TextColor = C.green }, fn = healPlayer },
	{ text = "Réinitialiser le personnage", opts = { TextSize = 13, Stroke = C.red, TextColor = C.red }, fn = resetCharacter },
})
local cAim = makeCard(playerPage, 4, "Silent Aim", "Redirige la visée du jeu vers le joueur le plus proche du centre de l'écran")
UI.toggles.silentAim = makeToggle(cAim, 1, "Silent Aim", "Silencieux sous Xeno (ta caméra ne bouge pas) — caméra guidée en Studio", State.silentAim, tgl(Aim.toggle, true))
UI.sliders.silentAimFov = makeSlider(cAim, 2, "Cône de visée (FOV)", 10, 180, 5, State.silentAimFov, function(v) return ("%d°"):format(v) end, function(v) Aim.setFov(v); refreshUI() end)
UI.sliders.silentAimRange = makeSlider(cAim, 3, "Portée", 30, 2000, 10, State.silentAimRange, function(v) return ("%d studs"):format(v) end, function(v) Aim.setRange(v); refreshUI() end)
UI.toggles.silentAimHead = makeToggle(cAim, 4, "Viser la tête", "Vise la tête plutôt que le torse", State.silentAimHead, tgl(Aim.toggleHead))
UI.toggles.silentAimHold = makeToggle(cAim, 5, "Seulement en visée", "Actif uniquement quand tu maintiens le clic gauche ou droit", State.silentAimHold, tgl(Aim.toggleHold))
UI.toggles.wallbang = makeToggle(cAim, 6, "Tirer à travers les murs", "Les tirs traversent les murs jusqu'aux joueurs tant que tu tiens une arme (Xeno)", State.wallbang, tgl(applyWallbang, true))
UI.silentAimStatus = lbl(cAim, "Silent Aim désactivé.", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 7 })

--========================= PAGE JOUEURS =========================
do
local playersPage = makePage(pages); UI.pages.players = playersPage
pageHeader(playersPage, "Joueurs", "Téléportation, suivi et fling en un clic", 1)
local cPlayers = makeCard(playersPage, 2, "Joueurs du serveur", "Boutons TP, Suivre et Fling — fling serveur si installé, sinon côté client")
UI.playersCount = lbl(cPlayers, "Chargement...", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1 })
local pActions = new("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, LayoutOrder = 2, Parent = cPlayers })
local refreshBtn = makeButton(pActions, "Rafraîchir", { Size = UDim2.fromOffset(104, 30), Position = UDim2.fromOffset(0, 0), TextSize = 11, Radius = 7, Stroke = C.cyan, TextColor = C.cyan })
refreshBtn.MouseButton1Click:Connect(function() if refreshPlayersPage then refreshPlayersPage() end end)
local stopBtn = makeButton(pActions, "Stop suivi", { Size = UDim2.fromOffset(104, 30), Position = UDim2.fromOffset(112, 0), TextSize = 11, Radius = 7, Stroke = C.gold, TextColor = C.gold })
stopBtn.MouseButton1Click:Connect(function() local _, msg = stopFollow(); if msg then toast(msg, "info") end end)
local flingAllBtn = makeButton(pActions, "Fling tous", { Size = UDim2.fromOffset(104, 30), Position = UDim2.fromOffset(224, 0), TextSize = 11, Radius = 7, Stroke = C.red, TextColor = C.red })
flingAllBtn.MouseButton1Click:Connect(function()
	if not flingAllPlayers then return end
	local ok, msg = flingAllPlayers(2500)
	toast(msg, ok and "success" or "error")
	if refreshPlayersPage then refreshPlayersPage() end
end)
local playersList = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3, Parent = cPlayers })
new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6), Parent = playersList })
UI.playersList = playersList
end

--========================= PAGE MONDE =========================
local worldPage = makePage(pages); UI.pages.world = worldPage
pageHeader(worldPage, "Monde", "Temps, brouillard, gravité et musique", 1)
local cAtmo = makeCard(worldPage, 2, "Temps & atmosphère", "Ambiance visuelle de ton client")
local function fmtTime(v) return ("%02d:%02d"):format(math.floor(v), math.floor((v % 1) * 60 + 0.5)) end
UI.sliders.time = makeSlider(cAtmo, 1, "Heure de la journée", 0, 24, 0.5, State.time, fmtTime, function(v) applyTime(v); refreshUI() end)
buttonRow(cAtmo, 2, {
	{ text = "Aube (6h)", opts = { TextSize = 12 }, fn = yBtn(function() applyTime(6); refreshUI(); return true, "Heure réglée sur 6 h." end) },
	{ text = "Midi (12h)", opts = { TextSize = 12 }, fn = yBtn(function() applyTime(12); refreshUI(); return true, "Heure réglée sur 12 h." end) },
	{ text = "Crépuscule (18h)", opts = { TextSize = 12 }, fn = yBtn(function() applyTime(18); refreshUI(); return true, "Heure réglée sur 18 h." end) },
	{ text = "Nuit (0h)", opts = { TextSize = 12 }, fn = yBtn(function() applyTime(0); refreshUI(); return true, "Heure réglée sur 0 h." end) },
}, 34)
UI.sliders.fog = makeSlider(cAtmo, 3, "Distance du brouillard", 30, 5000, 10, State.fog, function(v) return ("%d"):format(v) end, function(v) applyFog(v); refreshUI() end)
UI.toggles.fullbright = makeToggle(cAtmo, 4, "Fullbright", "Éclaire toute la scène, même en pleine nuit", State.fullbright, tgl(applyFullbright))
local cPhys = makeCard(worldPage, 3, "Physique & musique", "Gravité, bande-son et feux d'artifice")
UI.sliders.gravity = makeSlider(cPhys, 1, "Gravité", 0, 400, 1, State.gravity, function(v) return ("%.1f"):format(v) end, function(v) applyGravity(v); refreshUI() end)
UI.toggles.music = makeToggle(cPhys, 2, "Musique de Noël", "Jingle en boucle (ID audio configurable dans CONFIG.MusicId)", State.music, tgl(applyMusic))
buttonRow(cPhys, 3, {
	{ text = "Feux d'artifice (6)", opts = { TextSize = 13, Stroke = C.gold, TextColor = C.gold }, fn = yBtn(function() return spawnFireworks(6) end) },
	{ text = "Méga show (12)", opts = { TextSize = 13, Primary = true }, fn = yBtn(function() return spawnFireworks(12) end) },
})

--========================= PAGE NOËL =========================
local xmasPage = makePage(pages); UI.pages.christmas = xmasPage
pageHeader(xmasPage, "Noël", "Ambiance féerique, neige et surprises", 1)
local cXmas = makeCard(xmasPage, 2, "Ambiance de Noël", "Un clic pour une soirée féerique : nuit, brouillard givré, blizzard, musique et néons.")
buttonRow(cXmas, 1, {
	{ text = "Tout activer", opts = { Primary = true, TextSize = 13 }, fn = yBtn(function() local ok, msg = applyChristmas(); refreshUI(); return ok, msg end) },
	{ text = "Cadeau surprise", opts = { TextSize = 13, Stroke = C.gold, TextColor = C.gold }, fn = spawnGift },
	{ text = "Feux d'artifice", opts = { TextSize = 13 }, fn = yBtn(function() return spawnFireworks(8) end) },
})
UI.toggles.trail = makeToggle(cXmas, 2, "Traînée néon", "Ruban lumineux bleu ciel derrière toi en courant", State.trail, tgl(applyTrail))
UI.toggles.aura = makeToggle(cXmas, 3, "Aura de Noël", "Étincelles scintillantes autour de ton personnage", State.aura, tgl(applyAura))
local cSnow = makeCard(xmasPage, 3, "Neige à l'écran", "Choisis l'intensité de la neige qui tombe devant le panneau")
local snowRow = new("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, LayoutOrder = 1, Parent = cSnow })
for i, d in ipairs({ { "Arrêt", 0 }, { "Doux", 1 }, { "Fort", 2 }, { "Blizzard", 3 } }) do
	local btn = new("TextButton", { Size = UDim2.new(1 / 4, -6, 1, 0), Position = UDim2.new((i - 1) / 4, 0, 0, 0), BackgroundColor3 = C.card2, AutoButtonColor = false, Text = d[1], TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 13, BorderSizePixel = 0, Parent = snowRow })
	corner(btn, 9); local st = stroke(btn, C.cyan, 1.3, 0.5)
	UI.snowBtns[d[2]] = { btn = btn, st = st }
	btn.MouseButton1Click:Connect(function() local ok, msg = applySnow(d[2]); refreshUI(); toast(msg, ok and "success" or "error") end)
end
local cCount = makeCard(xmasPage, 4, "Compte à rebours")
noelBig = lbl(cCount, "Noël approche...", 22, C.gold, Enum.Font.FredokaOne, { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1 })
noelSub = lbl(cCount, "Prépare tes cadeaux et ta playlist !", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 2 })

--========================= PAGE CONSOLE =========================
local consolePage = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Visible = false, Parent = pages })
UI.pages.console = consolePage
lbl(consolePage, "Console", 26, C.text, Enum.Font.FredokaOne, { Size = UDim2.new(1, -36, 0, 30), Position = UDim2.new(0, 18, 0, 10) })
lbl(consolePage, "Tape une commande (aide : help) ou clique sur un raccourci", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, -36, 0, 16), Position = UDim2.new(0, 18, 0, 42) })
local logCard = new("Frame", { Position = UDim2.new(0, 18, 0, 68), Size = UDim2.new(1, -36, 1, -166), BackgroundColor3 = Color3.fromRGB(3, 10, 24), BackgroundTransparency = 0.05, BorderSizePixel = 0, Parent = consolePage })
corner(logCard, 12); stroke(logCard, C.cyan, 1, 0.65)
local logScroll = new("ScrollingFrame", { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.new(0, 4, 0, 4), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.cyan, ScrollBarImageTransparency = 0.35, CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = logCard })
pad(logScroll, 10, 8, 10, 8)
new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = logScroll })
UI.logScroll = logScroll; UI.logCount = 0
local logColors = { cmd = C.cyan, list = C.cyan, ok = C.green, err = C.red, info = C.text, dim = C.dim }
local logPrefix = { cmd = "› ", list = "  ", ok = "✓ ", err = "✕ ", info = "• ", dim = "" }
pushLog = function(text, kind)
	kind = kind or "info"
	new("TextLabel", { Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = (logPrefix[kind] or "• ") .. tostring(text), TextColor3 = logColors[kind] or C.text, Font = Enum.Font.Code, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = UI.logCount, Parent = UI.logScroll })
	UI.logCount += 1
	local old = nil
	for _, c in ipairs(UI.logScroll:GetChildren()) do
		if c:IsA("TextLabel") and (old == nil or c.LayoutOrder < old.LayoutOrder) then old = c end
	end
	if UI.logCount > 120 and old then old:Destroy() end
	task.defer(function()
		local s = UI.logScroll
		if s and s.Parent then s.CanvasPosition = Vector2.new(0, math.max(0, s.AbsoluteCanvasSize.Y - s.AbsoluteWindowSize.Y + 6)) end
	end)
end
clearLog = function()
	for _, c in ipairs(UI.logScroll:GetChildren()) do if c:IsA("TextLabel") then c:Destroy() end end
	UI.logCount = 0
end
local chips = new("Frame", { Position = UDim2.new(0, 18, 0, 356), Size = UDim2.new(1, -36, 0, 30), BackgroundTransparency = 1, Parent = consolePage })
for i, cmdTxt in ipairs({ "help", "christmas", "fireworks 8", "speed 64", "fly" }) do
	local b = makeButton(chips, cmdTxt, { Size = UDim2.new(1 / 5, -8 * 4 / 5, 1, 0), Position = UDim2.new((i - 1) / 5, 8 * (i - 1) / 5, 0, 0), TextSize = 11, Radius = 8, Font = Enum.Font.Code })
	b.MouseButton1Click:Connect(function() runCommand(cmdTxt) end)
end
local cmdRow = new("Frame", { Position = UDim2.new(0, 18, 1, -50), Size = UDim2.new(1, -36, 0, 42), BackgroundTransparency = 1, Parent = consolePage })
lbl(cmdRow, "›", 24, C.cyan, Enum.Font.FredokaOne, { Size = UDim2.fromOffset(20, 42) })
local cmdWrap, cmdBox = makeInput(cmdRow, "Tape une commande… (ex : speed 64)", { Size = UDim2.new(1, -154, 0, 42), Font = Enum.Font.Code, TextSize = 14 })
cmdWrap.Position = UDim2.new(0, 26, 0, 0)
local runBtn = makeButton(cmdRow, "Exécuter", { Primary = true, Size = UDim2.fromOffset(120, 42), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0), TextSize = 14 })
local cmdHistory, histPos = {}, 0
local function submitCmd(refocus)
	local txt = cmdBox.Text
	cmdBox.Text = ""
	if txt:match("%S") then
		if cmdHistory[#cmdHistory] ~= txt then table.insert(cmdHistory, txt) end
		histPos = 0
		runCommand(txt)
	end
	if refocus then task.defer(function() if cmdBox.Parent then cmdBox:CaptureFocus() end end) end
end
runBtn.MouseButton1Click:Connect(function() submitCmd(false) end)
cmdBox.FocusLost:Connect(function(enter) if enter then submitCmd(true) end end)
UserInputService.InputBegan:Connect(function(input)
	if UserInputService:GetFocusedTextBox() ~= cmdBox then return end
	if input.KeyCode == Enum.KeyCode.Up and #cmdHistory > 0 then
		histPos = math.clamp(histPos + 1, 1, #cmdHistory)
		cmdBox.Text = cmdHistory[#cmdHistory - histPos + 1]; cmdBox.CursorPosition = #cmdBox.Text + 1
	elseif input.KeyCode == Enum.KeyCode.Down then
		histPos = math.clamp(histPos - 1, 0, #cmdHistory)
		cmdBox.Text = histPos == 0 and "" or cmdHistory[#cmdHistory - histPos + 1]; cmdBox.CursorPosition = #cmdBox.Text + 1
	end
end)

--========================= PAGE PARAMÈTRES =========================
local setPage = makePage(pages); UI.pages.settings = setPage
pageHeader(setPage, "Paramètres", "Compte, clé et réinitialisation", 1)
local cAcc = makeCard(setPage, 2, "Compte & clé", "Informations de ta session")
UI.setAccount = lbl(cAcc, "Compte : —", 13, C.text, Enum.Font.GothamMedium, { Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1 })
UI.setKey = lbl(cAcc, "Clé : —", 13, C.gold, Enum.Font.GothamMedium, { Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 2 })
lbl(cAcc, "Les comptes créés et les clés sont conservés pendant la session : un LocalScript ne peut pas utiliser DataStore. Pour une sauvegarde permanente, ajoute un Script serveur + RemoteEvent.", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 3 })
local cReset = makeCard(setPage, 3, "Réinitialisation & session")
buttonRow(cReset, 1, {
	{ text = "Réinitialiser les réglages", opts = { TextSize = 13, Stroke = C.cyan, TextColor = C.cyan }, fn = yBtn(function() local ok, msg = resetAllEffects(); refreshUI(); return ok, msg end) },
	{ text = "Se déconnecter", opts = { TextSize = 13, Stroke = C.red, TextColor = C.red }, fn = function() doLogout(); return true, nil end },
})
local cAbout = makeCard(setPage, 4, "À propos")
lbl(cAbout, "NEON CHRISTMAS PANEL v" .. CONFIG.Version .. " — Script Luau unique", 13, C.cyan, Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1 })
lbl(cAbout, "Design néon bleu ciel & Noël • Commandes dans la Console • Comptes, clés et musique personnalisables dans CONFIG.", 12, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 2 })

-- Barre de statut
local statusBar = new("Frame", { Position = UDim2.new(0, 18, 0, 538), Size = UDim2.new(1, -36, 0, 30), BackgroundTransparency = 1, Parent = panelScreen })
lbl(statusBar, "❄ NEON CHRISTMAS PANEL  •  v" .. CONFIG.Version, 11, C.dim, Enum.Font.Gotham, { Size = UDim2.new(0.5, 0, 1, 0) })
local statusRight = lbl(statusBar, "", 11, C.cyan, Enum.Font.GothamBold, { Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.new(0.5, 0, 0, 0), TextXAlignment = Enum.TextXAlignment.Right })

-- Bouton flottant (panneau réduit)
floatWrap = new("Frame", { Size = UDim2.fromOffset(76, 76), Position = UDim2.new(1, -16, 1, -16), AnchorPoint = Vector2.new(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 9, Parent = root })
local fGlow = new("Frame", { Size = UDim2.fromOffset(76, 76), BackgroundColor3 = C.cyan, BackgroundTransparency = 0.8, BorderSizePixel = 0, Parent = floatWrap })
corner(fGlow, 999)
tw(fGlow, 1.2, { BackgroundTransparency = 0.93, Size = UDim2.fromOffset(90, 90), Position = UDim2.fromOffset(-7, -7) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local floatBtn = makeButton(floatWrap, "❄", { Size = UDim2.fromOffset(56, 56), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Primary = true, TextSize = 26, Radius = 99, ZIndex = 10 })
floatBtn.MouseButton1Click:Connect(function() restorePanel() end)

-- Rebours & statut
local function daysToXmas()
	local now = os.date("*t")
	local target = os.time({ year = now.year, month = 12, day = 25, hour = 0, min = 0, sec = 0 })
	if os.time() > target + 86399 then target = os.time({ year = now.year + 1, month = 12, day = 25, hour = 0, min = 0, sec = 0 }) end
	return math.ceil((target - os.time()) / 86400)
end
updateStatus = function()
	local ping = 0
	pcall(function() ping = math.floor(player:GetNetworkPing() * 1000 + 0.5) end)
	local d = daysToXmas()
	local xmasTxt
	if d <= 0 then xmasTxt = "C'est Noël ! Joyeux Noël ✦" else xmasTxt = ("Noël dans %d jour%s"):format(d, d > 1 and "s" or "") end
	statusRight.Text = xmasTxt .. ("  •  Ping : %d ms"):format(ping)
	if statNoel then statNoel.Text = d <= 0 and "Joyeux Noël !" or ("J-" .. d) end
	if noelBig then
		noelBig.Text = d <= 0 and "Joyeux Noël ! ✦" or ("Plus que %d jour%s avant Noël !"):format(d, d > 1 and "s" or "")
		noelSub.Text = d <= 0 and "Le grand jour est arrivé, profite bien de ta soirée !" or ("Prépare tes cadeaux : nous sommes le %s."):format(os.date("%d/%m/%Y"))
	end
end
task.spawn(function()
	while true do
		pcall(updateStatus)
		task.wait(3)
	end
end)
end

--==============================================================
--  SESSION, COMPTES & CLÉS
--==============================================================
local session = { accounts = {}, keysUsed = {}, current = nil }
local keyLookup = {}
for _, k in ipairs(CONFIG.Keys) do
	local nk = normalizeKey(k.key)
	keyLookup[nk] = { key = k.key, tier = k.tier, maxUses = k.maxUses or math.huge, normalized = nk }
end
for _, a in ipairs(CONFIG.DemoAccounts) do
	session.accounts[string.lower(a.username)] = { username = a.username, password = a.password, role = a.role or "Membre", key = nil }
end
local function maskKey(k)
	local parts = string.split(k, "-")
	if #parts >= 3 then return parts[1] .. "-••••-" .. parts[#parts] end
	return "••••"
end

--==============================================================
--  FENÊTRE : ÉCHELLE, DÉPLACEMENT, ÉCRANS
--==============================================================
local winOff = Vector2.new(0, 0)
local currentScreen = "login"
local minimized = false
local function applyWinPos() wrap.Position = UDim2.new(0.5, winOff.X, 0.5, winOff.Y) end
local function clampWin()
	local vp, s = root.AbsoluteSize, uiScale.Scale
	local maxX = math.max(0, vp.X / 2 - 450 * s)
	local maxY = math.max(0, vp.Y / 2 - 290 * s)
	winOff = Vector2.new(math.clamp(winOff.X, -maxX, maxX), math.clamp(winOff.Y, -maxY, maxY))
end
local function updateScale()
	local vp = root.AbsoluteSize
	if vp.X <= 0 or vp.Y <= 0 then return end
	uiScale.Scale = math.clamp(math.min(vp.X / 960, vp.Y / 640), 0.32, 1)
	clampWin(); applyWinPos()
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale)
task.defer(updateScale)

local dragging, dragStart, dragOff, dragInput = false, Vector2.zero, Vector2.zero, nil
header.InputBegan:Connect(function(inp)
	if currentScreen ~= "panel" then return end
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		dragging = true; dragInput = inp
		dragStart = Vector2.new(inp.Position.X, inp.Position.Y); dragOff = winOff
	end
end)
UserInputService.InputChanged:Connect(function(inp)
	if dragging and (inp == dragInput or inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
		winOff = dragOff + (Vector2.new(inp.Position.X, inp.Position.Y) - dragStart) / uiScale.Scale
		clampWin(); applyWinPos()
	end
end)
UserInputService.InputEnded:Connect(function(inp)
	if dragging and (inp == dragInput or inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
		dragging = false; dragInput = nil
	end
end)

local function showBase(name)
	currentScreen = name; minimized = false
	loginScreen.Visible = name == "login"
	keyScreen.Visible = name == "key"
	panelScreen.Visible = name == "panel"
	floatWrap.Visible = false; wrap.Visible = true; bg.Visible = true
	winOff = Vector2.new(0, 0); updateScale(); applyWinPos(); flashScreen()
end
local function showLoginScreen()
	showBase("login"); setLoginTab("login"); loginError.Text = ""
end
local function showKeyScreen()
	keyInputBox.Text = ""; keyError.Text = ""
	showBase("key")
end
local function enterPanel()
	showBase("panel"); showPage("home"); updateAccountUI()
end
minimizePanel = function()
	if currentScreen ~= "panel" or minimized then return end
	minimized = true; wrap.Visible = false; floatWrap.Visible = true; bg.Visible = false
end
restorePanel = function()
	if not minimized then return end
	minimized = false; floatWrap.Visible = false; wrap.Visible = true; bg.Visible = true
	clampWin(); applyWinPos()
end

--==============================================================
--  AUTHENTIFICATION & CLÉ
--==============================================================
tryLogin = function(username, password)
	username = string.gsub(tostring(username or ""), "^%s*(.-)%s*$", "%1")
	password = tostring(password or "")
	if username == "" or password == "" then loginError.Text = "Remplis ton nom d'utilisateur et ton mot de passe."; return false end
	local acc = session.accounts[string.lower(username)]
	if not acc or acc.password ~= password then loginError.Text = "Nom d'utilisateur ou mot de passe incorrect."; return false end
	session.current = acc
	loginPass.clear(); loginPass2.clear(); loginError.Text = ""
	toast("Connexion réussie ! Bienvenue " .. acc.username .. " !", "success")
	if acc.key then
		enterPanel(); toast("Clé déjà activée (" .. acc.tier .. ") : accès direct au panneau.", "info")
	else
		showKeyScreen()
	end
	return true
end

tryRegister = function(username, password, password2)
	username = string.gsub(tostring(username or ""), "^%s*(.-)%s*$", "%1")
	password = tostring(password or ""); password2 = tostring(password2 or "")
	if #username < 3 or #username > 16 or not username:match("^[%w_]+$") then loginError.Text = "Nom d'utilisateur invalide (3 à 16 caractères : lettres, chiffres, _)."; return false end
	if #password < 4 then loginError.Text = "Mot de passe trop court (4 caractères minimum)."; return false end
	if not password:match("^[%w%p]+$") then loginError.Text = "Mot de passe : lettres, chiffres et symboles uniquement (sans espace ni accent)."; return false end
	if password ~= password2 then loginError.Text = "Les deux mots de passe ne correspondent pas."; return false end
	local lower = string.lower(username)
	if session.accounts[lower] then loginError.Text = "Ce nom d'utilisateur existe déjà. Connecte-toi ou choisis-en un autre."; return false end
	local acc = { username = username, password = password, role = "Membre", key = nil }
	session.accounts[lower] = acc; session.current = acc
	loginPass.clear(); loginPass2.clear(); loginError.Text = ""
	toast("Compte créé avec succès ! Bienvenue " .. username .. " !", "success")
	showKeyScreen()
	return true
end

tryActivateKey = function(raw)
	local acc = session.current
	if not acc then showLoginScreen(); return false end
	local nk = normalizeKey(raw)
	if nk == "" then keyError.Text = "Entre une clé d'accès."; shakeKeyCard(); return false end
	local info = keyLookup[nk]
	if not info then keyError.Text = "Clé invalide. Vérifie l'orthographe (ex : NOEL-2026-NEON)."; shakeKeyCard(); return false end
	if acc.key == info.key then toast("Cette clé est déjà activée sur ton compte.", "info"); enterPanel(); return true end
	local used = session.keysUsed[nk] or 0
	if used >= info.maxUses then keyError.Text = "Cette clé a atteint sa limite d'utilisation."; shakeKeyCard(); return false end
	session.keysUsed[nk] = used + 1
	acc.key = info.key; acc.tier = info.tier
	keyInputBox.Text = ""; keyError.Text = ""
	toast("Clé acceptée ! Palier débloqué : " .. info.tier, "success")
	enterPanel()
	return true
end

doLogout = function()
	if session.current then
		toast("Déconnexion réussie. À bientôt, " .. session.current.username .. " !", "info")
	end
	session.current = nil
	if stopFollow then stopFollow() end
	loginUserBox.Text = ""; loginPass.clear(); loginPass2.clear()
	showLoginScreen(); updateAccountUI()
end

--==============================================================
--  SYNCHRONISATION DE L'INTERFACE
--==============================================================
updateAccountUI = function()
	local acc = session.current
	local uname = acc and acc.username or "Invité"
	local hasKey = acc and acc.key ~= nil
	chipName.Text = uname
	chipTier.Text = "Clé : " .. (hasKey and (acc.tier or "Membre") or "aucune")
	chipTier.TextColor3 = hasKey and C.gold or C.dim
	avatarLbl.Text = string.upper(string.sub(uname, 1, 1))
	if statAccount then
		statAccount.Text = acc and (uname .. (acc.role and (" • " .. acc.role) or "")) or "—"
		statKey.Text = hasKey and (acc.tier or "Membre") or "Aucune clé"
		welcomeLbl.Text = "Ho ho ho, " .. uname .. " !"
		UI.setAccount.Text = acc and ("Compte : " .. acc.username .. "  •  Rôle : " .. (acc.role or "Membre")) or "Compte : —"
		UI.setKey.Text = hasKey and ("Clé active : " .. maskKey(acc.key) .. "  •  Palier : " .. (acc.tier or "Membre")) or "Clé active : aucune"
	end
end

refreshUI = function()
	for k, row in pairs(UI.toggles) do row.set(State[k] == true, true) end
	for k, sl in pairs(UI.sliders) do sl.set(State[k]) end
	for lvl, b in pairs(UI.snowBtns) do
		local on = lvl == State.snow
		b.btn.BackgroundColor3 = on and C.cyan or C.card2
		b.btn.TextColor3 = on and C.dark or C.text
		b.st.Transparency = on and 0.05 or 0.5
	end
	updateAccountUI()
	pcall(updateStatus)
end

--==============================================================
--  SYSTÈME DE COMMANDES (Console)
--==============================================================
local function parseNum(s) if not s then return nil end; return tonumber((string.gsub(s, ",", "."))) end
local function parseOnOff(s, current)
	if s == nil then return not current end
	s = string.lower(s)
	if s == "on" or s == "true" or s == "1" or s == "oui" or s == "activer" then return true end
	if s == "off" or s == "false" or s == "0" or s == "non" or s == "desactiver" then return false end
	return nil
end
local function needNum(s, label)
	local n = parseNum(s)
	if n == nil then return nil, ("Valeur numérique attendue pour %s."):format(label or "ce paramètre") end
	return n
end
local function numCmd(name, aliases, argLabel, desc, fn)
	return { name = name, aliases = aliases, usage = name .. " <nombre>", desc = desc, run = function(a)
		local v, err = needNum(a[1], argLabel); if v == nil then return false, err end
		local ok, msg = fn(v); refreshUI(); return ok, msg
	end }
end
local function boolCmd(name, aliases, stateKey, fn, desc, cat)
	return { name = name, aliases = aliases, usage = name .. " [on|off]", desc = desc, cat = cat, run = function(a)
		local v = parseOnOff(a[1], State[stateKey])
		if v == nil then return false, "Utilise : " .. name .. " on  ou  " .. name .. " off" end
		local ok, msg = fn(v); refreshUI(); return ok, msg
	end }
end

-- Outils joueurs : recherche, téléportation, suivi et fling (côté client / Xeno)
local followTarget = nil
local flingOne, parseFlingPower, findPlayer, playerHRP, teleportNearPlayer
do
	local followToken = 0
	local flingBusy = false

	function playerHRP(pl)
		if not pl then return nil end
		if pl == player then return getHRP() end
		local ch = pl.Character
		return ch and ch:FindFirstChild("HumanoidRootPart") or nil
	end

	function findPlayer(query)
		query = string.lower((string.gsub(tostring(query or ""), "^@", "")))
		if query == "" then return nil, "Précise un nom de joueur. Tape players pour voir la liste." end
		local exact, starts, partial = {}, {}, {}
		for _, pl in ipairs(Players:GetPlayers()) do
			local un = string.lower(pl.Name)
			local dn = string.lower(pl.DisplayName or "")
			if un == query or dn == query then
				table.insert(exact, pl)
			elseif string.sub(un, 1, #query) == query or string.sub(dn, 1, #query) == query then
				table.insert(starts, pl)
			elseif string.find(un, query, 1, true) or string.find(dn, query, 1, true) then
				table.insert(partial, pl)
			end
		end
		for _, bucket in ipairs({ exact, starts, partial }) do
			if #bucket == 1 then return bucket[1] end
			if #bucket > 1 then
				local names = {}
				for _, pl in ipairs(bucket) do table.insert(names, pl.Name) end
				return nil, ("Plusieurs joueurs correspondent : %s. Sois plus précis."):format(table.concat(names, ", "))
			end
		end
		return nil, ("Joueur introuvable : %s. Tape players pour voir la liste."):format(tostring(query))
	end

	function teleportNearPlayer(pl)
		local hrp = getHRP()
		if not hrp then return false, "Ton personnage n'est pas chargé." end
		local thrp = playerHRP(pl)
		if not thrp then return false, ("Le personnage de %s n'est pas chargé."):format(pl.Name) end
		local dest = thrp.CFrame * CFrame.new(0, 0, 4)
		local okSet = pcall(function() hrp.CFrame = CFrame.new(dest.Position) * hrp.CFrame.Rotation end)
		if not okSet then return false, "Téléportation impossible (personnage indisponible)." end
		return true, ("Téléporté juste derrière %s (4 studs)."):format(pl.Name)
	end

	stopFollow = function()
		followToken += 1
		local was = followTarget ~= nil
		followTarget = nil
		if was then return true, "Suivi arrêté." end
		return true, "Aucun suivi en cours."
	end

	local function startFollow(pl)
		followToken += 1
		local token = followToken
		followTarget = pl
		task.spawn(function()
			while followToken == token do
				if not pl or not pl.Parent then
					if followToken == token then
						followToken += 1; followTarget = nil
						pushLog("Suivi arrêté : le joueur a quitté la partie.", "info")
					end
					break
				end
				local thrp, mhrp = playerHRP(pl), getHRP()
				if thrp and mhrp then
					pcall(function()
						local dest = thrp.CFrame * CFrame.new(0, 0, 4)
						mhrp.CFrame = CFrame.new(dest.Position) * mhrp.CFrame.Rotation
					end)
				end
				task.wait(0.22)
			end
		end)
		return true, ("Suivi de %s activé : tu restes 4 studs derrière lui (follow off pour arrêter)."):format(pl.Name)
	end

	--==========================================================
	--  FLING 2026 : PhysicsRepRootRef (Xeno) + repli collision
	--==========================================================
	-- Détection des capacités de l'exécuteur pour lier la racine physique
	-- ("PhysicsRepRootRef" / "PhysicsRepRootPart") via sethiddenproperty + InstanceHandle.
	-- Sans ces fonctions (Studio / LocalScript), le fling reste côté collision.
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
	local FLING_MODE = (repShp and repIH) and "PhysicsRepRootRef + collision" or "collision (SkidFling)"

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

	-- Projette le personnage local (fling de soi) : vitesse et rotation fortes, tête par-dessus tête.
	local function flingHrp(hrp, power)
		local speed = math.clamp((tonumber(power) or 2500) * 6, 4000, 120000)
		local char = hrp.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local look = hrp.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) else flat = flat.Unit end
		local vel = flat * (-speed * 0.6) + Vector3.new(0, speed, 0)
		local rot = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (speed * 2.4)
		local ok = pcall(function()
			hrp.Anchored = false
			hrp.AssemblyLinearVelocity = vel
			hrp.AssemblyAngularVelocity = rot
			hrp.Velocity = vel
			hrp.RotVelocity = rot
		end)
		if ok and hum then
			pcall(function()
				hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
				hum.PlatformStand = true
			end)
			task.delay(1.25, function()
				if hum and hum.Parent then
					pcall(function() hum.PlatformStand = false end)
					pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
					pcall(function()
						if hum.Health > 0 then hum:ChangeState(Enum.HumanoidStateType.GettingUp) end
					end)
				end
			end)
		end
		return ok
	end

	-- Fling d'une cible : renvoie (true, distance, mode) si la cible a réellement bougé,
	-- (false, raison) sinon. La cible est projetée loin de nous, vers le haut, avec rotation.
	local function flingTarget(pl, power, duration)
		local myHrp = getHRP()
		local myChar = myHrp and myHrp.Parent
		local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
		local tchar = pl and pl.Character
		local thum = tchar and tchar:FindFirstChildOfClass("Humanoid")
		local function targetPart()
			if not tchar or not tchar.Parent then return nil end
			return tchar:FindFirstChild("HumanoidRootPart") or tchar:FindFirstChild("Head")
		end
		local thrp = targetPart()
		if not (myHrp and myChar and thrp) then return false, "personnage introuvable" end
		if thum and thum.Health <= 0 then return false, "cible déjà morte" end
		if thrp.Anchored then return false, "cible ancrée (anti-fling)" end

		power = math.clamp(tonumber(power) or 2500, 100, 100000)
		local limit = tonumber(duration) or 1.0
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

		-- ÉTAPE 1 — PhysicsRepRootRef (Xeno) : on lie notre racine physique à celle de la cible,
		-- puis chaque frame on recolle notre position sur la cible et on injecte une vitesse
		-- et une rotation énormes (notre racine sert de racine physique à l'assemblage cible).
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
				while os.clock() - t0 < limit * 0.55 do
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
				while os.clock() - t0 < limit * 0.75 do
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

	-- RemoteEvent créé par le script serveur optionnel (neon-fling-server.luau).
	local function getFlingRemote()
		local ok, rs = pcall(function() return game:GetService("ReplicatedStorage") end)
		if not ok or not rs then return nil end
		local remote = rs:FindFirstChild("NeonChristmasFling")
		if remote and remote:IsA("RemoteEvent") then return remote end
		return nil
	end

	function flingOne(pl, power)
		if flingBusy then return false, "Un fling est déjà en cours, attends qu'il se termine." end
		if not pl or not pl.Parent then return false, "Joueur introuvable." end
		power = math.clamp(tonumber(power) or 2500, 100, 100000)
		local hrp = playerHRP(pl)
		if not hrp then return false, ("Le personnage de %s n'est pas chargé."):format(pl.Name) end
		if pl == player then
			if not flingHrp(hrp, power) then return false, "Impossible de te projeter." end
			return true, ("Tu as été projeté (puissance %d) !"):format(power)
		end
		-- Cible = autre joueur : serveur si le script serveur est installé, sinon fling côté client.
		local remote = getFlingRemote()
		if remote and pcall(function() remote:FireServer(pl.Name, power) end) then
			return true, ("%s projeté via le serveur (puissance %d)."):format(pl.Name, power)
		end
		flingBusy = true
		task.spawn(function()
			local pok, ok, dist, mode = pcall(flingTarget, pl, power, 1.0)
			flingBusy = false
			if pok and ok then
				if type(dist) == "number" and dist >= 0 then
					toast(("%s projeté à %d studs ! (%s)"):format(pl.Name, math.floor(dist + 0.5), tostring(mode)), "success")
				else
					toast(("%s projeté hors de la map ! (%s)"):format(pl.Name, tostring(mode)), "success")
				end
			elseif pok then
				toast(("Fling sans effet sur %s : %s"):format(pl.Name, tostring(dist)), "error")
			else
				warn("[NeonPanel] Fling : " .. tostring(ok))
				toast(("Erreur pendant le fling de %s (voir la console)."):format(pl.Name), "error")
			end
		end)
		return true, ("Projection de %s lancée (puissance %d)…"):format(pl.Name, power)
	end

	function parseFlingPower(s)
		if s == nil then return 2500 end
		local n = tonumber((string.gsub(tostring(s), ",", ".")))
		if not n then return nil end
		return math.clamp(n, 100, 100000)
	end

	-- Remplit l'onglet Joueurs : une ligne par joueur avec TP / Suivre / Fling.
	refreshPlayersPage = function()
		local list = UI.playersList
		if not list then return end
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA("Frame") then c:Destroy() end
		end
		local myHrp = getHRP()
		local players = Players:GetPlayers()
		table.sort(players, function(a, b) return string.lower(a.Name) < string.lower(b.Name) end)
		local n = 0
		for _, pl in ipairs(players) do
			n += 1
			local row = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = (pl == player) and Color3.fromRGB(10, 32, 66) or Color3.fromRGB(5, 16, 36), BackgroundTransparency = 0.15, BorderSizePixel = 0, LayoutOrder = n, Parent = list })
			corner(row, 9)
			local thrp = playerHRP(pl)
			local distStr = "distance inconnue"
			if myHrp and thrp then distStr = ("%d studs"):format((thrp.Position - myHrp.Position).Magnitude) end
			local label = pl.Name
			if pl.DisplayName and pl.DisplayName ~= "" and pl.DisplayName ~= pl.Name then label = pl.DisplayName .. " (@" .. pl.Name .. ")" end
			if pl == player then label ..= " — toi" end
			lbl(row, label, 12, (pl == player) and C.cyan or C.text, Enum.Font.GothamBold, { Size = UDim2.new(1, -250, 0, 18), Position = UDim2.fromOffset(10, 3), TextTruncate = Enum.TextTruncate.AtEnd })
			lbl(row, distStr, 10, C.dim, Enum.Font.Gotham, { Size = UDim2.new(1, -250, 0, 14), Position = UDim2.fromOffset(10, 21) })
			if pl == player then
				local meBtn = makeButton(row, "Fling moi", { Size = UDim2.fromOffset(92, 28), Position = UDim2.new(1, -102, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), TextSize = 11, Radius = 7, Stroke = C.red, TextColor = C.red })
				meBtn.MouseButton1Click:Connect(function()
					local ok, msg = flingOne(player, 2500)
					toast(msg, ok and "success" or "error")
				end)
			else
				local tpBtn = makeButton(row, "TP", { Size = UDim2.fromOffset(48, 28), Position = UDim2.new(1, -220, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), TextSize = 11, Radius = 7, Stroke = C.cyan, TextColor = C.cyan })
				tpBtn.MouseButton1Click:Connect(function()
					stopFollow()
					local ok, msg = teleportNearPlayer(pl)
					toast(msg, ok and "success" or "error")
				end)
				local folBtn = makeButton(row, "Suivre", { Size = UDim2.fromOffset(66, 28), Position = UDim2.new(1, -164, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), TextSize = 11, Radius = 7, Stroke = C.gold, TextColor = C.gold })
				folBtn.MouseButton1Click:Connect(function()
					local ok, msg = startFollow(pl)
					toast(msg, ok and "info" or "error")
				end)
				local flBtn = makeButton(row, "Fling", { Size = UDim2.fromOffset(66, 28), Position = UDim2.new(1, -90, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), TextSize = 11, Radius = 7, Stroke = C.red, TextColor = C.red })
				flBtn.MouseButton1Click:Connect(function()
					stopFollow()
					local ok, msg = flingOne(pl, 2500)
					toast(msg, ok and "success" or "error")
				end)
			end
		end
		local flingMode = getFlingRemote() and "serveur ✓" or FLING_MODE
		UI.playersCount.Text = ("%d joueur(s) — Fling : %s"):format(n, flingMode)
	end

	flingAllPlayers = function(power)
		if flingBusy then return false, "Un fling est déjà en cours, attends qu'il se termine." end
		power = math.clamp(tonumber(power) or 2500, 100, 100000)
		local remote = getFlingRemote()
		local targets = {}
		for _, pl in ipairs(Players:GetPlayers()) do
			if pl ~= player then
				local hum = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
				if remote or (playerHRP(pl) and (not hum or hum.Health > 0)) then
					table.insert(targets, pl)
				end
			end
		end
		if #targets == 0 then return false, "Aucun autre joueur vivant avec un personnage chargé." end
		if remote then
			local sent = 0
			for _, pl in ipairs(targets) do
				if pcall(function() remote:FireServer(pl.Name, power) end) then sent += 1 end
			end
			if sent == 0 then return false, "Impossible d'envoyer le fling au serveur." end
			return true, ("Fling serveur envoyé pour %d joueur(s) (puissance %d)."):format(sent, power)
		end
		flingBusy = true
		-- Côté client : on enchaîne les cibles et on mesure celles qui sont vraiment parties.
		task.spawn(function()
			local done, far, best = 0, 0, 0
			for _, pl in ipairs(targets) do
				if not pl.Parent or not playerHRP(pl) then continue end
				local pok, ok, dist = pcall(flingTarget, pl, power, 0.8)
				done += 1
				if pok and ok then
					far += 1
					if type(dist) == "number" and dist > best then best = dist end
				end
				if done < #targets then task.wait(0.08) end
			end
			flingBusy = false
			if far > 0 then
				local extra = best > 0 and (" (jusqu'à %d studs)"):format(math.floor(best + 0.5)) or ""
				toast(("Fling tous : %d/%d joueur(s) projeté(s)%s"):format(far, #targets, extra), "success")
			else
				toast(("Fling tous : aucun effet (%d cible(s) testée(s))."):format(done), "error")
			end
		end)
		return true, ("Fling lancé sur %d joueur(s) (puissance %d)…"):format(#targets, power)
	end
end

local cmdList, cmdLookup
cmdList = {
	{ name = "help", aliases = { "aide", "?" }, usage = "help [commande]", desc = "Affiche la liste des commandes ou l'aide d'une commande.", run = function(a)
		local q = a[1] and string.lower(a[1])
		if q then
			local c = cmdLookup[q]
			if not c then return false, "Commande inconnue : " .. a[1] .. ". Tape help." end
			pushLog(("/%s — %s"):format(c.usage or c.name, c.desc), "info")
			if c.aliases and #c.aliases > 0 then pushLog("Alias : " .. table.concat(c.aliases, ", "), "dim") end
			return true, nil
		end
		pushLog(("COMMANDES DISPONIBLES (%d) — tape help <commande> pour le détail"):format(#cmdList), "info")
		for _, c in ipairs(cmdList) do pushLog(("%-32s %s"):format("/" .. (c.usage or c.name), c.desc), "list") end
		return true, nil
	end },
	{ name = "clear", aliases = { "cls", "effacer" }, usage = "clear", desc = "Efface la console.", run = function() clearLog(); return true, nil end },
	{ name = "echo", aliases = { "dis" }, usage = "echo <texte>", desc = "Affiche un texte dans la console.", run = function(a)
		local t = table.concat(a, " "); if t == "" then return false, "Utilise : echo <texte>" end; return true, t
	end },
	numCmd("speed", { "ws", "vitesse" }, "la vitesse", "Règle la vitesse de marche (0 à 500).", applySpeed),
	numCmd("jump", { "jp", "saut" }, "le saut", "Règle la puissance de saut (0 à 800).", applyJump),
	numCmd("fov", {}, "le FOV", "Règle le champ de vision (30 à 120).", applyFov),
	numCmd("gravity", { "grav", "gravite" }, "la gravité", "Règle la gravité (0 à 500).", applyGravity),
	numCmd("time", { "heure" }, "l'heure", "Règle l'heure de 0 à 24 (ex : 18.5).", applyTime),
	numCmd("fog", { "brouillard" }, "le brouillard", "Règle la distance du brouillard (30 à 5000).", applyFog),
	boolCmd("fullbright", { "fb", "lumiere" }, "fullbright", applyFullbright, "Active ou coupe le fullbright.", "Monde"),
	boolCmd("fly", { "vol" }, "fly", applyFly, "Active ou coupe le vol (WASD + Espace/Ctrl).", "Joueur"),
	boolCmd("noclip", { "nc" }, "noclip", applyNoclip, "Active ou coupe le noclip.", "Joueur"),
	boolCmd("infjump", { "ij", "sautinfini" }, "infJump", applyInfJump, "Active ou coupe le saut infini.", "Joueur"),
	boolCmd("ghost", { "invisible", "fantome" }, "ghost", applyGhost, "Mode fantôme local.", "Joueur"),
	boolCmd("silentaim", { "silent", "aimbot", "si" }, "silentAim", Aim.toggle, "Active ou coupe le Silent Aim (visée redirigée vers la cible la plus proche).", "Joueur"),
	boolCmd("wallbang", { "traversemurs", "tirermurs", "shootwalls" }, "wallbang", applyWallbang, "Tire à travers les murs vers les joueurs tant qu'une arme est équipée (Xeno).", "Joueur"),
	numCmd("aimfov", { "silentfov", "aimcone" }, "le cône de visée", "Règle le cône de visée du Silent Aim (10 à 180°).", Aim.setFov),
	numCmd("aimrange", { "silentrange", "aimdist" }, "la portée", "Règle la portée du Silent Aim (30 à 2000 studs).", Aim.setRange),
	boolCmd("aimhead", { "aimtete" }, "silentAimHead", Aim.toggleHead, "Silent Aim : viser la tête (on) ou le torse (off).", "Joueur"),
	boolCmd("aimhold", { "aimseulement", "aimclic" }, "silentAimHold", Aim.toggleHold, "Silent Aim : actif seulement pendant un clic maintenu (on) ou en permanence (off).", "Joueur"),
	{ name = "snow", aliases = { "neige" }, usage = "snow <0-3>", desc = "Intensité de la neige : 0 arrêt, 1 doux, 2 fort, 3 blizzard.", run = function(a)
		local v = string.lower(a[1] or "")
		local map = { ["0"] = 0, ["1"] = 1, ["2"] = 2, ["3"] = 3, off = 0, arrete = 0, arret = 0, doux = 1, fort = 2, blizzard = 3 }
		if map[v] == nil then return false, "Utilise : snow 0|1|2|3 (ou off, doux, fort, blizzard)" end
		local ok, msg = applySnow(map[v]); refreshUI(); return ok, msg
	end },
	boolCmd("music", { "musique" }, "music", applyMusic, "Active ou coupe la musique de Noël.", "Noël"),
	boolCmd("trail", { "trace", "trainee" }, "trail", applyTrail, "Active ou coupe la traînée néon.", "Noël"),
	boolCmd("aura", {}, "aura", applyAura, "Active ou coupe l'aura de Noël.", "Noël"),
	{ name = "fireworks", aliases = { "feux", "fusee" }, usage = "fireworks [1-12]", desc = "Lance des feux d'artifice néon (6 par défaut).", run = function(a)
		local n = 6
		if a[1] then n = parseNum(a[1]); if not n then return false, "Utilise : fireworks [nombre de 1 à 12]" end end
		local ok, msg = spawnFireworks(n); return ok, msg
	end },
	{ name = "gift", aliases = { "cadeau" }, usage = "gift", desc = "Fait apparaître un cadeau de Noël néon devant toi.", run = function() return spawnGift() end },
	{ name = "christmas", aliases = { "noel", "ambiance" }, usage = "christmas", desc = "Active l'ambiance complète de Noël.", run = function()
		local ok, msg = applyChristmas(); refreshUI(); return ok, msg
	end },
	{ name = "tp", aliases = { "teleport" }, usage = "tp <x> <y> <z> | tp <joueur>", desc = "Téléporte aux coordonnées données ou juste derrière un joueur.", run = function(a)
		if a[1] and a[2] == nil and tonumber(a[1]) == nil then
			local pl, err = findPlayer(a[1])
			if not pl then return false, err end
			if pl == player then return false, "C'est déjà toi ! Utilise tp <x> <y> <z> pour te déplacer." end
			stopFollow()
			return teleportNearPlayer(pl)
		end
		stopFollow()
		return teleportTo(a[1], a[2], a[3])
	end },
	{ name = "tpto", aliases = { "tpj", "tpjoueur", "goto", "aller", "tpplayer" }, usage = "tpto <joueur>", desc = "Téléporte ton personnage juste derrière le joueur indiqué.", run = function(a)
		local pl, err = findPlayer(a[1])
		if not pl then return false, err end
		if pl == player then return false, "C'est déjà toi ! Utilise tpto <autre joueur>." end
		stopFollow()
		return teleportNearPlayer(pl)
	end },
	{ name = "follow", aliases = { "suivre", "suis" }, usage = "follow <joueur> | follow off", desc = "Te téléporte en continu 4 studs derrière un joueur (follow off pour arrêter).", run = function(a)
		local arg = string.lower(a[1] or "")
		if arg == "off" or arg == "stop" or arg == "arreter" or arg == "arret" then return stopFollow() end
		if arg == "" then
			if followTarget then return true, "Suivi en cours : " .. followTarget.Name .. " (follow off pour arrêter)." end
			return false, "Utilise : follow <joueur> ou follow off"
		end
		local pl, err = findPlayer(a[1])
		if not pl then return false, err end
		if pl == player then return false, "Impossible de te suivre toi-même." end
		return startFollow(pl)
	end },
	{ name = "tpspawn", aliases = { "spawn" }, usage = "tpspawn", desc = "Téléporte au SpawnLocation le plus proche trouvé.", run = function() return teleportSpawn() end },
	{ name = "heal", aliases = { "soigner" }, usage = "heal", desc = "Restaure la santé de ton personnage.", run = function() return healPlayer() end },
	{ name = "reset", aliases = { "respawn", "reinit" }, usage = "reset", desc = "Réinitialise ton personnage (respawn).", run = function() return resetCharacter() end },
	{ name = "fling", aliases = { "projeter", "envoyer" }, usage = "fling [joueur|all|moi] [puissance]", desc = "Projette un joueur, tous les autres (all) ou toi-même (moi).", run = function(a)
		stopFollow()
		local targetArg = string.lower(a[1] or "moi")
		local powerArg = a[2]
		if a[1] and tonumber(a[1]) and not a[2] then targetArg = "moi"; powerArg = a[1] end
		if targetArg == "all" or targetArg == "tous" or targetArg == "allplayers" then
			local power = parseFlingPower(powerArg)
			if not power then return false, "Puissance invalide (nombre entre 100 et 100000)." end
			return flingAllPlayers(power)
		end
		local pl, power = nil, 2500
		if targetArg == "moi" or targetArg == "me" or targetArg == "self" then
			pl = player
		else
			local err
			pl, err = findPlayer(a[1])
			if not pl then return false, err end
		end
		if powerArg ~= nil then
			power = parseFlingPower(powerArg)
			if not power then return false, "Puissance invalide (nombre entre 100 et 100000)." end
		end
		return flingOne(pl, power)
	end },
	{ name = "flingall", aliases = { "flingtous", "projetertous" }, usage = "flingall [puissance]", desc = "Projette tous les autres joueurs (serveur si installé, sinon collision côté client).", run = function(a)
		stopFollow()
		local power = parseFlingPower(a[1])
		if not power then return false, "Puissance invalide (nombre entre 100 et 100000)." end
		return flingAllPlayers(power)
	end },
	{ name = "pos", aliases = { "coords", "position" }, usage = "pos", desc = "Affiche ta position actuelle.", run = function()
		local hrp = getHRP(); if not hrp then return false, "Personnage introuvable." end
		local p = hrp.Position; return true, ("Position : %.1f, %.1f, %.1f"):format(p.X, p.Y, p.Z)
	end },
	{ name = "dist", aliases = { "distance" }, usage = "dist <joueur>", desc = "Affiche la distance en studs jusqu'au joueur indiqué.", run = function(a)
		local pl, err = findPlayer(a[1])
		if not pl then return false, err end
		local myHrp, thrp = getHRP(), playerHRP(pl)
		if not (myHrp and thrp) then return false, "Personnage introuvable (le tien ou celui du joueur)." end
		return true, ("Distance jusqu'à %s : %.1f studs."):format(pl.Name, (thrp.Position - myHrp.Position).Magnitude)
	end },
	{ name = "players", aliases = { "joueurs", "who", "listejoueurs" }, usage = "players", desc = "Liste les joueurs du serveur et leur distance.", run = function()
		local myHrp = getHRP()
		local count = 0
		for _, pl in ipairs(Players:GetPlayers()) do
			count += 1
			local thrp = playerHRP(pl)
			local distStr = "distance inconnue"
			if myHrp and thrp then distStr = ("%.0f studs"):format((thrp.Position - myHrp.Position).Magnitude) end
			local label = pl.Name
			if pl.DisplayName and pl.DisplayName ~= "" and pl.DisplayName ~= pl.Name then label = pl.DisplayName .. " (@" .. pl.Name .. ")" end
			if pl == player then label ..= " — toi" end
			pushLog(("%s — %s"):format(label, distStr), "list")
		end
		return true, ("%d joueur(s) connecté(s)."):format(count)
	end },
	{ name = "whoami", aliases = { "moi", "compte" }, usage = "whoami", desc = "Affiche ton compte, ton rôle et ta clé.", run = function()
		local acc = session.current
		if not acc then return false, "Aucun compte connecté." end
		return true, ("Compte : %s | Rôle : %s | Clé : %s"):format(acc.username, acc.role or "Membre", acc.key and (acc.key .. " (" .. (acc.tier or "") .. ")") or "aucune")
	end },
	{ name = "key", aliases = { "cle" }, usage = "key", desc = "Affiche la clé active et son palier.", run = function()
		local acc = session.current
		if acc and acc.key then return true, ("Clé active : %s | Palier : %s"):format(acc.key, acc.tier or "Membre") end
		return true, "Aucune clé enregistrée sur ce compte."
	end },
	{ name = "logout", aliases = { "deconnexion", "deco" }, usage = "logout", desc = "Te déconnecte et revient à l'écran de connexion.", run = function() doLogout(); return true, nil end },
	{ name = "hide", aliases = { "minimize", "reduire" }, usage = "hide", desc = "Réduit le panneau en flocon flottant.", run = function()
		minimizePanel(); return true, "Panneau réduit : clique sur le flocon en bas à droite pour le rouvrir."
	end },
	{ name = "resetall", aliases = { "resetui", "resetreglages" }, usage = "resetall", desc = "Réinitialise tous les effets et réglages.", run = function()
		local ok, msg = resetAllEffects(); refreshUI(); return ok, msg
	end },
	{ name = "ping", aliases = {}, usage = "ping", desc = "Affiche ta latence réseau.", run = function()
		local ms = 0; pcall(function() ms = math.floor(player:GetNetworkPing() * 1000 + 0.5) end)
		return true, ("Ping : %d ms"):format(ms)
	end },
}
cmdLookup = {}
for _, c in ipairs(cmdList) do
	cmdLookup[string.lower(c.name)] = c
	for _, al in ipairs(c.aliases or {}) do cmdLookup[string.lower(al)] = c end
end

runCommand = function(text)
	text = string.gsub(text or "", "^%s+", ""); text = string.gsub(text, "%s+$", "")
	text = string.gsub(text, "^[:/]", "")
	if text == "" then return end
	pushLog(text, "cmd")
	local words = {}
	for w in string.gmatch(text, "%S+") do table.insert(words, w) end
	local name = string.lower(table.remove(words, 1) or "")
	local c = cmdLookup[name]
	if not c then pushLog("Commande inconnue : " .. name .. ". Tape help pour voir la liste.", "err"); return end
	local okCall, ok, msg = pcall(c.run, words)
	if not okCall then
		pushLog("Erreur d'exécution : " .. tostring(ok), "err")
	elseif ok == false then
		pushLog(msg or "Erreur.", "err")
	elseif msg ~= nil then
		pushLog(msg, "ok")
	end
end

--==============================================================
--  DÉMARRAGE
--==============================================================
applySnow(State.snow)
refreshUI()
showLoginScreen()
pushLog("Bienvenue dans la Neon Christmas Console !", "info")
pushLog(("Tape help pour afficher les %d commandes disponibles. ❄"):format(#cmdList), "dim")



