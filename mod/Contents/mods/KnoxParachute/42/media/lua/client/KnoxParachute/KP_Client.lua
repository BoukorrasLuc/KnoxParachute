-- Knox Parachute : le parachute du joueur de CETTE machine (ouverture, descente, pilotage, atterrissage).
--
-- Comment le jeu fait tomber un personnage (recherche docs/recherche/01_chute_et_atterrissage.md § 1) :
-- à chaque image, IsoGameCharacter.updateFalling ajoute la gravité à sa vitesse de chute (lastFallSpeed),
-- le fait descendre d'autant, et quand il touche le sol, appelle DoLand(vitesse) : au-dessus de 1,871
-- étage/s c'est une « chute » (animation, puis dégâts au-dessus de 2,236). Et l'ordre dans une image est :
--     OnPlayerUpdate (le Lua des mods)  →  updateFalling (la chute du jeu)  →  OnTick (le Lua des mods)
--
-- L'idée du mod (recherche 01 § 2.1, la plus propre) : sous la voile, dans OnPlayerUpdate, donc JUSTE
-- AVANT updateFalling, on plafonne lastFallSpeed à ~1,3 étage/s. Le jeu fait descendre le personnage
-- lui-même, trouve lui-même le sol (escaliers, toits…) ; la vitesse ne dépasse jamais 1,871 : pas
-- d'animation de chute, pas de dégâts. On ne déplace jamais le personnage en hauteur nous-mêmes, sauf au
-- tout dernier moment : quand les pieds sont à quelques centimètres du sol, on les pose dessus (vitesse
-- 0), si bien que le jeu « atterrit » à vitesse nulle, quelle que soit la cadence d'images.
--
-- Pilotage : les touches de déplacement du jeu (lues avec isKeyDown, touche principale et touche de
-- secours) font glisser le personnage ; ses déplacements normaux sont bloqués (setBlockMovement(true),
-- sinon il « marcherait en l'air »). Sans touche, la voile avance doucement droit devant (comme un vrai
-- parachute). Le personnage regarde dans le sens de la glissade.
-- Le mod le déplace lui-même (setX / setY) et teste lui-même les murs À SA HAUTEUR (Client.slide). Le
-- déplacement du jeu (moveUnmodded) ne convient pas en l'air : le jeu teste les murs de la case qui
-- existe SOUS le personnage (le sol, ou un toit plus bas : IsoMovingObject.setCurrentSquareFromPosition
-- descend jusqu'à la première case qui existe), et il bloque tout pas qui change cette case de plus d'un
-- étage (IsoGridSquare.testCollideAdjacent : |dz| > 1). Sous la voile, cela faisait des murs invisibles
-- dans le ciel (clôture du rez-de-chaussée, bord d'un toit plus bas, bord de l'eau). Revue de la 0.1.0, § 1.
--
-- Pose : la variable d'animation KP_Canopy = vrai fait jouer les nœuds du mod (media/AnimSets/player/*/
-- KP_Canopy*.xml : les deux bras tendus au-dessus de la tête, mains sur les élévateurs, à la place de la chute
-- ou de l'attente ; aussi dans maskingleft / maskingright, pour qu'un objet tenu ne rabaisse pas un bras).
-- C'est une image fixe d'une animation du jeu, choisie par KP_CanopyGrip (KP.setCanopyPose, KP_Core.lua).
--
-- Multijoueur (docs/plan.md) : ce jeu décide de la descente (comme la position d'un joueur, qui est
-- toujours décidée par son propre jeu) et prévient le serveur (KP.toServer) : « open » à l'ouverture,
-- « pos » 5 fois par seconde, « land » à l'atterrissage. Le serveur change l'objet porté et protège sa
-- copie du joueur (KP_Server.lua). En solo, ces « messages » sont des appels directs.

require "PZAPI/ModOptions"
require "KnoxParachute/KP_Core"
require "KnoxParachute/KP_Net"

local KP = KnoxParachute
KP.Client = KP.Client or {}
local Client = KP.Client

local POS_MS = 200              -- multijoueur : position envoyée au serveur toutes les 200 ms
local LAND_H = 0.04             -- à 4 cm du sol (en étages : 0,04 × 2,45 m ≈ 10 cm), on pose les pieds
local CHECK_MS = 500            -- vérifications lentes (objet porté, pose) toutes les 0,5 s
local REJOIN_MS = 10000         -- après une reconnexion en l'air : 10 s pour reposer le personnage au sol
local COLLAPSE_MS = 480         -- après l'atterrissage, la voile retombe (images d'ouverture à l'envers)
local WATER_H = 4.0             -- à moins de 4 étages du sol, on évite d'atterrir dans l'eau
local WATER_R = 8               -- ... en cherchant la terre à moins de 8 cases
local MP_LAND_RETRY_MS = 3000   -- multijoueur : « land » renvoyé au plus toutes les 3 s si l'objet ne change pas
local SWAP_WAIT_MS = 5000       -- multijoueur : la voile ouverte doit être sur le dos 5 s au plus après l'ouverture
local REFUSED_KEY_MS = 3000     -- après un refus du serveur : la touche n'ouvre de nouveau qu'après 3 s
local CLOSE_H = 0.3             -- pilotage : à moins de 0,3 étage au-dessus d'un étage, ses murs comptent aussi
local RAIL_H = 0.45             -- une rambarde (environ 1 m) arrête le parachutiste à moins de 0,45 étage au-dessus de son sol
local WALL_GAP = 0.02           -- arrêté par un mur : on s'arrête à 2 cm de lui

