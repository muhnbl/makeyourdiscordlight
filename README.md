# MakeYourDiscordLight

A PowerShell script with a small dark-mode WPF window that trims unused modules from official Discord on Windows and optionally patches `app.asar` with [OpenAsar](https://github.com/GooseMod/OpenAsar). Animations, hardware acceleration, voice and screen share, and Game Activity (Rich Presence) stay intact.

## Quick start

Open PowerShell (no admin needed) and run:

```powershell
irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1 | iex
```

Works on Windows PowerShell 5.1 and PowerShell 7+. Applying or restoring asks for confirmation first if Discord is currently running, since Discord has to close and relaunch.

## What it does

The script detects Squirrel-installed Discord channels (Stable, PTB, and Canary) under `%LOCALAPPDATA%` and opens a single-page window where you pick a preset or toggle items individually.

- Patches `app.asar` with the official `GooseMod/OpenAsar` nightly build (around 41 KB instead of the stock ~4.2 MB) after checking the ASAR binary header format and staging the file on the same drive.
- Removes optional modules you do not use (`discord_krisp`, `discord_overlay2`, `discord_desktop_overlay`, `discord_spellcheck`, `discord_cloudsync`, and `discord_dispatch`). Core modules (`discord_voice`, `discord_media`, `discord_hook`, `discord_game_utils`, `discord_rpc`, `discord_erlpack`, `discord_zstd`) are never removed.
- Clears unused `.pak` locales (keeping `en-US.pak`, `id.pak`, and your OS UI language) and wipes `Cache`, `Code Cache`, and `GPUCache` without touching `Local Storage` or `IndexedDB`, so you stay logged in.
- Backs up stock `app.asar` and `settings.json` (`*.bak-original`) before making changes. Clicking Restore Backup brings back stock `app.asar`, removes only the patched keys from `settings.json` (keeping any newer Discord preferences), and deletes the scheduled task and local state folder.
- Includes an opt-in "Auto-Repatch on Login" checkbox (off by default, applied when you click Apply Patch). When enabled, it writes a local-only script and config under `%LOCALAPPDATA%\MakeYourDiscordLight` and registers a `MakeYourDiscordLight-AutoRepatch` scheduled task. It never pulls or executes remote PowerShell code at logon; it checks whether Discord's `app-*` version changed or `app.asar` was overwritten, exits in under 0.1 seconds if nothing changed, and only downloads OpenAsar again if needed.

## Presets

| Preset (`-Preset`) | OpenAsar | Krisp | Overlay | Spellcheck | Legacy bloat | Locales | Cache |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `Gamer` (default) | Install | Remove | Remove | Remove | Remove | Clean | Clear |
| `Balanced` | Install | Keep | Remove | Keep | Remove | Clean | Clear |
| `Safe` | Install | Keep | Keep | Keep | Remove | Keep | Clear |

Legacy bloat refers to `discord_cloudsync` and `discord_dispatch` from the discontinued Discord game store.

## CLI flags

You can skip the GUI and run the script directly. Supported flags are `-Silent`, `-Restore`, `-Preset` (`Gamer`, `Balanced`, `Safe`), and `-Channel` (`Auto`, `Discord`, `DiscordPTB`, `DiscordCanary`).

```powershell
# Apply the Balanced preset silently to Discord Stable
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1))) -Silent -Preset Balanced -Channel Discord

# Restore stock app.asar and clean up Auto-Repatch
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1))) -Restore
```

## Troubleshooting and uninstall

- Verify OpenAsar is active by opening Discord Settings and checking for the OpenAsar tab, or look at the green "OpenAsar Active" badge in the top-right corner of this tool.
- Deleted modules and locales are not backed up to save disk space. Discord automatically re-downloads them on the next host update, or right away if you run the official Discord installer again (your login and settings stay intact).
- To uninstall completely, click Restore Backup in the GUI (or run `-Restore`). That restores stock `app.asar`, removes the `MakeYourDiscordLight-AutoRepatch` task from Task Scheduler, and deletes `%LOCALAPPDATA%\MakeYourDiscordLight`.

## Notes

Small daily UI updates do not touch `app.asar`. Larger host updates (once or twice a month) create a new `app-1.0.xxxx` folder with a stock `app.asar`, so either run the `irm` command again or enable Auto-Repatch on Login.

Replacing `app.asar` with OpenAsar (and removing bundled modules) modifies the Discord client installation, which is technically against Discord's Terms of Service. If you want to avoid OpenAsar, uncheck "Install OpenAsar" and use only the module, locale, and cache cleanup.

## License

MIT. See [LICENSE](LICENSE).
