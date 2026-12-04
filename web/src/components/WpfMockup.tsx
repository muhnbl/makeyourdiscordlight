import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion, useReducedMotion } from 'motion/react';
import { Check, ChevronDown, Image as ImageIcon, Monitor, RotateCcw } from 'lucide-react';
import {
  PRESET_CONFIGS,
  type PatchOptions,
  type PresetKey,
} from '../data/content';
import { CornerBrackets } from './HudPrimitives';

type ViewMode = 'interactive' | 'screenshot';

const INITIAL_LOGS = [
  '[12:26:50] MakeYourDiscordLight v1.0.0 ready. Select options and click Apply Patch.',
];

function computeFreedSummary(opts: PatchOptions) {
  const mods: string[] = [];
  let mb = 0;
  if (opts.legacy) {
    mods.push('discord_cloudsync-1', 'discord_dispatch-1');
    mb += 18.4;
  }
  if (opts.overlay) {
    mods.push('discord_desktop_overlay-1', 'discord_overlay2-1');
    mb += 36.2;
  }
  if (opts.krisp) {
    mods.push('discord_krisp-1');
    mb += 29.8;
  }
  if (opts.spellcheck) {
    mods.push('discord_spellcheck-1');
    mb += 6.1;
  }
  if (opts.locales) mb += 17.4;
  if (opts.cache) mb += 362.4;
  return { mods, mb: Number(mb.toFixed(1)) };
}

