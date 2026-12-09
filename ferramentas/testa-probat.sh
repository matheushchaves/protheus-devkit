#!/usr/bin/env bash
# Roda os testes unitários PROBAT (TLPP) já compilados no RPO do Docker local (macOS/Linux).
#
# Uso: ferramentas/testa-probat.sh [<teste.tlpp>...]
#
# - Sem argumento: todos os testes do RPO. Com argumentos: só os desses fontes (vale o nome do arquivo).
# - Compile o código e os testes antes, com ferramentas/compila.sh.
# - Uma linha por caso (ok, FALHA, ERRO, PULOU) e um resumo. Leva cerca de 30 s.
# - O resultado (XML) e a saída do appserver ficam em ferramentas/.testa-probat/ (trocados a cada execução).
# - Sai com código 1 se algum teste falhar ou se nenhum teste for encontrado.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/comum.sh"

SAIDA="$RAIZ/ferramentas/.testa-probat"
CONFIG="$RAIZ/config/appserver.ini"
PASTA_CONTAINER=/tmp/devkit-probat
TRAVA="$PASTA_CONTAINER/trava"
INI_NOME=appserver_probat.ini
XML_NOME=devkit_probat.xml
LIMITE_SEGUNDOS=600

ajuda() { sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

FONTES=()
for arg in "$@"; do
    case "$arg" in
        -h|--help) ajuda; exit 0 ;;
        -*) erro "Opção desconhecida: $arg"; exit 2 ;;
    esac
    nome="$(basename "$arg")"
    [[ "$nome" =~ \.[tT][lL][pP][pP]$ ]] || { erro "O teste PROBAT é um fonte .tlpp: $arg"; exit 2; }
    FONTES+=("$nome")
done

exigir_servico appserver
command -v node >/dev/null 2>&1 || { erro "Node.js não encontrado. Instale a versão LTS em https://nodejs.org e rode de novo."; exit 1; }

# Seção [nome] de um INI, sem diferenciar maiúsculas, até a próxima seção.
secao_ini() {
    awk -v alvo="[$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')]" '
        /^[[:space:]]*\[/ { cabecalho = tolower($0); gsub(/[[:space:]]/, "", cabecalho); dentro = (cabecalho == alvo) }
        dentro { print }' "$1"
}

AMBIENTE_INI="$(secao_ini "$CONFIG" "$APPSERVER_AMBIENTE")"
[[ -n "$AMBIENTE_INI" ]] || { erro "Seção [$APPSERVER_AMBIENTE] não encontrada em config/appserver.ini."; exit 1; }
ROOTPATH="$(awk -F= 'tolower($1) ~ /^[[:space:]]*rootpath[[:space:]]*$/ { sub(/^[^=]*=[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit }' <<< "$AMBIENTE_INI")"
[[ -n "$ROOTPATH" ]] || { erro "rootpath não encontrado na seção [$APPSERVER_AMBIENTE] de config/appserver.ini."; exit 1; }

TMP="$(mktemp -d "${TMPDIR:-/tmp}/devkit-probat.XXXXXX")"
TRAVA_MINHA=0
limpar() {
    rm -rf "$TMP"
    if [[ $TRAVA_MINHA -eq 1 ]]; then
        # Também para o appserver dos testes, se ainda estiver rodando (Ctrl+C).
        "${COMPOSE[@]}" exec -T appserver sh "$PASTA_CONTAINER/probat-roda.sh" libera "$INI_NOME" >/dev/null 2>&1 || true
    fi
}
trap limpar EXIT
trap 'exit 130' INT TERM

{
    printf '%s\n\n' "$AMBIENTE_INI"
    secao_ini "$CONFIG" licenseclient
    printf '\n'
    cat "$RAIZ/ferramentas/lib/probat.ini"
} > "$TMP/$INI_NOME"

if ! "${COMPOSE[@]}" exec -T appserver mkdir -p "$PASTA_CONTAINER" >/dev/null 2>&1 \
    || ! "${COMPOSE[@]}" cp "$RAIZ/ferramentas/lib/probat-roda.sh" "appserver:$PASTA_CONTAINER/probat-roda.sh" >/dev/null 2>&1; then
    erro "Não foi possível copiar o script do PROBAT para o container do appserver."
    exit 1
fi

# Uma execução por vez (trava com o PID do processo que roda os testes).
if ! "${COMPOSE[@]}" exec -T appserver sh "$PASTA_CONTAINER/probat-roda.sh" trava >/dev/null; then
    erro "Já há um testa-probat rodando. Se não houver, libere (na raiz do repositório) com: docker compose exec appserver rm -rf $TRAVA"
    exit 1
fi
TRAVA_MINHA=1

# O -ini= do appserver só aceita um nome de arquivo na pasta dele.
"${COMPOSE[@]}" cp "$TMP/$INI_NOME" "appserver:/opt/totvs/appserver/$INI_NOME" >/dev/null 2>&1 \
    || { erro "Não foi possível copiar o INI do PROBAT para o container do appserver."; exit 1; }

rm -rf "$SAIDA"
mkdir -p "$SAIDA"
ARGS_RUN=()
(( ${#FONTES[@]} > 0 )) && ARGS_RUN=(type:source "${FONTES[@]}")
echo "Rodando os testes PROBAT (cerca de 30 s)..."
set +e
"${COMPOSE[@]}" exec -T appserver sh "$PASTA_CONTAINER/probat-roda.sh" roda \
    "$ROOTPATH" "$APPSERVER_AMBIENTE" "$XML_NOME" "$INI_NOME" "$LIMITE_SEGUNDOS" ${ARGS_RUN[@]+"${ARGS_RUN[@]}"} \
    > "$SAIDA/saida.txt" 2>&1
CODIGO_RUN=$?
set -e
if [[ $CODIGO_RUN -eq 124 ]]; then
    erro "Tempo esgotado ($((LIMITE_SEGUNDOS / 60)) minutos). Veja ferramentas/.testa-probat/saida.txt."
    exit 1
fi

"${COMPOSE[@]}" cp "appserver:$ROOTPATH/system/$XML_NOME" "$SAIDA/resultado.xml" >/dev/null 2>&1 || true
if [[ ! -s "$SAIDA/resultado.xml" ]]; then
    erro "O PROBAT não gerou resultado. Fim da saída (ferramentas/.testa-probat/saida.txt):"
    tail -20 "$SAIDA/saida.txt" >&2
    exit 1
fi

set +e
node "$RAIZ/ferramentas/lib/testa-probat-formata.mjs" "$SAIDA/resultado.xml"
CODIGO=$?
set -e
exit $CODIGO
