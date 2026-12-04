import { useEffect, useState } from 'react';
import { MotionConfig, motion } from 'motion/react';
import { ArrowUpRight, Check, Copy, Github } from 'lucide-react';
import {
  HERO_STATS,
  ONE_LINER,
  REPO_URL,
  SECTIONS,
} from './data/content';
import { ChamferButton, CornerBrackets } from './components/HudPrimitives';
import { SectionRail } from './components/SectionRail';
import { WpfMockup } from './components/WpfMockup';
import { ModulesSection } from './components/ModulesSection';
import { PresetsCliSection } from './components/PresetsCliSection';
import { FaqSection } from './components/FaqSection';

export default function App() {
  const [activeSection, setActiveSection] = useState<string>('intro');
  const [copiedHero, setCopiedHero] = useState(false);

  useEffect(() => {
    const observer = new IntersectionObserver(
      (entries) => {
        const visible = entries
          .filter((e) => e.isIntersecting)
          .sort((a, b) => b.intersectionRatio - a.intersectionRatio);
        if (visible[0]?.target.id) {
          setActiveSection(visible[0].target.id);
        }
      },
      { rootMargin: '-25% 0px -45% 0px', threshold: [0.1, 0.4, 0.7] }
    );

    SECTIONS.forEach((sec) => {
      const el = document.getElementById(sec.id);
      if (el) observer.observe(el);
    });

    return () => observer.disconnect();
  }, []);

  const copyOneLiner = async () => {
    try {
      await navigator.clipboard.writeText(ONE_LINER);
      setCopiedHero(true);
      window.setTimeout(() => setCopiedHero(false), 1800);
    } catch {
      // Clipboard blocked in non-HTTPS test contexts
    }
  };

  return (
    <MotionConfig reducedMotion="user">
      <div className="min-h-screen bg-black text-white">
        {/* Monochrome Sticky Header */}
        <header className="sticky top-0 z-50 border-b border-[#1D2029] bg-black/90 backdrop-blur-md">
          <div className="mx-auto flex h-16 max-w-[1220px] items-center justify-between px-6 md:px-10">
            <a
              href="#intro"
              className="flex items-center gap-3 font-mono text-sm font-semibold tracking-tight text-white"
            >
              <span className="inline-flex h-6 w-6 items-center justify-center border border-white/25 bg-white/[0.04] text-[11px] text-white">
                DL
              </span>
              <span>MakeYourDiscordLight</span>
            </a>

            <nav aria-label="Primary" className="hidden items-center gap-7 md:flex">
              {SECTIONS.map((sec) => (
                <a
                  key={sec.id}
                  href={`#${sec.id}`}
                  className={`font-mono text-xs tracking-wider uppercase transition-colors ${
                    activeSection === sec.id
                      ? 'text-white'
                      : 'text-white/45 hover:text-white'
                  }`}
                >
                  <span className="mr-1.5 text-white/30">{sec.index}</span>
                  {sec.label}
                </a>
              ))}
            </nav>

            <a
              href={REPO_URL}
              target="_blank"
              rel="noreferrer"
              className="inline-flex min-h-[40px] items-center gap-2 border border-[#242733] bg-[#0A0B0F] px-3.5 py-2 font-mono text-xs text-white/80 transition-colors hover:border-white/50 hover:text-white"
            >
              <Github className="h-3.5 w-3.5" />
              <span className="hidden sm:inline">GitHub</span>
              <ArrowUpRight className="h-3 w-3 text-white/40" />
            </a>
          </div>
        </header>

        <SectionRail activeId={activeSection} />

        {/* Outer Architectural Hairline Frame */}
        <main className="mx-auto max-w-[1220px] overflow-x-clip border-x border-[#1D2029] xl:mr-[84px] xl:ml-auto 2xl:mx-auto">
          {/* SECTION 01: Split HUD Hero + Live Interactive WPF Mockup */}
          <section
            id="intro"
            className="hud-grid-bg relative scroll-mt-16 overflow-hidden border-b border-[#1D2029]"
          >
            <div className="relative grid divide-y divide-[#1D2029] lg:grid-cols-[0.95fr_1.05fr] lg:divide-x lg:divide-y-0">
              {/* Left Column */}
              <div className="flex min-w-0 flex-col justify-between p-5 md:p-8 lg:p-10">
                <div>
                  <div className="mb-6 flex flex-wrap items-center gap-2.5 font-mono text-[11px] text-white/45 uppercase">
                    <span className="inline-flex h-5 items-center border border-white/20 px-1.5 text-white/80">
                      01
                    </span>
                    <span>Windows 10 / 11</span>
                    <span className="text-white/20">/</span>
                    <span>PowerShell 5.1+</span>
                  </div>

                  <motion.h1
                    initial={{ opacity: 0, y: 12 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={{ duration: 0.4, ease: [0.22, 1, 0.36, 1] }}
                    className="text-4xl leading-[1.08] font-medium tracking-[-0.035em] text-white sm:text-5xl"
                  >
                    Make official{' '}
                    <span className="chamfer-sm my-1 inline-block border border-white/30 bg-white/[0.04] px-3 py-0.5 text-white">
                      Discord
                    </span>{' '}
                    lighter, without losing animations.
                  </motion.h1>

                  <p className="mt-5 max-w-lg text-sm leading-relaxed text-[#9A9FA9] sm:text-base">
                    One PowerShell command opens a dark WPF window to trim unused modules,
                    clear old cache, and optionally install OpenAsar.
                  </p>

                  {/* Copyable One-Liner Box */}
                  <div className="relative mt-7 border border-[#242733] bg-black p-4">
                    <CornerBrackets />
                    <div className="mb-2 flex items-center justify-between font-mono text-[10px] tracking-wider text-white/40 uppercase">
                      <span>PowerShell (no admin needed)</span>
                      <span>Zero .exe</span>
                    </div>
                    <code className="wpf-scroll block overflow-x-auto pb-1.5 font-mono text-[11px] leading-relaxed whitespace-nowrap text-white sm:text-[11.5px]">
                      {ONE_LINER}
                    </code>
                    <div className="mt-4 flex flex-wrap items-center gap-3">
                      <ChamferButton onClick={copyOneLiner} variant="primary">
                        {copiedHero ? (
                          <Check className="h-3.5 w-3.5" />
                        ) : (
                          <Copy className="h-3.5 w-3.5" />
                        )}
                        <span>{copiedHero ? 'Copied command' : 'Copy irm command'}</span>
                      </ChamferButton>
                      <a
                        href={`${REPO_URL}/blob/main/patch.ps1`}
                        target="_blank"
                        rel="noreferrer"
                        className="inline-flex min-h-[44px] items-center gap-1.5 border border-[#242733] bg-[#0A0B0F] px-4 py-2 font-mono text-xs tracking-wider text-white/75 uppercase transition-colors hover:border-white/50 hover:text-white"
                      >
                        <span>patch.ps1</span>
                        <ArrowUpRight className="h-3.5 w-3.5" />
                      </a>
                    </div>
                  </div>
                </div>

                {/* Quiet Static 1-Row Stats Strip */}
                <div className="mt-8 grid grid-cols-[1.35fr_0.85fr_0.8fr] gap-4 border-t border-[#1D2029] pt-5">
                  {HERO_STATS.map((stat) => (
                    <div key={stat.label}>
                      <div className="font-mono text-sm font-semibold text-white sm:text-base">
                        {stat.value}
                      </div>
                      <div className="mt-0.5 text-[11px] text-white/45">{stat.label}</div>
                    </div>
                  ))}
                </div>
              </div>

              {/* Right Column: Real Interactive WPF Mockup */}
              <div className="flex min-w-0 flex-col justify-center bg-[#040508] p-4 md:p-6 lg:p-7">
                <WpfMockup />
              </div>
            </div>
          </section>

          {/* SECTION 02: Kept vs Trimmed */}
          <ModulesSection />

          {/* SECTION 03: Presets & CLI */}
          <PresetsCliSection />

          {/* SECTION 04: FAQ */}
          <FaqSection />

          {/* Footer */}
          <footer className="bg-[#050608] px-6 py-8 md:px-10">
            <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-center">
              <div className="font-mono text-xs text-white/50">
                MakeYourDiscordLight · MIT License · Not affiliated with Discord Inc.
              </div>
              <div className="flex flex-wrap items-center gap-5 font-mono text-xs text-white/60">
                <a
                  href={REPO_URL}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-1 hover:text-white"
                >
                  <span>GitHub</span>
                  <ArrowUpRight className="h-3 w-3" />
                </a>
                <a
                  href={`${REPO_URL}/blob/main/patch.ps1`}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-1 hover:text-white"
                >
                  <span>patch.ps1</span>
                  <ArrowUpRight className="h-3 w-3" />
                </a>
                <a
                  href="https://github.com/GooseMod/OpenAsar"
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-1 hover:text-white"
                >
                  <span>OpenAsar</span>
                  <ArrowUpRight className="h-3 w-3" />
                </a>
              </div>
            </div>
          </footer>
        </main>
      </div>
    </MotionConfig>
  );
}
