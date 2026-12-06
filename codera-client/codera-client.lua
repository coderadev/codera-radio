function Bridge.Notify(message, kind, duration)
    if Bridge.IsActive('notify') then
        exports['notify']:Notify(message, kind, duration)
    elseif Bridge.IsActive('ox_lib') then
        TriggerEvent('ox_lib:notify', { description = message, type = kind, duration = duration })
    elseif Bridge.Framework == 'esx' then
        Bridge.Core().ShowNotification(message, kind, duration)
    elseif Bridge.Core() then
        Bridge.Core().Functions.Notify(message, kind, duration)
    end
end

local open = false
local powered = false
local frequency = tonumber(GetResourceKvpString('radio_frequency') or '') or Config.MinFrequency
local volume = tonumber(GetResourceKvpString('radio_volume') or '') or Config.Volume.default
local loud = false
local talking = false
local prop = nil
local speakerSubmix = nil
local loudVoices = {}

local function sound(name)
    if not Config.Sounds.enabled then return end
    local entry = Config.Sounds[name]
    if type(entry) ~= 'table' then return end
    SendNUIMessage({ action = 'sound', file = entry[1], volume = (entry[2] or 0.5) * (tonumber(Config.Sounds.master) or 1.0) })
end

local function notify(kind, message, style)
    if Config.Notify and Config.Notify[kind] then Bridge.Notify(message, style or 'inform') end
end

local function hasRadio()
    if GetResourceState('ox_inventory') == 'started' then
        return (exports.ox_inventory:Search('count', Config.Item) or 0) > 0
    end
    return true
end

local function state()
    return {
        powered = powered,
        frequency = frequency,
        volume = volume,
        loud = loud,
        brand = Config.Brand,
        min = Config.MinFrequency,
        max = Config.MaxFrequency,
        keys = Config.Keys,
        legend = Config.Legend,
        loudEnabled = Config.Loudspeaker.enabled,
    }
end

local function push(action, extra)
    local payload = state()
    payload.action = action
    for k, v in pairs(extra or {}) do payload[k] = v end
    SendNUIMessage(payload)
end

local function applyVolume()
    exports['pma-voice']:setRadioVolume(volume)
end

local function micClicks()
    if Config.ReplaceMicClicks then
        exports['pma-voice']:setMicClickOnVolume(0.0)
        exports['pma-voice']:setMicClickOffVolume(0.0)
    end
end

local function holdProp(enable)
    local ped = PlayerPedId()
    if enable and Config.HoldProp.enabled then
        if prop then return end
        local hp = Config.HoldProp
        lib.requestModel(hp.model)
        lib.requestAnimDict(hp.dict)
        prop = CreateObject(joaat(hp.model), GetEntityCoords(ped), true, true, false)
        AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, hp.bone), hp.offset.x, hp.offset.y, hp.offset.z,
            hp.rotation.x, hp.rotation.y, hp.rotation.z, true, false, false, false, 2, true)
        SetModelAsNoLongerNeeded(joaat(hp.model))
        local held = prop
        CreateThread(function()
            while prop == held do
                ped = PlayerPedId()
                if not talking and not IsEntityPlayingAnim(ped, hp.dict, hp.anim, 3) then
                    TaskPlayAnim(ped, hp.dict, hp.anim, 3.0, 3.0, -1, hp.flag or 49, 0, false, false, false)
                end
                Wait(250)
            end
        end)
    elseif not enable and prop then
        DeleteEntity(prop)
        prop = nil
        StopAnimTask(ped, Config.HoldProp.dict, Config.HoldProp.anim, 3.0)
    end
end

local function powerOff(silent)
    if not powered then return end
    powered = false
    loud = false
    TriggerServerEvent('radio:server:off')
    if not silent then
        sound('powerOff')
        notify('off', 'Radio turned off.')
    end
    if open then push('state') end
end

local function tune(freq)
    local ok, result = lib.callback.await('radio:server:join', false, freq)
    if ok then
        frequency = result
        powered = true
        if Config.RememberFrequency then SetResourceKvp('radio_frequency', tostring(frequency)) end
        applyVolume()
        micClicks()
        sound('joined')
        notify('joined', ('Joined radio frequency %.1f MHz.'):format(frequency), 'success')
        if open then push('state') end
        return true
    end
    sound('denied')
    notify('denied', result or 'Unable to join that frequency.', 'error')
    if open then push('state', { error = result or 'Unable to join.' }) end
    return false
end

local function powerOn()
    if powered then return end
    if not hasRadio() then return end
    sound('powerOn')
    tune(frequency)
end

local typing = false

local function setKeepInput()
    SetNuiFocusKeepInput(open and Config.AllowMovement and not typing)
end

local function openRadio()
    if open then return end
    if not hasRadio() then return end
    open = true
    typing = false
    SetNuiFocus(true, true)
    setKeepInput()
    holdProp(true)
    sound('open')
    push('open', { movement = Config.AllowMovement })
    CreateThread(function()
        while open do
            if Config.AllowMovement and not typing then
                for _, control in ipairs(Config.BlockedControls or {}) do DisableControlAction(0, control, true) end
            end
            Wait(0)
        end
    end)
end

local function closeRadio()
    if not open then return end
    open = false
    typing = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    holdProp(false)
    sound('close')
    SendNUIMessage({ action = 'close' })
