import { motion } from 'motion/react';
import { SECTIONS } from '../data/content';

export function SectionRail({ activeId }: { activeId: string }) {
  return (
    <aside
      aria-label="Section navigation"
      className="fixed top-1/2 right-4 z-40 hidden -translate-y-1/2 xl:flex xl:flex-col xl:items-end xl:gap-3"
    >
      <span className="font-mono text-[10px] tracking-[0.2em] text-white/40 uppercase">
        Sections
      </span>
      <nav className="flex flex-col items-end gap-2">
        {SECTIONS.map((sec) => {
          const isActive = sec.id === activeId;
          return (
            <a
              key={sec.id}
              href={`#${sec.id}`}
              title={`${sec.index} ${sec.label}`}
              className="group flex items-center gap-2 py-1 font-mono text-[11px] transition-colors"
            >
              <span
                className={`transition-opacity duration-200 ${
                  isActive
                    ? 'text-white opacity-100'
                    : 'text-white/45 opacity-0 group-hover:opacity-100'
                }`}
              >
                <span className="hidden 2xl:inline">{sec.label} </span>
                {sec.index}
              </span>
              <span className="relative flex h-5 w-5 items-center justify-center">
                {isActive && (
                  <motion.span
                    layoutId="rail-bracket"
                    transition={{ type: 'spring', stiffness: 420, damping: 32 }}
                    className="absolute inset-0 border border-[#5865F2] bg-[#5865F2]/15"
                  />
                )}
                <span
                  className={`h-1.5 w-1.5 transition-colors ${
                    isActive
                      ? 'bg-[#5865F2]'
                      : 'bg-white/30 group-hover:bg-white/75'
                  }`}
                />
              </span>
            </a>
          );
        })}
      </nav>
    </aside>
  );
}
