--!strict
-- Baut die "Knollis" (Spieler und Stadtbewohner) aus einfachen Teilen.
-- Bewegt werden sie nicht hier, sondern vom Client-Modul "Animator".

local Figur = {}

-- Mitte des HumanoidRootPart über dem Boden
Figur.BODENABSTAND = 2.5

type Joint = { name: string, von: string, c0: Vector3, c1: Vector3 }

local GELENKE: { Joint } = {
	{ name = "Kopf", von = "Koerper", c0 = Vector3.new(0, 0.72, 0), c1 = Vector3.new(0, -1, 0) },
	{ name = "ArmL", von = "Koerper", c0 = Vector3.new(-0.82, 0.36, 0), c1 = Vector3.new(0, 0.82, 0) },
	{ name = "ArmR", von = "Koerper", c0 = Vector3.new(0.82, 0.36, 0), c1 = Vector3.new(0, 0.82, 0) },
	{ name = "BeinL", von = "Koerper", c0 = Vector3.new(-0.42, -0.95, 0), c1 = Vector3.new(0, 0.75, 0) },
	{ name = "BeinR", von = "Koerper", c0 = Vector3.new(0.42, -0.95, 0), c1 = Vector3.new(0, 0.75, 0) },
}

local function teil(modell: Instance, name: string, groesse: Vector3, farbe: Color3, rund: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = groesse
	p.Color = farbe
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	if rund then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = modell
	return p
end

-- Zierteil, das fest an einem anderen Teil klebt
local function zier(an: BasePart, name: string, groesse: Vector3, versatz: CFrame, farbe: Color3, rund: boolean, ziel: Instance?): Part
	local p = teil(ziel or an, name, groesse, farbe, rund)
	p.Massless = true
	p.CanTouch = false
	p.CanQuery = false
	p.CFrame = an.CFrame * versatz
	local w = Instance.new("Weld")
	w.Part0 = an
	w.Part1 = p
	w.C0 = versatz
	w.Parent = p
	return p
end

-- Zylinder liegen in Roblox auf der X-Achse, deshalb aufrichten
local AUFRECHT = CFrame.Angles(0, 0, math.pi / 2)

-- Macht aus einem Arm oder Bein eine glatte, runde Wurst: Zylinder mit einer Kugel an jedem Ende
local function wurst(an: BasePart, laenge: number, dicke: number, farbe: Color3)
	an.Transparency = 1
	local halb = (laenge - dicke) / 2
	zier(an, "Farbe", Vector3.new(halb * 2, dicke, dicke), AUFRECHT, farbe, false).Shape = Enum.PartType.Cylinder
	for _, y in { -halb, halb } do
		zier(an, "Farbe", Vector3.new(dicke, dicke, dicke), CFrame.new(0, y, 0), farbe, false).Shape = Enum.PartType.Ball
	end
end

-- Die ganze Figur hat eine einzige Farbe
function Figur.baue(farbe: Color3, mitHumanoid: boolean?): Model
	local modell = Instance.new("Model")
	modell.Name = "Figur"

	local wurzel = teil(modell, "HumanoidRootPart", Vector3.new(2.4, 2, 2), farbe, false)
	wurzel.Transparency = 1
	wurzel.CanCollide = true
	wurzel.CFrame = CFrame.new(0, Figur.BODENABSTAND, 0)

	local koerper = teil(modell, "Koerper", Vector3.new(1.6, 2.25, 1.6), farbe, false)
	koerper.CFrame = wurzel.CFrame
	local teile: { [string]: Part } = {
		Koerper = koerper,
		Kopf = teil(modell, "Head", Vector3.new(2.45, 2.15, 2.25), farbe, true),
		ArmL = teil(modell, "ArmL", Vector3.new(0.58, 2.2, 0.58), farbe, false),
		ArmR = teil(modell, "ArmR", Vector3.new(0.58, 2.2, 0.58), farbe, false),
		BeinL = teil(modell, "BeinL", Vector3.new(0.72, 1.6, 0.72), farbe, false),
		BeinR = teil(modell, "BeinR", Vector3.new(0.72, 1.6, 0.72), farbe, false),
	}

	local rumpf = Instance.new("Motor6D")
	rumpf.Name = "Rumpf"
	rumpf.Part0 = wurzel
	rumpf.Part1 = koerper
	rumpf.Parent = wurzel

	for _, g in GELENKE do
		local a, b = teile[g.von], teile[g.name]
		b.CFrame = a.CFrame * CFrame.new(g.c0) * CFrame.new(g.c1):Inverse()

		local motor = Instance.new("Motor6D")
		motor.Name = g.name
		motor.Part0 = a
		motor.Part1 = b
		motor.C0 = CFrame.new(g.c0)
		motor.C1 = CFrame.new(g.c1)
		motor.Parent = a

		-- Schlaffes Gelenk für das Umfallen, normalerweise aus
		local a0 = Instance.new("Attachment")
		a0.Name = g.name .. "0"
		a0.Position = g.c0
		a0.Parent = a
		local a1 = Instance.new("Attachment")
		a1.Name = g.name .. "1"
		a1.Position = g.c1
		a1.Parent = b
		local kugel = Instance.new("BallSocketConstraint")
		kugel.Name = "Schlaff"
		kugel.Attachment0 = a0
		kugel.Attachment1 = a1
		kugel.LimitsEnabled = true
		kugel.UpperAngle = 70
		kugel.Enabled = false
		kugel.Parent = b

		for _, gegen in { wurzel, koerper } do
			local frei = Instance.new("NoCollisionConstraint")
			frei.Part0 = gegen
			frei.Part1 = b
			frei.Parent = b
		end
	end

	-- Der Kopf wird unten etwas voller, der Bauch ist rund, dazu ein kurzer Hals
	local kopf = teile.Kopf
	zier(kopf, "Farbe", Vector3.new(2.32, 1.72, 2.12), CFrame.new(0, -0.18, 0), farbe, true)
	wurst(koerper, 2.25, 1.6, farbe)
	zier(koerper, "Farbe", Vector3.new(0.9, 0.9, 0.85), CFrame.new(0, 0.75, 0), farbe, true)
	for _, name in { "ArmL", "ArmR" } do
		wurst(teile[name], 2.2, 0.58, farbe)
	end
	for _, name in { "BeinL", "BeinR" } do
		wurst(teile[name], 1.6, 0.72, farbe)
	end

	-- Gesicht: vorne ist -Z. Nur zwei Punktaugen.
	for _, seite in { -1, 1 } do
		zier(kopf, "Auge", Vector3.new(0.42, 0.42, 0.18), CFrame.new(seite * 0.7, -0.3, -0.87) * CFrame.Angles(0, -seite * 0.6, 0) * CFrame.Angles(-0.28, 0, 0), Color3.fromRGB(18, 18, 16), true)
	end
	-- Markenzeichen der Knollis: ein kleiner Blattspross (unter Hüten versteckt)
	local GRUEN = Color3.fromRGB(95, 185, 80)
	zier(kopf, "Spross", Vector3.new(0.18, 0.7, 0.18), CFrame.new(0, 1.25, 0), GRUEN, true)
	for _, seite in { -1, 1 } do
		zier(kopf, "Spross", Vector3.new(0.95, 0.2, 0.5), CFrame.new(seite * 0.42, 1.65, 0) * CFrame.Angles(0, 0, seite * 0.5), GRUEN, true)
	end

	if mitHumanoid then
		local h = Instance.new("Humanoid")
		h.RigType = Enum.HumanoidRigType.R15
		h.AutomaticScalingEnabled = false
		h.RequiresNeck = false
		h.BreakJointsOnDeath = false
		h.HipHeight = Figur.BODENABSTAND - 1
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		h.Parent = modell
	else
		wurzel.Anchored = true
	end
	modell.PrimaryPart = wurzel
	modell:AddTag("Figur")
	return modell
end

-- Gelenke schlaff schalten oder wieder fest
function Figur.schlaff(modell: Model, schlaff: boolean)
	for _, d in modell:GetDescendants() do
		if d:IsA("Motor6D") and d.Name ~= "Rumpf" then
			d.Enabled = not schlaff
		elseif d:IsA("BallSocketConstraint") then
			d.Enabled = schlaff
		end
	end
	modell:SetAttribute("Umgefallen", schlaff)
end

function Figur.faerbe(modell: Model, farbe: Color3)
	for _, d in modell:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "Farbe" or d.Name == "Head") then
			d.Color = farbe
		end
	end
