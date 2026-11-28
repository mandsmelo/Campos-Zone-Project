# Correção — morte e Continuar têm estados diferentes

Extraia o ZIP numa pasta nova e importe `project.godot` na Godot. Use F5 para iniciar pelo menu.

## Comportamento

- **Morreu:** a sala, os personagens, o inventário, a energia e o combate voltam ao estado do checkpoint.
- **Start/Esc → Continuar:** recupera a situação salva ao sair, inclusive tentáculos destruídos, vida do Zelador e dificuldade acumulada.
- O salvamento automático não avança o checkpoint de morte.
- O checkpoint normal das arenas é o da entrada. Assim, morrer na Lula faz os tentáculos voltarem; morrer em TI restaura os chefes e o estágio inicial de ataques.
- Se futuramente você registrar um checkpoint no meio da batalha, a morte voltará a esse estado intermediário, em vez de forçar o início da sala.
- Mesmo depois de usar Continuar, a morte ainda retorna ao checkpoint original da partida salva.

## Saída da sala da Lula

Na campanha, a porta de saída fica bloqueada enquanto a Lula estiver viva. Depois da vitória, a saída é liberada para recolher a chave e seguir pelas portas da campanha. No modo só chefes, as portas continuam bloqueadas e a vitória avança automaticamente para a batalha de TI. Start/Esc continua podendo salvar e voltar ao menu.

## Causa corrigida

O checkpoint guardava o progresso do personagem, mas a sessão também mantinha um cache atualizado dos combates. Ao morrer e recarregar a sala, esse cache reaplicava os tentáculos eliminados e o tempo de luta/vida do Zelador, fazendo os ataques começarem em um estágio avançado.

Agora o checkpoint armazena um retrato próprio do mundo. Ao morrer, o jogo substitui o cache pelo retrato desse checkpoint, antes de continuar a simulação. O estado atual usado por Start/Continuar permanece separado.

## Saves existentes

O formato continua aceitando os saves anteriores. Se um checkpoint antigo não contém o retrato físico da luta, a morte usa os padrões da cena e não reaplica o combate do autosave. Não é necessário apagar o save para testar essa correção.

## Verificações

Há um teste específico em `Testes/checkpoint_combate.gd`: destruição de tentáculos seguida de morte, checkpoint intermediário, Start/Continuar, morte após Continue, compatibilidade com checkpoint antigo, bloqueio da saída, reset de vida/tempo/fase do Zelador, energia do Professor.exe e contagem da rajada inicial (uma bola guiada e uma explosiva).

Os sons, músicas, opções e demais correções da versão anterior foram mantidos. Os testes usam execução headless; a experiência com os controles e o navegador ainda precisa ser conferida na sua máquina.
