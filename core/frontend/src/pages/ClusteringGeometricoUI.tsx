/**
 * GAP 6 - Clustering Geométrico 3D
 * Parametric 3D geometric search for die component reuse
 * React + TypeScript + Ant Design + React Query
 */

import React, { useState } from 'react';
import {
  Tabs,
  Card,
  Form,
  Input,
  Button,
  Table,
  message,
  Spin,
  Tag,
  Space,
  InputNumber,
  Collapse,
  Statistic,
  Row,
  Col,
  Empty,
} from 'antd';
import {
  PlusOutlined,
  SearchOutlined,
  FileAddOutlined,
  LineChartOutlined,
  CheckCircleOutlined,
} from '@ant-design/icons';
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import type { ColumnsType } from 'antd/es/table';
import { api } from '../api';

// ============================================
// TYPES
// ============================================

interface CreateClusterRequest {
  cluster_name: string;
  cluster_description?: string;
  centroid_bbox_length_mm: number;
  centroid_bbox_width_mm: number;
  centroid_bbox_height_mm: number;
  centroid_volume_mm3: number;
}

interface AssignPartRequest {
  part_3d_parameters_id: string;
  cluster_id: string;
  similarity_score: number;
}

interface RegisterPart3DRequest {
  die_id?: string;
  die_component_id?: string;
  bbox_length_mm: number;
  bbox_width_mm: number;
  bbox_height_mm: number;
  volume_mm3: number;
  surface_area_mm2: number;
  num_holes?: number;
  num_slots?: number;
  num_bends?: number;
  num_embosses?: number;
  min_radius_mm?: number;
  max_thickness_mm?: number;
  min_thickness_mm?: number;
}

interface FindSimilarRequest {
  part_3d_parameters_id: string;
  tolerance_percent?: number;
  limit?: number;
}

interface SimilarPart {
  id: string;
  die_id?: string;
  bbox_length_mm: number;
  bbox_width_mm: number;
  bbox_height_mm: number;
  volume_mm3: number;
  similarity_score: number;
  cluster_name: string;
}

interface CreateClusterResponse {
  cluster_id: string;
  cluster_name: string;
  message: string;
}

interface AssignPartResponse {
  assignment_id: string;
  part_3d_parameters_id: string;
  cluster_id: string;
  similarity_score: number;
  assigned_at: string;
  message: string;
}

interface RegisterPart3DResponse {
  part_3d_id: string;
  bbox_length_mm: number;
  bbox_width_mm: number;
  bbox_height_mm: number;
  normalized_at: string;
  message: string;
}

interface FindSimilarPartsResponse {
  query_part_id: string;
  tolerance_percent: number;
  result_count: number;
  similar_parts: SimilarPart[];
}

interface ClusterStats {
  id: string;
  cluster_name: string;
  member_count: number;
  avg_similarity?: number;
  min_similarity?: number;
  max_similarity?: number;
  centroid_bbox_length_mm: number;
  centroid_bbox_width_mm: number;
  centroid_bbox_height_mm: number;
  centroid_volume_mm3: number;
  last_recalc_at?: string;
}

// ============================================
// API HOOKS
// ============================================

const useCreateCluster = () => {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (req: CreateClusterRequest) => {
      const response = await api.post('/api/gap6/clusters', req);
      return response.data as CreateClusterResponse;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['gap6', 'clusters'] });
      message.success('Cluster creado correctamente');
    },
    onError: () => {
      message.error('Error al crear cluster');
    },
  });
};

const useAssignPart = () => {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (req: AssignPartRequest) => {
      const response = await api.post('/api/gap6/assignments', req);
      return response.data as AssignPartResponse;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['gap6', 'assignments'] });
      message.success('Parte asignada al cluster correctamente');
    },
    onError: () => {
      message.error('Error al asignar parte');
    },
  });
};

const useRegisterPart3D = () => {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (req: RegisterPart3DRequest) => {
      const response = await api.post('/api/gap6/parts', req);
      return response.data as RegisterPart3DResponse;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['gap6', 'parts'] });
      message.success('Parámetros 3D registrados correctamente');
    },
    onError: () => {
      message.error('Error al registrar parámetros');
    },
  });
};

