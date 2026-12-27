# Changelog

## 1.0.1

Fixes from a code review, checked with simulated server and client tests.

- The victim no longer keeps the snatched weapon in the weapon wheel on qs-inventory, tgiann-inventory and codem-inventory
- Two snatches close to each other no longer cancel each other's animation, prop and minigame
- ox_inventory: when its "in hand" slot did not match the weapon the player held, a different weapon could be taken. It now has to match
- A second player can no longer join a snatch while your `CanSnatch` function is still running
- Safe zones are checked again after the minigame
- qb-inventory and ps-inventory: the victim's inventory is locked during the minigame, so the weapon cannot be dropped to escape
- The qb-core and es_extended objects are read once instead of on every call
- New setting `Config.Inventory.CodemSlots` (default 60)

## 1.0.0

First release.

- Synced two-person snatch animations for long guns and pistols
- The weapon item moves from victim to attacker
- Optional minigame that lets the victim keep the weapon
- Target option and `/snatch` command
- Cooldowns, safe zones, blocked weapons, ace permission and Discord log
