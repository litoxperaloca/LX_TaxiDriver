--[[
    LX_TaxiDriver - cuando la cosa termina mal: el taxista se baja a los tiros, por no pagar o porque lo traicionaron.
    El auto queda como cualquier otro, con el baul cerrado; las llaves las tiene el encima. Si los jugadores se
    escapan, se sube y se va.
]]

require "LXTD_Core"
require "LXTD_Voice"
require "LXTD_Crew"

local Fights = { list = {} }
LXTD.Fights = Fights

local Crew, text = LXTD.Crew, LXTD.text
local BAN_HOURS = 24
local LOST = 70         -- mas lejos que esto no los persigue
local GIVES_UP = 20     -- segundos sin nadie cerca

-- La central no les manda mas taxis por un dia.
function Fights.ban(nums)
    local memory, untilHour = LXTD.memory(), getGameTime():getWorldAgeHours() + BAN_HOURS
    for num in pairs(nums) do memory.ban[tostring(num)] = untilHour end
end

-- Horas que le quedan de castigo, o nil.
function Fights.banned(player)
    local untilHour = LXTD.memory().ban[tostring(player:getPlayerNum())]
    local left = untilHour and untilHour - getGameTime():getWorldAgeHours() or 0
    return left > 0 and math.ceil(left) or nil
end

-- trip ya esta frenado. against: numeros de los jugadores contra los que va. Devuelve false si no hay quien pelee.
function Fights.begin(trip, role, leader, against)
    local vehicle = trip.vehicle
    if not Crew.available() or LXTD.inRefuge(vehicle:getX(), vehicle:getY()) then return false end
    lxtd_finish(trip.id, true) -- baja la gente del taxi: el auto queda sin conductor
    vehicle:getModData().LXTD = nil
    local side, driver = Crew.turn(trip, role, leader)
    if not driver then
        Crew.dismiss(side)
        return false, vehicle
    end
    if vehicle:isEngineRunning() then vehicle:shutOff() end
    vehicle:setKeysInIgnition(false)
    Crew.giveKeys(driver, vehicle)
    Fights.ban(against)
    Fights.list[#Fights.list + 1] = { vehicle = vehicle, side = side, driver = driver, away = 0, clock = 0 }
    return true
end

local function tell(key)
    for _, player in ipairs(LXTD.players()) do LXTD.Voice.say(player, text(key), 8) end
end

local function alive(fight)
    for _, member in ipairs(fight.side) do if member.body then return true end end
    return false
end

-- Hay algun jugador cerca del que pelea (o del auto, si ya no queda nadie a la vista).
local function someoneNear(fight)
    for _, player in ipairs(LXTD.players()) do
        for _, member in ipairs(fight.side) do
            if member.body and LXTD.far(player:getX(), player:getY(), member.body:getX(), member.body:getY()) < LOST then return true end
        end
    end
    return false
end

local function occupied(vehicle)
    for _, player in ipairs(LXTD.players()) do if player:getVehicle() == vehicle then return true end end
    return false
end

-- Devuelve true cuando termino.
local function watch(fight, dt)
    local vehicle, driver = fight.vehicle, fight.driver
    if driver.killed and not fight.won then
        fight.won = true
        if not vehicle:isRemovedFromWorld() then vehicle:setTrunkLocked(false) end
        tell("driver_dead")
    end
    if not alive(fight) then return true end
    fight.away = someoneNear(fight) and 0 or fight.away + dt
    if fight.away < GIVES_UP then return false end
    Crew.dismiss(fight.side)
    -- con el taxista vivo el auto se va con el, salvo que alguien se lo este llevando
    if not fight.won and not vehicle:isRemovedFromWorld() and not occupied(vehicle) then
        LXTD.Trips.unload(vehicle)
        vehicle:permanentlyRemove()
    end
    return true
end

function Fights.update(dt)
    for i = #Fights.list, 1, -1 do
        local fight = Fights.list[i]
        fight.clock = fight.clock + dt
        if fight.clock > 0.5 then
            local ok, over = pcall(watch, fight, fight.clock)
            fight.clock = 0
            if not ok then LXTD.log("pelea cancelada: " .. tostring(over)) end
            if over then table.remove(Fights.list, i) end
        end
    end
end

function Fights.start() Fights.list = {} end

return Fights
