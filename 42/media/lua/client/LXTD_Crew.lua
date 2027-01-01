--[[
    LX_TaxiDriver - la gente del taxi cuando esta a pie: el artillero, los mercenarios y el taxista enojado.
    Adentro del auto no se ven (el juego no dibuja a nadie ahi): ocupan un asiento y nada mas. Al bajar aparecen
    como gente de Bandits 2, que pone el cuerpo, las armas y el combate; a donde ir lo decide este archivo.

    Cada uno es { role, seat, body, brain, mode, dead }; body y brain solo mientras esta a pie. Modos:
      cover    cubre al lado del taxi
      escort   va con el que pidio el taxi
      board    vuelve a subirse
      hunt     va a buscar a los jugadores
]]

require "LXTD_Core"
require "LXTD_People"

local Crew = {}
LXTD.Crew = Crew

local PROGRAM = "LXTaxi"
local CLAN = "LXTD"
local members = {} -- por id de Bandits

-- Nivel 5 y nivel 10 van de 1 a 9 en la escala de Bandits; boost es lo que pasa de ahi.
local SUIT = { Shirt = "Base.Shirt_FormalWhite", Jacket = "Base.Jacket_LeatherBrown", Pants = "Base.Trousers_Denim", Shoes = "Base.Shoes_Brown", Hat = "Base.Hat_BaseballCap" }
local SOLDIER = { Shirt = "Base.Shirt_CamoUrban", TorsoExtraVestBullet = "Base.Vest_BulletCivilian", Pants = "Base.Trousers_CamoUrban", Shoes = "Base.Shoes_ArmyBoots", Hat = "Base.Hat_Army" }
local ROLES = {
    gunner = { level = 7, clothing = SOLDIER, melee = "Base.HuntingKnife", primary = "Base.AssaultRifle", secondary = "Base.Pistol", boxes = 3 },
    merc1 = { level = 7, clothing = SOLDIER, melee = "Base.Machete", primary = "Base.Shotgun", secondary = "Base.Pistol", boxes = 3 },
    merc2 = { level = 7, clothing = SOLDIER, melee = "Base.Machete", primary = "Base.AssaultRifle", secondary = "Base.Pistol", boxes = 3 },
    -- el que se baja a cobrar: todo en 5, escopeta de dos canos y municion
    collector = { level = 5, clothing = SUIT, melee = "Base.Crowbar", primary = "Base.DoubleBarrelShotgun", boxes = 2, money = 60 },
    -- el traicionado: todo en 10
    betrayed = {
        level = 9, clothing = { Shirt = SUIT.Shirt, Jacket = SUIT.Jacket, Pants = SUIT.Pants, Shoes = SUIT.Shoes, Hat = SUIT.Hat, TorsoExtraVestBullet = "Base.Vest_BulletPolice" },
        melee = "Base.Machete", primary = "Base.Shotgun", secondary = "Base.Pistol", boxes = 4, money = 180,
        boost = { health = 5, accuracyBoost = 12, enduranceBoost = 2, strengthBoost = 2.2 },
    },
}
local BY_KIND = { common = {}, gunner = { "gunner" }, van = { "merc1", "merc2" } }

-- Hace falta Bandits 2 para que haya gente a pie.
function Crew.available()
    return BanditServer ~= nil and BanditServer.Spawner ~= nil and BanditServer.Spawner.Occupant ~= nil
        and BanditCustom ~= nil and ZombiePrograms ~= nil and BanditUtils ~= nil
end

function Crew.hire(kind)
    local crew = {}
    for i, role in ipairs(BY_KIND[kind]) do crew[i] = { role = role, seat = LXTD.KINDS[kind].seats[i] } end
    return crew
end

-- ---------------------------------------------------------------- bajar y subir

