local fw = Bridge.Framework

local function getPlayer(src)
    src = tonumber(src)
    if not src then return nil end

    if fw == 'qbx' then
        return exports.qbx_core:GetPlayer(src)
    elseif fw == 'qb' then
        return Bridge.Core().Functions.GetPlayer(src)
    elseif fw == 'esx' then
        return Bridge.Core().GetPlayerFromId(src)
    end
end

function Bridge.GetJob(src)
    local player = getPlayer(src)
    if not player then return nil end

    if fw == 'esx' then
        local job = player.job
        return { name = job.name, type = job.type, onDuty = job.onDuty == nil and true or job.onDuty }
    end

    local job = player.PlayerData.job
    return { name = job.name, type = job.type, onDuty = job.onduty == true }
end

function Bridge.GetItemCount(src, item)
    if Bridge.Inventory == 'ox' then
        return exports.ox_inventory:GetItemCount(src, item) or 0
    end

    local player = getPlayer(src)
    if not player then return 0 end

    if fw == 'esx' then
        local entry = player.getInventoryItem(item)
        return entry and entry.count or 0
    end

    local total = 0
    for _, entry in pairs(player.PlayerData.items or {}) do
        if entry.name == item then total = total + (entry.amount or entry.count or 0) end
    end
    return total
end

local powered = {}
local speakers = {}
local lastListeners = {}

local function round(freq)
    freq = tonumber(freq)
    if not freq then return nil end
    return math.floor(freq * 10 + 0.5) / 10
end

local function inLockedBand(freq)
    local lock = Config.Locked
    return lock.enabled and freq >= lock.from and freq <= lock.to
end

local function canUseLocked(src)
    local lock = Config.Locked
    if GetResourceState('adminmenu') == 'started' then
        local ok, allowed = pcall(function() return exports.adminmenu:Can(src, lock.node) end)
        if ok and allowed then return true end
    end
    local job = Bridge.GetJob(src)
    if not job or not lock.jobs[job.name] then return false end
    if lock.requireDuty and job.onDuty == false then return false end
    return true
end

local function hasRadio(src)
    return Bridge.GetItemCount(src, Config.Item) > 0
end

local function setChannel(src, freq)
    exports['pma-voice']:setPlayerRadio(src, freq)
end

local function turnOff(src)
    if powered[src] then
        setChannel(src, 0)
        powered[src] = nil
    end
    speakers[src] = nil
end

lib.callback.register('radio:server:join', function(src, freq)
    freq = round(freq)
    if not freq or freq < Config.MinFrequency or freq > Config.MaxFrequency then return false, 'Invalid frequency.' end
    if not hasRadio(src) then return false, 'You need a radio.' end
    if inLockedBand(freq) and not canUseLocked(src) then return false, 'This frequency is encrypted.' end
    setChannel(src, freq)
    powered[src] = freq
    return true, freq
end)

RegisterNetEvent('radio:server:off', function()
    turnOff(source)
end)

RegisterNetEvent('radio:server:loudspeaker', function(state)
    local src = source
    speakers[src] = Config.Loudspeaker.enabled and state == true and powered[src] ~= nil or nil
end)

local function nearby(origin, range)
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        local ped = GetPlayerPed(id)
        if ped ~= 0 and #(GetEntityCoords(ped) - origin) <= range then list[#list + 1] = id end
    end
    return list
end

