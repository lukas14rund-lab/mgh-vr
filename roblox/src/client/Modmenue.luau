--!strict
-- Mod-Menü des Besitzers: Knopf oben neben dem Chat, dahinter ein Fenster mit sortierten Seiten.
-- Es erscheint nur, wenn der Server den Spieler als Besitzer meldet. Auch ausgeführt wird alles dort.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))
local Aktion = ReplicatedStorage:WaitForChild("Aktion") :: RemoteEvent

local Modmenue = {}
local ich = Players.LocalPlayer
local rgb = Color3.fromRGB
local TINTE, PAPIER, HELL = rgb(38, 42, 66), rgb(255, 250, 238), rgb(240, 231, 212)
local GRUEN, ROT, GOLD, BLAU = rgb(64, 170, 100), rgb(214, 70, 70), rgb(225, 160, 30), rgb(70, 130, 220)

local gui: ScreenGui? = nil

local function neu(klasse: string, werte: { [string]: any }, eltern: Instance?): any
	local o = Instance.new(klasse :: any) :: any
	for k, v in werte do
		o[k] = v
	end
	if eltern then
		o.Parent = eltern
	end
	return o
end
local function rund(an: Instance, radius: number)
	neu("UICorner", { CornerRadius = UDim.new(0, radius) }, an)
end
local function sende(was: string, mehr: { [string]: any }?)
	local w: { [string]: any } = mehr or {}
	w.was = was
	Aktion:FireServer("mod", w)
end

