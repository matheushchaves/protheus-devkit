# protheus-devkit

Kit de desenvolvimento Protheus com dois usos:

- **Base de trabalho:** suba um ambiente Protheus completo em Docker (Windows, macOS e Linux) e programe em ADVPL/TLPP e PO UI.
- **Ensino:** use os templates e os exemplos comentados (`exemplos/`) para aprender cada tema.

> Este repositório se chamava `DominandoProtheus3POUI`. Os links antigos redirecionam para cá.

## Pré-requisitos

### Baixando os arquivos do Protheus (RPO e dicionário)

Baixe os arquivos da pasta do [Google Drive](https://drive.google.com/drive/folders/1Af9_ZCXitiXX55v-8Vw8k-eB95RYh3Op?usp=sharing) e coloque na raiz do repositório:

- **12.1.2510 (padrão):** subpasta `12.1.2510`, com `tttm120.rpo`, `sxsbra.txt` e `sx2.unq`.
- **12.1.2210:** `tttm120.rpo` e `sxsbra.txt` na raiz da pasta do Drive; o `sx2.unq` dessa release está em `releases/sx2-2210.unq` (copie para a raiz como `sx2.unq`) e o ambiente sobe com `./start.sh 2210` ou `./start.ps1 -Release 2210`.

Os três arquivos precisam ser da mesma release escolhida. Eles também podem ser baixados na Central de Downloads do Portal do Cliente TOTVS: https://suporte.totvs.com/portal/p/10098/download

### Release do Protheus e versões das imagens

Cada release tem um arquivo em `releases/` com as tags das imagens oficiais `totvsengpro`, testadas em conjunto. O padrão é a **12.1.2510**.

| Release | postgres-dev | dbaccess-postgres-dev | appserver-dev | license-dev |
|---|---|---|---|---|
| **12.1.2510** (padrão) | 12.1.2510_bra | 24.1.1.0 | 24.3.1.1 | 3.7.0 |
| 12.1.2410 | 12.1.2410_bra | 24.1.0.2 | 24.3.0.5 | 3.6.2 |
| 12.1.2310 | 12.1.2310_bra | 23.1.1.4 | 20.3.2.8 | 3.6.1 |
| 12.1.2210 | 12.1.2210_bra | 22.1.1.2 | 20.3.1.4 | 3.5.1 |

Para uma release nova, basta criar `releases/<release>.env` com as tags publicadas em https://hub.docker.com/u/totvsengpro.

> Ao trocar de release, derrube o ambiente anterior (`docker compose down`) antes de subir o novo. O `down` apaga o banco da release anterior (veja "Parar e voltar ao trabalho").

### Docker

Você também deve ter o Docker instalado em sua máquina. Você pode baixar e instalar o Docker a partir do [site oficial do Docker](https://www.docker.com/get-started).


## Estrutura do Repositório

- `docker-compose.yml`: serviços (license, postgres, dbaccess, appserver, pgAdmin e, opcional, Smart View). As tags vêm do `.env`.
- `releases/`: um `.env` por release do Protheus com as tags das imagens.
- `config/appserver.ini` e `config/pgadmin-servers.json`: configurações montadas nos containers.
- `start.sh` (macOS/Linux) e `start.ps1` (Windows): geram o `.env` e o `dbaccess.ini` e sobem o ambiente.
- `includes/`: includes oficiais (`.ch` e `.th`) para compilação. Vêm da imagem do analisador oficial (`ANALISADOR_TAG` em `ferramentas/ia.env`; versão de fevereiro de 2025). Para atualizar depois de trocar a tag: `docker run --rm --platform linux/amd64 -u "$(id -u):$(id -g)" -v "$PWD/includes:/out" --entrypoint sh totvsengpro/advpl-tlpp-code-analyzer:<tag> -c 'cp /bin/includes_padrao/* /out/'`.
- `templates/`: pontos de partida para projetos novos.
  - `po-ui/`: app Angular 21 + PO UI 21 + `protheus-lib-core` 21, com o fonte `protheus/dkpoui.tlpp`, que abre o app com `FWCallApp`.
  - `cria-projeto` (`.sh` e `.ps1`): cria um projeto novo a partir do template PO UI em `projetos/` (veja "Telas web com PO UI").
- `projetos/`: projetos criados pelo `cria-projeto` (ignorada pelo git; cada projeto tem o seu próprio git).
- `ferramentas/`: utilitários de desenvolvimento.
  - `prepara-ia`, `compila`, `sql`, `logs` (`.sh` e `.ps1`): recursos para agentes de IA (veja "Desenvolvendo com IA").
  - `analisa` (`.sh` e `.ps1`): analisador de código oficial da TOTVS, com as regras SonarQube (veja "Desenvolvendo com IA").
  - `testa-tir` (`.sh` e `.ps1`): roda testes de interface TIR contra o WebApp local (veja "Testes de interface com TIR").
  - `liga-smartview` (`.sh` e `.ps1`): liga o Smart View ao Protheus (veja "Relatórios com Smart View").
  - `TIDev.tlpp`: ferramenta de desenvolvimento dentro do Protheus (consultas SQL, tabelas, busca no RPO...). Compile com `ferramentas/compila.sh ferramentas/TIDev.tlpp`.
    - **Abrir no WebApp:** em **Programa inicial**, digite `U_TIDEV` e clique em **OK**. Escolha a empresa (ex.: 99/01).
    - **Sem login:** o TIDev não pede usuário nem senha e executa qualquer SQL. Use só no ambiente local, nunca em produção.
    - **Atalho `Alt+S`:** não funciona no WebApp da 2510, porque o ponto de entrada `CALLCHGXNU` não roda nesse login (testado).
    - Se você compilou a versão `.prw` antes, o compilador acusa `Duplicated function`. Remova o `TIDEV.PRW` do RPO primeiro (no VS Code, com o TDS: "Excluir arquivo/recurso do RPO").
  - `dbmonitor.exe`: monitor do DBAccess (Windows).
- `AGENTS.md` e `CLAUDE.md`: instruções para agentes de IA.
- `exemplos/`: exemplos comentados, um tema por pasta.
  - `smartview-provedor/`: objeto de negócio do Smart View em TLPP (clientes, `SA1`).

## Como Usar

1. Instale e abra o Docker (Docker Desktop no Windows/macOS; Docker Engine, OrbStack ou Colima também servem).
2. Clone o repositório e coloque `tttm120.rpo`, `sxsbra.txt` e `sx2.unq` na raiz (veja acima).
3. Rode o script do seu sistema:

**macOS / Linux**
```bash
./start.sh                    # release padrão (2510)
./start.sh 2210               # outra release
./start.sh --com-smartview    # com o TOTVS Smart View (veja "Relatórios com Smart View")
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
4. Executa `docker compose up -d` (ou `docker-compose`, se só houver o legado).

O DBAccess mostra `No DBAccess Licenses on License Server` e opera em `TOP_NO_LICENSE`. Isso é normal com o License Server de desenvolvimento e não impede o login.

A primeira subida importa o dicionário (`sxsbra.txt`) para o banco e demora. Acompanhe com:

```bash
docker compose exec appserver tail -f /opt/totvs/appserver/console.log
```

### Mac com Apple Silicon (M1/M2/M3/M4)

As imagens da TOTVS existem só para `linux/amd64`. O compose já declara `platform: linux/amd64`, então o Docker usa emulação, e tudo fica mais lento.

**Desligue o Rosetta antes de subir o ambiente.** Com o Rosetta, os binários da TOTVS recebem `EINTR` (`Interrupted system call`) em sockets e semáforos, e o login no WebApp cai com `Communication error`. Desligue em **Docker Desktop > Settings > General > "Use Rosetta for x86_64/amd64 emulation on Apple Silicon"**. O Docker passa a usar o QEMU: fica mais lento, mas funciona. Reserve pelo menos 8 GB de memória para o Docker.

Para reiniciar com o ambiente já criado, use `docker compose stop` e `docker compose start`. Não use `docker compose down`: o Postgres não tem volume, então o banco seria apagado.

### Depois de trocar de branch

O `config/appserver.ini` é montado como arquivo único. Quando o git recria esse arquivo (troca de branch, `git pull`), o container deixa de enxergá-lo, e o WebApp mostra `Invalid function call`. Rode `docker compose restart appserver`.

## Desenvolvendo com IA

O repositório já vem preparado para agentes de IA (Claude Code, GitHub Copilot, Cursor, Codex e outros). Eles usam as [skills oficiais de ADVPL/TLPP da TOTVS](https://github.com/totvs/engpro-advpl-tlpp-skills) e compilam no seu ambiente Docker sozinhos: escrevem o fonte, compilam, leem o erro e corrigem.

**Pré-requisito:** [Node.js](https://nodejs.org) (versão LTS).

1. Com o ambiente no ar, instale os recursos de IA (uma vez, ou quando mudar a versão em `ferramentas/ia.env`):

   ```bash
   ferramentas/prepara-ia.sh                     # macOS/Linux
   ```
   ```powershell
   ferramentas/prepara-ia.ps1                    # Windows
   ```

   Isso instala as skills oficiais em `.claude/skills/` e `.agents/skills/`, as regras de código da TOTVS em `.agents/totvs/AGENTS.md` e o compilador `advpls`. Para incluir também as skills genéricas "superpowers" da TOTVS, use `--com-superpowers` (`-ComSuperpowers`).

2. Abra o agente na raiz do repositório. Ele lê o `AGENTS.md` (ou o `CLAUDE.md`, no Claude Code) e já sabe como trabalhar aqui.

3. Se você definir uma senha para o `admin`, copie `.env.local.example` para `.env.local` e preencha `PROTHEUS_PASSWORD`. O `.env.local` não vai para o git.

**Ferramentas** (no Windows, troque `.sh` por `.ps1` e use as opções `-SemReinicio`, `-Linhas`, `-Erros`):

| Comando | O que faz |
|---|---|
| `ferramentas/analisa.sh <fonte\|pasta>...` | Analisa os fontes com o [analisador oficial da TOTVS](https://hub.docker.com/r/totvsengpro/advpl-tlpp-code-analyzer) (regras SonarQube). Sai com erro se houver apontamento `ERROR`. Não precisa do ambiente no ar. |
| `ferramentas/compila.sh <fonte>...` | Converte para CP1252 se preciso e compila no appserver do Docker. Sai com erro se a compilação falhar. |
| `ferramentas/sql.sh "<SELECT>"` | Consulta o banco em modo somente leitura. Dicionário sem sufixo: `sx2`, `sx3`, `six`... |
| `ferramentas/logs.sh [--erros] [--linhas N]` | Mostra o `console.log` do appserver |
| `ferramentas/testa-tir.sh <teste.py>` | Roda um teste de interface [TIR](https://github.com/totvs/tir) contra o WebApp local (veja "Testes de interface com TIR") |

> O `analisa` baixa a imagem do analisador (cerca de 470 MB) no primeiro uso e leva de 10 s a 1 min por chamada, conforme o tamanho dos fontes. Cada linha da saída tem o formato `fonte(linha) SEVERIDADE REGRA mensagem`. A explicação de cada regra está em https://sonar-rules.engpro.totvs.com.br. Em CI, a mesma imagem roda direto: `docker run --rm -v <pasta dos fontes>:/tmp totvsengpro/advpl-tlpp-code-analyzer:<tag>`.

> Toda compilação com sucesso derruba o REST e o login do WebApp: é um comportamento do appserver em ambiente de teste ([TDN](https://tdn.totvs.com/x/TIp-Hw)). Por isso o `compila` reinicia o appserver no final. Para compilar vários fontes em sequência, passe todos de uma vez ou use `--sem-reinicio` e reinicie só no fim.

**MCP do PO UI:** `.mcp.json` (Claude Code) e `.vscode/mcp.json` (Copilot) já configuram o servidor oficial com a documentação do PO UI.

**Plugins da comunidade** (opcionais, sem licença aberta, não vêm no repositório): [advpl-specialist](https://github.com/thalysjuvenal/advpl-specialist), [dataagile-agent-kit](https://github.com/tbc-servicos/dataagile-agent-kit), [tds-mcp](https://github.com/Guipegoraro/tds-mcp).

Para conferir tudo de uma vez (ambiente no ar): `ferramentas/testes/verifica-ia.sh`. Com `PWSH=<caminho do pwsh>`, ele testa os scripts `.ps1`.


# Para acessar o Protheus Web:

1. Abra http://localhost:1234/webapp/ (porta multiprotocolo, o acesso recomendado pela TOTVS; http://localhost:8080 também abre, mas é a porta legada).
2. Em **Programa Inicial**, escolha `SIGAMDI` ou `SIGACFG`.
3. Em **Ambiente no servidor**, use `environment`.
4. Entre com o usuário `admin`, sem senha.

A partir da 12.1.2410, a tela de login nova não habilita o botão **Entrar** com a senha vazia. Nesse caso, digite um espaço no campo de senha. No primeiro acesso, o Protheus pede uma senha nova para o `admin`. Guarde a senha em `.env.local` (copie de `.env.local.example`): os scripts e o proxy do PO UI usam esse arquivo.

## Acesso ao pgAdmin 4

Após a execução bem-sucedida do script anterior, siga estas etapas para acessar o pgAdmin 4:

1. Abra um navegador da web em sua máquina.

2. Acesse a URL [http://localhost:5050](http://localhost:5050) para acessar a interface do pgAdmin 4.

3. Faça login com as seguintes credenciais:
   - E-mail: `user@example.com`
   - Senha: `SuperSecretPassword`

4. Após o login, você será direcionado ao painel de controle do pgAdmin 4.

5. No painel esquerdo, expanda a seção "Servers" para ver o servidor PostgreSQL configurado.

6. Clique com o botão direito do mouse no servidor PostgreSQL e selecione "Connect Server".

7. Agora você pode explorar e gerenciar seu servidor PostgreSQL usando o pgAdmin 4.

Lembre-se de que os detalhes de configuração, como o endereço do servidor PostgreSQL, a porta e as credenciais, estão em `config/pgadmin-servers.json`.

---

## Telas web com PO UI

O template `templates/po-ui` é um app **Angular 21 + PO UI 21 + `@totvs/protheus-lib-core` 21.1.4**, aberto no Protheus pelo `FWCallApp`. O PO UI 22 ainda não serve: o `protheus-lib-core` não tem versão 22. Use Node.js LTS.

1. Crie o projeto (nome do app em minúsculas e a User Function que vai abri-lo):

   ```bash
   templates/cria-projeto.sh --nome pedidos-web --funcao PEDWEB --instalar     # macOS/Linux
   ```
   ```powershell
   templates/cria-projeto.ps1 -Nome pedidos-web -Funcao PEDWEB -Instalar        # Windows
   ```

   O projeto vai para `projetos/pedidos-web`, com git próprio, o app `pedidos-web` e o fonte `protheus/pedweb.tlpp` (`U_PEDWEB`). Cada projeto precisa de nome de app e de função únicos: nomes repetidos se sobrescrevem no RPO.

2. Desenvolva fora do Protheus: `npm start` abre http://localhost:4200. O proxy leva `/api` para o REST do Docker com o login do `.env.local`.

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

1. Suba o ambiente com `./start.sh --com-smartview` (Windows: `./start.ps1 -ComSmartView`). A opção fica no `.env`, então `docker compose stop` e `start` incluem o Smart View. O banco `smartview` é criado no Postgres da stack.
2. Abra http://localhost:7019 e clique em **Vamos lá?**. Na primeira vez, o agente baixa o servidor do Smart View da TOTVS (precisa de internet).
   1. **Armazenamento de Dados:** escolha **PostgreSQL** > **Configurar**: Host `postgres-db`, Database `smartview`, User Id `postgres`, Password `postgres`. Clique em **Testar conexão** e **Avançar**. Não use o SQLite: ele não roda nesta imagem.
   2. **Configurações da Integração:** Nome do provedor `Protheus devkit`; Endereço de descoberta `http://appserver:8081/rest/.well-known/treports/security`.
   3. Clique em **Conectar ao ERP**. Na pergunta sobre o Servidor de Licença, clique em **Confirmar**, preencha IP `license` e Porta `5555` e clique em **Aplicar**. Clique em **Conectar ao ERP** de novo e entre com o usuário do Protheus.
   4. Clique em **Concluir**.
3. Rode `ferramentas/liga-smartview.sh` (Windows: `.ps1`). Ele espera o servidor subir, grava a URL pública no Protheus e cadastra o conector `Protheus devkit`. Pode rodar de novo sem duplicar nada.
4. Abra http://smartview.localhost:7017 e entre com o usuário do Protheus. Os objetos de negócio ficam em **Conectores > Protheus devkit**.

- **Por que `smartview.localhost`:** o navegador e o Protheus precisam da mesma URL. No navegador, `*.localhost` é a sua máquina; no appserver, o compose aponta esse nome para a máquina hospedeira.
- **No Mac:** a tela "Fim da configuração" mostra três erros. O assistente desiste antes de o servidor subir (emulado, ele leva cerca de 1 minuto). O passo 3 resolve.
- **Dados:** o banco de demonstração está quase vazio. Visões e relatórios rodam, mas voltam sem linhas até você cadastrar dados.
- **Seu próprio objeto de negócio:** veja `exemplos/smartview-provedor/` (provedor em TLPP, com parâmetro, filtro e LGPD).

---

## Testes de interface com TIR

O [TIR](https://github.com/totvs/tir) (TOTVS Interface Robot) testa telas do WebApp com scripts Python. O `testa-tir` roda a imagem oficial (`totvsengpro/tir`) na rede do Docker, com Firefox sem janela, contra o seu Protheus local.

1. Escreva o teste no padrão da skill oficial `tir-test-generator` (`<ROTINA>TESTCASE.py` e `<ROTINA>TESTSUITE.py`). Use `Setup('SIGAMDI', <data>, '99', '01')`: empresa `99`, filial `01`.
2. Rode: `ferramentas/testa-tir.sh <pasta>/<ROTINA>TESTSUITE.py` (Windows: `.ps1`).
3. Veja o resultado: o script sai com código 1 se algum teste falhar. Em `ferramentas/.testa-tir/` ficam a saída completa (`saida.txt`), o log do TIR (`log/`) e as capturas de tela (`capturas/`).

- **config.json:** o `testa-tir` grava endereço, ambiente, usuário, senha (do `.env.local`) e o tipo de tela de login. Os outros campos do seu `config.json` (`TimeOut`, `DebugLog`...) continuam valendo. Não grave senha nele.
- **Exemplo:** `ferramentas/testes/tir/DKSMOKETESTCASE.py` entra no Protheus e abre o cadastro de produtos (`MATA010`).
- **Senha vazia:** a tela de login da 2410 em diante não aceita senha vazia. Se o `admin` não tiver senha, o `testa-tir` digita um espaço, como no login manual.
- **No Mac:** a imagem só existe para `linux/amd64`, então o Firefox roda emulado. O exemplo leva cerca de 4 minutos (login e abertura do `MATA010`). No Windows e no Linux, roda na velocidade normal.

---

### Parar e voltar ao trabalho

1. Pare o ambiente: `docker compose stop`. Os containers e o banco ficam guardados.
2. Volte: `docker compose start`.

**Não use `docker compose down`.** O Postgres não tem volume: o `down` apaga o container e, com ele, o banco (cadastros, mudanças no dicionário, a senha do `admin` e o banco do Smart View).

Para voltar de propósito ao banco de demonstração do zero, rode `docker compose down` e depois `./start.sh` (Windows: `./start.ps1`). Depois disso, crie de novo a senha do `admin` no primeiro acesso, grave a senha nova no `.env.local` e, se usar o Smart View, refaça a configuração (seção "Relatórios com Smart View").

## Contribuições

Se você deseja contribuir para este repositório, siga as etapas mencionadas no README original. Certifique-se de que suas contribuições sejam relevantes para o contexto do ambiente Protheus.

## Contato

Se você tiver alguma dúvida ou precisar de ajuda específica para configurar ou usar o ambiente Protheus em containers Docker, sinta-se à vontade para criar uma issue neste repositório. Também estamos disponíveis por email em matheushchaves@gmail.com para qualquer assistência necessária.

---

Mantenha este README atualizado com qualquer informação relevante sobre o uso, configuração e manutenção dos containers Docker do Protheus. Isso garantirá que todos os colaboradores possam aproveitar ao máximo o ambiente configurado.
