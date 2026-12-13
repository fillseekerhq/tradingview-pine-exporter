# tradingview-pine-exporter

A lightweight PowerShell script to bulk-export every saved Pine Script in your TradingView account to local `.txt` files, complete with a timestamped output folder and a `_index.csv` manifest.

> **Note:** This script uses TradingView's internal `pine-facade` endpoint (the same endpoint used by the Pine Editor). Because it is undocumented, it may change or break without notice.

## Features
* Exports all saved indicators and strategies from your TradingView account in one run.
* Handles duplicate script names automatically by appending the script ID.
* Generates a `_index.csv` file tracking export status (`OK` / `FAIL`), version numbers, and filenames.
* Built-in throttling (`300ms` delay between requests) to avoid rate limiting.
* Zero external dependencies—uses built-in PowerShell libraries.

## Prerequisites
* Windows PowerShell 5.1+ or PowerShell 7+
* A TradingView account with saved scripts

## Usage

### 1. Grab Your Session Cookies
1. Open [tradingview.com](https://www.tradingview.com) in your browser and log in.
2. Open Developer Tools (`F12` or `Ctrl + Shift + I`).
3. Navigate to:
   * **Chrome / Edge:** `Application` tab → `Cookies` → `https://www.tradingview.com`
   * **Firefox:** `Storage` tab → `Cookies` → `https://www.tradingview.com`
4. Copy the values for **`sessionid`** and **`sessionid_sign`** (if present).

> **Security Warning:** Treat `sessionid` and `sessionid_sign` like a password. Anyone with these values can access your account. **Log out of TradingView** after running the script to invalidate the session tokens.

### 2. Run the Script
1. Clone or download `Export-TradingViewScripts.ps1`.
2. Open PowerShell in the script's directory and run:
   ```powershell
   .\Export-TradingViewScripts.ps1
