--!nonstrict
--==============================================================
--  NEON ANTI KATANA - Script autonome (Xeno / LocalScript Studio)
--  v1.0 - Un seul bouton, sans menu ni clé, pensé pour Rivals :
--    - Détecte les joueurs qui tiennent une Katana et te font face.
--    - Anti-Deflect : coupe ton arme tant qu'une Katana est proche
--      (la remet dès que la zone est sûre) pour ne pas te faire
--      renvoyer tes propres balles.
--    - Esquive auto : si la Katana frappe à courte portée, tu bondis
--      sur le côté au lieu de rester dans l'hitbox.
--    - Surlignage rouge à travers les murs du porteur de Katana.
--  À utiliser uniquement sur ton propre serveur / jeu.
--==============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local RADIUS = 28      -- distance où l'anti-deflect s'active
local SWING_RANGE = 12 -- distance où un coup de katana est esquivé
local SWING_OFFSET = 10 -- studs de bond latéral

local function getHRP()
	local ch = player.Character
	return ch and ch:FindFirstChild("HumanoidRootPart")
end
local function getHum()
	local ch = player.Character
	return ch and ch:FindFirstChildOfClass("Humanoid")
end

--==============================================================
--  ÉTAT PARTAGÉ ENTRE EXÉCUTIONS (nettoyage du run précédent)
--==============================================================
local genv = (typeof(getgenv) == "function" and getgenv()) or _G
if type(genv.__NAK_Cleanup) == "function" then
	pcall(genv.__NAK_Cleanup)
	genv.__NAK_Cleanup = nil
end
local shared = genv.__NAK_State
if type(shared) ~= "table" then
	shared = { enabled = false }
	genv.__NAK_State = shared
end
shared.enabled = false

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

pcall(function()
	local parent = uiParent()
	local old = parent:FindFirstChild("NeonAntiKatana")
	if old then old:Destroy() end
end)

--==============================================================
--  DÉTECTION KATANA + SURBRILLANCE À TRAVERS LES MURS
--==============================================================
local HL_NAME = "NAK_Highlight"
local function katanaOf(pl)
	local ch = pl.Character
	if not ch then return nil end
	for _, tool in ipairs(ch:GetChildren()) do
		if tool:IsA("Tool") and string.find(string.lower(tool.Name), "katana", 1, true) then return tool end
	end
	return nil
end

-- Renvoie la Katana la plus proche qui te fait face : { Player, Tool, Root, Dist }
local function nearestThreat()
	local hrp = getHRP()
	if not hrp then return nil end
	local best, bestDist = nil, nil
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player then
			local ch = pl.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local thrp = ch and ch:FindFirstChild("HumanoidRootPart")
			local tool = katanaOf(pl)
			if hum and hum.Health > 0 and thrp and tool then
				local delta = hrp.Position - thrp.Position
				local dist = delta.Magnitude
				-- Deflect : la Katana doit te faire face pour renvoyer tes balles.
				local facing = dist < 1 or thrp.CFrame.LookVector:Dot(delta.Unit) > 0.05
				if facing and dist <= RADIUS and (not bestDist or dist < bestDist) then
					best = { Player = pl, Tool = tool, Root = thrp, Dist = dist }
					bestDist = dist
				end
			end
		end
	end
	return best
end

local highlighted
local function setThreatHighlight(pl)
	local ch = pl and pl.Character
	if highlighted == pl and (not pl or (ch and ch:FindFirstChild(HL_NAME))) then return end
	highlighted = pl
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		if c then
			local hl = c:FindFirstChild(HL_NAME)
			if pl and p == pl then
				if not hl then
					hl = Instance.new("Highlight")
					hl.Name = HL_NAME
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.FillColor = Color3.fromRGB(255, 84, 104)
					hl.OutlineColor = Color3.fromRGB(255, 214, 102)
					hl.FillTransparency = 0.7
					hl.Parent = c
				end
			elseif hl then
				hl:Destroy()
			end
		end
	end
end

--==============================================================
--  ANTI-DEFLECT : coupe ton arme tant que la Katana est proche
--==============================================================
local savedTool
local function antiDeflect(threat)
	local hum = getHum()
	if threat then
		if not savedTool and hum then
			local tool = hum:FindFirstChildOfClass("Tool")
			if tool then
				savedTool = tool
				pcall(function() hum:UnequipTools() end)
			end
		end
	elseif savedTool then
		local tool = savedTool
		savedTool = nil
		if tool.Parent then
			pcall(function() getHum():EquipTool(tool) end)
		end
	end
