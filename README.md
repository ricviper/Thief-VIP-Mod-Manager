# VIP Mod Manager v0.4.0 RC2
### Thief: The Dark Project Remastered
**One manager. Two interfaces. Your Thief.**

Stability & Optimization Update

Independent open-source Windows mod manager by Thief VIP Studio / Conselho dos Guardiões. From Taffers, for Taffers.

[Português brasileiro](README-PTBR.md) | [Workshop guide](WORKSHOP.md) | [Changelog](CHANGELOG.md)

## The complete manager
VMMd is the recommended complete Desktop tool: manage independent campaign profiles, VIP priority, load order, ModLists, missing entries, inventory and settings. VMMi extends Extras > Mods inside the game. With VMMi installed, both interfaces share the same profiles and apply the selected campaign automatically. You may also use the optional standalone VMMi installer without the Desktop application. Do not install the integrated runtime twice.

## Requirements
Windows 10/11, Windows PowerShell 5.1, WinForms and Windows Script Host. Extract the entire ZIP to a permanent writable folder. The integrated installer verifies the supported game build. RC2 was tested locally on Steam. Desktop GOG support is inherited but not validated for RC2; VMMi and AutoSync are Steam-only. Linux/Steam Deck are not validated.

## Upgrading from RC1 or moving VMM
Close Thief and other VMM windows. In the old VMM use gear > Uninstall VMMi, exiting Steam completely when requested. This archives profiles, restores supported menu files and removes the old AutoSync wrapper. Extract RC2, run Thief VIP Mod Manager.vbs and reinstall VMMi from its gear menu. Keep the same game/config paths to recover profiles. Enable AutoSync again if desired. Do not use an older VMM to edit V2 profiles. Keep the old folder and backups until the upgrade is verified. If using only Desktop mode, close the old manager and game before opening RC2.

## Quick start
1. Start the game once and close it. In Steam launch options add -local, preserving existing arguments.
2. Run Thief VIP Mod Manager.vbs and select Steam.
3. Desktop only: configure profiles and Apply & Save with the game closed. Integrated: gear > Install VMMi. Supported legacy Desktop profiles can be migrated.
4. Launch the game and open Extras > Mods (VMM). Configure the current campaign and apply. The list is grouped VIP / enabled / gray registered-but-inactive / available; visual grouping does not alter the saved native order.
5. Optional: gear > Workshop AutoSync. Exit Steam completely when requested, confirm and restart Steam. See WORKSHOP.md.
6. Close the game before editing with VMMd. Do not edit from both interfaces simultaneously.

## Missing entries and storage
Integrated profiles preserve missing mod and campaign preferences. VMMd indicates missing mods; VMMi hides unavailable entries. Reinstall to recover saved order and VIP intent, or explicitly remove a missing entry in VMMd. Integrated Workshop AutoSync preserves preferences after confirmed unsubscribe. Legacy Desktop-only cleanup does not offer the same guarantee. Use Optimize Load Paths to remove obsolete custom registrations without deleting mod archives.
The shared VMM/MCM metadata budget is 960 bytes. V2 automatically reduces repeated IDs; the smaller V1/V2 format is chosen. A 255-byte VIP chain limit remains. Oversized changes are refused rather than silently truncating profiles.

## MCM and removal
MCM is optional and not bundled. Install a supported MCM before VMMi. MCM 1.5.3 is validated; AutoSync can repair recognized overwritten integration files. Unknown revisions are protected. Uninstall VMMi before updating to an unknown revision. To remove VMMi, close Thief, use gear > Uninstall VMMi and exit Steam completely if AutoSync is enabled. Profiles are archived; supported original MCM files are restored. Saves and third-party mods are preserved. Reinstall at the same game/config paths to recover archived profiles, including missing entries; recovery will refuse conflicts or excessive metadata rather than overwrite data.

If a different folder configured AutoSync, disable it using that folder's manager/installer before uninstalling from another folder. Restore Installation is the separate legacy Desktop restoration option. Do not use VIP Bridge or another priority writer concurrently.

## Feedback
Backups and logs: %LOCALAPPDATA%\ThiefVIPPriorityManager. No telemetry or automatic log upload. Include edition, game build, VMM version, campaign, mods and reproduction steps. Remove personal information from logs. See CHANGELOG.md for validation and limitations.

Repository: https://github.com/ricviper/Thief-VIP-Mod-Manager

MIT license. Independent project; not affiliated with Nightdive Studios.