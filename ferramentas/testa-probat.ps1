<#
Roda os testes unitários PROBAT (TLPP) já compilados no RPO do Docker local (Windows; também roda no PowerShell 7).

Uso: ferramentas/testa-probat.ps1 [<teste.tlpp>...]

- Sem argumento: todos os testes do RPO. Com argumentos: só os desses fontes (vale o nome do arquivo).
- Compile o código e os testes antes, com ferramentas/compila.ps1.
- Uma linha por caso (ok, FALHA, ERRO, PULOU) e um resumo. Leva cerca de 30 s.
- O resultado (XML) e a saída do appserver ficam em ferramentas/.testa-probat/ (trocados a cada execução).
- Sai com código 1 se algum teste falhar ou se nenhum teste for encontrado.
#>
param(
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Argumentos
)

. (Join-Path $PSScriptRoot 'lib/comum.ps1')

$uso = 'Uso: ferramentas/testa-probat.ps1 [<teste.tlpp>...]'
$saida = Join-Path $Raiz 'ferramentas/.testa-probat'
$config = Join-Path $Raiz 'config/appserver.ini'
$pastaContainer = '/tmp/devkit-probat'
$trava = "$pastaContainer/trava"
$iniNome = 'appserver_probat.ini'
$xmlNome = 'devkit_probat.xml'
$limiteSegundos = 600
$utf8 = New-Object System.Text.UTF8Encoding($false)

$fontes = @()
foreach ($arg in @($Argumentos)) {
    if (-not $arg) { continue }
    if ($arg -in @('-h', '--help', '-?')) { Write-Output $uso; exit 0 }
    if ($arg.StartsWith('-')) { Write-Erro "Opção desconhecida: $arg"; exit 2 }
    $nome = Split-Path -Leaf $arg
    if ($nome -notmatch '\.tlpp$') { Write-Erro "O teste PROBAT é um fonte .tlpp: $arg"; exit 2 }
    $fontes += $nome
}

Assert-Servico 'appserver'
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Erro 'Node.js não encontrado. Instale a versão LTS em https://nodejs.org e rode de novo.'
    exit 1
}

# Seção [nome] de um INI, sem diferenciar maiúsculas, até a próxima seção.
function Get-SecaoIni([string[]]$Linhas, [string]$Nome) {
    $alvo = "[$($Nome.ToLowerInvariant())]"
    $dentro = $false
    $resultado = New-Object System.Collections.Generic.List[string]
    foreach ($linha in $Linhas) {
        if ($linha -match '^\s*\[') { $dentro = (($linha -replace '\s', '').ToLowerInvariant() -eq $alvo) }
        if ($dentro) { $resultado.Add($linha) }
    }
    return $resultado.ToArray()
}

$linhasConfig = [IO.File]::ReadAllLines($config)
$ambienteIni = @(Get-SecaoIni $linhasConfig $AppserverAmbiente)
if ($ambienteIni.Count -eq 0) { Write-Erro "Seção [$AppserverAmbiente] não encontrada em config/appserver.ini."; exit 1 }
$rootpath = ''
foreach ($linha in $ambienteIni) {
    if ($linha -match '^\s*rootpath\s*=\s*(.*?)\s*$') { $rootpath = $Matches[1]; break }
}
if (-not $rootpath) { Write-Erro "rootpath não encontrado na seção [$AppserverAmbiente] de config/appserver.ini."; exit 1 }

