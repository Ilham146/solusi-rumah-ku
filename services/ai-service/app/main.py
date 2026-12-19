import hmac
import os

from fastapi import Depends, FastAPI, Header, HTTPException, status

from app.catalog import ENGINE_NAME
from app.schemas import LabelsResponse, TriageRequest, TriageResponse
from app.triage import list_labels, triage_problem

app = FastAPI(
    title="Solusi Rumah Ku AI Triage Service",
    version="0.1.0",
    docs_url=None,
    redoc_url=None,
)


def verify_service_key(
    x_ai_service_key: str | None = Header(default=None, alias="X-AI-Service-Key"),
) -> None:
    expected = os.getenv("AI_SERVICE_API_KEY", "").strip()
    if not expected:
        return
    if not x_ai_service_key or not hmac.compare_digest(x_ai_service_key, expected):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid AI service key.",
        )


@app.get("/health")
def health() -> dict[str, str]:
    return {
        "status": "ok",
        "engine": ENGINE_NAME,
    }


@app.get("/v1/labels", response_model=LabelsResponse, dependencies=[Depends(verify_service_key)])
def get_labels() -> LabelsResponse:
    return list_labels()


@app.post("/v1/triage", response_model=TriageResponse, dependencies=[Depends(verify_service_key)])
def post_triage(payload: TriageRequest) -> TriageResponse:
    return triage_problem(payload)