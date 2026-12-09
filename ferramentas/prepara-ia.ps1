<#
Prepara os recursos de IA do protheus-devkit (Windows; também roda no PowerShell 7 do macOS/Linux):
 - skills oficiais da TOTVS em .claude/skills/ e .agents/skills/
 - regras oficiais de código em .agents/totvs/AGENTS.md
 - compilador advpls em ferramentas/.tds-ls/

Uso: ferramentas/prepara-ia.ps1 [-ComSuperpowers]
As versões ficam em ferramentas/ia.env.
#>
param([switch]$ComSuperpowers)

. (Join-Path $PSScriptRoot 'lib/comum.ps1')

$versoes = @{}
foreach ($linha in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'ia.env'))) {
    if ($linha -match '^\s*([A-Z_]+)=(.*)$') { $versoes[$Matches[1]] = $Matches[2].Trim() }
}
$versaoSkills = $versoes['TOTVS_SKILLS_VERSION']
$versaoTdsLs = $versoes['TDS_LS_VERSION']

foreach ($cmd in @('node', 'npm')) {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
        Write-Erro 'Node.js não encontrado. Instale a versão LTS em https://nodejs.org e rode de novo.'
        exit 1
    }
}

[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('devkit-prepara.' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $url = "https://github.com/totvs/engpro-advpl-tlpp-skills/releases/download/$versaoSkills"
    Write-Output "Baixando skills oficiais da TOTVS ($versaoSkills)..."
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest -Uri "$url/skills.zip" -OutFile (Join-Path $tmp 'skills.zip') -UseBasicParsing
    Invoke-WebRequest -Uri "$url/AGENTS.md" -OutFile (Join-Path $tmp 'AGENTS.md') -UseBasicParsing
    Expand-Archive -Path (Join-Path $tmp 'skills.zip') -DestinationPath (Join-Path $tmp 'zip') -Force

    $colecoes = @('advpl-tlpp')
    if ($ComSuperpowers) { $colecoes += 'superpowers' }
    $destinos = @((Join-Path $Raiz '.claude/skills'), (Join-Path $Raiz '.agents/skills'))
    $pastaTotvs = Join-Path $Raiz '.agents/totvs'
    $registro = Join-Path $pastaTotvs 'instaladas.txt'
    foreach ($pasta in @($pastaTotvs) + $destinos) { New-Item -ItemType Directory -Force -Path $pasta | Out-Null }

    # Remove só o que a instalação anterior colocou; skills do usuário ficam.
    if (Test-Path -LiteralPath $registro) {
        foreach ($item in [IO.File]::ReadAllLines($registro)) {
            if (-not $item -or $item.Contains('/') -or $item.Contains('\') -or $item.StartsWith('.')) { continue }
            foreach ($destino in $destinos) {
                $alvo = Join-Path $destino $item
                if (Test-Path -LiteralPath $alvo) { Remove-Item -LiteralPath $alvo -Recurse -Force }
            }
        }
    }

    $instaladas = New-Object System.Collections.Generic.List[string]
    foreach ($colecao in $colecoes) {
        $origem = Join-Path $tmp "zip/skills/$colecao"
        if (-not (Test-Path -LiteralPath $origem)) { Write-Erro "Coleção '$colecao' não encontrada no pacote."; exit 1 }
        foreach ($pasta in Get-ChildItem -LiteralPath $origem -Directory) {
            # Skills e a pasta references/ compartilhada (as skills apontam para ../references/).
            if (-not (Test-Path -LiteralPath (Join-Path $pasta.FullName 'SKILL.md')) -and $pasta.Name -ne 'references') { continue }
            foreach ($destino in $destinos) {
                $alvo = Join-Path $destino $pasta.Name
                if (Test-Path -LiteralPath $alvo) { Remove-Item -LiteralPath $alvo -Recurse -Force }
                Copy-Item -LiteralPath $pasta.FullName -Destination $alvo -Recurse
            }
            $instaladas.Add($pasta.Name)
        }
    }
    [IO.File]::WriteAllLines($registro, $instaladas)
    Copy-Item -LiteralPath (Join-Path $tmp 'AGENTS.md') -Destination (Join-Path $pastaTotvs 'AGENTS.md') -Force
    [IO.File]::WriteAllText((Join-Path $pastaTotvs 'versao.txt'), "$versaoSkills`n")
    Write-Output ("Skills instaladas: {0} em .claude/skills/ e .agents/skills/" -f @($instaladas | Where-Object { $_ -ne 'references' }).Count)
}
finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Output "Instalando o compilador advpls (@totvs/tds-ls $versaoTdsLs)..."
$npm = 'npm'
if ($EhWindows) { $npm = 'npm.cmd' }
& $npm install --prefix $TdsLsDir --no-audit --no-fund --loglevel=error "@totvs/tds-ls@$versaoTdsLs" *> $null
if ($LASTEXITCODE -ne 0) { Write-Erro 'Falha ao instalar @totvs/tds-ls com o npm.'; exit 1 }
$advpls = Get-CaminhoAdvpls
if (-not $EhWindows) { & chmod +x $advpls }
$versao = & $advpls --version 2>&1 | Select-Object -First 1
Write-Output "advpls: $versao"
Write-Output 'Pronto.'
