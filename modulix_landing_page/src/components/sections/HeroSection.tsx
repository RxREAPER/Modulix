import { Download } from "lucide-react"
import { ApplePressable } from "../primitives/ApplePressable"
import { GithubIcon } from "../primitives/GithubIcon"
import { MedicalHeroIllustration } from "./MedicalHeroIllustration"
import { APP_CONSTANTS } from "../../lib/constants"

export function HeroSection({ navigate }: { navigate: (route: string) => void }) {
  return (
    <section className="relative pt-16 pb-20 sm:pt-20 sm:pb-24 text-center">
      {/* ── Headline & Subhead ── */}
      <div className="max-w-2xl mx-auto space-y-4">
        <h1 className="font-editorial text-4xl sm:text-6xl font-medium tracking-[-0.02em] leading-[1.06] text-[var(--ink-foreground)]">
          A study planner built for medical school
        </h1>
        <p className="text-base sm:text-lg text-[var(--ink-secondary)] font-normal leading-relaxed max-w-xl mx-auto">
          Track 19 MBBS subjects, daily study goals, and focus hours offline. Engineered for University Profs, NEET-PG, INI-CET, and FMGE.
        </p>
      </div>

      {/* ── Hero Clinical Art ── */}
      <div className="my-8 sm:my-12">
        <MedicalHeroIllustration />
      </div>

      {/* ── Actions ── */}
      <div className="flex flex-col sm:flex-row items-center justify-center gap-3">
        <a
          href={APP_CONSTANTS.apkDownloadUrl}
          className="w-full sm:w-auto"
        >
          <ApplePressable className="w-full sm:w-auto h-12 px-5 rounded-lg bg-[var(--accent)] text-[var(--accent-ink)] font-medium text-sm flex items-center justify-center gap-2 hover:opacity-92">
            <Download size={16} strokeWidth={1.5} />
            <span>Download for Android</span>
            <span className="font-mono text-xs opacity-80 tabular-nums">v{APP_CONSTANTS.version}</span>
          </ApplePressable>
        </a>

        <a
          href={APP_CONSTANTS.githubReleaseUrl}
          target="_blank"
          rel="noreferrer"
          className="w-full sm:w-auto"
        >
          <ApplePressable className="w-full sm:w-auto h-12 px-5 rounded-lg border border-[var(--border-subtle)] bg-[var(--card-bg)] text-[var(--ink-foreground)] font-medium text-sm flex items-center justify-center gap-2 hover:bg-[var(--surface-subtle)]">
            <GithubIcon size={16} />
            <span>GitHub release</span>
          </ApplePressable>
        </a>
      </div>

      <p className="mt-4 text-xs text-[var(--muted-text)] leading-relaxed">
        Signed universal APK for Android phones and tablets · Google Play pending review ·{" "}
        <button
          type="button"
          onClick={() => navigate("#/privacy")}
          className="underline underline-offset-4 hover:text-[var(--ink-foreground)] transition-colors cursor-pointer"
        >
          Privacy policy
        </button>
      </p>
    </section>
  )
}
