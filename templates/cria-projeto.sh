#!/usr/bin/env bash
# Cria um projeto PO UI a partir do template templates/po-ui (macOS/Linux).
#
# Uso: templates/cria-projeto.sh [--nome <app>] [--funcao <FUNCAO>] [--destino <pasta>] [--instalar] [--sem-git]
#
# --nome     nome do app no FWCallApp: minúsculas, números e hífen (ex.: pedidos-web)
# --funcao   User Function que abre o app (ex.: PEDWEB, vira U_PEDWEB): até 8 letras/números
# --destino  pasta do projeto (padrão: projetos/<nome> na raiz do devkit, ignorada pelo git)
# --instalar roda npm install no projeto novo
# --sem-git  não inicia um repositório git no projeto novo
# Sem --nome ou --funcao, o script pergunta.

set -euo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RAIZ="$(cd "$AQUI/.." && pwd)"
TEMPLATE="$AQUI/po-ui"
NOME_TEMPLATE="devkit-po-ui"
FUNCAO_TEMPLATE="DKPOUI"

erro() { echo "ERRO: $*" >&2; }

NOME=""
FUNCAO=""
DESTINO=""
INSTALAR=0
USAR_GIT=1
while [[ $# -gt 0 ]]; do
    case "$1" in
        --nome) NOME="${2:-}"; shift 2 ;;
        --funcao) FUNCAO="${2:-}"; shift 2 ;;
        --destino) DESTINO="${2:-}"; shift 2 ;;
        --instalar) INSTALAR=1; shift ;;
        --sem-git) USAR_GIT=0; shift ;;
        -h|--help) sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) erro "Opção desconhecida: $1"; exit 2 ;;
    esac
done

[[ -n "$NOME" ]] || read -r -p "Nome do app (minúsculas e hífen, ex.: pedidos-web): " NOME
[[ -n "$FUNCAO" ]] || read -r -p "User Function que abre o app (ex.: PEDWEB): " FUNCAO

if [[ ! "$NOME" =~ ^[a-z][a-z0-9-]{2,29}$ ]]; then
    erro "Nome do app inválido: '$NOME'. Use minúsculas, números e hífen (3 a 30 caracteres, começando por letra)."
    exit 2
fi
if [[ ! "$FUNCAO" =~ ^[A-Z][A-Z0-9]{2,7}$ ]]; then
    erro "Nome da função inválido: '$FUNCAO'. Use de 3 a 8 letras maiúsculas ou números, sem o prefixo U_."
    exit 2
fi

DESTINO="${DESTINO:-$RAIZ/projetos/$NOME}"
if [[ -e "$DESTINO" ]]; then
    erro "O destino já existe: $DESTINO"
    exit 2
fi

FONTE_NOVO="$(printf '%s' "$FUNCAO" | tr '[:upper:]' '[:lower:]').tlpp"
mkdir -p "$DESTINO"
# Copia o template sem dependências, builds e pacotes gerados.
(cd "$TEMPLATE" && tar --exclude=./node_modules --exclude=./dist --exclude=./.angular --exclude='*.app' -cf - .) \
    | (cd "$DESTINO" && tar -xf -)

# Troca os nomes do template nos arquivos de texto (binários ficam intactos).
grep -rIl -e "$NOME_TEMPLATE" -e "$FUNCAO_TEMPLATE" "$DESTINO" | while IFS= read -r arquivo; do
    NOME="$NOME" FUNCAO="$FUNCAO" perl -pi -e "s/\Q$NOME_TEMPLATE\E/\$ENV{NOME}/g; s/\Q$FUNCAO_TEMPLATE\E/\$ENV{FUNCAO}/g" "$arquivo"
done
mv "$DESTINO/protheus/dkpoui.tlpp" "$DESTINO/protheus/$FONTE_NOVO"

if [[ $USAR_GIT -eq 1 ]]; then
    (cd "$DESTINO" && git init -q && git add -A && git commit -q -m "Projeto $NOME criado a partir do template PO UI do protheus-devkit") \
        || echo "AVISO: não foi possível criar o commit inicial (confira git config user.name/user.email)." >&2
fi

if [[ $INSTALAR -eq 1 ]]; then
    (cd "$DESTINO" && npm install --no-audit --no-fund)
fi

echo "Projeto criado em: $DESTINO"
echo "Próximos passos:"
echo "  cd \"$DESTINO\""
[[ $INSTALAR -eq 1 ]] || echo "  npm install"
echo "  npm start          # desenvolve fora do Protheus (http://localhost:4200)"
echo "  npm run publica    # build, empacota $NOME.app e compila no Docker"
echo "  No Protheus, chame U_$FUNCAO pelo menu."
echo "  Para um repositório remoto: git remote add origin <url> && git push -u origin HEAD"
