extends RefCounted

# Histórico narrativo armazenado nos metadados já cobertos pelo checkpoint.
const EVENTOS: Dictionary = {
  "saida_enfermagem": {
    "radio": [
      [
        "Cromos",
        "Professor, consegui sair da enfermagem. Vou tentar o setor de TI."
      ],
      [
        "COORDENADOR",
        "Certo. Use o notebook nos terminais e o alicate nas grades leves. Explore as passagens sem se arriscar à toa."
      ]
    ],
    "stella": [
      [
        "Cromos",
        "Saí da enfermagem e encontrei uma passagem para o setor de TI."
      ],
      [
        "Stella",
        "Já é um avanço! Vá olhando as salas. Se encontrar uma saída segura, volte para me avisar."
      ]
    ],
    "lembrete_radio": "Explore o setor de TI. O notebook e o alicate podem abrir caminhos diferentes.",
    "lembrete_stella": "Confira as salas do setor de TI e volte se descobrir uma passagem segura."
  },
  "sala_armas": {
    "radio": [
      [
        "Cromos",
        "Professor, entrei numa sala com um taser e uma arma de choque. Isso fazia parte da Expotec?"
      ],
      [
        "COORDENADOR",
        "Era uma demonstração de equipamentos. Agora eles podem ajudar contra os infectados."
      ],
      [
        "COORDENADOR",
        "O taser alcança menos e pode atingir até dois alvos próximos. A arma de choque alcança mais, causa mais dano e atinge um alvo por disparo."
      ],
      [
        "COORDENADOR",
        "As duas consomem a bateria compartilhada com a lanterna. Só cabe uma arma equipada por jogador; ao trocar, a anterior fica no chão."
      ]
    ],
    "stella": [
      [
        "Cromos",
        "Encontrei uma sala com duas armas elétricas."
      ],
      [
        "Stella",
        "Finalmente uma demonstração da Expotec com aplicação prática! Só não gaste toda a bateria na primeira tentativa."
      ],
      [
        "Cromos",
        "Vou escolher uma e procurar um caminho."
      ]
    ],
    "lembrete_radio": "Escolha uma arma elétrica e preserve a bateria. Ao trocar, a arma anterior fica no chão.",
    "lembrete_stella": "Se for usar as armas elétricas, fique de olho na bateria da lanterna também."
  },
  "arma_coletada": {
    "radio": [
      [
        "Cromos",
        "Professor, já equipei uma das armas elétricas."
      ],
      [
        "COORDENADOR",
        "Ótimo. Aproxime-se de um alvo com caminho livre e use o botão de disparo. Paredes bloqueiam o choque."
      ],
      [
        "COORDENADOR",
        "Procure pilhas e evite gastar carga sem necessidade."
      ]
    ],
    "stella": [
      [
        "Cromos",
        "Consegui equipar uma arma elétrica."
      ],
      [
        "Stella",
        "Boa! Agora você tem um plano melhor do que correr gritando. Mas correr ainda pode ajudar."
      ]
    ],
    "lembrete_radio": "Sua arma usa bateria. Procure um alvo próximo e sem uma parede entre vocês.",
    "lembrete_stella": "A arma ajuda, mas não precisa enfrentar todo mundo para provar que funciona."
  },
  "sala_fusivel": {
    "radio": [
      [
        "Cromos",
        "Professor, esta outra sala de TI está cheia de infectados."
      ],
      [
        "COORDENADOR",
        "Não entre no meio deles. Abra espaço, observe as rotas e procure o fusível. Ele pode devolver energia ao quadro do corredor onde fiquei."
      ]
    ],
    "stella": [
      [
        "Cromos",
        "Entrei em outra sala de TI. Está cheia de zumbis."
      ],
      [
        "Stella",
        "Então a reunião de suporte ficou pior do que eu imaginava... Não se cerque. Procure uma passagem e volte inteiro."
      ]
    ],
    "lembrete_radio": "Procure o fusível na sala de TI sem deixar os infectados cercarem você.",
    "lembrete_stella": "Na sala cheia de infectados, mantenha uma rota de fuga antes de procurar o fusível."
  },
  "fusivel_ti": {
    "radio": [
      [
        "Cromos",
        "Professor, peguei o fusível na sala de TI."
      ],
      [
        "COORDENADOR",
        "Leve-o ao quadro elétrico do corredor onde estou, perto da Stella. Instale e espere a energia restabelecer."
      ],
      [
        "COORDENADOR",
        "Isso deve liberar os acessos que dependem daquele quadro."
      ]
    ],
    "stella": [
      [
        "Cromos",
        "Consegui pegar o fusível naquela sala lotada."
      ],
      [
        "Stella",
        "Você voltou com o fusível e sem virar um deles. Já considero um ótimo resultado!"
      ],
      [
        "Stella",
        "O quadro é aqui no corredor. Veja se consegue devolver a energia."
      ]
    ],
    "lembrete_radio": "Instale o fusível no quadro do corredor onde estão a Stella e eu.",
    "lembrete_stella": "O fusível daquela sala serve no quadro deste corredor."
  },
  "lanterna_uv": {
    "radio": [
      [
        "Cromos",
        "Professor, peguei uma lanterna de luz roxa. É algum equipamento diferente?"
      ],
      [
        "COORDENADOR",
        "É uma lanterna UV. Enquanto estiver ligada e tiver bateria, ela afasta os zumbis, inclusive em locais claros."
      ],
      [
        "COORDENADOR",
        "Ela não causa dano. Use para abrir espaço; a bateria continua sendo um recurso limitado."
      ]
    ],
    "stella": [
      [
        "Cromos",
        "Peguei uma lanterna UV. Pode ser útil para abrir caminho entre os infectados."
      ],
      [
        "Stella",
        "Uma lanterna de balada contra zumbis? Se funcionar, eu nunca mais reclamo da iluminação da Expotec."
      ],
      [
        "Cromos",
        "Só preciso cuidar da bateria."
      ]
    ],
    "lembrete_radio": "A UV afasta zumbis enquanto está ligada e tem carga. Ela não elimina os inimigos.",
    "lembrete_stella": "Guarde carga para a UV. Fazer os infectados darem espaço pode ser melhor do que lutar."
  },
  "ti_concluida": {
    "radio": [
      [
        "Cromos",
        "Consegui restabelecer a energia do corredor."
      ],
      [
        "COORDENADOR",
        "Ótimo trabalho. Os acessos ligados a esse quadro podem ser usados agora. Confira o caminho para a saída."
      ]
    ],
    "stella": [
      [
        "Cromos",
        "O fusível funcionou. A energia do corredor voltou."
      ],
      [
        "Stella",
        "Até que enfim uma luz no fim do corredor! Confira os acessos que estavam sem energia."
      ]
    ],
    "lembrete_radio": "Com a energia do corredor restaurada, confira os acessos e siga para a saída.",
    "lembrete_stella": "Agora que a energia voltou, veja qual acesso leva à saída."
  },
  "sala_lula": {
    "radio": [
      [
        "Cromos",
        "Professor... tem uma lula enorme e muito estranha nesta sala."
      ],
      [
        "COORDENADOR",
        "Não me diga que é o Lula Molusco. Pelo jeito, o vírus também chegou ao aquário."
      ],
      [
        "Cromos",
        "Esse nome veio antes ou depois de ele começar a tentar me matar?"
      ],
      [
        "COORDENADOR",
        "Antes! Há um guindaste nessa sala. Usávamos para levantar o aquário dele. Use o painel para posicionar a garra e o botão separado para descer."
      ],
      [
        "COORDENADOR",
        "Acerte os tentáculos expostos na base. Buracos vazios não são destruídos pela garra, e cair neles é fatal. O choque só faz o tentáculo se esconder por um tempo."
      ],
      [
        "COORDENADOR",
        "Elimine todos os tentáculos antes de tentar derrotar a lula. Quando ela preparar uma pancada, afaste-se."
      ]
    ],
    "stella": [
      [
        "Cromos",
        "O Lula Molusco foi infectado. Ele tomou conta da sala do aquário."
      ],
      [
        "Stella",
        "O Lula Molusco? Não acredito! Ele era tão tranquilo... no máximo brigava com o filtro do aquário."
      ],
      [
        "Cromos",
        "Agora está brigando comigo. Vou usar o guindaste para tentar resolver."
      ],
      [
        "Stella",
        "Então mantenha distância. Eu gostava mais dele quando o maior perigo era molhar a visita."
      ]
    ],
    "lembrete_radio": "Use o painel e o botão da garra para eliminar os tentáculos expostos. Evite os buracos e as pancadas da lula.",
    "lembrete_stella": "Cuidado com o Lula Molusco. Use o guindaste e não tente abraçar o antigo mascote."
  },
  "tentaculos_eliminados": {
    "radio": [
      [
        "Cromos",
        "Professor, eliminei todos os tentáculos!"
      ],
      [
        "COORDENADOR",
        "Agora posicione a garra sobre a região do corpo da lula e acione o botão. Um golpe certeiro deve encerrar isso."
      ]
    ],
    "stella": [
      [
        "Cromos",
        "Consegui eliminar todos os tentáculos do Lula Molusco."
      ],
      [
        "Stella",
        "Então falta acabar com essa versão nada amigável dele. Acerte a garra e saia daí!"
      ]
    ],
    "lembrete_radio": "Todos os tentáculos foram eliminados. Acerte o corpo da lula com a garra.",
    "lembrete_stella": "Falta a lula. Posicione a garra com cuidado e termine essa luta."
  }
}
const SALAS: Dictionary = {
 "res://Fases/corredor1.tscn": "saida_enfermagem",
 "res://Cenas/salati.tscn": "sala_armas",
 "res://Fases/salati_2.tscn": "sala_fusivel",
 "res://Fases/final.tscn": "sala_lula"
}