-- Bandits elige al azar entre los perfiles de un clan: cada papel tiene el suyo.
local function register(role)
    local id, profile = "LXTD_" .. role, ROLES[role]
    local level = profile.level
    BanditCustom.banditData[id] = {
        general = { cid = id, name = id, female = false, skin = 1 + ZombRand(5), hairType = 1 + ZombRand(8), beardType = 1 + ZombRand(5), hairColor = 1 + ZombRand(5),
            health = level, strength = level, endurance = level, sight = level, exp1 = 0, exp2 = 0, exp3 = 0 },
        clothing = profile.clothing, tint = {}, bag = nil,
        weapons = { melee = profile.melee, primary = profile.primary, secondary = profile.secondary },
        ammo = { primary = profile.boxes, secondary = profile.secondary and 2 or nil },
    }
    BanditCustom.clanData[id] = { general = { name = LXTD.text("name") }, spawn = { friendly = true, companion = false, spawnChance = 0, dayStart = 0, dayEnd = 0, groupMin = 1, groupMax = 1, zone = 1 } }
    if BanditCustom.modBanditSources then BanditCustom.modBanditSources[id] = "LX_TaxiDriver" end
    return id
end

-- Un lugar libre al lado de la puerta de ese asiento.
local AREAS = { [0] = "SeatFrontLeft", [1] = "SeatFrontRight", [2] = "SeatMiddleLeft", [3] = "SeatMiddleRight", [4] = "SeatRearLeft", [5] = "SeatRearRight" }
local function doorOf(vehicle, seat)
    local area = vehicle:getAreaCenter(AREAS[seat] or "SeatFrontRight") or vehicle:getAreaCenter("SeatFrontRight")
    if area then return area:getX(), area:getY() end
    return vehicle:getX() + 2, vehicle:getY()
end

local function freeSpot(vehicle, seat)
    local x, y = doorOf(vehicle, seat)
    for ring = 0, 3 do
        for dx = -ring, ring do
            for dy = -ring, ring do
                local square = math.max(math.abs(dx), math.abs(dy)) == ring and getCell():getGridSquare(math.floor(x) + dx, math.floor(y) + dy, 0)
                if square and square:isFree(false) then return square:getX() + 0.5, square:getY() + 0.5 end
            end
        end
    end
end

-- Pone a uno a pie al lado del auto. Devuelve false si no se pudo.
local function getOut(member, vehicle, mode, leader)
    local x, y = freeSpot(vehicle, member.seat)
    if not x then return false end
    local hostile, profile = mode == "hunt", ROLES[member.role]
    local ok, body, brain = pcall(BanditServer.Spawner.Occupant, leader, {
        cid = register(member.role), x = x, y = y, z = 0, program = PROGRAM, hostile = hostile, hostileP = hostile,
        loyal = not hostile, permanent = false, money = profile.money or 0,
    })
    if not ok or not body or not brain then
        LXTD.log("no se pudo bajar " .. member.role .. ": " .. tostring(body))
        return false
    end
    brain.clan = CLAN -- todos del mismo bando
    for key, value in pairs(profile.boost or {}) do brain[key] = value end
    body:setHealth(brain.health)
    member.body, member.brain, member.mode, member.leader, member.boarded = body, brain, mode, leader and leader:getPlayerNum(), false
    member.x, member.y, member.vehicle = x, y, vehicle
    members[brain.id] = member
    vehicle:playSound("VehicleDoorOpen")
    return true
end

-- Lo saca del mundo sin dejar cuerpo.
local function vanish(body, id)
    if BanditServer.Commands and BanditServer.Commands.BanditRemove then BanditServer.Commands.BanditRemove(getSpecificPlayer(0), { id = id }) end
    if BanditBrain and BanditBrain.Remove then BanditBrain.Remove(body) end
    body:removeFromWorld()
    body:removeFromSquare()
end

local function getIn(member)
    if member.brain then members[member.brain.id] = nil end
    if member.body and not member.body:isDead() then
        vanish(member.body, member.brain.id)
        if member.vehicle and not member.vehicle:isRemovedFromWorld() then member.vehicle:playSound("VehicleDoorClose") end
    end
    member.body, member.brain, member.mode, member.boarded = nil, nil, nil, nil
end

