# Armor

Each piece covers one area and has two numbers: share of **bullet** damage stopped and share of **melee/zombie** damage stopped. Tables: [[Vests]], [[Helmets and Masks]]. Militia kevlar: Kevlar Coat (body 18% / 30%), Kevlar Pants (limbs 20% / 30%).

## Rules
- Areas: Head, Body, Limb. Only pieces covering the hit area count.
- Multiple pieces on one area multiply (coat under a vest both help).
- **Durability** (0–100) wears down: -0.6 per bullet hit, -0.25 per other hit.
- Worn armor protects less: at 0 durability it still gives 40% of its value.
- Explosions use the melee number against the body.

Formula: `cut = share × (0.4 + 0.6 × durability/100)`.

Damage numbers: [[Guns]], [[Zombies]], [[Mega Zombie]].
