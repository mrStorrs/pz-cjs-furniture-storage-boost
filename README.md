# CJS Furniture Storage Boost

Project Zomboid B42 mod that increases storage capacity for world furniture containers and placed box/case-style container items.

It does not alter wearable inventory containers such as backpacks, clothing, vests, satchels, or fanny packs. Placed non-wearable container items such as ammo boxes, toolboxes, tackle boxes, and cases can keep their boosted capacity after being picked up or held in-hand.

The mod includes a small max-capacity override for `ItemContainer:getCapacity()`, `getEffectiveCapacity()`, and `hasRoomFor()`. This follows the same core approach as JB Max Capacity Override, but keys capacity by each furniture object's or placed item container's own mod data instead of making a global container-type override.

## Sandbox Options

- `Enabled`: turns the boost on or off.
- `Capacity Multiplier`: percent of original capacity. Default `200` means double capacity.
- `Maximum Capacity`: optional post-multiplier cap. `0` means no cap.
- `Debug Logging`: prints capacity changes to the console.
