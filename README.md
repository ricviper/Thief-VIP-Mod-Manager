# VIP Mod Manager (VMM)
### For Thief: The Dark Project Remastered
**Your mods. Your priorities. Your Thief.**

Independent, open-source Windows mod manager by Thief VIP Studio. From Taffers, for Taffers.

[Download the beta](https://github.com/ricviper/Thief-VIP-Mod-Manager/releases) | [Português brasileiro](README-PTBR.md) | [Workshop guide](WORKSHOP.md) | [Changelog](CHANGELOG.md)

We built the VIP Bridge so our Brazilian Portuguese translation would load only for its fan mission. The VMM grew from that idea: it gives translations, HUDs and other mods their own load order and priority in each campaign.

## Features

- Steam and GOG support; automatic installation discovery and manual folder selection.
- Individual campaign profiles and a default profile. Assign Off, Normal or VIP independently. VIP is for resources that must override the campaign itself; use Normal whenever possible.
- Automatic profile synchronization on game startup and campaign selection, without repeatedly editing configuration files.
- Import native mod settings and reconcile supported changes from the game's menu. Refresh installed mods and campaigns; search by title or filename.
- Steam Workshop inventory and support for normal load paths. Certain Workshop mods require a local KPF: see the tested NTFS hard-link workaround in WORKSHOP.md.
- Detect inactive duplicate Workshop entries backed by the same hard-linked local file. Active entries remain visible for safety. Link creation and maintenance are manual.
- Save/export profiles and import/export portable ModLists without distributing game assets.
- Four UI languages: English, Brazilian Portuguese, Russian and Simplified Chinese. First launch asks for the edition; VMM remembers the last edition and selected campaign independently.
- Automatic local backups and restore; official resources protected. Internal conservative limits of 255 UTF-8 bytes per chain and 63 combined paths remain enforced, even though the capacity meter is no longer displayed.

## Installation

1. Download the ZIP from Releases and extract the entire folder to a writable location.
2. Start Thief at least once and close it. The game must be closed when applying VMM settings.
3. Enable the **-local** argument. Steam: Properties > General > Launch Options. GOG: create or edit an executable shortcut and append the argument after the quoted target, for example "C:\Games\Thief The Dark Project Remastered\Thief1Remastered.exe" -local . Keep any existing arguments. The optional -skipmovies flag skips introductory movies. Always launch using the configured shortcut/launch option.
4. Run Thief VIP Mod Manager.vbs. Windows PowerShell 5.1 and WinForms are used; no separate runtime is normally required on Windows 10/11. The launcher uses a process-scoped execution policy.
5. Select Steam or GOG. Choose the default profile or a campaign, configure mods, and click Save. Repeat for other campaigns as desired.
6. With the game closed, click Apply. VMM compiles all saved profiles and installs the local Lua hook. Launch Thief with -local. The active campaign's profile is applied at the main menu and when selecting another campaign.
7. To remove the integration, close the game and use Settings > Restore. Keep your backups. VMM does not repack or redistribute campaign or game assets.

## Compatibility and safety

Local validation included Steam before and after its December 11 hotfix, GOG, the original campaign, Endless Rain, The Black Parade, translations, BONK and TDS HUD. The developer also tested HD replacement priority. These are local results, not a guarantee of every configuration. Community testing is welcome.

Steam and GOG can share the same Saved Games configuration. VMM keeps their profiles separate and guards against conflicting active integration ownership. Restore the current edition before switching integration to the other if both share the INI. Use local FM ZIP/KPF archives with valid campaigninfo.json. Unpacked campaigns are not supported by this beta.

The startup hook reads the native selected campaign and uses exact known aliases; if it cannot identify the campaign, it logs an error and avoids guessing. The game build and third-party compatibility still need broader testing. Custom local menu scripts and other priority writers may conflict; VMM refuses unknown runtime ownership rather than silently replacing it. Native dependency handling and automatic Workshop linking are not implemented.

## Feedback

Report your VMM version, game edition/build, campaign, mod names, profile states, load order, reproduction steps and relevant [VMM CONTEXT 07] log lines. Remove personal paths and account details before sharing. No telemetry or automatic log upload. Profiles and backups are stored under %LOCALAPPDATA%\ThiefVIPPriorityManager.

MIT license. Not affiliated with or endorsed by Nightdive Studios or the rights holders.