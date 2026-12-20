; StockHotkey.ahk  (AutoHotkey v2)
; Highlight a ticker or company name, press Alt+Shift+S. Nothing highlighted = type one.
; Enter = StockAnalysis, 1 = TradingView, or click SA / TV.
; Esc, a click elsewhere, or Alt+Shift+S again closes it. Right-click the tray icon to exit.
#Requires AutoHotkey v2.0
#SingleInstance Force
#MaxThreadsPerHotkey 1

; ---- Settings ----------------------------------------------------------------
Browser := EnvGet("STOCK_HOTKEY_BROWSER")  ; optional full path to a browser executable
Names := Map(   ; 'name in lowercase', 'TICKER'
    "fortinet","FTNT", "crowdstrike","CRWD", "crowd strike","CRWD", "zscaler","ZS", "okta","OKTA",
    "cloudflare","NET", "cisco","CSCO", "palo alto","PANW", "palo alto networks","PANW",
    "sailpoint","SAIL", "sail point","SAIL", "rubrik","RBRK", "qualys","QLYS", "tenable","TENB",
    "sentinelone","S", "sentinel one","S", "netskope","NTSK", "check point","CHKP", "checkpoint","CHKP",
    "rapid7","RPD", "varonis","VRNS", "akamai","AKAM", "gen digital","GEN", "f5","FFIV",
    "datadog","DDOG", "broadcom","AVGO", "microsoft","MSFT", "apple","AAPL", "nvidia","NVDA",
    "amazon","AMZN", "alphabet","GOOGL", "google","GOOGL", "meta","META", "tesla","TSLA",
    "netflix","NFLX", "amd","AMD", "palantir","PLTR", "snowflake","SNOW", "oracle","ORCL",
    "salesforce","CRM", "servicenow","NOW")
; ------------------------------------------------------------------------------

Card := 0               ; the open card, or 0
InitGdip()
; Any script error goes to a log file instead of a popup that blocks you
OnError(LogError)

if !A_Args.Length {     ; the test script passes an argument so it never grabs the hotkey
    A_IconTip := "Stock Hotkey (Alt+Shift+S)"
    OnMessage(0x100, OnKeyDown), OnMessage(0x102, OnChar), OnMessage(0x202, OnClick)
    OnMessage(0x006, OnActivate), OnMessage(0x020, OnSetCursor)
    Hotkey("!+s", (*) => Toggle())
}

LogError(e, mode) {
    try FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "  " e.Message "  line " e.Line "`n", A_ScriptDir "\StockHotkey.log")
    return 1
}

Toggle() {
    if Card
        return CloseCard()
    text := GrabSelection()
    if (text = "")
        return ShowCard("", 0)
    if r := Resolve(text)
        ShowCard(r.ticker != "" ? r.ticker : r.query, r)
}

GrabSelection() {
    KeyWait("s", "T1.5"), KeyWait("Alt", "T1.5"), KeyWait("Shift", "T1.5")
    old := ClipboardAll()
    seq := DllCall("GetClipboardSequenceNumber", "UInt")
    ; In a terminal Ctrl+C with nothing selected kills the running program, so copy with Ctrl+Insert there
    Send(WinActive("ahk_class CASCADIA_HOSTING_WINDOW_CLASS") || WinActive("ahk_class ConsoleWindowClass") ? "^{Insert}" : "^c")
    start := A_TickCount
    while (DllCall("GetClipboardSequenceNumber", "UInt") = seq) {
        if (A_TickCount - start > 200)      ; ponytail: 200 ms cap, raise it if a slow app gets missed
            return ""
        Sleep(5)
    }
    text := ""
    try text := A_Clipboard
    try A_Clipboard := old                  ; put back what you had copied
    return Trim(text, " `t`r`n")
}

