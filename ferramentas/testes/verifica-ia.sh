#!/usr/bin/env bash
# Verifica os recursos de IA do protheus-devkit contra o ambiente Docker local.
#
# Uso: ferramentas/testes/verifica-ia.sh [prepara] [compila] [sql] [logs] [mcp] [analisa] [ps1] [lib] [tir] [exemplos] [probat] [smartview]
#      (sem argumentos, roda todos menos tir, que é lento, exemplos e probat, que reiniciam o appserver,
#      e smartview, que exige o perfil do Smart View)
# Com PWSH=<caminho do pwsh>, testa os scripts .ps1 em vez dos .sh.
#
# Pré-requisitos: ambiente no ar (./start.sh) e, se o admin tiver senha, .env.local preenchido.

set -uo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RAIZ="$(cd "$AQUI/../.." && pwd)"
FALHAS=0
PASSOS=0
PADRAO_ERRO='THREAD ERROR|\[ERROR\]|\[FATAL\]|Error - '

ok() { PASSOS=$((PASSOS + 1)); echo "  ok    - $*"; }
falha() { FALHAS=$((FALHAS + 1)); echo "  FALHA - $*"; }
checa() { local descricao="$1"; shift; if "$@"; then ok "$descricao"; else falha "$descricao"; fi; }

# --opcao-longa vira -OpcaoLonga no PowerShell.
ps_arg() {
    if [[ "$1" != --* ]]; then echo "$1"; return; fi
    local resto="${1#--}" resultado="" parte
    local IFS=-
    for parte in $resto; do
        resultado="$resultado$(printf '%s' "${parte:0:1}" | tr '[:lower:]' '[:upper:]')${parte:1}"
    done
    echo "-$resultado"
}

ferramenta() {
    local nome="$1"; shift
    if [[ -n "${PWSH:-}" ]]; then
        local args=() x
        for x in "$@"; do args+=("$(ps_arg "$x")"); done
        "$PWSH" -NoProfile -File "$RAIZ/ferramentas/$nome.ps1" ${args[@]+"${args[@]}"}
    else
        "$RAIZ/ferramentas/$nome.sh" "$@"
    fi
}

# Executa com limite de tempo (sem depender do 'timeout' do coreutils).
com_limite() { perl -e 'alarm shift; exec @ARGV' "$@"; }

caso_prepara() {
    echo "== prepara-ia"
    local minha="$RAIZ/.claude/skills/minha-skill-de-teste"
    mkdir -p "$minha" && echo "teste" > "$minha/SKILL.md"
    checa "prepara-ia termina sem erro" ferramenta prepara-ia
    checa "skill oficial em .claude/skills" test -f "$RAIZ/.claude/skills/mvc-generator/SKILL.md"
    checa "skill oficial em .agents/skills" test -f "$RAIZ/.agents/skills/mvc-generator/SKILL.md"
    checa "referências compartilhadas copiadas" test -f "$RAIZ/.claude/skills/references/sonarqube-rules-reference.md"
    checa "AGENTS.md oficial em .agents/totvs" test -f "$RAIZ/.agents/totvs/AGENTS.md"
    checa "superpowers não instaladas por padrão" test ! -e "$RAIZ/.claude/skills/brainstorming"
    checa "prepara-ia de novo (idempotente)" ferramenta prepara-ia
    checa "skill do usuário preservada" test -f "$minha/SKILL.md"
    rm -rf "$minha"
    local advpls
    advpls="$(source "$RAIZ/ferramentas/lib/comum.sh" && caminho_advpls)"
    checa "advpls instalado e executável" "$advpls" --version
}

