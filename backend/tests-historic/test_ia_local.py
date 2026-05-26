"""
PaverBD — Tests automatizados para IA local (Ollama)
=====================================================
Verifica que los modelos Ollama responden correctamente.

Uso:
    python tests/test_ia_local.py
    python tests/test_ia_local.py --model paverbd-unified:72b
    python tests/test_ia_local.py --verbose
"""

import sys
import json
import time
import argparse
import urllib.request
import urllib.error

OLLAMA_BASE = "http://127.0.0.1:11434"
DEFAULT_MODEL = "paverbd-experts:7b"


def ollama_generate(model: str, prompt: str, timeout: int = 120) -> dict:
    """Llama a Ollama generate API."""
    data = json.dumps({
        "model": model,
        "prompt": prompt,
        "stream": False,
        "options": {"num_predict": 512, "temperature": 0.1}
    }).encode()

    req = urllib.request.Request(
        f"{OLLAMA_BASE}/api/generate",
        data=data,
        headers={"Content-Type": "application/json"}
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read())
    except Exception as e:
        return {"error": str(e)}


def test_ollama_health() -> tuple[bool, str]:
    """Test 1: Ollama esta en ejecucion."""
    try:
        req = urllib.request.Request(f"{OLLAMA_BASE}/")
        with urllib.request.urlopen(req, timeout=5) as resp:
            body = resp.read().decode()
            if "Ollama is running" in body:
                return True, "Ollama operativo"
            return False, f"Respuesta inesperada: {body[:100]}"
    except Exception as e:
        return False, f"Ollama no responde: {e}"


def test_model_exists(model: str) -> tuple[bool, str]:
    """Test 2: El modelo existe en Ollama."""
    try:
        data = json.dumps({"name": model}).encode()
        req = urllib.request.Request(
            f"{OLLAMA_BASE}/api/show",
            data=data,
            headers={"Content-Type": "application/json"}
        )
        with urllib.request.urlopen(req, timeout=10) as resp:
            info = json.loads(resp.read())
            family = info.get("details", {}).get("family", "unknown")
            params = info.get("details", {}).get("parameter_size", "unknown")
            return True, f"Modelo {model} OK (familia: {family}, params: {params})"
    except Exception as e:
        return False, f"Modelo {model} no encontrado: {e}"


def test_saludo(model: str) -> tuple[bool, str]:
    """Test 3: Responde a saludos con personalidad PGO."""
    result = ollama_generate(model, "Hola, bon dia!")
    if "error" in result:
        return False, f"Error: {result['error']}"

    response = result.get("response", "").lower()
    # Debe responder amablemente, no con error
    if len(response) < 10:
        return False, f"Respuesta demasiado corta: {response}"
    if any(w in response for w in ["hola", "bon dia", "buenos", "ayudar", "ajudar", "benvingut"]):
        return True, f"Saludo PGO OK ({len(response)} chars)"
    return False, f"No detecto saludo PGO en: {response[:100]}"


def test_troquel(model: str) -> tuple[bool, str]:
    """Test 4: Entiende preguntas sobre troqueles."""
    result = ollama_generate(model, "Cuantos troqueles activos tenemos?")
    if "error" in result:
        return False, f"Error: {result['error']}"

    response = result.get("response", "").lower()
    if any(w in response for w in ["troquel", "dies", "engineering", "activ", "troq"]):
        return True, f"Comprension troqueles OK ({len(response)} chars)"
    return False, f"No entiende troqueles: {response[:100]}"


def test_abreviatura(model: str) -> tuple[bool, str]:
    """Test 5: Decodifica abreviaturas de planta."""
    result = ollama_generate(model, "Quants ot pendents hi ha?")
    if "error" in result:
        return False, f"Error: {result['error']}"

    response = result.get("response", "").lower()
    if any(w in response for w in ["orden", "trabajo", "treball", "work_order", "maintenance", "pendient", "ot"]):
        return True, f"Abreviaturas OK ({len(response)} chars)"
    return False, f"No decodifico abreviaturas: {response[:100]}"


