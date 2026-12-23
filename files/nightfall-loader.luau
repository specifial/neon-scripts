--!nonstrict
--==============================================================
--  NIGHTFALL — PRISON LIFE · Loader Xeno (loadstring)
--  Script tiers : Entervalov (UI Nightfall), import ScriptBlox.
--  Ce loader n'est pas de nous : il relaie la source publique.
--  Colle-le dans Xeno puis exécute-le dans TON serveur privé
--  Prison Life. Il télécharge la source complète et la lance.
--  Internet requis : la source charge aussi son UI depuis GitHub.
--==============================================================
local URLS = {
	"https://files.catbox.moe/0gfdhx.luau",
	"https://dpaste.com/9ZUMGX25F.txt",
}
local MIN_SIZE = 300000
local NEEDLE_A = "Entervalov/NightFall/main/nightfall_gui.lua"
local NEEDLE_B = 'print("[Nightfall] Loaded.")'

local player = game:GetService("Players").LocalPlayer

-- Affiche une erreur directement à l'écran (et dans la console de l'exécuteur)
local function showError(msg)
	msg = tostring(msg)
	warn("[NightfallLoader] " .. msg)
	print("[NightfallLoader] " .. msg)
	pcall(function()
		local pg = player:FindFirstChild("PlayerGui") or player:WaitForChild("PlayerGui", 10)
		if not pg then return end
		local old = pg:FindFirstChild("NightfallLoaderError")
		if old then old:Destroy() end
		local gui = Instance.new("ScreenGui")
		gui.Name = "NightfallLoaderError"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 999
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(0.9, 0, 0, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.new(0.5, 0, 0.5, 0)
		frame.BackgroundColor3 = Color3.fromRGB(19, 14, 34)
		frame.BorderSizePixel = 0
		frame.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 14)
		corner.Parent = frame
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 14)
		pad.PaddingBottom = UDim.new(0, 14)
		pad.PaddingLeft = UDim.new(0, 16)
		pad.PaddingRight = UDim.new(0, 16)
		pad.Parent = frame
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Vertical
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0, 8)
		list.Parent = frame
		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, 0, 0, 24)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBold
		title.TextSize = 16
		title.TextColor3 = Color3.fromRGB(192, 132, 252)
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = "🌙 Nightfall — erreur du loader"
		title.LayoutOrder = 1
		title.Parent = frame
		local body = Instance.new("TextLabel")
		body.Size = UDim2.new(1, 0, 0, 0)
		body.AutomaticSize = Enum.AutomaticSize.Y
		body.BackgroundTransparency = 1
		body.Font = Enum.Font.Code
		body.TextSize = 13
		body.TextColor3 = Color3.fromRGB(238, 233, 255)
		body.TextWrapped = true
		body.TextXAlignment = Enum.TextXAlignment.Left
		body.Text = msg
		body.LayoutOrder = 2
		body.Parent = frame
		local close = Instance.new("TextButton")
		close.Size = UDim2.new(0, 110, 0, 34)
		close.BackgroundColor3 = Color3.fromRGB(192, 132, 252)
		close.TextColor3 = Color3.fromRGB(24, 10, 44)
		close.Font = Enum.Font.GothamBold
		close.TextSize = 14
		close.Text = "Fermer"
		close.BorderSizePixel = 0
		close.AutoButtonColor = false
		close.LayoutOrder = 3
		close.Parent = frame
		local c2 = Instance.new("UICorner")
		c2.CornerRadius = UDim.new(0, 9)
		c2.Parent = close
		close.MouseButton1Click:Connect(function() gui:Destroy() end)
		gui.Parent = pg
	end)
end

-- Télécharge une URL avec les méthodes usuelles des exécuteurs
local function fetch(url)
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if ok and type(body) == "string" and #body > 0 then return body end
	local err = (ok and "réponse vide") or tostring(body)
	local ok2, body2 = pcall(function() return game:HttpGet(url, true) end)
	if ok2 and type(body2) == "string" and #body2 > 0 then return body2 end
	local ok3, body3 = pcall(function() return HttpGet(url) end)
	if ok3 and type(body3) == "string" and #body3 > 0 then return body3 end
	local ok4, res4 = pcall(function() return request({ Url = url, Method = "GET" }).Body end)
	if ok4 and type(res4) == "string" and #res4 > 0 then return res4 end
	return nil, err
end

local function looksValid(body)
	return type(body) == "string"
		and #body >= MIN_SIZE
		and string.find(body, NEEDLE_A, 1, true) ~= nil
		and string.find(body, NEEDLE_B, 1, true) ~= nil
end

-- 1) Téléchargement de la source Nightfall (essaie chaque miroir dans l'ordre)
local source, lastErr = nil, "aucun miroir n'a répondu"
for _, url in ipairs(URLS) do
	local body, err = fetch(url)
	if looksValid(body) then
		source = body
		break
	end
	lastErr = err or ("réponse invalide (" .. tostring(body and #body or 0) .. " octets)")
end

if not source then
	showError("Impossible de télécharger Nightfall.\nVérifie ta connexion Internet puis relance le loader.\nDétail : " .. tostring(lastErr))
	return
end

-- 2) Compilation et exécution via loadstring
local chunk, compileErr
local okLs, res1, res2 = pcall(function() return loadstring(source) end)
if okLs then chunk, compileErr = res1, res2 else compileErr = res1 end
if not chunk then
	showError("Nightfall a été téléchargé mais n'a pas pu être compilé (loadstring indisponible ou code invalide).\nDétail : " .. tostring(compileErr))
	return
end

local okRun, runErr = pcall(chunk)
if not okRun then
	showError("Erreur pendant l'exécution de Nightfall :\n" .. tostring(runErr) .. "\n(L'interface se charge depuis GitHub : vérifie l'accès à raw.githubusercontent.com.)")
end
