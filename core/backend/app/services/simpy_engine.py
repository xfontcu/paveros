"""
PaverBD SimPy Discrete-Event Simulation Engine v2.0
=====================================================
Motor de simulacion de eventos discretos para la fabrica del Grupo Paver.
Disenado por los 46 expertos PGO del sistema.

TRIBUNAL I  - Integridad: Trazabilidad total de cada evento, reproducibilidad por seed.
TRIBUNAL II - Operaciones: Maquinas, troqueles, operarios, logistica, calidad, MTM, 5S.
TRIBUNAL III- Sostenibilidad: Energia por ciclo, CO2, costes, ROI, bienestar.
TRIBUNAL IV - Ingenieria: Desgaste Weibull, curvas servo, CNC, subcontratacion.
TRIBUNAL V  - Estandares: ISA-95, IATF, VDA 6.3, ISO 55001, ISO 14067.

Subsistemas simulados:
 1. Operarios      — ILUO, fatiga IFC, turnos, cualificacion, flow state
 2. Maquinas       — MTBF Weibull, MTTR, condicion, servo profiles, tonelaje
 3. Troqueles      — Desgaste no-lineal, afilado, longitud minima, anti-canibalismo
 4. Materiales     — Stock bobinas, fracciones, propiedades mecanicas
 5. Calidad SPC    — Cpk, Western Electric 6 reglas, NC, contencion, scrap clasificado
 6. Energia        — kWh/ciclo, CO2/pieza, factor potencia, picos
 7. Costes         — Coste/pieza vivo, CHR, escandallo, TCO, margen
 8. Logistica      — Stock recambios, reorder point, JIT, lead time
 9. Mantenimiento  — Preventivo, predictivo Weibull, correctivo, spare parts
10. SMED/Lean      — Cambio troquel, MUDA, bottleneck, value stream
11. Subcontratacion— Fases externas, lead time variable, certificados
12. 5S             — Indice orden, impacto en setup y calidad
13. Ambiental      — Temperatura, humedad, particulas (impacto en calidad)
14. RRHH/Bienestar — Wellbeing score, reconocimientos PGO, rotacion

Uso:
    from app.services.simpy_engine import run_production_simulation
    results = run_production_simulation(config)
"""

import simpy
import random
import math
from dataclasses import dataclass, field
from typing import Optional, Any
from enum import Enum


# ═══════════════════════════════════════════════════════════════════════
# ENUMS
# ═══════════════════════════════════════════════════════════════════════

class IluoLevel(str, Enum):
    O = "O"  # Observacion — no puede operar solo
    U = "U"  # Bajo supervision
    L = "L"  # Autonomo limitado
    I = "I"  # Independiente total

class ShiftType(str, Enum):
    MORNING = "morning"    # 06:00-14:00
    AFTERNOON = "afternoon"  # 14:00-22:00
    NIGHT = "night"        # 22:00-06:00

class MaintenanceType(str, Enum):
    PREVENTIVE = "preventive"
    CORRECTIVE = "corrective"
    PREDICTIVE = "predictive"

class DowntimeCategory(str, Enum):
    BREAKDOWN = "breakdown"
    SETUP = "setup"
    REGRIND = "regrind"
    MATERIAL_WAIT = "material_wait"
    OPERATOR_WAIT = "operator_wait"
    QUALITY_STOP = "quality_stop"
    MAINTENANCE = "maintenance"
    CLEANING_5S = "cleaning_5s"
    SUBCONTRACT_WAIT = "subcontract_wait"
    ENERGY_LIMIT = "energy_limit"

class ScrapReason(str, Enum):
    DIMENSIONAL = "dimensional"
    SURFACE = "surface"
    MATERIAL = "material"
    SETUP = "setup"
    TOOL_WEAR = "tool_wear"
    OPERATOR_ERROR = "operator_error"
    ENVIRONMENTAL = "environmental"

class SparePartStatus(str, Enum):
    OK = "ok"
    LOW = "low"
    CRITICAL = "critical"
    STOCKOUT = "stockout"


# ═══════════════════════════════════════════════════════════════════════
# CONFIGURACION — Dataclasses de entrada
# ═══════════════════════════════════════════════════════════════════════

@dataclass
class OperatorConfig:
    """Rol 31 RRHH + Rol 36 Psicologia + Rol 35 MTM."""
    operator_id: str
    name: str
    iluo_level: str = "I"                # I/L/U/O
    shift: str = "morning"               # morning/afternoon/night
    max_hours_per_shift: float = 8.0
    fatigue_rate: float = 0.02           # Incremento fatiga/hora (IFC)
    base_efficiency: float = 1.0         # 1.0 = 100% productivo
    quality_skill: float = 0.99          # Probabilidad de pieza OK (ILUO-dependiente)
    multi_machine_capable: bool = False  # Puede operar 2+ maquinas
    salary_group: str = "GP4"            # Convenio Colectivo GP1-GP7
    chr_eur_hour: float = 25.0           # Coste Hora Real
    wellbeing_score: float = 8.0         # 0-10 (Rol 36: flow state)
    consecutive_days: int = 0            # Dias consecutivos (para IFC)


@dataclass
class MachineConfig:
    """Rol 34 Estampacion + Rol 6 PLC + Rol 7 Predictivo + Rol 12 Hardware."""
    machine_id: str
    name: str
    machine_type: str = "press"          # press/cnc/edm/grinder/saw
    max_force_tons: float = 200.0
    strokes_per_minute: float = 30.0
    # Fiabilidad — Weibull (Rol 7 Predictivo)
    mtbf_hours: float = 200.0
    mttr_hours: float = 4.0
    weibull_shape: float = 1.5           # beta > 1 = desgaste, < 1 = mortalidad infantil
    weibull_scale: float = 200.0         # eta = vida caracteristica
    condition_score: float = 95.0        # 0-100 (estado actual)
    condition_degradation_per_hour: float = 0.01  # Degradacion/hora operativa
    # SMED (Rol 30 Organizador + Rol 35 MTM)
    smed_internal_minutes: float = 30.0  # Tareas con maquina parada
    smed_external_minutes: float = 15.0  # Tareas con maquina en marcha
    smed_variability: float = 0.15       # Coeficiente variacion
    # Energia (Rol 17 Sostenibilidad)
    idle_power_kw: float = 5.0           # Consumo en vacio
    active_power_kw: float = 45.0        # Consumo en produccion
    power_factor: float = 0.85           # Factor de potencia
    # Costes (Rol 21 Financiero)
    cost_per_hour_eur: float = 80.0      # Coste maquina/hora
    target_oee_pct: float = 85.0
    # Mantenimiento preventivo (Rol 7)
    preventive_interval_hours: float = 500.0
    preventive_duration_hours: float = 2.0
    hours_since_last_preventive: float = 0.0
    # 5S (Rol 46)
    order_index_5s: float = 0.9          # 0-1 (1=perfecto orden)
    # Servo profile (Rol 34)
    has_servo: bool = False
    servo_precision_pct: float = 95.0


@dataclass
class DieConfig:
    """Rol 25 Diseno + Rol 27 Mto Troqueles + Rol 28 Matricero + Rol 29 Seguimiento."""
    die_id: str
    die_number: str
    press_force_tons: float = 150.0
    num_stages: int = 4
    # Desgaste (Rol 27 + calculo Weibull)
    max_strokes: int = 50000
    current_strokes: int = 0
    wear_weibull_shape: float = 2.0      # Desgaste acelerado
    wear_weibull_scale: float = 50000.0
    # Afilado (Rol 27)
    regrind_count: int = 0
    max_regrinds: int = 8
    regrind_time_hours: float = 8.0
    current_length_mm: float = 80.0      # Longitud actual punzon
    min_safe_length_mm: float = 60.0     # Longitud minima segura (CRITICO)
    length_loss_per_regrind_mm: float = 2.5
    # Componentes criticos
    num_critical_components: int = 3
    component_failure_rate: float = 0.001  # Por 1000 golpes
    # Calidad
    nominal_scrap_rate: float = 0.012    # 1.2% scrap nominal
    scrap_increase_per_wear_pct: float = 0.005  # Scrap sube con desgaste
    # Coste
    fabrication_cost_eur: float = 25000.0
    regrind_cost_eur: float = 800.0


@dataclass
class MaterialConfig:
    """Rol 9 Logistica + Rol 13 Procesos Estampacion."""
    material_id: str
    name: str                            # e.g. "Acero DC04 1.5mm"
    thickness_mm: float = 1.5
    width_mm: float = 200.0
    tensile_strength_mpa: float = 280.0
    yield_strength_mpa: float = 180.0
    cost_per_kg_eur: float = 0.85
    density_kg_m3: float = 7850.0
    stock_kg: float = 5000.0             # Stock actual
    min_stock_kg: float = 1000.0         # Stock minimo
    reorder_quantity_kg: float = 10000.0
    lead_time_days: float = 5.0          # Plazo proveedor
    coil_weight_kg: float = 2500.0       # Peso por bobina


@dataclass
class SparePartConfig:
    """Rol 27 Mto Troqueles + Rol 9 Logistica."""
    part_id: str
    name: str
    die_id: str                          # Troquel al que pertenece
    current_stock: int = 5
    min_stock: int = 2
    reorder_point: int = 3
    reorder_quantity: int = 10
    lead_time_days: float = 15.0
    unit_cost_eur: float = 150.0
    is_critical: bool = True
    # Anti-canibalismo (Mig 180)
    is_interchangeable: bool = False
    interchangeable_with: list = field(default_factory=list)


