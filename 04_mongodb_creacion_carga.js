// =====================================================================
// CertiChain Academy - EduTech Solutions
// Script 04: creación de colecciones con validación de esquema y carga de datos
// Requisito: MongoDB Community Server en ejecución (mongodb://localhost:27017)
// Ejecutar en MongoDB Compass: abrir la pestaña _MONGOSH (abajo), pegar TODO el script y presionar Enter.
// Se puede volver a ejecutar: el script elimina antes las dos colecciones.
// =====================================================================
db = db.getSiblingDB("certichain_nosql");   // equivale a: use certichain_nosql

// 0. REINICIO (permite repetir la demostración desde cero)
db.portafolio_proyectos.drop();
db.feedback_mentores.drop();

// 1. COLECCIÓN portafolio_proyectos (RF12) con JSON Schema Validation
db.createCollection("portafolio_proyectos", {
  validator: {
    $jsonSchema: {
      bsonType: "object",
      required: ["id_profesional", "profesional", "titulo", "estado", "visibilidad",
                 "tecnologias", "evidencias", "resumen_feedback", "fecha_creacion"],
      properties: {
        _id: { bsonType: "string" },
        id_profesional: {
          bsonType: "number", minimum: 1,
          description: "Referencia a Profesional.id_profesional (SQL Server)"
        },
        profesional: {
          bsonType: "object",
          description: "Patrón de referencia extendida: copia de datos públicos del profesional",
          required: ["nombre_completo", "especialidad"],
          properties: {
            nombre_completo: { bsonType: "string" },
            especialidad:    { bsonType: "string" }
          }
        },
        titulo:      { bsonType: "string" },
        descripcion: { bsonType: "string" },
        estado:      { enum: ["EN_PROGRESO", "PUBLICADO", "ARCHIVADO"] },
        visibilidad: { enum: ["PUBLICO", "PRIVADO"],
                       description: "RNF07: solo los proyectos PUBLICO aparecen en el perfil público" },
        tecnologias: {
          bsonType: "array",
          items: { bsonType: "string" }
        },
        habilidades_relacionadas: {
          bsonType: "array",
          description: "Referencia al catálogo Habilidad_Tecnica (SQL Server)",
          items: {
            bsonType: "object",
            required: ["id_habilidad", "nombre"],
            properties: {
              id_habilidad: { bsonType: "number", minimum: 1 },
              nombre:       { bsonType: "string" }
            }
          }
        },
        evidencias: {
          bsonType: "array",
          description: "Patrón de documento embebido + polimórfico: cada tipo tiene campos propios",
          items: {
            bsonType: "object",
            required: ["tipo", "url"],
            properties: {
              tipo: { enum: ["REPOSITORIO", "VIDEO", "CAPTURA", "DEMO", "PROTOTIPO", "DOCUMENTO"] },
              url:  { bsonType: "string" },
              descripcion:        { bsonType: "string" },
              plataforma:         { bsonType: "string" },
              lenguaje_principal: { bsonType: "string" },
              duracion_segundos:  { bsonType: "number", minimum: 1 },
              herramienta:        { bsonType: "string" },
              estado_despliegue:  { enum: ["ACTIVO", "INACTIVO"] },
              formato:            { bsonType: "string" }
            }
          }
        },
        feedback_reciente: {
          bsonType: "array",
          description: "Patrón subset: solo los 3 comentarios más recientes",
          items: {
            bsonType: "object",
            required: ["id_feedback", "mentor", "valoracion", "fecha"],
            properties: {
              id_feedback: { bsonType: "string" },
              mentor:      { bsonType: "string" },
              valoracion:  { bsonType: "number", minimum: 1, maximum: 5 },
              comentario:  { bsonType: "string" },
              fecha:       { bsonType: "date" }
            }
          }
        },
        resumen_feedback: {
          bsonType: "object",
          description: "Patrón computado: totales precalculados",
          required: ["total", "suma_valoraciones", "promedio"],
          properties: {
            total:             { bsonType: "number", minimum: 0 },
            suma_valoraciones: { bsonType: "number", minimum: 0 },
            promedio:          { bsonType: "number", minimum: 0, maximum: 5 }
          }
        },
        fecha_creacion:      { bsonType: "date" },
        fecha_actualizacion: { bsonType: "date" }
      }
    }
  },
  validationLevel: "strict",
  validationAction: "error"
});

