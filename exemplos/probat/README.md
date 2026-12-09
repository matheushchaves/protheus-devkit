# Testes unitários com PROBAT

O PROBAT é o motor de testes nativo do tlppCore. Ele roda testes escritos em TLPP contra o código do RPO, em TLPP ou ADVPL. Este exemplo tem um código pequeno e os testes dele.

| Pasta | Fonte | O que mostra |
|---|---|---|
| `src/` | `dkdesc.prw` | Função ADVPL (`U_DKDESC`): valor com desconto. Percentual fora de 0 a 100 gera erro |
| `src/` | `custom.devkit.probat.pedido.tlpp` | Classe TLPP `Pedido`: itens, total e desconto (usa `U_DKDESC`) |
| `test/` | `test_dkdesc.tlpp` | Teste em TLPP de código ADVPL, inclusive um erro esperado |
| `test/` | `test_pedido.tlpp` | Teste de classe, com `@Setup` antes de cada caso |

## Como rodar

1. Compile o código e os testes (Windows: `.ps1`):

   ```bash
   ferramentas/compila.sh exemplos/probat/src/* exemplos/probat/test/*
   ```

2. Rode os testes:

   ```bash
   ferramentas/testa-probat.sh exemplos/probat/test/test_dkdesc.tlpp exemplos/probat/test/test_pedido.tlpp
   ```

Sem argumento, o `testa-probat` roda todos os testes do RPO. Cada execução leva cerca de 30 s: quase todo o tempo é a busca dos testes no RPO. A saída tem uma linha por assert:

```text
ok    TEST_DKDESC.TLPP(63) TEST_DKDESC:DESCONTOSIMPLES
FALHA TEST_PEDIDO.TLPP(87) TEST_PEDIDO:ITEMVALIDO - obtido 20, esperado 21 (item valido entra no total)
ERRO  DKDESC.PRW(12) TEST_DKDESC:SEMDESCONTO - variable does not exist NVALOR
Resultado: 11 teste(s), 9 ok, 2 falha(s), 0 pulado(s)
```

`FALHA` é um assert com resultado errado. `ERRO` é um erro de execução, com o fonte e a linha em que ele aconteceu. O comando sai com código 1 se algum teste falhar ou se nenhum for encontrado.

## Como escrever um teste

```tlpp
#include "tlpp-core.th"
#include "totvs.ch"
#include "tlpp-probat.th"

namespace test.devkit.probat     // o PROBAT mostra como a pasta do teste

using namespace tlpp.probat      // asserts sem o prefixo tlpp.probat.

@TestFixture(owner='devkit', target='dkdesc.prw')
class test_dkdesc
    public method new() constructor

    @Test('desconto percentual simples')
    public method descontoSimples()
endclass

method new() class test_dkdesc
return self

method descontoSimples() class test_dkdesc
    assertEquals( U_DKDESC(200, 10), 180 )   // obtido, esperado
return .T.
```

### Anotações

| Anotação | Uso |
|---|---|
| `@TestFixture(...)` | Marca a classe (ou `User Function`) como teste. Propriedades: `owner`, `suite`, `target`, `priority`... |
| `@Test('descrição')` | Marca um método de teste. A descrição é obrigatória |
| `@Setup()` / `@TearDown()` | Rodam antes / depois de cada `@Test` |
| `@OneTimeSetUp()` / `@OneTimeTearDown()` | Rodam uma vez, antes / depois de todos os testes da classe |

### Asserts mais usados

| Assert | Confere |
|---|---|
| `assertEquals(xObtido, xEsperado)` | Valores iguais |
| `assertTrue(lValor)` / `assertFalse(lValor)` | Lógico `.T.` / `.F.` |
| `assertHasErrorLog("instrução", "erro esperado")` | A instrução (em texto) gera erro com essa mensagem |

O catálogo completo está no repositório oficial (abaixo).

## Regras

- O teste é sempre TLPP (`.tlpp`). O código testado pode ser ADVPL.
- Use classe com `@TestFixture`. `User Function` também serve. Nunca use `Function`, mesmo que os exemplos oficiais usem `function U_...`.
- A descrição do `@Test` vai sem acentos e com poucos números. O PROBAT valida e acusa `invalid character found` ou `exceeded tolerance for numeric in description string`.
- Arquivo `test_<nome>.tlpp` numa pasta `test/`, separado do código de `src/`.
- Compile o código e os testes antes de rodar. Teste sem o código compilado dá `ERRO ... cannot find function`.
- Verificado na release 2510 (tlppCore 01.05.12). O `includes/tlpp-probat.th` veio do `tlpp.rpo` dessa release.

## Referências

- Exemplos e documentação oficiais da TOTVS (licença MIT): [totvs/tlpp-probat-samples](https://github.com/totvs/tlpp-probat-samples)
- TDN: [PROBAT](https://tdn.totvs.com/display/tec/PROBAT)
