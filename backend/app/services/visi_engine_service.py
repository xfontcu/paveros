"""
VISI Hexagon Engine Integration Service — PaverBD

Calls VISI 2025.2 native compute engines for geometry analysis that goes
beyond what cadquery can do natively, especially for .wkf files.

Architecture:
  1. BatchConverter.exe — WKF→STEP conversion (requires VISI GUI window)
  2. CamE_ComputeBox.exe — bounding box (requires VISI context)
  3. CadThicknessExe.exe — thickness analysis (requires VISI context)
  4. COM VISICAD.1 — full automation via Visi.exe (requires VISI open)
  5. Config files — read cached results from C:\\Hexagon\\*.cfg

Findings from testing (2026-03-24):
  - BatchConverter.exe is a GUI app; it opens a window and waits for user
    interaction. Running it headless causes a timeout. No CLI-only mode found.
  - CadThicknessExe.exe / CamE_ComputeBox.exe exit with code 120 without
    VISI context — they need the VISI kernel loaded.
  - COM object VISICAD.1 is registered (CLSID {E8F75A52-AD65-11CF-8BC9-00AA0048E5CC})
    backed by Visi.exe (LocalServer32). It launches the full VISI GUI.
  - Config files at C:\\Hexagon\\ (VISComputeBBox*, VISI2ComputeVolume*, etc.)
    contain results from the last VISI computation session.

Strategy:
  - Try COM automation first (works if VISI is already running)
  - Fall back to subprocess with generous timeout (for BatchConverter)
  - Read cached config results as last resort
  - Always report what engine was used and whether VISI was available
"""

import logging
import os
import re
import subprocess
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, Optional

logger = logging.getLogger(__name__)

# ── Paths ────────────────────────────────────────────────────────────────────

VISI_ROOT = r"C:\Hexagon\VISI2025.2"
VISI_BIN64 = os.path.join(VISI_ROOT, "Bin64")
BATCH_CONVERTER = os.path.join(VISI_BIN64, "BatchConverter.exe")
CAD_THICKNESS = os.path.join(VISI_BIN64, "CadThicknessExe.exe")
COMPUTE_BOX = os.path.join(VISI_BIN64, "MS3", "WNC", "exe", "i64", "CamE_ComputeBox.exe")
VFLOW_THICKNESS = os.path.join(VISI_BIN64, "Flow", "VFlowThickness.exe")
VISI_EXE = os.path.join(VISI_BIN64, "Visi.exe")

# Config file paths (read/written by VISI's internal engines)
VISI_CFG_ROOT = r"C:\Hexagon"
CFG_BBOX_IN = os.path.join(VISI_CFG_ROOT, "VISI2ComputeBBoxInParams.cfg")
CFG_BBOX_OUT = os.path.join(VISI_CFG_ROOT, "VISI2ComputeBBoxOutParams.cfg")
CFG_VOLUME_IN = os.path.join(VISI_CFG_ROOT, "VISI2ComputeVolumeInParams.cfg")
CFG_AREA_IN = os.path.join(VISI_CFG_ROOT, "VISComputeAreaInParams.cfg")
CFG_AREA_IN_V2 = os.path.join(VISI_CFG_ROOT, "VISI2ComputeAreaInParams.cfg")

# BatchConverter config (user profile)
BATCH_CFG = os.path.join(
    VISI_ROOT, "User_Profiles", "Paver", "Esp", "BatchConverter.cfg"
)

# COM ProgID
VISI_COM_PROGID = "VISICAD.1"

# Timeout for BatchConverter (it opens a GUI, may take a while)
BATCH_CONVERTER_TIMEOUT_S = 180


def _parse_cfg_point(line: str) -> Optional[tuple]:
    """Parse a VISI config point line like 'P BoundingBoxMin = 1.23,4.56,7.89 ;'
    Returns (x, y, z) tuple or None."""
    match = re.search(
        r"P\s+\w+\s*=\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)", line
    )
    if match:
        return (float(match.group(1)), float(match.group(2)), float(match.group(3)))
    return None


