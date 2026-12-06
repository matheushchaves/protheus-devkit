#!/usr/bin/env bash
# Roda um teste TIR (interface do WebApp) contra o Protheus do Docker local, com a imagem oficial (macOS/Linux).
#
# Uso: ferramentas/testa-tir.sh <teste.py>
#
# - <teste.py>: TESTCASE ou TESTSUITE no padrão da skill tir-test-generator.
# - O devkit completa o config.json com endereço, ambiente, usuário e senha (de .env.local).
#   Não grave senha no config.json do teste.
# - Saída, log e capturas de tela ficam em ferramentas/.testa-tir/ (trocados a cada teste).
# - Sai com código 1 se algum teste falhar. No Mac com Apple Silicon, o navegador roda emulado e fica lento.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/comum.sh"
source "$RAIZ/ferramentas/ia.env"

IMAGEM="totvsengpro/tir:$TIR_TAG"
SAIDA="$RAIZ/ferramentas/.testa-tir"

ajuda() { sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

TESTE=""
for arg in "$@"; do
    case "$arg" in
        -h|--help) ajuda; exit 0 ;;
        -*) erro "Opção desconhecida: $arg"; exit 2 ;;
        *) [[ -z "$TESTE" ]] || { erro "Passe um teste por vez."; exit 2; }; TESTE="$arg" ;;
    esac
done
if [[ -z "$TESTE" ]]; then
    ajuda
    exit 2
fi
[[ -f "$TESTE" ]] || { erro "Arquivo não encontrado: $TESTE"; exit 2; }
[[ "$TESTE" == *.py ]] || { erro "O teste TIR é um arquivo .py: $TESTE"; exit 2; }
PASTA="$(cd "$(dirname "$TESTE")" && pwd)"
NOME="$(basename "$TESTE")"

exigir_servico appserver
carregar_credenciais

# Rede do Docker Compose em que o appserver está: o navegador do TIR chega nele pelo nome.
REDE="$(docker inspect -f '{{range $nome, $_ := .NetworkSettings.Networks}}{{$nome}} {{end}}' \
    "$("${COMPOSE[@]}" ps -q appserver)" | awk '{ print $1 }')"
[[ -n "$REDE" ]] || { erro "Rede do appserver não encontrada."; exit 1; }

# A partir da 12.1.2410, a tela de login do WebApp é em PO UI.
RELEASE="$(sed -n 's/^PROTHEUS_RELEASE=//p' "$RAIZ/.env" | tr -d '\r')"
LOGIN_POUI=0
[[ "${RELEASE:-0}" -ge 2410 ]] && LOGIN_POUI=1

rm -rf "$SAIDA"
mkdir -p "$SAIDA"

if ! docker image inspect "$IMAGEM" >/dev/null 2>&1; then
    echo "Baixando o TIR ($IMAGEM, cerca de 1 GB, só na primeira vez)..."
    docker pull --platform linux/amd64 "$IMAGEM" >/dev/null
fi

echo "Rodando $NOME (release $RELEASE)..."
set +e
# A senha vai por variável de ambiente (-e sem valor): não aparece na linha de comando.
# Com -u, o usuário não existe no container: USER e LOGNAME dão o nome que o TIR pede.
PROTHEUS_USER="$PROTHEUS_USER" PROTHEUS_PASSWORD="$PROTHEUS_PASSWORD" \
docker run --rm --platform linux/amd64 --network "$REDE" --shm-size 2g \
    -u "$(id -u):$(id -g)" -e HOME=/tmp -e USER=devkit -e LOGNAME=devkit -e TZ=America/Sao_Paulo \
    -e TIR_URL="http://appserver:1234/webapp/" -e TIR_AMBIENTE="$APPSERVER_AMBIENTE" -e TIR_LOGIN_POUI="$LOGIN_POUI" \
    -e PROTHEUS_USER -e PROTHEUS_PASSWORD \
    -v "$PASTA:/teste:ro" -v "$SAIDA:/saida" -v "$RAIZ/ferramentas/lib:/devkit:ro" \
    "$IMAGEM" python3 /devkit/testa-tir-roda.py /teste "$NOME" /saida
CODIGO=$?
set -e

if [[ $CODIGO -eq 0 ]]; then
    echo "OK: teste TIR passou. Log e capturas: $SAIDA"
else
    erro "Teste TIR falhou (código $CODIGO). Veja o log e as capturas de tela em $SAIDA"
    exit 1
fi
