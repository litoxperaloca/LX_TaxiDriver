--[[
    LX_TaxiDriver - los viajes. Un viaje por jugador que llama; cada taxi es uno.

    coming    viene en camino (lejos es solo un punto que avanza por la ruta; cerca ya es un auto)
    waiting   espera en la calle a que suban
    stopped   frenado con pasajeros: falta elegir destino, o ya llego
    starting  destino elegido; espera un momento al que falta subir
    riding    en viaje
    leaving   se va vacio
    over      terminado
]]

require "LXTD_Core"
require "LXTD_Voice"

local Trips = { list = {} }
LXTD.Trips = Trips

local CARS = { "Base.CarTaxi", "Base.CarTaxi2" }
local NEAR = 12            -- a esta distancia se espera al que no subio
local HORN = "VehicleHornStandard"
local say, after, text = LXTD.Voice.say, LXTD.Voice.after, LXTD.text

-- ---------------------------------------------------------------- quien es quien

function Trips.ownedBy(player)
    for _, trip in ipairs(Trips.list) do
        if trip.owner == player:getPlayerNum() and trip.state ~= "leaving" then return trip end
    end
end

-- El viaje del taxi en el que va sentado.
function Trips.riddenBy(player)
    local vehicle = player:getVehicle()
    if not vehicle then return nil end
    for _, trip in ipairs(Trips.list) do
        if trip.vehicle == vehicle then return trip end
    end
end

function Trips.byVehicle(vehicle)
    for _, trip in ipairs(Trips.list) do
        if vehicle and trip.vehicle == vehicle then return trip end
    end
end

