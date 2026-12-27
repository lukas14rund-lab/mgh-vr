--!strict
-- Alle Jobs. Jeder Spieler hat höchstens einen; "takt" prüft fünfmal pro Sekunde den Fortschritt.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Gemeinsam = ReplicatedStorage:WaitForChild("Gemeinsam")
local Config = require(Gemeinsam:WaitForChild("Config"))
local Figur = require(Gemeinsam:WaitForChild("Figur"))
local Netz = require(script.Parent.Netz)
local Daten = require(script.Parent.Daten)
local Greifen = require(script.Parent.Greifen)
local Fuhrpark = require(script.Parent.Fuhrpark)

type Auftrag = {
	art: string,
	schritt: number,
	verdient: number,
	dinge: { BasePart },
	ziel: Vector3?,
	ende: number?, -- Serverzeit
	strecke: number,
	gast: Model?,
	imWagen: boolean?,
	letzte: BasePart?,
	gesendet: string?,
	seit: number?, -- Bus: Beginn des Halts; Angeln: Zeitpunkt des nächsten Bisses
	biss: boolean?,
	rest: { [BasePart]: number }?, -- Löschen und Gießen: verbleibende Sekunden
	strahl: ParticleEmitter?,
}

local Berufe = {}
local auftraege: { [Player]: Auftrag } = {}

local ordner = Instance.new("Folder")
ordner.Name = "Jobsachen"
ordner.Parent = workspace

local TITEL = {
	pizza = "🍕 Pizza ausliefern", muell = "🗑️ Müll sammeln", obst = "🍎 Äpfel pflücken",
	taxi = "🚕 Taxi fahren", rennen = "🏁 Stadtrennen", rallye = "🏎️ Inselrallye",
	eis = "🍦 Eis verkaufen", post = "📦 Pakete zustellen", holz = "🪵 Holz holen", koffer = "🧳 Koffer verladen",
	feuer = "🚒 Feuer löschen", blumen = "🌻 Blumen gießen", bus = "🚌 Bus fahren", angeln = "🎣 Angeln",
}
local SAMMELN = {
	muell = { punkte = "Muellpunkt", nimm = "Heb den nächsten Müllsack auf", bring = "Wirf den Sack in den Container" },
	obst = { punkte = "Apfelpunkt", nimm = "Pflück den nächsten Apfel", bring = "Bring den Apfel zur Obstkiste" },
	holz = { punkte = "Holzpunkt", nimm = "Hol den nächsten Baumstamm aus dem Wald", bring = "Bring den Stamm zum Sägewerk" },
	koffer = { punkte = "Kofferpunkt", nimm = "Schnapp dir den nächsten Koffer", bring = "Bring den Koffer zum Flugzeug" },
}
-- Lieferjobs: "weit" begrenzt die Entfernung zum Kunden, "tempo" sind Studs pro Sekunde für das Trinkgeld
local LIEFERN = {
	pizza = { was = "Pizza", kunden = "Kunde", anzahl = 3, nah = 80, weit = 330, tempo = 12, spaet = "Geliefert, aber leider kalt." },
	eis = { was = "Eis", kunden = "Strandgast", anzahl = 5, nah = 40, weit = 320, tempo = 14, spaet = "Geliefert, aber halb geschmolzen." },
	post = { was = "Paket", kunden = "Kunde", anzahl = 4, nah = 250, weit = 1300, tempo = 20, spaet = "Zugestellt, aber zu spät für Trinkgeld." },
}
-- Jobs, bei denen man kurz vor Ort bleiben muss
local ARBEITEN = {
	feuer = { punkte = "Kunde", dauer = 3, naehe = 14, hin = "Schnell zum nächsten Brand", tun = "Wasser marsch" },
	blumen = { punkte = "Blumenbeet", dauer = 1.6, naehe = 7, hin = "Geh zur nächsten durstigen Blume", tun = "Gießen" },
}
local RENNEN = { rennen = "Kontrollpunkt", rallye = "Rallyepunkt" }
local FAHRGAESTE = 3

