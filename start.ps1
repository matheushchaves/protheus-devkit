param(
    # Release do Protheus: nome de um arquivo em releases/ (ex.: 2510, 2410, 2310, 2210).
    # O RPO (tttm120.rpo) e o dicionario (sxsbra.txt, sx2.unq) na raiz precisam ser DA MESMA release.
    [string]$Release = "2510",
    # Sobe tambem o TOTVS Smart View (http://localhost:7019 e :7017).
    [switch]$ComSmartView
)
# Sobe o ambiente Protheus em Docker. Feito para o Windows (PowerShell 5.1+),
# mas tambem roda com PowerShell 7 no macOS/Linux. Nesses sistemas, ./start.sh faz o mesmo.

Set-Location -Path $PSScriptRoot

$releaseFile = Join-Path "releases" "$Release.env"
if (-not (Test-Path $releaseFile)) {
    $disponiveis = (Get-ChildItem releases -Filter *.env | ForEach-Object { $_.BaseName }) -join ", "
    throw "Release '$Release' desconhecida. Disponiveis: $disponiveis"
}

function Test-Docker {
    docker info *> $null
    return ($LASTEXITCODE -eq 0)
}

# 1. Docker disponivel? Tenta abrir o Docker Desktop no Windows e no macOS.
if (-not (Test-Docker)) {
    $onWindows = ($PSVersionTable.PSEdition -eq "Desktop") -or $IsWindows
    if ($onWindows) {
        $dockerDesktopPath = "C:\Program Files\Docker\Docker\Docker Desktop.exe"
        if (Test-Path $dockerDesktopPath) {
            Write-Host "Iniciando o Docker Desktop..."
            Start-Process -FilePath $dockerDesktopPath
        }
    } elseif ($IsMacOS) {
        Write-Host "Iniciando o Docker Desktop..."
        & open -a Docker
    }
    for ($i = 0; $i -lt 60 -and -not (Test-Docker); $i++) { Start-Sleep -Seconds 2 }
    if (-not (Test-Docker)) {
        throw "Docker nao esta rodando. Inicie o Docker e rode o script de novo."
    }
}

docker compose version *> $null
$useComposeV2 = ($LASTEXITCODE -eq 0)

# 2. Release escolhida -> .env lido pelo docker-compose.yml
Copy-Item -Force $releaseFile ".env"
if ($ComSmartView) {
    # Com o perfil no .env, todo "docker compose" seguinte (stop, start, ps, logs) inclui o Smart View.
    Add-Content -Path ".env" -Value "`nCOMPOSE_PROFILES=smartview"
}
$img = @{}
foreach ($linha in Get-Content ".env") {
    if ($linha -match '^\s*([A-Z_]+)=(.*)$') { $img[$Matches[1]] = $Matches[2].Trim() }
}
Write-Host "Protheus 12.1.$Release -> postgres $($img.POSTGRES_TAG) | dbaccess $($img.DBACCESS_TAG) | appserver $($img.APPSERVER_TAG) | license $($img.LICENSE_TAG)"

foreach ($arquivo in @("tttm120.rpo", "sxsbra.txt", "sx2.unq")) {
    if (-not (Test-Path $arquivo)) {
        Write-Warning "Arquivo $arquivo nao encontrado na raiz. Ele precisa ser da release 12.1.$Release."
    }
}

New-Item -ItemType Directory -Force -Path "custom", (Join-Path "pgadmin4" "storage") | Out-Null

# 3. dbaccess.ini gerado pela ferramenta oficial (! e @ sao trocados depois, para escapar do shell do container)
docker run --rm --platform linux/amd64 `
    -v "$($PWD.Path):/local" `
    --workdir=/local `
    "totvsengpro/dbaccess-postgres-dev:$($img.DBACCESS_TAG)" `
        /opt/totvs/dbaccess/tools/dbaccesscfg `
        -u postgres `
        -p postgres `
        -a protheus `
        -d postgres `
        -c '/usr/lib64/libodbc.so' `
        -o 'ConnectionMode=2;ConnectionString=DRIVER!{PostgreSQL}@SERVERNAME!postgres-db@PORT!5432@DATABASE!protheus@USERNAME!postgres@PASSWORD!postgres' `
        -g 'LicenseServer=license;LicensePort=5555'
if ($LASTEXITCODE -ne 0) { throw "Falha ao gerar o dbaccess.ini." }

# A senha cifrada que o dbaccesscfg grava nao e UTF-8: Get-Content/Set-Content (UTF-8 no PowerShell 7)
# troca esses bytes por U+FFFD, e o DBAccess deixa de entrar no Postgres. Latin-1 le e grava cada byte como esta.
# So a linha ConnectionString usa ! e @ no lugar de = e ;.
$latin1 = [System.Text.Encoding]::GetEncoding(28591)
$caminhoIni = Join-Path $PWD.Path "dbaccess.ini"
$textoIni = [System.IO.File]::ReadAllText($caminhoIni, $latin1)
$textoIni = [regex]::Replace($textoIni, '(?m)^ConnectionString=[^\r\n]*', { param($m) $m.Value -replace '!', '=' -replace '@', ';' })
# No Linux o arquivo nasce com dono root: apagar e criar de novo evita erro de permissao.
Remove-Item -Force $caminhoIni
[System.IO.File]::WriteAllText($caminhoIni, $textoIni, $latin1)

# 4. Sobe tudo
if ($useComposeV2) { docker compose up -d } else { docker-compose up -d }
if ($LASTEXITCODE -ne 0) { throw "Falha ao subir os containers." }

Write-Host ""
Write-Host "Pronto. Protheus Web: http://localhost:1234/webapp/  |  REST: http://localhost:8081/rest  |  pgAdmin: http://localhost:5050"
if ($ComSmartView) {
    Write-Host "Smart View: assistente em http://localhost:7019, depois ferramentas/liga-smartview.ps1  |  uso: http://smartview.localhost:7017 (README, secao Smart View)"
}
Write-Host "Acompanhe a carga inicial do dicionario com: docker compose exec appserver tail -f /opt/totvs/appserver/console.log"
