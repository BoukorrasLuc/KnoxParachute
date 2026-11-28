-- Scénarios MULTIJOUEUR du banc de Knox Parachute (lancés par tests/sim_mp.lua) : un serveur et deux
-- joueurs, chacun dans son propre environnement Lua, reliés par le faux réseau (net.lua). A saute du toit
-- du parking ; B regarde depuis la rue. Les étapes s'enchaînent sur la même partie.
local U = require("util")
local Game = require("game")
local Harness = require("harness")

local floor = math.floor
local BACK = "base:back"
local PACKED, OPEN, USED = "KnoxParachute.Parachute", "KnoxParachute.ParachuteDeployed", "KnoxParachute.ParachuteUsed"
local ROOF = { x = 12617.5, y = 1975.5, z = 9 }
local EDGE = { x = 12611.5, y = 1975.5 }
local KEY_K = 37

local function back(p) local it = p._worn[BACK]; return it and it._ft or nil end
local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end
local function count(list, f) local n = 0; for _, x in ipairs(list) do if f(x) then n = n + 1 end end return n end

-- Toutes les étapes ; renvoie true si tout passe (sinon une erreur d'échec du banc).
return function(o)
    local H = Harness.new({ modRoot = o.root, seed = o.seed or 1, latency = o.latency, jitter = o.jitter,
                            verbose = o.verbose, patches = o.patches })
    local step = function(id, title) print("(" .. id .. ") " .. title) end
    local ok = function(id, msg) print("-> (" .. id .. ") OK" .. (msg and (" " .. msg) or "")) end

    -- ------------------------------------------------------------ 0. chargement
    step("0", "chargement : serveur (shared + server), joueurs (shared + client + server qui sort tout de suite)")
    local S = H:startServer()
    local A, la = H:connect("A", { id = 1, user = "alice", x = ROOF.x, y = ROOF.y, z = ROOF.z, worn = { [BACK] = PACKED } })
    local B, lb = H:connect("B", { id = 2, user = "bob", x = 12600.5, y = 1985.5, z = 0 })
    H:run(1)
    for k in pairs(H.syntaxProblems) do H:fail("syntaxe Kahlua : " .. k) end
    for _, f in ipairs(S.files) do H:check(not f:match("^client/"), "le serveur a chargé un fichier de client/ : " .. f) end
    for k in pairs(S.requireMissing) do H:fail("le serveur demande un fichier absent chez lui : " .. k) end
    H:check(S.env.KnoxParachute.Server ~= nil, "le serveur n'a pas chargé KP_Server.lua")
    H:check(A.env.KnoxParachute.Server == nil, "KP_Server.lua ne s'arrête pas chez un joueur (if isClient() then return end)")
    ok("0")

    -- sondes : ce que B voit de A à chaque image, la chute de la copie de A sur le serveur
    local seen = {}
    local watching = false
    table.insert(H.frameProbes, function(p, frame)
        if p ~= B or not watching then return end
        local ra = B.players[1]
        local canopyNear = false
        for _, c in ipairs(frame.calls3D) do
            -- la voile est dessinée là où B voit A (sa copie), à ses pieds
            if c.ft:match("^KnoxParachute%.KP_Canopy_") and ra and U.dist2(c.x, c.y, ra._x, ra._y) < 0.3 and math.abs(c.z - ra._z) < 0.05 then
                canopyNear = true
            end
        end
        table.insert(seen, { t = H.now, inWorld = ra and ra._inWorld, z = ra and ra._z, x = ra and ra._x, y = ra and ra._y,
                             az = la._z, ax = la._x, ay = la._y, canopyVar = ra and ra._vars.KP_Canopy == true,
                             drawn = canopyNear or #frame.draws2D > 0, aOpen = la._vars.KP_Canopy == true })
    end)
    local serverMax = 0
    local canTicks = {}
    -- tolérances : l'information met du temps à venir (A → serveur → B, et le tic du serveur) ; au réglage
    -- par défaut (40 + 40 ms), ±0,35 étage et ±1,5 case ; plus de latence = plus d'écart permis.
    local extra = math.max(0, 2 * ((o.latency or 40) + (o.jitter or 40)) - 160) / 1000
    local zTol, xyTol = 0.35 + 1.3 * extra, 1.5 + 2.5 * extra
    table.insert(H.serverProbes, function(p)
        -- (avant que le serveur reçoive « open », la copie tombe comme dans le jeu : 0,08 étage/s par tic)
        -- (le tic où « open » arrive compte encore la chute d'avant : il est sauté)
        local sa = p.players[1]
        local can = p.env.KnoxParachute.Server.canopies[1]
        if sa and watching and can and not can.landed then
            canTicks[can.n] = (canTicks[can.n] or 0) + 1
            if canTicks[can.n] > 1 and (sa._maxTick or 0) > serverMax then serverMax = sa._maxTick end
        end
    end)

    -- ------------------------------------------------------------ a. ouverture
    step("a", "A saute du toit : ouverture automatique ; le serveur change l'objet porté, chez A et chez B")
    la._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    watching = true
    H:check(H:runUntil(function() return la._vars.KP_Canopy == true end, 4), "A : la voile ne s'ouvre pas", H:context())
    H:check(H:runUntil(function()
        local sa = S.players[1]
        local rb = B.players[1]
        return back(sa) == OPEN and back(la) == OPEN and rb and back(rb) == OPEN
    end, 2), "objet porté pas changé partout : serveur " .. tostring(back(S.players[1])) .. ", A " .. tostring(back(la))
        .. ", copie de A chez B " .. tostring(B.players[1] and back(B.players[1])), H:context())
    H:check(#H.net:find({ dir = "C>S", from = "A", cmd = "open", delivered = true }) == 1, "« open » pas reçu une fois par le serveur")
    ok("a")

    -- ------------------------------------------------------------ b. descente vue par B
    step("b", "descente (A glisse vers l'ouest, hors des cases du parking) : B voit A en l'air, à la bonne hauteur, avec la voile")
    H:run(0.8)
    H:hold(A, Game.KEYMAP.Forward, true)
    H:hold(A, Game.KEYMAP.Left, true)                  -- avant + gauche = ouest : loin du parking
    local landed = H:runUntil(function() return la._vars.KP_Canopy == false end, 15)
    H:hold(A, Game.KEYMAP.Forward, false)
    H:hold(A, Game.KEYMAP.Left, false)
    H:check(landed, "A ne s'est pas posé", H:context())
    local frames, inWorld, zok, drawn, pose, maxDz = 0, 0, 0, 0, 0, 0
    local firstOpen
    local dzs = {}
    for _, f in ipairs(seen) do
        if f.aOpen then firstOpen = firstOpen or f.t end
        if firstOpen and f.aOpen and f.t > firstOpen + 600 and f.az > 0.3 then
            frames = frames + 1
            if f.inWorld then inWorld = inWorld + 1 end
            local dz = math.abs((f.z or -9) - f.az)
            if dz > maxDz then maxDz = dz end
            table.insert(dzs, dz)
            if f.inWorld and dz < zTol and U.dist2(f.x, f.y, f.ax, f.ay) < xyTol then zok = zok + 1 end
            if f.drawn then drawn = drawn + 1 end
            if f.canopyVar then pose = pose + 1 end
        end
    end
    H:check(frames > 100, "trop peu d'images de B pendant la descente (" .. frames .. ")")
    table.sort(dzs)
    local medDz = dzs[floor(#dzs / 2) + 1] or 0
    H:check(la._x < 12608, string.format("A n'a pas quitté les cases du parking (x = %.1f) : test des cases créées inutile", la._x))
    H:check(inWorld / frames >= 0.97, string.format("chez B, A retiré du monde sur %d images / %d (case manquante)", frames - inWorld, frames))
    H:check(zok / frames >= 0.95, string.format("chez B, A à la bonne place (±%.2f étage, ±%.1f case) sur %d images / %d seulement (écart de hauteur max %.2f)", zTol, xyTol, zok, frames, maxDz))
    H:check(drawn / frames >= 0.95, string.format("chez B, voile dessinée sur %d images / %d", drawn, frames))
    H:check(pose / frames >= 0.95, string.format("chez B, pose KP_Canopy sur la copie de A sur %d images / %d", pose, frames))
    H:check(B.stats.created > 0, "B n'a créé aucune case en l'air")
    ok("b", string.format("(%d images : dans le monde %d%%, bien placé %d%%, voile %d%%, écart de hauteur médian %.2f, max %.2f étage, %d cases créées chez B)",
        frames, floor(100 * inWorld / frames), floor(100 * zok / frames), floor(100 * drawn / frames), medDz, maxDz, B.stats.created))

    -- ------------------------------------------------------------ c. atterrissage
    step("c", "atterrissage : aucun dégât de chute sur le serveur ; voile « à replier » partout ; pose retirée chez B")
    H:run(4)
    local sa = S.players[1]
    H:check(#H.fallDamage == 0, "dégâts de chute : " .. U.dump(H.fallDamage))
    H:check(#sa._damage == 0, "dégâts de chute sur la copie du serveur")
    H:check(serverMax < 0.2, string.format("vitesse de chute de la copie du serveur montée à %.2f (remise à zéro absente)", serverMax))
    for _, e in ipairs(H.stateExits) do H:check(e.impact < Game.FALL, "impact envoyé au serveur à la sortie de la chute : " .. e.impact) end
    H:check(back(sa) == nil and has(Game.invTypes(sa), USED), "serveur : objets de A " .. U.dump(Game.invTypes(sa)) .. ", dos " .. tostring(back(sa)))
    H:check(back(la) == nil and has(Game.invTypes(la), USED), "A : objets " .. U.dump(Game.invTypes(la)) .. ", dos " .. tostring(back(la)))
    H:check(back(B.players[1]) == nil, "chez B, A porte encore " .. tostring(back(B.players[1])))
    H:check(B.players[1]._vars.KP_Canopy == false, "chez B, pose KP_Canopy pas retirée sur la copie de A")
    H:check(not la._block and la._vars.KP_Canopy == false, "A : pose ou blocage pas retirés")
    H:check(Game.loopsPlaying(A, "KP_Wind") == 0 and Game.loopsPlaying(B, "KP_Wind") == 0, "le vent joue encore")
    H:check(A.stats.invClient == 0 and B.stats.invClient == 0, "inventaire changé sur un client")
    ok("c", string.format("(chute max de la copie du serveur %.2f étage/s)", serverMax))

    -- ------------------------------------------------------------ d. sons
    step("d", "sons : chaque joueur joue lui-même ouverture, vent, atterrissage, une seule fois (rien de relayé)")
    local function n(proc, name, how) return count(proc.sounds, function(s) return s.name == name and (not how or s.how == how) end) end
    H:check(n(A, "KP_Open") == 1 and n(B, "KP_Open") == 1, string.format("ouverture : A %d, B %d", n(A, "KP_Open"), n(B, "KP_Open")))
    H:check(n(A, "KP_Land") == 1 and n(B, "KP_Land") == 1, string.format("atterrissage : A %d, B %d", n(A, "KP_Land"), n(B, "KP_Land")))
    H:check(n(B, "KP_Wind") >= 1, "B n'entend pas le vent de A")
    H:check(n(B, nil, "relayé") == 0 and n(A, nil, "relayé") == 0, "sons relayés par le jeu (entendus deux fois)")
    H:check(n(A, nil, "playSound") == 0 and n(B, nil, "playSound") == 0, "playSound en multijoueur (relayé aux voisins)")
    ok("d")

    -- ------------------------------------------------------------ e. messages forgés
    step("e", "messages forgés ou absurdes : refusés ou ignorés, sans erreur du serveur")
    local KS = S.env.KnoxParachute.Server
    local before = { open = KS.stats.open, land = KS.stats.land, pos = KS.stats.pos }
    local function forge(proc, cmd, args)
        local lp = proc.localPlayer
        H.net:clientCommand(proc, lp, "KnoxParachute", cmd, args)
    end
    forge(B, "open", { q = 1, x = lb._x, y = lb._y, z = lb._z })           -- B n'a pas de parachute
    forge(B, "land", { q = 1, x = lb._x, y = lb._y, z = 0 })
    forge(B, "pos", { q = 1, s = 1, x = lb._x, y = lb._y, z = 3 })
    forge(B, "abort", { q = 1 })
    forge(B, "open", { q = "x", x = 0 / 0, y = {}, z = "9" })
    forge(B, "hack", { a = 1 })
    forge(A, "pos", { q = 1, s = 99, x = la._x + 40, y = la._y, z = 5 })   -- A au sol, sans voile
    H:run(1)
    H:check(KS.stats.open == before.open and KS.stats.land == before.land and KS.stats.pos == before.pos,
        "message forgé accepté : " .. U.dump(KS.stats))
    H:check(back(S.players[2]) == nil and #Game.invTypes(S.players[2]) == 0, "B a reçu un objet")
    H:check(count(B.halos, function(h) return h.text == "IGUI_KP_NoParachute" end) == 0, "réponse inattendue chez B")
    H:check(#H.net:find({ dir = "S>C", to = "A", cmd = "canopy", where = function(e) return e.t > H.now - 1100 end }) == 0,
        "une voile forgée a été relayée à A")
    -- A replie son parachute (sur le serveur, comme le ferait la recette) et resaute : saut forgé et rafale
    local sa2 = S.players[1]
    for i, it in ipairs(sa2._inv._items) do if it._ft == USED then table.remove(sa2._inv._items, i); break end end
    local np = H:newItem(S, PACKED)
    table.insert(sa2._inv._items, np)
    sa2:setWornItem(BACK, np)
    H.net:post(S, A, "invadd", { iid = np._id, ft = PACKED })
    for i, it in ipairs(la._inv._items) do if it._ft == USED then table.remove(la._inv._items, i); break end end
    H:run(0.5)
    H:check(back(la) == PACKED, "A n'a pas récupéré son parachute plié")
    H:teleport(A, ROOF.x, ROOF.y, ROOF.z)
    H:run(0.6)
    la._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return la._vars.KP_Canopy == true end, 4), "A : deuxième ouverture absente", H:context())
    H:run(0.8)
    local KC = A.env.KnoxParachute.Client
    local c = KC.c
    local beforePos = KS.stats.pos
    local cx = S.env.KnoxParachute.Server.canopies[1].x
    forge(A, "pos", { q = c.q, s = c.s + 50, x = la._x + 50, y = la._y, z = la._z })     -- saut de 50 cases
    for k = 1, 20 do forge(A, "pos", { q = c.q, s = c.s + 100 + k, x = la._x, y = la._y, z = la._z }) end   -- rafale
    forge(B, "land", { q = c.q, x = la._x, y = la._y, z = 0 })                            -- B voudrait faire atterrir A
    H:run(0.3)
    local canA = S.env.KnoxParachute.Server.canopies[1]
    H:check(canA and not canA.landed, "la voile de A a été fermée par un message de B")
    H:check(math.abs(canA.x - la._x) < 5, "saut de 50 cases accepté")
    H:check(KS.stats.pos - beforePos < 10, string.format("rafale acceptée : %d « pos » en 0,3 s", KS.stats.pos - beforePos))
    for _, e in ipairs(S.errors) do H:fail("erreur du serveur : " .. e.msg) end
    ok("e", string.format("(refusés %d, ignorés %d)", KS.stats.refused, KS.stats.ignored))

    -- ------------------------------------------------------------ f. mort en l'air
    step("f", "A meurt en l'air : la voile se ferme chez A, sur le serveur et chez B")
    la._dead = true
    A:fire("OnPlayerDeath", la)
    sa2._dead = true                                                 -- le serveur voit aussi la mort
    H:run(1.5)
    H:check(la._vars.KP_Canopy == false, "A : pose pas retirée")
    H:check(S.env.KnoxParachute.Server.canopies[1] == nil, "le serveur garde la voile d'un mort")
    H:check(B.env.KnoxParachute.View.remote[1] == nil and B.players[1]._vars.KP_Canopy == false, "B voit encore la voile de A")
    ok("f")

    -- ------------------------------------------------------------ g. reconnexion en l'air
    step("g", "A2 (nouvelle partie de alice) saute, se déconnecte en l'air, revient : reposé au sol, sans dégâts")
    H:disconnect(A)
    local A2, la2 = H:connect("A2", { id = 3, user = "alice", x = ROOF.x, y = ROOF.y, z = ROOF.z, worn = { [BACK] = PACKED } })
    H:run(0.5)
    la2._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return la2._vars.KP_Canopy == true and la2._z < 6 end, 6), "A2 : pas d'ouverture", H:context())
    local x, y, z = la2._x, la2._y, la2._z
    local sz = S.players[3]._realz                                   -- le serveur sauvegarde sa copie (étage entier)
    H:disconnect(A2)
    H:run(1)
    H:check(B.env.KnoxParachute.View.remote[3] == nil or H:runUntil(function() return B.env.KnoxParachute.View.remote[3] == nil end, 4),
        "B voit encore la voile d'un joueur parti")
    local damageBefore = #H.fallDamage
    local A3, la3 = H:connect("A3", { id = 4, user = "alice", x = x, y = y, z = sz, worn = { [BACK] = OPEN } })
    H:run(3)
    H:check(la3._z < 0.01, string.format("A3 pas reposé au sol (z = %.2f)", la3._z))
    H:check(la3._fallingEntered == nil, "A3 est tombé (état « falling »)")
    H:run(10)
    H:check(#H.fallDamage == damageBefore and #S.players[4]._damage == 0, "dégâts de chute après la reconnexion : " .. U.dump(H.fallDamage))
    H:check(back(S.players[4]) == nil and has(Game.invTypes(S.players[4]), USED), "serveur : la voile n'est pas devenue « à replier »")
    H:check(back(la3) == nil and has(Game.invTypes(la3), USED), "A3 : la voile n'est pas devenue « à replier »")
    ok("g", string.format("(revenu à l'étage %d, reposé au sol)", sz))

    -- ------------------------------------------------------------ bilan
    for _, v in ipairs(H.violations) do H:fail("appel interdit ou anti-triche : " .. v.proc .. " : " .. v.msg) end
    print("   | messages : " .. H.net:summary())
    return true
end
