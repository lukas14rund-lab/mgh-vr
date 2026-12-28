-- Lune-Test: führt den echten Server- und Client-Code gegen eine kleine Nachbildung der Roblox-Engine aus.
-- Prüft Spiellogik und API-Namen, aber KEINE Physik. Aufruf nach bauen.sh: lune run werkzeuge/test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox: any = require("@lune/roblox")
local luau = require("@lune/luau")
local task = require("@lune/task")
-- Zusätze: "handy" für die Touch-Ansicht, "jobs" oder "rest" für nur einen Teil (laufen auch gleichzeitig)
local HANDY = table.find(process.args, "handy") ~= nil
local NUR_JOBS, NUR_REST = table.find(process.args, "jobs") ~= nil, table.find(process.args, "rest") ~= nil

local place = roblox.deserializePlace(fs.readFile("Wackelhausen.rbxl"))
local workspace = place:GetService("Workspace")

---------------------------------------------------------------- Signale und Zusatzfelder je Instanz
-- Lune liefert für dieselbe Instanz verschiedene Lua-Werte; hier wird vereinheitlicht.
local bekannt, felder = {}, {}
local function eins(inst)
	local nr = inst:GetAttribute("TestNr")
	if not nr then
		table.insert(bekannt, inst)
		table.insert(felder, {})
		nr = #bekannt
		inst:SetAttribute("TestNr", nr)
	end
	return bekannt[nr], felder[nr]
end
local function signal()
	local s: any = { f = {} }
	function s:Connect(fn)
		local v = { an = true }
		s.f[v] = fn
		function v:Disconnect() s.f[v] = nil end
		return v
	end
	s.Once = s.Connect
	function s:Fire(...)
		for _, fn in table.clone(s.f) do task.spawn(fn, ...) end
	end
	function s:Wait() task.wait(0.01) end
	return s
end
local function sig(inst, name)
	local _, f = eins(inst)
	f[name] = f[name] or signal()
	return f[name]
end
local function ereignis(klasse, name)
	roblox.implementProperty(klasse, name, function(i) return sig(i, name) end)
end
-- Eingebaute Felder lassen sich in Lune nicht ersetzen. Sie heißen im Test deshalb T_Name,
-- und der Lader schreibt die Zugriffe im geprüften Code entsprechend um.
local ERSETZT = { "SeatPart", "Sit", "FloorMaterial", "Occupant", "ThrottleFloat", "SteerFloat", "Transform", "AssemblyLinearVelocity", "AssemblyAngularVelocity", "AbsoluteSize", "AbsolutePosition" }
local function feld(klasse, name, standard)
	roblox.implementProperty(klasse, if table.find(ERSETZT, name) then "T_" .. name else name, function(i)
		local _, f = eins(i)
		if f[name] == nil then return if type(standard) == "function" then standard(i) else standard end
		return f[name]
	end, function(i, w)
		local _, f = eins(i)
		f[name] = w
		if f["~" .. name] then task.defer(function() f["~" .. name]:Fire() end) end
	end)
end
ereignis("BasePart", "Touched")
ereignis("ProximityPrompt", "Triggered")
ereignis("Humanoid", "Died")
ereignis("Humanoid", "StateChanged")
ereignis("BindableEvent", "Event")
ereignis("RemoteEvent", "OnServerEvent")
ereignis("RemoteEvent", "OnClientEvent")
feld("Frame", "AbsolutePosition", roblox.Vector2.new(100, 50))
ereignis("Frame", "InputBegan")
ereignis("GuiButton", "Activated")
ereignis("TextButton", "Activated")
roblox.implementMethod("BindableEvent", "Fire", function(i, ...) sig(i, "Event"):Fire(...) end)
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(i, n) return sig(i, "~" .. n) end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function(i, n) return sig(i, "@" .. n) end)
roblox.implementMethod("Instance", "WaitForChild", function(i, n) return i:FindFirstChild(n) or error("fehlt: " .. n) end)
feld("Humanoid", "SeatPart", nil)
feld("Humanoid", "Sit", false)
feld("Humanoid", "FloorMaterial", roblox.Enum.Material.Grass)
feld("Humanoid", "MoveDirection", roblox.Vector3.zero)
for _, k in { "VehicleSeat", "Seat" } do
	feld(k, "Occupant", nil)
	roblox.implementMethod(k, "Sit", function(s, h)
		s.T_Occupant = h
		h.T_SeatPart = eins(s)
	end)
end
feld("ScreenGui", "AbsoluteSize", if HANDY then roblox.Vector2.new(740, 340) else roblox.Vector2.new(1280, 720))
feld("VehicleSeat", "ThrottleFloat", 0)
feld("VehicleSeat", "SteerFloat", 0)
feld("Motor6D", "Transform", roblox.CFrame.identity)
feld("BasePart", "AssemblyLinearVelocity", roblox.Vector3.zero)
feld("BasePart", "AssemblyAngularVelocity", roblox.Vector3.zero)
for _, n in { "SetNetworkOwner", "SetNetworkOwnershipAuto" } do
	roblox.implementMethod("BasePart", n, function() end)
end
roblox.implementMethod("Model", "PivotTo", function(m, cf)
	local alt = m.PrimaryPart.CFrame:Inverse()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then d.CFrame = cf * (alt * d.CFrame) end
	end
end)
roblox.implementMethod("Humanoid", "ChangeState", function() end)
roblox.implementMethod("Humanoid", "SetStateEnabled", function() end)
roblox.implementMethod("Sound", "Play", function() end)
roblox.implementMethod("Terrain", "FillBlock", function() end)
local platzVoll = false
roblox.implementMethod("Workspace", "GetPartBoundsInBox", function() return if platzVoll then { { CanCollide = true } } else {} end)
roblox.implementMethod("Workspace", "Raycast", function(_, von, weg)
	-- Ebener Boden auf Höhe 0
	local t = if weg.Y < 0 then -von.Y / weg.Y else 2
	return if t >= 0 and t <= 1 then { Normal = roblox.Vector3.yAxis, CFrame = { Position = von + weg * t } } else nil
end)
roblox.implementMethod("Workspace", "GetServerTimeNow", function() return os.clock() end)

---------------------------------------------------------------- Dienste und Spieler
local ich = roblox.Instance.new("Player")
ich.Name = "Testi"
ich.UserId = 42
ich.DisplayName = "Testi"
feld("Player", "Character", nil)
ereignis("Player", "CharacterAdded")
local pg = roblox.Instance.new("Folder")
pg.Name = "PlayerGui"
pg.Parent = ich
eins(ich)

local starter
roblox.implementMethod("Player", "LoadCharacterAsync", function(p)
	starter = starter or place:GetService("StarterPlayer"):FindFirstChild("StarterCharacter")
	local c = starter:Clone()
	c.Name = p.Name
	for _, d in c:GetDescendants() do d:SetAttribute("TestNr", nil) end
	c:SetAttribute("TestNr", nil)
	c.PrimaryPart = c:FindFirstChild("HumanoidRootPart")
	c:FindFirstChild("Humanoid").Health = 100
	c.Parent = workspace
	p.Character = eins(c)
	sig(p, "CharacterAdded"):Fire(p.Character)
end)

local Spieler: any = { PlayerAdded = signal(), PlayerRemoving = signal(), LocalPlayer = ich }
local anwesend = {}
function Spieler:GetPlayers() return anwesend end
function Spieler:GetPlayerFromCharacter(c)
	for _, s in anwesend do
		if s.Character == c then return s end
	end
	return nil
end
local gespeichert = {}
local stadtTags
local tasten: any = {}
local imStudio, hatPass, kaufFenster = false, {}, nil
local dienste: any = {
	Players = Spieler,
	RunService = { Stepped = signal(), Heartbeat = signal(), IsStudio = function() return imStudio end },
	MarketplaceService = {
		PromptGamePassPurchaseFinished = signal(),
		UserOwnsGamePassAsync = function(_, _, pass) return hatPass[pass] == true end,
		PromptGamePassPurchase = function(_, _, pass) kaufFenster = pass end,
	},
	CollectionService = {
		GetTagged = function(_, tag)
			local r = {}
			-- Die Stadt ändert sich nicht, also nur einmal durchsuchen
			if not stadtTags then
				stadtTags = {}
				for _, d in workspace.Stadt:GetDescendants() do
					for _, t in d:GetTags() do
						stadtTags[t] = stadtTags[t] or {}
						table.insert(stadtTags[t], (eins(d)))
					end
				end
			end
			for _, d in stadtTags[tag] or {} do table.insert(r, d) end
			for _, kind in workspace:GetChildren() do
				if kind.Name ~= "Stadt" then
					if kind:HasTag(tag) then table.insert(r, (eins(kind))) end
					for _, d in kind:GetDescendants() do
						if d:HasTag(tag) then table.insert(r, (eins(d))) end
					end
				end
			end
			return r
		end,
		HasTag = function(_, i, t) return i:HasTag(t) end,
		GetInstanceRemovedSignal = function() return signal() end,
	},
	PhysicsService = { RegisterCollisionGroup = function() end, CollisionGroupSetCollidable = function() end },
	DataStoreService = { GetDataStore = function() return {
		GetAsync = function(_, k) return gespeichert[k] end,
		SetAsync = function(_, k, w) gespeichert[k] = w end,
	} end },
	UserInputService = { TouchEnabled = HANDY, KeyboardEnabled = not HANDY, InputBegan = signal(), LastInputTypeChanged = signal(), InputChanged = signal(), InputEnded = signal() },
	ContextActionService = { BindAction = function(_, name, fn) tasten[name] = fn end, BindActionAtPriority = function(_, name, fn) tasten[name] = fn end, UnbindAction = function(_, name) tasten[name] = nil end, SetTitle = function() end },
	GuiService = { TopbarInset = { Min = roblox.Vector2.new(110, 0), Max = roblox.Vector2.new(1000, 58) }, GetPropertyChangedSignal = function() return signal() end },
	TweenService = { Create = function() return { Play = function() end, Completed = signal() } end },
}
local spiel = { CreatorId = 42, CreatorType = roblox.Enum.CreatorType.User, BindToClose = function() end, GetService = function(_, n) return dienste[n] or place:GetService(n) end }

