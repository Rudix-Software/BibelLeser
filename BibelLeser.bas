#define UNICODE
#include once "windows.bi"

' UTF-8 files; native Unicode controls expose real text to screen readers.
type VerseRow
    book as string
    chapter as integer
    verse as integer
    body as string
end type
dim shared rows() as VerseRow
dim shared total as integer, firstRow as integer, lastRow as integer
dim shared mainWindow as HWND, translationBox as HWND, bookBox as HWND
dim shared chapterBox as HWND, verseBox as HWND, readingBox as HWND, referenceBox as HWND
dim shared files(0 to 255) as string, fileCount as integer
dim shared activeTranslation as integer
dim shared basePath as string
dim shared fontHandle as HFONT
dim shared chapterOriginalProc as WNDPROC
dim shared chapterDigits as string
dim shared chapterDigitTick as DWORD
dim shared englishInterface as boolean
dim shared afrikaansInterface as boolean
dim shared passageWindow as HWND, passageSearch as HWND, passageBody as HWND
dim shared passageReturnFocus as HWND
dim shared passageTranslation as string

function uiText(byref german as const string, byref english as const string, byref afrikaans as const string = "") as string
    if afrikaansInterface then
        if len(afrikaans) > 0 then return afrikaans
        return english
    end if
    if englishInterface then return english
    return german
end function

function wide(byref s as const string) as wstring ptr
    static buffer as wstring * 32768
    buffer = ""
    if len(s) = 0 then return @buffer
    MultiByteToWideChar(CP_UTF8, 0, strptr(s), -1, @buffer, 32768)
    return @buffer
end function

function narrow(byval s as wstring ptr) as string
    dim n as integer = WideCharToMultiByte(CP_UTF8, 0, s, -1, 0, 0, 0, 0)
    if n < 2 then return ""
    dim result as string = space(n)
    WideCharToMultiByte(CP_UTF8, 0, s, -1, strptr(result), n, 0, 0)
    return left(result, n - 1)
end function

function controlText(byval h as HWND) as string
    dim capacity as integer = GetWindowTextLengthW(h)+1
    dim b as wstring ptr = allocate(capacity*sizeof(wchar))
    if b = 0 then return ""
    GetWindowTextW(h,b,capacity)
    dim result as string = narrow(b)
    deallocate b
    return result
end function

sub setLongText(byval h as HWND, byref textValue as const string)
    dim capacity as integer = MultiByteToWideChar(CP_UTF8,0,strptr(textValue),-1,0,0)
    if capacity < 1 then SetWindowTextW(h,wstr("")) : exit sub
    dim b as wstring ptr = allocate(capacity*sizeof(wchar))
    if b = 0 then exit sub
    MultiByteToWideChar(CP_UTF8,0,strptr(textValue),-1,b,capacity)
    SetWindowTextW(h,b)
    deallocate b
end sub

sub problem(byref s as const string)
    if command(1) = "--self-test" then
        dim logFile as integer = freefile
        open "startup-check.txt" for append as #logFile
        print #logFile, s
        close #logFile
        exit sub
    end if
    dim dialogTitle as wstring * 64 = *wide(uiText("BibelLeser","Bible Reader","Bybelleser"))
    MessageBoxW(mainWindow, wide(s), @dialogTitle, MB_OK or MB_ICONINFORMATION)
end sub

sub applyInterfaceLanguage()
    SetWindowTextW(GetDlgItem(mainWindow,201),wide(uiText("Bibelübersetzung (Strg+T)","Bible translation (Ctrl+T)","Bybelvertaling (Ctrl+T)")))
    SetWindowTextW(GetDlgItem(mainWindow,202),wide(uiText("Buch (Strg+B)","Book (Ctrl+B)","Boek (Ctrl+B)")))
    SetWindowTextW(GetDlgItem(mainWindow,203),wide(uiText("Kapitel (Strg+K)","Chapter (Ctrl+K)","Hoofstuk (Ctrl+K)")))
    SetWindowTextW(GetDlgItem(mainWindow,204),wide(uiText("Verse: Pfeil auf/ab (Strg+J)","Verses: Up/Down arrows (Ctrl+J)","Verse: Op/Af-pyle (Ctrl+J)")))
    SetWindowTextW(GetDlgItem(mainWindow,205),wide(uiText("Lesetext (Strg+R)","Reading text (Ctrl+R)","Leesteks (Ctrl+R)")))
    SetWindowTextW(GetDlgItem(mainWindow,206),wide(uiText("Bibelstelle (Strg+L)","Bible reference (Ctrl+L)","Bybelverwysing (Ctrl+L)")))
    SetWindowTextW(GetDlgItem(mainWindow,107),wide(uiText("Aufrufen","Go to reference","Gaan na teks")))
    SetWindowTextW(GetDlgItem(mainWindow,108),wide(uiText("Hilfe (F1)","Help (F1)","Hulp (F1)")))
end sub

function itemText(byval h as HWND) as string
    dim b as wstring * 1024
    dim i as integer = SendMessage(h, CB_GETCURSEL, 0, 0)
    if i < 0 then return ""
    SendMessageW(h, CB_GETLBTEXT, i, cast(LPARAM, @b))
    return narrow(@b)
end function

sub addItem(byval h as HWND, byref textValue as const string)
    SendMessageW(h, CB_ADDSTRING, 0, cast(LPARAM, wide(textValue)))
end sub

function numberValue(byref s as const string) as integer
    if len(s) = 0 or len(s) > 3 then return 0
    for i as integer = 1 to len(s)
        if mid(s,i,1) < "0" or mid(s,i,1) > "9" then return 0
    next
    return valint(s)
end function

sub displayVerse()
    dim selected as integer = SendMessage(verseBox, LB_GETCURSEL, 0, 0)
    if selected < 0 then exit sub
    dim i as integer = firstRow + selected
    dim textValue as string = rows(i).book & " " & rows(i).chapter & ":" & rows(i).verse & chr(13,10,13,10) & rows(i).body
    SetWindowTextW(readingBox, wide(textValue))
    SendMessage(readingBox, EM_SETSEL, 0, 0)
    NotifyWinEvent(EVENT_OBJECT_VALUECHANGE, readingBox, OBJID_CLIENT, CHILDID_SELF)
end sub

sub fillVerses()
    SendMessage(verseBox, LB_RESETCONTENT, 0, 0)
    dim b as string = itemText(bookBox)
    dim c as integer = valint(itemText(chapterBox))
    firstRow = 0 : lastRow = -1
    for i as integer = 0 to total - 1
        if rows(i).book = b and rows(i).chapter = c then
            if lastRow < 0 then firstRow = i
            lastRow = i
            dim s as string = uiText("Vers ","Verse ","Vers ") & rows(i).verse & ": " & rows(i).body
            SendMessageW(verseBox, LB_ADDSTRING, 0, cast(LPARAM, wide(s)))
        end if
    next
    SendMessage(verseBox, LB_SETCURSEL, 0, 0)
    displayVerse()
end sub

sub fillChapters()
    SendMessage(chapterBox, CB_RESETCONTENT, 0, 0)
    dim b as string = itemText(bookBox), previous as integer = -1
    for i as integer = 0 to total - 1
        if rows(i).book = b and rows(i).chapter <> previous then
            addItem(chapterBox, str(rows(i).chapter))
            previous = rows(i).chapter
        end if
    next
    SendMessage(chapterBox, CB_SETCURSEL, 0, 0)
    fillVerses()
end sub

