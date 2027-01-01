--[[
    LX_TaxiDriver - todo lo que se le puede pedir al taxi, en una sola lista que usan el menu circular y los de clic
    derecho. Cada accion es { text, detail, icon, off, run, menu }: off es el motivo por el que no se puede ahora,
    menu arma las acciones de adentro.
]]

require "LXTD_Core"
require "LXTD_Trips"
require "TimedActions/ISWalkToTimedAction"

local Actions = {}
LXTD.Actions = Actions

local Trips, Places, Money, text = LXTD.Trips, LXTD.Places, LXTD.Money, LXTD.text

-- ---------------------------------------------------------------- subir

-- Asiento de pasajero libre mas cercano. El 0 es el del taxista.
local function freeSeat(player, vehicle)
    for seat = 1, vehicle:getMaxPassengers() - 1 do
        if not vehicle:isSeatOccupied(seat) and vehicle:isSeatInstalled(seat)
            and not vehicle:isEnterBlocked(player, seat) then return seat end
    end
end

local function board(player, trip)
    local seat = trip.vehicle and freeSeat(player, trip.vehicle)
    if seat then
        ISVehicleMenu.onEnter(player, trip.vehicle, seat)
    else
        LXTD.Voice.say(player, text("no_seat"))
    end
end

-- ---------------------------------------------------------------- llamar

-- Camina hasta una radio del mundo y llama desde ahi.
function Actions.walkAndCall(player, radio, square, kind)
    local function call()
        local problem = LXTD.radioProblem(radio)
        if problem then LXTD.Voice.say(player, text(problem)) else Trips.call(player, radio, kind) end
    end
    local dx = math.abs(square:getX() + 0.5 - player:getX())
    local dy = math.abs(square:getY() + 0.5 - player:getY())
    if dx <= 1.6 and dy <= 1.6 and player:getSquare():canReachTo(square) then return call() end
    local spot = AdjacentFreeTileFinder.Find(square, player)
    if not spot then return LXTD.Voice.say(player, text("radio_far")) end
    local walk = ISWalkToTimedAction:new(player, spot)
    walk:setOnComplete(call)
    ISTimedActionQueue.clear(player)
    ISTimedActionQueue.add(walk)
end

local function rate(kind)
    local price = LXTD.cfg.price / 100
    if price <= 0 then return text("free") end
    return text("rate", Money.show(LXTD.KINDS[kind].flag * price), Money.show(LXTD.KINDS[kind].perKm * price))
end

local function kinds(player, radio, square)
    local list = {}
    for _, kind in ipairs(LXTD.KIND_ORDER) do
        local ok, reason = Trips.canCall(player, kind)
        list[#list + 1] = {
            text = text("kind_" .. kind), detail = rate(kind), icon = "kind_" .. kind, off = not ok and reason or nil,
            run = function()
                if square then Actions.walkAndCall(player, radio, square, kind) else Trips.call(player, radio, kind) end
            end,
        }
    end
    return list
end

-- Sin radio (nil), o con una que no anda, queda apagada con el motivo. Con square, la radio esta en el mundo.
function Actions.call(player, radio, square)
    local action = { text = text("menu_call"), icon = "call", menu = function() return kinds(player, radio, square) end }
    local ok, reason = Trips.canCall(player)
    local problem = radio and LXTD.radioProblem(radio)
    local trip = Trips.ownedBy(player)
    if trip then
        action.off = trip.state == "coming" and text("menu_coming", Trips.left(trip)) or text("have_taxi")
    elseif not radio then
        action.off = text("radio_none")
    elseif not ok then
        action.off = reason
    elseif problem then
        action.off = text(problem)
    end
    return action
end

function Actions.cancel(player)
    local trip = Trips.ownedBy(player)
    local riding = trip and trip.vehicle and #Trips.passengers(trip) > 0
    return {
        text = text("menu_cancel"), icon = "cancel", run = function() Trips.cancel(trip) end,
        off = not trip and text("no_taxi_called") or riding and text("cancel_riding") or Trips.due(trip) > 0 and text("due", tostring(Trips.due(trip))) or nil,
    }
