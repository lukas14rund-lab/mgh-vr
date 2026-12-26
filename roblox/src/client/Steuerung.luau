--!strict
-- Greifen, Werfen, Umfallen, Trampoline und harte Landungen der eigenen Figur.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage:WaitForChild("Gemeinsam"):WaitForChild("Config"))
local Aktion = ReplicatedStorage:WaitForChild("Aktion") :: RemoteEvent

local Steuerung = {}
local ich = Players.LocalPlayer

local function wurzel(): BasePart?
	local w = ich.Character and ich.Character:FindFirstChild("HumanoidRootPart")
	return if w and w:IsA("BasePart") then w else nil
end

-- Nächster Gegenstand, bevorzugt vor der Figur
local function suche(): BasePart?
	local w = wurzel()
	if not w then
		return nil
	end
	local bestes: BasePart?, wertung = nil, math.huge
	for _, t in CollectionService:GetTagged("Greifbar") do
		if t:IsA("BasePart") and not t:GetAttribute("Gehalten") and t:IsDescendantOf(workspace) then
			local weg = t.Position - w.Position
			local weite = weg.Magnitude - t.Size.Magnitude / 2
			if weite < Config.GreifWeite then
				local vorn = if weg.Magnitude > 0.1 then weg.Unit:Dot(w.CFrame.LookVector) else 1
				local wert = weite - vorn * 4
				if wert < wertung then
					bestes, wertung = t, wert
				end
			end
		end
	end
	return bestes
end

function Steuerung.greifen()
	local figur = ich.Character
	if not figur then
		return
	end
	if figur:GetAttribute("Haelt") then
		Aktion:FireServer("loslassen")
		return
	end
	if figur:GetAttribute("Angelt") then
		Aktion:FireServer("anhauen")
		return
	end
	-- Arme sofort hochreißen, auch wenn nichts da ist
	figur:SetAttribute("Greift", true)
	task.delay(0.35, function()
		figur:SetAttribute("Greift", nil)
	end)
	local teil = suche()
	if teil then
		Aktion:FireServer("greifen", teil)
	end
end

function Steuerung.werfen()
	if ich.Character and ich.Character:GetAttribute("Haelt") then
		Aktion:FireServer("werfen")
	end
end

function Steuerung.umfallen()
	Aktion:FireServer("umfallen")
end

---------------------------------------------------------------- Umfallen
local LIMBS = { "Koerper", "Head", "ArmL", "ArmR", "BeinL", "BeinR" }

local function setzeKollision(figur: Model, schlaff: boolean)
	for _, name in LIMBS do
		local p = figur:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.CanCollide = schlaff
		end
	end
	local w = figur:FindFirstChild("HumanoidRootPart")
	if w and w:IsA("BasePart") then
		w.CanCollide = not schlaff
	end
end

local function neueFigur(figur: Model)
	local h = figur:WaitForChild("Humanoid") :: Humanoid
	local w = figur:WaitForChild("HumanoidRootPart") :: BasePart
	h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)

	figur:GetAttributeChangedSignal("Umgefallen"):Connect(function()
		if figur:GetAttribute("Umgefallen") then
			h.AutoRotate = false
			h:ChangeState(Enum.HumanoidStateType.Physics)
			setzeKollision(figur, true)
			w.AssemblyAngularVelocity += w.CFrame.RightVector * -5 + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 6
		else
			setzeKollision(figur, false)
			-- Aufrecht hinstellen, damit die Figur nicht im Boden steckt
			local blick = w.CFrame.LookVector
			local flach = Vector3.new(blick.X, 0, blick.Z)
			flach = if flach.Magnitude > 0.1 then flach.Unit else Vector3.zAxis
			figur:PivotTo(CFrame.lookAlong(w.Position + Vector3.new(0, 1.6, 0), flach))
			w.AssemblyAngularVelocity = Vector3.zero
			h.AutoRotate = true
			h:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)

	local fall = 0
	h.StateChanged:Connect(function(_, neu)
		if neu == Enum.HumanoidStateType.Landed and fall < -75 then
			Aktion:FireServer("gestuerzt")
		end
		if neu == Enum.HumanoidStateType.Landed or neu == Enum.HumanoidStateType.Swimming then
			fall = 0
		end
	end)
	local verbindung: RBXScriptConnection
	verbindung = RunService.Stepped:Connect(function()
		if not figur.Parent then
			verbindung:Disconnect()
			return
		end
		if figur:GetAttribute("Umgefallen") then
			-- Der Humanoid stellt Kollisionen gern zurück
			setzeKollision(figur, true)
			return
		end
		local y = w.AssemblyLinearVelocity.Y
		if y < -5 then
			fall = y
			-- Trampoline: rechtzeitig vor dem Aufprall abfedern
			for _, t in CollectionService:GetTagged("Trampolin") do
				local d = w.Position - (t :: BasePart).Position
				if math.abs(d.X) < 5 and math.abs(d.Z) < 5 and d.Y > 0 and d.Y < 3.6 - y * 0.03 then
					w.AssemblyLinearVelocity = Vector3.new(w.AssemblyLinearVelocity.X, math.clamp(-y * 1.15, 60, 105), w.AssemblyLinearVelocity.Z)
					h:ChangeState(Enum.HumanoidStateType.Freefall)
					fall = 0
				end
			end
		end
	end)
end

function Steuerung.stoss(stoss: Vector3)
	-- Kurz warten, bis die Figur wirklich schlaff ist
	task.delay(0.05, function()
		local w = wurzel()
		if w then
			w.AssemblyLinearVelocity = stoss
		end
	end)
end

function Steuerung.starte()
	if ich.Character then
		task.spawn(neueFigur, ich.Character)
	end
	ich.CharacterAdded:Connect(neueFigur)

	local function binde(name: string, tun: () -> (), ...: Enum.KeyCode | Enum.UserInputType)
		ContextActionService:BindAction(name, function(_, zustand)
			if zustand == Enum.UserInputState.Begin then
				tun()
			end
			return Enum.ContextActionResult.Pass
		end, false, ...)
	end
	binde("Greifen", Steuerung.greifen, Enum.KeyCode.F, Enum.KeyCode.ButtonR1)
	binde("Werfen", Steuerung.werfen, Enum.KeyCode.Q, Enum.KeyCode.ButtonL1)
	binde("Umfallen", Steuerung.umfallen, Enum.KeyCode.R, Enum.KeyCode.ButtonB)
	UserInputService.InputBegan:Connect(function(eingabe, verbraucht)
		if not verbraucht and eingabe.UserInputType == Enum.UserInputType.MouseButton1 then
			Steuerung.greifen()
		end
	end)
end

return Steuerung
