--!nonstrict
--==============================================================
--  STEAL A GEM — BRAINROT SPAWNER (Xeno / exécuteur)
--  Colle ce script dans Xeno et exécute-le en jeu.
--  Un bouton 🧠 apparaît en bas à gauche → panneau de spawn.
--
--  ⚠ À utiliser uniquement sur ton propre jeu.
--
--  COMMENT ÇA MARCHE :
--  • Le panneau lit les brainrots du jeu (ReplicatedStorage.Datas.Animals).
--  • Chaque clic sur SPAWN passe par le spawner « spawnroadbrainrot » :
--    la RemoteEvent du jeu (détectée automatiquement : SpawnRoadBrainrot,
--    spawnroadbrainrot, sinon SpawnRoadAnimalRequest de RoadAnimalSpawnerServer)
--    appelle la fonction serveur spawnroadbrainrotServer.
--    Le brainrot apparaît donc SUR LE TAPIS / LA ROUTE, pour TOUS les
--    joueurs (le serveur diffuse même le spawn aux autres serveurs via
--    MessagingService).
--  • File d'attente du spawner : ~1 apparition toutes les 3 s, max ~50
--    sur la route. Les demandes en trop attendent leur tour.
--  • Relancer le script dans Xeno remplace proprement l'ancien.
--==============================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

-- Compatibilité Xeno / exécuteurs : interface dans gethui() ou CoreGui si possible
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
	if pcall(function() cg:FindFirstChild("Chat") end) then return cg end
	return nil
end
local guiParent = getHiddenUi() or getCoreGui() or player:WaitForChild("PlayerGui")

-- Nettoyage d'une exécution précédente
do
	local prev = ENV and rawget(ENV, "StealAGemBrainrotSpawner")
	if type(prev) == "table" and type(prev.Destroy) == "function" then
		pcall(prev.Destroy)
	end
	if ENV then rawset(ENV, "StealAGemBrainrotSpawner", nil) end
end

--==============================================================
--  CONFIG
--==============================================================
local CONFIG = {
	GuiName = "StealAGemBrainrotSpawner",
	-- Noms testés dans l'ordre pour trouver la RemoteEvent du spawner
	RemoteCandidates = {
		"SpawnRoadBrainrot",
		"spawnroadbrainrot",
		"SpawnRoadBrainrotRequest",
		"SpawnRoadAnimalRequest",
		"SpawnRoadAnimal",
	},
	AnimalsPath = { "Datas", "Animals" },
	MutationsPath = { "Datas", "Mutations" },
	QtyMin = 1,
	QtyMax = 25,
	FireDelay = 0.05,   -- petit délai entre plusieurs demandes
	ToastDuration = 3.2,
}

local C = {
	bg = Color3.fromRGB(15, 13, 27),
	bg2 = Color3.fromRGB(24, 21, 42),
	card = Color3.fromRGB(33, 29, 56),
	stroke = Color3.fromRGB(74, 64, 120),
	text = Color3.fromRGB(246, 244, 255),
	muted = Color3.fromRGB(168, 162, 205),
	gold = Color3.fromRGB(255, 196, 54),
	orange = Color3.fromRGB(255, 128, 48),
	green = Color3.fromRGB(76, 224, 138),
	red = Color3.fromRGB(255, 92, 104),
	dark = Color3.fromRGB(20, 17, 36),
}

local RARITY = {
	Common = { Color = Color3.fromRGB(170, 176, 196), Order = 1, Label = "COMMON" },
	Rare = { Color = Color3.fromRGB(72, 156, 255), Order = 2, Label = "RARE" },
	Epic = { Color = Color3.fromRGB(182, 98, 255), Order = 3, Label = "EPIC" },
	Legendary = { Color = Color3.fromRGB(255, 176, 42), Order = 4, Label = "LEGENDARY" },
	Mythic = { Color = Color3.fromRGB(255, 72, 92), Order = 5, Label = "MYTHIC" },
	Secret = { Color = Color3.fromRGB(0, 236, 212), Order = 6, Label = "SECRET" },
	["Brainrot God"] = { Color = Color3.fromRGB(255, 224, 88), Order = 7, Label = "BRAINROT GOD" },
}

