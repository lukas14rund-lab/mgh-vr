--!strict
-- Alle Zahlen zum Spielgefühl an einer Stelle: Preise, Löhne, Farben, Tempo.

export type Fahrzeug = {
	id: string, name: string, preis: number, tempo: number, schub: number, lenkung: number,
	breite: number, laenge: number, rad: number, farbe: Color3, art: string,
	robux: number?, passId: number?, fliegt: boolean?,
}
export type Hut = { id: string, name: string, preis: number }
export type Haus = { id: string, name: string, preis: number, miete: number }

local Config = {}

Config.StartGeld = 50
Config.LaufTempo = 20
Config.SprungHoehe = 8
Config.GreifWeite = 9
Config.WurfTempo = 55
Config.TagInMinuten = 16
Config.FlugHoehe = 190 -- höher steigt der Schlitten nicht
Config.ZiplineTempo = 110
Config.OwnerFlugTempo = 90
-- Ziele im Mod-Menü des Besitzers
Config.ModOrte = {
	{ name = "Stadtpark", x = -80, z = -42 }, { name = "Berggipfel", x = 2354, z = 6 }, { name = "Weihnachtsmarkt", x = 2010, z = 347 },
	{ name = "Klappbrücke", x = 1300, z = 150 }, { name = "Flughafen", x = 857, z = -561 }, { name = "Kirmes", x = -650, z = 565 },
	{ name = "Strand", x = 10, z = 1012 }, { name = "Leuchtturm", x = -1400, z = 740 }, { name = "Hochhausdach", x = 128, z = -120 },
}
Config.EntenLohn = 100
Config.EntenBonus = 2000

Config.Fahrzeuge = {
	{ id = "roller", name = "Roller", preis = 0, tempo = 48, schub = 40, lenkung = 2.6, breite = 2.4, laenge = 6, rad = 1, farbe = Color3.fromRGB(80, 200, 170), art = "roller" },
	{ id = "kleinwagen", name = "Kleinwagen", preis = 400, tempo = 62, schub = 45, lenkung = 2.2, breite = 6.5, laenge = 11, rad = 1.2, farbe = Color3.fromRGB(255, 196, 60), art = "auto" },
	{ id = "pickup", name = "Pick-up", preis = 1200, tempo = 72, schub = 50, lenkung = 1.9, breite = 7.5, laenge = 15, rad = 1.6, farbe = Color3.fromRGB(70, 130, 220), art = "pickup" },
	{ id = "sportwagen", name = "Sportwagen", preis = 3500, tempo = 105, schub = 85, lenkung = 2.1, breite = 7, laenge = 14, rad = 1.2, farbe = Color3.fromRGB(230, 50, 60), art = "auto" },
	{ id = "monster", name = "Monstertruck", preis = 8000, tempo = 90, schub = 75, lenkung = 2, breite = 9, laenge = 15, rad = 2.8, farbe = Color3.fromRGB(150, 80, 220), art = "pickup" },
	-- Kostet echte Robux. passId ist die Nummer des Game-Passes aus dem Creator Dashboard (0 = noch keiner).
	-- "robux" ist nur die Anzeige im Laden, der wirkliche Preis wird beim Pass eingestellt.
	{ id = "schlitten", name = "Weihnachtsschlitten", preis = 0, robux = 199, passId = 0, fliegt = true, tempo = 120, schub = 60, lenkung = 1.5, breite = 6, laenge = 11, rad = 1.2, farbe = Color3.fromRGB(190, 30, 40), art = "schlitten" },
} :: { Fahrzeug }

-- Bot-Autos auf den Straßen und Autos in Garagen
Config.Verkehr = {
	anzahl = 30, tempo = 30,
	arten = { "kleinwagen", "kleinwagen", "kleinwagen", "pickup", "pickup", "sportwagen" },
	farben = {
		Color3.fromRGB(225, 225, 230), Color3.fromRGB(70, 75, 85), Color3.fromRGB(200, 60, 55), Color3.fromRGB(60, 110, 190),
		Color3.fromRGB(70, 150, 90), Color3.fromRGB(240, 180, 60), Color3.fromRGB(235, 130, 60), Color3.fromRGB(120, 190, 210),
	},
}