function loadBible(byref path as const string) as boolean
    dim dataFile as HANDLE = CreateFileW(wide(path),GENERIC_READ,FILE_SHARE_READ,0,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0)
    if dataFile = INVALID_HANDLE_VALUE then
        problem(uiText("Bibeldatei kann nicht geöffnet werden: ","Cannot open Bible file: ","Kan nie die Bybellêer oopmaak nie: ") & path)
        return false
    end if
    dim fileSize as DWORD = GetFileSize(dataFile,0), bytesRead as DWORD
    if fileSize = 0 or fileSize > 64000000 then CloseHandle(dataFile) : return false
    dim contents as string = space(fileSize)
    dim readOK as integer = ReadFile(dataFile,strptr(contents),fileSize,@bytesRead,0)
    CloseHandle(dataFile)
    if readOK = 0 or bytesRead <> fileSize then return false
    if MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,strptr(contents),len(contents),0,0) = 0 then
        problem(uiText("Die Bibeldatei ist nicht gültiges UTF-8.","The Bible file is not valid UTF-8.","Die Bybellêer is nie geldige UTF-8 nie.")) : return false
    end if
    if left(contents,3) = chr(&hEF,&hBB,&hBF) then contents = mid(contents,4)
    ' Parse first into temporary storage so a bad addition cannot erase the Bible.
    dim pending() as VerseRow
    redim pending(0 to 39999)
    dim count as integer = 0, lineNumber as integer = 0
    dim languageCode as string
    dim valid as boolean = true
    dim position as integer = 1
    while position <= len(contents)
        dim endPosition as integer = instr(position,contents,chr(10))
        if endPosition = 0 then endPosition = len(contents)+1
        dim s as string = mid(contents,position,endPosition-position)
        if right(s,1) = chr(13) then s = left(s,len(s)-1)
        position = endPosition+1
        lineNumber += 1
        if s = "#language=en" then languageCode = "en"
        if s = "#language=de" then languageCode = "de"
        if s = "#language=af" then languageCode = "af"
        if len(s) = 0 or left(s,1) = "#" then continue while
        dim a as integer = instr(s, chr(9)), b as integer = instr(a+1,s,chr(9)), c as integer = instr(b+1,s,chr(9))
        if a < 2 or a > 201 or b <= a+1 or c <= b+1 or count > 39999 or len(s) > 16000 or instr(c+1,s,chr(9)) > 0 or instr(s,chr(0)) > 0 then
            valid = false : exit while
        end if
        pending(count).book = left(s,a-1)
        pending(count).chapter = numberValue(mid(s,a+1,b-a-1))
        pending(count).verse = numberValue(mid(s,b+1,c-b-1))
        pending(count).body = mid(s,c+1)
        if pending(count).chapter < 1 or pending(count).verse < 1 or len(pending(count).body) = 0 then
            valid = false : exit while
        end if
        ' Each book must occur once, chapters and verses in strictly increasing order.
        if count > 0 then
            if pending(count).book = pending(count-1).book then
                if pending(count).chapter < pending(count-1).chapter then valid = false
                if pending(count).chapter = pending(count-1).chapter and pending(count).verse <= pending(count-1).verse then valid = false
            else
                for j as integer = 0 to count-1
                    if pending(j).book = pending(count).book then valid = false : exit for
                next
            end if
        end if
        if not valid then exit while
        count += 1
    wend
    if not valid or count = 0 then
        problem(uiText("Ungültige Bibeldatei, Zeile ","Invalid Bible file, line ","Ongeldige Bybellêer, reël ") & lineNumber & uiText(". Format siehe README.txt.",". See README.txt for the file format.",". Sien README.txt vir die lêerformaat."))
        return false
    end if
    total = count
    redim rows(0 to total-1)
    for i as integer = 0 to total-1 : rows(i) = pending(i) : next
    if languageCode = "" and rows(0).book = "Genesis" then languageCode = "en"
    englishInterface = (languageCode = "en")
    afrikaansInterface = (languageCode = "af")
    applyInterfaceLanguage()
    SendMessage(bookBox, CB_RESETCONTENT, 0, 0)
    dim previous as string
    for i as integer = 0 to total-1
        if rows(i).book <> previous then addItem(bookBox, rows(i).book) : previous = rows(i).book
    next
    SendMessage(bookBox, CB_SETCURSEL, 0, 0)
    fillChapters()
    SetWindowTextW(mainWindow,wide(uiText("BibelLeser - ","Bible Reader - ","Bybelleser - ") & itemText(translationBox)))
    return true
end function

function normalized(byref s as const string, byval spellUmlauts as boolean = false) as string
    ' Match book names regardless of case, accent marks, spaces or periods.
    ' Bible display names and verse wording remain unchanged.
    dim original as wstring * 2048 = *wide(trim(s))
    dim decomposed as wstring * 4096
    if FoldStringW(MAP_COMPOSITE,@original,-1,@decomposed,4096) = 0 then decomposed = original
    CharLowerBuffW(@decomposed,len(decomposed))
    dim cleaned as wstring * 4096
    dim lengthValue as integer = 0
    for i as integer = 1 to len(decomposed)
        dim codePoint as integer = asc(decomposed,i)
        if codePoint = &h0308 and spellUmlauts and lengthValue > 0 then
            dim precedingLetter as integer = cleaned[lengthValue-1]
            if precedingLetter = asc("a") or precedingLetter = asc("o") or precedingLetter = asc("u") then
                cleaned[lengthValue] = asc("e")
                lengthValue += 1
            end if
        end if
        if codePoint = 32 or codePoint = 46 or (codePoint >= &h0300 and codePoint <= &h036F) then continue for
        if codePoint = &h00DF or codePoint = &h1E9E then
            cleaned[lengthValue] = asc("s")
            lengthValue += 1
            codePoint = asc("s")
        end if
        cleaned[lengthValue] = codePoint
        lengthValue += 1
    next
    cleaned[lengthValue] = 0
    return narrow(@cleaned)
end function

function referenceBook(byval nameText as string) as string
    dim key as string = normalized(nameText), matchName as string
    if len(key) = 0 then return ""
    dim matches as integer
    dim count as integer = SendMessage(bookBox, CB_GETCOUNT, 0, 0)
    for i as integer = 0 to count-1
        dim labelText as wstring * 1024
        SendMessageW(bookBox, CB_GETLBTEXT, i, cast(LPARAM,@labelText))
        dim nameValue as string = narrow(@labelText)
        dim plain as string = normalized(nameValue), spelledName as string = normalized(nameValue,true)
        if key = plain or key = spelledName then return nameValue
        if left(plain,len(key)) = key or left(spelledName,len(key)) = key then
            matchName = nameValue
            matches += 1
        end if
    next
    if matches = 1 then return matchName
    return ""
end function

function buildPassage(byref query as const string, byref body as string, byref heading as string, byref errorText as string, byref selectionStart as integer, byref selectionEnd as integer) as boolean
    body = "" : heading = "" : selectionStart = -1 : selectionEnd = -1
    errorText = uiText("Bitte Buch und Kapitel eingeben, z.B. Romer 3 oder Romer 2:2-14.","Enter a book and chapter, e.g. Romans 3 or Romans 2:2-14.","Tik 'n boek en hoofstuk, bv. Romeine 3 of Romeine 2:2-14.")
    dim value as string = trim(query), bookChapter as string = value, verseRange as string
    dim colon as integer = instr(value,":")
    if colon > 0 then
        bookChapter = trim(left(value,colon-1))
        verseRange = trim(mid(value,colon+1))
        if len(verseRange) = 0 then return false
    end if
    dim splitAt as integer
    for i as integer = len(bookChapter) to 1 step -1
        if mid(bookChapter,i,1) = " " then splitAt = i : exit for
    next
    if splitAt < 2 then return false
    dim bookName as string = referenceBook(left(bookChapter,splitAt-1))
    dim chapterNumber as integer = numberValue(trim(mid(bookChapter,splitAt+1)))
    if chapterNumber < 1 then return false
    dim firstVerse as integer = 0, finalVerse as integer = 0
    if colon > 0 then
        dim dash as integer = instr(verseRange,"-")
        if dash > 0 then
            firstVerse = numberValue(trim(left(verseRange,dash-1)))
            finalVerse = numberValue(trim(mid(verseRange,dash+1)))
        else
            firstVerse = numberValue(verseRange) : finalVerse = firstVerse
        end if
        if firstVerse < 1 or finalVerse < firstVerse then return false
    end if
    errorText = uiText("Buch, Kapitel oder Versbereich nicht gefunden. Bitte vollständigen Buchnamen und gültige Versnummern eingeben.","Book, chapter or verse range not found. Use the full book name and valid verse numbers.","Boek, hoofstuk of versreeks nie gevind nie. Gebruik die volle boeknaam en geldige versnommers.")
    dim chapterStart as integer = -1, chapterEnd as integer
    for i as integer = 0 to total-1
        if rows(i).chapter <> chapterNumber then continue for
        if rows(i).book = bookName then chapterStart = i : exit for
    next
    if chapterStart < 0 then return false
    chapterEnd = chapterStart
    while chapterEnd+1 < total
        if rows(chapterEnd+1).book <> rows(chapterStart).book or rows(chapterEnd+1).chapter <> chapterNumber then exit while
        chapterEnd += 1
    wend
    if colon = 0 then
        selectionStart = chapterStart : selectionEnd = chapterEnd
    else
        for i as integer = chapterStart to chapterEnd
            if rows(i).verse = firstVerse then selectionStart = i
            if rows(i).verse = finalVerse then selectionEnd = i
        next
        if selectionStart < 0 or selectionEnd < selectionStart then return false
    end if
    heading = rows(chapterStart).book & " " & chapterNumber
    if colon > 0 then
        heading &= ":" & firstVerse
        if firstVerse <> finalVerse then heading &= "-" & finalVerse
    end if
    body = heading & chr(13,10,13,10)
    for i as integer = selectionStart to selectionEnd
        body &= rows(i).verse & ". " & rows(i).body
        if i < selectionEnd then body &= chr(13,10,13,10)
    next
    errorText = ""
    return true
end function

sub readPassage()
    dim textValue as string, heading as string, errorText as string
    dim startIndex as integer, endIndex as integer
    if not buildPassage(controlText(passageSearch),textValue,heading,errorText,startIndex,endIndex) then
        dim caption as wstring * 128 = *wide(uiText("Lesefenster","Continuous reading","Deurlopende lees"))
        MessageBoxW(passageWindow,wide(errorText),@caption,MB_OK or MB_ICONINFORMATION)
        SetFocus(passageSearch)
        return
    end if
    setLongText(passageBody,textValue)
    SetWindowTextW(passageWindow,wide(heading & " - " & itemText(translationBox)))
    passageTranslation = itemText(translationBox)
    SendMessage(passageBody,EM_SETSEL,0,0)
    SendMessage(passageBody,EM_SCROLLCARET,0,0)
    SetFocus(passageBody)
    NotifyWinEvent(EVENT_OBJECT_VALUECHANGE,passageBody,OBJID_CLIENT,CHILDID_SELF)
