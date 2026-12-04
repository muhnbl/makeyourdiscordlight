export type PresetKey = 'Gamer' | 'Balanced' | 'Safe';
export type ChannelKey = 'Auto' | 'Discord' | 'DiscordPTB' | 'DiscordCanary';
export type CliMode = 'gui' | 'silent' | 'restore';

export interface PatchOptions {
  openAsar: boolean;
  krisp: boolean;
  overlay: boolean;
  spellcheck: boolean;
  legacy: boolean;
  locales: boolean;
  cache: boolean;
  autoRepatch: boolean;
}

export const RAW_SCRIPT_URL =
  'https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1';

export const REPO_URL = 'https://github.com/muhnbl/makeyourdiscordlight';

export const ONE_LINER = `irm ${RAW_SCRIPT_URL} | iex`;

export const SECTIONS = [
  { id: 'intro', index: '01', label: 'Overview' },
  { id: 'modules', index: '02', label: 'Modules' },
  { id: 'flow', index: '03', label: 'How it works' },
  { id: 'presets', index: '04', label: 'Presets & CLI' },
  { id: 'faq', index: '05', label: 'FAQ' },
] as const;

export const HUD_METRICS = [
  {
    tag: 'CORE PAYLOAD',
    value: '4.21 MB -> 41.4 KB',
    detail: 'Stock app.asar replaced with verified GooseMod/OpenAsar nightly.',
  },
  {
    tag: 'DISK RECLAIMED',
    value: '470.3 MB FREED',
    detail: 'Cleared old caches, 53 unused locale packs, and 6 optional modules.',
  },
  {
    tag: 'ANIMATIONS & VOICE',
    value: '100% PRESERVED',
    detail: 'Hardware acceleration, Reduced Motion off, voice and Game Activity untouched.',
  },
] as const;

export const PRESET_CONFIGS: Record<PresetKey, PatchOptions> = {
  Gamer: {
    openAsar: true,
    krisp: true,
    overlay: true,
    spellcheck: true,
    legacy: true,
    locales: true,
    cache: true,
    autoRepatch: false,
  },
  Balanced: {
    openAsar: true,
    krisp: false,
    overlay: true,
    spellcheck: false,
    legacy: true,
    locales: true,
    cache: true,
    autoRepatch: false,
  },
  Safe: {
    openAsar: true,
    krisp: false,
    overlay: false,
    spellcheck: false,
    legacy: true,
    locales: false,
    cache: true,
    autoRepatch: false,
  },
};

export interface ModuleItem {
  index: string;
  name: string;
  modules: string[];
  status: 'kept' | 'optional';
  summary: string;
}

export const MODULE_ITEMS: ModuleItem[] = [
  {
    index: '01',
    name: 'Animations and GPU rendering',
    modules: ['Hardware Acceleration', 'Reduced Motion untouched'],
    status: 'kept',
    summary:
      'Discord keeps smooth hover transitions, GIFs, animated avatars, and GPU compositing enabled.',
  },
  {
    index: '02',
    name: 'Voice, video, and game screen share',
    modules: ['discord_voice', 'discord_media', 'discord_hook'],
    status: 'kept',
    summary:
      'Calls, camera streams, and hooked game window capture stay intact across every preset.',
  },
  {
    index: '03',
    name: 'Game Activity and Rich Presence',
    modules: ['discord_game_utils', 'discord_rpc', 'discord_erlpack', 'discord_zstd'],
    status: 'kept',
    summary:
      'Running games still show on your profile and WebSocket compression stays fast.',
  },
  {
    index: '04',
    name: 'OpenAsar core replacement',
    modules: ['resources/app.asar'],
    status: 'optional',
    summary:
      'Swaps the ~4.2 MB stock app.asar with the ~41 KB GooseMod/OpenAsar build after checking the ASAR binary header.',
  },
  {
    index: '05',
    name: 'Overlay, Krisp, and spellcheck',
    modules: ['discord_overlay2', 'discord_desktop_overlay', 'discord_krisp', 'discord_spellcheck'],
    status: 'optional',
    summary:
      'Toggle each module individually depending on whether you use in-game overlays, Krisp mic filtering, or typo underlines.',
  },
  {
    index: '06',
    name: 'Legacy store bloat, locales, and cache',
    modules: ['discord_cloudsync', 'discord_dispatch', 'locales/*.pak', 'Cache / GPUCache'],
    status: 'optional',
    summary:
      'Removes dead Discord Store modules, unused language packs (keeping en-US, id, and your OS UI locale), and cache folders while preserving your login.',
  },
];

export interface PipelineStep {
  index: string;
  title: string;
  short: string;
  details: string;
  pathHint: string;
}

