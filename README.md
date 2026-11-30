# CJS Furniture Storage Boost

Project Zomboid B42 mod that normalizes storage capacity for world furniture containers, non-wearable box/case-style container items, and vehicle trunks.

It does not alter wearable inventory containers such as backpacks, clothing, vests, satchels, or fanny packs. Non-wearable container items such as ammo boxes, toolboxes, tackle boxes, cases, and compatible carts receive their boosted capacity whether placed, held, or stored in another inventory. Vehicle trunks include native truck beds plus real vehicle containers whose part ID or area identifies them as a trunk, truck bed, or cargo compartment.

The mod includes a small capacity override for `ItemContainer:getCapacity()`, `getEffectiveCapacity()`, and `hasRoomFor()`. This follows the same core approach as JB Max Capacity Override, but limits item-container changes to eligible non-wearable containers. Furniture and placed-item overrides are persisted on their owning object or item instead of by global container type.

Default capacity tiers:

- Stackable furniture containers: `100`.
- Tall or full-height non-stackable furniture containers, including full-height cabinets, bookcases, and lockers: `300`.
- Non-stackable, non-tall furniture containers and non-wearable item containers: `150`.
- Vehicle trunks and trailer trunks: the greater of their installed part’s rated capacity and live vanilla capacity, multiplied by `Vehicle Trunk Multiplier`, with a minimum base capacity of `150` after scaling.

## Sandbox Options

- `Enabled`: turns the boost on or off.
- `Stackable Furniture Capacity`: capacity for stackable furniture containers.
- `Tall Furniture Capacity`: capacity for tall or full-height non-stackable furniture containers.
- `Standard Container Capacity`: capacity for non-stackable, non-tall furniture containers and non-wearable item containers.
- `Minimum Vehicle Trunk Capacity`: minimum base capacity after the trunk multiplier and before Organized/Disorganized capacity changes. Default `150`.
- `Vehicle Trunk Multiplier`: percent of each trunk’s rated capacity (live capacity for cargo without a rated item). Default `200`. `100` disables scaling, but the minimum trunk capacity still applies.
- `Capacity Overrides`: comma-delimited `key=value` entries for individual overrides.
- `Debug Logging`: prints capacity changes to the console.

Override keys can be a container type, sprite name, moveable name, item full type, item type, item name, or vehicle part ID/area. Example:

```text
Base.Toolbox=75,location_shop_generic_01_20=250,Crate=125,TruckBed=180
```
