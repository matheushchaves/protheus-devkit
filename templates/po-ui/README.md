# devkit-po-ui

App PO UI aberto no Protheus pelo `FWCallApp`. Criado a partir do template do [protheus-devkit](https://github.com/matheushchaves/protheus-devkit).

Stack: Angular 21 + PO UI 21 + `@totvs/protheus-lib-core` 21.1.4 (não suba para o PO UI 22: a lib do Protheus ainda não tem versão 22).

| Comando | O que faz |
|---|---|
| `npm start` | Abre http://localhost:4200. O proxy leva `/api` para o REST do Docker do devkit, com o login do `.env.local` do devkit. |
| `npm test` | Testes dos componentes (Vitest). |
| `npm run test:publica` | Testes do empacotamento para o `FWCallApp`. |
| `npm run publica` | Build, gera `dist/devkit-po-ui.app` e compila o pacote e `protheus/*.tlpp` no appserver do devkit. |

No Protheus, chame `U_DKPOUI` por um item de menu: o `FWCallApp` precisa de uma sessão logada.

Regras do `FWCallApp` que este projeto já cumpre: `index.html` com `<base href="/">`, `public/assets/data/appconfig.json`, rota `index.html`, nada de CDN, pacote `.app` com a pasta do app em minúsculas.
