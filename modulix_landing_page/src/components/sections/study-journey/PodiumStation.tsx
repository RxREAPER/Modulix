import { motion } from "framer-motion"
import { Star } from "lucide-react"
import { useTheme } from "../../../lib/theme"

interface StationProps {
  isActive: boolean
}

export function PodiumStation({ isActive }: StationProps) {
  const { isDark } = useTheme()

  return (
    <div className="w-full flex items-center justify-center select-none">
      {/* ── Minimalist Podium Stage (Zero Tags, Zero Badges, Zero Buttons) ── */}
      <motion.div
        layout
        className={`w-full max-w-md rounded-2xl border p-6 transition-colors relative overflow-hidden flex flex-col items-center justify-center ${
          isDark
            ? "bg-[#11141C] border-white/[0.08]"
            : "bg-[#FDFBF7] border-[#E4DDD0] shadow-[0_1px_2px_rgba(31,27,22,0.05)]"
        }`}
      >
        {/* ── Top 3 Floor-Grounded Monolith Bars ── */}
        <div className="flex items-end justify-center gap-2.5 w-full h-44 pt-2 px-1">
          {/* Rank 2 */}
          <div className="flex-1 flex flex-col items-center">
            <div className="w-7 h-7 rounded-full border border-[var(--border-subtle)] bg-[var(--surface-subtle)] text-xs font-medium font-mono flex items-center justify-center text-[var(--ink-secondary)] mb-1">
              RP
            </div>
            <div className="text-xs font-medium text-[var(--ink-foreground)] leading-tight truncate max-w-[72px]">
              Dr. Patel
            </div>
            <span className="mt-1 px-1.5 py-0.5 rounded border border-[var(--border-subtle)] bg-[var(--surface-subtle)] text-[10px] font-medium text-[var(--muted-text)] leading-none">
              3rd Yr
            </span>
            <div className="text-xs font-mono text-[var(--muted-text)] tabular-nums mt-1 mb-2">
              4h 15m
            </div>
            <motion.div
              animate={{ scaleY: isActive ? 1 : 0.45 }}
              transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
              style={{ height: 60, transformOrigin: "bottom" }}
              className="w-full rounded-t-xl bg-[var(--surface-subtle)] border-t-2 border-[var(--border-subtle)] flex flex-col items-center justify-center font-mono text-[var(--muted-text)] tabular-nums"
            >
              <span className="text-base font-bold leading-none">2</span>
              <span className="text-[9px] tracking-wider opacity-70 mt-0.5">2ND</span>
            </motion.div>
          </div>

          {/* Rank 1 */}
          <div className="flex-1 flex flex-col items-center relative">
            <motion.div
              animate={{ y: isActive ? 0 : 4 }}
              transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
              className="w-8 h-8 rounded-full bg-[var(--accent)] text-[var(--accent-ink)] flex items-center justify-center mb-1 z-10"
            >
              <Star size={14} strokeWidth={1.5} />
            </motion.div>

            <div className="text-xs font-medium text-[var(--accent)] leading-tight truncate max-w-[72px]">
              Dr. You
            </div>
            <span className="mt-1 px-1.5 py-0.5 rounded border border-[var(--accent)]/30 bg-[var(--accent-subtle)] text-[10px] font-medium text-[var(--accent)] leading-none">
              Final Yr
            </span>
            <div className="text-xs font-mono text-[var(--muted-text)] tabular-nums mt-1 mb-2">
              5h 40m
            </div>

            <motion.div
              animate={{ scaleY: isActive ? 1 : 0.45 }}
              transition={{ duration: 0.5, ease: [0.22, 1, 0.36, 1] }}
              style={{ height: 86, transformOrigin: "bottom" }}
              className="w-full rounded-t-xl bg-[var(--accent-subtle)] border-t-2 border-[var(--accent)] flex flex-col items-center justify-center font-mono text-[var(--accent)] tabular-nums"
            >
              <span className="text-xl font-bold leading-none">1</span>
              <span className="text-[9px] tracking-wider opacity-75 mt-0.5">1ST</span>
            </motion.div>
          </div>

          {/* Rank 3 */}
          <div className="flex-1 flex flex-col items-center">
            <div className="w-7 h-7 rounded-full border border-[var(--border-subtle)] bg-[var(--surface-subtle)] text-xs font-medium font-mono flex items-center justify-center text-[var(--ink-secondary)] mb-1">
              KI
            </div>
            <div className="text-xs font-medium text-[var(--ink-foreground)] leading-tight truncate max-w-[72px]">
              Dr. Iyer
            </div>
            <span className="mt-1 px-1.5 py-0.5 rounded border border-[var(--border-subtle)] bg-[var(--surface-subtle)] text-[10px] font-medium text-[var(--muted-text)] leading-none">
              Intern
            </span>
            <div className="text-xs font-mono text-[var(--muted-text)] tabular-nums mt-1 mb-2">
              3h 50m
            </div>
            <motion.div
              animate={{ scaleY: isActive ? 1 : 0.45 }}
              transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
              style={{ height: 46, transformOrigin: "bottom" }}
              className="w-full rounded-t-xl bg-[var(--surface-subtle)] border-t-2 border-[var(--border-subtle)] flex flex-col items-center justify-center font-mono text-[var(--muted-text)] tabular-nums"
            >
              <span className="text-sm font-bold leading-none">3</span>
              <span className="text-[9px] tracking-wider opacity-70 mt-0.5">3RD</span>
            </motion.div>
          </div>
        </div>
      </motion.div>
    </div>
  )
}
