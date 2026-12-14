BIBELLESER - German, English and Afrikaans Bible reader for Windows
===========================================

The program is written in FreeBASIC and uses native Windows Unicode text
controls. It works offline. Three complete 66-book Bibles are included:
German Luther 1912, English Bible in Basic English (1949/1964 text), and
Afrikaans Getroue Afrikaanse Bybel (GAB - konsep / draft, 2026).
The German Luther Bible is selected every time the program starts.
No mouse, web browser, database, or speech service is required.

Updated 16 November 2026: fixed duplicated keyboard processing. Each Up or
Down key now moves one verse instead of skipping every second verse.

BUILD AND START
The included BibelLeser.exe is already compiled for 64-bit Windows.
Open it to start; no installation or compiler is needed to use it.
Keep the bibles folder beside the EXE.

To rebuild or change the program:
Install the standalone Windows FreeBASIC 1.10.1 compiler from:
https://sourceforge.net/projects/fbc/files/FreeBASIC-1.10.1/Binaries-Windows/
Extract it. Open Command Prompt in this folder and run:
build.cmd "C:\path\to\FreeBASIC-1.10.1-win64\fbc.exe"
Alternatively, if fbc.exe is on PATH, run build.cmd without an argument.
Open BibelLeser.exe. Keep the bibles folder beside the EXE, even when moving
the program to another PC. The installed program needs no compiler.

KEYBOARD
Tab / Shift+Tab: move between controls.
Ctrl+M: open the separate continuous-reading window. Type a full book name
and chapter, for example Romer 3, then press Enter. The entire chapter is
placed in one standard read-only text field, with the caret at the start.
For selected verses, type Romer 2:2-14: only verses 2 through 14 are shown.
Single verses such as Romer 2:2 also work. Plain-letter German names work
here too. Use Romans for English or Romeine for Afrikaans.
Use NVDA's Say All command to read continuously: NVDA+Down Arrow with the
desktop keyboard layout, or NVDA+A with the laptop layout. The NVDA modifier
is normally Insert or Caps Lock, depending on your NVDA configuration.
The program focuses the text; it does not automatically start NVDA speech.
Ctrl+Home returns to the beginning. Ctrl+A and Ctrl+C select/copy the text.
Ctrl+M returns to the passage search. Tab / Shift+Tab navigate its controls.
Escape or Alt+F4 closes the reading window and returns to the original view.
Alt+Tab can move between the main reader and the continuous-reading window.
The main book/chapter/verse selection is preserved when reading passages.
Help and passage-window labels follow the selected Bible's language.
NVDA command reference: https://download.nvaccess.org/documentation/en/keyCommands.html

Ctrl+T: translation selection. Arrow keys change translation.
Choose English - Bible in Basic English (1949-1964) for the English text.
Use English book names when English is selected, e.g. John 3:16,
Genesis 1:1 or 1 Corinthians 13:4. Labels, buttons, verse prefixes, window
title, help and error messages switch to English with the English Bible,
and back to German with Luther 1912. All shortcut keys stay the same.
The English translation originated in 1949; the supplied digital edition
is the 1949/1964 text, not an edition from exactly 1953.
Choose Afrikaans - Getroue Afrikaanse Bybel (GAB - konsep) for Afrikaans.
The controls, help and messages switch to Afrikaans. References include
Johannes 3:16, Psalm 23:1 and Genesis 1:1. Accents in book names are optional:
Genesis also matches the source's spelling Génesis. Verse wording and book
display names remain unchanged.
GAB is a new KJV-based draft, not the Afrikaans 1983 or 1933/1953 translation.
Its text may be shared unchanged for personal, non-commercial use with
attribution under CC BY-NC-ND 4.0. See GAB-ATTRIBUTION.txt and GAB-LICENSE.txt.
Ctrl+B: book selection. Arrow keys change book.
Ctrl+K: chapter selection. Arrow keys change chapter.
You can also type a chapter number, such as 23 or 119. Digits entered within
two seconds of each other are combined. The selection updates as you type.
After a pause of more than two seconds, a new number starts. Ctrl+K also
starts a fresh number, even if the chapter field is already focused.
Numbers absent from the current book leave the last valid selection in place.
Ctrl+J: verse list. Up/Down select the previous/next verse in the chapter.
Home/End: first/last verse. Page Up/Page Down also work in the verse list.
The chapter does not wrap when its first or last verse is reached.
Ctrl+R: full reading text. This is a selectable, read-only text field.
Its ordinary arrows move the text cursor for detailed screen-reader review.
Alt+Up/Down in that field changes verse and puts focus back on the verse list.
Ctrl+A in either text field selects all text; Ctrl+C copies selected text.
Ctrl+L: direct reference box. Type Johannes 3:16, then press Enter.
The alternate form Johannes:3:16 is also accepted.
Use the full book name shown in the book list. Spaces and periods in book
names are ignored, so 1 Mose 1:1 and 1. Mose:1:1 both work. Accents and case
are ignored too, so Genesis matches Génesis and Matthaus matches Matthäus.
German umlauts may also be typed as ae/oe/ue. Examples accepted by Ctrl+L:
Matthaus 1:1 or Matthaeus 1:1; Romer 8:28 or Roemer 8:28;
1 Konige 1:1 or 1 Koenige 1:1; Spruche 3:5 or Sprueche 3:5;
Hebraer 11:1 or Hebraeer 11:1. The search also treats sharp-s (ß) as ss.
The Bible text and displayed book names keep their original spelling.
Book abbreviations are not supported. Book names follow the selected Bible.
F1: keyboard help in the selected Bible's language. Alt+F4: close.
Alt+Down opens a book/chapter/translation dropdown; Escape closes it.
In buttons, press Space to activate.

