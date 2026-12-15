# VIP Mod Manager (VMM)
### Para Thief: The Dark Project Remastered

**Your mods. Your priorities. Your Thief.** Ferramenta independente, de código aberto, desenvolvida pelo Thief VIP Studio.

[Baixar](https://github.com/ricviper/Thief-VIP-Mod-Manager/releases) | [English](README.md) | [Workshop / Hard Links](WORKSHOP.md) | [Histórico de mudanças](CHANGELOG.md)

Criamos a Ponte VIP para carregar nossa tradução em PT-BR só na missão de fãs correspondente. O VMM nasceu dessa ideia: ele permite definir a ordem e a prioridade de traduções, HUDs e outros mods em cada campanha.

## O que faz

Gerencia mods normais e VIP por campanha, incluindo traduções e substituições de recursos que precisam sobrepor arquivos internos de FMs. Crie um perfil padrão e perfis individuais, organize a prioridade, salve e aplique. O runtime sincroniza o perfil ao iniciar o menu principal e ao trocar de campanha.

Suporta Steam e GOG, importação das escolhas nativas, atualização do inventário, ModLists, quatro idiomas e memorização da edição e campanha selecionadas. A barra de capacidade foi removida, mas os limites conservadores internos permanecem. Os recursos oficiais são protegidos.

## Instalação

1. Baixe e extraia todo o ZIP em uma pasta gravável.
2. Abra o jogo ao menos uma vez e feche-o.
3. Na Steam, acrescente **-local** em Propriedades > Geral > Opções de inicialização. Na GOG, edite o campo Destino de um atalho do executável: "C:\Games\Thief The Dark Project Remastered\Thief1Remastered.exe" -local . O hífen é obrigatório; -skipmovies é opcional. Inicie pelo atalho configurado.
4. Abra Thief VIP Mod Manager.vbs. A ferramenta utiliza Windows PowerShell 5.1 e WinForms; normalmente não exige instalação adicional no Windows 10/11.
5. Escolha Steam ou GOG. Selecione um perfil e configure os mods como Desligado, Ligado ou VIP. Salve e repita para outras campanhas.
6. Com o jogo fechado, clique em Aplicar. Abra Thief com -local.
7. Para remover a integração, feche o jogo e use Configurações > Restaurar. Preserve os backups.

## Workshop

O VMM reconhece mods e campanhas do Workshop. Alguns mods, como a bússola TDS HUD, não funcionaram quando carregados diretamente do Workshop, mesmo com prioridade VIP. O Hard Link NTFS para a pasta local mods resolveu o caso testado sem duplicar os dados do arquivo. Consulte WORKSHOP.md para instruções. A criação e manutenção do vínculo ainda são manuais. O VMM oculta duplicatas vinculadas inativas; entradas ativas continuam visíveis para evitar esconder conflitos.

## Beta e segurança

Testes locais em Steam e GOG confirmaram a campanha original, Endless Rain, Black Parade, traduções, BONK, bússola e casos de prioridade HD. A comunidade poderá ampliar a validação. Steam e GOG podem compartilhar parâmetros e saves; os perfis VMM são separados, mas é necessário restaurar a integração anterior antes de assumir o mesmo INI com outra edição instalada. Use FMs ZIP/KPF com campaigninfo.json válido. Não há suporte para FMs descompactadas.

Não substitui scripts locais desconhecidos silenciosamente. Não distribui arquivos do jogo nem possui telemetria. Dependências nativas e automação de Hard Links ainda não estão implementadas. Informe versão, edição/build, campanha, mods, passos de reprodução e trechos do kexengine.log ao relatar problemas, removendo informações pessoais.

Licença MIT. Projeto independente, sem afiliação ou endosso da Nightdive Studios.