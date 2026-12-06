// Publica o app no Protheus do devkit: build de produção → pacote .app → compilação (FWCallApp).
//
// Uso: npm run publica                 (build, empacota e compila no Docker do devkit)
//      npm run publica -- --sem-compilar   (só gera dist/<app>.app)
//
// Regras do FWCallApp (TDN): index.html com <base href="/">, assets/data/appconfig.json,
// arquivos numa pasta com o nome do app em minúsculas, zip renomeado para .app,
// compilado como recurso no RPO.
import { existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join, relative, resolve, sep } from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { zipSync } from 'fflate';

export const PADRAO_NOME_APP = /^[a-z][a-z0-9-]{2,29}$/;

/** Confere se o build segue o contrato do FWCallApp. Lança erro com a explicação. */
export function validarBuild(pastaBuild) {
  const index = join(pastaBuild, 'index.html');
  if (!existsSync(index)) {
    throw new Error(`Build sem index.html em ${pastaBuild}.`);
  }
  if (!/<base\s+href=["']\/["']\s*\/?>/i.test(readFileSync(index, 'utf8'))) {
    throw new Error('O index.html precisa ter <base href="/"> (exigência do FWCallApp).');
  }
  if (!existsSync(join(pastaBuild, 'assets', 'data', 'appconfig.json'))) {
    throw new Error('Falta assets/data/appconfig.json no build (exigência do FWCallApp). O arquivo fica em public/assets/data/.');
  }
}

function listarArquivos(pasta) {
  return readdirSync(pasta).flatMap((nome) => {
    const caminho = join(pasta, nome);
    return statSync(caminho).isDirectory() ? listarArquivos(caminho) : [caminho];
  });
}

/** Gera o .app: zip com todos os arquivos do build dentro da pasta <nomeApp>/. */
export function empacotar({ pastaBuild, nomeApp, destino }) {
  if (!PADRAO_NOME_APP.test(nomeApp)) {
    throw new Error(`Nome do app inválido: "${nomeApp}". Use minúsculas, números e hífen (3 a 30 caracteres, começando por letra).`);
  }
  const entradas = {};
  for (const arquivo of listarArquivos(pastaBuild)) {
    const relativo = relative(pastaBuild, arquivo).split(sep).join('/');
    entradas[`${nomeApp}/${relativo}`] = readFileSync(arquivo);
  }
  mkdirSync(dirname(destino), { recursive: true });
  writeFileSync(destino, zipSync(entradas, { level: 9 }));
  return destino;
}

/** Raiz do devkit: DEVKIT_RAIZ ou a primeira pasta acima que tenha ferramentas/compila.sh. */
export function encontrarDevkit(inicio, ambiente = process.env) {
  if (ambiente.DEVKIT_RAIZ) {
    return ambiente.DEVKIT_RAIZ;
  }
  let pasta = resolve(inicio);
  while (true) {
    if (existsSync(join(pasta, 'ferramentas', 'compila.sh'))) {
      return pasta;
    }
    const acima = dirname(pasta);
    if (acima === pasta) {
      return null;
    }
    pasta = acima;
  }
}

function funcaoDoProjeto(fontes) {
  for (const fonte of fontes) {
    const achou = /User\s+Function\s+(\w+)/i.exec(readFileSync(fonte, 'latin1'));
    if (achou) {
      return achou[1];
    }
  }
  return null;
}

function compilar(devkit, arquivos) {
  if (process.platform === 'win32') {
    const script = join(devkit, 'ferramentas', 'compila.ps1');
    return spawnSync('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', script, ...arquivos], { stdio: 'inherit' });
  }
  return spawnSync(join(devkit, 'ferramentas', 'compila.sh'), arquivos, { stdio: 'inherit' });
}

function main(argumentos) {
  const semCompilar = argumentos.includes('--sem-compilar');
  const raizProjeto = resolve(dirname(fileURLToPath(import.meta.url)), '..');
  const nomeApp = JSON.parse(readFileSync(join(raizProjeto, 'package.json'), 'utf8')).name;

  console.log(`Gerando o build de produção de ${nomeApp}...`);
  const build = spawnSync('npx', ['ng', 'build', '--configuration', 'production'], {
    cwd: raizProjeto,
    stdio: 'inherit',
    shell: process.platform === 'win32',
  });
  if (build.status !== 0) {
    console.error('ERRO: o build falhou.');
    return 1;
  }

  const pastaBuild = join(raizProjeto, 'dist', nomeApp, 'browser');
  validarBuild(pastaBuild);
  const pacote = empacotar({ pastaBuild, nomeApp, destino: join(raizProjeto, 'dist', `${nomeApp}.app`) });
  console.log(`Pacote gerado: ${pacote}`);
  if (semCompilar) {
    return 0;
  }

  const devkit = encontrarDevkit(raizProjeto);
  if (!devkit) {
    console.error('ERRO: devkit não encontrado (procurei ferramentas/compila.sh nas pastas acima). Defina DEVKIT_RAIZ ou use --sem-compilar.');
    return 1;
  }
  const pastaProtheus = join(raizProjeto, 'protheus');
  const fontes = existsSync(pastaProtheus)
    ? readdirSync(pastaProtheus).filter((nome) => /\.(tlpp|prw)$/i.test(nome)).map((nome) => join(pastaProtheus, nome))
    : [];
  const resultado = compilar(devkit, [pacote, ...fontes]);
  if (resultado.status !== 0) {
    console.error('ERRO: a compilação falhou.');
    return 1;
  }

  const funcao = funcaoDoProjeto(fontes);
  console.log('');
  console.log('Pronto. Para abrir o app:');
  console.log('  1. Acesse http://localhost:1234/webapp/');
  console.log(`  2. Programa inicial: ${funcao ? `U_${funcao}` : '<sua User Function com FWCallApp>'}, ambiente: environment`);
  return 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    process.exitCode = main(process.argv.slice(2));
  } catch (erro) {
    console.error(`ERRO: ${erro.message}`);
    process.exitCode = 1;
  }
}
