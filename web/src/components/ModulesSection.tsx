import { Check, Minus } from 'lucide-react';
import { KEPT_ROWS, TRIMMED_ROWS } from '../data/content';
import { SectionHeader } from './HudPrimitives';

export function ModulesSection() {
  return (
    <section id="modules" className="scroll-mt-16 border-b border-[#1D2029]">
      <SectionHeader
        index="02"
        eyebrow="What it touches"
        title="Kept by default vs. optional cleanup."
      />

      <div className="grid divide-y divide-[#1D2029] md:grid-cols-2 md:divide-x md:divide-y-0">
        {/* Always Kept */}
        <div className="p-6 md:p-10">
          <div className="mb-6 flex items-center justify-between border-b border-[#1D2029] pb-3 font-mono text-xs tracking-wider uppercase">
            <span className="text-white">Always kept</span>
            <span className="text-white/40">Protected</span>
          </div>
          <ul className="space-y-5">
            {KEPT_ROWS.map((row) => (
              <li key={row.title} className="flex items-start gap-3">
                <span className="mt-0.5 inline-flex h-5 w-5 shrink-0 items-center justify-center border border-white/25 text-white">
                  <Check className="h-3 w-3" />
                </span>
                <div>
                  <div className="text-sm font-medium text-white">{row.title}</div>
                  <div className="mt-0.5 font-mono text-xs text-white/45">{row.tags}</div>
                </div>
              </li>
            ))}
          </ul>
        </div>

        {/* Optional Cleanup */}
        <div className="bg-[#050608] p-6 md:p-10">
          <div className="mb-6 flex items-center justify-between border-b border-[#1D2029] pb-3 font-mono text-xs tracking-wider uppercase">
            <span className="text-white">Optional cleanup</span>
            <span className="text-white/40">Toggleable</span>
          </div>
          <ul className="space-y-5">
            {TRIMMED_ROWS.map((row) => (
              <li key={row.title} className="flex items-start gap-3">
                <span className="mt-0.5 inline-flex h-5 w-5 shrink-0 items-center justify-center border border-white/15 text-white/60">
                  <Minus className="h-3 w-3" />
                </span>
                <div>
                  <div className="text-sm font-medium text-white">{row.title}</div>
                  <div className="mt-0.5 font-mono text-xs text-white/45">{row.tags}</div>
                </div>
              </li>
            ))}
          </ul>
        </div>
      </div>
    </section>
  );
}