// 2. COLECCIÓN feedback_mentores (RF13) con JSON Schema Validation
db.createCollection("feedback_mentores", {
  validator: {
    $jsonSchema: {
      bsonType: "object",
      required: ["id_proyecto", "id_profesional", "mentor", "valoracion",
                 "comentario", "estado", "fecha"],
      properties: {
        _id:            { bsonType: "string" },
        id_proyecto:    { bsonType: "string", description: "Referencia a portafolio_proyectos._id" },
        id_profesional: { bsonType: "number", minimum: 1 },
        mentor: {
          bsonType: "object",
          description: "Patrón de documento embebido: datos del mentor",
          required: ["nombre", "cargo"],
          properties: {
            nombre:     { bsonType: "string" },
            cargo:      { bsonType: "string" },
            empresa:    { bsonType: "string" },
            url_perfil: { bsonType: "string" }
          }
        },
        valoracion: { bsonType: "number", minimum: 1, maximum: 5 },
        comentario: { bsonType: "string" },
        criterios: {
          bsonType: "array",
          description: "Patrón de atributos: criterios variables evaluados por cada mentor",
          items: {
            bsonType: "object",
            required: ["criterio", "puntaje"],
            properties: {
              criterio: { bsonType: "string" },
              puntaje:  { bsonType: "number", minimum: 1, maximum: 5 }
            }
          }
        },
        etiquetas: { bsonType: "array", items: { bsonType: "string" } },
        estado:    { enum: ["VISIBLE", "OCULTO"] },
        fecha:     { bsonType: "date" }
      }
    }
  },
  validationLevel: "strict",
  validationAction: "error"
});

