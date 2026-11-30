# Shows which coordinate payload the deployed DEV backend accepts on POST /customers/me/addresses.
# Use a TEST customer number (not a worker one). Any address it creates is deleted again.
# Without a finished profile, a payload that passes validation may fail with a profile error instead.
$ErrorActionPreference = 'Stop'
# A failed sign-in stops here and shows the server's reason (the payload loop catches its own).
trap {
  $text = $_.ErrorDetails.Message
  # Windows PowerShell often leaves ErrorDetails empty: read the body from the response itself.
  if (-not $text -and $_.Exception.Response) {
    $stream = $_.Exception.Response.GetResponseStream()
    if ($stream.CanSeek) { $stream.Position = 0 }
    $text = (New-Object IO.StreamReader($stream)).ReadToEnd()
  }
  "FAILED: $($_.Exception.Message) $text"
  exit 1
}
$base = 'https://sevanest-backend.onrender.com/api/v1'
$mobile = Read-Host 'Test customer mobile number'
Invoke-RestMethod "$base/auth/otp/request" -Method Post -ContentType 'application/json' `
  -Body (@{ mobile = $mobile; appType = 'CUSTOMER' } | ConvertTo-Json) | Out-Null
$otp = Read-Host 'OTP'
$session = Invoke-RestMethod "$base/auth/otp/verify" -Method Post -ContentType 'application/json' `
  -Body (@{ mobile = $mobile; appType = 'CUSTOMER'; otp = $otp; deviceId = 'address-probe' } | ConvertTo-Json)
$headers = @{ Authorization = "Bearer $($session.accessToken)" }

$address = '"line":"Probe 1","line2":"Probe street","area":"Gandhi Nagar","city":"Kurnool","state":"Andhra Pradesh","pincode":"518003","label":"Office","isDefault":false'
$variants = [ordered]@{
  'keys omitted (app today)' = ''
  'both null'                = ',"latitude":null,"longitude":null'
  'both numbers'             = ',"latitude":15.8281,"longitude":78.0373'
  'empty strings'            = ',"latitude":"","longitude":""'
}
foreach ($name in $variants.Keys) {
  $body = '{' + $address + $variants[$name] + '}'
  try {
    $r = Invoke-WebRequest "$base/customers/me/addresses" -Method Post -Headers $headers `
      -ContentType 'application/json' -Body $body -UseBasicParsing
    "$name -> $($r.StatusCode)"
    $id = ($r.Content | ConvertFrom-Json).id
    if ($id) { Invoke-RestMethod "$base/customers/me/addresses/$id" -Method Delete -Headers $headers | Out-Null }
  } catch {
    $res = $_.Exception.Response
    $text = if ($res) { (New-Object IO.StreamReader($res.GetResponseStream())).ReadToEnd() } else { $_.Exception.Message }
    "$name -> $([int]$res.StatusCode) $text"
  }
}
Invoke-RestMethod "$base/auth/logout" -Method Post -Headers $headers | Out-Null