-- Touche d'ouverture (Options > Mods > Knox Parachute). K est libre dans le jeu 42.22 (keyBinding.lua :
-- aucune action du jeu n'utilise K).
local options = PZAPI.ModOptions:create("KnoxParachute", getText("UI_KP_ModOptions"))
Client.keyOpen = options:addKeyBind("open", getText("UI_KP_KeyOpen"), Keyboard.KEY_K, getText("UI_KP_KeyOpen_tooltip"))

Client.c = nil                  -- la voile ouverte de ce joueur (nil = pas de voile) : voir Client.open
Client.collapse = nil           -- voile qui retombe après l'atterrissage : { x, y, z, hx, hy, at }
-- numéro des voiles de ce joueur (pour ses messages au serveur) : part de l'heure, pour ne pas
-- recommencer à 1 après une reconnexion
Client.q = math.floor(getTimestampMs() / 1000) % 100000 * 10
Client.rejoinUntil = nil
Client.createdAt = nil
Client.checkAt = 0
Client.landSentAt = -1e12
Client.refused = nil            -- { at } : le serveur a refusé l'ouverture (plus d'ouverture automatique avant le sol)
Client.stats = { frames = 0, maxV = 0, maxImpactRisk = 0, minH = 99 }

local function now() return getTimestampMs() end

local function isMine(player)
    return player ~= nil and player:isLocalPlayer() and player:getPlayerNum() == 0
end

-- Durée de l'image en cours, en secondes, telle que le jeu l'utilise pour la chute (GameTime.getTimeDelta,
-- recherche 01 § 1.1). Pas bornée : si une image dure longtemps (le jeu rame), le jeu fera tomber le
-- personnage d'autant ; le plafond de vitesse et la pose au sol doivent le savoir.
local function frameDt()
    local gt = getGameTime()
    local dt = gt and gt:getTimeDelta() or 0
    if dt ~= dt or dt < 0 then dt = 0 end
    return dt
end

-- ---------------------------------------------------------------- peut-on ouvrir ?
-- manual = touche du joueur (au moins 1,5 étage de vide), sinon ouverture automatique (2 étages).
-- Si le personnage tombe déjà vite, il faut plus de hauteur : l'ouverture le freine en environ 0,5 s.
function Client.canOpen(player, manual)
    if not player or player:isDead() then return false, nil end
    if player:getVehicle() or player:isClimbing() then return false, nil end
    if not KP.wearsPacked(player) then return false, "IGUI_KP_NoParachute" end
    local v = player:getLastFallSpeed()
    local falling = player:isbFalling() or v >= (manual and 0.5 or KP.FALL_SPEED)
    if not falling then return false, "IGUI_KP_NotFalling" end
    local h = player:getHeightAboveFloor()
    local need = (manual and KP.OPEN_MIN_H or KP.AUTO_MIN_H) + math.max(0, v - KP.descentSpeed()) * KP.OPEN_TAU * 1.2
    if h < need then return false, "IGUI_KP_TooLow", h end
    return true, nil, h
end

-- ---------------------------------------------------------------- ouvrir
local function lockPose(player, on)
    KP.setCanopyPose(player, on)               -- KP_Canopy (+ KP_CanopyGrip : image fixe de la pose), KP_Core.lua
    player:setBlockMovement(on)
end

