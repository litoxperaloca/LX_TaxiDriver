--[[
    LX_TaxiDriver - la plata. Se paga con cosas: cada item vale tantas fichas.
    El taximetro cuenta fichas: la bajada de bandera mas lo que marca cada kilometro, segun la clase de taxi.
]]

require "LXTD_Core"

local Money = {}
LXTD.Money = Money

Money.MARKUP = 1.3 -- lo que vende el taxista sale un poco mas caro

-- Fichas por unidad. Lo que no esta aca se estima por su clase (ver guess).
local VALUE = {
    Money = 0.1, MoneyBundle = 10, GoldBar = 60, SilverBar = 30, GoldCoin = 10, SilverCoin = 4,
    CigarettePack = 6, CigaretteCarton = 50, CigaretteSingle = 0.3, Lighter = 1.5, LighterDisposable = 1, Matches = 1,
    Whiskey = 6, Wine = 4, Wine2 = 4, Vodka = 6, Rum = 6, Gin = 6, Tequila = 6, Brandy = 6, BeerBottle = 1, BeerCan = 1, BeerPack = 6, BeerCanPack = 6,
    Coffee2 = 4, WaterBottle = 1, Battery = 1.5, DuctTape = 3, PetrolCan = 15, JerryCan = 15, Propane_Refill = 4, PropaneTank = 10,
    Bandage = 1, AlcoholBandage = 1.5, RippedSheets = 0.2, Bandaid = 0.4, SutureNeedle = 2.5, Tweezers = 2, Splint = 1, FirstAidKit = 5,
    Disinfectant = 5, AlcoholWipes = 2, Antibiotics = 10, Pills = 5, PillsBeta = 4, PillsAntiDep = 4, PillsSleepingTablets = 4, PillsVitamins = 3,
    Bullets9mm = 0.25, Bullets45 = 0.3, Bullets38 = 0.25, Bullets44 = 0.4, Bullets357 = 0.35, ["556Bullets"] = 0.35, ["308Bullets"] = 0.5, ShotgunShells = 0.4,
    Bullets9mmBox = 12, Bullets45Box = 14, Bullets38Box = 12, Bullets44Box = 10, Bullets357Box = 14, ["556Box"] = 16, ["308Box"] = 12, ShotgunShellsBox = 12,
    Pistol = 25, Pistol2 = 27, Pistol3 = 35, Revolver = 25, Revolver_Short = 20, Revolver_Long = 35,
    DoubleBarrelShotgun = 30, DoubleBarrelShotgunSawnoff = 28, Shotgun = 38, ShotgunSawnoff = 34,
    VarmintRifle = 38, HuntingRifle = 50, AssaultRifle = 80, AssaultRifle2 = 75,
    Axe = 10, WoodAxe = 11, HandAxe = 7, Machete = 12, Katana = 25, Crowbar = 8, Sledgehammer = 20, Sledgehammer2 = 20,
}
local CATEGORY = { FirstAid = 2, SkillBook = 5, Tool = 2, ToolWeapon = 3, Electronics = 1, LightSource = 2, VehicleMaintenance = 3, Camping = 2, Ammo = 0.3 }

local function guess(item, kind)
    if instanceof(item, "Food") then
        if item:isRotten() then return 0 end
        if (string.find(kind, "^Tinned") or string.find(kind, "^Canned")) and not string.find(kind, "Open$") then return 4 end
        local hunger = -item:getHungChange()
        return hunger > 0 and math.max(0.5, math.min(4, hunger * 10)) or 0
    end
    if instanceof(item, "HandWeapon") then
        return item:isRanged() and 25 or math.min(12, 1 + item:getMaxDamage() * 3)
    end
    local category = item:getDisplayCategory()
    if category == "Accessory" then
        if string.find(kind, "Diamond") or string.find(kind, "Ruby") or string.find(kind, "Emerald") or string.find(kind, "Sapphire") then return 10 end
        return string.find(kind, "Gold") and 6 or string.find(kind, "Silver") and 3 or 0
    end
    if category == "Ammo" and string.find(kind, "Carton") then return 100 end
    if category == "Ammo" and string.find(kind, "Box$") then return 12 end
    return CATEGORY[category] or 0
end

-- Fichas que vale un item como esta: gastado, roto o a medio usar vale menos.
function Money.value(item)
    local kind = item:getType()
    local value = item:getModule() == "Base" and VALUE[kind] or guess(item, kind)
    if value <= 0 then return 0 end
    if instanceof(item, "HandWeapon") then
        value = value * (0.3 + 0.7 * item:getCondition() / math.max(1, item:getConditionMax()))
    elseif instanceof(item, "DrainableComboItem") then
        value = value * item:getCurrentUsesFloat()
    end
    local fluid = item:getFluidContainer() -- botellas y bidones: cuenta lo que tienen adentro
    if fluid then value = value * (0.15 + 0.85 * fluid:getFilledRatio()) end
    value = math.floor(value * 100 + 0.5) / 100
    return value >= 0.05 and value or 0
