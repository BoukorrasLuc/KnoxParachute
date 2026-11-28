-- Les fichiers de media/lua/server tournent aussi chez chaque joueur en multijoueur : chez un joueur, ce
-- fichier s'arrête ici. Il tourne sur le serveur, et en solo (où le joueur est son propre serveur).
if isClient() then return end

-- Knox Parachute : le serveur.
--
-- Pourquoi un serveur ? En multijoueur, deux choses ne se décident PAS chez le joueur :
--   1. son inventaire : seul le serveur peut changer l'objet porté (plié → voile ouverte → à replier) et
--      le faire voir aux autres (KP.swapWorn, comme le jeu : ISClothingExtraAction:complete) ;
--   2. les dégâts de chute : c'est le serveur qui blesse ou tue (recherche 01 § 3.1). Il a sa propre copie
--      de chaque joueur, posée à l'étage ENTIER du joueur, et il lui applique la gravité du jeu : pendant
--      une descente de 7 s, sa vitesse de chute grimperait jusqu'à un niveau mortel. Le serveur remet donc
--      à zéro la chute de sa copie à chaque tic tant que la voile est ouverte (et 3 s après l'atterrissage).
-- Le reste (la descente, le pilotage, l'atterrissage) se décide chez le parachutiste, qui prévient le
-- serveur : « open », « pos » (5 fois par seconde), « land », « abort ». Le serveur vérifie, change l'objet,
-- et relaie l'état de la voile (« canopy ») aux joueurs proches, qui la dessinent.
-- En solo, le même code tourne sur la machine du joueur : les « messages » sont des appels directs
-- (KP_Net.lua) et il n'y a pas de copie à protéger.
-- Liste des messages : docs/plan.md, § 4.

require "KnoxParachute/KP_Core"
require "KnoxParachute/KP_Net"

local KP = KnoxParachute
KP.Server = KP.Server or {}
local Server = KP.Server
local Net = KP.Net

local OPEN_MIN_MS = 1500        -- au plus une ouverture toutes les 1,5 s par joueur
local POS_EVERY_MS = 120        -- « pos » : un message toutes les 120 ms en moyenne (le joueur en envoie toutes les 200 ms)...
local POS_BURST = 3             -- ... avec 3 d'avance permis (le réseau en rapproche parfois plusieurs)
local SILENCE_MS = 10000        -- une voile sans nouvelles depuis 10 s n'est plus montrée aux autres (voir onTick)
local MARGIN = 1.25             -- marge sur la descente la plus longue (Server.maxDescentMs)
local GRACE_MS = 3000           -- après l'atterrissage : chute de la copie encore remise à zéro 3 s
local REJOIN_GRACE_MS = 10000   -- ... et 10 s pour un joueur revenu en l'air (reposé au sol par son jeu)
local XY_SLACK = 6              -- cases d'écart permises entre la copie du serveur (en retard) et le message
local Z_ABOVE = 1.5             -- étages permis AU-DESSUS de la copie du serveur (elle est à l'étage entier, arrondi en dessous)
local Z_SLACK = 3               -- étages permis en dessous de la copie, plus ce que la chute a parcouru pendant son retard...
local LAG_S = 0.6               -- ... ce retard : position envoyée toutes les 200 ms + trajet + tic du serveur, large
local FALL_MAX = 20             -- vitesse de chute annoncée prise au plus à 20 étages/s (z = 31 : 17,6 à l'arrivée)
local STEP_MAX = 3.5            -- vitesse horizontale permise entre deux « pos » (cases/s), le pilotage en fait 2,5

-- Voiles en cours, par numéro de joueur : { n, x, y, z, s, openMs, lastMs, landed, holdUntil, tokens, tokMs }
Server.canopies = {}
Server.nextN = 0                -- numéro de voile (jamais réutilisé pendant la vie du serveur)
Server.stats = { open = 0, pos = 0, land = 0, refused = 0, ignored = 0, held = 0, resumed = 0, silenced = 0 }

local function now() return getTimestampMs() end

local function refuse(player, cmd, key, q, why)
    Server.stats.refused = Server.stats.refused + 1
    KP.toClients("res", { c = cmd, k = false, w = key, q = q }, player)
    KP.log(string.format("%s from %s refused: %s", cmd, KP.who(player), why))
end

local function ignore(player, cmd, why)
    Server.stats.ignored = Server.stats.ignored + 1
    KP.logEvery("ignore" .. cmd .. why, 3000, string.format("%s from %s ignored: %s", cmd, KP.who(player), why))
end

-- La copie du serveur ne doit pas « tomber » pendant la descente (voir l'en-tête). Même remise à zéro que
-- Dragon Bloodline (DBL_Server.lua, holdFall).
local function holdFall(p)
    if p and not p:isDead() then
        p:setFallTime(0)
        p:setLastFallSpeed(0)
        if p:isbFalling() then p:setbFalling(false) end
    end
end

-- La descente la plus longue possible, en millisecondes : du plus haut étage du jeu (KP.MAX_Z + 1
-- étages de vide) à la vitesse la plus lente, avec une marge. La plus lente : celle de l'option
-- « Vitesse de descente », ou KP.VC_MIN quand le jeu rame très fort (KP.capFor : images de 0,3 s et plus).
-- En 0.1.0, 120 s fixes : moins que 32 étages à 0,25 étage/s (128 s), la voile se fermait sur le serveur
-- pendant une descente lente (revue de la 0.1.0, § 11). Ici : 32 / 0,25 × 1,25 = 160 s.
function Server.maxDescentMs()
    local slowest = math.min(KP.descentSpeed(), KP.VC_MIN)
    return math.floor((KP.MAX_Z + 1) / slowest * 1000 * MARGIN)
end

-- Position annoncée plausible ? En multijoueur, la copie du serveur suit le joueur EN RETARD (la position
-- part toutes les 200 ms, puis le trajet, puis le tic du serveur) et à l'étage ENTIER, arrondi en dessous
-- (NetworkPlayerAI.setStatic / setMoving : (byte)fastfloor(getZ())). Pendant une chute, le joueur est donc
-- PLUS BAS que la copie, d'autant plus qu'il tombe vite : en 0.1.0, un écart de 3 étages au plus, dans les
-- deux sens, refusait l'ouverture à la touche après une longue chute libre (10 étages/s × 0,3 s de retard
-- = 3 étages, revue de la 0.1.0, § 3). Ce qui serait suspect, c'est d'être AU-DESSUS de la copie : on
-- garde là une marge serrée (l'arrondi), et en dessous une marge qui grandit avec la vitesse de chute
-- annoncée (f, bornée). En solo, c'est le même personnage : rien à vérifier.
function Server.plausible(player, x, y, z, f)
    if KP.mode() ~= "server" then return true end
    if KP.dist2(x, y, player:getX(), player:getY()) > XY_SLACK then return false end
    local sz = player:getZ()
    if z > sz + Z_ABOVE then return false end
    local fall = KP.clamp(Net.num(f) or 0, 0, FALL_MAX)
    if z < sz - (Z_SLACK + fall * LAG_S) then return false end
    return z >= -1 and z <= KP.MAX_Z + 1
end
local plausible = Server.plausible

-- Relaie l'état d'une voile aux joueurs proches (sauf le parachutiste, qui le connaît).
local function relay(player, c, extra)
    local args = { i = KP.netId(player), n = c.n, on = true, x = c.x, y = c.y, z = c.z, u = c.u, w = c.w,
                   a = c.a, b = c.b, g = c.g, v = c.v, s = c.s, rs = c.resume }
    for k, v in pairs(extra or {}) do args[k] = v end
    return KP.toNear("canopy", args, c.x, c.y, KP.NEAR, player)
end

-- ---------------------------------------------------------------- demandes des joueurs
local H = {}

-- Ouverture de la voile : { q, x, y, z, v, r = reprise après chargement }.
function H.open(player, args)
    local x, y, z = Net.num(args.x), Net.num(args.y), Net.num(args.z)
    local q = Net.num(args.q)
    if not (x and y and z and q) then return ignore(player, "open", "bad fields") end
    if player:isDead() or player:getVehicle() then return refuse(player, "open", "IGUI_KP_Refused", q, "dead or in a vehicle") end
    local id = KP.netId(player)
    local c = Server.canopies[id]
    if c and not c.landed then return ignore(player, "open", "already open") end
    -- (anti-rafale, en multijoueur seulement : en solo, il n'y a rien à protéger, et un deuxième parachute
    -- enfilé juste après le premier doit pouvoir s'ouvrir)
    if KP.mode() == "server" and c and now() - c.openMs < OPEN_MIN_MS then
        return refuse(player, "open", "IGUI_KP_Refused", q, "too soon")
    end
    if not plausible(player, x, y, z, args.f) then
        return refuse(player, "open", "IGUI_KP_Refused", q, string.format("position %.1f,%.1f,%.2f too far from %.1f,%.1f,%.2f",
            x, y, z, player:getX(), player:getY(), player:getZ()))
    end
    local back = KP.backType(player)
    local resume = args.r == true
    if back == KP.ITEM_PACKED then
        if not KP.swapWorn(player, KP.ITEM_PACKED, KP.ITEM_OPEN, true) then
            return refuse(player, "open", "IGUI_KP_Refused", q, "swap failed")
        end
    elseif not (back == KP.ITEM_OPEN and resume) then
        return refuse(player, "open", "IGUI_KP_NoParachute", q, "no packed parachute worn (" .. tostring(back) .. ")")
    end
    Server.nextN = Server.nextN + 1
    local t = now()
    c = { n = Server.nextN, q = q, x = x, y = y, z = z, s = 0, v = Net.num(args.v) or KP.VC, u = 0, w = 0,
          openMs = t, lastMs = t, landed = false, holdUntil = nil, tokens = POS_BURST, tokMs = t, resume = resume or nil }
    Server.canopies[id] = c
    Server.stats.open = Server.stats.open + 1
    local told = relay(player, c, { o = (not resume) or nil })
    KP.log(string.format("open #%d by %s at %.1f,%.1f z=%.2f%s: worn item %s, %d player(s) told",
        c.n, KP.who(player), x, y, z, resume and " (resume)" or "", tostring(KP.backType(player)), told))
end

-- Position pendant la descente : { q, s, x, y, z, u, w (vitesse), a, b (cap), g (étage du sol), v }.
function H.pos(player, args)
    local id = KP.netId(player)
    local c = Server.canopies[id]
    if not c then return ignore(player, "pos", "no open canopy") end
    local x, y, z, s = Net.num(args.x), Net.num(args.y), Net.num(args.z), Net.num(args.s)
    if not (x and y and z and s) then return ignore(player, "pos", "bad fields") end
    if Net.num(args.q) ~= c.q then return ignore(player, "pos", "other canopy") end
    if s <= c.s then return ignore(player, "pos", "stale") end
    local back = KP.backType(player)
    if c.landed then
        -- Voile fermée parce que le joueur ne donnait plus de nouvelles (son jeu figé, onTick) : s'il en
        -- redonne, pour la même voile, toujours portée ouverte, elle reprend (nouveau numéro : les autres
        -- joueurs, qui l'ont oubliée, la revoient). Revue de la 0.1.0, § 11.
        if not (c.silenced and back == KP.ITEM_OPEN) then return ignore(player, "pos", "no open canopy") end
        Server.nextN = Server.nextN + 1
        c.n, c.landed, c.silenced, c.holdUntil = Server.nextN, false, nil, nil
        c.tokens, c.tokMs = POS_BURST, now()            -- (lastMs garde l'heure du dernier « pos » : saut permis en conséquence)
        Server.stats.resumed = Server.stats.resumed + 1
        KP.log(string.format("canopy of %s back after a silence: #%d", KP.who(player), c.n))
    end
    -- La voile ouverte n'est plus sur le dos de la copie du serveur : retirée en l'air, ou remplacée par un
    -- autre parachute plié qu'on enfile. Plus de voile (son jeu la ferme aussi, KP_Client.lua) ; le parachute
    -- plié enfilé pourra s'ouvrir à son tour (« open » suivant). Revue de la 0.1.0, § 6.
    if back ~= KP.ITEM_OPEN then
        c.landed = true
        c.holdUntil = now() + GRACE_MS
        relay(player, c, { on = false })
        KP.log(string.format("canopy #%d of %s closed: open canopy no longer worn (%s)", c.n, KP.who(player), tostring(back)))
        return
    end
    -- seau de jetons : un jeton toutes les 120 ms, 3 d'avance
    local t = now()
    c.tokens = math.min(POS_BURST, c.tokens + (t - c.tokMs) / POS_EVERY_MS)
    c.tokMs = t
    if c.tokens < 1 then return ignore(player, "pos", "rate") end
    c.tokens = c.tokens - 1
    local dt = math.max(0.1, (t - c.lastMs) / 1000)
    if KP.dist2(c.x, c.y, x, y) > 1.5 + STEP_MAX * dt or not plausible(player, x, y, z, args.v) then
        return ignore(player, "pos", "jump")
    end
    if z > c.z + 0.5 then return ignore(player, "pos", "climbing") end      -- une voile ne remonte pas
    c.x, c.y, c.z, c.s, c.lastMs = x, y, z, s, t
    c.u, c.w = Net.num(args.u) or 0, Net.num(args.w) or 0
    c.a, c.b = Net.num(args.a), Net.num(args.b)
    c.g, c.v = Net.num(args.g), Net.num(args.v) or c.v
    Server.stats.pos = Server.stats.pos + 1
    relay(player, c)
end

-- Atterrissage : { q, x, y, z, r = reposé au sol après une reconnexion }. La voile ouverte devient
-- « à replier » (dans l'inventaire, plus portée).
function H.land(player, args)
    local id = KP.netId(player)
    local c = Server.canopies[id]
    local back = KP.backType(player)
    if not (c and not c.landed) and back ~= KP.ITEM_OPEN then return ignore(player, "land", "nothing to land") end
    local x, y, z = Net.num(args.x), Net.num(args.y), Net.num(args.z)
    if not (x and y and z) or not plausible(player, x, y, z) then
        x, y, z = player:getX(), player:getY(), player:getZ()
    end
    local swapped = false
    if back == KP.ITEM_OPEN then
        swapped = KP.swapWorn(player, KP.ITEM_OPEN, KP.ITEM_USED, false) ~= nil
    end
    local t = now()
    if not c then
        Server.nextN = Server.nextN + 1
        c = { n = Server.nextN, q = Net.num(args.q) or 0, s = 0, openMs = t }
        Server.canopies[id] = c
    end
    c.x, c.y, c.z, c.lastMs = x, y, z, t
    c.landed, c.silenced = true, nil
    c.holdUntil = t + (args.r == true and REJOIN_GRACE_MS or GRACE_MS)
    Server.stats.land = Server.stats.land + 1
    local told = relay(player, c, { on = false, l = true })
    KP.log(string.format("land #%d by %s at %.1f,%.1f z=%.2f%s: %s, %d player(s) told", c.n, KP.who(player), x, y, z,
        args.r == true and " (rejoin)" or "", swapped and "parachute -> to repack" or ("worn item " .. tostring(back)), told))
end

-- Voile fermée sans atterrissage (mort en l'air, ouverture annulée) : rien à changer dans l'inventaire.
function H.abort(player, args)
    local id = KP.netId(player)
    local c = Server.canopies[id]
    if not c or (c.landed and not c.silenced) then return ignore(player, "abort", "no open canopy") end
    c.landed, c.silenced = true, nil
    c.holdUntil = now() + GRACE_MS
    relay(player, c, { on = false })
    KP.log(string.format("abort #%d by %s: %s", c.n, KP.who(player), tostring(args.why)))
end

-- Point d'entrée de toutes les demandes (multijoueur : OnClientCommand ; solo : appel direct, KP_Net.lua).
function Server.handle(cmd, player, args)
    if player == nil or type(cmd) ~= "string" then return end
    local h = H[cmd]
    if not h then
        KP.logEvery("unknown" .. cmd, 10000, "server: unknown command " .. cmd)
        return
    end
    if args ~= nil and type(args) ~= "table" then return end
    local ok, err = pcall(h, player, args or {})
    if not ok then KP.log("server: error in " .. cmd .. ": " .. tostring(err)) end
end

-- ---------------------------------------------------------------- à chaque tic (serveur seulement)
local lastStats = 0

function Server.onTick()
    local t = now()
    local ids = {}
    for id in pairs(Server.canopies) do table.insert(ids, id) end
    for _, id in ipairs(ids) do
        local c = Server.canopies[id]
        local p = KP.playerByNetId(id)
        if not p or p:isDead() then
            Server.canopies[id] = nil
            if not c.landed then
                KP.toNear("canopy", { i = id, n = c.n, on = false, x = c.x, y = c.y, z = c.z }, c.x, c.y, KP.NEAR, nil)
            end
            KP.log(string.format("canopy #%d of player #%s forgotten: %s", c.n, tostring(id), p and "dead" or "gone"))
        elseif c.landed then
            if t < c.holdUntil then holdFall(p); Server.stats.held = Server.stats.held + 1
            else Server.canopies[id] = nil end
        else
            holdFall(p)
            Server.stats.held = Server.stats.held + 1
            local maxMs = Server.maxDescentMs()
            if t - c.openMs > maxMs then
                -- plus longue que la plus longue descente possible : fermée pour de bon
                c.landed = true
                c.holdUntil = t + GRACE_MS
                relay(p, c, { on = false })
                KP.log(string.format("canopy #%d of %s closed: open for %d ms (longest descent %d ms)", c.n, KP.who(p), t - c.openMs, maxMs))
            elseif t - c.lastMs > SILENCE_MS then
                -- Pas de nouvelles depuis 10 s (son jeu figé, un chargement) : la voile n'est plus montrée aux
                -- autres, mais le joueur est peut-être encore en l'air. Sa copie reste protégée jusqu'à la fin
                -- de la plus longue descente possible, et la voile reprend à son prochain « pos » (H.pos).
                -- En 0.1.0, la protection s'arrêtait 3 s plus tard : dégâts au sol si le jeu repartait.
                c.landed = true
                c.silenced = true
                c.holdUntil = c.openMs + maxMs
                Server.stats.silenced = Server.stats.silenced + 1
                relay(p, c, { on = false })
                KP.log(string.format("canopy #%d of %s hidden: no news for %d ms (fall still held)", c.n, KP.who(p), t - c.lastMs))
            end
        end
    end
    if getDebug() and t - lastStats > 10000 and Server.stats.open > 0 then
        lastStats = t
        local st = Server.stats
        KP.log(string.format("server stats: open %d, pos %d, land %d, refused %d, ignored %d, fall resets %d",
            st.open, st.pos, st.land, st.refused, st.ignored, st.held))
    end
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= KP.NET then return end
    Server.handle(command, player, args)
end)

-- Sur un serveur : à chaque tic (10 par seconde). En solo, il n'y a pas de copie à protéger.
if KP.mode() == "server" then
    Events.OnTick.Add(Server.onTick)
end
