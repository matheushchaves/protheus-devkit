# Funções comuns dos scripts de ferramentas/ (bash). Uso: source "<dir>/lib/comum.sh"

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TDS_LS_DIR="$RAIZ/ferramentas/.tds-ls"
APPSERVER_PORTA=1234
APPSERVER_AMBIENTE=environment
REST_URL=http://localhost:8081/rest/healthcheck

erro() { echo "ERRO: $*" >&2; }
aviso() { echo "AVISO: $*" >&2; }

# Comando do Docker Compose (v2 ou legado), sempre apontando para a raiz do repositório.
definir_compose() {
    if docker compose version >/dev/null 2>&1; then
        COMPOSE=(docker compose --project-directory "$RAIZ" -f "$RAIZ/docker-compose.yml")
    elif command -v docker-compose >/dev/null 2>&1; then
        COMPOSE=(docker-compose --project-directory "$RAIZ" -f "$RAIZ/docker-compose.yml")
    else
        erro "Docker Compose não encontrado. Instale e abra o Docker."
        exit 1
    fi
}

# Falha se o serviço não estiver rodando.
exigir_servico() {
    local servico="$1"
    [[ -f "$RAIZ/.env" ]] || { erro "Ambiente não iniciado. Rode ./start.sh na raiz do repositório."; exit 1; }
    definir_compose
    if ! "${COMPOSE[@]}" ps --services --filter status=running 2>/dev/null | grep -qx "$servico"; then
        erro "O serviço '$servico' não está rodando. Rode ./start.sh (ou docker compose start)."
        exit 1
    fi
}

# Reinicia o appserver e espera o REST responder (até 5 minutos).
reiniciar_appserver() {
    definir_compose
    "${COMPOSE[@]}" restart -t 30 appserver >/dev/null 2>&1 || { erro "Falha ao reiniciar o appserver."; return 1; }
    local inicio=$SECONDS
    until curl -s -m 5 -o /dev/null -w '%{http_code}' "$REST_URL" 2>/dev/null | grep -q 200; do
        if (( SECONDS - inicio > 300 )); then
            aviso "O REST não respondeu em 5 minutos. Veja ferramentas/logs.sh --erros."
            return 1
        fi
        sleep 3
    done
    echo "Appserver pronto (REST respondendo) em $((SECONDS - inicio))s."
}

# Caminho do advpls instalado por prepara-ia.
caminho_advpls() {
    local so
    case "$(uname -s)" in
        Darwin) so=mac ;;
        Linux) so=linux ;;
        *) erro "Sistema não suportado pelo compila.sh: $(uname -s). No Windows, use compila.ps1."; exit 1 ;;
    esac
    echo "$TDS_LS_DIR/node_modules/@totvs/tds-ls/bin/$so/advpls"
}

# Lê PROTHEUS_USER e PROTHEUS_PASSWORD de .env.local (a variável de ambiente tem prioridade).
# Sem nada definido: usuário admin com senha vazia (padrão do ambiente de desenvolvimento).
carregar_credenciais() {
    local arquivo="$RAIZ/.env.local" chave valor
    local usuario_arq="" senha_arq=""
    if [[ -f "$arquivo" ]]; then
        while IFS='=' read -r chave valor || [[ -n "$chave" ]]; do
            valor="${valor%$'\r'}"
            case "$chave" in
                PROTHEUS_USER) usuario_arq="$valor" ;;
                PROTHEUS_PASSWORD) senha_arq="$valor" ;;
            esac
        done < "$arquivo"
    fi
    PROTHEUS_USER="${PROTHEUS_USER:-${usuario_arq:-admin}}"
    PROTHEUS_PASSWORD="${PROTHEUS_PASSWORD:-$senha_arq}"
}

# Início do roteiro do advpls (TDS-CLI): saída no console e autenticação no appserver do Docker.
# Quem chama roda carregar_credenciais antes. O roteiro tem a senha: grave numa pasta só do usuário.
roteiro_autenticacao() {
    printf 'showConsoleOutput=true\n\n'
    printf '[authentication]\naction=authentication\nserver=localhost\nport=%s\nsecure=0\nbuild=AUTO\n' "$APPSERVER_PORTA"
    printf 'environment=%s\nuser=%s\npsw=%s\n\n' "$APPSERVER_AMBIENTE" "$PROTHEUS_USER" "$PROTHEUS_PASSWORD"
}

# Remove programas do RPO (deleteProg do advpls). Quem chama roda carregar_credenciais antes.
# Uso: remover_do_rpo <programa.ext>...   Retorna 0 se todos saíram do RPO.
# Roda num subshell: o trap apaga o roteiro (que tem a senha) até com Ctrl+C, sem mexer nos traps de quem chama.
remover_do_rpo() (
    (( $# > 0 )) || { erro "Informe os programas a remover do RPO."; exit 2; }
    # Sem "local": o trap roda depois que a função termina e ainda precisa do $tmp (o subshell já isola as variáveis).
    codigo=0
    advpls="$(caminho_advpls)"
    [[ -x "$advpls" ]] || { erro "Compilador não instalado. Rode ferramentas/prepara-ia.sh."; exit 1; }
    tmp="$(umask 077 && mktemp -d "${TMPDIR:-/tmp}/devkit-remove.XXXXXX")"
    trap 'rm -rf "$tmp"' EXIT
    { roteiro_autenticacao; printf '[deleteProg]\naction=deleteProg\nprogram=%s\n' "$(IFS=,; echo "$*")"; } \
        | iconv -f UTF-8 -t CP1252 > "$tmp/remove.ini"
    # Logo depois de uma compilação, o appserver ainda reinicia serviços e recusa o login por alguns segundos
    # ("non numeric value"). Senha errada não muda com o tempo: não tenta de novo.
    for tentativa in 1 2 3; do
        "$advpls" cli "$tmp/remove.ini" > "$tmp/saida.txt" 2>&1 && codigo=0 || codigo=$?
        grep -q "non numeric value" "$tmp/saida.txt" || break
        if (( tentativa < 3 )); then sleep 10; fi
    done
    if [[ $codigo -ne 0 ]] || ! grep -q "All programs successfully deleted" "$tmp/saida.txt"; then
        erro "Não foi possível remover do RPO: $*"
        grep -E '\[ERROR\]|\[WARN' "$tmp/saida.txt" | { if [[ -n "$PROTHEUS_PASSWORD" ]]; then grep -vF -- "$PROTHEUS_PASSWORD"; else cat; fi; } >&2 || true
        exit 1
    fi
)
