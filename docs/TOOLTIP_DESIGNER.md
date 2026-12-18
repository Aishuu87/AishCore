# Concepteur d'infobulles — étude de faisabilité

État : **phases 1 à 3 faites** (socle, concepteur, objets / sorts / auras / unités). Base de comparaison :
PrettyTooltip 1.5.2 (FallenShard, licence MIT).

## Concepteur (`UI/TooltipDesigner.lua`, `/aishtooltip`, bouton « Éditer les infobulles » de la page)

- Onglets Objets / Sorts & auras / Unités, case « Actif pour ce type » (`designItems` / `designSpells` / `designUnits`).
- Liste : tous les éléments du type (`TP.ELEMENTS`, ceux absents du gabarit ajoutés à la fin), rangés sous 3 titres
  de zone (en-tête / corps / pied). Glisser sous un titre = ordre **et** zone (`MoveToZone`, le gabarit reste trié par
  zone) ; œil = masquer ; pastille = zone suivante. « Cadre et icône » en tête de liste.
- Polices : le jeu ne charge une police qu'à sa 1re utilisation (texte vide d'ici là). Préchargement de
  `ns.GetFontList()` à l'ouverture ; `p.fontPending` (texte non mesuré) → nouveau rendu (`TP.NeedsRetry`, 30 max).
- Scène : capture d'écran posée en **textures de la scène** (pas `SW.ApplyPreviewScreen`, dont les cadres enfants
  pouvaient passer devant l'aperçu). Zoom ajusté pour que l'aperçu tienne (`PV_MARGIN`, seuil anti-oscillation,
  nouveau rendu à la nouvelle échelle) ; rendus répétés les 5 premières secondes. Traits en pixels d'écran (`PX`, `Crisp`).
- Panneau d'aperçu créé **directement dans la strate de la fenêtre** (`TP.NewPanel(parent, strata)`) : changer sa strate
  après coup le laissait parfois non dessiné (IsVisible vrai) jusqu'à l'affichage d'un autre cadre plus haut.
- Inspecteur : 2 colonnes, sections (`SectionHeader`), réglage masqué si son option parente est coupée (`_when`).
- Libellé personnalisé (`b.label`, `TP.Relabel`) ; encart sous l'icône (`b.badge`, `badgeRight`, `DrawBadge`).
- Sorts : `rank` (texte de droite du nom), `cost` / `range` / `cast` / `cooldown` (ex-`values`, `ValuePart` : chaînes
  du jeu, sinon position), `macro` (`MacroOf` : type Macro, ou action du bouton : `action`, LibActionButton,
  attribut ; `/aishtip` trace la détection). Éléments ajoutés après coup : `TP.DEFAULTS` / `TP.WithDefaults` les
  insèrent sous leur voisin dans les gabarits déjà personnalisés ; `values` retiré (`RETIRED`).
- Texte reposé à vide avant chaque rendu : un texte identique n'est pas remis en page (police / alignement ignorés).
- Aperçu : `TP.Render` sur `TP.PreviewModel(kind)` ; `panel.hits` (rectangles par ligne, coordonnées du panneau)
  → une zone cliquable par bloc. Clic = sélection, clic droit = `SW.ShowContextMenu` (options rapides).
- Réglages : par bloc (police, taille, contour, couleur jeu / accent / thématique / perso, couleur de droite,
  majuscules, rouge du jeu, alignement, texte de droite, même ligne, puce + couleur + taille, barre verticale,
  retrait, espaces, interligne), séparateur (type, couleur, marge, épaisseur, retrait), cadre et icône.
- Le preset est copié dans `designTemplates.<type>` à la première modification ; « Réinitialiser ce type » l'efface ;
  « Appliquer le gabarit » remplace les trois types. Confirmations en deux clics (pas de StaticPopup : strate DIALOG
  sous la fenêtre FULLSCREEN).

## Sorts, auras, unités

- Sorts / auras (`Spell`, `UnitAura`) : nom (+ rang à droite), `values` (coût, portée, incantation, recharge : lignes
  avant la description), `desc`, `time` (temps restant), `require` (rouge), `id`. Accent = école (`TT.SchoolRGB`).
- Unités : `name`, `guild` (`GetGuildInfo` ou `<...>`), `level`, `faction`, `health` (StatusBar du panneau,
  `UnitHealth` secret accepté), `target` / `info` / `id` (lignes ajoutées par `DecorateUnit`, reconnues à leur
  libellé), `quest`. Identité secrète → Blizzard. Unité du monde perdue (`mouseover`) → fondu 0,25 s du panneau.
- Comparaisons (`ShoppingTooltip1/2`) : objets seulement.
- Touche `designOrigKey` (Alt) : `TP.Handle` relâche le panneau tant qu'elle est enfoncée ;
  `MODIFIER_STATE_CHANGED` redessine avec `lastData`.

## Implémentation (phase 1)

- `Modules/TooltipPanel.lua` : `ReadItem` (lignes natives `TextLeft/RightN` + types / prix de `data.lines` retrouvés par
  le texte) → `Classify` (types de ligne, puis chaînes globales du jeu, puis couleur rouge ; ligne absente des données =
  `extras`) → `Compose` (zones header / body / footer, séparateurs, `sameLine`) → `TP.Render` (pools de FontString /
  textures, largeur naturelle bornée par `minWidth`/`maxWidth`, fond et bordure = `TT.Skin` du module).
- Éléments objet : `compare name ilvl upgrade slot binding damage dps armor stats socket enchant equip use setName
  setItem setBonus hint flavor other require transmog delta extras durability price count id`.
- Gabarits : `Data/TooltipTemplates.lua` (format en tête du fichier). Profil : `designItems`, `designPreset`,
  `designTemplates.<type>` (réservé au concepteur, phase 2).
- Intégration (`Modules/Tooltips.lua`) : post-call → `TP.Handle` ; `ApplyVis` gare la vraie infobulle tant que le
  panneau la remplace ; `SetOwner` → `TP.Release`. Position : points de l'infobulle recopiés (+ hook `SetPoint`),
  curseur suivi à la main (`GetAnchorType`), comparaisons collées au panneau principal du côté de Blizzard.
