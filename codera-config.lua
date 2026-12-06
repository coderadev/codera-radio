Config = {}

Config.Item = 'radio'
Config.Command = 'radio'
Config.OpenKey = 'F6'
Config.Brand = 'CODERA DEV RADIO'

Config.MinFrequency = 1.0
Config.MaxFrequency = 999.9
Config.RememberFrequency = true

Config.Volume = {
    default = 60,
    step = 5,
}

Config.Locked = {
    enabled = true,
    from = 1.0,
    to = 10.9,
    node = 'radio.encrypted',
    jobs = { police = true, sheriff = true, state = true, ambulance = true },
    requireDuty = true,
}

Config.Loudspeaker = {
    enabled = true,
    range = 4.0,
    volume = 0.55,
}

Config.TurnOffWithoutItem = true
Config.ItemCheckInterval = 2000
Config.TurnOffWhenDead = false
Config.ReplaceMicClicks = true
Config.VoiceTarget = 1

Config.HoldProp = {
    enabled = true,
    model = 'prop_cs_hand_radio',
    bone = 57005,
    offset = vec3(0.14, 0.01, -0.02),
    rotation = vec3(110.0, 120.0, -15.0),
    dict = 'cellphone@',
    anim = 'cellphone_text_read_base',
    flag = 49,
}

Config.Notify = {
    joined = true,
    off = true,
    denied = true,
}

Config.AllowMovement = true
Config.BlockedControls = { 1, 2, 24, 25, 37, 38, 44, 45, 46, 47, 51, 54, 58, 68, 69, 70, 86, 91, 92, 106, 114, 140, 141, 142, 143, 157, 158, 159, 160, 161, 162, 163, 164, 165, 199, 200, 257, 263, 264, 330, 331 }

Config.Keys = {
    power = 'E',
    loudspeaker = 'L',
    volumeDown = '[',
    volumeUp = ']',
}

Config.Legend = {
    { key = 'E', label = 'POWER' },
    { key = 'L', label = 'LOUDSPEAKER' },
    { key = '[', second = ']', label = 'VOLUME' },
    { key = 'ESC', label = 'CLOSE' },
}

Config.Sounds = {
    enabled = true,
    master = 1.0,
    open = { 'codera-click-on.ogg', 0.45 },
    close = { 'codera-click-off.ogg', 0.15 },
    powerOn = { 'codera-power.ogg', 0.4 },
    powerOff = { 'codera-click-off.ogg', 0.2 },
    tune = { 'codera-click-on.ogg', 0.25 },
    joined = { 'codera-click-on.ogg', 0.5 },
    denied = { 'codera-click-off.ogg', 0.25 },
    volume = { 'codera-click-on.ogg', 0.3 },
    loudspeaker = { 'codera-click-on.ogg', 0.45 },
    talkStart = { 'codera-click-on.ogg', 0.5 },
    talkEnd = { 'codera-click-off.ogg', 0.2 },
    receiveStart = { 'codera-click-on.ogg', 0.5 },
    receiveEnd = { 'codera-click-off.ogg', 0.2 },
}
