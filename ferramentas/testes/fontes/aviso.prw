#Include 'totvs.ch'

// Fonte de teste do verifica-ia: compila, mas o analisador aponta WARN CA1004 (ConOut).
User Function DKAVISO()
    Local cMsg := 'ok'
    ConOut(cMsg)
Return cMsg