-- how = "auto", "key" ou "resume" (partie chargée avec la voile ouverte).
function Client.open(player, how, h)
    Client.q = Client.q + 1
    local hx, hy = player:getForwardDirectionX(), player:getForwardDirectionY()
    if hx * hx + hy * hy < 1e-6 then hx, hy = 1, 0 end
    local vc = KP.descentSpeed()
    local t = now()
    Client.c = { phase = how == "resume" and "open" or "opening", vc = vc, q = Client.q, t0 = t, how = how,
                 vx = 0, vy = 0, hx = hx, hy = hy, s = 0, sentAt = 0, wind = nil, z0 = player:getZ(),
                 checkAt = 0, water = nil, waterAt = 0, maxV = 0 }
    if how == "resume" then Client.c.t0 = t - 1000 end            -- déjà ouverte : pas d'animation d'ouverture
    Client.collapse = nil
    lockPose(player, true)
    player:stopPlayerVoiceSound("DeathFall")   -- le cri de chute que le jeu lance au-dessus de 1,5 étage
    player:getModData().KP_open = true
    local x, y, z = player:getX(), player:getY(), player:getZ()
    if how ~= "resume" then
        KP.playAt("KP_Open", x, y, z)
        HaloTextHelper.addGoodText(player, getText("IGUI_KP_Opened"))
    end
    -- f = vitesse de chute au moment d'ouvrir : le serveur, dont la copie du joueur est en retard (et à
    -- l'étage entier), en déduit de combien d'étages elle peut être au-dessus de nous (KP_Server.lua, plausible)
    KP.toServer("open", { q = Client.q, x = x, y = y, z = z, v = vc, f = player:getLastFallSpeed(),
                          r = (how == "resume") or nil })
    KP.log(string.format("canopy open (%s) at %.1f,%.1f z=%.2f, %.2f levels above the floor, fall speed %.2f, descent %.2f lv/s",
        how, x, y, z, h or player:getHeightAboveFloor(), player:getLastFallSpeed(), vc))
end

-- ---------------------------------------------------------------- fermer
local function finish(player)
    local c = Client.c
    Client.c = nil
    if c then c.wind = KP.loopStop(c.wind) end
    if player then
        lockPose(player, false)
        player:getModData().KP_open = nil
    end
    return c
end

