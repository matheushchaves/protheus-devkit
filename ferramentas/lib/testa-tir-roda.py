"""Roda um teste TIR dentro do container da imagem oficial (ferramentas/testa-tir).

Uso: python3 testa-tir-roda.py <pasta do teste> <arquivo .py> <pasta de saída>

1. Copia a pasta do teste para uma área só do container.
2. Grava ali o config.json do TIR com endereço, ambiente, usuário e senha do devkit.
   Os outros campos do config.json do teste (TimeOut, DebugLog...) continuam valendo.
   A senha vem da variável PROTHEUS_PASSWORD e nunca vai para o disco da máquina.
3. Roda o teste e deixa na pasta de saída: saida.txt (a saída do teste), log/ (os arquivos
   que o TIR criar, como o log em JSON) e capturas/ (capturas de tela).

Sai com o código do teste. Um "FAILED (...)" do unittest também conta como falha,
porque o runner do TESTSUITE.py da skill oficial sempre sai com 0.
"""
import json
import os
import re
import shutil
import subprocess
import sys

TRABALHO = '/tmp/devkit-tir'


def montar_config(pasta: str, saida: str) -> dict:
    config = {}
    arquivo = os.path.join(pasta, 'config.json')
    if os.path.exists(arquivo):
        with open(arquivo, encoding='utf-8-sig') as entrada:
            config = json.load(entrada)
    config.update({
        'Url': os.environ['TIR_URL'],
        'Environment': os.environ['TIR_AMBIENTE'],
        'User': os.environ.get('PROTHEUS_USER', 'admin'),
        'Password': os.environ.get('PROTHEUS_PASSWORD', ''),
        'Browser': 'Firefox',
        'Headless': True,
        'LogFolder': os.path.join(saida, 'log'),
        'ScreenshotFolder': os.path.join(saida, 'capturas'),
    })
    # A partir da 12.1.2410, a tela de login do WebApp é em PO UI.
    config.setdefault('POUILogin', os.environ.get('TIR_LOGIN_POUI') == '1')
    # Na tela em PO UI, o botão Entrar fica desligado com a senha vazia, e o TIR nem preenche
    # senha vazia. Um espaço resolve, como no login manual (README, "Para acessar o Protheus Web").
    if config['POUILogin'] and not config['Password']:
        config['Password'] = ' '
    config.setdefault('Language', 'pt-br')
    config.setdefault('TimeOut', int(os.environ.get('TIR_TIMEOUT', '90')))
    return config


def copiar_novos(antes: set, saida: str, senha: str) -> None:
    """Copia para <saida>/log os arquivos que o teste criou, com a senha mascarada nos de texto."""
    for pasta, _, arquivos in os.walk(TRABALHO):
        if '__pycache__' in pasta:
            continue
        for nome in arquivos:
            caminho = os.path.join(pasta, nome)
            relativo = os.path.relpath(caminho, TRABALHO)
            if relativo in antes or relativo == 'config.json':
                continue
            destino = os.path.join(saida, 'log', relativo)
            os.makedirs(os.path.dirname(destino), exist_ok=True)
            with open(caminho, 'rb') as origem:
                conteudo = origem.read()
            if senha and not nome.lower().endswith(('.png', '.jpg', '.jpeg')):
                conteudo = conteudo.replace(senha.encode('utf-8'), b'***')
            with open(destino, 'wb') as copia:
                copia.write(conteudo)


def main() -> int:
    pasta, teste, saida = sys.argv[1], sys.argv[2], sys.argv[3]
    shutil.rmtree(TRABALHO, ignore_errors=True)
    shutil.copytree(pasta, TRABALHO)
    antes = {os.path.relpath(os.path.join(p, n), TRABALHO) for p, _, ns in os.walk(TRABALHO) for n in ns}
    for nome in ('log', 'capturas'):
        os.makedirs(os.path.join(saida, nome), exist_ok=True)
    with open(os.path.join(TRABALHO, 'config.json'), 'w', encoding='utf-8') as arquivo:
        json.dump(montar_config(pasta, saida), arquivo, indent=4)

    senha = os.environ.get('PROTHEUS_PASSWORD', '')
    falhou = False
    processo = subprocess.Popen([sys.executable, '-u', teste], cwd=TRABALHO, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, errors='replace')
    with open(os.path.join(saida, 'saida.txt'), 'w', encoding='utf-8') as registro:
        for linha in processo.stdout:
            if senha:
                linha = linha.replace(senha, '***')
            if re.match(r'^FAILED \(', linha):
                falhou = True
            sys.stdout.write(linha)
            sys.stdout.flush()
            registro.write(linha)
    codigo = processo.wait()
    copiar_novos(antes, saida, senha)
    return codigo or (1 if falhou else 0)


if __name__ == '__main__':
    sys.exit(main())
