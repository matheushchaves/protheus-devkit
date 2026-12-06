# Frente 5C: TIR em Docker — plano

Spec: `docs/superpowers/specs/2026-12-06-tir-docker-design.md`

- [x] 1. Baixar `totvsengpro/tir:2.14.13` e ver o conteúdo (Python, Firefox, onde o TIR lê o `config.json`).
- [x] 2. Rodar um teste de fumaça à mão na rede do compose. Descobrir que a 2510 exige `POUILogin`.
- [x] 3. Escrever `ferramentas/lib/testa-tir-roda.py` (roda no container: `config.json`, senha mascarada, código de saída).
- [x] 4. Escrever `ferramentas/testa-tir.sh` e `ferramentas/testa-tir.ps1`. Fixar `TIR_TAG` em `ferramentas/ia.env`; ignorar `ferramentas/.testa-tir/`.
- [x] 5. Escrever os testes em `ferramentas/testes/tir/` (config, falha proposital, fumaça com `MATA010`) e o `caso_tir` do `verifica-ia.sh`.
- [x] 6. Rodar `verifica-ia.sh tir`: 8 ok em bash e 8 ok em pwsh 7.
- [x] 7. Documentar: README (seção "Testes de interface com TIR", estrutura, tabela) e `AGENTS.md` (passo 6 do ciclo).
