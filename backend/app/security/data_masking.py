"""
FASE 2 DATA MASKING — Response-level masking for sensitive fields
Date: 2026-04-22
Strategy: Mask salary, medical, biometric, PGO at response layer
"""

import re
from typing import Any, Dict, List, Optional
from datetime import datetime
import logging

logger = logging.getLogger(__name__)


class DataMasker:
    """
    Response data masker for sensitive fields
    Applies domain-specific masking rules before returning data to client
    """

    # Masking patterns for different field types
    MASKING_RULES = {
        # Salary fields - CRITICAL
        "salary": {
            "pattern": r"salary|gross|net|amount|compensation",
            "mask_value": "XXXXX",
            "log_on_mask": True
        },
        # Medical fields - CRITICAL
        "medical": {
            "pattern": r"medical|diagnosis|treatment|health|condition",
            "mask_value": "[REDACTED]",
            "log_on_mask": True
        },
        # Biometric fields - CRITICAL
        "biometric": {
            "pattern": r"fingerprint|iris|biometric|face_scan|dna",
            "mask_value": "[ENCRYPTED]",
            "log_on_mask": True
        },
        # PGO ranking - CRITICAL
        "pgo": {
            "pattern": r"pgo_score|pgo_ranking|performance_grade",
            "mask_value": "[RESTRICTED]",
            "log_on_mask": True
        },
        # Email - MEDIUM
        "email": {
            "pattern": r"email|email_address|contact_email",
            "mask_value": lambda v: DataMasker.mask_email(v),
            "log_on_mask": False
        },
        # Phone - MEDIUM
        "phone": {
            "pattern": r"phone|phone_number|mobile|contact",
            "mask_value": lambda v: DataMasker.mask_phone(v),
            "log_on_mask": False
        },
        # SSN - CRITICAL
        "ssn": {
            "pattern": r"ssn|social_security|tax_id",
            "mask_value": lambda v: DataMasker.mask_ssn(v),
            "log_on_mask": True
        },
    }

    @staticmethod
    def mask_email(email: str) -> str:
        """Mask email: user***@example.com"""
        if not email or '@' not in email:
            return "***@***"
        local, domain = email.split('@', 1)
        return f"{local[0]}***@{domain}"

    @staticmethod
    def mask_phone(phone: str) -> str:
        """Mask phone: +34***7890"""
        if not phone or len(phone) < 4:
            return "***"
        last_4 = phone[-4:]
        prefix = phone[:3] if len(phone) > 3 else ""
        return f"{prefix}***{last_4}"

    @staticmethod
    def mask_ssn(ssn: str) -> str:
        """Mask SSN: ***-**-1234"""
        if not ssn or len(ssn) < 4:
            return "***-**-****"
        last_4 = ssn.replace('-', '')[-4:]
        return f"***-**-{last_4}"

    @staticmethod
    def should_mask_field(field_name: str, mask_type: str = None) -> bool:
        """Check if field should be masked"""
        field_lower = field_name.lower()

        if mask_type:
            rule = DataMasker.MASKING_RULES.get(mask_type)
            if rule:
                return bool(re.search(rule["pattern"], field_lower, re.IGNORECASE))

        # Check all masking rules
        for mask_type, rule in DataMasker.MASKING_RULES.items():
            if re.search(rule["pattern"], field_lower, re.IGNORECASE):
                return True

        return False

    @staticmethod
    def get_mask_value(field_name: str, original_value: Any = None) -> Any:
        """Get mask value for a field"""
        field_lower = field_name.lower()

        for mask_type, rule in DataMasker.MASKING_RULES.items():
            if re.search(rule["pattern"], field_lower, re.IGNORECASE):
                mask_fn = rule["mask_value"]

                # If mask_value is callable, call it with original value
                if callable(mask_fn):
                    return mask_fn(str(original_value)) if original_value else mask_fn("")

                # Otherwise return static mask value
                return mask_fn

        return None

    @staticmethod
    def mask_dict(data: Dict[str, Any], exclude_fields: List[str] = None) -> Dict[str, Any]:
        """
        Mask sensitive fields in a dictionary

        Args:
            data: Dictionary with potentially sensitive fields
            exclude_fields: List of field names to NOT mask

        Returns:
            Dictionary with sensitive fields masked
        """
        if not isinstance(data, dict):
            return data

        exclude_fields = exclude_fields or []
        masked_data = {}
        masked_count = 0

        for field_name, field_value in data.items():
            # Skip excluded fields
            if field_name in exclude_fields:
                masked_data[field_name] = field_value
                continue

            # Check if field should be masked
            if DataMasker.should_mask_field(field_name):
                mask_value = DataMasker.get_mask_value(field_name, field_value)
                masked_data[field_name] = mask_value
                masked_count += 1
                logger.debug(f"Masked field: {field_name} → {mask_value}")
            else:
                # Recursively mask nested dicts
                if isinstance(field_value, dict):
                    masked_data[field_name] = DataMasker.mask_dict(field_value, exclude_fields)
                # Recursively mask list items
                elif isinstance(field_value, list):
                    masked_data[field_name] = DataMasker.mask_list(field_value, exclude_fields)
                else:
                    masked_data[field_name] = field_value

        if masked_count > 0:
            logger.info(f"Data masking applied | Fields masked: {masked_count}")

        return masked_data

    @staticmethod
    def mask_list(data: List[Any], exclude_fields: List[str] = None) -> List[Any]:
        """
        Mask sensitive fields in a list of dictionaries

        Args:
            data: List with potentially sensitive objects
            exclude_fields: List of field names to NOT mask

        Returns:
            List with sensitive fields masked
        """
        if not isinstance(data, list):
            return data

        return [
            DataMasker.mask_dict(item, exclude_fields) if isinstance(item, dict) else item
            for item in data
        ]

    @staticmethod
    def mask_response(response: Any, exclude_fields: List[str] = None) -> Any:
        """
        Mask sensitive data in API response

        Usage:
            @app.get("/api/v2/rrhh/staff/{id}/salary")
            async def get_salary(id: int):
                result = db.query(...)
                return DataMasker.mask_response(result, exclude_fields=['id', 'company_id'])

        Args:
            response: Response data (dict, list, or Pydantic model)
            exclude_fields: Fields to NOT mask

        Returns:
            Masked response
        """
        exclude_fields = exclude_fields or []

        # Convert Pydantic model to dict
        if hasattr(response, 'dict'):
            response = response.dict()

        # Mask based on type
        if isinstance(response, dict):
            return DataMasker.mask_dict(response, exclude_fields)
        elif isinstance(response, list):
            return DataMasker.mask_list(response, exclude_fields)

        return response


