"""Teste do testa-tir sem navegador: confere o config.json que o devkit grava."""
import json
import os
import unittest


class DKCONFIG(unittest.TestCase):

    def test_DKCONFIG_CT001(self):
        """CT001 - Endereço, opções e senha do devkit; TimeOut do teste preservado"""
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'config.json')) as arquivo:
            config = json.load(arquivo)
        print('URL=' + config['Url'])
        print('SENHA=' + config['Password'])
        self.assertEqual(config['Url'], 'http://appserver:1234/webapp/')
        self.assertEqual(config['Environment'], 'environment')
        self.assertTrue(config['Headless'])
        self.assertEqual(config['TimeOut'], 123)


suite = unittest.TestSuite()
suite.addTest(DKCONFIG('test_DKCONFIG_CT001'))
unittest.TextTestRunner(verbosity=2).run(suite)
