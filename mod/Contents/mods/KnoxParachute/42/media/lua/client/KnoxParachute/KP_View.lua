-- Knox Parachute : les voiles des AUTRES joueurs (multijoueur), vues par ce joueur.
--
-- Le serveur relaie l'état de chaque voile ouverte aux joueurs proches (message « canopy », 5 fois par
-- seconde pendant la descente : position exacte, vitesse, cap, étage du sol). Ce fichier en garde une
-- copie (View.remote) que KP_Render.lua dessine, et s'occupe de la copie du parachutiste chez nous :
--
--   1. Le jeu n'envoie la position des autres joueurs qu'à l'ÉTAGE ENTIER, au plus toutes les 200 ms, et
--      il RETIRE DU MONDE un joueur distant dont la case (x, y, étage) n'existe pas chez nous
--      (PlayerPacket.processClient, vérifié pour Dragon Bloodline) : en l'air, à côté d'une façade, le
--      parachutiste deviendrait invisible. On crée donc les cases manquantes autour de lui, à son étage
--      et aux étages voisins (getCell():createNewGridSquare, comme le jeu quand on construit en hauteur),
--      avec la colonne en dessous jusqu'à l'étage 1 (KP.fillBelow, 0.1.9 : sinon taches noires sur le sol).
--   2. Chez nous, le jeu ferait tomber sa copie (elle est sur une case sans sol) puis la remonterait au
--      paquet suivant : des saccades. On la tient à la position exacte reçue du serveur (prolongée avec sa
--      vitesse entre deux messages), et on remet sa chute à zéro, à chaque image (OnTick).
--      0.1.10 : x et y aussi, et sa case recalculée. Jusqu'à la 0.1.9, seule la hauteur était tenue : le jeu ne
--      déplaçait plus la copie pendant la descente (x et y figés au point du saut), et sa case restait celle du
--      toit. Or le jeu ne dessine un personnage que si SA CASE est à l'écran (FBORenderCell.renderPlayer, vu pour
--      Dragon Bloodline, Ride.keepVisible) : l'autre joueur voyait la voile avec des suspentes vides, puis le
--      parachutiste glisser de 4,5 cases au sol après l'atterrissage (essai local du 05/12/2026). Dragon Bloodline
--      tient de la même façon les joueurs montés des autres (pinRemote), et on les voit en vol.
--   3. Les variables d'animation KP_Canopy et KP_CanopyGrip (pose sous la voile) ne sont pas transmises par le
--      jeu : chaque joueur les pose lui-même sur les copies des parachutistes qu'il voit (vrai, puis faux à
--      l'atterrissage ; KP.setCanopyPose).
--   4. Les sons (ouverture, vent, atterrissage) sont joués ici, pour ce joueur seulement (KP.playAt).
-- En solo, il n'y a pas d'autres joueurs : rien ne se passe ici.

require "KnoxParachute/KP_Core"
require "KnoxParachute/KP_Net"

local KP = KnoxParachute
KP.View = KP.View or {}
local View = KP.View
local Net = KP.Net

local FORGET_MS = 3000          -- une voile sans nouvelles depuis 3 s est oubliée
local PREDICT_S = 0.4           -- entre deux messages, la descente est prolongée 0,4 s au plus...
local LEAD_S = 0.1              -- ... plus 0,1 s : le temps moyen du trajet joueur → serveur → nous
local AHEAD_S = 0.35            -- cases créées aussi là où il sera dans 0,35 s
local COLLAPSE_MS = 480

View.remote = {}                -- [numéro du joueur] = { n, x, y, z, u, w, hx, hy, g, v, t, openAt, px, py, pz, wind }
View.closed = {}                -- [numéro du joueur] = numéro de la dernière voile fermée (messages en retard ignorés)
View.collapses = {}             -- voiles qui retombent : { x, y, z, hx, hy, at }
View.squaresMade = 0

local function now() return getTimestampMs() end

