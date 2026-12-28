--!strict
-- Startpunkt des Servers: Welt, Spieler, Läden, Häuser, Tag und Nacht.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

Players.CharacterAutoLoads = false

local Gemeinsam = ReplicatedStorage:WaitForChild("Gemeinsam")
local Config = require(Gemeinsam:WaitForChild("Config"))
local Figur = require(Gemeinsam:WaitForChild("Figur"))
local Netz = require(script.Parent.Netz)
local Daten = require(script.Parent.Daten)
local Greifen = require(script.Parent.Greifen)
local Fuhrpark = require(script.Parent.Fuhrpark)
local Berufe = require(script.Parent.Berufe)
local Verkehr = require(script.Parent.Verkehr)
local Paesse = require(script.Parent.Paesse)
local Klappbruecke = require(script.Parent.Klappbruecke)
local Besitzer = require(script.Parent.Besitzer)

---------------------------------------------------------------- Welt
if not workspace:FindFirstChild("Stadt") then
	require(Gemeinsam:WaitForChild("Welt")).baue().Parent = workspace
end

-- Meer mit sandigem Grund. Unter der Inselmitte bleibt es weg; der Rest steckt unsichtbar in der Insel.
task.spawn(function()
	local kacheln = 0
	for x = -1920, 3200, 256 do
		for z = -1920, 1920, 256 do
			if math.sqrt(x * x + z * z) > 780 and math.sqrt((x - 2250) ^ 2 + (z - 60) ^ 2) > 230 then
				workspace.Terrain:FillBlock(CFrame.new(x, -34, z), Vector3.new(256, 12, 256), Enum.Material.Sand)
				workspace.Terrain:FillBlock(CFrame.new(x, -16, z), Vector3.new(256, 24, 256), Enum.Material.Water)
				kacheln += 1
				if kacheln % 16 == 0 then
					task.wait() -- Serverstart nicht blockieren
				end
			end
		end
	end
end)

local vorlage = Figur.baue(Config.FigurFarben[1], true)
vorlage.Name = "StarterCharacter"
vorlage.Parent = StarterPlayer

---------------------------------------------------------------- Umfallen
local function setzeSchlaff(spieler: Player, schlaff: boolean)
	local figur, h = spieler.Character, Netz.humanoid(spieler)
	if not figur or not h or (figur:GetAttribute("Umgefallen") == true) == schlaff then
		return
	end
	if schlaff then
		if h.SeatPart or h.Health <= 0 then
			return
		end
		Greifen.lasse(spieler)
	end
	-- Der Client des Spielers schaltet dazu Kollisionen und Humanoid-Zustand um
	Figur.schlaff(figur, schlaff)
end

local function umwerfen(spieler: Player, stoss: Vector3?)
	local figur = spieler.Character
	if not figur or figur:GetAttribute("Umgefallen") then
		return
	end
	setzeSchlaff(spieler, true)
	if stoss then
		Netz.Nachricht:FireClient(spieler, "Stoss", stoss)
	end
	task.delay(2.5, function()
		if spieler.Character == figur then
			setzeSchlaff(spieler, false)
		end
	end)
end
Fuhrpark.umwerfen = umwerfen

---------------------------------------------------------------- Spieler
local function aussehen(spieler: Player)
	local figur, p = spieler.Character, Daten.hole(spieler)
	if figur and p then
		Figur.faerbe(figur, Config.FigurFarben[p.farbe] or Config.FigurFarben[1])
		Figur.setzeHut(figur, p.hut)
	end
end

local function startort(spieler: Player): CFrame
	local p = Daten.hole(spieler)
	if p and p.zuhause ~= "" then
		for _, ort in CollectionService:GetTagged("Zuhause") do
			if ort:GetAttribute("Haus") == p.zuhause then
				-- Etwas versetzt, falls mehrere Spieler hier wohnen
				return (ort :: BasePart).CFrame * CFrame.new(math.random(-3, 3), 0, math.random(-2, 2))
			end
		end
	end
	return CFrame.new(-80 + math.random(-4, 4), 4, -42 + math.random(-4, 4))
end

