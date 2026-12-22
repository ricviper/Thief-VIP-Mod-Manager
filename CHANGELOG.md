# v0.4.0 RC2 - Stability & Optimization Update

## New and improved
- Compact shared profile storage V2: automatic V1 migration, lossless encoding, and selection of the smaller format. Both VMMd and VMMi read and write the same profiles.
- Global load-path cleanup and an Optimize Load Paths action in Desktop settings. Inactive custom registrations are pruned without deleting mod archives.
- Integrated profiles preserve the order and VIP priority of temporarily missing mods and campaigns. VMMd identifies missing entries; VMMi hides unavailable ones.
- Workshop AutoSync now restores saved integrated preferences after unsubscribing and resubscribing, refreshes managed hard links after archive replacement, and protects unowned files. Matching canonical local copies are recognized without claiming ownership.
- MCM 1.5.3 compatibility: native campaign hooks and settings are preserved. Recognized overwritten integration files can be repaired on Steam startup with AutoSync enabled.
- In-game Mods (VMM) identification, visual grouping (VIP / enabled / gray registered-but-inactive / available), and controller ordering hints.
- Storage preflight and low-space warnings in both interfaces; oversized edits are refused before commitment.
- Improved archive/recovery, cleanup safeguards, hash checks, backups and transactional rollback.
- Separate VMMi-only installer package, using the same integrated runtime. The complete VMMd package remains recommended.

## Validation
Local Windows/Steam tests passed for V1-to-V2 migration, shared-profile editing, campaign switching, missing local mods and campaigns, Workshop unsubscribe/resubscribe, simulated Workshop archive replacement, storage-limit rejection, controller navigation, visual grouping, simulated MCM 1.5.3 overwrite repair, and uninstall/reinstall with exact profile recovery. In the tested three-profile setup, shared metadata fell from 643 to 542 bytes; savings vary.

## Compatibility and known limits
- RC2 was tested on the supported Steam game build. GOG Desktop support is inherited but RC2 has not been validated on GOG. VMMi and AutoSync are Steam-only. Linux/Steam Deck are not validated.
- MCM auto-repair requires Steam AutoSync and recognized files; unknown revisions are not patched automatically.
- Integrated storage shares 960 bytes with MCM; the VIP chain is limited to 255 bytes. Compaction does not remove engine limits.
- Missing Workshop preference retention applies to integrated profiles, not the legacy Desktop-only runtime.
- Combined legacy Desktop migration with MCM still needs broader testing.
- When upgrading from RC1 or relocating VMM, uninstall the old VMMi and disable its AutoSync before moving files. Reinstall from RC2 using the same game/config paths. Do not use older VMM versions to edit V2 profiles.

## v0.4.0 RC1 - Unified VMM
- Unified Desktop and native in-game management with shared campaign profiles and VIP priorities.
- Optional Workshop AutoSync with verified local aliases and owned link cleanup.
- Integrated installation, migration, removal and profile archive/recovery.
- Supported MCM coexistence and original-file restoration.
- Four Desktop languages and English integrated controls.

## Previous development
- v0.3.8: normal load-order advisories, hotfix-compatible mod_path handling, profile and interface improvements.
- v0.3.7: Steam/GOG Desktop, dynamic campaign profiles, Workshop inventory, portable ModLists and four languages.
