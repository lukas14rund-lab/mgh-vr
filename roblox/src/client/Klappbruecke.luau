--!strict
-- Zeigt die Klappbrücke: Flügel, Schranken, Ampeln und das Schiff folgen dem Zustand vom Server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))

local Klappbruecke = {}
local B = Config.Bruecke
local ROT, GRUEN = Color3.fromRGB(255, 60, 50), Color3.fromRGB(70, 220, 100)

type Teil = { p: BasePart, art: string, seite: number, zu: CFrame, angel: Vector3 }

local function sanft(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Wie weit offen (0..1) und wie weit die Schranken unten sind (0..1)
function Klappbruecke.stellung(zustand: string, dauer: number): (number, number)
	if zustand == "warnung" then
		return 0, sanft(dauer / 2)
	elseif zustand == "auf" then
		return sanft(dauer / B.klappen), 1
	elseif zustand == "offen" then
		return 1, 1
	elseif zustand == "ab" then
		return 1 - sanft(dauer / B.klappen), 1
	end
	return 0, 1 - sanft(dauer / 2)
end

function Klappbruecke.starte()
	local ordner = workspace:WaitForChild("Stadt"):WaitForChild("Klappbruecke")
	local mitte = ordner:GetAttribute("Mitte") :: Vector3
	local teile: { Teil } = {}
	for _, p in ordner:GetChildren() do
		local art = p:GetAttribute("Beweglich")
		if p:IsA("BasePart") and type(art) == "string" then
			table.insert(teile, {
				p = p, art = art, seite = p:GetAttribute("Seite") :: number, zu = p:GetAttribute("Zu") :: CFrame,
				angel = (p:GetAttribute("Angel") :: Vector3?) or mitte,
			})
		end
	end
	local glocke = Instance.new("Sound")
	glocke.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	glocke.PlaybackSpeed = 0.7
	glocke.Volume = 0.5
	glocke.Parent = SoundService
	local letzterTon = 0
	local letzte = ""

	RunService.Heartbeat:Connect(function()
		local zustand = tostring(ordner:GetAttribute("Zustand"))
		local jetzt = workspace:GetServerTimeNow()
		local dauer = jetzt - ((ordner:GetAttribute("Seit") :: number?) or 0)
		local offen, schranke = Klappbruecke.stellung(zustand, dauer)

		-- Das Schiff fährt durch, während die Brücke auf ist, jedes Mal in die andere Richtung
		local gesamt = B.klappen * 2 + B.offen
		local fahrt = if zustand == "auf" then dauer elseif zustand == "offen" then B.klappen + dauer elseif zustand == "ab" then B.klappen + B.offen + dauer else gesamt
		local hin = if ((ordner:GetAttribute("Runde") :: number?) or 0) % 2 == 1 then -1 else 1
		local weg = (sanft(fahrt / gesamt) * 2 - 1) * B.schiffsweg * hin

		-- Nur anfassen, was sich geändert hat
		local kennung = string.format("%.4f %.3f %.2f %s", offen, schranke, weg, zustand)
		if kennung ~= letzte then
			letzte = kennung
			for _, t in teile do
				if t.art == "Fluegel" then
					local dreh = CFrame.new(t.angel) * CFrame.Angles(0, 0, -t.seite * offen * B.winkel)
					t.p.CFrame = dreh * CFrame.new(-t.angel) * t.zu
				elseif t.art == "Schranke" then
					local dreh = CFrame.new(t.angel) * CFrame.Angles(t.seite * (1 - schranke) * 1.45, 0, 0)
					t.p.CFrame = dreh * CFrame.new(-t.angel) * t.zu
				elseif t.art == "Ampel" then
					t.p.Color = if zustand == "zu" then GRUEN else ROT
				elseif t.art == "Schiff" then
					-- Bug zeigt nach -Z
					local dreh = CFrame.new(t.angel + Vector3.new(0, 0, weg)) * CFrame.Angles(0, if hin > 0 then math.pi else 0, 0)
					t.p.CFrame = dreh * CFrame.new(-t.angel) * t.zu
				end
			end
		end

		local kamera = workspace.CurrentCamera
		if zustand == "warnung" and jetzt - letzterTon > 0.8 and kamera then
			letzterTon = jetzt
			local cf = kamera.CFrame
			local entfernt = (cf.Position - mitte).Magnitude
			if entfernt < 350 then
				glocke.Volume = 0.5 * (1 - entfernt / 350)
				glocke:Play()
			end
		end
	end)
end

return Klappbruecke
