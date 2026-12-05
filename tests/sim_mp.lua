-- Banc d'essai MULTIJOUEUR hors jeu de Knox Parachute (plan : docs/plan.md, § 7).
--
-- Un serveur et des joueurs, chacun dans son propre environnement Lua, reliés par un faux réseau qui suit
-- les règles du jeu (repris du banc de Dragon Bloodline, tests/mp : messages livrés au tic suivant, dans le
-- désordre, table vide → nil ; position des joueurs envoyée toutes les 200 ms à l'étage ENTIER, joueur
-- retiré du monde chez les autres si sa case n'existe pas ; objets portés et inventaire décidés par le
-- serveur ; sons playSound relayés aux voisins) et un serveur qui fait la chute de sa copie de chaque
-- joueur (dt × 0,16, dégâts sur le serveur), d'après docs/recherche/01_chute_et_atterrissage.md § 3.
-- Scénarios : tests/kp/scen_mp.lua.
--
-- Usage :
--   lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua [--seed N] [--latency MS] [--jitter MS] [--verbose]
--   lua tests/sim_mp.lua mod/Contents/mods/KnoxParachute/42/media/lua --selftest
--       autotest : le mod juste, puis des versions cassées exprès (mutations) que le banc doit attraper.
local HERE = (arg[0] or ""):match("^(.*)[/\\]") or "."
package.path = HERE .. "/kp/?.lua;" .. package.path

local opts = { seed = 1 }
local i = 1
while i <= #arg do
    local a = arg[i]
    if a == "--selftest" then opts.selftest = true
    elseif a == "--verbose" then opts.verbose = true
    elseif a == "--seed" then i = i + 1; opts.seed = tonumber(arg[i])
    elseif a == "--latency" then i = i + 1; opts.latency = tonumber(arg[i])
    elseif a == "--jitter" then i = i + 1; opts.jitter = tonumber(arg[i])
    elseif a:sub(1, 2) == "--" then io.stderr:write("option inconnue : " .. a .. "\n"); os.exit(2)
    else opts.root = a end
    i = i + 1
end
if not opts.root then
    io.stderr:write("usage : lua tests/sim_mp.lua <dossier media/lua du mod> [--seed N] [--latency MS] [--jitter MS] [--selftest]\n")
    os.exit(2)
end
opts.root = opts.root:gsub("/+$", "")

local Harness = require("harness")
local scenarios = require("scen_mp")

local function run(o)
    return xpcall(scenarios, function(e)
        if Harness.isFailure(e) then return e end
        return debug.traceback(tostring(e), 2)
    end, o)
end

local function report(err)
    if Harness.isFailure(err) then
        print("ÉCHEC : " .. err.msg)
        if err.ctx then print(err.ctx) end
    else
        print("ERREUR DU BANC : " .. tostring(err))
    end
end

