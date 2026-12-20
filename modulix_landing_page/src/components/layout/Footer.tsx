import { MxMonogram } from "../primitives/MxMonogram"
import { HairlineDivider } from "../primitives/HairlineDivider"
import { APP_CONSTANTS } from "../../lib/constants"

interface FooterProps {
  navigate: (route: string) => void
}

export function Footer({ navigate }: FooterProps) {
  return (
    <footer className="w-full max-w-5xl mx-auto px-4 sm:px-8 pt-16 pb-28 md:pb-16 mt-12 text-[var(--ink-foreground)]">
      <HairlineDivider />

      <div className="pt-8 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-6">
        <div className="flex items-center gap-3">
          <MxMonogram size={24} />
          <div>
            <span className="font-editorial text-lg font-medium">Modulix</span>
            <p className="text-xs text-[var(--muted-text)] leading-relaxed mt-0.5">
              Offline-first study planner for medical doctors and students
            </p>
          </div>
        </div>

        {/* Links Navigation */}
        <div className="flex flex-wrap items-center gap-x-6 gap-y-2 text-xs font-normal text-[var(--muted-text)]">
          <button
            onClick={() => navigate("#/")}
            className="hover:text-[var(--ink-foreground)] transition-colors cursor-pointer"
          >
            Features
          </button>
          <button
            onClick={() => navigate("#/privacy")}
            className="hover:text-[var(--ink-foreground)] transition-colors cursor-pointer"
          >
            Privacy policy
          </button>
          <button
            onClick={() => navigate("#/terms")}
            className="hover:text-[var(--ink-foreground)] transition-colors cursor-pointer"
          >
            Terms of service
          </button>
          <button
            onClick={() => navigate("#/copyright")}
            className="hover:text-[var(--ink-foreground)] transition-colors cursor-pointer"
          >
            Copyright
          </button>
          <button
            onClick={() => navigate("#/account")}
            className="hover:text-[var(--ink-foreground)] transition-colors cursor-pointer"
          >
            Account & data
          </button>
          <button
            onClick={() => navigate("#/updates")}
            className="hover:text-[var(--ink-foreground)] transition-colors cursor-pointer"
          >
            Changelog
          </button>
          <a
            href={APP_CONSTANTS.githubRepoUrl}
            target="_blank"
            rel="noreferrer"
            className="hover:text-[var(--ink-foreground)] transition-colors inline-flex items-center gap-1"
          >
            GitHub
          </a>
        </div>
      </div>

      <div className="mt-8 pt-4 border-t border-[var(--border-subtle)] flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 text-xs text-[var(--muted-text)] tabular-nums">
        <div>
          © {new Date().getFullYear()} Modulix (RxREAPER). Independent personal study companion.
        </div>
        <div className="flex items-center gap-3 font-mono text-xs">
          <span className="inline-flex items-center gap-2">
            <span className="w-1.5 h-1.5 rounded-full bg-[#16A34A] dark:bg-[#4CC38A]" />
            <span>Supabase sync optional</span>
          </span>
          <span aria-hidden="true">·</span>
          <span>Android v{APP_CONSTANTS.version}</span>
        </div>
      </div>
    </footer>
  )
}
