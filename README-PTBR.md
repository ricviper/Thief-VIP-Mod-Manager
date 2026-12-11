# VMM - VIP Mod Manager

### For Thief: The Dark Project Remastered

Gerenciador de mods gratuito para Thief Remastered, com prioridade VIP para mods KPF, Fan Missions, traduções e recursos gráficos. [Página oficial na Oficina dos Guardiões](https://conselhodosguardioes.com.br/oficina/tvmm) | [Baixar a beta pública](https://github.com/ricviper/Thief-VIP-Mod-Manager/releases/tag/v0.3.5-beta).

**VMM for Thief Remastered** - seus mods, suas prioridades, seu Thief.

Ferramenta independente de codigo aberto para Windows, criada pelo Thief VIP Studio. O seletor nativo continua util para configuracoes globais. O VMM acrescenta perfis por campanha e a prioridade VIP, que permite sobrepor recursos internos das FMs sem reempacotar a campanha.

## Vantagens
- Prioridade VIP para traducoes independentes, pacotes HD e substituicoes que precisam prevalecer sobre a FM.
- Perfil individual por campanha e perfil padrao personalizavel, inicialmente sem mods comunitarios.
- Mods modulares: ligar, desligar e ordenar cada KPF separadamente.
- Importacao/exportacao de perfis e ModLists compartilhando configuracoes, nao arquivos do jogo.
- Busca, atualizacao da lista e remocao de referencias ausentes.
- Contador de capacidade: ate 255 bytes por cadeia e limite combinado conservador de 63 caminhos; contabiliza os perfis em conjunto.
- Recursos oficiais separados e protegidos, interface em portugues, ingles, russo e chines simplificado.
- Backup e restauracao da instalacao. Nenhum KPF original ou FM e redistribuido.

## Instalar e usar
1. Baixe o ZIP da release e extraia todos os arquivos em uma pasta gravavel.
2. Abra o Thief pela Steam ao menos uma vez. Feche o jogo. Em Propriedades > Geral > Opcoes de inicializacao, acrescente -local sem remover os outros parametros.
3. Abra Thief VIP Mod Manager.vbs. A ferramenta utiliza Windows PowerShell 5.1/WinForms.
4. Escolha a campanha, configure Desligado, Ligado ou VIP e salve. Repita para as campanhas desejadas.
5. Com o jogo fechado, clique Aplicar. Depois abra o jogo normalmente e escolha a campanha.
6. Para desfazer a integracao, feche o jogo e use Configuracoes > Restaurar instalacao. Preserve os backups em %LOCALAPPDATA%\ThiefVIPPriorityManager.

## HDMod
Um KPF HD independente preparado a partir dos arquivos da propria instalacao funcionou no teste do desenvolvedor somente como VIP. Respeite a estrutura interna dos recursos e use o ZIP com extensao KPF na pasta mods. O pacote nao acompanha recursos proprietarios. A prioridade VIP e necessaria neste caso testado, e a ordem entre VIPs importa.

## Beta e relatos
Context 07 foi validado em campanhas reais na instalacao Steam de desenvolvimento. O primeiro uso e a restauracao da versao publica passaram por testes isolados de arquivos; ainda precisamos validar o primeiro uso em jogo limpo e outras combinacoes. GOG nao validado; integracao bloqueada. Pacotes oficiais ocultos permanecem protegidos. Outros gerenciadores de prioridade e menus locais personalizados nao devem coexistir nesta beta; o instalador bloqueia sobrescritas desconhecidas. Dependencias nativas ainda sao pesquisa.

Relate no GitHub Issues: versao do VMM, versao/loja do jogo, campanha, nomes e prioridades dos mods, passos, resultado esperado/observado, e trechos [VMM CONTEXT 07] do kexengine.log. Remova caminhos pessoais e dados de conta. Nao ha telemetria automatica.

From Taffers, for Taffers.