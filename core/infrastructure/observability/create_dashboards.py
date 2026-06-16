#!/usr/bin/env python3
"""
V1 - EXECUTION: Create 8 Grafana Dashboards for PaverOS
Dashboard creation script with triple verification protocol
"""

import json
import requests
import time
import sys
from datetime import datetime
from pathlib import Path

GRAFANA_URL = "http://127.0.0.1:3000"
GRAFANA_USER = "admin"
GRAFANA_PASSWORD = "admin"
DASHBOARDS_DIR = Path(__file__).parent / "grafana-provisioning" / "dashboards"

# Ensure directory exists
DASHBOARDS_DIR.mkdir(parents=True, exist_ok=True)

class GrafanaClient:
    def __init__(self, url, username, password):
        self.url = url
        self.username = username
        self.password = password
        self.session = requests.Session()
        self.session.auth = (username, password)
        self.api_token = None

    def authenticate(self):
        """Authenticate and get API token"""
        try:
            response = self.session.post(
                f"{self.url}/api/auth/login",
                json={"user": self.username, "password": self.password}
            )
            response.raise_for_status()
            data = response.json()
            self.api_token = data.get("token") or data.get("message")
            if self.api_token:
                self.session.headers.update({"Authorization": f"Bearer {self.api_token}"})
            return True
        except Exception as e:
            print(f"Auth failed: {e}")
            return False

    def health_check(self):
        """Check Grafana health"""
        try:
            response = self.session.get(f"{self.url}/api/health")
            return response.status_code == 200
        except:
            return False

    def create_dashboard(self, dashboard_json):
        """Create dashboard via API"""
        try:
            response = self.session.post(
                f"{self.url}/api/dashboards/db",
                json=dashboard_json
            )
            response.raise_for_status()
            return response.json()
        except Exception as e:
            print(f"Dashboard creation failed: {e}")
            return None

def create_dashboard_1_system_health():
    """Dashboard 1: System Health (Windows + SQL Server)"""
    return {
        "dashboard": {
            "title": "System Health - Windows & SQL Server",
            "description": "Real-time monitoring of Windows OS and SQL Server metrics",
            "tags": ["system", "windows", "sql-server"],
            "timezone": "UTC",
            "refresh": "30s",
            "time": {"from": "now-6h", "to": "now"},
            "panels": [
                {
                    "id": 1,
                    "title": "CPU Usage %",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 6, "x": 0, "y": 0},
                    "targets": [
                        {
                            "expr": "100 - (avg by (instance) (rate(wmi_processor_idle_seconds_total[5m])) * 100)",
                            "refId": "A",
                            "legendFormat": "CPU {{ instance }}"
                        }
                    ],
                    "yaxes": [
                        {"format": "percent", "min": 0, "max": 100},
                        {"format": "short"}
                    ]
                },
                {
                    "id": 2,
                    "title": "Memory Used (GB)",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 6, "x": 6, "y": 0},
                    "targets": [
                        {
                            "expr": "(wmi_memory_physical_memory_bytes - wmi_memory_available_bytes) / 1024 / 1024 / 1024",
                            "refId": "A",
                            "legendFormat": "Memory Used"
                        },
                        {
                            "expr": "wmi_memory_physical_memory_bytes / 1024 / 1024 / 1024",
                            "refId": "B",
                            "legendFormat": "Total Memory"
                        }
                    ],
                    "yaxes": [
                        {"format": "short"},
                        {"format": "short"}
                    ]
                },
                {
                    "id": 3,
                    "title": "Disk Free (GB)",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 6, "x": 12, "y": 0},
                    "targets": [
                        {
                            "expr": "wmi_logical_disk_free_bytes / 1024 / 1024 / 1024",
                            "refId": "A",
                            "legendFormat": "Free {{ volume }}"
                        }
                    ],
                    "yaxes": [
                        {"format": "short"},
                        {"format": "short"}
                    ]
                },
                {
                    "id": 4,
                    "title": "SQL Server Status",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 3, "x": 18, "y": 0},
                    "targets": [
                        {
                            "expr": "mssql_server_up",
                            "refId": "A"
                        }
                    ],
                    "colorMode": "value",
                    "graphMode": "none",
                    "thresholds": {
                        "steps": [
                            {"color": "red", "value": None},
                            {"color": "yellow", "value": 0},
                            {"color": "green", "value": 1}
                        ]
                    }
                },
                {
                    "id": 5,
                    "title": "SQL Connections",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 3, "x": 21, "y": 0},
                    "targets": [
                        {
                            "expr": "mssql_connections",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 6,
                    "title": "SQL Queries/sec",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 6, "x": 18, "y": 4},
                    "targets": [
                        {
                            "expr": "rate(mssql_queries_total[1m])",
                            "refId": "A",
                            "legendFormat": "Queries/sec"
                        }
                    ]
                }
            ]
        }
    }

