import { useState } from 'react';
import { Check, Copy } from 'lucide-react';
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
      // Ignored in restricted clipboard contexts
    }
  };

  const presetKeys: PresetKey[] = ['Gamer', 'Balanced', 'Safe'];

  return (
    <section id="presets" className="scroll-mt-16 border-b border-[#1D2029]">
      <SectionHeader
        index="03"
        eyebrow="Presets & CLI"
        title="Three presets, or run headless."
      />

      <div className="grid divide-y divide-[#1D2029] lg:grid-cols-[1.1fr_0.9fr] lg:divide-x lg:divide-y-0">
        {/* Preset Table */}
        <div className="min-w-0 overflow-x-auto p-6 md:p-10">
          <table className="w-full border-collapse text-left font-mono text-xs">
            <thead>
              <tr className="border-b border-[#1D2029] text-white/45">
                <th className="py-2.5 pr-4 font-medium">Preset</th>
                <th className="px-2 py-2.5 font-medium">OpenAsar</th>
                <th className="px-2 py-2.5 font-medium">Krisp</th>
                <th className="px-2 py-2.5 font-medium">Overlay</th>
                <th className="px-2 py-2.5 font-medium">Spellcheck</th>
                <th className="px-2 py-2.5 font-medium">Locales</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#1D2029]">
              {presetKeys.map((key) => {
                const cfg = PRESET_CONFIGS[key];
                const isSelected = preset === key;
                return (
                  <tr
                    key={key}
                    onClick={() => setPreset(key)}
                    className={`cursor-pointer transition-colors ${
                      isSelected ? 'bg-white/[0.06]' : 'hover:bg-white/[0.03]'
                    }`}
                  >
                    <td className="py-3.5 pr-4 font-semibold text-white">
                      <span className="inline-flex items-center gap-2">
                        <span
                          className={`h-1.5 w-1.5 ${
                            isSelected ? 'bg-white' : 'bg-white/20'
                          }`}
                        />
                        {key}
                      </span>
                    </td>
                    <td className="px-2 py-3.5 text-white">
                      {cfg.openAsar ? 'Install' : 'Skip'}
                    </td>
                    <td className="px-2 py-3.5 text-white/65">
                      {cfg.krisp ? 'Remove' : 'Keep'}
                    </td>
                    <td className="px-2 py-3.5 text-white/65">
                      {cfg.overlay ? 'Remove' : 'Keep'}
                    </td>
                    <td className="px-2 py-3.5 text-white/65">
                      {cfg.spellcheck ? 'Remove' : 'Keep'}
                    </td>
                    <td className="px-2 py-3.5 text-white/65">
                      {cfg.locales ? 'Clean' : 'Keep'}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
          <p className="mt-4 font-mono text-[11px] text-white/45">
            All presets remove legacy store bloat, clear cache safely, and back up stock files first.
          </p>
        </div>

        {/* Compact CLI Builder */}
        <div className="flex min-w-0 flex-col justify-between bg-[#050608] p-6 md:p-10">
          <div className="space-y-4">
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
                      ? 'border-white bg-white font-semibold text-black'
                      : 'border-[#242733] bg-black text-white/60 hover:border-white/40 hover:text-white'
                  }`}
                >
                  {m.label}
                </button>
              ))}
            </div>

            {mode !== 'gui' && (
              <div className="grid gap-3 sm:grid-cols-2">
                {mode === 'silent' && (
                  <select
                    aria-label="Select preset"
                    value={preset}
                    onChange={(e) => setPreset(e.target.value as PresetKey)}
                    className="h-10 w-full cursor-pointer border border-[#242733] bg-black px-3 font-mono text-xs text-white focus:border-white"
                  >
                    <option value="Gamer">-Preset Gamer</option>
                    <option value="Balanced">-Preset Balanced</option>
                    <option value="Safe">-Preset Safe</option>
                  </select>
                )}

                <select
                  aria-label="Select Discord channel"
                  value={channel}
                  onChange={(e) => setChannel(e.target.value as ChannelKey)}
                  className="h-10 w-full cursor-pointer border border-[#242733] bg-black px-3 font-mono text-xs text-white focus:border-white"
                >
                  <option value="Auto">-Channel Auto</option>
                  <option value="Discord">-Channel Discord</option>
                  <option value="DiscordPTB">-Channel DiscordPTB</option>
                  <option value="DiscordCanary">-Channel DiscordCanary</option>
                </select>
              </div>
            )}

            <div className="relative border border-[#242733] bg-black p-4">
              <CornerBrackets />
              <pre className="wpf-scroll overflow-x-auto pb-1.5 font-mono text-xs leading-relaxed whitespace-pre text-white/90">
                {command}
              </pre>
            </div>
          </div>

          <div className="mt-4 flex items-center justify-between gap-3">
            <span className="font-mono text-[11px] text-white/40">
              Stable / PTB / Canary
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
