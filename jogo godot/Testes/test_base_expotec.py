import os
import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'ServidorIA'))
from api.guia_contextual import responder, BASE_DEMO, MENSAGEM_SEM_RESPOSTA

class BaseDemoTest(unittest.TestCase):
    def setUp(self):
        self.c={'sala':'Corredor','objetivo':'Explore a sala.','jogador':2,'controles':{'interagir':{'controle':'B do jogador 2','teclado':'E'}}}
    def test_cura(self):
        for q in ['Como recupero a vida?','Onde tem filtro?','Como recuperar vida?']:
            t=responder(q,self.c)['resposta']
            self.assertIn('um coração',t)
            self.assertIn('dois usos',t)
            self.assertIn('B do jogador 2',t)
    def test_campanha(self):
        t=responder('Quais são os objetivos do jogo?',self.c)['resposta']
        for palavra in ['Stella','enfermagem','Lula','Zelador','Professor.exe']: self.assertIn(palavra,t)
    def test_base_inteira(self):
        for item in BASE_DEMO:
            for q in item['perguntas']:
                with self.subTest(q=q):
                    r=responder(q,self.c)
                    self.assertIsNotNone(r)
                    self.assertNotIn('{interagir}',r['resposta'])
    def test_nao_inventar(self):
        for q in ['Como faço uma receita de bolo?','Onde fica Marte?','Qual a senha secreta que não existe?']:
            self.assertIsNone(responder(q,self.c))
    def test_fallback_api_rapida(self):
        from api import servidor
        modelo,colecao=servidor.modelo_embedding,servidor.colecao
        try:
            servidor.modelo_embedding=None; servidor.colecao=None
            r=servidor.buscar_faq(servidor.PerguntaRequest(pergunta='Como faço uma receita de bolo?',contexto=self.c))
            self.assertFalse(r['encontrou_resposta'])
            self.assertEqual(r['resposta'],MENSAGEM_SEM_RESPOSTA)
        finally: servidor.modelo_embedding=modelo; servidor.colecao=colecao
