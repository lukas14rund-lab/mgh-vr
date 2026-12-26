--!strict
-- Die zwei Leitungen zwischen Server und Spieler.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Netz = {}

Netz.Aktion = Instance.new("RemoteEvent") -- Client -> Server: (name, ...)
Netz.Aktion.Name = "Aktion"
Netz.Aktion.Parent = ReplicatedStorage
Netz.Nachricht = Instance.new("RemoteEvent") -- Server -> Client: (art, daten)
Netz.Nachricht.Name = "Nachricht"
Netz.Nachricht.Parent = ReplicatedStorage

function Netz.sage(spieler: Player, text: string, art: string?)
	Netz.Nachricht:FireClient(spieler, "Hinweis", { text = text, art = art or "info" })
end

function Netz.wurzel(spieler: Player): BasePart?
	local figur = spieler.Character
	local teil = figur and figur:FindFirstChild("HumanoidRootPart")
	return if teil and teil:IsA("BasePart") then teil else nil
end

function Netz.humanoid(spieler: Player): Humanoid?
	local figur = spieler.Character
	return if figur then figur:FindFirstChildOfClass("Humanoid") else nil
end

return Netz
