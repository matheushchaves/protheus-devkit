<#
Cria um projeto PO UI a partir do template templates/po-ui (Windows; também roda no PowerShell 7).

Uso: templates/cria-projeto.ps1 [-Nome <app>] [-Funcao <FUNCAO>] [-Destino <pasta>] [-Instalar] [-SemGit]

-Nome     nome do app no FWCallApp: minúsculas, números e hífen (ex.: pedidos-web)
-Funcao   User Function que abre o app (ex.: PEDWEB, vira U_PEDWEB): até 8 letras/números
-Destino  pasta do projeto (padrão: projetos/<nome> na raiz do devkit, ignorada pelo git)
-Instalar roda npm install no projeto novo
-SemGit   não inicia um repositório git no projeto novo
Sem -Nome ou -Funcao, o script pergunta.
#>
param(
    [string]$Nome,
    [string]$Funcao,
    [string]$Destino,
    [switch]$Instalar,
    [switch]$SemGit
)

$template = Join-Path $PSScriptRoot 'po-ui'
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$nomeTemplate = 'devkit-po-ui'
$funcaoTemplate = 'DKPOUI'
# Arquivos de texto onde os nomes do template aparecem (binários, como o favicon, ficam intactos).
$extensoesTexto = @('.json', '.ts', '.html', '.css', '.js', '.mjs', '.md', '.tlpp', '.txt', '.editorconfig', '.gitignore', '.prettierrc')
$ignorar = @('node_modules', 'dist', '.angular')

function Write-Erro([string]$Mensagem) { [Console]::Error.WriteLine("ERRO: $Mensagem") }

if (-not $Nome) { $Nome = Read-Host 'Nome do app (minúsculas e hífen, ex.: pedidos-web)' }
if (-not $Funcao) { $Funcao = Read-Host 'User Function que abre o app (ex.: PEDWEB)' }

if ($Nome -cnotmatch '^[a-z][a-z0-9-]{2,29}$') {
    Write-Erro "Nome do app inválido: '$Nome'. Use minúsculas, números e hífen (3 a 30 caracteres, começando por letra)."
    exit 2
}
if ($Funcao -cnotmatch '^[A-Z][A-Z0-9]{2,7}$') {
    Write-Erro "Nome da função inválido: '$Funcao'. Use de 3 a 8 letras maiúsculas ou números, sem o prefixo U_."
    exit 2
}

if (-not $Destino) { $Destino = Join-Path (Join-Path $raiz 'projetos') $Nome }
if (Test-Path -LiteralPath $Destino) {
    Write-Erro "O destino já existe: $Destino"
    exit 2
}

# Copia o template sem dependências, builds e pacotes gerados.
New-Item -ItemType Directory -Path $Destino -Force | Out-Null
$Destino = (Resolve-Path -LiteralPath $Destino).Path
$baseTemplate = (Resolve-Path -LiteralPath $template).Path
foreach ($item in Get-ChildItem -LiteralPath $baseTemplate -Recurse -Force -File) {
    $relativo = $item.FullName.Substring($baseTemplate.Length).TrimStart('\', '/')
    $partes = $relativo -split '[\\/]'
    if (($partes | Where-Object { $ignorar -contains $_ }) -or $item.Extension -eq '.app') { continue }
    $alvo = Join-Path $Destino $relativo
    New-Item -ItemType Directory -Path (Split-Path -Parent $alvo) -Force | Out-Null
    Copy-Item -LiteralPath $item.FullName -Destination $alvo
}

# Troca os nomes do template. O fonte .tlpp é CP1252; o resto, UTF-8.
try { [Text.Encoding]::RegisterProvider([Text.CodePagesEncodingProvider]::Instance) } catch { }
$utf8 = New-Object System.Text.UTF8Encoding($false)
$cp1252 = [Text.Encoding]::GetEncoding(1252)
foreach ($arquivo in Get-ChildItem -LiteralPath $Destino -Recurse -Force -File) {
    $extensao = $arquivo.Extension.ToLowerInvariant()
    if (-not $extensao) { $extensao = $arquivo.Name.ToLowerInvariant() }
    if ($extensoesTexto -notcontains $extensao -and $extensoesTexto -notcontains $arquivo.Name.ToLowerInvariant()) { continue }
    $encoding = $utf8
    if ($extensao -eq '.tlpp') { $encoding = $cp1252 }
    $texto = [IO.File]::ReadAllText($arquivo.FullName, $encoding)
    $novo = $texto.Replace($nomeTemplate, $Nome).Replace($funcaoTemplate, $Funcao)
    if ($novo -cne $texto) { [IO.File]::WriteAllText($arquivo.FullName, $novo, $encoding) }
}
Rename-Item -LiteralPath (Join-Path $Destino 'protheus/dkpoui.tlpp') -NewName ($Funcao.ToLowerInvariant() + '.tlpp')

if (-not $SemGit) {
    Push-Location $Destino
    try {
        & git init -q
        & git add -A
        & git commit -q -m "Projeto $Nome criado a partir do template PO UI do protheus-devkit"
        if ($LASTEXITCODE -ne 0) { [Console]::Error.WriteLine('AVISO: não foi possível criar o commit inicial (confira git config user.name/user.email).') }
    } finally { Pop-Location }
}

if ($Instalar) {
    Push-Location $Destino
    try {
        $npm = 'npm'
        if ($env:OS -eq 'Windows_NT') { $npm = 'npm.cmd' }
        & $npm install --no-audit --no-fund
    } finally { Pop-Location }
}

Write-Output "Projeto criado em: $Destino"
Write-Output 'Próximos passos:'
Write-Output "  cd `"$Destino`""
if (-not $Instalar) { Write-Output '  npm install' }
Write-Output '  npm start          # desenvolve fora do Protheus (http://localhost:4200)'
Write-Output "  npm run publica    # build, empacota $Nome.app e compila no Docker"
Write-Output "  No Protheus, chame U_$Funcao pelo menu."
Write-Output '  Para um repositório remoto: git remote add origin <url> ; git push -u origin HEAD'
