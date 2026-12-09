/**
 * Formata o resultado do PROBAT (XML JUnit gravado pelo tlppCore) no padrão do devkit.
 *
 * Roda no Node do host, chamado por ferramentas/testa-probat.sh e .ps1.
 * Uso: node testa-probat-formata.mjs <resultado.xml>
 *
 * Imprime uma linha por caso de teste ("ok", "FALHA", "ERRO", "PULOU") e um resumo no fim.
 * Sai com 1 se algum teste falhar ou se nenhum teste for encontrado. O XML vem em CP1252.
 */
import { readFileSync, realpathSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const NENHUM_TESTE = 'Nenhum teste encontrado. Compile os testes com ferramentas/compila e confira o nome do fonte.';
const ENTIDADES = { lt: '<', gt: '>', amp: '&', quot: '"', apos: "'" };
// Atributos podem ter ">" e quebras de linha dentro das aspas.
const ATRIBUTOS = '((?:[^>"]|"[^"]*")*?)';
const CASO = new RegExp(`<testcase\\b${ATRIBUTOS}(?:\\/>|>([\\s\\S]*?)<\\/testcase>)`, 'g');
// Linha do erro do ADVPL/TLPP: "<mensagem> on <função ou classe:método>(<fonte>) <data> <hora> line : <n>".
const ERRO_COM_LINHA = /^(.*?)\s+on \S+?\(([^)]+)\)\s+\S+\s+\S+\s+line\s*:\s*(\d+)/;
// O PROBAT valida a descrição do @Test: sem acentos e com poucos números.
const DICAS = {
  'invalid character found': 'use só ASCII na descrição do @Test',
  'exceeded tolerance for numeric in description string': 'use menos números na descrição do @Test',
};
// O esperado termina no "]" seguido de outro campo ("| Description:") ou do fim: o valor pode ter colchetes.
const OBTIDO_ESPERADO = /Result:\s*\{[^}]*\}-\[([\s\S]*?)\]\s*\|\s*Expected:\s*\{[^}]*\}-\[([\s\S]*?)\](?=\s*(?:\|\s*\w+:|$))/;

/** Converte os bytes do XML (CP1252) em texto. */
export function decodificar(bytes) {
  return new TextDecoder('windows-1252').decode(bytes);
}

// Uma linha por caso: quebras de linha e espaços repetidos viram um espaço.
const umaLinha = (texto) => texto.replace(/\s+/g, ' ').trim();

function desescapar(texto) {
  return texto.replace(/&(#x[0-9a-f]+|#\d+|lt|gt|amp|quot|apos);/gi, (_, e) => {
    if (e[0] !== '#') return ENTIDADES[e.toLowerCase()];
    const hexa = e[1].toLowerCase() === 'x';
    return String.fromCodePoint(parseInt(e.slice(hexa ? 2 : 1), hexa ? 16 : 10));
  });
}

function atributos(texto) {
  const resultado = {};
  for (const m of texto.matchAll(/([\w:-]+)\s*=\s*"([^"]*)"/g)) resultado[m[1]] = desescapar(m[2]);
  return resultado;
}

