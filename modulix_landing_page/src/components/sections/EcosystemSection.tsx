import { Database, ShieldCheck, Cpu, Code2 } from "lucide-react"
import { ApplePressable } from "../primitives/ApplePressable"
import { GithubIcon } from "../primitives/GithubIcon"
import { APP_CONSTANTS } from "../../lib/constants"

export function EcosystemSection({ navigate }: { navigate: (route: string) => void }) {
  const credentials = [
    {
      icon: Cpu,
      title: "Offline SQLite Core",
      desc: "Zero network reliance. Study sessions, question tallies, and daily desks live entirely in your device sandbox.",
    },
    {
      icon: ShieldCheck,
      title: "Supabase Row-Level Security",
      desc: "TLS 1.3 encrypted multi-device synchronization governed by strict PostgreSQL RLS rules.",
    },
    {
      icon: Code2,
      title: "MIT Open Source Foundation",
      desc: "Full source code available for peer audit on GitHub. Zero proprietary tracker or advertising SDKs.",
    },
  ]

  return (
    <section className="py-20 sm:py-24 border-t border-[var(--border-subtle)] select-none">
      <div className="flex flex-col md:flex-row items-start md:items-end justify-between gap-6 mb-12">
        <div className="space-y-2">
          <span className="font-mono text-xs text-[var(--muted-text)]">
            Architecture
          </span>
          <h2 className="font-editorial text-3xl sm:text-4xl font-medium tracking-[-0.015em] text-[var(--ink-foreground)]">
            Open source and offline-first
          </h2>
          <p className="text-sm sm:text-base text-[var(--ink-secondary)] font-normal max-w-xl leading-relaxed">
            Study history stays local in SQLite, with optional Supabase sync when you want backup across devices.
          </p>
        </div>

        <div className="flex items-center gap-3 shrink-0">
          <a
            href={APP_CONSTANTS.githubRepoUrl}
            target="_blank"
            rel="noreferrer"
          >
            <ApplePressable className="h-10 px-4 rounded-lg border border-[var(--border-subtle)] bg-[var(--card-bg)] text-sm font-medium flex items-center gap-2 text-[var(--ink-foreground)] hover:bg-[var(--surface-subtle)]">
              <GithubIcon size={15} />
              <span>GitHub repo</span>
            </ApplePressable>
          </a>

          <ApplePressable
            onClick={() => navigate("#/account")}
            className="h-10 px-4 rounded-lg bg-[var(--accent)] text-[var(--accent-ink)] text-sm font-medium flex items-center gap-2 hover:opacity-92"
          >
            <Database size={15} strokeWidth={1.5} />
            <span>Manage cloud data</span>
          </ApplePressable>
        </div>
      </div>

      {/* Asymmetric Infrastructure Grid: 1 Primary Pillar + 2 Stacked */}
      <div className="grid grid-cols-1 md:grid-cols-12 gap-4">
        <div className="md:col-span-7 p-6 sm:p-8 rounded-2xl border border-[var(--border-subtle)] bg-[var(--card-bg)] flex flex-col justify-between gap-8">
          <div className="flex items-center justify-between">
            <Cpu size={18} strokeWidth={1.5} className="text-[var(--muted-text)]" />
            <span className="font-mono text-xs text-[var(--muted-text)] tabular-nums">01</span>
          </div>
          <div className="space-y-2">
            <h3 className="font-editorial text-2xl font-medium text-[var(--ink-foreground)]">
              {credentials[0].title}
            </h3>
            <p className="text-sm text-[var(--ink-secondary)] leading-relaxed max-w-md">
              {credentials[0].desc}
            </p>
          </div>
        </div>

        <div className="md:col-span-5 flex flex-col gap-4">
          {credentials.slice(1).map((cred, idx) => {
            const Icon = cred.icon
            return (
              <div
                key={cred.title}
                className="flex-1 p-6 rounded-2xl border border-[var(--border-subtle)] bg-[var(--card-bg)] flex flex-col justify-between gap-4"
              >
                <div className="flex items-center justify-between">
                  <Icon size={16} strokeWidth={1.5} className="text-[var(--muted-text)]" />
                  <span className="font-mono text-xs text-[var(--muted-text)] tabular-nums">0{idx + 2}</span>
                </div>
                <div className="space-y-1.5">
                  <h3 className="font-editorial text-xl font-medium text-[var(--ink-foreground)]">
                    {cred.title}
                  </h3>
                  <p className="text-sm text-[var(--ink-secondary)] leading-relaxed">
                    {cred.desc}
                  </p>
                </div>
              </div>
            )
          })}
        </div>
      </div>
    </section>
  )
}
