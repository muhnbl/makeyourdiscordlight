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
  { id: 'modules', index: '02', label: 'Scope' },
  { id: 'presets', index: '03', label: 'Presets' },
  { id: 'faq', index: '04', label: 'FAQ' },
] as const;

export const HERO_STATS = [
  { value: '4.21 MB -> 41 KB', label: 'app.asar with OpenAsar' },
  { value: '470 MB', label: 'typical disk freed' },
  { value: '1-click', label: 'backup & restore' },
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

export interface ScopeRow {
  title: string;
  tags: string;
}

export const KEPT_ROWS: ScopeRow[] = [
  {
    title: 'Animations & GPU acceleration',
    tags: 'Hardware Accel on, Reduced Motion untouched',
  },
  {
    title: 'Voice, video & game screen share',
    tags: 'discord_voice, discord_media, discord_hook',
  },
  {
    title: 'Game Activity & Rich Presence',
    tags: 'discord_game_utils, discord_rpc',
  },
  {
    title: 'Login session & fast codecs',
    tags: 'Local Storage, IndexedDB, erlpack, zstd',
  },
];

export const TRIMMED_ROWS: ScopeRow[] = [
  {
    title: 'OpenAsar core swap',
    tags: 'resources/app.asar (~41 KB, header-checked)',
  },
  {
    title: 'Game Overlay & Krisp mic filter',
    tags: 'discord_overlay2, discord_desktop_overlay, discord_krisp',
  },
  {
    title: 'Spellcheck & legacy store modules',
    tags: 'discord_spellcheck, discord_cloudsync, discord_dispatch',
  },
  {
    title: 'Unused locales & old caches',
    tags: 'keeps en-US + OS language, clears Cache / GPUCache',
  },
];

export interface FaqItem {
  question: string;
  answer: string;
}

export const FAQ_ITEMS: FaqItem[] = [
  {
    question: 'Does this disable animations or log me out?',
    answer:
      'No. Hardware acceleration and Reduced Motion stay untouched, and cache cleanup skips Local Storage and IndexedDB so you stay signed in.',
  },
  {
    question: 'Is OpenAsar against Discord Terms of Service?',
    answer:
      'Yes, technically. Replacing app.asar modifies the client. If you prefer to skip OpenAsar, uncheck it and use only module and cache cleanup.',
  },
  {
    question: 'How do Discord updates and Auto-Repatch work?',
    answer:
      'Small daily UI updates leave the patch alone. Major host updates (1 to 2 times a month) reset app.asar. Re-run the irm command or opt into Auto-Repatch, which runs locally from %LOCALAPPDATA% with zero remote logon scripts.',
  },
  {
    question: 'How do I undo everything?',
    answer:
      'Click Restore Backup in the window (or run with -Restore). It restores stock app.asar, removes only patched keys from settings.json, and removes the optional scheduled task.',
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
