# P2 — L'objet parachute de Knox Parachute (B42.22.2) : fabrication, port, voile visible, butin, sons

Recherche seule (rien modifié ; physique de la chute : autre agent). ✅ prouvé (fichier:ligne, Classe.méthode@octet),
D déduit, ⏳ à vérifier en jeu. `PZ` = `…/Project Zomboid.app/Contents/Java`, `GEN` = `PZ/media/scripts/generated`,
`PSD` = pz-scripts-data local (`RetroRayGun/tools/PZ-API-Docs/external/pz-scripts-data/data/blocks/`, **42.21.0**),
`W` = mods Workshop (lus, jamais lancés). Classes lues avec `disasm.py` dans `dossier de travail (non versionné)/objet_parachute/`.

## 1. Fabrication (`craftRecipe`)

### 1.1 Clés vérifiées (jeu + PSD + mods de l'utilisateur testés en jeu)

| Clé / syntaxe | Preuve |
|---|---|
| `timedAction`, `time`, `Tags`, `category`, `SkillRequired`, `xpAward`, `NeedToBeLearn`, `AutoLearnAny`, `AllowBatchCraft`, `OnCreate`, `Tooltip` | `PSD/craftRecipe.yaml:119-403` (aucune n'est `deprecated` ; seule `Animation` est `isUseless`, :125-126) ; nombre d'emplois vanilla : `Tags` 623, `NeedToBeLearn` 260, `AutoLearnAny` 126, `AllowBatchCraft` 112 (grep sur `GEN/recipes/*.txt`) |
| `item N [Base.A;Base.B]`, `item N tags[base:x;base:y]`, `mode:keep` / `destroy` (défaut), `flags[…]`, `mappers[…]` | `PSD/inputs.yaml:9-40` ; `RRG_Recipes.txt:29-30` |
| Recettes de l'utilisateur qui marchent en jeu | RRG `CHANGELOG.md:155` ✅ (`NeedToBeLearn` appris par la revue) et `:212` ✅ (recette d'ouverture de boîte) |
| Liste de drapeaux d'entrée du jeu | constantes de `InputFlag.class` : `IsEmpty`, `IsEmptyContainer`, `IsNotWorn`, `NoBrokenItems`, `InheritCondition`, `InheritColor`, `MayDegradeLight`, `IsNotDull`, `DontReplace`, `ItemCount`, … ✅ |
| `IsEmpty` sur un sac = sac vide | `InputScript.doesItemPassIsOrNotEmptyAndFullTests@13-23` : `IsEmpty` → `InventoryContainer.isEmpty()` ✅ |
| Durée affichée = `time / 10` s | `PZ/media/lua/client/Entity/ISUI/CraftRecipe/ISCraftRecipeInfoBox.lua:49-50` ✅ |
| `AnySurfaceCraft` = « Surface nécessaire : oui » ; `InHandCraft` = « non » | `ISCraftRecipeInfoBox.lua:52-55` ✅ |
| Objet qui se vide (fil, ruban) : le nombre compte des **utilisations** | `RRG_Recipes.txt:5-9` ; Thread `UseDelta = 0.05` = 20 utilisations (`GEN/items/drainable.txt:2277`), DuctTape 0.25 = 4 (`:473`) |
| Remplacement d'objet selon l'entrée (`itemMapper`) | `GEN/recipes/recipes_tailoring_leatherAndHide.txt:481-503` (AssembleSmallFramepack) ✅ |

### 1.2 « N'importe quel sac à dos »

- **Aucun tag ne regroupe les sacs à dos** (tags des 56 sacs au dos de `GEN/items/container.txt` : `base:isfirefuel`,
  `base:ignorezombiedensity`… ; `base:duffelbag` = BurglarBag, Police, Sheriff, SWAT) ✅ → une **liste**.
- Sacs à dos à bretelles (`CanBeEquipped = base:back`) : `Bag_Schoolbag` (:49), `_Kids`, `_Medical`, `_Patches`,
  `_Travel`, `Bag_NormalHikingBag` (:101), `Bag_HikingBag_Travel`, `Bag_BigHikingBag` (:128), `_Travel`,
  `Bag_SurvivorBag` (:155), `Bag_ALICEpack` (:181), `_Army`, `_DesertCamo`, `Bag_CrudeLeatherBag` (:5338),
  `Bag_CrudeTarpBag` ✅ (« Small/Hiking/Big Hiking/Military/Small Leather/Small Tarp Backpack »,
  `Translate/EN/ItemName.json:104-250`). Exclus : sacs de sport (:321…), housses d'armes, sac d'hydratation (:5975).