Resolve(text) {
    t := Trim(RegExReplace(text, "\s+", " "), " .,;:()[]`"'")
    if (t = "" || StrLen(t) > 60)
        return 0
    if RegExMatch(t, "^[A-Za-z]+:([A-Za-z.\-]+)$", &m)      ; NASDAQ:CRWD
        t := m[1]
    t := LTrim(t, "$")
    key := Trim(RegExReplace(StrLower(t), "[^a-z0-9 &\-]"))
    short := Trim(RegExReplace(RegExReplace(key, "\b(inc|corp|corporation|holdings|ltd|plc|company|co|group|the)\b"), "\s+", " "))
    for k in [key, short]
        if Names.Has(k)
            return {ticker: Names[k], query: t}
    if RegExMatch(t, "^[A-Za-z]{1,5}([.\-][A-Za-z]{1,2})?$")
        return {ticker: StrUpper(t), query: t}
    return {ticker: "", query: t}                            ; unknown name -> web search
}

Url(choice, r) {
    if (r.ticker != "")
        return choice = "TV" ? "https://www.tradingview.com/chart/?symbol=" Enc(r.ticker)
                             : "https://stockanalysis.com/stocks/" StrLower(r.ticker) "/"
    return "https://www.google.com/search?q=" Enc(r.query) "+stock+site%3A" (choice = "TV" ? "tradingview.com%2Fsymbols" : "stockanalysis.com")
}

Enc(s) {
    buf := Buffer(StrPut(s, "UTF-8")), out := ""
    StrPut(s, buf, "UTF-8")
    loop buf.Size - 1 {
        b := NumGet(buf, A_Index - 1, "UChar")
        out .= RegExMatch(Chr(b), "^[A-Za-z0-9_.~\-]$") ? Chr(b) : Format("%{:02X}", b)
    }
    return out
}

Choose(choice) {
    c := Card
    r := c.editable ? Resolve(c.typed) : c.r
    if !r                                    ; nothing typed yet
        return
    CloseCard()
    link := Url(choice, r)
    Run((Browser != "" && FileExist(Browser)) ? '"' Browser '" "' link '"' : link)
}

; ---- Card --------------------------------------------------------------------
NewCard(title, r) {
    c := {title: title, r: r, editable: title = "", typed: "", tw: -1, caret: -1, hover: "", hwnd: 0,
          born: A_TickCount, lastInput: A_TickCount, lastChar: 0, x: 0, y: 0}
    CoordMode("Mouse", "Screen")
    MouseGetPos(&mx, &my)
    c.ax := mx + D(14), c.ay := my + D(14)
    c.wa := [0, 0, A_ScreenWidth, A_ScreenHeight]
    loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &rt, &b)
        if (mx >= l && mx < rt && my >= t && my < b) {
            MonitorGetWorkArea(A_Index, &l, &t, &rt, &b)
            c.wa := [l, t, rt, b]
        }
    }
    return c
}

ShowCard(title, r) {
    global Card
    c := NewCard(title, r)
    c.gui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x80000")   ; layered = smooth pill ends + soft shadow
    c.hwnd := c.gui.Hwnd
    Card := c
    Paint(c)
    c.gui.Show("x" c.x " y" c.y " w" c.w " h" c.h)
    WinActivate(c.hwnd)
    SetTimer(Tick, 15)
}

CloseCard() {
    global Card
    if !Card
        return
    c := Card
    Card := 0                                ; first, so nothing can draw a card that is going away
    SetTimer(Tick, 0)
    c.gui.Destroy()
}

Tick() {
    c := Card
    if !c
        return
    CoordMode("Mouse", "Screen")
    MouseGetPos(&mx, &my)
    px := mx - c.x, py := my - c.y
    if (A_TickCount - c.born > 150) {
        down := GetKeyState("LButton", "P") || GetKeyState("RButton", "P") || GetKeyState("MButton", "P")
        if (down && !Inside(c.pill, px, py)) || (A_TickCount - c.lastInput > 15000)
            return CloseCard()
    }
    h := Hit(c, px, py), target := TargetTw(c)
    moving := Abs(target - c.tw) > 0.4
    c.tw := moving ? c.tw + (target - c.tw) * 0.3 : target
    if (h != c.hover || moving || c.editable || A_TickCount - c.born < 160) {
        c.hover := h
        Paint(c)
    }
}

