--!strict
-- Baut die "Knollis" (Spieler und Stadtbewohner) aus einfachen Teilen.
-- Bewegt werden sie nicht hier, sondern vom Client-Modul "Animator".

local Figur = {}

-- Mitte des HumanoidRootPart über dem Boden
Figur.BODENABSTAND = 2.5

type Joint = { name: string, von: string, c0: Vector3, c1: Vector3 }

local GELENKE: { Joint } = {
	{ name = "Kopf", von = "Koerper", c0 = Vector3.new(0, 1.15, 0), c1 = Vector3.new(0, -0.9, 0) },
	{ name = "ArmL", von = "Koerper", c0 = Vector3.new(-1.05, 0.7, 0), c1 = Vector3.new(0, 0.85, 0) },
	{ name = "ArmR", von = "Koerper", c0 = Vector3.new(1.05, 0.7, 0), c1 = Vector3.new(0, 0.85, 0) },
	{ name = "BeinL", von = "Koerper", c0 = Vector3.new(-0.55, -0.95, 0), c1 = Vector3.new(0, 0.75, 0) },
	{ name = "BeinR", von = "Koerper", c0 = Vector3.new(0.55, -0.95, 0), c1 = Vector3.new(0, 0.75, 0) },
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

function Figur.baue(haut: Color3, anzug: Color3, mitHumanoid: boolean?): Model
	local modell = Instance.new("Model")
	modell.Name = "Figur"

	local wurzel = teil(modell, "HumanoidRootPart", Vector3.new(2.4, 2, 2), haut, false)
	wurzel.Transparency = 1
	wurzel.CanCollide = true
	wurzel.CFrame = CFrame.new(0, Figur.BODENABSTAND, 0)

	local hose = anzug:Lerp(Color3.fromRGB(25, 30, 60), 0.55)
	local koerper = teil(modell, "Koerper", Vector3.new(2.4, 2.8, 2), anzug, true)
	koerper.CFrame = wurzel.CFrame
	local teile: { [string]: Part } = {
		Koerper = koerper,
		Kopf = teil(modell, "Head", Vector3.new(2.15, 2.05, 2.05), haut, true),
		ArmL = teil(modell, "ArmL", Vector3.new(0.8, 2, 0.8), anzug, true),
		ArmR = teil(modell, "ArmR", Vector3.new(0.8, 2, 0.8), anzug, true),
		BeinL = teil(modell, "BeinL", Vector3.new(0.95, 1.7, 1), hose, true),
		BeinR = teil(modell, "BeinR", Vector3.new(0.95, 1.7, 1), hose, true),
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

	-- Gesicht: vorne ist -Z
	local WEISS, DUNKEL = Color3.new(1, 1, 1), Color3.fromRGB(30, 26, 30)
	local kopf = teile.Kopf
	for _, seite in { -1, 1 } do
		zier(kopf, "Auge", Vector3.new(0.6, 0.72, 0.35), CFrame.new(seite * 0.4, 0.16, -0.84), WEISS, true)
		zier(kopf, "Pupille", Vector3.new(0.36, 0.46, 0.2), CFrame.new(seite * 0.37, 0.14, -0.98), DUNKEL, true)
		zier(kopf, "Glanz", Vector3.new(0.13, 0.15, 0.1), CFrame.new(seite * 0.37 + 0.07, 0.25, -1.06), WEISS, true)
		zier(kopf, "Braue", Vector3.new(0.52, 0.13, 0.2), CFrame.new(seite * 0.42, 0.64, -0.84) * CFrame.Angles(0, 0, -seite * 0.16), DUNKEL, true)
		zier(kopf, "Wange", Vector3.new(0.34, 0.2, 0.14), CFrame.new(seite * 0.68, -0.2, -0.76) * CFrame.Angles(0, -seite * 0.7, 0), haut:Lerp(Color3.fromRGB(255, 90, 90), 0.4), true)
		zier(kopf, "Ohr", Vector3.new(0.34, 0.6, 0.5), CFrame.new(seite * 1.02, 0.02, 0.05), haut, true)
		-- Hochgezogene Mundwinkel ergeben das Lächeln
		zier(kopf, "Mund", Vector3.new(0.3, 0.12, 0.14), CFrame.new(seite * 0.23, -0.34, -0.96) * CFrame.Angles(0, 0, seite * 0.6), DUNKEL, true)
	end
	zier(kopf, "Mund", Vector3.new(0.4, 0.12, 0.14), CFrame.new(0, -0.41, -0.955), DUNKEL, true)
	zier(kopf, "Nase", Vector3.new(0.26, 0.24, 0.3), CFrame.new(0, -0.08, -1.02), haut:Lerp(Color3.fromRGB(255, 90, 90), 0.18), true)
	-- Markenzeichen der Knollis: ein kleiner Blattspross (unter Hüten versteckt)
	local GRUEN = Color3.fromRGB(95, 185, 80)
	zier(kopf, "Spross", Vector3.new(0.18, 0.7, 0.18), CFrame.new(0, 1.2, 0), GRUEN, true)
	for _, seite in { -1, 1 } do
		zier(kopf, "Spross", Vector3.new(0.95, 0.2, 0.5), CFrame.new(seite * 0.42, 1.65, 0) * CFrame.Angles(0, 0, seite * 0.5), GRUEN, true)
	end

	-- Kapuzenpulli: breitere Schultern, Kapuze im Nacken, Bauchtasche, Bund und Bändel
	local dunkler = anzug:Lerp(Color3.new(0, 0, 0), 0.18)
	zier(koerper, "Schultern", Vector3.new(2.45, 1.7, 1.85), CFrame.new(0, 0.42, 0), anzug, true)
	zier(koerper, "Kapuze", Vector3.new(1.9, 0.95, 1.1), CFrame.new(0, 1.05, 0.6) * CFrame.Angles(-0.35, 0, 0), dunkler, true)
	zier(koerper, "Kapuze", Vector3.new(1.75, 0.5, 1.6), CFrame.new(0, 1.12, 0), dunkler, true)
	zier(koerper, "Tasche", Vector3.new(1.3, 0.75, 0.4), CFrame.new(0, -0.45, -0.84) * CFrame.Angles(0.2, 0, 0), dunkler, true)
	zier(koerper, "Bund", Vector3.new(2.15, 0.5, 1.85), CFrame.new(0, -0.82, 0), dunkler, true)
	zier(koerper, "Huefte", Vector3.new(2.05, 1, 1.75), CFrame.new(0, -1.08, 0), hose, true)
	for _, seite in { -1, 1 } do
		zier(koerper, "Baendel", Vector3.new(0.1, 0.62, 0.1), CFrame.new(seite * 0.24, 0.58, -0.95) * CFrame.Angles(0.12, 0, seite * 0.08), WEISS, true)
	end
	for _, seite in { -1, 1 } do
		local arm = if seite < 0 then teile.ArmL else teile.ArmR
		zier(arm, "Bund", Vector3.new(0.72, 0.32, 0.72), CFrame.new(0, -0.66, 0), dunkler, true)
		zier(arm, "Hand", Vector3.new(0.74, 0.8, 0.74), CFrame.new(0, -1, 0), haut, true)
		zier(arm, "Hand", Vector3.new(0.28, 0.46, 0.28), CFrame.new(-seite * 0.24, -0.92, -0.3) * CFrame.Angles(0.5, 0, 0), haut, true)
		-- Turnschuhe mit weißer Sohle, Kappe und Schnürung
		local bein = if seite < 0 then teile.BeinL else teile.BeinR
		zier(bein, "Schuh", Vector3.new(0.92, 0.66, 1.4), CFrame.new(0, -0.56, -0.2), dunkler, true)
		zier(bein, "Sohle", Vector3.new(0.98, 0.3, 1.52), CFrame.new(0, -0.74, -0.2), WEISS, true)
		zier(bein, "Sohle", Vector3.new(0.66, 0.34, 0.4), CFrame.new(0, -0.58, -0.76), WEISS, true)
		zier(bein, "Baendel", Vector3.new(0.5, 0.1, 0.3), CFrame.new(0, -0.27, -0.42) * CFrame.Angles(-0.5, 0, 0), WEISS, true)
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

function Figur.faerbe(modell: Model, haut: Color3, anzug: Color3)
	local hose = anzug:Lerp(Color3.fromRGB(25, 30, 60), 0.55)
	local dunkler = anzug:Lerp(Color3.new(0, 0, 0), 0.18)
	local ROSIG = Color3.fromRGB(255, 90, 90)
	local farben: { [string]: Color3 } = {
		Head = haut, Hand = haut, Ohr = haut, Wange = haut:Lerp(ROSIG, 0.4), Nase = haut:Lerp(ROSIG, 0.18),
		Koerper = anzug, Schultern = anzug, ArmL = anzug, ArmR = anzug,
		Kapuze = dunkler, Tasche = dunkler, Bund = dunkler, Schuh = dunkler,
		BeinL = hose, BeinR = hose, Huefte = hose,
	}
	for _, d in modell:GetDescendants() do
		if d:IsA("BasePart") and farben[d.Name] then
			d.Color = farben[d.Name]
		end
	end
end

local ROT, GOLD, SCHWARZ = Color3.fromRGB(220, 50, 50), Color3.fromRGB(255, 205, 50), Color3.fromRGB(35, 35, 40)
-- Zylinder liegen in Roblox auf der X-Achse, deshalb aufrichten
local AUFRECHT = CFrame.Angles(0, 0, math.pi / 2)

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

	local function rund(hoehe: number, dicke: number, y: number, farbe: Color3)
		local p = zier(kopf, "Teil", Vector3.new(hoehe, dicke, dicke), CFrame.new(0, y, 0) * AUFRECHT, farbe, false, hut)
		p.Shape = Enum.PartType.Cylinder
	end

	if id == "kappe" then
		zier(kopf, "Teil", Vector3.new(2.1, 1.3, 2.1), CFrame.new(0, 0.6, 0), ROT, true, hut)
		zier(kopf, "Teil", Vector3.new(1.5, 0.15, 1.2), CFrame.new(0, 0.62, -1.3), ROT, false, hut)
	elseif id == "party" then
		for i = 0, 4 do
			local f = if i % 2 == 0 then Color3.fromRGB(255, 90, 170) else Color3.fromRGB(90, 220, 255)
			rund(0.4, 1.5 - i * 0.3, 0.95 + i * 0.4, f)
		end
		zier(kopf, "Teil", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 2.95, 0), GOLD, true, hut)
	elseif id == "zylinder" then
		rund(0.15, 2.6, 0.75, SCHWARZ)
		rund(1.7, 1.6, 1.65, SCHWARZ)
		rund(0.3, 1.65, 1, ROT)
	elseif id == "propeller" then
		zier(kopf, "Teil", Vector3.new(2.1, 1.4, 2.1), CFrame.new(0, 0.55, 0), Color3.fromRGB(70, 150, 240), true, hut)
		rund(0.6, 0.2, 1.5, GOLD)
		zier(kopf, "Teil", Vector3.new(2.4, 0.1, 0.4), CFrame.new(0, 1.8, 0), ROT, false, hut)
	elseif id == "wikinger" then
		zier(kopf, "Teil", Vector3.new(2.15, 1.5, 2.15), CFrame.new(0, 0.55, 0), Color3.fromRGB(150, 155, 165), true, hut)
		for _, s in { -1, 1 } do
			zier(kopf, "Teil", Vector3.new(0.45, 1.5, 0.45), CFrame.new(s * 1.3, 1.2, 0) * CFrame.Angles(0, 0, -s * 0.5), Color3.fromRGB(245, 235, 210), true, hut)
		end
	elseif id == "krone" then
		rund(0.6, 1.7, 1, GOLD)
		for i = 0, 5 do
			local w = i / 6 * math.pi * 2
			zier(kopf, "Teil", Vector3.new(0.3, 0.6, 0.3), CFrame.new(math.cos(w) * 0.7, 1.5, math.sin(w) * 0.7), GOLD, false, hut)
		end
	end
	hut.Parent = modell
end

return Figur
