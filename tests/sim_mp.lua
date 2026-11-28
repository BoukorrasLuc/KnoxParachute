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
      { ["client/KnoxParachute/KP_View.lua"] = { { "                if cell:createNewGridSquare(fx + dx, fy + dy, zi, true) then made = made + 1 end", "" } } },
      "retiré du monde" },
    { "les autres joueurs ne tiennent pas la hauteur du parachutiste",
      { ["client/KnoxParachute/KP_View.lua"] = { { "                p:setZ(z)\n                p:setLastZ(z)\n", "" } } },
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
