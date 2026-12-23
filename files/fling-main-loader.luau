--!nonstrict
--==============================================================
--  NEON FLING + RÔLES — Loader Xeno (loadstring)
--  Colle CE petit script dans Xeno puis exécute-le :
--  il télécharge le script (fling geste de la main + ESP rôles).
--  À utiliser uniquement sur ton propre jeu.
--==============================================================
local URLS = {
	"https://files.catbox.moe/1npw0l.luau",
	"https://dpaste.com/DJLXUUJ8R.txt",
}

local function fetch(url)
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if ok and type(body) == "string" and #body > 0 then return body end
	local ok2, res = pcall(function() return request({ Url = url, Method = "GET" }).Body end)
	if ok2 and type(res) == "string" and #res > 0 then return res end
	return nil, tostring(ok and "réponse vide" or body)
end

local source, lastErr
for _, url in ipairs(URLS) do
	local body, err = fetch(url)
	if type(body) == "string" and #body > 5000 and string.find(body, "NEON FLING", 1, true) then
		source = body
		break
	end
	lastErr = err or ("réponse invalide (" .. tostring(body and #body or 0) .. " octets)")
end

if not source then
	warn("[NeonFling] Téléchargement impossible : " .. tostring(lastErr))
	return
end

local chunk, compileErr = loadstring(source)
if not chunk then
	warn("[NeonFling] Compilation impossible : " .. tostring(compileErr))
	return
end

local ok, runErr = pcall(chunk)
if not ok then
	warn("[NeonFling] Erreur d'exécution : " .. tostring(runErr))
end