Display(c) => c.editable ? StrUpper(c.typed) : c.title
TargetTw(c) => Max(D(56), Min(D(340), TextW(Display(c) = "" ? "Ticker" : Display(c)) + D(4)))
Inside(r, x, y) => x >= r[1] && x < r[1] + r[3] && y >= r[2] && y < r[2] + r[4]
Hit(c, x, y) => Inside(c.sa, x, y) ? "SA" : Inside(c.tv, x, y) ? "TV" : ""
D(v) => Round(v * A_ScreenDPI / 96)
Ease(x) => 1 - (1 - Max(0, Min(1, x))) ** 3

OnKeyDown(vk, lp, msg, hwnd) {
    if !Card || hwnd != Card.hwnd
        return
    Card.lastInput := A_TickCount
    switch vk {
        case 0x0D: Choose("SA")              ; Enter
        case 0x31, 0x61: Choose("TV")        ; 1
        case 0x1B: CloseCard()               ; Esc
        default: return
    }
    return 0
}

OnChar(ch, lp, msg, hwnd) {
    c := Card
    if !c || hwnd != c.hwnd
        return
    if c.editable {
        if (ch = 8)
            c.typed := SubStr(c.typed, 1, -1), c.lastChar := 0
        else if RegExMatch(Chr(ch), "^[A-Za-z.\- &]$") && StrLen(c.typed) < 24
            c.typed .= Chr(ch), c.lastChar := A_TickCount
    }
    return 0
}

OnClick(wp, lp, msg, hwnd) {
    if Card && hwnd = Card.hwnd && (h := Hit(Card, lp & 0xFFFF, (lp >> 16) & 0xFFFF)) != ""
        Choose(h)
}

OnActivate(wp, lp, msg, hwnd) {
    if Card && hwnd = Card.hwnd && !(wp & 0xFFFF)
        SetTimer(CloseCard, -1)              ; lost focus
}

OnSetCursor(wp, lp, msg, hwnd) {
    if Card && hwnd = Card.hwnd && Card.hover != "" {
        DllCall("SetCursor", "Ptr", DllCall("LoadCursor", "Ptr", 0, "Ptr", 32649, "Ptr"))   ; hand
        return 1
    }
}