end

-- ---------------------------------------------------------------- a donde

local function destination(trip, dest, icon)
    local detail = LXTD.distance(dest.tiles) .. ", " .. LXTD.duration(LXTD.seconds(dest.tiles, trip.kind))
    if LXTD.cfg.price > 0 then detail = detail .. ", " .. text("fare", tostring(Trips.estimate(trip, dest.tiles))) end
    return {
        text = dest.name, detail = detail, icon = icon, run = function() Trips.choose(trip, dest) end,
        off = trip.dest and trip.dest.name == dest.name and text("going_there") or nil,
    }
end

local function group(key, icon, trip, list, iconOf)
    return {
        text = text(key), icon = icon, off = #list == 0 and text("nothing_near") or nil,
        menu = function()
            local out = {}
            for i, dest in ipairs(list) do out[i] = destination(trip, dest, iconOf(dest)) end
            return out
        end,
    }
end

function Actions.destinations(trip)
    local list = {}
    for _, person in ipairs(Places.people(trip)) do
        local num = person.follow.player
        list[#list + 1] = destination(trip, person, num and "player" .. (num + 1) or "friend")
    end
    list[#list + 1] = group("menu_places", "places", trip, Places.near(trip), function(dest) return "place_" .. dest.kind end)
    list[#list + 1] = group("menu_towns", "towns", trip, Places.towns(trip), function(dest) return "town_" .. string.gsub(dest.town, " ", "") end)
    local back = Places.back(trip)
    if back then list[#list + 1] = destination(trip, back, "back") end
    return list
end

-- Las que necesitan un taxi al lado (o ir en el): si no hay, quedan apagadas.
function Actions.where(trip, riding)
    return {
        text = text("menu_where"), icon = "where", off = not trip and text("no_taxi_here") or not riding and text("get_in_first") or nil,
        menu = function() return Actions.destinations(trip) end,
    }
end

function Actions.board(player, trip, riding)
    return {
        text = text("menu_board"), icon = "board", run = function() board(player, trip) end,
        off = not trip and text("no_taxi_here") or riding and text("already_in") or nil,
    }
end

function Actions.stop(trip, riding)
    local moving = riding and (trip.state == "riding" or trip.state == "starting" or trip.state == "refuel")
    return { text = text("menu_stop"), icon = "stop", run = function() Trips.stopHere(trip) end, off = not moving and text("not_moving") or nil }
end

function Actions.pay(player, trip)
    local due = trip and Trips.due(trip) or 0
    return {
        text = text("menu_pay"), detail = due > 0 and text("due", tostring(due)) or nil, icon = "pay",
        off = not trip and text("no_taxi_here") or nil, run = function() LXTD.Deal.open(player, trip) end,
    }
end

function Actions.betray(player, trip)
    return {
        text = text("menu_betray"), icon = "betray",
        off = not trip and text("no_taxi_here") or not LXTD.Crew.available() and text("no_bandits") or trip.treason and text("betrayed") or nil,
        menu = function()
            return {
                { text = text("betray_yes"), detail = text("betray_warn"), icon = "betray", run = function() Trips.betray(trip, player) end },
                { text = text("betray_no"), icon = "cancel", run = function() end },
            }
        end,
    }
end

function Actions.meter(player)
    return { text = text(LXTD.Meter.shown(player) and "meter_hide" or "meter_show"), icon = "meter", run = function() LXTD.Meter.toggle(player) end }
end

-- El menu entero, siempre con las mismas ocho en el mismo lugar.
function Actions.root(player)
    local trip, riding = Trips.at(player), Trips.riddenBy(player) ~= nil
    local radio, square
    if not riding then radio, square = LXTD.findRadio(player) end
    local call = Actions.call(player, radio, square)
    if riding then call.off = text("already_in") end
    return {
        Actions.where(trip, riding), Actions.board(player, trip, riding), Actions.stop(trip, riding), Actions.pay(player, trip),
        call, Actions.cancel(player), Actions.betray(player, trip), Actions.meter(player),
    }
end

return Actions
