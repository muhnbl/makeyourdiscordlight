import { useState } from 'react';
import { Check, Copy, Terminal } from 'lucide-react';
import {
  buildCliCommand,
  PRESET_CONFIGS,
  type ChannelKey,
  type CliMode,
  type PresetKey,
} from '../data/content';
import { ChamferButton, CornerBrackets, SectionHeader } from './HudPrimitives';

export function PresetsCliSection() {
  const [mode, setMode] = useState<CliMode>('gui');
  const [preset, setPreset] = useState<PresetKey>('Gamer');
  const [channel, setChannel] = useState<ChannelKey>('Auto');
  const [copied, setCopied] = useState(false);

  const command = buildCliCommand(mode, preset, channel);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(command);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 1800);
    } catch {
      // Fallback ignored in restricted frames
    }
  };

  const rows: { key: PresetKey; note: string }[] = [
    { key: 'Gamer', note: 'Default. Keeps Voice, Screen Share, and Game Activity; removes Overlay, Krisp, Spellcheck, Legacy bloat, Locales, and Cache.' },
    { key: 'Balanced', note: 'Keeps Krisp noise suppression and Spellcheck; trims Overlay, Legacy bloat, Locales, and Cache.' },
    { key: 'Safe', note: 'Lightest touch. Keeps Krisp, Overlay, Spellcheck, and Locales; trims Legacy bloat and Cache plus OpenAsar.' },
  ];

  return (
    <section id="presets" className="scroll-mt-16 border-b border-[#1D2029]">
      <SectionHeader
        index="04"
        eyebrow="Presets & CLI builder"
        title="Pick a preset or build a headless PowerShell command."
        subtitle="Use the default GUI command for interactive control, or generate a silent one-liner for scripted installs and restores."
      />

      <div className="grid divide-y divide-[#1D2029] lg:grid-cols-[1.15fr_0.85fr] lg:divide-x lg:divide-y-0">
        {/* Preset Matrix */}
        <div className="min-w-0 overflow-x-auto p-5 md:p-10">
          <div className="mb-4 font-mono text-xs tracking-wider text-white/50 uppercase">
            Preset matrix
          </div>
          <table className="w-full border-collapse text-left font-mono text-xs">
            <thead>
              <tr className="border-b border-[#1D2029] text-white/55">
                <th className="py-3 pr-4 font-medium">Preset</th>
                <th className="px-2 py-3 font-medium">OpenAsar</th>
                <th className="px-2 py-3 font-medium">Krisp</th>
                <th className="px-2 py-3 font-medium">Overlay</th>
                <th className="px-2 py-3 font-medium">Spellcheck</th>
                <th className="px-2 py-3 font-medium">Locales</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#1D2029]">
              {rows.map(({ key }) => {
                const cfg = PRESET_CONFIGS[key];
                const isSelected = preset === key;
                return (
                  <tr
                    key={key}
                    onClick={() => setPreset(key)}
                    className={`cursor-pointer transition-colors ${
                      isSelected ? 'bg-[#5865F2]/12' : 'hover:bg-[#0B0D13]'
                    }`}
                  >
                    <td className="py-3.5 pr-4 font-semibold text-white">
                      <span className="inline-flex items-center gap-2">
                        <span
                          className={`h-2 w-2 ${
                            isSelected ? 'bg-[#5865F2]' : 'bg-white/25'
                          }`}
                        />
                        {key}
                      </span>
                    </td>
                    <td className="px-2 py-3.5 text-[#7983F5]">
                      {cfg.openAsar ? 'Install' : 'Skip'}
                    </td>
                    <td className="px-2 py-3.5 text-white/80">
                      {cfg.krisp ? 'Remove' : 'Keep'}
                    </td>
                    <td className="px-2 py-3.5 text-white/80">
                      {cfg.overlay ? 'Remove' : 'Keep'}
                    </td>
                    <td className="px-2 py-3.5 text-white/80">
                      {cfg.spellcheck ? 'Remove' : 'Keep'}
                    </td>
                    <td className="px-2 py-3.5 text-white/80">
                      {cfg.locales ? 'Clean' : 'Keep'}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>

          <p className="mt-5 text-sm leading-relaxed text-[#A1A6B2]">
            {rows.find((r) => r.key === preset)?.note}
          </p>
        </div>

        {/* Interactive CLI Builder */}
        <div className="flex min-w-0 flex-col justify-between bg-[#06070A] p-5 md:p-10">
          <div className="space-y-5">
            <div className="flex items-center gap-2 font-mono text-xs tracking-wider text-white/50 uppercase">
              <Terminal className="h-3.5 w-3.5 text-[#5865F2]" />
              <span>Command generator</span>
            </div>

            {/* Mode selector */}
            <div>
              <div className="mb-2 font-mono text-[11px] text-white/55">MODE</div>
              <div className="grid grid-cols-3 gap-2">
                {(
                  [
                    { k: 'gui', label: 'WPF GUI' },
                    { k: 'silent', label: 'Silent CLI' },
                    { k: 'restore', label: 'Restore' },
                  ] as { k: CliMode; label: string }[]
                ).map((m) => (
                  <button
                    key={m.k}
                    type="button"
                    onClick={() => setMode(m.k)}
                    className={`min-h-[40px] cursor-pointer border px-3 py-2 font-mono text-xs transition-colors ${
                      mode === m.k
                        ? 'border-[#5865F2] bg-[#5865F2]/20 text-white'
                        : 'border-[#1D2029] bg-black text-white/60 hover:border-white/30 hover:text-white'
                    }`}
                  >
                    {m.label}
                  </button>
                ))}
              </div>
            </div>

            {/* Preset & Channel selectors when not in GUI mode */}
            {mode !== 'gui' && (
              <div className="grid gap-4 sm:grid-cols-2">
                {mode === 'silent' && (
                  <div>
                    <label
                      htmlFor="cli-preset-select"
                      className="mb-2 block font-mono text-[11px] text-white/55"
                    >
                      PRESET (-Preset)
                    </label>
                    <select
                      id="cli-preset-select"
                      value={preset}
                      onChange={(e) => setPreset(e.target.value as PresetKey)}
                      className="h-10 w-full cursor-pointer border border-[#2A2E3B] bg-black px-3 font-mono text-xs text-white focus:border-[#5865F2]"
                    >
                      <option value="Gamer">Gamer</option>
                      <option value="Balanced">Balanced</option>
                      <option value="Safe">Safe</option>
                    </select>
                  </div>
                )}

                <div>
                  <label
                    htmlFor="cli-channel-select"
                    className="mb-2 block font-mono text-[11px] text-white/55"
                  >
                    CHANNEL (-Channel)
                  </label>
                  <select
                    id="cli-channel-select"
                    value={channel}
                    onChange={(e) => setChannel(e.target.value as ChannelKey)}
                    className="h-10 w-full cursor-pointer border border-[#2A2E3B] bg-black px-3 font-mono text-xs text-white focus:border-[#5865F2]"
                  >
                    <option value="Auto">Auto (First found)</option>
                    <option value="Discord">Discord (Stable)</option>
                    <option value="DiscordPTB">DiscordPTB</option>
                    <option value="DiscordCanary">DiscordCanary</option>
                  </select>
                </div>
              </div>
            )}

            {/* Generated command box */}
            <div className="relative border border-[#242733] bg-black p-4">
              <CornerBrackets active />
              <pre className="overflow-x-auto pb-1 font-mono text-xs leading-relaxed whitespace-pre text-[#E2E5EE]">
                {command}
              </pre>
            </div>
          </div>

          <div className="mt-5 flex items-center justify-between gap-3">
            <span className="font-mono text-[11px] text-white/45">
              PowerShell 5.1 / 7+ (no admin needed)
            </span>
            <ChamferButton onClick={handleCopy} variant="primary">
              {copied ? <Check className="h-3.5 w-3.5" /> : <Copy className="h-3.5 w-3.5" />}
              <span>{copied ? 'Copied' : 'Copy command'}</span>
            </ChamferButton>
          </div>
        </div>
      </div>
    </section>
  );
}