# Roda os testes e devolve o código de saída. A limpeza fica no finally, lá embaixo.
function Invoke-TestaProbat([string]$Tmp) {
    $iniLocal = Join-Path $Tmp $iniNome
    $conteudo = @($ambienteIni) + @('') + @(Get-SecaoIni $linhasConfig 'licenseclient') + @('') +
        [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'lib/probat.ini'))
    [IO.File]::WriteAllText($iniLocal, (($conteudo -join "`n") + "`n"), $utf8)

    Invoke-Compose @('exec', '-T', 'appserver', 'mkdir', '-p', $pastaContainer) *> $null
    $criouPasta = ($LASTEXITCODE -eq 0)
    Invoke-Compose @('cp', (Join-Path $PSScriptRoot 'lib/probat-roda.sh'), "appserver:$pastaContainer/probat-roda.sh") *> $null
    if (-not $criouPasta -or $LASTEXITCODE -ne 0) {
        Write-Erro 'Não foi possível copiar o script do PROBAT para o container do appserver.'
        return 1
    }

    # Uma execução por vez (trava com o PID do processo que roda os testes).
    Invoke-Compose @('exec', '-T', 'appserver', 'sh', "$pastaContainer/probat-roda.sh", 'trava') | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Erro "Já há um testa-probat rodando. Se não houver, libere (na raiz do repositório) com: docker compose exec appserver rm -rf $trava"
        return 1
    }
    $script:travaMinha = $true

    # O -ini= do appserver só aceita um nome de arquivo na pasta dele.
    Invoke-Compose @('cp', $iniLocal, "appserver:/opt/totvs/appserver/$iniNome") *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Erro 'Não foi possível copiar o INI do PROBAT para o container do appserver.'
        return 1
    }

    if (Test-Path -LiteralPath $saida) { Remove-Item -Recurse -Force -LiteralPath $saida }
    New-Item -ItemType Directory -Force -Path $saida | Out-Null
    $argsRun = @()
    if ($fontes.Count -gt 0) { $argsRun = @('type:source') + $fontes }
    Write-Output 'Rodando os testes PROBAT (cerca de 30 s)...'
    $saidaRun = Invoke-Compose (@('exec', '-T', 'appserver', 'sh', "$pastaContainer/probat-roda.sh", 'roda',
            $rootpath, $AppserverAmbiente, $xmlNome, $iniNome, "$limiteSegundos") + $argsRun) 2>&1 |
        ForEach-Object { "$_" }
    $codigoRun = $LASTEXITCODE
    $saidaTxt = Join-Path $saida 'saida.txt'
    [IO.File]::WriteAllLines($saidaTxt, [string[]]@($saidaRun), $utf8)
    if ($codigoRun -eq 124) {
        Write-Erro "Tempo esgotado ($($limiteSegundos / 60) minutos). Veja ferramentas/.testa-probat/saida.txt."
        return 1
    }

    $resultado = Join-Path $saida 'resultado.xml'
    Invoke-Compose @('cp', "appserver:$rootpath/system/$xmlNome", $resultado) *> $null
    if (-not (Test-Path -LiteralPath $resultado) -or (Get-Item -LiteralPath $resultado).Length -eq 0) {
        Write-Erro 'O PROBAT não gerou resultado. Fim da saída (ferramentas/.testa-probat/saida.txt):'
        @($saidaRun) | Select-Object -Last 20 | ForEach-Object { [Console]::Error.WriteLine($_) }
        return 1
    }

    & node (Join-Path $PSScriptRoot 'lib/testa-probat-formata.mjs') $resultado | ForEach-Object { Write-Output $_ }
    return $LASTEXITCODE
}

$tmp = Join-Path ([IO.Path]::GetTempPath()) ('devkit-probat.' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
$script:travaMinha = $false
$codigo = 1
try {
    # A função escreve as linhas na saída e termina com o código de saída (número).
    Invoke-TestaProbat $tmp | ForEach-Object { if ($_ -is [int]) { $codigo = $_ } else { Write-Output $_ } }
} finally {
    Remove-Item -Recurse -Force -LiteralPath $tmp -ErrorAction SilentlyContinue
    if ($script:travaMinha) {
        # Também para o appserver dos testes, se ainda estiver rodando (Ctrl+C).
        Invoke-Compose @('exec', '-T', 'appserver', 'sh', "$pastaContainer/probat-roda.sh", 'libera', $iniNome) *> $null
    }
}
exit $codigo