-- Versions cassées du mod : chacune doit faire échouer le banc, avec la raison attendue.
local MUTATIONS = {
    { "le serveur ne remet pas la chute de sa copie à zéro",
      { ["server/KnoxParachute/KP_Server.lua"] = { { "        p:setFallTime(0)\n        p:setLastFallSpeed(0)\n", "" } } },
      "chute" },
    { "les autres joueurs ne créent pas de cases en l'air",
      { ["client/KnoxParachute/KP_View.lua"] = { { "                sq = cell:createNewGridSquare(fx + dx, fy + dy, zi, true)", "                sq = nil" } } },
      "retiré du monde" },
    -- 0.1.9 : cases d'air sans colonne en dessous (taches noires sur le sol, vues avec Dragon Bloodline 0.6.0)
    { "cases d'air créées sans case en dessous (taches noires au sol)",
      { ["shared/KnoxParachute/KP_Core.lua"] = { { "    if zi < 2 or cell:getGridSquare(x, y, zi - 1) ~= nil then return 0 end", "    if true then return 0 end" } } },
      "sans case en dessous" },
    { "les autres joueurs ne tiennent pas la hauteur du parachutiste",
      { ["client/KnoxParachute/KP_View.lua"] = { { "                p:setZ(z)\n", "" }, { "                p:setLastZ(z)\n", "" } } },
      "bonne place" },
    { "sons joués avec playSound en multijoueur (relayés, entendus deux fois)",
      { ["shared/KnoxParachute/KP_Core.lua"] = { { "return emitter, emitter:playSoundImpl(name, false, nil)", "return emitter, emitter:playSound(name)" } } },
      "ouverture : A 2, B 2" },
    { "le joueur change lui-même son objet porté (sans le serveur)",
      { ["server/KnoxParachute/KP_Server.lua"] = { { "if isClient() then return end", "" } } },
      "" },
    { "reconnexion en l'air : le personnage n'est pas reposé au sol",
      { ["client/KnoxParachute/KP_Client.lua"] = { { "        player:setZ(z - h)\n        player:setLastZ(z - h)\n", "" } } },
      "A3" },
    -- 0.1.1 : chaque correction de la revue de la 0.1.0, retirée seule, doit être attrapée
    -- (comme en 0.1.0 : sans les cases créées autour du parachutiste depuis la 0.1.4, avec lesquelles le jeu
    -- trouverait des cases à son étage et ne bloquerait plus ses pas)
    { "pilotage par moveUnmodded, murs testés au sol (0.1.0, revue § 1)",
      { ["client/KnoxParachute/KP_Client.lua"] = { { "local bx, by = Client.slide(player, c.vx * sdt, c.vy * sdt)",
          "player:moveUnmodded(c.vx * sdt, c.vy * sdt); local bx, by = false, false" },
          { "    Client.keepVisible(player)\n", "" } } },
      "n'a pas quitté les cases du parking" },
    -- 0.1.4 : le défaut du deuxième test en jeu (2026-11-29), remis seul, doit être attrapé
    { "pas de cases créées autour du parachutiste : invisible au-dessus de la rue chez lui (test en jeu 0.1.3)",
      { ["client/KnoxParachute/KP_Client.lua"] = { { "    Client.keepVisible(player)\n", "" } } },
      "A n'est pas dessiné" },
    -- (la case qui éclaire la voile a plusieurs protections depuis la 0.1.2 : chaque mutation remet donc tout le
    -- choix d'une ancienne version, à la place de l'appel à Render.lightSquare)
    { "voile des autres éclairée par la première case qui existe, même créée vide (0.1.0, revue § 5)",
      { ["client/KnoxParachute/KP_Render.lua"] = { { "        if item then sq, light = Render.lightSquare(e, playerIndex) end\n",
          "        if item then\n            local cell = getCell()\n            for zz = math.min(KP.MAX_Z, math.floor(e.z)), 0, -1 do\n"
          .. "                sq = sq or cell:getGridSquare(math.floor(e.x), math.floor(e.y), zz)\n            end\n"
          .. "            sq = sq or getSpecificPlayer(0):getCurrentSquare()\n        end\n" } } },
      "éclairée par une case sans sol" },
    -- 0.1.2 : les deux défauts du premier test en jeu (2026-11-29), chacun remis seul, doivent être attrapés
    { "voile éclairée comme en 0.1.1 : premier sol sous l'étage math.floor(z), pièce comprise (test en jeu : voile noire)",
      { ["client/KnoxParachute/KP_Render.lua"] = { { "        if item then sq, light = Render.lightSquare(e, playerIndex) end\n",
          "        if item then\n            local cell = getCell()\n            for zz = math.min(KP.MAX_Z, math.floor(e.z)), 0, -1 do\n"
          .. "                local s2 = cell:getGridSquare(math.floor(e.x), math.floor(e.y), zz)\n"
          .. "                if not sq and s2 and s2:TreatAsSolidFloor() then sq = s2 end\n            end\n"
          .. "            sq = sq or cell:getGridSquare(math.floor(e.x), math.floor(e.y), 0) or getSpecificPlayer(0):getCurrentSquare()\n        end\n" } } },
      "qui retombe sur le toit" },
    { "les autres joueurs posent KP_Canopy sans l'image fixe de la pose (KP_CanopyGrip) : développé en boucle",
      { ["client/KnoxParachute/KP_View.lua"] = { { "KP.setCanopyPose(p, true)", "p:setVariable(\"KP_Canopy\", true)" } } },
      "sans image fixe" },
    { "serveur : z du message comparé à sa copie à 3 étages près dans les deux sens (0.1.0, revue § 3)",
      { ["server/KnoxParachute/KP_Server.lua"] = { { "    if z > sz + Z_ABOVE then return false end\n    local fall = KP.clamp(Net.num(f) or 0, 0, FALL_MAX)\n    if z < sz - (Z_SLACK + fall * LAG_S) then return false end",
          "    if math.abs(z - sz) > Z_SLACK then return false end" } } },
      "sous sa copie en retard" },
    { "refus du serveur : l'ouverture automatique repart à chaque image (0.1.0, revue § 4)",
      { ["client/KnoxParachute/KP_Client.lua"] = { { "            Client.refused = { at = now() }\n", "" } } },
      "demandes d'ouverture" },
    { "2e parachute plié enfilé sous la voile : la descente continue (0.1.0, revue § 6)",
      { ["client/KnoxParachute/KP_Client.lua"] = { { "elseif back == nil or c.sawOpen or now() - c.t0 > SWAP_WAIT_MS then", "elseif back == nil then" } } },
      "voile pas fermée sous un parachute plié" },
    { "serveur : plus longue descente fixée à 120 s (0.1.0, revue § 11)",
      { ["server/KnoxParachute/KP_Server.lua"] = { { "return math.floor((KP.MAX_Z + 1) / slowest * 1000 * MARGIN)", "return 120000" } } },
      "plus longue descente prévue" },
    { "serveur : voile sans nouvelles fermée pour de bon, copie protégée 3 s de plus (0.1.0, revue § 11)",
      { ["server/KnoxParachute/KP_Server.lua"] = { { "                c.holdUntil = c.openMs + maxMs\n", "                c.holdUntil = t + GRACE_MS\n" },
          { "if not (c.silenced and back == KP.ITEM_OPEN) then", "if true then" } } },
      "plus protégée après le silence" },
    { "serveur : pas de reprise d'une voile sans nouvelles quand le joueur en redonne",
      { ["server/KnoxParachute/KP_Server.lua"] = { { "if not (c.silenced and back == KP.ITEM_OPEN) then", "if true then" } } },
      "n'a pas repris" },
    -- 0.1.10 (essai local du 05/12/2026) : la copie distante tenue en x, y et sa case recalculée
    { "copie distante : x, y laissés au jeu (comme jusqu'à la 0.1.9)",
      { ["client/KnoxParachute/KP_View.lua"] = { { "                p:setX(x)\n                p:setY(y)\n", "" } } },
      "à la bonne place" },
    { "copie distante : case pas recalculée (suspentes vides)",
      { ["client/KnoxParachute/KP_View.lua"] = { { "                p:setCurrentSquareFromPosition()", "                --" } } },
      "A dessiné (sa case à son étage)" },
}

