--[[
    LX_TaxiDriver - que las teclas de los menus circulares no pisen las de otro mod.

    Si la de fabrica ya la usa otro, el menu pasa a la primera libre. La que eligio el jugador se respeta siempre.
    LX_JUAN_DE_LOS_MUERTOS anota aca la suya.
]]

require "LXTD_Core"
require "LXTD_Voice"

local Keys = {}
LXTD.Keys = Keys

local SPARE = {} -- las que el juego no usa, en orden de preferencia
for _, name in ipairs({ "KEY_F7", "KEY_F8", "KEY_F9", "KEY_END", "KEY_HOME", "KEY_INSERT" }) do SPARE[#SPARE + 1] = Keyboard and Keyboard[name] end

local OURS = { LXTaxiDriver = true, LXJuanDeLosMuertos = true }
local menus = {} -- { id, name, cfg, factory }

-- id: como se lo nombra aca; name: como lo ve el jugador; cfg.key: la tecla elegida en las opciones.
function Keys.add(id, name, cfg)
    menus[#menus + 1] = { id = id, name = name, cfg = cfg, factory = cfg.key }
    table.sort(menus, function(a, b) return a.factory < b.factory end)
end

-- Las teclas ocupadas, { [tecla] = quien la usa }.
local function taken()
    local used = {}
    local function mark(key, who)
        key = tonumber(key)
        if key and key > 0 and not used[key] then used[key] = who end
    end
    for _, bind in ipairs(keyBinding or {}) do
        if bind.key and bind.value then
            mark(getCore():getKey(bind.value), bind.value)
            mark(getCore():getAltKey(bind.value), bind.value)
        end
    end
    for _, options in ipairs(PZAPI and PZAPI.ModOptions and PZAPI.ModOptions.Data or {}) do
        for _, option in ipairs(OURS[options.modOptionsID] and {} or options.data) do
            if option.type == "keybind" then mark(option.key, options.name) end
        end
    end
    if PZPlusAdminPanel then mark(Keyboard.KEY_F8, "PZPlus") end -- fija en su codigo, no la anota en ningun lado
    return used
end

-- La tecla de cada menu, { [id] = tecla }, y quien ocupa la de los que se corrieron, { [id] = nombre }.
function Keys.find()
    local used, keys, why = taken(), {}, {}
    local function take(menu, key)
        keys[menu.id] = key
        used[key] = used[key] or menu.name
    end
    for _, menu in ipairs(menus) do if menu.cfg.key ~= menu.factory then take(menu, menu.cfg.key) end end
    for _, menu in ipairs(menus) do if not keys[menu.id] and not used[menu.factory] then take(menu, menu.factory) end end
    for _, menu in ipairs(menus) do
        if not keys[menu.id] then
            local free
            for _, key in ipairs(SPARE) do free = free or not used[key] and key or nil end
            why[menu.id] = free and used[menu.factory]
            take(menu, free or menu.factory)
        end
    end
    return keys, why
end

-- Apretaron la de ese menu. Se mira en el momento: los otros mods pueden cambiar las suyas durante la partida.
function Keys.pressed(id, key)
    if key == 0 then return false end
    for _, menu in ipairs(menus) do
        local maybe = menu.id == id and key == menu.cfg.key
        for _, spare in ipairs(menu.id == id and SPARE or {}) do maybe = maybe or key == spare end
        if maybe then return Keys.find()[id] == key end
    end
    return false
end

-- Le cuenta al del teclado que menus se corrieron, una vez por partida guardada.
function Keys.announce()
    local player = getSpecificPlayer(0)
    if not player or player:isDead() or JoypadState.players[1] then return end
    local keys, why = Keys.find()
    local parts, state = {}, ""
    for _, menu in ipairs(menus) do
        if why[menu.id] then
            parts[#parts + 1] = LXTD.text("key_moved", menu.name, getKeyName(keys[menu.id]), getKeyName(menu.factory), why[menu.id])
            state = state .. menu.id .. keys[menu.id] .. " "
        end
    end
    local memory = LXTD.memory()
    if #parts > 0 and memory.keys ~= state then LXTD.Voice.say(player, table.concat(parts, " "), 14) end
    memory.keys = state
end

return Keys
