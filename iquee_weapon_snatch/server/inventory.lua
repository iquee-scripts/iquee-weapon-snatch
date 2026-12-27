-- Inventory bridge, server side. YOU CAN EDIT THIS FILE: add your own inventory to the SYSTEMS table.
--
-- One entry contains:
--   code     name used in Config.Inventory.System
--   res      resource name
--   list     (src) -> { { name = , slot = , meta = , count = }, ... }   every item of the player
--   remove   (src, item)          take 1 item out of item.slot
--   add      (src, item, slot)    give 1 item with item.meta (slot can be nil)
--   fits     (src, item) -> bool, text      optional: is there room for it
--   held     (src) -> slot        optional: slot of the weapon in hand according to the server
--   holster  (src, name)          optional: put away the weapon with that name (name can be nil)
--   equip    (src, item) -> how   optional: draw the weapon in item.slot. how: 'ox', 'esx' or 'other'. Without it the weapon only goes into the inventory
Inv = {}

-- calls an export without stopping the script when it does not exist
local function call(res, name, ...)
    local args = table.pack(...)
    local r = table.pack(pcall(function() return exports[res][name](nil, table.unpack(args, 1, args.n)) end))
    if not r[1] then
        print(('[iquee_weapon_snatch] %s:%s failed: %s'):format(res, name, tostring(r[2])))
        return nil, 'failed'
    end
    return table.unpack(r, 2, r.n)
end

