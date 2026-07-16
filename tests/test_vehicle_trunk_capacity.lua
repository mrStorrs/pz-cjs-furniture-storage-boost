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

local function newTrunk(capacity, contentsWeight)
    local vehiclePart = {}

    function vehiclePart:isVehicleTrunk()
        return true
    end

    function vehiclePart:getId()
        return "TruckBed"
    end

    function vehiclePart:getType()
        return "TruckBed"
    end

    local trunk = {
        _capacity = capacity,
        _contentsWeight = contentsWeight or 0,
        _type = "TruckBed",
        _parent = {
            _class = "BaseVehicle",
        },
        _vehiclePart = vehiclePart,
    }

    return setmetatable(trunk, {
        __index = methods,
    })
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

print("test_vehicle_trunk_capacity.lua: ok")
