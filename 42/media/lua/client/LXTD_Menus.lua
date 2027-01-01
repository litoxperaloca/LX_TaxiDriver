--[[
    LX_TaxiDriver - menus de clic derecho (o el boton de menu con mando). Muestran las mismas acciones que el circular:
      - sobre una radio, en un inventario o en el mundo: llamar, ver cuanto falta, cancelar
      - en el taxi o al lado: subir, y un submenu con lo demas
]]

require "LXTD_Actions"
require "LXTD_Wheel"

local Menus = {}
LXTD.Menus = Menus

local Actions, Trips, text = LXTD.Actions, LXTD.Trips, LXTD.text

local function run(action) action.run() end

-- Agrega una accion, con las de adentro como submenu.
local function add(context, action)
    local label = action.detail and action.text .. " (" .. action.detail .. ")" or action.text
    local option = context:addOption(label, action, not action.menu and run or nil)
    if action.off then
        option.notAvailable = true
        option.onSelect = nil
        local tip = ISInventoryPaneContextMenu.addToolTip()
        tip.description = action.off
        option.toolTip = tip
    elseif action.menu then
        local sub = ISContextMenu:getNew(context)
        context:addSubMenu(option, sub)
        for _, inner in ipairs(action.menu()) do add(sub, inner) end
    end
    return option
end

-- El menu de destinos del que se subio, sin que tenga que buscarlo.
function Menus.openDestinations(player)
    local trip = Trips.riddenBy(player)
    if trip then LXTD.Wheel.open(player, function() return Actions.destinations(trip) end) end
end

-- Lo que se le puede pedir al taxi en el que va, o al que tiene al lado.
local function addTaxi(context, player, trip, riding)
    add(context, { text = "TaxiDriver", menu = function()
        local list = {}
        if riding then
            list = { Actions.where(trip, true), Actions.stop(trip, true) }
            if trip.state == "riding" and trip.dest then
                local far, time = Trips.left(trip)
                table.insert(list, 1, { text = text("menu_left", trip.dest.name, far, time), off = text("going_there") })
            end
        end
        list[#list + 1] = Actions.pay(player, trip)
        list[#list + 1] = Actions.betray(player, trip)
        list[#list + 1] = Actions.meter(player)
        return list
    end })
end

-- Llamar, o ver cuanto falta y cancelar.
local function addCall(context, player, radio, square)
    local trip = Trips.ownedBy(player)
    if not trip then return add(context, Actions.call(player, radio, square)) end
    if trip.state == "coming" then context:addOption(text("menu_coming", Trips.left(trip)), nil, nil).notAvailable = true end
    add(context, Actions.cancel(player))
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
    if riding then addTaxi(context, player, riding, true) else addCall(context, player, LXTD.bestRadio(radios)) end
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
    local trip, riding = Trips.at(player), Trips.riddenBy(player) ~= nil
    if player:getVehicle() and not riding then return end
    local radio, square
    if not riding then radio, square = radioAt(worldobjects) end
    if not trip and not radio then return end
    if test then return ISWorldObjectContextMenu.setTest() end
    if trip and not riding then add(context, Actions.board(player, trip, false)) end
    if trip then addTaxi(context, player, trip, riding) end
    if radio then addCall(context, player, radio, square) end
end

Events.OnFillInventoryObjectContextMenu.Add(onItemMenu)
Events.OnFillWorldObjectContextMenu.Add(onWorldMenu)

return Menus