const useFindSimilar = () => {
  return useMutation({
    mutationFn: async (req: FindSimilarRequest) => {
      const response = await api.post('/api/gap6/search-similar', req);
      return response.data as FindSimilarPartsResponse;
    },
    onError: () => {
      message.error('Error al buscar partes similares');
    },
  });
};

const useClusterStats = (clusterId: string) => {
  return useQuery({
    queryKey: ['gap6', 'cluster-stats', clusterId],
    queryFn: async () => {
      const response = await api.get(`/api/gap6/clusters/${clusterId}/stats`);
      return response.data as ClusterStats;
    },
    enabled: !!clusterId,
  });
};

// ============================================
// COMPONENTS
// ============================================

const CreateClusterTab: React.FC = () => {
  const [form] = Form.useForm<CreateClusterRequest>();
  const mutation = useCreateCluster();

  const onSubmit = async (values: CreateClusterRequest): Promise<void> => {
    await mutation.mutateAsync(values);
    form.resetFields();
  };

  return (
    <Card title="Crear Nuevo Cluster" style={{ marginBottom: 16 }}>
      <Form<CreateClusterRequest>
        form={form}
        layout="vertical"
        onFinish={onSubmit}
        disabled={mutation.isPending}
      >
        <Form.Item
          label="Nombre del Cluster"
          name="cluster_name"
          rules={[
            { required: true, message: 'Requerido' },
            { min: 3, message: 'Mínimo 3 caracteres' },
            { max: 100, message: 'Máximo 100 caracteres' },
          ]}
        >
          <Input placeholder="P.ej: Cluster_Troqueles_Grandes" />
        </Form.Item>

        <Form.Item
          label="Descripción (opcional)"
          name="cluster_description"
        >
          <Input.TextArea placeholder="Descripción del cluster" rows={3} />
        </Form.Item>

        <Row gutter={16}>
          <Col xs={24} sm={12} md={6}>
            <Form.Item
              label="Largo Centroide (mm)"
              name="centroid_bbox_length_mm"
              rules={[
                { required: true, message: 'Requerido' },
              ]}
            >
              <InputNumber min={0.001} step={0.1} precision={3} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12} md={6}>
            <Form.Item
              label="Ancho Centroide (mm)"
              name="centroid_bbox_width_mm"
              rules={[{ required: true, message: 'Requerido' }]}
            >
              <InputNumber min={0.001} step={0.1} precision={3} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12} md={6}>
            <Form.Item
              label="Alto Centroide (mm)"
              name="centroid_bbox_height_mm"
              rules={[{ required: true, message: 'Requerido' }]}
            >
              <InputNumber min={0.001} step={0.1} precision={3} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12} md={6}>
            <Form.Item
              label="Volumen Centroide (mm³)"
              name="centroid_volume_mm3"
              rules={[{ required: true, message: 'Requerido' }]}
            >
              <InputNumber min={0.01} step={1} precision={2} />
            </Form.Item>
          </Col>
        </Row>

        <Form.Item>
          <Button
            type="primary"
            icon={<PlusOutlined />}
            loading={mutation.isPending}
            htmlType="submit"
          >
            Crear Cluster
          </Button>
        </Form.Item>
      </Form>
    </Card>
  );
};