RegisterNetEvent('pma-voice:setTalkingOnRadio', function(talking)
    local src = source
    if not Config.Loudspeaker.enabled then return end
    if not talking then
        for _, id in ipairs(lastListeners[src] or {}) do TriggerClientEvent('radio:client:loudVoice', id, src, false) end
        lastListeners[src] = nil
        return
    end
    local channel = Player(src).state.radioChannel
    if not channel or channel <= 0 then return end
    local listeners, seen = {}, { [src] = true }
    for speaker in pairs(speakers) do
        if speaker ~= src and Player(speaker).state.radioChannel == channel then
            local ped = GetPlayerPed(speaker)
            if ped ~= 0 then
                for _, id in ipairs(nearby(GetEntityCoords(ped), Config.Loudspeaker.range)) do
                    if not seen[id] and Player(id).state.radioChannel ~= channel then
                        seen[id] = true
                        listeners[#listeners + 1] = id
                    end
                end
            end
        end
    end
    if #listeners == 0 then return end
    lastListeners[src] = listeners
    TriggerClientEvent('radio:client:loudTargets', src, listeners)
    for _, id in ipairs(listeners) do TriggerClientEvent('radio:client:loudVoice', id, src, true) end
end)

local function addChecks()
    local lock = Config.Locked
    if not lock.enabled then return end
    for k = math.floor(lock.from * 10 + 0.5), math.floor(lock.to * 10 + 0.5) do
        exports['pma-voice']:addChannelCheck(k / 10, function(source) return canUseLocked(source) end)
    end
end

local function removeChecks(from, to)
    for k = math.floor(from * 10 + 0.5), math.floor(to * 10 + 0.5) do
        pcall(function() exports['pma-voice']:removeChannelCheck(k / 10) end)
    end
end

local function registerUsable()
    if Bridge.Inventory == 'ox' then return end
    local core = Bridge.Core()
    if not core then return end
    local use = function(source) TriggerClientEvent('radio:client:open', source) end
    if Bridge.Framework == 'esx' and core.RegisterUsableItem then
        core.RegisterUsableItem(Config.Item, use)
    elseif core.Functions and core.Functions.CreateUseableItem then
        core.Functions.CreateUseableItem(Config.Item, use)
    elseif Bridge.Framework == 'qbx' then
        pcall(function() exports.qbx_core:CreateUseableItem(Config.Item, use) end)
    end
end

local SETTINGS = {
    { key = 'Brand', label = 'Radio brand text', type = 'text' },
    { key = 'MinFrequency', label = 'Lowest frequency', type = 'number', min = 0.1, max = 9999 },
    { key = 'MaxFrequency', label = 'Highest frequency', type = 'number', min = 1, max = 9999 },
    { key = 'Locked.enabled', label = 'Lock a frequency band to jobs', type = 'bool' },
    { key = 'Locked.from', label = 'Locked band starts at', type = 'number', min = 0.1, max = 9999 },
    { key = 'Locked.to', label = 'Locked band ends at', type = 'number', min = 0.1, max = 9999 },
    { key = 'Locked.jobs', label = 'Jobs that can use the locked band (JSON)', type = 'json' },
    { key = 'Locked.requireDuty', label = 'Locked band needs job duty', type = 'bool' },
    { key = 'Loudspeaker.enabled', label = 'Enable loudspeaker', type = 'bool' },
    { key = 'Loudspeaker.range', label = 'Loudspeaker range (metres)', type = 'number', min = 1, max = 30 },
    { key = 'Loudspeaker.volume', label = 'Loudspeaker volume (0-1)', type = 'number', min = 0, max = 1 },
    { key = 'TurnOffWithoutItem', label = 'Turn radio off when the item is gone', type = 'bool' },
    { key = 'TurnOffWhenDead', label = 'Turn radio off when downed', type = 'bool' },
    { key = 'ReplaceMicClicks', label = 'Use GTA squelch instead of mic clicks', type = 'bool' },
    { key = 'Sounds.enabled', label = 'Play radio sounds', type = 'bool' },
    { key = 'Sounds.master', label = 'Radio sound volume (0-2)', type = 'number', min = 0, max = 2 },
    { key = 'Notify.joined', label = 'Notify when joining a frequency', type = 'bool' },
    { key = 'Notify.off', label = 'Notify when the radio turns off', type = 'bool' },
    { key = 'Notify.denied', label = 'Notify when a frequency is refused', type = 'bool' },
    { key = 'AllowMovement', label = 'Players can walk while the radio is open', type = 'bool' },
}

local function readPath(path)
    local node = Config
    for part in path:gmatch('[^%.]+') do
        if type(node) ~= 'table' then return nil end
        node = node[part]
    end
    return node
end

local function writePath(path, value)
    local node, last = Config, nil
    local parts = {}
    for part in path:gmatch('[^%.]+') do parts[#parts + 1] = part end
    for i = 1, #parts - 1 do node = node[parts[i]] end
    last = parts[#parts]
    node[last] = value
end

local function applySetting(key, value)
    if value == nil then return end
    local wasLock = key:find('^Locked') and { from = Config.Locked.from, to = Config.Locked.to } or nil
    writePath(key, value)
    if wasLock then
        removeChecks(wasLock.from, wasLock.to)
        addChecks()
    end
    TriggerClientEvent('radio:client:setting', -1, key, value)
end

local function registerSettings()
    local fields = {}
    for _, field in ipairs(SETTINGS) do
        local copy = {}
        for k, v in pairs(field) do copy[k] = v end
        copy.default = readPath(field.key)
        fields[#fields + 1] = copy
    end
    local ok, current = pcall(function() return exports.adminmenu:RegisterSettings({ title = 'Radio', fields = fields }) end)
    if ok and type(current) == 'table' then
        for key, value in pairs(current) do applySetting(key, value) end
    end
    pcall(function()
        exports.adminmenu:RegisterNodes({
            { node = Config.Locked.node, label = 'Use Encrypted Radio Frequencies', group = 'Radio', scope = 'job' },
        })
    end)
end

AddEventHandler('adminmenu:settingChanged', function(resource, key, value)
    if resource == GetCurrentResourceName() then applySetting(key, value) end
end)

AddEventHandler('onResourceStart', function(resource)
    if resource == 'adminmenu' then SetTimeout(500, registerSettings) end
end)

RegisterNetEvent('radio:server:requestSettings', function()
    local src = source
    for _, field in ipairs(SETTINGS) do TriggerClientEvent('radio:client:setting', src, field.key, readPath(field.key)) end
end)

CreateThread(function()
    while GetResourceState('pma-voice') ~= 'started' do Wait(500) end
    addChecks()
    registerUsable()
    if GetResourceState('adminmenu') == 'started' then registerSettings() end
    while true do
        Wait(Config.ItemCheckInterval)
        if Config.TurnOffWithoutItem then
            for src in pairs(powered) do
                if not GetPlayerName(src) then
                    powered[src], speakers[src] = nil, nil
                elseif not hasRadio(src) then
                    turnOff(src)
                    TriggerClientEvent('radio:client:forceOff', src)
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    powered[src], speakers[src], lastListeners[src] = nil, nil, nil
end)
