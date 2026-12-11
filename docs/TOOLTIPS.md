# Infobulles (`Modules/Tooltips.lua`, `UI/TooltipsPage.lua`)

Section GUI **Interface**, page `tooltips`. Clé de profil : `tooltips` (défauts dans `Config/Defaults.lua`).
Stratégies reprises d'EllesmereUI (visibilité par « parking ») et d'ElvUI (ancrage au curseur), sans leur code.

## Anti-taint

- Aucune fonction de Blizzard remplacée : `hooksecurefunc`, `HookScript`, `TooltipDataProcessor.AddTooltipPostCall`.
- Aucun champ écrit sur leurs cadres : état dans des tables à clés faibles (`skins`, `contentColor`, `known`).
- Toute valeur lue (texte de ligne, nom, GUID, niveau, réaction…) peut être secrète : `Sec()` / `B()` avant usage.
  Unité à identité secrète (`C_Secrets.ShouldUnitIdentityBeSecret`) : aucune décoration.

## Visibilité

- Infobulle masquée = **garée** : `GameTooltip:SetParent(host)` (cadre caché), jamais `Hide()` ni alpha. Elle reste
  « affichée » pour le jeu (rafraîchie par son chemin sécurisé) ; la révéler = `SetParent` d'origine + strate `TOOLTIP`.
  `ShoppingTooltip1/2` (comparaisons) suivent.
- Décision à 3 moments : `SetOwner` (reset, classement par propriétaire), post-call des données (classement par
  `TooltipDataType`), `OnShow`. Passage en / hors combat : garée si la règle le demande, jamais révélée (la suivante
  repart de `SetOwner`). Touche « afficher quand même » : `MODIFIER_STATE_CHANGED`.
- Type : 1) ancêtres du propriétaire dans `known` (racines de Blizzard `ROOTS` résolues par nom, cadres d'AishCore
  marqués par `ns.TooltipKind(frame, kind)` juste après leur `SetOwner`, panneau d'options = `gui`, jamais masqué) ;
  2) bouton d'action d'un autre addon (`action` / `_state_type`) → sorts ; 3) `TooltipDataType` (`TypeKind`).
- Mode simple : la règle s'applique à toutes les infobulles (sauf `gui`). Mode avancé : type inconnu = toujours affiché.

## Habillage

- `NineSlice` à alpha 0 ; fond 9 parties (textures `ExtraBars.BG_TEXTURES`) créé sur l'infobulle (BACKGROUND -8),
  coins de taille fixe et bords tendus entre eux (aucune mesure) ; bordure = cadre enfant (`ns.SetPixelBackdrop`).
- Re-skin à chaque `OnShow` et, une image plus tard, après `SharedTooltip_SetBackdropStyle` (appelée par du code sécurisé).
- Polices : objets partagés `GameTooltipHeaderText` / `GameTooltipText` / `GameTooltipTextSmall`, valeurs d'origine
  relevées une fois et rendues module coupé. Idem ancres de `GameTooltipStatusBar`.
- Fonds non pleins : bord élargi (+16 flou, +8 grunge) et débordant de l'infobulle (sinon le fondu tient en 4 px) ;
  grunge : cœur plein (`s.core`) sous les 9 parties, leurs bandes de bord ont des trous étirés sur toute la longueur.
- Texte, mode avancé (`textAdvanced`) : police / contour par objet de police (`hdr` / `txt` / `sml`), couleur appliquée
  aux seules lignes blanches (`RecolorTip`, à l'`OnShow` et après le post-traitement) ; `lblColor` = libellés ajoutés.
- Ornements (`Ornaments`, toutes les infobulles habillées) : icône hors du bord gauche (objet, sort, aura), lueur en
  dégradé en haut (qualité ≥ Inhabituel, école via `CastBar.SchoolGradient`, difficulté de l'unité). Effacés à
  `OnTooltipCleared` / `OnHide`.
- Bordure « couleur du contenu » : qualité d'objet (≥ Inhabituel), classe / réaction, effacée à `OnTooltipCleared`.

## Infobulles redessinées

Concepteur (`Modules/TooltipPanel.lua`) : cf. `docs/TOOLTIP_DESIGNER.md`. Exception à la règle « jamais d'alpha » :
la vraie infobulle sous le panneau est mise à **alpha 0**, pas garée. Garée, le jeu ferme une infobulle d'objet
(`IsShown` devient faux, vérifié en jeu). Alpha remis à 0 par hook `SetAlpha` + pilote, rendu à 1 au retrait ou
touche `designOrigKey` (Alt) enfoncée. Le parcage reste pour la règle de visibilité.

## Infos

- Unités (`DecorateUnit`) : nom réécrit (titre, royaume, ABS/NPD), couleurs classe / réaction, lignes guilde / niveau
  recolorées, lignes JcJ / faction vidées (`SetText("")`), lignes ajoutées sans doublon (`AddPair` / `HasLine` : un
  rafraîchissement peut rejouer le post-traitement).
- Inspection : `NotifyInspect` hors combat, une demande / 2 s, cache 2 min par GUID ; `INSPECT_READY` ajoute les lignes si
  l'infobulle montre toujours ce joueur.
- Aperçu du GUI (`TT.CreatePreview`) : trois fausses infobulles (joueur, sort, objet épique) construites par le module,
  mêmes objets de police, même `TT.Skin` / `TT.StyleBar` ; contenu recalculé à chaque réglage (`P:Refresh`), module
  coupé = aspect Blizzard. Pas de vraie infobulle (`SetUnit` dans le GUI : peu fiable).

## Infobulle des boutons d'aura du moteur (Midnight)

Les barres d'auras construites avec les boutons d'aura du moteur (ex. EllesmereUI) partagent `AuraButtonTooltip`,
copie **protegee** de `GameTooltip` : invisible pour `EnumerateFrames`, pas de post-call, aucun hook. Seul reglage :
`AuraContainerInbound.SetTooltipBackdrop(info)` (backdrop : fond uni + bordure, `centerColor`, `borderColor`) /
`ResetTooltipStyle()`. `SyncAuraTooltip` (`Modules/Tooltips.lua`) y pose la couleur de fond et la bordure du module
(a la connexion + 3 s, apres EllesmereUI, et a chaque reglage). Ni texture grunge, ni police, ni panneau redessine.
