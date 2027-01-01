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

-- Clases de taxi. flag y perKm son fichas; seats, los asientos que ocupa la gente del taxi ademas del chofer.
LXTD.KINDS = {
    common = { flag = 4, perKm = 2.5, cars = { "Base.CarTaxi", "Base.CarTaxi2" }, seats = {} },
    gunner = { flag = 12, perKm = 4, cars = { "Base.SUV" }, seats = { 1 }, paint = true },
    van = { flag = 20, perKm = 6, cars = { "Base.VanSeats" }, seats = { 4, 5 }, paint = true, maxSpeed = 55 },
}
LXTD.KIND_ORDER = { "common", "gunner", "van" }

-- Valores de fabrica; LXTD_Options.lua pone los que elija el jugador.
LXTD.cfg = {
    speed = 70,         -- km/h en calle libre
    minDistance = 250,  -- de donde sale el taxi, en tiles de calle
    maxDistance = 600,
    wait = 120,         -- segundos que espera
    needPower = true,   -- la radio tiene que estar prendida
    hop = true,         -- salta los cortes de calle que no puede esquivar
    price = 100,        -- % de la tarifa; en 0 los viajes son gratis
    meter = true,       -- el taximetro en pantalla
    key = Keyboard and Keyboard.KEY_F7 or 65, -- abre el menu circular
}

LXTD.MAX_WALK = 80      -- a mas de esto de una calle no te pasa a buscar
LXTD.AVERAGE = 0.72     -- velocidad media real sobre la de crucero, medida en viajes simulados

function LXTD.log(text) print("[LX_TaxiDriver] " .. tostring(text)) end

function LXTD.javaLoaded() return lxtd_status ~= nil end

-- Solo un jugador o pantalla dividida: en red el auto lo tiene que mover el servidor.
function LXTD.supported() return not isClient() and not isServer() end

function LXTD.text(key, ...) return getText("UI_LXTD_" .. key, ...) end

-- Velocidad de crucero de una clase de taxi, en km/h.
function LXTD.cruise(kind) return math.min(LXTD.cfg.speed, LXTD.KINDS[kind].maxSpeed or 999) end

-- Tiles por segundo de media en un viaje.
function LXTD.pace(kind) return LXTD.cruise(kind) / 3.6 * LXTD.AVERAGE end

function LXTD.seconds(tiles, kind) return tiles / LXTD.pace(kind) end

-- Lo que se guarda con la partida: a quien no le mandan taxis (hasta que hora) y quien tiene saldo a favor.
function LXTD.memory()
    local data = ModData.getOrCreate("LXTD")
    data.ban, data.credit = data.ban or {}, data.credit or {}
    return data
end

-- Como lo llaman los menus: nombre del personaje.
function LXTD.nameOf(player)
    local who = player:getDescriptor()
    return who and who:getForename() .. " " .. who:getSurname() or LXTD.text("player", tostring(player:getPlayerNum() + 1))
end

function LXTD.far(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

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

-- Piezas sueltas: son un transmisor o un receptor, pero no se prenden ni llevan pila.
local PARTS = { ["Base.RadioTransmitter"] = true, ["Base.RadioReceiver"] = true }

-- Una radio soltada en el piso es dos cosas: el item y un IsoRadio, que es el que se prende.
local function placed(item)
    local worldItem = item:getWorldItem()
    local square = worldItem and worldItem:getSquare()
    if not square then return item end
    local objects = square:getObjects()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        if instanceof(object, "IsoRadio") and object:getModData().RadioItemID == item:getID() then return object end
    end
    return item
end

-- El aparato de un walkie, una radio comun, una de radioaficionado o una militar, en un inventario o en el
-- mundo. Las teles y el reproductor de CD usan la misma clase, pero no son radios.
local function deviceOf(source)
    local device
    if instanceof(source, "Radio") then
        device = placed(source):getDeviceData()
    elseif instanceof(source, "IsoRadio") then
        device = source:getDeviceData()
    end
    if device and not device:getIsTelevision() and not device:isNoTransmit() then return device end
end

function LXTD.isRadio(source)
    return deviceOf(source) ~= nil or (instanceof(source, "InventoryItem") and PARTS[source:getFullType()] == true)
end

-- Por que no se puede llamar con esa radio (clave del texto), o nil si anda.
function LXTD.radioProblem(source)
    local device = LXTD.cfg.needPower and deviceOf(source)
    if not device then return nil end
    -- las que se enchufan no gastan pila: sin corriente, el juego las apaga
    if device:getIsTurnedOn() and (not device:getIsBatteryPowered() or device:getPower() > 0) then return nil end
    if instanceof(source, "Radio") and not source:getWorldItem() and not device:getIsPortable() then return "radio_place" end
    return "radio_off"
end

-- De varias radios, la primera que anda; si no anda ninguna, la primera.
function LXTD.bestRadio(sources)
    for _, source in ipairs(sources) do
        if not LXTD.radioProblem(source) then return source end
    end
    return sources[1]
end

-- La radio que usaria el jugador: una que lleve encima o, si no, una a mano en el mundo (y su tile).
function LXTD.findRadio(player)
    local carried, list = player:getInventory():getAllEvalRecurse(LXTD.isRadio), {}
    for i = 0, carried:size() - 1 do list[#list + 1] = carried:get(i) end
    local mine = LXTD.bestRadio(list)
    if mine and not LXTD.radioProblem(mine) then return mine end
    local here, around, squares = player:getSquare(), {}, {}
    if here and not player:getVehicle() then
        for dx = -3, 3 do
            for dy = -3, 3 do
                local square = getCell():getGridSquare(here:getX() + dx, here:getY() + dy, here:getZ())
                local objects = square and square:getObjects()
                for i = 0, objects and objects:size() - 1 or -1 do
                    local object = objects:get(i)
                    if instanceof(object, "IsoWorldInventoryObject") then object = object:getItem() end
                    if LXTD.isRadio(object) then
                        around[#around + 1] = object
                        squares[object] = square
                    end
                end
            end
        end
    end
    local near = LXTD.bestRadio(around)
    if near and (not mine or not LXTD.radioProblem(near)) then return near, squares[near] end
    return mine
end

function LXTD.radioSound(source, player, sound)
    local device = deviceOf(source)
    if device then device:playSoundSend(sound, false) else player:playSoundLocal(sound) end
end

return LXTD
