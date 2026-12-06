# Frente 5C: TIR em Docker no devkit — design

Data: 2026-12-06 · Tamanho: pequeno · Status: implementado

## Intenção

O TIR (TOTVS Interface Robot) testa telas do WebApp com scripts Python, e a TOTVS publica uma skill oficial que gera esses scripts (`tir-test-generator`). O objetivo é rodar os testes contra o Protheus local sem instalar Python, navegador e driver na máquina.

## Objetivos

1. `ferramentas/testa-tir.sh` e `ferramentas/testa-tir.ps1` rodam um teste no padrão da skill (`TESTCASE.py` ou `TESTSUITE.py`).
2. Usuário e senha vêm do `.env.local`. A senha não vai para arquivo da máquina nem para a saída.
3. Código de saída 1 quando um teste falha, também no `TESTSUITE.py` da skill.
4. Log e capturas de tela num lugar fixo, para o agente ler quando falhar.

## Não objetivos

- Testes de PO UI com a classe `Poui` do TIR (fica para depois).
- Imagem própria para ARM (no Mac, o Firefox roda emulado).
- Rodar vários testes numa chamada.

## Restrições (fatos verificados)

- Imagem `totvsengpro/tir:2.14.13`, só `linux/amd64`, cerca de 1 GB: Python 3.12, Firefox 160, geckodriver do próprio TIR.
- O TIR lê o `config.json` da pasta do script (`sys.path[0]`) e recusa chaves desconhecidas.
- O runner do `TESTSUITE.py` da skill (`TextTestRunner().run(suite)`) sempre sai com 0.
- Na 12.1.2510, a tela de login do WebApp é em PO UI. Sem `"POUILogin": true`, o TIR não acha o campo de usuário ("Couldn't fill User input element").
- O TIR não preenche senha vazia. Na tela em PO UI, o botão Entrar fica desligado sem senha; o TIR segue, não acha a tela de empresa e filial e quebra com `UnboundLocalError: branch_element`.
- Pela rede do compose, o navegador abre `http://appserver:1234/webapp/` (porta multiprotocolo).
- No Mac (QEMU), o Firefox leva cerca de 40 s para abrir. O teste de fumaça (login, empresa e filial, `MATA010`) leva cerca de 4 minutos.
- Com `-u <uid>`, o usuário não existe no `/etc/passwd` do container, e o TIR quebra em `getpass.getuser()`. As variáveis `USER` e `LOGNAME` resolvem.
- O TIR grava o log em JSON na pasta do script quando não consegue enviá-lo.

## Decisões

- **`docker run` na rede do appserver**, descoberta pelo `docker inspect`. O compose não muda.
- **Roteiro dentro do container** (`ferramentas/lib/testa-tir-roda.py`): copia a pasta do teste para uma área só do container, grava ali o `config.json` e roda o teste. A pasta do teste é montada só para leitura.
- **`config.json` do devkit por cima do teste:** `Url`, `Environment`, `User`, `Password`, `Browser` (Firefox), `Headless`, `LogFolder` e `ScreenshotFolder` sempre vêm do devkit. `POUILogin` (release 2410 ou mais nova), `Language` e `TimeOut` só entram se o teste não definir.
- **Senha vazia vira um espaço** na tela em PO UI, como no login manual descrito no README. Não verificado: o `admin` deste ambiente tem senha. A senha vazia dos primeiros testes veio de carregar `comum.sh` no zsh, que não acha o `.env.local`.
- **Senha por variável de ambiente** (`-e PROTHEUS_PASSWORD` sem valor): não aparece na linha de comando. O roteiro troca a senha por `***` em toda linha de saída.
- **`FAILED (...)` na saída conta como falha**, além do código do processo.
- **Saída em `ferramentas/.testa-tir/`** (ignorada pelo git), apagada a cada teste: `saida.txt`, `log/` (arquivos que o teste criou, com a senha mascarada) e `capturas/`.
- **`-u <uid>:<gid>`, `HOME=/tmp`, `USER` e `LOGNAME`** no macOS e no Linux, para os arquivos de saída serem do usuário.
- **Tag em `ferramentas/ia.env`** (`TIR_TAG`). A imagem é baixada no primeiro uso.

## Verificação (aceite)

`ferramentas/testes/verifica-ia.sh tir` (só pelo nome, porque é lento), em bash e com `PWSH=<pwsh>`:

1. Teste sem navegador: o `config.json` tem o endereço do devkit e o `TimeOut` do teste; a senha sai como `***`.
2. Falha no runner do `TESTSUITE.py`: código 1.
3. Arquivo inexistente: código 2.
4. Teste com navegador: login no WebApp, abertura do `MATA010`, código 0 e log gravado.
