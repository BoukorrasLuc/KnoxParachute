-- Le banc d'essai : horloge commune, le jeu solo OU un serveur et des joueurs (game.lua) reliés par le faux
-- réseau de Dragon Bloodline (net.lua), objets d'inventaire et leur envoi par le serveur, touches, sondes,
-- vérifications et contexte d'échec.
local Strict = require("strict")
local U = require("util")
local W = require("world")
local Net = require("net")
local Game = require("game")
local S = require("scripts")

local H = {}
H.__index = H

local floor = math.floor

function H.new(opts)
    local self = setmetatable({}, H)
    self.now = 0
    self.seed = opts.seed or 1
    self.verbose = opts.verbose
    self.modRoot = opts.modRoot                     -- dossier media/lua du mod
    self.patches = opts.patches or {}               -- mutations du mod (autotest)
    self.mediaRoot = opts.modRoot:gsub("/lua$", "")
    Strict.missing, Strict.writes = {}, {}
    self.procs, self.clients, self.clientByUser = {}, {}, {}
    self.sandbox = opts.sandbox or { KnoxParachute = { AutoOpen = true, DescentSpeed = 1.0, LootMultiplier = 1.0 } }
    self.errors, self.errSeen, self.missSeen, self.writeSeen = {}, 0, 0, 0
    self.violations, self.fallDamage, self.stateExits, self.syntaxProblems = {}, {}, {}, {}
    self.frameProbes, self.serverProbes = {}, {}
    self.itemSeq = 0
    self.world = W.new(self)
    self.net = Net.new(self, { seed = self.seed, latency = opts.latency, jitter = opts.jitter, shuffle = opts.shuffle })
    self.scripts = S.loadModScripts(self.mediaRoot)
    self.itemDefs = S.itemDefs(self.scripts)
    self.itemDefs["Base.Bag_ALICEpack"] = { loc = "base:back" }
    return self
end

-- ---------------------------------------------------------------- échecs
local FAIL = {}
function H:fail(msg, ctx) error(setmetatable({ msg = msg, ctx = ctx }, FAIL), 0) end
function H.isFailure(e) return getmetatable(e) == FAIL end
function H:check(cond, msg, ctx) if not cond then self:fail(msg, ctx) end end

function H:violation(proc, msg)
    table.insert(self.violations, { t = self.now, proc = proc.name, msg = msg })
end

-- Erreurs Lua du mod, stubs manquants, écritures sur des objets du jeu, dessins incorrects.
function H:health()
    if #self.errors > self.errSeen then
        local e = self.errors[self.errSeen + 1]
        self.errSeen = #self.errors
        self:fail(string.format("erreur Lua dans %s (%s) à %.2f s :\n%s", e.proc, e.what, e.t / 1000, e.msg))
    end
    if #Strict.missing > self.missSeen then
        local m = Strict.missing[self.missSeen + 1]
        self.missSeen = #Strict.missing
        self:fail(m)
    end
    if #Strict.writes > self.writeSeen then
        local m = Strict.writes[self.writeSeen + 1]
        self.writeSeen = #Strict.writes
        self:fail(m)
    end
    for _, p in ipairs(self.procs) do
        if #p.anomalies > (p.anomSeen or 0) then
            local a = p.anomalies[(p.anomSeen or 0) + 1]
            p.anomSeen = #p.anomalies
            self:fail("appel incorrect chez " .. p.name .. " : " .. a)
        end
    end
end

-- ---------------------------------------------------------------- objets
function H:newItem(proc, ft, id)
    if not id then self.itemSeq = self.itemSeq + 1; id = self.itemSeq end
    local def = self.itemDefs[ft] or {}
    return Game.Item.new({ _proc = proc, _ft = ft, _id = id, _loc = def.loc, _cond = 10, _md = {} })
end

function H:copyItem(proc, ft, id) return self:newItem(proc, ft, id) end

-- Le joueur avec ses objets : spec.worn = { ["base:back"] = "KnoxParachute.Parachute" }, spec.inv = { types }.
local function equip(H, proc, p, spec, ids)
    for loc, ft in pairs(spec.worn or {}) do
        local it = H:newItem(proc, ft, ids and ids[ft])
        if ids then ids[ft] = it._id end
        table.insert(p._inv._items, it)
        p._worn[loc] = it
    end
    for _, ft in ipairs(spec.inv or {}) do
        table.insert(p._inv._items, H:newItem(proc, ft))
    end
end

-- Envoi du serveur au joueur propriétaire de l'inventaire (sendAddItemToContainer, sendRemoveItemFromContainer).
function H:sendInv(owner, kind, item)
    local c = self:clientOf(owner)
    if c then self.net:post(self.server, c, kind, { iid = item._id, ft = item._ft }) end
end