-- ---------------------------------------------------------------- ordenes para el viaje

function Crew.seat(trip)
    for _, member in ipairs(trip.crew) do
        if not member.dead then lxtd_seat(trip.id, member.seat, member.body == nil) end
    end
end

-- Bajan los que estan adentro. En el refugio de Extraction se quedan en el auto: a pie, ese mod los borra.
function Crew.deploy(trip, mode, leader)
    if LXTD.inRefuge(trip.vehicle:getX(), trip.vehicle:getY()) then return end
    for _, member in ipairs(trip.crew) do
        if member.body then
            member.mode = mode
        elseif not member.dead and getOut(member, trip.vehicle, mode, leader) then
            lxtd_seat(trip.id, member.seat, false)
        end
    end
end

function Crew.recall(trip)
    for _, member in ipairs(trip.crew) do if member.body then member.mode = "board" end end
end

-- Quedo alguno a pie.
function Crew.outside(trip)
    for _, member in ipairs(trip.crew) do if member.body then return true end end
    return false
end

-- Sube a los que ya llegaron a la puerta; con all, a todos esten donde esten.
function Crew.collect(trip, all)
    for _, member in ipairs(trip.crew) do
        if member.body and (all or member.boarded) then
            getIn(member)
            if not member.dead then lxtd_seat(trip.id, member.seat, true) end
        end
    end
end

