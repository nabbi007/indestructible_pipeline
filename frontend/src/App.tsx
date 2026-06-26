import { useEffect, useState, type ReactNode } from "react";
import { fetchStatus } from "./api";
import type { Health, StatusResponse } from "./types";
import { TopBar } from "./components/TopBar";
import { Card, Metric } from "./components/Card";
import { StatusPill } from "./components/StatusPill";

const POLL_MS = 5000;

export default function App() {
  const [status, setStatus] = useState<StatusResponse | null>(null);
  const [connected, setConnected] = useState(false);
  const [lastUpdated, setLastUpdated] = useState<Date | null>(null);

  useEffect(() => {
    let active = true;
    let timer: number;

    const tick = async () => {
      const controller = new AbortController();
      try {
        const data = await fetchStatus(controller.signal);
        if (!active) return;
        setStatus(data);
        setConnected(true);
        setLastUpdated(new Date());
      } catch {
        if (!active) return;
        setConnected(false);
      } finally {
        if (active) timer = window.setTimeout(tick, POLL_MS);
      }
    };

    tick();
    return () => {
      active = false;
      window.clearTimeout(timer);
    };
  }, []);

  // Derive health states from the live data.
  const serviceHealth: Health = !connected ? "unknown" : "healthy";
  const dbHealth: Health = !connected
    ? "unknown"
    : status?.database.reachable
      ? "healthy"
      : "down";
  const overall: Health = !connected
    ? "down"
    : dbHealth === "down"
      ? "degraded"
      : "healthy";

  return (
    <div className="min-h-screen">
      <TopBar overall={overall} connected={connected} lastUpdated={lastUpdated} />

      <main className="mx-auto max-w-6xl px-6 py-10">
        {/* Intro */}
        <section className="mb-10">
          <h1 className="text-2xl font-semibold tracking-tight text-neutral-900">
            Immutable &amp; Indestructible Pipeline
          </h1>
          <p className="mt-2 max-w-2xl text-sm leading-relaxed text-neutral-500">
            Live health of the FinCorp service and its critical database, alongside the supply-chain
            and disaster-recovery controls protecting them. Polls every {POLL_MS / 1000}s.
          </p>
        </section>

        {/* Live status */}
        <SectionLabel>Live status</SectionLabel>
        <div className="mb-10 grid grid-cols-1 gap-5 md:grid-cols-2">
          <Card
            title="Application service"
            subtitle="FastAPI · liveness"
            right={<StatusPill health={serviceHealth} label={serviceHealth === "healthy" ? "Alive" : undefined} pulse />}
          >
            <Metric label="Build version" value={status?.service.build_version ?? "—"} mono />
            <Metric label="Region" value={status?.service.region ?? "—"} />
            <Metric label="Host" value={status?.service.host ?? "—"} mono />
          </Card>

          <Card
            title="Critical database"
            subtitle="PostgreSQL · readiness"
            right={
              <StatusPill
                health={dbHealth}
                label={dbHealth === "healthy" ? "Ready" : dbHealth === "down" ? "Unreachable" : undefined}
                pulse
              />
            }
          >
            <Metric
              label="Connection latency"
              value={status ? `${status.database.latency_ms} ms` : "—"}
              mono
            />
            <Metric
              label="State"
              value={status?.database.status ?? "—"}
            />
            <Metric
              label="Detail"
              value={
                status?.database.detail ? (
                  <span className="text-rose-600">{truncate(status.database.detail, 48)}</span>
                ) : (
                  "—"
                )
              }
            />
          </Card>
        </div>

        {/* Controls / posture */}
        <SectionLabel>
          Controls <span className="font-normal text-neutral-400">· configuration, not live-polled</span>
        </SectionLabel>
        <div className="grid grid-cols-1 gap-5 md:grid-cols-3">
          {CONTROLS.map((c) => (
            <Card key={c.title} title={c.title} subtitle={c.subtitle} right={<StatusPill health="healthy" label={c.state} />}>
              {c.metrics.map((m) => (
                <Metric key={m.label} label={m.label} value={m.value} mono={m.mono} />
              ))}
            </Card>
          ))}
        </div>

        <footer className="mt-12 border-t border-neutral-200 pt-6 text-xs text-neutral-400">
          FinCorp · Immutable &amp; Indestructible Pipeline · primary eu-west-1 → DR eu-central-1
        </footer>
      </main>
    </div>
  );
}

function SectionLabel({ children }: { children: ReactNode }) {
  return (
    <h2 className="mb-4 text-xs font-semibold uppercase tracking-wider text-neutral-400">{children}</h2>
  );
}

function truncate(s: string, n: number) {
  return s.length > n ? `${s.slice(0, n)}…` : s;
}

const CONTROLS: {
  title: string;
  subtitle: string;
  state: string;
  metrics: { label: string; value: string; mono?: boolean }[];
}[] = [
  {
    title: "Immutable artifacts",
    subtitle: "Amazon ECR",
    state: "Enforced",
    metrics: [
      { label: "Tag immutability", value: "Enabled" },
      { label: "Scan on push", value: "Enabled" },
      { label: "Tagging scheme", value: "git SHA", mono: true },
    ],
  },
  {
    title: "Secure supply chain",
    subtitle: "CodeArtifact + Trivy",
    state: "Enforced",
    metrics: [
      { label: "pip source", value: "CodeArtifact" },
      { label: "Build gate", value: "High/Critical" },
      { label: "On finding", value: "Fail build" },
    ],
  },
  {
    title: "Cross-region DR",
    subtitle: "AWS Backup",
    state: "Configured",
    metrics: [
      { label: "Schedule", value: "Daily + copy" },
      { label: "DR region", value: "eu-central-1", mono: true },
      { label: "Target RTO", value: "< 30 min" },
    ],
  },
];
