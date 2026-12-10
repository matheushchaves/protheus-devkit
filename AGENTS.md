# protheus-devkit — instruções para agentes de IA

Kit de desenvolvimento Protheus (ADVPL/TLPP e PO UI) com ambiente Docker local. Serve como base de trabalho e como material de ensino.

## Antes de começar

1. O ambiente precisa estar no ar: `./start.sh` (macOS/Linux) ou `./start.ps1` (Windows).
2. Os recursos de IA precisam estar instalados: `ferramentas/prepara-ia.sh` (ou `.ps1`). Isso instala as skills oficiais da TOTVS em `.claude/skills/` e `.agents/skills/` e as regras de código em `.agents/totvs/AGENTS.md`.
3. **Siga as regras de código oficiais em `.agents/totvs/AGENTS.md`** (convenções, padrões obrigatórios, SonarQube, ProtheusDOC). Se o arquivo não existir, rode o passo 2.

## Mapa do repositório

| Caminho | Conteúdo |
|---|---|
| `docker-compose.yml`, `start.*`, `releases/`, `config/` | Ambiente Docker (license, Postgres, DBAccess, appserver, pgAdmin; Smart View opcional) |
| `includes/` | Includes oficiais (`.ch`/`.th`) usados na compilação, os mesmos do analisador (fevereiro de 2025). Os includes TLPP (`tlpp-*.th`) foram extraídos do `tlpp.rpo` da 2510 com `tlpp.environment.getIncludesTLPP` |
| `templates/` | Pontos de partida: `po-ui/` (Angular 21 + `FWCallApp`) e `cria-projeto` |
| `projetos/` | Projetos criados pelo `cria-projeto` (fora do git do devkit) |
| `ferramentas/` | Scripts para agentes (`compila`, `analisa`, `testa-probat`, `sql`, `logs`, `testa-tir`...) e utilitários (`TIDev.tlpp`, `dbmonitor.exe`) |
| `exemplos/` | Exemplos comentados. `smartview-provedor/`: objeto de negócio do Smart View em TLPP (siga este modelo para provedores novos). `probat/`: testes unitários com PROBAT (siga este modelo para testes novos) |

## Ambiente

| Item | Valor |
|---|---|
| Release padrão | 12.1.2510 (`releases/2510.env`) |
| Ambiente (environment) | `environment` |
| WebApp | http://localhost:1234/webapp/ (porta multiprotocolo; programa `SIGAMDI` ou `SIGACFG`) |
| Appserver TCP (compilação) | `localhost:1234` |
| REST | http://localhost:8081/rest |
| Postgres | `localhost:5432`, banco `protheus`, empresa `99` |
| Smart View (opcional) | http://smartview.localhost:7017; sobe com `./start.sh --com-smartview`; configuração no README ("Relatórios com Smart View"); `ferramentas/liga-smartview.sh` liga ao Protheus |

## Ciclo de trabalho

Use os scripts de `ferramentas/`. No Windows, use as versões `.ps1` com as mesmas opções em estilo PowerShell (`-SemReinicio`, `-Linhas`, `-Erros`).

1. **Escreva** o fonte (`.prw`, `.tlpp`, ...).
2. **Analise**: `ferramentas/analisa.sh <fonte|pasta> [...]` (analisador oficial da TOTVS, regras SonarQube; não precisa do ambiente no ar)
   - Cada apontamento vem como `fonte(linha) SEVERIDADE REGRA mensagem`. Corrija todo `ERROR` (o script sai com código 1) e todo `WARN` nas linhas que você escreveu.
   - Regra desconhecida: consulte `.agents/skills/references/sonarqube-rules-reference.md` ou https://sonar-rules.engpro.totvs.com.br.
3. **Compile**: `ferramentas/compila.sh <fonte> [<fonte>...]`
   - Converte fontes UTF-8 para CP1252 e avisa.
   - Erros vêm como `FONTE.PRW(linha) código mensagem`. Corrija e compile de novo.
   - Depois de um sucesso, reinicia o appserver (a compilação derruba o REST e o login do WebApp). Para várias compilações seguidas, use `--sem-reinicio` em todas menos na última.