function Trips.passengers(trip)
    local list = {}
    for _, player in ipairs(LXTD.players()) do
        if trip.vehicle and player:getVehicle() == trip.vehicle then list[#list + 1] = player end
    end
    return list
end

local function distance(trip, player)
    local x, y = trip.x, trip.y
    if trip.vehicle then x, y = trip.vehicle:getX(), trip.vehicle:getY() end
    return math.sqrt((player:getX() - x) ^ 2 + (player:getY() - y) ^ 2)
end

local function nearest(trip)
    local best, who = 1e9, nil
    for _, player in ipairs(LXTD.players()) do
        local d = distance(trip, player)
        if d < best then best, who = d, player end
    end
    return best, who
end

-- Le habla a los que van arriba; si no hay nadie, al que lo llamo.
local function tell(trip, message, seconds)
    local riders = Trips.passengers(trip)
    if #riders == 0 then
        local owner = getSpecificPlayer(trip.owner)
        if owner and not owner:isDead() then riders = { owner } end
    end
    for _, player in ipairs(riders) do say(player, message, seconds) end
end

-- ---------------------------------------------------------------- detalles del auto

local function honk(trip, seconds)
    if not trip.vehicle then return end
    local emitter = trip.vehicle:getEmitter()
    if not emitter then return end
    -- Se toca el sonido solo: la bocina del juego atrae zombis en 150 tiles.
    local sound = emitter:playSound(HORN)
    after(seconds, function() emitter:stopSound(sound) end)
end

local function lights(trip)
    if not trip.vehicle then return end
    local dark = getClimateManager():getDayLightStrength() < 0.45
    if trip.vehicle:getHeadlightsOn() ~= dark then trip.vehicle:setHeadlightsOn(dark) end
end

-- Lo justo para retomar el viaje si se guarda la partida a mitad de camino.
local function remember(trip)
    if not trip.vehicle then return end
    local dest = trip.dest
    trip.vehicle:getModData().LXTD = { owner = trip.owner, name = dest and dest.name, x = dest and dest.x, y = dest and dest.y }
end

local function eachContainer(vehicle, fn)
    for i = 0, vehicle:getPartCount() - 1 do
        local container = vehicle:getPartByIndex(i):getItemContainer()
        if container and not container:isEmpty() then fn(container) end
    end
end

local function hasLuggage(vehicle)
    local found = false
    eachContainer(vehicle, function() found = true end)
    return found
end

-- Baja al piso lo que haya quedado en el auto.
local function unload(vehicle)
    local square = vehicle:getSquare()
    if not square then return false end
    eachContainer(vehicle, function(container)
        local items = {}
        for i = 0, container:getItems():size() - 1 do items[#items + 1] = container:getItems():get(i) end
        for _, item in ipairs(items) do
            container:Remove(item)
            square:AddWorldInventoryItem(item, ZombRandFloat(0.1, 0.9), ZombRandFloat(0.1, 0.9), 0)
        end
    end)
    return true
end

-- ---------------------------------------------------------------- flecha

local function clearArrow(trip)
    if trip.arrow and trip.arrowPlayer then
        getWorldMarkers():removePlayerHomingPoint(trip.arrowPlayer, trip.arrow)
    end
    trip.arrow, trip.arrowPlayer = nil, nil
end

local function showArrow(trip)
    clearArrow(trip)
    local owner = getSpecificPlayer(trip.owner)
    if not owner or owner:isDead() then return end
    trip.arrow = getWorldMarkers():addPlayerHomingPoint(owner, math.floor(trip.x), math.floor(trip.y), 0.98, 0.78, 0.12, 0.9)
    trip.arrowPlayer = owner
end

-- ---------------------------------------------------------------- terminar

local function setState(trip, state)
    trip.state, trip.clock, trip.empty = state, 0, 0
    trip.warned = false
    remember(trip)
end

local function finish(trip)
    clearArrow(trip)
    trip.state = "over" -- por si quedo un menu abierto o un aviso pendiente
    for i, other in ipairs(Trips.list) do
        if other == trip then table.remove(Trips.list, i) break end
    end
    local vehicle, keep = trip.vehicle, false
    -- Nunca se lleva cosas de los jugadores: las baja, y si no puede deja el auto.
    if vehicle and hasLuggage(vehicle) and not unload(vehicle) then
        vehicle:getModData().LXTD = nil
        keep = true
    end
    lxtd_finish(trip.id, keep)
end

local function leave(trip)
    clearArrow(trip)
    if not trip.vehicle then return finish(trip) end
    if hasLuggage(trip.vehicle) then unload(trip.vehicle) end
    if lxtd_goAway(trip.id, 300) then setState(trip, "leaving") else finish(trip) end
end

function Trips.cancel(trip)
    if trip.state == "over" then return end
    tell(trip, text("cancelled"), 5)
    leave(trip)
end

-- ---------------------------------------------------------------- pedir

-- Devuelve nil y el motivo si no se puede llamar.
function Trips.canCall(player)
    if not LXTD.javaLoaded() then return false, text("no_java") end
    if not LXTD.supported() then return false, text("no_multiplayer") end
    local status = lxtd_status()
    if status == "loading" then return false, text("loading") end
    if status ~= "ok" then return false, text("no_streets") end
    return true
end

function Trips.call(player, walkie)
    if walkie then walkie:getDeviceData():playSoundSend("RadioButton", false) end
    local ok, reason = Trips.canCall(player)
    if not ok then return say(player, reason) end
    if Trips.ownedBy(player) then return end
    local road = lxtd_road(player:getX(), player:getY(), LXTD.MAX_WALK)
    if not road then
        after(1.2, function() say(player, text("too_far")) end)
        return
    end
    local cfg = LXTD.cfg
    local id = lxtd_order(road.x, road.y, cfg.minDistance, math.max(cfg.minDistance, cfg.maxDistance))
    if not id then
        after(1.2, function() say(player, text("no_taxi")) end)
        return
    end
    local trip = {
        id = id, owner = player:getPlayerNum(), x = road.x, y = road.y, street = road.street,
        car = CARS[ZombRand(#CARS) + 1], state = "coming", clock = 0, empty = 0, check = 0,
    }
    Trips.list[#Trips.list + 1] = trip
    after(1.2, function()
        if trip.state ~= "coming" then return end
        local left = lxtd_left(id)
        if walkie then walkie:getDeviceData():playSoundSend("RadioTalk", false) end
        say(player, text("coming", trip.street, LXTD.distance(left), LXTD.duration(LXTD.seconds(left) + 4)), 10)
        showArrow(trip)
    end)
    return trip
end

-- Cuanto le falta: distancia y tiempo ya escritos.
function Trips.left(trip)
    local left = lxtd_left(trip.id)
    return LXTD.distance(left), LXTD.duration(LXTD.seconds(left))
end

-- Pueblos con su distancia por calle desde un punto, del mas cercano al mas lejano.
function Trips.destinations(x, y)
    local found = lxtd_distances(x, y, LXTD.TOWNS)
    local list = {}
    for i, town in ipairs(LXTD.TOWNS) do
        local tiles = found[i]
        if tiles and tiles >= 0 then list[#list + 1] = { town = town, tiles = tiles } end
    end
    table.sort(list, function(a, b) return a.tiles < b.tiles end)
    return list
end

function Trips.choose(trip, town)
    if trip.state ~= "stopped" and trip.state ~= "starting" and trip.state ~= "riding" then return end
    trip.dest = { name = town.name, x = town.x, y = town.y }
    trip.stopping = false
    if trip.state == "riding" then
        trip.reroute = true -- frena antes de pegar la vuelta
        remember(trip)
        return
    end
    setState(trip, "starting")
end

function Trips.stopHere(trip)
    if trip.state == "riding" then
        trip.stopping = true
    elseif trip.state == "starting" then
        trip.dest = nil
        setState(trip, "stopped")
    end
end

-- ---------------------------------------------------------------- cada estado

local step = {}

local function toVirtual(trip)
    trip.vehicle = nil
    trip.check = 0
end

local function arrive(trip)
    setState(trip, "waiting")
    honk(trip, 0.35)
    after(0.6, function() if trip.state == "waiting" then honk(trip, 0.35) end end)
    tell(trip, text("here"), 8)
end

function step.coming(trip, dt)
    trip.check = trip.check + dt
    if not trip.vehicle then
        local left = lxtd_advance(trip.id, LXTD.pace() * dt)
        if trip.check > 0.3 then
            trip.check = 0
            trip.vehicle = lxtd_appear(trip.id, trip.car, 0)
            if trip.vehicle then
                remember(trip)
                lights(trip)
                return
            end
        end
        if left <= 0.5 then
            -- Llego a la esquina y no hay nadie (o no hay lugar para el auto): espera un rato y se va.
            lxtd_advance(trip.id, -12)
        end
        if trip.clock > LXTD.cfg.wait + 240 then
            tell(trip, text("gave_up"))
            finish(trip)
        end
        return
    end
    if #Trips.passengers(trip) > 0 then return setState(trip, "stopped") end
    local result = lxtd_drive(trip.id, LXTD.cfg.speed)
    -- Si salieron a recibirlo a la calle, frena ahi en vez de esquivarlos.
    local met = lxtd_left(trip.id) < 40 and nearest(trip) < 7 and trip.vehicle:getCurrentAbsoluteSpeedKmHour() < 4
    if result == "arrived" or (met and result ~= "gone") then return arrive(trip) end
    if result == "gone" then
        toVirtual(trip)
        return finish(trip)
    end
    if result == "blocked" and not (LXTD.cfg.hop and lxtd_hop(trip.id)) then
        if lxtd_left(trip.id) < 60 then
            local where = lxtd_where(trip.id)
            trip.x, trip.y = where.x, where.y
            showArrow(trip)
            return arrive(trip)
        end
        lxtd_vanish(trip.id)
        toVirtual(trip)
        lxtd_advance(trip.id, 12)
        return
    end
    if trip.check > 0.5 then
        trip.check = 0
        -- El que llamo se fue lejos: el juego esta por descargar ese pedazo de mapa.
        if not lxtd_hasRoom(trip.id) then
            lxtd_vanish(trip.id)
            toVirtual(trip)
        end
    end
end

-- Quieto con el motor apagado; el ruido atrae zombis.
local function hold(trip)
    if not lxtd_park(trip.id) then return false end
    if trip.clock > 1.5 and trip.vehicle:isEngineRunning() then trip.vehicle:shutOff() end
    return true
end

function step.waiting(trip, dt)
    if not hold(trip) then return finish(trip) end
    if #Trips.passengers(trip) > 0 then
        clearArrow(trip)
        setState(trip, "stopped")
        trip.asked = false
        return
    end
    local near = nearest(trip)
    if near < 8 then trip.clock = math.min(trip.clock, LXTD.cfg.wait - 20) end
    if not lxtd_hasRoom(trip.id) and near > 60 then return finish(trip) end
    if not trip.warned and trip.clock > LXTD.cfg.wait - 30 and near >= 8 then
        trip.warned = true
        honk(trip, 0.35)
        tell(trip, text("hurry"))
    end
    if trip.clock > LXTD.cfg.wait then
        tell(trip, text("gave_up"))
        leave(trip)
    end
end

function step.stopped(trip, dt)
    if not hold(trip) then return finish(trip) end
    local riders = Trips.passengers(trip)
    if #riders > 0 then
        trip.empty = 0
        if not trip.asked and trip.clock > 1.2 then
            trip.asked = true
            tell(trip, text("where_to"))
            if LXTD.Menus then LXTD.Menus.openDestinations(riders[1]) end
        end
        return
    end
    trip.empty = trip.empty + dt
    local near = nearest(trip)
    local luggage = hasLuggage(trip.vehicle)
    if luggage and not trip.warned and trip.empty > 4 then
        trip.warned = true
        tell(trip, text("luggage"), 8)
    end
    -- Con cosas en el baul espera mas; al irse las deja en el piso.
    if trip.empty > (luggage and 60 or trip.rode and 8 or 25) and (near > 3 or trip.empty > 70) then
        tell(trip, text("bye"), 4)
        leave(trip)
    end
end

local function someoneBoarding(trip)
    for _, player in ipairs(LXTD.players()) do
        if not player:getVehicle() and distance(trip, player) < NEAR then return true end
    end
    return false
end

function step.starting(trip, dt)
    if not hold(trip) then return finish(trip) end
    if #Trips.passengers(trip) == 0 then
        setState(trip, "stopped")
        return
    end
    if trip.clock < 12 and someoneBoarding(trip) then
        if not trip.warned then
            trip.warned = true
            tell(trip, text("wait_friend"), 5)
        end
        return
    end
    if trip.clock < 0.8 then return end
    local length = lxtd_go(trip.id, trip.dest.x, trip.dest.y)
    if not length then
        tell(trip, text("no_route", trip.dest.name))
        trip.dest = nil
        return setState(trip, "stopped")
    end
    if length < 25 then
        tell(trip, text("already_there", trip.dest.name))
        trip.dest = nil
        return setState(trip, "stopped")
    end
    setState(trip, "riding")
    trip.rode = true
    lights(trip)
    tell(trip, text("riding", trip.dest.name, LXTD.distance(length), LXTD.duration(LXTD.seconds(length))), 8)
end

local function stopped(trip, message)
    trip.stopping, trip.dest = false, nil
    setState(trip, "stopped")
    trip.asked = true -- no vuelve a abrir el menu solo
    if message then tell(trip, message, 8) end
end

function step.riding(trip, dt)
    if #Trips.passengers(trip) == 0 then trip.stopping, trip.reroute = true, false end
    local braking = trip.stopping or trip.reroute
    local result = lxtd_drive(trip.id, braking and 0 or LXTD.cfg.speed)
    if result == "gone" then return finish(trip) end
    if braking and trip.vehicle:getCurrentAbsoluteSpeedKmHour() < 1.5 then
        if trip.reroute then
            trip.reroute = false
            trip.clock, trip.warned = 1, false
            trip.state = "starting"
            return
        end
        return stopped(trip, text("stopped"))
    end
    if result == "arrived" then return stopped(trip, text("arrived", trip.dest.name)) end
    if result == "blocked" and not braking then
        if LXTD.cfg.hop and lxtd_hop(trip.id) then
            if not trip.warned then
                trip.warned = true
                tell(trip, text("shortcut"), 5)
            end
        else
            return stopped(trip, text("blocked"))
        end
    end
    if lxtd_wantsHorn(trip.id) and trip.clock > (trip.nextHorn or 0) then
        trip.nextHorn = trip.clock + 4
        honk(trip, 0.4)
    end
    trip.check = trip.check + dt
    if trip.check > 5 then
        trip.check = 0
        lights(trip)
    end
end

function step.leaving(trip, dt)
    if #Trips.passengers(trip) > 0 then return stopped(trip) end
    local result = lxtd_drive(trip.id, LXTD.cfg.speed)
    if result == "blocked" and nearest(trip) < 40 and lxtd_hop(trip.id) then result = "drive" end
    if result ~= "drive" or trip.clock > 90 or not lxtd_hasRoom(trip.id) then finish(trip) end
end

-- ---------------------------------------------------------------- reloj

-- Taxis de una partida guardada: con pasajeros se retoma, vacio se va.
local function adoptStrays()
    local found = lxtd_strays()
    for i = 1, #found do
        local vehicle = found[i]
        local saved, riders = vehicle:getModData().LXTD, 0
        for _, player in ipairs(LXTD.players()) do
            if player:getVehicle() == vehicle then riders = riders + 1 end
        end
        if riders > 0 then
            local trip = {
                id = lxtd_adopt(vehicle), vehicle = vehicle, owner = saved.owner or 0, x = vehicle:getX(), y = vehicle:getY(),
                street = "", state = "stopped", clock = 0, empty = 0, check = 0, asked = false,
            }
            Trips.list[#Trips.list + 1] = trip
            if saved.name then
                trip.asked = true
                Trips.choose(trip, saved)
            end
        elseif hasLuggage(vehicle) then
            vehicle:getModData().LXTD = nil
        else
            vehicle:permanentlyRemove()
        end
    end
end

local sinceStrays = 0

function Trips.update()
    if getGameSpeed() == 0 or not Trips.ready then return end
    local dt = math.min(getGameTime():getTimeDelta(), 5)
    LXTD.Voice.update(dt)
    sinceStrays = sinceStrays + dt
    if sinceStrays > 2 then
        sinceStrays = 0
        if lxtd_status() ~= "loading" then adoptStrays() end
    end
    for i = #Trips.list, 1, -1 do
        local trip = Trips.list[i]
        trip.clock = trip.clock + dt
        local ok, problem = pcall(step[trip.state], trip, dt)
        if not ok then
            LXTD.log("viaje cancelado (" .. tostring(trip.state) .. "): " .. tostring(problem))
            clearArrow(trip)
            trip.state = "over"
            table.remove(Trips.list, i)
            pcall(lxtd_finish, trip.id, true)
        end
    end
end

function Trips.start()
    Trips.list = {}
    LXTD.Voice.reset()
    Trips.ready = LXTD.javaLoaded() and LXTD.supported()
    if Trips.ready then lxtd_load() end
end

Events.OnGameStart.Add(Trips.start)
Events.OnTick.Add(Trips.update)

return Trips
