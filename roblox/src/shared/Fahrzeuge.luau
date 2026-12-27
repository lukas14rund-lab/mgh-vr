--!strict
-- Baut Fahrzeuge. Gefahren wird im Client-Modul "Fahren": Das Fahrzeug rutscht auf
-- vier unsichtbaren Kugeln, die sichtbaren Räder drehen sich nur zur Schau.

local Config = require(script.Parent.Config)

local Fahrzeuge = {}

type Block = (string, Vector3, Vector3, Color3, CFrame?) -> Part

-- Aufbau des Weihnachtsschlittens samt Rentieren
local function schmuecke(block: Block, lack: Color3, B: number, L: number)
	local rgb = Color3.fromRGB
	local GOLD, WEISS, HOLZ = rgb(235, 185, 70), rgb(250, 250, 250), rgb(105, 65, 40)
	local FELL, BAUCH, DUNKEL = rgb(140, 92, 58), rgb(200, 165, 125), rgb(60, 42, 32)
	for _, x in { -1, 1 } do
		-- Seiten, hinten hochgezogen, oben mit weißem Rand
		block("Seite", Vector3.new(0.5, 1.6, L), Vector3.new(x * (B / 2 - 0.25), 1.3, 0), lack)
		block("Seite", Vector3.new(0.5, 1.6, L * 0.42), Vector3.new(x * (B / 2 - 0.25), 2.7, L * 0.29), lack)
		block("Fell", Vector3.new(0.8, 0.5, L * 0.58), Vector3.new(x * (B / 2 - 0.25), 2.2, -L * 0.21), WEISS)
		block("Fell", Vector3.new(0.8, 0.5, L * 0.44), Vector3.new(x * (B / 2 - 0.25), 3.6, L * 0.29), WEISS)
		block("Zierleiste", Vector3.new(0.7, 0.25, L + 0.1), Vector3.new(x * (B / 2 - 0.25), 0.7, 0), GOLD)
		-- Kufen mit Bogen nach oben
		local kx = x * (B / 2 - 0.6)
		block("Kufe", Vector3.new(0.45, 0.4, L + 1), Vector3.new(kx, -2.65, 0), GOLD)
		block("Kufe", Vector3.new(0.45, 0.4, 1.9), Vector3.new(kx, -2.15, -L / 2 - 1.2), GOLD, CFrame.Angles(0.65, 0, 0))
		block("Kufe", Vector3.new(0.45, 0.4, 1.7), Vector3.new(kx, -0.95, -L / 2 - 2.1), GOLD, CFrame.Angles(1.35, 0, 0))
		for _, z in { -L * 0.32, L * 0.32 } do
			block("Strebe", Vector3.new(0.35, 2.2, 0.35), Vector3.new(kx, -1.5, z), GOLD)
		end
		local laterne = block("Laterne", Vector3.new(0.7, 0.9, 0.7), Vector3.new(x * (B / 2 - 0.25), 2.9, -L / 2 + 0.6), rgb(255, 225, 140))
		laterne.Material = Enum.Material.Neon
		local licht = Instance.new("PointLight")
		licht.Color = rgb(255, 215, 140)
		licht.Range = 16
		licht.Parent = laterne
	end
	block("Bug", Vector3.new(B, 2, 0.5), Vector3.new(0, 1.3, -L / 2 + 0.1), lack, CFrame.Angles(0.25, 0, 0))
	block("Fell", Vector3.new(B + 0.2, 0.5, 0.8), Vector3.new(0, 2.3, -L / 2 - 0.1), WEISS)
	block("Rueckwand", Vector3.new(B, 3.2, 0.5), Vector3.new(0, 2, L / 2 - 0.2), lack, CFrame.Angles(0.1, 0, 0))
	block("Fell", Vector3.new(B + 0.2, 0.5, 0.8), Vector3.new(0, 3.7, L / 2), WEISS)
	block("Lehne", Vector3.new(B - 1, 2.4, 0.5), Vector3.new(0, 1.9, 1.5), HOLZ)

	-- Sack mit Geschenken
	local sack = block("Sack", Vector3.new(3.4, 3.4, 3.4), Vector3.new(0, 2.2, L * 0.33), rgb(150, 105, 65))
	sack.Shape = Enum.PartType.Ball
	sack.Material = Enum.Material.Fabric
	for _, g in {
		{ -1.9, 1.6, 2.8, 1.3, rgb(60, 150, 80) }, { 1.9, 1.6, 2.9, 1.3, rgb(70, 120, 210) }, { -1, 3.8, 3.4, 1.2, rgb(240, 200, 70) },
		{ 0.9, 3.9, 3.9, 1.3, rgb(205, 60, 60) },
	} do
		local gr = g[4] :: number
		local pos = Vector3.new(g[1] :: number, g[2] :: number, g[3] :: number)
		block("Geschenk", Vector3.new(gr, gr, gr), pos, g[5] :: any)
		block("Schleife", Vector3.new(gr + 0.06, gr + 0.06, 0.25), pos, WEISS)
		block("Schleife", Vector3.new(0.25, gr + 0.06, gr + 0.06), pos, WEISS)
	end

	-- Zwei Rentiere davor
	local bug = -L / 2
	for _, x in { -1.6, 1.6 } do
		local function r(name: string, gr: Vector3, dx: number, y: number, z: number, farbe: Color3, winkel: CFrame?): Part
			return block(name, gr, Vector3.new(x + dx, y, bug + z), farbe, winkel)
		end
		r("Rentier", Vector3.new(1.6, 1.6, 3.6), 0, 0, -5.4, FELL)
		r("Rentier", Vector3.new(1.3, 0.3, 3), 0, -0.85, -5.4, BAUCH)
		r("Hals", Vector3.new(0.9, 2, 0.9), 0, 1.2, -7.2, FELL, CFrame.Angles(-0.45, 0, 0))
		r("Kopf", Vector3.new(1.1, 1, 1.7), 0, 2.2, -8.1, FELL)
		r("Schwanz", Vector3.new(0.5, 0.6, 0.4), 0, 0.6, -3.5, WEISS)
		r("Decke", Vector3.new(1.75, 0.9, 1.6), 0, 0.5, -5.3, lack)
		r("Halsband", Vector3.new(1.15, 0.35, 1.15), 0, 0.95, -7.05, lack, CFrame.Angles(-0.45, 0, 0))
		local nase = r("Nase", Vector3.new(0.5, 0.5, 0.5), 0, 2.25, -9.05, if x < 0 then rgb(255, 50, 50) else DUNKEL)
		nase.Shape = Enum.PartType.Ball
		if x < 0 then
			nase.Material = Enum.Material.Neon
		end
		for _, s in { -1, 1 } do
			r("Auge", Vector3.new(0.15, 0.25, 0.25), s * 0.56, 2.4, -8.4, rgb(25, 20, 20))
			r("Ohr", Vector3.new(0.6, 0.25, 0.35), s * 0.75, 2.6, -7.5, FELL, CFrame.Angles(0, 0, s * 0.4))
			r("Geweih", Vector3.new(0.2, 1.6, 0.2), s * 0.55, 3.4, -7.7, BAUCH, CFrame.Angles(0, 0, -s * 0.35))
			r("Geweih", Vector3.new(0.18, 0.8, 0.18), s * 0.62, 3.7, -8, BAUCH, CFrame.Angles(-0.9, 0, 0))
			r("Geweih", Vector3.new(0.18, 0.8, 0.18), s * 0.98, 4, -7.65, BAUCH, CFrame.Angles(0.5, 0, -s * 0.8))
			-- Beine im Galopp
			for _, vorn in { -1, 1 } do
				local z = -5.4 + vorn * 1.35
				local w = vorn * (0.45 + s * 0.15)
				r("Bein", Vector3.new(0.45, 2, 0.45), s * 0.5, -1.5, z + vorn * 0.35, FELL, CFrame.Angles(-w, 0, 0))
				r("Huf", Vector3.new(0.5, 0.35, 0.55), s * 0.5, -2.4, z + vorn * (0.75 + s * 0.12), DUNKEL)
			end
			r("Zuegel", Vector3.new(0.12, 0.12, 5.2), s * 0.9, 1, -2.6, DUNKEL, CFrame.Angles(0.06, 0, 0))
		end
	end

	-- Glitzerspur
	local spur = block("Glitzer", Vector3.new(B, 0.3, 0.3), Vector3.new(0, -1.5, L / 2 + 0.5), GOLD)
	spur.Transparency = 1
	local funken = Instance.new("ParticleEmitter")
	funken.Color = ColorSequence.new(rgb(255, 245, 200), rgb(255, 205, 90))
	funken.LightEmission = 0.8
	funken.Size = NumberSequence.new(0.7, 0)
	funken.Lifetime = NumberRange.new(1, 1.8)
	funken.Rate = 35
	funken.Speed = NumberRange.new(1, 3)
	funken.SpreadAngle = Vector2.new(180, 180)
	funken.Parent = spur