caso_compila() {
    echo "== compila"
    local senha_falsa="verifica-ia-senha-falsa-7Qz"
    local dir saida="$RAIZ/.agents/verifica-compila.log"
    dir="$(mktemp -d "${TMPDIR:-/tmp}/devkit teste.XXXX")"
    mkdir -p "$dir/tmp" "$(dirname "$saida")"
    cp "$AQUI/fontes/"*.prw "$AQUI/fontes/"*.html "$dir/"
    : > "$saida"

    TMPDIR="$dir/tmp" ferramenta compila --sem-reinicio "$dir/ok.prw" >> "$saida" 2>&1
    checa "fonte válido compila (pasta com espaço)" test $? -eq 0

    (cd "$dir" && TMPDIR="$dir/tmp" ferramenta compila --sem-reinicio ok.prw) >> "$saida" 2>&1
    checa "caminho relativo compila" test $? -eq 0

    local antes
    antes="$(TMPDIR="$dir/tmp" ferramenta compila --sem-reinicio "$dir/erro.prw" 2>&1)"
    local rc=$?
    printf '%s\n' "$antes" >> "$saida"
    checa "fonte com erro falha" test $rc -ne 0
    checa "erro cita o fonte e a linha" grep -qiE "erro\.prw\([0-9]+\)" <<< "$antes"

    TMPDIR="$dir/tmp" ferramenta compila --sem-reinicio "$dir/utf8.prw" >> "$saida" 2>&1
    checa "fonte UTF-8 compila" test $? -eq 0
    checa "fonte UTF-8 virou CP1252" bash -c 'iconv -f utf-8 -t utf-8 "$1" >/dev/null 2>&1 && exit 1; iconv -f cp1252 -t utf-8 "$1" | grep -q "Atenção: ação"' _ "$dir/utf8.prw"

    local md5_antes md5_depois
    md5_antes="$(cksum < "$dir/utf8.prw")"
    TMPDIR="$dir/tmp" ferramenta compila --sem-reinicio "$dir/utf8.prw" >> "$saida" 2>&1
    md5_depois="$(cksum < "$dir/utf8.prw")"
    checa "fonte já em CP1252 não é convertido de novo" test "$md5_antes" = "$md5_depois"

    local recurso_antes recurso_saida
    recurso_antes="$(cksum < "$dir/dk-recurso.html")"
    recurso_saida="$(TMPDIR="$dir/tmp" ferramenta compila --sem-reinicio "$dir/dk-recurso.html" 2>&1)"
    printf '%s\n' "$recurso_saida" >> "$saida"
    checa "recurso (.html) não é convertido" bash -c '[[ "$1" == "$(cksum < "$2")" ]] && ! grep -q "Convertido" <<< "$3"' _ "$recurso_antes" "$dir/dk-recurso.html" "$recurso_saida"

    local errada
    errada="$(PROTHEUS_PASSWORD="$senha_falsa" TMPDIR="$dir/tmp" ferramenta compila --sem-reinicio "$dir/ok.prw" 2>&1)"
    rc=$?
    printf '%s\n' "$errada" >> "$saida"
    checa "senha errada falha" test $rc -ne 0
    checa "senha errada explica o motivo" grep -qi "autentica" <<< "$errada"

    # Includes TLPP da 2510: title no @Get, 3 interfaces, tlpp-doc.th e tlpp-i18n.th.
    # Antes do "compila com reinício": compilar e remover do RPO derrubam o login do WebApp.
    cp "$AQUI/fontes/dkincl.tlpp" "$dir/"
    local incl
    incl="$(TMPDIR="$dir/tmp" ferramenta compila --sem-reinicio "$dir/dkincl.tlpp" 2>&1)"
    rc=$?
    printf '%s\n' "$incl" >> "$saida"
    checa "fonte com os includes TLPP da 2510 compila" test $rc -eq 0
    (source "$RAIZ/ferramentas/lib/comum.sh" && carregar_credenciais && TMPDIR="$dir/tmp" remover_do_rpo dkincl.tlpp) >> "$saida" 2>&1
    checa "fonte dos includes removido do RPO" test $? -eq 0

    TMPDIR="$dir/tmp" ferramenta compila "$dir/ok.prw" >> "$saida" 2>&1
    checa "compila com reinício termina sem erro" test $? -eq 0
    checa "REST responde depois do reinício automático" bash -c 'curl -s -m 10 -o /dev/null -w "%{http_code}" http://localhost:8081/rest/healthcheck | grep -q 200'

    checa "senha nunca aparece na saída" bash -c '! grep -qF -- "$1" "$2"' _ "$senha_falsa" "$saida"
    checa "nenhum .ini sobra no temporário" test -z "$(find "$dir/tmp" -name '*.ini' 2>/dev/null)"
    checa "termina com o appserver reiniciado depois do último build (login do WebApp no ar)" reiniciado_depois_do_build
    rm -rf "$dir" "$saida"
}

