# VMM v0.3.6E — Steam validation checkpoint
Date: 2026-12-11. Experimental pre-release; not a final release.

## Automated regression test (rerun before publication)
Tests-PublicBeta.ps1, exit code 0:
- PASS clean install, reapply, restore and unrelated setting preservation
- PASS external script protection

## Manual validation history
- 0.3.6C: migration from VIP Bridge, imported campaign-specific VIP associations, retained common BONK mod, disabled Endless Rain while Black Parade retained VIP; runtime log confirmed campaign-specific promotion.
- 0.3.6D: automatic creation of missing empty local directory; runtime installation remains explicit via Apply.
- 0.3.6E: Workshop mod inventory and ordinary activation/ordering support; Steam Workshop compass (TDS HUD, 3852616674) and local BONK loaded together. Operator confirmed refreshed UI and native-menu synchronization behavior.
- 0.3.6E standalone runtime hash matched its installation record. No crash dump found in the game save directory; log shows shutdown.

## Sanitized game log evidence (21:01–21:03 local time)
```text
21:01:53 [VMM CONTEXT 07] installed
21:01:55 [VMM CONTEXT 07] campaign=workshop:3849793366 profile=individual
21:01:55 [VMM CONTEXT 07] apply; sort steps=2
21:01:55 [VMM CONTEXT 07] native apply returned
21:01:55 [VMM CONTEXT 07] VIP workshop:3849793366 kpf:/mods/PTBR-CDG_3849793366+./res+kpf:/ubermod
```
The final native mod_path retained the compass and Endless Rain translation, and omitted BONK after native-menu changes. Saved VMM profiles still had BONK enabled; imported UI changes are not persisted until an explicit save/apply. Black Parade VIP remained in the saved profile, but was not exercised in this particular log.

## Limitations / next tests
- GOG not homologated. Community report confirms the older HD bridge can work on GOG with -local and local campaign identification; this is not VMM validation.
- Test local ZIP/KPF campaigns and unpacked campaign directories in VMM.
- Workshop direct VIP and native-menu reordering synchronization not validated/implemented respectively.
- RmlUi variable-address warnings and attempts to open empty-name .kpf/.zip files appeared; cause not established.
- Exact tested source retained, including existing older beta label in the interface and documentation. No personal paths, saves, full logs or game assets distributed.

## PT-BR
Checkpoint experimental da Steam. Migração da ponte, criação automática de local, carregamento da bússola do Workshop e VIP da Endless Rain confirmados; sincronização do BONK aprovada pelo operador, com persistência dependente de salvar/aplicar. Testes automatizados acima passaram. GOG, FMs descompactadas, VIP direto do Workshop e sincronização de reordenação nativa permanecem pendentes.
