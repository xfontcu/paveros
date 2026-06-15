import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { dies, components, workOrders, stock, dashboard, masters, dome, auth, users, bulk, search, manufacturingOrders, incidents, oee, traceability, iot, workCells, cncPrograms, phases, documents, rrhhBadges, rrhhOnboarding, rrhhKT, rrhhMachineIluo, rrhhIFC, rrhhGct, rrhhIluoQualifications, rrhhOnboardingTasks, rrhhStaffAssignments, rrhhFatigue, history, diagnostics, machines, mtm, qualityFlags, telemetry, customers, products, knowledge, meetings, externalProjects, rawMaterials, visi, productVersions, commercial, commercialV2, qualityModule, productionModule, docvault, homologation, pgoRankings, costing, logistics, financial, ragPermissions, stripDesigns, gctApi, himApi, kanban, maintenanceKanban, phasePreview, approvalsApi, operatorMachines, spareParts, interCompany, wireEdm } from '../services/api'

// ---- Troqueles ----
export const useDies = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['dies', filters], queryFn: () => dies.list(filters) })

export const useDie = (id: string) =>
  useQuery({ queryKey: ['die', id], queryFn: () => dies.get(id), enabled: !!id })

export const useDieComponents = (id: string) =>
  useQuery({ queryKey: ['die-components', id], queryFn: () => dies.getComponents(id), enabled: !!id })

export const useDieBom = (id: string) =>
  useQuery({ queryKey: ['die-bom', id], queryFn: () => dies.getBom(id), enabled: !!id })

export const useDieWorkOrders = (id: string) =>
  useQuery({ queryKey: ['die-wos', id], queryFn: () => dies.getWorkOrders(id), enabled: !!id })

export const useDieLifecycle = (id: string) =>
  useQuery({ queryKey: ['die-lifecycle', id], queryFn: () => dies.getLifecycle(id), enabled: !!id })

export const useCreateDie = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: dies.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['dies'] }) })
}

export const useUpdateDie = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => dies.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['dies'] }),
  })
}

// ---- Componentes ----
export const useComponents = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['components', filters], queryFn: () => components.list(filters) })

export const useComponent = (id: string) =>
  useQuery({ queryKey: ['component', id], queryFn: () => components.get(id), enabled: !!id })

export const useComponentInstances = (id: string) =>
  useQuery({ queryKey: ['component-instances', id], queryFn: () => components.getInstances(id), enabled: !!id })

export const useInstanceWearHistory = (instanceId: string) =>
  useQuery({ queryKey: ['wear-history', instanceId], queryFn: () => components.instanceWearHistory(instanceId), enabled: !!instanceId })

export const useCreateComponent = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: components.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['components'] }) })
}

export const useUpdateComponent = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => components.update(id, data),
    retry: 3,
    retryDelay: (attemptIndex) => Math.min(1000 * 2 ** attemptIndex, 30000),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['components'] })
      qc.invalidateQueries({ queryKey: ['die-components'] })
    },
  })
}

export const useDeleteComponent = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => components.delete(id),
    retry: 3,
    retryDelay: (attemptIndex) => Math.min(1000 * 2 ** attemptIndex, 30000),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['components'] })
      qc.invalidateQueries({ queryKey: ['die-components'] })
    },
  })
}

// ---- Órdenes de Trabajo ----
export const useWorkOrders = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['work-orders', filters], queryFn: () => workOrders.list(filters) })

export const useWorkOrder = (id: string) =>
  useQuery({ queryKey: ['work-order', id], queryFn: () => workOrders.get(id), enabled: !!id })

export const useCreateWorkOrder = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: workOrders.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['work-orders'] }) })
}

export const useCompleteWorkOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => workOrders.complete(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['work-orders'] })
      qc.invalidateQueries({ queryKey: ['work-order'] })
      qc.invalidateQueries({ queryKey: ['stock-levels'] })
    },
  })
}

export const useAssignWorkOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: { assigned_to: string; scheduled_date?: string } }) =>
      workOrders.assign(id, data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['work-orders'] })
      qc.invalidateQueries({ queryKey: ['work-order'] })
    },
  })
}

export const useStartWorkOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => workOrders.start(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['work-orders'] })
      qc.invalidateQueries({ queryKey: ['work-order'] })
    },
  })
}

export const useHoldWorkOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => workOrders.hold(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['work-orders'] })
      qc.invalidateQueries({ queryKey: ['work-order'] })
    },
  })
}

export const useResumeWorkOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => workOrders.resume(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['work-orders'] })
      qc.invalidateQueries({ queryKey: ['work-order'] })
    },
  })
}

export const useCancelWorkOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, reason }: { id: string; reason: string }) =>
      workOrders.cancel(id, reason),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['work-orders'] })
      qc.invalidateQueries({ queryKey: ['work-order'] })
    },
  })
}

export const useWoComponents = (id: string) =>
  useQuery({ queryKey: ['wo-components', id], queryFn: () => workOrders.listComponents(id), enabled: !!id })

export const useMaintenanceSheet = (woId: string) =>
  useQuery({ queryKey: ['wo-maintenance-sheet', woId], queryFn: () => workOrders.maintenanceSheet(woId), enabled: !!woId })

export const useAvailableReplacements = (woId: string, compDefId: string) =>
  useQuery({
    queryKey: ['wo-replacements', woId, compDefId],
    queryFn: () => workOrders.availableReplacements(woId, compDefId),
    enabled: !!woId && !!compDefId,
  })

export const useAddWoComponentAction = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ woId, data }: { woId: string; data: Record<string, unknown> }) =>
      workOrders.addComponent(woId, data),
    onSuccess: (_d, vars) => {
      qc.invalidateQueries({ queryKey: ['wo-maintenance-sheet', vars.woId] })
      qc.invalidateQueries({ queryKey: ['wo-components', vars.woId] })
    },
  })
}

export const useWoOperations = (woId: string) =>
  useQuery({ queryKey: ['wo-operations', woId], queryFn: () => workOrders.listOperations(woId), enabled: !!woId })

export const useCreateWoOperation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ woId, data }: { woId: string; data: Record<string, unknown> }) =>
      workOrders.createOperation(woId, data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['wo-operations'] }) },
  })
}

export const useUpdateWoOperation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ woId, opId, data }: { woId: string; opId: string; data: Record<string, unknown> }) =>
      workOrders.updateOperation(woId, opId, data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['wo-operations'] }) },
  })
}

export const useDeleteWoOperation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ woId, opId }: { woId: string; opId: string }) =>
      workOrders.deleteOperation(woId, opId),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['wo-operations'] }) },
  })
}

export const useReorderWoOperations = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ woId, operations }: { woId: string; operations: Array<{ operation_id: string; sequence_order: number }> }) =>
      workOrders.reorderOperations(woId, operations),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['wo-operations'] }) },
  })
}

export const useApplyWoTemplate = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ woId, templateId, clearExisting }: { woId: string; templateId: string; clearExisting?: boolean }) =>
      workOrders.applyTemplate(woId, templateId, clearExisting),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['wo-operations'] }) },
  })
}

// ---- Ordenes de Fabricación (Concilio) ----
export const useManufacturingOrders = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['manufacturing-orders', filters], queryFn: () => manufacturingOrders.list(filters) })

export const useManufacturingOrder = (id: string) =>
  useQuery({ queryKey: ['manufacturing-order', id], queryFn: () => manufacturingOrders.get(id), enabled: !!id })

export const useHermesCost = (id: string) =>
  useQuery({ queryKey: ['hermes-cost', id], queryFn: () => manufacturingOrders.hermes(id), enabled: !!id })

export const useTimeSessions = (ofId: string) =>
  useQuery({ queryKey: ['time-sessions', ofId], queryFn: () => manufacturingOrders.listSessions(ofId), enabled: !!ofId })

export const useOFComponents = (ofId: string) =>
  useQuery({ queryKey: ['of-components', ofId], queryFn: () => manufacturingOrders.listComponents(ofId), enabled: !!ofId })

export const useAddOFComponent = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, data }: { ofId: string; data: Record<string, unknown> }) => manufacturingOrders.addComponent(ofId, data),
    onSuccess: (_, { ofId }) => { qc.invalidateQueries({ queryKey: ['of-components', ofId] }); qc.invalidateQueries({ queryKey: ['manufacturing-order', ofId] }) }
  })
}

export const useCompleteOFComponent = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, data }: { ofId: string; lineId: string; data: Record<string, unknown> }) => manufacturingOrders.completeComponent(ofId, lineId, data),
    onSuccess: (_, { ofId }) => { qc.invalidateQueries({ queryKey: ['of-components', ofId] }); qc.invalidateQueries({ queryKey: ['manufacturing-order', ofId] }) }
  })
}

export const useDeleteOFComponent = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId }: { ofId: string; lineId: string }) => manufacturingOrders.deleteComponent(ofId, lineId),
    onSuccess: (_, { ofId }) => qc.invalidateQueries({ queryKey: ['of-components', ofId] })
  })
}

export const useCreateManufacturingOrder = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: manufacturingOrders.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['manufacturing-orders'] }) })
}

export const useActivateOF = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (id: string) => manufacturingOrders.activate(id), onSuccess: () => { qc.invalidateQueries({ queryKey: ['manufacturing-orders'] }); qc.invalidateQueries({ queryKey: ['manufacturing-order'] }) } })
}

export const usePauseOF = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (id: string) => manufacturingOrders.pause(id), onSuccess: () => { qc.invalidateQueries({ queryKey: ['manufacturing-orders'] }); qc.invalidateQueries({ queryKey: ['manufacturing-order'] }) } })
}

export const useCompleteOF = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: ({ id, data }: { id: string; data: { quality_score: number } }) => manufacturingOrders.complete(id, data), onSuccess: () => { qc.invalidateQueries({ queryKey: ['manufacturing-orders'] }); qc.invalidateQueries({ queryKey: ['manufacturing-order'] }) } })
}

export const useCancelOF = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: ({ id, reason }: { id: string; reason: string }) => manufacturingOrders.cancel(id, reason), onSuccess: () => qc.invalidateQueries({ queryKey: ['manufacturing-orders'] }) })
}

export const useStartTimeSession = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: ({ ofId, data }: { ofId: string; data: { session_type: string; notes?: string } }) => manufacturingOrders.startSession(ofId, data), onSuccess: () => qc.invalidateQueries({ queryKey: ['time-sessions'] }) })
}

export const useCloseTimeSession = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: ({ ofId, sessionId }: { ofId: string; sessionId: string }) => manufacturingOrders.closeSession(ofId, sessionId), onSuccess: () => qc.invalidateQueries({ queryKey: ['time-sessions'] }) })
}

// ---- Inspección Dimensional ----
export const useInspectionReport = (ofId: string, lineId: string) =>
  useQuery({ queryKey: ['inspection', ofId, lineId], queryFn: () => manufacturingOrders.getInspection(ofId, lineId), enabled: !!ofId && !!lineId })

export const useCreateInspection = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, data }: { ofId: string; lineId: string; data: Record<string, unknown> }) => manufacturingOrders.createInspection(ofId, lineId, data),
    onSuccess: (_, { ofId, lineId }) => qc.invalidateQueries({ queryKey: ['inspection', ofId, lineId] })
  })
}

export const useAddMeasurements = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, reportId, data }: { ofId: string; lineId: string; reportId: string; data: Record<string, unknown> }) => manufacturingOrders.addMeasurements(ofId, lineId, reportId, data),
    onSuccess: (_, { ofId, lineId }) => qc.invalidateQueries({ queryKey: ['inspection', ofId, lineId] })
  })
}

export const useUpdateMeasurement = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, reportId, measId, data }: { ofId: string; lineId: string; reportId: string; measId: string; data: Record<string, unknown> }) => manufacturingOrders.updateMeasurement(ofId, lineId, reportId, measId, data),
    onSuccess: (_, { ofId, lineId }) => qc.invalidateQueries({ queryKey: ['inspection', ofId, lineId] })
  })
}

