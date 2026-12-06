"""Carbon API：把用電量 (kWh) 換算成碳排 (kgCO2e) 的小服務。

應用本身保持簡單，重點在展示「可觀測、可部署、可擴展」的雲原生服務。
"""

import os
import time

from fastapi import FastAPI, HTTPException, Query, Request, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

# 電力排碳係數 (kgCO2e/kWh)。由 ConfigMap 注入，請依經濟部能源署最新公告更新。
EMISSION_FACTOR = float(os.getenv("EMISSION_FACTOR_KG_PER_KWH", "0.494"))
FACTOR_YEAR = os.getenv("EMISSION_FACTOR_YEAR", "2023")
ENABLE_CHAOS = os.getenv("ENABLE_CHAOS", "false").lower() == "true"

app = FastAPI(title="Carbon API", version="1.0.0")

REQUESTS = Counter(
    "http_requests_total",
    "HTTP requests",
    ["method", "path", "status"],
)
LATENCY = Histogram(
    "http_request_duration_seconds",
    "HTTP request latency",
    ["method", "path"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5),
)
EMISSIONS = Counter(
    "carbon_emissions_calculated_kg_total",
    "Total kgCO2e calculated (business metric)",
)


@app.middleware("http")
async def metrics_middleware(request: Request, call_next):
    start = time.perf_counter()
    response = await call_next(request)
    # 用路由樣板當 label，避免 query string 造成 label 爆量 (high cardinality)
    route = request.scope.get("route")
    path = route.path if route else "unmatched"
    if path != "/metrics":
        LATENCY.labels(request.method, path).observe(time.perf_counter() - start)
        REQUESTS.labels(request.method, path, str(response.status_code)).inc()
    return response


@app.get("/")
def root():
    return {"service": "carbon-api", "version": app.version}


@app.get("/healthz")
def healthz():
    return {"status": "ok"}


@app.get("/readyz")
def readyz():
    return {"status": "ready"}


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/api/v1/emissions/electricity")
def electricity_emissions(kwh: float = Query(..., ge=0, le=1e9, description="用電量 kWh")):
    kg = round(kwh * EMISSION_FACTOR, 4)
    EMISSIONS.inc(kg)
    return {
        "kwh": kwh,
        "emission_factor_kg_per_kwh": EMISSION_FACTOR,
        "factor_year": FACTOR_YEAR,
        "kgco2e": kg,
        "tco2e": round(kg / 1000, 6),
    }


@app.get("/api/v1/chaos")
def chaos():
    """故意回 500，用來觸發告警做 demo。預設關閉。"""
    if not ENABLE_CHAOS:
        raise HTTPException(status_code=404, detail="chaos disabled")
    raise HTTPException(status_code=500, detail="simulated failure")