end sub

function passageWindowProc(byval h as HWND, byval messageId as UINT, byval wp as WPARAM, byval lp as LPARAM) as LRESULT
    select case messageId
    case WM_COMMAND
        if loword(wp) = 304 then readPassage() : return 0
    case WM_SIZE
        dim widthValue as integer = loword(lp), heightValue as integer = hiword(lp)
        if passageBody <> 0 then
            MoveWindow(passageSearch,16,44,widthValue-210,32,true)
            MoveWindow(GetDlgItem(h,304),widthValue-178,42,162,36,true)
            MoveWindow(GetDlgItem(h,305),16,88,widthValue-32,50,true)
            MoveWindow(GetDlgItem(h,306),16,146,widthValue-32,26,true)
            MoveWindow(passageBody,16,178,widthValue-32,heightValue-194,true)
        end if
        return 0
    case WM_GETMINMAXINFO
        dim limits as MINMAXINFO ptr = cast(MINMAXINFO ptr,lp)
        limits->ptMinTrackSize.x = 650 : limits->ptMinTrackSize.y = 450
        return 0
    case WM_CLOSE : DestroyWindow(h) : return 0
    case WM_DESTROY
        passageWindow = 0 : passageSearch = 0 : passageBody = 0
        SetForegroundWindow(mainWindow)
        if IsWindow(passageReturnFocus) then SetFocus(passageReturnFocus)
        return 0
    end select
    return DefWindowProcW(h,messageId,wp,lp)
end function

sub openPassageWindow(byval makeVisible as boolean = true)
    if passageWindow = 0 then
        passageReturnFocus = GetFocus()
        ' A normal top-level window is reachable independently through Alt+Tab.
        passageWindow = CreateWindowExW(WS_EX_CONTROLPARENT or WS_EX_APPWINDOW,wstr("BibelPassageWindow"),wstr(""),WS_OVERLAPPEDWINDOW,CW_USEDEFAULT,CW_USEDEFAULT,940,720,0,0,GetModuleHandle(0),0)
        dim labelHandle as HWND = CreateWindowExW(0,wstr("STATIC"),wstr(""),WS_CHILD or WS_VISIBLE,16,12,850,26,passageWindow,cast(HMENU,301),GetModuleHandle(0),0)
        passageSearch = CreateWindowExW(WS_EX_CLIENTEDGE,wstr("EDIT"),wstr(""),WS_CHILD or WS_VISIBLE or WS_TABSTOP or ES_AUTOHSCROLL,16,44,700,32,passageWindow,cast(HMENU,302),GetModuleHandle(0),0)
        SendMessage(passageSearch,EM_SETLIMITTEXT,200,0)
        CreateWindowExW(0,wstr("BUTTON"),wstr(""),WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON,730,42,162,36,passageWindow,cast(HMENU,304),GetModuleHandle(0),0)
        CreateWindowExW(0,wstr("STATIC"),wstr(""),WS_CHILD or WS_VISIBLE,16,88,850,50,passageWindow,cast(HMENU,305),GetModuleHandle(0),0)
        CreateWindowExW(0,wstr("STATIC"),wstr(""),WS_CHILD or WS_VISIBLE,16,146,850,26,passageWindow,cast(HMENU,306),GetModuleHandle(0),0)
        passageBody = CreateWindowExW(WS_EX_CLIENTEDGE,wstr("EDIT"),wstr(""),WS_CHILD or WS_VISIBLE or WS_TABSTOP or ES_MULTILINE or ES_READONLY or ES_AUTOVSCROLL or WS_VSCROLL,16,178,850,450,passageWindow,cast(HMENU,303),GetModuleHandle(0),0)
        for controlId as integer = 301 to 306
            dim child as HWND = GetDlgItem(passageWindow,controlId)
            if child <> 0 then SendMessage(child,WM_SETFONT,cast(WPARAM,fontHandle),true)
        next
        SendMessage(passageBody,EM_SETLIMITTEXT,0,0)
    end if
    SetWindowTextW(GetDlgItem(passageWindow,301),wide(uiText("Buch und Kapitel oder Versbereich (Strg+M)","Book and chapter or verse range (Ctrl+M)","Boek en hoofstuk of versreeks (Ctrl+M)")))
    SetWindowTextW(GetDlgItem(passageWindow,304),wide(uiText("Lesen","Read passage","Lees teks")))
    SetWindowTextW(GetDlgItem(passageWindow,305),wide(uiText("Beispiele: Romer 3; Romer 2:2-14. Eingabe: lesen. NVDA: Alles lesen. Esc: schließen.","Examples: Romans 3; Romans 2:2-14. Enter: read. Use NVDA's Say All command. Esc: close.","Voorbeelde: Romeine 3; Romeine 2:2-14. Enter: lees. Gebruik NVDA se Lees alles-opdrag. Esc: sluit.")))
    SetWindowTextW(GetDlgItem(passageWindow,306),wide(uiText("Fortlaufender Lesetext","Continuous passage text","Deurlopende leesteks")))
    if passageTranslation <> itemText(translationBox) then
        SetWindowTextW(passageBody,wstr(""))
        SetWindowTextW(passageSearch,wstr(""))
    end if
    SetWindowTextW(passageWindow,wide(uiText("Lesefenster - ","Continuous reading - ","Deurlopende lees - ") & itemText(translationBox)))
    if makeVisible then
        dim clientBounds as RECT
        GetClientRect(passageWindow,@clientBounds)
        SendMessage(passageWindow,WM_SIZE,0,makelong(clientBounds.right,clientBounds.bottom))
        ShowWindow(passageWindow,SW_SHOW)
        SetForegroundWindow(passageWindow)
        SetFocus(passageSearch)
    end if
    SendMessage(passageSearch,EM_SETSEL,0,-1)
end sub

function verifyPassageReading(byref bookAlias as const string) as integer
    dim failures as integer = 0
    dim savedBook as string = itemText(bookBox), savedChapter as string = itemText(chapterBox)
    dim savedVerse as integer = SendMessage(verseBox,LB_GETCURSEL,0,0)
    dim savedText as string = controlText(readingBox)
    dim textValue as string, heading as string, errorText as string
    dim a as integer, b as integer
    if not buildPassage(bookAlias & " 3",textValue,heading,errorText,a,b) then
        return 1
    end if
    if rows(a).chapter <> 3 or rows(a).verse <> 1 or rows(b).verse <> 31 or b-a+1 <> 31 then failures += 1
    if instr(textValue,rows(a).body) = 0 or instr(textValue,rows(b).body) = 0 then failures += 1
    if not buildPassage(bookAlias & " 2:2-14",textValue,heading,errorText,a,b) then
        return failures+1
    end if
    if rows(a).chapter <> 2 or rows(a).verse <> 2 or rows(b).verse <> 14 or b-a+1 <> 13 then failures += 1
    if instr(textValue,rows(a-1).body) > 0 or instr(textValue,rows(b+1).body) > 0 then failures += 1
    if instr(textValue,rows(a).body) = 0 or instr(textValue,rows(b).body) = 0 then failures += 1
    dim invalidQueries(0 to 5) as string = {bookAlias & " 2:14-2",bookAlias & " 2:2-999",bookAlias & " 0",bookAlias & " 2:0-2",bookAlias & " 2:","UnknownBook 3"}
    for queryIndex as integer = 0 to 5
        if buildPassage(invalidQueries(queryIndex),textValue,heading,errorText,a,b) then failures += 1
        if len(errorText) = 0 then failures += 1
    next
    openPassageWindow(false)
    SetWindowTextW(passageSearch,wide(bookAlias & " 2:2-14"))
    SendMessage(passageWindow,WM_COMMAND,304,cast(LPARAM,GetDlgItem(passageWindow,304)))
    if not buildPassage(bookAlias & " 2:2-14",textValue,heading,errorText,a,b) then return failures+1
    if controlText(passageBody) <> textValue then failures += 1
    ' Long Unicode text must not be truncated at the old 32768-character limit.
    dim longText as string = string(70000,"x") & " äöü é Afrikaans" & chr(13,10)
    setLongText(passageBody,longText)
    if controlText(passageBody) <> longText then failures += 1
    if itemText(bookBox) <> savedBook or itemText(chapterBox) <> savedChapter then failures += 1
    if SendMessage(verseBox,LB_GETCURSEL,0,0) <> savedVerse or controlText(readingBox) <> savedText then failures += 1
    DestroyWindow(passageWindow)
    return failures
end function

