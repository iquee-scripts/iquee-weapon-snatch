local busy = {}               -- busy[player] = game timer until which the player is in a snatch
local cooldown = {}           -- cooldown[player] = game timer
local games, gameId = {}, 0   -- games[victim] = running minigame
local equips, snatchId = {}, 0   -- equips[attacker] = weapon already in the inventory, waiting for the animation to end
local selectedWeapon = GetSelectedPedWeapon or GetCurrentPedWeapon

local function notify(src, text, kind) TriggerClientEvent(EVENT .. 'notify', src, text, kind) end
local function release(...) for _, id in ipairs({ ... }) do TriggerClientEvent(EVENT .. 'release', id) end end

-- ped and position of a player who is free to take part, or nil
local function ready(id)
    local ped = GetPlayerPed(id)
    if not ped or ped == 0 or GetEntityHealth(ped) <= 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return end
    if busy[id] and busy[id] > GetGameTimer() then return end
    return ped, GetEntityCoords(ped)
end

local function inSafeZone(c)
    for _, zone in ipairs(Config.SafeZones) do
        local z = zone.coords
        if (c.x - z.x) ^ 2 + (c.y - z.y) ^ 2 + (c.z - z.z) ^ 2 <= zone.radius ^ 2 then return true end
    end
    return false
end

-- horizontal distance, or nil when too far apart or on another floor
local function closeEnough(a, v)
    local d = math.sqrt((v.x - a.x) ^ 2 + (v.y - a.y) ^ 2)
    return d >= 0.05 and d <= Config.MaxDistance + 0.5 and math.abs(v.z - a.z) < 0.5 and d or nil
end

local function setCooldown(a, b, ms)
    local untilTime = GetGameTimer() + ms
    cooldown[a], cooldown[b] = untilTime, untilTime
end

---------------------------------------------------------------- minigame
local function finishGame(victim, id, defended)
    local game = games[victim]
    if not game or game.id ~= id then return end
    games[victim], busy[victim], busy[game.attacker] = nil, nil, nil
    game.done(defended)
end

local function startGame(victim, attacker, done)
    local m = Config.Minigame
    local width = math.max(0.05, math.min(0.5, m.ZoneWidth))
    -- pick a moment that can be hit (the first 200 ms do not count), then put the zone where the line is at that moment
    local last = math.max(202, m.TimeLimit - 20)
    local first = math.max(202, math.min(450, last))
    local spot = LinePosition(math.floor(first + math.random() * (last - first)), m.Speed)
    gameId = gameId + 1
    local id = gameId
    local game = { id = id, attacker = attacker, done = done, t0 = GetGameTimer(), width = width,
        zone = math.max(width / 2, math.min(1.0 - width / 2, spot)), speed = m.Speed, limit = m.TimeLimit }
    games[victim] = game
    busy[victim], busy[attacker] = game.t0 + game.limit + 2500, game.t0 + game.limit + 2500
    TriggerClientEvent(EVENT .. 'minigame', victim, { id = id, zone = game.zone, width = width, speed = game.speed, limit = game.limit })
    TriggerClientEvent(EVENT .. 'hold', attacker, game.limit)
    CreateThread(function()   -- no answer at all counts as a miss
        Wait(game.limit + 2000)
        finishGame(victim, id, false)
    end)
end

RegisterNetEvent(EVENT .. 'answer', function(id, ms)
    local victim = source
    local game = games[victim]
    if not game or game.id ~= id then return end
    local elapsed, defended = GetGameTimer() - game.t0, false
    if type(ms) == 'number' and ms >= 0 and ms <= game.limit and ms <= elapsed + 100 then
        defended = math.abs(LinePosition(ms, game.speed) - game.zone) <= game.width / 2
    end
    finishGame(victim, id, defended)
end)

---------------------------------------------------------------- log
local function describe(src) return ('%s [%s] %s'):format(GetPlayerName(src), src, GetPlayerIdentifierByType(src, 'license') or '') end

local function logSnatch(attacker, victim, item)
    local text = ('%s snatched %s (serial %s) from %s'):format(describe(attacker), item.name, item.serial or '-', describe(victim))
    print('[iquee_weapon_snatch] ' .. text)
    if ServerConfig.Webhook == '' then return end
    PerformHttpRequest(ServerConfig.Webhook, function(status)
        if status < 200 or status > 299 then print(('[iquee_weapon_snatch] Discord webhook answered %s'):format(status)) end
    end, 'POST', json.encode({ username = 'Weapon Snatch', content = text, allowed_mentions = { parse = json.decode('[]') } }), { ['Content-Type'] = 'application/json' })
end

---------------------------------------------------------------- snatch
local function equip(src, id)
    local e = equips[src]
    if not e or id and e.id ~= id then return end
    equips[src] = nil
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 and GetEntityHealth(ped) > 0 then Inv.Equip(e.system, src, e.item, e.hash) end
end
RegisterNetEvent(EVENT .. 'finished', function() equip(source) end)