# ============================================================================
# FIELD-LEVEL MASKING DECORATORS
# ============================================================================

def mask_salary(func):
    """Decorator to mask salary fields in response"""
    def wrapper(*args, **kwargs):
        result = func(*args, **kwargs)
        return DataMasker.mask_response(result, exclude_fields=['id', 'user_id', 'company_id'])
    return wrapper


def mask_medical(func):
    """Decorator to mask medical fields in response"""
    def wrapper(*args, **kwargs):
        result = func(*args, **kwargs)
        return DataMasker.mask_response(result, exclude_fields=['id', 'user_id', 'company_id'])
    return wrapper


def mask_biometric(func):
    """Decorator to mask biometric fields in response"""
    def wrapper(*args, **kwargs):
        result = func(*args, **kwargs)
        return DataMasker.mask_response(result, exclude_fields=['id', 'user_id', 'company_id'])
    return wrapper


# ============================================================================
# PII DETECTION & SCANNING
# ============================================================================

class PIIScanner:
    """
    Detect Personally Identifiable Information in data
    Used for audit logging and compliance checking
    """

    PII_PATTERNS = {
        "email": r"[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}",
        "phone": r"\+?[1-9]\d{1,14}",
        "ssn": r"\d{3}-\d{2}-\d{4}",
        "credit_card": r"\d{4}-?\d{4}-?\d{4}-?\d{4}",
        "ipv4": r"\b(?:\d{1,3}\.){3}\d{1,3}\b",
        "date_of_birth": r"\d{1,2}/\d{1,2}/\d{4}",
    }

    @staticmethod
    def scan_for_pii(data: str) -> Dict[str, List[str]]:
        """
        Scan string for PII patterns

        Args:
            data: String to scan

        Returns:
            Dictionary with PII type → list of matches
        """
        if not isinstance(data, str):
            return {}

        findings = {}

        for pii_type, pattern in PIIScanner.PII_PATTERNS.items():
            matches = re.findall(pattern, data, re.IGNORECASE)
            if matches:
                findings[pii_type] = list(set(matches))

        return findings

    @staticmethod
    def scan_response_for_pii(response: Any) -> Dict[str, Any]:
        """
        Scan API response for exposed PII

        Args:
            response: Response data to scan

        Returns:
            Dictionary of PII findings
        """
        findings = {
            "has_pii": False,
            "pii_types": {},
            "fields_with_pii": []
        }

        def scan_recursive(obj, path=""):
            if isinstance(obj, dict):
                for field_name, field_value in obj.items():
                    current_path = f"{path}.{field_name}" if path else field_name
                    scan_recursive(field_value, current_path)

            elif isinstance(obj, list):
                for idx, item in enumerate(obj):
                    current_path = f"{path}[{idx}]"
                    scan_recursive(item, current_path)

            elif isinstance(obj, str):
                pii_found = PIIScanner.scan_for_pii(obj)
                if pii_found:
                    findings["has_pii"] = True
                    for pii_type, matches in pii_found.items():
                        if pii_type not in findings["pii_types"]:
                            findings["pii_types"][pii_type] = 0
                        findings["pii_types"][pii_type] += len(matches)
                    findings["fields_with_pii"].append(path)

        scan_recursive(response)
        return findings


