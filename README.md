# Merlin — Player Buffs & Debuffs for WoW Forever

![Merlin. Your auras, your way. Player auras for WoW Forever.](.github/showcase/merlin-banner.png)

**Merlin is a lightweight, standalone buff and debuff addon for World of Warcraft Forever.** Keep your existing UI and give player buffs, debuffs, external defensives, and temporary weapon enchants their own movable icon groups.

Merlin works with Blizzard’s default UI and requires no other addons. It uses Forever’s native aura frames and lets you style icons, timers, and dispel colors with a live preview.

[Download on CurseForge](https://www.curseforge.com/wow/addons/merlin) · Open with `/merlin`

## Player auras in game

![Merlin in game showing grouped buffs, debuffs, and weapon enchants alongside a Masque skins showcase.](.github/showcase/gameplay-and-masque.png)

## Move and customize player aura frames

![Merlin aura icons with buff timers, color-coded debuffs, external defensives, and weapon enchants.](.github/showcase/aura-groups.png)

- **Buffs** · Arrange icons in rows or columns and sort by duration, name, or index.
- **Debuffs** · Read dispel types from colored borders and optional corner badges.
- **Externals** · Give incoming defensive buffs their own movable group.
- **Weapon enchants** · Keep temporary enchants beside your buffs, move them as a group, or position the main-hand, off-hand, and ranged slots independently.

Use `/merlin unlock` to drag the groups. Anchor them to the screen, minimap, or buffs where available, then fine-tune offsets, spacing, and growth direction.

![Merlin in move mode, with separate drag areas for Buffs, Debuffs, Externals, and Weapon Enchants.](.github/showcase/aura-movers.png)

## Preview timers, stacks, and dispel badges

![The Merlin Debuffs tab with a live sample strip, dispel badges, timer formatting, and layout controls.](.github/showcase/debuffs-preview.png)

The preview strip updates as you change icon size, timer and stack text, cooldown swipes, and dispel badges. Pick from six timer formats and set warning colors, countdown thresholds, and sub-10-second decimals. Forever's native aura buttons handle the actual effects, tooltips, and right-click buff cancellation.

## Masque skins and custom border textures

### Masque skins

Apply Masque skins per group. Enable **Use Masque** in **Settings → Appearance**, then reload.

### Custom border textures

Pick a texture from **Settings → Border → Texture**. Install **LibSharedMedia-3.0** and a media pack that provides border textures to expand your choices.

![Color-coded debuffs with custom border textures and dispel badges.](.github/showcase/custom-border-textures.png)

## Set up different layouts for different roles

![Merlin Settings with border and timer colors, profile reset controls, and import and export buttons.](.github/showcase/settings-preview.png)

Pick **Default**, **Role**, or **Class** independently for each group. For example, give your healer a prominent Debuffs group while keeping your usual Buffs layout. Share a full setup or just selected overrides with `!MERLIN1!` import and export strings.

## Get started

Install Merlin for **WoW Forever 1.60.1+** using the CurseForge app, or download the ZIP from [CurseForge Files](https://www.curseforge.com/wow/addons/merlin/files) and extract the `Merlin` folder into `World of Warcraft/_forever_/Interface/AddOns/`. Restart the game or run `/reload`.

| Command | Action |
| --- | --- |
| `/merlin` | Open or close settings. |
| `/merlin unlock` | Show draggable group movers. |
| `/merlin lock` | Lock the groups. |
| `/merlin reset` | Reset group positions. |

Settings and movers are available outside combat, boss encounters, and PvP matches. Optional integrations include **Masque** for per-group skins and **LibSharedMedia-3.0** for registered fonts and border textures.

## Inspiration

Merlin is named for the small falcon, a nod to Tomber’s Raven. Both of Tomber’s player aura addons inspired Merlin. [Raven](https://www.curseforge.com/wow/addons/raven) · [Bufflehead](https://www.curseforge.com/wow/addons/bufflehead)

The configuration screenshots show Merlin’s built-in sample auras in the Forever emulator. Licensed under the [MIT License](LICENSE).
