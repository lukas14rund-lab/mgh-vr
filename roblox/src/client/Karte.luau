--!strict
-- Kleine Karte unten links und große Karte (Taste M). Beide werden aus den Teilen der Stadt
-- gezeichnet, ein Umbau in Welt.luau erscheint also von selbst. Norden ist oben.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))

local Karte = {}

local HALB = 2230 -- halbe Kantenlänge des gezeigten Gebiets in Studs
local MITTE_X = 620 -- beide Inseln sollen ins Bild passen
local AUSSCHNITT = 280 -- so viele Studs zeigt die kleine Karte
local MEER, TINTE, PAPIER = Color3.fromRGB(80, 170, 225), Color3.fromRGB(38, 42, 66), Color3.fromRGB(255, 250, 238)

-- Nur was von oben sichtbar und wichtig ist. Enten fehlen mit Absicht: Die soll man suchen!
local ZEIGEN: { [string]: boolean } = {}
for _, name in {
	"Ufer", "Strand", "Wiese", "Strasse", "Gehweg", "Grundstueck", "Weg", "Platz", "Becken", "Wasser", "Trampolin",
	"Rutsche", "Podest", "Vorplatz", "Dach", "Rasen", "Hof", "Container", "Acker", "Krone", "Obstkiste", "Heuballen",
	"See", "Wagen", "Rumpf", "Fluegel", "Gondel", "Zelt", "Beet", "Glashaus", "Silo", "Silodach", "Steg", "Bruecke", "Poolrand", "Pool", "Fels", "Schirm", "Rampe", "Fluegel", "Rodelbahn", "Bude",
} do
	ZEIGEN[name] = true
end

-- Orte an den Knöpfen der Stadt: Aktion -> Bild, Name. "hoch" setzt den Namen über das Bild.
local ORTE: { [string]: { bild: string, name: string, hoch: boolean? } } = {
	["job:pizza"] = { bild = "🍕", name = "Pizzeria" },
	["laden:fahrzeuge"] = { bild = "🚗", name = "Autohaus", hoch = true },
	["laden:kleidung"] = { bild = "👕", name = "Mode" },
	["job:muell"] = { bild = "🗑️", name = "Müllhof" },
	["job:obst"] = { bild = "🍎", name = "Obsthof" },
	["job:taxi"] = { bild = "🚕", name = "Taxi", hoch = true },
	["job:rennen"] = { bild = "🏁", name = "Rennen", hoch = true },
	["job:rallye"] = { bild = "🏎️", name = "Rallye", hoch = true },
	["zipline:1"] = { bild = "🚠", name = "Zipline", hoch = true },
	["bruecke:west"] = { bild = "🌉", name = "Klappbrücke", hoch = true },
	["job:eis"] = { bild = "☕", name = "Kakao", hoch = true },
	["job:post"] = { bild = "📦", name = "Post" },
	["job:holz"] = { bild = "🪵", name = "Sägewerk" },
	["job:koffer"] = { bild = "🧳", name = "Flughafen" },
	["job:feuer"] = { bild = "🚒", name = "Feuerwehr" },
	["job:blumen"] = { bild = "🌻", name = "Gärtnerei" },
	["job:bus"] = { bild = "🚌", name = "Bus" },
	["job:angeln"] = { bild = "🎣", name = "Angeln" },
}
-- Gebiete, sichtbar solange man herausgezoomt ist
local VIERTEL = {
	{ "Innenstadt", 0, 70 }, { "Bergland", -820, -440 }, { "Wald", 250, -900 }, { "Flughafen", 900, -700 }, { "Bauernland", 820, 190 },
	{ "Seedorf", 640, 730 }, { "Kirmes", -650, 680 }, { "Südstrand", 150, 1040 }, { "Leuchtturm", -1330, 880 },
	{ "Winterinsel", 2160, 640 }, { "Winterberg", 2350, -120 },
}

-- Die kleine Karte blendet weit entfernte Kacheln aus, damit das Mitlaufen flüssig bleibt
type Kachel = { feld: Frame, x: number, z: number }
type Ansicht = { flaeche: Frame, ich: TextLabel, ziel: Frame, andere: { [Player]: Frame }, namen: { TextLabel }, bilder: { TextLabel }, viertel: { TextLabel }, kacheln: { Kachel } }

local function neu(klasse: string, werte: { [string]: any }, eltern: Instance?): any
	local o = Instance.new(klasse :: any) :: any
	for k, v in werte do
		o[k] = v
	end
	if eltern then
		o.Parent = eltern
	end
	return o
end