end

-- Junta items iguales: { name, texture, value, items }.
local function add(groups, index, item, value)
    local key = item:getFullType() .. "|" .. value
    local group = index[key]
    if not group then
        group = { name = item:getDisplayName(), texture = item:getTex(), type = item:getFullType(), value = value, items = {} }
        index[key] = group
        groups[#groups + 1] = group
    end
    group.items[#group.items + 1] = item
end

local function byTotal(a, b)
    if a.value ~= b.value then return a.value > b.value end
    return a.name < b.name
end

-- Lo que el jugador puede ofrecer: nada de lo que tiene puesto, en la mano, colgado o como favorito.
function Money.wallet(player)
    local groups, index = {}, {}
    local function look(container)
        local items = container:getItems()
        for i = 0, items:size() - 1 do
            local item = items:get(i)
            local inside = instanceof(item, "InventoryContainer") and item:getInventory()
            if inside and not inside:isEmpty() then
                look(inside)
            elseif not item:isFavorite() and not player:isEquipped(item) and not player:isEquippedClothing(item) and item:getAttachedSlot() < 0 then
                local value = Money.value(item)
                if value > 0 then add(groups, index, item, value) end
            end
        end
    end
    look(player:getInventory())
    table.sort(groups, byTotal)
    return groups
end

function Money.total(groups)
    local sum = 0
    for _, group in ipairs(groups) do sum = sum + group.value * #group.items end
    return sum
end

-- Que dar para juntar la cantidad: primero lo que se usa de moneda, las armas solo si no queda otra.
function Money.pick(groups, amount)
    local chosen, left = {}, amount
    local function class(group)
        local item = group.items[1]
        local kind = item:getType()
        if string.find(kind, "^Money") or string.find(kind, "Gold") or string.find(kind, "Silver") or string.find(kind, "^Cigarette") then return 1 end
        if instanceof(item, "HandWeapon") then return 3 end
        return 2
    end
    for pass = 1, 3 do
        local smallest
        for _, group in ipairs(groups) do -- van de mayor a menor valor
            if class(group) <= pass then
                local free = #group.items - (chosen[group] or 0)
                local n = math.min(free, math.floor(left / group.value + 0.001))
                if left > 0 and n > 0 then
                    chosen[group] = (chosen[group] or 0) + n
                    left = left - n * group.value
                    free = free - n
                end
                if free > 0 then smallest = group end
            end
        end
        -- lo que falta es menos que cualquiera de los que quedan: va el mas barato
        if left > 0.001 and smallest and smallest.value >= left then
            chosen[smallest] = (chosen[smallest] or 0) + 1
            left = 0
        end
        if left <= 0.001 then return chosen, true end
    end
    return chosen, false
end

-- ---------------------------------------------------------------- tarifa

function Money.fare(kind, tiles)
    local rate = LXTD.KINDS[kind]
    return math.ceil((rate.flag + rate.perKm * tiles / 1000) * LXTD.cfg.price / 100 - 0.001)
end

-- "12", "4.5"
function Money.show(amount)
    if amount >= 10 or math.abs(amount - math.floor(amount + 0.5)) < 0.05 then return tostring(math.floor(amount + 0.5)) end
    return string.format("%.1f", amount)
end

-- ---------------------------------------------------------------- el baul del taxista

local GUNS = { { "Pistol", "Bullets9mmBox" }, { "Revolver", "Bullets357Box" }, { "Pistol2", "Bullets45Box" }, { "DoubleBarrelShotgun", "ShotgunShellsBox" }, { "VarmintRifle", "556Box" } }
local CANS = { "TinnedBeans", "CannedChili", "CannedCorn", "TunaTin", "TinnedSoup", "CannedPeaches", "CannedBolognese", "CannedTomato2" }
local MEDS = { "Pills", "Antibiotics", "Disinfectant", "AlcoholWipes", "SutureNeedle", "PillsVitamins" }

function Money.stock(container)
    local gun = GUNS[ZombRand(#GUNS) + 1]
    local function put(kind, times) for _ = 1, times do container:AddItem("Base." .. kind) end end
    put(gun[1], 1)
    put(gun[2], 1 + ZombRand(2))
    put(GUNS[ZombRand(#GUNS) + 1][2], 1 + ZombRand(2))
    put("Bandage", 2 + ZombRand(3))
    for _ = 1, 2 do put(MEDS[ZombRand(#MEDS) + 1], 1) end
    for _ = 1, 4 + ZombRand(4) do put(CANS[ZombRand(#CANS) + 1], 1) end
    put("WaterBottle", 2)
    put("CigarettePack", 1)
    put("PetrolCan", 1)
end

-- Lo que hay a la venta, con el precio en value.
function Money.goods(container)
    local groups, index, items = {}, {}, container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local value = Money.value(item)
        if value > 0 then add(groups, index, item, math.ceil(value * Money.MARKUP * 10) / 10) end
    end
    table.sort(groups, byTotal)
    return groups
end

return Money