; ---- Drawing (GDI+) ----------------------------------------------------------
Layout(c) {
    if (c.tw < 0)
        c.tw := TargetTw(c)
    M := D(18), H := D(46), bw := D(46), bh := D(34)
    cw := D(18) + Round(c.tw) + D(12) + bw + D(6) + bw + D(6)
    c.pill := [M, M, cw, H]
    c.tv := [M + cw - D(6) - bw, M + (H - bh) // 2, bw, bh]
    c.sa := [c.tv[1] - D(6) - bw, c.tv[2], bw, bh]
    c.w := cw + 2 * M, c.h := H + 2 * M
    c.x := Max(c.wa[1], Min(c.ax - M, c.wa[3] - c.w))
    c.y := Max(c.wa[2], Min(c.ay - M, c.wa[4] - c.h))
}

Paint(c) {
    Layout(c)
    bi := Buffer(40, 0)
    NumPut("UInt", 40, "Int", c.w, "Int", -c.h, "UShort", 1, "UShort", 32, bi)
    dc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    dib := DllCall("CreateDIBSection", "Ptr", dc, "Ptr", bi, "UInt", 0, "Ptr*", &bits := 0, "Ptr", 0, "UInt", 0, "Ptr")
    old := DllCall("SelectObject", "Ptr", dc, "Ptr", dib, "Ptr")
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", c.w, "Int", c.h, "Int", c.w * 4, "Int", 0xE200B, "Ptr", bits, "Ptr*", &bmp := 0)
    Render(c, bmp)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    if c.hwnd {
        pos := Buffer(8), size := Buffer(8), src := Buffer(8, 0)
        NumPut("Int", c.x, "Int", c.y, pos), NumPut("Int", c.w, "Int", c.h, size)
        blend := Round(255 * Ease((A_TickCount - c.born + 30) / 120)) << 16 | 1 << 24     ; quick fade-in
        DllCall("UpdateLayeredWindow", "Ptr", c.hwnd, "Ptr", 0, "Ptr", pos, "Ptr", size, "Ptr", dc, "Ptr", src, "UInt", 0, "UInt*", blend, "UInt", 2)
    }
    DllCall("SelectObject", "Ptr", dc, "Ptr", old), DllCall("DeleteObject", "Ptr", dib), DllCall("DeleteDC", "Ptr", dc)
}

Render(c, bmp) {
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &g := 0)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", g, "Int", 4)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", g, "Int", 4)
    p := c.pill
    M := p[2]
    loop M {                                 ; soft shadow: stacked pills, strongest near the card
        i := M - A_Index + 1
        FillPill(g, [p[1] - i * 0.7, p[2] - i * 0.5 + D(4), p[3] + i * 1.4, p[4] + i * 1.1], Round(14 * (1 - i / (M + 1))) << 24)
    }
    FillPill(g, p, 0xFFFFFFFF, 0xFFF3F3F6)
    StrokePill(g, p, 0x30000000)

    s := Display(c), tx := p[1] + D(18), ty := p[2] + (p[4] - Gd.lineH) / 2, tr := c.sa[1] - D(12) - tx
    if !c.editable
        Text(g, s, Gd.ticker, 0xFF0B0B0C, tx, ty, tr + D(2), Gd.lineH + 2, Gd.fmtTrim)
    else if (s = "")
        Text(g, "Ticker", Gd.ticker, 0xFFA1A1AA, tx + D(5), ty, 2000, 200, Gd.fmt)
    else {                                   ; newest letter fades and rises in
        k := Ease((A_TickCount - c.lastChar) / 160)
        head := SubStr(s, 1, -1)
        Text(g, head, Gd.ticker, 0xFF0B0B0C, tx, ty, 2000, 200, Gd.fmt)
        Text(g, SubStr(s, -1), Gd.ticker, Round(255 * k) << 24 | 0x0B0B0C, tx + TextW(head), ty + (1 - k) * D(5), 2000, 200, Gd.fmt)
    }
    if c.editable {                          ; caret glides, stays solid while typing, then breathes
        to := tx + TextW(s) + (s = "" ? 0 : D(2))
        c.caret := c.caret < 0 ? to : c.caret + (to - c.caret) * 0.45
        idle := A_TickCount - c.lastInput
        a := idle < 500 ? 1 : 0.5 + 0.5 * Cos((idle - 500) / 1060 * 6.2831853)
        Fill(g, c.caret, p[2] + D(14), D(2), p[4] - 2 * D(14), Round(235 * a) << 24 | 0x0B0B0C)
    }

    dim := c.editable && Trim(c.typed) = ""
    FillPill(g, c.sa, c.hover = "SA" ? 0xFFFFFFFF : 0xFFFAFAFA, c.hover = "SA" ? 0xFFEBEBEE : 0xFFDCDCE1)   ; SA: white
    StrokePill(g, c.sa, c.hover = "SA" ? 0x60000000 : 0x30000000)
    Text(g, "SA", Gd.btn, dim ? 0x700A0A0C : 0xFF0A0A0C, c.sa[1], c.sa[2], c.sa[3], c.sa[4], Gd.fmtMid)
    al := dim ? 0x80000000 : 0xFF000000
    FillPill(g, c.tv, al | (c.hover = "TV" ? 0x47474C : 0x2C2C30), al | (c.hover = "TV" ? 0x2A2A2E : 0x121214))   ; TV: black
    Text(g, "TV", Gd.btn, 0xFFFAFAFA, c.tv[1], c.tv[2], c.tv[3], c.tv[4], Gd.fmtMid)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
}

PillPath(x, y, w, h) {
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path := 0)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x, "Float", y, "Float", h, "Float", h, "Float", 90, "Float", 180)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x + w - h, "Float", y, "Float", h, "Float", h, "Float", 270, "Float", 180)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", path)
    return path
}