export const PIPELINE_STEPS: PipelineStep[] = [
  {
    index: '01',
    title: 'Run one PowerShell command',
    short: 'No installer and no .exe download. Opens a native WPF window.',
    details:
      'Running irm | iex loads a pure-ASCII PowerShell script compatible with Windows PowerShell 5.1 and PowerShell 7+. It scans %LOCALAPPDATA% for Stable, PTB, and Canary channels using semantic version sorting.',
    pathHint: 'irm https://raw.githubusercontent.com/.../patch.ps1 | iex',
  },
  {
    index: '02',
    title: 'Confirm close and back up stock files',
    short: 'Asks before closing active calls, then writes *.bak-original backups.',
    details:
      'If Discord is running, a dialog confirms before stopping only the selected channel processes (matching exact executable paths). Stock app.asar (>150 KB) and settings.json are copied to *.bak-original before any edit.',
    pathHint: '%LOCALAPPDATA%\\Discord\\app-*\\resources\\app.asar.bak-original',
  },
  {
    index: '03',
    title: 'Trim selected bloat and stage OpenAsar',
    short: 'Removes chosen modules, cleans cache, and writes BOM-free UTF-8 JSON.',
    details:
      'Only selected optional modules and unused locales are deleted. settings.json is saved as UTF-8 without BOM so Electron JSON.parse never breaks. OpenAsar downloads to a temp file on the same drive and passes an ASAR header check before replacing app.asar.',
    pathHint: '%APPDATA%\\discord\\settings.json (UTF-8 no BOM)',
  },
  {
    index: '04',
    title: 'Relaunch and 1-click surgical restore',
    short: 'Starts via Squirrel Update.exe; revert cleanly any time.',
    details:
      'Restore Backup copies stock app.asar back, removes only the patched keys in settings.json so newer user settings stay intact, and deletes the optional local-only Auto-Repatch task if you enabled it.',
    pathHint: '%LOCALAPPDATA%\\MakeYourDiscordLight (removed on Restore)',
  },
];

export type FaqCategory = 'General' | 'Safety & ToS' | 'Updates';

export interface FaqItem {
  category: FaqCategory;
  question: string;
  answer: string;
}

export const FAQ_ITEMS: FaqItem[] = [
  {
    category: 'General',
    question: 'Will this disable Discord animations, GIFs, or hardware acceleration?',
    answer:
      'No. MakeYourDiscordLight leaves Hardware Acceleration enabled and never turns on Reduced Motion. UI transitions, animated avatars, stickers, and screen sharing keep working normally.',
  },
  {
    category: 'General',
    question: 'Does clearing cache log me out of Discord?',
    answer:
      'No. Only Cache, Code Cache, and GPUCache are cleared. Local Storage and IndexedDB are untouched, so your account session stays signed in.',
  },
  {
    category: 'General',
    question: 'How do I verify that OpenAsar is actually running?',
    answer:
      'Open Discord Settings and check for the OpenAsar tab in the sidebar, or re-open MakeYourDiscordLight and look for the green OpenAsar Active badge in the top-right corner.',
  },
  {
    category: 'Safety & ToS',
    question: 'Is OpenAsar against Discord Terms of Service?',
    answer:
      'Yes, technically. Replacing app.asar or removing bundled modules modifies the official client installation. If you want to skip OpenAsar completely, uncheck "Install OpenAsar" and run only the cache and module cleanup.',
  },
  {
    category: 'Safety & ToS',
    question: 'Does Auto-Repatch run remote code from GitHub when I log in?',
    answer:
      'No. When you opt into Auto-Repatch on Login, the script saves a self-contained local script and config under %LOCALAPPDATA%\\MakeYourDiscordLight. It never fetches or executes remote PowerShell scripts at logon.',
  },
  {
    category: 'Safety & ToS',
    question: 'How do I undo everything cleanly?',
    answer:
      'Click Restore Backup in the GUI (or run with -Restore). It restores stock app.asar, removes only patched keys from settings.json, unregisters the scheduled task, and deletes %LOCALAPPDATA%\\MakeYourDiscordLight.',
  },
  {
    category: 'Updates',
    question: 'Do daily Discord updates break the patch?',
    answer:
      'Small daily UI updates do not touch app.asar or removed modules. Larger host updates (once or twice a month) create a new app-1.0.xxxx folder with a stock app.asar; either re-run the irm command or enable Auto-Repatch on Login.',
  },
  {
    category: 'Updates',
    question: 'How do I get a deleted module like Krisp or Overlay back?',
    answer:
      'Discord automatically re-downloads missing modules on the next host update. If you need a module back right away, run the official Discord installer once; your login and settings stay intact.',
  },
];

export function buildCliCommand(
  mode: CliMode,
  preset: PresetKey,
  channel: ChannelKey
): string {
  if (mode === 'gui') {
    return ONE_LINER;
  }
  const channelFlag = channel === 'Auto' ? '' : ` -Channel ${channel}`;
  if (mode === 'restore') {
    return `& ([scriptblock]::Create((irm ${RAW_SCRIPT_URL}))) -Restore${channelFlag}`;
  }
  return `& ([scriptblock]::Create((irm ${RAW_SCRIPT_URL}))) -Silent -Preset ${preset}${channelFlag}`;
}
