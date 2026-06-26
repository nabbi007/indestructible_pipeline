import type { Health } from "../types";

const STYLES: Record<Health, { dot: string; text: string; ring: string; label: string }> = {
  healthy: { dot: "bg-emerald-500", text: "text-emerald-700", ring: "ring-emerald-600/20", label: "Healthy" },
  degraded: { dot: "bg-amber-500", text: "text-amber-700", ring: "ring-amber-600/20", label: "Degraded" },
  down: { dot: "bg-rose-500", text: "text-rose-700", ring: "ring-rose-600/20", label: "Down" },
  unknown: { dot: "bg-neutral-400", text: "text-neutral-600", ring: "ring-neutral-500/20", label: "Unknown" },
};

interface Props {
  health: Health;
  label?: string;
  pulse?: boolean;
}

export function StatusPill({ health, label, pulse }: Props) {
  const s = STYLES[health];
  return (
    <span
      className={`inline-flex items-center gap-2 rounded-full bg-white px-3 py-1 text-xs font-medium ring-1 ring-inset ${s.ring} ${s.text}`}
    >
      <span className="relative flex h-2 w-2">
        {pulse && health !== "unknown" && (
          <span className={`absolute inline-flex h-full w-full animate-ping rounded-full opacity-60 ${s.dot}`} />
        )}
        <span className={`relative inline-flex h-2 w-2 rounded-full ${s.dot}`} />
      </span>
      {label ?? s.label}
    </span>
  );
}
