<#
Compila fontes ADVPL/TLPP no appserver do Docker local (Windows; também roda no PowerShell 7 do macOS/Linux).

Uso: ferramentas/compila.ps1 [-SemReinicio] <fonte> [<fonte>...]

- Fontes em UTF-8 (como os agentes de IA gravam) são convertidos para CP1252.
- Usuário e senha vêm de .env.local (padrão: admin, senha vazia).
- Sai com código diferente de 0 se algum fonte não compilar.
- Depois de compilar com sucesso, reinicia o appserver: toda compilação derruba
  o REST e a porta multiprotocolo. -SemReinicio pula esse passo.
#>
param(
    [switch]$SemReinicio,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Arquivos
)

. (Join-Path $PSScriptRoot 'lib/comum.ps1')

if (-not $Arquivos -or $Arquivos.Count -eq 0) {
    Write-Output 'Uso: ferramentas/compila.ps1 [-SemReinicio] <fonte> [<fonte>...]'
    exit 2
}

$advpls = Get-CaminhoAdvpls
if (-not (Test-Path -LiteralPath $advpls)) { Write-Erro 'Compilador não instalado. Rode ferramentas/prepara-ia.ps1.'; exit 1 }
Assert-Servico 'appserver'
$credenciais = Get-Credenciais
$senha = $credenciais.Senha

# Converte o fonte de UTF-8 para CP1252 quando necessário. Fonte só ASCII ou já em CP1252 fica como está.
function ConvertTo-Cp1252([string]$Caminho) {
    $bytes = [IO.File]::ReadAllBytes($Caminho)
    $temAcento = $false
    foreach ($b in $bytes) { if ($b -ge 0x80) { $temAcento = $true; break } }
    if (-not $temAcento) { return $true }
    $utf8Estrito = New-Object System.Text.UTF8Encoding($false, $true)
    try { $texto = $utf8Estrito.GetString($bytes) } catch { return $true }
    if ($texto.Length -gt 0 -and $texto[0] -eq [char]0xFEFF) { $texto = $texto.Substring(1) }
    $cp1252 = Get-Cp1252Estrito
    try {
        $novo = $cp1252.GetBytes($texto)
    } catch {
        $numero = 0
        foreach ($linha in ($texto -split "`n")) {
            $numero++
            try { [void]$cp1252.GetBytes($linha) } catch {
                Write-Erro "${Caminho}:$numero tem caractere sem equivalente em CP1252. Troque o caractere e compile de novo."
                return $false
            }
        }
        Write-Erro "${Caminho}: não foi possível converter para CP1252."
        return $false
    }
    [IO.File]::WriteAllBytes($Caminho, $novo)
    Write-Aviso "Convertido de UTF-8 para CP1252: $Caminho"
    return $true
}

$fontes = New-Object System.Collections.Generic.List[string]
foreach ($arquivo in $Arquivos) {
    if (-not (Test-Path -LiteralPath $arquivo -PathType Leaf)) { Write-Erro "Arquivo não encontrado: $arquivo"; exit 2 }
    $absoluto = (Resolve-Path -LiteralPath $arquivo).Path
    if ($absoluto.Contains(',') -or $absoluto.Contains(';')) { Write-Erro "Caminho com vírgula ou ponto e vírgula não é aceito: $absoluto"; exit 2 }
    # Só fontes ADVPL/TLPP mudam de encoding; recursos (.app, imagens, .html) vão como estão.
    $extensoesFonte = @('.prw', '.prx', '.prg', '.tlpp', '.ch', '.th', '.aph', '.apw', '.ahu', '.apl', '.ppx', '.ppp')
    if ($extensoesFonte -contains [IO.Path]::GetExtension($absoluto).ToLowerInvariant()) {
        if (-not (ConvertTo-Cp1252 $absoluto)) { exit 1 }
    }
    $fontes.Add($absoluto)
}

function Remove-Senha([string[]]$Linhas) {
    if (-not $senha) { return $Linhas }
    return @($Linhas | Where-Object { -not $_.Contains($senha) })
}

# Gera o roteiro, roda o advpls e mostra o resultado. Devolve o código de saída.
function Invoke-Compilacao([string]$Pasta) {
    $roteiro = Join-Path $Pasta 'compila.ini'
    $nl = "`n"
    if ($EhWindows) { $nl = "`r`n" }
    $linhas = @(
        'showConsoleOutput=true', '',
        '[authentication]', 'action=authentication', 'server=localhost', "port=$AppserverPorta", 'secure=0', 'build=AUTO',
        "environment=$AppserverAmbiente", "user=$($credenciais.Usuario)", "psw=$senha", '',
        '[compile]', 'action=compile', ('program=' + ($fontes -join ',')), 'recompile=T', ('includes=' + (Join-Path $Raiz 'includes'))
    )
    [IO.File]::WriteAllText($roteiro, (($linhas -join $nl) + $nl), [Text.Encoding]::GetEncoding(1252))

    $saida = @(& $advpls cli $roteiro 2>&1 | ForEach-Object { "$_" })
    $codigo = $LASTEXITCODE
    $autenticou = (@($saida -match 'User authenticated successfully').Count -gt 0)
    $detectou = (@($saida -match 'Appserver detected').Count -gt 0)
    if (-not $autenticou -and $detectou) {
        # Logo depois de outra compilação, o appserver ainda está reiniciando serviços e pode recusar o login.
        Write-Aviso 'Autenticação não concluída; o appserver pode estar ocupado. Tentando de novo em 10s...'
        Start-Sleep -Seconds 10
        $saida = @(& $advpls cli $roteiro 2>&1 | ForEach-Object { "$_" })
        $codigo = $LASTEXITCODE
        $autenticou = (@($saida -match 'User authenticated successfully').Count -gt 0)
    }

    if (-not $autenticou) {
        if ($detectou) {
            Write-Erro "Falha na autenticação do usuário '$($credenciais.Usuario)'. Confira PROTHEUS_USER e PROTHEUS_PASSWORD em .env.local."
        } else {
            Write-Erro "Não foi possível conectar ao appserver em localhost:$AppserverPorta."
            Remove-Senha @($saida -match '\[ERROR\]') | ForEach-Object { [Console]::Error.WriteLine($_) }
        }
        return 1
    }

    Remove-Senha @($saida -match '\[SUCCESS\]|\[SERVER MESSAGE\]|\[ERROR\]|\[WARN') | ForEach-Object { Write-Host ($_ -replace '^\[INFO\] ', '') }

    if ($codigo -ne 0 -or @($saida -match 'All files compiled successfully').Count -eq 0) {
        Write-Erro 'Compilação falhou. Corrija os erros acima e compile de novo.'
        return 1
    }
    Write-Host ("OK: {0} fonte(s) compilado(s) no ambiente {1}." -f $fontes.Count, $AppserverAmbiente)
    return 0
}

# O roteiro do advpls tem a senha: fica numa pasta temporária do usuário e é apagado ao sair.
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('devkit-compila.' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmp | Out-Null
if (-not $EhWindows) { & chmod 700 $tmp }
try {
    $codigoSaida = Invoke-Compilacao $tmp
}
finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
if ($codigoSaida -ne 0) { exit $codigoSaida }

if ($SemReinicio) {
    Write-Aviso 'Sem reinício: o REST e o login do WebApp ficam fora do ar até reiniciar o appserver.'
} else {
    Write-Output 'Reiniciando o appserver para religar REST e WebApp...'
    if (-not (Restart-Appserver)) { exit 1 }
}
