CJSFurnitureStorageBoost = CJSFurnitureStorageBoost or {}

local ORIGINAL_CAPACITY_PREFIX = "CJSFSB_OriginalCapacity_"
local APPLIED_CAPACITY_PREFIX = "CJSFSB_AppliedCapacity_"

local defaults = {
    Enabled = true,
    CapacityMultiplier = 200,
    MaxCapacity = 0,
    Debug = false,
}

local unpackArgs = unpack or table.unpack

local function option(key)
    local vars = SandboxVars and SandboxVars.CJSFurnitureStorageBoost
    if vars and vars[key] ~= nil then return vars[key] end
    return defaults[key]
end

local function debugLog(message)
    if option("Debug") then
        print("[CJS Furniture Storage Boost] " .. tostring(message))
    end
end

local function safeNumber(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback end
    return value
end

local function capacityMultiplier()
    local percent = safeNumber(option("CapacityMultiplier"), defaults.CapacityMultiplier)
    if percent < 100 then percent = 100 end
    return percent / 100
end

local function maxCapacity()
    local value = math.floor(safeNumber(option("MaxCapacity"), defaults.MaxCapacity))
    if value < 0 then return 0 end
    return value
end

local function call(object, methodName, ...)
    if not object then return nil end

    local args = { ... }
    local ok, result = pcall(function()
        return object[methodName](object, unpackArgs(args))
    end)

    if ok then return result end
    return nil
end

local function isExcludedWorldObject(object)
    if not object then return true end
    if instanceof(object, "IsoDeadBody") then return true end
    if instanceof(object, "IsoWorldInventoryObject") then return true end
    if instanceof(object, "IsoPlayer") then return true end
    if instanceof(object, "IsoZombie") then return true end

    return false
end

local function isExcludedContainerParent(parent)
    if not parent then return false end
    if instanceof(parent, "InventoryItem") then return true end
    if instanceof(parent, "IsoDeadBody") then return true end
    if instanceof(parent, "IsoPlayer") then return true end
    if instanceof(parent, "IsoZombie") then return true end

    return false
end

local function containerCount(object)
    local count = call(object, "getContainerCount")
    count = tonumber(count)
    if count and count > 0 then return math.floor(count) end

    local container = call(object, "getContainer")
    if container then return 1 end

    return 0
end

local function containerAt(object, index)
    local container = call(object, "getContainerByIndex", index)
    if container then return container end

    if index == 0 then
        return call(object, "getContainer")
    end

    return nil
end

local function containerLabel(container, index)
    local containerType = call(container, "getType")
    if containerType and containerType ~= "" then
        return tostring(index) .. ":" .. tostring(containerType)
    end

    return tostring(index)
end

local function targetCapacity(originalCapacity)
    local target = math.floor((originalCapacity * capacityMultiplier()) + 0.5)
    local cap = maxCapacity()

    if cap > 0 and target > cap then
        target = cap
    end

    if target < originalCapacity then
        target = originalCapacity
    end

    return target
end

local function shouldBoostContainer(object, container)
    if isExcludedWorldObject(object) then return false end
    if not container then return false end

    local parent = call(container, "getParent")
    if isExcludedContainerParent(parent) then return false end

    return true
end

local function boostContainer(object, container, index)
    if not shouldBoostContainer(object, container) then return false end

    local currentCapacity = call(container, "getCapacity")
    currentCapacity = tonumber(currentCapacity)
    if not currentCapacity or currentCapacity <= 0 then return false end

    local modData = call(object, "getModData")
    if not modData then return false end

    local key = ORIGINAL_CAPACITY_PREFIX .. tostring(index)
    local originalCapacity = tonumber(modData[key])
    if not originalCapacity or originalCapacity <= 0 then
        originalCapacity = currentCapacity
        modData[key] = originalCapacity
    end

    local boostedCapacity = targetCapacity(originalCapacity)
    if boostedCapacity == currentCapacity then return false end

    call(container, "setCapacity", boostedCapacity)
    modData[APPLIED_CAPACITY_PREFIX .. tostring(index)] = boostedCapacity

    debugLog(
        "Boosted " .. containerLabel(container, index) ..
        " capacity " .. tostring(currentCapacity) ..
        " -> " .. tostring(boostedCapacity) ..
        " (original " .. tostring(originalCapacity) .. ")"
    )

    return true
end

local function boostObject(object)
    if not option("Enabled") then return 0 end
    if isExcludedWorldObject(object) then return 0 end

    local count = containerCount(object)
    if count <= 0 then return 0 end

    local changed = 0
    for index = 0, count - 1 do
        local container = containerAt(object, index)
        if boostContainer(object, container, index) then
            changed = changed + 1
        end
    end

    return changed
end

local function processObjectList(objects, seen)
    local changed = 0
    if not objects then return changed end

    for index = 0, objects:size() - 1 do
        local object = objects:get(index)
        if object and not seen[object] then
            seen[object] = true
            changed = changed + boostObject(object)
        end
    end

    return changed
end

local function processSquare(square)
    if not square or not option("Enabled") then return 0 end

    local seen = {}
    local changed = 0
    changed = changed + processObjectList(call(square, "getObjects"), seen)
    changed = changed + processObjectList(call(square, "getSpecialObjects"), seen)

    return changed
end

local function onLoadGridSquare(square)
    processSquare(square)
end

local function onObjectAdded(object)
    boostObject(object)
end

local function onGameStart()
    debugLog(
        "Initialized: Enabled=" .. tostring(option("Enabled")) ..
        ", CapacityMultiplier=" .. tostring(option("CapacityMultiplier")) ..
        ", MaxCapacity=" .. tostring(option("MaxCapacity"))
    )
end

if Events.LoadGridsquare then Events.LoadGridsquare.Add(onLoadGridSquare) end
if Events.OnObjectAdded then Events.OnObjectAdded.Add(onObjectAdded) end
if Events.OnGameStart then Events.OnGameStart.Add(onGameStart) end
if Events.OnServerStarted then Events.OnServerStarted.Add(onGameStart) end
