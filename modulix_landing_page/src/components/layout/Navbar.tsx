import { useState, useEffect, useRef } from "react"
import { motion } from "framer-motion"
import { Sun, Moon, Compass, Shield, User, Clock } from "lucide-react"
import { MxMonogram } from "../primitives/MxMonogram"
import { GithubIcon } from "../primitives/GithubIcon"
import { useTheme } from "../../lib/theme"
import { APP_CONSTANTS } from "../../lib/constants"

interface NavbarProps {
  currentRoute: string
  navigate: (route: string) => void
}

export function Navbar({ currentRoute, navigate }: NavbarProps) {
  const { isDark, toggleTheme } = useTheme()
  const [dockVisible, setDockVisible] = useState(true)
  const lastScrollY = useRef(0)

  // Smart auto-tuck bottom dock on scroll down, spring reveal on scroll up
  useEffect(() => {
    const handleScroll = () => {
      const currentScrollY = window.scrollY
      if (currentScrollY < 60) {
        setDockVisible(true)
      } else if (currentScrollY > lastScrollY.current + 8) {
        // Fast scroll down -> hide dock to maximize reading canvas
        setDockVisible(false)
      } else if (currentScrollY < lastScrollY.current - 8) {
        // Scroll up -> reveal dock for instant thumb navigation
        setDockVisible(true)
      }
      lastScrollY.current = currentScrollY
    }

    window.addEventListener("scroll", handleScroll, { passive: true })
    return () => window.removeEventListener("scroll", handleScroll)
  }, [])

  const navItems = [
    { label: "Showcase", shortLabel: "Home", hash: "#/", icon: Compass },
    { label: "Privacy Policy", shortLabel: "Privacy", hash: "#/privacy", icon: Shield },
    { label: "Account Portal", shortLabel: "Account", hash: "#/account", icon: User },
    { label: "Changelog", shortLabel: "Updates", hash: "#/updates", icon: Clock },
  ]

  const handleNavClick = (hash: string) => {
    navigate(hash)
  }

  const isItemActive = (hash: string) => {
    return currentRoute === hash || (hash === "#/" && (currentRoute === "" || currentRoute === "#/"))
  }

  return (
    <>
      {/* ─────────────────────────────────────────────────────────────
          1. TABLET & DESKTOP: Quiet Sticky Header (>= 768px)
         ───────────────────────────────────────────────────────────── */}
      <header className="hidden md:block sticky top-0 z-50 w-full bg-[var(--scaffold-bg)]/92 backdrop-blur-md border-b border-[var(--border-subtle)] select-none">
        <div className="max-w-5xl mx-auto px-8 h-16 flex items-center justify-between gap-6">
          {/* Brand Monogram & Wordmark */}
          <button
            type="button"
            onClick={() => handleNavClick("#/")}
            className="flex items-center gap-2.5 cursor-pointer focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--accent)]/40 rounded-lg py-1"
          >
            <MxMonogram size={22} />
            <span className="font-editorial text-xl font-medium tracking-tight text-[var(--ink-foreground)]">
              Modulix
            </span>
            <span className="font-mono text-xs text-[var(--muted-text)] tabular-nums">
              v{APP_CONSTANTS.version}
            </span>
          </button>

          {/* Center: Quiet Text Navigation */}
          <nav className="flex items-center gap-1" aria-label="Primary">
            {navItems.map((item) => {
              const active = isItemActive(item.hash)
              return (
                <button
                  key={item.label}
                  type="button"
                  onClick={() => handleNavClick(item.hash)}
                  className={`relative px-3 py-2 rounded-lg text-sm cursor-pointer transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--accent)]/40 ${
                    active
                      ? "text-[var(--ink-foreground)] font-medium bg-[var(--surface-subtle)]"
                      : "text-[var(--muted-text)] hover:text-[var(--ink-foreground)] font-normal"
                  }`}
                >
                  {item.label}
                </button>
              )
            })}
          </nav>

          {/* Right Controls: Theme Toggle & GitHub */}
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={toggleTheme}
              className="w-9 h-9 rounded-lg flex items-center justify-center border border-[var(--border-subtle)] bg-[var(--card-bg)] text-[var(--muted-text)] hover:text-[var(--ink-foreground)] hover:bg-[var(--surface-subtle)] transition-colors duration-150 cursor-pointer focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--accent)]/40"
              title="Toggle Daylight / Midnight Theme"
              aria-label="Toggle Daylight / Midnight Theme"
            >
              {isDark ? <Sun size={16} strokeWidth={1.5} /> : <Moon size={16} strokeWidth={1.5} />}
            </button>

            <a
              href={APP_CONSTANTS.githubRepoUrl}
              target="_blank"
              rel="noreferrer"
              className="h-9 px-3 rounded-lg border border-[var(--border-subtle)] bg-[var(--card-bg)] text-sm font-normal text-[var(--ink-foreground)] hover:bg-[var(--surface-subtle)] transition-colors duration-150 flex items-center gap-2 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--accent)]/40"
            >
              <GithubIcon size={15} />
              <span className="hidden lg:inline">GitHub</span>
            </a>
          </div>
        </div>
      </header>

      {/* ─────────────────────────────────────────────────────────────
          2. MOBILE: Quiet Top Brand Bar (< 768px)
         ───────────────────────────────────────────────────────────── */}
      <header className="md:hidden sticky top-0 z-40 bg-[var(--scaffold-bg)]/92 backdrop-blur-md border-b border-[var(--border-subtle)] px-4 h-14 flex items-center justify-between select-none">
        <button
          type="button"
          onClick={() => handleNavClick("#/")}
          className="flex items-center gap-2 cursor-pointer"
        >
          <MxMonogram size={20} />
          <span className="font-editorial text-lg font-medium tracking-tight text-[var(--ink-foreground)]">
            Modulix
          </span>
        </button>

        <div className="flex items-center gap-3">
          <span className="font-mono text-xs text-[var(--muted-text)] tabular-nums">
            v{APP_CONSTANTS.version}
          </span>
          <a
            href={APP_CONSTANTS.githubRepoUrl}
            target="_blank"
            rel="noreferrer"
            title="GitHub Repository"
            aria-label="GitHub Repository"
            className="w-8 h-8 rounded-lg flex items-center justify-center border border-[var(--border-subtle)] bg-[var(--card-bg)] text-[var(--ink-foreground)]"
          >
            <GithubIcon size={15} />
          </a>
        </div>
      </header>

      {/* ─────────────────────────────────────────────────────────────
          3. MOBILE: Bottom Navigation Dock (< 768px)
         ───────────────────────────────────────────────────────────── */}
      <motion.nav
        initial={{ y: 72, opacity: 0 }}
        animate={{
          y: dockVisible ? 0 : 72,
          opacity: dockVisible ? 1 : 0,
        }}
        transition={{ duration: 0.22, ease: [0.22, 1, 0.36, 1] }}
        aria-label="Mobile"
        className="fixed bottom-4 inset-x-0 mx-auto w-fit z-50 md:hidden select-none px-4"
      >
        <div className="rounded-2xl border border-[var(--border-subtle)] bg-[var(--card-bg)]/95 backdrop-blur-md shadow-[0_8px_24px_rgba(0,0,0,0.08)] p-1 flex items-center gap-1 transition-colors">
          {navItems.map((item) => {
            const active = isItemActive(item.hash)
            const Icon = item.icon
            return (
              <button
                key={item.label}
                type="button"
                onClick={() => handleNavClick(item.hash)}
                className={`relative flex flex-col items-center justify-center px-3 py-2 rounded-xl cursor-pointer focus-visible:outline-none transition-colors duration-150 ${
                  active
                    ? "bg-[var(--surface-subtle)] text-[var(--ink-foreground)]"
                    : "text-[var(--muted-text)]"
                }`}
              >
                <Icon
                  size={16}
                  strokeWidth={1.5}
                  className={active ? "text-[var(--accent)]" : "text-[var(--muted-text)]"}
                />
                <span className="text-[11px] font-normal mt-0.5 leading-tight">
                  {item.shortLabel}
                </span>
              </button>
            )
          })}

          <div className="w-px h-6 bg-[var(--border-subtle)] mx-1" />

          <button
            type="button"
            onClick={toggleTheme}
            className="p-2.5 rounded-xl text-[var(--muted-text)] hover:text-[var(--ink-foreground)] cursor-pointer focus-visible:outline-none"
            title="Toggle Theme"
            aria-label="Toggle Theme"
          >
            {isDark ? <Sun size={16} strokeWidth={1.5} /> : <Moon size={16} strokeWidth={1.5} />}
          </button>
        </div>
      </motion.nav>
    </>
  )
}
