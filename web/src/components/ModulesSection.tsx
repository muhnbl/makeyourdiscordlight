import { useState } from 'react';
import { motion } from 'motion/react';
import { MODULE_ITEMS } from '../data/content';
import { CornerBrackets, SectionHeader } from './HudPrimitives';

type Filter = 'all' | 'kept' | 'optional';

export function ModulesSection() {
  const [filter, setFilter] = useState<Filter>('all');

  const visible = MODULE_ITEMS.filter((item) =>
    filter === 'all' ? true : item.status === filter
  );

  const tabs: { key: Filter; label: string }[] = [
    { key: 'all', label: 'All (06)' },
    { key: 'kept', label: 'Always kept (03)' },
    { key: 'optional', label: 'Optional cleanup (03)' },
  ];

  return (
    <section id="modules" className="scroll-mt-16 border-b border-[#1D2029]">
      <SectionHeader
        index="02"
        eyebrow="Modules & scope"
        title="What stays intact, and what you can trim."
        subtitle="Core rendering, voice, screen share, and Game Activity are hard-protected in the script. Everything else is a checkbox."
      />

      {/* Filter bar */}
      <div className="flex flex-wrap items-center gap-2 border-b border-[#1D2029] bg-[#06070A] px-6 py-4 md:px-10">
        {tabs.map((tab) => {
          const isActive = filter === tab.key;
          return (
            <button
              key={tab.key}
              type="button"
              onClick={() => setFilter(tab.key)}
              className={`relative min-h-[40px] cursor-pointer px-4 py-2 font-mono text-xs tracking-wider uppercase transition-colors ${
                isActive ? 'text-white' : 'text-white/55 hover:text-white'
              }`}
            >
              {isActive && (
                <motion.span
                  layoutId="modules-filter-tab"
                  transition={{ type: 'spring', stiffness: 420, damping: 32 }}
                  className="absolute inset-0 border border-[#5865F2] bg-[#5865F2]/15"
                />
              )}
              <span className="relative z-10">{tab.label}</span>
            </button>
          );
        })}
      </div>

      {/* 2-column hairline grid ala ChainGPT Solutions */}
      <div className="grid divide-y divide-[#1D2029] md:grid-cols-2 md:divide-y-0">
        {visible.map((item, idx) => {
          const isRightCol = idx % 2 === 1;
          return (
            <motion.div
              key={item.index}
              layout="position"
              initial={{ opacity: 0, y: 12 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, amount: 0.25 }}
              transition={{ duration: 0.3, delay: idx * 0.04 }}
              className={`group relative border-b border-[#1D2029] bg-black p-6 transition-colors hover:bg-[#0A0C12] md:p-8 ${
                isRightCol ? 'md:border-l' : ''
              }`}
            >
              <CornerBrackets
                active={item.status === 'optional'}
                className="opacity-0 transition-opacity duration-200 group-hover:opacity-100"
              />

              <div className="mb-4 flex items-center justify-between gap-3">
                <span className="font-mono text-xs text-white/45">{item.index}</span>
                <span
                  className={`border px-2 py-0.5 font-mono text-[10px] tracking-wider uppercase ${
                    item.status === 'kept'
                      ? 'border-white/25 bg-white/5 text-white'
                      : 'border-[#5865F2]/60 bg-[#5865F2]/15 text-[#7983F5]'
                  }`}
                >
                  {item.status === 'kept' ? 'Protected' : 'Toggleable'}
                </span>
              </div>

              <h3 className="text-lg font-medium tracking-[-0.02em] text-white">
                {item.name}
              </h3>
              <p className="mt-2 max-w-md text-sm leading-relaxed text-[#A1A6B2]">
                {item.summary}
              </p>

              <div className="mt-5 flex flex-wrap gap-1.5">
                {item.modules.map((mod) => (
                  <code
                    key={mod}
                    className="border border-[#1D2029] bg-[#0C0E14] px-2 py-1 font-mono text-[11px] text-white/80"
                  >
                    {mod}
                  </code>
                ))}
              </div>
            </motion.div>
          );
        })}
      </div>
    </section>
  );
}
