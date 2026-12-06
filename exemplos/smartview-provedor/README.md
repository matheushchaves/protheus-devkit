# Provedor de dados do Smart View em TLPP

Objeto de negócio com os clientes (`SA1`), pronto para virar relatório, visão de dados ou tabela dinâmica no Smart View. Fonte: `custom.devkit.smartview.clientes.tlpp`.

## Como usar

1. Suba o ambiente com o Smart View e faça a configuração (README da raiz, seção "Relatórios com Smart View").
2. Compile: `ferramentas/compila.sh exemplos/smartview-provedor/custom.devkit.smartview.clientes.tlpp` (Windows: `.ps1`).
3. Abra http://smartview.localhost:7017 e entre com o usuário do Protheus.
4. Crie um relatório ou uma visão de dados e escolha o objeto **Clientes (devkit)**, na área **Devkit** do conector `Protheus devkit`.

O banco de demonstração não tem clientes. Cadastre alguns no Protheus (Faturamento > Cadastros > Clientes, `MATA030`) para ver linhas.

## Como o provedor funciona

| Parte | O que faz |
|---|---|
| Anotação `@totvsFrameworkTReportsIntegratedProvider` | Registra a classe como objeto de negócio: módulo (`team`), tabelas, nome, país e release mínima |
| `new()` | Dá nome, descrição e área ao objeto |
| `getSchema()` | Declara as colunas (`addProperty`) e os parâmetros (`oSchema:addParameter`) |
| `getData(nPage, oFilter)` | Lê os dados e entrega linha a linha com `oData:appendData`. Lê o parâmetro `UF` em `oFilter:getParameters()` e o filtro da tela em `oFilter:getSQLExpression()` |

## Regras que valem para qualquer provedor

- **Id do objeto:** namespace + classe, em minúsculas (`custom.devkit.smartview.clientes`). Relatórios salvos guardam esse id: escolha o nome antes de publicar.
- **Nome da coluna = campo do dicionário.** O filtro que o usuário monta na tela vira SQL sobre esses nomes.
- **Primeira página sem `DbSkip(0)`.** Num alias de consulta, `DbSkip(0)` apaga o registro atual, e a primeira linha sai vazia.
- **Dados pessoais (LGPD):** `FwProtectedDataUtil():UsrAccessPDField` diz quais campos o usuário pode ver. Os outros saem anonimizados.
- **Sem tela no `getData`:** ele roda numa thread do REST, sem usuário na frente.
- **Include:** a anotação com `team`, `tables`, `name`... exige o `totvs.framework.treports.integratedprovider.th` de 2025 em diante (já está em `includes/`).

O analisador aponta `WARN CA2050` na consulta, por causa do `getSQLExpression()`. Esse SQL vem pronto do framework, a partir dos campos declarados no esquema.

## Testar sem o Smart View

O Smart View lê o objeto por estas rotas do REST do Protheus, com token OAuth2:

| Rota | Método | Devolve |
|---|---|---|
| `/rest/api/framework/treports/integratedprovider/v1/searchobjects` | GET | Lista de objetos de negócio |
| `/rest/api/framework/treports/integratedprovider/v1/schema/<id>` | GET | Colunas e parâmetros |
| `/rest/api/framework/treports/integratedprovider/v1/getdata/<id>` | POST | Dados. Corpo: `{"properties": ["A1_COD", ...], "parameters": {"UF": ["SP"]}}` |

O teste automático faz essas chamadas: `ferramentas/testes/verifica-ia.sh exemplos`.