FillPill(g, r, top, bottom := top) {
    path := PillPath(r*)
    if (top = bottom)
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", top, "Ptr*", &br := 0)
    else {
        rc := Buffer(16)
        NumPut("Float", r[1], "Float", r[2] - 1, "Float", r[3], "Float", r[4] + 2, rc)
        DllCall("gdiplus\GdipCreateLineBrushFromRect", "Ptr", rc, "UInt", top, "UInt", bottom, "Int", 1, "Int", 0, "Ptr*", &br := 0)
    }
    DllCall("gdiplus\GdipFillPath", "Ptr", g, "Ptr", br, "Ptr", path)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br), DllCall("gdiplus\GdipDeletePath", "Ptr", path)
}

StrokePill(g, r, color) {
    path := PillPath(r[1] + 0.5, r[2] + 0.5, r[3] - 1, r[4] - 1)
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1, "Int", 2, "Ptr*", &pen := 0)
    DllCall("gdiplus\GdipDrawPath", "Ptr", g, "Ptr", pen, "Ptr", path)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pen), DllCall("gdiplus\GdipDeletePath", "Ptr", path)
}

Fill(g, x, y, w, h, color) {
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", color, "Ptr*", &br := 0)
    DllCall("gdiplus\GdipFillRectangle", "Ptr", g, "Ptr", br, "Float", x, "Float", y, "Float", w, "Float", h)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

Text(g, s, font, color, x, y, w, h, fmt) {
    rc := Buffer(16)
    NumPut("Float", x, "Float", y, "Float", w, "Float", h, rc)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", color, "Ptr*", &br := 0)
    DllCall("gdiplus\GdipDrawString", "Ptr", g, "WStr", s, "Int", -1, "Ptr", font, "Ptr", rc, "Ptr", fmt, "Ptr", br)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

TextW(s) {
    if (s = "")
        return 0
    rc := Buffer(16, 0), out := Buffer(16, 0)
    NumPut("Float", 4000, "Float", 400, rc, 8)
    DllCall("gdiplus\GdipMeasureString", "Ptr", Gd.mg, "WStr", s, "Int", -1, "Ptr", Gd.ticker, "Ptr", rc, "Ptr", Gd.fmt, "Ptr", out, "Ptr", 0, "Ptr", 0)
    return NumGet(out, 8, "Float")
}

InitGdip() {
    global Gd := {}
    DllCall("LoadLibrary", "Str", "gdiplus")
    si := Buffer(24, 0), NumPut("UInt", 1, si)
    DllCall("gdiplus\GdiplusStartup", "Ptr*", &tok := 0, "Ptr", si, "Ptr", 0)
    Gd.ticker := MakeFont("Segoe UI Variable Display", 13 * A_ScreenDPI / 72, 1)
    Gd.btn := MakeFont("Segoe UI Variable Display Semib", 10 * A_ScreenDPI / 72, 0)
    DllCall("gdiplus\GdipStringFormatGetGenericTypographic", "Ptr*", &base := 0)
    for name, o in Map("fmt", [0x1800, 0, 0], "fmtTrim", [0x1000, 3, 0], "fmtMid", [0x1000, 0, 1]) {   ; flags, trimming, centred
        DllCall("gdiplus\GdipCloneStringFormat", "Ptr", base, "Ptr*", &f := 0)
        DllCall("gdiplus\GdipSetStringFormatFlags", "Ptr", f, "Int", o[1])
        DllCall("gdiplus\GdipSetStringFormatTrimming", "Ptr", f, "Int", o[2])
        DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", f, "Int", o[3])
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", f, "Int", o[3])
        Gd.%name% := f
    }
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", 1, "Int", 1, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &mb := 0)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", mb, "Ptr*", &mg := 0)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", mg, "Int", 4)
    Gd.mg := mg
    DllCall("gdiplus\GdipGetFontHeight", "Ptr", Gd.ticker, "Ptr", mg, "Float*", &lh := 0)
    Gd.lineH := lh
}

MakeFont(name, px, style) {
    if DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", name, "Ptr", 0, "Ptr*", &fam := 0)     ; not installed
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI Semibold", "Ptr", 0, "Ptr*", &fam), style := 0
    DllCall("gdiplus\GdipCreateFont", "Ptr", fam, "Float", px, "Int", style, "Int", 2, "Ptr*", &font := 0)
    return font
}
