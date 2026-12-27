Config = {}

Config.Command = 'snatch'     -- /snatch takes the weapon of the closest armed player. Always works, with or without a target resource
Config.Ace = false            -- false = everyone. Or an ace name, e.g. 'iquee.snatch', to limit who can snatch
Config.MaxDistance = 2.2      -- metres between both players

-- Option shown on players who are holding a weapon
Config.Target = {
    System = 'auto',          -- 'auto', 'ox', 'qb', 'qtarget', 'sleepless', 'sd', 'interact', 'envi', or 'off' (command only)
    Icon = 'fa-solid fa-hand-fist',
    Distance = 2.0,           -- keep this at or below MaxDistance
}

-- The weapon item moves from the victim to the attacker.
-- Using another inventory? Add it in server/inventory.lua
Config.Inventory = {
    System = 'auto',          -- 'auto', 'ox', 'qb', 'ps', 'qs', 'tgiann', 'codem', 'esx', or 'off' (animation only, nothing moves)
    CodemSlots = 60,          -- codem-inventory only: how many slots are read. Raise it when your players have more slots than this
}

-- Shown to the victim BEFORE the animation. Hit the green zone = keep the weapon. Miss or run out of time = it gets snatched.
Config.Minigame = {
    Enabled = true,
    TimeLimit = 1500,         -- ms
    Speed = 1.2,              -- how many times per second the line crosses the bar (higher = harder)
    ZoneWidth = 0.16,         -- 0.05 to 0.5 of the bar (smaller = harder)
    Control = 38,             -- GTA control id, 38 = E
    KeyLabel = 'E',
}

-- During a cooldown neither player can snatch or be snatched from. In ms, 0 = none
Config.Cooldown = {
    AfterDefend = 8000,       -- the victim kept the weapon
    AfterSnatch = 10000,      -- the weapon was taken
}

-- No snatching when either player is inside one of these
Config.SafeZones = {
    -- { coords = vector3(-265.0, -963.6, 31.2), radius = 60.0 },
}

Config.Notify = {
    Position = 'top',         -- 'top', 'right' or 'left'
    Duration = 4500,          -- ms
}

-- Which animation each weapon uses. List a weapon only once.
Config.Weapons = {
    rifle = {   -- long guns held with two hands
        'WEAPON_ADVANCEDRIFLE', 'WEAPON_ASSAULTRIFLE', 'WEAPON_ASSAULTRIFLE_MK2', 'WEAPON_BATTLERIFLE', 'WEAPON_BULLPUPRIFLE',
        'WEAPON_BULLPUPRIFLE_MK2', 'WEAPON_CARBINERIFLE', 'WEAPON_CARBINERIFLE_MK2', 'WEAPON_COMPACTRIFLE', 'WEAPON_HEAVYRIFLE',
        'WEAPON_MILITARYRIFLE', 'WEAPON_RAYCARBINE', 'WEAPON_SPECIALCARBINE', 'WEAPON_SPECIALCARBINE_MK2', 'WEAPON_STRICKLER', 'WEAPON_TACTICALRIFLE',
        'WEAPON_ASSAULTSHOTGUN', 'WEAPON_AUTOSHOTGUN', 'WEAPON_BULLPUPSHOTGUN', 'WEAPON_COMBATSHOTGUN', 'WEAPON_DBSHOTGUN',
        'WEAPON_HEAVYSHOTGUN', 'WEAPON_PUMPSHOTGUN', 'WEAPON_PUMPSHOTGUN_MK2', 'WEAPON_SAWNOFFSHOTGUN',
        'WEAPON_HEAVYSNIPER', 'WEAPON_HEAVYSNIPER_MK2', 'WEAPON_MARKSMANRIFLE', 'WEAPON_MARKSMANRIFLE_MK2', 'WEAPON_MUSKET',
        'WEAPON_PRECISIONRIFLE', 'WEAPON_SNIPERRIFLE',
        'WEAPON_COMBATMG', 'WEAPON_COMBATMG_MK2', 'WEAPON_GUSENBERG', 'WEAPON_MG',
        'WEAPON_ASSAULTSMG', 'WEAPON_COMBATPDW', 'WEAPON_SMG', 'WEAPON_SMG_MK2',
    },
    pistol = {
        'WEAPON_APPISTOL', 'WEAPON_CERAMICPISTOL', 'WEAPON_COMBATPISTOL', 'WEAPON_DOUBLEACTION', 'WEAPON_FLAREGUN', 'WEAPON_GADGETPISTOL',
        'WEAPON_HEAVYPISTOL', 'WEAPON_MARKSMANPISTOL', 'WEAPON_NAVYREVOLVER', 'WEAPON_PISTOL', 'WEAPON_PISTOL50', 'WEAPON_PISTOLXM3',
        'WEAPON_PISTOL_MK2', 'WEAPON_RAYPISTOL', 'WEAPON_REVOLVER', 'WEAPON_REVOLVER_MK2', 'WEAPON_SNSPISTOL', 'WEAPON_SNSPISTOL_MK2',
        'WEAPON_STUNGUN', 'WEAPON_STUNGUN_MP', 'WEAPON_VINTAGEPISTOL',
    },
}

