param(
    [Parameter(Mandatory=$true)][string]$VplPath,
    [string]$Destination = (Join-Path $PSScriptRoot 'bibles\English - Bible in Basic English (1949-1964).tsv')
)
$ErrorActionPreference = 'Stop'
# eBible.org's verse-per-line archive; no wording is rewritten.
$codes = 'GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SOL ISA JER LAM EZE DAN HOS JOE AMO OBA JON MIC NAH HAB ZEP HAG ZEC MAL MAT MAR LUK JOH ACT ROM 1CO 2CO GAL EPH PHI COL 1TH 2TH 1TI 2TI TIT PHM HEB JAM 1PE 2PE 1JO 2JO 3JO JUD REV'.Split(' ')
$names = @('Genesis','Exodus','Leviticus','Numbers','Deuteronomy','Joshua','Judges','Ruth','1 Samuel','2 Samuel','1 Kings','2 Kings','1 Chronicles','2 Chronicles','Ezra','Nehemiah','Esther','Job','Psalm','Proverbs','Ecclesiastes','Song of Solomon','Isaiah','Jeremiah','Lamentations','Ezekiel','Daniel','Hosea','Joel','Amos','Obadiah','Jonah','Micah','Nahum','Habakkuk','Zephaniah','Haggai','Zechariah','Malachi','Matthew','Mark','Luke','John','Acts','Romans','1 Corinthians','2 Corinthians','Galatians','Ephesians','Philippians','Colossians','1 Thessalonians','2 Thessalonians','1 Timothy','2 Timothy','Titus','Philemon','Hebrews','James','1 Peter','2 Peter','1 John','2 John','3 John','Jude','Revelation')
$lines = [Collections.Generic.List[string]]::new()
$lines.Add('# Bible in Basic English, 1949/1964 text. Public domain. Source: SOURCES.txt')
$lines.Add('#language=en')
$seen = [Collections.Generic.HashSet[string]]::new()
$booksSeen = [Collections.Generic.HashSet[string]]::new()
$previousBook = -1; $previousChapter = 0; $previousVerse = 0
foreach ($line in [IO.File]::ReadLines((Resolve-Path -LiteralPath $VplPath).Path)) {
    if (-not $line.Trim()) { continue }
    if ($line -notmatch '^([A-Z0-9]{3}) ([0-9]+):([0-9]+) (.+)$') { throw "Unrecognized line: $line" }
    $code = $Matches[1]; $chapter = [int]$Matches[2]; $verse = [int]$Matches[3]; $body = $Matches[4]
    $bookIndex = [Array]::IndexOf($codes,$code)
    if ($bookIndex -lt 0 -or $chapter -lt 1 -or $verse -lt 1) { throw "Invalid reference: $line" }
    if ($body.Contains("`t")) { throw 'Embedded tab in verse text.' }
    if ($bookIndex -lt $previousBook -or ($bookIndex -eq $previousBook -and ($chapter -lt $previousChapter -or ($chapter -eq $previousChapter -and $verse -le $previousVerse)))) { throw "Reference out of order: $line" }
    if (-not $seen.Add("${code}:${chapter}:${verse}")) { throw 'Duplicate verse.' }
    [void]$booksSeen.Add($code)
    $lines.Add("$($names[$bookIndex])`t$chapter`t$verse`t$body")
    $previousBook = $bookIndex; $previousChapter = $chapter; $previousVerse = $verse
}
if ($booksSeen.Count -ne 66) { throw "Expected 66 books, found $($booksSeen.Count)." }
New-Item -ItemType Directory -Path (Split-Path -Parent $Destination) -Force | Out-Null
[IO.File]::WriteAllLines($Destination,$lines,[Text.UTF8Encoding]::new($false))
Write-Output "Converted $($seen.Count) verses in $($booksSeen.Count) English books."