local function flach(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Schickt dem Spieler die Auftragskarte, aber nur bei Änderungen
local function zeige(spieler: Player, a: Auftrag, text: string, ziel: Vector3?)
	a.ziel = ziel
	local kennung = `{text}|{ziel}|{a.ende}`
	if a.gesendet ~= kennung then
		a.gesendet = kennung
		Netz.Nachricht:FireClient(spieler, "Auftrag", { titel = (TITEL :: any)[a.art], text = text, ziel = ziel, ende = a.ende })
	end
end

local function beende(spieler: Player, text: string?, art: string?)
	local a = auftraege[spieler]
	if not a then
		return
	end
	auftraege[spieler] = nil
	for _, ding in a.dinge do
		if Greifen.haelt(spieler) == ding then
			Greifen.lasse(spieler)
		end
		ding:Destroy()
	end
	if a.gast then
		a.gast:Destroy()
	end
	if a.strahl then
		a.strahl:Destroy()
	end
	if spieler.Character then
		spieler.Character:SetAttribute("Angelt", nil)
	end
	Netz.Nachricht:FireClient(spieler, "Auftrag", nil)
	if text then
		Netz.sage(spieler, text, art)
	end
end

function Berufe.abbrechen(spieler: Player)
	beende(spieler, "Job abgebrochen.")
end

function Berufe.vergiss(spieler: Player)
	beende(spieler)
end

local function lohn(spieler: Player, a: Auftrag, betrag: number)
	betrag = math.floor(betrag)
	a.verdient += betrag
	Daten.gib(spieler, betrag)
	Netz.sage(spieler, `+{betrag} $`, "geld")
end

local function ding(name: string, groesse: Vector3, farbe: Color3, pos: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = groesse
	p.Color = farbe
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0.8, 0.1)
	p.Position = pos
	p:AddTag("Greifbar")
	p.Parent = ordner
	return p
end

local function zufallsZiel(tag: string, von: Vector3, mindestens: number, nicht: BasePart?, hoechstens: number?): BasePart
	local alle = CollectionService:GetTagged(tag)
	local gut = {}
	for _, p in alle do
		local w = flach((p :: BasePart).Position, von)
		if p ~= nicht and w >= mindestens and w <= (hoechstens or math.huge) then
			table.insert(gut, p)
		end
	end
	local auswahl = if #gut > 0 then gut else alle
	return auswahl[math.random(#auswahl)] :: BasePart
end

------------------------------------------------------------------ Liefern: Pizza, Eis, Pakete
local function neueWare(spieler: Player, a: Auftrag)
	local wurzel = Netz.wurzel(spieler)
	local pos = if wurzel then wurzel.Position + wurzel.CFrame.LookVector * 3 else Vector3.new(40, 4, -45)
	local ware: Part
	if a.art == "eis" then
		ware = ding("Eis", Vector3.new(1.5, 1.5, 1.5), Color3.fromRGB(255, 170, 200), pos)
		ware.Shape = Enum.PartType.Ball
		local waffel = Instance.new("Part")
		waffel.Name = "Waffel"
		waffel.Size = Vector3.new(0.8, 1.6, 0.8)
		waffel.Color = Color3.fromRGB(215, 160, 90)
		waffel.CanCollide = false
		waffel.Massless = true
		local halt = Instance.new("Weld")
		halt.Part0 = ware
		halt.Part1 = waffel
		halt.C0 = CFrame.new(0, -1.2, 0)
		halt.Parent = waffel
		waffel.Parent = ware
	elseif a.art == "post" then
		ware = ding("Paket", Vector3.new(2.4, 1.8, 2), Color3.fromRGB(190, 140, 85), pos)
	else
		ware = ding("Pizzakarton", Vector3.new(2.6, 0.5, 2.6), Color3.fromRGB(225, 190, 140), pos)
	end
	a.dinge = { ware }
	Greifen.nimm(spieler, ware, true)
end

local function naechsteLieferung(spieler: Player, a: Auftrag, von: Vector3)
	local info = (LIEFERN :: any)[a.art]
	local kunde = zufallsZiel(info.kunden, von, info.nah, a.letzte, info.weit)
	a.letzte = kunde
	a.strecke = flach(kunde.Position, von)
	a.ende = workspace:GetServerTimeNow() + 20 + a.strecke / info.tempo
	neueWare(spieler, a)
end

local function taktLiefern(spieler: Player, a: Auftrag)
	local info, werte = (LIEFERN :: any)[a.art], (Config.Lohn :: any)[a.art]
	local kunde = a.letzte :: BasePart
	local ware = a.dinge[1]
	if not ware.Parent or ware.Position.Y < -20 then
		ware:Destroy()
		neueWare(spieler, a)
		return
	end
	local ort = kunde.Position
	if (ware.Position - ort).Magnitude < 9 and not Fuhrpark.faehrt(spieler) then
		local puenktlich = workspace:GetServerTimeNow() <= (a.ende or 0)
		if Greifen.haelt(spieler) == ware then
			Greifen.lasse(spieler)
		end
		ware:Destroy()
		lohn(spieler, a, werte.basis + a.strecke * werte.proStud + (if puenktlich then werte.trinkgeld else 0))
		a.schritt += 1
		if a.schritt > info.anzahl then
			beende(spieler, `Feierabend! Du hast {a.verdient} $ verdient.`, "erfolg")
		else
			Netz.sage(spieler, if puenktlich then "Pünktlich! Trinkgeld bekommen." else info.spaet)
			naechsteLieferung(spieler, a, ort)
		end
		return
	end
	local inHand = Greifen.haelt(spieler) == ware
	zeige(spieler, a, if inHand then `Lieferung {a.schritt}/{info.anzahl}: {info.was} zum Kunden bringen` else `{info.was} wieder aufheben!`, if inHand then ort else ware.Position)
end

------------------------------------------------------------------ Sammeln: Müll, Obst, Holz, Koffer
local function starteSammeln(a: Auftrag)
	local punkte = CollectionService:GetTagged((SAMMELN :: any)[a.art].punkte)
	local anzahl = (Config.Lohn :: any)[a.art].anzahl
	for _ = 1, math.min(anzahl, #punkte) do
		local p = table.remove(punkte, math.random(#punkte)) :: BasePart
		if a.art == "muell" then
			local sack = ding("Müllsack", Vector3.new(2.4, 2.8, 2.4), Color3.fromRGB(45, 50, 55), p.Position + Vector3.new(0, 0.5, 0))
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = sack
			table.insert(a.dinge, sack)
		elseif a.art == "holz" then
			local stamm = ding("Baumstamm", Vector3.new(4.5, 1.6, 1.6), Color3.fromRGB(125, 85, 55), p.Position)
			stamm.Shape = Enum.PartType.Cylinder
			stamm.Material = Enum.Material.Wood
			table.insert(a.dinge, stamm)
		elseif a.art == "koffer" then
			local farben = Config.AnzugFarben
			table.insert(a.dinge, ding("Koffer", Vector3.new(2.6, 2, 1), farben[math.random(#farben)], p.Position))
		else
			local apfel = ding("Apfel", Vector3.new(1.4, 1.4, 1.4), Color3.fromRGB(225, 45, 45), p.Position)
			apfel.Shape = Enum.PartType.Ball
			apfel.Anchored = true -- hängt, bis jemand ihn pflückt
			table.insert(a.dinge, apfel)
		end
	end
end

local function taktSammeln(spieler: Player, a: Auftrag, wurzel: BasePart)
	local ablage: BasePart? = nil
	for _, p in CollectionService:GetTagged("Ablage") do
		if p.Name == a.art then
			ablage = p :: BasePart
		end
	end
	if not ablage then
		return
	end
	local werte = (Config.Lohn :: any)[a.art]
	for i = #a.dinge, 1, -1 do
		local d = a.dinge[i]
		local weg = not d.Parent or d.Position.Y < -20
		local drin = not weg and flach(d.Position, ablage.Position) < 6 and math.abs(d.Position.Y - ablage.Position.Y) < 7
		-- In der Hand zählt es erst dicht an der Kiste
		if weg or drin then
			if Greifen.haelt(spieler) == d then
				Greifen.lasse(spieler)
			end
			table.remove(a.dinge, i)
			d:Destroy()
			if drin then
				a.schritt += 1
				lohn(spieler, a, werte.stueck)
			end
		end
	end
	if #a.dinge == 0 then
		lohn(spieler, a, werte.bonus)
		beende(spieler, `Alles geschafft! Du hast {a.verdient} $ verdient.`, "erfolg")
		return
	end
	local info = (SAMMELN :: any)[a.art]
	local hand = Greifen.haelt(spieler)
	if hand and table.find(a.dinge, hand) then
		zeige(spieler, a, `{info.bring} (noch {#a.dinge})`, ablage.Position)
	else
		local nah, weite = a.dinge[1], math.huge
		for _, d in a.dinge do
			local w = flach(d.Position, wurzel.Position)
			if w < weite then
				nah, weite = d, w
			end
		end
		local p = nah.Position
		-- Gerundet, damit rollende Säcke die Leitung nicht fluten
		zeige(spieler, a, `{info.nimm} (noch {#a.dinge})`, Vector3.new(math.round(p.X), math.round(p.Y), math.round(p.Z)))
	end
end

------------------------------------------------------------------ Taxi
local function neuerGast(a: Auftrag, von: Vector3)
	if a.gast then
		a.gast:Destroy()
	end
	local ort = zufallsZiel("Taxipunkt", von, 60, nil, 520)
	local gast = Figur.baue(Config.HautFarben[math.random(#Config.HautFarben)], Config.AnzugFarben[math.random(#Config.AnzugFarben)])
	gast.Name = "Fahrgast"
	Figur.setzeHut(gast, Config.Huete[math.random(#Config.Huete)].id)
	gast:PivotTo(CFrame.new(ort.Position + Vector3.new(0, Figur.BODENABSTAND, 0)) * CFrame.Angles(0, math.random() * 6, 0))
	gast.Parent = ordner
	a.gast = gast
	a.letzte = ort
	a.imWagen = false
end

local function taktTaxi(spieler: Player, a: Auftrag, wurzel: BasePart)
	local gast = a.gast
	local gw = gast and gast.PrimaryPart
	-- Wurde das Fahrzeug samt Fahrgast entfernt, wartet ein neuer
	if not gast or not gw or not gast:IsDescendantOf(workspace) then
		neuerGast(a, wurzel.Position)
		return
	end
	local wagen = Fuhrpark.faehrt(spieler)
	local chassis = wagen and wagen.PrimaryPart
	local ort = (a.letzte :: BasePart).Position
	local steht = chassis ~= nil and chassis.AssemblyLinearVelocity.Magnitude < 8
	if not a.imWagen then
		if wagen and chassis and steht and flach(chassis.Position, ort) < 20 then
			for _, d in gast:GetDescendants() do
				if d:IsA("BasePart") then
					d.Massless = true
					d.CanCollide = false
				end
			end
			local halt = Instance.new("Weld")
			halt.Name = "Fahrgasthalter"
			halt.Part0 = chassis
			halt.Part1 = gw
			halt.C0 = CFrame.new(wagen:GetAttribute("Fahrgast") :: Vector3)
			halt.Parent = gw
			gw.Anchored = false
			gast:SetAttribute("Sitzt", true)
			gast.Parent = wagen
			local ziel = zufallsZiel("Taxipunkt", ort, 140, a.letzte)
			a.strecke = flach(ziel.Position, ort)
			a.letzte = ziel
			a.imWagen = true
			Netz.sage(spieler, "„Einmal ans Ziel, bitte! Aber nicht so wackeln!“")
			return
		end
		zeige(spieler, a, `Fahrgast {a.schritt}/{FAHRGAESTE}: ` .. (if wagen then "Halte neben dem Fahrgast" else "Hol ihn mit einem Fahrzeug ab"), ort)
	else
		if chassis and steht and gast.Parent == wagen and flach(chassis.Position, ort) < 20 then
			lohn(spieler, a, Config.Lohn.taxi.basis + a.strecke * Config.Lohn.taxi.proStud)
			a.schritt += 1
			if a.schritt > FAHRGAESTE then
				beende(spieler, `Schicht zu Ende! Du hast {a.verdient} $ verdient.`, "erfolg")
			else
				neuerGast(a, ort)
			end
			return
		end
		zeige(spieler, a, "Bring den Fahrgast zum Ziel und halte an", ort)
	end
end

------------------------------------------------------------------ Rennen
local taktRennen: (Player, Auftrag, BasePart) -> ()
function taktRennen(spieler: Player, a: Auftrag, wurzel: BasePart)
	local werte = (Config.Lohn :: any)[a.art]
	local uebrig = (a.ende or 0) - workspace:GetServerTimeNow()
	if uebrig < 0 then
		beende(spieler, "Zeit abgelaufen! Versuch es noch mal.", "fehler")
		return
	end
	local ziel: BasePart? = nil
	local gesamt = 0
	for _, p in CollectionService:GetTagged((RENNEN :: any)[a.art]) do
		gesamt += 1
		if p:GetAttribute("Nr") == a.schritt then
			ziel = p :: BasePart
		end
	end
	if not ziel then
		return
	end
	-- Fliegen wäre geschummelt, gerade weil der Schlitten echtes Geld kostet
	local h = Netz.humanoid(spieler)
	local gefaehrt = h and h.SeatPart and h.SeatPart.Parent
	if gefaehrt and gefaehrt:GetAttribute("Fahrzeug") == "schlitten" then
		zeige(spieler, a, "Der Schlitten zählt im Rennen nicht. Nimm ein Auto!", ziel.Position)
		return
	end
	if flach(wurzel.Position, ziel.Position) < 20 then
		a.schritt += 1
		if a.schritt > gesamt then
			lohn(spieler, a, werte.basis + uebrig * werte.proSekunde)
			beende(spieler, string.format("Im Ziel mit %.1f Sekunden Rest!", uebrig), "erfolg")
		else
			taktRennen(spieler, a, wurzel) -- nächsten Punkt sofort anzeigen
		end
		return
	end
	zeige(spieler, a, `Punkt {a.schritt}/{gesamt}`, ziel.Position)
end

------------------------------------------------------------------ Vor Ort arbeiten: Feuer und Blumen
local function starteArbeiten(spieler: Player, a: Auftrag, von: Vector3)
	local info = (ARBEITEN :: any)[a.art]
	local punkte = CollectionService:GetTagged(info.punkte)
	-- Nur Brände im Umkreis, sonst wird die Anfahrt zu lang
	if a.art == "feuer" then
		for i = #punkte, 1, -1 do
			if flach((punkte[i] :: BasePart).Position, von) > 620 then
				table.remove(punkte, i)
			end
		end
	end
	local rest: { [BasePart]: number } = {}
	for _ = 1, math.min((Config.Lohn :: any)[a.art].anzahl, #punkte) do
		local ort = table.remove(punkte, math.random(#punkte)) :: BasePart
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.Position = ort.Position
		if a.art == "feuer" then
			p.Name = "Brand"
			p.Size = Vector3.new(4, 4, 4)
			p.Transparency = 1
			local flamme = Instance.new("Fire")
			flamme.Size = 14
			flamme.Heat = 12
			flamme.Parent = p
		else
			p.Name = "Blume"
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.new(0.8, 0.8, 0.8)
			p.Color = Color3.fromRGB(150, 130, 80)
		end
		p.Parent = ordner
		rest[p] = info.dauer
		table.insert(a.dinge, p)
	end
	a.rest = rest
end

local function strahle(a: Auftrag, wurzel: BasePart, an: boolean)
	local e = a.strahl
	if an and (not e or e.Parent ~= wurzel) then
		if e then
			e:Destroy()
		end
		local neu = Instance.new("ParticleEmitter")
		neu.Color = ColorSequence.new(Color3.fromRGB(120, 200, 255))
		neu.Size = NumberSequence.new(0.7)
		neu.Rate = 70
		neu.Lifetime = NumberRange.new(0.7)
		neu.Speed = NumberRange.new(22)
		neu.SpreadAngle = Vector2.new(8, 8)
		neu.Acceleration = Vector3.new(0, -30, 0)
		neu.EmissionDirection = Enum.NormalId.Front
		neu.Parent = wurzel
		a.strahl = neu
	elseif e then
		e.Enabled = an
	end
end

local function taktArbeiten(spieler: Player, a: Auftrag, wurzel: BasePart, dt: number)
	local info, werte = (ARBEITEN :: any)[a.art], (Config.Lohn :: any)[a.art]
	local rest = a.rest :: { [BasePart]: number }
	local nah: BasePart?, weite = nil, math.huge
	for _, p in a.dinge do
		local w = flach(p.Position, wurzel.Position)
		if rest[p] > 0 and w < weite then
			nah, weite = p, w
		end
	end
	if not nah then
		lohn(spieler, a, werte.bonus)
		beende(spieler, `Alles geschafft! Du hast {a.verdient} $ verdient.`, "erfolg")
		return
	end
	local h = Netz.humanoid(spieler)
	local dran = weite < info.naehe and h ~= nil and h.SeatPart == nil
	strahle(a, wurzel, dran)
	if not dran then
		zeige(spieler, a, `{info.hin} ({a.schritt}/{#a.dinge})`, nah.Position)
		return
	end
	rest[nah] -= dt
	local anteil = math.clamp(rest[nah] / info.dauer, 0, 1)
	local flamme = nah:FindFirstChildOfClass("Fire")
	if flamme then
		flamme.Size = 3 + 11 * anteil
	else
		nah.Size = Vector3.one * (2.4 - 1.6 * anteil)
		nah.Color = Color3.fromRGB(255, 200, 50):Lerp(Color3.fromRGB(150, 130, 80), anteil)
	end
	if rest[nah] <= 0 then
		if flamme then
			flamme.Enabled = false
		end
		a.schritt += 1
		lohn(spieler, a, werte.stueck)
	else
		zeige(spieler, a, `{info.tun}! Noch {math.ceil(rest[nah])} s hier bleiben`, nah.Position)
	end
end

------------------------------------------------------------------ Bus
local function taktBus(spieler: Player, a: Auftrag)
	local ziel: BasePart? = nil
	local gesamt = 0
	for _, p in CollectionService:GetTagged("Haltestelle") do
		gesamt += 1
		if p:GetAttribute("Nr") == a.schritt then
			ziel = p :: BasePart
		end
	end
	if not ziel then
		return
	end
	local wagen = Fuhrpark.faehrt(spieler)
	local chassis = wagen and wagen.PrimaryPart
	if chassis and flach(chassis.Position, ziel.Position) < 22 and chassis.AssemblyLinearVelocity.Magnitude < 6 then
		a.seit = a.seit or os.clock()
		if os.clock() - (a.seit :: number) > 1.4 then
			a.seit = nil
			lohn(spieler, a, Config.Lohn.bus.stueck)
			a.schritt += 1
			if a.schritt > gesamt then
				lohn(spieler, a, Config.Lohn.bus.bonus)
				beende(spieler, `Endstation! Du hast {a.verdient} $ verdient.`, "erfolg")
			end
			return
		end
		zeige(spieler, a, "Türen auf … alle steigen ein und aus", ziel.Position)
		return
	end
	a.seit = nil
	zeige(spieler, a, if wagen then `Haltestelle {a.schritt}/{gesamt}: anfahren und anhalten` else "Ruf ein Fahrzeug und steig ein", ziel.Position)
end

------------------------------------------------------------------ Angeln
local function taktAngeln(spieler: Player, a: Auftrag, wurzel: BasePart)
	local platz: BasePart? = nil
	for _, p in CollectionService:GetTagged("Angelplatz") do
		platz = p :: BasePart
	end
	local figur = spieler.Character
	if not platz or not figur then
		return
	end
	if flach(platz.Position, wurzel.Position) > 14 then
		figur:SetAttribute("Angelt", nil)
		a.seit, a.biss = nil, false
		if a.dinge[1] then
			a.dinge[1]:Destroy()
			a.dinge = {}
		end
		zeige(spieler, a, "Geh ans Ende vom Angelsteg", platz.Position)
		return
	end
	if not a.dinge[1] or not a.dinge[1].Parent or not figur:GetAttribute("Angelt") then
		if a.dinge[1] then
			a.dinge[1]:Destroy()
		end
		local rute = Instance.new("Part")
		rute.Name = "Angel"
		rute.Size = Vector3.new(0.2, 0.2, 8)
		rute.Color = Color3.fromRGB(120, 80, 50)
		rute.CanCollide = false
		rute.Massless = true
		local halt = Instance.new("Weld")
		halt.Part0 = wurzel
		halt.Part1 = rute
		halt.C0 = CFrame.new(0, 1.6, -5) * CFrame.Angles(0.4, 0, 0)
		halt.Parent = rute
		rute.Parent = ordner
		a.dinge = { rute }
		figur:SetAttribute("Angelt", true)
	end
	local jetzt = os.clock()
	if not a.seit then
		a.seit = jetzt + 2 + math.random() * 4
		a.biss = false
	elseif not a.biss and jetzt >= (a.seit :: number) then
		a.biss = true
		Netz.sage(spieler, "BISS! Schnell greifen!", "erfolg")
	elseif a.biss and jetzt > (a.seit :: number) + 2.5 then
		a.seit = nil
		Netz.sage(spieler, "Zu langsam, der Fisch ist weg.", "fehler")
		return
	end
	zeige(spieler, a, if a.biss then "BISS! Jetzt greifen (Klick oder F)!" else `Fang {a.schritt}/{Config.Lohn.angeln.faenge}: Warte auf einen Biss …`, platz.Position)
end

-- Der Spieler drückt beim Angeln auf Greifen
function Berufe.anhauen(spieler: Player)
	local a = auftraege[spieler]
	if not a or a.art ~= "angeln" or not a.seit then
		return
	end
	if not a.biss then
		a.seit = nil
		Netz.sage(spieler, "Zu früh! Der Fisch ist erschrocken.", "fehler")
		return
	end
	a.seit, a.biss = nil, false
	local summe = 0
	for _, f in Config.Fische do
		summe += f.chance
	end
	local wurf, fisch = math.random() * summe, Config.Fische[1]
	for _, f in Config.Fische do
		fisch = f
		wurf -= f.chance
		if wurf <= 0 then
			break
		end
	end
	Netz.sage(spieler, `Gefangen: {fisch.name}!`)
	lohn(spieler, a, fisch.wert)
	a.schritt += 1
	if a.schritt > Config.Lohn.angeln.faenge then
		beende(spieler, `Eimer voll! Du hast {a.verdient} $ verdient.`, "erfolg")
	end
end

------------------------------------------------------------------
function Berufe.starte(spieler: Player, art: string)
	local wurzel = Netz.wurzel(spieler)
	if not wurzel or not (TITEL :: any)[art] then
		return
	end
	if auftraege[spieler] then
		Netz.sage(spieler, "Du hast schon einen Job. Beende ihn erst.", "fehler")
		return
	end
	local a: Auftrag = { art = art, schritt = 1, verdient = 0, dinge = {}, strecke = 0 }
	auftraege[spieler] = a
	if (LIEFERN :: any)[art] then
		naechsteLieferung(spieler, a, wurzel.Position)
	elseif (SAMMELN :: any)[art] then
		starteSammeln(a)
	elseif art == "taxi" then
		neuerGast(a, wurzel.Position)
	elseif (ARBEITEN :: any)[art] then
		starteArbeiten(spieler, a, wurzel.Position)
	elseif (RENNEN :: any)[art] then
		a.ende = workspace:GetServerTimeNow() + (Config.Lohn :: any)[art].zeit
	end
end

function Berufe.takt(dt: number)
	for spieler, a in table.clone(auftraege) do
		local wurzel = Netz.wurzel(spieler)
		if wurzel then
			if (LIEFERN :: any)[a.art] then
				taktLiefern(spieler, a)
			elseif (ARBEITEN :: any)[a.art] then
				taktArbeiten(spieler, a, wurzel, dt)
			elseif a.art == "bus" then
				taktBus(spieler, a)
			elseif a.art == "angeln" then
				taktAngeln(spieler, a, wurzel)
			elseif a.art == "taxi" then
				taktTaxi(spieler, a, wurzel)
			elseif (RENNEN :: any)[a.art] then
				taktRennen(spieler, a, wurzel)
			else
				taktSammeln(spieler, a, wurzel)
			end
		end
	end
end

return Berufe