@dataclass
class SubcontractPhaseConfig:
    """Rol 29 Seguimiento Externo."""
    phase_id: str
    service_type: str = "tratamiento_termico"  # afilado/recubrimiento/tratamiento/mecanizado
    supplier_name: str = ""
    lead_time_days_mean: float = 10.0
    lead_time_days_std: float = 3.0      # Variabilidad proveedor
    cost_eur: float = 500.0
    quality_acceptance_rate: float = 0.95  # 95% pasan control
    requires_certificate: bool = True


@dataclass
class EnvironmentConfig:
    """Rol 17 Sostenibilidad + Rol 20 IoT."""
    base_temperature_c: float = 22.0
    temperature_variation_c: float = 5.0   # Variacion diaria
    base_humidity_pct: float = 45.0
    humidity_variation_pct: float = 15.0
    # Impacto en calidad (fuera de rango = +scrap)
    temp_ok_min: float = 18.0
    temp_ok_max: float = 28.0
    humidity_ok_min: float = 30.0
    humidity_ok_max: float = 60.0
    quality_penalty_per_degree: float = 0.002  # +0.2% scrap por grado fuera
    # Energia
    co2_kg_per_kwh: float = 0.233        # Factor emision red electrica
    electricity_cost_eur_per_kwh: float = 0.12


@dataclass
class ProductionOrder:
    """Orden de fabricacion."""
    order_id: str
    die_id: str
    material_id: str = ""
    quantity: int = 10000
    due_date_hours: float = 168.0
    priority: int = 3                    # 1=urgente, 5=baja
    customer_name: str = ""
    requires_ppap: bool = False          # Nivel PPAP exigido
    margin_pct: float = 15.0            # Margen objetivo
    pieces_per_kg: float = 50.0         # Piezas por kg de material


@dataclass
class SimulationConfig:
    """Configuracion global de la simulacion."""
    simulation_hours: float = 168.0      # 1 semana
    seed: int = 42
    # Turnos
    shifts_per_day: int = 2              # 2 turnos (manana + tarde)
    hours_per_shift: float = 8.0
    # 5S
    cleaning_5s_minutes_per_shift: float = 15.0  # Parada 5S por turno
    five_s_audit_interval_hours: float = 24.0
    # Calidad SPC
    spc_sample_interval_pieces: int = 500  # Muestra cada 500 piezas
    spc_subgroup_size: int = 5
    cpk_target: float = 1.33            # Objetivo Cpk
    western_electric_enabled: bool = True
    # Financiero
    overhead_pct: float = 25.0          # Gastos generales
    # Sostenibilidad
    co2_target_kg_per_1000_pieces: float = 5.0
    # Penalizacion por retraso entrega
    late_delivery_penalty_eur_per_day: float = 500.0


# ═══════════════════════════════════════════════════════════════════════
# RESULTADOS — Estructura de salida completa
# ═══════════════════════════════════════════════════════════════════════

@dataclass
class OEEMetrics:
    availability: float = 0.0
    performance: float = 0.0
    quality: float = 0.0
    overall: float = 0.0

@dataclass
class EnergyMetrics:
    total_kwh: float = 0.0
    idle_kwh: float = 0.0
    active_kwh: float = 0.0
    co2_total_kg: float = 0.0
    co2_per_1000_pieces: float = 0.0
    energy_cost_eur: float = 0.0
    avg_power_factor: float = 0.0
    peak_power_kw: float = 0.0

@dataclass
class QualityMetrics:
    total_inspections: int = 0
    cpk_values: list = field(default_factory=list)
    cpk_average: float = 0.0
    cpk_minimum: float = 0.0
    western_electric_violations: int = 0
    nc_events: int = 0
    containment_actions: int = 0
    scrap_by_reason: dict = field(default_factory=dict)
    quality_stops: int = 0
    ppap_compliance: bool = True

@dataclass
class CostMetrics:
    material_cost_eur: float = 0.0
    labor_cost_eur: float = 0.0
    machine_cost_eur: float = 0.0
    energy_cost_eur: float = 0.0
    spare_parts_cost_eur: float = 0.0
    regrind_cost_eur: float = 0.0
    subcontract_cost_eur: float = 0.0
    scrap_cost_eur: float = 0.0
    overhead_eur: float = 0.0
    late_penalty_eur: float = 0.0
    total_cost_eur: float = 0.0
    cost_per_piece_eur: float = 0.0
    margin_real_pct: float = 0.0
    roi_simulation: float = 0.0

@dataclass
class MaintenanceMetrics:
    preventive_events: int = 0
    preventive_hours: float = 0.0
    corrective_events: int = 0
    corrective_hours: float = 0.0
    predictive_alerts: int = 0
    regrind_events: int = 0
    regrind_hours: float = 0.0
    spare_parts_consumed: int = 0
    spare_stockouts: int = 0
    die_end_of_life_events: int = 0

@dataclass
class LogisticsMetrics:
    material_reorders: int = 0
    spare_reorders: int = 0
    material_stockout_hours: float = 0.0
    spare_stockout_hours: float = 0.0
    jit_compliance_pct: float = 0.0
    subcontract_orders_sent: int = 0
    subcontract_orders_late: int = 0
    subcontract_rejections: int = 0

@dataclass
class RRHHMetrics:
    total_operator_hours: float = 0.0
    avg_fatigue_end_shift: float = 0.0
    max_fatigue_reached: float = 0.0
    fatigue_warnings: int = 0
    iluo_insufficient_events: int = 0
    wellbeing_avg: float = 0.0
    operator_utilization: dict = field(default_factory=dict)
    pgo_recognitions: int = 0

@dataclass
class LeanMetrics:
    total_smed_events: int = 0
    total_smed_hours: float = 0.0
    avg_smed_minutes: float = 0.0
    best_smed_minutes: float = 999.0
    worst_smed_minutes: float = 0.0
    cleaning_5s_hours: float = 0.0
    muda_detected: dict = field(default_factory=dict)  # tipo: horas
    bottleneck_machine: str = ""
    bottleneck_hours: float = 0.0
    value_add_ratio: float = 0.0        # Tiempo valor anadido / total

@dataclass
class EnvironmentMetrics:
    avg_temperature_c: float = 0.0
    max_temperature_c: float = 0.0
    min_temperature_c: float = 0.0
    avg_humidity_pct: float = 0.0
    out_of_range_hours: float = 0.0
    environmental_scrap_pct: float = 0.0

@dataclass
class SimulationResults:
    """Resultados completos — 46 expertos satisfechos."""
    # General
    total_hours: float = 0.0
    total_pieces_produced: int = 0
    total_good_pieces: int = 0
    total_scrap: int = 0
    scrap_rate_pct: float = 0.0
    orders_completed: int = 0
    orders_late: int = 0
    on_time_delivery_pct: float = 0.0
    # Sub-metricas
    oee: OEEMetrics = field(default_factory=OEEMetrics)
    energy: EnergyMetrics = field(default_factory=EnergyMetrics)
    quality: QualityMetrics = field(default_factory=QualityMetrics)
    costs: CostMetrics = field(default_factory=CostMetrics)
    maintenance: MaintenanceMetrics = field(default_factory=MaintenanceMetrics)
    logistics: LogisticsMetrics = field(default_factory=LogisticsMetrics)
    rrhh: RRHHMetrics = field(default_factory=RRHHMetrics)
    lean: LeanMetrics = field(default_factory=LeanMetrics)
    environment: EnvironmentMetrics = field(default_factory=EnvironmentMetrics)
    # Por maquina
    machine_utilization: dict = field(default_factory=dict)
    machine_oee: dict = field(default_factory=dict)
    machine_condition_end: dict = field(default_factory=dict)
    # Timeline
    timeline: list = field(default_factory=list)
    # Alertas criticas
    critical_alerts: list = field(default_factory=list)
    # Resumen expertos
    expert_insights: list = field(default_factory=list)


# ═══════════════════════════════════════════════════════════════════════
# SUBSISTEMAS DE SIMULACION
# ═══════════════════════════════════════════════════════════════════════

class OperatorSim:
    """Simula un operario con fatiga IFC, ILUO y bienestar."""

    def __init__(self, config: OperatorConfig, rng: random.Random):
        self.cfg = config
        self.rng = rng
        self.fatigue = 0.0               # 0-1 (1=agotado)
        self.hours_worked_shift = 0.0
        self.hours_worked_total = 0.0
        self.iluo_num = {"O": 0.7, "U": 0.8, "L": 0.9, "I": 1.0}.get(config.iluo_level, 1.0)

    @property
    def effective_efficiency(self) -> float:
        """Eficiencia real = base * ILUO * (1-fatiga) * wellbeing."""
        fatigue_factor = max(0.6, 1.0 - self.fatigue * 0.4)
        wellbeing_factor = 0.8 + (self.cfg.wellbeing_score / 10.0) * 0.2
        return self.cfg.base_efficiency * self.iluo_num * fatigue_factor * wellbeing_factor

    @property
    def effective_quality(self) -> float:
        """Calidad efectiva baja con fatiga y ILUO bajo."""
        fatigue_penalty = self.fatigue * 0.03  # Hasta 3% mas scrap por fatiga
        return max(0.9, self.cfg.quality_skill * self.iluo_num - fatigue_penalty)

    def work_hours(self, hours: float):
        self.hours_worked_shift += hours
        self.hours_worked_total += hours
        self.fatigue = min(1.0, self.fatigue + hours * self.cfg.fatigue_rate)
        # Fatiga acumulada por dias consecutivos
        if self.cfg.consecutive_days > 5:
            self.fatigue = min(1.0, self.fatigue + 0.01 * (self.cfg.consecutive_days - 5))

    def rest_between_shifts(self):
        self.fatigue = max(0.0, self.fatigue - 0.5)
        self.hours_worked_shift = 0.0

    @property
    def is_fatigued(self) -> bool:
        return self.fatigue > 0.7

    @property
    def can_operate(self) -> bool:
        return self.cfg.iluo_level != "O"


