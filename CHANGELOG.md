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