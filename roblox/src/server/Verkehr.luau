--!strict
-- Bot-Autos, die auf den Straßen der Insel fahren, und Autos, die in Garagen stehen.
-- Beide kann man sich schnappen. Danach sind es ganz normale Fahrzeuge.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Gemeinsam = ReplicatedStorage:WaitForChild("Gemeinsam")
local Config = require(Gemeinsam:WaitForChild("Config"))
local Figur = require(Gemeinsam:WaitForChild("Figur"))
local Netz = require(script.Parent.Netz)
local Fuhrpark = require(script.Parent.Fuhrpark)

local Verkehr = {}
local SPUR = 5 -- Abstand der rechten Fahrspur zur Straßenmitte

local ordner = Instance.new("Folder")
ordner.Name = "Verkehr"
ordner.Parent = workspace

---------------------------------------------------------------- Straßennetz
type Knoten = { pos: Vector3, nachbarn: { number } }
Verkehr.netz = {} :: { Knoten }
local netz = Verkehr.netz

local function flach(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Punkte derselben Straße dürfen in Kurven eng liegen, sonst kürzen die Autos über die Wiese ab.
-- Nur fremde Straßen werden an Kreuzungen zusammengefasst.
local function knotenBei(pos: Vector3, eigene: { [number]: boolean }): number
	local best, nah = 0, math.huge
	for i, k in netz do
		local weit = flach(k.pos - pos).Magnitude
		if weit < (if eigene[i] then 6 else 13) and weit < nah then
			best, nah = i, weit
		end
	end
	if best > 0 then
		return best
	end
	local neu: Knoten = { pos = pos, nachbarn = {} }
	table.insert(netz, neu)
	eigene[#netz] = true
	return #netz
end

-- Welt.luau legt jede Straße als Liste "x,y,z;x,y,z;..." ab
local function ladeNetz()
	local wege = workspace:WaitForChild("Stadt"):WaitForChild("Verkehrsnetz")
	for _, weg in wege:GetChildren() do
		local davor: number? = nil
		local eigene: { [number]: boolean } = {}
		for _, stelle in string.split((weg :: StringValue).Value, ";") do
			local z = string.split(stelle, ",")
			local nr = knotenBei(Vector3.new(tonumber(z[1]) or 0, tonumber(z[2]) or 0, tonumber(z[3]) or 0), eigene)
			if davor and davor ~= nr and not table.find(netz[davor].nachbarn, nr) then
				table.insert(netz[davor].nachbarn, nr)
				table.insert(netz[nr].nachbarn, davor)
			end
			davor = nr
		end
	end
end

---------------------------------------------------------------- Bot-Autos
type Wagen = {
	nr: number, modell: Model, chassis: BasePart, fahrer: Model, zug: AlignPosition, dreh: AlignOrientation,
	von: number, nach: number, punkte: { Vector3 }, pos: Vector3, richtung: Vector3, hoehe: number,
	tempo: number, frei: boolean, wartet: number,
}
Verkehr.wagen = {} :: { Wagen }
local wagen = Verkehr.wagen
local laufNr = 0

local strassenStrahl = RaycastParams.new()
strassenStrahl.FilterType = Enum.RaycastFilterType.Include
strassenStrahl.RespectCanCollide = true

local function aufStrasse(p: Vector3): Vector3
	local treffer = workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), strassenStrahl)
	return if treffer then treffer.Position else p
end

