# Consignes de travail — AishCore

Instructions permanentes d'Aishuu. Elles priment sur les comportements par défaut du harness.

## Langue et ton

- Répondre **en français**. Les termes techniques (frame, texture, spell ID, commit, tag…) restent en anglais, mais les phrases sont en FR.
- Commentaires **courts et concis**. Pas de pavés, pas de récapitulatifs interminables.
- Si une explication longue est vraiment utile, l'écrire dans un `.md` du dépôt (contexte pour une session future) plutôt que dans la réponse.

## Confiance dans le diagnostic d'Aishuu

- Il connaît son addon. Quand il affirme « le problème vient du mode d'affichage : Icônes », c'est **certain à 100 %** : chercher la cause à cet endroit, ne pas remettre en doute ni proposer d'autres pistes « au cas où ».
- Il fait **toujours un `/reload` avant de tester**. Ne jamais le lui rappeler ni supposer que la manip a été oubliée.
- C'est lui qui teste en jeu, à chaque fois. Ne pas écrire « ça compile mais je n'ai pas pu tester en jeu » (ou équivalent) dans les réponses : c'est inutile. Signaler seulement un vrai doute précis sur un comportement à vérifier.

## Aucune référence à Claude

Nulle part : messages de commit, tags annotés, patch notes, descriptions de release, noms de fichiers, commentaires de code, README, CHANGELOG.

- Pas de `Co-Authored-By: Claude ...`.
- Pas de « 🤖 Generated with Claude Code » dans les PR ou les releases.
- L'addon est publié sous le seul nom d'Aishuu sur CurseForge.

## Patch notes

Deux choses distinctes :

**Mes notes de travail** — je peux tenir mes propres patch notes librement au fil des sessions (récap des changements, notes techniques). Aucune autorisation à demander.

**Les patch notes publiées** (tag annoté, release GitHub, CurseForge) — ce ne sont **jamais** les miennes. Au moment de publier une version, demander à Aishuu s'il veut inclure ses propres patch notes, et utiliser les siennes. Ne rien publier de rédigé par moi sans qu'il l'ait validé.

Style du dépôt : **tout ce qui est publié est en anglais** — sujet de commit (`Fix ..., bump to X.Y.Z`)
comme corps du tag annoté, sous forme de puces courtes. CurseForge est international.

Quand Aishuu fournit ses notes en français, les traduire, en reprenant les **libellés officiels
de `Locales/enUS.lua`** plutôt que des traductions libres : les joueurs doivent retrouver exactement
les noms affichés dans les options. Ex. « Barre de rotation » → *Priority Bar*, « Bouton de rotation » →
*Rotation Button Module*, « Couleurs Thématiques » → *Themed Colors*.

Les échanges en session restent en français (cf. section Langue et ton).

## « Publie cette version » / « Push cette nouvelle version »

Ces deux phrases signifient : **publier sur GitHub pour déclencher la validation CurseForge**. Aishuu a déjà validé de son côté que la version est OK — ne pas redemander confirmation du contenu.

Procédure :