# Um build (compilação ou remoção do RPO) derruba o login em PO UI do WebApp (/app-root na porta 1234)
# até o appserver reiniciar. Confere no console.log se o último start veio depois do último build.
reiniciado_depois_do_build() {
    (cd "$RAIZ" && docker compose exec -T appserver \
        awk '/Using ini file/ { s = NR } /Start Build/ { b = NR } END { exit !(s > b) }' /opt/totvs/appserver/console.log)
}

caso_sql() {
    echo "== sql"
    local out
    out="$(ferramenta sql "select x2_chave from sx2 where d_e_l_e_t_ = ' ' and x2_chave = 'SA1'" 2>&1)"
    checa "consulta sem sufixo (sx2) devolve SA1" grep -q "SA1" <<< "$out"
    ferramenta sql "update sx2990 set x2_nome = x2_nome where 1 = 0" >/dev/null 2>&1
    checa "escrita é bloqueada (somente leitura)" test $? -ne 0
    out="$(ferramenta sql "select table_schema from information_schema.views where table_name = 'sx3'" 2>&1)"
    checa "view sx3 só existe no schema dic" bash -c 'grep -q "dic" <<< "$1" && ! grep -qw "public" <<< "$1"' _ "$out"
    # A senha cifrada do dbaccess.ini não é UTF-8. Regravar o arquivo como texto troca os bytes por U+FFFD (EF BF BD).
    checa "dbaccess.ini com a senha cifrada intacta" bash -c '! LC_ALL=C grep -q $'"'"'\xef\xbf\xbd'"'"' "$1"' _ "$RAIZ/dbaccess.ini"
}

caso_logs() {
    echo "== logs"
    local out n
    out="$(ferramenta logs --linhas 5 2>&1)"
    checa "logs --linhas 5 termina sem erro" test $? -eq 0
    n="$(grep -c . <<< "$out")"
    checa "logs --linhas 5 mostra de 1 a 5 linhas" test "$n" -ge 1 -a "$n" -le 5
    out="$(ferramenta logs --erros --linhas 500000 2>&1)"
    checa "logs --erros encontra erros" grep -qE "$PADRAO_ERRO" <<< "$out"
    primeira_linha_e_erro() {
        local primeira
        primeira="$(grep -v '^--$' <<< "$out" | grep -m1 . || true)"
        grep -qE "$PADRAO_ERRO" <<< "$primeira"
    }
    checa "logs --erros começa por uma linha de erro" primeira_linha_e_erro
}

caso_mcp() {
    echo "== mcp e VS Code"
    local f
    for f in .mcp.json .vscode/mcp.json .vscode/settings.json .vscode/extensions.json; do
        checa "$f é JSON válido" node -e 'JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))' "$RAIZ/$f"
    done
    local cmd
    cmd="$(node -e 'const s=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8")).mcpServers["po-ui"]; console.log([s.command, ...s.args].join("\n"))' "$RAIZ/.mcp.json")"
    local partes=()
    while IFS= read -r f; do partes+=("$f"); done <<< "$cmd"
    local resposta
    resposta="$(printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"verifica-ia","version":"1"}}}' \
        | com_limite 90 "${partes[@]}" 2>/dev/null | head -1)"
    checa "MCP po-ui responde ao initialize" grep -q '"serverInfo"' <<< "$resposta"
}