local laedt: { [Player]: boolean } = {}
local function erscheine(spieler: Player)
	if laedt[spieler] or not spieler.Parent then
		return
	end
	laedt[spieler] = true
	Greifen.lasse(spieler)
	local ok, fehler = pcall(function()
		spieler:LoadCharacterAsync()
	end)
	laedt[spieler] = nil
	local figur = spieler.Character
	local h = Netz.humanoid(spieler)
	if not ok or not figur or not h then
		warn("[Wackelhausen] Figur konnte nicht geladen werden:", fehler)
		return
	end
	h.WalkSpeed = Config.LaufTempo
	h.UseJumpPower = false
	h.JumpHeight = Config.SprungHoehe
	aussehen(spieler)
	figur:PivotTo(startort(spieler))
	Besitzer.schild(spieler)
	h.Died:Once(function()
		task.wait(2)
		erscheine(spieler)
	end)
end

local function sendeProfil(spieler: Player)
	local p = Daten.hole(spieler)
	if not p then
		return
	end
	-- Gekaufte Pässe reisen mit, gehören aber nicht in den Spielstand
	local kopie: any = table.clone(p)
	kopie.paesse = Paesse.liste(spieler)
	kopie.besitzer = Besitzer.ist(spieler)
	Netz.Nachricht:FireClient(spieler, "Profil", kopie)
	local stats = spieler:FindFirstChild("leaderstats")
	local geld = stats and stats:FindFirstChild("Geld")
	if geld and geld:IsA("IntValue") then
		geld.Value = p.geld
	end
end
Daten.geaendert.Event:Connect(sendeProfil)
Paesse.geaendert = sendeProfil

local function betritt(spieler: Player)
	if Daten.hole(spieler) then
		return
	end
	Daten.lade(spieler)
	if not spieler.Parent then
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local geld = Instance.new("IntValue")
	geld.Name = "Geld"
	geld.Parent = stats
	stats.Parent = spieler
	sendeProfil(spieler)
	task.spawn(Paesse.lade, spieler)
	for _, anderer in Players:GetPlayers() do
		if anderer ~= spieler then
			Netz.sage(anderer, `{spieler.DisplayName} ist jetzt auch in Wackelhausen!`)
		end
	end
	erscheine(spieler)
end
Players.PlayerAdded:Connect(betritt)
for _, spieler in Players:GetPlayers() do
	task.spawn(betritt, spieler)
end

local aktionsZeit: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(spieler)
	Berufe.vergiss(spieler)
	Greifen.lasse(spieler)
	Fuhrpark.vergiss(spieler)
	Paesse.vergiss(spieler)
	Besitzer.vergiss(spieler)
	aktionsZeit[spieler] = nil
	Daten.speichere(spieler)
	Daten.vergiss(spieler)
end)
game:BindToClose(function()
	local offen = 0
	for _, spieler in Players:GetPlayers() do
		offen += 1
		task.spawn(function()
			Daten.speichere(spieler)
			offen -= 1
		end)
	end
	local start = os.clock()
	while offen > 0 and os.clock() - start < 20 do
		task.wait(0.1)
	end
end)

---------------------------------------------------------------- Läden und Häuser
local ladenOrt: { [string]: BasePart } = {}

local function nahe(spieler: Player, laden: string): boolean
	local wurzel, ort = Netz.wurzel(spieler), ladenOrt[laden]
	return wurzel ~= nil and ort ~= nil and (wurzel.Position - ort.Position).Magnitude < 45
end

local function hausKnopf(spieler: Player, id: string)
	local p, haus = Daten.hole(spieler), Config.finde(Config.Haeuser, id) :: Config.Haus?
	if not p or not haus then
		return
	end
	if p.haeuser[id] then
		p.zuhause = id
		Netz.sage(spieler, `{haus.name} ist jetzt dein Zuhause.`, "erfolg")
		sendeProfil(spieler)
	elseif Daten.zahle(spieler, haus.preis) then
		p.haeuser[id] = true
		p.zuhause = id
		Netz.sage(spieler, `Gekauft: {haus.name}! Miete: {haus.miete} $ pro Minute.`, "erfolg")
		sendeProfil(spieler)
	else
		Netz.sage(spieler, `{haus.name} kostet {haus.preis} $. Dir fehlen {haus.preis - p.geld} $.`, "fehler")
	end
end