sub goReference()
    dim s as string = trim(controlText(referenceBox))
    dim b as string = referenceBook(s), c as integer = 1, v as integer = 1
    if b = "" then
        dim p as integer
        for i as integer = len(s) to 1 step -1
            if mid(s,i,1) = ":" then p = i : exit for
            if p = 0 and mid(s,i,1) = " " then p = i
        next
        c = 0 : v = 0
        if p >= 2 then
            dim bookChapter as string = rtrim(left(s,p-1))
            dim lastNumber as integer = numberValue(trim(mid(s,p+1)))
            b = referenceBook(bookChapter)
            if b <> "" and mid(s,p,1) = " " then
                c = lastNumber : v = 1
            else
                for i as integer = len(bookChapter) to 1 step -1
                    if mid(bookChapter,i,1) = " " or mid(bookChapter,i,1) = ":" then
                        b = referenceBook(left(bookChapter,i-1))
                        c = numberValue(trim(mid(bookChapter,i+1)))
                        v = lastNumber
                        exit for
                    end if
                next
            end if
        end if
    end if
    if c < 1 or v < 1 then
        problem(uiText("Ungültige Bibelstelle: ","Invalid reference: ","Ongeldige verwysing: ") & s & chr(13,10) & uiText("Bitte Buchname und, falls angegeben, Kapitel und Vers prüfen.","Check the book name and any chapter and verse numbers.","Kontroleer die boeknaam en enige hoofstuk- en versnommers."))
        exit sub
    end if
    for i as integer = 0 to total-1
        if rows(i).chapter <> c or rows(i).verse <> v then continue for
        if rows(i).book = b then
            dim bookIndex as integer = 0
            for j as integer = 1 to i
                if rows(j).book <> rows(j-1).book then bookIndex += 1
            next
            SendMessage(bookBox, CB_SETCURSEL, bookIndex, 0)
            fillChapters()
            dim ci as integer = SendMessageW(chapterBox, CB_FINDSTRINGEXACT, -1, cast(LPARAM, wide(str(c))))
            SendMessage(chapterBox, CB_SETCURSEL, ci, 0)
            fillVerses()
            SendMessage(verseBox, LB_SETCURSEL, i-firstRow, 0)
            displayVerse()
            SetFocus(verseBox)
            return
        end if
    next
    problem(uiText("Bibelstelle nicht gefunden. Bitte vollständigen Buchnamen, Kapitel und Vers prüfen.","Reference not found. Check the full book name, chapter and verse.","Bybelverwysing nie gevind nie. Kontroleer die volle boeknaam, hoofstuk en vers."))
    SetFocus(referenceBox)
end sub

function helpContents() as string
    if afrikaansInterface then
        return "Sleutelbord:" & chr(13,10) & _
            "Tab / Shift+Tab: volgende / vorige veld." & chr(13,10) & _
            "Ctrl+B: boek. Ctrl+K: hoofstuk. Ctrl+J: verslys." & chr(13,10) & _
            "Hoofstuk: tik syfers binne twee sekondes, bv. 23 of 119." & chr(13,10) & _
            "Ctrl+L: tik die eerste letters totdat die boeknaam verskyn. Druk Spasie om dit te aanvaar. Bv. Ps 23. Enter: gaan na teks." & chr(13,10) & _
            "Ctrl+T: Bybelvertaling. Ctrl+R: leesteks." & chr(13,10) & _
            "Ctrl+M: lees 'n hele hoofstuk of versreeks in 'n aparte venster; gebruik NVDA se Lees alles-opdrag." & chr(13,10) & _
            "Verslys: Op/Af lees die vorige/volgende vers in die hoofstuk." & chr(13,10) & _
            "Home/End: eerste/laaste vers. Leesteks: pyltjies beweeg die tekswyser." & chr(13,10) & _
            "In die leesteks: Alt+Op/Af verander die vers. Ctrl+A kies al die teks." & chr(13,10) & _
            "Verwysing: Johannes 3:16 of Johannes:3:16. F1: hulp. Alt+F4: sluit." & chr(13,10,13,10) & _
            "GAB (konsep): © Getroue Afrikaanse Bybel 2026." & chr(13,10) & _
            "CC BY-NC-ND 4.0: persoonlike, nie-kommersiële gebruik; ongewysigde teks." & chr(13,10) & _
            "Bron: https://getroueafrikaansebybel.com/ . Sien GAB-LICENSE.txt."
    end if
    if englishInterface then
        return "Keyboard:" & chr(13,10) & _
            "Tab / Shift+Tab: next / previous field." & chr(13,10) & _
            "Ctrl+B: book. Ctrl+K: chapter. Ctrl+J: verse list." & chr(13,10) & _
            "Chapter: type digits within two seconds, e.g. 23 or 119." & chr(13,10) & _
            "Ctrl+L: type the first letters until a book name appears. Press Space to accept it. E.g. Ps 23. Enter: go to reference." & chr(13,10) & _
            "Ctrl+T: Bible translation. Ctrl+R: reading text." & chr(13,10) & _
            "Ctrl+M: read a whole chapter or verse range in a separate window; use NVDA's Say All command." & chr(13,10) & _
            "Verse list: Up/Down reads the previous/next verse in the chapter." & chr(13,10) & _
            "Home/End: first/last verse. Reading text: arrows move the text cursor." & chr(13,10) & _
            "In reading text: Alt+Up/Down changes verse. Ctrl+A selects all text." & chr(13,10) & _
            "Reference: John 3:16 or John:3:16. F1: help. Alt+F4: exit."
    end if
    return "Tastatur:" & chr(13,10) & _
        "Tab / Umschalt+Tab: nächstes / vorheriges Feld." & chr(13,10) & _
        "Strg+B: Buch. Strg+K: Kapitel. Strg+J: Versliste." & chr(13,10) & _
        "Kapitel: Ziffern innerhalb von zwei Sekunden eingeben, z.B. 23 oder 119." & chr(13,10) & _
        "Strg+L: Buchanfang eingeben, bis der Buchname erscheint. Mit der Leertaste übernehmen. Z. B. Ps 23. Eingabe: aufrufen." & chr(13,10) & _
        "Strg+T: Bibelübersetzung. Strg+R: Lesetext." & chr(13,10) & _
        "Strg+M: ganzes Kapitel oder Versbereich im Lesefenster; NVDA: Alles lesen." & chr(13,10) & _
        "Versliste: Pfeil auf/ab liest vorherigen/nächsten Vers im Kapitel." & chr(13,10) & _
        "Pos1/Ende: erster/letzter Vers. Lesetext: Pfeile bewegen den Textcursor." & chr(13,10) & _
        "Im Lesetext: Alt+auf/ab wechselt den Vers. Strg+A markiert den Text." & chr(13,10) & _
        "Bibelstelle: Johannes 3:16 oder Johannes:3:16. F1: Hilfe. Alt+F4: beenden." & chr(13,10) & _
        "Buchnamen ohne Sonderzeichen: z.B. Matthaus/Matthaeus, Romer/Roemer, Spruche/Sprueche."
end function

sub helpText()
    problem(helpContents())
end sub

function verifyInterfaceLanguage(byval expectedEnglish as boolean) as boolean
    dim controlIds(0 to 7) as integer = {201,202,203,204,205,206,107,108}
    dim englishLabels(0 to 7) as string = {"Bible translation (Ctrl+T)","Book (Ctrl+B)","Chapter (Ctrl+K)","Verses: Up/Down arrows (Ctrl+J)","Reading text (Ctrl+R)","Bible reference (Ctrl+L)","Go to reference","Help (F1)"}
    dim germanLabels(0 to 7) as string = {"Bibelübersetzung (Strg+T)","Buch (Strg+B)","Kapitel (Strg+K)","Verse: Pfeil auf/ab (Strg+J)","Lesetext (Strg+R)","Bibelstelle (Strg+L)","Aufrufen","Hilfe (F1)"}
    if englishInterface <> expectedEnglish then return false
    for labelIndex as integer = 0 to 7
        dim expectedLabel as string = germanLabels(labelIndex)
        if expectedEnglish then expectedLabel = englishLabels(labelIndex)
        if controlText(GetDlgItem(mainWindow,controlIds(labelIndex))) <> expectedLabel then return false
    next
    dim verseItem as wstring * 32768
    SendMessageW(verseBox,LB_GETTEXT,0,cast(LPARAM,@verseItem))
    if expectedEnglish then
        if left(narrow(@verseItem),6) <> "Verse " then return false
        if instr(controlText(mainWindow),"Bible Reader - ") <> 1 then return false
        if instr(helpContents(),"Keyboard:") <> 1 or instr(helpContents(),"John 3:16") = 0 then return false
    else
        if left(narrow(@verseItem),5) <> "Vers " then return false
        if instr(controlText(mainWindow),"BibelLeser - ") <> 1 then return false
        if instr(helpContents(),"Tastatur:") <> 1 or instr(helpContents(),"Johannes 3:16") = 0 then return false
    end if
    return true
end function

