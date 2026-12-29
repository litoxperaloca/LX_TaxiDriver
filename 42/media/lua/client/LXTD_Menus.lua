--[[
    LX_TaxiDriver - menus. Todos se abren para el jugador que los pidio y andan con mando:
      - clic derecho (o el boton de menu del inventario) sobre una radio, en un inventario o en el mundo: llamar, ver
        cuanto falta, cancelar, elegir destino
      - menu circular del vehiculo (V, o cruceta arriba): subir, elegir destino, parar
      - clic derecho en el mundo: subir, elegir destino, parar
]]

require "LXTD_Core"
require "LXTD_Trips"
require "Vehicles/ISUI/ISVehicleMenu"

local Menus = {}
LXTD.Menus = Menus

local Trips, text = LXTD.Trips, LXTD.text

local function tooltip(option, message)
    option.notAvailable = true
    local tip = ISInventoryPaneContextMenu.addToolTip()
    tip.description = message
    option.toolTip = tip
end

local function info(context, message)
    local option = context:addOption(message, nil, nil)
    option.notAvailable = true
end

-- ---------------------------------------------------------------- opciones

-- Asiento de pasajero libre mas cercano. El 0 es el del taxista.
local function freeSeat(player, vehicle)
    for seat = 1, vehicle:getMaxPassengers() - 1 do
        if not vehicle:isSeatOccupied(seat) and vehicle:isSeatInstalled(seat)
            and not vehicle:isEnterBlocked(player, seat) then return seat end
    end
end

function Menus.board(player, vehicle)
    local seat = freeSeat(player, vehicle)
    if seat then
        ISVehicleMenu.onEnter(player, vehicle, seat)
    else
        LXTD.Voice.say(player, text("no_seat"))
    end
end

local function canBoard(player, trip)
    return trip and trip.vehicle and not player:getVehicle()
        and (trip.state == "waiting" or trip.state == "stopped" or trip.state == "starting")
end

local function addDestinations(context, player, trip)
    if trip.state == "riding" and trip.dest then
        local far, time = Trips.left(trip)
        info(context, text("menu_left", trip.dest.name, far, time))
    end
    for _, entry in ipairs(Trips.destinations(trip.vehicle:getX(), trip.vehicle:getY())) do
        if not (trip.dest and trip.dest.name == entry.town.name) then
            context:addOption(text("menu_town", entry.town.name, LXTD.distance(entry.tiles),
                LXTD.duration(LXTD.seconds(entry.tiles))), trip, Trips.choose, entry.town)
        end
    end
    if trip.state == "riding" or trip.state == "starting" then
        context:addOption(text("menu_stop"), trip, Trips.stopHere)
    end
end

-- Menu suelto con los pueblos, en el medio de la pantalla de ese jugador.
function Menus.openDestinations(player)
    local trip = Trips.riddenBy(player)
    if not trip then return end
    local num = player:getPlayerNum()
    local x = getPlayerScreenLeft(num) + getPlayerScreenWidth(num) / 2 - 130
    local y = getPlayerScreenTop(num) + getPlayerScreenHeight(num) * 0.22
    local context = ISContextMenu.get(num, x, y)
    context.origin = nil
    addDestinations(context, player, trip)
    if JoypadState.players[num + 1] then
        context.mouseOver = 1
        setJoypadFocus(num, context)
    end
end

-- ---------------------------------------------------------------- radio

-- Camina hasta una radio del mundo y llama desde ahi.
function Menus.walkAndCall(player, radio, square)
    local function call()
        local problem = LXTD.radioProblem(radio)
        if problem then LXTD.Voice.say(player, text(problem)) else Trips.call(player, radio) end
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

