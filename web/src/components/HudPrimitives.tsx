import type { ReactNode } from 'react';
import { motion } from 'motion/react';

export function CornerBrackets({ className = '' }: { className?: string }) {
  return (
    <span aria-hidden="true" className={`pointer-events-none absolute inset-0 ${className}`}>
      <span className="absolute top-0 left-0 h-2.5 w-2.5 border-t border-l border-white/25" />
      <span className="absolute top-0 right-0 h-2.5 w-2.5 border-t border-r border-white/25" />
      <span className="absolute bottom-0 left-0 h-2.5 w-2.5 border-b border-l border-white/25" />
      <span className="absolute bottom-0 right-0 h-2.5 w-2.5 border-b border-r border-white/25" />
    </span>
  );
}

export function SectionHeader({
  index,
  eyebrow,
  title,
}: {
  index: string;
  eyebrow: string;
  title: string;
}) {
  return (
    <motion.div
      initial={{ opacity: 0, y: 14 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, amount: 0.4 }}
      transition={{ duration: 0.4, ease: [0.22, 1, 0.36, 1] }}
      className="border-b border-[#1D2029] px-6 py-8 md:px-10 md:py-10"
    >
      <div className="mb-3 flex items-center gap-3 font-mono text-[11px] tracking-wider text-white/50">
        <span className="inline-flex h-5 items-center border border-white/20 px-1.5 text-white/80">
          {index}
        </span>
        <span className="uppercase">{eyebrow}</span>
      </div>
      <h2 className="max-w-2xl text-2xl font-medium tracking-[-0.03em] text-white md:text-3xl">
        {title}
      </h2>
    </motion.div>
  );
}

export function ChamferButton({
  children,
  onClick,
  variant = 'primary',
  className = '',
  type = 'button',
  disabled = false,
}: {
  children: ReactNode;
  onClick?: () => void;
  variant?: 'primary' | 'secondary';
  className?: string;
  type?: 'button' | 'submit';
  disabled?: boolean;
}) {
  const styles =
    variant === 'primary'
      ? 'bg-[#5865F2] text-white hover:bg-[#4752C4]'
      : 'bg-white text-black hover:bg-white/90';

  return (
    <motion.button
      type={type}
      onClick={onClick}
      disabled={disabled}
      whileTap={disabled ? undefined : { scale: 0.98 }}
      className={`chamfer-sm inline-flex min-h-[44px] cursor-pointer items-center justify-center gap-2 px-5 py-2.5 font-mono text-xs font-semibold tracking-wider uppercase transition-colors disabled:cursor-not-allowed disabled:opacity-40 ${styles} ${className}`}
    >
      {children}
    </motion.button>
  );
}
