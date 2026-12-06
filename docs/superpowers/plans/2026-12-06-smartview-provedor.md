# Frente 5D: provedor do Smart View em TLPP — plano

Spec: `docs/superpowers/specs/2026-12-06-smartview-provedor-design.md`

- [x] 1. Levantar a API do `IntegratedProvider` (include descompactado, exemplos públicos) e as rotas REST (`searchobjects`, `schema`, `getdata`).
- [x] 2. Escrever o provedor de clientes (`SA1`) e passar no analisador.
- [x] 3. Atualizar os includes do Smart View em `includes/` (a anotação antiga não tinha `team`, `tables`...).
- [x] 4. Testar o caminho dos dados com uma variante temporária sobre a `SN0`. Corrigir a primeira linha vazia (`DbSkip(0)`).
- [x] 5. Compilar a versão final e conferir esquema e `getdata` pelo REST.
- [x] 6. Escrever o README do exemplo e o caso `exemplos` do `verifica-ia.sh`: 7 ok em bash.
- [x] 7. Rodar o caso `exemplos` com pwsh 7: 7 ok.
- [x] 8. Atualizar README da raiz e `AGENTS.md`.
