--[[
    LX_TaxiDriver - la ventana de pago y trueque: a la izquierda lo tuyo, a la derecha el baul del taxista.
    Lo que das cubre primero lo que te llevas y despues el viaje; lo que sobra queda a favor.

    Mando: cruceta para moverse, A uno mas, X todo o nada, LB elige solo lo justo, Y cierra el trato, B sale.
    Mouse: clic uno mas, clic derecho uno menos, rueda para bajar, y los botones de abajo.
]]

require "LXTD_Core"
require "LXTD_Trips"
require "ISUI/ISPanelJoypad"

local Deal = ISPanelJoypad:derive("LXTD_Deal")
LXTD.Deal = Deal

local Trips, Money, text = LXTD.Trips, LXTD.Money, LXTD.text
local SMALL, MEDIUM, PAD, ICON = UIFont.Small, UIFont.Medium, 10, 22
local open = {} -- por jugador

local function wide(message, font) return getTextManager():MeasureStringX(font or SMALL, message) end

-- ---------------------------------------------------------------- abrir y cerrar

function Deal.open(player, trip)
    if trip.state == "over" or not trip.vehicle then return end
    local num = player:getPlayerNum()
    if open[num] then open[num]:close() end
    local sw, sh = getPlayerScreenWidth(num), getPlayerScreenHeight(num)
    -- entre el taximetro y lo que dice el taxista
    local w, h = math.min(620, sw - 16), math.min(520, sh - 220)
    local panel = Deal:new(getPlayerScreenLeft(num) + (sw - w) / 2, getPlayerScreenTop(num) + math.min((sh - h) / 2, sh - 160 - h), w, h)
    panel.playerNum, panel.player, panel.trip = num, player, trip
    panel:initialise()
    panel:instantiate()
    Trips.useCredit(trip)
    panel:load()
    if Trips.due(trip) > 0 then panel:auto() end
    panel:addToUIManager()
    open[num] = panel
    if JoypadState.players[num + 1] then setJoypadFocus(num, panel) end
end

function Deal.openFor(trip)
    for _, panel in pairs(open) do if panel.trip == trip then return true end end
    return false
end

function Deal:close()
    open[self.playerNum] = nil
    self:removeFromUIManager()
    local pad = JoypadState.players[self.playerNum + 1]
    if pad and pad.focus == self then setJoypadFocus(self.playerNum, nil) end
end

-- ---------------------------------------------------------------- contenido

local function shorten(name, width)
    if wide(name) <= width then return name end
    while #name > 3 and wide(name .. "...") > width do name = string.sub(name, 1, #name - 1) end
    return name .. "..."
end