- `flags[IsEmpty;IsNotWorn]`, comme le jeu pour un sac consommé (`recipes_tailoring.txt:849`) ✅.

### 1.3 Matériaux vanilla et niveau

| Rôle | Entrée | Preuve |
|---|---|---|
| Voile | `item 4 tags[base:sheet]` (seul `Base.Sheet`, poids 1,0) | tag : `GEN/items/normal.txt:10516` |
| Suspentes | `item 4 tags[base:rope]` (`Rope` ou `SheetRope`, 0,8) | `normal.txt:10317`, `:10528` |
| Couture | `item 10 tags[base:thread]` (10 utilisations sur 20) | `drainable.txt:2277` |
| Renforts | `item 2 [Base.DuctTape]` (2 utilisations sur 4) | `drainable.txt:473` |
| Outils gardés | `tags[base:sewingneedle]` + `tags[base:scissors;base:sharpknife]`, `mode:keep` | même ligne que `SewCrudeLeatherBackpack`, `recipes_tailoring_leatherAndHide.txt:456-478` |
| Variante bâche | `item 2 [Base.Tarp]` (2,0 chacune) dans une 2e recette | `normal.txt:10338` |

- Niveau : sacs à dos fabriqués du jeu = **Couture 5** + `NeedToBeLearn` (`…leatherAndHide.txt:456-503`), poncho en
  bâche = Couture 1 (`…garbageTapeAndTarp.txt:148-166`). Proposé : **Couture 4**, 40 XP, `AnySurfaceCraft` (une table),
  sans poste ; option `NeedToBeLearn = true` + `AutoLearnAny = Tailoring:6`.
- Une liste peut donner un nombre par objet (`3:Base.DuctTape;1:Base.Rope`, `…leatherAndHide.txt:493`) ; D : donc
  `item 4 [Base.Sheet;2:Base.Tarp]` = 4 draps **ou** 2 bâches ⏳.

### 1.4 Recettes prêtes à adapter (écrites d'après la syntaxe vérifiée)

```
module KnoxParachute
{
    imports { Base }
    craftRecipe KP_SewParachute
    {
        timedAction = SewingCloth,
        time = 600,
        Tags = AnySurfaceCraft,
        category = Tailoring,
        SkillRequired = Tailoring:4,
        xpAward = Tailoring:40,
        AllowBatchCraft = false,
        inputs
        {
            item 1 tags[base:scissors;base:sharpknife] mode:keep flags[IsNotDull;MayDegradeLight],
            item 1 tags[base:sewingneedle] mode:keep flags[MayDegradeLight],
            item 1 [Base.Bag_Schoolbag;Base.Bag_Schoolbag_Kids;Base.Bag_Schoolbag_Medical;Base.Bag_Schoolbag_Patches;Base.Bag_Schoolbag_Travel;Base.Bag_NormalHikingBag;Base.Bag_HikingBag_Travel;Base.Bag_BigHikingBag;Base.Bag_BigHikingBag_Travel;Base.Bag_SurvivorBag;Base.Bag_ALICEpack;Base.Bag_ALICEpack_Army;Base.Bag_ALICEpack_DesertCamo;Base.Bag_CrudeLeatherBag;Base.Bag_CrudeTarpBag] flags[IsEmpty;IsNotWorn],
            item 4 tags[base:sheet],
            item 4 tags[base:rope],
            item 10 tags[base:thread],
            item 2 [Base.DuctTape],
        }
        outputs
        {
            item 1 KnoxParachute.Parachute,
        }
    }
}
```
`KP_RepackParachute` : même forme, `time = 300`, `Tags = InHandCraft`, `xpAward = Tailoring:5`, entrée unique
`item 1 [KnoxParachute.ParachuteUsed] flags[InheritCondition]` (drapeau vanilla, `recipes.txt:166`), sortie
`KnoxParachute.Parachute`. `SewingCloth` existe (`GEN/timedactions.txt:617-626`) ✅. `Recipes.json` : clé = nom de la
recette (`Translate/EN/Recipes.json:1107` « MakeTentKit », RRG `Translate/FR/Recipes.json`) ✅.

## 2. L'objet porté

