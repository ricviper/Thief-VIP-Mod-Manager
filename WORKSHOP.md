# Steam Workshop integration — v0.3.8 Beta

## English
Subscribe in Steam, wait for the download, close Thief and refresh VMM. Supported single-archive Workshop mods receive a local alias vmm_ws_ITEM_ID.kpf through a real NTFS hard link; no archive data is copied. Configure ON or VIP as needed and Apply & Save. A blue WORKSHOP badge identifies linked entries. Workshop FMs are not converted.

VMM checks file identity, not just names. It can reuse an existing manual hard link without claiming ownership, and update its own link if Steam replaces the source. Live Steam replacement during an update is not yet validated; the behavior is covered by automated tests. If you unsubscribe, refresh and Apply & Save: VMM verifies Steam's manifest, completed downloads and missing source, removes the owned alias from all profiles/runtime, then removes only its own link. Manual links and unrelated files remain. If Steam state is ambiguous, VMM retains the link and warns. Never edit linked archives.

Both paths must be on the same compatible NTFS volume. Cross-volume, permission, multi-archive or unsupported layout cases may require author-approved manual installation. VMM does not silently copy archives or resolve dependencies. Do not run the game while applying. Normal is recommended unless VIP is necessary.

Discovery: direct Workshop loading did not execute the expected TDS HUD database modification and script, even with VIP. A local hard link fixed the tested case, and real gameplay confirmed TDS HUD rendering. Not a claim of universal mod compatibility.

## Português brasileiro
Inscreva-se no Steam, aguarde o download, feche Thief e atualize o VMM. Mods Workshop de arquivo único compatível recebem um alias local vmm_ws_ID.kpf via Hard Link NTFS real, sem copiar dados. Configure ON ou VIP e clique em Aplicar e salvar. O selo azul WORKSHOP identifica os vínculos. FMs não são convertidas.

O VMM verifica identidade do arquivo, reutiliza vínculos manuais sem assumir sua propriedade e pode atualizar seus próprios links quando a Steam substitui o arquivo. A substituição foi testada de forma automatizada, ainda não em atualização real da Steam. Ao cancelar a inscrição, atualize e aplique: após verificar o manifesto, a conclusão dos downloads e a ausência do arquivo, o VMM limpa perfis e runtime e remove apenas o vínculo que criou. Links manuais e arquivos alheios são preservados. Se a situação da Steam for ambígua, mantém o vínculo e avisa. Nunca edite um arquivo vinculado.

As pastas devem estar no mesmo volume NTFS. Outros discos, permissões ou formatos não suportados podem exigir instalação manual autorizada pelo autor. Não há cópia automática nem resolução de dependências. Utilize ON sempre que possível, VIP quando necessário.

Descobrimos que o TDS HUD não executava seus scripts e DML por carregamento direto do Workshop, mesmo em VIP. O Hard Link resolveu o caso confirmado em jogo; não garante compatibilidade universal.