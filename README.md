<div align="center">

# MakeYourDiscordLight

Trim unused modules from official Discord on Windows and optionally install [OpenAsar](https://github.com/GooseMod/OpenAsar) from one PowerShell command, while keeping animations, voice, screen share, and Game Activity intact.

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?style=flat-square)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207+-5391FE?style=flat-square)
![License](https://img.shields.io/badge/License-MIT-23A55A?style=flat-square)

**[Live Website & Interactive Mockup](https://muhnbl.github.io/makeyourdiscordlight/)**

</div>

## Quick start

Open **PowerShell** (no admin required) and run:

```powershell
irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1 | iex
```

1. A dark-mode window opens automatically (no `.exe` download or installer).
2. Pick a preset (`Gamer`, `Balanced`, or `Safe`) or toggle individual options.
3. Click **Apply Patch**. If Discord is running, the tool asks before closing and relaunching it.

<div align="center">
  <img src="assets/preview.png" alt="MakeYourDiscordLight WPF GUI" width="660" />
</div>

## What stays vs. what gets trimmed

| Always kept (never removed) | Optional cleanup (you choose) |
| :--- | :--- |
| Animations and Hardware Acceleration | `app.asar` patched with OpenAsar (~41 KB vs. ~4.2 MB stock) |
| Voice, Video, and Screen Share (`discord_voice`, `discord_media`, `discord_hook`) | Krisp Noise Suppression (`discord_krisp`) |
| Game Activity / Rich Presence (`discord_game_utils`, `discord_rpc`) | Game Overlay (`discord_overlay2`, `discord_desktop_overlay`) |
| Fast WebSocket codecs (`discord_erlpack`, `discord_zstd`) | Spellcheck (`discord_spellcheck`) |
| Windows notifications and login session (`Local Storage` / `IndexedDB`) | Legacy Discord Store bloat (`discord_cloudsync`, `discord_dispatch`) |
| `en-US.pak`, `id.pak`, and your Windows UI language | Unused `.pak` locales and `Cache` / `Code Cache` / `GPUCache` |

Auto-detects Squirrel installations of **Discord (Stable)**, **Discord PTB**, and **Discord Canary** under `%LOCALAPPDATA%`.

## Presets

| Preset (`-Preset`) | OpenAsar | Krisp | Overlay | Spellcheck | Legacy bloat | Locales | Cache |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `Gamer` (default) | Install | Remove | Remove | Remove | Remove | Clean | Clear |
| `Balanced` | Install | Keep | Remove | Keep | Remove | Clean | Clear |
| `Safe` | Install | Keep | Keep | Keep | Remove | Keep | Clear |

## Safety and rollback

- Stock `app.asar` and `settings.json` are backed up (`*.bak-original`) before any edit.
- Clicking **Restore Backup** puts stock `app.asar` back, strips only the patched keys from `settings.json` (so newer Discord preferences stay untouched), and removes any scheduled task and local state folder.
- **Auto-Repatch on Login** is off by default. If you turn it on and click Apply Patch, it creates a local-only script under `%LOCALAPPDATA%\MakeYourDiscordLight` and a `MakeYourDiscordLight-AutoRepatch` scheduled task. It never pulls or runs remote PowerShell code at logon; it checks whether Discord's `app-*` version changed or `app.asar` was replaced, exits in under 0.1 seconds if nothing changed, and only downloads OpenAsar again when needed.

<details>
<summary><strong>CLI flags (run without the GUI)</strong></summary>

Supported flags: `-Silent`, `-Restore`, `-Preset` (`Gamer`, `Balanced`, `Safe`), and `-Channel` (`Auto`, `Discord`, `DiscordPTB`, `DiscordCanary`).

```powershell
# Apply the Balanced preset silently to Discord Stable
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1))) -Silent -Preset Balanced -Channel Discord

# Restore stock app.asar and clean up Auto-Repatch
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1))) -Restore
```

</details>

<details>
<summary><strong>Troubleshooting and uninstall</strong></summary>

- **Check if OpenAsar is active:** open Discord Settings and look for the OpenAsar tab, or check the green "OpenAsar Active" badge in the top-right corner of this tool.
- **Bring back deleted modules or locales:** Discord automatically re-downloads them on the next host update, or right away if you run the official Discord installer again (your login and settings stay intact).
- **Full uninstall:** click **Restore Backup** in the GUI (or run with `-Restore`). That restores stock `app.asar`, deletes the `MakeYourDiscordLight-AutoRepatch` task from Task Scheduler, and removes `%LOCALAPPDATA%\MakeYourDiscordLight`.

</details>

## Notes

Small daily UI updates do not touch `app.asar`. Larger host updates (once or twice a month) create a new `app-1.0.xxxx` folder with a stock `app.asar`, so either run the `irm` command again or enable Auto-Repatch on Login.

Replacing `app.asar` with OpenAsar and removing bundled modules modifies the Discord client installation, which is technically against Discord's Terms of Service. If you want to avoid OpenAsar, uncheck "Install OpenAsar" and use only the module, locale, and cache cleanup.

## License

MIT. See [LICENSE](LICENSE).