### 2.1 Comment porter un objet au dos en 42.22

| Façon | Exemple vanilla | Verdict |
|---|---|---|
| Vêtement : `ItemType = base:clothing`, `BodyLocation = base:back` | `KnapsackSprayer`, `GEN/items/clothing.txt:24538-24568` | ✅ **retenu** : pas de contenu à déplacer quand on change l'objet |
| Sac : `ItemType = base:container`, `CanBeEquipped = base:back` | tous les sacs (`container.txt:49-73`) | possible, mais il faudrait vider ou déplacer le contenu à chaque changement d'état |
| Objet normal + tag `base:wearable` + `CanBeEquipped` | seul `ManPackRadio`, qui est une **radio** (`radio.txt:170-201`) | ❌ : `InventoryItem.canBeEquipped()` renvoie `null` (méthode vide) ; seuls `InventoryContainer` et `Radio` lisent ce champ ✅ ; PSD le dit aussi (`item.yaml:385-392` : `base:container`/`base:radio`) |
| Emplacement à soi : `ItemBodyLocation.register("KnoxParachute:Parachute")` dans `media/registries.lua`, puis `BodyLocations.getGroup("Human"):getOrCreateLocation(…)` | ALICE Gear 3610005735 (`common/media/registries.lua`, `…/NPCs/CustomBodyLocationsAliceSystem.lua`), KATTAJ1 3470422050 | possible (sac à dos + parachute en même temps), mais les deux modèles se chevauchent dans le dos ; l'ordre de dessin suit l'ordre de déclaration (`BodyLocations.lua:1`), `moveLocationToIndex` existe (`BodyLocationGroup`) ✅ |

- Port : `ISWearClothing:complete` → `setWornItem(item:getBodyLocation(), item)` (`…/TimedActions/ISWearClothing.lua:119-121`) ✅.
- **Avec un sac à dos : impossible**, même emplacement `base:back` (`BodyLocations.lua:113`) : `WornItems.setItem@1-106`
  retire l'objet du même emplacement (sauf `isMultiItem`) et les `isExclusive` ; l'infobulle le montre
  (`ISInventoryPaneContextMenu.lua:1690-1696`) ✅. Sacoche, banane et brelage restent portables (`BodyLocations.lua:98-104`).
- Poids porté × **0,3** (`InventoryItem.getEquippedWeight` × `EquippedOrWornEncumbranceMultiplier`, `defines.lua:60`) ✅.
  Repères : sac de randonnée 1,2 (`container.txt:105`), radio à dos 15 (`radio.txt:174`). Proposé : 6,0 (1,8 porté).
- Clés de PSD `item.yaml` : `BodyLocation` :300, `ClothingItem` :541, `CanHaveHoles` :424, `RunSpeedModifier` :2353,
  `DiscomfortModifier` :797, `WorldStaticModel` :2876, `ConditionMax` :628 (défaut 10) ; **dépréciées en 42.13** : `Type`
  (→ `ItemType`, :1422-1425), `DisplayName` (→ traduction, :1428) ✅. `DisplayCategory` `Accessory` ou `Bag`
  (`IG_UI.json:236`, `:240`). Icône `Icon = KP_Parachute` → `media/textures/Item_KP_Parachute.png`, 32 × 32 comme RRG/PSB.

### 2.2 Apparence portée et au sol

- Le plus simple : `ClothingItem = Bag_ALICEpack` (aucun fichier à nous). Les noms de ClothingItem sont globaux : ALICE
  (module `ALICE`) écrit `ClothingItem = AliceBackpack` sans module (`W/3610005735/…/AliceVestItems.txt:1`, `:293`) ✅ ;
  pour un nom vanilla depuis notre module, même mécanisme (D ⏳).
- Texture à nous : notre XML garde le maillage vanilla (`clothingItems/Bag_ALICEpack.xml`) ; `textureChoices` = chemin
  sous `media/textures/` (`clothes\bag\alicepack_green` → `clothes/bag/ALICEpack_Green.png` ✅ ; ALICE `AliceBackpackV1`
  → `media/textures/AliceBackpackV1.png` ✅). Peindre en Python sur les UV du maillage, sans copier l'image du jeu.
  Il faut `media/fileGuidTable.xml` (comme ALICE) et un GUID neuf.
- Au sol `WorldStaticModel = ALICE_Pack_Ground` (`GEN/models_items.txt:3673-3677`, texture ⏳) ; en main
  `Bag_ALICEpack_RHand holdingbagright` (`container.txt:197`).

