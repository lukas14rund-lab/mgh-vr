--!strict
-- Fahrzeuge herbeirufen, einsteigen, Zusammenstöße.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Gemeinsam = ReplicatedStorage:WaitForChild("Gemeinsam")
local Fahrzeuge = require(Gemeinsam:WaitForChild("Fahrzeuge"))
local Netz = require(script.Parent.Netz)

local Fuhrpark = {}
Fuhrpark.umwerfen = nil :: ((Player, Vector3?) -> ())?

-- Darauf darf ein Fahrzeug immer stehen
local BODEN: { [string]: boolean } = { Huegel = true, Strasse = true, Kurve = true, Fahrbahn = true, Fussweg = true, Fusswegkurve = true, Boeschung = true, Einfahrt = true, Garagenboden = true, Wiese = true, Gehweg = true, Grundstueck = true, Bruecke = true, Fluegel = true, Platz = true, See = true, Ufer = true }

local ordner = Instance.new("Folder")
ordner.Name = "Fahrzeuge"
ordner.Parent = workspace

local wagen: { [Player]: Model } = {}
-- Geklaute Autos gehören niemandem fest und verschwinden, wenn sie lange leer herumstehen
local geklaute: { [Model]: number } = {}
local letzterRuf: { [Player]: number } = {}

function Fuhrpark.entferne(spieler: Player)
	local alt = wagen[spieler]
	if alt then
		wagen[spieler] = nil
		alt:Destroy()
	end
end

function Fuhrpark.vergiss(spieler: Player)
	Fuhrpark.entferne(spieler)
	letzterRuf[spieler] = nil
end

-- Fahrzeug, in dem der Spieler am Steuer sitzt
function Fuhrpark.faehrt(spieler: Player): Model?
	local h = Netz.humanoid(spieler)
	local sitz = h and h.SeatPart
	if sitz and sitz:IsA("VehicleSeat") then
		local m = sitz.Parent
		return if m and m:IsA("Model") then m else nil
	end
	return nil
end

local function einsteigeKnopf(sitz: Seat | VehicleSeat, text: string, name: string, beimKlauen: ((Player) -> ())?)
	local k = Instance.new("ProximityPrompt")
	k.ObjectText = name
	k.ActionText = text
	k.MaxActivationDistance = 10
	k.RequiresLineOfSight = false
	k.Parent = sitz
	k.Triggered:Connect(function(spieler)
		local h = Netz.humanoid(spieler)
		local figur = spieler.Character
		if h and figur and not sitz.Occupant and not h.SeatPart and not figur:GetAttribute("Umgefallen") then
			local vorher = beimKlauen
			if vorher then
				beimKlauen = nil
				local modell = sitz.Parent :: Model
				k.ActionText = "Einsteigen"
				k.HoldDuration = 0
				local mit = modell:FindFirstChild("Beifahrersitz")
				local mitKnopf = mit and mit:FindFirstChildOfClass("ProximityPrompt")
				if mitKnopf then
					mitKnopf.Enabled = true
				end
				vorher(spieler)
			end
			(sitz :: any):Sit(h)
		end
	end)
	sitz:GetPropertyChangedSignal("Occupant"):Connect(function()
		k.Enabled = sitz.Occupant == nil
	end)
end

-- Rüstet ein Fahrzeug mit Knöpfen, Fahrphysik und Zusammenstößen aus
-- beimKlauen läuft einmal, bevor der erste Spieler auf den Fahrersitz kommt
local function ruesteAus(modell: Model, beimKlauen: ((Player) -> ())?)
	local chassis = modell.PrimaryPart :: BasePart
	local sitz = modell:FindFirstChild("Fahrersitz") :: VehicleSeat
	einsteigeKnopf(sitz, "Einsteigen", modell.Name, beimKlauen)
	local mit = modell:FindFirstChild("Beifahrersitz")
	if mit and mit:IsA("Seat") then
		einsteigeKnopf(mit, "Mitfahren", modell.Name)
	end

	sitz:GetPropertyChangedSignal("Occupant"):Connect(function()
		local fahrer = if sitz.Occupant then Players:GetPlayerFromCharacter(sitz.Occupant.Parent :: Model) else nil
		-- Mit Fahrer gleiten die Kugeln, ohne Fahrer bremsen sie
		for _, p in modell:GetChildren() do
			if p.Name == "Kugel" and p:IsA("BasePart") then
				p.CustomPhysicalProperties = PhysicalProperties.new(0.7, if fahrer then 0 else 1, 0, if fahrer then 100 else 1, 1)
			end
		end
		pcall(function()
			if fahrer then
				chassis:SetNetworkOwner(fahrer)
			else
				chassis:SetNetworkOwnershipAuto()
			end
		end)
	end)

	chassis.Touched:Connect(function(treffer)
		local figur = treffer.Parent
		local opfer = if figur and figur:IsA("Model") then Players:GetPlayerFromCharacter(figur) else nil
		local tempo = chassis.AssemblyLinearVelocity
		if opfer and tempo.Magnitude > 28 and Fuhrpark.umwerfen then
			local oh = Netz.humanoid(opfer)
			if oh and not oh.SeatPart then
				Fuhrpark.umwerfen(opfer, tempo * 0.6 + Vector3.new(0, 35, 0))
			end
		end
	end)
