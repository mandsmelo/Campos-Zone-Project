# Atualização — músicas, tinta e portas

Extraia em uma pasta nova e importe `project.godot`. Este pacote contém o projeto completo atualizado a partir da versão anterior enviada nesta conversa.

## Músicas e efeitos

- Menu e cena 2: mesma música do menu.
- Enfermagem: nova trilha mais movimentada, a 126 BPM.
- Lula: nova trilha de combate a 158 BPM.
- Zelador + Professor.exe: outra composição, a 184 BPM, com ritmo mais frenético.
- As trilhas novas são sintetizadas e provisórias, próprias desta atualização. Não são apenas a mesma música acelerada: usam melodias e harmonias diferentes.
- Passos: volume reduzido de -20 para -30 dB, mantendo a atenuação pela distância.
- Zumbis: resmungos graves com intervalos aleatórios enquanto caminham. No nó do zumbi, pode trocar `Som Resmungo` e os intervalos mínimo/máximo no Inspetor.
- Chave da Lula: pequena sequência alegre de notas ao surgir pela vitória. Restaurar uma chave que já estava no chão ao carregar uma partida não repete o som. O som da coleta também continua funcionando.
- Morte: vinheta de game over no canal Música. O retorno ao checkpoint espera a vinheta padrão terminar (aproximadamente 2,2 segundos), depois restaura a música da sala. No Player pode substituir `Som Game Over`.

Para trocar qualquer trilha, abra `Audio/biblioteca_audio.tres` e arraste seus arquivos para `Musica Menu`, `Musica Enfermagem`, `Musica Lula`, `Musica Ti` e `Game Over`. `Musica Ambiente` continua atendendo as outras salas. O campo antigo `Musica Chefe` foi mantido por compatibilidade, mas as duas arenas atuais usam seus próprios campos.

## A tinta atravessa somente o colisor marcado

O `StaticBody2D` já existente em `BatalhaLula/botao/StaticBody2D` foi marcado com o grupo **ignorar_tinta_lula**. A tinta ignora seu corpo físico; o personagem continua colidindo com ele. As paredes normais continuam impedindo a tinta de passar. Os ataques de água do Zelador não recebem essa exceção.

Se você criou **outro StaticBody2D na sua cópia local**, faça uma destas configurações:

1. Selecione o **StaticBody2D**, não o CollisionShape2D.
2. No painel **Nó > Grupos**, adicione `ignorar_tinta_lula`.

Ou selecione a raiz da Lula e, em **Tinta — colisores que ela atravessa > Corpos Ignorados Pela Tinta**, aumente a lista e arraste o StaticBody2D para ela. A lista permite selecionar mais corpos específicos sem remover as colisões do jogador.

Nenhuma exceção foi aplicada indiscriminadamente a todos os StaticBody2D da sala.

## Porta da campanha para os chefes de TI

Na cena 2, a área chamada **acessoassalas**, identificada como **porta_chefes_ti**, estava com estes problemas:

- O caminho da próxima cena estava vazio.
- A chave configurada era a antiga chave de TI, em vez da chave deixada pela Lula.

Ela agora usa:

| Campo | Valor |
| --- | --- |
| Chave necessária | CHEFE_LULA |
| Energia exigida | Sim |
| Identificador do quadro | corredor_cena_2 |
| Cena destino | res://Cenas/final_ti.tscn |
| Entrada destino | EntradaDaEnfermagem1 |

A referência ao quadro elétrico real do corredor foi mantida. A porta só libera com a chave recolhida e o quadro ligado. Continua seguindo a interação original: primeiro libera a passagem e mostra a mensagem; interaja novamente para entrar.

As outras portas de áreas futuras que estavam sem destino no projeto não foram encaminhadas arbitrariamente para a batalha de TI.

## Modo só chefes

As portas não permitem trocar de sala nesse modo, inclusive quando já estavam liberadas. A vitória da Lula continua avançando automaticamente para Professor.exe e Zelador. O bloqueio não afeta a campanha e não impede **Start/Esc** de salvar e voltar ao menu.

## Verificação

As verificações automatizadas incluem as músicas distintas por ambiente, volume de passos, game over e retorno ao checkpoint, resmungo dos zumbis, som da chave, consultas reais de colisão da tinta, permanência da colisão do player, requisitos e troca real pela porta da cena 2, bloqueio da saída da Lula no modo chefes e avanço automático pela vitória. Os testes anteriores de save, reabertura e dados individuais do cooperativo também foram reexecutados.

O equilíbrio musical e a experiência com os controles físicos ainda precisam de uma partida na sua máquina. O aviso antigo de sobreposição da malha de navegação da sala da Lula permanece; a malha não foi alterada nesta atualização.
