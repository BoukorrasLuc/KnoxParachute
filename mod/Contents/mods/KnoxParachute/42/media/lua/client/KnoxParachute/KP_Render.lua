-- Knox Parachute : dessin des voiles ouvertes (la sienne et celles des autres joueurs).
--
-- Méthode de Dragon Bloodline (DBL_Render.lua, même auteur, vérifiée en jeu en 0.2.1) :
-- 1. En 3D (option du jeu « Affichage des objets 3D » cochée, getCore():isOption3DGroundItem()) : la voile
--    est un vrai modèle 3D immobile, dessiné par le jeu avec Render3DItem dans
--    Events.RenderOpaqueObjectsInWorld, pendant le dessin du monde : elle a la lumière du jeu (nuit), le
--    brouillard et la profondeur. Chaque image de l'animation (ouverture, puis « respiration » du tissu)
--    est un modèle .glb à part, porté par un objet caché (scripts/KP_Canopy3D.txt, généré par
--    make_canopy.py) ; Render3DItem(objet, case, x, y, z, angle) : x, y, z absolus (z en étages), la case
--    donne la lumière (elle ne doit pas être nil), angle >= 0 en degrés (0 = est, 90 = sud).
-- 2. Sinon (option décochée, ou modèle pas encore chargé) : images 2D pré-rendues de la même voile
--    (KP_CanopyData.lua), dessinées par-dessus la carte dans Events.OnPreUIDraw.
-- La voile est dessinée chez chaque joueur, pour chaque voile qu'il connaît : la sienne (KP_Client.lua)
-- et celles des autres (KP_View.lua, d'après le serveur). Rien n'est envoyé sur le réseau ici.

require "KnoxParachute/KP_Core"
require "KnoxParachute/KP_Client"
require "KnoxParachute/KP_View"

local KP = KnoxParachute
KP.Render = KP.Render or {}
local Render = KP.Render

local SQ2 = math.sqrt(0.5)
local TEXDIR = "media/textures/KnoxParachute/"
local RECENT_MS = 250           -- une voile dessinée en 3D il y a moins de 250 ms n'est pas redessinée en 2D
local WARM_MS = 3000            -- préchargement des modèles : au moins 3 s...
local WARM_OFFSET = 500         -- ... dessinés à 500 cases du joueur (hors de l'écran)
local COLLAPSE_MS = 480

Render.drawn3D = {}             -- [clé de la voile] = heure du dernier dessin en 3D

local function data() return KnoxParachute.CANOPY end
local function now() return getTimestampMs() end

local logged = {}
local function logOnce(key, msg)
    if not logged[key] then
        logged[key] = true
        KP.log(msg)
    end
end

-- ---------------------------------------------------------------- quelles voiles, quelle image
-- Image de la voile pour une voile ouverte depuis `elapsed` ms : ouverture, puis respiration en boucle.
local function frameName(elapsed)
    local D = data()
    if not D then return nil end
    local nOpen = #D.open
    if elapsed < nOpen * D.openMs then
        return D.open[math.max(1, math.min(nOpen, math.floor(elapsed / D.openMs) + 1))]
    end
    local k = math.floor((elapsed - nOpen * D.openMs) / D.breatheMs) % #D.breathe
    return D.breathe[k + 1]
end

-- Voile qui retombe après l'atterrissage : images d'ouverture à l'envers, un peu plus bas à chaque image.
local function collapseFrame(elapsed)
    local D = data()
    local nOpen = #D.open
    local k = math.floor(elapsed / (COLLAPSE_MS / nOpen))
    return D.open[math.max(1, nOpen - k)], math.min(1, elapsed / COLLAPSE_MS)
end

-- Toutes les voiles à dessiner : { key, name, x, y, z, hx, hy, lz, own }.
--   lz  : hauteur des pieds du parachutiste, d'où part la recherche de la case qui éclaire la voile. Pour une
--         voile qui retombe, c'est la hauteur où il s'est posé, PAS z : z descend de 0,4 étage sous le sol
--         pendant que la voile s'affaisse (test en jeu de la 0.1.1 : posé sur un toit à z = 4, la voile
--         dessinée de z = 4 à 3,6 cherchait sa lumière à l'étage 3, dans la pièce sous le toit → voile noire) ;
--   own : le parachutiste de CE jeu (sa voile, ouverte ou qui retombe) : la case où il se tient est une
--         bonne source de lumière (le toit où il vient de se poser).
function Render.list()
    local out = {}
    local t = now()
    local player = getSpecificPlayer(0)
    local c = KP.Client and KP.Client.c
    if c and player then
        local pz = player:getZ()
        table.insert(out, { key = "me", name = frameName(t - c.t0), x = player:getX(), y = player:getY(),
                            z = pz, hx = c.hx, hy = c.hy, lz = pz, own = player })
    end
    local col = KP.Client and KP.Client.collapse
    if col and t - col.at < COLLAPSE_MS then
        local name, f = collapseFrame(t - col.at)
        table.insert(out, { key = "me-c", name = name, x = col.x, y = col.y, z = col.z - 0.4 * f, hx = col.hx, hy = col.hy,
                            lz = col.z, own = player })
    end
    if KP.View then
        for id, r in pairs(KP.View.remote) do
            if r.px then
                table.insert(out, { key = "r" .. tostring(id), name = frameName(t - r.openAt), x = r.px, y = r.py,
                                    z = r.pz, hx = r.hx, hy = r.hy, lz = r.pz })
            end
        end
        for i, cc in ipairs(KP.View.collapses) do
            local name, f = collapseFrame(t - cc.at)
            table.insert(out, { key = "c" .. i, name = name, x = cc.x, y = cc.y, z = cc.z - 0.4 * f, hx = cc.hx, hy = cc.hy,
                                lz = cc.z })
        end
    end
    return out
end

-- Angle donné à Render3DItem : le cap en degrés, ramené dans [0, 360) (un angle négatif ferait passer le
-- jeu par une image en cache au lieu du dessin 3D direct, Dragon Bloodline docs/modele3d.md).
local function rotation(hx, hy)
    local r = math.deg(math.atan2(hy or 0, hx or 1)) % 360
    if r < 0 then r = r + 360 end
    return r
end

-- ---------------------------------------------------------------- 3D
local items = {}
local function itemFor(name)
    local it = items[name]
    if it == nil then
        local ok, res = pcall(function() return instanceItem("KnoxParachute." .. name) end)
        it = (ok and res) or false
        items[name] = it
        if not it then KP.log("3D canopy item missing: " .. tostring(name)) end
    end
    return it or nil
end

-- Le jeu charge un modèle 3D la première fois qu'on le dessine, en arrière-plan ; d'ici là, Render3DItem
-- ne dessine rien. On dessine donc chaque image une fois, loin hors de l'écran, pendant les premières
-- secondes (comme Dragon Bloodline) ; la voile est dessinée en 2D en attendant.
local warm = { done = false, list = nil, i = 0, untilMs = nil, calls = 0 }
local function warmup(player, square)
    if warm.done then return true end
    local D = data()
    if not warm.list then
        warm.list = {}
        for _, n in ipairs(D.open) do local it = itemFor(n); if it then table.insert(warm.list, it) end end
        for _, n in ipairs(D.breathe) do local it = itemFor(n); if it then table.insert(warm.list, it) end end
        KP.log("3D: preloading " .. #warm.list .. " canopy frames")
    end
    if #warm.list == 0 then warm.done = true; return true end
    local t = now()
    warm.untilMs = warm.untilMs or (t + WARM_MS)
    local sq = player:getCurrentSquare() or square
    if sq then
        local x, y, z = player:getX() + WARM_OFFSET, player:getY() + WARM_OFFSET, player:getZ()
        for _ = 1, math.min(4, #warm.list) do
            warm.i = warm.i % #warm.list + 1
            Render3DItem(warm.list[warm.i], sq, x, y, z, 0)
            warm.calls = warm.calls + 1
        end
    end
    if t >= warm.untilMs and warm.calls >= #warm.list * 3 then
        warm.done = true
        KP.log(string.format("3D: canopy frames preloaded (%d draws)", warm.calls))
    end
    return warm.done
end

-- Case qui éclaire la voile. Render3DItem prend la lumière de la case qu'on lui donne : WorldItemModelDrawer
-- → ItemModelRenderer.init → IsoGridSquare.interpolateLight, qui mélange les 4 lumières de sommet de la case
-- (getVertLight) calculées par le jeu POUR LE JOUEUR QUI REGARDE (jeu 42.22.2, vérifié dans le code). Il faut
-- donc une case que le jeu éclaire pour lui, comme le ciel autour de la voile :
--   - un vrai sol (TreatAsSolidFloor) : pas une case d'air ; en multijoueur, chaque joueur crée des cases
--     vides en l'air autour des parachutistes qu'il voit (KP_View.lua), sans lumière calculée (revue 0.1.0 § 5) ;
--   - DEHORS : jamais une case d'une pièce (isInARoom). Le jeu ne l'éclaire que si l'on voit dedans ; vue du
--     toit ou de la rue, elle est noire. C'est le bug du test en jeu de la 0.1.1 : posé sur le toit d'un
--     immeuble plus bas (z = 4), la voile qui retombe est dessinée de z = 4 à 3,6 ; l'ancienne recherche
--     partait de l'étage math.floor(z) = 3 et prenait la première case pleine en descendant, le plancher de
--     la pièce sous le toit → voile noire pendant qu'elle s'affaissait.
-- Cases essayées : le sol sous la voile en partant de l'étage des pieds (e.lz : le toit où il s'est posé, pour
-- une voile qui retombe), la case où se tient le parachutiste de ce jeu (e.own), le sol de l'étage 0, la case
-- du joueur qui regarde. Parmi celles qui conviennent, la plus éclairée pour ce joueur (getLightLevel : la
-- lumière que le jeu a calculée pour lui, la même source que getVertLight) ; à égalité, la première de la
-- liste (le sol sous la voile). Si aucune ne convient (tout est intérieur) : la première qui existe, pour que
-- la voile soit quand même dessinée (Render3DItem refuse une case nil).
local function floorUnder(cell, fx, fy, lz)
    for z = math.min(KP.MAX_Z, lz), 0, -1 do
        local sq = cell:getGridSquare(fx, fy, z)
        if sq and sq:TreatAsSolidFloor() then return sq end
    end
    return nil
end

function Render.lightSquare(e, playerIndex)
    local cell = getCell()
    if not cell then return nil end
    local fx, fy = math.floor(e.x), math.floor(e.y)
    -- + 0,01 : des pieds posés à z = 3,9999 (calcul en flottants) sont sur le sol de l'étage 4
    local lz = math.floor((e.lz or e.z) + 0.01)
    local best, bestLight, first = nil, -1, nil
    local function consider(sq)
        if not sq then return end
        first = first or sq
        if not sq:TreatAsSolidFloor() or sq:isInARoom() then return end
        local l = sq:getLightLevel(playerIndex) or 0
        if l > bestLight then best, bestLight = sq, l end
    end
    consider(floorUnder(cell, fx, fy, lz))
    if e.own then consider(e.own:getCurrentSquare()) end
    consider(cell:getGridSquare(fx, fy, 0))
    local viewer = getSpecificPlayer(playerIndex)
    if viewer then consider(viewer:getCurrentSquare()) end
    return best or first, bestLight
end

-- Events.RenderOpaqueObjectsInWorld (playerIndex, x, y, z, case) : une fois par image, dans le dessin du monde.
function Render.drawWorld(playerIndex, x, y, z, square)
    if playerIndex ~= 0 then return end
    local core = getCore()
    if not (core and core:isOption3DGroundItem()) or not data() then return end
    local player = getSpecificPlayer(0)
    if not player then return end
    if not warmup(player, square) then return end
    local t = now()
    for _, e in ipairs(Render.list()) do
        local item = e.name and itemFor(e.name)
        local sq, light = nil, nil
        if item then sq, light = Render.lightSquare(e, playerIndex) end
        if sq then
            Render3DItem(item, sq, e.x, e.y, e.z, rotation(e.hx, e.hy))
            Render.drawn3D[e.key] = t
            logOnce("drawn3d", string.format("3D: canopy drawn (%s) at %.1f,%.1f z=%.2f", e.name, e.x, e.y, e.z))
            -- une ligne au premier dessin d'une voile qui retombe : la case qui l'éclaire (pour le prochain test)
            if e.key == "me-c" or e.key == "c1" then
                logOnce("lit-" .. e.key, string.format("3D: collapsing canopy lit by square %d,%d,%d (%s, light %.2f)",
                    sq:getX(), sq:getY(), sq:getZ(), (light or -1) >= 0 and "outdoor floor" or "no outdoor floor found", light or -1))
            end
        end
    end
end

-- ---------------------------------------------------------------- 2D (secours)
local textures = {}
local function tex(name)
    local tt = textures[name]
    if tt == nil then
        tt = getTexture(TEXDIR .. name .. ".png") or false
        textures[name] = tt
        if not tt then KP.log("texture missing: " .. name) end
    end
    return tt or nil
end

-- Pixels d'écran par case au zoom actuel (mesurés autour du joueur, comme Dragon Bloodline).
local function screenScale(player)
    local px, py = player:getX(), player:getY()
    local ppm = (isoToScreenX(0, px + 1, py, 0) - isoToScreenX(0, px, py, 0)) / SQ2
    if not ppm or ppm <= 0 then return nil end
    return ppm
end

-- La nuit, les images 2D (dessinées après le monde) seraient trop claires : on les assombrit.
local function daylight()
    local cm = getClimateManager and getClimateManager()
    if not cm then return 1 end
    local day = cm:getDayLightStrength() or 1
    return math.max(0.3, math.min(1, 0.3 + 0.7 * day))
end

function Render.draw2D()
    local player = getSpecificPlayer(0)
    local D = data()
    if not player or not D then return end
    local list = Render.list()
    if #list == 0 then return end
    local core = getCore()
    local use3D = core:isOption3DGroundItem()
    local t = now()
    local ppm = nil
    for _, e in ipairs(list) do
        local t3 = use3D and Render.drawn3D[e.key]
        if e.name and not (t3 and t - t3 < RECENT_MS) then
            ppm = ppm or screenScale(player)
            if not ppm then return end
            local deg = rotation(e.hx, e.hy)
            local dir = (math.floor(deg / 45 + 0.5) % 2 == 0) and 0 or 45
            local info = D.sprites[e.name] and D.sprites[e.name][dir]
            local tt = info and tex("KP_Canopy2D_" .. string.sub(e.name, 11) .. "_" .. dir)
            if tt then
                local scale = ppm / D.pxPerTile
                local sx, sy = isoToScreenX(0, e.x, e.y, e.z), isoToScreenY(0, e.x, e.y, e.z)
                local k = daylight()
                getRenderer():render(tt, sx - info.ax * scale, sy - info.ay * scale, info.w * scale, info.h * scale,
                    k, k, k, 1, nil)
                logOnce("drawn2d", "2D: canopy drawn as a flat image (3D option off or model loading)")
            end
        end
    end
end

Events.RenderOpaqueObjectsInWorld.Add(Render.drawWorld)
Events.OnPreUIDraw.Add(Render.draw2D)