// 3. CARGA DE DATOS: portafolio_proyectos
db.portafolio_proyectos.insertMany([
  {
    _id: "PRY001",
    id_profesional: 1,
    profesional: { nombre_completo: "Lucas Andrés Torres Medina", especialidad: "Desarrollo backend" },
    titulo: "API REST de gestión de inventarios",
    descripcion: "API para registrar productos, almacenes y movimientos de stock con autenticación JWT.",
    estado: "PUBLICADO",
    visibilidad: "PUBLICO",
    tecnologias: ["Python", "FastAPI", "SQL Server", "Docker"],
    habilidades_relacionadas: [
      { id_habilidad: 2, nombre: "Python" },
      { id_habilidad: 1, nombre: "SQL" },
      { id_habilidad: 4, nombre: "Docker" }
    ],
    evidencias: [
      { tipo: "REPOSITORIO", url: "https://github.com/lucastorres/api-inventarios", plataforma: "GitHub", lenguaje_principal: "Python" },
      { tipo: "VIDEO", url: "https://www.youtube.com/watch?v=inv-demo-01", plataforma: "YouTube", duracion_segundos: 245 },
      { tipo: "DEMO", url: "https://api-inventarios.onrender.com/docs", plataforma: "Render", estado_despliegue: "ACTIVO" }
    ],
    feedback_reciente: [
      { id_feedback: "FB004", mentor: "Ricardo Salas", valoracion: 5, comentario: "Excelente manejo de transacciones.", fecha: ISODate("2026-10-25T00:00:00Z") },
      { id_feedback: "FB003", mentor: "Jorge Vega", valoracion: 4, comentario: "Buen Dockerfile; reducir el tamaño de la imagen.", fecha: ISODate("2026-10-02T00:00:00Z") },
      { id_feedback: "FB002", mentor: "Paola Díaz", valoracion: 4, comentario: "Agregar pruebas unitarias a los servicios.", fecha: ISODate("2026-09-18T00:00:00Z") }
    ],
    resumen_feedback: { total: 4, suma_valoraciones: 18, promedio: 4.5 },
    fecha_creacion: ISODate("2026-08-20T00:00:00Z"),
    fecha_actualizacion: ISODate("2026-10-25T00:00:00Z")
  },
  {
    _id: "PRY002",
    id_profesional: 1,
    profesional: { nombre_completo: "Lucas Andrés Torres Medina", especialidad: "Desarrollo backend" },
    titulo: "Pipeline ETL de ventas",
    descripcion: "Extracción diaria de ventas, limpieza en Python y carga en un bucket de AWS S3.",
    estado: "EN_PROGRESO",
    visibilidad: "PRIVADO",
    tecnologias: ["Python", "Apache Airflow", "AWS S3"],
    habilidades_relacionadas: [
      { id_habilidad: 2, nombre: "Python" },
      { id_habilidad: 3, nombre: "AWS" }
    ],
    evidencias: [
      { tipo: "REPOSITORIO", url: "https://github.com/lucastorres/etl-ventas", plataforma: "GitHub", lenguaje_principal: "Python" },
      { tipo: "DOCUMENTO", url: "https://drive.example.com/etl-ventas-arquitectura.pdf", formato: "PDF", descripcion: "Arquitectura del pipeline" }
    ],
    feedback_reciente: [],
    resumen_feedback: { total: 0, suma_valoraciones: 0, promedio: 0 },
    fecha_creacion: ISODate("2026-10-30T00:00:00Z"),
    fecha_actualizacion: ISODate("2026-11-15T00:00:00Z")
  },
  {
    _id: "PRY003",
    id_profesional: 2,
    profesional: { nombre_completo: "Valeria Sofía Quispe Huamán", especialidad: "Ciencia de datos" },
    titulo: "Modelo predictivo de deserción estudiantil",
    descripcion: "Clasificador que estima el riesgo de deserción y tablero de seguimiento para tutores.",
    estado: "PUBLICADO",
    visibilidad: "PUBLICO",
    tecnologias: ["Python", "scikit-learn", "Power BI"],
    habilidades_relacionadas: [
      { id_habilidad: 11, nombre: "Machine Learning" },
      { id_habilidad: 6, nombre: "Power BI" },
      { id_habilidad: 2, nombre: "Python" }
    ],
    evidencias: [
      { tipo: "REPOSITORIO", url: "https://github.com/valeriaquispe/desercion-ml", plataforma: "GitHub", lenguaje_principal: "Jupyter Notebook" },
      { tipo: "CAPTURA", url: "https://i.imgur.com/desercion-dashboard.png", descripcion: "Tablero de riesgo por facultad" },
      { tipo: "VIDEO", url: "https://www.youtube.com/watch?v=desercion-ml", plataforma: "YouTube", duracion_segundos: 410 }
    ],
    feedback_reciente: [
      { id_feedback: "FB006", mentor: "Luis Herrera", valoracion: 4, comentario: "Documentar mejor la selección de variables.", fecha: ISODate("2026-10-15T00:00:00Z") },
      { id_feedback: "FB005", mentor: "Andrea Ruiz", valoracion: 5, comentario: "Muy buena validación cruzada.", fecha: ISODate("2026-09-22T00:00:00Z") }
    ],
    resumen_feedback: { total: 2, suma_valoraciones: 9, promedio: 4.5 },
    fecha_creacion: ISODate("2026-09-01T00:00:00Z"),
    fecha_actualizacion: ISODate("2026-10-15T00:00:00Z")
  },
  {
    _id: "PRY004",
    id_profesional: 3,
    profesional: { nombre_completo: "Mateo Rafael Chávez Ríos", especialidad: "Cloud computing" },
    titulo: "Infraestructura como código para e-commerce",
    descripcion: "Despliegue automatizado de una tienda en AWS con Terraform, contenedores y Kubernetes.",
    estado: "PUBLICADO",
    visibilidad: "PUBLICO",
    tecnologias: ["AWS", "Terraform", "Docker", "Kubernetes"],
    habilidades_relacionadas: [
      { id_habilidad: 3, nombre: "AWS" },
      { id_habilidad: 4, nombre: "Docker" },
      { id_habilidad: 12, nombre: "Kubernetes" }
    ],
    evidencias: [
      { tipo: "REPOSITORIO", url: "https://github.com/mateochavez/iac-ecommerce", plataforma: "GitHub", lenguaje_principal: "HCL" },
      { tipo: "DOCUMENTO", url: "https://drive.example.com/iac-ecommerce-diagrama.pdf", formato: "PDF", descripcion: "Diagrama de arquitectura" },
      { tipo: "VIDEO", url: "https://www.youtube.com/watch?v=iac-ecommerce", plataforma: "YouTube", duracion_segundos: 530 }
    ],
    feedback_reciente: [
      { id_feedback: "FB008", mentor: "Paola Díaz", valoracion: 3, comentario: "Falta estimar y documentar los costos.", fecha: ISODate("2026-11-02T00:00:00Z") },
      { id_feedback: "FB007", mentor: "Jorge Vega", valoracion: 5, comentario: "Módulos de Terraform muy ordenados.", fecha: ISODate("2026-10-08T00:00:00Z") }
    ],
    resumen_feedback: { total: 2, suma_valoraciones: 8, promedio: 4 },
    fecha_creacion: ISODate("2026-08-10T00:00:00Z"),
    fecha_actualizacion: ISODate("2026-11-02T00:00:00Z")
  },
  {
    _id: "PRY005",
    id_profesional: 4,
    profesional: { nombre_completo: "Camila Fernanda Rojas Salazar", especialidad: "Ciberseguridad" },
    titulo: "Laboratorio de pentesting de aplicaciones web",
    descripcion: "Evaluación de una aplicación vulnerable siguiendo la guía OWASP y su informe técnico.",
    estado: "PUBLICADO",
    visibilidad: "PUBLICO",
    tecnologias: ["Kali Linux", "OWASP ZAP", "Burp Suite"],
    habilidades_relacionadas: [{ id_habilidad: 5, nombre: "Pentesting" }],
    evidencias: [
      { tipo: "DOCUMENTO", url: "https://drive.example.com/informe-pentesting.pdf", formato: "PDF", descripcion: "Informe de hallazgos" },
      { tipo: "VIDEO", url: "https://www.youtube.com/watch?v=lab-pentest", plataforma: "YouTube", duracion_segundos: 600 }
    ],
    feedback_reciente: [
      { id_feedback: "FB009", mentor: "Mario Castro", valoracion: 4, comentario: "Buen informe; priorizar por riesgo.", fecha: ISODate("2026-10-11T00:00:00Z") }
    ],
    resumen_feedback: { total: 1, suma_valoraciones: 4, promedio: 4 },
    fecha_creacion: ISODate("2026-09-05T00:00:00Z"),
    fecha_actualizacion: ISODate("2026-10-11T00:00:00Z")
  },
  {
    _id: "PRY006",
    id_profesional: 5,
    profesional: { nombre_completo: "Sebastián Ignacio Flores Paredes", especialidad: "Desarrollo frontend" },
    titulo: "Rediseño UX de app bancaria",
    descripcion: "Prototipo de alta fidelidad y frontend en React para la apertura de cuentas.",
    estado: "PUBLICADO",
    visibilidad: "PUBLICO",
    tecnologias: ["React", "Figma"],
    habilidades_relacionadas: [{ id_habilidad: 7, nombre: "React" }],
    evidencias: [
      { tipo: "PROTOTIPO", url: "https://www.figma.com/file/app-bancaria-ux", herramienta: "Figma" },
      { tipo: "DEMO", url: "https://app-bancaria-ux.vercel.app", plataforma: "Vercel", estado_despliegue: "ACTIVO" },
      { tipo: "REPOSITORIO", url: "https://github.com/sebastianflores/app-bancaria-ux", plataforma: "GitHub", lenguaje_principal: "JavaScript" }
    ],
    feedback_reciente: [
      { id_feedback: "FB013", mentor: "Carla Núñez", valoracion: 4, comentario: "Mejorar el contraste de los botones.", fecha: ISODate("2026-11-20T00:00:00Z") },
      { id_feedback: "FB010", mentor: "Carla Núñez", valoracion: 5, comentario: "Flujo de registro muy claro.", fecha: ISODate("2026-10-19T00:00:00Z") }
    ],
    resumen_feedback: { total: 2, suma_valoraciones: 9, promedio: 4.5 },
    fecha_creacion: ISODate("2026-09-12T00:00:00Z"),
    fecha_actualizacion: ISODate("2026-11-20T00:00:00Z")
  },
  {
    _id: "PRY007",
    id_profesional: 7,
    profesional: { nombre_completo: "Joaquín Esteban Ramos Castillo", especialidad: "Ingeniería de datos" },
    titulo: "Data warehouse de indicadores académicos",
    descripcion: "Modelo estrella en SQL Server alimentado desde MongoDB y AWS con procesos en Python.",
    estado: "PUBLICADO",
    visibilidad: "PUBLICO",
    tecnologias: ["SQL Server", "Python", "MongoDB", "AWS"],
    habilidades_relacionadas: [
      { id_habilidad: 1, nombre: "SQL" },
      { id_habilidad: 2, nombre: "Python" },
      { id_habilidad: 9, nombre: "MongoDB" },
      { id_habilidad: 3, nombre: "AWS" }
    ],
    evidencias: [
      { tipo: "REPOSITORIO", url: "https://github.com/joaquinramos/dw-academico", plataforma: "GitHub", lenguaje_principal: "Python" },
      { tipo: "CAPTURA", url: "https://i.imgur.com/dw-academico-modelo.png", descripcion: "Modelo estrella" },
      { tipo: "VIDEO", url: "https://www.youtube.com/watch?v=dw-academico", plataforma: "YouTube", duracion_segundos: 380 }
    ],
    feedback_reciente: [
      { id_feedback: "FB012", mentor: "Luis Herrera", valoracion: 5, comentario: "Dimensiones bien normalizadas.", fecha: ISODate("2026-11-15T00:00:00Z") },
      { id_feedback: "FB011", mentor: "Andrea Ruiz", valoracion: 4, comentario: "Agregar control de calidad de datos.", fecha: ISODate("2026-11-05T00:00:00Z") }
    ],
    resumen_feedback: { total: 2, suma_valoraciones: 9, promedio: 4.5 },
    fecha_creacion: ISODate("2026-07-01T00:00:00Z"),
    fecha_actualizacion: ISODate("2026-11-15T00:00:00Z")
  },
  {
    _id: "PRY008",
    id_profesional: 6,
    profesional: { nombre_completo: "Daniela Alejandra Vargas León", especialidad: "DevOps" },
    titulo: "Clúster Kubernetes con monitoreo",
    descripcion: "Clúster de prueba con métricas en Prometheus y tableros en Grafana.",
    estado: "ARCHIVADO",
    visibilidad: "PRIVADO",
    tecnologias: ["Kubernetes", "Prometheus", "Grafana"],
    habilidades_relacionadas: [
      { id_habilidad: 12, nombre: "Kubernetes" },
      { id_habilidad: 4, nombre: "Docker" }
    ],
    evidencias: [
      { tipo: "REPOSITORIO", url: "https://github.com/danielavargas/k8s-monitoreo", plataforma: "GitHub", lenguaje_principal: "YAML" }
    ],
    feedback_reciente: [],
    resumen_feedback: { total: 0, suma_valoraciones: 0, promedio: 0 },
    fecha_creacion: ISODate("2026-05-20T00:00:00Z"),
    fecha_actualizacion: ISODate("2026-08-30T00:00:00Z")
  }
]);

