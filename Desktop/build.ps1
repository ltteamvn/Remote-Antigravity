$ErrorActionPreference='Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
$runtime=Get-ChildItem "$env:LOCALAPPDATA\electron\Cache" -Recurse -Filter electron-v45.7.0-win32-x64.zip | Select-Object -First 1
$editor=Get-ChildItem "$env:LOCALAPPDATA\electron-builder\Cache" -Recurse -Filter rcedit-x64.exe | Select-Object -First 1
$nsis=Get-ChildItem "$env:LOCALAPPDATA\electron-builder\Cache" -Recurse -Filter makensis.exe | Select-Object -First 1
if (!$runtime -or !$editor -or !$nsis) { throw 'Install Electron 45.7.0 and electron-builder tools first.' }
foreach ($file in Get-ChildItem Desktop -Filter *.js) {
    node --check $file.FullName
    if ($LASTEXITCODE) {throw 'JavaScript syntax error'}
}
.\.venv\Scripts\python.exe -m unittest discover -s Bridge
if ($LASTEXITCODE) { throw 'Test failure' }
.\.venv\Scripts\python.exe -m PyInstaller --noconfirm --distpath build/desktop/resources AGRemote.spec
if ($LASTEXITCODE) { throw 'Backend build failed' }
Expand-Archive -LiteralPath $runtime.FullName -DestinationPath build/desktop -Force
Move-Item -LiteralPath build\desktop\electron.exe -Destination build\desktop\AGRemote.exe -Force
& $editor.FullName build/desktop/AGRemote.exe --set-icon AGRemote.ico --set-version-string CompanyName "Lý Trần" --set-version-string FileDescription "AG Remote" --set-version-string ProductName "AG Remote" --set-file-version 3.2.0 --set-product-version 3.2.0
if ($LASTEXITCODE) { throw 'Icon or metadata failure' }
$dest='build\desktop\resources\app'
New-Item -ItemType Directory -Path $dest -Force | Out-Null
Copy-Item -Path Desktop\*.js,Desktop\*.json,Desktop\*.html,Desktop\*.css,logo.png -Destination $dest -Force
& $nsis.FullName /INPUTCHARSET UTF8 /V2 Desktop\AGRemote.nsi
if ($LASTEXITCODE) {throw 'NSIS failure'}
Write-Output 'build\AGRemote.exe'
