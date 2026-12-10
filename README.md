# protheus-devkit

Ambiente Protheus completo em Docker, pronto para programar em ADVPL/TLPP e PO UI, com ferramentas para agentes de IA.

![Protheus](https://img.shields.io/badge/Protheus-12.1.2510-0b6fa4)
![Docker](https://img.shields.io/badge/Docker-Windows%20%7C%20macOS%20%7C%20Linux-2496ed)
![PO UI](https://img.shields.io/badge/PO%20UI-21-ff6a00)
![Angular](https://img.shields.io/badge/Angular-21-dd0031)

![Protheus 12.1.2510 rodando no WebApp local](docs/imagens/sigamdi.png)

O kit tem dois usos:

- **Base de trabalho:** suba o Protheus na sua máquina (Windows, macOS ou Linux) e programe em ADVPL/TLPP e PO UI.
- **Ensino:** use os templates e os exemplos comentados (`exemplos/`) para aprender cada tema.

> Este repositório se chamava `DominandoProtheus3POUI`. Os links antigos redirecionam para cá.

## Sumário

1. [O que vem no kit](#o-que-vem-no-kit)
2. [Arquitetura](#arquitetura)
3. [Início rápido](#início-rápido)
4. [Pré-requisitos](#pré-requisitos)
5. [Subir, parar e voltar ao trabalho](#subir-parar-e-voltar-ao-trabalho)
6. [Desenvolvendo com IA](#desenvolvendo-com-ia)
7. [TIDev: consultas e RPO dentro do Protheus](#tidev-consultas-e-rpo-dentro-do-protheus)
8. [Banco de dados e pgAdmin](#banco-de-dados-e-pgadmin)
9. [Telas web com PO UI](#telas-web-com-po-ui)
10. [Relatórios com Smart View](#relatórios-com-smart-view)
11. [Testes unitários com PROBAT](#testes-unitários-com-probat)
12. [Testes de interface com TIR](#testes-de-interface-com-tir)
13. [Solução de problemas](#solução-de-problemas)
14. [Estrutura do repositório](#estrutura-do-repositório)

---

## O que vem no kit

| Recurso | Endereço ou caminho | Para quê |
|---|---|---|
| Protheus WebApp | http://localhost:1234/webapp/ | Usar o Protheus no navegador (`SIGAMDI`, `SIGACFG`...) |
| REST do Protheus | http://localhost:8081/rest | APIs, PO UI e Smart View |
| Postgres | `localhost:5432` (banco `protheus`) | Banco de demonstração, empresa `99` |
| pgAdmin 4 | http://localhost:5050 | Ver o banco numa interface web |
| Smart View (opcional) | http://smartview.localhost:7017 | Relatórios, visões de dados e tabelas dinâmicas |
| Ferramentas | `ferramentas/` | Compilar, analisar código, rodar testes unitários (PROBAT) e de interface (TIR), consultar o banco e ler logs |
| TIDev | `ferramentas/TIDev.tlpp` | Consultas SQL e busca no RPO dentro do Protheus |
| Template PO UI | `templates/po-ui/` | App Angular 21 + PO UI 21 aberto pelo `FWCallApp` |
| Exemplos | `exemplos/` | Código comentado, um tema por pasta |
| Instruções para IA | `AGENTS.md`, `CLAUDE.md` | Regras e ciclo de trabalho para agentes de IA |

## Arquitetura

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/imagens/arquitetura-escuro.svg">
  <img src="docs/imagens/arquitetura-claro.svg" alt="Arquitetura: o navegador e o editor ou agente de IA ficam fora do Docker; appserver, DBAccess, Postgres, License Server, pgAdmin, Smart View, TIR e analisador de código rodam no Docker">
</picture>

- **Caminho principal:** o navegador abre o WebApp no `appserver`, que lê e grava no Postgres pelo DBAccess.
- **Ferramentas:** o editor ou agente de IA compila no `appserver`, lê o banco, roda o TIR e o analisador de código. O TIR e o analisador sobem só durante o uso.
- Todas as imagens Docker são oficiais da TOTVS (`totvsengpro`), exceto o pgAdmin e o Smart View.
- As versões das imagens de cada release ficam em `releases/<release>.env`.
- O diagrama vem de `docs/arquitetura.archify.json`, feito com o [Archify](https://github.com/tt-a1i/archify). Para mudar, edite o JSON, gere o HTML com `finalize` e exporte os SVGs claro e escuro com `export-svg.mjs`.

---

## Início rápido

1. Instale e abra o Docker.
2. Coloque `tttm120.rpo`, `sxsbra.txt` e `sx2.unq` na raiz do repositório (veja [Pré-requisitos](#pré-requisitos)).
3. Suba o ambiente:

   ```bash
   ./start.sh          # macOS/Linux
   ```
   ```powershell
   ./start.ps1         # Windows (PowerShell)
   ```

4. Abra http://localhost:1234/webapp/. Em **Programa Inicial**, escolha `SIGAMDI`. Em **Ambiente no servidor**, deixe `environment`. Clique em **OK**.

   <img src="docs/imagens/webapp-parametros.png" alt="Tela de parâmetros iniciais do WebApp" width="380">

5. Entre com o usuário `admin`.

   <img src="docs/imagens/webapp-login.png" alt="Tela de login do Protheus" width="480">

   - **Primeiro acesso:** o `admin` não tem senha, mas o botão **Entrar** não habilita com a senha vazia. Digite um espaço no campo de senha.
   - O Protheus pede uma senha nova. Grave essa senha no `.env.local`: copie `.env.local.example` para `.env.local` e preencha `PROTHEUS_PASSWORD`. Os scripts e o proxy do PO UI leem esse arquivo. O `.env.local` não vai para o git.

6. Escolha o grupo `99` (TESTE), a filial `01` (MATRIZ) e um módulo. Clique em **Entrar**.

   <img src="docs/imagens/webapp-empresa.png" alt="Tela de grupo, filial e módulo" width="320">

Pronto: o Protheus abre o módulo escolhido, como na imagem do topo.

> A porta `8080` (http://localhost:8080) também abre o WebApp, mas é a porta legada. Use a `1234` (porta multiprotocolo, a recomendada pela TOTVS).

---

## Pré-requisitos

### Arquivos do Protheus (RPO e dicionário)

Baixe os arquivos da pasta do [Google Drive](https://drive.google.com/drive/folders/1Af9_ZCXitiXX55v-8Vw8k-eB95RYh3Op?usp=sharing) e coloque na raiz do repositório:

- **12.1.2510 (padrão):** subpasta `12.1.2510`, com `tttm120.rpo`, `sxsbra.txt` e `sx2.unq`.
- **12.1.2210:** `tttm120.rpo` e `sxsbra.txt` na raiz da pasta do Drive. O `sx2.unq` dessa release está em `releases/sx2-2210.unq`: copie para a raiz como `sx2.unq`. Suba com `./start.sh 2210` ou `./start.ps1 -Release 2210`.

Os três arquivos precisam ser da mesma release. Eles também estão na Central de Downloads do Portal do Cliente TOTVS: https://suporte.totvs.com/portal/p/10098/download

### Releases e versões das imagens

Cada release tem um arquivo em `releases/` com as tags das imagens oficiais `totvsengpro`, testadas em conjunto. O padrão é a **12.1.2510**.

| Release | postgres-dev | dbaccess-postgres-dev | appserver-dev | license-dev |
|---|---|---|---|---|
| **12.1.2510** (padrão) | 12.1.2510_bra | 24.1.1.0 | 24.3.1.1 | 3.7.0 |
| 12.1.2410 | 12.1.2410_bra | 24.1.0.2 | 24.3.0.5 | 3.6.2 |
| 12.1.2310 | 12.1.2310_bra | 23.1.1.4 | 20.3.2.8 | 3.6.1 |
| 12.1.2210 | 12.1.2210_bra | 22.1.1.2 | 20.3.1.4 | 3.5.1 |

Para uma release nova, crie `releases/<release>.env` com as tags publicadas em https://hub.docker.com/u/totvsengpro.

> Para trocar de release, derrube o ambiente anterior com `docker compose down` antes de subir o novo. O `down` apaga o banco da release anterior (veja [Subir, parar e voltar ao trabalho](#subir-parar-e-voltar-ao-trabalho)).

### Docker

Instale o [Docker](https://www.docker.com/get-started). No Windows e no macOS, o Docker Desktop serve. Docker Engine, OrbStack e Colima também servem.

### Node.js (opcional)

Para PO UI e para os recursos de IA, instale o [Node.js](https://nodejs.org) LTS.

---

## Subir, parar e voltar ao trabalho

### Subir

**macOS / Linux**
```bash
./start.sh                    # release padrão (2510)
./start.sh 2210               # outra release
./start.sh --com-smartview    # com o TOTVS Smart View
```

**Windows (PowerShell)**
```powershell
./start.ps1                  # release padrão (2510)
./start.ps1 -Release 2210    # outra release
./start.ps1 -ComSmartView    # com o TOTVS Smart View
```

O script:

1. Verifica se o Docker está rodando e tenta abrir o Docker Desktop (Windows/macOS).
2. Copia `releases/<release>.env` para `.env`.
3. Gera o `dbaccess.ini` com a ferramenta `dbaccesscfg` da própria imagem.
4. Roda `docker compose up -d` (ou `docker-compose`, se só houver o legado).

A primeira subida importa o dicionário (`sxsbra.txt`) para o banco e demora. Acompanhe com:

```bash
docker compose exec appserver tail -f /opt/totvs/appserver/console.log
```

O DBAccess mostra `No DBAccess Licenses on License Server` e opera em `TOP_NO_LICENSE`. Isso é normal com o License Server de desenvolvimento e não impede o login.

### Parar e voltar

1. Pare: `docker compose stop`. Os containers e o banco ficam guardados.
2. Volte: `docker compose start`.
3. Para reiniciar só o Protheus: `docker compose restart appserver`.

> **Não use `docker compose down`.** O Postgres não tem volume. O `down` apaga o container e, com ele, o banco: cadastros, mudanças no dicionário, a senha do `admin` e o banco do Smart View.

Para voltar de propósito ao banco de demonstração do zero:

1. Rode `docker compose down` e depois `./start.sh` (Windows: `./start.ps1`).
2. Crie de novo a senha do `admin` no primeiro acesso e grave a senha nova no `.env.local`.
3. Se usar o Smart View, refaça a configuração ([Relatórios com Smart View](#relatórios-com-smart-view)).

### Mac com Apple Silicon (M1/M2/M3/M4)

As imagens da TOTVS existem só para `linux/amd64`. O compose já declara `platform: linux/amd64`, então o Docker usa emulação, e tudo fica mais lento.

**Desligue o Rosetta antes de subir o ambiente.** Com o Rosetta, os binários da TOTVS recebem `EINTR` (`Interrupted system call`) em sockets e semáforos, e o login no WebApp cai com `Communication error`.

1. Abra **Docker Desktop > Settings > General**.
2. Desmarque **"Use Rosetta for x86_64/amd64 emulation on Apple Silicon"**.
3. Reserve pelo menos 8 GB de memória para o Docker.

O Docker passa a usar o QEMU: fica mais lento, mas funciona.

---

## Desenvolvendo com IA

O repositório já vem preparado para agentes de IA (Claude Code, GitHub Copilot, Cursor, Codex e outros). Eles usam as [skills oficiais de ADVPL/TLPP da TOTVS](https://github.com/totvs/engpro-advpl-tlpp-skills) e compilam no seu Docker sozinhos: escrevem o fonte, compilam, leem o erro e corrigem.

1. Com o ambiente no ar, instale os recursos de IA (uma vez, ou quando mudar a versão em `ferramentas/ia.env`):

   ```bash
   ferramentas/prepara-ia.sh                     # macOS/Linux
   ```
   ```powershell
   ferramentas/prepara-ia.ps1                    # Windows
   ```

   Isso instala as skills oficiais em `.claude/skills/` e `.agents/skills/`, as regras de código da TOTVS em `.agents/totvs/AGENTS.md` e o compilador `advpls`. Para incluir também as skills genéricas "superpowers" da TOTVS, use `--com-superpowers` (`-ComSuperpowers`).

2. Abra o agente na raiz do repositório. Ele lê o `AGENTS.md` (ou o `CLAUDE.md`, no Claude Code) e já sabe como trabalhar aqui.

3. Confira se o `.env.local` tem a senha do `admin` (veja [Início rápido](#início-rápido), passo 5).

### Ferramentas

No Windows, troque `.sh` por `.ps1` e use as opções em estilo PowerShell (`-SemReinicio`, `-Linhas`, `-Erros`).

| Comando | O que faz |
|---|---|
| `ferramentas/analisa.sh <fonte\|pasta>...` | Analisa os fontes com o [analisador oficial da TOTVS](https://hub.docker.com/r/totvsengpro/advpl-tlpp-code-analyzer) (regras SonarQube). Sai com erro se houver apontamento `ERROR`. Não precisa do ambiente no ar. |
| `ferramentas/compila.sh <fonte>...` | Converte para CP1252, se preciso, e compila no appserver do Docker. Sai com erro se a compilação falhar. |
| `ferramentas/sql.sh "<SELECT>"` | Consulta o banco em modo somente leitura. Dicionário sem sufixo: `sx2`, `sx3`, `six`... |
| `ferramentas/logs.sh [--erros] [--linhas N]` | Mostra o `console.log` do appserver |
| `ferramentas/testa-probat.sh [<teste.tlpp>...]` | Roda os testes unitários [PROBAT](#testes-unitários-com-probat) (TLPP) compilados no RPO. Sai com erro se algum falhar ou se nenhum for encontrado. |
| `ferramentas/testa-tir.sh <teste.py>` | Roda um teste de interface [TIR](https://github.com/totvs/tir) contra o WebApp local |

**Analisar** (cada linha: `fonte(linha) SEVERIDADE REGRA mensagem`):

```text
$ ferramentas/analisa.sh ferramentas/testes/fontes/aviso.prw
Analisando 1 fonte(s)...
ferramentas/testes/fontes/aviso.prw(6) WARN CA1004 Uso não permitido de chamada de API de Console. [cMsg]
Resumo: 1 fonte(s) analisado(s); 1 WARN.
OK: nenhum apontamento ERROR.
```

**Compilar** (depois de um sucesso, o script reinicia o appserver):

```text
$ ferramentas/compila.sh exemplos/smartview-provedor/custom.devkit.smartview.clientes.tlpp
[SUCCESS] Source .../custom.devkit.smartview.clientes.tlpp compiled successfully.
OK: 1 fonte(s) compilado(s) no ambiente environment.
Reiniciando o appserver para religar REST e WebApp...
Appserver pronto (REST respondendo) em 63s.
```

**Consultar o banco e o dicionário:**

```text
$ ferramentas/sql.sh "select x2_chave, x2_nome from sx2 where x2_chave in ('SA1','SC5','SE1') and d_e_l_e_t_ = ' ' order by 1"
 x2_chave |            x2_nome
----------+--------------------------------
 SA1      | Clientes
 SC5      | Pedidos de Venda
 SE1      | Contas a Receber
(3 rows)
```

- **Analisador:** baixa a imagem (cerca de 470 MB) no primeiro uso e leva de 10 s a 1 min por chamada. A explicação de cada regra está em https://sonar-rules.engpro.totvs.com.br. Em CI, a mesma imagem roda direto: `docker run --rm -v <pasta dos fontes>:/tmp totvsengpro/advpl-tlpp-code-analyzer:<tag>`.
- **Compilação:** toda compilação com sucesso derruba o REST e o login do WebApp. É um comportamento do appserver em ambiente de teste ([TDN](https://tdn.totvs.com/x/TIp-Hw)). Por isso o `compila` reinicia o appserver no final. Para vários fontes, passe todos de uma vez, ou use `--sem-reinicio` em todas as chamadas menos na última.
- **MCP do PO UI:** `.mcp.json` (Claude Code) e `.vscode/mcp.json` (Copilot) já configuram o servidor oficial com a documentação do PO UI.
- **Plugins da comunidade** (opcionais, sem licença aberta, não vêm no repositório): [advpl-specialist](https://github.com/thalysjuvenal/advpl-specialist), [dataagile-agent-kit](https://github.com/tbc-servicos/dataagile-agent-kit), [tds-mcp](https://github.com/Guipegoraro/tds-mcp).
- **Conferir tudo de uma vez** (ambiente no ar): `ferramentas/testes/verifica-ia.sh`. Com `PWSH=<caminho do pwsh>`, ele testa também os scripts `.ps1`.

---

## TIDev: consultas e RPO dentro do Protheus

O TIDev (`ferramentas/TIDev.tlpp`) é uma ferramenta de desenvolvimento que roda dentro do Protheus. Ele executa consultas SQL, abre tabelas, procura funções no RPO e tem outras abas de apoio.

![TIDev com uma consulta na tabela SN0](docs/imagens/tidev.png)

1. Compile: `ferramentas/compila.sh ferramentas/TIDev.tlpp`.
2. Abra http://localhost:1234/webapp/. Em **Programa Inicial**, digite `U_TIDEV` e clique em **OK**.
3. Escolha a empresa (ex.: 99/01) e clique em **Ok**.
4. Na aba **Query**, escreva a consulta, clique fora do editor e clique em **Executar**.

- **Sem login:** o TIDev não pede usuário nem senha e executa qualquer SQL, inclusive alterações. Use só no ambiente local, nunca em produção.
- **Atalho `Alt+S`:** não funciona no WebApp da 2510, porque o ponto de entrada `CALLCHGXNU` não roda nesse login.
- **`Duplicated function` ao compilar:** você compilou a versão `.prw` antes. Remova o `TIDEV.PRW` do RPO primeiro (no VS Code, com o TDS: "Excluir arquivo/recurso do RPO").

---

## Banco de dados e pgAdmin

![pgAdmin com os bancos protheus e smartview](docs/imagens/pgadmin.jpg)

1. Abra http://localhost:5050.
2. Entre com o e-mail `user@example.com` e a senha `SuperSecretPassword`.
3. Em **Servers**, abra `postgres-db`. Na senha do usuário `postgres`, digite `postgres`.

| Banco | Conteúdo |
|---|---|
| `protheus` | Tabelas do Protheus (empresa `99`, ex.: `SA1990`) e o dicionário |
| `smartview` | Dados do Smart View (existe só com `--com-smartview`) |

- As configurações do servidor ficam em `config/pgadmin-servers.json`.
- **Mudança de dados ou de dicionário:** faça pelo Protheus (SIGACFG) ou por código, não por SQL direto. Os agentes de IA só leem o banco, pelo `ferramentas/sql`.

---

## Telas web com PO UI

O template `templates/po-ui` é um app **Angular 21 + PO UI 21 + `@totvs/protheus-lib-core` 21.1.4**, aberto no Protheus pelo `FWCallApp`. O PO UI 22 ainda não serve: o `protheus-lib-core` não tem versão 22. Use Node.js LTS.

![App do template PO UI listando as filiais pelo REST do Protheus](docs/imagens/po-ui-filiais.png)

1. Crie o projeto (nome do app em minúsculas e a User Function que vai abri-lo):

   ```bash
   templates/cria-projeto.sh --nome pedidos-web --funcao PEDWEB --instalar     # macOS/Linux
   ```
   ```powershell
   templates/cria-projeto.ps1 -Nome pedidos-web -Funcao PEDWEB -Instalar        # Windows
   ```

   O projeto vai para `projetos/pedidos-web`, com git próprio, o app `pedidos-web` e o fonte `protheus/pedweb.tlpp` (`U_PEDWEB`). Cada projeto precisa de nome de app e de função únicos: nomes repetidos se sobrescrevem no RPO.

2. Desenvolva fora do Protheus: `npm start` abre http://localhost:4200. O proxy leva `/api` para o REST do Docker com o login do `.env.local` (a imagem acima).

3. Publique no Protheus: `npm run publica` faz o build, gera `dist/<app>.app` (pasta do app em minúsculas, como exige o `FWCallApp`) e compila o pacote e o fonte TLPP no appserver do Docker. `npm run publica -- --sem-compilar` só gera o pacote.

4. Abra no Protheus: o `FWCallApp` precisa de uma sessão logada, então a User Function (`U_PEDWEB`) deve ser chamada por um item de menu. Rodar a função direto como programa inicial do WebApp não funciona. Para cadastrar o item (uma vez por função), no SIGACFG:
   1. **Ambiente > Cadastros > Menus**. Desmarque "Todos os menus" e marque só o menu do módulo com duplo clique (ex.: Ativo Fixo). Clique em **Ok**.
   2. À esquerda, selecione a raiz (ex.: SIGAATF) e clique em **Adicionar >>** (responda **Sim para todos**). Isso copia o menu atual para a direita.
   3. À direita, selecione o grupo de destino (ex.: &Miscelanea) e clique em **Novo Item**: descrição, **Programa** `U_PEDWEB`, **Tipo** "Função Protheus" e **Módulo** do menu. Clique em **OK**.
   4. Clique em **Gerar** com o mesmo nome do menu (ex.: `SIGAATF`) e confirme a substituição. O Protheus guarda o menu anterior como `#BKP_<menu>#<data>`.
   5. Entre de novo no módulo e abra o item (ex.: Miscelânea > seu item).

Testes: `npm test` (componentes) e `npm run test:publica` (empacotamento).

---

## Relatórios com Smart View

O TOTVS Smart View (relatórios, visões de dados e tabelas dinâmicas) é opcional. Ele roda numa imagem da comunidade (`juliansantosinfo/totvs_smartview`), porque a TOTVS não publica imagem oficial.

![Tela inicial do Smart View](docs/imagens/smartview-inicio.jpg)

1. Suba o ambiente com `./start.sh --com-smartview` (Windows: `./start.ps1 -ComSmartView`). A opção fica no `.env`, então `docker compose stop` e `start` incluem o Smart View. O banco `smartview` é criado no Postgres da stack.
2. Abra http://localhost:7019 e clique em **Vamos lá?**. Na primeira vez, o agente baixa o servidor do Smart View da TOTVS (precisa de internet).
   1. **Armazenamento de Dados:** escolha **PostgreSQL** > **Configurar**: Host `postgres-db`, Database `smartview`, User Id `postgres`, Password `postgres`. Clique em **Testar conexão** e **Avançar**. Não use o SQLite: ele não roda nesta imagem.
   2. **Configurações da Integração:** Nome do provedor `Protheus devkit`; Endereço de descoberta `http://appserver:8081/rest/.well-known/treports/security`.
   3. Clique em **Conectar ao ERP**. Na pergunta sobre o Servidor de Licença, clique em **Confirmar**, preencha IP `license` e Porta `5555` e clique em **Aplicar**. Clique em **Conectar ao ERP** de novo e entre com o usuário do Protheus.
   4. Clique em **Concluir**.
3. Rode `ferramentas/liga-smartview.sh` (Windows: `.ps1`). Ele espera o servidor subir, grava a URL pública no Protheus e cadastra o conector `Protheus devkit`. Pode rodar de novo sem duplicar nada.
4. Abra http://smartview.localhost:7017 e entre com o usuário e a senha do Protheus (os do `.env.local`).
5. Crie um relatório, uma visão de dados ou uma tabela dinâmica. Na escolha do objeto de negócio, procure pelo nome (ex.: "Clientes").

<img src="docs/imagens/smartview-objeto.png" alt="Seleção de objeto de negócio com o exemplo Clientes (devkit)" width="620">

- **Por que `smartview.localhost`:** o navegador e o Protheus precisam da mesma URL. No navegador, `*.localhost` é a sua máquina. No appserver, o compose aponta esse nome para a máquina hospedeira.
- **No Mac:** a tela "Fim da configuração" mostra três erros. O assistente desiste antes de o servidor subir (emulado, ele leva cerca de 1 minuto). O passo 3 resolve.
- **Dados:** o banco de demonstração está quase vazio. Visões e relatórios rodam, mas voltam sem linhas até você cadastrar dados.
- **Seu próprio objeto de negócio:** veja `exemplos/smartview-provedor/` (provedor em TLPP, com parâmetro, filtro e LGPD). É o objeto **Clientes (devkit)** da imagem acima.

---

## Testes unitários com PROBAT

O [PROBAT](https://github.com/totvs/tlpp-probat-samples) é o motor de testes nativo do tlppCore. Os testes são escritos em TLPP e testam código TLPP ou ADVPL do RPO. O `testa-probat` roda os testes num segundo appserver, dentro do container, sem derrubar o principal.

1. Escreva os testes como em [`exemplos/probat/`](exemplos/probat/).
2. Compile o código e os testes: `ferramentas/compila.sh <fontes>`.
3. Rode: `ferramentas/testa-probat.sh <teste.tlpp>...` (sem argumento, roda todos). No Windows, use o `.ps1`.

```text
ok    TEST_DKDESC.TLPP(63) TEST_DKDESC:DESCONTOSIMPLES
FALHA TEST_PEDIDO.TLPP(87) TEST_PEDIDO:ITEMVALIDO - obtido 20, esperado 21 (item valido entra no total)
Resultado: 2 teste(s), 1 ok, 1 falha(s), 0 pulado(s)
```

- **Tempo:** cerca de 30 s por execução, quase todo na busca dos testes no RPO.
- **Resultado:** o XML JUnit e a saída do appserver ficam em `ferramentas/.testa-probat/`.
- **Release:** verificado na 2510. O `includes/tlpp-probat.th` veio do `tlpp.rpo` dessa release.

---

## Testes de interface com TIR

O [TIR](https://github.com/totvs/tir) (TOTVS Interface Robot) testa telas do WebApp com scripts Python. O `testa-tir` roda a imagem oficial (`totvsengpro/tir`) na rede do Docker, com Firefox sem janela, contra o seu Protheus local. A imagem do topo deste README é uma captura feita pelo TIR.

1. Escreva o teste no padrão da skill oficial `tir-test-generator` (`<ROTINA>TESTCASE.py` e `<ROTINA>TESTSUITE.py`). Use `Setup('SIGAMDI', <data>, '99', '01')`: empresa `99`, filial `01`.
2. Rode: `ferramentas/testa-tir.sh <pasta>/<ROTINA>TESTSUITE.py` (Windows: `.ps1`).
3. Veja o resultado. O script sai com código 1 se algum teste falhar. Em `ferramentas/.testa-tir/` ficam a saída completa (`saida.txt`), o log do TIR (`log/`) e as capturas de tela (`capturas/`).

- **config.json:** o `testa-tir` grava endereço, ambiente, usuário, senha (do `.env.local`) e o tipo de tela de login. Os outros campos do seu `config.json` (`TimeOut`, `DebugLog`...) continuam valendo. Não grave senha nele.
- **Exemplo:** `ferramentas/testes/tir/DKSMOKETESTCASE.py` entra no Protheus e abre o cadastro de produtos (`MATA010`).
- **Senha vazia:** a tela de login da 2410 em diante não aceita senha vazia. Se o `admin` não tiver senha, o `testa-tir` digita um espaço, como no login manual.
- **No Mac:** a imagem só existe para `linux/amd64`, então o Firefox roda emulado. O exemplo leva cerca de 4 minutos (login e abertura do `MATA010`). No Windows e no Linux, roda na velocidade normal.

---

## Solução de problemas

| Sintoma | Causa | O que fazer |
|---|---|---|
| WebApp mostra `Invalid function call` depois de trocar de branch ou de um `git pull` | O `config/appserver.ini` é montado como arquivo único. Quando o git recria o arquivo, o container deixa de enxergá-lo. | `docker compose restart appserver` |
| No Mac, o login cai com `Communication error` | Rosetta ligado no Docker Desktop | Desligue o Rosetta ([Mac com Apple Silicon](#mac-com-apple-silicon-m1m2m3m4)) |
| Botão **Entrar** desabilitado no login | A tela de login da 2410 em diante não aceita senha vazia | Digite um espaço no campo de senha |
| DBAccess mostra `No DBAccess Licenses on License Server` | License Server de desenvolvimento | Nada: é normal e não impede o login |
| WebApp ou REST fora do ar depois de compilar | Toda compilação com sucesso derruba o REST e o login | O `compila` reinicia sozinho. Com `--sem-reinicio`, rode `docker compose restart appserver` no fim. |
| O banco voltou ao zero (sem cadastros, senha do `admin` apagada) | Alguém rodou `docker compose down` | Crie a senha de novo no primeiro acesso e grave no `.env.local` |
| `npm start` do PO UI responde 401 | O proxy não achou o `.env.local` (projeto fora da pasta do devkit ou arquivo ausente) | Crie o `.env.local` ou exporte `PROTHEUS_USER` e `PROTHEUS_PASSWORD` antes do `npm start` |
| Compilar o TIDev acusa `Duplicated function` | A versão `.prw` antiga ainda está no RPO | Remova o `TIDEV.PRW` do RPO ([TIDev](#tidev-consultas-e-rpo-dentro-do-protheus)) |
| Smart View mostra três erros em "Fim da configuração" (Mac) | O assistente desiste antes de o servidor subir | Rode `ferramentas/liga-smartview.sh` |
| A primeira subida parece parada | A importação do dicionário demora | Acompanhe o `console.log` ([Subir](#subir)) |
| Login e REST falham com `NO_DB_CONNECTION`; o log do DBAccess mostra `password authentication failed for user "postgres"` | `dbaccess.ini` com a senha cifrada estragada (o `start.ps1` antigo, no PowerShell 7, regravava o arquivo como UTF-8) | Atualize o repositório, rode o `start` de novo (com as mesmas opções) e depois `docker compose restart dbaccess-postgres appserver` |

---

## Estrutura do repositório

| Caminho | Conteúdo |
|---|---|
| `docker-compose.yml` | Serviços: license, postgres, dbaccess, appserver, pgAdmin e, opcional, Smart View. As tags vêm do `.env`. |
| `start.sh`, `start.ps1` | Geram o `.env` e o `dbaccess.ini` e sobem o ambiente |
| `releases/` | Um `.env` por release do Protheus, com as tags das imagens |
| `config/` | `appserver.ini` e `pgadmin-servers.json`, montados nos containers |
| `includes/` | Includes oficiais (`.ch` e `.th`) para compilação, os mesmos do analisador (fevereiro de 2025). Os includes TLPP (`tlpp-*.th`) vêm do `tlpp.rpo` da 2510 |
| `templates/po-ui/` | App Angular 21 + PO UI 21 + `protheus-lib-core` 21, com o fonte `protheus/dkpoui.tlpp`, que abre o app com `FWCallApp` |
| `templates/cria-projeto.*` | Cria um projeto novo a partir do template PO UI |
| `projetos/` | Projetos criados pelo `cria-projeto` (fora do git do devkit; cada projeto tem o seu git) |
| `ferramentas/` | `prepara-ia`, `analisa`, `compila`, `testa-probat`, `sql`, `logs`, `testa-tir`, `liga-smartview` (`.sh` e `.ps1`), `TIDev.tlpp` e `dbmonitor.exe` (monitor do DBAccess, Windows) |
| `exemplos/smartview-provedor/` | Objeto de negócio do Smart View em TLPP (clientes, `SA1`) |
| `exemplos/probat/` | Testes unitários com PROBAT: função ADVPL e classe TLPP, com os testes |
| `docs/` | Imagens deste README, specs e planos |
| `AGENTS.md`, `CLAUDE.md` | Instruções para agentes de IA |

Para atualizar os includes depois de trocar `ANALISADOR_TAG` em `ferramentas/ia.env`:

```bash
docker run --rm --platform linux/amd64 -u "$(id -u):$(id -g)" -v "$PWD/includes:/out" --entrypoint sh totvsengpro/advpl-tlpp-code-analyzer:<tag> -c 'cd /bin/includes_padrao && for f in *; do case "$f" in tlpp-*.th) ;; *) cp "$f" /out/ ;; esac; done'
```

O comando pula os includes TLPP (`tlpp-*.th`). Os da imagem são de fevereiro de 2025: o `tlpp-rest.th` não aceita `title` nas anotações REST, e o `tlpp-object.th` falha com 3 ou mais interfaces no `implements`. O `tlpp-probat.th`, o `tlpp-doc.th` e o `tlpp-i18n.th` nem vêm na imagem. O analisador usa os do devkit quando a imagem não tem o arquivo.

Os includes TLPP saem do `tlpp.rpo` do appserver. Para atualizá-los depois de trocar de release:

1. Monte um INI com as seções do ambiente e `[licenseclient]` de `config/appserver.ini`, mais `[general]`, `[drivers]` e `[tcp]` de `ferramentas/lib/probat.ini` (porta 1299).
2. Copie o INI para `/opt/totvs/appserver/` no container do appserver. O `-ini=` só aceita o nome do arquivo.
3. No container, rode `./appsrvlinux -console -consolelog -allowexit -ini=<arquivo> -run=tlpp.environment.getIncludesTLPP -env=environment` a partir de `/opt/totvs/appserver`. A função grava os `.th` em `<rootpath>/includes`.
4. Copie `<rootpath>/includes/tlpp-*.th` para `includes/`. Apague o INI e a pasta `includes` do container.

---

## Contribuições

Abra uma issue ou um pull request. Mantenha as contribuições no contexto do ambiente Protheus e atualize este README quando mudar o uso, a configuração ou a manutenção do ambiente.

Cada entrega traz neste README um exemplo do que ela faz:

- **Recurso com tela** (WebApp, PO UI, Smart View...): uma captura em `docs/imagens/`, com texto alternativo. Prefira uma captura que o devkit consiga refazer, como a do TIR (`oHelper.Screenshot`).
- **Ferramenta de terminal**: um exemplo da saída num bloco de texto, não uma captura. O texto pode ser copiado e buscado, e os agentes de IA conseguem lê-lo.

## Contato

Dúvidas ou ajuda para configurar o ambiente: abra uma issue neste repositório ou escreva para matheushchaves@gmail.com.
