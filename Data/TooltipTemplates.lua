-- Data/TooltipTemplates.lua : gabarits prets du concepteur d'infobulles (Modules/TooltipPanel.lua,
-- docs/TOOLTIP_DESIGNER.md). Un gabarit = une mise en page par type d'infobulle (item, spell, unit, mount, toy, pet).
--
-- frame  : minWidth / maxWidth (largeur totale), padding, rowGap (entre lignes), scale,
--          glow (alpha de la lueur de qualite en haut, 0 = aucune), glowHeight
-- icon   : pos = "left" | "right" | "top" | "outside" | "none", size, gap, border (epaisseur, couleur de qualite)
-- blocks : dans l'ordre d'affichage. Bloc d'element { el = cle } ou separateur { divider = "line" | "fade" | "space" }.
--   zone        "header" (a cote de l'icone) | "body" (defaut) | "footer" (bande sombre en bas)
--   hidden      true = masque
--   font, size, outline ("NONE" / "OUTLINE" / "THICKOUTLINE") : defaut = police / taille / contour du module
--   color       { r, g, b } ; nil = couleur du jeu ; "quality" = couleur de qualite ; "themed" = couleur thematique
--   rightColor  idem pour le texte de droite
--   keepRed     (defaut true) : une ligne rouge du jeu (prerequis non rempli) reste rouge
--   caps        majuscules
--   align       "LEFT" | "CENTER" | "RIGHT"
--   pair        "split" (gauche / droite aux deux bords, defaut) | "join" (gauche · droite)
--   sameLine    la 1re ligne du bloc va a droite de la derniere ligne du bloc precedent
--   bullet      nil | "square" | "diamond" | "circle" | "plus" | "dash" ; bulletColor (defaut "accent"), bulletSize
--   vbar        barre verticale a gauche du bloc ; vbarColor (defaut "accent")
--   rightOnly   seulement le texte de droite (ex. prix sans "Prix de vente :")
--   height      barre de vie (element "health" des unites)
--   indent, spaceBefore, spaceAfter, lineGap (entre les lignes du bloc)
--   label       libelle personnalise ("iLvl" : "Niveau d'objet 639" -> "iLvl 639")
--   badge       bloc affiche dans un encart sous l'icone (icone a gauche / a droite) ; badgeRight : seulement son
--               texte de droite (rang du sort, type d'objet), la ligne garde sa partie gauche
-- Couleurs : "accent" = couleur du contenu (qualite, ecole du sort, classe / reaction).
-- numColor : couleur des valeurs chiffrees du texte (nil = couleur de la ligne), meme format que color.
-- frame.glowStyle : "auto" (style de la page, sinon selon le fond) | "soft" | "grunge" | "hard".
-- Separateur : color { r, g, b, a }, margin (espace au-dessus et au-dessous), inset (retrait des bords), height.
-- Un element absent du gabarit est ajoute a la fin du corps (aucune info perdue).
local addonName, ns = ...

local DIM    = { 0.62, 0.62, 0.62 }
local SOFT   = { 0.86, 0.86, 0.86 }
local GOLD   = { 1, 0.82, 0.2 }
local GREEN  = { 0.35, 0.9, 0.35 }
local FLAVOR = { 0.95, 0.8, 0.45 }
local RULE   = { 1, 1, 1, 0.12 }

ns.TooltipTemplates = {
  {
    key = "aish",
    item = {
      frame = { minWidth = 250, maxWidth = 400, padding = 12, rowGap = 2, scale = 1,
                glow = 0.25, glowHeight = 46 },
      icon  = { pos = "left", size = 40, gap = 10, border = 1 },
      blocks = {
        { el = "compare",  zone = "header", size = 10, color = DIM, caps = true },
        { el = "name",     zone = "header", size = 15 },
        { el = "ilvl",     zone = "header", size = 11, color = GOLD },
        { el = "upgrade",  zone = "header", size = 11, color = SOFT },
        { el = "slot",     zone = "header", size = 11, color = SOFT, pair = "join" },
        { divider = "fade", margin = 6 },
        { el = "binding",  size = 11, color = DIM },
        { el = "damage",   size = 12 },
        { el = "speed",    size = 12, sameLine = true },
        { el = "dps",      size = 12, color = SOFT },
        { el = "armor",    size = 12 },
        { el = "stats",    size = 12, spaceBefore = 2 },
        { el = "socket",   size = 12, spaceBefore = 2 },
        { el = "enchant",  size = 12, color = GREEN },
        { el = "equip",    size = 12, bullet = "square", bulletColor = { 0.35, 0.9, 0.35, 1 }, spaceBefore = 4, lineGap = 3,
          numColor = { 1, 0.78, 0.35, 1 } },
        { el = "use",      size = 12, bullet = "diamond", bulletColor = { 0.35, 0.9, 0.35, 1 }, spaceBefore = 4, lineGap = 3,
          numColor = { 1, 0.78, 0.35, 1 } },
        { el = "setName",  size = 12, color = GOLD, spaceBefore = 6 },
        { el = "setItem",  size = 11, indent = 10 },
        { el = "setBonus", size = 11, spaceBefore = 2, numColor = { 1, 0.78, 0.35, 1 } },
        { el = "hint",     size = 11, color = GREEN, spaceBefore = 4 },
        { el = "flavor",   size = 11, color = FLAVOR, spaceBefore = 6 },
        { el = "other",    size = 11, spaceBefore = 4 },
        { el = "require",  size = 11, spaceBefore = 4 },
        { el = "transmog", size = 11, color = { 0.6, 0.6, 1 } },
        { el = "delta",    size = 11, spaceBefore = 6 },
        { divider = "line", color = RULE, margin = 5 },
        { el = "extras",   size = 11 },
        { el = "durability", zone = "footer", size = 11, color = SOFT },
        { el = "price",    zone = "footer", size = 11, sameLine = true },
        { el = "auction",  zone = "footer", size = 11, color = DIM, rightColor = SOFT },
        { el = "count",    zone = "footer", size = 11, color = DIM, rightColor = SOFT },
        { el = "catalyst", zone = "footer", size = 11, color = DIM },
        { el = "id",       zone = "footer", size = 11, color = DIM, rightColor = SOFT },
      },
    },
    spell = {
      frame = { minWidth = 240, maxWidth = 340, padding = 12, rowGap = 2, scale = 1,
                glow = 0.25, glowHeight = 46 },
      icon  = { pos = "left", size = 36, gap = 10, border = 1 },
      blocks = {
        { el = "name",    zone = "header", size = 15, color = { 1, 1, 1 } },
        { el = "rank",    zone = "header", size = 11, color = DIM, sameLine = true },
        { el = "macro",   zone = "header", size = 11, color = DIM },
        { el = "cost",    zone = "header", size = 11, color = SOFT },
        { el = "range",   zone = "header", size = 11, color = SOFT, sameLine = true },
        { el = "cast",    zone = "header", size = 11, color = SOFT },
        { el = "cooldown", zone = "header", size = 11, color = SOFT, sameLine = true },
        { divider = "fade", margin = 6 },
        { el = "time",    size = 11, color = GOLD },
        { el = "require", size = 11 },
        { el = "desc",    size = 12, color = { 1, 0.86, 0.45 }, lineGap = 4, numColor = { 1, 1, 1, 1 } },
        { el = "other",   size = 11, spaceBefore = 4 },
        { divider = "line", color = RULE, margin = 5 },
        { el = "extras",  size = 11 },
        { el = "id",      zone = "footer", size = 11, color = DIM, rightColor = SOFT },
      },
    },
    unit = {
      frame = { minWidth = 220, maxWidth = 320, padding = 12, rowGap = 2, scale = 1,
                glow = 0.25, glowHeight = 46 },
      icon  = { pos = "left", size = 38, gap = 10, border = 1 },
      blocks = {
        { el = "name",    zone = "header", size = 15 },
        { el = "guild",   zone = "header", size = 11 },
        { el = "level",   zone = "header", size = 11, color = SOFT },
        { el = "health",  height = 5, spaceBefore = 6, spaceAfter = 2 },
        { el = "faction", size = 11, color = DIM },
        { el = "quest",   size = 11, spaceBefore = 4 },
        { el = "other",   size = 11 },
        { el = "extras",  size = 11 },
        { el = "target",  zone = "footer", size = 11, color = DIM },
        { el = "role", zone = "footer", size = 11, color = DIM },
        { el = "specInfo", zone = "footer", size = 11, color = DIM },
        { el = "ilvlInfo", zone = "footer", size = 11, color = DIM },
        { el = "mplus", zone = "footer", size = 11, color = DIM },
        { el = "mount", zone = "footer", size = 11, color = DIM },
        { el = "id",      zone = "footer", size = 11, color = DIM, rightColor = SOFT },
      },
    },
    mount = {
      frame = { minWidth = 240, maxWidth = 340, padding = 12, rowGap = 2, scale = 1,
                glow = 0.25, glowHeight = 46 },
      icon  = { pos = "left", size = 36, gap = 10, border = 1 },
      blocks = {
        { el = "name",    zone = "header", size = 15, color = { 1, 1, 1 } },
        { el = "cast",    zone = "header", size = 11, color = SOFT },
        { divider = "fade", margin = 6 },
        { el = "require", size = 11 },
        { el = "desc",    size = 12, color = { 1, 0.86, 0.45 }, lineGap = 4 },
        { el = "warband",   size = 11, spaceBefore = 6 },
        { el = "mountType", size = 11, sameLine = true },
        { el = "other",   size = 11, spaceBefore = 4 },
        { divider = "line", color = RULE, margin = 5 },
        { el = "extras",  size = 11 },
        { el = "id",      zone = "footer", size = 11, color = DIM, rightColor = SOFT },
      },
    },
    toy = {
      frame = { minWidth = 240, maxWidth = 360, padding = 12, rowGap = 2, scale = 1,
                glow = 0.25, glowHeight = 46 },
      icon  = { pos = "left", size = 38, gap = 10, border = 1 },
      blocks = {
        { el = "name",     zone = "header", size = 15 },
        { el = "itemType", zone = "header", size = 11, color = SOFT },
        { el = "binding",  zone = "header", size = 11, color = DIM },
        { divider = "fade", margin = 6 },
        { el = "use",      size = 12, bullet = "diamond", bulletColor = { 0.35, 0.9, 0.35, 1 }, lineGap = 3,
          numColor = { 1, 0.78, 0.35, 1 } },
        { el = "itemCd",   size = 11, color = SOFT },
        { el = "duration", size = 11, color = SOFT },
        { el = "hint",     size = 11, color = GREEN, spaceBefore = 4 },
        { el = "flavor",   size = 11, color = FLAVOR, spaceBefore = 6 },
        { el = "require",  size = 11, spaceBefore = 4 },
        { el = "known",    size = 11 },
        { el = "toyWarband", size = 11 },
        { el = "other",    size = 11, spaceBefore = 4 },
        { divider = "line", color = RULE, margin = 5 },
        { el = "extras",   size = 11 },
        { el = "price",    zone = "footer", size = 11 },
        { el = "auction",  zone = "footer", size = 11, color = DIM, rightColor = SOFT },
        { el = "count",    zone = "footer", size = 11, color = DIM, rightColor = SOFT },
        { el = "id",       zone = "footer", size = 11, color = DIM, rightColor = SOFT },
      },
    },
    pet = {
      frame = { minWidth = 220, maxWidth = 300, padding = 12, rowGap = 2, scale = 1,
                glow = 0.25, glowHeight = 46 },
      icon  = { pos = "left", size = 38, gap = 10, border = 1 },
      blocks = {
        { el = "name",      zone = "header", size = 15 },
        { el = "level",     zone = "header", size = 11, color = SOFT },
        { el = "petType",   zone = "header", size = 11, color = SOFT, sameLine = true },
        { divider = "fade", margin = 6 },
        { el = "petHealth", size = 12 },
        { el = "petPower",  size = 12 },
        { el = "petSpeed",  size = 12 },
        { el = "owned",     size = 11, spaceBefore = 4 },
        { el = "id",        zone = "footer", size = 11, color = DIM, rightColor = SOFT },
      },
    },
    petAbility = {
      frame = { minWidth = 240, maxWidth = 300, padding = 12, rowGap = 2, scale = 1,
                glow = 0.25, glowHeight = 46 },
      icon  = { pos = "left", size = 38, gap = 10, border = 1 },
      blocks = {
        { el = "name",      zone = "header", size = 15 },
        { el = "petType",   zone = "header", size = 11, color = SOFT },
        { divider = "fade", margin = 6 },
        { el = "duration",  size = 11, color = SOFT },
        { el = "cooldown",  size = 11, color = SOFT },
        { el = "cdLeft",    size = 11 },
        { el = "other",     size = 11 },
        { el = "hitChance", size = 11, color = SOFT },
        { el = "desc",      size = 12, spaceBefore = 2 },
        { divider = "line", color = RULE, margin = 5 },
        { el = "strong",    size = 12 },
        { el = "weak",      size = 12 },
        { el = "id",        zone = "footer", size = 11, color = DIM, rightColor = SOFT },
      },
    },
  },
}
