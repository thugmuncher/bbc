# Gear model spec (for the chat building the models)

The game code attaches gear to blocky R15 characters and applies colours and camos.
Models that follow these rules will work with little or no code change.

## The body they must fit
Blocky R15, 1 Blender unit = 1 stud. Part sizes (X wide, Y tall, Z deep):

| Part | Size |
|---|---|
| Head | 1.2 × 1.2 × 1.2 |
| UpperTorso | 2 × 1.6 × 1 |
| LowerTorso | 2 × 0.4 × 1 |
| Upper arm / lower arm / hand | 1 × 1.17 × 1 / 1 × 1.05 × 1 / 1 × 0.3 × 1 |
| Upper leg / lower leg / foot | 1 × 1.22 × 1 / 1 × 1.19 × 1 / 1 × 0.3 × 1 |

Limbs bend at the joints, so anything on an arm or leg must be split per body part
(upper sleeve, lower sleeve; thigh, shin). A piece is welded rigidly to ONE body part.

## Rules
1. **One mesh per colour zone.** A Roblox MeshPart has one colour and one texture. So split each item into:
   the part that takes the camo/colour, and separate meshes for straps, buckles, metal, glass, rubber, etc.
2. **Name every mesh uniquely** and say which role it is:
   `Skin` (takes the item's camo/colour), `Plain` (patrol gear's plain panels), `Dark`, `Metal`, `Glass`, `Lens`, `Fur`, `Rubber`, `Leather`, `Sole`, `Bedroll`.
3. **For each item, give a list**: mesh name, body part it attaches to, role, and its position relative to that body part's centre
   (or just model everything in place on a reference body standing at the origin in a T-less straight pose; position can be read from that).
4. **UVs for camo** on `Skin` meshes: box-projected at world scale, **one texture repeat = 2.5 studs**
   (`u = position / 2.5`), so the pattern is the same size on every item. No per-item unwraps or baked textures on `Skin` meshes.
5. **Budget:** keep each mesh under ~1,500 triangles and a full outfit under ~15,000. 24 players and 80 zombies wear this.
6. **Export:** FBX, Y up, -Z forward, transforms applied, normals outward. One FBX with all meshes is fine.
7. **Night vision** needs two versions: flipped down (over the eyes) and flipped up.
8. **Backpacks** are modelled to sit against a bare back (0.56 studs behind the torso centre); the game pushes them out over vests.

## Items needed (ids the code uses)
Hats: Shemagh, Beanie, RiotHelmet, TacticalHelmet, MilitaryHelmet, AssaultHelmet (visor down), SpecOpsHelmet, NVG_Down, NVG_Up
Masks: GasMask, Bandana, SkiMask
Tops: TShirt, Hoodie, Jacket, Parka, Raincoat, ThiefTop, KevlarCoat, TacticalShirt, MilitaryShirt, AssaultJacket, PatrolJacket
Pants: Jeans, CargoPants, SnowPants, ThiefPants, KevlarPants, MilitaryPants, PatrolPants (two-tone: plain top, camo knees and lower legs)
Vests: TacticalVest, AssaultVest, StabVest, CivilianVest, MilitaryVest, SpecOpsVest
Backpacks: SchoolBag, DuffleBag, HikingBag, AssaultBag, ALICEPack, Rucksack

## Easiest path
The current models come from `tools/blender/gear_models.py`, which also writes the placement data
(`src/shared/GearMeshData.luau`). Two ways to hand over new models:
- **Drop-in:** keep the existing mesh names and roughly the same bounding sizes. Nothing else changes.
- **New layout:** send the FBX plus the per-item list from rule 3, and the placement data gets rebuilt to match.

In Studio the imported meshes go in `ReplicatedStorage > GearModels` (MeshParts keep their names).