end

-- Fahrzeug für den Verkehr oder eine Garage; Platz und Elternteil setzt der Aufrufer
function Fuhrpark.stelle(id: string, farbe: Color3, text: string, beimKlauen: (Player) -> ()): Model
	local modell = Fahrzeuge.baue(id, farbe)
	ruesteAus(modell, beimKlauen)
	local sitz = modell:FindFirstChild("Fahrersitz")
	local knopf = sitz and sitz:FindFirstChildOfClass("ProximityPrompt")
	if knopf then
		knopf.ActionText = text
		knopf.HoldDuration = 0.4
	end
	local mit = modell:FindFirstChild("Beifahrersitz")
	local mitKnopf = mit and mit:FindFirstChildOfClass("ProximityPrompt")
	if mitKnopf then
		mitKnopf.Enabled = false -- erst nach dem Klauen
	end
	return modell
end

function Fuhrpark.herrenlos(modell: Model)
	modell.Parent = ordner
	geklaute[modell] = os.clock()
end

function Fuhrpark.alle(): { Model }
	local liste: { Model } = {}
	for _, m in ordner:GetChildren() do
		if m:IsA("Model") then
			table.insert(liste, m)
		end
	end
	return liste
end

function Fuhrpark.rufe(spieler: Player, id: string)
	local wurzel, h = Netz.wurzel(spieler), Netz.humanoid(spieler)
	if not wurzel or not h then
		return
	end
	local jetzt = os.clock()
	if jetzt - (letzterRuf[spieler] or -10) < 2 then
		return
	end
	if h.SeatPart then
		Netz.sage(spieler, "Steig erst aus.", "fehler")
		return
	end
	local modell = Fahrzeuge.baue(id)
	local chassis = modell.PrimaryPart :: BasePart
	local vorn = wurzel.CFrame.LookVector
	local flach = Vector3.new(vorn.X, 0, vorn.Z)
	flach = if flach.Magnitude > 0.1 then flach.Unit else Vector3.zAxis
	local groesse = chassis.Size
	local mitte = wurzel.Position + flach * (groesse.X / 2 + 4)
	local radius = modell:GetAttribute("Radius") :: number
	-- Quer vor den Spieler stellen
	-- Boden an der Stelle suchen, damit es auch am Hang passt
	local suche = RaycastParams.new()
	suche.FilterType = Enum.RaycastFilterType.Exclude
	suche.FilterDescendantsInstances = if wagen[spieler] then { spieler.Character :: Instance, wagen[spieler] } else { spieler.Character :: Instance }
	suche.RespectCanCollide = true
	local oben = Vector3.new(mitte.X, wurzel.Position.Y + 6, mitte.Z)
	local boden = workspace:Raycast(oben, Vector3.new(0, -30, 0), suche)
	local bodenY = if boden then boden.Position.Y else wurzel.Position.Y - 2.5
	local hoehe = bodenY + radius * 2 + 1.6
	local ziel = CFrame.lookAlong(Vector3.new(mitte.X, hoehe, mitte.Z), flach:Cross(Vector3.yAxis))

	local filter = OverlapParams.new()
	filter.FilterType = Enum.RaycastFilterType.Exclude
	local ausser: { Instance } = { spieler.Character :: Instance }
	if wagen[spieler] then
		table.insert(ausser, wagen[spieler])
	end
	filter.FilterDescendantsInstances = ausser
	for _, p in workspace:GetPartBoundsInBox(ziel * CFrame.new(0, 1.5, 0), groesse + Vector3.new(0, 1, 0), filter) do
		if p.CanCollide and not BODEN[p.Name] then
			modell:Destroy()
			Netz.sage(spieler, "Hier ist kein Platz für dein Fahrzeug.", "fehler")
			return
		end
	end

	letzterRuf[spieler] = jetzt
	Fuhrpark.entferne(spieler)
	modell:SetAttribute("Besitzer", spieler.UserId)
	modell:PivotTo(ziel)
	modell.Parent = ordner
	wagen[spieler] = modell
	ruesteAus(modell)
end

function Fuhrpark.takt()
	for spieler, m in wagen do
		local chassis = m.PrimaryPart
		if not m.Parent or not chassis or chassis.Position.Y < -40 then
			Fuhrpark.entferne(spieler)
		end
	end
	for m, zuletzt in geklaute do
		local chassis = m.PrimaryPart
		if not m.Parent or not chassis or chassis.Position.Y < -40 then
			geklaute[m] = nil
			m:Destroy()
			continue
		end
		local benutzt = false
		for _, spieler in Players:GetPlayers() do
			local wurzel = Netz.wurzel(spieler)
			benutzt = benutzt or (wurzel ~= nil and (wurzel.Position - chassis.Position).Magnitude < 100)
		end
		if benutzt then
			geklaute[m] = os.clock()
		elseif os.clock() - zuletzt > 120 then
			geklaute[m] = nil
			m:Destroy()
		end
	end
end

return Fuhrpark
