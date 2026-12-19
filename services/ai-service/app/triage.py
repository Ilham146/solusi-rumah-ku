import re

from app.catalog import (
    CATALOG,
    CATALOG_BY_SLUG,
    CRITICAL_EMERGENCY_SIGNALS,
    DISCLAIMER_TEXT,
    ENGINE_NAME,
    SOS_COUNTERPARTS,
    ServiceProfile,
)
from app.schemas import (
    LabelsResponse,
    ServiceLabel,
    TriageCandidate,
    TriageRequest,
    TriageResponse,
    UrgencyLevel,
)


def _normalize(text: str) -> str:
    cleaned = re.sub(r"[^a-z0-9\s]", " ", text.lower())
    return re.sub(r"\s+", " ", cleaned).strip()


def _contains_term(term: str, normalized_text: str) -> bool:
    norm_term = _normalize(term)
    if not norm_term:
        return False
    pattern = rf"(?<!\w){re.escape(norm_term)}(?!\w)"
    return re.search(pattern, normalized_text) is not None


def _unique_preserve(items: list[str]) -> list[str]:
    seen: set[str] = set()
    result: list[str] = []
    for item in items:
        if item not in seen:
            seen.add(item)
            result.append(item)
    return result


def _score_profile(profile: ServiceProfile, normalized_text: str) -> tuple[int, list[str]]:
    score = 0
    matched: list[str] = []

    for phrase in profile.strong_phrases:
        if _contains_term(phrase, normalized_text):
            score += 4
            matched.append(phrase)

    for keyword in profile.keywords:
        if _contains_term(keyword, normalized_text):
            score += 2
            matched.append(keyword)

    if score > 0:
        for symptom in profile.contextual_symptoms:
            if _contains_term(symptom, normalized_text):
                score += 2
                matched.append(symptom)

    for generic in profile.generic_keywords:
        if _contains_term(generic, normalized_text):
            score += 1
            matched.append(generic)

    if profile.is_emergency and score > 0:
        score += 1

    return score, _unique_preserve(matched)


def _determine_urgency(
    selected: ServiceProfile,
    emergency_signals: list[str],
    is_emergency_hint: bool,
    top_score: int,
) -> UrgencyLevel:
    if selected.is_emergency and emergency_signals:
        return "critical"
    if selected.is_emergency or is_emergency_hint or emergency_signals:
        return "high"
    if top_score >= 4:
        return "medium"
    return "low"


def _compute_confidence(top_score: int, second_score: int) -> float:
    if top_score <= 0:
        return 0.2
    strength = min(1.0, top_score / 8.0)
    margin = (top_score - second_score) / max(top_score, 1)
    raw = 0.30 + (0.45 * strength) + (0.23 * margin)
    return round(max(0.25, min(0.96, raw)), 2)


def triage_problem(request: TriageRequest) -> TriageResponse:
    normalized = _normalize(request.description)
    emergency_signals = _unique_preserve(
        [term for term in CRITICAL_EMERGENCY_SIGNALS if _contains_term(term, normalized)]
    )

    scored: list[TriageCandidate] = []
    for profile in CATALOG:
        score, matched = _score_profile(profile, normalized)
        if score <= 0:
            continue

        if profile.is_emergency and emergency_signals:
            score += min(4, len(emergency_signals) * 2)

        scored.append(
            TriageCandidate(
                service_slug=profile.slug,
                service_name=profile.name,
                category_slug=profile.category_slug,
                is_emergency=profile.is_emergency,
                score=score,
                matched_terms=matched,
            )
        )

    scored.sort(
        key=lambda c: (c.score, 1 if c.is_emergency else 0, len(c.matched_terms)),
        reverse=True,
    )

    if not scored:
        fallback = CATALOG_BY_SLUG["tukang-serbaguna"]
        urgency: UrgencyLevel = "high" if (request.is_emergency_hint or emergency_signals) else "low"
        checklist = list(fallback.suggested_checklist)
        if not request.has_photos and request.photo_count == 0:
            checklist.append("Lampirkan 1–2 foto area masalah agar teknisi dapat menyiapkan alat yang tepat")

        return TriageResponse(
            recommended_service_slug=fallback.slug,
            recommended_service_name=fallback.name,
            recommended_category_slug=fallback.category_slug,
            is_emergency_recommended=bool(request.is_emergency_hint or emergency_signals),
            urgency=urgency,
            confidence=0.2,
            needs_clarification=True,
            matched_terms=[],
            emergency_signals=emergency_signals,
            safety_advice=list(fallback.safety_advice),
            suggested_checklist=checklist,
            alternatives=[],
            engine=ENGINE_NAME,
            disclaimer=DISCLAIMER_TEXT,
        )

    top = scored[0]
    second_score = scored[1].score if len(scored) > 1 else 0
    selected = CATALOG_BY_SLUG[top.service_slug]
    confidence = _compute_confidence(top.score, second_score)
    matched_terms = list(top.matched_terms)

    if (request.is_emergency_hint or emergency_signals) and not selected.is_emergency:
        counterpart_slug = SOS_COUNTERPARTS.get(selected.slug)
        if counterpart_slug and (request.is_emergency_hint or len(emergency_signals) >= 1):
            # Hanya eskalasi ke SOS bila ada hint darurat atau sinyal bahaya pada kategori sama.
            selected = CATALOG_BY_SLUG[counterpart_slug]

    is_emergency_recommended = selected.is_emergency or request.is_emergency_hint
    urgency = _determine_urgency(selected, emergency_signals, request.is_emergency_hint, top.score)
    needs_clarification = confidence < 0.50

    checklist = list(selected.suggested_checklist)
    if not request.has_photos and request.photo_count == 0:
        checklist.append("Lampirkan 1–2 foto kondisi (bila aman) untuk mempercepat diagnosa teknisi")

    alternatives = [c for c in scored if c.service_slug != selected.slug][:3]

    return TriageResponse(
        recommended_service_slug=selected.slug,
        recommended_service_name=selected.name,
        recommended_category_slug=selected.category_slug,
        is_emergency_recommended=is_emergency_recommended,
        urgency=urgency,
        confidence=confidence,
        needs_clarification=needs_clarification,
        matched_terms=matched_terms,
        emergency_signals=emergency_signals,
        safety_advice=list(selected.safety_advice),
        suggested_checklist=checklist,
        alternatives=alternatives,
        engine=ENGINE_NAME,
        disclaimer=DISCLAIMER_TEXT,
    )


def list_labels() -> LabelsResponse:
    return LabelsResponse(
        engine=ENGINE_NAME,
        labels=[
            ServiceLabel(
                service_slug=item.slug,
                service_name=item.name,
                category_slug=item.category_slug,
                category_name=item.category_name,
                is_emergency=item.is_emergency,
                phrase_count=len(item.strong_phrases),
                keyword_count=len(item.keywords),
            )
            for item in CATALOG
        ],
    )