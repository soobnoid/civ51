-- civ51: makes map scripts give the same map on every build of the game.
--
-- In multiplayer each machine makes the map for itself and expects the same
-- result. The stock scripts pass fractions to engine functions that take whole
-- numbers, such as BuildRidges(numPlates * 2 / 3). The 64-bit Mac build cuts a
-- fraction off, while the 32-bit Windows and Linux builds round it, so players
-- started in different places. Here every number is rounded before the engine
-- sees it.
--
-- tools/make-dlc.js puts this in front of a copy of MapmakerUtilities.lua,
-- which every stock map script loads. It only replaces the names Map and
-- Fractal as the map script sees them. The rest of the game keeps its own.
if CIV51_MAP_ROUNDING == nil and Map ~= nil and Fractal ~= nil then
	CIV51_MAP_ROUNDING = true
	local floor = math.floor
	local iFixed = 0
	local real = setmetatable({}, { __mode = "k" })   -- stand-in -> the engine's own object

	local function whole(v)
		if type(v) == "number" then
			local r = floor(v)
			if r ~= v and v - v == 0 then   -- a fraction, and not infinite
				iFixed = iFixed + 1
				return floor(v + 0.5)
			end
		elseif real[v] ~= nil then
			return real[v]
		end
		return v
	end

	local function rounding(fn)
		return function(...)
			local n, args = select("#", ...), { ... }
			for i = 1, n do
				if args[i] ~= nil then args[i] = whole(args[i]) end
			end
			return fn(unpack(args, 1, n))
		end
	end

	-- Stands in for an engine object: looks functions up there, and wraps them.
	local function standIn(object, wrapResult)
		local made = setmetatable({}, { __index = function(t, k)
			local v = object[k]
			if type(v) ~= "function" then return v end
			local f = rounding(v)
			if wrapResult then
				local inner = f
				f = function(...) return wrapResult(inner(...)) end
			end
			rawset(t, k, f)
			return f
		end })
		real[made] = object
		return made
	end

	Map = standIn(Map)
	Fractal = standIn(Fractal, function(fractal)
		if fractal == nil then return nil end
		return standIn(fractal)
	end)
	function Civ51_NumRounded() return iFixed end
	print("CIV51MAP rounding on")
end
