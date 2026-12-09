<#
Roda um teste TIR (interface do WebApp) contra o Protheus do Docker local, com a imagem oficial (Windows; também roda no PowerShell 7).

Uso: ferramentas/testa-tir.ps1 <teste.py>

- <teste.py>: TESTCASE ou TESTSUITE no padrão da skill tir-test-generator.
- O devkit completa o config.json com endereço, ambiente, usuário e senha (de .env.local).
  Não grave senha no config.json do teste.
- Saída, log e capturas de tela ficam em ferramentas/.testa-tir/ (trocados a cada teste).
- Sai com código 1 se algum teste falhar. No Mac com Apple Silicon, o navegador roda emulado e fica lento.
#>
param(
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Argumentos
)

. (Join-Path $PSScriptRoot 'lib/comum.ps1')

$uso = 'Uso: ferramentas/testa-tir.ps1 <teste.py>'
if (-not $Argumentos -or $Argumentos.Count -eq 0) { Write-Output $uso; exit 2 }
if ($Argumentos[0] -in @('-h', '--help', '-?')) { Write-Output $uso; exit 0 }
if ($Argumentos.Count -gt 1) { Write-Erro 'Passe um teste por vez.'; exit 2 }
$teste = $Argumentos[0]
if ($teste.StartsWith('-')) { Write-Erro "Opção desconhecida: $teste"; exit 2 }
if (-not (Test-Path -LiteralPath $teste -PathType Leaf)) { Write-Erro "Arquivo não encontrado: $teste"; exit 2 }
if (-not $teste.EndsWith('.py')) { Write-Erro "O teste TIR é um arquivo .py: $teste"; exit 2 }
$caminho = (Resolve-Path -LiteralPath $teste).Path
$pasta = Split-Path -Parent $caminho
$nome = Split-Path -Leaf $caminho

$versoes = @{}
foreach ($linha in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'ia.env'))) {
    if ($linha -match '^\s*([A-Z_]+)=(.*)$') { $versoes[$Matches[1]] = $Matches[2].Trim() }
}
$imagem = "totvsengpro/tir:$($versoes['TIR_TAG'])"
$saida = Join-Path $Raiz 'ferramentas/.testa-tir'

Assert-Servico 'appserver'
$credenciais = Get-Credenciais

# Rede do Docker Compose em que o appserver está: o navegador do TIR chega nele pelo nome.
$idAppserver = Invoke-Compose @('ps', '-q', 'appserver')
$rede = (& docker inspect -f '{{range $nome, $_ := .NetworkSettings.Networks}}{{$nome}} {{end}}' $idAppserver).Trim().Split(' ')[0]
if (-not $rede) { Write-Erro 'Rede do appserver não encontrada.'; exit 1 }

# A partir da 12.1.2410, a tela de login do WebApp é em PO UI.
$release = 0
foreach ($linha in [IO.File]::ReadAllLines((Join-Path $Raiz '.env'))) {
    if ($linha -match '^PROTHEUS_RELEASE=(\d+)') { $release = [int]$Matches[1] }
}
$loginPoui = '0'
if ($release -ge 2410) { $loginPoui = '1' }

Remove-Item -LiteralPath $saida -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $saida | Out-Null

& docker image inspect $imagem *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Baixando o TIR ($imagem, cerca de 1 GB, só na primeira vez)..."
    & docker pull --platform linux/amd64 $imagem | Out-Null
}

Write-Host "Rodando $nome (release $release)..."
# A senha vai por variável de ambiente (-e sem valor): não aparece na linha de comando.
$env:PROTHEUS_USER = $credenciais.Usuario
$env:PROTHEUS_PASSWORD = $credenciais.Senha
# Com -u, o usuário não existe no container: USER e LOGNAME dão o nome que o TIR pede.
$usuarioContainer = @()
if (-not $EhWindows) { $usuarioContainer = @('-u', "$(& id -u):$(& id -g)") }
try {
    & docker run --rm --platform linux/amd64 --network $rede --shm-size 2g @usuarioContainer `
        -e HOME=/tmp -e USER=devkit -e LOGNAME=devkit -e TZ=America/Sao_Paulo `
        -e 'TIR_URL=http://appserver:1234/webapp/' -e "TIR_AMBIENTE=$AppserverAmbiente" -e "TIR_LOGIN_POUI=$loginPoui" `
        -e PROTHEUS_USER -e PROTHEUS_PASSWORD `
        -v "${pasta}:/teste:ro" -v "${saida}:/saida" -v "$(Join-Path $Raiz 'ferramentas/lib'):/devkit:ro" `
        $imagem python3 /devkit/testa-tir-roda.py /teste $nome /saida
    $codigo = $LASTEXITCODE
} finally {
    Remove-Item Env:PROTHEUS_PASSWORD -ErrorAction SilentlyContinue
    Remove-Item Env:PROTHEUS_USER -ErrorAction SilentlyContinue
}

if ($codigo -eq 0) {
    Write-Host "OK: teste TIR passou. Log e capturas: $saida"
    exit 0
}
Write-Erro "Teste TIR falhou (código $codigo). Veja o log e as capturas de tela em $saida"
exit 1
