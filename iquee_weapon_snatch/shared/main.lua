ANIM_DICT = 'iquee_snatch_anims'
ANIM_MS = 2766.667            -- 84 frames at 30 fps
EVENT = 'iquee_weapon_snatch:'

function Hash32(value) return (type(value) == 'string' and joaat(value) or value) & 0xFFFFFFFF end

-- position of the line (0-1) after a number of ms. Server and client both use this, so they always agree
function LinePosition(ms, speed)
    local x = ms / 1000 * speed % 2
    return x > 1 and 2 - x or x
end

local byWeapon, byGroup = {}, {}
for kind, list in pairs(Config.Weapons) do
    for _, name in ipairs(list) do
        local hash = Hash32(name)
        if byWeapon[hash] then print(('[iquee_weapon_snatch] %s is listed twice in config.lua'):format(name)) end
        byWeapon[hash] = kind
    end
end
for _, name in ipairs(Config.Blocked) do byWeapon[Hash32(name)] = false end
for group, kind in pairs(Config.AddonGroups) do byGroup[Hash32(group)] = kind end

--- 'rifle', 'pistol', or nil when the weapon cannot be snatched. group = GetWeapontypeGroup(hash), only used for addon weapons
function WeaponKind(hash, group)
    local kind = byWeapon[Hash32(hash)]
    if kind == nil and group then kind = byGroup[Hash32(group)] end
    return kind and AnimData[kind] and kind or nil
end
