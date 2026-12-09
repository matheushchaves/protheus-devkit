<#
Liga o Smart View ao Protheus local (Windows; também roda no PowerShell 7).
Rode depois do assistente do agente (http://localhost:7019).

Uso: ferramentas/liga-smartview.ps1

1. Espera o servidor do Smart View responder (até 5 minutos).
2. Grava a URL pública do Smart View no Protheus (o mesmo que o Configurador faz).
3. Cadastra no Smart View o conector nativo "Protheus devkit" (se ainda não existir).

O assistente tenta os passos 2 e 3 sozinho, mas pode desistir antes de o servidor subir.
Rodar este script de novo não duplica nada.
Usuário e senha: .env.local (veja .env.local.example). A senha nunca é exibida.
#>

. (Join-Path $PSScriptRoot 'lib/comum.ps1')

$SvLocal = 'http://localhost:7017'
$SvPublico = 'http://smartview.localhost:7017'
$RestBase = 'http://localhost:8081/rest'
$ConectorNome = 'Protheus devkit'
$ConectorEndereco = 'http://appserver:8081/rest'
$EsperaMaxima = 300

Assert-Servico 'smartview'
Assert-Servico 'appserver'
$cred = Get-Credenciais
$basic = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("$($cred.Usuario):$($cred.Senha)"))

# Chamada HTTP que devolve código e corpo, sem exceção para códigos de erro (PowerShell 5.1 e 7).
function Invoke-Http([string]$Metodo, [string]$Url, [hashtable]$Cabecalhos = @{}, [string]$Corpo = '', [int]$Limite = 180) {
    $params = @{ Method = $Metodo; Uri = $Url; Headers = $Cabecalhos; UseBasicParsing = $true; TimeoutSec = $Limite }
    if ($Corpo) { $params.Body = $Corpo; $params.ContentType = 'application/json' }
    try {
        $r = Invoke-WebRequest @params
        return @{ Codigo = [int]$r.StatusCode; Corpo = [string]$r.Content }
    } catch {
        $resposta = $_.Exception.Response
        if ($null -eq $resposta) { return @{ Codigo = 0; Corpo = $_.Exception.Message } }
        return @{ Codigo = [int]$resposta.StatusCode; Corpo = [string]$_.ErrorDetails.Message }
    }
}

# Campo de um JSON, ou o texto cru se não for JSON.
function Get-Campo([string]$Json, [string]$Campo) {
    try { return ($Json | ConvertFrom-Json).$Campo } catch { return $Json }
}

# 1. Servidor do Smart View no ar
Write-Host "Esperando o Smart View responder em $SvLocal..."
$inicio = Get-Date
while ((Invoke-Http 'GET' "$SvLocal/_/health/readiness" -Limite 5).Codigo -ne 200) {
    if (((Get-Date) - $inicio).TotalSeconds -gt $EsperaMaxima) {
        Write-Erro "O Smart View não respondeu em $($EsperaMaxima / 60) minutos."
        Write-Erro 'Conclua o assistente em http://localhost:7019 e veja: docker compose logs smartview'
        exit 1
    }
    Start-Sleep -Seconds 5
}
Write-Host 'Smart View no ar.'

# 2. URL pública no Protheus (o Protheus testa a URL antes de gravar)
$corpo = @{ smartViewPublicUri = $SvPublico; smartViewHealthCheckUri = "$SvPublico/_/health/readiness" } | ConvertTo-Json -Compress
$r = Invoke-Http 'POST' "$RestBase/.well-known/integrations/smartview" @{ Authorization = $basic } $corpo
if ($r.Codigo -eq 401) {
    Write-Erro 'O Protheus recusou o usuário ou a senha (confira o .env.local).'
    exit 1
}
if ($r.Codigo -lt 200 -or $r.Codigo -ge 300) {
    Write-Erro "O Protheus não gravou a URL pública (HTTP $($r.Codigo)): $(Get-Campo $r.Corpo 'message')"
    exit 1
}
Write-Host "URL pública gravada no Protheus: $SvPublico"

# 3. Conector nativo no Smart View
$emissor = $null
try { $emissor = @((Invoke-Http 'GET' "$SvLocal/api/security/issuers").Corpo | ConvertFrom-Json)[0].issuer } catch { }
if (-not $emissor) {
    Write-Erro 'O Smart View não tem o Protheus como provedor de login. Refaça o assistente em http://localhost:7019.'
    exit 1
}
$r = Invoke-Http 'POST' "$SvLocal/api/security/token?grant_type=password&issuer=$([uri]::EscapeDataString($emissor))" @{ Authorization = $basic } '{}'
$token = $null
if ($r.Codigo -eq 200) { $token = Get-Campo $r.Corpo 'access_token' }
if (-not $token) {
    Write-Erro "Login no Smart View falhou (HTTP $($r.Codigo)). Confira o usuário e a senha no .env.local."
    exit 1
}
$bearer = @{ Authorization = "Bearer $token" }

$conectores = @()
try { $conectores = @((Invoke-Http 'GET' "$SvLocal/api/connectors/resources" $bearer -Limite 60).Corpo | ConvertFrom-Json) } catch { }
if (@($conectores | Where-Object { $_.displayName -eq $ConectorNome }).Count -gt 0) {
    Write-Host "Conector `"$ConectorNome`" já existe."
} else {
    $corpo = @{ type = 'Native'; displayName = $ConectorNome; address = $ConectorEndereco } | ConvertTo-Json -Compress
    $r = Invoke-Http 'POST' "$SvLocal/api/connectors/resources" $bearer $corpo -Limite 300
    if ($r.Codigo -lt 200 -or $r.Codigo -ge 300) {
        Write-Erro "O Smart View não cadastrou o conector (HTTP $($r.Codigo)): $($r.Corpo)"
        exit 1
    }
    Write-Host "Conector `"$ConectorNome`" cadastrado ($ConectorEndereco)."
}

Write-Host ''
Write-Host "Pronto. Abra $SvPublico e entre com o usuário do Protheus."
