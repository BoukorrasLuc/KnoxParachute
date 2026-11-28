-- La carte des bancs d'essai de Knox Parachute : une « vérité » commune et, pour chaque processus (le jeu
-- solo, le serveur, chaque joueur), SA copie des cases (IsoCell, IsoGridSquare). Rien n'est partagé : une
-- case créée chez un joueur n'existe que chez lui.
--
-- Le coin de carte imite celui du test en jeu (recherche docs/recherche/01 § 1.5, parking de Louisville) :
--   - le parking à étages : x 12615..12651, y 1966..1986, des étages 0 à 8 fermés par des murs (pièces),
--     toit à l'étage 9 (sol plein, à l'air libre, sans rambarde dans le banc) ;
--   - une maison basse : x 12660..12668, y 1990..1998, étages 0 et 1, toit plat à l'étage 2 ;
--   - un abri : x 12641..12645, y 2000..2004, étage 0, toit plat à l'étage 1 ;
--   - une tour : x 12560..12566, y 1946..1950, étages 0 à 25, toit-terrasse à l'étage 26 (comme la terrasse
--     z = 26 de Louisville, recherche 01 § 1.5) ; sa façade ouest est à la limite d'un morceau de carte ;
--   - un étang : x 12700..12709, y 1960..1990 (cases d'eau au sol).
-- Sol à l'étage 0 partout ailleurs. En hauteur, comme le jeu au chargement de la carte (IsoCell.PlaceLot,
-- 42.22 : une case n'est créée que là où le fichier de carte a des tuiles, puis ses 8 voisines DU MÊME
-- morceau de carte de 8 × 8 cases, au même étage) : une case existe sur le bâtiment, et sur l'anneau d'une
-- case autour de lui à ses étages (cases d'air sans sol), coupé à la limite du morceau. Les murs extérieurs
-- d'un bâtiment sont sur le bord ouest ou nord d'une case (la case de la façade ouest ou nord ; la case juste
-- dehors pour les façades est et sud, qui existe donc : elle porte le mur). Une case peut aussi avoir été
-- créée par le processus (getCell():createNewGridSquare). Une case hors des morceaux chargés n'existe pas.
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
        { name = "shed", x1 = 12641, x2 = 12645, y1 = 2000, y2 = 2004, top = 1 },
        { name = "tower", x1 = 12560, x2 = 12566, y1 = 1946, y2 = 1950, top = 26 },
    }
    w.water = { x1 = 12700, x2 = 12709, y1 = 1960, y2 = 1990 }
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
    -- l'anneau autour d'un bâtiment, du même morceau de carte (IsoCell.PlaceLot), ou une case qui porte un
    -- mur de façade est ou sud : une case d'air, sans sol
    local cx, cy = x // CHUNK, y // CHUNK
    for _, o in ipairs(self.buildings) do
        if z <= o.top then
            for dx = -1, 1 do
                for dy = -1, 1 do
                    local nx, ny = x + dx, y + dy
                    if nx >= o.x1 and nx <= o.x2 and ny >= o.y1 and ny <= o.y2 and nx // CHUNK == cx and ny // CHUNK == cy then
                        return "air"
                    end
                end
            end
        end
        if z < o.top and ((x == o.x2 + 1 and y >= o.y1 and y <= o.y2) or (y == o.y2 + 1 and x >= o.x1 and x <= o.x2)) then
            return "air"
        end
    end
    return nil
end

-- Mur sur le bord ouest (north = false) ou nord (north = true) de la case (x, y), à l'étage z : les murs
-- extérieurs des bâtiments, à leurs étages fermés (pas au toit : pas de rambarde dans le banc).
function W:edgeWall(x, y, z, north)
    for _, b in ipairs(self.buildings) do
        if z >= 0 and z < b.top then
            if north then
                if (y == b.y1 or y == b.y2 + 1) and x >= b.x1 and x <= b.x2 then return true end
            else
                if (x == b.x1 or x == b.x2 + 1) and y >= b.y1 and y <= b.y2 then return true end
            end
        end
    end
    return false
end

-- Mur entre deux cases voisines par un côté (même étage) : sur le bord commun.
function W:wallBetween(fx, fy, tx, ty, z)
    if tx == fx + 1 and ty == fy then return self:edgeWall(tx, ty, z, false) end
    if tx == fx - 1 and ty == fy then return self:edgeWall(fx, fy, z, false) end
    if ty == fy + 1 and tx == fx then return self:edgeWall(tx, ty, z, true) end
    if ty == fy - 1 and tx == fx then return self:edgeWall(fx, fy, z, true) end
    return false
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
-- IsoGridSquare.isInARoom : case d'une pièce (getRoom, ou pièce construite par un joueur)
function Square.m:isInARoom() return self._kind == "room" end
-- IsoGridSquare.getLightLevel(joueur) : la lumière que le jeu a calculée pour ce joueur (lighting[i].lightInfo,
-- la même source que les lumières de sommet qu'utilise Render3DItem). Dans le banc, tous les joueurs sont
-- dehors : les cases du dehors ont la lumière du jour (0,8, comme getDayLightStrength du banc) ; une pièce vue
-- de dehors est noire (le jeu n'éclaire que les pièces où l'on voit : la voile noire du test en jeu de la
-- 0.1.1) ; une case créée vide par le mod n'a pas de lumière calculée (revue 0.1.0 § 5).
function Square.m:getLightLevel(i)
    if type(i) ~= "number" then error("getLightLevel(numéro du joueur) : nombre attendu", 2) end
    local k = self._kind
    if k == "room" or k == "created" then return 0 end
    return 0.8
end
function Square.m:getFloor() if self:TreatAsSolidFloor() then return self end return nil end
-- IsoGridSquare.getWall(bNorth) : le mur du bord nord (vrai) ou ouest (faux) de cette case, ou nil
local WallObj = Strict.class("IsoObject_Wall", IsoObject)
function Square.m:getWall(north)
    if north == nil then error("getWall() sans argument : utiliser getWall(true / false) dans le banc", 2) end
    if self._cell._world:edgeWall(self._x, self._y, self._z, north == true) then
        return WallObj.new({ _proc = self._proc })
    end
    return nil
end
-- IsoGridSquare.isBlockedTo(autre) : mur (ou fenêtre, porte fermée) sur le bord commun (isEdgeElementTo :
-- voisines par un côté, même étage ; en diagonale, rien)
function Square.m:isBlockedTo(o)
    if not Strict.instanceof(o, "IsoGridSquare") then error("isBlockedTo : case attendue", 2) end
    if o._z ~= self._z then return false end
    return self._cell._world:wallBetween(self._x, self._y, o._x, o._y, self._z)
end
-- IsoGridSquare.isHoppableTo(autre) : pas de rambarde ni de clôture dans le banc
function Square.m:isHoppableTo(o) return false end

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


return W
