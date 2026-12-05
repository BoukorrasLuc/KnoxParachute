-- Knox Parachute : le cœur du mod (fichier partagé : chargé en solo, chez chaque joueur et sur le serveur).
--
-- Ce que fait le mod, en bref (plan complet : docs/plan.md ; recherches : docs/recherche/01 et 02) :
--   1. le joueur porte un parachute plié au dos (objet KnoxParachute.Parachute, un vêtement) ;
--   2. il saute d'un toit : le jeu le fait tomber (IsoGameCharacter.updateFalling, à chaque image) ;
--   3. la voile s'ouvre (toute seule, ou avec la touche du mod) : à chaque image, AVANT que le jeu calcule
--      la chute, le mod plafonne la vitesse de chute du jeu (lastFallSpeed) à environ 1,3 étage par
--      seconde. Le jeu continue de faire descendre le personnage et de trouver le sol tout seul ; il n'y a
--      jamais de vitesse assez grande pour une animation de chute ni pour des dégâts ;
--   4. au sol : le parachute devient « à replier » (KnoxParachute.ParachuteUsed).
--
-- Les chiffres du jeu (42.22.2, docs/recherche/01_chute_et_atterrissage.md § 1.3) :
--   gravité 5,001 étages/s² (FallingConstants.IsoFallAcceleration) ;
--   en dessous de 1,871 étage/s, une « chute » n'en est pas une (ni animation, ni dégâts : isFall) ;
--   en dessous de 2,236 étages/s, aucun dégât (noDamage) ; 5,917 étages/s = mortel.

require "KnoxParachute/KP_CanopyData"

KnoxParachute = KnoxParachute or {}
local KP = KnoxParachute

KP.VERSION = "0.1.10"
KP.NET = "KnoxParachute"        -- nom de « module » de nos messages réseau
KP.MODDATA = "KnoxParachute"

KP.ITEM_PACKED = "KnoxParachute.Parachute"
KP.ITEM_OPEN = "KnoxParachute.ParachuteDeployed"
KP.ITEM_USED = "KnoxParachute.ParachuteUsed"

