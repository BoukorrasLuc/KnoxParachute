-- (Copié du banc multijoueur de Dragon Bloodline, tests/mp/, même auteur ; inchangé sauf cette ligne.)
-- Outils du banc multijoueur : hasard reproductible, copie « réseau » des tables (règles de TableNetworkUtils),
-- liste des fichiers Lua d'un dossier, contrôle de syntaxe Kahlua (Lua 5.1).
local Strict = require("strict")
local U = {}

-- ---------------------------------------------------------------- hasard reproductible (xorshift64)
function U.hash(s)
    local h = 1469598103934665603
    for i = 1, #s do h = (h ~ s:byte(i)) * 1099511628211 end
    return h
end

function U.rng(seed)
    local s = (seed * 2654435761 + 0x9E3779B97F4A7C15) ~ 0x2545F4914F6CDD1D
    if s == 0 then s = 88172645463325252 end
    local r = {}
    function r.float()          -- [0, 1)
        s = s ~ (s << 13); s = s ~ (s >> 7); s = s ~ (s << 17)
        return ((s >> 11) & 0x1FFFFFFFFFFFFF) / 9007199254740992.0
    end
    function r.int(a, b)        -- entier de a à b inclus
        return a + math.floor(r.float() * (b - a + 1))
    end
    function r.shuffle(t)
        for i = #t, 2, -1 do
            local j = r.int(1, i)
            t[i], t[j] = t[j], t[i]
        end
        return t
    end
    for _ = 1, 8 do r.float() end
    return r
end

-- ---------------------------------------------------------------- copie réseau (R1 §2.2)
-- Clés : chaînes ou nombres seulement ; valeurs : chaîne, nombre, booléen, table (récursive). Le reste
-- (fonctions, objets du jeu) est retiré sans erreur. Table de premier niveau vide → nil.
-- Renvoie copie, nombre d'éléments retirés, taille estimée en octets.
local function strBytes(s) return 2 + #s end

local function copyValue(v, stack, info)
    local t = type(v)
    if t == "string" then info.bytes = info.bytes + 1 + strBytes(v); return v end
    if t == "number" then info.bytes = info.bytes + 1 + 8; return v end
    if t == "boolean" then info.bytes = info.bytes + 1 + 1; return v end
    if t == "table" and not Strict.isGameObject(v) then
        if stack[v] then error("table cyclique dans un message réseau (le jeu ferait un débordement de pile)", 0) end
        stack[v] = true
        local out = {}
        info.bytes = info.bytes + 1 + 4
        for k, x in pairs(v) do
            local kt = type(k)
            if kt == "string" or kt == "number" then
                local c = copyValue(x, stack, info)
                if c ~= nil then
                    info.bytes = info.bytes + 1 + (kt == "string" and strBytes(k) or 8)
                    out[k] = c
                else
                    info.dropped = info.dropped + 1
                end
            else
                info.dropped = info.dropped + 1
            end
        end
        stack[v] = nil
        return out
    end
    return nil
end

function U.netCopy(args)
    if args == nil then return nil, 0, 1 end
    if type(args) ~= "table" or Strict.isGameObject(args) then
        error("les arguments d'une commande doivent être une table Lua (reçu " .. type(args) .. ")", 0)
    end
    local any = false
    for _ in pairs(args) do any = true; break end
    if not any then return nil, 0, 1 end      -- putBoolean(args != null && !args.isEmpty())
    local info = { dropped = 0, bytes = 1 }
    local c = copyValue(args, {}, info)
    return c, info.dropped, info.bytes
end

-- Copie profonde ordinaire (tables du banc).
function U.deepcopy(v, seen)
    if type(v) ~= "table" then return v end
    seen = seen or {}
    if seen[v] then return seen[v] end
    local out = {}
    seen[v] = out
    for k, x in pairs(v) do out[U.deepcopy(k, seen)] = U.deepcopy(x, seen) end
    return out
end

