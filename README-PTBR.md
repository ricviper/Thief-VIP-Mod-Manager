# VIP Mod Manager v0.4.0 RC1
### Thief: The Dark Project Remastered
**Um gerenciador. Duas interfaces. O seu Thief.**

Projeto independente do Thief VIP Studio / Conselho dos Guardiões. De Taffers para Taffers.

[English](README.md) | [Workshop](WORKSHOP.md) | [Changelog](CHANGELOG.md)

## O que faz
O VMMd gerencia os mods no Desktop. O VMMi amplia o menu Extras > Mods do jogo. Com a integração instalada, ambos usam os mesmos perfis por campanha e as mesmas prioridades VIP. Configure cada campanha e alterne entre elas sem sair do jogo para reorganizar os mods.

- Ativar, desativar, ordenar e definir prioridade VIP.
- Perfil padrão e perfis independentes por campanha; detecção automática de campanhas e mods.
- VIP para traduções e recursos que precisam sobrepor os arquivos da campanha. Prefira Normal quando possível.
- Workshop AutoSync opcional, importação/exportação de ModLists e backups locais.
- Desktop em quatro idiomas; controles adicionais do VMMi em inglês.
- Instalação, migração, desinstalação e recuperação dos perfis pela interface.

## Instalação
1. Extraia todo o ZIP em uma pasta permanente e gravável. Windows 10/11 com PowerShell 5.1 e Windows Script Host.
2. Abra o jogo uma vez e feche-o. Na Steam, em Propriedades > Geral > Opções de inicialização, acrescente **-local**, preservando os argumentos existentes.
3. Execute **Thief VIP Mod Manager.vbs** e selecione Steam.
4. Para usar apenas o Desktop, configure os perfis e clique em Aplicar e salvar com o jogo fechado. Para ativar a interface integrada, use Engrenagem > Instalar VMMi. Se houver um runtime Desktop compatível, os perfis aplicados serão migrados.
5. Abra o jogo normalmente e acesse Extras > Mods. Configure e aplique os mods por campanha. Feche o jogo antes de reabrir ou atualizar o VMMd.
6. Para automatizar a preparação dos mods do Workshop, use Workshop AutoSync na engrenagem e saia completamente da Steam quando solicitado. Consulte WORKSHOP.md.

## Desinstalação e recuperação
Feche o jogo. Use Engrenagem > Desinstalar VMMi. Se o AutoSync estiver ativo, feche também a Steam. O VMM arquiva os perfis, remove os arquivos próprios e restaura os arquivos originais do MCM reconhecido. Saves e mods de terceiros são preservados. A reinstalação recupera os perfis arquivados para os mesmos caminhos de jogo/configuração. Se faltarem mods ou campanhas, a recuperação é bloqueada para proteger os dados.

Restore Installation / Restaurar instalação é a opção separada do runtime Desktop antigo. Não use a VIP Bridge simultaneamente com o VMM.

## Compatibilidade
O VMMi é opcional e funciona sem MCM. Para coexistência, instale primeiro a versão compatível do MCM. O VMM não distribui o MCM; apenas integra os arquivos locais reconhecidos. Versões desconhecidas são protegidas. Desinstale VMMi antes de atualizar o MCM.

A RC foi homologada funcionalmente na Steam. O VMMd mantém o suporte GOG das versões anteriores, mas a RC atual ainda precisa de testes específicos na GOG; VMMi e AutoSync são exclusivos da Steam nesta RC. A instalação integrada verifica o hash da versão do jogo. O armazenamento de perfis compartilha 960 bytes com o MCM; a cadeia VIP tem limite conservador de 255 bytes. Não há garantia de compatibilidade universal entre mods.

Backups e logs: %LOCALAPPDATA%\ThiefVIPPriorityManager. Sem telemetria. Informe versão, campanha, mods e passos de reprodução ao relatar problemas. Remova informações pessoais dos logs.

Licença MIT. Projeto independente, sem afiliação à Nightdive Studios.
