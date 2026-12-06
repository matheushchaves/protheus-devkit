# Frente 5B: analisador de código oficial no devkit — design

Data: 2026-12-06 · Tamanho: pequeno · Status: implementado

## Intenção

A TOTVS publica um analisador de código ADVPL/TLPP com as regras SonarQube dela (`totvsengpro/advpl-tlpp-code-analyzer`). O objetivo é que agentes de IA e pessoas analisem os fontes antes de compilar, com uma saída curta e fácil de corrigir, igual à do `compila`.

## Objetivos

1. `ferramentas/analisa.sh` e `ferramentas/analisa.ps1` analisam fontes e pastas.
2. Saída `fonte(linha) SEVERIDADE REGRA mensagem`, com o caminho que o usuário passou.
3. Código de saída 1 quando há `ERROR` (mesma regra da imagem), 2 para uso errado.
4. `AGENTS.md` põe a análise no ciclo de trabalho, antes da compilação.

## Não objetivos

- Servidor SonarQube ou painel de qualidade.
- Configuração própria de regras (`breakList`, `ignoreList`). Fica com o padrão da imagem.
- Workflow de CI no próprio devkit (o README mostra o comando para CI).

## Restrições (fatos verificados)

- Imagem só `linux/amd64`, cerca de 465 MB. Tag fixada: `5472433` (abril de 2026, analisador 2.0.9).
- O `entrypoint.sh` da imagem lê `/tmp`, procura `*.pr?`, `*.ppo` e `*.tlpp` em todas as subpastas e copia tudo para uma pasta só (`/bin/src`). Dois fontes com o mesmo nome se sobrescrevem.
- Os `.ch`/`.th` achados em `/tmp` entram como includes. A imagem já traz 161 includes padrão (`totvs.ch`, `tlpp-core.th`, Smart View...), que têm prioridade.
- O resultado vai para `/bin/output/output.json` (um item vazio para fonte sem apontamento). O `output.py` da imagem sai com 1 só para `ERROR` e ignora `CA1001-2`, `CA2053` e `CS1000`.
- A JVM deixa `hsperfdata_root` em `/tmp`.
- No Mac (QEMU), cada chamada leva de 10 a 22 s com fontes pequenos e cerca de 50 s com o `TIDev.prw` (7 mil linhas).
- Exemplos medidos: `ConOut` → `WARN CA1004`; erro de sintaxe → `ERROR CA0000`. `IIF` e SQL concatenado não foram apontados nesta versão.

## Decisões

- **Pasta de trabalho em `ferramentas/.analisa/`** (ignorada pelo git), não no `/tmp` do sistema: Colima e Lima só compartilham a pasta do usuário com o Docker. Os fontes são copiados; os originais nunca mudam.
- **Formatação dentro do container**, com o `python3` da imagem (`ferramentas/lib/analisa-formata.py`). Assim o `.sh` e o `.ps1` usam o mesmo formatador, sem `jq` nem Python na máquina.
- **O código de saída vem do `entrypoint.sh` oficial.** O formatador só repete a lista de regras ignoradas para a exibição.
- **Nomes repetidos são recusados** (código 2), porque a imagem junta tudo numa pasta só. O mesmo arquivo passado duas vezes conta uma vez.
- **Fonte avulso leva os `.ch`/`.th` da mesma pasta**, para achar os includes do projeto.
- **`node_modules` e `.git` ficam de fora** na leitura de pastas (projetos PO UI).
- **Comando do container numa linha só**, porque um checkout com CRLF no Windows quebraria um script de várias linhas no bash.
- **Tag em `ferramentas/ia.env`** (`ANALISADOR_TAG`), junto das outras versões. A imagem é baixada no primeiro uso.

## Verificação (aceite)

`ferramentas/testes/verifica-ia.sh analisa`, em bash e com `PWSH=<pwsh>`:

1. Pasta com espaço e subpasta: `ERROR CA0000` com fonte e linha, `WARN CA1004` da subpasta, resumo com 3 fontes, código 1.
2. Só `WARN`: código 0.
3. Os fontes não mudam, e a pasta de trabalho é apagada.
4. Nomes repetidos e arquivo inexistente: código 2.
