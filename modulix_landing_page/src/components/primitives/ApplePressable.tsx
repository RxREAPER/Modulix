import { ReactNode } from "react"
import { motion, HTMLMotionProps } from "framer-motion"
import { cn } from "../../lib/cn"

interface ApplePressableProps extends HTMLMotionProps<"button"> {
  children: ReactNode
  scale?: number
  className?: string
  onClick?: () => void
  disabled?: boolean
}

export function ApplePressable({
  children,
  scale = 0.98,
  className,
  onClick,
  disabled,
  ...props
}: ApplePressableProps) {
  return (
    <motion.button
      type="button"
      whileTap={disabled ? undefined : { scale }}
      transition={{ duration: 0.14, ease: [0.22, 1, 0.36, 1] }}
      onClick={disabled ? undefined : onClick}
      disabled={disabled}
      className={cn(
        "cursor-pointer select-none outline-none focus-visible:ring-2 focus-visible:ring-[var(--accent)]/40 focus-visible:ring-offset-2 focus-visible:ring-offset-[var(--scaffold-bg)] inline-flex items-center justify-center transition-[opacity,background-color,border-color,color] duration-150 active:opacity-90 disabled:opacity-50 disabled:cursor-not-allowed",
        className
      )}
      {...props}
    >
      {children}
    </motion.button>
  )
}
