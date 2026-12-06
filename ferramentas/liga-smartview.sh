#!/usr/bin/env bash
# Liga o Smart View ao Protheus local. Rode depois do assistente do agente (http://localhost:7019).
#
# Uso: ferramentas/liga-smartview.sh
#
# 1. Espera o servidor do Smart View responder (até 5 minutos).
# 2. Grava a URL pública do Smart View no Protheus (o mesmo que o Configurador faz).
# 3. Cadastra no Smart View o conector nativo "Protheus devkit" (se ainda não existir).
#
# O assistente tenta os passos 2 e 3 sozinho, mas desiste antes de o servidor subir quando ele
# roda emulado (Mac Apple Silicon). Rodar este script de novo não duplica nada.
# Usuário e senha: .env.local (veja .env.local.example). A senha nunca é exibida.

set -euo pipefail
source "$(dirname "$0")/lib/comum.sh"

SV_LOCAL=http://localhost:7017
SV_PUBLICO=http://smartview.localhost:7017
REST_BASE=http://localhost:8081/rest
CONECTOR_NOME="Protheus devkit"
CONECTOR_ENDERECO=http://appserver:8081/rest
ESPERA_MAXIMA=300

exigir_servico smartview
exigir_servico appserver
carregar_credenciais

RESPOSTA="$(mktemp "${TMPDIR:-/tmp}/liga-smartview.XXXXXX")"
trap 'rm -f "$RESPOSTA"' EXIT

# Valor entre aspas para o arquivo de configuração do curl (escapa \ e ").
aspas() { local v="${1//\\/\\\\}"; printf '"%s"' "${v//\"/\\\"}"; }

# curl com usuário e senha do Protheus, lidos pela entrada padrão (fora da lista de processos).
curl_protheus() { curl -K - "$@" <<< "user = $(aspas "$PROTHEUS_USER:$PROTHEUS_PASSWORD")"; }
curl_token() { local token="$1"; shift; curl -K - "$@" <<< "header = $(aspas "Authorization: Bearer $token")"; }

# Valor de um campo texto de um JSON simples (sem depender de jq ou python).
campo_json() { sed -n "s/.*\"$1\":\"\([^\"]*\)\".*/\1/p" | head -1; }

# 1. Servidor do Smart View no ar
echo "Esperando o Smart View responder em $SV_LOCAL..."
inicio=$SECONDS
until [[ "$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$SV_LOCAL/_/health/readiness")" == 200 ]]; do
    if (( SECONDS - inicio > ESPERA_MAXIMA )); then
        erro "O Smart View não respondeu em $((ESPERA_MAXIMA / 60)) minutos."
        erro "Conclua o assistente em http://localhost:7019 e veja: docker compose logs smartview"
        exit 1
    fi
    sleep 5
done
echo "Smart View no ar."

# 2. URL pública no Protheus (o Protheus testa a URL antes de gravar)
corpo="{\"smartViewPublicUri\":\"$SV_PUBLICO\",\"smartViewHealthCheckUri\":\"$SV_PUBLICO/_/health/readiness\"}"
codigo="$(curl_protheus -s -m 180 -o "$RESPOSTA" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' -d "$corpo" "$REST_BASE/.well-known/integrations/smartview" || true)"
case "$codigo" in
    2??) echo "URL pública gravada no Protheus: $SV_PUBLICO" ;;
    401) erro "O Protheus recusou o usuário ou a senha (confira o .env.local)."; exit 1 ;;
    *) erro "O Protheus não gravou a URL pública (HTTP $codigo): $(campo_json message < "$RESPOSTA")"; exit 1 ;;
esac

# 3. Conector nativo no Smart View
emissor="$(curl -s -m 60 "$SV_LOCAL/api/security/issuers" | campo_json issuer)"
if [[ -z "$emissor" ]]; then
    erro "O Smart View não tem o Protheus como provedor de login. Refaça o assistente em http://localhost:7019."
    exit 1
fi
codigo="$(curl_protheus -s -m 180 -o "$RESPOSTA" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' -d '{}' \
    "$SV_LOCAL/api/security/token?grant_type=password&issuer=$emissor" || true)"
token="$(campo_json access_token < "$RESPOSTA")"
if [[ "$codigo" != 200 || -z "$token" ]]; then
    erro "Login no Smart View falhou (HTTP $codigo). Confira o usuário e a senha no .env.local."
    exit 1
fi

if curl_token "$token" -s -m 60 "$SV_LOCAL/api/connectors/resources" | grep -qF "\"displayName\":\"$CONECTOR_NOME\""; then
    echo "Conector \"$CONECTOR_NOME\" já existe."
else
    corpo="{\"type\":\"Native\",\"displayName\":\"$CONECTOR_NOME\",\"address\":\"$CONECTOR_ENDERECO\"}"
    codigo="$(curl_token "$token" -s -m 300 -o "$RESPOSTA" -w '%{http_code}' -X POST \
        -H 'Content-Type: application/json' -d "$corpo" "$SV_LOCAL/api/connectors/resources" || true)"
    if [[ "$codigo" != 2?? ]]; then
        erro "O Smart View não cadastrou o conector (HTTP $codigo): $(head -c 300 "$RESPOSTA")"
        exit 1
    fi
    echo "Conector \"$CONECTOR_NOME\" cadastrado ($CONECTOR_ENDERECO)."
fi

echo
echo "Pronto. Abra $SV_PUBLICO e entre com o usuário do Protheus."
