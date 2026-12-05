-- Un processus du jeu simulé (le jeu solo, le serveur ou le jeu d'un joueur) : environnement Lua comme
-- Kahlua, API du jeu utilisée par Knox Parachute, et ce que le jeu fait à chaque image.
--
-- La chute suit le code du jeu 42.22.2 tel que décrit dans docs/recherche/01_chute_et_atterrissage.md :
--   IsoGameCharacter.updateFalling (§ 1.1) : g = 5,001 étages/s² ; dz = v·dt + ½·g·dt² ; si le sol est plus
--   près que dz : atterrissage, impact = v + g·dt·(h/dz), DoLand(impact), vitesse remise à 0 ; sinon
--   z -= dz, v += g·dt, bFalling = v > 1,871. Sur le serveur, dt × 0,16 (§ 1.1).
--   DoLand (§ 1.3) : rien sous 1,871 ; au-dessus, impact gardé ; dégâts au-dessus de 2,236, mais jamais
--   sur un client multijoueur (IsoPlayer.handleLandingImpact sort sur un client) : le serveur les applique
--   à la sortie de l'état « falling » (StatePacket, LANDING_IMPACT) et sur sa propre copie (§ 3.1).
--   Ordre d'une image (§ 1.1) : OnPlayerUpdate → updateFalling → déplacement (postupdate) → OnTick → dessin.
--   getHeightAboveFloor (§ 1.2) : 1 sans case courante ; sinon descend jusqu'au premier sol plein.
--   Case courante du joueur local : la première case qui existe en dessous (setCurrentSquareFromPosition).
--   Déplacement de l'image (postupdate / DoCollide, 42.22, revue de la 0.1.0 § 1) : le jeu compare la case
--   courante (descendue) de départ et celle d'arrivée ; |dz| > 1 → collision (testCollideAdjacent@33-66) ;
--   sinon la règle de la case de départ (collideMatrix, CalculateCollide) : étage différent → collision,
--   mur sur le bord commun, case d'eau → collision, voisine sans sol dont la case du dessous n'existe pas
--   → collision ; une collision ramène à la position notée par setLastX (après OnPlayerUpdate).
-- Le reste (copies des autres joueurs, cases retirées, objets portés envoyés par le serveur, sons locaux ou
-- relayés) suit les règles du skill pz-mod-docs (references/multijoueur.md) et les recherches de Dragon
-- Bloodline, comme son banc tests/mp.
local Strict = require("strict")
local U = require("util")
local W = require("world")

local Game = {}
Game.GRAV = 5.001
Game.FALL = 1.871
Game.NODMG = 2.236
Game.LETHAL = 5.917
local GRAV, FALL, NODMG = Game.GRAV, Game.FALL, Game.NODMG
local floor = math.floor

-- ---------------------------------------------------------------- objets d'inventaire
local Item = Strict.class("InventoryItem")
Game.Item = Item
function Item.m:getFullType() return self._ft end
function Item.m:getType() return (self._ft:match("%.(.+)$")) end
function Item.m:getID() return self._id end
function Item.m:getCondition() return self._cond end
function Item.m:setCondition(v) self._cond = v end
function Item.m:hasModData() for _ in pairs(self._md) do return true end return false end
function Item.m:getModData() return self._md end
function Item.m:copyModData(t) for k, v in pairs(t) do self._md[k] = U.deepcopy(v) end end
function Item.m:getBodyLocation() return self._loc end
function Item.m:IsClothing() return self._loc ~= nil end

local Container = Strict.class("ItemContainer")
function Container.m:AddItem(item)
    if not Strict.instanceof(item, "InventoryItem") then error("AddItem : objet attendu", 2) end
    self._proc:invChange(self._owner, "AddItem")
    table.insert(self._items, item)
    return item
end
function Container.m:Remove(item)
    self._proc:invChange(self._owner, "Remove")
    for i, it in ipairs(self._items) do
        if it == item then table.remove(self._items, i); return end
    end
end
function Container.m:contains(item) for _, it in ipairs(self._items) do if it == item then return true end end return false end
function Container.m:getItems() return W.list(self._proc, self._items) end

-- Liste des objets (types) dans un inventaire, pour les vérifications.
function Game.invTypes(player)
    local out = {}
    for _, it in ipairs(player._inv._items) do table.insert(out, it._ft) end
    table.sort(out)
    return out
end

-- ---------------------------------------------------------------- joueurs
-- _kind : "local" (le joueur de ce jeu), "remote" (copie d'un autre joueur chez un joueur), "server"
-- (copie du serveur).
local Player = Strict.class("IsoPlayer", W.IsoGameCharacter)
Game.Player = Player

function Game.newPlayer(proc, spec, kind)
    local p = Player.new({
        _proc = proc, _id = spec.id or 0, _user = spec.user or "player", _kind = kind,
        _x = spec.x, _y = spec.y, _z = spec.z or 0, _nx = spec.x, _ny = spec.y,
        _lx = spec.x, _ly = spec.y, _lz = spec.z or 0,
        _dx = 1, _dy = 0, _lfs = 0, _fallTime = 0, _bFalling = false, _state = "idle", _impact = 0,
        _vars = {}, _md = {}, _worn = {}, _dead = false, _block = false, _ignore = false, _climbing = false,
        _voice = nil, _falls = {}, _damage = {}, _inWorld = true, _removals = 0, _realx = spec.x, _realy = spec.y,
        _realz = floor(spec.z or 0), _tx = spec.x, _ty = spec.y, _walk = nil, _speedLog = {},
    })
    p._inv = Container.new({ _proc = proc, _owner = p, _items = {} })
    return p
end

function Player.m:getX() return self._x end
function Player.m:getY() return self._y end
function Player.m:getZ() return self._z end
function Player.m:setX(v) self._x = v; self._nx = v end
function Player.m:setY(v) self._y = v; self._ny = v end
function Player.m:setZ(v)
    if type(v) ~= "number" or v ~= v then error("setZ : nombre attendu", 2) end
    self._z = math.max(-32, math.min(31, v)); self._lz = self._z           -- IsoMovingObject.setZ appelle setLastZ
end
function Player.m:setLastX(v) self._lx = v end
function Player.m:setLastY(v) self._ly = v end
function Player.m:setLastZ(v) self._lz = v end
-- IsoMovingObject.setCurrentSquareFromPosition() (jar 42.22.2) : la case (x, y, z), sinon la première qui existe en
-- dessous ; setCurrent. 0.1.10 : appelé par KP_View.lua sur la copie d'un parachutiste distant.
function Player.m:setCurrentSquareFromPosition()
    local cell = self._proc.cell
    local x, y = floor(self._x), floor(self._y)
    local sq
    for lz = floor(self._z), 0, -1 do
        sq = cell:getGridSquare(x, y, lz)
        if sq then break end
    end
    self._curSqSet = sq
    self._curSqCalls = (self._curSqCalls or 0) + 1
end
function Player.m:getLastFallSpeed() return self._lfs end
function Player.m:setLastFallSpeed(v)
    if type(v) ~= "number" or v ~= v then error("setLastFallSpeed : nombre attendu", 2) end
    self._lfs = v
end
function Player.m:getFallTime() return self._fallTime end
function Player.m:setFallTime(v) self._fallTime = v end
function Player.m:isbFalling() return self._bFalling end
function Player.m:setbFalling(v) self._bFalling = v == true end
function Player.m:isDead() return self._dead end
function Player.m:getVehicle() return nil end
function Player.m:isClimbing() return self._climbing end
function Player.m:isAsleep() return false end
function Player.m:isLocalPlayer() return self._kind == "local" end
function Player.m:getPlayerNum() return 0 end          -- copies : valeur Java par défaut (⏳ comme Dragon Bloodline)
function Player.m:getOnlineID() return self._id end
function Player.m:getUsername() return self._user end
function Player.m:getModData() return self._md end
function Player.m:getInventory() return self._inv end
function Player.m:getForwardDirectionX() return self._dx end
function Player.m:getForwardDirectionY() return self._dy end
function Player.m:setTargetAndCurrentDirection(x, y)
    if type(x) ~= "number" or type(y) ~= "number" or x * x + y * y <= 1e-9 then
        error("setTargetAndCurrentDirection : direction nulle ou invalide", 2)
    end
    local l = math.sqrt(x * x + y * y)
    self._dx, self._dy = x / l, y / l
end
function Player.m:setVariable(k, v)
    if type(k) ~= "string" then error("setVariable : nom attendu", 2) end
    self._vars[k] = v
end
function Player.m:clearVariable(k) self._vars[k] = nil end
function Player.m:getVariableBoolean(k) local v = self._vars[k]; return v == true or v == "true" end
function Player.m:setBlockMovement(v) self._block = v == true end
function Player.m:isBlockMovement() return self._block end
function Player.m:setIgnoreMovement(v) self._ignore = v == true end
function Player.m:stopPlayerVoiceSound(name)
    if self._voice == name then self._voice = nil end
    return 0
end
-- IsoPlayer.moveUnmodded : ajoute au déplacement de l'image (nx, ny), appliqué avec les murs (postupdate).
function Player.m:moveUnmodded(dx, dy)
    if type(dx) ~= "number" or type(dy) ~= "number" or dx ~= dx or dy ~= dy then error("moveUnmodded : nombres", 2) end
    self._nx, self._ny = self._nx + dx, self._ny + dy
    self._proc.stats.moveUnmodded = self._proc.stats.moveUnmodded + 1
end

-- Case courante (voir l'en-tête).
function Player.m:getCurrentSquare()
    local cell = self._proc.cell
    local x, y, z = floor(self._x), floor(self._y), floor(self._z)
    if self._kind == "local" then
        for lz = z, 0, -1 do
            local sq = cell:getGridSquare(x, y, lz)
            if sq then return sq end
        end
        return nil
    elseif self._kind == "remote" then
        if not self._inWorld then return nil end
        if self._frozen then return self._curSqSet or self._stuckSq end    -- en l'air : voir Process:updateRemote
        return cell:getGridSquare(x, y, z)
    end
    return cell:getGridSquare(x, y, z) or cell:getGridSquare(x, y, z + 1)
end
function Player.m:getSquare() return self:getCurrentSquare() end

-- IsoGameCharacter.getHeightAboveFloor (recherche 01 § 1.2).
function Player.m:getHeightAboveFloor()
    local cur = self:getCurrentSquare()
    if not cur then return 1 end
    local cell = self._proc.cell
    local x, y = floor(self._x), floor(self._y)
    for lz = cur._z, 0, -1 do
        local sq = cell:getGridSquare(x, y, lz)
        if sq and sq:TreatAsSolidFloor() then return self._z - lz end
    end
    return self._z
end

-- objets portés
function Player.m:getWornItem(loc)
    if type(loc) ~= "string" then error("getWornItem : emplacement (ItemBodyLocation) attendu, reçu " .. tostring(loc), 2) end
    return self._worn[loc]
end
function Player.m:setWornItem(loc, item)
    if type(loc) ~= "string" then error("setWornItem : emplacement attendu", 2) end
    self._worn[loc] = item
    self._proc:invChange(self, "setWornItem")
    -- IsoGameCharacter.setWornItem → syncClothing : sur le serveur, envoyé à tous (42.22.2)
    if self._proc.isServer then self._proc.H:sendWorn(self, loc, item) end
end
function Player.m:removeWornItem(item, drop)
    for loc, it in pairs(self._worn) do
        if it == item then self:setWornItem(loc, nil) end
    end
end

-- ---------------------------------------------------------------- physique (code du jeu, voir l'en-tête)
-- Renvoie l'impact de l'atterrissage (ou nil si pas d'atterrissage à cette image).
function Game.updateFalling(p, dt, onServer)
    if p._vehicle or p._climbing then
        p._fallTime, p._lfs, p._bFalling = 0, 0, false
        return nil
    end
    if not p:getCurrentSquare() then return nil end           -- current == null : pas de chute
    if onServer then dt = dt * 0.16 end
    if dt <= 0 then return nil end
    local h = p:getHeightAboveFloor()
    local v = p._lfs
    local dz = v * dt + 0.5 * GRAV * dt * dt
    if dz > h then
        p._z = p._z - h
        p._lz = p._z
        local impact = v + GRAV * dt * (h / dz)
        Game.doLand(p, impact)
        p._fallTime, p._lfs, p._bFalling = 0, 0, false
        return impact
    end
    local v2 = v + GRAV * dt
    p._z = p._z - dz
    p._lz = p._z
    p._fallTime, p._lfs, p._bFalling = v2 / GRAV, v2, v2 > FALL
    return nil
end

-- IsoGameCharacter.DoLand → handleLandingImpact (recherche 01 § 1.3, § 3.1).
function Game.doLand(p, v)
    local proc = p._proc
    table.insert(p._falls, { t = proc.H.now, v = v, z = p._z, kind = p._kind, pose = p._vars.KP_Canopy,
                             laf = p._vars.bLandAnimFinished })
    if v < FALL then return end
    p._impact = v
    if proc.isClient then return end                      -- un client ne calcule jamais ses dégâts
    if v >= NODMG then
        table.insert(p._damage, { t = proc.H.now, v = v, lethal = v >= Game.LETHAL })
        table.insert(proc.H.fallDamage, { t = proc.H.now, proc = proc.name, user = p._user, v = v, z = p._z })
    end
end

-- État « falling » (IsoPlayer : entrée quand bFalling devient vrai, sortie quand il redevient faux).
function Game.fallState(p)
    if p._bFalling and p._state ~= "falling" then
        p._state = "falling"
        p._vars.bLandAnimFinished = nil                                         -- PlayerFallingState.enter : clearVariable
        p._fallingEntered = (p._fallingEntered or 0) + 1
        if p:getHeightAboveFloor() > 1.5 then p._voice = "DeathFall" end        -- PlayerFallingState.enter
    elseif not p._bFalling and p._state == "falling" then
        p._state = "idle"
        local impact = p._impact or 0
        p._impact = 0
        -- PlayerFallingState.exit : LANDING_IMPACT part au serveur (StatePacket), qui fait DoLand (§ 3.1)
        if p._proc.isClient then p._proc.H:stateExit(p._proc, p, impact) end
    end
end

-- Première case qui existe en (x, y), à l'étage floor(z) ou en dessous (setCurrentSquareFromPosition@15-58).
local function descend(cell, x, y, z)
    local fx, fy = floor(x), floor(y)
    for lz = floor(z), 0, -1 do
        local sq = cell:getGridSquare(fx, fy, lz)
        if sq then return sq end
    end
    return nil
end
Game.descend = descend

-- Le pas de la case a à la case b (cases descendues) est-il refusé par le jeu ? (testCollideAdjacent,
-- CalculateCollide : voir l'en-tête ; pas d'escaliers, de portes ni de fenêtres dans le banc)
local function gameCollide(world, cell, a, b)
    local dx, dy, dz = b._x - a._x, b._y - a._y, b._z - a._z
    if math.abs(dx) > 1 or math.abs(dy) > 1 or math.abs(dz) > 1 then return true end        -- testCollideAdjacent@33-66
    if a._kind == "water" or b._kind == "water" then return true end                        -- CalculateCollide@16-57
    if dz ~= 0 then return true end                                                         -- CalculateCollide@3105-3176
    if dx ~= 0 and dy ~= 0 then
        -- en diagonale : par l'une ou l'autre case voisine
        return world:wallBetween(a._x, a._y, b._x, a._y, a._z) and world:wallBetween(a._x, a._y, a._x, b._y, a._z)
    end
    if world:wallBetween(a._x, a._y, b._x, b._y, a._z) then return true end
    if b._z > 0 and not b:TreatAsSolidFloor() and cell:getGridSquare(b._x, b._y, b._z - 1) == nil then
        return true                                                                         -- CalculateCollide@3033-3104
    end
    return false
end

-- Déplacement de l'image (nx, ny) appliqué avec les collisions du jeu (IsoMovingObject.postupdate /
-- DoCollide), une direction après l'autre (le jeu refait DoCollide pour glisser le long d'un mur).
function Game.postupdate(p)
    local proc = p._proc
    local cell, world = proc.cell, proc.H.world
    local nx, ny = p._nx, p._ny
    -- au plus une case par image (postupdate@221-295 : pas ramené à une longueur de 1)
    local mdx, mdy = nx - p._x, ny - p._y
    local ml = math.sqrt(mdx * mdx + mdy * mdy)
    if ml > 1 then nx, ny = p._x + mdx / ml, p._y + mdy / ml end
    local last = p._curSq or descend(cell, p._x, p._y, p._z)        -- postupdate@180-185 : last = current
    if last then
        local cur = descend(cell, nx, p._y, p._z)
        if cur and cur ~= last and gameCollide(world, cell, last, cur) then
            nx = p._lx                                              -- postupdate@736-746 : setNextX(getLastX())
            proc.stats.collisions = proc.stats.collisions + 1
        end
        local last2 = descend(cell, nx, p._y, p._z) or last
        local cur2 = descend(cell, nx, ny, p._z)
        if cur2 and cur2 ~= last2 and gameCollide(world, cell, last2, cur2) then
            ny = p._ly                                              -- postupdate@709-719 : setNextY(getLastY())
            proc.stats.collisions = proc.stats.collisions + 1
        end
    end
    p._x, p._y = nx, ny
    p._nx, p._ny = nx, ny
    p._curSq = descend(cell, nx, ny, p._z)                          -- findCurrentGridSquare
end

-- ---------------------------------------------------------------- sons
local Emitter = Strict.class("FMODSoundEmitter")
local soundSeq = 0
local function newEmitter(proc, x, y, z)
    local e = Emitter.new({ _proc = proc, _x = x, _y = y, _z = z, _playing = {} })
    table.insert(proc.emitters, e)
    return e
end
-- relayé aux autres joueurs à moins de 70 cases en multijoueur, et joué ici ; rien sur le serveur
function Emitter.m:playSound(name)
    local p = self._proc
    if p.isServer then p.stats.serverSounds = p.stats.serverSounds + 1; return 0 end
    soundSeq = soundSeq + 1
    self._playing[soundSeq] = name
    p:soundPlayed(name, self._x, self._y, self._z, "playSound")
    if p.isClient then p.H:relaySound(p, name, self._x, self._y, self._z) end
    return soundSeq
end
-- local seulement (surcharge à 3 arguments)
function Emitter.m:playSoundImpl(name, worldSound, parent)
    local p = self._proc
    if p.isServer then return 0 end
    if worldSound ~= false then error("playSoundImpl(nom, false, nil) attendu (son local)", 2) end
    soundSeq = soundSeq + 1
    self._playing[soundSeq] = name
    p:soundPlayed(name, self._x, self._y, self._z, "playSoundImpl")
    return soundSeq
end
function Emitter.m:isPlaying(id) return self._playing[id] ~= nil end
function Emitter.m:setPos(x, y, z) self._x, self._y, self._z = x, y, z end
function Emitter.m:stopSound(id) self._playing[id] = nil; return 0 end
function Emitter.m:setVolume() end

-- Sons en boucle encore joués par un processus (nom → nombre).
function Game.loopsPlaying(proc, name)
    local n = 0
    for _, e in ipairs(proc.emitters) do
        for _, nm in pairs(e._playing) do if nm == name then n = n + 1 end end
    end
    return n
end

local World = Strict.class("IsoWorld")
function World.m:getFreeEmitter(x, y, z) return newEmitter(self._proc, x, y, z) end
function World.m:getCell() return self._proc.cell end

local Core = Strict.class("Core")
local KEYMAP = { Forward = 17, Backward = 31, Left = 30, Right = 32, Run = 42, Sprint = 219, Interact = 18 }
Game.KEYMAP = KEYMAP
function Core.m:getKey(n)
    if not KEYMAP[n] then error("getKey : nom de touche inconnu " .. tostring(n), 2) end
    return KEYMAP[n]
end
-- touche de secours de chaque action (Options > Touches) : les flèches dans le banc (0 = aucune)
local ALTKEYMAP = { Forward = 200, Backward = 208, Left = 203, Right = 205 }
Game.ALTKEYMAP = ALTKEYMAP
function Core.m:getAltKey(n)
    if not KEYMAP[n] then error("getAltKey : nom de touche inconnu " .. tostring(n), 2) end
    return ALTKEYMAP[n] or 0
end
function Core.m:isOption3DGroundItem() return self._proc.opt3D end
function Core.m:getScreenWidth() return 1920 end
function Core.m:getScreenHeight() return 1080 end

local GameTime = Strict.class("GameTime")
function GameTime.m:getTimeDelta() return self._proc.frameDt end
function GameTime.m:getWorldAgeHours() return 100 + self._proc.H.now / 1000 / 150 end

local Climate = Strict.class("ClimateManager")
function Climate.m:getDayLightStrength() return 0.8 end

local Renderer = Strict.class("SpriteRenderer")
function Renderer.m:render(...)
    local n = select("#", ...)
    local p = self._proc
    if n ~= 10 then p:anomaly("getRenderer():render avec " .. n .. " arguments (10 attendus)") end
    local t, x, y, w, h = ...
    table.insert(p.frame.draws2D, { path = t and t._path, x = x, y = y, w = w, h = h })
end
local Texture = Strict.class("Texture")
function Texture.m:getWidth() return self._w end
function Texture.m:getHeight() return self._h end

-- ---------------------------------------------------------------- environnement Lua (comme Kahlua)
local function kahluaToString(v)
    if math.type(v) == "float" and v == floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
    return tostring(v)
end

local EVENTS = {
    "OnTick", "OnTickEvenPaused", "OnPlayerUpdate", "OnCreatePlayer", "OnPlayerDeath", "OnKeyPressed",
    "OnKeyStartPressed", "OnPreUIDraw", "OnPostUIDraw", "RenderOpaqueObjectsInWorld", "OnGameStart", "OnGameBoot",
    "OnInitGlobalModData", "OnClientCommand", "OnServerCommand", "OnServerStarted", "OnPreDistributionMerge",
    "OnPostDistributionMerge", "OnClothingUpdated", "OnFillWorldObjectContextMenu", "OnFillInventoryObjectContextMenu",
    "EveryOneMinute", "EveryTenMinutes", "OnSave", "OnLoad", "OnPlayerGetDamage", "OnConnected", "OnDisconnect",
}

local function newEvents(proc)
    local known = {}
    for _, n in ipairs(EVENTS) do known[n] = true end
    return setmetatable({}, { __index = function(t, k)
        if not known[k] then error("événement inconnu Events." .. tostring(k) .. " (à ajouter à EVENTS dans tests/kp/game.lua s'il existe dans le jeu)", 2) end
        local e = {
            Add = function(f)
                if type(f) ~= "function" then error("Events." .. k .. ".Add : fonction attendue", 2) end
                proc.handlers[k] = proc.handlers[k] or {}
                table.insert(proc.handlers[k], f)
            end,
            Remove = function(f)
                local l = proc.handlers[k] or {}
                for i = #l, 1, -1 do if l[i] == f then table.remove(l, i) end end
            end,
        }
        rawset(t, k, e)
        return e
    end })
end

local function newEnv(proc)
    local env = {}
    env._G = env
    for _, k in ipairs({ "type", "tonumber", "pairs", "ipairs", "select", "error", "assert", "pcall", "xpcall",
                         "setmetatable", "getmetatable", "rawget", "rawset", "rawequal" }) do
        env[k] = _G[k]
    end
    env.tostring = kahluaToString
    env.unpack = table.unpack
    env.string = {}
    for _, k in ipairs({ "byte", "char", "find", "format", "gmatch", "gsub", "len", "lower", "match", "rep",
                         "reverse", "sub", "upper" }) do env.string[k] = string[k] end
    env.table = { insert = table.insert, remove = table.remove, concat = table.concat, sort = table.sort }
    env.math = {}
    for k, v in pairs(math) do env.math[k] = v end
    env.math.random, env.math.randomseed = nil, nil            -- absents de Kahlua
    env.math.type, env.math.tointeger, env.math.ult = nil, nil, nil
    env.math.atan2 = function(y, x) return math.atan(y, x) end
    env.math.pow = function(a, b) return a ^ b end
    env.os = { time = os.time, date = os.date, clock = os.clock }
    env.print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = kahluaToString((select(i, ...))) end
        proc:log(table.concat(parts, "\t"))
    end
    env.require = function(name) return proc:require(name) end
    setmetatable(env, { __index = function(_, k)
        proc.unknownGlobals[k] = (proc.unknownGlobals[k] or 0) + 1
        return nil
    end })
    return env
end

-- ---------------------------------------------------------------- un processus
local Process = {}
Process.__index = Process
Game.Process = Process

-- kind : "sp" (solo), "server", "client"
function Game.newProcess(H, name, kind, opts)
    opts = opts or {}
    local p = setmetatable({}, Process)
    p.H, p.name, p.kind = H, name, kind
    p.isServer, p.isClient, p.isSP = kind == "server", kind == "client", kind == "sp"
    p.dirs = (kind == "server") and { "shared", "server" } or { "shared", "client", "server" }
    p.handlers, p.inbox, p.ccTimes, p.players = {}, {}, {}, {}
    p.connected = true
    p.modData, p.keys, p.emitters = {}, {}, {}
    p.lastKeys, p.taps = {}, {}
    p.sandbox = U.deepcopy(H.sandbox)
    p.opt3D = opts.opt3D ~= false
    p.frame = { t = 0, calls3D = {}, draws2D = {} }
    p.frames = {}                       -- journal par image (sondes des scénarios)
    p.stats = { created = 0, createExisting = 0, moveUnmodded = 0, collisions = 0, serverSounds = 0, invClient = 0 }
    p.anomalies, p.errors, p.logLines, p.sounds, p.halos = {}, {}, {}, {}, {}
    p.unknownGlobals, p.loaded, p.files, p.requireMissing = {}, {}, {}, {}
    p.clockOffset = opts.clockOffset or 0
    p.period = opts.period or (p.isServer and 100 or 1000 / 30)
    p.frameDt = 0
    p.tickCount = 0
    p.nextPosAt = 0
    p.cell = H.world:newCell(p)
    p.env = newEnv(p)
    Game.install(p)
    return p
end

function Process:log(line)
    table.insert(self.logLines, string.format("%7.2f %s", self.H.now / 1000, line))
    if #self.logLines > 80 then table.remove(self.logLines, 1) end
    if self.H.verbose then print("      [" .. self.name .. "] " .. line) end
end

function Process:anomaly(msg)
    table.insert(self.anomalies, msg)
    error(msg, 3)
end

-- Changement d'inventaire ou d'objet porté. Sur un client multijoueur, il ne compte pas (seul le serveur
-- fait foi, references/multijoueur.md § 3) : c'est noté comme une faute du mod.
function Process:invChange(owner, what)
    if self.isClient and owner and owner._kind == "local" and not self.H.applyingPacket then
        self.stats.invClient = self.stats.invClient + 1
        self.H:violation(self, "changement d'inventaire sur un client (" .. what .. ") : sans effet pour le serveur")
    end
end

function Process:soundPlayed(name, x, y, z, how)
    table.insert(self.sounds, { t = self.H.now, name = name, x = x, y = y, z = z, how = how })
end

-- chargement des fichiers (comme le jeu : par dossier, ordre alphabétique des chemins)
local VANILLA = { ["PZAPI/ModOptions"] = true, ["Items/ProceduralDistributions"] = true }

function Process:runFile(dir, rel)
    local key = rel:gsub("%.lua$", "")
    if self.loaded[key] then return end
    self.loaded[key] = true
    local H = self.H
    local path = H.modRoot .. "/" .. dir .. "/" .. rel
    local src = U.readFile(path)
    -- mutations (autotest du banc) : remplacements de texte dans le source avant le chargement
    for _, rep in ipairs((H.patches or {})[dir .. "/" .. rel] or {}) do
        local a, b = src:find(rep[1], 1, true)
        if not a then H:fail("mutation : texte introuvable dans " .. dir .. "/" .. rel .. " : " .. rep[1]:sub(1, 60)) end
        src = src:sub(1, a - 1) .. rep[2] .. src:sub(b + 1)
    end
    for _, pb in ipairs(U.kahluaSyntax(src)) do H.syntaxProblems[dir .. "/" .. rel .. " " .. pb] = true end
    table.insert(self.files, dir .. "/" .. rel)
    local f, err = load(src, "@" .. dir .. "/" .. rel, "t", self.env)
    if not f then H:fail(string.format("le fichier %s/%s ne se charge pas (%s) : %s", dir, rel, self.name, err)) end
    local ok, e = xpcall(f, debug.traceback)
    if not ok then self:luaError("chargement de " .. dir .. "/" .. rel, e) end
end

function Process:loadDir(dir)
    for _, rel in ipairs(U.listLua(self.H.modRoot .. "/" .. dir)) do
        if not rel:match("^Translate/") then self:runFile(dir, rel) end
    end
end

function Process:require(name)
    local key = name:gsub("%.lua$", "")
    if self.loaded[key] then return end
    if VANILLA[key] then self.loaded[key] = true; return end
    for _, dir in ipairs(self.dirs) do
        if U.exists(self.H.modRoot .. "/" .. dir .. "/" .. key .. ".lua") then
            self:runFile(dir, key .. ".lua")
            return
        end
    end
    self.requireMissing[key] = true
    self:log('require("' .. name .. '") introuvable')
end

function Process:luaError(what, err)
    local e = { t = self.H.now, proc = self.name, what = what, msg = tostring(err) }
    table.insert(self.errors, e)
    table.insert(self.H.errors, e)
    self:log("ERREUR " .. what .. " : " .. e.msg:match("^[^\n]*"))
end

function Process:fire(name, ...)
    local list = self.handlers[name]
    if not list then return end
    local copy = { table.unpack(list) }
    for _, f in ipairs(copy) do
        local ok, err = xpcall(f, debug.traceback, ...)
        if not ok then self:luaError(name, err) end
    end
end

-- Morceaux de carte chargés : 64 cases autour du joueur local ; autour de tous les joueurs pour le serveur.
function Process:isLoaded(x, y)
    local R = 8
    local cx, cy = x // W.CHUNK, y // W.CHUNK
    if not self.isServer then
        local lp = self.localPlayer
        if not lp then return false end
        return math.abs(cx - floor(lp._x) // W.CHUNK) <= R and math.abs(cy - floor(lp._y) // W.CHUNK) <= R
    end
    for _, p in pairs(self.players) do
        if not p._gone and math.abs(cx - floor(p._x) // W.CHUNK) <= R and math.abs(cy - floor(p._y) // W.CHUNK) <= R then
            return true
        end
    end
    return false
end

-- ---------------------------------------------------------------- une image
function Process:tick()
    local H = self.H
    local now = H.now
    local dt = math.max(0, (now - (self.lastTickAt or (now - self.period))) / 1000)
    self.lastTickAt = now
    self.tickCount = self.tickCount + 1
    self.frameDt = dt
    if self.isServer then
        self:receive()
        self:serverWorld(dt)
        if not H:serverPaused() then self:fire("OnTick", self.tickCount) end
        for _, f in ipairs(H.serverProbes) do f(self) end
        return
    end
    self:receive()
    -- touches (GameKeyboard.update, 42.22) : OnKeyStartPressed quand une touche s'enfonce (enfoncée à cette
    -- image, pas à la précédente), OnKeyPressed quand elle est RELÂCHÉE ; une frappe (H:press) dure une image
    local down = {}
    for k in pairs(self.keys) do down[k] = true end
    local starts, releases = {}, {}
    for k in pairs(down) do if not self.lastKeys[k] then table.insert(starts, k) end end
    for k in pairs(self.lastKeys) do if not down[k] then table.insert(releases, k) end end
    table.sort(starts); table.sort(releases)
    for _, k in ipairs(starts) do self:fire("OnKeyStartPressed", k) end
    for _, k in ipairs(releases) do self:fire("OnKeyPressed", k) end
    self.lastKeys = down
    local lp = self.localPlayer
    local x0, y0 = lp and lp._x, lp and lp._y
    if lp and not lp._dead then
        lp._nx, lp._ny = lp._x, lp._y                         -- preupdate
        self:fire("OnPlayerUpdate", lp)
        local w = lp._walk
        if w and not lp._block then                           -- marche commandée par le scénario
            local dx, dy = w.x - lp._x, w.y - lp._y
            local d = math.sqrt(dx * dx + dy * dy)
            local step = (w.speed or 3) * dt
            if d <= step then lp._nx, lp._ny = w.x, w.y; lp._walk = nil
            elseif d > 1e-6 then lp._nx, lp._ny = lp._x + dx / d * step, lp._y + dy / d * step; lp._dx, lp._dy = dx / d, dy / d end
        end
        lp._lx, lp._ly, lp._lz = lp._x, lp._y, lp._z         -- IsoGameCharacter.updateInternal@499-525 (après OnPlayerUpdate)
        Game.updateFalling(lp, dt, false)
        Game.fallState(lp)
        Game.postupdate(lp)
        -- animation : le nœud du mod dans l'état « falling » (KP_CanopyFall.xml) pose bLandAnimFinished au début
        if lp._state == "falling" and lp._vars.KP_Canopy == true then lp._vars.bLandAnimFinished = true end
        if dt > 0 then table.insert(lp._speedLog, { t = now, v = U.dist2(x0, y0, lp._x, lp._y) / dt }) end
        if self.isClient and now >= self.nextPosAt then         -- position envoyée toutes les 200 ms, z entier
            self.nextPosAt = now + 200
            H:sendPosition(self, lp)
        end
    end
    if self.isClient then
        for _, r in pairs(self.players) do
            if r._kind == "remote" and not r._gone and r._inWorld then self:updateRemote(r, dt) end
        end
    end
    self:fire("OnTick", self.tickCount)
    self:render()
    for k in pairs(self.taps) do self.keys[k] = nil end
    self.taps = {}
end

-- Paquets reçus (multijoueur).
function Process:receive()
    if self.isSP then return end
    local H = self.H
    for _, m in ipairs(H.net:due(self)) do
        local k, pl = m.kind, m.payload
        H.applyingPacket = true
        if k == "ccmd" then
            local player = self.players[pl.id]
            if player and not player._gone then
                if m.entry then m.entry.status = "livré" end
                self:fire("OnClientCommand", pl.module, pl.cmd, player, pl.args)
            elseif m.entry then m.entry.status = "perdu (joueur déconnecté)" end
        elseif k == "scmd" then
            if m.entry then m.entry.status = "livré" end
            self:fire("OnServerCommand", pl.module, pl.cmd, pl.args)
        elseif k == "pos" then
            if self.isServer then H:serverGotPosition(pl, m.from) else self:remotePosition(pl) end
        elseif k == "stateExit" then
            local sp = self.players[pl.id]
            if sp and not sp._gone then
                table.insert(H.stateExits, { t = H.now, user = sp._user, impact = pl.impact })
                Game.doLand(sp, pl.impact)                    -- PlayerFallingState.processOnExit (§ 3.1)
            end
        elseif k == "worn" then
            self:applyWorn(pl)
        elseif k == "invadd" then
            local lp = self.localPlayer
            if lp and not self:findItem(lp, pl.iid) then table.insert(lp._inv._items, H:copyItem(self, pl.ft, pl.iid)) end
        elseif k == "invrem" then
            local lp = self.localPlayer
            if lp then
                for i, it in ipairs(lp._inv._items) do
                    if it._id == pl.iid then table.remove(lp._inv._items, i); break end
                end
                for loc, it in pairs(lp._worn) do if it._id == pl.iid then lp._worn[loc] = nil end end
            end
        elseif k == "sound2" then
            self:soundPlayed(pl.name, pl.x, pl.y, pl.z, "relayé")
        end
        H.applyingPacket = false
    end
end

function Process:findItem(p, iid)
    for _, it in ipairs(p._inv._items) do if it._id == iid then return it end end
    return nil
end

-- Objets portés d'un joueur changés sur le serveur (SyncClothingPacket : reçu par tous ; chez les autres,
-- chaque objet est recréé par son type, recherche 02 § 2.3). Un paquet plus ancien que le dernier est ignoré.
function Process:applyWorn(pl)
    local p = self.players[pl.pid]
    if not p or p._gone then return end
    if p._wornSeq and pl.seq <= p._wornSeq then return end
    p._wornSeq = pl.seq
    local new = {}
    for loc, d in pairs(pl.worn or {}) do
        local it
        if p._kind == "local" then
            it = self:findItem(p, d.iid)
            if not it then it = self.H:copyItem(self, d.ft, d.iid); table.insert(p._inv._items, it) end
        else
            local old = p._worn[loc]
            it = (old and old._id == d.iid) and old or self.H:copyItem(self, d.ft, d.iid)
        end
        new[loc] = it
    end
    p._worn = new
end

-- Paquet de position d'un autre joueur (PlayerPacket.processClient, comme le banc de Dragon Bloodline).
function Process:remotePosition(pl)
    local r = self.players[pl.id]
    if not r or r._kind ~= "remote" or r._gone then return end
    local x, y, z = pl.x, pl.y, pl.z
    r._tx, r._ty = x, y
    if r._inWorld then
        local dxy = U.dist2(r._x, r._y, x, y)
        if dxy > 7 or (math.abs(z - r._z) > 1 and z > floor(r._z)) then
            r._x, r._y, r._z = floor(x), floor(y), z
            r._teleports = (r._teleports or 0) + 1
        else
            r._z = z
        end
    end
    local sq = self.cell:getGridSquare(x, y, z)
    if not sq then
        if r._inWorld then
            r._inWorld = false
            r._removals = r._removals + 1
        end
    elseif not r._inWorld then
        r._inWorld = true
        r._x, r._y, r._z = x, y, z
    end
end

-- Copie d'un autre joueur chez ce joueur : elle rejoint la position reçue, et tombe (sans dégâts) si
-- elle est sur une case sans sol (updateFalling joue aussi pour les copies, recherche 01 § 3.3).
--
-- Observé à l'essai local du 05/12/2026 (jeu 42.22.2, serveur dédié, deux jeux) : pendant la descente sous la voile,
-- le jeu de l'observateur ne déplaçait plus la copie du parachutiste (x, y figés au point du saut) et gardait sa case
-- d'alors (celle du toit) ; tout reprenait au sol, avec une glissade de 4,5 cases. Cause non trouvée : le banc
-- reproduit l'effet pour toute copie à un étage ou plus au-dessus du premier sol plein sous elle. Knox Parachute
-- 0.1.10 tient x, y et la case lui-même (KP_View.lua).
local function heightAboveSolid(proc, r)
    local x, y = floor(r._x), floor(r._y)
    for lz = floor(r._z), 0, -1 do
        local sq = proc.cell:getGridSquare(x, y, lz)
        if sq and sq:TreatAsSolidFloor() then return r._z - lz end
    end
    return r._z
end
function Process:updateRemote(r, dt)
    if heightAboveSolid(self, r) >= 1 then
        if not r._frozen then
            r._stuckSq = self.cell:getGridSquare(r._x, r._y, r._z)
            r._frozen = true
            r._freezes = (r._freezes or 0) + 1
        end
        return
    elseif r._frozen then
        r._frozen, r._stuckSq, r._curSqSet = false, nil, nil
    end
    local dx, dy = r._tx - r._x, r._ty - r._y
    local d = math.sqrt(dx * dx + dy * dy)
    local step = 10 * dt
    if d <= step then r._x, r._y = r._tx, r._ty
    elseif d > 1e-6 then r._x, r._y = r._x + dx / d * step, r._y + dy / d * step end
    local sq = self.cell:getGridSquare(r._x, r._y, r._z)
    if not sq then return end
    local h = r:getHeightAboveFloor()
    if h <= 1e-6 then r._lfs = 0; return end
    r._lfs = r._lfs + GRAV * dt
    local nz = r._z - r._lfs * dt
    if r._z - nz >= h then r._z = r._z - h; r._lfs = 0 else r._z = nz end
end

-- Monde du serveur : chaque copie reposée sur le dernier paquet (z ENTIER), puis la chute du jeu
-- (dt × 0,16) si elle a une case à son étage ou au-dessus (recherche 01 § 3.1).
function Process:serverWorld(dt)
    for _, p in pairs(self.players) do
        if not p._gone and not p._dead then
            p._x, p._y, p._z = p._realx, p._realy, p._realz
            Game.updateFalling(p, dt, true)
            p._maxTick = p._lfs                               -- vitesse de chute de ce tic, avant le Lua (OnTick)
            if p._lfs > (p._maxFallSpeed or 0) then p._maxFallSpeed = p._lfs end
        end
    end
end

-- Dessin (joueurs) : RenderOpaqueObjectsInWorld puis OnPreUIDraw ; les appels sont gardés pour les sondes.
function Process:render()
    local H = self.H
    local lp = self.localPlayer
    if not lp then return end
    self.frame = { t = H.now, calls3D = {}, draws2D = {} }
    self:fire("RenderOpaqueObjectsInWorld", 0, floor(lp._x), floor(lp._y), floor(lp._z), lp:getCurrentSquare())
    self:fire("OnPreUIDraw")
    for _, f in ipairs(H.frameProbes) do f(self, self.frame) end
end

-- ---------------------------------------------------------------- l'API du jeu pour ce processus
local function serverForbidden(name)
    return function() error(name .. " appelé sur le serveur (pas de rendu, de touches ni de texte)", 2) end
end

function Game.install(proc)
    local H = proc.H
    local g = proc.env
    local isServer, isClientP = proc.isServer, proc.isClient
    g.Events = newEvents(proc)
    g.isClient = function() return isClientP end
    g.isServer = function() return isServer end
    g.getDebug = function() return true end
    g.isGamePaused = function() return false end
    g.getText = function(k) return k end
    g.getTimestampMs = function() return floor(H.now + proc.clockOffset) end
    g.getGameTime = function() return GameTime.new({ _proc = proc }) end
    g.getClimateManager = function() return Climate.new({ _proc = proc }) end
    g.SandboxVars = proc.sandbox
    g.instanceof = function(o, c) return Strict.instanceof(o, c) end
    g.Keyboard = { KEY_K = 37, KEY_E = 18, KEY_UP = 200, KEY_DOWN = 208, KEY_LEFT = 203, KEY_RIGHT = 205,
                   KEY_SPACE = 57, KEY_APOSTROPHE = 40 }
    g.ItemBodyLocation = Strict.static("ItemBodyLocation", { BACK = "base:back" }, proc.name)
    g.getCell = function() return proc.cell end
    g.getWorld = function() return World.new({ _proc = proc }) end
    g.getCore = function() return Core.new({ _proc = proc }) end
    g.triggerEvent = function(name, ...) proc:fire(name, ...) end
    g.ModData = Strict.static("ModData", {
        getOrCreate = function(tag) proc.modData[tag] = proc.modData[tag] or {}; return proc.modData[tag] end,
        get = function(tag) return proc.modData[tag] end,
    }, proc.name)
    g.ProceduralDistributions = H:distributions(proc)
    g.ItemPickerJava = Strict.static("ItemPickerJava", { Parse = function() proc.parsedLoot = (proc.parsedLoot or 0) + 1 end }, proc.name)

    -- objets
    g.instanceItem = function(ft)
        if type(ft) ~= "string" then error("instanceItem : nom attendu", 2) end
        if not H.itemDefs[ft] then return nil end
        return H:newItem(proc, ft)
    end
    -- envois du serveur (ne font rien ailleurs : GameServer.server en tête, recherche 02 § 2.3)
    local function ownerOf(inv) return inv and inv._owner end
    g.sendAddItemToContainer = function(inv, item)
        if not isServer then return end
        local o = ownerOf(inv)
        if o then H:sendInv(o, "invadd", item) end
    end
    g.sendRemoveItemFromContainer = function(inv, item)
        if not isServer then return end
        local o = ownerOf(inv)
        if o then H:sendInv(o, "invrem", item) end
    end
    g.sendClothing = function(player, loc, item)
        if not isServer then return end
        H:sendWorn(player, loc, item)
    end
    g.syncVisuals = function(player) proc.syncVisuals = (proc.syncVisuals or 0) + 1 end

    -- joueurs
    g.getSpecificPlayer = function(i) if i == 0 then return proc.localPlayer end return nil end
    g.getPlayer = function() return proc.localPlayer end
    g.getOnlinePlayers = function()
        local l = {}
        if proc.isSP then return W.list(proc, l) end            -- en solo : liste vide (recherche 02 § 3.3)
        for _, p in pairs(proc.players) do if not p._gone then table.insert(l, p) end end
        table.sort(l, function(a, b) return a._id < b._id end)
        return W.list(proc, l)
    end
    g.getPlayerByOnlineID = function(id)
        local p = proc.players[id]
        if p and not p._gone then return p end
        return nil
    end

    -- réseau
    g.sendClientCommand = function(a, b, c, d)
        if isServer then error("sendClientCommand appelé sur le serveur", 2) end
        if proc.isSP then H:violation(proc, "sendClientCommand en solo (le serveur n'existe pas : appeler directement)"); return end
        local player, module, cmd, args = a, b, c, d
        if not (Strict.instanceof(player, "IsoPlayer") and player._proc == proc and player._kind == "local") then return end
        H.net:clientCommand(proc, player, module, cmd, args)
    end
    g.sendServerCommand = function(a, b, c, d)
        if not isServer then
            if proc.isSP then H:violation(proc, "sendServerCommand en solo (ne fait rien dans le jeu)") end
            return
        end
        if type(a) == "string" then
            H.net:serverCommand(proc, nil, a, b, c)
        else
            local target = H:clientOf(a)
            if target and not a._gone then H.net:serverCommand(proc, target, b, c, d) end
        end
    end
    g.sendPlayerExtraInfo = function() H:violation(proc, "sendPlayerExtraInfo : expulsion par l'anti-triche") end

    if isServer then
        g.isKeyDown = serverForbidden("isKeyDown")
        g.getRenderer = serverForbidden("getRenderer")
        g.getTexture = serverForbidden("getTexture")
        g.Render3DItem = serverForbidden("Render3DItem")
        g.isoToScreenX = serverForbidden("isoToScreenX")
        g.isoToScreenY = serverForbidden("isoToScreenY")
        g.HaloTextHelper = setmetatable({}, { __index = function(_, k) return serverForbidden("HaloTextHelper." .. tostring(k)) end })
        return
    end

    -- ---------------------------------------------------------- jeu d'un joueur (et solo)
    g.isKeyDown = function(k) return proc.keys[k] == true end
    g.PZAPI = { ModOptions = Strict.static("ModOptions", { create = function(self, id, name)
        return Strict.static("ModOptions.options", {
            addKeyBind = function(_, kid, kname, key, tip)
                if type(key) ~= "number" then error("addKeyBind : touche par défaut attendue", 2) end
                proc.keyBinds = proc.keyBinds or {}
                proc.keyBinds[kid] = key
                return Strict.static("ModOptions.keyBind", { getValue = function() return key end }, proc.name)
            end,
        }, proc.name)
    end }, proc.name) }
    g.HaloTextHelper = Strict.static("HaloTextHelper", {
        addText = function(p, t) table.insert(proc.halos, { t = H.now, text = t, kind = "" }) end,
        addGoodText = function(p, t) table.insert(proc.halos, { t = H.now, text = t, kind = "+" }) end,
        addBadText = function(p, t) table.insert(proc.halos, { t = H.now, text = t, kind = "-" }) end,
    }, proc.name)
    local scale = 32                                          -- pixels par case (zoom du banc)
    g.isoToScreenX = function(i, x, y, z)
        local pl = proc.localPlayer
        return 960 + ((x - pl._x) - (y - pl._y)) * scale * math.sqrt(0.5)
    end
    g.isoToScreenY = function(i, x, y, z)
        local pl = proc.localPlayer
        return 540 + ((x - pl._x) + (y - pl._y)) * scale * math.sqrt(0.5) * 0.5 - (z - pl._z) * 2.449 * scale * 0.866
    end
    local renderer = Renderer.new({ _proc = proc })
    g.getRenderer = function() return renderer end
    local texCache = {}
    g.getTexture = function(path)
        if texCache[path] ~= nil then return texCache[path] or nil end
        local file = H.modRoot .. "/../" .. path:gsub("^media/", "")
        local t = U.exists(file) and Texture.new({ _proc = proc, _path = path, _w = 64, _h = 64 }) or false
        if not t then table.insert(proc.missingTextures, path) end
        texCache[path] = t
        return t or nil
    end
    proc.missingTextures = {}
    g.Render3DItem = function(...)
        local n = select("#", ...)
        local item, sq, x, y, z, rot = ...
        local bad
        if n ~= 6 then bad = "Render3DItem : " .. n .. " arguments"
        elseif not (Strict.instanceof(item, "InventoryItem") and item._proc == proc) then bad = "Render3DItem : objet non créé par instanceItem ici"
        elseif not (Strict.instanceof(sq, "IsoGridSquare") and sq._proc == proc) then bad = "Render3DItem : case nil ou étrangère"
        elseif type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then bad = "Render3DItem : position"
        elseif type(rot) ~= "number" or rot < 0 or rot >= 360 then bad = "Render3DItem : angle " .. tostring(rot) end
        if bad then proc:anomaly(bad) end
        table.insert(proc.frame.calls3D, { ft = item._ft, x = x, y = y, z = z, rot = rot, sqKind = sq._kind, sqZ = sq._z })
    end
end

return Game