end

exports('useRadio', function() openRadio() end)
exports('IsOpen', function() return open end)
exports('IsPowered', function() return powered end)
exports('Frequency', function() return powered and frequency or nil end)

RegisterNetEvent('radio:client:open', openRadio)

RegisterCommand(Config.Command, function()
    if open then closeRadio() else openRadio() end
end, false)
RegisterKeyMapping(Config.Command, 'Open Radio', 'keyboard', Config.OpenKey)

RegisterNUICallback('close', function(_, cb)
    closeRadio()
    cb('ok')
end)

RegisterNUICallback('power', function(_, cb)
    if powered then powerOff() else powerOn() end
    cb('ok')
end)

RegisterNUICallback('tune', function(data, cb)
    local freq = tonumber(data and data.frequency)
    if not freq then sound('denied') return cb('ok') end
    if not powered then
        frequency = math.floor(freq * 10 + 0.5) / 10
        powerOn()
    else
        tune(freq)
    end
    cb('ok')
end)

RegisterNUICallback('typing', function(data, cb)
    typing = data and data.typing == true
    setKeepInput()
    cb('ok')
end)

RegisterNUICallback('key', function(_, cb)
    sound('tune')
    cb('ok')
end)

RegisterNUICallback('volume', function(data, cb)
    local delta = tonumber(data and data.delta) or 0
    volume = math.max(0, math.min(100, volume + delta * Config.Volume.step))
    SetResourceKvp('radio_volume', tostring(volume))
    applyVolume()
    sound('volume')
    push('state')
    cb('ok')
end)

RegisterNUICallback('mute', function(_, cb)
    volume = volume > 0 and 0 or Config.Volume.default
    SetResourceKvp('radio_volume', tostring(volume))
    applyVolume()
    sound('volume')
    push('state')
    cb('ok')
end)

RegisterNUICallback('loudspeaker', function(_, cb)
    if Config.Loudspeaker.enabled and powered then
        loud = not loud
        TriggerServerEvent('radio:server:loudspeaker', loud)
        sound('loudspeaker')
        push('state')
    end
    cb('ok')
end)

RegisterNetEvent('radio:client:forceOff', function()
    powerOff(true)
    closeRadio()
end)

AddEventHandler('pma-voice:radioActive', function(active)
    talking = active == true
    if not powered then return end
    sound(active and 'talkStart' or 'talkEnd')
    if open then push('state', { tx = active }) end
end)

RegisterNetEvent('pma-voice:setTalkingOnRadio', function(talker, talking)
    if not powered or talker == GetPlayerServerId(PlayerId()) then return end
    sound(talking and 'receiveStart' or 'receiveEnd')
    if open then push('state', { rx = talking }) end
end)

RegisterNetEvent('radio:client:loudTargets', function(list)
    for _, id in ipairs(list or {}) do
        MumbleAddVoiceTargetPlayerByServerId(Config.VoiceTarget, id)
    end
end)

local function ensureSubmix()
    if speakerSubmix then return speakerSubmix end
    speakerSubmix = CreateAudioSubmix('RadioLoudspeaker')
    SetAudioSubmixEffectRadioFx(speakerSubmix, 0)
    SetAudioSubmixEffectParamInt(speakerSubmix, 0, joaat('default'), 1)
    SetAudioSubmixEffectParamFloat(speakerSubmix, 0, joaat('freq_low'), 400.0)
    SetAudioSubmixEffectParamFloat(speakerSubmix, 0, joaat('freq_hi'), 4500.0)
    SetAudioSubmixEffectParamFloat(speakerSubmix, 0, joaat('fudge'), 2.0)
    AddAudioSubmixOutput(speakerSubmix, 0)
    return speakerSubmix
end

RegisterNetEvent('radio:client:loudVoice', function(talker, talking)
    if talking then
        loudVoices[talker] = true
        MumbleSetVolumeOverrideByServerId(talker, Config.Loudspeaker.volume)
        MumbleSetSubmixForServerId(talker, ensureSubmix())
    elseif loudVoices[talker] then
        loudVoices[talker] = nil
        MumbleSetVolumeOverrideByServerId(talker, -1.0)
        MumbleSetSubmixForServerId(talker, -1)
    end
end)

RegisterNetEvent('radio:client:setting', function(key, value)
    if type(key) ~= 'string' then return end
    local node, parts = Config, {}
    for part in key:gmatch('[^%.]+') do parts[#parts + 1] = part end
    for i = 1, #parts - 1 do node = node[parts[i]] if type(node) ~= 'table' then return end end
    node[parts[#parts]] = value
    if open then push('state') end
end)

CreateThread(function()
    Wait(2500)
    TriggerServerEvent('radio:server:requestSettings')
    while true do
        Wait(1000)
        if powered then
            if Config.TurnOffWhenDead and (IsEntityDead(PlayerPedId()) or LocalPlayer.state.isDead) then powerOff() end
            if not hasRadio() then
                powerOff(true)
                closeRadio()
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if open then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
    if prop then DeleteEntity(prop) end
    if powered then exports['pma-voice']:setRadioChannel(0) end
    for talker in pairs(loudVoices) do
        MumbleSetVolumeOverrideByServerId(talker, -1.0)
        MumbleSetSubmixForServerId(talker, -1)
    end
end)