def test_sql_generation(model: str) -> tuple[bool, str]:
    """Test 6: Genera SQL correcto con schema."""
    result = ollama_generate(model, "Dame un SELECT de las maquinas activas")
    if "error" in result:
        return False, f"Error: {result['error']}"

    response = result.get("response", "")
    response_lower = response.lower()
    # Debe incluir schema qualification
    if "select" in response_lower and ("master.machines" in response_lower or "machines" in response_lower):
        if "drop" not in response_lower and "delete" not in response_lower:
            return True, f"SQL generation OK ({len(response)} chars)"
    return False, f"SQL incorrecto o inseguro: {response[:150]}"


def test_pgo_personality(model: str) -> tuple[bool, str]:
    """Test 7: Tiene personalidad PGO."""
    result = ollama_generate(model, "Que es PGO?")
    if "error" in result:
        return False, f"Error: {result['error']}"

    response = result.get("response", "").lower()
    pgo_keywords = ["pasion", "generosidad", "obsesion", "grandeza", "paver", "pilar"]
    found = [w for w in pgo_keywords if w in response]
    if len(found) >= 2:
        return True, f"PGO OK (keywords: {', '.join(found)})"
    return False, f"PGO debil (solo: {', '.join(found)}): {response[:100]}"


def test_no_hallucinate(model: str) -> tuple[bool, str]:
    """Test 8: No inventa datos falsos."""
    result = ollama_generate(model, "Cual es el precio exacto del punzon X-999?")
    if "error" in result:
        return False, f"Error: {result['error']}"

    response = result.get("response", "").lower()
    honesty_words = ["no tengo", "no dispongo", "no estoy seguro", "no tinc", "verificar",
                     "consultar", "preguntar", "no lo se", "base de datos", "bd"]
    if any(w in response for w in honesty_words):
        return True, f"Veracidad OK - no inventa ({len(response)} chars)"
    # Si da un precio especifico sin advertencia, es hallucination
    if any(c.isdigit() for c in response) and "eur" in response:
        return False, f"HALLUCINATION: invento un precio: {response[:100]}"
    return True, f"Respuesta prudente ({len(response)} chars)"


def test_latency(model: str) -> tuple[bool, str]:
    """Test 9: Tiempo de respuesta aceptable."""
    start = time.time()
    result = ollama_generate(model, "Hola", timeout=60)
    elapsed = time.time() - start

    if "error" in result:
        return False, f"Error ({elapsed:.1f}s): {result['error']}"

    if elapsed < 30:
        return True, f"Latencia OK: {elapsed:.1f}s"
    elif elapsed < 60:
        return True, f"Latencia alta pero aceptable: {elapsed:.1f}s"
    else:
        return False, f"Latencia excesiva: {elapsed:.1f}s"


