#!/usr/bin/env bash
# Analisa fontes ADVPL/TLPP com o analisador oficial da TOTVS (regras SonarQube), em Docker (macOS/Linux).
#
# Uso: ferramentas/analisa.sh <fonte|pasta> [<fonte|pasta>...]
#
# - Pastas entram com as subpastas. Includes (.ch/.th) junto dos fontes também entram.
# - Saída: fonte(linha) SEVERIDADE REGRA mensagem. Regras: https://sonar-rules.engpro.totvs.com.br
# - Sai com código 1 se houver apontamento ERROR. WARN e INFO aparecem, mas não falham.
# - Não altera os fontes. Precisa só do Docker (o ambiente Protheus pode estar parado).

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/comum.sh"
source "$RAIZ/ferramentas/ia.env"

IMAGEM="totvsengpro/advpl-tlpp-code-analyzer:$ANALISADOR_TAG"

ajuda() { sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

ENTRADAS=()
for arg in "$@"; do
    case "$arg" in
        -h|--help) ajuda; exit 0 ;;
        -*) erro "Opção desconhecida: $arg"; exit 2 ;;
        *) ENTRADAS+=("$arg") ;;
    esac
done
if [[ ${#ENTRADAS[@]} -eq 0 ]]; then
    ajuda
    exit 2
fi

docker info >/dev/null 2>&1 || { erro "Docker não está rodando. Abra o Docker e rode de novo."; exit 1; }

# Pasta de trabalho dentro do repositório: o Colima e outros só compartilham a pasta do usuário com o Docker.
mkdir -p "$RAIZ/ferramentas/.analisa"
TMP="$(mktemp -d "$RAIZ/ferramentas/.analisa/execucao.XXXXXX")"
trap 'rm -rf "$TMP"; rmdir "$RAIZ/ferramentas/.analisa" 2>/dev/null || true' EXIT
trap 'exit 130' INT TERM
mkdir -p "$TMP/fontes/includes" "$TMP/saida"
# Os .th do devkit (tlpp-probat.th, tlpp-doc.th e tlpp-i18n.th não vêm na imagem). A imagem troca os de mesmo nome pelos dela.
cp "$RAIZ"/includes/*.th "$TMP/fontes/includes/"
MAPA="$TMP/saida/mapa.tsv"
: > "$MAPA"
QTD=0

caminho_real() { echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; }

# Copia um arquivo para a pasta do analisador. O analisador junta tudo numa pasta só,
# então dois fontes com o mesmo nome não podem ir juntos. Volta 1 se não for ADVPL/TLPP.
adicionar() {
    local arquivo="$1" exibir="$2" nome extensao real anterior
    nome="$(basename "$arquivo")"
    extensao="$(printf '%s' "${nome##*.}" | tr '[:upper:]' '[:lower:]')"
    case "$extensao" in
        pr?|tlpp|ppo)
            real="$(caminho_real "$arquivo")"
            if [[ -e "$TMP/fontes/$nome" ]]; then
                anterior="$(awk -F '\t' -v n="$nome" 'tolower($1) == tolower(n) { print; exit }' "$MAPA")"
                [[ "$(printf '%s' "$anterior" | cut -f3)" == "$real" ]] && return 0
                erro "Dois fontes com o mesmo nome: $(printf '%s' "$anterior" | cut -f2) e $exibir. Analise cada um numa chamada separada."
                exit 2
            fi
            cp "$arquivo" "$TMP/fontes/$nome"
            printf '%s\t%s\t%s\n' "$nome" "$exibir" "$real" >> "$MAPA"
            QTD=$((QTD + 1))
            ;;
        ch|th) cp "$arquivo" "$TMP/fontes/includes/$nome" ;;
        *) return 1 ;;
    esac
}

for entrada in "${ENTRADAS[@]}"; do
    if [[ -d "$entrada" ]]; then
        antes=$QTD
        while IFS= read -r arquivo; do
            adicionar "$arquivo" "$arquivo" || true
        done < <(find "$entrada" \( -name node_modules -o -name .git \) -prune -o -type f \
                     \( -iname '*.pr?' -o -iname '*.tlpp' -o -iname '*.ppo' -o -iname '*.ch' -o -iname '*.th' \) -print)
        [[ $QTD -gt $antes ]] || aviso "Nenhum fonte ADVPL/TLPP em: $entrada"
    elif [[ -f "$entrada" ]]; then
        adicionar "$entrada" "$entrada" || { erro "Não é fonte ADVPL/TLPP: $entrada"; exit 2; }
        # Includes da mesma pasta, para o fonte achar os .ch/.th do projeto.
        while IFS= read -r arquivo; do
            adicionar "$arquivo" "$arquivo"
        done < <(find "$(dirname "$entrada")" -maxdepth 1 -type f \( -iname '*.ch' -o -iname '*.th' \))
    else
        erro "Arquivo ou pasta não encontrado: $entrada"
        exit 2
    fi
done
[[ $QTD -gt 0 ]] || { erro "Nenhum fonte para analisar."; exit 2; }

cp "$RAIZ/ferramentas/lib/analisa-formata.py" "$TMP/saida/formata.py"
if ! docker image inspect "$IMAGEM" >/dev/null 2>&1; then
    echo "Baixando o analisador ($IMAGEM, cerca de 470 MB, só na primeira vez)..."
    docker pull --platform linux/amd64 "$IMAGEM" >/dev/null
fi

echo "Analisando $QTD fonte(s)..."
# Roda o analisador como a imagem faz e depois formata o resultado com o python3 da própria imagem.
COMANDO='bash /bin/entrypoint.sh > /bin/output/console.log 2>&1; rc=$?
python3 /bin/output/formata.py /bin/output || rc=3
rm -rf /tmp/hsperfdata_root
exit $rc'
set +e
docker run --rm --platform linux/amd64 \
    -v "$TMP/fontes:/tmp" -v "$TMP/saida:/bin/output" \
    --entrypoint bash "$IMAGEM" -c "$COMANDO"
CODIGO=$?
set -e

case $CODIGO in
    0) echo "OK: nenhum apontamento ERROR." ;;
    1) erro "Há apontamento(s) ERROR. Corrija e analise de novo."; exit 1 ;;
    *) erro "O analisador falhou (código $CODIGO)."; exit 1 ;;
esac