// 4. CARGA DE DATOS: feedback_mentores
var ricardo = { nombre: "Ricardo Salas", cargo: "Arquitecto de software", empresa: "SoftAndes S.A.C.", url_perfil: "https://www.linkedin.com/in/ricardosalas" };
var paola   = { nombre: "Paola Díaz",    cargo: "Tech Lead",              empresa: "FinPay Perú S.A.C." };
var jorge   = { nombre: "Jorge Vega",    cargo: "DevOps Engineer",        empresa: "Consultora TI Horizonte S.A.C." };
var andrea  = { nombre: "Andrea Ruiz",   cargo: "Data Scientist",         empresa: "RetailNova S.A." };
var luis    = { nombre: "Luis Herrera",  cargo: "Data Engineer Sr.",      empresa: "FinPay Perú S.A.C." };
var mario   = { nombre: "Mario Castro",  cargo: "Analista SOC",           empresa: "Consultora TI Horizonte S.A.C." };
var carla   = { nombre: "Carla Núñez",   cargo: "UX Lead",                empresa: "SoftAndes S.A.C." };

db.feedback_mentores.insertMany([
  { _id: "FB001", id_proyecto: "PRY001", id_profesional: 1, mentor: ricardo, valoracion: 5,
    comentario: "Buena separación de capas y uso correcto de los códigos de estado HTTP.",
    criterios: [{ criterio: "calidad_codigo", puntaje: 5 }, { criterio: "documentacion", puntaje: 4 }, { criterio: "buenas_practicas", puntaje: 5 }],
    etiquetas: ["arquitectura", "api"], estado: "VISIBLE", fecha: ISODate("2026-09-05T00:00:00Z") },
  { _id: "FB002", id_proyecto: "PRY001", id_profesional: 1, mentor: paola, valoracion: 4,
    comentario: "Agregar pruebas unitarias a los servicios y medir la cobertura.",
    criterios: [{ criterio: "pruebas", puntaje: 3 }, { criterio: "calidad_codigo", puntaje: 4 }],
    etiquetas: ["testing"], estado: "VISIBLE", fecha: ISODate("2026-09-18T00:00:00Z") },
  { _id: "FB003", id_proyecto: "PRY001", id_profesional: 1, mentor: jorge, valoracion: 4,
    comentario: "Buen Dockerfile; conviene usar una imagen base más liviana.",
    criterios: [{ criterio: "despliegue", puntaje: 4 }],
    etiquetas: ["docker", "devops"], estado: "VISIBLE", fecha: ISODate("2026-10-02T00:00:00Z") },
  { _id: "FB004", id_proyecto: "PRY001", id_profesional: 1, mentor: ricardo, valoracion: 5,
    comentario: "Excelente manejo de transacciones e índices en SQL Server.",
    criterios: [{ criterio: "calidad_codigo", puntaje: 5 }, { criterio: "rendimiento", puntaje: 5 }],
    etiquetas: ["base_de_datos"], estado: "VISIBLE", fecha: ISODate("2026-10-25T00:00:00Z") },
  { _id: "FB005", id_proyecto: "PRY003", id_profesional: 2, mentor: andrea, valoracion: 5,
    comentario: "Muy buena validación cruzada y comparación de modelos.",
    criterios: [{ criterio: "metodologia", puntaje: 5 }, { criterio: "visualizacion", puntaje: 4 }],
    etiquetas: ["machine_learning"], estado: "VISIBLE", fecha: ISODate("2026-09-22T00:00:00Z") },
  { _id: "FB006", id_proyecto: "PRY003", id_profesional: 2, mentor: luis, valoracion: 4,
    comentario: "Documentar mejor la selección de variables del modelo.",
    criterios: [{ criterio: "documentacion", puntaje: 3 }],
    etiquetas: ["documentacion"], estado: "VISIBLE", fecha: ISODate("2026-10-15T00:00:00Z") },
  { _id: "FB007", id_proyecto: "PRY004", id_profesional: 3, mentor: jorge, valoracion: 5,
    comentario: "Módulos de Terraform muy ordenados y reutilizables.",
    criterios: [{ criterio: "automatizacion", puntaje: 5 }, { criterio: "seguridad", puntaje: 4 }],
    etiquetas: ["cloud", "iac"], estado: "VISIBLE", fecha: ISODate("2026-10-08T00:00:00Z") },
  { _id: "FB008", id_proyecto: "PRY004", id_profesional: 3, mentor: paola, valoracion: 3,
    comentario: "Falta estimar y documentar los costos mensuales de la infraestructura.",
    criterios: [{ criterio: "costos", puntaje: 2 }, { criterio: "documentacion", puntaje: 3 }],
    etiquetas: ["cloud", "costos"], estado: "VISIBLE", fecha: ISODate("2026-11-02T00:00:00Z") },
  { _id: "FB009", id_proyecto: "PRY005", id_profesional: 4, mentor: mario, valoracion: 4,
    comentario: "Buen informe técnico; priorizar los hallazgos por nivel de riesgo.",
    criterios: [{ criterio: "rigor_tecnico", puntaje: 4 }],
    etiquetas: ["seguridad"], estado: "VISIBLE", fecha: ISODate("2026-10-11T00:00:00Z") },
  { _id: "FB010", id_proyecto: "PRY006", id_profesional: 5, mentor: carla, valoracion: 5,
    comentario: "Flujo de registro muy claro y consistente con la guía de estilos.",
    criterios: [{ criterio: "usabilidad", puntaje: 5 }, { criterio: "accesibilidad", puntaje: 4 }],
    etiquetas: ["ux"], estado: "VISIBLE", fecha: ISODate("2026-10-19T00:00:00Z") },
  { _id: "FB011", id_proyecto: "PRY007", id_profesional: 7, mentor: andrea, valoracion: 4,
    comentario: "Agregar controles de calidad de datos antes de la carga.",
    criterios: [{ criterio: "calidad_datos", puntaje: 3 }],
    etiquetas: ["datos"], estado: "VISIBLE", fecha: ISODate("2026-11-05T00:00:00Z") },
  { _id: "FB012", id_proyecto: "PRY007", id_profesional: 7, mentor: luis, valoracion: 5,
    comentario: "Dimensiones bien normalizadas y nombres consistentes.",
    criterios: [{ criterio: "modelado", puntaje: 5 }],
    etiquetas: ["data_warehouse"], estado: "VISIBLE", fecha: ISODate("2026-11-15T00:00:00Z") },
  { _id: "FB013", id_proyecto: "PRY006", id_profesional: 5, mentor: carla, valoracion: 4,
    comentario: "Mejorar el contraste de los botones para cumplir accesibilidad.",
    criterios: [{ criterio: "accesibilidad", puntaje: 3 }],
    etiquetas: ["ux", "accesibilidad"], estado: "VISIBLE", fecha: ISODate("2026-11-20T00:00:00Z") }
]);


// 5. COMPROBACIÓN (debe mostrar 8 y 13)
print("portafolio_proyectos: " + db.portafolio_proyectos.countDocuments());
print("feedback_mentores:    " + db.feedback_mentores.countDocuments());

// 6. Prueba de la validación: este documento debe ser RECHAZADO ("Document failed validation")
// porque el estado "TERMINADO" no está en el enum y falta el campo obligatorio resumen_feedback
db.portafolio_proyectos.insertOne({
  _id: "PRY999",
  id_profesional: 1,
  profesional: { nombre_completo: "Lucas Andrés Torres Medina", especialidad: "Desarrollo backend" },
  titulo: "Proyecto inválido",
  estado: "TERMINADO",
  visibilidad: "PUBLICO",
  tecnologias: ["Python"],
  evidencias: [{ tipo: "REPOSITORIO", url: "https://github.com/ejemplo/invalido" }],
  fecha_creacion: new Date()
});