class MachineSim:
    """Simula una maquina con degradacion Weibull, energia y mantenimiento."""

    def __init__(self, env: simpy.Environment, config: MachineConfig,
                 results: SimulationResults, rng: random.Random):
        self.env = env
        self.cfg = config
        self.results = results
        self.rng = rng
        self.resource = simpy.Resource(env, capacity=1)
        self.condition = config.condition_score
        self.operating_hours = 0.0
        self.idle_hours = 0.0
        self.planned_time = 0.0
        self.operating_time = 0.0
        self.ideal_pieces = 0
        self.actual_pieces = 0
        self.good_pieces = 0
        self.current_die: Optional[DieConfig] = None
        self.hours_since_preventive = config.hours_since_last_preventive
        self.total_energy_kwh = 0.0
        self.downtime_by_category: dict[str, float] = {}
        self.smed_times: list[float] = []

    def _weibull_failure_time(self) -> float:
        """Tiempo hasta fallo usando distribucion Weibull."""
        u = self.rng.random()
        t = self.cfg.weibull_scale * (-math.log(1 - u)) ** (1.0 / self.cfg.weibull_shape)
        # Ajustar por condicion actual (peor condicion = fallo antes)
        condition_factor = self.condition / 100.0
        return max(1.0, t * condition_factor)

    def _add_downtime(self, category: str, hours: float):
        self.downtime_by_category[category] = self.downtime_by_category.get(category, 0) + hours

    def _consume_energy(self, hours: float, is_active: bool):
        if is_active:
            kwh = self.cfg.active_power_kw * hours
            self.results.energy.active_kwh += kwh
        else:
            kwh = self.cfg.idle_power_kw * hours
            self.results.energy.idle_kwh += kwh
        self.total_energy_kwh += kwh
        self.results.energy.total_kwh += kwh
        self.results.energy.peak_power_kw = max(
            self.results.energy.peak_power_kw, self.cfg.active_power_kw
        )

    def degrade(self, hours: float):
        """Degradacion continua de la condicion."""
        self.condition = max(0, self.condition - hours * self.cfg.condition_degradation_per_hour)
        self.hours_since_preventive += hours

    def needs_preventive(self) -> bool:
        return self.hours_since_preventive >= self.cfg.preventive_interval_hours

    def do_preventive(self):
        """Mantenimiento preventivo: restaura condicion."""
        self.condition = min(100, self.condition + 30)
        self.hours_since_preventive = 0


class DieSim:
    """Simula troquel con desgaste no-lineal, afilado y componentes."""

    def __init__(self, config: DieConfig, rng: random.Random):
        self.cfg = config
        self.rng = rng
        self.strokes = config.current_strokes
        self.regrinds = config.regrind_count
        self.length_mm = config.current_length_mm
        self.is_end_of_life = False
        self.component_failures = 0

    @property
    def wear_pct(self) -> float:
        """Porcentaje de desgaste (0-100) con curva no-lineal Weibull."""
        if self.cfg.max_strokes <= 0:
            return 100.0
        x = self.strokes / self.cfg.max_strokes
        # Weibull CDF: desgaste acelerado al final
        wear = 1.0 - math.exp(-(x ** self.cfg.wear_weibull_shape))
        return min(100.0, wear * 100.0)

    @property
    def current_scrap_rate(self) -> float:
        """Tasa scrap sube con el desgaste."""
        base = self.cfg.nominal_scrap_rate
        wear_factor = (self.wear_pct / 100.0) * self.cfg.scrap_increase_per_wear_pct * 10
        # Mas regrinds = ligeramente peor calidad
        regrind_factor = self.regrinds * 0.001
        return min(0.15, base + wear_factor + regrind_factor)

    def needs_regrind(self) -> bool:
        return self.strokes >= self.cfg.max_strokes and not self.is_end_of_life

    def can_regrind(self) -> bool:
        if self.regrinds >= self.cfg.max_regrinds:
            return False
        if self.length_mm - self.cfg.length_loss_per_regrind_mm < self.cfg.min_safe_length_mm:
            return False
        return True

    def do_regrind(self):
        self.strokes = 0
        self.regrinds += 1
        self.length_mm -= self.cfg.length_loss_per_regrind_mm

    def add_strokes(self, n: int) -> int:
        """Anade golpes, retorna fallos de componentes."""
        self.strokes += n
        # Fallo de componentes criticos (probabilistico)
        failures = 0
        for _ in range(self.cfg.num_critical_components):
            if self.rng.random() < self.cfg.component_failure_rate * (n / 1000.0):
                failures += 1
                self.component_failures += 1
        return failures


class MaterialStock:
    """Simula stock de material con reorder y lead time."""

    def __init__(self, config: MaterialConfig, rng: random.Random):
        self.cfg = config
        self.rng = rng
        self.stock_kg = config.stock_kg
        self.pending_orders: list[tuple[float, float]] = []  # (arrival_time, qty_kg)
        self.total_consumed_kg = 0.0
        self.stockout_events = 0

    def consume(self, pieces: int, env_now: float) -> tuple[bool, float]:
        """Consume material. Retorna (exito, kg_consumidos)."""
        kg_needed = pieces / self.cfg.pieces_per_kg if hasattr(self.cfg, 'pieces_per_kg') else pieces * 0.02
        # Recibir pedidos pendientes
        arrived = [o for o in self.pending_orders if o[0] <= env_now]
        for _, qty in arrived:
            self.stock_kg += qty
        self.pending_orders = [o for o in self.pending_orders if o[0] > env_now]

        if self.stock_kg >= kg_needed:
            self.stock_kg -= kg_needed
            self.total_consumed_kg += kg_needed
            return True, kg_needed
        else:
            self.stockout_events += 1
            return False, 0.0

    def check_reorder(self, env_now: float):
        """Lanza pedido si bajo minimo."""
        if self.stock_kg <= self.cfg.min_stock_kg and not self.pending_orders:
            lead_hours = self.cfg.lead_time_days * 24
            variation = self.rng.gauss(1.0, 0.2)
            arrival = env_now + max(24, lead_hours * variation)
            self.pending_orders.append((arrival, self.cfg.reorder_quantity_kg))


class SparePartStock:
    """Simula stock de recambios con reorder y anti-canibalismo."""

    def __init__(self, config: SparePartConfig, rng: random.Random):
        self.cfg = config
        self.rng = rng
        self.stock = config.current_stock
        self.pending_orders: list[tuple[float, int]] = []
        self.consumed = 0
        self.stockouts = 0

    def consume(self, qty: int, env_now: float) -> bool:
        # Recibir pedidos
        arrived = [o for o in self.pending_orders if o[0] <= env_now]
        for _, q in arrived:
            self.stock += q
        self.pending_orders = [o for o in self.pending_orders if o[0] > env_now]

        if self.stock >= qty:
            self.stock -= qty
            self.consumed += qty
            return True
        self.stockouts += 1
        return False

    def check_reorder(self, env_now: float):
        if self.stock <= self.cfg.reorder_point and not self.pending_orders:
            lead_hours = self.cfg.lead_time_days * 24
            variation = self.rng.gauss(1.0, 0.25)
            arrival = env_now + max(24, lead_hours * variation)
            self.pending_orders.append((arrival, self.cfg.reorder_quantity))

    @property
    def status(self) -> SparePartStatus:
        if self.stock <= 0:
            return SparePartStatus.STOCKOUT
        if self.stock <= self.cfg.min_stock:
            return SparePartStatus.CRITICAL if self.stock <= 1 else SparePartStatus.LOW
        return SparePartStatus.OK