local function rarityInfo(name)
	local r = RARITY[name]
	if r then return r end
	return { Color = Color3.fromRGB(170, 176, 196), Order = 0, Label = string.upper(tostring(name or "?")) }
end

local function shortNum(n)
	n = tonumber(n) or 0
	if n >= 1e9 then return string.format("%.1fB", n / 1e9) end
	if n >= 1e6 then return string.format("%.1fM", n / 1e6) end
	if n >= 1e3 then return string.format("%.1fK", n / 1e3) end
	return tostring(math.floor(n))
end

--==============================================================
--  DONNÉES DU JEU (brainrots + mutations + remote de spawn)
--==============================================================
local function requireAt(path)
	local node = ReplicatedStorage
	for _, n in ipairs(path) do
		local child = node:FindFirstChild(n) or node:WaitForChild(n, 3)
		if not child then return nil end
		node = child
	end
	local ok, res = pcall(require, node)
	if ok and type(res) == "table" then return res end
	return nil
end

local Animals = requireAt(CONFIG.AnimalsPath)
local Mutations = requireAt(CONFIG.MutationsPath)

-- Recherche de la RemoteEvent du spawner (spawnroadbrainrot)
local function isSpawnRemote(inst)
	return inst:IsA("RemoteEvent") or inst:IsA("RemoteFunction") or inst:IsA("UnreliableRemoteEvent")
end

local function findSpawnRemote()
	-- 1) noms connus, dans l'ordre de priorité
	for _, name in ipairs(CONFIG.RemoteCandidates) do
		local r = ReplicatedStorage:FindFirstChild(name, true)
		if r and isSpawnRemote(r) then return r end
	end
	-- 2) recherche large : tout remote dont le nom contient "spawnroad"
	--    (ou "spawn" + "brainrot"), priorité à ceux avec "brainrot"
	local best, bestScore = nil, -1
	for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
		if isSpawnRemote(d) then
			local n = string.lower(d.Name)
			local isRoad = string.find(n, "spawnroad", 1, true) ~= nil
			local isBrain = string.find(n, "brainrot", 1, true) ~= nil
			if isRoad or (isBrain and string.find(n, "spawn", 1, true)) then
				local score = (isBrain and 4 or 0) + (isRoad and 2 or 0) + (d:IsA("RemoteEvent") and 1 or 0)
				if score > bestScore then
					best, bestScore = d, score
				end
			end
		end
	end
	return best
end

local remote = nil
do
	local deadline = os.clock() + 5
	while not remote and os.clock() < deadline do
		remote = findSpawnRemote()
		if not remote then task.wait(0.15) end
	end
end