// ---- Modelos 3D ----
export const useComponent3dModels = (componentId: string) =>
  useQuery({ queryKey: ['3d-models', componentId], queryFn: () => components.list3dModels(componentId), enabled: !!componentId })

export const useUpload3dModel = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ componentId, formData }: { componentId: string; formData: FormData }) => components.upload3dModel(componentId, formData),
    onSuccess: (_, { componentId }) => qc.invalidateQueries({ queryKey: ['3d-models', componentId] })
  })
}

export const useDelete3dModel = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ componentId, modelId }: { componentId: string; modelId: string }) => components.delete3dModel(componentId, modelId),
    onSuccess: (_, { componentId }) => qc.invalidateQueries({ queryKey: ['3d-models', componentId] })
  })
}

export const useSetPrimary3dModel = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ componentId, modelId }: { componentId: string; modelId: string }) => components.setPrimary3dModel(componentId, modelId),
    onSuccess: (_, { componentId }) => qc.invalidateQueries({ queryKey: ['3d-models', componentId] })
  })
}

// ---- Incidencias ACR ----
export const useIncidents = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['incidents', filters], queryFn: () => incidents.list(filters) })

export const useIncident = (id: string) =>
  useQuery({ queryKey: ['incident', id], queryFn: () => incidents.get(id), enabled: !!id })

export const useIncidentStats = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['incident-stats', params], queryFn: () => incidents.stats(params) })

export const useCreateIncident = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: incidents.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['incidents'] }) })
}

export const useResolveIncident = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => incidents.resolve(id, data), onSuccess: () => { qc.invalidateQueries({ queryKey: ['incidents'] }); qc.invalidateQueries({ queryKey: ['incident'] }) } })
}

export const useCloseIncident = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (id: string) => incidents.close(id), onSuccess: () => { qc.invalidateQueries({ queryKey: ['incidents'] }); qc.invalidateQueries({ queryKey: ['incident'] }); qc.invalidateQueries({ queryKey: ['incident-stats'] }) } })
}

// ---- OEE ----
export const useOeeSnapshots = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['oee-snapshots', filters], queryFn: () => oee.snapshots(filters) })

export const useOeeByPressLine = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['oee-by-press-line', params], queryFn: () => oee.byPressLine(params) })

export const useOeeTrends = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['oee-trends', params], queryFn: () => oee.trends(params) })

// ---- Trazabilidad ----
export const useTraceability = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['traceability', filters], queryFn: () => traceability.list(filters) })

export const useValidateComponent = (instanceId: string) =>
  useQuery({ queryKey: ['validate-component', instanceId], queryFn: () => traceability.validate(instanceId), enabled: !!instanceId })

export const useCreateTrace = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: traceability.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['traceability'] }) })
}

// ---- IoT ----
export const useIoTStatus = () =>
  useQuery({ queryKey: ['iot-status'], queryFn: iot.status, refetchInterval: 10000 })

export const useIoTAnomalies = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['iot-anomalies', params], queryFn: () => iot.anomalies(params) })

export const useHeartbeatGaps = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['heartbeat-gaps', params], queryFn: () => iot.heartbeatGaps(params) })

// ---- Células de Trabajo ----
export const useWorkCells = () =>
  useQuery({ queryKey: ['work-cells'], queryFn: workCells.list })

export const useWorkCell = (id: string) =>
  useQuery({ queryKey: ['work-cell', id], queryFn: () => workCells.get(id), enabled: !!id })

export const useCellSaturation = (id: string) =>
  useQuery({ queryKey: ['cell-saturation', id], queryFn: () => workCells.saturation(id), enabled: !!id })

// ---- CNC Programs ----
export const useCncPrograms = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['cnc-programs', filters], queryFn: () => cncPrograms.list(filters) })

export const useCncProgram = (id: string) =>
  useQuery({ queryKey: ['cnc-program', id], queryFn: () => cncPrograms.get(id), enabled: !!id })

// ---- Stock ----
export const useStockLevels = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['stock-levels', filters], queryFn: () => stock.getLevels(filters) })

export const useStockAlerts = (companyId?: number) =>
  useQuery({ queryKey: ['stock-alerts', companyId], queryFn: () => stock.getAlerts(companyId) })

// ---- Dashboard ----
export const useDashboardSummary = () =>
  useQuery({ queryKey: ['dashboard-summary'], queryFn: dashboard.getSummary })

export const useDieStatusDistribution = () =>
  useQuery({ queryKey: ['die-status-dist'], queryFn: dashboard.getDieStatus })

export const useWoByPriority = () =>
  useQuery({ queryKey: ['wo-priority'], queryFn: dashboard.getWoByPriority })

export const useRecentActivity = () =>
  useQuery({ queryKey: ['recent-activity'], queryFn: dashboard.getRecentActivity })

// ---- Dashboard KPI (Fase 4) ----
export const useMtbfMttr = (months?: number) =>
  useQuery({ queryKey: ['kpi-mtbf-mttr', months], queryFn: () => dashboard.getMtbfMttr(months) })

export const useCostTrends = (months?: number) =>
  useQuery({ queryKey: ['kpi-cost-trends', months], queryFn: () => dashboard.getCostTrends(months) })

export const useComponentWear = (dieId?: string) =>
  useQuery({ queryKey: ['kpi-component-wear', dieId], queryFn: () => dashboard.getComponentWear(dieId) })

export const useWoFlowStats = (months?: number) =>
  useQuery({ queryKey: ['kpi-wo-flow-stats', months], queryFn: () => dashboard.getWoFlowStats(months) })

export const usePredictiveAlerts = () =>
  useQuery({ queryKey: ['kpi-predictive-alerts'], queryFn: dashboard.getPredictiveAlerts })

// ---- Cúpula Cuántica ----
export const useSystemState = () =>
  useQuery({ queryKey: ['system-state'], queryFn: dome.getSystemState })

export const useUpdateSystemState = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: dome.updateSystemState,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['system-state'] }),
  })
}

export const useDomeRoles = () =>
  useQuery({ queryKey: ['dome-roles'], queryFn: dome.getRoles })

export const useMyPermissions = () =>
  useQuery({ queryKey: ['my-permissions'], queryFn: dome.getMyPermissions })

export const usePortalData = () =>
  useQuery({ queryKey: ['portal-data'], queryFn: dome.getPortalData })

export const useAuditLedger = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['audit-ledger', params], queryFn: () => dome.getAuditLedger(params) })

// ---- Simulación ----
export const useSimulations = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['simulations', params], queryFn: () => dome.listSimulations(params) })

export const useSimulation = (id: string) =>
  useQuery({ queryKey: ['simulation', id], queryFn: () => dome.getSimulation(id), enabled: !!id })

export const useCreateSimulation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: dome.createSimulation,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['simulations'] }),
  })
}

export const useCompareSimulation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => dome.compareSimulation(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['simulation'] }),
  })
}

export const useCloseSimulation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => dome.closeSimulation(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['simulations'] })
      qc.invalidateQueries({ queryKey: ['simulation'] })
    },
  })
}

export const useActivateSimulation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => dome.activateSimulation(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['simulations'] })
      qc.invalidateQueries({ queryKey: ['simulation'] })
    },
  })
}

export const useDeactivateSimulation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => dome.deactivateSimulation(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['simulations'] })
      qc.invalidateQueries({ queryKey: ['simulation'] })
    },
  })
}

export const useDeleteSimulation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => dome.deleteSimulation(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['simulations'] }),
  })
}

export const useAskSimulationAI = () =>
  useMutation({
    mutationFn: ({ id, data }: { id: string; data: { question: string; context_type?: string } }) =>
      dome.askSimulationAI(id, data),
  })

export const useUpdateSimulationWO = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ scenarioId, data }: { scenarioId: string; data: Record<string, unknown> }) =>
      dome.updateSimulationWO(scenarioId, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['simulation'] }),
  })
}

export const useUpdateSimulationStock = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ scenarioId, data }: { scenarioId: string; data: Record<string, unknown> }) =>
      dome.updateSimulationStock(scenarioId, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['simulation'] }),
  })
}

export const useSimulationTemplates = () =>
  useQuery({ queryKey: ['simulation-templates'], queryFn: () => dome.getSimulationTemplates() })

export const useCloneSimulation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: { new_name: string; description?: string } }) =>
      dome.cloneSimulation(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['simulations'] }),
  })
}

export const useSimulationImpact = (id: string) =>
  useQuery({ queryKey: ['simulation-impact', id], queryFn: () => dome.getSimulationImpact(id), enabled: !!id })

export const useCapacitySimulation = () =>
  useMutation({
    mutationFn: (data: { period_months?: number; target_oee?: number; new_dies?: number; new_machines?: number; question?: string }) =>
      dome.capacitySimulation(data),
  })

// ---- Auth ----
export const useChangePassword = () =>
  useMutation({
    mutationFn: (data: { current_password: string; new_password: string }) => auth.changePassword(data),
  })

// ---- Usuarios ----
export const useStaffList = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['staff', params], queryFn: () => users.list(params) })

export const useStaff = (id: string) =>
  useQuery({ queryKey: ['staff-detail', id], queryFn: () => users.get(id), enabled: !!id })

export const useCreateStaff = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: users.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['staff'] }) })
}

export const useUpdateStaff = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => users.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['staff'] }),
  })
}

export const useDeactivateStaff = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => users.deactivate(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['staff'] }),
  })
}

export const useActivateStaff = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => users.activate(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['staff'] }),
  })
}

export const useAssignRole = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ staffId, roleId }: { staffId: string; roleId: string }) => users.assignRole(staffId, roleId),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['staff'] }),
  })
}

// ---- Bulk Operations ----
export const useBulkGrind = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: bulk.grind,
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['component-instances'] }); qc.invalidateQueries({ queryKey: ['kpi-component-wear'] }) },
  })
}

export const useBulkStockMovements = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: bulk.stockMovements,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['stock-levels'] }),
  })
}

export const useBulkCloseWorkOrders = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: bulk.closeWorkOrders,
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['work-orders'] }); qc.invalidateQueries({ queryKey: ['stock-levels'] }) },
  })
}

export const useBulkDiscardInstances = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: bulk.discardInstances,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['component-instances'] }),
  })
}

// ---- Busqueda global ----
export const useGlobalSearch = (q: string) =>
  useQuery({ queryKey: ['global-search', q], queryFn: () => search.global(q), enabled: q.length >= 2 })

// ---- Maestros ----
export const useMaterials = () =>
  useQuery({ queryKey: ['materials'], queryFn: masters.getMaterials, staleTime: 300_000 })

export const useCoatings = () =>
  useQuery({ queryKey: ['coatings'], queryFn: masters.getCoatings, staleTime: 300_000 })

export const useSuppliers = () =>
  useQuery({ queryKey: ['suppliers'], queryFn: masters.getSuppliers, staleTime: 300_000 })

export const useLocations = () =>
  useQuery({ queryKey: ['locations'], queryFn: masters.getLocations, staleTime: 300_000 })

export const useProcessTypes = () =>
  useQuery({ queryKey: ['process-types'], queryFn: masters.getProcessTypes, staleTime: 300_000 })

export const usePressLines = () =>
  useQuery({ queryKey: ['press-lines'], queryFn: masters.getPressLines, staleTime: 300_000 })

// ---- Fases de Fabricación ----
export const usePhaseTypes = () =>
  useQuery({ queryKey: ['phase-types'], queryFn: phases.listTypes, staleTime: 300_000 })

export const useCreatePhaseType = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => phases.createType(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['phase-types'] }),
  })
}

export const useUpdatePhaseType = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => phases.updateType(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['phase-types'] }),
  })
}

export const useDeletePhaseType = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => phases.deleteType(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['phase-types'] }),
  })
}

export const useComponentPhaseTemplates = (componentId: string) =>
  useQuery({ queryKey: ['phase-templates', componentId], queryFn: () => phases.listTemplates(componentId), enabled: !!componentId })

