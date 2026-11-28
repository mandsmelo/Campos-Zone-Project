# Coordenador e rádio visíveis na cutscene

O coordenador CORDENADOR e o objeto radio da cena 2 foram retirados da ordenação automática usando o grupo profundidade_ignorar. Ambos usam Z Index fixo, acima dos objetos ordenados: 1000 para o coordenador e 1001 para o rádio, com Z As Relative desativado.

Isso impede a estante de cobrir a cabeça do coordenador e o rádio. A Stella (Menina), os jogadores, os inimigos e os demais objetos mantêm a ordenação anterior. As animações, o trajeto, a entrega do rádio e os comandos de mostrar/esconder da cutscene continuam iguais.

Para abrir o projeto completo, extraia em uma pasta nova e importe project.godot.

Se quiser aplicar manualmente à sua cópia mais recente:
1. Abra Fases/cena_2.tscn e selecione a raiz CORDENADOR.
2. Em Nó > Grupos, adicione profundidade_ignorar.
3. No Inspetor, em Ordering/Ordenação, defina Z Index = 1000 e desmarque Z As Relative.
4. Repita para a raiz radio, usando Z Index = 1001.
5. Salve a cena. Não é preciso alterar a Stella.