-- Can never be snatched
Config.Blocked = {
    -- one-handed SMGs do not fit these animations
    'WEAPON_MACHINEPISTOL', 'WEAPON_MICROSMG', 'WEAPON_MINISMG', 'WEAPON_TECPISTOL',
    -- heavy weapons
    'WEAPON_COMPACTLAUNCHER', 'WEAPON_EMPLAUNCHER', 'WEAPON_FIREWORK', 'WEAPON_GRENADELAUNCHER', 'WEAPON_GRENADELAUNCHER_SMOKE', 'WEAPON_HOMINGLAUNCHER',
    'WEAPON_MINIGUN', 'WEAPON_RAILGUN', 'WEAPON_RAILGUNXM3', 'WEAPON_RAYMINIGUN', 'WEAPON_RPG', 'WEAPON_SNOWLAUNCHER',
    -- melee
    'WEAPON_UNARMED', 'WEAPON_BAT', 'WEAPON_BATTLEAXE', 'WEAPON_BOTTLE', 'WEAPON_CANDYCANE', 'WEAPON_CROWBAR', 'WEAPON_DAGGER', 'WEAPON_FLASHLIGHT',
    'WEAPON_GOLFCLUB', 'WEAPON_HAMMER', 'WEAPON_HATCHET', 'WEAPON_KNIFE', 'WEAPON_KNUCKLE', 'WEAPON_MACHETE', 'WEAPON_NIGHTSTICK', 'WEAPON_POOLCUE',
    'WEAPON_STONE_HATCHET', 'WEAPON_STUNROD', 'WEAPON_SWITCHBLADE', 'WEAPON_WRENCH',
    -- thrown and other
    'WEAPON_ACIDPACKAGE', 'WEAPON_BALL', 'WEAPON_BZGAS', 'WEAPON_FERTILIZERCAN', 'WEAPON_FIREEXTINGUISHER', 'WEAPON_FLARE', 'WEAPON_GRENADE',
    'WEAPON_HACKINGDEVICE', 'WEAPON_HAZARDCAN', 'WEAPON_MOLOTOV', 'WEAPON_PETROLCAN', 'WEAPON_PIPEBOMB', 'WEAPON_PROXMINE', 'WEAPON_SMOKEGRENADE',
    'WEAPON_SNOWBALL', 'WEAPON_STICKYBOMB',
}

-- Addon weapons that are not listed above use their GTA weapon group. Groups missing here (melee, thrown, launchers) cannot be snatched
Config.AddonGroups = {
    GROUP_PISTOL = 'pistol', GROUP_STUNGUN = 'pistol',
    GROUP_SMG = 'rifle', GROUP_RIFLE = 'rifle', GROUP_SHOTGUN = 'rifle', GROUP_SNIPER = 'rifle', GROUP_MG = 'rifle',
}