-- El taxista se baja y todos van contra los jugadores. Devuelve a los que pelean.
function Crew.turn(trip, role, leader)
    local driver, side = { role = role, seat = 0 }, {}
    if getOut(driver, trip.vehicle, "hunt", leader) then side[1] = driver end
    for _, member in ipairs(trip.crew) do
        if not member.dead and not member.body then getOut(member, trip.vehicle, "hunt", leader) end
        if member.body then
            member.mode = "hunt"
            member.brain.hostile, member.brain.hostileP, member.brain.loyal = true, true, false
            side[#side + 1] = member
        end
    end
    return side, side[1] == driver and driver or nil
end

function Crew.dismiss(side)
    for _, member in ipairs(side) do getIn(member) end
end

-- ---------------------------------------------------------------- el artillero, desde la ventanilla

local rifle
local REACH = 12

local function inSight(x, y, zombie)
    local sight = tostring(LosUtil.lineClear(getCell(), math.floor(x), math.floor(y), 0, math.floor(zombie:getX()), math.floor(zombie:getY()), 0, false))
    return sight ~= "Blocked" and sight ~= "ClearThroughClosedDoor"
end

-- El zombi a la vista mas cercano. lxtd_prey solo saltea a la gente de Bandits: si el que encuentra es el companiero de
-- otro mod, se busca aca al que sigue.
local function prey(trip)
    local first = lxtd_prey(trip.id, REACH)
    if not first or LXTD.isZombie(first) then return first end
    local x, y, best, pick = trip.vehicle:getX(), trip.vehicle:getY(), REACH, nil
    local list = getCell():getZombieList()
    for i = 0, list:size() - 1 do
        local zombie = list:get(i)
        local d = LXTD.far(x, y, zombie:getX(), zombie:getY())
        if d < best and math.abs(zombie:getZ()) <= 0.5 and not zombie:isDead() and LXTD.isZombie(zombie) and inSight(x, y, zombie) then
            best, pick = d, zombie
        end
    end
    return pick
end

function Crew.shoot(trip, dt)
    local gunner = trip.crew[1]
    if trip.kind ~= "gunner" or not gunner or gunner.dead or gunner.body then return end
    trip.reload = (trip.reload or 0) - dt
    if trip.reload > 0 then return end
    local zombie = prey(trip)
    trip.reload = zombie and ZombRandFloat(0.8, 1.5) or 0.5
    if not zombie then return end
    rifle = rifle or instanceItem("Base.AssaultRifle")
    local car = trip.vehicle
    car:getEmitter():playSound(rifle:getSwingSound())
    addSound(nil, math.floor(car:getX()), math.floor(car:getY()), 0, 35, 35)
    if ZombRand(100) < 75 then
        zombie:Hit(rifle, getCell():getFakeZombieForHit(), ZombRandFloat(1, 2), false, 1, false)
        trip.shots = (trip.shots or 0) + 1
    end
end

-- ---------------------------------------------------------------- el programa de Bandits

local function closestPlayer(body)
    local best, who = 1e9, nil
    for _, player in ipairs(LXTD.players()) do
        local d = LXTD.far(player:getX(), player:getY(), body:getX(), body:getY())
        if d < best then best, who = d, player end
    end
    return who, best
end

local function nextTask(body, member)
    local bx, by = body:getX(), body:getY()
    if member.mode == "hunt" then
        local player, far = closestPlayer(body)
        if not player then return end
        local walk = Bandit.GetCombatWalktype(body, player, far)
        return BanditUtils.GetMoveTaskTarget(0, player:getX(), player:getY(), player:getZ(), BanditUtils.GetCharacterID(player), true, walk, far)
    end
    local x, y, z, enough = member.x, member.y, 0, 1.2
    if member.mode == "board" then
        x, y = doorOf(member.vehicle, member.seat)
        enough = 1.8
    elseif member.mode == "escort" then
        local leader = member.leader and getSpecificPlayer(member.leader)
        if leader and not leader:isDead() and not leader:getVehicle() then
            x, y, z, enough = leader:getX(), leader:getY(), leader:getZ(), 2.5
        end
    end
    local far = LXTD.far(x, y, bx, by)
    if far > enough or math.abs(body:getZ() - z) > 0.5 then
        return BanditUtils.GetMoveTask(0, x, y, z, far > 4 and "Run" or "Walk", far, false)
    end
    if member.mode == "board" then member.boarded = true return end
    local threat = BanditUtils.GetClosestZombieLocation(body)
    if threat.x and threat.dist < 20 then return { action = "FaceLocation", x = threat.x, y = threat.y, time = 60 } end
    return { action = "Time", anim = "ShiftWeight", time = 120 }
end

local function main(body)
    local brain = BanditBrain.Get(body)
    local member = members[brain.id]
    if not member then
        -- Quedo de una partida guardada: el que peleaba sigue como bandido comun, los demas se van con su taxi.
        if brain.hostileP then Bandit.SetProgram(body, "Bandit", {}) else Crew.strays[#Crew.strays + 1] = { body = body, id = brain.id } end
        return { status = true, next = "Prepare", tasks = {} }
    end
    return { status = true, next = "Main", tasks = { nextTask(body, member) } }
end

local function prepare(body)
    Bandit.ForceStationary(body, false)
    return { status = true, next = "Main", tasks = {} }
end

-- Los que ya no cuentan: muertos, descargados del mapa, o puestos en contra por un tiro de los jugadores.
function Crew.update()
    for _, stray in ipairs(Crew.strays) do
        if not stray.body:isDead() then vanish(stray.body, stray.id) end
    end
    Crew.strays = {}
    for id, member in pairs(members) do
        local body = member.body
        member.killed = member.killed or body:isDead()
        if member.killed or not body:getSquare() or (member.mode ~= "hunt" and member.brain.program.name ~= PROGRAM) then
            member.x, member.y = body:getX(), body:getY()
            member.dead, members[id] = true, nil
            member.body, member.brain = nil, nil
        end
    end
end

Events.OnZombieDead.Add(function(body)
    for _, member in pairs(members) do if member.body == body then member.killed = true end end
end)

-- El taxista lleva las llaves encima: quedan en su cuerpo.
function Crew.giveKeys(member, vehicle) member.brain.keys = { vehicle:getKeyId() } end

-- Tambien al cargar el archivo: Bandits puede mover a uno guardado antes de que arranque la partida.
local function install()
    members, Crew.strays = {}, {}
    if Crew.available() then ZombiePrograms[PROGRAM] = { Prepare = prepare, Main = main } end
end

Crew.start = install
install()

return Crew