-- Physique du jeu (vérifiée dans le code du jeu, voir l'en-tête)
KP.G = 5.001                    -- gravité, étages par seconde²
KP.FALL_SPEED = 1.871           -- seuil « chute » du jeu (animation, dégâts possibles au-dessus)
KP.NO_DAMAGE = 2.236            -- seuil « sans dégâts » du jeu

-- Réglages du mod
KP.VC = 1.3                     -- vitesse de descente sous la voile, étages par seconde (option DescentSpeed)
KP.SAFE_IMPACT = 1.75           -- on garde (vitesse + gravité × durée d'une image) sous 1,75 : marge sous 1,871
KP.VC_MIN = 0.25                -- jamais plus lent que ça (même si les images durent très longtemps)
KP.AUTO_MIN_H = 2.0             -- ouverture automatique : au moins 2 étages de vide sous les pieds
KP.OPEN_MIN_H = 1.5             -- ouverture à la touche : au moins 1,5 étage (plus bas : chute normale)
KP.OPEN_TAU = 0.15              -- ouverture : la vitesse rejoint celle de la voile en environ 0,5 s
KP.STEER_SPEED = 2.5            -- pilotage : 2,5 cases par seconde au plus à l'horizontale
KP.GLIDE = 0.8                  -- sans touche, la voile avance doucement (0,8 case par seconde)
KP.STEER_ACCEL = 2.5            -- accélération horizontale (cases par seconde²)
KP.NEAR = 120                   -- le serveur prévient les joueurs à moins de 120 cases d'un parachutiste
KP.MAX_Z = 31                   -- étage le plus haut du jeu (IsoMovingObject.setZ borne z à 31, recherche 01 § 1.1)

-- Où tourne ce code ?
--   "sp"     : solo (tout sur la machine du joueur) ;
--   "client" : le jeu d'un joueur en multijoueur (y compris celui qui « héberge » : son serveur est un
--              AUTRE programme, sans rien en commun avec son jeu) ;
--   "server" : le serveur (dédié, ou lancé par « Héberger »).
function KP.mode()
    if isServer() then return "server" end
    if isClient() then return "client" end
    return "sp"
end

-- Lignes de test dans ~/Zomboid/console.txt, seulement quand le jeu est lancé avec -debug.
function KP.log(msg)
    if getDebug() then
        print("[KnoxParachute] " .. msg)
    end
end

-- Même chose, au plus une ligne toutes les `ms` millisecondes pour une même clé (choses fréquentes).
local logAt = {}
function KP.logEvery(key, ms, msg)
    if not getDebug() then return end
    local now = getTimestampMs()
    if logAt[key] and now < logAt[key] then return end
    logAt[key] = now + ms
    KP.log(msg)
end

-- Lit une option de partie (page « Knox Parachute »), avec une valeur par défaut.
function KP.sandbox(name, default)
    local vars = SandboxVars and SandboxVars.KnoxParachute
    if vars and vars[name] ~= nil then return vars[name] end
    return default
end

-- Vitesse de descente voulue (option DescentSpeed, bornée comme dans sandbox-options.txt).
function KP.descentSpeed()
    local k = tonumber(KP.sandbox("DescentSpeed", 1.0)) or 1.0
    if k < 0.5 then k = 0.5 end
    if k > 1.25 then k = 1.25 end
    return KP.VC * k
end

-- Vitesse permise pendant UNE image de durée dt (secondes). Le jeu, juste après, ajoute g × dt à la
-- vitesse : on veut vitesse + g × dt < 1,75, sous le seuil « chute » (1,871). À 60 images/s, g × dt
-- = 0,08 ; à 10 images/s, 0,5 ; la voile descend donc un peu moins vite quand le jeu rame.
function KP.capFor(vc, dt)
    local cap = KP.SAFE_IMPACT - KP.G * (dt or 0)
    if cap > vc then cap = vc end
    if cap < KP.VC_MIN then cap = KP.VC_MIN end
    return cap
end

function KP.clamp(v, a, b)
    if v < a then return a end
    if v > b then return b end
    return v
end

function KP.dist2(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return math.sqrt(dx * dx + dy * dy)
end

-- ---------------------------------------------------------------- la pose sous la voile
-- Les nœuds d'animation du mod (media/AnimSets/player/*/KP_Canopy*.xml) jouent quand KP_Canopy est vraie.
-- Leur pose est une image fixe de Bob_Idle_BarbellPress02 (bras tendus au-dessus de la tête) : le jeu lit
-- la position dans l'animation dans la variable KP_CanopyGrip (m_TrackTimeToVariable, temps = durée ×
-- valeur). 0,55 : au milieu du haut du mouvement (0,50 à 0,60), où les mains ne bougent pas. Sans cette
-- variable, le jeu jouerait le développé en boucle : il faut la poser partout où l'on pose KP_Canopy (le
-- jeu ne transmet ni l'une ni l'autre aux autres joueurs : chacun les pose sur les parachutistes qu'il voit).
KP.GRIP_VAR = "KP_CanopyGrip"
KP.GRIP_AT = 0.55

function KP.setCanopyPose(player, on)
    player:setVariable("KP_Canopy", on)     -- false plutôt que clearVariable : le jeu ne transmet pas clearVariable
    if on then player:setVariable(KP.GRIP_VAR, KP.GRIP_AT) end
end

-- ---------------------------------------------------------------- l'objet porté au dos
-- L'objet porté au dos (emplacement « dos », le même que les sacs à dos), ou nil.
function KP.backItem(player)
    if not player or not ItemBodyLocation then return nil end
    return player:getWornItem(ItemBodyLocation.BACK)
end

-- Type complet de l'objet du mod porté au dos ("KnoxParachute.Parachute"…), ou nil si ce n'en est pas un.
function KP.backType(player)
    local item = KP.backItem(player)
    if not item then return nil end
    local t = item:getFullType()
    if t == KP.ITEM_PACKED or t == KP.ITEM_OPEN then return t end
    return nil
end

function KP.wearsPacked(player) return KP.backType(player) == KP.ITEM_PACKED end
function KP.wearsOpen(player) return KP.backType(player) == KP.ITEM_OPEN end

-- Remplace l'objet du mod porté au dos par un autre (plié → ouvert → à replier). À n'appeler que là où
-- l'inventaire fait foi : sur le serveur en multijoueur (OnClientCommand), ou en solo. Même suite que
-- le jeu pour un vêtement qui change de forme (ISClothingExtraAction:complete, 42.22.2) : retirer l'ancien
-- (porté et inventaire), ajouter le nouveau, le porter ; les send* préviennent le joueur et les autres
-- en multijoueur (ils ne font rien en solo). wear = false : le nouvel objet reste dans l'inventaire.
-- Renvoie le nouvel objet, ou nil si l'objet porté n'est pas celui attendu.
function KP.swapWorn(player, fromType, toType, wear)
    local old = KP.backItem(player)
    if not old or old:getFullType() ~= fromType then return nil end
    local inv = player:getInventory()
    local new = instanceItem(toType)
    if not new then
        KP.log("swapWorn: cannot create " .. tostring(toType))
        return nil
    end
    new:setCondition(old:getCondition())
    if old:hasModData() then new:copyModData(old:getModData()) end
    player:removeWornItem(old, false)
    inv:Remove(old)
    sendRemoveItemFromContainer(inv, old)
    inv:AddItem(new)
    sendAddItemToContainer(inv, new)
    if wear then
        player:setWornItem(new:getBodyLocation(), new)
        sendClothing(player, new:getBodyLocation(), new)
    end
    syncVisuals(player)
    triggerEvent("OnClothingUpdated", player)
    return new
end

-- ---------------------------------------------------------------- sons
-- Joue un son du mod à une position, ICI seulement. Chaque joueur joue lui-même les sons de chaque voile
-- qu'il voit (la sienne, celles des autres d'après le serveur) : en multijoueur, playSoundImpl n'est pas
-- envoyé sur le réseau ; playSound le serait (aux voisins, qui l'entendraient deux fois : recherche
-- Dragon Bloodline 07 § 4). Le serveur ne joue aucun son. Renvoie l'émetteur et le numéro du son.
function KP.playAt(name, x, y, z)
    local mode = KP.mode()
    if mode == "server" then return nil, 0 end
    local world = getWorld()
    local emitter = world and world:getFreeEmitter(x, y, z)
    if not emitter then return nil, 0 end
    if mode == "client" then
        return emitter, emitter:playSoundImpl(name, false, nil)
    end
    return emitter, emitter:playSound(name)
