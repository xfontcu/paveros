import { RolesList } from '@/components/admin/RolesList';

export default function RbacTest() {
  return (
    <div className="min-h-screen bg-gray-100 p-8">
      <div className="max-w-6xl mx-auto">
        <h1 className="text-3xl font-bold mb-8">RBAC Management Test</h1>
        <RolesList />
      </div>
    </div>
  );
}