local function verbinde(knopf: Instance)
	if not knopf:IsA("ProximityPrompt") then
		return
	end
	local teile = string.split(tostring(knopf:GetAttribute("Aktion")), ":")
	local art, was = teile[1], teile[2]
	if art == "laden" and knopf.Parent and knopf.Parent:IsA("BasePart") then
		ladenOrt[was] = knopf.Parent
	end
	knopf.Triggered:Connect(function(spieler)
		if art == "job" then
			Berufe.starte(spieler, was)
		elseif art == "laden" then
			Netz.Nachricht:FireClient(spieler, "Laden", was)
		elseif art == "haus" then
			hausKnopf(spieler, was)
		elseif art == "bruecke" then
			Klappbruecke.wunsch(spieler)
		elseif art == "zipline" then
			local h, figur = Netz.humanoid(spieler), spieler.Character
			if h and figur and not h.SeatPart and not figur:GetAttribute("Umgefallen") then
				figur:SetAttribute("Fliegt", nil)
				Netz.Nachricht:FireClient(spieler, "Zipline", knopf.Parent)
			end
		end
	end)
end
for _, knopf in CollectionService:GetTagged("Aktion") do
	verbinde(knopf)
end

---------------------------------------------------------------- Wünsche der Clients
-- Alles hier kommt vom Gerät des Spielers und wird deshalb geprüft.
local aktionen: { [string]: (Player, Daten.Profil, any) -> () } = {}

aktionen.bereit = function(spieler)
	sendeProfil(spieler)
end
aktionen.greifen = function(spieler, _, teil)
	if typeof(teil) == "Instance" and teil:IsA("BasePart") then
		Greifen.nimm(spieler, teil)
	end
end
aktionen.anhauen = function(spieler)
	Berufe.anhauen(spieler)
end
aktionen.loslassen = function(spieler)
	Greifen.lasse(spieler)
end
aktionen.werfen = function(spieler)
	Greifen.lasse(spieler, true)
end
aktionen.umfallen = function(spieler: Player)
	local figur = spieler.Character
	if figur then
		setzeSchlaff(spieler, not figur:GetAttribute("Umgefallen"))
	end
end
aktionen.gestuerzt = function(spieler)
	umwerfen(spieler)
end
aktionen.abbrechen = function(spieler)
	Berufe.abbrechen(spieler)
end
aktionen.nachhause = function(spieler: Player, p: Daten.Profil)
	local figur, h = spieler.Character, Netz.humanoid(spieler)
	if p.zuhause == "" then
		Netz.sage(spieler, "Du hast noch kein Haus. Achte auf die grünen Schilder!", "fehler")
	elseif figur and h then
		if h.SeatPart then
			Netz.sage(spieler, "Steig erst aus.", "fehler")
		else
			figur:PivotTo(startort(spieler))
		end
	end
end
aktionen.fahrzeug = function(spieler, p, id)
	local def = if type(id) == "string" then Config.finde(Config.Fahrzeuge, id) :: Config.Fahrzeug? else nil
	if not def then
		return
	end
	if def.robux then
		if Paesse.hat(spieler, def) then
			Fuhrpark.rufe(spieler, def.id)
		else
			Paesse.kaufe(spieler, def)
		end
	elseif p.fahrzeuge[def.id] then
		Fuhrpark.rufe(spieler, def.id)
	elseif not nahe(spieler, "fahrzeuge") then
		Netz.sage(spieler, "Neue Fahrzeuge gibt es im Autohaus.", "fehler")
	elseif Daten.zahle(spieler, def.preis) then
		p.fahrzeuge[def.id] = true
		Netz.sage(spieler, `{def.name} gekauft! Ruf ihn draußen über das Fahrzeug-Menü.`, "erfolg")
		sendeProfil(spieler)
	else
		Netz.sage(spieler, "Dafür reicht dein Geld nicht.", "fehler")
	end
end
aktionen.hut = function(spieler, p, id)
	local def = if type(id) == "string" then Config.finde(Config.Huete, id) :: Config.Hut? else nil
	if not def then
		return
	end
	if def.preis > 0 and not p.huete[def.id] then
		if not nahe(spieler, "kleidung") then
			Netz.sage(spieler, "Neue Hüte gibt es bei Mode & Hüte.", "fehler")
			return
		elseif not Daten.zahle(spieler, def.preis) then
			Netz.sage(spieler, "Dafür reicht dein Geld nicht.", "fehler")
			return
		end
		p.huete[def.id] = true
	end
	p.hut = def.id
	aussehen(spieler)
	sendeProfil(spieler)
end
aktionen.mod = function(spieler, _, wunsch)
	Besitzer.tue(spieler, wunsch)
end
aktionen.farbe = function(spieler, p, nr)
	if type(nr) == "number" and Config.FigurFarben[nr] then
		p.farbe = nr
		aussehen(spieler)
	end
end

