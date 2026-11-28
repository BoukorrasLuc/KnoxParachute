-- La carte des bancs d'essai de Knox Parachute : une « vérité » commune et, pour chaque processus (le jeu
-- solo, le serveur, chaque joueur), SA copie des cases (IsoCell, IsoGridSquare). Rien n'est partagé : une
-- case créée chez un joueur n'existe que chez lui.
--
-- Le coin de carte imite celui du test en jeu (recherche docs/recherche/01 § 1.5, parking de Louisville) :
--   - le parking à étages : x 12615..12651, y 1966..1986, des étages 0 à 8 fermés par des murs (pièces),
--     toit à l'étage 9 (sol plein, à l'air libre, sans rambarde dans le banc) ;
--   - une maison basse : x 12660..12668, y 1990..1998, étages 0 et 1, toit plat à l'étage 2 ;
--   - un abri : x 12640..12644, y 2000..2004, étage 0, toit plat à l'étage 1 ;
--   - un étang : x 12700..12709, y 1960..1990 (cases d'eau au sol).
-- Sol à l'étage 0 partout ailleurs. En hauteur, une case n'existe que si son morceau de carte (8 × 8 cases)
-- a un bâtiment à cet étage (cases d'air sans sol à côté du bâtiment, comme le jeu : IsoChunk.getGridSquare
-- au-dessus de maxLevel renvoie nil) ou si le processus l'a créée (getCell():createNewGridSquare). Une case
-- hors des morceaux chargés du processus n'existe pas.
local Strict = require("strict")

local W = {}
W.__index = W

local CHUNK = 8
W.CHUNK = CHUNK

local ArrayList = Strict.class("ArrayList")
function ArrayList.m:size() return #self._list end
function ArrayList.m:get(i)
    if type(i) ~= "number" or i < 0 or i >= #self._list then
        error(string.format("ArrayList.get(%s) hors de la liste (taille %d)", tostring(i), #self._list), 2)
    end
    return self._list[i + 1]
end
function ArrayList.m:isEmpty() return #self._list == 0 end
W.ArrayList = ArrayList
function W.list(proc, t) return ArrayList.new({ _proc = proc, _list = t or {} }) end

local IsoObject = Strict.class("IsoObject")
local IsoMovingObject = Strict.class("IsoMovingObject", IsoObject)
local IsoGameCharacter = Strict.class("IsoGameCharacter", IsoMovingObject)
W.IsoObject, W.IsoMovingObject, W.IsoGameCharacter = IsoObject, IsoMovingObject, IsoGameCharacter

-- ---------------------------------------------------------------- la vérité commune
function W.new(H)
    local w = setmetatable({}, W)
    w.H = H
    w.x0, w.y0, w.x1, w.y1 = 12300, 1700, 13000, 2300
    w.buildings = {
        { name = "garage", x1 = 12615, x2 = 12651, y1 = 1966, y2 = 1986, top = 9 },   -- toit à l'étage 9
        { name = "house", x1 = 12660, x2 = 12668, y1 = 1990, y2 = 1998, top = 2 },
        { name = "shed", x1 = 12640, x2 = 12644, y1 = 2000, y2 = 2004, top = 1 },
    }
    w.water = { x1 = 12700, x2 = 12709, y1 = 1960, y2 = 1990 }
    w.chunkTop = {}
    for _, b in ipairs(w.buildings) do
        for cx = b.x1 // CHUNK, b.x2 // CHUNK do
            for cy = b.y1 // CHUNK, b.y2 // CHUNK do
                local k = cx .. "," .. cy
                w.chunkTop[k] = math.max(w.chunkTop[k] or 0, b.top)
            end
        end
    end
    return w
end

function W:buildingAt(x, y)
    for _, b in ipairs(self.buildings) do
        if x >= b.x1 and x <= b.x2 and y >= b.y1 and y <= b.y2 then return b end
    end
    return nil
end

function W:isWater(x, y)
    local p = self.water
    return x >= p.x1 and x <= p.x2 and y >= p.y1 and y <= p.y2
end

-- Genre de la case (x, y, z) de la carte, sans les cases créées : "ground", "water", "room", "roof",
-- "air" ou nil (n'existe pas).
function W:baseKind(x, y, z)
    if x < self.x0 or y < self.y0 or x >= self.x1 or y >= self.y1 or z < 0 or z > 31 then return nil end
    local b = self:buildingAt(x, y)
    if z == 0 then
        if b then return "room" end
        return self:isWater(x, y) and "water" or "ground"
    end
    if b and z < b.top then return "room" end
    if b and z == b.top then return "roof" end
    local top = self.chunkTop[(x // CHUNK) .. "," .. (y // CHUNK)]
    if top and z <= top then return "air" end
    return nil
end

-- ---------------------------------------------------------------- cases d'un processus
local Square = Strict.class("IsoGridSquare")
W.Square = Square

local function newSquare(cell, x, y, z, kind)
    return Square.new({ _proc = cell._proc, _cell = cell, _x = x, _y = y, _z = z, _kind = kind })
end

function Square.m:getX() return self._x end
function Square.m:getY() return self._y end
function Square.m:getZ() return self._z end
function Square.m:getCell() return self._cell end
-- sol plein : sol, eau (on se pose dessus), pièces et toits plats (IsoGridSquare.TreatAsSolidFloor)
function Square.m:TreatAsSolidFloor()
    local k = self._kind
    return k == "ground" or k == "water" or k == "room" or k == "roof"
end
function Square.m:isSolidFloor() return self:TreatAsSolidFloor() end
function Square.m:isWaterSquare() return self._kind == "water" end
function Square.m:isOutside() return self._kind ~= "room" end
function Square.m:getFloor() if self:TreatAsSolidFloor() then return self end return nil end

-- ---------------------------------------------------------------- IsoCell d'un processus
local Cell = Strict.class("IsoCell")
W.Cell = Cell

function W:newCell(proc)
    return Cell.new({ _proc = proc, _world = self, _squares = {} })
end

local floor = math.floor

function Cell.m:getGridSquare(x, y, z)
    if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
        error("getGridSquare(" .. tostring(x) .. ", " .. tostring(y) .. ", " .. tostring(z) .. ") : nombres attendus", 2)
    end
    x, y, z = floor(x), floor(y), floor(z)
    if not self._proc:isLoaded(x, y) then return nil end
    local key = x .. "," .. y .. "," .. z
    local sq = self._squares[key]
    if sq then return sq end
    local kind = self._world:baseKind(x, y, z)
    if not kind then return nil end
    sq = newSquare(self, x, y, z, kind)
    self._squares[key] = sq
    return sq
end

-- Crée une case vide (ISBuildingObject.lua le fait pour construire en hauteur) ; nil hors des morceaux chargés.
function Cell.m:createNewGridSquare(x, y, z, recalc)
    x, y, z = floor(x), floor(y), floor(z)
    if not self._proc:isLoaded(x, y) or z < 0 or z > 31 then return nil end
    local existing = self:getGridSquare(x, y, z)
    if existing then
        self._proc.stats.createExisting = self._proc.stats.createExisting + 1
        return existing
    end
    local sq = newSquare(self, x, y, z, "created")
    self._squares[x .. "," .. y .. "," .. z] = sq
    self._proc.stats.created = self._proc.stats.created + 1
    return sq
end

-- Déplacement horizontal d'une case à une autre au même étage : bloqué par un mur (on entre dans une
-- pièce depuis l'extérieur ou on en sort ; pas de portes dans le banc). IsoMovingObject.DoCollide.
function W:blocked(proc, fx, fy, tx, ty, zi)
    if fx == tx and fy == ty then return false end
    local a = self:baseKind(fx, fy, zi)
    local b = self:baseKind(tx, ty, zi)
    return (a == "room") ~= (b == "room")
end

return W
