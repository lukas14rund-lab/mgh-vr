--!strict
-- Dinge, die jeder Spieler für sich sieht: eigene Haustüren, gefundene Enten, Passanten, Zielmarke.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Gemeinsam = ReplicatedStorage:WaitForChild("Gemeinsam")
local Config = require(Gemeinsam:WaitForChild("Config"))
local Figur = require(Gemeinsam:WaitForChild("Figur"))

local Umgebung = {}

function Umgebung.profil(p: any)
	for _, tuer in CollectionService:GetTagged("Haustuer") do
		local meins = p.haeuser[tuer:GetAttribute("Haus")] == true
		local t = tuer :: BasePart
		t.CanCollide = not meins
		t.Transparency = if meins then 0.75 else 0
	end
	for _, ente in CollectionService:GetTagged("Ente") do
		if p.enten[tostring(ente:GetAttribute("Nr"))] then
			for _, d in ente:GetDescendants() do
				if d:IsA("BasePart") then
					d.Transparency = 1
				end
			end
		end
	end
end

---------------------------------------------------------------- Zielmarke
local saeule = Instance.new("Part")
saeule.Name = "Zielmarke"
saeule.Shape = Enum.PartType.Cylinder
saeule.Size = Vector3.new(60, 7, 7)
saeule.Material = Enum.Material.Neon
saeule.Color = Color3.fromRGB(255, 220, 60)
saeule.Transparency = 0.6
saeule.Anchored = true
saeule.CanCollide = false
saeule.CanQuery = false
saeule.CanTouch = false
saeule.CastShadow = false

local tafel = Instance.new("BillboardGui")
tafel.Size = UDim2.fromOffset(120, 50)
tafel.StudsOffsetWorldSpace = Vector3.new(0, -22, 0)
tafel.AlwaysOnTop = true
tafel.Adornee = saeule
tafel.Parent = saeule
local weite = Instance.new("TextLabel")
weite.Size = UDim2.fromScale(1, 1)
weite.BackgroundTransparency = 1
weite.Font = Enum.Font.FredokaOne
weite.TextSize = 24
weite.TextColor3 = Color3.fromRGB(255, 235, 120)
weite.TextStrokeTransparency = 0.3
weite.Parent = tafel

function Umgebung.ziel(pos: Vector3?)
	if pos then
		saeule.CFrame = CFrame.new(pos.X, pos.Y + 28, pos.Z) * CFrame.Angles(0, 0, math.pi / 2)
		saeule.Parent = workspace
	else
		saeule.Parent = nil
	end
end

---------------------------------------------------------------- Passanten
-- Jeder läuft um einen Häuserblock. Der Ort folgt aus der Serverzeit, also sehen alle dasselbe.
local HALB = 62.5
type Passant = { modell: Model, wurzel: BasePart, mitte: Vector3, versatz: number, tempo: number, zurueck: number, liegtBis: number }
local passanten: { Passant } = {}

local function ortAufRunde(strecke: number): (Vector3, Vector3)
	local seite = HALB * 2
	local s = strecke % (seite * 4)
	local r = s % seite - HALB
	if s < seite then
		return Vector3.new(r, 0, -HALB), Vector3.xAxis
	elseif s < seite * 2 then
		return Vector3.new(HALB, 0, r), Vector3.zAxis
	elseif s < seite * 3 then
		return Vector3.new(-r, 0, HALB), -Vector3.xAxis
	end
	return Vector3.new(-HALB, 0, -r), -Vector3.zAxis
end