sub dispatchControlMessage(byref eventMessage as MSG)
    if eventMessage.message = WM_CHAR and (eventMessage.hwnd = referenceBox or eventMessage.hwnd = passageSearch) then
        dim searchBox as HWND = eventMessage.hwnd
        if IsCharAlphaW(eventMessage.wParam) <> 0 then
            SendMessageW(searchBox, WM_CHAR, eventMessage.wParam, eventMessage.lParam)
            dim prefix as string = controlText(searchBox)
            dim typedLength as integer = len(*wide(prefix))
            dim caret as DWORD
            SendMessage(searchBox, EM_GETSEL, 0, cast(LPARAM,@caret))
            if typedLength >= 2 and caret = typedLength then
                dim completedBook as string = referenceBook(prefix)
                dim bookLength as integer = len(*wide(completedBook))
                if bookLength > typedLength then
                    dim bookPrefix as wstring * 201 = left(*wide(completedBook),typedLength)
                    if normalized(narrow(@bookPrefix)) = normalized(prefix) then
                        SendMessage(searchBox, EM_SETSEL, 0, -1)
                        SendMessageW(searchBox, EM_REPLACESEL, true, cast(LPARAM,wide(completedBook)))
                        SendMessage(searchBox, EM_SETSEL, typedLength, bookLength)
                    end if
                end if
            end if
            exit sub
        end if
        dim typedDigit as integer = eventMessage.wParam >= asc("0") and eventMessage.wParam <= asc("9")
        if eventMessage.wParam = asc(" ") or eventMessage.wParam = asc(":") or typedDigit then
            dim inputText as string = controlText(searchBox)
            dim textLength as integer = len(*wide(inputText))
            dim selectionStart as DWORD, selectionEnd as DWORD
            SendMessage(searchBox, EM_GETSEL, cast(WPARAM,@selectionStart), cast(LPARAM,@selectionEnd))
            if selectionEnd = textLength then
                dim separatorText as string = chr(eventMessage.wParam)
                if selectionStart >= 2 and selectionStart < selectionEnd then
                    dim typedPrefix as wstring * 201 = left(*wide(inputText),selectionStart)
                    if referenceBook(narrow(@typedPrefix)) = inputText then
                        if mid(*wide(inputText),selectionStart+1,1) <> wstr(separatorText) then
                            SendMessage(searchBox, EM_SETSEL, selectionEnd, selectionEnd)
                            if typedDigit then SendMessageW(searchBox, WM_CHAR, asc(" "), 0)
                        end if
                    end if
                elseif selectionStart = selectionEnd and not typedDigit then
                    dim completedBook as string = referenceBook(inputText)
                    if completedBook <> "" and completedBook <> inputText and instr(lcase(completedBook),lcase(inputText & separatorText)) <> 1 then
                        SendMessage(searchBox, EM_SETSEL, 0, -1)
                        SendMessageW(searchBox, EM_REPLACESEL, true, cast(LPARAM,wide(completedBook & separatorText)))
                        exit sub
                    end if
                end if
                SendMessageW(searchBox, WM_CHAR, eventMessage.wParam, eventMessage.lParam)
                exit sub
            end if
        end if
    end if
    if passageWindow <> 0 then
        if eventMessage.hwnd = passageWindow or IsChild(passageWindow,eventMessage.hwnd) <> 0 then
            if IsDialogMessageW(passageWindow,@eventMessage) = 0 then
                TranslateMessage(@eventMessage)
                DispatchMessageW(@eventMessage)
            end if
            exit sub
        end if
    end if
    ' Handle chapter digits before the dialog manager/native combo interprets
    ' the key. Do not also translate it into a second WM_CHAR afterwards.
    if eventMessage.message = WM_KEYDOWN and (eventMessage.hwnd = chapterBox or IsChild(chapterBox,eventMessage.hwnd) <> 0) then
        if (GetKeyState(VK_CONTROL) and &h8000) = 0 and (GetKeyState(VK_MENU) and &h8000) = 0 then
            dim digitValue as integer = -1
            if eventMessage.wParam >= asc("0") and eventMessage.wParam <= asc("9") then digitValue = eventMessage.wParam-asc("0")
            if eventMessage.wParam >= VK_NUMPAD0 and eventMessage.wParam <= VK_NUMPAD9 then digitValue = eventMessage.wParam-VK_NUMPAD0
            if digitValue >= 0 then
                SendMessageW(chapterBox,WM_CHAR,asc("0")+digitValue,eventMessage.lParam)
                exit sub
            end if
        end if
    end if
    ' Win32 BOOL is an integer: NOT 1 is -2 in FreeBASIC, which is still true.
    ' IsDialogMessage already dispatches handled input; never dispatch it twice.
    if IsDialogMessageW(mainWindow,@eventMessage) = 0 then
        TranslateMessage(@eventMessage)
        DispatchMessageW(@eventMessage)
    end if
end sub

function chapterInputProc(byval h as HWND, byval messageId as UINT, byval wp as WPARAM, byval lp as LPARAM) as LRESULT
    select case messageId
    case WM_SETFOCUS, WM_KILLFOCUS
        chapterDigits = ""
    case WM_KEYDOWN
        ' Navigation or another action starts a fresh numeric entry.
        if not ((wp >= asc("0") and wp <= asc("9")) or (wp >= VK_NUMPAD0 and wp <= VK_NUMPAD9)) then chapterDigits = ""
    case WM_CHAR
        if wp >= asc("0") and wp <= asc("9") then
            dim tickNow as DWORD = GetTickCount()
            if culng(tickNow-chapterDigitTick) > 2000 or len(chapterDigits) >= 3 then chapterDigits = ""
            chapterDigitTick = tickNow
            chapterDigits &= chr(wp)
            dim chapterNumber as integer = numberValue(chapterDigits)
            if chapterNumber > 0 then
                dim chapterIndex as integer = SendMessageW(h,CB_FINDSTRINGEXACT,-1,cast(LPARAM,wide(str(chapterNumber))))
                if chapterIndex <> CB_ERR then
                    SendMessage(h,CB_SETCURSEL,chapterIndex,0)
                    fillVerses()
                    NotifyWinEvent(EVENT_OBJECT_SELECTION,h,OBJID_CLIENT,CHILDID_SELF)
                    NotifyWinEvent(EVENT_OBJECT_VALUECHANGE,h,OBJID_CLIENT,CHILDID_SELF)
                end if
            end if
            return 0
        end if
        chapterDigits = ""
    end select
    return CallWindowProcW(chapterOriginalProc,h,messageId,wp,lp)
end function

function windowProc(byval h as HWND, byval messageId as UINT, byval wp as WPARAM, byval lp as LPARAM) as LRESULT
    select case messageId
    case WM_COMMAND
        dim id as integer = loword(wp), eventId as integer = hiword(wp)
        select case id
        case 101
            if eventId = CBN_SELCHANGE then
                dim selected as integer = SendMessage(translationBox, CB_GETCURSEL,0,0)
                if loadBible(files(selected)) then
                    activeTranslation = selected
                else
                    SendMessage(translationBox,CB_SETCURSEL,activeTranslation,0)
                end if
            end if
        case 102 : if eventId = CBN_SELCHANGE then fillChapters()
        case 103 : if eventId = CBN_SELCHANGE then fillVerses()
        case 104 : if eventId = LBN_SELCHANGE then displayVerse()
        case 107 : goReference()
        case 108 : helpText()
        end select
        return 0
    case WM_SIZE
        if readingBox <> 0 then
            dim widthValue as integer = loword(lp), heightValue as integer = hiword(lp)
            MoveWindow(verseBox,16,190,widthValue-32,100,true)
            MoveWindow(readingBox,16,320,widthValue-32,heightValue-336,true)
        end if
        return 0
    case WM_GETMINMAXINFO
        dim limits as MINMAXINFO ptr = cast(MINMAXINFO ptr, lp)
        limits->ptMinTrackSize.x = 700 : limits->ptMinTrackSize.y = 540
        return 0
    case WM_CLOSE
        if passageWindow <> 0 then DestroyWindow(passageWindow)
        DestroyWindow(h) : return 0
    case WM_DESTROY : PostQuitMessage(0) : return 0
    end select
    return DefWindowProcW(h,messageId,wp,lp)
end function

function makeControl(byref className as const string, byref caption as const string, byval flags as DWORD, byval x as integer, byval y as integer, byval w as integer, byval h as integer, byval id as integer) as HWND
    dim classWide as wstring * 64 = *wide(className)
    dim extendedStyle as DWORD = 0
    if className = "EDIT" or className = "LISTBOX" then extendedStyle = WS_EX_CLIENTEDGE
    dim result as HWND = CreateWindowExW(extendedStyle,@classWide,wide(caption),WS_CHILD or WS_VISIBLE or flags,x,y,w,h,mainWindow,cast(HMENU,id),GetModuleHandle(0),0)
    SendMessage(result,WM_SETFONT,cast(WPARAM,fontHandle),true)
    return result
end function