-- Atterrissage réussi (ou chute finie pendant l'ouverture : why = "hard").
function Client.land(player, why)
    local c = finish(player)
    if not c then return end
    local x, y, z = player:getX(), player:getY(), player:getZ()
    Client.collapse = { x = x, y = y, z = z, hx = c.hx, hy = c.hy, at = now() }
    KP.playAt("KP_Land", x, y, z)
    -- (atterrissage dur pendant l'ouverture : la chute du jeu, pas de « réussi »)
    if why ~= "hard" then HaloTextHelper.addGoodText(player, getText("IGUI_KP_Landed")) end
    Client.landSentAt = now()
    KP.toServer("land", { q = c.q, x = x, y = y, z = z })
    KP.log(string.format("landed (%s) at %.1f,%.1f z=%.2f after %.1f s, max fall speed under canopy %.2f (game threshold 1.871)",
        why, x, y, z, (now() - c.t0) / 1000, c.maxV))
end

-- Voile fermée sans atterrissage (mort, refus du serveur).
function Client.abort(player, why, tell)
    local c = finish(player)
    if not c then return end
    if tell then KP.toServer("abort", { q = c.q, why = why }) end
    KP.log("canopy closed: " .. tostring(why))
end

-- ---------------------------------------------------------------- pilotage
-- Une touche de déplacement du jeu est-elle enfoncée ? Sa touche principale ou sa touche de secours
-- (Options > Touches : deux touches par action ; Core.getAltKey, 0 = aucune).
local function moveKeyDown(core, name)
    if isKeyDown(core:getKey(name)) then return true end
    local alt = core:getAltKey(name)
    return alt ~= nil and alt ~= 0 and isKeyDown(alt)
end

-- Touches de déplacement du jeu → direction dans le monde (avant = haut de l'écran = nord-ouest).
local function steerInput()
    local core = getCore()
    local ix, iy = 0, 0
    if moveKeyDown(core, "Forward") then ix, iy = ix - 1, iy - 1 end
    if moveKeyDown(core, "Backward") then ix, iy = ix + 1, iy + 1 end
    if moveKeyDown(core, "Left") then ix, iy = ix - 1, iy + 1 end
    if moveKeyDown(core, "Right") then ix, iy = ix + 1, iy - 1 end
    local l = math.sqrt(ix * ix + iy * iy)
    if l < 0.01 then return nil end
    return ix / l, iy / l
end

-- La case de sol sous (x, y) à l'étage fz est-elle de l'eau ?
local function isWater(x, y, fz)
    local sq = getCell():getGridSquare(math.floor(x), math.floor(y), fz)
    return sq ~= nil and sq:isWaterSquare()
end

-- Près du sol au-dessus de l'eau (on risquerait d'y rester coincé, recherche 01 § 4) : la terre la plus
-- proche (à moins de 8 cases), vers laquelle la voile glisse toute seule. nil s'il n'y a que de l'eau.
local function landAway(x, y, fz)
    local cell = getCell()
    local best, bestD = nil, 1e9
    for dy = -WATER_R, WATER_R do
        for dx = -WATER_R, WATER_R do
            local d = dx * dx + dy * dy
            if d < bestD and d <= WATER_R * WATER_R then
                local sq = cell:getGridSquare(math.floor(x) + dx, math.floor(y) + dy, fz)
                if sq and not sq:isWaterSquare() and sq:TreatAsSolidFloor() then
                    best, bestD = { x = math.floor(x) + dx + 0.5, y = math.floor(y) + dy + 0.5 }, d
                end
            end
        end
    end
    return best
end

-- ---------------------------------------------------------------- murs à la hauteur du parachutiste
-- Un mur entre la case (x0, y0) et sa voisine (x1, y1), à l'étage z ? (Voisines par un côté : un pas
-- en x OU en y.) Les deux cases existent : le jeu répond (IsoGridSquare.isBlockedTo : mur, fenêtre
-- fermée, porte fermée, sur l'un ou l'autre bord). Une seule existe (une façade à la limite d'un morceau
-- de carte : le jeu ne crée en hauteur que les cases qui ont quelque chose, et leurs voisines du même
-- morceau, IsoCell.PlaceLot) : les murs du jeu sont posés sur le bord nord ou ouest d'une case
-- (getWall(true) = nord, getWall(false) = ouest), on regarde le bon bord de celle qui existe. Aucune des
-- deux : de l'air, rien ne bloque.
local function wallBetween(cell, x0, y0, x1, y1, z, rail)
    local a = cell:getGridSquare(x0, y0, z)
    local b = cell:getGridSquare(x1, y1, z)
    if a and b then
        if a:isBlockedTo(b) then return true end
        -- une rambarde (ou une clôture) n'arrête que s'il est juste au-dessus du sol de cet étage
        return rail and a:isHoppableTo(b)
    end
    if a then
        if x1 < x0 then return a:getWall(false) ~= nil end         -- vers l'ouest : bord ouest de a
        if y1 < y0 then return a:getWall(true) ~= nil end          -- vers le nord : bord nord de a
        return false
    end
    if b then
        if x1 > x0 then return b:getWall(false) ~= nil end         -- vers l'est : bord ouest de b
        if y1 > y0 then return b:getWall(true) ~= nil end          -- vers le sud : bord nord de b
    end
    return false
end

-- Peut-on passer de la case (x0, y0) à sa voisine (x1, y1) à la hauteur z (en étages, décimale) ?
-- On teste l'étage où sont ses pieds (floor(z)) ; s'il est à moins de CLOSE_H au-dessus de cet étage et
-- que la case d'arrivée n'y a pas de sol (il va descendre dans l'étage du dessous), aussi l'étage du
-- dessous : sinon il passerait au-dessus d'un mur pour se retrouver derrière lui un instant plus tard.
local function canPass(cell, x0, y0, x1, y1, z)
    local zi = math.floor(z)
    local above = z - zi
    if wallBetween(cell, x0, y0, x1, y1, zi, above < RAIL_H) then return false end
    if above < CLOSE_H and zi >= 1 then
        local dest = cell:getGridSquare(x1, y1, zi)
        if not (dest and dest:TreatAsSolidFloor()) and wallBetween(cell, x0, y0, x1, y1, zi - 1, false) then
            return false
        end
    end
    return true
end

-- Glissade d'un pas (dx, dy) en cases : le mod déplace lui-même le personnage (setX / setY), une
-- direction après l'autre (on glisse le long d'un mur). Pourquoi setX marche : le jeu note l'ancienne
-- position (setLastX) APRÈS OnPlayerUpdate (IsoGameCharacter.updateInternal@504), et quand son propre
-- test de collision (fait sur les cases du sol, voir l'en-tête) refuse un pas, il ramène le personnage
-- à cette « ancienne » position (IsoMovingObject.postupdate@736-746 : setNextX(getLastX())), c'est-à-dire
-- là où on l'a mis. Renvoie bx, by : vrai si un mur a arrêté le pas en x (en y).
-- Le pas est petit (2,5 cases/s au plus : 0,25 case pour l'image la plus longue comptée) : une case au plus.
function Client.slide(player, dx, dy)
    local cell = getCell()
    local x, y, z = player:getX(), player:getY(), player:getZ()
    local bx, by = false, false
    local nx = x + dx
    local fx, fnx = math.floor(x), math.floor(nx)
    if fnx ~= fx then
        if canPass(cell, fx, math.floor(y), fnx, math.floor(y), z) then
            player:setX(nx)
        else
            bx = true
            -- arrêté contre le mur, à WALL_GAP de lui
            player:setX(dx > 0 and (fx + 1 - WALL_GAP) or (fx + WALL_GAP))
        end
    elseif dx ~= 0 then
        player:setX(nx)
    end
    x = player:getX()
    local ny = y + dy
    local fy, fny = math.floor(y), math.floor(ny)
    if fny ~= fy then
        if canPass(cell, math.floor(x), fy, math.floor(x), fny, z) then
            player:setY(ny)
        else
            by = true
            player:setY(dy > 0 and (fy + 1 - WALL_GAP) or (fy + WALL_GAP))
        end
    elseif dy ~= 0 then
        player:setY(ny)
    end
    return bx, by
end

-- ---------------------------------------------------------------- rester visible en l'air
-- Le jeu ne dessine un personnage que si SA CASE est à l'écran (FBORenderCell.renderPlayer, jeu 42.22.2 :
-- getCurrentSquare() non nil, puis isOnScreen() → IsoGridSquare.IsOnScreen, calculé à l'étage de la CASE et
-- pas à celui du personnage, puis getLightInfo non nil). Au-dessus de la rue, il n'existe pas de case à
-- son étage : sa case est celle du sol (IsoMovingObject.setCurrentSquareFromPosition descend jusqu'à la
-- première case qui existe), placée à l'écran autant d'étages plus bas. La caméra suit le personnage :
-- au-dessus de 4 étages environ (selon le zoom), la case du sol sort de l'écran et le jeu ne dessine plus
-- le personnage, seulement la voile (test en jeu de la 0.1.3 : invisible de z = 8,6 à 4 environ).
-- On crée donc des cases vides (sans sol) autour de lui, à son étage et à celui du dessous (prêtes avant
-- qu'il y descende : le jeu a le temps de calculer leur lumière), avec createNewGridSquare comme le jeu quand
-- on construit en hauteur, et comme KP_View.lua pour les autres parachutistes. Une case sans sol ne l'arrête
-- pas : le jeu cherche le sol plus bas (IsoGameCharacter.getHeightAboveFloor), comme pour les cases d'air qui
-- entourent chaque immeuble. Les murs à sa hauteur restent vus (Client.slide : deux cases qui existent →
-- isBlockedTo). Sous ces cases, la colonne est remplie jusqu'à l'étage 1 (KP.fillBelow, 0.1.9).
local SHOW_R = 1                -- cases créées autour de lui : 3 × 3, à son étage et à celui du dessous
function Client.keepVisible(player)
    local zi = math.floor(player:getZ())
    if zi < 1 then return end
    local cell = getCell()
    if not cell then return end
    local fx, fy = math.floor(player:getX()), math.floor(player:getY())
    local made = 0
    for lz = math.max(1, zi - 1), zi do
        for dx = -SHOW_R, SHOW_R do
            for dy = -SHOW_R, SHOW_R do
                local sq = cell:getGridSquare(fx + dx, fy + dy, lz)
                if sq == nil then
                    sq = cell:createNewGridSquare(fx + dx, fy + dy, lz, true)
                    if sq then made = made + 1 end
                end
                -- 0.1.9 : la colonne en dessous jusqu'à l'étage 1, sinon le jeu prend ces cases pour un plafond
                -- et ne dessine plus le sol dessous (taches noires, voir KP.fillBelow)
                if sq then made = made + KP.fillBelow(cell, fx + dx, fy + dy, lz) end
            end
        end
    end
    if made > 0 then Client.stats.squares = (Client.stats.squares or 0) + made end
end

-- ---------------------------------------------------------------- à chaque image, AVANT la chute du jeu
function Client.control(player)
    local c = Client.c
    local dt = frameDt()
    if dt <= 0 then return end
    Client.keepVisible(player)
    -- 1) vitesse de chute plafonnée (voir l'en-tête). Ce qu'on lit (v) est la vitesse laissée par le jeu à
    -- l'image précédente ; juste après nous, le jeu y ajoutera g × dt. Sous la voile ouverte, on la remet
    -- à « cap » : le jeu la porte à cap + g × dt, toujours sous 1,75 (KP.capFor).
    local v = player:getLastFallSpeed()
    if v > c.maxV then c.maxV = v end
    local cap = KP.capFor(c.vc, dt)
    if c.phase == "opening" then
        -- ouverture : l'écart entre la vitesse et celle de la voile fond de moitié environ toutes les
        -- 0,1 s (en tenant compte de la gravité que le jeu va rajouter, sinon il ne fondrait jamais)
        local excess = v - (cap + KP.G * dt)
        if excess > 0.05 then
            v = cap + excess * math.exp(-dt / KP.OPEN_TAU)
        else
            v = math.min(v, cap)
            c.phase = "open"
            KP.log(string.format("canopy fully open after %d ms, z=%.2f", now() - c.t0, player:getZ()))
        end
    elseif v > cap then
        v = cap
    end
    player:setLastFallSpeed(v)
    player:setFallTime(v / KP.G)
    local h = player:getHeightAboveFloor()
    if h < Client.stats.minH then Client.stats.minH = h end
    -- 1 bis) ouverture trop basse (ou image très longue) : le jeu va poser le personnage DANS CETTE IMAGE
    -- avec une vraie chute (même calcul que IsoGameCharacter.updateFalling : impact = v + g·dt·(h/dz)).
    -- On lui rend la pose tout de suite, avant sa chute : sinon le nœud d'animation du mod dans l'état
    -- « falling » a déjà mis bLandAnimFinished à vrai, et l'état passe tout droit à « idle »
    -- (actiongroups/player/falling/to_idle.xml) : personnage debout, blessé, sans l'animation de chute ni
    -- la mise à genoux du jeu. On efface bLandAnimFinished comme le jeu en entrant dans la chute
    -- (PlayerFallingState.enter). Revue de la 0.1.0, § 9.
    if c.phase == "opening" and not c.hard then
        local dz = v * dt + 0.5 * KP.G * dt * dt
        if dz >= h and v + KP.G * dt * (h / math.max(dz, 1e-6)) >= KP.FALL_SPEED then
            c.hard = true
            lockPose(player, false)
            player:clearVariable("bLandAnimFinished")
            KP.log(string.format("hard landing during the opening (%.2f levels above the floor, fall speed %.2f): pose handed back to the game", h, v))
        end
    end
    -- 2) atterrissage : les pieds à quelques centimètres du sol → posés dessus, vitesse nulle
    -- le jeu va la faire descendre de v·dt + ½·g·dt² au plus : avec 1,5 fois plus de marge, c'est toujours
    -- nous qui posons les pieds, jamais sa propre chute (son « atterrissage » se fait alors à vitesse nulle)
    local step = (v * dt + 0.5 * KP.G * dt * dt) * 1.5
    if c.phase == "open" and h <= math.max(LAND_H, step) then
        local z = player:getZ() - math.max(0, h)
        player:setZ(z)
        player:setLastZ(z)
        player:setLastFallSpeed(0)
        player:setFallTime(0)
        if player:isbFalling() then player:setbFalling(false) end
        Client.land(player, "touchdown")
        return
    end
    -- 3) glissade horizontale
    local tx, ty
    local ix, iy = steerInput()
    if ix then
        tx, ty = ix * KP.STEER_SPEED, iy * KP.STEER_SPEED
    else
        tx, ty = c.hx * KP.GLIDE, c.hy * KP.GLIDE
    end
    -- au-dessus de l'eau, près du sol : la voile file vers la terre la plus proche
    if h < WATER_H and now() >= c.waterAt then
        c.waterAt = now() + 500
        local fz = math.floor(player:getZ() - h + 0.01)
        c.water = isWater(player:getX(), player:getY(), fz) and landAway(player:getX(), player:getY(), fz) or nil
        if c.water then KP.logEvery("water", 3000, string.format("water below at %.2f levels: steering to %.1f,%.1f", h, c.water.x, c.water.y)) end
    end
    if c.water then
        local dx, dy = c.water.x - player:getX(), c.water.y - player:getY()
        local l = math.sqrt(dx * dx + dy * dy)
        if l > 0.3 then tx, ty = dx / l * KP.STEER_SPEED, dy / l * KP.STEER_SPEED end
    end
    local ax, ay = tx - c.vx, ty - c.vy
    local al = math.sqrt(ax * ax + ay * ay)
    local sdt = math.min(dt, 0.1)                     -- (glissade : une image très longue compte pour 0,1 s)
    local maxStep = KP.STEER_ACCEL * sdt
    if al > maxStep then ax, ay = ax / al * maxStep, ay / al * maxStep end
    c.vx, c.vy = c.vx + ax, c.vy + ay
    local sp = math.sqrt(c.vx * c.vx + c.vy * c.vy)
    if sp > KP.STEER_SPEED then c.vx, c.vy, sp = c.vx / sp * KP.STEER_SPEED, c.vy / sp * KP.STEER_SPEED, KP.STEER_SPEED end
    if sp > 0.3 then c.hx, c.hy = c.vx / sp, c.vy / sp end
    if sp > 0.001 then
        local bx, by = Client.slide(player, c.vx * sdt, c.vy * sdt)
        -- contre un mur, la voile s'arrête dans ce sens (elle repartira avec la touche ou la glissade)
        if bx then c.vx = 0 end
        if by then c.vy = 0 end
        if bx or by then Client.stats.walls = (Client.stats.walls or 0) + 1 end
    end
    if not c.hard then player:setTargetAndCurrentDirection(c.hx, c.hy) end
    Client.stats.frames = Client.stats.frames + 1
