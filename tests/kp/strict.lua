-- (Copié du banc multijoueur de Dragon Bloodline, tests/mp/, même auteur ; seuls changent cette ligne et le nom du fichier de stubs.)
-- Objets « stricts » du banc multijoueur : une classe simulée du jeu (IsoPlayer, IsoGridSquare…) dont une
-- méthode absente ne renvoie pas nil en silence mais une fonction qui plante avec le nom de la méthode.
--
-- Ajouter une méthode à une classe simulée : dans pz_stubs.lua (ou world.lua), à côté des autres,
--     function Player.m:getHoursSurvived() return 0 end
-- Les champs internes des objets simulés commencent par « _ » (self._x, self._proc…) : ils ne passent pas par
-- le contrôle. Écrire un autre champ sur un objet du jeu est une erreur (impossible sur un objet Java en Kahlua).
local Strict = {}

Strict.missing = {}         -- appels de méthodes absentes (même attrapés par un pcall du mod)
Strict.writes = {}          -- écritures de champs sur des objets du jeu
local seen = {}

local function where(obj)
    local p = type(obj) == "table" and rawget(obj, "_proc")
    return p and p.name or "?"
end

Strict.quiet = false        -- vrai pendant un test volontaire (autotest)

local function report(list, msg)
    table.insert(list, msg)
    if not seen[msg] and not Strict.quiet then
        seen[msg] = true
        io.stderr:write("   !! " .. msg .. "\n")
    end
end

function Strict.missingFn(className, key, procName)
    return function()
        local msg = string.format("stub manquant : %s:%s() (processus %s) ; à ajouter dans tests/kp/game.lua",
            className, tostring(key), procName or "?")
        report(Strict.missing, msg)
        error(msg, 2)
    end
end

-- Classe simulée. parent : autre classe (héritage des méthodes et de instanceof).
-- cls.m : table des méthodes ; cls.new(o) : objet (o contient les champs internes « _ »).
function Strict.class(name, parent)
    local cls = { name = name, m = {}, parent = parent }
    local mt = { __pz = true, __name = name, cls = cls }
    mt.__index = function(obj, key)
        local c = cls
        while c do
            local f = c.m[key]
            if f ~= nil then return f end
            c = c.parent
        end
        if type(key) == "string" and key:sub(1, 1) == "_" then return nil end
        return Strict.missingFn(name, key, where(obj))
    end
    mt.__newindex = function(obj, key, v)
        if type(key) == "string" and key:sub(1, 1) == "_" then rawset(obj, key, v); return end
        local msg = string.format("écriture du champ %s.%s sur un objet du jeu (processus %s) : impossible en Kahlua",
            name, tostring(key), where(obj))
        report(Strict.writes, msg)
        error(msg, 2)
    end
    mt.__tostring = function(obj)
        return name .. "#" .. tostring(rawget(obj, "_id") or rawget(obj, "_user") or "")
    end
    cls.mt = mt
    function cls.new(o) return setmetatable(o or {}, mt) end
    return cls
end

-- Table « statique » du jeu (HaloTextHelper, IsoFireManager…) : une clé absente donne une fonction qui plante.
function Strict.static(name, fields, procName)
    return setmetatable(fields, {
        __pz = true, __name = name,
        __index = function(_, key) return Strict.missingFn(name, key, procName) end,
    })
end

-- Est-ce un objet du jeu (Java) ? Ces valeurs ne passent pas dans un message réseau.
function Strict.isGameObject(v)
    if type(v) ~= "table" then return false end
    local mt = getmetatable(v)
    return type(mt) == "table" and rawget(mt, "__pz") == true
end

function Strict.className(v)
    if type(v) ~= "table" then return nil end
    local mt = getmetatable(v)
    return type(mt) == "table" and rawget(mt, "cls") and mt.cls.name or nil
end

-- instanceof(objet, "Classe") avec l'héritage des classes simulées.
function Strict.instanceof(v, className)
    if type(v) ~= "table" then return false end
    local mt = getmetatable(v)
    local c = type(mt) == "table" and rawget(mt, "cls") or nil
    while c do
        if c.name == className then return true end
        c = c.parent
    end
    return false
end

return Strict
