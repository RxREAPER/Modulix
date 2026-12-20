import { useState, useEffect } from "react"
import { motion, AnimatePresence } from "framer-motion"
import { CheckSquare, BookOpen, Clock, BarChart3, Trophy } from "lucide-react"
import { useTheme } from "../../../lib/theme"
import { TaskStation } from "./TaskStation"
import { TopicStation } from "./TopicStation"
import { TimerStation } from "./TimerStation"
import { AnalyticsStation } from "./AnalyticsStation"
import { PodiumStation } from "./PodiumStation"

export function StudyJourneySection() {
  const { isDark } = useTheme()
  const [activeStep, setActiveStep] = useState(0)

  // Auto-play kinetic flow cycle by default
  useEffect(() => {
    const interval = setInterval(() => {
      setActiveStep((prev) => (prev + 1) % 5)
    }, 4000)
    return () => clearInterval(interval)
  }, [activeStep])

  const steps = [
    {
      id: "task",
      number: "01",
      icon: CheckSquare,
      title: "Daily Desk",
      headline: "Daily Desk",
      description: "Capture study to-dos with ink and clean paper aesthetics.",
      component: <TaskStation isActive={activeStep === 0} />,
    },
    {
      id: "topic",
      number: "02",
      icon: BookOpen,
      title: "Curriculum",
      headline: "Curriculum",
      description: "Align daily focus blocks with 19 MBBS subjects.",
      component: <TopicStation isActive={activeStep === 1} />,
    },
    {
      id: "timer",
      number: "03",
      icon: Clock,
      title: "Focus Timer",
      headline: "Focus Timer",
      description: "Deep work with split-flap mechanics and procedural rain audio.",
      component: <TimerStation isActive={activeStep === 2} />,
    },
    {
      id: "analytics",
      number: "04",
      icon: BarChart3,
      title: "Analytics",
      headline: "Analytics",
      description: "Automatic local aggregation of focus hours and study streaks.",
      component: <AnalyticsStation isActive={activeStep === 3} />,
    },
    {
      id: "leaderboard",
      number: "05",
      icon: Trophy,
      title: "Leaderboard",
      headline: "Leaderboard",
      description: "Verified study hours reflected on the daily clinical podium.",
      component: <PodiumStation isActive={activeStep === 4} />,
    },
  ]

  return (
    <section className="py-16 sm:py-20 border-t border-[var(--border-subtle)] select-none">
      {/* ── Section Title ── */}
      <div className="mb-12 text-center max-w-xl mx-auto space-y-2 px-4">
        <span className="font-mono text-xs text-[var(--muted-text)]">
          Daily loop
        </span>
        <h2 className="font-editorial text-3xl sm:text-4xl font-medium tracking-[-0.015em] text-[var(--ink-foreground)]">
          From study task to focus log
        </h2>
        <p className="text-sm sm:text-base text-[var(--ink-secondary)] font-normal leading-relaxed">
          Five connected stations in the Modulix study timeline
        </p>
      </div>

      {/* ── Interactive 5-Step Pipeline Roadmap Bar ── */}
      <div className="max-w-3xl mx-auto mb-8 px-4">
        <div className="relative flex items-center justify-between">
          {/* Animated Connecting Line (GPU scaleX transform) */}
          <div className="absolute top-1/2 left-4 right-4 -translate-y-1/2 h-px bg-[var(--border-subtle)] z-0">
            <motion.div
              className="h-full w-full bg-[var(--accent)] origin-left"
              animate={{
                scaleX: activeStep / (steps.length - 1),
              }}
              transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
            />
          </div>

          {/* 5 Pipeline Milestone Nodes */}
          {steps.map((st, idx) => {
            const Icon = st.icon
            const isCurrent = activeStep === idx
            const isCompleted = activeStep > idx

            return (
              <button
                key={st.id}
                type="button"
                onClick={() => setActiveStep(idx)}
                className="relative z-10 flex flex-col items-center group cursor-pointer focus-visible:outline-none"
              >
                {/* Node Button Circle */}
                <motion.div
                  animate={{
                    borderColor: isCurrent || isCompleted ? "var(--accent)" : "var(--border-subtle)",
                    backgroundColor: isCurrent ? "var(--accent)" : isDark ? "#11141C" : "#FDFBF7",
                  }}
                  transition={{ duration: 0.2, ease: [0.22, 1, 0.36, 1] }}
                  className="w-10 h-10 rounded-full border flex items-center justify-center transition-colors"
                >
                  <Icon
                    size={16}
                    strokeWidth={1.5}
                    className={
                      isCurrent
                        ? "text-[var(--accent-ink)]"
                        : isCompleted
                        ? "text-[var(--accent)]"
                        : "text-[var(--muted-text)]"
                    }
                  />
                </motion.div>

                {/* Node Step Label */}
                <span
                  className={`mt-2 text-xs hidden sm:block ${
                    isCurrent ? "text-[var(--ink-foreground)] font-medium" : "text-[var(--muted-text)] font-normal"
                  }`}
                >
                  {st.title}
                </span>
              </button>
            )
          })}
        </div>
      </div>

      {/* ── Step Heading & Phase Indicator ── */}
      <div className="max-w-xl mx-auto px-4 mb-4 text-center">
        <div className="flex items-center justify-center gap-2 mb-1">
          <span className="font-mono text-xs text-[var(--accent)] tabular-nums">
            {steps[activeStep].number} / 05
          </span>
          <span className="text-[var(--muted-text)] opacity-50">·</span>
          <span className="text-xs font-medium text-[var(--ink-foreground)]">
            {steps[activeStep].headline}
          </span>
        </div>

        {/* Locked min-height so switching never jumps vertical layout */}
        <div className="h-10 sm:h-8 flex items-center justify-center">
          <p className="text-sm text-[var(--ink-secondary)] font-normal leading-relaxed max-w-md">
            {steps[activeStep].description}
          </p>
        </div>
      </div>

      {/* ── Unboxed Kinetic Showcase Stage (Motion Cards Sit Directly on Canvas) ── */}
      <div className="max-w-xl mx-auto px-4 flex items-center justify-center">
        <div className="w-full min-h-[220px] sm:min-h-[230px] flex items-center justify-center">
          <AnimatePresence mode="wait">
            <motion.div
              key={activeStep}
              initial={{ opacity: 0, y: 8, scale: 0.98 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: -8, scale: 0.98 }}
              transition={{ duration: 0.22, ease: [0.16, 1, 0.3, 1] }}
              className="w-full flex items-center justify-center"
            >
              {steps[activeStep].component}
            </motion.div>
          </AnimatePresence>
        </div>
      </div>
    </section>
  )
}
