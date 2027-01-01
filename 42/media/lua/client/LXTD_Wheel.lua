--[[
    LX_TaxiDriver - el menu circular "TaxiDriver". Es uno propio por jugador, asi no pisa al del juego.
      - se entra desde los del juego: el de gestos (Q, o cruceta abajo) y el del vehiculo (V, o cruceta arriba)
      - en teclado, directo con una tecla (F7, se cambia en las opciones; si otro mod la usa, ver LXTD_Keys)
      - con mando se elige con el stick derecho y A, o soltando la cruceta; B vuelve
]]

require "LXTD_Actions"
require "LXTD_Keys"
require "ISUI/ISRadialMenu"
require "ISUI/ISEmoteRadialMenu"
require "Vehicles/ISUI/ISVehicleMenu"

local Wheel = ISRadialMenu:derive("LXTD_Wheel")
LXTD.Wheel = Wheel

local INNER, OUTER, TEXT_WIDTH = 100, 200, 250
local wheels = {}
local text = LXTD.text

local function icon(name, off) return getTexture("media/ui/LXTD/" .. name .. (off and "_off" or "") .. ".png") end

-- El centro del circulo muestra un renglon por cada salto de linea.
local function lines(message)
    local out, line = {}, ""
    for word in string.gmatch(message, "%S+") do
        local longer = line == "" and word or line .. " " .. word
        if line ~= "" and getTextManager():MeasureStringX(UIFont.Medium, longer) > TEXT_WIDTH then
            out[#out + 1] = line
            line = word
        else
            line = longer
        end
    end
    out[#out + 1] = line
    return table.concat(out, "\n")
end

function Wheel:refill()
    local depth = #self.stack
    self.actions = self.stack[depth]()
    if depth > 1 then self.actions[#self.actions + 1] = { text = text("back"), icon = "return", run = false } end
    self:clear()
    for _, action in ipairs(self.actions) do
        local more = action.off or action.detail
        local name = lines(action.text)
        self:addSlice(more and name .. "\n" .. lines(more) or name, icon(action.icon, action.off ~= nil))
    end
end

function Wheel:back()
    if #self.stack <= 1 then return self:undisplay() end
    table.remove(self.stack)
    self:refill()
end

-- index desde 1; 0 es que no hay nada marcado.
function Wheel:pick(index)
    local action = self.actions[index]
    if not action or action.off then return end
    if action.run == false then return self:back() end
    if action.menu then
        self.stack[#self.stack + 1] = action.menu
        return self:refill()
    end
    self:undisplay()
    if not self.player:isDead() then action.run() end
end

function Wheel:onMouseDown(x, y)
    if self.joyfocus then return end
    local index = self.javaObject:getSliceIndexFromMouse(x, y) + 1
    if index > 0 then self:pick(index) else self:undisplay() end
end

function Wheel:onJoypadDown(button, joypadData)
    if button == Joypad.AButton then
        self:pick(self.javaObject:getSliceIndexFromJoypad(joypadData.id) + 1)
    elseif button == Joypad.BButton then
        self:back()
    end
end

function Wheel:onJoypadButtonReleased(button, joypadData)
    if button ~= Joypad.DPadUp and button ~= Joypad.DPadDown then return end
    local index = self.javaObject:getSliceIndexFromJoypad(joypadData.id) + 1
    if index > 0 then self:pick(index) else self:undisplay() end
end

-- El del juego suelta el mando solo si ya lo habia tomado; aca puede abrirse y cerrarse en el mismo cuadro.
function Wheel:undisplay()
    ISRadialMenu.undisplay(self)
    local pad = JoypadState.players[self.playerNum + 1]
    if pad and pad.focus == self then pad.focus = nil end
end

-- builder devuelve las acciones del primer nivel; sin el, el menu entero.
function Wheel.open(player, builder)
    local num = player:getPlayerNum()
    local wheel = wheels[num]
    if not wheel then
        wheel = Wheel:new(0, 0, INNER, OUTER, num)
        wheel:initialise()
        wheel:instantiate()
        wheels[num] = wheel
    end
    local vanilla = getPlayerRadialMenu(num)
    if vanilla and vanilla:isReallyVisible() then vanilla:undisplay() end
    wheel.player, wheel.stack = player, { builder or function() return LXTD.Actions.root(player) end }
    wheel:refill()
    wheel:center()
    wheel:addToUIManager()
    if JoypadState.players[num + 1] then
        setJoypadFocus(num, wheel)
        player:setJoypadIgnoreAimUntilCentered(true)
    end
end

function Wheel.visible(player)
    local wheel = wheels[player:getPlayerNum()]
    return wheel ~= nil and wheel:isReallyVisible()
end

-- ---------------------------------------------------------------- entradas

-- El de gestos: solo en el primer nivel.
local fillMenu = ISEmoteRadialMenu.fillMenu
function ISEmoteRadialMenu:fillMenu(submenu, ...)
    fillMenu(self, submenu, ...)
    if submenu or not LXTD.javaLoaded() then return end
    getPlayerRadialMenu(self.playerNum):addSlice("TaxiDriver", icon("taxi"), Wheel.open, self.character)
end

local showRadialMenu = ISVehicleMenu.showRadialMenu
function ISVehicleMenu.showRadialMenu(player, ...)
    showRadialMenu(player, ...)
    if not player or not LXTD.javaLoaded() then return end
    local menu = getPlayerRadialMenu(player:getPlayerNum())
    if not menu or not menu:isReallyVisible() then return end -- la llamada lo cerro
    local trip = LXTD.Trips.at(player)
    if trip and not player:getVehicle() and trip.vehicle == ISVehicleMenu.getVehicleToInteractWith(player) then
        local action = LXTD.Actions.board(player, trip, false)
        menu:addSlice(action.text, icon("board"), action.run)
    end
    menu:addSlice("TaxiDriver", icon("taxi"), Wheel.open, player)
end

LXTD.Keys.add("taxi", text("name"), LXTD.cfg)

local function onKey(key)
    if not LXTD.Trips.ready or getGameSpeed() == 0 or not LXTD.Keys.pressed("taxi", key) then return end
    local player = getSpecificPlayer(0)
    if not player or player:isDead() then return end
    if Wheel.visible(player) then wheels[0]:undisplay() else Wheel.open(player) end
end

Events.OnKeyPressed.Add(onKey)
Events.OnGameStart.Add(function()
    wheels = {}
    LXTD.Voice.after(6, LXTD.Keys.announce)
end)

return Wheel
