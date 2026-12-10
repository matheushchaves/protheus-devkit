<#
Analisa fontes ADVPL/TLPP com o analisador oficial da TOTVS (regras SonarQube), em Docker (Windows; também roda no PowerShell 7).

Uso: ferramentas/analisa.ps1 <fonte|pasta> [<fonte|pasta>...]

- Pastas entram com as subpastas. Includes (.ch/.th) junto dos fontes também entram.
- Saída: fonte(linha) SEVERIDADE REGRA mensagem. Regras: https://sonar-rules.engpro.totvs.com.br
- Sai com código 1 se houver apontamento ERROR. WARN e INFO aparecem, mas não falham.
- Não altera os fontes. Precisa só do Docker (o ambiente Protheus pode estar parado).
#>
param(
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Entradas
)

. (Join-Path $PSScriptRoot 'lib/comum.ps1')

$uso = 'Uso: ferramentas/analisa.ps1 <fonte|pasta> [<fonte|pasta>...]'
if (-not $Entradas -or $Entradas.Count -eq 0) { Write-Output $uso; exit 2 }
foreach ($entrada in $Entradas) {
    if ($entrada -in @('-h', '--help', '-?')) { Write-Output $uso; exit 0 }
    if ($entrada.StartsWith('-')) { Write-Erro "Opção desconhecida: $entrada"; exit 2 }
}

$versoes = @{}
foreach ($linha in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'ia.env'))) {
    if ($linha -match '^\s*([A-Z_]+)=(.*)$') { $versoes[$Matches[1]] = $Matches[2].Trim() }
}
$imagem = "totvsengpro/advpl-tlpp-code-analyzer:$($versoes['ANALISADOR_TAG'])"

& docker info *> $null
if ($LASTEXITCODE -ne 0) { Write-Erro 'Docker não está rodando. Abra o Docker e rode de novo.'; exit 1 }

# Tipo do arquivo pela extensão: 'fonte', 'include' ou $null.
function Get-Tipo([string]$Nome) {
    $extensao = [IO.Path]::GetExtension($Nome).ToLowerInvariant()
    if ($extensao -match '^\.(pr.|tlpp|ppo)$') { return 'fonte' }
    if ($extensao -in @('.ch', '.th')) { return 'include' }
    return $null
}

# Arquivos de uma pasta e das subpastas, sem entrar em node_modules e .git.
function Get-ArquivosDaPasta([string]$Pasta) {
    foreach ($item in Get-ChildItem -LiteralPath $Pasta -Force) {
        if ($item.PSIsContainer) {
            if ($item.Name -in @('node_modules', '.git')) { continue }
            Get-ArquivosDaPasta $item.FullName
        } else {
            $item
        }
    }
}

# Pasta de trabalho dentro do repositório: o Colima e outros só compartilham a pasta do usuário com o Docker.
$base = Join-Path $Raiz 'ferramentas/.analisa'
$tmp = Join-Path $base ('execucao.' + [IO.Path]::GetRandomFileName())
$pastaFontes = Join-Path $tmp 'fontes'
$pastaIncludes = Join-Path $pastaFontes 'includes'
$pastaSaida = Join-Path $tmp 'saida'
New-Item -ItemType Directory -Force -Path $pastaIncludes, $pastaSaida | Out-Null
# Os .th do devkit (tlpp-probat.th, tlpp-doc.th e tlpp-i18n.th não vêm na imagem). A imagem troca os de mesmo nome pelos dela.
Get-ChildItem -LiteralPath (Join-Path $Raiz 'includes') -Filter '*.th' | Copy-Item -Destination $pastaIncludes -Force

