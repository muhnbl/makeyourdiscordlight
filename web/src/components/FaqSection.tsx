import { useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import { Minus, Plus } from 'lucide-react';
import { FAQ_ITEMS } from '../data/content';
import { SectionHeader } from './HudPrimitives';

export function FaqSection() {
  const [openQuestion, setOpenQuestion] = useState<string | null>(FAQ_ITEMS[0].question);

  return (
    <section id="faq" className="scroll-mt-16 border-b border-[#1D2029]">
      <SectionHeader index="04" eyebrow="FAQ" title="Quick answers." />

      <div className="divide-y divide-[#1D2029]">
        {FAQ_ITEMS.map((item) => {
          const isOpen = openQuestion === item.question;
          return (
            <div key={item.question} className="bg-black">
              <button
                type="button"
                aria-expanded={isOpen}
                onClick={() => setOpenQuestion(isOpen ? null : item.question)}
                className="flex w-full cursor-pointer items-center justify-between gap-4 px-6 py-5 text-left transition-colors hover:bg-white/[0.02] md:px-10"
              >
                <span className="text-sm font-medium text-white md:text-base">
                  {item.question}
                </span>
                <span className="inline-flex h-7 w-7 shrink-0 items-center justify-center border border-[#242733] text-white/70">
                  {isOpen ? <Minus className="h-3.5 w-3.5" /> : <Plus className="h-3.5 w-3.5" />}
                </span>
              </button>
              <AnimatePresence initial={false}>
                {isOpen && (
                  <motion.div
                    initial={{ height: 0, opacity: 0 }}
                    animate={{ height: 'auto', opacity: 1 }}
                    exit={{ height: 0, opacity: 0 }}
                    transition={{ duration: 0.2, ease: 'easeOut' }}
                    className="overflow-hidden"
                  >
                    <p className="max-w-2xl px-6 pb-5 text-sm leading-relaxed text-[#9A9FA9] md:px-10">
                      {item.answer}
                    </p>
                  </motion.div>
                )}
              </AnimatePresence>
            </div>
          );
        })}
      </div>
    </section>
  );
}
