# Workshop compatibility — zero-copy local KPF installation

## English

**Discovery:** a Workshop subscription can be detected and mounted by the engine without its expected scripts or database modifications actually taking effect. In our TDS HUD / Light Gem Compass test, direct Workshop loading failed in Normal, at the top of Normal, and in experimental VIP. The engine accepted the Workshop VIP path, but that did not make this particular mod work.

A local KPF worked. Instead of copying the archive, we created an NTFS hard link in the game's mods directory pointing to the downloaded Workshop archive. Both filenames refer to the same underlying file data. No administrator elevation was needed in our test. The game loaded the local DML and Squirrel script; the compass rendered in real gameplay.

### Manual steps (Steam, same NTFS volume)

Close Thief and VMM. Subscribe and let Steam finish downloading. Locate the actual KPF under steamapps\workshop\content\4200960\ITEM_ID. Use the actual mod filename and the correct game install path. This PowerShell example is for TDS HUD (Workshop item 3852616674); adapt paths to your installation and verify the source exists. Do not overwrite an existing local file.

    $source = 'C:\Program Files (x86)\Steam\steamapps\workshop\content\4200960\3852616674\tdshud.kpf'
    $target = 'C:\Program Files (x86)\Steam\steamapps\common\Thief The Dark Project Remastered\mods\tdshud.kpf'
    if (!(Test-Path -LiteralPath $source -PathType Leaf)) { throw 'Locate the downloaded KPF first.' }
    if (Test-Path -LiteralPath $target) { throw 'Local filename already exists; stop.' }
    New-Item -ItemType HardLink -Path $target -Target $source
    fsutil hardlink list $target

Refresh the VMM inventory. Disable the Workshop entry in the native game menu and any VMM profiles where it is active; use the local KPF entry instead, normally in Normal priority. Apply with the game closed and test. VMM detects identical file identity (volume serial and file index, not name or hash alone) and hides inactive linked Workshop duplicates. It intentionally does not hide an active duplicate.

### Important limits

- Hard links work only on the same compatible NTFS volume. For different drives, use an ordinary local copy if allowed by the mod author; it consumes additional space.
- Never edit the linked KPF: both names share the same bytes. Removing only the local link leaves the Workshop original intact.
- Steam may replace the original file during an update. The old local link can then refer to an older file. Check identity again and recreate the local link manually if needed. Unsubscribing may leave the local link behind.
- This is a tested workaround for the compass, not proof that every Workshop mod needs it or that all Workshop VIP combinations work. Follow authors' installation instructions. No automatic creation, updates, unlinking or conflict migration in this release.

## Português brasileiro

Descobrimos que um mod do Workshop pode ser montado pela engine sem que seus scripts e alterações DML funcionem. No caso da bússola TDS HUD, carregar diretamente do Workshop falhou em NORMAL, no topo e em VIP. Um KPF local resolveu.

Criamos um Hard Link NTFS na pasta mods para o arquivo original baixado pelo Workshop, sem duplicar seus dados. A engine carregou o DML e o script Squirrel, e a bússola apareceu em jogo.

Feche Thief e VMM, aguarde o download, encontre o KPF real e adapte os caminhos do exemplo acima. Não sobrescreva arquivos existentes. As duas pastas precisam estar no mesmo volume NTFS. Atualize a lista do VMM, desligue a entrada Workshop no jogo e nos perfis onde estiver ativa e use a entrada local em NORMAL. Aplique com o jogo fechado.

O VMM identifica vínculos reais pelo volume e identidade do arquivo, ocultando duplicatas inativas. Não cria nem mantém os vínculos automaticamente. Atualizações do Workshop podem substituir o arquivo e exigir recriação manual do link; cancelar a inscrição pode deixar o vínculo local. Nunca edite o conteúdo vinculado. Se os discos forem diferentes, use uma cópia local normal, respeitando a licença do mod. A solução foi confirmada para a bússola; não afirmamos compatibilidade universal.