4. **Teste** (testes unitários PROBAT): `ferramentas/testa-probat.sh <teste.tlpp> [...]` (sem argumento, roda todos os testes do RPO)
   - Compile o código e os testes antes. Cada execução leva cerca de 30 s.
   - Cada linha: `ok`, `FALHA fonte(linha) teste - obtido X, esperado Y` ou `ERRO fonte(linha) teste - mensagem` (erro de execução, com o fonte e a linha em que aconteceu). O script sai com código 1 se algum teste falhar ou se nenhum for encontrado.
   - Escreva os testes como em `exemplos/probat/`: em TLPP (o código testado pode ser ADVPL); classe com `@TestFixture` e `@Test` (ou `User Function`, nunca `Function`); `#include "tlpp-core.th"`, `#include "totvs.ch"` e `#include "tlpp-probat.th"`, nessa ordem; `using namespace tlpp.probat`; arquivo `test_<nome>.tlpp` numa pasta `test/`.
   - A descrição do `@Test` vai sem acentos e com poucos números: o PROBAT valida e acusa `invalid character found` ou `exceeded tolerance for numeric in description string`.
5. **Diagnostique** erros de execução: `ferramentas/logs.sh --erros` (ou `--linhas N`).
6. **Consulte o banco e o dicionário** (somente leitura): `ferramentas/sql.sh "<SELECT ...>"`
   - Tabelas de dicionário sem sufixo: `sx2`, `sx3`, `six`, `sx6`, `sx7`, `sx9`, `sxb`...
   - Sempre filtre `d_e_l_e_t_ = ' '`; colunas em minúsculas. As consultas da skill `data-dictionary-lookup` funcionam como estão.
7. **Teste a interface** (quando pedirem teste TIR): `ferramentas/testa-tir.sh <ROTINA>TESTSUITE.py`
   - Gere os arquivos com a skill `tir-test-generator`. No `Setup`, use empresa `99` e filial `01`: `Setup('SIGAMDI', <data>, '99', '01')`.
   - O script completa o `config.json` (endereço, ambiente, usuário, senha). Não grave senha nele.
   - Falhou? Veja `saida.txt`, `log/` e `capturas/` em `ferramentas/.testa-tir/`. No Mac, cada teste leva minutos (navegador emulado).

## Regras deste repositório

- **Encoding:** fontes ADVPL/TLPP (`.prw`, `.prx`, `.tlpp`, `.ch`, `.th`) são CP1252. O `compila` converte, mas prefira gravar já em CP1252.
- **Scripts `.ps1`:** grave em UTF-8 **com BOM** quando tiverem acento. Sem BOM, o Windows PowerShell 5.1 lê o arquivo como ANSI e quebra os acentos. Confira com `ferramentas/testes/verifica-ia.sh ps1`.
- **Senha:** nunca peça, leia, mostre ou grave a senha do Protheus. Ela fica em `.env.local`, que você não deve abrir.
- **Compilação:** só no Docker local, sempre pelo `ferramentas/compila`. A skill `advpl-tlpp-compile` (pelo VS Code) só deve ser usada se o usuário pedir o VS Code.
- **Banco:** só leitura pelo `ferramentas/sql`. Mudança de dados ou de dicionário é feita pelo Protheus (SIGACFG) ou por código, nunca por SQL direto.
- **Docker:** não rode `docker compose down`: o Postgres não tem volume e o banco seria apagado. Para reiniciar, use `docker compose restart appserver`.
- **PO UI:** o template usa Angular 21 + PO UI 21 + `@totvs/protheus-lib-core` 21.1.4; não suba para o PO UI 22 (o `protheus-lib-core` não tem versão 22). Consulte a documentação pelo MCP `po-ui` (configurado em `.mcp.json` e `.vscode/mcp.json`).

## Telas web (PO UI + FWCallApp)

1. Novo projeto: `templates/cria-projeto.sh --nome <app> --funcao <FUNCAO> --instalar` (`.ps1` no Windows). Nome do app em minúsculas e hífen; função com até 8 caracteres, sem `U_`. Nomes repetidos se sobrescrevem no RPO.
2. No projeto: `npm test`, `npm run test:publica`, `npm start` (proxy `/api` → REST do Docker, login do `.env.local`).
3. Publicar: `npm run publica` (build → `dist/<app>.app` → `ferramentas/compila`).
4. Regras do `FWCallApp` (o `publica` confere): `index.html` com `<base href="/">`, `public/assets/data/appconfig.json` com `"productLine": "Protheus"` e `"api_baseUrl": "/"`, rota `index.html`, nada de CDN.
5. Requisições: use os serviços do `protheus-lib-core` ou `HttpClient` com caminhos `/api/...`; o interceptor da lib anexa token, endereço do REST e empresa/filial dentro do Protheus.
6. O `FWCallApp` exige sessão logada: a User Function é chamada por item de menu, não como programa inicial do WebApp. O cadastro do item no SIGACFG está no README ("Telas web com PO UI", passo 4).