-- one format for every inventory: qb uses amount/info, ox uses count/metadata
local function normalize(items)
    if type(items) ~= 'table' then return end   -- could not be read, which is not the same as empty
    local result = {}
    for key, v in pairs(items) do
        if type(v) == 'table' and type(v.name) == 'string' then
            result[#result + 1] = { name = v.name, slot = v.slot or key, meta = v.info or v.metadata or {}, count = v.amount or v.count or 1 }
        end
    end
    return result
end

-- the framework object is read once: fetching it again on every call copies the whole object between resources
local cached = {}
AddEventHandler('onResourceStop', function(res) if res == 'qb-core' or res == 'es_extended' then cached[res] = nil end end)
local function frameworkObject(res, name)
    if not cached[res] then cached[res] = call(res, name) end
    return cached[res]
end

local function qbList(src)
    local core = frameworkObject('qb-core', 'GetCoreObject')
    local player = core and core.Functions.GetPlayer(src)
    return player and normalize(player.PlayerData.items)
end
local function qbHolster(prefix)
    return function(src, name)
        if name then TriggerClientEvent(prefix .. ':client:CheckWeapon', src, name) end
        TriggerClientEvent('qb-weapons:client:SetCurrentWeapon', src, {}, false)
    end
end
local function qbEquip(prefix)
    return function(src, item)
        local usable = (tonumber(item.meta.quality) or 100) > 0
        TriggerClientEvent(prefix .. ':client:UseWeapon', src, { name = item.name, slot = item.slot, info = item.meta, amount = 1, type = 'weapon' }, usable)
        return 'other'
    end
end
local function esxPlayer(src)
    local ESX = frameworkObject('es_extended', 'getSharedObject')
    return ESX and ESX.GetPlayerFromId(src)
end

-- The order is the priority for 'auto'. qb-inventory comes late because other inventories often answer to its name
local SYSTEMS = {
    { code = 'ox', res = 'ox_inventory',
        list = function(src) return normalize(call('ox_inventory', 'GetInventoryItems', src)) end,
        held = function(src) local w = call('ox_inventory', 'GetCurrentWeapon', src); return w and w.slot or false end,
        fits = function(src, i) return call('ox_inventory', 'CanCarryItem', src, i.name, 1, i.meta) end,
        remove = function(src, i) return call('ox_inventory', 'RemoveItem', src, i.name, 1, nil, i.slot) end,
        add = function(src, i, slot) return call('ox_inventory', 'AddItem', src, i.name, 1, i.meta, slot) end,
        holster = function(src) TriggerClientEvent('ox_inventory:disarm', src, true) end,
        equip = function() return 'ox' end,
    },
    { code = 'qs', res = 'qs-inventory',
        list = function(src) return normalize(call('qs-inventory', 'GetInventory', src)) end,
        fits = function(src, i) return call('qs-inventory', 'CanCarryItem', src, i.name, 1) end,
        remove = function(src, i) return call('qs-inventory', 'RemoveItem', src, i.name, 1, i.slot) end,
        add = function(src, i, slot) return call('qs-inventory', 'AddItem', src, i.name, 1, slot, i.meta) end,
    },
    { code = 'tgiann', res = 'tgiann-inventory',
        list = function(src) return normalize(call('tgiann-inventory', 'GetPlayerItems', src)) end,
        fits = function(src, i) return call('tgiann-inventory', 'CanCarryItem', src, i.name, 1) end,
        remove = function(src, i) return call('tgiann-inventory', 'RemoveItem', src, i.name, 1, i.slot) end,
        add = function(src, i, slot) return call('tgiann-inventory', 'AddItem', src, i.name, 1, slot, i.meta, false) end,
    },
    { code = 'codem', res = 'codem-inventory',
        list = function(src)
            local items = {}
            for slot = 1, math.floor(tonumber(Config.Inventory.CodemSlots) or 60) do
                local item, failed = call('codem-inventory', 'GetItemBySlot', src, slot)
                if failed == 'failed' then return end
                items[slot] = item or nil
            end
            return normalize(items)
        end,
        remove = function(src, i) return call('codem-inventory', 'RemoveItem', src, i.name, 1, i.slot) end,
        add = function(src, i, slot) return call('codem-inventory', 'AddItem', src, i.name, 1, slot, i.meta) end,
    },
    { code = 'ps', res = 'ps-inventory',
        list = qbList,
        remove = function(src, i) return call('ps-inventory', 'RemoveItem', src, i.name, 1, i.slot) end,
        add = function(src, i, slot) return call('ps-inventory', 'AddItem', src, i.name, 1, slot, i.meta) end,
        holster = qbHolster('ps-inventory'), equip = qbEquip('ps-inventory'),
    },
    { code = 'qb', res = 'qb-inventory',
        list = qbList,
        fits = function(src, i) return call('qb-inventory', 'CanAddItem', src, i.name, 1) end,
        remove = function(src, i) return call('qb-inventory', 'RemoveItem', src, i.name, 1, i.slot, 'weapon_snatch') end,
        add = function(src, i, slot) return call('qb-inventory', 'AddItem', src, i.name, 1, slot or false, i.meta, 'weapon_snatch') end,
        holster = qbHolster('qb-weapons'), equip = qbEquip('qb-weapons'),
    },
    -- ESX without an item inventory: weapons live in the loadout, one per name
    { code = 'esx', res = 'es_extended',
        list = function(src)
            local x = esxPlayer(src)
            if not x then return end
            local items = {}
            for _, w in ipairs(x.getLoadout()) do
                items[#items + 1] = { name = w.name, slot = w.name, count = 1, meta = { ammo = w.ammo, components = w.components, tint = w.tintIndex } }
            end
            return items
        end,
        fits = function(src, i)
            local x = esxPlayer(src)
            if x and x.hasWeapon(i.name) then return false, Locale.already_owned end
            return x ~= nil
        end,
        remove = function(src, i) esxPlayer(src).removeWeapon(i.name); return true end,
        add = function(src, i)
            local x = esxPlayer(src)
            x.addWeapon(i.name, i.meta.ammo or 0)
            for _, c in ipairs(i.meta.components or {}) do if c ~= 'clip_default' then x.addWeaponComponent(i.name, c) end end
            if (i.meta.tint or 0) > 0 then x.setWeaponTint(i.name, i.meta.tint) end
            return x.hasWeapon(i.name)
        end,
        equip = function() return 'esx' end,
    },
}

--- the inventory in use, or nil (no inventory: animation only)
function Inv.System()
    local wanted = tostring(Config.Inventory.System or 'auto'):lower()
    if wanted == 'off' then return end
    for _, s in ipairs(SYSTEMS) do
        if (wanted == 'auto' or wanted == s.code or wanted == s.res) and GetResourceState(s.res) == 'started' then return s end
    end
end

---------------------------------------------------------------- shared logic, no need to change anything below
local answers = {}            -- slot reported by the client, used when the victim owns several of the same weapon
RegisterNetEvent(EVENT .. 'slot', function(slot)
    if answers[source] == 'waiting' then answers[source] = { slot = tonumber(slot) } end
end)
AddEventHandler('playerDropped', function() answers[source] = nil end)

local function list(s, src)
    local ok, items = pcall(s.list, src)
    return ok and items or nil
end

local function serialOf(meta) return type(meta) == 'table' and (meta.serial or meta.serie) or nil end

-- is the same item still there? Looks in its slot first, then by serial number in case it was moved
local function find(s, src, item)
    local items = list(s, src)
    if not items then return nil, 'failed' end
    local serial, moved = serialOf(item.meta), nil
    for _, v in ipairs(items) do
        if v.name == item.name and serialOf(v.meta) == serial then
            if v.slot == item.slot then return v end
            if serial then moved = v end
        end
    end
    return moved
end

--- the weapon in the victim's hands as an inventory item, or nil when it does not come from the inventory
function Inv.Held(s, src, hash)
    if s.held then
        local slot = s.held(src)
        -- the slot must really hold the weapon the ped has in hand. If the inventory and the ped disagree, search by name below
        for _, v in ipairs(slot and list(s, src) or {}) do if v.slot == slot and Hash32(v.name) == Hash32(hash) then return v end end
    end
    local matches = {}
    for _, v in ipairs(list(s, src) or {}) do
        if Hash32(v.name) == Hash32(hash) then matches[#matches + 1] = v end
    end
    if #matches < 2 then return matches[1] end
    if s.held then return end   -- the inventory knows which copy is in hand and it did not match the ped: do not guess between several
    answers[src] = 'waiting'
    TriggerClientEvent(EVENT .. 'slot', src)
    local deadline = GetGameTimer() + 500
    while answers[src] == 'waiting' and GetGameTimer() < deadline do Wait(0) end
    local answer = answers[src]
    answers[src] = nil
    for _, v in ipairs(matches) do if type(answer) == 'table' and v.slot == answer.slot then return v end end
    return matches[1]
end

function Inv.CanCarry(s, src, item)
    if not s.fits then return true end
    local ok, fits, text = pcall(s.fits, src, item)
    if ok and fits or text == 'failed' then return true end   -- no such export: let 'add' decide, the weapon goes back if that fails
    return false, type(text) == 'string' and text:find(' ') and text or Locale.inventory_full
end

-- adds the item and checks that it is really there. Returns success, slot
local function put(s, src, item, slot)
    local before = {}
    for _, v in ipairs(list(s, src) or {}) do if v.name == item.name then before[v.slot] = v.count end end
    local ok, result = pcall(s.add, src, item, slot)
    for _, v in ipairs(list(s, src) or {}) do
        if v.name == item.name and v.count > (before[v.slot] or 0) then return true, v.slot end
    end
    return ok and result and true or false
end

--- moves the item. Success: true, the item in the attacker's inventory. Failure: false, text (the victim keeps the weapon)
function Inv.Transfer(s, from, to, item)
    local current = find(s, from, item)
    if not current then return false, Locale.weapon_gone end
    local fits, text = Inv.CanCarry(s, to, current)
    if not fits then return false, text end

    local ok, result = pcall(s.remove, from, current)
    local left, failed = find(s, from, current)
    local gone = failed and ok and result or not failed and (not left or left.slot ~= current.slot or left.count < current.count)
    if not gone then return false, Locale.take_failed end

    local added, slot = put(s, to, current)
    if added then return true, { name = current.name, meta = current.meta, slot = slot, count = 1, serial = serialOf(current.meta) } end
    if not put(s, from, current, current.slot) and not put(s, from, current) then
        print(('[iquee_weapon_snatch] IMPORTANT: %s of %s [%s] could not be given back. Contents: %s'):format(current.name, GetPlayerName(from), from, json.encode(current.meta)))
    end
    return false, Locale.move_failed
end

function Inv.Holster(s, src, taken)
    if not s.holster then return end
    if taken then s.holster(src, taken.name) end        -- victim: the item is already gone, so pass its name
    local hash, name = Hash32((GetSelectedPedWeapon or GetCurrentPedWeapon)(GetPlayerPed(src))), nil
    if s.code ~= 'ox' then for _, v in ipairs(list(s, src) or {}) do if Hash32(v.name) == hash then name = v.name end end end
    if name or not taken then s.holster(src, name) end
end

--- puts the snatched weapon in the attacker's hands
function Inv.Equip(s, src, item, hash)
    local current = item.slot and find(s, src, item)
    if not current then return end                      -- already moved or dropped
    local ok, how = pcall(s.equip or function() return 'none' end, src, current)
    TriggerClientEvent(EVENT .. 'equip', src, ok and how or 'none', current.slot, hash)
end