export const useAddPhaseTemplate = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ componentId, data }: { componentId: string; data: Record<string, unknown> }) =>
      phases.addTemplate(componentId, data),
    onSuccess: (_d, v) => qc.invalidateQueries({ queryKey: ['phase-templates', v.componentId] }),
  })
}

export const useUpdatePhaseTemplate = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ componentId, templateId, data }: { componentId: string; templateId: string; data: Record<string, unknown> }) =>
      phases.updateTemplate(componentId, templateId, data),
    onSuccess: (_d, v) => qc.invalidateQueries({ queryKey: ['phase-templates', v.componentId] }),
  })
}

export const useDeletePhaseTemplate = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ componentId, templateId }: { componentId: string; templateId: string }) =>
      phases.deleteTemplate(componentId, templateId),
    onSuccess: (_d, v) => qc.invalidateQueries({ queryKey: ['phase-templates', v.componentId] }),
  })
}

export const useReorderPhaseTemplates = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ componentId, items }: { componentId: string; items: { id: string; sequence_order: number }[] }) =>
      phases.reorderTemplates(componentId, items),
    onSuccess: (_d, v) => qc.invalidateQueries({ queryKey: ['phase-templates', v.componentId] }),
  })
}

export const usePhaseAverages = (componentId: string) =>
  useQuery({ queryKey: ['phase-averages', componentId], queryFn: () => phases.getAverages(componentId), enabled: !!componentId })

export const useOFComponentPhases = (ofId: string, lineId: string) =>
  useQuery({
    queryKey: ['of-phases', ofId, lineId],
    queryFn: () => phases.listOFPhases(ofId, lineId),
    enabled: !!ofId && !!lineId,
  })

export const useStartPhase = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, phaseId }: { ofId: string; lineId: string; phaseId: string }) =>
      phases.startPhase(ofId, lineId, phaseId),
    onSuccess: (_d, v) => qc.invalidateQueries({ queryKey: ['of-phases', v.ofId, v.lineId] }),
  })
}

export const useCompletePhase = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, phaseId, data }: { ofId: string; lineId: string; phaseId: string; data: { actual_minutes: number; notes?: string } }) =>
      phases.completePhase(ofId, lineId, phaseId, data),
    onSuccess: (_d, v) => qc.invalidateQueries({ queryKey: ['of-phases', v.ofId, v.lineId] }),
  })
}

export const useSkipPhase = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, phaseId }: { ofId: string; lineId: string; phaseId: string }) =>
      phases.skipPhase(ofId, lineId, phaseId),
    onSuccess: (_d, v) => qc.invalidateQueries({ queryKey: ['of-phases', v.ofId, v.lineId] }),
  })
}

// ---- Gestión Documental ----
export const useDocuments = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['documents', params], queryFn: () => documents.list(params) })

export const useUploadDocument = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (formData: FormData) => documents.upload(formData),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['documents'] }),
  })
}

export const useDeleteDocument = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => documents.delete(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['documents'] }),
  })
}

export const useDocumentVersions = (docId: string) =>
  useQuery({ queryKey: ['doc-versions', docId], queryFn: () => documents.versions(docId), enabled: !!docId })

export const useUploadNewVersion = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ docId, formData }: { docId: string; formData: FormData }) =>
      documents.uploadNewVersion(docId, formData),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['documents'] }),
  })
}

// ── Badges PGO ──
export const useBadgeCatalog = () =>
  useQuery({ queryKey: ['badge-catalog'], queryFn: rrhhBadges.catalog })

export const useStaffBadges = (staffId: string) =>
  useQuery({ queryKey: ['staff-badges', staffId], queryFn: () => rrhhBadges.staffBadges(staffId), enabled: !!staffId })

export const useBadgeRanking = () =>
  useQuery({ queryKey: ['badge-ranking'], queryFn: rrhhBadges.ranking })

export const useAwardBadge = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: rrhhBadges.award,
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['staff-badges'] }); qc.invalidateQueries({ queryKey: ['badge-ranking'] }) },
  })
}

export const useCreateBadge = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: rrhhBadges.createBadge,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['badge-catalog'] }),
  })
}

// ── Onboarding ──
export const useOnboardingList = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['onboarding', params], queryFn: () => rrhhOnboarding.list(params) })

export const useOnboardingKit = (staffId: string) =>
  useQuery({ queryKey: ['onboarding-kit', staffId], queryFn: () => rrhhOnboarding.get(staffId), enabled: !!staffId })

export const useCreateOnboarding = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: rrhhOnboarding.create,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['onboarding'] }),
  })
}

export const useUpdateOnboarding = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => rrhhOnboarding.update(id, data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['onboarding'] }); qc.invalidateQueries({ queryKey: ['onboarding-kit'] }) },
  })
}

export const useDeliverOnboarding = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => rrhhOnboarding.deliver(id),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['onboarding'] }); qc.invalidateQueries({ queryKey: ['onboarding-kit'] }) },
  })
}

// ── Knowledge Transfer ──
export const useKTList = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['knowledge-transfer', params], queryFn: () => rrhhKT.list(params) })

export const useStaffKT = (staffId: string) =>
  useQuery({ queryKey: ['staff-kt', staffId], queryFn: () => rrhhKT.getByStaff(staffId), enabled: !!staffId })

export const useCreateKT = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: rrhhKT.create,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['knowledge-transfer'] }),
  })
}

export const useUpdateKT = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => rrhhKT.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['knowledge-transfer'] }),
  })
}

export const useValidateKT = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => rrhhKT.validate(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['knowledge-transfer'] }),
  })
}

export const useWaiveKT = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, reason }: { id: string; reason: string }) => rrhhKT.waive(id, reason),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['knowledge-transfer'] }),
  })
}

// ── Machine ILUO Requirements ──
export const useMachineIluo = () =>
  useQuery({ queryKey: ['machine-iluo'], queryFn: rrhhMachineIluo.list })

export const useCreateMachineIluo = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: rrhhMachineIluo.create,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['machine-iluo'] }),
  })
}

export const useUpdateMachineIluo = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => rrhhMachineIluo.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['machine-iluo'] }),
  })
}

// ── IFC (Indice Fatiga Cognitiva) ──
export const useIFCList = (days?: number) =>
  useQuery({ queryKey: ['ifc', days], queryFn: () => rrhhIFC.list(days) })

export const useIFCAlerts = () =>
  useQuery({ queryKey: ['ifc-alerts'], queryFn: rrhhIFC.alerts })

export const useStaffIFC = (staffId: string, days?: number) =>
  useQuery({ queryKey: ['staff-ifc', staffId, days], queryFn: () => rrhhIFC.byStaff(staffId, days), enabled: !!staffId })

// ── GCT CET Individual ──
export const useGctCet = () =>
  useQuery({ queryKey: ['gct-cet'], queryFn: rrhhGct.cet })

export const useUpdateFormacion = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ gctId, coste }: { gctId: string; coste: number }) =>
      rrhhGct.updateFormacion(gctId, coste),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['gct-cet'] })
      qc.invalidateQueries({ queryKey: ['rrhh-gct-summary'] })
    },
  })
}

// ── ILUO Qualifications (Mig 27) ──
export const useStaffIluoQualifications = (staffId: string) =>
  useQuery({ queryKey: ['iluo-qualifications', staffId], queryFn: () => rrhhIluoQualifications.list(staffId), enabled: !!staffId })

export const useUpsertIluoQualification = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ staffId, data }: { staffId: string; data: Record<string, unknown> }) =>
      rrhhIluoQualifications.upsert(staffId, data),
    onSuccess: (_, { staffId }) => qc.invalidateQueries({ queryKey: ['iluo-qualifications', staffId] }),
  })
}

export const useDeleteIluoQualification = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ staffId, phaseTypeId }: { staffId: string; phaseTypeId: string }) =>
      rrhhIluoQualifications.delete(staffId, phaseTypeId),
    onSuccess: (_, { staffId }) => qc.invalidateQueries({ queryKey: ['iluo-qualifications', staffId] }),
  })
}

// ── Onboarding Tasks (Mig 27) ──
export const useStaffOnboarding = (staffId: string) =>
  useQuery({ queryKey: ['staff-onboarding', staffId], queryFn: () => rrhhOnboardingTasks.get(staffId), enabled: !!staffId })

export const useCompleteOnboardingTask = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ staffId, taskType, notes }: { staffId: string; taskType: string; notes?: string }) =>
      rrhhOnboardingTasks.complete(staffId, taskType, notes),
    onSuccess: (_, { staffId }) => qc.invalidateQueries({ queryKey: ['staff-onboarding', staffId] }),
  })
}

// ── Staff Assignments (Mig 27) ──
export const useStaffAssignments = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['staff-assignments', params], queryFn: () => rrhhStaffAssignments.list(params) })

export const useCreateStaffAssignment = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => rrhhStaffAssignments.create(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['staff-assignments'] }),
  })
}

export const useEndStaffAssignment = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, endDate }: { id: string; endDate?: string }) =>
      rrhhStaffAssignments.end(id, endDate),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['staff-assignments'] }),
  })
}

// ── Fatigue Realtime (Mig 28) ──
export const useOperatorFatigueRealtime = (staffId: string) =>
  useQuery({ queryKey: ['fatigue-realtime', staffId], queryFn: () => rrhhFatigue.realtime(staffId), enabled: !!staffId })

export const useFatigueRealtimeAll = (riskLevel?: string) =>
  useQuery({ queryKey: ['fatigue-realtime-all', riskLevel], queryFn: () => rrhhFatigue.realtimeAll(riskLevel) })

export const useCreateFatigueRecord = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => rrhhFatigue.create(data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['fatigue-realtime'] })
      qc.invalidateQueries({ queryKey: ['fatigue-realtime-all'] })
      qc.invalidateQueries({ queryKey: ['ifc'] })
    },
  })
}

// ── RCA (Root Cause Analysis) ──
export const useIncidentRCA = (incidentId: string) =>
  useQuery({ queryKey: ['incident-rca', incidentId], queryFn: () => incidents.listRCA(incidentId), enabled: !!incidentId })

export const useCreateRCA = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ incidentId, data }: { incidentId: string; data: Record<string, unknown> }) => incidents.createRCA(incidentId, data),
    onSuccess: (_, { incidentId }) => qc.invalidateQueries({ queryKey: ['incident-rca', incidentId] }),
  })
}

export const useUpdateRCA = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ rcaId, data }: { rcaId: string; data: Record<string, unknown> }) => incidents.updateRCA(rcaId, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['incident-rca'] }),
  })
}

export const useValidateRCA = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (rcaId: string) => incidents.validateRCA(rcaId),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['incident-rca'] }),
  })
}

export const useRCANodes = (rcaId: string) =>
  useQuery({ queryKey: ['rca-nodes', rcaId], queryFn: () => incidents.listRCANodes(rcaId), enabled: !!rcaId })

export const useCreateRCANode = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ rcaId, data }: { rcaId: string; data: Record<string, unknown> }) => incidents.createRCANode(rcaId, data),
    onSuccess: (_, { rcaId }) => qc.invalidateQueries({ queryKey: ['rca-nodes', rcaId] }),
  })
}

export const useUpdateRCANode = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ nodeId, data }: { nodeId: string; data: Record<string, unknown> }) => incidents.updateRCANode(nodeId, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['rca-nodes'] }),
  })
}

// ── History & Time-Travel ──
export const useTimeTravel = (table: string, date: string) =>
  useQuery({ queryKey: ['time-travel', table, date], queryFn: () => history.timeTravel(table, date), enabled: !!table && !!date })

export const useRecordHistory = (table: string, id: string) =>
  useQuery({ queryKey: ['record-history', table, id], queryFn: () => history.changes(table, id), enabled: !!table && !!id })

export const useAssetHierarchy = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['asset-hierarchy', params], queryFn: () => history.assetHierarchy(params) })