---------------------------------------------------------------- Schneefall
-- Eine Wolke aus Flocken folgt der Kamera. Unter einem Dach schneit es nicht.
local function starteSchnee()
	local wolke = Instance.new("Part")
	wolke.Name = "Schneewolke"
	wolke.Size = Vector3.new(130, 1, 130)
	wolke.Transparency = 1
	wolke.Anchored = true
	wolke.CanCollide = false
	wolke.CanQuery = false
	wolke.CanTouch = false
	wolke.CastShadow = false
	local flocken = Instance.new("ParticleEmitter")
	flocken.Color = ColorSequence.new(Color3.new(1, 1, 1))
	flocken.LightInfluence = 0.6
	flocken.Size = NumberSequence.new(0.32)
	flocken.Lifetime = NumberRange.new(5, 6)
	flocken.Rate = 260
	flocken.Speed = NumberRange.new(9, 13)
	flocken.SpreadAngle = Vector2.new(14, 14)
	flocken.EmissionDirection = Enum.NormalId.Bottom
	flocken.Parent = wolke
	wolke.Parent = workspace
	local suche = RaycastParams.new()
	suche.FilterType = Enum.RaycastFilterType.Exclude
	local seit = 1
	RunService.Heartbeat:Connect(function(dt)
		local kamera = workspace.CurrentCamera
		if not kamera then
			return
		end
		local cf = kamera.CFrame
		wolke.CFrame = CFrame.new(cf.Position + Vector3.new(0, 34, 0))
		seit += dt
		if seit > 0.4 then
			seit = 0
			local figur = Players.LocalPlayer.Character
			local w = figur and figur:FindFirstChild("HumanoidRootPart")
			if figur and w and w:IsA("BasePart") then
				suche.FilterDescendantsInstances = { figur }
				flocken.Enabled = workspace:Raycast(w.Position, Vector3.new(0, 22, 0), suche) == nil
			end
		end
	end)
end

function Umgebung.starte()
	starteSchnee()
	local ordner = Instance.new("Folder")
	ordner.Name = "Passanten"
	ordner.Parent = workspace
	local wuerfel = Random.new(7)
	for i = 1, 12 do
		local m = Figur.baue(Config.FigurFarben[wuerfel:NextInteger(1, #Config.FigurFarben)])
		m.Name = "Passant"
		Figur.setzeHut(m, Config.Huete[wuerfel:NextInteger(1, #Config.Huete - 1)].id)
		m.Parent = ordner
		local block = i % 4
		table.insert(passanten, {
			modell = m, wurzel = m.PrimaryPart :: BasePart,
			mitte = Vector3.new(if block < 2 then -80 else 80, 0.4 + Figur.BODENABSTAND, if block % 2 == 0 then -80 else 80),
			versatz = wuerfel:NextNumber(0, 500), tempo = wuerfel:NextNumber(5, 10) * (if i % 2 == 0 then 1 else -1),
			zurueck = 0, liegtBis = 0,
		})
	end
	RunService.Heartbeat:Connect(function(dt)
		local zeit = workspace:GetServerTimeNow() % 100000
		local jetzt = os.clock()
		-- Schnelle Autos werfen Passanten um
		local schnelle: { Vector3 } = {}
		for _, m in CollectionService:GetTagged("Fahrzeug") do
			local chassis = m:IsA("Model") and m.PrimaryPart
			if chassis and not chassis.Anchored and chassis.AssemblyLinearVelocity.Magnitude > 12 then
				table.insert(schnelle, chassis.Position)
			end
		end
		for _, p in passanten do
			local liegt = jetzt < p.liegtBis
			local hier = p.wurzel.Position
			if not liegt then
				for _, auto in schnelle do
					if (auto - hier).Magnitude < 7 then
						p.liegtBis = jetzt + 3
						liegt = true
					end
				end
			end
			-- Steht ein Spieler im Weg, bleibt der Passant stehen und holt danach langsam auf
			local wartet = liegt
			for _, spieler in Players:GetPlayers() do
				local w = spieler.Character and spieler.Character:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") then
					local ab = w.Position - hier
					wartet = wartet or (ab.Magnitude < 4.5 and ab:Dot(p.wurzel.CFrame.LookVector) > 0)
				end
			end
			p.zurueck = if wartet then p.zurueck + dt else math.max(0, p.zurueck - dt * 0.4)
			p.wurzel.CanCollide = not liegt
			local ort, richtung = ortAufRunde(p.versatz + (zeit - p.zurueck) * p.tempo)
			if p.tempo < 0 then
				richtung = -richtung
			end
			local cf = CFrame.lookAlong(p.mitte + ort, richtung)
			if liegt then
				cf = cf * CFrame.new(0, -1.4, 0) * CFrame.Angles(math.pi / 2, 0, 0)
			end
			p.wurzel.CFrame = CFrame.new(cf.Position) * p.wurzel.CFrame.Rotation:Lerp(cf.Rotation, 0.12)
		end
		if saeule.Parent and workspace.CurrentCamera then
			local w = (workspace.CurrentCamera.CFrame.Position - saeule.Position) * Vector3.new(1, 0, 1)
			weite.Text = `{math.round(w.Magnitude)} m`
		end
	end)
end

return Umgebung