def create_dashboard_2_sql_performance():
    """Dashboard 2: SQL Server Performance"""
    return {
        "dashboard": {
            "title": "SQL Server Performance",
            "description": "Detailed SQL Server performance metrics",
            "tags": ["sql-server", "performance"],
            "timezone": "UTC",
            "refresh": "30s",
            "time": {"from": "now-6h", "to": "now"},
            "panels": [
                {
                    "id": 1,
                    "title": "Checkpoint Frequency",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 0, "y": 0},
                    "targets": [
                        {
                            "expr": "rate(mssql_checkpoint_pages_total[5m])",
                            "refId": "A",
                            "legendFormat": "Checkpoint Pages/sec"
                        }
                    ]
                },
                {
                    "id": 2,
                    "title": "Page Reads/Writes",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 12, "y": 0},
                    "targets": [
                        {
                            "expr": "rate(mssql_page_reads_total[1m])",
                            "refId": "A",
                            "legendFormat": "Page Reads/sec"
                        },
                        {
                            "expr": "rate(mssql_page_writes_total[1m])",
                            "refId": "B",
                            "legendFormat": "Page Writes/sec"
                        }
                    ]
                },
                {
                    "id": 3,
                    "title": "Batch Requests/sec",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 0, "y": 8},
                    "targets": [
                        {
                            "expr": "rate(mssql_batch_requests_total[1m])",
                            "refId": "A",
                            "legendFormat": "Batch Requests/sec"
                        }
                    ]
                },
                {
                    "id": 4,
                    "title": "SQL Memory %",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 12, "y": 8},
                    "targets": [
                        {
                            "expr": "(mssql_memory_usage / mssql_memory_max) * 100",
                            "refId": "A",
                            "legendFormat": "Memory %"
                        }
                    ],
                    "yaxes": [
                        {"format": "percent", "min": 0, "max": 100}
                    ]
                }
            ]
        }
    }

