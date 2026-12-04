import type { ReactNode } from 'react';
import { motion } from 'motion/react';

export function CornerBrackets({
  active = false,
  className = '',
}: {
  active?: boolean;
  className?: string;
}) {
  const stroke = active ? 'border-[#5865F2]' : 'border-white/30';
  return (
    <span aria-hidden="true" className={`pointer-events-none absolute inset-0 ${className}`}>
      <span className={`absolute top-0 left-0 h-2.5 w-2.5 border-t border-l ${stroke} transition-colors duration-200`} />
      <span className={`absolute top-0 right-0 h-2.5 w-2.5 border-t border-r ${stroke} transition-colors duration-200`} />
      <span className={`absolute bottom-0 left-0 h-2.5 w-2.5 border-b border-l ${stroke} transition-colors duration-200`} />
      <span className={`absolute bottom-0 right-0 h-2.5 w-2.5 border-b border-r ${stroke} transition-colors duration-200`} />
    </span>
  );
}

export function SectionHeader({
  index,
  eyebrow,
  title,
  subtitle,
}: {
  index: string;
  eyebrow: string;
  title: string;
  subtitle?: string;
}) {
  return (
    <motion.div
      initial={{ opacity: 0, y: 18 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, amount: 0.35 }}
      transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
      className="border-b border-[#1D2029] px-6 py-10 md:px-10 md:py-12"
    >
      <div className="mb-4 flex items-center gap-3 font-mono text-xs tracking-wider text-white/60">
        <span className="inline-flex h-6 items-center border border-[#5865F2]/60 bg-[#5865F2]/10 px-2 font-semibold text-[#7983F5]">
          {index}
        </span>
        <span className="uppercase">{eyebrow}</span>
      </div>
      <h2 className="max-w-3xl text-3xl font-medium tracking-[-0.03em] text-white md:text-4xl">
        {title}
      </h2>
      {subtitle && (
        <p className="mt-3 max-w-2xl text-sm leading-relaxed text-[#A1A6B2] md:text-base">
          {subtitle}
        </p>
      )}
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
  variant?: 'primary' | 'secondary' | 'ghost';
  className?: string;
  type?: 'button' | 'submit';
  disabled?: boolean;
}) {
  const styles =
    variant === 'primary'
      ? 'bg-[#5865F2] text-white hover:bg-[#4752C4]'
      : variant === 'secondary'
        ? 'bg-white text-black hover:bg-white/90'
        : 'bg-[#0F1117] text-white border border-[#2A2E3B] hover:border-[#5865F2]';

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
