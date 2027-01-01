--[[
    LX_TaxiDriver - los viajes. Un viaje por jugador que llama; cada taxi es uno.

    coming    viene en camino (lejos es solo un punto que avanza por la ruta; cerca ya es un auto)
    waiting   espera en la calle a que suban
    stopped   frenado: falta elegir destino, cobrar, o ya llego
    starting  destino elegido; espera un momento al que falta subir
    riding    en viaje
    refuel    paro a cargar nafta del bidon
    leaving   se va vacio
    over      terminado
]]

require "LXTD_Core"
require "LXTD_Voice"
require "LXTD_Money"
require "LXTD_Places"
require "LXTD_Crew"
require "LXTD_Fights"

local Trips = { list = {} }
LXTD.Trips = Trips

local NEAR = 12            -- a esta distancia se espera al que no subio
local HORN = "VehicleHornStandard"
local LOW_GAS, CAN_TIME = 0.15, 8
local say, after, text = LXTD.Voice.say, LXTD.Voice.after, LXTD.text
local Money, Crew, Fights = LXTD.Money, LXTD.Crew, LXTD.Fights

-- ---------------------------------------------------------------- quien es quien

function Trips.ownedBy(player)
    for _, trip in ipairs(Trips.list) do
        if trip.owner == player:getPlayerNum() and trip.state ~= "leaving" then return trip end
    end
end

-- El viaje del taxi en el que va sentado.
function Trips.riddenBy(player)
    local vehicle = player:getVehicle()
    return vehicle and Trips.byVehicle(vehicle)
end

function Trips.byVehicle(vehicle)
    for _, trip in ipairs(Trips.list) do
        if vehicle and trip.vehicle == vehicle then return trip end
    end
end

-- El taxi con el que puede tratar: en el que va, o uno parado al lado.
function Trips.at(player)
    local trip = Trips.riddenBy(player)
    if trip or player:getVehicle() then return trip end
    for _, other in ipairs(Trips.list) do
        if other.vehicle and (other.state == "waiting" or other.state == "stopped" or other.state == "starting")
            and other.vehicle:DistToSquared(player) < 64 then return other end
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
    return LXTD.far(player:getX(), player:getY(), x, y)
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

-- ---------------------------------------------------------------- taximetro

function Trips.cost(trip) return trip.metered and Money.fare(trip.kind, trip.tiles) or 0 end

-- Lo que falta pagar, en fichas enteras.
function Trips.due(trip) return math.max(0, math.ceil(Trips.cost(trip) - trip.paid - 0.001)) end

-- Saldo a favor: lo que se pago de mas vale para el proximo viaje.
local function settle(trip)
    local extra = math.floor(trip.paid - Trips.cost(trip) + 0.001)
    local credit, key = LXTD.memory().credit, tostring(trip.owner)
    if extra >= 1 then credit[key] = (credit[key] or 0) + extra end
    trip.paid = 0
end

-- Pasa a este viaje lo que le habia quedado a favor.
function Trips.useCredit(trip)
    local credit, key = LXTD.memory().credit, tostring(trip.owner)
    trip.paid = trip.paid + (credit[key] or 0)
    credit[key] = nil
end

-- Lo que marcaria el taximetro al llegar a algo que esta a esa distancia.
function Trips.estimate(trip, tiles)
    return Trips.cost(trip) + Money.fare(trip.kind, tiles) - (trip.metered and Money.fare(trip.kind, 0) or 0)
end

local function runMeter(trip, dt)
    trip.sample = (trip.sample or 0) + dt
    if trip.sample < 0.5 then return end
    trip.sample = 0
    local x, y = trip.vehicle:getX(), trip.vehicle:getY()
    if trip.meterX then trip.tiles = trip.tiles + math.min(60, LXTD.far(x, y, trip.meterX, trip.meterY)) end
    trip.meterX, trip.meterY = x, y
end

