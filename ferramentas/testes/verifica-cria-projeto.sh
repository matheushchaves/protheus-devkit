#!/usr/bin/env bash
# Verifica o templates/cria-projeto (não precisa do Docker).
# Uso: ferramentas/testes/verifica-cria-projeto.sh
# Com PWSH=<caminho do pwsh>, testa o cria-projeto.ps1 em vez do .sh.

set -uo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RAIZ="$(cd "$AQUI/../.." && pwd)"
FALHAS=0
PASSOS=0

ok() { PASSOS=$((PASSOS + 1)); echo "  ok    - $*"; }
falha() { FALHAS=$((FALHAS + 1)); echo "  FALHA - $*"; }
checa() { local descricao="$1"; shift; if "$@"; then ok "$descricao"; else falha "$descricao"; fi; }

cria() {
    if [[ -n "${PWSH:-}" ]]; then
        local args=() x
        while [[ $# -gt 0 ]]; do
            case "$1" in
                --nome) args+=(-Nome "$2"); shift 2 ;;
                --funcao) args+=(-Funcao "$2"); shift 2 ;;
                --destino) args+=(-Destino "$2"); shift 2 ;;
                --sem-git) args+=(-SemGit); shift ;;
                *) args+=("$1"); shift ;;
            esac
        done
        "$PWSH" -NoProfile -File "$RAIZ/templates/cria-projeto.ps1" "${args[@]}"
    else
        "$RAIZ/templates/cria-projeto.sh" "$@"
    fi
}

BASE="$(mktemp -d "${TMPDIR:-/tmp}/cria projeto.XXXX")"
DEST="$BASE/meu-app-teste"

echo "== cria-projeto"
cria --nome meu-app-teste --funcao MEUAPP --destino "$DEST" > "$BASE/saida.txt" 2>&1
checa "cria o projeto (pasta com espaço)" test $? -eq 0
checa "package.json com o nome novo" grep -q '"name": "meu-app-teste"' "$DEST/package.json"
checa "angular.json com o projeto renomeado" grep -q '"meu-app-teste"' "$DEST/angular.json"
checa "appconfig.json com o nome novo" grep -q '"name": "meu-app-teste"' "$DEST/public/assets/data/appconfig.json"
checa "fonte Protheus renomeado" test -f "$DEST/protheus/meuapp.tlpp" -a ! -e "$DEST/protheus/dkpoui.tlpp"
checa "User Function com o nome novo" grep -q "User Function MEUAPP()" "$DEST/protheus/meuapp.tlpp"
checa "FWCallApp aponta para o app novo" grep -q 'FWCallApp("meu-app-teste")' "$DEST/protheus/meuapp.tlpp"
checa "nenhum resto do nome do template" test -z "$(grep -rIl -e devkit-po-ui -e DKPOUI -e dkpoui "$DEST" --exclude-dir=node_modules --exclude-dir=.git 2>/dev/null)"
checa "sem node_modules, dist ou .app copiados" test ! -e "$DEST/node_modules" -a ! -e "$DEST/dist"
checa "git próprio com o primeiro commit" bash -c 'cd "$1" && test "$(git rev-list --count HEAD 2>/dev/null)" = 1' _ "$DEST"
checa "favicon (binário) copiado intacto" cmp -s "$RAIZ/templates/po-ui/public/favicon.ico" "$DEST/public/favicon.ico"

cria --nome meu-app-teste --funcao MEUAPP --destino "$DEST" --sem-git > /dev/null 2>&1
checa "recusa destino que já existe" test $? -ne 0

cria --nome "Meu App" --funcao MEUAPP --destino "$BASE/x1" --sem-git > "$BASE/e1.txt" 2>&1
checa "recusa nome com maiúscula ou espaço" bash -c '[[ $1 -ne 0 ]] && grep -qi "nome" "$2" && [[ ! -e "$3" ]]' _ $? "$BASE/e1.txt" "$BASE/x1"

cria --nome meu-app --funcao U_MEU --destino "$BASE/x2" --sem-git > "$BASE/e2.txt" 2>&1
checa "recusa função com U_" bash -c '[[ $1 -ne 0 ]] && grep -qi "fun" "$2"' _ $? "$BASE/e2.txt"

cria --nome meu-app --funcao MUITOLONGA --destino "$BASE/x3" --sem-git > /dev/null 2>&1
checa "recusa função com mais de 8 caracteres" test $? -ne 0

rm -rf "$BASE"
echo
echo "Resultado: $PASSOS ok, $FALHAS falha(s)${PWSH:+ (PowerShell: $PWSH)}"
[[ $FALHAS -eq 0 ]]