function Deal:load()
    self.step = math.max(ICON, getTextManager():getFontHeight(SMALL)) + 4
    self.head = PAD + getTextManager():getFontHeight(MEDIUM) + getTextManager():getFontHeight(SMALL) + 12
    self.foot = self.step * 2 + getTextManager():getFontHeight(SMALL) + PAD * 2
    self.rows = math.max(3, math.floor((self.height - self.head - self.foot) / self.step))
    self.half = (self.width - PAD * 3) / 2
    local trunk = Trips.trunk(self.trip)
    self.sides = { { list = Money.wallet(self.player) }, { list = trunk and Money.goods(trunk) or {} } }
    for _, side in ipairs(self.sides) do
        side.top, side.at = 1, 1
        for _, group in ipairs(side.list) do
            group.count, group.cost = 0, Money.show(group.value)
            group.label = shorten(group.name, self.half - ICON - 16 - wide(#group.items .. "/" .. #group.items .. "  " .. group.cost .. " "))
        end
    end
    self.side = #self.sides[1].list > 0 and 1 or 2
    self:sum()
end

function Deal:sum()
    local give, take = 0, 0
    for _, group in ipairs(self.sides[1].list) do give = give + group.count * group.value end
    for _, group in ipairs(self.sides[2].list) do take = take + group.count * group.value end
    self.give, self.take, self.note = give, take, nil
    self:owe()
end

-- Cuanto falta (o sobra, en negativo). Lo que se debe puede cambiar: el taximetro sigue andando.
function Deal:owe()
    self.missing = Trips.cost(self.trip) - self.trip.paid + self.take - self.give
    self.total = text("deal_total", Money.show(self.give), Money.show(self.take), tostring(Trips.due(self.trip)))
    if self.missing > 0.05 then
        self.result = text("deal_missing", tostring(math.ceil(self.missing - 0.001)))
    elseif self.missing < -0.95 then
        self.result = text("deal_credit", tostring(math.floor(0.001 - self.missing)))
    else
        self.result = text("deal_even")
    end
end

-- Elige de lo tuyo lo que hace falta para quedar a mano.
function Deal:auto()
    for _, group in ipairs(self.sides[1].list) do group.count = 0 end
    self:sum()
    if self.missing > 0.05 then
        for group, n in pairs((Money.pick(self.sides[1].list, self.missing))) do group.count = n end
    end
    self:sum()
end

function Deal:change(group, delta)
    if not group then return end
    local n = #group.items
    local jump = math.max(1, math.floor(n / 10)) -- las balas van de a varias
    if delta == "all" then
        group.count = group.count < n and n or 0
    elseif delta > 0 then
        group.count = group.count >= n and 0 or math.min(n, group.count + jump)
    else
        group.count = math.max(0, group.count - jump)
    end
    self:sum()
end

-- to puede faltar: si el auto no tiene baul, lo que se paga se va y listo.
local function move(group, to)
    for i = 1, group.count do
        local item = group.items[i]
        local from = item:getContainer()
        if from then
            from:Remove(item)
            from:setDrawDirty(true)
            if to then to:AddItem(item) end
        end
    end
end

function Deal:confirm()
    local trip, trunk = self.trip, Trips.trunk(self.trip)
    if self.give <= 0 and self.take <= 0 then return end
    self:owe()
    if self.take > 0 and self.missing > 0.05 then
        self.note = text("deal_short")
        return
    end
    for _, group in ipairs(self.sides[1].list) do move(group, trunk) end
    for _, group in ipairs(self.sides[2].list) do move(group, self.player:getInventory()) end
    if trunk then trunk:setDrawDirty(true) end
    self.player:getInventory():setDrawDirty(true)
    self:close()
    Trips.pay(trip, self.give - self.take)
end

-- ---------------------------------------------------------------- dibujo

function Deal:columnX(side) return PAD + (side - 1) * (self.half + PAD) end

function Deal:drawSide(index)
    local side, x, y = self.sides[index], self:columnX(index), self.head
    self:drawText(text(index == 1 and "deal_yours" or "deal_trunk"), x, y - getTextManager():getFontHeight(SMALL) - 4, 0.98, 0.78, 0.12, 1, SMALL)
    self:drawRect(x, y, self.half, self.rows * self.step, 0.35, 0, 0, 0)
    if #side.list == 0 then self:drawText(text(index == 1 and "deal_none" or "deal_empty"), x + 6, y + 4, 0.7, 0.7, 0.7, 1, SMALL) end
    for i = side.top, math.min(#side.list, side.top + self.rows - 1) do
        local group, top = side.list[i], y + (i - side.top) * self.step
        if group.count > 0 then self:drawRect(x, top, self.half, self.step, 0.35, 0.98, 0.78, 0.12) end
        if index == self.side and i == side.at then self:drawRectBorder(x, top, self.half, self.step, 1, 1, 1, 1) end
        if group.texture then self:drawTextureScaledAspect(group.texture, x + 3, top + 2, ICON, ICON, 1, 1, 1, 1) end
        self:drawText(group.label, x + ICON + 8, top + 2, 1, 1, 1, 1, SMALL)
        self:drawTextRight(group.count .. "/" .. #group.items .. "  " .. group.cost, x + self.half - 5, top + 2, 0.85, 0.85, 0.85, 1, SMALL)
    end
    if #side.list > self.rows then -- cuanto se ve de la lista
        local tall = self.rows * self.step
        self:drawRect(x + self.half - 3, y + tall * (side.top - 1) / #side.list, 3, tall * self.rows / #side.list, 0.7, 1, 1, 1)
    end
end

-- Los botones, con su accion: con mando muestran que tecla es.
local BUTTONS = {
    { key = "deal_ok", pad = "YButton", run = "confirm" }, { key = "deal_auto", pad = "LBumper", run = "auto" },
    { key = "deal_all", pad = "XButton", run = "toggleAll" }, { key = "deal_close", pad = "BButton", run = "close" },
}

function Deal:toggleAll() self:change(self:current(), "all") end

function Deal:prerender()
    local now = getTimestampMs()
    if now > (self.checkAt or 0) then
        self.checkAt = now + 500
        local near = LXTD.Trips.at(self.player) == self.trip
        if self.trip.state == "over" or self.player:isDead() or not near then return self:close() end
        self:owe()
    end
    self:drawRect(0, 0, self.width, self.height, 0.85, 0.05, 0.05, 0.05)
    self:drawRect(0, 0, self.width, 4, 1, 0.98, 0.78, 0.12)
    self:drawText(text("menu_pay"), PAD, PAD, 1, 1, 1, 1, MEDIUM)
    self:drawSide(1)
    self:drawSide(2)
    local y = self.head + self.rows * self.step + 6
    self:drawText(self.total, PAD, y, 0.85, 0.85, 0.85, 1, SMALL)
    y = y + getTextManager():getFontHeight(SMALL) + 2
    local good = self.missing <= 0.05
    self:drawText(self.note or self.result, PAD, y, good and 0.5 or 1, good and 1 or 0.6, 0.4, 1, SMALL)
    y = self.height - self.step - 6
    local width = (self.width - PAD * 2) / #BUTTONS
    for i, button in ipairs(BUTTONS) do
        local x = PAD + (i - 1) * width
        local icon = self.joyfocus and Joypad.Texture and Joypad.Texture[button.pad]
        self:drawRect(x + 2, y, width - 4, self.step, 0.5, 0.3, 0.3, 0.3)
        if icon then self:drawTextureScaledAspect(icon, x + 5, y + 2, ICON, ICON, 1, 1, 1, 1) end
        self:drawText(text(button.key), x + (icon and ICON + 9 or 8), y + 2, 1, 1, 1, 1, SMALL)
    end
end

function Deal:render() end

-- ---------------------------------------------------------------- mando y mouse

function Deal:current() local side = self.sides[self.side] return side.list[side.at] end

function Deal:go(delta)
    local side = self.sides[self.side]
    if #side.list == 0 then return end
    side.at = math.max(1, math.min(#side.list, side.at + delta))
    side.top = math.max(side.at - self.rows + 1, math.min(side.top, side.at))
end

function Deal:onJoypadDirUp() self:go(-1) end
function Deal:onJoypadDirDown() self:go(1) end
function Deal:onJoypadDirLeft() self.side = 1 end
function Deal:onJoypadDirRight() self.side = 2 end

function Deal:onJoypadDown(button)
    if button == Joypad.AButton then
        self:change(self:current(), 1)
    elseif button == Joypad.LBumper then
        self:auto()
    elseif button == Joypad.XButton then
        self:toggleAll()
    elseif button == Joypad.YButton then
        self:confirm()
    elseif button == Joypad.BButton then
        self:close()
    end
end

-- Marca la fila que esta bajo el mouse. Devuelve false si no hay ninguna.
function Deal:point(x, y)
    local index = x > self:columnX(2) and 2 or 1
    local side, row = self.sides[index], math.floor((y - self.head) / self.step)
    if row < 0 or row >= self.rows or not side.list[side.top + row] then return false end
    self.side, side.at = index, side.top + row
    return true
end

function Deal:onMouseDown(x, y)
    if y >= self.height - self.step - 6 then
        local button = BUTTONS[math.floor((x - PAD) / ((self.width - PAD * 2) / #BUTTONS)) + 1]
        if button then self[button.run](self) end
    elseif self:point(x, y) then
        self:change(self:current(), 1)
    end
    return true
end

function Deal:onRightMouseDown(x, y)
    if self:point(x, y) then self:change(self:current(), -1) end
    return true
end

function Deal:onMouseWheel(del)
    local index = self:getMouseX() > self:columnX(2) and 2 or 1
    local side = self.sides[index]
    side.top = math.max(1, math.min(math.max(1, #side.list - self.rows + 1), side.top + (del > 0 and 3 or -3)))
    return true
end

Events.OnGameStart.Add(function() open = {} end)

return Deal