-- held = { system, item } from the victim's inventory, or nil for animation only
local function snatch(attacker, victim, kind, hash, held)
    local pedA, a = ready(attacker)
    local pedV, v = ready(victim)
    local bucket = GetPlayerRoutingBucket(attacker)
    local distance = pedA and pedV and closeEnough(a, v)
    if not distance or GetPlayerRoutingBucket(victim) ~= bucket then
        release(attacker, victim)
        return notify(attacker, Locale.cancelled, 'error')
    end

    -- the minigame took a few seconds: a safe zone entered meanwhile counts
    if inSafeZone(a) or inSafeZone(v) then
        release(attacker, victim)
        return notify(attacker, Locale.safe_zone, 'error')
    end

    local untilTime = GetGameTimer() + 5000
    busy[attacker], busy[victim] = untilTime, untilTime
    snatchId = snatchId + 1
    local id = snatchId

    -- the item moves before the animation: leaving the server halfway does not save the weapon
    if held then
        local ok, result = Inv.Transfer(held.system, victim, attacker, held.item)
        if not ok then
            busy[attacker], busy[victim] = nil, nil
            release(attacker, victim)
            return notify(attacker, result, 'error')
        end
        Inv.Holster(held.system, victim, result)
        Inv.Holster(held.system, attacker)
        logSnatch(attacker, victim, result)
        equips[attacker] = { id = id, system = held.system, item = result, hash = hash }
        CreateThread(function()   -- in case the attacker's client never reports back
            Wait(ANIM_MS + 3000)
            equip(attacker, id)
        end)
    end
    setCooldown(attacker, victim, Config.Cooldown.AfterSnatch)

    -- scene halfway between both players, attacker facing the victim, 1.2 m apart
    local dx, dy = (v.x - a.x) / distance, (v.y - a.y) / distance
    local info = {
        kind = kind, hash = hash, attacker = attacker, victim = victim, moved = held ~= nil,
        x = (a.x + v.x) / 2 - dx * 0.6, y = (a.y + v.y) / 2 - dy * 0.6, z = (a.z + v.z) / 2 - 1.0,
        h = math.deg(math.atan(-dx, dy)),
    }
    for _, s in ipairs(GetPlayers()) do
        local player = tonumber(s)
        if GetPlayerRoutingBucket(player) == bucket then
            local c = GetEntityCoords(GetPlayerPed(player))
            if (c.x - info.x) ^ 2 + (c.y - info.y) ^ 2 < 80.0 ^ 2 then TriggerClientEvent(EVENT .. 'start', player, info) end
        end
    end
end

local function allowed(src) return not Config.Ace or IsPlayerAceAllowed(src, Config.Ace) and true or false end
RegisterNetEvent(EVENT .. 'allowed', function() TriggerClientEvent(EVENT .. 'allowed', source, allowed(source)) end)

-- The server reads the weapon itself. The group sent by the client only picks the animation for addon weapons
RegisterNetEvent(EVENT .. 'request', function(victim, group)
    local src = source
    if not allowed(src) or math.type(victim) ~= 'integer' or victim == src or not GetPlayerName(victim) then return end
    local now = GetGameTimer()
    local pedA, a = ready(src)
    if not pedA then return notify(src, Locale.busy) end
    if cooldown[src] and cooldown[src] > now then return notify(src, Locale.cooldown:format(math.ceil((cooldown[src] - now) / 1000))) end
    local pedV, v = ready(victim)
    if not pedV or GetPlayerRoutingBucket(victim) ~= GetPlayerRoutingBucket(src) then return notify(src, Locale.victim_busy) end
    if not closeEnough(a, v) then return notify(src, Locale.too_far) end
    if cooldown[victim] and cooldown[victim] > now then return notify(src, Locale.victim_cooldown) end
    if inSafeZone(a) or inSafeZone(v) then return notify(src, Locale.safe_zone, 'error') end
    local hash = selectedWeapon(pedV)
    local kind = WeaponKind(hash, math.type(group) == 'integer' and group or nil)
    if not kind then return notify(src, Locale.not_snatchable) end

    -- everything below may wait for a moment (CanSnatch can ask a database), so both players are marked busy first, for longer than any wait
    local mark = now + 5000
    busy[src], busy[victim] = mark, mark
    local ok, may, why = pcall(ServerConfig.CanSnatch, src, victim, hash)
    if not ok then print('[iquee_weapon_snatch] ServerConfig.CanSnatch failed: ' .. tostring(may)) end
    local system, held, refused = Inv.System(), nil, nil
    if not ok or not may then
        refused = ok and type(why) == 'string' and why or Locale.not_allowed
    elseif system then
        local item = Inv.Held(system, victim, hash)
        if item then
            local fits, text = Inv.CanCarry(system, src, item)
            if not fits then refused = text end
            held = { system = system, item = item }
        else refused = Locale.not_in_inventory end
    end
    -- only free what this request marked: another request or the minigame may hold the player by now
    if busy[src] == mark then busy[src] = nil end
    if busy[victim] == mark then busy[victim] = nil end
    if not GetPlayerName(src) or not GetPlayerName(victim) then return end
    if refused then return notify(src, refused, 'error') end

    if not Config.Minigame.Enabled then return snatch(src, victim, kind, hash, held) end
    startGame(victim, src, function(defended)
        if not defended then return snatch(src, victim, kind, hash, held) end
        setCooldown(src, victim, Config.Cooldown.AfterDefend)
        release(src, victim)
        notify(src, Locale.defended_attacker, 'error')
        notify(victim, Locale.defended_victim, 'success')
    end)
end)

AddEventHandler('playerDropped', function()
    local id = source
    local own = games[id]
    busy[id], cooldown[id], equips[id], games[id] = nil, nil, nil, nil
    if own then
        busy[own.attacker] = nil
        release(own.attacker)
    end
    for victim, game in pairs(games) do
        if game.attacker == id then
            games[victim], busy[victim] = nil, nil
            release(victim)
        end
    end
end)
