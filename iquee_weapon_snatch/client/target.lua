-- "Snatch Weapon" option on players, through whichever target or interaction resource the server runs.
-- Uses CanSnatch(ped) and RequestSnatch(ped) from client/main.lua. Nothing detected: /snatch still works.
local T = Config.Target
local NAME = 'iquee_weapon_snatch'
local LABEL = Locale.target_label or 'Snatch Weapon'   -- never nil: qb-target removes ALL player options when the label is empty
local ICON = T.Icon or 'fa-solid fa-hand-fist'
local DISTANCE = (T.Distance or 2.0) + 0.0
local TRIES, DELAY = 5, 1000                           -- exports can show up a moment after their resource starts

-- exactly one boolean: some systems treat a second return value as text
local function can(ped)
    if type(ped) ~= 'number' or ped == 0 then return false end
    return CanSnatch(ped) and true or false
end

-- ox and similar pass { entity = ped }, qb and similar pass the ped itself
local function select(data)
    local ped = type(data) == 'table' and data.entity or data
    if can(ped) then RequestSnatch(ped) end
end

local function oxOptions()
    return { { name = NAME, label = LABEL, icon = ICON, distance = DISTANCE, canInteract = can, onSelect = select } }
end
local function qbOptions()
    return { distance = DISTANCE, options = { { label = LABEL, icon = ICON, canInteract = can, action = select } } }
end

-- The order is the priority for 'auto'. res = export name, add/remove = export functions, key = how the option is removed.
-- Replacements that use `provide` (osm-target, meta_target and others) answer under the name ox_target or qb-target.
local SYSTEMS = {
    -- the label is passed on removal as well because interactionMenu removes by label
    { code = 'ox', res = 'ox_target', add = 'addGlobalPlayer', remove = 'removeGlobalPlayer', options = oxOptions, key = { NAME, LABEL } },
    { code = 'qb', res = 'qb-target', add = 'AddGlobalPlayer', remove = 'RemoveGlobalPlayer', options = qbOptions, key = LABEL },
    { code = 'qtarget', res = 'qtarget', add = 'Player', remove = 'RemovePlayer', options = qbOptions, key = LABEL },
    { code = 'sleepless', res = 'sleepless_interact', add = 'addGlobalPlayer', remove = 'removeGlobalPlayer', options = oxOptions, key = NAME },
    { code = 'sd', res = 'sd-interact', add = 'addGlobalPlayer', remove = 'removeGlobalPlayer', key = NAME, options = function()
        return { name = NAME, distance = DISTANCE, interactDistance = DISTANCE,
            options = { { name = NAME, label = LABEL, icon = ICON, canInteract = can, onSelect = select } } }
    end },
    -- these two have no icon per option
    { code = 'interact', res = 'interact', add = 'addGlobalPlayerInteraction', remove = 'RemoveGlobalPlayerInteraction', key = NAME, options = function()
        return { id = NAME, name = NAME, distance = DISTANCE, interactDst = DISTANCE,
            options = { { name = NAME, label = LABEL, canInteract = can, action = select } } }
    end },
    { code = 'envi', res = 'envi-interact', add = 'InteractionGlobalPlayer', remove = 'RemoveInteractionGlobalPlayer', key = NAME, options = function()
        return { name = NAME, distance = DISTANCE, radius = 1.5,
            options = { { label = '[E] - ' .. LABEL, canSee = can, selected = select } } }
    end },
}

local mode = tostring(T.System or 'auto'):lower()
if mode ~= 'auto' and mode ~= 'off' then
    local known
    for _, s in ipairs(SYSTEMS) do known = known or (mode == s.code or mode == s.res) and s.code end
    if not known then print(("[iquee_weapon_snatch] unknown Config.Target.System '%s', using 'auto'"):format(mode)) end
    mode = known or 'auto'
end

-- Exports are taken from the __cfx_export_* event instead of the `exports` table, because:
-- 1. it shows whether an export exists without raising an error (GetResourceState also says 'started' for names that are only provided);
-- 2. the `exports` table keeps the old function when a replacement resource restarts, so the next call would fail.
local function getExport(res, name)
    local fn
    TriggerEvent(('__cfx_export_%s_%s'):format(res, name), function(f) fn = f end)
    return fn
end

local function provides(res, name)
    for i = 0, (GetNumResourceMetadata(res, 'provide') or 0) - 1 do
        if GetResourceMetadata(res, 'provide', i) == name then return true end
    end
    return false
end

-- the resource that really answers for `name`; a replacement wins when both exist
local function ownerOf(name)
    local owner
    for i = 0, GetNumResources() - 1 do
        local res = GetResourceByFindIndex(i)
        if res and GetResourceState(res) == 'started' then
            if provides(res, name) then owner = res elseif res == name then owner = owner or res end
        end
    end
    return owner
end

local function isTarget(res)
    for _, s in ipairs(SYSTEMS) do if res == s.res or provides(res, s.res) then return true end end
    return false
end

local installed               -- { s = system, owner = resource }
local attempt, lastText = 0, nil
local function report(text) if text ~= lastText then lastText = text; print('[iquee_weapon_snatch] ' .. text) end end

local function uninstall()
    if not installed then return end
    local s = installed.s
    installed = nil
    local remove = getExport(s.res, s.remove)
    if remove then pcall(remove, s.key) end
end

-- systems whose export is ready, and whether one is running that has not registered its export yet
local function scan()
    local ready, waiting = {}, false
    for _, s in ipairs(SYSTEMS) do
        if mode == 'auto' or mode == s.code then
            local add = getExport(s.res, s.add)
            if add then ready[#ready + 1] = { s = s, add = add }
            else
                local state = GetResourceState(s.res)
                if #ready == 0 and (state == 'started' or state == 'starting') then waiting = true end
            end
        end
    end
    return ready, waiting
end

local function install()
    attempt = attempt + 1
    local id = attempt
    CreateThread(function()
        local ready, waiting
        for _ = 1, TRIES do
            Wait(DELAY)
            if id ~= attempt then return end           -- another resource changed meanwhile, the newest attempt does the work
            ready, waiting = scan()
            if not waiting then break end
        end
        for _, x in ipairs(ready) do
            if installed and installed.s == x.s then return end
            local ok, err = pcall(x.add, x.s.options())
            if ok then
                uninstall()                            -- moving over from a system with lower priority
                local owner = ownerOf(x.s.res)
                installed = { s = x.s, owner = owner }
                return report(('target option added to %s%s'):format(x.s.res, owner and owner ~= x.s.res and (' (provided by ' .. owner .. ')') or ''))
            end
            print(('[iquee_weapon_snatch] %s refused the target option: %s'):format(x.s.res, err))
        end
        report(('no target resource found, use /%s'):format(Config.Command))
    end)
end

if mode == 'off' then return report(('target option is off, use /%s'):format(Config.Command)) end

-- a target resource that starts later
AddEventHandler('onClientResourceStart', function(res)
    if res ~= GetCurrentResourceName() and isTarget(res) then install() end
end)
-- a target resource that stops takes our option with it: look for another one, or add it again after the restart
AddEventHandler('onClientResourceStop', function(res)
    if res == GetCurrentResourceName() or not isTarget(res) then return end
    if installed then
        if not installed.owner or installed.owner == res then installed = nil
        elseif installed.s.res == res then uninstall() end
    end
    install()
end)
-- qb-target and qtarget do not clean up options of a stopped resource
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then attempt = attempt + 1; uninstall() end
end)

CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(500) end
    install()
end)