- Pilote (`OnUpdate`) : infobulle cachée → panneau retiré ; nombre de lignes changé (autres addons) → redessiné.
- Repli Blizzard : valeur secrète lue, ou erreur (remontée par `geterrorhandler`).

## Pourquoi le réglage actuel plafonne

`Modules/Tooltips.lua` habille la vraie `GameTooltip` et agit sur ses 3 objets de police partagés
(`GameTooltipHeaderText` / `GameTooltipText` / `GameTooltipTextSmall`). Les lignes de Blizzard (TextLeft2…n)
utilisent presque toutes `GameTooltipText` : « petit texte » ne touche quasiment rien. Une ligne de
`GameTooltip` n'a ni catégorie, ni position libre : on ne peut que recolorer / changer la police de toutes à la fois.

## Comment fait PrettyTooltip

1. **Lecture** : à chaque post-call `TooltipDataProcessor`, il lit les données (`C_TooltipInfo` / `tooltip:GetTooltipData()`,
   type de ligne `Enum.TooltipDataLineType`, couleurs, `GetItemInfo`…), et à défaut le texte des lignes reconnu par les
   chaînes globales du jeu (`ITEM_MIN_LEVEL`, `DURABILITY_TEMPLATE`…).
2. **Modèle** : un lecteur par type (`Tooltips/Item.lua` 87 Ko, `Spell.lua`, `Unit.lua`, `Aura`, `Object`, `Quest`,
   `Macro`, `Mail`, `FlightPath`…) range chaque ligne dans une **catégorie** (« élément »).
   ~55 éléments, ex. objet : nom, type/emplacement, liaison/niveau, DPS, dégâts/vitesse, armure, stats, effets d'équipement,
   enchantements, effets « Utiliser », texte d'ambiance, set (nom / pièces / bonus), recette (objet créé, composants),
   désenchantement, lignes des autres addons, pied (durabilité, prix, prérequis).
3. **Vue** : `{ header = {...}, sections = { {kind="rows"|"prose"|"custom", separator=...} }, footer = {...} }`.
4. **Rendu** : son propre panneau (`Panel/Layout.lua`, `Render.lua`) ; la vraie infobulle reste dessous, invisible.
   Repli sur l'infobulle de Blizzard si une ligne est illisible (valeur secrète) ou touche modificatrice enfoncée.
5. **Éditeur** (`/ptip`) : par élément → police, taille, couleur, contour, majuscules ; par type → échelle, marge,
   largeur mini, espacement lignes / sections, style de fond, icône gauche / droite. **L'ordre et la position des blocs
   sont figés** : son éditeur est un éditeur de style, pas un concepteur de mise en page.

## Proposition pour AishCore

Même chaîne lecture → modèle → rendu, mais la vue est **décrite par un gabarit éditable** au lieu d'être codée.

### Gabarit (un par type : objet, recette, unité, sort, aura, objet du monde, quête…)

Mise en page **en flux** (pile verticale), pas en coordonnées absolues : le contenu varie (3 ou 12 stats, description
sur 1 ou 8 lignes), des positions fixes se chevaucheraient.

```lua
template.item = {
  frame  = { width = {min=260,max=408}, padding = 16, bg = ..., border = ..., glow = "quality" },
  icon   = { pos = "left"|"right"|"top"|"outside"|"none", size = 40, badge = "ilvl" },
  blocks = {   -- ordre = ordre d'affichage (glisser-déposer dans le concepteur)
    { el = "name",     font=..., size=18, color="quality", align="LEFT", zone="header" },
    { el = "itemType", zone="header", inline="ilvl" },        -- deux éléments sur une ligne
    { divider = "line", color=..., margin=6 },                -- bloc décoratif
    { el = "stats",    bullet = "•", columns = 2, align="LEFT" },
    { el = "durability", zone="footer", align="RIGHT", hidden=false },
    ...
  },
}
```

