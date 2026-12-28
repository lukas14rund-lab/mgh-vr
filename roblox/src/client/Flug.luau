--!strict
-- Freies Fliegen der eigenen Figur, solange der Server das Attribut "Fliegt" gesetzt hat.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))

local Flug = {}
Flug.hinweis = nil :: ((string) -> ())?
local ich = Players.LocalPlayer
local fliegt: Humanoid? = nil
local hoch, runter = false, false
local blick = Vector3.zAxis

local function schalte(h: Humanoid?)
	if fliegt == h then
		return
	end
	if fliegt then
		fliegt.PlatformStand = false
		ContextActionService:UnbindAction("FlugHoch")
		ContextActionService:UnbindAction("FlugRunter")
	end
	fliegt = h
	hoch, runter = false, false
	if h then
		h.PlatformStand = true
		ContextActionService:BindActionAtPriority("FlugHoch", function(_, zustand)
			hoch = zustand == Enum.UserInputState.Begin
			return Enum.ContextActionResult.Sink
		end, true, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
		ContextActionService:SetTitle("FlugHoch", "Hoch")
		ContextActionService:BindActionAtPriority("FlugRunter", function(_, zustand)
			runter = zustand == Enum.UserInputState.Begin
			return Enum.ContextActionResult.Sink
		end, true, 3000, Enum.KeyCode.LeftShift, Enum.KeyCode.C)
		ContextActionService:SetTitle("FlugRunter", "Runter")
		if Flug.hinweis then
			Flug.hinweis("Du fliegst! Leertaste = hoch, Shift = runter")
		end
	end
end

function Flug.starte()
	RunService.Stepped:Connect(function(_, dt)
		local figur = ich.Character
		local h = figur and figur:FindFirstChildOfClass("Humanoid")
		local w = figur and figur:FindFirstChild("HumanoidRootPart")
		if not figur or not h or not w or not w:IsA("BasePart") or not figur:GetAttribute("Fliegt")
			or h.SeatPart or h.Health <= 0 or figur:GetAttribute("Umgefallen") then
			schalte(nil)
			return
		end
		schalte(h)
		local richtung = h.MoveDirection
		local steigt = (if hoch then 1 else 0) - (if runter then 1 else 0)
		if w.CFrame.Y > Config.FlugHoehe and steigt > 0 then
			steigt = 0
		end
		local soll = richtung * Config.OwnerFlugTempo + Vector3.new(0, steigt * Config.OwnerFlugTempo * 0.6, 0)
		local tempo = w.AssemblyLinearVelocity * Vector3.new(1, 0, 1) + Vector3.new(0, h:GetAttribute("Steigt") :: number? or 0, 0)
		tempo = tempo:Lerp(soll, math.min(1, dt * 7))
		h:SetAttribute("Steigt", tempo.Y)
		w.AssemblyLinearVelocity = tempo + Vector3.new(0, workspace.Gravity * dt / 2, 0)
		if richtung.Magnitude > 0.1 then
			blick = richtung.Unit
		end
		-- Zur Flugrichtung drehen und etwas nach vorn legen
		local ziel = CFrame.lookAlong(Vector3.zero, blick) * CFrame.Angles(-0.6 * richtung.Magnitude, 0, 0)
		local cf = w.CFrame
		w.CFrame = cf.Rotation:Lerp(ziel, math.min(1, dt * 8)) + cf.Position
		w.AssemblyAngularVelocity = Vector3.zero
	end)
end

return Flug
