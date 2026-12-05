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
local TOWER = { x = 12563.5, y = 1948.5, z = 26 }        -- toit-terrasse de la tour (world.lua)
local TOWER_EDGE = { x = 12563.5, y = 1943.5 }            -- au nord, dans le vide
local KEY_K = 37
-- cases qui peuvent éclairer une voile : un vrai sol DEHORS (une pièce vue de dehors est noire en jeu : test
-- en jeu de la 0.1.1 ; une case d'air n'a pas de sol, une case créée vide pas de lumière : revue 0.1.0 § 5)
local OUTSIDE = { ground = true, water = true, roof = true }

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
        local canopyNear, lit = false, nil
        for _, c in ipairs(frame.calls3D) do
            -- la voile est dessinée là où B voit A (sa copie), à ses pieds
            if c.ft:match("^KnoxParachute%.KP_Canopy_") and ra and U.dist2(c.x, c.y, ra._x, ra._y) < 0.3 and math.abs(c.z - ra._z) < 0.05 then
                canopyNear = true
                lit = c.sqKind                               -- la case qui l'éclaire
            end
        end
        -- chez A, A est dessiné si sa case courante est à son étage (FBORenderCell.renderPlayer → IsoGridSquare.IsOnScreen,
        -- calculé à l'étage de la case ; test en jeu de la 0.1.3) ; chez B, si sa copie est dans le monde (inWorld)
        local asq = la:getCurrentSquare()
        -- 0.1.10 : chez B aussi, la copie de A n'est dessinée que si sa case est à son étage (suspentes vides à l'essai
        -- local du 05/12/2026 : sa case était restée celle du toit)
        local rsq = ra and ra:getCurrentSquare()
        table.insert(seen, { t = H.now, inWorld = ra and ra._inWorld, z = ra and ra._z, x = ra and ra._x, y = ra and ra._y,
                             aGap = asq and (la._z - asq._z) or 99,
                             bGap = (rsq and ra) and math.abs(ra._z - rsq._z) or 99, frozen = ra and ra._frozen,
                             az = la._z, ax = la._x, ay = la._y, canopyVar = ra and ra._vars.KP_Canopy == true,
                             drawn = canopyNear or #frame.draws2D > 0, aOpen = la._vars.KP_Canopy == true, lit = lit,
                             grip = ra and ra._vars.KP_CanopyGrip })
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
    local frames, inWorld, zok, drawn, pose, maxDz, darkLit, lit3D, gripOk = 0, 0, 0, 0, 0, 0, 0, 0, 0
    local body, frozenFrames = 0, 0
    local firstOpen
    local dzs = {}
    local aHidden, aMaxGap = 0, 0
    for _, f in ipairs(seen) do
        if f.aOpen then firstOpen = firstOpen or f.t end
        if firstOpen and f.aOpen and f.t > firstOpen + 50 then
            if f.aGap > aMaxGap then aMaxGap = f.aGap end
            if f.aGap >= 1 then aHidden = aHidden + 1 end
        end
        if firstOpen and f.aOpen and f.t > firstOpen + 600 and f.az > 0.3 then
            frames = frames + 1
            if f.inWorld then inWorld = inWorld + 1 end
            local dz = math.abs((f.z or -9) - f.az)
            if dz > maxDz then maxDz = dz end
            table.insert(dzs, dz)
            if f.inWorld and dz < zTol and U.dist2(f.x, f.y, f.ax, f.ay) < xyTol then zok = zok + 1 end
            if f.drawn then drawn = drawn + 1 end
            if f.inWorld and f.bGap < 1 then body = body + 1 end
            if f.frozen then frozenFrames = frozenFrames + 1 end
            if f.canopyVar then
                pose = pose + 1
                -- image fixe de la pose (KP_CanopyGrip dans le haut immobile du développé, 0,50 à 0,60) : sans elle,
                -- le jeu de B jouerait le développé en boucle sur la copie de A
                if type(f.grip) == "number" and f.grip >= 0.5 and f.grip <= 0.6 then gripOk = gripOk + 1 end
            end
            if f.lit then
                lit3D = lit3D + 1
                if not OUTSIDE[f.lit] then darkLit = darkLit + 1 end
            end
        end
    end
    H:check(frames > 100, "trop peu d'images de B pendant la descente (" .. frames .. ")")
    table.sort(dzs)
    local medDz = dzs[floor(#dzs / 2) + 1] or 0
    H:check(la._x < 12608, string.format("A n'a pas quitté les cases du parking (x = %.1f) : test des cases créées inutile", la._x))
    H:check(aHidden == 0, string.format("chez A, A n'est pas dessiné sur %d images : sa case est jusqu'à %.2f étage(s) sous lui (test en jeu 0.1.3)", aHidden, aMaxGap))
    H:check(inWorld / frames >= 0.97, string.format("chez B, A retiré du monde sur %d images / %d (case manquante)", frames - inWorld, frames))
    H:check(zok / frames >= 0.95, string.format("chez B, A à la bonne place (±%.2f étage, ±%.1f case) sur %d images / %d seulement (écart de hauteur max %.2f)", zTol, xyTol, zok, frames, maxDz))
    H:check(drawn / frames >= 0.95, string.format("chez B, voile dessinée sur %d images / %d", drawn, frames))
    H:check(frozenFrames > frames / 2, "le banc ne reproduit plus la copie figée en l'air (essai local du 05/12/2026)")
    H:check(body / frames >= 0.95, string.format("chez B, A dessiné (sa case à son étage) sur %d images / %d seulement : suspentes vides (essai local du 05/12/2026)", body, frames))
    H:check(pose / frames >= 0.95, string.format("chez B, pose KP_Canopy sur la copie de A sur %d images / %d", pose, frames))
    H:check(gripOk == pose, string.format("chez B, pose de A sans image fixe (KP_CanopyGrip) sur %d images / %d", pose - gripOk, pose))
    H:check(B.stats.created > 0, "B n'a créé aucune case en l'air")
    -- 0.1.9 : chez A et chez B, chaque case d'air créée à l'étage 2 ou plus a une case juste en dessous (sinon
    -- le jeu la prend pour un plafond et ne dessine plus le sol dessous : taches noires, voir KP.fillBelow)
    for _, P in ipairs({ { "A", A }, { "B", B } }) do
        local high, orphans = {}, 0
        for _, sq in pairs(P[2].cell._squares) do
            if sq._kind == "created" and sq._z >= 2 then high[#high + 1] = sq end
        end
        for _, sq in ipairs(high) do
            if P[2].cell:getGridSquare(sq._x, sq._y, sq._z - 1) == nil then orphans = orphans + 1 end
        end
        H:check(orphans == 0, string.format("chez %s, %d case(s) d'air sans case en dessous sur %d à l'étage 2 ou plus (taches noires au sol)",
            P[1], orphans, #high))
    end
    -- la voile 3D éclairée par un vrai sol du dehors (le sol sous elle), jamais par une case d'air (créée par B, ou
    -- l'anneau sans sol autour d'un bâtiment : revue 0.1.0 § 5), ni par une pièce (test en jeu 0.1.1)
    H:check(lit3D > 50 and darkLit == 0, string.format("chez B, voile de A éclairée par une case sans sol ou d'une pièce sur %d images / %d", darkLit, lit3D))
    ok("b", string.format("(%d images : dans le monde %d%%, bien placé %d%%, voile %d%%, corps %d%%, écart de hauteur médian %.2f, max %.2f étage, %d cases créées chez B)",
        frames, floor(100 * inWorld / frames), floor(100 * zok / frames), floor(100 * drawn / frames), floor(100 * body / frames), medDz, maxDz, B.stats.created))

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

    -- ------------------------------------------------------------ c2. voile qui retombe sur un toit, chez B
    step("c2", "voile d'un autre joueur qui retombe sur un toit au-dessus d'une pièce : B l'éclaire par le toit, pas par la pièce dessous (test en jeu 0.1.1)")
    -- Ce que fait View.drop quand A atterrit sur le toit de la maison (étage 2, pièce à l'étage 1) : une voile qui
    -- retombe, dessinée de z = 2 à 1,6. En 0.1.1, sa lumière était cherchée à l'étage 1 : la pièce, noire en jeu.
    local HOUSE = { x = 12664.5, y = 1994.5, z = 2 }
    local KVB = B.env.KnoxParachute.View
    table.insert(KVB.collapses, { x = HOUSE.x, y = HOUSE.y, z = HOUSE.z, hx = 1, hy = 0, at = B.env.getTimestampMs() })
    local roofCalls, badRoof, badKind = 0, 0, nil
    local probe = function(p, frame)
        if p ~= B then return end
        for _, c in ipairs(frame.calls3D) do
            if c.ft:match("^KnoxParachute%.KP_Canopy_") and U.dist2(c.x, c.y, HOUSE.x, HOUSE.y) < 0.3 then
                roofCalls = roofCalls + 1
                if not (c.sqKind == "roof" and c.sqZ == HOUSE.z) then badRoof = badRoof + 1; badKind = badKind or (c.sqKind .. " étage " .. c.sqZ) end
            end
        end
    end
    table.insert(H.frameProbes, probe)
    H:run(0.7)
    for i, f in ipairs(H.frameProbes) do if f == probe then table.remove(H.frameProbes, i); break end end
    H:check(roofCalls > 5, "chez B, voile qui retombe sur le toit pas dessinée en 3D (" .. roofCalls .. " images)")
    H:check(badRoof == 0, string.format("chez B, voile de A qui retombe sur le toit éclairée par une case %s sur %d images / %d (noire en jeu)",
        tostring(badKind), badRoof, roofCalls))
    ok("c2", string.format("(%d images, toutes éclairées par le toit)", roofCalls))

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

    -- ------------------------------------------------------------ h. longue chute libre, puis K
    step("h", "C (ouverture automatique coupée) tombe 2,5 s du toit de la tour (z = 26) puis appuie sur K : le serveur, dont la copie est en retard et à l'étage entier, accepte (revue 0.1.0 § 3)")
    local C, lc = H:connect("C", { id = 5, user = "carol", x = TOWER.x, y = TOWER.y, z = TOWER.z, worn = { [BACK] = PACKED } })
    C.sandbox.KnoxParachute.AutoOpen = false
    H:run(0.6)
    local KSv = S.env.KnoxParachute.Server
    local sc = S.players[5]
    -- la règle elle-même, sur la copie du serveur (z = 26) : 5 étages plus bas à 12 étages/s, oui ; 2,5 étages
    -- plus haut, non ; 5 étages plus bas sans vitesse de chute, non
    H:check(sc._z == 26, "copie du serveur de C pas au toit de la tour : " .. tostring(sc._z))
    H:check(KSv.plausible(sc, sc._x, sc._y, 21, 12) == true, "serveur : ouverture 5 étages sous sa copie en retard (chute à 12 étages/s) refusée")
    H:check(KSv.plausible(sc, sc._x, sc._y, 28.5, 12) == false, "serveur : ouverture 2,5 étages AU-DESSUS de sa copie acceptée")
    H:check(KSv.plausible(sc, sc._x, sc._y, 21, 0) == false, "serveur : 5 étages sous sa copie sans chute annoncée accepté")
    local hDamage = #H.fallDamage
    local t0 = H.now
    lc._walk = { x = TOWER_EDGE.x, y = TOWER_EDGE.y, speed = 3 }
    local pressedAt, pressV, pressZ
    H:runUntil(function()
        if not pressedAt and lc._lfs >= 12 then H:press(C, KEY_K); pressedAt, pressV, pressZ = H.now, lc._lfs, lc._z end
        return pressedAt and H.now - pressedAt > 1500
    end, 8)
    H:check(pressedAt, "C ne tombe pas assez vite", H:context())
    H:check(#H.net:find({ dir = "S>C", to = "C", cmd = "res", since = t0 }) == 0,
        string.format("le serveur a refusé l'ouverture de C (K à %.1f étages/s) : %s", pressV, U.dump(H.net:find({ dir = "S>C", to = "C", cmd = "res", since = t0 }), 3)), H:context())
    local canC = KSv.canopies[5]
    H:check(lc._vars.KP_Canopy == true and canC and not canC.landed, "C : voile pas ouverte (ou fermée par le serveur)", H:context())
    H:check(H:runUntil(function() return lc._vars.KP_Canopy == false end, 25), "C ne s'est pas posé", H:context())
    H:run(4)
    H:check(#H.fallDamage == hDamage, "dégâts de chute de C : " .. U.dump(H.fallDamage))
    H:check(has(Game.invTypes(sc), USED) and back(sc) == nil, "serveur : la voile de C n'est pas devenue « à replier »")
    ok("h", string.format("(K à %.1f étages/s, à z = %.1f)", pressV, pressZ))

    -- ------------------------------------------------------------ i. refus : une seule fois
    step("i", "refus du serveur (C croit porter un parachute plié, sa copie du serveur non) : la voile se ferme UNE fois, pas de nouvelle ouverture en boucle (revue 0.1.0 § 4)")
    C.sandbox.KnoxParachute.AutoOpen = true
    local fake = H:newItem(C, PACKED)                       -- seulement chez C : désaccord avec le serveur
    table.insert(lc._inv._items, fake)
    lc._worn[BACK] = fake
    H:teleport(C, TOWER.x, TOWER.y, TOWER.z)
    H:run(0.6)
    t0 = H.now
    local openSounds0 = count(C.sounds, function(x) return x.name == "KP_Open" end)
    lc._walk = { x = TOWER_EDGE.x, y = TOWER_EDGE.y, speed = 3 }
    H:runUntil(function() return H.now - t0 > 2000 and lc._z <= 0.001 end, 10)
    H:run(1)
    local opens = #H.net:find({ dir = "C>S", from = "C", cmd = "open", since = t0 })
    local refusals = #H.net:find({ dir = "S>C", to = "C", cmd = "res", since = t0 })
    local openSounds = count(C.sounds, function(x) return x.name == "KP_Open" end) - openSounds0
    H:check(opens == 1 and refusals == 1, string.format("C : %d demandes d'ouverture, %d refus pendant la chute (attendu 1 et 1)", opens, refusals))
    H:check(openSounds == 1, string.format("C : son d'ouverture joué %d fois", openSounds))
    H:check(lc._vars.KP_Canopy == false and not lc._block, "C : pose ou blocage pas retirés après le refus")
    H:check(C.env.KnoxParachute.Client.refused == nil, "C : toujours « refusé » une fois au sol (plus d'ouverture automatique ?)")
    ok("i", string.format("(%d demande, %d refus, son %d fois)", opens, refusals, openSounds))

    -- ------------------------------------------------------------ j. 2e parachute enfilé en l'air
    step("j", "C enfile un 2e parachute plié sous la voile : la voile se ferme (chez C et sur le serveur), le 2e s'ouvre et sert (revue 0.1.0 § 6)")
    for i = #lc._inv._items, 1, -1 do if lc._inv._items[i] == fake then table.remove(lc._inv._items, i) end end
    lc._worn[BACK] = nil
    local p1, p2 = H:newItem(S, PACKED), H:newItem(S, PACKED)
    table.insert(sc._inv._items, p1)
    table.insert(sc._inv._items, p2)
    H.net:post(S, C, "invadd", { iid = p2._id, ft = PACKED })
    sc:setWornItem(BACK, p1)                                 -- (envoyé à tous : SyncClothing)
    H:run(0.5)
    H:check(back(lc) == PACKED, "C n'a pas reçu son parachute plié")
    H:teleport(C, TOWER.x, TOWER.y, TOWER.z)
    H:run(0.6)
    t0 = H.now
    local jDamage = #H.fallDamage
    lc._walk = { x = TOWER_EDGE.x, y = TOWER_EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return lc._vars.KP_Canopy == true and lc._z < 20 and back(sc) == OPEN and back(lc) == OPEN end, 8),
        "C : pas d'ouverture du 1er parachute", H:context())
    sc:setWornItem(BACK, p2)                                 -- C enfile le 2e (l'action du jeu se termine sur le serveur)
    local closedC, closedS, reopened = false, false, false
    H:runUntil(function()
        if lc._vars.KP_Canopy == false then closedC = true end
        local cc = KSv.canopies[5]
        if cc and cc.landed then closedS = true end
        if closedC and lc._vars.KP_Canopy == true then reopened = true end
        return reopened
    end, 5)
    H:check(closedC and closedS, string.format("voile pas fermée sous un parachute plié (chez C %s, serveur %s)", tostring(closedC), tostring(closedS)), H:context())
    H:check(reopened, "le 2e parachute de C ne s'est pas ouvert", H:context())
    H:check(H:runUntil(function() return lc._vars.KP_Canopy == false end, 25), "C ne s'est pas posé", H:context())
    H:run(4)
    local invS = Game.invTypes(sc)
    H:check(#H.fallDamage == jDamage, "dégâts de chute de C : " .. U.dump(H.fallDamage))
    H:check(back(sc) == nil and not has(invS, PACKED), "serveur : un parachute de C est resté plié (saut gratuit) : " .. U.dump(invS))
    H:check(has(invS, OPEN), "serveur : la 1re voile (ouverte, à replier) n'est plus dans l'inventaire de C : " .. U.dump(invS))
    ok("j", "(inventaire de C sur le serveur : " .. table.concat(invS, ", ") .. ")")

    -- ------------------------------------------------------------ k. longue descente, silence
    step("k", "descente longue et 11 s sans « pos » de C (contre la façade de la tour) : le serveur protège sa copie jusqu'au bout et la voile reprend (revue 0.1.0 § 11)")
    H:check(KSv.maxDescentMs() >= (31 + 1) / 0.25 * 1000, string.format("plus longue descente prévue par le serveur : %d ms (32 étages à 0,25 étage/s = 128 000 ms)", KSv.maxDescentMs()))
    local p3 = H:newItem(S, PACKED)
    table.insert(sc._inv._items, p3)
    sc:setWornItem(BACK, p3)
    H:run(0.5)
    H:teleport(C, TOWER.x, TOWER.y, TOWER.z)
    H:run(0.6)
    local kDamage, st0 = #H.fallDamage, { silenced = KSv.stats.silenced, resumed = KSv.stats.resumed }
    lc._walk = { x = TOWER_EDGE.x, y = TOWER_EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return lc._vars.KP_Canopy == true and back(lc) == OPEN end, 8), "C : pas d'ouverture", H:context())
    lc._walk = nil
    -- vers le sud (arrière + gauche) : contre la façade nord de la tour, là où le serveur a des cases (sa copie y tomberait)
    H:hold(C, Game.KEYMAP.Backward, true)
    H:hold(C, Game.KEYMAP.Left, true)
    H:runUntil(function() return lc._z < 22 end, 5)
    H.net.cut = { from = "C", cmd = "pos", untilT = H.now + 11000 }
    -- vitesse de chute de la copie du serveur de C, tic par tic, tant que C est sous la voile : sans
    -- protection, elle monte de 0,08 étage/s par tic (dégâts au sol si elle arrive à 2,236 avant le « land »)
    local kWatch, kMax = true, 0
    table.insert(H.serverProbes, function(p)
        local scc = p.players[5]
        if kWatch and scc and lc._vars.KP_Canopy == true and (scc._maxTick or 0) > kMax then kMax = scc._maxTick end
    end)
    local minY, maxY = 1e9, -1e9
    local landedK = H:runUntil(function()
        if lc._y < minY then minY = lc._y end
        if lc._y > maxY then maxY = lc._y end
        return lc._vars.KP_Canopy == false
    end, 30)
    kWatch = false
    H:hold(C, Game.KEYMAP.Backward, false)
    H:hold(C, Game.KEYMAP.Left, false)
    H.net.cut = nil
    H:check(landedK, "C ne s'est pas posé", H:context())
    H:run(4)
    H:check(minY > 1945 and maxY < 1946, string.format("C n'est pas resté contre la façade nord de la tour (y de %.2f à %.2f)", minY, maxY))
    H:check(KSv.stats.silenced > st0.silenced, "le serveur n'a pas vu le silence de 10 s (le banc ne coupe rien ?)")
    H:check(#H.fallDamage == kDamage, "dégâts de chute de C après un silence : " .. U.dump(H.fallDamage))
    H:check(kMax < 0.2, string.format("copie du serveur de C plus protégée après le silence : sa vitesse de chute est montée à %.2f étage/s", kMax))
    H:check(KSv.stats.resumed > st0.resumed, "la voile de C n'a pas repris sur le serveur après le silence")
    ok("k", string.format("(voile cachée puis reprise ; chute max de la copie du serveur %.2f étage/s ; aucun dégât)", kMax))

    -- ------------------------------------------------------------ bilan
    for _, v in ipairs(H.violations) do H:fail("appel interdit ou anti-triche : " .. v.proc .. " : " .. v.msg) end
    print("   | messages : " .. H.net:summary())
    return true
end