export const useComponentAssetHistory = (instanceId: string) =>
  useQuery({ queryKey: ['component-asset-history', instanceId], queryFn: () => history.componentHistory(instanceId), enabled: !!instanceId })

// ── Diagnostics (System Health) ──
export const useSystemHealth = (enabled = false) =>
  useQuery({ queryKey: ['system-health'], queryFn: () => diagnostics.check(), enabled, staleTime: 0 })

export const useAutoFix = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: () => diagnostics.autoFix(),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['system-health'] }),
  })
}

// ── Productos / Ingeniería ──
export const useCustomers = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['customers', filters], queryFn: () => customers.list(filters) })

export const useCustomer = (id: string) =>
  useQuery({ queryKey: ['customer', id], queryFn: () => customers.get(id), enabled: !!id })

export const useCreateCustomer = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (data: Record<string, unknown>) => customers.create(data), onSuccess: () => qc.invalidateQueries({ queryKey: ['customers'] }) })
}

export const useUpdateCustomer = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => customers.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['customers'] }),
  })
}

export const useDeleteCustomer = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (id: string) => customers.delete(id), onSuccess: () => qc.invalidateQueries({ queryKey: ['customers'] }) })
}

export const useProducts = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['products', filters], queryFn: () => products.list(filters) })

export const useProduct = (id: string) =>
  useQuery({ queryKey: ['product', id], queryFn: () => products.get(id), enabled: !!id })

export const useCreateProduct = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (data: Record<string, unknown>) => products.create(data), onSuccess: () => qc.invalidateQueries({ queryKey: ['products'] }) })
}

export const useUpdateProduct = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => products.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['products'] }),
  })
}

export const useDeleteProduct = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (id: string) => products.delete(id), onSuccess: () => qc.invalidateQueries({ queryKey: ['products'] }) })
}

export const useProductVersions = (productId: string) =>
  useQuery({ queryKey: ['product-versions', productId], queryFn: () => products.listVersions(productId), enabled: !!productId })

export const useCreateProductVersion = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ productId, data }: { productId: string; data: Record<string, unknown> }) => products.createVersion(productId, data),
    onSuccess: (_, { productId }) => qc.invalidateQueries({ queryKey: ['product-versions', productId] }),
  })
}

export const useUpdateProductVersion = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ productId, versionId, data }: { productId: string; versionId: string; data: Record<string, unknown> }) => products.updateVersion(productId, versionId, data),
    onSuccess: (_, { productId }) => qc.invalidateQueries({ queryKey: ['product-versions', productId] }),
  })
}

export const useProductRawMaterial = (productId: string, versionId: string) =>
  useQuery({ queryKey: ['product-raw-material', productId, versionId], queryFn: () => products.getRawMaterial(productId, versionId), enabled: !!productId && !!versionId })

export const useSetProductRawMaterial = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ productId, versionId, data }: { productId: string; versionId: string; data: Record<string, unknown> }) => products.setRawMaterial(productId, versionId, data),
    onSuccess: (_, { productId, versionId }) => qc.invalidateQueries({ queryKey: ['product-raw-material', productId, versionId] }),
  })
}

export const useProductPackaging = (productId: string) =>
  useQuery({ queryKey: ['product-packaging', productId], queryFn: () => products.listPackaging(productId), enabled: !!productId })

export const useCreateProductPackaging = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ productId, data }: { productId: string; data: Record<string, unknown> }) => products.createPackaging(productId, data),
    onSuccess: (_, { productId }) => qc.invalidateQueries({ queryKey: ['product-packaging', productId] }),
  })
}

export const useProductDieMap = (productId: string) =>
  useQuery({ queryKey: ['product-die-map', productId], queryFn: () => products.listDieMap(productId), enabled: !!productId })

export const useCreateProductDieMap = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ productId, data }: { productId: string; data: Record<string, unknown> }) => products.createDieMap(productId, data),
    onSuccess: (_, { productId }) => qc.invalidateQueries({ queryKey: ['product-die-map', productId] }),
  })
}

export const useProductTimeline = (productId: string, asOf: string) =>
  useQuery({ queryKey: ['product-timeline', productId, asOf], queryFn: () => products.timeline(productId, asOf), enabled: !!productId && !!asOf })

export const useProductFichaVida = (productId: string) =>
  useQuery({ queryKey: ['product-ficha-vida', productId], queryFn: () => products.fichaVida(productId), enabled: !!productId })

// ── Pre-Production Gate (Migración 29) ──
export const usePreproductionCheck = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (ofId: string) => manufacturingOrders.preproductionCheck(ofId),
    onSuccess: (_, ofId) => { qc.invalidateQueries({ queryKey: ['manufacturing-order', ofId] }) }
  })
}

// ── Tiempos y Costes por Fase (Migración 14) ──
export const useCostBreakdown = (ofId: string) =>
  useQuery({ queryKey: ['cost-breakdown', ofId], queryFn: () => phases.costBreakdown(ofId), enabled: !!ofId })

export const usePhaseTimeLogs = (ofId: string, lineId: string, phaseId: string) =>
  useQuery({
    queryKey: ['phase-time-logs', phaseId],
    queryFn: () => phases.listTimeLogs(ofId, lineId, phaseId),
    enabled: !!phaseId,
  })

export const usePhaseConsumables = (ofId: string, lineId: string, phaseId: string) =>
  useQuery({
    queryKey: ['phase-consumables', phaseId],
    queryFn: () => phases.listConsumables(ofId, lineId, phaseId),
    enabled: !!phaseId,
  })

export const useCheckin = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, phaseId, data }: {
      ofId: string; lineId: string; phaseId: string
      data?: { is_training_session?: boolean }
    }) => phases.checkin(ofId, lineId, phaseId, data),
    onSuccess: (_data, { ofId, phaseId }) => {
      qc.invalidateQueries({ queryKey: ['phase-time-logs', phaseId] })
      qc.invalidateQueries({ queryKey: ['cost-breakdown', ofId] })
    },
  })
}

export const useCheckout = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, phaseId, data }: {
      ofId: string; lineId: string; phaseId: string
      data: { phase_completed: boolean; notes?: string; checkout_reason?: string }
    }) => phases.checkout(ofId, lineId, phaseId, data),
    onSuccess: (_data, { ofId, phaseId }) => {
      qc.invalidateQueries({ queryKey: ['phase-time-logs', phaseId] })
      qc.invalidateQueries({ queryKey: ['cost-breakdown', ofId] })
      qc.invalidateQueries({ queryKey: ['of-components', ofId] })
    },
  })
}

export const useAddConsumable = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, phaseId, data }: {
      ofId: string; lineId: string; phaseId: string
      data: { description: string; quantity: number; unit_cost_eur: number }
    }) => phases.addConsumable(ofId, lineId, phaseId, data),
    onSuccess: (_data, { ofId, phaseId }) => {
      qc.invalidateQueries({ queryKey: ['phase-consumables', phaseId] })
      qc.invalidateQueries({ queryKey: ['cost-breakdown', ofId] })
    },
  })
}

export const useDeleteConsumable = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ ofId, lineId, phaseId, consumableId }: {
      ofId: string; lineId: string; phaseId: string; consumableId: string
    }) => phases.deleteConsumable(ofId, lineId, phaseId, consumableId),
    onSuccess: (_data, { ofId, phaseId }) => {
      qc.invalidateQueries({ queryKey: ['phase-consumables', phaseId] })
      qc.invalidateQueries({ queryKey: ['cost-breakdown', ofId] })
    },
  })
}

// ── Parque de Maquinaria ──
export const useMachines = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['machines', filters], queryFn: () => machines.list(filters) })

export const useMachine = (id: string) =>
  useQuery({ queryKey: ['machine', id], queryFn: () => machines.get(id), enabled: !!id })

export const useCreateMachine = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => machines.create(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['machines'] }),
  })
}

export const useUpdateMachine = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => machines.update(id, data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['machines'] }); qc.invalidateQueries({ queryKey: ['machine'] }) },
  })
}

export const useDeleteMachine = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => machines.delete(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['machines'] }),
  })
}

export const useMachineCategories = () =>
  useQuery({ queryKey: ['machine-categories'], queryFn: machines.categories, staleTime: 300_000 })

export const useMachineCategorySpecs = (category: string) =>
  useQuery({
    queryKey: ['machine-category-specs', category],
    queryFn: () => machines.specFields(category),
    enabled: !!category,
    staleTime: 300_000,
  })

export const useMachineSpecs = (machineId: string) =>
  useQuery({
    queryKey: ['machine-specs', machineId],
    queryFn: () => machines.getSpecs(machineId),
    enabled: !!machineId,
  })

export const useUpdateMachineSpecs = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, specs }: { id: string; specs: { field_name: string; field_value: string }[] }) =>
      machines.updateSpecs(id, specs),
    onSuccess: (_: unknown, { id }: { id: string; specs: { field_name: string; field_value: string }[] }) =>
      qc.invalidateQueries({ queryKey: ['machine-specs', id] }),
  })
}

export const useMachineAlerts = () =>
  useQuery({ queryKey: ['machine-alerts'], queryFn: machines.alerts })

export const useLookupCompanies = () =>
  useQuery({ queryKey: ['lookup-companies'], queryFn: machines.lookupCompanies, staleTime: 300_000 })

export const useLookupDepartments = (companyId?: number) =>
  useQuery({
    queryKey: ['lookup-departments', companyId],
    queryFn: () => machines.lookupDepartments(companyId),
    staleTime: 300_000,
  })

// ---- MTM Standard Times (Migración 23) ----

export const useMTMStandards = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['mtm-standards', filters], queryFn: () => mtm.list(filters) })

export const useMTMCompare = (phaseId: string, complexity?: string) =>
  useQuery({
    queryKey: ['mtm-compare', phaseId, complexity],
    queryFn: () => mtm.compare(phaseId, complexity),
    enabled: !!phaseId,
  })

export const useCreateMTM = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => mtm.create(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['mtm-standards'] }),
  })
}

export const useUpdateMTM = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => mtm.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['mtm-standards'] }),
  })
}

export const useDeleteMTM = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => mtm.delete(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['mtm-standards'] }),
  })
}

// ---- Quality Flags (Migración 23) ----

export const useQualityFlags = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['quality-flags', filters], queryFn: () => qualityFlags.list(filters) })

export const useQualityDashboard = () =>
  useQuery({ queryKey: ['quality-dashboard'], queryFn: qualityFlags.dashboard })

export const useOFQualityFlags = (ofId: string) =>
  useQuery({
    queryKey: ['of-quality-flags', ofId],
    queryFn: () => qualityFlags.byOF(ofId),
    enabled: !!ofId,
  })

export const useAcknowledgeFlag = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (flagId: string) => qualityFlags.acknowledge(flagId),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['quality-flags'] })
      qc.invalidateQueries({ queryKey: ['quality-dashboard'] })
      qc.invalidateQueries({ queryKey: ['of-quality-flags'] })
    },
  })
}

// ---- Telemetría IoT + Machine OEE (Migración 23) ----

export const useTelemetryDashboard = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['telemetry-dashboard', filters], queryFn: () => telemetry.dashboard(filters) })

export const useMachineTelemetry = (machineId: string, params?: { limit?: number; hours?: number }) =>
  useQuery({
    queryKey: ['machine-telemetry', machineId, params],
    queryFn: () => telemetry.machineHeartbeats(machineId, params),
    enabled: !!machineId,
    refetchInterval: 30_000,  // Auto-refresh cada 30s para datos near-realtime
  })

export const useMachineLatest = (machineId: string) =>
  useQuery({
    queryKey: ['machine-latest', machineId],
    queryFn: () => telemetry.machineLatest(machineId),
    enabled: !!machineId,
    refetchInterval: 15_000,
  })

export const useMachineSignals = (machineId: string, params?: { signal_type?: string; hours?: number }) =>
  useQuery({
    queryKey: ['machine-signals', machineId, params],
    queryFn: () => telemetry.machineSignals(machineId, params),
    enabled: !!machineId,
  })

