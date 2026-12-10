db = db.getSiblingDB("cineverse_db");

print("=== OPTIMIZACIÓN CON ÍNDICE COMPUESTO Y explain('executionStats') ===\n");

// Función auxiliar para recorrer el árbol de etapas del plan de ejecución
function getStageChain(stageNode) {
  const stages = [];
  let current = stageNode;
  while (current) {
    const label = current.indexName
      ? `${current.stage} (${current.indexName})`
      : current.stage;
    stages.push(label);
    current = current.inputStage;
  }
  return stages.join(" -> ");
}

function printStatsSummary(titulo, explainResult) {
  const stats = explainResult.executionStats;
  const plan = explainResult.queryPlanner.winningPlan;

  print(`--- ${titulo} ---`);
  print("Plan ganador (etapas): " + getStageChain(stats.executionStages));
  print("nReturned:             " + stats.nReturned);
  print("totalKeysExamined:     " + stats.totalKeysExamined);
  print("totalDocsExamined:     " + stats.totalDocsExamined);
  print("executionTimeMillis:   " + stats.executionTimeMillis + " ms");
  print("\nDetalle winningPlan:");
  printjson(plan);
  print("");
}

// 1. Limpiar índices secundarios
db.playback_sessions.dropIndexes();
print(">> Índices secundarios eliminados en 'playback_sessions'.\n");

// Consulta objetivo: historial reciente de reproducción de un usuario por país
// Sigue la regla ESR (Equality: country, user_id -> Sort: started_at)
const filtro = { country: "MX", user_id: "USR-01" };
const orden = { started_at: -1 };

// 2. ANTES DEL ÍNDICE
const beforeExplain = db.playback_sessions
  .find(filtro)
  .sort(orden)
  .explain("executionStats");

printStatsSummary("ANTES DEL ÍNDICE (Sin índice compuesto)", beforeExplain);

// 3. CREACIÓN DEL ÍNDICE COMPUESTO
print(">> Creando índice compuesto { country: 1, user_id: 1, started_at: -1 }...");
const indexResult = db.playback_sessions.createIndex(
  { country: 1, user_id: 1, started_at: -1 },
  { name: "idx_country_user_startedAt" }
);
print("Índice creado: " + indexResult + "\n");

// 4. DESPUÉS DEL ÍNDICE (esperado: FETCH -> IXSCAN, sin SORT en memoria)
const afterExplain = db.playback_sessions
  .find(filtro)
  .sort(orden)
  .explain("executionStats");

printStatsSummary("DESPUÉS DEL ÍNDICE (Con índice compuesto)", afterExplain);

// 5. Comparativa resumida
print("=== RESUMEN COMPARATIVO ===");
print(
  `Documentos examinados: ${beforeExplain.executionStats.totalDocsExamined} -> ${afterExplain.executionStats.totalDocsExamined}`
);
print(
  `Claves de índice:      ${beforeExplain.executionStats.totalKeysExamined} -> ${afterExplain.executionStats.totalKeysExamined}`
);
print(
  `Etapas:                ${getStageChain(beforeExplain.executionStats.executionStages)}  ==>  ${getStageChain(afterExplain.executionStats.executionStages)}`
);