```xml
<?xml version="1.0" encoding="utf-8"?>
<clothingItem>
	<m_MaleModel>skinned\backpacks\m_alice_pack</m_MaleModel>
	<m_FemaleModel>skinned\backpacks\f_alice_pack</m_FemaleModel>
	<m_GUID>NOUVEAU-GUID-uuid4</m_GUID>
	<m_Static>false</m_Static>
	<m_AllowRandomHue>false</m_AllowRandomHue>
	<m_AllowRandomTint>false</m_AllowRandomTint>
	<m_AttachBone></m_AttachBone>
	<textureChoices>KnoxParachute\KP_ParachutePack</textureChoices>
</clothingItem>
```
(`media/clothing/clothingItems/KP_ParachutePack.xml` + un bloc `<files><path>…</path><guid>…</guid></files>`.)

### 2.3 Un état sur l'objet (ModData) ou trois objets ?

- Les **autres** clients reçoivent d'un objet porté : `itemId`, `itemType`, `location`, `tint`, `baseTexture`,
  `textureChoice` (`SyncClothingPacket$ItemDescription`) ✅ et le recréent **par son type**
  (`SyncClothingPacket.process@194-237` : `InventoryItemFactory.CreateItem`, `WornItems.setItem`) ✅. **Pas de ModData.**
- `syncItemModData` n'agit que sur le serveur (`GameServer.server`, `sendToRelative`) et l'objet est cherché dans son
  conteneur (`SyncItemModDataPacket.parse@1-28`) : ⏳ douteux pour la copie d'un autre joueur.
- ⇒ **Trois types**, comme parapluie ouvert/fermé (`recipes.txt:159-202`) ou pulvérisateur rangé/sorti
  (`clothing.txt:24547-24550`) : `Parachute` (plié, porté) ; `ParachuteDeployed` (porté pendant la descente = voile
  ouverte, jamais en butin) ; `ParachuteUsed` (`base:normal`, non portable) → « Replier ». La copie garde état et
  ModData (`ISClothingExtraAction.lua:105-108`).
- **Le changement se fait sur le serveur** : suite vanilla `ISClothingExtraAction:complete` (`:121-148`), lancée sur le
  serveur (`NetTimedAction.perform` → `complete`) ✅ ; `sendClothing`/`sendAddItemToContainer` ne font rien hors serveur
  (`GameServer.server` en tête de `LuaManager$GlobalObject.sendClothing`, `.sendAddItemToContainer`) ✅.

```lua
-- shared/ : appelé par OnClientCommand (serveur) ou directement en solo.
function KP.swapWorn(player, fromType, toType, wear)
    local old = player:getWornItem(ItemBodyLocation.BACK)
    if not old or old:getFullType() ~= fromType then return false end
    local inv = player:getInventory()
    local new = instanceItem(toType)
    new:setCondition(old:getCondition())
    if old:hasModData() then new:copyModData(old:getModData()) end
    player:removeWornItem(old, false)
    inv:Remove(old);    sendRemoveItemFromContainer(inv, old)
    inv:AddItem(new);   sendAddItemToContainer(inv, new)
    if wear then
        player:setWornItem(new:getBodyLocation(), new)
        sendClothing(player, new:getBodyLocation(), new)
    end
    syncVisuals(player)
    triggerEvent("OnClothingUpdated", player)
    return true
end
```
(Présentes dans Umbrella 42.22.2 : `IsoGameCharacter.lua:2050`, `:3815`, `:2998` ; `__global.lua:2468`, `:3028`, `:1797` ;
`ItemBodyLocation.lua:21`.)

### 2.4 Objets prêts à adapter

