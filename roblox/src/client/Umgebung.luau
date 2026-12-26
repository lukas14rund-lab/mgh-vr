--!strict
-- Dinge, die jeder Spieler für sich sieht: eigene Haustüren, gefundene Enten, Passanten, Zielmarke.
local CollectionService = game:GetService("CollectionService")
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
type Passant = { modell: Model, wurzel: BasePart, mitte: Vector3, versatz: number, tempo: number }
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

function Umgebung.starte()
	local ordner = Instance.new("Folder")
	ordner.Name = "Passanten"
	ordner.Parent = workspace
	local wuerfel = Random.new(7)
	for i = 1, 12 do
		local m = Figur.baue(Config.HautFarben[wuerfel:NextInteger(1, #Config.HautFarben)], Config.AnzugFarben[wuerfel:NextInteger(1, #Config.AnzugFarben)])
		m.Name = "Passant"
		Figur.setzeHut(m, Config.Huete[wuerfel:NextInteger(1, #Config.Huete - 1)].id)
		m.Parent = ordner
		local block = i % 4
		table.insert(passanten, {
			modell = m, wurzel = m.PrimaryPart :: BasePart,
			mitte = Vector3.new(if block < 2 then -80 else 80, 0.4 + Figur.BODENABSTAND, if block % 2 == 0 then -80 else 80),
			versatz = wuerfel:NextNumber(0, 500), tempo = wuerfel:NextNumber(5, 10) * (if i % 2 == 0 then 1 else -1),
		})
	end
	RunService.Heartbeat:Connect(function()
		local zeit = workspace:GetServerTimeNow() % 100000
		for _, p in passanten do
			local ort, richtung = ortAufRunde(p.versatz + zeit * p.tempo)
			if p.tempo < 0 then
				richtung = -richtung
			end
			local cf = CFrame.lookAlong(p.mitte + ort, richtung)
			p.wurzel.CFrame = CFrame.new(cf.Position) * p.wurzel.CFrame.Rotation:Lerp(cf.Rotation, 0.12)
		end
		if saeule.Parent and workspace.CurrentCamera then
			local w = (workspace.CurrentCamera.CFrame.Position - saeule.Position) * Vector3.new(1, 0, 1)
			weite.Text = `{math.round(w.Magnitude)} m`
		end
	end)
end

return Umgebung
