import { useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import { Minus, Plus } from 'lucide-react';
import { PIPELINE_STEPS } from '../data/content';
import { CornerBrackets, SectionHeader } from './HudPrimitives';

export function ArchitectureFlow() {
  const [expanded, setExpanded] = useState<string | null>('02');

  return (
    <section id="flow" className="scroll-mt-16 border-b border-[#1D2029]">
      <SectionHeader
        index="03"
        eyebrow="Architecture & safety"
        title="Four steps, local backups first, zero remote login code."
        subtitle="Click any node to inspect the exact file paths and guards used during patching and restore."
      />

      <div className="relative p-6 md:p-10">
        {/* Horizontal circuit trace connector (desktop) */}
        <div
          aria-hidden="true"
          className="pointer-events-none absolute top-[62px] right-16 left-16 hidden h-px bg-[#1D2029] lg:block"
        >
          <motion.div
            initial={{ x: '-20%', opacity: 0 }}
            animate={{ x: '110%', opacity: [0, 1, 1, 0] }}
            transition={{ duration: 3.4, repeat: Infinity, ease: 'linear' }}
            className="h-px w-36 bg-gradient-to-r from-transparent via-[#5865F2] to-transparent"
          />
        </div>

        <div className="grid gap-5 lg:grid-cols-4">
          {PIPELINE_STEPS.map((step) => {
            const isOpen = expanded === step.index;
            return (
              <div
                key={step.index}
                className={`relative flex flex-col border bg-[#07080C] transition-colors ${
                  isOpen ? 'border-[#5865F2]' : 'border-[#1D2029] hover:border-white/30'
                }`}
              >
                <CornerBrackets active={isOpen} />

                <button
                  type="button"
                  aria-expanded={isOpen}
                  onClick={() => setExpanded(isOpen ? null : step.index)}
                  className="flex flex-1 cursor-pointer flex-col p-5 text-left"
                >
                  <div className="mb-5 flex w-full items-center justify-between">
                    <span
                      className={`inline-flex h-7 w-7 items-center justify-center border font-mono text-xs font-semibold ${
                        isOpen
                          ? 'border-[#5865F2] bg-[#5865F2] text-white'
                          : 'border-[#2A2E3B] bg-black text-white/80'
                      }`}
                    >
                      {step.index}
                    </span>
                    <span className="inline-flex h-7 w-7 items-center justify-center border border-[#242733] bg-black text-white/70">
                      {isOpen ? <Minus className="h-3.5 w-3.5" /> : <Plus className="h-3.5 w-3.5" />}
                    </span>
                  </div>

                  <h3 className="text-base font-medium tracking-[-0.02em] text-white">
                    {step.title}
                  </h3>
                  <p className="mt-2 text-sm leading-relaxed text-[#A1A6B2]">
                    {step.short}
                  </p>
                </button>

                <AnimatePresence initial={false}>
                  {isOpen && (
                    <motion.div
                      initial={{ height: 0, opacity: 0 }}
                      animate={{ height: 'auto', opacity: 1 }}
                      exit={{ height: 0, opacity: 0 }}
                      transition={{ duration: 0.24, ease: 'easeOut' }}
                      className="overflow-hidden border-t border-[#1D2029] bg-black"
                    >
                      <div className="space-y-3 p-5">
                        <p className="text-xs leading-relaxed text-[#C2C6D0]">
                          {step.details}
                        </p>
                        <code className="block break-all border border-[#1D2029] bg-[#0B0D13] px-2.5 py-2 font-mono text-[11px] text-[#7983F5]">
                          {step.pathHint}
                        </code>
                      </div>
                    </motion.div>
                  )}
                </AnimatePresence>
              </div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