NVDA
Start NVDA before the program. The controls expose text through standard
Windows accessibility, with a preceding label for each field. The verse
list's selected item includes its verse number and full text; selection
changes are intended to be announced by NVDA. Ctrl+R gives access to the
full text for NVDA caret reading and selection. There is no built-in voice.
If NVDA is in browse mode, switch to focus mode with NVDA+Space.
Actual announcements depend on NVDA's settings and must be checked on the
intended user's PC. This package does not claim certified NVDA compatibility.
Choose a German speech voice in NVDA for German pronunciation.

ADDING ANOTHER BIBLE
Place a UTF-8 .tsv file in the bibles folder and restart the program.
The filename without .tsv is the translation name shown in the dropdown.
Each line has exactly these four fields separated by literal TAB characters:
Book name<TAB>chapter number<TAB>verse number<TAB>verse text
Example (replace each <TAB> with a real Tab):
Johannes<TAB>3<TAB>16<TAB>Also hat Gott die Welt geliebt ...
Use one verse per line, no embedded tabs or newlines. Blank lines and lines
beginning with # are ignored. Save as UTF-8; a UTF-8 BOM is permitted.
The optional header #language=en selects English interface text;
#language=de selects German.
#language=af selects Afrikaans labels, buttons, messages and keyboard help.
Afrikaans 1983 Bible text is not bundled: an authorised digital copy is
needed before that translation can be added.
Without a language header, a first book named
Genesis selects English; otherwise the interface defaults to German.
Keep each book together and chapters and verses in increasing numeric order.
Numbering may have gaps. Chapter and verse numbers must be 1 to 999.
The current limit is 40,000 verses per translation and 256 translation files.
Keep each line below 16,000 characters and book names below 200 characters.
Use rights-cleared translations. Modern Luther revisions are not automatically
covered by the public-domain status of Luther 1912.

Import-Luther.ps1 reproduces the bundled TSV from the specific OSIS source
listed in SOURCES.txt. Run from PowerShell:
.\Import-Luther.ps1 -XmlPath "C:\path\to\deu-luther1912.osis.xml"
Other XML dialects require their own converter; the reader itself uses TSV.

FILES
BibelLeser.bas: complete FreeBASIC source.
build.cmd: build command.
bibles\Luther 1912.tsv: complete bundled Bible text.
bibles\English - Bible in Basic English (1949-1964).tsv: English Bible text.
Import-Luther.ps1: reproducible source-data converter.
Import-English.ps1: converts eBible.org's engBBE_vpl.txt to the English TSV.
Import-Afrikaans-GAB.ps1: imports GAB's public book JSON files, verifying
every output verse against the source Afrikaans string.
bibles\Afrikaans - Getroue Afrikaanse Bybel (GAB - konsep).tsv: Afrikaans text.
GAB-ATTRIBUTION.txt and GAB-LICENSE.txt: attribution and sharing conditions.
SOURCES.txt: source attribution and rights notes.

German quick start
==================
Strg+B: Buch wählen. Strg+K: Kapitel wählen. Strg+J: Verse lesen.
Im Kapitelfeld: 23 oder 119 tippen; zwischen Ziffern höchstens zwei Sekunden.
Pfeil auf/ab: vorheriger/nächster Vers innerhalb des Kapitels.
Strg+L: Bibelstelle, zum Beispiel Johannes 3:16, dann Eingabetaste.
Strg+R: vollständigen Vers im Lesetext mit NVDA prüfen.
Strg+T: andere Bibelübersetzung wählen. F1: Hilfe.
