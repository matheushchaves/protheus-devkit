# Funções comuns dos scripts de ferramentas/ (Windows PowerShell 5.1 e PowerShell 7).
# Uso: . (Join-Path $PSScriptRoot 'lib/comum.ps1')

$Raiz = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$TdsLsDir = Join-Path $Raiz 'ferramentas/.tds-ls'
$AppserverPorta = 1234
$AppserverAmbiente = 'environment'
$RestUrl = 'http://localhost:8081/rest/healthcheck'
$EhWindows = ($env:OS -eq 'Windows_NT')

# No PowerShell 7 (.NET), o Windows-1252 precisa do provedor de code pages.
try { [Text.Encoding]::RegisterProvider([Text.CodePagesEncodingProvider]::Instance) } catch { }

# Saída e entrada de comandos nativos (docker, psql) em UTF-8.
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

function Write-Erro([string]$Mensagem) { [Console]::Error.WriteLine("ERRO: $Mensagem") }
function Write-Aviso([string]$Mensagem) { [Console]::Error.WriteLine("AVISO: $Mensagem") }

# Comando do Docker Compose (v2 ou legado), sempre apontando para a raiz do repositório.
function Get-Compose {
    $arquivo = Join-Path $Raiz 'docker-compose.yml'
    & docker compose version *> $null
    if ($LASTEXITCODE -eq 0) { return @('docker', 'compose', '--project-directory', $Raiz, '-f', $arquivo) }
    if (Get-Command docker-compose -ErrorAction SilentlyContinue) { return @('docker-compose', '--project-directory', $Raiz, '-f', $arquivo) }
    Write-Erro 'Docker Compose não encontrado. Instale e abra o Docker.'
    exit 1
}

# Roda o Docker Compose. O que vier pelo pipeline vai para a entrada padrão do comando (ex.: SQL para o psql).
function Invoke-Compose([string[]]$Argumentos) {
    $compose = Get-Compose
    $resto = @()
    if ($compose.Length -gt 1) { $resto = $compose[1..($compose.Length - 1)] }
    $entrada = @($input)
    if ($entrada.Count -gt 0) {
        $entrada | & $compose[0] @($resto + $Argumentos)
    } else {
        & $compose[0] @($resto + $Argumentos)
    }
}

# Falha se o serviço não estiver rodando.
function Assert-Servico([string]$Servico) {
    if (-not (Test-Path -LiteralPath (Join-Path $Raiz '.env'))) {
        Write-Erro 'Ambiente não iniciado. Rode ./start.ps1 na raiz do repositório.'
        exit 1
    }
    $rodando = Invoke-Compose @('ps', '--services', '--filter', 'status=running') 2>$null
    if (-not ($rodando -contains $Servico)) {
        Write-Erro "O serviço '$Servico' não está rodando. Rode ./start.ps1 (ou docker compose start)."
        exit 1
    }
}

# Caminho do advpls instalado por prepara-ia.
function Get-CaminhoAdvpls {
    $bin = Join-Path $TdsLsDir 'node_modules/@totvs/tds-ls/bin'
    if ($EhWindows) { return (Join-Path $bin 'windows/advpls.exe') }
    if ($IsMacOS) { return (Join-Path $bin 'mac/advpls') }
    return (Join-Path $bin 'linux/advpls')
}

# Usuário e senha: variável de ambiente > .env.local > padrão (admin, senha vazia).
function Get-Credenciais {
    $usuario = ''
    $senha = ''
    $arquivo = Join-Path $Raiz '.env.local'
    if (Test-Path -LiteralPath $arquivo) {
        foreach ($linha in [IO.File]::ReadAllLines($arquivo)) {
            $partes = $linha.TrimEnd("`r").Split(@('='), 2)
            if ($partes.Length -lt 2) { continue }
            if ($partes[0] -eq 'PROTHEUS_USER') { $usuario = $partes[1] }
            if ($partes[0] -eq 'PROTHEUS_PASSWORD') { $senha = $partes[1] }
        }
    }
    if ($env:PROTHEUS_USER) { $usuario = $env:PROTHEUS_USER }
    if ($env:PROTHEUS_PASSWORD) { $senha = $env:PROTHEUS_PASSWORD }
    if (-not $usuario) { $usuario = 'admin' }
    return @{ Usuario = $usuario; Senha = $senha }
}

# Encoding Windows-1252 que falha (em vez de trocar por '?') quando um caractere não existe.
function Get-Cp1252Estrito {
    try { [Text.Encoding]::RegisterProvider([Text.CodePagesEncodingProvider]::Instance) } catch { }
    return [Text.Encoding]::GetEncoding(1252, [Text.EncoderFallback]::ExceptionFallback, [Text.DecoderFallback]::ExceptionFallback)
}

# Reinicia o appserver e espera o REST responder (até 5 minutos).
function Restart-Appserver {
    Invoke-Compose @('restart', '-t', '30', 'appserver') *> $null
    if ($LASTEXITCODE -ne 0) { Write-Erro 'Falha ao reiniciar o appserver.'; return $false }
    $inicio = Get-Date
    while ($true) {
        try {
            $resposta = Invoke-WebRequest -Uri $RestUrl -UseBasicParsing -TimeoutSec 5
            if ($resposta.StatusCode -eq 200) { break }
        } catch { }
        if (((Get-Date) - $inicio).TotalSeconds -gt 300) {
            Write-Aviso 'O REST não respondeu em 5 minutos. Veja ferramentas/logs.ps1 -Erros.'
            return $false
        }
        Start-Sleep -Seconds 3
    }
    Write-Host ("Appserver pronto (REST respondendo) em {0}s." -f [int]((Get-Date) - $inicio).TotalSeconds)
    return $true
}
