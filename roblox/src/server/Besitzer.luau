--!strict
-- Rechte für den Besitzer des Spiels: Schild über dem Kopf und Mod-Menü.
-- Besitzer ist, wer das Spiel bei Roblox veröffentlicht hat. Alles wird hier auf dem Server geprüft,
-- ein veränderter Client eines anderen Spielers erreicht also nichts.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))
local Daten = require(script.Parent.Daten)
local Fuhrpark = require(script.Parent.Fuhrpark)
local Klappbruecke = require(script.Parent.Klappbruecke)
local Netz = require(script.Parent.Netz)
local Paesse = require(script.Parent.Paesse)

local Besitzer = {}
local GELD_GRENZE = 1000000000
local bekannt: { [Player]: boolean } = {}

function Besitzer.ist(spieler: Player): boolean
	local schon = bekannt[spieler]
	if schon ~= nil then
		return schon
	end
	local ja = false
	if game.CreatorId == 0 then
		-- Noch nie veröffentlicht: Dann läuft es nur in Studio beim Entwickler selbst
		ja = RunService:IsStudio()
	elseif game.CreatorType == Enum.CreatorType.Group then
		local ok, rang = pcall(function()
			return spieler:GetRankInGroup(game.CreatorId)
		end)
		if not ok then
			return false -- später noch einmal fragen
		end
		ja = rang == 255
	else
		ja = spieler.UserId == game.CreatorId
	end
	bekannt[spieler] = ja
	return ja
end

function Besitzer.vergiss(spieler: Player)
	bekannt[spieler] = nil
end

-- "OWNER" über dem Namen, für alle sichtbar
function Besitzer.schild(spieler: Player)
	local kopf = spieler.Character and spieler.Character:FindFirstChild("Head")
	if not kopf or not Besitzer.ist(spieler) then
		return
	end
	local tafel = Instance.new("BillboardGui")
	tafel.Name = "OwnerSchild"
	tafel.Size = UDim2.fromOffset(150, 34)
	tafel.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
	tafel.MaxDistance = 150
	tafel.Adornee = kopf :: BasePart
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.Text = "👑 OWNER"
	t.TextSize = 24
	t.TextColor3 = Color3.fromRGB(255, 205, 50)
	t.TextStrokeColor3 = Color3.fromRGB(60, 35, 0)
	t.TextStrokeTransparency = 0
	t.Parent = tafel
	tafel.Parent = kopf
end

local function finde(nr: any): Player?
	for _, s in Players:GetPlayers() do
		if s.UserId == nr then
			return s
		end
	end
	return nil
end

-- Freie Stelle auf dem Boden
local function stelleAuf(x: number, z: number): Vector3
	local strahl = RaycastParams.new()
	strahl.RespectCanCollide = true
	local boden = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -230, 0), strahl)
	return (if boden then boden.Position else Vector3.new(x, 5, z)) + Vector3.new(0, 3, 0)
end

local function versetze(spieler: Player, ort: Vector3): boolean
	local figur, h = spieler.Character, Netz.humanoid(spieler)
	if not figur or not h then
		return false
	end
	if h.SeatPart then
		return false
	end
	figur:PivotTo(CFrame.new(ort))
	return true
end

local tun: { [string]: (Player, any) -> () } = {}

tun.geld = function(ich, w)
	local ziel, menge = finde(w.ziel), w.menge
	local profil = ziel and Daten.hole(ziel)
	if not ziel or not profil or type(menge) ~= "number" or menge ~= menge or menge < 1 or menge > 1000000 then
		return
	end
	menge = math.floor(math.min(menge, GELD_GRENZE - profil.geld))
	if menge < 1 then
		return
	end
	Daten.gib(ziel, menge)
	Netz.sage(ziel, `+{menge} $`, "geld")
	if ziel ~= ich then
		Netz.sage(ziel, `{ich.DisplayName} hat dir Geld geschenkt!`, "erfolg")
		Netz.sage(ich, `{ziel.DisplayName} hat {menge} $ bekommen.`, "erfolg")
	end
end
tun.fliegen = function(ich: Player)
	local figur = ich.Character
	if figur then
		local an = not figur:GetAttribute("Fliegt")
		figur:SetAttribute("Fliegt", if an then true else nil)
	end
end
tun.tempo = function(ich, w)
	local h = Netz.humanoid(ich)
	if h and type(w.menge) == "number" and w.menge >= 1 and w.menge <= 5 then
		h.WalkSpeed = Config.LaufTempo * w.menge
		h.JumpHeight = Config.SprungHoehe * w.menge
	end
end
tun.alles = function(ich)
	local p = Daten.hole(ich)
	if not p then
		return
	end
	for _, f in Config.Fahrzeuge do
		if f.robux then
			Paesse.schenke(ich, f.id) -- gilt bis zum Verlassen, wird nicht gespeichert
		else
			p.fahrzeuge[f.id] = true
		end
	end
	for _, h in Config.Huete do
		if h.preis > 0 then
			p.huete[h.id] = true
		end
	end
	for _, h in Config.Haeuser do
		p.haeuser[h.id] = true
	end
	Daten.geaendert:Fire(ich)
	Netz.sage(ich, "Alle Fahrzeuge, Hüte und Häuser gehören dir!", "erfolg")
end
tun.fahrzeug = function(ich, w)
	local def = if type(w.id) == "string" then Config.finde(Config.Fahrzeuge, w.id) :: Config.Fahrzeug? else nil
	if def then
		Fuhrpark.rufe(ich, def.id)
	end
end
tun.ort = function(ich, w)
	local o = if type(w.nr) == "number" then Config.ModOrte[w.nr] else nil
	if o and not versetze(ich, stelleAuf(o.x, o.z)) then
		Netz.sage(ich, "Steig erst aus.", "fehler")
	end
end
tun.hin = function(ich, w)
	local ziel = finde(w.ziel)
	local wurzel = ziel and ziel ~= ich and Netz.wurzel(ziel)
	if wurzel and not versetze(ich, wurzel.Position + Vector3.new(4, 1, 0)) then
		Netz.sage(ich, "Steig erst aus.", "fehler")
	end
end
tun.her = function(ich, w)
	local ziel, wurzel = finde(w.ziel), Netz.wurzel(ich)
	if ziel and ziel ~= ich and wurzel and not versetze(ziel, wurzel.Position + Vector3.new(4, 1, 0)) then
		Netz.sage(ich, `{ziel.DisplayName} sitzt gerade in einem Fahrzeug.`, "fehler")
	end
end
tun.umwerfen = function(_, w)
	local ziel = finde(w.ziel)
	if ziel and Fuhrpark.umwerfen then
		Fuhrpark.umwerfen(ziel, Vector3.new(0, 45, 0))
	end
end
tun.rauswerfen = function(ich, w)
	local ziel = finde(w.ziel)
	if ziel and ziel ~= ich then
		ziel:Kick("Der Owner hat dich aus dem Spiel genommen.")
		Netz.sage(ich, `{ziel.DisplayName} ist raus.`)
	end
end
tun.zeit = function(_, w)
	if type(w.menge) == "number" and w.menge >= 0 and w.menge < 24 then
		Lighting.ClockTime = w.menge
	end
end
tun.bruecke = function(ich)
	Klappbruecke.wunsch(ich)
end

function Besitzer.tue(spieler: Player, wunsch: any)
	if type(wunsch) ~= "table" or type(wunsch.was) ~= "string" or not Besitzer.ist(spieler) then
		return
	end
	local f = tun[wunsch.was]
	if f then
		f(spieler, wunsch)
	end
end

return Besitzer
