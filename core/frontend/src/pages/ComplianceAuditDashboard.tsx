import React, { useState } from "react";
import {
  Card,
  Tabs,
  Table,
  Button,
  Space,
  Statistic,
  Row,
  Col,
  DatePicker,
  Form,
  Select,
  Drawer,
  Alert,
  Tag,
  Spin,
  Modal,
  Input,
} from "antd";
import { PageHeader } from "../components/ui/PageHeader";
import {
  CheckCircleOutlined,
  WarningOutlined,
  SearchOutlined,
  ExclamationCircleOutlined,
} from "@ant-design/icons";
import dayjs, { Dayjs } from "dayjs";
import { useQuery, useMutation } from "@tanstack/react-query";
import { api } from "../api";

const { RangePicker } = DatePicker;
const { TextArea } = Input;

interface AuditRecord {
  audit_id: number;
  company_id: string;
  change_timestamp: string;
  affected_table: string;
  affected_record_id: string;
  operation_type: "INSERT" | "UPDATE" | "DELETE" | "RESTORE";
  column_name: string;
  old_value: string;
  new_value: string;
  value_type: string;
  user_email: string;
  change_reason: string;
  is_sensitive_data: boolean;
  hash_chain_valid: boolean;
  approval_status: string;
}

interface ComplianceStats {
  company_id: string;
  total_audit_records: number;
  records_last_30_days: number;
  records_last_7_days: number;
  sensitive_records_count: number;
  hash_chain_violations: number;
  pending_approvals: number;
  last_audit_timestamp: string;
}

