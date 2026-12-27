local round = 0               -- number of the snatch this player is part of; anything that belongs to an older round stops by itself
local stopped = false         -- the resource is stopping: every scene and prop ends
local props = {}              -- local weapon props created by this script
local HAND = { VR = 57005, AR = 57005, AL = 18905 }   -- V = victim, A = attacker, R/L = right/left hand

--- kind: 'info', 'success' or 'error'. Replace the body to use your own notifications
function Notify(text, kind, duration)
    SendNUIMessage({ notify = text, kind = kind or 'info', position = Config.Notify.Position, duration = duration or Config.Notify.Duration })
end
RegisterNetEvent(EVENT .. 'notify', Notify)

local function waitFor(check, ms)
    local deadline = GetGameTimer() + ms
    while not check() do
        if GetGameTimer() > deadline then return false end
        Wait(0)
    end
    return true
end

local function loadDict()
    RequestAnimDict(ANIM_DICT)
    return waitFor(function() return HasAnimDictLoaded(ANIM_DICT) end, 5000)
end

local function deleteProp(object)
    if DoesEntityExist(object) then DeleteEntity(object) end
    props[object] = nil
end

---------------------------------------------------------------- rotation
local function matrix(x, y, z, w)
    return { { 1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w) },
             { 2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w) },
             { 2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y) } }
end

-- angles for AttachEntityToEntity with rotation order 2
local function angles(m)
    return math.deg(math.asin(math.max(-1.0, math.min(1.0, m[3][2])))), math.deg(math.atan(-m[3][1], m[3][3])), math.deg(math.atan(-m[1][2], m[2][2]))
end

---------------------------------------------------------------- weapon prop
local grips, magazines = {}, {}   -- per weapon hash: where its grip sits compared to the weapon the animation was made with, and its default magazine
for kind, list in pairs(Config.Weapons) do
    for _, name in ipairs(list) do
        local hash = Hash32(name)
        magazines[hash] = name:gsub('^WEAPON_', 'COMPONENT_') .. '_CLIP_01'
        local g = GripOffsets[name]
        if g then grips[hash] = { g[1], g[2], g[3], m = matrix(g[4], g[5], g[6], g[7]) } end
    end
end

local function createWeapon(coords, hash)
    RequestWeaponAsset(hash, 31, 0)
    if not waitFor(function() return HasWeaponAssetLoaded(hash) end, 4000) then return end
    local magazine = joaat(magazines[Hash32(hash)] or '')
    local model = GetWeaponComponentTypeModel(magazine)
    if model ~= 0 then
        RequestModel(model)
        waitFor(function() return HasModelLoaded(model) end, 2000)
    end
    local object = CreateWeaponObject(hash, 0, coords.x, coords.y, coords.z, true, 1.0, 0, false, false)   -- the last two keep it local
    if not object or object == 0 then return end
    props[object] = true
    if model ~= 0 then
        GiveWeaponComponentToWeaponObject(object, magazine)
        SetModelAsNoLongerNeeded(model)
    end
    RemoveWeaponAsset(hash)
    SetEntityCollision(object, false, false)
    return object, grips[Hash32(hash)]
end

-- puts the prop in the right hand at a (fractional) frame of the animation
local function attachWeapon(object, data, frame, attacker, victim, grip)
    local i = math.floor(frame)
    local a, b = data.hold[i + 1], data.hold[math.min(i + 1, data.frames - 1) + 1]
    if a[1] ~= b[1] then b = a end
    local t, dot = frame - i, 0.0
    for k = 5, 8 do dot = dot + a[k] * b[k] end
    local sign = dot < 0 and -1 or 1
    local v = {}
    for k = 2, 8 do v[k] = a[k] + ((k > 4 and sign or 1) * b[k] - a[k]) * t end
    local len = math.sqrt(v[5] ^ 2 + v[6] ^ 2 + v[7] ^ 2 + v[8] ^ 2)
    local m = matrix(v[5] / len, v[6] / len, v[7] / len, v[8] / len)
    if grip then
        local r = {}
        for row = 1, 3 do
            v[row + 1] = v[row + 1] + m[row][1] * grip[1] + m[row][2] * grip[2] + m[row][3] * grip[3]
            r[row] = {}
            for col = 1, 3 do r[row][col] = m[row][1] * grip.m[1][col] + m[row][2] * grip.m[2][col] + m[row][3] * grip.m[3][col] end
        end
        m = r
    end
    local rx, ry, rz = angles(m)
    local ped = a[1] == 'VR' and victim or attacker
    AttachEntityToEntity(object, ped, GetPedBoneIndex(ped, HAND[a[1]]), v[2], v[3], v[4], rx, ry, rz, false, false, false, false, 2, true)
end

