// Testes do empacotamento do app para o FWCallApp. Rode com: npm run test:publica
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, writeFileSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { unzipSync } from 'fflate';
import { validarBuild, empacotar, encontrarDevkit } from './publica.mjs';

function criarBuild({ comBase = true, comAppConfig = true } = {}) {
  const pasta = mkdtempSync(join(tmpdir(), 'publica-build-'));
  const base = comBase ? '<base href="/">' : '';
  writeFileSync(join(pasta, 'index.html'), `<!doctype html><html><head>${base}</head><body></body></html>`);
  writeFileSync(join(pasta, 'main.js'), 'console.log("app")');
  if (comAppConfig) {
    mkdirSync(join(pasta, 'assets', 'data'), { recursive: true });
    writeFileSync(join(pasta, 'assets', 'data', 'appconfig.json'), '{"api_baseUrl": "/"}');
  }
  return pasta;
}

test('empacotar põe tudo dentro de uma pasta com o nome do app', () => {
  const pastaBuild = criarBuild();
  const destino = join(mkdtempSync(join(tmpdir(), 'publica-saida-')), 'meu-app.app');

  empacotar({ pastaBuild, nomeApp: 'meu-app', destino });

  const entradas = Object.keys(unzipSync(readFileSync(destino)));
  assert.ok(entradas.length > 0);
  assert.ok(entradas.every((nome) => nome.startsWith('meu-app/')), `entradas fora da pasta: ${entradas}`);
  assert.ok(entradas.includes('meu-app/index.html'));
  assert.ok(entradas.includes('meu-app/assets/data/appconfig.json'));
});

test('empacotar recusa nome de app fora do padrão (minúsculas, números e hífen)', () => {
  const pastaBuild = criarBuild();
  const destino = join(mkdtempSync(join(tmpdir(), 'publica-saida-')), 'x.app');
  assert.throws(() => empacotar({ pastaBuild, nomeApp: 'Meu-App', destino }), /nome do app/i);
  assert.throws(() => empacotar({ pastaBuild, nomeApp: 'meu app', destino }), /nome do app/i);
});

test('validarBuild aceita um build no padrão do FWCallApp', () => {
  assert.doesNotThrow(() => validarBuild(criarBuild()));
});

test('validarBuild falha sem <base href="/">', () => {
  assert.throws(() => validarBuild(criarBuild({ comBase: false })), /base href/);
});

test('validarBuild falha sem assets/data/appconfig.json', () => {
  assert.throws(() => validarBuild(criarBuild({ comAppConfig: false })), /appconfig\.json/);
});

test('encontrarDevkit sobe as pastas até achar ferramentas/compila.sh', () => {
  const raiz = mkdtempSync(join(tmpdir(), 'publica-devkit-'));
  mkdirSync(join(raiz, 'ferramentas'));
  writeFileSync(join(raiz, 'ferramentas', 'compila.sh'), '#!/bin/sh\n');
  const projeto = join(raiz, 'projetos', 'meu-app');
  mkdirSync(projeto, { recursive: true });

  assert.equal(encontrarDevkit(projeto, {}), raiz);
  assert.equal(encontrarDevkit(mkdtempSync(join(tmpdir(), 'publica-sem-devkit-')), {}), null);
  assert.equal(encontrarDevkit(projeto, { DEVKIT_RAIZ: '/outro/lugar' }), '/outro/lugar');
});
