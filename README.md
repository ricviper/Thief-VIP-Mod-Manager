# VIP Mod Manager (VMM) — v0.3.8 Beta
### For Thief: The Dark Project Remastered
**Your mods. Your priorities. Your Thief.**

Independent, free, open-source Windows mod manager by Thief VIP Studio. From Taffers, for Taffers.

[Releases](https://github.com/ricviper/Thief-VIP-Mod-Manager/releases) | [Português brasileiro](README-PTBR.md) | [Workshop guide](WORKSHOP.md) | [Changelog](CHANGELOG.md)

## Features
- Independent campaign profiles and a default profile. ON, OFF and VIP states; VIP overrides campaign resources. Configure once, switch campaigns in-game.
- Automatic campaign and mod detection, startup synchronization, load-order controls, search and date sorting. Official resources are protected and hidden in a separate drawer.
- Multi-select and batch actions, apply a selected mod across campaigns, or apply the entire current profile to all campaigns.
- Smart Mod Installer: drag and drop a supported KPF, ZIP containing a KPF, or a recognized mod resource folder. Executable installers are not run.
- Steam Workshop: automatic zero-copy local hard links for supported mod archives on the same NTFS volume, safe identity-based replacement and confirmed unsubscribe cleanup on Apply & Save. Workshop campaigns remain separate.
- Steam/GOG edition detection and separate profiles; import/export profiles and ModLists; backups, restore and four UI languages (EN, PT-BR, RU, zh-Hans).

## Installation and upgrade
1. Extract the entire release ZIP into a writable folder. Keep your previous version and profile backups until satisfied.
2. Start Thief once and close it. Use game hotfix 1.1.2 or newer.
3. Add **-local** in Steam Properties > General > Launch Options. On GOG append it after the quoted executable in a shortcut target, e.g. "C:\Games\Thief The Dark Project Remastered\Thief1Remastered.exe" -local.
4. Launch **Thief VIP Mod Manager.vbs**. Uses Windows PowerShell 5.1 and WinForms on Windows 10/11. Execution policy is process-scoped.
5. Select Steam or GOG, choose a campaign, set mod states and order, then **Apply & Save** with Thief closed. Repeat as needed. Use the gear menu's **Apply & save for all** to replace individual profiles with the current profile.
6. Start Thief with -local. VMM does not need to remain open.
7. Reset profile returns an individual campaign to the saved default; resetting the default retains individual overrides and restores official resources in the default. Apply & Save to update the game.
8. Gear > Restore installation removes VMM integration and restores previous load declarations, preserving mod archives and saved profiles. Apply & Save to reactivate.

## Compatibility and limits
The previous beta was tested on Steam and GOG. This release's full live regression cycle was performed on Steam; GOG users are invited to test the new version. Windows only; native Linux/Steam Deck UI is not validated. Local FMs must have a valid campaigninfo.json in ZIP/KPF format. Steam and GOG can share the INI; restore the active edition before switching integration if so.

Game hotfix 1.1.2 removed the old normal mod_path byte cap. VMM retains conservative limits of 255 VIP bytes and 63 combined paths. Community mod order is verified where the native model exposes it; the relative order of hidden official resources is not guaranteed. Date sorting uses local file creation time, not publication time, and does not affect priority.

Unknown local menu scripts are protected. A specifically validated MCM menu revision is allowed, with exact file hashes; other revisions may require further compatibility testing. Do not combine independent VIP priority writers. Automatic Workshop dependency resolution is not implemented. See WORKSHOP.md for limits and troubleshooting.

## Feedback
Report VMM version, edition/build, campaign, mod states, reproduction steps and relevant [VMM CONTEXT 07] lines from kexengine.log. Remove personal information. Profiles and backups are stored in %LOCALAPPDATA%\ThiefVIPPriorityManager. No telemetry or automatic log upload. No game assets distributed.

MIT license. Not affiliated with or endorsed by Nightdive Studios or the rights holders.