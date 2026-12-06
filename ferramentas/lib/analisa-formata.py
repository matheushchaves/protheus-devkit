"""Formata o resultado do analisador oficial da TOTVS no padrão do devkit.

Roda dentro do container do analisador (ferramentas/analisa), com o python3 da imagem.
Uso: python3 analisa-formata.py <pasta com output.json, mapa.tsv e console.log>

Imprime uma linha por apontamento, no formato "fonte(linha) SEVERIDADE REGRA mensagem",
e um resumo no fim. O mapa.tsv troca o nome do fonte pelo caminho que o usuário passou.
"""
import json
import os
import re
import sys

# As mesmas regras que o output.py da imagem deixa de fora.
IGNORADAS = {'CA1001-2', 'CA2053', 'CS1000'}
LIMITE_TRECHO = 160


def ler_mapa(caminho: str) -> dict:
    nomes = {}
    if not os.path.exists(caminho):
        return nomes
    with open(caminho, encoding='utf-8') as arquivo:
        for linha in arquivo:
            partes = linha.rstrip('\r\n').split('\t')
            if len(partes) >= 2:
                nomes[partes[0]] = partes[1]
    return nomes


def limpar(mensagem: str, regra: str) -> str:
    # A maioria começa com "Regra: CA1004: ..."; algumas, só com "BG1200: ...".
    texto = re.sub(r'^(?:Regra:\s*)?(?:' + re.escape(regra) + r':\s*)+', '', mensagem)
    texto = re.sub(r'\s*-\s*Linha:\s*\d+\s*$', '', texto)
    descricao, _, trecho = texto.partition(' | Conteúdo: ')
    trecho = ' '.join(trecho.split())
    if len(trecho) > LIMITE_TRECHO:
        trecho = trecho[:LIMITE_TRECHO] + '...'
    if trecho and trecho != descricao.strip():
        return '{} [{}]'.format(descricao.strip(), trecho)
    return descricao.strip()


def mostrar_falha(pasta: str) -> None:
    print('ERRO: o analisador não gerou resultado. Fim da saída dele:', file=sys.stderr)
    log = os.path.join(pasta, 'console.log')
    if os.path.exists(log):
        with open(log, encoding='utf-8', errors='replace') as arquivo:
            for linha in arquivo.readlines()[-20:]:
                print('  ' + linha.rstrip(), file=sys.stderr)


def main() -> int:
    pasta = sys.argv[1]
    resultado = os.path.join(pasta, 'output.json')
    if not os.path.exists(resultado):
        mostrar_falha(pasta)
        return 3
    with open(resultado, encoding='utf-8') as arquivo:
        dados = json.load(arquivo)
    nomes = ler_mapa(os.path.join(pasta, 'mapa.tsv'))

    apontamentos = []
    for fonte, itens in dados.items():
        for item in itens:
            regra = item.get('rule') or ''
            if not regra or regra in IGNORADAS:
                continue
            linha = str(item.get('line') or '')
            ordem = int(linha) if linha.isdigit() else 0
            apontamentos.append((nomes.get(fonte, fonte), ordem, linha, item.get('severity') or '?', regra,
                                 limpar(item.get('message') or '', regra)))
    apontamentos.sort(key=lambda a: (a[0].lower(), a[1]))

    contagem = {}
    for caminho, _, linha, severidade, regra, mensagem in apontamentos:
        local = '{}({})'.format(caminho, linha) if linha else caminho
        print('{} {} {} {}'.format(local, severidade, regra, mensagem))
        contagem[severidade] = contagem.get(severidade, 0) + 1

    if contagem:
        detalhe = ', '.join('{} {}'.format(n, s) for s, n in sorted(contagem.items()))
    else:
        detalhe = 'nenhum apontamento'
    print('Resumo: {} fonte(s) analisado(s); {}.'.format(len(dados), detalhe))
    return 0


if __name__ == '__main__':
    sys.exit(main())