end

-- OnPlayerUpdate : ouverture automatique, puis la voile (avant la chute du jeu).
local function onPlayerUpdate(player)
    if not isMine(player) then return end
    if player:isDead() then return end
    if Client.c then
        Client.control(player)
        return
    end
    if Client.rejoinUntil then
        Client.rejoinStep(player)
        return
    end
    -- après un refus du serveur : plus d'ouverture automatique jusqu'au sol (voir Client.handle)
    if Client.refused then
        if player:getLastFallSpeed() < 0.5 and not player:isbFalling() and player:getHeightAboveFloor() < 0.05 then
            Client.refused = nil
        end
        return
    end
    if KP.sandbox("AutoOpen", true) and (player:isbFalling() or player:getLastFallSpeed() >= KP.FALL_SPEED)
        and KP.wearsPacked(player) then
        local ok, _, h = Client.canOpen(player, false)
        if ok then Client.open(player, "auto", h) end
    end
end

-- ---------------------------------------------------------------- reprise (partie chargée, reconnexion)
-- Solo : une partie sauvegardée sous la voile se recharge avec la voile ouverte portée → on la rouvre
-- (le jeu ne sauvegarde pas la vitesse de chute : sans cela, le personnage tomberait comme une pierre).
-- Multijoueur : comme Dragon Bloodline (Ride.rejoinStep), le personnage est reposé au sol à la verticale,
-- sans dégâts, dès que la carte sous lui est chargée ; le serveur change la voile en « à replier ».
function Client.rejoinStep(player)
    if now() > Client.rejoinUntil or player:isDead() then
        Client.rejoinUntil = nil
        return
    end
    player:setFallTime(0)
    player:setLastFallSpeed(0)
    if player:isbFalling() then player:setbFalling(false) end
    local x, y, z = player:getX(), player:getY(), player:getZ()
    local loaded = player:getCurrentSquare() ~= nil and getCell():getGridSquare(math.floor(x), math.floor(y), 0) ~= nil
    if not loaded then return end
    local h = player:getHeightAboveFloor()
    if h > 0.05 then
        player:setZ(z - h)
        player:setLastZ(z - h)
        HaloTextHelper.addGoodText(player, getText("IGUI_KP_PutDown"))
    end
    KP.log(string.format("rejoined %.2f levels above the floor: put down at z=%.2f", h, player:getZ()))
    Client.rejoinUntil = nil