dim moduleHandle as HINSTANCE = GetModuleHandle(0)
dim windowClassName as wstring * 64 = "BibelLeserWindow"
dim wc as WNDCLASSW
wc.lpfnWndProc = @windowProc
wc.hInstance = moduleHandle
wc.lpszClassName = @windowClassName
wc.hCursor = LoadCursor(0,IDC_ARROW)
wc.hbrBackground = cast(HBRUSH,COLOR_BTNFACE+1)
RegisterClassW(@wc)
dim passageClass as WNDCLASSW = wc
dim passageClassName as wstring * 64 = "BibelPassageWindow"
passageClass.lpfnWndProc = @passageWindowProc
passageClass.lpszClassName = @passageClassName
RegisterClassW(@passageClass)
mainWindow = CreateWindowExW(WS_EX_CONTROLPARENT,wc.lpszClassName,wstr("BibelLeser - Luther 1912"),WS_OVERLAPPEDWINDOW,CW_USEDEFAULT,CW_USEDEFAULT,920,700,0,0,moduleHandle,0)
fontHandle = CreateFontW(-20,0,0,0,FW_NORMAL,0,0,0,DEFAULT_CHARSET,0,0,0,0,wstr("Segoe UI"))
makeControl("STATIC","Bibelübersetzung (Strg+T)",0,16,12,350,24,201)
translationBox = makeControl("COMBOBOX","",WS_TABSTOP or CBS_DROPDOWNLIST or WS_VSCROLL,16,40,500,300,101)
makeControl("STATIC","Buch (Strg+B)",0,16,80,300,24,202)
bookBox = makeControl("COMBOBOX","",WS_TABSTOP or CBS_DROPDOWNLIST or WS_VSCROLL,16,108,300,350,102)
makeControl("STATIC","Kapitel (Strg+K)",0,340,80,200,24,203)
chapterBox = makeControl("COMBOBOX","",WS_TABSTOP or CBS_DROPDOWNLIST or WS_VSCROLL,340,108,150,300,103)
chapterOriginalProc = cast(WNDPROC,SetWindowLongPtrW(chapterBox,GWLP_WNDPROC,cast(LONG_PTR,@chapterInputProc)))
makeControl("STATIC","Verse: Pfeil auf/ab (Strg+J)",0,16,160,600,24,204)
verseBox = makeControl("LISTBOX","",WS_TABSTOP or LBS_NOTIFY or LBS_NOINTEGRALHEIGHT or WS_VSCROLL,16,190,860,100,104)
makeControl("STATIC","Lesetext (Strg+R)",0,16,292,600,24,205)
readingBox = makeControl("EDIT","",WS_TABSTOP or ES_MULTILINE or ES_READONLY or ES_AUTOVSCROLL or WS_VSCROLL,16,320,860,320,105)
makeControl("STATIC","Bibelstelle (Strg+L)",0,540,12,300,24,206)
referenceBox = makeControl("EDIT","",WS_TABSTOP or ES_AUTOHSCROLL,540,40,330,30,106)
SendMessage(referenceBox, EM_SETLIMITTEXT, 200, 0)
makeControl("BUTTON","Aufrufen",WS_TABSTOP or BS_PUSHBUTTON,540,100,150,36,107)
makeControl("BUTTON","Hilfe (F1)",WS_TABSTOP or BS_PUSHBUTTON,710,100,160,36,108)

dim executablePathBuffer as wstring * 32768
GetModuleFileNameW(0,@executablePathBuffer,32768)
basePath = narrow(@executablePathBuffer)
for i as integer = len(basePath) to 1 step -1
    if mid(basePath,i,1) = "\" then basePath = left(basePath,i) : exit for
next
dim found as WIN32_FIND_DATAW
dim defaultTranslation as integer = 0
dim searchHandle as HANDLE = FindFirstFileW(wide(basePath & "bibles\*.tsv"),@found)
if searchHandle <> INVALID_HANDLE_VALUE then
    do
        if (found.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) = 0 and fileCount < 256 then
            dim nameValue as string = narrow(@found.cFileName)
            files(fileCount) = basePath & "bibles\" & nameValue
            ' Never depend on directory/alphabetical order for the startup Bible.
            if lcase(nameValue) = "luther 1912.tsv" then defaultTranslation = fileCount
            addItem(translationBox,left(nameValue,len(nameValue)-4))
            fileCount += 1
        end if
    loop while FindNextFileW(searchHandle,@found)
    FindClose(searchHandle)
end if
if fileCount = 0 then
    problem("Keine Bibeldatei gefunden. Bitte den Ordner bibles neben die EXE-Datei kopieren.")
    end 1
