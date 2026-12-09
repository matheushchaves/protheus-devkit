# Frente 6: testes unitários com PROBAT — design

Data: 2026-12-09 · Tamanho: médio · Status: implementado

## Intenção

O agente de IA já escreve, analisa e compila fontes ADVPL/TLPP no devkit, mas não tem como provar que o código faz o que deve. O PROBAT, motor de testes nativo do tlppCore, resolve isso. A meta é o agente escrever um teste, rodar com um comando e ler o resultado sozinho, no mesmo padrão do `compila` e do `analisa`. Os exemplos também servem de material de ensino.

## Objetivos

1. `ferramentas/testa-probat.sh` e `ferramentas/testa-probat.ps1` rodam os testes PROBAT já compilados no RPO do Docker local: todos, ou só os dos fontes informados.
2. Uma linha por caso de teste, no padrão do devkit (`fonte(linha) SITUAÇÃO ...`), com valor obtido e esperado nas falhas e a linha real nos erros de execução. Um resumo no fim.
3. Código de saída 1 quando um teste falha, quando nenhum teste é encontrado ou quando o PROBAT não gera resultado.
4. `includes/tlpp-probat.th` disponível para compilar testes.
5. `exemplos/probat/` com código de exemplo e os testes dele, comentados para ensino.
6. `AGENTS.md`, README e `verifica-ia` atualizados.

## Não objetivos

- Cobertura de código (exige os fontes visíveis dentro do container).
- Validação cruzada (`CROSS_VALIDATION`), suítes exclusivas, eventos externos (`tlpp.probat.over.*`), GUI do PROBAT.
- Testes que gravam no banco do Protheus e testes de API REST.
- Compilar dentro do `testa-probat` (o `compila` já faz isso).
- Workflow de CI no GitHub.
- Atualizar os outros includes TLPP que mudaram desde fevereiro de 2025 (`tlpp-object.th`, `tlpp-rest.th`) ou faltam (`tlpp-doc.th`, `tlpp-i18n.th`).

## Anti-objetivos (falha, mesmo que "funcione")

- **Falso verde:** dizer "ok" sem ter rodado o teste pedido (resultado velho, teste não compilado, filtro errado). Zero testes encontrados é erro.
- Mexer no appserver principal: reiniciar, misturar o `console.log` dele ou disputar porta.
- Deixar resíduo no RPO do usuário que mude o resultado de quem roda "todos os testes" (por exemplo, o teste que falha de propósito no `verifica-ia`).
- Exemplo que contraria as regras do devkit (`Function` em vez de `User Function`, sem ProtheusDOC).
- Copiar os exemplos oficiais em vez de escrever os do devkit.

## Restrições (fatos verificados)

Verificado num teste descartável em 2026-12-09, no ambiente 12.1.2510 do devkit.