export const useMachineOEE = (machineId: string, params?: { start_date?: string; end_date?: string }) =>
  useQuery({
    queryKey: ['machine-oee', machineId, params],
    queryFn: () => telemetry.machineOEE(machineId, params),
    enabled: !!machineId,
  })

export const useCreateOEE = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ machineId, data }: { machineId: string; data: Record<string, unknown> }) =>
      telemetry.createOEE(machineId, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['machine-oee'] }),
  })
}

// ── Nexus Health ──
export const useNexusHealth = () =>
  useQuery({ queryKey: ['nexus-health'], queryFn: () => telemetry.nexusHealth(), staleTime: 30_000 })

// ---- Base de Conocimiento (Know-How) ----
export const useKnowledgeList = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['knowledge', filters], queryFn: () => knowledge.list(filters) })

export const useKnowledgeEntry = (id: string) =>
  useQuery({ queryKey: ['knowledge-entry', id], queryFn: () => knowledge.get(id), enabled: !!id })

export const useCreateKnowledge = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: knowledge.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['knowledge'] }) })
}

export const useUpdateKnowledge = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => knowledge.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['knowledge'] }),
  })
}

export const useKnowledgeAttachments = (id: string) =>
  useQuery({ queryKey: ['knowledge-attachments', id], queryFn: () => knowledge.listAttachments(id), enabled: !!id })

export const useUploadKnowledgeAttachment = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, formData }: { id: string; formData: FormData }) => knowledge.uploadAttachment(id, formData),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['knowledge-attachments', id] }),
  })
}

export const useKnowledgeRatings = (id: string) =>
  useQuery({ queryKey: ['knowledge-ratings', id], queryFn: () => knowledge.listRatings(id), enabled: !!id })

export const useRateKnowledge = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: { score: number; comment?: string } }) => knowledge.rate(id, data),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['knowledge-ratings', id] }),
  })
}

export const useKnowledgeLinkedObjects = (id: string) =>
  useQuery({ queryKey: ['knowledge-linked', id], queryFn: () => knowledge.listLinkedObjects(id), enabled: !!id })

export const useLinkKnowledgeObject = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: { object_type: string; object_id: string } }) => knowledge.linkObject(id, data),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['knowledge-linked', id] }),
  })
}

// ---- Reuniónes ----
export const useMeetingList = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['meetings', filters], queryFn: () => meetings.list(filters) })

export const useMeeting = (id: string) =>
  useQuery({ queryKey: ['meeting', id], queryFn: () => meetings.get(id), enabled: !!id })

export const useCreateMeeting = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: meetings.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['meetings'] }) })
}

export const useUpdateMeeting = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => meetings.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['meetings'] }),
  })
}

export const useMeetingMinutes = (id: string) =>
  useQuery({ queryKey: ['meeting-minutes', id], queryFn: () => meetings.getMinutes(id), enabled: !!id })

export const useUpdateMeetingMinutes = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: { content: string } }) => meetings.updateMinutes(id, data),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['meeting-minutes', id] }),
  })
}

export const useApproveMeetingMinutes = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => meetings.approveMinutes(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['meeting-minutes'] })
      qc.invalidateQueries({ queryKey: ['meeting'] })
    },
  })
}

export const useMeetingActions = (id: string) =>
  useQuery({ queryKey: ['meeting-actions', id], queryFn: () => meetings.listActions(id), enabled: !!id })

export const useCreateMeetingAction = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => meetings.createAction(id, data),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['meeting-actions', id] }),
  })
}

export const useStartMeetingAction = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ meetingId, actionId }: { meetingId: string; actionId: string }) => meetings.startAction(meetingId, actionId),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['meeting-actions'] }),
  })
}

export const useCompleteMeetingAction = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ meetingId, actionId }: { meetingId: string; actionId: string }) => meetings.completeAction(meetingId, actionId),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['meeting-actions'] }),
  })
}

export const useCancelMeetingAction = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ meetingId, actionId }: { meetingId: string; actionId: string }) => meetings.cancelAction(meetingId, actionId),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['meeting-actions'] }),
  })
}

export const useMeetingDecisions = (id: string) =>
  useQuery({ queryKey: ['meeting-decisions', id], queryFn: () => meetings.listDecisions(id), enabled: !!id })

export const useCreateMeetingDecision = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => meetings.createDecision(id, data),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['meeting-decisions', id] }),
  })
}

export const useMeetingLinkedObjects = (id: string) =>
  useQuery({ queryKey: ['meeting-linked', id], queryFn: () => meetings.listLinkedObjects(id), enabled: !!id })

export const useLinkMeetingObject = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: { object_type: string; object_id: string } }) => meetings.linkObject(id, data),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['meeting-linked', id] }),
  })
}

export const useMyPendingActions = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['my-pending-actions', filters], queryFn: () => meetings.myPendingActions(filters) })

export const useMeetingStaffLookup = () =>
  useQuery({ queryKey: ['meeting-staff-lookup'], queryFn: () => meetings.staffList() })

// Templates
export const useMeetingTemplates = () =>
  useQuery({ queryKey: ['meeting-templates'], queryFn: () => meetings.listTemplates() })

export const useTemplateAgenda = (templateId: string) =>
  useQuery({ queryKey: ['template-agenda', templateId], queryFn: () => meetings.getTemplateAgenda(templateId), enabled: !!templateId })

export const useCreateMeetingTemplate = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => meetings.createTemplate(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['meeting-templates'] }),
  })
}

export const useApplyTemplate = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ meetingId, templateId }: { meetingId: string; templateId: string }) =>
      meetings.applyTemplate(meetingId, templateId),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['meeting-agenda'] })
      qc.invalidateQueries({ queryKey: ['meeting'] })
    },
  })
}

// Agenda
export const useMeetingAgenda = (id: string) =>
  useQuery({ queryKey: ['meeting-agenda', id], queryFn: () => meetings.getAgenda(id), enabled: !!id })

export const useAddAgendaItem = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => meetings.addAgendaItem(id, data),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['meeting-agenda', id] }),
  })
}

// Acuerdos
export const useMeetingAgreements = (id: string) =>
  useQuery({ queryKey: ['meeting-agreements', id], queryFn: () => meetings.getAgreements(id), enabled: !!id })

// IA Generar Acta
export const useTranscribeMeeting = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => meetings.transcribe(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['meeting'] })
    },
  })
}

export const useGenerateActa = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => meetings.generateActa(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['meeting'] })
      qc.invalidateQueries({ queryKey: ['meeting-minutes'] })
      qc.invalidateQueries({ queryKey: ['meeting-agreements'] })
    },
  })
}

// ---- Proyectos Externos ----
export const useExternalProjects = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['external-projects', filters], queryFn: () => externalProjects.list(filters) })

export const useExternalProject = (id: string) =>
  useQuery({ queryKey: ['external-project', id], queryFn: () => externalProjects.get(id), enabled: !!id })

export const useCreateExternalProject = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => externalProjects.create(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['external-projects'] }),
  })
}

export const useExternalProjectMilestones = (id: string) =>
  useQuery({ queryKey: ['ext-project-milestones', id], queryFn: () => externalProjects.listMilestones(id), enabled: !!id })

export const useCompleteMilestone = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ projectId, milestoneId }: { projectId: string; milestoneId: string }) =>
      externalProjects.completeMilestone(projectId, milestoneId),
    onSuccess: (_, { projectId }) => qc.invalidateQueries({ queryKey: ['ext-project-milestones', projectId] }),
  })
}

export const useDelayMilestone = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ projectId, milestoneId, newDueDate, reason }: { projectId: string; milestoneId: string; newDueDate: string; reason: string }) =>
      externalProjects.delayMilestone(projectId, milestoneId, { new_due_date: newDueDate, reason }),
    onSuccess: (_, { projectId }) => qc.invalidateQueries({ queryKey: ['ext-project-milestones', projectId] }),
  })
}

export const useMilestoneDelayReasons = () =>
  useQuery({ queryKey: ['milestone-delay-reasons'], queryFn: () => masters.getMilestoneDelayReasons() })

export const useExternalProjectDocuments = (id: string) =>
  useQuery({ queryKey: ['ext-project-docs', id], queryFn: () => externalProjects.listDocuments(id), enabled: !!id })

export const useExternalProjectCosts = (id: string) =>
  useQuery({ queryKey: ['ext-project-costs', id], queryFn: () => externalProjects.listCosts(id), enabled: !!id })

// ---- Materia Prima ----
export const useRawMaterials = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['raw-materials', filters], queryFn: () => rawMaterials.list(filters) })

export const useRawMaterial = (id: string) =>
  useQuery({ queryKey: ['raw-material', id], queryFn: () => rawMaterials.get(id), enabled: !!id })

export const useRawMaterialInspection = (id: string) =>
  useQuery({ queryKey: ['raw-material-inspection', id], queryFn: () => rawMaterials.getInspection(id), enabled: !!id })

export const useRawMaterialTraceability = (id: string) =>
  useQuery({ queryKey: ['raw-material-trace', id], queryFn: () => rawMaterials.traceability(id), enabled: !!id })

export const useApproveRawMaterial = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => rawMaterials.approve(id, data),
    onSuccess: (_, { id }) => {
      qc.invalidateQueries({ queryKey: ['raw-material', id] })
      qc.invalidateQueries({ queryKey: ['raw-material-inspection', id] })
      qc.invalidateQueries({ queryKey: ['raw-materials'] })
    },
  })
}

export const useRejectRawMaterial = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => rawMaterials.reject(id, data),
    onSuccess: (_, { id }) => {
      qc.invalidateQueries({ queryKey: ['raw-material', id] })
      qc.invalidateQueries({ queryKey: ['raw-material-inspection', id] })
      qc.invalidateQueries({ queryKey: ['raw-materials'] })
    },
  })
}

export const useConditionalRawMaterial = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => rawMaterials.conditional(id, data),
    onSuccess: (_, { id }) => {
      qc.invalidateQueries({ queryKey: ['raw-material', id] })
      qc.invalidateQueries({ queryKey: ['raw-material-inspection', id] })
      qc.invalidateQueries({ queryKey: ['raw-materials'] })
    },
  })
}

// ---- VISI ----
export const useVisiSyncs = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['visi-syncs', params], queryFn: () => visi.syncs(params) })

export const useVisiTemplates = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['visi-templates', params], queryFn: () => visi.templates(params) })

export const useVisiExecutions = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['visi-executions', params], queryFn: () => visi.executions(params) })

// ---- Machining Estimate (Migration 020) ----
export const useMachiningEstimates = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['machining-estimates', params], queryFn: () => visi.machiningEstimates(params) })

export const useMachiningEstimate = (dieId: string) =>
  useQuery({ queryKey: ['machining-estimate', dieId], queryFn: () => visi.machiningEstimate(dieId), enabled: !!dieId })

export const useRateFactors = () =>
  useQuery({ queryKey: ['rate-factors'], queryFn: () => visi.rateFactors() })

// ---- VISI Color Standards (Migration 023) ----
export const useVisiColorStandards = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['visi-color-standards', params], queryFn: () => visi.colorStandards(params) })

export const useVisiMachiningByColor = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['visi-machining-by-color', params], queryFn: () => visi.machiningByColor(params) })

// ---- Product Versions (via productVersions service) ----
export const useProductVersion = (productId: string, versionId: string) =>
  useQuery({ queryKey: ['product-version', productId, versionId], queryFn: () => productVersions.get(productId, versionId), enabled: !!productId && !!versionId })

export const useActivateProductVersion = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ productId, versionId }: { productId: string; versionId: string }) =>
      productVersions.activate(productId, versionId),
    onSuccess: (_, { productId }) => qc.invalidateQueries({ queryKey: ['product-versions', productId] }),
  })
}