end if
activeTranslation = defaultTranslation
SendMessage(translationBox,CB_SETCURSEL,defaultTranslation,0)
if not loadBible(files(defaultTranslation)) then end 1
if command(1) = "--self-test" then
    dim testFile as integer = freefile
    open basePath & "verification.txt" for output as #testFile
    dim failures as integer = 0
    if instr(lcase(files(defaultTranslation)),"luther 1912.tsv") = 0 or rows(0).book <> "1. Mose" then failures += 1
    if not verifyInterfaceLanguage(false) then failures += 1
    failures += verifyPassageReading("Romer")
    dim passageTextTest as string, passageHeadingTest as string, passageErrorTest as string
    dim passageFirstTest as integer, passageLastTest as integer
    if not buildPassage("1 Koenige 3",passageTextTest,passageHeadingTest,passageErrorTest,passageFirstTest,passageLastTest) then failures += 1
    if passageHeadingTest <> "1. Könige 3" then failures += 1
    if not buildPassage("Psalm 119",passageTextTest,passageHeadingTest,passageErrorTest,passageFirstTest,passageLastTest) then failures += 1
    if passageLastTest-passageFirstTest+1 <> 176 then failures += 1
    dim bookCount as integer = SendMessage(bookBox,CB_GETCOUNT,0,0)
    dim visited as integer = 0, chapterCount as integer = 0
    for bi as integer = 0 to bookCount-1
        SendMessage(bookBox,CB_SETCURSEL,bi,0)
        fillChapters()
        dim chapters as integer = SendMessage(chapterBox,CB_GETCOUNT,0,0)
        for ci as integer = 0 to chapters-1
            SendMessage(chapterBox,CB_SETCURSEL,ci,0)
            fillVerses()
            dim items as integer = SendMessage(verseBox,LB_GETCOUNT,0,0)
            if items <> lastRow-firstRow+1 or items < 1 then failures += 1
            visited += items : chapterCount += 1
            SendMessage(verseBox,LB_SETCURSEL,items-1,0)
            displayVerse()
            if instr(controlText(readingBox), rows(lastRow).body) = 0 then failures += 1
        next
    next
    dim references(0 to 3) as string = {"Johannes 3:16", "Johannes:3:16", "1 Mose 1:1", "Offenbarung 22:21"}
    for ti as integer = 0 to 3
        SetWindowTextW(referenceBox,wide(references(ti)))
        goReference()
        dim ri as integer = firstRow+SendMessage(verseBox,LB_GETCURSEL,0,0)
        if ti < 2 then
            if rows(ri).book <> "Johannes" or rows(ri).chapter <> 3 or rows(ri).verse <> 16 then failures += 1
        elseif ti = 2 then
            if rows(ri).book <> "1. Mose" or rows(ri).chapter <> 1 or rows(ri).verse <> 1 then failures += 1
        else
            if rows(ri).book <> "Offenbarung" or rows(ri).chapter <> 22 or rows(ri).verse <> 21 then failures += 1
        end if
    next
    SetWindowTextW(referenceBox,wide(""))
    dim completionMessage as MSG
    completionMessage.hwnd = referenceBox
    completionMessage.message = WM_CHAR
    completionMessage.wParam = asc("P")
    dispatchControlMessage(completionMessage)
    if controlText(referenceBox) <> "P" then failures += 1
    completionMessage.wParam = asc("s")
    dispatchControlMessage(completionMessage)
    if controlText(referenceBox) <> "Psalm" then failures += 1
    dim suffixStart as DWORD, suffixEnd as DWORD
    SendMessage(referenceBox,EM_GETSEL,cast(WPARAM,@suffixStart),cast(LPARAM,@suffixEnd))
    if suffixStart <> 2 or suffixEnd <> 5 then failures += 1
    completionMessage.wParam = asc(" ")
    dispatchControlMessage(completionMessage)
    if controlText(referenceBox) <> "Psalm " then failures += 1
    dim psalmReferences(0 to 2) as string = {"psalm 23","Ps 23","Psalm 23:2"}
    for i as integer = 0 to 2
        SetWindowTextW(referenceBox,wide(psalmReferences(i)))
        goReference()
        dim psalmRow as integer = firstRow+SendMessage(verseBox,LB_GETCURSEL,0,0)
        if rows(psalmRow).book <> "Psalm" or rows(psalmRow).chapter <> 23 or rows(psalmRow).verse <> iif(i = 2,2,1) then failures += 1
    next
    if referenceBook("Jo") <> "" or referenceBook("Joh") <> "Johannes" then failures += 1
    dim hebrewsReferences(0 to 4) as string = {"Heb","Heb 1:1","Hebräer 1 : 1","Heb 1 1","Heb:1:1"}
    for i as integer = 0 to ubound(hebrewsReferences)
        SetWindowTextW(referenceBox,wide(hebrewsReferences(i)))
        goReference()
        dim hebrewsRow as integer = firstRow+SendMessage(verseBox,LB_GETCURSEL,0,0)
        if rows(hebrewsRow).book <> "Hebräer" or rows(hebrewsRow).chapter <> 1 or rows(hebrewsRow).verse <> 1 then failures += 1
    next
    dim chapterReferences(0 to 2) as string = {"Heb 4","Hebräer 4","1 Mose 2"}
    for i as integer = 0 to ubound(chapterReferences)
        SetWindowTextW(referenceBox,wide(chapterReferences(i)))
        goReference()
        dim chapterRow as integer = firstRow+SendMessage(verseBox,LB_GETCURSEL,0,0)
        if rows(chapterRow).book <> iif(i = 2,"1. Mose","Hebräer") then failures += 1
        if rows(chapterRow).chapter <> iif(i = 2,2,4) or rows(chapterRow).verse <> 1 then failures += 1
    next
    SetWindowTextW(referenceBox,wide(""))
    dim typedReference as string = "heb4:12"
    for i as integer = 1 to len(typedReference)
        completionMessage.wParam = asc(typedReference,i)
        dispatchControlMessage(completionMessage)
    next
    if controlText(referenceBox) <> "Hebräer 4:12" then failures += 1
    goReference()
    dim hebrewsVerse as integer = firstRow+SendMessage(verseBox,LB_GETCURSEL,0,0)
    if rows(hebrewsVerse).book <> "Hebräer" or rows(hebrewsVerse).chapter <> 4 or rows(hebrewsVerse).verse <> 12 then failures += 1
    openPassageWindow(false)
    completionMessage.hwnd = passageSearch
    dim passageQueries(0 to 1) as string = {"heb3:2","heb 3:3-9"}
    dim passageHeadings(0 to 1) as string = {"Hebräer 3:2","Hebräer 3:3-9"}
    for i as integer = 0 to ubound(passageQueries)
        SetWindowTextW(passageSearch,wstr(""))
        for j as integer = 1 to len(passageQueries(i))
            completionMessage.wParam = asc(passageQueries(i),j)
            dispatchControlMessage(completionMessage)
        next
        if controlText(passageSearch) <> passageHeadings(i) then failures += 1
        readPassage()
        if instr(controlText(passageBody),passageHeadings(i) & chr(13,10)) <> 1 then failures += 1
        if i = 1 and instr(controlText(passageBody),chr(13,10) & "9. ") = 0 then failures += 1
    next
    DestroyWindow(passageWindow)
    if visited <> total then failures += 1
    ' Exercise full reference lookup, starting from a different book each time.
    dim plainReferences(0 to 10) as string = {"Matthaus 1:1","Matthaeus 1:1","Romer 1:1","Roemer 1:1","1 Konige 1:1","1 Koenige 1:1","Spruche 1:1","Sprueche 1:1","Hebraer 1:1","Hebraeer 1:1","ROEMER:8:28"}
    dim plainBooks(0 to 10) as string = {"Matthäus","Matthäus","Römer","Römer","1. Könige","1. Könige","Sprüche","Sprüche","Hebräer","Hebräer","Römer"}
    for plainIndex as integer = 0 to 10
        SendMessage(bookBox,CB_SETCURSEL,0,0)
        fillChapters()
        SetWindowTextW(referenceBox,wide(plainReferences(plainIndex)))
        goReference()
        dim matchedRow as integer = firstRow+SendMessage(verseBox,LB_GETCURSEL,0,0)
        if rows(matchedRow).book <> plainBooks(plainIndex) then failures += 1
        if plainIndex = 10 then
            if rows(matchedRow).chapter <> 8 or rows(matchedRow).verse <> 28 then failures += 1
        else
            if rows(matchedRow).chapter <> 1 or rows(matchedRow).verse <> 1 then failures += 1
        end if
    next
    if normalized("Straße") <> normalized("STRASSE") then
        print "Sharp-s mismatch: ";normalized("Straße");" / ";normalized("STRASSE")
        failures += 1
    end if
    ' Exercise the same message dispatcher as the real keyboard loop.
    ' Direct LB_SETCURSEL tests alone cannot detect double-dispatched keys.
    SendMessage(bookBox,CB_SETCURSEL,0,0)
    fillChapters()
    dim keyboardMessage as MSG
    keyboardMessage.hwnd = verseBox
    keyboardMessage.message = WM_KEYDOWN
    keyboardMessage.lParam = 1
    dim keys(0 to 6) as integer = {VK_DOWN,VK_DOWN,VK_UP,VK_HOME,VK_UP,VK_END,VK_DOWN}
    dim expected(0 to 6) as integer = {1,2,1,0,0,lastRow-firstRow,lastRow-firstRow}
    for keyIndex as integer = 0 to 6
        keyboardMessage.wParam = keys(keyIndex)
        dispatchControlMessage(keyboardMessage)
        if SendMessage(verseBox,LB_GETCURSEL,0,0) <> expected(keyIndex) then failures += 1
    next
    SetWindowTextW(referenceBox,wstr(""))
    keyboardMessage.hwnd = referenceBox
    keyboardMessage.message = WM_CHAR
    keyboardMessage.wParam = asc("x")
    dispatchControlMessage(keyboardMessage)
    if controlText(referenceBox) <> "x" then failures += 1
    ' Numeric chapter entry uses the real combo-box subclass.
    chapterDigits = ""
    SendMessageW(chapterBox,WM_CHAR,asc("2"),1)
    if valint(itemText(chapterBox)) <> 2 or rows(firstRow).chapter <> 2 then failures += 1
    SendMessageW(chapterBox,WM_CHAR,asc("3"),1)
    if valint(itemText(chapterBox)) <> 23 or rows(firstRow).chapter <> 23 then failures += 1
    chapterDigitTick = GetTickCount()-3000
    SendMessageW(chapterBox,WM_CHAR,asc("4"),1)
    if valint(itemText(chapterBox)) <> 4 then failures += 1
    chapterDigits = ""
    SendMessageW(chapterBox,WM_CHAR,asc("9"),1)
    SendMessageW(chapterBox,WM_CHAR,asc("9"),1)
    if valint(itemText(chapterBox)) <> 9 then failures += 1
    chapterDigits = ""
    SendMessageW(chapterBox,WM_CHAR,asc("0"),1)
    if valint(itemText(chapterBox)) <> 9 then failures += 1
    SetWindowTextW(referenceBox,wide("Psalm 1:1"))
    goReference()
    chapterDigits = ""
    SendMessageW(chapterBox,WM_CHAR,asc("1"),1)
    SendMessageW(chapterBox,WM_CHAR,asc("1"),1)
    SendMessageW(chapterBox,WM_CHAR,asc("9"),1)
    if valint(itemText(chapterBox)) <> 119 or rows(firstRow).chapter <> 119 then failures += 1
    ' Physical-key path, including key-up events and any queued characters.
    ' This is different from sending WM_CHAR straight to the subclass.
    chapterDigits = ""
    keyboardMessage.hwnd = chapterBox
    dim physicalKeys(0 to 2) as integer = {asc("2"),asc("3"),VK_NUMPAD4}
    dim physicalExpected(0 to 2) as integer = {2,23,4}
    for physicalIndex as integer = 0 to 2
        if physicalIndex = 2 then chapterDigits = ""
        keyboardMessage.message = WM_KEYDOWN
        keyboardMessage.wParam = physicalKeys(physicalIndex)
        keyboardMessage.lParam = 1
        dispatchControlMessage(keyboardMessage)
        keyboardMessage.message = WM_KEYUP
        keyboardMessage.lParam = &hC0000001
        dispatchControlMessage(keyboardMessage)
        dim queuedCharacter as MSG
        while PeekMessageW(@queuedCharacter,chapterBox,WM_CHAR,WM_CHAR,PM_REMOVE) <> 0
            dispatchControlMessage(queuedCharacter)
        wend
        if valint(itemText(chapterBox)) <> physicalExpected(physicalIndex) or rows(firstRow).chapter <> physicalExpected(physicalIndex) then failures += 1
    next
    if numberValue("3x") <> 0 or numberValue("-1") <> 0 or numberValue("16") <> 16 then failures += 1
    ' Check Afrikaans captions independently, then check the actual GAB below.
    afrikaansInterface = true
    englishInterface = false
    applyInterfaceLanguage()
    if controlText(GetDlgItem(mainWindow,201)) <> "Bybelvertaling (Ctrl+T)" then failures += 1
    if controlText(GetDlgItem(mainWindow,202)) <> "Boek (Ctrl+B)" then failures += 1
    if controlText(GetDlgItem(mainWindow,203)) <> "Hoofstuk (Ctrl+K)" then failures += 1
    if controlText(GetDlgItem(mainWindow,204)) <> "Verse: Op/Af-pyle (Ctrl+J)" then failures += 1
    if controlText(GetDlgItem(mainWindow,205)) <> "Leesteks (Ctrl+R)" then failures += 1
    if controlText(GetDlgItem(mainWindow,206)) <> "Bybelverwysing (Ctrl+L)" then failures += 1
    if controlText(GetDlgItem(mainWindow,107)) <> "Gaan na teks" then failures += 1
    if controlText(GetDlgItem(mainWindow,108)) <> "Hulp (F1)" then failures += 1
    if instr(helpContents(),"Sleutelbord:") <> 1 or instr(helpContents(),"Johannes 3:16") = 0 then failures += 1
    afrikaansInterface = false
    applyInterfaceLanguage()
    dim englishVerses as integer = 0, englishBooks as integer = 0
    for translationIndex as integer = 0 to fileCount-1
        if instr(files(translationIndex),"English - Bible in Basic English") > 0 then
            SendMessage(translationBox,CB_SETCURSEL,translationIndex,0)
            SendMessage(mainWindow,WM_COMMAND,makelong(101,CBN_SELCHANGE),cast(LPARAM,translationBox))
            englishVerses = total
            englishBooks = SendMessage(bookBox,CB_GETCOUNT,0,0)
            if not verifyInterfaceLanguage(true) then failures += 1
            failures += verifyPassageReading("Romans")
            if englishBooks <> 66 or rows(0).book <> "Genesis" or rows(0).body <> "At the first God made the heaven and the earth." then failures += 1
            SetWindowTextW(referenceBox,wide("John 3:16"))
            goReference()
            if instr(controlText(readingBox),"For God had such love for the world") = 0 then failures += 1
            keyboardMessage.hwnd = verseBox
            keyboardMessage.message = WM_KEYDOWN
            keyboardMessage.wParam = VK_DOWN
            keyboardMessage.lParam = 1
            dispatchControlMessage(keyboardMessage)
            if rows(firstRow+SendMessage(verseBox,LB_GETCURSEL,0,0)).verse <> 17 then failures += 1
            SendMessage(translationBox,CB_SETCURSEL,defaultTranslation,0)
            SendMessage(mainWindow,WM_COMMAND,makelong(101,CBN_SELCHANGE),cast(LPARAM,translationBox))
            if rows(0).book <> "1. Mose" or activeTranslation <> defaultTranslation then failures += 1
            if not verifyInterfaceLanguage(false) then failures += 1
        end if
    next
    dim afrikaansBooks as integer = 0, afrikaansVerses as integer = 0
    for translationIndex as integer = 0 to fileCount-1
        if instr(files(translationIndex),"Getroue Afrikaanse Bybel") > 0 then
            SendMessage(translationBox,CB_SETCURSEL,translationIndex,0)
            SendMessage(mainWindow,WM_COMMAND,makelong(101,CBN_SELCHANGE),cast(LPARAM,translationBox))
            afrikaansBooks = SendMessage(bookBox,CB_GETCOUNT,0,0)
            afrikaansVerses = total
            if afrikaansBooks <> 66 or afrikaansVerses <> 31102 then failures += 1
            if afrikaansInterface = false or englishInterface <> false then failures += 1
            if controlText(GetDlgItem(mainWindow,203)) <> "Hoofstuk (Ctrl+K)" or instr(controlText(mainWindow),"Bybelleser - ") <> 1 then failures += 1
            failures += verifyPassageReading("Romeine")
            SetWindowTextW(referenceBox,wide("Genesis 1:1"))
            goReference()
            if rows(firstRow).book <> "Génesis" or rows(firstRow).chapter <> 1 then failures += 1
            if instr(controlText(readingBox),"In die begin het God die hemel en die aarde geskape.") = 0 then failures += 1
            chapterDigits = ""
            keyboardMessage.hwnd = chapterBox
            keyboardMessage.message = WM_KEYDOWN
            keyboardMessage.wParam = asc("2")
            dispatchControlMessage(keyboardMessage)
            keyboardMessage.wParam = asc("3")
            dispatchControlMessage(keyboardMessage)
            if rows(firstRow).chapter <> 23 then failures += 1
            SetWindowTextW(referenceBox,wide("Johannes 3:16"))
            goReference()
            if instr(controlText(readingBox),"Want so lief het God die wêreld gehad") = 0 then failures += 1
            keyboardMessage.hwnd = verseBox
            keyboardMessage.message = WM_KEYDOWN
            keyboardMessage.wParam = VK_DOWN
            dispatchControlMessage(keyboardMessage)
            if rows(firstRow+SendMessage(verseBox,LB_GETCURSEL,0,0)).verse <> 17 then failures += 1
            SetWindowTextW(referenceBox,wide("Psalm 119:176"))
            goReference()
            if rows(firstRow).chapter <> 119 or rows(firstRow+SendMessage(verseBox,LB_GETCURSEL,0,0)).verse <> 176 then failures += 1
            SetWindowTextW(referenceBox,wide("Openbaring 22:21"))
            goReference()
            if instr(controlText(readingBox),"Die genade van onse Here Jesus Christus is met julle almal. Amen.") = 0 then failures += 1
            if instr(helpContents(),"GAB (konsep)") = 0 then failures += 1
            SendMessage(translationBox,CB_SETCURSEL,defaultTranslation,0)
            SendMessage(mainWindow,WM_COMMAND,makelong(101,CBN_SELCHANGE),cast(LPARAM,translationBox))
            if afrikaansInterface or not verifyInterfaceLanguage(false) then failures += 1
        end if
    next
    print #testFile, "Books: ";bookCount
    print #testFile, "Chapters: ";chapterCount
    print #testFile, "Verses traversed: ";visited
    print #testFile, "Reference lookups checked: 4"
    print #testFile, "Failures: ";failures
    print #testFile, "This checks data and native controls, not spoken NVDA output."
    close #testFile
    print "Books: ";bookCount; "; chapters: ";chapterCount; "; verses: ";visited
    print "Reference lookups: 4; failures: ";failures
    print "German plain-letter references: 11; sharp-s/ss equivalence checked"
    print "Keyboard dispatch checks: 7 navigation keys and 1 text character"
    print "Chapter typing checks: 2, 23, timeout, invalid 99/0, Psalm 119"
    print "Chapter key-down/up checks: 2, 23 and numeric keypad 4"
    print "German startup index: ";defaultTranslation; "; English books: ";englishBooks; "; English verses: ";englishVerses
    print "Interface checks: German startup, all English labels/help/title/verse prefix, German restore"
    print "GAB: ";afrikaansBooks; " books, ";afrikaansVerses; " verses; Afrikaans interface, references, chapter typing and navigation checked"
    print "Continuous reading: full chapter, verse range, invalid input, long Unicode control text, all 3 languages, original selection preserved"
    DestroyWindow(mainWindow)
    DeleteObject(fontHandle)
    end failures
