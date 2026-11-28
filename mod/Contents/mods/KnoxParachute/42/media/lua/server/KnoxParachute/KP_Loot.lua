-- Knox Parachute : où trouver un parachute plié (seul le parachute PLIÉ est dans le butin).
-- Chaque ligne : { poids, "NomDeLaListe" }. Le poids est à peu près la chance (en %) à chaque tirage du
-- meuble, chaque objet de la liste étant tiré à part (ItemPickerJava, jeu 42.22.2 ; skill pz-mod-docs).
-- Listes de l'armée (recherche docs/recherche/02_objet_recette_voile.md, § 4, vérifiées avec pz_where.py) :
--   ArmySurplusBackpacks : sacs des surplus de l'armée (aussi chez les prêteurs sur gages) ;
--   ArmyStorageOutfit    : tenues des dépôts de l'armée (surtout près du camp militaire de Knox) ;
--   LockerArmyBedroom    : casiers des tentes de l'armée ;
--   ArmyBunkerStorage    : réserves du vieux bunker de l'armée.
-- (ArmyHangarOutfit, qui aurait été logique, n'est tirée par AUCUNE pièce du jeu : pas utilisée.)
--
-- L'option de partie « Multiplicateur de butin du parachute » multiplie ces poids (0 = jamais).
-- Les listes sont remplies au chargement du jeu, avant que les options de la sauvegarde soient connues :
-- on les remplit à nouveau ensuite si l'option a changé (même méthode que Retro Ray Gun et Plasma Saber).
-- Le butin se tire sur le serveur en multijoueur (et chez le joueur en solo) : ce fichier est dans server/.

require "Items/ProceduralDistributions"
require "KnoxParachute/KP_Core"

local KP = KnoxParachute

local LOOT = {
    ["KnoxParachute.Parachute"] = {
        { 1.0, "ArmySurplusBackpacks" },
        { 1.0, "ArmyStorageOutfit" },
        { 0.3, "LockerArmyBedroom" },
        { 2.0, "ArmyBunkerStorage" },
    },
}

local PREFIX = "KnoxParachute."
local touched = {}
local appliedMultiplier

local function lootMultiplier()
    local m = tonumber(KP.sandbox("LootMultiplier", 1.0)) or 1.0
    if m < 0 then m = 0 end
    return m
end

local function insertLoot(multiplier)
    if multiplier <= 0 then return end
    for fullType, entries in pairs(LOOT) do
        for _, e in ipairs(entries) do
            local list = ProceduralDistributions.list[e[2]]
            if list and list.items then
                table.insert(list.items, fullType)
                table.insert(list.items, e[1] * multiplier)
                touched[list] = true
            else
                print("[KnoxParachute] loot list not found: " .. e[2])
            end
        end
    end
end

local function removeLoot()
    for list in pairs(touched) do
        local items = list.items
        for i = #items - 1, 1, -2 do
            if type(items[i]) == "string" and string.sub(items[i], 1, #PREFIX) == PREFIX then
                table.remove(items, i + 1)
                table.remove(items, i)
            end
        end
    end
    touched = {}
end

local function onPreDistributionMerge()
    appliedMultiplier = lootMultiplier()
    insertLoot(appliedMultiplier)
end

local function onInitGlobalModData()
    local m = lootMultiplier()
    if m == appliedMultiplier then return end
    removeLoot()
    appliedMultiplier = m
    insertLoot(m)
    if not isClient() then
        ItemPickerJava.Parse()
    end
    print("[KnoxParachute] loot multiplier from the save options: " .. tostring(m))
end

Events.OnPreDistributionMerge.Add(onPreDistributionMerge)
Events.OnInitGlobalModData.Add(onInitGlobalModData)
