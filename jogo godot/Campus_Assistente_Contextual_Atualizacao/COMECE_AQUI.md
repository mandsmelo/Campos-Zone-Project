# Assistente contextual do Campus — preparação para a apresentação

Este é um pacote de atualização. Copie os arquivos para o projeto que você está usando agora; não é outro jogo completo.

## 1. Aplicar com a Godot aberta

1. Pare a execução do jogo.
2. Extraia este ZIP em uma pasta temporária.
3. No Explorador de Arquivos, abra a pasta do seu projeto — a que contém `project.godot`.
4. Copie as pastas **Scripts** e **ServidorIA** deste pacote para dentro dela, mesclando as pastas e substituindo os arquivos com o mesmo nome. Isso atualiza `Scripts/assistente_ia.gd` e `ServidorIA/api/servidor.py`, além de acrescentar os arquivos novos.
5. Volte à Godot e aguarde reconhecer os arquivos. Mantenha o Autoload **AssistenteIA** apontando para `res://Scripts/assistente_ia.gd`. Não crie uma segunda instância desse assistente.

Os menus em pixel art, o minigame de notebook, os objetos e as fases do seu projeto não são substituídos por este pacote.

## 2. Caminho rápido para testar hoje

1. Dentro da pasta **ServidorIA** do SEU PROJETO, dê dois cliques em **PREPARAR_AJUDA_RAPIDA.bat**. Precisa de Python instalado e internet nessa primeira preparação.
2. Aguarde a mensagem de conclusão. Não prossiga se houver erro.
3. Execute **INICIAR_AJUDA_RAPIDA.bat**. Deixe essa janela aberta durante o jogo.
4. Abra no navegador `http://127.0.0.1:8000/health`.
5. Confirme que aparece **guia_contextual → status: online**.
6. Na Godot, execute o jogo com F5, entre numa partida e aperte **F1**, ou clique no pequeno botão **IA** no canto inferior direito.

Nas próximas execuções, basta iniciar **INICIAR_AJUDA_RAPIDA.bat** e abrir o jogo. Não precisa preparar novamente.

No modo rápido, `chatbot` e `regressao` aparecem como indisponíveis: isso é esperado. Esse modo executa o guia contextual por regras, sem carregar os modelos de ML. Depois da instalação, as orientações deste modo não precisam de internet. O Python roda localmente no mesmo computador da Godot.

## 3. Interface resumida

- **F1** abre e fecha uma janela compacta de perguntas.
- O botão **IA** também abre a janela.
- Marque **Mostrar dicas na tela durante o jogo** e feche a janela: aparece um pequeno aviso com o próximo objetivo.
- Desmarque a opção para esconder as dicas automáticas. A preferência é guardada.
- Use **Próximo objetivo** para perguntar o que fazer agora.
- Use **Comandos** para conferir os botões configurados.
- A janela de perguntas pausa o jogo enquanto estiver aberta e devolve o controle ao fechar.
- O assistente fica oculto no menu e durante trechos em que o jogador está sem controle. Abra antes/depois de diálogos e minigames.
- No cooperativo, escolha **Orientar jogador 1** ou **Orientar jogador 2**. Itens e lanterna consultados são os daquele jogador.

Para abrir pelo controle, vá a **Projeto > Configurações do Projeto > Mapa de Entrada**, crie a ação `assistente_ia` e atribua um botão que esteja livre no seu controle. F1 funciona independentemente dessa ação.

## 4. Perguntas para demonstrar

- “O que faço agora?”
- “Qual botão liga a lanterna?”
- “Por que minha lanterna não funciona?”
- “Como abrir essa porta?”
- “Quem precisa instalar o fusível?”
- “Como usar o notebook?”
- “Como vencer a Lula?”
- “Como o Zelador perde vida?”
- “Como desligar o professor?”
- “O que acontece quando eu morro?”

O próximo objetivo muda com a sala, o inventário, as chaves, o fusível, a energia, o progresso com Stella e os chefes. Na arena da Lula, lê a quantidade real de tentáculos. Em TI, identifica a vida do Zelador e se o Professor.exe está ligado. Também pode explicar os objetos interativos próximos que tenham `nome_objeto` e `descricao` no script.

Os comandos são lidos do **InputMap**, considerando a ação local de cada jogador. Os nomes do controle usam a equivalência padrão Xbox/PlayStation; não são identificados pela posição desenhada no seu sprite.

## 5. Usar a IA semântica e a regressão que você já integrou

Você não precisa de Ollama nesta integração. O projeto existente usa embeddings + ChromaDB para recuperar respostas e um modelo de regressão para estimar tempo.

Se o ambiente completo já está preparado, feche a API rápida com Ctrl+C e execute o **INICIAR_API.bat original do seu projeto**. Não deixe os dois servidores tentando usar a porta 8000 ao mesmo tempo.

Se ainda não foi preparado, o **PREPARAR_API.bat original** instala as dependências completas, indexa a base e treina a regressão. Essa preparação pode demorar e precisa de internet para os downloads iniciais. Veja as mensagens no terminal. A atualização não altera o CSV, o treinamento nem os pesos do seu modelo.

No modo completo, `/health` mostra os estados dos três componentes: guia contextual, chatbot semântico e regressão. `/docs` mantém os testes de `/faq/search` e `/predict/value`. O formulário manual de métricas saiu da janela do jogo para deixar a interface resumida; a regressão continua disponível na API.

**Como apresentar corretamente:** a orientação contextual usa regras verificadas e o estado da partida. A busca semântica atende dúvidas que não foram resolvidas por essas regras, quando seu modelo está carregado. A regressão é uma funcionalidade separada. Esta versão não é um chatbot generativo e não promete responder qualquer assunto fora do jogo.

## 6. Se não conectar

- Deixe o terminal da API aberto e procure `Uvicorn running on http://127.0.0.1:8000`.
- Primeiro teste `/health` no navegador.
- Na Godot, use **Verificar API** na janela do assistente.
- O endereço padrão é `http://127.0.0.1:8000`. Para mudar, altere `endereco_api` no início de `Scripts/assistente_ia.gd`.
- Se o servidor estiver desligado, o painel informa o erro e mostra uma orientação LOCAL. Isso não é apresentado como resposta de um modelo de IA.
- Se aparecer “No module named api.guia_contextual”, faltou copiar `ServidorIA/api/guia_contextual.py`.
- Se aparecer “Failed loading res://Scripts/contexto_ia.gd”, faltou copiar esse script.
- Se a sala foi renomeada, atualize os nomes e regras em `Scripts/contexto_ia.gd`. Salas desconhecidas recebem orientação genérica.

Este passo a passo é para a **Godot/versão desktop no mesmo PC do Python**. Uma publicação Web com uma API em outro computador requer hospedagem, HTTPS e configuração própria de CORS; o endereço local do PC não se torna uma API pública.

## 7. Verificação

Validado com Godot 4.7.2 e servidor FastAPI local: envio real de contexto por HTTP, objetivos por progresso, controles reais, painel compacto, checkbox das dicas, retorno ao jogo, chefes, falha de rede e troca de cena. O guia Python também possui testes unitários em `Testes/test_guia_contextual.py`.

A busca semântica completa e a regressão não foram carregadas neste ambiente de validação. O teste usa o modo rápido; confira os estados dos modelos no seu PC se for apresentá-los.