local nachrichten = {}
roblox.implementMethod("RemoteEvent", "FireClient", function(r, an, art, daten)
	if an ~= ich then return end -- nur der erste Spieler hat hier ein Gerät
	table.insert(nachrichten, { art = art, daten = daten })
	sig(r, "OnClientEvent"):Fire(art, daten)
end)
roblox.implementMethod("RemoteEvent", "FireServer", function(r, ...) sig(r, "OnServerEvent"):Fire(ich, ...) end)

---------------------------------------------------------------- Module laden
local fertig = {}
-- Lune berechnet BasePart.Position nicht aus CFrame, deshalb wird der Zugriff umgeschrieben
local function ohnePosition(quelle)
	quelle = string.gsub(quelle, "([%w_]+)%.Position = ([^\n]+)", function(ding, wert)
		-- Oberfläche (UDim2) bleibt, wie sie ist
		return if string.find(wert, "^UDim2") or string.find(wert, "^aufKarte") then `{ding}.UIPOS = {wert}` else `{ding}.CFrame = CFrame.new({wert})`
	end)
	for _, name in ERSETZT do
		quelle = string.gsub(quelle, "%." .. name .. "%f[^%w_]", ".T_" .. name)
	end
	quelle = string.gsub(quelle, "([%w_%)]+)%.Position%f[^%w_]", function(davor)
		if davor == "CFrame" or davor == "cf" then return nil end
		return davor .. ".CFrame.Position"
	end)
	return (string.gsub(quelle, "%.UIPOS", ".Position"))
end
local function lade(skript)
	local pfad = skript:GetFullName()
	if fertig[pfad] == nil then
		local u: any = {}
		for k, v in roblox do u[k] = v end
		u.Random = { new = function()
			return { NextInteger = function(_, a, b) return math.random(a, b) end, NextNumber = function(_, a, b) return a + math.random() * (b - a) end }
		end }
		for _, n in { "RaycastParams", "OverlapParams", "TweenInfo" } do
			u[n] = { new = function() return {} end }
		end
		u.CFrame = table.clone(roblox.CFrame)
		u.CFrame.lookAlong = function(ort, richtung) return roblox.CFrame.lookAt(ort, ort + richtung) end
		u.game, u.workspace, u.script, u.task, u.require = spiel, workspace, skript, task, lade
		u.typeof = roblox.typeof or typeof
		u.warn = function(...) print("WARN", ...) end
		local r = luau.load(ohnePosition(skript.Source), { debugName = pfad, environment = u })()
		fertig[pfad] = if r == nil then true else r
	end
	return fertig[pfad]
end
-- script.Parent.X als Feldzugriff kann Lune bei Kindern schon

local fehler = 0
local function pruefe(name, ok, info)
	print((if ok then "ok    " else "FEHLER") .. "  " .. name, if ok then "" else info)
	if not ok then fehler += 1 end
end