- AppServer 24.3.1.1 (build 7.00.240223P), tlppCore 01.05.12. O PROBAT vem no `tlpp.rpo` (exige Harpia 20.3.1.x ou mais).
- O `tlpp-probat.th` não está em `includes/` nem na imagem do analisador. Sem ele: `Error C2090 File not found tlpp-probat.th`. A função oficial `tlpp.environment.getIncludesTLPP` extrai os includes TLPP do `tlpp.rpo` para `<rootpath>/includes`. O arquivo vem compactado (`#zip`), como os outros de `includes/`, e o compilador aceita.
- Execução por linha de comando, dentro do container do appserver: `./appsrvlinux -console -consolelog -allowexit -ini=<arquivo> -run=tlpp.probat.run -env=environment [type:source <fonte.tlpp>]`. Funciona com o appserver principal no ar e não pede usuário nem senha.
- O `-ini=` só aceita o nome de um arquivo na pasta do appserver (`/opt/totvs/appserver`). Com caminho: `[FATAL][SERVER] ... file name contains directory information`.
- INI mínimo que funcionou: a seção do ambiente copiada do `appserver.ini`, `[general]` com `consolefile` próprio, `[drivers]`/`[tcp]` com outra porta (1299), `[licenseclient]` e `[PROBAT]`. Sem WebApp, REST, `[ONSTART]` nem `lockserver`.
- `[general] app_environment` faz o processo carregar o ambiente na partida (cerca de 20 s a mais). Sem ele, uma execução leva cerca de 30 s: cerca de 18 s na descoberta dos testes no RPO (`TESTS_DISCOVERY_MODE=1`) e menos de 1 s nos testes.
- O código de saída do processo é sempre 252, com ou sem falha. O resultado está só no XML.
- Com `EXPORT_AFTER_RUN=1` e `EXPORT_FORMAT=JUnit`, o XML vai para `<rootpath>/system/<EXPORT_FILE_NAME>.xml`, em CP1252. Ele traz `tests`, `ok`, `failures` e `skipped` em `<testsuites>`, e um `<testcase>` por assert: `classname`, `name` (`Method:X() (n)` ou `Function:U_X() (n)`), `file`, `line` e `description`.
- Falha de assert: `<failure message="different val: '4' != '5'">`, com `Result: {N}-[4] | Expected: {N}-[5]` no `<system-out>`.
- Erro de execução no teste: vira `<failure>` com `file="PROBAT_ENGINE.TLPP"`. A mensagem traz o erro e a linha real (`... on TEST.DEVKIT.TEST_DKERRO:FUNCAOINEXISTENTE(TEST_DKERRO.TLPP) <data> line : 24`). Os outros testes continuam.
- Testes em classe (`@TestFixture` + `@Test`) e em `user function` com `@TestFixture` são encontrados. Na `user function`, o `folder` sai `--unknown--`.
- O filtro `type:source <fonte.tlpp>` roda só o fonte pedido. Um fonte não compilado dá `tests="0"`.
- O histórico fica em SQLite em `<rootpath>/db_sys/SYSTEM.db`, dentro do container.
- `deleteProg` do `advpls` (TDS-CLI) remove programas do RPO.
- Ruído inofensivo na saída: `sh: dmidecode: command not found`.
- O `prepara-ia` já exige Node.js no host. O container do appserver (Oracle Linux 8.10) tem `sed`, `awk`, `iconv` e `timeout`, mas não `python3`.
- Verificado só na release 2510. As outras usam appservers mais antigos (2410: 24.3.0.5; 2310: 20.3.2.8; 2210: 20.3.1.4). Neles, o PROBAT pode ser mais antigo ou faltar. Sem PROBAT, o `-run` não gera XML.

## Abordagens consideradas

| Abordagem | Prós | Contras |
|---|---|---|
| **Segundo appserver em `-run`, dentro do container (escolhida)** | Caminho oficial (script `probat_run.sh` da TOTVS); testado; não toca o appserver principal; filtro por argumento | Cerca de 30 s por execução |
| API REST do PROBAT no appserver principal | Sem processo novo | Só a descoberta (`/tlpp/probat/discovery`) é documentada; o REST cai depois de cada compilação |
| Função própria do devkit (como o `main.prw` oficial), compilada no RPO e chamada por `-run` | Controle total do fluxo | Compilação extra e um fonte do devkit no RPO do usuário, sem ganho: o `tlpp.probat.run` já aceita filtros |

## Decisões

### `ferramentas/testa-probat.sh` e `.ps1 [<teste.tlpp>...]`

- Sem argumento: todos os testes do RPO. Com argumentos: `type:source` com o nome de cada arquivo (aceita caminho; usa só o nome). Só `.tlpp` (o PROBAT exige teste em TLPP). Arquivo `.tlpp` que não existe no disco não é erro, porque o teste pode estar só no RPO.
- Erro de uso (opção desconhecida, argumento que não é `.tlpp`): código 2, como nas outras ferramentas.
- Não compila. O fluxo do agente é: `compila` (código e testes) e depois `testa-probat`. Sem teste encontrado, a mensagem lembra de compilar.
- Exige o serviço `appserver` rodando (`exigir_servico`). Não precisa de `.env.local`.
- **INI montado na hora**, no host: a seção do ambiente (`APPSERVER_AMBIENTE`) e `[licenseclient]` lidas de `config/appserver.ini`, mais as seções fixas do PROBAT. Copiado para `/opt/totvs/appserver/appserver_probat.ini` com `docker compose cp` a cada execução. O compose não muda, e o INI não diverge do principal.
- `[PROBAT]`: `TESTS_DISCOVERY_MODE=1`, `TESTS_DISCOVERY_TIME_INTERVAL=0`, `CODECOVERAGE=0`, `EXPORT_AFTER_RUN=1`, `EXPORT_FORMAT=JUnit`, `EXPORT_FILE_NAME=devkit_probat`, `ShutDown=1`, `dbType=Local`, logs `INFO`/`WARN`/`ERROR`. `[general]` sem `app_environment`, com `consolefile=/tmp/devkit-probat/console.log`. `[tcp] port=1299`, não publicada.
- Antes de rodar, apaga o XML anterior. Roda com `timeout` de 10 minutos. Copia o XML e a saída do console para `ferramentas/.testa-probat/` (ignorada pelo git, trocada a cada execução): `resultado.xml` e `saida.txt`.
- **Uma execução por vez:** trava com `mkdir` de uma pasta no container. Se a trava existir, sai com erro e diz como liberar. A trava sai no fim, inclusive em erro.
- Sem XML no fim: código 1, com o fim da `saida.txt`.

