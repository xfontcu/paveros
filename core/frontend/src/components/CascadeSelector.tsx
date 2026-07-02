/**
 * CascadeSelector Component
 * Selector piramidal: Grupo → Empresa → Departamento
 * Integrado con AuthContext para RLS automático + i18n
 */

import React, { useState, useContext, useEffect } from 'react';
import { useTranslation } from 'react-i18next';
import { AuthContext } from '../contexts/AuthContext';

interface CascadeSelectorProps {
  onCompanyChange?: (companyId: string) => void;
  onDepartmentChange?: (departmentId: string) => void;
  allowEdit?: boolean;
  compact?: boolean;
}

interface Company {
  id: string;
  code: string;
  name: string;
}

interface Department {
  id: string;
  code: string;
  name: string;
  company_id: string;
}

export const CascadeSelector: React.FC<CascadeSelectorProps> = ({
  onCompanyChange,
  onDepartmentChange,
  allowEdit = true,
  compact = false,
}) => {
  const { t } = useTranslation();
  const authContext = useContext(AuthContext);
  const user = authContext?.user;

  const [companies, setCompanies] = useState<Company[]>([]);
  const [departments, setDepartments] = useState<Department[]>([]);
  const [selectedCompany, setSelectedCompany] = useState<string>(user?.company_id?.toString() || '');
  const [selectedDepartment, setSelectedDepartment] = useState<string>(user?.department_id || '');
  const [isLoading, setIsLoading] = useState(false);

  // Mock data - en producción obtener del backend
  useEffect(() => {
    if (user?.security_level === 5) {
      setCompanies([
        { id: '10', code: 'GRP', name: 'Grupo Pàver' },
        { id: '20', code: 'PAV', name: 'Pàver' },
        { id: '30', code: 'REL', name: 'Relem' },
        { id: '40', code: 'FON', name: 'Fontime' },
      ]);
    } else {
      setCompanies([
        {
          id: user?.company_id?.toString() || '10',
          code: 'GRP',
          name: 'Grupo Pàver',
        },
      ]);
    }
  }, [user?.security_level, user?.company_id]);

  useEffect(() => {
    if (selectedCompany) {
      setIsLoading(true);
      const deptMock: Record<string, Department[]> = {
        '10': [
          { id: '1', code: 'ENG', name: t('departments.engineering'), company_id: '10' },
          { id: '2', code: 'QAL', name: t('departments.quality'), company_id: '10' },
          { id: '3', code: 'PRD', name: t('departments.production'), company_id: '10' },
        ],
        '20': [
          { id: '11', code: 'ENG', name: t('departments.engineering'), company_id: '20' },
          { id: '12', code: 'QAL', name: t('departments.quality'), company_id: '20' },
        ],
        '30': [
          { id: '21', code: 'MNT', name: t('departments.maintenance'), company_id: '30' },
          { id: '22', code: 'ADM', name: t('departments.administration'), company_id: '30' },
        ],
        '40': [
          { id: '31', code: 'PRD', name: t('departments.production'), company_id: '40' },
        ],
      };

      setDepartments(deptMock[selectedCompany] || []);

      const deptInCompany = deptMock[selectedCompany]?.find((d) => d.id === selectedDepartment);
      if (!deptInCompany && selectedDepartment) {
        setSelectedDepartment('');
      }

      setIsLoading(false);
    }
  }, [selectedCompany, selectedDepartment, t]);

  const handleCompanyChange = (e: React.ChangeEvent<HTMLSelectElement>) => {
    const companyId = e.target.value;
    setSelectedCompany(companyId);
    onCompanyChange?.(companyId);
  };

  const handleDepartmentChange = (e: React.ChangeEvent<HTMLSelectElement>) => {
    const departmentId = e.target.value;
    setSelectedDepartment(departmentId);
    onDepartmentChange?.(departmentId);
  };

  if (compact) {
    return (
      <div className="flex gap-2 items-end">
        <div className="flex-1">
          <label className="block text-xs font-semibold text-gray-700 mb-1">{t('cascade.company')}</label>
          <select
            value={selectedCompany}
            onChange={handleCompanyChange}
            disabled={!allowEdit || companies.length === 1}
            className="w-full px-2 py-1 text-sm border border-gray-300 rounded disabled:bg-gray-100"
          >
            <option value="">{t('common.select')}</option>
            {companies.map((c) => (
              <option key={c.id} value={c.id}>
                {c.code} - {c.name}
              </option>
            ))}
          </select>
        </div>

        <div className="flex-1">
          <label className="block text-xs font-semibold text-gray-700 mb-1">{t('cascade.department')}</label>
          <select
            value={selectedDepartment}
            onChange={handleDepartmentChange}
            disabled={!allowEdit || !selectedCompany}
            className="w-full px-2 py-1 text-sm border border-gray-300 rounded disabled:bg-gray-100"
          >
            <option value="">{t('cascade.allDepartments')}</option>
            {departments.map((d) => (
              <option key={d.id} value={d.id}>
                {d.code} - {d.name}
              </option>
            ))}
          </select>
        </div>
      </div>
    );
  }

  return (
    <div className="bg-white p-4 rounded-lg border border-gray-200 shadow-sm">
      <div className="mb-4">
        <h3 className="text-sm font-bold text-gray-900 mb-4">🏢 {t('cascade.title')}</h3>

        <div className="space-y-4">
          <div>
            <label className="block text-xs font-semibold text-gray-700 mb-2">
              📌 {t('cascade.group')}
            </label>
            <div className="px-3 py-2 bg-blue-50 border border-blue-200 rounded text-sm text-gray-700 font-medium">
              {user?.company_id === 10 ? '🔝 ' + t('companies.grupoPaver') : t('common.subcompany')}
            </div>
            <p className="text-xs text-gray-500 mt-1">
              {user?.cupula_scope ? `${t('cascade.cupula')}: ${user.cupula_scope}` : t('cascade.noCupulaAssigned')}
            </p>
          </div>

          <div>
            <label className="block text-xs font-semibold text-gray-700 mb-2">
              🏭 {t('cascade.company')}
            </label>
            <select
              value={selectedCompany}
              onChange={handleCompanyChange}
              disabled={!allowEdit || companies.length === 1}
              className="w-full px-3 py-2 text-sm border border-gray-300 rounded focus:ring-2 focus:ring-blue-500 disabled:bg-gray-100"
            >
              <option value="">{t('cascade.selectCompany')}</option>
              {companies.map((c) => (
                <option key={c.id} value={c.id}>
                  [{c.code}] {c.name}
                </option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-xs font-semibold text-gray-700 mb-2">
              🏢 {t('cascade.department')}
            </label>
            <select
              value={selectedDepartment}
              onChange={handleDepartmentChange}
              disabled={!allowEdit || !selectedCompany || isLoading}
              className="w-full px-3 py-2 text-sm border border-gray-300 rounded focus:ring-2 focus:ring-blue-500 disabled:bg-gray-100"
            >
              <option value="">{t('cascade.allDepartments')}</option>
              {departments.map((d) => (
                <option key={d.id} value={d.id}>
                  [{d.code}] {d.name}
                </option>
              ))}
            </select>
            {isLoading && <p className="text-xs text-gray-500 mt-1">{t('common.loading')}</p>}
          </div>

          {user?.box_id && (
            <div>
              <label className="block text-xs font-semibold text-gray-700 mb-2">
                📬 {t('cascade.nexusBox')}
              </label>
              <div className="px-3 py-2 bg-green-50 border border-green-200 rounded text-sm text-gray-700">
                <code className="text-xs font-mono">{user.box_id}</code>
              </div>
              <p className="text-xs text-gray-500 mt-1">
                {t('cascade.box')}: {user.box_code} — {t('cascade.rlsAutomatic')}
              </p>
            </div>
          )}
        </div>
      </div>

      <div className="pt-2 border-t border-gray-200">
        <p className="text-xs text-gray-600">
          ℹ️ {t('cascade.rlsInfo', {
            company: selectedCompany || user?.company_id,
            department: selectedDepartment || user?.department_id,
          })}
        </p>
      </div>
    </div>
  );
};

export default CascadeSelector;