1. Bumper `## Version:` dans le `.toc` (et toute constante de version dans le code) si ce n'est pas déjà fait.
2. Commit sur `main` (sujet anglais, `bump to X.Y.Z`).
3. **Demander ses patch notes** (cf. section ci-dessus), puis les écrire dans `RELEASE_NOTES.md` (inclus dans le commit) et dans le tag annoté `vX.Y.Z`.
4. Ajouter ces mêmes notes à la page « Patch Notes » du GUI : `Data/PatchNotes.lua`, entrée en tête de `ns.PatchNotes` (`t` anglais, `fr` = texte d'Aishuu, `link` vers la page concernée). Inclus dans le même commit.
5. `git push origin main --follow-tags`.

**Nouvelle version majeure dans le GUI** (ex. 4.8 après 4.7.2 … 4.7.5) : supprimer toutes les entrées mineures de la majeure précédente (4.7.x) de `Data/PatchNotes.lua`, ne garder que 4.7 et 4.8. La 4.8 reprend dans ses notes le contenu de toutes ces mineures.

`RELEASE_NOTES.md` est le changelog publié sur GitHub et CurseForge (`manual-changelog` dans `.pkgmeta`) : sans lui, le packager ne publie que le sujet du commit. Pour une version mineure aux notes courtes (ex. bump de TOC), garder sous ses notes celles de la dernière version majeure, pour ne pas publier une ligne seule. Format : `## [vX.Y.Z](lien du tag) (date)`, puis `### Partie` et les puces.

Le push du tag déclenche `.github/workflows/release.yml` → `BigWigsMods/packager` → upload CurseForge via `CF_API_KEY`. Remote : `https://github.com/Aishuu87/AishCore.git`.

## Installeur et packager — copie dans Backup Auto

Après **toute modification** de l'installeur (`AishUIInstaller`) ou du packager
(`AishUIPackager`), recompiler en **Release** et déposer le binaire à jour dans
`H:\JEUX\World of Warcraft\AISH UI\Backup Auto` :

| Projet | Nom du fichier dans Backup Auto |
| --- | --- |
| `AishUIInstaller` | `INSTALLER AishUI.exe` |
| `AishUIPackager` | `AishUIPackager.exe` |

**Éléments de dev exclus des paquets** : le packager (et l'installeur à la copie) laisse de côté, à la racine d'`AishCore`, `.git`, `.github`, `.claude`, `docs`, `__pycache__`, `CLAUDE.md`, `.gitignore`, `.pkgmeta`, `.aishdev`, `*.py`, `*.pyc`, `*.bak` (`updates.txt` reste : il est généré par le packager). L'installeur nettoie aussi ces éléments chez le joueur, sauf si la destination est celle de l'auteur : fichier marqueur `.aishdev` présent, ou version du `.toc` de destination plus récente que le paquet, ou version illisible. Le marqueur `.aishdev` (vide, jamais versionné ni copié) doit rester dans le dossier Retail d'AishCore. Ces listes sont dupliquées dans `DevFiles` (`InstallService.cs` et `PackagingService.cs`) : les garder synchronisées.

Systématique, sans rien demander. La copie précédente est renommée en `.bak` avant
l'écrasement (convention déjà en place dans le dossier).

Build : projets **.NET Framework 4.7.2** (WinForms), donc `dotnet build` ne convient pas.
MSBuild se trouve ici : `F:\Visual Studio\MSBuild\Current\Bin\MSBuild.exe`.
Le dépôt de l'installeur n'est **pas sous git** : sauvegarder les fichiers touchés avant
de les modifier.

**Code commun** (lecteur Lua, arbre des modules, contrôle 3 colonnes) : `AishUIInstaller\Shared\`, lié dans les deux projets. L'arbre est lu dans `Config/ProfileModules.lua` / `UI/ProfileModulesUI.lua` / `Locales` : rien à synchroniser à la main. La copie par modules de l'installeur dépose `AishaddonDB._installerPending`, appliquée au chargement par `P.ApplyInstallerPending` (`Config/Profiles.lua`).

**Installeur Mac** : archive **séparée** pour Retail et Forever (`IncludeMacInstaller`, `FOR_MacOS__AishUI_MIDNIGHT_vX.zip` / `FOR_MacOS__AishUI_FOREVER_vX.zip`) : même contenu que le zip Windows, sans `INSTALLER AishUI.exe`, avec chaque `*.app` de `H:\JEUX\World of Warcraft\AISH UI\MAC Installer` ajouté en dernier, puis le packager pose les droits Unix (`Contents/MacOS/*` en 755), sinon l'app ne se lance pas sur Mac. Séparé du zip Windows pour limiter les faux positifs antivirus.

**`docs/PACK_VERSION.txt`** : dernière version de chaque pack, lue en ligne par l'installeur (alerte « nouvelle version »). Publié par le bouton « Annoncer les versions cochées » de la page de fin du packager (commit de ce seul fichier + push de main, sans tag).

## Lua

- `lupa` (Lua 5.1) est installé : **compiler chaque fichier modifié avant de livrer**.
- Vérifier aussi la limite des **200 locales** par chunk.
- **Chemins de police / textures** : dans la source Lua il faut un double antislash (`"Fonts\\2002.TTF"`). Un seul antislash fait lire `\200` comme un escape décimal (caractère 200) et produit un chemin mort. Relire la valeur écrite dans le fichier après coup, les outils d'édition peuvent avaler un niveau d'échappement.

## Fichiers générés — à régénérer moi-même, sans qu'Aishuu le demande

| Fichier | Script | Quand le relancer |
| --- | --- | --- |
| `Data/SearchIndex.lua` | `python generate_search_index.py` | **Après toute modif qui ajoute, retire ou renomme un texte d'option** dans `UI/SettingsPanel.lua` ou `Modules/Auras/UI/Menus/*.lua` (nouveau `L["..."]` dans une page, nouvelle page dans `CATEGORIES`). Sinon la recherche du GUI ne trouve pas la nouvelle option. Une nouvelle page dont le texte vient d'une table hors de sa fonction `Build.*` : l'ajouter à `EXTRA_BLOCKS` dans le script ; une page construite dans un fichier à part (ex. `UI/CDMLayoutPage.lua`) : l'ajouter à `EXTERNAL_PAGES`. |
| `Config/ProfileTemplate.lua` + `Modules/Auras/Core/ProfileTemplate.lua` | `python generate_profile_template.py` | **Apres chaque mise a jour du profil de reference "Template" en jeu** (faire un `/reload` avant, pour que le profil soit ecrit dans les SavedVariables). Ces deux fichiers servent de configuration de depart a tout nouveau profil et au tout premier lancement. Ne jamais les editer a la main. |
| `Data/MapOverlays.lua` | `python generate_map_overlays.py` | Calques de la carte du monde pour « Révéler la carte » (tables WorldMapOverlay / WorldMapOverlayTile des dernières builds Retail et Forever, via wago.tools). À relancer quand un patch ajoute ou modifie des zones. |
| `Data/TownAreas.lua` | `python generate_town_areas.py` | Villages (flag town d'AreaTable, via wago.tools) et leurs bâtiments (WMOAreaTable, par nom localisé) pour la zone de repos étendue `ns.IsRestArea()` (`Core.lua`). Forever n'a pas le flag : villages Retail repris par nom interne. À relancer quand un patch ajoute des villages. |
| `Data/SpellHomonyms.lua` | `python generate_spell_homonyms.py` | Variantes d'aura de même nom (même famille de classe) de chaque sort de classe / talent, Retail et Forever, via wago.tools (ex. talent Rafale 16256 → buff 16257). Injectées dans le repli `linkedSpellIDs` de `BuildWhitelist`. À relancer à chaque patch. |
| `Data/RecipeSources.lua` | `python generate_recipe_sources.py` | Sources des recettes de métier de Forever (filtre « Recettes non connues », `Modules/RecipeSources.lua`) : compétence / prix / réputation via wago.tools, vendeurs / drops / positions via pfQuest (MIT, révision figée dans le script, mention de licence dans l'en-tête généré). Liste blanche `W` des recettes de Forever (le client contient aussi Classic et SoD) : noms de la liste publiée par playfulls.com quand elle est complète, sinon plage SoD exclue. Ne jamais reprendre les données de Profession Recipe Tracker (All Rights Reserved). À relancer à chaque patch. |
| `Data/MountRarity.lua` | `python generate_mount_rarity.py` | Rareté des montures (% des joueurs qui la possèdent, mountID -> valeur) pour le champ Monture des infobulles (`TP.MountText`). Lue dans la base de **MountsJournal installé** (`../MountsJournal/database/MountsDB.lua`, Apache 2.0, mention dans l'en-tête généré). À relancer après une mise à jour de MountsJournal. |
| `Libs/SpellSchools.lua` (table T2) | `python generate_spell_schools.py` | Complète les écoles (SpellMisc via wago.tools) des sorts à dégradé perso (T1) absents de T2 : nom d'école des infobulles. Ne remplace aucune valeur existante. À relancer après une mise à jour de T1. |
| `Data/ModelPaths.lua` | `python generate_model_paths.py` | Seulement pour **mettre à jour la liste des modèles 3D** (nouveau patch WoW avec de nouveaux modèles). Télécharge la listfile communautaire. Inutile après une modif de code. |

### Traductions bénévoles — `locale_sheet.py` (dépendance : `pip install openpyxl`)

- `python locale_sheet.py export deDE [--missing]` → `docs/translations/AishCore_Translation_deDE.xlsx` (s'ouvre dans Google Sheets), à envoyer au traducteur. Lignes rangées par page du GUI (lit `Data/SearchIndex.lua` : le régénérer avant), notes auto, français en référence. `--missing` : seulement les clés à traduire ou dont l'anglais a changé.
- `python locale_sheet.py import <fichier.xlsx>` → fusionne dans `Locales/deDE.lua` (généré, avec empreinte `-- @xxxxxx` de l'anglais) et ajoute la ligne au `.toc`. Une ligne dont les `%s` / codes couleur diffèrent de l'anglais est ignorée. Ne pas importer en `frFR` : il reste maintenu à la main.

Les scripts sont dans `.gitignore` : ils restent en local, seuls les `.lua` générés sont versionnés.
Compiler le fichier généré après coup (cf. section Lua).

## Version Forever (`_forever_`) — un seul code, en miroir

Le dossier Retail est la **seule source**. La copie `_forever_\Interface\AddOns\AishCore`
n'est jamais éditée à la main : après **toute modification** d'AishCore, la resynchroniser,
sans rien demander :

```
robocopy "H:\JEUX\World of Warcraft\_retail_\Interface\AddOns\AishCore" "H:\JEUX\World of Warcraft\_forever_\Interface\AddOns\AishCore" /MIR /XD .git .github docs __pycache__ /XF *.py CLAUDE.md AishCore.toc.bak .gitignore .aishdev
```

Différences de client dans le code, jamais par fichiers séparés (cf. `docs/PLAN_MULTI_CLIENT.md`) :
- `ns.IsModuleAvailable(id)` / `MODULE_RULES` (`Core.lua`) : module absent d'un client ;
  préférer la détection d'API au nom du client ;
- `ns.IsForever` : branche locale, commentée, quand aucune API ne tranche ;
- ne **jamais** réassigner une fonction globale de WoW hors d'un `if ns.IsForever` (taint en Retail).

## Polices

Tout **nouveau champ texte** ajouté doit utiliser la police **2002** par défaut, via `ns.FONT_FALLBACK` (jamais `"Fonts\\2002.TTF"` en dur) : sur un client zhCN elle vaut `ARKai_T.ttf`, 2002 n'ayant pas les glyphes chinois (carrés à la place du texte).

Raison : garantir que les nouveaux profils ne dépendent pas d'une police absente chez l'utilisateur (2002 est embarquée dans le client WoW).
