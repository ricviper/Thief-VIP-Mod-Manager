# Steam Workshop AutoSync
## English
VMM identifies Workshop campaigns and mods independently. Some mods can appear mounted but fail to apply their scripts or DML resources when loaded directly from Workshop. A local NTFS hard link solved this in our TDS HUD and Visual Sound tests. Hard links refer to the same archive bytes without copying the data.

### Setup
1. Subscribe to the mod and wait for Steam to complete the download.
2. Install VMMi via the Desktop gear menu.
3. Choose Workshop AutoSync in the gear menu. Exit Steam completely when prompted and confirm. Restart Steam.
4. Play normally. The existing VMM launcher prepares verified local aliases before the original game command. Original launch arguments are retained; no separate background service runs.
5. In Extras > Mods (VMM), choose the local [Workshop] entry. Use Normal unless VIP is required. Apply for each desired campaign.

AutoSync is opt-in. It creates and maintains owned links for supported, unambiguous mod archives on the same compatible NTFS volume, migrates eligible profile references and removes confirmed unsubscribed owned links. It does not link campaigns. Existing unowned files are protected. Never edit the linked KPF or rename a managed alias. Do not move the VMM folder while AutoSync is enabled; disable it first.

Unsupported archives, volumes, name conflicts, unsettled Steam downloads or custom launch wrappers may require manual resolution. A preparation error is logged and the original game command can still launch. Direct Workshop compatibility is not guaranteed. Follow mod authors' instructions.

With VMMd alone, refresh inventory with the game closed to prepare eligible Workshop links. With VMMi, enable AutoSync for automatic preparation before launch.

## Português brasileiro
Inscreva-se no Workshop, aguarde o download, instale o VMMi e habilite Workshop AutoSync na engrenagem do VMMd. Feche a Steam quando solicitado, confirme e reinicie a Steam. Inicie o Thief normalmente. Em Extras > Mods (VMM), utilize a entrada local identificada como [Workshop]. Aplique o perfil desejado.

O VMM utiliza Hard Links NTFS no mesmo volume, sem duplicar os dados. Apenas vínculos próprios e verificados são gerenciados. Campanhas não são vinculadas. A preparação atualiza referências elegíveis e remove vínculos próprios quando o cancelamento da inscrição é confirmado. Arquivos desconhecidos não são sobrescritos. Não edite nem renomeie os KPFs vinculados.

Desative o AutoSync antes de mover o VMM. Não há serviço em segundo plano. Volumes incompatíveis, conflitos ou downloads incompletos podem exigir intervenção. No modo Desktop sem VMMi, atualize o inventário com o jogo fechado.

## RC2 recovery / Recuperação RC2
In integrated mode, confirmed unsubscribe removes owned links but preserves saved mod order and VIP priority. Resubscribe, wait for the download, then launch Thief with AutoSync enabled. The saved preference is restored automatically. Unknown or unowned files are protected. The legacy Desktop-only runtime does not offer the same retention guarantee.

No modo integrado, cancelar uma inscrição confirmada remove os hardlinks próprios, mas preserva ordem e VIP. Inscreva-se novamente, aguarde o download e abra o Thief com AutoSync habilitado. A preferência salva é recuperada. O runtime Desktop legado não oferece a mesma garantia.

If using the separate VMMi installer with VMMd, enable AutoSync only once. Disable it using the installation folder that originally enabled it before moving that folder or uninstalling from a different folder.