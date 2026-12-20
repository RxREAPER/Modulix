import { useTheme } from "../../../lib/theme"

export function TraditionalNotepadHeader() {
  const { isDark } = useTheme()

  return (
    <div className="relative w-full -mt-6 sm:-mt-8 -mx-6 sm:-mx-8 mb-5 select-none">
      {/* ── TOP BINDING STRIP (Classic cloth/leatherette tape) ── */}
      <div
        className={`w-[calc(100%+3rem)] sm:w-[calc(100%+4rem)] h-10 rounded-t-2xl px-6 flex items-center justify-between border-b ${
          isDark
            ? "bg-[#1C1D21] border-[#2A2B30] text-slate-400"
            : "bg-[#2A2D34] border-[#1F2228] text-amber-100/80"
        } shadow-inner`}
      >
        {/* Left Staple */}
        <div className="w-5 h-2 rounded-sm bg-[#8A847A] dark:bg-[#525866]" />

        {/* Quiet Binding Label */}
        <span className="font-mono text-xs opacity-80 font-normal">
          Modulix · Clinical memo pad
        </span>

        {/* Right Staple */}
        <div className="w-5 h-2 rounded-sm bg-[#8A847A] dark:bg-[#525866]" />
      </div>

      {/* ── PERFORATED TEAR LINE ── */}
      <div className="relative w-[calc(100%+3rem)] sm:w-[calc(100%+4rem)] h-3 flex items-center justify-between px-2 overflow-hidden">
        {/* Left notch cut */}
        <div className="w-2.5 h-2.5 rounded-full -ml-1.5 bg-[var(--scaffold-bg)]" />
        {/* Dotted perforation */}
        <div className="flex-1 border-b-[1.5px] border-dashed border-black/[0.15] dark:border-white/[0.15] mx-2" />
        {/* Right notch cut */}
        <div className="w-2.5 h-2.5 rounded-full -mr-1.5 bg-[var(--scaffold-bg)]" />
      </div>
    </div>
  )
}
