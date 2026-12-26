--!strict
-- Fahrphysik: läuft beim Fahrer, die anderen sehen das Ergebnis über die normale Übertragung.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))

local Fahren = {}
local ich = Players.LocalPlayer
local strahl = RaycastParams.new()
strahl.FilterType = Enum.RaycastFilterType.Exclude

local function naehere(wert: number, ziel: number, schritt: number): number
	return if wert < ziel then math.min(wert + schritt, ziel) else math.max(wert - schritt, ziel)
end

local function fahre(sitz: VehicleSeat, dt: number)
	local modell = sitz.Parent
	local chassis = if modell and modell:IsA("Model") then modell.PrimaryPart else nil
	if not modell or not chassis then
		return
	end
	local def = Config.finde(Config.Fahrzeuge, tostring(modell:GetAttribute("Fahrzeug"))) :: Config.Fahrzeug?
	if not def then
		return
	end
	local cf = chassis.CFrame
	local dreh = chassis.AssemblyAngularVelocity

	strahl.FilterDescendantsInstances = { modell, ich.Character :: Instance }
	local boden = workspace:Raycast(cf.Position, -cf.UpVector * (def.rad * 2 + 2.2), strahl)
	-- Federt immer Richtung aufrecht, damit niemand auf dem Dach liegen bleibt
	local kippen = cf.UpVector:Cross(if boden then boden.Normal else Vector3.yAxis)
	if cf.UpVector.Y < -0.9 then
		kippen = cf.LookVector
	end
	dreh += kippen * (if boden then 14 else 9) * dt

	if boden then
		local v = cf:VectorToObjectSpace(chassis.AssemblyLinearVelocity)
		local gas = sitz.ThrottleFloat
		local vor = -v.Z
		local ziel = if gas >= 0 then gas * def.tempo else gas * def.tempo * 0.4
		local bremst = gas * vor < 0
		vor = naehere(vor, ziel, dt * (if bremst then def.schub * 2 elseif gas == 0 then def.schub * 0.6 else def.schub))
		local quer = v.X * math.exp(-7 * dt)
		chassis.AssemblyLinearVelocity = cf:VectorToWorldSpace(Vector3.new(quer, v.Y, -vor))
		-- Bei hohem Tempo weniger einschlagen
		local griff = math.clamp(vor / 14, -1, 1) / (1 + math.max(0, math.abs(vor) - 40) / 90)
		local soll = -sitz.SteerFloat * def.lenkung * griff
		dreh = Vector3.new(dreh.X * math.exp(-3 * dt), dreh.Y + (soll - dreh.Y) * math.min(1, dt * 9), dreh.Z * math.exp(-3 * dt))
	end
	chassis.AssemblyAngularVelocity = dreh
end

function Fahren.starte()
	RunService.Stepped:Connect(function(_, dt)
		local h = ich.Character and ich.Character:FindFirstChildOfClass("Humanoid")
		local sitz = h and h.SeatPart
		if sitz and sitz:IsA("VehicleSeat") then
			fahre(sitz, math.min(dt, 1 / 20))
		end
		-- Räder aller Fahrzeuge zur Schau drehen
		for _, m in CollectionService:GetTagged("Fahrzeug") do
			local chassis = m:IsA("Model") and m.PrimaryPart
			local lenk = m:FindFirstChild("Fahrersitz")
			if chassis and lenk and lenk:IsA("VehicleSeat") and m:IsDescendantOf(workspace) then
				local tempo = -chassis.CFrame:VectorToObjectSpace(chassis.AssemblyLinearVelocity).Z
				local rolle = ((m:GetAttribute("Rolle") :: number?) or 0) - tempo * dt / (m:GetAttribute("Radius") :: number)
				m:SetAttribute("Rolle", rolle % (math.pi * 2))
				for _, motor in chassis:GetChildren() do
					if motor:IsA("Motor6D") then
						local ein = if motor.Name == "Vorderrad" then -lenk.SteerFloat * 0.45 else 0
						motor.Transform = CFrame.Angles(0, ein, 0) * CFrame.Angles(rolle, 0, 0)
					end
				end
			end
		end
	end)
end

return Fahren
