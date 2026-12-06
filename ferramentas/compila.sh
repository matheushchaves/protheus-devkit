#!/usr/bin/env bash
# Compila fontes ADVPL/TLPP no appserver do Docker local (macOS/Linux).
#
# Uso: ferramentas/compila.sh [--sem-reinicio] <fonte> [<fonte>...]
#
# - Fontes em UTF-8 (como os agentes de IA gravam) são convertidos para CP1252.
# - Usuário e senha vêm de .env.local (padrão: admin, senha vazia).
# - Sai com código diferente de 0 se algum fonte não compilar.
# - Depois de compilar com sucesso, reinicia o appserver: toda compilação derruba
#   o REST e a porta multiprotocolo. --sem-reinicio pula esse passo.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/comum.sh"

REINICIAR=1
ARQUIVOS=()
for arg in "$@"; do
    case "$arg" in
        --sem-reinicio) REINICIAR=0 ;;
        -h|--help) sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*) erro "Opção desconhecida: $arg"; exit 2 ;;
        *) ARQUIVOS+=("$arg") ;;
    esac
done
if [[ ${#ARQUIVOS[@]} -eq 0 ]]; then
    sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 2
fi

ADVPLS="$(caminho_advpls)"
[[ -x "$ADVPLS" ]] || { erro "Compilador não instalado. Rode ferramentas/prepara-ia.sh."; exit 1; }
exigir_servico appserver
carregar_credenciais

# Converte o fonte de UTF-8 para CP1252 quando necessário. Fonte só ASCII ou já em CP1252 fica como está.
garantir_cp1252() {
    local fonte="$1" tmp="$1.cp1252.tmp" origem="$1" numero=0 linha
    [[ -n "$(LC_ALL=C tr -d '\000-\177' < "$fonte" | head -c 1)" ]] || return 0
    iconv -f UTF-8 -t UTF-8 "$fonte" >/dev/null 2>&1 || return 0
    if [[ "$(head -c 3 "$fonte" | od -An -tx1 | tr -d ' \n')" == efbbbf ]]; then
        origem="$tmp.sembom"
        tail -c +4 "$fonte" > "$origem"
    fi
    if ! iconv -f UTF-8 -t CP1252 "$origem" > "$tmp" 2>/dev/null; then
        rm -f "$tmp" "$tmp.sembom"
        while IFS= read -r linha || [[ -n "$linha" ]]; do
            numero=$((numero + 1))
            if ! printf '%s' "$linha" | iconv -f UTF-8 -t CP1252 >/dev/null 2>&1; then
                erro "$fonte:$numero tem caractere sem equivalente em CP1252. Troque o caractere e compile de novo."
                return 1
            fi
        done < "$fonte"
        erro "$fonte: não foi possível converter para CP1252."
        return 1
    fi
    cat "$tmp" > "$fonte"
    rm -f "$tmp" "$tmp.sembom"
    aviso "Convertido de UTF-8 para CP1252: $fonte"
}

FONTES=()
for arquivo in "${ARQUIVOS[@]}"; do
    [[ -f "$arquivo" ]] || { erro "Arquivo não encontrado: $arquivo"; exit 2; }
    absoluto="$(cd "$(dirname "$arquivo")" && pwd)/$(basename "$arquivo")"
    case "$absoluto" in *,*|*\;*) erro "Caminho com vírgula ou ponto e vírgula não é aceito: $absoluto"; exit 2 ;; esac
    # Só fontes ADVPL/TLPP mudam de encoding; recursos (.app, imagens, .html) vão como estão.
    extensao="$(printf '%s' "${absoluto##*.}" | tr '[:upper:]' '[:lower:]')"
    case "$extensao" in
        prw|prx|prg|tlpp|ch|th|aph|apw|ahu|apl|ppx|ppp) garantir_cp1252 "$absoluto" || exit 1 ;;
    esac
    FONTES+=("$absoluto")
done

# O roteiro do advpls tem a senha: fica numa pasta só do usuário e é apagado ao sair.
umask 077
TMP="$(mktemp -d "${TMPDIR:-/tmp}/devkit-compila.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
trap 'exit 130' INT TERM
ROTEIRO="$TMP/compila.ini"
PROGRAMAS="$(IFS=,; echo "${FONTES[*]}")"
{
    printf 'showConsoleOutput=true\n\n'
    printf '[authentication]\naction=authentication\nserver=localhost\nport=%s\nsecure=0\nbuild=AUTO\n' "$APPSERVER_PORTA"
    printf 'environment=%s\nuser=%s\npsw=%s\n\n' "$APPSERVER_AMBIENTE" "$PROTHEUS_USER" "$PROTHEUS_PASSWORD"
    printf '[compile]\naction=compile\nprogram=%s\nrecompile=T\nincludes=%s\n' "$PROGRAMAS" "$RAIZ/includes"
} | iconv -f UTF-8 -t CP1252 > "$ROTEIRO"

executar_advpls() {
    set +e
    "$ADVPLS" cli "$ROTEIRO" > "$TMP/saida.txt" 2>&1
    CODIGO=$?
    set -e
}

sem_senha() {
    if [[ -n "$PROTHEUS_PASSWORD" ]]; then grep -vF -- "$PROTHEUS_PASSWORD" || true; else cat; fi
}

executar_advpls
# Logo depois de outra compilação, o appserver ainda está reiniciando serviços e pode recusar o login.
if ! grep -q "User authenticated successfully" "$TMP/saida.txt" && grep -q "Appserver detected" "$TMP/saida.txt"; then
    aviso "Autenticação não concluída; o appserver pode estar ocupado. Tentando de novo em 10s..."
    sleep 10
    executar_advpls
fi

if ! grep -q "User authenticated successfully" "$TMP/saida.txt"; then
    if grep -q "Appserver detected" "$TMP/saida.txt"; then
        erro "Falha na autenticação do usuário '$PROTHEUS_USER'. Confira PROTHEUS_USER e PROTHEUS_PASSWORD em .env.local."
    else
        erro "Não foi possível conectar ao appserver em localhost:$APPSERVER_PORTA."
        grep -E '\[ERROR\]' "$TMP/saida.txt" | sem_senha >&2 || true
    fi
    exit 1
fi

grep -E '\[SUCCESS\]|\[SERVER MESSAGE\]|\[ERROR\]|\[WARN' "$TMP/saida.txt" | sed 's/^\[INFO\] //' | sem_senha || true

if [[ $CODIGO -ne 0 ]] || ! grep -q "All files compiled successfully" "$TMP/saida.txt"; then
    erro "Compilação falhou. Corrija os erros acima e compile de novo."
    exit 1
fi
echo "OK: ${#FONTES[@]} fonte(s) compilado(s) no ambiente $APPSERVER_AMBIENTE."

if [[ $REINICIAR -eq 1 ]]; then
    echo "Reiniciando o appserver para religar REST e WebApp..."
    reiniciar_appserver
else
    aviso "Sem reinício: o REST e o login do WebApp ficam fora do ar até reiniciar o appserver."
fi
