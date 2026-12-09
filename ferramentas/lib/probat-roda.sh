#!/bin/sh
# Roda o PROBAT num segundo appserver, dentro do container do appserver.
# Chamado por ferramentas/testa-probat.sh e .ps1, que copiam este arquivo para /tmp/devkit-probat.
#
# Uso: sh probat-roda.sh trava
#      sh probat-roda.sh roda <rootpath> <ambiente> <xml> <ini> <limite em s> [type:source <fonte.tlpp>...]
#      sh probat-roda.sh libera <ini>

PASTA=/tmp/devkit-probat
TRAVA="$PASTA/trava"

# Uma execução por vez. A trava guarda o PID do processo que roda os testes.
# Trava com PID morto, ou sem PID há mais de 2 minutos, é de uma execução que caiu: retoma.
trava() {
    mkdir -p "$PASTA"
    mkdir "$TRAVA" 2>/dev/null && return 0
    pid="$(cat "$TRAVA/pid" 2>/dev/null)"
    if [ -n "$pid" ]; then
        kill -0 "$pid" 2>/dev/null && return 1
    elif [ -n "$(find "$TRAVA" -maxdepth 0 -mmin -2 2>/dev/null)" ]; then
        return 1
    fi
    rm -rf "$TRAVA" && mkdir "$TRAVA" || return 1
    echo "AVISO: trava esquecida de uma execução anterior foi liberada (nenhum testa-probat rodando)." >&2
}

roda() {
    raiz="$1"; ambiente="$2"; xml="$3"; ini="$4"; limite="$5"
    shift 5
    # O exec mantém o PID: é o do timeout, que repassa o TERM ao appserver.
    echo $$ > "$TRAVA/pid"
    # Apaga o resultado anterior antes de rodar: nunca ler um XML velho.
    rm -f "$raiz/system/$xml"
    cd /opt/totvs/appserver || exit 97
    # O -ini= só aceita um nome de arquivo na pasta do appserver.
    exec timeout -k 30 "$limite" ./appsrvlinux -console -consolelog -allowexit -ini="$ini" -run=tlpp.probat.run -env="$ambiente" "$@"
}

# Para o appserver dos testes, se ainda estiver rodando (Ctrl+C no host), e solta a trava.
libera() {
    pid="$(cat "$TRAVA/pid" 2>/dev/null)"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
        kill -TERM "$pid" 2>/dev/null
        n=0
        while kill -0 "$pid" 2>/dev/null && [ $n -lt 40 ]; do sleep 1; n=$((n + 1)); done
    fi
    rm -rf "$TRAVA" "/opt/totvs/appserver/$1"
}

acao="$1"
shift
case "$acao" in
    trava) trava ;;
    roda) roda "$@" ;;
    libera) libera "$1" ;;
    *) echo "Uso: sh probat-roda.sh trava | roda <...> | libera <ini>" >&2; exit 2 ;;
esac
