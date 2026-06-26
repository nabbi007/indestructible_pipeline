import type { StatusResponse } from "./types";

// In dev, "/api" is proxied to the FastAPI service by Vite. For a deployed API,
// set VITE_API_BASE (e.g. https://api.fincorp.example) at build time.
const API_BASE = (import.meta.env.VITE_API_BASE ?? "").replace(/\/$/, "");

export async function fetchStatus(signal?: AbortSignal): Promise<StatusResponse> {
  const res = await fetch(`${API_BASE}/api/status`, { signal });
  if (!res.ok) {
    throw new Error(`API responded ${res.status}`);
  }
  return (await res.json()) as StatusResponse;
}
