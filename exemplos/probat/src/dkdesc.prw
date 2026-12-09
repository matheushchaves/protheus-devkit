#include "totvs.ch"

/*/{Protheus.doc} DKDESC
Valor com desconto percentual, arredondado em duas casas decimais.

Exemplo do protheus-devkit (exemplos/probat): código ADVPL testado por um teste
em TLPP (exemplos/probat/test/test_dkdesc.tlpp). Percentual fora de 0 a 100 gera erro.

@type function
@author protheus-devkit
@since 09/12/2026
@param nValor, numeric, valor original
@param nPerc, numeric, percentual de desconto, de 0 a 100
@return numeric, valor com desconto, com duas casas decimais
/*/
User Function DKDESC(nValor, nPerc)
    Local nResultado := 0

    If nPerc < 0 .Or. nPerc > 100
        UserException("Percentual deve estar entre 0 e 100")
    EndIf

    nResultado := Round(nValor * (1 - nPerc / 100), 2)
Return nResultado