def _read_cfg_file(path: str) -> Dict[str, Any]:
    """Read a VISI config file and parse key-value pairs."""
    result: Dict[str, Any] = {}
    if not os.path.isfile(path):
        return result
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            for line in f:
                line = line.strip()
                if not line or line.startswith("[") or line.startswith("#"):
                    continue
                # Point values
                pt = _parse_cfg_point(line)
                if pt:
                    # Extract key name
                    key_match = re.search(r"P\s+(\w+)\s*=", line)
                    if key_match:
                        result[key_match.group(1)] = pt
                    continue
                # Scalar values (! key = value ;)
                scalar = re.match(r"[!]\s*(\w+)\s*=\s*(.+?)\s*;", line)
                if scalar:
                    key = scalar.group(1)
                    val = scalar.group(2).strip()
                    try:
                        result[key] = int(val)
                    except ValueError:
                        try:
                            result[key] = float(val)
                        except ValueError:
                            result[key] = val
    except Exception as e:
        logger.warning("Error reading VISI cfg %s: %s", path, e)
    return result


class VisiEngineService:
    """Interface to VISI Hexagon 2025.2 compute engines."""

    def __init__(self):
        self._check_availability()

    def _check_availability(self) -> None:
        """Detect which VISI components are available on this system."""
        self.visi_installed = os.path.isfile(VISI_EXE)
        self.batch_converter_available = os.path.isfile(BATCH_CONVERTER)
        self.cad_thickness_available = os.path.isfile(CAD_THICKNESS)
        self.compute_box_available = os.path.isfile(COMPUTE_BOX)
        self.vflow_available = os.path.isfile(VFLOW_THICKNESS)
        self.com_registered = False
        self.batch_cfg_exists = os.path.isfile(BATCH_CFG)

        # Check COM registration
        try:
            import winreg
            key = winreg.OpenKey(
                winreg.HKEY_CLASSES_ROOT, r"VISICAD.1\CLSID"
            )
            winreg.CloseKey(key)
            self.com_registered = True
        except Exception as e:
            logger.debug("VISI engine non-critical: %s", e)

        if self.visi_installed:
            logger.info(
                "VISI 2025.2 detected at %s — COM=%s, BatchConverter=%s, "
                "CadThickness=%s, ComputeBox=%s, VFlow=%s",
                VISI_ROOT,
                self.com_registered,
                self.batch_converter_available,
                self.cad_thickness_available,
                self.compute_box_available,
                self.vflow_available,
            )
        else:
            logger.warning("VISI 2025.2 NOT found at %s", VISI_ROOT)

    # ── WKF → STEP conversion ───────────────────────────────────────────────

    def convert_wkf_to_step(
        self,
        wkf_path: str,
        output_dir: Optional[str] = None,
        timeout_s: int = BATCH_CONVERTER_TIMEOUT_S,
    ) -> Optional[str]:
        """Convert .wkf to .step using BatchConverter.exe.

        NOTE: BatchConverter.exe is a GUI application. It opens a window and
        processes the file. This method:
          1. Tries COM automation first (if VISI is already running)
          2. Falls back to subprocess with timeout

        Returns path to generated .step file, or None on failure.
        """
        if not self.batch_converter_available:
            logger.warning("BatchConverter.exe not found — cannot convert WKF→STEP")
            return None

        if not os.path.isfile(wkf_path):
            logger.error("WKF file not found: %s", wkf_path)
            return None

        if output_dir is None:
            output_dir = os.path.dirname(wkf_path)

        base_name = os.path.splitext(os.path.basename(wkf_path))[0]
        step_path = os.path.join(output_dir, base_name + ".stp")

        # Strategy 1: Try COM automation (only if VISI is already running)
        converted = self._convert_via_com(wkf_path, step_path)
        if converted and os.path.isfile(step_path):
            logger.info("WKF→STEP via COM: %s", step_path)
            return step_path

        # Strategy 2: Try BatchConverter subprocess
        # BatchConverter is a GUI app — it may timeout if no display or
        # if VISI licensing doesn't allow headless batch processing.
        converted = self._convert_via_batch(wkf_path, step_path, timeout_s)
        if converted and os.path.isfile(step_path):
            logger.info("WKF→STEP via BatchConverter: %s", step_path)
            return step_path

        # Check if a .stp was created with a different name pattern
        for candidate in Path(output_dir).glob(base_name + "*.stp"):
            logger.info("WKF→STEP found alternative output: %s", candidate)
            return str(candidate)
        for candidate in Path(output_dir).glob(base_name + "*.step"):
            logger.info("WKF→STEP found alternative output: %s", candidate)
            return str(candidate)

        logger.warning(
            "WKF→STEP conversion failed for %s. "
            "BatchConverter requires VISI GUI window or active license.",
            wkf_path,
        )
        return None

    def _convert_via_com(self, wkf_path: str, step_path: str) -> bool:
        """Try to convert WKF→STEP using VISI COM automation.

        This only works if VISI is already running. We connect to the running
        instance via COM, open the WKF, and export as STEP.
        """
        if not self.com_registered:
            return False

        try:
            import win32com.client

            # Try to connect to running VISI instance (GetActiveObject)
            try:
                visi = win32com.client.GetActiveObject(VISI_COM_PROGID)
            except Exception as e:
                # VISI is not running — don't launch it (too heavyweight)
                logger.debug("VISI COM: no running instance found")
                return False

            # Open the WKF file
            visi.Open(wkf_path)
            # Export as STEP
            visi.SaveAs(step_path, 14)  # 14 = STEP format in VISI
            logger.info("VISI COM export successful: %s → %s", wkf_path, step_path)
            return True

        except ImportError:
            logger.debug("win32com not available — COM automation disabled")
            return False
        except Exception as e:
            logger.warning("VISI COM conversion failed: %s", e)
            return False

    def _convert_via_batch(
        self, wkf_path: str, step_path: str, timeout_s: int
    ) -> bool:
        """Try to convert using BatchConverter.exe subprocess.

        BatchConverter is a GUI app — it opens a window. This will likely
        timeout in a headless environment. The method handles this gracefully.
        """
        try:
            # BatchConverter.exe <input_file> [output_file]
            result = subprocess.run(
                [BATCH_CONVERTER, wkf_path, step_path],
                capture_output=True,
                text=True,
                timeout=timeout_s,
                cwd=VISI_BIN64,
            )
            if result.returncode == 0 and os.path.isfile(step_path):
                return True

            # Try alternative: just input file, let it decide output
            if not os.path.isfile(step_path):
                result2 = subprocess.run(
                    [BATCH_CONVERTER, wkf_path],
                    capture_output=True,
                    text=True,
                    timeout=timeout_s,
                    cwd=VISI_BIN64,
                )
                if result2.returncode == 0:
                    return True

            logger.debug(
                "BatchConverter exit=%d, stdout=%s, stderr=%s",
                result.returncode,
                result.stdout[:200] if result.stdout else "",
                result.stderr[:200] if result.stderr else "",
            )
            return False

        except subprocess.TimeoutExpired:
            logger.info(
                "BatchConverter timed out after %ds — "
                "this is expected when VISI GUI is not available.",
                timeout_s,
            )
            return False
        except Exception as e:
            logger.warning("BatchConverter subprocess error: %s", e)
            return False

    # ── Bounding Box from config ─────────────────────────────────────────────

    def read_cached_bbox(self) -> Optional[Dict[str, float]]:
        """Read the last computed bounding box from VISI config files.

        VISI writes results to C:\\Hexagon\\VISI2ComputeBBoxOutParams.cfg
        after computing bbox in the GUI. This reads cached results.

        Returns dict with bbox_min/bbox_max/dimensions, or None.
        """
        cfg = _read_cfg_file(CFG_BBOX_OUT)
        bbox_min = cfg.get("BoundingBoxMin")
        bbox_max = cfg.get("BoundingBoxMax")

        if bbox_min and bbox_max:
            # VISI uses meters internally, convert to mm
            scale = 1000.0  # m → mm
            return {
                "bbox_min_x_mm": round(bbox_min[0] * scale, 3),
                "bbox_min_y_mm": round(bbox_min[1] * scale, 3),
                "bbox_min_z_mm": round(bbox_min[2] * scale, 3),
                "bbox_max_x_mm": round(bbox_max[0] * scale, 3),
                "bbox_max_y_mm": round(bbox_max[1] * scale, 3),
                "bbox_max_z_mm": round(bbox_max[2] * scale, 3),
                "bbox_length_mm": round(abs(bbox_max[0] - bbox_min[0]) * scale, 3),
                "bbox_width_mm": round(abs(bbox_max[1] - bbox_min[1]) * scale, 3),
                "bbox_height_mm": round(abs(bbox_max[2] - bbox_min[2]) * scale, 3),
                "source": "visi_cached_cfg",
                "cfg_file": CFG_BBOX_OUT,
                "cfg_modified": datetime.fromtimestamp(
                    os.path.getmtime(CFG_BBOX_OUT)
                ).isoformat()
                if os.path.isfile(CFG_BBOX_OUT)
                else None,
            }
        return None

    # ── Volume from config ───────────────────────────────────────────────────

    def read_cached_volume_params(self) -> Optional[Dict[str, Any]]:
        """Read volume computation parameters from VISI config.

        The volume config only stores input params (PartId, OperationType).
        Actual volume results require VISI GUI computation.
        """
        cfg = _read_cfg_file(CFG_VOLUME_IN)
        if cfg:
            return {
                "operation_type": cfg.get("OperationType"),
                "num_parts": cfg.get("NumPartIds"),
                "source": "visi_volume_cfg",
            }
        return None

    # ── Area from config ─────────────────────────────────────────────────────

    def read_cached_area_params(self) -> Optional[Dict[str, Any]]:
        """Read area computation parameters from VISI config."""
        cfg = _read_cfg_file(CFG_AREA_IN)
        if not cfg:
            cfg = _read_cfg_file(CFG_AREA_IN_V2)
        if cfg:
            return {
                "operation_type": cfg.get("OperationType"),
                "num_parts": cfg.get("NumPartIds"),
                "source": "visi_area_cfg",
            }
        return None

    # ── Engine info ──────────────────────────────────────────────────────────

    def is_available(self) -> bool:
        """Returns True if any VISI engine is available."""
        return self.visi_installed

    def get_engine_info(self) -> Dict[str, Any]:
        """Return detailed info about available VISI engines."""
        info: Dict[str, Any] = {
            "visi_installed": self.visi_installed,
            "visi_version": "2025.2" if self.visi_installed else None,
            "visi_root": VISI_ROOT if self.visi_installed else None,
            "com_registered": self.com_registered,
            "com_progid": VISI_COM_PROGID if self.com_registered else None,
            "engines": {
                "batch_converter": {
                    "available": self.batch_converter_available,
                    "path": BATCH_CONVERTER if self.batch_converter_available else None,
                    "note": "GUI app — requires VISI window or active display",
                },
                "cad_thickness": {
                    "available": self.cad_thickness_available,
                    "path": CAD_THICKNESS if self.cad_thickness_available else None,
                    "note": "Requires VISI kernel context",
                },
                "compute_box": {
                    "available": self.compute_box_available,
                    "path": COMPUTE_BOX if self.compute_box_available else None,
                    "note": "Requires VISI kernel context",
                },
                "vflow_thickness": {
                    "available": self.vflow_available,
                    "path": VFLOW_THICKNESS if self.vflow_available else None,
                    "note": "Flow thickness analysis — requires VISI kernel",
                },
            },
            "config_files": {
                "bbox_output": {
                    "exists": os.path.isfile(CFG_BBOX_OUT),
                    "path": CFG_BBOX_OUT,
                },
                "bbox_input": {
                    "exists": os.path.isfile(CFG_BBOX_IN),
                    "path": CFG_BBOX_IN,
                },
                "volume_input": {
                    "exists": os.path.isfile(CFG_VOLUME_IN),
                    "path": CFG_VOLUME_IN,
                },
                "area_input": {
                    "exists": os.path.isfile(CFG_AREA_IN),
                    "path": CFG_AREA_IN,
                },
                "batch_converter_cfg": {
                    "exists": self.batch_cfg_exists,
                    "path": BATCH_CFG,
                },
            },
            "supported_import_formats": [
                "wkf", "grp", "grs", "step", "stp", "iges", "stl",
                "sat", "sldprt", "sldasm", "CATPart", "CATProduct",
                "prt", "x_t", "x_b", "dwg", "dxf", "3dm", "ipt", "iam",
                "par", "jt", "ifc", "rfa", "rvt",
            ],
            "supported_export_formats": [
                "wkf", "stp", "igs", "stl", "sat", "x_t", "x_b",
                "dwg", "dxf", "CATPart", "prt", "jt", "pdf", "vda",
            ],
            "limitations": (
                "BatchConverter.exe and compute engines require the VISI GUI "
                "to be running or an active display. Headless batch processing "
                "is not supported by VISI 2025.2. COM automation (VISICAD.1) "
                "works when VISI is already open."
            ),
        }

        # Add cached bbox if available
        cached_bbox = self.read_cached_bbox()
        if cached_bbox:
            info["cached_bbox"] = cached_bbox

        return info


# ── Singleton ────────────────────────────────────────────────────────────────

visi_engine = VisiEngineService()
