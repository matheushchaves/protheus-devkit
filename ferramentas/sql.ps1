<#
Consulta o banco Protheus do Docker local em modo somente leitura (Windows; também roda no PowerShell 7).

Uso: ferramentas/sql.ps1 "<SELECT ...>"

- As tabelas de dicionário podem ser usadas sem o sufixo da empresa:
  sx2, sx3, six, sx6... (views no schema dic apontando para sx2990, sx3990...).
- Qualquer escrita é recusada (transação somente leitura).
#>
param([Parameter(Position = 0)][string]$Consulta)

. (Join-Path $PSScriptRoot 'lib/comum.ps1')

if (-not $Consulta) {
    Write-Output 'Uso: ferramentas/sql.ps1 "<SELECT ...>"'
    exit 2
}

Assert-Servico 'postgres-db'
$psql = @('exec', '-T', 'postgres-db', 'psql', '-U', 'postgres', '-d', 'protheus', '-v', 'ON_ERROR_STOP=1', '-q', '-X')

# Views sem sufixo no schema dic (idempotente; nada é criado no schema public).
$preparo = @'
SET client_min_messages TO warning;
CREATE SCHEMA IF NOT EXISTS dic;
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT table_name FROM information_schema.tables
           WHERE table_schema = 'public' AND table_name ~ '^(sx[0-9a-z]|six)990$'
  LOOP
    EXECUTE format('CREATE OR REPLACE VIEW dic.%I AS SELECT * FROM public.%I', left(t, length(t) - 3), t);
  END LOOP;
END $$;
'@
$preparo | Invoke-Compose $psql | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Erro 'Falha ao preparar as views do dicionário.'; exit 1 }

$comandos = @('BEGIN TRANSACTION READ ONLY;', 'SET LOCAL search_path TO dic, public;', $Consulta, ';', 'COMMIT;')
$comandos | Invoke-Compose ($psql + @('-P', 'pager=off'))
exit $LASTEXITCODE