def create_dashboard_3_backend_health():
    """Dashboard 3: PaverOS Backend Health"""
    return {
        "dashboard": {
            "title": "PaverOS Backend Health",
            "description": "API server performance and health monitoring",
            "tags": ["backend", "api", "paverbd"],
            "timezone": "UTC",
            "refresh": "30s",
            "time": {"from": "now-6h", "to": "now"},
            "panels": [
                {
                    "id": 1,
                    "title": "HTTP Requests/sec (by Endpoint)",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 0, "y": 0},
                    "targets": [
                        {
                            "expr": "rate(http_requests_total[1m])",
                            "refId": "A",
                            "legendFormat": "{{ method }} {{ path }}"
                        }
                    ]
                },
                {
                    "id": 2,
                    "title": "Error Rate (5xx)",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 12, "y": 0},
                    "targets": [
                        {
                            "expr": "rate(http_requests_total{status=~'5..'}[5m])",
                            "refId": "A",
                            "legendFormat": "5xx Errors/sec"
                        }
                    ]
                },
                {
                    "id": 3,
                    "title": "Response Latency p95/p99",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 0, "y": 8},
                    "targets": [
                        {
                            "expr": "histogram_quantile(0.95, http_request_duration_seconds_bucket)",
                            "refId": "A",
                            "legendFormat": "p95"
                        },
                        {
                            "expr": "histogram_quantile(0.99, http_request_duration_seconds_bucket)",
                            "refId": "B",
                            "legendFormat": "p99"
                        }
                    ],
                    "yaxes": [
                        {"format": "s"}
                    ]
                },
                {
                    "id": 4,
                    "title": "Active Connections",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 12, "y": 8},
                    "targets": [
                        {
                            "expr": "http_active_connections",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 5,
                    "title": "DB Query Duration (p95)",
                    "type": "graph",
                    "gridPos": {"h": 4, "w": 6, "x": 18, "y": 8},
                    "targets": [
                        {
                            "expr": "histogram_quantile(0.95, db_query_duration_seconds_bucket)",
                            "refId": "A",
                            "legendFormat": "DB p95"
                        }
                    ],
                    "yaxes": [
                        {"format": "s"}
                    ]
                }
            ]
        }
    }