# Toda saída para a tela vai por Write-Host ou Out-Host: o que sobra no pipeline vira o código de retorno.
function Invoke-Analise {
    # Nome do fonte -> caminho exibido e caminho real. O analisador junta tudo numa pasta só.
    $fontes = @{}

    function Add-Arquivo([string]$Caminho, [string]$Exibir) {
        $nome = [IO.Path]::GetFileName($Caminho)
        $tipo = Get-Tipo $nome
        if ($tipo -eq 'include') {
            Copy-Item -LiteralPath $Caminho -Destination (Join-Path $pastaIncludes $nome) -Force
            return $true
        }
        if ($tipo -ne 'fonte') { return $false }
        $real = [IO.Path]::GetFullPath($Caminho)
        if ($fontes.ContainsKey($nome)) {
            if ($fontes[$nome].Real -eq $real) { return $true }
            Write-Erro "Dois fontes com o mesmo nome: $($fontes[$nome].Exibir) e $Exibir. Analise cada um numa chamada separada."
            throw 'duplicado'
        }
        Copy-Item -LiteralPath $Caminho -Destination (Join-Path $pastaFontes $nome)
        $fontes[$nome] = @{ Exibir = $Exibir; Real = $real; Nome = $nome }
        return $true
    }

    foreach ($entrada in $Entradas) {
        if (Test-Path -LiteralPath $entrada -PathType Container) {
            $raizEntrada = (Resolve-Path -LiteralPath $entrada).Path
            $antes = $fontes.Count
            foreach ($item in Get-ArquivosDaPasta $raizEntrada) {
                $relativo = $item.FullName.Substring($raizEntrada.Length).TrimStart('\', '/')
                [void](Add-Arquivo $item.FullName (Join-Path $entrada $relativo))
            }
            if ($fontes.Count -eq $antes) { Write-Aviso "Nenhum fonte ADVPL/TLPP em: $entrada" }
        } elseif (Test-Path -LiteralPath $entrada -PathType Leaf) {
            $caminho = (Resolve-Path -LiteralPath $entrada).Path
            if (-not (Add-Arquivo $caminho $entrada)) { Write-Erro "Não é fonte ADVPL/TLPP: $entrada"; return 2 }
            # Includes da mesma pasta, para o fonte achar os .ch/.th do projeto.
            foreach ($item in Get-ChildItem -LiteralPath (Split-Path -Parent $caminho) -File -Force) {
                if ((Get-Tipo $item.Name) -eq 'include') { [void](Add-Arquivo $item.FullName $item.FullName) }
            }
        } else {
            Write-Erro "Arquivo ou pasta não encontrado: $entrada"
            return 2
        }
    }
    if ($fontes.Count -eq 0) { Write-Erro 'Nenhum fonte para analisar.'; return 2 }

    $mapa = foreach ($f in $fontes.Values) { "$($f.Nome)`t$($f.Exibir)`t$($f.Real)" }
    [IO.File]::WriteAllText((Join-Path $pastaSaida 'mapa.tsv'), (($mapa -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'lib/analisa-formata.py') -Destination (Join-Path $pastaSaida 'formata.py')

    & docker image inspect $imagem *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Baixando o analisador ($imagem, cerca de 470 MB, só na primeira vez)..."
        & docker pull --platform linux/amd64 $imagem | Out-Null
    }

    Write-Host "Analisando $($fontes.Count) fonte(s)..."
    # Roda o analisador como a imagem faz e depois formata o resultado com o python3 da própria imagem.
    # Numa linha só: com quebras CRLF (checkout no Windows), o bash não entenderia o comando.
    $comando = 'bash /bin/entrypoint.sh > /bin/output/console.log 2>&1; rc=$?; python3 /bin/output/formata.py /bin/output || rc=3; rm -rf /tmp/hsperfdata_root; exit $rc'
    & docker run --rm --platform linux/amd64 -v "${pastaFontes}:/tmp" -v "${pastaSaida}:/bin/output" --entrypoint bash $imagem -c $comando | Out-Host
    $codigo = $LASTEXITCODE

    if ($codigo -eq 0) { Write-Host 'OK: nenhum apontamento ERROR.'; return 0 }
    if ($codigo -eq 1) { Write-Erro 'Há apontamento(s) ERROR. Corrija e analise de novo.'; return 1 }
    Write-Erro "O analisador falhou (código $codigo)."
    return 1
}

$codigoSaida = 2
try {
    $codigoSaida = Invoke-Analise
} catch {
    if ("$_" -ne 'duplicado') { Write-Erro "$_" }
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    if (-not (Get-ChildItem -LiteralPath $base -Force -ErrorAction SilentlyContinue)) {
        Remove-Item -LiteralPath $base -Force -ErrorAction SilentlyContinue
    }
}
exit $codigoSaida