-- Objet porté changé sur le serveur : TOUS les objets portés du joueur envoyés à tous les joueurs
-- (SyncClothingPacket décrit chaque objet porté : numéro, type, emplacement ; recherche 02 § 2.3). Le
-- numéro de séquence fait garder le plus récent si deux paquets se croisent.
function H:sendWorn(player, loc, item)
    if not self.server then return end
    self.wornSeq = (self.wornSeq or 0) + 1
    local worn = {}
    for l, it in pairs(player._worn) do worn[l] = { ft = it._ft, iid = it._id } end
    for _, c in ipairs(self.clients) do
        if c.connected then
            self.net:post(self.server, c, "worn", { pid = player._id, seq = self.wornSeq, worn = U.deepcopy(worn) })
        end
    end
end

-- Listes de butin du jeu (assez pour le fichier de butin du mod).
function H:distributions(proc)
    local list = {}
    for _, n in ipairs({ "ArmySurplusBackpacks", "ArmyStorageOutfit", "LockerArmyBedroom", "ArmyBunkerStorage" }) do
        list[n] = { rolls = 4, items = { "Base.Bag_ALICEpack_Army", 10 } }
    end
    proc.lootLists = list
    return { list = list }
end

-- ---------------------------------------------------------------- solo
-- spec : { x, y, z, worn, inv }, opts : { fps, opt3D }
function H:startSP(spec, opts)
    opts = opts or {}
    local p = Game.newProcess(self, "SP", "sp", { period = 1000 / (opts.fps or 60), opt3D = opts.opt3D })
    self.sp = p
    table.insert(self.procs, p)
    local lp = Game.newPlayer(p, spec, "local")
    lp._md = spec.md or {}
    p.localPlayer = lp
    p.players[0] = lp
    equip(self, p, lp, spec)
    if spec.lfs then lp._lfs = spec.lfs end
    p:loadDir("shared")
    p:loadDir("client")
    p:fire("OnGameBoot")
    p:loadDir("server")
    p:fire("OnPreDistributionMerge")
    p:fire("OnInitGlobalModData", true)
    p:fire("OnGameStart")
    p:fire("OnCreatePlayer", 0, lp)
    p.nextAt = self.now + 1
    self:health()
    return p, lp
end

-- ---------------------------------------------------------------- multijoueur
function H:startServer()
    local s = Game.newProcess(self, "S", "server", { period = 100 })
    self.server = s
    table.insert(self.procs, s)
    s.nextAt = 100
    s:loadDir("shared")
    s.listedClientFiles = U.listLua(self.modRoot .. "/client")
    s:loadDir("server")
    s:fire("OnGameBoot")
    s:fire("OnPreDistributionMerge")
    s:fire("OnInitGlobalModData", true)
    s:fire("OnServerStarted")
    self:health()
    return s
end

local CLOCKS = { A = 1234, B = -2345, C = 3456, A2 = 777 }
local PHASE = { A = 5, B = 16, C = 27, A2 = 9 }

-- spec : { id, user, x, y, z, worn, inv }
function H:connect(name, spec, opts)
    opts = opts or {}
    local p = Game.newProcess(self, name, "client", { clockOffset = CLOCKS[name] or 500, period = 1000 / (opts.fps or 30) })
    p.spec = spec
    local lp = Game.newPlayer(p, spec, "local")
    p.localPlayer = lp
    p.players[spec.id] = lp
    table.insert(self.procs, p)
    table.insert(self.clients, p)
    self.clientByUser[spec.user] = p
    -- la copie du serveur, avec les MÊMES objets (mêmes numéros) : le serveur fait foi
    local sp = Game.newPlayer(self.server, spec, "server")
    local ids = {}
    equip(self, self.server, sp, spec, ids)
    equip(self, p, lp, spec, ids)
    self.server.players[spec.id] = sp
    for _, c in ipairs(self.clients) do
        if c ~= p and c.connected then
            local o = c.localPlayer
            local r = Game.newPlayer(p, { id = o._id, user = o._user, x = o._x, y = o._y, z = floor(o._z) }, "remote")
            for loc, it in pairs(o._worn) do r._worn[loc] = self:copyItem(p, it._ft, it._id) end
            r._inWorld = p.cell:getGridSquare(o._x, o._y, floor(o._z)) ~= nil
            p.players[o._id] = r
            local r2 = Game.newPlayer(c, spec, "remote")
            for loc, ft in pairs(spec.worn or {}) do r2._worn[loc] = self:copyItem(c, ft, ids[ft]) end
            r2._inWorld = c.cell:getGridSquare(spec.x, spec.y, floor(spec.z or 0)) ~= nil
            c.players[spec.id] = r2
        end
    end
    p:loadDir("shared")
    p:loadDir("client")
    p:fire("OnGameBoot")
    p:loadDir("server")
    p:fire("OnPreDistributionMerge")
    p:fire("OnInitGlobalModData", false)
    p:fire("OnGameStart")
    p:fire("OnCreatePlayer", 0, lp)
    p.nextAt = self.now + (PHASE[name] or 10)
    self:health()
    return p, lp
end

function H:disconnect(p)
    p.connected = false
    self.net:dropFrom(p)
    p.inbox = {}
    local id = p.localPlayer._id
    local sp = self.server.players[id]
    if sp then sp._gone = true; self.server.players[id] = nil end
    for _, c in ipairs(self.clients) do
        if c ~= p and c.connected then
            local r = c.players[id]
            if r then r._gone = true; r._inWorld = false; c.players[id] = nil end
        end
    end
    self.clientByUser[p.localPlayer._user] = nil