-- Verlängert den Weg um eine Strecke und eine sanfte Kurve an der nächsten Kreuzung
local function plane(w: Wagen)
	local a, b = netz[w.von].pos, netz[w.nach].pos
	local d1 = flach(b - a).Unit
	local gut: { number } = {}
	local notfalls = w.von
	for _, k in netz[w.nach].nachbarn do
		if k ~= w.von then
			notfalls = k
			if flach(netz[k].pos - b).Unit:Dot(d1) > -0.35 then
				table.insert(gut, k)
			end
		end
	end
	local weiter = if #gut > 0 then gut[math.random(#gut)] else notfalls
	local c = netz[weiter].pos
	local d2 = flach(c - b).Unit
	local r1, r2 = Vector3.new(-d1.Z, 0, d1.X), Vector3.new(-d2.Z, 0, d2.X)
	-- Schnittpunkt der beiden rechten Fahrspuren
	local ecke = b + (r1 + r2) * (SPUR / math.max(0.6, 1 + r1:Dot(r2)))
	local start = w.punkte[#w.punkte]
	local bogen = math.clamp(math.min(flach(ecke - start).Magnitude * 0.5, flach(c - b).Magnitude * 0.3), 0.5, 5)
	local rein = ecke - d1 * bogen
	local raus = ecke + d2 * bogen
	local strecke = flach(rein - start)
	if strecke:Dot(d1) > 1 then
		local teile = math.max(1, math.ceil(strecke.Magnitude / 10))
		for i = 1, teile do
			local p = start:Lerp(rein, i / teile)
			table.insert(w.punkte, aufStrasse(p))
		end
	else
		rein = start
	end
	for i = 1, 6 do
		local t = i / 6
		table.insert(w.punkte, aufStrasse(rein:Lerp(ecke, t):Lerp(ecke:Lerp(raus, t), t)))
	end
	w.von, w.nach = w.nach, weiter
end

local function naechsterSpieler(ort: Vector3): number
	local nah = math.huge
	for _, spieler in Players:GetPlayers() do
		local wurzel = Netz.wurzel(spieler)
		if wurzel then
			nah = math.min(nah, (wurzel.Position - ort).Magnitude)
		end
	end
	return nah
end

local function ziellage(w: Wagen): CFrame
	return CFrame.lookAlong(w.pos + Vector3.new(0, w.hoehe, 0), w.richtung)
end

-- Höhe der Chassis-Mitte über dem Boden, wenn die Räder aufsetzen (siehe Fahrzeuge.baue)
local function standhoehe(modell: Model): number
	return (modell:GetAttribute("Radius") :: number) * 1.9 + 0.62
end

local function zufallsAuto(): (string, Color3)
	local arten = Config.Verkehr.arten
	return arten[math.random(#arten)], Config.Verkehr.farben[math.random(#Config.Verkehr.farben)]
end

-- Der Fahrer fliegt in hohem Bogen raus und macht sich dann davon
local function wirfRaus(w: Wagen)
	local fahrer, chassis = w.fahrer, w.chassis
	local wurzel = fahrer.PrimaryPart :: BasePart
	local halter = wurzel:FindFirstChild("Halter")
	if halter then
		halter:Destroy()
	end
	fahrer:SetAttribute("Sitzt", nil)
	fahrer.Parent = ordner
	fahrer:PivotTo(chassis.CFrame * CFrame.new(-chassis.Size.X / 2 - 3, 2.5, 0))
	for _, d in fahrer:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = false
		end
	end
	Figur.schlaff(fahrer, true)
	for _, name in { "Koerper", "Head", "ArmL", "ArmR", "BeinL", "BeinR" } do
		local p = fahrer:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.CanCollide = true
		end
	end
	wurzel.AssemblyLinearVelocity = chassis.CFrame.RightVector * -20 + Vector3.new(0, 28, 0)
	wurzel.AssemblyAngularVelocity = chassis.CFrame.LookVector * 6
	task.delay(6, function()
		fahrer:Destroy()
	end)
end

local function geklaut(spieler: Player, w: Wagen)
	local i = table.find(wagen, w)
	if not i then
		return
	end
	table.remove(wagen, i)
	w.zug:Destroy()
	w.dreh:Destroy()
	for _, d in w.modell:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = "Default"
			if d.Name == "Kugel" then
				d.CanCollide = true
			end
		end
	end
	wirfRaus(w)
	w.chassis.AssemblyLinearVelocity = Vector3.zero
	Fuhrpark.herrenlos(w.modell)
	Netz.sage(spieler, `„Hey, mein Auto!“ Der {w.modell.Name} gehört jetzt dir.`, "erfolg")
end

local function neuerWagen(abstand: number): boolean
	local von = math.random(#netz)
	local ort = netz[von].pos
	if naechsterSpieler(ort) < abstand then
		return false
	end
	for _, w in wagen do
		if (w.pos - ort).Magnitude < 60 then
			return false
		end
	end
	local nach = netz[von].nachbarn[math.random(#netz[von].nachbarn)]
	local richtung = flach(netz[nach].pos - ort).Unit
	local mitte = ort:Lerp(netz[nach].pos, 0.4) + Vector3.new(-richtung.Z, 0, richtung.X) * SPUR
	local pos = aufStrasse(mitte)

	local id, farbe = zufallsAuto()
	local w: Wagen
	local modell = Fuhrpark.stelle(id, farbe, "Fahrer rausziehen", function(spieler)
		geklaut(spieler, w)
	end)
	local chassis = modell.PrimaryPart :: BasePart

	-- Kein Humanoid: Der Fahrer ist nur an das Auto geklebt
	local fahrer = Figur.baue(Config.HautFarben[math.random(#Config.HautFarben)], Config.AnzugFarben[math.random(#Config.AnzugFarben)])
	fahrer.Name = "Fahrer"
	Figur.setzeHut(fahrer, Config.Huete[math.random(#Config.Huete - 1)].id)
	local wurzel = fahrer.PrimaryPart :: BasePart
	local sitz = modell:FindFirstChild("Fahrersitz") :: BasePart
	local versatz = CFrame.new(0, 1.75, 0)
	fahrer:PivotTo(sitz.CFrame * versatz)
	for _, d in fahrer:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			d.CanCollide = false
		end
	end
	local halter = Instance.new("Weld")
	halter.Name = "Halter"
	halter.Part0 = sitz
	halter.Part1 = wurzel
	halter.C0 = versatz
	halter.Parent = wurzel
	wurzel.Anchored = false
	fahrer:SetAttribute("Sitzt", true)
	fahrer.Parent = modell

	local griff = Instance.new("Attachment")
	griff.Name = "Lenkung"
	griff.Parent = chassis
	local zug = Instance.new("AlignPosition")
	zug.Mode = Enum.PositionAlignmentMode.OneAttachment
	zug.Attachment0 = griff
	zug.ApplyAtCenterOfMass = false
	zug.MaxForce = math.huge
	zug.MaxVelocity = 90
	zug.Responsiveness = 60
	zug.Parent = chassis
	local dreh = Instance.new("AlignOrientation")
	dreh.Mode = Enum.OrientationAlignmentMode.OneAttachment
	dreh.Attachment0 = griff
	dreh.MaxTorque = math.huge
	dreh.Responsiveness = 40
	dreh.Parent = chassis

	for _, d in modell:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = "Verkehr"
			if d.Name == "Kugel" then
				d.CanCollide = false -- schwebt geführt über der Fahrbahn, statt zu rollen
			end
		end
	end

	laufNr += 1
	w = {
		nr = laufNr, modell = modell, chassis = chassis, fahrer = fahrer, zug = zug, dreh = dreh,
		von = von, nach = nach, punkte = { pos }, pos = pos, richtung = richtung, hoehe = standhoehe(modell),
		tempo = 0, frei = true, wartet = 0,
	}
	plane(w)
	local cf = ziellage(w)
	modell:PivotTo(cf)
	;(zug :: any)["Position"] = cf.Position
	dreh.CFrame = cf
	modell.Parent = ordner
	pcall(function()
		chassis:SetNetworkOwner(nil)
	end)
	table.insert(wagen, w)
	return true
end

-- Ist vor dem Wagen Platz?
local function pruefeVorne(w: Wagen, fremde: { BasePart }): boolean
	local quer = Vector3.new(-w.richtung.Z, 0, w.richtung.X)
	local halb = w.chassis.Size.Z / 2
	local weit = halb + 7 + w.tempo * 0.45
	local function imWeg(ort: Vector3, seite: number, extra: number): boolean
		local ab = ort - w.pos
		local vorn = ab:Dot(w.richtung)
		return vorn > 0 and vorn < weit + extra and math.abs(ab:Dot(quer)) < seite and math.abs(ab.Y) < 9
	end
	for _, spieler in Players:GetPlayers() do
		local wurzel, h = Netz.wurzel(spieler), Netz.humanoid(spieler)
		if wurzel and h and not h.SeatPart then
			-- Wer schon neben dem stehenden Auto ist, soll in Ruhe einsteigen können
			if imWeg(wurzel.Position, 5, 0) or (w.tempo < 2 and (wurzel.Position - w.pos).Magnitude < 11) then
				return false
			end
		end
	end
	for _, teil in fremde do
		if imWeg(teil.Position, 5.5, teil.Size.Z / 2) then
			return false
		end
	end
	for _, v in wagen do
		if v ~= w and imWeg(v.pos, 4.5, v.chassis.Size.Z / 2) then
			local gleich = v.richtung:Dot(w.richtung)
			-- Hinterherfahren; an Kreuzungen hat die kleinere Nummer Vorfahrt; Gegenverkehr stört nicht
			if gleich > 0.5 or (gleich > -0.5 and v.nr < w.nr and w.wartet < 4) then
				return false
			end
		end
	end
	return true
end

local function wende(w: Wagen)
	w.von, w.nach = w.nach, w.von
	w.punkte = { w.pos }
	w.wartet = 0
	plane(w)
end

local function bewege(w: Wagen, dt: number)
	local ziel = if w.frei then Config.Verkehr.tempo else 0
	local naechster = w.punkte[2]
	if naechster and flach(naechster - w.pos).Magnitude > 0.1 and flach(naechster - w.pos).Unit:Dot(flach(w.richtung).Unit) < 0.93 then
		ziel = math.min(ziel, Config.Verkehr.tempo * 0.55)
	end
	w.tempo = if w.tempo < ziel then math.min(ziel, w.tempo + 16 * dt) else math.max(ziel, w.tempo - 60 * dt)

	local rest = w.tempo * dt
	while rest > 0 do
		while #w.punkte < 3 do
			plane(w)
		end
		local ab = w.punkte[2] - w.punkte[1]
		local bis = w.punkte[2] - w.pos
		if bis.Magnitude > rest then
			w.pos += bis.Unit * rest
			rest = 0
		else
			rest -= bis.Magnitude
			w.pos = w.punkte[2]
			table.remove(w.punkte, 1)
		end
		if ab.Magnitude > 0.05 then
			w.richtung = w.richtung:Lerp(ab.Unit, 1 - math.exp(-9 * dt)).Unit
		end
	end
	local cf = ziellage(w)
	;(w.zug :: any)["Position"] = cf.Position
	w.dreh.CFrame = cf
end

---------------------------------------------------------------- Garagen
type Platz = { ort: CFrame, modell: Model?, leerSeit: number }
Verkehr.garagen = {} :: { Platz }

local function fuelle(platz: Platz)
	local id, farbe = zufallsAuto()
	local modell: Model
	modell = Fuhrpark.stelle(id, farbe, "Auto klauen", function(spieler)
		(modell.PrimaryPart :: BasePart).Anchored = false
		platz.modell = nil
		platz.leerSeit = os.clock()
		Fuhrpark.herrenlos(modell)
		Netz.sage(spieler, `Geklaut! Der {modell.Name} gehört jetzt dir.`, "erfolg")
	end)
	local chassis = modell.PrimaryPart :: BasePart
	modell:PivotTo(platz.ort * CFrame.new(0, standhoehe(modell), 0))
	chassis.Anchored = true -- kostet so keine Rechenzeit, bis jemand einsteigt
	modell.Parent = ordner
	platz.modell = modell
end

---------------------------------------------------------------- Takt
function Verkehr.takt(dt: number)
	for i = #wagen, 1, -1 do
		if not wagen[i].modell.Parent then
			table.remove(wagen, i)
		end
	end
	-- Fahrzeuge der Spieler, die im Weg stehen könnten
	local fremde: { BasePart } = {}
	for _, m in Fuhrpark.alle() do
		local chassis = m.PrimaryPart
		if chassis and not chassis.Anchored then
			table.insert(fremde, chassis)
		end
	end
	for _, w in wagen do
		w.frei = pruefeVorne(w, fremde)
		w.wartet = if w.frei then 0 else w.wartet + dt
		if w.wartet > 12 then
			wende(w) -- Straße blockiert: umdrehen
		end
	end
	if #wagen < Config.Verkehr.anzahl then
		neuerWagen(180)
	end
	for _, platz in Verkehr.garagen do
		local cf = platz.ort
		if not platz.modell and os.clock() - platz.leerSeit > 90 and naechsterSpieler(cf.Position) > 90 then
			local besetzt = false
			for _, chassis in fremde do
				besetzt = besetzt or (chassis.Position - cf.Position).Magnitude < 22
			end
			if not besetzt then
				fuelle(platz)
			end
		end
	end
end

function Verkehr.starte()
	PhysicsService:RegisterCollisionGroup("Verkehr")
	-- Bot-Autos bremsen voreinander. Sollten sie sich doch berühren, verkeilt sich nichts.
	PhysicsService:CollisionGroupSetCollidable("Verkehr", "Verkehr", false)
	ladeNetz()
	local stadt = workspace:WaitForChild("Stadt")
	strassenStrahl.FilterDescendantsInstances = { stadt:WaitForChild("Strassen"), stadt:WaitForChild("Ueberland") }
	for _ = 1, Config.Verkehr.anzahl * 6 do
		if #wagen < Config.Verkehr.anzahl then
			neuerWagen(0)
		end
	end
	for _, ort in CollectionService:GetTagged("Garagenplatz") do
		local platz: Platz = { ort = (ort :: BasePart).CFrame, modell = nil, leerSeit = 0 }
		table.insert(Verkehr.garagen, platz)
		fuelle(platz)
	end
	RunService.Heartbeat:Connect(function(dt)
		for _, w in table.clone(wagen) do
			bewege(w, math.min(dt, 0.1))
		end
	end)
end

return Verkehr
