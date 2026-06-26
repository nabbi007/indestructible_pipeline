// Mirrors the FastAPI /api/status response.

export interface ServiceStatus {
  name: string;
  status: "alive" | string;
  build_version: string;
  region: string;
  host: string;
}

export interface DatabaseStatus {
  reachable: boolean;
  status: "ready" | "not-ready" | string;
  latency_ms: number;
  detail: string | null;
}

export interface StatusResponse {
  service: ServiceStatus;
  database: DatabaseStatus;
}

export type Health = "healthy" | "degraded" | "down" | "unknown";
