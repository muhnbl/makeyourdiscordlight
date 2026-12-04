import { useEffect, useState } from 'react';
import { AnimatePresence, MotionConfig, motion } from 'motion/react';
import { ArrowUpRight, Check, Copy, Github } from 'lucide-react';
import {
  HUD_METRICS,
  ONE_LINER,
  REPO_URL,
  SECTIONS,
} from './data/content';
import { ChamferButton, CornerBrackets } from './components/HudPrimitives';
import { SectionRail } from './components/SectionRail';
import { WpfMockup } from './components/WpfMockup';
import { ModulesSection } from './components/ModulesSection';
import { ArchitectureFlow } from './components/ArchitectureFlow';
import { PresetsCliSection } from './components/PresetsCliSection';
import { FaqSection } from './components/FaqSection';

export default function App() {
  const [activeSection, setActiveSection] = useState<string>('intro');
  const [metricIndex, setMetricIndex] = useState(0);
  const [copiedHero, setCopiedHero] = useState(false);

  // Cycle verified HUD metric readout every 4.2s
  useEffect(() => {
    const id = window.setInterval(() => {
      setMetricIndex((i) => (i + 1) % HUD_METRICS.length);
    }, 4200);
    return () => window.clearInterval(id);
  }, []);

  // Track visible section for the right-edge SECTIONS rail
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

  const currentMetric = HUD_METRICS[metricIndex];

  return (
    <MotionConfig reducedMotion="user">
      <div className="min-h-screen bg-black text-white">
        {/* Sticky HUD Header */}
        <header className="sticky top-0 z-50 border-b border-[#1D2029] bg-black/90 backdrop-blur-md">
          <div className="mx-auto flex h-16 max-w-[1360px] items-center justify-between px-6 md:px-10">
            <a href="#intro" className="flex items-center gap-3 font-mono text-sm font-semibold tracking-tight text-white">
              <span className="inline-flex h-6 w-6 items-center justify-center border border-[#5865F2] bg-[#5865F2]/20 text-[11px] text-[#7983F5]">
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
                      : 'text-white/55 hover:text-white'
                  }`}
                >
                  <span className="mr-1.5 text-[#5865F2]">{sec.index}</span>
                  {sec.label}
                </a>
              ))}
            </nav>

            <div className="flex items-center gap-2.5">
              <a
                href={REPO_URL}
                target="_blank"
                rel="noreferrer"
                className="inline-flex min-h-[40px] items-center gap-2 border border-[#242733] bg-[#0A0B0F] px-3.5 py-2 font-mono text-xs text-white/85 transition-colors hover:border-[#5865F2] hover:text-white"
              >
                <Github className="h-3.5 w-3.5" />
                <span className="hidden sm:inline">GitHub</span>
                <ArrowUpRight className="h-3 w-3 text-white/50" />
              </a>
            </div>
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
            {/* Top subtle blurple radial wash */}
            <div
              aria-hidden="true"
              className="pointer-events-none absolute top-0 left-1/2 h-[320px] w-[720px] -translate-x-1/2 bg-[radial-gradient(ellipse_at_top,rgba(88,101,242,0.16),transparent_70%)]"
            />

            <div className="relative grid divide-y divide-[#1D2029] lg:grid-cols-[0.95fr_1.05fr] lg:divide-x lg:divide-y-0">
              {/* Left Column: Headline, Cycling HUD Readout, Copyable One-Liner */}
              <div className="flex min-w-0 flex-col justify-between p-5 md:p-8 lg:p-10">
                <div>
                  <div className="mb-6 flex flex-wrap items-center gap-3 font-mono text-xs text-white/60">
                    <span className="inline-flex h-6 items-center border border-[#5865F2]/60 bg-[#5865F2]/15 px-2 font-semibold text-[#7983F5]">
                      01
                    </span>
                    <span className="uppercase">Windows 10 / 11</span>
                    <span className="text-white/25">/</span>
                    <span className="uppercase">PowerShell 5.1 &amp; 7+</span>
                  </div>

                  <motion.h1
                    initial={{ opacity: 0, y: 14 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
                    className="text-4xl leading-[1.08] font-medium tracking-[-0.035em] text-white sm:text-5xl"
                  >
                    Make official{' '}
                    <span className="chamfer-sm my-1 inline-block border border-[#5865F2] bg-[#5865F2]/12 px-3 py-0.5 text-white">
                      Discord
                    </span>{' '}
                    lighter, without losing animations.
                  </motion.h1>

                  <p className="mt-5 max-w-xl text-base leading-relaxed text-[#A1A6B2]">
                    Run one PowerShell command to open a dark-mode WPF window. Strip unused
                    modules, clear old caches, and optionally patch{' '}
                    <code className="font-mono text-sm text-white">app.asar</code> with
                    OpenAsar while keeping voice, screen share, and Game Activity working.
                  </p>

                  {/* Copyable One-Liner HUD Box */}
                  <div className="relative mt-8 border border-[#242733] bg-black p-4">
                    <CornerBrackets active />
                    <div className="mb-2 flex items-center justify-between font-mono text-[10px] tracking-wider text-white/45 uppercase">
                      <span>PowerShell (no admin needed)</span>
                      <span className="text-[#7983F5]">Pure ASCII / Zero .exe</span>
                    </div>
                    <code className="block overflow-x-auto pb-1 font-mono text-xs leading-relaxed whitespace-nowrap text-white">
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
                        className="inline-flex min-h-[44px] items-center gap-1.5 border border-[#242733] bg-[#0B0D13] px-4 py-2 font-mono text-xs tracking-wider text-white/80 uppercase transition-colors hover:border-white/50 hover:text-white"
                      >
                        <span>Inspect patch.ps1</span>
                        <ArrowUpRight className="h-3.5 w-3.5" />
                      </a>
                    </div>
                  </div>
                </div>

                {/* Auto-cycling HUD Status Panel (ChainGPT prompt readout pattern) */}
                <div className="mt-8 border-t border-[#1D2029] pt-6">
                  <div className="mb-2 flex items-center justify-between font-mono text-[11px] text-white/45">
                    <span>VERIFIED LOCAL RUN METRICS</span>
                    <div className="flex items-center gap-1.5">
                      {HUD_METRICS.map((m, idx) => (
                        <button
                          key={m.tag}
                          type="button"
                          aria-label={`Show metric ${m.tag}`}
                          onClick={() => setMetricIndex(idx)}
                          className={`h-1.5 cursor-pointer transition-all ${
                            idx === metricIndex
                              ? 'w-6 bg-[#5865F2]'
                              : 'w-2 bg-white/25 hover:bg-white/50'
                          }`}
                        />
                      ))}
                    </div>
                  </div>

                  <div className="min-h-[68px]">
                    <AnimatePresence mode="wait">
                      <motion.div
                        key={currentMetric.tag}
                        initial={{ opacity: 0, y: 6 }}
                        animate={{ opacity: 1, y: 0 }}
                        exit={{ opacity: 0, y: -6 }}
                        transition={{ duration: 0.24 }}
                      >
                        <div className="flex flex-wrap items-baseline gap-3">
                          <span className="font-mono text-xs text-[#7983F5]">
                            [{currentMetric.tag}]
                          </span>
                          <span className="font-mono text-lg font-semibold text-white">
                            {currentMetric.value}
                          </span>
                        </div>
                        <p className="mt-1 text-xs leading-relaxed text-[#A1A6B2]">
                          {currentMetric.detail}
                        </p>
                      </motion.div>
                    </AnimatePresence>
                  </div>
                </div>
              </div>

              {/* Right Column: Real Interactive WPF Mockup */}
              <div className="flex min-w-0 flex-col justify-center bg-[#040508] p-4 md:p-6 lg:p-7">
                <WpfMockup />
              </div>
            </div>
          </section>

          {/* SECTION 02: Modules */}
          <ModulesSection />

          {/* SECTION 03: Architecture Flow */}
          <ArchitectureFlow />

          {/* SECTION 04: Presets & CLI */}
          <PresetsCliSection />

          {/* SECTION 05: FAQ */}
          <FaqSection />

          {/* Footer */}
          <footer className="bg-[#050608] px-6 py-10 md:px-10">
            <div className="flex flex-col justify-between gap-6 md:flex-row md:items-center">
              <div>
                <div className="font-mono text-sm font-semibold text-white">
                  MakeYourDiscordLight
                </div>
                <p className="mt-1 text-xs text-[#8D93A2]">
                  Open-source under the MIT License. Not affiliated with Discord Inc. OpenAsar by GooseMod.
                </p>
              </div>

              <div className="flex flex-wrap items-center gap-5 font-mono text-xs text-white/65">
                <a
                  href={REPO_URL}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-1 hover:text-white"
                >
                  <span>Repository</span>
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
                  href={`${REPO_URL}/blob/main/tests/smoke.ps1`}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-1 hover:text-white"
                >
                  <span>smoke.ps1</span>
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
