#!/bin/sh
# Roda o PROBAT num segundo appserver, dentro do container do appserver.
# Chamado por ferramentas/testa-probat.sh e .ps1, que copiam este arquivo para o container.
#
# Uso: sh probat-roda.sh <rootpath> <ambiente> <xml> <ini> <limite em s> [type:source <fonte.tlpp>...]

raiz="$1"; ambiente="$2"; xml="$3"; ini="$4"; limite="$5"
shift 5

# Apaga o resultado anterior antes de rodar: nunca ler um XML velho.
rm -f "$raiz/system/$xml"
cd /opt/totvs/appserver || exit 97
# O -ini= só aceita um nome de arquivo na pasta do appserver.
exec timeout "$limite" ./appsrvlinux -console -consolelog -allowexit -ini="$ini" -run=tlpp.probat.run -env="$ambiente" "$@"
