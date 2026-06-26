import { StatusPill } from "./StatusPill";
import type { Health } from "../types";

interface Props {
  overall: Health;
  connected: boolean;
  lastUpdated: Date | null;
}

export function TopBar({ overall, connected, lastUpdated }: Props) {
  return (
    <header className="sticky top-0 z-10 border-b border-neutral-200 bg-white/80 backdrop-blur">
      <div className="mx-auto flex max-w-6xl items-center justify-between gap-4 px-6 py-4">
        <div className="flex items-center gap-3">
          <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-neutral-900 text-sm font-bold text-white">
            F
          </div>
          <div>
            <p className="text-sm font-semibold leading-tight text-neutral-900">FinCorp</p>
            <p className="text-xs leading-tight text-neutral-500">Pipeline Health</p>
          </div>
        </div>

        <div className="flex items-center gap-4">
          <span className="hidden text-xs text-neutral-400 sm:inline">
            {connected
              ? lastUpdated
                ? `Updated ${lastUpdated.toLocaleTimeString()}`
                : "Connecting…"
              : "API unreachable"}
          </span>
          <StatusPill health={overall} pulse />
        </div>
      </div>
    </header>
  );
}
