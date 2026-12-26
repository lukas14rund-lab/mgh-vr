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
}

local Berufe = {}
local auftraege: { [Player]: Auftrag } = {}

local ordner = Instance.new("Folder")
ordner.Name = "Jobsachen"
ordner.Parent = workspace

local TITEL = {
	pizza = "🍕 Pizza ausliefern", muell = "🗑️ Müll sammeln", obst = "🍎 Äpfel pflücken",
	taxi = "🚕 Taxi fahren", rennen = "🏁 Stadtrennen",
}
local SAMMELN = {
	muell = { punkte = "Muellpunkt", nimm = "Heb den nächsten Müllsack auf", bring = "Wirf den Sack in den Container" },
	obst = { punkte = "Apfelpunkt", nimm = "Pflück den nächsten Apfel", bring = "Bring den Apfel zur Obstkiste" },
}
local PIZZEN, FAHRGAESTE = 3, 3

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

local function zufallsZiel(tag: string, von: Vector3, mindestens: number, nicht: BasePart?): BasePart
	local alle = CollectionService:GetTagged(tag)
	local gut = {}
	for _, p in alle do
		if p ~= nicht and flach((p :: BasePart).Position, von) >= mindestens then
			table.insert(gut, p)
		end
	end
	local auswahl = if #gut > 0 then gut else alle
	return auswahl[math.random(#auswahl)] :: BasePart
end

------------------------------------------------------------------ Pizza
local function neuePizza(spieler: Player, a: Auftrag)
	local wurzel = Netz.wurzel(spieler)
	local pos = if wurzel then wurzel.Position + wurzel.CFrame.LookVector * 3 else Vector3.new(40, 4, -45)
	local karton = ding("Pizzakarton", Vector3.new(2.6, 0.5, 2.6), Color3.fromRGB(225, 190, 140), pos)
	a.dinge = { karton }
	Greifen.nimm(spieler, karton, true)
end

local function naechsteLieferung(spieler: Player, a: Auftrag, von: Vector3)
	local kunde = zufallsZiel("Kunde", von, 80, a.letzte)
	a.letzte = kunde
	a.strecke = flach(kunde.Position, von)
	a.ende = workspace:GetServerTimeNow() + 20 + a.strecke / 12
	neuePizza(spieler, a)
end

local function taktPizza(spieler: Player, a: Auftrag, wurzel: BasePart)
	local kunde = a.letzte :: BasePart
	local karton = a.dinge[1]
	if not karton.Parent or karton.Position.Y < -20 then
		karton:Destroy()
		neuePizza(spieler, a)
		return
	end
	local ort = kunde.Position
	if (karton.Position - ort).Magnitude < 9 and not Fuhrpark.faehrt(spieler) then
		local puenktlich = workspace:GetServerTimeNow() <= (a.ende or 0)
		if Greifen.haelt(spieler) == karton then
			Greifen.lasse(spieler)
		end
		karton:Destroy()
		lohn(spieler, a, Config.Lohn.pizza.basis + a.strecke * Config.Lohn.pizza.proStud + (if puenktlich then Config.Lohn.pizza.trinkgeld else 0))
		a.schritt += 1
		if a.schritt > PIZZEN then
			beende(spieler, `Feierabend! Du hast {a.verdient} $ verdient.`, "erfolg")
		else
			Netz.sage(spieler, if puenktlich then "Noch heiß! Trinkgeld bekommen." else "Geliefert, aber leider kalt.")
			naechsteLieferung(spieler, a, ort)
		end
		return
	end
	local inHand = Greifen.haelt(spieler) == karton
	zeige(spieler, a, if inHand then `Lieferung {a.schritt}/{PIZZEN}: Bring die Pizza zum Kunden` else "Heb die Pizza wieder auf!", if inHand then ort else karton.Position)
end

------------------------------------------------------------------ Müll und Obst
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
	local ort = zufallsZiel("Taxipunkt", von, 60)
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
	local uebrig = (a.ende or 0) - workspace:GetServerTimeNow()
	if uebrig < 0 then
		beende(spieler, "Zeit abgelaufen! Versuch es noch mal.", "fehler")
		return
	end
	local ziel: BasePart? = nil
	local gesamt = 0
	for _, p in CollectionService:GetTagged("Kontrollpunkt") do
		gesamt += 1
		if p:GetAttribute("Nr") == a.schritt then
			ziel = p :: BasePart
		end
	end
	if not ziel then
		return
	end
	if flach(wurzel.Position, ziel.Position) < 20 then
		a.schritt += 1
		if a.schritt > gesamt then
			lohn(spieler, a, Config.Lohn.rennen.basis + uebrig * Config.Lohn.rennen.proSekunde)
			beende(spieler, string.format("Im Ziel mit %.1f Sekunden Rest!", uebrig), "erfolg")
		else
			taktRennen(spieler, a, wurzel) -- nächsten Punkt sofort anzeigen
		end
		return
	end
	zeige(spieler, a, `Punkt {a.schritt}/{gesamt}`, ziel.Position)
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
	if art == "pizza" then
		naechsteLieferung(spieler, a, wurzel.Position)
	elseif art == "muell" or art == "obst" then
		starteSammeln(a)
	elseif art == "taxi" then
		neuerGast(a, wurzel.Position)
	elseif art == "rennen" then
		a.ende = workspace:GetServerTimeNow() + Config.Lohn.rennen.zeit
	end
end

function Berufe.takt()
	for spieler, a in table.clone(auftraege) do
		local wurzel = Netz.wurzel(spieler)
		if wurzel then
			if a.art == "pizza" then
				taktPizza(spieler, a, wurzel)
			elseif a.art == "taxi" then
				taktTaxi(spieler, a, wurzel)
			elseif a.art == "rennen" then
				taktRennen(spieler, a, wurzel)
			else
				taktSammeln(spieler, a, wurzel)
			end
		end
	end
end

return Berufe
