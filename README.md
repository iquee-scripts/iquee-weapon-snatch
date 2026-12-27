# iQuee Weapon Snatch

Snatch the weapon out of another player's hands. Free, with fully editable source code, by **iQuee Store**.

![Preview](docs/preview.gif)

**[Download](https://github.com/iquee-scripts/iquee-weapon-snatch/releases/latest)** | **[Discord](https://discord.gg/Hu4du7BKvX)**

- Custom two-person snatch animations: one for long guns, one for pistols
- The real item moves: ammo, attachments, durability and serial number go with it
- Optional one-press minigame that lets the victim hold on to the weapon
- Works through your target resource or with `/snatch`
- Cooldowns, safe zones, blocked weapons, optional ace permission, Discord log

## Requirements

- OneSync enabled
- Nothing else. Framework, inventory and target resource are detected automatically

## Install

1. Download `iquee_weapon_snatch-v1.0.1.zip` from [Releases](https://github.com/iquee-scripts/iquee-weapon-snatch/releases/latest) and unpack it.
2. Put the `iquee_weapon_snatch` folder in your `resources` folder. Keep the folder name.
3. Add this to `server.cfg`, below your framework, inventory and target resource:

   ```
   ensure iquee_weapon_snatch
   ```
4. Restart the server. Look through `config.lua` and `locale.lua` if you want to change anything.

## How to use it

Stand close to an armed player with your target key and pick **Snatch Weapon**, or type `/snatch`.
If the minigame is on, the victim has a moment to press the key in the green zone. Hit = they keep the weapon. Miss = it is yours.

## Supported inventories

| Inventory | Item moves | Drawn right away |
|---|---|---|
| ox_inventory, qb-inventory, ps-inventory, ESX loadout | Yes | Yes |
| qs-inventory, tgiann-inventory, codem-inventory | Yes | No, the attacker takes it from the inventory |

With the ESX loadout, ammo, attachments and tint move along; there is no serial number or durability there.
Using something else? Add it to the table at the top of `server/inventory.lua`. Without a supported inventory only the animation plays.

## Supported target resources

ox_target, qb-target, qtarget, sleepless_interact, sd-interact, interact and envi-interact, plus resources that answer under the name `ox_target` or `qb-target`.
Without any of these, `/snatch` still works.

## Settings

| File | What is in it |
|---|---|
| `config.lua` | Distance, target, inventory, minigame, cooldowns, safe zones, weapon lists |
| `config_server.lua` | Discord webhook and `CanSnatch`, a function for your own rules (jobs, duty, events) |
| `locale.lua` | Every text players see |

To limit who can snatch, set `Config.Ace = 'iquee.snatch'` and add this to `server.cfg`:

```
add_ace group.admin iquee.snatch allow
```

## Good to know

- Launchers, miniguns, one-handed SMGs, melee and thrown weapons cannot be snatched.
- Addon guns work through their GTA weapon group. Add them to `Config.Weapons` to choose the animation yourself.
- The weapon moves when the animation starts, so logging out halfway does not save it.
- While the minigame runs the victim's inventory is locked on ox_inventory, qs-inventory, qb-inventory and ps-inventory, so the weapon cannot be dropped to escape. tgiann and codem have no lock we can reach: there a dropped weapon simply cancels the snatch.
- codem-inventory is read up to the slot set in `Config.Inventory.CodemSlots` (60). Raise it if your players have more slots.
- On steep slopes feet can clip or float a little during the animation.

## Help

Tested in game with ox_inventory and ox_target. The other systems were built from their documentation or code and checked with simulated versions, so please report anything that does not work.

Open an issue, or ask in the [iQuee Store Discord](https://discord.gg/Hu4du7BKvX). Tell us your framework, inventory and target resource, and copy the `[iquee_weapon_snatch]` lines from F8 and the server console.

## License

See `LICENSE`. In short: use it and change it for free, keep the credit, do not sell it.
