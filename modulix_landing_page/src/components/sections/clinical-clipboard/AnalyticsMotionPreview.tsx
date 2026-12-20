import { motion } from "framer-motion"
import { useTheme } from "../../../lib/theme"

export function AnalyticsMotionPreview() {
  const { isDark } = useTheme()

  // 24 hours of chronotype activity density
  const hourlyIntensity = [
    0.1, 0.05, 0.0, 0.0, 0.0, 0.15, 0.45, 0.7, 0.85, 0.9, 0.75, 0.6,
    0.4, 0.35, 0.5, 0.65, 0.8, 0.95, 0.85, 0.9, 0.65, 0.4, 0.25, 0.15,
  ]

  return (
    <div className="w-full max-w-md mx-auto py-3 select-none space-y-3">
      {/* 24-Hour Chronotype Heat Strip */}
      <div className="p-3.5 rounded-xl border border-[var(--border-subtle)] bg-[var(--surface-subtle)]">
        <div className="flex items-center justify-between text-[11px] font-mono text-[var(--muted-text)] mb-2">
          <span>00:00</span>
          <span>06:00</span>
          <span>12:00</span>
          <span>18:00</span>
          <span>24:00</span>
        </div>

        {/* Dynamic Vertical Wave Bars (GPU scaleY transform) */}
        <div className="h-14 flex items-end gap-1">
          {hourlyIntensity.map((val, idx) => (
            <motion.div
              key={idx}
              className="flex-1 rounded-sm origin-bottom"
              style={{
                height: `${Math.max(val * 100, 10)}%`,
                backgroundColor:
                  val > 0.7
                    ? "var(--accent)"
                    : isDark
                    ? `rgba(238,240,245,${val * 0.45 + 0.1})`
                    : `rgba(31,27,22,${val * 0.42 + 0.08})`,
              }}
              initial={{ scaleY: 0.15 }}
              animate={{ scaleY: 1 }}
              transition={{
                duration: 0.45,
                delay: idx * 0.015,
                ease: [0.22, 1, 0.36, 1],
              }}
            />
          ))}
        </div>
      </div>

      <div className="flex items-center justify-between text-xs font-mono px-1 tabular-nums">
        <span className="text-[var(--muted-text)]">24h study distribution</span>
        <span className="text-[var(--ink-foreground)] font-medium">Peak 18:00–21:00</span>
      </div>
    </div>
  )
}