const AuditDashboard: React.FC = () => {
  const [activeTab, setActiveTab] = useState("1");
  const [dateRange, setDateRange] = useState<[Dayjs, Dayjs] | null>(null);
  const [selectedRecord, _setSelectedRecord] = useState<AuditRecord | null>(null);
  const [drawerVisible, setDrawerVisible] = useState(false);
  const [form] = Form.useForm();

  const { data: statsData, isLoading: _statsLoading } = useQuery({
    queryKey: ["compliance-stats"],
    queryFn: async () => {
      const response = await api.get("/api/gap7/compliance-stats");
      return response.data as ComplianceStats;
    },
    refetchInterval: 60000,
  });

  const { data: auditData, isLoading: auditLoading, refetch: refetchAudit } = useQuery({
    queryKey: ["audit-trail", dateRange],
    queryFn: async () => {
      const response = await api.post("/api/gap7/audit-trail", {
        affected_table: null,
        affected_record_id: null,
        start_date: dateRange ? dateRange[0].toDate() : null,
        end_date: dateRange ? dateRange[1].toDate() : null,
        limit: 1000,
        include_sensitive: false,
      });
      return response.data;
    },
  });

  const { data: reportsData, isLoading: reportsLoading } = useQuery({
    queryKey: ["compliance-reports"],
    queryFn: async () => {
      const response = await api.get("/api/gap7/compliance-reports?limit=50");
      return response.data;
    },
    refetchInterval: 120000,
  });

  const hashChainMutation = useMutation({
    mutationFn: async () => {
      const range = dateRange || [dayjs().subtract(30, "days"), dayjs()];
      const response = await api.post("/api/gap7/verify-hash-chain", {
        start_date: range[0].toDate(),
        end_date: range[1].toDate(),
      });
      return response.data;
    },
    onSuccess: (data) => {
      if (data.tampering_detected) {
        Modal.error({
          title: "⚠️ Tampering Detected",
          content: `${data.tampered_records} records show evidence of tampering`,
        });
      } else {
        Modal.success({
          title: "✅ Hash Chain Verified",
          content: `All ${data.total_records_checked} records verified`,
        });
      }
    },
  });

  const generateReportMutation = useMutation({
    mutationFn: async (reportType: string) => {
      const range = dateRange || [dayjs().subtract(30, "days"), dayjs()];
      const response = await api.post("/api/gap7/compliance-report", {
        report_type: reportType,
        date_from: range[0].toDate(),
        date_to: range[1].toDate(),
        report_format: "JSON",
      });
      return response.data;
    },
    onSuccess: () => {
      Modal.success({
        title: "Report Generated",
        content: "Compliance report has been created",
      });
    },
  });

  const gdprMutation = useMutation({
    mutationFn: async (params: { subject_user_id: string; request_type: string; justification?: string }) => {
      const response = await api.post("/api/gap7/gdpr-request", {
        subject_user_id: params.subject_user_id,
        request_type: params.request_type,
        justification: params.justification,
      });
      return response.data;
    },
    onSuccess: () => {
      Modal.success({
        title: "GDPR Request Submitted",
        content: "Response deadline: 30 days",
      });
      form.resetFields();
    },
  });

  const auditColumns = [
    {
      title: "Timestamp",
      dataIndex: "change_timestamp",
      key: "timestamp",
      render: (text: string) => dayjs(text).format("YYYY-MM-DD HH:mm:ss"),
      width: 180,
    },
    {
      title: "Table",
      dataIndex: "affected_table",
      key: "table",
      width: 150,
    },
    {
      title: "Record ID",
      dataIndex: "affected_record_id",
      key: "recordId",
      width: 120,
    },
    {
      title: "Operation",
      dataIndex: "operation_type",
      key: "operation",
      render: (op: string) => {
        const colors: Record<string, string> = { INSERT: "green", UPDATE: "blue", DELETE: "red", RESTORE: "purple" };
        return <Tag color={colors[op]}>{op}</Tag>;
      },
      width: 100,
    },
    {
      title: "User",
      dataIndex: "user_email",
      key: "user",
      width: 180,
    },
    {
      title: "Hash Status",
      dataIndex: "hash_chain_valid",
      key: "hash",
      render: (valid: boolean) => valid ? <CheckCircleOutlined style={{ color: "green" }} /> : <ExclamationCircleOutlined style={{ color: "red" }} />,
      width: 80,
    },
  ];

  const reportColumns = [
    { title: "Type", dataIndex: "report_type", key: "type", render: (type: string) => <Tag>{type}</Tag> },
    { title: "Generated", dataIndex: "generated_at", key: "generated", render: (text: string) => dayjs(text).format("YYYY-MM-DD HH:mm") },
    { title: "Changes", dataIndex: ["statistics", "total_changes"], key: "changes", render: (num: number) => num.toLocaleString() },
    { title: "Hash OK", dataIndex: ["statistics", "hash_chain_integrity_ok"], key: "hashOk", render: (ok: boolean) => ok ? <CheckCircleOutlined style={{ color: "green" }} /> : <WarningOutlined style={{ color: "orange" }} /> },
  ];

  const kpiStats = [
    { title: "Total Records", value: statsData?.total_audit_records || 0, suffix: "records" },
    { title: "Last 30 Days", value: statsData?.records_last_30_days || 0, suffix: "changes" },
    { title: "Sensitive Data", value: statsData?.sensitive_records_count || 0, suffix: "records" },
    { title: "Hash Violations", value: statsData?.hash_chain_violations || 0, suffix: "issues", color: statsData?.hash_chain_violations ? "red" : "green" },
  ];

  return (
    <div style={{ padding: "24px" }}>
      <PageHeader
        title="Auditoría y Cumplimiento"
        subtitle="Trazabilidad de cambios, verificación hash-chain y GDPR"
        className="mb-6"
      />
      <Card title="📋 Audit & Compliance Dashboard">
        <Row gutter={16} style={{ marginBottom: "24px" }}>
          {kpiStats.map((stat, idx) => (
            <Col xs={12} sm={6} key={idx}>
              <Card size="small">
                <Statistic title={stat.title} value={stat.value} suffix={stat.suffix} valueStyle={stat.color ? { color: stat.color } : {}} />
              </Card>
            </Col>
          ))}
        </Row>

        <Tabs activeKey={activeTab} onChange={setActiveTab}>
          <Tabs.TabPane tab="Audit Trail" key="1">
            <Card size="small" style={{ marginBottom: "16px" }}>
              <Space>
                <RangePicker value={dateRange} onChange={(dates) => setDateRange(dates as [Dayjs, Dayjs] | null)} style={{ width: 300 }} />
                <Button type="primary" icon={<SearchOutlined />} loading={auditLoading} onClick={() => refetchAudit()}>Search</Button>
              </Space>
            </Card>
            <Spin spinning={auditLoading}>
              <Table dataSource={auditData?.records || []} columns={auditColumns} rowKey="audit_id" pagination={{ pageSize: 20 }} size="small" />
            </Spin>
          </Tabs.TabPane>

          <Tabs.TabPane tab="Compliance Reports" key="2">
            <Space style={{ marginBottom: "16px" }}>
              <Select placeholder="Select report type" style={{ width: 180 }} options={[{ label: "Daily", value: "DAILY" }, { label: "Weekly", value: "WEEKLY" }, { label: "Monthly", value: "MONTHLY" }, { label: "Compliance", value: "COMPLIANCE" }]} onChange={(type) => generateReportMutation.mutate(type)} />
              <Button type="primary" loading={generateReportMutation.isPending} disabled={!dateRange}>Generate Report</Button>
            </Space>
            <Spin spinning={reportsLoading}>
              <Table dataSource={reportsData?.reports || []} columns={reportColumns} rowKey="report_id" pagination={{ pageSize: 10 }} size="small" />
            </Spin>
          </Tabs.TabPane>

          <Tabs.TabPane tab="Hash Chain Verification" key="3">
            <Alert message="SHA256 Hash Chain Integrity Verification" description="Verify audit records for tampering" type="info" style={{ marginBottom: "16px" }} showIcon />
            <Space style={{ marginBottom: "16px" }}>
              <RangePicker value={dateRange} onChange={(dates) => setDateRange(dates as [Dayjs, Dayjs] | null)} style={{ width: 300 }} />
              <Button type="primary" danger loading={hashChainMutation.isPending} onClick={() => hashChainMutation.mutate()}>Verify Hash Chain</Button>
            </Space>
            {statsData && statsData.hash_chain_violations > 0 && <Alert message="⚠️ Hash Chain Violations Detected" description={`${statsData.hash_chain_violations} record(s) show tampering`} type="error" showIcon style={{ marginBottom: "16px" }} />}
          </Tabs.TabPane>

          <Tabs.TabPane tab="GDPR Requests" key="4">
            <Card size="small" title="Submit GDPR Request" style={{ marginBottom: "16px" }}>
              <Form form={form} layout="vertical">
                <Form.Item label="Subject User ID (UUID)" name="subject_user_id" rules={[{ required: true }]}>
                  <Input placeholder="UUID" />
                </Form.Item>
                <Form.Item label="Request Type" name="request_type" rules={[{ required: true }]}>
                  <Select options={[{ label: "Export", value: "EXPORT" }, { label: "Erasure", value: "ERASURE" }, { label: "Rectification", value: "RECTIFICATION" }]} />
                </Form.Item>
                <Form.Item label="Justification (Optional)" name="justification">
                  <TextArea rows={3} />
                </Form.Item>
                <Button type="primary" block loading={gdprMutation.isPending} onClick={() => { const values = form.getFieldsValue(); gdprMutation.mutate({ subject_user_id: values.subject_user_id, request_type: values.request_type, justification: values.justification }); }}>Submit GDPR Request</Button>
              </Form>
            </Card>
            <Alert message="30-Day Response Deadline" description="GDPR requires response within 30 days" type="warning" showIcon />
          </Tabs.TabPane>
        </Tabs>
      </Card>

      <Drawer title="Audit Record Details" placement="right" onClose={() => setDrawerVisible(false)} open={drawerVisible} width={500}>
        {selectedRecord && (
          <Space direction="vertical" style={{ width: "100%" }}>
            <Card size="small" title="Change Information">
              <p><strong>Audit ID:</strong> {selectedRecord.audit_id}</p>
              <p><strong>Timestamp:</strong> {dayjs(selectedRecord.change_timestamp).format("YYYY-MM-DD HH:mm:ss")}</p>
              <p><strong>Table:</strong> {selectedRecord.affected_table}</p>
              <p><strong>Record ID:</strong> {selectedRecord.affected_record_id}</p>
              <p><strong>Operation:</strong> <Tag color="blue">{selectedRecord.operation_type}</Tag></p>
              <p><strong>User:</strong> {selectedRecord.user_email}</p>
            </Card>
            {selectedRecord.operation_type === "UPDATE" && (
              <Card size="small" title="Change Details">
                <p><strong>Column:</strong> {selectedRecord.column_name}</p>
                <p><strong>Old Value:</strong> <code>{selectedRecord.old_value || "NULL"}</code></p>
                <p><strong>New Value:</strong> <code>{selectedRecord.new_value || "NULL"}</code></p>
              </Card>
            )}
            <Card size="small" title="Integrity">
              <p><strong>Hash Chain Valid:</strong> {selectedRecord.hash_chain_valid ? <CheckCircleOutlined style={{ color: "green" }} /> : <WarningOutlined style={{ color: "red" }} />}</p>
              <p><strong>Approval Status:</strong> <Tag>{selectedRecord.approval_status}</Tag></p>
              {selectedRecord.is_sensitive_data && <Alert message="⚠️ Contains Sensitive Data (PII)" type="warning" style={{ marginTop: "8px" }} />}
            </Card>
          </Space>
        )}
      </Drawer>
    </div>
  );
};

export default AuditDashboard;
