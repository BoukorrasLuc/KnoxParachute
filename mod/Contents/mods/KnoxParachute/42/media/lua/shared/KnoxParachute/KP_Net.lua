-- Knox Parachute : les messages entre les joueurs et le serveur (fichier partagé).
--
-- Repris de Dragon Bloodline (DBL_Net.lua, même auteur). Le jeu fournit :
--   joueur → serveur : sendClientCommand(joueur, module, commande, table) → Events.OnClientCommand
--   serveur → joueur : sendServerCommand([joueur,] module, commande, table) → Events.OnServerCommand
-- Règles du jeu (skill pz-mod-docs, references/multijoueur.md § 2) : une table vide arrive comme nil ;
-- seuls les nombres, chaînes, booléens et tables passent (pas un IsoPlayer : on envoie son numéro en
-- ligne, getOnlineID) ; tout arrive, mais pas forcément dans l'ordre (d'où le numéro de séquence q).
--
-- En solo, sendServerCommand ne fait rien et OnServerCommand ne se déclenche jamais : KP.toServer et
-- KP.toClients appellent alors directement le code du serveur ou du joueur, sur la même machine.
-- La liste des messages est dans docs/plan.md (§ 4).

require "KnoxParachute/KP_Core"

local KP = KnoxParachute
KP.Net = KP.Net or {}
local Net = KP.Net

-- Numéro d'un joueur connu de tous. En solo, il n'y a qu'un joueur : 0.
function KP.netId(player)
    if player == nil then return nil end
    if KP.mode() == "sp" then return 0 end
    return player:getOnlineID()
end

-- Le joueur qui a ce numéro (sur le serveur : sa copie ; chez un joueur : lui-même ou la copie d'un autre).
function KP.playerByNetId(id)
    if id == nil then return nil end
    if KP.mode() == "sp" then
        if id == 0 then return getSpecificPlayer(0) end
        return nil
    end
    return getPlayerByOnlineID(id)
end

function KP.myId()
    return KP.netId(getSpecificPlayer(0))
end

-- Nom du compte (pour les journaux du serveur).
function KP.who(player)
    if player == nil then return "?" end
    if KP.mode() == "sp" then return "player" end
    return tostring(player:getUsername()) .. "#" .. tostring(player:getOnlineID())
end

-- Les joueurs en ligne (en solo, getOnlinePlayers() est vide : le joueur seul).
function KP.onlinePlayers()
    local out = {}
    if KP.mode() == "sp" then
        local p = getSpecificPlayer(0)
        if p then out[1] = p end
        return out
    end
    local list = getOnlinePlayers()
    if not list then return out end
    for i = 0, list:size() - 1 do
        local p = list:get(i)
        if p then table.insert(out, p) end
    end
    return out
end

-- ---------------------------------------------------------------- vérifier ce qui arrive du réseau
-- Un message peut être forgé : on n'accepte que des nombres finis et raisonnables.
function Net.num(v)
    if type(v) ~= "number" or v ~= v then return nil end           -- v ~= v : NaN
    if v > 1e7 or v < -1e7 then return nil end
    return v
end

-- ---------------------------------------------------------------- envoyer
-- Du joueur vers le serveur. En solo : appel direct du serveur (même machine), avec le joueur.
function KP.toServer(cmd, args)
    local mode = KP.mode()
    if mode == "client" then
        local player = getSpecificPlayer(0)
        if player then sendClientCommand(player, KP.NET, cmd, args or {}) end
    elseif mode == "sp" then
        if KP.Server and KP.Server.handle then
            KP.Server.handle(cmd, getSpecificPlayer(0), args)
        else
            KP.log("toServer " .. tostring(cmd) .. ": server code not loaded")
        end
    end
end

-- Du serveur vers un joueur (player), ou vers tous (player = nil). En solo : appel direct du joueur.
function KP.toClients(cmd, args, player)
    local mode = KP.mode()
    if mode == "server" then
        if player then
            sendServerCommand(player, KP.NET, cmd, args)
        else
            sendServerCommand(KP.NET, cmd, args)
        end
    elseif mode == "sp" then
        if KP.Client and KP.Client.handle then KP.Client.handle(cmd, args) end
    end
end

-- Du serveur vers les joueurs à moins de `radius` cases de (x, y), sauf `except` (un joueur, ou nil).
-- Renvoie le nombre de joueurs prévenus.
function KP.toNear(cmd, args, x, y, radius, except)
    local n = 0
    for _, p in ipairs(KP.onlinePlayers()) do
        if p ~= except and KP.dist2(x, y, p:getX(), p:getY()) <= radius then
            KP.toClients(cmd, args, p)
            n = n + 1
        end
    end
    return n
end
