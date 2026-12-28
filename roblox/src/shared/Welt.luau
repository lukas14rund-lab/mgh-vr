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
local BETON, ASPHALT, GRAS = rgb(185, 185, 180), rgb(70, 72, 78), rgb(98, 148, 74)

-- Bebaute Flächen und Bäume, damit die Siedlungen nichts überbauen
type Kreis = { x: number, z: number, r: number, gruppe: string }
local belegt: { Kreis } = {}
local aufKarte = true -- lose Bäume in der Landschaft fehlen auf der Karte, sonst wird sie zu voll

---------------------------------------------------------------- Landschaft
-- Die Insel ist eine Vereinigung runder Flächen: daraus ergeben sich Buchten und Halbinseln.
local LAND = {
	{ 0, 0, 1000 }, { -820, -620, 480 }, { 200, -980, 380 }, { 900, -560, 430 }, { 1000, 150, 330 }, { 640, 620, 430 },
	{ -720, 560, 420 }, { -1000, 0, 300 }, { -1420, 745, 110 },
	{ -320, -880, 150 }, { -200, -930, 150 }, { 480, -900, 150 },
	-- Winterinsel im Osten, nur über die Klappbrücke zu erreichen
	{ 2010, 150, 370 }, { 2350, 0, 430 }, { 2200, 420, 300 }, { 2130, -260, 290 },
}

-- Hier bleibt es eben: x, z, Radius. Drumherum steigt das Gelände langsam an.
local EBEN = {
	{ 0, 0, 345 }, { -820, -620, 180 }, { 250, -900, 170 }, { 900, -560, 200 }, { 820, 60, 165 }, { 640, 620, 155 }, { -650, 560, 165 },
	{ 1980, 220, 190 },
}
local UEBERGANG = 240
-- Der große Berg der Winterinsel: oben eine flache Kuppe, rundherum fast gleichmäßig steil
local BERG = { x = 2350, z = 0, fuss = 300, kuppe = 45, hoch = 100 }
-- Klappbrücke: Mitte, Höhe der Fahrbahn, Länge eines Flügels, halbe Breite
local BRUECKE = { x = 1484, z = 150, y = 9, fluegel = 34, halb = 11, west = 1318, ost = 1652 }
-- Gebiete werden erst flach gebaut und dann verschoben; nur wer direkt an seinem Platz baut, braucht die Höhe
local mitGelaende = false