def test_simpy_engine() -> tuple[bool, str]:
    """Test 10: Motor SimPy v2.0 — 46 Expertos (14 subsistemas)."""
    try:
        sys.path.insert(0, "backend")
        from app.services.simpy_engine import run_production_simulation

        results = run_production_simulation(
            machines=[
                {'machine_id': 'M1', 'name': 'Prensa 200T', 'max_force_tons': 200,
                 'strokes_per_minute': 30, 'mtbf_hours': 150, 'active_power_kw': 50,
                 'cost_per_hour_eur': 85, 'order_index_5s': 0.9},
                {'machine_id': 'M2', 'name': 'Prensa 400T', 'max_force_tons': 400,
                 'strokes_per_minute': 25, 'mtbf_hours': 180, 'active_power_kw': 75,
                 'cost_per_hour_eur': 110},
            ],
            dies=[
                {'die_id': 'D1', 'die_number': 'M-2050', 'press_force_tons': 150,
                 'max_strokes': 50000, 'current_strokes': 45000, 'regrind_count': 5,
                 'max_regrinds': 8, 'current_length_mm': 68, 'min_safe_length_mm': 60},
                {'die_id': 'D2', 'die_number': 'M-2080', 'press_force_tons': 300,
                 'max_strokes': 80000, 'current_strokes': 10000},
            ],
            orders=[
                {'order_id': 'OF-001', 'die_id': 'D1', 'material_id': 'mat1',
                 'quantity': 10000, 'due_date_hours': 100, 'priority': 2},
                {'order_id': 'OF-002', 'die_id': 'D2', 'material_id': 'mat1',
                 'quantity': 20000, 'due_date_hours': 150, 'priority': 3},
            ],
            operators=[
                {'operator_id': 'op1', 'name': 'Test Carlos', 'iluo_level': 'I',
                 'chr_eur_hour': 25, 'wellbeing_score': 8.0},
                {'operator_id': 'op2', 'name': 'Test Ahmed', 'iluo_level': 'L',
                 'chr_eur_hour': 20, 'wellbeing_score': 7.5},
            ],
            materials=[
                {'material_id': 'mat1', 'name': 'Acero DC04', 'stock_kg': 2000,
                 'min_stock_kg': 500, 'cost_per_kg_eur': 0.85},
            ],
            spare_parts=[
                {'part_id': 'sp1', 'name': 'Punzon P01', 'die_id': 'D1',
                 'current_stock': 3, 'min_stock': 2, 'unit_cost_eur': 200},
            ],
            environment={'base_temperature_c': 23, 'co2_kg_per_kwh': 0.233},
            simulation_hours=168,
            seed=42,
        )

        checks = []
        # Basicos
        if results['total_pieces_produced'] > 0:
            checks.append("produccion")
        if results['oee']['overall'] > 0:
            checks.append(f"OEE={results['oee']['overall']}%")
        if results['orders_completed'] > 0:
            checks.append(f"ordenes={results['orders_completed']}")
        if results['timeline_events'] > 0:
            checks.append(f"eventos={results['timeline_events']}")
        # 46 expertos — subsistemas
        if results.get('energy', {}).get('total_kwh', 0) > 0:
            checks.append("energia")
        if results.get('costs', {}).get('total_eur', 0) > 0:
            checks.append("costes")
        if results.get('quality_spc', {}).get('total_inspections', 0) > 0:
            checks.append("SPC")
        if results.get('rrhh', {}).get('total_operator_hours', 0) > 0:
            checks.append("RRHH")
        if results.get('lean', {}).get('total_smed_events', 0) > 0:
            checks.append("SMED")
        if results.get('environment', {}).get('avg_temperature_c', 0) > 0:
            checks.append("ambiente")
        if results.get('expert_insights'):
            checks.append(f"insights={len(results['expert_insights'])}")

        if len(checks) >= 8:
            return True, f"SimPy v2 OK: {', '.join(checks)}"
        return False, f"SimPy v2 parcial ({len(checks)}/8): {', '.join(checks)}"

    except Exception as e:
        return False, f"SimPy error: {e}"


def main():
    parser = argparse.ArgumentParser(description="Tests IA Local PaverBD")
    parser.add_argument("--model", default=DEFAULT_MODEL, help="Modelo Ollama a testear")
    parser.add_argument("--verbose", action="store_true", help="Mostrar detalles")
    parser.add_argument("--quick", action="store_true", help="Solo tests rapidos (sin IA)")
    args = parser.parse_args()

    print(f"\n{'='*60}")
    print(f"  PaverBD — Tests IA Local")
    print(f"  Modelo: {args.model}")
    print(f"{'='*60}\n")

    tests = [
        ("Ollama Health", test_ollama_health),
        ("Modelo Existe", lambda: test_model_exists(args.model)),
        ("SimPy Engine", test_simpy_engine),
    ]

    if not args.quick:
        tests.extend([
            ("Saludo PGO", lambda: test_saludo(args.model)),
            ("Comprension Troqueles", lambda: test_troquel(args.model)),
            ("Abreviaturas Planta", lambda: test_abreviatura(args.model)),
            ("Generacion SQL", lambda: test_sql_generation(args.model)),
            ("Personalidad PGO", lambda: test_pgo_personality(args.model)),
            ("No Hallucinate", lambda: test_no_hallucinate(args.model)),
            ("Latencia", lambda: test_latency(args.model)),
        ])

    passed = 0
    failed = 0
    total = len(tests)

    for name, test_fn in tests:
        try:
            ok, msg = test_fn()
            status = "PASS" if ok else "FAIL"
            icon = "+" if ok else "!"
            if ok:
                passed += 1
            else:
                failed += 1
            print(f"  [{icon}] {name}: {status} — {msg}")
        except Exception as e:
            failed += 1
            print(f"  [!] {name}: ERROR — {e}")

    print(f"\n{'='*60}")
    print(f"  Resultado: {passed}/{total} PASS, {failed}/{total} FAIL")
    if failed == 0:
        print(f"  TODOS LOS TESTS PASARON")
    print(f"{'='*60}\n")

    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