// ---- Comercial (Ofertas, Pedidos, DNA Match) ----
export const useQuotations = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['quotations', filters], queryFn: () => commercial.listQuotations(filters) })

export const useQuotation = (id: string) =>
  useQuery({ queryKey: ['quotation', id], queryFn: () => commercial.getQuotation(id), enabled: !!id })

export const useQuotationLines = (quotationId: string) =>
  useQuery({ queryKey: ['quotation-lines', quotationId], queryFn: () => commercial.listLines(quotationId), enabled: !!quotationId })

export const useQuotationActivity = (quotationId: string) =>
  useQuery({ queryKey: ['quotation-activity', quotationId], queryFn: () => commercial.listActivity('quotation', quotationId), enabled: !!quotationId })

export const usePipeline = () =>
  useQuery({ queryKey: ['pipeline'], queryFn: () => commercial.pipeline() })

export const useCreateQuotation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => commercial.createQuotation(data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['quotations'] }); qc.invalidateQueries({ queryKey: ['pipeline'] }) },
  })
}

export const useUpdateQuotation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => commercial.updateQuotation(id, data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['quotations'] }); qc.invalidateQueries({ queryKey: ['pipeline'] }) },
  })
}

export const useSendQuotation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => commercial.sendQuotation(id),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['quotations'] }); qc.invalidateQueries({ queryKey: ['quotation'] }); qc.invalidateQueries({ queryKey: ['pipeline'] }) },
  })
}

export const useWinQuotation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => commercial.winQuotation(id),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['quotations'] }); qc.invalidateQueries({ queryKey: ['quotation'] }); qc.invalidateQueries({ queryKey: ['pipeline'] }); qc.invalidateQueries({ queryKey: ['orders'] }) },
  })
}

export const useLoseQuotation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ quotationId, ...data }: { quotationId: string; reason: string; competitor_name?: string; competitor_price_eur?: number }) =>
      commercial.loseQuotation(quotationId, data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['quotations'] }); qc.invalidateQueries({ queryKey: ['quotation'] }); qc.invalidateQueries({ queryKey: ['pipeline'] }) },
  })
}

export const useCreateQuotationLine = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ quotationId, data }: { quotationId: string; data: Record<string, unknown> }) => commercial.createLine(quotationId, data),
    onSuccess: (_, { quotationId }) => { qc.invalidateQueries({ queryKey: ['quotation-lines', quotationId] }); qc.invalidateQueries({ queryKey: ['quotation', quotationId] }) },
  })
}

export const useUpdateQuotationLine = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ lineId, data }: { lineId: string; data: Record<string, unknown> }) => commercial.updateLine(lineId, data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['quotation-lines'] }); qc.invalidateQueries({ queryKey: ['quotation'] }) },
  })
}

export const useDnaMatch = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ quotationId, data }: { quotationId: string; data: Record<string, unknown> }) => commercial.dnaMatch(quotationId, data),
    onSuccess: (_, { quotationId }) => qc.invalidateQueries({ queryKey: ['quotation', quotationId] }),
  })
}

export const useOrders = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['orders', filters], queryFn: () => commercial.listOrders(filters) })

export const useOrder = (id: string) =>
  useQuery({ queryKey: ['order', id], queryFn: () => commercial.getOrder(id), enabled: !!id })

export const useOrderActivity = (orderId: string) =>
  useQuery({ queryKey: ['order-activity', orderId], queryFn: () => commercial.listActivity('order', orderId), enabled: !!orderId })

export const useCreateOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => commercial.createOrder(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['orders'] }),
  })
}

export const useUpdateOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => commercial.updateOrder(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['orders'] }),
  })
}

export const useCustomerContacts = (customerId: string) =>
  useQuery({ queryKey: ['customer-contacts', customerId], queryFn: () => commercial.listContacts(customerId), enabled: !!customerId })

export const useCreateContact = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ customerId, data }: { customerId: string; data: Record<string, unknown> }) => commercial.createContact(customerId, data),
    onSuccess: (_, { customerId }) => qc.invalidateQueries({ queryKey: ['customer-contacts', customerId] }),
  })
}

export const useCreateActivity = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => commercial.createActivity(data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['quotation-activity'] }); qc.invalidateQueries({ queryKey: ['order-activity'] }) },
  })
}

// ---- Masters (lookup helpers) ----
export const useMasterSuppliers = () =>
  useQuery({ queryKey: ['master-suppliers'], queryFn: () => masters.getSuppliers() })

// ---- Modulo Calidad ----
export const useAmfes = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['amfes', filters], queryFn: () => qualityModule.listAmfe(filters) })

export const useAmfe = (id: string) =>
  useQuery({ queryKey: ['amfe', id], queryFn: () => qualityModule.getAmfe(id), enabled: !!id })

export const useCreateAmfe = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => qualityModule.createAmfe(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['amfes'] }),
  })
}

export const useCreateAmfeLine = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ amfeId, data }: { amfeId: string; data: Record<string, unknown> }) =>
      qualityModule.createAmfeLine(amfeId, data),
    onSuccess: (_, { amfeId }) => qc.invalidateQueries({ queryKey: ['amfe', amfeId] }),
  })
}

export const useControlPlans = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['control-plans', filters], queryFn: () => qualityModule.listControlPlans(filters) })

export const useCreateControlPlan = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => qualityModule.createControlPlan(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['control-plans'] }),
  })
}

export const useNcrs = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['ncrs', filters], queryFn: () => qualityModule.listNcr(filters) })

export const useNcr = (id: string) =>
  useQuery({ queryKey: ['ncr', id], queryFn: () => qualityModule.getNcr(id), enabled: !!id })

export const useCreateNcr = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => qualityModule.createNcr(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['ncrs'] }),
  })
}

export const useUpdateNcr = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => qualityModule.updateNcr(id, data),
    onSuccess: (_, { id }) => { qc.invalidateQueries({ queryKey: ['ncr', id] }); qc.invalidateQueries({ queryKey: ['ncrs'] }) },
  })
}

export const useCloseNcr = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => qualityModule.closeNcr(id),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['ncrs'] }); qc.invalidateQueries({ queryKey: ['ncr'] }) },
  })
}

export const useSpcMeasurements = (dieId: string, params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['spc', dieId, params], queryFn: () => qualityModule.getSpc(dieId, params), enabled: !!dieId })

export const useQualityCertificates = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['quality-certificates', filters], queryFn: () => qualityModule.listCertificates(filters) })

// ---- Módulo Producción ----
export const useProductionOrders = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['production-orders', filters], queryFn: () => productionModule.listOrders(filters) })

export const useProductionOrder = (id: string) =>
  useQuery({ queryKey: ['production-order', id], queryFn: () => productionModule.getOrder(id), enabled: !!id })

export const useCreateProductionOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => productionModule.createOrder(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['production-orders'] }),
  })
}

export const useStartProductionOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => productionModule.startOrder(id),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['production-orders'] }); qc.invalidateQueries({ queryKey: ['production-order'] }) },
  })
}

export const useCompleteProductionOrder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => productionModule.completeOrder(id),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['production-orders'] }); qc.invalidateQueries({ queryKey: ['production-order'] }) },
  })
}

export const useProductionWorkcenters = () =>
  useQuery({ queryKey: ['production-workcenters'], queryFn: () => productionModule.listWorkcenters() })

export const useProductionTimeEntries = () =>
  useQuery({ queryKey: ['production-time-entries'], queryFn: () => productionModule.listTimeEntries() })

export const useProductionActiveEntry = () =>
  useQuery({ queryKey: ['production-active-entry'], queryFn: () => productionModule.getActiveEntry(), refetchInterval: 30000 })

export const useCreateTimeEntry = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => productionModule.createTimeEntry(data),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['production-time-entries'] }); qc.invalidateQueries({ queryKey: ['production-active-entry'] }) },
  })
}

export const useProductionShifts = () =>
  useQuery({ queryKey: ['production-shifts'], queryFn: () => productionModule.listShifts() })

export const useProductionDashboard = () =>
  useQuery({ queryKey: ['production-dashboard'], queryFn: () => productionModule.getDashboard() })

// ---- DocVault (Gestor Documental) ----
export const useDocVaultRepositories = () =>
  useQuery({ queryKey: ['docvault-repos'], queryFn: () => docvault.listRepositories() })

export const useDocVaultDocuments = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['docvault-docs', filters], queryFn: () => docvault.listDocuments(filters) })

export const useDocVaultDocument = (id: string) =>
  useQuery({ queryKey: ['docvault-doc', id], queryFn: () => docvault.getDocument(id), enabled: !!id })

export const useDocVaultUpload = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (formData: FormData) => docvault.uploadDocument(formData),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['docvault-docs'] }); qc.invalidateQueries({ queryKey: ['docvault-repos'] }) },
  })
}

export const useDocVaultUpdate = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => docvault.updateDocument(id, data),
    onSuccess: (_, { id }) => { qc.invalidateQueries({ queryKey: ['docvault-doc', id] }); qc.invalidateQueries({ queryKey: ['docvault-docs'] }) },
  })
}

export const useDocVaultNewVersion = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, formData }: { id: string; formData: FormData }) => docvault.uploadNewVersion(id, formData),
    onSuccess: (_, { id }) => { qc.invalidateQueries({ queryKey: ['docvault-doc', id] }); qc.invalidateQueries({ queryKey: ['docvault-docs'] }) },
  })
}

export const useDocVaultApprove = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => docvault.approve(id),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['docvault-doc'] }); qc.invalidateQueries({ queryKey: ['docvault-docs'] }) },
  })
}

export const useDocVaultArchive = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => docvault.archive(id),
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['docvault-doc'] }); qc.invalidateQueries({ queryKey: ['docvault-docs'] }) },
  })
}

export const useDocVaultVersions = (id: string) =>
  useQuery({ queryKey: ['docvault-versions', id], queryFn: () => docvault.listVersions(id), enabled: !!id })

export const useDocVaultLinks = (id: string) =>
  useQuery({ queryKey: ['docvault-links', id], queryFn: () => docvault.listLinks(id), enabled: !!id })

export const useDocVaultAddLink = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: { entity_type: string; entity_id: string; link_type?: string } }) =>
      docvault.addLink(id, data),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['docvault-links', id] }),
  })
}

export const useDocVaultTags = (id: string) =>
  useQuery({ queryKey: ['docvault-tags', id], queryFn: () => docvault.listTags(id), enabled: !!id })

export const useDocVaultAddTag = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, tag }: { id: string; tag: string }) => docvault.addTag(id, tag),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['docvault-tags', id] }),
  })
}

export const useDocVaultRemoveTag = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, tagId }: { id: string; tagId: string }) => docvault.removeTag(id, tagId),
    onSuccess: (_, { id }) => qc.invalidateQueries({ queryKey: ['docvault-tags', id] }),
  })
}

export const useDocVaultWorkflow = (id: string) =>
  useQuery({ queryKey: ['docvault-workflow', id], queryFn: () => docvault.getWorkflow(id), enabled: !!id })

export const useDocVaultDefineWorkflow = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: { steps: Array<{ approver_id: string; role_required?: string }> } }) =>
      docvault.defineWorkflow(id, data),
    onSuccess: (_, { id }) => { qc.invalidateQueries({ queryKey: ['docvault-workflow', id] }); qc.invalidateQueries({ queryKey: ['docvault-doc', id] }) },
  })
}

export const useDocVaultSearch = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['docvault-search', params], queryFn: () => docvault.search(params), enabled: !!params })

// ══════════════════════════════════════════════════════════════════════════════
// HOMOLOGATION CHECKLISTS
// ══════════════════════════════════════════════════════════════════════════════

export const useHomologationChecklists = (dieId?: string) =>
  useQuery({ queryKey: ['homologation-checklists', dieId], queryFn: () => homologation.list(dieId) })

export const useHomologationChecklist = (id: string) =>
  useQuery({ queryKey: ['homologation-checklist', id], queryFn: () => homologation.get(id), enabled: !!id })