const RegisterPart3DTab: React.FC = () => {
  const [form] = Form.useForm<RegisterPart3DRequest>();
  const mutation = useRegisterPart3D();

  const onSubmit = async (values: RegisterPart3DRequest): Promise<void> => {
    await mutation.mutateAsync(values);
    form.resetFields();
  };

  return (
    <Card title="Registrar Parámetros 3D de Pieza" style={{ marginBottom: 16 }}>
      <Form<RegisterPart3DRequest>
        form={form}
        layout="vertical"
        onFinish={onSubmit}
        disabled={mutation.isPending}
      >
        <Row gutter={16}>
          <Col xs={24} md={12}>
            <Form.Item
              label="Troquel ID (opcional)"
              name="die_id"
            >
              <Input placeholder="UUID del troquel" />
            </Form.Item>
          </Col>
          <Col xs={24} md={12}>
            <Form.Item
              label="Componente ID (opcional)"
              name="die_component_id"
            >
              <Input placeholder="UUID del componente" />
            </Form.Item>
          </Col>
        </Row>

        <Row gutter={16}>
          <Col xs={24} sm={12} md={6}>
            <Form.Item
              label="Largo (mm)"
              name="bbox_length_mm"
              rules={[{ required: true, message: 'Requerido' }]}
            >
              <InputNumber min={0.001} step={0.1} precision={3} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12} md={6}>
            <Form.Item
              label="Ancho (mm)"
              name="bbox_width_mm"
              rules={[{ required: true, message: 'Requerido' }]}
            >
              <InputNumber min={0.001} step={0.1} precision={3} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12} md={6}>
            <Form.Item
              label="Alto (mm)"
              name="bbox_height_mm"
              rules={[{ required: true, message: 'Requerido' }]}
            >
              <InputNumber min={0.001} step={0.1} precision={3} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12} md={6}>
            <Form.Item
              label="Volumen (mm³)"
              name="volume_mm3"
              rules={[{ required: true, message: 'Requerido' }]}
            >
              <InputNumber min={0.01} step={1} precision={2} />
            </Form.Item>
          </Col>
        </Row>

        <Row gutter={16}>
          <Col xs={24} md={12}>
            <Form.Item
              label="Área Superficial (mm²)"
              name="surface_area_mm2"
              rules={[{ required: true, message: 'Requerido' }]}
            >
              <InputNumber min={0.01} step={1} precision={2} />
            </Form.Item>
          </Col>
          <Col xs={24} md={12}>
            <Form.Item label="Radio Mínimo (mm)" name="min_radius_mm">
              <InputNumber min={0.001} step={0.1} precision={3} />
            </Form.Item>
          </Col>
        </Row>

        <Row gutter={16}>
          <Col xs={24} sm={12} md={6}>
            <Form.Item label="Agujeros" name="num_holes">
              <InputNumber min={0} defaultValue={0} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12} md={6}>
            <Form.Item label="Ranuras" name="num_slots">
              <InputNumber min={0} defaultValue={0} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12} md={6}>
            <Form.Item label="Dobleces" name="num_bends">
              <InputNumber min={0} defaultValue={0} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12} md={6}>
            <Form.Item label="Abullonados" name="num_embosses">
              <InputNumber min={0} defaultValue={0} />
            </Form.Item>
          </Col>
        </Row>

        <Form.Item>
          <Button
            type="primary"
            icon={<FileAddOutlined />}
            loading={mutation.isPending}
            htmlType="submit"
          >
            Registrar Parámetros
          </Button>
        </Form.Item>
      </Form>
    </Card>
  );
};