end

local ROT, GOLD, SCHWARZ = Color3.fromRGB(220, 50, 50), Color3.fromRGB(255, 205, 50), Color3.fromRGB(35, 35, 40)

function Figur.setzeHut(modell: Model, id: string)
	local alt = modell:FindFirstChild("Hut")
	if alt then
		alt:Destroy()
	end
	local kopf = modell:FindFirstChild("Head")
	for _, d in modell:GetDescendants() do
		if d.Name == "Spross" and d:IsA("BasePart") then
			d.Transparency = if id == "" then 0 else 1
		end
	end
	if id == "" or not kopf or not kopf:IsA("BasePart") then
		return
	end
	local hut = Instance.new("Model")
	hut.Name = "Hut"
	-- Der Kopf ist etwas breiter als hoch, die Hüte wachsen mit
	local function stueck(groesse: Vector3, cf: CFrame, farbe: Color3, kugelig: boolean): Part
		return zier(kopf, "Teil", groesse * 1.12, cf.Rotation + cf.Position * 1.06, farbe, kugelig, hut)
	end

	local function rund(hoehe: number, dicke: number, y: number, farbe: Color3)
		local p = stueck(Vector3.new(hoehe, dicke, dicke), CFrame.new(0, y, 0) * AUFRECHT, farbe, false)
		p.Shape = Enum.PartType.Cylinder
	end

	if id == "kappe" then
		stueck(Vector3.new(2.1, 1.3, 2.1), CFrame.new(0, 0.6, 0), ROT, true)
		stueck(Vector3.new(1.5, 0.15, 1.2), CFrame.new(0, 0.62, -1.3), ROT, false)
	elseif id == "party" then
		for i = 0, 4 do
			local f = if i % 2 == 0 then Color3.fromRGB(255, 90, 170) else Color3.fromRGB(90, 220, 255)
			rund(0.4, 1.5 - i * 0.3, 0.95 + i * 0.4, f)
		end
		stueck(Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 2.95, 0), GOLD, true)
	elseif id == "zylinder" then
		rund(0.15, 2.6, 0.75, SCHWARZ)
		rund(1.7, 1.6, 1.65, SCHWARZ)
		rund(0.3, 1.65, 1, ROT)
	elseif id == "propeller" then
		stueck(Vector3.new(2.1, 1.4, 2.1), CFrame.new(0, 0.55, 0), Color3.fromRGB(70, 150, 240), true)
		rund(0.6, 0.2, 1.5, GOLD)
		stueck(Vector3.new(2.4, 0.1, 0.4), CFrame.new(0, 1.8, 0), ROT, false)
	elseif id == "wikinger" then
		stueck(Vector3.new(2.15, 1.5, 2.15), CFrame.new(0, 0.55, 0), Color3.fromRGB(150, 155, 165), true)
		for _, s in { -1, 1 } do
			stueck(Vector3.new(0.45, 1.5, 0.45), CFrame.new(s * 1.3, 1.2, 0) * CFrame.Angles(0, 0, -s * 0.5), Color3.fromRGB(245, 235, 210), true)
		end
	elseif id == "krone" then
		rund(0.6, 1.7, 1, GOLD)
		for i = 0, 5 do
			local w = i / 6 * math.pi * 2
			stueck(Vector3.new(0.3, 0.6, 0.3), CFrame.new(math.cos(w) * 0.7, 1.5, math.sin(w) * 0.7), GOLD, false)
		end
	end
	hut.Parent = modell
end

return Figur
