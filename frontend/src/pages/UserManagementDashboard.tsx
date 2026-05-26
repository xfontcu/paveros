import React, { useState } from "react";
import {
  Card,
  Tabs,
  Table,
  Button,
  Statistic,
  Row,
  Col,
  Form,
  Select,
  Modal,
  Alert,
  Tag,
  Spin,
  Input,
} from "antd";
import {
  ReloadOutlined,
} from "@ant-design/icons";
import { useQuery, useMutation } from "@tanstack/react-query";
import { api } from "../api";

interface User {
  id: string;
  email: string;
  security_level: number;
  is_active: boolean;
  created_at: string;
  role_count?: number;
}

interface Role {
  id: string;
  role_code: string;
  role_name: string;
  security_level: number;
  company_id: string;
  is_active: boolean;
  permission_count?: number;
}


interface RbacStats {
  total_users: number;
  active_users: number;
  total_roles: number;
  total_permissions: number;
  avg_roles_per_user: number;
  users_without_roles: number;
}

const UserManagementDashboard: React.FC = () => {
  const [activeTab, setActiveTab] = useState("1");
  const [assignForm] = Form.useForm();

  const { data: statsData } = useQuery({
    queryKey: ["rbac-stats"],
    queryFn: async () => {
      const response = await api.get("/api/gap8/statistics");
      return response.data as RbacStats;
    },
    refetchInterval: 60000,
  });

  const { data: usersData, isLoading: usersLoading, refetch: refetchUsers } = useQuery({
    queryKey: ["users"],
    queryFn: async () => {
      const response = await api.get("/api/gap8/users?limit=100");
      return response.data;
    },
  });

  const { data: rolesData, isLoading: rolesLoading } = useQuery({
    queryKey: ["roles"],
    queryFn: async () => {
      const response = await api.get("/api/gap8/roles?limit=100");
      return response.data;
    },
  });

  const { data: permsData, isLoading: permsLoading } = useQuery({
    queryKey: ["permissions"],
    queryFn: async () => {
      const response = await api.get("/api/gap8/permissions?limit=100");
      return response.data;
    },
  });

  const assignRoleMutation = useMutation({
    mutationFn: async (data: { user_id: string; role_id: string; reason?: string }) => {
      const response = await api.post(`/api/gap8/users/${data.user_id}/roles`, data);
      return response.data;
    },
    onSuccess: () => {
      Modal.success({ title: "Role assigned", content: "User role assignment successful" });
      assignForm.resetFields();
      refetchUsers();
    },
  });


  const userColumns = [
    { title: "Email", dataIndex: "email", key: "email", width: 250 },
    { title: "Security Level", dataIndex: "security_level", key: "level", width: 100 },
    { title: "Roles", dataIndex: "role_count", key: "roles", render: (count: number) => <Tag color="blue">{count}</Tag>, width: 80 },
    { title: "Status", dataIndex: "is_active", key: "status", render: (active: boolean) => active ? <Tag color="green">ACTIVE</Tag> : <Tag color="red">INACTIVE</Tag>, width: 100 },
    { title: "Created", dataIndex: "created_at", key: "created", render: (date: string) => new Date(date).toLocaleDateString(), width: 120 },
  ];

  const roleColumns = [
    { title: "Role Code", dataIndex: "role_code", key: "code", width: 150 },
    { title: "Name", dataIndex: "role_name", key: "name", width: 200 },
    { title: "Level", dataIndex: "security_level", key: "level", width: 80 },
    { title: "Permissions", dataIndex: "permission_count", key: "perms", render: (count: number) => <Tag>{count}</Tag>, width: 100 },
    { title: "Status", dataIndex: "is_active", key: "status", render: (active: boolean) => active ? <Tag color="green">ACTIVE</Tag> : <Tag color="red">INACTIVE</Tag>, width: 100 },
  ];

  const permColumns = [
    { title: "Code", dataIndex: "permission_code", key: "code", width: 180 },
    { title: "Description", dataIndex: "description", key: "desc", width: 250 },
    { title: "Resource", dataIndex: "resource_type", key: "resource", width: 120 },
    { title: "Action", dataIndex: "action_type", key: "action", width: 100, render: (action: string) => <Tag color="cyan">{action}</Tag> },
  ];

  return (
    <div style={{ padding: "24px" }}>
      <Card title="👥 User Management & RBAC Dashboard">
        <Row gutter={16} style={{ marginBottom: "24px" }}>
          <Col xs={12} sm={6}>
            <Card size="small">
              <Statistic title="Total Users" value={statsData?.total_users || 0} />
            </Card>
          </Col>
          <Col xs={12} sm={6}>
            <Card size="small">
              <Statistic title="Active Users" value={statsData?.active_users || 0} />
            </Card>
          </Col>
          <Col xs={12} sm={6}>
            <Card size="small">
              <Statistic title="Total Roles" value={statsData?.total_roles || 0} />
            </Card>
          </Col>
          <Col xs={12} sm={6}>
            <Card size="small">
              <Statistic title="Total Permissions" value={statsData?.total_permissions || 0} />
            </Card>
          </Col>
        </Row>

        <Tabs activeKey={activeTab} onChange={setActiveTab}>
          <Tabs.TabPane tab="Users" key="1">
            <Button icon={<ReloadOutlined />} onClick={() => refetchUsers()} style={{ marginBottom: "16px" }}>Refresh</Button>
            <Spin spinning={usersLoading}>
              <Table dataSource={usersData?.users || []} columns={userColumns} rowKey="id" pagination={{ pageSize: 20 }} size="small" />
            </Spin>
          </Tabs.TabPane>

          <Tabs.TabPane tab="Roles" key="2">
            <Spin spinning={rolesLoading}>
              <Table dataSource={rolesData?.roles || []} columns={roleColumns} rowKey="id" pagination={{ pageSize: 20 }} size="small" />
            </Spin>
          </Tabs.TabPane>

          <Tabs.TabPane tab="Permissions" key="3">
            <Spin spinning={permsLoading}>
              <Table dataSource={permsData?.permissions || []} columns={permColumns} rowKey="id" pagination={{ pageSize: 20 }} size="small" />
            </Spin>
          </Tabs.TabPane>

          <Tabs.TabPane tab="Role Assignments" key="4">
            <Card size="small" title="Assign Role to User" style={{ marginBottom: "16px" }}>
              <Form form={assignForm} layout="vertical">
                <Form.Item label="User" name="user_id" rules={[{ required: true }]}>
                  <Select placeholder="Select user" options={usersData?.users?.map((u: User) => ({ label: u.email, value: u.id })) || []} />
                </Form.Item>
                <Form.Item label="Role" name="role_id" rules={[{ required: true }]}>
                  <Select placeholder="Select role" options={rolesData?.roles?.map((r: Role) => ({ label: r.role_name, value: r.id })) || []} />
                </Form.Item>
                <Form.Item label="Reason (Optional)" name="reason">
                  <Input.TextArea rows={2} />
                </Form.Item>
                <Button type="primary" block loading={assignRoleMutation.isPending} onClick={() => {
                  const values = assignForm.getFieldsValue();
                  assignRoleMutation.mutate(values);
                }}>Assign Role</Button>
              </Form>
            </Card>

            <Alert message="Role assignments are tracked with audit trail for compliance" type="info" style={{ marginBottom: "16px" }} showIcon />
          </Tabs.TabPane>
        </Tabs>
      </Card>
    </div>
  );
};

export default UserManagementDashboard;