const SearchSimilarTab: React.FC = () => {
  const [form] = Form.useForm<FindSimilarRequest>();
  const [results, setResults] = useState<FindSimilarPartsResponse | null>(null);
  const mutation = useFindSimilar();

  const onSubmit = async (values: FindSimilarRequest): Promise<void> => {
    const result = await mutation.mutateAsync(values);
    setResults(result);
  };

  const columns: ColumnsType<SimilarPart> = [
    {
      title: 'ID Parte',
      dataIndex: 'id',
      key: 'id',
      render: (text: string) => <code style={{ fontSize: 11 }}>{text.substring(0, 8)}...</code>,
    },
    {
      title: 'Cluster',
      dataIndex: 'cluster_name',
      key: 'cluster_name',
    },
    {
      title: 'Largo (mm)',
      dataIndex: 'bbox_length_mm',
      key: 'bbox_length_mm',
      render: (val: number) => val.toFixed(3),
    },
    {
      title: 'Ancho (mm)',
      dataIndex: 'bbox_width_mm',
      key: 'bbox_width_mm',
      render: (val: number) => val.toFixed(3),
    },
    {
      title: 'Alto (mm)',
      dataIndex: 'bbox_height_mm',
      key: 'bbox_height_mm',
      render: (val: number) => val.toFixed(3),
    },
    {
      title: 'Similitud',
      dataIndex: 'similarity_score',
      key: 'similarity_score',
      render: (val: number) => {
        const percentage = Math.round((1 - val) * 100);
        return (
          <Tag color={percentage > 90 ? 'green' : percentage > 70 ? 'orange' : 'red'}>
            {percentage}%
          </Tag>
        );
      },
    },
  ];

  return (
    <Card title="Buscar Partes Similares" style={{ marginBottom: 16 }}>
      <Form<FindSimilarRequest>
        form={form}
        layout="vertical"
        onFinish={onSubmit}
        disabled={mutation.isPending}
      >
        <Form.Item
          label="ID Parte 3D"
          name="part_3d_parameters_id"
          rules={[{ required: true, message: 'Requerido' }]}
        >
          <Input placeholder="UUID de la parte" />
        </Form.Item>

        <Row gutter={16}>
          <Col xs={24} md={12}>
            <Form.Item
              label="Tolerancia (%)"
              name="tolerance_percent"
              initialValue={5}
            >
              <InputNumber min={0.1} max={100} step={0.1} precision={2} />
            </Form.Item>
          </Col>
          <Col xs={24} md={12}>
            <Form.Item
              label="Límite de Resultados"
              name="limit"
              initialValue={20}
            >
              <InputNumber min={1} max={100} />
            </Form.Item>
          </Col>
        </Row>

        <Form.Item>
          <Button
            type="primary"
            icon={<SearchOutlined />}
            loading={mutation.isPending}
            htmlType="submit"
          >
            Buscar
          </Button>
        </Form.Item>
      </Form>

      {results && (
        <Card style={{ marginTop: 16 }} type="inner">
          <Row gutter={16} style={{ marginBottom: 16 }}>
            <Col xs={24} md={12}>
              <Statistic
                title="Partes Encontradas"
                value={results.result_count}
                prefix={<SearchOutlined />}
              />
            </Col>
            <Col xs={24} md={12}>
              <Statistic
                title="Tolerancia Aplicada"
                value={results.tolerance_percent}
                suffix="%"
              />
            </Col>
          </Row>

          {results.result_count > 0 ? (
            <Table
              columns={columns}
              dataSource={results.similar_parts.map((p: SimilarPart, i: number) => ({
                ...p,
                key: i,
              }))}
              pagination={{ pageSize: 10 }}
              size="small"
            />
          ) : (
            <Empty description="No se encontraron partes similares" />
          )}
        </Card>
      )}
    </Card>
  );
};

const AssignPartTab: React.FC = () => {
  const [form] = Form.useForm<AssignPartRequest>();
  const mutation = useAssignPart();

  const onSubmit = async (values: AssignPartRequest): Promise<void> => {
    const numericScore = typeof values.similarity_score === 'string'
      ? parseFloat(values.similarity_score)
      : values.similarity_score;

    if (numericScore < 0 || numericScore > 1) {
      message.error('La similitud debe estar entre 0.0 y 1.0');
      return;
    }

    await mutation.mutateAsync({
      ...values,
      similarity_score: numericScore,
    });
    form.resetFields();
  };

  return (
    <Card title="Asignar Parte a Cluster" style={{ marginBottom: 16 }}>
      <Form<AssignPartRequest>
        form={form}
        layout="vertical"
        onFinish={onSubmit}
        disabled={mutation.isPending}
      >
        <Form.Item
          label="ID Parte 3D"
          name="part_3d_parameters_id"
          rules={[{ required: true, message: 'Requerido' }]}
        >
          <Input placeholder="UUID de la parte" />
        </Form.Item>

        <Form.Item
          label="ID Cluster"
          name="cluster_id"
          rules={[{ required: true, message: 'Requerido' }]}
        >
          <Input placeholder="UUID del cluster" />
        </Form.Item>

        <Form.Item
          label="Score de Similitud (0.0 = idéntica, 1.0 = diferente)"
          name="similarity_score"
          rules={[{ required: true, message: 'Requerido' }]}
        >
          <InputNumber min={0} max={1} step={0.001} precision={3} />
        </Form.Item>

        <Form.Item>
          <Button
            type="primary"
            icon={<CheckCircleOutlined />}
            loading={mutation.isPending}
            htmlType="submit"
          >
            Asignar
          </Button>
        </Form.Item>
      </Form>
    </Card>
  );
};

