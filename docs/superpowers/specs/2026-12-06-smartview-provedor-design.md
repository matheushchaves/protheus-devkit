# Frente 5D: exemplo de provedor do Smart View em TLPP — design

Data: 2026-12-06 · Tamanho: pequeno · Status: implementado

## Intenção

Mostrar, num exemplo comentado, como criar um objeto de negócio do Smart View em TLPP. É o primeiro item de `exemplos/` e serve de modelo para agentes e alunos.

## Objetivos

1. `exemplos/smartview-provedor/custom.devkit.smartview.clientes.tlpp`: clientes (`SA1`) com colunas, um parâmetro (`UF`), filtro da tela, paginação e LGPD.
2. README do exemplo: como usar, como funciona e regras que valem para qualquer provedor.
3. Teste automático pelo REST, sem a interface do Smart View: `verifica-ia.sh exemplos`.

## Não objetivos

- Relatório pronto (`.trp`) ou item de menu com `callTReports`.
- Lookup e combo de parâmetros (`setCustomURL`).

## Restrições (fatos verificados)

- O TDN recusa acesso automático (HTTP 403). A API veio do include oficial (descompactado), de exemplos públicos no GitHub e de testes no ambiente.
- O include do devkit (`includes/`, de 2023) só definia `active` na anotação: a compilação falhava com "Property TEAM not defined". A versão de 2025, que vem na imagem do analisador oficial, define `team`, `tables`, `name`, `country`, `initialRelease` e `customTables`.
- `class X from IntegratedProvider` compila com `using namespace totvs.framework.treports.integratedprovider`.
- Id do objeto = namespace + classe, em minúsculas (`custom.devkit.smartview.clientes`), como os 639 objetos do RPO.
- As rotas `searchobjects`, `schema` e `getdata` exigem token OAuth2 (Basic devolve 401). O token sai de `POST /rest/api/oauth2/v1/token?grant_type=password` com os cabeçalhos `username` e `password`.
- Corpo do `getdata`: `{"properties": [...], "parameters": {"UF": ["SP"]}}`. A rota sempre pede a página 1 com `getPageSize()` = 999999999, e o `appendData` envia os dados aos poucos (chunked).
- `DbSkip(0)` num alias de consulta apaga o registro atual: a primeira linha saía vazia.
- O banco de demonstração não tem clientes. O caminho dos dados foi testado com uma variante temporária sobre a `SN0` (103 linhas, parâmetro filtrando 3).
- O filtro da tela (`filter` no corpo) é uma lista num formato interno do Smart View. Não foi testado pelo REST.

## Decisões

- **Tabela `SA1`:** é a mais didática, mesmo vazia na demonstração. O README manda cadastrar clientes.
- **Nome da coluna = campo do dicionário**, para o filtro da tela virar SQL sobre a `SA1`.
- **`FWExecStatement` com `?`** para filial e UF. O `getSQLExpression()` entra concatenado (vem do framework); o analisador aponta `WARN CA2050`, explicado no README.
- **Includes do Smart View atualizados** com a versão da imagem oficial do analisador. Só esses dois; o resto de `includes/` fica como está.
- **Teste `exemplos` só pelo nome**, porque compila e reinicia o appserver.

## Verificação (aceite)

`ferramentas/testes/verifica-ia.sh exemplos`, em bash e com `PWSH=<pwsh>`:

1. Sem `ERROR` no analisador; compila.
2. Token OAuth2 do Protheus.
3. Objeto na lista; esquema com 7 colunas e o parâmetro `UF`.
4. `getdata` responde 200 com a lista de dados.