end

-- Une voile ouverte est portée, mais ce jeu ne la pilote pas (partie chargée, reconnexion, voile ramassée
-- et portée…) : solo → on la rouvre ; multijoueur → on repose le personnage et on prévient le serveur.
local function orphanOpenCanopy(player)
    if KP.mode() == "sp" then
        Client.open(player, "resume")
        return
    end
    if now() - Client.landSentAt < MP_LAND_RETRY_MS then return end
    Client.landSentAt = now()
    if player:getHeightAboveFloor() > 0.3 and not Client.rejoinUntil then
        Client.rejoinUntil = now() + REJOIN_MS
    end
    KP.toServer("land", { q = Client.q, x = player:getX(), y = player:getY(), z = player:getZ(), r = true })
    KP.log("open canopy worn but not flying: server asked to turn it into a parachute to repack")
end

-- ---------------------------------------------------------------- après la chute du jeu
local function onTick()
    local player = getSpecificPlayer(0)
    if not player then return end
    local c = Client.c
    if c and player:isDead() then
        Client.abort(player, "player died in the air", true)
        return
    end
    if c then
        local x, y, z = player:getX(), player:getY(), player:getZ()
        -- le jeu a posé le personnage lui-même (vitesse remise à 0 par son atterrissage)
        if player:getLastFallSpeed() == 0 and player:getHeightAboveFloor() < 0.05 then
            Client.land(player, c.phase == "open" and "game landing" or "hard")
            return
        end
        c.wind = KP.loopFollow(c.wind, "KP_Wind", x, y, z)
        if KP.mode() == "client" and now() - c.sentAt >= POS_MS then
            c.sentAt = now()
            c.s = c.s + 1
            local h = player:getHeightAboveFloor()
            KP.toServer("pos", { q = c.q, s = c.s, x = x, y = y, z = z, u = c.vx, w = c.vy, a = c.hx, b = c.hy,
                                 g = z - h, v = player:getLastFallSpeed() })
        end
        if now() >= c.checkAt then
            c.checkAt = now() + CHECK_MS
            -- La voile ouverte doit rester sur le dos. Retirée en l'air (l'inventaire reste utilisable), ou
            -- remplacée par un AUTRE parachute plié qu'on enfile (la voile ouverte retourne alors dans
            -- l'inventaire) : plus de voile, on tombe ; le parachute plié enfilé s'ouvrira à son tour (et
            -- servira), comme un parachute de secours. Sans cette règle, la descente continuait sous un
            -- parachute plié qui restait plié à l'atterrissage (revue de la 0.1.0, § 6). Le serveur fait la
            -- même règle de son côté (KP_Server.lua, H.pos).
            -- En multijoueur, juste après l'ouverture, le dos porte encore le parachute plié : l'échange
            -- plié → ouvert arrive du serveur un peu après. Tant que la voile ouverte n'a pas été vue sur le
            -- dos, le plié est normal (SWAP_WAIT_MS au plus).
            local back = KP.backType(player)
            if back == KP.ITEM_OPEN then
                c.sawOpen = true
                c.missing = 0
            elseif back == nil or c.sawOpen or now() - c.t0 > SWAP_WAIT_MS then
                c.missing = (c.missing or 0) + 1
                if c.missing >= 2 then
                    Client.abort(player, back == nil and "parachute taken off in the air"
                        or "open canopy no longer worn (" .. tostring(back) .. ")", true)
                    return
                end
            end
            if not c.hard then lockPose(player, true) end   -- le jeu peut les remettre à zéro (changement d'état)
            local sq = player:getCurrentSquare()
            KP.logEvery("descent", 1000, string.format("under canopy: z=%.2f, %.2f above floor, fall speed %.2f, glide %.2f tiles/s, phase %s, drawn from square z=%s (air squares created: %d)",
                z, player:getHeightAboveFloor(), player:getLastFallSpeed(), math.sqrt(c.vx * c.vx + c.vy * c.vy), c.phase,
                sq and tostring(sq:getZ()) or "none", Client.stats.squares or 0))
        end
        return
    end
    if Client.rejoinUntil and not player:isDead() then Client.rejoinStep(player) end
    if now() >= Client.checkAt and not player:isDead() then
        Client.checkAt = now() + CHECK_MS
        if KP.wearsOpen(player) then orphanOpenCanopy(player) end
    end
end

-- ---------------------------------------------------------------- touche, messages du serveur, mort
-- Événement OnKeyStartPressed : au moment où la touche s'enfonce (GameKeyboard.update@388-420 : touche
-- enfoncée à cette image et pas à la précédente), comme les actions du jeu (barre d'objets ISHotbar,
-- menus radiaux). OnKeyPressed, lui, part quand la touche est RELÂCHÉE (GameKeyboard.update@108-221) :
-- un joueur qui gardait K enfoncé n'ouvrait rien (revue de la 0.1.0, § 7).
local function onKeyStartPressed(key)
    if key == nil or key == 0 or not Client.keyOpen or key ~= Client.keyOpen:getValue() then return end
    local player = getSpecificPlayer(0)
    if not player or player:isDead() or Client.c then return end
    -- Pas de message quand le joueur ne tombe pas : K peut servir à autre chose (un autre mod), et au sol
    -- le message n'apprend rien (revue de la 0.1.0, § 8).
    local v = player:getLastFallSpeed()
    if v < 0.5 and not player:isbFalling() then return end
    if Client.refused and now() - Client.refused.at < REFUSED_KEY_MS then return end
    local ok, why, h = Client.canOpen(player, true)
    if ok then
        Client.open(player, "key", h)
    elseif why then
        HaloTextHelper.addBadText(player, getText(why))
        KP.log(string.format("open key refused: %s (%.2f levels above the floor, fall speed %.2f)",
            why, player:getHeightAboveFloor(), v))
    end
