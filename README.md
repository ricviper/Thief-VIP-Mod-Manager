# VIP Mod Manager v0.4.0 RC1
### Thief: The Dark Project Remastered
**One manager. Two interfaces. Your Thief.**

An independent, open-source Windows mod manager by Thief VIP Studio / Conselho dos Guardioes. From Taffers, for Taffers.

[Português brasileiro](README-PTBR.md) | [Workshop guide](WORKSHOP.md) | [Changelog](CHANGELOG.md)

## What is VMM?
VMM Desktop (VMMd) configures mods outside the game. VMM Integrated (VMMi) extends the native Extras > Mods menu. Once integrated, both interfaces share campaign profiles and VIP priorities. Configure the Dark Project, The Black Parade, Endless Rain and other supported campaigns independently. The active campaign's profile is applied automatically when switching campaigns.

- Enable, disable, reorder and assign VIP priority to mods.
- VIP allows resources such as translations and HD replacements to override campaign resources. Use Normal for ordinary mods.
- Automatic inventory detection, per-campaign profiles and a default profile.
- Desktop UI in English, Brazilian Portuguese, Russian and Simplified Chinese; added integrated controls in English.
- Workshop recognition and optional automatic hard-link synchronization on Steam.
- Import/export ModLists, local backups, protected official resources.
- Install, migrate and uninstall VMMi from the Desktop settings menu; recover archived integrated profiles on reinstall.

## Requirements and support
Windows 10/11 with Windows PowerShell 5.1, WinForms and Windows Script Host. Extract the entire ZIP to a writable permanent folder. The integrated mode is validated locally on the Steam build supported by the included SHA-256 manifest. If the game updates, the installer refuses an unknown base.kpf. GOG Desktop support is inherited from earlier versions; the new integrated mode and current RC have not been homologated on GOG. VMMi installation and AutoSync are Steam-only in this RC.

## Quick start (Steam)
1. Start the game once, then close it. Under Steam > game Properties > General > Launch Options, add **-local** while keeping existing arguments. Optional: -skipmovies.
2. Run **Thief VIP Mod Manager.vbs**, select Steam and locate your game if necessary.
3. Choose either mode:
   - Desktop only: configure each campaign and click Apply & Save with the game closed. The desktop runtime applies saved profiles at startup and campaign selection.
   - Integrated: use the gear menu > Install VMMi. If a supported Desktop runtime already exists, the installer migrates its applied profiles. Close any other VMM windows before migrating.
4. After installing VMMi, launch Thief normally. Open Extras > Mods, configure your current campaign and apply changes. Switch campaigns to configure them independently. Close the game normally before reopening VMMd; its refresh reads the shared profiles. Do not use both interfaces to edit profiles simultaneously.
5. Optional: gear menu > Workshop AutoSync. Completely exit Steam when prompted, confirm, then restart Steam. See WORKSHOP.md.

## Removing or reinstalling VMMi
Close Thief. Gear menu > Uninstall VMMi. Exit Steam too if AutoSync is enabled. The uninstaller removes owned overrides and owned Workshop links, archives integrated profiles and restores supported original MCM files. It does not delete saves or third-party KPFs. Existing native mod selections may remain; VIP promotion is removed. Reinstall VMMi from the gear menu to recover the archived profiles. If a referenced mod/campaign is absent, or the combined metadata exceeds the storage limit, recovery refuses the operation rather than losing data. Keep the same game/config paths for automatic recovery.

Restore Installation is the separate legacy Desktop-runtime restoration action. Do not use VIP Bridge or another priority writer concurrently. An unrecognized local override is protected, not overwritten.

## MCM compatibility
MCM is optional and is not included. Install it according to its author's instructions **before** installing VMMi. The installer recognizes the exact locally validated MCM revision, merges the required menu hooks and marks VMM metadata as non-config data. Other revisions or modified files may be refused. If installing/updating MCM after VMMi, uninstall VMMi first. Uninstalling VMMi restores the verified original MCM files and retains MCM settings. Compatibility does not imply endorsement by the MCM author.

## Limits and feedback
Integrated profiles share a 960-byte archived metadata budget with MCM. The conservative VIP chain limit is 255 bytes; the Desktop compiler also checks the combined path count. VMMi does not implement dependency resolution or guarantee that every mod combination is compatible. Use shorter mod filenames or fewer active mods if a limit is reached; do not rename Workshop-managed aliases manually. Local FM support expects recognized ZIP/KPF archives with campaign metadata.

The RC passed local functional tests on Steam: clean install, persistence, shared profiles, Workshop AutoSync, unsubscribe cleanup, uninstall, legacy migration, and MCM coexistence. Interface installation/uninstallation, profile recovery, and four Desktop languages were also exercised. The combined legacy migration + MCM path and GOG still need broader validation.

Report edition, build, VMM version, campaign, mods, steps and relevant VMM CORE / VMM CONTEXT log lines. Remove personal information from logs before sharing. Backups and logs live under %LOCALAPPDATA%\ThiefVIPPriorityManager. No telemetry or automatic log upload.

Repository: https://github.com/ricviper/Thief-VIP-Mod-Manager

MIT license. Independent project; not affiliated with Nightdive Studios.
