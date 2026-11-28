-- Lecture des scripts du mod (media/scripts/**/*.txt) et des fichiers qui les accompagnent : assez pour
-- vérifier hors du jeu ce que le jeu refuserait ou ignorerait en silence (accolades, virgules, objets
-- cités par les recettes, traductions, options de partie, nœuds d'animation).
-- Si le jeu est installé (chemin du skill pz-mod-docs), les objets « Base. » cités sont cherchés dans ses
-- scripts (media/scripts/generated) et les animations dans media/anims_X.
local U = require("util")

local S = {}

S.GAME = (os.getenv("HOME") or "") .. "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java"

local function strip(src)
    src = src:gsub("/%*.-%*/", function(c) return c:gsub("[^\n]", "") end)
    return src
end

-- Blocs « type nom { … } » d'un fichier de script, avec leurs lignes « clé = valeur, ».
-- Renvoie { module = nom, blocks = { { kind, name, keys = { clé = valeur }, lines = { … }, sub = { … } } } }.
function S.parse(src, path)
    src = strip(src)
    local errs = {}
    local depth = 0
    for c in src:gmatch("[{}]") do
        depth = depth + (c == "{" and 1 or -1)
        if depth < 0 then table.insert(errs, "accolade fermante en trop") ; break end
    end
    if depth ~= 0 then table.insert(errs, "accolades déséquilibrées (" .. depth .. ")") end
    local module = src:match("module%s+([%w_]+)%s*{")
    local blocks = {}
    -- blocs de premier niveau dans le module
    local body = src:match("module%s+[%w_]+%s*(%b{})")
    if not body then table.insert(errs, "pas de bloc module"); return { module = module, blocks = blocks, errors = errs } end
    body = body:sub(2, -2)
    local i = 1
    while true do
        local s, e, kind, name = body:find("([%w_]+)%s+([%w_:%.]+)%s*{", i)
        if not s then break end
        local blk = body:match("%b{}", e)
        if kind == "imports" then
            i = e + #blk
        else
            local inner = blk:sub(2, -2)
            local b = { kind = kind, name = name, keys = {}, lines = {}, sub = {} }
            -- sous-blocs (inputs, outputs, clip, itemMapper…)
            local flat = inner:gsub("([%w_]+)%s*(%b{})", function(sk, sb)
                local lines = {}
                for raw in sb:sub(2, -2):gmatch("[^\n]+") do
                    local line = raw:match("^%s*(.-)%s*$")
                    if line ~= "" then table.insert(lines, line) end
                end
                table.insert(b.sub, { kind = sk, lines = lines })
                return ""
            end)
            for raw in flat:gmatch("[^\n]+") do
                local line = raw:match("^%s*(.-)%s*$")
                if line ~= "" then
                    table.insert(b.lines, line)
                    local k, v = line:match("^([%w_]+)%s*=%s*(.-),$")
                    if k then b.keys[k] = v
                    else table.insert(errs, string.format("%s %s : ligne sans « clé = valeur, » : %s", kind, name, line)) end
                end
            end
            table.insert(blocks, b)
            i = e + #blk
        end
    end
    return { module = module, blocks = blocks, errors = errs, path = path }
end

function S.loadModScripts(mediaRoot)
    local out = {}
    local p = io.popen('find "' .. mediaRoot .. '/scripts" -name "*.txt" 2>/dev/null')
    for f in p:lines() do table.insert(out, S.parse(U.readFile(f), f)) end
    p:close()
    table.sort(out, function(a, b) return a.path < b.path end)
    return out
end

-- Objets du mod : { ["Module.Nom"] = { loc = BodyLocation ou nil, keys = … } }.
function S.itemDefs(parsed)
    local defs = {}
    for _, f in ipairs(parsed) do
        for _, b in ipairs(f.blocks) do
            if b.kind == "item" then
                defs[f.module .. "." .. b.name] = { loc = b.keys.BodyLocation, keys = b.keys }
            end
        end
    end
    return defs
end

-- Objets « Base. » connus du jeu installé (nil si le jeu n'est pas là).
local gameItems
function S.gameItems()
    if gameItems ~= nil then return gameItems or nil end
    local dir = S.GAME .. "/media/scripts/generated/items"
    local p = io.popen('cat "' .. dir .. '"/*.txt 2>/dev/null')
    local all = p:read("a")
    p:close()
    if #all == 0 then gameItems = false; return nil end
    gameItems = {}
    for name in all:gmatch("\n%s*item%s+([%w_]+)%s*\n") do gameItems["Base." .. name] = true end
    return gameItems
end

function S.gameFile(rel)
    return U.exists(S.GAME .. "/" .. rel)
end

-- JSON très simple (fichiers de traduction : un objet de chaînes).
function S.readJsonStrings(path)
    local src = U.readFile(path)
    local out = {}
    for k, v in src:gmatch('"([^"]+)"%s*:%s*"(.-[^\\])"%s*[,}\n]') do out[k] = v end
    return out
end

return S