static func registrar(evento: String) -> void:
	if not EVENTOS.has(evento):
		return
	var historico: Array = ProgressoJogo.get_meta(&"demo_eventos", []).duplicate()
	if historico.has(evento):
		return
	historico.append(evento)
	ProgressoJogo.set_meta(&"demo_eventos", historico)

static func registrar_sala(caminho: String) -> void:
	sincronizar()
	if SALAS.has(caminho):
		registrar(String(SALAS[caminho]))

static func sincronizar() -> void:
	# Reconhece também partidas que já estavam em progresso.
	if ProgressoJogo.get_meta(&"coleta_fusivel_corredor_cena_2", false):
		registrar("fusivel_ti")
	if ProgressoJogo.get_meta(&"lanterna_tipo", "normal") == "uv":
		registrar("lanterna_uv")
	if ProgressoJogo.get_meta(&"energia_corredor_cena_2", false):
		registrar("ti_concluida")

static func obter_conversa(canal: String, nome_player: String, nome_stella: String = "Stella") -> Dictionary:
	sincronizar()
	var historico: Array = ProgressoJogo.get_meta(&"demo_eventos", [])
	if historico.is_empty():
		return {}
	var vistos: Array = ProgressoJogo.get_meta(StringName("demo_vistos_" + canal), [])
	# Só usa o marco mais recente: voltar de sala não regride a história.
	var evento: String = String(historico.back())
	var lembrete: bool = vistos.has(evento)
	var dados: Dictionary = EVENTOS[evento]
	var falas: Array[Dictionary] = []
	var tipo: int = 1 if canal == "radio" else 0
	if lembrete:
		falas.append({"nome": "COORDENADOR" if canal == "radio" else nome_stella,
			"texto": String(dados["lembrete_" + canal]), "tipo": tipo})
	else:
		for linha in dados[canal]:
			var nome: String = String(linha[0])
			if nome == "Cromos": nome = nome_player
			if nome == "Stella": nome = nome_stella
			falas.append({"nome": nome, "texto": String(linha[1]), "tipo": tipo})
	# Evita instruções vencidas ao voltar a assuntos antigos.
	if evento == "fusivel_ti" and historico.has("ti_concluida"):
		falas = [{"nome": "COORDENADOR" if canal == "radio" else nome_stella,
			"texto": "O fusível que você encontrou na TI já devolveu a energia ao corredor. Confira os acessos liberados.", "tipo": tipo}]
	if evento == "sala_lula" and historico.has("tentaculos_eliminados"):
		falas = [{"nome": "COORDENADOR" if canal == "radio" else nome_stella,
			"texto": "O Lula Molusco está sem os tentáculos. Falta acertar o corpo com a garra.", "tipo": tipo}]
	return {"evento": evento, "falas": falas}

static func concluir(canal: String, evento: String) -> void:
	var chave := StringName("demo_vistos_" + canal)
	var vistos: Array = ProgressoJogo.get_meta(chave, []).duplicate()
	if not vistos.has(evento):
		vistos.append(evento)
		ProgressoJogo.set_meta(chave, vistos)