end

function Fahrzeuge.baue(id: string, lack: Color3?): Model
	local def = Config.finde(Config.Fahrzeuge, id) or Config.Fahrzeuge[1]
	local LACK = lack or def.farbe
	local B, L, R = def.breite, def.laenge, def.rad
	local modell = Instance.new("Model")
	modell.Name = def.name

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = Vector3.new(B, 1.2, L)
	chassis.Color = LACK
	chassis.Material = Enum.Material.SmoothPlastic
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.2, 0)
	chassis.CFrame = CFrame.new(0, R * 2 + 0.6, 0)
	chassis.Parent = modell
	modell.PrimaryPart = chassis

	local function an(p: BasePart, name: string, groesse: Vector3, versatz: CFrame, farbe: Color3)
		p.Name = name
		p.Size = groesse
		p.Color = farbe
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.Massless = true
		p.CFrame = chassis.CFrame * versatz
		p.Parent = modell
	end
	local function kleben(p: BasePart, versatz: CFrame)
		local w = Instance.new("Weld")
		w.Part0 = chassis
		w.Part1 = p
		w.C0 = versatz
		w.Parent = p
	end
	local function block(name: string, groesse: Vector3, pos: Vector3, farbe: Color3, winkel: CFrame?): Part
		local p = Instance.new("Part")
		local versatz = CFrame.new(pos) * (winkel or CFrame.identity)
		an(p, name, groesse, versatz, farbe)
		kleben(p, versatz)
		return p
	end

	local DUNKEL, GLAS = Color3.fromRGB(40, 42, 48), Color3.fromRGB(170, 220, 255)
	local radY = -0.6 - R * 0.9
	local radZ = L / 2 - R - 0.3
	for _, z in { -1, 1 } do
		for _, x in { -1, 1 } do
			local pos = Vector3.new(x * (B / 2 - 0.2), radY, z * radZ)
			local kugel = block("Kugel", Vector3.new(R, R, R) * 2, pos, DUNKEL)
			kugel.Shape = Enum.PartType.Ball
			kugel.Transparency = 1
			kugel.CanCollide = true
			kugel.CustomPhysicalProperties = PhysicalProperties.new(0.7, 1, 0)

			if def.art ~= "schlitten" and (def.art ~= "roller" or x == 1) then
				local radPos = if def.art == "roller" then Vector3.new(0, radY, z * radZ) else pos
				local rad = Instance.new("Part")
				rad.Shape = Enum.PartType.Cylinder
				local dicke = if def.art == "roller" then 0.6 else 1 + R * 0.3
				an(rad, "Rad", Vector3.new(dicke, R * 2, R * 2), CFrame.new(radPos), DUNKEL)
				local motor = Instance.new("Motor6D")
				motor.Name = if z < 0 then "Vorderrad" else "Hinterrad"
				motor.Part0 = chassis
				motor.Part1 = rad
				motor.C0 = CFrame.new(radPos)
				motor.Parent = chassis
				local felge = Instance.new("Part")
				felge.Shape = Enum.PartType.Cylinder
				an(felge, "Felge", Vector3.new(dicke + 0.1, R, R), CFrame.new(radPos), Color3.fromRGB(210, 210, 215))
				local w = Instance.new("Weld")
				w.Part0 = rad
				w.Part1 = felge
				w.Parent = felge
			end
		end
	end

	local sitzPos: Vector3
	if def.art == "roller" then
		chassis.Transparency = 1
		sitzPos = Vector3.new(0, 1.1, 0.7)
		block("Trittbrett", Vector3.new(1.6, 0.4, L - 2), Vector3.new(0, -0.3, 0), LACK)
		block("Heck", Vector3.new(1.7, 1.4, 2.6), Vector3.new(0, 0.3, 1.5), LACK)
		block("Front", Vector3.new(1.7, 2.8, 0.4), Vector3.new(0, 1, -1.9), LACK, CFrame.Angles(0.15, 0, 0))
		block("Lenker", Vector3.new(3, 0.25, 0.25), Vector3.new(0, 2.6, -1.6), DUNKEL)
	elseif def.art == "schlitten" then
		sitzPos = Vector3.new(-B / 4 + 0.1, 0.95, 0.2)
		schmuecke(block, LACK, B, L)
	else
		sitzPos = Vector3.new(-B / 4 + 0.1, 0.85, 0.4)
		block("Haube", Vector3.new(B, 1.3, L * 0.32), Vector3.new(0, 1.2, -L * 0.34), LACK)
		local scheibe = block("Scheibe", Vector3.new(B - 0.6, 2, 0.2), Vector3.new(0, 2.7, -L * 0.17), GLAS, CFrame.Angles(0.35, 0, 0))
		scheibe.Transparency = 0.5
		for _, x in { -1, 1 } do
			block("Tuer", Vector3.new(0.4, 1.3, L * 0.36), Vector3.new(x * (B / 2 - 0.2), 1.2, 0), LACK)
		end
		if def.art == "pickup" then
			block("Trennwand", Vector3.new(B, 2.2, 0.5), Vector3.new(0, 1.7, L * 0.17), LACK)
			for _, x in { -1, 1 } do
				block("Pritsche", Vector3.new(0.4, 1.2, L * 0.32), Vector3.new(x * (B / 2 - 0.2), 1.2, L * 0.34), LACK)
			end
			block("Klappe", Vector3.new(B, 1.2, 0.4), Vector3.new(0, 1.2, L / 2 - 0.2), LACK)
		else
			block("Heck", Vector3.new(B, 1.3, L * 0.32), Vector3.new(0, 1.2, L * 0.34), LACK)
			if id == "sportwagen" then
				block("Spoiler", Vector3.new(B + 0.4, 0.25, 1.4), Vector3.new(0, 3, L / 2 - 0.8), DUNKEL)
				block("Spoilerfuss", Vector3.new(0.3, 1.2, 0.6), Vector3.new(-B / 3, 2.4, L / 2 - 0.8), DUNKEL)
				block("Spoilerfuss", Vector3.new(0.3, 1.2, 0.6), Vector3.new(B / 3, 2.4, L / 2 - 0.8), DUNKEL)
			end
		end
		block("Beifahrerlehne", Vector3.new(2, 2, 0.4), Vector3.new(-sitzPos.X, 1.9, 1.6), DUNKEL)
		block("Lehne", Vector3.new(2, 2, 0.4), Vector3.new(sitzPos.X, 1.9, 1.6), DUNKEL)
		block("Stossstange", Vector3.new(B + 0.2, 0.6, 0.4), Vector3.new(0, 0, -L / 2 - 0.1), Color3.fromRGB(200, 200, 205))
	end
	for _, x in if def.art == "schlitten" then {} elseif def.art == "roller" then { 0 } else { -B / 2 + 1, B / 2 - 1 } do
		local licht = block("Licht", Vector3.new(0.9, 0.7, 0.2), Vector3.new(x, 1.3, if def.art == "roller" then -2.3 else -L / 2 - 0.05), Color3.fromRGB(255, 250, 200))
		licht.Material = Enum.Material.Neon
	end

	-- Sitze: CanTouch aus, damit man nicht aus Versehen einsteigt (es gibt einen Einsteigen-Knopf)
	local sitz = Instance.new("VehicleSeat")
	an(sitz, "Fahrersitz", Vector3.new(1.8, 0.4, 1.8), CFrame.new(sitzPos), DUNKEL)
	sitz.HeadsUpDisplay = false
	sitz.CanTouch = false
	kleben(sitz, CFrame.new(sitzPos))
	if def.art ~= "roller" then
		local mit = Instance.new("Seat")
		local pos = Vector3.new(-sitzPos.X, sitzPos.Y, sitzPos.Z)
		an(mit, "Beifahrersitz", Vector3.new(1.8, 0.4, 1.8), CFrame.new(pos), DUNKEL)
		mit.CanTouch = false
		kleben(mit, CFrame.new(pos))
	end

	-- Hier hockt der Taxi-Fahrgast (Lage seines HumanoidRootPart)
	local gastY = if def.art == "pickup" then 2.4 elseif def.art == "schlitten" then 5 else 3.4
	modell:SetAttribute("Fahrgast", Vector3.new(0, gastY, if def.art == "roller" then 2.4 else L * 0.34))
	modell:SetAttribute("Fahrzeug", def.id)
	modell:SetAttribute("Radius", R)
	modell:AddTag("Fahrzeug")
	return modell
end

return Fahrzeuge