-- ---------------------------------------------------------------- affichage
function U.dump(v, depth, maxItems)
    depth = depth or 3
    maxItems = maxItems or 12
    local t = type(v)
    if t == "string" then return string.format("%q", v) end
    if t == "number" then
        if math.type(v) == "float" and v ~= math.floor(v) then return string.format("%.3f", v) end
        return tostring(v)
    end
    if t ~= "table" then return tostring(v) end
    if Strict.isGameObject(v) then return "<" .. tostring(v) .. ">" end
    if depth <= 0 then return "{…}" end
    local keys = {}
    for k in pairs(v) do table.insert(keys, k) end
    table.sort(keys, function(a, b)
        if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then return a < b end
        return type(a) < type(b)
    end)
    local parts = {}
    for i, k in ipairs(keys) do
        if i > maxItems then table.insert(parts, "…(" .. #keys .. ")"); break end
        local ks = type(k) == "string" and k:match("^[%a_][%w_]*$") and k or ("[" .. U.dump(k, 1) .. "]")
        table.insert(parts, ks .. "=" .. U.dump(v[k], depth - 1, maxItems))
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

function U.f1(x) return x and string.format("%.1f", x) or "nil" end
function U.f2(x) return x and string.format("%.2f", x) or "nil" end

function U.dist2(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return math.sqrt(dx * dx + dy * dy)
end

-- ---------------------------------------------------------------- fichiers
function U.exists(path)
    local f = io.open(path, "r")
    if f then f:close(); return true end
    return false
end

function U.readFile(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("a")
    f:close()
    return s
end

-- Fichiers .lua d'un dossier (récursif), chemins relatifs triés comme le jeu (ordre des octets, majuscules avant).
function U.listLua(dir)
    local out = {}
    if not U.exists(dir) then
        local p = io.popen('test -d "' .. dir .. '" && echo yes')
        local yes = p and p:read("l")
        if p then p:close() end
        if yes ~= "yes" then return out end
    end
    local p = io.popen('cd "' .. dir .. '" 2>/dev/null && find . -type f -name "*.lua" 2>/dev/null')
    if not p then return out end
    for line in p:lines() do
        local rel = line:gsub("^%./", "")
        table.insert(out, rel)
    end
    p:close()
    table.sort(out)
    return out
end

-- ---------------------------------------------------------------- syntaxe Kahlua (Lua 5.1)
-- Le banc tourne en Lua 5.5 ; ce contrôle repère ce que Kahlua ne comprend pas : // (division entière),
-- opérateurs binaires & | ~ << >>, goto et ::étiquettes::, attributs <const>/<close>.
function U.kahluaSyntax(src)
    local problems = {}
    local i, n, line = 1, #src, 1
    local function add(what) table.insert(problems, string.format("ligne %d : %s", line, what)) end
    local function longBracket(pos)
        local eq = src:match("^%[(=*)%[", pos)
        if not eq then return nil end
        local close = "]" .. eq .. "]"
        local s, e = src:find(close, pos + #eq + 2, true)
        return e or n, src:sub(pos, e or n)
    end
    while i <= n do
        local c = src:sub(i, i)
        if c == "\n" then
            line = line + 1; i = i + 1
        elseif c == "-" and src:sub(i, i + 1) == "--" then
            local e, body = longBracket(i + 2)
            if e then
                local _, nl = body:gsub("\n", "")
                line = line + nl; i = e + 1
            else
                local e2 = src:find("\n", i, true) or n
                i = e2
            end
        elseif c == "[" and src:match("^%[=*%[", i) then
            local e, body = longBracket(i)
            local _, nl = body:gsub("\n", "")
            line = line + nl; i = e + 1
        elseif c == '"' or c == "'" then
            local j = i + 1
            while j <= n do
                local d = src:sub(j, j)
                if d == "\\" then j = j + 2
                elseif d == c then break
                else
                    if d == "\n" then line = line + 1 end
                    j = j + 1
                end
            end
            i = j + 1
        else
            local two = src:sub(i, i + 1)
            if two == "//" then add("division entière //"); i = i + 2
            elseif two == "<<" or two == ">>" then add("décalage " .. two); i = i + 2
            elseif two == "::" then add("étiquette ::"); i = i + 2
            elseif two == "~=" or two == "==" or two == "<=" or two == ">=" then i = i + 2
            elseif c == "&" or c == "|" then add("opérateur binaire " .. c); i = i + 1
            elseif c == "~" then add("opérateur binaire ~"); i = i + 1
            elseif c == "<" and (src:match("^<%s*const%s*>", i) or src:match("^<%s*close%s*>", i)) then
                add("attribut <const>/<close>"); i = i + 1
            elseif c:match("[%a_]") then
                local word = src:match("^[%w_]+", i)
                if word == "goto" then add("goto") end
                i = i + #word
            else
                i = i + 1
            end
        end
    end
    return problems
end

return U
