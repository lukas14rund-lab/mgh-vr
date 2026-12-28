--!strict
-- Dinge, die echte Robux kosten (Game-Pässe). Wer einen Pass besitzt, weiß allein Roblox:
-- Der Besitz wird bei jedem Beitritt dort nachgefragt und nicht im Spielstand gespeichert.
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))
local Netz = require(script.Parent.Netz)

local Paesse = {}
Paesse.geaendert = nil :: ((Player) -> ())?

local besitz: { [Player]: { [string]: boolean } } = {}

local function merke(spieler: Player, id: string)
	if not spieler.Parent then
		return
	end
	local b = besitz[spieler] or {}
	besitz[spieler] = b
	if not b[id] then
		b[id] = true
		if Paesse.geaendert then
			Paesse.geaendert(spieler)
		end
	end
end

function Paesse.liste(spieler: Player): { [string]: boolean }
	return besitz[spieler] or {}
end

-- Fragt Roblox, ob der Spieler den Pass hat. Kann kurz warten.
function Paesse.hat(spieler: Player, def: Config.Fahrzeug): boolean
	if Paesse.liste(spieler)[def.id] then
		return true
	end
	local pass = def.passId or 0
	if pass == 0 then
		-- Noch kein Pass angelegt: In Studio darf man trotzdem probefliegen
		if RunService:IsStudio() then
			merke(spieler, def.id)
			return true
		end
		return false
	end
	local ok, hat = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(spieler.UserId, pass)
	end)
	if not ok then
		warn("[Wackelhausen] Pass konnte nicht geprüft werden:", hat)
		return false
	end
	if hat then
		merke(spieler, def.id)
	end
	return hat == true
end

-- Ohne Kauf freigeben, bis der Spieler geht (nur für den Besitzer des Spiels gedacht)
function Paesse.schenke(spieler: Player, id: string)
	merke(spieler, id)
end

function Paesse.lade(spieler: Player)
	for _, def in Config.Fahrzeuge do
		if def.robux then
			Paesse.hat(spieler, def)
		end
	end
end

function Paesse.kaufe(spieler: Player, def: Config.Fahrzeug)
	local pass = def.passId or 0
	if pass == 0 then
		Netz.sage(spieler, `{def.name}: gibt es bald zu kaufen!`)
		return
	end
	MarketplaceService:PromptGamePassPurchase(spieler, pass)
end

function Paesse.vergiss(spieler: Player)
	besitz[spieler] = nil
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(spieler: Player, pass: number, gekauft: boolean)
	if not gekauft then
		return
	end
	for _, def in Config.Fahrzeuge do
		if def.robux and def.passId == pass and pass ~= 0 then
			merke(spieler, def.id)
			Netz.sage(spieler, `{def.name} gehört jetzt dir! Drück auf „Rufen“ und flieg los.`, "erfolg")
		end
	end
end)

return Paesse
