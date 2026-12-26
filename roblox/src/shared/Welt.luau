--!strict
-- Baut die Stadt Wackelhausen. Wird beim Erstellen der .rbxl-Datei ausgeführt, damit die
-- Stadt in Studio sofort sichtbar ist. Fehlt sie im Workspace, baut der Server sie beim Start.
-- Höhe 0 ist die Rasenfläche; Norden ist -Z. Häuser schauen lokal nach -Z.

local Figur = require(script.Parent.Figur)
local Config = require(script.Parent.Config)

local Welt = {}

local M = Enum.Material
local rgb = Color3.fromRGB
local AUFRECHT = CFrame.Angles(0, 0, math.pi / 2)
local WEISS, HOLZ, STAMM = rgb(245, 245, 240), rgb(170, 120, 75), rgb(120, 80, 50)
local BETON, ASPHALT, GRAS = rgb(185, 185, 180), rgb(70, 72, 78), rgb(110, 190, 90)

local ordner: Instance -- aktueller Ordner, in den gebaut wird

local function teil(name: string, groesse: Vector3, cf: CFrame, farbe: Color3, material: Enum.Material?, klasse: string?): any
	local p = Instance.new((klasse or "Part") :: any) :: any
	p.Name = name
	p.Anchored = true
	p.Size = groesse
	p.CFrame = cf
	p.Color = farbe
	p.Material = material or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = ordner
	return p
end