end if
ShowWindow(mainWindow,SW_SHOW)
UpdateWindow(mainWindow)
SetFocus(bookBox)
dim msg as MSG
while GetMessageW(@msg,0,0,0) > 0
    dim handled as boolean = false
    if msg.message = WM_KEYDOWN or msg.message = WM_SYSKEYDOWN then
        dim ctrl as boolean = (GetKeyState(VK_CONTROL) and &h8000) <> 0
        dim altDown as integer = (GetKeyState(VK_MENU) and &h8000) <> 0
        if ctrl then
            handled = true
            select case msg.wParam
            case asc("B") : SetFocus(bookBox)
            case asc("K") : chapterDigits = "" : SetFocus(chapterBox)
            case asc("J") : SetFocus(verseBox)
            case asc("L") : SetFocus(referenceBox) : SendMessage(referenceBox,EM_SETSEL,0,-1)
            case asc("M") : openPassageWindow()
            case asc("T") : SetFocus(translationBox)
            case asc("R") : SetFocus(readingBox)
            case asc("A")
                if GetFocus() = readingBox or GetFocus() = referenceBox or GetFocus() = passageSearch or GetFocus() = passageBody then
                    SendMessage(GetFocus(),EM_SETSEL,0,-1)
                else
                    handled = false
                end if
            case else : handled = false
            end select
        elseif msg.wParam = VK_F1 then
            helpText() : handled = true
        elseif (msg.wParam = VK_RETURN) and (GetFocus() = passageSearch) and (passageWindow <> 0) then
            readPassage() : handled = true
        elseif (msg.wParam = VK_ESCAPE) and (passageWindow <> 0) then
            if msg.hwnd = passageWindow or IsChild(passageWindow,msg.hwnd) <> 0 then
                DestroyWindow(passageWindow) : handled = true
            end if
        elseif (msg.wParam = VK_RETURN) and (GetFocus() = referenceBox) then
            goReference() : handled = true
        elseif (altDown <> false) and ((msg.wParam = VK_UP) or (msg.wParam = VK_DOWN)) and (GetFocus() = readingBox) then
            dim selected as integer = SendMessage(verseBox,LB_GETCURSEL,0,0)
            if msg.wParam = VK_UP then selected -= 1 else selected += 1
            if selected >= 0 and selected <= lastRow-firstRow then
                SendMessage(verseBox,LB_SETCURSEL,selected,0)
                displayVerse()
                SetFocus(verseBox)
            end if
            handled = true
        end if
    end if
    if not handled then
        dispatchControlMessage(msg)
    end if
wend
DeleteObject(fontHandle)