-- Llamar, o ver cuanto falta y cancelar. Con square, la radio esta en el mundo y hay que ir hasta ella.
local function addCall(context, player, radio, square)
    local trip = Trips.ownedBy(player)
    if trip then
        if trip.state == "coming" then
            local far, time = Trips.left(trip)
            info(context, text("menu_coming", far, time))
        end
        context:addOption(text("menu_cancel"), trip, Trips.cancel)
        return
    end
    local option = context:addOption(text("menu_call"), player, square and Menus.walkAndCall or Trips.call, radio, square)
    local ok, reason = Trips.canCall(player)
    local problem = LXTD.radioProblem(radio)
    if not ok then
        tooltip(option, reason)
    elseif problem then
        tooltip(option, text(problem))
    end
end

local function addWhere(context, player, trip)
    local option = context:addOption(text("menu_where"), nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(option, sub)
    addDestinations(sub, player, trip)
end

local function onItemMenu(num, context, items)
    local player = getSpecificPlayer(num)
    if not player or player:isDead() then return end
    local radios = {}
    for _, item in ipairs(ISInventoryPane.getActualItems(items)) do
        if LXTD.isRadio(item) then radios[#radios + 1] = item end
    end
    if #radios == 0 then return end
    local riding = Trips.riddenBy(player)
    if riding then addWhere(context, player, riding) else addCall(context, player, LXTD.bestRadio(radios)) end
end

-- ---------------------------------------------------------------- mundo

local function nearbyTaxi(player)
    for _, trip in ipairs(Trips.list) do
        if canBoard(player, trip) and trip.vehicle:DistToSquared(player) < 64 then return trip end
    end
end

-- La radio que hay donde se hizo clic, apoyada o tirada en el piso, y su tile.
local function radioAt(worldobjects)
    local radios, squares, seen = {}, {}, {}
    for _, clicked in ipairs(worldobjects) do
        local square = clicked:getSquare()
        if square and not seen[square] then
            seen[square] = true
            local objects = square:getObjects()
            for i = 0, objects:size() - 1 do
                local object = objects:get(i)
                if instanceof(object, "IsoWorldInventoryObject") then object = object:getItem() end
                if LXTD.isRadio(object) then
                    radios[#radios + 1] = object
                    squares[object] = square
                end
            end
        end
    end
    local radio = LXTD.bestRadio(radios)
    if radio then return radio, squares[radio] end
end

local function onWorldMenu(num, context, worldobjects, test)
    local player = getSpecificPlayer(num)
    if not player or player:isDead() then return end
    local riding = Trips.riddenBy(player)
    if riding then
        if test then return ISWorldObjectContextMenu.setTest() end
        return addWhere(context, player, riding)
    end
    if player:getVehicle() then return end
    local near = nearbyTaxi(player)
    local radio, square = radioAt(worldobjects)
    if not near and not radio then return end
    if test then return ISWorldObjectContextMenu.setTest() end
    if near then context:addOption(text("menu_board"), player, Menus.board, near.vehicle) end
    if radio then addCall(context, player, radio, square) end
end

-- ---------------------------------------------------------------- menu circular

local showRadialMenu = ISVehicleMenu.showRadialMenu

function ISVehicleMenu.showRadialMenu(player, ...)
    showRadialMenu(player, ...)
    if not player or not LXTD.javaLoaded() then return end
    local menu = getPlayerRadialMenu(player:getPlayerNum())
    if not menu or not menu:isReallyVisible() then return end -- la llamada lo cerro
    local icon = getTexture("media/ui/LXTD_taxi.png")
    local trip = Trips.riddenBy(player)
    if trip then
        menu:addSlice(text("menu_where"), icon, Menus.openDestinations, player)
        if trip.state == "riding" then
            menu:addSlice(text("menu_stop"), getTexture("media/ui/vehicles/vehicle_exit.png"), Trips.stopHere, trip)
        end
        return
    end
    trip = Trips.byVehicle(ISVehicleMenu.getVehicleToInteractWith(player))
    if canBoard(player, trip) then menu:addSlice(text("menu_board"), icon, Menus.board, player, trip.vehicle) end
end

Events.OnFillInventoryObjectContextMenu.Add(onItemMenu)
Events.OnFillWorldObjectContextMenu.Add(onWorldMenu)

return Menus
