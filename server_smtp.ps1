param(
    [int]$Port = 5000
)

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "===================================================="
Write-Host " AutoSnap HTTP + SMTP Server running at http://localhost:$Port/"
Write-Host " Target Email: 4819330@gmail.com"
Write-Host "===================================================="

# Load .env file
$envFile = Join-Path $PSScriptRoot ".env"
$senderEmail = "4819330@gmail.com"
$senderPassword = ""
$recipientEmail = "4819330@gmail.com"

if (Test-Path $envFile) {
    Get-Content $envFile | ForEach-Object {
        $line = $_.Trim()
        if ($line -and -not $line.StartsWith("#")) {
            $parts = $line.Split('=', 2)
            if ($parts.Count -eq 2) {
                $key = $parts[0].Trim()
                $val = $parts[1].Trim()
                if ($key -eq "SENDER_EMAIL") { $senderEmail = $val }
                if ($key -eq "SENDER_PASSWORD") { $senderPassword = $val }
                if ($key -eq "RECIPIENT_EMAIL") { $recipientEmail = $val }
            }
        }
    }
}

while ($listener.IsListening) {
    try {
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response
        
        $localPath = $request.Url.LocalPath
        
        if ($request.HttpMethod -eq "POST" -and $localPath -eq "/api/send-email") {
            $reader = New-Object System.IO.StreamReader($request.InputStream, $request.ContentEncoding)
            $bodyText = $reader.ReadToEnd()
            $json = $bodyText | ConvertFrom-Json
            
            $image = $json.image
            $to = if ($json.to) { $json.to } else { $recipientEmail }
            $subject = if ($json.subject) { $json.subject } else { "Instant AutoSnap Photo Captured" }
            $message = if ($json.message) { $json.message } else { "Automatic background camera snapshot." }
            
            if ($senderPassword -and $senderPassword -ne "your_16_digit_app_password") {
                # Create SMTP client & Send Email via .NET System.Net.Mail
                $smtp = New-Object System.Net.Mail.SmtpClient("smtp.gmail.com", 587)
                $smtp.EnableSsl = $true
                $smtp.Credentials = New-Object System.Net.NetworkCredential($senderEmail, $senderPassword)
                
                $mail = New-Object System.Net.Mail.MailMessage
                $mail.From = New-Object System.Net.Mail.MailAddress($senderEmail, "AutoSnap Engine")
                $mail.To.Add($to)
                $mail.Subject = $subject
                $mail.Body = "$message`n`nTimestamp: $(Get-Date)"
                
                # Attach Base64 Image
                if ($image) {
                    $base64Data = $image -replace '^data:image/\w+;base64,', ''
                    $bytes = [System.Convert]::FromBase64String($base64Data)
                    $ms = New-Object System.IO.MemoryStream(,$bytes)
                    $attachment = New-Object System.Net.Mail.Attachment($ms, "snapshot.jpg", "image/jpeg")
                    $mail.Attachments.Add($attachment)
                }
                
                $smtp.Send($mail)
                Write-Host "[SERVER SUCCESS] Snapshot email sent via SMTP to $to"
                
                $resObj = @{ success = $true; mode = "live"; recipient = $to }
            } else {
                Write-Host "[SERVER SIMULATION] Snapshot received for $to. SENDER_PASSWORD in .env needs App Password for inbox delivery."
                $resObj = @{ success = $true; mode = "simulation"; recipient = $to; message = "Snapshot received! Enter your 16-digit Gmail App Password in .env to send inbox emails." }
            }
            
            $jsonResp = $resObj | ConvertTo-Json
            $respBytes = [System.Text.Encoding]::UTF8.GetBytes($jsonResp)
            $response.ContentType = "application/json"
            $response.ContentLength64 = $respBytes.Length
            $response.OutputStream.Write($respBytes, 0, $respBytes.Length)
        } else {
            # Serve static files
            if ($localPath -eq "/") { $localPath = "/index.html" }
            $filePath = Join-Path $PSScriptRoot ($localPath.TrimStart('/'))
            
            if (Test-Path $filePath -PathType Leaf) {
                $bytes = [System.IO.File]::ReadAllBytes($filePath)
                $response.ContentLength64 = $bytes.Length
                if ($filePath.EndsWith(".html")) { $response.ContentType = "text/html" }
                elseif ($filePath.EndsWith(".css")) { $response.ContentType = "text/css" }
                elseif ($filePath.EndsWith(".js")) { $response.ContentType = "application/javascript" }
                $response.OutputStream.Write($bytes, 0, $bytes.Length)
            } else {
                $response.StatusCode = 404
            }
        }
        $response.Close()
    } catch {
        Write-Host "Error handling request: $_"
    }
}
