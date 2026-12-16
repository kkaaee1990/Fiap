<#
 Teste de fumaça do docker-compose para Windows (PowerShell). Equivale ao scripts/smoke-test.sh.
 Pré-requisito: ambiente no ar (docker compose -f docker/docker-compose.yml up -d --build --wait).
#>
$ErrorActionPreference = 'Stop'
$script:falhas = 0

function Chamar([string]$Metodo, [string]$Url, [string]$Corpo) {
    $p = @{ Method = $Metodo; Uri = $Url; UseBasicParsing = $true; TimeoutSec = 15; ErrorAction = 'Stop' }
    if ($Corpo) { $p.Body = $Corpo; $p.ContentType = 'application/json' }
    try {
        $r = Invoke-WebRequest @p
        return @{ Codigo = [int]$r.StatusCode; Corpo = [string]$r.Content }
    } catch {
        $codigo = 0
        if ($_.Exception.Response) { $codigo = [int]$_.Exception.Response.StatusCode }
        return @{ Codigo = $codigo; Corpo = $_.Exception.Message }
    }
}

function Verificar([string]$Nome, [string]$Metodo, [string]$Url, [string]$Corpo, [int]$CodigoEsperado, [string]$Trecho) {
    $r = Chamar $Metodo $Url $Corpo
    if ($r.Codigo -eq $CodigoEsperado -and (-not $Trecho -or $r.Corpo.Contains($Trecho))) {
        Write-Host "OK     $Nome" -ForegroundColor Green
    } else {
        $resumo = $r.Corpo; if ($resumo.Length -gt 300) { $resumo = $resumo.Substring(0, 300) }
        Write-Host "FALHA  $Nome (HTTP $($r.Codigo), esperado $CodigoEsperado; resposta: $resumo)" -ForegroundColor Red
        $script:falhas++
    }
}

foreach ($porta in 8081, 8082, 8083) {
    Verificar "health :$porta" 'GET' "http://localhost:$porta/health" '' 200 '"status":"ok"'
}

$ong = '{"name":"ONG Teste","email":"smoke@teste.org","cause":"Educacao","city":"Osasco"}'
Verificar 'ngo: cadastrar' 'POST' 'http://localhost:8081/ngos' $ong 201 'smoke@teste.org'
Verificar 'ngo: listar' 'GET' 'http://localhost:8081/ngos' '' 200 'smoke@teste.org'
Verificar 'ngo: e-mail duplicado retorna 409' 'POST' 'http://localhost:8081/ngos' $ong 409 ''

Verificar 'doacao: registrar' 'POST' 'http://localhost:8082/donations' '{"ngo_id":1,"amount":50.5,"donor_name":"Maria"}' 201 '"status":"APPROVED"'
Verificar 'doacao: listar' 'GET' 'http://localhost:8082/donations' '' 200 'Maria'

Verificar 'voluntario: inscrever' 'POST' 'http://localhost:8083/volunteers' '{"name":"Joao","email":"joao@teste.org","ngo_id":1}' 201 '"ngo_id":1'
Verificar 'voluntario: listar' 'GET' 'http://localhost:8083/volunteers/1' '' 200 'joao@teste.org'

# Métricas Prometheus com os nomes consultados pelos dashboards (SRE / Golden Metrics)
Verificar 'metricas: donation-service' 'GET' 'http://localhost:8082/metrics' '' 200 'http_requests_total{method="POST",path="/donations",status="201"}'
Verificar 'metricas: ngo-service' 'GET' 'http://localhost:8081/metrics' '' 200 'flask_http_request_total{method="POST",status="201"}'
Verificar 'metricas: volunteer-service' 'GET' 'http://localhost:8083/metrics' '' 200 'flask_http_request_total{method="POST",status="201"}'

# O evento é publicado em segundo plano: aguarda até 20s a mensagem aparecer na fila.
$fila = 'http://localhost:9324/000000000000/solidarytech-donations?Action=GetQueueAttributes&AttributeName.1=ApproximateNumberOfMessages'
$chegou = $false
for ($i = 0; $i -lt 20 -and -not $chegou; $i++) {
    $r = Chamar 'GET' $fila ''
    if ($r.Codigo -eq 200 -and $r.Corpo -match '<Value>[1-9][0-9]*</Value>') { $chegou = $true } else { Start-Sleep -Seconds 1 }
}
if ($chegou) { Write-Host 'OK     sqs: evento da doacao chegou na fila' -ForegroundColor Green }
else { Write-Host 'FALHA  sqs: nenhuma mensagem na fila apos 20s' -ForegroundColor Red; $script:falhas++ }

if ($script:falhas -eq 0) { Write-Host 'Tudo certo.' -ForegroundColor Green; exit 0 }
Write-Host "Houve $($script:falhas) falha(s)." -ForegroundColor Red
exit 1