export const useCreateHomologationChecklist = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: homologation.create,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['homologation-checklists'] }),
  })
}

export const useUpdateHomologationItem = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ itemId, data }: { itemId: string; data: { result: string; notes?: string; evidence_file_path?: string } }) =>
      homologation.updateItem(itemId, data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['homologation-checklist'] })
      qc.invalidateQueries({ queryKey: ['homologation-checklists'] })
    },
  })
}

export const useApproveHomologationChecklist = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ checklistId, overall_result }: { checklistId: string; overall_result: string }) =>
      homologation.approve(checklistId, overall_result),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['homologation-checklist'] })
      qc.invalidateQueries({ queryKey: ['homologation-checklists'] })
    },
  })
}

// ══════════════════════════════════════════════════════════════════════════════
// PGO RANKINGS
// ══════════════════════════════════════════════════════════════════════════════

export const usePgoRankings = () =>
  useQuery({ queryKey: ['pgo-rankings'], queryFn: pgoRankings.get })

// ---- Motor Hermes / Costing ----
export const useCostingHourlyRate = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['costing-hourly-rate', params], queryFn: () => costing.hourlyRate(params) })

export const useCostingCostCenters = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['costing-cost-centers', params], queryFn: () => costing.costCenters(params) })

export const useCreateCostCenter = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: costing.createCostCenter, onSuccess: () => qc.invalidateQueries({ queryKey: ['costing-cost-centers'] }) })
}

export const useCostingExpenses = (year: number, params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['costing-expenses', year, params], queryFn: () => costing.expenses(year, params) })

export const useCreateExpense = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: costing.createExpense, onSuccess: () => qc.invalidateQueries({ queryKey: ['costing-expenses'] }) })
}

export const useCostingSalaries = (year: number, params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['costing-salaries', year, params], queryFn: () => costing.salaries(year, params) })

export const useCreateSalary = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: costing.createSalary, onSuccess: () => qc.invalidateQueries({ queryKey: ['costing-salaries'] }) })
}

export const useDieCost = (dieId: string) =>
  useQuery({ queryKey: ['die-cost', dieId], queryFn: () => costing.dieCost(dieId), enabled: !!dieId })

export const useCostingProfitability = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['costing-profitability', params], queryFn: () => costing.profitability(params) })

export const useCostingDashboard = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['costing-dashboard', params], queryFn: () => costing.dashboard(params) })

// ---- Logística ----
export const useShipments = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['shipments', params], queryFn: () => logistics.shipments(params) })

export const useCreateShipment = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: logistics.createShipment, onSuccess: () => qc.invalidateQueries({ queryKey: ['shipments'] }) })
}

export const useShipment = (id: string) =>
  useQuery({ queryKey: ['shipment', id], queryFn: () => logistics.shipment(id), enabled: !!id })

export const useDispatchShipment = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: ({ id, params }: { id: string; params?: Record<string, unknown> }) => logistics.dispatchShipment(id, params), onSuccess: () => qc.invalidateQueries({ queryKey: ['shipments'] }) })
}

export const useDeliverShipment = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: ({ id, params }: { id: string; params?: Record<string, unknown> }) => logistics.deliverShipment(id, params), onSuccess: () => qc.invalidateQueries({ queryKey: ['shipments'] }) })
}

export const useDeliveryNotes = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['delivery-notes', params], queryFn: () => logistics.deliveryNotes(params) })

export const useCreateDeliveryNote = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: logistics.createDeliveryNote, onSuccess: () => qc.invalidateQueries({ queryKey: ['delivery-notes'] }) })
}

export const useReturns = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['returns', params], queryFn: () => logistics.returns(params) })

export const useCreateReturn = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: logistics.createReturn, onSuccess: () => qc.invalidateQueries({ queryKey: ['returns'] }) })
}

// ---- Financiero ----
export const useInvoices = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['invoices', params], queryFn: () => financial.invoices(params) })

export const useCreateInvoice = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: financial.createInvoice, onSuccess: () => qc.invalidateQueries({ queryKey: ['invoices'] }) })
}

export const useInvoice = (id: string) =>
  useQuery({ queryKey: ['invoice', id], queryFn: () => financial.invoice(id), enabled: !!id })

export const useSendInvoice = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (id: string) => financial.sendInvoice(id), onSuccess: () => qc.invalidateQueries({ queryKey: ['invoices'] }) })
}

export const usePayInvoice = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => financial.payInvoice(id, data), onSuccess: () => qc.invalidateQueries({ queryKey: ['invoices'] }) })
}

export const usePayments = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['payments', params], queryFn: () => financial.payments(params) })

export const useAccountsReceivable = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['accounts-receivable', params], queryFn: () => financial.accountsReceivable(params) })

export const useRevenueByCustomer = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['revenue-by-customer', params], queryFn: () => financial.revenueByCustomer(params) })

export const useFinancialDashboard = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['financial-dashboard', params], queryFn: () => financial.dashboard(params) })

// ---- Permisos RAG ----
export const useRagTopics = () =>
  useQuery({ queryKey: ['rag-topics'], queryFn: () => ragPermissions.topics() })

export const useMyRagPermissions = () =>
  useQuery({ queryKey: ['rag-permissions-my'], queryFn: () => ragPermissions.myPermissions() })

export const useUserRagPermissions = (staffId: string) =>
  useQuery({ queryKey: ['rag-permissions', staffId], queryFn: () => ragPermissions.userPermissions(staffId), enabled: !!staffId })

export const useGrantRagPermission = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ragPermissions.grant,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['rag-permissions'] }),
  })
}

export const useRevokeRagPermission = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ragPermissions.revoke,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['rag-permissions'] }),
  })
}

export const useRagStaffLookup = () =>
  useQuery({ queryKey: ['rag-staff-lookup'], queryFn: () => ragPermissions.staffLookup() })

// ---- Diseño de Banda ----
export const useStripDesigns = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['strip-designs', filters], queryFn: () => stripDesigns.list(filters) })

export const useStripDesign = (id: string) =>
  useQuery({ queryKey: ['strip-design', id], queryFn: () => stripDesigns.get(id), enabled: !!id })

export const useCreateStripDesign = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => stripDesigns.create(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['strip-designs'] }),
  })
}

export const useUpdateStripDesign = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => stripDesigns.update(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['strip-designs'] }),
  })
}

export const useApproveStripDesign = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => stripDesigns.approve(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['strip-designs'] }),
  })
}

export const useSetStripDesignQuality = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => stripDesigns.setQuality(id, data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['strip-designs'] }),
  })
}

export const useStripDesignsSimilar = (params?: Record<string, unknown>) =>
  useQuery({
    queryKey: ['strip-designs-similar', params],
    queryFn: () => stripDesigns.searchSimilar(params),
    enabled: !!params?.material_grade,
  })

// ---- Strip Analyzer (M-084) ----
export const useStampingMaterials = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['stamping-materials', params], queryFn: () => stripDesigns.stampingMaterials(params) })

export const useStripAnalysis = (id: string) =>
  useQuery({ queryKey: ['strip-analysis', id], queryFn: () => stripDesigns.getAnalysis(id), enabled: !!id })

export const useAnalyzeStrip = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ file, materialCode, thicknessMm, stripDesignId }: {
      file: File; materialCode?: string; thicknessMm?: number; stripDesignId?: string
    }) => stripDesigns.analyzeStrip(file, materialCode, thicknessMm, stripDesignId),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['strip-designs'] })
      qc.invalidateQueries({ queryKey: ['strip-analysis'] })
    },
  })
}

// ---- GCT Precio Hora ----
export const useGctSummary = (year: number) =>
  useQuery({ queryKey: ['gct-summary', year], queryFn: () => gctApi.summary({ fiscal_year: year }) })

export const useGctDepartment = (deptId: string, year: number) =>
  useQuery({ queryKey: ['gct-department', deptId, year], queryFn: () => gctApi.department(deptId, year), enabled: !!deptId })

export const useGctCompany = (companyId: number, year: number) =>
  useQuery({ queryKey: ['gct-company', companyId, year], queryFn: () => gctApi.company(companyId, year), enabled: !!companyId })

export const useGctGroup = (year: number) =>
  useQuery({ queryKey: ['gct-group', year], queryFn: () => gctApi.group(year) })

export const useGctConfig = (deptId: string, year: number) =>
  useQuery({ queryKey: ['gct-config', deptId, year], queryFn: () => gctApi.getConfig(deptId, year), enabled: !!deptId })

export const useGctStaffCosts = (deptId: string, year: number) =>
  useQuery({ queryKey: ['gct-staff', deptId, year], queryFn: () => gctApi.staffCosts(deptId, year), enabled: !!deptId })

export const useGctAssets = (deptId: string) =>
  useQuery({ queryKey: ['gct-assets', deptId], queryFn: () => gctApi.assets(deptId), enabled: !!deptId })

export const useGctExpenses = (companyId: number, year: number) =>
  useQuery({ queryKey: ['gct-expenses', companyId, year], queryFn: () => gctApi.expenses(companyId, year), enabled: !!companyId })

export const useGctCompare = (year: number) =>
  useQuery({ queryKey: ['gct-compare', year], queryFn: () => gctApi.compare({ fiscal_year: year }) })

// ---- HIM Intervenciónes Matriceria ----
export const useHimList = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['him-list', params], queryFn: () => himApi.list(params) })

export const useHimDetail = (id: string) =>
  useQuery({ queryKey: ['him-detail', id], queryFn: () => himApi.detail(id), enabled: !!id && id !== 'new' })

export const useHimDropdowns = () =>
  useQuery({ queryKey: ['him-dropdowns'], queryFn: () => himApi.dropdowns(), staleTime: 5 * 60 * 1000 })

export const useHimDieHistory = (dieId: string) =>
  useQuery({ queryKey: ['him-die-history', dieId], queryFn: () => himApi.dieHistory(dieId), enabled: !!dieId })

export const useCreateHim = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (data: Record<string, unknown>) => himApi.create(data), onSuccess: () => qc.invalidateQueries({ queryKey: ['him-list'] }) })
}

export const useUpdateHim = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => himApi.update(id, data),
    onSuccess: (_d, vars) => { qc.invalidateQueries({ queryKey: ['him-list'] }); qc.invalidateQueries({ queryKey: ['him-detail', vars.id] }) },
  })
}

export const useAddHimTask = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => himApi.addTask(id, data),
    onSuccess: (_d, vars) => qc.invalidateQueries({ queryKey: ['him-detail', vars.id] }),
  })
}

export const useApproveHim = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => himApi.approve(id, data),
    onSuccess: (_d, vars) => { qc.invalidateQueries({ queryKey: ['him-detail', vars.id] }); qc.invalidateQueries({ queryKey: ['him-list'] }) },
  })
}

export const useVerifyHim = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => himApi.verify(id, data),
    onSuccess: (_d, vars) => { qc.invalidateQueries({ queryKey: ['him-detail', vars.id] }); qc.invalidateQueries({ queryKey: ['him-list'] }) },
  })
}

// ---- Kanban ----
export const useKanbanByMachine = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['kanban-by-machine', params], queryFn: () => kanban.byMachine(params) })

export const useKanbanByOperator = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['kanban-by-operator', params], queryFn: () => kanban.byOperator(params) })

export const useKanbanReorder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => kanban.reorder(data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['kanban-by-machine'] })
      qc.invalidateQueries({ queryKey: ['kanban-by-operator'] })
    },
  })
}

export const useKanbanWorkloadSummary = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['kanban-workload', params], queryFn: () => kanban.workloadSummary(params) })

// ---- Phase Preview ----
export const usePhasePreview = (dieId: string, componentDefId: string) =>
  useQuery({
    queryKey: ['phase-preview', dieId, componentDefId],
    queryFn: () => phasePreview.get({ die_id: dieId, component_def_id: componentDefId }),
    enabled: !!dieId && !!componentDefId,
  })

