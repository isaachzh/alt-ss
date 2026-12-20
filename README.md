# Alt SS · Stock Hotkey

A lightweight Windows utility that turns highlighted stock tickers and company names into instant market research shortcuts. Press **Alt+Shift+S** to open a compact floating card beside your cursor, then choose Stock Analysis or TradingView. It also supports manual entry when no text is selected.

![Stock Hotkey floating card for FTNT](docs/selected-ticker.png)

## Features

- A system-wide keyboard shortcut and an animated, cursor-positioned card.
- Selected text detection with clipboard preservation and a manual entry fallback.
- Ticker normalization, including exchange prefixes such as `NASDAQ:MSFT`, dollar-prefixed symbols and share classes such as `BRK.B`.
- A curated public-company name map and a website-specific search fallback for unrecognized company names.
- Opens the selected research page in the default browser or a user-configured browser.
- Runs entirely as a local AutoHotkey script. No account, API key, backend or installation service is needed.

## Quick start

**Requirements:** Windows and [AutoHotkey v2](https://www.autohotkey.com/). Tested on AutoHotkey 2.0.21 (64-bit).

1. Click **Code → Download ZIP** on GitHub. Right-click the downloaded ZIP, choose **Extract All**, and open the extracted folder.
2. Install AutoHotkey v2 from the link above. Keep the default installation settings.
3. Double-click `StockHotkey.ahk`. Look for the Stock Hotkey icon near the clock in the Windows taskbar. The script is now running in the background.
4. Open Notepad, type `Microsoft`, highlight the word, then press **Alt+Shift+S**. A small card appears beside your cursor with the ticker `MSFT`.
5. Choose **SA** to open Stock Analysis or **TV** to open TradingView in your browser.

To stop the script, right-click its tray icon and select **Exit**. Double-click the script again whenever you want to use it.

### Shortcuts

| Action | Key |
| --- | --- |
| Open the card | Alt+Shift+S |
| Open Stock Analysis | Enter or click SA |
| Open TradingView | 1 (or Numpad 1) or click TV |
| Close the card | Esc, Alt+Shift+S again, or click elsewhere |

If no text is selected, the card opens with an empty ticker field. Type a symbol or company name, then choose a destination. Manual entry supports letters, spaces, periods, hyphens and ampersands, with a 24-character limit. Selected text can be up to 60 characters after normalization. The card closes automatically after 15 seconds of inactivity.

![Empty manual ticker entry](docs/manual-entry.png)

### Example lookups

| Input | Result |
| --- | --- |
| `NASDAQ:MSFT` | MSFT |
| `CrowdStrike, Inc.` | CRWD |
| `$NET` | NET |
| `BRK.B` | BRK.B |
| `Example Unknown Company` | A site-specific Google search |

The built-in name map is finite. Short ticker-shaped input is treated as a symbol, while longer unrecognized company names use the search fallback. Verify the result on the destination website.

## Browser preference

By default, Windows handles the chosen HTTPS link using its default browser or registered application. To force a different browser, exit Stock Hotkey from its tray icon, then set the optional environment variable in PowerShell and relaunch it from the same terminal. Replace the example path with the actual browser executable on your machine.

```powershell
$env:STOCK_HOTKEY_BROWSER = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
& 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe' .\StockHotkey.ahk
```

If the configured executable does not exist, the script uses the Windows default link handler.

## How it works

`StockHotkey.ahk` registers the hotkey, captures the active application's selection through the Windows clipboard, restores the previous clipboard, normalizes the input, and draws the floating card using GDI+. The chosen URL is opened with the Windows shell. In supported console windows, the script uses Ctrl+Insert for selection capture to avoid interrupting a running terminal command with Ctrl+C.

All lookup logic and the company-name map run locally. Stock Hotkey does not store portfolios or require credentials. When you select a destination, the ticker or search query is passed to the relevant public website. An internet connection is needed to load those website pages. If an application does not expose selected text quickly enough, use manual entry. Script errors may be recorded in a local `StockHotkey.log` file, which is excluded from version control.

## Test locally

Open PowerShell in the project directory. Use the installed AutoHotkey v2 executable path if different from the default below.

```powershell
$ahk = 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe'
& $ahk /ErrorStdOut .\Lookup.test.ahk test | Out-Host
New-Item -ItemType Directory -Force .\test-output | Out-Null
& $ahk /ErrorStdOut .\StockHotkey.test.ahk test .\test-output | Out-Host
```

The lookup tests cover ticker parsing, company names and destination URLs. The interactive test exercises the card's keyboard controls, default and optional-browser routing, dismissal and rendering. It briefly opens test cards on the desktop, captures generated images into `test-output`, and intercepts browser launches. The actual registered hotkey and clipboard restoration were also exercised using a separate synthetic Windows input window.