-- Un état de voile reçu du serveur : { i, n, on, o (vient de s'ouvrir), rs (voile reprise après un
-- chargement), l (vient d'atterrir), x, y, z, u, w (vitesse), a, b (cap), g (étage du sol), v (vitesse de
-- descente), s (numéro du message) }.
function View.onCanopy(args)
    local id, n = Net.num(args.i), Net.num(args.n)
    if id == nil or n == nil or id == KP.myId() then return end
    local x, y, z = Net.num(args.x), Net.num(args.y), Net.num(args.z)
    if not (x and y and z) then return end
    if View.closed[id] and n <= View.closed[id] then return end          -- message en retard d'une voile fermée
    local r = View.remote[id]
    if args.on ~= true then
        View.drop(id, args.l == true, x, y, z, n)
        return
    end
    if r and r.n == n and args.s and r.s and args.s <= r.s then return end   -- plus ancien que le dernier reçu
    if not r or r.n ~= n then
        if r then View.drop(id, false) end
        r = { n = n, openAt = now(), hx = 1, hy = 0 }
        View.remote[id] = r
        -- vient-elle de s'ouvrir ? Le message « ouverture » (o) peut arriver APRÈS les premières positions
        -- (le réseau ne garde pas l'ordre) : les deux premières positions d'une voile neuve comptent aussi.
        local fresh = args.o == true or (args.rs ~= true and (Net.num(args.s) or 99) <= 2)
        KP.log(string.format("remote canopy #%d of player #%d seen at %.1f,%.1f z=%.2f%s", n, id, x, y, z, fresh and " (opening)" or ""))
        if fresh then KP.playAt("KP_Open", x, y, z) else r.openAt = now() - 1000 end
    end
    r.x, r.y, r.z, r.s, r.t = x, y, z, Net.num(args.s) or 0, now()
    r.u, r.w = Net.num(args.u) or 0, Net.num(args.w) or 0
    local a, b = Net.num(args.a), Net.num(args.b)
    if a and b and a * a + b * b > 1e-6 then r.hx, r.hy = a, b end
    r.g = Net.num(args.g)
    r.v = Net.num(args.v) or KP.VC
end

-- Voile fermée (atterrissage, mort, déconnexion) : pose retirée, vent coupé, voile qui retombe.
function View.drop(id, landed, x, y, z, n)
    local r = View.remote[id]
    View.remote[id] = nil
    if n then View.closed[id] = math.max(View.closed[id] or 0, n) elseif r then View.closed[id] = math.max(View.closed[id] or 0, r.n) end
    if not r then return end
    r.wind = KP.loopStop(r.wind)
    local p = KP.playerByNetId(id)
    if p and not p:isLocalPlayer() then KP.setCanopyPose(p, false) end      -- KP_Core.lua (false : clearVariable n'est pas transmis)
    local px, py, pz = x or r.px or r.x, y or r.py or r.y, z or r.pz or r.z
    if landed then KP.playAt("KP_Land", px, py, pz) end
    table.insert(View.collapses, { x = px, y = py, z = pz, hx = r.hx, hy = r.hy, at = now() })
    KP.log(string.format("remote canopy #%d of player #%d closed (%s)", r.n, id, landed and "landed" or "no landing"))
end

-- Cases manquantes à l'étage zi autour de (x, y) (3 × 3), avec la colonne en dessous (KP.fillBelow, 0.1.9 :
-- sinon taches noires sur le sol). createNewGridSquare ne fait rien hors des morceaux de carte chargés (nil).
local function squaresAround(cell, x, y, zi)
    if zi < 1 then return 0 end
    local fx, fy = math.floor(x), math.floor(y)
    local made = 0
    for dx = -1, 1 do
        for dy = -1, 1 do
            local sq = cell:getGridSquare(fx + dx, fy + dy, zi)
            if sq == nil then
                sq = cell:createNewGridSquare(fx + dx, fy + dy, zi, true)
                if sq then made = made + 1 end
            end
            if sq then made = made + KP.fillBelow(cell, fx + dx, fy + dy, zi) end
        end
    end
    return made
end

-- Où le jeu peut recevoir la position du parachutiste : autour de sa copie, autour de la position du
-- serveur et un peu plus loin sur sa route ; à son étage, à celui du dessus (le jeu envoie l'étage avec
-- du retard : il était plus haut) et à celui du dessous (il descend).
local function ensureSquares(r, x, y, z)
    local cell = getCell()
    if not cell then return 0 end
    local made = 0
    local zi = math.floor(z)
    local ax, ay = r.x + r.u * AHEAD_S, r.y + r.w * AHEAD_S
    for lz = zi - 1, zi + 1 do
        made = made + squaresAround(cell, x, y, lz)
        made = made + squaresAround(cell, r.x, r.y, lz)
        made = made + squaresAround(cell, ax, ay, lz)
    end
    return made
end

-- À chaque image : chaque voile distante est placée, sa copie tenue en l'air avec la pose.
function View.update()
    local t = now()
    local gone = {}
    for id, r in pairs(View.remote) do
        if t - r.t > FORGET_MS then
            table.insert(gone, id)
        else
            local p = KP.playerByNetId(id)
            local age = math.min(PREDICT_S, (t - r.t) / 1000) + LEAD_S
            local z = r.z - (r.v or KP.VC) * age
            if r.g and z < r.g then z = r.g end
            local x, y = r.x + r.u * age, r.y + r.w * age
            if p and not p:isLocalPlayer() then
                View.squaresMade = View.squaresMade + ensureSquares(r, x, y, z)
                p:setX(x)
                p:setY(y)
                p:setZ(z)
                p:setLastX(x)
                p:setLastY(y)
                p:setLastZ(z)
                p:setCurrentSquareFromPosition()   -- la case d'air créée à son étage (ensureSquares), à l'écran
                p:setFallTime(0)
                p:setLastFallSpeed(0)
                if p:isbFalling() then p:setbFalling(false) end
                KP.setCanopyPose(p, true)          -- KP_Canopy + KP_CanopyGrip (image fixe de la pose), KP_Core.lua
                if r.hx then p:setTargetAndCurrentDirection(r.hx, r.hy) end
                if not r.quiet then
                    r.quiet = true
                    p:stopPlayerVoiceSound("DeathFall")
                end
                KP.logEvery("remote" .. tostring(id), 5000, string.format(
                    "remote jumper #%d held at %.1f,%.1f z=%.2f (squares created so far: %d)", id, x, y, z, View.squaresMade))
            else
                View.squaresMade = View.squaresMade + ensureSquares(r, x, y, z)
            end
            r.px, r.py, r.pz = x, y, z
            r.wind = KP.loopFollow(r.wind, "KP_Wind", x, y, z)
        end
    end
    for _, id in ipairs(gone) do View.drop(id, false) end
    local keep = {}
    for _, c in ipairs(View.collapses) do
        if t - c.at < COLLAPSE_MS then table.insert(keep, c) end
    end
    View.collapses = keep
end

local function onTick()
    if KP.mode() ~= "client" then return end
    local ok, err = pcall(View.update)
    if not ok then KP.logEvery("viewerr", 10000, "remote canopy error: " .. tostring(err)) end
end

Events.OnTick.Add(onTick)
