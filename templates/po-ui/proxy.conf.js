// Proxy do `npm start`: leva /api para o REST do Protheus no Docker do devkit.
// O login vem de PROTHEUS_USER/PROTHEUS_PASSWORD (variável de ambiente) ou do .env.local do devkit.
const { existsSync, readFileSync } = require('node:fs');
const { dirname, join } = require('node:path');

function lerEnvLocal() {
  let pasta = __dirname;
  while (true) {
    const arquivo = join(pasta, '.env.local');
    if (existsSync(join(pasta, 'ferramentas', 'compila.sh')) && existsSync(arquivo)) {
      return Object.fromEntries(
        readFileSync(arquivo, 'utf8')
          .split(/\r?\n/)
          .filter((linha) => linha.includes('='))
          .map((linha) => [linha.slice(0, linha.indexOf('=')), linha.slice(linha.indexOf('=') + 1)]),
      );
    }
    const acima = dirname(pasta);
    if (acima === pasta) {
      return {};
    }
    pasta = acima;
  }
}

const envLocal = lerEnvLocal();
const usuario = process.env.PROTHEUS_USER || envLocal.PROTHEUS_USER || 'admin';
const senha = process.env.PROTHEUS_PASSWORD || envLocal.PROTHEUS_PASSWORD || '';
if (!senha) {
  console.warn('AVISO: PROTHEUS_PASSWORD não definida (.env.local do devkit). O REST vai responder 401.');
}

module.exports = {
  '/api': {
    target: process.env.PROTHEUS_REST_URL || 'http://localhost:8081/rest',
    secure: false,
    changeOrigin: true,
    headers: { Authorization: `Basic ${Buffer.from(`${usuario}:${senha}`).toString('base64')}` },
  },
};
