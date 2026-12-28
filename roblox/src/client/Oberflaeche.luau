--!strict
-- Alles auf dem Bildschirm: Geld, Auftragskarte, Hinweise, Menüs, Touch-Knöpfe.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))
local Karte = require(script.Parent.Karte)
local Steuerung = require(script.Parent.Steuerung)
local Aktion = ReplicatedStorage:WaitForChild("Aktion") :: RemoteEvent

local Oberflaeche = {}

local rgb = Color3.fromRGB
local TINTE, PAPIER, AKZENT = rgb(38, 42, 66), rgb(255, 250, 238), rgb(255, 122, 89)
local GRUEN, ROT, GELB, BLAU = rgb(64, 170, 100), rgb(214, 70, 70), rgb(255, 205, 80), rgb(70, 130, 220)

local gui = Instance.new("ScreenGui")
gui.Name = "Wackelhausen"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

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

local function rund(an: Instance, radius: number)
	neu("UICorner", { CornerRadius = UDim.new(0, radius) }, an)
end

local function text(eltern: Instance, werte: { [string]: any }): TextLabel
	local t = neu("TextLabel", {
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = TINTE, TextSize = 20,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
	})
	for k, v in werte do
		t[k] = v
	end
	t.Parent = eltern
	return t
end

local function knopf(eltern: Instance, beschriftung: string, farbe: Color3, tun: () -> (), werte: { [string]: any }): TextButton
	local b = neu("TextButton", {
		Text = beschriftung, BackgroundColor3 = farbe, TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.FredokaOne, TextSize = 18, AutoButtonColor = true, BorderSizePixel = 0,
	})
	for k, v in werte do
		b[k] = v
	end
	rund(b, 12)
	b.Activated:Connect(tun)
	b.Parent = eltern
	return b
end

local function klang(id: string, hoehe: number)
	local s = neu("Sound", { SoundId = id, Volume = 0.4, PlaybackSpeed = hoehe }, SoundService)
	s:Play()
	task.delay(3, function()
		s:Destroy()
	end)
end

---------------------------------------------------------------- Geld
local geldFeld = neu("Frame", { Size = UDim2.fromOffset(170, 48), Position = UDim2.fromOffset(16, 12), BackgroundColor3 = TINTE }, gui)
rund(geldFeld, 16)
local geldText = text(geldFeld, {
	Size = UDim2.fromScale(1, 1), Text = "0 $", TextColor3 = GELB, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Center,
})

---------------------------------------------------------------- Auftragskarte
local karte = neu("Frame", {
	Size = UDim2.fromOffset(300, 116), Position = UDim2.fromOffset(16, 70), BackgroundColor3 = PAPIER, Visible = false,
}, gui)
rund(karte, 16)
local karteTitel = text(karte, { Size = UDim2.new(1, -100, 0, 26), Position = UDim2.fromOffset(14, 8), TextColor3 = AKZENT })
local karteZeit = text(karte, { Size = UDim2.fromOffset(74, 26), Position = UDim2.new(1, -88, 0, 8), TextXAlignment = Enum.TextXAlignment.Right })
local karteText = text(karte, {
	Size = UDim2.new(1, -28, 0, 44), Position = UDim2.fromOffset(14, 34), TextSize = 17, TextYAlignment = Enum.TextYAlignment.Top,
})
knopf(karte, "Job beenden", ROT, function()
	Aktion:FireServer("abbrechen")
end, { Size = UDim2.fromOffset(110, 26), Position = UDim2.new(1, -122, 1, -34), TextSize = 14 })

local ende: number? = nil
function Oberflaeche.auftrag(a: any)
	karte.Visible = a ~= nil
	ende = a and a.ende
	if a then
		karteTitel.Text = a.titel
		karteText.Text = a.text
	end
end