def create_dashboard_4_backup_dr():
    """Dashboard 4: Backup & Disaster Recovery"""
    return {
        "dashboard": {
            "title": "Backup & Disaster Recovery",
            "description": "Backup status, RTO/RPO metrics, and DR drill results",
            "tags": ["backup", "disaster-recovery", "compliance"],
            "timezone": "UTC",
            "refresh": "1m",
            "time": {"from": "now-30d", "to": "now"},
            "panels": [
                {
                    "id": 1,
                    "title": "Last Backup Timestamp",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 0, "y": 0},
                    "targets": [
                        {
                            "expr": "backup_last_timestamp",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 2,
                    "title": "Backup Size (GB)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 6, "y": 0},
                    "targets": [
                        {
                            "expr": "backup_size_bytes / 1024 / 1024 / 1024",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 3,
                    "title": "Backup Duration (min)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 12, "y": 0},
                    "targets": [
                        {
                            "expr": "backup_duration_seconds / 60",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 4,
                    "title": "RPO (minutes since last backup)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 18, "y": 0},
                    "targets": [
                        {
                            "expr": "(time() - backup_last_timestamp) / 60",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 5,
                    "title": "Full vs Incremental Backups",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 0, "y": 4},
                    "targets": [
                        {
                            "expr": "backup_full_count",
                            "refId": "A",
                            "legendFormat": "Full Backups"
                        },
                        {
                            "expr": "backup_incremental_count",
                            "refId": "B",
                            "legendFormat": "Incremental Backups"
                        }
                    ]
                },
                {
                    "id": 6,
                    "title": "DR Drill RTO Achieved",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 12, "y": 4},
                    "targets": [
                        {
                            "expr": "dr_drill_rto_achieved_seconds",
                            "refId": "A",
                            "legendFormat": "RTO Achieved"
                        }
                    ],
                    "yaxes": [
                        {"format": "s"}
                    ]
                }
            ]
        }
    }

def create_dashboard_5_alert_activity():
    """Dashboard 5: Alert Activity"""
    return {
        "dashboard": {
            "title": "Alert Activity",
            "description": "Firing alerts, alert history, and severity distribution",
            "tags": ["alerts", "incident-response"],
            "timezone": "UTC",
            "refresh": "1m",
            "time": {"from": "now-24h", "to": "now"},
            "panels": [
                {
                    "id": 1,
                    "title": "Firing Alerts (Last 24h)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 0, "y": 0},
                    "targets": [
                        {
                            "expr": "count(ALERTS{alertstate='firing'})",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 2,
                    "title": "Pending Alerts",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 6, "y": 0},
                    "targets": [
                        {
                            "expr": "count(ALERTS{alertstate='pending'})",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 3,
                    "title": "Total Alert Rules",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 12, "y": 0},
                    "targets": [
                        {
                            "expr": "count(ALERTS)",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 4,
                    "title": "Alert Severity Distribution",
                    "type": "piechart",
                    "gridPos": {"h": 8, "w": 6, "x": 18, "y": 0},
                    "targets": [
                        {
                            "expr": "count by (severity) (ALERTS{alertstate='firing'})",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 5,
                    "title": "Alert History Timeline",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 18, "x": 0, "y": 4},
                    "targets": [
                        {
                            "expr": "increase(ALERTS[1h])",
                            "refId": "A",
                            "legendFormat": "{{ alertname }}"
                        }
                    ]
                }
            ]
        }
    }

def create_dashboard_6_storage_retention():
    """Dashboard 6: Storage & Retention"""
    return {
        "dashboard": {
            "title": "Storage & Retention",
            "description": "Data storage usage and retention metrics",
            "tags": ["storage", "retention", "compliance"],
            "timezone": "UTC",
            "refresh": "5m",
            "time": {"from": "now-30d", "to": "now"},
            "panels": [
                {
                    "id": 1,
                    "title": "SQL Data Files Size (GB)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 0, "y": 0},
                    "targets": [
                        {
                            "expr": "mssql_data_files_size_bytes / 1024 / 1024 / 1024",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 2,
                    "title": "SQL Log Files Size (GB)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 6, "y": 0},
                    "targets": [
                        {
                            "expr": "mssql_log_files_size_bytes / 1024 / 1024 / 1024",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 3,
                    "title": "Prometheus DB Size (MB)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 12, "y": 0},
                    "targets": [
                        {
                            "expr": "prometheus_tsdb_symbol_table_size_bytes / 1024 / 1024",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 4,
                    "title": "Disk Capacity %",
                    "type": "gauge",
                    "gridPos": {"h": 4, "w": 6, "x": 18, "y": 0},
                    "targets": [
                        {
                            "expr": "(wmi_logical_disk_size_bytes - wmi_logical_disk_free_bytes) / wmi_logical_disk_size_bytes * 100",
                            "refId": "A"
                        }
                    ],
                    "options": {"max": 100}
                },
                {
                    "id": 5,
                    "title": "Data Growth Trend (30d)",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 0, "y": 4},
                    "targets": [
                        {
                            "expr": "mssql_data_files_size_bytes / 1024 / 1024 / 1024",
                            "refId": "A",
                            "legendFormat": "Data Size"
                        }
                    ]
                },
                {
                    "id": 6,
                    "title": "Retention Days (Target: 15d)",
                    "type": "stat",
                    "gridPos": {"h": 8, "w": 12, "x": 12, "y": 4},
                    "targets": [
                        {
                            "expr": "prometheus_tsdb_retention_limit_bytes",
                            "refId": "A"
                        }
                    ]
                }
            ]
        }
    }

def create_dashboard_7_security_audit():
    """Dashboard 7: Security & Audit"""
    return {
        "dashboard": {
            "title": "Security & Audit",
            "description": "Failed logins, audit logs, RLS violations, and compliance tracking",
            "tags": ["security", "audit", "compliance", "iatf"],
            "timezone": "UTC",
            "refresh": "5m",
            "time": {"from": "now-7d", "to": "now"},
            "panels": [
                {
                    "id": 1,
                    "title": "Failed Login Attempts (24h)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 0, "y": 0},
                    "targets": [
                        {
                            "expr": "increase(security_failed_login_attempts[24h])",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 2,
                    "title": "Audit Log Entries (24h)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 6, "y": 0},
                    "targets": [
                        {
                            "expr": "increase(security_audit_log_entries[24h])",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 3,
                    "title": "RLS Policy Violations",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 12, "y": 0},
                    "targets": [
                        {
                            "expr": "increase(security_rls_violations[24h])",
                            "refId": "A"
                        }
                    ],
                    "colorMode": "value",
                    "thresholds": {
                        "steps": [
                            {"color": "green", "value": None},
                            {"color": "yellow", "value": 1},
                            {"color": "red", "value": 5}
                        ]
                    }
                },
                {
                    "id": 4,
                    "title": "Last Compliance Audit",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 18, "y": 0},
                    "targets": [
                        {
                            "expr": "security_last_compliance_audit_timestamp",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 5,
                    "title": "Failed Login Timeline (7d)",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 0, "y": 4},
                    "targets": [
                        {
                            "expr": "increase(security_failed_login_attempts[1h])",
                            "refId": "A",
                            "legendFormat": "Attempts/hour"
                        }
                    ]
                },
                {
                    "id": 6,
                    "title": "Credential Rotation History",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 12, "y": 4},
                    "targets": [
                        {
                            "expr": "increase(security_credential_rotations[1d])",
                            "refId": "A",
                            "legendFormat": "Rotations/day"
                        }
                    ]
                }
            ]
        }
    }

def create_dashboard_8_sre_status():
    """Dashboard 8: SRE Status & Drills"""
    return {
        "dashboard": {
            "title": "SRE Status & Drills",
            "description": "Disaster recovery drills, restore tests, runbooks, and incident response metrics",
            "tags": ["sre", "drills", "incident-response", "iatf"],
            "timezone": "UTC",
            "refresh": "5m",
            "time": {"from": "now-90d", "to": "now"},
            "panels": [
                {
                    "id": 1,
                    "title": "Last Restore Test Date",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 0, "y": 0},
                    "targets": [
                        {
                            "expr": "sre_last_restore_test_timestamp",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 2,
                    "title": "Runbook Version",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 6, "y": 0},
                    "targets": [
                        {
                            "expr": "sre_runbook_version",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 3,
                    "title": "On-Call Status",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 12, "y": 0},
                    "targets": [
                        {
                            "expr": "sre_oncall_status",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 4,
                    "title": "Mean Time To Recovery (p95)",
                    "type": "stat",
                    "gridPos": {"h": 4, "w": 6, "x": 18, "y": 0},
                    "targets": [
                        {
                            "expr": "histogram_quantile(0.95, sre_incident_response_time_seconds)",
                            "refId": "A"
                        }
                    ]
                },
                {
                    "id": 5,
                    "title": "DR Drill History (RTO Achieved)",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 0, "y": 4},
                    "targets": [
                        {
                            "expr": "sre_dr_drill_rto_achieved_seconds",
                            "refId": "A",
                            "legendFormat": "RTO {{ drill_id }}"
                        }
                    ],
                    "yaxes": [
                        {"format": "s"}
                    ]
                },
                {
                    "id": 6,
                    "title": "Incident Response Timeline (90d)",
                    "type": "graph",
                    "gridPos": {"h": 8, "w": 12, "x": 12, "y": 4},
                    "targets": [
                        {
                            "expr": "increase(sre_incidents_total[1d])",
                            "refId": "A",
                            "legendFormat": "Incidents/day"
                        }
                    ]
                }
            ]
        }
    }

def main():
    print("\n" + "="*80)
    print("V1 - EXECUTION: Creating 8 Grafana Dashboards")
    print("="*80)

    # Set UTF-8 encoding for Windows console
    import sys
    if sys.stdout.encoding != 'utf-8':
        import io
        sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

    execution_timestamp = datetime.utcnow().isoformat()
    print(f"Execution timestamp: {execution_timestamp}")

    # Create dashboard definitions
    dashboards = [
        ("Dashboard_1_System_Health", create_dashboard_1_system_health),
        ("Dashboard_2_SQL_Performance", create_dashboard_2_sql_performance),
        ("Dashboard_3_Backend_Health", create_dashboard_3_backend_health),
        ("Dashboard_4_Backup_DR", create_dashboard_4_backup_dr),
        ("Dashboard_5_Alert_Activity", create_dashboard_5_alert_activity),
        ("Dashboard_6_Storage_Retention", create_dashboard_6_storage_retention),
        ("Dashboard_7_Security_Audit", create_dashboard_7_security_audit),
        ("Dashboard_8_SRE_Status", create_dashboard_8_sre_status),
    ]

    execution_results = []

    for dashboard_name, dashboard_func in dashboards:
        try:
            print(f"\n[{dashboard_name}] Creating dashboard...")
            dashboard_json = dashboard_func()

            # Save JSON to file
            json_file = DASHBOARDS_DIR / f"{dashboard_name}.json"
            with open(json_file, 'w') as f:
                json.dump(dashboard_json, f, indent=2)
            print(f"  [OK] JSON saved to: {json_file}")

            execution_results.append({
                "dashboard": dashboard_name,
                "status": "CREATED",
                "json_file": str(json_file),
                "title": dashboard_json["dashboard"]["title"]
            })

        except Exception as e:
            print(f"  [ERROR] Error creating {dashboard_name}: {e}")
            execution_results.append({
                "dashboard": dashboard_name,
                "status": "FAILED",
                "error": str(e)
            })

    # Try to connect to Grafana and create via API
    print("\n" + "-"*80)
    print("Attempting Grafana API connection...")
    print("-"*80)

    client = GrafanaClient(GRAFANA_URL, GRAFANA_USER, GRAFANA_PASSWORD)

    if client.health_check():
        print("[OK] Grafana health check passed")

        if client.authenticate():
            print("[OK] Grafana authentication successful")

            api_results = []
            for dashboard_name, dashboard_func in dashboards:
                try:
                    dashboard_json = dashboard_func()
                    result = client.create_dashboard(dashboard_json)

                    if result:
                        print(f"[OK] {dashboard_name} created via API")
                        api_results.append({
                            "dashboard": dashboard_name,
                            "api_status": "SUCCESS",
                            "response": result
                        })
                    else:
                        print(f"[FAIL] {dashboard_name} API creation failed")
                        api_results.append({
                            "dashboard": dashboard_name,
                            "api_status": "FAILED"
                        })

                except Exception as e:
                    print(f"[ERROR] {dashboard_name} API error: {e}")
                    api_results.append({
                        "dashboard": dashboard_name,
                        "api_status": "ERROR",
                        "error": str(e)
                    })

            # Save API results
            api_results_file = DASHBOARDS_DIR / "api_creation_results.json"
            with open(api_results_file, 'w') as f:
                json.dump(api_results, f, indent=2)
            print(f"\n[OK] API results saved to: {api_results_file}")
        else:
            print("[WARN] Grafana authentication failed (expected if not running yet)")
            print("  Dashboards can be imported manually via UI")
    else:
        print(f"[WARN] Grafana not accessible at {GRAFANA_URL}")
        print("  Dashboards will be saved as JSON for manual import")

    # Summary
    print("\n" + "="*80)
    print("SUMMARY:")
    print("="*80)
    print(f"Total dashboards defined: {len(dashboards)}")
    print(f"JSON files saved to: {DASHBOARDS_DIR}")
    print(f"Execution timestamp: {execution_timestamp}")

    # Save execution summary
    summary = {
        "execution_timestamp": execution_timestamp,
        "total_dashboards": len(dashboards),
        "dashboards_created": len([r for r in execution_results if r["status"] == "CREATED"]),
        "json_directory": str(DASHBOARDS_DIR),
        "results": execution_results
    }

    summary_file = DASHBOARDS_DIR / "execution_summary.json"
    with open(summary_file, 'w') as f:
        json.dump(summary, f, indent=2)
    print(f"\n[OK] Execution summary saved to: {summary_file}")

    return 0

if __name__ == "__main__":
    sys.exit(main())
