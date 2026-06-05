import React, { useState } from 'react';
import { Card, Tabs, Button, Form, Input, Select, DatePicker, Table, Modal, Upload, Tag, Spin, message, Empty } from 'antd';
import { UploadOutlined } from '@ant-design/icons';
import { PageHeader } from '../components/ui/PageHeader';
import { MasterDataSelect } from '../components/ui/MasterDataSelect';
import { useQuery, useMutation } from '@tanstack/react-query';
import { api } from '../api';

interface MaterialBatch {
  batch_id: number;
  batch_code: string;
  supplier_id: string;
  material_type: string;
  batch_date: string;
  quantity_kg: number;
  lot_number: string;
  traceability_code: string;
  creation_date: string;
}

interface Supplier {
  id: string;
  name: string;
  code: string;
}

const MaterialBatchManagement: React.FC = () => {
  const [form1] = Form.useForm();
  const [form2] = Form.useForm();
  const [form3] = Form.useForm();
  const [selectedBatchId, setSelectedBatchId] = useState<number | null>(null);
  const [fileList, setFileList] = useState<any[]>([]);
  // Fetch suppliers
  const { data: suppliers = [], isLoading: suppliersLoading } = useQuery({
    queryKey: ['suppliers'],
    queryFn: async () => {
      const response = await api.get('/api/master/suppliers');
      return response.data;
    },
  });

  // Fetch material batches
  const { data: batches = [], isLoading: batchesLoading, refetch: refetchBatches } = useQuery({
    queryKey: ['material_batches'],
    queryFn: async () => {
      const response = await api.get('/api/gap9/batches');
      return response.data;
    },
  });

  // Fetch batch details with certificates and allocations
  const { data: batchDetail, isLoading: detailLoading } = useQuery({
    queryKey: ['batch_detail', selectedBatchId],
    queryFn: async () => {
      if (!selectedBatchId) return null;
      const response = await api.get(`/api/gap9/batches/${selectedBatchId}/status`);
      return response.data;
    },
    enabled: !!selectedBatchId,
  });

  // Create batch mutation
  const createBatchMutation = useMutation({
    mutationFn: async (values: any) => {
      const response = await api.post('/api/gap9/batches', {
        supplier_id: values.supplier_id,
        material_type: values.material_type,
        batch_date: values.batch_date?.format('YYYY-MM-DD'),
        quantity_kg: values.quantity_kg,
        lot_number: values.lot_number,
      });
      return response.data;
    },
    onSuccess: () => {
      message.success('Material batch created successfully');
      form1.resetFields();
      refetchBatches();
    },
    onError: (error: any) => {
      message.error(error.response?.data?.message || 'Error creating batch');
    },
  });

  // Upload certificate mutation
  const uploadCertificateMutation = useMutation({
    mutationFn: async (formData: FormData) => {
      const response = await api.post('/api/gap9/certificates', formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
      });
      return response.data;
    },
    onSuccess: () => {
      message.success('Certificate uploaded successfully');
      form2.resetFields();
      setFileList([]);
      refetchBatches();
    },
    onError: (error: any) => {
      message.error(error.response?.data?.message || 'Error uploading certificate');
    },
  });

  // Allocate material mutation
  const allocateMaterialMutation = useMutation({
    mutationFn: async (values: any) => {
      const response = await api.post('/api/gap9/allocations', {
        batch_id: values.batch_id,
        article_code: values.article_code,
        allocated_quantity_kg: values.allocated_quantity_kg,
        production_line: values.production_line,
      });
      return response.data;
    },
    onSuccess: () => {
      message.success('Material allocated successfully');
      form3.resetFields();
      refetchBatches();
    },
    onError: (error: any) => {
      message.error(error.response?.data?.message || 'Error allocating material');
    },
  });

  const handleCreateBatch = async (values: any) => {
    createBatchMutation.mutate(values);
  };

  const handleUploadCertificate = async (values: any) => {
    if (fileList.length === 0) {
      message.error('Please select a certificate file');
      return;
    }

    const formData = new FormData();
    formData.append('batch_id', values.batch_id);
    formData.append('certificate_number', values.certificate_number);
    formData.append('cert_date', values.cert_date?.format('YYYY-MM-DD'));
    formData.append('cert_expiry', values.cert_expiry?.format('YYYY-MM-DD'));
    formData.append('cert_type', values.cert_type || '3.1');
    if (fileList[0]) {
      formData.append('certificate_file', fileList[0].originFileObj);
    }

    uploadCertificateMutation.mutate(formData);
  };

  const handleAllocateMaterial = async (values: any) => {
    allocateMaterialMutation.mutate(values);
  };

  const certificateStatusColor = (status: string) => {
    const statusMap = {
      'VERIFIED': 'green',
      'PENDING': 'orange',
      'REJECTED': 'red',
      'EXPIRED': 'volcano',
    };
    return statusMap[status as keyof typeof statusMap] || 'default';
  };

  const allocationStatusColor = (status: string) => {
    const statusMap = {
      'CONSUMED': 'green',
      'IN_PRODUCTION': 'blue',
      'PENDING': 'orange',
      'SCRAP': 'red',
    };
    return statusMap[status as keyof typeof statusMap] || 'default';
  };

  const batchColumns = [
    { title: 'Batch Code', dataIndex: 'batch_code', key: 'batch_code' },
    { title: 'Material Type', dataIndex: 'material_type', key: 'material_type' },
    { title: 'Qty (kg)', dataIndex: 'quantity_kg', key: 'quantity_kg', align: 'right' as const },
    { title: 'Batch Date', dataIndex: 'batch_date', key: 'batch_date' },
    { title: 'Traceability', dataIndex: 'traceability_code', key: 'traceability_code', width: 200 },
    {
      title: 'Action',
      key: 'action',
      render: (_: any, record: MaterialBatch) => (
        <Button type="primary" size="small" onClick={() => setSelectedBatchId(record.batch_id)}>
          View Details
        </Button>
      ),
    },
  ];

  const certificateColumns = [
    { title: 'Certificate #', dataIndex: 'certificate_number', key: 'certificate_number' },
    { title: 'Type', dataIndex: 'cert_type', key: 'cert_type' },
    { title: 'Lab', dataIndex: 'lab_name', key: 'lab_name' },
    { title: 'Expiry', dataIndex: 'cert_expiry', key: 'cert_expiry' },
    {
      title: 'Status',
      dataIndex: 'validation_status',
      key: 'validation_status',
      render: (status: string) => <Tag color={certificateStatusColor(status)}>{status}</Tag>,
    },
  ];

  const allocationColumns = [
    { title: 'Article Code', dataIndex: 'article_code', key: 'article_code' },
    { title: 'Quantity (kg)', dataIndex: 'allocated_quantity_kg', key: 'allocated_quantity_kg', align: 'right' as const },
    { title: 'Prod. Line', dataIndex: 'production_line', key: 'production_line' },
    { title: 'Allocated Date', dataIndex: 'allocated_date', key: 'allocated_date' },
    {
      title: 'Consumption Status',
      dataIndex: 'consumption_status',
      key: 'consumption_status',
      render: (status: string) => <Tag color={allocationStatusColor(status)}>{status}</Tag>,
    },
  ];

  return (
    <div style={{ padding: '24px' }}>
      <PageHeader
        title="Gestión de Lotes de Material"
        subtitle="Control documental de coladas + Certificados 3.1"
        className="mb-6"
      />
      <Card title="Material Batch Management - Control Documental de Coladas + Certificados 3.1" bordered={false}>
        <Tabs
          defaultActiveKey="1"
          items={[
            {
              label: '📋 Register Batch',
              key: '1',
              children: (
                <Form
                  form={form1}
                  layout="vertical"
                  onFinish={handleCreateBatch}
                  style={{ maxWidth: '600px' }}
                >
                  <Form.Item
                    label="Supplier"
                    name="supplier_id"
                    rules={[{ required: true, message: 'Please select a supplier' }]}
                  >
                    <Select
                      loading={suppliersLoading}
                      placeholder="Select supplier"
                      optionLabelProp="label"
                    >
                      {suppliers.map((sup: Supplier) => (
                        <Select.Option key={sup.id} value={sup.id} label={`${sup.code} - ${sup.name}`}>
                          {sup.code} - {sup.name}
                        </Select.Option>
                      ))}
                    </Select>
                  </Form.Item>

                  <Form.Item
                    label="Material Type"
                    name="material_type"
                    rules={[{ required: true, message: 'Please select material type' }]}
                  >
                    {/* Zero-Typing P1: dropdown maestra materials (V599) */}
                    <MasterDataSelect endpoint="materials" placeholder="Select material" />
                  </Form.Item>

                  <Form.Item
                    label="Batch Date"
                    name="batch_date"
                    rules={[{ required: true, message: 'Please select batch date' }]}
                  >
                    <DatePicker />
                  </Form.Item>

                  <Form.Item
                    label="Quantity (kg)"
                    name="quantity_kg"
                    rules={[{ required: true, message: 'Please enter quantity' }]}
                  >
                    <Input type="number" placeholder="0.00" />
                  </Form.Item>

                  <Form.Item label="Lot Number" name="lot_number">
                    {/* EXEMPT Pilar 2: lot number viene en etiqueta proveedor externo (codigo no maestra interna) */}
                    <Input data-zerotyping-exempt="supplier-external-lot-code" placeholder="Optional lot number" />
                  </Form.Item>

                  <Button type="primary" htmlType="submit" loading={createBatchMutation.isPending}>
                    Create Batch
                  </Button>
                </Form>
              ),
            },
            {
              label: '📄 Upload Certificates',
              key: '2',
              children: (
                <Form
                  form={form2}
                  layout="vertical"
                  onFinish={handleUploadCertificate}
                  style={{ maxWidth: '600px' }}
                >
                  <Form.Item
                    label="Select Batch"
                    name="batch_id"
                    rules={[{ required: true, message: 'Please select a batch' }]}
                  >
                    <Select
                      loading={batchesLoading}
                      placeholder="Select batch"
                      optionLabelProp="label"
                    >
                      {batches.map((batch: MaterialBatch) => (
                        <Select.Option key={batch.batch_id} value={batch.batch_id} label={batch.batch_code}>
                          {batch.batch_code} - {batch.material_type}
                        </Select.Option>
                      ))}
                    </Select>
                  </Form.Item>

                  <Form.Item
                    label="Certificate Number"
                    name="certificate_number"
                    rules={[{ required: true, message: 'Please enter certificate number' }]}
                  >
                    {/* EXEMPT Pilar 2: certificate number externo proveedor (Mill Test Report ID) */}
                    <Input data-zerotyping-exempt="supplier-external-cert-id" placeholder="e.g., MRN123456" />
                  </Form.Item>

                  <Form.Item
                    label="Certificate Date"
                    name="cert_date"
                    rules={[{ required: true, message: 'Please select certificate date' }]}
                  >
                    <DatePicker />
                  </Form.Item>

                  <Form.Item
                    label="Expiry Date"
                    name="cert_expiry"
                    rules={[{ required: true, message: 'Please select expiry date' }]}
                  >
                    <DatePicker />
                  </Form.Item>

                  <Form.Item label="Certificate Type" name="cert_type" initialValue="3.1">
                    <Select>
                      <Select.Option value="3.1">3.1 (Material Certificate)</Select.Option>
                      <Select.Option value="CoC">CoC (Certificate of Conformance)</Select.Option>
                      <Select.Option value="Mill">Mill Certificate</Select.Option>
                    </Select>
                  </Form.Item>

                  <Form.Item
                    label="Certificate File (PDF)"
                    rules={[{ required: true, message: 'Please upload certificate file' }]}
                  >
                    <Upload
                      accept=".pdf"
                      fileList={fileList}
                      onChange={(e) => setFileList(e.fileList)}
                      beforeUpload={() => false}
                    >
                      <Button icon={<UploadOutlined />}>Click to Upload PDF</Button>
                    </Upload>
                  </Form.Item>

                  <Button type="primary" htmlType="submit" loading={uploadCertificateMutation.isPending}>
                    Upload Certificate
                  </Button>
                </Form>
              ),
            },
            {
              label: '🔗 Allocate Material',
              key: '3',
              children: (
                <Form
                  form={form3}
                  layout="vertical"
                  onFinish={handleAllocateMaterial}
                  style={{ maxWidth: '600px' }}
                >
                  <Form.Item
                    label="Select Batch"
                    name="batch_id"
                    rules={[{ required: true, message: 'Please select a batch' }]}
                  >
                    <Select
                      loading={batchesLoading}
                      placeholder="Select batch"
                      optionLabelProp="label"
                    >
                      {batches.map((batch: MaterialBatch) => (
                        <Select.Option key={batch.batch_id} value={batch.batch_id} label={batch.batch_code}>
                          {batch.batch_code} - {batch.quantity_kg} kg available
                        </Select.Option>
                      ))}
                    </Select>
                  </Form.Item>

                  <Form.Item
                    label="Article Code"
                    name="article_code"
                    rules={[{ required: true, message: 'Please select article' }]}
                  >
                    {/* Zero-Typing P1: dropdown maestra articles */}
                    <MasterDataSelect endpoint="articles" valueField="article_code" labelField="article_code" placeholder="Select article" />
                  </Form.Item>

                  <Form.Item
                    label="Quantity to Allocate (kg)"
                    name="allocated_quantity_kg"
                    rules={[{ required: true, message: 'Please enter quantity' }]}
                  >
                    <Input type="number" placeholder="0.00" />
                  </Form.Item>

                  <Form.Item label="Production Line" name="production_line">
                    <Input placeholder="e.g., LINE-A1" />
                  </Form.Item>

                  <Button type="primary" htmlType="submit" loading={allocateMaterialMutation.isPending}>
                    Allocate Material
                  </Button>
                </Form>
              ),
            },
            {
              label: '📊 Batch Traceability',
              key: '4',
              children: (
                <div>
                  <Table
                    columns={batchColumns}
                    dataSource={batches}
                    loading={batchesLoading}
                    rowKey="batch_id"
                    pagination={{ pageSize: 10 }}
                  />

                  {selectedBatchId && (
                    <Modal
                      title={`Batch Details - ${batchDetail?.batch_code}`}
                      open={!!selectedBatchId}
                      onCancel={() => setSelectedBatchId(null)}
                      width={1000}
                      footer={null}
                    >
                      <Spin spinning={detailLoading}>
                        {batchDetail && (
                          <div>
                            <Card title="Batch Information" size="small" style={{ marginBottom: '16px' }}>
                              <p><strong>Batch Code:</strong> {batchDetail.batch_code}</p>
                              <p><strong>Material Type:</strong> {batchDetail.material_type}</p>
                              <p><strong>Quantity:</strong> {batchDetail.quantity_kg} kg</p>
                              <p><strong>Traceability Code:</strong> <code>{batchDetail.traceability_code}</code></p>
                              <p><strong>Certification Status:</strong> <Tag color={batchDetail.certification_status === 'CERTIFIED' ? 'green' : 'orange'}>{batchDetail.certification_status}</Tag></p>
                            </Card>

                            <Card title="Certificates" size="small" style={{ marginBottom: '16px' }}>
                              {batchDetail.certificates && batchDetail.certificates.length > 0 ? (
                                <Table
                                  columns={certificateColumns}
                                  dataSource={batchDetail.certificates}
                                  size="small"
                                  rowKey="cert_id"
                                  pagination={false}
                                />
                              ) : (
                                <Empty description="No certificates uploaded" />
                              )}
                            </Card>

                            <Card title="Allocations" size="small">
                              {batchDetail.allocations && batchDetail.allocations.length > 0 ? (
                                <Table
                                  columns={allocationColumns}
                                  dataSource={batchDetail.allocations}
                                  size="small"
                                  rowKey="allocation_id"
                                  pagination={false}
                                />
                              ) : (
                                <Empty description="No allocations yet" />
                              )}
                            </Card>
                          </div>
                        )}
                      </Spin>
                    </Modal>
                  )}
                </div>
              ),
            },
          ]}
        />
      </Card>
    </div>
  );
};

export default MaterialBatchManagement;
