# Foreign Territory 

**A 2D top-down sci-fi survival roguelite** · Godot · GDScript  
**Development status:** Gameplay prototype / work in progress

## Premise & Setting

Foreign Territory follows an alien who crash-lands in an unfamiliar world and must recover the parts needed to repair their ship and escape. Starting at a suburban crash site, the player travels through increasingly hostile environments, facing local wildlife, humans, automated defenses, and experimental technology.

With limited equipment and no easy way home, the player must survive by salvaging materials, adapting to the environment, and integrating new technology into their arsenal. The game combines automatic combat and randomized roguelite upgrades with a more thematic, skill-tree-inspired progression system. Each run gives the player opportunities to develop a different build, specialize in certain abilities, or combine multiple archetypes.

## Gameplay Loop

1. Enter a room and survive its enemy wave using automatic or cursor-aimed attacks, movement, and dashing.
2. Defeat enemies to gain experience and collect upgrade or augmentation drops.
3. Improve stats, acquire new abilities, and develop synergies between augmentations.
4. Clear the room to unlock its exits and progress to the next encounter.
5. Defeat each floor's boss and collect its ship repair part.
6. Recover all five parts to complete the campaign.

If the player dies, temporary run progression is lost. Currency earned from elites and bosses can be spent on permanent upgrades between runs.

## Current Game State

### Game Modes

| Mode | Description |
| --- | --- |
| **Campaign** | Five floors with three combat rooms per floor and a separate initial starting room. Each floor ends with a boss encounter and ship repair part. |
| **Endless Waves (Testing)** | Repeated waves in a single arena, with increasing difficulty and recurring boss encounters. The five thematic enemy pools cycle as depth increases. |

The room transition framework is implemented, including door locking, doorway-based player placement, and preservation of player progression between rooms. Room progression is currently linear and uses a placeholder arena unless custom room scenes are supplied. Procedural layouts, branching paths, and backtracking are not yet implemented.

### Player & Combat

- WASD or arrow-key movement, dashing with temporary invulnerability, and plasma attacks that can toggle between targeting the nearest enemy and aiming toward the cursor. Both modes fire automatically.
- Health, regenerating shields, armor, attack speed, critical chance, critical damage, luck, and other upgradeable combat stats.
- Enemy melee and ranged attacks, elite and armored enemies, boss encounters, and depth-based difficulty scaling.
- Basic damage feedback, including floating enemy damage numbers, critical hit indicators, enemy name labels, and red or cyan player flashes for health or shield damage.

### Progression & Augmentations

Enemies grant experience and have a chance to drop rewards. Leveling up increases base damage and restores a portion of missing health. Stat upgrades improve the player's attributes, while **augmentations** (previously called relics) introduce new abilities and mechanical interactions.

There are currently **52 augmentations**, including six hybrid abilities, across four archetypes:

| Archetype | Focus | Example abilities |
| --- | --- | --- |
| **Scrap** | Projectile splitting, physical AoE, and armor | Splinter Rounds, Fragmentation, Scrap Storm |
| **Engineering** | Automation, precision, and periodic activations | Combat Drone, Target Scanner, High-Caliber Shot |
| **Bio** | Regeneration, infection, and adaptation | Parasitic Seed, Contagion, Rapid Evolution |
| **Energy** | Shields, plasma, electricity, and energy reactions | Arc Discharge, Railgun, Plasma Field |

Acquiring or leveling up an augmentation increases the rank of its primary archetype. These ranks unlock higher-tier abilities and increase the selection weighting of that archetype, rather than directly increasing the player's stats.

| Rank requirement | Unlocks |
| --- | --- |
| 0 | Foundational augmentations |
| 2 | Intermediate augmentations |
| 3 in two archetypes | Hybrid augmentations, subject to any additional prerequisites |
| 5 | Advanced augmentations |
| 8 | Archetype capstone |

No archetype is permanently locked out. Individual augmentation levels are separate from archetype ranks and improve the ability itself; most augmentations can reach level 5, while capstones are limited to level 1. Rarity (Common, Uncommon, Rare, Legendary) and luck remain part of randomized reward selection.

The reward system includes three choices by default, rerolls, weighted augmentation selection, a pity system for drops, and at least one augmentation opportunity per cleared combat room. The pause menu also includes an augmentation inventory with levels, rarities, and numerical effect descriptions.

### Permanent Progression

Elite enemies and bosses award persistent currency, which can be spent in the main menu on starting damage, health, movement speed, attack speed, luck, extra reward choices, and additional rerolls. Purchased upgrades and unspent currency are saved locally between sessions.

## Campaign Environments

The following environments and enemy identities are the current design direction. Level-specific spawn pools and enemy labels are implemented, but the environments themselves, unique enemy behaviors, and boss phases are still planned.

| Floor | Environment | Enemy types | Boss |
| --- | --- | --- | --- |
| 1 | Suburban Crashsite | Feral Dog, Archer | Executioner |
| 2 | Downtown | Rat, Charger, Downtown Thief | Rat King |
| 3 | Farmland | Crow Murder, Mole | Scarecrow |
| 4 | Old Depot | Patrol Drone, Repair Bot, Riot Bot | The Warden |
| 5 | Nuclear Bunker | Irradiated Roach, Security Turret, irradiated variants of earlier enemies | ATLAS |

All 14 regular enemy types and five boss types currently reuse the existing melee or ranged behavior as placeholders. Their intended attacks, special mechanics, animations, and individual balancing have not yet been implemented.

## Controls

| Input | Action |
| --- | --- |
| `WASD` / Arrow keys | Move |
| `Space` | Dash |
| `E` | Interact with an unlocked doorway |
| `Esc` | Pause / resume and access augmentation inventory |
| `T` | Toggle between automatic targeting and cursor aiming |
| Mouse | Aim plasma shots in cursor mode, select rewards, and navigate menus |
| `1`–`9` (number row or numpad) | Select the corresponding displayed upgrade or augmentation |
| `'` (apostrophe) | Open an augmentation selection (debug only) |
| `;` (semicolon) | Instantly level up once (debug only) |

## Running & Testing

Open `project.godot` in Godot 4 (the current project configuration targets 4.7) and press **F5**. Use Campaign to test room and floor progression, or Endless Waves to test combat, scaling, and augmentation builds.

## Project Structure

| File / directory | Responsibility |
| --- | --- |
| `scripts/main.gd` | Run lifecycle, room transitions, rewards, and game modes |
| `scripts/data/game_catalog.gd` | Enemy pools, augmentation and stat upgrade definitions, rarity, and meta upgrades |
| `scripts/systems/run_progression.gd` | Experience, reward choices, archetype ranks, and rerolls |
| `scripts/systems/wave_director.gd` | Enemy spawning, wave completion, and floor progression |
| `scripts/actors/` | Player, enemies, projectiles, pickups, and augmentation effects |
| `scripts/components/` | Health and armor components |
| `scripts/world/` | Room bounds, spawn positions, doors, and room interactions |
| `scripts/ui/` | Main menu, HUD, reward selection, and inventory |
| `scripts/autoload/game_data.gd` | Permanent progression and save data |
| `tests/` | Archetype smoke tests |

