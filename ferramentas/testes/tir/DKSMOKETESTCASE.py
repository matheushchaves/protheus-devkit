from datetime import date
import unittest

from tir import Webapp


class DKSMOKE(unittest.TestCase):
    """Teste de fumaça: entra no Protheus e abre o cadastro de produtos."""

    @classmethod
    def setUpClass(inst):
        inst.oHelper = Webapp()
        inst.oHelper.Setup('SIGAMDI', date.today().strftime('%d/%m/%Y'), '99', '01')

    def test_DKSMOKE_CT001(self):
        """CT001 - Abre o MATA010"""
        self.oHelper.Program('MATA010')
        self.oHelper.AssertTrue()

    @classmethod
    def tearDownClass(inst):
        inst.oHelper.TearDown()


if __name__ == '__main__':
    unittest.main()
