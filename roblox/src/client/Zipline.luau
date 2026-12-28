--!strict
-- Zipline fahren: Die eigene Figur hängt am Seil und saust hinunter. Die anderen sehen das
-- über die normale Übertragung der Figur.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))

local Zipline = {}
Zipline.hinweis = nil :: ((string) -> ())?
local ich = Players.LocalPlayer
local STAND = 2.6 -- Wurzel der Figur über dem Boden
local HAENGT = 0.4 -- unterwegs etwas höher als im Stehen

type Fahrt = { figur: Model, wurzel: BasePart, h: Humanoid, von: Vector3, nach: Vector3, weg: number, tempo: number, griff: BasePart }
local fahrt: Fahrt? = nil

local function ende(angekommen: boolean)
	local f = fahrt
	if not f then
		return
	end
	fahrt = nil
	ContextActionService:UnbindAction("ZiplineLos")
	f.griff:Destroy()
	if f.figur.Parent then
		f.h.PlatformStand = false
		if angekommen then
			local vorn = (f.nach - f.von) * Vector3.new(1, 0, 1)
			f.wurzel.CFrame = CFrame.lookAlong(f.nach + Vector3.new(0, STAND, 0), vorn.Unit)
			f.wurzel.AssemblyLinearVelocity = Vector3.zero
			f.wurzel.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

function Zipline.fahre(start: BasePart)
	local figur = ich.Character
	local wurzel = figur and figur:FindFirstChild("HumanoidRootPart")
	local h = figur and figur:FindFirstChildOfClass("Humanoid")
	local von, nach = start:GetAttribute("Von"), start:GetAttribute("Nach")
	if fahrt or not figur or not h or not wurzel or not wurzel:IsA("BasePart") or typeof(von) ~= "Vector3" or typeof(nach) ~= "Vector3" then
		return
	end
	local griff = Instance.new("Part")
	griff.Name = "Griff"
	griff.Size = Vector3.new(3, 0.4, 0.4)
	griff.Color = Color3.fromRGB(255, 205, 80)
	griff.Anchored = true
	griff.CanCollide = false
	griff.CanQuery = false
	griff.CanTouch = false
	griff.Parent = workspace
	h.PlatformStand = true
	fahrt = { figur = figur, wurzel = wurzel, h = h, von = von, nach = nach, weg = 0, tempo = 15, griff = griff }
	ContextActionService:BindActionAtPriority("ZiplineLos", function(_, zustand)
		if zustand == Enum.UserInputState.Begin then
			ende(false)
		end
		return Enum.ContextActionResult.Sink
	end, true, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	ContextActionService:SetTitle("ZiplineLos", "Los")
	if Zipline.hinweis then
		Zipline.hinweis("Festhalten! Mit Springen lässt du los.")
	end
end

function Zipline.starte()
	RunService.Stepped:Connect(function(_, dtRoh)
		local f = fahrt
		if not f then
			return
		end
		if not f.figur:IsDescendantOf(workspace) or f.h.Health <= 0 or f.figur:GetAttribute("Umgefallen") then
			ende(false)
			return
		end
		local dt = math.min(dtRoh, 0.1)
		local strecke = f.nach - f.von
		local lang = strecke.Magnitude
		-- Schneller werden und vor dem Ziel rechtzeitig bremsen
		local hoechstens = math.min(Config.ZiplineTempo, 12 + math.sqrt(2 * 60 * (lang - f.weg)))
		f.tempo = math.min(f.tempo + 35 * dt, hoechstens)
		f.weg += f.tempo * dt
		if f.weg >= lang then
			ende(true)
			return
		end
		local vor = strecke.Unit
		local flach = (vor * Vector3.new(1, 0, 1)).Unit
		local ort = f.von + vor * f.weg
		local cf = CFrame.lookAlong(ort + Vector3.new(0, STAND + HAENGT, 0), flach)
		-- Leicht pendeln
		f.wurzel.CFrame = cf * CFrame.Angles(0.15, 0, math.sin(f.weg * 0.05) * 0.12)
		f.wurzel.AssemblyLinearVelocity = vor * f.tempo + Vector3.new(0, workspace.Gravity * dt / 2, 0)
		f.wurzel.AssemblyAngularVelocity = Vector3.zero
		f.griff.CFrame = CFrame.lookAlong(ort + Vector3.new(0, 7.7, 0), flach)
	end)
end

return Zipline
