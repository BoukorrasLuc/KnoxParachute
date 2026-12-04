-- Scénarios SOLO du banc de Knox Parachute (lancés par tests/sim_kp.lua). Chaque scénario part d'une
-- partie neuve (carte de world.lua : parking à étages de Louisville, toit à l'étage 9).
local U = require("util")
local Game = require("game")
local Harness = require("harness")
local S = require("scripts")

local floor = math.floor
local BACK = "base:back"
local PACKED, OPEN, USED = "KnoxParachute.Parachute", "KnoxParachute.ParachuteDeployed", "KnoxParachute.ParachuteUsed"
local ROOF = { x = 12617.5, y = 1975.5, z = 9 }          -- sur le toit, à 2 cases du bord ouest (x = 12615)
local EDGE = { x = 12611.5, y = 1975.5 }                  -- 3,5 cases au-delà du bord : dans le vide

local function back(lp) local it = lp._worn[BACK]; return it and it._ft or nil end
local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end
local function count(list, f) local n = 0; for _, x in ipairs(list) do if f(x) then n = n + 1 end end return n end
local function halo(proc, text) return count(proc.halos, function(h) return h.text == text end) end
local function sounds(proc, name) return count(proc.sounds, function(s) return s.name == name end) end

local function newSP(opts, spec)
    opts = opts or {}
    local H = Harness.new({ modRoot = opts.root, seed = opts.seed, verbose = opts.verbose, sandbox = opts.sandbox })
    spec = spec or { x = ROOF.x, y = ROOF.y, z = ROOF.z, worn = { [BACK] = PACKED } }
    local proc, lp = H:startSP(spec, { fps = opts.fps or 60, opt3D = opts.opt3D })
    return H, proc, lp
end

-- Journal de chaque image du joueur local (après le dessin).
local function record(H, proc, lp)
    local log = {}
    table.insert(H.frameProbes, function(p, frame)
        if p ~= proc then return end
        local canopy3D = 0
        for _, c in ipairs(frame.calls3D) do
            if c.ft:match("^KnoxParachute%.KP_Canopy_") and math.abs(c.x - lp._x) < 1.5 and math.abs(c.y - lp._y) < 1.5
                and math.abs(c.z - lp._z) < 0.05 then canopy3D = canopy3D + 1 end
        end
        local cur = lp:getCurrentSquare()
        table.insert(log, { t = H.now, x = lp._x, y = lp._y, z = lp._z, v = lp._lfs, bf = lp._bFalling, st = lp._state,
                            sqz = cur and cur._z or -1,
                            canopy = lp._vars.KP_Canopy == true, block = lp._block, d3 = canopy3D, d2 = #frame.draws2D,
                            back = back(lp), dx = lp._dx, dy = lp._dy, grip = lp._vars.KP_CanopyGrip })
    end)
    return log
end

-- Saute du toit (marche dans le vide) et attend l'atterrissage. Renvoie le journal et les heures utiles.
local function jumpAndLand(H, proc, lp, maxSec)
    local log = record(H, proc, lp)
    lp._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    local leftAt, openAt, landAt
    local ok = H:runUntil(function()
        if not leftAt and lp._z < ROOF.z - 0.01 then leftAt = H.now end
        if not openAt and lp._vars.KP_Canopy == true then openAt = H.now end
        if openAt and not landAt and lp._vars.KP_Canopy == false then landAt = H.now end
        return landAt ~= nil
    end, maxSec or 25)
    H:run(0.6)
    return ok, log, leftAt, openAt, landAt
end

-- Vérifications communes d'une descente réussie.
local function checkSoftDescent(H, proc, lp, log, leftAt, openAt, landAt, label)
    H:check(leftAt, label .. " : le joueur n'a jamais quitté le toit", H:context())
    H:check(openAt, label .. " : la voile ne s'est pas ouverte", H:context())
    H:check(landAt, label .. " : pas d'atterrissage en 25 s", H:context())
    -- après l'ouverture complète (0,6 s), ni chute du jeu ni vitesse au-dessus de 1,75
    local maxV, falling = 0, 0
    for _, f in ipairs(log) do
        if f.t > openAt + 600 and f.t < landAt then
            if f.v > maxV then maxV = f.v end
            if f.bf then falling = falling + 1 end
        end
    end
    H:check(maxV <= 1.75 + 1e-9, string.format("%s : vitesse de chute %.3f sous la voile (doit rester ≤ 1,75, sous le seuil 1,871)", label, maxV))
    -- pose : à chaque image avec KP_Canopy, l'image fixe KP_CanopyGrip doit être dans le haut immobile du
    -- développé (0,50 à 0,60 de Bob_Idle_BarbellPress02, dev/pose_anim.py) ; sans elle, le jeu jouerait le
    -- développé en boucle (bras qui montent et descendent)
    local noGrip = count(log, function(f) return f.canopy and not (type(f.grip) == "number" and f.grip >= 0.5 and f.grip <= 0.6) end)
    H:check(noGrip == 0, string.format("%s : pose sans image fixe (KP_CanopyGrip absente ou hors de 0,50..0,60) sur %d images", label, noGrip))
    H:check(falling == 0, string.format("%s : le jeu a vu une « chute » sous la voile (%d images)", label, falling))
    -- personnage dessiné : le jeu ne le dessine que si sa case courante est à l'écran, et cette case est
    -- placée à l'écran à SON étage (FBORenderCell.renderPlayer → IsoGridSquare.IsOnScreen). Sous la voile
    -- (après les 3 premières images), elle doit être à son étage : sinon c'est la case du sol, jusqu'à 9
    -- étages plus bas, hors de l'écran (test en jeu de la 0.1.3 : personnage invisible au-dessus de la rue).
    local maxGap, gapAt = 0, nil
    for _, f in ipairs(log) do
        if f.canopy and f.t > openAt + 50 and f.t < landAt then
            local gap = f.sqz < 0 and 99 or f.z - f.sqz
            if gap > maxGap then maxGap, gapAt = gap, f end
        end
    end
    H:check(maxGap < 1, string.format("%s : personnage pas dessiné (sa case est %.2f étage(s) sous lui, à z = %.2f en %.1f,%.1f)",
        label, maxGap, gapAt and gapAt.z or 0, gapAt and gapAt.x or 0, gapAt and gapAt.y or 0))
    -- 0.1.9 : chaque case d'air créée à l'étage 2 ou plus a une case juste en dessous. Sinon le jeu la prend
    -- pour un plafond (FBORenderCutaways$ChunkLevelData.calculateOccludingSquares) et ne dessine plus le sol
    -- caché (FBORenderOcclusion.isOccluded) : taches noires au sol, vues en vol haut (Dragon Bloodline 0.6.0).
    local high, orphans, orphanAt = {}, 0, nil
    for _, sq in pairs(proc.cell._squares) do
        if sq._kind == "created" and sq._z >= 2 then high[#high + 1] = sq end
    end
    for _, sq in ipairs(high) do
        if proc.cell:getGridSquare(sq._x, sq._y, sq._z - 1) == nil then
            orphans = orphans + 1
            orphanAt = orphanAt or string.format("%d,%d,%d", sq._x, sq._y, sq._z)
        end
    end
    H:check(orphans == 0, string.format("%s : %d case(s) d'air sans case en dessous sur %d à l'étage 2 ou plus (taches noires au sol ; 1re en %s)",
        label, orphans, #high, tostring(orphanAt)))
    -- atterrissage du jeu sans « chute » (impact < 1,871) et sans dégâts
    local maxImpact = 0
    for _, l in ipairs(lp._falls) do if l.t >= openAt + 600 and l.v > maxImpact then maxImpact = l.v end end
    H:check(maxImpact < Game.FALL, string.format("%s : impact %.3f à l'atterrissage (seuil du jeu 1,871)", label, maxImpact))
    H:check(#lp._damage == 0, string.format("%s : dégâts de chute (%s)", label, U.dump(lp._damage)))
    H:check(#H.fallDamage == 0, label .. " : dégâts de chute enregistrés")
    -- objets
    H:check(back(lp) == nil, label .. " : il porte encore " .. tostring(back(lp)) .. " sur le dos après l'atterrissage")
    H:check(has(Game.invTypes(lp), USED), label .. " : pas de parachute à replier dans l'inventaire : " .. U.dump(Game.invTypes(lp)))
    H:check(lp._vars.KP_Canopy == false and not lp._block, label .. " : pose ou blocage pas retirés")
    H:check(Game.loopsPlaying(proc, "KP_Wind") == 0, label .. " : le vent joue encore après l'atterrissage")
    return maxV, maxImpact
end

local SC = {}

SC[#SC + 1] = { "a", "saut du toit du parking (z = 9) à 60 images/s : ouverture automatique, descente, atterrissage en douceur", function(o)
    local H, proc, lp = newSP(o)
    local ok, log, leftAt, openAt, landAt = jumpAndLand(H, proc, lp)
    local maxV, maxImpact = checkSoftDescent(H, proc, lp, log, leftAt, openAt, landAt, "60 i/s")
    H:check(openAt - leftAt < 700, string.format("ouverture %d ms après le départ du toit (attendu < 700)", openAt - leftAt))
    H:check(halo(proc, "IGUI_KP_Opened") == 1 and halo(proc, "IGUI_KP_Landed") == 1, "textes « voile ouverte » / « atterrissage » : " .. U.dump(proc.halos))
    -- objet changé pendant la descente
    local sawOpen = count(log, function(f) return f.back == OPEN end)
    H:check(sawOpen > 100, "la voile ouverte n'a jamais été portée pendant la descente")
    -- vitesse de descente mesurée (entre z = 7 et z = 2)
    local t7, t2
    for _, f in ipairs(log) do
        if not t7 and f.z <= 7 then t7 = f.t end
        if not t2 and f.z <= 2 then t2 = f.t end
    end
    local vz = 5 / ((t2 - t7) / 1000)
    H:check(math.abs(vz - 1.3) < 0.08, string.format("vitesse de descente %.3f étage/s (attendu 1,3)", vz))
    local dur = (landAt - leftAt) / 1000
    H:check(dur > 6 and dur < 9, string.format("descente de %.1f s depuis le toit (attendu 6 à 9 s)", dur))
    H:check(floor(lp._z + 0.001) == 0 and lp._z < 0.001, string.format("posé à z = %.3f (sol attendu)", lp._z))
    -- dessin : la voile en 3D à la position du joueur, presque à chaque image sous la voile
    local under, drawn = 0, 0
    for _, f in ipairs(log) do
        if f.t > openAt + 3200 and f.t < landAt then
            under = under + 1
            if f.d3 > 0 then drawn = drawn + 1 end
        end
    end
    H:check(under > 0 and drawn / under > 0.98, string.format("voile dessinée en 3D sur %d images / %d", drawn, under))
    H:check(sounds(proc, "KP_Open") == 1 and sounds(proc, "KP_Land") == 1 and sounds(proc, "KP_Wind") >= 1,
        "sons : " .. U.dump(proc.sounds, 2, 20))
    H:check(lp._voice == nil, "le cri de chute du jeu (DeathFall) n'a pas été coupé")
    H:check(#H.violations == 0, "appels interdits : " .. U.dump(H.violations))
    print(string.format("   | ouverte %d ms après le départ, descente %.1f s à %.3f étage/s, vitesse max %.3f, impact max %.3f",
        openAt - leftAt, dur, vz, maxV, maxImpact))
end }

SC[#SC + 1] = { "b", "atterrissage sans dégâts quelle que soit la cadence d'images (10 à 60 images/s, et 7)", function(o)
    local parts = {}
    for _, fps in ipairs({ 7, 10, 15, 20, 30, 45, 60 }) do
        local H, proc, lp = newSP({ root = o.root, fps = fps })
        local ok, log, leftAt, openAt, landAt = jumpAndLand(H, proc, lp, 40)
        local maxV, maxImpact = checkSoftDescent(H, proc, lp, log, leftAt, openAt, landAt, fps .. " i/s")
        table.insert(parts, string.format("%d i/s : %.1f s, v max %.2f, impact %.2f", fps, (landAt - leftAt) / 1000, maxV, maxImpact))
    end
    print("   | " .. table.concat(parts, " ; "))
end }

SC[#SC + 1] = { "b2", "à-coups : une image de 0,2 à 0,9 s de temps en temps (le jeu rame), atterrissage toujours sans dégâts", function(o)
    local parts = {}
    for _, len in ipairs({ 200, 450, 900 }) do
        for _, every in ipairs({ 700, 1300 }) do
            local H, proc, lp = newSP({ root = o.root, fps = 30 })
            proc.hitch = { every = every, len = len }
            local ok, log, leftAt, openAt, landAt = jumpAndLand(H, proc, lp, 40)
            H:check(leftAt and openAt and landAt, "à-coups " .. len .. " ms : pas d'ouverture ou d'atterrissage", H:context())
            local maxImpact = 0
            for _, l in ipairs(lp._falls) do if l.t >= openAt + 600 and l.v > maxImpact then maxImpact = l.v end end
            H:check(maxImpact < Game.FALL and #lp._damage == 0, string.format("à-coups de %d ms : impact %.2f, dégâts %s", len, maxImpact, U.dump(lp._damage)))
            H:check(back(lp) == nil and has(Game.invTypes(lp), USED), "à-coups : objet pas changé")
            table.insert(parts, string.format("%d ms / %d ms : impact %.2f", len, every, maxImpact))
        end
    end
    print("   | " .. table.concat(parts, " ; "))
end }

SC[#SC + 1] = { "c", "pilotage : touches de déplacement à 2,5 cases/s au plus, regard dans le sens de la glissade, glissade lente sans touche", function(o)
    local H, proc, lp = newSP(o)
    local log = record(H, proc, lp)
    lp._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true end, 5), "pas d'ouverture")
    H:run(0.8)
    -- sans touche : glissade droit devant à environ 0,8 case/s
    local x0, y0 = lp._x, lp._y
    H:run(1.5)
    local glide = U.dist2(x0, y0, lp._x, lp._y) / 1.5
    H:check(glide > 0.5 and glide < 0.9, string.format("glissade sans touche : %.2f case/s (attendu ≈ 0,8)", glide))
    -- touche « gauche » (Q / A) : vers la gauche de l'écran = sud-ouest du monde (x-, y+), loin de la façade
    -- (le personnage est tombé juste à côté d'elle : le jeu arrête sa marche au bord des cases du parking)
    H:hold(proc, Game.KEYMAP.Left, true)
    local t0 = H.now
    x0, y0 = lp._x, lp._y
    H:run(3)
    H:hold(proc, Game.KEYMAP.Left, false)
    local dx, dy = lp._x - x0, lp._y - y0
    local along = (dy - dx) / math.sqrt(2)
    H:check(along > 4.5, string.format("avancé de %.2f cases vers la gauche de l'écran en 3 s (attendu > 4,5)", along))
    local maxSp = 0
    for _, s in ipairs(lp._speedLog) do if s.t > t0 and s.v > maxSp then maxSp = s.v end end
    H:check(maxSp > 2.3 and maxSp <= 2.5 + 1e-6, string.format("vitesse horizontale %.3f case/s (2,5 au plus, atteinte)", maxSp))
    H:check((lp._dy - lp._dx) / math.sqrt(2) > 0.95, string.format("regard %.2f,%.2f : pas dans le sens de la glissade", lp._dx, lp._dy))
    print(string.format("   | glissade %.2f case/s ; 3 s à gauche : %.2f cases, vitesse max %.2f", glide, along, maxSp))
end }

SC[#SC + 1] = { "d", "mur : glisser vers la façade du parking ne la traverse pas", function(o)
    local H, proc, lp = newSP(o)
    lp._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true end, 5), "pas d'ouverture")
    -- droite + arrière = est (x+) : vers la façade ouest du parking, fermée par des murs aux étages 0 à 8
    H:hold(proc, Game.KEYMAP.Right, true)
    H:hold(proc, Game.KEYMAP.Backward, true)
    local maxX = 0
    H:runUntil(function()
        if lp._x > maxX then maxX = lp._x end
        return lp._vars.KP_Canopy == false
    end, 20)
    H:check(maxX < 12615, string.format("x max %.2f : le parachutiste est entré dans le parking (façade à x = 12615)", maxX))
    local walls = proc.env.KnoxParachute.Client.stats.walls or 0
    H:check(maxX > 12614.9 and walls > 10, string.format("x max %.2f, %d arrêts contre un mur : la façade n'a pas arrêté la glissade", maxX, walls))
    H:check(#lp._damage == 0, "dégâts de chute")
    print(string.format("   | x max %.3f (façade à 12615), %d images arrêtées contre le mur", maxX, walls))
end }

SC[#SC + 1] = { "d2", "mur à la limite d'un morceau de carte (une seule des deux cases existe) : la façade de la tour arrête aussi", function(o)
    -- façade ouest de la tour à x = 12560, début d'un morceau de carte : à l'étage du parachutiste, la case
    -- dehors (x = 12559) n'existe pas, celle de la tour oui ; le mur est sur son bord ouest
    local H, proc, lp = newSP(o, { x = 12555.5, y = 1948.5, z = 18, worn = { [BACK] = OPEN } })
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true end, 2), "voile pas rouverte")
    H:hold(proc, Game.KEYMAP.Right, true)
    H:hold(proc, Game.KEYMAP.Backward, true)             -- est (x+)
    local maxX = 0
    H:runUntil(function()
        if lp._x > maxX then maxX = lp._x end
        return lp._vars.KP_Canopy == false
    end, 20)
    H:check(maxX < 12560, string.format("x max %.2f : le parachutiste est entré dans la tour (façade à x = 12560)", maxX))
    H:check(maxX > 12559.9, string.format("x max %.2f : n'est pas allé jusqu'à la façade", maxX))
    H:check(#lp._damage == 0, "dégâts")
    print(string.format("   | x max %.3f (façade à 12560, case dehors absente à son étage)", maxX))
end }

SC[#SC + 1] = { "d3", "pas de mur invisible en l'air : glisser au-dessus d'une maison plus basse et s'y poser (revue 0.1.0 § 1)", function(o)
    -- Départ en l'air à l'ouest de la maison (toit à l'étage 2), touches vers l'est. Le jeu (moveUnmodded) teste
    -- la case qui existe SOUS le parachutiste : la rue (étage 0), puis l'anneau de cases autour de la maison
    -- (étage 2) : 2 étages d'écart → collision, arrêt dans le vide. Le mod teste à sa hauteur : il passe.
    local H, proc, lp = newSP(o, { x = 12652.5, y = 1994.5, z = 8, worn = { [BACK] = OPEN } })
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true end, 2), "voile pas rouverte")
    H:hold(proc, Game.KEYMAP.Right, true)
    H:hold(proc, Game.KEYMAP.Backward, true)
    H:runUntil(function() return lp._vars.KP_Canopy == false end, 20)
    H:check(lp._x > 12660, string.format("arrêté en x = %.2f, avant la maison (x 12660 à 12668) : mur invisible dans le ciel", lp._x))
    H:check(math.abs(lp._z - 2) < 0.001, string.format("posé à z = %.3f (toit de la maison à l'étage 2)", lp._z))
    H:check(#lp._damage == 0, "dégâts")
    print(string.format("   | posé sur le toit en %.1f,%.1f z = %.0f", lp._x, lp._y, lp._z))
end }

SC[#SC + 1] = { "d4", "touches de secours (Options > Touches) : les flèches pilotent aussi", function(o)
    local H, proc, lp = newSP(o, { x = 12590.5, y = 1975.5, z = 7, worn = { [BACK] = OPEN } })
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true end, 2), "voile pas rouverte")
    H:run(0.5)
    local x0, y0 = lp._x, lp._y
    H:hold(proc, Game.ALTKEYMAP.Forward, true)           -- flèche haut = avant = nord-ouest (x-, y-)
    H:run(2.5)
    H:hold(proc, Game.ALTKEYMAP.Forward, false)
    local along = (-(lp._x - x0) - (lp._y - y0)) / math.sqrt(2)
    H:check(along > 3.5, string.format("flèche haut : %.2f cases vers le haut de l'écran en 2,5 s (attendu > 3,5)", along))
    print(string.format("   | flèche haut : %.2f cases en 2,5 s", along))
end }

SC[#SC + 1] = { "e", "trop bas : saut d'un abri d'un étage, pas d'ouverture (ni seule ni à la touche), chute normale du jeu", function(o)
    local H, proc, lp = newSP(o, { x = 12642.5, y = 2002.5, z = 1, worn = { [BACK] = PACKED } })
    lp._walk = { x = 12637.5, y = 2002.5, speed = 3 }
    local pressed = false
    H:runUntil(function()
        if not pressed and lp._z < 0.8 then H:press(proc, 37); pressed = true end     -- touche K en pleine chute
        return pressed and lp._z <= 0.001
    end, 5)
    H:run(0.5)
    H:check(pressed, "le joueur n'est pas tombé")
    H:check(lp._vars.KP_Canopy ~= true and back(lp) == PACKED, "la voile s'est ouverte à moins de 1,5 étage")
    H:check(halo(proc, "IGUI_KP_TooLow") == 1, "pas de message « trop bas » à la touche : " .. U.dump(proc.halos))
    local impact = 0
    for _, l in ipairs(lp._falls) do if l.v > impact then impact = l.v end end
    print(string.format("   | chute normale d'un étage, impact %.2f (le jeu applique ses dégâts habituels)", impact))
end }

SC[#SC + 1] = { "f", "ouverture à la touche K (option « ouverture automatique » décochée)", function(o)
    local H, proc, lp = newSP({ root = o.root, sandbox = { KnoxParachute = { AutoOpen = false, DescentSpeed = 1.0, LootMultiplier = 1.0 } } })
    local log = record(H, proc, lp)
    lp._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    local leftAt, openAt, landAt, pressed
    H:runUntil(function()
        if not leftAt and lp._z < ROOF.z - 0.01 then leftAt = H.now end
        if leftAt and not pressed and H.now - leftAt > 650 then H:press(proc, 37); pressed = true end
        if not openAt and lp._vars.KP_Canopy == true then openAt = H.now end
        if openAt and lp._vars.KP_Canopy == false then landAt = H.now end
        return landAt ~= nil
    end, 25)
    H:run(0.6)
    H:check(pressed and openAt, "la touche n'a pas ouvert la voile", H:context())
    local freeFall = count(log, function(f) return f.t < openAt and f.st == "falling" end)
    H:check(freeFall > 5, "pas de chute libre avant l'ouverture (option ignorée ?)")
    checkSoftDescent(H, proc, lp, log, leftAt, openAt, landAt, "touche")
    print(string.format("   | ouverte à la touche après %d ms de chute libre", openAt - leftAt))
end }

SC[#SC + 1] = { "f2", "touche K gardée enfoncée pendant la chute : la voile s'ouvre à l'appui, pas au relâchement (revue 0.1.0 § 7)", function(o)
    local H, proc, lp = newSP({ root = o.root, sandbox = { KnoxParachute = { AutoOpen = false, DescentSpeed = 1.0, LootMultiplier = 1.0 } } })
    lp._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    local leftAt, downAt, openAt
    H:runUntil(function()
        if not leftAt and lp._z < ROOF.z - 0.01 then leftAt = H.now end
        if leftAt and not downAt and H.now - leftAt > 650 then H:hold(proc, 37, true); downAt = H.now end
        if not openAt and lp._vars.KP_Canopy == true then openAt = H.now end
        return openAt ~= nil or (downAt and H.now - downAt > 1500)
    end, 10)
    H:check(downAt, "la touche n'a pas été enfoncée")
    H:check(openAt and openAt - downAt <= 100, "K gardée enfoncée : la voile ne s'ouvre pas (ouverture au relâchement ?)", H:context())
    H:runUntil(function() return lp._vars.KP_Canopy == false end, 20)
    H:hold(proc, 37, false)
    H:run(0.5)
    H:check(#lp._damage == 0 and back(lp) == nil and has(Game.invTypes(lp), USED), "atterrissage : dégâts ou objet pas changé")
    print(string.format("   | ouverte %d ms après l'appui (touche encore enfoncée)", openAt - downAt))
end }

SC[#SC + 1] = { "f3", "touche K : aucun message au sol ni sans parachute ; « pas de parachute » seulement pendant une chute (revue 0.1.0 § 8)", function(o)
    -- au sol, avec le parachute plié
    local H, proc, lp = newSP(o)
    H:run(0.5)
    H:press(proc, 37); H:run(0.3)
    H:check(#proc.halos == 0, "message au sol avec le parachute : " .. U.dump(proc.halos))
    -- au sol, sans parachute
    local H2, proc2, lp2 = newSP(o, { x = 12600.5, y = 1985.5, z = 0 })
    H2:run(0.5)
    H2:press(proc2, 37); H2:run(0.3)
    H2:check(#proc2.halos == 0, "message au sol sans parachute : " .. U.dump(proc2.halos))
    -- en tombant, sans parachute : là, le message aide
    local H3, proc3, lp3 = newSP(o, { x = ROOF.x, y = ROOF.y, z = ROOF.z })
    lp3._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    local pressed = false
    H3:runUntil(function()
        if not pressed and lp3._lfs > 3 then H3:press(proc3, 37); pressed = true end
        return pressed and lp3._z <= 0.001
    end, 6)
    H3:check(pressed, "pas de chute")
    H3:check(halo(proc3, "IGUI_KP_NoParachute") == 1, "pas de message « il faut un parachute » en tombant sans parachute : " .. U.dump(proc3.halos))
end }

SC[#SC + 1] = { "g", "mort en l'air : la voile se ferme sans erreur", function(o)
    local H, proc, lp = newSP(o)
    lp._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true and lp._z < 6 end, 10), "pas d'ouverture")
    lp._dead = true
    proc:fire("OnPlayerDeath", lp)
    H:run(2)
    H:check(lp._vars.KP_Canopy == false, "pose sous la voile pas retirée")
    H:check(Game.loopsPlaying(proc, "KP_Wind") == 0, "le vent joue encore")
    H:check(#proc.frame.calls3D == 0, "la voile est encore dessinée après la mort")
end }

SC[#SC + 1] = { "g2", "parachute retiré du dos en plein vol : la voile disparaît, chute normale du jeu", function(o)
    local H, proc, lp = newSP(o)
    lp._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true and lp._z < 7 end, 10), "pas d'ouverture")
    lp._worn[BACK] = nil                                     -- le joueur l'enlève (menu de l'inventaire)
    H:run(1.5)
    H:check(lp._vars.KP_Canopy == false and not lp._block, "la voile est restée ouverte sans parachute sur le dos")
    H:check(lp._fallingEntered and lp._fallingEntered >= 1, "pas de chute après avoir retiré le parachute")
end }

SC[#SC + 1] = { "g3", "un 2e parachute plié enfilé en plein vol : la voile se ferme, le 2e s'ouvre et sert (revue 0.1.0 § 6)", function(o)
    local H, proc, lp = newSP(o, { x = 12563.5, y = 1948.5, z = 26, worn = { [BACK] = PACKED }, inv = { PACKED } })
    lp._walk = { x = 12563.5, y = 1943.5, speed = 3 }       -- du toit de la tour, vers le nord
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true and lp._z < 20 and back(lp) == OPEN end, 10), "pas d'ouverture", H:context())
    -- le joueur enfile le parachute plié de son inventaire (même emplacement : la voile ouverte retourne
    -- dans l'inventaire, comme le jeu)
    local second
    for _, it in ipairs(lp._inv._items) do if it._ft == PACKED then second = it end end
    lp._worn[BACK] = second
    local closed, reopened = false, false
    H:runUntil(function()
        if not closed and lp._vars.KP_Canopy == false then closed = true end
        if closed and lp._vars.KP_Canopy == true then reopened = true end
        return reopened
    end, 5)
    H:check(closed, "la voile est restée ouverte sous un parachute plié", H:context())
    H:check(reopened, "le 2e parachute ne s'est pas ouvert", H:context())
    H:runUntil(function() return lp._vars.KP_Canopy == false end, 30)
    H:run(0.5)
    local inv = Game.invTypes(lp)
    H:check(#lp._damage == 0, "dégâts")
    H:check(back(lp) == nil and not has(inv, PACKED), "un parachute est resté plié (saut gratuit) : " .. U.dump(inv))
    H:check(has(inv, USED) and has(inv, OPEN), "attendu : la 1re voile (ouverte, à replier) et le 2e (à replier) : " .. U.dump(inv))
    print("   | inventaire après l'atterrissage : " .. table.concat(inv, ", "))
end }

SC[#SC + 1] = { "h", "sauvegarde et rechargement en l'air : la voile se rouvre, atterrissage en douceur", function(o)
    local H, proc, lp = newSP(o)
    lp._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true and lp._z < 5 end, 10), "pas d'ouverture")
    -- « sauvegarde » : le jeu garde position, objets portés, ModData ; PAS la vitesse de chute (IsoPlayer.save)
    local spec = { x = lp._x, y = lp._y, z = lp._z, worn = { [BACK] = back(lp) }, md = U.deepcopy(lp._md) }
    H:check(spec.worn[BACK] == OPEN, "voile ouverte pas portée au moment de la sauvegarde")
    local H2, proc2, lp2 = newSP(o, spec)
    local log = record(H2, proc2, lp2)
    local landAt
    H2:runUntil(function() if lp2._vars.KP_Canopy == false then landAt = H2.now end return landAt ~= nil end, 20)
    H2:check(landAt, "pas d'atterrissage après le rechargement", H2:context())
    local falling = count(log, function(f) return f.bf end)
    H2:check(falling == 0, "chute libre après le rechargement (" .. falling .. " images)")
    H2:check(#lp2._damage == 0, "dégâts de chute après le rechargement")
    H2:check(back(lp2) == nil and has(Game.invTypes(lp2), USED), "objet pas changé après l'atterrissage")
    print(string.format("   | rechargé à z = %.2f, posé %.1f s plus tard", spec.z, landAt / 1000))
end }

SC[#SC + 1] = { "i", "eau : près du sol au-dessus d'un étang, la voile file vers la terre", function(o)
    local H, proc, lp = newSP(o, { x = 12703.5, y = 1975.5, z = 3.5, worn = { [BACK] = OPEN } })
    H:runUntil(function() return lp._vars.KP_Canopy == false end, 15)
    H:check(lp._vars.KP_Canopy == false, "pas d'atterrissage", H:context())
    H:check(not H.world:isWater(floor(lp._x), floor(lp._y)), string.format("posé dans l'eau en %.1f,%.1f", lp._x, lp._y))
    H:check(#lp._damage == 0, "dégâts")
    print(string.format("   | posé sur la rive en %.1f,%.1f", lp._x, lp._y))
end }

SC[#SC + 1] = { "j", "toit : atterrissage en douceur sur le toit plat d'une maison (étage 2)", function(o)
    local H, proc, lp = newSP(o, { x = 12664.5, y = 1994.5, z = 4.2, worn = { [BACK] = OPEN } })
    H:runUntil(function() return lp._vars.KP_Canopy == false end, 15)
    H:check(math.abs(lp._z - 2) < 0.001, string.format("posé à z = %.3f (toit à 2)", lp._z))
    H:check(#lp._damage == 0, "dégâts")
end }

SC[#SC + 1] = { "j2", "ouverture trop basse + image très longue : le jeu pose le personnage avec SA chute (pose rendue avant, revue 0.1.0 § 9)", function(o)
    local H, proc, lp = newSP({ root = o.root, sandbox = { KnoxParachute = { AutoOpen = false, DescentSpeed = 1.0, LootMultiplier = 1.0 } } },
        { x = 12590.5, y = 1975.5, z = 2.75, worn = { [BACK] = PACKED }, lfs = 7 })
    H:press(proc, 37)
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true end, 0.2), "pas d'ouverture à la touche", H:context())
    proc.hitch = { every = 0, len = 900 }                    -- la prochaine image dure 0,9 s
    H:run(0.05)
    proc.hitch = nil
    H:runUntil(function() return lp._z <= 0.001 end, 3)
    H:run(0.5)
    local hard
    for _, l in ipairs(lp._falls) do if l.v >= Game.FALL then hard = l end end
    H:check(hard, "pas d'atterrissage dur (le scénario ne fait pas ce qu'il doit) : " .. U.dump(lp._falls))
    H:check(hard.pose ~= true and not hard.laf, string.format(
        "atterrissage dur à %.2f étage/s avec la pose du mod (KP_Canopy %s, bLandAnimFinished %s) : pas d'animation de chute du jeu",
        hard.v, tostring(hard.pose), tostring(hard.laf)))
    H:check(halo(proc, "IGUI_KP_Landed") == 0, "« atterrissage réussi » après une chute dure")
    print(string.format("   | chute dure à %.2f étage/s : pose rendue au jeu avant", hard.v))
end }

SC[#SC + 1] = { "j3", "toit au-dessus d'une pièce : la voile, et la voile qui retombe, éclairées par une case du dehors, jamais par la pièce sous le toit (test en jeu 0.1.1)", function(o)
    -- Test en jeu de la 0.1.1 (2026-11-29) : posé sur le toit d'un immeuble plus bas (z = 4), la voile qui
    -- retombe (dessinée de z = 4 à 3,6) était éclairée par le plancher de la pièce sous le toit, que le jeu
    -- laisse noire vue de dehors : voile noire. Ici : le toit de la maison (étage 2), une pièce à l'étage 1.
    -- Départ à z = 8 : la voile est en 3D (préchargement de 3 s fini) pendant la descente ET en retombant.
    local H, proc, lp = newSP(o, { x = 12664.5, y = 1994.5, z = 8, worn = { [BACK] = OPEN } })
    local OUT = { ground = true, water = true, roof = true }
    local calls, landedAt = {}, nil
    table.insert(H.frameProbes, function(p, frame)
        if p ~= proc then return end
        for _, c in ipairs(frame.calls3D) do
            if c.ft:match("^KnoxParachute%.KP_Canopy_") and math.abs(c.x - lp._x) < 1.5 and math.abs(c.y - lp._y) < 1.5 then
                table.insert(calls, { t = H.now, z = c.z, kind = c.sqKind, sqZ = c.sqZ, after = landedAt ~= nil })
            end
        end
    end)
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true end, 2), "voile pas rouverte")
    H:runUntil(function() return lp._vars.KP_Canopy == false end, 15)
    landedAt = H.now
    H:run(0.7)
    H:check(math.abs(lp._z - 2) < 0.001 and H.world:buildingAt(floor(lp._x), floor(lp._y)) == H.world.buildings[2],
        string.format("posé en %.1f,%.1f z = %.3f : pas sur le toit de la maison (étage 2)", lp._x, lp._y, lp._z))
    local during, after, bad, badAfter = 0, 0, 0, 0
    local example
    for _, c in ipairs(calls) do
        if c.after then after = after + 1 else during = during + 1 end
        if not OUT[c.kind] then
            bad = bad + 1
            if c.after then badAfter = badAfter + 1 end
            example = example or c
        end
    end
    H:check(during > 20, "voile pas dessinée en 3D pendant la descente (" .. during .. " images)")
    H:check(after > 5, "voile qui retombe pas dessinée en 3D après l'atterrissage (" .. after .. " images)")
    H:check(bad == 0, string.format("voile éclairée par une case « %s » de l'étage %s sur %d images (dont %d en retombant sur le toit) : noire en jeu",
        example and example.kind or "?", example and tostring(example.sqZ) or "?", bad, badAfter))
    local roofLit = count(calls, function(c) return c.after and c.kind == "roof" and c.sqZ == 2 end)
    H:check(roofLit == after, string.format("voile qui retombe éclairée par le toit où il s'est posé sur %d images / %d seulement", roofLit, after))
    print(string.format("   | %d images en descente, %d en retombant : toutes éclairées par le toit (étage 2), aucune par la pièce dessous", during, after))