// ---- Maintenance Kanban ----
export const useMaintenanceKanbanBoard = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['maint-kanban-board', params], queryFn: () => maintenanceKanban.board(params) })

export const useMaintenanceKanbanSchedules = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['maint-kanban-schedules', params], queryFn: () => maintenanceKanban.schedules(params) })

export const useMaintenanceKanbanAlerts = () =>
  useQuery({ queryKey: ['maint-kanban-alerts'], queryFn: () => maintenanceKanban.alerts() })

export const useMaintenanceKanbanTechWorkload = () =>
  useQuery({ queryKey: ['maint-kanban-workload'], queryFn: () => maintenanceKanban.technicianWorkload() })

export const useMaintenanceKanbanStandards = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['maint-kanban-standards', params], queryFn: () => maintenanceKanban.taskStandards(params) })

export const useMaintenanceKanbanCreateFromSchedule = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (scheduleId: string) => maintenanceKanban.createFromSchedule(scheduleId),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['maint-kanban-board'] })
      qc.invalidateQueries({ queryKey: ['maint-kanban-schedules'] })
      qc.invalidateQueries({ queryKey: ['maint-kanban-alerts'] })
    },
  })
}

export const useMaintenanceKanbanReorder = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => maintenanceKanban.reorder(data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['maint-kanban-board'] })
      qc.invalidateQueries({ queryKey: ['maint-kanban-workload'] })
    },
  })
}

// ---- Approval Engine ----
export const useApprovalsPending = (params?: Record<string, string>) =>
  useQuery({ queryKey: ['approvals-pending', params], queryFn: () => approvalsApi.pending(params) })

export const useApprovalsDashboard = () =>
  useQuery({ queryKey: ['approvals-dashboard'], queryFn: () => approvalsApi.dashboard() })

export const useApprovalDetail = (id: string) =>
  useQuery({ queryKey: ['approval-detail', id], queryFn: () => approvalsApi.detail(id), enabled: !!id })

export const useApprovalComments = (id: string, enabled: boolean) =>
  useQuery({ queryKey: ['approval-comments', id], queryFn: () => approvalsApi.comments(id), enabled: !!id && enabled })

export const useApprovalApprove = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => approvalsApi.approve(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['approvals-pending'] })
      qc.invalidateQueries({ queryKey: ['approvals-dashboard'] })
    },
  })
}

export const useApprovalReject = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, reason }: { id: string; reason: string }) => approvalsApi.reject(id, { reason }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['approvals-pending'] })
      qc.invalidateQueries({ queryKey: ['approvals-dashboard'] })
    },
  })
}

export const useApprovalModify = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, notes }: { id: string; notes: string }) => approvalsApi.modify(id, { notes }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['approvals-pending'] })
      qc.invalidateQueries({ queryKey: ['approvals-dashboard'] })
    },
  })
}

export const useApprovalAddComment = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, text }: { id: string; text: string }) => approvalsApi.addComment(id, { text }),
    onSuccess: (_data, vars) => {
      qc.invalidateQueries({ queryKey: ['approval-comments', vars.id] })
      qc.invalidateQueries({ queryKey: ['approvals-pending'] })
    },
  })
}

export const useApprovalCheckOf = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (ofId: string) => approvalsApi.checkOf(ofId),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['approvals-pending'] })
      qc.invalidateQueries({ queryKey: ['approvals-dashboard'] })
    },
  })
}

export const useApprovalHistory = (params?: Record<string, string>) =>
  useQuery({ queryKey: ['approvals-history', params], queryFn: () => approvalsApi.history(params) })

// ---- Commercial V2 ----
export const useOpportunities = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['opportunities', filters], queryFn: () => commercialV2.listOpportunities(filters) })

export const useOpportunity = (id: string) =>
  useQuery({ queryKey: ['opportunity', id], queryFn: () => commercialV2.getOpportunity(id), enabled: !!id })

export const useSalesPipeline = () =>
  useQuery({ queryKey: ['sales-pipeline'], queryFn: () => commercialV2.salesPipeline() })

export const useQuotationsV2 = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['quotations-v2', filters], queryFn: () => commercialV2.listQuotationsV2(filters) })

export const useQuotationV2 = (id: string) =>
  useQuery({ queryKey: ['quotation-v2', id], queryFn: () => commercialV2.getQuotationV2(id), enabled: !!id })

export const useClientOrders = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['client-orders', filters], queryFn: () => commercialV2.listClientOrders(filters) })

export const useClientOrder = (id: string) =>
  useQuery({ queryKey: ['client-order', id], queryFn: () => commercialV2.getClientOrder(id), enabled: !!id })

export const useOrderTracking = () =>
  useQuery({ queryKey: ['order-tracking'], queryFn: () => commercialV2.orderTracking() })

export const useDeliveryNotesV2 = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['delivery-notes-v2', filters], queryFn: () => commercialV2.listDeliveryNotes(filters) })

export const useInvoicesV2 = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['invoices-v2', filters], queryFn: () => commercialV2.listInvoicesV2(filters) })

export const useClaims = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['claims', filters], queryFn: () => commercialV2.listClaims(filters) })

export const useClaim = (id: string) =>
  useQuery({ queryKey: ['claim', id], queryFn: () => commercialV2.getClaim(id), enabled: !!id })

export const useProfitabilityDashboard = () =>
  useQuery({ queryKey: ['profitability-dashboard'], queryFn: () => commercialV2.profitabilityDashboard() })

// ---- Multi-Machine Operator Control (M109) ----
export const useOperatorMachinesCurrent = () =>
  useQuery({ queryKey: ['operator-machines-current'], queryFn: () => operatorMachines.getCurrent(), refetchInterval: 15000 })

export const useOperatorMachinesAvailable = () =>
  useQuery({ queryKey: ['operator-machines-available'], queryFn: () => operatorMachines.getMachinesAvailable(), refetchInterval: 15000 })

export const useOperatorsOnShift = () =>
  useQuery({ queryKey: ['operators-on-shift'], queryFn: () => operatorMachines.getOperatorsOnShift(), refetchInterval: 15000 })

export const useCapacityRules = () =>
  useQuery({ queryKey: ['capacity-rules'], queryFn: () => operatorMachines.getCapacityRules() })

export const useAssignOperatorMachine = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: operatorMachines.assign,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['operator-machines-current'] })
      qc.invalidateQueries({ queryKey: ['operator-machines-available'] })
      qc.invalidateQueries({ queryKey: ['operators-on-shift'] })
    },
  })
}

export const useEndOperatorSession = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: operatorMachines.endSession,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['operator-machines-current'] })
      qc.invalidateQueries({ queryKey: ['operator-machines-available'] })
      qc.invalidateQueries({ queryKey: ['operators-on-shift'] })
    },
  })
}

// ---- Recambios V6.4 ----
export const useSpareParts = (filters?: Record<string, unknown>) =>
  useQuery({ queryKey: ['spare-parts', filters], queryFn: () => spareParts.list(filters) })

export const useSparePart = (id: string) =>
  useQuery({ queryKey: ['spare-part', id], queryFn: () => spareParts.detail(id), enabled: !!id })

export const useSparePartAlerts = () =>
  useQuery({ queryKey: ['spare-parts-alerts'], queryFn: () => spareParts.alerts() })

export const useSparePartMovements = (id: string) =>
  useQuery({ queryKey: ['spare-part-movements', id], queryFn: () => spareParts.movements(id), enabled: !!id })

export const useCreateSparePart = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: spareParts.create,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['spare-parts'] }),
  })
}

export const useCreateSparePartMovement = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) => spareParts.move(id, data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['spare-parts'] })
      qc.invalidateQueries({ queryKey: ['spare-part'] })
      qc.invalidateQueries({ queryKey: ['spare-part-movements'] })
      qc.invalidateQueries({ queryKey: ['spare-parts-alerts'] })
    },
  })
}

// ---- Inter-Company ----
export const useInterCompanyCompanies = () =>
  useQuery({ queryKey: ['inter-company-companies'], queryFn: () => interCompany.companies() })

export const useInterCompanySummary = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['inter-company-summary', params], queryFn: () => interCompany.summary(params) })

export const useMarginByCompany = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['inter-company-margin', params], queryFn: () => interCompany.marginByCompany(params) })

export const useInternalInvoices = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['internal-invoices', params], queryFn: () => interCompany.invoices(params) })

export const useCreateInternalInvoice = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: interCompany.create, onSuccess: () => qc.invalidateQueries({ queryKey: ['internal-invoices'] }) })
}

export const useAutoGenerateInternalInvoice = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (ofId: string) => interCompany.autoGenerate(ofId), onSuccess: () => qc.invalidateQueries({ queryKey: ['internal-invoices'] }) })
}

export const useSendInternalInvoice = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (id: string) => interCompany.send(id), onSuccess: () => qc.invalidateQueries({ queryKey: ['internal-invoices'] }) })
}

export const useAcceptInternalInvoice = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (id: string) => interCompany.accept(id), onSuccess: () => qc.invalidateQueries({ queryKey: ['internal-invoices'] }) })
}

export const usePayInternalInvoice = () => {
  const qc = useQueryClient()
  return useMutation({ mutationFn: (id: string) => interCompany.pay(id), onSuccess: () => qc.invalidateQueries({ queryKey: ['internal-invoices'] }) })
}

// ── Operario (nivel 1): mis datos personales ────────────────────────────────
export const useMyActiveOFs = (staffId: string) =>
  useQuery({
    queryKey: ['my-ofs', staffId],
    queryFn: () => manufacturingOrders.list({ operator_id: staffId, status: 'active', limit: 5 }),
    enabled: !!staffId,
  })

export const useMyFatigue = (staffId: string) =>
  useQuery({
    queryKey: ['my-fatigue', staffId],
    queryFn: () => rrhhFatigue.realtime(staffId),
    enabled: !!staffId,
    refetchInterval: 60_000, // refrescar cada minuto
  })

// ---- Wire EDM Calculator ----
export const useWireEdmCalculations = (params?: Record<string, unknown>) =>
  useQuery({ queryKey: ['wire-edm-calculations', params], queryFn: () => wireEdm.calculations(params) })

export const useWireEdmMaterials = () =>
  useQuery({ queryKey: ['wire-edm-materials'], queryFn: () => wireEdm.materials() })

export const useWireEdmMachines = () =>
  useQuery({ queryKey: ['wire-edm-machines'], queryFn: () => wireEdm.machines() })

export const useWireEdmPresets = () =>
  useQuery({ queryKey: ['wire-edm-presets'], queryFn: () => wireEdm.speedPresets() })

export const useCreateWireEdmCalc = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: Record<string, unknown>) => wireEdm.createCalc(data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['wire-edm-calculations'] }),
  })
}

export const useDeleteWireEdmCalc = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (id: string) => wireEdm.deleteCalc(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['wire-edm-calculations'] }),
  })
}

export const useWireEdmMachineSpeeds = (machineId: string | null) =>
  useQuery({
    queryKey: ['wire-edm-machine-speeds', machineId],
    queryFn: () => wireEdm.machineSpeeds(machineId!),
    enabled: !!machineId,
  })

export const useUpdateWireEdmMachineSpeeds = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ machineId, data }: { machineId: string; data: Record<string, unknown>[] }) =>
      wireEdm.updateMachineSpeeds(machineId, data),
    onSuccess: (_d, vars) => qc.invalidateQueries({ queryKey: ['wire-edm-machine-speeds', vars.machineId] }),
  })
}

export const useInterpolateSpeed = (machineId: string | null, height: number, passType: string) =>
  useQuery({
    queryKey: ['wire-edm-interpolate-speed', machineId, height, passType],
    queryFn: () => wireEdm.interpolateSpeed(machineId!, height, passType),
    enabled: !!machineId && height > 0,
  })

export const useAnalyzeWireEdmFiles = () =>
  useMutation({
    mutationFn: (files: File[]) => wireEdm.analyzeFiles(files),
  })
