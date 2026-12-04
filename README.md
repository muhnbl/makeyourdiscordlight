# MakeYourDiscordLight

A PowerShell script with a small dark-mode WPF window that trims unused modules from official Discord on Windows and optionally patches `app.asar` with [OpenAsar](https://github.com/GooseMod/OpenAsar). Animations, hardware acceleration, voice and screen share, and Game Activity (Rich Presence) stay intact.

## Quick start

Open PowerShell (no admin needed) and run:

```powershell
irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1 | iex
```

Works on Windows PowerShell 5.1 and PowerShell 7+.

## What it does

The script detects installed Discord channels (Stable, PTB, and Canary) under `%LOCALAPPDATA%` and opens a single-page window where you pick a preset or toggle items individually.

- Patches `app.asar` with the official `GooseMod/OpenAsar` nightly build (around 41 KB instead of the stock ~4.2 MB) after checking the ASAR binary header.
- Removes optional modules you do not use (`discord_krisp`, `discord_overlay2`, `discord_desktop_overlay`, `discord_spellcheck`, `discord_cloudsync`, and `discord_dispatch`). Core modules (`discord_voice`, `discord_media`, `discord_hook`, `discord_game_utils`, `discord_rpc`, `discord_erlpack`, `discord_zstd`) are never removed.
- Clears unused `.pak` locales (keeping `en-US` and your OS UI language) and wipes `Cache`, `Code Cache`, and `GPUCache` without touching `Local Storage` or `IndexedDB`, so you stay logged in.
- Saves original copies of `app.asar` and `settings.json` (`*.bak-original`) before making changes. Clicking Restore Backup reverts them and removes any scheduled task.
- Includes an opt-in "Auto-Repatch on Login" checkbox (off by default). When enabled, it adds a `MakeYourDiscordLight-AutoRepatch` scheduled task that checks at logon whether a Discord host update replaced `app.asar` and reapplies your saved choices. If OpenAsar is still in place, the task exits immediately.

## Presets

| Preset | OpenAsar | Krisp | Overlay | Spellcheck | Legacy bloat | Locales | Cache |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Gamer (default) | Install | Remove | Remove | Remove | Remove | Clean | Clear |
| Balanced | Install | Keep | Remove | Keep | Remove | Clean | Clear |
| Safe Debloat | Install | Keep | Keep | Keep | Remove | Keep | Clear |

Legacy bloat refers to `discord_cloudsync` and `discord_dispatch` from the discontinued Discord game store.

## CLI flags

You can skip the GUI and run the script directly:

```powershell
# Apply the Gamer preset silently
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1))) -Silent -Preset Gamer

# Restore original backups
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1))) -Restore
```

## Notes

Small daily UI updates do not touch `app.asar`. Larger host updates (once or twice a month) create a new `app-1.0.xxxx` folder with a stock `app.asar`, so either run the `irm` command again or enable Auto-Repatch on Login.

Replacing `app.asar` with OpenAsar is technically a client modification under Discord's Terms of Service. If you want zero client modification, uncheck "Install OpenAsar" and use only the module, locale, and cache cleanup.

## License

MIT. See [LICENSE](LICENSE).
