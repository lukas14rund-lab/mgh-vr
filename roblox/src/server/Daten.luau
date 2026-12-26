--!strict
-- Spielstände: laden, speichern, Geld buchen.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))

export type Profil = {
	geld: number,
	fahrzeuge: { [string]: boolean },
	huete: { [string]: boolean },
	haeuser: { [string]: boolean },
	enten: { [string]: boolean },
	hut: string, haut: number, anzug: number, zuhause: string,
}

local Daten = {}
Daten.geaendert = Instance.new("BindableEvent") -- feuert mit (spieler)

local profile: { [Player]: Profil } = {}
local speicherbar: { [Player]: boolean } = {}

local speicher: DataStore? = nil
do
	local ok, ergebnis = pcall(function()
		return DataStoreService:GetDataStore("Spielstand_v1")
	end)
	if ok then
		speicher = ergebnis
	else
		warn("[Wackelhausen] Speichern ist hier nicht verfügbar (Spiel erst veröffentlichen):", ergebnis)
	end
end

local function neu(): Profil
	return {
		geld = Config.StartGeld,
		fahrzeuge = { roller = true }, huete = {}, haeuser = {}, enten = {},
		hut = "", haut = math.random(#Config.HautFarben), anzug = math.random(#Config.AnzugFarben), zuhause = "",
	}
end

function Daten.lade(spieler: Player): Profil
	local profil = neu()
	local s = speicher
	if s then
		for versuch = 1, 3 do
			local ok, alt = pcall(function()
				return s:GetAsync("s_" .. spieler.UserId)
			end)
			if ok then
				if type(alt) == "table" then
					for schluessel, wert in pairs(profil :: any) do
						if type(alt[schluessel]) == type(wert) then
							(profil :: any)[schluessel] = alt[schluessel]
						end
					end
				end
				-- Nur speichern, wenn das Laden geklappt hat: sonst ginge der alte Stand verloren
				speicherbar[spieler] = true
				break
			end
			warn("[Wackelhausen] Laden fehlgeschlagen:", alt)
			if versuch < 3 then
				task.wait(1)
			end
		end
	end
	if spieler.Parent then
		profile[spieler] = profil
	end
	return profil
end

function Daten.hole(spieler: Player): Profil?
	return profile[spieler]
end

function Daten.speichere(spieler: Player)
	local profil, s = profile[spieler], speicher
	if not profil or not s or not speicherbar[spieler] then
		return
	end
	local ok, fehler = pcall(function()
		s:SetAsync("s_" .. spieler.UserId, profil)
	end)
	if not ok then
		warn("[Wackelhausen] Speichern fehlgeschlagen:", fehler)
	end
end

function Daten.vergiss(spieler: Player)
	profile[spieler] = nil
	speicherbar[spieler] = nil
end

function Daten.gib(spieler: Player, betrag: number)
	local profil = profile[spieler]
	if profil then
		profil.geld += math.floor(betrag)
		Daten.geaendert:Fire(spieler)
	end
end

function Daten.zahle(spieler: Player, betrag: number): boolean
	local profil = profile[spieler]
	if not profil or profil.geld < betrag then
		return false
	end
	profil.geld -= betrag
	Daten.geaendert:Fire(spieler)
	return true
end

return Daten
