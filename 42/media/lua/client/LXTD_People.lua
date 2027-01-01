--[[
    LX_TaxiDriver - quien es un zombi y quien no.

    Muchos mods de companieros usan un cuerpo de zombi para su gente. Aca se los reconoce, para que ni el artillero ni
    la cuadrilla de Juan (que usa estas funciones) les tiren.
]]

require "LXTD_Core"

-- Lo que le pone cada mod a los suyos: Bandits 2 (y los que se apoyan en el), Stay With Me, Girlfriend Mod y A-Life.
local VARIABLES = { "Bandit", "NotAloneBody", "SurvivorNPC", "WPCompanion", "NoZombieHandling", "ALifeActor" }
local MARKS = { "notAloneBody", "WPCompanion", "ProjectALifeOwned", "isTheodore" }

local function bodyOf(api) return type(api) == "table" and type(api.getBody) == "function" and api.getBody() or nil end

-- Los de Family Core (Theodore y los demas) no llevan una marca fija: hay que preguntarle a cada uno.
local function family(body)
    if bodyOf(Theodore) == body then return true end
    for _, member in ipairs(FamilyCore and FamilyCore.list and FamilyCore.list() or {}) do
        if bodyOf(member) == body or bodyOf(member.api) == body then return true end
    end
    return false
end

-- Un zombi de verdad: ni la gente de otro mod ni un cadaver que alguien arrastra.
function LXTD.isZombie(body)
    if body:isReanimatedForGrappleOnly() then return false end
    for _, name in ipairs(VARIABLES) do if body:getVariableBoolean(name) then return false end end
    -- los mods que se llevan bien con Bandits le avisan por aca cuales son los suyos
    local theirs = BanditCompatibility and BanditCompatibility.IsReanimatedForGrappleOnly
    if theirs and theirs(body) then return false end
    if body:hasModData() then -- sin preguntar, el juego le crearia una tabla a cada zombi
        local data = body:getModData()
        for _, name in ipairs(MARKS) do if data[name] then return false end end
    end
    if not Theodore and not FamilyCore then return true end
    local ok, member = pcall(family, body)
    return not (ok and member)
end

-- El refugio de Extraction Mode: ese mod borra de ahi todo cuerpo de zombi, tambien a la gente de Bandits.
function LXTD.inRefuge(x, y)
    local mode = ExtractionMode
    if not mode or not mode.Config or not mode.Config.hideoutCellBounds then return false end
    local ok, inside = pcall(function()
        if mode.Hideouts and mode.Hideouts.atCoordinates and mode.Hideouts.atCoordinates(x, y) then return true end
        local cell = mode.Config.hideoutCellBounds()
        return x >= cell.minX and x < cell.maxXExclusive and y >= cell.minY and y < cell.maxYExclusive
    end)
    return ok and inside == true
end