end

-- Messages du serveur (multijoueur : OnServerCommand ; solo : appel direct, KP_Net.lua).
function Client.handle(cmd, args)
    args = args or {}
    if cmd == "res" then
        local player = getSpecificPlayer(0)
        if args.c == "open" and Client.c and (args.q == nil or args.q == Client.c.q) and player then
            -- Refus du serveur (parachute pas vu sur le dos de sa copie, ouverture trop rapprochée, position
            -- invraisemblable) : la voile se ferme UNE fois, proprement. Sans plus : à l'image suivante le
            -- parachute plié est toujours sur le dos, l'ouverture automatique repartait, nouveau son,
            -- nouveau refus… à chaque aller-retour jusqu'au sol (revue de la 0.1.0, § 4). Donc : plus
            -- d'ouverture automatique avant d'être revenu au sol, et la touche K de nouveau acceptée
            -- seulement REFUSED_KEY_MS plus tard.
            Client.abort(player, "refused by the server", false)
            Client.refused = { at = now() }
            HaloTextHelper.addBadText(player, getText(args.w or "IGUI_KP_Refused"))
        end
    elseif cmd == "canopy" then
        if KP.View and KP.View.onCanopy then KP.View.onCanopy(args) end
    end
end

Events.OnServerCommand.Add(function(module, command, args)
    if module ~= KP.NET then return end
    Client.handle(command, args)
end)

local function onCreatePlayer(playerIndex, player)
    if playerIndex ~= 0 then return end
    Client.createdAt = now()
    Client.c = nil
    Client.refused = nil
    -- (la pose et le blocage sont remis à zéro : une sauvegarde peut les avoir gardés)
    lockPose(player, false)
    KP.log(string.format("player created at z=%.2f, worn on the back: %s (mode %s, mod %s)",
        player:getZ(), tostring(KP.backType(player)), KP.mode(), KP.VERSION))
    if KP.wearsOpen(player) then orphanOpenCanopy(player) end
end

Events.OnPlayerUpdate.Add(onPlayerUpdate)
Events.OnTick.Add(onTick)
Events.OnKeyStartPressed.Add(onKeyStartPressed)
Events.OnCreatePlayer.Add(onCreatePlayer)
Events.OnPlayerDeath.Add(function(player)
    if not isMine(player) then return end
    if Client.c then Client.abort(player, "player died in the air", true) end
end)
