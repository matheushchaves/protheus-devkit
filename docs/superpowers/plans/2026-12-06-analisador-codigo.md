# Frente 5B: analisador de código — plano

Spec: `docs/superpowers/specs/2026-12-06-analisador-codigo-design.md`

- [x] 1. Baixar `totvsengpro/advpl-tlpp-code-analyzer:5472433` e medir o comportamento (entrada, includes, saída, código de saída, tempo no Mac).
- [x] 2. Fixar a tag em `ferramentas/ia.env` (`ANALISADOR_TAG`) e ignorar `ferramentas/.analisa/` no git.
- [x] 3. Escrever o teste `caso_analisa` em `ferramentas/testes/verifica-ia.sh` e o fonte `ferramentas/testes/fontes/aviso.prw` (WARN CA1004).
- [x] 4. Escrever `ferramentas/lib/analisa-formata.py` (roda no container).
- [x] 5. Escrever `ferramentas/analisa.sh` (bash 3.2 do macOS) e `ferramentas/analisa.ps1` (PowerShell 5.1 e 7).
- [x] 6. Rodar o teste: 9 ok em bash e 9 ok em pwsh 7.
- [x] 7. Documentar: `AGENTS.md` (passo "Analise" no ciclo de trabalho) e README (estrutura, tabela de ferramentas, uso em CI).
