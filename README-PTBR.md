# VIP Mod Manager v0.4.0 RC2
### Thief: The Dark Project Remastered
**Um gerenciador. Duas interfaces. O seu Thief.**

Stability & Optimization Update

Projeto independente do Thief VIP Studio / Conselho dos Guardiões. De Taffers para Taffers.

[English](README.md) | [Workshop](WORKSHOP.md) | [Changelog PT-BR](CHANGELOG-PTBR.md)

## O gerenciador completo
O VMMd é a ferramenta Desktop completa e recomendada: gerencia perfis independentes, prioridades VIP, ordem, ModLists, entradas ausentes, inventário e configurações. O VMMi amplia o menu Extras > Mods dentro do jogo. Com o VMMi instalado, ambos compartilham os perfis por campanha. Também há um instalador opcional apenas do VMMi, sem o aplicativo Desktop. Não instale o runtime integrado duas vezes.

## Requisitos
Windows 10/11, PowerShell 5.1, WinForms e Windows Script Host. Extraia todo o ZIP em uma pasta permanente e gravável. A instalação integrada verifica o build compatível. RC2 homologada localmente na Steam. O suporte GOG Desktop é herdado, mas não homologado nesta RC; VMMi e AutoSync são exclusivos da Steam. Linux/Steam Deck não homologados.

## Atualizar da RC1 ou mover a pasta
Feche o Thief e outras janelas do VMM. No VMM antigo, use Engrenagem > Desinstalar VMMi; saia completamente da Steam quando solicitado. Os perfis serão arquivados e o AutoSync anterior removido. Extraia a RC2, execute Thief VIP Mod Manager.vbs e reinstale o VMMi pela engrenagem. Mantenha os mesmos caminhos do jogo e configuração para recuperar os perfis. Reative AutoSync se desejar. Não edite perfis V2 com versões antigas. Preserve os backups até conferir a atualização. Para Desktop sem VMMi, feche o jogo e o gerenciador antigo antes de abrir a RC2.

## Instalação
1. Abra o jogo uma vez e feche-o. Nas opções de inicialização da Steam, acrescente -local, preservando os argumentos existentes.
2. Execute Thief VIP Mod Manager.vbs e selecione Steam.
3. Desktop: configure os perfis e aplique com o jogo fechado. Integrado: Engrenagem > Instalar VMMi. Perfis do runtime Desktop legado compatível podem ser migrados.
4. No jogo, acesse Extras > Mods (VMM). Configure e aplique por campanha. A lista exibe VIP / Ativados / Cinzas / Desativados, sem alterar a ordem interna salva.
5. Opcional: habilite Workshop AutoSync na engrenagem. Saia completamente da Steam quando solicitado, confirme e reinicie. Consulte WORKSHOP.md.
6. Feche o jogo antes de editar pelo VMMd. Não edite simultaneamente nas duas interfaces.

## Ausências, limpeza e capacidade
Perfis integrados preservam preferências de mods e campanhas ausentes. VMMd sinaliza ausências e VMMi oculta entradas indisponíveis. Reinstale para recuperar a ordem e VIP, ou remova explicitamente a entrada ausente pelo Desktop. AutoSync integrado preserva preferências após cancelar inscrições confirmadas; o runtime Desktop legado não oferece a mesma garantia. Otimizar caminhos de carregamento remove registros obsoletos sem apagar arquivos de mods.
Os metadados compartilham 960 bytes com MCM. O formato compacto V2 reduz IDs repetidos; o VMM escolhe o formato V1 ou V2 mais econômico. A cadeia VIP continua limitada a 255 bytes. Alterações que excedam os limites são recusadas.

## MCM e desinstalação
MCM é opcional e não incluído. Instale o MCM compatível antes do VMMi. A versão 1.5.3 foi homologada. AutoSync repara arquivos de integração reconhecidos; revisões desconhecidas não são sobrescritas. Desinstale o VMMi antes de atualizar para uma revisão desconhecida.
Para remover o VMMi, feche Thief, use Engrenagem > Desinstalar VMMi e saia da Steam quando solicitado. Os perfis são arquivados, os arquivos originais do MCM reconhecido restaurados e os saves e mods de terceiros preservados. Reinstale com os mesmos caminhos para recuperar os perfis, inclusive entradas ausentes; conflitos ou excesso de capacidade impedem a recuperação para proteger os dados.

Se outra pasta ativou o AutoSync, desative-o pela ferramenta daquela pasta antes de desinstalar por outra pasta. Restaurar instalação é a opção separada do runtime Desktop legado. Não use a VIP Bridge simultaneamente.

## Feedback
Backups e logs: %LOCALAPPDATA%\ThiefVIPPriorityManager. Sem telemetria. Informe edição, build, versão, campanha, mods e passos de reprodução. Remova dados pessoais dos logs. Consulte CHANGELOG-PTBR.md para detalhes.

Repositório: https://github.com/ricviper/Thief-VIP-Mod-Manager

Licença MIT. Projeto independente, sem afiliação à Nightdive Studios.