end

-- Un son en boucle qui suit une voile (le vent). s = { e = émetteur, id = son } ou nil.
function KP.loopFollow(s, name, x, y, z)
    if s and s.e and s.id and s.id ~= 0 and s.e:isPlaying(s.id) then
        s.e:setPos(x, y, z)
        return s
    end
    if s and s.failed then return s end
    local e, id = KP.playAt(name, x, y, z)
    if not e or not id or id == 0 then return { failed = true } end
    return { e = e, id = id }
end

function KP.loopStop(s)
    if s and s.e and s.id and s.id ~= 0 then s.e:stopSound(s.id) end
    return nil
end

-- Case d'air créée en l'air (KP_Client.keepVisible, KP_View) : remplit la colonne EN DESSOUS jusqu'à l'étage 1.
-- 0.1.9, preuve dans le code du jeu 42.22.2 : une case d'étage z sans case en (x, y, z - 1) compte comme un
-- plafond (FBORenderCutaways$ChunkLevelData.calculateOccludingSquares : shouldRenderSquare, puis
-- getVisionMatrix(0, 0, -1) OU case du dessous absente), et le sol qu'elle cache n'est plus dessiné
-- (FBORenderOcclusion.isOccluded) : des carrés noirs sur le sol autour du parachutiste haut dans le ciel.
-- Avec une case vide dessous, la colonne n'est plus un plafond. Rien à faire à l'étage 1 : le sol (étage 0)
-- existe toujours dans un morceau de carte chargé. Renvoie le nombre de cases créées.
function KP.fillBelow(cell, x, y, zi)
    local made = 0
    if zi < 2 or cell:getGridSquare(x, y, zi - 1) ~= nil then return 0 end
    for z = zi - 1, 1, -1 do
        if cell:getGridSquare(x, y, z) == nil then
            if cell:createNewGridSquare(x, y, z, true) then made = made + 1 end
        end
    end
    return made
end
