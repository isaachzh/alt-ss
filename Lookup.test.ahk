#Requires AutoHotkey v2.0
#Include StockHotkey.ahk

cases := [
    ["NASDAQ:ZS", "ZS"],
    ["BRK.B", "BRK.B"],
    ["CrowdStrike, Inc.", "CRWD"],
    ["An Unknown Company", ""]
]
for item in cases {
    if Resolve(item[1]).ticker != item[2]
        throw Error("Unexpected ticker for " item[1])
}
if Url("SA", Resolve("AAPL")) != "https://stockanalysis.com/stocks/aapl/"
    throw Error("Unexpected Stock Analysis destination")
if !InStr(Url("TV", Resolve("An Unknown Company")), "An%20Unknown%20Company")
    throw Error("Unexpected unknown company query")
FileAppend("Lookup checks passed.`n", "*")
ExitApp(0)
