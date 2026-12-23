--!nonstrict
--==============================================================
--  NEON FLING + RÔLES — Script autonome (Xeno / LocalScript Studio)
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

--========================= FLING CÔTÉ CLIENT (SkidFling) =========================
local function clientFling(pl)
	local myHrp = getHRP()
	local tchar = pl and pl.Character
	local thrp = tchar and (tchar:FindFirstChild("HumanoidRootPart") or tchar:FindFirstChild("Head"))
	if not (myHrp and thrp) then return false end
	local myChar = myHrp.Parent
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
	local oldPos = myHrp.CFrame
	local wasAnchored = myHrp.Anchored
	local tHead = tchar:FindFirstChild("Head")
	local partName = "HumanoidRootPart"
	if tHead and (thrp.Position - tHead.Position).Magnitude > 5 then partName = "Head" end
	local oldBv = myHrp:FindFirstChild("NCP_FlingVel")
	if oldBv then pcall(function() oldBv:Destroy() end) end
	local bv = Instance.new("BodyVelocity")
	bv.Name = "NCP_FlingVel"
	bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
	bv.Velocity = Vector3.new(9e8, 9e8, 9e8)
	bv.Parent = myHrp
	Debris:AddItem(bv, 8)
	if myHum then pcall(function() myHum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end) end
	local function targetPart()
		return tchar:FindFirstChild(partName) or tchar:FindFirstChild("HumanoidRootPart") or tchar:FindFirstChild("Head")
	end
	local function hop(ox, oy, oz, pitch, mode)
		local part = targetPart()
		local m = getHRP()
		if not (part and m) or m ~= myHrp then return false end
		local off = Vector3.new(ox, oy, oz)
		local md = (myHum and myHum.MoveDirection) or Vector3.zero
		local tv = part.Velocity.Magnitude
		if mode == 1 then
			off += md * (tv / 1.25)
		elseif mode == 2 then
			off += md * (tv / 98.25)
		elseif mode == 3 then
			off += md
		elseif mode == 4 then
			off += Vector3.new(0, 0, tv / 1.25)
		elseif mode == 5 then
			off += Vector3.new(0, 0, -tv / 1.25)
		end
		local cf = CFrame.new(part.Position) * CFrame.new(off.X, off.Y, off.Z) * CFrame.Angles(math.rad(pitch), 0, 0)
		local ok = pcall(function() m.CFrame = cf end)
		if not ok then return false end
		pcall(function() myChar:SetPrimaryPartCFrame(cf) end)
		pcall(function()
			m.Velocity = Vector3.new(9e7, 9e7 * 10, 9e7)
			m.AssemblyLinearVelocity = Vector3.new(9e7, 9e7 * 10, 9e7)
			m.RotVelocity = Vector3.new(9e8, 9e8, 9e8)
			m.AssemblyAngularVelocity = Vector3.new(9e8, 9e8, 9e8)
		end)
		task.wait()
		return true
	end
	local ws = (myHum and myHum.WalkSpeed) or 16
	local hops = {
		{ 0, 1.5, 0, nil, 2 }, { 0, -1.5, 0, nil, 2 }, { 70.25, 0, -70.25, nil, 1 },
		{ 0, 1.5, 0, nil, 3 }, { 0, -1.5, 0, nil, 3 }, { 70.25, 0, -70.25, nil, 1 },
		{ 110.25, -1.5, 110.25, nil, 1 }, { 110.25, -1.5, 110.25, nil, 1 },
		{ 0, 1.5, 0, nil, 3 }, { 0, -1.5, 0, nil, 3 },
		{ 0, 1.5, ws, 90, 0 }, { -110.25, -1.5, 110.25, nil, 1 },
		{ 0, -1.5, -ws, 0, 0 }, { 0, 1.5, ws, 90, 0 },
		{ 0, 1.5, 0, 90, 4 }, { 0, -1.5, 0, 0, 5 }, { 0, 1.5, 0, 90, 4 },
		{ 0, -1.5, 0, 90, 0 }, { 0, -1.5, 0, 0, 0 }, { 0, -1.5, 0, -90, 0 },
		{ 0, -1.5, 0, 0, 0 }, { 0, 1.5, 0, nil, 1 }, { 0, -1.5, 0, nil, 1 },
		{ 20.25, 1.5, -20.25, nil, 1 }, { -20.25, -1.5, 20.25, nil, 1 },
		{ 0, -1.5, 0, nil, 1 }, { 16.25, 1.5, -15.25, nil, 1 }, { -32.25, -1.5, 32.25, nil, 1 },
	}
	local t0 = tick()
	local angle = 0.3
	local rounds = 0
	pcall(function()
		repeat
			rounds += 1
			angle += 100
			local ok = true
			for _, h in ipairs(hops) do
				if not hop(h[1], h[2], h[3], h[4] or angle, h[5]) then
					ok = false
					break
				end
			end
			if not ok then break end
			if myHum and myHum.Health <= 0 then break end
			local cur = targetPart()
			if not cur then break end
			if rounds >= 1 and cur.Velocity.Magnitude > 5000 then break end
			if tick() - t0 > 1.1 then break end
		until false
	end)
	pcall(function() bv:Destroy() end)
	if myHum then pcall(function() myHum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end) end
	-- Retour à la position d'origine, ancré un court instant pour ne pas être projeté aussi.
	local function restore()
		local m = getHRP()
		if not m or m ~= myHrp then return end
		pcall(function()
			m.Anchored = true
			m:SetAttribute("NCP_FlingHold", true)
		end)
		local t1 = tick()
		repeat
			m = getHRP()
			if not m or m ~= myHrp then break end
			pcall(function()
				m.CFrame = oldPos * CFrame.new(0, 0.5, 0)
				m.AssemblyLinearVelocity = Vector3.zero
				m.AssemblyAngularVelocity = Vector3.zero
				m.Velocity = Vector3.zero
				m.RotVelocity = Vector3.zero
			end)
			if myChar then
				pcall(function()
					for _, p in ipairs(myChar:GetChildren()) do
						if p:IsA("BasePart") then
							p.AssemblyLinearVelocity = Vector3.zero
							p.AssemblyAngularVelocity = Vector3.zero
							p.Velocity = Vector3.zero
							p.RotVelocity = Vector3.zero
						end
					end
				end)
			end
			if myHum and myHum.Parent then
				pcall(function()
					myHum.PlatformStand = false
					myHum:ChangeState(Enum.HumanoidStateType.GettingUp)
				end)
			end
			task.wait()
		until tick() - t1 > 0.22
		m = getHRP()
		if m and m == myHrp then
			pcall(function()
				m.Anchored = wasAnchored
				m:SetAttribute("NCP_FlingHold", nil)
			end)
		end
	end
	pcall(restore)
	if myHrp and myHrp.Parent then
		pcall(function()
			if myHrp.Anchored ~= wasAnchored then myHrp.Anchored = wasAnchored end
			myHrp:SetAttribute("NCP_FlingHold", nil)
		end)
	end
	return true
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
	local ok, res = pcall(function() return clientFling(target) end)
	if not ok then
		warn("[NeonFling] " .. tostring(res))
		setStatus("Erreur pendant le fling", 1.5)
	elseif not res then
		setStatus("Cible introuvable ou personnage absent", 1.5)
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
