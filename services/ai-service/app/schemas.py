from typing import Literal

from pydantic import BaseModel, Field

UrgencyLevel = Literal["low", "medium", "high", "critical"]


class TriageRequest(BaseModel):
    description: str = Field(..., min_length=3, max_length=2000)
    is_emergency_hint: bool = False
    has_photos: bool = False
    photo_count: int = Field(default=0, ge=0, le=10)


class TriageCandidate(BaseModel):
    service_slug: str
    service_name: str
    category_slug: str
    is_emergency: bool
    score: int
    matched_terms: list[str]


class TriageResponse(BaseModel):
    recommended_service_slug: str
    recommended_service_name: str
    recommended_category_slug: str
    is_emergency_recommended: bool
    urgency: UrgencyLevel
    confidence: float = Field(..., ge=0.0, le=1.0)
    needs_clarification: bool
    matched_terms: list[str]
    emergency_signals: list[str]
    safety_advice: list[str]
    suggested_checklist: list[str]
    alternatives: list[TriageCandidate]
    engine: str
    disclaimer: str


class ServiceLabel(BaseModel):
    service_slug: str
    service_name: str
    category_slug: str
    category_name: str
    is_emergency: bool
    phrase_count: int
    keyword_count: int


class LabelsResponse(BaseModel):
    engine: str
    labels: list[ServiceLabel]