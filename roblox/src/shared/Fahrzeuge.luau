--!strict
-- Baut Fahrzeuge. Gefahren wird im Client-Modul "Fahren": Das Fahrzeug rutscht auf
-- vier unsichtbaren Kugeln, die sichtbaren Räder drehen sich nur zur Schau.

local Config = require(script.Parent.Config)

local Fahrzeuge = {}

function Fahrzeuge.baue(id: string): Model
	local def = Config.finde(Config.Fahrzeuge, id) or Config.Fahrzeuge[1]
	local B, L, R = def.breite, def.laenge, def.rad
	local modell = Instance.new("Model")
	modell.Name = def.name

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = Vector3.new(B, 1.2, L)
	chassis.Color = def.farbe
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

			if def.art ~= "roller" or x == 1 then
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
		block("Trittbrett", Vector3.new(1.6, 0.4, L - 2), Vector3.new(0, -0.3, 0), def.farbe)
		block("Heck", Vector3.new(1.7, 1.4, 2.6), Vector3.new(0, 0.3, 1.5), def.farbe)
		block("Front", Vector3.new(1.7, 2.8, 0.4), Vector3.new(0, 1, -1.9), def.farbe, CFrame.Angles(0.15, 0, 0))
		block("Lenker", Vector3.new(3, 0.25, 0.25), Vector3.new(0, 2.6, -1.6), DUNKEL)
	else
		sitzPos = Vector3.new(-B / 4 + 0.1, 0.85, 0.4)
		block("Haube", Vector3.new(B, 1.3, L * 0.32), Vector3.new(0, 1.2, -L * 0.34), def.farbe)
		local scheibe = block("Scheibe", Vector3.new(B - 0.6, 2, 0.2), Vector3.new(0, 2.7, -L * 0.17), GLAS, CFrame.Angles(0.35, 0, 0))
		scheibe.Transparency = 0.5
		for _, x in { -1, 1 } do
			block("Tuer", Vector3.new(0.4, 1.3, L * 0.36), Vector3.new(x * (B / 2 - 0.2), 1.2, 0), def.farbe)
		end
		if def.art == "pickup" then
			block("Trennwand", Vector3.new(B, 2.2, 0.5), Vector3.new(0, 1.7, L * 0.17), def.farbe)
			for _, x in { -1, 1 } do
				block("Pritsche", Vector3.new(0.4, 1.2, L * 0.32), Vector3.new(x * (B / 2 - 0.2), 1.2, L * 0.34), def.farbe)
			end
			block("Klappe", Vector3.new(B, 1.2, 0.4), Vector3.new(0, 1.2, L / 2 - 0.2), def.farbe)
		else
			block("Heck", Vector3.new(B, 1.3, L * 0.32), Vector3.new(0, 1.2, L * 0.34), def.farbe)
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
	for _, x in if def.art == "roller" then { 0 } else { -B / 2 + 1, B / 2 - 1 } do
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
	local gastY = if def.art == "pickup" then 2.4 else 3.4
	modell:SetAttribute("Fahrgast", Vector3.new(0, gastY, if def.art == "roller" then 2.4 else L * 0.34))
	modell:SetAttribute("Fahrzeug", def.id)
	modell:SetAttribute("Radius", R)
	modell:AddTag("Fahrzeug")
	return modell
end

return Fahrzeuge
