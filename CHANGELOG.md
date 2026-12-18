# VMM v0.3.8 Beta

## New
- Batch multi-selection, global selected-mod actions and full-profile Apply & Save for all campaigns.
- Smart Mod Installer: KPF, ZIP with KPF, recognized resource folder; drag & drop; gold confirmation.
- Automatic Steam Workshop hard links, identity checks, migration and verified orphan cleanup; blue Workshop badges.
- Clickable date column (local creation date, newest/oldest), remembered sorting, expanded search, compact ON/OFF/VIP labels.
- Official resources in a separate drawer; community priority ordering preserved.
- Normal mod_path byte cap removed for hotfix 1.1.2+; VIP 255-byte and combined 63-path guards retained.
- Restore profile, restore installation and reactivation fixes; validated MCM menu revision preserved; unknown runtime/menu guards retained.
- Fixed native sorting across hidden official slots and global apply/runtime mismatch.

## Validation
Full live Steam regression including startup after reboot, independent/global profiles, Workshop subscribe/unsubscribe, TDS HUD, restoration and reactivation. GOG new-version live tests pending; official relative ordering is not guaranteed. Steam source replacement tested in an isolated fixture, not a live Workshop update.

## Português brasileiro
- Operações em lote, instalação inteligente, arrastar e soltar, perfis globais aplicados ao jogo.
- Workshop integrado por Hard Links automáticos, limpeza segura de vínculos e selo azul.
- Coluna Data, busca ampliada, ON/OFF/VIP, recursos oficiais separados.
- Compatibilidade hotfix 1.1.2+, restauração e reativação com MCM validado, proteção de arquivos desconhecidos.
- Validação real Steam; GOG e atualização real de arquivo Workshop ainda precisam de testes comunitários.


# VMM v0.3.7 Beta — Steam + GOG

## Since v0.3.5-beta / v0.3.6E checkpoint

### New
- GOG detection and local campaign ZIP/KPF support; separate edition-specific profiles, integration state and backups.
- Steam Workshop inventory distinguishes mods from campaigns and supports native normal paths.
- Real NTFS hard-link identity detection; hide inactive duplicate Workshop entries without hiding active conflicts.
- Automatic active-campaign synchronization at initial main menu, including individual normal and VIP plans; existing campaign selection hook retained.
- Native mod-state reconciliation using saved plans and verified session context.
- First-run Steam/GOG choice, remembered edition and independent last campaign per edition.
- Inventory refresh, search and missing-mod handling refinements.
- Compact centered golden confirmation, with checkmark above text, shown only after save or successful apply/save.
- Removed visible character counter; safety limits retained.
- Localized new interface messages in EN, PT-BR, RU and Simplified Chinese.

### Research and validation
- Steam hotfix compatibility locally tested; the conservative 255-byte chain and 63 combined path limits remain.
- Workshop TDS HUD direct loading failed even when the experimental VIP path was accepted. A local NTFS hard link solved the tested case without copying archive data.
- GOG local campaign aliases confirmed in runtime logs. The -local flag works when correctly specified.
- Native profile import, runtime installation, normal mods, VIP translations, campaign transitions and startup behavior tested locally. Community coverage still needed.
- Shared Steam/GOG configuration ownership guarded; unknown local scripts protected.
- No automatic Workshop link creation/maintenance, launch button, dependency automation or universal compatibility claim.

## Português brasileiro

- Suporte GOG, perfis e backups por edição, campanhas ZIP/KPF locais.
- Inventário Steam Workshop e detecção de Hard Links reais, ocultando duplicatas inativas.
- Descoberta: a bússola TDS HUD funciona via KPF local vinculado ao Workshop, sem duplicar os dados. Prioridade VIP direta do Workshop não resolveu esse caso.
- Perfil individual aplicado automaticamente na inicialização e nas trocas de campanha.
- Importação e reconciliação de alterações nativas; atualização do inventário.
- Escolha inicial Steam/GOG; memoriza edição e campanha por edição.
- Aviso dourado compacto central, confirmação de salvar/aplicar; remoção do contador visual, com limites internos preservados.
- Quatro idiomas, novas mensagens localizadas.
- Validação local Steam/GOG, traduções, BONK, bússola e prioridade VIP. Mais testes comunitários são bem-vindos.
- Criação e manutenção automática de Hard Links, botão de inicialização e dependências ainda não implementados.