class SPCController:
    """Simula control SPC con Cpk y 6 reglas Western Electric."""

    def __init__(self, config: SimulationConfig, rng: random.Random):
        self.cfg = config
        self.rng = rng
        self.measurements: list[float] = []
        self.subgroup_means: list[float] = []
        self.violations = 0
        self.inspections = 0

    def inspect(self, nominal: float, tolerance: float, actual_scrap_rate: float) -> tuple[float, bool]:
        """Toma muestra SPC. Retorna (cpk, hay_violacion_WE)."""
        self.inspections += 1
        # Simular mediciones del subgrupo
        process_std = tolerance / 3.0 * (1 + actual_scrap_rate * 5)
        subgroup = [self.rng.gauss(nominal, process_std) for _ in range(self.cfg.spc_subgroup_size)]
        mean = sum(subgroup) / len(subgroup)
        self.subgroup_means.append(mean)
        self.measurements.extend(subgroup)

        # Cpk
        if process_std > 0:
            cpu = (nominal + tolerance - mean) / (3 * process_std)
            cpl = (mean - (nominal - tolerance)) / (3 * process_std)
            cpk = min(cpu, cpl)
        else:
            cpk = 999.0

        # Western Electric 6 reglas
        we_violation = False
        if self.cfg.western_electric_enabled and len(self.subgroup_means) >= 8:
            we_violation = self._check_western_electric(nominal, process_std)

        if we_violation:
            self.violations += 1

        return cpk, we_violation

    def _check_western_electric(self, center: float, sigma: float) -> bool:
        """6 reglas WE simplificadas."""
        means = self.subgroup_means
        if sigma <= 0:
            return False
        last = means[-1]
        # Regla 1: 1 punto fuera de 3 sigma
        if abs(last - center) > 3 * sigma:
            return True
        # Regla 2: 2 de 3 consecutivos fuera de 2 sigma (mismo lado)
        if len(means) >= 3:
            recent = means[-3:]
            above = sum(1 for m in recent if m > center + 2 * sigma)
            below = sum(1 for m in recent if m < center - 2 * sigma)
            if above >= 2 or below >= 2:
                return True
        # Regla 3: 4 de 5 fuera de 1 sigma (mismo lado)
        if len(means) >= 5:
            recent = means[-5:]
            above = sum(1 for m in recent if m > center + sigma)
            below = sum(1 for m in recent if m < center - sigma)
            if above >= 4 or below >= 4:
                return True
        # Regla 4: 8 consecutivos mismo lado
        if len(means) >= 8:
            recent = means[-8:]
            if all(m > center for m in recent) or all(m < center for m in recent):
                return True
        # Regla 5: 6 consecutivos crecientes o decrecientes
        if len(means) >= 6:
            recent = means[-6:]
            increasing = all(recent[i] < recent[i+1] for i in range(5))
            decreasing = all(recent[i] > recent[i+1] for i in range(5))
            if increasing or decreasing:
                return True
        # Regla 6: 15 consecutivos dentro de 1 sigma (falta de variabilidad)
        if len(means) >= 15:
            recent = means[-15:]
            if all(abs(m - center) < sigma for m in recent):
                return True
        return False

    @property
    def cpk_average(self) -> float:
        cpks = [c for c in self._cpk_history if c < 900]
        return sum(cpks) / len(cpks) if cpks else 0.0

    _cpk_history: list[float] = field(default_factory=list) if False else []

    def record_cpk(self, cpk: float):
        if not hasattr(self, '_cpk_history') or not isinstance(self._cpk_history, list):
            self._cpk_history = []
        self._cpk_history.append(cpk)


class EnvironmentSim:
    """Simula condiciones ambientales y su impacto en calidad."""

    def __init__(self, config: EnvironmentConfig, rng: random.Random):
        self.cfg = config
        self.rng = rng
        self.readings: list[dict] = []

    def get_conditions(self, hour_of_day: float) -> tuple[float, float]:
        """Retorna (temperatura, humedad) segun hora del dia."""
        # Sinusoidal: mas calor por la tarde
        temp_offset = self.cfg.temperature_variation_c * math.sin(
            (hour_of_day - 6) * math.pi / 12
        )
        temp = self.cfg.base_temperature_c + temp_offset + self.rng.gauss(0, 1)
        hum_offset = self.cfg.humidity_variation_pct * math.sin(
            (hour_of_day - 8) * math.pi / 16
        )
        hum = self.cfg.base_humidity_pct + hum_offset + self.rng.gauss(0, 3)
        return round(temp, 1), round(max(10, min(95, hum)), 1)

    def quality_penalty(self, temp: float, humidity: float) -> float:
        """Penalizacion a calidad por condiciones fuera de rango."""
        penalty = 0.0
        if temp < self.cfg.temp_ok_min:
            penalty += (self.cfg.temp_ok_min - temp) * self.cfg.quality_penalty_per_degree
        elif temp > self.cfg.temp_ok_max:
            penalty += (temp - self.cfg.temp_ok_max) * self.cfg.quality_penalty_per_degree
        if humidity < self.cfg.humidity_ok_min:
            penalty += (self.cfg.humidity_ok_min - humidity) * 0.001
        elif humidity > self.cfg.humidity_ok_max:
            penalty += (humidity - self.cfg.humidity_ok_max) * 0.001
        return penalty


# ═══════════════════════════════════════════════════════════════════════
# LINEA DE PRODUCCION — Proceso principal SimPy
# ═══════════════════════════════════════════════════════════════════════

