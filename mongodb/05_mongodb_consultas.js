/* =====================================================================
   CertiChain Academy - EduTech Solutions
   Script 05: consultas NoSQL (2 por integrante)
   Requisito previo: 04_mongodb_creacion_carga.js
   Ejecutar en mongosh:  mongosh "mongodb://localhost:27017" 05_mongodb_consultas.js
   ===================================================================== */
db = db.getSiblingDB("certichain_nosql");

/* =====================================================================
   INTEGRANTE: Sotelo Huaripata, Rodrigo Antonio
   ===================================================================== */

/* M1. Proyectos públicos con video demostrativo que usan una tecnología (RF12, RNF07)
   Técnicas: find, $elemMatch en filtro y proyección, ordenamiento */
print("\n=== M1. Proyectos públicos con video que usan Python ===");
printjson(
  db.portafolio_proyectos.find(
    {
      visibilidad: "PUBLICO",
      estado: "PUBLICADO",
      tecnologias: "Python",
      evidencias: { $elemMatch: { tipo: "VIDEO" } }
    },
    {
      _id: 0,
      titulo: 1,
      "profesional.nombre_completo": 1,
      tecnologias: 1,
      "resumen_feedback.promedio": 1,
      evidencias: { $elemMatch: { tipo: "VIDEO" } }
    }
  ).sort({ "resumen_feedback.promedio": -1, titulo: 1 }).toArray()
);

/* M2. Ranking de profesionales según la valoración de mentores (RF13)
   Técnicas: aggregate, $group, $match posterior (equivalente a HAVING), $lookup */
print("\n=== M2. Ranking de profesionales por valoración (mínimo 2 comentarios) ===");
printjson(
  db.feedback_mentores.aggregate([
    { $match: { estado: "VISIBLE" } },
    { $group: {
        _id: "$id_profesional",
        promedio: { $avg: "$valoracion" },
        total_comentarios: { $sum: 1 },
        mentores: { $addToSet: "$mentor.nombre" }
    } },
    { $match: { total_comentarios: { $gte: 2 } } },
    { $lookup: {
        from: "portafolio_proyectos",
        localField: "_id",
        foreignField: "id_profesional",
        as: "proyectos"
    } },
    { $project: {
        _id: 0,
        id_profesional: "$_id",
        profesional: { $arrayElemAt: ["$proyectos.profesional.nombre_completo", 0] },
        promedio: { $round: ["$promedio", 2] },
        total_comentarios: 1,
        mentores_distintos: { $size: "$mentores" }
    } },
    { $sort: { promedio: -1, total_comentarios: -1, profesional: 1 } }
  ]).toArray()
);

/* =====================================================================
   INTEGRANTE: Maylle Gomez, Diego Stefano
   ===================================================================== */

/* M3. Registrar un nuevo comentario de mentor y mantener el subset y el resumen (RF13)
   Técnicas: insertOne, updateOne con pipeline de agregación ($concatArrays, $slice) */
print("\n=== M3. Registrar feedback y actualizar subset + resumen ===");
const nuevoFeedback = {
  _id: ObjectId("665100000000000000000014"),
  id_proyecto: ObjectId("665000000000000000000003"),
  id_profesional: 2,
  mentor: { nombre: "Ricardo Salas", cargo: "Arquitecto de software", empresa: "SoftAndes S.A.C." },
  valoracion: 5,
  comentario: "El tablero comunica muy bien el riesgo; listo para producción.",
  criterios: [{ criterio: "impacto", puntaje: 5 }, { criterio: "visualizacion", puntaje: 5 }],
  etiquetas: ["machine_learning", "power_bi"],
  estado: "VISIBLE",
  fecha: ISODate("2026-12-01T00:00:00Z")
};
db.feedback_mentores.insertOne(nuevoFeedback);

db.portafolio_proyectos.updateOne(
  { _id: nuevoFeedback.id_proyecto },
  [
    { $set: {
        feedback_reciente: {
          $slice: [
            { $concatArrays: [
                [ { id_feedback: nuevoFeedback._id,
                    mentor: nuevoFeedback.mentor.nombre,
                    valoracion: nuevoFeedback.valoracion,
                    comentario: nuevoFeedback.comentario.substring(0, 200),
                    fecha: nuevoFeedback.fecha } ],
                "$feedback_reciente"
            ] },
            3
          ]
        },
        "resumen_feedback.total": { $add: ["$resumen_feedback.total", 1] },
        "resumen_feedback.suma_valoraciones": { $add: ["$resumen_feedback.suma_valoraciones", nuevoFeedback.valoracion] },
        fecha_actualizacion: new Date()
    } },
    { $set: {
        "resumen_feedback.promedio": {
          $round: [{ $divide: ["$resumen_feedback.suma_valoraciones", "$resumen_feedback.total"] }, 2]
        }
    } }
  ]
);
printjson(
  db.portafolio_proyectos.findOne(
    { _id: nuevoFeedback.id_proyecto },
    { _id: 0, titulo: 1, feedback_reciente: 1, resumen_feedback: 1 }
  )
);

