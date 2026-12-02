param(
 [Parameter(Mandatory=$true)][string]$Zip,
 [Parameter(Mandatory=$true)][ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?$')][string]$Version,
 [string]$Notes='Обновление тренировочной сборки',
 [switch]$Publish,
 [switch]$ReviewedLicenses
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zipPath=(Resolve-Path -LiteralPath $Zip).Path
$archive=[IO.Compression.ZipFile]::OpenRead($zipPath)
try {
 $manifest=$archive.GetEntry('manifest.json')
 if(!$manifest -or $manifest.Length -gt 8388608){throw 'Missing or invalid manifest.json'}
 $reader=[IO.StreamReader]::new($manifest.Open())
 # Windows PowerShell 5.1 emits a JSON array as one pipeline object.
 # Assign first; enumerate the resulting array in a separate expression.
 try {
  $json=$reader.ReadToEnd()
  if(!$json.TrimStart().StartsWith('[')){throw 'Manifest must be a JSON array'}
  $parsed=ConvertFrom-Json -InputObject $json
  $entries=@($parsed)
 }finally{$reader.Dispose()}
 foreach($record in $entries){
  if($record -is [System.Array] -or $null -eq $record -or $record.path -isnot [string] -or $record.sha256 -isnot [string]){throw 'Invalid manifest record'}
 }
 if(!$entries.Count -or $entries.Count -gt 20000){throw 'Invalid manifest size'}
 $seen=@{};$files=@{};$total=0L
 foreach($e in $archive.Entries){
  $n=$e.FullName.Replace('\','/')
  if(!$n.StartsWith('payload/') -or $n.EndsWith('/')){continue}
  if($files.ContainsKey($n)){throw "Duplicate ZIP entry: $n"}
  $files[$n]=$e
 }
 foreach($e in $entries){
  $rel=([string]$e.path).Replace('\','/')
  if($rel -notmatch '^(addons/(metamod/|counterstrikesharp/|BotController/|[^/]+\.vdf$)|cfg/(fenix_[^/]+|kokk_smart_bots)\.cfg$)' -or $rel -match '(^|/)\.\.?(/|$)|[:*?"<>|]|//|[. ](/|$)'){throw "Unexpected path: $rel"}
  if($seen.ContainsKey($rel)){throw "Duplicate: $rel"};$seen[$rel]=$true
  if($e.sha256 -notmatch '^[a-fA-F0-9]{64}$'){throw "Invalid SHA-256: $rel"}
  $item=$files["payload/$rel"]
  if(!$item -or $item.Length -ne [long]$e.size){throw "Missing or wrong size: $rel"}
  $total+=$item.Length;if($total -gt 2147483648L){throw 'Package exceeds extraction limit'}
  $sha=[Security.Cryptography.SHA256]::Create();$stream=$item.Open()
  try {$actual=([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-','')}finally{$stream.Dispose();$sha.Dispose()}
  if($actual -ne $e.sha256){throw "SHA-256 mismatch: $rel"}
 }
 if($files.Count -ne $seen.Count){throw 'Unexpected payload files'}
 foreach($required in @('addons/counterstrikesharp/plugins/KokkBridge/KokkBridge.dll','addons/BotController/bin/win64/BotController.dll','cfg/fenix_kokk.cfg')){if(!$seen.ContainsKey($required)){throw "Missing $required"}}
}finally{$archive.Dispose()}
Write-Host "Package verified: $($entries.Count) files" -ForegroundColor Green
Write-Host "SHA-256: $((Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash)"
if(!$Publish){Write-Host 'Validation only. No release created.';return}
if(!$ReviewedLicenses){throw 'Review redistribution licenses, included source and private data first; then use -ReviewedLicenses.'}
if(!(Get-Command gh -ErrorAction SilentlyContinue)){throw 'Install GitHub CLI: https://cli.github.com/'}
& gh auth status --hostname github.com
if($LASTEXITCODE -ne 0){throw 'Run gh auth login first'}
$tag="pack-$Version";$repo='kokkas56/KokkFenix-pack'
$stage=Join-Path ([IO.Path]::GetTempPath()) ('kokk-publish-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage|Out-Null
try{
 $asset=Join-Path $stage 'Kokk_Fenix_Windows.zip';Copy-Item -LiteralPath $zipPath -Destination $asset
 # Draft first: the developer reviews assets and source/license notices before publishing.
 & gh release create $tag $asset --repo $repo --target main --title "Kokk Fenix $Version" --notes $Notes --draft
 if($LASTEXITCODE -ne 0){throw 'GitHub release creation failed'}
 Write-Host "Draft created: https://github.com/$repo/releases"
}finally{Remove-Item -LiteralPath $stage -Recurse -Force}