class ProductionLine:
    """Linea de produccion completa: maquina + troquel + operario + entorno."""

    def __init__(self, env: simpy.Environment, machine: MachineSim,
                 spc: SPCController, environment: EnvironmentSim,
                 results: SimulationResults, config: SimulationConfig,
                 rng: random.Random):
        self.env = env
        self.machine = machine
        self.spc = spc
        self.environment = environment
        self.results = results
        self.config = config
        self.rng = rng

    def _log_event(self, event_type: str, **kwargs):
        entry = {
            'time': round(self.env.now, 2),
            'event': event_type,
            'machine': self.machine.cfg.name,
            **{k: v for k, v in kwargs.items() if v is not None}
        }
        if len(self.results.timeline) < 500:
            self.results.timeline.append(entry)

    def setup_die(self, die: DieSim, operator: OperatorSim):
        """SMED: cambio de troquel con variabilidad y 5S impact."""
        internal = self.machine.cfg.smed_internal_minutes / 60.0
        external = self.machine.cfg.smed_external_minutes / 60.0

        # Variabilidad (Rol 35 MTM)
        variation = self.rng.gauss(1.0, self.machine.cfg.smed_variability)
        variation = max(0.6, min(1.8, variation))

        # 5S impact: mal orden = +20% tiempo setup
        five_s_penalty = 1.0 + (1.0 - self.machine.cfg.order_index_5s) * 0.2

        # ILUO impact: operario menos cualificado = +15% setup
        iluo_penalty = 1.0 + (1.0 - operator.iluo_num) * 0.15

        actual_internal = internal * variation * five_s_penalty * iluo_penalty
        actual_external = external * variation  # Externa no afectada por 5S en maquina

        # La maquina solo para en interna
        yield self.env.timeout(actual_internal)

        total_minutes = (actual_internal + actual_external) * 60
        self.machine.smed_times.append(total_minutes)
        self.machine.current_die = die.cfg
        self.machine._add_downtime(DowntimeCategory.SETUP.value, actual_internal)

        # Operario trabaja durante todo el SMED
        operator.work_hours(actual_internal + actual_external)

        # Energia en setup (idle power)
        self.machine._consume_energy(actual_internal, is_active=False)

        self.results.lean.total_smed_events += 1
        self.results.lean.total_smed_hours += actual_internal
        self.results.lean.best_smed_minutes = min(
            self.results.lean.best_smed_minutes, total_minutes
        )
        self.results.lean.worst_smed_minutes = max(
            self.results.lean.worst_smed_minutes, total_minutes
        )

        self._log_event('smed_setup', die=die.cfg.die_number,
                        internal_min=round(actual_internal * 60, 1),
                        external_min=round(actual_external * 60, 1),
                        five_s=round(self.machine.cfg.order_index_5s, 2),
                        operator=operator.cfg.name,
                        iluo=operator.cfg.iluo_level)

    def produce_batch(self, order: ProductionOrder, die: DieSim,
                      operator: OperatorSim, material: Optional[MaterialStock],
                      spare_parts: dict[str, SparePartStock],
                      subcontract_phases: list[SubcontractPhaseConfig]):
        """Produce un lote completo con todos los subsistemas."""

        with self.machine.resource.request() as req:
            yield req

            quantity = order.quantity
            pieces_done = 0
            batch_scrap = 0
            batch_scrap_reasons: dict[str, int] = {}

            # Setup si troquel diferente
            if (self.machine.current_die is None or
                    self.machine.current_die.die_id != die.cfg.die_id):
                yield self.env.process(self.setup_die(die, operator))

            # Producir en sub-lotes (para SPC y checkpoints)
            sub_batch_size = min(quantity, self.config.spc_sample_interval_pieces)

            while pieces_done < quantity:
                current_batch = min(sub_batch_size, quantity - pieces_done)

                # ── Check material disponible ──
                if material:
                    material.check_reorder(self.env.now)
                    success, kg_used = material.consume(current_batch, self.env.now)
                    if not success:
                        wait_hours = 4.0  # Espera reabastecimiento
                        self.machine._add_downtime(DowntimeCategory.MATERIAL_WAIT.value, wait_hours)
                        self._log_event('material_stockout', material=material.cfg.name,
                                        wait_h=wait_hours)
                        self.results.logistics.material_stockout_hours += wait_hours
                        yield self.env.timeout(wait_hours)
                        continue
                    self.results.costs.material_cost_eur += kg_used * material.cfg.cost_per_kg_eur

                # ── Check operario puede operar ──
                if not operator.can_operate:
                    self.results.rrhh.iluo_insufficient_events += 1
                    self._log_event('iluo_insufficient', operator=operator.cfg.name,
                                    iluo=operator.cfg.iluo_level)
                    self.results.critical_alerts.append(
                        f"[ILUO] {operator.cfg.name} nivel {operator.cfg.iluo_level} insuficiente"
                    )
                    break

                # ── Check fatiga operario ──
                if operator.is_fatigued:
                    self.results.rrhh.fatigue_warnings += 1
                    self._log_event('fatigue_warning', operator=operator.cfg.name,
                                    fatigue=round(operator.fatigue, 2))

                # ── Check mantenimiento preventivo ──
                if self.machine.needs_preventive():
                    prev_time = self.machine.cfg.preventive_duration_hours
                    yield self.env.timeout(prev_time)
                    self.machine.do_preventive()
                    self.machine._add_downtime(DowntimeCategory.MAINTENANCE.value, prev_time)
                    self.machine._consume_energy(prev_time, is_active=False)
                    self.results.maintenance.preventive_events += 1
                    self.results.maintenance.preventive_hours += prev_time
                    self._log_event('preventive_maintenance', duration_h=round(prev_time, 1),
                                    condition_after=round(self.machine.condition, 1))

                # ── Condiciones ambientales ──
                hour_of_day = self.env.now % 24
                temp, humidity = self.environment.get_conditions(hour_of_day)
                env_penalty = self.environment.quality_penalty(temp, humidity)
                if env_penalty > 0:
                    self.results.environment.out_of_range_hours += (
                        current_batch / (self.machine.cfg.strokes_per_minute * 60)
                    )

                # ── Tiempo de produccion ──
                strokes_per_hour = self.machine.cfg.strokes_per_minute * 60
                theoretical_time = current_batch / strokes_per_hour

                # Performance factor (operario + maquina condicion)
                perf_factor = operator.effective_efficiency
                machine_condition_factor = self.machine.condition / 100.0
                actual_perf = perf_factor * machine_condition_factor
                actual_perf = max(0.5, min(1.0, actual_perf * self.rng.gauss(1.0, 0.03)))
                actual_time = theoretical_time / actual_perf

                # ── Simular averia (Weibull) ──
                breakdown_time = 0.0
                time_to_failure = self.machine._weibull_failure_time()
                if self.machine.operating_hours + actual_time > time_to_failure:
                    # Averia durante produccion
                    repair_time = self.rng.expovariate(1.0 / self.machine.cfg.mttr_hours)
                    repair_time = max(0.5, min(repair_time, self.machine.cfg.mttr_hours * 3))
                    breakdown_time = repair_time

                    # Necesita recambio?
                    spare_needed = self.rng.random() < 0.3
                    spare_available = True
                    if spare_needed:
                        # Buscar recambio del troquel
                        relevant_spares = [sp for sp in spare_parts.values()
                                           if sp.cfg.die_id == die.cfg.die_id]
                        if relevant_spares:
                            sp = self.rng.choice(relevant_spares)
                            sp.check_reorder(self.env.now)
                            spare_available = sp.consume(1, self.env.now)
                            if spare_available:
                                self.results.maintenance.spare_parts_consumed += 1
                                self.results.costs.spare_parts_cost_eur += sp.cfg.unit_cost_eur
                            else:
                                self.results.maintenance.spare_stockouts += 1
                                extra_wait = sp.cfg.lead_time_days * 24 * 0.1  # Espera parcial
                                breakdown_time += extra_wait
                                self.machine._add_downtime(
                                    DowntimeCategory.SUBCONTRACT_WAIT.value, extra_wait
                                )
                                self._log_event('spare_stockout', part=sp.cfg.name,
                                                die=die.cfg.die_number)

                    self.machine.condition = max(0, self.machine.condition - 5)
                    self.machine._add_downtime(DowntimeCategory.BREAKDOWN.value, breakdown_time)
                    self.results.maintenance.corrective_events += 1
                    self.results.maintenance.corrective_hours += breakdown_time
                    self._log_event('breakdown', duration_h=round(breakdown_time, 1),
                                    spare_needed=spare_needed, spare_available=spare_available,
                                    condition=round(self.machine.condition, 1))

                # ── Calidad: calcular scrap ──
                base_scrap = die.current_scrap_rate
                operator_quality = operator.effective_quality
                total_scrap_rate = base_scrap + (1 - operator_quality) + env_penalty

                # 5S impact en calidad
                five_s_scrap = (1 - self.machine.cfg.order_index_5s) * 0.005
                total_scrap_rate += five_s_scrap
                total_scrap_rate = max(0.001, min(0.2, total_scrap_rate))

                good = int(current_batch * (1 - total_scrap_rate))
                scrap = current_batch - good

                # Clasificar scrap por razon
                if scrap > 0:
                    reasons = self._classify_scrap(scrap, die, operator, env_penalty, five_s_scrap)
                    for reason, count in reasons.items():
                        batch_scrap_reasons[reason] = batch_scrap_reasons.get(reason, 0) + count
                        self.results.quality.scrap_by_reason[reason] = (
                            self.results.quality.scrap_by_reason.get(reason, 0) + count
                        )

                # ── Desgaste troquel ──
                component_failures = die.add_strokes(current_batch)
                if component_failures > 0:
                    # Fallo de componente = parada + reemplazo
                    comp_repair = component_failures * 2.0  # 2h por componente
                    yield self.env.timeout(comp_repair)
                    self.machine._add_downtime(DowntimeCategory.BREAKDOWN.value, comp_repair)
                    self.results.maintenance.corrective_events += component_failures
                    self.results.maintenance.corrective_hours += comp_repair
                    self._log_event('component_failure', die=die.cfg.die_number,
                                    failures=component_failures)

                # ── Afilado de troquel ──
                regrind_time = 0.0
                if die.needs_regrind():
                    if die.can_regrind():
                        regrind_time = die.cfg.regrind_time_hours
                        die.do_regrind()
                        self.machine._add_downtime(DowntimeCategory.REGRIND.value, regrind_time)
                        self.results.maintenance.regrind_events += 1
                        self.results.maintenance.regrind_hours += regrind_time
                        self.results.costs.regrind_cost_eur += die.cfg.regrind_cost_eur
                        self._log_event('regrind', die=die.cfg.die_number,
                                        regrind_count=die.regrinds,
                                        length_mm=round(die.length_mm, 1))
                    else:
                        # Fin de vida del troquel
                        die.is_end_of_life = True
                        self.results.maintenance.die_end_of_life_events += 1
                        reason = "max_regrinds" if die.regrinds >= die.cfg.max_regrinds else "min_length"
                        self.results.critical_alerts.append(
                            f"[DIE EOL] {die.cfg.die_number} fin de vida ({reason}). "
                            f"Longitud: {die.length_mm:.1f}mm, Afilados: {die.regrinds}"
                        )
                        self._log_event('die_end_of_life', die=die.cfg.die_number,
                                        reason=reason, length_mm=round(die.length_mm, 1),
                                        regrinds=die.regrinds)
                        break

                # ── Alerta predictiva por condicion ──
                if self.machine.condition < 50:
                    self.results.maintenance.predictive_alerts += 1
                    self._log_event('predictive_alert', condition=round(self.machine.condition, 1))

                # ── SPC inspection ──
                cpk_value = 0.0
                we_violation = False
                if pieces_done % self.config.spc_sample_interval_pieces == 0:
                    cpk_value, we_violation = self.spc.inspect(
                        nominal=50.0, tolerance=0.5, actual_scrap_rate=total_scrap_rate
                    )
                    self.spc.record_cpk(cpk_value)
                    self.results.quality.total_inspections += 1
                    self.results.quality.cpk_values.append(round(cpk_value, 3))

                    if we_violation:
                        self.results.quality.western_electric_violations += 1
                        self.results.quality.quality_stops += 1
                        # Parada por calidad: 30 min
                        q_stop_time = 0.5
                        yield self.env.timeout(q_stop_time)
                        self.machine._add_downtime(DowntimeCategory.QUALITY_STOP.value, q_stop_time)
                        self._log_event('spc_violation', cpk=round(cpk_value, 3),
                                        stop_min=30)

                    if cpk_value < self.config.cpk_target and cpk_value < 900:
                        self.results.quality.nc_events += 1
                        self._log_event('cpk_below_target', cpk=round(cpk_value, 3),
                                        target=self.config.cpk_target)

                # ── Tiempos totales ──
                total_time = actual_time + breakdown_time + regrind_time
                yield self.env.timeout(actual_time + breakdown_time + regrind_time)

                # ── Actualizaciones metricas ──
                self.machine.operating_hours += actual_time
                self.machine.operating_time += actual_time
                self.machine.planned_time += total_time
                self.machine.ideal_pieces += current_batch
                self.machine.actual_pieces += current_batch
                self.machine.good_pieces += good
                self.machine.degrade(actual_time)

                # Energia produccion
                self.machine._consume_energy(actual_time, is_active=True)
                self.machine._consume_energy(breakdown_time + regrind_time, is_active=False)

                # Operario
                operator.work_hours(actual_time)
                self.results.costs.labor_cost_eur += actual_time * operator.cfg.chr_eur_hour
                self.results.costs.machine_cost_eur += total_time * self.machine.cfg.cost_per_hour_eur

                pieces_done += current_batch
                batch_scrap += scrap

                self.results.total_pieces_produced += current_batch
                self.results.total_good_pieces += good
                self.results.total_scrap += scrap

            # ── Fases subcontratadas ──
            for sub_phase in subcontract_phases:
                if sub_phase.phase_id and die.cfg.die_id:
                    lead_hours = max(1, self.rng.gauss(
                        sub_phase.lead_time_days_mean * 24,
                        sub_phase.lead_time_days_std * 24
                    ))
                    self.results.costs.subcontract_cost_eur += sub_phase.cost_eur
                    self.results.logistics.subcontract_orders_sent += 1

                    # Calidad subcontratista
                    if self.rng.random() > sub_phase.quality_acceptance_rate:
                        self.results.logistics.subcontract_rejections += 1
                        self._log_event('subcontract_rejection', supplier=sub_phase.supplier_name,
                                        service=sub_phase.service_type)

            # ── Log produccion completada ──
            self._log_event('production_complete', die=die.cfg.die_number,
                            order=order.order_id, quantity=pieces_done,
                            good=pieces_done - batch_scrap, scrap=batch_scrap,
                            scrap_rate=round(batch_scrap / max(1, pieces_done) * 100, 2))

    def _classify_scrap(self, scrap: int, die: DieSim,
                        operator: OperatorSim, env_penalty: float,
                        five_s_scrap: float) -> dict[str, int]:
        """Clasifica scrap por causa raiz (Rol 8 IATF + Rol 24 Calidad)."""
        reasons: dict[str, int] = {}
        remaining = scrap

        # Proporcion por causa
        wear_pct = die.wear_pct / 100.0 * 0.4
        operator_pct = (1 - operator.effective_quality) * 3
        env_pct = env_penalty * 5
        five_s_pct = five_s_scrap * 10
        setup_pct = 0.1 if self.rng.random() < 0.05 else 0
        material_pct = 0.05

        total_weight = wear_pct + operator_pct + env_pct + five_s_pct + setup_pct + material_pct + 0.01
        for reason, weight in [
            (ScrapReason.TOOL_WEAR.value, wear_pct),
            (ScrapReason.OPERATOR_ERROR.value, operator_pct),
            (ScrapReason.ENVIRONMENTAL.value, env_pct),
            (ScrapReason.SURFACE.value, five_s_pct),
            (ScrapReason.SETUP.value, setup_pct),
            (ScrapReason.MATERIAL.value, material_pct),
            (ScrapReason.DIMENSIONAL.value, 0.01),
        ]:
            count = int(remaining * weight / total_weight)
            if count > 0:
                reasons[reason] = count
                remaining -= count

        if remaining > 0:
            reasons[ScrapReason.DIMENSIONAL.value] = reasons.get(
                ScrapReason.DIMENSIONAL.value, 0
            ) + remaining

        return reasons


