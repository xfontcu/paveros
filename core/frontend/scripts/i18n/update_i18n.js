const fs = require('fs');
const path = require('path');

const localesDir = '/f/PaverBD/production/frontend/src/locales';

const stripDesign = {
  "es": {
    "errorFetchingProposal": "Error al obtener propuesta IA",
    "userSelectDie": "El usuario deberá seleccionar troquel",
    "proposalFromIA": "[Propuesta IA - ",
    "formParametersTitle": "Parametros de la Pieza",
    "formMaterial": "Material",
    "formThickness": "Espesor (mm)",
    "formDescription": "Descripción de la pieza",
    "formDescPlaceholder": "Pieza soporte motor, pilar B...",
    "buttonRequestProposal": "Pedir Propuesta a la IA",
    "loadingAnalyzing": "La IA esta analizando disenos similares en la base de datos...",
    "loadingSearching": "Buscando por material",
    "loadingThickness": "y espesor",
    "loadingMmUnit": "mm",
    "proposalTitle": "Propuesta de la IA",
    "cardStages": "N Etapas",
    "cardStripWidth": "Ancho Banda",
    "cardProgression": "Paso",
    "cardUtilization": "Aprovechamiento",
    "cardForce": "Fuerza Prensa",
    "cardSpeed": "Velocidad",
    "cardPartsPerStroke": "Piezas/Golpe",
    "stagesProposedTitle": "Etapas Propuestas",
    "stageTableStage": "Etapa",
    "stageTableOperations": "Operaciónes",
    "stageTableNotes": "Notas",
    "rationaleTitle": "Razonamiento de la IA",
    "buttonAcceptAsBase": "Aceptar como Base",
    "responseUnformatted": "Respuesta IA (sin formato)",
    "noProposalError": "La IA no pudo generar una propuesta. Verifica que Ollama este activo.",
    "referenceDesignsTitle": "Disenos de Referencia"
  }
};

const machiningEst = {
  "es": {
    "uploadError": "CSV vacio o formato invalido",
    "uploadSuccess": "Importados {{imported}} componentes para troquel {{die_number}}",
    "uploadErrorUnknown": "Error desconocido",
    "dieWithAnalysis": "Troquel con analisis",
    "selectDie": "-- Selecciónar troquel --",
    "components": "comp.",
    "hourlyRate": "EUR/hora taller",
    "refreshButton": "Refrescar",
    "importing": "Importando...",
    "importButton": "Importar CSV",
    "componentsLabel": "Componentes",
    "totalTimeLabel": "Tiempo Total",
    "estimatedCostLabel": "Coste Estimado",
    "sourceLabel": "Fuente",
    "csvSource": "CSV",
    "csvPlus3dSource": "CSV + 3D",
    "detailsTitle": "Desglose por Componente",
    "tableHeaderPosition": "Pos.",
    "tableHeaderMaterial": "Material",
    "tableHeaderDimensions": "Dimensiones",
    "tableHeaderRawVolume": "Vol. Bruto",
    "tableHeaderMachineVolume": "Vol. Mecanizar",
    "tableHeaderRoughing": "Desbaste",
    "tableHeaderFinishing": "Acabado",
    "tableHeaderWireEdm": "EDM Hilo",
    "tableHeaderGrinding": "Rectificado",
    "tableHeaderTotal": "TOTAL",
    "tableFooterTotal": "TOTAL TROQUEL",
    "estimateWarning": "Las Estimaciónes se basan en factores configurables de mecanizado (desbaste 8 min/cm3, acabado 1.2 min/cm2). Los tiempos reales pueden variar segun geometria, Configuración de maquina y operario. Ajuste los factores en la seccion de Configuración si es necesario.",
    "noSelectedDie": "Seleccióna un troquel o importa un CSV de componentes",
    "noAnalysisData": "Sin datos de analisis para este troquel",
    "importCsvMessage": "Importa un CSV desde VISI para generar las Estimaciónes"
  }
};

console.log("Test");
