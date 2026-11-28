**Correção mais recente:** veja `LEIA_CORRECAO_CHECKPOINT.md`. Morte restaura o checkpoint; Start/Continuar restaura o estado atual salvo.

**Atualização mais recente:** leia primeiro `LEIA_AJUSTES_MUSICAS_PORTAS.md` para as novas trilhas, porta de TI e colisão da tinta.

# Campus Zone — áudio, Continuar e modo só chefes

## Abrir o projeto

1. Extraia este ZIP em uma **pasta nova** pelo Explorador do Windows.
2. Na Godot, clique em **Importar**, escolha o `project.godot` extraído e aguarde a importação.
3. Use **F5** para jogar pelo menu. Este ZIP é o projeto editável, não a exportação Web.
4. Para publicar a atualização no itch.io, exporte novamente para Web e envie o ZIP da exportação com `index.html` na raiz.

Os cenários e posições do arquivo enviado foram mantidos. O painel de Opções é provisório e pode receber sua arte depois.

## Salvar e continuar

- **Start de qualquer controle ou Esc:** salva e volta ao menu.
- **Continuar:** abre a última partida salva disponível. Em Opções você também pode escolher explicitamente a campanha ou o modo só chefes.
- Há salvamento automático ao entrar numa sala e a cada 10 segundos durante a partida.
- Ao fechar uma versão para computador pelo botão da janela, também é feita uma tentativa de salvar.
- São preservados sala, posição dos jogadores, corações, stamina, bateria, ferramentas/armas de cada jogador, lanternas equipadas, itens recolhidos, chaves, energia, progresso narrativo, tentáculos eliminados e vida do Zelador.
- Ao sair durante um diálogo ou cutscene, a posição volta ao checkpoint seguro da sala; a introdução interrompida pode recomeçar. Efeitos temporários, projéteis e animações são reiniciados.
- Há dois arquivos independentes: `user://campanha.json` e `user://chefes.json`, com cópia `.bak` do salvamento anterior.
- **Iniciar jogo** ou **Cooperativo** começa uma campanha nova e substitui somente o save da campanha. Iniciar só chefes substitui somente o save dos chefes.
- Ao concluir a demo, o save do modo concluído é removido. O botão de interação da tela de parabéns retorna ao menu.
- O modo cooperativo mantém a regra do projeto: precisa de dois controles conectados, inclusive para continuar uma partida cooperativa. Não transforma automaticamente P2 em P1.
- No navegador, o save depende dos dados locais do mesmo navegador, perfil e endereço do jogo. Limpar os dados do site ou usar navegação privada pode impedir a continuidade. Use Start/Esc antes de fechar a aba; não dependa do fechamento da aba para salvar.

Para localizar os dados na versão desktop, use **Projeto > Abrir pasta de dados do usuário** na Godot.

## Opções

- Silenciar música.
- Silenciar efeitos.
- Iniciar só chefes em solo ou cooperativo.
- Continuar a campanha ou o modo só chefes.

As preferências de áudio são persistidas em `user://opcoes.cfg`. Teclado, mouse e navegação de interface por controle podem ser usados no painel.

## Campanha e sequência de chefes

**Na campanha:** vencer a Lula deixa a chave no chão; o jogador continua usando as portas configuradas. A exigência de chave e energia foi preservada.

**Em Opções > Só chefes:** começa na Lula e, após vencê-la, vai automaticamente para Professor.exe e Zelador. O modo fornece taser e lanterna com carga inicial e restaura a preparação entre as arenas. O quadro de energia continua fazendo parte da batalha de TI.

Para acrescentar chefes depois, abra **Projeto > Configurações do projeto > Globais/Autoload**, acesse o script `Scripts/sessao_jogo.gd` e acrescente o caminho da próxima cena à lista `sequencia_chefes`. A cena precisa avisar a conclusão por meio do controlador de vitória, como fazem as duas atuais; só acrescentar um caminho não conecta automaticamente um chefe novo.

## Trocar os sons no Inspetor

Os sons já estão incluídos e funcionando; deixar um campo vazio **usa o som padrão**, não remove o áudio.

1. Arraste seus arquivos `.wav` ou `.ogg` para uma pasta dentro do projeto.
2. Selecione o nó do personagem/objeto com script: Player, Lanterna, porta, Interação do quadro, CaixaDialogo, guindaste, Lula, Zelador etc.
3. Expanda **Áudio — vazio usa o som padrão** no Inspetor.
4. Arraste o áudio para o campo `Som Passo`, `Som Choque`, `Som Porta` ou outro correspondente.
5. Quando o script pertence a uma cena instanciada, abra a cena original para trocar o padrão de todas as instâncias, ou use os campos da instância para personalizar só aquela sala.

**Para trocar os padrões de todo o jogo:** clique em `Audio/biblioteca_audio.tres` no painel Arquivos e substitua os campos no Inspetor. Lá também estão as músicas de menu, ambiente, enfermagem, Lula, chefes de TI e a vinheta de game over. Os arquivos importados reproduzem automaticamente.

O mapa dos scripts e campos está em `Audio/INSPETOR_SONS.txt`.

### Cobertura desta versão

- Menu: navegação, confirmação, rugido ao iniciar solo/cooperativo e confirmação suave ao continuar.
- Jogadores: passos com intervalo de caminhada/corrida, pulo, dano, morte e recuperação de vida.
- Equipamentos: coleta de ferramentas/armas/lanternas, recarga de pilhas, liga/desliga de lanterna e choque.
- Interações: portas/passagens, quadro elétrico, fusível, bebedouro e painel/garra do guindaste.
- Narrativa: abertura do rádio, abertura/avanço/final de diálogo e texto sendo revelado.
- Notebook: abertura, resposta, erro e sucesso.
- Combate: zumbis, tentáculos, Lula, Zelador, Professor.exe, folhas, tinta/água, impactos/poças e escorregão.
- Vitória: efeito da conclusão.

O áudio usa os canais **Musica** e **Efeitos**, volume de trilha reduzido, limitação de repetições e até 20 efeitos simultâneos. Não há dublagem dos diálogos: há efeitos sonoros de interface e digitação.

## Sprites futuros

As opções existentes de cenas visuais para bolas, gotas, folhas e poças continuam disponíveis. Um campo visual preenchido substitui o desenho provisório; vazio mantém o visual por código. Os novos sons não exigem desenhar sprites nem alterar as colisões já acertadas.

## Verificação e limites

Validado por execução headless na Godot 4.7.2: importação limpa, menu, Start, retorno/Continue, reabertura do save em outro processo, itens por jogador, estados do P1/P2, tentáculos, vida do Zelador, sequência de chefes, preservação da campanha, opções de mute e reprodução/limite de efeitos. Testes reproduzíveis em `Testes/`.

Os dois personagens foram simulados nos testes; ainda é necessário jogar com seus dois controles para conferir a sensação do cooperativo e equilibrar volumes. A exportação Web e o som no navegador devem ser testados depois de exportar na sua máquina. O aviso de sobreposição da malha de navegação da sala da Lula já existe no cenário enviado; essa geometria não foi alterada.

Licenças e origem dos sons em `Audio/CREDITOS_AUDIO.md`.