# ═══════════════════════════════════════════════════════════════════════
# PROCESOS AUXILIARES
# ═══════════════════════════════════════════════════════════════════════

def _cleaning_5s_process(env: simpy.Environment, machines: list[MachineSim],
                         config: SimulationConfig, results: SimulationResults):
    """Proceso 5S: limpieza periodica que mejora el indice de orden."""
    while True:
        yield env.timeout(config.hours_per_shift)
        clean_time = config.cleaning_5s_minutes_per_shift / 60.0
        for machine in machines:
            # Limpiar mejora 5S
            machine.cfg.order_index_5s = min(1.0, machine.cfg.order_index_5s + 0.02)
            machine._add_downtime(DowntimeCategory.CLEANING_5S.value, clean_time)
        results.lean.cleaning_5s_hours += clean_time * len(machines)


def _five_s_degradation_process(env: simpy.Environment, machines: list[MachineSim],
                                config: SimulationConfig):
    """El orden 5S se degrada naturalmente con el uso."""
    while True:
        yield env.timeout(1.0)  # Cada hora
        for machine in machines:
            if machine.operating_hours > 0:
                machine.cfg.order_index_5s = max(0.5, machine.cfg.order_index_5s - 0.003)


def _shift_change_process(env: simpy.Environment, operators: list[OperatorSim],
                          config: SimulationConfig, results: SimulationResults):
    """Cambio de turno: descanso operarios, reconocimientos PGO."""
    while True:
        yield env.timeout(config.hours_per_shift)
        for op in operators:
            op.rest_between_shifts()
            # PGO: reconocimiento aleatorio (bienestar)
            if op.rng.random() < 0.1:
                op.cfg.wellbeing_score = min(10, op.cfg.wellbeing_score + 0.2)
                results.rrhh.pgo_recognitions += 1


def _environment_monitor_process(env: simpy.Environment, environment: EnvironmentSim,
                                 results: SimulationResults):
    """Monitoriza condiciones ambientales cada hora."""
    temps = []
    humidities = []
    while True:
        hour = env.now % 24
        temp, hum = environment.get_conditions(hour)
        temps.append(temp)
        humidities.append(hum)
        results.environment.avg_temperature_c = sum(temps) / len(temps)
        results.environment.max_temperature_c = max(temps)
        results.environment.min_temperature_c = min(temps)
        results.environment.avg_humidity_pct = sum(humidities) / len(humidities)
        yield env.timeout(1.0)


# ═══════════════════════════════════════════════════════════════════════
# PLANIFICADOR — Scheduler de ordenes
# ═══════════════════════════════════════════════════════════════════════

def _order_scheduler(env: simpy.Environment, orders: list[ProductionOrder],
                     lines: list[ProductionLine], dies: dict[str, DieSim],
                     operators: list[OperatorSim],
                     materials: dict[str, MaterialStock],
                     spare_parts: dict[str, SparePartStock],
                     subcontract_phases: list[SubcontractPhaseConfig],
                     results: SimulationResults, config: SimulationConfig):
    """Planificador con prioridad, compatibilidad tonelaje y ILUO."""
    sorted_orders = sorted(orders, key=lambda o: (o.priority, o.due_date_hours))

    op_idx = 0
    for order in sorted_orders:
        die = dies.get(order.die_id)
        if not die or die.is_end_of_life:
            continue

        # Seleccionar maquina compatible (tonelaje + servo si aplica)
        compatible_lines = [
            l for l in lines
            if l.machine.cfg.max_force_tons >= die.cfg.press_force_tons
        ]
        if not compatible_lines:
            results.critical_alerts.append(
                f"[TONNAGE] No hay prensa compatible para {die.cfg.die_number} "
                f"({die.cfg.press_force_tons}T requeridas)"
            )
            continue

        # Elegir la menos ocupada
        target_line = min(compatible_lines,
                          key=lambda l: len(l.machine.resource.queue) + len(l.machine.resource.users))

        # Asignar operario (round-robin entre los cualificados)
        qualified_ops = [op for op in operators if op.can_operate]
        if not qualified_ops:
            results.critical_alerts.append("[RRHH] No hay operarios cualificados disponibles")
            break

        operator = qualified_ops[op_idx % len(qualified_ops)]
        op_idx += 1

        # Material
        material = materials.get(order.material_id)

        # Subcontrat phases para este troquel
        relevant_subs = [s for s in subcontract_phases if True]  # Todas aplican como pool

        yield env.process(
            target_line.produce_batch(order, die, operator, material,
                                      spare_parts, relevant_subs[:1])
        )

        results.orders_completed += 1
        if env.now > order.due_date_hours:
            results.orders_late += 1
            days_late = (env.now - order.due_date_hours) / 24.0
            results.costs.late_penalty_eur += days_late * config.late_delivery_penalty_eur_per_day


# ═══════════════════════════════════════════════════════════════════════
# FUNCION PRINCIPAL — run_production_simulation
# ═══════════════════════════════════════════════════════════════════════