### Formatador: `ferramentas/lib/testa-probat-formata.mjs` (Node, sem dependências)

- O mesmo para `.sh` e `.ps1`. Lê o XML em CP1252 (`TextDecoder('windows-1252')`) e decodifica as entidades XML.
- Uma linha por caso:
  - `ok    TEST_X.TLPP(24) test_x:metodo` para caso que passou;
  - `FALHA TEST_X.TLPP(28) test_x:metodo - obtido 4, esperado 5 (descrição)` para assert;
  - `ERRO  TEST_X.TLPP(24) test_x:metodo - <primeira linha útil do erro>` para erro de execução (mensagem com `THREAD ERROR` ou `file="PROBAT_ENGINE.TLPP"`), com fonte e linha tirados da mensagem;
  - `PULOU ...` para caso pulado (o formato do pulado no XML não foi verificado).
- Resumo: `Resultado: N teste(s), N ok, N falha(s), N pulado(s)`. Sai com 1 se houver falha ou se `tests="0"`; neste caso, imprime `Nenhum teste encontrado...` com a dica de compilar.
- Pode ser testado sem Docker, com XMLs gravados (`ferramentas/testes/fontes/probat/`).

### `includes/tlpp-probat.th`

Extraído com `tlpp.environment.getIncludesTLPP` do `tlpp.rpo` do appserver 24.3.1.1, como veio (compactado). A origem é registrada onde o README fala dos includes.

### `exemplos/probat/`

- Código e testes do devkit (não cópia dos oficiais), na estrutura que a TOTVS recomenda: `src/` e `test/`.
- `src/`: uma `User Function` em ADVPL (`.prw`), porque código legado em ADVPL é o caso comum, e uma classe TLPP. As duas sem banco de dados.
- `test/`: testes em classe (`@TestFixture`, `@Test`, `@Setup`), `namespace` espelhando a pasta, `using namespace tlpp.probat`, ProtheusDOC, CP1252. Mostram `assertEquals`, `assertTrue`/`assertFalse` e um assert de erro esperado.
- `README.md`: como compilar e rodar, e o catálogo curto de anotações e asserts, com link para o repositório oficial `totvs/tlpp-probat-samples` (MIT) e para o TDN.

### `AGENTS.md`

- Passo novo no ciclo, logo depois de "Compile": "Teste: `ferramentas/testa-probat.sh <teste.tlpp>`".
- Regras dos testes: em TLPP; classe com `@TestFixture`/`@Test` (preferida) ou `User Function`, nunca `Function` (os exemplos oficiais usam `function U_`); `#include "tlpp-core.th"` e depois `#include "tlpp-probat.th"`; `using namespace tlpp.probat`; arquivo `test_<nome>.tlpp` numa pasta `test/`; compilar código e testes antes de rodar.
- Mapa do repositório: a linha de `includes/` cita o `tlpp-probat.th` e a origem dele; a de `exemplos/` cita `probat/`.

### README

- Linha nova na tabela de ferramentas e uma seção curta "Testes unitários com PROBAT": o que é, comando, como ler a saída, tempo esperado (cerca de 30 s), release verificada (2510) e link para `exemplos/probat/`.
- A linha de `includes/` na tabela de pastas cita o `tlpp-probat.th` e a origem dele.

### `.gitignore`

- `/ferramentas/.testa-probat/`.

## Verificação (aceite)

1. Formatador, sem Docker, com os XMLs gravados (todos ok, falha de assert, erro de execução, zero testes): linhas e código de saída esperados. No Node do host e, para o `.ps1`, no `pwsh`.
2. `ferramentas/testes/verifica-ia.sh probat` (só pelo nome, porque compila e reinicia o appserver), em bash e com `PWSH=<pwsh>`:
   1. Os fontes de `exemplos/probat/` passam no `analisa` sem `ERROR` e compilam.
   2. `testa-probat` nos testes do exemplo: código 0, todos `ok`.
   3. Um teste de `ferramentas/testes/fontes/` com uma falha de assert e um erro de execução: código 1, linha `FALHA` com obtido e esperado, linha `ERRO` com o fonte e a linha do teste.
   4. Fonte não compilado: código 1, "Nenhum teste encontrado".
   5. Argumento que não é `.tlpp`: código 2.
   6. No fim, o teste que falha de propósito sai do RPO (`deleteProg`), e `testa-probat` sem argumento não mostra nenhuma `FALHA`.
