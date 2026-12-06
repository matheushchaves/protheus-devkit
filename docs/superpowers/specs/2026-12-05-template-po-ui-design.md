# Frente 4: template PO UI no Angular 21 — design

Data: 2026-12-05 · Tamanho: projeto · Status: abordagem aprovada pelo autor ("siga")

## Intenção

O template PO UI é o ponto de partida para telas web do Protheus abertas pelo menu com `FWCallApp`. Hoje está no Angular 15 (sem suporte), tem `admin:admin` fixo no proxy e todo projeto criado nasce com o mesmo nome, o que faz projetos se sobrescreverem no RPO. O objetivo é um template moderno, compatível com a stack da TOTVS, que um dev (ou um agente) cria, roda e publica no ambiente Docker com poucos comandos, em Mac, Linux e Windows.

## Objetivos

1. Template em Angular 21 standalone + PO UI 21 + `@totvs/protheus-lib-core` 21.1.4, seguindo o contrato do `FWCallApp`.
2. Tela de demonstração que prova a integração: home com usuário, empresa e filial; tela com as filiais do usuário via `protheus-lib-core`.
3. `npm start` para desenvolver fora do Protheus, com proxy autenticado pelo `.env.local`.
4. `npm run publica`: build → empacota `.app` → compila no Docker (app + fonte TLPP).
5. `cria-projeto` em `.sh` e `.ps1`, que renomeia o app e a função.

## Não objetivos

- Exemplos didáticos de CRUD (vão para `exemplos/` depois).
- Testes TIR de interface.
- Suporte a Angular 22 / PO UI 22 (o `protheus-lib-core` ainda não tem versão 22).

## Anti-objetivos

- Credencial fixa no código ou no proxy.
- Dois projetos com o mesmo nome de app ou de função no RPO.
- Dependência de CDN ou de recurso externo no app (proibido pelo `FWCallApp`).
- Script que só funciona em um sistema operacional.

## Restrições (fatos verificados)

- `protheus-lib-core` 21.1.4: peers Angular 21, PO UI 21, `@po-ui/style` 21, `@totvs/po-theme` 21, `@totvs/common-assets` ^1.1.1, `@angular/platform-server` 21. API baseada em módulos (`ProtheusLibCoreModule`); em app standalone entra por `importProvidersFrom`. Serviços usados: `ProAppConfigService` (`insideProtheus`, `loadAppConfig`, `callAppClose`), `ProBranchService.getUserBranches`, `ProCompanyService`.
- PO UI 21 depende de `zone.js` (~0.15): o app não pode ser zoneless.
- Contrato do `FWCallApp` (TDN "FwCallApp - Abrindo aplicativos Web no Protheus"):
  - página principal `index.html` com `<base href="/">`;
  - sem CDN ou recurso externo (só o REST);
  - todos os arquivos numa pasta com o nome do app, **em minúsculas**, compactada em zip e renomeada para `<nome>.app`;
  - `<nome>.app` compilado como **resource** no RPO;
  - `assets/data/appconfig.json` com `"api_baseUrl": "/"` (o `FWCallApp` troca pelo endereço do REST);
  - com rotas, deve existir a rota `index.html` apontando para o componente principal;
  - `App_Environment` na seção `[General]` (já configurado);
  - o WebApp deve ser acessado pela porta multiprotocolo: http://localhost:1234/webapp/.
- O `FWCallApp` grava o token em `sessionStorage['ERPTOKEN']`; o interceptor do `protheus-lib-core` anexa token, URL do REST e empresa/filial.
- REST local: http://localhost:8081/rest, `SECURITY=1` (exige login). Senha do `admin` no `.env.local`.
- Base de desenvolvimento (empresa 99) sem dados de negócio: SA1 e afins vazias; há 1 empresa.

## Abordagens consideradas

| Caminho | A favor | Contra |
|---|---|---|
| **A. Recriar com `ng new` no Angular 21 e trazer o que vale do atual** (escolhido) | Estrutura moderna (standalone), sem dívida | Reescreve o template |
| B. `ng update` de 15 até 21 | Mantém o histórico | Seis migrações seguidas; continua baseado em módulos |

## Decisões

### Estrutura do template (`templates/po-ui/`)
O projeto Angular fica na raiz de `templates/po-ui/` (sem a pasta `my-po-project`):
- `package.json`, `angular.json`, `src/`, `public/assets/data/appconfig.json`
- `proxy.conf.js`: `/rest` → `http://localhost:8081`, com `Authorization: Basic` montado de `PROTHEUS_USER`/`PROTHEUS_PASSWORD` (variável de ambiente ou `.env.local` do devkit, procurado subindo as pastas).
- `scripts/publica.mjs` + teste `scripts/publica.test.mjs` (`node --test`).
- `protheus/dkpoui.tlpp`: `User Function DKPOUI()` que chama `FWCallApp("devkit-po-ui")`, com ProtheusDOC e `totvs.ch`.
- Nome padrão do app: `devkit-po-ui`; função padrão: `DKPOUI`.