local function baue()
	local g = neu("ScreenGui", { Name = "Modmenue", ResetOnSpawn = false, DisplayOrder = 5, IgnoreGuiInset = true }) :: ScreenGui
	gui = g

	local auf = neu("TextButton", {
		Name = "ModKnopf", Text = "👑 Mod", BackgroundColor3 = GOLD, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.FredokaOne,
		TextSize = 18, Size = UDim2.fromOffset(92, 40), BorderSizePixel = 0,
	}, g)
	rund(auf, 20)
	local feld = neu("Frame", { Name = "Fenster", BackgroundColor3 = PAPIER, Visible = false, Size = UDim2.new(0.94, 0, 0.78, 0) }, g)
	rund(feld, 18)
	neu("UIStroke", { Color = GOLD, Thickness = 3 }, feld)
	neu("UISizeConstraint", { MaxSize = Vector2.new(540, 380) }, feld)

	-- Rechts neben Roblox-Knopf und Chat; der freie Bereich der oberen Leiste ändert sich je nach Gerät
	local function passeAn()
		local frei = GuiService.TopbarInset
		auf.Position = UDim2.fromOffset(frei.Min.X + 8, math.max(4, (frei.Min.Y + frei.Max.Y) / 2 - 20))
		feld.Position = UDim2.fromOffset(16, math.max(frei.Max.Y, 48) + 8)
	end
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(passeAn)
	passeAn()

	neu("TextLabel", {
		Text = "👑 Owner-Menü", BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextSize = 24, TextColor3 = TINTE,
		TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -80, 0, 40), Position = UDim2.fromOffset(16, 6),
	}, feld)
	local function schalte()
		feld.Visible = not feld.Visible
	end
	auf.Activated:Connect(schalte)
	local zu = neu("TextButton", {
		Text = "X", BackgroundColor3 = ROT, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.FredokaOne, TextSize = 18,
		Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -44, 0, 8), BorderSizePixel = 0,
	}, feld)
	rund(zu, 10)
	zu.Activated:Connect(schalte)

	local reiter = neu("Frame", { Name = "Reiter", BackgroundTransparency = 1, Size = UDim2.new(0, 122, 1, -60), Position = UDim2.fromOffset(12, 50) }, feld)
	neu("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, reiter)
	local inhalt = neu("ScrollingFrame", {
		Name = "Inhalt", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, -158, 1, -60), Position = UDim2.fromOffset(146, 50),
		ScrollBarThickness = 6, ScrollBarImageColor3 = TINTE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, feld)
	neu("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, inhalt)

	local reihe = 0
	local function gruppe(titel: string, knoepfe: { { any } })
		reihe += 1
		local zeilen = math.ceil(#knoepfe / 3)
		local f = neu("Frame", { BackgroundColor3 = HELL, Size = UDim2.new(1, -10, 0, 30 + zeilen * 42), LayoutOrder = reihe }, inhalt)
		rund(f, 12)
		neu("TextLabel", {
			Text = titel, BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextSize = 16, TextColor3 = TINTE,
			TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 2),
		}, f)
		for i, k in knoepfe do
			local b = neu("TextButton", {
				Name = k[1], Text = k[1], BackgroundColor3 = k[2], TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.FredokaOne, TextSize = 15,
				TextWrapped = true, BorderSizePixel = 0, Size = UDim2.new(1 / 3, -10, 0, 36),
				Position = UDim2.new((i - 1) % 3 / 3, 6, 0, 27 + (i - 1) // 3 * 42),
			}, f)
			rund(b, 10)
			b.Activated:Connect(function()
				k[3](b)
			end)
		end
	end

	local gewaehlt: Player = ich
	local zeige: (string) -> ()
	local GELD = { 100, 1000, 10000, 100000, 1000000 }
	local function geldKnoepfe(ziel: Player): { { any } }
		local liste: { { any } } = {}
		for _, m in GELD do
			table.insert(liste, { `+{m} $`, GRUEN, function()
				sende("geld", { ziel = ziel.UserId, menge = m })
			end })
		end
		return liste
	end

	local seiten: { [string]: () -> () } = {}
	seiten["🙂 Ich"] = function()
		gruppe("Geld für mich", geldKnoepfe(ich))
		gruppe("Fliegen", { { "Fliegen", BLAU, function()
			sende("fliegen")
		end } })
		local tempo: { { any } } = {}
		for _, t in { { "Normal", 1 }, { "Schnell", 2 }, { "Turbo", 4 } } do
			table.insert(tempo, { t[1], BLAU, function()
				sende("tempo", { menge = t[2] })
			end })
		end
		gruppe("Laufen und Springen", tempo)
		gruppe("Besitz", { { "Alles freischalten", GOLD, function()
			sende("alles")
		end } })
	end
	seiten["👥 Spieler"] = function()
		if not gewaehlt.Parent then
			gewaehlt = ich
		end
		local wahl: { { any } } = {}
		for _, s in Players:GetPlayers() do
			table.insert(wahl, { s.DisplayName, if s == gewaehlt then GOLD else TINTE, function()
				gewaehlt = s
				zeige("👥 Spieler")
			end })
		end
		gruppe("1. Spieler aussuchen", wahl)
		gruppe(`2. Geld für {gewaehlt.DisplayName}`, geldKnoepfe(gewaehlt))
		local nr = gewaehlt.UserId
		if gewaehlt ~= ich then
			gruppe("3. Was noch?", {
				{ "Zu ihm hin", BLAU, function()
					sende("hin", { ziel = nr })
				end },
				{ "Herholen", BLAU, function()
					sende("her", { ziel = nr })
				end },
				{ "Umwerfen", BLAU, function()
					sende("umwerfen", { ziel = nr })
				end },
				{ "Rauswerfen", ROT, function(b: TextButton)
					-- Zweimal drücken, damit es nicht aus Versehen passiert
					if b.Text == "Wirklich?" then
						sende("rauswerfen", { ziel = nr })
					else
						b.Text = "Wirklich?"
					end
				end },
			})
		end
	end
	seiten["🚗 Fahrzeuge"] = function()
		local liste: { { any } } = {}
		for _, f in Config.Fahrzeuge do
			table.insert(liste, { f.name, f.farbe:Lerp(TINTE, 0.25), function()
				sende("fahrzeug", { id = f.id })
			end })
		end
		gruppe("Sofort herrufen, kostenlos", liste)
	end
	seiten["📍 Orte"] = function()
		local liste: { { any } } = {}
		for i, o in Config.ModOrte do
			table.insert(liste, { o.name, BLAU, function()
				sende("ort", { nr = i })
			end })
		end
		gruppe("Hinbeamen", liste)
	end
	seiten["🌍 Welt"] = function()
		local liste: { { any } } = {}
		for _, z in { { "Morgen", 7 }, { "Mittag", 12 }, { "Nacht", 22 } } do
			table.insert(liste, { z[1], BLAU, function()
				sende("zeit", { menge = z[2] })
			end })
		end
		gruppe("Uhrzeit", liste)
		gruppe("Klappbrücke", { { "Hochklappen", BLAU, function()
			sende("bruecke")
		end } })
	end

	local offen = ""
	local reiterKnoepfe: { [string]: TextButton } = {}
	zeige = function(name: string)
		offen = name
		for _, k in inhalt:GetChildren() do
			if k:IsA("Frame") then
				k:Destroy()
			end
		end
		reihe = 0
		inhalt.CanvasPosition = Vector2.zero
		seiten[name]()
		for n, b in reiterKnoepfe do
			b.BackgroundColor3 = if n == name then GOLD else TINTE
		end
	end
	for i, name in { "🙂 Ich", "👥 Spieler", "🚗 Fahrzeuge", "📍 Orte", "🌍 Welt" } do
		local b = neu("TextButton", {
			Name = name, Text = name, BackgroundColor3 = TINTE, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.FredokaOne, TextSize = 15,
			Size = UDim2.new(1, 0, 0, 40), LayoutOrder = i, BorderSizePixel = 0,
		}, reiter)
		rund(b, 10)
		b.Activated:Connect(function()
			zeige(name)
		end)
		reiterKnoepfe[name] = b
	end
	zeige("🙂 Ich")

	-- Kommt oder geht jemand, stimmt die Spielerliste wieder
	local function neueListe()
		if offen == "👥 Spieler" then
			task.defer(zeige, offen)
		end
	end
	Players.PlayerAdded:Connect(neueListe)
	Players.PlayerRemoving:Connect(neueListe)

	RunService.Heartbeat:Connect(function()
		if feld.Visible and offen == "🙂 Ich" then
			local b = inhalt:FindFirstChild("Fliegen", true)
			if b and b:IsA("TextButton") then
				local an = ich.Character ~= nil and ich.Character:GetAttribute("Fliegt") == true
				b.Text = if an then "Fliegen: AN" else "Fliegen: AUS"
				b.BackgroundColor3 = if an then GRUEN else BLAU
			end
		end
	end)
	g.Parent = ich:WaitForChild("PlayerGui")
end

function Modmenue.profil(p: any)
	if p.besitzer == true and not gui then
		baue()
	end
end

return Modmenue
