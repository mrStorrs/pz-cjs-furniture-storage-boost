# CJS Furniture Storage Boost

Project Zomboid B42 mod that increases storage capacity for world furniture containers only.

It does not alter wearable or carried inventory containers such as backpacks, clothing, vests, satchels, or bags. It processes Iso world objects with containers when grid squares load or new objects are added.

The mod includes a small furniture-only max-capacity override for `ItemContainer:getCapacity()`, `getEffectiveCapacity()`, and `hasRoomFor()`. This follows the same core approach as JB Max Capacity Override, but keys capacity by each furniture object's own mod data instead of making a global container-type override.

## Sandbox Options

- `Enabled`: turns the boost on or off.
- `Capacity Multiplier`: percent of original capacity. Default `200` means double capacity.
- `Maximum Capacity`: optional post-multiplier cap. `0` means no cap.
- `Debug Logging`: prints capacity changes to the console.