const ClusterStatsTab: React.FC = () => {
  const [clusterId, setClusterId] = useState<string>('');
  const { data: stats, isPending } = useClusterStats(clusterId);

  return (
    <Card title="Estadísticas del Cluster" style={{ marginBottom: 16 }}>
      <Space style={{ marginBottom: 16 }}>
        <Input
          placeholder="ID del Cluster"
          style={{ width: 300 }}
          value={clusterId}
          onChange={(e: React.ChangeEvent<HTMLInputElement>) => setClusterId(e.target.value)}
        />
        <Button type="primary" onClick={() => setClusterId(clusterId)}>
          Cargar
        </Button>
      </Space>

      <Spin spinning={isPending}>
        {stats ? (
          <Card type="inner">
            <Row gutter={16}>
              <Col xs={24} sm={12} md={6}>
                <Statistic title="Nombre" value={stats.cluster_name} />
              </Col>
              <Col xs={24} sm={12} md={6}>
                <Statistic title="Miembros" value={stats.member_count} />
              </Col>
              <Col xs={24} sm={12} md={6}>
                <Statistic
                  title="Similitud Promedio"
                  value={stats.avg_similarity ? (stats.avg_similarity * 100).toFixed(1) : 'N/A'}
                  suffix="%"
                />
              </Col>
              <Col xs={24} sm={12} md={6}>
                <Statistic
                  title="Similitud Rango"
                  value={
                    stats.min_similarity && stats.max_similarity
                      ? `${(stats.min_similarity * 100).toFixed(0)}-${(stats.max_similarity * 100).toFixed(0)}%`
                      : 'N/A'
                  }
                />
              </Col>
            </Row>

            <Collapse style={{ marginTop: 16 }} items={[{
              key: '1',
              label: 'Dimensiones Centroide',
              children: (
                <Row gutter={16}>
                  <Col xs={24} sm={12} md={6}>
                    <Statistic
                      title="Largo (mm)"
                      value={stats.centroid_bbox_length_mm.toFixed(3)}
                    />
                  </Col>
                  <Col xs={24} sm={12} md={6}>
                    <Statistic
                      title="Ancho (mm)"
                      value={stats.centroid_bbox_width_mm.toFixed(3)}
                    />
                  </Col>
                  <Col xs={24} sm={12} md={6}>
                    <Statistic
                      title="Alto (mm)"
                      value={stats.centroid_bbox_height_mm.toFixed(3)}
                    />
                  </Col>
                  <Col xs={24} sm={12} md={6}>
                    <Statistic
                      title="Volumen (mm³)"
                      value={stats.centroid_volume_mm3.toFixed(2)}
                    />
                  </Col>
                </Row>
              ),
            }]} />

            {stats.last_recalc_at && (
              <div style={{ marginTop: 16, fontSize: 12, color: '#888' }}>
                Última recalculación: {new Date(stats.last_recalc_at).toLocaleString()}
              </div>
            )}
          </Card>
        ) : clusterId ? (
          <Empty description="Cargue el cluster para ver estadísticas" />
        ) : null}
      </Spin>
    </Card>
  );
};

// ============================================
// MAIN COMPONENT
// ============================================

const ClusteringGeometricoUI: React.FC = () => {
  const tabItems = [
    {
      key: '1',
      label: 'Crear Cluster',
      icon: <PlusOutlined />,
      children: <CreateClusterTab />,
    },
    {
      key: '2',
      label: 'Registrar Parámetros 3D',
      icon: <FileAddOutlined />,
      children: <RegisterPart3DTab />,
    },
    {
      key: '3',
      label: 'Buscar Similares',
      icon: <SearchOutlined />,
      children: <SearchSimilarTab />,
    },
    {
      key: '4',
      label: 'Asignar a Cluster',
      icon: <CheckCircleOutlined />,
      children: <AssignPartTab />,
    },
    {
      key: '5',
      label: 'Estadísticas',
      icon: <LineChartOutlined />,
      children: <ClusterStatsTab />,
    },
  ];

  return (
    <div style={{ padding: '24px' }}>
      <Card title="GAP 6 — Clustering Geométrico 3D" style={{ marginBottom: 24 }}>
        <p>
          Sistema de búsqueda de partes similares basado en parámetros geométricos 3D.
          Utiliza distancia euclidiana normalizada para encontrar componentes reutilizables.
        </p>
      </Card>

      <Tabs items={tabItems} />
    </div>
  );
};

export default ClusteringGeometricoUI;
