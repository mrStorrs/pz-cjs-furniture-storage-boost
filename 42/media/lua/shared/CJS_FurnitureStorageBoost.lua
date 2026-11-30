CJSFurnitureStorageBoost = CJSFurnitureStorageBoost or {}

local ORIGINAL_CAPACITY_PREFIX = "CJSFSB_OriginalCapacity_"
local APPLIED_CAPACITY_PREFIX = "CJSFSB_AppliedCapacity_"
local OVERRIDE_CAPACITY_PREFIX = "CJSFSB_OverrideCapacity_"
local ITEM_CONTAINER_INDEX = "item"

local defaults = {
    Enabled = true,
    StackableCapacity = 100,
    TallCapacity = 300,
    StandardCapacity = 150,
    VehicleTrunkMinimumCapacity = 150,
    VehicleTrunkMultiplier = 200,
    CapacityOverrides = "",
    Debug = false,
}

local unpackArgs = unpack or table.unpack
local methodsPatched = false
local originalGetCapacityMethod = nil
local capacityOverrideCacheRaw = nil
local capacityOverrideCache = nil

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

local function capacityOption(key)
    local value = math.floor(safeNumber(option(key), defaults[key]))
    if value < 1 then return 1 end
    return value
end

local function capacityMultiplierOption(key)
    local percent = math.floor(safeNumber(option(key), defaults[key]))
    if percent < 1 then percent = 1 end
    return percent / 100
end

local function trim(value)
    return tostring(value or ""):match("^%s*(.-)%s*$")
end

local function normalizedKey(value)
    value = trim(value)
    if value == "" then return nil end
    return string.lower(value)
end

local function capacityOverrides()
    local raw = tostring(option("CapacityOverrides") or "")
    if capacityOverrideCache and capacityOverrideCacheRaw == raw then
        return capacityOverrideCache
    end

    local overrides = {}
    for entry in string.gmatch(raw, "[^,]+") do
        local key, capacity = string.match(entry, "^%s*([^=:]+)%s*[=:]%s*(%d+)%s*$")
        key = normalizedKey(key)
        capacity = tonumber(capacity)

        if key and capacity and capacity > 0 then
            overrides[key] = math.floor(capacity)
        else
            debugLog("Ignored invalid capacity override entry: " .. tostring(entry))
        end
    end

    capacityOverrideCacheRaw = raw
    capacityOverrideCache = overrides
    return overrides
end

local function call(object, methodName, ...)
    if not object then return nil end

    local args = { ... }
    local ok, result = pcall(function()
        if not object[methodName] then return nil end
        return object[methodName](object, unpackArgs(args))
    end)

    if ok then return result end
    return nil
end

local function wrapMethod(class, methodName, wrapper)
    if not (__classmetatables and class) then return false end

    local metatable = __classmetatables[class]
    if not (metatable and metatable.__index) then return false end

    local original = metatable.__index[methodName]
    if not original then return false end

    metatable.__index[methodName] = wrapper(original)
    return true
end

local function isExcludedWorldObject(object)
    if not object then return true end
    if instanceof(object, "BaseVehicle") then return true end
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

local function hasValue(value)
    return value ~= nil and value ~= false and tostring(value) ~= ""
end

local function containerItemFor(container, parent)
    local item = call(container, "getContainingItem")
    if item then return item end

    if parent and instanceof(parent, "InventoryItem") then
        return parent
    end

    if parent and instanceof(parent, "IsoWorldInventoryObject") then
        return call(parent, "getItem")
    end

    return nil
end

local function itemContainer(item)
    if not (item and instanceof(item, "InventoryContainer")) then return nil end

    return call(item, "getItemContainer") or call(item, "getInventory")
end

local function itemScript(item)
    local script = call(item, "getScriptItem")
    if script then return script end

    local fullType = call(item, "getFullType")
    if fullType and ScriptManager and ScriptManager.instance then
        return call(ScriptManager.instance, "getItem", fullType)
    end

    return nil
end

local function isWearableContainerItem(item)
    if not item then return true end

    if hasValue(call(item, "getBodyLocation")) then return true end
    if hasValue(call(item, "canBeEquipped")) then return true end

    local script = itemScript(item)
    if hasValue(call(script, "getBodyLocation")) then return true end
    if hasValue(call(script, "getCanBeEquipped")) then return true end

    return false
end

local function shouldBoostContainerItem(item)
    if not itemContainer(item) then return false end
    if isWearableContainerItem(item) then return false end

    return true
end

