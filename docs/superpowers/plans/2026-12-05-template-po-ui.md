# Frente 4: template PO UI no Angular 21 — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Template PO UI moderno (Angular 21) que se cria, roda e publica no Docker com `cria-projeto`, `npm start` e `npm run publica`.

**Architecture:** Projeto Angular standalone na raiz de `templates/po-ui/`; empacotamento e publicação em Node (`scripts/publica.mjs`), compilação pelo `ferramentas/compila` do devkit; `cria-projeto` gêmeo `.sh`/`.ps1` copia o template local e troca nomes.

**Tech Stack:** Angular 21, PO UI 21, `@totvs/protheus-lib-core` 21.1.4, zone.js 0.15, Node (`node --test`), fflate (zip), TLPP.

**Spec:** `docs/superpowers/specs/2026-12-05-template-po-ui-design.md`

## Global Constraints

- App padrão `devkit-po-ui`, função padrão `DKPOUI`; nome de app `^[a-z][a-z0-9-]{2,29}$`, função `^[A-Z][A-Z0-9]{2,7}$`.
- `<base href="/">`, `assets/data/appconfig.json` com `"api_baseUrl": "/"`, rota `index.html`, zip com pasta em minúsculas, extensão `.app`.
- Nenhuma credencial no código; proxy lê `.env.local`/variáveis.
- Projetos criados em `projetos/` (ignorado pelo git).

## Review Focus

1. Nome do app com maiúsculas ou espaço no `cria-projeto` → recusado com mensagem.
2. `publica` rodado fora do devkit (sem `ferramentas/compila`) → erro claro, `.app` gerado mesmo assim.
3. `.app` passado ao `compila` não é "convertido para CP1252".
4. Build sem `<base href="/">` (alguém mudou o `index.html`) → `publica` falha antes de compilar.
5. `npm start` sem `.env.local` → proxy avisa que vai sem autenticação.

---

### Task 1: `compila` só converte fontes
- [x] Caso em `verifica-ia.sh`: compilar um `.app` (zip pequeno) não muda o arquivo (`cksum` igual) e não imprime "Convertido". FAIL → ajustar `.sh`/`.ps1` → PASS.

### Task 2: núcleo do `publica` (Node, TDD)
- [x] `scripts/publica.test.mjs` (`node --test`): `empacotar({ pastaBuild, nomeApp, destino })` gera zip cujas entradas começam com `<nomeApp>/` e contêm `<nomeApp>/index.html`; `validarBuild(pastaBuild)` falha sem `<base href="/">` e sem `assets/data/appconfig.json`. FAIL → implementar `scripts/publica.mjs` → PASS.

### Task 3: projeto Angular 21
- [x] `ng new` (standalone, roteamento, CSS, sem SSR, com zone.js) em `templates/po-ui/`, instalar PO UI 21, po-theme 21, protheus-lib-core 21.1.4 e peers; `appconfig.json`, `proxy.conf.js`, rotas, home, filiais, menu; `protheus/dkpoui.tlpp`.
- [x] `ng test` e `ng build` passam.

### Task 4: `npm run publica` de ponta a ponta
- [x] `npm run publica` compila `devkit-po-ui.app` + `dkpoui.tlpp` (recurso e fonte compilados, appserver de volta).
- [x] Abrir `U_DKPOUI` pelo menu do Protheus: item cadastrado no SIGAATF (Miscelânea > App PO UI (devkit)); o app abre com `FWCallApp`, mostra empresa 99 - TESTE / filial 01 - MATRIZ e a tela de filiais lista a 01 MATRIZ pelo REST com o token da sessão. Como programa inicial não funciona (sem sessão).
- [x] `npm start`: tela de filiais carrega pelo proxy (01 MATRIZ).

### Task 5: `cria-projeto`
- [x] Teste não interativo (`--nome`, `--funcao`, `--destino`): nomes trocados em `package.json`, `angular.json`, `protheus/<funcao>.tlpp` e `FWCallApp`; nomes inválidos recusados. `.sh` e `.ps1` (pwsh 7).

### Task 6: documentação e entrega
- [x] README, `AGENTS.md`, `.gitignore`; commit, push, PR.