/* M4. Distribución de evidencias por tipo en los portafolios (RF12)
   Técnicas: aggregate, $unwind, $group, $addToSet, porcentaje con $divide */
print("\n=== M4. Evidencias por tipo ===");
const totalEvidencias = db.portafolio_proyectos.aggregate([
  { $project: { n: { $size: "$evidencias" } } },
  { $group: { _id: null, total: { $sum: "$n" } } }
]).toArray()[0].total;

printjson(
  db.portafolio_proyectos.aggregate([
    { $unwind: "$evidencias" },
    { $group: {
        _id: "$evidencias.tipo",
        cantidad: { $sum: 1 },
        proyectos: { $addToSet: "$titulo" }
    } },
    { $project: {
        _id: 0,
        tipo_evidencia: "$_id",
        cantidad: 1,
        proyectos_distintos: { $size: "$proyectos" },
        porcentaje: { $round: [{ $multiply: [{ $divide: ["$cantidad", totalEvidencias] }, 100] }, 2] }
    } },
    { $sort: { cantidad: -1, tipo_evidencia: 1 } }
  ]).toArray()
);

/* =====================================================================
   INTEGRANTE: Coya Zapata, Fabian Gustavo
   ===================================================================== */

/* M5. Detalle completo de un proyecto con todo su historial de feedback (RF12, RF13)
   Complementa el patrón subset: el proyecto guarda 3 comentarios, aquí se obtienen todos.
   Técnicas: aggregate, $lookup, $unwind, $sort, $group con $push */
print("\n=== M5. Proyecto con historial completo de feedback ===");
printjson(
  db.portafolio_proyectos.aggregate([
    { $match: { _id: ObjectId("665000000000000000000001") } },
    { $lookup: {
        from: "feedback_mentores",
        localField: "_id",
        foreignField: "id_proyecto",
        as: "historial"
    } },
    { $unwind: "$historial" },
    { $match: { "historial.estado": "VISIBLE" } },
    { $sort: { "historial.fecha": -1 } },
    { $group: {
        _id: "$_id",
        titulo: { $first: "$titulo" },
        profesional: { $first: "$profesional.nombre_completo" },
        comentarios_en_subset: { $first: { $size: "$feedback_reciente" } },
        promedio: { $first: "$resumen_feedback.promedio" },
        historial_feedback: { $push: {
            mentor: "$historial.mentor.nombre",
            cargo: "$historial.mentor.cargo",
            valoracion: "$historial.valoracion",
            comentario: "$historial.comentario",
            fecha: "$historial.fecha"
        } }
    } },
    { $project: {
        _id: 0,
        titulo: 1,
        profesional: 1,
        comentarios_en_subset: 1,
        comentarios_totales: { $size: "$historial_feedback" },
        promedio: 1,
        historial_feedback: 1
    } }
  ]).toArray()
);

/* M6. Top 5 de habilidades más demostradas en portafolios públicos (RF09, RF12)
   Técnicas: aggregate, $unwind, $group, $addToSet, $sort, $limit */
print("\n=== M6. Habilidades más demostradas en portafolios públicos ===");
printjson(
  db.portafolio_proyectos.aggregate([
    { $match: { visibilidad: "PUBLICO", estado: "PUBLICADO" } },
    { $unwind: "$habilidades_relacionadas" },
    { $group: {
        _id: "$habilidades_relacionadas.nombre",
        id_habilidad: { $first: "$habilidades_relacionadas.id_habilidad" },
        proyectos: { $sum: 1 },
        profesionales: { $addToSet: "$id_profesional" }
    } },
    { $project: {
        _id: 0,
        habilidad: "$_id",
        id_habilidad: 1,
        proyectos: 1,
        profesionales: { $size: "$profesionales" }
    } },
    { $sort: { proyectos: -1, habilidad: 1 } },
    { $limit: 5 }
  ]).toArray()
);
