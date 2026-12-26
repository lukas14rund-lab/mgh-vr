--!strict
-- Kleine Karte unten links und große Karte (Taste M). Beide werden aus den Teilen der Stadt
-- gezeichnet, ein Umbau in Welt.luau erscheint also von selbst. Norden ist oben.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))

local Karte = {}

local HALB = 330 -- halbe Kantenlänge des gezeigten Gebiets in Studs
local AUSSCHNITT = 210 -- so viele Studs zeigt die kleine Karte
local MEER, TINTE, PAPIER = Color3.fromRGB(80, 170, 225), Color3.fromRGB(38, 42, 66), Color3.fromRGB(255, 250, 238)

-- Nur was von oben sichtbar und wichtig ist. Enten fehlen mit Absicht: Die soll man suchen!
local ZEIGEN: { [string]: boolean } = {}
for _, name in {
	"Ufer", "Strand", "Wiese", "Strasse", "Gehweg", "Grundstueck", "Weg", "Platz", "Becken", "Wasser", "Trampolin",
	"Rutsche", "Podest", "Vorplatz", "Dach", "Rasen", "Hof", "Container", "Acker", "Krone", "Obstkiste", "Heuballen",
	"Silo", "Silodach", "Steg", "Poolrand", "Pool", "Fels", "Schirm", "Rampe",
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
}

type Ansicht = { flaeche: Frame, ich: TextLabel, ziel: Frame, andere: { [Player]: Frame }, namen: { TextLabel } }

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
	return UDim2.fromScale((p.X + HALB) / (HALB * 2), (p.Z + HALB) / (HALB * 2))
end

local MITTE = Vector2.new(0.5, 0.5)

local function zeichneStadt(flaeche: Frame)
	local teile: { BasePart } = {}
	for _, d in workspace:WaitForChild("Stadt"):GetDescendants() do
		if d:IsA("BasePart") and ZEIGEN[d.Name] and math.max(d.Size.X, d.Size.Y, d.Size.Z) >= 6 then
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
		}, flaeche)
		if rund then
			neu("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
		end
	end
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
	zeichneStadt(neu("Frame", { Name = "Stadt", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, flaeche))
	local zeichen = neu("Frame", { Name = "Zeichen", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, flaeche)

	local namen: { TextLabel } = {}
	local function ort(bild: string, name: string, pos: Vector3, hoch: boolean?)
		local b = neu("TextLabel", {
			Name = "Ort", AnchorPoint = MITTE, Position = aufKarte(pos), Size = UDim2.fromOffset(bildGroesse + 6, bildGroesse + 6),
			BackgroundTransparency = 1, Text = bild, TextSize = bildGroesse, TextColor3 = Color3.new(1, 1, 1),
		}, zeichen)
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

	local ziel = punkt(zeichen, bildGroesse, Color3.fromRGB(255, 220, 60))
	ziel.Name = "Ziel"
	ziel.Visible = false
	local ich = neu("TextLabel", {
		Name = "Ich", AnchorPoint = MITTE, Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Text = "▲", TextSize = 24,
		TextColor3 = Color3.fromRGB(255, 80, 70), TextStrokeColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0, ZIndex = 5,
	}, zeichen)
	return { flaeche = flaeche, ich = ich, ziel = ziel, andere = {}, namen = namen }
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

function Karte.zeige(offen: boolean)
	grossRahmen.Visible = offen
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
	local zu = neu("TextButton", {
		Name = "Zu", Text = "X", Font = Enum.Font.FredokaOne, TextSize = 20, TextColor3 = Color3.new(1, 1, 1), ZIndex = 5,
		BackgroundColor3 = Color3.fromRGB(214, 70, 70), Size = UDim2.fromOffset(38, 38), Position = UDim2.new(1, -46, 0, 8),
	}, grossRahmen)
	neu("UICorner", { CornerRadius = UDim.new(0, 12) }, zu)
	zu.Activated:Connect(umschalten)

	local function passeAn()
		local platz = gui.AbsoluteSize
		local hochkant = platz.Y > platz.X
		kleinGroesse = if touch then 100 else math.clamp(platz.Y * 0.25, 110, 180)
		kleinRahmen.Size = UDim2.fromOffset(kleinGroesse, kleinGroesse)
		-- Auf dem hochkant gehaltenen Handy über der Tastenleiste
		kleinRahmen.Position = UDim2.new(0, 16, 1, -kleinGroesse - (if touch and hochkant then 250 else 16))

		local leiste = if touch then 0 else 84
		local kante = math.clamp(math.min(platz.X - 24, platz.Y - 24 - leiste), 200, 800)
		grossRahmen.Size = UDim2.fromOffset(kante, kante)
		grossRahmen.Position = UDim2.new(0.5, 0, 0.5, -leiste / 2)
		-- Auf kleinen Bildschirmen würden sich die Namen überlappen
		for _, n in gross.namen do
			n.Visible = kante >= 450
		end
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
			-- Die ganze Karte so verschieben, dass die Figur in der Mitte steht
			local kante = kleinGroesse * HALB * 2 / AUSSCHNITT
			klein.flaeche.Size = UDim2.fromOffset(kante, kante)
			klein.flaeche.Position = UDim2.fromOffset(
				kleinGroesse / 2 - (cf.Position.X + HALB) / (HALB * 2) * kante,
				kleinGroesse / 2 - (cf.Position.Z + HALB) / (HALB * 2) * kante
			)
		end
		if grossRahmen.Visible then
			aktualisiere(gross, cf, zeit)
		end
	end)
end

return Karte
