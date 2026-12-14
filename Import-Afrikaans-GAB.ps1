param(
    [Parameter(Mandatory=$true)][string]$IndexPath,
    [Parameter(Mandatory=$true)][string]$BooksDirectory,
    [string]$Destination = (Join-Path $PSScriptRoot 'bibles\Afrikaans - Getroue Afrikaanse Bybel (GAB - konsep).tsv')
)
$ErrorActionPreference = 'Stop'
$index = Get-Content -LiteralPath $IndexPath -Raw -Encoding utf8 | ConvertFrom-Json
if ($index.books.Count -ne 66) { throw 'Expected 66 GAB books.' }
$lines = [Collections.Generic.List[string]]::new()
$lines.Add('# Getroue Afrikaanse Bybel (GAB), draft / konsep. Copyright (c) Getroue Afrikaanse Bybel 2026.')
$lines.Add('#language=af')
$lines.Add('# CC BY-NC-ND 4.0: personal, non-commercial use; unchanged text; source attribution required.')
$lines.Add('# Source: https://getroueafrikaansebybel.com/ ; see GAB-LICENSE.txt and SOURCES.txt.')
$seen = [Collections.Generic.HashSet[string]]::new()
$chapterCount = 0
foreach ($bookInfo in $index.books) {
    $bookPath = Join-Path $BooksDirectory ($bookInfo.id+'.json')
    $book = Get-Content -LiteralPath $bookPath -Raw -Encoding utf8 | ConvertFrom-Json
    if ($book.id -ne $bookInfo.id -or $book.name -cne $bookInfo.name) { throw "Book identity mismatch: $bookPath" }
    $chapters = @($book.chapters.PSObject.Properties | Sort-Object { [int]$_.Name })
    if ($chapters.Count -ne $bookInfo.chapters.Count) { throw "Chapter count mismatch: $bookPath" }
    foreach ($chapter in $chapters) {
        $chapterNumber = [int]$chapter.Name
        if ($chapterNumber -notin $bookInfo.chapters) { throw 'Unexpected chapter.' }
        $chapterCount++
        $verses = @($chapter.Value.PSObject.Properties | Sort-Object { [int]$_.Name })
        $expectedVerse = 1
        foreach ($verse in $verses) {
            $verseNumber = [int]$verse.Name
            $body = $verse.Value.a
            if ($verseNumber -ne $expectedVerse -or $body -isnot [string] -or $body.Length -eq 0) { throw "Missing or empty verse in $($bookInfo.id) $chapterNumber" }
            if ($body -match '[\t\r\n\x00]') { throw 'Unsupported embedded control character; do not rewrite licensed text.' }
            if (-not $seen.Add("$($bookInfo.id):${chapterNumber}:${verseNumber}")) { throw 'Duplicate verse reference.' }
            # Keep the source's Afrikaans string exactly; ignore parallel English,
            # formatting, cross-references and editorial metadata.
            $lines.Add("$($bookInfo.name)`t$chapterNumber`t$verseNumber`t$body")
            $expectedVerse++
        }
    }
}
if ($chapterCount -ne $index.counts.chapters -or $seen.Count -ne $index.counts.verses) { throw 'Counts do not match the published GAB index.' }
New-Item -ItemType Directory -Path (Split-Path -Parent $Destination) -Force | Out-Null
[IO.File]::WriteAllLines($Destination,$lines,[Text.UTF8Encoding]::new($false))
# Re-read the result to prove no verse wording changed during format conversion.
$written = [IO.File]::ReadAllLines($Destination,[Text.Encoding]::UTF8)
$row = 4
foreach ($bookInfo in $index.books) {
    $book = Get-Content -LiteralPath (Join-Path $BooksDirectory ($bookInfo.id+'.json')) -Raw -Encoding utf8 | ConvertFrom-Json
    foreach ($chapter in ($book.chapters.PSObject.Properties | Sort-Object { [int]$_.Name })) {
        foreach ($verse in ($chapter.Value.PSObject.Properties | Sort-Object { [int]$_.Name })) {
            $fields = $written[$row].Split("`t",4)
            if ($fields[3] -cne $verse.Value.a) { throw 'Verse text changed during conversion.' }
            $row++
        }
    }
}
Write-Output "Imported and text-verified 66 GAB books, $chapterCount chapters, $($seen.Count) verses."
