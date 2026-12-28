--!strict
-- Klappbrücke zur Winterinsel: entscheidet, wann sie auf- und zugeht.
-- Bewegt werden die Teile auf jedem Gerät selbst (Client-Modul "Klappbruecke"), passend zur Serverzeit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))
local Fuhrpark = require(script.Parent.Fuhrpark)
local Netz = require(script.Parent.Netz)

local Klappbruecke = {}
local ordner = workspace:WaitForChild("Stadt"):WaitForChild("Klappbruecke")
local mitte = ordner:GetAttribute("Mitte") :: Vector3
local B = Config.Bruecke
local gewuenscht = false
local letzteWarnung = 0

local function zeit(): number
	return workspace:GetServerTimeNow()
end

local function setze(zustand: string)
	ordner:SetAttribute("Seit", zeit())
	ordner:SetAttribute("Zustand", zustand)
	-- Solange die Flügel nicht unten sind, ist die Durchfahrt dicht
	for _, p in ordner:GetChildren() do
		if p.Name == "Sperre" and p:IsA("BasePart") then
			p.CanCollide = zustand == "auf" or zustand == "offen" or zustand == "ab"
		end
	end
end
ordner:SetAttribute("Runde", 0)
setze("zu")

local function aufBruecke(ort: Vector3): boolean
	return math.abs(ort.X - mitte.X) < 45 and math.abs(ort.Z - mitte.Z) < 14 and ort.Y > mitte.Y - 3 and ort.Y < mitte.Y + 25
end

-- Ist zwischen den Schranken noch jemand?
local function raeume(dauer: number): boolean
	local frei = true
	local mahnen = zeit() - letzteWarnung > 4
	for _, spieler in Players:GetPlayers() do
		local wurzel = Netz.wurzel(spieler)
		if wurzel and aufBruecke(wurzel.Position) then
			frei = false
			if mahnen then
				letzteWarnung = zeit()
				Netz.sage(spieler, "Die Brücke geht gleich hoch. Fahr schnell runter!", "fehler")
			end
		end
	end
	for _, m in Fuhrpark.alle() do
		local chassis = m.PrimaryPart
		if chassis and aufBruecke(chassis.Position) then
			local sitz = m:FindFirstChild("Fahrersitz")
			if dauer > 12 and sitz and sitz:IsA("VehicleSeat") and not sitz.Occupant then
				m:Destroy() -- verlassenes Auto blockiert die Brücke nicht ewig
			else
				frei = false
			end
		end
	end
	return frei
end

function Klappbruecke.wunsch(spieler: Player)
	if ordner:GetAttribute("Zustand") == "zu" then
		gewuenscht = true
		Netz.sage(spieler, "Die Brücke geht gleich hoch!")
	else
		Netz.sage(spieler, "Die Brücke bewegt sich schon. Gleich ist sie wieder unten.")
	end
end

function Klappbruecke.takt()
	local zustand = ordner:GetAttribute("Zustand")
	local dauer = zeit() - (ordner:GetAttribute("Seit") :: number)
	if zustand == "zu" then
		if dauer > B.zu or (gewuenscht and dauer > 3) then
			gewuenscht = false
			setze("warnung")
		end
	elseif zustand == "warnung" then
		if dauer > B.warnung and raeume(dauer) then
			ordner:SetAttribute("Runde", (ordner:GetAttribute("Runde") :: number) + 1)
			setze("auf")
		end
	elseif zustand == "auf" and dauer > B.klappen then
		setze("offen")
	elseif zustand == "offen" and dauer > B.offen then
		setze("ab")
	elseif zustand == "ab" and dauer > B.klappen then
		setze("zu")
	end
end

return Klappbruecke