-- Lo que llevan encima entre todos los que van arriba.
local function pocket(trip)
    local sum = 0
    for _, player in ipairs(Trips.passengers(trip)) do sum = sum + Money.total(Money.wallet(player)) end
    return sum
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
    local dest, back = trip.dest, trip.back
    trip.vehicle:getModData().LXTD = {
        owner = trip.owner, kind = trip.kind, tiles = trip.tiles, paid = trip.paid, metered = trip.metered,
        name = dest and dest.name, x = dest and dest.x, y = dest and dest.y,
        player = dest and dest.follow and dest.follow.player, friend = dest and dest.follow and dest.follow.friend,
        backX = back and back.x, backY = back and back.y,
    }
end

local TRUNK = "TruckBed"

function Trips.trunk(trip)
    local part = trip.vehicle and trip.vehicle:getPartById(TRUNK)
    return part and part:getItemContainer()
end

-- El baul es del taxista: lo que dejan los jugadores queda en los asientos y la guantera.
local function eachContainer(vehicle, fn)
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        local container = part:getId() ~= TRUNK and part:getItemContainer()
        if container and not container:isEmpty() then fn(container) end
    end
end

local function hasLuggage(vehicle)
    local found = false
    eachContainer(vehicle, function() found = true end)
    return found
end

-- Baja al piso lo que haya quedado en el auto.
function Trips.unload(vehicle)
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

-- Recien puesto en el mundo: pintura, mercaderia y asientos de la gente del taxi.
local function outfit(trip)
    local vehicle = trip.vehicle
    if LXTD.KINDS[trip.kind].paint then
        vehicle:setColorHSV(0.14, 0.85, 0.85)
        vehicle:transmitColorHSV()
    end
    local trunk = Trips.trunk(trip)
    if trunk then Money.stock(trunk) end
    vehicle:setTrunkLocked(true)
    Crew.seat(trip)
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

-- Fuera de la lista: por si quedo un menu abierto o un aviso pendiente.
local function close(trip)
    clearArrow(trip)
    trip.state = "over"
    for i, other in ipairs(Trips.list) do
        if other == trip then table.remove(Trips.list, i) break end
    end
end

local function finish(trip)
    close(trip)
    settle(trip)
    Crew.dismiss(trip.crew)
    local vehicle, keep = trip.vehicle, false
    -- Nunca se lleva cosas de los jugadores: las baja, y si no puede deja el auto.
    if vehicle and hasLuggage(vehicle) and not Trips.unload(vehicle) then
        vehicle:getModData().LXTD = nil
        keep = true
    end
    lxtd_finish(trip.id, keep)
end

-- Con la gente del taxi a pie, primero la espera (ver closing).
local function leave(trip)
    clearArrow(trip)
    if not trip.vehicle then return finish(trip) end
    if not trip.parting and Crew.outside(trip) then
        trip.parting = 0
        return Crew.recall(trip)
    end
    trip.parting = nil
    Crew.collect(trip, true)
    if hasLuggage(trip.vehicle) then Trips.unload(trip.vehicle) end
    if lxtd_goAway(trip.id, 300) then setState(trip, "leaving") else finish(trip) end
end

-- Se esta yendo y espera a que suban los suyos. Devuelve true mientras tanto.
local function closing(trip, dt)
    if not trip.parting then return false end
    trip.parting = trip.parting + dt
    Crew.collect(trip, false)
    if not Crew.outside(trip) or trip.parting > 15 then leave(trip) end
    return true
end

function Trips.cancel(trip)
    if trip.state == "over" then return end
    tell(trip, text("cancelled"), 5)
    leave(trip)
end

-- ---------------------------------------------------------------- pedir

-- Devuelve false y el motivo si no se puede llamar.
function Trips.canCall(player, kind)
    if not LXTD.javaLoaded() then return false, text("no_java") end
    if not LXTD.supported() then return false, text("no_multiplayer") end
    local status = lxtd_status()
    if status == "loading" then return false, text("loading") end
    if status ~= "ok" then return false, text("no_streets") end
    local hours = Fights.banned(player)
    if hours then return false, text("banned", tostring(hours)) end
    if kind and #LXTD.KINDS[kind].seats > 0 and not Crew.available() then return false, text("no_bandits") end
    return true
end