function nomeDoCaso(caso) {
  const classe = caso.classname?.split('.').pop();
  // Erro no construtor ou no @Setup: o caso é da classe inteira.
  if (classe && (caso.name ?? '').startsWith('Class:')) return classe;
  const metodo = (caso.name ?? '').match(/^(?:Method|Function):\s*([^(\s]+)/)?.[1] ?? (caso.name ?? '').trim();
  return classe ? `${classe}:${metodo}` : metodo;
}

function linhaDeFalha(prefixo, caso, nome, falha, saida) {
  const valores = saida.match(OBTIDO_ESPERADO);
  const detalhe = valores ? `obtido ${umaLinha(valores[1])}, esperado ${umaLinha(valores[2])}` : umaLinha(falha.message ?? '');
  const descricao = caso.description ? ` (${umaLinha(caso.description)})` : '';
  return `${prefixo} ${caso.file}(${caso.line}) ${nome} - ${detalhe}${descricao}`;
}

function linhaDeErro(caso, nome, mensagem) {
  const linhas = mensagem.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
  for (const linha of linhas) {
    const m = linha.match(ERRO_COM_LINHA);
    if (m) return `ERRO  ${m[2]}(${m[3]}) ${nome} - ${umaLinha(m[1])}`;
  }
  const primeira = linhas.find((l) => !l.startsWith('THREAD ERROR')) ?? '';
  const dica = DICAS[primeira] ? ` (${DICAS[primeira]})` : '';
  return `ERRO  ${caso.file}(${caso.line}) ${nome} - ${primeira}${dica}`;
}

function formatarCaso(cabecalho, corpo = '') {
  const caso = atributos(cabecalho);
  const nome = nomeDoCaso(caso);
  const saida = desescapar(corpo.match(/<system-out>([\s\S]*?)<\/system-out>/)?.[1] ?? '');
  const tagFalha = corpo.match(new RegExp(`<failure\\b${ATRIBUTOS}\\/?>`));
  if (tagFalha) {
    const falha = atributos(tagFalha[1]);
    const mensagem = falha.message ?? '';
    if (mensagem.includes('THREAD ERROR') || caso.file === 'PROBAT_ENGINE.TLPP') return linhaDeErro(caso, nome, mensagem);
    return linhaDeFalha('FALHA', caso, nome, falha, saida);
  }
  if (/<skipped\b/.test(corpo)) return `PULOU ${caso.file}(${caso.line}) ${nome}`;
  return `ok    ${caso.file}(${caso.line}) ${nome}`;
}

/** Transforma o XML do PROBAT nas linhas do devkit e no código de saída. */
export function formatar(xml) {
  const cabecalho = xml.match(new RegExp(`<testsuites\\b${ATRIBUTOS}>`));
  if (!cabecalho) return { linhas: ['O arquivo não tem o resultado do PROBAT (<testsuites>).'], codigo: 1 };
  const total = atributos(cabecalho[1]);
  const numero = (chave) => Number.parseInt(total[chave] ?? '0', 10) || 0;
  const linhas = [...xml.matchAll(CASO)].map((m) => formatarCaso(m[1], m[2]));
  const falhou = numero('failures') > 0 || linhas.some((l) => /^(FALHA|ERRO) /.test(l));
  // Com vários fontes, cada um tem o seu <testsuite>: um fonte sem testes não pode sumir no total.
  const semTestes = numero('tests') === 0 ? [] : [...xml.matchAll(new RegExp(`<testsuite\\b${ATRIBUTOS}>`, 'g'))]
    .map((m) => atributos(m[1]))
    .filter((s) => /\.tlpp$/i.test(s.name ?? '') && (Number.parseInt(s.tests ?? '0', 10) || 0) === 0)
    .map((s) => `Nenhum teste encontrado em ${s.name}. Compile o teste com ferramentas/compila e confira o nome do fonte.`);
  linhas.push(...semTestes);
  if (numero('tests') === 0) linhas.push(NENHUM_TESTE);
  linhas.push(`Resultado: ${numero('tests')} teste(s), ${numero('ok')} ok, ${numero('failures')} falha(s), ${numero('skipped')} pulado(s)`);
  return { linhas, codigo: falhou || semTestes.length > 0 || numero('tests') === 0 ? 1 : 0 };
}

function principal(argv) {
  const arquivo = argv[2];
  if (!arquivo) {
    console.error('Uso: node testa-probat-formata.mjs <resultado.xml>');
    return 2;
  }
  let bytes;
  try {
    bytes = readFileSync(arquivo);
  } catch {
    console.error(`ERRO: Resultado do PROBAT não encontrado: ${arquivo}`);
    return 1;
  }
  const { linhas, codigo } = formatar(decodificar(bytes));
  process.stdout.write(`${linhas.join('\n')}\n`);
  return codigo;
}

function chamadoDireto() {
  try {
    return realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url));
  } catch {
    return false;
  }
}

if (chamadoDireto()) process.exitCode = principal(process.argv);
