$login = Invoke-RestMethod -Uri 'http://127.0.0.1:8012/api/v1/auth/dev-login' -Method Post -ContentType 'application/json' -Body '{"username":"sysadmin","password":"admin"}'
$token = $login.access_token
Write-Host "Token OK"

$headers = @{ Authorization = "Bearer $token" }
try {
    $resp = Invoke-RestMethod -Uri 'http://127.0.0.1:8012/api/v1/ai/db-admin/chat' -Method Post -ContentType 'application/json' -Headers $headers -Body '{"message":"hola"}' -TimeoutSec 120
    Write-Host "RESPUESTA IA:"
    Write-Host $resp.response
} catch {
    Write-Host "ERROR: $($_.Exception.Message)"
    if ($_.Exception.Response) {
        $reader = [System.IO.StreamReader]::new($_.Exception.Response.GetResponseStream())
        Write-Host $reader.ReadToEnd()
    }
}