```
module KnoxParachute
{
    imports { Base }
    item Parachute
    {
        DisplayCategory = Accessory,
        ItemType = base:clothing,
        Weight = 6.0,
        Icon = KP_Parachute,
        BodyLocation = base:back,
        BloodLocation = Bag,
        CanHaveHoles = false,
        ClothingItem = KP_ParachutePack,
        WorldStaticModel = ALICE_Pack_Ground,
        ReplaceInPrimaryHand = Bag_ALICEpack_RHand holdingbagright,
        ReplaceInSecondHand = Bag_ALICEpack_LHand holdingbagleft,
        RunSpeedModifier = 0.95,
        DiscomfortModifier = 0.2,
        ConditionMax = 10,
        Tooltip = Tooltip_KP_Parachute,
    }
}
```
`ParachuteDeployed` : la même chose, autre `Icon`. `ParachuteUsed` : `ItemType = base:normal`, `Weight = 7.0`, sans
`BodyLocation` ni `ClothingItem` (donc pas d'option « Porter »), même `WorldStaticModel`.
Traductions (format JSON de l'utilisateur, RRG `Translate/EN/ItemName.json`, chargées en jeu : RRG CHANGELOG ✅) :
`media/lua/shared/Translate/FR/ItemName.json` → `{"KnoxParachute.Parachute": "Parachute", …}` ; `Tooltip.json` →
`{"Tooltip_KP_Parachute": "…"}`.

## 3. La voile ouverte au-dessus du joueur

### 3.1 Options

| Option | Comment | Coût et risques |
|---|---|---|
| **(a) Modèle 3D immobile + `Render3DItem`** (comme DBL) | `.glb` généré en Python, un objet caché par image (`DBL_Frames.txt:8-14`), modèle `static = true, undoCoreScale = true` (`DBL_Models3D.txt:9-16`), dessiné dans `Events.RenderOpaqueObjectsInWorld` (`DBL_Render.lua:264-299`) | ✅ marche en jeu (DBL CHANGELOG 0.2.1 : préchargement, 3D bien orientée, cachée par les toits). Seulement des modèles **sans squelette** ; option du jeu « Display 3D Items » requise (`getCore():isOption3DGroundItem()`, `Core.lua:855`) ; préchargement hors écran (`DBL_Render.lua:206-252`) ; la case de lumière ne doit pas être nil (`:255-262`) ; `rot >= 0` (`docs/modele3d.md`). Local : chaque client dessine |
| (b) Image 2D | `Events.OnPreUIDraw` + `getRenderer():render(tex, …)`, position par `isoToScreenX/Y` (`DBL_Render.lua:170-183`, `:315`, `:446`) | peu cher ; dessinée par-dessus le monde (passe devant les toits), lumière et zoom à faire à la main. **Bon secours** quand l'option 3D est coupée |
| (c1) Voile = modèle du vêtement `ParachuteDeployed` | XML `m_Static = true` + `m_AttachBone` (292 vêtements vanilla attachés à `Bip01_Head`, 7 à `Bip01_Pelvis`, grep `PZ/media/clothing/clothingItems`) | envoyé à tous par le jeu (§ 2.3), visible sans l'option 3D. ⏳ : très grand modèle dans le dessin du personnage, la voile suit les mouvements de l'os pendant l'animation de chute, et **elle disparaît avec le joueur distant** quand le jeu le retire du monde en l'air (DBL `docs/recherche/06_mp_vol_anticheat.md:57-66`, ⏳) |
| (c2) Comme le parapluie | parapluie ouvert = objet tenu (`UmbrellaBlack` : `StaticModel` = maillage `Umbrella_Open`, `primaryAnimMask = HoldingUmbrellaRight`, `GEN/items/normal.txt:8835-8849`, `GEN/models_items.txt:872-881`), ouvert par la recette `OpenUmbrella` (`recipes.txt:159-180`) | la voile serait accrochée à la main et suivrait le bras. Utile en revanche : le jeu a déjà une **pose de chute avec le bras levé** (`AnimSets/player/maskingright/fall_loop_umbrellaright.xml`, `Bob_FallIdle_Umbrella` si `bFalling`, et `land_gentle_umbrellaright.xml`) ⏳ |
| (c3) Point d'attache à soi | `attachment … { bone = … }` ajouté à `model FemaleBody/MaleBody` + `AttachedLocations` (KATTAJ1 `KATTAJ1_Holster_Gun_Locations.txt:1-20`, `KATTAJ1_AttachedLocations.lua:1-5`) | redéfinit le modèle du corps vanilla (compatibilité) ; mêmes limites que (c1) |

### 3.2 Recommandation : (a), avec (b) en secours

- Repère DBL (`docs/modele3d.md` « Bilan » : 1 unité = 1 case, +Y en haut, 1 étage = 2,449 unités, personnage
  1,47 case). Origine aux pieds ; dôme de **5 cases**, bord à Y ≈ 3,7 (1,5 étage), sommet ≈ 4,6 ; 8 à 12 suspentes
  (triangles fins) jusqu'aux épaules (Y ≈ 1,3) ; 4 images d'ouverture + 2 de « respiration » ; texture à bandes.
- `Render3DItem(image, caseLumière, x, y, z, cap)`, images préchargées au début comme DBL ; sinon l'image 2D.

### 3.3 Faire voir « voile ouverte » aux autres joueurs

1. Le client du sauteur décide l'ouverture (agent physique), la dessine tout de suite et envoie
   `sendClientCommand(joueur, "KnoxParachute", "open", {seq=n})`.
2. Le serveur (`OnClientCommand`) vérifie (porte `Parachute`, en l'air, délais), fait `KP.swapWorn(p,
   "KnoxParachute.Parachute", "KnoxParachute.ParachuteDeployed", true)` et envoie aux joueurs proches
   `sendServerCommand(autre, "KnoxParachute", "canopy", {id=onlineID, open=true, x, y, z, seq})`.
3. Pendant la descente, la position **exacte** vient de nos messages (≈ 5/s ≪ 300 paquets/s, `multijoueur.md` § 2) :
   la copie distante a un z **entier** et peut être retirée du monde au-dessus d'un champ
   (`06_mp_vol_anticheat.md:30-34`, `:57-66`). Réutiliser le message de position de l'agent physique s'il existe.
4. Au sol : `"landed"` → le serveur change `ParachuteDeployed` (porté) en `ParachuteUsed` (non porté), envoie `open=false`.
5. Repli (arrivée en cours de descente) : un client qui voit `ParachuteDeployed` porté par un joueur distant
   (`getWornItem(ItemBodyLocation.BACK)`, § 2.3) dessine la voile à sa position.
6. Solo : appeler les fonctions serveur et client directement (`multijoueur.md` § 2) ; `getOnlinePlayers()` y renvoie une
   liste vide (`LuaManager$GlobalObject.getOnlinePlayers@0-27`) : prendre `getSpecificPlayer(0)`.

Images de la voile, forme de DBL : `model KP_Canopy_<n>` (`mesh = KnoxParachute/KP_Canopy_<n>`, `texture = …`,
`static = true`, `scale = 1.0`, `undoCoreScale = true`, `DBL_Models3D.txt:9-16`) + `item KP_Canopy_<n>` (`base:normal`,
`Weight = 0`, `WorldStaticModel = KnoxParachute.KP_Canopy_<n>` — avec le module, sinon cherché dans `Base` seulement :
DBL `docs/modele3d.md` ; `DBL_Frames.txt:8-14`).

## 4. Butin (facultatif)

Lancé : `python3 -I -B ~/.claude/skills/pz-mod-docs/scripts/pz_where.py --list …` (jeu 42.22.2) ✅ :

| Liste | Où (pièces sur la carte) | Repère vanilla | Poids proposé |
|---|---|---|---|
| `ArmySurplusBackpacks` (`ProceduralDistributions.lua:1229`) | `armysurplus` (9 pièces : Louisville, Muldraugh, Irvington…), `pawnshop` (13) | ALICE armée 10, désert 6 | 1 |
| `ArmyStorageOutfit` (`:1167`) | `armystorage` (19 pièces, surtout près du **Knox Boundary Camp**), `pawnshop` | `Hat_Army` 1, veste 6 | 1 |
| `LockerArmyBedroom` | `armytent` (40 pièces) | plus fréquent : 4 | 0,3 |
| `ArmyBunkerStorage` | `oldarmy` (5 pièces, 1 bâtiment) | plus fréquent : 4 | 2 |

- **`ArmyHangarOutfit` n'est tirée par aucune pièce** (pz_where : « n'y apparaîtra JAMAIS ») ✅ ; aucune liste
  aéroport/aviation (grep `airport|hangar|aviat|plane|pilot` dans `ProceduralDistributions.lua`) ✅.
- Méthode : `KP_Loot.lua` comme `RRG_Loot.lua:15-60` ({poids, liste} + option), puis `pz_where.py --loot <f>` et
  `loot_chance.py --mod-loot <f> --item KnoxParachute.Parachute --scripts <dossier>` (`sources-outils.md` § 3).
  Seul `Parachute` va dans le butin.

## 5. Sons

| Moment | Son vanilla (nom → évènement FMOD) | Preuve |
|---|---|---|
| Ouverture (tissu) | `CurtainSheetOpen` → Object/Curtain/Open ; `TentPutUp` → Object/Tent/PutUp ; `TentOpen` | `GEN/sounds/objects/sounds_object_curtain.txt:66`, `…_tent.txt:3`, `…_largecontainers.txt:768` |
| « Whoosh » | `UmbrellaSwing` | `GEN/sounds/weapons/sounds_melee_bluntlong.txt:1857` |
| Vent en boucle | `WindowWind` → Object/Window/Wind ; `TentAmbiance` → World/Object/Tent | `…_window.txt:57` ; `GEN/sounds/sounds_ambience.txt:14` |
| Atterrissage | `LandLight`, `LandHeavy` → Character/Foley/Land/* | `GEN/sounds/player/sounds_player_foley.txt:156`, `:129` |

- ⏳ Les scripts ne disent pas si un évènement FMOD boucle (c'est dans les banques) : écouter en jeu. Plus sûr pour le
  vent : un `KP_Wind.wav` généré avec `loop = true`, comme `PSB_Hum` (`PSB_Sounds.txt:36-40`, vérifié en jeu, PSB
  CHANGELOG ✅). ⏳ Le jeu joue sans doute déjà `LandLight`/`LandHeavy` en fin de chute : ne pas les rejouer.
- MP (DBL `07_mp_effets.md` § 4) : `emitter:playSound` sur un client est **relayé** (≥ 70 cases) ;
  `playSoundImpl(nom, false, nil)` est **local**. Chaque client joue en local d'après l'état reçu (ouverture, vent qui
  suit la voile par `setPos`, arrêt à `open=false`) : pas de double son, même si le joueur distant est retiré du monde.

## Recommandations pour Knox Parachute

1. Parachute = **vêtement au dos** (`base:clothing`, `BodyLocation = base:back`) : il remplace le sac à dos ; pas de
   `registries.lua` en 0.1 (emplacement à soi plus tard si l'utilisateur veut les deux).
2. **Trois types** (plié / déployé / à replier), changés **sur le serveur** par `KP.swapWorn` (suite vanilla), appelé
   directement en solo.
3. Recette de couture (Couture 4, table, sac vide parmi 15, draps, cordes, fil, ruban, aiguille et ciseaux gardés) et
   recette « Replier » qui garde l'état ; pas de `NeedToBeLearn` en 0.1.
4. Apparence 0.1 : maillage et modèle au sol du sac ALICE vanilla, par leur nom ; icônes 32 × 32 générées.
5. Voile : 6 `.glb` immobiles générés en Python, `Render3DItem` sur chaque client, préchargés ; image 2D sans l'option 3D.
6. « Ouvert » + position exacte : client → serveur (vérifie) → clients proches ; type porté `ParachuteDeployed` en repli.
7. Sons joués en local par chaque client d'après l'état ; vent en boucle généré.
8. Butin rare : `ArmySurplusBackpacks`, `ArmyStorageOutfit` (près de Fort Knox), `LockerArmyBedroom`,
   `ArmyBunkerStorage`, mesuré avec `loot_chance.py`.

## Pièges

- `CanBeEquipped` n'est lu que pour un sac ou une radio : un objet normal + `base:wearable` ferait `setWornItem(nil, …)`
  (`ISWearClothing.lua:116-118`).
- Pas de tag « sac à dos » (`base:duffelbag` = 4 sacs de sport). Sans `IsEmpty`, un sac plein pourrait partir avec son
  contenu ⏳.
- Le ModData d'un objet n'arrive pas aux autres joueurs ; changer inventaire ou objet porté sur un client MP ne compte
  pas (`send*`/`sync*` ne font rien hors serveur).
- Chez les autres, un joueur en l'air a un z entier, 200 ms de retard et peut être retiré du monde ⏳ : ne pas y
  accrocher la voile.
- `Render3DItem` : modèles sans squelette ; rien sans « Display 3D Items » ; préchargement ; module dans `WorldStaticModel`.
- `ArmyHangarOutfit` est une liste morte ; `Type` et `DisplayName` sont dépréciés (42.13).
- Fil et ruban : le nombre compte des utilisations. Noms de ClothingItem globaux : préfixer `KP_` ; XML à soi =
  `fileGuidTable.xml` + GUID neuf. PSD local en 42.21.0 : vérifier une clé douteuse dans `GEN/` (42.22.2).
- Ne pas jouer deux fois un son, une fois relayé par `playSound` et une fois en local depuis l'état.