# ============================================================================
# MASKING STRATEGIES BY EXPORT TYPE
# ============================================================================

class ExportMasking:
    """Data masking strategies for different export types"""

    @staticmethod
    def mask_for_audit_log(data: Dict) -> Dict:
        """Mask data before storing in audit log"""
        return DataMasker.mask_dict(data, exclude_fields=['id', 'company_id', 'timestamp'])

    @staticmethod
    def mask_for_backup(data: Dict) -> Dict:
        """Mask data before backing up"""
        return DataMasker.mask_dict(data, exclude_fields=['id', 'company_id'])

    @staticmethod
    def mask_for_report(data: Dict) -> Dict:
        """Mask data before generating report"""
        return DataMasker.mask_dict(data, exclude_fields=['id', 'company_id'])

    @staticmethod
    def mask_for_export(data: Dict, export_type: str = "csv") -> Dict:
        """
        Mask data for export (GDPR compliance)

        Args:
            data: Data to export
            export_type: Export format (csv, json, excel)

        Returns:
            Masked data ready for export
        """
        if export_type in ["csv", "excel"]:
            # More aggressive masking for spreadsheet exports
            return DataMasker.mask_dict(data, exclude_fields=[])

        elif export_type == "json":
            # Less aggressive for JSON (more API-like)
            return DataMasker.mask_dict(data, exclude_fields=['id', 'company_id'])

        else:
            return DataMasker.mask_dict(data)


# ============================================================================
# MONITORING & COMPLIANCE LOGGING
# ============================================================================

def log_masking_event(
    user_id: str,
    endpoint: str,
    fields_masked: int,
    field_names: List[str],
    reason: str = "Response masking"
) -> None:
    """Log data masking events for compliance audit"""
    logger.info(
        f"MASKING_EVENT | User: {user_id} | Endpoint: {endpoint} | "
        f"Fields: {fields_masked} | {field_names} | Reason: {reason}"
    )


def check_pii_in_logs(log_content: str) -> Dict[str, Any]:
    """Check if audit logs contain unmasked PII"""
    pii_findings = PIIScanner.scan_for_pii(log_content)

    if pii_findings:
        logger.warning(
            f"PII DETECTED IN LOGS | Types: {list(pii_findings.keys())} | "
            f"Count: {sum(len(v) for v in pii_findings.values())}"
        )
        return {
            "has_pii": True,
            "findings": pii_findings
        }

    return {"has_pii": False}