3. `testa-probat.ps1` sem erro de sintaxe no Windows PowerShell 5.1 (máquina de testes Windows, por SSH).

## Escolhas do Claude (revisão como implementador)

- Nome `testa-probat`, por simetria com `testa-tir`.
- O `testa-probat` não compila. Assim, cada ferramenta faz uma coisa, e o reinício do appserver continua a cargo do `compila`.
- INI montado a partir de `config/appserver.ini`, em vez de um INI fixo no repositório, para não divergir.
- Porta interna 1299 e trava por pasta no container.
- Formatador em Node, porque o host já tem Node pelo `prepara-ia` e o container não tem Python. Um formatador só serve aos dois scripts.
- Exemplos escritos do zero, com o repositório oficial só como referência.
- Só o `tlpp-probat.th` entra em `includes/` nesta frente.

## O que fica para quem implementar

- O conteúdo exato dos exemplos (quais regras de negócio), dentro das decisões acima.
- Confirmar `type:source` com vários fontes numa chamada (documentado, mas testado só com um).
- Confirmar que o analisador oficial aceita os fontes de teste (anotações, `using namespace tlpp.probat`).
- A função que remove programas do RPO para o `verifica-ia` (o roteiro do `advpls` com `deleteProg` é o mesmo do `compila`, trocando a seção `[compile]`). De preferência, sem duplicar a montagem da autenticação.

## Ajustes na implementação (fatos verificados)

- **O PROBAT valida a descrição do `@Test`.** Com acento: `invalid character found`. Com números demais (ex.: `10% de desconto sobre 200 da 180`): `exceeded tolerance for numeric in description string`. Os exemplos usam descrições em ASCII com poucos números; o formatador dá uma dica para as duas mensagens; o `AGENTS.md` traz a regra.
- **Local do erro:** a linha `ERRO` usa o primeiro trecho `<mensagem> on <função ou classe:método>(<fonte>) <data> <hora> line : <n>` da mensagem. Assim, um erro dentro do código testado aponta o fonte testado (ex.: `DKDESC.PRW(12)`). Erro no construtor ou no `@Setup` vem como caso da classe (`name="Class:..."`) e sai só com o nome da classe.
- **Nomes como no XML:** fonte, classe e método saem em maiúsculas (`TEST_DKDESC:DESCONTOSIMPLES`).
- **Analisador:** a imagem do analisador não traz o `tlpp-probat.th`. O `analisa` (`.sh` e `.ps1`) passa a copiar os `.th` de `includes/` para ela; a imagem troca os de mesmo nome pelos dela.
- **Script do container:** o comando que roda o PROBAT ficou em `ferramentas/lib/probat-roda.sh`, copiado para o container a cada execução. O `.sh` e o `.ps1` usam o mesmo script, e o PowerShell 5.1 não precisa passar aspas internas para o Docker.
- **`remover_do_rpo`:** logo depois de uma compilação, o appserver recusa o login por alguns segundos (`Authentication error: Server returned a non numeric value`). A função tenta 3 vezes, com 10 s de intervalo.
- **Asserts confirmados:** `assertHasErrorLog("U_DKDESC(100, 150)", "Percentual deve estar entre 0 e 100")` confere a mensagem do `UserException`.
- **Revisão final:** com vários fontes, cada um tem o seu `<testsuite>` no XML. Um fonte com `tests="0"` gera `Nenhum teste encontrado em <fonte>` e código 1, mesmo com os outros verdes. Qualquer linha `FALHA` ou `ERRO` também dá código 1, mesmo que o cabeçalho do XML não conte a falha.
- **Trava com PID:** o `probat-roda.sh` ganhou os subcomandos `trava`, `roda` e `libera`. A trava guarda o PID do `timeout` (que repassa o TERM ao appserver, com `-k 30`). Na saída (inclusive Ctrl+C), o `libera` para o appserver dos testes antes de soltar a trava. Trava com PID morto, ou sem PID há mais de 2 minutos, é retomada com aviso.
- **Includes TLPP:** os fontes TLPP do exemplo usam `tlpp-core.th`, `totvs.ch` e `tlpp-probat.th`, nessa ordem, como manda `.agents/totvs/AGENTS.md`.