if opts.selftest then
    print("== autotest 1/2 : le mod tel qu'il est doit passer")
    local ok, err = run({ root = opts.root, seed = opts.seed })
    if not ok then report(err); os.exit(1) end
    print("== autotest 2/2 : versions cassées du mod (chacune doit être attrapée)")
    local realPrint = print
    local missed = 0
    for _, m in ipairs(MUTATIONS) do
        print = function() end
        local ok2, err2 = run({ root = opts.root, seed = opts.seed, patches = m[2] })
        print = realPrint
        local msg = (not ok2) and (Harness.isFailure(err2) and err2.msg or tostring(err2)) or nil
        if ok2 then
            missed = missed + 1
            print("   PAS ATTRAPÉE : " .. m[1])
        elseif not msg:find(m[3], 1, true) then
            missed = missed + 1
            print("   ATTRAPÉE POUR UNE AUTRE RAISON : " .. m[1] .. " → " .. msg:sub(1, 160))
        else
            print(string.format("   attrapée : %-66s → %s", m[1], (msg:gsub("\n.*", "")):sub(1, 120)))
        end
    end
    if missed > 0 then print("ÉCHEC : " .. missed .. " mutation(s) pas attrapée(s)"); os.exit(1) end
    print("OK")
    os.exit(0)
end

print("== Knox Parachute : banc multijoueur (graine " .. opts.seed .. ", latence " .. (opts.latency or 40) .. " ms + " .. (opts.jitter or 40) .. " ms au hasard)")
local ok, err = run(opts)
if not ok then report(err); os.exit(1) end
print("OK")
os.exit(0)
