--========================================================--
-- SERVICES
--========================================================--

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local Teams = game:GetService("Teams")

local LocalPlayer = Players.LocalPlayer

local function trackConn(conn)
    local env = (typeof(getgenv) == "function" and getgenv()) or _G
    env._NF_Conns = env._NF_Conns or {}
    if conn then table.insert(env._NF_Conns, conn) end
    return conn
end
do
    local env = (typeof(getgenv) == "function" and getgenv()) or _G
    if type(env._NF_Conns) == "table" then
        for _, c in ipairs(env._NF_Conns) do
            pcall(function() c:Disconnect() end)
        end
    end
    env._NF_Conns = {}
end

local UI
if typeof(readfile) == "function" then
    for _, filename in ipairs({ "nightfall_guiV2.lua", "nightfall_gui.lua" }) do
        local ok, content = pcall(readfile, filename)
        if ok and content and content ~= "" then
            local loaderOk, lib = pcall(function() return loadstring(content)() end)
            if loaderOk and type(lib) == "table" and type(lib.CreateWindow) == "function" then
                UI = lib
                break
            end
        end
    end
end
if not UI then
    UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Entervalov/NightFall/main/nightfall_gui.lua"))()
end
assert(type(UI) == "table" and type(UI.CreateWindow) == "function", "NightFall must return the UI library")

local Settings = {
    AntiJump = true,
    AntiAFK = true,
    AntiFling = false,
    AntiKillTarget = false,
    AntiKillFreecam = true,
    AntiKillFreecamSpeed = 60,
    CarFly = false,
    CarFlySpeed = 120,
    CarTelekinesis = false,
    CarThrowForce = 220,
    CarHighlight = false,
    CarHighlightMode = "RGB Rainbow",
    CarTornado = false,
    CarTornadoRadius = 28,
    CarTornadoSpeed = 2.5,
    TargetAntiAimbot = true,
    TaseBypass = false,
    AmmoHUD = true,
    ReloadHUD = true,
    PurpleBullets = true,
    InfJump = false,
    AutoSprint = true,
    Underground = false,
    UndergroundDepth = 8,
    UndergroundSpeed = 20,
    Noclip = false,
    QuickRespawn = false,
    ReturnOnDeath = false,
    AutoWeapon = false,
    ESP = false,
    TeamColors = true,
    Highlight = true,
    HighlightColor = Color3.fromRGB(255, 70, 70),
    HighlightTransparency = 0.5,
    Fullbright = false,
    ESPBoxes = false,
    ESPHealthBars = true,
    ESPWeapon = false,
    Tracers = false,
    TracerOrigin = "Bottom",
    SilentTargetSnap = false,
    CustomCrosshair = false,
    CrosshairStyle = "Cross",
    CrosshairGap = 5,
    Hitmarker = false,
    KillEffect = false,
    KillEffectStyle = "Shatter",
    DeathEffect = false,
    DeathEffectStyle = "Shadow Dissolve",
    RespawnEffect = false,
    PlayerTrail = false,
    WorldTint = false,
    WorldTintColor = "Purple",
    CustomSky = false,
    SkyPreset = "Purple Galaxy",
    CustomFOV = false,
    CameraFOV = 90,
    NoFog = false,
    TargetTeam = false,
    RapidFire = false,
    SilentAim = false,
    SilentAimFOV = 180,
    SilentAimHitPart = "Head",
    SilentAimHitChance = 100,
    SilentAimTeamCheck = false,
    SilentAimWallCheck = false,
    SilentAimShowFOV = true,
    WeaponScroll = false,
    WeaponScrollDelay = 0.12,
    FireRate = 0.05,
    TargetKillerWeapon = "AK-47",
    Spinbot = false,
    SpinSpeed = 30,
    SpinMode = "Spin",
    Bhop = false,
    BhopAuto = false,
    BhopHopHeight = 50,
    BhopSpeedBoost = 14,
    BhopAccelerate = true,
    BhopPreserveMomentum = true,
}
_G.Settings = Settings

local UndergroundConnection = nil
local UndergroundSavedCFrame = nil
local ESPObjects = {}

local OriginalLighting = {
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime,
    FogEnd = Lighting.FogEnd,
    FogStart = Lighting.FogStart,
    FogColor = Lighting.FogColor,
    Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient,
    ColorShift_Top = Lighting.ColorShift_Top,
    ColorShift_Bottom = Lighting.ColorShift_Bottom,
    GlobalShadows = Lighting.GlobalShadows,
    ExposureCompensation = Lighting.ExposureCompensation,
}

local function getCharacter()
    local char = LocalPlayer.Character
    if not char then return nil, nil, nil end
    return char, char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
end

local function mk(cls, props, parent)
    local inst = Instance.new(cls)
    if props then
        for k, v in pairs(props) do
            inst[k] = v
        end
    end
    if parent then inst.Parent = parent end
    return inst
end

local function resetVel(root)
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
end

local GUN_NAME_HINTS = { "remington", "shotgun", "ak", "m4", "mp5", "fnfal", "sniper", "m9", "revolver", "taser" }
local function isGun(tool)
    if not tool or not tool:IsA("Tool") then return false end
    if tool:FindFirstChild("GunStates") or tool:GetAttribute("ToolType") == "Gun" then return true end
    local n = tool.Name:lower()
    for _, hint in ipairs(GUN_NAME_HINTS) do
        if n:find(hint) then return true end
    end
    return false
end

local function getGunDefaults(toolName)
    local n = tostring(toolName or ""):lower()
    if n:find("mp5") then return 0.09, 0.09, 25, 2.0 end
    if n:find("m4") then return 0.09, 0.09, 30, 2.0 end
    if n:find("ak") then return 0.1, 0.11, 30, 1.85 end
    if n:find("fnfal") then return 0.15, 0.15, 20, 2.2 end
    if n:find("remington") or n:find("shotgun") then return 0.8, 0.8, 6, 2.8 end
    if n:find("sniper") then return 0.8, 0.8, 5, 2.8 end
    if n:find("revolver") then return 0.18, 0.15, 6, 1.8 end
    if n:find("m9") then return 0.18, 0.15, 15, 1.8 end
    if n:find("taser") then return 0.12, 0.15, 1, 1.8 end
    return 0.12, 0.15, 25, 1.8
end

local function getGunPelletCount(tool)
    if not tool then return 1 end
    for _, attrName in ipairs({ "Bullets", "BulletCount", "Pellets", "PelletCount", "NumBullets" }) do
        local v = tonumber(tool:GetAttribute(attrName))
        if v and v >= 1 then return math.floor(v) end
    end
    local gs = tool:FindFirstChild("GunStates")
    if gs then
        local ok, st = pcall(require, gs)
        if ok and type(st) == "table" and tonumber(st.Bullets) and tonumber(st.Bullets) >= 1 then
            return math.floor(tonumber(st.Bullets))
        end
    end
    local n = tostring(tool.Name or ""):lower()
    if n:find("remington") or n:find("shotgun") then return 5 end
    return 1
end

local function hasShield(char, includeShieldName)
    if not char then return false end
    if char:FindFirstChildOfClass("ForceField") or char:FindFirstChild("ForceField") then return true end
    for _, d in ipairs(char:GetChildren()) do
        local n = d.Name:lower()
        if d:IsA("ForceField") or n:find("forcefield") or (includeShieldName and n:find("shield")) then return true end
    end
    return false
end

--========================================================--
-- ESP & CLICK TP
--========================================================--

local function removeESP(player)
    local obj = ESPObjects[player]
    if not obj then return end
    if obj.Highlight then obj.Highlight:Destroy() end
    if obj.Billboard then obj.Billboard:Destroy() end
    ESPObjects[player] = nil
end

local function getPlayerColor(player)
    if Settings.TeamColors and player.Team and player.Team.TeamColor then return player.Team.TeamColor.Color end
    return Settings.HighlightColor
end

local function createESP(player)
    if not Settings.ESP then
        removeESP(player)
        return
    end
    if player == LocalPlayer then return end
    removeESP(player)
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local color = getPlayerColor(player)
    local hl = Settings.Highlight and mk("Highlight", { Name = "NightfallHighlight", Adornee = char, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, FillTransparency = Settings.HighlightTransparency, OutlineTransparency = 0, FillColor = color, OutlineColor = color }, char) or nil
    local bb = mk("BillboardGui", { Name = "NightfallESP", Adornee = root, Size = UDim2.fromOffset(220, 55), StudsOffset = Vector3.new(0, 3.2, 0), AlwaysOnTop = true, Active = true })
    local lbl = mk("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamSemibold, TextSize = 13, TextStrokeTransparency = 0.5, TextColor3 = color, Text = player.DisplayName, AutoButtonColor = false, Active = true, Selectable = false }, bb)
    lbl:SetAttribute("NF_Owner", player.UserId)
    bb.Parent = root
    ESPObjects[player] = { Highlight = hl, Billboard = bb, Label = lbl }
end

local lastESPUpdate = 0
local function updateESP()
    if not Settings.ESP then
        for player in pairs(ESPObjects) do removeESP(player) end
        return
    end
    local now = os.clock()
    if now - lastESPUpdate < 0.1 then return end
    lastESPUpdate = now
    local _, _, myRoot = getCharacter()
    local myPos = myRoot and myRoot.Position
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if char and root and hum and hum.Health > 0 then
                local existing = ESPObjects[player]
                if not existing or (Settings.Highlight and not existing.Highlight) or (not Settings.Highlight and existing.Highlight) then
                    createESP(player)
                end
                local obj = ESPObjects[player]
                if obj and obj.Label then
                    local dist = myPos and math.floor((root.Position - myPos).Magnitude) or 0
                    local hp = math.floor(hum.Health)
                    if obj.LastDist ~= dist or obj.LastHP ~= hp then
                        obj.LastDist, obj.LastHP = dist, hp
                        obj.Label.Text = string.format("%s [%dm] | %d HP", player.DisplayName, dist, hp)
                    end
                    local col = getPlayerColor(player)
                    if obj.LastColor ~= col then
                        obj.LastColor = col
                        obj.Label.TextColor3 = col
                        if obj.Highlight then
                            obj.Highlight.FillColor = col
                            obj.Highlight.OutlineColor = col
                        end
                    end
                    local alpha = Settings.HighlightTransparency or 0.5
                    if obj.Highlight and obj.Highlight.FillTransparency ~= alpha then obj.Highlight.FillTransparency = alpha end
                end
            elseif ESPObjects[player] then
                removeESP(player)
            end
        end
    end
end

local _lastTeleportTime = 0
local _tpKeyHeld = false
UserInputService.InputBegan:Connect(function(input, gpe)
    if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Q then
        _tpKeyHeld = true
        return
    end
    if gpe or not _tpKeyHeld then return end
    local isClick = input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
    if not isClick or (os.clock() - _lastTeleportTime) < 0.3 then return end
    local cam = workspace.CurrentCamera
    local _, _, myRoot = getCharacter()
    if not cam or not myRoot then return end
    local clickPos = (input.UserInputType == Enum.UserInputType.Touch)
        and Vector2.new(input.Position.X, input.Position.Y)
        or UserInputService:GetMouseLocation()
    local bestPlayer, bestDist = nil, 60
    for player, obj in pairs(ESPObjects) do
        local bb = obj.Billboard
        if bb and bb.Adornee and bb.Parent then
            local sp, onScreen = cam:WorldToViewportPoint(bb.Adornee.Position + bb.StudsOffset)
            if onScreen then
                local d = (Vector2.new(sp.X, sp.Y) - clickPos).Magnitude
                if d < bestDist then bestDist, bestPlayer = d, player end
            end
        end
    end
    local targetRoot = bestPlayer and bestPlayer.Character and bestPlayer.Character:FindFirstChild("HumanoidRootPart")
    if targetRoot then
        _lastTeleportTime = os.clock()
        myRoot.CFrame = CFrame.new(targetRoot.Position - targetRoot.CFrame.LookVector * 3, targetRoot.Position)
        resetVel(myRoot)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Q then _tpKeyHeld = false end
end)

--========================================================--
-- CUSTOM WEAPON VISUAL
--========================================================--

local CustomWeapon = (function()
    local state = { Enabled = false, Saved = {}, Applied = {} }
    local MESHES, TEXTURES = {}, {}
    for _, name in ipairs({ "AK-47", "M4A1", "M9", "MP5", "Taser", "Remington 870", "Revolver" }) do
        MESHES[name] = "rbxassetid://96327891060480"
        TEXTURES[name] = "rbxassetid://128702198330575"
    end
    local function apply(tool)
        if not tool or not tool:IsA("Tool") or state.Applied[tool] then return end
        local meshId = MESHES[tool.Name]
        if not meshId then return end
        local saved = {}
        local texId = TEXTURES[tool.Name]
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("MeshPart") and d.Name ~= "NF_CustomWeapon" then
                saved[d] = d.Transparency
                d.Transparency = 1
                pcall(function()
                    local part = mk("MeshPart", { Name = "NF_CustomWeapon", MeshId = meshId, TextureID = texId or d.TextureID or "", Size = d.Size, Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Massless = true, Transparency = 0, CFrame = d.CFrame }, d.Parent)
                    mk("WeldConstraint", { Part0 = part, Part1 = d }, part)
                end)
            end
        end
        if next(saved) then
            state.Saved[tool] = saved
            state.Applied[tool] = true
        end
    end
    local function remove(tool)
        if not state.Applied[tool] then return end
        for _, d in ipairs(tool:GetDescendants()) do
            if d.Name == "NF_CustomWeapon" then pcall(function() d:Destroy() end) end
        end
        if state.Saved[tool] then
            for orig, val in pairs(state.Saved[tool]) do
                if orig and orig.Parent then pcall(function() orig.Transparency = val end) end
            end
        end
        state.Applied[tool], state.Saved[tool] = nil, nil
    end
    local hooked = {}
    local function hookTool(tool)
        if not tool or not tool:IsA("Tool") or hooked[tool] then return end
        hooked[tool] = true
        tool.Equipped:Connect(function() if state.Enabled then apply(tool) end end)
        tool.Unequipped:Connect(function() remove(tool) end)
        if state.Enabled then apply(tool) end
    end
    local function hookChar(char)
        for _, ch in ipairs(char:GetChildren()) do
            if ch:IsA("Tool") then hookTool(ch) end
        end
        char.ChildAdded:Connect(function(ch)
            if ch:IsA("Tool") then task.wait(0.2); hookTool(ch) end
        end)
        char.ChildRemoved:Connect(function(ch)
            if ch:IsA("Tool") then remove(ch) end
        end)
    end
    local charHooked = false
    local function setEnabled(v)
        if v == state.Enabled then return state.Enabled end
        state.Enabled = v
        if v then
            if LocalPlayer.Character then hookChar(LocalPlayer.Character) end
            if not charHooked then
                charHooked = true
                LocalPlayer.CharacterAdded:Connect(function(c)
                    if state.Enabled then hookChar(c) end
                end)
            end
        else
            for tool in pairs(state.Applied) do remove(tool) end
            state.Applied, state.Saved = {}, {}
        end
        return state.Enabled
    end
    return {
        Set = setEnabled,
        Get = function() return state.Enabled end,
        SetMeshes = function(tbl) table.clear(MESHES); for k, v in pairs(tbl) do MESHES[k] = v end end,
        SetTextures = function(tbl) table.clear(TEXTURES); for k, v in pairs(tbl) do TEXTURES[k] = v end end,
    }
end)()

local DamageNumbers = (function()
    local state = { Enabled = false, LastHP = {}, PlayerConns = {} }
    local function spawnNumber(pos, amount)
        local anchor = mk("Part", { Name = "NF_DamageAnchor", Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Anchored = true, Massless = true, CFrame = CFrame.new(pos) }, Workspace.CurrentCamera)
        local bb = mk("BillboardGui", { Name = "NF_DamageNumber", Size = UDim2.fromOffset(120, 50), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 300, Adornee = anchor }, Workspace.CurrentCamera)
        local label = mk("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.fromRGB(255, 60, 60), TextStrokeTransparency = 0, TextStrokeColor3 = Color3.new(0, 0, 0), Text = "-" .. tostring(amount) }, bb)
        task.spawn(function()
            local t0 = os.clock()
            while os.clock() - t0 < 1 do
                local t = (os.clock() - t0)
                if anchor.Parent then anchor.CFrame = CFrame.new(pos + Vector3.new(0, 4 * t, 0)) end
                label.TextTransparency = t
                label.TextStrokeTransparency = t
                task.wait(0.03)
            end
            if bb.Parent then bb:Destroy() end
            if anchor.Parent then anchor:Destroy() end
        end)
    end
    local function unhookPlayer(player)
        if state.PlayerConns[player] then
            for _, c in ipairs(state.PlayerConns[player]) do pcall(function() c:Disconnect() end) end
            state.PlayerConns[player] = nil
        end
        state.LastHP[player] = nil
    end
    local function hookPlayer(player)
        if player == LocalPlayer then return end
        unhookPlayer(player)
        if not state.Enabled then return end
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return end
        state.LastHP[player] = hum.Health
        state.PlayerConns[player] = {
            hum.HealthChanged:Connect(function(hp)
                if not state.Enabled then return end
                local delta = (state.LastHP[player] or hp) - hp
                state.LastHP[player] = hp
                if delta > 0 then
                    local ref = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
                    local pos = ref and (ref.Position + Vector3.new(0, 2, 0)) or Vector3.zero
                    spawnNumber(pos, math.floor(delta + 0.5))
                end
            end)
        }
    end
    local function setEnabled(v)
        if v == state.Enabled then return state.Enabled end
        state.Enabled = v
        if v then
            state.LastHP = {}
            for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
        else
            for p in pairs(state.PlayerConns) do unhookPlayer(p) end
            state.PlayerConns, state.LastHP = {}, {}
            for _, obj in ipairs(Workspace.CurrentCamera:GetChildren()) do
                if obj.Name == "NF_DamageNumber" or obj.Name == "NF_DamageAnchor" then
                    pcall(function() obj:Destroy() end)
                end
            end
        end
        return state.Enabled
    end
    return { Set = setEnabled, Get = function() return state.Enabled end, HookPlayer = hookPlayer, CleanupPlayer = unhookPlayer }
end)()

--========================================================--
-- FULLBRIGHT & TELEPORT GIVER
--========================================================--

local FullbrightConn = nil
local isLightingModifying = false

local function applyFullbright()
    if isLightingModifying then return end
    isLightingModifying = true
    pcall(function()
        Lighting.Brightness = 1.0
        Lighting.FogStart = 0
        Lighting.FogEnd = 100000
        Lighting.Ambient = Color3.fromRGB(110, 110, 110)
        Lighting.OutdoorAmbient = Color3.fromRGB(110, 110, 110)
        Lighting.GlobalShadows = false
        Lighting.ExposureCompensation = 0
    end)
    isLightingModifying = false
end

local function disableFullbright()
    if FullbrightConn then
        FullbrightConn:Disconnect()
        FullbrightConn = nil
    end
    if isLightingModifying then return end
    isLightingModifying = true
    pcall(function()
        for k, v in pairs(OriginalLighting) do Lighting[k] = v end
    end)
    isLightingModifying = false
end

local function updateFullbright()
    if Settings.Fullbright then
        if not FullbrightConn then
            applyFullbright()
            FullbrightConn = Lighting:GetPropertyChangedSignal("Ambient"):Connect(function()
                if Settings.Fullbright and not isLightingModifying then applyFullbright() end
            end)
        end
    else
        disableFullbright()
    end
end

local GIVER_DEFS = { fnfal = { {71, 72, 70, 73, 69}, false }, ak = { {206, 207, 205, 208, 209}, true }, remington = { {183, 184, 182, 185, 181}, false }, shotgun = { {183, 184, 182, 185, 181}, false }, mp5 = { {187, 188, 186, 189, 185}, false }, sniper = { {236, 237, 235, 238, 234}, false } }

local function resolveTouchGiver(indices, nested)
    local children = workspace:GetChildren()
    local function pick(obj)
        if not obj then return nil end
        local tg = obj:FindFirstChild("TouchGiver")
        if nested and tg then tg = tg:FindFirstChild("TouchGiver") end
        return (tg and tg:IsA("BasePart")) and tg or nil
    end
    for _, idx in ipairs(indices) do
        local hit = pick(children[idx])
        if hit then return hit end
    end
    local center = indices[1] or 180
    for i = math.max(1, center - 6), math.min(#children, center + 6) do
        local hit = pick(children[i])
        if hit then return hit end
    end
    return nil
end

local function getGiverByWeaponName(weaponName)
    if not weaponName then return nil end
    local n = tostring(weaponName):lower()
    if n:find("m4a1") or n:find("m4") then
        local obj = workspace:FindFirstChild("TouchGiver")
        local inner = obj and obj:FindFirstChild("TouchGiver")
        if inner and inner:IsA("BasePart") then return inner end
        if obj and obj:IsA("BasePart") then return obj end
    end
    for key, spec in pairs(GIVER_DEFS) do
        if n:find(key) then
            local found = resolveTouchGiver(spec[1], spec[2])
            if found then return found end
        end
    end
    local items = workspace:FindFirstChild("Prison_ITEMS")
    local givers = items and items:FindFirstChild("giver")
    if givers then
        for _, m in ipairs(givers:GetChildren()) do
            if m.Name:lower():find(n, 1, true) or (n:find("ak") and m.Name:lower():find("ak")) or ((n:find("shotgun") or n:find("remington")) and m.Name:lower():find("remington")) then
                local tg = m:FindFirstChild("TouchGiver") or m:FindFirstChildWhichIsA("BasePart")
                if tg and tg:IsA("BasePart") then return tg end
            end
        end
    end
    return nil
end

local function teleportToGiver(target)
    local char, hum, root = getCharacter()
    if not char or not root or not hum then return end
    if hasShield(char, false) then
        UI:Notify({ Title = "World", Content = "You can't teleport with a shield", Duration = 3 })
        return
    end
    local giver
    pcall(function()
        giver = type(target) == "function" and target() or getGiverByWeaponName(target)
    end)
    if not giver or not giver:IsA("BasePart") then
        UI:Notify({ Title = "World", Content = "TouchGiver not found", Duration = 3 })
        return
    end
    local savedCF = root.CFrame
    local offset = Vector3.new(0, 3, 2)
    root.CFrame = giver.CFrame + offset
    local bv = mk("BodyVelocity", { MaxForce = Vector3.new(1e6, 1e6, 1e6), Velocity = -offset.Unit * 50 }, root)
    task.wait(0.2)
    bv:Destroy()
    root.CFrame = savedCF
    pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
end

--========================================================--
-- RAPID FIRE
--========================================================--

local function patchTool(tool)
    if not tool or not tool:IsA("Tool") or tool:GetAttribute("ToolType") ~= "Gun" then return end
    local orig = tool:GetAttribute("NF_OrigFireRate")
    if orig == nil then
        local cur = tonumber(tool:GetAttribute("FireRate"))
        orig = (cur and (not Settings.RapidFire or cur > 0.06)) and cur or select(1, getGunDefaults(tool.Name))
        pcall(function() tool:SetAttribute("NF_OrigFireRate", orig) end)
    end
    local target = Settings.RapidFire and math.max(tonumber(Settings.FireRate) or 0.05, 0.01) or orig
    pcall(function() tool:SetAttribute("FireRate", target) end)
end

local RapidFireHooked = {}
local function hookTool(tool)
    if not tool or not tool:IsA("Tool") or RapidFireHooked[tool] then return end
    RapidFireHooked[tool] = true
    if Settings.RapidFire then patchTool(tool) end
    trackConn(tool.Equipped:Connect(function()
        if Settings.RapidFire then patchTool(tool) end
    end))
end

local function hookRapidFireChar(char)
    for _, ch in ipairs(char:GetChildren()) do
        if ch:IsA("Tool") then hookTool(ch) end
    end
    trackConn(char.ChildAdded:Connect(function(ch)
        if ch:IsA("Tool") then task.wait(0.2); hookTool(ch) end
    end))
end
trackConn(LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(0.2)
    hookRapidFireChar(char)
end))
if LocalPlayer.Character then hookRapidFireChar(LocalPlayer.Character) end

--========================================================--
-- AUTO CRIMINAL
--========================================================--

local AutoCriminal = (function()
    local state = { Enabled = false, Thread = nil, LastCF = nil, Teleporting = false }
    local CRIM_COL = Color3.fromRGB(218, 133, 65)
    local COP_COL = Color3.fromRGB(13, 105, 172)
    local CRIM_CF = CFrame.new(-948.203491, 99.2255402, 2094.7876, 0, 0, -1, 0, 1, 0, 1, 0, 0)
    local function getIndicatorColor()
        local ti = workspace:FindFirstChild("TeamIndicators")
        if not ti then return nil end
        local entry = ti:FindFirstChild("LocalPlayer") or ti:FindFirstChild(LocalPlayer.Name)
        local frame = entry and entry:FindFirstChild("Frame")
        return (frame and frame:IsA("GuiObject")) and frame.BackgroundColor3 or nil
    end
    local function sameColor(a, b)
        return math.abs(a.R - b.R) < 0.02 and math.abs(a.G - b.G) < 0.02 and math.abs(a.B - b.B) < 0.02
    end
    local function step()
        if not state.Enabled or state.Teleporting then return end
        local color = getIndicatorColor()
        if not color or sameColor(color, COP_COL) or not sameColor(color, CRIM_COL) then return end
        local _, _, root = getCharacter()
        if not root or (root.Position - CRIM_CF.Position).Magnitude < 5 then return end
        state.Teleporting = true
        state.LastCF = root.CFrame
        root.CFrame = CRIM_CF
        resetVel(root)
        task.delay(0.4, function()
            local _, _, r2 = getCharacter()
            if r2 and state.LastCF then
                r2.CFrame = state.LastCF
                resetVel(r2)
            end
            state.Teleporting = false
        end)
    end
    return {
        Set = function(v)
            state.Enabled = v == true
            if state.Thread then pcall(task.cancel, state.Thread); state.Thread = nil end
            state.Teleporting = false
            if state.Enabled then
                state.Thread = task.spawn(function()
                    while state.Enabled do pcall(step); task.wait(0.42) end
                end)
            end
            return state.Enabled
        end,
        Get = function() return state.Enabled end,
    }
end)()

--========================================================--
-- UNDERGROUND
--========================================================--

local function stopUnderground()
    if UndergroundConnection then
        UndergroundConnection:Disconnect()
        UndergroundConnection = nil
    end
    local _, hum, root = getCharacter()
    if root then
        local p = root.Position
        root.CFrame = CFrame.new(p.X, p.Y + Settings.UndergroundDepth + 4, p.Z) * (root.CFrame - p)
        resetVel(root)
    end
    if hum then hum.WalkSpeed = Settings.DefaultSpeed end
    UndergroundSavedCFrame = nil
end

local function startUnderground()
    if UndergroundConnection then UndergroundConnection:Disconnect(); UndergroundConnection = nil end
    UndergroundSavedCFrame = nil
    local _, hum, root = getCharacter()
    if not root or not hum then return end
    UndergroundSavedCFrame = root.CFrame
    UndergroundConnection = RunService.RenderStepped:Connect(function()
        if not Settings.Underground or not UndergroundSavedCFrame then return end
        local _, h2, r2 = getCharacter()
        if not r2 or not h2 then return end
        local cur = r2.CFrame
        r2.CFrame = CFrame.new(cur.Position.X, UndergroundSavedCFrame.Position.Y - Settings.UndergroundDepth, cur.Position.Z) * (cur - cur.Position)
        r2.AssemblyLinearVelocity = Vector3.new(r2.AssemblyLinearVelocity.X, 0, r2.AssemblyLinearVelocity.Z)
        r2.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function setUnderground(state)
    Settings.Underground = state
    if state then startUnderground() else stopUnderground() end
end
LocalPlayer.CharacterAdded:Connect(function(char)
    local hum = char:WaitForChild("Humanoid", 10)
    local root = char:WaitForChild("HumanoidRootPart", 10)
    if not hum or not root then return end
    task.wait(0.5)
    hum.WalkSpeed = Settings.DefaultSpeed
    workspace.Gravity = Settings.Gravity
    if UndergroundConnection then UndergroundConnection:Disconnect(); UndergroundConnection = nil end
    UndergroundSavedCFrame = nil
    if Settings.Underground then startUnderground() end
end)

--========================================================--
-- NOCLIP
--========================================================--

local Noclip = (function()
    local state = { Enabled = false, Conn = nil, DisabledWalls = {} }
    local overlapParams = OverlapParams.new()
    overlapParams.FilterType = Enum.RaycastFilterType.Exclude
    local groundParams = RaycastParams.new()
    groundParams.FilterType = Enum.RaycastFilterType.Exclude
    local function getPartYBounds(part)
        local cf = part.CFrame
        local size = part.Size
        local hx, hy, hz = size.X * 0.5, size.Y * 0.5, size.Z * 0.5
        local up = cf.UpVector
        local right = cf.RightVector
        local look = cf.LookVector
        local yExtent = math.abs(up.Y) * hy + math.abs(right.Y) * hx + math.abs(look.Y) * hz
        return cf.Position.Y - yExtent, cf.Position.Y + yExtent
    end
    local function isLadder(part)
        if part:IsA("TrussPart") then return true end
        local name = part.Name:lower()
        if name:find("ladder") or name:find("truss") or name:find("climb") then return true end
        local parent = part.Parent
        if parent and parent:IsA("Model") then
            local pName = parent.Name:lower()
            if pName:find("ladder") or pName:find("truss") then return true end
        end
        return false
    end
    local function isFloorPart(part, rootY)
        local n = part.Name:lower()
        if n:find("floor") or n:find("ground") or n:find("baseplate") or n:find("road")
            or n:find("sidewalk") or n:find("yard") or n:find("grass") or n:find("concrete")
            or n:find("pavement") or n:find("runway") then
            return true
        end
        local sz = part.Size
        local minY, maxY = getPartYBounds(part)
        if sz.Y <= 4.5 and math.max(sz.X, sz.Z) >= 24 and minY < rootY and maxY <= rootY + 1.5 then return true end
        return false
    end
    local function restoreWalls()
        for part, origCanCollide in pairs(state.DisabledWalls) do
            if part and part.Parent then
                pcall(function() part.CanCollide = origCanCollide end)
            end
        end
        state.DisabledWalls = {}
    end
    local function onStepped()
        if not state.Enabled then return end
        local char = LocalPlayer.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end
        if root.Anchored then
            restoreWalls()
            return
        end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
        end
        groundParams.FilterDescendantsInstances = { char }
        overlapParams.FilterDescendantsInstances = { char }
        local protected = {}
        local groundRay = workspace:Raycast(root.Position + Vector3.new(0, 3.5, 0), Vector3.new(0, -10, 0), groundParams)
        local groundY = root.Position.Y - 3
        if groundRay and groundRay.Instance then
            protected[groundRay.Instance] = true
            groundY = groundRay.Position.Y
        end
        if hum.MoveDirection.Magnitude > 0.05 then
            local moveDir = hum.MoveDirection.Unit
            local forwardRay = workspace:Raycast(root.Position + moveDir * 1.5 + Vector3.new(0, 2, 0), Vector3.new(0, -8, 0), groundParams)
            if forwardRay and forwardRay.Instance then protected[forwardRay.Instance] = true end
            local closeRay = workspace:Raycast(root.Position + moveDir * 0.8 + Vector3.new(0, 2, 0), Vector3.new(0, -8, 0), groundParams)
            if closeRay and closeRay.Instance then protected[closeRay.Instance] = true end
        end
        local boxCF = root.CFrame * CFrame.new(0, 0.8, 0)
        local boxSize = Vector3.new(5, 5.5, 5)
        local touchingParts = {}
        pcall(function() touchingParts = workspace:GetPartBoundsInBox(boxCF, boxSize, overlapParams) end)
        local currentWalls = {}
        local chestY = root.Position.Y + 0.6
        local minWallTop = groundY + 1.4
        for _, part in ipairs(touchingParts) do
            if part:IsA("BasePart") and not part:IsA("Terrain") then
                if not protected[part] and not isLadder(part) and not isFloorPart(part, root.Position.Y) then
                    local _, maxY = getPartYBounds(part)
                    if maxY > minWallTop and maxY > chestY then
                        currentWalls[part] = true
                        if state.DisabledWalls[part] == nil then state.DisabledWalls[part] = part.CanCollide end
                        part.CanCollide = false
                    end
                end
            end
        end
        for part, origCanCollide in pairs(state.DisabledWalls) do
            if not currentWalls[part] then
                if part and part.Parent then
                    pcall(function() part.CanCollide = origCanCollide end)
                end
                state.DisabledWalls[part] = nil
            end
        end
    end
    local function enable()
        if state.Enabled then return end
        state.Enabled = true
        Settings.Noclip = true
        if state.Conn then state.Conn:Disconnect() end
        state.Conn = RunService.Stepped:Connect(onStepped)
    end
    local function disable()
        if not state.Enabled then return end
        state.Enabled = false
        Settings.Noclip = false
        if state.Conn then
            state.Conn:Disconnect()
            state.Conn = nil
        end
        for part, origCanCollide in pairs(state.DisabledWalls) do
            if part and part.Parent then
                pcall(function() part.CanCollide = origCanCollide end)
            end
        end
        state.DisabledWalls = {}
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then part.CanCollide = true end
            end
        end
    end
    return {
        Set = function(v)
            if v then
                enable()
            else
                disable()
            end
            return state.Enabled
        end,
        Get = function()
            return state.Enabled
        end,
        RestoreWalls = restoreWalls,
    }
end)()

--========================================================--
-- TASE BYPASS
--========================================================--

local TaseBypass = (function()
    local TASE_ANIMS = { ["rbxassetid://279227693"] = true, ["rbxassetid://279229192"] = true }
    local DEFAULT_SPEED = 16
    local DEFAULT_JUMP  = 7.2
    local Enabled = false
    local humanoid  = nil
    local lastSpeed = DEFAULT_SPEED
    local lastJump  = DEFAULT_JUMP
    local eventConns    = {}
    local humanoidConns = {}
    local charAddedConn = nil
    local PlayerTased = nil
    do
        local GunRemotes = ReplicatedStorage:FindFirstChild("GunRemotes")
        if GunRemotes then PlayerTased = GunRemotes:FindFirstChild("PlayerTased") end
    end
    local function clearTable(t)
        for _, c in ipairs(t) do
            if c and type(c.Disconnect) == "function" then
                pcall(function() c:Disconnect() end)
            end
        end
        table.clear(t)
    end
    local function enableBackpack()
        if LocalPlayer:GetAttribute("BackpackEnabled") ~= true then LocalPlayer:SetAttribute("BackpackEnabled", true) end
    end
    local function setupCharacter(character)
        if not character or not Enabled then return end
        local hum = character:FindFirstChildOfClass("Humanoid")
            or character:WaitForChild("Humanoid", 5)
        if not hum then return end
        if not Enabled then return end
        humanoid = hum
        if hum.WalkSpeed > 0 then lastSpeed = hum.WalkSpeed end
        if hum.JumpHeight > 0 then lastJump  = hum.JumpHeight end
        clearTable(humanoidConns)
        humanoidConns[#humanoidConns + 1] =
            hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
                if hum.WalkSpeed > 0 then lastSpeed = hum.WalkSpeed end
            end)
        humanoidConns[#humanoidConns + 1] =
            hum:GetPropertyChangedSignal("JumpHeight"):Connect(function()
                if hum.JumpHeight > 0 then lastJump = hum.JumpHeight end
            end)
    end
    local function fixTase()
        if not Enabled then return end
        local hum = humanoid
        if not hum or not hum.Parent or hum.Health <= 0 then return end
        if hum.WalkSpeed == 0 and hum.JumpHeight == 0 then
            hum.WalkSpeed  = lastSpeed
            hum.JumpHeight = lastJump
        end
        for _, track in ipairs(hum:GetPlayingAnimationTracks()) do
            local anim = track.Animation
            if anim and TASE_ANIMS[anim.AnimationId] then track:Stop(0) end
        end
        enableBackpack()
    end
    local function enable()
        if Enabled then return end
        Enabled = true
        humanoid  = nil
        lastSpeed = DEFAULT_SPEED
        lastJump  = DEFAULT_JUMP
        clearTable(humanoidConns)
        if PlayerTased then
            eventConns[#eventConns + 1] = PlayerTased.OnClientEvent:Connect(function()
                task.defer(fixTase)
            end)
        end
        eventConns[#eventConns + 1] =
            LocalPlayer:GetAttributeChangedSignal("BackpackEnabled"):Connect(function()
                if Enabled and LocalPlayer:GetAttribute("BackpackEnabled") ~= true then enableBackpack() end
            end)
        charAddedConn = LocalPlayer.CharacterAdded:Connect(function(c)
            humanoid = nil
            task.spawn(function()
                setupCharacter(c)
                enableBackpack()
            end)
        end)
        if LocalPlayer.Character then
            task.spawn(function()
                setupCharacter(LocalPlayer.Character)
                enableBackpack()
            end)
        end
    end
    local function disable()
        if not Enabled then return end
        Enabled = false
        clearTable(eventConns)
        clearTable(humanoidConns)
        if charAddedConn then
            charAddedConn:Disconnect()
            charAddedConn = nil
        end
        humanoid = nil
    end
    return {
        Set = function(v)
            if v == true then
                enable()
            else
                disable()
            end
            return Enabled
        end,
        Get = function()
            return Enabled
        end,
    }
end)()

--========================================================--
-- FE INVISIBLE
--========================================================--

local FEInvisible = (function()
    local state = { Enabled = false, Shifted = false, DownOffset = nil, AnimTrack = nil, HeartbeatConn = nil, Highlight = nil, Saved = {}, RenderKey = "FEInvisibleRenderStep" }
    local function isAlive()
        local _, hum = getCharacter()
        return hum ~= nil and hum.Health > 0
    end
    local function tweenProp(inst, goal)
        TweenService:Create(inst, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
    end
    local function restoreRigUp()
        if not state.Shifted then return end
        local _, _, root = getCharacter()
        if root and state.DownOffset then root.CFrame = root.CFrame * state.DownOffset:Inverse() end
        state.Shifted = false
        state.DownOffset = nil
        if state.AnimTrack then state.AnimTrack:AdjustWeight(0.001) end
    end
    local function shiftRigDown()
        if not state.Enabled or state.Shifted or not isAlive() then return end
        local _, hum, root = getCharacter()
        if not hum or not root or hum.SeatPart then return end
        local isR15 = hum.RigType == Enum.HumanoidRigType.R15
        local dy = hum.HipHeight + root.Size.Y * 0.5 - 1
        local pitch = math.rad(isR15 and 180 or 90)
        local downOffset = CFrame.new(0, -dy, 0) * CFrame.Angles(pitch, 0, 0)
        state.DownOffset = downOffset
        state.Shifted = true
        root.CFrame = root.CFrame * downOffset
        if state.AnimTrack then state.AnimTrack:AdjustWeight(100) end
    end
    local function cleanup()
        restoreRigUp()
        if state.HeartbeatConn then state.HeartbeatConn:Disconnect(); state.HeartbeatConn = nil end
        pcall(function() RunService:UnbindFromRenderStep(state.RenderKey) end)
        if state.AnimTrack then
            pcall(function() state.AnimTrack:Stop(0); state.AnimTrack:Destroy() end)
            state.AnimTrack = nil
        end
        state.Saved = {}
        state.Shifted = false
        state.DownOffset = nil
        if state.Highlight then
            local h = state.Highlight
            state.Highlight = nil
            tweenProp(h, { OutlineTransparency = 1 })
            task.delay(0.35, function() pcall(function() h:Destroy() end) end)
        end
    end
    local function enable()
        if state.Enabled or not isAlive() then return end
        local char, hum = getCharacter()
        if not char or not hum then return end
        state.Enabled = true
        state.Shifted = false
        state.DownOffset = nil
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") then
                state.Saved[d] = state.Saved[d] or d.Transparency
                tweenProp(d, { Transparency = 0.99 })
            end
        end
        if not state.Highlight then
            local h = mk("Highlight", { Name = "FEInvisibleGhostOutline", FillTransparency = 1, OutlineColor = Color3.new(1, 1, 1), OutlineTransparency = 1, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Adornee = char }, char)
            tweenProp(h, { OutlineTransparency = 0.1 })
            state.Highlight = h
        end
        local isR15 = hum.RigType == Enum.HumanoidRigType.R15
        local anim = mk("Animation", { AnimationId = "rbxassetid://" .. (isR15 and "18665825805" or "215384594") })
        local animator = hum:FindFirstChildOfClass("Animator") or mk("Animator", nil, hum)
        state.AnimTrack = animator:LoadAnimation(anim)
        state.AnimTrack.Priority = Enum.AnimationPriority.Action4
        state.AnimTrack:Play(0, 0.001, 0)
        anim:Destroy()
        task.delay(0, function() if state.AnimTrack then state.AnimTrack.TimePosition = isR15 and 1.95 or 0.4 end end)
        pcall(function() RunService:UnbindFromRenderStep(state.RenderKey) end)
        RunService:BindToRenderStep(state.RenderKey, Enum.RenderPriority.Camera.Value - 1, restoreRigUp)
        state.HeartbeatConn = RunService.Heartbeat:Connect(shiftRigDown)
    end
    local function disable()
        if not state.Enabled then return end
        state.Enabled = false
        for inst, val in pairs(state.Saved) do
            if inst and inst.Parent then tweenProp(inst, { Transparency = val }) end
        end
        cleanup()
    end
    LocalPlayer.CharacterAdded:Connect(function()
        if not state.Enabled then return end
        state.Enabled = false
        cleanup()
        task.wait(0.2)
        enable()
    end)
    return {
        Set = function(v) if v then enable() else disable() end; return state.Enabled end,
        Get = function() return state.Enabled end,
    }
end)()

local AntiInvis = (function()
    local state = { Enabled = false, Conn = nil, RenderConn = nil, Revealed = {} }
    local function hasInvisAnim(hum)
        local animator = hum and hum:FindFirstChildOfClass("Animator")
        if not animator then return false end
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            local id = track.Animation and tostring(track.Animation.AnimationId) or ""
            if id:find("18665825805") or id:find("215384594") then return true, track end
        end
        return false
    end
    local function removeReveal(player)
        local data = state.Revealed[player]
        if not data then return end
        if data.Highlight and data.Highlight.Parent then pcall(function() data.Highlight:Destroy() end) end
        for _, b in pairs(data.Adornments or {}) do
            if b and b.Parent then pcall(function() b:Destroy() end) end
        end
        for part, orig in pairs(data.Saved or {}) do
            if part and part.Parent then
                pcall(function() part.Transparency = orig; part.LocalTransparencyModifier = 0 end)
            end
        end
        state.Revealed[player] = nil
    end
    local function fixRigAndShow(char, root, hum, saved)
        local torso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
        local animator = hum:FindFirstChildOfClass("Animator")
        if animator and torso then
            local sunk = (root.Position.Y - torso.Position.Y) > 2.5
            for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
                local id = track.Animation and tostring(track.Animation.AnimationId) or ""
                if sunk or id:find("18665825805") or id:find("215384594") then
                    pcall(function() track:Stop(0); track:AdjustWeight(0, 0) end)
                end
            end
            local rj = root:FindFirstChild("RootJoint") or torso:FindFirstChild("RootJoint")
            if rj then
                rj.Transform = CFrame.identity
                rj.C0 = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
                rj.C1 = rj.C0
            end
            if root.Position.Y > -10 and sunk then torso.CFrame = root.CFrame end
        end
        for _, d in ipairs(char:GetDescendants()) do
            if (d:IsA("BasePart") and d.Name ~= "HumanoidRootPart") or d:IsA("Decal") then
                if saved and saved[d] == nil then saved[d] = d.Transparency end
                d.Transparency = 0
                d.LocalTransparencyModifier = 0
            end
        end
    end
    local function revealPlayer(player)
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not root or not hum or hum.Health <= 0 then removeReveal(player); return end
        local data = state.Revealed[player]
        if not data then
            data = { Saved = {}, Adornments = {} }
            state.Revealed[player] = data
        end
        fixRigAndShow(char, root, hum, data.Saved)
        for _, part in ipairs(char:GetChildren()) do
            if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                local existing = data.Adornments[part]
                if not existing or not existing.Parent then
                    data.Adornments[part] = mk("BoxHandleAdornment", { Name = "AntiInvisCham", Adornee = part, AlwaysOnTop = true, ZIndex = 10, Size = part.Size + Vector3.new(0.06, 0.06, 0.06), Color3 = Color3.fromRGB(255, 30, 200), Transparency = 0.35 }, part)
                end
            end
        end
        if not data.Highlight or not data.Highlight.Parent then
            pcall(function()
                data.Highlight = mk("Highlight", { Name = "AntiInvisHighlight", Adornee = char, FillColor = Color3.fromRGB(255, 30, 200), FillTransparency = 0.25, OutlineColor = Color3.new(1, 1, 1), OutlineTransparency = 0, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop }, char)
            end)
        end
    end
    local function isInvisible(player)
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hum or hum.Health <= 0 then return false end
        for _, name in ipairs({ "Torso", "UpperTorso", "Head" }) do
            local p = char:FindFirstChild(name)
            if p and p.Transparency > 0.75 then return true end
        end
        if hasInvisAnim(hum) then return true end
        local root = char:FindFirstChild("HumanoidRootPart")
        local torso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
        return root and (root.Position.Y < -5 or (torso and (root.Position.Y - torso.Position.Y) > 2.5)) or false
    end
    local lastScan = 0
    local function setEnabled(v)
        if v == state.Enabled then return state.Enabled end
        state.Enabled = v
        if state.Conn then state.Conn:Disconnect(); state.Conn = nil end
        if state.RenderConn then state.RenderConn:Disconnect(); state.RenderConn = nil end
        if v then
            state.Conn = RunService.Heartbeat:Connect(function()
                local now = os.clock()
                if now - lastScan < 0.2 then return end
                lastScan = now
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LocalPlayer then
                        if isInvisible(p) then revealPlayer(p) else removeReveal(p) end
                    end
                end
            end)
            state.RenderConn = RunService.RenderStepped:Connect(function()
                for p, data in pairs(state.Revealed) do
                    local c = p.Character
                    local r = c and c:FindFirstChild("HumanoidRootPart")
                    local h = c and c:FindFirstChildOfClass("Humanoid")
                    if not c or not r or not h or h.Health <= 0 then
                        removeReveal(p)
                    else
                        fixRigAndShow(c, r, h, nil)
                    end
                end
            end)
        else
            for p in pairs(state.Revealed) do removeReveal(p) end
            state.Revealed = {}
        end
        return state.Enabled
    end
    return { Set = setEnabled, Get = function() return state.Enabled end, CleanupPlayer = removeReveal }
end)()

--========================================================--
-- AUTO SPRINT
--========================================================--

local SprintState = { ShiftHeld = false }
trackConn(UserInputService.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Keyboard
       and (input.KeyCode == Enum.KeyCode.LeftShift
         or input.KeyCode == Enum.KeyCode.RightShift) then
        SprintState.ShiftHeld = true
    end
end))
trackConn(UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Keyboard
       and (input.KeyCode == Enum.KeyCode.LeftShift
         or input.KeyCode == Enum.KeyCode.RightShift) then
        SprintState.ShiftHeld = false
    end
end))

local function updateSprint()
    local Character = LocalPlayer.Character
    if not Character then return end
    local Humanoid = Character:FindFirstChildOfClass("Humanoid")
    if not Humanoid or Humanoid.Health <= 0 then return end
    if Settings.Underground then
        local ug = tonumber(Settings.UndergroundSpeed) or 20
        if math.abs(Humanoid.WalkSpeed - ug) > 0.05 then Humanoid.WalkSpeed = ug end
        return
    end
    local base = tonumber(Settings.DefaultSpeed) or 16
    local speed = (Settings.AutoSprint or (SprintState and SprintState.ShiftHeld)) and (base + 8) or base
    if math.abs(Humanoid.WalkSpeed - speed) > 0.05 then Humanoid.WalkSpeed = speed end
end

--========================================================--
-- BYPASS ANTIJUMP
--========================================================--

local function updateJump()
    local StarterPlayer = game:GetService("StarterPlayer")
    local StarterScripts = StarterPlayer:FindFirstChild("StarterCharacterScripts")
    if StarterScripts then
        local starterAntiJump = StarterScripts:FindFirstChild("AntiJump")
        if starterAntiJump then starterAntiJump.Disabled = true end
    end
    local char = LocalPlayer.Character
    if char then
        local activeAntiJump = char:FindFirstChild("AntiJump")
        if activeAntiJump then activeAntiJump.Disabled = true end
    end
end
LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(0.1)
    local activeAntiJump = char:FindFirstChild("AntiJump")
    if activeAntiJump then activeAntiJump.Disabled = true end
    char.ChildAdded:Connect(function(child)
        if (child.Name == "AntiJump") and (child:IsA("Script") or child:IsA("LocalScript")) then child.Disabled = true end
    end)
end)

--========================================================--
-- ANTI-AFK
--========================================================--
trackConn(LocalPlayer.Idled:Connect(function()
    if not Settings.AntiAFK then return end
    pcall(function()
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end)
end))

--========================================================--
-- INF JUMP
--========================================================--

local InfJumpState = { SpaceHeld = false, JumpConn = nil, HeartbeatConn = nil, InputBeganConn = nil, InputEndedConn = nil, FocusConn = nil }

local function applyInfJumpImpulse()
    if not Settings.InfJump or UserInputService:GetFocusedTextBox() then return end
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if root and hum and hum.Health > 0 then
        local jumpVel = math.max(Settings.JumpPower or 50, 50)
        pcall(function()
            root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, jumpVel, root.AssemblyLinearVelocity.Z)
        end)
        pcall(function() root.Velocity = Vector3.new(root.Velocity.X, jumpVel, root.Velocity.Z) end)
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
    end
end
InfJumpState.InputBeganConn = UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.KeyCode == Enum.KeyCode.Space then InfJumpState.SpaceHeld = true end
end)
InfJumpState.InputEndedConn = UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.Space then InfJumpState.SpaceHeld = false end
end)
InfJumpState.FocusConn = UserInputService.TextBoxFocused:Connect(function()
    InfJumpState.SpaceHeld = false
end)
InfJumpState.JumpConn = UserInputService.JumpRequest:Connect(function()
    if not Settings.InfJump then return end
    applyInfJumpImpulse()
end)
InfJumpState.HeartbeatConn = RunService.Heartbeat:Connect(function()
    if not Settings.InfJump then return end
    if UserInputService:GetFocusedTextBox() then return end
    local isDown = false
    pcall(function() isDown = UserInputService:IsKeyDown(Enum.KeyCode.Space) end)
    if InfJumpState.SpaceHeld or isDown then applyInfJumpImpulse() end
end)

--========================================================--
-- RETURN ON DEATH
--========================================================--

local IsRespawning = false
local IsGrabbingWeapon = false
local IsTeleportingToDeath = false

local function hasAnyGun()
    local char, bp = LocalPlayer.Character, LocalPlayer:FindFirstChild("Backpack")
    for _, container in ipairs({ char, bp }) do
        if container then
            for _, c in ipairs(container:GetChildren()) do
                if isGun(c) then return true, c end
            end
        end
    end
    return false, nil
end

local function obtainWeapon(primaryName, fallbackName)
    if IsGrabbingWeapon or IsRespawning or IsTeleportingToDeath then return false end
    IsGrabbingWeapon = true
    local _, hum, root = getCharacter()
    if not root or not hum or hum.Health <= 0 then
        IsGrabbingWeapon = false
        return false
    end
    local targetName = primaryName or "AK-47"
    local giver = getGiverByWeaponName(targetName)
    if not giver and fallbackName then
        targetName = fallbackName
        giver = getGiverByWeaponName(fallbackName)
    end
    if not giver then
        giver = getGiverByWeaponName("AK-47") or getGiverByWeaponName("Remington") or getGiverByWeaponName("MP5")
        targetName = "AK-47"
    end
    if not giver or not giver:IsA("BasePart") then
        IsGrabbingWeapon = false
        return false
    end
    local savedCF = root.CFrame
    local offset = Vector3.new(0, 3, 2)
    root.CFrame = giver.CFrame + offset
    local bv = mk("BodyVelocity", { MaxForce = Vector3.new(1e6, 1e6, 1e6), Velocity = -offset.Unit * 50 }, root)
    pcall(function()
        if firetouchinterest then
            firetouchinterest(root, giver, 0)
            task.wait(0.05)
            firetouchinterest(root, giver, 1)
        end
    end)
    task.wait(0.35)
    if bv.Parent then bv:Destroy() end
    root.CFrame = savedCF
    resetVel(root)
    pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
    task.wait(0.2)
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if bp and hum then
        local found
        for _, item in ipairs(bp:GetChildren()) do
            if isGun(item) then
                found = item
                if item.Name:lower():find(targetName:lower()) then break end
            end
        end
        if found then hum:EquipTool(found) end
    end
    IsGrabbingWeapon = false
    return true
end

--========================================================--
-- QUICK RESPAWN & RETURN ON DEATH
--========================================================--

local RespawnState = { LastAliveCF = nil, LastTeamName = nil, Busy = false, HasDied = false }

local function showTeamSelect(visible)
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local home = pg and pg:FindFirstChild("Home")
    if not home then return end
    home.Enabled = true
    local intro = home:FindFirstChild("IntroFrame") or home:FindFirstChild("intro") or home:FindFirstChild("TeamSelect")
    if intro then intro.Visible = visible end
end

local function fixUI()
    if not LocalPlayer.Team or LocalPlayer.Team.Name == "Neutral" then
        showTeamSelect(true)
        return
    end
    local _, hum = getCharacter()
    local cam = workspace.CurrentCamera
    if hum and cam then
        cam.CameraType = Enum.CameraType.Custom
        cam.CameraSubject = hum
    end
    if IsRespawning or Settings.QuickRespawn then showTeamSelect(false) end
    pcall(function() LocalPlayer:SetAttribute("BackpackEnabled", true) end)
end

local function isTeamFull(teamName)
    if teamName ~= "Guards" then return false end
    local team = Teams:FindFirstChild("Guards")
    if not team then return false end
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local home = pg and pg:FindFirstChild("Home")
    local ts = home and (home:FindFirstChild("TeamSelectFrame") or home:FindFirstChild("TeamSelect") or home:FindFirstChild("Teams"))
    local btn = ts and (ts:FindFirstChild("Guards") or ts:FindFirstChild("Guard"))
    local fullLbl = btn and btn:FindFirstChild("Full")
    if fullLbl and fullLbl:IsA("GuiObject") and fullLbl.Visible then return true end
    local maxGuards = math.clamp(math.floor(#Players:GetPlayers() / 3), 3, 8)
    local count = #team:GetPlayers() - (LocalPlayer.Team == team and 1 or 0)
    return count >= math.min(maxGuards, 8)
end

local function waitForTeam(teamName, timeout)
    local deadline = os.clock() + (timeout or 0.35)
    while os.clock() < deadline do
        if LocalPlayer.Team and LocalPlayer.Team.Name == teamName then return true end
        task.wait(0.02)
    end
    return false
end

local function changeTeam(teamName, silent)
    local colors = { Inmates = "Bright orange", Guards = "Bright blue", Neutral = "Medium stone grey" }
    local targetColor = colors[teamName]
    if not targetColor then return false end
    local curTeam = LocalPlayer.Team and LocalPlayer.Team.Name or ""
    if curTeam == teamName then
        if not silent and UI and UI.Notify then
            UI:Notify({ Title = "Team Switcher", Content = "Already on " .. teamName .. " team!", Duration = 2 })
        end
        return true
    end
    local wsRemote = workspace:FindFirstChild("Remote")
    local teamEvent = wsRemote and wsRemote:FindFirstChild("TeamEvent")
    local loadChar = wsRemote and wsRemote:FindFirstChild("loadchar")
    if not teamEvent then return false end
    if teamName == "Guards" and isTeamFull("Guards") then
        if not silent and UI and UI.Notify then
            UI:Notify({ Title = "Team Switcher", Content = "Guards team is full!", Duration = 3, Type = "warn" })
        end
        return false
    end
    if teamName == "Neutral" then
        pcall(function() teamEvent:FireServer("Medium stone grey") end)
        task.defer(showTeamSelect, true)
        return true
    end
    if curTeam ~= "Neutral" then
        pcall(function() teamEvent:FireServer("Medium stone grey") end)
        waitForTeam("Neutral", 0.5)
    end
    pcall(function() teamEvent:FireServer(targetColor) end)
    task.wait(0.04)
    if loadChar then
        pcall(function() loadChar:InvokeServer(LocalPlayer) end)
        pcall(function() loadChar:InvokeServer(nil, targetColor) end)
    end
    local repRemotes = ReplicatedStorage:FindFirstChild("Remotes")
    local req = repRemotes and repRemotes:FindFirstChild("RequestTeamChange")
    if req then
        local tObj = Teams:FindFirstChild(teamName)
        if tObj then pcall(function() req:InvokeServer(tObj, 1) end) end
    end
    waitForTeam(teamName, 1.2)
    fixUI()
    if not silent and UI and UI.Notify then
        local switched = LocalPlayer.Team and LocalPlayer.Team.Name == teamName
        UI:Notify({ Title = "Team Switcher", Content = switched and ("Switched to " .. teamName .. " team!") or ("Requested switch to " .. teamName), Duration = switched and 2.5 or 2, Type = switched and "success" or nil })
    end
    return true
end

local function doFastRespawn()
    if RespawnState.Busy or IsRespawning then return end
    local oldTeam = RespawnState.LastTeamName or (LocalPlayer.Team and LocalPlayer.Team.Name) or "Inmates"
    if oldTeam == "Criminals" or oldTeam == "Neutral" or isTeamFull(oldTeam) then oldTeam = "Inmates" end
    RespawnState.Busy, IsRespawning = true, true
    local safety = task.delay(3.5, function()
        if RespawnState.Busy or IsRespawning then
            RespawnState.Busy, IsRespawning = false, false
            fixUI()
        end
    end)
    task.spawn(function()
        for _ = 1, 2 do
            changeTeam("Neutral")
            waitForTeam("Neutral", 0.35)
            task.wait(0.04)
            changeTeam(oldTeam)
            if waitForTeam(oldTeam, 0.4) then break end
            task.wait(0.05)
        end
        if LocalPlayer.Team and LocalPlayer.Team.Name == "Neutral" then
            changeTeam("Inmates")
            waitForTeam("Inmates", 0.4)
        end
        local deadline = os.clock() + 2.5
        while os.clock() < deadline do
            local _, h, r = getCharacter()
            if r and h and h.Health > 0 and LocalPlayer.Team and LocalPlayer.Team.Name ~= "Neutral" then break end
            task.wait(0.02)
        end
        fixUI()
        pcall(task.cancel, safety)
        RespawnState.Busy, IsRespawning = false, false
    end)
end

local function handleReturnOnDeath(char)
    if not Settings.ReturnOnDeath or not LocalPlayer.Team or LocalPlayer.Team.Name == "Neutral" then
        RespawnState.HasDied = false
        return
    end
    task.spawn(function()
        local limit = os.clock() + 4
        while os.clock() < limit and IsRespawning do task.wait(0.03) end
        local root = char:WaitForChild("HumanoidRootPart", 4)
        local hum = char:WaitForChild("Humanoid", 4)
        if not root or not hum or hum.Health <= 0 then RespawnState.HasDied = false; return end
        if LocalPlayer.Team and LocalPlayer.Team.Name:lower():find("crim") then
            local ffLimit = os.clock() + 15
            while char:FindFirstChildOfClass("ForceField") and os.clock() < ffLimit do
                task.wait(0.1)
                if not char.Parent or hum.Health <= 0 then RespawnState.HasDied = false; return end
            end
            task.wait(0.3)
        end
        local cf = RespawnState.LastAliveCF
        if cf then
            IsTeleportingToDeath = true
            root.CFrame = cf
            resetVel(root)
            root.Anchored = true
            task.wait(0.06)
            if root.Parent then
                root.Anchored = false
                root.CFrame = cf
                resetVel(root)
            end
            task.wait(0.04)
            IsTeleportingToDeath = false
        end
        RespawnState.HasDied = false
    end)
end

local function onPlayerDied()
    if not LocalPlayer.Team or LocalPlayer.Team.Name == "Neutral" then return end
    if RespawnState.HasDied or RespawnState.Busy or IsRespawning then return end
    RespawnState.HasDied = true
    if Settings.QuickRespawn then task.spawn(doFastRespawn) end
end

local function hookRespawnCharacter(char)
    if RespawnState.DiedConn then RespawnState.DiedConn:Disconnect() end
    if RespawnState.HeartbeatConn then RespawnState.HeartbeatConn:Disconnect() end
    local hum = char:WaitForChild("Humanoid", 5)
    local root = char:WaitForChild("HumanoidRootPart", 5)
    if not hum or not root then return end
    RespawnState.HeartbeatConn = RunService.Heartbeat:Connect(function()
        if (not Settings.QuickRespawn and not Settings.ReturnOnDeath) or RespawnState.Busy or IsRespawning or IsGrabbingWeapon or IsTeleportingToDeath then return end
        if hum.Health > 0 and root.Parent then
            if root.Position.Y > -50 then RespawnState.LastAliveCF = root.CFrame end
            if LocalPlayer.Team and LocalPlayer.Team.Name ~= "Neutral" then RespawnState.LastTeamName = LocalPlayer.Team.Name end
        elseif hum.Health <= 0 and not RespawnState.HasDied then
            onPlayerDied()
        end
    end)
    RespawnState.DiedConn = hum.Died:Connect(onPlayerDied)
end
RespawnState.CharAddedConn = LocalPlayer.CharacterAdded:Connect(function(newChar)
    task.wait(0.05)
    if not LocalPlayer.Team or LocalPlayer.Team.Name == "Neutral" then
        RespawnState.HasDied = false
        showTeamSelect(true)
        return
    end
    if Settings.QuickRespawn or IsRespawning then fixUI() end
    handleReturnOnDeath(newChar)
    hookRespawnCharacter(newChar)
end)
LocalPlayer:GetPropertyChangedSignal("Team"):Connect(function()
    if not LocalPlayer.Team or LocalPlayer.Team.Name == "Neutral" then
        RespawnState.Busy, IsRespawning, RespawnState.HasDied, IsTeleportingToDeath = false, false, false, false
        task.defer(showTeamSelect, true)
    end
end)
if LocalPlayer.Character then hookRespawnCharacter(LocalPlayer.Character) end

local QuickRespawn = {
    Set = function(v)
        Settings.QuickRespawn = v
        if v and LocalPlayer.Team and LocalPlayer.Team.Name ~= "Neutral" then RespawnState.LastTeamName = LocalPlayer.Team.Name end
        return v
    end,
    Get = function() return Settings.QuickRespawn end,
    RespawnNow = doFastRespawn,
}

local ReturnOnDeath = {
    Set = function(v) Settings.ReturnOnDeath = v; return v end,
    Get = function() return Settings.ReturnOnDeath end,
}

local AutoWeapon = (function()
    local state = { Enabled = false, LastWeapon = "AK-47", HbConn = nil, CharConn = nil, IsDead = false }
    local function grabOnSpawn()
        task.spawn(function()
            local deadline = os.clock() + 12
            while os.clock() < deadline do
                local _, h, r = getCharacter()
                local waitDeathTp = Settings.ReturnOnDeath and RespawnState.LastAliveCF and (IsTeleportingToDeath or RespawnState.HasDied)
                if h and r and h.Health > 0 and not IsRespawning and not IsTeleportingToDeath and not IsGrabbingWeapon and not waitDeathTp then
                    task.wait(0.12)
                    if not hasAnyGun() then obtainWeapon(state.LastWeapon or "AK-47", "Remington 870") end
                    break
                end
                task.wait(0.05)
            end
            state.IsDead = false
        end)
    end
    local function setEnabled(v)
        if v == state.Enabled then return state.Enabled end
        state.Enabled = v
        Settings.AutoWeapon = v
        if state.HbConn then state.HbConn:Disconnect(); state.HbConn = nil end
        if state.CharConn then state.CharConn:Disconnect(); state.CharConn = nil end
        state.IsDead = false
        if v then
            state.HbConn = RunService.Heartbeat:Connect(function()
                if not state.Enabled then return end
                local char, hum = getCharacter()
                if hum and hum.Health > 0 then
                    local tool = char:FindFirstChildOfClass("Tool")
                    if tool and isGun(tool) then
                        state.LastWeapon = tool.Name
                    elseif not state.LastWeapon then
                        local _, anyGun = hasAnyGun()
                        if anyGun then state.LastWeapon = anyGun.Name end
                    end
                elseif hum and hum.Health <= 0 and not state.IsDead then
                    state.IsDead = true
                    grabOnSpawn()
                end
            end)
            state.CharConn = LocalPlayer.CharacterAdded:Connect(function()
                if state.Enabled then grabOnSpawn() end
            end)
        end
        return state.Enabled
    end
    return { Set = setEnabled, Get = function() return state.Enabled end }
end)()

--========================================================--
-- TARGET KILLER
--========================================================--

local function isSameTeam(p1, p2)
    if not p1 or not p2 then return false end
    if p1.Team and p2.Team then
        if p1.Team == p2.Team or p1.Team.Name:lower() == p2.Team.Name:lower() then return true end
    end
    if not p1.Neutral and not p2.Neutral and p1.TeamColor and p2.TeamColor and p1.TeamColor == p2.TeamColor then return true end
    local a1, a2 = p1:GetAttribute("Team"), p2:GetAttribute("Team")
    if a1 ~= nil and a2 ~= nil and a1 == a2 then return true end
    return false
end

local function isUnkillableTarget(p)
    if not p or p == LocalPlayer then return true end
    if isSameTeam(LocalPlayer, p) then return true end
    if p.Neutral or not p.Team or p.Team.Name == "Neutral" then return true end
    return false
end

local function getShootEvent()
    local ws = workspace:FindFirstChild("GunRemotes")
    if ws and ws:FindFirstChild("ShootEvent") then return ws.ShootEvent end
    local rs = ReplicatedStorage:FindFirstChild("GunRemotes")
    return (rs and rs:FindFirstChild("ShootEvent")) or ReplicatedStorage:FindFirstChild("ShootEvent")
end

local function getGunTracers()
    local sm = ReplicatedStorage:FindFirstChild("SharedModules")
    local gt = sm and sm:FindFirstChild("GunTracers")
    if not gt then
        for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
            if d:IsA("ModuleScript") and d.Name == "GunTracers" then gt = d; break end
        end
    end
    if not gt then return nil end
    local ok, mod = pcall(require, gt)
    return ok and mod or nil
end

local function predictAimPosition(targetPart)
    if not targetPart then return nil end
    local pos = targetPart.Position
    local char = targetPart.Parent
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local velPart = (hrp and hrp:IsA("BasePart") and hrp) or targetPart
    local vel = velPart.AssemblyLinearVelocity
    local hVel = Vector3.new(vel.X, 0, vel.Z)
    local hSpeed = hVel.Magnitude
    if hSpeed <= 28 and math.abs(vel.Y) <= 22 then
        return pos
    end
    local okPing, pingMs = pcall(function()
        return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    local pingSec = (okPing and tonumber(pingMs)) and (tonumber(pingMs) / 1000) or 0.09
    local lead = math.clamp(pingSec * 0.6, 0.025, 0.085)
    local hOff = hSpeed > 28 and (hVel * lead) or Vector3.new(0, 0, 0)
    if hOff.Magnitude > 3.2 then
        hOff = hOff.Unit * 3.2
    end
    local dy = 0
    if math.abs(vel.Y) > 22 or (hum and (hum:GetState() == Enum.HumanoidStateType.Jumping or hum:GetState() == Enum.HumanoidStateType.Freefall) and hSpeed > 28) then
        local g = workspace.Gravity or 196.2
        dy = math.clamp(vel.Y * lead * 0.45 - 0.25 * g * lead * lead, -1.6, 1.6)
    end
    local headNudge = (targetPart.Name == "Head" and (hSpeed > 32 or math.abs(vel.Y) > 22)) and -0.35 or 0
    return pos + hOff + Vector3.new(0, dy + headNudge, 0)
end

local function fireCleanShootEvent(shootEvent, tool, origin, targetPos, targetPart, bulletCount)
    if not shootEvent or not origin or not targetPos then return false end
    local env = (typeof(getgenv) == "function" and getgenv()) or _G
    if env._NF_MarkLocalShot then env._NF_MarkLocalShot() end
    local count = math.max(1, tonumber(bulletCount) or 1)
    local payload = {}
    local isLegacy = tool and tool:FindFirstChild("GunStates") ~= nil and tool:GetAttribute("ToolType") ~= "Gun"
    if isLegacy then
        local dir = targetPos - origin
        local cf, ray, dist = CFrame.new(origin, targetPos), Ray.new(origin, dir), dir.Magnitude
        for i = 1, count do
            payload[i] = { RayObject = ray, Distance = dist, Cframe = cf, Hit = targetPart }
        end
        env._NF_InternalFire = true
        pcall(function() shootEvent:FireServer(payload, tool) end)
        env._NF_InternalFire = false
    else
        for i = 1, count do
            payload[i] = { origin, targetPos, targetPart }
        end
        env._NF_InternalFire = true
        pcall(function() shootEvent:FireServer(payload) end)
        env._NF_InternalFire = false
    end
    return true
end

local TargetKiller = (function()
    local state = {
        Enabled = false,
        TargetPlayer = nil,
        TargetChar = nil,
        TargetSpawnTime = 0,
        LastCFrame = nil,
        LoopConn = nil,
        Busy = false,
        Resetting = false,
        LastAttack = 0,
        BaseCooldown = 0.08,
        HoldingAntiKill = false,
        ShotHoldUntil = 0,
        ShotStage = "idle",
        SettleStart = 0,
        BurstOffset = nil,
        ReloadUntil = 0,
        ReloadingGun = nil,
        SpectatingTarget = false,
        ShotCounts = setmetatable({}, { __mode = "k" }),
        OrbitAngle = 0,
        BlinkAngle = 0,
        AnchorGroundY = nil,
        LastGrabAttempt = 0,
        LastReloadAttempt = 0,
        LastTeamWarn = 0,
        LastShieldWarn = 0,
    }
    local WEAPON_PRIORITY = { ["AK-47"] = 1, ["AK47"] = 1, ["M4A1"] = 2, ["MP5"] = 3, ["Remington 870"] = 4, ["Shotgun"] = 4, ["M9"] = 5 }
    local function matchesPreference(toolName, preferred)
        local nameLower = tostring(toolName):lower()
        local prefLower = tostring(preferred):lower()
        if nameLower == prefLower or (prefLower:find("ak") and nameLower:find("ak")) then return true end
        if (prefLower:find("remington") or prefLower:find("shotgun"))
            and (nameLower:find("remington") or nameLower:find("shotgun")) then
            return true
        end
        return false
    end
    local function equipGun(allowFallback)
        local char, hum = getCharacter()
        local backpack = LocalPlayer:FindFirstChild("Backpack")
        if not char or not backpack then return nil end
        local preferredWeapon = Settings.TargetKillerWeapon or "AK-47"
        local currentTool = char:FindFirstChildOfClass("Tool")
        if preferredWeapon ~= "Equipped / Any" then
            if isGun(currentTool) and matchesPreference(currentTool.Name, preferredWeapon) then return currentTool end
            for _, item in ipairs(backpack:GetChildren()) do
                if isGun(item) and matchesPreference(item.Name, preferredWeapon) then
                    if hum then hum:EquipTool(item) end
                    return item
                end
            end
            if not allowFallback then return nil end
        end
        if isGun(currentTool) then return currentTool end
        local bestGun = nil
        local bestPriority = math.huge
        for _, item in ipairs(backpack:GetChildren()) do
            if isGun(item) then
                local priority = WEAPON_PRIORITY[item.Name] or 50
                if priority < bestPriority then
                    bestPriority = priority
                    bestGun = item
                end
            end
        end
        if bestGun and hum then hum:EquipTool(bestGun) end
        return bestGun
    end
    local function restoreAutoRotate()
        local _, hum = getCharacter()
        if hum then
            pcall(function() hum.AutoRotate = true end)
        end
    end
    local function syncTargetCamera(targetHum, shouldSpectate)
        local cam = Workspace.CurrentCamera
        if not cam then return end
        if Settings.AntiKillTarget and Settings.AntiKillFreecam then
            state.SpectatingTarget = false
            return
        end
        if shouldSpectate and targetHum and targetHum.Health > 0 then
            if cam.CameraSubject ~= targetHum then cam.CameraSubject = targetHum end
            state.SpectatingTarget = true
        elseif state.SpectatingTarget then
            state.SpectatingTarget = false
            local _, myHum = getCharacter()
            if myHum and cam.CameraSubject ~= myHum then cam.CameraSubject = myHum end
        end
    end
    local function resetPosition()
        state.HoldingAntiKill = false
        state.ShotStage = "idle"
        state.ShotHoldUntil = 0
        syncTargetCamera(nil, false)
        restoreAutoRotate()
        local savedCFrame = state.LastCFrame
        state.LastCFrame = nil
        if Settings.AntiKillTarget then
            state.Resetting = false
            return
        end
        local _, hum, root = getCharacter()
        if savedCFrame and root then
            state.Resetting = true
            if Noclip and Noclip.RestoreWalls then pcall(Noclip.RestoreWalls) end
            root.Anchored = true
            root.CFrame = savedCFrame + Vector3.new(0, 1.0, 0)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            if hum then
                pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
            end
            task.delay(0.06, function()
                if Noclip and Noclip.RestoreWalls then pcall(Noclip.RestoreWalls) end
                if root and root.Parent then
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                    root.Anchored = false
                end
                state.Resetting = false
            end)
        end
    end
    local function buildOrbitRayParams(char, targetChar)
        local rayParams = RaycastParams.new()
        rayParams.FilterType = (Enum.RaycastFilterType and Enum.RaycastFilterType.Exclude) or Enum.RaycastFilterType.Blacklist
        rayParams.RespectCanCollide = true
        local ignoreList = { char, targetChar }
        for _, folderName in ipairs({ "CarContainer", "Cars", "Vehicles" }) do
            local folder = Workspace:FindFirstChild(folderName)
            if folder then table.insert(ignoreList, folder) end
        end
        rayParams.FilterDescendantsInstances = ignoreList
        return rayParams
    end
    local function hasClearShot(char, targetChar, originPos, targetPos)
        local delta = targetPos - originPos
        if delta.Magnitude < 0.25 then return true end
        local hit = Workspace:Raycast(originPos, delta, buildOrbitRayParams(char, targetChar))
        return hit == nil
    end
    local function getFloorY(rayParams, pos)
        local hit = Workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), rayParams)
        return hit and hit.Position.Y or nil
    end
    local function detectSitHead(char, root, targetChar, targetRoot)
        if not root or not targetRoot then return false end
        local rayParams = buildOrbitRayParams(char, targetChar)
        local myFloor = getFloorY(rayParams, root.Position)
        local tgtFloor = getFloorY(rayParams, targetRoot.Position)
        if tgtFloor then
            state.AnchorGroundY = tgtFloor
        elseif myFloor and (not state.AnchorGroundY or root.Position.Y < state.AnchorGroundY + 14) then
            state.AnchorGroundY = myFloor
        elseif not state.AnchorGroundY and state.LastCFrame then
            state.AnchorGroundY = state.LastCFrame.Position.Y - 3
        end
        local dXZ = Vector3.new(targetRoot.Position.X - root.Position.X, 0, targetRoot.Position.Z - root.Position.Z).Magnitude
        if dXZ < 8 and targetRoot.Position.Y > root.Position.Y + 1.0 then return true end
        if not tgtFloor and targetRoot.AssemblyLinearVelocity.Y > 12 then return true end
        if not tgtFloor and state.AnchorGroundY and targetRoot.Position.Y > state.AnchorGroundY + 12 then return true end
        return false
    end
    local function pickOrbitCFrame(char, targetChar, targetRoot, targetHead, sitHeadActive)
        local aimPos = targetHead.Position
        local centerPos = targetRoot and targetRoot.Position or aimPos
        local lookVec = targetHead.CFrame.LookVector
        local rearBaseAngle = math.atan2(-lookVec.Z, -lookVec.X)
        state.OrbitAngle = rearBaseAngle + math.rad(math.random(-75, 75))
        local rayParams = buildOrbitRayParams(char, targetChar)
        local baseY = sitHeadActive and ((state.AnchorGroundY and (state.AnchorGroundY + 2.8)) or (state.LastCFrame and state.LastCFrame.Position.Y) or centerPos.Y) or centerPos.Y
        local chosenPos, fallbackPos, bestFallbackDist = nil, nil, 0
        for _, angleOffsetDeg in ipairs({ 0, 35, -35, 70, -70, 125, -125, 180 }) do
            local orbitAngle = state.OrbitAngle + math.rad(angleOffsetDeg)
            local orbitRadius = sitHeadActive and (math.random(95, 145) / 10) or (math.random(60, 115) / 10)
            local heightOffset = sitHeadActive and (math.random(0, 18) / 10) or (math.random(20, 55) / 10)
            local radialDirection = Vector3.new(math.cos(orbitAngle), 0, math.sin(orbitAngle))
            local candidatePos = Vector3.new(centerPos.X, baseY + heightOffset, centerPos.Z) + radialDirection * orbitRadius
            local floorHit = Workspace:Raycast(candidatePos + Vector3.new(0, 2, 0), Vector3.new(0, -4.5, 0), rayParams)
            if floorHit and candidatePos.Y < floorHit.Position.Y + 2.5 then
                candidatePos = Vector3.new(candidatePos.X, floorHit.Position.Y + 2.5, candidatePos.Z)
            end
            if sitHeadActive and state.AnchorGroundY then
                candidatePos = Vector3.new(candidatePos.X, math.min(candidatePos.Y, state.AnchorGroundY + 5.5), candidatePos.Z)
            end
            local headOffsetVec = (candidatePos + Vector3.new(0, 1.5, 0)) - aimPos
            local bodyOrigin = centerPos + Vector3.new(0, 1.2, 0)
            local bodyOffsetVec = candidatePos - bodyOrigin
            local headSightHit = Workspace:Raycast(aimPos, headOffsetVec, rayParams)
            local bodySightHit = Workspace:Raycast(bodyOrigin, bodyOffsetVec, rayParams)
            if not headSightHit and not bodySightHit then
                chosenPos = candidatePos
                break
            elseif headSightHit and headSightHit.Distance > 2.8 and headSightHit.Distance > bestFallbackDist then
                bestFallbackDist = headSightHit.Distance
                fallbackPos = aimPos + headOffsetVec.Unit * (headSightHit.Distance - 1.4)
            end
        end
        local finalPos = chosenPos or fallbackPos or Vector3.new(centerPos.X + 9, baseY + 1.5, centerPos.Z)
        local flatLookTarget = Vector3.new(aimPos.X, finalPos.Y, aimPos.Z)
        if (flatLookTarget - finalPos).Magnitude > 0.25 then return CFrame.lookAt(finalPos, flatLookTarget) end
        return CFrame.lookAt(finalPos, aimPos)
    end
    local function pickEvasiveBlinkCFrame(char, targetChar, targetRoot, targetHead, sitHeadActive)
        local aimPos = targetHead.Position
        local centerPos = targetRoot and targetRoot.Position or aimPos
        state.BlinkAngle = (state.BlinkAngle + math.rad(math.random(125, 235))) % (math.pi * 2)
        local rayParams = buildOrbitRayParams(char, targetChar)
        local floorY = getFloorY(rayParams, centerPos)
        local blinkPos
        if sitHeadActive or not floorY then
            local safeY = (state.AnchorGroundY and (state.AnchorGroundY + 3.2)) or (state.LastCFrame and state.LastCFrame.Position.Y) or centerPos.Y
            local blinkRadius = math.random(14, 24)
            blinkPos = Vector3.new(
                centerPos.X + math.cos(state.BlinkAngle) * blinkRadius,
                safeY + (sitHeadActive and (math.random(0, 20) / 10) or math.random(4, 12)),
                centerPos.Z + math.sin(state.BlinkAngle) * blinkRadius
            )
        else
            local blinkRadius = math.random(65, 135)
            local blinkHeight = math.random(22, 46)
            blinkPos = Vector3.new(
                centerPos.X + math.cos(state.BlinkAngle) * blinkRadius,
                floorY + blinkHeight,
                centerPos.Z + math.sin(state.BlinkAngle) * blinkRadius
            )
        end
        local lookAtTarget = Vector3.new(aimPos.X, blinkPos.Y, aimPos.Z)
        if (lookAtTarget - blinkPos).Magnitude > 0.25 then return CFrame.lookAt(blinkPos, lookAtTarget) end
        return CFrame.new(blinkPos)
    end
    local function notifyThrottled(stateField, interval, message)
        local now = os.clock()
        if now - state[stateField] > interval then
            state[stateField] = now
            UI:Notify({ Title = "Auto Kill Target", Content = message, Duration = 2.5 })
        end
    end
    local function stepTargetKiller()
        if not state.Enabled or not state.TargetPlayer or state.Resetting then
            state.HoldingAntiKill = false
            return
        end
        if not state.TargetPlayer.Parent then
            resetPosition()
            state.TargetPlayer = nil
            return
        end
        local char, hum, root = getCharacter()
        local targetChar = state.TargetPlayer.Character
        if not char or not targetChar then
            state.HoldingAntiKill = false
            return
        end
        local targetHum = targetChar:FindFirstChildOfClass("Humanoid")
        local targetHead = targetChar:FindFirstChild("Head")
        local targetRoot = targetChar:FindFirstChild("HumanoidRootPart")
        if not root or not hum or hum.Health <= 0 or not targetHum or targetHum.Health <= 0 or not targetHead then
            resetPosition()
            return
        end
        if isSameTeam(LocalPlayer, state.TargetPlayer) then
            resetPosition()
            notifyThrottled("LastTeamWarn", 5, string.format("Target %s is on your team (%s). Attack cancelled.", state.TargetPlayer.DisplayName, LocalPlayer.Team.Name))
            return
        end
        if IsRespawning or IsGrabbingWeapon or IsTeleportingToDeath then
            resetPosition()
            return
        end
        if state.TargetChar ~= targetChar then
            state.TargetChar = targetChar
            state.TargetSpawnTime = os.clock()
            state.AnchorGroundY = nil
        end
        if os.clock() - (state.TargetSpawnTime or 0) < 0.5 then
            resetPosition()
            return
        end
        if hasShield(targetChar, true) then
            resetPosition()
            notifyThrottled("LastShieldWarn", 3, string.format("Target %s has a shield. Waiting for shield to expire...", state.TargetPlayer.DisplayName))
            return
        end
        local gun = equipGun(false)
        if not gun then
            if (os.clock() - state.LastGrabAttempt) >= 1.2 and not IsGrabbingWeapon and not IsRespawning and not IsTeleportingToDeath then
                resetPosition()
                state.LastGrabAttempt = os.clock()
                task.spawn(function()
                    local preferredWeapon = Settings.TargetKillerWeapon or "AK-47"
                    obtainWeapon((preferredWeapon == "Equipped / Any") and "AK-47" or preferredWeapon, "AK-47")
                end)
                return
            end
            gun = equipGun(true)
            if not gun then
                resetPosition()
                return
            end
        end
        if gun.Parent ~= char then
            if hum then hum:EquipTool(gun) end
            return
        end
        local realRate = tonumber(gun:GetAttribute("NF_OrigFireRate"))
            or (not Settings.RapidFire and tonumber(gun:GetAttribute("FireRate")))
            or select(1, getGunDefaults(gun.Name))
        local usingAnti = Settings.AntiKillTarget == true
        local useEvasiveBlink = usingAnti or (Settings.TargetAntiAimbot == true)
        local effectiveCooldown = math.max(realRate + 0.02, useEvasiveBlink and 0.11 or realRate + 0.015)
        local currentAmmo = tonumber(gun:GetAttribute("CurrentAmmo"))
        local maxAmmo = tonumber(gun:GetAttribute("MaxAmmo")) or select(3, getGunDefaults(gun.Name)) or 28
        local realReload = tonumber(gun:GetAttribute("ReloadTime")) or select(4, getGunDefaults(gun.Name)) or 1.8
        local shotsUsed = state.ShotCounts[gun] or 0
        local now = os.clock()
        if state.ReloadingGun == gun and currentAmmo ~= nil and currentAmmo > 0 and now < state.ReloadUntil then
            state.ReloadUntil = 0
            state.ReloadingGun = nil
        end
        local needsReload = (currentAmmo ~= nil and currentAmmo <= 0) or (shotsUsed >= maxAmmo)
        local sitHeadActive = detectSitHead(char, root, targetChar, targetRoot)
        if needsReload or now < state.ReloadUntil then
            if now >= state.ReloadUntil and (now - state.LastReloadAttempt) >= 0.65 then
                state.LastReloadAttempt = now
                state.ReloadUntil = now + realReload + 0.12
                state.ReloadingGun = gun
                state.ShotCounts[gun] = 0
                pcall(function()
                    local gunRemotes = ReplicatedStorage:FindFirstChild("GunRemotes")
                    local reloadEvent = gunRemotes and (gunRemotes:FindFirstChild("ReloadEvent") or gunRemotes:FindFirstChild("Reload"))
                    if reloadEvent and reloadEvent:IsA("RemoteEvent") then reloadEvent:FireServer(gun) end
                end)
            end
            state.ShotStage = "idle"
            if useEvasiveBlink then
                state.HoldingAntiKill = false
                state.ShotHoldUntil = 0
                if usingAnti then
                    syncTargetCamera(nil, false)
                    restoreAutoRotate()
                    return
                end
                syncTargetCamera(targetHum, true)
                local blinkCFrame = pickEvasiveBlinkCFrame(char, targetChar, targetRoot, targetHead, sitHeadActive)
                root.CFrame = blinkCFrame
                pcall(function() char:PivotTo(blinkCFrame) end)
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
                return
            end
        end
        local activeOrbitCF
        if useEvasiveBlink then
            syncTargetCamera(targetHum, not usingAnti)
            local cooldownDone = (not state.Busy) and ((now - state.LastAttack) >= effectiveCooldown)
            if state.ShotStage ~= "settling" then
                if not cooldownDone then
                    state.LastCFrame = state.LastCFrame or root.CFrame
                    state.HoldingAntiKill = false
                    state.ShotHoldUntil = 0
                    if usingAnti then return end
                    if hum.Sit then hum.Sit = false end
                    hum.AutoRotate = false
                    local blinkCFrame = pickEvasiveBlinkCFrame(char, targetChar, targetRoot, targetHead, sitHeadActive)
                    root.CFrame = blinkCFrame
                    pcall(function() char:PivotTo(blinkCFrame) end)
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                    return
                end
                state.ShotStage = "settling"
                state.SettleStart = now
                local sampleOrbit = pickOrbitCFrame(char, targetChar, targetRoot, targetHead, sitHeadActive)
                state.BurstOffset = sampleOrbit.Position - targetHead.Position
            end
            state.HoldingAntiKill = true
            state.ShotHoldUntil = now + 0.14
            state.LastCFrame = state.LastCFrame or root.CFrame
            if hum.Sit then hum.Sit = false end
            hum.AutoRotate = false
            local posNow
            if sitHeadActive then
                local lateralOrbit = pickOrbitCFrame(char, targetChar, targetRoot, targetHead, true)
                posNow = lateralOrbit.Position
            else
                posNow = targetHead.Position + (state.BurstOffset or Vector3.new(0, 3.5, -8))
            end
            local lookFlat = Vector3.new(targetHead.Position.X, posNow.Y, targetHead.Position.Z)
            activeOrbitCF = ((lookFlat - posNow).Magnitude > 0.25)
                and CFrame.lookAt(posNow, lookFlat)
                or CFrame.lookAt(posNow, targetHead.Position)
            root.CFrame = activeOrbitCF
            pcall(function() char:PivotTo(activeOrbitCF) end)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            if (now - state.SettleStart) < (sitHeadActive and 0.05 or 0.11) or state.Busy then return end
        else
            syncTargetCamera(nil, false)
            state.ShotStage = "idle"
            state.HoldingAntiKill = true
            state.ShotHoldUntil = now + 0.12
            state.LastCFrame = state.LastCFrame or root.CFrame
            if hum.Sit then hum.Sit = false end
            hum.AutoRotate = false
            activeOrbitCF = pickOrbitCFrame(char, targetChar, targetRoot, targetHead, sitHeadActive)
            root.CFrame = activeOrbitCF
            pcall(function() char:PivotTo(activeOrbitCF) end)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            if needsReload or state.Busy or (now - state.LastAttack < effectiveCooldown) then return end
        end
        local head = char:FindFirstChild("Head")
        local fallbackOrigin = (activeOrbitCF and activeOrbitCF.Position or root.Position) + Vector3.new(0, 1.5, 0)
        local fireOrigin = (head and (head.Position - fallbackOrigin).Magnitude < 3.5)
            and head.Position
            or fallbackOrigin
        local aimPart = (sitHeadActive and targetRoot and not hasClearShot(char, targetChar, fireOrigin, targetHead.Position)) and targetRoot or targetHead
        local aimPos = predictAimPosition(aimPart) or aimPart.Position
        if not hasClearShot(char, targetChar, fireOrigin, aimPos) and not hasClearShot(char, targetChar, fireOrigin, aimPart.Position) then
            local reOrbit = pickOrbitCFrame(char, targetChar, targetRoot, targetHead, sitHeadActive)
            state.BurstOffset = reOrbit.Position - targetHead.Position
            state.SettleStart = now - 0.04
            return
        end
        state.Busy = true
        local shootEvent = getShootEvent()
        if shootEvent then
            fireCleanShootEvent(shootEvent, gun, fireOrigin, aimPos, aimPart, getGunPelletCount(gun))
            state.ShotCounts[gun] = (state.ShotCounts[gun] or 0) + 1
        end
        pcall(function()
            for _, d in ipairs(gun:GetDescendants()) do
                if d:IsA("Sound") and (d.Name:lower():find("fire") or d.Name:lower():find("shoot")) then
                    d:Play()
                    break
                end
            end
        end)
        local muzzle = gun:FindFirstChild("Muzzle")
        local tracerOrigin = (muzzle and (muzzle.Position - fireOrigin).Magnitude < 5)
            and muzzle.Position
            or fireOrigin
        local tracers = getGunTracers()
        if tracers and tracers.createBullet then pcall(tracers.createBullet, tracerOrigin, aimPos) end
        state.LastAttack = os.clock()
        state.ShotStage = "idle"
        state.ShotHoldUntil = state.LastAttack + 0.05
        state.Busy = false
    end
    local function setEnabled(enabled)
        enabled = enabled == true
        if enabled == state.Enabled then return state.Enabled end
        state.Enabled = enabled
        if state.LoopConn then
            state.LoopConn:Disconnect()
            state.LoopConn = nil
        end
        state.Busy = false
        if enabled then
            state.LastCFrame = nil
            state.LastAttack = 0
            state.HoldingAntiKill = false
            state.ShotHoldUntil = 0
            state.OrbitAngle = 0
            state.BlinkAngle = 0
            state.AnchorGroundY = nil
            state.LoopConn = RunService.Heartbeat:Connect(function()
                if state.Enabled then pcall(stepTargetKiller) end
            end)
        else
            resetPosition()
        end
        return state.Enabled
    end
    return {
        Set = setEnabled,
        Get = function() return state.Enabled end,
        SetTarget = function(player)
            if state.TargetPlayer ~= player then
                resetPosition()
                state.TargetPlayer = player
                state.TargetChar = nil
                state.TargetSpawnTime = 0
                state.AnchorGroundY = nil
            end
        end,
        GetTarget = function() return state.TargetPlayer end,
        ShouldHoldAntiKill = function()
            return state.Enabled
                and state.TargetPlayer ~= nil
                and state.HoldingAntiKill == true
                and os.clock() <= (state.ShotHoldUntil or 0)
                and not state.Resetting
        end,
        SetCooldown = function(seconds)
            state.BaseCooldown = seconds
        end,
    }
end)()

--========================================================--
-- MOVEMENT
--========================================================--

local SilentAimFovFrame = nil

local function getSafeGuiParent()
    if typeof(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local core = game:GetService("CoreGui")
    if pcall(function() local f = Instance.new("Folder"); f.Parent = core; f:Destroy() end) then return core end
    return LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
end

local function getCrosshairPos()
    local cam = workspace.CurrentCamera
    if cam then
        if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
            or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled) then
            return Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
        end
        local pos = UserInputService:GetMouseLocation()
        if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition and pos.X <= 1 and pos.Y <= 1 then
            return Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
        end
        return pos
    end
    return UserInputService:GetMouseLocation()
end

local function updateSilentAimFOV()
    if not Settings.SilentAim or not Settings.SilentAimShowFOV then
        if SilentAimFovFrame then SilentAimFovFrame.Visible = false end
        return
    end
    if not SilentAimFovFrame then
        local parent = getSafeGuiParent()
        if not parent then return end
        local sg = mk("ScreenGui", { Name = "NightFall_SilentAimFOV", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = -1 })
        local frame = mk("Frame", { Name = "Circle", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, Selectable = false, Visible = false }, sg)
        mk("UICorner", { CornerRadius = UDim.new(1, 0) }, frame)
        mk("UIStroke", { Thickness = 1.5, Color = Settings.SilentAimFOVColor or Color3.fromRGB(150, 90, 250), Transparency = 0.3 }, frame)
        pcall(function() sg.Parent = parent end)
        SilentAimFovFrame = frame
    end
    local stroke = SilentAimFovFrame:FindFirstChildOfClass("UIStroke")
    if stroke then stroke.Color = Settings.SilentAimFOVColor or Color3.fromRGB(150, 90, 250) end
    local pos = getCrosshairPos()
    local d = (Settings.SilentAimFOV or 180) * 2
    SilentAimFovFrame.Size = UDim2.fromOffset(d, d)
    SilentAimFovFrame.Position = UDim2.fromOffset(pos.X, pos.Y)
    SilentAimFovFrame.Visible = true
end

local WeaponHUD = (function()
    local reloadFrame, reloadFill, reloadTimeLbl, reloadTitleLbl
    local reloadStates = setmetatable({}, { __mode = "k" })
    local activeReloadTool = nil
    local arrestBoundTool, arrestActConn = nil, nil
    local ammoFrame, ammoCountLbl, ammoMaxLbl, ammoNameLbl, ammoBar
    local defLbl, defBox, defGui, defConn, lastScan = nil, nil, nil, nil, 0
    local defBoxOrigPos, defGuiOrigEnabled, oldAmmoOrigPos = nil, nil, nil
    local lastGsTime, cachedGsTool, cachedGsTbl = 0, nil, nil
    local observedMax = setmetatable({}, { __mode = "k" })
    local function ensureAmmoHUD()
        if ammoFrame then return ammoFrame end
        local parent = getSafeGuiParent()
        if not parent then return nil end
        local sg = mk("ScreenGui", { Name = "NightFall_CustomAmmoHUD", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100 })
        local frame = mk("Frame", { Name = "AmmoHUD", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(144, 48), Position = UDim2.new(1, -22, 1, -22), BackgroundColor3 = Color3.fromRGB(15, 15, 20), BackgroundTransparency = 0.18, BorderSizePixel = 0, Visible = false }, sg)
        mk("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)
        mk("UIStroke", { Thickness = 1.3, Color = Color3.fromRGB(150, 90, 250), Transparency = 0.35 }, frame)
        local accent = mk("Frame", { AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(0, 3, 1, -12), Position = UDim2.new(1, -6, 0, 6), BackgroundColor3 = Color3.fromRGB(160, 95, 255), BorderSizePixel = 0 }, frame)
        mk("UICorner", { CornerRadius = UDim.new(1, 0) }, accent)
        ammoNameLbl = mk("TextLabel", { Size = UDim2.new(1, -20, 0, 12), Position = UDim2.fromOffset(10, 4), BackgroundTransparency = 1, Text = "WEAPON", TextColor3 = Color3.fromRGB(170, 150, 210), Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left }, frame)
        ammoCountLbl = mk("TextLabel", { Size = UDim2.fromOffset(56, 22), Position = UDim2.fromOffset(10, 16), BackgroundTransparency = 1, Text = "0", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left }, frame)
        ammoMaxLbl = mk("TextLabel", { Size = UDim2.fromOffset(64, 18), Position = UDim2.fromOffset(44, 19), BackgroundTransparency = 1, Text = "/ Inf", TextColor3 = Color3.fromRGB(160, 120, 240), Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, frame)
        local bg = mk("Frame", { Size = UDim2.new(1, -20, 0, 3), Position = UDim2.new(0, 10, 1, -6), BackgroundColor3 = Color3.fromRGB(30, 25, 45), BorderSizePixel = 0 }, frame)
        mk("UICorner", { CornerRadius = UDim.new(1, 0) }, bg)
        ammoBar = mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(150, 90, 250), BorderSizePixel = 0 }, bg)
        mk("UICorner", { CornerRadius = UDim.new(1, 0) }, ammoBar)
        pcall(function() sg.Parent = parent end)
        ammoFrame = frame
        return frame
    end
    local function ensureReloadHUD()
        if reloadFrame then return reloadFrame end
        local parent = getSafeGuiParent()
        if not parent then return nil end
        local sg = mk("ScreenGui", { Name = "NightFall_ReloadHUD", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 105 })
        local frame = mk("Frame", { Name = "ReloadHUD", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(130, 26), BackgroundColor3 = Color3.fromRGB(15, 15, 20), BackgroundTransparency = 0.25, BorderSizePixel = 0, Visible = false }, sg)
        mk("UICorner", { CornerRadius = UDim.new(0, 6) }, frame)
        mk("UIStroke", { Thickness = 1.2, Color = Color3.fromRGB(150, 90, 250), Transparency = 0.4 }, frame)
        reloadTitleLbl = mk("TextLabel", { Size = UDim2.new(1, -12, 0, 11), Position = UDim2.fromOffset(6, 2), BackgroundTransparency = 1, Text = "RELOADING", TextColor3 = Color3.fromRGB(220, 215, 240), Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left }, frame)
        reloadTimeLbl = mk("TextLabel", { Size = UDim2.new(1, -12, 0, 11), Position = UDim2.fromOffset(6, 2), BackgroundTransparency = 1, Text = "0.0s", TextColor3 = Color3.fromRGB(180, 150, 255), Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Right }, frame)
        local bg = mk("Frame", { Size = UDim2.new(1, -12, 0, 5), Position = UDim2.fromOffset(6, 16), BackgroundColor3 = Color3.fromRGB(30, 28, 42), BorderSizePixel = 0 }, frame)
        mk("UICorner", { CornerRadius = UDim.new(1, 0) }, bg)
        reloadFill = mk("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(160, 95, 255), BorderSizePixel = 0 }, bg)
        mk("UICorner", { CornerRadius = UDim.new(1, 0) }, reloadFill)
        mk("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(130, 80, 250)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 120, 255)) }) }, reloadFill)
        pcall(function() sg.Parent = parent end)
        reloadFrame = frame
        return frame
    end
    local function enforceBoxHidden(box, lbl, sg)
        if box then
            pcall(function()
                if defBoxOrigPos == nil then defBoxOrigPos = box.Position end
                box.Visible = false
                box.Position = UDim2.fromScale(-10, -10)
            end)
        end
        if lbl and lbl ~= box then pcall(function() lbl.Visible = false end) end
        if sg and sg.Name ~= "Home" then
            local sn = sg.Name:lower()
            if sn:find("ammo") or sn:find("gun") then
                pcall(function()
                    if defGuiOrigEnabled == nil then defGuiOrigEnabled = sg.Enabled end
                    sg.Enabled = false
                end)
            end
        end
    end
    local function restoreDefaultAmmo()
        if defConn then defConn:Disconnect(); defConn = nil end
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
        local home = pg and pg:FindFirstChild("Home")
        local fade = home and home:FindFirstChild("fadeFrame")
        local oldAmmo = fade and fade:FindFirstChild("Ammo")
        if oldAmmo and oldAmmoOrigPos then
            pcall(function()
                oldAmmo.Position = oldAmmoOrigPos
                oldAmmo.Visible = true
            end)
            oldAmmoOrigPos = nil
        end
        if defBox and defBox.Parent then
            pcall(function()
                if defBoxOrigPos then defBox.Position = defBoxOrigPos end
                defBox.Visible = true
            end)
        end
        if defLbl and defLbl.Parent and defLbl ~= defBox then
            pcall(function() defLbl.Visible = true end)
        end
        if defGui and defGui.Parent and defGuiOrigEnabled ~= nil then
            pcall(function() defGui.Enabled = defGuiOrigEnabled end)
        end
        defBoxOrigPos, defGuiOrigEnabled = nil, nil
    end
    local function hideDefaultAmmo()
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then return end
        local home = pg:FindFirstChild("Home")
        local fade = home and home:FindFirstChild("fadeFrame")
        local oldAmmo = fade and fade:FindFirstChild("Ammo")
        if oldAmmo then
            if oldAmmoOrigPos == nil then oldAmmoOrigPos = oldAmmo.Position end
            oldAmmo.Visible = false
            oldAmmo.Position = UDim2.fromScale(-10, -10)
        end
        if defBox and defBox.Parent and defLbl and defLbl.Parent then
            enforceBoxHidden(defBox, defLbl, defGui)
            return
        end
        local now = os.clock()
        if now - lastScan < 0.25 then return end
        lastScan = now
        if defConn then defConn:Disconnect(); defConn = nil end
        defLbl, defBox, defGui = nil, nil, nil
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
        for _, desc in ipairs(pg:GetDescendants()) do
            if desc:IsA("TextLabel") then
                local sg = desc:FindFirstAncestorOfClass("ScreenGui")
                if sg and not sg.Name:match("^NightFall") then
                    local txt = desc.Text or ""
                    local lname = desc.Name:lower()
                    local isAmmo = txt:match("^%s*%d+%s*/%s*%d+%s*$") or txt:match("^%s*%d+%s*/%s*[Ii][Nn][Ff]%s*$")
                        or ((lname == "ammo" or lname == "ammolabel" or lname == "ammotext") and txt:match("%d"))
                    local pos, sz = desc.AbsolutePosition, desc.AbsoluteSize
                    if isAmmo and sz.X > 0 and sz.X < 460 and sz.Y > 0 and sz.Y < 200 and pos.X >= vp.X * 0.45 and pos.Y >= vp.Y * 0.45 then
                        local box, cur = desc, desc.Parent
                        while cur and cur:IsA("GuiObject") do
                            local csz, cpos = cur.AbsoluteSize, cur.AbsolutePosition
                            if csz.X > 0 and csz.X <= 460 and csz.Y > 0 and csz.Y <= 220 and cpos.X >= vp.X * 0.40 and cpos.Y >= vp.Y * 0.40 then
                                box, cur = cur, cur.Parent
                            else
                                break
                            end
                        end
                        defLbl, defBox, defGui = desc, box, sg
                        enforceBoxHidden(box, desc, sg)
                        defConn = box:GetPropertyChangedSignal("Visible"):Connect(function()
                            if box.Visible then enforceBoxHidden(box, desc, sg) end
                        end)
                        return
                    end
                end
            end
        end
    end
    local function readNum(tool, names)
        for _, n in ipairs(names) do
            local v = tonumber(tool:GetAttribute(n))
            if v then return v end
        end
        for _, n in ipairs(names) do
            local ch = tool:FindFirstChild(n)
            if ch and (ch:IsA("IntValue") or ch:IsA("NumberValue")) then return tonumber(ch.Value) end
        end
        return nil
    end
    local function getGunStates(tool)
        local now = os.clock()
        if cachedGsTool ~= tool or (now - lastGsTime) > 0.15 then
            cachedGsTool, lastGsTime, cachedGsTbl = tool, now, nil
            local gs = tool:FindFirstChild("GunStates")
            if gs then
                local ok, st = pcall(require, gs)
                if ok and type(st) == "table" then cachedGsTbl = st end
            end
        end
        return cachedGsTbl
    end
    local function readAmmoState(tool)
        local cur = readNum(tool, { "CurrentAmmo", "Ammo", "Clip", "Mag", "CurrentClip" })
        local magMax = readNum(tool, { "MaxAmmo", "MagSize", "MaxClip", "ClipSize", "AmmoCapacity", "MaxMag" })
        local reserve = readNum(tool, { "StoredAmmo", "ReserveAmmo", "TotalAmmo", "Reserve" })
        if cur == nil or magMax == nil then
            local st = getGunStates(tool)
            if st then
                cur = cur or tonumber(st.CurrentAmmo)
                magMax = magMax or tonumber(st.MaxAmmo)
                reserve = reserve or tonumber(st.StoredAmmo)
            end
        end
        if defLbl and defLbl.Parent then
            local cStr, rStr = (defLbl.Text or ""):match("^%s*(%d+)%s*/%s*([^%s]+)%s*$")
            if cStr then
                cur = cur or tonumber(cStr)
                magMax = magMax or tonumber(rStr)
            end
        end
        local _, _, defMag = getGunDefaults(tool.Name)
        cur = cur or defMag
        magMax = math.max(magMax or observedMax[tool] or defMag, cur)
        observedMax[tool] = magMax
        local resText = (reserve and reserve < 99999 and reserve ~= math.huge) and tostring(math.floor(reserve)) or "Inf"
        return cur, magMax, resText
    end
    local function getReloadDur(tool)
        if not tool then return 2 end
        local attr = tonumber(tool:GetAttribute("ReloadTime"))
        if attr and attr > 0 then return attr end
        local st = getGunStates(tool)
        if st and tonumber(st.ReloadTime) then return tonumber(st.ReloadTime) end
        return select(4, getGunDefaults(tool.Name))
    end
    local function isArrestTool(tool)
        if not tool or not tool:IsA("Tool") or isGun(tool) then return false end
        local n = tool.Name:lower()
        return n:find("handcuff") ~= nil or n:find("cuff") ~= nil or n:find("arrest") ~= nil
    end
    local function getArrestCooldown(tool)
        if not tool then return 1.0 end
        local attr = readNum(tool, { "Cooldown", "ArrestCooldown", "ReloadTime", "FireRate", "Delay", "Duration" })
        if attr and attr > 0 then return attr end
        return 1.0
    end
    local function setToolReload(tool, title, dur, startAmmo, startAt, force)
        if not tool then return end
        local now = os.clock()
        local existing = reloadStates[tool]
        if existing and (now - existing.Start) < existing.Dur and not force then
            return existing
        end
        local st = {
            Start = startAt or now,
            Dur = dur or 1.5,
            Title = title or tool.Name,
            StartAmmo = startAmmo,
            ByDisabled = (tool.Enabled == false),
        }
        reloadStates[tool] = st
        return st
    end
    local function startArrestCooldown(tool, customDur)
        setToolReload(tool, "ARREST", customDur or getArrestCooldown(tool), nil, os.clock(), true)
    end
    local function bindArrestTool(tool)
        if arrestBoundTool == tool then return end
        if arrestActConn then arrestActConn:Disconnect(); arrestActConn = nil end
        arrestBoundTool = tool
        if tool and isArrestTool(tool) then
            arrestActConn = trackConn(tool.Activated:Connect(function()
                if Settings.ReloadHUD ~= false then startArrestCooldown(tool) end
            end))
        end
    end
    local function startReload(tool, cur)
        setToolReload(tool, tool.Name, getReloadDur(tool), tonumber(cur), os.clock(), false)
    end
    trackConn(UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe or input.KeyCode ~= Enum.KeyCode.R then return end
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool and isGun(tool) then
            local cur, magMax = readAmmoState(tool)
            if cur == nil or magMax == nil or cur < magMax then startReload(tool, cur) end
        end
    end))
    local function updateReload(tool, cur)
        ensureReloadHUD()
        local now = os.clock()
        for t, s in pairs(reloadStates) do
            if not t or not t.Parent or (now - s.Start) >= s.Dur then
                reloadStates[t] = nil
            elseif isGun(t) and t == tool and s.StartAmmo and cur and cur > s.StartAmmo and (now - s.Start) > 0.2 then
                reloadStates[t] = nil
            end
        end

        activeReloadTool = tool
        if tool and isGun(tool) then
            bindArrestTool(nil)
            local attrReload = (tool:GetAttribute("Reloading") == true) or (tool:GetAttribute("IsReloading") == true)
            if attrReload and not reloadStates[tool] then
                startReload(tool, cur)
            elseif not attrReload and reloadStates[tool] and reloadStates[tool].StartAmmo and cur and cur > reloadStates[tool].StartAmmo and (now - reloadStates[tool].Start) > 0.2 then
                reloadStates[tool] = nil
            end
            local snd = tool:FindFirstChild("Reload") or (tool:FindFirstChild("Handle") and tool.Handle:FindFirstChild("Reload"))
            if snd and snd:IsA("Sound") and snd.Playing and not reloadStates[tool] then
                local dur = (snd.TimeLength > 0 and snd.TimeLength) or getReloadDur(tool)
                setToolReload(tool, tool.Name, dur, cur, now - snd.TimePosition, false)
            end
        elseif tool and isArrestTool(tool) then
            bindArrestTool(tool)
            local cdAttr = (tool:GetAttribute("OnCooldown") == true)
                or (tool:GetAttribute("Reloading") == true)
                or (tool:GetAttribute("IsReloading") == true)
                or (tool:GetAttribute("Cooldown") == true)
            local st = reloadStates[tool]
            if (cdAttr or tool.Enabled == false) and not st then
                startArrestCooldown(tool)
            elseif st and st.ByDisabled and tool.Enabled == true and not cdAttr and (now - st.Start) > 0.15 then
                reloadStates[tool] = nil
            end
        else
            bindArrestTool(nil)
        end

        local st = tool and reloadStates[tool] or nil
        if not st or st.Dur <= 0 then
            if reloadFrame then reloadFrame.Visible = false end
            return
        end
        local elapsed = now - st.Start
        if elapsed >= st.Dur then
            reloadStates[tool] = nil
            if reloadFrame then reloadFrame.Visible = false end
            return
        end
        if reloadFrame then
            local cam = workspace.CurrentCamera
            local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
            local pos = getCrosshairPos()
            if pos.X <= 1 and pos.Y <= 1 then pos = vp * 0.5 end
            reloadFrame.Position = UDim2.fromOffset(math.clamp(pos.X, 75, math.max(75, vp.X - 75)), math.clamp(pos.Y - 26, 36, math.max(36, vp.Y - 10)))
            reloadFill.Size = UDim2.new(math.clamp(elapsed / st.Dur, 0, 1), 0, 1, 0)
            reloadTimeLbl.Text = string.format("%.1fs", math.max(0, st.Dur - elapsed))
            reloadTitleLbl.Text = st.Title or (tool and tool.Name) or "RELOADING"
            reloadFrame.Visible = true
        end
    end
    local function updateAmmo(tool, cur, magMax, resText)
        ensureAmmoHUD()
        pcall(hideDefaultAmmo)
        if not tool or not isGun(tool) then
            if ammoFrame then ammoFrame.Visible = false end
            return
        end
        if ammoFrame then
            ammoCountLbl.Text = tostring(cur)
            ammoCountLbl.TextColor3 = (cur <= 0) and Color3.fromRGB(255, 70, 70) or Color3.new(1, 1, 1)
            ammoMaxLbl.Text = "/ " .. tostring(resText or "Inf")
            ammoMaxLbl.Position = UDim2.fromOffset(10 + math.max(14, ammoCountLbl.TextBounds.X) + 5, 19)
            ammoNameLbl.Text = tool.Name:upper()
            ammoBar.Size = UDim2.new(math.clamp(cur / math.max(1, magMax), 0, 1), 0, 1, 0)
            ammoFrame.Visible = true
        end
    end
    return {
        Update = function()
            local char = LocalPlayer.Character
            local tool = char and char:FindFirstChildOfClass("Tool")
            local cur, magMax, resText = nil, nil, "Inf"
            local needState = tool and isGun(tool) and (Settings.AmmoHUD ~= false or Settings.ReloadHUD ~= false)
            if needState then
                if Settings.AmmoHUD ~= false then pcall(hideDefaultAmmo) end
                cur, magMax, resText = readAmmoState(tool)
            end
            if Settings.ReloadHUD ~= false then
                pcall(updateReload, tool, cur)
            else
                activeReloadTool = nil
                if reloadFrame then reloadFrame.Visible = false end
            end
            if Settings.AmmoHUD ~= false then
                pcall(updateAmmo, tool, cur or 0, magMax or 1, resText)
            else
                if ammoFrame then ammoFrame.Visible = false end
                pcall(restoreDefaultAmmo)
            end
        end,
        Unload = function()
            table.clear(reloadStates)
            activeReloadTool = nil
            bindArrestTool(nil)
            if reloadFrame then reloadFrame.Visible = false end
            if ammoFrame then ammoFrame.Visible = false end
            pcall(restoreDefaultAmmo)
        end,
        IsReloading = function()
            local char = LocalPlayer.Character
            local t = activeReloadTool or (char and char:FindFirstChildOfClass("Tool"))
            local st = t and reloadStates[t]
            return st ~= nil and (os.clock() - st.Start) < st.Dur
        end,
    }
end)()

local PurpleBullets = (function()
    local PURPLE = Color3.fromRGB(175, 85, 255)
    local PURPLE_LIGHT = Color3.fromRGB(225, 165, 255)
    local PURPLE_VERTEX = Vector3.new(1.5, 0.7, 2.2)
    local PURPLE_SEQ = ColorSequence.new({ ColorSequenceKeypoint.new(0, PURPLE_LIGHT), ColorSequenceKeypoint.new(0.5, PURPLE), ColorSequenceKeypoint.new(1, Color3.fromRGB(130, 45, 255)) })
    local active = setmetatable({}, { __mode = "k" })
    local lastLocalFireAt = 0
    local function markLocalShot()
        lastLocalFireAt = os.clock()
    end
    do
        local env = (typeof(getgenv) == "function" and getgenv()) or _G
        env._NF_MarkLocalShot = markLocalShot
    end
    local function isHoldingGun()
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        return tool ~= nil and isGun(tool)
    end
    local function hasRecentShot()
        if (os.clock() - lastLocalFireAt) <= 0.55 then return true end
        if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and isHoldingGun() then
            lastLocalFireAt = os.clock()
            return true
        end
        return false
    end
    local function inAnyChar(inst)
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Character and inst:IsDescendantOf(p.Character) then return true end
        end
        return false
    end
    local function styleInst(inst)
        if not inst or not inst.Parent then return end
        pcall(function()
            if inst:IsA("BasePart") then
                inst.Color = PURPLE
                inst.Material = Enum.Material.Neon
                inst.CastShadow = false
                if inst:IsA("MeshPart") and inst.TextureID ~= "" then inst.TextureID = "" end
            elseif inst:IsA("DataModelMesh") then
                inst.VertexColor = PURPLE_VERTEX
                if inst:IsA("FileMesh") and inst.TextureId ~= "" then inst.TextureId = "" end
            elseif inst:IsA("Beam") then
                inst.Color = PURPLE_SEQ
                inst.LightEmission = 1
                inst.LightInfluence = 0
                if inst.Texture ~= "" then inst.Texture = "" end
            elseif inst:IsA("Trail") or inst:IsA("ParticleEmitter") then
                inst.Color, inst.LightEmission, inst.LightInfluence = PURPLE_SEQ, 1, 0
            elseif inst:IsA("Highlight") then
                inst.FillColor, inst.OutlineColor = PURPLE, PURPLE_LIGHT
            elseif inst:IsA("Light") then
                inst.Color = PURPLE
            elseif inst:IsA("SelectionBox") or inst:IsA("SelectionSphere") then
                inst.Color3, inst.SurfaceColor3 = PURPLE, PURPLE
            elseif inst:IsA("Texture") or inst:IsA("Decal") then
                inst.Color3 = PURPLE
            elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
                inst.ImageColor3 = PURPLE
            elseif inst:IsA("Frame") then
                inst.BackgroundColor3 = PURPLE
            end
        end)
    end
    local function applyPurple(inst)
        if not inst or not inst.Parent then return end
        active[inst] = os.clock()
        styleInst(inst)
        for _, d in ipairs(inst:GetDescendants()) do
            active[d] = os.clock()
            styleInst(d)
        end
    end
    local function getLocalShooterPoints()
        local char, _, root = getCharacter()
        if not char then return {} end
        local pts = {}
        local tool = char:FindFirstChildOfClass("Tool")
        local muzzle = tool and (tool:FindFirstChild("Muzzle") or tool:FindFirstChild("Handle"))
        if muzzle and muzzle:IsA("BasePart") then table.insert(pts, muzzle.Position) end
        local head = char:FindFirstChild("Head")
        if head then table.insert(pts, head.Position) end
        if root then table.insert(pts, root.Position) end
        local cam = workspace.CurrentCamera
        if cam then table.insert(pts, cam.CFrame.Position) end
        return pts
    end
    local function isLocalPoint(pt)
        if typeof(pt) ~= "Vector3" then return false end
        local best = math.huge
        for _, ref in ipairs(getLocalShooterPoints()) do
            best = math.min(best, (pt - ref).Magnitude)
        end
        if best > 20 then return false end
        if hasRecentShot() and best <= 10 then return true end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character then
                local oh, oroot = p.Character:FindFirstChild("Head"), p.Character:FindFirstChild("HumanoidRootPart")
                local od = math.min(oh and (pt - oh.Position).Magnitude or math.huge, oroot and (pt - oroot.Position).Magnitude or math.huge)
                if od < best then return false end
            end
        end
        return true
    end
    local function extractPos(val)
        local t = typeof(val)
        if t == "Vector3" then return val end
        if t == "CFrame" then return val.Position end
        if t == "Instance" and val:IsA("BasePart") then return val.Position end
        if type(val) == "table" then return extractPos(val.Origin or val.origin or val.Start or val.startPos or val[1]) end
        return nil
    end
    local function isLocalShot(...)
        if typeof(checkcaller) == "function" and checkcaller() then return true end
        local sawVec = false
        for i = 1, math.min(select("#", ...), 5) do
            local p = extractPos(select(i, ...))
            if p ~= nil then
                sawVec = true
                if isLocalPoint(p) then return true end
            end
        end
        if not sawVec then return hasRecentShot() end
        return false
    end
    local function isLocalTracerPart(part)
        if inAnyChar(part) then return false end
        local ln = part.Name:lower()
        local namedTracer = ln:find("bullet") or ln:find("tracer") or ln:find("ray") or ln:find("laser")
            or ln:find("projectile") or ln:find("pellet") or ln:find("shot") or ln:find("flash") or ln:find("muzzle")
        if not namedTracer and part.CanCollide and part.CanTouch then return false end
        local sx, sy, sz = part.Size.X, part.Size.Y, part.Size.Z
        local minD, maxD = math.min(sx, sy, sz), math.max(sx, sy, sz)
        local looksTracer = namedTracer
            or (part.Material == Enum.Material.Neon and minD <= 1.0 and (maxD >= 0.4 or not part.CanCollide))
            or (not part.CanCollide and minD <= 1.0 and maxD >= 0.15)
            or part:FindFirstChildOfClass("Beam") ~= nil or part:FindFirstChildOfClass("Trail") ~= nil
        if not looksTracer then return false end
        local cf = part.CFrame
        if isLocalPoint(part.Position) then return true end
        if sz >= sx and sz >= sy then
            return isLocalPoint(cf.Position + cf.LookVector * (sz * 0.5)) or isLocalPoint(cf.Position - cf.LookVector * (sz * 0.5))
        elseif sx >= sy then
            return isLocalPoint(cf.Position + cf.RightVector * (sx * 0.5)) or isLocalPoint(cf.Position - cf.RightVector * (sx * 0.5))
        end
        return isLocalPoint(cf.Position + cf.UpVector * (sy * 0.5)) or isLocalPoint(cf.Position - cf.UpVector * (sy * 0.5))
    end
    local function inViewmodel(d)
        local cam = workspace.CurrentCamera
        if not cam or not d:IsDescendantOf(cam) then return false end
        local vm = cam:FindFirstChildOfClass("Model")
        return vm ~= nil and d:IsDescendantOf(vm)
    end
    local function tryPaintObj(d)
        if not d or not d.Parent or active[d] then return true end
        if inAnyChar(d) or inViewmodel(d) then return true end
        if d:IsA("Beam") then
            local a0, a1 = d.Attachment0, d.Attachment1
            if (a0 and isLocalPoint(a0.WorldPosition)) or (a1 and isLocalPoint(a1.WorldPosition))
                or (d.Parent and d.Parent:IsA("BasePart") and isLocalPoint(d.Parent.Position)) then
                applyPurple(d)
                return true
            end
            return false
        elseif d:IsA("Trail") or d:IsA("ParticleEmitter") then
            if d.Parent and d.Parent:IsA("BasePart") and isLocalPoint(d.Parent.Position) then
                applyPurple(d.Parent)
                applyPurple(d)
                return true
            end
            return false
        elseif d:IsA("BasePart") and isLocalTracerPart(d) then
            applyPurple(d)
            return true
        end
        return false
    end
    local function onNewTracerObj(d)
        if Settings.PurpleBullets == false then return end
        if not hasRecentShot() then return end
        if not (d:IsA("BasePart") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("ParticleEmitter")) then return end
        if not tryPaintObj(d) then
            task.defer(function()
                if d.Parent and not tryPaintObj(d) then
                    task.delay(0.02, function()
                        if d.Parent then tryPaintObj(d) end
                    end)
                end
            end)
        end
    end
    trackConn(workspace.DescendantAdded:Connect(onNewTracerObj))
    local camDescConn = nil
    local function bindCamDesc(cam)
        if camDescConn then camDescConn:Disconnect(); camDescConn = nil end
        if cam then camDescConn = trackConn(cam.DescendantAdded:Connect(onNewTracerObj)) end
    end
    bindCamDesc(workspace.CurrentCamera)
    trackConn(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        bindCamDesc(workspace.CurrentCamera)
    end))
    trackConn(UserInputService.InputBegan:Connect(function(input, gpe)
        local ut = input.UserInputType
        if gpe and ut ~= Enum.UserInputType.Touch then return end
        if (ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.Touch) and isHoldingGun() then markLocalShot() end
    end))
    local function captureBullet(origFn, ...)
        if Settings.PurpleBullets == false then return origFn(...) end
        local argc, args = select("#", ...), { ... }
        if not isLocalShot(...) then return origFn(...) end
        markLocalShot()
        for i = 1, argc do
            if typeof(args[i]) == "Color3" then
                args[i] = PURPLE
            elseif type(args[i]) == "table" and typeof(args[i].Color) == "Color3" then
                args[i].Color = PURPLE
            end
        end
        local captured = {}
        local wsConn = workspace.DescendantAdded:Connect(function(d)
            if (d:IsA("BasePart") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("ParticleEmitter")) and not inAnyChar(d) then
                table.insert(captured, d)
            end
        end)
        local cam = workspace.CurrentCamera
        local camConn = cam and cam.DescendantAdded:Connect(function(d)
            if (d:IsA("BasePart") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("ParticleEmitter")) and not inViewmodel(d) then
                table.insert(captured, d)
            end
        end)
        local ok, res = pcall(origFn, table.unpack(args, 1, argc))
        wsConn:Disconnect()
        if camConn then camConn:Disconnect() end
        local function paintAll()
            for _, obj in ipairs(captured) do applyPurple(obj) end
            if typeof(res) == "Instance" then applyPurple(res) end
        end
        paintAll()
        task.defer(paintAll)
        task.delay(0.03, paintAll)
        return ok and res or nil
    end
    trackConn(RunService.RenderStepped:Connect(function()
        if not next(active) then return end
        local now = os.clock()
        for inst, born in pairs(active) do
            if not inst or not inst.Parent or (now - born) > 0.65 then active[inst] = nil else styleInst(inst) end
        end
    end))
    return { CaptureBullet = captureBullet, MarkShot = markLocalShot }
end)()
trackConn(RunService.RenderStepped:Connect(function()
    if Settings.SilentAim and Settings.SilentAimShowFOV then
        pcall(updateSilentAimFOV)
    elseif SilentAimFovFrame and SilentAimFovFrame.Visible then
        SilentAimFovFrame.Visible = false
    end
    WeaponHUD.Update()
end))

local SilentAim = (function()
    local BODY_GROUPS = {
        Arms = { "Right Arm", "Left Arm", "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm", "RightHand", "LeftHand" },
        Legs = { "Right Leg", "Left Leg", "RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg", "RightFoot", "LeftFoot" },
        Random = { "Head", "Torso", "UpperTorso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" },
    }
    local function getTargetPart(char)
        if not char then return nil end
        local mode = Settings.SilentAimHitPart or "Head"
        if mode == "Torso" then
            return char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart")
        elseif BODY_GROUPS[mode] then
            local found = {}
            for _, name in ipairs(BODY_GROUPS[mode]) do
                local p = char:FindFirstChild(name)
                if p then table.insert(found, p) end
            end
            if #found > 0 then return found[math.random(1, #found)] end
            return char:FindFirstChild("HumanoidRootPart")
        end
        return char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
    end
    local function isPlayerVisible(origin, targetPart, targetChar)
        if not Settings.SilentAimWallCheck then return true end
        local myChar = LocalPlayer.Character
        if not myChar or not targetPart or not targetChar then return false end
        local targetPos = targetPart.Position
        if (targetPos - origin).Magnitude <= 2 then return true end
        local rp = RaycastParams.new()
        rp.FilterType = (Enum.RaycastFilterType and Enum.RaycastFilterType.Exclude) or Enum.RaycastFilterType.Blacklist
        rp.RespectCanCollide = false
        rp.IgnoreWater = true
        local ignore = { myChar, workspace.CurrentCamera }
        local rayIgnore = Workspace:FindFirstChild("RayIgnore")
        if rayIgnore then table.insert(ignore, rayIgnore) end
        rp.FilterDescendantsInstances = ignore
        local cur = origin
        for _ = 1, 10 do
            local dir = targetPos - cur
            if dir.Magnitude < 0.8 then return true end
            local hit = workspace:Raycast(cur, dir, rp)
            local inst = hit and hit.Instance
            if not inst or inst:IsDescendantOf(targetChar) then return true end
            local acc = inst:FindFirstAncestorOfClass("Accessory")
            local mdl = inst:FindFirstAncestorOfClass("Model")
            local otherHum = mdl and mdl ~= targetChar and mdl:FindFirstChildOfClass("Humanoid")
            local n = inst.Name:lower()
            local passable = (inst.Transparency >= 0.9)
                or n:find("nf_") or n:find("trigger") or n:find("zone") or n:find("spawn")
                or acc ~= nil or otherHum ~= nil
            if not passable then return false end
            table.insert(ignore, acc or mdl or inst)
            rp.FilterDescendantsInstances = ignore
            cur = hit.Position + dir.Unit * 0.05
        end
        return false
    end
    local lastRollTime, lastRollOk, lastRollPlayer, lastRollPart = 0, false, nil, nil
    local function getTarget()
        if not Settings.SilentAim then return nil, nil end
        local char, hum = getCharacter()
        local cam = workspace.CurrentCamera
        if not char or not hum or hum.Health <= 0 or not cam then return nil, nil end
        local mousePos = getCrosshairPos()
        local bestDist = tonumber(Settings.SilentAimFOV) or 180
        local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
        local origin = head and head.Position or cam.CFrame.Position
        local bestPlayer, bestPart = nil, nil
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Parent then
                local tChar = p.Character
                local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
                if tChar and tHum and tHum.Health > 0 and not (Settings.SilentAimTeamCheck and isUnkillableTarget(p)) and not hasShield(tChar, false) then
                    local part = getTargetPart(tChar)
                    if part then
                        local sp = cam:WorldToViewportPoint(part.Position)
                        local dist = sp.Z > 0 and (Vector2.new(sp.X, sp.Y) - mousePos).Magnitude or math.huge
                        if dist <= bestDist and isPlayerVisible(origin, part, tChar) then
                            bestDist, bestPlayer, bestPart = dist, p, part
                        end
                    end
                end
            end
        end
        return bestPlayer, bestPart
    end
    local function getShotTarget()
        if not Settings.SilentAim then return nil, nil end
        local now = os.clock()
        if (now - lastRollTime) < 0.025 then
            if not lastRollOk then return nil, nil end
            local ch = lastRollPlayer and lastRollPlayer.Character
            local hm = ch and ch:FindFirstChildOfClass("Humanoid")
            if ch and hm and hm.Health > 0 and lastRollPart and lastRollPart.Parent == ch
                and not (Settings.SilentAimTeamCheck and isUnkillableTarget(lastRollPlayer))
                and not hasShield(ch, false) then
                return lastRollPlayer, lastRollPart
            end
        end
        lastRollTime = now
        local chance = tonumber(Settings.SilentAimHitChance) or 100
        if chance < 100 and math.random(1, 100) > chance then
            lastRollOk, lastRollPlayer, lastRollPart = false, nil, nil
            return nil, nil
        end
        local p, part = getTarget()
        lastRollOk = (p ~= nil and part ~= nil)
        lastRollPlayer, lastRollPart = p, part
        return p, part
    end
    local function makeLegacyBullet(b, fallbackOrig, targetPos, targetPart)
        local rObj = (typeof(b.RayObject) == "Ray" and b.RayObject) or (typeof(b.rayobject) == "Ray" and b.rayobject)
        local orig = rObj and rObj.Origin or fallbackOrig
        local dir = targetPos - orig
        return { RayObject = Ray.new(orig, dir), Distance = dir.Magnitude, Cframe = CFrame.new(orig, targetPos), Hit = targetPart }
    end
    local function isLegacyBullet(b)
        return b.Hit ~= nil or b.hit ~= nil or b.RayObject ~= nil or b.rayobject ~= nil or b.Cframe ~= nil or b.cframe ~= nil
    end
    local function rewriteBulletsTable(bullets, fallbackOrig, targetPart)
        if type(bullets) ~= "table" then return nil end
        local targetPos = predictAimPosition(targetPart) or targetPart.Position
        if typeof(bullets[1]) == "Vector3" then return { bullets[1], targetPos, targetPart } end
        local keys = {}
        for k in pairs(bullets) do
            if type(k) == "number" and k >= 1 and k == math.floor(k) then table.insert(keys, k) end
        end
        if #keys == 0 then
            return isLegacyBullet(bullets) and makeLegacyBullet(bullets, fallbackOrig, targetPos, targetPart)
                or { { fallbackOrig, targetPos, targetPart } }
        end
        table.sort(keys)
        local out = {}
        for _, k in ipairs(keys) do
            local b = bullets[k]
            if type(b) == "table" and b[1] ~= nil then
                local orig = (typeof(b[1]) == "Vector3" and b[1]) or fallbackOrig
                table.insert(out, { orig, targetPos, targetPart })
            elseif type(b) == "table" and isLegacyBullet(b) then
                table.insert(out, makeLegacyBullet(b, fallbackOrig, targetPos, targetPart))
            else
                table.insert(out, b)
            end
        end
        return #out > 0 and out or { { fallbackOrig, targetPos, targetPart } }
    end
    local hooksInstalled, tracersHooked, lastShotInput, lastFire, shooting = false, false, 0, 0, false
    local function hookTracers()
        if tracersHooked then return end
        pcall(function()
            local gt = getGunTracers()
            if not gt then return end
            local fnKey = (type(gt.createBullet) == "function" and "createBullet") or (type(gt.CreateBullet) == "function" and "CreateBullet")
            if not fnKey then return end
            local env = (typeof(getgenv) == "function" and getgenv()) or _G
            env._NF_SilentTracerHandler = function(startPos, endPos)
                if Settings.SilentAim and typeof(startPos) == "Vector3" then
                    local char, _, root = getCharacter()
                    local head = char and char:FindFirstChild("Head")
                    local ref = (head and head.Position) or (root and root.Position)
                    local cam = workspace.CurrentCamera
                    local nearShooter = (ref and (startPos - ref).Magnitude < 16)
                        or (cam and (startPos - cam.CFrame.Position).Magnitude < 16)
                    if nearShooter then
                        local _, part = getShotTarget()
                        if part then
                            local tool = char and char:FindFirstChildOfClass("Tool")
                            local muzzle = tool and tool:FindFirstChild("Muzzle")
                            local newStart = (muzzle and muzzle:IsA("BasePart") and ref and (muzzle.Position - ref).Magnitude < 12)
                                and muzzle.Position or startPos
                            return predictAimPosition(part) or part.Position, newStart
                        end
                    end
                end
                return endPos, startPos
            end
            env._NF_RainbowTracerWrap = function(origFn, ...)
                return (PurpleBullets and PurpleBullets.CaptureBullet) and PurpleBullets.CaptureBullet(origFn, ...) or origFn(...)
            end
            if not env._NF_GunTracersHookedV2 then
                local orig = gt[fnKey]
                local wrapC = (typeof(newcclosure) == "function" and newcclosure) or function(fn) return fn end
                local hooked = wrapC(function(...)
                    local args, argc = { ... }, select("#", ...)
                    if not (typeof(checkcaller) == "function" and checkcaller()) and env._NF_SilentTracerHandler then
                        if typeof(args[1]) == "Vector3" and typeof(args[2]) == "Vector3" then
                            local newEnd, newStart = env._NF_SilentTracerHandler(args[1], args[2])
                            args[1], args[2] = newStart, newEnd
                        elseif typeof(args[2]) == "Vector3" and typeof(args[3]) == "Vector3" then
                            local newEnd, newStart = env._NF_SilentTracerHandler(args[2], args[3])
                            args[2], args[3] = newStart, newEnd
                        end
                    end
                    return env._NF_RainbowTracerWrap and env._NF_RainbowTracerWrap(orig, table.unpack(args, 1, argc)) or orig(table.unpack(args, 1, argc))
                end)
                if typeof(hookfunction) == "function" then orig = hookfunction(orig, hooked) else gt[fnKey] = hooked end
                env._NF_GunTracersHookedV2 = true
            end
            tracersHooked = true
        end)
    end
    do
        local env = (typeof(getgenv) == "function" and getgenv()) or _G
        for _, oldKey in ipairs({ "_NF_SilentShootHandler", "_NF_SilentShootHandlerV2", "_NF_SilentRayHandlerV2", "_NF_SilentShootHandlerV3", "_NF_SilentRayHandlerV3", "_NF_MouseTargetGetter", "_NF_Settings" }) do
            env[oldKey] = nil
        end
        local function isSelfCall()
            return env._NF_InternalFire == true or (typeof(checkcaller) == "function" and checkcaller())
        end
        local function tryInstallWithWrap(buildFn)
            if typeof(newcclosure) == "function" then
                if pcall(function() buildFn(newcclosure) end) then return true end
            end
            return pcall(function() buildFn(function(fn) return fn end) end)
        end
        if typeof(hookmetamethod) == "function" and typeof(getnamecallmethod) == "function" then
            env._NF_SilentShootHandlerV4 = function(_, bullets)
                env._NF_HookIntercepted = true
                if not Settings.SilentAim or type(bullets) ~= "table" then return nil end
                local _, part = getShotTarget()
                if not part then return nil end
                local char = LocalPlayer.Character
                local tool = char and char:FindFirstChildOfClass("Tool")
                local muzzle = tool and tool:FindFirstChild("Muzzle")
                local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
                local cam = workspace.CurrentCamera
                local orig = (muzzle and muzzle:IsA("BasePart") and head and (muzzle.Position - head.Position).Magnitude < 10 and muzzle.Position)
                    or (head and head.Position)
                    or (cam and cam.CFrame.Position)
                return orig and rewriteBulletsTable(bullets, orig, part) or nil
            end
            env._NF_SilentRayHandlerV4 = function(orig, dir)
                if not Settings.SilentAim or typeof(orig) ~= "Vector3" or typeof(dir) ~= "Vector3" or dir.Magnitude < 25 then return nil end
                local isMobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
                if not isMobile and (os.clock() - lastShotInput) >= 0.25 and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return nil end
                local char, _, root = getCharacter()
                local tool = char and char:FindFirstChildOfClass("Tool")
                local cam = workspace.CurrentCamera
                if not tool or not isGun(tool) or not cam or cam.CFrame.LookVector:Dot(dir.Unit) < -0.25 then return nil end
                local head = char:FindFirstChild("Head")
                local near = (head and (orig - head.Position).Magnitude < 25) or (root and (orig - root.Position).Magnitude < 25) or ((orig - cam.CFrame.Position).Magnitude < 25)
                if not near then return nil end
                local _, part = getShotTarget()
                local aimPos = part and part.Position
                local toTarget = aimPos and (aimPos - orig)
                if not toTarget or toTarget.Magnitude < 0.01 then return nil end
                return toTarget.Unit * math.max(dir.Magnitude, toTarget.Magnitude + 5)
            end
            if not env._NF_NamecallHookedV4 then
                local inHook = false
                local ok = tryInstallWithWrap(function(wrapC)
                    local oldNamecall
                    oldNamecall = hookmetamethod(game, "__namecall", wrapC(function(self, ...)
                        local gs = _G.Settings
                        if not inHook and not isSelfCall() and typeof(self) == "Instance" then
                            local method = getnamecallmethod()
                            if method == "FireServer" and self.ClassName == "RemoteEvent" and self.Name == "ShootEvent" then
                                env._NF_HookIntercepted = true
                                if env._NF_MarkLocalShot then env._NF_MarkLocalShot() end
                                if gs and gs.SilentAim then
                                    inHook = true
                                    local okRw, rw = pcall(function(...) return env._NF_SilentShootHandlerV4 and env._NF_SilentShootHandlerV4(self, ...) end, ...)
                                    inHook = false
                                    if okRw and rw then return oldNamecall(self, rw, select(2, ...)) end
                                end
                            elseif gs and gs.SilentAim then
                                if method == "Raycast" and self.ClassName == "Workspace" then
                                    local orig, dir = ...
                                    inHook = true
                                    local okNd, nd = pcall(function() return env._NF_SilentRayHandlerV4 and env._NF_SilentRayHandlerV4(orig, dir) end)
                                    inHook = false
                                    if okNd and nd then return oldNamecall(self, orig, nd, select(3, ...)) end
                                elseif (method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist" or method == "FindPartOnRay") and self.ClassName == "Workspace" then
                                    local ray = ...
                                    inHook = true
                                    local okNd, nd = pcall(function() return typeof(ray) == "Ray" and env._NF_SilentRayHandlerV4 and env._NF_SilentRayHandlerV4(ray.Origin, ray.Direction) end)
                                    inHook = false
                                    if okNd and nd then return oldNamecall(self, Ray.new(ray.Origin, nd), select(2, ...)) end
                                end
                            end
                        end
                        return oldNamecall(self, ...)
                    end))
                end)
                if ok then env._NF_NamecallHookedV4 = true end
            end
            hooksInstalled = (env._NF_NamecallHookedV4 == true) or (env._NF_HookIntercepted == true)
        end
        if not hooksInstalled and typeof(hookfunction) == "function" then
            if not env._NF_FireServerHooked then
                local ok = tryInstallWithWrap(function(wrapC)
                    local targetRe = getShootEvent() or Instance.new("RemoteEvent")
                    local createdProbe = (targetRe.Parent == nil)
                    local origFS
                    origFS = hookfunction(targetRe.FireServer, wrapC(function(self, ...)
                        local gs = _G.Settings
                        if not isSelfCall() and typeof(self) == "Instance" and self.ClassName == "RemoteEvent" and self.Name == "ShootEvent" then
                            env._NF_HookIntercepted = true
                            hooksInstalled = true
                            if env._NF_MarkLocalShot then env._NF_MarkLocalShot() end
                            if gs and gs.SilentAim then
                                local okRw, rw = pcall(function(...) return env._NF_SilentShootHandlerV4 and env._NF_SilentShootHandlerV4(self, ...) end, ...)
                                if okRw and rw then return origFS(self, rw, select(2, ...)) end
                            end
                        end
                        return origFS(self, ...)
                    end))
                    if createdProbe then targetRe:Destroy() end
                end)
                if ok then
                    env._NF_FireServerHooked = true
                end
            end
        end
        hookTracers()
    end
    local function getRate(tool)
        if not tool then return 0.2 end
        local attr = tonumber(tool:GetAttribute("FireRate"))
        if attr then return math.max(0.05, attr) end
        local ok, st = pcall(function() return require(tool.GunStates) end)
        if ok and type(st) == "table" and tonumber(st.FireRate) then return math.max(0.05, tonumber(st.FireRate)) end
        return select(1, getGunDefaults(tool.Name))
    end
    local function isEmptyOrReloading(tool)
        if (WeaponHUD and WeaponHUD.IsReloading and WeaponHUD.IsReloading())
            or tool:GetAttribute("Reloading") == true
            or tool:GetAttribute("IsReloading") == true then
            return true
        end
        return false
    end
    local function tryShoot()
        local env = (typeof(getgenv) == "function" and getgenv()) or _G
        if hooksInstalled or env._NF_NamecallHookedV4 or env._NF_HookIntercepted or not Settings.SilentAim then
            return
        end
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if not tool or not isGun(tool) or isEmptyOrReloading(tool) then return end
        local now = os.clock()
        if (now - lastFire) < math.max(0.08, getRate(tool)) then return end
        local _, part = getShotTarget()
        local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
        local shootEv = getShootEvent()
        if not part or not head or not shootEv then return end
        local aimPos = predictAimPosition(part) or part.Position
        fireCleanShootEvent(shootEv, tool, head.Position, aimPos, part, getGunPelletCount(tool))
        lastFire = now
    end
    local function triggerFallbackCheck()
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if not tool or not isGun(tool) then return end
        local env = (typeof(getgenv) == "function" and getgenv()) or _G
        if not hooksInstalled and not env._NF_NamecallHookedV4 and not env._NF_HookIntercepted then
            tryShoot()
        end
    end
    trackConn(UserInputService.InputBegan:Connect(function(input, gpe)
        local ut = input.UserInputType
        if ut == Enum.UserInputType.MouseButton1 then
            if not gpe then
                lastShotInput, shooting = os.clock(), true
                triggerFallbackCheck()
            end
        elseif ut == Enum.UserInputType.Touch then
            lastShotInput = os.clock()
            if not gpe then
                shooting = true
                triggerFallbackCheck()
            end
        end
    end))
    trackConn(UserInputService.InputEnded:Connect(function(input)
        local ut = input.UserInputType
        if ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.Touch then shooting = false end
    end))
    trackConn(RunService.Heartbeat:Connect(function()
        if shooting and Settings.SilentAim and not hooksInstalled then
            local isMobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
            if isMobile or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then tryShoot() else shooting = false end
        end
    end))
    local actConn, deactConn = nil, nil
    local function bindTool(tool)
        if actConn then actConn:Disconnect(); actConn = nil end
        if deactConn then deactConn:Disconnect(); deactConn = nil end
        if tool and tool:IsA("Tool") and isGun(tool) then
            hookTracers()
            actConn = trackConn(tool.Activated:Connect(function()
                lastShotInput, shooting = os.clock(), true
                triggerFallbackCheck()
            end))
            deactConn = trackConn(tool.Deactivated:Connect(function()
                shooting = false
            end))
        end
    end
    local function watchChar(char)
        if not char then return end
        local cur = char:FindFirstChildOfClass("Tool")
        if cur then bindTool(cur) end
        trackConn(char.ChildAdded:Connect(function(c) if c:IsA("Tool") then bindTool(c) end end))
        trackConn(char.ChildRemoved:Connect(function(c)
            if c:IsA("Tool") then
                shooting = false
                if actConn then actConn:Disconnect(); actConn = nil end
                if deactConn then deactConn:Disconnect(); deactConn = nil end
            end
        end))
    end
    watchChar(LocalPlayer.Character)
    trackConn(LocalPlayer.CharacterAdded:Connect(watchChar))
    return { GetTarget = getTarget }
end)()

local VisualExtras = (function()
    local PURPLE, PURPLE_BRIGHT = Color3.fromRGB(165, 95, 255), Color3.fromRGB(215, 160, 255)
    local WORLD_TINTS = {
        Purple = { tint = Color3.fromRGB(220, 185, 255), amb = Color3.fromRGB(70, 45, 110), out = Color3.fromRGB(95, 65, 145) },
        Pink   = { tint = Color3.fromRGB(255, 185, 230), amb = Color3.fromRGB(110, 45, 85), out = Color3.fromRGB(145, 65, 115) },
        Blue   = { tint = Color3.fromRGB(180, 210, 255), amb = Color3.fromRGB(40, 65, 115), out = Color3.fromRGB(60, 90, 150) },
        Cyan   = { tint = Color3.fromRGB(175, 245, 255), amb = Color3.fromRGB(35, 95, 115), out = Color3.fromRGB(55, 130, 150) },
        Red    = { tint = Color3.fromRGB(255, 180, 180), amb = Color3.fromRGB(110, 40, 40), out = Color3.fromRGB(145, 60, 60) },
        Green  = { tint = Color3.fromRGB(185, 255, 200), amb = Color3.fromRGB(40, 105, 55), out = Color3.fromRGB(60, 140, 80) },
        Orange = { tint = Color3.fromRGB(255, 215, 175), amb = Color3.fromRGB(115, 70, 35), out = Color3.fromRGB(150, 95, 50) },
        White  = { tint = Color3.fromRGB(245, 245, 255), amb = Color3.fromRGB(110, 110, 115), out = Color3.fromRGB(135, 135, 145) },
    }
    local GALAXY_TEX    = { "15536110634", "15536112543", "15536116141", "15536114370", "15536118762", "15536117282", moon = "4547507884", sun = "6196665106" }
    local AESTHETIC_TEX = { "12635309703", "12635311686", "12635312870", "12635313718", "12635315817", "12635316856", moon = "1345054856", sun = "1345009717" }
    local NEBULA_TEX    = { "159454299", "159454296", "159454293", "159454286", "159454300", "159454288" }
    local SPACE_TEX     = { "218955819", "218953419", "218954524", "218958493", "218957134", "218950090" }
    local NIGHT_TEX     = { "1045964490", "1045964368", "1045964655", "1045964655", "1045964655", "1045962969" }
    local SKY_PRESETS = {
        ["Purple Galaxy"] = { tex = GALAXY_TEX,    clock = 0.0,   stars = 5000, celestial = true, moon = 20, haze = 0.2, glare = 0.25, shiftTop = Color3.fromRGB(185, 115, 255), shiftBot = Color3.fromRGB(55, 25, 105),  fog = Color3.fromRGB(75, 45, 120),  atmCol = Color3.fromRGB(175, 100, 255), atmDecay = Color3.fromRGB(75, 25, 140),  atmDens = 0.05, cloudCol = Color3.fromRGB(190, 130, 255), cloudCover = 0.2 },
        ["Aesthetic Sky"] = { tex = AESTHETIC_TEX, clock = 18.2,  stars = 3500, celestial = true, moon = 16, haze = 0.25, glare = 0.35, shiftTop = Color3.fromRGB(240, 145, 255), shiftBot = Color3.fromRGB(100, 45, 135), fog = Color3.fromRGB(150, 85, 165), atmCol = Color3.fromRGB(235, 140, 240), atmDecay = Color3.fromRGB(115, 45, 135), atmDens = 0.06, cloudCol = Color3.fromRGB(255, 175, 235), cloudCover = 0.25 },
        ["Purple Nebula"] = { tex = NEBULA_TEX,    clock = 22.5,  stars = 5000, celestial = true, moon = 18, haze = 0.2, glare = 0.25, shiftTop = Color3.fromRGB(195, 115, 255), shiftBot = Color3.fromRGB(65, 25, 115),  fog = Color3.fromRGB(85, 45, 130),  atmCol = Color3.fromRGB(175, 100, 255), atmDecay = Color3.fromRGB(75, 25, 140),  atmDens = 0.06, cloudCol = Color3.fromRGB(190, 130, 255), cloudCover = 0.25 },
        ["Deep Space"]    = { tex = SPACE_TEX,     clock = 0.0,   stars = 5000, celestial = true, moon = 20, haze = 0.15, glare = 0.2, shiftTop = Color3.fromRGB(120, 95, 245),  shiftBot = Color3.fromRGB(30, 20, 75),   fog = Color3.fromRGB(45, 35, 95),   atmCol = Color3.fromRGB(110, 95, 235),  atmDecay = Color3.fromRGB(35, 25, 85),   atmDens = 0.05, cloudCol = Color3.fromRGB(130, 115, 225), cloudCover = 0.2 },
        ["Night Stars"]   = { tex = NIGHT_TEX,     clock = 0.0,   stars = 5000, celestial = true, moon = 22, haze = 0.15, glare = 0.2, shiftTop = Color3.fromRGB(95, 65, 165),   shiftBot = Color3.fromRGB(20, 15, 45),   fog = Color3.fromRGB(35, 25, 65),   atmCol = Color3.fromRGB(90, 60, 155),   atmDecay = Color3.fromRGB(30, 15, 65),   atmDens = 0.05, cloudCol = Color3.fromRGB(115, 85, 185),  cloudCover = 0.2 },
        ["Clear Day"]     = { tex = nil,           clock = 14.0,  stars = 0,    celestial = true, moon = 11, haze = 0.4, glare = 0.2,  shiftTop = Color3.fromRGB(180, 220, 255), shiftBot = Color3.fromRGB(140, 175, 220), fog = Color3.fromRGB(190, 215, 240), atmCol = Color3.fromRGB(165, 210, 255), atmDecay = Color3.fromRGB(110, 165, 225), atmDens = 0.08, cloudCol = Color3.fromRGB(255, 255, 255), cloudCover = 0.25 },
    }
    local STAR_COLORS = { Color3.fromRGB(195, 125, 255), Color3.fromRGB(225, 170, 255), Color3.fromRGB(155, 80, 255), Color3.fromRGB(245, 225, 255) }
    local guiParent = getSafeGuiParent()
    if guiParent then
        local old = guiParent:FindFirstChild("NightFall_VisualsHUD")
        if old then pcall(function() old:Destroy() end) end
    end
    local visualsGui = mk("ScreenGui", { Name = "NightFall_VisualsHUD", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5 })
    if guiParent then pcall(function() visualsGui.Parent = guiParent end) end
    local overlayFolder = mk("Folder", { Name = "PlayerOverlays" }, visualsGui)
    local boxPool, tracerPool = {}, {}
    local function ensureBox(player)
        if boxPool[player] then return boxPool[player] end
        local box = mk("Frame", { Name = "Box_" .. player.Name, BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false }, overlayFolder)
        local stroke = mk("UIStroke", { Thickness = 1.4, Color = PURPLE }, box)
        local hpBg = mk("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0, -4, 0, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = Color3.fromRGB(18, 18, 22), BackgroundTransparency = 0.25, BorderSizePixel = 0, Visible = false }, box)
        local hpFill = mk("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(80, 255, 130), BorderSizePixel = 0 }, hpBg)
        local wpn = mk("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(140, 14), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = PURPLE_BRIGHT, TextStrokeTransparency = 0.35, Text = "", Visible = false }, box)
        boxPool[player] = { Box = box, Stroke = stroke, HPBg = hpBg, HPFill = hpFill, Weapon = wpn }
        return boxPool[player]
    end
    local function ensureTracer(player)
        if tracerPool[player] then return tracerPool[player] end
        tracerPool[player] = mk("Frame", { Name = "Tracer_" .. player.Name, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = PURPLE, BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false }, overlayFolder)
        return tracerPool[player]
    end
    trackConn(Players.PlayerRemoving:Connect(function(p)
        if boxPool[p] then pcall(function() boxPool[p].Box:Destroy() end); boxPool[p] = nil end
        if tracerPool[p] then pcall(function() tracerPool[p]:Destroy() end); tracerPool[p] = nil end
    end))
    local snapLine = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = PURPLE_BRIGHT, BackgroundTransparency = 0.1, BorderSizePixel = 0, Visible = false }, visualsGui)
    local snapRing = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false }, visualsGui)
    mk("UICorner", { CornerRadius = UDim.new(1, 0) }, snapRing)
    mk("UIStroke", { Thickness = 1.6, Color = PURPLE_BRIGHT }, snapRing)
    local crosshairRoot = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, Visible = false }, visualsGui)
    local function makeArm(name)
        local arm = mk("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = PURPLE_BRIGHT, BorderSizePixel = 0 }, crosshairRoot)
        mk("UIStroke", { Thickness = 1, Color = Color3.fromRGB(10, 10, 14), Transparency = 0.25 }, arm)
        return arm
    end
    local chDot = makeArm("Dot")
    chDot.Size, chDot.Position = UDim2.fromOffset(3, 3), UDim2.fromScale(0.5, 0.5)
    mk("UICorner", { CornerRadius = UDim.new(1, 0) }, chDot)
    local chTop, chBottom, chLeft, chRight = makeArm("Top"), makeArm("Bottom"), makeArm("Left"), makeArm("Right")
    local hitmarkerRoot = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Visible = false }, visualsGui)
    local hitTicks = {}
    for idx, s in ipairs({ { -6, -6, 45 }, { 6, -6, -45 }, { -6, 6, -45 }, { 6, 6, 45 } }) do
        local t = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, s[1], 0.5, s[2]), Size = UDim2.fromOffset(9, 2), Rotation = s[3], BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, hitmarkerRoot)
        mk("UIStroke", { Thickness = 1, Color = PURPLE }, t)
        hitTicks[idx] = t
    end
    local STAR_TEX = "rbxassetid://122000198974865"
    for _, oldParent in ipairs({ Workspace, Workspace.CurrentCamera }) do
        if oldParent then
            for _, oldName in ipairs({ "NF_PurpleStars", "NF_NightParticles", "NF_KillEffects" }) do
                local old = oldParent:FindFirstChild(oldName)
                if old then pcall(function() old:Destroy() end) end
            end
        end
    end
    local killFolder = mk("Folder", { Name = "NF_KillEffects" }, Workspace)
    local burstPart = mk("Part", { Name = "NF_KillBurst", Size = Vector3.new(0.4, 0.4, 0.4), Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Massless = true }, killFolder)
    local burstStar = Instance.new("ParticleEmitter")
    burstStar.Name = "KillBurstStar"
    burstStar.Texture = STAR_TEX
    burstStar.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 255)), ColorSequenceKeypoint.new(0.4, PURPLE_BRIGHT), ColorSequenceKeypoint.new(1, PURPLE) })
    burstStar.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0), NumberSequenceKeypoint.new(0.7, 0.15), NumberSequenceKeypoint.new(1, 1) })
    burstStar.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.95), NumberSequenceKeypoint.new(1, 0) })
    burstStar.Lifetime = NumberRange.new(0.75, 1.35)
    burstStar.Rate = 0
    burstStar.Speed = NumberRange.new(7, 16)
    burstStar.SpreadAngle = Vector2.new(180, 180)
    burstStar.Drag = 2.8
    burstStar.LockedToPart = false
    burstStar.LightEmission = 1
    burstStar.Brightness = 2.5
    burstStar.Rotation = NumberRange.new(0, 360)
    burstStar.RotSpeed = NumberRange.new(-120, 120)
    burstStar.Enabled = false
    burstStar.Parent = burstPart
    local burstEmbers = Instance.new("ParticleEmitter")
    burstEmbers.Name = "KillBurstEmbers"
    burstEmbers.Texture = STAR_TEX
    burstEmbers.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(245, 215, 255)), ColorSequenceKeypoint.new(0.5, PURPLE_BRIGHT), ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 45, 210)) })
    burstEmbers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.65, 0.35), NumberSequenceKeypoint.new(1, 1) })
    burstEmbers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.4, 0.55), NumberSequenceKeypoint.new(1, 0) })
    burstEmbers.Lifetime = NumberRange.new(1.1, 1.8)
    burstEmbers.Rate = 0
    burstEmbers.Speed = NumberRange.new(3, 9)
    burstEmbers.Acceleration = Vector3.new(0, 12, 0)
    burstEmbers.SpreadAngle = Vector2.new(75, 75)
    burstEmbers.Drag = 1.6
    burstEmbers.LockedToPart = false
    burstEmbers.LightEmission = 1
    burstEmbers.Brightness = 2.2
    burstEmbers.Enabled = false
    burstEmbers.Parent = burstPart
    local killWaves = {}
    local killRigs = {}
    local killSparks = {}
    local activeRespawns = {}
    local MAX_RIGS = 10
    local MAX_SPARKS = 72
    local APPEARANCE_CLASSES = { Shirt = true, Pants = true, ShirtGraphic = true, BodyColors = true, CharacterMesh = true }
    local function ensureKillFolder()
        if not killFolder or not killFolder.Parent then killFolder = mk("Folder", { Name = "NF_KillEffects" }, Workspace) end
        return killFolder
    end
    local function destroyEntryModel(list, idx)
        local entry = table.remove(list, idx)
        if entry and entry.Root then
            pcall(function() entry.Root:Destroy() end)
        end
    end
    local function saveAndHidePart(srcPart, saveList)
        pcall(function()
            if saveList then table.insert(saveList, { Obj = srcPart, Val = srcPart.Transparency }) end
            srcPart.Transparency = 1
            srcPart.CanCollide = false
            for _, child in ipairs(srcPart:GetDescendants()) do
                if child:IsA("Decal") or child:IsA("Texture") then
                    if saveList then table.insert(saveList, { Obj = child, Val = child.Transparency }) end
                    child.Transparency = 1
                end
            end
        end)
    end
    local function buildAppearanceRig(sourceChar, rigName, fillTransp, outlineTransp)
        local rig = Instance.new("Model")
        rig.Name = rigName
        for _, child in ipairs(sourceChar:GetChildren()) do
            if APPEARANCE_CLASSES[child.ClassName] then child:Clone().Parent = rig end
        end
        local rigHum = Instance.new("Humanoid")
        rigHum.Name = "NF_VisualHum"
        rigHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        rigHum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
        rigHum.MaxHealth = 100
        rigHum.Health = 100
        rigHum.BreakJointsOnDeath = false
        rigHum.RequiresNeck = false
        rigHum.PlatformStand = true
        pcall(function() rigHum:SetStateEnabled(Enum.HumanoidStateType.Dead, false) end)
        pcall(function() rigHum.EvaluateStateMachine = false end)
        rigHum.Parent = rig
        local hl = mk("Highlight", { Adornee = rig, FillColor = PURPLE, FillTransparency = fillTransp or 0.9, OutlineColor = PURPLE_BRIGHT, OutlineTransparency = outlineTransp or 0.15, DepthMode = Enum.HighlightDepthMode.Occluded }, rig)
        return rig, hl
    end
    local function cloneVisualPart(srcPart, rig, withTrail)
        local chunk = srcPart:Clone()
        if not chunk then return nil end
        for _, desc in ipairs(chunk:GetDescendants()) do
            if desc:IsA("JointInstance") or desc:IsA("Constraint") or desc:IsA("WeldConstraint")
                or desc:IsA("LuaSourceContainer") or desc:IsA("Sound")
                or desc:IsA("LayerCollector") or desc:IsA("TouchTransmitter") then
                desc:Destroy()
            end
        end
        chunk.Name = srcPart.Name
        chunk.CanQuery = false
        chunk.CanTouch = false
        chunk.Massless = false
        chunk.CFrame = srcPart.CFrame
        local trail = nil
        if withTrail and not srcPart.Parent:IsA("Accessory") then
            local a0 = mk("Attachment", { Position = Vector3.new(0, 0.4, 0) }, chunk)
            local a1 = mk("Attachment", { Position = Vector3.new(0, -0.4, 0) }, chunk)
            trail = mk("Trail", {
                Attachment0 = a0,
                Attachment1 = a1,
                Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 255)), ColorSequenceKeypoint.new(0.4, PURPLE_BRIGHT), ColorSequenceKeypoint.new(1, PURPLE) }),
                Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }),
                Lifetime = 0.42,
                MinLength = 0.08,
                LightEmission = 1,
                FaceCamera = true,
            }, chunk)
        end
        chunk.Parent = rig
        return chunk, trail
    end
    local function spawnKillShards(position, count, speedScale)
        local folder = ensureKillFolder()
        for _ = 1, (count or 12) do
            while #killSparks >= MAX_SPARKS do
                destroyEntryModel(killSparks, 1)
            end
            local size = 0.24 + math.random() * 0.3
            local spark = mk("Part", {
                Name = "NF_KillSpark",
                Material = Enum.Material.Neon,
                Color = math.random() > 0.45 and PURPLE_BRIGHT or Color3.fromRGB(245, 220, 255),
                Transparency = 0.05,
                Anchored = false, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
                Size = Vector3.new(size, size * 1.4, size),
                CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
            })
            local s0 = mk("Attachment", { Position = Vector3.new(0, size * 0.5, 0) }, spark)
            local s1 = mk("Attachment", { Position = Vector3.new(0, -size * 0.5, 0) }, spark)
            mk("Trail", { Attachment0 = s0, Attachment1 = s1, Color = ColorSequence.new(Color3.fromRGB(255, 240, 255), PURPLE), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }), Lifetime = 0.35, MinLength = 0.05, LightEmission = 1, FaceCamera = true }, spark)
            spark.Parent = folder
            local dir = Vector3.new(math.random() * 2 - 1, math.random() * 1.4 + 0.15, math.random() * 2 - 1).Unit
            spark.AssemblyLinearVelocity = dir * (math.random(32, 74) * (speedScale or 1))
            spark.AssemblyAngularVelocity = Vector3.new(math.random(-30, 30), math.random(-30, 30), math.random(-30, 30))
            table.insert(killSparks, { Root = spark, Born = os.clock(), Lifetime = 1.6 + math.random() * 0.7 })
        end
    end
    local function spawnKillEffect(position, targetChar, overrideMode)
        local folder = ensureKillFolder()
        local mode = overrideMode or Settings.KillEffectStyle or "Shatter"
        local isBlast = mode == "Explosion"
        local isVortex = mode == "Vortex"
        local isAscend = mode == "Ascension"
        local waveCenter = isVortex and (position + Vector3.new(0, 3.2, 0)) or position
        local ringOuter = mk("Part", {
            Name = "NF_KillRingOuter", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon,
            Color = isVortex and PURPLE_BRIGHT or PURPLE, Transparency = 0.12,
            Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
            Size = Vector3.new(0.24, 1.5, 1.5),
            CFrame = CFrame.new(waveCenter) * CFrame.Angles(0, 0, math.rad(90)),
        }, folder)
        local ringInner = mk("Part", {
            Name = "NF_KillRingInner", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon,
            Color = Color3.fromRGB(245, 225, 255), Transparency = 0.08,
            Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
            Size = Vector3.new(0.18, 1.2, 1.2),
            CFrame = CFrame.new(waveCenter) * CFrame.Angles(math.rad(isVortex and 12 or 22), 0, math.rad(72)),
        }, folder)
        local orb = mk("Part", {
            Name = "NF_KillOrb", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon,
            Color = isVortex and Color3.fromRGB(22, 6, 42) or PURPLE_BRIGHT, Transparency = 0.08,
            Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
            Size = Vector3.new(2.0, 2.0, 2.0),
            CFrame = CFrame.new(waveCenter),
        }, folder)
        local light = mk("PointLight", { Color = PURPLE_BRIGHT, Brightness = isBlast and 5 or 3.5, Range = isBlast and 28 or 20 }, orb)
        local pillar = mk("Part", {
            Name = "NF_KillPillar", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon,
            Color = isAscend and Color3.fromRGB(230, 185, 255) or PURPLE_BRIGHT,
            Transparency = isVortex and 1 or 0.25,
            Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
            Size = Vector3.new(2, 3.2, 3.2),
            CFrame = CFrame.new(position + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
        }, folder)
        table.insert(killWaves, { Mode = mode, RingOuter = ringOuter, RingInner = ringInner, Orb = orb, Light = light, Pillar = pillar, Position = waveCenter, Born = os.clock(), Lifetime = (isVortex and 2.5) or (isAscend and 2.4) or (isBlast and 0.9) or 0.72 })
        if burstPart and burstPart.Parent then
            burstPart.CFrame = CFrame.new(waveCenter)
            burstStar:Emit(isBlast and 42 or 26)
            burstEmbers:Emit(isBlast and 45 or (isAscend and 38 or 28))
        end
        if not isVortex then spawnKillShards(position, isBlast and 18 or 12, isBlast and 1.45 or 1.0) end
        if targetChar and targetChar.Parent then
            while #killRigs >= MAX_RIGS do
                destroyEntryModel(killRigs, 1)
            end
            local rig, hl = buildAppearanceRig(targetChar, "NF_KillShatter", 0.9, 0.15)
            rig.Parent = folder
            local parts, decals = {}, {}
            for _, desc in ipairs(targetChar:GetDescendants()) do
                if #parts >= 24 then break end
                if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart"
                    and desc.Transparency < 0.98 and not desc:FindFirstAncestorOfClass("Tool") then
                    saveAndHidePart(desc, nil)
                    local chunk = cloneVisualPart(desc, rig, not isAscend)
                    if chunk then
                        local kinematic = isVortex or isAscend
                        chunk.Anchored = kinematic
                        chunk.CanCollide = not kinematic
                        local rel = desc.Position - waveCenter
                        local baseAng = math.atan2(rel.Z, rel.X)
                        if not kinematic then
                            local outDir = rel.Magnitude > 0.12
                                and rel.Unit
                                or Vector3.new(math.random() * 2 - 1, 0.25, math.random() * 2 - 1).Unit
                            local mul = isBlast and 1.55 or 1.0
                            chunk.AssemblyLinearVelocity = outDir * (math.random(24, 54) * mul)
                                + Vector3.new(math.random(-14, 14) * mul, math.random(24, 50) * mul, math.random(-14, 14) * mul)
                            chunk.AssemblyAngularVelocity = Vector3.new(math.random(-22, 22), math.random(-22, 22), math.random(-22, 22))
                        end
                        table.insert(parts, {
                            Part = chunk,
                            BaseTransp = chunk.Transparency,
                            StartPos = desc.Position,
                            StartCF = desc.CFrame,
                            Rel = rel,
                            Radius = math.max(1.5, Vector3.new(rel.X, 0, rel.Z).Magnitude + math.random() * 3.5),
                            Angle = baseAng,
                            SpinAxis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit,
                            SpinSpeed = 2.5 + math.random() * 5,
                            Drift = Vector3.new((math.random() - 0.5) * 3, 4.5 + math.random() * 4.5, (math.random() - 0.5) * 3),
                        })
                        for _, sub in ipairs(chunk:GetDescendants()) do
                            if sub:IsA("Decal") or sub:IsA("Texture") then
                                table.insert(decals, { Obj = sub, BaseTransp = sub.Transparency })
                            end
                        end
                    end
                end
            end
            if #parts > 0 then
                table.insert(killRigs, { Mode = mode, Center = waveCenter, Root = rig, Highlight = hl, Parts = parts, Decals = decals, Born = os.clock(), Lifetime = isVortex and 2.55 or (isAscend and 3.8 or (4.2 + math.random() * 0.9)) })
            else
                rig:Destroy()
            end
        end
    end
    local function restoreRespawnEntry(entry)
        if not entry then return end
        if entry.Saved then
            for _, item in ipairs(entry.Saved) do
                if item.Obj and item.Obj.Parent then
                    pcall(function()
                        item.Obj.Transparency = item.Val
                        if item.Obj:IsA("BasePart") then item.Obj.CanCollide = item.Collide end
                    end)
                end
            end
            entry.Saved = nil
        end
        if entry.Root then pcall(function() entry.Root:Destroy() end) end
        if entry.Ring then pcall(function() entry.Ring:Destroy() end) end
    end
    local function spawnRespawnAssembly(char)
        if not Settings.RespawnEffect or not char or not char.Parent then return end
        task.spawn(function()
            local deadline = os.clock() + 2.5
            local hrp, torso
            while os.clock() < deadline and char.Parent and Settings.RespawnEffect do
                hrp = char:FindFirstChild("HumanoidRootPart")
                torso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
                if hrp and torso then break end
                task.wait(0.05)
            end
            if not char.Parent or not hrp or not torso or not Settings.RespawnEffect then return end
            task.wait(0.06)
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not char.Parent or not hum or hum.Health <= 0 then return end
            local folder = ensureKillFolder()
            local rig, hl = buildAppearanceRig(char, "NF_RespawnRig", 0.85, 0.1)
            rig.Parent = folder
            local ring = mk("Part", {
                Name = "NF_RespawnRing", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon,
                Color = PURPLE_BRIGHT, Transparency = 0.25,
                Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
                Size = Vector3.new(0.18, 9, 9),
                CFrame = CFrame.new(hrp.Position - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
            }, folder)
            local saved, items = {}, {}
            local idx = 0
            for _, desc in ipairs(char:GetDescendants()) do
                if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart"
                    and desc.Transparency < 0.98 and not desc:FindFirstAncestorOfClass("Tool") then
                    local partOrigTransp, partOrigCollide = desc.Transparency, desc.CanCollide
                    table.insert(saved, { Obj = desc, Val = partOrigTransp, Collide = partOrigCollide })
                    for _, sub in ipairs(desc:GetDescendants()) do
                        if sub:IsA("Decal") or sub:IsA("Texture") then
                            table.insert(saved, { Obj = sub, Val = sub.Transparency })
                        end
                    end
                    local chunk, trail = cloneVisualPart(desc, rig, true)
                    saveAndHidePart(desc, nil)
                    if chunk then
                        idx += 1
                        chunk.Anchored = true
                        chunk.CanCollide = false
                        local angle = (idx / 8) * math.pi * 2 + math.random() * 0.6
                        local rad = 10 + math.random() * 6
                        local hOff = 2 + math.random() * 7.5
                        local startCF = CFrame.new(hrp.Position + Vector3.new(math.cos(angle) * rad, hOff, math.sin(angle) * rad))
                            * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
                        chunk.CFrame = startCF
                        table.insert(items, {
                            LivePart = desc,
                            Chunk = chunk,
                            Trail = trail,
                            StartCF = startCF,
                            Swirl = Vector3.new(-math.sin(angle), 0.35, math.cos(angle)) * (2.5 + math.random() * 2.5),
                            Delay = math.min(0.45, (idx - 1) * 0.055),
                            Dur = 0.68,
                            Snapped = false,
                            OrigTransp = partOrigTransp,
                            OrigCollide = partOrigCollide,
                        })
                    end
                end
            end
            if #items == 0 then
                rig:Destroy(); ring:Destroy()
                return
            end
            if burstPart and burstPart.Parent then
                burstPart.CFrame = CFrame.new(hrp.Position)
                burstEmbers:Emit(22)
            end
            table.insert(activeRespawns, { Char = char, Root = rig, Highlight = hl, Ring = ring, Saved = saved, Items = items, Born = os.clock(), TotalDur = 1.22 })
        end)
    end
    local activeDeaths = {}
    local deathHandled = setmetatable({}, { __mode = "k" })

    local function spawnDeathEffect(char, position)
        if not char or not char.Parent then return end
        local folder = ensureKillFolder()
        local style = Settings.DeathEffectStyle or "Shadow Dissolve"

        local fxRoot = Instance.new("Model")
        fxRoot.Name = "NF_DeathFX"
        fxRoot.Parent = folder

        local rigColor = (style == "Crystal Freeze" and Color3.fromRGB(220, 195, 255))
            or (style == "Orbital Strike" and Color3.fromRGB(255, 235, 255))
            or Color3.fromRGB(45, 15, 80)
        local rig, hl = buildAppearanceRig(char, "NF_DeathRig", style == "Shadow Dissolve" and 0.35 or 0.7, 0.1)
        if hl then
            hl.FillColor = rigColor
            hl.OutlineColor = style == "Shadow Dissolve" and Color3.fromRGB(160, 75, 255) or PURPLE_BRIGHT
        end
        rig.Parent = fxRoot

        local parts, decals, crystals, rings = {}, {}, {}, {}
        for _, desc in ipairs(char:GetDescendants()) do
            if #parts >= 24 then break end
            if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart"
                and desc.Transparency < 0.98 and not desc:FindFirstAncestorOfClass("Tool") then
                saveAndHidePart(desc, nil)
                local chunk, trail = cloneVisualPart(desc, rig, style ~= "Shadow Dissolve")
                if chunk then
                    chunk.Anchored = (style ~= "Orbital Strike")
                    chunk.CanCollide = (style == "Orbital Strike")
                    if trail then trail.Enabled = (style == "Orbital Strike") end
                    if style == "Shadow Dissolve" then
                        chunk.Material = Enum.Material.Neon
                        chunk.Color = Color3.fromRGB(70, 25, 130)
                    elseif style == "Crystal Freeze" then
                        chunk.Material = Enum.Material.Glass
                        chunk.Color = Color3.fromRGB(190, 145, 255)
                    elseif style == "Orbital Strike" then
                        local out = Vector3.new(math.random() * 2 - 1, 0.8 + math.random() * 1.4, math.random() * 2 - 1).Unit
                        chunk.AssemblyLinearVelocity = out * math.random(34, 64)
                        chunk.AssemblyAngularVelocity = Vector3.new(math.random(-24, 24), math.random(-24, 24), math.random(-24, 24))
                    end
                    local delayOrder = (desc.Name:find("Leg") and 0)
                        or (desc.Name == "Torso" and 0.25)
                        or (desc.Name:find("Arm") and 0.45)
                        or 0.65
                    table.insert(parts, {
                        Part = chunk,
                        Trail = trail,
                        BaseTransp = chunk.Transparency,
                        StartCF = desc.CFrame,
                        Delay = delayOrder * 0.45,
                        DriftY = 2.5 + math.random() * 2.5,
                    })
                    for _, sub in ipairs(chunk:GetDescendants()) do
                        if sub:IsA("Decal") or sub:IsA("Texture") then
                            table.insert(decals, { Obj = sub, BaseTransp = sub.Transparency })
                        end
                    end
                end
            end
        end

        local lightPart = mk("Part", {
            Name = "NF_DeathLight", Size = Vector3.new(0.5, 0.5, 0.5), Transparency = 1,
            Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = CFrame.new(position),
        }, fxRoot)
        local light = mk("PointLight", { Color = PURPLE_BRIGHT, Brightness = style == "Orbital Strike" and 7 or 4, Range = style == "Orbital Strike" and 34 or 22 }, lightPart)

        local beam = nil
        if style == "Shadow Dissolve" then
            local rune = mk("Part", {
                Name = "NF_DeathRune", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon,
                Color = PURPLE, Transparency = 0.25, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
                Size = Vector3.new(0.14, 2, 2), CFrame = CFrame.new(position - Vector3.new(0, 2.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
            }, fxRoot)
            table.insert(rings, { Part = rune, MaxSize = 14, Delay = 0 })
            if burstPart and burstPart.Parent then
                burstPart.CFrame = CFrame.new(position)
                burstEmbers:Emit(48)
            end
        elseif style == "Crystal Freeze" then
            for _ = 1, 14 do
                local len = 1.6 + math.random() * 2.2
                local w = 0.45 + math.random() * 0.45
                local dir = Vector3.new(math.random() * 2 - 1, math.random() * 1.1 + 0.1, math.random() * 2 - 1).Unit
                local crystal = mk("Part", {
                    Name = "NF_DeathCrystal", Material = Enum.Material.Neon, Color = math.random() > 0.4 and PURPLE_BRIGHT or Color3.fromRGB(220, 200, 255),
                    Transparency = 0.18, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
                    Size = Vector3.new(w, len, w),
                    CFrame = CFrame.lookAt(position, position + dir) * CFrame.Angles(math.rad(90), math.random() * 3, 0) * CFrame.new(0, len * 0.35, 0),
                }, fxRoot)
                table.insert(crystals, { Part = crystal, Dir = dir })
            end
            if burstPart and burstPart.Parent then
                burstPart.CFrame = CFrame.new(position)
                burstStar:Emit(20)
            end
        elseif style == "Orbital Strike" then
            beam = mk("Part", {
                Name = "NF_OrbitalBeam", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon,
                Color = Color3.fromRGB(245, 225, 255), Transparency = 0.05,
                Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
                Size = Vector3.new(100, 5.5, 5.5), CFrame = CFrame.new(position + Vector3.new(0, 48, 0)) * CFrame.Angles(0, 0, math.rad(90)),
            }, fxRoot)
            for idx = 0, 2 do
                local ring = mk("Part", {
                    Name = "NF_OrbitalRing", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon,
                    Color = idx == 1 and Color3.fromRGB(250, 235, 255) or PURPLE_BRIGHT, Transparency = 0.1,
                    Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
                    Size = Vector3.new(0.24, 1.5, 1.5), CFrame = CFrame.new(position - Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
                }, fxRoot)
                table.insert(rings, { Part = ring, MaxSize = 20 + idx * 5, Delay = idx * 0.12 })
            end
            if burstPart and burstPart.Parent then
                burstPart.CFrame = CFrame.new(position)
                burstStar:Emit(45)
                burstEmbers:Emit(45)
            end
        end

        table.insert(activeDeaths, {
            Style = style,
            Root = fxRoot,
            Highlight = hl,
            Light = light,
            Position = position,
            Beam = beam,
            Parts = parts,
            Decals = decals,
            Crystals = crystals,
            Rings = rings,
            Shattered = false,
            Born = os.clock(),
            Lifetime = style == "Orbital Strike" and 2.5 or 3.1,
        })
    end

    local function bindDeathWatcher(char)
        if not char then return end
        task.spawn(function()
            local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 4)
            if not hum or not char.Parent then return end
            trackConn(hum.Died:Connect(function()
                if not Settings.DeathEffect or deathHandled[char] then return end
                deathHandled[char] = true
                local ref = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("Head")
                if ref then spawnDeathEffect(char, ref.Position) end
            end))
        end)
    end
    if LocalPlayer.Character then bindDeathWatcher(LocalPlayer.Character) end
    trackConn(LocalPlayer.CharacterAdded:Connect(function(char)
        bindDeathWatcher(char)
        spawnRespawnAssembly(char)
    end))
    local function clearKillEffects()
        for _, wave in ipairs(killWaves) do
            for _, obj in ipairs({ wave.RingOuter, wave.RingInner, wave.Orb, wave.Pillar }) do
                if obj then pcall(function() obj:Destroy() end) end
            end
        end
        killWaves = {}
        while #killRigs > 0 do destroyEntryModel(killRigs, #killRigs) end
        while #killSparks > 0 do destroyEntryModel(killSparks, #killSparks) end
        while #activeDeaths > 0 do destroyEntryModel(activeDeaths, #activeDeaths) end
        for i = #activeRespawns, 1, -1 do
            restoreRespawnEntry(table.remove(activeRespawns, i))
        end
    end
    local function stepKillEffects(now)
        for index = #killWaves, 1, -1 do
            local wave = killWaves[index]
            local progress = (now - wave.Born) / wave.Lifetime
            if progress >= 1 then
                for _, obj in ipairs({ wave.RingOuter, wave.RingInner, wave.Orb, wave.Pillar }) do
                    if obj then pcall(function() obj:Destroy() end) end
                end
                table.remove(killWaves, index)
            else
                local eased = 1 - (1 - progress) * (1 - progress)
                if wave.Mode == "Vortex" then
                    local spin = progress * 14
                    local pulse = math.sin(progress * math.pi)
                    if wave.Orb.Parent then
                        local orbS = 0.8 + pulse * 3.0
                        wave.Orb.Size = Vector3.new(orbS, orbS, orbS)
                        wave.Orb.Transparency = progress > 0.8 and ((progress - 0.8) / 0.2) or 0.05
                    end
                    if wave.RingOuter.Parent then
                        local rS = 1.5 + pulse * 10
                        wave.RingOuter.Size = Vector3.new(0.2, rS, rS)
                        wave.RingOuter.CFrame = CFrame.new(wave.Position) * CFrame.Angles(math.sin(spin * 0.4) * 0.4, spin, math.rad(90))
                        wave.RingOuter.Transparency = 0.15 + progress * 0.85
                    end
                    if wave.RingInner.Parent then
                        local rIn = 1.0 + pulse * 6.5
                        wave.RingInner.Size = Vector3.new(0.16, rIn, rIn)
                        wave.RingInner.CFrame = CFrame.new(wave.Position) * CFrame.Angles(math.rad(65), -spin * 1.4, math.rad(45))
                        wave.RingInner.Transparency = 0.1 + progress * 0.9
                    end
                else
                    local isBlast = wave.Mode == "Explosion"
                    local isAscend = wave.Mode == "Ascension"
                    if wave.RingOuter.Parent then
                        local rOut = 1.5 + eased * (isBlast and 23 or (isAscend and 13 or 15))
                        wave.RingOuter.Size = Vector3.new(0.22, rOut, rOut)
                        if isAscend then
                            wave.RingOuter.CFrame = CFrame.new(wave.Position + Vector3.new(0, eased * 18, 0)) * CFrame.Angles(0, 0, math.rad(90))
                        end
                        wave.RingOuter.Transparency = 0.12 + eased * 0.88
                    end
                    if wave.RingInner.Parent then
                        local rIn = 1.2 + eased * (isBlast and 15 or 9.5)
                        wave.RingInner.Size = Vector3.new(0.16, rIn, rIn)
                        wave.RingInner.Transparency = 0.08 + eased * 0.92
                    end
                    if wave.Orb.Parent then
                        local orbSize = 2.0 + eased * (isBlast and 6.2 or 4.2)
                        wave.Orb.Size = Vector3.new(orbSize, orbSize, orbSize)
                        wave.Orb.CFrame = CFrame.new(wave.Position + Vector3.new(0, eased * (isAscend and 12 or 4.0), 0))
                        wave.Orb.Transparency = 0.08 + eased * 0.92
                    end
                    if wave.Pillar and wave.Pillar.Parent then
                        local h = 2 + eased * (isAscend and 38 or (isBlast and 30 or 26))
                        local w = math.max(0.15, (isAscend and 6.5 or 3.2) * (1 - eased * 0.85))
                        wave.Pillar.Size = Vector3.new(h, w, w)
                        wave.Pillar.CFrame = CFrame.new(wave.Position + Vector3.new(0, h * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
                        wave.Pillar.Transparency = 0.25 + eased * 0.75
                    end
                end
                if wave.Light and wave.Light.Parent then wave.Light.Brightness = math.max(0, 3.5 * (1 - eased)) end
            end
        end
        for index = #killSparks, 1, -1 do
            local sp = killSparks[index]
            local progress = (now - sp.Born) / sp.Lifetime
            if progress >= 1 or not sp.Root or not sp.Root.Parent then
                destroyEntryModel(killSparks, index)
            elseif progress > 0.5 then
                sp.Root.Transparency = 0.05 + ((progress - 0.5) / 0.5) * 0.95
            end
        end
        for index = #killRigs, 1, -1 do
            local entry = killRigs[index]
            local elapsed = now - entry.Born
            local progress = elapsed / entry.Lifetime
            if progress >= 1 or not entry.Root or not entry.Root.Parent then
                destroyEntryModel(killRigs, index)
            else
                local isVortex = entry.Mode == "Vortex"
                local isAscend = entry.Mode == "Ascension"
                local fadeAt = isVortex and 0.65 or (isAscend and 0.6 or 0.72)
                local fading = progress > fadeAt
                local fade = fading and ((progress - fadeAt) / (1 - fadeAt)) or 0
                for _, item in ipairs(entry.Parts) do
                    local pt = item.Part
                    if pt and pt.Parent then
                        if isVortex then
                            local pull = 1 - progress * progress
                            local ang = item.Angle + elapsed * (3.5 + progress * 9)
                            local r = item.Radius * pull
                            local yOff = item.Rel.Y * pull + math.sin(elapsed * 4 + item.Angle) * 0.35 * pull
                            local targetPos = entry.Center + Vector3.new(math.cos(ang) * r, yOff, math.sin(ang) * r)
                            pt.CFrame = CFrame.new(targetPos) * CFrame.fromAxisAngle(item.SpinAxis, elapsed * item.SpinSpeed)
                        elseif isAscend then
                            local lift = elapsed * item.Drift.Y
                            local sway = Vector3.new(math.sin(elapsed * 2 + item.Angle) * 0.8, 0, math.cos(elapsed * 2 + item.Angle) * 0.8)
                            local targetPos = item.StartPos + Vector3.new(item.Drift.X * progress, lift, item.Drift.Z * progress) + sway
                            pt.CFrame = CFrame.new(targetPos) * (item.StartCF - item.StartCF.Position) * CFrame.fromAxisAngle(item.SpinAxis, elapsed * 1.4)
                        elseif not pt.CanCollide then
                            pt.CanCollide = true
                        end
                        if fading then pt.Transparency = item.BaseTransp + (1 - item.BaseTransp) * fade end
                    end
                end
                if fading then
                    for _, dec in ipairs(entry.Decals) do
                        if dec.Obj and dec.Obj.Parent then dec.Obj.Transparency = dec.BaseTransp + (1 - dec.BaseTransp) * fade end
                    end
                    if entry.Highlight and entry.Highlight.Parent then
                        entry.Highlight.OutlineTransparency = 0.15 + 0.85 * fade
                        entry.Highlight.FillTransparency = 0.9 + 0.1 * fade
                    end
                end
            end
        end
        for index = #activeRespawns, 1, -1 do
            local rsp = activeRespawns[index]
            local elapsed = now - rsp.Born
            local char = rsp.Char
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if elapsed >= rsp.TotalDur or not Settings.RespawnEffect or not char or not char.Parent or not hum or hum.Health <= 0 or not hrp then
                if hrp and burstPart and burstPart.Parent and elapsed >= rsp.TotalDur then
                    burstPart.CFrame = CFrame.new(hrp.Position)
                    burstStar:Emit(20)
                end
                restoreRespawnEntry(table.remove(activeRespawns, index))
            else
                if rsp.Ring and rsp.Ring.Parent then
                    local rp = math.clamp(elapsed / rsp.TotalDur, 0, 1)
                    local rs = 10 * (1 - rp * 0.85)
                    rsp.Ring.Size = Vector3.new(0.16, rs, rs)
                    rsp.Ring.CFrame = CFrame.new(hrp.Position - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, rp * 8, math.rad(90))
                    rsp.Ring.Transparency = 0.2 + rp * 0.8
                end
                for _, item in ipairs(rsp.Items) do
                    if not item.Snapped then
                        local lp = math.clamp((elapsed - item.Delay) / item.Dur, 0, 1)
                        local live = item.LivePart
                        if live and live.Parent then
                            if lp >= 1 then
                                item.Snapped = true
                                pcall(function()
                                    live.Transparency = item.OrigTransp or 0
                                    live.CanCollide = item.OrigCollide ~= false
                                    for _, sub in ipairs(live:GetDescendants()) do
                                        if sub:IsA("Decal") or sub:IsA("Texture") then sub.Transparency = 0 end
                                    end
                                end)
                                if item.Chunk and item.Chunk.Parent then
                                    item.Chunk.Transparency = 1
                                    for _, sub in ipairs(item.Chunk:GetDescendants()) do
                                        if sub:IsA("Decal") or sub:IsA("Texture") then sub.Transparency = 1 end
                                    end
                                end
                                if item.Trail then item.Trail.Enabled = false end
                                if burstPart and burstPart.Parent then
                                    burstPart.CFrame = CFrame.new(live.Position)
                                    burstStar:Emit(4)
                                end
                            elseif item.Chunk and item.Chunk.Parent then
                                live.Transparency = 1
                                local eased = 1 - math.pow(1 - lp, 3)
                                local cf = item.StartCF:Lerp(live.CFrame, eased)
                                local arc = math.sin(lp * math.pi)
                                item.Chunk.CFrame = cf + item.Swirl * arc
                            end
                        end
                    end
                end
            end
        end
        for index = #activeDeaths, 1, -1 do
            local d = activeDeaths[index]
            local elapsed = now - d.Born
            local progress = elapsed / d.Lifetime
            if progress >= 1 or not d.Root or not d.Root.Parent then
                destroyEntryModel(activeDeaths, index)
            else
                for _, r in ipairs(d.Rings) do
                    if r.Part and r.Part.Parent then
                        local rp = math.clamp((elapsed - r.Delay) / 0.75, 0, 1)
                        local sz = 2 + (1 - (1 - rp) * (1 - rp)) * r.MaxSize
                        r.Part.Size = Vector3.new(0.18, sz, sz)
                        r.Part.Transparency = 0.12 + rp * 0.88
                    end
                end
                if d.Light and d.Light.Parent then
                    d.Light.Brightness = math.max(0, 5 * (1 - progress))
                end
                if d.Style == "Shadow Dissolve" then
                    for _, item in ipairs(d.Parts) do
                        local pt = item.Part
                        if pt and pt.Parent then
                            local lp = math.clamp((elapsed - item.Delay) / (d.Lifetime - 0.6), 0, 1)
                            pt.CFrame = item.StartCF + Vector3.new(0, lp * item.DriftY, 0)
                            pt.Transparency = item.BaseTransp + (1 - item.BaseTransp) * lp
                        end
                    end
                    for _, dec in ipairs(d.Decals) do
                        if dec.Obj and dec.Obj.Parent then dec.Obj.Transparency = dec.BaseTransp + (1 - dec.BaseTransp) * progress end
                    end
                    if d.Highlight and d.Highlight.Parent then
                        d.Highlight.OutlineTransparency = 0.1 + 0.9 * progress
                        d.Highlight.FillTransparency = 0.35 + 0.65 * progress
                    end
                elseif d.Style == "Crystal Freeze" then
                    if not d.Shattered and elapsed >= 0.62 then
                        d.Shattered = true
                        for _, c in ipairs(d.Crystals) do
                            if c.Part and c.Part.Parent then
                                c.Part.Anchored = false
                                c.Part.CanCollide = true
                                c.Part.AssemblyLinearVelocity = c.Dir * math.random(35, 68) + Vector3.new(0, 22, 0)
                                c.Part.AssemblyAngularVelocity = Vector3.new(math.random(-26, 26), math.random(-26, 26), math.random(-26, 26))
                            end
                        end
                        for _, item in ipairs(d.Parts) do
                            if item.Part and item.Part.Parent then
                                item.Part.Anchored = false
                                item.Part.CanCollide = true
                                if item.Trail then item.Trail.Enabled = true end
                                local out = (item.StartCF.Position - d.Position)
                                local dir = out.Magnitude > 0.1 and out.Unit or Vector3.new(math.random() - 0.5, 0.5, math.random() - 0.5).Unit
                                item.Part.AssemblyLinearVelocity = dir * math.random(28, 56) + Vector3.new(0, 26, 0)
                                item.Part.AssemblyAngularVelocity = Vector3.new(math.random(-20, 20), math.random(-20, 20), math.random(-20, 20))
                            end
                        end
                        if burstPart and burstPart.Parent then
                            burstPart.CFrame = CFrame.new(d.Position)
                            burstStar:Emit(32)
                        end
                    elseif d.Shattered and progress > 0.65 then
                        local fade = (progress - 0.65) / 0.35
                        for _, c in ipairs(d.Crystals) do
                            if c.Part and c.Part.Parent then c.Part.Transparency = 0.18 + 0.82 * fade end
                        end
                        for _, item in ipairs(d.Parts) do
                            if item.Part and item.Part.Parent then item.Part.Transparency = item.BaseTransp + (1 - item.BaseTransp) * fade end
                        end
                        for _, dec in ipairs(d.Decals) do
                            if dec.Obj and dec.Obj.Parent then dec.Obj.Transparency = dec.BaseTransp + (1 - dec.BaseTransp) * fade end
                        end
                        if d.Highlight and d.Highlight.Parent then
                            d.Highlight.OutlineTransparency = 0.1 + 0.9 * fade
                            d.Highlight.FillTransparency = 0.7 + 0.3 * fade
                        end
                    end
                elseif d.Style == "Orbital Strike" then
                    if d.Beam and d.Beam.Parent then
                        local bp = math.clamp(elapsed / 0.9, 0, 1)
                        local w = math.max(0.2, 6.2 * (1 - bp * 0.92))
                        d.Beam.Size = Vector3.new(100, w, w)
                        d.Beam.Transparency = 0.05 + bp * 0.95
                    end
                    if progress > 0.55 then
                        local fade = (progress - 0.55) / 0.45
                        for _, item in ipairs(d.Parts) do
                            if item.Part and item.Part.Parent then item.Part.Transparency = item.BaseTransp + (1 - item.BaseTransp) * fade end
                        end
                        for _, dec in ipairs(d.Decals) do
                            if dec.Obj and dec.Obj.Parent then dec.Obj.Transparency = dec.BaseTransp + (1 - dec.BaseTransp) * fade end
                        end
                        if d.Highlight and d.Highlight.Parent then
                            d.Highlight.OutlineTransparency = 0.1 + 0.9 * fade
                            d.Highlight.FillTransparency = 0.7 + 0.3 * fade
                        end
                    end
                end
            end
        end
    end
    local lastHitAt, lastFireAt = 0, 0
    local prevHP = setmetatable({}, { __mode = "k" })
    trackConn(UserInputService.InputBegan:Connect(function(input, gpe)
        if not gpe and input.UserInputType == Enum.UserInputType.MouseButton1 then lastFireAt = os.clock() end
    end))
    local colorFx, savedAtm, savedAtmOrig, createdAtm, savedSkies, customSkyObj, appliedSkyPreset, savedClouds, savedFOV
    local trailRoot, activeTrailParts = nil, {}
    local skyClockConn, skyChildConn, skyAddedConn, isSkyModifying, lastSkyGuard = nil, nil, nil, false, 0
    local function hideForeignSkies()
        savedSkies = savedSkies or {}
        for _, ch in ipairs(Lighting:GetChildren()) do
            if ch:IsA("Sky") and ch ~= customSkyObj and ch.Name ~= "NightFall_CustomSky" then
                if not table.find(savedSkies, ch) then table.insert(savedSkies, ch) end
                pcall(function() ch.Parent = nil end)
            end
        end
    end
    local function applySkySpec()
        if not Settings.CustomSky or isSkyModifying then return end
        isSkyModifying = true
        pcall(function()
            local presetName = Settings.SkyPreset or "Purple Galaxy"
            local spec = SKY_PRESETS[presetName] or SKY_PRESETS["Purple Galaxy"]
            hideForeignSkies()
            if not customSkyObj or customSkyObj.Parent ~= Lighting or appliedSkyPreset ~= presetName then
                if customSkyObj then pcall(function() customSkyObj:Destroy() end) end
                local sky = mk("Sky", { Name = "NightFall_CustomSky", StarCount = spec.stars, CelestialBodiesShown = spec.celestial, MoonAngularSize = spec.moon })
                if spec.tex then
                    sky.SkyboxBk = "rbxassetid://" .. spec.tex[1]
                    sky.SkyboxDn = "rbxassetid://" .. spec.tex[2]
                    sky.SkyboxFt = "rbxassetid://" .. spec.tex[3]
                    sky.SkyboxLf = "rbxassetid://" .. spec.tex[4]
                    sky.SkyboxRt = "rbxassetid://" .. spec.tex[5]
                    sky.SkyboxUp = "rbxassetid://" .. spec.tex[6]
                    if spec.tex.moon then sky.MoonTextureId = "rbxassetid://" .. spec.tex.moon end
                    if spec.tex.sun then sky.SunTextureId = "rbxassetid://" .. spec.tex.sun end
                end
                sky.Parent = Lighting
                customSkyObj = sky
                appliedSkyPreset = presetName
            end
            Lighting.ClockTime = spec.clock
            Lighting.ColorShift_Top = spec.shiftTop
            Lighting.ColorShift_Bottom = spec.shiftBot
            if not Settings.NoFog and not Settings.Fullbright then
                Lighting.FogColor = spec.fog
                Lighting.FogEnd, Lighting.FogStart = 100000, 99999
            end
            local atm = Lighting:FindFirstChildOfClass("Atmosphere")
            if not atm then
                createdAtm = mk("Atmosphere", { Name = "NightFall_SkyAtm" }, Lighting)
                atm = createdAtm
            elseif not savedAtm then
                savedAtm = atm
                savedAtmOrig = { Density = atm.Density, Color = atm.Color, Decay = atm.Decay, Glare = atm.Glare, Haze = atm.Haze }
            end
            atm.Color, atm.Decay, atm.Glare, atm.Haze = spec.atmCol, spec.atmDecay, spec.glare, spec.haze
            atm.Density = (Settings.NoFog or Settings.Fullbright) and 0 or spec.atmDens
            local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
            if clouds then
                if not savedClouds then
                    savedClouds = { obj = clouds, orig = { Color = clouds.Color, Cover = clouds.Cover, Enabled = clouds.Enabled } }
                end
                if spec.tex then
                    clouds.Enabled, clouds.Cover = false, 0
                else
                    clouds.Enabled, clouds.Color, clouds.Cover = true, spec.cloudCol, spec.cloudCover
                end
            end
        end)
        isSkyModifying = false
    end
    local function restoreSkyAndAtm()
        if skyClockConn then skyClockConn:Disconnect(); skyClockConn = nil end
        if skyChildConn then skyChildConn:Disconnect(); skyChildConn = nil end
        if skyAddedConn then skyAddedConn:Disconnect(); skyAddedConn = nil end
        isSkyModifying = true
        pcall(function()
            if customSkyObj then pcall(function() customSkyObj:Destroy() end); customSkyObj = nil end
            appliedSkyPreset = nil
            if savedSkies then
                for _, sky in ipairs(savedSkies) do pcall(function() sky.Parent = Lighting end) end
                savedSkies = nil
            end
            if createdAtm then pcall(function() createdAtm:Destroy() end); createdAtm = nil end
            if savedAtm and savedAtm.Parent and savedAtmOrig then
                for k, v in pairs(savedAtmOrig) do pcall(function() savedAtm[k] = v end) end
            end
            savedAtm, savedAtmOrig = nil, nil
            if savedClouds and savedClouds.obj and savedClouds.obj.Parent then
                for k, v in pairs(savedClouds.orig) do pcall(function() savedClouds.obj[k] = v end) end
            end
            savedClouds = nil
            Lighting.ClockTime = OriginalLighting.ClockTime
            Lighting.ColorShift_Top = OriginalLighting.ColorShift_Top
            Lighting.ColorShift_Bottom = OriginalLighting.ColorShift_Bottom
            Lighting.FogColor = OriginalLighting.FogColor
        end)
        isSkyModifying = false
    end
    local function updateWorld()
        if Settings.CustomSky then
            applySkySpec()
            if not skyClockConn then
                skyClockConn = trackConn(Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
                    if Settings.CustomSky and not isSkyModifying then applySkySpec() end
                end))
            end
            if not skyChildConn then
                skyChildConn = trackConn(Lighting.ChildRemoved:Connect(function(ch)
                    if Settings.CustomSky and not isSkyModifying and ch == customSkyObj then task.defer(applySkySpec) end
                end))
            end
            if not skyAddedConn then
                skyAddedConn = trackConn(Lighting.ChildAdded:Connect(function(ch)
                    if Settings.CustomSky and not isSkyModifying and ch:IsA("Sky") and ch ~= customSkyObj and ch.Name ~= "NightFall_CustomSky" then
                        task.defer(function()
                            if Settings.CustomSky and ch ~= customSkyObj then applySkySpec() end
                        end)
                    end
                end))
            end
        else
            restoreSkyAndAtm()
        end
        if Settings.WorldTint then
            local colSpec = WORLD_TINTS[Settings.WorldTintColor or "Purple"] or WORLD_TINTS.Purple
            if not colorFx or not colorFx.Parent then
                colorFx = Lighting:FindFirstChild("NightFall_ColorFX") or mk("ColorCorrectionEffect", { Name = "NightFall_ColorFX" }, Lighting)
            end
            colorFx.TintColor, colorFx.Saturation, colorFx.Contrast, colorFx.Enabled = colSpec.tint, 0.2, 0.08, true
            if not Settings.Fullbright then Lighting.Ambient, Lighting.OutdoorAmbient = colSpec.amb, colSpec.out end
        else
            if colorFx then pcall(function() colorFx:Destroy() end); colorFx = nil end
            if not Settings.Fullbright then
                Lighting.Ambient, Lighting.OutdoorAmbient = OriginalLighting.Ambient, OriginalLighting.OutdoorAmbient
            end
        end
        if Settings.NoFog or Settings.Fullbright then
            Lighting.FogEnd, Lighting.FogStart = 100000, 99999
            local atm = Lighting:FindFirstChildOfClass("Atmosphere")
            if atm then
                if not Settings.CustomSky and savedAtm ~= atm then
                    savedAtm = atm
                    savedAtmOrig = { Density = atm.Density, Color = atm.Color, Decay = atm.Decay }
                end
                atm.Density = 0
            end
        elseif not Settings.CustomSky then
            Lighting.FogEnd, Lighting.FogStart = OriginalLighting.FogEnd, OriginalLighting.FogStart
            if savedAtm and savedAtm.Parent and savedAtmOrig then savedAtm.Density = savedAtmOrig.Density end
            savedAtm, savedAtmOrig = nil, nil
        end
    end
    local function cleanupTrail()
        for _, instance in ipairs(activeTrailParts) do
            if instance then
                pcall(function() instance:Destroy() end)
            end
        end
        activeTrailParts = {}
        trailRoot = nil
    end
    local function attachTrailRibbon(root, ribbonName, halfHeight, config)
        local topAttachment = mk("Attachment", { Name = ribbonName .. "_Top", Position = Vector3.new(0, halfHeight, 0) }, root)
        local bottomAttachment = mk("Attachment", { Name = ribbonName .. "_Bottom", Position = Vector3.new(0, -halfHeight, 0) }, root)
        local trail = mk("Trail", {
            Name = ribbonName,
            Attachment0 = topAttachment,
            Attachment1 = bottomAttachment,
            Lifetime = config.Lifetime,
            MinLength = 0.04,
            MaxLength = 0,
            FaceCamera = true,
            LightEmission = 1,
            TextureMode = Enum.TextureMode.Stretch,
            Color = config.Color,
            Transparency = config.Transparency,
            WidthScale = config.WidthScale,
        }, root)
        table.insert(activeTrailParts, topAttachment)
        table.insert(activeTrailParts, bottomAttachment)
        table.insert(activeTrailParts, trail)
    end
    local function isTrailValid(root)
        if trailRoot ~= root or #activeTrailParts == 0 then return false end
        for _, instance in ipairs(activeTrailParts) do
            if not instance or instance.Parent ~= root then return false end
        end
        return true
    end
    local function updateTrail()
        if not Settings.PlayerTrail then
            cleanupTrail()
            return
        end
        local _, _, root = getCharacter()
        if not root then
            cleanupTrail()
            return
        end
        if isTrailValid(root) then return end
        cleanupTrail()
        trailRoot = root
        attachTrailRibbon(root, "NF_PlayerTrail", 1.55, {
            Lifetime = 0.95,
            Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(235, 185, 255)), ColorSequenceKeypoint.new(0.45, PURPLE), ColorSequenceKeypoint.new(1, Color3.fromRGB(105, 40, 215)) }),
            Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.15, 0.16), NumberSequenceKeypoint.new(0.65, 0.45), NumberSequenceKeypoint.new(1, 1) }),
            WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.95), NumberSequenceKeypoint.new(0.2, 1), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 0.05) }),
        })
        attachTrailRibbon(root, "NF_PlayerTrailCore", 0.52, {
            Lifetime = 0.7,
            Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 245, 255)), ColorSequenceKeypoint.new(0.5, PURPLE_BRIGHT), ColorSequenceKeypoint.new(1, PURPLE) }),
            Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.45, 0.25), NumberSequenceKeypoint.new(1, 1) }),
            WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.35, 0.68), NumberSequenceKeypoint.new(1, 0.05) }),
        })
    end
    local function placeLine(frame, p1, p2, thick)
        local d = p2 - p1
        local len = d.Magnitude
        if len < 1 then frame.Visible = false; return end
        local mid = (p1 + p2) * 0.5
        frame.Position = UDim2.fromOffset(mid.X, mid.Y)
        frame.Size = UDim2.fromOffset(len, thick or 1.5)
        frame.Rotation = math.deg(math.atan2(d.Y, d.X))
        frame.Visible = true
    end
    local lastDamagedAt = setmetatable({}, { __mode = "k" })
    local lastOverlay, lastCross, cursorHiddenByUs = false, false, false
    local function updateMouseCursor()
        local nf = getgenv and getgenv().NightFallGUI
        local mf = nf and nf:FindFirstChild("MainFrame")
        local menuOpen = nf and nf.Enabled ~= false and mf and mf.Visible == true
        local hide = Settings.CustomCrosshair == true and not menuOpen and UserInputService:GetFocusedTextBox() == nil
        if hide then
            if UserInputService.MouseIconEnabled then UserInputService.MouseIconEnabled = false end
            cursorHiddenByUs = true
        elseif cursorHiddenByUs then
            UserInputService.MouseIconEnabled = true
            cursorHiddenByUs = false
        end
    end
    local function updateCrosshairAndHitEffects(now)
        updateMouseCursor()
        local mousePos = getCrosshairPos()
        crosshairRoot.Visible = Settings.CustomCrosshair == true
        if crosshairRoot.Visible then
            local style = Settings.CrosshairStyle or "Cross"
            local gap = (tonumber(Settings.CrosshairGap) or 5) + ((UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or (now - lastFireAt) < 0.12) and 3 or 0)
            local off = gap + 3.5
            crosshairRoot.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
            chDot.Visible = (style ~= "T-Cross")
            local showArms = (style ~= "Dot")
            chTop.Visible = (style == "Cross")
            chBottom.Visible, chLeft.Visible, chRight.Visible = showArms, showArms, showArms
            if showArms then
                chTop.Size, chTop.Position = UDim2.fromOffset(2, 7), UDim2.new(0.5, 0, 0.5, -off)
                chBottom.Size, chBottom.Position = UDim2.fromOffset(2, 7), UDim2.new(0.5, 0, 0.5, off)
                chLeft.Size, chLeft.Position = UDim2.fromOffset(7, 2), UDim2.new(0.5, -off, 0.5, 0)
                chRight.Size, chRight.Position = UDim2.fromOffset(7, 2), UDim2.new(0.5, off, 0.5, 0)
            end
        end
        local trackHits = Settings.Hitmarker or Settings.KillEffect
        if trackHits then
            local tkActive = TargetKiller and TargetKiller.Get and TargetKiller.Get()
            local tkTarget = tkActive and TargetKiller.GetTarget and TargetKiller.GetTarget() or nil
            local firing = (now - lastFireAt) < 0.8 or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or tkActive
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character then
                    local hum = p.Character:FindFirstChildOfClass("Humanoid")
                    if hum then
                        local old = prevHP[hum]
                        if old and hum.Health < old then
                            if firing and hum.Health >= 0 then
                                lastHitAt = now
                                lastDamagedAt[hum] = now
                            end
                            if Settings.KillEffect and old > 0 and hum.Health <= 0 then
                                local damagedByUs = (lastDamagedAt[hum] and (now - lastDamagedAt[hum]) < 3.0) or p == tkTarget or firing
                                if damagedByUs then
                                    local ref = p.Character:FindFirstChild("HumanoidRootPart") or p.Character:FindFirstChild("Head")
                                    if ref then spawnKillEffect(ref.Position, p.Character) end
                                end
                            end
                        end
                        prevHP[hum] = hum.Health
                    end
                end
            end
        end
        if Settings.Hitmarker then
            local elapsed = now - lastHitAt
            hitmarkerRoot.Visible = elapsed < 0.18
            if hitmarkerRoot.Visible then
                hitmarkerRoot.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
                for _, t in ipairs(hitTicks) do t.BackgroundTransparency = elapsed / 0.18 end
            end
        else
            hitmarkerRoot.Visible = false
        end
    end
    local function updateOverlays(cam)
        local vp = cam.ViewportSize
        local mousePos = getCrosshairPos()
        local mode = Settings.TracerOrigin or "Bottom"
        local tracerStart = mode == "Center" and (vp * 0.5) or mode == "Cursor" and mousePos or Vector2.new(vp.X * 0.5, vp.Y)
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                local char = p.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and char:FindFirstChild("HumanoidRootPart")
                local head = char and char:FindFirstChild("Head")
                local alive = char and hum and root and hum.Health > 0
                local col = getPlayerColor(p)
                local boxE = boxPool[p]
                if Settings.ESPBoxes and alive then
                    boxE = ensureBox(p)
                    local top2D, tv = cam:WorldToViewportPoint((head and head.Position or root.Position) + Vector3.new(0, 1, 0))
                    local bot2D, bv = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
                    if (tv or bv) and top2D.Z > 0 and bot2D.Z > 0 then
                        local h = math.max(18, math.abs(bot2D.Y - top2D.Y))
                        local w = h * 0.58
                        boxE.Box.Position = UDim2.fromOffset((top2D.X + bot2D.X) * 0.5 - w * 0.5, math.min(top2D.Y, bot2D.Y))
                        boxE.Box.Size = UDim2.fromOffset(w, h)
                        boxE.Stroke.Color = col
                        boxE.Box.Visible = true
                        boxE.HPBg.Visible = Settings.ESPHealthBars == true
                        if boxE.HPBg.Visible then
                            local r = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
                            boxE.HPFill.Size = UDim2.fromScale(1, r)
                            boxE.HPFill.BackgroundColor3 = Color3.fromRGB(math.floor(255 * (1 - r)), math.floor(255 * r), 70)
                        end
                        local eq = Settings.ESPWeapon and char:FindFirstChildOfClass("Tool") or nil
                        boxE.Weapon.Visible = eq ~= nil
                        if eq then boxE.Weapon.Text = eq.Name:upper() end
                    else
                        boxE.Box.Visible = false
                    end
                elseif boxE then
                    boxE.Box.Visible = false
                end
                local tr = tracerPool[p]
                if Settings.Tracers and alive then
                    tr = ensureTracer(p)
                    local r2D = cam:WorldToViewportPoint(root.Position)
                    if r2D.Z > 0 then
                        tr.BackgroundColor3 = col
                        placeLine(tr, tracerStart, Vector2.new(r2D.X, r2D.Y), 1.4)
                    else
                        tr.Visible = false
                    end
                elseif tr then
                    tr.Visible = false
                end
            end
        end
        local tPart = (Settings.SilentTargetSnap and Settings.SilentAim and SilentAim) and select(2, SilentAim.GetTarget()) or nil
        local p2D = tPart and cam:WorldToViewportPoint(tPart.Position)
        if p2D and p2D.Z > 0 then
            local tp = Vector2.new(p2D.X, p2D.Y)
            snapRing.Position, snapRing.Visible = UDim2.fromOffset(tp.X, tp.Y), true
            placeLine(snapLine, mousePos, tp, 1.5)
        else
            snapLine.Visible, snapRing.Visible = false, false
        end
    end
    trackConn(RunService.RenderStepped:Connect(function(dt)
        local now, cam = os.clock(), workspace.CurrentCamera
        if cam then
            if Settings.CustomFOV then
                savedFOV = savedFOV or cam.FieldOfView
                local tgt = tonumber(Settings.CameraFOV) or 90
                if math.abs(cam.FieldOfView - tgt) > 0.1 then cam.FieldOfView = tgt end
            elseif savedFOV then
                cam.FieldOfView, savedFOV = savedFOV, nil
            end
            local ov = Settings.ESPBoxes or Settings.Tracers or (Settings.SilentTargetSnap and Settings.SilentAim)
            if ov or lastOverlay then lastOverlay = ov; pcall(updateOverlays, cam) end
            local ch = Settings.CustomCrosshair or Settings.Hitmarker or Settings.KillEffect
            if ch or lastCross then lastCross = ch; pcall(updateCrosshairAndHitEffects, now) end
        end
        if Settings.PlayerTrail then pcall(updateTrail) end
        pcall(stepKillEffects, now)
        if Settings.CustomSky and (now - lastSkyGuard) >= 0.25 then
            lastSkyGuard = now
            local spec = SKY_PRESETS[Settings.SkyPreset or "Purple Galaxy"] or SKY_PRESETS["Purple Galaxy"]
            local needSync = (not customSkyObj or customSkyObj.Parent ~= Lighting or math.abs(Lighting.ClockTime - spec.clock) > 0.05 or Lighting.FogEnd < 50000)
            if not needSync then
                local atm = Lighting:FindFirstChildOfClass("Atmosphere")
                local wantDens = (Settings.NoFog or Settings.Fullbright) and 0 or spec.atmDens
                if atm and math.abs(atm.Density - wantDens) > 0.02 then needSync = true end
            end
            if not needSync then
                for _, ch in ipairs(Lighting:GetChildren()) do
                    if ch:IsA("Sky") and ch ~= customSkyObj then needSync = true; break end
                end
            end
            if needSync then pcall(applySkySpec) end
        end
    end))
    return {
        UpdateWorld = updateWorld,
        UpdateTrail = updateTrail,
        Unload = function()
            for _, k in ipairs({ "ESPBoxes", "Tracers", "SilentTargetSnap", "CustomCrosshair", "Hitmarker", "KillEffect", "DeathEffect", "RespawnEffect", "PlayerTrail", "WorldTint", "CustomSky", "CustomFOV", "NoFog" }) do
                Settings[k] = false
            end
            UserInputService.MouseIconEnabled = true
            updateWorld(); cleanupTrail(); clearKillEffects()
            if killFolder then pcall(function() killFolder:Destroy() end) end
            local cam = workspace.CurrentCamera
            if cam and savedFOV then cam.FieldOfView, savedFOV = savedFOV, nil end
            if visualsGui then pcall(function() visualsGui:Destroy() end) end
        end,
    }
end)()
Settings.DefaultSpeed = 16
Settings.SprintSpeed = 24
Settings.JumpPower = 50
Settings.Gravity = 196.2

local applyingMovement = false
local function getDesiredWalkSpeed()
    local baseSpeed = tonumber(Settings.DefaultSpeed) or 16
    if Settings.Underground then
        return tonumber(Settings.UndergroundSpeed) or 20
    elseif Settings.AutoSprint or (SprintState and SprintState.ShiftHeld) then
        return baseSpeed + 8
    end
    return baseSpeed
end

local function applyMovementPhysics()
    if applyingMovement then return end
    applyingMovement = true
    local targetGrav = tonumber(Settings.Gravity) or 196.2
    if math.abs(workspace.Gravity - targetGrav) > 0.05 then workspace.Gravity = targetGrav end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 then
        local jp = tonumber(Settings.JumpPower) or 50
        local targetJH = ((jp / 50) ^ 2) * 7.2
        if jp ~= 50 or math.abs(targetGrav - 196.2) > 0.5 then
            pcall(function() hum.UseJumpPower = true end)
            if math.abs(hum.JumpPower - jp) > 0.05 then hum.JumpPower = jp end
            if math.abs(hum.JumpHeight - targetJH) > 0.05 then hum.JumpHeight = targetJH end
        else
            if hum.UseJumpPower then
                if math.abs(hum.JumpPower - 50) > 0.05 then hum.JumpPower = 50 end
            else
                if math.abs(hum.JumpHeight - 7.2) > 0.05 then hum.JumpHeight = 7.2 end
            end
        end
        local currentSpeed = getDesiredWalkSpeed()
        if math.abs(hum.WalkSpeed - currentSpeed) > 0.05 then hum.WalkSpeed = currentSpeed end
    end
    applyingMovement = false
end

local function bindMovementCharacter(char)
    if not char then return end
    task.spawn(function()
        local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
        if not hum or not char.Parent then return end
        applyMovementPhysics()
        trackConn(hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
            if not applyingMovement and hum.Health > 0
                and (Settings.AutoSprint or Settings.Underground or math.abs((tonumber(Settings.DefaultSpeed) or 16) - 16) > 0.1 or (SprintState and SprintState.ShiftHeld)) then
                local want = getDesiredWalkSpeed()
                if math.abs(hum.WalkSpeed - want) > 0.05 then
                    applyingMovement = true
                    hum.WalkSpeed = want
                    applyingMovement = false
                end
            end
        end))
        task.delay(0.15, applyMovementPhysics)
    end)
end

local function setWalkSpeed(speed)
    Settings.DefaultSpeed = tonumber(speed) or 16
    Settings.SprintSpeed = Settings.DefaultSpeed + 8
    applyMovementPhysics()
end

local function setJumpPower(power)
    Settings.JumpPower = tonumber(power) or 50
    applyMovementPhysics()
end

local function setGravity(gravity)
    Settings.Gravity = tonumber(gravity) or 196.2
    workspace.Gravity = Settings.Gravity
    applyMovementPhysics()
end

if LocalPlayer.Character then bindMovementCharacter(LocalPlayer.Character) end
trackConn(LocalPlayer.CharacterAdded:Connect(bindMovementCharacter))
trackConn(RunService.Stepped:Connect(applyMovementPhysics))
trackConn(RunService.RenderStepped:Connect(applyMovementPhysics))
trackConn(RunService.Heartbeat:Connect(applyMovementPhysics))

--========================================================--
-- SPINBOT
--========================================================--

local currentSpinAngle = 0
local spinbotLastActive = false
RunService.RenderStepped:Connect(function(dt)
    if not Settings.Spinbot then
        if spinbotLastActive then
            spinbotLastActive = false
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if hum then hum.AutoRotate = true end
            if root then
                root.AssemblyAngularVelocity = Vector3.zero
                local cam = workspace.CurrentCamera
                if cam then
                    local _, camYaw, _ = cam.CFrame:ToEulerAnglesYXZ()
                    root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, camYaw, 0)
                end
            end
        end
        return
    end
    spinbotLastActive = true
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health <= 0 or hum.SeatPart then return end
    hum.AutoRotate = false
    local mode = Settings.SpinMode or "Spin"
    local speed = tonumber(Settings.SpinSpeed) or 30
    if mode == "Jitter" then
        currentSpinAngle = (currentSpinAngle + 180 + math.random(-35, 35)) % 360
    elseif mode == "Random" then
        currentSpinAngle = (currentSpinAngle + math.random(15, 60)) % 360
    elseif mode == "Slow" then
        currentSpinAngle = (currentSpinAngle + (speed * 0.4) * dt * 60) % 360
    else
        currentSpinAngle = (currentSpinAngle + speed * dt * 60) % 360
    end
    root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(currentSpinAngle), 0)
end)

--========================================================--
-- BHOP
--========================================================--

local bhopStreak = 0
local lastHopTime = 0

local function applyBhopMomentum(root, hum, baseBoost, streak)
    if not Settings.BhopPreserveMomentum or hum.MoveDirection.Magnitude <= 0.05 then return end
    local targetSpeed = (Settings.DefaultSpeed or 16) + baseBoost + (Settings.BhopAccelerate and streak * 2 or 0)
    local vel = root.AssemblyLinearVelocity
    if Vector2.new(vel.X, vel.Z).Magnitude < targetSpeed then
        local h = hum.MoveDirection.Unit * targetSpeed
        root.AssemblyLinearVelocity = Vector3.new(h.X, vel.Y, h.Z)
    end
end

local function handleBhop()
    if not Settings.Bhop then bhopStreak = 0; return end
    local _, hum, root = getCharacter()
    if not root or not hum or hum.Health <= 0 then bhopStreak = 0; return end
    local isMoving = hum.MoveDirection.Magnitude > 0.05
    local shouldHop = Settings.BhopAuto and isMoving
    if not Settings.BhopAuto then
        local down = false
        pcall(function() down = UserInputService:IsKeyDown(Enum.KeyCode.Space) end)
        shouldHop = (down or (InfJumpState and InfJumpState.SpaceHeld == true)) and not UserInputService:GetFocusedTextBox()
    end
    local now = os.clock()
    if not shouldHop then
        if now - lastHopTime > 0.8 then bhopStreak = 0 end
        return
    end
    local jumpPow = (hum.UseJumpPower and hum.JumpPower) or Settings.JumpPower or 50
    if jumpPow < 35 then jumpPow = 50 end
    local hopHeight = math.max(tonumber(Settings.BhopHopHeight) or jumpPow, jumpPow)
    local baseBoost = tonumber(Settings.BhopSpeedBoost) or 12
    if now - lastHopTime < 0.15 then
        applyBhopMomentum(root, hum, baseBoost, bhopStreak)
        return
    end
    local st = hum:GetState()
    local grounded = hum.FloorMaterial ~= Enum.Material.Air or st == Enum.HumanoidStateType.Running or st == Enum.HumanoidStateType.Landed
    if grounded then
        bhopStreak = (now - lastHopTime < 0.7) and math.min(bhopStreak + 1, 8) or 1
        lastHopTime = now
        local speed = (Settings.DefaultSpeed or 16) + baseBoost + (Settings.BhopAccelerate and bhopStreak * 2 or 0)
        local dir = isMoving and hum.MoveDirection.Unit or (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
        local h = dir * speed
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
        root.AssemblyLinearVelocity = Vector3.new(h.X, hopHeight, h.Z)
        pcall(function() root.Velocity = Vector3.new(h.X, hopHeight, h.Z) end)
    else
        applyBhopMomentum(root, hum, baseBoost, bhopStreak)
    end
end
RunService.Heartbeat:Connect(handleBhop)

local KillfeedNotify, _lastKillfeedTime = false, 0
local KillfeedFolder = ReplicatedStorage:WaitForChild("Killfeed", 10)
if KillfeedFolder and KillfeedFolder:IsA("Folder") then
    KillfeedFolder.ChildAdded:Connect(function(child)
        if not KillfeedNotify or (os.clock() - _lastKillfeedTime) < 1 then return end
        local text = child.Name
        if not text or #text < 5 or text == "#" then return end
        _lastKillfeedTime = os.clock()
        UI:Notify({ Title = "Killfeed", Content = text, Icon = "skull", Duration = 3 })
    end)
end

local PlayerConnections = {}

local function cleanupPlayer(player)
    if PlayerConnections[player] then
        for _, c in ipairs(PlayerConnections[player]) do pcall(function() c:Disconnect() end) end
        PlayerConnections[player] = nil
    end
    removeESP(player)
    if DamageNumbers and DamageNumbers.CleanupPlayer then pcall(DamageNumbers.CleanupPlayer, player) end
    if AntiInvis and AntiInvis.CleanupPlayer then pcall(AntiInvis.CleanupPlayer, player) end
    if TargetKiller and TargetKiller.GetTarget and TargetKiller.GetTarget() == player then pcall(TargetKiller.SetTarget, nil) end
end

local function setupPlayer(player)
    if player == LocalPlayer then return end
    cleanupPlayer(player)
    local function onChar()
        if Settings.ESP then createESP(player) end
        if DamageNumbers and DamageNumbers.Get() then pcall(DamageNumbers.HookPlayer, player) end
    end
    PlayerConnections[player] = {
        player.CharacterAdded:Connect(function()
            task.wait(0.2)
            if player.Parent then onChar() end
        end),
        player.CharacterRemoving:Connect(function() removeESP(player) end),
    }
    if player.Character then task.spawn(onChar) end
end
for _, p in ipairs(Players:GetPlayers()) do setupPlayer(p) end
Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(cleanupPlayer)
RunService.RenderStepped:Connect(function()
    if Settings.ESP then updateESP() end
    if Settings.Underground then updateSprint() end
end)

--========================================================--
-- NIGHTFALL UI WINDOW
--========================================================--

local Window = UI:CreateWindow({
    Title = "Nightfall",
    Icon = "moon",
    Author = "Entervalov",
    Folder = "Nightfall",
    Scale = 0.90,
    Transparent = true,
    Theme = "Dark",
    SideBarWidth = 170,
    HasOutline = true,
    Changelogs = "Added lots of customization\nAdded Weapon HUD & Color Bullets\nAdded Anti-AFK & Anti-KillTarget\nImproved Kill Target\nMany other fixes func",
})

local function teleportToLocation(targetCF, name)
    local char, hum, root = getCharacter()
    if not char or not root or not hum then
        if UI and UI.Notify then UI:Notify({ Title = "Teleport", Content = "Character not spawned yet!", Duration = 2, Type = "warn" }) end
        return
    end
    if hum.Sit then hum.Sit = false; task.wait(0.05) end
    local dest = targetCF + Vector3.new(0, 3, 0)
    root.CFrame = dest
    pcall(function() char:PivotTo(dest) end)
    resetVel(root)
    pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
    if name and UI and UI.Notify then
        UI:Notify({ Title = "Teleport", Content = "Teleported to " .. tostring(name), Duration = 2, Type = "success" })
    end
end

local function updateSpinbot()
    local _, hum, root = getCharacter()
    if not Settings.Spinbot then
        if hum then hum.AutoRotate = true end
        if root then
            root.AssemblyAngularVelocity = Vector3.zero
            local cam = workspace.CurrentCamera
            if cam then
                local _, yaw = cam.CFrame:ToEulerAnglesYXZ()
                root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
            end
        end
    else
        if hum then hum.AutoRotate = false end
        if root then
            local _, yaw = root.CFrame:ToEulerAnglesYXZ()
            currentSpinAngle = math.deg(yaw)
        end
    end
end

local antiFlingConns = {}
local antiFlingOrigCollide = setmetatable({}, { __mode = "k" })
local function clearAntiFling()
    for _, c in ipairs(antiFlingConns) do
        pcall(function() c:Disconnect() end)
    end
    antiFlingConns = {}
    for part, orig in pairs(antiFlingOrigCollide) do
        if part and part.Parent then
            pcall(function() part.CanCollide = orig end)
        end
    end
    antiFlingOrigCollide = setmetatable({}, { __mode = "k" })
end

local activeTeleCar = nil
local controlledCarModels = setmetatable({}, { __mode = "k" })

local function updateAntiFling()
    clearAntiFling()
    if not Settings.AntiFling then return end
    local trackConnAF = function(c)
        if c then
            trackConn(c)
            table.insert(antiFlingConns, c)
        end
        return c
    end
    local trackedParts = setmetatable({}, { __mode = "k" })
    local lastSafeCF = nil
    local function disablePart(part)
        if not part or not part:IsA("BasePart") then return end
        if antiFlingOrigCollide[part] == nil then antiFlingOrigCollide[part] = part.CanCollide end
        trackedParts[part] = true
        if part.CanCollide then part.CanCollide = false end
    end
    local function registerModelParts(model, isCar)
        if not model then return end
        for _, d in ipairs(model:GetDescendants()) do
            if d:IsA("BasePart") then
                if isCar then
                    trackedParts[d] = model
                else
                    disablePart(d)
                end
            end
        end
    end
    local function watchOtherPlayer(p)
        if p == LocalPlayer then return end
        local function bindChar(char)
            if not char or not Settings.AntiFling then return end
            registerModelParts(char, false)
            trackConnAF(char.DescendantAdded:Connect(function(d)
                if Settings.AntiFling and d:IsA("BasePart") then disablePart(d) end
            end))
        end
        if p.Character then bindChar(p.Character) end
        trackConnAF(p.CharacterAdded:Connect(bindChar))
    end
    for _, p in ipairs(Players:GetPlayers()) do watchOtherPlayer(p) end
    trackConnAF(Players.PlayerAdded:Connect(watchOtherPlayer))
    local function bindCarContainer(container)
        if not container then return end
        for _, child in ipairs(container:GetChildren()) do
            if child:IsA("Model") then registerModelParts(child, true)
            elseif child:IsA("BasePart") then trackedParts[child] = container end
        end
        trackConnAF(container.ChildAdded:Connect(function(child)
            if not Settings.AntiFling then return end
            if child:IsA("Model") then registerModelParts(child, true)
            elseif child:IsA("BasePart") then trackedParts[child] = container end
        end))
        trackConnAF(container.DescendantAdded:Connect(function(d)
            if Settings.AntiFling and d:IsA("BasePart") then
                local m = d:FindFirstAncestorOfClass("Model")
                trackedParts[d] = m or container
            end
        end))
    end
    for _, folderName in ipairs({ "CarContainer", "Cars", "Vehicles" }) do
        bindCarContainer(Workspace:FindFirstChild(folderName))
    end
    trackConnAF(Workspace.ChildAdded:Connect(function(ch)
        if not Settings.AntiFling then return end
        local ln = ch.Name:lower()
        if ln == "carcontainer" or ln == "cars" or ln == "vehicles" then
            bindCarContainer(ch)
        elseif ch:IsA("Model") and ch:FindFirstChildWhichIsA("VehicleSeat", true) then
            registerModelParts(ch, true)
        end
    end))
    for _, ch in ipairs(Workspace:GetChildren()) do
        if ch:IsA("Model") and ch:FindFirstChildWhichIsA("VehicleSeat", true) then registerModelParts(ch, true) end
    end
    trackConnAF(RunService.Stepped:Connect(function()
        if not Settings.AntiFling then return end
        local _, myHum, myRoot = getCharacter()
        local mySeat = myHum and myHum.SeatPart
        if myRoot then myRoot.AssemblyAngularVelocity = Vector3.zero end
        for part, owner in pairs(trackedParts) do
            if not part or not part.Parent then
                trackedParts[part] = nil
            else
                local inOwnCar = mySeat and typeof(owner) == "Instance" and mySeat:IsDescendantOf(owner)
                local inHeldCar = (activeTeleCar and typeof(owner) == "Instance" and (owner == activeTeleCar or owner:IsDescendantOf(activeTeleCar)))
                    or (typeof(owner) == "Instance" and controlledCarModels[owner] == true)
                if inOwnCar or inHeldCar then
                    if inHeldCar and antiFlingOrigCollide[part] ~= nil and part.CanCollide ~= antiFlingOrigCollide[part] then
                        part.CanCollide = antiFlingOrigCollide[part]
                    end
                else
                    if antiFlingOrigCollide[part] == nil then antiFlingOrigCollide[part] = part.CanCollide end
                    if part.CanCollide then part.CanCollide = false end
                end
            end
        end
    end))
    trackConnAF(RunService.Heartbeat:Connect(function()
        if not Settings.AntiFling then return end
        local _, myHum, myRoot = getCharacter()
        if not myHum or not myRoot or myHum.Health <= 0 then
            lastSafeCF = nil
            return
        end
        if myHum.SeatPart or Settings.Underground or Settings.AntiKillTarget then
            lastSafeCF = myRoot.CFrame
            return
        end
        myRoot.AssemblyAngularVelocity = Vector3.zero
        local vel = myRoot.AssemblyLinearVelocity
        local horiz = Vector3.new(vel.X, 0, vel.Z).Magnitude
        local maxHoriz = math.max(100, (tonumber(myHum.WalkSpeed) or 16) * 2.2 + (Settings.Bhop and 70 or 40))
        local flung = horiz > maxHoriz or vel.Y > 180 or vel.Y < -280
        if flung then
            myRoot.AssemblyLinearVelocity = Vector3.zero
            myRoot.AssemblyAngularVelocity = Vector3.zero
            if lastSafeCF and (myRoot.Position - lastSafeCF.Position).Magnitude > 65 then myRoot.CFrame = lastSafeCF end
            local st = myHum:GetState()
            if st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.Ragdoll then
                myHum:ChangeState(Enum.HumanoidStateType.GettingUp)
            end
        else
            local st = myHum:GetState()
            if st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.Ragdoll then
                myHum:ChangeState(Enum.HumanoidStateType.GettingUp)
            end
            lastSafeCF = myRoot.CFrame
        end
    end))
end

local antiKillConn, antiKillPoints = nil, nil
local function buildAntiKillPoints()
    local pts = { Vector3.new(-943.46, 94.13, 2063.63), Vector3.new(-948.20, 99.23, 2094.79), Vector3.new(918.77, 100.0, 2379.07), Vector3.new(821.42, 98.0, 2479.51), Vector3.new(829.26, 99.98, 2242.13) }
    local rp = RaycastParams.new()
    rp.FilterType = (Enum.RaycastFilterType and Enum.RaycastFilterType.Exclude) or Enum.RaycastFilterType.Blacklist
    rp.RespectCanCollide = true
    local ignore = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then table.insert(ignore, p.Character) end
    end
    for _, folderName in ipairs({ "CarContainer", "Cars", "Vehicles" }) do
        local f = Workspace:FindFirstChild(folderName)
        if f then table.insert(ignore, f) end
    end
    rp.FilterDescendantsInstances = ignore
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("SpawnLocation") and d.Position.Y >= 68 and d.Position.Y <= 165 then
            table.insert(pts, d.Position + Vector3.new(0, d.Size.Y * 0.5, 0))
        end
    end
    local zones = { { 750, 960, 2230, 2500 }, { 500, 730, 2230, 2460 }, { -965, -895, 2045, 2120 }, { -720, 440, 2120, 2420 } }
    for _, z in ipairs(zones) do
        for _ = 1, 9 do
            local x = math.random(z[1], z[2])
            local zv = math.random(z[3], z[4])
            local hit = Workspace:Raycast(Vector3.new(x, 260, zv), Vector3.new(0, -200, 0), rp)
            if hit and hit.Instance and hit.Instance.CanCollide and hit.Normal.Y >= 0.78 then
                local pos = hit.Position
                if pos.Y >= 68 and pos.Y <= 165 then
                    local headClear = Workspace:Raycast(pos + Vector3.new(0, 1.5, 0), Vector3.new(0, 7, 0), rp)
                    if not headClear then table.insert(pts, pos) end
                end
            end
        end
    end
    antiKillPoints = pts
end

local freecamConn, freecamPosition, freecamVelocity = nil, nil, Vector3.zero
local freecamYaw, freecamPitch, freecamMouseLocked = 0, 0, false

local function getFlyMoveDirection(referenceCFrame, allowDownAlt)
    if UserInputService:GetFocusedTextBox() then return Vector3.zero end
    local direction = Vector3.zero
    if UserInputService:IsKeyDown(Enum.KeyCode.W) then direction = direction + referenceCFrame.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.S) then direction = direction - referenceCFrame.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.D) then direction = direction + referenceCFrame.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.A) then direction = direction - referenceCFrame.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.E) or UserInputService:IsKeyDown(Enum.KeyCode.Space) then
        direction = direction + Vector3.new(0, 1, 0)
    end
    if UserInputService:IsKeyDown(Enum.KeyCode.Q)
        or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
        or (allowDownAlt and UserInputService:IsKeyDown(Enum.KeyCode.C)) then
        direction = direction - Vector3.new(0, 1, 0)
    end
    return direction
end

local function stopAntiKillFreecam()
    if freecamConn then
        freecamConn:Disconnect()
        freecamConn = nil
    end
    if freecamMouseLocked then
        freecamMouseLocked = false
        pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.Default end)
    end
    freecamPosition = nil
    freecamVelocity = Vector3.zero
    local camera = Workspace.CurrentCamera
    local _, hum = getCharacter()
    if camera then
        pcall(function()
            camera.CameraType = Enum.CameraType.Custom
            if hum then camera.CameraSubject = hum end
        end)
    end
end

local function updateAntiKillFreecam(initialCFrame)
    if not (Settings.AntiKillTarget and Settings.AntiKillFreecam) then
        stopAntiKillFreecam()
        return
    end
    if freecamConn then return end
    local camera = Workspace.CurrentCamera
    local startCFrame = initialCFrame or (camera and camera.CFrame) or CFrame.new(0, 100, 0)
    local pitch, yaw = startCFrame:ToEulerAnglesYXZ()
    freecamPosition = startCFrame.Position
    freecamPitch = math.clamp(pitch, -math.rad(85), math.rad(85))
    freecamYaw = yaw
    freecamVelocity = Vector3.zero
    freecamConn = trackConn(RunService.RenderStepped:Connect(function(deltaTime)
        if not (Settings.AntiKillTarget and Settings.AntiKillFreecam) then
            stopAntiKillFreecam()
            return
        end
        local activeCamera = Workspace.CurrentCamera
        if not activeCamera then return end
        local rightMouseDown = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        if rightMouseDown then
            if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCurrentPosition
                and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
                freecamMouseLocked = true
                pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition end)
            end
            local mouseDelta = UserInputService:GetMouseDelta()
            freecamYaw = freecamYaw - mouseDelta.X * 0.0035
            freecamPitch = math.clamp(freecamPitch - mouseDelta.Y * 0.0035, -math.rad(85), math.rad(85))
        elseif freecamMouseLocked then
            freecamMouseLocked = false
            pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.Default end)
        end
        local cameraRotation = CFrame.Angles(0, freecamYaw, 0) * CFrame.Angles(freecamPitch, 0, 0)
        local moveDir = getFlyMoveDirection(cameraRotation, true)
        local flySpeed = tonumber(Settings.AntiKillFreecamSpeed) or 60
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then flySpeed = flySpeed * 2.4 end
        local targetVelocity = (moveDir.Magnitude > 0) and (moveDir.Unit * flySpeed) or Vector3.zero
        freecamVelocity = freecamVelocity:Lerp(targetVelocity, math.clamp(deltaTime * 12, 0, 1))
        freecamPosition = (freecamPosition or activeCamera.CFrame.Position) + freecamVelocity * deltaTime
        if activeCamera.CameraType ~= Enum.CameraType.Scriptable then activeCamera.CameraType = Enum.CameraType.Scriptable end
        activeCamera.CFrame = CFrame.new(freecamPosition) * cameraRotation
    end))
end

local function updateAntiKillTarget()
    if antiKillConn then
        antiKillConn:Disconnect()
        antiKillConn = nil
    end
    if not Settings.AntiKillTarget then
        stopAntiKillFreecam()
        local _, hum, root = getCharacter()
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
        if hum then
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
        end
        return
    end
    local preTeleportCamera = Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame or nil
    updateAntiKillFreecam(preTeleportCamera)
    buildAntiKillPoints()
    local lastPointIndex = 0
    antiKillConn = trackConn(RunService.Heartbeat:Connect(function()
        if not Settings.AntiKillTarget then return end
        if IsGrabbingWeapon or IsRespawning or IsTeleportingToDeath then return end
        if TargetKiller and TargetKiller.ShouldHoldAntiKill and TargetKiller.ShouldHoldAntiKill() then return end
        local _, hum, root = getCharacter()
        if not hum or not root or hum.Health <= 0 or root.Anchored then return end
        local safePoints = antiKillPoints
        if not safePoints or #safePoints == 0 then return end
        local selectedIndex = math.random(1, #safePoints)
        if #safePoints > 1 then
            local previousPos = safePoints[lastPointIndex]
            for _ = 1, 5 do
                local candidateIndex = math.random(1, #safePoints)
                if candidateIndex ~= lastPointIndex and (not previousPos or (safePoints[candidateIndex] - previousPos).Magnitude >= 120) then
                    selectedIndex = candidateIndex
                    break
                end
            end
        end
        lastPointIndex = selectedIndex
        local nextPosition = safePoints[selectedIndex]
        if hum.Sit then hum.Sit = false end
        root.CFrame = CFrame.new(nextPosition + Vector3.new(0, 3.2, 0))
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end))
end

local carFlyConn, carFlyVelocity, carFlyGyro, carFlySeat, savedSeatTorque = nil, nil, nil, nil, nil
local function cleanupCarFly()
    if carFlyVelocity then
        pcall(function() carFlyVelocity:Destroy() end)
        carFlyVelocity = nil
    end
    if carFlyGyro then
        pcall(function() carFlyGyro:Destroy() end)
        carFlyGyro = nil
    end
    if carFlySeat and carFlySeat.Parent and carFlySeat:IsA("VehicleSeat") and savedSeatTorque ~= nil then
        pcall(function() carFlySeat.Torque = savedSeatTorque end)
    end
    carFlySeat = nil
    savedSeatTorque = nil
end

local function updateCarFly()
    if carFlyConn then
        carFlyConn:Disconnect()
        carFlyConn = nil
    end
    cleanupCarFly()
    if not Settings.CarFly then return end
    carFlyConn = trackConn(RunService.RenderStepped:Connect(function()
        if not Settings.CarFly then
            cleanupCarFly()
            return
        end
        local _, hum = getCharacter()
        local activeSeat = hum and hum.SeatPart
        local camera = workspace.CurrentCamera
        if not activeSeat or not activeSeat.Parent or not camera then
            cleanupCarFly()
            return
        end
        local flatLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
        if carFlySeat ~= activeSeat or not carFlyVelocity or not carFlyVelocity.Parent or not carFlyGyro or not carFlyGyro.Parent then
            cleanupCarFly()
            carFlySeat = activeSeat
            if activeSeat:IsA("VehicleSeat") then
                savedSeatTorque = activeSeat.Torque
                pcall(function() activeSeat.Torque = 0 end)
            end
            local initialOrientation = (flatLook.Magnitude > 0.01) and CFrame.lookAt(Vector3.zero, flatLook.Unit) or CFrame.new()
            carFlyVelocity = mk("BodyVelocity", { Name = "NF_CarFlyBV", MaxForce = Vector3.new(9e9, 9e9, 9e9), Velocity = Vector3.zero }, activeSeat)
            carFlyGyro = mk("BodyGyro", { Name = "NF_CarFlyBG", MaxTorque = Vector3.new(9e9, 9e9, 9e9), P = 50000, D = 2000, CFrame = initialOrientation }, activeSeat)
        end
        if carFlyGyro and carFlyGyro.Parent then carFlyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9) end
        local moveDir = getFlyMoveDirection(camera.CFrame, false)
        local flySpeed = tonumber(Settings.CarFlySpeed) or 120
        carFlyVelocity.Velocity = (moveDir.Magnitude > 0.01) and (moveDir.Unit * flySpeed) or Vector3.zero
        if flatLook.Magnitude > 0.01 then carFlyGyro.CFrame = CFrame.lookAt(Vector3.zero, flatLook.Unit) end
        activeSeat.AssemblyAngularVelocity = Vector3.zero
    end))
end

local teleConns = {}
local heldCarModel, heldCarPart, heldBodyPos, heldBodyGyro = nil, nil, nil, nil
local heldDistance, heldTargetCFrame = 30, CFrame.new()
local heldVelocity, lastDragPoint, lastSimPulse = Vector3.zero, nil, 0
local savedZoomMin, savedZoomMax, carHighlight = nil, nil, nil

local function ensureCarHighlight()
    if carHighlight and carHighlight.Parent then return carHighlight end
    carHighlight = Instance.new("Highlight")
    carHighlight.Name = "NF_CarTelekinesisHighlight"
    carHighlight.FillColor = Color3.fromRGB(175, 95, 255)
    carHighlight.OutlineColor = Color3.fromRGB(235, 190, 255)
    carHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    carHighlight.Enabled = false
    local ok = pcall(function() carHighlight.Parent = game:GetService("CoreGui") end)
    if not ok then carHighlight.Parent = Workspace end
    return carHighlight
end

local function getVehicleOccupant(model)
    if not model then return nil end
    for _, desc in ipairs(model:GetDescendants()) do
        if (desc:IsA("VehicleSeat") or desc:IsA("Seat")) and desc.Occupant and desc.Occupant.Parent then
            local occupantPlayer = Players:GetPlayerFromCharacter(desc.Occupant.Parent)
            if occupantPlayer and occupantPlayer ~= LocalPlayer then return occupantPlayer end
        end
    end
    return nil
end

local function setCarHighlight(model, active, blocked)
    local hl = ensureCarHighlight()
    if not model or not model.Parent then
        hl.Adornee = nil
        hl.Enabled = false
        return
    end
    hl.Adornee = model
    if blocked then
        hl.FillColor = Color3.fromRGB(255, 95, 80)
        hl.OutlineColor = Color3.fromRGB(255, 165, 150)
        hl.FillTransparency = 0.8
        hl.OutlineTransparency = 0.15
    else
        hl.FillColor = Color3.fromRGB(175, 95, 255)
        hl.OutlineColor = Color3.fromRGB(235, 190, 255)
        hl.FillTransparency = active and 0.65 or 0.86
        hl.OutlineTransparency = active and 0 or 0.25
    end
    hl.Enabled = true
end

local function claimCarPhysicsOwnership()
    if typeof(sethiddenproperty) == "function" then
        pcall(sethiddenproperty, LocalPlayer, "MaximumSimulationRadius", 1e9)
        pcall(sethiddenproperty, LocalPlayer, "SimulationRadius", 1e9)
    end
end

local function unlockCameraZoom()
    if savedZoomMin ~= nil then
        pcall(function() LocalPlayer.CameraMinZoomDistance = savedZoomMin end)
        savedZoomMin = nil
    end
    if savedZoomMax ~= nil then
        pcall(function() LocalPlayer.CameraMaxZoomDistance = savedZoomMax end)
        savedZoomMax = nil
    end
end

local function lockCameraZoomForScroll()
    if savedZoomMin ~= nil then return end
    local camera = Workspace.CurrentCamera
    local _, _, root = getCharacter()
    if not camera or not root then return end
    savedZoomMin = LocalPlayer.CameraMinZoomDistance
    savedZoomMax = LocalPlayer.CameraMaxZoomDistance
    local currentZoom = math.clamp((camera.CFrame.Position - root.Position).Magnitude, 0.5, savedZoomMax)
    pcall(function()
        LocalPlayer.CameraMinZoomDistance = currentZoom
        LocalPlayer.CameraMaxZoomDistance = currentZoom
    end)
end

local function releaseGrabbedCar(throwVelocity, angularImpulse)
    unlockCameraZoom()
    if heldBodyPos then
        pcall(function() heldBodyPos:Destroy() end)
        heldBodyPos = nil
    end
    if heldBodyGyro then
        pcall(function() heldBodyGyro:Destroy() end)
        heldBodyGyro = nil
    end
    if heldCarPart and heldCarPart.Parent and throwVelocity then
        heldCarPart.AssemblyLinearVelocity = throwVelocity
        if angularImpulse then heldCarPart.AssemblyAngularVelocity = angularImpulse end
    end
    heldCarModel = nil
    activeTeleCar = nil
    heldCarPart = nil
    lastDragPoint = nil
    heldVelocity = Vector3.zero
    setCarHighlight(nil, false)
end

local function findVehicleFromHit(hitInstance)
    if not hitInstance or not hitInstance:IsA("BasePart") then return nil, nil end
    local char, hum = getCharacter()
    if char and hitInstance:IsDescendantOf(char) then return nil, nil end
    local current = hitInstance
    while current and current ~= Workspace do
        if current:IsA("Model") then
            local seat = current:FindFirstChildWhichIsA("VehicleSeat", true)
            local parentName = current.Parent and current.Parent.Name:lower() or ""
            local isCarFolder = (parentName == "carcontainer" or parentName == "cars" or parentName == "vehicles")
            if seat or isCarFolder then
                if hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(current) then return nil, nil end
                local rootPart = current.PrimaryPart or seat or hitInstance
                if rootPart and rootPart:IsA("BasePart") and not rootPart.Anchored then return current, rootPart end
                return nil, nil
            end
        end
        current = current.Parent
    end
    return nil, nil
end

local function castCursorRay()
    local camera = Workspace.CurrentCamera
    if not camera then return nil end
    local mousePos = UserInputService:GetMouseLocation()
    local ray = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
    local params = RaycastParams.new()
    params.FilterType = (Enum.RaycastFilterType and Enum.RaycastFilterType.Exclude) or Enum.RaycastFilterType.Blacklist
    local ignore = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then table.insert(ignore, p.Character) end
    end
    params.FilterDescendantsInstances = ignore
    local hit = Workspace:Raycast(ray.Origin, ray.Direction * 1500, params)
    return ray, hit
end

local function cleanupCarTelekinesis()
    for _, conn in ipairs(teleConns) do
        pcall(function() conn:Disconnect() end)
    end
    teleConns = {}
    releaseGrabbedCar(nil, nil)
    if carHighlight then
        pcall(function() carHighlight:Destroy() end)
        carHighlight = nil
    end
end

local function updateCarTelekinesis()
    cleanupCarTelekinesis()
    if not Settings.CarTelekinesis then return end
    claimCarPhysicsOwnership()
    table.insert(teleConns, trackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed or not Settings.CarTelekinesis then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 and not heldCarModel then
            local ray, hit = castCursorRay()
            if not ray or not hit or not hit.Instance then return end
            local model, rootPart = findVehicleFromHit(hit.Instance)
            if not model or not rootPart then return end
            claimCarPhysicsOwnership()
            local occupant = getVehicleOccupant(model)
            local ownedByUs = (typeof(isnetworkowner) == "function") and select(2, pcall(isnetworkowner, rootPart)) == true
            if occupant and not ownedByUs then
                UI:Notify({ Title = "Car Telekinesis", Content = string.format("%s is seated in this car ", occupant.DisplayName), Duration = 2.5 })
                return
            end
            rootPart.AssemblyLinearVelocity = rootPart.AssemblyLinearVelocity + Vector3.new(0, 0.35, 0)
            heldCarModel = model
            activeTeleCar = model
            heldCarPart = rootPart
            heldDistance = math.clamp((hit.Position - ray.Origin).Magnitude, 8, 1200)
            heldTargetCFrame = rootPart.CFrame
            lastDragPoint = ray.Origin + ray.Direction.Unit * heldDistance
            heldVelocity = Vector3.zero
            heldBodyPos = mk("BodyPosition", { Name = "NF_CarTeleBP", MaxForce = Vector3.new(9e9, 9e9, 9e9), P = 28000, D = 1200, Position = lastDragPoint }, rootPart)
            heldBodyGyro = mk("BodyGyro", { Name = "NF_CarTeleBG", MaxTorque = Vector3.new(9e9, 9e9, 9e9), P = 18000, D = 900, CFrame = heldTargetCFrame }, rootPart)
            lockCameraZoomForScroll()
            setCarHighlight(model, true)
        elseif input.UserInputType == Enum.UserInputType.MouseButton2 and heldCarModel then
            local ray = castCursorRay()
            local throwDir = ray and ray.Direction.Unit or Workspace.CurrentCamera.CFrame.LookVector
            local power = tonumber(Settings.CarThrowForce) or 220
            local launchVel = throwDir * power + Vector3.new(0, 28, 0)
            local spinVec = Vector3.new(math.random(-12, 12), math.random(-12, 12), math.random(-12, 12))
            releaseGrabbedCar(launchVel, spinVec)
        end
    end)))
    table.insert(teleConns, trackConn(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 and heldCarModel then
            local maxThrow = tonumber(Settings.CarThrowForce) or 220
            local releaseVel = heldVelocity * 1.35
            if releaseVel.Magnitude > maxThrow then releaseVel = releaseVel.Unit * maxThrow end
            releaseGrabbedCar(releaseVel, nil)
        end
    end)))
    table.insert(teleConns, trackConn(UserInputService.InputChanged:Connect(function(input)
        if not heldCarModel then return end
        if input.UserInputType == Enum.UserInputType.MouseWheel then
            heldDistance = math.clamp(heldDistance + input.Position.Z * 18, 8, 1200)
        end
    end)))
    table.insert(teleConns, trackConn(RunService.RenderStepped:Connect(function(deltaTime)
        if not Settings.CarTelekinesis then
            cleanupCarTelekinesis()
            return
        end
        local now = os.clock()
        if now - lastSimPulse >= 0.35 then
            lastSimPulse = now
            claimCarPhysicsOwnership()
        end
        if heldCarModel then
            if not heldCarModel.Parent or not heldCarPart or not heldCarPart.Parent or not heldBodyPos or not heldBodyPos.Parent then
                releaseGrabbedCar(nil, nil)
                return
            end
            local ray = castCursorRay()
            if not ray then return end
            if not UserInputService:GetFocusedTextBox() then
                if UserInputService:IsKeyDown(Enum.KeyCode.E) then
                    heldDistance = math.clamp(heldDistance + 180 * deltaTime, 8, 1200)
                elseif UserInputService:IsKeyDown(Enum.KeyCode.Q) then
                    heldDistance = math.clamp(heldDistance - 180 * deltaTime, 8, 1200)
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.R) then
                    heldTargetCFrame = heldTargetCFrame * CFrame.Angles(deltaTime * 2.8, deltaTime * 4.2, 0)
                end
            end
            local targetPoint = ray.Origin + ray.Direction.Unit * heldDistance
            if deltaTime > 0 and lastDragPoint then
                local rawVel = (targetPoint - lastDragPoint) / deltaTime
                heldVelocity = heldVelocity:Lerp(rawVel, 0.45)
            end
            lastDragPoint = targetPoint
            heldBodyPos.Position = targetPoint
            if heldBodyGyro and heldBodyGyro.Parent then heldBodyGyro.CFrame = heldTargetCFrame end
            setCarHighlight(heldCarModel, true)
        else
            local _, hit = castCursorRay()
            local hoverModel = hit and select(1, findVehicleFromHit(hit.Instance)) or nil
            local blocked = hoverModel and getVehicleOccupant(hoverModel) ~= nil or false
            setCarHighlight(hoverModel, false, blocked)
        end
    end)))
end

local VehicleExtras = (function()
    local loopConn = nil
    local carVisualHighlight, highlightedCarModel = nil, nil
    local tornadoForces = {}
    local tornadoSavedCollide = setmetatable({}, { __mode = "k" })
    local cachedFreeVehicles = {}
    local lastSimClaim, lastVehicleScan, lastTornadoStep = 0, 0, 0
    local tornadoAngle = 0
    local wasTornadoEnabled = false
    local MAX_TORNADO_CARS = 12
    local function getVehicleRoot(model)
        if not model or not model.Parent then return nil end
        local seat = model:FindFirstChildWhichIsA("VehicleSeat", true)
        if seat and seat:IsA("BasePart") and not seat.Anchored then return seat end
        if model.PrimaryPart and model.PrimaryPart:IsA("BasePart") and not model.PrimaryPart.Anchored then
            return model.PrimaryPart
        end
        for _, child in ipairs(model:GetDescendants()) do
            if child:IsA("BasePart") and not child.Anchored then return child end
        end
        return nil
    end
    local function getVehicleSeats(model)
        local seats = {}
        if not model then return seats end
        for _, desc in ipairs(model:GetDescendants()) do
            if desc:IsA("VehicleSeat") or desc:IsA("Seat") then table.insert(seats, desc) end
        end
        return seats
    end
    local function isSeatListOccupied(seats)
        for i = 1, #seats do
            local s = seats[i]
            local occ = s and s.Parent and s.Occupant
            if occ and occ.Parent then
                local plr = Players:GetPlayerFromCharacter(occ.Parent)
                if plr and plr ~= LocalPlayer then return true end
            end
        end
        return false
    end
    local function findCarModelFromPart(part)
        if not part or not part:IsA("BasePart") then return nil end
        local outermost = nil
        local current = part
        while current and current ~= Workspace do
            if current:IsA("Model") and not Players:GetPlayerFromCharacter(current) then
                local parentName = current.Parent and current.Parent.Name:lower() or ""
                if parentName == "carcontainer" or parentName == "cars" or parentName == "vehicles" then return current end
                if current:FindFirstChildWhichIsA("VehicleSeat", true) then outermost = current end
            end
            current = current.Parent
        end
        return outermost
    end
    local function forEachWorldVehicleModel(fn)
        local seen = {}
        local function visit(candidate)
            if not candidate or not candidate:IsA("Model") or seen[candidate] then return end
            seen[candidate] = true
            fn(candidate)
        end
        local foundFolder = false
        for _, folderName in ipairs({ "CarContainer", "Cars", "Vehicles" }) do
            local folder = Workspace:FindFirstChild(folderName)
            if folder then
                foundFolder = true
                for _, child in ipairs(folder:GetChildren()) do
                    visit(child)
                end
            end
        end
        if not foundFolder or next(seen) == nil then
            for _, child in ipairs(Workspace:GetChildren()) do
                if child:IsA("Model") and not Players:GetPlayerFromCharacter(child) then
                    if child:FindFirstChildWhichIsA("VehicleSeat", true) then visit(child) end
                end
            end
        end
    end
    local function collectFreeVehicles()
        local vehicles = {}
        local _, hum, myRoot = getCharacter()
        local mySeat = hum and hum.SeatPart
        local myCar = mySeat and findCarModelFromPart(mySeat)
        local refPos = myRoot and myRoot.Position or Vector3.zero
        forEachWorldVehicleModel(function(candidate)
            if mySeat and mySeat:IsDescendantOf(candidate) then return end
            if myCar and (candidate == myCar or candidate:IsDescendantOf(myCar) or myCar:IsDescendantOf(candidate)) then return end
            if activeTeleCar == candidate then return end
            local seats = getVehicleSeats(candidate)
            if isSeatListOccupied(seats) then return end
            local root = getVehicleRoot(candidate)
            if root then
                table.insert(vehicles, { Model = candidate, Root = root, Seats = seats, Dist = (root.Position - refPos).Magnitude })
            end
        end)
        table.sort(vehicles, function(a, b) return a.Dist < b.Dist end)
        if #vehicles > MAX_TORNADO_CARS then
            for i = #vehicles, MAX_TORNADO_CARS + 1, -1 do
                vehicles[i] = nil
            end
        end
        return vehicles
    end
    local function getFreeVehiclesCached(now, maxAge)
        if (now - lastVehicleScan) >= (maxAge or 1.5) then
            lastVehicleScan = now
            cachedFreeVehicles = collectFreeVehicles()
        end
        return cachedFreeVehicles
    end
    local function setTornadoNoCollide(model, noCollide)
        if not model then return end
        for _, desc in ipairs(model:GetDescendants()) do
            if desc:IsA("BasePart") then
                if noCollide then
                    if tornadoSavedCollide[desc] == nil then tornadoSavedCollide[desc] = desc.CanCollide end
                    if desc.CanCollide then desc.CanCollide = false end
                elseif tornadoSavedCollide[desc] ~= nil then
                    desc.CanCollide = tornadoSavedCollide[desc]
                    tornadoSavedCollide[desc] = nil
                end
            end
        end
    end
    local function cleanupHighlight()
        if carVisualHighlight then
            pcall(function() carVisualHighlight:Destroy() end)
            carVisualHighlight = nil
        end
        highlightedCarModel = nil
    end
    local function cleanupTornado()
        for model, entry in pairs(tornadoForces) do
            controlledCarModels[model] = nil
            setTornadoNoCollide(model, false)
            if entry.BV then pcall(function() entry.BV:Destroy() end) end
            if entry.BG then pcall(function() entry.BG:Destroy() end) end
        end
        tornadoForces = {}
    end
    local function updateHighlight(hum, now)
        local seat = hum and hum.SeatPart
        local carModel = seat and seat:FindFirstAncestorOfClass("Model")
        if not Settings.CarHighlight or not carModel or not carModel.Parent then
            cleanupHighlight()
            return
        end
        if not carVisualHighlight or not carVisualHighlight.Parent then
            carVisualHighlight = Instance.new("Highlight")
            carVisualHighlight.Name = "NF_CarVisualHighlight"
            carVisualHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            carVisualHighlight.FillTransparency = 0.72
            carVisualHighlight.OutlineTransparency = 0
            local ok = pcall(function() carVisualHighlight.Parent = game:GetService("CoreGui") end)
            if not ok then carVisualHighlight.Parent = Workspace end
        end
        if highlightedCarModel ~= carModel then
            highlightedCarModel = carModel
            carVisualHighlight.Adornee = carModel
        end
        local mode = Settings.CarHighlightMode or "RGB Rainbow"
        local color
        if mode == "RGB Rainbow" then
            color = Color3.fromHSV((now * 0.35) % 1, 0.85, 1)
        elseif mode == "Purple Neon" then
            local wave = 0.5 + 0.5 * math.sin(now * 3.2)
            color = Color3.fromRGB(165, 85, 255):Lerp(Color3.fromRGB(235, 180, 255), wave)
        elseif mode == "Cyber Cyan" then
            local wave = 0.5 + 0.5 * math.sin(now * 3.2)
            color = Color3.fromRGB(55, 215, 255):Lerp(Color3.fromRGB(115, 145, 255), wave)
        else
            local wave = 0.5 + 0.5 * math.sin(now * 3.6)
            color = Color3.fromRGB(235, 45, 75):Lerp(Color3.fromRGB(255, 130, 120), wave)
        end
        carVisualHighlight.OutlineColor = color
        carVisualHighlight.FillColor = color
        carVisualHighlight.Enabled = true
    end
    local function updateTornado(myRoot, now, deltaTime)
        if not Settings.CarTornado then
            wasTornadoEnabled = false
            if next(tornadoForces) then cleanupTornado() end
            return
        end
        if not myRoot then
            cleanupTornado()
            return
        end
        local refreshNeeded = (not wasTornadoEnabled)
        local cars = getFreeVehiclesCached(now, refreshNeeded and 0 or 1.5)
        if #cars == 0 then
            cleanupTornado()
            if not wasTornadoEnabled then
                wasTornadoEnabled = true
                UI:Notify({ Title = "Car Tornado", Content = "No free unoccupied cars found", Duration = 3 })
            end
            return
        end
        local activeSet = {}
        for _, car in ipairs(cars) do
            activeSet[car.Model] = true
        end
        for model, entry in pairs(tornadoForces) do
            if not activeSet[model] or not model.Parent or (entry.Seats and isSeatListOccupied(entry.Seats)) then
                controlledCarModels[model] = nil
                setTornadoNoCollide(model, false)
                if entry.BV then pcall(function() entry.BV:Destroy() end) end
                if entry.BG then pcall(function() entry.BG:Destroy() end) end
                tornadoForces[model] = nil
            end
        end
        if not wasTornadoEnabled then
            wasTornadoEnabled = true
            claimCarPhysicsOwnership()
            UI:Notify({ Title = "Car Tornado", Content = string.format("Orbiting %d nearest free cars around you", #cars), Duration = 2.5 })
        end
        local speed = tonumber(Settings.CarTornadoSpeed) or 2.5
        local baseRadius = tonumber(Settings.CarTornadoRadius) or 28
        tornadoAngle = (tornadoAngle + speed * deltaTime) % (math.pi * 2)
        local carCount = #cars
        local angleStep = (math.pi * 2) / carCount
        local myPos = myRoot.Position
        for idx, car in ipairs(cars) do
            if car.Root and car.Root.Parent then
                local layer = (idx - 1) % 3
                local tierRadius = baseRadius + layer * 6
                local angle = tornadoAngle + (idx - 1) * angleStep
                local verticalOffset = 14 + layer * 8 + math.sin(now * 2.4 + idx) * 3
                local orbitPos = myPos + Vector3.new(
                    math.cos(angle) * tierRadius,
                    verticalOffset,
                    math.sin(angle) * tierRadius
                )
                local entry = tornadoForces[car.Model]
                if not entry or not entry.BV or not entry.BV.Parent or not entry.BG or not entry.BG.Parent then
                    if entry then
                        if entry.BV then pcall(function() entry.BV:Destroy() end) end
                        if entry.BG then pcall(function() entry.BG:Destroy() end) end
                    end
                    controlledCarModels[car.Model] = true
                    setTornadoNoCollide(car.Model, true)
                    entry = {
                        Root = car.Root,
                        Seats = car.Seats,
                        BV = mk("BodyVelocity", { Name = "NF_CarTornadoBV", MaxForce = Vector3.new(9e9, 9e9, 9e9), P = 6000, Velocity = Vector3.zero }, car.Root),
                        BG = mk("BodyGyro", { Name = "NF_CarTornadoBG", MaxTorque = Vector3.new(9e9, 9e9, 9e9), P = 8000, D = 400, CFrame = car.Root.CFrame }, car.Root),
                    }
                    tornadoForces[car.Model] = entry
                    if (car.Root.Position - myPos).Magnitude > 140 then
                        pcall(function() car.Model:PivotTo(CFrame.new(orbitPos)) end)
                    end
                    car.Root.AssemblyLinearVelocity = Vector3.new(0, 2, 0)
                    car.Root.AssemblyAngularVelocity = Vector3.zero
                end
                local diff = orbitPos - car.Root.Position
                local vel = diff * 6
                if vel.Magnitude > 240 then vel = vel.Unit * 240 end
                entry.BV.Velocity = vel
                entry.BG.CFrame = CFrame.Angles(0, angle + 1.5708, math.sin(now * 2.2 + idx) * 0.25)
            end
        end
    end
    local function stopIfIdle()
        if not Settings.CarHighlight and not Settings.CarTornado then
            wasTornadoEnabled = false
            if loopConn then
                loopConn:Disconnect()
                loopConn = nil
            end
            cleanupHighlight()
            cleanupTornado()
            return true
        end
        return false
    end
    local function update()
        if stopIfIdle() then return end
        claimCarPhysicsOwnership()
        if loopConn then return end
        lastTornadoStep = os.clock()
        loopConn = trackConn(RunService.Heartbeat:Connect(function()
            if stopIfIdle() then return end
            local now = os.clock()
            local _, hum, myRoot = getCharacter()
            if Settings.CarTornado and (now - lastSimClaim) >= 1.2 then
                lastSimClaim = now
                claimCarPhysicsOwnership()
            end
            updateHighlight(hum, now)
            local dt = now - lastTornadoStep
            if dt >= 0.016 then
                lastTornadoStep = now
                updateTornado(myRoot, now, math.min(dt, 0.1))
            end
        end))
    end
    return {
        Update = update,
        Unload = function()
            if loopConn then loopConn:Disconnect(); loopConn = nil end
            cleanupHighlight()
            cleanupTornado()
            table.clear(controlledCarModels)
        end,
    }
end)()

local function updateNoclip()
    if Noclip and Noclip.Set then Noclip.Set(Settings.Noclip == true) end
end

local function updateRapidFire()
    for _, container in ipairs({ LocalPlayer.Character, LocalPlayer:FindFirstChildOfClass("Backpack") }) do
        if container then
            for _, item in ipairs(container:GetChildren()) do
                if item:IsA("Tool") then patchTool(item) end
            end
        end
    end
end

local WeaponScrollIndex, LastWeaponScrollTime = 1, 0
local ScrollWeaponNames = { "remington", "shotgun", "ak", "m4", "mp5", "fnfal", "sniper" }

local function getAvailableScrollWeapons()
    local char, bp = LocalPlayer.Character, LocalPlayer:FindFirstChildOfClass("Backpack")
    if not char or not bp then return {} end
    local found, seen = {}, {}
    for _, container in ipairs({ char, bp }) do
        for _, item in ipairs(container:GetChildren()) do
            if item:IsA("Tool") and not seen[item] then
                local n = item.Name:lower()
                for _, key in ipairs(ScrollWeaponNames) do
                    if n:find(key) then seen[item] = true; table.insert(found, item); break end
                end
            end
        end
    end
    return found
end

local function stepWeaponScroll()
    if not Settings.WeaponScroll then return end
    local now = os.clock()
    if now - LastWeaponScrollTime < (tonumber(Settings.WeaponScrollDelay) or 0.12) then return end
    local char, hum = getCharacter()
    if not hum or hum.Health <= 0 then return end
    local weapons = getAvailableScrollWeapons()
    if #weapons < 2 then return end
    WeaponScrollIndex = (WeaponScrollIndex % #weapons) + 1
    local nextTool = weapons[WeaponScrollIndex]
    if nextTool and nextTool.Parent ~= char then
        hum:EquipTool(nextTool)
        LastWeaponScrollTime = now
    end
end
RunService.Heartbeat:Connect(function()
    if Settings.WeaponScroll then pcall(stepWeaponScroll) end
end)

local DashboardTab = Window:Tab({ Title = "Dashboard", Icon = "home" })
local PlayerTab    = Window:Tab({ Title = "Player", Icon = "user" })
local VehiclesTab  = Window:Tab({ Title = "Vehicles", Icon = "car" })
local CombatTab    = Window:Tab({ Title = "Combat", Icon = "crosshair" })
local WeaponsTab   = Window:Tab({ Title = "Weapons", Icon = "sword" })
local VisualsTab   = Window:Tab({ Title = "Visual", Icon = "eye" })
local EffectsTab   = Window:Tab({ Title = "Effects", Icon = "moon" })
local LocationsTab = Window:Tab({ Title = "Locations", Icon = "map-pin" })
local ConfigsTab   = Window:Tab({ Title = "Configs", Icon = "layers" })
local SettingsTab  = Window:Tab({ Title = "Settings", Icon = "settings" })

--========================================================--
-- 1. DASHBOARD (COMMAND CENTER & QUICK SHORTCUTS)
--========================================================--

local Controls = {}

DashboardTab:Section({ Title = "Quick Features" })

Controls.EspDashboard = DashboardTab:Toggle({ Title = "ESP", Desc = "See all players and items through walls", Value = Settings.ESP, Callback = function(State) Settings.ESP = State updateESP() end })

Controls.TaseDashboard = DashboardTab:Toggle({
    Title = "Tase Bypass",
    Desc = "Complete immunity against police taser stuns",
    Value = false,
    Callback = function(State)
        Settings.TaseBypass = State
        if TaseBypass and TaseBypass.Set then TaseBypass.Set(State) end
    end,
})

Controls.AntiFlingDashboard = DashboardTab:Toggle({ Title = "Anti-Fling", Desc = "Prevents other players from pushing or flinging you", Value = false, Callback = function(State) Settings.AntiFling = State updateAntiFling() end })

DashboardTab:Section({ Title = "Player Speed & Jump" })

Controls.WalkSpeedDashboard = DashboardTab:Slider({
    Title = "Walk Speed",
    Desc = "Adjust character movement speed",
    Value = { Min = 16, Max = 150, Default = 16 },
    Callback = function(Value)
        setWalkSpeed(Value)
        local Character, Humanoid = getCharacter()
        if Humanoid then Humanoid.WalkSpeed = Settings.DefaultSpeed end
    end
})

Controls.JumpPowerDashboard = DashboardTab:Slider({
    Title = "Jump Power",
    Desc = "Adjust character jump height/power",
    Value = { Min = 50, Max = 250, Default = 50 },
    Callback = function(Value)
        setJumpPower(Value)
        local Character, Humanoid = getCharacter()
        if Humanoid then
            if Humanoid.UseJumpPower then
                Humanoid.JumpPower = Settings.JumpPower
            else
                Humanoid.JumpHeight = (Settings.JumpPower / 50) * 7.2
            end
        end
    end
})

DashboardTab:Section({ Title = "Quick Teleports" })
for _, loc in ipairs({
    { "📍 Criminal Base", "Instant teleport to Criminal Base", CFrame.new(-943.46, 94.13, 2063.63), "Criminal Base" },
    { "📍 Prison Yard", "Instant teleport to the outdoor yard", CFrame.new(821.4232177734375, 97.99993133544922, 2479.514892578125), "Prison Yard" },
    { "📍 Guards Armory", "Instant teleport to Guard Spawn / Armory", CFrame.new(829.2570190429688, 99.9766616821289, 2242.1328125), "Guards Armory" },
}) do
    DashboardTab:Button({ Title = loc[1], Desc = loc[2], Callback = function() teleportToLocation(loc[3], loc[4]) end })
end

DashboardTab:Section({ Title = "Quick Armory Grab" })
for _, gun in ipairs({ { "🔫 Grab Remington Shotgun", "Instant pickup Remington 870", "Remington 870" }, { "🔫 Grab AK-47", "Instant pickup AK-47 from Criminal Base", "AK-47" }, { "🔫 Grab M4A1", "Instant pickup M4A1 rifle", "M4A1" } }) do
    DashboardTab:Button({ Title = gun[1], Desc = gun[2], Callback = function() teleportToGiver(gun[3]) end })
end

--========================================================--
-- 2. PLAYER (MOVEMENT, BHOP, NOCLIP, UNDERGROUND, AUTOMATICS)
--========================================================--
do
PlayerTab:Section({ Title = "Movement & Physics" })

Controls.InfJump = PlayerTab:Toggle({
    Title = "Inf Jump",
    Desc = "Hold space to ascend / fly upwards",
    Value = false,
    Callback = function(State)
        Settings.InfJump = State
        if not State and InfJumpState then InfJumpState.SpaceHeld = false end
    end,
})

Controls.WalkSpeedPlayer = PlayerTab:Slider({
    Title = "Walk Speed",
    Desc = "Running speed",
    Value = { Min = 16, Max = 150, Default = 16 },
    Callback = function(Value)
        setWalkSpeed(Value)
        local Character, Humanoid = getCharacter()
        if Humanoid then Humanoid.WalkSpeed = Settings.DefaultSpeed end
    end
})

Controls.JumpPowerPlayer = PlayerTab:Slider({
    Title = "Jump Power",
    Desc = "Jump height (JumpPower / JumpHeight)",
    Value = { Min = 50, Max = 250, Default = 50 },
    Callback = function(Value)
        setJumpPower(Value)
        local Character, Humanoid = getCharacter()
        if Humanoid then
            if Humanoid.UseJumpPower then
                Humanoid.JumpPower = Settings.JumpPower
            else
                Humanoid.JumpHeight = (Settings.JumpPower / 50) * 7.2
            end
        end
    end
})

Controls.Gravity = PlayerTab:Slider({ Title = "Gravity", Desc = "Adjust world gravity (Default: 196.2)", Value = { Min = 0, Max = 300, Default = 196.2 }, Callback = function(Value) setGravity(Value) end })

PlayerTab:Section({ Title = "Bunny Hop (Bhop)" })

Controls.Bhop = PlayerTab:Toggle({ Title = "Bhop", Desc = "Enables Bunny Hop jumping", Value = false, Callback = function(State) Settings.Bhop = State end })

Controls.BhopAuto = PlayerTab:Toggle({ Title = "Auto Hop", Desc = "Automatically hops without needing to hold Space", Value = false, Callback = function(State) Settings.BhopAuto = State end })

Controls.BhopHopHeight = PlayerTab:Slider({ Title = "Hop Height", Parent = "Bhop", Desc = "Height of each hop jump", Value = { Min = 30, Max = 100, Default = 50 }, Callback = function(Value) Settings.BhopHopHeight = tonumber(Value) or 50 end })

Controls.BhopSpeedBoost = PlayerTab:Slider({ Title = "Bhop Speed Boost", Parent = "Bhop", Desc = "Additional speed gained while bunny hopping", Value = { Min = 0, Max = 40, Default = 14 }, Callback = function(Value) Settings.BhopSpeedBoost = tonumber(Value) or 14 end })

Controls.BhopAccelerate = PlayerTab:Toggle({ Title = "Consecutive Boost", Desc = "Increases speed with each consecutive hop", Value = true, Callback = function(State) Settings.BhopAccelerate = State end })

Controls.BhopPreserveMomentum = PlayerTab:Toggle({ Title = "Preserve Momentum", Desc = "Preserves forward speed in air", Value = true, Callback = function(State) Settings.BhopPreserveMomentum = State end })

PlayerTab:Section({ Title = "Noclip & Stealth" })

Controls.Noclip = PlayerTab:Toggle({ Title = "Noclip", Desc = "Walk through walls and obstacles", Value = false, Callback = function(State) Settings.Noclip = State updateNoclip() end })

Controls.Invisible = PlayerTab:Toggle({ Title = "Invisible", Desc = "FE Invisibility exploit", Value = false, Callback = function(State) FEInvisible.Set(State) end })

PlayerTab:Section({ Title = "Underground Exploit" })

Controls.Underground = PlayerTab:Toggle({ Title = "Underground", Desc = "Saves startup point and returns to it when turned off", Value = false, Callback = function(State) setUnderground(State) end })

Controls.UndergroundDepth = PlayerTab:Slider({ Title = "Depth", Parent = "Underground", Desc = "Underground depth level", Value = { Min = 2, Max = 30, Default = 8 }, Callback = function(Value) Settings.UndergroundDepth = tonumber(Value) or 8 end })

Controls.UndergroundSpeed = PlayerTab:Slider({
    Title = "Speed",
    Parent = "Underground",
    Desc = "Movement speed underground",
    Value = { Min = 16, Max = 150, Default = 20 },
    Callback = function(Value)
        Settings.UndergroundSpeed = tonumber(Value) or 20
        if Settings.Underground then updateSprint() end
    end
})

PlayerTab:Section({ Title = "Character Automatics" })

Controls.QuickRespawn = PlayerTab:Toggle({ Title = "Quick Respawn", Desc = "Fast respawn upon death", Value = Settings.QuickRespawn or false, Callback = function(State) QuickRespawn.Set(State) end })

Controls.ReturnOnDeath = PlayerTab:Toggle({ Title = "Return on Death", Desc = "Teleports back to the death position upon respawning", Value = Settings.ReturnOnDeath or false, Callback = function(State) ReturnOnDeath.Set(State) end })

Controls.AutoCriminal = PlayerTab:Toggle({ Title = "Auto Criminal", Desc = "Automatically joins criminal team", Value = false, Callback = function(State) AutoCriminal.Set(State) end })

Controls.AntiAFK = PlayerTab:Toggle({ Title = "Anti-AFK", Desc = "Prevents 20-minute idle kick", Value = Settings.AntiAFK, Callback = function(State) Settings.AntiAFK = State end })

--========================================================--
-- 2B. VEHICLES
--========================================================--
do
VehiclesTab:Section({ Title = "Vehicle Controls" })

Controls.CarFly = VehiclesTab:Toggle({ Title = "Car Fly", Icon = "carfly", Desc = "Fly any vehicle you drive (WASD, Space/E up, Ctrl/Q down)", Value = false, Callback = function(State) Settings.CarFly = State updateCarFly() end })

Controls.CarFlySpeed = VehiclesTab:Slider({ Title = "Car Fly Speed", Parent = "Car Fly", Desc = "Flight speed while driving a vehicle", Value = { Min = 20, Max = 1000, Default = 120 }, Callback = function(Value) Settings.CarFlySpeed = tonumber(Value) or 120 end })

Controls.CarTelekinesis = VehiclesTab:Toggle({ Title = "Car Telekinesis", Icon = "cartelekinesis", Desc = "Hold LMB on any car to grab and move it (Scroll/E/Q distance, R spin, RMB throw)", Value = false, Callback = function(State) Settings.CarTelekinesis = State updateCarTelekinesis() end })

Controls.CarThrowForce = VehiclesTab:Slider({ Title = "Throw Force", Parent = "Car Telekinesis", Desc = "Launch speed when throwing a grabbed car (RMB or mouse flick)", Value = { Min = 50, Max = 1000, Default = 220 }, Callback = function(Value) Settings.CarThrowForce = tonumber(Value) or 220 end })

Controls.CarHighlight = VehiclesTab:Toggle({ Title = "Car Neon Highlight", Icon = "carneon", Desc = "Adds glowing neon RGB or themed highlight around the car you drive", Value = false, Callback = function(State) Settings.CarHighlight = State VehicleExtras.Update() end })

Controls.CarHighlightMode = VehiclesTab:Dropdown({ Title = "Highlight Style", Parent = "Car Neon Highlight", Desc = "Color style for your vehicle highlight", Values = { "RGB Rainbow", "Purple Neon", "Cyber Cyan", "Crimson Pulse" }, Value = "RGB Rainbow", Callback = function(Value) Settings.CarHighlightMode = Value or "RGB Rainbow" end })

Controls.CarTornado = VehiclesTab:Toggle({ Title = "Car Tornado", Icon = "cartornado", Desc = "Orbits nearby free cars smoothly around you", Value = false, Callback = function(State) Settings.CarTornado = State VehicleExtras.Update() end })

Controls.CarTornadoRadius = VehiclesTab:Slider({ Title = "Tornado Radius", Parent = "Car Tornado", Desc = "Orbit distance around you", Value = { Min = 14, Max = 75, Default = 28 }, Callback = function(Value) Settings.CarTornadoRadius = tonumber(Value) or 28 end })

Controls.CarTornadoSpeed = VehiclesTab:Slider({ Title = "Tornado Speed", Parent = "Car Tornado", Desc = "Orbit rotation speed", Value = { Min = 1, Max = 8, Default = 2.5 }, Callback = function(Value) Settings.CarTornadoSpeed = tonumber(Value) or 2.5 end })
end

--========================================================--
-- 3. COMBAT (TARGET KILLER, SPINBOT, DEFENSE)
--========================================================--

CombatTab:Section({ Title = "Silent Aim" })

Controls.SilentAim = CombatTab:Toggle({ Title = "Silent Aim", Desc = "Silently redirects gun bullets to nearest enemy in FOV", Value = Settings.SilentAim or false, Callback = function(State) Settings.SilentAim = State updateSilentAimFOV() end })

Controls.SilentAimFov = CombatTab:Toggle({ Title = "Show FOV Circle", Parent = "Silent Aim", Desc = "Displays visual circle indicating targeting range", Value = Settings.SilentAimShowFOV or true, Callback = function(State) Settings.SilentAimShowFOV = State updateSilentAimFOV() end })

Controls.SilentAimFOVColorName = CombatTab:Dropdown({
    Title = "FOV Circle Color",
    Parent = "Show FOV Circle",
    Desc = "Changes color of the Silent Aim visual circle",
    Values = { "Purple", "Red", "Blue", "Green", "White", "Yellow", "Cyan", "Pink", "Orange" },
    Value = Settings.SilentAimFOVColorName or "Purple",
    Callback = function(Value)
        Settings.SilentAimFOVColorName = Value
        local FovColors = {
            ["Purple"] = Color3.fromRGB(150, 90, 250),
            ["Red"] = Color3.fromRGB(255, 60, 60),
            ["Blue"] = Color3.fromRGB(60, 150, 255),
            ["Green"] = Color3.fromRGB(60, 255, 120),
            ["White"] = Color3.fromRGB(240, 240, 255),
            ["Yellow"] = Color3.fromRGB(255, 220, 60),
            ["Cyan"] = Color3.fromRGB(60, 240, 240),
            ["Pink"] = Color3.fromRGB(255, 100, 200),
            ["Orange"] = Color3.fromRGB(255, 140, 50)
        }
        local c = FovColors[Value] or Color3.fromRGB(150, 90, 250)
        Settings.SilentAimFOVColor = c
        if SilentAimFovFrame then
            local s = SilentAimFovFrame:FindFirstChildOfClass("UIStroke")
            if s then s.Color = c end
        end
    end
})

Controls.SilentAimWall = CombatTab:Toggle({ Title = "Wall Check", Parent = "Silent Aim", Desc = "Only targets enemies visible through line of sight", Value = Settings.SilentAimWallCheck or false, Callback = function(State) Settings.SilentAimWallCheck = State end })

Controls.SilentAimTeam = CombatTab:Toggle({ Title = "Team Check", Parent = "Silent Aim", Desc = "Prevents targeting players on your own team", Value = Settings.SilentAimTeamCheck or false, Callback = function(State) Settings.SilentAimTeamCheck = State end })

Controls.SilentAimHitPart = CombatTab:Dropdown({ Title = "Target Part", Parent = "Silent Aim", Desc = "Body part where bullets will register", Values = { "Head", "Torso", "Arms", "Legs", "Random" }, Value = Settings.SilentAimHitPart or "Head", Callback = function(Value) Settings.SilentAimHitPart = Value or "Head" end })

Controls.SilentAimFOV = CombatTab:Slider({ Title = "FOV Radius", Parent = "Silent Aim", Desc = "Radius in pixels around cursor to acquire targets", Value = { Min = 30, Max = 600, Default = Settings.SilentAimFOV or 180 }, Callback = function(Value) Settings.SilentAimFOV = tonumber(Value) or 180 updateSilentAimFOV() end })

Controls.SilentAimHitChance = CombatTab:Slider({ Title = "Hit Chance", Parent = "Silent Aim", Desc = "Percentage of redirected shots", Value = { Min = 1, Max = 100, Default = Settings.SilentAimHitChance or 100 }, Callback = function(Value) Settings.SilentAimHitChance = tonumber(Value) or 100 end })

CombatTab:Section({ Title = "Target Killer" })

local tkPlayerList = {}
for _, p in ipairs(game.Players:GetPlayers()) do
    if p ~= LocalPlayer then table.insert(tkPlayerList, p.Name) end
end

local tkDropdown = CombatTab:Dropdown({
    Title = "Target Player",
    Desc = "Choose the player's name you want to kill",
    Values = tkPlayerList,
    Value = nil,
    Callback = function(Value)
        local target = game.Players:FindFirstChild(Value)
        if target then TargetKiller.SetTarget(target) end
    end,
})

Controls.TargetKillerWeapon = CombatTab:Dropdown({ Title = "Target Weapon", Desc = "Choose gun to use (auto-grabs if missing)", Values = { "AK-47", "Equipped / Any", "Remington 870", "M4A1", "MP5", "M9" }, Value = "AK-47", Callback = function(Value) Settings.TargetKillerWeapon = Value or "AK-47" end })

local tkToggle
tkToggle = CombatTab:Toggle({
    Title = "Auto Kill Target",
    Desc = "Blinks behind target to shoot and evades between shots (best with Anti-KillTarget)",
    Value = false,
    Callback = function(State)
        if State then
            if not TargetKiller.GetTarget() then
                UI:Notify({ Title = "Error", Content = "First, choose a player", Duration = 3 })
                task.spawn(function()
                    if tkToggle and tkToggle.Set then tkToggle:Set(false) end
                end)
                return
            end
        end
        TargetKiller.Set(State)
    end,
})

Controls.TargetAntiAimbot = CombatTab:Toggle({ Title = "Anti-Aimbot Blink", Parent = "Auto Kill Target", Desc = "Blinks out of enemy aimbot range between shots and locks camera on target", Value = true, Callback = function(State) Settings.TargetAntiAimbot = State end })

local _refreshDropdownScheduled = false
local function scheduleDropdownRefresh()
    if _refreshDropdownScheduled then return end
    _refreshDropdownScheduled = true
    task.delay(0.3, function()
        _refreshDropdownScheduled = false
        local newList = {}
        for _, p in ipairs(game.Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Parent then table.insert(newList, p.Name) end
        end
        table.sort(newList)
        pcall(function() tkDropdown:Refresh(newList) end)
    end)
end
game.Players.PlayerAdded:Connect(function(p)
    if p ~= LocalPlayer then scheduleDropdownRefresh() end
end)
game.Players.PlayerRemoving:Connect(function(p)
    if p ~= LocalPlayer then scheduleDropdownRefresh() end
end)

CombatTab:Section({ Title = "Spinbot" })

Controls.Spinbot = CombatTab:Toggle({ Title = "Spinbot", Desc = "Quickly spin your character to avoid enemy fire", Value = false, Callback = function(State) Settings.Spinbot = State updateSpinbot() end })

Controls.SpinSpeed = CombatTab:Slider({ Title = "Spin Speed", Parent = "Spinbot", Desc = "Rotation speed", Value = { Min = 5, Max = 100, Default = 30 }, Callback = function(Value) Settings.SpinSpeed = tonumber(Value) or 30 end })

Controls.SpinMode = CombatTab:Dropdown({ Title = "Spin Mode", Parent = "Spinbot", Desc = "Spin style mode", Values = { "Spin", "Jitter", "Random" }, Value = "Spin", Callback = function(Value) Settings.SpinMode = Value or "Spin" end })

CombatTab:Section({ Title = "Defense & Protection" })

Controls.AntiFling = CombatTab:Toggle({ Title = "Anti-Fling", Desc = "Prevents players from flinging you with physics collisions", Value = false, Callback = function(State) Settings.AntiFling = State updateAntiFling() end })

Controls.AntiKillTarget = CombatTab:Toggle({ Title = "Anti-KillTarget", Desc = "Enable if someone uses Kill Target against you", Value = false, Callback = function(State) Settings.AntiKillTarget = State updateAntiKillTarget() end })

Controls.AntiKillFreecam = CombatTab:Toggle({ Title = "Anti-Kill Freecam", Parent = "Anti-KillTarget", Desc = "Freezes camera with WASD/QE + RMB fly while Anti-KillTarget teleports you", Value = true, Callback = function(State) Settings.AntiKillFreecam = State updateAntiKillFreecam() end })

Controls.AntiKillFreecamSpeed = CombatTab:Slider({ Title = "Freecam Speed", Parent = "Anti-KillTarget", Desc = "Camera fly speed during Anti-Kill Freecam (hold Shift to boost)", Value = { Min = 20, Max = 250, Default = 60 }, Callback = function(Value) Settings.AntiKillFreecamSpeed = tonumber(Value) or 60 end })

Controls.AntiInvis = CombatTab:Toggle({ Title = "Anti-Invis", Desc = "Reveals invisible exploiters so you can see them", Value = false, Callback = function(State) AntiInvis.Set(State) end })

Controls.TaseBypass = CombatTab:Toggle({ Title = "Tase Bypass", Desc = "Immunity against guard tasers", Value = false, Callback = function(State) Settings.TaseBypass = State TaseBypass.Set(State) end })

--========================================================--
-- 4. WEAPONS (MODIFICATIONS, AUTOMATICS, INSTANT TELEPORTS)
--========================================================--
end
do
WeaponsTab:Section({ Title = "Weapon Modifications" })

Controls.RapidFire = WeaponsTab:Toggle({ Title = "Rapid Fire", Desc = "Removes gun cooldown for ultra-fast firing", Value = false, Callback = function(State) Settings.RapidFire = State updateRapidFire() end })

Controls.FireRate = WeaponsTab:Slider({ Title = "Fire Rate", Parent = "Rapid Fire", Desc = "Delay between shots (Lower is faster)", Value = { Min = 0.01, Max = 0.5, Default = 0.05 }, Callback = function(Value) Settings.FireRate = tonumber(Value) or 0.05 end })

Controls.CustomWeapon = WeaponsTab:Toggle({ Title = "Custom Weapon Visual", Desc = "Customizes firearm visual models", Value = false, Callback = function(State) CustomWeapon.Set(State) end })

WeaponsTab:Section({ Title = "Weapon Automatics" })

Controls.AutoWeapon = WeaponsTab:Toggle({ Title = "Auto Weapon", Desc = "Automatically acquires guns on spawn", Value = false, Callback = function(State) AutoWeapon.Set(State) end })

Controls.WeaponScroll = WeaponsTab:Toggle({ Title = "Weapon Scroll", Desc = "Rapidly cycles primary weapons in inventory", Value = Settings.WeaponScroll or false, Callback = function(State) Settings.WeaponScroll = State end })

Controls.WeaponScrollDelay = WeaponsTab:Slider({ Title = "Scroll Delay", Parent = "Weapon Scroll", Desc = "Speed between weapon switches", Value = { Min = 0.05, Max = 0.5, Default = Settings.WeaponScrollDelay or 0.12 }, Callback = function(Value) Settings.WeaponScrollDelay = tonumber(Value) or 0.12 end })

WeaponsTab:Section({ Title = "Instant Weapon Grab (Teleports)" })
for _, gun in ipairs({
    { "🔫 Shotgun (Remington 870)", "Teleport grab Remington 870 shotgun", "Remington 870" },
    { "🔫 AK-47", "Teleport grab AK-47 assault rifle", "AK-47" },
    { "🔫 M4A1", "Teleport grab M4A1 rifle", "M4A1" },
    { "🔫 FNFAL", "Teleport grab FNFAL rifle (if available)", "FNFAL" },
    { "🔫 MP5", "Teleport grab MP5 submachine gun (if available)", "MP5" },
    { "🔫 Sniper", "Teleport grab Sniper rifle (if available)", "Sniper" },
}) do
    WeaponsTab:Button({ Title = gun[1], Desc = gun[2], Callback = function() teleportToGiver(gun[3]) end })
end

--========================================================--
-- 5. VISUALS (ESP, HIGHLIGHTS, DAMAGE, FULLBRIGHT)
--========================================================--

VisualsTab:Section({ Title = "ESP & Highlights" })

Controls.EspVisual = VisualsTab:Toggle({ Title = "ESP", Desc = "Shows player ESP boxes and names", Value = false, Callback = function(State) Settings.ESP = State updateESP() end })

Controls.TeamColors = VisualsTab:Toggle({
    Title = "Team Colors",
    Parent = "ESP",
    Desc = "Colors ESP based on player team (Inmate, Guard, Criminal)",
    Value = true,
    Callback = function(State)
        Settings.TeamColors = State
        if Settings.ESP then updateESP() end
    end,
})

Controls.Highlight = VisualsTab:Toggle({
    Title = "Highlight",
    Parent = "ESP",
    Desc = "Applies glowing chams highlight to characters",
    Value = true,
    Callback = function(State)
        Settings.Highlight = State
        if Settings.ESP then updateESP() end
    end,
})

Controls.HighlightTransparency = VisualsTab:Slider({
    Title = "Highlight Transparency",
    Parent = "Highlight",
    Desc = "Transparency of character chams fill",
    Value = { Min = 0, Max = 0.95, Default = 0.5 },
    Callback = function(Value)
        Settings.HighlightTransparency = tonumber(Value) or 0.5
        if Settings.ESP then updateESP() end
    end,
})

local lastControlSync = 0
local controlSyncConnection
controlSyncConnection = RunService.Heartbeat:Connect(function()
    if getgenv and getgenv().NightFallGUI and not getgenv().NightFallGUI.Parent then
        controlSyncConnection:Disconnect()
        return
    end
    if os.clock() - lastControlSync < 0.12 then return end
    lastControlSync = os.clock()
    if Controls.EspDashboard then Controls.EspDashboard:Set(Settings.ESP, true) end
    if Controls.EspVisual then Controls.EspVisual:Set(Settings.ESP, true) end
    if Controls.TaseDashboard then Controls.TaseDashboard:Set(Settings.TaseBypass, true) end
    if Controls.TaseBypass then Controls.TaseBypass:Set(Settings.TaseBypass, true) end
    if Controls.AntiFlingDashboard then Controls.AntiFlingDashboard:Set(Settings.AntiFling, true) end
    if Controls.AntiFling then Controls.AntiFling:Set(Settings.AntiFling, true) end
    if Controls.WalkSpeedDashboard and math.abs((Controls.WalkSpeedDashboard:Get() or 16) - Settings.DefaultSpeed) > 0.01 then
        Controls.WalkSpeedDashboard:Set(Settings.DefaultSpeed, true)
    end
    if Controls.WalkSpeedPlayer and math.abs((Controls.WalkSpeedPlayer:Get() or 16) - Settings.DefaultSpeed) > 0.01 then
        Controls.WalkSpeedPlayer:Set(Settings.DefaultSpeed, true)
    end
    if Controls.JumpPowerDashboard and math.abs((Controls.JumpPowerDashboard:Get() or 50) - Settings.JumpPower) > 0.01 then
        Controls.JumpPowerDashboard:Set(Settings.JumpPower, true)
    end
    if Controls.JumpPowerPlayer and math.abs((Controls.JumpPowerPlayer:Get() or 50) - Settings.JumpPower) > 0.01 then
        Controls.JumpPowerPlayer:Set(Settings.JumpPower, true)
    end
end)
end
do
VisualsTab:Section({ Title = "HUD & Weapon Indicators" })

Controls.AmmoHUD = VisualsTab:Toggle({ Title = "Custom Ammo Counter", Desc = "Shows Nightfall ammo counter HUD and hides default game counter", Value = Settings.AmmoHUD, Callback = function(State) Settings.AmmoHUD = State WeaponHUD.Update() end })

Controls.ReloadHUD = VisualsTab:Toggle({ Title = "Reload Timer Bar", Desc = "Displays reload progress bar and remaining seconds near crosshair", Value = Settings.ReloadHUD, Callback = function(State) Settings.ReloadHUD = State WeaponHUD.Update() end })

Controls.DamageNumbers = VisualsTab:Toggle({ Title = "Damage Visible", Desc = "Displays floating damage indicators when hitting enemies", Value = false, Callback = function(State) DamageNumbers.Set(State) end })

VisualsTab:Section({ Title = "2D Overlays & Info" })

Controls.ESPBoxes = VisualsTab:Toggle({ Title = "ESP Boxes", Desc = "Draws 2D bounding boxes around players", Value = false, Callback = function(State) Settings.ESPBoxes = State end })

Controls.ESPHealthBars = VisualsTab:Toggle({ Title = "Health Bars", Parent = "ESP Boxes", Desc = "Shows vertical HP bar next to ESP boxes", Value = true, Callback = function(State) Settings.ESPHealthBars = State end })

Controls.ESPWeapon = VisualsTab:Toggle({ Title = "Show Weapon", Parent = "ESP Boxes", Desc = "Displays equipped weapon name under ESP box", Value = false, Callback = function(State) Settings.ESPWeapon = State end })

Controls.Tracers = VisualsTab:Toggle({ Title = "Tracers", Desc = "Draws snaplines to enemies", Value = false, Callback = function(State) Settings.Tracers = State end })

Controls.TracerOrigin = VisualsTab:Dropdown({ Title = "Tracer Origin", Parent = "Tracers", Desc = "Where tracer lines start on screen", Values = { "Bottom", "Center", "Cursor" }, Value = "Bottom", Callback = function(Value) Settings.TracerOrigin = Value or "Bottom" end })

Controls.SilentTargetSnap = VisualsTab:Toggle({ Title = "Silent Aim Target Line", Desc = "Shows snapline and lock marker on Silent Aim target", Value = false, Callback = function(State) Settings.SilentTargetSnap = State end })

VisualsTab:Section({ Title = "World Lighting" })

Controls.Fullbright = VisualsTab:Toggle({ Title = "Fullbright", Desc = "Removes darkness, fog, and shadows for full visibility", Value = false, Callback = function(State) Settings.Fullbright = State updateFullbright() VisualExtras.UpdateWorld() end })
end

--========================================================--
-- 5B. EFFECTS 
--========================================================--
do
EffectsTab:Section({ Title = "Combat Effects" })

Controls.PurpleBullets = EffectsTab:Toggle({ Title = "Purple Bullets", Icon = "bullets", Desc = "Recolors bullet tracers and muzzle flashes to violet", Value = Settings.PurpleBullets, Callback = function(State) Settings.PurpleBullets = State end })

Controls.CustomCrosshair = EffectsTab:Toggle({ Title = "Custom Crosshair", Icon = "crosshair-reticle", Desc = "Draws dynamic NightFall crosshair at aim position", Value = false, Callback = function(State) Settings.CustomCrosshair = State end })

Controls.CrosshairStyle = EffectsTab:Dropdown({ Title = "Crosshair Style", Parent = "Custom Crosshair", Desc = "Shape of the custom crosshair", Values = { "Cross", "Dot", "T-Cross" }, Value = "Cross", Callback = function(Value) Settings.CrosshairStyle = Value or "Cross" end })

Controls.CrosshairGap = EffectsTab:Slider({ Title = "Crosshair Gap", Parent = "Custom Crosshair", Desc = "Center gap size in pixels", Value = { Min = 1, Max = 16, Default = 5 }, Callback = function(Value) Settings.CrosshairGap = tonumber(Value) or 5 end })

Controls.Hitmarker = EffectsTab:Toggle({ Title = "Hitmarker", Icon = "hitmarker", Desc = "Flashes X marker on crosshair when damaging enemies", Value = false, Callback = function(State) Settings.Hitmarker = State end })

Controls.KillEffect = EffectsTab:Toggle({ Title = "Kill Effect", Icon = "killeffect", Desc = "Plays custom purple death animations & flying parts on enemy kills", Value = false, Callback = function(State) Settings.KillEffect = State end })

Controls.KillEffectStyle = EffectsTab:Dropdown({ Title = "Kill Effect Style", Parent = "Kill Effect", Desc = "Choose death effect animation style", Values = { "Shatter", "Vortex", "Ascension", "Explosion" }, Value = "Shatter", Callback = function(Value) Settings.KillEffectStyle = Value or "Shatter" end })

Controls.DeathEffect = EffectsTab:Toggle({ Title = "Death Effect", Icon = "killeffect", Desc = "Plays a custom purple death animation when you die", Value = false, Callback = function(State) Settings.DeathEffect = State end })

Controls.DeathEffectStyle = EffectsTab:Dropdown({ Title = "Death Effect Style", Parent = "Death Effect", Desc = "Choose your own death animation style", Values = { "Shadow Dissolve", "Crystal Freeze", "Orbital Strike" }, Value = "Shadow Dissolve", Callback = function(Value) Settings.DeathEffectStyle = Value or "Shadow Dissolve" end })

Controls.RespawnEffect = EffectsTab:Toggle({ Title = "Respawn Assembly", Icon = "killeffect", Desc = "Reassembles your body piece by piece with purple energy on spawn", Value = false, Callback = function(State) Settings.RespawnEffect = State end })

Controls.PlayerTrail = EffectsTab:Toggle({ Title = "Player Trail", Icon = "trail", Desc = "Adds a dual-layer glowing violet ribbon trail behind your character", Value = false, Callback = function(State) Settings.PlayerTrail = State VisualExtras.UpdateTrail() end })

EffectsTab:Section({ Title = "World & Sky" })

Controls.NoFog = EffectsTab:Toggle({ Title = "No Fog", Icon = "nofog", Desc = "Clears distance fog and atmosphere haze", Value = false, Callback = function(State) Settings.NoFog = State VisualExtras.UpdateWorld() end })

Controls.WorldTint = EffectsTab:Toggle({ Title = "World Tint", Icon = "palette", Desc = "Applies atmospheric colored lighting across the world", Value = false, Callback = function(State) Settings.WorldTint = State VisualExtras.UpdateWorld() end })

Controls.WorldTintColor = EffectsTab:Dropdown({
    Title = "World Tint Color",
    Parent = "World Tint",
    Desc = "Color of the World Tint effect",
    Values = { "Purple", "Pink", "Blue", "Cyan", "Red", "Green", "Orange", "White" },
    Value = "Purple",
    Callback = function(Value)
        Settings.WorldTintColor = Value or "Purple"
        VisualExtras.UpdateWorld()
    end,
})

Controls.CustomSky = EffectsTab:Toggle({ Title = "Custom Sky", Icon = "sky", Desc = "Replaces the map sky, stars and atmosphere", Value = false, Callback = function(State) Settings.CustomSky = State VisualExtras.UpdateWorld() end })

Controls.SkyPreset = EffectsTab:Dropdown({
    Title = "Sky Preset",
    Parent = "Custom Sky",
    Desc = "Choose sky cubemap & atmosphere preset",
    Values = { "Purple Galaxy", "Aesthetic Sky", "Purple Nebula", "Deep Space", "Night Stars", "Clear Day" },
    Value = "Purple Galaxy",
    Callback = function(Value)
        Settings.SkyPreset = Value or "Purple Galaxy"
        VisualExtras.UpdateWorld()
    end,
})

Controls.CustomFOV = EffectsTab:Toggle({ Title = "Custom Camera FOV", Icon = "fov", Desc = "Overrides camera field of view", Value = false, Callback = function(State) Settings.CustomFOV = State end })

Controls.CameraFOV = EffectsTab:Slider({ Title = "Camera FOV", Parent = "Custom Camera FOV", Desc = "Field of view angle", Value = { Min = 60, Max = 120, Default = 90 }, Callback = function(Value) Settings.CameraFOV = tonumber(Value) or 90 end })

--========================================================--
-- 6. LOCATIONS (MAP WAYPOINTS)
--========================================================--
end
do
LocationsTab:Section({ Title = "Map Locations" })
for _, loc in ipairs({
    { "📍 Criminal Base", "Teleport to Criminal Base hideout", CFrame.new(-943.46, 94.13, 2063.63), "Criminal Base" },
    { "📍 Prison Interior", "Teleport to Prison interior cells", CFrame.new(918.77, 100, 2379.07), "Prison Interior" },
    { "📍 Prison Yard", "Teleport to Prison outdoor yard", CFrame.new(821.4232177734375, 97.99993133544922, 2479.514892578125), "Prison Yard" },
    { "📍 Guards Armory", "Teleport to Guards spawn area", CFrame.new(829.2570190429688, 99.9766616821289, 2242.1328125), "Guards Armory" },
}) do
    LocationsTab:Button({ Title = loc[1], Desc = loc[2], Callback = function() teleportToLocation(loc[3], loc[4]) end })
end
end

SettingsTab:Section({ Title = "Killfeed" })
Controls.KillfeedNotify = SettingsTab:Toggle({ Title = "Killfeed Notifications", Desc = "Shows on-screen killfeed notifications", Value = false, Callback = function(state) KillfeedNotify = state end })

;(function()
    local HttpService = game:GetService("HttpService")
    local ROOT_DIR, CFG_DIR = "NightFall", "NightFall/configs"
    local memConfigs = {}
    local PRESET_ORDER = { "default", "legit", "rage" }

    local PRESETS = {
        default = {
            WalkSpeedPlayer = 16, JumpPowerPlayer = 50, Gravity = 196.2,
            InfJump = false, Bhop = false, BhopAuto = false, BhopHopHeight = 50, BhopSpeedBoost = 14,
            BhopAccelerate = true, BhopPreserveMomentum = true,
            Noclip = false, Invisible = false, Underground = false, UndergroundDepth = 8, UndergroundSpeed = 20,
            QuickRespawn = false, ReturnOnDeath = false, AutoCriminal = false, AntiAFK = false,
            CarFly = false, CarFlySpeed = 120, CarTelekinesis = false, CarThrowForce = 220,
            CarHighlight = false, CarHighlightMode = "RGB Rainbow", CarTornado = false, CarTornadoRadius = 28, CarTornadoSpeed = 2.5,
            SilentAim = false, SilentAimFov = false, SilentAimFOVColorName = "Purple",
            SilentAimWall = false, SilentAimTeam = false, SilentAimHitPart = "Head", SilentAimFOV = 180, SilentAimHitChance = 100,
            TargetKillerWeapon = "AK-47", TargetAntiAimbot = false,
            Spinbot = false, SpinSpeed = 30, SpinMode = "Spin",
            AntiFling = false, AntiKillTarget = false, AntiKillFreecam = false, AntiKillFreecamSpeed = 60, AntiInvis = false, TaseBypass = false,
            RapidFire = false, FireRate = 0.05, CustomWeapon = false, AutoWeapon = false, WeaponScroll = false, WeaponScrollDelay = 0.12,
            EspVisual = false, TeamColors = false, Highlight = false, HighlightTransparency = 0.5,
            AmmoHUD = false, ReloadHUD = false, DamageNumbers = false,
            ESPBoxes = false, ESPHealthBars = false, ESPWeapon = false, Tracers = false, TracerOrigin = "Bottom", SilentTargetSnap = false, Fullbright = false,
            PurpleBullets = false, CustomCrosshair = false, CrosshairStyle = "Cross", CrosshairGap = 5, Hitmarker = false,
            KillEffect = false, KillEffectStyle = "Shatter", DeathEffect = false, DeathEffectStyle = "Shadow Dissolve", RespawnEffect = false, PlayerTrail = false,
            NoFog = false, WorldTint = false, WorldTintColor = "Purple", CustomSky = false, SkyPreset = "Purple Galaxy", CustomFOV = false, CameraFOV = 90,
            KillfeedNotify = false,
        },
        legit = {
            WalkSpeedPlayer = 20, JumpPowerPlayer = 50, Gravity = 196.2,
            InfJump = false, Bhop = false, BhopAuto = false, BhopHopHeight = 50, BhopSpeedBoost = 14,
            BhopAccelerate = true, BhopPreserveMomentum = true,
            Noclip = false, Invisible = false, Underground = false, UndergroundDepth = 8, UndergroundSpeed = 20,
            QuickRespawn = false, ReturnOnDeath = false, AutoCriminal = false, AntiAFK = true,
            CarFly = false, CarFlySpeed = 120, CarTelekinesis = false, CarThrowForce = 220,
            CarHighlight = false, CarHighlightMode = "RGB Rainbow", CarTornado = false, CarTornadoRadius = 28, CarTornadoSpeed = 2.5,
            SilentAim = true, SilentAimFov = true, SilentAimFOVColorName = "Purple",
            SilentAimWall = true, SilentAimTeam = true, SilentAimHitPart = "Random", SilentAimFOV = 95, SilentAimHitChance = 70,
            TargetKillerWeapon = "AK-47", TargetAntiAimbot = true,
            Spinbot = false, SpinSpeed = 30, SpinMode = "Spin",
            AntiFling = true, AntiKillTarget = false, AntiKillFreecam = true, AntiKillFreecamSpeed = 60, AntiInvis = true, TaseBypass = true,
            RapidFire = false, FireRate = 0.08, CustomWeapon = false, AutoWeapon = true, WeaponScroll = false, WeaponScrollDelay = 0.12,
            EspVisual = true, TeamColors = true, Highlight = true, HighlightTransparency = 0.65,
            AmmoHUD = true, ReloadHUD = true, DamageNumbers = true,
            ESPBoxes = true, ESPHealthBars = true, ESPWeapon = false, Tracers = false, TracerOrigin = "Bottom", SilentTargetSnap = false, Fullbright = false,
            PurpleBullets = true, CustomCrosshair = true, CrosshairStyle = "Cross", CrosshairGap = 5, Hitmarker = true,
            KillEffect = false, KillEffectStyle = "Shatter", DeathEffect = false, DeathEffectStyle = "Shadow Dissolve", RespawnEffect = false, PlayerTrail = false,
            NoFog = false, WorldTint = false, WorldTintColor = "Purple", CustomSky = false, SkyPreset = "Purple Galaxy", CustomFOV = false, CameraFOV = 90,
            KillfeedNotify = true,
        },
        rage = {
            WalkSpeedPlayer = 48, JumpPowerPlayer = 75, Gravity = 196.2,
            InfJump = true, Bhop = true, BhopAuto = true, BhopHopHeight = 55, BhopSpeedBoost = 32,
            BhopAccelerate = true, BhopPreserveMomentum = true,
            Noclip = false, Invisible = false, Underground = false, UndergroundDepth = 8, UndergroundSpeed = 20,
            QuickRespawn = true, ReturnOnDeath = true, AutoCriminal = false, AntiAFK = true,
            CarFly = false, CarFlySpeed = 180, CarTelekinesis = false, CarThrowForce = 350,
            CarHighlight = true, CarHighlightMode = "Purple Neon", CarTornado = false, CarTornadoRadius = 32, CarTornadoSpeed = 3.5,
            SilentAim = true, SilentAimFov = true, SilentAimFOVColorName = "Red",
            SilentAimWall = false, SilentAimTeam = true, SilentAimHitPart = "Head", SilentAimFOV = 550, SilentAimHitChance = 100,
            TargetKillerWeapon = "AK-47", TargetAntiAimbot = true,
            Spinbot = true, SpinSpeed = 90, SpinMode = "Jitter",
            AntiFling = true, AntiKillTarget = false, AntiKillFreecam = true, AntiKillFreecamSpeed = 100, AntiInvis = true, TaseBypass = true,
            RapidFire = true, FireRate = 0.01, CustomWeapon = true, AutoWeapon = true, WeaponScroll = false, WeaponScrollDelay = 0.12,
            EspVisual = true, TeamColors = true, Highlight = true, HighlightTransparency = 0.35,
            AmmoHUD = true, ReloadHUD = true, DamageNumbers = true,
            ESPBoxes = true, ESPHealthBars = true, ESPWeapon = true, Tracers = true, TracerOrigin = "Cursor", SilentTargetSnap = true, Fullbright = true,
            PurpleBullets = true, CustomCrosshair = true, CrosshairStyle = "T-Cross", CrosshairGap = 4, Hitmarker = true,
            KillEffect = true, KillEffectStyle = "Shatter", DeathEffect = true, DeathEffectStyle = "Orbital Strike", RespawnEffect = true, PlayerTrail = true,
            NoFog = true, WorldTint = true, WorldTintColor = "Purple", CustomSky = true, SkyPreset = "Purple Galaxy", CustomFOV = true, CameraFOV = 110,
            KillfeedNotify = true,
        },
    }

    local ORDERED_KEYS = {
        "WalkSpeedPlayer", "JumpPowerPlayer", "Gravity",
        "BhopHopHeight", "BhopSpeedBoost", "BhopAccelerate", "BhopPreserveMomentum", "Bhop", "BhopAuto", "InfJump",
        "Noclip", "Invisible", "UndergroundDepth", "UndergroundSpeed", "Underground",
        "QuickRespawn", "ReturnOnDeath", "AutoCriminal", "AntiAFK",
        "CarFlySpeed", "CarFly", "CarThrowForce", "CarTelekinesis", "CarHighlightMode", "CarHighlight", "CarTornadoRadius", "CarTornadoSpeed", "CarTornado",
        "SilentAimFOVColorName", "SilentAimHitPart", "SilentAimFOV", "SilentAimHitChance", "SilentAimWall", "SilentAimTeam", "SilentAimFov", "SilentAim",
        "TargetKillerWeapon", "TargetAntiAimbot",
        "SpinSpeed", "SpinMode", "Spinbot",
        "AntiFling", "AntiKillFreecamSpeed", "AntiKillFreecam", "AntiKillTarget", "AntiInvis", "TaseBypass",
        "FireRate", "RapidFire", "CustomWeapon", "AutoWeapon", "WeaponScrollDelay", "WeaponScroll",
        "HighlightTransparency", "TeamColors", "Highlight", "EspVisual",
        "AmmoHUD", "ReloadHUD", "DamageNumbers",
        "ESPHealthBars", "ESPWeapon", "ESPBoxes", "TracerOrigin", "Tracers", "SilentTargetSnap", "Fullbright",
        "PurpleBullets", "CrosshairStyle", "CrosshairGap", "CustomCrosshair", "Hitmarker",
        "KillEffectStyle", "KillEffect", "DeathEffectStyle", "DeathEffect", "RespawnEffect", "PlayerTrail",
        "NoFog", "WorldTintColor", "WorldTint", "SkyPreset", "CustomSky", "CameraFOV", "CustomFOV",
        "KillfeedNotify",
    }

    local function cloneTbl(t)
        local out = {}
        for k, v in pairs(t) do out[k] = v end
        return out
    end

    local function hasFS()
        return typeof(writefile) == "function" and typeof(readfile) == "function" and typeof(isfile) == "function"
    end

    local function ensureDir()
        if typeof(isfolder) ~= "function" or typeof(makefolder) ~= "function" then return end
        pcall(function()
            if not isfolder(ROOT_DIR) then makefolder(ROOT_DIR) end
            if not isfolder(CFG_DIR) then makefolder(CFG_DIR) end
        end)
    end

    local function cleanName(raw)
        local s = tostring(raw or ""):gsub("[^%w_%-%s]", ""):gsub("^%s+", ""):gsub("%s+$", "")
        return s
    end

    local function initPresets()
        ensureDir()
        for _, name in ipairs(PRESET_ORDER) do
            memConfigs[name] = cloneTbl(PRESETS[name])
            if hasFS() then
                local path = CFG_DIR .. "/" .. name .. ".json"
                if not isfile(path) then
                    pcall(function() writefile(path, HttpService:JSONEncode(PRESETS[name])) end)
                end
            end
        end
    end
    initPresets()

    local function listConfigNames()
        local seen, custom = {}, {}
        for _, name in ipairs(PRESET_ORDER) do seen[name] = true end
        if typeof(listfiles) == "function" and typeof(isfolder) == "function" and isfolder(CFG_DIR) then
            local ok, files = pcall(listfiles, CFG_DIR)
            if ok and type(files) == "table" then
                for _, fp in ipairs(files) do
                    local stem = tostring(fp):match("([^/\\]+)%.json$")
                    if stem and not seen[stem] then
                        seen[stem] = true
                        table.insert(custom, stem)
                    end
                end
            end
        end
        for name in pairs(memConfigs) do
            if not seen[name] then
                seen[name] = true
                table.insert(custom, name)
            end
        end
        table.sort(custom)
        local all = { "default", "legit", "rage" }
        for _, name in ipairs(custom) do table.insert(all, name) end
        return all
    end

    local function captureCurrentConfig()
        local data = {}
        for _, key in ipairs(ORDERED_KEYS) do
            local ctrl = Controls[key]
            if ctrl and ctrl.Get then
                local ok, val = pcall(ctrl.Get, ctrl)
                if ok and val ~= nil then data[key] = val end
            end
        end
        return data
    end

    local function applyConfigData(data)
        if type(data) ~= "table" then return end
        for _, key in ipairs(ORDERED_KEYS) do
            local val = data[key]
            local ctrl = Controls[key]
            if val ~= nil and ctrl and ctrl.Set then
                pcall(function() ctrl:Set(val) end)
            end
        end
        if data.EspVisual ~= nil and Controls.EspDashboard then pcall(Controls.EspDashboard.Set, Controls.EspDashboard, data.EspVisual, true) end
        if data.TaseBypass ~= nil and Controls.TaseDashboard then pcall(Controls.TaseDashboard.Set, Controls.TaseDashboard, data.TaseBypass, true) end
        if data.AntiFling ~= nil and Controls.AntiFlingDashboard then pcall(Controls.AntiFlingDashboard.Set, Controls.AntiFlingDashboard, data.AntiFling, true) end
        if data.WalkSpeedPlayer ~= nil and Controls.WalkSpeedDashboard then pcall(Controls.WalkSpeedDashboard.Set, Controls.WalkSpeedDashboard, data.WalkSpeedPlayer, true) end
        if data.JumpPowerPlayer ~= nil and Controls.JumpPowerDashboard then pcall(Controls.JumpPowerDashboard.Set, Controls.JumpPowerDashboard, data.JumpPowerPlayer, true) end
        pcall(updateESP)
        pcall(updateFullbright)
        pcall(updateAntiFling)
        pcall(updateAntiKillTarget)
        pcall(updateSpinbot)
        pcall(updateRapidFire)
        pcall(updateSilentAimFOV)
        pcall(updateCarFly)
        pcall(updateCarTelekinesis)
        pcall(updateSprint)
        if VehicleExtras and VehicleExtras.Update then pcall(VehicleExtras.Update) end
        if VisualExtras and VisualExtras.UpdateWorld then pcall(VisualExtras.UpdateWorld) end
        if VisualExtras and VisualExtras.UpdateTrail then pcall(VisualExtras.UpdateTrail) end
        if WeaponHUD and WeaponHUD.Update then pcall(WeaponHUD.Update) end
    end

    ConfigsTab:Section({ Title = "Config Manager", Icon = "settings" })

    local typedConfigName = ""
    local selectedConfig = "default"
    local cfgInput, cfgDropdown

    cfgInput = ConfigsTab:Input({
        Title = "Config Name",
        Icon = "file-text",
        Desc = "Enter a name to save a new config or overwrite one with that name.",
        Value = "",
        Placeholder = "e.g. my_config",
        Callback = function(txt)
            typedConfigName = tostring(txt or "")
        end,
    })

    cfgDropdown = ConfigsTab:Dropdown({
        Title = "Configs",
        Icon = "layers",
        Desc = "Choose a built-in preset or a saved custom config.",
        Values = listConfigNames(),
        Value = "default",
        Callback = function(val)
            selectedConfig = tostring(val or "default")
        end,
    })

    local function refreshDropdown(targetName)
        local names = listConfigNames()
        if cfgDropdown and cfgDropdown.Refresh then pcall(cfgDropdown.Refresh, cfgDropdown, names) end
        if targetName and cfgDropdown and cfgDropdown.Set then
            selectedConfig = targetName
            pcall(cfgDropdown.Set, cfgDropdown, targetName)
        end
    end

    local function loadConfigByName(rawTarget)
        local target = cleanName(rawTarget)
        if target == "" then target = "default" end
        local data = nil
        local path = CFG_DIR .. "/" .. target .. ".json"
        if hasFS() and isfile(path) then
            local okRead, raw = pcall(readfile, path)
            if okRead and type(raw) == "string" and raw ~= "" then
                local okDec, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
                if okDec and type(decoded) == "table" then data = decoded end
            end
        end
        if not data then data = memConfigs[target] or PRESETS[target] end
        if type(data) ~= "table" then
            UI:Notify({ Title = "Config Manager", Content = "Config not found: " .. target, Duration = 3 })
            return
        end
        applyConfigData(data)
        if cfgDropdown and cfgDropdown.Set and selectedConfig ~= target then
            selectedConfig = target
            pcall(cfgDropdown.Set, cfgDropdown, target)
        end
        UI:Notify({ Title = "Config Manager", Content = "Loaded config: " .. target, Duration = 2.5 })
    end

    ConfigsTab:Button({
        Title = "Load Config",
        Icon = "folder-open",
        Desc = "Applies the settings from the selected config.",
        ButtonText = "Load",
        Callback = function()
            loadConfigByName(selectedConfig)
        end,
    })

    ConfigsTab:Button({
        Title = "Save Config",
        Icon = "save",
        Desc = "Saves under the entered name, or overwrites the selected config.",
        ButtonText = "Save",
        Callback = function()
            local name = cleanName(typedConfigName)
            if name == "" then name = cleanName(selectedConfig) end
            if name == "" then name = "custom" end
            local data = captureCurrentConfig()
            memConfigs[name] = data
            local savedDisk = false
            if hasFS() then
                ensureDir()
                savedDisk = pcall(function() writefile(CFG_DIR .. "/" .. name .. ".json", HttpService:JSONEncode(data)) end)
            end
            refreshDropdown(name)
            if cfgInput and cfgInput.Set then pcall(cfgInput.Set, cfgInput, "") end
            UI:Notify({ Title = "Config Manager", Content = (savedDisk and "Saved config: " or "Saved in memory: ") .. name, Duration = 2.5 })
        end,
    })

    ConfigsTab:Button({
        Title = "Delete / Reset Config",
        Icon = "trash",
        Desc = "Deletes a custom config or restores a preset to its original settings.",
        ButtonText = "Delete",
        Callback = function()
            local target = cleanName(selectedConfig)
            if target == "" then return end
            if PRESETS[target] then
                memConfigs[target] = cloneTbl(PRESETS[target])
                if hasFS() then
                    ensureDir()
                    pcall(function() writefile(CFG_DIR .. "/" .. target .. ".json", HttpService:JSONEncode(PRESETS[target])) end)
                end
                refreshDropdown(target)
                UI:Notify({ Title = "Config Manager", Content = "Reset preset to defaults: " .. target, Duration = 2.5 })
                return
            end
            memConfigs[target] = nil
            local path = CFG_DIR .. "/" .. target .. ".json"
            if typeof(delfile) == "function" and typeof(isfile) == "function" and isfile(path) then
                pcall(delfile, path)
            end
            refreshDropdown("default")
            UI:Notify({ Title = "Config Manager", Content = "Deleted config: " .. target, Duration = 2.5 })
        end,
    })

    ConfigsTab:Section({ Title = "Built-in Presets" })
    for _, presetInfo in ipairs({
        { "default", "Default (All Off)", "Restores standard movement and disables combat and visual extras." },
        { "legit",   "Legit (Medium)",    "Adds Silent Aim with wall and team checks, plus ESP and an ammo HUD." },
        { "rage",    "Rage (Hardcore)",   "Boosts movement and enables Rapid Fire, Spinbot, and Fullbright." },
    }) do
        ConfigsTab:Button({
            Title = presetInfo[2],
            Desc = presetInfo[3],
            ButtonText = "Load",
            Callback = function()
                loadConfigByName(presetInfo[1])
            end,
        })
    end
end)()

SettingsTab:Section({ Title = "Nightfall Control" })
SettingsTab:Toggle({ Title = "Atmospheric Smoke", Desc = "Subtle violet smoke around the window", Icon = "moon", Value = true, Callback = function(state) Window:SetSmoke(state) end })

SettingsTab:Dropdown({ Title = "Interface Size", Desc = "Apply a preset without continuous resizing", Values = { "Compact", "Comfort", "Large" }, Value = "Comfort", Callback = function(value) local scales = { Compact = 0.67, Comfort = 0.90, Large = 1 } Window:SetScale(scales[value]) end })

SettingsTab:Button({ Title = "Center Window", Icon = "move", Callback = function() Window:Center() end })

SettingsTab:Section({ Title = "Script Management", Collapsed = false })
SettingsTab:Button({
    Title = "Unload Nightfall",
    Desc = "Safely disables all features and unloads script",
    ButtonText = "Unload",
    Icon = "trash",
    Callback = function()
        for _, k in ipairs({
            "ESP", "SilentAim", "SilentAimTeamCheck", "SilentAimWallCheck",
            "WeaponScroll", "RapidFire", "AntiJump", "AntiAFK", "AntiFling",
            "AntiKillTarget", "AntiKillFreecam", "CarFly", "CarTelekinesis", "CarHighlight", "CarTornado", "TaseBypass", "AmmoHUD", "ReloadHUD", "PurpleBullets",
            "InfJump", "AutoSprint", "QuickRespawn", "ReturnOnDeath", "Noclip", "Spinbot", "Bhop",
        }) do
            Settings[k] = false
        end
        updateAntiFling()
        updateAntiKillTarget()
        stopAntiKillFreecam()
        updateCarFly()
        updateCarTelekinesis()
        if VehicleExtras and VehicleExtras.Unload then pcall(VehicleExtras.Unload) end
        if WeaponHUD and WeaponHUD.Unload then pcall(WeaponHUD.Unload) end
        if SilentAimFovFrame then SilentAimFovFrame.Visible = false end
        if InfJumpState then InfJumpState.SpaceHeld = false end
        Settings.Gravity, Settings.JumpPower, Settings.DefaultSpeed = 196.2, 50, 16
        workspace.Gravity = 196.2
        local _, hum = getCharacter()
        if hum then
            hum.WalkSpeed = 16
            hum.AutoRotate = true
            if hum.UseJumpPower then hum.JumpPower = 50 else hum.JumpHeight = 7.2 end
        end
        for _, mod in ipairs({ Noclip, QuickRespawn, ReturnOnDeath, FEInvisible, TaseBypass, AutoCriminal, DamageNumbers, CustomWeapon }) do
            if mod and mod.Set then pcall(mod.Set, false) end
        end
        if Settings.Underground then setUnderground(false) end
        disableFullbright()
        if VisualExtras and VisualExtras.Unload then pcall(VisualExtras.Unload) end
        pcall(function()
            local ss = game:GetService("StarterPlayer"):FindFirstChild("StarterCharacterScripts")
            local aj = ss and ss:FindFirstChild("AntiJump")
            if aj then aj.Disabled = false end
            local active = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("AntiJump")
            if active then active.Disabled = false end
        end)
        for player in pairs(ESPObjects) do removeESP(player) end
        if UndergroundConnection then UndergroundConnection:Disconnect(); UndergroundConnection = nil end
        UndergroundSavedCFrame = nil
        for _, player in ipairs(Players:GetPlayers()) do cleanupPlayer(player) end
        print("[Nightfall] All functions unloaded.")
    end,
})

DashboardTab:Select()

--========================================================--
-- INITIALIZATION
--========================================================--
task.spawn(function()
    task.wait(1)
    updateFullbright()
    updateJump()
    updateSprint()
    if Settings.ESP then updateESP() end
end)
print("[Nightfall] Loaded.")