local lief, grund = pcall(function()
local server = place:GetService("ServerScriptService").Server
local client = place:GetService("StarterPlayer").StarterPlayerScripts.Client
lade(server.Main)
ich.Parent = place:GetService("Players")
anwesend = { ich }
Spieler.PlayerAdded:Fire(ich)
task.wait(0.1)
lade(client.Main)
task.wait(0.1)

local Daten, Greifen, Fuhrpark = lade(server.Daten), lade(server.Greifen), lade(server.Fuhrpark)
local p = Daten.hole(ich)
local V = roblox.Vector3
local function geh(pos) ich.Character:PivotTo(roblox.CFrame.new(pos)) end
local function sende(...)
	task.wait(0.1)
	sig(place:GetService("ReplicatedStorage").Aktion, "OnServerEvent"):Fire(ich, ...)
	task.wait(0.02)
end
local function drueck(aktion)
	for _, d in workspace.Stadt:GetDescendants() do
		if d.ClassName == "ProximityPrompt" and d:GetAttribute("Aktion") == aktion then
			sig(d, "Triggered"):Fire(ich)
			return
		end
	end
	error("kein Knopf " .. aktion)
end
local function auftrag()
	for i = #nachrichten, 1, -1 do
		if nachrichten[i].art == "Auftrag" then return nachrichten[i].daten end
	end
	return nil
end
local function takt() task.wait(0.3) end
local function bilder(n)
	for _ = 1, n do
		dienste.RunService.Stepped:Fire(os.clock(), 1 / 60)
		dienste.RunService.Heartbeat:Fire(1 / 60)
	end
end

pruefe("Spieler hat Startgeld", p and p.geld == 50, p and p.geld)
pruefe("Spieler steht im Park", (ich.Character.PrimaryPart.CFrame.Position - V.new(-80, 4, -42)).Magnitude < 8)
pruefe("Spielfigur vollständig", ich.Character:FindFirstChild("Humanoid") ~= nil)
bilder(20)
local arm = ich.Character:FindFirstChild("ArmL", true)
pruefe("Animator bewegt die Figur", ich.Character.Koerper.ArmL.T_Transform ~= roblox.CFrame.identity, arm)

---------------------------------------------------------------- Tastenleiste
local handy = HANDY
local oberflaeche = pg:FindFirstChild("Wackelhausen")
local leiste = oberflaeche:FindFirstChild("Tastenleiste")
local zahl, fenster = 0, nil
for _, d in leiste:GetChildren() do
	if d.ClassName == "TextButton" then zahl += 1 end
end
for _, d in oberflaeche:GetChildren() do
	if d:FindFirstChildOfClass("ScrollingFrame") then fenster = d end
end
pruefe("Alle Tasten in der Leiste", zahl == (if handy then 8 else 10), zahl)
local breite = leiste.Size.X.Offset * leiste:FindFirstChildOfClass("UIScale").Scale
pruefe("Leiste passt auf den Bildschirm", breite <= (if handy then 740 - 200 else 1280), breite)
local function taste(name) tasten[name](name, roblox.Enum.UserInputState.Begin) end
taste("TasteFahrzeuge")
pruefe("Taste 1 öffnet Fahrzeuge", fenster.Visible == true)
taste("TasteFahrzeuge")
pruefe("Taste 1 schließt wieder", fenster.Visible == false)
sig(leiste:FindFirstChild("Hilfe"), "Activated"):Fire()
pruefe("Klick auf Hilfe öffnet Hilfe", fenster.Visible == true)
taste("TasteHilfe")

---------------------------------------------------------------- Welt
do
	local jobs, orte, enten = 0, 0, 0
	for _, d in workspace.Stadt:GetDescendants() do
		if d.ClassName == "ProximityPrompt" and string.find(d:GetAttribute("Aktion"), "^job:") then jobs += 1 end
		if d:HasTag("Ente") then enten += 1 end
	end
	for _, d in oberflaeche.GrosseKarte.Flaeche.Zeichen:GetChildren() do
		if d.Name == "Ort" then orte += 1 end
	end
	-- Die Stadt reicht bis 174, dahinter beginnen die Landstraßen
	local tief, hoch = math.huge, -math.huge
	for _, d in workspace.Stadt:GetDescendants() do
		local o = d:IsA("BasePart") and d.CFrame.Position
		if o and math.max(math.abs(o.X), math.abs(o.Z)) < 174 and (d.Name == "Strasse" or d.Name == "Gehweg" or d.Name == "Grundstueck" or d.Name == "Wiese") then
			local oben = d.CFrame.Position.Y + (if math.abs(d.CFrame.RightVector.Y) > 0.9 then d.Size.X else d.Size.Y) / 2
			tief, hoch = math.min(tief, oben), math.max(hoch, oben)
		end
	end
	pruefe("Innenstadt ist eben", hoch - tief < 0.2, hoch - tief)
	local steil, hoechste = 0, 0
	for _, d in workspace.Stadt.Ueberland:GetChildren() do
		if d.Name == "Strasse" then
			steil = math.max(steil, math.abs(d.CFrame.LookVector.Y))
			hoechste = math.max(hoechste, d.CFrame.Position.Y)
		end
	end
	-- Wo sich zwei Straßen überdecken, darf keine Kante stehen
	local kante, stuecke = 0, {}
	for _, d in workspace.Stadt.Ueberland:GetChildren() do
		if d.Name == "Strasse" then table.insert(stuecke, { cf = d.CFrame, g = d.Size, p = d.CFrame.Position }) end
	end
	for _, a in stuecke do
		local ende = (a.cf * roblox.CFrame.new(0, a.g.Y / 2, a.g.Z / 2)).Position
		for _, b in stuecke do
			if a ~= b and (a.p - b.p).Magnitude < 40 then
				local q = (b.cf:Inverse() * roblox.CFrame.new(ende)).Position
				if math.abs(q.X) < b.g.X / 2 and math.abs(q.Z) < b.g.Z / 2 then kante = math.max(kante, math.abs(q.Y - b.g.Y / 2)) end
			end
		end
	end
	-- Quer über jede Landstraße laufen, vom Gras über Gehweg und Fahrbahn bis wieder ins Gras:
	-- Der Boden darf nirgends springen und auf der Fahrbahn muss immer Asphalt oben liegen
	local raster = {}
	for _, ordner in { workspace.Stadt.Ueberland, workspace.Stadt.Gelaende, workspace.Stadt.Strassen } do
		for _, d in ordner:GetChildren() do
			local keil = d.ClassName == "WedgePart"
			local rund = d.Name == "Kurve" or d.Name == "Fusswegkurve"
			if (keil or rund or d.Name == "Strasse" or d.Name == "Fussweg" or d.Name == "Gehweg") and d.Transparency < 1 then
				local cf, g = d.CFrame, d.Size
				local p = cf.Position
				local n = if keil or rund then cf.RightVector else cf.UpVector
				local h = (if keil or rund then g.X else g.Y) / 2 * (if n.Y > 0 then 1 else -1)
				local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
				local e = {
					art = if keil then 1 elseif rund then 2 else 0, name = d.Name, x = p.X, y = p.Y, z = p.Z,
					ox = p.X + n.X * h, oy = p.Y + n.Y * h, oz = p.Z + n.Z * h, nx = n.X / n.Y, nz = n.Z / n.Y,
					sx = g.X / 2, sy = g.Y / 2, sz = g.Z / 2, r = { r.X, r.Y, r.Z }, u = { u.X, u.Y, u.Z }, l = { l.X, l.Y, l.Z },
				}
				local wx = math.abs(r.X) * e.sx + math.abs(u.X) * e.sy + math.abs(l.X) * e.sz
				local wz = math.abs(r.Z) * e.sx + math.abs(u.Z) * e.sy + math.abs(l.Z) * e.sz
				for a = math.floor((p.X - wx) / 15), math.floor((p.X + wx) / 15) do
					for b = math.floor((p.Z - wz) / 15), math.floor((p.Z + wz) / 15) do
						local k = a * 10000 + b
						raster[k] = raster[k] or {}
						table.insert(raster[k], e)
					end
				end
			end
		end
	end
	function bodenBei(x, z) -- global, der Bot-Test braucht das auch
		local best, name = 0, "Wiese"
		for _, e in raster[math.floor(x / 15) * 10000 + math.floor(z / 15)] or {} do
			local y = e.oy - e.nx * (x - e.ox) - e.nz * (z - e.oz)
			if y > best then
				local a, b, c = x - e.x, y - e.y, z - e.z
				local u = a * e.u[1] + b * e.u[2] + c * e.u[3]
				local l = -(a * e.l[1] + b * e.l[2] + c * e.l[3])
				local drauf
				if e.art == 2 then
					drauf = u * u + l * l < e.sy * e.sy
				elseif e.art == 1 then
					drauf = math.abs(u) <= e.sy + 0.003 and math.abs(l) <= e.sz + 0.003 and u / e.sy <= l / e.sz + 0.0005
				else
					drauf = math.abs(a * e.r[1] + b * e.r[2] + c * e.r[3]) <= e.sx and math.abs(l) <= e.sz
				end
				if drauf then best, name = y, e.name end
			end
		end
		return best, name
	end
	local ortWiese = ""
	local schritte, stufen, hoechsteStufe, ortStufe, ohneAsphalt, gehweg = 0, 0, 0, "", 0, 0
	for _, st in stuecke do
		local r, l = st.cf.RightVector, st.cf.LookVector
		for _, v in { -0.4, 0, 0.4 } do
			local x0, z0 = st.p.X + l.X * v * st.g.Z, st.p.Z + l.Z * v * st.g.Z
			local davor, davorName
			for u = -30, 30, 0.25 do
				local x, z = x0 + r.X * u, z0 + r.Z * u
				local y, name = bodenBei(x, z)
				if davor then
					schritte += 1
					local stufe = math.abs(y - davor)
					-- Echte Kante oder nur steil? Immer die Hälfte mit dem größeren Sprung nehmen
					if stufe > 0.12 then
						local u1, u2, y1, y2 = u - 0.25, u, davor, y
						for _ = 1, 6 do
							local um = (u1 + u2) / 2
							local ym = bodenBei(x0 + r.X * um, z0 + r.Z * um)
							if math.abs(ym - y1) > math.abs(y2 - ym) then u2, y2 = um, ym else u1, y1 = um, ym end
						end
						stufe = math.abs(y2 - y1)
						if stufe > 0.15 then ortWiese ..= ` {math.round(x)}/{math.round(z)}:{davorName}-{name}` end
					end
					if stufe > 0.15 then stufen += 1 end
					-- Zwischen Straße und Straße oder Gehweg zählt jede Kante
					if stufe > hoechsteStufe and name ~= "Huegel" and name ~= "Boeschung" and davorName ~= "Huegel" and davorName ~= "Boeschung" then
						hoechsteStufe, ortStufe = stufe, `{math.round(x)}/{math.round(z)} {davorName}-{name}`
					end
				end
				if math.abs(u) < st.g.X / 2 - 1.5 and name ~= "Strasse" and name ~= "Fahrbahn" and name ~= "Kurve" then ohneAsphalt += 1 end
				if string.find(name, "Fussweg") then gehweg += 1 end
				davor, davorName = y, name
			end
		end
	end
	pruefe("Straßen und Gehwege ohne Kanten", hoechsteStufe < 0.15, `{hoechsteStufe} bei {ortStufe}`)
	pruefe("Auch der Übergang zur Wiese ist glatt", stufen <= 5, `{stufen} von {schritte} {string.sub(ortWiese, 1, 500)}`)
	pruefe("Fahrbahn ist überall Asphalt", ohneAsphalt == 0, ohneAsphalt)
	pruefe("Alle Landstraßen haben Gehwege", gehweg > schritte * 0.05, `{gehweg} von {schritte}`)
	-- Hügel dürfen weder Strand noch Meer zudecken
	local ueber = 0
	for _, d in workspace.Stadt.Gelaende:GetChildren() do
		local o, land = d.CFrame.Position, false
		for _, w in workspace.Stadt.Insel:GetChildren() do
			if w.Name == "Wiese" and (V.new(o.X, 0, o.Z) - V.new(w.CFrame.Position.X, 0, w.CFrame.Position.Z)).Magnitude < w.Size.Y / 2 then land = true end
		end
		if not land then ueber += 1 end
	end
	pruefe("Hügel liegen nur auf der Wiese", ueber == 0, ueber)
	pruefe("Kreuzungen haben keine Kanten", kante < 0.45, kante)
	pruefe("Straßen gehen über Hügel", hoechste > 10, hoechste)
	pruefe("Keine Straße ist zu steil", steil < 0.22, steil)
	-- Unter jeder Straße und jedem Haus muss Wiese sein, kein Strand oder Wasser
	local wiesen, luft = {}, 0
	for _, d in workspace.Stadt.Insel:GetChildren() do
		if d.Name == "Wiese" then table.insert(wiesen, { p = d.CFrame.Position, r = d.Size.Y / 2 }) end
	end
	for _, d in workspace.Stadt:GetDescendants() do
		if d.Name == "Strasse" or d.Name == "Sockel" then
			local ort, trocken = d.CFrame.Position, false
			for _, w in wiesen do
				if (V.new(ort.X, 0, ort.Z) - V.new(w.p.X, 0, w.p.Z)).Magnitude < w.r - 6 then trocken = true end
			end
			if not trocken then luft += 1 end
		end
	end
	pruefe("Straßen und Häuser stehen auf Land", luft == 0, luft)
	pruefe("14 Jobs in der Welt", jobs == 14, jobs)
	pruefe("Alle Orte auf der Karte", orte == jobs + 2 + 6 + 1 + 2, orte)
	pruefe("25 Enten", enten == 25, enten)
end

---------------------------------------------------------------- Karte
local klein, gross = oberflaeche:FindFirstChild("KleineKarte"), oberflaeche:FindFirstChild("GrosseKarte")
pruefe("Karten gezeichnet", #klein.Flaeche.Stadt:GetDescendants() > 100 and #gross.Flaeche.Stadt:GetDescendants() > 100)
pruefe("Große Karte anfangs zu", gross.Visible == false)
taste("TasteKarte")
pruefe("M öffnet die Karte", gross.Visible == true)
geh(V.new(790, 3, -790))
-- Die Karte zeigt x von -1610 bis 2850 und z von -2230 bis 2230
local KX, KZ = (790 + 1610) / 4460, (-790 + 2230) / 4460
bilder(2)
local mx, my = klein.Flaeche.Position.X.Offset, klein.Flaeche.Position.Y.Offset
local kante, halb = klein.Flaeche.Size.X.Offset, klein.Size.X.Offset / 2
pruefe("Kleine Karte folgt der Figur", math.abs(mx + KX * kante - halb) < 1 and math.abs(my + KZ * kante - halb) < 1, mx)
pruefe("Pfeil auf der großen Karte", math.abs(gross.Flaeche.Zeichen.Ich.Position.X.Scale - KX) < 0.01)
local flaeche, rahmen = gross.Flaeche, gross.Size.X.Offset
local E = roblox.Enum.UserInputType
-- "CFrame", weil der Lader .Position umschreibt; Bildschirmpunkt relativ zur Rahmenecke (100, 50)
local function eingabe(art, x, y, rad) return { UserInputType = art, CFrame = { Position = V.new(100 + x, 50 + y, rad or 0) } } end
local function stelle(x) return (x - flaeche.Position.X.Offset) / flaeche.Size.X.Offset end
local vorZoom = stelle(80)
dienste.UserInputService.InputChanged:Fire(eingabe(E.MouseWheel, 80, 60, 1))
dienste.UserInputService.InputChanged:Fire(eingabe(E.MouseWheel, 80, 60, 1))
pruefe("Mausrad zoomt heran", math.abs(flaeche.Size.X.Offset / rahmen - 1.69) < 0.02, flaeche.Size.X.Offset)
pruefe("Punkt unter der Maus bleibt stehen", math.abs(stelle(80) - vorZoom) < 0.01, stelle(80))
local vorX = flaeche.Position.X.Offset
local maus = eingabe(E.MouseButton1, 150, 100)
sig(gross, "InputBegan"):Fire(maus)
dienste.UserInputService.InputChanged:Fire(eingabe(E.MouseMovement, 130, 100))
pruefe("Ziehen verschiebt", math.abs(flaeche.Position.X.Offset - (vorX - 20)) <= 1, flaeche.Position.X.Offset)
dienste.UserInputService.InputEnded:Fire(maus)
dienste.UserInputService.InputChanged:Fire(eingabe(E.MouseMovement, 60, 100))
pruefe("Loslassen beendet das Ziehen", math.abs(flaeche.Position.X.Offset - (vorX - 20)) <= 1)
local f1, f2 = eingabe(E.Touch, 100, 100), eingabe(E.Touch, 120, 100)
sig(gross, "InputBegan"):Fire(f1)
sig(gross, "InputBegan"):Fire(f2)
local vorGroesse = flaeche.Size.X.Offset
f2.CFrame.Position = V.new(100 + 140, 150, 0)
dienste.UserInputService.InputChanged:Fire(f2)
pruefe("Zwei Finger zoomen", math.abs(flaeche.Size.X.Offset / vorGroesse - 2) < 0.02)
dienste.UserInputService.InputEnded:Fire(f1)
dienste.UserInputService.InputEnded:Fire(f2)
sig(gross.ZuMir, "Activated"):Fire()
pruefe("Zu mir: Figur ist im Bild", flaeche.Position.X.Offset + KX * flaeche.Size.X.Offset < rahmen and flaeche.Position.X.Offset + KX * flaeche.Size.X.Offset > 0)
for _ = 1, 20 do dienste.UserInputService.InputChanged:Fire(eingabe(E.MouseWheel, 10, 10, -1)) end
pruefe("Ganz herausgezoomt passt alles", math.abs(flaeche.Size.X.Offset - rahmen) <= 1 and flaeche.Position.X.Offset == 0)
taste("TasteFahrzeuge")
pruefe("Kein Plus und Minus mehr", gross:FindFirstChild("Naeher") == nil and gross:FindFirstChild("Weiter") == nil)
pruefe("Mausrad ist wieder frei", tasten.KartenZoom == nil)
pruefe("Menü schließt die Karte", gross.Visible == false and fenster.Visible == true)
taste("TasteKarte")
pruefe("Karte schließt das Menü", gross.Visible == true and fenster.Visible == false)
taste("TasteKarte")
pruefe("M schließt die Karte", gross.Visible == false)
if not handy then
	pruefe("Leiste und kleine Karte überlappen nicht", (1280 - breite) / 2 > 16 + klein.Size.X.Offset + 8, breite)
end

if not NUR_REST then
---------------------------------------------------------------- Pizza
drueck("job:pizza")
takt()
bilder(1)
pruefe("Job-Ziel auf der Karte", klein.Flaeche.Zeichen.Ziel.Visible == true)
pruefe("Pizza in der Hand", Greifen.haelt(ich) ~= nil and ich.Character:GetAttribute("Haelt") == true)
sende("werfen")
takt()
pruefe("Geworfene Pizza: neuer Hinweis", auftrag().text:find("wieder auf") ~= nil, auftrag().text)
for _, d in workspace.Jobsachen:GetChildren() do
	if d.Name == "Pizzakarton" then geh(d.CFrame.Position + V.new(0, 1, 2)) sende("greifen", eins(d)) end
end
pruefe("Pizza wieder aufgehoben", Greifen.haelt(ich) ~= nil)
for _ = 1, 3 do
	takt()
	geh(auftrag().ziel)
	-- Die Schweißnaht rechnet hier niemand nach, also Karton von Hand mitnehmen
	Greifen.haelt(ich).CFrame = roblox.CFrame.new(auftrag().ziel)
	takt()
end
pruefe("Pizza-Schicht bezahlt und beendet", p.geld > 50 + 3 * 30 and auftrag() == nil, p.geld)
pruefe("Jobsachen aufgeräumt", #workspace.Jobsachen:GetChildren() == 0)

---------------------------------------------------------------- Neue Lieferjobs
for art, anzahl in { eis = 5, post = 4 } do
	local vorher = p.geld
	geh(if art == "eis" then V.new(-4, 3, 574) else V.new(38, 3, 215))
	drueck("job:" .. art)
	for _ = 1, anzahl do
		takt()
		geh(auftrag().ziel)
		Greifen.haelt(ich).CFrame = roblox.CFrame.new(auftrag().ziel)
		takt()
	end
	pruefe(art .. ": bezahlt und beendet", p.geld > vorher + anzahl * 22 and auftrag() == nil, p.geld - vorher)
end

---------------------------------------------------------------- Feuer und Blumen
for art, ort in { feuer = V.new(-212, 3, -38), blumen = V.new(300, 3, 34) } do
	local vorher = p.geld
	geh(ort)
	drueck("job:" .. art)
	takt()
	local start = os.clock()
	while auftrag() and os.clock() - start < 25 do
		geh(auftrag().ziel)
		task.wait(0.1)
	end
	pruefe(art .. ": alles erledigt", auftrag() == nil and p.geld >= vorher + 120, p.geld - vorher)
	pruefe(art .. ": aufgeräumt", #workspace.Jobsachen:GetChildren() == 0)
end

---------------------------------------------------------------- Angeln
do
	local vorher = p.geld
	geh(V.new(326, 3, 244))
	drueck("job:angeln")
	takt()
	pruefe("Angeln: erst zum Steg", auftrag().text:find("Angelsteg") ~= nil, auftrag().text)
	geh(auftrag().ziel)
	takt()
	pruefe("Angeln: Rute in der Hand", ich.Character:GetAttribute("Angelt") == true)
	sende("anhauen")
	pruefe("Angeln: zu früh gibt nichts", p.geld == vorher)
	local start = os.clock()
	while auftrag() and os.clock() - start < 45 do
		if auftrag().text:find("BISS") then sende("anhauen") end
		task.wait(0.05)
	end
	pruefe("Angeln: Eimer voll", auftrag() == nil and p.geld > vorher, p.geld - vorher)
	pruefe("Angeln: Rute weg", not ich.Character:GetAttribute("Angelt") and #workspace.Jobsachen:GetChildren() == 0)
end

---------------------------------------------------------------- Müll und Obst
for _, art in { "muell", "obst", "holz", "koffer" } do
	local vorher = p.geld
	drueck("job:" .. art)
	takt()
	local anzahl = #workspace.Jobsachen:GetChildren()
	local ziel
	for _, d in workspace.Stadt:GetDescendants() do
		if d:HasTag("Ablage") and d.Name == art then ziel = d.CFrame.Position end
	end
	local erstes = eins(workspace.Jobsachen:GetChildren()[1])
	geh(erstes.CFrame.Position)
	sende("greifen", erstes)
	takt()
	pruefe(art .. ": Zielmarke zeigt auf Ablage", (auftrag().ziel - ziel).Magnitude < 0.1)
	for _, d in workspace.Jobsachen:GetChildren() do d.CFrame = roblox.CFrame.new(ziel) end
	takt()
	pruefe(art .. ": alles bezahlt", p.geld > vorher + anzahl * 5 and auftrag() == nil, p.geld - vorher)
	pruefe(art .. ": Hände frei", Greifen.haelt(ich) == nil and not ich.Character:GetAttribute("Haelt"))
end

end
if not NUR_JOBS then
---------------------------------------------------------------- Verkehr, Klauen, Garagen, Grenze
do
	local Verkehr, Config = lade(server.Verkehr), lade(place:GetService("ReplicatedStorage").Gemeinsam.Config)
	pruefe("Bot-Autos fahren", #Verkehr.wagen == Config.Verkehr.anzahl, #Verkehr.wagen)
	local sackgassen = 0
	for _, k in Verkehr.netz do
		if #k.nachbarn < 2 then sackgassen += 1 end
	end
	pruefe("Straßennetz ohne Sackgassen", sackgassen == 0 and #Verkehr.netz > 300, `{sackgassen} von {#Verkehr.netz}`)
	-- Ist das ganze Netz zusammenhängend?
	local besucht, offen, zahl = { [1] = true }, { 1 }, 0
	while #offen > 0 do
		local i = table.remove(offen)
		zahl += 1
		for _, k in Verkehr.netz[i].nachbarn do
			if not besucht[k] then besucht[k] = true table.insert(offen, k) end
		end
	end
	pruefe("Jede Straße ist erreichbar", zahl > 600, zahl)
	-- Die Winterinsel hat ihren eigenen Rundweg, Bots fahren nicht über die Klappbrücke
	local drueben, falsch = 0, 0
	for i, k in Verkehr.netz do
		if k.pos.X > 1500 then drueben += 1 end
		if (k.pos.X > 1500) == (besucht[i] == true) then falsch += 1 end
	end
	pruefe("Rundweg auf der Winterinsel", drueben > 60 and falsch == 0, `{drueben}/{falsch}`)

	-- Fünf Minuten fahren lassen und nachmessen, ob alle auf dem Asphalt bleiben
	geh(V.new(0, 3, 0))
	local daneben, gemessen, strecke, ortDaneben = 0, 0, 0, ""
	local wagen = Verkehr.wagen
	for bild = 1, 3000 do
		local davor = wagen[1].pos
		dienste.RunService.Heartbeat:Fire(0.1)
		strecke += (wagen[1].pos - davor).Magnitude
		if bild % 60 == 0 then
			for _, w in wagen do
				-- Beide Seiten des Autos
				for _, s in { -1, 1 } do
					local q = w.pos + V.new(-w.richtung.Z, 0, w.richtung.X) * s * (w.chassis.Size.X / 2)
					local drauf = false
					-- Ein halber Stud Spielraum in jede Richtung
					for _, a in { V.new(0, 0, 0), V.new(0.35, 0, 0.35), V.new(-0.35, 0, 0.35), V.new(0.35, 0, -0.35), V.new(-0.35, 0, -0.35) } do
						local _, name = bodenBei(q.X + a.X, q.Z + a.Z)
						drauf = drauf or name == "Strasse" or name == "Fahrbahn"
					end
					gemessen += 1
					if not drauf then
						daneben += 1
						ortDaneben = `{math.round(q.X)}/{math.round(q.Z)}`
					end
				end
			end
		end
	end
	pruefe("Bot-Autos bleiben auf der Straße", daneben == 0, `{daneben} von {gemessen}, zuletzt {ortDaneben}`)
	pruefe("Bot-Autos kommen voran", strecke > 3000, strecke)

	-- Vor ein Auto stellen: es hält, der Fahrer fliegt raus, das Auto gehört mir
	local w = wagen[1]
	geh(w.pos + w.richtung * 11 + V.new(0, 2.5, 0))
	Verkehr.takt(0.2)
	for _ = 1, 20 do dienste.RunService.Heartbeat:Fire(0.1) end
	pruefe("Auto hält vor dem Spieler", w.frei == false and w.tempo == 0, w.tempo)
	pruefe("Bot sitzt am Steuer", w.modell:FindFirstChild("Fahrer") ~= nil and Fuhrpark.faehrt(ich) == nil)
	sig(w.modell.Fahrersitz.ProximityPrompt, "Triggered"):Fire(ich)
	pruefe("Fahrer rausgezogen, Spieler fährt", w.modell:FindFirstChild("Fahrer") == nil and Fuhrpark.faehrt(ich) == eins(w.modell))
	pruefe("Fahrer liegt auf der Straße", workspace.Verkehr:FindFirstChild("Fahrer") ~= nil and workspace.Verkehr.Fahrer:GetAttribute("Umgefallen") == true)
	pruefe("Geklautes Auto ist frei beweglich", w.chassis:FindFirstChildOfClass("AlignPosition") == nil and not table.find(Verkehr.wagen, w))
	w.modell:PivotTo(roblox.CFrame.new(0, 3.4, 60)) -- der Testboden liegt auf Höhe 0
	eins(w.modell.Fahrersitz).T_ThrottleFloat = 1
	bilder(20)
	pruefe("Geklautes Auto fährt", w.chassis.T_AssemblyLinearVelocity.Magnitude > 5)

	-- Aufs Dach legen: nach 5 Sekunden steht es wieder
	eins(w.modell.Fahrersitz).T_ThrottleFloat = 0
	w.modell:PivotTo(roblox.CFrame.new(0, 3, 60) * roblox.CFrame.Angles(0, 0, math.pi))
	w.chassis.T_AssemblyLinearVelocity = V.zero
	local function sekunden(s)
		for _ = 1, s * 20 do
			w.chassis.T_AssemblyLinearVelocity = V.zero
			dienste.RunService.Stepped:Fire(0, 0.05)
		end
	end
	sekunden(4)
	pruefe("Auto liegt noch", w.chassis.CFrame.UpVector.Y < 0)
	sekunden(1.5)
	pruefe("Auto dreht sich nach 5 Sekunden um", w.chassis.CFrame.UpVector.Y > 0.99 and Fuhrpark.faehrt(ich) ~= nil, w.chassis.CFrame.UpVector.Y)
	eins(w.modell.Fahrersitz).T_Occupant = nil
	ich.Character.Humanoid.T_SeatPart = nil

	-- Garage
	pruefe("Garagen mit Autos", #Verkehr.garagen >= 30 and Verkehr.garagen[1].modell ~= nil, #Verkehr.garagen)
	local platz = Verkehr.garagen[1]
	local auto = platz.modell
	pruefe("Garagenauto steht still", auto.PrimaryPart.Anchored)
	sig(auto.Fahrersitz.ProximityPrompt, "Triggered"):Fire(ich)
	pruefe("Garagenauto geklaut", Fuhrpark.faehrt(ich) == eins(auto) and not auto.PrimaryPart.Anchored and platz.modell == nil)
	eins(auto.Fahrersitz).T_Occupant = nil
	ich.Character.Humanoid.T_SeatPart = nil
	task.wait(0.05)
	auto.Parent = nil
	w.modell.Parent = nil

	-- Zweiter Spieler
	local du = roblox.Instance.new("Player")
	du.Name = "Freundin"
	du.UserId = 43
	du.DisplayName = "Freundin"
	du = eins(du)
	du.Parent = place:GetService("Players")
	table.insert(anwesend, du)
	Spieler.PlayerAdded:Fire(du)
	task.wait(0.1)
	pruefe("Zweiter Spieler ist da", du.Character ~= nil and du.Character ~= ich.Character and Daten.hole(du) ~= Daten.hole(ich))
	pruefe("Spieler sind füreinander fest", du.Character.PrimaryPart.CanCollide and ich.Character.PrimaryPart.CanCollide)
	local meins, deins = Verkehr.wagen[1], Verkehr.wagen[2]
	sig(meins.modell.Fahrersitz.ProximityPrompt, "Triggered"):Fire(ich)
	sig(deins.modell.Fahrersitz.ProximityPrompt, "Triggered"):Fire(du)
	pruefe("Beide fahren ihr eigenes Auto", Fuhrpark.faehrt(ich) == eins(meins.modell) and Fuhrpark.faehrt(du) == eins(deins.modell))
	sig(deins.modell.Fahrersitz.ProximityPrompt, "Triggered"):Fire(ich)
	pruefe("Besetztes Auto bleibt besetzt", Fuhrpark.faehrt(du) == eins(deins.modell))
	table.remove(anwesend, 2)
	Spieler.PlayerRemoving:Fire(du)
	du.Character.Parent = nil
	ich.Character.Humanoid.T_SeatPart = nil
	for _, x in { meins, deins } do eins(x.modell.Fahrersitz).T_Occupant = nil end
	task.wait(0.05)
	meins.modell.Parent = nil
	deins.modell.Parent = nil

	task.wait(0.4)
	-- Bewohner sind fest
	local luft = 0
	for _, d in workspace.Stadt:GetDescendants() do
		if d.Name == "HumanoidRootPart" and not d.CanCollide then luft += 1 end
	end
	pruefe("Durch Bewohner kann man nicht laufen", luft == 0, luft)
	for _, m in workspace.Passanten:GetChildren() do
		if not m.PrimaryPart.CanCollide then luft += 1 end
	end
	pruefe("Durch Passanten auch nicht", luft == 0, luft)

	-- Unsichtbare Grenze: rundherum dicht, aber die Brücke bleibt offen
	local waende, kreise, loecher = {}, {}, 0
	for _, d in workspace.Stadt.Insel:GetChildren() do
		if d.Name == "Grenze" then table.insert(waende, { cf = d.CFrame:Inverse(), g = d.Size }) end
		if d.Name == "Ufer" then table.insert(kreise, { p = d.CFrame.Position, r = d.Size.Y / 2 + 30 }) end
	end
	local function wandBei(x, z, rand)
		for _, w in waende do
			local o = w.cf * V.new(x, 90, z)
			if math.abs(o.X) < w.g.X / 2 + rand and math.abs(o.Z) < w.g.Z / 2 + rand then return true end
		end
		return false
	end
	for i, k in kreise do
		for grad = 0, 359.8, 0.2 do
			local x, z = k.p.X + math.cos(math.rad(grad)) * k.r, k.p.Z + math.sin(math.rad(grad)) * k.r
			local innen = false
			for j, a in kreise do
				if j ~= i and (V.new(x, 0, z) - V.new(a.p.X, 0, a.p.Z)).Magnitude < a.r then innen = true end
			end
			if math.abs(z - 150) < 26 and x > 1318 and x < 1652 then innen = true end -- Klappbrücke, siehe unten
			if not innen and not wandBei(x, z, 0.7) then loecher += 1 end
		end
	end
	pruefe("Grenze ist dicht", loecher == 0 and #waende > 100, loecher)
	local zu = 0
	for t = 0, 1, 0.01 do
		if wandBei(-1105 + (-1322 + 1105) * t, 657 + (719 - 657) * t, 9) then zu += 1 end
	end
	pruefe("Brücke ist offen", zu == 0, zu)
end

---------------------------------------------------------------- Fliegen zwischen den Inseln und Ziplines
do
	-- Von der Stadt aus in Flughöhe alles fluten: Die Winterinsel muss erreichbar sein, das offene Meer nicht
	for _, y in { 5, 190 } do
		local dicht = {}
		for _, d in workspace.Stadt.Insel:GetChildren() do
			local cf = d.CFrame
			if d.Name == "Grenze" and math.abs(cf.Position.Y - y) < d.Size.Y / 2 then
				for a = -d.Size.X / 2, d.Size.X / 2, 2 do
					for b = -d.Size.Z / 2, d.Size.Z / 2, 2 do
						local q = (cf * roblox.CFrame.new(a, 0, b)).Position
						dicht[math.floor(q.X / 8) * 10000 + math.floor(q.Z / 8)] = true
					end
				end
			end
		end
		local offen, besucht, raus, drueben = { { 0, 0 } }, { [0] = true }, false, false
		while #offen > 0 and not raus do
			local k = table.remove(offen)
			if math.abs(k[1]) > 400 or math.abs(k[2]) > 250 then raus = true end
			if k[1] == 280 and k[2] == 0 then drueben = true end
			for _, n in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local a, b = k[1] + n[1], k[2] + n[2]
				local nr = a * 10000 + b
				if not besucht[nr] and not dicht[nr] then
					besucht[nr] = true
					table.insert(offen, { a, b })
				end
			end
		end
		pruefe(`Schlitten kommt auf Höhe {y} zur Winterinsel, aber nicht aufs offene Meer`, drueben and not raus, `{drueben} {raus}`)
	end

	local wurzel = ich.Character.PrimaryPart
	for nr, ziel in { V.new(126, 59.7, -127), V.new(46, 17.7, -61) } do
		local start
		for _, d in workspace.Stadt.Zipline:GetDescendants() do
			if d.ClassName == "ProximityPrompt" and d:GetAttribute("Aktion") == "zipline:" .. nr then start = d.Parent end
		end
		-- Das Seil muss über allem hängen: Boden, Häuser, Bäume
		local von, nach, stoesst = start:GetAttribute("Von"), start:GetAttribute("Nach"), ""
		local r = (nach - von).Unit
		for _, d in workspace.Stadt:GetDescendants() do
			if d:IsA("BasePart") and d.CanCollide and d.Name ~= "Grenze" and d.Parent.Name ~= "Zipline" then
				local p = d.CFrame.Position
				local t = (p - von):Dot(r)
				local radius = d.Size.Magnitude / 2
				if (p - (von + r * math.clamp(t, 0, (nach - von).Magnitude))).Magnitude < radius + 6 then
					local cf = d.CFrame:Inverse()
					for w = math.max(8, t - radius - 6), math.min((nach - von).Magnitude - 8, t + radius + 6), 1 do
						for _, h in { 0.8, 3, 5.5 } do
							local q = cf * (von + r * w + V.new(0, h, 0))
							if math.abs(q.X) < d.Size.X / 2 + 1 and math.abs(q.Y) < d.Size.Y / 2 + 0.3 and math.abs(q.Z) < d.Size.Z / 2 + 1 then stoesst = `{d.Parent.Name}/{d.Name} bei {w}` end
						end
					end
				end
			end
		end
		pruefe(`Zipline {nr} hat freie Bahn`, stoesst == "", stoesst)
		geh(von + V.new(0, 2.6, 0))
		drueck("zipline:" .. nr)
		task.wait(0.05)
		pruefe(`Zipline {nr}: Figur hängt am Seil`, ich.Character.Humanoid.PlatformStand == true and tasten.ZiplineLos ~= nil)
		local bildzahl = 0
		while tasten.ZiplineLos and bildzahl < 4000 do
			dienste.RunService.Stepped:Fire(os.clock(), 1 / 20)
			bildzahl += 1
		end
		print("      Fahrzeit", bildzahl / 20, "Sekunden")
		pruefe(`Zipline {nr} kommt auf dem Haus an`, (wurzel.CFrame.Position - ziel).Magnitude < 0.5 and ich.Character.Humanoid.PlatformStand == false, wurzel.CFrame.Position)
	end
	drueck("zipline:2")
	task.wait(0.05)
	bilder(20)
	tasten.ZiplineLos("ZiplineLos", roblox.Enum.UserInputState.Begin)
	pruefe("Springen lässt los", tasten.ZiplineLos == nil and ich.Character.Humanoid.PlatformStand == false)
end

---------------------------------------------------------------- Klappbrücke
do
	local o = workspace.Stadt.Klappbruecke
	local cfg = lade(place:GetService("ReplicatedStorage").Gemeinsam.Config).Bruecke
	local alt = table.clone(cfg)
	local fluegel, schranken, schiff = {}, 0, nil
	for _, d in o:GetChildren() do
		if d.Name == "Fluegel" and d.Size.Y == 2 then table.insert(fluegel, d) end
		if d.Name == "Sperre" or string.find(d.Name, "Schranke") then schranken += 1 end
		if d.Name == "Schiff" and d.Size.Z == 34 then schiff = d end
	end
	-- An den Seiten kommt niemand vorbei, auch nicht im Wasser
	local waende, luecken = {}, 0
	for _, d in workspace.Stadt.Insel:GetChildren() do
		if d.Name == "Grenze" and d.CFrame.Position.X > 1250 and d.CFrame.Position.X < 1700 then table.insert(waende, { cf = d.CFrame:Inverse(), g = d.Size }) end
	end
	local function wand(x, y, z)
		for _, w in waende do
			local q = w.cf * V.new(x, y, z)
			if math.abs(q.X) < w.g.X / 2 + 0.5 and math.abs(q.Y) < w.g.Y / 2 and math.abs(q.Z) < w.g.Z / 2 + 0.5 then return true end
		end
		return false
	end
	for x = 1431, 1539 do
		for _, y in { -30, -10, -3 } do
			if not wand(x, y, 124) or not wand(x, y, 176) then luecken += 1 end
		end
	end
	for z = 124, 176 do
		if not wand(1484, -6, z) then luecken += 1 end
	end
	for _, x in { 1430, 1540 } do
		for z = 90, 124 do
			if not wand(x, -5, z) or not wand(x, -5, 300 - z) then luecken += 1 end
		end
	end
	pruefe("Neben und unter der Klappbrücke ist zu", luecken == 0, luecken)
	pruefe("Schranken und Sperren sind weg", schranken == 0, schranken)
	pruefe("Brücke ist am Anfang unten", o:GetAttribute("Zustand") == "zu")
	bilder(1)
	local flach = (fluegel[1].CFrame.LookVector - V.new(0, 0, -1)).Magnitude + math.abs(fluegel[1].CFrame.RightVector.Y)
	pruefe("Flügel liegen flach", #fluegel == 2 and flach < 0.01, flach)
	cfg.warnung, cfg.klappen, cfg.offen = 0.3, 0.6, 0.6
	-- Wer auf der Brücke steht, hält sie auf
	geh(V.new(1484, 11.5, 150))
	o:SetAttribute("Seit", os.clock() - 10)
	drueck("bruecke:west")
	task.wait(1.2)
	pruefe("Brücke wartet, solange jemand draufsteht", o:GetAttribute("Zustand") == "warnung", o:GetAttribute("Zustand"))
	geh(V.new(1400, 9, 150))
	local hoechster, schiffWeg, vorher, gesehen = 0, 0, nil, {}
	for _ = 1, 60 do
		task.wait(0.05)
		bilder(1)
		gesehen[o:GetAttribute("Zustand")] = true
		for _, f in fluegel do hoechster = math.max(hoechster, math.abs(f.CFrame.RightVector.Y)) end
		local z = schiff.CFrame.Position.Z
		if vorher then schiffWeg += math.abs(z - vorher) end
		vorher = z
	end
	pruefe("Brücke geht hoch", hoechster > 0.9, hoechster)
	pruefe("Schiff fährt durch", schiffWeg > 600, schiffWeg)
	bilder(1)
	pruefe("Brücke geht wieder zu", gesehen.auf and gesehen.offen and gesehen.ab and o:GetAttribute("Zustand") == "zu" and math.abs(fluegel[1].CFrame.RightVector.Y) < 0.01, o:GetAttribute("Zustand"))
	for k, w in alt do cfg[k] = w end
end

---------------------------------------------------------------- Owner-Schild und Mod-Menü
do
	local Besitzer = lade(server.Besitzer)
	local cfg = lade(place:GetService("ReplicatedStorage").Gemeinsam.Config)
	local menue = pg:FindFirstChild("Modmenue")
	pruefe("Owner hat Menü und Schild", menue ~= nil and ich.Character.Head:FindFirstChild("OwnerSchild") ~= nil)
	local function klick(name)
		task.wait(0.1)
		sig(menue:FindFirstChild(name, true), "Activated"):Fire()
		task.wait(0.03)
	end
	pruefe("Menü ist anfangs zu", menue.Fenster.Visible == false)
	klick("ModKnopf")
	pruefe("Mod-Knopf öffnet das Menü", menue.Fenster.Visible == true)
	local vorher = p.geld
	klick("+1000 $")
	pruefe("Geld geben", p.geld == vorher + 1000, p.geld - vorher)
	for _, w in { -5, 0 / 0, 1e12, "viel", {} } do sende("mod", { was = "geld", ziel = 42, menge = w }) end
	sende("mod", "quatsch")
	sende("mod", { was = "gibtsnicht" })
	pruefe("Unsinnige Mengen ändern nichts", p.geld == vorher + 1000, p.geld)
	p.geld = vorher

	-- Ein anderer Spieler darf nichts davon
	local fremd = { UserId = 7, Parent = true, DisplayName = "Fremd" }
	Besitzer.tue(fremd, { was = "geld", ziel = 42, menge = 1000 })
	Besitzer.tue(fremd, { was = "zeit", menge = 3 })
	pruefe("Andere Spieler sind keine Owner", Besitzer.ist(fremd) == false and p.geld == vorher and place:GetService("Lighting").ClockTime ~= 3)

	ich.Character.Humanoid.MoveDirection = V.zero -- liefert Roblox immer mit
	klick("Fliegen")
	bilder(2)
	pruefe("Fliegen an", ich.Character:GetAttribute("Fliegt") == true and ich.Character.Humanoid.PlatformStand == true and tasten.FlugHoch ~= nil)
	tasten.FlugHoch("FlugHoch", roblox.Enum.UserInputState.Begin)
	bilder(60)
	pruefe("Leertaste fliegt hoch", ich.Character.PrimaryPart.T_AssemblyLinearVelocity.Y > 40, ich.Character.PrimaryPart.T_AssemblyLinearVelocity)
	ich.Character.Humanoid.MoveDirection = V.new(1, 0, 0)
	tasten.FlugHoch("FlugHoch", roblox.Enum.UserInputState.End)
	bilder(90)
	pruefe("Laufen steuert den Flug", ich.Character.PrimaryPart.T_AssemblyLinearVelocity.X > 80, ich.Character.PrimaryPart.T_AssemblyLinearVelocity)
	ich.Character.Humanoid.MoveDirection = V.zero
	klick("Fliegen")
	bilder(2)
	pruefe("Fliegen aus", ich.Character.Humanoid.PlatformStand == false and tasten.FlugHoch == nil)
	ich.Character.PrimaryPart.T_AssemblyLinearVelocity = V.zero

	klick("Turbo")
	pruefe("Turbo-Tempo", ich.Character.Humanoid.WalkSpeed == cfg.LaufTempo * 4)
	klick("Normal")
	for _, seite in { "👥 Spieler", "🌍 Welt", "🚗 Fahrzeuge", "📍 Orte" } do
		klick(seite)
		pruefe("Seite " .. seite, #menue.Fenster.Inhalt:GetDescendants() > 6)
	end
	for i, o in cfg.ModOrte do
		sende("mod", { was = "ort", nr = i })
		local w = ich.Character.PrimaryPart.CFrame.Position
		pruefe("Beamen: " .. o.name, math.abs(w.X - o.x) < 1 and math.abs(w.Z - o.z) < 1)
	end
	geh(V.new(0, 2.6, 60))
	klick("🚗 Fahrzeuge")
	klick("Weihnachtsschlitten")
	pruefe("Owner ruft den Schlitten gratis", #workspace.Fahrzeuge:GetChildren() == 1 and p.fahrzeuge.schlitten == nil)
	Fuhrpark.entferne(ich)
	task.wait(2.1)
end

---------------------------------------------------------------- Weihnachtsschlitten
do
	local def = lade(place:GetService("ReplicatedStorage").Gemeinsam.Config).Fahrzeuge[6]
	local function anzahl() return #workspace.Fahrzeuge:GetChildren() end
	geh(V.new(0, 2.6, 60))
	def.passId = 0
	sende("fahrzeug", "schlitten")
	pruefe("Ohne Pass-Nummer kein Schlitten und kein Kauffenster", anzahl() == 0 and kaufFenster == nil)
	def.passId = 777
	sende("fahrzeug", "schlitten")
	pruefe("Schlitten öffnet das Kauffenster", anzahl() == 0 and kaufFenster == 777, kaufFenster)
	dienste.MarketplaceService.PromptGamePassPurchaseFinished:Fire(ich, 777, false)
	sende("fahrzeug", "schlitten")
	pruefe("Abgebrochener Kauf gibt nichts", anzahl() == 0)
	dienste.MarketplaceService.PromptGamePassPurchaseFinished:Fire(ich, 777, true)
	task.wait(0.05)
	pruefe("Schlitten steht nicht im Spielstand", p.fahrzeuge.schlitten == nil and p.paesse == nil)
	sende("fahrzeug", "schlitten")
	local s = workspace.Fahrzeuge:GetChildren()[1]
	pruefe("Gekaufter Schlitten kommt", s ~= nil and s:GetAttribute("Fahrzeug") == "schlitten")
	sig(s.Fahrersitz.ProximityPrompt, "Triggered"):Fire(ich)
	bilder(2)
	pruefe("Flugtasten sind da", tasten.SchlittenHoch ~= nil and tasten.SchlittenRunter ~= nil and tasten.SchlittenRaus ~= nil)
	local S = roblox.Enum.UserInputState
	local sitz, c = eins(s.Fahrersitz), s.PrimaryPart
	-- Bewegung nachrechnen: Tempo setzen lassen und den Schlitten danach verschieben
	local function flieg(n)
		for _ = 1, n do
			dienste.RunService.Stepped:Fire(os.clock(), 1 / 60)
			local v = c.T_AssemblyLinearVelocity
			s:PivotTo(roblox.CFrame.new((v - V.new(0, workspace.Gravity / 120, 0)) / 60) * c.CFrame)
		end
		return c.CFrame.Position
	end
	local start = c.CFrame.Position.Y
	flieg(60)
	pruefe("Schwebt ohne Tasten ruhig", math.abs(c.CFrame.Position.Y - start) < 0.5, c.CFrame.Position.Y - start)
	tasten.SchlittenHoch("SchlittenHoch", S.Begin)
	pruefe("Leertaste steigt", flieg(120).Y > start + 50, c.CFrame.Position.Y)
	pruefe("Höhengrenze hält", flieg(600).Y < 195, c.CFrame.Position.Y)
	tasten.SchlittenHoch("SchlittenHoch", S.End)
	flieg(30)
	local vorher = c.CFrame.Position
	sitz.T_ThrottleFloat = 1
	flieg(180)
	pruefe("Fliegt nach vorn und bleibt oben", (c.CFrame.Position - vorher):Dot(c.CFrame.LookVector) > 150 and math.abs(c.CFrame.Position.Y - vorher.Y) < 3, c.CFrame.Position - vorher)
	sitz.T_SteerFloat = 1
	flieg(20)
	pruefe("Rechts lenken dreht auch in der Luft nach rechts", c.T_AssemblyAngularVelocity.Y < -0.5)
	sitz.T_SteerFloat, sitz.T_ThrottleFloat = 0, 0
	flieg(240)
	tasten.SchlittenRunter("SchlittenRunter", S.Begin)
	flieg(600)
	pruefe("Shift landet sanft auf dem Boden", c.CFrame.Position.Y > 2 and c.CFrame.Position.Y < 4, c.CFrame.Position.Y)
	tasten.SchlittenRunter("SchlittenRunter", S.End)
	-- Rennen: an jedem Punkt vorbeifliegen bringt nichts
	drueck("job:rennen")
	takt()
	pruefe("Schlitten zählt im Rennen nicht", string.find(auftrag().text, "Schlitten") ~= nil, auftrag().text)
	sende("abbrechen")
	imStudio, def.passId = true, 0
	pruefe("In Studio kostenlos zum Testen", lade(server.Paesse).hat({ Parent = workspace, UserId = 1 }, def))
	imStudio, def.passId = false, 777
	tasten.SchlittenRaus("SchlittenRaus", S.Begin)
	pruefe("X steigt aus", ich.Character.Humanoid.Jump == true)
	ich.Character.Humanoid.Jump = false
	ich.Character.Humanoid.T_SeatPart = nil
	sitz.T_Occupant = nil
	bilder(2)
	pruefe("Danach springt die Leertaste wieder", tasten.SchlittenHoch == nil)
	Fuhrpark.entferne(ich)
	def.passId = 0
	task.wait(2.1) -- Pause zwischen zwei Rufen
end

---------------------------------------------------------------- Fahrzeug und Taxi
geh(V.new(0, 2.6, 60))
platzVoll = true
sende("fahrzeug", "roller")
pruefe("Kein Fahrzeug ohne Platz", #workspace.Fahrzeuge:GetChildren() == 0)
platzVoll = false
sende("fahrzeug", "sportwagen")
pruefe("Nicht gekauftes Auto kommt nicht", #workspace.Fahrzeuge:GetChildren() == 0)
sende("fahrzeug", "roller")
local wagen = workspace.Fahrzeuge:GetChildren()[1]
pruefe("Roller gerufen", wagen ~= nil)
local tief = math.huge
for _, d in wagen:GetDescendants() do
	if d.Name == "Kugel" then tief = math.min(tief, d.CFrame.Position.Y - d.Size.Y / 2) end
end
pruefe("Roller steht über dem Boden", tief > 0 and tief < 1.5, tief)
sig(wagen.Fahrersitz.ProximityPrompt, "Triggered"):Fire(ich)
pruefe("Spieler fährt", Fuhrpark.faehrt(ich) ~= nil)
eins(wagen.Fahrersitz).T_ThrottleFloat = 1
wagen.Fahrersitz.T_SteerFloat = 0.5
bilder(30)
local tempo = wagen.PrimaryPart.T_AssemblyLinearVelocity
pruefe("Gas beschleunigt nach vorn", tempo:Dot(wagen.PrimaryPart.CFrame.LookVector) > 10, tempo)
pruefe("Rechts lenken dreht nach rechts", wagen.PrimaryPart.T_AssemblyAngularVelocity.Y < 0)
local function parke(ort)
	wagen:PivotTo(roblox.CFrame.new(ort.X, 2.6, ort.Z))
	wagen.PrimaryPart.T_AssemblyLinearVelocity = V.zero
end
-- Wagen künstlich absacken lassen: Räder müssen trotzdem auf dem Boden stehen
wagen:PivotTo(roblox.CFrame.new(0, 1.7, 60))
bilder(2)
local tiefstes = math.huge
for _, d in wagen.PrimaryPart:GetChildren() do
	if d.ClassName == "Motor6D" then
		tiefstes = math.min(tiefstes, (wagen.PrimaryPart.CFrame * d.C0 * d.T_Transform).Position.Y - wagen:GetAttribute("Radius"))
	end
end
pruefe("Räder stehen auf dem Boden", tiefstes > -0.01 and tiefstes < 0.15, tiefstes)
pruefe("Abgesackter Wagen wird angehoben", wagen.PrimaryPart.T_AssemblyLinearVelocity.Y > 1)
wagen.PrimaryPart.T_AssemblyLinearVelocity = V.zero

local vorher = p.geld
drueck("job:taxi")
for _ = 1, 3 do
	takt()
	parke(auftrag().ziel)
	takt()
	takt()
	pruefe("Fahrgast sitzt im Wagen", wagen:FindFirstChild("Fahrgast") ~= nil)
	bilder(3)
	parke(auftrag().ziel)
	takt()
end
pruefe("Taxi-Schicht bezahlt", p.geld >= vorher + 3 * 40 and auftrag() == nil, p.geld - vorher)

---------------------------------------------------------------- Bus
do
	local vorher = p.geld
	drueck("job:bus")
	takt()
	local start = os.clock()
	while auftrag() and os.clock() - start < 30 do
		parke(auftrag().ziel)
		task.wait(0.1)
	end
	pruefe("Bus: alle Haltestellen bezahlt", auftrag() == nil and p.geld == vorher + 10 * 28 + 80, p.geld - vorher)
end

---------------------------------------------------------------- Rennen
for _, art in { "rennen", "rallye" } do
	vorher = p.geld
	drueck("job:" .. art)
	takt()
	local start = os.clock()
	while auftrag() and os.clock() - start < 12 do
		geh(auftrag().ziel)
		task.wait(0.1)
	end
	pruefe(art .. ": gewonnen", p.geld > vorher + 100 and auftrag() == nil, p.geld - vorher)
end

---------------------------------------------------------------- Käufe
ich.Character.Humanoid.T_SeatPart = nil
p.geld = 100
drueck("haus:villa")
task.wait(0.05)
pruefe("Villa zu teuer", not p.haeuser.villa and p.geld == 100)
p.geld = 5000
drueck("haus:reihenhaus")
task.wait(0.05)
pruefe("Reihenhaus gekauft", p.haeuser.reihenhaus and p.geld == 3500 and p.zuhause == "reihenhaus")
for _, d in workspace.Stadt:GetDescendants() do
	if d:HasTag("Haustuer") then
		pruefe("Tür " .. d:GetAttribute("Haus"), d.CanCollide == (d:GetAttribute("Haus") ~= "reihenhaus"))
	end
end
sende("nachhause")
pruefe("Nach Hause gebeamt", (ich.Character.PrimaryPart.CFrame.Position - V.new(-80, 4, 118)).Magnitude < 4.5, ich.Character.PrimaryPart.CFrame.Position)
sende("hut", "party")
pruefe("Hut nur im Laden", p.hut == "")
geh(V.new(120, 3, -50))
sende("hut", "party")
pruefe("Hut gekauft und auf dem Kopf", p.hut == "party" and p.geld == 3380 and ich.Character:FindFirstChild("Hut") ~= nil, p.geld)
geh(V.new(80, 3, -50))
sende("fahrzeug", "kleinwagen")
pruefe("Kleinwagen gekauft", p.fahrzeuge.kleinwagen and p.geld == 2980, p.geld)
sende("fahrzeug", 123)
sende("hut", {})
sende("farbe", 99)
sende("gibtsnicht", nil)
pruefe("Unsinn vom Client ändert nichts", p.geld == 2980 and p.farbe == 1)
sende("farbe", 5)
do
	local soll, falsch = lade(place:GetService("ReplicatedStorage").Gemeinsam.Config).FigurFarben[5], 0
	for _, d in ich.Character:GetDescendants() do
		if (d.Name == "Farbe" or d.Name == "Head") and (d.Color.R - soll.R) ^ 2 + (d.Color.G - soll.G) ^ 2 + (d.Color.B - soll.B) ^ 2 > 0.001 then falsch += 1 end
	end
	pruefe("Farbe gilt für die ganze Figur", p.farbe == 5 and falsch == 0, falsch)
end
drueck("laden:fahrzeuge")
drueck("laden:kleidung")
task.wait(0.05)

---------------------------------------------------------------- Umfallen, Ente, Speichern
sende("umfallen")
pruefe("Umgefallen", ich.Character:GetAttribute("Umgefallen") == true and ich.Character.Koerper.ArmL.Enabled == false)
sende("umfallen")
pruefe("Wieder aufgestanden", ich.Character:GetAttribute("Umgefallen") == false and ich.Character.Koerper.ArmL.Enabled == true)
geh(V.new(56, 2, 137))
takt()
local n = 0
for _ in p.enten do n += 1 end
pruefe("Ente gefunden", n >= 1, n)
sig(ich.Character.Humanoid, "Died"):Fire()
task.wait(2.3)
pruefe("Neue Figur nach K. o.", ich.Character:FindFirstChild("Hut") ~= nil)
Spieler.PlayerRemoving:Fire(ich)
task.wait(0.05)
pruefe("Spielstand gespeichert", gespeichert.s_42 ~= nil and gespeichert.s_42.haeuser.reihenhaus == true)
pruefe("Fahrzeug beim Verlassen weg", #workspace.Fahrzeuge:GetChildren() == 0)

end
end)
pruefe("Test lief bis zum Ende", lief, grund)
print(if fehler == 0 then "\nAlles bestanden." else `\n{fehler} Fehler.`)
process.exit(if fehler == 0 then 0 else 1)
