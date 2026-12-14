param(
    [string]$XmlPath,
    [string]$Destination = (Join-Path $PSScriptRoot 'bibles\Luther 1912.tsv')
)
$ErrorActionPreference = 'Stop'
# Convert the specific public-domain OSIS edition linked in SOURCES.txt.
# No network access or Python installation is needed by the reader itself.
if (-not $XmlPath) { throw 'Supply -XmlPath pointing to deu-luther1912.osis.xml.' }
$names = @(
 '1. Mose','2. Mose','3. Mose','4. Mose','5. Mose','Josua','Richter','Rut',
 '1. Samuel','2. Samuel','1. Könige','2. Könige','1. Chronik','2. Chronik',
 'Esra','Nehemia','Ester','Hiob','Psalm','Sprüche','Prediger','Hohelied',
 'Jesaja','Jeremia','Klagelieder','Hesekiel','Daniel','Hosea','Joel','Amos',
 'Obadja','Jona','Micha','Nahum','Habakuk','Zefanja','Haggai','Sacharja','Maleachi',
 'Matthäus','Markus','Lukas','Johannes','Apostelgeschichte','Römer',
 '1. Korinther','2. Korinther','Galater','Epheser','Philipper','Kolosser',
 '1. Thessalonicher','2. Thessalonicher','1. Timotheus','2. Timotheus',
 'Titus','Philemon','Hebräer','Jakobus','1. Petrus','2. Petrus',
 '1. Johannes','2. Johannes','3. Johannes','Judas','Offenbarung'
)
$ids = 'Gen Exod Lev Num Deut Josh Judg Ruth 1Sam 2Sam 1Kgs 2Kgs 1Chr 2Chr Ezra Neh Esth Job Ps Prov Eccl Song Isa Jer Lam Ezek Dan Hos Joel Amos Obad Jonah Mic Nah Hab Zeph Hag Zech Mal Matt Mark Luke John Acts Rom 1Cor 2Cor Gal Eph Phil Col 1Thess 2Thess 1Tim 2Tim Titus Phlm Heb Jas 1Pet 2Pet 1John 2John 3John Jude Rev'.Split(' ')
$settings = [System.Xml.XmlReaderSettings]::new()
$settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$settings.XmlResolver = $null
$reader = [System.Xml.XmlReader]::Create((Resolve-Path -LiteralPath $XmlPath).Path, $settings)
$doc = [System.Xml.XmlDocument]::new()
try { $doc.Load($reader) } finally { $reader.Dispose() }
$books = $doc.SelectNodes("//*[local-name()='div' and @type='book']")
if ($books.Count -ne 66) { throw "Expected 66 canonical books; found $($books.Count)." }
$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add('# Luther 1912 - public domain. Source and attribution: SOURCES.txt')
$seen = [System.Collections.Generic.HashSet[string]]::new()
$bookIndex = 0
foreach ($book in $books) {
 if ($book.GetAttribute('osisID') -ne $ids[$bookIndex]) { throw 'Unexpected book order.' }
 foreach ($verse in $book.SelectNodes(".//*[local-name()='verse' and @osisID]")) {
  $id = $verse.GetAttribute('osisID')
  $parts = $id.Split('.')
  if ($parts.Count -ne 3 -or $parts[0] -ne $ids[$bookIndex]) { throw "Unsupported reference $id" }
  if (-not $seen.Add($id)) { throw "Duplicate reference $id" }
  $text = [regex]::Replace($verse.InnerText, '\s+', ' ').Trim()
  if (-not $text) { throw "Empty verse $id" }
  $lines.Add("$($names[$bookIndex])`t$($parts[1])`t$($parts[2])`t$text")
 }
 $bookIndex++
}
$parent = Split-Path -Parent $Destination
New-Item -ItemType Directory -Path $parent -Force | Out-Null
[System.IO.File]::WriteAllLines($Destination,$lines,[System.Text.UTF8Encoding]::new($false))
Write-Output "Converted $($seen.Count) verses in $bookIndex books to $Destination"
