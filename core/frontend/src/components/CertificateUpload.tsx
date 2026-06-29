/**
 * CertificateUpload.tsx — FileUpload component for sharpening certificates
 * IATF § 8.6.4 compliance: CoC/CoA/Material certificates for sharpening records
 *
 * Features:
 * - Drag & drop upload (PDF, JPG, PNG ≤5MB)
 * - Certificate type selector (CoC, CoA, material_cert, etc.)
 * - Real-time validation & progress
 * - Audit trail (created_by, created_at)
 * - i18n support (ES, EN, CA, PT)
 * - RLS: company_id filtering
 */

import React, { useState, useCallback } from "react";
import {
  Upload,
  Button,
  message,
  Progress,
  List,
  Empty,
  Popconfirm,
  Space,
  Tag,
  Select,
  Card,
  Alert,
} from "antd";
import {
  DeleteOutlined,
  DownloadOutlined,
  CheckCircleOutlined,
  FilePdfOutlined,
  FileImageOutlined,
} from "@ant-design/icons";
import { useLanguage } from "../hooks/useLanguage";
import { api } from "../services/api";

interface Certificate {
  id: string;
  sharpening_id: string;
  component_name?: string;
  certificate_type: string;
  file_name: string;
  file_path: string;
  file_size_bytes: number;
  file_extension: string;
  validation_status: "pending" | "valid" | "invalid" | "expired";
  is_valid: boolean;
  created_by?: string;
  created_at: string;
}

interface CertificateUploadProps {
  sharpeningId: string;
  componentId: string;
  companyId: number;
  onUploadSuccess?: (certificate: Certificate) => void;
  onDeleteSuccess?: () => void;
  readOnly?: boolean;
}

const CERTIFICATE_TYPES = [
  { value: "coc", label: "Certificate of Conformance (CoC)" },
  { value: "coa", label: "Certificate of Analysis (CoA)" },
  { value: "material_cert", label: "Material Certificate" },
  { value: "heat_treatment", label: "Heat Treatment Certificate" },
  { value: "coating", label: "Coating Certificate" },
  { value: "dimensional", label: "Dimensional Certificate" },
  { value: "test_report", label: "Test Report" },
  { value: "other", label: "Other Certificate" },
];

const ALLOWED_EXTENSIONS = ["pdf", "jpg", "jpeg", "png"];
const MAX_FILE_SIZE = 5 * 1024 * 1024; // 5 MB

