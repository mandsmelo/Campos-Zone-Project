import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'ServidorIA'))
from api.guia_contextual import responder

class GuiaTest(unittest.TestCase):
    def setUp(self):
        self.c = {'sala': 'Arena da Lula', 'arquivo': 'final', 'objetivo': 'Destrua os tentáculos com a garra.', 'progresso': {}, 'chefes': {'tentaculos': 4}, 'lanterna': {'possui': True, 'tipo': 'normal', 'bateria': 20}, 'ferramentas': ['alicate'], 'controles': {'lanterna': {'controle': 'RT / R2', 'teclado': 'L'}, 'interagir': {'controle': 'B / Círculo', 'teclado': 'E'}, 'ui_accept': {'controle': 'B / Círculo', 'teclado': 'Enter'}}}
    def texto(self, pergunta): return responder(pergunta, self.c)['resposta']
    def test_objetivo(self): self.assertEqual(self.texto('O que faço agora?'), self.c['objetivo'])
    def test_botao_real_lanterna(self): self.assertIn('RT / R2', self.texto('Qual botão liga a lanterna?'))
    def test_sem_lanterna(self):
        self.c['lanterna']['possui'] = False
        self.assertIn('ainda não possui', self.texto('lanterna'))
    def test_bateria_zero(self):
        self.c['lanterna']['bateria'] = 0
        self.assertIn('zerada', self.texto('lanterna'))
    def test_uv(self): self.assertIn('corredor de TI', self.texto('onde está a UV?'))
    def test_lula_real(self): self.assertIn('4 tentáculos', self.texto('como vencer a Lula?'))
    def test_chefes(self):
        self.c['modo_chefes'] = True
        self.assertIn('automaticamente', self.texto('lula'))
    def test_zelador(self): self.assertIn('Fora da poça', self.texto('choque no zelador'))
    def test_professor(self):
        self.c['arquivo'] = 'final_ti'
        self.assertIn('desliga o quadro', self.texto('como derroto o professor?'))
    def test_fusivel_dono(self):
        self.c['proximos'] = [{'tipo': 'quadro', 'fusivel': 'fusivel_teste', 'ligado': False}]
        self.c['progresso'] = {'fusivel_teste': True, 'dono_fusivel_teste': 'jogador_2'}
        self.assertIn('jogador_2', self.texto('quadro'))
    def test_porta_notebook(self):
        self.c['proximos'] = [{'tipo': 'porta', 'nome': 'TI', 'modo_abertura': 2, 'chave_necessaria': 9}]
        texto = self.texto('porta')
        self.assertIn('notebook no inventário', texto)
        self.assertIn('deixada pela Lula', texto)
    def test_objeto_descrito(self):
        self.c['proximos'] = [{'tipo': 'objeto', 'nome': 'Estetoscópio', 'descricao': 'Permite escutar sons do corpo.'}]
        self.assertIn('sons do corpo', self.texto('para que serve o estetoscópio?'))
    def test_fora_da_base(self): self.assertIsNone(responder('Qual a capital da Islândia?', self.c))
    def test_checkpoint(self): self.assertIn('checkpoint', self.texto('o que acontece ao morrer?'))
    def test_coleta(self): self.assertIn('B / Círculo', self.texto('como pegar um item?'))
    def test_minigame_botao(self): self.assertIn('Confirmação', self.texto('como usar notebook?'))

if __name__ == '__main__': unittest.main()