### App
- Rotas: `''` e `index.html` → home; `filiais` → lista de filiais do usuário (`po-table`).
- Home: nome do app, se está dentro do Protheus, empresa e filial atuais.
- Menu PO UI: Home, Filiais, Sair (`callAppClose` dentro do Protheus).
- Fora do Protheus (`npm start`): grava `ERPAPPCONFIG` com `api_baseUrl` apontando para o proxy `/rest`.

### `npm run publica` (`scripts/publica.mjs`, Node, multiplataforma)
1. `ng build` de produção.
2. Valida a saída: `index.html` com `<base href="/">` e `assets/data/appconfig.json`.
3. Gera `<nome>.app`: zip com a pasta `<nome>/` (minúsculas) contendo a saída do build. Biblioteca de zip em JavaScript (devDependency), sem depender de `zip` ou `Compress-Archive`.
4. Encontra o devkit (`DEVKIT_RAIZ` ou subindo as pastas até achar `ferramentas/compila.sh`) e compila `<nome>.app` + `protheus/*.tlpp` numa chamada só (um reinício). No Windows chama `compila.ps1`.
5. Mostra como abrir: http://localhost:1234/webapp/, programa inicial `U_<FUNCAO>`, ambiente `environment`.
- `--sem-compilar`: só gera o `.app`.

### `compila` (ajuste)
Converter encoding só em extensões de fonte (`.prw .prx .prg .tlpp .ch .th .aph .apw .ahu`); recursos (`.app`, imagens) passam intactos.

### `templates/cria-projeto` (`.sh` e `.ps1`)
- Pergunta (ou recebe por opção) o nome do app (`^[a-z][a-z0-9-]{2,29}$`) e o nome da função (`^[A-Z][A-Z0-9]{2,7}$`, vira `U_<FUNCAO>`).
- Copia o template local (sem `node_modules`, `dist`, `*.app`) para `projetos/<nome>/` na raiz do devkit (ignorado pelo git), troca `devkit-po-ui` e `DKPOUI` pelos nomes novos (arquivos e conteúdo), inicia um git próprio com o primeiro commit e, com `--instalar`, roda `npm install`.
- Substitui a versão antiga, que baixava do GitHub por sparse-checkout.

### Documentação
- README e `AGENTS.md`: acesso ao WebApp pela porta multiprotocolo; fluxo PO UI (`cria-projeto` → `npm start` → `npm run publica` → abrir `U_<FUNCAO>`).
- `.gitignore`: `/projetos/`.

## Verificação (aceite)

1. `node --test scripts/publica.test.mjs`: zip com pasta em minúsculas, `index.html` na pasta, falha sem `<base href="/">` ou sem `appconfig.json`.
2. Testes unitários do Angular passam (`ng test`, executor padrão do CLI 21).
3. `compila` de um `.app` não altera o arquivo (caso novo em `verifica-ia.sh`).
4. `cria-projeto` (não interativo) gera `projetos/<nome>` com nomes trocados; `npm install` e `npm run publica` terminam sem erro.
5. No WebApp (porta 1234), programa inicial `U_<FUNCAO>`: o app abre, a home mostra a empresa e a tela de filiais lista ao menos uma filial vinda do REST.
6. `npm start`: a tela de filiais carrega pelo proxy autenticado.
7. Os `.ps1` (cria-projeto) passam no PowerShell 7; Windows real fica como pendência.

## Escolhas do Claude (revisão como implementador)

- Demonstração com filiais em vez da SA1, porque a base 99 não tem clientes.
- Projetos criados em `projetos/` na raiz do devkit (ignorado), e não mais em `templates/projects/`: fica mais fácil de achar, e o `publica` encontra o devkit subindo as pastas.
- Fonte do Protheus em TLPP (`.tlpp`), como recomendam as regras oficiais para código novo.
- Sem a opção de vincular remoto no `cria-projeto`: o script mostra o comando `git remote add` no final.

## O que fica para quem implementar

- Se o `advpls` aceita `.app` como recurso no `program=` (esperado; senão, investigar a opção de recurso do TDS-LS).
- Formato exato de `api_baseUrl` fora do Protheus para o interceptor montar `/rest/api/...`.
- Executor de testes padrão do Angular CLI 21 (Vitest ou Karma).
