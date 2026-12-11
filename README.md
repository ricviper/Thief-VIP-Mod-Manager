# VMM - VIP Mod Manager

### For Thief: The Dark Project Remastered

VMM is a free Thief Remastered mod manager for KPF mods, fan missions, translations and graphics overrides. [Official project page at Conselho dos Guardiões](https://conselhodosguardioes.com.br/oficina/tvmm) | [Download the public beta](https://github.com/ricviper/Thief-VIP-Mod-Manager/releases/tag/v0.3.5-beta).

**VMM for Thief Remastered** - Your mods. Your priorities. Your Thief.

An independent, open-source Windows mod manager for Thief: The Dark Project Remastered, developed by the Thief VIP Studio. **From Taffers, for Taffers.**

## Why use VMM instead of the built-in mod selector?

The native selector remains useful for global mod management. VMM adds saved campaign-specific configurations and a VIP priority layer, designed to override resources inside fan missions without repacking the missions themselves.

- **VIP priority:** promote translations, HD resource packs and compatible replacements above campaign resources. Arrange multiple VIPs in priority order.
- **Per-campaign profiles:** different mod sets for the original campaign, expansion and installed fan missions.
- **Modular configuration:** activate, deactivate and prioritize each KPF independently. Switching campaigns selects the associated saved profile.
- **Default profile:** a clean starting point with the observed official settings, no community mods enabled initially. Customize it or apply one profile to all campaigns.
- **ModLists:** import/export a reusable mod configuration as JSON; share the recipe, not the copyrighted game assets. Export/import the whole profile collection separately.
- **Visual priority queue:** inspect active mods and change their order. Normal by default; VIP when needed.
- **Inventory search and refresh:** rescan installed KPFs, find by name or filename, and disable missing references after renaming or deleting a file.
- **Engine capacity meter:** checks the shared registered paths across all saved profiles, including disabled registrations, and the VIP chain. Conservative 255-byte limit per chain and 63 combined paths.
- **Official resources:** displayed separately and protected in this beta. Their native state is preserved.
- **Four interface languages:** English, Brazilian Portuguese, Russian and Simplified Chinese.
- **Local backup and restore:** preserves the original load declarations and local runtime before changes. No game assets or KPFs are redistributed or repacked by VMM.

## Install and use (public beta, Windows Steam)

1. Download the ZIP from Releases, extract the complete folder somewhere writable. Do not run scripts from inside the ZIP.
2. Run the game at least once, then close it. In Steam, open the game's Properties > General > Launch Options and add -local (preserve your other options).
3. Open Thief VIP Mod Manager.vbs. It uses Windows PowerShell 5.1 and WinForms; no separate runtime installation is required on a typical Windows 10/11 PC. The launcher sets the execution policy only for its own process. Source code is available for inspection.
4. Select the campaign and choose Off, On or VIP for the mods. Save your profile and repeat for other campaigns as desired.
5. With the game closed, click Apply. This compiles the saved profiles and installs the local campaign hook. Launch Thief normally and switch campaigns from the game.
6. To undo integration, close Thief and choose Settings > Restore installation. Keep the backups in your local application data folder.

## VIP use case: translations and HD packs

Use a normal mod whenever that is sufficient. VIP is intended for replacements that the FM's own resources would otherwise override. An independently assembled HD KPF was tested successfully by the developer only in VIP mode. Create such packs from your own legally acquired installation, following the correct resource directory layout; no HD game assets are included. If two VIPs contain the same file, their order matters.

## Beta status and compatibility

The Context 07 runtime has been tested with real Steam campaigns, translations and modular community mods in the developer's installation. The public first-install/restore path has passed isolated filesystem tests; clean-install in-game behavior, other game builds, Continue, and third-party combinations still need community testing. GOG integration is not validated and is disabled in this beta. Official hidden KPFs cannot be managed like ordinary mods. Custom local menus and other priority writers are not supported for initial installation: the installer refuses to overwrite them. Back up and restore your original local menu/configuration before using VMM. The native dependency mechanism remains research, not a supported feature.

## Help improve VMM

Please report behavior through GitHub Issues: version, game build/store, campaign, mod filenames, states and priority order, expected vs actual behavior, reproducible steps and relevant [VMM CONTEXT 07] lines from kexengine.log. Remove personal paths and account details before sharing. No automatic telemetry or remote upload is included; feedback is voluntary.

Profiles and logs are kept under %LOCALAPPDATA%\ThiefVIPPriorityManager. Source is MIT-licensed. Thief and its assets belong to their respective owners. This project is not affiliated with or endorsed by Nightdive Studios or the rights holders.

[Portuguese instructions](README-PTBR.md)