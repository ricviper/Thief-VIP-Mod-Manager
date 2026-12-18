# VIP Mod Manager (VMM) — v0.3.8 Beta
### Para Thief: The Dark Project Remastered
**Your mods. Your priorities. Your Thief.**

Ferramenta gratuita, independente e de código aberto do Thief VIP Studio / Conselho dos Guardiões.

[Baixar](https://github.com/ricviper/Thief-VIP-Mod-Manager/releases) | [English](README.md) | [Workshop](WORKSHOP.md) | [Changelog](CHANGELOG.md)

## Recursos
- Perfis independentes por campanha e perfil padrão. ON, OFF e VIP: prioridade VIP permite sobrepor recursos da própria campanha. Configure uma vez e troque de campanha dentro do jogo.
- Detecção automática, sincronização na inicialização, ordem de prioridade, busca e ordenação por data local. Recursos oficiais protegidos em seção separada.
- Seleção múltipla, ações em lote, aplicação de mods selecionados em todas as campanhas e aplicação do perfil completo para todas.
- Instalação inteligente por arrastar e soltar KPF, ZIP com KPF ou pasta de recursos reconhecida. Não executa instaladores EXE.
- Steam Workshop integrado por Hard Links NTFS sem duplicar dados, reconhecimento de identidade, manutenção de links e limpeza segura após desinscrição confirmada ao aplicar e salvar.
- Steam/GOG, quatro idiomas, importação/exportação de perfis e ModLists, backup e restauração.

## Instalação
1. Extraia todo o ZIP em uma pasta gravável. Preserve a versão anterior e seus backups.
2. Abra Thief uma vez e feche-o. Requer hotfix 1.1.2 ou posterior.
3. Steam: adicione **-local** em Propriedades > Geral > Opções de inicialização. GOG: acrescente após as aspas do executável no campo Destino do atalho, por exemplo "C:\Games\Thief The Dark Project Remastered\Thief1Remastered.exe" -local.
4. Execute **Thief VIP Mod Manager.vbs** (Windows PowerShell 5.1 e WinForms, Windows 10/11).
5. Escolha a edição e a campanha, configure os mods e clique em **Aplicar e salvar** com o jogo fechado. A engrenagem oferece **Aplicar e salvar para todas** para substituir os perfis individuais pelo atual.
6. Abra o jogo com -local. Não é necessário manter o VMM aberto.
7. Restaurar perfil individual volta ao perfil padrão salvo. Restaurar o padrão deixa somente recursos oficiais nesse perfil, mantendo os individuais. Aplique e salve para atualizar o jogo.
8. Engrenagem > Restaurar instalação devolve o controle ao jogo, preservando KPFs e perfis. Aplicar e salvar reativa o VMM.

## Compatibilidade e limites
A beta anterior foi testada na Steam e GOG. O ciclo completo de testes reais desta versão ocorreu na Steam; a validação comunitária GOG é bem-vinda. Interface Windows, sem validação nativa Linux/Steam Deck. FMs locais ZIP/KPF com campaigninfo.json válido. Se Steam e GOG compartilharem o INI, restaure a integração ativa antes de trocar.

Limite normal antigo removido no hotfix 1.1.2; permanecem as proteções de 255 bytes VIP e 63 caminhos combinados. A ordem relativa aos recursos oficiais ocultos não pode ser garantida. A coluna Data usa a criação local do arquivo e não altera a prioridade. Uma revisão específica do MCM foi validada por hashes; versões desconhecidas e outros menus modificados são bloqueados por segurança. Não combine gerenciadores independentes de prioridade VIP. Não há resolução automática de dependências.

Sem telemetria ou envio automático de logs. Perfis e backups em %LOCALAPPDATA%\ThiefVIPPriorityManager. Relate versão, edição/build, campanha, mods, passos e trechos [VMM CONTEXT 07] do kexengine.log, removendo informações pessoais.

Licença MIT. Projeto independente, sem afiliação ou endosso da Nightdive Studios.