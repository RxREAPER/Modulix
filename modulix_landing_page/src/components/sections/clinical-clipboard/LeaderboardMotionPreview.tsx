import { motion } from "framer-motion"
import { useTheme } from "../../../lib/theme"

export function LeaderboardMotionPreview() {
  const { isDark } = useTheme()

  const podiumData = [
    {
      rank: 2,
      ordinal: "2ND",
      name: "Dr. Patel",
      year: "3rd Yr",
      initial: "P",
      time: "8h 45m",
      height: 70,
      bg: isDark ? "#1A1E28" : "#EFE9DF",
      borderColor: isDark ? "rgba(238,240,245,0.14)" : "rgba(31,27,22,0.14)",
      textColor: "var(--ink-secondary)",
      delay: 0.12,
    },
    {
      rank: 1,
      ordinal: "1ST",
      name: "Dr. Sharma",
      year: "Final Yr",
      initial: "S",
      time: "9h 12m",
      height: 94,
      bg: "var(--accent-subtle)",
      borderColor: "var(--accent)",
      textColor: "var(--accent)",
      delay: 0.04,
    },
    {
      rank: 3,
      ordinal: "3RD",
      name: "Dr. Sen",
      year: "Intern",
      initial: "S",
      time: "7h 30m",
      height: 54,
      bg: isDark ? "#141720" : "#F3EFE7",
      borderColor: isDark ? "rgba(238,240,245,0.10)" : "rgba(31,27,22,0.10)",
      textColor: "var(--muted-text)",
      delay: 0.2,
    },
  ]

  return (
    <div className="w-full max-w-sm mx-auto pt-4 select-none flex items-end justify-center gap-2.5">
      {podiumData.map((item) => (
        <div key={item.rank} className="flex-1 flex flex-col items-center">
          {/* Avatar Ring */}
          <div
            className="w-10 h-10 rounded-full flex items-center justify-center font-editorial font-medium text-sm mb-1.5 border"
            style={{
              borderColor: item.borderColor,
              backgroundColor: isDark ? "#11141C" : "#FDFBF7",
              color: item.rank === 1 ? "var(--accent)" : "var(--ink-foreground)",
            }}
          >
            {item.initial}
          </div>

          <div className="text-center mb-2 flex flex-col items-center">
            <div className="text-xs font-medium text-[var(--ink-foreground)] leading-tight">
              {item.name}
            </div>
            <span className="mt-1 px-1.5 py-0.5 rounded border border-[var(--border-subtle)] bg-[var(--surface-subtle)] text-[10px] font-medium text-[var(--muted-text)] leading-none">
              {item.year}
            </span>
            <div className="text-xs font-mono text-[var(--muted-text)] tabular-nums mt-1">
              {item.time}
            </div>
          </div>

          {/* Floor-Grounded Monolith Bar */}
          <motion.div
            initial={{ scaleY: 0, opacity: 0 }}
            animate={{ scaleY: 1, opacity: 1 }}
            transition={{
              duration: 0.5,
              delay: item.delay,
              ease: [0.22, 1, 0.36, 1],
            }}
            style={{
              height: item.height,
              backgroundColor: item.bg,
              borderTop: `2.5px solid ${item.borderColor}`,
              color: item.textColor,
              transformOrigin: "bottom",
            }}
            className="w-full rounded-t-xl flex flex-col items-center justify-center tabular-nums font-mono"
          >
            <span className="text-lg font-bold leading-none">{item.rank}</span>
            <span className="text-[9px] tracking-wider opacity-75 mt-0.5">
              {item.ordinal}
            </span>
          </motion.div>
        </div>
      ))}
    </div>
  )
}
