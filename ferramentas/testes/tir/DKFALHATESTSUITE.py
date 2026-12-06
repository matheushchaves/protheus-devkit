"""Teste do testa-tir sem navegador: falha de propósito.

O runner no estilo da skill oficial sai com 0 mesmo com falha; o testa-tir precisa sair com 1.
"""
import unittest


class DKFALHA(unittest.TestCase):

    def test_DKFALHA_CT001(self):
        """CT001 - Falha proposital"""
        self.fail('falha proposital do verifica-ia')


suite = unittest.TestSuite()
suite.addTest(DKFALHA('test_DKFALHA_CT001'))
unittest.TextTestRunner(verbosity=2).run(suite)