-- Normalisation pour la recherche (accents / majuscules ignorés)
local ACCENTS = {
	["à"] = "a", ["â"] = "a", ["ä"] = "a",
	["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
	["î"] = "i", ["ï"] = "i", ["ì"] = "i", ["í"] = "i",
	["ô"] = "o", ["ö"] = "o",
	["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ú"] = "u",
	["ç"] = "c", ["ñ"] = "n",
}
local function norm(s)
	s = string.lower(s or "")
	for from, to in pairs(ACCENTS) do
		s = string.gsub(s, from, to)
	end
	return s
end

-- Liste des brainrots : lue depuis le jeu, avec liste de secours si besoin
local LIST = {}
if Animals then
	for key, data in pairs(Animals) do
		if type(data) == "table" then
			local name = tostring(data.DisplayName or key)
			LIST[#LIST + 1] = {
				Key = tostring(key),
				Name = name,
				Rarity = tostring(data.Rarity or "Common"),
				Income = tonumber(data.Generation or data.Income or 0) or 0,
				Price = tonumber(data.Price or 0) or 0,
				SearchText = norm(name .. " " .. tostring(key)),
			}
		end
	end
end
if #LIST == 0 then
	local FALLBACK = {
		{ "Trippi Troppi", "Rare", 5 },
		{ "Frigo Camelo", "Mythic", 6 },
		{ "Boneca Ambalabu", "Rare", 7 },
		{ "Bandito Bobritto", "Rare", 8 },
		{ "Trulimero Trulicina", "Epic", 12 },
		{ "Cappuccino Assassino", "Epic", 15 },
		{ "Ballerina Cappuccina", "Legendary", 15 },
		{ "Chimpanzini Bananini", "Legendary", 18 },
		{ "Bombombini Gusini", "Mythic", 20 },
		{ "Glorbo Fruttodrillo", "Legendary", 30 },
		{ "Tralalero Tralala", "Brainrot God", 35 },
		{ "Bombardiro Crocodilo", "Mythic", 40 },
		{ "Los Tungtungtungcitos", "Brainrot God", 45 },
		{ "Brr Brr Patapim", "Epic", 75 },
		{ "La Vacca Saturno Saturnita", "Secret", 90 },
		{ "Lirilì Larilà", "Common", 150 },
	}
	for _, f in ipairs(FALLBACK) do
		LIST[#LIST + 1] = {
			Key = f[1],
			Name = f[1],
			Rarity = f[2],
			Income = f[3],
			Price = 0,
			SearchText = norm(f[1] .. " " .. f[1]),
		}
	end
end
table.sort(LIST, function(a, b)
	local oa, ob = rarityInfo(a.Rarity).Order, rarityInfo(b.Rarity).Order
	if oa ~= ob then return oa > ob end
	if a.Income ~= b.Income then return a.Income > b.Income end
	return a.Name < b.Name
end)

-- Mutations disponibles (Default en premier, puis celles du jeu)
local MUTATIONS = { "Default" }
if Mutations then
	local rest = {}
	for k in pairs(Mutations) do
		if type(k) == "string" and k ~= "Default" then rest[#rest + 1] = k end
	end
	table.sort(rest)
	for _, m in ipairs(rest) do MUTATIONS[#MUTATIONS + 1] = m end
end

--==============================================================
--  ÉTAT & FONCTIONS DE SPAWN (via la RemoteEvent du jeu)
--==============================================================
local state = {
	open = true,
	qty = 1,
	search = "",
	mutationIndex = 1,
	sessionSpawns = 0,
}
local ui = {}
local connections = {}
local destroyed = false
local toastToken = 0

local function toast(msg, color)
	if not ui.toast then return end
	toastToken = toastToken + 1
	local token = toastToken
	ui.toast.Text = msg
	ui.toast.TextColor3 = color or C.text
	ui.toast.Visible = true
	task.delay(CONFIG.ToastDuration, function()
		if destroyed or token ~= toastToken then return end
		if ui.toast then
			ui.toast.Text = ui.defaultFooter or ""
			ui.toast.TextColor3 = C.muted
		end
	end)
end

local function updateBadge()
	if ui.badge then
		ui.badge.Text = tostring(state.sessionSpawns)
		ui.badge.Visible = state.sessionSpawns > 0
	end
	if ui.sessionLbl then
		ui.sessionLbl.Text = "🌍 " .. tostring(state.sessionSpawns) .. " spawn"
	end
end

local function currentMutation()
	return MUTATIONS[state.mutationIndex] or "Default"
end

local function handleServerResult(result)
	if destroyed or type(result) ~= "string" then return end
	local isErr = string.find(result, "❌", 1, true)
		or string.find(result, "Failed", 1, true)
		or string.find(result, "not found", 1, true)
		or string.find(result, "Invalid", 1, true)
	toast("🛰 " .. result, isErr and C.red or C.green)
end

local function invokeSpawn(spec, mut)
	if remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent") then
		remote:FireServer(spec.Key, mut, "")
		return true
	end
	local r = remote:InvokeServer(spec.Key, mut, "")
	if type(r) == "string" then
		handleServerResult(r)
	end
	return true
end

local function fireSpawn(spec, qty, mutation)
	if not remote then
		toast("❌ Remote du spawner (spawnroadbrainrot) introuvable", C.red)
		return false, "no remote"
	end
	qty = math.clamp(math.floor(tonumber(qty) or state.qty or 1), CONFIG.QtyMin, CONFIG.QtyMax)
	local mut = mutation ~= nil and tostring(mutation) or currentMutation()
	if mut == "Default" then mut = "" end
	local sent = 0
	for i = 1, qty do
		local ok = pcall(invokeSpawn, spec, mut)
		if ok then sent = sent + 1 end
		if i < qty then task.wait(CONFIG.FireDelay) end
	end
	if sent > 0 then
		state.sessionSpawns = state.sessionSpawns + sent
		updateBadge()
		local mutTxt = (mut ~= "" and (" [" .. mut .. "]")) or ""
		toast("🌍 " .. spec.Name .. mutTxt .. " x" .. sent .. " → tapis", rarityInfo(spec.Rarity).Color)
	end
	return sent > 0, sent
end

local function spawnMany(spec)
	task.spawn(function()
		fireSpawn(spec, state.qty, nil)
	end)
end

-- Réponse du serveur après chaque demande (RemoteEvent)
if remote and (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then
	table.insert(connections, remote.OnClientEvent:Connect(handleServerResult))
end

--==============================================================
--  INTERFACE
--==============================================================
local function new(class, props, children)
	local inst = Instance.new(class)
	if props then
		for k, v in pairs(props) do
			if k ~= "Parent" then inst[k] = v end
		end
	end
	if children then
		for _, c in ipairs(children) do c.Parent = inst end
	end
	if props and props.Parent then inst.Parent = props.Parent end
	return inst
end

local function corner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end

local function stroke(parent, color, thickness, transparency)
	return new("UIStroke", { Color = color, Thickness = thickness or 1, Transparency = transparency or 0, Parent = parent })
end

local function label(parent, text, size, color, font, props)
	local p = {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		TextColor3 = color,
		Font = font or Enum.Font.Gotham,
		Parent = parent,
	}
	for k, v in pairs(props or {}) do p[k] = v end
	return new("TextLabel", p)
end

local function button(parent, text, props)
	local p = {
		BackgroundColor3 = C.card,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Text = text,
		TextColor3 = C.text,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		Parent = parent,
	}
	local radius = 10
	if props then
		if props.Radius then radius = props.Radius end
		for k, v in pairs(props) do
			if k ~= "Radius" then p[k] = v end
		end
	end
	local b = new("TextButton", p)
	corner(b, radius)
	return b
end

local function contrastText(c)
	local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
	if lum > 0.58 then return Color3.fromRGB(18, 14, 30) end
	return Color3.fromRGB(250, 250, 255)
end

local gui
local refreshList

do
	gui = new("ScreenGui", {
		Name = CONFIG.GuiName,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 75,
		Parent = guiParent,
	})
	ui.gui = gui

	-- Bouton flottant 🧠
	local toggle = new("TextButton", {
		Name = "BrainrotToggle",
		Parent = gui,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 18, 1, -18),
		Size = UDim2.fromOffset(58, 58),
		BackgroundColor3 = C.gold,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Text = "",
		ZIndex = 10,
	})
	corner(toggle, 18)
	stroke(toggle, Color3.fromRGB(255, 238, 190), 1.6, 0.3)
	label(toggle, "🧠", 28, C.dark, Enum.Font.GothamBold, {
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, -1),
	})
	local badge = label(toggle, "0", 11, Color3.fromRGB(255, 255, 255), Enum.Font.GothamBlack, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 6, 0, -6),
		Size = UDim2.fromOffset(26, 18),
		BackgroundTransparency = 0,
		BackgroundColor3 = C.green,
		Visible = false,
	})
	corner(badge, 9)
	stroke(badge, C.bg, 1.5, 0)
	ui.badge = badge

	-- Panneau principal
	local panel = new("Frame", {
		Name = "Panel",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(452, 568),
		BackgroundColor3 = C.bg,
		BorderSizePixel = 0,
		ZIndex = 5,
	})
	ui.panel = panel
	corner(panel, 18)
	stroke(panel, C.stroke, 1.4, 0.2)

	local uiScale = new("UIScale", { Parent = panel, Scale = 1 })
	local camConn = nil
	local function updateScale()
		local cam = Workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local s = math.min(1, math.max(0.55, math.min(vp.X / 500, vp.Y / 620)))
		uiScale.Scale = s
	end
	local function hookCamera()
		if camConn then camConn:Disconnect() end
		camConn = nil
		local cam = Workspace.CurrentCamera
		if cam then
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
		end
		updateScale()
	end
	hookCamera()
	table.insert(connections, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera))
	table.insert(connections, {
		Disconnect = function()
			if camConn then camConn:Disconnect() end
		end,
	})

	-- En-tête
	local header = new("Frame", {
		Name = "Header",
		Parent = panel,
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundTransparency = 1,
		Active = true,
	})
	local logo = new("Frame", {
		Parent = header,
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = C.card,
		BorderSizePixel = 0,
	})
	corner(logo, 11)
	stroke(logo, C.gold, 1.2, 0.55)
	label(logo, "🧠", 20, C.text, Enum.Font.GothamBold, { Size = UDim2.fromScale(1, 1) })

	local title = label(header, "BRAINROT SPAWNER", 18, C.gold, Enum.Font.GothamBlack, {
		Position = UDim2.fromOffset(60, 8),
		Size = UDim2.fromOffset(280, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	new("UIGradient", {
		Color = ColorSequence.new(C.gold, C.orange),
		Rotation = 0,
		Parent = title,
	})
	label(header, "Steal a Gem  •  spawn réel sur le tapis", 11, C.muted, Enum.Font.Gotham, {
		Position = UDim2.fromOffset(60, 30),
		Size = UDim2.fromOffset(310, 16),
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	ui.closeBtn = button(header, "✕", {
		Position = UDim2.new(1, -42, 0, 12),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = C.bg2,
		TextColor3 = C.red,
		TextSize = 15,
		Radius = 10,
	})
	ui.minBtn = button(header, "–", {
		Position = UDim2.new(1, -78, 0, 12),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = C.bg2,
		TextColor3 = C.text,
		TextSize = 18,
		Radius = 10,
	})

	-- Glisser-déposer du panneau via l'en-tête
	do
		local dragging = false
		local dragStart = Vector2.new()
		local startCenter = Vector2.new()
		table.insert(connections, header.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			local tgt = input.Target
			if tgt and tgt ~= header and tgt:IsA("GuiButton") then return end
			dragging = true
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			local absPos, absSize = panel.AbsolutePosition, panel.AbsoluteSize
			startCenter = Vector2.new(absPos.X + absSize.X / 2, absPos.Y + absSize.Y / 2)
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end))
		table.insert(connections, UserInputService.InputChanged:Connect(function(input)
			if not dragging then return end
			if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			local cam = Workspace.CurrentCamera
			local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
			local nx = math.clamp(startCenter.X + (input.Position.X - dragStart.X), 70, vp.X - 70)
			local ny = math.clamp(startCenter.Y + (input.Position.Y - dragStart.Y), 40, vp.Y - 40)
			panel.Position = UDim2.fromOffset(nx, ny)
		end))
	end

	-- Barre d'outils : mutation, quantité, compteur de session
	local toolbar = new("Frame", {
		Name = "Toolbar",
		Parent = panel,
		Position = UDim2.fromOffset(14, 60),
		Size = UDim2.new(1, -28, 0, 32),
		BackgroundTransparency = 1,
	})
	ui.mutBtn = button(toolbar, "✨ Défaut", {
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(146, 32),
		BackgroundColor3 = C.card,
		TextColor3 = C.muted,
		TextSize = 12,
		Radius = 10,
	})
	ui.mutStroke = stroke(ui.mutBtn, C.stroke, 1, 0.45)

	ui.minusBtn = button(toolbar, "−", {
		Position = UDim2.fromOffset(154, 0),
		Size = UDim2.fromOffset(30, 32),
		BackgroundColor3 = C.bg2,
		TextColor3 = C.text,
		TextSize = 18,
		Radius = 9,
	})
	ui.qtyLbl = label(toolbar, "x1", 13, C.gold, Enum.Font.GothamBlack, {
		Position = UDim2.fromOffset(184, 0),
		Size = UDim2.fromOffset(40, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	ui.plusBtn = button(toolbar, "+", {
		Position = UDim2.fromOffset(224, 0),
		Size = UDim2.fromOffset(30, 32),
		BackgroundColor3 = C.bg2,
		TextColor3 = C.text,
		TextSize = 17,
		Radius = 9,
	})
	ui.sessionLbl = label(toolbar, "🌍 0 spawn", 11, C.muted, Enum.Font.GothamBold, {
		Position = UDim2.fromOffset(262, 0),
		Size = UDim2.new(1, -262, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- Barre de recherche
	local searchFrame = new("Frame", {
		Name = "Search",
		Parent = panel,
		Position = UDim2.fromOffset(14, 100),
		Size = UDim2.new(1, -28, 0, 34),
		BackgroundColor3 = C.bg2,
		BorderSizePixel = 0,
	})
	corner(searchFrame, 11)
	stroke(searchFrame, C.stroke, 1, 0.55)
	label(searchFrame, "🔍", 14, C.muted, Enum.Font.Gotham, {
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.fromOffset(24, 34),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local searchBox = new("TextBox", {
		Name = "SearchBox",
		Parent = searchFrame,
		Position = UDim2.fromOffset(36, 0),
		Size = UDim2.new(1, -44, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		PlaceholderText = "Rechercher un brainrot...",
		PlaceholderColor3 = C.muted,
		TextColor3 = C.text,
		TextSize = 14,
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
	})
	ui.searchBox = searchBox

	-- Liste déroulante
	local list = new("ScrollingFrame", {
		Name = "List",
		Parent = panel,
		Position = UDim2.fromOffset(14, 142),
		Size = UDim2.new(1, -28, 0, 372),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.gold,
		ScrollBarImageTransparency = 0.25,
		ClipsDescendants = true,
	})
	ui.list = list
	new("UIPadding", {
		Parent = list,
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 8),
	})
	new("UIListLayout", {
		Parent = list,
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
	})
	ui.empty = label(list, "Aucun brainrot trouvé 😅", 14, C.muted, Enum.Font.Gotham, {
		Size = UDim2.new(1, -10, 0, 70),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		LayoutOrder = 0,
	})

	ui.rows = {}
	local function makeRow(spec, order)
		local rarity = rarityInfo(spec.Rarity)
		local row = new("Frame", {
			Name = "Row_" .. spec.Key,
			Parent = list,
			Size = UDim2.new(1, 0, 0, 58),
			BackgroundColor3 = C.card,
			BorderSizePixel = 0,
			LayoutOrder = order,
		})
		corner(row, 12)
		stroke(row, rarity.Color, 1, 0.7)

		local icon = new("Frame", {
			Parent = row,
			Position = UDim2.fromOffset(8, 9),
			Size = UDim2.fromOffset(40, 40),
			BackgroundColor3 = C.bg2,
			BorderSizePixel = 0,
		})
		corner(icon, 11)
		stroke(icon, rarity.Color, 1, 0.6)
		label(icon, string.upper(string.sub(spec.Name, 1, 2)), 14, rarity.Color, Enum.Font.GothamBlack, {
			Size = UDim2.fromScale(1, 1),
		})

		label(row, spec.Name, 15, C.text, Enum.Font.GothamBold, {
			Position = UDim2.fromOffset(56, 7),
			Size = UDim2.new(1, -148, 0, 21),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local sub = rarity.Label
		if spec.Income > 0 then
			sub = sub .. "  •  +$" .. shortNum(spec.Income) .. "/s"
		end
		label(row, sub, 12, rarity.Color, Enum.Font.GothamBold, {
			Position = UDim2.fromOffset(56, 29),
			Size = UDim2.new(1, -148, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})

		local btn = button(row, "SPAWN", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(76, 36),
			BackgroundColor3 = rarity.Color,
			TextColor3 = contrastText(rarity.Color),
			TextSize = 13,
			Font = Enum.Font.GothamBlack,
			Radius = 10,
		})
		btn.MouseButton1Click:Connect(function()
			spawnMany(spec)
		end)
		return row
	end

	refreshList = function()
		for _, r in ipairs(ui.rows) do r:Destroy() end
		ui.rows = {}
		local q = norm(state.search)
		local order = 0
		for _, spec in ipairs(LIST) do
			if q == "" or string.find(spec.SearchText, q, 1, true) then
				order = order + 1
				ui.rows[#ui.rows + 1] = makeRow(spec, order)
			end
		end
		if ui.empty then
			ui.empty.Visible = (#ui.rows == 0)
			ui.empty.LayoutOrder = 0
			if remote == nil and #LIST == 0 then
				ui.empty.Text = "❌ Données du jeu introuvables"
			else
				ui.empty.Text = "Aucun brainrot trouvé 😅"
			end
		end
	end
	refreshList()

	local searchToken = 0
	table.insert(connections, searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		state.search = searchBox.Text
		searchToken = searchToken + 1
		local token = searchToken
		task.delay(0.1, function()
			if destroyed or token ~= searchToken then return end
			refreshList()
		end)
	end))

	-- Bouton Mutation (cycle : Défaut → mutations du jeu)
	local function refreshMutationBtn()
		local mut = currentMutation()
		local isDef = mut == "Default"
		ui.mutBtn.Text = "✨ " .. (isDef and "Défaut" or mut)
		ui.mutBtn.TextColor3 = isDef and C.muted or C.gold
		ui.mutStroke.Color = isDef and C.stroke or C.gold
		ui.mutStroke.Transparency = isDef and 0.45 or 0.1
	end
	ui.mutBtn.MouseButton1Click:Connect(function()
		state.mutationIndex = (state.mutationIndex % #MUTATIONS) + 1
		refreshMutationBtn()
		local mut = currentMutation()
		if mut == "Default" then
			toast("✨ Mutation : Défaut", C.muted)
		else
			toast("✨ Mutation : " .. mut, C.gold)
		end
	end)
	refreshMutationBtn()

	-- Quantité
	local function refreshQty()
		ui.qtyLbl.Text = "x" .. tostring(state.qty)
	end
	ui.minusBtn.MouseButton1Click:Connect(function()
		state.qty = math.max(CONFIG.QtyMin, state.qty - 1)
		refreshQty()
	end)
	ui.plusBtn.MouseButton1Click:Connect(function()
		state.qty = math.min(CONFIG.QtyMax, state.qty + 1)
		refreshQty()
	end)
	refreshQty()

	-- Pied de page / notifications
	ui.defaultFooter = remote
		and "🌍 Spawn réel sur le tapis  •  visible par tous les joueurs"
		or "❌ Remote du spawner (spawnroadbrainrot) introuvable"
	ui.toast = label(panel, ui.defaultFooter, 11, remote and C.muted or C.red, Enum.Font.Gotham, {
		Position = UDim2.new(0, 14, 0, 522),
		Size = UDim2.new(1, -28, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local function setOpen(open)
		state.open = open
		panel.Visible = open
	end
	ui.minBtn.MouseButton1Click:Connect(function() setOpen(false) end)
	ui.closeBtn.MouseButton1Click:Connect(function() setOpen(false) end)
	toggle.MouseButton1Click:Connect(function() setOpen(not state.open) end)
	updateBadge()

	-- Message de connexion au démarrage
	task.delay(0.4, function()
		if destroyed then return end
		if remote then
			toast("✅ Connecté à " .. remote.Name .. "  •  " .. tostring(#LIST) .. " brainrots", C.green)
		else
			toast("❌ Remote du spawner (spawnroadbrainrot) introuvable", C.red)
		end
	end)

	-- API + nettoyage
	local api
	local function destroy()
		if destroyed then return end
		destroyed = true
		for _, c in ipairs(connections) do
			pcall(function() c:Disconnect() end)
		end
		connections = {}
		pcall(function() gui:Destroy() end)
		if ENV and rawget(ENV, "StealAGemBrainrotSpawner") == api then
			rawset(ENV, "StealAGemBrainrotSpawner", nil)
		end
	end
	api = {
		Destroy = destroy,
	}
	function api.Spawn(nameOrKey, qty, mutation)
		local target = norm(tostring(nameOrKey or ""))
		if target == "" or #LIST == 0 then return false, "introuvable" end
		for _, spec in ipairs(LIST) do
			if norm(spec.Name) == target or norm(spec.Key) == target then
				return fireSpawn(spec, qty or state.qty, mutation)
			end
		end
		for _, spec in ipairs(LIST) do
			if string.find(spec.SearchText, target, 1, true) then
				return fireSpawn(spec, qty or state.qty, mutation)
			end
		end
		return false, "introuvable"
	end
	if ENV then rawset(ENV, "StealAGemBrainrotSpawner", api) end
end
