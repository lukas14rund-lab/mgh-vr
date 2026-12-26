--!strict
-- Bewegt alle Figuren mit Federn statt mit fertigen Animationen: daher das Wackeln.
-- Läuft auf jedem Gerät für alle Figuren, muss also nicht übertragen werden.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

type Feder = { x: number, v: number }
type Zustand = {
	wurzel: BasePart, motoren: { [string]: Motor6D },
	letzte: Vector3, tempo: Vector3, phase: number, zufall: number,
	neigung: Feder, seite: Feder, kopf: Feder, arme: Feder, huepf: Feder,
}

local Animator = {}
local figuren: { [Model]: Zustand } = {}

local function neueFeder(): Feder
	return { x = 0, v = 0 }
end

-- Unterdämpfte Feder: schwingt über das Ziel hinaus
local function feder(f: Feder, ziel: number, haerte: number, daempfung: number, dt: number): number
	f.v += ((ziel - f.x) * haerte - f.v * daempfung) * dt
	f.x += f.v * dt
	return f.x
end

local function richteEin(modell: Model): Zustand?
	local wurzel = modell:FindFirstChild("HumanoidRootPart")
	if not wurzel or not wurzel:IsA("BasePart") then
		return nil
	end
	local motoren: { [string]: Motor6D } = {}
	local anzahl = 0
	for _, d in modell:GetDescendants() do
		if d:IsA("Motor6D") then
			motoren[d.Name] = d
			anzahl += 1
		end
	end
	if anzahl < 6 then
		return nil
	end
	return {
		wurzel = wurzel, motoren = motoren, letzte = wurzel.Position, tempo = Vector3.zero,
		phase = 0, zufall = math.random() * 10,
		neigung = neueFeder(), seite = neueFeder(), kopf = neueFeder(), arme = neueFeder(), huepf = neueFeder(),
	}
end

local W = CFrame.Angles

local function bewege(modell: Model, z: Zustand, dt: number, zeit: number)
	local wurzel = z.wurzel
	local pos = wurzel.Position
	local roh = (pos - z.letzte) / dt
	z.letzte = pos
	if roh.Magnitude > 200 then
		roh = Vector3.zero -- versetzt worden
	end
	local vorher = z.tempo
	z.tempo = z.tempo:Lerp(roh, math.min(1, dt * 14))
	local lokal = wurzel.CFrame:VectorToObjectSpace(z.tempo)
	local schub = wurzel.CFrame:VectorToObjectSpace((z.tempo - vorher) / dt)

	local tempo = Vector2.new(lokal.X, lokal.Z).Magnitude
	local gang = math.clamp(tempo / 16, 0, 1)
	z.phase += tempo * dt * 0.62
	local s, t = math.sin(z.phase), zeit * 2 + z.zufall

	local h = modell:FindFirstChildOfClass("Humanoid")
	local sitzt = modell:GetAttribute("Sitzt") == true or (h ~= nil and h.Sit)
	local luft = h ~= nil and not sitzt and h.FloorMaterial == Enum.Material.Air
	local haelt = modell:GetAttribute("Haelt") == true or modell:GetAttribute("Greift") == true or modell:GetAttribute("Angelt") == true

	if sitzt then
		gang = 0
	end

	-- Körper lehnt sich gegen Beschleunigung und schwingt nach
	local neig = feder(z.neigung, math.clamp(lokal.Z * 0.012 + schub.Z * 0.006, -0.5, 0.5), 110, 6, dt)
	local seite = feder(z.seite, math.clamp(-schub.X * 0.006, -0.45, 0.45) + s * 0.16 * gang, 100, 6, dt)
	local kopf = feder(z.kopf, neig * 0.8, 70, 4, dt)
	local huepf = feder(z.huepf, math.clamp(lokal.Y * 0.012, -0.35, 0.35), 160, 7, dt)
	local armZiel = if haelt then 1.45 elseif luft then 2.7 elseif sitzt then 1.1 else 0
	local arme = feder(z.arme, armZiel, 90, 7, dt)

	local m = z.motoren
	local hoch = math.abs(s) * 0.28 * gang + math.sin(t) * 0.04 + huepf
	m.Rumpf.Transform = CFrame.new(0, hoch, 0) * W(neig, math.sin(z.phase) * 0.12 * gang, seite)
	m.Kopf.Transform = W(kopf, math.sin(t * 0.35) * 0.25 * (1 - gang), -seite * 1.3 + math.sin(t * 0.8) * 0.05)

	local schwung = s * 0.95 * gang * (if haelt or luft then 0.15 else 1)
	local flattern = if luft then math.sin(zeit * 22 + z.zufall) * 0.35 else 0
	local spreiz = 0.18 + math.abs(huepf) * 1.5 + (if haelt then -0.25 else gang * 0.15)
	m.ArmL.Transform = W(arme - schwung + flattern, 0, -spreiz + seite * 0.8)
	m.ArmR.Transform = W(arme + schwung - flattern, 0, spreiz + seite * 0.8)

	if sitzt then
		m.BeinL.Transform = W(1.4, 0, -0.12)
		m.BeinR.Transform = W(1.4, 0, 0.12)
	else
		local strampeln = if luft then math.sin(zeit * 13 + z.zufall) * 0.5 else 0
		-- Füße bleiben am Boden, obwohl der Rumpf hüpft
		m.BeinL.Transform = W(s * 0.95 * gang + strampeln - neig, 0, 0)
		m.BeinR.Transform = W(-s * 0.95 * gang - strampeln - neig, 0, 0)
	end
end

function Animator.starte()
	CollectionService:GetInstanceRemovedSignal("Figur"):Connect(function(m)
		figuren[m :: any] = nil
	end)
	local suche = 1
	RunService.Stepped:Connect(function(zeit, dtRoh)
		local dt = math.clamp(dtRoh, 1 / 240, 1 / 30)
		suche += dt
		if suche > 0.25 then
			suche = 0
			for _, m in CollectionService:GetTagged("Figur") do
				if m:IsA("Model") and not figuren[m] and m:IsDescendantOf(workspace) then
					local z = richteEin(m)
					if z then
						figuren[m] = z
					end
				end
			end
		end
		for m, z in figuren do
			if not z.wurzel:IsDescendantOf(workspace) then
				figuren[m] = nil
			elseif m:GetAttribute("Umgefallen") then
				z.letzte = z.wurzel.Position
			else
				bewege(m, z, dt, zeit)
			end
		end
	end)
end

return Animator