-- Klappbrücke zur Winterinsel, Zeiten in Sekunden
Config.Bruecke = { zu = 75, warnung = 4, klappen = 6, offen = 14, winkel = math.rad(68), schiffsweg = 330 }

Config.Huete = {
	{ id = "", name = "Kein Hut", preis = 0 },
	{ id = "kappe", name = "Kappe", preis = 60 },
	{ id = "party", name = "Partyhut", preis = 120 },
	{ id = "zylinder", name = "Zylinder", preis = 300 },
	{ id = "propeller", name = "Propellermütze", preis = 600 },
	{ id = "wikinger", name = "Wikingerhelm", preis = 900 },
	{ id = "krone", name = "Krone", preis = 5000 },
} :: { Hut }

Config.Haeuser = {
	{ id = "huette", name = "Gartenhütte", preis = 300, miete = 5 },
	{ id = "reihenhaus", name = "Reihenhaus", preis = 1500, miete = 20 },
	{ id = "strandhaus", name = "Strandhaus", preis = 4000, miete = 45 },
	{ id = "berghuette", name = "Berghütte", preis = 2500, miete = 30 },
	{ id = "seehaus", name = "Seehaus", preis = 7000, miete = 75 },
	{ id = "villa", name = "Villa", preis = 12000, miete = 120 },
} :: { Haus }

-- Farben der Figuren; mit der ersten fängt jeder Spieler an
Config.FigurFarben = {
	Color3.fromRGB(236, 220, 88), Color3.fromRGB(235, 80, 70), Color3.fromRGB(255, 150, 50), Color3.fromRGB(90, 190, 90),
	Color3.fromRGB(60, 140, 230), Color3.fromRGB(130, 90, 210), Color3.fromRGB(245, 245, 245), Color3.fromRGB(50, 50, 60),
	Color3.fromRGB(255, 214, 170), Color3.fromRGB(224, 172, 125), Color3.fromRGB(165, 110, 75), Color3.fromRGB(100, 65, 45),
	Color3.fromRGB(130, 215, 120), Color3.fromRGB(120, 190, 255), Color3.fromRGB(255, 150, 200), Color3.fromRGB(190, 150, 255),
}

Config.Lohn = {
	pizza = { basis = 30, proStud = 0.08, trinkgeld = 20 },
	muell = { stueck = 15, bonus = 40, anzahl = 6 },
	obst = { stueck = 8, bonus = 30, anzahl = 8 },
	taxi = { basis = 40, proStud = 0.15 },
	rennen = { basis = 100, proSekunde = 3, zeit = 70 },
	rallye = { basis = 320, proSekunde = 3, zeit = 210 },
	eis = { basis = 22, proStud = 0.08, trinkgeld = 18 },
	post = { basis = 45, proStud = 0.12, trinkgeld = 25 },
	holz = { stueck = 20, bonus = 50, anzahl = 6 },
	koffer = { stueck = 14, bonus = 50, anzahl = 8 },
	feuer = { stueck = 45, bonus = 80, anzahl = 4 },
	blumen = { stueck = 12, bonus = 40, anzahl = 8 },
	bus = { stueck = 28, bonus = 80 },
	angeln = { faenge = 6 },
}

-- Was an der Angel hängen kann; "chance" zählt relativ zueinander
Config.Fische = {
	{ name = "ein alter Stiefel", wert = 2, chance = 2 },
	{ name = "ein Barsch", wert = 18, chance = 5 },
	{ name = "ein Karpfen", wert = 28, chance = 4 },
	{ name = "ein dicker Hecht", wert = 50, chance = 2 },
	{ name = "ein Goldfisch aus echtem Gold", wert = 150, chance = 0.4 },
}

function Config.finde<T>(liste: { T & { id: string } }, id: string): (T & { id: string })?
	for _, eintrag in liste do
		if eintrag.id == id then
			return eintrag
		end
	end
	return nil
end

return Config
