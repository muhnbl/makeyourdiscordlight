import { useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import { Minus, Plus } from 'lucide-react';
import { FAQ_ITEMS, type FaqCategory } from '../data/content';
import { SectionHeader } from './HudPrimitives';

const CATEGORIES: FaqCategory[] = ['General', 'Safety & ToS', 'Updates'];

export function FaqSection() {
  const [category, setCategory] = useState<FaqCategory>('General');
  const [openQuestion, setOpenQuestion] = useState<string | null>(FAQ_ITEMS[0].question);

  const filtered = FAQ_ITEMS.filter((item) => item.category === category);

  const handleCategoryChange = (cat: FaqCategory) => {
    setCategory(cat);
    const first = FAQ_ITEMS.find((i) => i.category === cat);
    setOpenQuestion(first ? first.question : null);
  };

  return (
    <section id="faq" className="scroll-mt-16 border-b border-[#1D2029]">
      <SectionHeader
        index="05"
        eyebrow="Frequently asked questions"
        title="Straight answers before you run it."
      />

      <div className="grid divide-y divide-[#1D2029] lg:grid-cols-[260px_1fr] lg:divide-x lg:divide-y-0">
        {/* Category tabs */}
        <div className="flex flex-row gap-2 overflow-x-auto bg-[#06070A] p-6 lg:flex-col lg:p-8">
          {CATEGORIES.map((cat) => {
            const active = category === cat;
            return (
              <button
                key={cat}
                type="button"
                onClick={() => handleCategoryChange(cat)}
                className={`min-h-[44px] shrink-0 cursor-pointer border px-4 py-2.5 text-left font-mono text-xs tracking-wider uppercase transition-colors ${
                  active
                    ? 'border-[#5865F2] bg-[#5865F2]/15 text-white'
                    : 'border-[#1D2029] bg-black text-white/55 hover:border-white/30 hover:text-white'
                }`}
              >
                {cat}
              </button>
            );
          })}
        </div>

        {/* Accordion list */}
        <div className="divide-y divide-[#1D2029]">
          {filtered.map((item) => {
            const isOpen = openQuestion === item.question;
            return (
              <div key={item.question} className="bg-black">
                <button
                  type="button"
                  aria-expanded={isOpen}
                  onClick={() => setOpenQuestion(isOpen ? null : item.question)}
                  className="flex w-full cursor-pointer items-center justify-between gap-4 px-6 py-5 text-left transition-colors hover:bg-[#0A0C12] md:px-10"
                >
                  <span className="text-base font-medium text-white">
                    {item.question}
                  </span>
                  <span className="inline-flex h-7 w-7 shrink-0 items-center justify-center border border-[#242733] text-white/75">
                    {isOpen ? <Minus className="h-3.5 w-3.5" /> : <Plus className="h-3.5 w-3.5" />}
                  </span>
                </button>
                <AnimatePresence initial={false}>
                  {isOpen && (
                    <motion.div
                      initial={{ height: 0, opacity: 0 }}
                      animate={{ height: 'auto', opacity: 1 }}
                      exit={{ height: 0, opacity: 0 }}
                      transition={{ duration: 0.22, ease: 'easeOut' }}
                      className="overflow-hidden"
                    >
                      <p className="max-w-3xl px-6 pb-6 text-sm leading-relaxed text-[#A1A6B2] md:px-10">
                        {item.answer}
                      </p>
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
