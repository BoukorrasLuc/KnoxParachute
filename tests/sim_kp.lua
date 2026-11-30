-- Banc d'essai SOLO hors jeu de Knox Parachute.
--
-- Fait tourner le Lua du mod dans un jeu simulé (tests/kp/game.lua) dont la chute suit le code du jeu
-- 42.22.2 (docs/recherche/01_chute_et_atterrissage.md), sur une carte qui imite le parking à étages de
-- Louisville (tests/kp/world.lua). Scénarios : tests/kp/scen_sp.lua. Plus des contrôles du code :
--   - syntaxe Kahlua (Lua 5.1 : pas de //, &, goto…), ni next() ni math.random (absents de Kahlua) ;
--   - chaque méthode appelée avec « objet:méthode( » existe dans le jeu : cherchée dans les déclarations
--     Umbrella 42.22 (classes Java et Lua du jeu) et dans le Lua du jeu installé (PZAPI/ModOptions).
--
-- Usage : lua tests/sim_kp.lua mod/Contents/mods/KnoxParachute/42/media/lua [--only a,b] [--keep-going] [--verbose]
-- (Lua 5.5 : /opt/homebrew/bin/lua)
local HERE = (arg[0] or ""):match("^(.*)[/\\]") or "."
package.path = HERE .. "/kp/?.lua;" .. package.path

local opts = {}
local i = 1
while i <= #arg do
    local a = arg[i]
    if a == "--verbose" then opts.verbose = true
    elseif a == "--keep-going" then opts.keepGoing = true
    elseif a == "--only" then i = i + 1; opts.only = arg[i]
    elseif a:sub(1, 2) == "--" then io.stderr:write("option inconnue : " .. a .. "\n"); os.exit(2)
    else opts.root = a end
    i = i + 1
end
if not opts.root then
    io.stderr:write("usage : lua tests/sim_kp.lua <dossier media/lua du mod> [--only a,b] [--keep-going] [--verbose]\n")
    os.exit(2)
end
opts.root = opts.root:gsub("/+$", "")

local U = require("util")
local Harness = require("harness")
local S = require("scripts")

-- ---------------------------------------------------------------- contrôles du code
local function stripLua(src)
    src = src:gsub("%-%-%[(=*)%[.-%]%1%]", "")
    src = src:gsub("%-%-[^\n]*", "")
    src = src:gsub('"[^"\n]*"', '""')
    src = src:gsub("'[^'\n]*'", "''")
    return src
end

local function codeChecks(root)
    local problems = {}
    local files = {}
    for _, dir in ipairs({ "shared", "client", "server" }) do
        for _, rel in ipairs(U.listLua(root .. "/" .. dir)) do
            if not rel:match("^Translate/") then table.insert(files, dir .. "/" .. rel) end
        end
    end
    -- méthodes connues : déclarations Umbrella (Java et Lua du jeu) + Lua du jeu (options de mod)
    local known, haveUmbrella = {}, false
    local umbrella = (os.getenv("HOME") or "") .. "/Documents/Dev/Repo/Projet/KnoxVisitor-RayGun/tools/Umbrella/library"
    local p = io.popen('grep -rhoE "function [A-Za-z_.]+[:.]([A-Za-z_][A-Za-z0-9_]*)\\(" "' .. umbrella .. '" 2>/dev/null')
    for line in p:lines() do
        local m = line:match("[:.]([%a_][%w_]*)%($")
        if m then known[m] = true; haveUmbrella = true end
    end
    p:close()
    local mo = S.GAME .. "/media/lua/client/PZAPI/ModOptions.lua"
    if U.exists(mo) then
        local src = U.readFile(mo)
        for m in src:gmatch("function [%w_.]+[:.]([%a_][%w_]*)%(") do known[m] = true end
        for m in src:gmatch("option%.([%a_][%w_]*)%s*=%s*function") do known[m] = true end
    end
    local calls = {}
    for _, f in ipairs(files) do
        local src = U.readFile(root .. "/" .. f)
        for _, pb in ipairs(U.kahluaSyntax(src)) do table.insert(problems, f .. " : " .. pb) end
        local code = stripLua(src)
        if code:match("[^%w_.]next%s*%(") then table.insert(problems, f .. " : next() n'existe pas dans Kahlua") end
        if code:match("math%.random") then table.insert(problems, f .. " : math.random n'existe pas dans Kahlua (ZombRand)") end
        for m in code:gmatch("[%w_%]%)]%s*:%s*([%a_][%w_]*)%s*%(") do calls[m] = calls[m] or f end
    end
    local unknown = {}
    if haveUmbrella then
        for m, f in pairs(calls) do
            if not known[m] then table.insert(unknown, m .. " (" .. f .. ")") end
        end
        table.sort(unknown)
        for _, u in ipairs(unknown) do table.insert(problems, "méthode introuvable dans Umbrella 42.22 ni dans le Lua du jeu : " .. u) end
    end
    local n = 0
    for _ in pairs(calls) do n = n + 1 end
    return problems, #files, n, haveUmbrella
end

local SC = require("scen_sp")
local only = {}
if opts.only then for id in opts.only:gmatch("[^,]+") do only[id] = true end end

print("== Knox Parachute : banc solo (" .. opts.root .. ")")
local problems, nfiles, ncalls, haveUmbrella = codeChecks(opts.root)
if #problems > 0 then
    print("ÉCHEC (code) :")
    for _, p in ipairs(problems) do print("   " .. p) end
    os.exit(1)
end
print(string.format("-> (0) OK code : %d fichiers Lua, syntaxe Kahlua, ni next ni math.random, %d méthodes appelées%s",
    nfiles, ncalls, haveUmbrella and " toutes déclarées dans Umbrella 42.22 ou le Lua du jeu" or " (Umbrella absent : non vérifiées)"))

local failed = 0
for _, sc in ipairs(SC) do
    local id, title, fn = sc[1], sc[2], sc[3]
    if not opts.only or only[id] then
        print("(" .. id .. ") " .. title)
        local o = { root = opts.root, verbose = opts.verbose }
        local ok, err = xpcall(fn, function(e)
            if Harness.isFailure(e) then return e end
            return debug.traceback(tostring(e), 2)
        end, o)
        if ok then
            print("-> (" .. id .. ") OK")
        else
            failed = failed + 1
            if Harness.isFailure(err) then
                print("ÉCHEC (" .. id .. ") : " .. err.msg)
                if err.ctx then print(err.ctx) end
            else
                print("ÉCHEC (" .. id .. ") : " .. tostring(err))
            end
            if not opts.keepGoing then os.exit(1) end
        end
    end
end
if failed > 0 then print(failed .. " scénario(s) en échec"); os.exit(1) end
print("OK")
os.exit(0)
