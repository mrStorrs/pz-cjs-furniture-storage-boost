local function assertEqual(expected, actual, message)
    if expected ~= actual then
        error((message or "values differ") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end
end

local callbacks = {}

local function event(name)
    return {
        Add = function(callback)
            callbacks[name] = callback
        end,
    }
end

Events = {
    LoadGridsquare = event("LoadGridsquare"),
    OnObjectAdded = event("OnObjectAdded"),
    OnGameStart = event("OnGameStart"),
    OnServerStarted = event("OnServerStarted"),
}

CharacterTrait = {
    ORGANIZED = "Organized",
    DISORGANIZED = "Disorganized",
}

function instanceof(object, className)
    if not object then return false end
    if object._class == className then return true end

    return className == "IsoGameCharacter"
        and (object._class == "IsoPlayer" or object._class == "IsoZombie")
end

SandboxVars = {
    CJSFurnitureStorageBoost = {
        Enabled = true,
        VehicleTrunkMinimumCapacity = 150,
        VehicleTrunkMultiplier = 200,
        CapacityOverrides = "",
        Debug = false,
    },
}

local methods = {}

ItemContainer = {
    class = "ItemContainer",
}

__classmetatables = {
    [ItemContainer.class] = {
        __index = methods,
    },
}

function methods:getCapacity()
    return self._capacity
end

function methods:getEffectiveCapacity(character)
    local capacity = self._capacity
    if character and character:hasTrait(CharacterTrait.ORGANIZED) then
        return math.floor(math.max(capacity * 1.3, capacity + 1))
    end
    if character and character:hasTrait(CharacterTrait.DISORGANIZED) then
        return math.floor(math.max(capacity * 0.7, 1))
    end

    return capacity
end

function methods:hasRoomFor(character, item)
    local weight = type(item) == "number" and item or item:getUnequippedWeight()
    return self._contentsWeight + weight <= methods.getEffectiveCapacity(self, character)
end

function methods:getVehiclePart()
    return self._vehiclePart
end

function methods:getParent()
    return self._parent
end

function methods:getType()
    return self._type or "TruckBed"
end

function methods:getContentsWeight()
    return self._contentsWeight
end

function methods:getContainingItem()
    return self._containingItem
end

local function newCharacter(trait)
    local character = {
        _class = "IsoPlayer",
        _trait = trait,
    }

    function character:hasTrait(candidate)
        return self._trait == candidate
    end

    return character
end

local function newTrunk(capacity, contentsWeight, definition)
    definition = definition or {}

    local vehiclePart = {}

    function vehiclePart:getInventoryItem()
        return definition.installed
    end

    function vehiclePart:isVehicleTrunk()
        return definition.isVehicleTrunk ~= false
    end

    function vehiclePart:getId()
        return definition.id or "TruckBed"
    end

    function vehiclePart:getArea()
        return definition.area
    end

    function vehiclePart:isContainer()
        return definition.isContainer ~= false
    end

    local trunk = {
        _capacity = capacity,
        _contentsWeight = contentsWeight or 0,
        _type = definition.containerType or "TruckBed",
        _parent = {
            _class = "BaseVehicle",
        },
        _vehiclePart = vehiclePart,
    }

    return setmetatable(trunk, {
        __index = methods,
    })
end

local function newContainerItem(fullType, capacity, wearable)
    local item = {
        _class = "InventoryContainer",
        _fullType = fullType,
        _modData = {},
    }
    local container = {
        _capacity = capacity,
        _contentsWeight = 0,
        _type = "ItemContainer",
        _parent = item,
        _containingItem = item,
    }

    function item:getItemContainer()
        return container
    end

    function item:getInventory()
        return container
    end

    function item:getBodyLocation()
        return nil
    end

    function item:canBeEquipped()
        return wearable and "Back" or nil
    end

    function item:getScriptItem()
        return nil
    end

    function item:getFullType()
        return self._fullType
    end

    function item:getType()
        return self._fullType:match("[^.]+$")
    end

    function item:getName()
        return self:getType()
    end

    function item:getModData()
        return self._modData
    end

    return item, setmetatable(container, {
        __index = methods,
    })
end

local function newWorldContainer(spriteName, propertyValues, capacity, spriteGridCount)
    local properties = {
        _values = propertyValues or {},
    }

    function properties:has(key)
        return self._values[key] ~= nil and self._values[key] ~= false
    end

    function properties:get(key)
        return self._values[key]
    end

    local spriteGrid
    if spriteGridCount then
        spriteGrid = {}

        function spriteGrid:getSpriteCount()
            return spriteGridCount
        end
    end

    local sprite = {}

    function sprite:getName()
        return spriteName
    end

    function sprite:getProperties()
        return properties
    end

    function sprite:getSpriteGrid()
        return spriteGrid
    end

    local object = {
        _class = "IsoObject",
        _modData = {},
    }
    local container = setmetatable({
        _capacity = capacity or 50,
        _contentsWeight = 0,
        _type = "furniture",
        _parent = object,
    }, {
        __index = methods,
    })

    function object:getContainerCount()
        return 1
    end

    function object:getContainerByIndex(index)
        return index == 0 and container or nil
    end

    function object:getContainer()
        return container
    end

    function object:getSprite()
        return sprite
    end

    function object:getName()
        return nil
    end

    function object:getModData()
        return self._modData
    end

    return object, container
end

assert(loadfile("42/media/lua/shared/CJS_FurnitureStorageBoost.lua"))()
assert(callbacks.OnGameStart, "OnGameStart callback was not registered")
callbacks.OnGameStart()

local organized = newCharacter(CharacterTrait.ORGANIZED)
local disorganized = newCharacter(CharacterTrait.DISORGANIZED)

local smallTrunk = newTrunk(40)
assertEqual(150, smallTrunk:getCapacity(), "small trunk minimum base capacity")
assertEqual(150, smallTrunk:getEffectiveCapacity(nil), "small trunk neutral capacity")
assertEqual(195, smallTrunk:getEffectiveCapacity(organized), "small trunk organized capacity")
assertEqual(105, smallTrunk:getEffectiveCapacity(disorganized), "small trunk disorganized capacity")
assertEqual(true, smallTrunk:hasRoomFor(nil, 150), "small trunk accepts its full minimum capacity")
assertEqual(false, smallTrunk:hasRoomFor(nil, 151), "small trunk rejects weight above its minimum capacity")

local largeTrunk = newTrunk(100)
assertEqual(200, largeTrunk:getCapacity(), "large trunk keeps scaled capacity")
assertEqual(260, largeTrunk:getEffectiveCapacity(organized), "large trunk organized capacity")
assertEqual(140, largeTrunk:getEffectiveCapacity(disorganized), "large trunk disorganized capacity")

SandboxVars.CJSFurnitureStorageBoost.VehicleTrunkMultiplier = 300
for _, example in ipairs({{40, 150}, {55, 165}, {85, 255}, {150, 450}}) do
    local installed = {getMaxCapacity = function() return example[1] end}
    local damaged = newTrunk(30, 5, {installed = installed})
    assertEqual(example[2], damaged:getCapacity(), "damaged trunk scales from installed rating")
    assertEqual(example[2], damaged:getEffectiveCapacity(nil), "loot window uses rated capacity")
    assertEqual(true, damaged:hasRoomFor(nil, example[2] - 5), "transfer fits rated trunk")
    assertEqual(false, damaged:hasRoomFor(nil, example[2] - 4), "transfer respects rated limit")
end

local broncoTrunk = newTrunk(75, 0, {
    id = "BR89Trunk",
    area = "TruckBed",
    isVehicleTrunk = false,
})
assertEqual(225, broncoTrunk:getCapacity(), "custom trunk id receives the configured multiplier")
assertEqual(292, broncoTrunk:getEffectiveCapacity(organized), "custom trunk keeps organized capacity")

local customTruckBed = newTrunk(60, 0, {
    id = "RearStorage",
    area = "TruckBed",
    isVehicleTrunk = false,
    containerType = "RearStorage",
})
assertEqual(180, customTruckBed:getCapacity(), "custom truck-bed area receives the configured multiplier")
SandboxVars.CJSFurnitureStorageBoost.CapacityOverrides = "TruckBed=175"
assertEqual(175, customTruckBed:getCapacity(), "custom truck-bed area accepts an explicit capacity override")
SandboxVars.CJSFurnitureStorageBoost.CapacityOverrides = ""

local cargoCompartment = newTrunk(70, 0, {
    id = "CargoHold",
    area = "RearStorage",
    isVehicleTrunk = false,
    containerType = "RearStorage",
})
assertEqual(210, cargoCompartment:getCapacity(), "custom cargo compartment receives the configured multiplier")

local gloveBox = newTrunk(7, 0, {
    id = "GloveBox",
    area = "SeatFrontRight",
    isVehicleTrunk = false,
    containerType = "GloveBox",
})
assertEqual(7, gloveBox:getCapacity(), "non-trunk vehicle containers keep their vanilla capacity")
SandboxVars.CJSFurnitureStorageBoost.VehicleTrunkMultiplier = 200

local ordinaryContainer = setmetatable({
    _capacity = 50,
    _contentsWeight = 0,
    _type = "crate",
    _parent = {
        _class = "IsoObject",
    },
}, {
    __index = methods,
})
assertEqual(50, ordinaryContainer:getCapacity(), "non-vehicle container keeps vanilla base capacity")
assertEqual(65, ordinaryContainer:getEffectiveCapacity(organized), "non-vehicle container keeps vanilla trait behavior")
assertEqual(true, ordinaryContainer:hasRoomFor(nil, 50), "non-vehicle container keeps vanilla room check")
assertEqual(false, ordinaryContainer:hasRoomFor(nil, 51), "non-vehicle container keeps vanilla room limit")

local cabinet, cabinetContainer = newWorldContainer(
    "fixtures_cabinets_01_0",
    { BlocksPlacement = true, GroupName = "Furniture", CustomName = "Cabinet" }
)
cabinet._modData.CJSFSB_OverrideCapacity_0 = 150
cabinet._modData.CJSFSB_OriginalCapacity_0 = 50
cabinet._modData.CJSFSB_AppliedCapacity_0 = 150
callbacks.OnObjectAdded(cabinet)
assertEqual(300, cabinetContainer:getCapacity(), "full-space cabinet is reclassified from 150 to tall capacity")

local bookcase, bookcaseContainer = newWorldContainer(
    "location_business_office_generic_01_40",
    { IsHigh = true, GroupName = "Furniture", CustomName = "Bookcase" }
)
callbacks.OnObjectAdded(bookcase)
assertEqual(300, bookcaseContainer:getCapacity(), "high bookcase receives tall capacity")

local locker, lockerContainer = newWorldContainer(
    "location_community_school_01_20",
    { BlocksPlacement = true, GroupName = "Furniture", CustomName = "Locker" }
)
callbacks.OnObjectAdded(locker)
assertEqual(300, lockerContainer:getCapacity(), "full-space locker receives tall capacity")

local counter, counterContainer = newWorldContainer(
    "fixtures_counters_01_0",
    { BlocksPlacement = true, IsLow = true }
)
callbacks.OnObjectAdded(counter)
assertEqual(150, counterContainer:getCapacity(), "low counter remains standard capacity")

local tableObject, tableContainer = newWorldContainer(
    "furniture_tables_low_01_0",
    { BlocksPlacement = true, IsTable = true }
)
callbacks.OnObjectAdded(tableObject)
assertEqual(150, tableContainer:getCapacity(), "table remains standard capacity")

local stackableCrate, stackableContainer = newWorldContainer(
    "fixtures_storage_01_0",
    { BlocksPlacement = true, IsStackable = true }
)
callbacks.OnObjectAdded(stackableCrate)
assertEqual(100, stackableContainer:getCapacity(), "stackable crate keeps stackable capacity")

local multiTileObject, multiTileContainer = newWorldContainer("fixtures_storage_01_8", {}, 50, 3)
callbacks.OnObjectAdded(multiTileObject)
assertEqual(300, multiTileContainer:getCapacity(), "three-part furniture keeps tall fallback capacity")

local militaryShelves, militaryShelvesContainer = newWorldContainer(
    "shisan_furniture_1_48",
    { GroupName = "Military", CustomName = "Shelves" },
    50,
    2
)
militaryShelves._modData.CJSFSB_OverrideCapacity_0 = 150
militaryShelves._modData.CJSFSB_OriginalCapacity_0 = 50
militaryShelves._modData.CJSFSB_AppliedCapacity_0 = 150
callbacks.OnObjectAdded(militaryShelves)
assertEqual(300, militaryShelvesContainer:getCapacity(), "Raccoon City military shelves update from standard to tall capacity per side")

SandboxVars.CJSFurnitureStorageBoost.CapacityOverrides = "Furniture Cabinet=275"
local namedCabinet, namedCabinetContainer = newWorldContainer(
    "fixtures_cabinets_01_4",
    { BlocksPlacement = true, GroupName = "Furniture", CustomName = "Cabinet" }
)
callbacks.OnObjectAdded(namedCabinet)
assertEqual(275, namedCabinetContainer:getCapacity(), "group and custom name capacity override is applied")
SandboxVars.CJSFurnitureStorageBoost.CapacityOverrides = ""

local _, saucedCartContainer = newContainerItem("SaucedCarts.ShoppingCart", 49, false)
assertEqual(150, saucedCartContainer:getCapacity(), "unprocessed Sauced-style cart receives standard capacity")
assertEqual(195, saucedCartContainer:getEffectiveCapacity(organized), "Sauced-style cart receives Organized capacity")
assertEqual(150, saucedCartContainer:getEffectiveCapacity(disorganized), "Sauced-style cart keeps existing Disorganized item behavior")
assertEqual(true, saucedCartContainer:hasRoomFor(nil, 150), "Sauced-style cart uses boosted room limit")
assertEqual(false, saucedCartContainer:hasRoomFor(nil, 151), "Sauced-style cart rejects weight above boosted limit")

SandboxVars.CJSFurnitureStorageBoost.CapacityOverrides = "SaucedCarts.ShoppingCart=175"
assertEqual(175, saucedCartContainer:getCapacity(), "Sauced-style cart accepts an explicit item override")
SandboxVars.CJSFurnitureStorageBoost.CapacityOverrides = ""

local _, wearableContainer = newContainerItem("Base.Bag_Schoolbag", 20, true)
assertEqual(20, wearableContainer:getCapacity(), "wearable container keeps vanilla capacity")

SandboxVars.CJSFurnitureStorageBoost.VehicleTrunkMultiplier = 100
local vanillaSmallTrunk = newTrunk(80)
assertEqual(150, vanillaSmallTrunk:getCapacity(), "minimum applies at a 100 percent multiplier")

SandboxVars.CJSFurnitureStorageBoost.VehicleTrunkMinimumCapacity = nil
assertEqual(150, vanillaSmallTrunk:getCapacity(), "missing save option uses the default minimum")

SandboxVars.CJSFurnitureStorageBoost.VehicleTrunkMinimumCapacity = 150
SandboxVars.CJSFurnitureStorageBoost.CapacityOverrides = "TruckBed=120"
assertEqual(120, vanillaSmallTrunk:getCapacity(), "explicit trunk override takes precedence")

SandboxVars.CJSFurnitureStorageBoost.Enabled = false
assertEqual(80, vanillaSmallTrunk:getCapacity(), "disabled mod restores vanilla base capacity")
assertEqual(80, vanillaSmallTrunk:getEffectiveCapacity(nil), "disabled mod restores vanilla effective capacity")
assertEqual(49, saucedCartContainer:getCapacity(), "disabled mod restores Sauced-style cart base capacity")
assertEqual(20, wearableContainer:getCapacity(), "disabled mod leaves wearable capacity unchanged")

print("test_vehicle_trunk_capacity.lua: ok")