export const CertificateUpload: React.FC<CertificateUploadProps> = ({
  sharpeningId,
  componentId,
  companyId,
  onUploadSuccess,
  onDeleteSuccess,
  readOnly = false,
}) => {
  const { t } = useLanguage();
  const [certificates, setCertificates] = useState<Certificate[]>([]);
  const [loading, setLoading] = useState(false);
  const [uploadProgress, setUploadProgress] = useState(0);
  const [certificateType, setCertificateType] = useState("coc");
  const [deleting, setDeleting] = useState<string | null>(null);

  // Load certificates on mount
  React.useEffect(() => {
    loadCertificates();
  }, [sharpeningId]);

  const loadCertificates = async () => {
    try {
      const response = await api.get(
        `/api/v1/sharpening/${sharpeningId}/certificates`
      );
      setCertificates(response.data);
    } catch (error) {
      console.error("Failed to load certificates:", error);
      // Non-fatal: silently fail if endpoint not available
    }
  };

  const validateFile = (file: File): { valid: boolean; reason?: string } => {
    // Check file extension
    const ext = file.name.split(".").pop()?.toLowerCase();
    if (!ext || !ALLOWED_EXTENSIONS.includes(ext)) {
      return {
        valid: false,
        reason: `${t("certificateUpload.invalidExtension", "Invalid file type")}. ${t("certificateUpload.allowedTypes", "Allowed: PDF, JPG, PNG")}`,
      };
    }

    // Check file size
    if (file.size > MAX_FILE_SIZE) {
      return {
        valid: false,
        reason: `${t("certificateUpload.fileTooLarge", "File exceeds 5 MB limit")}`,
      };
    }

    // Check MIME type
    const allowedMimes = [
      "application/pdf",
      "image/jpeg",
      "image/png",
    ];
    if (!allowedMimes.includes(file.type)) {
      return {
        valid: false,
        reason: `${t("certificateUpload.invalidMimeType", "Invalid file type")}`,
      };
    }

    return { valid: true };
  };

  const handleUpload = useCallback(
    async (options: any) => {
      const file = options.file as File;

      // Validate
      const validation = validateFile(file);
      if (!validation.valid) {
        message.error(validation.reason);
        options.onError?.(new Error(validation.reason));
        return;
      }

      setLoading(true);
      setUploadProgress(0);

      try {
        const formData = new FormData();
        formData.append("file", file);
        formData.append("certificate_type", certificateType);
        formData.append("component_id", componentId);
        formData.append("company_id", companyId.toString());

        // Upload with progress
        const response = await api.post(
          `/api/v1/sharpening/${sharpeningId}/certificate`,
          formData,
          {
            headers: { "Content-Type": "multipart/form-data" },
            onUploadProgress: (progressEvent: any) => {
              if (progressEvent.total) {
                setUploadProgress(
                  Math.round((progressEvent.loaded / progressEvent.total) * 100)
                );
              }
            },
          }
        );

        message.success(
          t("certificateUpload.uploadSuccess", "Certificate uploaded successfully")
        );
        await loadCertificates();
        onUploadSuccess?.(response.data);
        setCertificateType("coc"); // Reset
        options.onSuccess?.(response.data);
      } catch (error: any) {
        const errorMsg = error.response?.data?.detail ||
          t("certificateUpload.uploadFailed", "Upload failed");
        message.error(errorMsg);
        options.onError?.(new Error(errorMsg));
      } finally {
        setLoading(false);
        setUploadProgress(0);
      }
    },
    [sharpeningId, componentId, companyId, certificateType, onUploadSuccess, t]
  );

  const handleDelete = async (certificateId: string) => {
    setDeleting(certificateId);
    try {
      await api.delete(
        `/api/v1/sharpening/${sharpeningId}/certificate/${certificateId}`
      );
      message.success(
        t("certificateUpload.deleteSuccess", "Certificate deleted")
      );
      await loadCertificates();
      onDeleteSuccess?.();
    } catch (error) {
      message.error(
        t("certificateUpload.deleteFailed", "Failed to delete certificate")
      );
    } finally {
      setDeleting(null);
    }
  };

  const handleDownload = (certificate: Certificate) => {
    // Create a link and trigger download
    const link = document.createElement("a");
    link.href = certificate.file_path;
    link.download = certificate.file_name;
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  const getFileIcon = (ext: string) => {
    if (ext === "pdf") return <FilePdfOutlined />;
    if (["jpg", "jpeg", "png"].includes(ext))
      return <FileImageOutlined />;
    return null;
  };

  const getStatusBadge = (status: string) => {
    const statusMap: Record<string, "success" | "warning" | "error" | "processing"> = {
      valid: "success",
      invalid: "error",
      expired: "warning",
      pending: "processing",
    };
    return <Tag color={statusMap[status] || "default"}>{status}</Tag>;
  };

  return (
    <Card
      title={t("certificateUpload.title", "Upload Certificate")}
      extra={
        !readOnly && (
          <span style={{ fontSize: "0.85em", color: "#999" }}>
            {t("certificateUpload.iatf", "IATF § 8.6.4")}
          </span>
        )
      }
    >
      {/* IATF Notice */}
      <Alert
        message={t(
          "certificateUpload.iaftNotice",
          "Certificate required for sharpening result 'ok'"
        )}
        type="info"
        showIcon
        style={{ marginBottom: 16 }}
      />

      {!readOnly && (
        <div style={{ marginBottom: 24 }}>
          {/* Certificate Type Selector */}
          <div style={{ marginBottom: 16 }}>
            <label style={{ display: "block", marginBottom: 8 }}>
              {t("certificateUpload.certificateType", "Certificate Type")}
            </label>
            <Select
              value={certificateType}
              onChange={setCertificateType}
              options={CERTIFICATE_TYPES.map((ct) => ({
                value: ct.value,
                label: t(`certificateUpload.type.${ct.value}`, ct.label),
              }))}
              style={{ width: "100%" }}
              disabled={loading}
            />
          </div>

          {/* Upload Area */}
          <Upload.Dragger
            maxCount={1}
            beforeUpload={() => false}
            customRequest={handleUpload}
            disabled={loading || readOnly}
            accept=".pdf,.jpg,.jpeg,.png"
            style={{
              padding: "20px",
              border: "2px dashed #d9d9d9",
            }}
          >
            <p className="ant-upload-drag-icon">
              <Upload />
            </p>
            <p className="ant-upload-text">
              {t("certificateUpload.dragDrop", "Drag & drop or click to select")}
            </p>
            <p className="ant-upload-hint">
              {t("certificateUpload.formats", "PDF, JPG, PNG • Max 5 MB")}
            </p>
          </Upload.Dragger>

          {/* Upload Progress */}
          {uploadProgress > 0 && (
            <div style={{ marginTop: 16 }}>
              <Progress percent={uploadProgress} />
            </div>
          )}
        </div>
      )}

      {/* Certificate List */}
      <div>
        <h4 style={{ marginBottom: 12 }}>
          {t("certificateUpload.uploadedCertificates", "Uploaded Certificates")}
        </h4>
        {certificates.length === 0 ? (
          <Empty
            description={t(
              "certificateUpload.noCertificates",
              "No certificates uploaded"
            )}
          />
        ) : (
          <List
            dataSource={certificates}
            renderItem={(cert: any) => (
              <List.Item
                key={cert.id}
                actions={
                  !readOnly
                    ? [
                        <Button
                          type="text"
                          size="small"
                          icon={<DownloadOutlined />}
                          onClick={() => handleDownload(cert)}
                        />,
                        <Popconfirm
                          title={t(
                            "certificateUpload.confirmDelete",
                            "Delete certificate?"
                          )}
                          onConfirm={() => handleDelete(cert.id)}
                          okText={t("common.yes", "Yes")}
                          cancelText={t("common.no", "No")}
                        >
                          <Button
                            type="text"
                            size="small"
                            danger
                            icon={<DeleteOutlined />}
                            loading={deleting === cert.id}
                          />
                        </Popconfirm>,
                      ]
                    : []
                }
              >
                <List.Item.Meta
                  avatar={getFileIcon(cert.file_extension)}
                  title={
                    <Space>
                      <span>{cert.file_name}</span>
                      {getStatusBadge(cert.validation_status)}
                      {cert.is_valid && (
                        <CheckCircleOutlined
                          style={{ color: "#52c41a" }}
                          title={t(
                            "certificateUpload.validCertificate",
                            "Valid certificate"
                          )}
                        />
                      )}
                    </Space>
                  }
                  description={
                    <Space size="small" split="|">
                      <span>
                        {t("certificateUpload.type", "Type")}:{" "}
                        {t(
                          `certificateUpload.type.${cert.certificate_type}`,
                          cert.certificate_type
                        )}
                      </span>
                      <span>
                        {t("certificateUpload.size", "Size")}:{" "}
                        {(cert.file_size_bytes / 1024).toFixed(1)} KB
                      </span>
                      <span>
                        {t("certificateUpload.uploaded", "Uploaded")}:{" "}
                        {new Date(cert.created_at).toLocaleDateString()}
                      </span>
                    </Space>
                  }
                />
              </List.Item>
            )}
          />
        )}
      </div>
    </Card>
  );
};

export default CertificateUpload;
