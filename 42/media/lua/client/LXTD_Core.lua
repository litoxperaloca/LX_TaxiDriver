--[[
    LX_TaxiDriver - lo comun: opciones, pueblos, textos y jugadores locales.
    El manejo esta en Java (java-src/lx/taxidriver); de ahi salen las funciones lxtd_*.
]]

LXTD = LXTD or {}

-- Centro de cada pueblo. La calle exacta se busca al elegir el destino.
LXTD.TOWNS = {
    { name = "Brandenburg", x = 2056, y = 6070 },
    { name = "Echo Creek", x = 3589, y = 10952 },
    { name = "Ekron", x = 634, y = 9746 },
    { name = "Fallas Lake", x = 7253, y = 8279 },
    { name = "Irvington", x = 2427, y = 14185 },
    { name = "Louisville", x = 13077, y = 2238 },
    { name = "March Ridge", x = 10130, y = 12801 },
    { name = "Muldraugh", x = 10754, y = 9926 },
    { name = "Riverside", x = 6450, y = 5430 },
    { name = "Rosewood", x = 8159, y = 11661 },
    { name = "Valley Station", x = 13950, y = 5400 },
    { name = "West Point", x = 11654, y = 6864 },
}

-- Valores de fabrica; LXTD_Options.lua pone los que elija el jugador.
LXTD.cfg = {
    speed = 70,         -- km/h en calle libre
    minDistance = 250,  -- de donde sale el taxi, en tiles de calle
    maxDistance = 600,
    wait = 120,         -- segundos que espera
    needPower = true,   -- el walkie tiene que estar prendido
    hop = true,         -- salta los cortes de calle que no puede esquivar
}

LXTD.MAX_WALK = 80      -- a mas de esto de una calle no te pasa a buscar
LXTD.AVERAGE = 0.72     -- velocidad media real sobre la de crucero, medida en viajes simulados

function LXTD.log(text) print("[LX_TaxiDriver] " .. tostring(text)) end

function LXTD.javaLoaded() return lxtd_status ~= nil end

-- Solo un jugador o pantalla dividida: en red el auto lo tiene que mover el servidor.
function LXTD.supported() return not isClient() and not isServer() end

function LXTD.text(key, ...) return getText("UI_LXTD_" .. key, ...) end

-- Tiles por segundo de media en un viaje.
function LXTD.pace() return LXTD.cfg.speed / 3.6 * LXTD.AVERAGE end

function LXTD.seconds(tiles) return tiles / LXTD.pace() end

-- "40 segundos", "3 minutos"
function LXTD.duration(seconds)
    if seconds < 90 then return LXTD.text("seconds", tostring(math.max(10, math.floor(seconds / 5 + 0.5) * 5))) end
    return LXTD.text("minutes", tostring(math.floor(seconds / 60 + 0.5)))
end

-- "420 m", "3.2 km" (un tile es un metro)
function LXTD.distance(tiles)
    if tiles < 1000 then return tostring(math.floor(tiles / 10 + 0.5) * 10) .. " m" end
    return string.format("%.1f km", tiles / 1000)
end

-- Jugadores de esta pantalla que siguen vivos.
function LXTD.players()
    local list = {}
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and not player:isDead() then list[#list + 1] = player end
    end
    return list
end

function LXTD.isWalkie(item)
    if not item or not instanceof(item, "Radio") then return false end
    local device = item:getDeviceData()
    return device ~= nil and device:getIsTwoWay() and device:getIsPortable() and not device:getIsTelevision()
end

function LXTD.walkieWorks(item)
    local device = item:getDeviceData()
    return not LXTD.cfg.needPower or (device:getIsTurnedOn() and device:getPower() > 0)
end

return LXTD
