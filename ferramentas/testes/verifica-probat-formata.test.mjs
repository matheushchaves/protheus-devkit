// Testes do formatador do resultado do PROBAT (ferramentas/lib/testa-probat-formata.mjs).
// Não precisam do Docker. Uso: node --test ferramentas/testes/verifica-probat-formata.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { decodificar, formatar } from '../lib/testa-probat-formata.mjs';

const AQUI = dirname(fileURLToPath(import.meta.url));
const FORMATADOR = join(AQUI, '..', 'lib', 'testa-probat-formata.mjs');
const ler = (nome) => decodificar(readFileSync(join(AQUI, 'fontes', 'probat', nome)));

test('todos ok: linha ok e código 0', () => {
  const r = formatar(ler('resultado-ok.xml'));
  assert.ok(r.linhas.includes('ok    TEST_DKSOMA_FN.TLPP(6) U_TDKSOMA'));
  assert.equal(r.linhas.at(-1), 'Resultado: 1 teste(s), 1 ok, 0 falha(s), 0 pulado(s)');
  assert.equal(r.codigo, 0);
});

test('falha de assert mostra obtido e esperado', () => {
  const r = formatar(ler('resultado-falhas.xml'));
  assert.ok(r.linhas.includes('FALHA TEST_DKSOMA.TLPP(28) TEST_DKSOMA:FALHAPROPOSITAL - obtido 4, esperado 5 (falha de proposito para ver o relatorio)'));
  assert.ok(r.linhas.includes('ok    TEST_DKSOMA.TLPP(24) TEST_DKSOMA:SOMAPOSITIVOS'));
  assert.equal(r.codigo, 1);
});

test('erro de execução mostra o fonte e a linha do teste', () => {
  assert.ok(formatar(ler('resultado-falhas.xml')).linhas.includes(
    'ERRO  TEST_DKERRO.TLPP(24) TEST_DKERRO:FUNCAOINEXISTENTE - InterFunctionCall: cannot find function U_NAOEXISTE in AppMap'));
});

test('erro sem linha na mensagem usa o caso do XML', () => {
  assert.ok(formatar(ler('resultado-falhas.xml')).linhas.includes(
    'ERRO  PROBAT_ENGINE.TLPP(1770) TEST_DKERRO:OUTROERRO - variable does not exist X'));
});

test('erro no @Setup (caso da classe) mostra o fonte e a linha', () => {
  assert.ok(formatar(ler('resultado-falhas.xml')).linhas.includes(
    'ERRO  TEST_PEDIDO.TLPP(62) TEST_PEDIDO - invalid class PEDIDO'));
});

test('erro dentro do código testado aponta o fonte testado', () => {
  assert.ok(formatar(ler('resultado-falhas.xml')).linhas.includes(
    'ERRO  DKDESC.PRW(12) TEST_DKDESC:DESCONTOSIMPLES - variable does not exist NVALOR'));
});

test('caractere inválido ganha a dica de usar ASCII na descrição', () => {
  assert.ok(formatar(ler('resultado-falhas.xml')).linhas.includes(
    'ERRO  PROBAT_ENGINE.TLPP(1219) TEST_DKDESC:SEMDESCONTO - invalid character found (use só ASCII na descrição do @Test)'));
});

test('números demais na descrição ganham dica', () => {
  assert.ok(formatar(ler('resultado-falhas.xml')).linhas.includes(
    'ERRO  PROBAT_ENGINE.TLPP(1219) TEST_DKDESC:DESCONTOSIMPLES - exceeded tolerance for numeric in description string (use menos números na descrição do @Test)'));
});

test('acentos em CP1252 saem certos', () => {
  assert.ok(formatar(ler('resultado-falhas.xml')).linhas.includes(
    'FALHA TEST_TEXTO.TLPP(12) TEST_TEXTO:ACENTO - obtido nao, esperado não (validação de ação)'));
});

test('zero testes: aviso e código 1', () => {
  const r = formatar(ler('resultado-vazio.xml'));
  assert.ok(r.linhas.some((l) => l.startsWith('Nenhum teste encontrado.')));
  assert.equal(r.codigo, 1);
});

test('vários fontes com um sem testes: aviso do fonte e código 1', () => {
  const r = formatar(ler('resultado-parcial.xml'));
  assert.ok(r.linhas.includes('Nenhum teste encontrado em test_nao_compilado.tlpp. Compile o teste com ferramentas/compila e confira o nome do fonte.'));
  assert.equal(r.codigo, 1);
});

test('linha ERRO dá código 1 mesmo com failures=0 no cabeçalho', () => {
  const r = formatar(ler('resultado-erro-sem-contagem.xml'));
  assert.ok(r.linhas.some((l) => l.startsWith('ERRO  TEST_PEDIDO.TLPP(62)')));
  assert.equal(r.codigo, 1);
});

test('zero testes: a dica serve para .sh e .ps1', () => {
  assert.ok(formatar(ler('resultado-vazio.xml')).linhas.includes(
    'Nenhum teste encontrado. Compile os testes com ferramentas/compila e confira o nome do fonte.'));
});

test('quebra de linha no valor ou na descrição: continua uma linha por caso', () => {
  assert.ok(formatar(ler('resultado-formato.xml')).linhas.includes(
    'FALHA TEST_TEXTO.TLPP(20) TEST_TEXTO:QUEBRA - obtido linha1 linha2, esperado linha1 (texto com quebra de linha)'));
});

test('valor com colchetes sai inteiro', () => {
  assert.ok(formatar(ler('resultado-formato.xml')).linhas.includes(
    'FALHA TEST_TEXTO.TLPP(30) TEST_TEXTO:COLCHETES - obtido [a], esperado [b]'));
});

test('CLI com arquivo inexistente: ERRO e código 1', () => {
  const p = spawnSync(process.execPath, [FORMATADOR, '/nao/existe.xml'], { encoding: 'utf8' });
  assert.equal(p.status, 1);
  assert.match(p.stderr, /^ERRO: Resultado do PROBAT não encontrado/);
});