function Trips.call(player, radio, kind)
    kind = kind or "common"
    LXTD.radioSound(radio, player, "RadioButton")
    local ok, reason = Trips.canCall(player, kind)
    if not ok then return say(player, reason) end
    if Trips.ownedBy(player) then return end
    local road = lxtd_road(player:getX(), player:getY(), LXTD.MAX_WALK)
    if not road then
        after(1.2, function() say(player, text("too_far")) end)
        return
    end
    local cfg, cars = LXTD.cfg, LXTD.KINDS[kind].cars
    local id = lxtd_order(road.x, road.y, cfg.minDistance, math.max(cfg.minDistance, cfg.maxDistance))
    if not id then
        after(1.2, function() say(player, text("no_taxi")) end)
        return
    end
    local trip = {
        id = id, owner = player:getPlayerNum(), x = road.x, y = road.y, street = road.street, kind = kind,
        car = cars[ZombRand(#cars) + 1], crew = Crew.hire(kind), debtors = {}, tiles = 0, paid = 0,
        state = "coming", clock = 0, empty = 0, check = 0,
    }
    Trips.list[#Trips.list + 1] = trip
    after(1.2, function()
        if trip.state ~= "coming" then return end
        local left = lxtd_left(id)
        LXTD.radioSound(radio, player, "RadioTalk")
        say(player, text("coming", trip.street, LXTD.distance(left), LXTD.duration(LXTD.seconds(left, kind) + 4)), 10)
        showArrow(trip)
    end)
    return trip
end

-- Cuanto le falta: distancia y tiempo ya escritos.
function Trips.left(trip)
    local left = lxtd_left(trip.id)
    return LXTD.distance(left), LXTD.duration(LXTD.seconds(left, trip.kind))
end

-- ---------------------------------------------------------------- ordenes de los pasajeros

local function resting(trip) return trip.state == "stopped" or trip.state == "starting" or trip.state == "refuel" end

-- Primero intenta doblar sin frenar; si hay que pegar la vuelta, frena y arranca de nuevo.
local function divert(trip)
    if lxtd_retarget(trip.id, trip.dest.x, trip.dest.y) then return true end
    trip.reroute = true
    return false
end

-- dest es uno de los de LXTD_Places.
function Trips.choose(trip, dest)
    if trip.state ~= "riding" and not resting(trip) then return end
    if trip.refused then return tell(trip, text("robbed"), 5) end
    trip.dest = { name = dest.name, x = dest.x, y = dest.y, follow = dest.follow }
    trip.stopping, trip.anger, trip.parting = false, 0, nil
    if trip.state == "riding" then
        if divert(trip) then tell(trip, text("new_course", dest.name, LXTD.distance(lxtd_left(trip.id))), 5) end
        return remember(trip)
    end
    if trip.state ~= "refuel" then setState(trip, "starting") end
end

function Trips.stopHere(trip)
    if trip.state == "riding" then
        trip.stopping = true
    elseif trip.state == "starting" or trip.state == "refuel" then
        trip.dest = nil
        setState(trip, "stopped")
    end
end

-- Entra lo que pagaron. Lo que sobra queda a favor.
function Trips.pay(trip, amount)
    trip.paid, trip.anger = trip.paid + amount, 0
    remember(trip)
    local due = Trips.due(trip)
    tell(trip, due > 0 and text("paid_part", tostring(due)) or text("paid"), 5)
end

-- Con el auto andando, primero frena (ver riding).
function Trips.betray(trip, player)
    if trip.state == "over" or not trip.vehicle then return end
    trip.traitor, trip.treason = player:getPlayerNum(), 0
    tell(trip, text("betrayed"), 5)
end

-- El taxista se baja a pelear. Sin Bandits 2 solo insulta y se va.
local function fight(trip, role)
    local against = trip.debtors
    if trip.traitor then against[trip.traitor] = true end
    for _, player in ipairs(Trips.passengers(trip)) do against[player:getPlayerNum()] = true end
    local _, leader = nearest(trip)
    local begun, car = Fights.begin(trip, role, leader, against)
    if begun then
        tell(trip, text(role == "betrayed" and "fight_betrayed" or "fight_debt"), 7)
        return close(trip)
    end
    Fights.ban(against)
    tell(trip, text("robbed"), 8)
    if car then -- alcanzo a soltar el auto
        close(trip)
        Trips.unload(car)
        if #Trips.passengers(trip) == 0 then car:permanentlyRemove() end
        return
    end
    trip.tiles, trip.metered, trip.refused = 0, false, true -- que se bajen: no los lleva mas
    leave(trip)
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
    tell(trip, text(trip.kind == "common" and "here" or "here_" .. trip.kind), 8)
    local owner = getSpecificPlayer(trip.owner)
    Crew.deploy(trip, trip.kind == "van" and "escort" or "cover", owner)
end

function step.coming(trip, dt)
    trip.check = trip.check + dt
    if not trip.vehicle then
        local left = lxtd_advance(trip.id, LXTD.pace(trip.kind) * dt)
        if trip.check > 0.3 then
            trip.check = 0
            trip.vehicle = lxtd_appear(trip.id, trip.car, 0)
            if trip.vehicle then
                outfit(trip)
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
    Crew.shoot(trip, dt)
    local result = lxtd_drive(trip.id, LXTD.cruise(trip.kind))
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

-- Quieto con el motor apagado; el ruido atrae zombis. Devuelve false si el auto ya no esta.
local function hold(trip, dt)
    if not lxtd_park(trip.id) then return false end
    if trip.clock > 1.5 and trip.vehicle:isEngineRunning() then trip.vehicle:shutOff() end
    trip.check = trip.check + dt
    if trip.check > 2 then
        trip.check = 0
        -- desde adentro se pueden destrabar las puertas, pero el baul no se toca
        if not trip.vehicle:isTrunkLocked() then trip.vehicle:setTrunkLocked(true) end
    end
    return true
end

-- Lo traicionaron: un momento de desconcierto y se baja. Devuelve true mientras tanto.
local function treason(trip, dt)
    if not trip.treason then return false end
    trip.treason = trip.treason + dt
    if trip.treason > 2.5 then
        trip.treason = nil
        fight(trip, "betrayed")
    end
    return true
end

local function someoneBoarding(trip)
    for _, player in ipairs(LXTD.players()) do
        if not player:getVehicle() and distance(trip, player) < NEAR then return true end
    end
    return false
end

function step.waiting(trip, dt)
    if not hold(trip, dt) then return finish(trip) end
    if treason(trip, dt) or closing(trip, dt) then return end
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

-- Falta plata: avisa, avisa de nuevo y se baja. Devuelve true mientras este cobrando.
local PATIENCE, PATIENCE_INSIDE, RAN_AWAY = 40, 150, 35
local function collect(trip, dt, riders)
    local due = Trips.due(trip)
    if due <= 0 then return false end
    if LXTD.Deal and LXTD.Deal.openFor(trip) then return true end -- esta eligiendo con que pagar
    local near, inside = 1e9, #riders > 0
    for _, player in ipairs(LXTD.players()) do
        if trip.debtors[player:getPlayerNum()] then near = math.min(near, distance(trip, player)) end
    end
    if near == 1e9 then -- los que debian murieron
        trip.metered = false
        return false
    end
    trip.anger = (trip.anger or 0) + dt / (inside and PATIENCE_INSIDE or PATIENCE)
    local level = (trip.anger >= 1 or near > RAN_AWAY) and 3 or trip.anger >= 0.6 and 2 or (trip.anger > 0.15 or not inside) and 1 or 0
    if level == 3 then
        trip.scold = nil
        fight(trip, "collector")
    elseif level > (trip.scold or 0) then
        trip.scold = level
        honk(trip, 0.3)
        for num in pairs(trip.debtors) do
            local player = getSpecificPlayer(num)
            if player and not player:isDead() then say(player, text(level == 1 and "pay_up" or "pay_last", tostring(due)), 8) end
        end
    end
    return true
end

function step.stopped(trip, dt)
    if not hold(trip, dt) then return finish(trip) end
    if treason(trip, dt) then return end
    local riders = Trips.passengers(trip)
    if collect(trip, dt, riders) then
        trip.empty = 0
        if #riders == 0 then return end
    else
        trip.scold = nil
    end
    if closing(trip, dt) then return end
    if #riders > 0 then
        trip.empty = 0
        if Crew.outside(trip) and not trip.rode and not someoneBoarding(trip) then Crew.recall(trip) end
        Crew.collect(trip, false)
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
    -- Con cosas en los asientos espera mas; al irse las deja en el piso.
    if trip.empty > (luggage and 60 or trip.rode and 8 or 25) and (near > 3 or trip.empty > 70) then
        tell(trip, text("bye"), 4)
        leave(trip)
    end
end

function step.starting(trip, dt)
    if not hold(trip, dt) then return finish(trip) end
    if treason(trip, dt) then return end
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
    Crew.recall(trip)
    Crew.collect(trip, trip.clock > 24)
    if Crew.outside(trip) and trip.clock > 1 and not trip.hurried then
        trip.hurried = true
        tell(trip, text("wait_crew"), 5)
    end
    if trip.clock < 0.8 or Crew.outside(trip) then return end
    trip.hurried = nil
    local length = lxtd_go(trip.id, trip.dest.x, trip.dest.y)
    if not length or length < 25 then
        tell(trip, text(length and "already_there" or "no_route", trip.dest.name))
        trip.dest = nil
        return setState(trip, "stopped")
    end
    local fare = Trips.estimate(trip, length)
    Trips.useCredit(trip)
    trip.metered = true -- empieza a contar la primera vez que sale con gente
    setState(trip, "riding")
    trip.meterX, trip.back = nil, trip.back or { x = trip.vehicle:getX(), y = trip.vehicle:getY() }
    trip.rode = true
    lights(trip)
    local message = text("riding", trip.dest.name, LXTD.distance(length), LXTD.duration(LXTD.seconds(length, trip.kind)))
    if fare > 0 then message = message .. " " .. text("riding_fare", tostring(fare)) end
    if fare > trip.paid + pocket(trip) then message = message .. " " .. text("riding_poor") end
    tell(trip, message, 10)
end

local function stopped(trip, message)
    trip.stopping, trip.dest = false, nil
    setState(trip, "stopped")
    trip.asked = true -- no vuelve a abrir el menu solo
    trip.anger = 0
    local due = Trips.due(trip)
    if message then tell(trip, due > 0 and message .. " " .. text("due", tostring(due)) or message, 8) end
end

-- Llego: los suyos bajan a cubrir, y abre la cuenta al que va adelante.
local function deliver(trip)
    stopped(trip, text("arrived", trip.dest.name))
    local riders = Trips.passengers(trip)
    Crew.deploy(trip, "cover", riders[1])
    if riders[1] and Trips.due(trip) > 0 then
        after(1.5, function()
            if trip.state == "stopped" and riders[1]:getVehicle() == trip.vehicle and LXTD.Deal then LXTD.Deal.open(riders[1], trip) end
        end)
    end
end

-- Va a donde esta una persona: si se corrio bastante, cambia el rumbo.
local function follow(trip, dt)
    local dest = trip.dest
    if not dest or not dest.follow then return end
    trip.chase = (trip.chase or 0) + dt
    if trip.chase < 2 then return end
    trip.chase, trip.turnWait = 0, (trip.turnWait or 0) - 2
    local x, y, vehicle = LXTD.Places.locate(dest.follow)
    if not x then return end -- sin noticias: va al ultimo lugar donde estaba
    if vehicle and vehicle == trip.vehicle then
        trip.stopping = true
        return
    end
    local moved = LXTD.far(x, y, dest.x, dest.y)
    if moved < math.max(30, lxtd_left(trip.id) * 0.08) then return end
    if lxtd_retarget(trip.id, x, y) then
        dest.x, dest.y = x, y
    elseif trip.turnWait <= 0 then -- pegar la vuelta cuesta: no mas de una cada tanto
        dest.x, dest.y, trip.turnWait, trip.reroute = x, y, 20, true
    end
end

local function gasLevel(trip)
    local tank = trip.vehicle:getPartById("GasTank")
    if not tank or tank:getContainerCapacity() <= 0 then return 1, nil end
    return tank:getContainerContentAmount() / tank:getContainerCapacity(), tank
end

function step.riding(trip, dt)
    local riders = Trips.passengers(trip)
    for _, player in ipairs(riders) do trip.debtors[player:getPlayerNum()] = true end
    if #riders == 0 then trip.stopping, trip.reroute = true, false end
    local braking = trip.stopping or trip.reroute or trip.thirsty or trip.treason
    local result = lxtd_drive(trip.id, braking and 0 or LXTD.cruise(trip.kind))
    if result == "gone" then return finish(trip) end
    runMeter(trip, dt)
    Crew.shoot(trip, dt)
    if braking and trip.vehicle:getCurrentAbsoluteSpeedKmHour() < 1.5 then
        if trip.treason then return stopped(trip) end
        if trip.stopping then
            trip.thirsty, trip.reroute = false, false
            return stopped(trip, text("stopped"))
        end
        if trip.thirsty then
            trip.thirsty, trip.reroute = false, false
            setState(trip, "refuel")
            return tell(trip, text("refuel"), 7)
        end
        trip.reroute = false
        trip.clock, trip.warned = 1, false
        trip.state = "starting"
        return
    end
    if result == "arrived" then return deliver(trip) end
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
    if not braking then follow(trip, dt) end
    trip.check = trip.check + dt
    if trip.check > 5 then
        trip.check = 0
        lights(trip)
        remember(trip)
        if gasLevel(trip) < LOW_GAS then trip.thirsty = true end
    end
end

-- El reloj no corre: la nafta va por cuenta de la casa.
function step.refuel(trip, dt)
    if not hold(trip, dt) then return finish(trip) end
    if treason(trip, dt) then return end
    if #Trips.passengers(trip) == 0 then return stopped(trip) end
    if trip.clock < CAN_TIME then return end
    local _, tank = gasLevel(trip)
    if tank then tank:setContainerContentAmount(tank:getContainerCapacity()) end
    setState(trip, "starting")
end

function step.leaving(trip, dt)
    if #Trips.passengers(trip) > 0 then return stopped(trip) end
    local result = lxtd_drive(trip.id, LXTD.cruise(trip.kind))
    if result == "blocked" and nearest(trip) < 40 and lxtd_hop(trip.id) then result = "drive" end
    if result ~= "drive" or trip.clock > 90 or not lxtd_hasRoom(trip.id) then finish(trip) end
end

-- ---------------------------------------------------------------- reloj

-- Taxis de una partida guardada: con pasajeros se retoma, vacio se va.
local function adoptStrays()
    local found = lxtd_strays()
    for i = 1, #found do
        local vehicle = found[i]
        local saved, riders, occupied = vehicle:getModData().LXTD, {}, false
        for _, player in ipairs(LXTD.players()) do
            if player:getVehicle() == vehicle then riders[player:getPlayerNum()], occupied = true, true end
        end
        if occupied then
            local kind = LXTD.KINDS[saved.kind] and saved.kind or "common"
            local trip = {
                id = lxtd_adopt(vehicle), vehicle = vehicle, owner = saved.owner or 0, x = vehicle:getX(), y = vehicle:getY(),
                street = "", kind = kind, crew = Crew.hire(kind), debtors = riders, tiles = saved.tiles or 0, paid = saved.paid or 0,
                metered = saved.metered, rode = saved.metered, back = saved.backX and { x = saved.backX, y = saved.backY },
                state = "stopped", clock = 0, empty = 0, check = 0, asked = false,
            }
            Trips.list[#Trips.list + 1] = trip
            Crew.seat(trip)
            if saved.name then
                trip.asked = true
                local who = saved.player and { player = saved.player } or saved.friend and { friend = saved.friend } or nil
                Trips.choose(trip, { name = saved.name, x = saved.x, y = saved.y, follow = who })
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
    Crew.update()
    Fights.update(dt)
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
            close(trip)
            pcall(Crew.dismiss, trip.crew)
            pcall(lxtd_finish, trip.id, true)
        end
    end
end

function Trips.start()
    Trips.list = {}
    LXTD.Voice.reset()
    Crew.start()
    Fights.start()
    Trips.ready = LXTD.javaLoaded() and LXTD.supported()
    if Trips.ready then lxtd_load() end
end

Events.OnGameStart.Add(Trips.start)
Events.OnTick.Add(Trips.update)

return Trips
