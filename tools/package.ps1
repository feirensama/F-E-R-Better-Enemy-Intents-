param([ValidatePattern('^\d+\.\d+\.\d+(?:-[A-Za-z0-9.-]+)?$')][string]$Version='0.2.2')
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root=Split-Path -Parent $PSScriptRoot
$tempDir=Join-Path $root '.local'
$dist=Join-Path $root 'dist'
foreach($dir in $tempDir,$dist){[void][IO.Directory]::CreateDirectory($dir)}
$file=Join-Path $tempDir ("package-"+[guid]::NewGuid().ToString('N')+'.zip')
$zip=Join-Path $dist "FER-Intent-$Version.zip"
$entries=@(
    'Mods/FERIntent/enabled.txt'
    'Mods/FERIntent/Scripts/main.lua'
    'Mods/FERIntent/Scripts/fer_profile.lua'
    'Mods/FERIntent/Scripts/fer_build.lua'
    'Mods/FERIntent/Scripts/fer_record.lua'
    'Mods/FERIntent/Scripts/fer_hud.lua'
    'FER-Intent.html'
    'README.md'
    'docs/guide.zh-CN.md'
    'LICENSE.txt'
)
$hashes=@{}
$archive=[IO.Compression.ZipFile]::Open($file,[IO.Compression.ZipArchiveMode]::Create)
try{
    foreach($entry in $entries){
        $source=Join-Path $root $entry
        $text=[IO.File]::ReadAllText($source)
        if($text -match '(?i)(?:[A-Z]:[\\/](?:Users|steam|SteamLibrary|mod)[\\/]|\.local[\\/]samples[\\/]|observe\.txt|\\AppData\\|probe\.log|\[FER1\] (?:S|V|P|E|L)\|\d+)'){
            throw "Unexpected machine-specific data in $entry"
        }
        if($entry -like '*.lua' -and $text -match 'MockEnemy|MockPlayerStatus|IncomingDamage|HitCount|DumpJMAP\('){throw "Test data or diagnostics in $entry"}
        $hashes[$entry]=(Get-FileHash -LiteralPath $source).Hash
        $item=$archive.CreateEntry($entry,[IO.Compression.CompressionLevel]::Optimal)
        $item.LastWriteTime=[datetimeoffset]::new(2026,1,1,0,0,0,[timespan]::Zero)
        $stream=$item.Open()
        try{
            $inputFile=[IO.File]::OpenRead($source)
            try{$inputFile.CopyTo($stream)}finally{$inputFile.Dispose()}
        }finally{$stream.Dispose()}
    }
}finally{$archive.Dispose()}
$reader=[IO.Compression.ZipFile]::OpenRead($file)
try{
    if($reader.Entries.Count -ne $entries.Count){throw 'Wrong entry count'}
    foreach($item in $reader.Entries){
        if($item.FullName -cnotin $entries){throw 'Unexpected entry'}
        $stream=$item.Open()
        try{$actual=(Get-FileHash -InputStream $stream -Algorithm SHA256).Hash}finally{$stream.Dispose()}
        if($hashes[$item.FullName] -ne $actual){throw "Content mismatch $($item.FullName)"}
        $hashes.Remove($item.FullName)
    }
    if($hashes.Count -ne 0){throw 'Missing entry'}
    $reader.Entries | Format-Table FullName,Length
}finally{$reader.Dispose()}
if(Test-Path -LiteralPath $zip){
    if((Get-FileHash -LiteralPath $zip).Hash -ne (Get-FileHash -LiteralPath $file).Hash){
        [IO.File]::Copy($zip,(Join-Path $tempDir ("previous-"+[guid]::NewGuid().ToString('N')+'.zip')),$false)
    }
}
[IO.File]::Copy($file,$zip,$true)
if((Get-FileHash -LiteralPath $zip).Hash -ne (Get-FileHash -LiteralPath $file).Hash){throw 'Copy failed'}
Get-FileHash -LiteralPath $zip | Format-List Hash,Path
