--[[
    LX_TaxiDriver - menus. Todos se abren para el jugador que los pidio y andan con mando:
      - clic derecho (o el boton de menu del inventario) sobre un walkie: llamar, ver cuanto falta, cancelar, elegir destino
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

-- ---------------------------------------------------------------- walkie

local function onWalkieMenu(num, context, items)
    local player = getSpecificPlayer(num)
    if not player or player:isDead() then return end
    local walkie
    for _, item in ipairs(ISInventoryPane.getActualItems(items)) do
        if LXTD.isWalkie(item) then walkie = item break end
    end
    if not walkie then return end

    local riding = Trips.riddenBy(player)
    if riding then
        local option = context:addOption(text("menu_where"), nil, nil)
        local sub = ISContextMenu:getNew(context)
        context:addSubMenu(option, sub)
        addDestinations(sub, player, riding)
        return
    end
    local trip = Trips.ownedBy(player)
    if trip then
        if trip.state == "coming" then
            local far, time = Trips.left(trip)
            info(context, text("menu_coming", far, time))
        end
        context:addOption(text("menu_cancel"), trip, Trips.cancel)
        return
    end
    local option = context:addOption(text("menu_call"), player, Trips.call, walkie)
    local ok, reason = Trips.canCall(player)
    if not ok then
        tooltip(option, reason)
    elseif not player:getInventory():containsRecursive(walkie) then
        tooltip(option, text("take_walkie"))
    elseif not LXTD.walkieWorks(walkie) then
        tooltip(option, text("walkie_off"))
    end
end

-- ---------------------------------------------------------------- mundo

local function nearbyTaxi(player)
    for _, trip in ipairs(Trips.list) do
        if canBoard(player, trip) and trip.vehicle:DistToSquared(player) < 64 then return trip end
    end
end

local function onWorldMenu(num, context, worldobjects, test)
    local player = getSpecificPlayer(num)
    if not player or player:isDead() then return end
    local riding = Trips.riddenBy(player)
    local near = not riding and nearbyTaxi(player)
    if not riding and not near then return end
    if test then return ISWorldObjectContextMenu.setTest() end
    if near then
        context:addOption(text("menu_board"), player, Menus.board, near.vehicle)
        return
    end
    local option = context:addOption(text("menu_where"), nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(option, sub)
    addDestinations(sub, player, riding)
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

Events.OnFillInventoryObjectContextMenu.Add(onWalkieMenu)
Events.OnFillWorldObjectContextMenu.Add(onWorldMenu)

return Menus