end }

SC[#SC + 1] = { "k", "option « vitesse de descente » : 0,5 et 1,25, toujours sans dégâts", function(o)
    local parts = {}
    for _, k in ipairs({ 0.5, 1.25 }) do
        local H, proc, lp = newSP({ root = o.root, sandbox = { KnoxParachute = { AutoOpen = true, DescentSpeed = k, LootMultiplier = 1 } } })
        local ok, log, leftAt, openAt, landAt = jumpAndLand(H, proc, lp, 40)
        local maxV, maxImpact = checkSoftDescent(H, proc, lp, log, leftAt, openAt, landAt, "DescentSpeed " .. k)
        table.insert(parts, string.format("×%.2f : %.1f s, v max %.2f", k, (landAt - leftAt) / 1000, maxV))
    end
    print("   | " .. table.concat(parts, " ; "))
end }

SC[#SC + 1] = { "l", "sans l'option 3D du jeu : la voile est dessinée en 2D", function(o)
    local H, proc, lp = newSP({ root = o.root, opt3D = false })
    local log = record(H, proc, lp)
    lp._walk = { x = EDGE.x, y = EDGE.y, speed = 3 }
    H:check(H:runUntil(function() return lp._vars.KP_Canopy == true and lp._z < 7 end, 10), "pas d'ouverture")
    local last = log[#log]
    H:check(last.d3 == 0 and last.d2 >= 1, "pas d'image 2D de la voile : " .. U.dump(last))
    H:check(#proc.missingTextures == 0, "images 2D introuvables : " .. U.dump(proc.missingTextures))
end }

SC[#SC + 1] = { "m", "butin : listes de l'armée et option « multiplicateur de butin »", function(o)
    local function weights(proc)
        local out = {}
        for name, l in pairs(proc.lootLists) do
            for i = 1, #l.items - 1, 2 do if l.items[i] == PACKED then out[name] = l.items[i + 1] end end
        end
        return out
    end
    local H, proc = newSP(o)
    local w = weights(proc)
    H:check(w.ArmySurplusBackpacks == 1 and w.ArmyStorageOutfit == 1 and w.LockerArmyBedroom == 0.3 and w.ArmyBunkerStorage == 2,
        "poids du butin : " .. U.dump(w))
    local H2, proc2 = newSP({ root = o.root, sandbox = { KnoxParachute = { LootMultiplier = 0 } } })
    local w2 = weights(proc2)
    H2:check(next(w2) == nil, "multiplicateur 0 : le parachute reste dans le butin " .. U.dump(w2))
    local H3, proc3 = newSP({ root = o.root, sandbox = { KnoxParachute = { LootMultiplier = 2 } } })
    local w3 = weights(proc3)
    H3:check(w3.ArmyBunkerStorage == 4, "multiplicateur 2 : " .. U.dump(w3))
end }

SC[#SC + 1] = { "n", "scripts : objets, recettes (couture, repliage), sons, voile 3D, traductions (8 langues), options, animations", function(o)
    local media = o.root:gsub("/lua$", "")
    local parsed = S.loadModScripts(media)
    local errs = {}
    local items, models, recipes, soundsDef = {}, {}, {}, {}
    for _, f in ipairs(parsed) do
        for _, e in ipairs(f.errors) do table.insert(errs, f.path:match("[^/]+$") .. " : " .. e) end
        for _, b in ipairs(f.blocks) do
            if b.kind == "item" then items[f.module .. "." .. b.name] = b
            elseif b.kind == "model" then models[f.module .. "." .. b.name] = b
            elseif b.kind == "craftRecipe" then recipes[b.name] = b
            elseif b.kind == "sound" then soundsDef[b.name] = b end
        end
    end
    local function need(cond, msg) if not cond then table.insert(errs, msg) end end
    need(items[PACKED] and items[OPEN] and items[USED], "les trois objets du parachute")
    need(items[PACKED] and items[PACKED].keys.BodyLocation == "base:back" and items[PACKED].keys.ItemType == "base:clothing", "Parachute : vêtement porté au dos")
    need(items[USED] and items[USED].keys.ItemType == "base:normal" and not items[USED].keys.BodyLocation, "ParachuteUsed : objet normal, pas porté")
    -- 0.1.6 : un ClothingItem à KP. Le jeu relie chaque ClothingItem à UN seul objet, le dernier lu
    -- (ScriptManager.createClothingItemMap) : avec Bag_ALICEpack, les zombies au sac ALICE lâchaient un parachute.
    local CI = "KP_ParachutePack"
    for _, it in ipairs({ PACKED, OPEN }) do
        local ci = items[it] and items[it].keys.ClothingItem
        need(ci == CI, it .. " : ClothingItem = " .. CI .. " (trouvé " .. tostring(ci) .. ")")
    end
    local ciPath = media .. "/clothing/clothingItems/" .. CI .. ".xml"
    local gtPath = media .. "/fileGuidTable.xml"
    if U.exists(ciPath) and U.exists(gtPath) then
        local x, gt = U.readFile(ciPath), U.readFile(gtPath)
        local guid = x:match("<m_GUID>([%x%-]+)</m_GUID>")
        need(guid and #guid == 36, CI .. ".xml : un GUID")
        need(guid and gt:match("<path>media/clothing/clothingItems/" .. CI .. "%.xml</path>%s*<guid>" .. guid:gsub("%-", "%%-") .. "</guid>"),
            "fileGuidTable.xml : le chemin de " .. CI .. ".xml avec le même GUID")
        need(guid ~= "8b3f943c-e903-431b-bf8d-8f2eb86c9ef3", CI .. " : pas le GUID du sac ALICE du jeu")
        need(x:match("<m_MaleModel>skinned\\backpacks\\m_alice_pack</m_MaleModel>") and x:match("<textureChoices>clothes\\bag\\alicepack_green</textureChoices>"),
            CI .. ".xml : maillage et texture du sac ALICE du jeu (même aspect)")
        local gameGT = S.GAME .. "/media/fileGuidTable.xml"
        if guid and U.exists(gameGT) then need(not U.readFile(gameGT):find(guid, 1, true), CI .. " : GUID déjà pris par le jeu") end
    else
        need(false, CI .. ".xml ou fileGuidTable.xml manque")
    end
    -- 0.1.7 : le numéro écrit dans console.txt (KP.VERSION) suit mod.info (il était resté à 0.1.4 en 0.1.5 et 0.1.6)
    local infoPath, corePath = media:gsub("/media$", "") .. "/mod.info", media .. "/lua/shared/KnoxParachute/KP_Core.lua"
    if U.exists(infoPath) and U.exists(corePath) then
        local mv = U.readFile(infoPath):match("modversion=([%d%.]+)")
        local cv = U.readFile(corePath):match('KP%.VERSION = "([%d%.]+)"')
        need(mv and cv == mv, "KP.VERSION (" .. tostring(cv) .. ") = modversion de mod.info (" .. tostring(mv) .. ")")
    else
        need(false, "mod.info ou KP_Core.lua manque")
    end
    -- recettes
    local sew, repack = recipes.KP_SewParachute, recipes.KP_RepackParachute
    need(sew and repack, "les deux recettes")
    local gameItems = S.gameItems()
    local function inputsOf(r)
        for _, s in ipairs(r.sub) do if s.kind == "inputs" then return s.lines end end
        return {}
    end
    local function outputsOf(r)
        for _, s in ipairs(r.sub) do if s.kind == "outputs" then return s.lines end end
        return {}
    end
    for name, r in pairs(recipes) do
        for _, line in ipairs(inputsOf(r)) do
            need(line:match("^item %d+ ") and line:match(",$"), name .. " : entrée mal écrite : " .. line)
            local list = line:match("%[(.-)%]")
            if list and not line:match("tags%[") then
                for raw in list:gmatch("[^;]+") do
                    local id = raw:gsub("^%d+:", "")
                    if id:match("^KnoxParachute%.") then need(items[id], name .. " : objet inconnu " .. id)
                    elseif gameItems then need(gameItems[id], name .. " : objet du jeu inconnu " .. id) end
                end
            end
        end
        for _, line in ipairs(outputsOf(r)) do
            local id = line:match("^item %d+ ([%w_%.]+),$")
            need(id and items[id], name .. " : sortie inconnue " .. tostring(line))
        end
    end
    need(sew and sew.keys.SkillRequired == "Tailoring:4" and sew.keys.Tags == "AnySurfaceCraft" and sew.keys.time == "600", "couture : Couture 4, sur une surface, 60 s")
    local backpacks = 0
    for _, line in ipairs(sew and inputsOf(sew) or {}) do
        if line:match("Bag_") then
            for _ in line:gmatch("Base%.Bag_[%w_]+") do backpacks = backpacks + 1 end
            need(line:match("flags%[IsEmpty;IsNotWorn%]"), "sac : flags[IsEmpty;IsNotWorn]")
        end
    end
    need(backpacks == 15, "15 sacs à dos acceptés (trouvé " .. backpacks .. ")")
    need(repack and repack.keys.SkillRequired == "Tailoring:2", "repliage : Couture 2")
    need(repack and #inputsOf(repack) == 1 and inputsOf(repack)[1]:match("ParachuteUsed"), "repliage : seulement la voile en vrac (aucun matériau)")
    -- repliage : l'action du jeu pour remballer une tente (PutInBag), sans pièce de métal en main (revue 0.1.0 § 10)
    need(repack and repack.keys.timedAction == "PutInBag", "repliage : timedAction = PutInBag (trouvé " .. tostring(repack and repack.keys.timedAction) .. ")")
    local ta = S.GAME .. "/media/scripts/generated/timedactions.txt"
    if U.exists(ta) then
        local src = U.readFile(ta)
        for _, r in pairs(recipes) do
            local name = r.keys.timedAction
            local body = name and src:match("timedAction%s+" .. name .. "%s*(%b{})")
            need(body, "action « " .. tostring(name) .. " » absente de timedactions.txt du jeu")
            if body and r == repack then need(not body:match("Metal"), "repliage : l'action " .. name .. " met une pièce de métal en main") end
        end
    end
    -- voile 3D : un modèle et un objet caché par image, fichiers présents
    local env = { KnoxParachute = nil }
    local chunk = loadfile(o.root .. "/shared/KnoxParachute/KP_CanopyData.lua", "t", env)
    chunk()
    local D = env.KnoxParachute.CANOPY
    for _, list in ipairs({ D.open, D.breathe }) do
        for _, n in ipairs(list) do
            need(models["KnoxParachute." .. n] and items["KnoxParachute." .. n], "voile : modèle et objet " .. n)
            need(U.exists(media .. "/models_X/KnoxParachute/" .. n .. ".glb"), "fichier " .. n .. ".glb")
            for _, d in ipairs(D.dirs) do
                need(U.exists(media .. "/textures/KnoxParachute/KP_Canopy2D_" .. n:sub(11) .. "_" .. d .. ".png"), "image 2D " .. n .. " " .. d)
            end
        end
    end
    need(U.exists(media .. "/textures/KnoxParachute/KP_Canopy.png"), "texture de la voile")
    for _, it in pairs(items) do
        local icon = it.keys.Icon
        if icon then need(U.exists(media .. "/textures/Item_" .. icon .. ".png"), "icône Item_" .. icon .. ".png") end
    end
    -- sons
    for _, n in ipairs({ "KP_Open", "KP_Wind", "KP_Land" }) do
        need(soundsDef[n], "son " .. n)
        need(U.exists(media .. "/sound/" .. n .. ".wav"), "fichier " .. n .. ".wav")
    end
    need(soundsDef.KP_Wind and soundsDef.KP_Wind.keys.loop == "true", "KP_Wind en boucle")
    -- traductions : FR et EN, puis (décembre 2026) ES (copié dans ES_MX et ES_CL), PTBR, RU, CN ; chaque langue a
    -- les mêmes clés que EN, fichier par fichier, et un Mod.json (description du mod.info) hors FR et EN
    local LANGS = { "FR", "EN", "ES", "ES_MX", "ES_CL", "PTBR", "RU", "CN" }
    local EN = {}
    for _, f in ipairs({ "ItemName", "Tooltip", "Recipes", "Sandbox", "UI", "IG_UI" }) do
        EN[f] = S.readJsonStrings(o.root .. "/shared/Translate/EN/" .. f .. ".json")
    end
    for _, lang in ipairs(LANGS) do
        for f, ref in pairs(EN) do
            local path = o.root .. "/shared/Translate/" .. lang .. "/" .. f .. ".json"
            if U.exists(path) then
                local tr = S.readJsonStrings(path)
                for k in pairs(ref) do need(tr[k], lang .. "/" .. f .. " : clé absente " .. k) end
                for k in pairs(tr) do need(ref[k], lang .. "/" .. f .. " : clé absente en EN " .. k) end
            end
        end
        if lang ~= "FR" and lang ~= "EN" then
            local mod = o.root .. "/shared/Translate/" .. lang .. "/Mod.json"
            need(U.exists(mod) and U.readFile(mod):find('"description"', 1, true), lang .. " : Mod.json avec la description")
        end
    end
    for _, lang in ipairs(LANGS) do
        local T = {}
        for _, f in ipairs({ "ItemName", "Tooltip", "Recipes", "Sandbox", "UI", "IG_UI" }) do
            local path = o.root .. "/shared/Translate/" .. lang .. "/" .. f .. ".json"
            if U.exists(path) then for k, v in pairs(S.readJsonStrings(path)) do T[k] = v end else table.insert(errs, lang .. " : " .. f .. ".json manque") end
        end
        for _, id in ipairs({ PACKED, OPEN, USED }) do need(T[id], lang .. " : nom de " .. id) end
        for name in pairs(recipes) do need(T[name], lang .. " : nom de la recette " .. name) end
        for _, it in pairs(items) do if it.keys.Tooltip then need(T[it.keys.Tooltip], lang .. " : " .. it.keys.Tooltip) end end
        local so = U.readFile(media .. "/sandbox-options.txt")
        for tr in so:gmatch("translation%s*=%s*([%w_]+)") do
            need(T["Sandbox_" .. tr] and T["Sandbox_" .. tr .. "_tooltip"], lang .. " : option " .. tr)
        end
        need(T.Sandbox_KnoxParachute, lang .. " : page des options")
        for _, k in ipairs({ "UI_KP_ModOptions", "UI_KP_KeyOpen", "IGUI_KP_Opened", "IGUI_KP_TooLow", "IGUI_KP_Landed",
                             "IGUI_KP_NotFalling", "IGUI_KP_NoParachute", "IGUI_KP_Refused", "IGUI_KP_PutDown" }) do
            need(T[k], lang .. " : " .. k)
        end
        -- le jeu vouvoie le joueur (0.1.5) : aucun « tu, te, toi, ton, ta, tes, t' » dans les textes français
        if lang == "FR" then
            for k, v in pairs(T) do
                local low = " " .. v:lower():gsub("<br>", " ") .. " "
                for _, w in ipairs({ "tu", "te", "toi", "ton", "ta", "tes" }) do
                    need(not low:find("[%s%p]" .. w .. "[%s%p]"), "FR : " .. k .. " tutoie le joueur (" .. w .. ")")
                end
                need(not low:find("[%s%p]t'"), "FR : " .. k .. " tutoie le joueur (t')")
            end
        end
    end
    -- nœuds d'animation : pose sous la voile = image fixe de Bob_Idle_BarbellPress02 (bras tendus au-dessus de la
    -- tête), choisie par la variable KP_CanopyGrip, dans les états principaux et dans les sous-états des mains
    -- (un objet tenu ne doit pas rabaisser un bras : maskingleft / maskingright, test en jeu 0.1.1)
    local ANIM = "Bob_Idle_BarbellPress02"
    local core = U.readFile(o.root .. "/shared/KnoxParachute/KP_Core.lua")
    need(core:match('KP%.GRIP_VAR = "KP_CanopyGrip"'), "KP_Core.lua : KP.GRIP_VAR = \"KP_CanopyGrip\"")
    local nodes = {
        { "idle/KP_Canopy.xml" }, { "movement/KP_CanopyMove.xml" }, { "falling/KP_CanopyFall.xml" },
        { "maskingleft/KP_CanopyMaskL.xml", "Bip01_L_Clavicle", "Bip01_Prop2" },
        { "maskingright/KP_CanopyMaskR.xml", "Bip01_R_Clavicle", "Bip01_Prop1" },
    }
    for _, nd in ipairs(nodes) do
        local f = nd[1]
        local path = media .. "/AnimSets/player/" .. f
        if U.exists(path) then
            local x = U.readFile(path)
            need(x:match("<m_Name>KP_Canopy</m_Name>%s*<m_Type>BOOL</m_Type>%s*<m_Value>true</m_Value>")
                and x:match("<m_AnimName>" .. ANIM .. "</m_AnimName>")
                and x:match("<m_TrackTimeToVariable>KP_CanopyGrip</m_TrackTimeToVariable>")
                and x:match("<m_ConditionPriority>10</m_ConditionPriority>"), f .. " : condition KP_Canopy, priorité 10, " .. ANIM .. " fixée par KP_CanopyGrip")
            for body in x:gmatch("<!%-%-(.-)%-%->") do
                need(not body:find("--", 1, true), f .. " : « -- » dans un commentaire XML (interdit en XML)")
            end
            if nd[2] then
                need(x:match("<boneName>Bip01</boneName>%s*<weight>0%.00</weight>") and x:match("<boneName>" .. nd[2] .. "</boneName>")
                    and x:match("<boneName>" .. nd[3] .. "</boneName>") and x:match("<m_Priority>10</m_Priority>"),
                    f .. " : os du bras (" .. nd[2] .. ", " .. nd[3] .. ", Bip01 à 0) et m_Priority 10 comme les nœuds du jeu")
            else
                need(x:match("hideEquippedHandL") and x:match("hideEquippedHandR"), f .. " : objets tenus cachés")
            end
        else table.insert(errs, f .. " manque") end
    end
    if S.gameFile("media/anims_X/Bob/" .. ANIM .. ".x") == false and gameItems then table.insert(errs, ANIM .. " absente du jeu") end
    if S.gameFile("media/AnimSets/player/maskingleft/holdingbagleft.xml") == false and gameItems then table.insert(errs, "sous-état maskingleft absent du jeu") end
    if #errs > 0 then error("scripts : " .. table.concat(errs, " | "), 0) end
    print(string.format("   | %d objets, %d recettes (%d sacs acceptés), %d sons, %d modèles de voile%s", (function() local n = 0; for _ in pairs(items) do n = n + 1 end return n end)(),
        2, backpacks, 3, #D.open + #D.breathe, gameItems and " ; objets du jeu vérifiés dans ses scripts 42.22" or " (jeu absent : objets Base. non vérifiés)"))
end }

return SC