local function overrideCapacityForItem(item)
    if not shouldBoostContainerItem(item) then return nil end

    local modData = call(item, "getModData")
    if not modData then return nil end

    local capacity = tonumber(modData[OVERRIDE_CAPACITY_PREFIX .. ITEM_CONTAINER_INDEX])
    if capacity and capacity > 0 then
        return capacity
    end

    return nil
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

local function addKey(keys, value)
    if hasValue(value) then
        keys[#keys + 1] = tostring(value)
    end
end

local function capacityOverrideForKeys(keys)
    local overrides = capacityOverrides()
    for _, key in ipairs(keys) do
        local capacity = overrides[normalizedKey(key)]
        if capacity then
            return capacity, "override:" .. tostring(key)
        end
    end

    return nil
end

local function matchingContainerIndex(parent, container)
    if not (parent and container) then return nil end

    local count = containerCount(parent)
    if count <= 0 then return nil end

    for index = 0, count - 1 do
        if containerAt(parent, index) == container then
            return index
        end
    end

    return nil
end

local function objectSprite(object)
    return call(object, "getSprite")
end

local function objectSpriteName(object)
    local sprite = objectSprite(object)
    return call(sprite, "getName")
end

local function objectProperties(object)
    local sprite = objectSprite(object)
    return call(sprite, "getProperties") or call(object, "getProperties")
end

local function objectPropertyValue(object, key)
    local properties = objectProperties(object)
    if not properties then return nil end

    return properties:get(key)
end

local function objectPropertyIs(object, key)
    local properties = objectProperties(object)
    if not properties then return false end

    return properties:has(key) == true
end

local function objectSpriteGrid(object)
    local sprite = objectSprite(object)
    return call(sprite, "getSpriteGrid")
end

local function spriteGridCount(spriteGrid)
    local count = tonumber(call(spriteGrid, "getSpriteCount"))
    if count and count > 0 then return math.floor(count) end

    local width = tonumber(call(spriteGrid, "getWidth"))
    local height = tonumber(call(spriteGrid, "getHeight"))
    if width and height and width > 0 and height > 0 then
        return math.floor(width * height)
    end

    return 0
end

local function objectIsStackable(object)
    return objectPropertyIs(object, "IsStackable")
end

local function objectBlocksFullPlacement(object)
    if not objectPropertyIs(object, "BlocksPlacement") then return false end
    if objectPropertyIs(object, "IsLow") then return false end
    if objectPropertyIs(object, "IsTable") then return false end
    if objectPropertyIs(object, "IsTableTop") then return false end

    return true
end

local function objectIsKnownTallFixture(object)
    return normalizedKey(objectPropertyValue(object, "GroupName")) == "military"
        and normalizedKey(objectPropertyValue(object, "CustomName")) == "shelves"
end

local function objectIsTall(object)
    if objectPropertyIs(object, "IsHigh") then return true end
    if objectBlocksFullPlacement(object) then return true end
    if objectIsKnownTallFixture(object) then return true end

    local gridCount = spriteGridCount(objectSpriteGrid(object))
    return gridCount >= 3
end

local function capacityTierForObject(object)
    if objectIsStackable(object) then
        return "stackable", "StackableCapacity"
    end

    if objectIsTall(object) then
        return "tall", "TallCapacity"
    end

    return "standard", "StandardCapacity"
end

local function targetCapacityForObject(object, container)
    local keys = {}
    local groupName = objectPropertyValue(object, "GroupName")
    local customName = objectPropertyValue(object, "CustomName")

    addKey(keys, call(container, "getType"))
    addKey(keys, objectSpriteName(object))
    addKey(keys, call(object, "getName"))
    addKey(keys, customName)

    if hasValue(groupName) and hasValue(customName) then
        addKey(keys, tostring(groupName) .. " " .. tostring(customName))
    end

    local overrideCapacity, overrideTier = capacityOverrideForKeys(keys)
    if overrideCapacity then return overrideCapacity, overrideTier end

    local tier, key = capacityTierForObject(object)
    return capacityOption(key), tier
end

local function targetCapacityForItem(item)
    local keys = {}
    addKey(keys, call(item, "getFullType"))
    addKey(keys, call(item, "getType"))
    addKey(keys, call(item, "getName"))

    local overrideCapacity, overrideTier = capacityOverrideForKeys(keys)
    if overrideCapacity then return overrideCapacity, overrideTier end

    return capacityOption("StandardCapacity"), "standard-item"
end

local function hasVehicleTrunkMarker(value)
    local key = normalizedKey(value)
    if not key then return false end

    return string.find(key, "trunk", 1, true) ~= nil
        or string.find(key, "truckbed", 1, true) ~= nil
        or string.find(key, "truck bed", 1, true) ~= nil
        or string.find(key, "cargo", 1, true) ~= nil
end

local function vehicleTrunkPart(container)
    local vehiclePart = call(container, "getVehiclePart")
    if not vehiclePart then return nil end

    if call(vehiclePart, "isVehicleTrunk") == true then
        return vehiclePart
    end

    if call(vehiclePart, "isContainer") ~= true then return nil end

    if hasVehicleTrunkMarker(call(vehiclePart, "getId"))
        or hasVehicleTrunkMarker(call(vehiclePart, "getArea"))
    then
        return vehiclePart
    end

    return nil
end

local function vehicleTrunkOverrideCapacity(container, vehiclePart, inventoryItem)
    if option("CapacityOverrides") == "" then return nil end

    local keys = {}

    addKey(keys, call(vehiclePart, "getId"))
    addKey(keys, call(vehiclePart, "getArea"))
    addKey(keys, call(inventoryItem, "getFullType"))
    addKey(keys, call(inventoryItem, "getType"))
    addKey(keys, call(inventoryItem, "getName"))
    addKey(keys, call(container, "getType"))

    return capacityOverrideForKeys(keys)
end

local function targetCapacityForVehicleTrunk(container, originalCapacity)
    if not option("Enabled") then return nil end

    local part = vehicleTrunkPart(container)
    if not part then return nil end
    local installed = part:getInventoryItem()
    local overrideCapacity, overrideTier = vehicleTrunkOverrideCapacity(container, part, installed)
    if overrideCapacity then return overrideCapacity, overrideTier end

    local multiplier = capacityMultiplierOption("VehicleTrunkMultiplier")

    originalCapacity = tonumber(originalCapacity)
    if not originalCapacity or originalCapacity <= 0 then return nil end

    -- Vanilla reduces the live container capacity with part damage. Scale from the installed cargo rating.
    local ratedCapacity = math.max(originalCapacity, installed and installed:getMaxCapacity() or 0)
    local scaledCapacity = math.max(1, math.floor((ratedCapacity * multiplier) + 0.5))
    local targetCapacity = math.max(capacityOption("VehicleTrunkMinimumCapacity"), scaledCapacity)
    if targetCapacity == originalCapacity then return nil end

    return targetCapacity, targetCapacity > scaledCapacity and "vehicle-trunk-minimum" or "vehicle-trunk"
end

local function overrideCapacityForContainer(container)
    if not option("Enabled") then return nil end
    if not container then return nil end

    local parent = call(container, "getParent")
    if parent and instanceof(parent, "BaseVehicle") then return nil end
    local item = containerItemFor(container, parent)
    local itemCapacity = overrideCapacityForItem(item)
    if not itemCapacity and shouldBoostContainerItem(item) then
        itemCapacity = targetCapacityForItem(item)
    end
    if itemCapacity then return itemCapacity end

    if not parent then return nil end
    if isExcludedWorldObject(parent) then return nil end
    if isExcludedContainerParent(parent) then return nil end

    local index = matchingContainerIndex(parent, container)
    if not index then return nil end

    local modData = call(parent, "getModData")
    if not modData then return nil end

    local capacity = tonumber(modData[OVERRIDE_CAPACITY_PREFIX .. tostring(index)])
    if capacity and capacity > 0 then
        return capacity
    end

    return nil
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

    local boostedCapacity, tier = targetCapacityForObject(object, container)
    local currentOverride = tonumber(modData[OVERRIDE_CAPACITY_PREFIX .. tostring(index)])

    if boostedCapacity == currentCapacity and currentOverride == boostedCapacity then return false end

    modData[OVERRIDE_CAPACITY_PREFIX .. tostring(index)] = boostedCapacity
    modData[APPLIED_CAPACITY_PREFIX .. tostring(index)] = boostedCapacity

    debugLog(
        "Boosted " .. containerLabel(container, index) ..
        " capacity " .. tostring(currentCapacity) ..
        " -> " .. tostring(boostedCapacity) ..
        " (original " .. tostring(originalCapacity) ..
        ", tier " .. tostring(tier) ..
        ", sprite " .. tostring(objectSpriteName(object)) .. ")"
    )

    return true
end

local function boostContainerItem(item)
    if not shouldBoostContainerItem(item) then return false end

    local container = itemContainer(item)
    local currentCapacity = originalGetCapacityMethod and originalGetCapacityMethod(container)
        or call(container, "getCapacity")
    currentCapacity = tonumber(currentCapacity)
    if not currentCapacity or currentCapacity <= 0 then return false end

    local modData = call(item, "getModData")
    if not modData then return false end

    local key = ORIGINAL_CAPACITY_PREFIX .. ITEM_CONTAINER_INDEX
    local originalCapacity = tonumber(modData[key])
    if not originalCapacity or originalCapacity <= 0 then
        originalCapacity = currentCapacity
        modData[key] = originalCapacity
    end

    local boostedCapacity, tier = targetCapacityForItem(item)
    local overrideKey = OVERRIDE_CAPACITY_PREFIX .. ITEM_CONTAINER_INDEX
    local currentOverride = tonumber(modData[overrideKey])

    if currentOverride == boostedCapacity then return false end

    modData[overrideKey] = boostedCapacity
    modData[APPLIED_CAPACITY_PREFIX .. ITEM_CONTAINER_INDEX] = boostedCapacity

    debugLog(
        "Boosted container item " .. tostring(call(item, "getFullType") or item) ..
        " capacity " .. tostring(currentCapacity) ..
        " -> " .. tostring(boostedCapacity) ..
        " (original " .. tostring(originalCapacity) ..
        ", tier " .. tostring(tier) .. ")"
    )

    return true
end

local function restoreContainer(object, container, index)
    if not container then return false end

    local modData = call(object, "getModData")
    if not modData then return false end

    local originalCapacity = tonumber(modData[ORIGINAL_CAPACITY_PREFIX .. tostring(index)])
    if not originalCapacity or originalCapacity <= 0 then return false end

    local currentCapacity = call(container, "getCapacity")
    currentCapacity = tonumber(currentCapacity)

    modData[OVERRIDE_CAPACITY_PREFIX .. tostring(index)] = nil
    modData[APPLIED_CAPACITY_PREFIX .. tostring(index)] = nil

    if currentCapacity and currentCapacity ~= originalCapacity then
        call(container, "setCapacity", originalCapacity)
        return true
    end

    return false
end

local function restoreContainerItem(item)
    local modData = call(item, "getModData")
    if not modData then return false end

    local originalCapacity = tonumber(modData[ORIGINAL_CAPACITY_PREFIX .. ITEM_CONTAINER_INDEX])
    if not originalCapacity or originalCapacity <= 0 then return false end

    modData[OVERRIDE_CAPACITY_PREFIX .. ITEM_CONTAINER_INDEX] = nil
    modData[APPLIED_CAPACITY_PREFIX .. ITEM_CONTAINER_INDEX] = nil

    return true
end

local function itemFromWorldInventoryObject(object)
    if object and instanceof(object, "IsoWorldInventoryObject") then
        return call(object, "getItem")
    end

    return nil
end

local function restoreObject(object)
    local item = itemFromWorldInventoryObject(object)
    if item then return restoreContainerItem(item) and 1 or 0 end

    if isExcludedWorldObject(object) then return 0 end

    local count = containerCount(object)
    if count <= 0 then return 0 end

    local changed = 0
    for index = 0, count - 1 do
        if restoreContainer(object, containerAt(object, index), index) then
            changed = changed + 1
        end
    end

    return changed
end

local function boostObject(object)
    local item = itemFromWorldInventoryObject(object)
    if item then
        if not option("Enabled") then return restoreContainerItem(item) and 1 or 0 end
        return boostContainerItem(item) and 1 or 0
    end

    if not option("Enabled") then return restoreObject(object) end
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

local function traitByName(trait)
    if not CharacterTrait then return nil end
    if trait == "Organized" then return CharacterTrait.ORGANIZED end
    if trait == "Disorganized" then return CharacterTrait.DISORGANIZED end
    return nil
end

local function characterHasTrait(character, trait)
    if not character or not trait then return false end
    if not instanceof(character, "IsoGameCharacter") then return false end

    local characterTrait = traitByName(trait)
    if not characterTrait then return false end

    return character:hasTrait(characterTrait) == true
end

local function effectiveCapacityForCharacter(container, character, capacity)
    local effectiveCapacity = capacity
    local parent = call(container, "getParent")

    if character and (not instanceof(parent, "IsoPlayer") or instanceof(parent, "IsoDeadBody")) then
        local multiplier = characterHasTrait(character, "Organized") and 1.3
            or characterHasTrait(character, "Disorganized") and 0.7
        if multiplier then
            effectiveCapacity = math.max(effectiveCapacity * multiplier, capacity + (multiplier > 1 and 1 or 0))
        end
    end

    return math.ceil(effectiveCapacity)
end

local function effectiveCapacityForVehicleTrunk(container, character, capacity)
    local parent = call(container, "getParent")

    if character
        and not instanceof(parent, "IsoGameCharacter")
        and not instanceof(parent, "IsoDeadBody")
        and container:getType() ~= "floor"
    then
        if characterHasTrait(character, "Organized") then
            return math.floor(math.max(capacity * 1.3, capacity + 1))
        end

        if characterHasTrait(character, "Disorganized") then
            return math.floor(math.max(capacity * 0.7, 1))
        end
    end

    return capacity
end

local function patchItemContainerMethods()
    if methodsPatched then return end
    if not (ItemContainer and ItemContainer.class) then return end

    local patched = 0

    if wrapMethod(ItemContainer.class, "getCapacity", function(original)
        originalGetCapacityMethod = original

        return function(self)
            local capacity = overrideCapacityForContainer(self)
            if capacity then return capacity end

            local originalCapacity = original(self)
            capacity = targetCapacityForVehicleTrunk(self, originalCapacity)
            if capacity then return capacity end

            return originalCapacity
        end
    end) then
        patched = patched + 1
    end

    if wrapMethod(ItemContainer.class, "getEffectiveCapacity", function(original)
        return function(self, character)
            local capacity = overrideCapacityForContainer(self)
            if capacity then
                return effectiveCapacityForCharacter(self, character, capacity)
            end

            local originalCapacity = originalGetCapacityMethod and originalGetCapacityMethod(self)
            capacity = targetCapacityForVehicleTrunk(self, originalCapacity)
            if capacity then
                return effectiveCapacityForVehicleTrunk(self, character, capacity)
            end

            return original(self, character)
        end
    end) then
        patched = patched + 1
    end

    if wrapMethod(ItemContainer.class, "hasRoomFor", function(original)
        return function(self, character, item)
            local capacity = overrideCapacityForContainer(self)
            if not capacity and originalGetCapacityMethod then
                capacity = targetCapacityForVehicleTrunk(self, originalGetCapacityMethod(self))
            end
            if not capacity then return original(self, character, item) end

            if self:getType() == "ItemContainer" and type(item) ~= "number" and item and not self:isItemAllowed(item) then
                return original(self, character, item)
            end

            local contentsWeight = self:getContentsWeight()
            local effectiveCapacity = self:getEffectiveCapacity(character)

            if type(item) == "number" then
                return contentsWeight + item <= effectiveCapacity
            end

            if instanceof(item, "InventoryItem") then
                return contentsWeight + item:getUnequippedWeight() <= effectiveCapacity
            end

            return original(self, character, item)
        end
    end) then
        patched = patched + 1
    end

    methodsPatched = patched > 0
    debugLog("Installed max-capacity method patches: " .. tostring(patched))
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
    if not square then return 0 end

    local seen = {}
    local changed = 0
    changed = changed + processObjectList(call(square, "getObjects"), seen)
    changed = changed + processObjectList(call(square, "getSpecialObjects"), seen)
    changed = changed + processObjectList(call(square, "getWorldObjects"), seen)

    return changed
end

local function onLoadGridSquare(square)
    processSquare(square)
end

local function onObjectAdded(object)
    boostObject(object)
end

local function onGameStart()
    patchItemContainerMethods()

    debugLog(
        "Initialized: Enabled=" .. tostring(option("Enabled")) ..
        ", StackableCapacity=" .. tostring(option("StackableCapacity")) ..
        ", TallCapacity=" .. tostring(option("TallCapacity")) ..
        ", StandardCapacity=" .. tostring(option("StandardCapacity")) ..
        ", VehicleTrunkMinimumCapacity=" .. tostring(option("VehicleTrunkMinimumCapacity")) ..
        ", VehicleTrunkMultiplier=" .. tostring(option("VehicleTrunkMultiplier")) ..
        ", CapacityOverrides=" .. tostring(option("CapacityOverrides"))
    )
end

if Events.LoadGridsquare then Events.LoadGridsquare.Add(onLoadGridSquare) end
if Events.OnObjectAdded then Events.OnObjectAdded.Add(onObjectAdded) end
if Events.OnGameStart then Events.OnGameStart.Add(onGameStart) end
if Events.OnServerStarted then Events.OnServerStarted.Add(onGameStart) end
