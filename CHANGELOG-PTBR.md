# v0.4.0 RC2 - Stability & Optimization Update

- Armazenamento compacto V2, migração automática do V1 e perfis compartilhados entre VMMd e VMMi.
- Limpeza global de caminhos de carregamento, com opção Otimizar caminhos de carregamento no Desktop.
- No modo integrado, preservação da ordem e prioridade VIP de mods e campanhas temporariamente ausentes. O VMMd sinaliza ausências; o VMMi oculta mods indisponíveis.
- Workshop: recuperação das preferências após cancelar e refazer inscrições; atualização de hardlinks gerenciados; proteção de arquivos não pertencentes ao VMM.
- Compatibilidade com MCM 1.5.3 e reparo automático dos arquivos de integração reconhecidos quando o AutoSync está habilitado.
- Menu Mods (VMM), organização visual VIP / Ativados / Cinzas / Desativados e indicação dos gatilhos do controle.
- Validação preventiva da capacidade, avisos de espaço reduzido e recusa segura de alterações que ultrapassem o limite.
- Recuperação de perfis compactados após desinstalação/reinstalação, com preservação das configurações do MCM e argumentos da Steam.
- Pacote opcional com instalador apenas do VMMi, utilizando o mesmo runtime integrado. O pacote completo continua sendo recomendado.

## Homologação
Testes locais na Steam/Windows: migração V1-V2, edição bidirecional, alternância de campanhas, recuperação de mods e campanhas ausentes, reinscrição no Workshop, substituição simulada de arquivo do Workshop, limites de armazenamento, navegação por controle, organização visual, reparo simulado do MCM 1.5.3 e ciclo completo de desinstalação/reinstalação. No cenário de três perfis, os metadados passaram de 643 para 542 bytes; o ganho varia conforme os perfis.

## Limitações
- RC2 testada na Steam; suporte Desktop GOG herdado, mas não homologado nesta RC. VMMi e AutoSync exclusivos da Steam. Linux/Steam Deck não homologados.
- Reparo automático do MCM depende do AutoSync e de arquivos reconhecidos. Versões desconhecidas não são sobrescritas.
- Limite compartilhado de 960 bytes para metadados integrados e MCM; cadeia VIP de 255 bytes.
- Preservação de preferências de mods ausentes do Workshop refere-se ao modo integrado, não ao runtime Desktop legado.
- Migração combinada do Desktop legado com MCM ainda requer testes adicionais.
- Antes de atualizar da RC1 ou mover a pasta, desinstale o VMMi anterior e desative seu AutoSync. Reinstale mantendo os caminhos do jogo/configuração. Não edite perfis V2 com versões antigas.
