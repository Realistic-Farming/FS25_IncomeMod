-- im111_world.lua - the farm side of the engine for IM111-farm_deleted_drops_loan_test.lua.
-- Read from the decompiled game scripts:
--   * MessageCenter:publish calls callback(callbackTarget, ...) for every subscriber, and
--     unsubscribe(messageType, callbackTarget) removes that target's subscriptions.
--   * FarmManager:destroyFarm(farmId) (multiplayer): the farm is deleted and taken out of the
--     farm list and the id map FIRST, then FARM_DELETED is published with the farm id.
--   * FarmManager:findNextFarmId returns the lowest id from 1 that no farm uses, so a new
--     farm takes the id of a deleted one.
-- A Time Guard stand-in records the interest accruals registered and dropped.
-- Nothing here is a mod file.

MessageType = { FARM_DELETED = 11, FARM_CREATED = 12 }

g_messageCenter = {
    subscribers = {},
    subscribe = function(self, messageType, callback, callbackTarget)
        self.subscribers[messageType] = self.subscribers[messageType] or {}
        table.insert(self.subscribers[messageType], { callback = callback, callbackTarget = callbackTarget })
    end,
    unsubscribe = function(self, messageType, callbackTarget)
        local list = self.subscribers[messageType]
        if list == nil then return end
        for i = #list, 1, -1 do
            if list[i].callbackTarget == callbackTarget then table.remove(list, i) end
        end
    end,
    unsubscribeAll = function(self, callbackTarget)
        for t in pairs(self.subscribers) do self:unsubscribe(t, callbackTarget) end
    end,
    publish = function(self, messageType, ...)
        local list = self.subscribers[messageType]
        if list == nil then return end
        local i = 1
        while list[i] ~= nil do
            local info = list[i]
            info.callback(info.callbackTarget, ...)
            i = i + 1
        end
    end,
}

Im111World = {}

function Im111World.newFarmManager(ids)
    local fm = { farms = {}, farmIdToFarm = {}, mergedFarms = {} }
    function fm:getFarmById(id) return self.farmIdToFarm[id] end
    function fm:add(id)
        local farm = { farmId = id }
        table.insert(self.farms, farm)
        self.farmIdToFarm[id] = farm
        return farm
    end
    function fm:findNextFarmId()
        for i = 1, 8 do
            if self.farmIdToFarm[i] == nil then return i end
        end
        return nil
    end
    function fm:createFarm()
        local farm = self:add(self:findNextFarmId())
        g_messageCenter:publish(MessageType.FARM_CREATED, farm.farmId)
        return farm
    end
    -- The engine's order: out of the list and the map first, then the message.
    function fm:destroyFarm(farmId)
        local farm = self.farmIdToFarm[farmId]
        if farm == nil then return end
        self.farmIdToFarm[farmId] = nil
        for i = #self.farms, 1, -1 do
            if self.farms[i].farmId == farmId then table.remove(self.farms, i) end
        end
        g_messageCenter:publish(MessageType.FARM_DELETED, farmId)
    end
    for _, id in ipairs(ids or {}) do fm:add(id) end
    return fm
end

function Im111World.newTimeGuard()
    local tg = { registered = {}, unregistered = {} }
    function tg:registerAccrual(id, _spec)
        self.registered[#self.registered + 1] = id
        return true
    end
    function tg:unregisterAccrual(id) self.unregistered[#self.unregistered + 1] = id end
    function tg:wasUnregistered(id)
        for _, v in ipairs(self.unregistered) do if v == id then return true end end
        return false
    end
    return tg
end
