--!strict
-- Gegenstände in die Hand nehmen, ablegen, werfen.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))
local Netz = require(script.Parent.Netz)

local Greifen = {}

local gehalten: { [Player]: { teil: BasePart, griff: Weld } } = {}

function Greifen.haelt(spieler: Player): BasePart?
	local g = gehalten[spieler]
	return if g then g.teil else nil
end

function Greifen.lasse(spieler: Player, werfen: boolean?)
	local g = gehalten[spieler]
	if not g then
		return
	end
	gehalten[spieler] = nil
	if spieler.Character then
		spieler.Character:SetAttribute("Haelt", nil)
	end
	g.griff:Destroy()
	local teil = g.teil
	if not teil.Parent then
		return
	end
	teil:SetAttribute("Gehalten", nil)
	teil.Massless = false
	teil.CanCollide = true
	local wurzel = Netz.wurzel(spieler)
	if wurzel then
		pcall(function()
			teil:SetNetworkOwner(nil)
		end)
		local tempo = wurzel.AssemblyLinearVelocity
		if werfen then
			tempo += wurzel.CFrame.LookVector * Config.WurfTempo + Vector3.new(0, Config.WurfTempo * 0.5, 0)
		end
		teil.AssemblyLinearVelocity = tempo
	end
end

-- "geben" überspringt die Entfernungsprüfung (z. B. Pizza vom Bäcker)
function Greifen.nimm(spieler: Player, teil: BasePart, geben: boolean?): boolean
	local wurzel, figur, h = Netz.wurzel(spieler), spieler.Character, Netz.humanoid(spieler)
	if not wurzel or not figur or not h or h.Health <= 0 or figur:GetAttribute("Umgefallen") then
		return false
	end
	if not teil:IsDescendantOf(workspace) or not CollectionService:HasTag(teil, "Greifbar") or teil:GetAttribute("Gehalten") then
		return false
	end
	if not geben and (teil.Position - wurzel.Position).Magnitude > Config.GreifWeite + teil.Size.Magnitude / 2 + 3 then
		return false
	end
	Greifen.lasse(spieler)
	teil:SetAttribute("Gehalten", spieler.UserId)
	teil.Anchored = false
	teil.CanCollide = false
	teil.Massless = true
	local griff = Instance.new("Weld")
	griff.Name = "Griff"
	griff.Part0 = wurzel
	griff.Part1 = teil
	griff.C0 = CFrame.new(0, 0.4, -(1.5 + teil.Size.Z / 2))
	griff.Parent = teil
	gehalten[spieler] = { teil = teil, griff = griff }
	figur:SetAttribute("Haelt", true)
	return true
end

-- Räumt auf, wenn gehaltene Dinge verschwinden, und holt Verlorenes aus dem Meer zurück
function Greifen.takt()
	for spieler, g in gehalten do
		if not g.teil.Parent then
			gehalten[spieler] = nil
			if spieler.Character then
				spieler.Character:SetAttribute("Haelt", nil)
			end
		end
	end
	for _, teil in CollectionService:GetTagged("Greifbar") do
		local start = teil:GetAttribute("Start")
		if start and teil:IsA("BasePart") and not teil:GetAttribute("Gehalten") then
			local p = teil.Position
			if p.Y < -30 or math.max(math.abs(p.X), math.abs(p.Z)) > 1850 then
				teil.AssemblyLinearVelocity = Vector3.zero
				teil.CFrame = CFrame.new(start :: Vector3)
			end
		end
	end
end

return Greifen