Netz.Aktion.OnServerEvent:Connect(function(spieler: Player, name: any, wert: any)
	local p = Daten.hole(spieler)
	local aktion = if type(name) == "string" then aktionen[name] else nil
	if not p or not aktion then
		return
	end
	-- Einfache Bremse gegen Dauerfeuer
	local jetzt = os.clock()
	if name ~= "bereit" and jetzt - (aktionsZeit[spieler] or 0) < 0.08 then
		return
	end
	aktionsZeit[spieler] = jetzt
	aktion(spieler, p, wert)
end)

---------------------------------------------------------------- Takte
local enten = CollectionService:GetTagged("Ente")

local function pruefeEnten(spieler: Player, p: Daten.Profil, wurzel: BasePart)
	for _, ente in enten do
		local nr = tostring(ente:GetAttribute("Nr"))
		local koerper = (ente :: Model).PrimaryPart
		if koerper and not p.enten[nr] and (koerper.Position - wurzel.Position).Magnitude < 6 then
			p.enten[nr] = true
			local zahl = 0
			for _ in p.enten do
				zahl += 1
			end
			Netz.sage(spieler, `Goldene Ente gefunden! {zahl}/{#enten}`, "erfolg")
			Daten.gib(spieler, Config.EntenLohn)
			if zahl == #enten then
				Netz.sage(spieler, `Alle Enten gefunden! Bonus: {Config.EntenBonus} $`, "erfolg")
				Daten.gib(spieler, Config.EntenBonus)
			end
		end
	end
end

local function pruefeTore()
	for _, ball in CollectionService:GetTagged("Ball") do
		for _, tor in CollectionService:GetTagged("Tor") do
			local b, t = ball :: BasePart, tor :: BasePart
			local d = t.CFrame:PointToObjectSpace(b.Position)
			if math.abs(d.X) < t.Size.X / 2 and math.abs(d.Y) < t.Size.Y / 2 and math.abs(d.Z) < t.Size.Z / 2 and not b:GetAttribute("Gehalten") then
				b.AssemblyLinearVelocity = Vector3.zero
				b.AssemblyAngularVelocity = Vector3.zero
				b.CFrame = CFrame.new(b:GetAttribute("Start") :: Vector3)
				for _, spieler in Players:GetPlayers() do
					local wurzel = Netz.wurzel(spieler)
					if wurzel and (wurzel.Position - t.Position).Magnitude < 120 then
						Netz.sage(spieler, "TOOOR! ⚽", "erfolg")
					end
				end
			end
		end
	end
end

Verkehr.starte()
task.spawn(function()
	while true do
		local dt = task.wait(0.2)
		Greifen.takt()
		Fuhrpark.takt()
		Verkehr.takt(dt)
		Klappbruecke.takt()
		Berufe.takt(dt)
		pruefeTore()
		for _, spieler in Players:GetPlayers() do
			local p, wurzel = Daten.hole(spieler), Netz.wurzel(spieler)
			if p and wurzel then
				if wurzel.Position.Y < -60 and spieler.Character then
					wurzel.AssemblyLinearVelocity = Vector3.zero
					spieler.Character:PivotTo(startort(spieler))
				end
				pruefeEnten(spieler, p, wurzel)
			end
		end
	end
end)

task.spawn(function()
	local minuten = 0
	while true do
		task.wait(60)
		minuten += 1
		for _, spieler in Players:GetPlayers() do
			local p = Daten.hole(spieler)
			if p then
				local miete = 0
				for _, haus in Config.Haeuser do
					if p.haeuser[haus.id] then
						miete += haus.miete
					end
				end
				if miete > 0 then
					Daten.gib(spieler, miete)
					Netz.sage(spieler, `Miete: +{miete} $`, "geld")
				end
				if minuten % 2 == 0 then
					task.spawn(Daten.speichere, spieler)
				end
			end
		end
	end
end)

task.spawn(function()
	local nacht: boolean? = nil
	while true do
		local dt = task.wait(0.5)
		Lighting.ClockTime = (Lighting.ClockTime + dt * 24 / (Config.TagInMinuten * 60)) % 24
		local jetzt = Lighting.ClockTime < 6.3 or Lighting.ClockTime > 17.8
		if jetzt ~= nacht then
			nacht = jetzt
			for _, lampe in CollectionService:GetTagged("Lampe") do
				(lampe :: BasePart).Material = if jetzt then Enum.Material.Neon else Enum.Material.SmoothPlastic
				local licht = lampe:FindFirstChildOfClass("PointLight")
				if licht then
					licht.Enabled = jetzt
				end
			end
		end
	end
end)