-- the prop follows the animation clock of whoever holds it, so it stays in hand even when both players are not perfectly in sync
-- alive() tells whether this scene is still the current one for this player
local function runWeapon(alive, info, attacker, victim, attackerPhase, victimPhase)
    local data = AnimData[info.kind]
    local object, grip = createWeapon(GetEntityCoords(victim), info.hash)
    local deadline = GetGameTimer() + 14000
    while alive() and GetGameTimer() < deadline and DoesEntityExist(attacker) and DoesEntityExist(victim) do
        local fa, fv = attackerPhase() * (data.frames - 1), victimPhase() * (data.frames - 1)
        if object then attachWeapon(object, data, fa <= data.release and math.min(fv, data.release) or fa, attacker, victim, grip) end
        if fa >= data.frames - 1.5 then break end
        Wait(0)
    end
    if not object then return end
    -- keep the prop until the attacker really holds the weapon, so it never shows twice or disappears for a moment
    local keep = GetGameTimer() + (info.moved and 3500 or 1500)
    while alive() and GetGameTimer() < keep and DoesEntityExist(attacker) do
        if info.moved and Hash32(GetSelectedPedWeapon(attacker)) == Hash32(info.hash) then break end
        Wait(0)
    end
    deleteProp(object)
end

---------------------------------------------------------------- position
local function scenePoint(s, p)
    local r = math.rad(s.h)
    local c, n = math.cos(r), math.sin(r)
    return s.x + p[1] * c - p[2] * n, s.y + p[1] * n + p[2] * c
end

-- ground height at x,y; z = roughly where the feet are. nil when not found or too far off (another floor)
local function groundAt(x, y, z)
    local found, ground = GetGroundZFor_3dCoord(x, y, z + 1.8, false)
    if found and math.abs(ground - z) < 0.7 then return ground end
end

-- measured from the ground, not from the peds: a ped that is already sunk would sink deeper every time
local function sceneHeight(s, data)
    local ax, ay = scenePoint(s, data.attacker[1])
    local vx, vy = scenePoint(s, data.victim[1])
    local a, v = groundAt(ax, ay, s.z), groundAt(vx, vy, s.z)
    if a and v then return (a + v) / 2 end
    return a or v or s.z
end

-- GTA leaves a ped below sloped ground after a scene
local function liftToGround(ped)
    local c = GetEntityCoords(ped)
    local ground = groundAt(c.x, c.y, c.z - 1.0)
    if ground and ground + 1.0 - c.z > 0.03 then SetEntityCoordsNoOffset(ped, c.x, c.y, ground + 1.0, true, true, true) end
end

---------------------------------------------------------------- the snatch
local function blockControls()
    DisableAllControlActions(0)
    for _, control in ipairs({ 1, 2, 245, 249 }) do EnableControlAction(0, control, true) end   -- camera, chat, voice
end

-- returns a function that gives the animation progress of a ped, 0 to 1
local function phaseReader(ped, clip)
    local seen, done, started = nil, false, GetGameTimer()
    return function()
        if done then return 1.0 end
        local now = GetGameTimer()
        if IsEntityPlayingAnim(ped, ANIM_DICT, clip, 3) then
            seen = seen or now
            local phase = GetEntityAnimCurrentTime(ped, ANIM_DICT, clip)
            if phase > 0.001 then return math.min(phase, 1.0) end
            return now - seen > 200 and math.min((now - seen) / ANIM_MS, 1.0) or 0.0   -- time cannot be read: use the clock
        end
        if seen or now - started > 2500 then
            done = true
            return 1.0
        end
        return 0.0
    end
end

local function playRole(id, info, role)
    local ped, clip = PlayerPedId(), info.kind .. '_' .. role
    SetCurrentPedWeapon(ped, joaat('WEAPON_UNARMED'), true)
    -- the item already left the victim's inventory. Inventories that do not take the weapon off the ped themselves (qs, tgiann, codem) would leave it in the weapon wheel
    if role == 'victim' and info.moved then RemoveWeaponFromPed(ped, info.hash) end
    LockInventory('snatch', true)
    -- the scene itself moves the ped to its spot. Do not move the ped by hand here, that resets its pose
    local scene = NetworkCreateSynchronisedScene(info.x, info.y, sceneHeight(info, AnimData[info.kind]), 0.0, 0.0, info.h, 2, false, false, 1.0, 0.0, 1.0)
    NetworkAddPedToSynchronisedScene(ped, scene, ANIM_DICT, clip, 8.0, -4.0, 5, 0, 8.0, 0)
    NetworkStartSynchronisedScene(scene)
    local phase, deadline = phaseReader(ped, clip), GetGameTimer() + ANIM_MS + 1500
    while round == id and GetGameTimer() < deadline do
        blockControls()
        if phase() >= 0.985 then break end
        Wait(0)
    end
    NetworkStopSynchronisedScene(scene)
    Wait(0)
    if round == id then liftToGround(ped) end
    LockInventory('snatch', false)
    if not info.moved then return end
    if role == 'attacker' then
        TriggerServerEvent(EVENT .. 'finished')
    else
        RemoveWeaponFromPed(ped, info.hash)   -- the weapon is no longer theirs. The ped was set to unarmed above, so there is nothing to compare: just take it off
    end
end