def run_production_simulation(
    machines: list[dict],
    dies: list[dict],
    orders: list[dict],
    operators: Optional[list[dict]] = None,
    materials: Optional[list[dict]] = None,
    spare_parts: Optional[list[dict]] = None,
    subcontract_phases: Optional[list[dict]] = None,
    environment: Optional[dict] = None,
    simulation_hours: float = 168.0,
    seed: int = 42,
    config: Optional[dict] = None
) -> dict:
    """
    Ejecuta simulacion integral de produccion con 46 expertos.

    Args:
        machines: [{machine_id, name, max_force_tons, strokes_per_minute,
                    mtbf_hours, mttr_hours, weibull_shape, weibull_scale,
                    smed_internal_minutes, active_power_kw, cost_per_hour_eur, ...}]
        dies: [{die_id, die_number, press_force_tons, max_strokes,
                current_strokes, regrind_count, max_regrinds,
                current_length_mm, min_safe_length_mm, ...}]
        orders: [{order_id, die_id, quantity, due_date_hours, priority,
                  material_id, customer_name, margin_pct, ...}]
        operators: [{operator_id, name, iluo_level, shift,
                     chr_eur_hour, wellbeing_score, ...}]
        materials: [{material_id, name, cost_per_kg_eur, stock_kg,
                     min_stock_kg, lead_time_days, ...}]
        spare_parts: [{part_id, name, die_id, current_stock,
                       min_stock, lead_time_days, unit_cost_eur, ...}]
        subcontract_phases: [{phase_id, service_type, supplier_name,
                              lead_time_days_mean, cost_eur, ...}]
        environment: {base_temperature_c, humidity_variation_pct,
                      co2_kg_per_kwh, electricity_cost_eur_per_kwh, ...}
        simulation_hours: Duracion (default 168h = 1 semana)
        seed: Semilla reproducibilidad
        config: {shifts_per_day, spc_sample_interval_pieces,
                 cpk_target, overhead_pct, ...}

    Returns:
        dict completo con OEE, energia, calidad SPC, costes, mantenimiento,
        logistica, RRHH, lean, medio ambiente, alertas criticas, timeline
    """
    rng = random.Random(seed)
    env = simpy.Environment()
    results = SimulationResults()

    # ── Config global ──
    sim_config = SimulationConfig(simulation_hours=simulation_hours, seed=seed)
    if config:
        for k, v in config.items():
            if hasattr(sim_config, k):
                setattr(sim_config, k, v)

    # ── Crear maquinas ──
    machine_configs = []
    for m in machines:
        mc = MachineConfig(**{k: v for k, v in m.items() if k in MachineConfig.__dataclass_fields__})
        machine_configs.append(mc)
    machine_sims = [MachineSim(env, mc, results, rng) for mc in machine_configs]

    # ── Crear troqueles ──
    die_configs = {}
    for d in dies:
        dc = DieConfig(**{k: v for k, v in d.items() if k in DieConfig.__dataclass_fields__})
        die_configs[dc.die_id] = DieSim(dc, rng)

    # ── Crear operarios (defaults si no hay) ──
    operator_sims = []
    if operators:
        for op in operators:
            oc = OperatorConfig(**{k: v for k, v in op.items() if k in OperatorConfig.__dataclass_fields__})
            operator_sims.append(OperatorSim(oc, rng))
    else:
        # 1 operario por maquina, ILUO I, turno manana
        for i, mc in enumerate(machine_configs):
            oc = OperatorConfig(
                operator_id=f"op_{i+1}", name=f"Operario {i+1}",
                iluo_level="I", shift="morning"
            )
            operator_sims.append(OperatorSim(oc, rng))

    # ── Crear materiales ──
    material_stocks: dict[str, MaterialStock] = {}
    if materials:
        for mat in materials:
            mc = MaterialConfig(**{k: v for k, v in mat.items() if k in MaterialConfig.__dataclass_fields__})
            material_stocks[mc.material_id] = MaterialStock(mc, rng)

    # ── Crear recambios ──
    spare_stocks: dict[str, SparePartStock] = {}
    if spare_parts:
        for sp in spare_parts:
            sc = SparePartConfig(**{k: v for k, v in sp.items() if k in SparePartConfig.__dataclass_fields__})
            spare_stocks[sc.part_id] = SparePartStock(sc, rng)

    # ── Crear fases subcontratadas ──
    sub_phases = []
    if subcontract_phases:
        for sub in subcontract_phases:
            sc = SubcontractPhaseConfig(**{k: v for k, v in sub.items()
                                           if k in SubcontractPhaseConfig.__dataclass_fields__})
            sub_phases.append(sc)

    # ── Crear entorno ──
    env_config = EnvironmentConfig()
    if environment:
        for k, v in environment.items():
            if hasattr(env_config, k):
                setattr(env_config, k, v)
    env_sim = EnvironmentSim(env_config, rng)

    # ── Crear SPC ──
    spc = SPCController(sim_config, rng)

    # ── Crear ordenes ──
    prod_orders = [ProductionOrder(**{k: v for k, v in o.items()
                                      if k in ProductionOrder.__dataclass_fields__})
                   for o in orders]

    # ── Crear lineas de produccion ──
    prod_lines = [ProductionLine(env, ms, spc, env_sim, results, sim_config, rng)
                  for ms in machine_sims]

    # ── Lanzar procesos ──
    env.process(_order_scheduler(env, prod_orders, prod_lines, die_configs,
                                  operator_sims, material_stocks, spare_stocks,
                                  sub_phases, results, sim_config))
    env.process(_cleaning_5s_process(env, machine_sims, sim_config, results))
    env.process(_five_s_degradation_process(env, machine_sims, sim_config))
    env.process(_shift_change_process(env, operator_sims, sim_config, results))
    env.process(_environment_monitor_process(env, env_sim, results))

    # ── Ejecutar simulacion ──
    env.run(until=simulation_hours)

    # ═══════════════════════════════════════════════════════════════════
    # CALCULO DE METRICAS FINALES
    # ═══════════════════════════════════════════════════════════════════

    results.total_hours = env.now

    # ── OEE global ──
    total_planned = sum(m.planned_time for m in machine_sims) or 1
    total_operating = sum(m.operating_time for m in machine_sims) or 1
    total_ideal = sum(m.ideal_pieces for m in machine_sims) or 1

    results.oee.availability = round(
        (total_operating / total_planned) * 100, 1
    ) if total_planned > 0 else 0
    results.oee.performance = round(
        (sum(m.actual_pieces for m in machine_sims) / total_ideal) * 100, 1
    ) if total_ideal > 0 else 0
    results.oee.quality = round(
        (results.total_good_pieces / results.total_pieces_produced) * 100, 1
    ) if results.total_pieces_produced > 0 else 0
    results.oee.overall = round(
        results.oee.availability * results.oee.performance * results.oee.quality / 10000, 1
    )

    # ── OEE por maquina ──
    for ms in machine_sims:
        util = (ms.operating_time / simulation_hours) * 100 if simulation_hours > 0 else 0
        results.machine_utilization[ms.cfg.name] = round(util, 1)
        results.machine_condition_end[ms.cfg.name] = round(ms.condition, 1)

        if ms.planned_time > 0 and ms.ideal_pieces > 0 and ms.actual_pieces > 0:
            a = ms.operating_time / ms.planned_time
            p = ms.actual_pieces / ms.ideal_pieces
            q = ms.good_pieces / ms.actual_pieces if ms.actual_pieces > 0 else 1
            results.machine_oee[ms.cfg.name] = round(a * p * q * 100, 1)
        else:
            results.machine_oee[ms.cfg.name] = 0.0

    # ── Scrap ──
    results.scrap_rate_pct = round(
        (results.total_scrap / results.total_pieces_produced) * 100, 2
    ) if results.total_pieces_produced > 0 else 0

    # ── On-time delivery ──
    results.on_time_delivery_pct = round(
        ((results.orders_completed - results.orders_late) / results.orders_completed) * 100, 1
    ) if results.orders_completed > 0 else 0

    # ── Energia y CO2 ──
    results.energy.co2_total_kg = round(results.energy.total_kwh * env_config.co2_kg_per_kwh, 1)
    results.energy.energy_cost_eur = round(
        results.energy.total_kwh * env_config.electricity_cost_eur_per_kwh, 2
    )
    results.energy.co2_per_1000_pieces = round(
        (results.energy.co2_total_kg / results.total_good_pieces) * 1000, 2
    ) if results.total_good_pieces > 0 else 0
    results.energy.avg_power_factor = round(
        sum(mc.power_factor for mc in machine_configs) / len(machine_configs), 2
    ) if machine_configs else 0
    results.costs.energy_cost_eur = results.energy.energy_cost_eur

    # ── Calidad SPC ──
    if results.quality.cpk_values:
        results.quality.cpk_average = round(
            sum(results.quality.cpk_values) / len(results.quality.cpk_values), 3
        )
        results.quality.cpk_minimum = round(min(results.quality.cpk_values), 3)

    # ── Costes finales ──
    results.costs.scrap_cost_eur = round(results.total_scrap * 0.5, 2)  # ~0.5 EUR/pieza scrap
    results.costs.overhead_eur = round(
        (results.costs.labor_cost_eur + results.costs.machine_cost_eur) *
        sim_config.overhead_pct / 100, 2
    )
    results.costs.total_cost_eur = round(
        results.costs.material_cost_eur + results.costs.labor_cost_eur +
        results.costs.machine_cost_eur + results.costs.energy_cost_eur +
        results.costs.spare_parts_cost_eur + results.costs.regrind_cost_eur +
        results.costs.subcontract_cost_eur + results.costs.scrap_cost_eur +
        results.costs.overhead_eur + results.costs.late_penalty_eur, 2
    )
    results.costs.cost_per_piece_eur = round(
        results.costs.total_cost_eur / results.total_good_pieces, 4
    ) if results.total_good_pieces > 0 else 0

    # ── RRHH ──
    results.rrhh.total_operator_hours = round(
        sum(op.hours_worked_total for op in operator_sims), 1
    )
    fatigues = [op.fatigue for op in operator_sims]
    results.rrhh.avg_fatigue_end_shift = round(sum(fatigues) / len(fatigues), 2) if fatigues else 0
    results.rrhh.max_fatigue_reached = round(max(fatigues), 2) if fatigues else 0
    results.rrhh.wellbeing_avg = round(
        sum(op.cfg.wellbeing_score for op in operator_sims) / len(operator_sims), 1
    ) if operator_sims else 0
    for op in operator_sims:
        results.rrhh.operator_utilization[op.cfg.name] = round(
            (op.hours_worked_total / simulation_hours) * 100, 1
        )

    # ── Lean ──
    if results.lean.total_smed_events > 0:
        results.lean.avg_smed_minutes = round(
            results.lean.total_smed_hours * 60 / results.lean.total_smed_events, 1
        )
    # Bottleneck: maquina con mas tiempo parada
    if machine_sims:
        bottleneck = max(machine_sims, key=lambda m: sum(m.downtime_by_category.values()))
        bt_hours = sum(bottleneck.downtime_by_category.values())
        results.lean.bottleneck_machine = bottleneck.cfg.name
        results.lean.bottleneck_hours = round(bt_hours, 1)
        # MUDA
        for ms in machine_sims:
            for cat, hours in ms.downtime_by_category.items():
                results.lean.muda_detected[cat] = round(
                    results.lean.muda_detected.get(cat, 0) + hours, 1
                )
    # Value-add ratio
    total_time_all = sum(m.planned_time + m.idle_hours for m in machine_sims) or 1
    total_value = sum(m.operating_time for m in machine_sims)
    results.lean.value_add_ratio = round(total_value / total_time_all, 3)

    # ── Logistica ──
    results.logistics.material_reorders = sum(
        len(ms.pending_orders) for ms in material_stocks.values()
    )
    results.logistics.spare_reorders = sum(
        len(sp.pending_orders) for sp in spare_stocks.values()
    )
    if results.orders_completed > 0:
        results.logistics.jit_compliance_pct = round(results.on_time_delivery_pct, 1)

    # ── Ambiental scrap ──
    env_scrap = results.quality.scrap_by_reason.get(ScrapReason.ENVIRONMENTAL.value, 0)
    results.environment.environmental_scrap_pct = round(
        (env_scrap / results.total_scrap) * 100, 1
    ) if results.total_scrap > 0 else 0

    # ── Expert insights (resumen automatico) ──
    results.expert_insights = _generate_expert_insights(results, sim_config, die_configs)

    # ═══════════════════════════════════════════════════════════════════
    # SERIALIZAR RESULTADO
    # ═══════════════════════════════════════════════════════════════════

    return _serialize_results(results)