caso_analisa() {
    echo "== analisa"
    local dir pasta saida codigo antes
    dir="$(mktemp -d "${TMPDIR:-/tmp}/devkit teste.XXXX")"
    pasta="$dir/pasta com espaço"
    mkdir -p "$pasta/sub" "$dir/outra"
    cp "$AQUI/fontes/ok.prw" "$AQUI/fontes/erro.prw" "$pasta/"
    cp "$AQUI/fontes/aviso.prw" "$pasta/sub/"
    cp "$AQUI/fontes/ok.prw" "$dir/outra/"
    antes="$(cat "$pasta/"*.prw "$pasta/sub/"*.prw | cksum)"

    saida="$(cd "$dir" && ferramenta analisa "pasta com espaço" 2>&1)"
    codigo=$?
    checa "pasta com ERROR sai com código 1" test $codigo -eq 1
    checa "ERROR cita fonte, linha e regra" grep -qF "pasta com espaço/erro.prw(5) ERROR CA0000" <<< "$saida"
    checa "WARN da subpasta aparece" grep -qE "pasta com espaço/sub/aviso\.prw\([0-9]+\) WARN CA1004" <<< "$saida"
    checa "resumo conta os 3 fontes" grep -qF "Resumo: 3 fonte(s)" <<< "$saida"

    ferramenta analisa "$pasta/ok.prw" "$pasta/sub/aviso.prw" >/dev/null 2>&1
    checa "só WARN sai com código 0" test $? -eq 0
    checa "fontes não mudaram" test "$antes" = "$(cat "$pasta/"*.prw "$pasta/sub/"*.prw | cksum)"
    checa "pasta de trabalho apagada" test ! -e "$RAIZ/ferramentas/.analisa"

    ferramenta analisa "$pasta" "$dir/outra" >/dev/null 2>&1
    checa "nomes repetidos recusados (código 2)" test $? -eq 2
    ferramenta analisa "$dir/nada.prw" >/dev/null 2>&1
    checa "arquivo inexistente recusado (código 2)" test $? -eq 2

    # A imagem do analisador não traz o tlpp-probat.th: o analisa leva os .th do devkit.
    cp "$AQUI/fontes/probat/test_devkit_ok.tlpp" "$dir/"
    ferramenta analisa "$dir/test_devkit_ok.tlpp" >/dev/null 2>&1
    checa "teste PROBAT (tlpp-probat.th) sem ERROR" test $? -eq 0

    # A imagem traz includes TLPP de fevereiro de 2025: o analisa usa os do devkit no lugar.
    cp "$AQUI/fontes/dkincl.tlpp" "$dir/"
    saida="$(ferramenta analisa "$dir/dkincl.tlpp" 2>&1)"
    codigo=$?
    checa "fonte com os includes TLPP da 2510 sem ERROR" test $codigo -eq 0
    [[ $codigo -eq 0 ]] || printf '%s\n' "$saida" | tail -5
    rm -rf "$dir"
}

# Funções de ferramentas/lib/comum.sh com um advpls falso (não precisa do ambiente).
caso_lib() {
    echo "== lib (comum.sh)"
    local dir saida
    dir="$(mktemp -d "${TMPDIR:-/tmp}/devkit teste.XXXX")"
    mkdir -p "$dir/tmp"
    cat > "$dir/advpls" <<'EOS'
#!/bin/sh
echo x >> "$(dirname "$0")/chamadas"
case "$ADVPLS_FALSO" in
    ocupado) echo "[ERROR] Authentication error: Server returned a non numeric value. See AppServer log console for details." ;;
    senha) echo "[ERROR] Authentication error: Could not authenticate. Invalid user and/or password." ;;
esac
exit 255
EOS
    chmod +x "$dir/advpls"
    # Chamador com set -e, como os scripts de ferramentas/.
    remover() {
        rm -f "$dir/chamadas"
        (set -euo pipefail
         source "$RAIZ/ferramentas/lib/comum.sh"
         caminho_advpls() { echo "$dir/advpls"; }
         PROTHEUS_USER=admin PROTHEUS_PASSWORD=senha-falsa TMPDIR="$dir/tmp" ADVPLS_FALSO="$1" remover_do_rpo x.tlpp) 2>&1
    }
    saida="$(remover senha)"
    checa "remover_do_rpo com set -e no chamador: explica a falha" grep -q "Não foi possível remover do RPO" <<< "$saida"
    checa "senha errada: uma tentativa só" test "$(wc -l < "$dir/chamadas" | tr -d ' ')" = 1
    saida="$(remover ocupado)"
    checa "appserver ocupado: tenta 3 vezes" test "$(wc -l < "$dir/chamadas" | tr -d ' ')" = 3
    checa "roteiro com a senha não sobra no temporário" test -z "$(ls -A "$dir/tmp")"
    rm -rf "$dir"
}

