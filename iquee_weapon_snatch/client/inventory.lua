-- Inventory bridge, client side. You can edit this file; it belongs together with server/inventory.lua
local qbSlot                  -- slot of the last weapon drawn according to qb-weapons
local locks, lockedByOther = {}, false

local function running(res) return GetResourceState(res) == 'started' end

RegisterNetEvent('qb-weapons:client:SetCurrentWeapon', function(data) qbSlot = type(data) == 'table' and data.slot or nil end)

-- the server asks which slot is in hand (only when the victim owns several of the same weapon)
RegisterNetEvent(EVENT .. 'slot', function()
    local slot = qbSlot
    if running('qs-inventory') then
        local ok, item = pcall(function() return exports['qs-inventory']:GetCurrentWeapon() end)
        slot = ok and type(item) == 'table' and item.slot or slot
    end
    TriggerServerEvent(EVENT .. 'slot', slot)
end)

--- blocks the inventory and weapon hotkeys while a snatch is going on. owner = which part of this script holds the lock
function LockInventory(owner, on)
    local before = next(locks) ~= nil
    locks[owner] = on or nil
    local now = next(locks) ~= nil
    if before == now or Config.Inventory.System == 'off' then return end
    if running('ox_inventory') then
        if now then lockedByOther = LocalPlayer.state.invBusy and true or false end   -- another script locked it: leave it alone
        if not lockedByOther then LocalPlayer.state:set('invBusy', now, true) end
    elseif running('qs-inventory') then
        pcall(function() exports['qs-inventory']:setInventoryDisabled(now) end)
    elseif running('qb-inventory') or running('ps-inventory') then
        -- both refuse to open the inventory while this player state is set (checked on the server). A player who already has it open keeps it
        if now then lockedByOther = LocalPlayer.state.inv_busy and true or false end
        if not lockedByOther then LocalPlayer.state:set('inv_busy', now, true) end
    end
end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then for owner in pairs(locks) do LockInventory(owner, false) end end
end)

local EQUIP = {
    -- useSlot is a toggle and can be refused while the ped is still busy, so check first and try again
    ox = function(slot)
        local weapon = exports.ox_inventory:getCurrentWeapon()
        if weapon then return true end
        exports.ox_inventory:useSlot(slot, true)
    end,
    esx = function(_, hash) SetCurrentPedWeapon(PlayerPedId(), hash, true) end,
}

RegisterNetEvent(EVENT .. 'equip', function(method, slot, hash)
    local deadline = GetGameTimer() + (method == 'none' and 0 or 5000)
    local function inHand() return Hash32(GetSelectedPedWeapon(PlayerPedId())) == Hash32(hash) end
    while GetGameTimer() < deadline do
        if IsEntityDead(PlayerPedId()) then return end
        if EQUIP[method] then
            local ok, done = pcall(EQUIP[method], slot, hash)
            if ok and done then return end
        elseif inHand() then return end
        Wait(250)
        if method == 'esx' and inHand() then return end
    end
    Notify(Locale.in_inventory, 'success')
end)