def _generate_expert_insights(results: SimulationResults, config: SimulationConfig,
                              dies: dict[str, DieSim]) -> list[str]:
    """Genera insights automaticos desde la perspectiva de cada tribunal."""
    insights = []

    # Tribunal I — Integridad
    insights.append(f"[T1-Arquitecto] Simulacion reproducible (seed={config.seed}), "
                    f"{len(results.timeline)} eventos trazados")

    # Tribunal II — Operaciones
    if results.oee.overall < 65:
        insights.append(f"[T2-Organizador] OEE {results.oee.overall}% CRITICO — "
                        f"bottleneck en {results.lean.bottleneck_machine}")
    elif results.oee.overall < 75:
        insights.append(f"[T2-Organizador] OEE {results.oee.overall}% BAJO — "
                        f"objetivo >85%. MUDA principal: {_top_muda(results)}")

    if results.quality.western_electric_violations > 0:
        insights.append(f"[T2-Calidad] {results.quality.western_electric_violations} "
                        f"violaciones Western Electric — proceso inestable")

    if results.quality.cpk_minimum < config.cpk_target:
        insights.append(f"[T2-Calidad] Cpk minimo {results.quality.cpk_minimum} < "
                        f"objetivo {config.cpk_target} — capacidad insuficiente")

    if results.rrhh.fatigue_warnings > 0:
        insights.append(f"[T2-RRHH] {results.rrhh.fatigue_warnings} alertas fatiga IFC — "
                        f"bienestar promedio {results.rrhh.wellbeing_avg}/10")

    if results.maintenance.spare_stockouts > 0:
        insights.append(f"[T2-Logistica] {results.maintenance.spare_stockouts} roturas de stock "
                        f"recambios — revisar reorder points")

    # Tribunal III — Sostenibilidad
    if results.energy.co2_per_1000_pieces > config.co2_target_kg_per_1000_pieces:
        insights.append(f"[T3-Sostenibilidad] CO2 {results.energy.co2_per_1000_pieces} "
                        f"kg/1000pzs > objetivo {config.co2_target_kg_per_1000_pieces}")

    insights.append(f"[T3-Financiero] Coste/pieza {results.costs.cost_per_piece_eur} EUR, "
                    f"coste total {results.costs.total_cost_eur} EUR")

    if results.costs.late_penalty_eur > 0:
        insights.append(f"[T3-Financiero] Penalizacion retraso: {results.costs.late_penalty_eur} EUR")

    # Tribunal IV — Ingenieria
    for die_id, die in dies.items():
        if die.is_end_of_life:
            insights.append(f"[T4-Troqueleria] {die.cfg.die_number} FIN DE VIDA — "
                            f"planificar fabricacion nuevo troquel")
        elif die.wear_pct > 80:
            insights.append(f"[T4-Troqueleria] {die.cfg.die_number} desgaste {die.wear_pct:.0f}% — "
                            f"afilado inminente (longitud {die.length_mm:.1f}mm)")

    if results.maintenance.die_end_of_life_events > 0:
        insights.append(f"[T4-Ingenieria] {results.maintenance.die_end_of_life_events} "
                        f"troqueles al fin de vida durante simulacion")

    # Tribunal V — Estandares
    if results.on_time_delivery_pct < 95:
        insights.append(f"[T5-VDA] OTD {results.on_time_delivery_pct}% < 95% — "
                        f"riesgo auditoria VDA 6.3")

    if results.environment.out_of_range_hours > config.simulation_hours * 0.1:
        insights.append(f"[T5-ISO14067] {results.environment.out_of_range_hours:.0f}h "
                        f"fuera de rango ambiental — riesgo ISO 14001")

    return insights


def _top_muda(results: SimulationResults) -> str:
    if not results.lean.muda_detected:
        return "ninguno"
    top = max(results.lean.muda_detected, key=results.lean.muda_detected.get)
    return f"{top} ({results.lean.muda_detected[top]}h)"


def _serialize_results(r: SimulationResults) -> dict:
    """Serializa resultados a dict para API."""
    return {
        'simulation_hours': r.total_hours,
        'total_pieces_produced': r.total_pieces_produced,
        'total_good_pieces': r.total_good_pieces,
        'total_scrap': r.total_scrap,
        'scrap_rate_pct': r.scrap_rate_pct,
        'orders_completed': r.orders_completed,
        'orders_late': r.orders_late,
        'on_time_delivery_pct': r.on_time_delivery_pct,
        'oee': {
            'availability': r.oee.availability,
            'performance': r.oee.performance,
            'quality': r.oee.quality,
            'overall': r.oee.overall
        },
        'energy': {
            'total_kwh': round(r.energy.total_kwh, 1),
            'active_kwh': round(r.energy.active_kwh, 1),
            'idle_kwh': round(r.energy.idle_kwh, 1),
            'co2_total_kg': r.energy.co2_total_kg,
            'co2_per_1000_pieces': r.energy.co2_per_1000_pieces,
            'energy_cost_eur': r.energy.energy_cost_eur,
            'peak_power_kw': r.energy.peak_power_kw,
            'avg_power_factor': r.energy.avg_power_factor
        },
        'quality_spc': {
            'total_inspections': r.quality.total_inspections,
            'cpk_average': r.quality.cpk_average,
            'cpk_minimum': r.quality.cpk_minimum,
            'western_electric_violations': r.quality.western_electric_violations,
            'nc_events': r.quality.nc_events,
            'quality_stops': r.quality.quality_stops,
            'scrap_by_reason': r.quality.scrap_by_reason,
            'ppap_compliance': r.quality.ppap_compliance
        },
        'costs': {
            'material_eur': round(r.costs.material_cost_eur, 2),
            'labor_eur': round(r.costs.labor_cost_eur, 2),
            'machine_eur': round(r.costs.machine_cost_eur, 2),
            'energy_eur': round(r.costs.energy_cost_eur, 2),
            'spare_parts_eur': round(r.costs.spare_parts_cost_eur, 2),
            'regrind_eur': round(r.costs.regrind_cost_eur, 2),
            'subcontract_eur': round(r.costs.subcontract_cost_eur, 2),
            'scrap_eur': round(r.costs.scrap_cost_eur, 2),
            'overhead_eur': round(r.costs.overhead_eur, 2),
            'late_penalty_eur': round(r.costs.late_penalty_eur, 2),
            'total_eur': round(r.costs.total_cost_eur, 2),
            'cost_per_piece_eur': r.costs.cost_per_piece_eur
        },
        'maintenance': {
            'preventive_events': r.maintenance.preventive_events,
            'preventive_hours': round(r.maintenance.preventive_hours, 1),
            'corrective_events': r.maintenance.corrective_events,
            'corrective_hours': round(r.maintenance.corrective_hours, 1),
            'predictive_alerts': r.maintenance.predictive_alerts,
            'regrind_events': r.maintenance.regrind_events,
            'regrind_hours': round(r.maintenance.regrind_hours, 1),
            'spare_parts_consumed': r.maintenance.spare_parts_consumed,
            'spare_stockouts': r.maintenance.spare_stockouts,
            'die_end_of_life': r.maintenance.die_end_of_life_events
        },
        'logistics': {
            'material_reorders': r.logistics.material_reorders,
            'spare_reorders': r.logistics.spare_reorders,
            'material_stockout_hours': round(r.logistics.material_stockout_hours, 1),
            'spare_stockout_hours': round(r.logistics.spare_stockout_hours, 1),
            'jit_compliance_pct': r.logistics.jit_compliance_pct,
            'subcontract_orders_sent': r.logistics.subcontract_orders_sent,
            'subcontract_orders_late': r.logistics.subcontract_orders_late,
            'subcontract_rejections': r.logistics.subcontract_rejections
        },
        'rrhh': {
            'total_operator_hours': r.rrhh.total_operator_hours,
            'avg_fatigue_end': r.rrhh.avg_fatigue_end_shift,
            'max_fatigue': r.rrhh.max_fatigue_reached,
            'fatigue_warnings': r.rrhh.fatigue_warnings,
            'iluo_insufficient': r.rrhh.iluo_insufficient_events,
            'wellbeing_avg': r.rrhh.wellbeing_avg,
            'pgo_recognitions': r.rrhh.pgo_recognitions,
            'operator_utilization': r.rrhh.operator_utilization
        },
        'lean': {
            'total_smed_events': r.lean.total_smed_events,
            'total_smed_hours': round(r.lean.total_smed_hours, 1),
            'avg_smed_minutes': r.lean.avg_smed_minutes,
            'best_smed_minutes': r.lean.best_smed_minutes if r.lean.best_smed_minutes < 999 else 0,
            'worst_smed_minutes': r.lean.worst_smed_minutes,
            'cleaning_5s_hours': round(r.lean.cleaning_5s_hours, 1),
            'muda_detected': r.lean.muda_detected,
            'bottleneck_machine': r.lean.bottleneck_machine,
            'bottleneck_hours': r.lean.bottleneck_hours,
            'value_add_ratio': r.lean.value_add_ratio
        },
        'environment': {
            'avg_temperature_c': r.environment.avg_temperature_c,
            'max_temperature_c': r.environment.max_temperature_c,
            'min_temperature_c': r.environment.min_temperature_c,
            'avg_humidity_pct': r.environment.avg_humidity_pct,
            'out_of_range_hours': round(r.environment.out_of_range_hours, 1),
            'environmental_scrap_pct': r.environment.environmental_scrap_pct
        },
        'machine_utilization': r.machine_utilization,
        'machine_oee': r.machine_oee,
        'machine_condition_end': r.machine_condition_end,
        'critical_alerts': r.critical_alerts,
        'expert_insights': r.expert_insights,
        'timeline_events': len(r.timeline),
        'timeline': r.timeline[:500]
    }
