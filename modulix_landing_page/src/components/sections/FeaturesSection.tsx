import { useRef } from "react"
import { motion, useScroll, useTransform } from "framer-motion"
import { useTheme } from "../../lib/theme"
import { SpiralSpringBinding } from "./clinical-clipboard/SpiralSpringBinding"
import { TaskMotionPreview } from "./clinical-clipboard/TaskMotionPreview"
import { FlipClockMotionPreview } from "./clinical-clipboard/FlipClockMotionPreview"
import { LeaderboardMotionPreview } from "./clinical-clipboard/LeaderboardMotionPreview"
import { AnalyticsMotionPreview } from "./clinical-clipboard/AnalyticsMotionPreview"
import { SyllabusMotionPreview } from "./clinical-clipboard/SyllabusMotionPreview"
import { ThemesMotionPreview } from "./clinical-clipboard/ThemesMotionPreview"

interface SheetItem {
  number: string
  title: string
  description: string
  motionComponent: JSX.Element
  nextCue: string
}

function NotepadCard({
  sheet,
  index,
  total,
}: {
  sheet: SheetItem
  index: number
  total: number
}) {
  const { isDark } = useTheme()
  const cardTrackRef = useRef<HTMLDivElement>(null)

  // Track scroll through this card's section
  const { scrollYProgress } = useScroll({
    target: cardTrackRef,
    offset: ["start start", "end start"],
  })

  // When the next card glides over this one, subtly scale down and dim
  const scale = useTransform(scrollYProgress, [0, 1], [1, 0.94])
  const opacity = useTransform(scrollYProgress, [0, 0.85], [1, 0.5])
  // Page curl / flip upwards around top spiral spring
  const rotateX = useTransform(scrollYProgress, [0, 1], [0, -18])
  const y = useTransform(scrollYProgress, [0, 1], [0, -28])

  return (
    <div
      ref={cardTrackRef}
      className={`relative w-full ${
        index === total - 1 ? "min-h-[70vh] sm:min-h-[75vh]" : "min-h-[85vh] sm:min-h-[92vh]"
      }`}
      style={{ perspective: 1200 }}
    >
      <motion.div
        style={{
          scale,
          opacity,
          rotateX,
          y,
          zIndex: 10 + index,
          transformOrigin: "top center",
          transformStyle: "preserve-3d",
        }}
        className={`sticky top-24 sm:top-28 w-full max-w-lg mx-auto rounded-2xl p-6 sm:p-8 border overflow-hidden transition-colors ${
          isDark
            ? "bg-[#11141C] border-white/[0.08] text-[#EEF0F5]"
            : "bg-[#FDFBF7] border-[#E4DDD0] text-[#1F1B16] shadow-[0_8px_24px_rgba(31,27,22,0.06)]"
        }`}
      >
        {/* Paper Ruled Background Lines */}
        <div
          className="absolute inset-0 pointer-events-none"
          style={{
            backgroundImage: isDark
              ? "repeating-linear-gradient(transparent, transparent 31px, rgba(238,240,245,0.02) 31px, rgba(238,240,245,0.02) 32px)"
              : "repeating-linear-gradient(transparent, transparent 31px, rgba(31,27,22,0.03) 31px, rgba(31,27,22,0.03) 32px)",
          }}
        />

        {/* Signature Doctor Pad Vertical Margin Line */}
        <div
          className="absolute left-8 sm:left-12 top-0 bottom-0 w-px pointer-events-none"
          style={{ backgroundColor: "var(--margin-line)" }}
        />

        {/* Realistic Coiled Spiral Springs & Punched Tear Holes */}
        <SpiralSpringBinding />

        {/* Folio Text Content */}
        <div className="text-center space-y-2 mb-4 relative z-10">
          <span className="font-mono text-xs text-[var(--muted-text)] tabular-nums">
            {sheet.number} / 06
          </span>
          <h3 className="font-editorial text-2xl sm:text-3xl font-medium tracking-[-0.015em] leading-tight text-[var(--ink-foreground)]">
            {sheet.title}
          </h3>
          <p className="text-sm text-[var(--ink-secondary)] font-normal leading-relaxed max-w-md mx-auto">
            {sheet.description}
          </p>
        </div>

        {/* Dedicated Motion Component */}
        <div className="my-4 relative z-10">
          {sheet.motionComponent}
        </div>

        {/* Bottom Folio Stamp */}
        <div className="mt-4 pt-3 border-t border-[var(--border-subtle)] flex items-center justify-between text-xs font-mono text-[var(--muted-text)] relative z-10 tabular-nums">
          <span>{sheet.nextCue}</span>
          <span>Folio {sheet.number}</span>
        </div>
      </motion.div>
    </div>
  )
}

export function FeaturesSection() {
  const sheets: SheetItem[] = [
    {
      number: "01",
      title: "Tasks with projects and module presets",
      description:
        "Plan daily tasks across individual to-dos and custom projects with subject and unit presets, keeping study blocks structured.",
      motionComponent: <TaskMotionPreview />,
      nextCue: "Next: Timer",
    },
    {
      number: "02",
      title: "Focus and Pomodoro timer",
      description:
        "A customizable focus timer with ambient sounds, Pomodoro intervals, and a fullscreen flip clock.",
      motionComponent: <FlipClockMotionPreview />,
      nextCue: "Next: Leaderboard",
    },
    {
      number: "03",
      title: "Leaderboard",
      description:
        "Track study consistency alongside fellow MBBS peers with year tags and a floor-grounded podium across daily, weekly, monthly, and all-time standings.",
      motionComponent: <LeaderboardMotionPreview />,
      nextCue: "Next: Analytics",
    },
    {
      number: "04",
      title: "Analytics",
      description:
        "Animated daily bars, 24h study rhythm, rest-day-aware heatmaps, and dedicated Focus, Projects, and Tasks insights computed locally.",
      motionComponent: <AnalyticsMotionPreview />,
      nextCue: "Next: Syllabus",
    },
    {
      number: "05",
      title: "Preloaded medical syllabus",
      description:
        "Track preparation across a preloaded standard syllabus covering latest and previous editions—video lectures, Q-Banks, and clinical modules.",
      motionComponent: <SyllabusMotionPreview />,
      nextCue: "Next: Themes",
    },
    {
      number: "06",
      title: "Themes",
      description:
        "Curated palettes designed for bright daytime desks and late-night hospital shifts.",
      motionComponent: <ThemesMotionPreview />,
      nextCue: "End of folio",
    },
  ]

  return (
    <section className="py-20 border-t border-[var(--border-subtle)] select-none">
      {/* ── Section Title ── */}
      <div className="mb-16 text-center max-w-xl mx-auto space-y-2">
        <span className="font-mono text-xs text-[var(--muted-text)]">
          Feature suite
        </span>
        <h2 className="font-editorial text-3xl sm:text-4xl font-medium tracking-[-0.015em] text-[var(--ink-foreground)]">
          Clinical architecture
        </h2>
        <p className="text-sm sm:text-base text-[var(--ink-secondary)] font-normal leading-relaxed">
          Six rounding memo sheets stacked in vertical study flow
        </p>
      </div>

      {/* ── Vertical Stacking Notepad Track ── */}
      <div className="relative w-full max-w-lg mx-auto">
        {sheets.map((sheet, index) => (
          <NotepadCard
            key={sheet.number}
            sheet={sheet}
            index={index}
            total={sheets.length}
          />
        ))}
      </div>
    </section>
  )
}
