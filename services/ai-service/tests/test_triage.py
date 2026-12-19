import unittest

from app.main import app, health
from app.schemas import TriageRequest
from app.triage import list_labels, triage_problem


class TriageServiceTests(unittest.TestCase):
    def test_health_and_14_catalog_labels(self) -> None:
        self.assertEqual(health()["status"], "ok")
        labels = list_labels().labels
        self.assertEqual(len(labels), 14)
        self.assertEqual(sum(1 for item in labels if item.is_emergency), 5)
        self.assertEqual(sum(1 for item in labels if not item.is_emergency), 9)
        paths = {getattr(route, "path", None) for route in app.routes}
        self.assertIn("/health", paths)
        self.assertIn("/v1/labels", paths)
        self.assertIn("/v1/triage", paths)

    def test_ac_bocor_disambiguates_from_pipe_leak(self) -> None:
        res = triage_problem(TriageRequest(description="AC kamar saya bocor air dan kurang dingin"))
        self.assertEqual(res.recommended_service_slug, "servis-ac")
        self.assertFalse(res.is_emergency_recommended)
        self.assertGreaterEqual(res.confidence, 0.70)

    def test_sos_electrical_short_circuit(self) -> None:
        res = triage_problem(
            TriageRequest(description="Stopkontak ruang tamu keluar percikan api dan bau hangus, MCB jeglek")
        )
        self.assertEqual(res.recommended_service_slug, "sos-korsleting-listrik")
        self.assertTrue(res.is_emergency_recommended)
        self.assertEqual(res.urgency, "critical")
        self.assertTrue(len(res.safety_advice) >= 2)

    def test_sos_locked_out_and_burst_pipe_and_roof_and_pump(self) -> None:
        locked = triage_problem(TriageRequest(description="Saya terkunci di luar rumah, kunci pintu macet"))
        self.assertEqual(locked.recommended_service_slug, "sos-terkunci-pintu")

        pipe = triage_problem(TriageRequest(description="Pipa pecah di dapur, air menyembur banjir"))
        self.assertEqual(pipe.recommended_service_slug, "sos-pipa-pecah-banjir")

        roof = triage_problem(TriageRequest(description="Atap bocor parah dan plafon rawan roboh"))
        self.assertEqual(roof.recommended_service_slug, "sos-atap-jebol-badai")

        pump = triage_problem(TriageRequest(description="Pompa air mati total tidak keluar air sama sekali"))
        self.assertEqual(pump.recommended_service_slug, "sos-pompa-air-mati")

    def test_emergency_hint_escalates_regular_counterpart(self) -> None:
        res = triage_problem(
            TriageRequest(description="Ganti keran dan cek pipa dapur", is_emergency_hint=True)
        )
        self.assertEqual(res.recommended_service_slug, "sos-pipa-pecah-banjir")
        self.assertTrue(res.is_emergency_recommended)
        self.assertIn(res.urgency, ("high", "critical"))

    def test_ambiguous_description_requests_clarification(self) -> None:
        res = triage_problem(TriageRequest(description="Tolong bantu periksa rumah saya"))
        self.assertEqual(res.recommended_service_slug, "tukang-serbaguna")
        self.assertTrue(res.needs_clarification)
        self.assertLess(res.confidence, 0.50)

    def test_regular_home_cleaning_and_washing_machine(self) -> None:
        cleaning = triage_problem(TriageRequest(description="Mau general cleaning rumah habis renovasi"))
        self.assertEqual(cleaning.recommended_service_slug, "home-cleaning")

        washer = triage_problem(TriageRequest(description="Mesin cuci error dan pengering tidak berputar"))
        self.assertEqual(washer.recommended_service_slug, "servis-mesin-cuci-kulkas")


if __name__ == "__main__":
    unittest.main()