---------------------------------------------------------------- Hinweise
local liste = neu("Frame", {
	Size = UDim2.fromOffset(420, 220), Position = UDim2.new(0.5, 0, 0, 60), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1,
}, gui)
neu("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, liste)
local FARBE: { [string]: Color3 } = { info = TINTE, fehler = ROT, geld = GRUEN, erfolg = BLAU }
local laufnummer = 0

function Oberflaeche.hinweis(inhalt: string, art: string)
	laufnummer += 1
	local t = text(liste, {
		Text = inhalt, BackgroundTransparency = 0.05, BackgroundColor3 = FARBE[art] or TINTE, TextColor3 = Color3.new(1, 1, 1),
		AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = laufnummer,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	rund(t, 12)
	neu("UIPadding", {
		PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7),
	}, t)
	neu("UISizeConstraint", { MaxSize = Vector2.new(400, 90) }, t)
	if art == "geld" then
		klang("rbxasset://sounds/electronicpingshort.wav", 1.3)
	elseif art == "erfolg" then
		klang("rbxasset://sounds/electronicpingshort.wav", 0.9)
	end
	task.delay(3.5, function()
		local weg = TweenService:Create(t, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 })
		weg:Play()
		weg.Completed:Wait()
		t:Destroy()
	end)
end

---------------------------------------------------------------- Fenster
local fenster = neu("Frame", {
	Size = UDim2.new(0.92, 0, 0.8, 0), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = PAPIER, Visible = false, ZIndex = 10,
}, gui)
rund(fenster, 20)
neu("UISizeConstraint", { MaxSize = Vector2.new(460, 480) }, fenster)
local fensterTitel = text(fenster, { Size = UDim2.new(1, -80, 0, 44), Position = UDim2.fromOffset(20, 8), TextSize = 26 })
local inhalt = neu("ScrollingFrame", {
	Size = UDim2.new(1, -32, 1, -68), Position = UDim2.fromOffset(16, 56), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = TINTE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, fenster)
neu("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, inhalt)

local offen: string? = nil
local profil: any = nil
local function schliesse()
	offen = nil
	fenster.Visible = false
end
knopf(fenster, "X", ROT, schliesse, { Size = UDim2.fromOffset(38, 38), Position = UDim2.new(1, -50, 0, 10) })

local reihe = 0
local function zeile(hoehe: number): Frame
	reihe += 1
	local f = neu("Frame", { Size = UDim2.new(1, -10, 0, hoehe), BackgroundColor3 = rgb(240, 231, 212), LayoutOrder = reihe }, inhalt)
	rund(f, 12)
	return f
end

local function eintrag(titel: string, unter: string, farbe: Color3?, beschriftung: string, knopfFarbe: Color3, tun: () -> ())
	local f = zeile(56)
	local links = 14
	if farbe then
		local probe = neu("Frame", { Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = farbe }, f)
		rund(probe, 16)
		links = 56
	end
	text(f, { Text = titel, Size = UDim2.new(1, -links - 130, 0, 26), Position = UDim2.fromOffset(links, 5) })
	text(f, { Text = unter, Size = UDim2.new(1, -links - 130, 0, 20), Position = UDim2.fromOffset(links, 30), TextSize = 14, TextTransparency = 0.25 })
	knopf(f, beschriftung, knopfFarbe, tun, { Size = UDim2.fromOffset(110, 36), Position = UDim2.new(1, -120, 0.5, -18), TextSize = 16 })
end

local function farbwahl(titel: string, farben: { Color3 }, aktion: string)
	local f = zeile(38 + math.ceil(#farben / 8) * 40)
	text(f, { Text = titel, Size = UDim2.new(1, -28, 0, 24), Position = UDim2.fromOffset(14, 5), TextSize = 17 })
	for i, farbe in farben do
		knopf(f, "", farbe, function()
			Aktion:FireServer(aktion, i)
		end, { Size = UDim2.new(0.125, -8, 0, 34), Position = UDim2.new((i - 1) % 8 * 0.125, 4, 0, 34 + (i - 1) // 8 * 40) })
	end
end

local HILFE = {
	{ "Jobs", "14 Jobs sind über die ganze Insel verteilt. Öffne mit M die Karte und fahr zu einem Symbol." },
	{ "Greifen und werfen", "Linksklick oder F greift, Q wirft. Alle Tasten stehen unten in der Leiste, du kannst sie auch anklicken." },
	{ "Umfallen", "R, B oder der Knopf. Einfach so, weil es lustig ist." },
	{ "Fahrzeuge", "Den Roller hast du schon. Ruf ihn über das Fahrzeug-Menü. Mehr gibt es im Autohaus." },
	{ "Fliegender Schlitten", "Ganz oben im Fahrzeug-Menü, kostet echte Robux. W/A/S/D fliegt, Leertaste steigt, Shift sinkt, X steigt aus." },
	{ "Zipline", "Fahr auf den Winterberg. Neben der Gipfelhütte saust du mit E am Seil bis auf ein Hochhaus in der Stadt, von dort geht es weiter zur Pizzeria." },
	{ "Autos schnappen", "Stell dich vor ein fahrendes Auto, dann hält es an. Mit E ziehst du den Fahrer raus. In Garagen stehen Autos zum Klauen. Liegt dein Auto auf dem Dach, dreht es sich nach 5 Sekunden um." },
	{ "Häuser", "Sechs Häuser stehen zum Verkauf. Sie bringen jede Minute Miete und werden dein Startpunkt." },
	{ "Karte", "Unten links siehst du deine Umgebung. M öffnet die ganze Stadt: Mausrad zoomt, Ziehen verschiebt. Gelb ist dein Job-Ziel, grün sind Mitspieler." },
	{ "Goldene Enten", "25 Stück sind versteckt. Wer alle findet, bekommt einen dicken Bonus." },
}

local bauen: { [string]: () -> () } = {}
bauen.fahrzeuge = function()
	fensterTitel.Text = "Fahrzeuge"
	-- Der Schlitten steht ganz oben, danach alles für Spielgeld
	for _, f in Config.Fahrzeuge do
		if f.robux then
			local hat = profil.paesse and profil.paesse[f.id]
			eintrag("🎄 " .. f.name, "Fliegt über die ganze Insel!", f.farbe, if hat then "Rufen" else `{f.robux} Robux`, if hat then GRUEN else rgb(190, 40, 50), function()
				Aktion:FireServer("fahrzeug", f.id)
				if hat then
					schliesse()
				end
			end)
		end
	end
	for _, f in Config.Fahrzeuge do
		if f.robux then
			continue
		end
		local hat = profil.fahrzeuge[f.id]
		eintrag(f.name, `Tempo {f.tempo}`, f.farbe, if hat then "Rufen" else `{f.preis} $`, if hat then GRUEN else BLAU, function()
			Aktion:FireServer("fahrzeug", f.id)
			if hat then
				schliesse()
			end
		end)
	end
end
bauen.kleidung = function()
	fensterTitel.Text = "Kleidung"
	farbwahl("Farbe", Config.FigurFarben, "farbe")
	for _, h in Config.Huete do
		local hat = h.preis == 0 or profil.huete[h.id]
		local traegt = profil.hut == h.id
		eintrag(h.name, if traegt then "Trägst du gerade" elseif hat then "Gehört dir" else "Im Laden kaufen", nil,
			if hat then "Aufsetzen" else `{h.preis} $`, if hat then GRUEN else BLAU, function()
				Aktion:FireServer("hut", h.id)
			end)
	end
end
bauen.hilfe = function()
	fensterTitel.Text = "So geht's"
	for _, h in HILFE do
		local f = zeile(84)
		text(f, { Text = h[1], Size = UDim2.new(1, -28, 0, 24), Position = UDim2.fromOffset(14, 5), TextColor3 = AKZENT })
		text(f, { Text = h[2], Size = UDim2.new(1, -28, 0, 52), Position = UDim2.fromOffset(14, 28), TextSize = 15, TextYAlignment = Enum.TextYAlignment.Top })
	end
end

local function fuelle()
	if not offen or not profil or not bauen[offen] then
		return
	end
	for _, k in inhalt:GetChildren() do
		if k:IsA("GuiObject") then
			k:Destroy()
		end
	end
	reihe = 0
	bauen[offen]()
	fenster.Visible = true
end

function Oberflaeche.oeffne(name: string)
	Karte.zeige(false)
	offen = name
	inhalt.CanvasPosition = Vector2.zero
	fuelle()
end

function Oberflaeche.profil(p: any)
	profil = p
	geldText.Text = `{p.geld} $`
	fuelle()
end

---------------------------------------------------------------- Tastenleiste unten
local function schalte(name: string): () -> ()
	return function()
		if offen == name then
			schliesse()
		else
			Oberflaeche.oeffne(name)
		end
	end
end

local function schalteKarte()
	local auf = not Karte.istOffen()
	schliesse()
	Karte.zeige(auf)
end

local function springe()
	local figur = Players.LocalPlayer.Character
	local h = figur and figur:FindFirstChildOfClass("Humanoid")
	if h then
		h.Jump = true
	end
end

type Taste = {
	pc: string, controller: string, bild: string, name: string, farbe: Color3,
	tun: (() -> ())?, code: Enum.KeyCode?, nurTasten: boolean?,
}

-- Alles, was man drücken kann, in einer Reihe. "code" wird hier gebunden, der Rest in Steuerung.
-- "nurTasten": auf dem Handy überflüssig, dort gibt es dafür schon eigene Knöpfe.
local TASTEN: { Taste } = {
	{ pc = "E", controller = "X", bild = "💬", name = "Benutzen", farbe = GRUEN, nurTasten = true },
	{ pc = "F", controller = "R1", bild = "✋", name = "Greifen", farbe = BLAU, tun = Steuerung.greifen },
	{ pc = "Q", controller = "L1", bild = "💨", name = "Werfen", farbe = BLAU, tun = Steuerung.werfen },
	{ pc = "R", controller = "B", bild = "🤸", name = "Umfallen", farbe = BLAU, tun = Steuerung.umfallen },
	{ pc = "Leer", controller = "A", bild = "⬆️", name = "Springen", farbe = BLAU, tun = springe, nurTasten = true },
	{ pc = "1", controller = "", bild = "🚗", name = "Fahrzeuge", farbe = TINTE, tun = schalte("fahrzeuge"), code = Enum.KeyCode.One },
	{ pc = "2", controller = "", bild = "👕", name = "Kleidung", farbe = TINTE, tun = schalte("kleidung"), code = Enum.KeyCode.Two },
	{ pc = "3", controller = "", bild = "🏠", name = "Zuhause", farbe = TINTE, tun = function()
		Aktion:FireServer("nachhause")
	end, code = Enum.KeyCode.Three },
	{ pc = "4", controller = "", bild = "❓", name = "Hilfe", farbe = TINTE, tun = schalte("hilfe"), code = Enum.KeyCode.Four },
	{ pc = "M", controller = "", bild = "🗺️", name = "Karte", farbe = GRUEN, tun = schalteKarte, code = Enum.KeyCode.M },
}

local function baueLeiste()
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local BREITE, HOEHE, LUECKE = 72, 64, 6
	local leiste = neu("Frame", { Name = "Tastenleiste", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1 }, gui)
	neu("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, LUECKE), SortOrder = Enum.SortOrder.LayoutOrder,
	}, leiste)
	local kappen: { { feld: TextLabel, taste: Taste } } = {}
	local anzahl = 0
	for i, t in TASTEN do
		if not (touch and t.nurTasten) then
			anzahl += 1
			local k = knopf(leiste, "", t.farbe, t.tun or function() end, {
				Name = t.name, Size = UDim2.fromOffset(BREITE, HOEHE), LayoutOrder = i, BackgroundTransparency = 0.1,
			})
			text(k, {
				Text = t.bild, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(if touch then 0 elseif #t.pc > 2 then 19 else 13, 6), TextSize = 24,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			text(k, {
				Text = t.name, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -22), TextSize = 13,
				TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center,
			})
			if not touch then
				local kappe = text(k, {
					Name = "Taste", Text = t.pc, Size = UDim2.fromOffset(if #t.pc > 2 then 34 else 24, 24), Position = UDim2.fromOffset(5, 5),
					TextSize = if #t.pc > 2 then 13 else 15, BackgroundTransparency = 0, BackgroundColor3 = PAPIER, TextXAlignment = Enum.TextXAlignment.Center,
				})
				rund(kappe, 6)
				table.insert(kappen, { feld = kappe, taste = t })
			end
		end
	end
	local gesamt = anzahl * (BREITE + LUECKE) - LUECKE
	leiste.Size = UDim2.fromOffset(gesamt, HOEHE)

	-- Auf kleinen Bildschirmen schrumpfen, auf dem Handy dem Sprungknopf ausweichen
	local skala = neu("UIScale", {}, leiste)
	local function passeAn()
		local platz = gui.AbsoluteSize
		local hochkant = platz.Y > platz.X
		-- Am PC bleibt links Platz für die kleine Karte
		local rand = if not touch then 420 elseif hochkant then 20 else 240
		skala.Scale = math.clamp((platz.X - rand) / gesamt, 0.4, 1)
		leiste.Position = UDim2.new(0.5, 0, 1, if touch and hochkant then -170 else -10)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(passeAn)
	passeAn()

	-- Beschriftung folgt dem Gerät, das gerade benutzt wird
	UserInputService.LastInputTypeChanged:Connect(function(art)
		local controller = string.find(art.Name, "Gamepad") ~= nil
		for _, k in kappen do
			k.feld.Text = if controller then k.taste.controller else k.taste.pc
			k.feld.Visible = k.feld.Text ~= ""
		end
	end)

	for _, t in TASTEN do
		local tun = t.tun
		if t.code and tun then
			ContextActionService:BindAction("Taste" .. t.name, function(_, zustand)
				if zustand == Enum.UserInputState.Begin then
					tun()
				end
				return Enum.ContextActionResult.Pass
			end, false, t.code)
		end
	end
end

function Oberflaeche.starte()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Karte.starte(gui, schalteKarte)
	baueLeiste()
	RunService.Heartbeat:Connect(function()
		if ende then
			local rest = math.max(0, ende - workspace:GetServerTimeNow())
			karteZeit.Text = `{math.ceil(rest)} s`
			karteZeit.TextColor3 = if rest < 10 then ROT else TINTE
		else
			karteZeit.Text = ""
		end
	end)
end

return Oberflaeche