Par bloc : visible, ordre, zone (en-tête à côté de l'icône / corps / pied), alignement, police / taille / couleur /
contour / majuscules, puce, colonnes, espacement avant / après, « sur la même ligne que », bloc séparateur ou espace.

### Concepteur

Fenêtre type `/aishlayout` (`UI/LayoutEditor.lua`) : à gauche la liste des types puis des blocs (glisser pour réordonner,
œil pour masquer), au centre l'aperçu réel (exemples : objet épique, recette, joueur, PNJ, sort, aura), à droite les
réglages du bloc sélectionné. Clic sur un élément de l'aperçu = sélection du bloc. Bouton « ajouter un séparateur / espace ».

### Gabarits prêts

Même mécanique que Blizzard / Moderne / Grunge : un gabarit = une table Lua dans `Data/TooltipTemplates.lua`,
appliquée en un clic, puis modifiable. Export / import en chaîne pour les partager.

## Points durs

- **Lecteurs** : le gros du travail (Item seul ≈ 2 000 lignes chez lui). Retail : la plupart des lignes sont typées
  (`Enum.TooltipDataLineType`). Forever : peu de types → reconnaissance par chaînes globales, par langue.
- **Secret values** (Retail, combat / instance) : une donnée illisible → infobulle de Blizzard pour cette fois.
- **Lignes des autres addons** (prix AH, Pawn, RareScanner…) : catégorie « autres addons », position réglable.
- **Cas particuliers** : comparaison (`ShoppingTooltip1/2`), `ItemRefTooltip` (lien cliqué), récompenses de quête
  intégrées, barre de vie, chasses, emplacements de gemmes, argent (`MoneyFrame`).
- **Anti-taint** : rien ne change par rapport à `docs/TOOLTIPS.md` : la vraie infobulle est garée, on dessine à côté.
- **Licence** : MIT → reprendre des idées librement ; copier du code impose de garder sa mention de copyright.
  Préférer réécrire.

## Découpage proposé

1. Socle : panneau de rendu + moteur de gabarit + repli Blizzard. Type **objet** (le plus riche) seulement.
2. Concepteur (fenêtre, aperçu, sélection, glisser-déposer) sur ce type.
3. Types **sort / aura**, puis **unité**, puis **recette** (objet + composants), puis objet du monde / quête / divers.
4. Gabarits prêts + export / import.

- Sections activables (Encart, Puce, Barre verticale, Lueur, Icone) : pastille ON/OFF dans le titre (`Sec(group, text, read, write)`), reglages masques quand coupee ; plus de type "aucune" / intensite 0 / position "aucune" dans les reglages (la derniere valeur est reprise a la reactivation).

- Objets : "Autres lignes" eclatees en quality / unique / itemType / questStart / itemCd / charges / duration / crafter / known (DEFAULTS k="item"). Bonus d ensemble reconnus hors st.inSet (ligne vide Retail). Pat() gere |4 (pluriels) et |2.
- DEFAULTS par type (`k`) : `WithDefaults(blocks, kind)` retire les elements d un autre type inseres a tort (rang/macro/cout dans les objets).
- Unites : ligne de niveau decoupee en level / race / class (SplitLevel) ; plusieurs sameLine a la suite = `inline.more`.
- Puce "nodes" : losanges relies, gris si la ligne est grise (palier non atteint).

## Sous-types (barre au-dessus de l'aperçu)

- `TP.SUBTYPES[kind]` : `{ key, label, els }`. Un seul gabarit par type : un champ commun se règle une fois pour
  tous les sous-types. Le sous-type ne fait que choisir l'exemple (`TP.PreviewModel(kind, full, sub)`) et filtrer
  la liste (`InSub` dans le concepteur ; les séparateurs restent toujours listés).
- Glisser dans une liste filtrée : le rang est recalculé parmi tous les blocs de la zone (masqués compris).
- Recettes (`classID == 9`) : après la ligne « Utiliser » et une ligne vide → `recipeItem` (objet fabriqué) ;
  après la ligne vide suivante → `reagents`. Prix et « Déjà connu » gardent leur champ. À vérifier avec `/aishtip`.

## Vérification sur données réelles (`/attdump`)

- `/attdump` enregistre chaque infobulle distincte dans `AishaddonDB._tipDump` (lignes brutes : type, couleur, texte,
  puis le classement). Après `/reload`, les lire dans `WTF/Account/<compte>/SavedVariables/AishCore.lua`.
- `TP.READERS` est exposé pour rejouer ces enregistrements hors du jeu (simulateur + GlobalStrings FR).
- Repères fiables relevés en Retail : type d'objet = bleu `66bbff` (couleur ou code), transmogrification = rose
  `ff80ff`, difficulté = ligne sous le nom souvent avec un code couleur mal formé (`|cFF 0FF 0`), recette = 2e ligne
  `ItemName` (précédée d'un retour à la ligne) jusqu'à la ligne `ItemSpellTriggerLearn`.

## Colonnes

- Bloc `divider = "columns"` : les champs placés juste après (même zone) portent `inCols = true` et forment ses cellules (1re ligne de chaque champ visible). `TD.NormalizeCols` recalcule `inCols` après chaque déplacement / suppression.
- Cellule : valeur + légende (`SplitValue` ; unité ≤ 3 car. collée à la valeur). Légende = `label` perso, sinon mots du jeu (préfixe « de / d' / of » retiré), sinon nom du champ. Props : `capPos` ("above"), `capSize`, `capColor`, `capCaps`.
- Bloc : `colDivider` (line / fade / dots / none), `colDivColor`, `colPad`, `height`, `spaceBefore/After`. Grunge / flou : pas encore faits.

## Disposition propre aux Recettes

- `tpl.recipeBlocks` (gabarit d'objet) : liste de blocs du sous-type Recettes, créée au 1er affichage de l'onglet (copie de la disposition commune). Séparateurs / colonnes : tables propres. Champs : `{ el, + clés de disposition }`.
- Clés de disposition (`TP.LAYOUT`) : zone, inCols, sameLine, align, hidden, spaceBefore, spaceAfter. Le reste est lu / écrit dans le bloc du même `el` de `tpl.blocks` (métatable posée par `TP.RecipeView`).
- Exception : `require` (Prérequis) a ses réglages propres aux Recettes (`_own`, copie des réglages communs à la 1re ouverture).
- Concepteur : `Working` / `Editable` renvoient la vue quand le sous-type est Recettes. En jeu : `model.recipe` + `recipeBlocks` présent → vue.

## Composants en liste, lignes à plusieurs champs

- `reagents` : `reagList` (section « Liste des composants ») → `ReagentItems` découpe le texte du jeu (virgules / retours
  à la ligne, préfixe `SPELL_REAGENTS` retiré, `(6)` ou `(2/6)`) en lignes `[icône] Nom x6` (style des messages épurés
  du tchat ; icône rognée, par nom via `GetItemInfoInstant`, sinon `ln.icons[i]` de l'aperçu, sinon « ? »). Nom en
  couleur de qualité, rouge du jeu gardé. `reagCols` 2 / 3 → ligne `{ grid }` (`PlaceGrid`, colonnes égales, texte tronqué).
- Plus de case « Sur la ligne précédente » : `sameLine` se pose en glissant dans l'aperçu. 3 champs ou plus sur une
  ligne (`inline.more`) → `row.multi` / `PlaceMulti` : un texte par champ (style et clic propres), largeur naturelle,
  les plus larges tronqués à une même largeur si la ligne déborde ; champs alignés à droite en fin de ligne calés à droite.
- IDs des recettes : `Data/RecipeReagents.lua` (`generate_recipe_reagents.py`, wago.tools, à relancer à chaque patch).
  `R[objet recette] = sort` (Retail → `C_TradeSkillUI.GetRecipeSchematic` : objet créé + composants) ; `F[objet] =
  { créé, id, n, ... }` (Forever, SpellReagents / SpellEffect 24). `RecipeData(id)` (cache) → icône de l'objet créé
  et `line.reag` ; `ReagentItems` associe les IDs aux noms : par nom (objet chargé), puis quantité, puis ordre.

## Talent héroïque (`hero`)

- `Modules/Tooltips.lua` : lu pendant l'inspection existante (`InspectHero` : config `INSPECT_TRAIT_CONFIG_ID`,
  `GetHeroTalentSpecsForClassSpec` + `C_Traits.GetSubTreeInfo(...).isActive`), mis en cache avec spé / ilvl ;
  soi-même : `PlayerHero` (`GetActiveHeroTalentSpec`). Ligne « Talent héroïque : |A:icône|a Nom » → champ `hero`
  (`OurLabel`), inséré sous `specInfo` (`DEFAULTS`, style repris). Forever : pas d'API, pas de ligne.

## Joueurs : nom, royaume, titre, guilde, rang

- `PlayerIdentity` (API : `UnitName`, `UnitPVPName`, `GetGuildInfo`) → `SplitName` (name seul + `realm` « (*) » ou nom
  selon le réglage Royaume, + `title` si « Masquer les titres » est coupé) et `SplitGuild` (`guild` + `guildRank` si
  l'option rang est active). Défauts : royaume à côté du nom, titre sur sa ligne, rang à côté de la guilde.
- Guilde reconnue sur la ligne entière (hors `<>`, `[rang]`, `-Royaume`) ; « titre de PNJ en 2e ligne » seulement si
  l'unité n'est sûrement pas un joueur (`UnitIsPlayer`, sinon GUID `Player-`) : la ligne « Spé Classe » d'un joueur
  ne passe plus pour la guilde.

- Membres du groupe : `location` (`TP.GroupLocation` : zone de `GetRaidRosterInfo`, sinon carte de l'unité). Le jeu n'écrit
  la zone que si la guilde est inconnue (membre éloigné, 2e ligne sans type) : cette ligne devient `location`, sinon le
  champ est ajouté. `TP.IsPlayerUnit` : joueur reconnu au GUID quand `UnitIsPlayer` échoue.

## Comparaisons (Maj) et étiquette « Actuellement équipé »

- Placement des comparaisons (`Place`) : côté et voisin lus dans l'ancrage de Blizzard (`GetPoint` : "TOPRIGHT" sur
  "TOPLEFT" = à gauche ; voisin = principale ou 1re comparaison), pas dans les positions à l'écran (pas encore
  calculées au 1er affichage). La 1re comparaison placée replace la 2e (3 objets : anneaux).
- Pilote : `MainFirst` dessine GameTooltip, puis ShoppingTooltip1, puis ShoppingTooltip2 (pending, `MODIFIER_STATE_CHANGED`) ; `TP.Sync` ne
  rend plus une comparaison à Blizzard quand la principale est en attente de dessin. Avant : ordre de `pairs` →
  comparaison dessinée d'abord, principale pas encore prise → comparaison rendue à Blizzard jusqu'au rafraîchissement.
- Champ `compare` : section « Étiquette » (`cmpTag`) → `TP.CmpTag` (cadre BackdropTemplate enfant du panneau : fond
  `cmpBg`, contour `cmpBorder` / `cmpBs`, marge `cmpPad`, décalage `cmpX` / `cmpY`). `cmpOut` : retiré du flux,
  posé au-dessus du panneau selon l'alignement du champ ; sinon à la place du texte dans le flux.
- Puces atlas : `TP.ATLAS_BULLETS` (`mechagon` = `mechagon-projects`, non teintée), ajoutée à `TP.BULLETS` si l'atlas
  existe dans le client. Fichier proche de la limite des 200 locales : nouvelles fonctions en champs de `TP`.

## Étiquette « équipé » : fond des infobulles

- `cmpTex` = clé de `ExtraBars.BG_TEXTURES` (uni, flou, grunge…), comme `bgTexture` des infobulles ; `cmpEdge` = taille du bord (défaut 4).
- Rendu partagé : `TT.NewBg(host)` crée les couches (cœur, 9 parties, 2e couche grunge), `TT.PaintBg(s, host, key, col, edge, pad)` les peint et renvoie le débord. `SkinImpl` passe aussi par là.
- Contour : cadre enfant `f.edge` placé sur le débord (au-dessus du fond).

## Comparaisons : côté figé

- Blizzard recalcule le côté de ses comparaisons à chaque rafraîchissement (~5/s) et décale sa principale si la place manque → le côté pouvait alterner (clignotement).
- Disposition figée sur l'état de la principale : `cmpLeft` (côté) et `cmpInner` (comparaison contre la principale, lue sur le `rel` de Blizzard : la 2e contre GameTooltip, la 1re accrochée à la 2e). Conservée tant que le même objet est survolé ; chaque `Place` de comparaison replace l'autre.
- Une comparaison ne passe plus en suivi du curseur quand son ancrage n'est pas encore résolu (réservé à GameTooltip).
- Étiquette hors du cadre : `p.topRoom = max(50, hauteur + cmpY + 2)` → `SetClampRectInsets(0, 0, topRoom, 0)` ; la principale prend la plus grande marge des comparaisons affichées (`TP.MainRoom`), puisqu'elles sont accrochées à son haut.
- Debug `/aishtip` : « panneau affiché / masqué », « rendue à Blizzard », « déplacé : x,y -> x,y » (panneaux non collés au curseur) pour traquer le clignotement restant.
- Opacité native : remise à 0 aussi dans `TP.Reset` (SetOwner), `TP.Queue` (même déjà prise en charge) et `OnShow` (affichage par le moteur, qui ne passe pas par le hook de `:Show()`). Log « opacité Blizzard remise à x » dans `TP.Sync` si le jeu l'a remise entre-temps.
- Cause confirmée du clignotement : opacité native remise à 1 par le moteur (`SetOwner` des comparaisons à chaque rafraîchissement, invisible au hook de `SetAlpha`). `HookNative` accroche aussi `SetOwner`, `OnShow` et `OnUpdate` de l'infobulle (filet avant le dessin ; log « opacité remise par le jeu (rattrapée) »).
- Repris de PrettyTooltip (MIT, même principe : panneau propre + infobulle native à opacité 0) : opacité remise aussi sur `SetShown` (utilisé par `TooltipComparisonManager`), et hooks de `TooltipComparisonManager.SetItemTooltip` / `AnchorShoppingTooltips` → opacité + `Place` des comparaisons après l'ancrage de Blizzard.

## Étiquette « équipé » : inspecteur allégé, lueur, contour « aucun »

- Pour `el == "compare"`, sections Puce, Barre verticale, Disposition et réglages « couleur des valeurs » / « garder le rouge » masqués (`NotCmp`). `ShowGroup` masque désormais aussi les réglages d'une section dont l'en-tête a un `_when` faux.
- Taille : `cmpPadX` (largeur, défaut = `cmpPad` ou 3) et `cmpPad` (hauteur). `cmpEdge` n'est plus réglable (4).
- Contour : mode `"none"` dans `ColorPair` (`ModeOf` / écriture) → pas de contour, épaisseur comptée 0. Slider « Taille du contour » 1–6.
- Lueur : `cmpGlow`, `cmpGlowColor` (accent par défaut, alpha 0.6 hors perso), `cmpGlowSize` (12). Couches `TT.NewBg(p)` sur le panneau, calque BORDER (au-dessus du fond, sous les textes), peintes en fond « soft » autour de l'étiquette (`TP.CmpGlow` / `TP.CmpGlowHide`).

## Comparatif (`delta`) : contenu

- Section « Contenu du comparatif » (champ `delta` seulement) : `deltaHead`, `deltaGain`, `deltaLoss` (false = masqué, absent = affiché).
- Filtre dans `Compose` sur `byEl.delta` : en-tête reconnu par `ITEM_DELTA_DESCRIPTION` / `ITEM_DELTA_MULTIPLE_COMPARISON_DESCRIPTION`, gains / pertes par le signe en tête (+ / -), autres lignes gardées.
- Ombre du texte de l'étiquette : `cmpShadow` (absent = ombre des infobulles, `"none"`, `"accent"` / `"themed"` / table couleur) + `cmpShadowX` / `cmpShadowY` (1 / -1), appliqués après `SetFontFor` dans `TP.CmpTag`.

## Puce : décalage X ; icônes d'atlas dans le texte

- `bulletX` (-20..20, 0 au milieu) : ajouté au `x` de `Bullet()`, la puce seule bouge.
- `TP.FitAtlas(text, h, scale)` (appelé dans `Prep`) : chaque `|A:nom:...|a` réécrit en `|A:nom:H:w:0:oy|a`, h = taille réelle de la police du FontString, H = h × `iconScale` (réglage « Taille des icônes du texte », 0.5–2), w selon le ratio de l'atlas, `oy = (H - h) / 2` vers le haut : icône centrée verticalement sur le texte (une icône plus grande déborde autant au-dessus qu'en dessous au lieu de descendre).

## Monture de la cible : icône, possédée, rareté

- `Modules/Tooltips.lua` : `MountName` renvoie aussi icône et mountID ; `TT.lastMount = { name, icon, collected, rarity }` (rareté : `ns.MountRarity[mountID]`).
- `TP.MountText(b, ln, rt)` (début de `Texts`, champ `mount`) : reconstruit la valeur = icône (`mountIcon`), nom, coche possédée (`mountOwned`), rareté en % colorée comme MountsJournal (> 50 commune, > 20 peu commune, > 10 rare, > 1 épique, sinon légendaire) (`mountRarity`). Absent = affiché. Infos prises sur `ln.mount` (aperçu) ou `TT.lastMount` si le nom correspond.
- `Data/MountRarity.lua` généré par `generate_mount_rarity.py` depuis MountsJournal installé (Apache 2.0).

## Animations des panneaux (page Infobulles, section Animations)

- Réglages `tooltips` : `animIn`, `animInTime` (0.15), `animOffset` (8), `animDir` (up/down/left/right), `animOut`, `animOutTime` (0.12).
- `TP.SetupAnim(p)` (panneaux de `TP.Handle` seulement, pas l'aperçu du concepteur) : un AnimationGroup, Alpha 1→0 + Translation vers le décalage, `SetToFinalAlpha(true)`. Entrée = `Play(true)` (à l'envers) au `OnShow` ; sortie = `Play()` puis `Hide` dans `OnFinished` (`p._out`).
- `TP.ShowPanel` / `TP.HidePanel` remplacent `Show` / `Hide` dans `TP.Sync` et `Release` ; un panneau en sortie réutilisé (nouveau survol) est arrêté puis rejoue l'entrée. Unité du monde déjà estompée (`st.gone`) : `Hide` direct.
- Aucun risque « valeurs secrètes » : seuls nos cadres sont animés, rien n'est lu du jeu ; les infobulles de Blizzard ne sont jamais animées.

## Animations à la main ; lignes secrètes ; mascottes

- Les icônes du texte (`|T` / `|A`) ignoraient l'AnimationGroup du panneau (fixes et opaques pendant le fondu) : animation refaite à la main (`animFrame`, OnUpdate) : opacité par `SetAlpha`, glissement par décalage des points (`AnimShift`, `p._adx/_ady` = décalage posé, `p._atx/_aty` = voulu ; `Place` / `FollowCursor` repartent de points neufs, `FollowCursor` réapplique le décalage voulu). Entrée ease-out cubique, sortie t².
- Durées : pas de 0,1 (0,1–1), défauts 0,2 / 0,1.
- `NativeLines` : une valeur secrète (temps de recharge des charges en combat...) n'invalide plus toute l'infobulle : ligne (ou partie droite) ignorée, couleur secrète -> blanc ; nil seulement si le titre est secret. Corrige l'alternance panneau / Blizzard (clignotement) des sorts à charges.
- Mascottes : `BattlePetTooltip`, `FloatingBattlePetTooltip`, `FloatingPetBattleAbilityTooltip` ajoutés à `SKINNED` (fond / bordure). Pas encore de type « mascotte » dans le concepteur (cadres propres du jeu, pas de lignes GameTooltip : lecteur dédié à écrire).
- Types de données ajoutés à `KindOf` : `Toy` -> item (id = objet), `Mount` -> spell. `ReadSpell` d'une monture : icône et sort d'invocation par `C_MountJournal.GetMountInfoByID` (id = monture, sinon id = sort -> `GetMountFromSpell`). Restent à Blizzard (habillés seulement) : Currency, BattlePet, CompanionPet, Achievement, Quest...
- Sorts : champ `school` (« École de magie (ajoutée) »), après rang / macro. `TP.SchoolName(id)` : masque `ns.SpellSchools[id]` -> `GetSchoolString` si présent, sinon `STRING_SCHOOL_<NOM>` (combinaisons connues : Givrefeu...), sinon écoles jointes. Couleur = accent du sort (`TT.SchoolRGB`). Physique : pas de ligne (absent des données).

## Grisage de la page Infobulles selon l'éditeur (`RefreshStates`, `UI/TooltipsPage.lua`)

Raison `ttDesign` (survol du cache : `TOOLTIP_DESIGN_OVERRIDE_TT`) :
- barre de vie (afficher, hauteur, position, couleur de classe) si unités redessinées ;
- icône (afficher, taille) si objets **et** sorts redessinés ;
- lueur (afficher, hauteur, opacité) si objets, sorts **et** unités redessinés.

Restent actifs exprès : fond/bordure et texte (infobulles non redessinées : devises, carte, quêtes, mascottes, hauts faits ;
police/taille/contour/ombre = repli de l'éditeur), texture de barre (repli `healthTexture`), style de lueur (« auto » de
l'éditeur), section Unités (lignes natives ajoutées/retirées, lues par le panneau), sorts et objets (`itemCount`, `showIDs`
lus par le panneau ; titre thématique visible si le gabarit garde la couleur du jeu).

Raison `ttNoDesign` : gabarit, touche d'origine et animations grisés si aucun type n'est redessiné.

## Types ajoutés : jouets, montures, mascottes ; aperçu du GUI

- Sous-types : `item/toy` (Jouets, `TP.PV.toy`), `spell/mount` (Montures, `TP.PV.mount`). Ils partagent le gabarit
  d'objet / de sort (comme recettes, talents). `school` ajouté aux listes `talent` et `spell`.
- Type `pet` (onglet Mascottes, `designPets`) : gabarit propre (`Data/TooltipTemplates.lua`, `pet`), éléments
  name, level, petType, petHealth/Power/Speed, owned, id. Pas de lecture de lignes : hook de `BattlePetToolTip_Show`
  (arguments espèce, niveau, qualité, vie, puissance, vitesse, nom) → `TP.PetModel`, panneau posé au point de
  `BattlePetTooltip` (rendue transparente, `_aishFaded`), retiré à son OnHide. Les fenêtres flottantes (liens)
  restent seulement habillées. Masqué sans `C_PetJournal` (Forever).
- Aperçu du GUI (`TT.CreatePreview`) : un type à la fois, choisi par le menu en bas à gauche
  (`TT.PREVIEW_TYPES`, `TT.pvSel`, `P:SetType`). Équipement = arme + armure d'ensemble (`TP.PV.armor` : 4/6 pièces,
  bonus 2 et 4 actifs, 6 gris). Contenu dans `inner`, mis à l'échelle (≤ 1) et centré pour tenir dans le cadre.
  Sans concepteur pour le type : fausse infobulle habillée, lignes du modèle (`ModelLines`) hors joueur / sort / arme.

## Collection (montures, jouets, mascottes) — remplace les sous-types Jouets / Montures et l'onglet Mascottes

- Trois types indépendants `mount`, `toy`, `pet` (gabarit propre chacun, `Data/TooltipTemplates.lua`), une seule
  activation `designCollection`. `TP.COLLECTION` / `TP.CollectionTabs()` (filtrés par `C_MountJournal`, `C_ToyBox`,
  `C_PetJournal`), `TP.IsCollection(kind)`.
- Lecture : `READERS.toy` = ReadItem, `READERS.mount` = ReadSpell sans l'école (KindOf : `E.Toy`, `E.Mount`).
- Concepteur : onglet « Collection » (`KIND_TABS`), ses boutons de sous-type changent de type (`TD.SetKind`) ;
  `S.colKind` = dernier type de collection ouvert.

## Valeurs secrètes (Midnight) : sorts à charges, ennemis en instance

`/aishtip` : « lecture impossible (valeur secrète) » → tout repartait à Blizzard. Désormais :
- nombre de lignes secret → lignes affichées comptées une à une ;
- nom de sort secret → `C_Spell.GetSpellName(id)` (`NativeLines(tt, data, name1)`) ;
- tout autre texte secret (gauche ou droite) : ligne gardée avec un texte de remplacement unique
  (`TP.SecretHolder` : "M"×14/8 + "|r"×k, clé de `TP.SECRET`), classée comme une ligne normale ; au rendu
  (`PlaceRow`) la vraie valeur est posée telle quelle dans une police à part superposée (`TP.SecretOverlay`, pool
  `p.sfs`), jamais lue. Filet en fin de `Render` : un remplacement visible ailleurs est effacé.
- `TP.secretSeen` : empreinte identique → on redessine quand même (autre ennemi, recharge qui défile).
- Unités à identité secrète : plus rendues d'office à Blizzard.
`TP.SchoolName` retire les parenthèses du texte du jeu.
- Sorts : `TP.SpellFallback(model, id)` remplace les valeurs secrètes par l'API du sort quand elle est lisible
  (`GetSpellPowerCost`, `GetSpellInfo` castTime / maxRange, `GetSpellBaseCooldown`, `GetSpellDescription`) ;
  description restée secrète : remplacement de 6 mots (place de quelques lignes), superposition avec retour à la ligne.
- Même empreinte avec valeurs secrètes : `TP.SecretRefresh` repose les valeurs (clés `p.sfsKey`) et le portrait
  (`p._portTex`) sans nouveau rendu.
- `TP.Sync` : infobulle cachée un instant (rafraîchissement des unités) → panneau laissé tel quel, le pilote la rend
  à Blizzard si elle reste cachée (corrige le masqué / affiché en boucle sur les ennemis en instance).
- `TP.Handle` : lecture vide (le jeu vide l'infobulle d'une unité puis la remplit en la rafraîchissant) → panneau
  gardé, nouvel essai à l'image suivante (`TP.retry`, 10 au plus) au lieu de rendre l'infobulle à Blizzard.
- Unités à identité secrète : `TipUnit` accepte une existence secrète (`UnitExists` secret = l'unité est là) ; sinon
  repli sur `mouseover` (GameTooltip) → portrait et barre de vie. Nom secret en majuscules : `string.upper` tenté
  sur la valeur secrète (`TP.SecretOverlay(..., caps)`, `p.sfsCaps`), telle quelle si refusé.
- Ligne de niveau secrète : si `UnitEffectiveLevel(unit)` est lisible, la 1re ligne secrète « other » (lignes 2 à 4)
  redevient un champ `level` (« Niveau 90 », « ?? » si ≤ 0) → encart sous l'icône. Nom secret : place de 20 « M ».
- Ligne secrète vide (titre absent des ennemis en instance) : `TP.SecretEmpty` (largeur lisible et nulle) → ligne
  vide, pas de place réservée. Accent d'une unité à réaction secrète : `UnitSelectionColor`, sinon rouge si
  `UnitCanAttack` ; le nom secret (couleur du jeu illisible) prend cet accent. Majuscules d'un nom secret : refusées
  par le jeu (string.upper), nom laissé tel quel.
- `TP.SecretEmpty` essaie largeur, hauteur, nombre de lignes (`TP.SECRET_UNK` : inconnu, non utilisé).
- Trou sous le nom secret : le remplacement (20 « M ») passait à la ligne. `PlaceRow` : valeur secrète d'un seul mot
  → `SetWordWrap(false)` (une ligne) ; la superposition reprend `CanWordWrap()` du champ.
- Montures : champs `warband` (« Monture de bataillon », gauche) et `mountType` (« Volante »..., droite, même ligne),
  tirés de la ligne double « autre » de `READERS.mount` (ou ligne seule bleue = bataillon). DEFAULTS + gabarit.
- Jouets : ligne bleue « Jouet de bataillon » (other / extras / itemType, sans droite) → champ `toyWarband`.
- `KindOf` : sort (ou aura) dont `C_MountJournal.GetMountFromSpell(id)` répond → type `mount` (le journal et les barres envoient le sort d'invocation, pas le type Monture).

## Codex des mascottes (CompanionPet)

- `Enum.TooltipDataType.CompanionPet` (GameTooltip:SetCompanionPet du codex) -> type `pet`.
- `READERS.pet` : petID lu dans `data.guid`, puis `owner.petID`, le parent, `PetJournalPetCard.petID` ;
  `GetPetInfoByPetID` + `GetPetStats` (rareté 1-based -> qualité 0-based) -> `TP.PetModel`.
  Espèce seule (pas collectée) : `owner.speciesID` / fiche -> modèle sans niveau ni stats.
- `TP.PetModel` omet la ligne de niveau (level nil) et les 3 stats (toutes nil).

## Aperçus Collection du concepteur : champs de pied

`TP.PV.Footer(m)` (appelé par `PreviewModel` quand `full`) ajoute les exemples manquants avant l'ID :
other / extras (montures, jouets), price / count (jouets), id (tous).

## Capacités de mascotte (Collection > petAbility)

- Cadres `SharedPetBattleAbilityTooltipTemplate` (codex, combat ; pas le lien de chat flottant) :
  hook de `SharedPetBattleAbilityTooltip_SetAbility`, textes déjà analysés lus sur le cadre
  (Name, Duration, MaxCooldown, CurrentCooldown, AdditionalText, Description). Un panneau par cadre, ancré TOPLEFT ;
  le cadre est mis à alpha 0, `SharedPetBattleAbilityTooltip_UpdateSize` (qui le remet à 1) est re-hooké.
- `TP.PetAbilityModel(id, t)` : famille + icône, forces / faiblesses via `C_PetBattles.GetAttackModifier`,
  1er paragraphe court avec un % -> `hitChance`. Sans `t` (aperçu) : description via `SharedPetAbilityTooltip_ParseText`.
- Éléments : name, petType, duration, cooldown, cdLeft, other, hitChance, desc, strong, weak, id.
- Colonnes : une ligne avec `colL` (forces / faiblesses) garde son texte (badge, icônes, nom) avec « VS » ;
  2e ligne de la cellule seulement si `cl2` est défini. Aperçu : exemples de durée / recharge ajoutés
  (`TP.PV.petAbility`), recharge restante via `TP.PV.Footer`.
- Option de cellule `stackPrev` (« Sous le champ précédent ») : le champ rejoint la cellule du champ d'avant
  (`cell.more` dans Compose, `cell.parts` dans MeasureCols / PlaceCols, zone cliquable par partie). Dans `LAYOUT`.

## Couleurs des familles de mascotte

`TP.PET_TYPE_RGB` / `TP.PetTypeRGB(type)` (palette d'Aishuu) : accent des modèles `pet` et `petAbility`
(couleur « accent » des champs, lueur). Le nom d'une mascotte garde sa couleur de qualité.

## Colonnes : largeurs selon le contenu

`PlaceCols` : chaque cellule reçoit sa largeur mesurée (+8), le reste est partagé à parts égales ; trop étroit ->
réduction proportionnelle. `TP.Render` élargit le panneau au-delà de `maxWidth` si une rangée de colonnes l'exige.

## École de magie des sorts à couleur perso

Couleur (accent) = `ns.SpellGradients` (dégradés ZigiAuras) sinon école ; nom = `ns.SpellSchools`. T2 ne contenait
presque aucun sort de T1 (colorés sans nom d'école) : `generate_spell_schools.py` ajoute leur masque depuis SpellMisc
(physique compris). L'ancien repli par couleur la plus proche (Givre pour tout ce qui est bleu) est retiré.

## Quêtes des unités (Forever) et puce des objectifs

- Forever (lignes sans type) : après la ligne de niveau, ligne jaune = titre de quête (`quest`), lignes suivantes
  « x/y » ou « - ... » = objectifs (`quest`), au lieu de `extras`.
- `ln.qObj` (objectif) / `ln.noBullet` (titre) posés dans ReadUnit : avec une puce sur le bloc Quêtes, le tiret du
  jeu est retiré (Texts) et la puce n'est dessinée que sur les objectifs (`row.bw = 0` pour le titre).

## Type d'objet : lignes bleues des addons (Forever)

Une ligne bleue (66bbff) sans type de ligne n'est un `itemType` que si son texte est connu (`S.itemType`) ou si elle
est en haut de l'infobulle (aucun champ hors `EARLY` vu avant, `st.late`) et sans chiffre. Sinon : suite du classement
(en général `extras`). Retail : la ligne native a un type, inchangé.

## Type de ligne : par lineIndex (méthode de PrettyTooltip)

`NativeLines` associe chaque ligne affichée à sa donnée (`data.lines`) par `lineIndex` d'abord, texte exact ensuite.
Le texte affiché peut différer de la donnée (objectifs de quête de Forever, effets « Équiper » réécrits par un
addon) : avant, le type était perdu (quêtes dans `extras`/`other`, effets d'équipement mal rangés). Les lignes
ajoutées par les addons n'ont pas de donnée -> `extras`.
- `TP.IsEquipLine(pl)` : « Équipé : », « Équiper : » (réécrit par un addon), « Equip: » -> `equip`, avant les types
  de ligne (mot de `ITEM_SPELL_TRIGGER_ONEQUIP` sans sa dernière lettre, puis lettres et « : »).
- Correctif : sur Forever, `data.lines` peut avoir moins de lignes que l'affichage (transmogrification) -> décalage
  des `lineIndex` (durabilité lue comme prix). La donnée au même numéro n'est gardée que si son texte correspond
  (`TP.Loose` : lettres seules, minuscules) ; sinon texte exact, puis texte « Loose ».
- `TP.IsEquipLine` : formes fixes (Equip…, Équip…, Anlegen) en plus du mot de `ITEM_SPELL_TRIGGER_ONEQUIP`.

## Valeur aux enchères (`auction`, objets et jouets)

- Ligne « Enchère » d'Auctionator (libellé exact `AUCTIONATOR_L_AUCTION`, suivi ou non de « x20 ») sortie de `extras`
  (`AuctionSuffix`, dans `ClassifyItem0`) ; libellé remplacé par `TOOLTIP_AUCTION`, nombre de la pile gardé.
- Pas de ligne reconnue : prix lu par l'API (`Auctionator.API.v1.GetAuctionPriceByItemLink/ID`, sinon
  `TSM_API.GetCustomPriceValue("DBMarket")`) → `AddOurs`. Les lignes propres à TSM restent dans `extras`.

## Textes libres traduits et lignes d'enchères des addons

- `TP.LocText` : libellés (`label`), intitulés de séparateur (`divText`) et cellules (`cl1` / `cl2`) passent par un
  glossaire (`GLOSSARY` dans `TooltipPanel.lua`, mots `L["TTD_W_*"]`). Le texte hors codes (`%v`, `%l`, `%1`...) est
  comparé en entier, sans casse ni accents : « Enchères %v » → « Auction %v » sur un client anglais. Mot inconnu ou
  phrase composée : inchangé. Nouveau mot : ajouter ses variantes au glossaire et la clé dans les Locales.
- Lignes d'enchères : une seule. Ligne « Enchère » d'Auctionator (libellé exact, `TP.AuctionSuffix`), sinon
  valeur par API (`TP.AuctionPrice` : Auctionator, TSM DBMarket / DBMinBuyout / DBRecent, Auctioneer `GetMarketValue` (rien sans scan ; son SimpleAuction = marchand x3, non repris), MakeSpace `Data.AuctionPriceCeiling` / `AuctionLone`, pas `AuctionAboveCap`). Les autres
  lignes à somme des addons (Informant, Auctioneer, TSM...) restent dans « Lignes d'autres addons » (extras) : une règle « toute
  somme = enchères » a été essayée puis retirée (une dizaine de lignes sur Forever).

## Titre par addon (`extras`)

- `TP.TrackSources` (GameTooltip, ShoppingTooltip1/2) : `hooksecurefunc` sur `AddLine` / `AddDoubleLine` ; numéro de
  ligne → 1er segment de chemin de `debugstack` qui est un addon chargé (`IsAddOnLoaded`, format de pile indifférent ;
  Blizzard_* sautés ; AishCore en premier = rien). `/aishtip` affiche `[dossier]` sur chaque ligne. Vidé à `OnTooltipCleared`.
- `NativeLines` → `x.src` → `line.src` (lecteurs objet / sort / unité). `Compose` : lignes `extras` regroupées par
  addon (ordre d'arrivée), séparateur virtuel titré (`divText` = Title du `.toc` nettoyé, `_hit` = bloc `extras`).
- Réglages du bloc : `addonHdr` (false = coupé), `addonHdrStyle`, `addonHdrFont`, `addonHdrOutline`, `addonHdrSize`, `addonHdrCaps`, `addonHdrColor`,
  `addonHdrLine`, `addonHdrBefore` / `addonHdrAfter`. Lignes sans addon identifié : groupe sans titre, à son rang d'arrivée.
- Limite : un addon qui réécrit une ligne existante (`SetText`) au lieu d'en ajouter une n'est pas attribué.
- Pile sans aucun addon (interface de Blizzard : arbre de talents...) → `src = "_blizz"` : ligne sans donnée classée
  `other` (pas `extras`, donc jamais masquée par la touche des infos d'addons).
- Talents à plusieurs rangs : en-têtes « Rang N » (`TP.IsRankHeader`, mot `RANK` du jeu) classés `desc`, à leur place
  entre les descriptions.
- En-têtes de rang : rendus en section (`divAlign = "LEFT"` de `Divider` : texte à gauche, trait jusqu'au bord) si
  `rankDiv ~= false` sur le bloc `desc` ; réglages `rankStyle/Font/Outline/Size/Caps/Color/Line/Before/After`.
  « Rang 1/2 » (rang du talent sous le nom) n'en est pas un.

## Unité du monde quittée (délai de grâce)

- Survol perdu (mouseover lisible absent, ou fondu du moteur détecté : opacité lisible entre 0 et 0,995, même avec
  identité secrète) → `TP.GraceStart` : panneau gardé plein, infobulle de Blizzard **garée** (`TT.Park`, `TT.graceHold`
  respecté par `ApplyVis`) : le fondu du moteur, reposé à chaque image, se superposait au panneau.
- Nouveau survol = `SetOwner` du jeu : `graceHold` effacé (`OnSetOwner`), `lostAt` effacé (`TP.Reset`).
- Délai écoulé (`unitHideDelay`, 1 s par défaut, sans réglage dans le GUI) : `GameTooltip:Hide()` (comme un
  OnLeave), panneau retiré avec son animation de sortie.
