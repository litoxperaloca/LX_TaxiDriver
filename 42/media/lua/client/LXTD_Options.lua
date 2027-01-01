--[[
    LX_TaxiDriver - opciones (Menu principal -> Opciones -> MODS -> "LX Taxi Driver").
    Valen tambien para partidas ya empezadas.
]]

require "LXTD_Core"

local function noJava()
    if LXTD.javaLoaded() then return {} end
    return { LXTD.text("no_java") }
end
require("LXTD_Notice").register(noJava)

if not PZAPI or not PZAPI.ModOptions then return end

local text, cfg = LXTD.text, LXTD.cfg
local opts = PZAPI.ModOptions:create("LXTaxiDriver", text("name"))
if not LXTD.javaLoaded() then opts:addDescription(text("no_java")) end
opts:addDescription(text("desc"))

local controls = {
    speed = opts:addSlider("speed", text("opt_speed"), 40, 90, 5, cfg.speed, text("opt_speed_tip")),
    minDistance = opts:addSlider("minDistance", text("opt_min"), 150, 1500, 50, cfg.minDistance, text("opt_min_tip")),
    maxDistance = opts:addSlider("maxDistance", text("opt_max"), 200, 3000, 50, cfg.maxDistance, text("opt_max_tip")),
    wait = opts:addSlider("wait", text("opt_wait"), 40, 300, 10, cfg.wait, text("opt_wait_tip")),
    needPower = opts:addTickBox("needPower", text("opt_power"), cfg.needPower, text("opt_power_tip")),
    hop = opts:addTickBox("hop", text("opt_hop"), cfg.hop, text("opt_hop_tip")),
    price = opts:addSlider("price", text("opt_price"), 0, 300, 25, cfg.price, text("opt_price_tip")),
    meter = opts:addTickBox("meter", text("opt_meter"), cfg.meter, text("opt_meter_tip")),
    key = opts:addKeyBind("key", text("opt_key"), cfg.key, text("opt_key_tip")),
}

opts.apply = function()
    for name, control in pairs(controls) do
        local value = control:getValue()
        if value ~= nil then cfg[name] = value end
    end
end

-- PZAPI no llama apply() al cargar: se fuerza al entrar al menu y al iniciar la partida.
Events.OnMainMenuEnter.Add(function() opts:apply() end)
Events.OnGameStart.Add(function() opts:apply() end)
