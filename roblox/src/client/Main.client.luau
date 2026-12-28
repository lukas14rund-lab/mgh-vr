--!strict
-- Startpunkt auf dem Gerät des Spielers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Aktion = ReplicatedStorage:WaitForChild("Aktion") :: RemoteEvent
local Nachricht = ReplicatedStorage:WaitForChild("Nachricht") :: RemoteEvent
workspace:WaitForChild("Stadt")

local Animator = require(script.Parent.Animator)
local Fahren = require(script.Parent.Fahren)
local Karte = require(script.Parent.Karte)
local Flug = require(script.Parent.Flug)
local Klappbruecke = require(script.Parent.Klappbruecke)
local Modmenue = require(script.Parent.Modmenue)
local Oberflaeche = require(script.Parent.Oberflaeche)
local Steuerung = require(script.Parent.Steuerung)
local Umgebung = require(script.Parent.Umgebung)
local Zipline = require(script.Parent.Zipline)

Nachricht.OnClientEvent:Connect(function(art: string, daten: any)
	if art == "Profil" then
		Oberflaeche.profil(daten)
		Umgebung.profil(daten)
		Modmenue.profil(daten)
	elseif art == "Auftrag" then
		Oberflaeche.auftrag(daten)
		Umgebung.ziel(daten and daten.ziel)
		Karte.ziel(daten and daten.ziel)
	elseif art == "Hinweis" then
		Oberflaeche.hinweis(daten.text, daten.art)
	elseif art == "Laden" then
		Oberflaeche.oeffne(daten)
	elseif art == "Zipline" then
		if daten then
			Zipline.fahre(daten :: BasePart)
		end
	elseif art == "Stoss" then
		Steuerung.stoss(daten)
	end
end)

Fahren.hinweis = function(text)
	Oberflaeche.hinweis(text, "info")
end
Zipline.hinweis = Fahren.hinweis
Flug.hinweis = Fahren.hinweis
Animator.starte()
Fahren.starte()
Steuerung.starte()
Umgebung.starte()
Klappbruecke.starte()
Zipline.starte()
Flug.starte()
Oberflaeche.starte()
Aktion:FireServer("bereit")
Oberflaeche.hinweis("Willkommen in Wackelhausen! Bei ❓ steht, wie alles geht.", "info")