RegisterNetEvent(EVENT .. 'start', function(info)
    local a, v = GetPlayerFromServerId(info.attacker), GetPlayerFromServerId(info.victim)
    if a == -1 or v == -1 or not loadDict() then return end
    local attacker, victim = GetPlayerPed(a), GetPlayerPed(v)
    if attacker == 0 or victim == 0 then return end
    local me = PlayerId()
    local mine = me == a or me == v
    -- only the two players of this snatch start a new round. Someone watching from 50 m away must not cancel the scene
    -- this player is in, nor a minigame or hold, because another pair nearby started theirs
    if mine then round = round + 1 end
    local id = round
    local function alive() return not stopped and (not mine or round == id) end
    if me == a then CreateThread(function() playRole(id, info, 'attacker') end)
    elseif me == v then CreateThread(function() playRole(id, info, 'victim') end) end
    runWeapon(alive, info, attacker, victim, phaseReader(attacker, info.kind .. '_attacker'), phaseReader(victim, info.kind .. '_victim'))
end)

---------------------------------------------------------------- minigame
local hold = 0                -- both players stand still until this number changes or a snatch starts

RegisterNetEvent(EVENT .. 'minigame', function(game)
    hold = hold + 1
    local id, startRound, t0 = hold, round, GetGameTimer()
    LockInventory('hold' .. id, true)
    Notify(Locale.press_key:format(Config.Minigame.KeyLabel), 'info', game.limit)
    SendNUIMessage({ bar = 'open', zone = game.zone, width = game.width, key = Config.Minigame.KeyLabel })
    local ms, hit
    while true do
        ms = math.min(GetGameTimer() - t0, game.limit)
        blockControls()
        local line = LinePosition(ms, game.speed)
        SendNUIMessage({ bar = 'line', line = line, left = 1.0 - ms / game.limit })
        -- the first 200 ms do not count, in case the key was already being pressed
        if ms > 200 and IsDisabledControlJustPressed(0, Config.Minigame.Control) then
            hit = math.abs(line - game.zone) <= game.width / 2
            TriggerServerEvent(EVENT .. 'answer', game.id, ms)
            break
        end
        if ms >= game.limit then
            hit = false
            TriggerServerEvent(EVENT .. 'answer', game.id, false)
            break
        end
        Wait(0)
    end
    SendNUIMessage({ bar = 'result', line = LinePosition(ms, game.speed), hit = hit })
    -- stay put until the server has decided, so nobody can run away in between
    local ended = GetGameTimer()
    while GetGameTimer() - ended < 2500 and round == startRound and hold == id do
        blockControls()
        Wait(0)
    end
    LockInventory('hold' .. id, false)
end)

RegisterNetEvent(EVENT .. 'hold', function(ms)
    hold = hold + 1
    local id, startRound, deadline = hold, round, GetGameTimer() + ms + 2500
    LockInventory('hold' .. id, true)
    while hold == id and round == startRound and GetGameTimer() < deadline do
        blockControls()
        Wait(0)
    end
    LockInventory('hold' .. id, false)
end)

RegisterNetEvent(EVENT .. 'release', function() hold = hold + 1 end)

---------------------------------------------------------------- who can be snatched from (used by client/target.lua and the command)
local allowed = not Config.Ace
RegisterNetEvent(EVENT .. 'allowed', function(state) allowed = state end)

function CanSnatch(ped)
    local me = PlayerPedId()
    if not allowed or ped == me or not IsPedAPlayer(ped) or IsEntityDead(ped) or IsEntityDead(me) then return false end
    if IsPedInAnyVehicle(ped, false) or IsPedInAnyVehicle(me, false) then return false end
    local hash = GetSelectedPedWeapon(ped)
    local group = GetWeapontypeGroup(hash)
    return WeaponKind(hash, group) ~= nil, group
end

function RequestSnatch(ped)
    local ok, group = CanSnatch(ped)
    if ok then TriggerServerEvent(EVENT .. 'request', GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped)), group) end
end

RegisterCommand(Config.Command, function()
    if not allowed then return Notify(Locale.not_allowed, 'error') end
    local c, closest, best = GetEntityCoords(PlayerPedId()), nil, Config.MaxDistance
    for _, id in ipairs(GetActivePlayers()) do
        local ped = GetPlayerPed(id)
        if ped ~= 0 and CanSnatch(ped) then
            local e = GetEntityCoords(ped)
            local distance = math.sqrt((e.x - c.x) ^ 2 + (e.y - c.y) ^ 2 + (e.z - c.z) ^ 2)
            if distance < best then closest, best = ped, distance end
        end
    end
    if not closest then return Notify(Locale.nobody) end
    RequestSnatch(closest)
end, false)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    stopped = true
    round = round + 1
    for object in pairs(props) do if DoesEntityExist(object) then DeleteEntity(object) end end
    RemoveAnimDict(ANIM_DICT)
end)

CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(500) end
    if Config.Ace then TriggerServerEvent(EVENT .. 'allowed') end
    TriggerEvent('chat:addSuggestion', '/' .. Config.Command, Locale.target_label)
    Wait(3000)
    if not loadDict() then print('[iquee_weapon_snatch] animations could not be loaded, check the stream folder') end   -- early, so the first snatch is not late
end)
