--[[
    LX_TaxiDriver - lo que dice el taxista, abajo en la pantalla de cada jugador.
    Un cartel por jugador, que no tapa clics y se va solo.
]]

require "LXTD_Core"
require "ISUI/ISUIElement"

local Voice = {}
LXTD.Voice = Voice

local FONT, PAD = UIFont.Medium, 10
local panels, pending = {}, {}

local Panel = ISUIElement:derive("LXTD_VoicePanel")

local function wrap(text, width)
    local lines, line = {}, ""
    for word in string.gmatch(text, "%S+") do
        local longer = line == "" and word or line .. " " .. word
        if line ~= "" and getTextManager():MeasureStringX(FONT, longer) > width then
            lines[#lines + 1] = line
            line = word
        else
            line = longer
        end
    end
    lines[#lines + 1] = line
    return lines
end

function Panel:setMessage(text, seconds)
    local screen = getPlayerScreenWidth(self.playerNum)
    self.lines = wrap(text, math.min(560, screen - 60) - PAD * 2)
    self.untilMs = getTimestampMs() + seconds * 1000
    self.step = getTextManager():getFontHeight(FONT) + 2
    local width = getTextManager():MeasureStringX(UIFont.Small, LXTD.text("name"))
    for _, line in ipairs(self.lines) do width = math.max(width, getTextManager():MeasureStringX(FONT, line)) end
    self:setWidth(width + PAD * 2)
    self:setHeight((#self.lines) * self.step + PAD * 2 + 16)
end

function Panel:prerender()
    if getTimestampMs() > self.untilMs then
        self:setVisible(false)
        return
    end
    -- Se recalcula siempre: la pantalla dividida puede cambiar en medio de la partida.
    self:setX(getPlayerScreenLeft(self.playerNum) + (getPlayerScreenWidth(self.playerNum) - self.width) / 2)
    -- debajo de los menus circulares y arriba de la barra de objetos, tambien con 720 de alto
    self:setY(getPlayerScreenTop(self.playerNum) + getPlayerScreenHeight(self.playerNum) - 72 - self.height)
    self:drawRect(0, 0, self.width, self.height, 0.72, 0.05, 0.05, 0.05)
    self:drawRect(0, 0, 4, self.height, 0.95, 0.98, 0.78, 0.12)
    self:drawText(LXTD.text("name"), PAD, PAD - 4, 0.98, 0.78, 0.12, 1, UIFont.Small)
    for i, line in ipairs(self.lines) do
        self:drawText(line, PAD, PAD + 14 + (i - 1) * self.step, 1, 1, 1, 1, FONT)
    end
end

local function panelOf(playerNum)
    local panel = panels[playerNum]
    if not panel then
        panel = Panel:new(0, 0, 10, 10)
        panel.playerNum = playerNum
        panel:initialise()
        panel:instantiate()
        panel.javaObject:setConsumeMouseEvents(false)
        panel:addToUIManager()
        panels[playerNum] = panel
    end
    return panel
end

function Voice.say(player, text, seconds)
    if not player then return end
    local panel = panelOf(player:getPlayerNum())
    panel:setMessage(text, seconds or 7)
    panel:setVisible(true)
    panel:bringToTop()
end

-- Llama a fn dentro de unos segundos de juego sin pausa.
function Voice.after(seconds, fn) pending[#pending + 1] = { left = seconds, fn = fn } end

function Voice.update(dt)
    for i = #pending, 1, -1 do
        local item = pending[i]
        item.left = item.left - dt
        if item.left <= 0 then
            table.remove(pending, i)
            item.fn()
        end
    end
end

function Voice.reset()
    for _, panel in pairs(panels) do panel:removeFromUIManager() end
    panels, pending = {}, {}
end

return Voice
