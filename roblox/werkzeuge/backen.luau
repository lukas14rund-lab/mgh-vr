-- Lune-Skript: führt Welt.luau aus und legt die fertige Stadt in die Place-Datei.
-- Aufruf: lune run werkzeuge/backen.luau <datei.rbxl>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")

local datei = process.args[1]
local place = roblox.deserializePlace(fs.readFile(datei))

local geladen = {}
local function lade(name)
	if geladen[name] == nil then
		local umgebung: any = {}
		for schluessel, wert in roblox :: any do
			umgebung[schluessel] = wert
		end
		umgebung.script = { Parent = { Config = "Config", Figur = "Figur" } }
		umgebung.require = lade
		geladen[name] = luau.load(fs.readFile("src/shared/" .. name .. ".luau"), { debugName = name, environment = umgebung })()
	end
	return geladen[name]
end

local stadt = lade("Welt").baue()
stadt.Parent = place:GetService("Workspace")
fs.writeFile(datei, roblox.serializePlace(place))
print("Stadt gebacken:", #stadt:GetDescendants(), "Objekte")
