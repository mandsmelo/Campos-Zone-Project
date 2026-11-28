"""Orientações verificáveis baseadas no estado enviado pela Godot.
Não é um modelo generativo. Sem contexto, a API mantém a busca semântica original.
"""
import re
import json
from pathlib import Path

MENSAGEM_SEM_RESPOSTA = "Não encontrei uma resposta verificada para essa pergunta. Pergunte a um dos apresentadores da versão demo presentes na Expotec para saber a resposta."
BASE_DEMO = json.loads(Path(__file__).with_name("base_ajuda_demo.json").read_text(encoding="utf-8"))
import unicodedata

def normalizar(texto):
    return ''.join(c for c in unicodedata.normalize('NFD', str(texto).casefold()) if unicodedata.category(c) != 'Mn')

def comando(c, acao):
    dados = c.get('controles', {}).get(acao, {})
    controle = dados.get('controle') or 'não configurado'
    teclado = dados.get('teclado') or 'não configurado'
    return f'Controle: {controle}. Teclado/mouse: {teclado}.'

def responder(pergunta, c):
    q = normalizar(pergunta)
    objetivo = str(c.get('objetivo', 'Confira os objetos e portas da sala.'))
    p = c.get('progresso', {})
    f = c.get('ferramentas', [])
    luz = c.get('lanterna', {})
    proximos = c.get('proximos', [])
    texto = None
    extra = next((item for item in BASE_DEMO if any(normalizar(t) in q for t in item['perguntas'])), None)
    if extra:
        texto = extra['resposta'].replace('{interagir}', comando(c, 'interagir')).replace('{lanterna}', comando(c, 'lanterna'))
    elif any(x in q for x in ['lanterna','luz roxa','ultravioleta','uv']):
        texto = 'Para usar a lanterna, mantenha pressionado o comando de lanterna. ' + comando(c, 'lanterna')
        if not luz.get('possui'): texto += ' Este jogador ainda não possui uma lanterna: precisa receber ou recolher uma.'
        elif float(luz.get('bateria', 0)) <= 0: texto += ' Sua bateria está zerada. Procure pilhas ou, na arena de TI, use a estação de recarga.'
        if any(t in q for t in ['uv','ultravioleta','roxa']): texto += ' A lanterna UV pode ser encontrada no corredor de TI. '
        texto += ' A normal fica bloqueada em salas iluminadas; a UV funciona também no claro e afasta zumbis, sem causar dano. Cada jogador carrega uma lanterna; trocar deixa a anterior no chão.'
    elif any(x in q for x in ['controle','comando','botao','tecla','moviment','andar']):
        mapa = [('interagir','Interagir'),('lanterna','Lanterna (segurar)'),('atirar','Choque'),('radio','Rádio'),('correr','Correr'),('rastejar','Rastejar'),('pular','Pular'),('inventario','Inventário'),('voltar_menu','Salvar e voltar ao menu')]
        texto = '\n'.join(f'{nome}: {comando(c, acao)}' for acao,nome in mapa)
        texto += '\nMovimentação: ' + comando(c, 'move_left') + ' Consulte as ações direcionais do seu jogador.'
    elif any(x in q for x in ['correr','estamina','stamina','rastejar','pular']):
        acao = 'rastejar' if 'rastej' in q else ('pular' if 'pul' in q else 'correr')
        texto = comando(c, acao) + ' Correr consome stamina. Parar permite recuperá-la mais depressa.'
    elif any(x in q for x in ['lula','tentaculo','guindaste','garra','ancora']):
        texto = 'Na Lula, use o painel para mover a garra e o botão separado para descê-la sobre o colisor-alvo de um tentáculo exposto. O buraco vazio não pode ser destruído. Choque recolhe o tentáculo temporariamente. '
        if 'tentaculos' in c.get('chefes', {}): texto += f'Restam {c["chefes"]["tentaculos"]} tentáculos. '
        texto += 'Depois de destruir todos, acerte a Lula com a garra. Na dupla, um pode operar o painel e o outro o botão; no solo, faça essas ações em sequência. Desvie da tinta e evite os buracos. '
        if c.get('modo_chefes'): texto += 'Neste modo, a vitória avança automaticamente para TI.'
        else: texto += 'Na campanha, recolha a chave deixada pela Lula e use a porta de TI com a energia do corredor ligada.'
    elif any(x in q for x in ['zelador','sobrecarga','poca']):
        texto = 'Atraia o Zelador para uma poça de água e use o choque enquanto ele estiver sobre ela: a sobrecarga reduz sua vida. Fora da poça, o choque apenas paralisa. Interrompa sua aproximação com choque e desvie das bolas. Há recarga de bateria na arena. ' + comando(c, 'atirar')
    elif any(x in q for x in ['professor.exe','professor exe','servidor infectado','computador infectado']) or ('professor' in q and c.get('arquivo') == 'final_ti'):
        texto = 'O Professor.exe para quando você desliga o quadro elétrico da arena. Isso também apaga as luzes. Para vencer a dupla, derrote o Zelador e deixe o Professor.exe sem energia.'
    elif any(x in q for x in ['porta','chave','grade','alicate','fusivel','quadro','energia']):
        perto = next((x for x in proximos if x.get('tipo') in ['porta','quadro']), None)
        texto = objetivo
        if perto:
            if perto['tipo'] == 'quadro':
                chave = perto.get('fusivel', '')
                dono = p.get('dono_' + chave, 'jogador_1')
                texto = ('Este quadro já está ligado.' if perto.get('ligado') else (f'O fusível foi recolhido por {dono}; esse jogador deve instalar no quadro.' if p.get(chave) else 'Procure o fusível correspondente e interaja com o quadro usando o jogador que o recolheu.'))
            else:
                texto = f'Porta próxima: {perto.get("nome", "passagem")}. '
                modo = perto.get('modo_abertura', 0)
                if modo == 1: texto += 'Exige alicate no inventário de quem interage. '
                if modo == 2: texto += 'Exige notebook no inventário de quem interage e acerto no minigame. '
                if perto.get('exigir_energia'): texto += 'Também exige o quadro elétrico correspondente ligado. '
                if perto.get('chave_necessaria') == 9: texto += 'A chave necessária é a deixada pela Lula. '
                texto += 'Depois de liberar a passagem, pode ser necessário interagir novamente para entrar.\n' + objetivo
        texto += '\nInteragir: ' + comando(c, 'interagir')
    elif any(x in q for x in ['notebook','minigame','codigo','python','hacker']):
        texto = 'O jogador com o notebook deve interagir com uma porta de fechadura eletrônica. No minigame, leia o código Python e escolha a saída ou o valor pedido. Na sua versão atualizada, errar fecha a tentativa; reabrir apresenta outro desafio. ' + comando(c, 'interagir') + ' Confirmação no minigame: ' + comando(c, 'ui_accept')
    elif any(x in q for x in ['arma','taser','choque','atirar','bateria','pilha']):
        texto = 'Choque: ' + comando(c, 'atirar') + ' O taser tem menor alcance e pode atingir dois alvos próximos; a arma de choque tem alcance maior e atinge um alvo. Paredes bloqueiam os disparos. Arma e lanterna usam a mesma bateria. '
        texto += f'Este jogador equipa: {c.get("arma", "nenhuma")}. Bateria: {luz.get("bateria", 0):.0f}. '
        texto += 'Pilhas recarregam a bateria; recolha-as quando houver espaço para carga.'
    elif any(x in q for x in ['pegar','recolher','coletar']):
        texto = 'Aproxime-se do item e use a interação com o jogador que vai carregá-lo. ' + comando(c, 'interagir') + ' Alicate e notebook são pessoais; cada jogador equipa uma lanterna e uma arma. Se não conseguir, confira se esse jogador tem espaço e se a área de interação alcança o item.\n' + objetivo
    elif any(x in q for x in ['inventario','carregando','meus itens','tenho','com quem']):
        texto = f'Jogador {c.get("jogador",1)}: ferramentas: {", ".join(f) or "nenhuma"}; arma: {c.get("arma", "nenhuma")}; lanterna: {luz.get("tipo") if luz.get("possui") else "nenhuma"}. Cada ferramenta só funciona para quem a carrega.'
    elif any(x in q for x in ['radio','stella','estela','coordenador']):
        texto = 'Fale com a Stella pela interação quando estiver perto dela. O rádio é liberado após a apresentação dela. Rádio: ' + comando(c, 'radio') + '\n' + objetivo
    elif any(x in q for x in ['morrer','morte','checkpoint','salvar','continuar','start']):
        texto = 'Morrer restaura o estado do checkpoint, inclusive os combates. Start/Esc salva o estado atual e volta ao menu; Continuar recupera esse save. ' + comando(c, 'voltar_menu')
    else:
        for item in proximos:
            nome = normalizar(item.get('nome', ''))
            termos = [t for t in re.findall(r'\w+', nome) if len(t) > 3]
            if item.get('tipo') == 'objeto' and (any(t in q for t in termos) or any(t in q for t in ['objeto','curiosidade','isso','caixa'])):
                texto = f'{item.get("nome", "Objeto")}: {item.get("descricao", "Use a interação para examinar.")}'
                break
        if texto is None and any(x in q for x in ['o que faco agora','o que fazer agora','objetivo atual','estou perdido','proxima etapa','proximo objetivo','preciso de ajuda']): texto = objetivo
    if texto is None: return None
    return {'sucesso': True, 'encontrou_resposta': True, 'resposta': texto, 'sala': c.get('sala'), 'modo_resposta': 'guia_contextual', 'fontes': ['estado_atual_da_Godot', 'regras_verificadas_do_projeto']}
