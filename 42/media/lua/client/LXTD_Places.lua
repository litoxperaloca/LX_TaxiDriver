--[[
    LX_TaxiDriver - a donde se puede ir:
      - la gente: los otros jugadores de la pantalla y los companeros (Bandits 2 y Amy, si estan esos mods)
      - el lugar mas cercano de cada clase: comisaria, hospital, armeria...
      - los pueblos
      - de vuelta a donde los paso a buscar

    Un destino es { name, x, y, follow }. Con follow el taxi va detras de esa persona aunque se mueva.
]]

require "LXTD_Core"

local Places = {}
LXTD.Places = Places

Places.KINDS = { "police", "hospital", "clinic", "pharmacy", "guns", "army", "gas", "food", "tools", "mechanic", "fire", "books" }
local MIN_TILES = 60    -- mas cerca que esto no hace falta un taxi
local MAX_FRIENDS = 6

-- ---------------------------------------------------------------- gente

-- Cada companero: { id, name, x, y }. Los que el juego no tiene cargados no se ven.
local function friends()
    local list = {}
    if BanditZombie and BanditZombie.CacheLightB then
        for id, light in pairs(BanditZombie.CacheLightB) do
            local program = light.brain and light.brain.program and light.brain.program.name
            if program == "Companion" or program == "CompanionGuard" then
                list[#list + 1] = { id = id, name = light.brain.fullname or LXTD.text("friend"), x = light.x, y = light.y }
            end
        end
    end
    local amy = LLMNPC_Link and LLMNPC_Link.npc and LLMNPC_Link.npc()
    if amy and not amy:isDead() and (not LLMNPC_Story or not LLMNPC_Story.recruited or LLMNPC_Story.recruited()) then
        local name = LLMNPC_Link.name and LLMNPC_Link.name() or "Amy"
        list[#list + 1] = { id = "amy", name = name, x = amy:getX(), y = amy:getY() }
    end
    return list
end

-- Donde esta ahora la persona que se sigue, y su vehiculo si es un jugador. nil si no se sabe.
function Places.locate(follow)
    if follow.player then
        local player = getSpecificPlayer(follow.player)
        if player and not player:isDead() then return player:getX(), player:getY(), player:getVehicle() end
        return nil
    end
    for _, friend in ipairs(friends()) do
        if friend.id == follow.friend then return friend.x, friend.y end
    end
end

-- ---------------------------------------------------------------- listas para los menus

local function byTiles(a, b) return a.tiles < b.tiles end

-- Completa la distancia por calle de cada destino; los que no tienen camino se van de la lista.
local function measure(list, x, y)
    local found, out = lxtd_distances(x, y, list), {}
    for i, dest in ipairs(list) do
        dest.tiles = found[i]
        if dest.tiles and dest.tiles >= 0 then out[#out + 1] = dest end
    end
    return out
end

-- Gente a la que se puede ir, sin los que ya van en el taxi: primero los jugadores.
function Places.people(trip)
    local x, y, players, others = trip.vehicle:getX(), trip.vehicle:getY(), {}, {}
    for _, player in ipairs(LXTD.players()) do
        if player:getVehicle() ~= trip.vehicle then
            players[#players + 1] = { name = LXTD.nameOf(player), x = player:getX(), y = player:getY(), follow = { player = player:getPlayerNum() } }
        end
    end
    for _, friend in ipairs(friends()) do
        others[#others + 1] = { name = friend.name, x = friend.x, y = friend.y, follow = { friend = friend.id } }
    end
    others = measure(others, x, y)
    table.sort(others, byTiles)
    players = measure(players, x, y)
    for i = 1, math.min(MAX_FRIENDS, #others) do players[#players + 1] = others[i] end
    return players
end

-- El lugar de cada clase mas cercano por calle al taxi, en el orden de KINDS.
function Places.near(trip)
    local found, list = lxtd_places(trip.vehicle:getX(), trip.vehicle:getY(), MIN_TILES), {}
    for _, kind in ipairs(Places.KINDS) do
        local place = found[kind]
        if place then list[#list + 1] = { name = LXTD.text("place_" .. kind), x = place.x, y = place.y, tiles = place.tiles, kind = kind } end
    end
    return list
end

function Places.towns(trip)
    local list = {}
    for _, town in ipairs(LXTD.TOWNS) do list[#list + 1] = { name = town.name, x = town.x, y = town.y, town = town.name } end
    list = measure(list, trip.vehicle:getX(), trip.vehicle:getY())
    table.sort(list, byTiles)
    return list
end

-- Donde subieron, si ya quedo lejos.
function Places.back(trip)
    if not trip.back then return nil end
    local dest = measure({ { name = LXTD.text("place_back"), x = trip.back.x, y = trip.back.y } }, trip.vehicle:getX(), trip.vehicle:getY())[1]
    return dest and dest.tiles > MIN_TILES and dest or nil
end

return Places