local function saeule(name: string, hoehe: number, durchmesser: number, pos: Vector3, farbe: Color3, material: Enum.Material?): any
	local p = teil(name, Vector3.new(hoehe, durchmesser, durchmesser), CFrame.new(pos) * AUFRECHT, farbe, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function kugel(name: string, durchmesser: number, pos: Vector3, farbe: Color3, material: Enum.Material?): any
	local p = teil(name, Vector3.one * durchmesser, CFrame.new(pos), farbe, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function schild(text: string, groesse: Vector3, cf: CFrame, farbe: Color3): any
	local p = teil("Schild", groesse, cf, farbe)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = WEISS
	t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	t.Parent = gui
	return p
end

-- Unsichtbarer Punkt, den der Server über sein Tag findet
local function punkt(tag: string, pos: Vector3, name: string?): any
	local p = teil(name or tag, Vector3.one, CFrame.new(pos), WEISS)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p:AddTag(tag)
	return p
end

local function knopf(an: Instance, aktion: string, objekt: string, text: string, halten: number?)
	local k = Instance.new("ProximityPrompt")
	k.ObjectText = objekt
	k.ActionText = text
	k.HoldDuration = halten or 0
	k.MaxActivationDistance = 11
	k.RequiresLineOfSight = false
	k:SetAttribute("Aktion", aktion)
	k:AddTag("Aktion")
	k.Parent = an
end

local function bewohner(name: string, cf: CFrame, haut: number, anzug: number, hut: string, aktion: string?, text: string?)
	local f = Figur.baue(Config.HautFarben[haut], Config.AnzugFarben[anzug])
	f.Name = name
	Figur.setzeHut(f, hut)
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = cf * d.CFrame
		end
	end
	f.Parent = ordner
	if aktion then
		knopf(f:FindFirstChild("HumanoidRootPart") :: Instance, aktion, name, text or "Reden")
	end
end

local function baum(x: number, z: number, groesse: number?)
	local g = groesse or 1
	saeule("Stamm", 9 * g, 1.8 * g, Vector3.new(x, 4.5 * g, z), STAMM, M.Wood)
	for _, k in { { 0, 11, 0, 10 }, { 3, 9.5, 1, 7 }, { -2.5, 10, -2, 7 } } do
		local krone = kugel("Krone", k[4] * g, Vector3.new(x + k[1] * g, k[2] * g, z + k[3] * g), rgb(75, 160, 70), M.Grass)
		krone.CanCollide = false
	end
end

local function palme(x: number, y: number, z: number)
	for i = 0, 4 do
		saeule("Stamm", 3.2, 1.5 - i * 0.15, Vector3.new(x + i * i * 0.12, y + 1.5 + i * 3, z), rgb(160, 120, 80), M.Wood)
	end
	for i = 0, 6 do
		local cf = CFrame.new(x + 2, y + 15, z) * CFrame.Angles(0, i / 7 * math.pi * 2, 0) * CFrame.Angles(-0.35, 0, 0)
		local b = teil("Blatt", Vector3.new(1.8, 0.2, 7), cf * CFrame.new(0, 0, -3.5), rgb(70, 170, 80), M.Grass)
		b.CanCollide = false
	end
end

local function lampe(x: number, z: number)
	saeule("Mast", 13, 0.6, Vector3.new(x, 6.5, z), rgb(60, 65, 75), M.Metal)
	local k = kugel("Lampe", 2, Vector3.new(x, 13.5, z), rgb(255, 240, 190))
	local licht = Instance.new("PointLight")
	licht.Range = 32
	licht.Brightness = 1.2
	licht.Color = rgb(255, 225, 160)
	licht.Enabled = false
	licht.Parent = k
	k:AddTag("Lampe")
end

local function bank(cf: CFrame)
	teil("Bank", Vector3.new(7, 0.5, 2), cf * CFrame.new(0, 1.7, 0), HOLZ, M.Wood)
	teil("Bank", Vector3.new(7, 1.8, 0.4), cf * CFrame.new(0, 3, 1), HOLZ, M.Wood)
	for _, s in { -2.8, 2.8 } do
		teil("Bank", Vector3.new(0.5, 1.5, 1.8), cf * CFrame.new(s, 0.75, 0), rgb(60, 65, 75))
	end
end

type HausOpt = {
	b: number, t: number, h: number, wand: Color3, dach: Color3,
	offen: boolean?, flach: boolean?, titel: string?, id: string?, kunde: boolean?,
}

-- offen = begehbar mit Türöffnung; sonst massiver Klotz mit aufgesetzter Tür
local function haus(x: number, z: number, drehung: number, o: HausOpt): CFrame
	local basis = CFrame.new(x, 0.5, z) * CFrame.Angles(0, math.rad(drehung), 0)
	local b, t, h = o.b, o.t, o.h
	local function w(name: string, gr: Vector3, px: number, py: number, pz: number, farbe: Color3, material: Enum.Material?): any
		return teil(name, gr, basis * CFrame.new(px, py, pz), farbe, material)
	end
	w("Sockel", Vector3.new(b + 2, 1, t + 2), 0, -0.35, 0, BETON, M.Concrete)
	if o.offen then
		w("Boden", Vector3.new(b - 2, 0.2, t - 2), 0, 0.2, 0, HOLZ, M.WoodPlanks)
		w("Wand", Vector3.new(b, h, 1), 0, h / 2, t / 2 - 0.5, o.wand)
		w("Wand", Vector3.new(1, h, t - 2), b / 2 - 0.5, h / 2, 0, o.wand)
		w("Wand", Vector3.new(1, h, t - 2), -b / 2 + 0.5, h / 2, 0, o.wand)
		local seite = (b - 7) / 2
		w("Wand", Vector3.new(seite, h, 1), -(3.5 + seite / 2), h / 2, -t / 2 + 0.5, o.wand)
		w("Wand", Vector3.new(seite, h, 1), 3.5 + seite / 2, h / 2, -t / 2 + 0.5, o.wand)
		w("Wand", Vector3.new(7, h - 8.5, 1), 0, h - (h - 8.5) / 2, -t / 2 + 0.5, o.wand)
		local l = w("Deckenlampe", Vector3.new(3, 0.3, 3), 0, h - 0.4, 0, rgb(255, 245, 210), M.Neon)
		local licht = Instance.new("PointLight")
		licht.Range = 30
		licht.Parent = l
	else
		w("Wand", Vector3.new(b, h, t), 0, h / 2, 0, o.wand)
		w("Tuer", Vector3.new(4.5, 7.5, 0.3), 0, 3.9, -t / 2 - 0.1, rgb(130, 75, 50), M.Wood)
		w("Knauf", Vector3.new(0.4, 0.4, 0.4), 1.6, 3.8, -t / 2 - 0.4, rgb(255, 210, 80))
	end
	-- Fenster an Front und Seiten
	local stock = 0
	while stock * 11 + 9 < h do
		local y = stock * 11 + 6
		for _, s in { -1, 1 } do
			w("Fensterrahmen", Vector3.new(4.6, 4.6, 0.3), s * (b / 4 + 1.6), y, -t / 2 - 0.1, WEISS)
			w("Fenster", Vector3.new(3.8, 3.8, 0.4), s * (b / 4 + 1.6), y, -t / 2 - 0.15, rgb(150, 210, 245), M.Glass)
			w("Fensterrahmen", Vector3.new(0.3, 4.6, 5.6), s * (b / 2 + 0.1), y, 0, WEISS)
			w("Fenster", Vector3.new(0.4, 3.8, 4.8), s * (b / 2 + 0.15), y, 0, rgb(150, 210, 245), M.Glass)
		end
		stock += 1
	end
	if o.flach then
		w("Dach", Vector3.new(b + 1.5, 1, t + 1.5), 0, h + 0.5, 0, o.dach)
	else
		local dh, dt = math.min(t * 0.4, 11), t / 2 + 1.5
		for i = 0, 1 do
			teil("Dach", Vector3.new(b + 2, dh, dt), basis * CFrame.Angles(0, i * math.pi, 0) * CFrame.new(0, h + dh / 2, -dt / 2), o.dach, M.Slate, "WedgePart")
		end
	end
	if o.titel then
		schild(o.titel, Vector3.new(math.min(b - 2, 24), 4, 0.6), basis * CFrame.new(0, h - 2.2, -t / 2 - 0.5), o.dach)
	end
	if o.kunde then
		local k = punkt("Kunde", Vector3.zero)
		k.CFrame = basis * CFrame.new(0, 2.5, -t / 2 - 4)
	end
	local id = o.id
	if id then
		local def = assert(Config.finde(Config.Haeuser, id)) :: Config.Haus
		-- Tür ist zu; der Client öffnet sie nur für Besitzer
		local tuer = w("Haustuer", Vector3.new(7, 8.5, 0.6), 0, 4.25, -t / 2 + 0.5, rgb(150, 85, 55), M.Wood)
		tuer:SetAttribute("Haus", id)
		tuer:AddTag("Haustuer")
		local p = w("Pfosten", Vector3.new(0.6, 5, 0.6), 8, 2.5, -t / 2 - 5, HOLZ, M.Wood)
		schild(def.name .. "\n" .. tostring(def.preis) .. " $", Vector3.new(7, 4, 0.5), basis * CFrame.new(8, 6, -t / 2 - 5), rgb(40, 150, 90))
		knopf(p, "haus:" .. id, def.name, "Kaufen / Zuhause", 0.6)
		local ort = punkt("Zuhause", Vector3.zero)
		ort.CFrame = basis * CFrame.new(0, 3.5, 0)
		ort:SetAttribute("Haus", id)
		-- Einrichtung
		w("Bett", Vector3.new(6, 1.6, 9), -b / 2 + 4.5, 1, t / 2 - 6, WEISS)
		w("Decke", Vector3.new(6.2, 0.5, 6), -b / 2 + 4.5, 1.9, t / 2 - 7.5, o.dach, M.Fabric)
		w("Kissen", Vector3.new(4, 0.7, 2), -b / 2 + 4.5, 2.1, t / 2 - 2.8, rgb(210, 230, 255), M.Fabric)
		w("Teppich", Vector3.new(7, 0.1, 7), 0, 0.35, 0, o.dach, M.Fabric)
		w("Tisch", Vector3.new(5, 0.4, 4), b / 2 - 4.5, 2.8, t / 2 - 5, HOLZ, M.Wood)
		w("Tischbein", Vector3.new(1, 2.5, 1), b / 2 - 4.5, 1.5, t / 2 - 5, HOLZ, M.Wood)
	end
	return basis
end

local function theke(basis: CFrame, farbe: Color3)
	teil("Theke", Vector3.new(14, 3.4, 2.5), basis * CFrame.new(0, 1.9, 2.5), farbe)
	teil("Platte", Vector3.new(14.6, 0.4, 3.1), basis * CFrame.new(0, 3.8, 2.5), WEISS)
end

local function gegenstand(name: string, groesse: Vector3, pos: Vector3, farbe: Color3, material: Enum.Material?, rund: boolean?)
	local p = teil(name, groesse, CFrame.new(pos), farbe, material)
	if rund then
		p.Shape = Enum.PartType.Ball
	end
	p.Anchored = false
	p.CustomPhysicalProperties = PhysicalProperties.new(0.3, 0.5, if rund then 0.7 else 0.2)
	p:AddTag("Greifbar")
	p:SetAttribute("Start", pos)
	return p
end

local entenNr = 0
local function ente(x: number, y: number, z: number)
	entenNr += 1
	local m = Instance.new("Model")
	m.Name = "Ente" .. entenNr
	local vorher = ordner
	m.Parent = ordner
	ordner = m
	local koerper = kugel("Koerper", 2, Vector3.new(x, y + 1, z), rgb(255, 215, 40))
	kugel("Kopf", 1.3, Vector3.new(x, y + 2.3, z - 0.6), rgb(255, 215, 40))
	teil("Schnabel", Vector3.new(0.7, 0.3, 0.7), CFrame.new(x, y + 2.2, z - 1.4), rgb(255, 130, 30))
	for _, s in { -0.4, 0.4 } do
		kugel("Auge", 0.25, Vector3.new(x + s, y + 2.6, z - 1.1), rgb(20, 20, 20))
	end
	for _, p in m:GetChildren() do
		(p :: BasePart).CanCollide = false
	end
	m.PrimaryPart = koerper
	m:SetAttribute("Nr", entenNr)
	m:AddTag("Ente")
	ordner = vorher
end

function Welt.baue(): Folder
	local stadt = Instance.new("Folder")
	stadt.Name = "Stadt"
	entenNr = 0
	local function gruppe(name: string)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = stadt
		ordner = f
	end

	---------------------------------------------------------------- Insel und Straßen
	gruppe("Insel")
	teil("Wiese", Vector3.new(1200, 24, 1200), CFrame.new(0, -12, 0), GRAS, M.Grass)
	teil("Strand", Vector3.new(1270, 22, 1270), CFrame.new(0, -12.4, 0), rgb(240, 220, 160), M.Sand)
	teil("Ufer", Vector3.new(1320, 20, 1320), CFrame.new(0, -13.2, 0), rgb(225, 205, 150), M.Sand)
	-- Unsichtbare Wand weit draußen im Wasser
	for i = 0, 3 do
		local wand = teil("Grenze", Vector3.new(1900, 200, 4), CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 80, -900), WEISS)
		wand.Transparency = 1
	end

	gruppe("Strassen")
	for _, s in { -160, 0, 160 } do
		teil("Strasse", Vector3.new(28, 0.4, 348), CFrame.new(s, -0.1, 0), ASPHALT, M.Asphalt)
		teil("Strasse", Vector3.new(348, 0.4, 28), CFrame.new(0, -0.07, s), ASPHALT, M.Asphalt)
		for i = -168, 168, 16 do
			if math.abs(i) > 16 and math.abs(math.abs(i) - 160) > 15 then
				teil("Linie", Vector3.new(0.7, 0.1, 7), CFrame.new(s, 0.14, i), WEISS).CanCollide = false
				teil("Linie", Vector3.new(7, 0.1, 0.7), CFrame.new(i, 0.14, s), WEISS).CanCollide = false
			end
		end
	end
	for _, x in { -80, 80 } do
		for _, z in { -80, 80 } do
			teil("Gehweg", Vector3.new(132, 0.8, 132), CFrame.new(x, 0, z), BETON, M.Concrete)
			teil("Grundstueck", Vector3.new(118, 0.8, 118), CFrame.new(x, 0.1, z), GRAS, M.Grass)
			for _, dx in { -62, 62 } do
				for _, dz in { -62, 0, 62 } do
					lampe(x + dx, z + dz)
				end
			end
		end
	end
	for i = 0, 3 do
		local dreh = CFrame.Angles(0, i * math.pi / 2, 0)
		-- Lücke in der Mitte für die Landstraße
		for _, s in { -1, 1 } do
			teil("Gehweg", Vector3.new(166, 0.8, 6), dreh * CFrame.new(s * 97, 0, -177), BETON, M.Concrete)
		end
		-- Landstraßen aus der Stadt und die Ringstraße um die Insel
		teil("Strasse", Vector3.new(28, 0.4, 312), dreh * CFrame.new(0, -0.1, -330), ASPHALT, M.Asphalt)
		teil("Strasse", Vector3.new(1028, 0.4, 28), dreh * CFrame.new(0, if i % 2 == 0 then -0.07 else -0.1, -500), ASPHALT, M.Asphalt)
		for z = 196, 476, 28 do
			teil("Linie", Vector3.new(0.7, 0.1, 10), dreh * CFrame.new(0, 0.14, -z), WEISS).CanCollide = false
		end
		for x = -462, 462, 28 do
			if math.abs(x) > 16 then
				teil("Linie", Vector3.new(10, 0.1, 0.7), dreh * CFrame.new(x, 0.14, -500), WEISS).CanCollide = false
			end
		end
		for _, z in { 230, 310, 390, 470 } do
			local l = (dreh * CFrame.new(18, 0, -z)).Position
			lampe(l.X, l.Z)
		end
		-- Bäume entlang der Küste (Süden bleibt für den Strand frei)
		if i ~= 2 then
			for x = -540, 540, 60 do
				local b = (dreh * CFrame.new(x, 0, -556)).Position
				baum(b.X, b.Z, 1.1)
			end
		end
	end

	---------------------------------------------------------------- Park (Nordwest)
	gruppe("Park")
	teil("Weg", Vector3.new(8, 0.2, 118), CFrame.new(-80, 0.45, -80), rgb(220, 205, 170), M.Pebble)
	teil("Weg", Vector3.new(118, 0.2, 8), CFrame.new(-80, 0.46, -80), rgb(220, 205, 170), M.Pebble)
	saeule("Platz", 0.2, 40, Vector3.new(-80, 0.5, -80), rgb(220, 205, 170), M.Pebble)
	saeule("Becken", 2, 22, Vector3.new(-80, 1.3, -80), BETON, M.Marble)
	saeule("Wasser", 0.2, 20, Vector3.new(-80, 2.35, -80), rgb(80, 180, 240), M.Glass)
	saeule("Saeule", 7, 3, Vector3.new(-80, 5, -80), BETON, M.Marble)
	saeule("Schale", 0.8, 9, Vector3.new(-80, 8.5, -80), BETON, M.Marble)
	local spritz = kugel("Spritzer", 2.5, Vector3.new(-80, 9.6, -80), rgb(120, 200, 250), M.Glass)
	local funken = Instance.new("ParticleEmitter")
	funken.Color = ColorSequence.new(rgb(150, 215, 255))
	funken.Size = NumberSequence.new(0.6)
	funken.Rate = 40
	funken.Lifetime = NumberRange.new(1.2)
	funken.Speed = NumberRange.new(12)
	funken.SpreadAngle = Vector2.new(30, 30)
	funken.Acceleration = Vector3.new(0, -25, 0)
	funken.Parent = spritz
	local spawn = teil("Spawn", Vector3.new(12, 0.2, 12), CFrame.new(-80, 0.6, -42), rgb(120, 200, 255), M.Neon, "SpawnLocation")
	spawn.Neutral = true
	spawn.Duration = 0
	schild("Willkommen in\nWACKELHAUSEN", Vector3.new(26, 8, 1), CFrame.new(-80, 13, -20) * CFrame.Angles(0, math.pi, 0), rgb(235, 90, 80))
	schild("Willkommen in\nWACKELHAUSEN", Vector3.new(26, 8, 1), CFrame.new(-80, 13, -21.1), rgb(235, 90, 80))
	for _, s in { -12, 12 } do
		saeule("Pfosten", 16, 1.2, Vector3.new(-80 + s, 8, -20.5), HOLZ, M.Wood)
	end
	for i = 0, 3 do
		bank(CFrame.new(-80, 0.6, -80) * CFrame.Angles(0, math.rad(45 + i * 90), 0) * CFrame.new(0, 0, 18))
	end
	for _, p in { { -130, -30 }, { -110, -48 }, { -32, -34 }, { -52, -50 }, { -30, -130 }, { -50, -100 }, { -132, -100 }, { -100, -132 } } do
		baum(p[1], p[2], 1 + (p[1] % 3) * 0.12)
	end
	-- Trampoline
	for i, f in { rgb(255, 90, 120), rgb(80, 180, 255), rgb(255, 200, 60) } do
		local x = -134 + i * 14
		saeule("Rahmen", 1.6, 11, Vector3.new(x, 1.2, -118), rgb(60, 65, 75))
		local tr = saeule("Trampolin", 0.4, 9.6, Vector3.new(x, 2.1, -118), f, M.Fabric)
		tr:AddTag("Trampolin")
	end
	-- Rutsche: Treppe hoch, glatte Schräge herunter
	for i = 1, 10 do
		teil("Stufe", Vector3.new(6, 1.4, 2), CFrame.new(-60, i * 1.4 - 0.3, -138 + i * 2), rgb(255, 200, 60))
	end
	teil("Podest", Vector3.new(6, 1, 6), CFrame.new(-60, 13.4, -114), rgb(255, 120, 90))
	for _, s in { -2.5, 2.5 } do
		teil("Stuetze", Vector3.new(1, 13, 1), CFrame.new(-60 + s, 6.5, -112), rgb(80, 180, 255))
	end
	local rutsche = teil("Rutsche", Vector3.new(6, 0.6, 24), CFrame.new(-60, 7.2, -101.5) * CFrame.Angles(math.rad(33), 0, 0), rgb(80, 180, 255))
	rutsche.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)

	---------------------------------------------------------------- Geschäfte (Nordost)
	gruppe("Geschaefte")
	teil("Vorplatz", Vector3.new(118, 0.2, 22), CFrame.new(80, 0.5, -32), rgb(205, 200, 190), M.Cobblestone)
	local pizzeria = haus(40, -56, 180, { b = 34, t = 26, h = 14, wand = rgb(250, 235, 205), dach = rgb(205, 60, 50), offen = true, flach = true, titel = "PIZZERIA" })
	theke(pizzeria, rgb(205, 60, 50))
	teil("Ofen", Vector3.new(8, 7, 4), pizzeria * CFrame.new(10, 3.5, 9.5), rgb(160, 90, 70), M.Brick)
	teil("Feuer", Vector3.new(4, 2.4, 0.2), pizzeria * CFrame.new(10, 3.5, 7.4), rgb(255, 140, 40), M.Neon)
	bewohner("Pizzabäcker Paolo", pizzeria * CFrame.new(0, 0.3, 6), 1, 7, "", "job:pizza", "Pizza ausliefern")

	local autohaus = haus(80, -56, 180, { b = 34, t = 26, h = 14, wand = rgb(225, 235, 245), dach = rgb(50, 110, 200), offen = true, flach = true, titel = "AUTOHAUS" })
	theke(autohaus, rgb(50, 110, 200))
	bewohner("Verkäuferin Vroni", autohaus * CFrame.new(0, 0.3, 6), 2, 5, "", "laden:fahrzeuge", "Fahrzeuge ansehen")

	local mode = haus(120, -56, 180, { b = 34, t = 26, h = 14, wand = rgb(255, 230, 245), dach = rgb(200, 80, 170), offen = true, flach = true, titel = "MODE & HÜTE" })
	theke(mode, rgb(200, 80, 170))
	bewohner("Modezar Mo", mode * CFrame.new(0, 0.3, 6), 3, 6, "zylinder", "laden:kleidung", "Umziehen")
	for i, f in { rgb(235, 80, 70), rgb(255, 215, 70), rgb(60, 140, 230) } do
		teil("Kleid", Vector3.new(0.6, 4, 2.6), mode * CFrame.new(-13, 5, -10 + i * 4), f, M.Fabric)
	end
	teil("Stange", Vector3.new(0.3, 0.3, 14), mode * CFrame.new(-13, 7.2, -2), rgb(90, 90, 100), M.Metal)

	-- Wohnblocks mit Kundschaft dahinter
	for i, f in { rgb(240, 170, 110), rgb(150, 195, 215), rgb(215, 150, 150) } do
		haus(i * 40, -122, 0, { b = 28, t = 24, h = 23 + i * 11, wand = f, dach = rgb(90, 85, 95), flach = true, kunde = true })
	end
	-- Treppenkisten zum Dach der Pizzeria
	for i = 1, 3 do
		teil("Kiste", Vector3.new(6, i * 4, 6), CFrame.new(23 + i * 6, 0.5 + i * 2, -73), HOLZ, M.WoodPlanks)
	end

	---------------------------------------------------------------- Wohnviertel (Südwest)
	gruppe("Wohnviertel")
	local bunt = { rgb(255, 205, 120), rgb(150, 210, 180), rgb(240, 160, 150), rgb(170, 185, 235), rgb(250, 230, 160) }
	local dach = { rgb(180, 75, 60), rgb(80, 95, 120), rgb(130, 80, 60), rgb(70, 110, 90), rgb(170, 90, 50) }
	for i, x in { -122, -80, -38 } do
		haus(x, 42, 0, { b = 26, t = 22, h = 12, wand = bunt[i], dach = dach[i], kunde = true })
	end
	haus(-122, 118, 180, { b = 26, t = 22, h = 12, wand = bunt[4], dach = dach[4], kunde = true })
	haus(-38, 118, 180, { b = 26, t = 22, h = 12, wand = bunt[5], dach = dach[5], kunde = true })
	haus(-80, 118, 180, { b = 26, t = 22, h = 13, wand = rgb(235, 235, 225), dach = rgb(60, 130, 190), offen = true, id = "reihenhaus" })
	for _, x in { -101, -59 } do
		baum(x, 60, 0.9)
		baum(x, 98, 1)
	end
	for x = -130, -30, 5 do
		if x ~= -80 then
			teil("Zaun", Vector3.new(0.8, 4, 0.8), CFrame.new(x, 2.4, 80), WEISS, M.Wood)
		end
	end
	for _, x in { -106, -54 } do
		teil("Zaun", Vector3.new(46, 0.6, 0.4), CFrame.new(x, 3.2, 80), WEISS, M.Wood)
	end

	---------------------------------------------------------------- Fußball und Müllhof (Südost)
	gruppe("Sportplatz")
	teil("Rasen", Vector3.new(62, 0.2, 104), CFrame.new(56, 0.5, 80), rgb(80, 170, 75), M.Grass)
	teil("Linie", Vector3.new(62, 0.1, 0.8), CFrame.new(56, 0.6, 80), WEISS)
	for _, s in { -1, 1 } do
		teil("Linie", Vector3.new(0.8, 0.1, 104), CFrame.new(56 + s * 30.6, 0.6, 80), WEISS)
		teil("Linie", Vector3.new(62, 0.1, 0.8), CFrame.new(56, 0.61, 80 + s * 50), WEISS)
		for _, x in { -9, 9 } do
			saeule("Pfosten", 9, 0.8, Vector3.new(56 + x, 5, 80 + s * 50), WEISS)
		end
		teil("Latte", Vector3.new(18.8, 0.8, 0.8), CFrame.new(56, 9.5, 80 + s * 50), WEISS)
		local netz = teil("Netz", Vector3.new(18, 9, 0.3), CFrame.new(56, 5, 80 + s * 55), rgb(230, 230, 235))
		netz.Transparency = 0.6
		local tor = punkt("Tor", Vector3.new(56, 4.5, 80 + s * 52.6), "Tor")
		tor.Size = Vector3.new(18, 9, 4.6)
	end
	local ball = gegenstand("Fussball", Vector3.one * 4, Vector3.new(56, 3, 80), WEISS, M.SmoothPlastic, true)
	ball:AddTag("Ball")

	gruppe("Muellhof")
	teil("Hof", Vector3.new(36, 0.2, 80), CFrame.new(116, 0.5, 80), rgb(150, 145, 140), M.Concrete)
	local cb = CFrame.new(118, 0.6, 96)
	teil("Container", Vector3.new(14, 0.6, 10), cb * CFrame.new(0, 0.3, 0), rgb(50, 130, 80), M.Metal)
	for _, s in { -1, 1 } do
		teil("Container", Vector3.new(14, 5, 0.6), cb * CFrame.new(0, 2.5, s * 4.7), rgb(50, 130, 80), M.Metal)
		teil("Container", Vector3.new(0.6, 5, 8.8), cb * CFrame.new(s * 6.7, 2.5, 0), rgb(50, 130, 80), M.Metal)
	end
	schild("MÜLL HIER REIN", Vector3.new(12, 3, 0.4), cb * CFrame.new(0, 3, -5.2), rgb(35, 100, 60))
	punkt("Ablage", Vector3.new(118, 3.5, 96), "muell")
	bewohner("Müllmann Manni", CFrame.new(118, 0.6, 52), 4, 2, "kappe", "job:muell", "Müll sammeln")
	schild("MÜLLHOF", Vector3.new(16, 4, 0.6), CFrame.new(118, 11, 46), rgb(50, 130, 80))
	for _, s in { -7, 7 } do
		saeule("Pfosten", 13, 0.8, Vector3.new(118 + s, 6.5, 46.8), rgb(60, 65, 75), M.Metal)
	end
	for i = 0, 5 do
		gegenstand("Karton", Vector3.new(3, 3, 3), Vector3.new(106 + (i % 3) * 3.2, 2.2 + math.floor(i / 3) * 3.1, 66), rgb(195, 150, 95), M.Cardboard)
	end

	-- Müllsäcke tauchen verteilt in der Stadt auf
	for _, p in {
		{ 24, 24 }, { -24, 24 }, { -24, -24 }, { 24, -24 }, { 98, 24 }, { 136, 130 }, { 90, 138 }, { 24, 130 },
		{ -58, 136 }, { -136, 62 }, { -136, -60 }, { 24, -90 }, { 100, -90 }, { 136, -100 }, { 60, -90 }, { 100, 60 },
	} do
		punkt("Muellpunkt", Vector3.new(p[1], 2, p[2]))
	end

	---------------------------------------------------------------- Bauernhof (Ost)
	gruppe("Bauernhof")
	teil("Acker", Vector3.new(66, 0.4, 100), CFrame.new(222, 0, 70), rgb(140, 100, 65), M.Ground)
	haus(224, -70, 90, { b = 36, t = 30, h = 17, wand = rgb(190, 60, 50), dach = rgb(90, 70, 65), titel = "OBSTHOF" })
	for _, x in { 204, 226, 246 } do
		for _, z in { 36, 64, 92 } do
			baum(x, z, 0.8)
			for i = 0, 1 do
				-- Äpfel hängen tief genug zum Pflücken
				punkt("Apfelpunkt", Vector3.new(x + (if i == 0 then 3.4 else -3.4), 4.6, z + (i * 4 - 2)))
			end
		end
	end
	local kb = CFrame.new(198, 0, -36)
	teil("Obstkiste", Vector3.new(9, 0.5, 9), kb * CFrame.new(0, 0.25, 0), HOLZ, M.WoodPlanks)
	for i = 0, 3 do
		teil("Obstkiste", Vector3.new(9, 3.5, 0.5), kb * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 1.75, -4.3), HOLZ, M.WoodPlanks)
	end
	punkt("Ablage", Vector3.new(198, 2, -36), "obst")
	bewohner("Bäuerin Berta", CFrame.new(188, 0, -26) * CFrame.Angles(0, math.rad(90), 0), 1, 4, "kappe", "job:obst", "Äpfel pflücken")
	for i = 0, 4 do
		local h = saeule("Heuballen", 5, 5, Vector3.new(212 + i * 7, 2.5, -36), rgb(230, 200, 100), M.Grass)
		h.CFrame = CFrame.new(212 + i * 7, 2.5, -36)
	end
	saeule("Silo", 34, 14, Vector3.new(236, 17, -112), rgb(200, 205, 210), M.Metal)
	kugel("Silodach", 14, Vector3.new(236, 34, -112), rgb(190, 60, 50), M.Metal)

	---------------------------------------------------------------- Vorstadt (Nord)
	gruppe("Vorstadt")
	for i, x in { -120, -50, 50, 120 } do
		haus(x, -208, 180, { b = 28, t = 24, h = 13, wand = bunt[i % 5 + 1], dach = dach[(i + 2) % 5 + 1], kunde = true })
		baum(x + 24, -215)
	end
	bewohner("Rennleiter Rudi", CFrame.new(18, 0.4, -178) * CFrame.Angles(0, math.pi, 0), 6, 1, "kappe", "job:rennen", "Rennen starten")
	for _, s in { -15, 15 } do
		saeule("Zielpfosten", 18, 1.2, Vector3.new(26, 9, -160 + s), WEISS)
	end
	schild("START / ZIEL", Vector3.new(30, 4, 0.6), CFrame.new(26, 16, -160) * CFrame.Angles(0, math.rad(90), 0), rgb(30, 30, 35))
	schild("START / ZIEL", Vector3.new(30, 4, 0.6), CFrame.new(26.7, 16, -160) * CFrame.Angles(0, math.rad(-90), 0), rgb(30, 30, 35))
	for i, p in {
		{ 90, -160 }, { 160, -160 }, { 160, -80 }, { 160, 0 }, { 80, 0 }, { 0, 0 }, { 0, 80 }, { 0, 160 },
		{ -80, 160 }, { -160, 160 }, { -160, 80 }, { -160, 0 }, { -160, -80 }, { -160, -160 }, { -80, -160 }, { 26, -160 },
	} do
		punkt("Kontrollpunkt", Vector3.new(p[1], 3, p[2])):SetAttribute("Nr", i)
	end

	---------------------------------------------------------------- Taxi
	gruppe("Taxistand")
	bewohner("Taxichefin Tina", CFrame.new(20, 0.4, 32) * CFrame.Angles(0, math.rad(90), 0), 7, 3, "", "job:taxi", "Taxi fahren")
	schild("TAXI", Vector3.new(8, 3, 0.6), CFrame.new(21, 9.5, 40) * CFrame.Angles(0, math.rad(90), 0), rgb(240, 180, 30))
	saeule("Pfosten", 8, 0.6, Vector3.new(21, 4, 40), rgb(60, 65, 75), M.Metal)
	for _, p in {
		{ -17, -80 }, { 17, -110 }, { -80, -17 }, { 110, -17 }, { -110, 17 }, { 143, 80 }, { -143, 110 }, { 60, 143 },
		{ -60, 143 }, { 110, -177 }, { -90, -177 }, { 177, -70 }, { 177, 60 }, { -177, 90 }, { 40, 177 },
	} do
		punkt("Taxipunkt", Vector3.new(p[1], 0.4, p[2]))
	end

	---------------------------------------------------------------- Strand (Süd)
	gruppe("Strand")
	haus(70, 558, 0, { b = 30, t = 26, h = 13, wand = rgb(255, 250, 235), dach = rgb(70, 190, 200), offen = true, id = "strandhaus" })
	for _, p in { { -120, 615 }, { -30, 618 }, { 20, 614 }, { 120, 616 }, { 180, 612 } } do
		palme(p[1], -1.4, p[2])
	end
	for i = 0, 11 do
		teil("Steg", Vector3.new(12, 0.6, 7.6), CFrame.new(-80, 0.3, 598 + i * 8), HOLZ, M.WoodPlanks)
		if i % 3 == 2 then
			for _, s in { -5.5, 5.5 } do
				saeule("Pfahl", 24, 1.2, Vector3.new(-80 + s, -10, 598 + i * 8), STAMM, M.Wood)
			end
		end
	end
	for i, f in { rgb(255, 100, 90), rgb(90, 180, 255), rgb(255, 210, 80) } do
		local x = -20 + i * 24
		saeule("Schirmstock", 9, 0.4, Vector3.new(x, 3, 622), WEISS)
		saeule("Schirm", 0.6, 11, Vector3.new(x, 7.6, 622), f, M.Fabric)
		teil("Handtuch", Vector3.new(4, 0.1, 8), CFrame.new(x + 5, -1.33, 622), f, M.Fabric)
	end
	-- Rampen, damit Autos vom Strand zurückkommen
	teil("Rampe", Vector3.new(24, 1.4, 12), CFrame.new(-140, -0.7, 606) * CFrame.Angles(0, math.pi, 0), rgb(240, 220, 160), M.Sand, "WedgePart")
	gegenstand("Wasserball", Vector3.one * 4, Vector3.new(0, 2, 616), rgb(255, 110, 150), M.SmoothPlastic, true)

	-- Eisstand und Badegäste
	teil("Wagen", Vector3.new(9, 4, 5), CFrame.new(-14, 2, 574), WEISS)
	teil("Wagen", Vector3.new(10, 0.6, 7), CFrame.new(-14, 8, 574), rgb(255, 130, 170))
	for _, s in { -4.4, 4.4 } do
		saeule("Pfosten", 4, 0.4, Vector3.new(-14 + s, 6, 576), WEISS)
	end
	bewohner("Eismann Enzo", CFrame.new(-4, 0, 574) * CFrame.Angles(0, math.pi, 0), 2, 7, "propeller", "job:eis", "Eis verkaufen")
	for i, x in { -330, -240, -160, -110, 30, 110, 170, 250, 340 } do
		local cf = CFrame.new(x, -1.4, 618) * CFrame.Angles(0, i, 0)
		bewohner("Badegast", cf, i % 8 + 1, (i * 3) % 8 + 1, "")
		teil("Handtuch", Vector3.new(4, 0.1, 8), CFrame.new(x + 5, -1.33, 620), bunt[i % 5 + 1], M.Fabric)
		punkt("Strandgast", Vector3.new(x, 1.1, 618))
	end

	---------------------------------------------------------------- Villa, Gartenhütte, Feuerwehr (West)
	gruppe("Westen")
	haus(-240, -55, -90, { b = 46, t = 30, h = 17, wand = rgb(215, 60, 50), dach = rgb(80, 80, 90), flach = true, titel = "FEUERWEHR" })
	saeule("Turm", 32, 9, Vector3.new(-262, 16, -88), rgb(200, 55, 45), M.Brick)
	bewohner("Feuerwehrfrau Fanny", CFrame.new(-212, 0, -38) * CFrame.Angles(0, math.rad(-90), 0), 3, 1, "kappe", "job:feuer", "Feuer löschen")
	haus(-220, 90, -90, { b = 44, t = 36, h = 22, wand = rgb(250, 245, 235), dach = rgb(190, 150, 70), offen = true, flach = true, id = "villa" })
	teil("Poolrand", Vector3.new(22, 0.8, 32), CFrame.new(-222, 0.2, 140), BETON, M.Marble)
	teil("Pool", Vector3.new(18, 0.2, 28), CFrame.new(-222, 0.7, 140), rgb(80, 190, 240), M.Glass)
	haus(-215, -130, -90, { b = 20, t = 18, h = 11, wand = rgb(175, 130, 85), dach = rgb(80, 130, 80), offen = true, id = "huette" })
	for _, p in { { -245, -165 }, { -200, -170 }, { -245, 40 }, { -200, 175 }, { -245, 190 }, { -190, 30 } } do
		baum(p[1], p[2], 1.2)
	end

	---------------------------------------------------------------- Dörfer an den Landstraßen
	gruppe("Doerfer")
	for i, d in {
		{ -330, 48, 0 }, { -410, 48, 0 }, { -330, -48, 180 }, { -410, -48, 180 }, { 310, -48, 180 }, { 390, -48, 180 },
		{ 48, 330, 90 }, { 48, 410, 90 }, { -48, 330, -90 }, { -48, 410, -90 }, { -48, -330, -90 }, { -48, -410, -90 },
		{ 250, 455, 180 }, { 330, 455, 180 }, { -200, 455, 180 }, { 455, 250, -90 }, { -455, 200, 90 }, { -455, 280, 90 },
	} do
		haus(d[1], d[2], d[3], { b = 26, t = 22, h = 12, wand = bunt[i % 5 + 1], dach = dach[i * 2 % 5 + 1], kunde = true })
	end

	---------------------------------------------------------------- Bergland (Nordwesten)
	gruppe("Bergland")
	for i = 0, 13 do
		local farbe = if i < 9 then rgb(120 + i * 6, 116 + i * 6, 106 + i * 6) else rgb(240, 245, 250)
		saeule("Fels", 5, 232 - i * 15, Vector3.new(-330 + i * 0.7, 2.5 + i * 5, -340 + i * 0.5), farbe, M.Rock)
	end
	for i = 0, 5 do
		saeule("Fels", 5, 90 - i * 13, Vector3.new(-430, 2.5 + i * 5, -215), rgb(125 + i * 7, 121 + i * 7, 111 + i * 7), M.Rock)
	end
	saeule("Fahnenmast", 16, 0.6, Vector3.new(-316, 78, -328), WEISS)
	teil("Fahne", Vector3.new(7, 4, 0.2), CFrame.new(-312.3, 84, -328), rgb(235, 80, 70), M.Fabric)
	haus(-185, -330, -90, { b = 28, t = 24, h = 13, wand = rgb(150, 105, 70), dach = rgb(230, 235, 240), offen = true, id = "berghuette" })
	for _, t in { { -150, -290 }, { -190, -380 }, { -130, -390 }, { -200, -270 }, { -110, -270 }, { -160, -450 }, { -110, -440 }, { -460, -290 }, { -460, -400 } } do
		baum(t[1], t[2], 1.15)
	end

	---------------------------------------------------------------- Wald und Sägewerk (Norden)
	gruppe("Wald")
	haus(66, -262, 90, { b = 28, t = 24, h = 13, wand = rgb(160, 115, 75), dach = rgb(90, 110, 80), titel = "SÄGEWERK" })
	bewohner("Holzfäller Holger", CFrame.new(30, 0, -246) * CFrame.Angles(0, math.rad(90), 0), 2, 1, "kappe", "job:holz", "Holz holen")
	teil("Obstkiste", Vector3.new(12, 0.6, 10), CFrame.new(32, 0.3, -272), HOLZ, M.WoodPlanks)
	for i = 0, 4 do
		local k = saeule("Stapel", 9, 1.8, Vector3.zero, STAMM, M.Wood)
		k.CFrame = CFrame.new(32, 1.5 + math.floor(i / 3) * 1.6, -274 + (i % 3) * 1.9 + math.floor(i / 3))
	end
	punkt("Ablage", Vector3.new(32, 2, -272), "holz")
	for ix = 0, 6 do
		for iz = 0, 6 do
			-- Feste "Unordnung", damit der Wald nicht wie ein Raster aussieht
			local dx, dz = (ix * 7 + iz * 13) % 11 - 5, (ix * 5 + iz * 3) % 13 - 6
			local x, z = 50 + ix * 26 + dx, -306 - iz * 27 + dz
			baum(x, z, 1 + ((ix * 3 + iz) % 4) * 0.12)
			if (ix + iz * 2) % 4 == 0 then
				punkt("Holzpunkt", Vector3.new(x + 9, 1.5, z + 9))
			end
		end
	end

	---------------------------------------------------------------- Flughafen (Nordosten)
	gruppe("Flughafen")
	teil("Strasse", Vector3.new(40, 0.3, 230), CFrame.new(440, 0, -350), ASPHALT, M.Asphalt)
	for i = -4, 4 do
		teil("Linie", Vector3.new(1.4, 0.1, 14), CFrame.new(440, 0.2, -350 + i * 24), WEISS).CanCollide = false
	end
	teil("Vorplatz", Vector3.new(130, 0.3, 90), CFrame.new(345, 0.01, -365), rgb(160, 160, 165), M.Concrete)
	teil("Strasse", Vector3.new(196, 0.3, 20), CFrame.new(388, 0.02, -225), ASPHALT, M.Asphalt)
	haus(330, -275, 180, { b = 74, t = 32, h = 19, wand = rgb(225, 235, 245), dach = rgb(70, 110, 160), flach = true, titel = "FLUGHAFEN" })
	saeule("Turm", 46, 10, Vector3.new(272, 23, -300), rgb(225, 225, 230), M.Concrete)
	saeule("Kanzel", 8, 17, Vector3.new(272, 49, -300), rgb(120, 190, 230), M.Glass)
	saeule("Dach", 1.5, 19, Vector3.new(272, 53.5, -300), rgb(70, 110, 160))
	-- Flugzeug, Nase nach Osten
	local f = CFrame.new(350, 9, -380)
	teil("Rumpf", Vector3.new(56, 11, 11), f, WEISS).Shape = Enum.PartType.Cylinder
	kugel("Nase", 11, (f * CFrame.new(28, 0, 0)).Position, WEISS)
	kugel("Heck", 11, (f * CFrame.new(-28, 0, 0)).Position, rgb(235, 110, 60))
	teil("Fluegel", Vector3.new(11, 1, 66), f * CFrame.new(2, -2, 0), rgb(235, 110, 60))
	teil("Fluegel", Vector3.new(7, 1, 26), f * CFrame.new(-27, 3, 0), rgb(235, 110, 60))
	teil("Leitwerk", Vector3.new(8, 14, 1), f * CFrame.new(-28, 9, 0), rgb(235, 110, 60))
	for i = -4, 4 do
		teil("Fenster", Vector3.new(2, 2, 11.2), f * CFrame.new(i * 5, 1.6, 0), rgb(110, 170, 210), M.Glass)
	end
	for _, r in { { 20, 0 }, { -6, 7 }, { -6, -7 } } do
		teil("Reifen", Vector3.new(3, 4, 1.4), CFrame.new(350 + r[1], 2, -380 + r[2]), rgb(40, 42, 48))
	end
	teil("Kofferwagen", Vector3.new(11, 1, 8), CFrame.new(322, 1, -362), rgb(250, 200, 60), M.Metal)
	punkt("Ablage", Vector3.new(322, 3, -362), "koffer")
	bewohner("Pilotin Petra", CFrame.new(300, 0, -246) * CFrame.Angles(0, math.pi, 0), 5, 5, "kappe", "job:koffer", "Koffer verladen")
	for i = 0, 11 do
		punkt("Kofferpunkt", Vector3.new(310 + (i % 6) * 11, 1.6, -248 + math.floor(i / 6) * 8))
	end

	---------------------------------------------------------------- Gärtnerei und Windräder (Osten)
	gruppe("Bauernland")
	teil("Glashaus", Vector3.new(44, 12, 22), CFrame.new(330, 6, 50), rgb(190, 235, 225), M.Glass).Transparency = 0.45
	bewohner("Gärtnerin Gerda", CFrame.new(300, 0, 34), 4, 4, "", "job:blumen", "Blumen gießen")
	schild("GÄRTNEREI", Vector3.new(20, 4, 0.6), CFrame.new(330, 14, 38.5), rgb(70, 150, 80))
	for r = 0, 3 do
		teil("Beet", Vector3.new(70, 0.8, 6), CFrame.new(335, 0.2, 80 + r * 14), rgb(120, 82, 52), M.Ground)
		for c = 0, 4 do
			punkt("Blumenbeet", Vector3.new(307 + c * 14, 1.6, 80 + r * 14))
		end
	end
	for i, w in { { 420, 90 }, { 440, 170 }, { 300, 190 }, { 380, 210 } } do
		saeule("Windmast", 52, 3, Vector3.new(w[1], 26, w[2]), WEISS)
		kugel("Nabe", 4.5, Vector3.new(w[1], 52, w[2] - 2.5), WEISS)
		for k = 0, 2 do
			teil("Blatt", Vector3.new(2.6, 24, 0.5), CFrame.new(w[1], 52, w[2] - 3.5) * CFrame.Angles(0, 0, k * math.pi * 2 / 3 + i) * CFrame.new(0, 13, 0), WEISS)
		end
	end

	---------------------------------------------------------------- Seedorf (Südosten)
	gruppe("Seedorf")
	saeule("Ufer", 0.5, 158, Vector3.new(340, 0.05, 330), rgb(225, 205, 150), M.Sand)
	saeule("See", 0.4, 146, Vector3.new(340, 0.2, 330), rgb(70, 160, 220), M.Glass)
	teil("Steg", Vector3.new(9, 1, 56), CFrame.new(340, 1, 278), HOLZ, M.WoodPlanks)
	teil("Rampe", Vector3.new(9, 1.2, 6), CFrame.new(340, 0.6, 247.5), HOLZ, M.WoodPlanks, "WedgePart")
	punkt("Angelplatz", Vector3.new(340, 4, 301))
	bewohner("Angler Anton", CFrame.new(326, 0.3, 244), 1, 5, "zylinder", "job:angeln", "Angeln")
	saeule("Insel", 1.4, 22, Vector3.new(370, 0.5, 365), GRAS, M.Grass)
	baum(370, 365, 0.9)
	haus(222, 330, -90, { b = 32, t = 28, h = 13, wand = rgb(215, 235, 245), dach = rgb(50, 90, 140), offen = true, id = "seehaus" })
	for _, t in { { 430, 270 }, { 440, 380 }, { 260, 250 }, { 250, 410 }, { 400, 420 }, { 200, 280 }, { 200, 390 } } do
		baum(t[1], t[2], 1.1)
	end

	---------------------------------------------------------------- Post und Bus (Süden)
	gruppe("Suedstadt")
	haus(62, 235, 90, { b = 32, t = 26, h = 14, wand = rgb(255, 215, 90), dach = rgb(200, 60, 50), flach = true, titel = "POSTAMT" })
	bewohner("Postbotin Paula", CFrame.new(38, 0, 215) * CFrame.Angles(0, math.rad(90), 0), 3, 3, "kappe", "job:post", "Pakete zustellen")
	haus(-62, 235, -90, { b = 32, t = 26, h = 14, wand = rgb(200, 220, 235), dach = rgb(60, 110, 180), flach = true, titel = "BUSBAHNHOF" })
	bewohner("Busfahrer Bernd", CFrame.new(-38, 0, 215) * CFrame.Angles(0, math.rad(-90), 0), 1, 5, "kappe", "job:bus", "Bus fahren")
	for i, h in { { 17, 100 }, { 60, 177 }, { 177, 100 }, { 177, -100 }, { 60, -177 }, { -60, -177 }, { -177, -100 }, { -300, 17 }, { -177, 60 }, { -17, 300 } } do
		saeule("Haltestellenmast", 9, 0.4, Vector3.new(h[1], 4.5, h[2]), rgb(60, 65, 75), M.Metal)
		saeule("Haltestellenschild", 0.4, 3, Vector3.new(h[1], 9.2, h[2]), rgb(255, 210, 60))
		punkt("Haltestelle", Vector3.new(h[1], 1, h[2])):SetAttribute("Nr", i)
	end
	bewohner("Rallye-Rosi", CFrame.new(24, 0, 478) * CFrame.Angles(0, math.pi, 0), 7, 8, "wikinger", "job:rallye", "Inselrallye starten")
	for i, r in {
		{ 250, 500 }, { 500, 500 }, { 500, 250 }, { 500, 0 }, { 500, -250 }, { 500, -500 }, { 250, -500 }, { 0, -500 },
		{ -250, -500 }, { -500, -500 }, { -500, -250 }, { -500, 0 }, { -500, 250 }, { -500, 500 }, { -250, 500 }, { 0, 500 },
	} do
		punkt("Rallyepunkt", Vector3.new(r[1], 3, r[2])):SetAttribute("Nr", i)
	end

	---------------------------------------------------------------- Kirmes (Südwesten)
	gruppe("Kirmes")
	teil("Platz", Vector3.new(210, 0.3, 170), CFrame.new(-330, 0.05, 330), rgb(225, 210, 175), M.Pebble)
	local rad = CFrame.new(-330, 36, 370)
	for _, s in { -1, 1 } do
		teil("Radstuetze", Vector3.new(2, 40, 2), CFrame.new(-330 + s * 9, 18, 374) * CFrame.Angles(0, 0, s * 0.45), rgb(90, 100, 190))
	end
	for i = 0, 11 do
		local w = i / 12 * math.pi * 2
		teil("Speiche", Vector3.new(0.8, 29, 0.8), rad * CFrame.Angles(0, 0, w) * CFrame.new(0, 14.5, 0), WEISS)
		teil("Radkranz", Vector3.new(15.4, 1, 1), rad * CFrame.Angles(0, 0, w + math.pi / 12) * CFrame.new(0, 28.2, 0), rgb(235, 90, 120))
		local g = (rad * CFrame.Angles(0, 0, w) * CFrame.new(0, 29, 0)).Position
		teil("Gondel", Vector3.new(6, 4, 6), CFrame.new(g.X, g.Y - 3, g.Z), bunt[i % 5 + 1])
	end
	for i, z in { { -400, 290 }, { -400, 340 }, { -260, 290 }, { -260, 340 } } do
		for k = 0, 4 do
			saeule("Zelt", 3, 26 - k * 5.5, Vector3.new(z[1], 9 + k * 3, z[2]), if k % 2 == 0 then rgb(225, 60, 60) else WEISS, M.Fabric)
		end
		for k = 0, 5 do
			local w = k / 6 * math.pi * 2
			saeule("Stange", 8, 0.7, Vector3.new(z[1] + math.cos(w) * 12, 4, z[2] + math.sin(w) * 12), WEISS)
		end
		if i == 1 then
			schild("KIRMES", Vector3.new(26, 6, 0.8), CFrame.new(-330, 14, 250), rgb(225, 60, 120))
		end
	end
	for _, s in { -12, 12 } do
		saeule("Pfosten", 16, 1, Vector3.new(-330 + s, 8, 250.8), WEISS)
	end
	for i = 0, 5 do
		local x, z = -355 + (i % 3) * 25, 290 + math.floor(i / 3) * 22
		saeule("Rahmen", 1.6, 13, Vector3.new(x, 0.9, z), rgb(60, 65, 75))
		saeule("Trampolin", 0.4, 11.4, Vector3.new(x, 1.8, z), bunt[i % 5 + 1], M.Fabric):AddTag("Trampolin")
	end

	-- Fahrgäste gibt es jetzt auch auf dem Land
	for _, t in {
		{ 19, -300 }, { -19, -440 }, { 19, 370 }, { -19, 440 }, { -290, -19 }, { -440, 19 }, { 290, 19 }, { 440, -19 },
		{ 300, -240 }, { 481, 300 }, { -481, 330 }, { 250, 481 }, { -330, 245 }, { 481, -200 }, { -250, -481 },
	} do
		punkt("Taxipunkt", Vector3.new(t[1], 0, t[2]))
	end

	---------------------------------------------------------------- Versteckte goldene Enten
	gruppe("Enten")
	ente(-80, 9.8, -80 + 3.5) -- Brunnenschale
	ente(-60, 13.9, -112) -- Podest der Rutsche
	ente(40, 15.5, -56) -- Dach der Pizzeria
	ente(80, 0.6, -92) -- Gasse hinter dem Autohaus
	ente(-80, 0.6, 684) -- Ende des Stegs
	ente(-321, 70, -334) -- Berggipfel
	ente(118, 1.3, 96) -- im Müllcontainer
	ente(250, 0, -60) -- hinter der Scheune
	ente(222, 0, -112) -- neben dem Silo
	ente(-134, 0.6, 134) -- Wohnviertel, Ecke
	ente(56, 0.6, 137) -- hinter dem Tor
	ente(-250, 0, 140) -- hinter dem Pool
	ente(-85, 0, -240) -- Vorstadt, hinter den Häusern
	ente(185, -1.4, 615) -- Palme am Südoststrand
	ente(-618, -1.4, -618) -- einsame Strandecke
	ente(370, 1.2, 357) -- Insel im See
	ente(-430, 30, -215) -- kleiner Berg
	ente(190, 0, -470) -- hinten im Wald
	ente(350, 0.2, -395) -- unter dem Flugzeug
	ente(330, 20.5, -275) -- Dach vom Flughafen
	ente(-330, 0.2, 374) -- unter dem Riesenrad
	ente(330, 0, 64) -- hinter dem Glashaus
	ente(-262, 0, -98) -- hinter dem Feuerwehrturm
	ente(620, -1.4, 0) -- Oststrand
	ente(-90, 0, 235) -- hinter dem Busbahnhof

	return stadt
end

return Welt
