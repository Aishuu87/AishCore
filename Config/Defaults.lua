-- Config/Defaults.lua : Valeurs par défaut et thèmes par spécialisation
local addonName, ns = ...

-- Extra Barres (Modules/ExtraBars.lua) : réglages par défaut d'une barre. tags[tag] = true/false
-- (false explicite, sinon MergeDefaults réactiverait un tag décoché).
local function ExtraBarDefaults(enabled, y, tags)
  local t = {}
  for _, tag in ipairs(tags) do t[tag] = true end
  return {
    enabled = enabled, tags = t,
    -- Objets exclus de cette barre : [itemID] = true
    blacklist = {},
    -- Disposition (largeur / hauteur indépendantes : l'icône est rognée, jamais déformée)
    x = 0, y = y, buttonWidth = 32, buttonHeight = 32, spacing = 4, buttonsPerRow = 12, maxButtons = 12,
    vertical = false, startCorner = "TOPLEFT",
    -- Ancrage horizontal de la barre : "CENTER" (croit des deux cotes), "LEFT" (bord gauche fixe, croit vers
    -- la droite) ou "RIGHT" (bord droit fixe, croit vers la gauche). x/y sont les coordonnees de ce point.
    anchor = "CENTER",
    -- Visibilité : "always" | "combat" | "nocombat" ; survol = opacité réduite hors survol
    visibility = "always", alpha = 1, mouseover = false, mouseoverAlpha = 0,
    -- Icônes
    iconZoom = true, showBorder = true, borderColor = { 0, 0, 0, 1 },
    -- Piles (police 2002 : embarquée dans le client)
    showCount = true, countFont = "Fonts\\2002.TTF", countSize = 12, countOutline = "OUTLINE",
    countPoint = "BOTTOMRIGHT", countOffsetX = 0, countOffsetY = 0, countColor = { 1, 1, 1, 1 },
    -- Temps de recharge
    bandageCooldown = true, showCooldownNumbers = true, cooldownFont = "Fonts\\2002.TTF", cooldownSize = 12,
    cooldownOutline = "OUTLINE", cooldownColor = { 1, 1, 1, 1 }, swipeAlpha = 0.7,
    -- Raccourcis clavier
    showKeybind = true, keybindFont = "Fonts\\2002.TTF", keybindSize = 10, keybindOutline = "OUTLINE",
    keybindPoint = "TOPRIGHT", keybindOffsetX = 0, keybindOffsetY = 0, keybindColor = { 0.9, 0.9, 0.9, 1 },
    -- Arrière-plan : marges autour des boutons, bords adoucis (px), contour net optionnel
    bgEnabled = false, bgTexture = "soft", bgColor = { 0, 0, 0, 0.6 }, bgPadX = 6, bgPadY = 6,
    bgEdge = 16, bgBorderSize = 0, bgBorderColor = { 0, 0, 0, 1 },
  }
end

-- Barres de vie (Modules/UnitBars.lua) : réglages propres à une barre ; `o` = ce qui diffère d'une barre à l'autre.
local function UnitBarDefaults(o)
  local t = {
    enabled = true, width = 200, height = 4,
    -- Disposition : "free" (x / y), "mirror" (symétrique de la barre mirrorOf, axe vertical au centre de l'écran) ou
    -- "parent" (suit la barre mirrorOf, décalée de relX / relY)
    layout = "free", relX = 0, relY = 0,
    -- Nom (police 2002 : embarquée dans le client). Ancrage = point de la barre (9 points), justification LEFT / CENTER / RIGHT
    showName = true, nameAlways = false, showLevel = false, nameFont = "Fonts\\2002.TTF", nameOutline = "OUTLINE", nameSize = 14,
    nameAnchor = "TOPLEFT", nameJustify = "LEFT", nameOffX = 0, nameOffY = 2, nameShadow = false, nameShadowAlpha = 0.8, nameShadowFlip = false, nameBoxW = 0, nameShadowW = 100, nameShadowH = 100,
    -- Texte de vie, dans un cadre ancré à la barre ; hpMode "pct" (0-100) ou "value" (abrégée)
    hpShow = false, hpFont = "Fonts\\2002.TTF", hpOutline = "OUTLINE", hpSize = 8, hpMode = "pct", hpHoverValue = false,
    hpAnchor = "TOPLEFT", hpOffX = -1, hpOffY = 0, hpBoxW = 32, hpBoxH = 17, hpBg = true,
    hpBgColor = { 0.0549, 0.0549, 0.0549, 1 }, hpBgShape = "rect",   -- cadre du texte de vie : rect / diamond / circle
    -- Remplissage : textures (clés de ns.BAR_TEXTURES) et sens (LTR, RTL, BTT, TTB)
    bgTexture = "flat", barTexture = "flat", fillDir = "LTR",
    -- Formes décoratives : circle / chevron / diamond / square ou combinées (circle_chevron...), 1 à 5 par côté,
    -- côté LEFT / RIGHT / BOTH de la barre. nameShadow : ombre derrière la barre (section Nom)
    showDots = true, dotShape = "circle", dotCount = 3, dotSize = 9, dotRatio = 0, dotGap = 3, dotSpacing = 3, dotSide = "LEFT",
    -- Mode JcJ : unité JcJ = icône des épées (pvpShow) ; pvpReplace = à la place des points (côté dotSide), sinon
    -- placée librement (pvpAnchor sur la barre + pvpX / pvpY) ; couleur "themed" (celle des points) ou "custom"
    -- (pvpColor) ; rotation "0" / "90" / "180" / "270" (degrés)
    pvpShow = true, pvpAnchor = "LEFT", pvpX = -14, pvpY = 0,
    pvpReplace = true, pvpSize = 18, pvpGap = 2, pvpOffY = 0, pvpAlpha = 1, pvpRotation = "0",
    pvpColorMode = "themed", pvpColor = { 1, 1, 1, 1 },
    -- Distinguer la faction : emblème Alliance / Horde selon l'unité, réglages communs (pvpF...) ; couleur "original" possible
    pvpFaction = false,
    pvpFSize = 20, pvpFGap = 2, pvpFOffY = 0, pvpFAlpha = 1, pvpFRotation = "0", pvpFColorMode = "original", pvpFColor = { 1, 1, 1, 1 },
    -- Barre de ressource : "inside" (sur le bas de la barre de vie) ou "outside" (dessous) ; largeur en % de la barre
    -- de vie ; couleur du type de ressource (powerTypeColor) ou couleur unique (powerColor)
    powerShow = false, powerPlacement = "outside", powerWidth = 100, powerHeight = 3, powerOffX = 0, powerOffY = 0,
    powerTypeColor = true, powerColor = { 0.00, 0.45, 1.00, 1 }, powerBgColor = { 0.0549, 0.0549, 0.0549, 1 }, powerAlpha = 1,
    -- Couleur de la difficulte / de la reaction (cible, focalisation, cible de la cible) : elements colores (niveau,
    -- nom, barre ; difficulte prioritaire) et couleurs
    diffLevel = true, diffName = false, diffBar = false,
    reactLevel = false, reactName = true, reactBar = true,
    diffColorTrivial = { 0.50, 0.50, 0.50, 1 }, diffColorEasy = { 0.25, 0.75, 0.25, 1 }, diffColorNormal = { 1.00, 0.82, 0.00, 1 },
    diffColorHard = { 1.00, 0.50, 0.25, 1 }, diffColorSkull = { 1.00, 0.10, 0.10, 1 },
    reactColorHostile = { 0.780, 0.251, 0.251, 1 }, reactColorNeutral = { 0.855, 0.773, 0.361, 1 },
    reactColorFriendly = { 0.294, 0.686, 0.298, 1 },
  }
  for k, v in pairs(o) do t[k] = v end
  return t
end

-- Barres d'action (Modules/ActionBars.lua) : reglages communs a toutes les barres, `o` = surcharges de la barre
local function ActionBarDefaults(o)
  local F = ns.FONT_FALLBACK
  local t = {
    enabled = true, count = 12, perRow = 12, width = 36, height = 36, spacingX = 2, spacingY = 2,
    growH = "RIGHT", growV = "DOWN", x = 0, y = 0,
    flyoutDir = "UP",   -- sens d'ouverture des tiroirs (sorts a tiroir, menu des totems)
    -- visibilite : mode "normal" / "discreet" / "advanced" (regles cumulables, cf. ActionBars RuleShow)
    visMode = "normal",
    visAlways = true, visHover = false, visCombat = false, visFriendly = false, visAttackable = false, visGroup = false,
    visInstance = false, visInjured = false, hideMounted = false, hideResting = false,
    hideVehicle = true, hideSkyriding = false, showEmpty = false,
    -- opacite : alpha quand montree, mouseoverAlpha quand cachee (Normal / Discret ; Avance : barres "Au survol")
    alpha = 1, mouseoverAlpha = 0,
    -- boutons
    shape = "square", iconZoom = true, borderSize = 1, borderColor = { 0, 0, 0, 1 }, borderThemed = false,
    slotColor = { 0, 0, 0, 0.5 }, hoverColor = { 1, 1, 1, 0.25 }, pushedColor = { 1, 0.82, 0, 0.35 },
    checkedColor = { 1, 1, 1, 0.35 },
    cdNumbers = true, cdFont = F, cdSize = 14, cdOutline = "OUTLINE", cdColor = { 1, 1, 1, 1 }, swipeAlpha = 0.8,
    hkShow = true, hkShort = true, hkFont = F, hkSize = 11, hkOutline = "OUTLINE", hkColor = { 1, 1, 1, 1 },
    hkAnchor = "TOPRIGHT", hkX = -1, hkY = -2,
    ctShow = true, ctFont = F, ctSize = 12, ctOutline = "OUTLINE", ctColor = { 1, 1, 1, 1 },
    ctAnchor = "BOTTOMRIGHT", ctX = -1, ctY = 2,
    nmShow = false, nmFont = F, nmSize = 10, nmOutline = "OUTLINE", nmColor = { 1, 1, 1, 1 },
    nmAnchor = "BOTTOM", nmX = 0, nmY = 2,
    -- fond de barre (textures du Compartiment d'addons)
    bgTexture = "none", bgColor = { 0, 0, 0, 0.6 }, bgPadX = 6, bgPadY = 6, bgEdge = 16,
    bgBorderSize = 0, bgBorderColor = { 0, 0, 0, 1 }, bgAlpha = 0.6,
    -- surbrillance des procs (glow d'AishCore a la taille de l'icone) : "auto" = style Blizzard du client, "none"
    glowStyle = "auto", glowColor = { 1, 1, 1, 1 }, glowThemed = false, procStart = "auto",
    -- couleurs thematiques des textes ("Texte de puissance" du module Couleurs)
    cdThemed = false, hkThemed = false, ctThemed = false, nmThemed = false,
    -- orientation des textures (forme des boutons, fond) variee d'un bouton / d'une barre a l'autre
    texVariation = false,
  }
  for k, v in pairs(o or {}) do t[k] = v end
  return t
end
ns.ActionBarCommon = ActionBarDefaults()

ns.Defaults = {
  -- Cercle de ressource (mana)
  resourceCircle = {
    locked = false,   -- verrou du glisser-deposer (cf. SetDraggable)
    enabled = true,
    -- Delai Attaque auto (Forever uniquement) : arc qui se vide entre deux attaques automatiques
    swingEnabled = false,
    swingStrata = "mid",            -- "bg" (derriere le fond) | "mid" | "front" (devant, sous le texte)
    swingSizeRatio = 1.15,          -- diametre = size * ratio
    swingBarMode = false,           -- true : simple barre au lieu de l'arc
    swingIgnoreOffhand = false,     -- ambidextrie : seule la main principale est suivie
    swingRangedOnly = false,        -- tirs uniquement : rien pour les coups en melee
    swingBarFillUp = false,         -- remplissage inverse de la barre (swingFillUp = celui de l'arc)
    swingBarBgColor = { 0, 0, 0, 0.45 },   -- fond de la barre
    swingBarColor = { 1, 0.82, 0.2, 1 },
    swingBarUseSpecColor = false,
    swingBarSpecColorKey = "powercircle",
    swingFillUp = false,            -- false : vidage ; true : remplissage
    swingDirection = "cw",          -- arc : "cw" | "ccw" | "mirror" (depuis le point de depart)
    swingRotation = 0,              -- arc : point de depart, en degres (0 = haut, sens horaire)
    swingAngle = 360,               -- arc : etendue en degres
    swingThickness = 3,             -- arc : 1 (fin) a 8 (epais)
    swingBarX = 0, swingBarY = -58, -- barre : decalage depuis le centre du cercle
    swingBarLength = 120,
    swingBarThickness = 8,
    swingBarDirection = "ltr",      -- "ltr" | "rtl" | "in" | "out"
    swingColor = { 1, 0.82, 0.2, 1 },
    swingUseSpecColor = false,
    swingSpecColorKey = "powercircle",
    -- Regen de mana (Forever uniquement) : regle des 5 secondes puis ticks de regen (2 s)
    manaRegenEnabled = false,
    manaRegenBarMode = false,
    manaRegenDots = false,              -- dots decoratifs : seul le 3 reste pendant les 5 s, les autres reviennent un a un
    manaRegenDotsMode = "four",         -- "four" (2, 3, 4, 5 s) | "two" (2,5 et 5 s)
    -- Voyant (rond + halo) et lueur derriere le fond de texte : allumes pendant la regen, couleur des ticks
    manaRegenLamp = false,
    manaRegenLampSize = 6,
    manaRegenLampX = 0, manaRegenLampY = -14,   -- sous le texte de la ressource principale
    manaRegenLampColor = { 0.6, 0.85, 1, 1 },   -- voyant
    manaRegenLampGlowSize = 24,                 -- lueur derriere le point du voyant
    manaRegenTbGlowColor = { 0.6, 0.85, 1, 1 }, -- lueur du fond de texte
    manaRegenTbGlowThemed = false,              -- Couleurs Thematiques : element "Lueur"
    manaRegenPulse = false,                     -- les lueurs (voyant, fond de texte) respirent
    -- Couleurs Thematiques au lieu des couleurs propres (5 s : cercle de puissance, voyant : decoration A + lueur, lueur du texte : lueur)
    manaRegenThemed = false,
    manaRegenLampThemed = false,
    manaRegenTbGlow = false,
    manaRegenTbGlowSize = 70,
    manaRegenTbGlowX = 0, manaRegenTbGlowY = 0,
    manaRegenColor = { 0.25, 0.55, 1, 1 },      -- regle des 5 s
    -- Arc : memes reglages que l'arc principal (rayon x 1.1 x taille, epaisseur, angles, type de remplissage)
    manaRegenSizeRatio = 1.2,
    manaRegenArcThickness = 0.1,
    manaRegenArcStart = 0, manaRegenArcEnd = 0,   -- fin = depart : cercle complet
    manaRegenArcFill = "cw",                      -- "cw" | "ccw" | "mirror_out" | "mirror_in" | "vertical"
    manaRegenFillUp = false,
    manaRegenBarX = 0, manaRegenBarY = -70,
    manaRegenBarLength = 120,
    manaRegenBarThickness = 4,
    manaRegenBarDirection = "ltr",
    manaRegenBarFillUp = false,
    manaRegenBarBgColor = { 0, 0, 0, 0.45 },
    size = 80,
    -- Cache sombre sous le texte central, en pixels (cf. bar.textBackdrop).
    textBackdropSize = 35,
    bgSize = 88,
    arcSize = 64,
    arcOffsetX = 27,
    arcOffsetY = 5,
    fontSize = 14,
    font = "Fonts\\2002.TTF",
    x = 0,
    y = 0,
    anchor = "CENTER",
    textColor = { 0, 176/255, 255/255, 1 },   -- couleur du texte de ressource (hors couleurs thematiques)
    themedColors = true,                      -- couleurs du module Couleurs ; decoche : arcColor + textColor
    arcColor = { 0, 176/255, 255/255, 1 },    -- couleur de l'arc (hors couleurs thematiques)
    bgColor = { 0x0e/255, 0x0e/255, 0x0e/255, 1 },   -- couleur de l'arriere plan (fond, masques, fond du texte)
    dotColors = {
      { 0.8, 0, 0.8 },
      { 1, 0.2, 0.8 },
      { 1, 0.2, 0.6 },
      { 1, 0.2, 0.8 },
      { 0.8, 0, 0.8 },
    },
    dotSizes = { 3, 5, 9, 5, 3 },
    dotPositions = {
      { -19, 8 }, { -11, 3 }, { 0, 0 }, { 11, 3 }, { 19, 8 },
    },
    -- Cercles secondaires (runes DK, combo points, etc.)
    secondaryDotsRotation = 90,  -- angle central en degres (90 = au dessus)
    secondaryDotsSpread = 24,    -- ecartement en degres entre chaque dot
    secondaryDotsSize = 0.16,    -- taille relative au cercle principal
    secondaryDotsRadius = 0.62,  -- distance relative au cercle principal
    secondaryDotsReversed = false, -- ordre inversé (gauche→droite)
    -- Glow de fond (Circle_Smooth2, derriere le bg, couleur de spec via Colors.Get("glow"))
    glowEnabled = true,
    glowSize    = 1.0,    -- multiplicateur de taille par rapport a bgLarge (1.0 = meme taille)
    glowOpacity = 0.85,   -- opacite (0 = invisible, 1 = opaque)
    -- Arc circulaire (circle_piecrop) + overlay masque centre
    arcSizeRatio = 1.0,  -- taille de l'arc par rapport a cfg.size
    overlayRatio = 0.75, -- taille de l'overlay par rapport a l'arc (0.0 - 0.99)
    -- Rendu radial natif : angle de depart (degres, horaire) et sens inverse de chaque arc
    arcStartAngle = 220,   -- arc d'environ 280 deg, ouverture centree en bas
    arcEndAngle   = 140,
    arcReverse = false,
    arcThickness = 0.32,   -- epaisseur de l'anneau (fraction du diametre de l'arc)
    arcGeomV2 = false,     -- false = ancien profil : migre au chargement (cf. EnsureArcSettings)
    -- Arc secondaire de stagger (Moine Brasseur)
    staggerArcStartAngle = 220,
    staggerArcEndAngle   = 140,
    staggerArcReverse    = false,
    staggerArcRatio     = 0.72,  -- taille relative a arcPx (doit tenir dans le trou de l'overlay)
    staggerOverlayRatio = 0.76,  -- overlay interne du cercle de stagger
    staggerShowPercent  = false, -- afficher le % de stagger sous le texte de ressource
    -- Arc de durée dans le cercle central (spés tank)
    consecrationArcEnabled = true,  -- Pala Prot (specID 66) : Consécration
    ignorePainArcEnabled   = true,  -- Guerrier Prot (specID 73) : Dur au mal
    dndArcEnabled          = true,  -- DK Sang (specID 250) : sort 188290
    manaTeaArcEnabled      = true,  -- Moine Mistweaver (specID 270) : Thé de Mana
    -- Devourer (specID 1480) : opt-in, feature neuve pas encore confirmee en jeu
    devourerArcEnabled     = false,
    -- Evoker Augmentation (specID 1473) : idem, opt-in par defaut
    ebonyPowerArcEnabled   = false,
    durationArcRatio        = 0.72, -- taille de l'arc de durée (identique au stagger par défaut)
    durationArcOverlayRatio = 0.76, -- épaisseur (overlay intérieur)
    durationArcStartAngle = 220,
    durationArcEndAngle   = 140,
    durationArcReverse    = false,
    durationArcColorR = nil,  -- nil = couleur par défaut du spec
    durationArcColorG = nil,
    durationArcColorB = nil,
    -- Contenu de l'arc de durée pour Guerrier Prot (specID 73) : false (défaut) =
    -- décompte le temps restant ; true = rempli selon le nombre de stacks de
    -- Dur au Mal (approximation de l'absorption restante, cf. CenterArc.lua)
    ignorePainArcAbsorb = false,
    ironfurArcEnabled   = true,   -- Druide Gardien (specID 104) : Fer-poil (192081)
    -- Remplit l'arc selon les stacks de Fer-poil (5 = plein) au lieu de la duree.
    ironfurArcStacks    = false,

    -- Barre de duree de la ressource secondaire (Guerrier Prot 73 -> Dur au mal,
    -- DK Sang 250 -> Mort et decrepitude) : deux moities miroir qui se contractent vers
    -- le centre. Cles lisibles par spec via ns.GetSecResCfg (secRes_<specID>_<cle>).
    -- Couleur non definie ici : nil = reprend la couleur du sort envoyee par CenterArc.
    secResDurBarEnabled = false,
    secResDurBarWidth   = 60,     -- largeur TOTALE (les deux moities reunies)
    secResDurBarHeight  = 3,
    secResDurBarAnchor  = "BOTTOM",  -- "BOTTOM" = sous le texte, "TOP" = au-dessus
    secResDurBarOffX    = 0,
    secResDurBarOffY    = -2,
    -- Texte de ressource secondaire (Bone Shield, Soul Fragments, Dévoreur…)
    secResTextSize    = 11,  -- taille police
    secResTextOffsetX =  0,  -- décalage horizontal par rapport au texte de ressource
    secResTextOffsetY = -2,  -- décalage vertical (négatif = vers le bas)
    secResFont = "Fonts\\2002.TTF",
    secResDecoStyle   = "dash", -- cf. ns.SEC_RES_DECO_STYLES dans ResourceCircle.lua
    secResDecoSpacing = 4,      -- espace (px) entre le texte et chaque déco
    secResDecoFont    = nil,    -- nil = reprend secResFont
    -- Abrège les grands nombres de la ressource secondaire (ex: absorb Dur au Mal :
    -- 12345 -> "12.3k") via AbbreviateNumbers. false = nombre brut.
    secResAbsorbAbbreviate = false,
    -- Druide en forme de felin / d'ours : mana en texte secondaire (nil = active)
    druidFormMana = true,
    shamanShieldStacks = true,   -- Forever : charges du Bouclier de foudre / d'eau en texte secondaire
    -- Globes de Puissance Sacrée en spé Protection / Vindicte
    holyPowerAllSpecs = false,
    -- Globes d'Essence en spé Dévastation / Augmentation
    essenceAllSpecs = false,
    -- Mode de visibilite : "always" | "target" | "combat" (default)
    visibilityMode = "combat",
  },

  -- Cercle de vie
  healthCircle = {
    locked = false,   -- verrou du glisser-deposer (cf. SetDraggable)
    enabled = true,
    size = 40,
    -- Cache sombre sous le texte, en pixels. Par defaut la meme proportion que le
    -- cercle central (35 px pour un diametre de 80).
    textBackdropSize = 18,
    bgSize = 44,
    arcSize = 32,
    arcOffsetX = 13,
    arcOffsetY = 2,
    fontSize = 9,
    font = "Fonts\\2002.TTF",
    x = 200,
    y = 100,
    anchor = "BOTTOMLEFT_OFFSET",  -- spécial : calculé depuis BOTTOMLEFT + offset %
    anchorPctX = 0.22,
    anchorPctY = 0.28,
    barColor = { 0.2, 0.9, 0.2, 1 },
    textColor = { 0.3, 0.9, 0.3, 1 },
    dotColors = {
      { 0.1, 0.5, 0.1 },
      { 0.2, 0.7, 0.2 },
      { 0.3, 0.9, 0.3 },
      { 0.2, 0.7, 0.2 },
      { 0.1, 0.5, 0.1 },
    },
    dotSizes = { 0.4, 3, 7, 3, 0.4 },
    dotPositions = {
      { -9, 1 }, { -5, 1 }, { 0, 0 }, { 5, 1 }, { 9, 1 },
    },
    hideDelay = 2.5,  -- secondes sans changement de vie avant de considérer full
    -- Soins previsionnels : second arc rempli a (vie + soins), sous celui de la vie
    showHealPrediction = true,
    healPredColor      = { 0.45, 1, 0.55, 1 },
    -- Arc circulaire (circle_piecrop) + overlay masque centre
    arcSizeRatio = 1.0,  -- taille de l'arc par rapport a cfg.size
    overlayRatio = 0.75, -- ancien reglage (taille du trou) : migre vers arcThickness, cf. EnsureArcSettings
    -- Arc radial natif : angles, remplissage, epaisseur de l'anneau
    arcStartAngle = 220,
    arcEndAngle   = 140,
    arcFillMode = "vertical",   -- "vertical" | "cw" | "ccw" | "mirror_out" | "mirror_in"
    arcFillInverted = false,    -- remplissage inverse (horaire <-> antihoraire, miroir sortant <-> entrant)
    arcThickness = 0.25,
    arcGeomV2 = false,
    -- Mode de visibilite : "always" | "important" (default)
    visibilityMode = "important",
    -- Zone de clic securisee posee sur le cercle : clic gauche pour se cibler, clic droit
    -- pour le menu d'unite, comme sur une barre de vie (cf. HealthCircle.ApplyClickable).
    clickable = false,
    -- Pouls battement de coeur OOC
    heartbeatPulse = true,
  },

  -- Cercle de ressource hors combat (meme logique que resourceCircle, visible seulement hors combat)
  outOfCombatResourceCircle = {
    locked = false,   -- verrou du glisser-deposer (cf. SetDraggable)
    enabled = true,
    size = 40,
    fontSize = 9,
    font = "Fonts\\2002.TTF",
    -- Position : meme systeme que healthCircle (pct depuis BOTTOMLEFT + offset pixel)
    -- Par defaut : directement au-dessus du cercle de vie (meme ancre %, decalage Y = rayon HC + rayon OCRC + gap)
    anchorPctX = 0.22,
    anchorPctY = 0.28,
    x = 0,
    y = 44,   -- 44px vers le haut : rayon HC(20) + rayon OCRC(20) + ecart(4)
    -- Cercles secondaires (combo points, etc. — pas de runes DK)
    secondaryDotsRotation = 90,
    secondaryDotsSpread   = 24,
    secondaryDotsSize     = 0.16,
    secondaryDotsRadius   = 0.62,
    secondaryDotsReversed = false, -- ordre inversé (gauche→droite)
    -- Arc circulaire (circle_piecrop) + overlay masque centre
    arcSizeRatio = 1.0,  -- taille de l'arc par rapport a cfg.size (0.5 - 1.0)
    overlayRatio = 0.75, -- taille de l'overlay par rapport a l'arc (0.0 - 0.99)
    -- Arc radial natif (comme resourceCircle) : angles, sens, epaisseur (migree depuis overlayRatio, cf. EnsureArcSettings)
    arcStartAngle = 220,
    arcEndAngle   = 140,
    arcFillMode = "cw",   -- "cw" | "ccw" | "mirror_out" | "mirror_in" | "vertical"
    arcFillInverted = false,   -- remplissage inverse (cf. FILL_INVERSE)
    arcThickness = 0.32,
    arcGeomV2 = false,
    -- Globes de Puissance Sacrée en spé Protection / Vindicte (hors combat)
    holyPowerAllSpecs = false,
    -- Globes d'Essence en spé Dévastation / Augmentation (hors combat)
    essenceAllSpecs = false,
    -- Mode de visibilite : "always" | "important" (default)
    visibilityMode = "important",
    -- Glow de fond
    glowEnabled = true,
    glowSize    = 0.7,   -- plus petit que le RC principal (taille relative a bgLarge)
    glowOpacity = 0.7,
    glowRegenPulse = false,   -- lueur seulement pendant la regen de mana, en pulsation lente
    -- Voyant de regen : petit point + lueur, allume pendant la regen de mana
    regenLamp = false,
    regenLampSize = 5,
    regenLampGlowSize = 20,
    regenLampX = 0, regenLampY = -9,   -- sous le texte
    regenLampColor = { 0.6, 0.85, 1, 1 },
    regenLampThemed = false,           -- Couleurs Thematiques : point = "Decoration A", lueur = "Lueur"
    regenLampPulse = false,            -- la lueur du voyant respire
  },

  -- Cercle de vie du familier (hors combat, quand le familier est blesse) : cf. Modules/PetHealthCircle.lua
  petHealthCircle = {
    locked = false,
    enabled = true,
    size = 34,
    fontSize = 9,
    font = ns.FONT_FALLBACK,
    -- Par defaut : a gauche du cercle de vie, symetrique du cercle de ressource du profil de reference
    anchorPctX = 0.296,
    anchorPctY = 0.291,
    x = 0,
    y = 0,
    barColor = { 0.2, 0.9, 0.2, 1 },   -- repli si les Couleurs Thematiques sont absentes
    arcSizeRatio = 1.0,
    arcStartAngle = 220,
    arcEndAngle   = 140,
    arcFillMode = "vertical",   -- "vertical" | "cw" | "ccw" | "mirror_out" | "mirror_in"
    arcFillInverted = false,
    arcThickness = 0.25,
    hideDelay = 2.5,            -- repli si la vie est illisible : secondes sans changement avant de la considerer pleine
    -- Mode de visibilite : "always" | "important" (default)
    visibilityMode = "important",
  },

  -- Barre d'experience (visible lors d'un gain XP ou au survol du coin bas-gauche)
  xpBar = {
    enabled = true,
    -- Garde la barre affichee en permanence. Les informations detaillees (total, tooltip) restent
    -- reservees au survol : c'est la barre qui devient permanente, pas tout son contenu.
    alwaysVisible  = false,
    nextLevelPreview = true,   -- survol du niveau : apercu de ce que debloque le prochain niveau
    nlScale = 1,               -- taille globale de l'apercu du prochain niveau
    questsAlwaysShown = false, -- quetes a rendre affichees des le survol, sans Alt
    barPosition = "bottom",    -- "bottom" | "top" | "left" | "right" (cotes : barre verticale)
    fillReverse = false,       -- sens inverse : droite -> gauche (haut -> bas sur les cotes) ; badge dans le coin oppose
    levelTextSize = 19,        -- taille du texte de niveau (le badge suit)
    infoTextSize  = 12,        -- taille des infos (infobulle total / repos, total central ; leur fond suit)
    restedColor = { 0.40, 0.80, 1.00, 1 },     -- segment XP reposee sur la barre
    restedAlpha = 0.55,                        -- opacite du segment (independante de la couleur)
    restedUseThemeColors = false,              -- vrai : couleur "Texte de Puissance" de la spe
    -- Toast de montee de niveau (Modules/LevelUpToast.lua)
    toastEnabled = true, toastWaitCombat = true, toastDuration = 6, toastScale = 1, toastTitleScale = 1,
    toastFontScale = 1, toastBgScale = 1, toastBgAlpha = 0.85, toastTitleColor = { 1, 0.82, 0.10, 1 },
    toastX = 0, toastY = 220,
    toastTitleFont = "Fonts\\2002.TTF", toastStatsFont = "Fonts\\2002.TTF", toastSpellFont = "Fonts\\2002.TTF",
    repEnabled     = true,        -- affiche la réputation au niveau max
    companionXP    = true,         -- affiche l'XP du compagnon de gouffre si en gouffre
    repDisplayMode = "tracked",   -- "tracked" | "lastGained"
    restIndicator  = true,        -- affiche l'animation de zone de repos (modèle 3D)
    restX          = 20,           -- offset X depuis BOTTOMLEFT de l'écran
    restY          = 20,           -- offset Y depuis BOTTOMLEFT de l'écran
    restScale      = 1.0,          -- échelle du modèle
    -- Badge de niveau (grunge bg) - modifiable via Mode Edition
    levelBg = { x = -20, y = -6.5, w = 87, h = 54, rot = 175 },
    -- Tooltip infos XP (grunge bg)
    tooltipFrame = {
      x = 43.4, y = 23.9, w = 175, h = 28,
      bgRot = 14, bgW = 244, bgH = 97, bgOffX = -100, bgOffY = 37,
    },
    fontLevel = "Fonts\\2002.TTF",
    levelOutlineStyle = "OUTLINE",
    -- Textes d'info de la barre d'XP : tooltip (XP restante / repos) + XP centrale
    fontInfo  = "Fonts\\2002.TTF",
  },

  -- Fiche de personnage enrichie : agrandissement + fond derriere le modele,
  -- recoloration ilvl/enchant + gemmes/durabilite/alertes, indicateur de transmog.
  characterArmory = {
    enabled = true,

    -- zoneWidth = delta ajoute entre les 2 colonnes d'equipement (translate, pas resize)
    layoutEnabled = true,
    zoneWidth   = 0,    -- ecart AJOUTE entre les 2 colonnes d'equipement (0 = disposition Blizzard par defaut)
    -- 444 = hauteur "expanded" native Blizzard, slider resserre autour de cette valeur
    frameHeight = 444,
    modelScale  = 1.0,
    hideCorners = true, -- masque les coins de fond par defaut de Blizzard

    showWarning = true, -- SLE : toggle unique "Affiche l'icone d'avertissement"

    -- Niveau d'objet
    ilvl = {
      colorType = "QUALITY", -- "NONE" | "QUALITY" | "GRADIENT" (vs ilvl moyen equipe)
      xOffset = 0, yOffset = 0,
      font = nil, fontSize = 12, fontStyle = "OUTLINE", -- font nil = ns.Media.fontGui
    },

    -- Niveau d'objet GLOBAL (texte agrege natif Blizzard, distinct du ilvl par objet ci-dessus)
    globalIlvl = {
      enabled = false,
      font = nil, fontSize = 14, fontStyle = "OUTLINE", -- font/fontStyle nil = valeurs natives Blizzard
      color = nil, -- nil = couleur native Blizzard
      useSpecColor = false, -- force Couleurs > Cercle de Puissance a la place de "color"
    },

    -- Chaine d'enchantement
    enchant = {
      showReal = true, -- texte "reel" (avec icone de qualite crafting) via scan tooltip, au lieu du texte court de Blizzard
      iconOnly = false, -- si showReal : masque le nom de l'enchant, garde uniquement l'icone de qualite
      font = nil, fontSize = 12, fontStyle = "OUTLINE",
      xOffset = 0, yOffset = 0,
    },

    -- Base de gemme
    gem = {
      size = 14, xOffset = 0, yOffset = 0,
      showTooltips = true, -- pas de toggle chez SLE (tooltip toujours actif) ; garde d'AishCore
    },

    -- Transmogrification
    transmog = {
      enableArrow = true,  -- icone cliquable sur le slot
      enableGlow  = true,
      glowStyleIdx = 2,    -- index dans ns.GLOW_DEFS (1 = "Aucun" = pas de glow)
      glowOffset  = 1,
      glowColor   = { 1, 0.82, 0, 0.8 },
      iconSize    = 14,
    },

    -- Degrade : quad teinte derriere l'icone, distinct de la couleur du texte ilvl
    gradient = {
      enable = true,
      color = { 0.41, 0.83, 1 },
      quality = false,          -- true = couleur de rarete de l'objet au lieu de `color`
      setArmor = false, setArmorColor = { 0, 1, 0 },
      warningColor    = { 1, 0.2, 0.2 }, -- teinte du quad quand une alerte est active sur le slot
      warningBarColor = { 1, 0.2, 0.2 }, -- couleur de la barre d'alerte elle-meme
    },

    -- Durabilite
    durability = {
      display = "Always", -- "Always" | "DamagedOnly" | "Hide"
      font = nil, fontSize = 10, fontStyle = "OUTLINE",
      xOffset = 0, yOffset = 0,
      warnPct = 30, -- en dessous de ce %, le texte de durabilite passe en rouge
    },

    -- Fond (derriere le modele 3D)
    background = {
      selectedBG = "Space", -- HIDE | CUSTOM | CLASS | Arena-bliz | Space | TheEmpire | Castle | Alliance-text | Horde-text
      customTexture = "",
    },
  },

  -- Effets 3D de spells (Animations)
  spellEffects = {
    -- Eclairage des modeles 3D : none | off | flat | soft. Absent = defaut du client
    -- (Retail : none, Forever : off), cf. Modules/SpellEffects.lua.
    enabled = true,
    -- Décorations "Orbes" (globes autour du cercle de ressource selon l'état
    -- de la ressource de classe : combo points, runes, essence...) : flag
    -- indépendant de `enabled` ci-dessus (qui couvre aussi les animations
    -- d'impact de sort) pour permettre de couper l'un sans l'autre depuis la
    -- page "Modules". Lu par GetValidOrbKeys() dans SpellEffects.lua.
    orbsEnabled = true,
    -- Un interrupteur par type d'animation (page "Modules", section Animations 3D), sous `enabled`
    oocEnabled          = true,  -- cercle de vie hors combat (oocCombos)
    spellsEnabled       = true,  -- sorts (combos)
    aurasEnabled        = true,  -- auras (auraCombos)
    missingBuffsEnabled = true,  -- buffs manquants (missingBuffsCombos)
    logosEnabled        = true,  -- logos (logoCombos)
    modelSize = 200,
    -- Ancien format compat (sera ignoré si combos existe)
    spells = {},  -- vide par défaut ; les anciens IDs (8004, 17364) ont été retirés
    -- Nouveau format : combos sort → liste d'animations
    -- combos[spellID] = {
    --   { modelID=123, duration=0.8, z=0, x=0, y=0, rotation=0,
    --     scale=1, alpha=1, delay=0, anchorX=0, anchorY=0, strata="BACKGROUND" },
    --   ...
    -- }
    combos = {},
    orbCombos = {},
    oocCombos = {},
    -- Animations jouees derriere les deux logos (en-tete du panneau + mode AFK) :
    -- meme schema de cles que oocCombos (global_CLASSE et spec_CLASSE_N)
    logoCombos = {},
    -- Cercle Bien Nourri : wellFedCombos.eating (pendant le repas) / wellFedCombos.fed (buff obtenu)
    wellFedEnabled = true,
    wellFedCombos = {},
    -- Camping HUD : campfireCombos.shown (HUD affiche) / .sitting (minute assise) / .buffs (resume des bonus)
    campfireEnabled = true,
    campfireCombos = {},
  },

  -- Cercle Bien Nourri (hors combat) : se vide pendant qu'on mange, change de couleur a l'obtention du buff
  -- Buffs de deplacement (Modules/MovementBuffs.lua) : rond central + 2 barres en miroir par buff actif
  -- Integration Horizon Suite (Modules/HorizonSuiteTweak.lua) : decalage vertical du panneau des quetes
  horizonSuite = {
    enabled = false,
    offsetY = 20,                  -- px, + = vers le haut
  },
  -- Campement (Modules/Campfire.lua, Forever) : HUD pres d'un feu de camp, bonus du camp pendant la minute assise
  campfire = {
    enabled = true,
    locked = false,
    size = 70,
    anchorPctX = 0.5, anchorPctY = 0.62,
    -- Minuteur (police : Montserrat du HUD si non choisie, repli 2002) ; tailles en % de la taille calculee
    timerSize = 100, timerColor = { 0.95, 0.89, 0.78, 1 }, timerX = 0, timerY = 0,
    timerOutline = "OUTLINE", buffOutline = "OUTLINE", tipOutline = "NONE",   -- "NONE" | "OUTLINE" | "THICKOUTLINE" | "SLUG"
    timerOutline = "OUTLINE", buffOutline = "OUTLINE", tipOutline = "NONE",   -- "NONE" | "OUTLINE" | "THICKOUTLINE" | "SLUG"
    -- Bonus : orbes (taille en %) ; popup = resume des gains apres la minute (police, taille, couleur, decalage)
    buffSize = 100, buffFont = "Fonts\\2002.TTF", buffFontSize = 17, buffColor = { 16 / 255, 217 / 255, 149 / 255, 1 },
    sumX = 0, sumY = 0,
    -- Infobulle d'une orbe
    tipFont = "Fonts\\2002.TTF", tipFontSize = 13, tipNameColor = { 0.74, 0.48, 0.27, 1 },
    tipStatColor = { 1, 0.83, 0.42, 1 }, tipOffset = 8,
    itemSize = 100,      -- cases d'objets de camp (%)
    itemWidth = 100, itemHeight = 100,   -- cases d'objets : largeur, hauteur (% de la taille de base)
    itemGap = 4, itemBorder = 1, itemBorderColor = { 0, 0, 0, 0.9 },   -- ecart entre les cases, contour (px, couleur)
    itemCountPoint = "BOTTOMRIGHT", itemCountX = -1, itemCountY = 2,   -- position du nombre d'objets dans la case
    itemCountFont = "Fonts\\2002.TTF", itemCountSize = 10, itemCountOutline = "OUTLINE", itemCountColor = { 1, 1, 1, 1 },   -- stacks
    -- Recharge des objets : minuteur (compte a rebours) et icone desaturee
    itemCdTimer = false, itemCdDesat = false,
    itemCdFont = ns.FONT_FALLBACK, itemCdSize = 12, itemCdOutline = "OUTLINE", itemCdColor = { 1, 1, 1, 1 },
    itemCdX = 0, itemCdY = 0,
    -- Barre de la minute assise (contour du losange)
    barSize = 100, barColor = { 1, 0.55, 0.15, 1 }, barSpark = "default", barTexture = "flat",
    barSparkSize = 100, barSparkColor = { 1, 1, 1, 1 }, barSparkAnim = true,   -- etincelle : animation "braise"
    barAnim = false,   -- barre : opacite qui ondule (75 a 100 %)
    -- Sac de couchage : barre de la minute (couleur), stacks de Bien repose dans la pointe du bas ("max" = "2/3",
    -- "count" = "2") ; police : Montserrat du HUD si non choisie ; taille en % de la taille calculee
    sleepBarColor = { 0.3, 0.85, 0.35, 1 }, sleepStackFormat = "max",
    sleepStackSize = 100, sleepStackColor = { 0.95, 0.89, 0.78, 1 }, sleepStackX = 0, sleepStackY = 0,
    sleepStackOutline = "OUTLINE",
  },
  -- Peche (Modules/Fishing.lua, Forever) : icone de l'appat de la canne, bouton de reequipement des armes
  fishing = {
    lureEnabled = true, lureLocked = false, lureX = 0, lureY = -150, lureSize = 30,
    lureRingColor = { 1, 0.55, 0.15, 0.9 }, lureFloat = true, lureGrow = 60,
    lureTimerFont = ns.FONT_FALLBACK, lureTimerSize = 11, lureTimerColor = { 1, 1, 1, 1 }, lureTimerOutline = "OUTLINE",
    lureTimerX = 0, lureTimerY = -2,
    -- Infobulle (appat et bouton) : facon orbe du Camping HUD ; direction "TOP" | "BOTTOM" | "LEFT" | "RIGHT"
    tipFont = ns.FONT_FALLBACK, tipFontSize = 13, tipOutline = "NONE", tipNameColor = { 0.74, 0.48, 0.27, 1 },
    tipStatColor = { 1, 0.83, 0.42, 1 }, tipOffset = 8, tipDir = "TOP",
    swapEnabled = true, swapLocked = false, swapX = 0, swapY = -210, swapSize = 36,
    swapRingColor = { 1, 0.82, 0.3, 0.9 }, swapFloat = false, swapGrow = 20,
    swapAlpha = 0.6, swapHoverAlpha = 1, swapDelay = 3,
    -- Canne lancee : ambiance et musique a duckLevel % de leur volume, remontee en fondu (duckFade s) a l'arret
    duckEnabled = false, duckLevel = 30, duckFade = 4,
    -- Canne lancee : son actif jeu en arriere-plan (CVar rendue a l'arret)
    bgSoundEnabled = false,
    -- Raccourci lancer / relever : touche au format des liaisons ("F", "SHIFT-BUTTON4"...), nil = aucune
    castKeyEnabled = false,
  },
  movementBuffs = {
    enabled = true,
    locked = false,
    anchorPctX = 0.5, anchorPctY = 0.30,
    dotSize = 5,
    gap = 6,                       -- ecart rond / barres
    barWidth = 70,
    barHeight = 3,
    rowSpacing = 8,                -- ecart entre deux rangees (plusieurs buffs)
    dotColor = { 1, 1, 1, 1 },
    barColor = { 1, 0.82, 0.2, 1 },
    useSpecColor = false,
    specColorKey = "powercircle",
    visibilityMode = "always",     -- "always" | "combat" | "ooc"
    -- Texte des stacks, ancre sur la rangee (a l'exterieur des barres)
    stackFont = "Fonts\\2002.TTF", stackSize = 12, stackOutline = "OUTLINE", stackColor = { 1, 1, 1, 1 },
    stackAnchor = "RIGHT", stackJustify = "LEFT", stackX = 4, stackY = 0,
  },
  wellFedCircle = {
    enabled = true,
    locked = false,
    size = 28,
    arcSizeRatio = 1.0,
    arcThickness = 1.0,   -- 1 = disque plein
    arcStartAngle = 0,
    arcEndAngle = 359,
    arcFillMode = "cw",
    arcFillInverted = false,
    anchorPctX = 0.22,
    anchorPctY = 0.20,
    x = 0,
    y = 0,
    statsShort = false,                   -- noms de stats raccourcis (Poly, Mast, AP...)
    eatingColor = { 0.88, 0.76, 0.52, 1 },
    fedColor    = { 0.20, 0.90, 0.35, 1 },
    showWithoutBuff = false,   -- afficher le cercle meme pour une nourriture qui ne donne pas de buff
    showFoodIcon = false,   -- icone de la nourriture au centre du cercle (circulaire)
    foodIconScale = 0.6,    -- taille de cette icone, relative au cercle
    showStats = true,       -- stats du buff (+59 Polyvalence...) lues dans le tooltip, a droite de l'icone
    statsSize = 11,
    statsOutline = "OUTLINE",
    statsFont = "Fonts\\2002.TTF",
    statsColor = { 1, 1, 1, 1 },
    showPlus = true,
    plusFont = "Fonts\\2002.TTF",
    plusSize = 22,
    plusIconSize = 22,        -- taille de l'icone du buff (migree depuis plusSize, cf. plusIconV2)
    plusIconV2 = false,
    plusOutline = "OUTLINE",   -- "NONE" | "OUTLINE" | "THICKOUTLINE"
    plusX = 0,
    plusY = 0,
    plusDuration = 4,
  },

  -- Assistant de rotation : icone du sort highlighte, miroir du highlight Blizzard
  rotationHelper = {
    enabled = true,
    iconSize = 40,
    anchor = "TOP",
    x = 0,
    y = -220,
    -- Glow : meme systeme que priorityBar (LOOP_GLOW_TYPES). 2="Pulse" (texture fixe,
    -- toujours presente) car les types flipbook atlas ne sont pas garantis sur tous les clients.
    loopGlowIndex = 2,
    glowColor = { 1, 0.85, 0, 0.8 },
    glowSize = 4,
    useSpecGlowColor = false,  -- si true, utilise la couleur Glow du module Couleurs (spec active)
    -- Raccourci clavier du sort affiche (repere sur les barres d'action, cf. ns.GetKeybindForSpell)
    showKeybind = false,
    keybindFont = "Fonts\\2002.TTF",
    keybindFontSize = 12,
    keybindPosition = "TOP",
    keybindOffsetX = 0,
    keybindOffsetY = 6,
    keybindColor = { 1, 1, 1, 1 },
    -- Visibilite : memes reglages que priorityBar
    visibilityMode = "combat",
    alwaysInInstance = false,
    ignoreWhileResting = false,  -- zone de repos : meme logique que MissingBuffs.lua, opt-in
  },

  -- Priority Bar : 4 icones fixes (2 gauche + 2 droite du cercle de ressource)
  priorityBar = {
    enabled = true,
    ignoreAssistedHighlight = false, -- ignore le sort suggere par l'Assistant de rotation Blizzard
    iconSize = 34,
    iconSpacing = 6,       -- espace entre les 2 icones d'un meme cote
    sideOffset = 170,      -- distance du bord externe de chaque cote depuis le centre de l'ecran
    _sideOffsetV2 = true,  -- marqueur : sideOffset utilise le format V2 (ancre bord externe)
    verticalOffset = 0,    -- decalage vertical global
    -- Cooldown swipe
    showCooldownSwipe = true,
    -- Bordure
    showBorder = true,
    borderStyle = "solid",     -- "solid", "glow", "shadow"
    borderSize = 2,
    borderColor = { 0.15, 0.15, 0.15, 0.9 },
    -- Charges
    showCharges = true,
    chargePosition = "BOTTOMRIGHT",
    chargeOffsetX  = 0,
    chargeOffsetY  = 0,
    chargeFont     = "Fonts\\2002.TTF",
    chargeFontSize = 12,
    chargeColor = { 1, 1, 1, 1 },
    -- Raccourci clavier du sort affiche (repere sur les barres d'action, cf. ns.GetKeybindForSpell)
    showKeybind = false,
    keybindFont = "Fonts\\2002.TTF",
    keybindFontSize = 12,
    keybindPosition = "TOP",
    keybindOffsetX = 0,
    keybindOffsetY = 6,
    keybindColor = { 1, 1, 1, 1 },
    -- Texte de cooldown
    showCooldownText = false,
    cooldownFont     = "Fonts\\2002.TTF",
    cooldownFontSize = 14,
    cooldownTextColor = { 1, 1, 1, 1 },
    -- Desaturation
    desaturateOnCooldown = true,
    -- Teinte hors de portee (meme principe que les viewers CDM Blizzard)
    outOfRangeTint = false,
    outOfRangeColor = { 0.9, 0.25, 0.25, 1 },
    outOfRangeUseTheme = false,
    -- Masquer les sorts non appris
    hideUnlearned = true,
    -- Glow
    glowType = "pulse",        -- LEGACY (migration) — ignored if loopGlowIndex is set
    loopGlowIndex = 2,        -- index dans LOOP_GLOW_TYPES (1 = Aucun, 2 = Pulse)
    _loopGlowTypeMigrated = true,  -- flag migration: "Aucun" inséré en index 1 (shift +1)
    procStartIndex = 1,       -- index dans PROC_START_TYPES (1 = Aucun)
    glowColor = { 1, 0.85, 0, 0.8 },
    glowSize = 4,
    useSpecGlowColor = false,  -- si true, utilise la couleur Glow du module Couleurs (spec active)
    -- Surbrillance (Procs) : miroir des surbrillances de proc Blizzard des barres d'action
    procGlowEnabled = false,
    procGlowRoleOnly = false,  -- true : seulement en spe Soigneur / Tank
    procGlowLoopIndex = 2,     -- index dans LOOP_GLOW_TYPES (1 = Aucun, 2 = Pulse)
    procGlowStartIndex = 1,    -- index dans PROC_START_TYPES (1 = Aucun)
    procGlowColor = { 0.3, 0.7, 1, 0.85 },
    procGlowSize = 4,
    procGlowUseSpecColor = false,
    spellColors = {},          -- [spellID] = {r, g, b, a} : couleur de glow individuelle par sort
    -- Mode de visibilite : "always" | "target" | "combat" (default)
    visibilityMode = "combat",
    -- Slots par specialisation (specID → N slots selon le layout)
    slotsBySpec = {},
    -- Layout par specialisation (specID → layout ID string, e.g. "2x2")
    layoutBySpec = {},
    -- Tooltip au survol des icones de buff/debuff (module Auras) : par defaut
    -- toujours visible. Si true, en combat le tooltip n'apparait que tant
    -- qu'ALT est maintenu (evite de saturer l'ecran de tooltips en plein
    -- combat) ; hors combat, il reste toujours visible au survol.
    tooltipAltCombatOnly = false,
    -- Surcharge de verticalOffset en spe tank (la barre de vie y est souvent plus
    -- haute, cf. unitBars.useTankHeight). nil = pas de surcharge.
    verticalOffsetTank = nil,
  },

  -- Cooldown Manager Essentiels / Utilitaires : personnalisation des viewers natifs Blizzard
  -- (meme forme pour cdmEssential / cdmUtility, valeurs independantes)
  cdmEssential = {
    enabled = false,  -- opt-in : evite un changement de comportement surprise a l'install
    -- Layout / grille
    growUp = true, growRight = false,
    gridLayoutType = 3,      -- 1=centre / 2=standard / 3=standard (garde l'espace vide)
    hideWhenInactive = 1,    -- 1=jamais masquer / 2=sauf aura / 3=sauf CD/aura/charges
    strideOverride = 0,      -- 0=stride natif Blizzard / N=force N icones par ligne (evite le retour a la ligne)
    useItemSize = false, itemSize = 40,
    -- Espacement entre les icônes ; désactivé = valeur du Mode Édition de Blizzard
    useIconSpacing = false, iconSpacing = 4,
    -- Position liee a la barre de vie du joueur (UnitBars) : suit sa largeur/position au lieu de la position Edit Mode.
    -- linkSide = cote de la barre ("RIGHT"/"LEFT"/"TOP"/"BOTTOM"), linkGap = ecart depuis ce bord, linkOffset = decalage perpendiculaire
    linkToPlayerBar = false, linkSide = "RIGHT", linkGap = 4, linkOffset = 0,
    -- Couleurs par etat (icone)
    useNormalColor = false, normalColor = { 1, 1, 1, 1 },             normalDesaturate = false,
    useCdColor     = false, cdColor     = { 0.6, 0.6, 0.6, 1 },       cdDesaturate     = true,
    useGcdColor    = false, gcdColor    = { 0.8, 0.8, 0.8, 1 },       gcdDesaturate    = false,
    useOorColor    = false, oorColor    = { 0.64, 0.15, 0.15, 1 },    oorDesaturate    = false,
    useOomColor    = false, oomColor    = { 0.5, 0.5, 1.0, 1 },       oomDesaturate    = false,
    useNouseColor  = false, nouseColor  = { 0.4, 0.4, 0.4, 1 },       nouseDesaturate  = true,
    useAuraColor   = false, auraColor   = { 0.3, 0.8, 0.0, 1 },       auraDesaturate   = false,
    -- Bordure / backdrop
    useBackdrop = false, backdropSize = 1, backdropColor = { 0, 0, 0, 1 },
    useBackdropAuraColor = false, backdropAuraColor = { 0.3, 0.8, 0.0, 1 },
    useBackdropPandemicColor = false, backdropPandemicColor = { 0.8, 0.3, 0.0, 1 },
    -- Cooldown swipe
    useCooldownColor = false, cooldownColor = { 0, 0, 0, 0.5 },
    useCooldownAuraColor = false, cooldownAuraColor = { 0, 0, 0, 0.5 },
    reverseSwipe = false, auraReverseSwipe = false,
    removeGCDSwipe = false, auraRemoveSwipe = false,
    -- Pandemie
    removePandemic = false,
    -- Decompte (Cooldown:GetCountdownFontString())
    useCooldownFontColor = false, cooldownFontColor = { 1, 1, 1, 1 },
    cooldownFont = "Fonts\\2002.TTF",
    useCooldownFontSize = false, cooldownFontSize = 17,
    cooldownPoint = "CENTER", cooldownOffsetX = 0, cooldownOffsetY = 0,
    -- Stacks (child.Applications -- compteur de stacks d'aura)
    useStacksColor = false, stacksColor = { 1, 1, 1, 1 },
    stacksFont = "Fonts\\2002.TTF",
    useStacksFontSize = false, stacksFontSize = 16,
    stacksPoint = "BOTTOMRIGHT", stacksOffsetX = 0, stacksOffsetY = 0,
    -- Charges (child.ChargeCount -- compteur de charges de sort)
    useChargesColor = false, chargesColor = { 1, 1, 1, 1 },
    chargesFont = "Fonts\\2002.TTF",
    useChargesFontSize = false, chargesFontSize = 16,
    chargesPoint = "BOTTOMRIGHT", chargesOffsetX = 0, chargesOffsetY = 0,
    showCountdownNumbersForCharges = true,
    -- Masque d'icone (1..5, atlas Blizzard uniquement)
    iconMaskIndex = 1,
    -- Fondu (fading) : opacite selon combat / cible / incantation / survol
    useFading = false, fadeAlpha = 0.35,
    fadeInCombat = false, fadeOnTarget = false, fadeOnCasting = false, fadeOnHover = true,
  },
  -- Gestionnaire de temps de recharge (Modules/CDMLayout.lua) : rangement du Cooldown Manager par spé
  -- specs[specID] = { cats = { [cooldownID] = 1 Essentiel | 2 Utilitaire }, order = { cooldownID... } }
  cdmLayout = {
    enabled = true,
    specs = {},
  },

  cdmUtility = {
    enabled = false,
    growUp = true, growRight = false,
    gridLayoutType = 3,
    hideWhenInactive = 1,
    strideOverride = 0,
    useItemSize = false, itemSize = 40,
    -- Espacement entre les icônes ; désactivé = valeur du Mode Édition de Blizzard
    useIconSpacing = false, iconSpacing = 4,
    useNormalColor = false, normalColor = { 1, 1, 1, 1 },             normalDesaturate = false,
    useCdColor     = false, cdColor     = { 0.6, 0.6, 0.6, 1 },       cdDesaturate     = true,
    useGcdColor    = false, gcdColor    = { 0.8, 0.8, 0.8, 1 },       gcdDesaturate    = false,
    useOorColor    = false, oorColor    = { 0.64, 0.15, 0.15, 1 },    oorDesaturate    = false,
    useOomColor    = false, oomColor    = { 0.5, 0.5, 1.0, 1 },       oomDesaturate    = false,
    useNouseColor  = false, nouseColor  = { 0.4, 0.4, 0.4, 1 },       nouseDesaturate  = true,
    useAuraColor   = false, auraColor   = { 0.3, 0.8, 0.0, 1 },       auraDesaturate   = false,
    useBackdrop = false, backdropSize = 1, backdropColor = { 0, 0, 0, 1 },
    useBackdropAuraColor = false, backdropAuraColor = { 0.3, 0.8, 0.0, 1 },
    useBackdropPandemicColor = false, backdropPandemicColor = { 0.8, 0.3, 0.0, 1 },
    useCooldownColor = false, cooldownColor = { 0, 0, 0, 0.5 },
    useCooldownAuraColor = false, cooldownAuraColor = { 0, 0, 0, 0.5 },
    reverseSwipe = false, auraReverseSwipe = false,
    removeGCDSwipe = false, auraRemoveSwipe = false,
    removePandemic = false,
    useCooldownFontColor = false, cooldownFontColor = { 1, 1, 1, 1 },
    cooldownFont = "Fonts\\2002.TTF",
    useCooldownFontSize = false, cooldownFontSize = 17,
    cooldownPoint = "CENTER", cooldownOffsetX = 0, cooldownOffsetY = 0,
    useStacksColor = false, stacksColor = { 1, 1, 1, 1 },
    stacksFont = "Fonts\\2002.TTF",
    useStacksFontSize = false, stacksFontSize = 16,
    stacksPoint = "BOTTOMRIGHT", stacksOffsetX = 0, stacksOffsetY = 0,
    useChargesColor = false, chargesColor = { 1, 1, 1, 1 },
    chargesFont = "Fonts\\2002.TTF",
    useChargesFontSize = false, chargesFontSize = 16,
    chargesPoint = "BOTTOMRIGHT", chargesOffsetX = 0, chargesOffsetY = 0,
    showCountdownNumbersForCharges = true,
    iconMaskIndex = 1,
    useFading = false, fadeAlpha = 0.35,
    fadeInCombat = false, fadeOnTarget = false, fadeOnCasting = false, fadeOnHover = true,
  },

  -- Visibilite : opacite de la zone de buffs de l'UI hote, ajustee via SetAlpha (pas de lockdown combat)
  visibility = {
    -- Zone de buffs de l'UI hote : ElvUI (ElvuiPlayerBuffs) ou EllesmereUI
    -- (EllesmereUIPlayerAuraBars_Buffs). Le prefixe `elvui` des cles est historique.
    elvuiBuffsEnabled       = true,
    elvuiBuffsOocAlpha      = 0.2,  -- opacite hors combat
    elvuiBuffsCombatAlpha   = 1.0,  -- opacite en combat
    elvuiBuffsHoverReveal   = true, -- survol = 100% temporairement
    -- Cadres de groupe et de raid (ElvUI, EllesmereUI, Blizzard) attenues hors combat
    groupFramesEnabled      = false,
    groupFramesOocAlpha     = 0.3,
    groupFramesHoverReveal  = true,  -- survol d'un membre = opacite d'origine
  },

  -- Polices forcees sur des textes d'addons tiers (Modules/AddonFonts.lua). Decoche = visuel d'origine.
  addonFonts = {
    platAuraEnabled  = false, platAuraFont  = "Fonts\\2002.TTF", platAuraSize  = 11, platAuraOutline  = "OUTLINE",
    platLevelEnabled = false, platLevelFont = "Fonts\\2002.TTF", platLevelSize = 11, platLevelOutline = "OUTLINE",
    bagItemEnabled   = false, bagItemFont   = "Fonts\\2002.TTF", bagItemSize   = 13, bagItemOutline   = "OUTLINE",
    bagLabelEnabled  = false, bagLabelFont  = "Fonts\\2002.TTF", bagLabelSize  = 12, bagLabelOutline  = "SHADOW",
    bagSectionEnabled = false, bagSectionFont = "Fonts\\2002.TTF", bagSectionSize = 14, bagSectionOutline = "SHADOW",
  },

  -- Barre de cast joueur
  castBar = {
    enabled       = true,
    hideBlizzard  = true,    -- masque la barre d'incantation Blizzard du joueur
    craftTotal    = true,    -- liste de crafts : le timer affiche le temps total de la liste
    locked        = false,
    width         = 260,
    height        = 3,
    x             = 0,
    y             = -120,
    nameSize      = 12,
    nameOffX      = 0,
    nameOffY      = 9,
    nameJustify   = "CENTER",
    timerSize     = 8,
    timerOffX     = 1,
    timerOffY     = 2,
    timerJustify  = "RIGHT",
    colorBySchool = false,
    showIcon      = false,
    iconWidth     = 15,
    iconHeight    = 15,
    iconBorder    = false,
    iconBorderTexture = "solid",   -- cle de ns.BORDER_TEXTURES ou "lsm:<nom>"
    iconBorderSize    = 1,
    iconBorderColor   = { 0, 0, 0, 1 },
    iconAnchor    = "LEFT",   -- "LEFT" | "CENTER" | "RIGHT"
    iconOffX      = 0,
    iconOffY      = 0,
    barColor      = { 0.471, 0.392, 0.271, 1 },
    -- Texture de remplissage : cle de ns.BAR_TEXTURES. Par defaut "Flat (WoW)", native au
    -- client ; les entrees LibSharedMedia s'ajoutent au dropdown quand une media pack
    -- est installee.
    barTexture    = "flat",
    fillDir       = "LTR",                          -- sens de remplissage : "LTR" (gauche -> droite) | "RTL"
    sparkTexture  = "default",                      -- etincelle : "none" | "default" | "line" | "star" | "burst" | "dot"
    sparkSize     = 100,                            -- taille de l'etincelle, en % de sa taille de base
    sparkColor    = { 1, 0.867, 0.710, 1 },
    font          = "Fonts\\2002.TTF",
    nameOutlineStyle = "OUTLINE",
    timerFont     = "Fonts\\2002.TTF",
    timerOutlineStyle = "OUTLINE",
  },

  -- Barre de cast cible
  targetCastBar = {
    enabled       = true,
    locked        = false,
    width         = 260,
    height        = 3,
    x             = 260,
    y             = -120,
    showIcon      = true,
    iconWidth     = 15,
    iconHeight    = 15,
    iconBorder    = false,
    iconBorderTexture = "solid",   -- cle de ns.BORDER_TEXTURES ou "lsm:<nom>"
    iconBorderSize    = 1,
    iconBorderColor   = { 0, 0, 0, 1 },
    iconAnchor    = "LEFT",   -- "LEFT" | "CENTER" | "RIGHT"
    iconOffX      = 0,
    iconOffY      = 0,
    nameSize      = 12,
    nameOffX      = 0,
    nameOffY      = 9,
    nameJustify   = "CENTER",
    timerSize     = 8,
    timerOffX     = 1,
    timerOffY     = 2,
    timerJustify  = "RIGHT",
    -- Texture de remplissage : cle de ns.BAR_TEXTURES. Par defaut "Flat (WoW)", native au
    -- client ; les entrees LibSharedMedia s'ajoutent au dropdown quand une media pack
    -- est installee.
    barTexture    = "flat",
    font          = "Fonts\\2002.TTF",
    nameOutlineStyle = "OUTLINE",
    timerFont     = "Fonts\\2002.TTF",
    timerOutlineStyle = "OUTLINE",
    colorInterruptible    = { 0, 0.78, 0.78, 1 },        -- turquoise
    colorImportant        = { 0.855, 0.239, 1, 1 },       -- #DA3DFF
    colorNotInterruptible = { 0.765, 0.294, 0.290, 1 },   -- #C34B4A
    colorChanneling       = { 0.506, 0.788, 0.243, 1 },   -- #81C93E
    fillDir       = "LTR",
    nameColor     = { 0.792, 0.639, 0.392, 1 },
    timerColor    = { 0.847, 0.627, 0.380, 1 },
    sparkTexture  = "none",                         -- pas d'etincelle par defaut (rendu d'origine)
    sparkSize     = 100,
    sparkColor    = { 1, 0.867, 0.710, 1 },
  },

  -- Barre de cast du focus : memes reglages que celle de la cible (Modules/TargetCastBar.lua, une instance par unite)
  focusCastBar = {
    enabled       = true,
    locked        = false,
    width         = 200,
    height        = 3,
    x             = 0,
    y             = 120,
    showIcon      = true,
    iconWidth     = 15,
    iconHeight    = 15,
    iconBorder    = false,
    iconBorderTexture = "solid",
    iconBorderSize    = 1,
    iconBorderColor   = { 0, 0, 0, 1 },
    iconAnchor    = "LEFT",
    iconOffX      = 0,
    iconOffY      = 0,
    nameSize      = 12,
    nameOffX      = 0,
    nameOffY      = 9,
    nameJustify   = "CENTER",
    timerSize     = 8,
    timerOffX     = 1,
    timerOffY     = 2,
    timerJustify  = "RIGHT",
    barTexture    = "flat",
    font          = "Fonts\\2002.TTF",
    nameOutlineStyle = "OUTLINE",
    timerFont     = "Fonts\\2002.TTF",
    timerOutlineStyle = "OUTLINE",
    colorInterruptible    = { 0, 0.78, 0.78, 1 },
    colorImportant        = { 0.855, 0.239, 1, 1 },
    colorNotInterruptible = { 0.765, 0.294, 0.290, 1 },
    colorChanneling       = { 0.506, 0.788, 0.243, 1 },
    fillDir       = "LTR",
    nameColor     = { 0.792, 0.639, 0.392, 1 },
    timerColor    = { 0.847, 0.627, 0.380, 1 },
    sparkTexture  = "none",
    sparkSize     = 100,
    sparkColor    = { 1, 0.867, 0.710, 1 },
  },

  -- Barres de vie par unité (Player, Target, Focus, Pet, TargetTarget)
  unitBars = {
    enabled          = true,
    locked           = false,
    reversed         = false,
    hideOutOfCombat  = false,  -- legacy, remplace par visibilityMode
    -- Mode de visibilite : "always" | "target" | "combat" (default)
    visibilityMode   = "combat",
    -- "Au survol" : s'ajoute au mode ci-dessus, il ne le remplace pas. Le curseur sur une
    -- barre la fait sortir, meme masquee par le mode courant.
    hoverReveal      = false,
    -- Visibilite par regles (Modules/UnitBars.lua, GetVisRules) : visRules / visRulesRole crees au premier
    -- changement ; sans eux, derivees de visibilityMode / alwaysInInstance ci-dessus.
    roleVisibility   = false,  -- "Options par role" : un jeu de regles par role de la spe active
    -- Debordement de la zone de survol ET de la zone cliquable, en pixels sur chaque cote.
    -- Nos barres font quelques pixels de haut : ca les rend visables.
    hoverTolerance   = 0,
    -- Soins previsionnels : segment ajoute au bord droit du fill HP, avant l'absorb
    showHealPrediction = true,
    healPredColor      = { 0.15, 0.85, 0.35, 1 },    -- vert opaque
    showAbsorb       = true,   -- afficher la barre de bouclier (absorb) en bleu sur les barres de vie
    absorbColor      = { 0, 1, 0.918, 1 },  -- couleur de la barre d'absorb (#00FFEA par défaut)
    absorbReversed   = false,               -- true = absorb à gauche (miroir), false = à droite (défaut)
    -- Anciens réglages communs (points, textes, textures, modes du texte de vie, nom du joueur, niveau de la cible) :
    -- devenus propres à chaque barre (bars.<clé>), repris une fois par barre à la migration (UnitBars, EnsurePerBar).
    showDots         = true,   -- afficher les 3 petits ronds sur le côté des barres
    dotSize          = 9,
    dotRatio         = 0,      -- 0=proportionnel, 100=tous identiques
    dotGap           = 3,
    textSize         = 8,
    -- Texture de remplissage : cle de ns.BAR_TEXTURES. Par defaut "Flat (WoW)", native au
    -- client ; les entrees LibSharedMedia s'ajoutent au dropdown quand une media pack
    -- est installee.
    barTexture       = "flat",
    font             = "Fonts\\2002.TTF",
    hpOutlineStyle   = "OUTLINE",
    hpDisplayMode    = "pct",  -- "pct" = pourcentage 0-100, "value" = valeur abreviee
    hpHoverValue     = false,  -- survolee, la barre passe en valeur quel que soit hpDisplayMode
    nameSize         = 14,
    nameFont         = "Fonts\\2002.TTF",
    nameOutlineStyle = "OUTLINE",
    useTankHeight    = false,
    tankHeight       = 8,
    -- Masquer les cadres d'unites Blizzard (Modules/BlizzardUnitFrames.lua)
    hideBlizzPlayer = false, hideBlizzTarget = false, hideBlizzFocus = false,
    hideBlizzPet = false, hideBlizzTargetTarget = false,
    bgColor = { 0.0549, 0.0549, 0.0549, 1 },  -- #0e0e0e : couleur de l'arriere plan (hors couleurs thematiques)
    themedColors = true,                      -- couleurs du module Couleurs ; decoche : barColor + bgColor
    showPlayerNameHover = false,              -- nom du personnage au survol de sa barre de vie (hors combat)
    showTargetLevel = false,                  -- niveau devant le nom de la barre de cible ("7 \226\128\162 Nom")
    barColor = { 0.71, 0.60, 0.49, 1 },       -- couleur des barres de vie (hors couleurs thematiques)
    -- Debuffs dissipables (unites alliees) : halo autour de la barre, couleur du type (Modules/UnitBars.lua, UpdateDispel)
    dispelGlow        = true,
    dispelGlowSize    = 5,
    dispelGlowAlpha   = 1,
    dispelColorMagic   = { 0.20, 0.60, 1.00, 1 },
    dispelColorCurse   = { 0.60, 0.00, 1.00, 1 },
    dispelColorDisease = { 0.60, 0.40, 0.00, 1 },
    dispelColorPoison  = { 0.00, 0.60, 0.00, 1 },
    dispelColorBleed   = { 1.00, 0.00, 0.00, 1 },
    -- Réglages par barre (cf. UnitBarDefaults). Nom du joueur : au survol seulement (showName), décalé
    -- automatiquement en miroir de celui de la cible (EnsurePlayerNameOffset).
    bars = {
      player = UnitBarDefaults({ x = -260, y = -120, fillColor = { 0.78, 0.61, 0.44, 1 }, mirrorOf = "target",
        showName = false, nameAnchor = "TOPRIGHT", nameJustify = "RIGHT", hpShow = true, hpAnchor = "TOPRIGHT", hpOffX = 1 }),
      target = UnitBarDefaults({ x = 260, y = -120, fillColor = { 0.72, 0.59, 0.39, 1 }, mirrorOf = "player",
        hpShow = true, dotSide = "RIGHT" }),
      focus = UnitBarDefaults({ x = -260, y = -145, fillColor = { 0.71, 0.60, 0.49, 1 }, mirrorOf = "targettarget",
        hpAnchor = "TOPRIGHT", hpOffX = 1, reactName = false, reactBar = false }),
      pet = UnitBarDefaults({ width = 143, x = -260, y = -100, fillColor = { 0.71, 0.60, 0.49, 1 }, mirrorOf = "target",
        nameAnchor = "TOPRIGHT", nameJustify = "RIGHT", hpAnchor = "TOPRIGHT", hpOffX = 1 }),
      targettarget = UnitBarDefaults({ width = 80, x = 260, y = -145, fillColor = { 0.41, 0.41, 0.41, 1 }, mirrorOf = "focus",
        showDots = false, dotSide = "RIGHT", pvpShow = false }),
    },
  },

  -- Numero de sous-groupe de raid (1-8), overlay RAID uniquement (jamais solo/groupe simple)
  groupNumber = {
    enabled = true,
    badgeSize = 28,
    badgePosition = "TOP",  -- ancrage sur le conteneur de groupe ElvUI (mode multi-vignettes)
    badgeX = -260, badgeY = -95, -- pres de la barre "player" par defaut
    badgeColor = { 0, 0, 0, 0.85 },
    font = nil, -- nil = ns.Media.font
    textSize = 16,
    textOutlineStyle = "OUTLINE",
    textColor = { 1, 1, 1, 1 },
    textOffsetX = 0, textOffsetY = 0,
  },

  -- Nom de zone / sous-zone, cf. Modules/Location.lua
  -- Extra Barres : 5 barres d'objets remplies par tags (Modules/ExtraBars.lua)
  extraBars = {
    enabled = true,
    bars = {
      ExtraBarDefaults(true,  -260, { "potion", "healthstone", "flask" }),
      ExtraBarDefaults(false, -300, { "food", "conjured" }),
      ExtraBarDefaults(false, -340, { "openable", "quest" }),
      ExtraBarDefaults(false, -380, { "vantus", "enhancement", "explosive", "bandage" }),
      ExtraBarDefaults(false, -420, { "trinket" }),
    },
  },

  location = {
    enabled = true,
    -- Position (ancre TOP de UIParent par defaut, sous le bord haut de l'ecran)
    point = "TOP", relativePoint = "TOP", x = 0, y = -12,
    locked = true,   -- verrou du glisser-deposer (page de reglages ouverte, cf. Build.Location)
    -- Contenu : "Zone: Sous-zone" quand les deux different, sous-zone seule si decoche
    showZone = true,
    -- Texte
    font = "Fonts\\2002.TTF",
    fontSize = 14,
    textOutlineStyle = "OUTLINE",
    shadow = true,
    align = "CENTER",
    textColor = { 1, 1, 1, 1 },
    -- Couleur selon le statut PvP de la zone (sanctuaire/ami/hostile/conteste),
    -- comportement par defaut de LocationPlus : le reglage textColor est alors ignore
    -- (sauf son alpha).
    useZoneColor = true,
    -- Largeur de la boite : au-dela, le texte est tronque ("...")
    width = 240,
    -- Visibilite
    alpha = 1,           -- opacite de base, appliquee que le mode survol soit actif ou non
    hideInCombat = false,
    mouseover = false,
    hoverAlpha = 1,      -- opacite sous le curseur quand mouseover est actif
  },

  -- Curseur en combat, cf. Modules/BigCursor.lua. cursorSize est un INDEX
  -- Blizzard (pas un facteur d'echelle continu), valeurs valides 1-4
  -- (CooldownFrameSize[-1..4] = 64,64,96,128,192,256px -- 2 = taille par defaut).
  bigCursor = {
    enabled = true,
    cursorSize = 2,
  },

  -- Herbes et minerais sur la minimap, cf. Modules/MinimapNodes.lua
  minimapNodes = {
    enabled = false,
    size = 14,            -- taille des icones
    style = "ring",       -- "square", "round", "ring" (rond + anneau dore du jeu) ou un cadre d'atlas (cf. MinimapNodes.STYLES)
    frameScale = 100,     -- taille du cadre d'atlas, en % de sa taille d'origine
    dotScale = 100,       -- taille des points d'origine du jeu, en % (10 a 100)
    tipSize = 0,          -- icone dans l'infobulle de la minimap : taille en px (0 = hauteur du texte)
    tipPos = "before",    -- "before" / "after" le nom
    tipCrop = true,       -- bordure de l'icone rognee
  },

  -- Barres d'action, cf. Modules/ActionBars.lua et docs/ACTION_BARS.md. Desactive par defaut : l'activer reprend les
  -- barres Blizzard (positions relevees a la premiere activation).
  actionBars = {
    enabled = false, locked = true,
    fadeTime = 0.25, hoverDelay = 0.3, hoverPad = 4,
    rangeTint = true, rangeColor = { 0.9, 0.2, 0.2, 1 }, rangeThemed = false,
    bars = {
      bar1 = ActionBarDefaults({ y = -330 }),
      bar2 = ActionBarDefaults({ y = -292 }),
      bar3 = ActionBarDefaults({ y = -254 }),
      bar4 = ActionBarDefaults({ x = 640, perRow = 1 }),
      bar5 = ActionBarDefaults({ x = 602, perRow = 1 }),
      bar6 = ActionBarDefaults({ enabled = false, y = -216 }),
      bar7 = ActionBarDefaults({ enabled = false, y = -178 }),
      bar8 = ActionBarDefaults({ enabled = false, y = -140 }),
      pet = ActionBarDefaults({ count = 10, perRow = 10, width = 30, height = 30, x = -170, y = -222 }),
      stance = ActionBarDefaults({ count = 10, perRow = 10, width = 30, height = 30, x = 170, y = -222 }),
      totem = ActionBarDefaults({ count = 6, perRow = 6, width = 30, height = 30, y = -184 }),
    },
  },

  -- Barre de menu, cf. Modules/MenuBar.lua. Les listes de raccourcis (left / right) n'ont volontairement pas de defaut ici :
  -- MergeDefaults ressusciterait les cases retirees (defauts dans MenuBar.DEFAULT_SLOTS).
  menuBar = {
    enabled = false, hideBlizzard = true,
    point = "BOTTOM", relativePoint = "BOTTOM", x = 0, y = 6,
    iconSize = 22, spacing = 10, tooltip = true,
    -- Couleurs thematiques (module Couleurs) : icones = Texte de puissance, survol = Decorations B, horloge = Cercle de puissance
    desaturate = true, iconColor = { 0.86, 0.86, 0.86, 1 }, iconThemed = true,
    hoverEnabled = true, hoverColor = { 1, 0.82, 0.2, 1 }, hoverThemed = true, hoverGrow = true,
    bgEnabled = true, bgTexture = "soft", bgColor = { 0, 0, 0, 0.6 }, bgPadX = 12, bgPadY = 8,
    bgEdge = 16, bgBorderSize = 0, bgBorderColor = { 0, 0, 0, 1 },
    hideInCombat = false, alpha = 1, mouseover = false, mouseoverAlpha = 0,
    -- sacs de Blizzard : "always" / "never" / "hover" ; bagsAlpha, bagsMouseoverAlpha (hors survol)
    bagsVis = "always", bagsAlpha = 1, bagsMouseoverAlpha = 0,
    -- oeil des files (Retail) quand la barre Blizzard est cachee : taille ; position queuePoint/X/Y sauvee au deplacement
    queueScale = 0.7,
    clockEnabled = true, clockPos = "center", clock24 = true, clockBlink = true, clockServer = false,
    clockFont = "Fonts\\2002.TTF", clockOutline = "OUTLINE", clockSize = 22, clockColor = { 0.95, 0.78, 0.4, 1 }, clockThemed = true,
  },

  -- Mode Taxi, cf. Modules/TaxiMode.lua : bandes facon cinema et route du vol (maitre de vol)
  taxiMode = {
    enabled           = false,   -- beta : desactive par defaut
    hideUI            = true,    -- interface transparente pendant le vol
    revealOnHover     = true,    -- l'element survole (chat, minimap...) reapparait
    arrivalSound      = true,    -- son de l'hotel des ventes a l'atterrissage
    panelTopHeight    = 60,
    panelBottomHeight = 90,
    panelBgColor      = { 0, 0, 0, 0.92 },
    width             = 0.5,     -- largeur de la route (part de l'ecran)
    trackX = 0, trackY = 0,      -- decalage de la route dans la bande du bas
    startX = 0, startY = 0,      -- decalage du groupe de depart (nom + zone) par rapport a son cercle
    endX   = 0, endY   = 0,      -- idem, groupe de destination
    startZoneX = 0, startZoneY = 0,  -- zone de depart, en plus du decalage de son groupe
    endZoneX   = 0, endZoneY   = 0,  -- idem, zone de destination
    -- Textes : <prefixe>Font / Size / Align / Color / Theme (Theme : couleurs thematiques au lieu de Color)
    startNameFont = ns.FONT_FALLBACK, startNameSize = 18, startNameAlign = "RIGHT",
    startNameColor = { 1, 0.76, 0.25, 1 }, startNameTheme = false,   -- Theme : couleurs thematiques
    endNameFont = ns.FONT_FALLBACK, endNameSize = 18, endNameAlign = "LEFT",
    endNameColor = { 1, 0.76, 0.25, 1 }, endNameTheme = false,
    zoneFont = ns.FONT_FALLBACK, zoneSize = 12, zoneAlign = "CENTER",
    zoneColor = { 0.72, 0.72, 0.72, 1 }, zoneTheme = false,
    stepFont = ns.FONT_FALLBACK, stepSize = 11, stepAlign = "CENTER",
    stepColor = { 0.72, 0.72, 0.72, 1 }, stepTheme = false,
    etaFont = ns.FONT_FALLBACK, etaSize = 10, etaAlign = "CENTER",
    etaColor = { 0.55, 0.55, 0.55, 1 }, etaTheme = false,
    elapsedFont = ns.FONT_FALLBACK, elapsedSize = 14, elapsedAlign = "RIGHT",
    elapsedColor = { 1, 0.76, 0.25, 1 }, elapsedTheme = false,   -- Theme : couleurs thematiques (pas d'Accent)
    elapsedX = 0, elapsedY = 0,  -- decalage du temps ecoule (sous le losange)
    elapsedRemaining = false,    -- temps restant (jusqu'a l'arret choisi ou l'arrivee) au lieu du temps ecoule
    doneHeight = 1,              -- hauteur du trajet parcouru (facteur)
    -- Pastilles passees (start / end / step) : teinte (sinon texture d'origine)
    startNodeTint = false, startNodeColor = { 1, 0.76, 0.25, 1 }, startNodeTheme = false,
    endNodeTint   = false, endNodeColor   = { 1, 0.76, 0.25, 1 }, endNodeTheme   = false,
    stepNodeTint  = false, stepNodeColor  = { 1, 0.76, 0.25, 1 }, stepNodeTheme  = false,
    -- Losange de position : apparence propre (sinon suit la couleur d'accent de la route)
    diamondCustom = false, diamondSize = 1, diamondGlowSize = 1, diamondGlowPulse = false,
    diamondColor = { 1, 0.76, 0.25, 1 }, diamondThemeColors = false,
    accentColor       = { 1, 0.76, 0.25, 1 },
    useThemeColors    = false,
    doneTexture       = "fly",   -- partie parcourue : "fly" (texture du mode taxi) ou cle de ns.GetBarTextureList()
  },

  -- Mode furtif, cf. Modules/StealthMode.lua : vignettage qui assombrit l'ecran en furtivite
  stealthMode = {
    enabled  = false,
    darkness = 0.6,    -- opacite maximale du vignettage (0 a 1)
    color    = { 0, 0, 0, 1 },   -- couleur du vignettage (noir par defaut)
    disableInCombat = false,     -- jamais affiche en combat
    size     = 1.0,    -- taille de l'ellipse claire : 1 = inscrite dans l'ecran
    ratio    = 1.0,    -- hauteur de l'ellipse relativement a sa largeur
    feather  = 3,      -- douceur du bord, de 1 (tres doux) a 5 (net)
    fadeIn   = 0.6,    -- secondes
    fadeOut  = 0.8,    -- secondes
  },

  -- Tchat, cf. Modules/Chat.lua et docs/CHAT.md : habillage des fenetres de discussion Blizzard (fond, ombres,
  -- animations, fondu ligne par ligne) et messages epures (butin, argent, XP, reputation, zones...).
  chat = {
    enabled = false,   -- beta : desactive par defaut
    -- Texte
    font = ns.FONT_FALLBACK, fontSizeCustom = false, fontSize = 14, outline = "NONE",
    shadow = true, shadowAlpha = 0.9, shadowOffset = 1, spacing = 2,
    -- Fond : "shadow" (ombre diffuse derriere chaque ligne), "shadowSharp" (ombre nette), "solid" (panneau), "none" ; bgHover = fond visible seulement au survol
    bgStyle = "shadow", bgColor = { 0, 0, 0, 0.55 }, bgPad = 10, bgEdge = 24, bgFeather = 16, bgHover = false,
    bgBorderSize = 0, bgBorderColor = { 0, 0, 0, 1 },
    -- Elements de Blizzard
    hideButtons = true, hideScrollBar = true, styleTabs = true, styleEditBox = true,
    accentColor = { 1, 0.76, 0.25, 1 }, accentThemed = true,   -- onglet actif, cadre de saisie (Couleurs thematiques : cercle de puissance)
    -- Animations : arrivee des lignes (glissement + fondu), poussee douce des lignes au-dessus
    animIn = true, animDuration = 0.3, animOffset = 18, animPush = true,
    -- Fondu ligne par ligne apres `fadeAfter` secondes ; le survol fait reapparaitre l'historique
    fade = true, fadeAfter = 30, fadeDuration = 3, revealOnHover = true, hoverHold = 1.5,   -- secondes de survol tenu apres la sortie
    -- Horodatage : colonne a gauche du texte (heure lue dans l'historique du widget), seulement au survol en option
    timestamps = false, timestampFormat = "%H:%M", timestampHover = false, timestampColor = { 0.62, 0.62, 0.62, 1 },
    tabsHover = false,   -- onglets caches hors survol du tchat
    -- Onglets : disposition ("horizontal" = Blizzard, "vertical" = barre a nous a gauche du dock), police, couleurs
    tabLayout = "horizontal", tabVStyle = "icon", tabVWidth = 30, tabVTextWidth = 90, tabVSpacing = 4, tabVX = 0, tabVY = 0,   -- vertical : icones (carres) ou texte
    tabFont = ns.FONT_FALLBACK, tabFontSize = 12, tabOutline = "NONE",
    tabColorActive = { 1, 0.82, 0, 1 }, tabActiveAccent = false, tabColorInactive = { 0.65, 0.65, 0.65, 1 },
    tabColorWhisper = { 1, 0.5, 1, 1 }, tabColorBN = { 0.3, 0.78, 1, 1 }, tabColorAlert = { 0.4, 0.8, 1, 1 },
    tabVBarBg = "none", tabVBarColor = { 0, 0, 0, 0.6 }, tabVBarPad = 6, tabVBtnAlpha = 0.55,   -- vertical : fond de barre, opacite des boutons
    -- Messages epures
    cleanMoney = true, cleanLoot = true, lootIcons = true, othersLootQuality = 0,
    cleanCurrency = true, cleanXP = true, cleanRep = true, cleanSkill = true, cleanHonor = true,
    cleanZone = true, hideChannelLeave = true, hideChannelChange = true, cleanFriends = true, cleanQuest = true, hideAFK = true, shortChannels = true, webLinks = true,
    playerLevel = true, guildNote = true,
    copyButton = true, jumpButton = true,
    zoneDelay = 3,   -- secondes de zone stable avant la ligne "Ancienne > Nouvelle" (frontieres)
    -- Onglets
    groupTab = false, groupTabSelect = true,
    tabNoIcons = false,      -- onglets : pictogrammes retires du nom (bonhomme Battle.net...)
    tabMuteCustom = false,   -- onglets perso : pas de clignotement des nouveaux messages
    tabClose = false, tabCloseMod = "NONE", tabCloseButton = "MiddleButton",   -- chuchotement ferme par touche + clic (hors instance)
    -- Zone de saisie : position ("bottom" / "top"), fond (textures des Extra Barres), contour, fondu, curseur
    ebPosition = "bottom", ebY = 0,
    ebBgTexture = "solid", ebBgColor = { 0, 0, 0, 0.6 }, ebBgPad = 0,
    ebBorderSize = 1, ebBorderAccent = true, ebBorderColor = { 1, 0.76, 0.25, 0.55 },
    ebFade = true, ebFadeDuration = 0.2, ebCaret = true,
    -- Historique : lignes gardees d'une session a l'autre (par personnage)
    history = true, historyHours = 24, historyLines = 200,
  },

  -- Infobulles, cf. Modules/Tooltips.lua et docs/TOOLTIPS.md : habillage des infobulles de Blizzard, infos des
  -- unites / objets / sorts, et visibilite selon le combat (globale, ou par type en mode avance).
  tooltips = {
    enabled = false,
    -- Visibilite : "always" / "ooc" (hors combat) / "combat" ; avance = une regle par type (vis.<type>)
    visMode = "always", visAdvanced = false,
    vis = { unit = "always", hud = "always", aura = "always", spell = "always", item = "always", map = "always" },
    peekKey = "none",   -- touche qui montre quand meme une infobulle masquee : none / shift / ctrl / alt
    -- Position : "default" (Blizzard) / "cursor" / "fixed"
    anchor = "default", cursorSide = "ANCHOR_CURSOR_RIGHT", cursorX = 12, cursorY = 0,
    fixedPoint = "BOTTOMRIGHT", fixedX = -80, fixedY = 120, scale = 1,
    -- Fond et bordure (textures des Extra Barres)
    bgTexture = "solid", bgColor = { 0.04, 0.04, 0.06, 0.92 }, bgEdge = 8, bgPad = 0,
    borderSize = 1, borderMode = "custom", borderColor = { 0, 0, 0, 1 }, borderByContent = true,
    -- Texte
    font = ns.FONT_FALLBACK, outline = "NONE", headerSize = 14, textSize = 12, smallSize = 11, shadow = true,
    -- Texte, mode avance : police / contour / couleur par type de champ (titre, texte, petit texte) ; la couleur ne
    -- remplace que le blanc. lblColor = libelles des infos ajoutees (Cible, Specialisation...)
    textAdvanced = false,
    hdrFont = ns.FONT_FALLBACK, hdrOutline = "NONE", hdrColor = { 1, 1, 1, 1 },
    txtFont = ns.FONT_FALLBACK, txtOutline = "NONE", txtColor = { 1, 1, 1, 1 },
    smlFont = ns.FONT_FALLBACK, smlOutline = "NONE", smlColor = { 1, 1, 1, 1 },
    lblColor = { 0.62, 0.62, 0.62, 1 },
    -- Ornements : icone de l'objet / du sort a gauche, lueur en degrade en haut (qualite, ecole, difficulte)
    showIcon = false, iconSize = 36, showGlow = false, glowHeight = 40, glowAlpha = 0.3, glowStyle = "auto",
    -- Barre de vie
    showHealthBar = true, healthTexture = "flat", healthHeight = 4, healthPos = "inside", healthClassColor = true,
    -- Unites
    classColorNames = true, hideTitles = true, realm = "star", afkTag = true,
    guildRank = true, guildColor = { 0.72, 0.6, 1, 1 }, guildColorMine = { 0.25, 1, 0.25, 1 },
    levelColor = true, hidePvP = true, hideFaction = true,
    showTarget = true, showRole = true, showInspect = true, showMythic = true, showMount = false,
    -- Sorts et objets
    spellTitleThemed = false, itemCount = true, showIDs = "shift", showExtras = "always",
    -- Concepteur (Modules/TooltipPanel.lua) : infobulles d'objets redessinees selon un gabarit
    -- (Data/TooltipTemplates.lua). designTemplates.<type> = gabarit modifie dans le concepteur (absent : le gabarit pret)
    -- designOrigKey : touche qui montre l'infobulle de Blizzard a la place du panneau (none / shift / ctrl / alt)
    designItems = false, designSpells = false, designUnits = false, designCollection = false, designPreset = "aish", designOrigKey = "alt",
    -- Animations des infobulles redessinees : fondu + glissement a l'apparition / la disparition
    animIn = true, animInTime = 0.2, animOffset = 8, animDir = "up", animOut = true, animOutTime = 0.1,
  },

  -- Compartiment d'addons, cf. Modules/AddonCompartment.lua : boutons de minimap des addons ranges dans un seul bouton
  addonCompartment = {
    enabled = false,
    point = "BOTTOMLEFT", x = 0, y = 0, size = 26,     -- bouton : centre sur ce point de la minimap
    btnTexture = "circle", btnColor = { 0, 0, 0, 0.75 }, btnBorderSize = 0, btnBorderColor = { 0, 0, 0, 1 },
    font = "Fonts\\2002.TTF", fontSize = 13, outline = "OUTLINE",
    textColor = { 1, 0.82, 0.2, 1 }, textThemed = true,
    -- liste : ouverture "click" / "hover", direction "auto" / "down" / "up" / "left" / "right", affichage "grid" / "list"
    openMode = "click", direction = "auto", layout = "grid", gap = 4,
    columns = 5, listColumns = 1, iconSize = 26, spacing = 4,
    listFont = "Fonts\\2002.TTF", listFontSize = 12, listColor = { 0.95, 0.9, 0.8, 1 },
    hoverColor = { 1, 0.82, 0.2, 1 }, hoverThemed = true, animate = true,
    bgTexture = "grunge", bgColor = { 0, 0, 0, 0.85 }, bgPadX = 12, bgPadY = 10, bgEdge = 16,
    bgBorderSize = 0, bgBorderColor = { 0, 0, 0, 1 },
    -- favoris : grille sur la minimap. Listes hidden / favorites : reglages du compte, cf. Flags (AddonCompartment.lua)
    favPoint = "TOPRIGHT", favX = 0, favY = 0, favIconSize = 22, favColumns = 1, favRows = 6, favSpacing = 4,
    favAlpha = 0.6, favHoverAlpha = 1,
    -- fond de la grille des favoris, puis fond de chaque icone
    favBgTexture = "none", favBgColor = { 0, 0, 0, 0.6 }, favBgPadX = 6, favBgPadY = 6, favBgEdge = 12,
    favBgBorderSize = 0, favBgBorderColor = { 0, 0, 0, 1 },
    favIconBgTexture = "none", favIconBgColor = { 0, 0, 0, 0.75 }, favIconBgPad = 2,
    favIconBgBorderSize = 0, favIconBgBorderColor = { 0, 0, 0, 1 },
  },

  -- Confort de jeu, cf. Modules/Comfort.lua : CVars de rendu + raccourcis /rl /edit /cdm /tt.
  comfort = {
    -- Rendu graphique (groundDensity/groundFade/groundDist/sharpen) : lie au PC/compte et non au profil,
    -- cf. Modules/Comfort.lua (GetDevice) -- jamais dans le profil, donc jamais partage avec lui.
    enabled       = true,     -- interrupteur general QoL (page Modules)
    shortcuts     = false,
    horizonOffWithRXP = false, -- coupe Horizon Suite tant que RestedXP est charge
    merchantExtend = false,   -- fenetre marchand sur plusieurs pages a la fois
    merchantPages  = 3,
    spellIDTooltip = false,   -- spellID dans l'infobulle des buffs/debuffs
    minimapTracking = false,  -- clic droit sur la minimap : ouvre le menu de pistage
    hideErrors     = false,   -- masque les messages d'erreur rouges au centre de l'ecran
    raidManagerHover = false, -- panneau de gestion du raid Blizzard visible au survol seulement
    raidManagerAlpha = 0,     -- son opacite hors survol
    ctrlFocus      = false,   -- Ctrl + clic gauche sur une unite : focalisation
    doubleClickFish = false,  -- double clic droit (Retail : Ctrl + double clic) : peche
    questTurnInBox = false,   -- case "rendu auto des quetes" pendant une discussion avec un PNJ
    autoTurnIn     = false,   -- etat de cette case
    questTurnInSize = 22,     -- taille de la case (position : questTurnInX / questTurnInY)
    mapReveal      = false,   -- carte du monde : zones non decouvertes affichees (Modules/MapReveal.lua)
    mapRevealColored = false, -- ... teintees de mapRevealColor
    mapRevealColor = { 0.35, 0.6, 0.95, 1 },
    mapQuestsTurnIn = false,  -- carte du monde : quetes a rendre sur toutes les cartes (Modules/MapQuests.lua)
    mapQuestsProgress = false, -- ... et quetes en cours
    spellIDModifier = "NONE", -- touche requise : NONE / ALT / SHIFT / CTRL
    spellRanks     = true,    -- grimoire (Forever) : nouveau rang a poser sur les barres (Modules/SpellRanks.lua)
    craftableReagents = true, -- fenetre de metier : ingredients fabricables marques (Modules/CraftableReagents.lua)
    unlearnedRecipes = false, -- fenetre de metier (Forever) : filtre "Recettes non connues" (Modules/RecipeSources.lua)
    reagentSearch  = true,    -- sacs : clic droit sur un ingredient -> metier ouvert sur sa recherche (Modules/ReagentSearch.lua)
  },

  -- Barre de cible détaillée (haut d'écran) + cible de la cible
  topTargetBar = {
    enabled = true,
    -- Position du conteneur target (ancre WorldFrame TOP, 0 = bord physique)
    x   = 0,    y   = 0,
    -- Fond noir (taille indépendante du conteneur)
    bgW  = 530,  bgH  = 35,   bgOX  = 0,    bgOY  = 0,
    -- Barre de vie target (offset relatif au conteneur)
    barW  = 525,  barH  = 2,    barOX  = 0,    barOY  = -22,
    -- Texture de remplissage : cle de ns.BAR_TEXTURES. Par defaut "Flat (WoW)", native au
    -- client ; les entrees LibSharedMedia s'ajoutent au dropdown quand une media pack
    -- est installee.
    barTexture = "flat",
    -- Texte nom/niveau (offset relatif au conteneur)
    nameOX = 0,   nameOY = -5,
    -- Texte HP (ancre + offset relatifs à la barre de vie)
    hpAnchor = "LEFT",  hpOX = 5,  hpOY = -19,  hpFontSize = 10, hpMode = "value",
    nameFont = "Fonts\\2002.TTF",
    hpFont   = "Fonts\\2002.TTF",
    -- Position du conteneur targettarget
    ttx = 0,    tty = -75,
    -- Fond noir targettarget
    ttBgW = 125,  ttBgH = 24,  ttBgOX = 0,  ttBgOY = 0,
    -- Barre de vie targettarget (offset relatif au conteneur)
    ttBarW = 124,  ttBarH = 1.7,  ttBarOX = 0,   ttBarOY = -10.161,
    -- Texte nom targettarget
    ttNameOX = 0,  ttNameOY = 0.860,
    -- Cible de la cible : afficher ou non
    showTargetOfTarget = true,
    -- Barre de ressource (énergie / mana / rage…) sous la barre de vie
    showPowerBar = false,
    -- Ornement argent (rare / rare élite) ou or (élite / boss mondial) sous la barre
    eliteDeco = true,
    -- Mode JcJ : icône des épées quand la cible est JcJ, placée sur le fond (pvpAnchor + pvpX / pvpY) ; pvpFaction =
    -- emblème Alliance / Horde (réglages pvpF...) ; couleur "themed" (celle de la barre de vie), "custom" ou "original"
    pvpShow = false, pvpAnchor = "LEFT", pvpX = -14, pvpY = 0,
    pvpSize = 18, pvpAlpha = 1, pvpRotation = "0", pvpColorMode = "themed", pvpColor = { 1, 1, 1, 1 },
    pvpFaction = false,
    pvpFSize = 20, pvpFAlpha = 1, pvpFRotation = "0", pvpFColorMode = "original", pvpFColor = { 1, 1, 1, 1 },
    -- Couleur de la difficulte / de la reaction : elements colores (niveau, nom, barre ; difficulte prioritaire) et couleurs
    diffLevel = true, diffName = false, diffBar = false,
    reactLevel = false, reactName = true, reactBar = true,
    diffColorTrivial = { 0.50, 0.50, 0.50, 1 }, diffColorEasy = { 0.25, 0.75, 0.25, 1 }, diffColorNormal = { 1.00, 0.82, 0.00, 1 },
    diffColorHard = { 1.00, 0.50, 0.25, 1 }, diffColorSkull = { 1.00, 0.10, 0.10, 1 },
    reactColorHostile = { 0.780, 0.251, 0.251, 1 }, reactColorNeutral = { 0.855, 0.773, 0.361, 1 },
    reactColorFriendly = { 0.294, 0.686, 0.298, 1 },
  },

  -- Buffs / Debuffs de la cible (sous la TopTargetBar)
  targetAuras = {
    enabled       = true,
    offsetX       = 0,
    offsetY       = -4,
    -- Sous-table Buffs
    buffs = {
      maxAuras       = 16,
      iconSize       = 26,
      iconSpacing    = 2,
      numRows        = 1,
      rowSpacing     = 2,
      growUpward     = false,   -- false = vers le bas, true = vers le haut
      rowWidth       = 530,
      growDirection   = "RIGHT",
      sortMode       = "playerFirst",
      offsetX        = 0,
      offsetY        = 0,
      -- Bordure
      showBorder     = true,
      borderSize     = 1,
      borderColor    = { 1, 1, 1, 0.15 },
      -- Cooldown swipe
      showSwipe      = true,
      reverseSwipe   = false,
      -- Police durée (position du countdown natif C++)
      durationFont     = "Fonts\\2002.TTF",
      durationFontSize = 9,
      durationColor    = { 1, 1, 1, 1 },
      durationAnchor   = "CENTER",   -- CENTER, TOP, BOTTOM, TOPLEFT, BOTTOMRIGHT…
      durationOffX     = 0,
      durationOffY     = 0,
      -- Police stacks
      countFont        = "Fonts\\2002.TTF",
      countFontSize    = 10,
      countOutlineStyle = "OUTLINE",
      countColor       = { 1, 1, 1, 1 },
      countAnchor      = "BOTTOMRIGHT",
      countRelPoint    = "BOTTOMRIGHT",
      countOffX        = -1,
      countOffY        = 1,
    },
    -- Sous-table Debuffs
    debuffs = {
      onlyPlayer     = false,   -- true = n'afficher que les debuffs du joueur
      maxAuras       = 16,
      iconSize       = 26,
      iconSpacing    = 2,
      numRows        = 1,
      rowSpacing     = 2,
      growUpward     = false,   -- false = vers le bas, true = vers le haut
      rowWidth       = 530,
      growDirection   = "RIGHT",
      sortMode       = "playerFirst",
      reverseSort    = false,
      offsetX        = 0,
      offsetY        = -2,
      -- Bordure (debuffs : couleur par type de dispel par défaut)
      showBorder     = true,
      borderSize     = 1,
      borderColor    = { 0.80, 0, 0, 1 },
      -- Cooldown swipe
      showSwipe      = true,
      reverseSwipe   = false,
      -- Police durée (position du countdown natif C++)
      durationFont     = "Fonts\\2002.TTF",
      durationFontSize = 9,
      durationColor    = { 1, 1, 1, 1 },
      durationAnchor   = "CENTER",   -- CENTER, TOP, BOTTOM, TOPLEFT, BOTTOMRIGHT…
      durationOffX     = 0,
      durationOffY     = 0,
      -- Police stacks
      countFont        = "Fonts\\2002.TTF",
      countFontSize    = 10,
      countOutlineStyle = "OUTLINE",
      countColor       = { 1, 1, 1, 1 },
      countAnchor      = "BOTTOMRIGHT",
      countRelPoint    = "BOTTOMRIGHT",
      countOffX        = -1,
      countOffY        = 1,
    },
  },

  -- Auras du joueur (Modules/PlayerAuras.lua) : remplace BuffFrame / DebuffFrame. Coupe par defaut.
  playerAuras = (function()
    local F = ns.FONT_FALLBACK
    local function Group(o)
      local t = {
        enabled = true,
        -- Coin de depart des icones (cf. FlowParams) par rapport au point screenPoint de l'ecran (9 points)
        screenPoint = "TOPRIGHT", x = -215, y = -12,
        iconSize = 30, iconSpacing = 4, maxAuras = 12, numRows = 3, rowSpacing = 14, maxTotal = 32,
        growDirection = "LEFT", growUpward = false,
        sortMode = "index", reverseSort = false,
        onlyPlayer = false, hidePermanent = false,
        showTooltips = true,
        iconZoom = 0.08,
        showBorder = true, borderSize = 1, borderColor = { 0, 0, 0, 1 }, dispelColors = true,
        showSwipe = false, reverseSwipe = false,
        showDuration = true,
        -- Visibilite (fondu) propre a la zone
        fadeEnabled = false, fadeOocAlpha = 0.3, fadeCombatAlpha = 1, fadeHover = true,
        durationFont = F, durationFontSize = 10, durationColor = { 1, 0.82, 0, 1 },
        durationAnchor = "TOP", durationRelPoint = "BOTTOM", durationOffX = 0, durationOffY = -2,
        durationOutlineStyle = "OUTLINE",
        countFont = F, countFontSize = 11, countOutlineStyle = "OUTLINE", countColor = { 1, 1, 1, 1 },
        countAnchor = "BOTTOMRIGHT", countRelPoint = "BOTTOMRIGHT", countOffX = -1, countOffY = 1,
      }
      for k, v in pairs(o) do t[k] = v end
      return t
    end
    return {
      enabled = false,
      hideBlizzard = true,
      buffs   = Group({ rightClickCancel = true, showEnchants = true }),
      debuffs = Group({ y = -150, maxAuras = 8, numRows = 1, maxTotal = 8, iconSize = 36 }),
    }
  end)(),

  -- Module Skyriding (port du WeakAura [SKYRIDING] - FIXE)
  skyriding = {
    enabled              = false,
    hideAtLanding        = false, -- masque le HUD lorsque la vitesse est nulle
    -- Modules à masquer pendant le Skyriding (toggles individuels)
    hideResourceCircle   = true,  -- cercle de ressource (combat)
    hideHealthCircle     = true,  -- cercle de vie (hors combat)
    hideOOCResourceCircle= true,  -- cercle de ressource (hors combat)
    hideUnitBars         = true,  -- barres d'unités
    hidePriorityBar      = true,  -- barre de priorité
    hideRotationHelper   = true,  -- aide à la rotation
    colorMode     = "custom", -- "custom" | "spec" | "mount"
    colorNoGlow   = { 0.45, 0.45, 0.45, 1 },       -- couleur sans buff (mode custom)
    colorGlow     = { 0, 0.8824, 0.5373, 1 },       -- couleur avec buff (mode custom)
    orbSize       = 19,   -- taille des orbes extérieurs (charges de vigueur)
    orbRadius     = 65,   -- rayon absolu des orbes (px, distance au centre)
    orbStartAngle = 210,  -- angle de départ du premier orbe (degrés)
    orbSpacing    = 24,   -- espacement angulaire entre les orbes (degrés)
    dotSize       = 3,    -- taille des points Second Souffle (px)
    dotOffsetX    = 0,    -- décalage X des points par rapport au centre
    dotOffsetY    = -12,  -- décalage Y des points par rapport au centre
    x             = 0,    -- offset horizontal depuis BOTTOM de UIParent
    y             = 250,  -- offset vertical depuis BOTTOM de UIParent
    scale         = 0.8,  -- échelle globale
    bgSize        = 120,  -- cercle de fond
    speedSize     = 110,  -- cercle de vitesse (pie-chart)
    mask1Size     = 102,  -- masque 1 (couvre le centre du speed)
    ascentSize    = 98,   -- cercle d'ascension (pie-chart)
    mask2Size     = 85,   -- masque 2 (couvre le centre de l'ascension)
    textSize      = 14,   -- taille police vitesse
    font          = "Fonts\\2002.TTF",
  },

  -- Mode AFK : ecran plein ecran affiche quand le joueur passe AFK, remplace l'ecran natif.
  -- "elements" : config par item (texte/blason), anchor = point standard sur l'ECRAN ENTIER.
  afkMode = {
    enabled = true,

    -- Panneaux haut/bas + animation d'entree
    animType          = "slideIn", -- "none" | "slideIn" | "slideSide"
    animTime          = 0.3,       -- secondes (0 = pas d'animation)
    animBounce        = true,
    panelTopHeight    = 60,
    panelBottomHeight = 100,
    panelBgColor      = { 0, 0, 0, 0.85 },

    -- Modele 3D du joueur
    modelEnabled  = true,
    modelAnim     = "wave", -- wave | dance | salute | talk | shy | roar | lean | random
    modelDistance = 4.5,
    modelRotation = 0,
    modelXOffset  = -60,  -- decalage du support du modele (coin bas-droit du panneau bas)
    modelYOffset  = 0,

    timerCountdown = false, -- false = chrono qui monte, true = compte a rebours (deconnexion 30 min)
    tipThrottle    = 12,    -- secondes entre 2 astuces

    -- Couleur d'accent (date, ":" de l'heure, chevrons de guilde...) — pas
    -- un "element" (pas de position/taille propre, juste une teinte reutilisee
    -- a plusieurs endroits). useThemeColors=true l'ignore et reutilise la
    -- couleur "texte de puissance" (Colors.Get("powertext")) de la spe active.
    accentColor    = { 0, 0.667, 1, 1 }, -- bleu clair par defaut (= 00AAFF)
    useThemeColors = false,
    themeColorKey  = "powertext", -- quel element du module Couleurs utiliser quand useThemeColors=true

    -- Divers
    cameraSpin     = true,
    chatShow       = true,
    chatFont       = "Fonts\\2002.TTF",
    chatSize       = 12,
    exitOnKeypress = true,

    -- Elements individuels (textes + blasons/logos). useSpecColor/specColorKey : pioche la
    -- couleur dans le module Couleurs (ELEMENT_KEYS) au lieu d'une couleur fixe.
    elements = {
      timer       = { enable = true, font = nil, size = 20, color = {1,1,1,1},       anchor = "TOP",         x = 0,   y = -8,  outlineStyle = "OUTLINE", useSpecColor = false, specColorKey = "powercircle" },
      playerName  = { enable = true, font = nil, size = 16, color = {1,1,1,1},       anchor = "BOTTOMLEFT",  x = 12,  y = 60,  outlineStyle = "OUTLINE", useSpecColor = false, specColorKey = "powercircle" },
      playerClass = { enable = true, font = nil, size = 13, color = {1,1,1,1},       anchor = "BOTTOMLEFT",  x = 12,  y = 44,  outlineStyle = "OUTLINE", useSpecColor = false, specColorKey = "powercircle" },
      playerLevel = { enable = true, font = nil, size = 13, color = {1,1,1,1},       anchor = "BOTTOMLEFT",  x = 12,  y = 28,  outlineStyle = "OUTLINE", useSpecColor = false, specColorKey = "powercircle" },
      guild       = { enable = true, font = nil, size = 12, color = {0.7,0.7,0.7,1}, anchor = "BOTTOMLEFT",  x = 12,  y = 12,  outlineStyle = "OUTLINE", useSpecColor = false, specColorKey = "powercircle" },
      date        = { enable = true, font = nil, size = 12, color = {1,1,1,1},       anchor = "TOPRIGHT",    x = -12, y = -8,  format = "dayMonth", outlineStyle = "OUTLINE", useSpecColor = false, specColorKey = "powercircle" }, -- "dayMonth" ("28 Aout, Vendredi") | "monthDay" ("Aout 28, Vendredi")
      time        = { enable = true, font = nil, size = 12, color = {1,1,1,1},       anchor = "TOPRIGHT",    x = -12, y = -24, outlineStyle = "OUTLINE", useSpecColor = false, specColorKey = "powercircle" },
      tips        = { enable = true, font = nil, size = 11, color = {1,1,1,1},       anchor = "BOTTOM",      x = 0,   y = 8,   lineWidth = 500, useSpecColor = false, specColorKey = "powercircle" }, -- largeur de retour a la ligne (ScrollingMessageFrame)

      crestFaction  = { enable = true,  style = "blizzard", anchor = "BOTTOMRIGHT", x = -176, y = 8, width = 40, height = 40 },
      logoFaction   = { enable = false, style = "blizzard", anchor = "BOTTOMLEFT",  x = 12,   y = 8, width = 64, height = 64 },
      crestRace     = { enable = true,  style = "blizzard", anchor = "BOTTOMRIGHT", x = -132, y = 8, width = 40, height = 40 },
      logoExpansion = { enable = true,  style = "auto",     anchor = "TOPLEFT",     x = 12,   y = -8, width = 96, height = 32 },
      aishLogo      = { enable = false,                     anchor = "TOPRIGHT",    x = -12,  y = -44, width = 48, height = 48 }, -- texture fixe, pas de "style"
    },
  },

  -- Thèmes par spécialisation (specID)
  themes = {
    -- Shaman Enhancement (263)
    [263] = {
      resourceCircle = {
        textColor = { 0, 176/255, 255/255, 1 },
        dotColors = {
          { 0.8, 0, 0.8 }, { 1, 0.2, 0.8 }, { 1, 0.2, 0.6 }, { 1, 0.2, 0.8 }, { 0.8, 0, 0.8 },
        },
      },
    },
    -- Shaman Elemental (262)
    [262] = {
      resourceCircle = {
        textColor = { 1, 0.4, 0, 1 },
        dotColors = {
          { 1, 0.3, 0 }, { 1, 0.5, 0.1 }, { 1, 0.6, 0.2 }, { 1, 0.5, 0.1 }, { 1, 0.3, 0 },
        },
      },
    },
    -- Shaman Restoration (264)
    [264] = {
      resourceCircle = {
        textColor = { 0.2, 0.9, 0.4, 1 },
        dotColors = {
          { 0.1, 0.6, 0.3 }, { 0.2, 0.8, 0.4 }, { 0.3, 0.9, 0.5 }, { 0.2, 0.8, 0.4 }, { 0.1, 0.6, 0.3 },
        },
      },
    },
  },

  -- Couleurs par spécialisation (overrides utilisateur)
  colors = {
    useClassDefaults = true,
    overrides = {},
  },

  -- Bouton de minimap
  minimapButton = {
    angle = 225,   -- position angulaire en degrés autour de la minimap
    hidden = false,
  },

  -- Etat de la page "Modules" : categoryOff = categories desactivees en bloc,
  -- snapshot = etat individuel sauvegarde pour restaurer au lieu de tout remettre ON
  modulesPanel = {
    categoryOff = {},
    snapshot = {},
  },
}