local function aufKarte(p: Vector3): UDim2
	return UDim2.fromScale((p.X - MITTE_X + HALB) / (HALB * 2), (p.Z + HALB) / (HALB * 2))
end

local MITTE = Vector2.new(0.5, 0.5)

local KACHEL = 320

local function zeichneStadt(flaeche: Frame): { Kachel }
	local kacheln: { [string]: Kachel } = {}
	local teile: { BasePart } = {}
	for _, d in workspace:WaitForChild("Stadt"):GetDescendants() do
		if d:IsA("BasePart") and ZEIGEN[d.Name] and math.max(d.Size.X, d.Size.Y, d.Size.Z) >= (if d.Name == "Krone" then 8 else 6) then
			table.insert(teile, d)
		end
	end
	-- Von unten nach oben malen, damit Dächer über Wiesen liegen
	local function oben(p: BasePart): number
		return p.CFrame.Position.Y + math.abs(p.CFrame.RightVector.Y) * p.Size.X / 2 + math.abs(p.CFrame.UpVector.Y) * p.Size.Y / 2
	end
	table.sort(teile, function(a, b)
		return oben(a) < oben(b)
	end)
	for i, p in teile do
		local cf, breite, tiefe = p.CFrame, p.Size.X, p.Size.Z
		if p.Name == "Strasse" then
			tiefe += 14 -- schließt die Fugen in den Kurven
		end
		local rund = false
		local rechts = cf.RightVector
		if p:IsA("Part") and p.Shape == Enum.PartType.Ball then
			rund = true
		elseif math.abs(rechts.Y) > 0.9 then
			-- aufgerichteter Zylinder: von oben ein Kreis
			breite = p.Size.Y
			rund = true
			rechts = Vector3.xAxis
		end
		local f = neu("Frame", {
			AnchorPoint = MITTE, Position = aufKarte(cf.Position), Size = UDim2.fromScale(breite / (HALB * 2), tiefe / (HALB * 2)),
			Rotation = if rund then 0 else math.deg(math.atan2(rechts.Z, rechts.X)),
			BackgroundColor3 = p.Color, BorderSizePixel = 0, ZIndex = i,
		})
		if math.max(breite, tiefe) > 300 then
			f.Parent = flaeche -- Inselflächen liegen ganz unten
		else
			local kx, kz = math.floor(cf.Position.X / KACHEL), math.floor(cf.Position.Z / KACHEL)
			local k = kacheln[kx .. "/" .. kz]
			if not k then
				k = {
					feld = neu("Frame", { Name = "Kachel", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = #teile + 1 }, flaeche),
					x = (kx + 0.5) * KACHEL, z = (kz + 0.5) * KACHEL,
				}
				kacheln[kx .. "/" .. kz] = k
			end
			f.Parent = k.feld
		end
		if rund then
			neu("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
		end
	end
	local liste: { Kachel } = {}
	for _, k in kacheln do
		table.insert(liste, k)
	end
	return liste
end

local function punkt(eltern: Instance, groesse: number, farbe: Color3): Frame
	local f = neu("Frame", {
		AnchorPoint = MITTE, Size = UDim2.fromOffset(groesse, groesse), BackgroundColor3 = farbe, BorderSizePixel = 0, ZIndex = 3,
	}, eltern)
	neu("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
	neu("UIStroke", { Color = TINTE, Thickness = 2 }, f)
	return f
end

local function baueAnsicht(eltern: Instance, bildGroesse: number): Ansicht
	local flaeche = neu("Frame", { Name = "Flaeche", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, eltern)
	local kacheln = zeichneStadt(neu("Frame", { Name = "Stadt", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, flaeche))
	local zeichen = neu("Frame", { Name = "Zeichen", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, flaeche)

	local namen: { TextLabel }, bilder: { TextLabel }, viertel: { TextLabel } = {}, {}, {}
	local function ort(bild: string, name: string, pos: Vector3, hoch: boolean?)
		local b = neu("TextLabel", {
			Name = "Ort", AnchorPoint = MITTE, Position = aufKarte(pos), Size = UDim2.fromOffset(bildGroesse + 6, bildGroesse + 6),
			BackgroundTransparency = 1, Text = bild, TextSize = bildGroesse, TextColor3 = Color3.new(1, 1, 1),
		}, zeichen)
		table.insert(bilder, b)
		table.insert(namen, neu("TextLabel", {
			Name = "Name", AnchorPoint = Vector2.new(0.5, if hoch then 1 else 0), Position = UDim2.fromScale(0.5, if hoch then 0 else 1),
			Size = UDim2.fromOffset(110, 14), BackgroundTransparency = 1, Text = name, TextSize = 13, Font = Enum.Font.FredokaOne,
			TextColor3 = Color3.new(1, 1, 1), TextStrokeColor3 = TINTE, TextStrokeTransparency = 0.1,
		}, b))
	end
	for _, knopf in CollectionService:GetTagged("Aktion") do
		local o = ORTE[tostring(knopf:GetAttribute("Aktion"))]
		local traeger = knopf.Parent
		if o and traeger and traeger:IsA("BasePart") then
			ort(o.bild, o.name, traeger.CFrame.Position, o.hoch)
		end
	end
	for _, haus in CollectionService:GetTagged("Zuhause") do
		local def = Config.finde(Config.Haeuser, tostring(haus:GetAttribute("Haus"))) :: Config.Haus?
		if def then
			ort("🏠", def.name, (haus :: BasePart).CFrame.Position)
		end
	end
	for _, ball in CollectionService:GetTagged("Ball") do
		ort("⚽", "Fußball", ball:GetAttribute("Start") :: Vector3)
	end

	for _, v in VIERTEL :: { any } do
		table.insert(viertel, neu("TextLabel", {
			Name = "Viertel", AnchorPoint = MITTE, Position = aufKarte(Vector3.new(v[2], 0, v[3])), Size = UDim2.fromOffset(120, 18),
			BackgroundTransparency = 1, Text = v[1], TextSize = 15, Font = Enum.Font.FredokaOne, Visible = false, ZIndex = 2,
			TextColor3 = Color3.fromRGB(255, 240, 170), TextStrokeColor3 = TINTE, TextStrokeTransparency = 0,
		}, zeichen))
	end

	local ziel = punkt(zeichen, bildGroesse, Color3.fromRGB(255, 220, 60))
	ziel.Name = "Ziel"
	ziel.Visible = false
	local ich = neu("TextLabel", {
		Name = "Ich", AnchorPoint = MITTE, Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Text = "▲", TextSize = 24,
		TextColor3 = Color3.fromRGB(255, 80, 70), TextStrokeColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0, ZIndex = 5,
	}, zeichen)
	return { flaeche = flaeche, ich = ich, ziel = ziel, andere = {}, namen = namen, bilder = bilder, viertel = viertel, kacheln = kacheln }
end

---------------------------------------------------------------- Zustand
local klein: Ansicht
local gross: Ansicht
local kleinRahmen: TextButton
local grossRahmen: Frame
local kleinGroesse = 170
local zielOrt: Vector3? = nil

function Karte.ziel(pos: Vector3?)
	zielOrt = pos
end

function Karte.istOffen(): boolean
	return grossRahmen ~= nil and grossRahmen.Visible
end

---------------------------------------------------------------- Zoomen und Verschieben der großen Karte
local MAX_ZOOM = 34
local kante = 600 -- Bildschirmgröße der großen Karte
local zoom = 1
local versatz = Vector2.zero -- linke obere Ecke der Zeichnung im Rahmen
local finger: { [InputObject]: Vector2 } = {} -- gedrückte Maustaste oder Finger

local function wendeAn()
	-- Nie über den Rand hinaus schieben
	local frei = kante * (1 - zoom)
	versatz = Vector2.new(math.clamp(versatz.X, frei, 0), math.clamp(versatz.Y, frei, 0))
	gross.flaeche.Size = UDim2.fromOffset(kante * zoom, kante * zoom)
	gross.flaeche.Position = UDim2.fromOffset(versatz.X, versatz.Y)
	-- Weit weg stehen die Gebiete da, herangezoomt die einzelnen Orte: sonst überlappt alles
	local nah = kante * zoom / (HALB * 2) >= 0.8
	for _, n in gross.namen do
		n.Visible = nah
	end
	for _, v in gross.viertel do
		v.Visible = not nah and kante >= 450
	end
	for _, bild in gross.bilder do
		bild.TextSize = if nah then 24 else 15
	end
end

-- Der Punkt "um" (im Rahmen) bleibt beim Zoomen an seiner Stelle
local function zoome(faktor: number, um: Vector2)
	local neuerZoom = math.clamp(zoom * faktor, 1, MAX_ZOOM)
	versatz = um - (um - versatz) * (neuerZoom / zoom)
	zoom = neuerZoom
	wendeAn()
end

local function imRahmen(p: Vector3): Vector2
	local ecke = grossRahmen.AbsolutePosition
	return Vector2.new(math.clamp(p.X - ecke.X, 0, kante), math.clamp(p.Y - ecke.Y, 0, kante))
end

local function zeigeMich()
	local w = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if w and w:IsA("BasePart") then
		zoom = math.max(zoom, 3)
		local p = w.CFrame.Position
		versatz = Vector2.new(kante / 2 - (p.X - MITTE_X + HALB) / (HALB * 2) * kante * zoom, kante / 2 - (p.Z + HALB) / (HALB * 2) * kante * zoom)
		wendeAn()
	end
end

local function verbindeBedienung()
	grossRahmen.InputBegan:Connect(function(eingabe)
		if eingabe.UserInputType == Enum.UserInputType.MouseButton1 or eingabe.UserInputType == Enum.UserInputType.Touch then
			finger[eingabe] = imRahmen(eingabe.Position)
		end
	end)
	UserInputService.InputEnded:Connect(function(eingabe)
		finger[eingabe] = nil
	end)
	UserInputService.InputChanged:Connect(function(eingabe)
		if eingabe.UserInputType == Enum.UserInputType.MouseWheel then
			-- Dieses Ereignis kommt immer an, auch wenn der Zeiger über der Karte liegt
			if grossRahmen.Visible and eingabe.Position.Z ~= 0 then
				zoome(if eingabe.Position.Z > 0 then 1.3 else 1 / 1.3, imRahmen(eingabe.Position))
			end
			return
		end
		-- Die Maus meldet Bewegung über ein eigenes Objekt, Finger über dasselbe wie beim Antippen
		local gedrueckt: InputObject? = nil
		if eingabe.UserInputType == Enum.UserInputType.MouseMovement then
			for f in finger do
				if f.UserInputType == Enum.UserInputType.MouseButton1 then
					gedrueckt = f
				end
			end
		elseif finger[eingabe] then
			gedrueckt = eingabe
		end
		if not gedrueckt or not grossRahmen.Visible then
			return
		end
		local alt, jetzt = finger[gedrueckt], imRahmen(eingabe.Position)
		finger[gedrueckt] = jetzt
		local anderer: Vector2? = nil
		for f, ort in finger do
			if f ~= gedrueckt then
				anderer = ort
			end
		end
		if anderer then
			-- Zwei Finger: spreizen zoomt, gemeinsam bewegen verschiebt
			versatz += (jetzt - alt) / 2
			local vorher = math.max((alt - anderer).Magnitude, 10)
			zoome(math.max((jetzt - anderer).Magnitude, 10) / vorher, (jetzt + anderer) / 2)
		else
			versatz += jetzt - alt
			wendeAn()
		end
	end)
end

function Karte.zeige(offen: boolean)
	if offen == grossRahmen.Visible then
		return
	end
	grossRahmen.Visible = offen
	table.clear(finger)
	if offen then
		zoom, versatz = 1, Vector2.zero
		wendeAn()
		-- Solange die Karte offen ist, gehört das Mausrad ihr und nicht der Kamera
		ContextActionService:BindActionAtPriority("KartenZoom", function()
			return Enum.ContextActionResult.Sink
		end, false, 3000, Enum.UserInputType.MouseWheel)
	else
		ContextActionService:UnbindAction("KartenZoom")
	end
end

local function ortVon(spieler: Player): CFrame?
	local w = spieler.Character and spieler.Character:FindFirstChild("HumanoidRootPart")
	return if w and w:IsA("BasePart") then w.CFrame else nil
end

local function aktualisiere(a: Ansicht, cf: CFrame, zeit: number)
	local blick = cf.LookVector
	a.ich.Position = aufKarte(cf.Position)
	a.ich.Rotation = math.deg(math.atan2(blick.X, -blick.Z))

	a.ziel.Visible = zielOrt ~= nil
	if zielOrt then
		local pos = zielOrt
		if a == klein then
			-- Liegt das Ziel außerhalb, klebt es am Rand und zeigt die Richtung
			local rand = AUSSCHNITT / 2 - 10
			pos = Vector3.new(
				math.clamp(pos.X, cf.Position.X - rand, cf.Position.X + rand), 0,
				math.clamp(pos.Z, cf.Position.Z - rand, cf.Position.Z + rand)
			)
		end
		a.ziel.Position = aufKarte(pos)
		a.ziel.BackgroundTransparency = 0.25 + math.sin(zeit * 6) * 0.25
	end

	for _, spieler in Players:GetPlayers() do
		if spieler ~= Players.LocalPlayer then
			local ort = ortVon(spieler)
			local p = a.andere[spieler]
			if ort and not p then
				p = punkt(a.ich.Parent :: Instance, 11, Color3.fromRGB(90, 230, 120))
				a.andere[spieler] = p
			end
			if p then
				p.Visible = ort ~= nil
				if ort then
					p.Position = aufKarte(ort.Position)
				end
			end
		end
	end
end

function Karte.starte(gui: ScreenGui, umschalten: () -> ())
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	kleinRahmen = neu("TextButton", {
		Name = "KleineKarte", Text = "", AutoButtonColor = false, BackgroundColor3 = MEER, ClipsDescendants = true, BorderSizePixel = 0,
		-- Auf dem Handy liegt hier der Daumen zum Laufen: nicht im Weg sein
		Active = not touch, Interactable = not touch,
	}, gui)
	neu("UIStroke", { Color = PAPIER, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, kleinRahmen)
	kleinRahmen.Activated:Connect(umschalten)
	klein = baueAnsicht(kleinRahmen, 18)
	for _, n in klein.namen do
		n.Visible = false
	end

	grossRahmen = neu("Frame", {
		Name = "GrosseKarte", AnchorPoint = MITTE, BackgroundColor3 = MEER, Visible = false, ZIndex = 20, ClipsDescendants = true,
		BorderSizePixel = 0, Active = true,
	}, gui)
	neu("UIStroke", { Color = PAPIER, Thickness = 6 }, grossRahmen)
	gross = baueAnsicht(grossRahmen, 24)
	local function kartenKnopf(name: string, zeichen: string, farbe: Color3, ort: UDim2, tun: () -> ())
		local k = neu("TextButton", {
			Name = name, Text = zeichen, Font = Enum.Font.FredokaOne, TextSize = 22, TextColor3 = Color3.new(1, 1, 1), ZIndex = 5,
			BackgroundColor3 = farbe, Size = UDim2.fromOffset(38, 38), Position = ort,
		}, grossRahmen)
		neu("UICorner", { CornerRadius = UDim.new(0, 12) }, k)
		k.Activated:Connect(tun)
	end
	kartenKnopf("Zu", "X", Color3.fromRGB(214, 70, 70), UDim2.new(1, -46, 0, 8), umschalten)
	kartenKnopf("ZuMir", "📍", TINTE, UDim2.new(1, -46, 1, -46), zeigeMich)
	verbindeBedienung()

	local function passeAn()
		local platz = gui.AbsoluteSize
		local hochkant = platz.Y > platz.X
		kleinGroesse = if touch then 100 else math.clamp(platz.Y * 0.25, 110, 180)
		kleinRahmen.Size = UDim2.fromOffset(kleinGroesse, kleinGroesse)
		-- Auf dem hochkant gehaltenen Handy über der Tastenleiste
		kleinRahmen.Position = UDim2.new(0, 16, 1, -kleinGroesse - (if touch and hochkant then 250 else 16))

		local leiste = if touch then 0 else 84
		kante = math.clamp(math.min(platz.X - 24, platz.Y - 24 - leiste), 200, 800)
		grossRahmen.Size = UDim2.fromOffset(kante, kante)
		grossRahmen.Position = UDim2.new(0.5, 0, 0.5, -leiste / 2)
		zoom, versatz = 1, Vector2.zero
		wendeAn()
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(passeAn)
	passeAn()

	Players.PlayerRemoving:Connect(function(spieler)
		for _, a in { klein, gross } do
			local p = a.andere[spieler]
			if p then
				p:Destroy()
				a.andere[spieler] = nil
			end
		end
	end)

	local letzte = Vector3.new(math.huge, 0, 0)
	local letzteGroesse = 0
	local zeit = 0
	RunService.Heartbeat:Connect(function(dt)
		zeit += dt
		local cf = ortVon(Players.LocalPlayer)
		if not cf then
			return
		end
		aktualisiere(klein, cf, zeit)
		if (cf.Position - letzte).Magnitude > 0.3 or letzteGroesse ~= kleinGroesse then
			letzte, letzteGroesse = cf.Position, kleinGroesse
			for _, k in klein.kacheln do
				local sichtbar = math.max(math.abs(k.x - letzte.X), math.abs(k.z - letzte.Z)) < (AUSSCHNITT + KACHEL) / 2 + 60
				if k.feld.Visible ~= sichtbar then
					k.feld.Visible = sichtbar
				end
			end
			-- Die ganze Karte so verschieben, dass die Figur in der Mitte steht
			local ganz = kleinGroesse * HALB * 2 / AUSSCHNITT
			klein.flaeche.Size = UDim2.fromOffset(ganz, ganz)
			klein.flaeche.Position = UDim2.fromOffset(
				kleinGroesse / 2 - (cf.Position.X - MITTE_X + HALB) / (HALB * 2) * ganz,
				kleinGroesse / 2 - (cf.Position.Z + HALB) / (HALB * 2) * ganz
			)
		end
		if grossRahmen.Visible then
			aktualisiere(gross, cf, zeit)
		end
	end)
end

return Karte