end

--==============================================================
--  ESQUIVE AUTO quand la Katana frappe à courte portée
--==============================================================
local watchedTool, watchConn, lastDodge = nil, nil, 0
local function dodge(threat)
	local hrp = getHRP()
	if not (hrp and threat and threat.Root.Parent) then return end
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
end
local function watchTool(tool)
	if watchedTool == tool then return end
	if watchConn then watchConn:Disconnect(); watchConn = nil end
	watchedTool = tool
	if tool then
		watchConn = tool.Activated:Connect(function()
			if not shared.enabled then return end
			if os.clock() - lastDodge < 0.45 then return end
			local threat = nearestThreat()
			if threat and threat.Dist <= SWING_RANGE then
				lastDodge = os.clock()
				dodge(threat)
			end
		end)
	end
end

--==============================================================
--  INTERFACE : UN SEUL BOUTON DÉPLAÇABLE
--==============================================================
local gui = Instance.new("ScreenGui")
gui.Name = "NeonAntiKatana"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 90
gui.Parent = uiParent()

local btn = Instance.new("TextButton")
btn.Name = "Toggle"
btn.Size = UDim2.fromOffset(164, 54)
btn.Position = UDim2.new(1, -184, 0.5, 74)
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
title.Text = "🛡 ANTI KATANA"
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

local lastThreatName, lastThreatDist
local function updateButton()
	if not btn.Parent then return end
	if shared.enabled then
		btn.BackgroundColor3 = Color3.fromRGB(32, 8, 18)
		stroke.Color = Color3.fromRGB(255, 84, 104)
		title.TextColor3 = Color3.fromRGB(255, 120, 140)
		if lastThreatName then
			title.Text = "🛡 ANTI KATANA · MENACE"
			sub.Text = ("%s · %d studs · arme rangée"):format(lastThreatName, math.floor((lastThreatDist or 0) + 0.5))
			sub.TextColor3 = Color3.fromRGB(255, 120, 140)
		else
			title.Text = "🛡 ANTI KATANA · ON"
			sub.Text = "Aucune Katana à proximité"
			sub.TextColor3 = Color3.fromRGB(72, 255, 170)
		end
	else
		btn.BackgroundColor3 = Color3.fromRGB(8, 22, 48)
		stroke.Color = Color3.fromRGB(103, 232, 255)
		title.TextColor3 = Color3.fromRGB(238, 250, 255)
		title.Text = "🛡 ANTI KATANA"
		sub.Text = "OFF · clique pour activer"
		sub.TextColor3 = Color3.fromRGB(150, 186, 220)
	end
end

local function setEnabled(on)
	shared.enabled = on and true or false
	if not on then
		antiDeflect(nil)
		watchTool(nil)
		setThreatHighlight(nil)
		lastThreatName, lastThreatDist = nil, nil
	end
	updateButton()
end

-- Clic = activer / couper ; glisser = déplacer le bouton.
local dragging, dragStart, startPos, moved = false, nil, nil, false
btn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging, moved = true, false
		dragStart = input.Position
		startPos = btn.Position
	end
end)
btn.InputEnded:Connect(function(input)
	if not dragging then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if not moved then setEnabled(not shared.enabled) end
		dragging = false
	end
end)
local dragConn = UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		if math.abs(delta.X) + math.abs(delta.Y) > 6 then moved = true end
		btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)

--==============================================================
--  BOUCLE : menace, anti-deflect, esquive, surbrillance
--==============================================================
local hbConn = RunService.Heartbeat:Connect(function()
	if not shared.enabled then return end
	local threat = nearestThreat()
	if threat then
		lastThreatName, lastThreatDist = threat.Player.Name, threat.Dist
	else
		lastThreatName, lastThreatDist = nil, nil
	end
	setThreatHighlight(threat and threat.Player or nil)
	watchTool(threat and threat.Tool or nil)
	antiDeflect(threat)
	updateButton()
end)

local function cleanup()
	pcall(function() hbConn:Disconnect() end)
	pcall(function() dragConn:Disconnect() end)
	pcall(function() if watchConn then watchConn:Disconnect() end end)
	pcall(function() antiDeflect(nil) end)
	pcall(function() setThreatHighlight(nil) end)
	pcall(function() gui:Destroy() end)
end
genv.__NAK_Cleanup = cleanup
updateButton()
