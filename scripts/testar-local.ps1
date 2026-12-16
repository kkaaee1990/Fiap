<#
 Sobe o docker-compose e executa o teste de fumaça no Windows.
 Uso (PowerShell, na raiz do projeto):   .\scripts\testar-local.ps1
 Opção:  -Manter   não derruba o ambiente ao final
#>
param([switch]$Manter)
$ErrorActionPreference = 'Continue'   # evita que a saída de erro do docker encerre o script
Set-Location (Join-Path $PSScriptRoot '..')
$env:COMPOSE_FILE = 'docker/docker-compose.yml'

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host 'Docker não encontrado. Instale o Docker Desktop: https://www.docker.com/products/docker-desktop' -ForegroundColor Red
    exit 1
}
docker info *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host 'O Docker está instalado, mas não está em execução. Abra o Docker Desktop, aguarde iniciar e rode novamente.' -ForegroundColor Red
    exit 1
}

Write-Host '==> Subindo o ambiente (a primeira execução baixa imagens e pode levar alguns minutos)...' -ForegroundColor Cyan
docker compose up -d --build --wait --wait-timeout 300
$subiu = ($LASTEXITCODE -eq 0)

$resultado = 1
if ($subiu) {
    docker compose ps
    Write-Host '==> Executando o teste de fumaça...' -ForegroundColor Cyan
    & (Join-Path $PSScriptRoot 'smoke-test.ps1')
    $resultado = $LASTEXITCODE
} else {
    Write-Host 'Falha ao subir o ambiente.' -ForegroundColor Red
}

if ($resultado -ne 0) {
    Write-Host '==> Últimos logs dos contêineres:' -ForegroundColor Yellow
    docker compose ps -a
    docker compose logs --no-color --tail=80
}

if (-not $Manter) {
    Write-Host '==> Derrubando o ambiente...' -ForegroundColor Cyan
    docker compose down -v
} else {
    Write-Host 'Ambiente mantido no ar. Para derrubar: docker compose -f docker/docker-compose.yml down -v' -ForegroundColor Cyan
}
exit $resultado
