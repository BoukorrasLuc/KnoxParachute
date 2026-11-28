-- (Copié du banc multijoueur de Dragon Bloodline, tests/mp/, même auteur ; inchangé sauf cette ligne et la
-- coupure des commandes d'un joueur, Net.cut, ajoutée pour Knox Parachute 0.1.1.)
-- Faux réseau du banc multijoueur (règles : docs/recherche/05_mp_reseau.md, R1 §2).
--
-- Chaque processus a une boîte de réception. Un paquet part avec un délai (latence + gigue au hasard) et n'est
-- traité qu'au tic suivant du destinataire après son arrivée (le serveur à 10 Hz, un client à ~30 Hz). Les
-- paquets arrivés pendant le même tic sont mélangés (fiable mais non ordonné, R1 §2.3).
--
-- Commandes Lua :
--   client → serveur : sendClientCommand(joueur, module, cmd, args) → OnClientCommand(module, cmd, joueur du
--                      serveur, args) ; 300 paquets par seconde au plus par client, le reste jeté sans erreur ;
--   serveur → client : sendServerCommand(joueur, module, cmd, args) ou (module, cmd, args) à tous (y compris
--                      celui qui a envoyé la commande d'origine) → OnServerCommand(module, cmd, args).
--   args copiés (U.netCopy) : table vide → nil, fonctions et objets du jeu retirés, aucune table partagée.
-- Autres paquets (posés par process.lua) : position et état des joueurs, variables synchronisées, blessures,
-- feux, zombies, sons relayés, noclip remis par le serveur, ModData.
local U = require("util")

local Net = {}
Net.__index = Net

function Net.new(H, opts)
    opts = opts or {}
    local self = setmetatable({}, Net)
    self.H = H
    self.latency = opts.latency or 40          -- ms
    self.jitter = opts.jitter or 40            -- ms ajoutés au hasard (0..jitter)
    self.shuffle = opts.shuffle ~= false
    self.maxPerSec = opts.maxPerSec or 300     -- ServerOptions.MaxPacketsPerSecond (défaut)
    self.rng = U.rng((opts.seed or 1) * 7 + 3)
    self.seq = 0
    self.log = {}                              -- commandes Lua (les deux sens)
    self.packets = {}                          -- compte des autres paquets par type
    self.rateDropped = 0
    return self
end

local function nowMs(self) return self.H.now end

-- Pose un paquet dans la boîte du destinataire.
function Net:post(from, to, kind, payload, entry)
    if not to or not to.connected then
        if entry then entry.status = "perdu (destinataire déconnecté)" end
        return
    end
    self.seq = self.seq + 1
    local at = nowMs(self) + self.latency + self.rng.float() * self.jitter
    table.insert(to.inbox, { at = at, seq = self.seq, kind = kind, from = from, payload = payload, entry = entry })
    if not entry then self.packets[kind] = (self.packets[kind] or 0) + 1 end
end

-- Paquets arrivés pour ce processus (retirés de sa boîte), mélangés si l'ordre n'est pas garanti.
function Net:due(proc)
    local now = nowMs(self)
    local due, rest = {}, {}
    for _, m in ipairs(proc.inbox) do
        if m.at <= now then table.insert(due, m) else table.insert(rest, m) end
    end
    proc.inbox = rest
    table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.seq < b.seq end)
    if self.shuffle and #due > 1 then self.rng.shuffle(due) end
    return due
end

-- Retire les paquets envoyés par un processus (déconnexion : ce qui n'est pas parti est perdu).
function Net:dropFrom(fromProc)
    for _, p in ipairs(self.H.procs) do
        local keep = {}
        for _, m in ipairs(p.inbox) do
            if m.from == fromProc then
                if m.entry then m.entry.status = "perdu (expéditeur déconnecté)" end
            else
                table.insert(keep, m)
            end
        end
        p.inbox = keep
    end
end

-- ---------------------------------------------------------------- commandes Lua
local function newEntry(self, dir, from, to, module, cmd)
    local e = { t = nowMs(self), dir = dir, from = from.name, to = to and to.name or "?", module = module,
                cmd = cmd, status = "en route" }
    table.insert(self.log, e)
    return e
end

-- Client → serveur. player : joueur local de ce client (déjà vérifié par l'appelant).
function Net:clientCommand(fromProc, player, module, cmd, args)
    local server = self.H.server
    local e = newEntry(self, "C>S", fromProc, server, module, cmd)
    local copy, dropped, bytes = U.netCopy(args)
    e.args, e.dropped, e.bytes = copy, dropped, bytes + 2 + #tostring(module) + 2 + #tostring(cmd) + 5
    -- coupure voulue par un scénario : { from = nom du processus, cmd = commande, untilT = heure de fin }
    local cut = self.cut
    if cut and cut.from == fromProc.name and cut.cmd == cmd and nowMs(self) < cut.untilT then
        e.status = "perdu (coupure du banc)"
        return
    end
    -- limite de paquets par seconde côté client (PacketsCache.isLimitExceeded, R1 §2.3)
    local times = fromProc.ccTimes
    local now = nowMs(self)
    while #times > 0 and times[1] <= now - 1000 do table.remove(times, 1) end
    if #times >= self.maxPerSec then
        e.status = "jeté (plus de " .. self.maxPerSec .. " paquets par seconde)"
        self.rateDropped = self.rateDropped + 1
        fromProc.rateDropped = (fromProc.rateDropped or 0) + 1
        return
    end
    table.insert(times, now)
    self:post(fromProc, server, "ccmd", { id = player._id, module = module, cmd = cmd, args = copy }, e)
end

-- Serveur → un client (targetProc) ou tous (targetProc nil).
function Net:serverCommand(serverProc, targetProc, module, cmd, args)
    local targets = {}
    if targetProc then
        targets[1] = targetProc
    else
        for _, p in ipairs(self.H.clients) do if p.connected then table.insert(targets, p) end end
    end
    for _, to in ipairs(targets) do
        local e = newEntry(self, "S>C", serverProc, to, module, cmd)
        local copy, dropped, bytes = U.netCopy(args)   -- une copie neuve par destinataire
        e.args, e.dropped, e.bytes = copy, dropped, bytes + 2 + #tostring(module) + 2 + #tostring(cmd) + 5
        self:post(serverProc, to, "scmd", { module = module, cmd = cmd, args = copy }, e)
    end
end

-- Entrées du journal qui correspondent au filtre { dir, from, to, cmd, module, since, status }.
function Net:find(f)
    local out = {}
    for _, e in ipairs(self.log) do
        if (not f.dir or e.dir == f.dir) and (not f.from or e.from == f.from) and (not f.to or e.to == f.to)
            and (not f.cmd or e.cmd == f.cmd) and (not f.module or e.module == f.module)
            and (not f.since or e.t >= f.since) and (not f.delivered or e.status == "livré")
            and (not f.where or f.where(e)) then
            table.insert(out, e)
        end
    end
    return out
end

-- Résumé : commandes par sens et par nom, avec le nombre et la taille moyenne.
function Net:summary(since)
    local by = {}
    for _, e in ipairs(self.log) do
        if not since or e.t >= since then
            local k = e.dir .. " " .. tostring(e.cmd)
            local s = by[k] or { n = 0, bytes = 0 }
            s.n = s.n + 1
            s.bytes = s.bytes + (e.bytes or 0)
            by[k] = s
        end
    end
    local keys = {}
    for k in pairs(by) do table.insert(keys, k) end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
        table.insert(parts, string.format("%s ×%d (%d o)", k, by[k].n, math.floor(by[k].bytes / by[k].n + 0.5)))
    end
    return table.concat(parts, ", ")
end

function Net:tail(n)
    local out = {}
    for i = math.max(1, #self.log - n + 1), #self.log do
        local e = self.log[i]
        table.insert(out, string.format("%8.2f s %s %s→%s %s.%s %s [%s]", e.t / 1000, e.dir, e.from, e.to,
            tostring(e.module), tostring(e.cmd), U.dump(e.args, 2, 8), e.status))
    end
    return out
end

return Net