# Os .ps1 com acento precisam de BOM: sem ele, o Windows PowerShell 5.1 lê o arquivo como ANSI e quebra os acentos.
caso_ps1() {
    echo "== ps1 (encoding)"
    local f sem_bom=()
    while IFS= read -r f; do
        LC_ALL=C grep -q '[^[:print:][:space:]]' "$RAIZ/$f" || continue
        [[ "$(head -c 3 "$RAIZ/$f" | od -An -tx1 | tr -d ' \n')" == efbbbf ]] || sem_bom+=("$f")
    done < <(git -C "$RAIZ" ls-files '*.ps1')
    checa "todo .ps1 com acento tem BOM (Windows PowerShell 5.1)" test ${#sem_bom[@]} -eq 0
    if (( ${#sem_bom[@]} > 0 )); then printf '          sem BOM: %s\n' "${sem_bom[@]}"; fi
}

# Só roda pedido pelo nome: compila os exemplos e reinicia o appserver.
caso_exemplos() {
    echo "== exemplos"
    local fonte="$RAIZ/exemplos/smartview-provedor/custom.devkit.smartview.clientes.tlpp"
    local api="http://localhost:8081/rest/api/framework/treports/integratedprovider/v1"
    local id="custom.devkit.smartview.clientes" usuario senha token resposta
    ferramenta analisa "$fonte" >/dev/null 2>&1
    checa "provedor Smart View sem ERROR no analisador" test $? -eq 0
    ferramenta compila "$fonte" >/dev/null 2>&1
    checa "provedor Smart View compila" test $? -eq 0

    usuario="$(source "$RAIZ/ferramentas/lib/comum.sh" && carregar_credenciais && printf '%s' "$PROTHEUS_USER")"
    senha="$(source "$RAIZ/ferramentas/lib/comum.sh" && carregar_credenciais && printf '%s' "$PROTHEUS_PASSWORD")"
    token="$(curl -s -m 120 -X POST -K - "http://localhost:8081/rest/api/oauth2/v1/token?grant_type=password" \
        <<< "header = \"username: $usuario\"
header = \"password: $senha\"" | sed -n 's/.*"access_token": *"\([^"]*\)".*/\1/p')"
    checa "token OAuth2 do Protheus" test -n "$token"
    rest() { curl -s -m 300 -K - "$@" <<< "header = \"Authorization: Bearer $token\""; }

    checa "objeto na lista do Smart View" grep -qF "\"name\":\"$id\"" <<< "$(rest "$api/searchobjects")"
    resposta="$(rest "$api/schema/$id")"
    checa "esquema com as 7 colunas" test "$(grep -o '"realName":"A1_[A-Z]*"' <<< "$resposta" | wc -l | tr -d ' ')" = 7
    checa "esquema com o parâmetro UF" grep -qF '"name":"UF"' <<< "$resposta"
    resposta="$(rest -X POST -H 'Content-Type: application/json' -w '\n%{http_code}' \
        -d '{"properties":["A1_COD","A1_NOME","A1_EST"],"parameters":{"UF":["SP"]}}' "$api/getdata/$id")"
    checa "getdata responde 200 com a lista de dados" bash -c '[[ "$(tail -1 <<< "$1")" == 200 ]] && grep -q "\"data\"" <<< "$1"' _ "$resposta"
}

# Só roda pedido pelo nome: o teste com navegador leva minutos (no Mac, emulado).
caso_tir() {
    echo "== testa-tir"
    local testes="$AQUI/tir" senha_falsa="verifica-tir-senha-falsa-3Wd" saida
    saida="$(PROTHEUS_PASSWORD="$senha_falsa" ferramenta testa-tir "$testes/DKCONFIGTESTSUITE.py" 2>&1)"
    checa "teste sem navegador passa" test $? -eq 0
    checa "config.json com o endereço do devkit" grep -qF "URL=http://appserver:1234/webapp/" <<< "$saida"
    checa "senha mascarada na saída" grep -qF "SENHA=***" <<< "$saida"
    checa "senha nunca aparece na saída" bash -c '! grep -qF -- "$1" <<< "$2"' _ "$senha_falsa" "$saida"

    ferramenta testa-tir "$testes/DKFALHATESTSUITE.py" >/dev/null 2>&1
    checa "falha no runner do TESTSUITE sai com código 1" test $? -eq 1
    ferramenta testa-tir "$testes/nada.py" >/dev/null 2>&1
    checa "arquivo inexistente recusado (código 2)" test $? -eq 2

    saida="$(ferramenta testa-tir "$testes/DKSMOKETESTCASE.py" 2>&1)"
    checa "login no WebApp e abertura do MATA010" test $? -eq 0
    checa "log do TIR gravado" bash -c 'find "$1/ferramentas/.testa-tir/log" -type f | grep -q .' _ "$RAIZ"
}

# Só roda pedido pelo nome: compila testes PROBAT, roda o testa-probat e reinicia o appserver.
caso_probat() {
    echo "== testa-probat"
    local dir saida codigo
    no_appserver() { (source "$RAIZ/ferramentas/lib/comum.sh" && definir_compose && "${COMPOSE[@]}" exec -T appserver "$@"); }
    dir="$(mktemp -d "${TMPDIR:-/tmp}/devkit teste.XXXX")"
    cp "$AQUI/fontes/probat/"*.tlpp "$dir/"

    ferramenta analisa "$RAIZ/exemplos/probat" >/dev/null 2>&1
    checa "exemplo PROBAT sem ERROR no analisador" test $? -eq 0
    ferramenta compila --sem-reinicio "$RAIZ"/exemplos/probat/src/* "$RAIZ"/exemplos/probat/test/* >/dev/null 2>&1
    checa "exemplo PROBAT compila" test $? -eq 0
    saida="$(ferramenta testa-probat test_dkdesc.tlpp test_pedido.tlpp 2>&1)"; codigo=$?
    checa "testes do exemplo passam (código 0)" bash -c '[[ $1 -eq 0 ]] && grep -q " 0 falha(s)" <<< "$2"' _ $codigo "$saida"

    ferramenta compila --sem-reinicio "$dir/test_devkit_falha.tlpp" "$dir/test_devkit_ok.tlpp" >/dev/null 2>&1
    checa "testes de verificação compilam" test $? -eq 0
    saida="$(ferramenta testa-probat "$dir/test_devkit_falha.tlpp" 2>&1)"; codigo=$?
    checa "teste com falha sai com código 1" test $codigo -eq 1
    checa "FALHA mostra obtido e esperado" grep -qE '^FALHA TEST_DEVKIT_FALHA\.TLPP\([0-9]+\) .* - obtido 4, esperado 5' <<< "$saida"
    checa "ERRO mostra o fonte e a linha do teste" grep -qE '^ERRO  TEST_DEVKIT_FALHA\.TLPP\([0-9]+\) .*U_DKNAOEXISTE' <<< "$saida"
    saida="$(ferramenta testa-probat TEST_DEVKIT_OK.TLPP "$dir/test_devkit_falha.tlpp" 2>&1)"
    checa "vários fontes numa chamada (e nome em maiúsculas)" bash -c 'grep -q "TEST_DEVKIT_OK.TLPP" <<< "$1" && grep -q "TEST_DEVKIT_FALHA.TLPP" <<< "$1"' _ "$saida"
    saida="$(ferramenta testa-probat TEST_DEVKIT_OK.TLPP test_nao_compilado.tlpp 2>&1)"; codigo=$?
    checa "vários fontes com um não compilado: código 1 e aviso do fonte" bash -c '[[ $1 -eq 1 ]] && grep -q "Nenhum teste encontrado em test_nao_compilado.tlpp" <<< "$2"' _ $codigo "$saida"

    no_appserver sh -c 'printf "<testsuites tests=\"9\" ok=\"9\" failures=\"0\" skipped=\"0\"></testsuites>" > /opt/totvs/protheus/protheus_data/system/devkit_probat.xml'
    saida="$(ferramenta testa-probat test_nao_compilado.tlpp 2>&1)"; codigo=$?
    checa "fonte não compilado: código 1, sem usar XML velho" bash -c '[[ $1 -eq 1 ]] && grep -q "Nenhum teste encontrado" <<< "$2"' _ $codigo "$saida"
    ferramenta testa-probat "$dir/x.prw" >/dev/null 2>&1
    checa "argumento que não é .tlpp: código 2" test $? -eq 2
    no_appserver mkdir -p /tmp/devkit-probat/trava
    saida="$(ferramenta testa-probat 2>&1)"; codigo=$?
    checa "trava ocupada: código 1 e como liberar" bash -c '[[ $1 -eq 1 ]] && grep -q "rm -rf /tmp/devkit-probat/trava" <<< "$2" && grep -q "raiz do repositório" <<< "$2"' _ $codigo "$saida"
    no_appserver rm -rf /tmp/devkit-probat/trava
    no_appserver sh -c 'mkdir -p /tmp/devkit-probat/trava && echo 999999 > /tmp/devkit-probat/trava/pid'
    saida="$(ferramenta testa-probat TEST_DEVKIT_OK.TLPP 2>&1)"; codigo=$?
    checa "trava esquecida (PID morto) é retomada" bash -c '[[ $1 -eq 0 ]] && grep -q "trava esquecida" <<< "$2"' _ $codigo "$saida"
    local pid_host i
    ferramenta testa-probat TEST_DEVKIT_OK.TLPP >/dev/null 2>&1 &
    pid_host=$!
    for i in $(seq 1 60); do no_appserver pgrep -f 'appsrvlinu[x].*appserver_probat' >/dev/null 2>&1 && break; sleep 1; done
    kill -INT "$pid_host" 2>/dev/null; wait "$pid_host" 2>/dev/null
    for i in $(seq 1 45); do no_appserver pgrep -f 'appsrvlinu[x].*appserver_probat' >/dev/null 2>&1 || break; sleep 1; done
    no_appserver sh -c '! pgrep -f "appsrvlinu[x].*appserver_probat" >/dev/null && test ! -e /tmp/devkit-probat/trava'
    checa "interrompido (Ctrl+C): o PROBAT para no container e a trava sai" test $? -eq 0
    no_appserver sh -c 'pkill -f "appsrvlinu[x].*appserver_probat"; rm -rf /tmp/devkit-probat/trava' >/dev/null 2>&1

    (source "$RAIZ/ferramentas/lib/comum.sh" && carregar_credenciais && remover_do_rpo test_devkit_falha.tlpp test_devkit_ok.tlpp) >/dev/null 2>&1
    checa "testes de verificação saem do RPO" test $? -eq 0
    ferramenta compila --sem-reinicio "$dir/test_devkit_ok.tlpp" >/dev/null 2>&1
    (source "$RAIZ/ferramentas/lib/comum.sh" && carregar_credenciais && remover_do_rpo test_devkit_ok.tlpp) >/dev/null 2>&1
    checa "remoção logo depois de compilar (appserver ocupado)" test $? -eq 0
    saida="$(ferramenta testa-probat 2>&1)"
    checa "todos os testes: nenhum resíduo da verificação" bash -c '! grep -qE "^(FALHA|ERRO) |TEST_DEVKIT" <<< "$1"' _ "$saida"
    (source "$RAIZ/ferramentas/lib/comum.sh" && reiniciar_appserver) >/dev/null 2>&1
    checa "appserver reiniciado (REST no ar)" test $? -eq 0
    rm -rf "$dir"
}

# Só roda pedido pelo nome (exige ./start.sh --com-smartview e o assistente concluído).
caso_smartview() {
    echo "== liga-smartview"
    local sv=http://localhost:7017 publico=http://smartview.localhost:7017
    if [[ "$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$sv/_/health/readiness")" != 200 ]]; then
        falha "Smart View fora do ar em $sv (suba com --com-smartview e conclua o assistente)"
        return
    fi
    local usuario senha
    usuario="$(source "$RAIZ/ferramentas/lib/comum.sh" && carregar_credenciais && printf '%s' "$PROTHEUS_USER")"
    senha="$(source "$RAIZ/ferramentas/lib/comum.sh" && carregar_credenciais && printf '%s' "$PROTHEUS_PASSWORD")"
    token_sv() {
        curl -s -m 120 -K - -X POST -H 'Content-Type: application/json' -d '{}' \
            "$sv/api/security/token?grant_type=password&issuer=TOTVS-ADVPL-FWJWT" \
            <<< "user = \"$usuario:$senha\"" | sed -n 's/.*"access_token":"\([^"]*\)".*/\1/p'
    }
    conectores() { curl -s -m 60 -K - "$sv/api/connectors/resources" <<< "header = \"Authorization: Bearer $(token_sv)\""; }
    url_no_protheus() {
        ferramenta sql "select app_value from sys_app_param where app_param = 'FWRMTREP_URLTREP' and d_e_l_e_t_ = ' '" 2>/dev/null \
            | sed -n '3p' | tr -d ' ' | base64 -d 2>/dev/null
    }

    # Estado "estragado": sem o conector do devkit e com outra URL pública no Protheus.
    local lista id
    lista="$(conectores)"
    for id in $(grep -o '{[^}]*"displayName":"Protheus devkit"[^}]*}' <<< "$lista" | sed -n 's/.*"id":"\([^"]*\)".*/\1/p'); do
        curl -s -m 60 -o /dev/null -K - -X DELETE "$sv/api/connectors/resources/$id" <<< "header = \"Authorization: Bearer $(token_sv)\""
    done
    checa "conector do devkit removido antes do teste" bash -c '! grep -q "\"displayName\":\"Protheus devkit\"" <<< "$1"' _ "$(conectores)"
    curl -s -m 120 -o /dev/null -K - -X POST -H 'Content-Type: application/json' \
        -d '{"smartViewPublicUri":"http://smartview:7017","smartViewHealthCheckUri":"http://smartview:7017/_/health/readiness"}' \
        http://localhost:8081/rest/.well-known/integrations/smartview <<< "user = \"$usuario:$senha\""
    checa "URL pública trocada antes do teste" test "$(url_no_protheus)" = "http://smartview:7017"

    local saida
    saida="$(ferramenta liga-smartview 2>&1)"
    checa "liga-smartview termina sem erro" test $? -eq 0
    checa "URL pública gravada no Protheus" test "$(url_no_protheus)" = "$publico"
    checa "um conector do devkit cadastrado" test "$(conectores | grep -o '"displayName":"Protheus devkit"' | wc -l | tr -d ' ')" = 1
    saida="$saida$(ferramenta liga-smartview 2>&1)"
    checa "liga-smartview de novo (idempotente)" test $? -eq 0
    checa "continua um conector só" test "$(conectores | grep -o '"displayName":"Protheus devkit"' | wc -l | tr -d ' ')" = 1

    local senha_falsa="verifica-sv-senha-falsa-9Kx" errada
    errada="$(PROTHEUS_PASSWORD="$senha_falsa" ferramenta liga-smartview 2>&1)"
    checa "senha errada falha" test $? -ne 0
    checa "senha nunca aparece na saída" bash -c '! grep -qF -- "$1" <<< "$2"' _ "$senha_falsa" "$saida$errada"
}

casos=("$@")
[[ ${#casos[@]} -eq 0 ]] && casos=(prepara compila sql logs mcp analisa ps1 lib)
for c in "${casos[@]}"; do
    case "$c" in
        prepara|compila|sql|logs|mcp|analisa|ps1|lib|tir|exemplos|probat|smartview) "caso_$c" ;;
        *) echo "Caso desconhecido: $c" >&2; exit 2 ;;
    esac
done
echo
echo "Resultado: $PASSOS ok, $FALHAS falha(s)${PWSH:+ (PowerShell: $PWSH)}"
[[ $FALHAS -eq 0 ]]
