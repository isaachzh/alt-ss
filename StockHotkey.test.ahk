; Run: AutoHotkey64.exe /ErrorStdOut StockHotkey.test.ahk test <folder for pngs>
; Checks the lookup, links and keys, and draws each card state to a PNG. Never grabs the hotkey or opens a page.
#Include StockHotkey.ahk
out := "", bad := 0
Check(name, got, want) {
    global out, bad
    if (got !== want)
        bad++, out .= "FAIL " name ": got [" got "] want [" want "]`n"
}
for a in [["FTNT","FTNT"], ["Fortinet","FTNT"], ["Palo Alto Networks, Inc.","PANW"], ["$NET","NET"], ["NASDAQ:ZS","ZS"],
          ["SailPoint","SAIL"], ["brk.b","BRK.B"], [" ftnt`r`n","FTNT"], ["Some Unknown Company Name",""]]
    Check(a[1], Resolve(a[1]).ticker, a[2])
Check("empty", Resolve("  "), 0)
Check("SA url", Url("SA", Resolve("Fortinet")), "https://stockanalysis.com/stocks/ftnt/")
Check("TV url", Url("TV", Resolve("Fortinet")), "https://www.tradingview.com/chart/?symbol=FTNT")
Check("search url", Url("SA", Resolve("Ünknown & Sons `"x")), "https://www.google.com/search?q=%C3%9Cnknown%20%26%20Sons%20%22x+stock+site%3Astockanalysis.com")

DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", png := Buffer(16))
Shot(file, c, bg) {
    Layout(c)
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", c.w, "Int", c.h, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &b := 0)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", b, "Ptr*", &g := 0)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", g, "UInt", bg), DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    Render(c, b)
    Check("save " file, DllCall("gdiplus\GdipSaveImageToFile", "Ptr", b, "WStr", A_Args[2] "\" file, "Ptr", png, "Ptr", 0), 0)
}
typed := NewCard("", 0), typed.typed := "fort"
hot := NewCard("FTNT", 0), hot.hover := "SA"
Shot("short_dark.png", NewCard("FTNT", 0), 0xFF282828), Shot("short_white.png", NewCard("FTNT", 0), 0xFFFFFFFF)
Shot("long.png", NewCard("Advanced Micro Devices Semiconductor Holdings International", 0), 0xFF282828)
Shot("empty.png", NewCard("", 0), 0xFF282828), Shot("typed.png", typed, 0xFF282828), Shot("hover.png", hot, 0xFF282828)

; Live card, keys posted to this test's own window. Run() is replaced, so no page opens.
ran := ""
Run(target) {
    global ran := target
}
Keys(vks*) {
    for vk in vks {
        PostMessage(0x100, vk, 0, , Card.hwnd)
        Sleep(60)
    }
}
OnMessage(0x100, OnKeyDown), OnMessage(0x102, OnChar), OnMessage(0x006, OnActivate)
Open(title := "", r := 0) {
    global ran := ""
    ShowCard(title, r)
    Sleep(250)
    Check("card has focus", WinActive("ahk_id " Card.hwnd) ? 1 : 0, 1)
}
Open(), Keys(0x46, 0x54, 0x4E, 0x58, 0x08, 0x54), Check("typed", StrLower(Card.typed), "ftnt")
Keys(0x32), Check("2 does nothing", Card ? 1 : 0, 1)
Keys(0x0D), Check("Enter = SA", InStr(ran, "https://stockanalysis.com/stocks/ftnt/") ? 1 : 0, 1), Check("closed after Enter", Card, 0)
Open(), Keys(0x46, 0x54, 0x4E, 0x54, 0x31), Check("1 = TV", InStr(ran, "tradingview.com/chart/?symbol=FTNT") ? 1 : 0, 1)
Check("opens stock URL", InStr(ran, "https://") ? 1 : 0, 1)
Open("FTNT", Resolve("FTNT")), Keys(0x31), Check("highlighted 1 = TV", InStr(ran, "tradingview.com") ? 1 : 0, 1)
Open("FTNT", Resolve("FTNT")), Keys(0x0D), Check("highlighted Enter = SA", InStr(ran, "stockanalysis.com") ? 1 : 0, 1)
savedBrowser := Browser
Browser := ""
Open("FTNT", Resolve("FTNT")), Keys(0x0D)
Check("default link handler", ran, "https://stockanalysis.com/stocks/ftnt/")
Browser := A_AhkPath
Open("FTNT", Resolve("FTNT")), Keys(0x31)
Check("custom executable and URL are quoted", ran, '"' A_AhkPath '" "https://www.tradingview.com/chart/?symbol=FTNT"')
Browser := A_ScriptDir "\nonexistent-browser.exe"
Open("FTNT", Resolve("FTNT")), Keys(0x0D)
Check("missing custom executable falls back", ran, "https://stockanalysis.com/stocks/ftnt/")
Browser := savedBrowser
Open(), Keys(0x0D), Check("Enter on empty keeps card", Card ? 1 : 0, 1), Check("Enter on empty opens nothing", ran, "")
Toggle(), Check("hotkey again closes", Card, 0)
Open("FTNT", Resolve("FTNT")), Keys(0x1B), Check("Esc closes", Card, 0), Check("Esc opens nothing", ran, "")
Open("FTNT", Resolve("FTNT")), Card.hover := "SA", CloseCard(), Sleep(300)      ; the old crash: close while hovering a button
Check("no script errors", FileExist(A_ScriptDir "\StockHotkey.log"), "")

FileAppend(bad ? out : "ALL PASS`n", "*")
ExitApp(bad)