local function sanft(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Kreuzungen außerhalb der Stadt: dort liegt das Gelände waagerecht, damit die Straßen ohne Kante zusammentreffen
local KREUZUNGEN = {
	-- Kehren des Serpentinenwegs zuerst: Was weiter hinten steht, setzt sich durch
	{ -630, -130 }, { -775, -205 }, { -638, -298 }, { -745, -378 },
	{ -40, -450 }, { -480, -480 }, { 480, -400 }, { 450, -40 }, { 60, 430 }, { -450, 50 }, { 380, 470 }, { -420, 500 }, { -700, -30 },
	{ 0, 700 }, { 420, 780 }, { -480, 810 }, { 650, -820 }, { -560, -860 }, { 1010, -230 }, { -80, -1080 }, { -1120, 0 }, { -1000, 480 },
	{ 1070, 60 }, { 1760, 150 }, { 2400, 370 },
}

-- Höhe der Hügel ohne Kreuzungen (nie unter 0) und wie hoch es an dieser Stelle höchstens sein darf
local function huegelhoehe(x: number, z: number): (number, number)
	local tiefe = 0 -- Abstand zur Küste
	for _, l in LAND do
		tiefe = math.max(tiefe, l[3] - math.sqrt((x - l[1]) ^ 2 + (z - l[2]) ^ 2))
	end
	local anteil = sanft((tiefe - 95) / UEBERGANG)
	for _, e in EBEN do
		if anteil == 0 then
			return 0, 0
		end
		anteil *= sanft((math.sqrt((x - e[1]) ^ 2 + (z - e[2]) ^ 2) - e[3]) / UEBERGANG)
	end
	local welle = 0.5 + 0.25 * (math.sin(x * 0.0095 + z * 0.0035 + 1.3) + math.sin(z * 0.0105 - x * 0.004 + 0.4))
	-- Die Winterinsel hat neben dem Berg nur sanfte Wellen
	local staerke = if x > 1500 then 12 else 31
	return anteil * staerke * welle, anteil * staerke
end

-- Eine Kreuzung liegt nur so hoch, wie es rundherum überall erlaubt ist, sonst wäre sie schief
local kreuzungshoehe: { number } = {}
for i, k in KREUZUNGEN do
	local hier = huegelhoehe(k[1], k[2])
	for ring = 45, 90, 45 do
		for w = 0, 11 do
			local _, grenze = huegelhoehe(k[1] + ring * math.cos(w * math.pi / 6), k[2] + ring * math.sin(w * math.pi / 6))
			hier = math.min(hier, grenze)
		end
	end
	kreuzungshoehe[i] = hier
end

local function wunschhoehe(x: number, z: number): number
	local h, grenze = huegelhoehe(x, z)
	for i, k in KREUZUNGEN do
		local d = math.sqrt((x - k[1]) ^ 2 + (z - k[2]) ^ 2)
		if d < 260 then
			local hier = kreuzungshoehe[i]
			h = hier + (h - hier) * sanft((d - 70) / 190)
		end
	end
	-- Nie über die Grenze: So bleiben Strand und Gebiete frei
	local t = math.clamp((BERG.fuss - math.sqrt((x - BERG.x) ^ 2 + (z - BERG.z) ^ 2)) / (BERG.fuss - BERG.kuppe), 0, 1)
	return math.min(h, grenze) + BERG.hoch * (0.8 * t + 0.2 * sanft(t))
end

-- Der Boden besteht aus Dreiecken auf einem Gitter. Alles richtet sich nach genau diesen
-- Dreiecken, damit nichts schwebt oder im Boden steckt.
local FELD = 60
local ecken: { [number]: number } = {}
local function ecke(i: number, k: number): number
	local nr = (i + 500) * 1000 + k + 500
	local h = ecken[nr]
	if not h then
		h = wunschhoehe(i * FELD, k * FELD)
		ecken[nr] = h
	end
	return h
end

local function hoehe(x: number, z: number): number
	if not mitGelaende then
		return 0
	end
	local i, k = math.floor(x / FELD), math.floor(z / FELD)
	local u, v = x / FELD - i, z / FELD - k
	local a, d = ecke(i, k), ecke(i + 1, k + 1)
	if u > v then
		local b = ecke(i + 1, k)
		return a + (b - a) * u + (d - b) * v
	end
	local c = ecke(i, k + 1)
	return a + (c - a) * v + (d - c) * u
end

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
	local f = Figur.baue(Config.FigurFarben[(haut * 3 + anzug * 2) % #Config.FigurFarben + 1])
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

local LAUB = { rgb(74, 122, 52), rgb(88, 136, 60), rgb(64, 110, 50), rgb(104, 142, 62), rgb(82, 126, 70) }
local TANNE = { rgb(42, 84, 56), rgb(50, 94, 60), rgb(38, 76, 50) }

local function baum(x: number, z: number, groesse: number?, art: string?)
	local g = groesse or 1
	-- Aussehen hängt nur vom Ort ab: jeder Baum anders, aber bei jedem Bau gleich
	local y = hoehe(x, z)
	local wurf = math.floor(math.abs(x * 7 + z * 13)) % 97
	table.insert(belegt, { x = x, z = z, r = 4, gruppe = ordner.Name })
	if art == "tanne" then
		saeule("Stamm", 5 * g, 1.5 * g, Vector3.new(x, y + 2.5 * g, z), rgb(92, 66, 46), M.Wood)
		-- Viele dünne Lagen, abwechselnd breiter und schmaler: ergibt Zweige statt Stufen
		for i = 0, 8 do
			local breite = (10.2 - i * 1.12) * (if i % 2 == 0 then 1 else 0.84) * g
			local k = saeule(if i == 0 and aufKarte then "Krone" else "Laub", 1.55 * g, breite, Vector3.zero, TANNE[(wurf + i * 2) % 3 + 1], M.LeafyGrass)
			-- Jede Lage leicht schief
			k.CFrame = CFrame.new(x, y + (3.8 + i * 1.49) * g, z) * CFrame.Angles(math.sin(i * 2 + wurf) * 0.09, 0, math.cos(i * 3 + wurf) * 0.09) * AUFRECHT
			k.CanCollide = false
			k.CastShadow = i % 3 == 0
			if i % 2 == 1 then
				k:SetAttribute("Schnee", true)
			end
		end
		return
	end
	local birke = wurf % 5 == 0
	local rinde = if birke then rgb(222, 218, 205) else rgb(98, 72, 50)
	local dreh = CFrame.new(x, y, z) * CFrame.Angles(0, wurf, 0)
	saeule("Stamm", 6 * g, 1.7 * g, Vector3.new(x, y + 2.6 * g, z), rinde, M.Wood)
	saeule("Stamm", 6 * g, 1.2 * g, Vector3.new(x, y + 8 * g, z), rinde, M.Wood)
	for _, seite in { -1, 1 } do
		local ast = saeule("Ast", 5.5 * g, 0.6 * g, Vector3.zero, rinde, M.Wood)
		ast.CFrame = dreh * CFrame.new(seite * 1.6 * g, 7.6 * g, 0) * CFrame.Angles(0, 0, -seite * 0.8) * AUFRECHT
		ast.CanCollide = false
	end
	for i, k in { { 0, 12, 0, 9 }, { 3.4, 10, 1, 6.6 }, { -3.3, 10.4, -1.2, 6.8 }, { 0.8, 10.2, -3.3, 6.2 }, { -0.8, 10.6, 3.3, 6.4 }, { 0.6, 15.4, 0.4, 5.6 } } do
		local ort = dreh * CFrame.new(k[1] * g, k[2] * g, k[3] * g)
		local krone = kugel(if i == 1 and aufKarte then "Krone" else "Laub", k[4] * g, ort.Position, LAUB[(wurf + i) % #LAUB + 1], M.LeafyGrass)
		krone.CanCollide = false
		krone.CastShadow = i <= 3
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

local lampenOrte: { Vector3 } = {}
local function lampe(x: number, z: number, boden: number?)
	table.insert(lampenOrte, Vector3.new(x, 0, z))
	local y = boden or hoehe(x, z)
	saeule("Mast", 14, 0.6, Vector3.new(x, y + 6, z), rgb(60, 65, 75), M.Metal)
	local k = kugel("Lampe", 2, Vector3.new(x, y + 13.5, z), rgb(255, 240, 190))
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

local function schneemann(x: number, z: number, nr: number)
	local y = hoehe(x, z)
	local cf = CFrame.new(x, y, z) * CFrame.Angles(0, nr, 0)
	local SCHNEE = rgb(250, 252, 255)
	for _, k in { { 4.2, 1.7 }, { 3, 4.5 }, { 2.1, 6.6 } } do
		kugel("Schneemann", k[1], (cf * CFrame.new(0, k[2], 0)).Position, SCHNEE, M.Snow)
	end
	teil("Schneemann", Vector3.new(0.35, 0.35, 1.5), cf * CFrame.new(0, 6.6, -1.5), rgb(240, 130, 40))
	for _, s in { -1, 1 } do
		kugel("Schneemann", 0.3, (cf * CFrame.new(s * 0.45, 7, -0.95)).Position, rgb(25, 25, 30))
		teil("Schneemann", Vector3.new(2.6, 0.25, 0.25), cf * CFrame.new(s * 2.3, 5, 0) * CFrame.Angles(0, 0, s * 0.45), STAMM, M.Wood)
	end
	saeule("Schneemann", 0.2, 2.6, (cf * CFrame.new(0, 7.6, 0)).Position, rgb(35, 35, 40))
	saeule("Schneemann", 1.5, 1.7, (cf * CFrame.new(0, 8.4, 0)).Position, rgb(35, 35, 40))
	table.insert(belegt, { x = x, z = z, r = 3, gruppe = ordner.Name })
end

-- Großer Weihnachtsbaum mit bunten Kugeln und Stern
local function christbaum(x: number, z: number)
	baum(x, z, 2, "tanne")
	local y = hoehe(x, z)
	for i = 0, 26 do
		local h = i / 26
		local w = i * 2.4
		local r = (10.4 - h * 8.4)
		local k = kugel("Christbaumkugel", 1.3, Vector3.new(x + math.cos(w) * r, y + 7.5 + h * 22, z + math.sin(w) * r), ({ rgb(230, 50, 50), rgb(255, 205, 70), rgb(70, 140, 240), rgb(230, 80, 180) })[i % 4 + 1], M.Neon)
		k.CanCollide = false
	end
	for i = 0, 1 do
		local stern = teil("Stern", Vector3.new(3, 3, 0.6), CFrame.new(x, y + 34.5, z) * CFrame.Angles(0, 0, i * math.pi / 4), rgb(255, 215, 80), M.Neon)
		stern.CanCollide = false
	end
end

type HausOpt = {
	b: number, t: number, h: number, wand: Color3, dach: Color3,
	stoff: Enum.Material?, garten: boolean?,
	offen: boolean?, flach: boolean?, titel: string?, id: string?, kunde: boolean?,
}

-- offen = begehbar mit Türöffnung; sonst massiver Klotz mit aufgesetzter Tür
local function haus(x: number, z: number, drehung: number, o: HausOpt): CFrame
	local b, t, h = o.b, o.t, o.h
	local dreh = CFrame.Angles(0, math.rad(drehung), 0)
	local vorn = dreh * Vector3.new(0, 0, -t / 2 - 2)
	-- Am Hang richtet sich das Haus nach Mitte und Haustür, je nachdem was höher liegt
	local grund = math.max(hoehe(x, z), hoehe(x + vorn.X, z + vorn.Z))
	local basis = CFrame.new(x, 0.5 + grund, z) * dreh
	-- Wie viel der Boden an einer Stelle neben dem Haus tiefer oder höher liegt
	local function dy(px: number, pz: number): number
		local q = dreh * Vector3.new(px, 0, pz)
		return hoehe(x + q.X, z + q.Z) - grund
	end
	local function w(name: string, gr: Vector3, px: number, py: number, pz: number, farbe: Color3, material: Enum.Material?): any
		return teil(name, gr, basis * CFrame.new(px, py, pz), farbe, material)
	end
	table.insert(belegt, { x = x, z = z, r = math.sqrt(b * b + t * t) / 2, gruppe = ordner.Name })
	local stoff = o.stoff or M.Plaster
	w("Sockel", Vector3.new(b + 0.8, 1.3, t + 0.8), 0, -0.2, 0, rgb(140, 135, 128), M.Cobblestone)
	if grund > 0 then
		w("Fundament", Vector3.new(b + 0.6, 6, t + 0.6), 0, -3.6, 0, rgb(125, 120, 114), M.Cobblestone)
	end
	w("Stufe", Vector3.new(8, 0.5, 2), 0, -0.2, -t / 2 - 1.2, BETON, M.Concrete)
	if o.offen then
		w("Boden", Vector3.new(b - 2, 0.2, t - 2), 0, 0.2, 0, HOLZ, M.WoodPlanks)
		w("Wand", Vector3.new(b, h, 1), 0, h / 2, t / 2 - 0.5, o.wand, stoff)
		w("Wand", Vector3.new(1, h, t - 2), b / 2 - 0.5, h / 2, 0, o.wand, stoff)
		w("Wand", Vector3.new(1, h, t - 2), -b / 2 + 0.5, h / 2, 0, o.wand, stoff)
		local seite = (b - 7) / 2
		w("Wand", Vector3.new(seite, h, 1), -(3.5 + seite / 2), h / 2, -t / 2 + 0.5, o.wand, stoff)
		w("Wand", Vector3.new(seite, h, 1), 3.5 + seite / 2, h / 2, -t / 2 + 0.5, o.wand, stoff)
		w("Wand", Vector3.new(7, h - 8.5, 1), 0, h - (h - 8.5) / 2, -t / 2 + 0.5, o.wand, stoff)
		local l = w("Deckenlampe", Vector3.new(3, 0.3, 3), 0, h - 0.4, 0, rgb(255, 245, 210), M.Neon)
		local licht = Instance.new("PointLight")
		licht.Range = 30
		licht.Parent = l
	else
		w("Wand", Vector3.new(b, h, t), 0, h / 2, 0, o.wand, stoff)
		w("Tuerrahmen", Vector3.new(5.5, 8.1, 0.2), 0, 4.05, -t / 2 - 0.05, WEISS, M.Wood)
		w("Tuer", Vector3.new(4.5, 7.5, 0.3), 0, 3.9, -t / 2 - 0.1, rgb(130, 75, 50), M.Wood)
		w("Knauf", Vector3.new(0.4, 0.4, 0.4), 1.6, 3.8, -t / 2 - 0.4, rgb(255, 210, 80))
	end
	-- Fenster mit Rahmen, Sprossen und Fensterbank; "wand" dreht die Fassade
	local GLAS = rgb(116, 158, 184)
	local function fenster(wand: number, tiefe: number, px: number, py: number, fein: boolean)
		local f = basis * CFrame.Angles(0, wand, 0) * CFrame.new(px, py, -tiefe)
		teil("Fensterrahmen", Vector3.new(4.4, 5, 0.3), f * CFrame.new(0, 0, -0.1), WEISS, M.Wood)
		local g = teil("Fenster", Vector3.new(3.6, 4.2, 0.3), f * CFrame.new(0, 0, -0.16), GLAS, M.Glass)
		g.Reflectance = 0.15
		if fein then
			if not o.garten then
				teil("Sprosse", Vector3.new(0.2, 4.2, 0.3), f * CFrame.new(0, 0, -0.22), WEISS, M.Wood)
			end
			teil("Fensterbank", Vector3.new(5, 0.3, 0.9), f * CFrame.new(0, -2.6, -0.4), BETON, M.Concrete)
		end
	end
	local stock = 0
	while stock * 11 + 9 < h do
		local y = stock * 11 + 6
		for _, s in { -1, 1 } do
			fenster(0, t / 2, s * (b / 4 + 1.6), y, true)
			if not o.garten then
				fenster(math.pi, t / 2, s * b / 4, y, false)
			end
			fenster(s * math.pi / 2, b / 2, 0, y, false)
		end
		if stock > 0 then
			w("Gesims", Vector3.new(b + 0.4, 0.4, t + 0.4), 0, stock * 11 + 1.2, 0, WEISS, M.Concrete)
		end
		stock += 1
	end
	if o.flach then
		w("Dach", Vector3.new(b + 1.5, 1, t + 1.5), 0, h + 0.5, 0, o.dach, M.Concrete)
		if not o.offen and h > 20 then
			w("Dachaufbau", Vector3.new(7, 5, 6), -b / 4, h + 3.5, 1, rgb(150, 150, 150), M.Concrete)
		end
	else
		-- Giebel aus Mauerwerk, darüber zwei schräge Dachflächen mit Überstand
		local dh = math.min(t * 0.42, 11)
		local winkel = math.atan2(dh, t / 2)
		local lang = (t / 2 + 1.8) / math.cos(winkel)
		for i = 0, 1 do
			local halb = basis * CFrame.Angles(0, i * math.pi, 0)
			teil("Giebel", Vector3.new(b, dh, t / 2), halb * CFrame.new(0, h + dh / 2, -t / 4), o.wand, stoff, "WedgePart")
			teil("Dach", Vector3.new(b + 2.4, 0.7, lang), halb * CFrame.new(0, h + dh + 0.35, 0) * CFrame.Angles(-winkel, 0, 0) * CFrame.new(0, 0, -lang / 2), o.dach, M.ClayRoofTiles)
			local rinne = halb * CFrame.new(0, h - 1.8 * math.tan(winkel) - 0.1, -t / 2 - 1.9)
			if i == 0 or not o.garten then
				teil("Regenrinne", Vector3.new(b + 2.4, 0.4, 0.5), rinne, rgb(120, 122, 125), M.Metal)
			end
		end
		w("First", Vector3.new(b + 2.6, 0.6, 1.1), 0, h + dh + 0.6, 0, o.dach:Lerp(Color3.new(0, 0, 0), 0.2), M.Slate)
		w("Schornstein", Vector3.new(2, 6, 2), b / 4, h + dh - 0.5, t / 6, rgb(145, 78, 62), M.Brick)
		w("Schornsteinkopf", Vector3.new(2.5, 0.5, 2.5), b / 4, h + dh + 2.7, t / 6, BETON, M.Concrete)
	end
	if o.garten then
		w("Pfad", Vector3.new(4, 0.2, 9), 0, -0.36 + dy(0, -t / 2 - 6), -t / 2 - 6, rgb(190, 180, 165), M.Cobblestone)
		for _, s in { -1, 1 } do
			local hecke = w("Hecke", Vector3.new(b / 2 - 4, 2.4, 1.6), s * (b / 4 + 1), 0.6 + dy(s * (b / 4 + 1), -t / 2 - 9.5), -t / 2 - 9.5, rgb(62, 104, 52), M.LeafyGrass)
			hecke.CanCollide = true
		end
		w("Briefkasten", Vector3.new(0.4, 3, 0.4), 3.2, 1 + dy(3.2, -t / 2 - 9.5), -t / 2 - 9.5, rgb(90, 70, 55), M.Wood)
		w("Briefkasten", Vector3.new(1, 0.9, 1.5), 3.2, 2.8 + dy(3.2, -t / 2 - 9.5), -t / 2 - 9.5, o.dach, M.Metal)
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

local function anLand(x: number, z: number, rand: number): boolean
	for _, l in LAND do
		if math.sqrt((x - l[1]) ^ 2 + (z - l[2]) ^ 2) < l[3] - rand then
			return true
		end
	end
	return false
end

-- Waagerechter Blick von einem Ort zum anderen. Nicht CFrame.lookAt: Das spiegelt beim Bauen mit Lune.
local function blick(ort: Vector3, ziel: Vector3): CFrame
	return CFrame.new(ort) * CFrame.Angles(0, math.atan2(ort.X - ziel.X, ort.Z - ziel.Z), 0)
end

local function ausAchsen(o: Vector3, x: Vector3, y: Vector3, z: Vector3): CFrame
	return CFrame.new(o.X, o.Y, o.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end

-- Lage der Fahrbahn-Oberfläche von a nach b (Höhen stehen schon in a und b). Quer ist die
-- Straße immer waagerecht: So treffen sich die Stücke ohne Kante und das Auto kippelt nicht.
local function fahrbahnLage(a: Vector3, b: Vector3): CFrame
	local flach = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
	local vor = (b - a).Unit
	local rechts = Vector3.new(-flach.Z, 0, flach.X)
	return ausAchsen((a + b) / 2, rechts, rechts:Cross(vor).Unit, -vor)
end

type Abschnitt = { a: Vector3, b: Vector3, weg: string, oben: CFrame, breite: number }
local abschnitte: { Abschnitt } = {}

-- Oberfläche einer schon gebauten Straße an dieser Stelle, falls dort eine liegt
local function vorhandeneStrasse(x: number, z: number): number?
	local best: number? = nil
	for _, s in abschnitte do
		local n = s.oben.UpVector
		local o = s.oben.Position
		local y = o.Y - (n.X * (x - o.X) + n.Z * (z - o.Z)) / n.Y
		local q = s.oben:PointToObjectSpace(Vector3.new(x, y, z))
		if math.abs(q.X) <= s.breite / 2 and math.abs(q.Z) <= (s.b - s.a).Magnitude / 2 + 0.5 then
			best = math.max(best or y, y)
		end
	end
	return best
end

-- Asphalt über der Wiese; der Gehweg liegt GEHWEG_TIEFER darunter
local ASPHALT_HOCH = 0.09
local GEHWEG_TIEFER = 0.05
local GEHWEG = 3.5
-- Kehren des Serpentinenwegs: x, z, Radius
local KEHREN = { { -645, -132, 34 }, { -757, -203, 40 }, { -654, -297, 40 }, { -730, -376, 40 } }
local STEIGUNG = 0.15
local KNICK = 0.3 -- so weit darf ein Straßenpunkt höchstens unter der geraden Linie seiner Nachbarn liegen
local function flachAbstand(a: Vector3, b: Vector3): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

type Strasse = { name: string, kurve: { Vector3 }, breite: number, ring: boolean, oben: { Vector3 } }
local strassen: { Strasse } = {}

-- Kleinster Abstand zweier Strecken von oben gesehen
local function streckenAbstand(a: Vector3, b: Vector3, c: Vector3, d: Vector3): number
	local function zurStrecke(q: Vector3, u: Vector3, v: Vector3): number
		local uv = v - u
		return (q - u - uv * math.clamp((q - u):Dot(uv) / uv:Dot(uv), 0, 1)).Magnitude
	end
	local function seite(u: Vector3, v: Vector3, q: Vector3): number
		return (v.X - u.X) * (q.Z - u.Z) - (v.Z - u.Z) * (q.X - u.X)
	end
	if seite(a, b, c) * seite(a, b, d) < 0 and seite(c, d, a) * seite(c, d, b) < 0 then
		return 0
	end
	return math.min(zurStrecke(a, c, d), zurStrecke(b, c, d), zurStrecke(c, a, b), zurStrecke(d, a, b))
end

-- Berechnet die Höhen aller Straßen gemeinsam. Punkte, an denen sich Straßen überdecken, bilden
-- eine Gruppe mit einer einzigen Höhe: Dort ist alles waagerecht und es gibt keine Kante.
local function berechneHoehen()
	local gruppe: { number } = {}
	local ort: { Vector3 } = {}
	local start: { number } = {}
	for i, w in strassen do
		start[i] = #ort
		for _, q in w.kurve do
			table.insert(ort, q)
			table.insert(gruppe, #ort)
		end
	end
	local function kopf(i: number): number
		while gruppe[i] ~= i do
			gruppe[i] = gruppe[gruppe[i]]
			i = gruppe[i]
		end
		return i
	end
	local function verbinde(a: number, b: number)
		gruppe[kopf(a)] = kopf(b)
	end
	type Stueck = { i: number, j: number, w: number, nr: number, breite: number }
	local stuecke: { Stueck } = {}
	for i, w in strassen do
		if w.ring then
			verbinde(start[i] + 1, start[i] + #w.kurve)
		end
		for k = 1, #w.kurve - 1 do
			table.insert(stuecke, { i = start[i] + k, j = start[i] + k + 1, w = i, nr = k, breite = w.breite })
		end
	end
	for x, a in stuecke do
		for y = x + 1, #stuecke do
			local b = stuecke[y]
			if a.w ~= b.w and flachAbstand(ort[a.i], ort[b.i]) < 100 then
				if streckenAbstand(ort[a.i], ort[a.j], ort[b.i], ort[b.j]) < (a.breite + b.breite) / 2 + 2 * GEHWEG + 1 then
					verbinde(a.i, a.j)
					verbinde(b.i, b.j)
					verbinde(a.i, b.i)
				end
			end
		end
	end
	for _, k in KEHREN do
		local erster: number? = nil
		for i, q in ort do
			if math.sqrt((q.X - k[1]) ^ 2 + (q.Z - k[2]) ^ 2) < k[3] then
				verbinde(i, erster or i)
				erster = erster or i
			end
		end
	end
	local anzahl: { [number]: number } = {}
	local y: { [number]: number } = {}
	local unten: { [number]: boolean } = {} -- am Stadtrand bleibt die Straße unten
	for i, q in ort do
		local g = kopf(i)
		anzahl[g] = (anzahl[g] or 0) + 1
		y[g] = math.max(y[g] or 0, hoehe(q.X, q.Z) + ASPHALT_HOCH)
		unten[g] = unten[g] or math.max(math.abs(q.X), math.abs(q.Z)) < 176
	end
	for g in unten do
		if unten[g] then
			y[g] = ASPHALT_HOCH
		end
	end
	local function hebe(i: number, d: number)
		local g = kopf(i)
		if not unten[g] then
			y[g] += d
		end
	end
	-- So weit anheben, dass nirgends Gras durch Asphalt oder Gehweg schaut
	for _ = 1, 10 do
		local plus: { [number]: number } = {}
		for _, s in stuecke do
			local a, b = ort[s.i], ort[s.j]
			local ya, yb = y[kopf(s.i)], y[kopf(s.j)]
			local quer = Vector3.new(a.Z - b.Z, 0, b.X - a.X).Unit
			local fehlt = 0
			for u = -0.5, 0.5, 0.125 do
				for v = -0.1, 1.1, 0.1 do
					local q = a:Lerp(b, v) + quer * u * (s.breite + 2 * GEHWEG)
					local h = hoehe(q.X, q.Z)
					if h > 0.01 then
						fehlt = math.max(fehlt, h + GEHWEG_TIEFER + 0.04 - (ya + (yb - ya) * math.clamp(v, 0, 1)))
					end
				end
			end
			for _, i in { s.i, s.j } do
				local g = kopf(i)
				plus[g] = math.max(plus[g] or 0, fehlt)
			end
		end
		for g, d in plus do
			hebe(g, d)
		end
	end
	-- Senken auffüllen und Steigung begrenzen: immer nur nach oben
	local function nachbarn(i: number, w: Strasse, k: number): (number?, number?)
		local n = #w.kurve
		return if k > 1 then i - 1 elseif w.ring then i + n - 2 else nil, if k < n then i + 1 elseif w.ring then i - n + 2 else nil
	end
	local function glaette(kuppen: boolean)
		for _ = 1, 600 do
			local ruhig = true
			for x, w in strassen do
				for k = 1, #w.kurve do
					local i = start[x] + k
					local g = kopf(i)
					local v, h = nachbarn(i, w, k)
					local fehlt = 0
					for _, j in { v or i, h or i } do
						fehlt = math.max(fehlt, y[kopf(j)] - STEIGUNG * flachAbstand(ort[j], ort[i]) - y[g])
					end
					if v and h and anzahl[g] == 1 then
						local d1, d2 = flachAbstand(ort[v], ort[i]), flachAbstand(ort[i], ort[h])
						local gerade = (y[kopf(v)] * d2 + y[kopf(h)] * d1) / (d1 + d2)
						fehlt = math.max(fehlt, gerade - KNICK * math.min(1, (d1 + d2) / 48) - y[g])
						if kuppen and y[g] - gerade > 0.8 then
							for _, j in { v, h } do
								if anzahl[kopf(j)] == 1 then
									hebe(j, y[g] - gerade - 0.8)
								end
							end
						end
					end
					if fehlt > 0.005 and not unten[g] then
						hebe(i, fehlt)
						ruhig = false
					end
				end
			end
			if ruhig or kuppen then
				break
			end
		end
	end
	glaette(true)
	glaette(false)
	for x, w in strassen do
		w.oben = {}
		for k, q in w.kurve do
			w.oben[k] = Vector3.new(q.X, y[kopf(start[x] + k)], q.Z)
		end
	end
end

local wege: { [string]: { Vector3 } } = {}

-- Abstand zur nächsten Straße; "ohne" lässt eine Straße aus
local function strassenAbstand(x: number, z: number, ohne: string?): number
	local p, best = Vector3.new(x, 0, z), math.huge
	for _, s in abschnitte do
		if s.weg ~= ohne then
			local ab = s.b - s.a
			local t = math.clamp((p - s.a):Dot(ab) / ab:Dot(ab), 0, 1)
			best = math.min(best, (p - s.a - ab * t).Magnitude)
		end
	end
	return best
end

-- Rechtwinkliges Dreieck als Keil: rechter Winkel bei "fuss", die Dicke geht nach unten
local function keil(name: string, spitze: Vector3, fuss: Vector3, ende: Vector3, farbe: Color3, material: Enum.Material, dicke: number)
	local hoch, tief = spitze - fuss, fuss - ende
	if hoch.Magnitude < 0.05 or tief.Magnitude < 0.05 then
		return
	end
	local y, z = hoch.Unit, tief.Unit
	local x = y:Cross(z)
	teil(name, Vector3.new(dicke, hoch.Magnitude, tief.Magnitude), ausAchsen((spitze + ende) / 2 - x * (if x.Y > 0 then dicke / 2 else -dicke / 2), x, y, z), farbe, material, "WedgePart").CastShadow = false
end

-- Beliebiges Dreieck aus zwei Keilen
local function dreieckflaeche(name: string, a: Vector3, b: Vector3, c: Vector3, farbe: Color3, material: Enum.Material, dicke: number)
	-- Längste Seite nach unten drehen, dann in zwei rechtwinklige Dreiecke teilen
	local ab, bc, ca = (b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude
	if bc >= ab and bc >= ca then
		a, b, c = b, c, a
	elseif ca >= ab and ca >= bc then
		a, b, c = c, a, b
	end
	local seite = (b - a).Unit
	local fuss = a + seite * (c - a):Dot(seite)
	keil(name, c, fuss, a, farbe, material, dicke)
	keil(name, c, fuss, b, farbe, material, dicke)
end

type Dreieck = { a: Vector3, b: Vector3, c: Vector3 }
local raender: { Dreieck } = {} -- Gehwege und Böschungen, für die Höhe darauf

-- Viereck a-b-c-d (reihum). Nachbarn mit denselben Eckpunkten schließen ohne Stufe an.
local function viereck(name: string, a: Vector3, b: Vector3, c: Vector3, d: Vector3, farbe: Color3, material: Enum.Material, dicke: number)
	if (a - c).Magnitude > (b - d).Magnitude then
		a, b, c, d = b, c, d, a
	end
	dreieckflaeche(name, a, b, c, farbe, material, dicke)
	dreieckflaeche(name, a, c, d, farbe, material, dicke)
end

local function merke(a: Vector3, b: Vector3, c: Vector3, d: Vector3)
	table.insert(raender, { a = a, b = b, c = c })
	table.insert(raender, { a = a, b = c, c = d })
end

-- Höhe, auf der man an dieser Stelle steht: Wiese, Straße, Gehweg oder Böschung
local function standflaeche(x: number, z: number): number
	local best = math.max(hoehe(x, z), vorhandeneStrasse(x, z) or 0)
	for _, r in raender do
		local a, b, c = r.a, r.b, r.c
		if math.abs(a.X - x) < 60 and math.abs(a.Z - z) < 60 then
			local n = (b.Z - c.Z) * (a.X - c.X) + (c.X - b.X) * (a.Z - c.Z)
			if math.abs(n) > 0.001 then
				local u = ((b.Z - c.Z) * (x - c.X) + (c.X - b.X) * (z - c.Z)) / n
				local v = ((c.Z - a.Z) * (x - c.X) + (a.X - c.X) * (z - c.Z)) / n
				if u >= 0 and v >= 0 and u + v <= 1 then
					best = math.max(best, u * a.Y + v * b.Y + (1 - u - v) * c.Y)
				end
			end
		end
	end
	return best
end

-- Baut alle Landstraßen mit Gehweg und Böschung aus Vierecken. Nachbarstücke teilen sich ihre
-- Eckpunkte, deshalb gibt es weder Lücken noch Kanten.
local function baueStrassen()
	local BETONGRAU = rgb(176, 172, 164)
	local RUNTER = Vector3.new(0, GEHWEG_TIEFER, 0)
	for wnr, w in strassen do
		local oben, n = w.oben, #w.oben
		local ganz = w.breite / 2 + GEHWEG
		-- Straßen am selben Ort liegen Haaresbreiten auseinander, damit nichts flimmert
		local fein = Vector3.new(0, wnr % 5 * 0.002, 0)
		local function richtung(k: number): Vector3
			local d = oben[k + 1] - oben[k]
			return Vector3.new(d.X, 0, d.Z).Unit
		end
		-- An jedem Punkt die Richtung quer zur Straße, in Kurven auf Gehrung
		local quer: { Vector3 } = {}
		for k = 1, n do
			local r1 = if k > 1 then richtung(k - 1) elseif w.ring then richtung(n - 1) else richtung(1)
			local r2 = if k < n then richtung(k) elseif w.ring then richtung(1) else richtung(n - 1)
			local mitte = (r1 + r2).Unit
			quer[k] = Vector3.new(-mitte.Z, 0, mitte.X) / math.max(0.6, mitte:Dot(r1))
		end
		-- Außenkante der Böschung an jedem Punkt, je Seite
		local rand: { [number]: { Vector3 } } = { [-1] = {}, [1] = {} }
		for seite, liste in rand do
			for k = 1, n do
				local innen = oben[k] - RUNTER + quer[k] * ganz * seite
				local weg = quer[k].Unit * seite
				local weit = 2.5
				for _ = 1, 14 do
					local q = innen + weg * weit
					-- Höchstens 1 zu 4 steil
					if (innen.Y - hoehe(q.X, q.Z)) / weit <= 0.25 then
						break
					end
					weit += 2
				end
				local q = innen + weg * weit
				liste[k] = Vector3.new(q.X, math.min(hoehe(q.X, q.Z) - 0.05, innen.Y), q.Z)
			end
			-- So tief setzen, dass zwischen den Punkten keine Stufe zur Wiese bleibt
			-- und die Böschung nirgends aus einer anderen Straße schaut
			local nahe: { { Abschnitt } } = {}
			for k = 1, n - 1 do
				nahe[k] = {}
				for _, s in abschnitte do
					if s.weg ~= w.name and flachAbstand(s.oben.Position, (oben[k] + oben[k + 1]) / 2) < 75 then
						table.insert(nahe[k], s)
					end
				end
			end
			for _ = 1, 3 do
				local tiefer: { number } = {}
				for k = 1, n - 1 do
					local i1, i2 = oben[k] - RUNTER + quer[k] * ganz * seite, oben[k + 1] - RUNTER + quer[k + 1] * ganz * seite
					local fehlt = 0
					for v = 0, 1, 0.125 do
						local a = liste[k]:Lerp(liste[k + 1], v)
						fehlt = math.max(fehlt, a.Y - hoehe(a.X, a.Z) + 0.03)
						for u = 0.25, 1, 0.25 do
							local q = i1:Lerp(i2, v):Lerp(a, u)
							for _, s in nahe[k] do
								local o = s.oben.Position
								if math.abs(o.X - q.X) < 40 and math.abs(o.Z - q.Z) < 40 then
									local l = s.oben:PointToObjectSpace(q)
									if math.abs(l.X) < s.breite / 2 + GEHWEG and math.abs(l.Z) < (s.b - s.a).Magnitude / 2 then
										fehlt = math.max(fehlt, (l.Y + GEHWEG_TIEFER + 0.03) / u)
									end
								end
							end
						end
					end
					tiefer[k] = math.max(tiefer[k] or 0, fehlt)
					tiefer[k + 1] = math.max(tiefer[k + 1] or 0, fehlt)
				end
				if w.ring then
					tiefer[1] = math.max(tiefer[1], tiefer[n])
					tiefer[n] = tiefer[1]
				end
				for k, d in tiefer do
					liste[k] -= Vector3.new(0, math.min(d, 6), 0)
				end
			end
		end
		for k = 1, n - 1 do
			local a, b = oben[k] + fein, oben[k + 1] + fein
			local q1, q2 = quer[k], quer[k + 1]
			local h = w.breite / 2
			local lage = fahrbahnLage(oben[k], oben[k + 1])
			local laenge = (b - a).Magnitude
			local tief = if a.Y > 0.3 or b.Y > 0.3 then 5 else 0.4
			viereck("Fahrbahn", a - q1 * h, a + q1 * h, b + q2 * h, b - q2 * h, ASPHALT, M.Asphalt, tief)
			local d = RUNTER + fein * 2
			local links, rechts = ((b - q2 * h) - (a - q1 * h)).Magnitude, ((b + q2 * h) - (a + q1 * h)).Magnitude
			if math.abs(b.Y - a.Y) * math.abs(links - rechts) / (links + rechts) > 0.03 then
				-- Steile Kurve: Eine durchgehende Bahn würde sich durch den Asphalt wölben
				for _, x in { -1, 1 } do
					viereck("Fussweg", a + q1 * h * x - d, a + q1 * ganz * x - d, b + q2 * ganz * x - d, b + q2 * h * x - d, BETONGRAU, M.Concrete, tief)
				end
			else
				viereck("Fussweg", a - q1 * ganz - d, a + q1 * ganz - d, b + q2 * ganz - d, b - q2 * ganz - d, BETONGRAU, M.Concrete, tief)
			end
			-- Unsichtbare Platte: Karte und Prüfungen lesen daran den Straßenverlauf ab
			local spur = teil("Strasse", Vector3.new(w.breite, 0.4, laenge), lage * CFrame.new(0, -0.2, 0), ASPHALT, M.Asphalt)
			spur.Transparency = 1
			spur.CanCollide = false
			spur.CanQuery = false
			spur.CanTouch = false
			spur.CastShadow = false
			for seite, liste in rand do
				local i1, i2 = oben[k] - RUNTER + q1 * ganz * seite, oben[k + 1] - RUNTER + q2 * ganz * seite
				merke(oben[k] - RUNTER, i1, i2, oben[k + 1] - RUNTER)
				-- In der Ebene liegt der Gehweg schon auf der Wiese auf
				local hoch = 0
				for v = 0, 1, 0.25 do
					local q = i1:Lerp(i2, v)
					hoch = math.max(hoch, q.Y - hoehe(q.X, q.Z))
				end
				if hoch > 0.07 then
					local u = Vector3.new(0, 0.01, 0)
					viereck("Boeschung", i1 - u, i2 - u, liste[k + 1], liste[k], GRAS:Lerp(rgb(140, 170, 92), math.clamp(i1.Y / 45, 0, 1)), M.LeafyGrass, 1.5)
					merke(i1, i2, liste[k + 1], liste[k])
				end
			end
		end
	end
end

local netzText: { { name: string, text: string } } = {}
local function insNetz(name: string, punkte: { Vector3 })
	local stellen: { string } = {}
	for _, p in punkte do
		table.insert(stellen, string.format("%.1f,%.2f,%.1f", p.X, p.Y, p.Z))
	end
	table.insert(netzText, { name = name, text = table.concat(stellen, ";") })
end

-- Plant eine geschwungene Straße durch die Punkte (Catmull-Rom-Kurve)
local function strasse(name: string, punkte: { { number } }, breite: number, rundweg: boolean?)
	local n = #punkte
	local function p(i: number): Vector3
		local k = if rundweg then (i - 1) % n + 1 else math.clamp(i, 1, n)
		return Vector3.new(punkte[k][1], 0, punkte[k][2])
	end
	local kurve: { Vector3 } = {}
	for i = 1, if rundweg then n else n - 1 do
		local a, b, c, d = p(i - 1), p(i), p(i + 1), p(i + 2)
		-- In engen Kurven viele kurze, auf geraden Strecken wenige lange Stücke
		local fein = math.max(4, math.ceil((c - b).Magnitude / 4))
		local function stelle(k: number): Vector3
			local t = k / fein
			return (b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t ^ 2 + (b * 3 - a - c * 3 + d) * t ^ 3) / 2
		end
		table.insert(kurve, b)
		local letzter, richtung = b, (stelle(1) - b).Unit
		for k = 1, fein - 1 do
			local hier = stelle(k)
			local neu = (stelle(k + 1) - hier).Unit
			local gedreht = math.deg(math.acos(math.clamp(neu:Dot(richtung), -1, 1)))
			local weit = (hier - letzter).Magnitude
			if (weit > 26 or (gedreht > 8 and weit > 7)) and (c - hier).Magnitude > 7 then
				table.insert(kurve, hier)
				letzter, richtung = hier, neu
			end
		end
	end
	table.insert(kurve, if rundweg then p(1) else p(n))
	wege[name] = kurve
	table.insert(strassen, { name = name, kurve = kurve, breite = breite, ring = rundweg == true, oben = {} :: { Vector3 } })
end

local function legeStrassen()
	berechneHoehen()
	for _, w in strassen do
		-- Sackgassen bleiben frei von Bot-Autos
		if w.breite >= 20 then
			insNetz(w.name, w.oben)
		end
		for i = 1, #w.kurve - 1 do
			table.insert(abschnitte, { a = w.kurve[i], b = w.kurve[i + 1], weg = w.name, oben = fahrbahnLage(w.oben[i], w.oben[i + 1]), breite = w.breite })
		end
	end
	baueStrassen()
end

-- Stelle am Weg: anteil 0..1, seitlich versetzt (positiv = rechts), Blick zur Straße
local function amWeg(name: string, anteil: number, seite: number): CFrame
	local kurve = wege[name]
	local gesamt = 0
	for i = 1, #kurve - 1 do
		gesamt += (kurve[i + 1] - kurve[i]).Magnitude
	end
	local rest = gesamt * anteil
	for i = 1, #kurve - 1 do
		local ab = kurve[i + 1] - kurve[i]
		if rest <= ab.Magnitude or i == #kurve - 1 then
			local dir = ab.Unit
			local quer = Vector3.new(-dir.Z, 0, dir.X)
			local ort = kurve[i] + dir * math.min(rest, ab.Magnitude) + quer * seite
			ort += Vector3.new(0, standflaeche(ort.X, ort.Z), 0)
			return blick(ort, ort - quer * (if seite < 0 then -1 else 1))
		end
		rest -= ab.Magnitude
	end
	return CFrame.identity
end

local function drehungVon(cf: CFrame): number
	local v = cf.LookVector
	return math.deg(math.atan2(-v.X, -v.Z))
end

-- Fester Zufall: jeder Bau ergibt dieselbe Insel (Lune kennt Roblox' Random nicht)
local saat = 1
local function zufall(): number
	saat = (saat * 16807) % 2147483647
	return saat / 2147483647
end

-- Breite der nächstgelegenen Straße
local function strassenBreite(x: number, z: number): number
	local best, breite = math.huge, 24
	for _, s in abschnitte do
		local d = math.sqrt((s.oben.X - x) ^ 2 + (s.oben.Z - z) ^ 2)
		if d < best then
			best, breite = d, s.breite
		end
	end
	return breite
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
	table.clear(belegt)
	table.clear(abschnitte)
	mitGelaende = false
	table.clear(wege)
	table.clear(lampenOrte)
	table.clear(raender)
	table.clear(strassen)
	table.clear(netzText)
	saat = 20261
	aufKarte = true
	local function gruppe(name: string)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = stadt
		ordner = f
	end

	---------------------------------------------------------------- Insel und Straßen
	gruppe("Insel")
	for i, l in LAND do
		local x, z, radius = l[1], l[2], l[3]
		-- Je Fläche ein Hauch tiefer: für die Reifen eben, aber ohne Flimmern
		saeule("Wiese", 24, radius * 2, Vector3.new(x, -12 - (i - 1) * 0.005, z), GRAS, M.LeafyGrass)
		saeule("Strand", 22, radius * 2 + 76, Vector3.new(x, -12.4 - (i - 1) * 0.005, z), rgb(236, 216, 165), M.Sand)
		saeule("Ufer", 20, radius * 2 + 140, Vector3.new(x, -13.2 - (i - 1) * 0.005, z), rgb(214, 196, 146), M.Sand)
	end
	-- Unsichtbare Grenze: folgt der Küste ein Stück draußen im flachen Wasser. Wo sich zwei
	-- Flächen berühren, bleibt sie offen, auch an der Brücke zum Leuchtturm.
	for i, l in LAND do
		local radius = l[3] + 100
		local stuecke = math.ceil(2 * math.pi * radius / 24)
		for k = 1, stuecke do
			local w = k / stuecke * 2 * math.pi
			local x, z = l[1] + math.cos(w) * radius, l[2] + math.sin(w) * radius
			-- Die Brücke verläuft von (-1105, 657) nach (-1322, 719)
			local laengs = math.clamp(((x + 1105) * -217 + (z - 657) * 62) / (217 ^ 2 + 62 ^ 2), 0, 1)
			local innen = math.sqrt((x + 1105 + 217 * laengs) ^ 2 + (z - 657 - 62 * laengs) ^ 2) < 25
			innen = innen or (math.abs(z - BRUECKE.z) < 25 and x > BRUECKE.west and x < BRUECKE.ost)
			for j, a in LAND do
				innen = innen or (j ~= i and math.sqrt((x - a[1]) ^ 2 + (z - a[2]) ^ 2) < a[3] + 84)
			end
			if not innen then
				-- Zwischen den Inseln endet die Wand knapp über dem Wasser: Der Schlitten fliegt drüber,
				-- schwimmen kann man trotzdem nicht
				local niedrig = x > 1200 and x < 1900 and z > -480 and z < 450
				local hoch = if niedrig then 58 else 300
				local wand = teil("Grenze", Vector3.new(4, hoch, 28), CFrame.new(x, (if niedrig then -2 else 240) - hoch / 2, z) * CFrame.Angles(0, -w, 0), WEISS)
				wand.Transparency = 1
				wand.CanQuery = false
				wand.CastShadow = false
			end
		end
	end

	-- An der Klappbrücke führen Wände von Grenze zu Grenze. Unter der Fahrbahn ist in der Mitte
	-- zu: Wer ins Wasser fällt, kommt an sein Ufer zurück, aber nicht schwimmend hinüber.
	local function grenze(groesse: Vector3, ort: Vector3)
		local wand = teil("Grenze", groesse, CFrame.new(ort), WEISS)
		wand.Transparency = 1
		wand.CanQuery = false
		wand.CastShadow = false
	end
	for _, s in { -1, 1 } do
		grenze(Vector3.new(130, 58, 4), Vector3.new(1485, -31, BRUECKE.z + s * 26))
		for _, x in { 1430, 1540 } do
			grenze(Vector3.new(4, 58, 36), Vector3.new(x, -31, BRUECKE.z + s * 42))
		end
	end
	-- Nördlich und südlich der Meerenge schließt die hohe Grenze beide Inseln zusammen ein
	grenze(Vector3.new(430, 300, 4), Vector3.new(1616, 90, -480))
	grenze(Vector3.new(390, 300, 4), Vector3.new(1478, 90, 450))
	grenze(Vector3.new(4, 66, 54), Vector3.new(BRUECKE.x, BRUECKE.y - 2.5 - 33, BRUECKE.z))

	gruppe("Strassen")
	-- Alles liegt fast auf einer Höhe (Straße 0,05 / Gehweg 0,08 / Grundstück 0,1) und keine
	-- Fahrbahn überlappt eine andere: Nord-Süd läuft durch, Ost-West füllt die Lücken.
	local function fahrbahn(x1: number, z1: number, x2: number, z2: number)
		teil("Strasse", Vector3.new(x2 - x1, 0.4, z2 - z1), CFrame.new((x1 + x2) / 2, -0.15, (z1 + z2) / 2), ASPHALT, M.Asphalt)
	end
	for _, x in { -160, 0, 160 } do
		fahrbahn(x - 14, -174, x + 14, 174)
	end
	for _, fest in { -160, 0, 160 } do
		local laengs: { Vector3 }, quer: { Vector3 } = {}, {}
		for lauf = -160, 160, 40 do
			table.insert(laengs, Vector3.new(fest, 0.05, lauf))
			table.insert(quer, Vector3.new(lauf, 0.05, fest))
		end
		insNetz("Stadt", laengs)
		insNetz("Stadt", quer)
	end
	for _, s in { { -146, -14 }, { 14, 146 } } do
		fahrbahn(s[1], -14, s[2], 14)
	end
	for _, z in { -160, 160 } do
		fahrbahn(-146, z - 14, -14, z + 14)
		fahrbahn(14, z - 14, 146, z + 14)
	end
	local function strich(gx: number, gz: number, x: number, z: number)
		local l = teil("Linie", Vector3.new(gx, 0.1, gz), CFrame.new(x, 0.03, z), rgb(225, 225, 220))
		l.CanCollide = false
		l.CastShadow = false
	end
	for _, s in { -160, 0, 160 } do
		for i = -136, 136, 16 do
			if math.abs(i) > 16 then
				strich(0.7, 7, s, i)
				strich(7, 0.7, i, s)
			end
		end
		-- Zebrastreifen an den Stadtkreuzungen
		for _, m in { -80, 80 } do
			for _, seite in { -1, 1 } do
				for k = -2, 2 do
					strich(2.2, 3.6, s + k * 4.6, m + seite * 62.5)
					strich(3.6, 2.2, m + seite * 62.5, s + k * 4.6)
				end
			end
		end
	end
	for _, x in { -80, 80 } do
		for _, z in { -80, 80 } do
			teil("Gehweg", Vector3.new(132, 0.8, 132), CFrame.new(x, -0.32, z), BETON, M.Pavement)
			teil("Grundstueck", Vector3.new(118, 0.8, 118), CFrame.new(x, -0.3, z), GRAS, M.LeafyGrass)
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
			teil("Gehweg", Vector3.new(166, 0.8, 6), dreh * CFrame.new(s * 97, -0.32, -177), BETON, M.Pavement)
		end
	end

	mitGelaende = true
	-- Hügel aus Dreiecken, die lückenlos aneinanderstoßen
	gruppe("Gelaende")
	local function dreieck(a: Vector3, b: Vector3, c: Vector3)
		if math.max(a.Y, b.Y, c.Y) >= 0.1 then -- sonst reicht die flache Wiese
			dreieckflaeche("Huegel", a, b, c, GRAS:Lerp(rgb(140, 170, 92), (a.Y + b.Y + c.Y) / 135), M.LeafyGrass, 6)
		end
	end
	for i = -25, 47 do
		for k = -25, 25 do
			local function e(di: number, dk: number): Vector3
				return Vector3.new((i + di) * FELD, ecke(i + di, k + dk), (k + dk) * FELD)
			end
			dreieck(e(0, 0), e(1, 0), e(1, 1))
			dreieck(e(0, 0), e(0, 1), e(1, 1))
		end
	end
	gruppe("Ueberland")
	-- Überlandstraßen: ein großer und ein kleiner Rundweg, verbunden durch acht geschwungene Strecken
	strasse("Ring", {
		{ 0, 700 }, { 300, 760 }, { 420, 780 }, { 640, 800 }, { 900, 660 }, { 960, 360 }, { 1070, 60 }, { 1010, -230 }, { 1130, -430 },
		{ 1130, -680 }, { 950, -830 }, { 650, -820 }, { 430, -1010 }, { 200, -1130 }, { -80, -1080 }, { -330, -900 }, { -560, -860 },
		{ -820, -900 }, { -1080, -780 }, { -1130, -520 }, { -1040, -250 }, { -1120, 0 }, { -1040, 260 }, { -1000, 480 }, { -920, 760 },
		{ -650, 840 }, { -480, 810 }, { -330, 770 },
	}, 26, true)
	strasse("Mitte", {
		{ 60, 430 }, { 220, 490 }, { 380, 470 }, { 480, 220 }, { 450, -40 }, { 530, -210 }, { 480, -400 }, { 220, -480 }, { -40, -450 },
		{ -260, -520 }, { -480, -480 }, { -520, -220 }, { -450, 50 }, { -520, 280 }, { -420, 500 }, { -180, 440 },
	}, 24, true)
	strasse("Nord", { { 0, -172 }, { 0, -300 }, { -40, -450 }, { 30, -650 }, { -20, -850 }, { -80, -1080 } }, 24)
	strasse("Ost", { { 172, 0 }, { 300, 0 }, { 450, -40 }, { 600, -80 }, { 830, -150 }, { 1010, -230 } }, 24)
	strasse("Sued", { { 0, 172 }, { 0, 300 }, { 60, 430 }, { -30, 570 }, { 0, 700 } }, 24)
	strasse("West", { { -172, 0 }, { -300, 0 }, { -450, 50 }, { -700, -30 }, { -900, 40 }, { -1120, 0 } }, 24)
	strasse("Nordost", { { 165, -165 }, { 300, -330 }, { 480, -400 }, { 620, -560 }, { 640, -700 }, { 650, -820 } }, 22)
	strasse("Suedost", { { 165, 165 }, { 290, 300 }, { 380, 470 }, { 420, 640 }, { 420, 780 } }, 22)
	strasse("Suedwest", { { -165, 165 }, { -300, 320 }, { -420, 500 }, { -450, 680 }, { -480, 810 } }, 22)
	strasse("Nordwest", { { -165, -165 }, { -330, -300 }, { -480, -480 }, { -570, -680 }, { -560, -860 } }, 22)
	strasse("Strandweg", { { 0, 700 }, { 30, 800 }, { -10, 880 }, { 5, 945 } }, 18)
	strasse("Inselweg", { { -1000, 480 }, { -1070, 610 }, { -1110, 664 } }, 16)
	-- Umweg für Entdecker: in Serpentinen durch die Hügel
	strasse("Huegelweg", {
		{ -700, -30 }, { -640, -115 }, { -655, -148 }, { -745, -172 }, { -772, -203 }, { -745, -234 }, { -668, -265 }, { -641, -297 }, { -668, -328 },
		{ -718, -346 }, { -743, -376 }, { -715, -406 }, { -600, -425 }, { -480, -480 },
	}, 23)
	-- Zur Klappbrücke und auf der Winterinsel. 18 breite Straßen sind Sackgassen ohne Bot-Autos.
	strasse("Brueckenweg", { { 1070, 60 }, { 1190, 125 }, { 1270, 150 }, { BRUECKE.west, BRUECKE.z } }, 18)
	strasse("Inselzufahrt", { { BRUECKE.ost, BRUECKE.z }, { 1700, 150 }, { 1760, 150 } }, 18)
	strasse("Winterring", {
		{ 1760, 150 }, { 1800, -60 }, { 1960, -240 }, { 2130, -330 }, { 2350, -350 }, { 2590, -250 }, { 2698, 0 }, { 2590, 250 }, { 2400, 370 },
		{ 2280, 560 }, { 2080, 560 }, { 1900, 420 },
	}, 24, true)
	-- Einmal um den Berg herum bis auf den Gipfel, überall gleich steil
	local spirale = { { 2400, 370 } }
	for i = 1, 13 do
		local w = i / 13 * 5.2
		local r = 373 * math.exp(-w * math.log(373 / 38) / 5.2)
		table.insert(spirale, { BERG.x + r * math.cos(w + 1.436), BERG.z + r * math.sin(w + 1.436) })
	end
	strasse("Bergstrasse", spirale, 18)
	legeStrassen()
	for _, s in abschnitte do
		local m = (s.a + s.b) / 2
		-- In kurzen steilen Kurvenstücken würde der gerade Strich im Asphalt stecken
		local steil = (s.b - s.a).Magnitude < 20 and math.abs(s.oben.LookVector.Y) > 0.08
		if not steil and strassenAbstand(m.X, m.Z, s.weg) > 26 then
			local l = teil("Linie", Vector3.new(0.7, 0.1, math.min(11, (s.b - s.a).Magnitude * 0.7)), s.oben * CFrame.new(0, 0.02, 0), rgb(225, 225, 220))
			l.CanCollide = false
			l.CastShadow = false
		end
	end
	for _, w in { "Mitte", "Nord", "Ost", "Sued", "West", "Nordost", "Suedost", "Suedwest", "Nordwest", "Strandweg", "Winterring", "Brueckenweg" } do
		for t = 0.12, 0.95, if w == "Mitte" or w == "Winterring" then 0.05 else 0.2 do
			local o = amWeg(w, t, 15).Position
			if strassenAbstand(o.X, o.Z) > 11 then
				lampe(o.X, o.Z, o.Y)
			end
		end
	end

	mitGelaende = false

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
	christbaum(-104, -100)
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
	local bunt = { rgb(228, 200, 150), rgb(176, 98, 78), rgb(222, 178, 160), rgb(176, 190, 204), rgb(240, 232, 210) }
	local dach = { rgb(158, 76, 58), rgb(74, 80, 92), rgb(122, 74, 56), rgb(88, 92, 86), rgb(150, 88, 60) }
	for i, x in { -122, -80, -38 } do
		haus(x, 42, 0, { b = 26, t = 22, h = 12, wand = bunt[i], dach = dach[i], garten = true, stoff = if i == 2 then M.Brick else nil, kunde = true })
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
	for _, p in { { -120, 608 }, { -30, 618 }, { 20, 614 }, { 120, 608 }, { 180, 600 } } do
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
	teil("Rampe", Vector3.new(24, 1.4, 12), CFrame.new(-140, -0.7, 595.5) * CFrame.Angles(0, math.pi, 0), rgb(240, 220, 160), M.Sand, "WedgePart")
	gegenstand("Wasserball", Vector3.one * 4, Vector3.new(0, 2, 616), rgb(255, 110, 150), M.SmoothPlastic, true)

	-- Eisstand und Badegäste
	teil("Wagen", Vector3.new(9, 4, 5), CFrame.new(-14, 2, 574), WEISS)
	teil("Wagen", Vector3.new(10, 0.6, 7), CFrame.new(-14, 8, 574), rgb(255, 130, 170))
	for _, s in { -4.4, 4.4 } do
		saeule("Pfosten", 4, 0.4, Vector3.new(-14 + s, 6, 576), WEISS)
	end
	bewohner("Kakao-Enzo", CFrame.new(-4, 0, 574) * CFrame.Angles(0, math.pi, 0), 2, 7, "propeller", "job:eis", "Kakao verkaufen")
	for i, x in { -330, -240, -160, -110, 30, 110, 170, 250, 340 } do
		-- Die Küste ist ein Kreis mit Radius 1000: nach außen wandert sie nach Norden
		local z = 618 - (1000 - math.sqrt(1000 ^ 2 - x ^ 2))
		local cf = CFrame.new(x, -1.4, z) * CFrame.Angles(0, i, 0)
		bewohner("Badegast", cf, i % 8 + 1, (i * 3) % 8 + 1, "")
		teil("Handtuch", Vector3.new(4, 0.1, 8), CFrame.new(x + 5, -1.33, z + 2), bunt[i % 5 + 1], M.Fabric)
		punkt("Strandgast", Vector3.new(x, 1.1, z))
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
	for _, t in { { -200, -290 }, { -190, -380 }, { -205, -400 }, { -200, -260 }, { -215, -450 }, { -190, -430 }, { -460, -290 }, { -460, -400 } } do
		baum(t[1], t[2], 1.15, "tanne")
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
			baum(x, z, 1 + ((ix * 3 + iz) % 4) * 0.12, if (ix * 2 + iz) % 5 < 3 then "tanne" else nil)
			if (ix + iz * 2) % 4 == 0 then
				punkt("Holzpunkt", Vector3.new(x + 9, 1.5, z + 9))
			end
		end
	end

	---------------------------------------------------------------- Flughafen (Nordosten)
	gruppe("Flughafen")
	teil("Strasse", Vector3.new(40, 0.3, 230), CFrame.new(440, -0.1, -350), ASPHALT, M.Asphalt)
	for i = -4, 4 do
		teil("Linie", Vector3.new(1.4, 0.1, 14), CFrame.new(440, 0.03, -350 + i * 24), WEISS).CanCollide = false
	end
	teil("Vorplatz", Vector3.new(130, 0.3, 90), CFrame.new(345, -0.08, -365), rgb(160, 160, 165), M.Concrete)
	teil("Strasse", Vector3.new(196, 0.3, 20), CFrame.new(388, -0.09, -225), ASPHALT, M.Asphalt)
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
	for i, l in { { 402, 352, 104 }, { 306, 372, 100 }, { 372, 286, 84 } } do
		saeule("Ufer", 0.5, l[3] + 12, Vector3.new(l[1], 0.04 - i * 0.01, l[2]), rgb(225, 205, 150), M.Sand)
		saeule("See", 0.4, l[3], Vector3.new(l[1], 0.2 + i * 0.01, l[2]), rgb(70, 160, 220), M.Glass)
	end
	teil("Steg", Vector3.new(9, 1, 56), CFrame.new(340, 1, 278), HOLZ, M.WoodPlanks)
	teil("Rampe", Vector3.new(9, 1.2, 6), CFrame.new(340, 0.6, 247.5), HOLZ, M.WoodPlanks, "WedgePart")
	punkt("Angelplatz", Vector3.new(340, 4, 301))
	bewohner("Angler Anton", CFrame.new(326, 0.3, 244), 1, 5, "zylinder", "job:angeln", "Angeln")
	saeule("Insel", 1.4, 22, Vector3.new(370, 0.5, 365), GRAS, M.Grass)
	baum(370, 365, 0.9)
	haus(222, 330, -90, { b = 32, t = 28, h = 13, wand = rgb(215, 235, 245), dach = rgb(50, 90, 140), offen = true, id = "seehaus" })
	for _, t in { { 440, 270 }, { 470, 390 }, { 260, 240 }, { 250, 410 }, { 400, 430 }, { 200, 280 }, { 200, 390 } } do
		baum(t[1], t[2], 1.1)
	end

	---------------------------------------------------------------- Post und Bus (Süden)
	gruppe("Suedstadt")
	haus(62, 235, 90, { b = 32, t = 26, h = 14, wand = rgb(255, 215, 90), dach = rgb(200, 60, 50), flach = true, titel = "POSTAMT" })
	bewohner("Postbotin Paula", CFrame.new(38, 0, 215) * CFrame.Angles(0, math.rad(90), 0), 3, 3, "kappe", "job:post", "Pakete zustellen")
	haus(-62, 235, -90, { b = 32, t = 26, h = 14, wand = rgb(200, 220, 235), dach = rgb(60, 110, 180), flach = true, titel = "BUSBAHNHOF" })
	bewohner("Busfahrer Bernd", CFrame.new(-38, 0, 215) * CFrame.Angles(0, math.rad(-90), 0), 1, 5, "kappe", "job:bus", "Bus fahren")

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

	---------------------------------------------------------------- Gebiete an ihren Platz auf der großen Insel setzen
	-- Jedes Gebiet ist oben um "von" herum gebaut und wird als Ganzes nach "nach" verschoben und gedreht.
	local lage: { [string]: CFrame } = {}
	for name, v in {
		Bergland = { -330, -340, -820, -620, 0 }, Wald = { 125, -370, 250, -900, 12 }, Flughafen = { 360, -350, 900, -560, -22 },
		Bauernland = { 360, 120, 820, 60, 14 }, Seedorf = { 340, 330, 640, 620, 0 }, Kirmes = { -330, 330, -650, 560, 18 },
		Strand = { 0, 0, 0, 400, 0 },
	} :: { [string]: { number } } do
		local cf = CFrame.new(v[3], 0, v[4]) * CFrame.Angles(0, math.rad(v[5]), 0) * CFrame.new(-v[1], 0, -v[2])
		lage[name] = cf
		for _, d in (stadt:FindFirstChild(name) :: Instance):GetDescendants() do
			if d:IsA("BasePart") then
				d.CFrame = cf * d.CFrame
				local start = d:GetAttribute("Start")
				if start then
					d:SetAttribute("Start", cf * (start :: Vector3))
				end
			end
		end
		for _, k in belegt do
			if k.gruppe == name then
				local o = cf * Vector3.new(k.x, 0, k.z)
				k.x, k.z = o.X, o.Z
			end
		end
	end

	---------------------------------------------------------------- Siedlungen entlang der Straßen
	gruppe("Siedlungen")
	mitGelaende = true
	-- Diese Plätze bleiben frei: x, z, Radius
	for _, platz in {
		{ -820, -620, 165 }, { -920, -495, 58 }, { 250, -900, 160 }, { 900, -560, 190 }, { 820, 60, 150 }, { 640, 620, 135 }, { -650, 560, 150 },
		{ -235, -55, 45 }, { -222, 90, 45 }, { -222, 140, 30 }, { 222, 70, 72 }, { 222, -65, 62 }, { 0, 235, 105 }, { 0, 960, 130 },
		{ 0, 0, 215 }, { -160, -160, 60 }, { 160, -160, 60 }, { -160, 160, 60 }, { 160, 160, 60 },
	} do
		table.insert(belegt, { x = platz[1], z = platz[2], r = platz[3], gruppe = "" })
	end
	local function frei(x: number, z: number, radius: number): boolean
		for _, k in belegt do
			if math.sqrt((x - k.x) ^ 2 + (z - k.z) ^ 2) < k.r + radius then
				return false
			end
		end
		return true
	end

	-- Haltestellen, Taxistände und Rallye richten sich nach den Straßen
	for i, h in {
		{ "Sued", 0.2, 17 }, { "Mitte", 0.09, 17 }, { "Mitte", 0.2, 17 }, { "Ost", 0.25, 17 }, { "Mitte", 0.42, 17 }, { "Nord", 0.24, 17 },
		{ "Mitte", 0.6, 17 }, { "Mitte", 0.72, 17 }, { "West", 0.2, 17 }, { "Mitte", 0.86, 17 },
	} :: { any } do
		local o = amWeg(h[1], h[2], h[3]).Position
		saeule("Haltestellenmast", 9, 0.4, o + Vector3.new(0, 4.5, 0), rgb(60, 65, 75), M.Metal)
		saeule("Haltestellenschild", 0.4, 3, o + Vector3.new(0, 9.2, 0), rgb(255, 210, 60))
		punkt("Haltestelle", o + Vector3.new(0, 1, 0)):SetAttribute("Nr", i)
		table.insert(belegt, { x = o.X, z = o.Z, r = 3, gruppe = "" })
	end
	for i, w in { "Ring", "Ring", "Ring", "Ring", "Ring", "Ring", "Ring", "Ring", "Mitte", "Mitte", "Mitte", "Mitte", "Nord", "Ost", "West", "Sued", "Nordost", "Suedost", "Nordwest", "Suedwest" } do
		local t = if w == "Ring" then i / 8 - 0.06 elseif w == "Mitte" then (i - 8) / 4 - 0.12 else 0.55
		local o = amWeg(w, t, -17).Position
		punkt("Taxipunkt", o)
		table.insert(belegt, { x = o.X, z = o.Z, r = 4, gruppe = "" })
	end
	local rosi = amWeg("Ring", 0.004, 18)
	bewohner("Rallye-Rosi", rosi, 7, 8, "wikinger", "job:rallye", "Inselrallye starten")
	table.insert(belegt, { x = rosi.X, z = rosi.Z, r = 8, gruppe = "" })
	for i = 1, 20 do
		punkt("Rallyepunkt", amWeg("Ring", i / 20, 0).Position + Vector3.new(0, 3, 0)):SetAttribute("Nr", i)
	end

	-- Garage neben dem Haus mit Einfahrt zur Straße. Nur dort, wo es eben genug ist.
	local garagen = 0
	local function garage(cf: CFrame, b: number, seite: number, wand: Color3, dachfarbe: Color3)
		local dreh = CFrame.Angles(0, math.rad(drehungVon(cf)), 0)
		local mitte = CFrame.new(cf.X, 0, cf.Z) * dreh * CFrame.new(seite * (b / 2 + 7), 0, 0)
		-- Die Einfahrt beginnt an der Außenkante des Gehwegs
		local bis = strassenAbstand(cf.X, cf.Z) - strassenBreite(cf.X, cf.Z) / 2 - GEHWEG + 0.5
		local function o(x: number, z: number): Vector3
			return mitte * Vector3.new(x, 0, z)
		end
		local ende, halb = o(0, -bis), o(0, -(bis + 10) / 2)
		if not frei(mitte.X, mitte.Z, 9) or not frei(halb.X, halb.Z, 6) or not anLand(mitte.X, mitte.Z, 24)
			or strassenAbstand(mitte.X, mitte.Z) < 23 then
			return
		end
		local yEnde = standflaeche(ende.X, ende.Z)
		local tief: number, boden: number = math.huge, 0
		for _, q in { o(-6, -10), o(6, -10), o(-6, 9), o(6, 9), o(0, 0) } do
			local h = hoehe(q.X, q.Z)
			tief = math.min(tief, h)
			boden = math.max(boden, h)
		end
		boden += 0.12
		if boden - tief > 2.5 or math.abs(yEnde - boden) > 2 then
			return
		end
		-- Die Einfahrt darf nirgends im Gras verschwinden oder hoch in der Luft liegen
		for i = 0, 6 do
			for _, x in { -4.5, 4.5 } do
				local q = o(x, -10 - (bis - 10) * i / 6)
				local y = boden + (yEnde - boden) * i / 6 - hoehe(q.X, q.Z)
				if y < -0.02 or y > 2 then
					return
				end
			end
		end
		for _, l in lampenOrte do
			local q = mitte:Inverse() * l
			if math.abs(q.X) < 6.5 and q.Z < 0 and q.Z > -bis - 6 then
				return
			end
		end
		garagen += 1
		local basis = mitte + Vector3.new(0, boden, 0)
		local function g(name: string, gr: Vector3, x: number, y: number, z: number, farbe: Color3, material: Enum.Material)
			teil(name, gr, basis * CFrame.new(x, y, z), farbe, material)
		end
		g("Garagenboden", Vector3.new(13, 3, 19), 0, -1.5, -0.5, BETON, M.Concrete)
		g("Garagenwand", Vector3.new(0.8, 9, 18), -5.9, 4.5, 0, wand, M.Plaster)
		g("Garagenwand", Vector3.new(0.8, 9, 18), 5.9, 4.5, 0, wand, M.Plaster)
		g("Garagenwand", Vector3.new(11, 9, 0.8), 0, 4.5, 8.6, wand, M.Plaster)
		g("Garagentor", Vector3.new(11, 1.2, 0.8), 0, 8.4, -8.6, WEISS, M.Metal) -- hochgeklappt
		g("Dach", Vector3.new(13.4, 0.8, 19.4), 0, 9.4, 0, dachfarbe, M.Concrete)
		-- Die Ecken an der Straße folgen genau dem Gehweg, auch wenn der bergauf geht
		local rechts = dreh * Vector3.xAxis
		local von = basis * Vector3.new(0, 0, -9.8)
		local function anschluss(x: number): Vector3
			local q = Vector3.new(ende.X, 0, ende.Z) + rechts * x
			return q + Vector3.new(0, standflaeche(q.X, q.Z) - 0.02, 0)
		end
		local nachLinks, nachRechts = anschluss(-5), anschluss(5)
		viereck("Einfahrt", von - rechts * 5, von + rechts * 5, nachRechts, nachLinks, rgb(150, 148, 142), M.Concrete, 2)
		-- Seitlich sanft auf die Wiese hinunter
		for _, x in { -1, 1 } do
			local i1, i2 = von + rechts * 5 * x, if x < 0 then nachLinks else nachRechts
			local function aussen(q: Vector3): Vector3
				-- Direkt an der Garage schmal, damit dort keine Stirnseite vorsteht
				local weit = if q == i1 then 1.4 else math.clamp((q.Y - hoehe(q.X, q.Z)) * 4, 1.5, 7)
				local e = q + rechts * weit * x
				return Vector3.new(e.X, math.min(hoehe(e.X, e.Z) - 0.05, q.Y), e.Z)
			end
			local u = Vector3.new(0, 0.02, 0)
			for i = 0, 2 do
				local p1, p2 = i1:Lerp(i2, i / 3), i1:Lerp(i2, (i + 1) / 3)
				if math.max(p1.Y - hoehe(p1.X, p1.Z), p2.Y - hoehe(p2.X, p2.Z)) > 0.15 then
					viereck("Boeschung", p1 - u, p2 - u, aussen(p2), aussen(p1), GRAS:Lerp(rgb(140, 170, 92), math.clamp(p1.Y / 45, 0, 1)), M.LeafyGrass, 1.5)
				end
			end
		end
		punkt("Garagenplatz", Vector3.zero).CFrame = basis
		table.insert(belegt, { x = mitte.X, z = mitte.Z, r = 9, gruppe = "" })
		table.insert(belegt, { x = halb.X, z = halb.Z, r = 7, gruppe = "" })
	end

	local nummer = 0
	local function siedle(cf: CFrame, ohneKunde: boolean?)
		nummer += 1
		local n = nummer
		local b, t = 22 + n * 5 % 7, 20 + n * 3 % 4
		local x, z = cf.X, cf.Z
		if not frei(x, z, 16) or not anLand(x, z, 24) or strassenAbstand(x, z) < 35 then
			return
		end
		local farbe = n % 5 + 1
		local drehung = drehungVon(cf)
		-- Vor dem Haus bauen, damit das eigene Haus nicht als Hindernis zählt
		if garagen < 45 and n % 5 < 2 then
			garage(cf, b, if n % 2 == 0 then 1 else -1, bunt[farbe], dach[n * 2 % 5 + 1])
		end
		haus(x, z, drehung, {
			b = b, t = t, h = if n % 3 == 0 then 21 else 12, wand = bunt[farbe], dach = dach[n * 2 % 5 + 1],
			stoff = if farbe == 2 then M.Brick elseif n % 7 == 0 then M.WoodPlanks else M.Plaster, garten = true, kunde = not ohneKunde,
		})
		if n % 5 == 3 then
			local o = cf * Vector3.new(b / 2 + 5, 0, -6)
			if frei(o.X, o.Z, 2.5) and strassenAbstand(o.X, o.Z) > 21 then
				schneemann(o.X, o.Z, n)
			end
		end
	end
	for _, w in { { "Mitte", 64 }, { "Nord", 84 }, { "Ost", 84 }, { "Sued", 56 }, { "West", 84 }, { "Nordost", 90 }, { "Suedost", 72 }, { "Suedwest", 72 }, { "Nordwest", 90 }, { "Ring", 170 }, { "Huegelweg", 110 } } :: { any } do
		local kurve = wege[w[1]]
		local laenge = 0
		for i = 1, #kurve - 1 do
			laenge += (kurve[i + 1] - kurve[i]).Magnitude
		end
		local anzahl = math.floor(laenge / w[2])
		for i = 1, anzahl do
			-- Leicht versetzt und unterschiedlich weit weg: wirkt gewachsen statt abgezirkelt
			siedle(amWeg(w[1], (i - 0.5 + zufall() * 0.2) / anzahl, 38 + zufall() * 6))
			siedle(amWeg(w[1], (i - 0.3 + zufall() * 0.2) / anzahl, -38 - zufall() * 6))
		end
	end

	---------------------------------------------------------------- Leuchtturminsel
	gruppe("Leuchtturm")
	local von, bis = Vector3.new(-1105, 0, 657), Vector3.new(-1322, 0, 719)
	local bruecke = blick((von + bis) / 2, bis)
	local lang = (bis - von).Magnitude
	teil("Bruecke", Vector3.new(16, 1, lang), bruecke * CFrame.new(0, -0.45, 0), HOLZ, M.WoodPlanks)
	for _, s in { -7.6, 7.6 } do
		teil("Gelaender", Vector3.new(0.5, 0.5, lang), bruecke * CFrame.new(s, 3.4, 0), STAMM, M.Wood)
		for k = -5, 5 do
			teil("Gelaender", Vector3.new(0.6, 3.6, 0.6), bruecke * CFrame.new(s, 1.7, k * lang / 11), STAMM, M.Wood)
			if k % 2 == 0 then
				local pf = bruecke * Vector3.new(s, -12, k * lang / 11)
				saeule("Pfahl", 24, 1.6, pf, STAMM, M.Wood)
			end
		end
	end
	for i = 0, 5 do
		saeule("Turm", 9, 20 - i * 1.6, Vector3.new(-1430, 4.5 + i * 9, 750), if i % 2 == 0 then WEISS else rgb(200, 55, 50), M.Concrete)
	end
	saeule("Kanzel", 1, 17, Vector3.new(-1430, 54.5, 750), rgb(70, 72, 80), M.Metal)
	saeule("Leuchte", 6, 8, Vector3.new(-1430, 58, 750), rgb(255, 240, 170), M.Neon)
	saeule("Dach", 2, 12, Vector3.new(-1430, 62, 750), rgb(200, 55, 50))
	table.insert(belegt, { x = -1430, z = 750, r = 16, gruppe = "" })

	---------------------------------------------------------------- Bäume in kleinen Hainen über die Insel verteilt
	gruppe("Natur")
	aufKarte = false
	for _ = 1, 105 do
		local mx, mz = (zufall() - 0.5) * 2700, (zufall() - 0.5) * 2500
		local tannen = mz < -350 and zufall() < 0.65
		for _ = 1, 4 do
			local x, z = mx + (zufall() - 0.5) * 62, mz + (zufall() - 0.5) * 62
			local g = 0.85 + zufall() * 0.5
			if anLand(x, z, 14) and strassenAbstand(x, z) > 21 and frei(x, z, 7) then
				baum(x, z, g, if tannen then "tanne" else nil)
			end
		end
	end
	aufKarte = true

	---------------------------------------------------------------- Winterinsel
	gruppe("Winterinsel")
	-- Weihnachtsmarkt
	local markt = Vector3.new(2010, hoehe(2010, 320), 320)
	table.insert(belegt, { x = 2010, z = 320, r = 62, gruppe = "" })
	table.insert(belegt, { x = 1960, z = 60, r = 74, gruppe = "" })
	saeule("Platz", 0.3, 104, markt, rgb(190, 180, 170), M.Cobblestone)
	christbaum(2010, 320)
	for i = 0, 7 do
		local cf = CFrame.new(markt) * CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 0, 39) -- Theke zeigt zum Baum
		local f = ({ rgb(195, 45, 50), rgb(45, 125, 75) })[i % 2 + 1]
		teil("Bude", Vector3.new(13, 3.4, 1), cf * CFrame.new(0, 1.8, -3.5), HOLZ, M.WoodPlanks)
		teil("Bude", Vector3.new(13, 9, 1), cf * CFrame.new(0, 4.6, 3.5), HOLZ, M.WoodPlanks)
		for _, s in { -1, 1 } do
			teil("Bude", Vector3.new(1, 9, 7), cf * CFrame.new(s * 6, 4.6, 0), HOLZ, M.WoodPlanks)
			teil("Dach", Vector3.new(15, 0.6, 6.4), cf * CFrame.new(0, 10.4, s * 2.6) * CFrame.Angles(s * 0.45, 0, 0), f, M.WoodPlanks)
		end
		teil("Lichterkette", Vector3.new(14, 0.4, 0.4), cf * CFrame.new(0, 8.8, -5.2), rgb(255, 215, 120), M.Neon)
		schild(({ "LEBKUCHEN", "KAKAO", "MANDELN", "MÜTZEN", "WAFFELN", "KERZEN", "SPIELZEUG", "PUNSCH" })[i + 1], Vector3.new(11, 1.8, 0.4), cf * CFrame.new(0, 7.6, -3.9), f)
		bewohner("Marktfrau", cf * CFrame.new(0, 0.2, 0), i + 1, i % 5 + 1, ({ "party", "kappe", "", "wikinger" })[i % 4 + 1])
	end
	for i, p in { { 1975, 290 }, { 2046, 352 }, { 1985, 366 }, { 1892, 90 }, { 2022, 20 } } do
		schneemann(p[1], p[2], i)
	end
	for i = 0, 3 do
		local w = i * math.pi / 2 + 0.4
		lampe(2010 + math.cos(w) * 26, 320 + math.sin(w) * 26)
	end
	-- Zugefrorener See
	local see = hoehe(1960, 60)
	for i, l in { { 1950, 55, 104 }, { 1984, 78, 84 }, { 1968, 30, 70 } } do
		saeule("Ufer", 0.5, l[3] + 10, Vector3.new(l[1], see + 0.04 - i * 0.01, l[2]), rgb(225, 205, 150), M.Sand)
		saeule("See", 0.4, l[3], Vector3.new(l[1], see + 0.2 + i * 0.01, l[2]), rgb(70, 160, 220), M.Glass)
	end
	bank(CFrame.new(1898, hoehe(1898, 40), 40) * CFrame.Angles(0, -math.pi / 2, 0))

	-- Gipfel mit Hütte, Fahne und Start der Rodelbahn
	local gipfel = CFrame.new(BERG.x, hoehe(BERG.x, BERG.z), BERG.z)
	haus(BERG.x - 14, BERG.z - 12, 180, { b = 24, t = 20, h = 12, wand = rgb(150, 105, 70), dach = rgb(150, 60, 50), stoff = M.WoodPlanks, titel = "GIPFELHÜTTE" })
	saeule("Fahnenmast", 26, 0.8, (gipfel * CFrame.new(-4, 13, 18)).Position, WEISS)
	teil("Fahne", Vector3.new(8, 5, 0.2), gipfel * CFrame.new(0.2, 23, 18), rgb(225, 50, 60), M.Fabric)
	bank(gipfel * CFrame.new(-22, 0, 20) * CFrame.Angles(0, 0.8, 0))
	local bahn = gipfel * CFrame.Angles(0, -math.rad(55) - math.pi / 2, 0) -- -Z zeigt bergab
	local oben, unten = Vector3.new(0, 7, -34), Vector3.new(0, 2.6 - BERG.hoch, -300)
	local lang = (unten - oben).Magnitude
	local steil = math.atan2(oben.Y - unten.Y, 266)
	local rinne = bahn * CFrame.new((oben + unten) / 2) * CFrame.Angles(-steil, 0, 0)
	local eis = teil("Rodelbahn", Vector3.new(12, 1, lang), rinne * CFrame.new(0, -0.5, 0), rgb(175, 220, 245), M.Ice)
	eis.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)
	for _, s in { -6.5, 6.5 } do
		teil("Bande", Vector3.new(1, 3.4, lang), rinne * CFrame.new(s, 0.7, 0), rgb(215, 60, 60), M.WoodPlanks)
	end
	for i = 1, 5 do
		teil("Stufe", Vector3.new(12, i * 1.4, 2.4), bahn * CFrame.new(0, i * 0.7, -34 + 4.4 + (5 - i) * 2.4 + 1.2), HOLZ, M.WoodPlanks)
	end
	teil("Podest", Vector3.new(14, 7, 4.8), bahn * CFrame.new(0, 3.5, -32), HOLZ, M.WoodPlanks)
	schild("RODELBAHN\nMit R rutschst du!", Vector3.new(14, 5, 0.6), bahn * CFrame.new(16, 9, -22) * CFrame.Angles(0, math.pi, 0), rgb(40, 110, 190))
	saeule("Pfosten", 8, 0.8, (bahn * CFrame.new(16, 4, -22.6)).Position, STAMM, M.Wood)
	-- Die Bahn bleibt frei von Bäumen
	for i = 1, 9 do
		local o = bahn * Vector3.new(0, 0, -34 - i * 29)
		table.insert(belegt, { x = o.X, z = o.Z, r = 14, gruppe = "" })
	end
	table.insert(belegt, { x = BERG.x, z = BERG.z, r = 48, gruppe = "" })

	for i = 1, 24 do
		siedle(amWeg("Winterring", (i - 0.5 + zufall() * 0.2) / 24, 38 + zufall() * 6), true)
		siedle(amWeg("Winterring", (i - 0.2 + zufall() * 0.2) / 24, -38 - zufall() * 6), true)
	end
	aufKarte = false
	for _ = 1, 34 do
		local mx, mz = 2210 + (zufall() - 0.5) * 1100, 80 + (zufall() - 0.5) * 1200
		for _ = 1, 4 do
			local x, z = mx + (zufall() - 0.5) * 62, mz + (zufall() - 0.5) * 62
			local g = 0.9 + zufall() * 0.6
			if anLand(x, z, 14) and strassenAbstand(x, z) > 24 and frei(x, z, 7) then
				baum(x, z, g, "tanne")
			end
		end
	end
	aufKarte = true

	---------------------------------------------------------------- Ziplines: vom Gipfel auf ein Hochhaus der Stadt und weiter zur Pizzeria
	gruppe("Zipline")
	-- "von" und "nach" sind Standhöhen; das Seil hängt 8 höher. Gefahren wird im Client (Zipline).
	local SEIL = Vector3.new(0, 8, 0)
	local function zipline(nr: number, start: Vector3, ziel: Vector3)
		local a, b = start + SEIL, ziel + SEIL
		local lang = (b - a).Magnitude
		local lage = fahrbahnLage(a, b)
		local stuecke = math.ceil(lang / 1500)
		for i = 1, stuecke do
			local s = teil("Seil", Vector3.new(0.3, 0.3, lang / stuecke), lage * CFrame.new(0, 0, ((i - 0.5) / stuecke - 0.5) * lang), rgb(45, 48, 55), M.Metal)
			s.CanCollide = false
		end
		local vor = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
		for i, p in { start - vor * 3, ziel + vor * 1.5 } do
			for _, s in { -2.2, 2.2 } do
				teil("Pfosten", Vector3.new(0.7, 9, 0.7), blick(p + Vector3.new(0, 4.5, 0), p + vor + Vector3.new(0, 4.5, 0)) * CFrame.new(s, 0, 0), rgb(215, 60, 60), M.Metal)
			end
			teil("Pfosten", Vector3.new(5.1, 0.7, 0.7), blick(p + Vector3.new(0, 8.8, 0), p + vor + Vector3.new(0, 8.8, 0)), rgb(215, 60, 60), M.Metal)
			if i == 1 then
				local griff = punkt("Ziplinestart", p + vor * 2 + Vector3.new(0, 3, 0))
				griff:SetAttribute("Von", start)
				griff:SetAttribute("Nach", ziel)
				knopf(griff, "zipline:" .. nr, "Zipline", "Runtersausen")
			end
		end
	end
	-- Startrampe neben der Gipfelhütte
	local rampe = Vector3.new(2311, gipfel.Y + 5, 0)
	teil("Podest", Vector3.new(12, 1, 12), CFrame.new(rampe - Vector3.new(0, 0.5, 0)), HOLZ, M.WoodPlanks)
	for _, sx in { -5, 5 } do
		for _, sz in { -5, 5 } do
			teil("Stuetze", Vector3.new(1, 22, 1), CFrame.new(rampe + Vector3.new(sx, -12, sz)), STAMM, M.Wood)
		end
	end
	local stufen = math.ceil((rampe.Y - hoehe(2311, 24)) / 1.3)
	for i = 1, stufen do
		teil("Stufe", Vector3.new(8, 10, 2), CFrame.new(2311, rampe.Y - i * 1.3 - 5, 5 + i * 2), HOLZ, M.WoodPlanks)
	end
	schild("ZIPLINE\nin die Stadt", Vector3.new(10, 4, 0.5), CFrame.new(2321, rampe.Y + 4, 8) * CFrame.Angles(0, math.pi, 0), rgb(40, 110, 190))
	zipline(1, rampe - Vector3.new(4, 0, 0), Vector3.new(126, 57.1, -127))
	-- Podest, damit die Füße nicht über die Dachkante schrammen
	teil("Podest", Vector3.new(7, 2, 7), CFrame.new(110, 58.1, -113.4), HOLZ, M.WoodPlanks)
	zipline(2, Vector3.new(109, 59.1, -112.2), Vector3.new(46, 15.1, -61))

	---------------------------------------------------------------- Klappbrücke
	-- Bewegt wird sie auf jedem Gerät (Klappbruecke im Client) nach dem Zustand, den der Server vorgibt.
	-- "Zu" merkt sich die Lage in geschlossener Stellung.
	gruppe("Klappbruecke")
	local STEIN, STAHL = rgb(150, 150, 155), rgb(170, 45, 45)
	local by, bz, hb = BRUECKE.y, BRUECKE.z, BRUECKE.halb
	local angelW, angelO = BRUECKE.x - BRUECKE.fluegel, BRUECKE.x + BRUECKE.fluegel
	local function beweglich(p: BasePart, art: string, seite: number, angel: Vector3?)
		p:SetAttribute("Beweglich", art)
		p:SetAttribute("Seite", seite)
		p:SetAttribute("Zu", p.CFrame)
		if angel then
			p:SetAttribute("Angel", angel)
		end
	end
	local function decke(x1: number, y1: number, x2: number, y2: number)
		viereck("Fahrbahn", Vector3.new(x1, y1, bz - hb), Vector3.new(x1, y1, bz + hb), Vector3.new(x2, y2, bz + hb), Vector3.new(x2, y2, bz - hb), ASPHALT, M.Asphalt, 2)
		local a, b = Vector3.new(x1, y1, bz), Vector3.new(x2, y2, bz)
		local lage = fahrbahnLage(a, b)
		local l = (b - a).Magnitude
		if l > 20 then
			teil("Bruecke", Vector3.new(hb * 2 + 1.6, 1.6, l), lage * CFrame.new(0, -1.4, 0), STEIN, M.Concrete)
			for _, s in { -1, 1 } do
				teil("Gelaender", Vector3.new(0.6, 0.5, l), lage * CFrame.new(s * (hb + 0.4), 3.6, 0), STAHL, M.Metal)
				teil("Gelaender", Vector3.new(0.4, 0.4, l), lage * CFrame.new(s * (hb + 0.4), 2, 0), STAHL, M.Metal)
				for k = 0, math.floor(l / 12) do
					teil("Gelaender", Vector3.new(0.7, 4.6, 0.7), CFrame.new((lage * CFrame.new(s * (hb + 0.4), 1.4, -l / 2 + 1 + k * (l - 2) / math.floor(l / 12))).Position), STAHL, M.Metal)
				end
			end
		end
	end
	local UNTEN = 0.07
	decke(BRUECKE.west - 10, UNTEN, BRUECKE.west, UNTEN)
	decke(BRUECKE.west, UNTEN, BRUECKE.west + 110, by)
	decke(BRUECKE.west + 110, by, angelW, by)
	decke(angelO, by, BRUECKE.ost - 110, by)
	decke(BRUECKE.ost - 110, by, BRUECKE.ost, UNTEN)
	decke(BRUECKE.ost, UNTEN, BRUECKE.ost + 10, UNTEN)
	for _, seite in { -1, 1 } do
		local angelX = if seite < 0 then angelW else angelO
		local angel = Vector3.new(angelX, by - 1, bz)
		-- Flügel: reicht von der Angel bis zur Mitte
		local l = BRUECKE.fluegel
		local mitte = CFrame.new(angelX - seite * l / 2, by, bz)
		local function f(name: string, gr: Vector3, x: number, y: number, z: number, farbe: Color3, material: Enum.Material)
			beweglich(teil(name, gr, mitte * CFrame.new(x, y, z), farbe, material), "Fluegel", seite, angel)
		end
		f("Fluegel", Vector3.new(l, 2, hb * 2), 0, -1, 0, ASPHALT, M.Asphalt)
		f("Fluegel", Vector3.new(l - 0.4, 1.4, hb * 2 + 1.6), 0, -1.6, 0, STAHL, M.Metal)
		f("Fluegel", Vector3.new(1.4, 0.06, hb * 2), -seite * (l / 2 - 0.8), 0.01, 0, rgb(245, 200, 60), M.SmoothPlastic)
		for _, s in { -1, 1 } do
			f("Gelaender", Vector3.new(l - 0.4, 0.5, 0.6), 0, 3.6, s * (hb + 0.4), STAHL, M.Metal)
			f("Gelaender", Vector3.new(l - 0.4, 0.4, 0.4), 0, 2, s * (hb + 0.4), STAHL, M.Metal)
			for k = -1, 1 do
				f("Gelaender", Vector3.new(0.7, 4.6, 0.7), k * (l / 2 - 1.4), 1.4, s * (hb + 0.4), STAHL, M.Metal)
			end
			-- Türme und Pfeiler
			local tx = angelX + seite * 4
			teil("Brueckenturm", Vector3.new(7, 46, 6), CFrame.new(tx, 1, bz + s * (hb + 4.6)), STEIN, M.Brick)
			teil("Turmdach", Vector3.new(8.4, 1.4, 7.4), CFrame.new(tx, 24.6, bz + s * (hb + 4.6)), rgb(120, 60, 55), M.Slate)
			kugel("Lampe", 2.4, Vector3.new(tx, 26.4, bz + s * (hb + 4.6)), rgb(255, 240, 190)):AddTag("Lampe")
			local ampel = kugel("Ampel", 1.8, Vector3.new(tx + seite * 3.6, 16, bz + s * (hb + 3)), rgb(70, 220, 100), M.Neon)
			beweglich(ampel, "Ampel", seite)
		end
		teil("Pfeiler", Vector3.new(16, 34, hb * 2 + 6), CFrame.new(angelX + seite * 8, by - 2.4 - 17, bz), STEIN, M.Concrete)
		teil("Pfeiler", Vector3.new(6, 34, hb * 2), CFrame.new(if seite < 0 then BRUECKE.west + 80 else BRUECKE.ost - 80, -13.4, bz), STEIN, M.Concrete)
		-- Schaltkasten
		local kasten = teil("Schaltkasten", Vector3.new(2, 4, 2), CFrame.new(angelX + seite * 18, by + 2, bz + hb - 1.4), rgb(60, 110, 180), M.Metal)
		knopf(kasten, if seite < 0 then "bruecke:west" else "bruecke:ost", "Klappbrücke", "Hochklappen")
	end
	-- Das Schiff, für das die Brücke aufgeht. Es wartet südlich und fährt abwechselnd hin und her.
	local hafen = CFrame.new(BRUECKE.x, -4, bz)
	local function sch(name: string, gr: Vector3, x: number, y: number, z: number, farbe: Color3, material: Enum.Material?, klasse: string?)
		beweglich(teil(name, gr, hafen * CFrame.new(x, y, z), farbe, material, klasse), "Schiff", 0)
	end
	sch("Schiff", Vector3.new(16, 7, 34), 0, 2, 3, rgb(40, 70, 120), M.Metal)
	sch("Schiff", Vector3.new(16.4, 1, 34.4), 0, 5.8, 3, WEISS, M.Metal)
	sch("Schiff", Vector3.new(10, 7, 10), 0, 9, -19, rgb(40, 70, 120), M.Metal)
	sch("Schiff", Vector3.new(12, 6, 12), 0, 9, 11, WEISS, M.Metal)
	sch("Schiff", Vector3.new(12.2, 2, 8), 0, 10, 9, rgb(120, 180, 215), M.Glass)
	sch("Schiff", Vector3.new(4, 9, 4), 0, 16, 13, rgb(215, 60, 50), M.Metal)
	sch("Schiff", Vector3.new(1, 26, 1), 0, 19, -8, STAMM, M.Wood)
	sch("Schiff", Vector3.new(0.3, 5, 7), 0, 29, -4, rgb(225, 50, 60), M.Fabric)
	for i, f in { rgb(210, 70, 60), rgb(80, 150, 90), rgb(235, 190, 70) } do
		sch("Schiff", Vector3.new(5, 4, 5), (i - 2) * 5.2, 8.3, -2, f, M.Metal)
	end
	ordner:SetAttribute("Mitte", Vector3.new(BRUECKE.x, by, bz))
	ordner:SetAttribute("Zustand", "zu")
	schild("WINTERINSEL ➜", Vector3.new(18, 5, 0.6), CFrame.new(1250, 9, 126) * CFrame.Angles(0, math.rad(90), 0), rgb(40, 110, 190))
	saeule("Pfosten", 9, 0.8, Vector3.new(1250.7, 4.5, 126), STAMM, M.Wood)

	mitGelaende = false
	-- Stadt und Vorstadt wurden für 0,4 höhere Grundstücke geplant: als Ganzes auf Straßenhöhe absenken
	for _, name in { "Park", "Geschaefte", "Wohnviertel", "Sportplatz", "Muellhof", "Vorstadt", "Taxistand" } do
		for _, d in (stadt:FindFirstChild(name) :: Instance):GetDescendants() do
			if d:IsA("BasePart") then
				d.CFrame = CFrame.new(0, -0.4, 0) * d.CFrame
			end
		end
	end

	---------------------------------------------------------------- Versteckte goldene Enten
	gruppe("Enten")
	local function enteIn(gebiet: string, x: number, y: number, z: number)
		local o = lage[gebiet] * Vector3.new(x, y, z)
		ente(o.X, o.Y, o.Z)
	end
	ente(-80, 9.4, -80 + 3.5) -- Brunnenschale
	ente(-60, 13.5, -112) -- Podest der Rutsche
	ente(40, 15.1, -56) -- Dach der Pizzeria
	ente(80, 0.2, -92) -- Gasse hinter dem Autohaus
	enteIn("Strand", -80, 0.6, 684) -- Ende des Stegs
	enteIn("Bergland", -321, 70, -334) -- Berggipfel
	ente(118, 0.9, 96) -- im Müllcontainer
	ente(250, 0, -60) -- hinter der Scheune
	ente(222, 0, -112) -- neben dem Silo
	ente(-134, 0.2, 134) -- Wohnviertel, Ecke
	ente(56, 0.2, 137) -- hinter dem Tor
	ente(-250, 0, 140) -- hinter dem Pool
	ente(-85, 0, -240) -- Vorstadt, hinter den Häusern
	ente(185, -1.4, 1000) -- Palme am Südoststrand
	ente(-1445, 0, 772) -- hinter dem Leuchtturm
	enteIn("Seedorf", 370, 1.2, 357) -- Insel im See
	enteIn("Bergland", -430, 30, -215) -- kleiner Berg
	enteIn("Wald", 190, 0, -470) -- hinten im Wald
	enteIn("Flughafen", 350, 0.2, -395) -- unter dem Flugzeug
	enteIn("Flughafen", 330, 20.5, -275) -- Dach vom Flughafen
	enteIn("Kirmes", -330, 0.2, 374) -- unter dem Riesenrad
	enteIn("Bauernland", 330, 0, 64) -- hinter dem Glashaus
	ente(-262, 0, -98) -- hinter dem Feuerwehrturm
	ente(1347, -1.5, 150) -- Oststrand
	ente(-90, 0, 235) -- hinter dem Busbahnhof

	---------------------------------------------------------------- Winter: Schnee über alles
	local SCHNEE = rgb(238, 243, 250)
	local HELL: { [string]: number } = { Strand = 0.8, Ufer = 0.7, Fels = 0.5, Gehweg = 0.45, Fussweg = 0.45, Strasse = 0.1, Fahrbahn = 0.1, Acker = 0.6, Beet = 0.5, Weg = 0.4, Platz = 0.3, Vorplatz = 0.4, Zelt = 0.35, Stapel = 0.3, Turmdach = 0.75, Silodach = 0.7, First = 0.75, Hof = 0.4, Pfad = 0.4 }
	local KLEIN: { [string]: boolean } = {}
	for _, name in { "Fenster", "Fensterrahmen", "Fensterbank", "Sprosse", "Knauf", "Tuer", "Tuerrahmen", "Briefkasten", "Hecke", "Pfad", "Stufe", "Regenrinne", "First", "Gesims", "Sockel", "Fundament", "Schornsteinkopf", "Christbaumkugel", "Schneemann" } do
		KLEIN[name] = true
	end
	local EIS: { [string]: boolean } = { See = true, Pool = true, Wasser = true }
	for _, d in stadt:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local p = d :: any
		if KLEIN[p.Name] then
			p.CastShadow = false -- spart viel Rechenzeit und fällt nicht auf
		end
		if p.Name == "Laub" or p.Name == "Krone" then
			-- Tannen (Zylinder) tragen auf jeder zweiten Lage Schnee, Laubbäume sind bereift
			if p.Shape == Enum.PartType.Ball then
				p.Color = p.Color:Lerp(SCHNEE, 0.8)
				p.Material = M.Snow
			elseif p:GetAttribute("Schnee") then
				p:SetAttribute("Schnee", nil)
				p.Color = SCHNEE
				p.Material = M.Snow
			end
		elseif p.Name == "Rasen" then
			p.Color = rgb(200, 224, 238)
			p.Material = M.Snow
		elseif p.Name == "Linie" and p.Parent.Name == "Sportplatz" then
			p.Color = rgb(215, 70, 70)
		elseif p.Material == M.LeafyGrass or p.Material == M.Grass then
			p.Color = p.Color:Lerp(SCHNEE, if p.Name == "Hecke" then 0.6 else 0.93)
			p.Material = M.Snow
		elseif EIS[p.Name] then
			p.Color = rgb(188, 224, 242)
			p.Material = M.Ice
		elseif p.Name == "Dach" then
			p.Color = p.Color:Lerp(SCHNEE, 0.72)
			p.Material = M.Snow
		elseif p.Name == "Regenrinne" and p.Size.X < 33 then
			-- Lichterketten an den Häusern
			p.Name = "Lichterkette"
			p.Color = ({ rgb(255, 210, 110), rgb(255, 90, 80), rgb(110, 220, 130), rgb(110, 180, 255) })[math.floor(math.abs(p.CFrame.X)) % 4 + 1]
			p.Material = M.Neon
		elseif HELL[p.Name] then
			p.Color = p.Color:Lerp(SCHNEE, HELL[p.Name])
		end
	end
	spritz.Material = M.Ice
	funken:Destroy()

	gruppe("Verkehrsnetz")
	for _, n in netzText do
		local wert = Instance.new("StringValue")
		wert.Name = n.name
		wert.Value = n.text
		wert.Parent = ordner
	end
	return stadt
end

return Welt
