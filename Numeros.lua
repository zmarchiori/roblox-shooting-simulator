-- Abbreviates large numbers: 1234 -> 1.23K | 47380000000 -> 47.4B | 174000000 -> 174M
local Numeros = {}

local SUFIXOS = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local function cortarZeros(s)
	if s:find(".", 1, true) then
		s = s:gsub("0+$", "")
		s = s:gsub("%.$", "")
	end
	return s
end

local function formatarValor(x)
	-- 3 significant digits: 1.23 | 12.3 | 123
	local casas = x < 10 and 2 or (x < 100 and 1 or 0)
	return cortarZeros(string.format("%." .. casas .. "f", x))
end

function Numeros.abreviar(n)
	if typeof(n) ~= "number" or n ~= n then
		return "0"
	end
	if n == math.huge then
		return "∞"
	end
	if n < 0 then
		return "-" .. Numeros.abreviar(-n)
	end
	if n < 1000 then
		return cortarZeros(string.format("%.2f", n))
	end

	local idx = math.min(math.floor(math.log10(n) / 3), #SUFIXOS - 1)
	local v = n / 10 ^ (idx * 3)
	local s = formatarValor(v)
	if tonumber(s) >= 1000 and idx < #SUFIXOS - 1 then
		idx += 1
		s = formatarValor(v / 1000)
	end
	return s .. SUFIXOS[idx + 1]
end

return Numeros
