--[[
    LX_TaxiDriver - el taximetro: dos renglones arriba, al medio de la pantalla de cada jugador. Se ve mientras viene
    su taxi o va en uno, y se puede ocultar. Los textos se arman dos veces por segundo; dibujarlo es casi gratis.
]]

require "LXTD_Core"
require "LXTD_Trips"
require "ISUI/ISUIElement"

local Meter = {}
LXTD.Meter = Meter

local Trips, text = LXTD.Trips, LXTD.text
local FONT, PAD, EVERY = UIFont.Small, 8, 0.5
local panels, clock, showing = {}, 0, false

local Panel = ISUIElement:derive("LXTD_MeterPanel")

function Panel:setLines(title, detail)
    if title == self.title and detail == self.detail then return end
    self.title, self.detail = title, detail
    local width = math.max(getTextManager():MeasureStringX(FONT, title), getTextManager():MeasureStringX(FONT, detail))
    self.step = getTextManager():getFontHeight(FONT)
    self:setWidth(width + PAD * 2 + 4)
    self:setHeight(self.step * 2 + 6)
end

function Panel:prerender()
    local num = self.playerNum
    self:setX(getPlayerScreenLeft(num) + (getPlayerScreenWidth(num) - self.width) / 2)
    self:setY(getPlayerScreenTop(num) + 8)
    self:drawRect(0, 0, self.width, self.height, 0.65, 0.05, 0.05, 0.05)
    self:drawRect(0, 0, 4, self.height, 0.95, 0.98, 0.78, 0.12)
    self:drawText(self.title, PAD + 2, 2, 0.98, 0.78, 0.12, 1, FONT)
    self:drawText(self.detail, PAD + 2, 2 + self.step, 1, 1, 1, 1, FONT)
end

local function panelOf(num)
    local panel = panels[num]
    if not panel then
        panel = Panel:new(0, 0, 10, 10)
        panel.playerNum = num
        panel:initialise()
        panel:instantiate()
        panel.javaObject:setConsumeMouseEvents(false)
        panel:addToUIManager()
        panels[num] = panel
    end
    return panel
end

local function fares(trip) return text("fare", tostring(math.max(0, math.ceil(Trips.cost(trip) - 0.001)))) end

-- Los dos renglones para ese viaje, o nil si no hay nada que mostrar.
local function describe(trip, player)
    if trip.state == "coming" then
        local far, time = Trips.left(trip)
        return text("meter_coming"), far .. " - " .. time
    elseif trip.state == "waiting" then
        return text("meter_waiting"), LXTD.distance(LXTD.far(player:getX(), player:getY(), trip.vehicle:getX(), trip.vehicle:getY()))
    elseif trip.state == "riding" and trip.dest then
        local far, time = Trips.left(trip)
        return trip.dest.name, fares(trip) .. " - " .. far .. " - " .. time
    elseif trip.state == "refuel" then
        return text("meter_refuel"), fares(trip)
    elseif trip.state == "stopped" or trip.state == "starting" then
        local due = Trips.due(trip)
        if due > 0 then return text("meter_due"), text("fare", tostring(due)) end
        return text("meter_stopped"), fares(trip)
    end
end

local function hidden() local memory = LXTD.memory() memory.noMeter = memory.noMeter or {} return memory.noMeter end

-- Cada jugador lo prende y lo apaga por su cuenta; lo que no toco sigue la opcion del mod.
function Meter.shown(player)
    local own = hidden()[tostring(player:getPlayerNum())]
    if own == nil then return LXTD.cfg.meter end
    return not own
end

function Meter.toggle(player)
    hidden()[tostring(player:getPlayerNum())] = Meter.shown(player)
    clock = EVERY
end

local function update()
    if not Trips.ready or getGameSpeed() == 0 then return end
    clock = clock + getGameTime():getTimeDelta()
    if clock < EVERY then return end
    clock = 0
    if #Trips.list == 0 and not showing then return end
    showing = false
    for num = 0, getNumActivePlayers() - 1 do
        local player, title, detail = getSpecificPlayer(num), nil, nil
        if player and not player:isDead() and #Trips.list > 0 and Meter.shown(player) then
            local trip = Trips.riddenBy(player) or Trips.ownedBy(player)
            if trip then title, detail = describe(trip, player) end
        end
        if title then
            local panel = panelOf(num)
            panel:setLines(title, detail)
            panel:setVisible(true)
            showing = true
        elseif panels[num] then
            panels[num]:setVisible(false)
        end
    end
end

Events.OnTick.Add(update)
Events.OnGameStart.Add(function()
    for _, panel in pairs(panels) do panel:removeFromUIManager() end
    panels = {}
end)

return Meter
