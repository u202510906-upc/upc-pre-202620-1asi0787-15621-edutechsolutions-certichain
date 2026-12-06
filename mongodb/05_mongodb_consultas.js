// =====================================================================
// CertiChain Academy - EduTech Solutions
// Script 05: consultas NoSQL (2 por integrante)
// Requisito previo: 04_mongodb_creacion_carga.js
// Ejecutar en MongoDB Compass, pestaña _MONGOSH: pegar UNA consulta a la vez
// (cada bloque entre las líneas "=====") y presionar Enter para ver su resultado.
// Ejecutar M3 antes de M2 para que el ranking incluya el nuevo comentario.
// M3 inserta FB014: para repetirla, volver a ejecutar antes el script 04.
// =====================================================================
db = db.getSiblingDB("certichain_nosql");   // equivale a: use certichain_nosql

// =====================================================================
// INTEGRANTE: Sotelo Huaripata, Rodrigo Antonio
// =====================================================================

// M1. Proyectos públicos y publicados que usan Python y tienen un video demostrativo (RF12, RNF07)
db.portafolio_proyectos.aggregate([
  // 1. Filtrar proyectos públicos, publicados y que usan Python
  { $match: { visibilidad: "PUBLICO", estado: "PUBLICADO", tecnologias: "Python" } },
  // 2. Separar las evidencias del arreglo
  { $unwind: "$evidencias" },
  // 3. Conservar solo las evidencias de tipo VIDEO
  { $match: { "evidencias.tipo": "VIDEO" } },
  // 4. Seleccionar los campos de salida
  { $project: {
      _id: 0,
      proyecto: "$titulo",
      profesional: "$profesional.nombre_completo",
      promedio: "$resumen_feedback.promedio",
      video: "$evidencias.url",
      duracion_segundos: "$evidencias.duracion_segundos"
  } },
  // 5. Ordenar por promedio (mayor a menor) y por proyecto
  { $sort: { promedio: -1, proyecto: 1 } }
])

// =====================================================================
// M2. Ranking de profesionales por valoración de mentores, con al menos 2 comentarios (RF13)
db.feedback_mentores.aggregate([
  // 1. Solo comentarios visibles
  { $match: { estado: "VISIBLE" } },
  // 2. Unir cada comentario con su proyecto para obtener el nombre del profesional
  { $lookup: {
      from: "portafolio_proyectos",
      localField: "id_proyecto",
      foreignField: "_id",
      as: "proyecto"
  } },
  { $unwind: "$proyecto" },
  // 3. Agrupar por profesional (equivalente a GROUP BY)
  { $group: {
      _id: "$proyecto.profesional.nombre_completo",
      "PROMEDIO": { $avg: "$valoracion" },
      "TOTAL_COMENTARIOS": { $sum: 1 }
  } },
  // 4. Conservar solo a quienes tienen 2 o más comentarios (equivalente a HAVING)
  { $match: { "TOTAL_COMENTARIOS": { $gte: 2 } } },
  // 5. Campos de salida y orden
  { $project: { _id: 0, profesional: "$_id", "PROMEDIO": 1, "TOTAL_COMENTARIOS": 1 } },
  { $sort: { "PROMEDIO": -1, "TOTAL_COMENTARIOS": -1, profesional: 1 } }
])

// =====================================================================
// INTEGRANTE: Maylle Gomez, Diego Stefano
// =====================================================================

// M3. Registrar un nuevo comentario de mentor y actualizar el subset y el resumen del proyecto (RF13)
// 1. Obtener el identificador del proyecto
var proyecto = db.portafolio_proyectos.findOne({ titulo: "Modelo predictivo de deserción estudiantil" })._id

// 2. Registrar el comentario completo en la colección feedback_mentores
db.feedback_mentores.insertOne({
  _id: "FB014",
  id_proyecto: proyecto,
  id_profesional: 2,
  mentor: { nombre: "Ricardo Salas", cargo: "Arquitecto de software", empresa: "SoftAndes S.A.C." },
  valoracion: 5,
  comentario: "El tablero comunica muy bien el riesgo; listo para producción.",
  criterios: [{ criterio: "impacto", puntaje: 5 }, { criterio: "visualizacion", puntaje: 5 }],
  etiquetas: ["machine_learning", "power_bi"],
  estado: "VISIBLE",
  fecha: ISODate("2026-12-01T00:00:00Z")
})

