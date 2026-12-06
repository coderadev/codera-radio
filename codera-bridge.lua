Bridge = {}

local function active(resource)
    local state = GetResourceState(resource)
    return state == 'started' or state == 'starting'
end

Bridge.IsActive = active

local forced = GetConvar('codera:framework', 'auto')

if forced ~= 'auto' and forced ~= '' then
    Bridge.Framework = forced
else
    for _, entry in ipairs({ { 'qbx_core', 'qbx' }, { 'qb-core', 'qb' }, { 'es_extended', 'esx' } }) do
        if active(entry[1]) then
            Bridge.Framework = entry[2]
            break
        end
    end
end

Bridge.IsQB = Bridge.Framework == 'qb' or Bridge.Framework == 'qbx'
Bridge.Inventory = active('ox_inventory') and 'ox' or nil

local core

function Bridge.Core()
    if core then return core end

    if Bridge.Framework == 'qb' then
        core = exports['qb-core']:GetCoreObject()
    elseif Bridge.Framework == 'esx' then
        core = exports.es_extended:getSharedObject()
    elseif Bridge.Framework == 'qbx' and active('qb-core') then
        local ok, obj = pcall(function() return exports['qb-core']:GetCoreObject() end)
        core = ok and obj or false
    end

    return core or nil
end