end

function H:serverPaused()
    for _, c in ipairs(self.clients) do if c.connected then return false end end
    return true
end

function H:clientOf(serverPlayer)
    local c = self.clientByUser[serverPlayer._user]
    if c and c.connected then return c end
    return nil
end

-- Position du joueur local envoyée au serveur (z ENTIER, recherche 01 § 3.3), relayée aux joueurs proches.
function H:sendPosition(proc, lp)
    self.net:post(proc, self.server, "pos", { id = lp._id, x = lp._x, y = lp._y, z = floor(lp._z) })
end

function H:serverGotPosition(pl, fromProc)
    local sp = self.server.players[pl.id]
    if not sp or sp._gone then return end
    local t = self.now
    if sp._lastPosAt and not (sp._speedGraceUntil and t < sp._speedGraceUntil) then
        local dt = (t - sp._lastPosAt) / 1000
        if dt > 0 then
            local v = U.dist2(sp._realx, sp._realy, pl.x, pl.y) / dt
            if v > 20 then table.insert(self.violations, { t = t, proc = "S", msg = string.format("anti-triche Speed : %.1f cases/s", v) }) end
        end
    end
    sp._lastPosAt = t
    sp._realx, sp._realy, sp._realz = pl.x, pl.y, pl.z
    for _, c in ipairs(self.clients) do
        if c ~= fromProc and c.connected and U.dist2(pl.x, pl.y, c.localPlayer._x, c.localPlayer._y) < 64 then
            self.net:post(self.server, c, "pos", pl)
        end
    end
end

-- Sortie de l'état « falling » d'un joueur : l'impact part au serveur (StatePacket).
function H:stateExit(proc, lp, impact)
    self.net:post(proc, self.server, "stateExit", { id = lp._id, impact = impact })
end

-- playSound d'un joueur : relayé aux autres joueurs à moins de 70 cases (recherche DBL 07 § 4).
function H:relaySound(proc, name, x, y, z)
    for _, c in ipairs(self.clients) do
        if c ~= proc and c.connected and U.dist2(x, y, c.localPlayer._x, c.localPlayer._y) < 70 then
            self.net:post(proc, c, "sound2", { name = name, x = x, y = y, z = z })
        end
    end
end

-- ---------------------------------------------------------------- horloge
function H:run(seconds)
    local target = self.now + seconds * 1000
    while true do
        local best
        for _, p in ipairs(self.procs) do
            if p.connected and (not best or p.nextAt < best.nextAt) then best = p end
        end
        if not best or best.nextAt > target then self.now = target; break end
        self.now = best.nextAt
        best:tick()
        best.nextAt = best.nextAt + best.period
        -- à-coups (le jeu rame) : de temps en temps, une image beaucoup plus longue
        local hc = best.hitch
        if hc and self.now - (hc.last or 0) >= hc.every then hc.last = self.now; best.nextAt = best.nextAt + hc.len end
        self:health()
    end
end

function H:runUntil(pred, maxSec)
    local limit = self.now + maxSec * 1000
    while self.now < limit do
        self:run(0.05)
        if pred() then return true end
    end
    return false
end

-- Téléportation par un administrateur (le banc ne compte pas ce saut pour l'anti-triche de vitesse).
function H:teleport(proc, x, y, z)
    local lp = proc.localPlayer
    lp:setX(x); lp:setY(y); lp:setZ(z)
    if not proc.isSP and self.server then
        local sp = self.server.players[lp._id]
        if sp then sp._realx, sp._realy, sp._realz, sp._lastPosAt, sp._speedGraceUntil = x, y, floor(z), nil, self.now + 1500 end
    end
end

-- Une frappe : la touche enfoncée pendant une image (OnKeyStartPressed), relâchée à la suivante (OnKeyPressed).
function H:press(proc, key) proc.keys[key] = true; proc.taps[key] = true end
-- Touche gardée enfoncée (on = true) ou relâchée (on = false).
function H:hold(proc, key, on) proc.keys[key] = on and true or nil; proc.taps[key] = nil end

-- Contexte d'un échec : journaux des processus, derniers messages.
function H:context()
    local L = {}
    for _, p in ipairs(self.procs) do
        local lp = p.localPlayer
        if lp then
            table.insert(L, string.format("  %s : joueur %.2f,%.2f z=%.3f v=%.3f bFalling=%s état=%s KP_Canopy=%s bloqué=%s dos=%s",
                p.name, lp._x, lp._y, lp._z, lp._lfs, tostring(lp._bFalling), lp._state, tostring(lp._vars.KP_Canopy),
                tostring(lp._block), lp._worn["base:back"] and lp._worn["base:back"]._ft or "rien"))
        end
        for i = math.max(1, #p.logLines - 10), #p.logLines do table.insert(L, "    [" .. p.name .. "] " .. p.logLines[i]) end
    end
    for _, l in ipairs(self.net:tail(10)) do table.insert(L, "    " .. l) end
    return table.concat(L, "\n")
end

return H