export function WpfMockup() {
  const prefersReduced = useReducedMotion();
  const [viewMode, setViewMode] = useState<ViewMode>('interactive');
  const [channel, setChannel] = useState('Discord (Stable) (app-1.0.9271)');
  const [channelOpen, setChannelOpen] = useState(false);
  const [activePreset, setActivePreset] = useState<PresetKey | null>('Gamer');
  const [opts, setOpts] = useState<PatchOptions>(PRESET_CONFIGS.Gamer);
  const [isPatched, setIsPatched] = useState(false);
  const [isBusy, setIsBusy] = useState(false);
  const [logs, setLogs] = useState<string[]>(INITIAL_LOGS);
  const [userTookControl, setUserTookControl] = useState(false);

  const timersRef = useRef<number[]>([]);
  const logEndRef = useRef<HTMLDivElement | null>(null);

  const clearTimers = () => {
    timersRef.current.forEach((id) => window.clearTimeout(id));
    timersRef.current = [];
  };

  useEffect(() => {
    return () => clearTimers();
  }, []);

  useEffect(() => {
    if (logEndRef.current) {
      logEndRef.current.scrollTop = logEndRef.current.scrollHeight;
    }
  }, [logs]);

  const runApplySequence = (currentOpts: PatchOptions, isAutoDemo = false) => {
    clearTimers();
    setIsBusy(true);
    const { mods, mb } = computeFreedSummary(currentOpts);
    const steps: { delay: number; line: string; done?: boolean }[] = [
      { delay: 120, line: `[12:26:54] === Patching ${channel} ===` },
      { delay: 360, line: '[12:26:55] Backed up stock app.asar -> app.asar.bak-original' },
      {
        delay: 640,
        line:
          mods.length > 0
            ? `[12:26:56] Removed ${mods.length} modules: ${mods.join(', ')}`
            : '[12:26:56] No optional modules selected for removal.',
      },
      ...(currentOpts.locales
        ? [{ delay: 900, line: '[12:26:57] Cleaned 53 unused locales (kept: en-US.pak, id.pak).' }]
        : []),
      ...(currentOpts.cache
        ? [{ delay: 1150, line: '[12:26:58] Cleared 362.4 MB of cache (login session preserved).' }]
        : []),
      ...(currentOpts.openAsar
        ? [{ delay: 1450, line: '[12:26:59] OpenAsar installed (40.5 KB, ASAR header verified).' }]
        : []),
      ...(currentOpts.autoRepatch
        ? [{ delay: 1620, line: '[12:26:59] Auto-Repatch task registered (local-only).' }]
        : []),
      {
        delay: 1780,
        line: `[12:26:59] Done! Freed ${mb.toFixed(1)} MB on disk.`,
        done: true,
      },
    ];

    if (!isAutoDemo) {
      setLogs(INITIAL_LOGS);
    }

    steps.forEach((step) => {
      const id = window.setTimeout(() => {
        setLogs((prev) => [...prev, step.line]);
        if (step.done) {
          setIsPatched(currentOpts.openAsar);
          setIsBusy(false);
        }
      }, prefersReduced ? 40 : step.delay);
      timersRef.current.push(id);
    });
  };

  // Run one smooth auto-demo on first mount so the hero feels alive immediately
  useEffect(() => {
    if (userTookControl || prefersReduced) {
      if (prefersReduced && !isPatched && logs.length === 1) {
        setLogs([
          ...INITIAL_LOGS,
          '[12:26:54] === Patching Discord (Stable) (app-1.0.9271) ===',
          '[12:26:55] Backed up stock app.asar -> app.asar.bak-original',
          '[12:26:56] Removed 6 modules: discord_cloudsync-1, discord_dispatch-1, discord_desktop_overlay-1, discord_overlay2-1, discord_krisp-1, discord_spellcheck-1',
          '[12:26:57] Cleaned 53 unused locales (kept: en-US.pak, id.pak).',
          '[12:26:58] Cleared 362.4 MB of cache (login session preserved).',
          '[12:26:59] OpenAsar installed (40.5 KB, ASAR header verified).',
          '[12:26:59] Done! Freed 470.3 MB on disk.',
        ]);
        setIsPatched(true);
      }
      return;
    }

    const startId = window.setTimeout(() => {
      runApplySequence(PRESET_CONFIGS.Gamer, true);
    }, 900);
    timersRef.current.push(startId);

    return () => clearTimers();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const takeControl = () => {
    if (!userTookControl) {
      setUserTookControl(true);
    }
  };

  const handleSelectPreset = (key: PresetKey) => {
    takeControl();
    setActivePreset(key);
    setOpts(PRESET_CONFIGS[key]);
    setLogs((prev) => [...prev, `[12:27:02] Loaded preset: ${key}`]);
  };

  const toggleOpt = (key: keyof PatchOptions) => {
    takeControl();
    setOpts((prev) => ({ ...prev, [key]: !prev[key] }));
    if (key !== 'autoRepatch') {
      setActivePreset(null);
    }
  };

  const handleRestore = () => {
    takeControl();
    clearTimers();
    setIsBusy(true);
    const id = window.setTimeout(() => {
      setLogs((prev) => [
        ...prev,
        `[12:27:10] === Restoring ${channel} ===`,
        '[12:27:11] Restored stock app.asar from app.asar.bak-original.',
        '[12:27:11] Cleaned patched keys in settings.json (other user settings preserved).',
        '[12:27:11] Restore complete.',
      ]);
      setIsPatched(false);
      setOpts((prev) => ({ ...prev, autoRepatch: false }));
      setIsBusy(false);
    }, prefersReduced ? 40 : 420);
    timersRef.current.push(id);
  };

  const channels = [
    'Discord (Stable) (app-1.0.9271)',
    'Discord PTB (app-1.0.1142)',
    'Discord Canary (app-1.0.618)',
  ];

  const checkboxList: { key: keyof PatchOptions; label: string }[] = [
    { key: 'openAsar', label: 'Install OpenAsar (2-4x faster startup)' },
    { key: 'legacy', label: 'Remove Legacy Store/Cloud Bloat' },
    { key: 'krisp', label: 'Remove Krisp Noise Suppression' },
    { key: 'locales', label: 'Clean Unused Locales (EN + OS)' },
    { key: 'overlay', label: 'Remove Game Overlay' },
    { key: 'cache', label: 'Clear Cache (keeps login session)' },
    { key: 'spellcheck', label: 'Remove Spellcheck' },
    { key: 'autoRepatch', label: 'Auto-Repatch on Login (on Apply)' },
  ];

  return (
    <div
      className="relative flex flex-col border border-[#1D2029] bg-[#0A0B0F] p-3 md:p-4"
      onPointerDown={takeControl}
    >
      <CornerBrackets active={isPatched} />

      {/* Mode switcher bar above the real WPF frame */}
      <div className="mb-3 flex flex-wrap items-center justify-between gap-2 border-b border-[#1D2029] pb-2.5">
        <div className="flex items-center gap-2 font-mono text-[11px] text-white/60">
          <span className="inline-block h-2 w-2 rounded-full bg-[#5865F2]" />
          <span>REAL PRODUCT WINDOW</span>
          <span className="hidden text-white/30 sm:inline">/ CLICK PRESETS TO TEST</span>
        </div>

        <div className="inline-flex border border-[#242733] bg-black p-0.5 font-mono text-[11px]">
          <button
            type="button"
            onClick={() => setViewMode('interactive')}
            className={`inline-flex cursor-pointer items-center gap-1.5 px-2.5 py-1 transition-colors ${
              viewMode === 'interactive'
                ? 'bg-[#5865F2] text-white'
                : 'text-white/60 hover:text-white'
            }`}
          >
            <Monitor className="h-3 w-3" />
            <span>Interactive</span>
          </button>
          <button
            type="button"
            onClick={() => setViewMode('screenshot')}
            className={`inline-flex cursor-pointer items-center gap-1.5 px-2.5 py-1 transition-colors ${
              viewMode === 'screenshot'
                ? 'bg-[#5865F2] text-white'
                : 'text-white/60 hover:text-white'
            }`}
          >
            <ImageIcon className="h-3 w-3" />
            <span>Real PNG</span>
          </button>
        </div>
      </div>

      <AnimatePresence mode="wait">
        {viewMode === 'screenshot' ? (
          <motion.div
            key="real-png"
            initial={{ opacity: 0, scale: 0.98 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.98 }}
            transition={{ duration: 0.22 }}
            className="overflow-hidden rounded-[10px] border border-[#3F4147] bg-[#1E1F22]"
          >
            <img
              src={`${import.meta.env.BASE_URL}preview.png`}
              alt="Actual captured PNG screenshot of MakeYourDiscordLight WPF GUI on Windows"
              className="block h-auto w-full"
            />
          </motion.div>
        ) : (
          <motion.div
            key="interactive-wpf"
            initial={{ opacity: 0, scale: 0.98 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.98 }}
            transition={{ duration: 0.22 }}
            className="overflow-hidden rounded-[10px] border border-[#3F4147] bg-[#1E1F22] text-left shadow-[0_24px_60px_rgba(0,0,0,0.7)]"
          >
            {/* Windows Title Bar */}
            <div className="flex items-center justify-between bg-[#18191C] px-3.5 py-2 text-[11px] font-semibold text-[#B5BAC1]">
              <span>MakeYourDiscordLight</span>
              <span className="flex items-center gap-2 text-[10px] text-[#72767D]">
                <span>Win10 / Win11 WPF</span>
              </span>
            </div>

            <div className="space-y-2 p-3 text-[12px] text-[#F2F3F5] sm:p-3.5">
              {/* App Header */}
              <div className="flex items-start justify-between gap-2">
                <div className="min-w-0">
                  <div className="text-[16px] leading-tight font-bold text-white">
                    MakeYourDiscordLight
                  </div>
                  <div className="mt-0.5 text-[10.5px] text-[#B5BAC1]">
                    Debloat Discord + OpenAsar while keeping animations, voice, and game activity.
                  </div>
                </div>
                <motion.span
                  key={isPatched ? 'active' : 'stock'}
                  initial={{ scale: 0.92, opacity: 0.7 }}
                  animate={{ scale: 1, opacity: 1 }}
                  className={`shrink-0 rounded-full px-2.5 py-0.5 text-[10px] font-semibold text-white transition-colors ${
                    isPatched ? 'bg-[#23A55A]' : 'bg-[#4E5058]'
                  }`}
                >
                  {isPatched ? 'OpenAsar Active' : 'Stock Discord'}
                </motion.span>
              </div>

              {/* Channel + Presets Card */}
              <div className="grid gap-2.5 rounded-lg border border-[#3F4147] bg-[#2B2D31] p-2.5 sm:grid-cols-[1.05fr_0.95fr]">
                <div className="relative min-w-0">
                  <div className="mb-1 text-[9.5px] font-bold tracking-wide text-[#949BA4]">
                    DISCORD CHANNEL
                  </div>
                  <button
                    type="button"
                    onClick={() => {
                      takeControl();
                      setChannelOpen((v) => !v);
                    }}
                    className="flex h-7 w-full cursor-pointer items-center justify-between rounded-[5px] border border-[#4E5058] bg-[#1E1F22] px-2 text-[10.5px] text-[#F2F3F5] hover:border-[#5865F2]"
                  >
                    <span className="truncate">{channel}</span>
                    <ChevronDown className="ml-1 h-3 w-3 shrink-0 text-[#B5BAC1]" />
                  </button>
                  {channelOpen && (
                    <div className="absolute right-0 left-0 z-20 mt-1 rounded-[5px] border border-[#4E5058] bg-[#1E1F22] p-1 shadow-xl">
                      {channels.map((ch) => (
                        <button
                          key={ch}
                          type="button"
                          onClick={() => {
                            setChannel(ch);
                            setChannelOpen(false);
                          }}
                          className={`block w-full cursor-pointer rounded px-2 py-1.5 text-left text-[11px] ${
                            channel === ch
                              ? 'bg-[#5865F2] text-white'
                              : 'text-[#F2F3F5] hover:bg-[#35373C]'
                          }`}
                        >
                          {ch}
                        </button>
                      ))}
                    </div>
                  )}
                </div>

                <div>
                  <div className="mb-1 text-[9.5px] font-bold tracking-wide text-[#949BA4]">
                    QUICK PRESETS
                  </div>
                  <div className="flex flex-wrap gap-1.5 sm:flex-nowrap">
                    {(['Gamer', 'Balanced', 'Safe'] as PresetKey[]).map((key) => {
                      const active = activePreset === key;
                      return (
                        <button
                          key={key}
                          type="button"
                          onClick={() => handleSelectPreset(key)}
                          className={`cursor-pointer whitespace-nowrap rounded-[5px] border px-2 py-1 text-[10.5px] transition-colors ${
                            active
                              ? 'border-[#7983F5] bg-[#5865F2] font-medium text-white'
                              : 'border-[#4E5058] bg-[#35373C] text-[#DBDEE1] hover:bg-[#43464D]'
                          }`}
                        >
                          {key}
                        </button>
                      );
                    })}
                  </div>
                </div>
              </div>

              {/* Options Card */}
              <div className="rounded-lg border border-[#3F4147] bg-[#2B2D31] p-2.5">
                <div className="mb-1.5 text-[9.5px] font-bold tracking-wide text-[#949BA4]">
                  PATCH &amp; DEBLOAT OPTIONS
                </div>
                <div className="grid gap-x-2.5 gap-y-1 sm:grid-cols-2">
                  {checkboxList.map((item) => {
                    const checked = opts[item.key];
                    return (
                      <button
                        key={item.key}
                        type="button"
                        role="checkbox"
                        aria-checked={checked}
                        onClick={() => toggleOpt(item.key)}
                        className="group flex cursor-pointer items-center gap-2 text-left text-[11px] text-[#DBDEE1]"
                      >
                        <span
                          className={`flex h-3.5 w-3.5 shrink-0 items-center justify-center rounded-[3px] border transition-colors ${
                            checked
                              ? 'border-[#5865F2] bg-[#5865F2]'
                              : 'border-[#6D6F78] bg-[#1E1F22] group-hover:border-[#949BA4]'
                          }`}
                        >
                          {checked && <Check className="h-2.5 w-2.5 stroke-[3] text-white" />}
                        </span>
                        <span className="leading-tight">{item.label}</span>
                      </button>
                    );
                  })}
                </div>
                <div className="mt-2 text-[10px] text-[#949BA4]">
                  Always kept: Animations, Hardware Acceleration, Voice/Video/Screen Share, Game Activity (RPC).
                </div>
              </div>

              {/* Live Log Card */}
              <div className="rounded-lg border border-[#3F4147] bg-[#2B2D31] p-2.5">
                <div className="mb-1 flex items-center justify-between">
                  <span className="text-[9.5px] font-bold tracking-wide text-[#949BA4]">
                    LIVE LOG
                  </span>
                  {isBusy && (
                    <span className="font-mono text-[9.5px] text-[#7983F5]">RUNNING...</span>
                  )}
                </div>
                <div
                  ref={logEndRef}
                  className="wpf-scroll h-[106px] overflow-y-auto rounded bg-[#18191C] p-2 font-mono text-[10px] leading-relaxed text-[#DBDEE1]"
                >
                  {logs.map((line, i) => (
                    <motion.div
                      key={`${i}-${line.slice(0, 18)}`}
                      initial={{ opacity: 0, x: -4 }}
                      animate={{ opacity: 1, x: 0 }}
                      transition={{ duration: 0.16 }}
                      className={
                        line.includes('Done!') || line.includes('OpenAsar installed')
                          ? 'text-[#7983F5]'
                          : 'text-[#DBDEE1]'
                      }
                    >
                      {line}
                    </motion.div>
                  ))}
                </div>
              </div>

              {/* Footer Actions */}
              <div className="flex flex-wrap items-center justify-between gap-2 pt-0.5">
                <span className="text-[10.5px] text-[#949BA4]">
                  Auto-backups app.asar &amp; settings.json before patching.
                </span>
                <div className="flex items-center gap-2">
                  <button
                    type="button"
                    disabled={isBusy || !isPatched}
                    onClick={handleRestore}
                    className="inline-flex cursor-pointer items-center gap-1 rounded-md bg-[#4E5058] px-3 py-1.5 text-[11px] font-semibold text-[#F2F3F5] transition-colors hover:bg-[#6D6F78] disabled:cursor-not-allowed disabled:bg-[#35373C] disabled:text-[#72767D]"
                  >
                    <RotateCcw className="h-3 w-3" />
                    <span>Restore Backup</span>
                  </button>
                  <button
                    type="button"
                    disabled={isBusy}
                    onClick={() => {
                      takeControl();
                      runApplySequence(opts, false);
                    }}
                    className="cursor-pointer rounded-md bg-[#5865F2] px-3.5 py-1.5 text-[11px] font-semibold text-white transition-colors hover:bg-[#4752C4] disabled:cursor-not-allowed disabled:bg-[#3C4270] disabled:text-[#949BA4]"
                  >
                    Apply Patch
                  </button>
                </div>
              </div>
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
