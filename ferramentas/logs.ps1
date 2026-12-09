<#
Mostra o console.log do appserver do Docker local (Windows; também roda no PowerShell 7).

Uso: ferramentas/logs.ps1 [-Linhas N] [-Erros]

-Linhas N  quantas linhas do fim do log ler (padrão: 100)
-Erros     mostra só as linhas de erro, com 3 linhas de contexto depois
#>
param([int]$Linhas = 100, [switch]$Erros)

. (Join-Path $PSScriptRoot 'lib/comum.ps1')

if ($Linhas -lt 1) { Write-Erro '-Linhas precisa ser um número maior que zero.'; exit 2 }
Assert-Servico 'appserver'
$log = '/opt/totvs/appserver/console.log'
# O console.log é gravado em CP1252; a conversão para UTF-8 acontece dentro do container.
$comando = "tail -n $Linhas $log | iconv -c -f CP1252 -t UTF-8"
if ($Erros) { $comando += " | grep -a -E -A3 'THREAD ERROR|\[ERROR\]|\[FATAL\]|Error - ' || true" }
Invoke-Compose @('exec', '-T', 'appserver', 'sh', '-c', $comando)
exit $LASTEXITCODE
