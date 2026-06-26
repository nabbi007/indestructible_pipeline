"""
FinCorp sample service.

A deliberately small FastAPI app. Its jobs in this lab:
  1. Be something real the pipeline can build, scan and ship as an *immutable*
     artifact.
  2. Prove it can reach the RDS database (which we later fail over to another
     region) — the /readyz + /api/status endpoints are how the React dashboard
     watches the database go down and come back during the DR drill.

Endpoints
---------
GET /              -> service banner + which build/version is running
GET /healthz       -> liveness probe (does the process answer?)
GET /readyz        -> readiness probe (can we actually talk to the database?)
GET /api/status    -> aggregated JSON the dashboard polls (service + database)
"""

import os
import socket
import time

import psycopg2
from fastapi import FastAPI, Response, status
from fastapi.middleware.cors import CORSMiddleware

app = FastAPI(title="FinCorp Indestructible Service")

# Allow the React dashboard (served from another origin in dev) to call the API.
# For the lab we allow all origins; tighten this to the real dashboard URL in prod.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET"],
    allow_headers=["*"],
)

# The build pipeline bakes the git commit SHA in as the image tag and passes it
# here. This is how we prove at runtime which immutable artifact is live.
BUILD_VERSION = os.getenv("BUILD_VERSION", "local-dev")

# Which region this instance believes it is running in (set on deploy). During
# the DR drill the recovered service runs in the DR region.
REGION = os.getenv("DEPLOY_REGION") or os.getenv("AWS_REGION", "local")


def _db_dsn() -> str:
    """Assemble the Postgres connection string from environment variables.

    In AWS these come from the RDS endpoint + (ideally) Secrets Manager. For the
    lab we read them straight from the environment to keep the moving parts few.
    """
    return (
        f"host={os.getenv('DB_HOST', 'localhost')} "
        f"port={os.getenv('DB_PORT', '5432')} "
        f"dbname={os.getenv('DB_NAME', 'fincorp')} "
        f"user={os.getenv('DB_USER', 'fincorp')} "
        f"password={os.getenv('DB_PASSWORD', '')} "
        f"connect_timeout=3"
    )


def _check_database() -> dict:
    """Open a short-lived connection and report reachability + latency.

    Returns a dict the API can hand straight to the dashboard. Never raises —
    a database failure is data, not a crash (the dashboard needs to render it).
    """
    started = time.perf_counter()
    try:
        conn = psycopg2.connect(_db_dsn())
        conn.close()
        latency_ms = round((time.perf_counter() - started) * 1000, 1)
        return {"reachable": True, "status": "ready", "latency_ms": latency_ms, "detail": None}
    except Exception as exc:  # noqa: BLE001 - surface any failure to the UI
        latency_ms = round((time.perf_counter() - started) * 1000, 1)
        return {
            "reachable": False,
            "status": "not-ready",
            "latency_ms": latency_ms,
            "detail": str(exc).strip().splitlines()[0] if str(exc).strip() else "unreachable",
        }


@app.get("/")
def root():
    return {
        "service": "FinCorp Indestructible Service",
        "build_version": BUILD_VERSION,
        "region": REGION,
        "host": socket.gethostname(),
    }


@app.get("/healthz")
def healthz():
    # Liveness: the web server is up and answering. No external dependencies.
    return {"status": "alive", "build_version": BUILD_VERSION}


@app.get("/readyz")
def readyz(response: Response):
    # Readiness: can we open a connection to the database right now?
    db = _check_database()
    if not db["reachable"]:
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
        return {"status": "not-ready", "database": "unreachable", "detail": db["detail"]}
    return {"status": "ready", "database": "reachable"}


@app.get("/api/status")
def api_status():
    """Aggregated health the dashboard polls.

    `service` is always alive if this responds. `database` carries the live
    reachability that flips during a DR failover.
    """
    db = _check_database()
    return {
        "service": {
            "name": "FinCorp Indestructible Service",
            "status": "alive",
            "build_version": BUILD_VERSION,
            "region": REGION,
            "host": socket.gethostname(),
        },
        "database": db,
    }