// 3. Actualizar el proyecto: el nuevo comentario entra primero al subset (máximo 3)
//    y se recalcula el resumen: total 2 -> 3, suma 9 -> 14, promedio 14 / 3 = 4.67
db.portafolio_proyectos.updateOne(
  { _id: proyecto },
  { $set: {
      feedback_reciente: [
        { id_feedback: "FB014", mentor: "Ricardo Salas", valoracion: 5, comentario: "El tablero comunica muy bien el riesgo; listo para producción.", fecha: ISODate("2026-12-01T00:00:00Z") },
        { id_feedback: "FB006", mentor: "Luis Herrera", valoracion: 4, comentario: "Documentar mejor la selección de variables.", fecha: ISODate("2026-10-15T00:00:00Z") },
        { id_feedback: "FB005", mentor: "Andrea Ruiz", valoracion: 5, comentario: "Muy buena validación cruzada.", fecha: ISODate("2026-09-22T00:00:00Z") }
      ],
      resumen_feedback: { total: 3, suma_valoraciones: 14, promedio: 4.67 },
      fecha_actualizacion: new Date()
  } }
)

// 4. Verificar el resultado
db.portafolio_proyectos.find(
  { _id: proyecto },
  { _id: 0, titulo: 1, feedback_reciente: 1, resumen_feedback: 1 }
)

// =====================================================================
// M4. Cantidad de evidencias por tipo en los portafolios (RF12)
db.portafolio_proyectos.aggregate([
  // 1. Separar las evidencias del arreglo
  { $unwind: "$evidencias" },
  // 2. Agrupar por tipo de evidencia y contar
  { $group: {
      _id: "$evidencias.tipo",
      "CANTIDAD": { $sum: 1 }
  } },
  // 3. Campos de salida y orden
  { $project: { _id: 0, tipo_evidencia: "$_id", "CANTIDAD": 1 } },
  { $sort: { "CANTIDAD": -1, tipo_evidencia: 1 } }
])

// =====================================================================
// INTEGRANTE: Coya Zapata, Fabian Gustavo
// =====================================================================

// M5. Historial completo de comentarios de un proyecto (RF12, RF13)
// Complementa el patrón subset: el proyecto guarda solo 3 comentarios; aquí se obtienen todos
db.portafolio_proyectos.aggregate([
  // 1. Buscar el proyecto
  { $match: { titulo: "API REST de gestión de inventarios" } },
  // 2. Unir con todos sus comentarios
  { $lookup: {
      from: "feedback_mentores",
      localField: "_id",
      foreignField: "id_proyecto",
      as: "historial"
  } },
  // 3. Un documento por comentario
  { $unwind: "$historial" },
  { $match: { "historial.estado": "VISIBLE" } },
  // 4. Campos de salida
  { $project: {
      _id: 0,
      proyecto: "$titulo",
      mentor: "$historial.mentor.nombre",
      cargo: "$historial.mentor.cargo",
      valoracion: "$historial.valoracion",
      comentario: "$historial.comentario",
      fecha: "$historial.fecha"
  } },
  // 5. Del más reciente al más antiguo
  { $sort: { fecha: -1 } }
])

// =====================================================================
// M6. Top 5 de habilidades más demostradas en portafolios públicos (RF09, RF12)
db.portafolio_proyectos.aggregate([
  // 1. Solo proyectos públicos y publicados
  { $match: { visibilidad: "PUBLICO", estado: "PUBLICADO" } },
  // 2. Separar las habilidades del arreglo
  { $unwind: "$habilidades_relacionadas" },
  // 3. Contar en cuántos proyectos aparece cada habilidad
  { $group: {
      _id: "$habilidades_relacionadas.nombre",
      "PROYECTOS": { $sum: 1 }
  } },
  // 4. Orden y límite
  { $sort: { "PROYECTOS": -1, _id: 1 } },
  { $limit: 5 }
])
