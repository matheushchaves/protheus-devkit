#!/usr/bin/env bash
# Sobe o ambiente Protheus em Docker no macOS ou Linux.
# Uso: ./start.sh [release] [--com-smartview]
#   release          padrão: 2510; opções: ls releases/
#   --com-smartview  sobe também o TOTVS Smart View (README, seção Smart View)
set -euo pipefail

cd "$(dirname "$0")"

RELEASE="2510"
COM_SMARTVIEW=0
for arg in "$@"; do
    case "$arg" in
        --com-smartview) COM_SMARTVIEW=1 ;;
        -*) echo "Opção desconhecida: $arg" >&2; exit 2 ;;
        *) RELEASE="$arg" ;;
    esac
done
RELEASE_FILE="releases/${RELEASE}.env"
if [[ ! -f "$RELEASE_FILE" ]]; then
    echo "Release '$RELEASE' desconhecida. Disponíveis: $(cd releases && ls *.env | sed "s/\.env$//" | tr "\n" " ")" >&2
    exit 1
fi

# 1. Docker disponível? No macOS, tenta abrir o Docker Desktop.
if ! docker info >/dev/null 2>&1; then
    if [[ "$(uname -s)" == "Darwin" ]]; then
        echo "Iniciando o Docker Desktop..."
        open -a Docker || true
        for _ in $(seq 1 60); do
            docker info >/dev/null 2>&1 && break
            sleep 2
        done
    fi
    if ! docker info >/dev/null 2>&1; then
        echo "Docker não está rodando. Inicie o Docker (Desktop, OrbStack, Colima ou o serviço docker) e rode de novo." >&2
        exit 1
    fi
fi

if docker compose version >/dev/null 2>&1; then
    COMPOSE=(docker compose)
elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE=(docker-compose)
else
    echo "Docker Compose não encontrado." >&2
    exit 1
fi

# 2. Release escolhida -> .env lido pelo docker-compose.yml
cp "$RELEASE_FILE" .env
if [[ $COM_SMARTVIEW -eq 1 ]]; then
    # Com o perfil no .env, todo "docker compose" seguinte (stop, start, ps, logs) inclui o Smart View.
    printf '\nCOMPOSE_PROFILES=smartview\n' >> .env
fi
# shellcheck disable=SC1090
source .env
echo "Protheus 12.1.$RELEASE -> postgres $POSTGRES_TAG | dbaccess $DBACCESS_TAG | appserver $APPSERVER_TAG | license $LICENSE_TAG"

for arquivo in tttm120.rpo sxsbra.txt sx2.unq; do
    if [[ ! -f "$arquivo" ]]; then
        echo "AVISO: $arquivo não encontrado na raiz. Ele precisa ser da release 12.1.$RELEASE." >&2
    fi
done

mkdir -p custom pgadmin4/storage

# 3. dbaccess.ini gerado pela ferramenta oficial (! e @ são trocados depois, para escapar do shell do container)
docker run --rm --platform linux/amd64 \
    -v "$PWD":/local \
    --workdir=/local \
    "totvsengpro/dbaccess-postgres-dev:$DBACCESS_TAG" \
        /opt/totvs/dbaccess/tools/dbaccesscfg \
        -u postgres \
        -p postgres \
        -a protheus \
        -d postgres \
        -c '/usr/lib64/libodbc.so' \
        -o 'ConnectionMode=2;ConnectionString=DRIVER!{PostgreSQL}@SERVERNAME!postgres-db@PORT!5432@DATABASE!protheus@USERNAME!postgres@PASSWORD!postgres' \
        -g 'LicenseServer=license;LicensePort=5555'

# No Linux o arquivo nasce com dono root; gerar uma cópia e trocar evita erro de permissão.
# LC_ALL=C: a senha cifrada que o dbaccesscfg grava não é UTF-8; os bytes precisam passar intactos.
# Só a linha ConnectionString usa ! e @ no lugar de = e ;.
LC_ALL=C sed -e '/^ConnectionString=/{s/!/=/g;s/@/;/g;}' dbaccess.ini > dbaccess.ini.tmp
mv -f dbaccess.ini.tmp dbaccess.ini

# 4. Sobe tudo
"${COMPOSE[@]}" up -d

echo
echo "Pronto. Protheus Web: http://localhost:1234/webapp/  |  REST: http://localhost:8081/rest  |  pgAdmin: http://localhost:5050"
if [[ $COM_SMARTVIEW -eq 1 ]]; then
    echo "Smart View: assistente em http://localhost:7019, depois ferramentas/liga-smartview.sh  |  uso: http://smartview.localhost:7017 (README, seção Smart View)"
fi
echo "Acompanhe a carga inicial do dicionário com: ${COMPOSE[*]} exec appserver tail -f /opt/totvs/appserver/console.log"
