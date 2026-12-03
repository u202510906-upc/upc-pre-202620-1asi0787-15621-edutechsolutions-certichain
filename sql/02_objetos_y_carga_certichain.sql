/* =====================================================================
   CertiChain Academy - EduTech Solutions
   Script 02: objetos programables, índices y carga de datos
   Motor: Microsoft SQL Server 2016 o superior
   Requisito previo: ejecutar el script DDL de la sección 4.3.1
   (CREATE DATABASE CertiChainAcademy y las 13 tablas).
   Ejecutar sobre la base recién creada y vacía.
   ===================================================================== */
USE CertiChainAcademy;
GO

/* ---------------------------------------------------------------------
   1. ÍNDICES DE APOYO (optimización de consultas frecuentes)
   --------------------------------------------------------------------- */
DROP INDEX IF EXISTS IX_Credencial_profesional ON Credencial;
CREATE NONCLUSTERED INDEX IX_Credencial_profesional
    ON Credencial (id_profesional) INCLUDE (estado, fecha_expiracion);

DROP INDEX IF EXISTS IX_Credencial_institucion ON Credencial;
CREATE NONCLUSTERED INDEX IX_Credencial_institucion
    ON Credencial (id_institucion) INCLUDE (estado);

DROP INDEX IF EXISTS IX_Credencial_estado_expiracion ON Credencial;
CREATE NONCLUSTERED INDEX IX_Credencial_estado_expiracion
    ON Credencial (estado, fecha_expiracion) INCLUDE (id_profesional, id_institucion, titulo);

DROP INDEX IF EXISTS IX_Detalle_Credencial_Habilidad_habilidad ON Detalle_Credencial_Habilidad;
CREATE NONCLUSTERED INDEX IX_Detalle_Credencial_Habilidad_habilidad
    ON Detalle_Credencial_Habilidad (id_habilidad, id_nivel);

DROP INDEX IF EXISTS IX_Solicitud_Verificacion_reclutador ON Solicitud_Verificacion;
CREATE NONCLUSTERED INDEX IX_Solicitud_Verificacion_reclutador
    ON Solicitud_Verificacion (id_reclutador)
    INCLUDE (estado_solicitud, resultado, fecha_solicitud, fecha_respuesta);

DROP INDEX IF EXISTS IX_Auditoria_Credencial_credencial ON Auditoria_Credencial;
CREATE NONCLUSTERED INDEX IX_Auditoria_Credencial_credencial
    ON Auditoria_Credencial (id_credencial, fecha_cambio);

DROP INDEX IF EXISTS IX_Reclutador_empresa ON Reclutador;
CREATE NONCLUSTERED INDEX IX_Reclutador_empresa
    ON Reclutador (id_empresa);
GO

/* ---------------------------------------------------------------------
   2. FUNCIÓN: vigencia de una credencial (RN04)
   Vigente = estado VERIFICADA y sin vencer.
   --------------------------------------------------------------------- */
CREATE OR ALTER FUNCTION dbo.fn_CredencialVigente (@id_credencial INT)
RETURNS BIT
AS
BEGIN
    DECLARE @vigente BIT = 0;

    IF EXISTS (SELECT 1
               FROM Credencial
               WHERE id_credencial = @id_credencial
                 AND estado = 'VERIFICADA'
                 AND (fecha_expiracion IS NULL
                      OR fecha_expiracion >= CAST(GETDATE() AS DATE)))
        SET @vigente = 1;

    RETURN @vigente;
END;
GO

/* ---------------------------------------------------------------------
   3. VISTA: verificación pública por código (RF08, RNF07)
   No expone documento, correo, teléfono ni dirección del profesional.
   --------------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_Verificacion_Publica
AS
SELECT c.codigo_verificacion,
       CONCAT(p.nombres, ' ', p.apellidos) AS titular,
       p.especialidad,
       ie.razon_social                      AS institucion_emisora,
       c.titulo                             AS credencial,
       c.tipo_credencial,
       c.fecha_emision,
       c.fecha_expiracion,
       c.estado,
       CASE WHEN dbo.fn_CredencialVigente(c.id_credencial) = 1
            THEN 'VIGENTE' ELSE 'NO VIGENTE' END AS vigencia,
       c.hash_documento
FROM Credencial c
JOIN Profesional p          ON p.id_profesional = c.id_profesional
JOIN Institucion_Emisora ie ON ie.id_institucion = c.id_institucion;
GO

/* ---------------------------------------------------------------------
   4. TRIGGERS
   4.1 Trigger de control: ciclo de vida de la credencial (RN02)
   --------------------------------------------------------------------- */
CREATE OR ALTER TRIGGER TR_Credencial_ControlEstado
ON Credencial
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Inserción: toda credencial nace en estado PENDIENTE
    IF NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF EXISTS (SELECT 1 FROM inserted WHERE estado <> 'PENDIENTE')
        BEGIN
            THROW 50001, 'RN02: toda credencial debe registrarse en estado PENDIENTE.', 1;
        END;
        RETURN;
    END;

    -- Actualización: solo transiciones permitidas
    IF UPDATE(estado)
    BEGIN
        IF EXISTS (SELECT 1
                   FROM inserted i
                   JOIN deleted d ON d.id_credencial = i.id_credencial
                   WHERE i.estado <> d.estado
                     AND NOT (   (d.estado = 'PENDIENTE'  AND i.estado IN ('VERIFICADA', 'REVOCADA', 'EXPIRADA'))
                              OR (d.estado = 'VERIFICADA' AND i.estado IN ('REVOCADA', 'EXPIRADA'))))
        BEGIN
            THROW 50002, 'RN02: transición de estado no permitida para la credencial.', 1;
        END;

        -- Solo se verifica si la institución emisora está ACREDITADA
        IF EXISTS (SELECT 1
                   FROM inserted i
                   JOIN deleted d              ON d.id_credencial = i.id_credencial
                   JOIN Institucion_Emisora ie ON ie.id_institucion = i.id_institucion
                   WHERE i.estado = 'VERIFICADA'
                     AND d.estado <> 'VERIFICADA'
                     AND ie.estado_acreditacion <> 'ACREDITADA')
        BEGIN
            THROW 50003, 'RF02: la institución emisora no está ACREDITADA; no se puede verificar la credencial.', 1;
        END;
    END;
END;
GO

/* 4.2 Trigger histórico: auditoría de estados (RF06, RN05) */
CREATE OR ALTER TRIGGER TR_Credencial_Auditoria
ON Credencial
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @usuario VARCHAR(60) =
        COALESCE(CAST(SESSION_CONTEXT(N'usuario') AS VARCHAR(60)), LEFT(SUSER_SNAME(), 60));
    DECLARE @motivo VARCHAR(250) = CAST(SESSION_CONTEXT(N'motivo') AS VARCHAR(250));

    INSERT INTO Auditoria_Credencial (id_credencial, estado_anterior, estado_nuevo,
                                      usuario_responsable, motivo)
    SELECT i.id_credencial,
           d.estado,
           i.estado,
           @usuario,
           CASE WHEN d.id_credencial IS NULL THEN 'Registro inicial de la credencial'
                ELSE @motivo END
    FROM inserted i
    LEFT JOIN deleted d ON d.id_credencial = i.id_credencial
    WHERE d.id_credencial IS NULL      -- inserción
       OR d.estado <> i.estado;        -- cambio de estado
END;
GO

/* 4.3 Trigger de control: auditoría inmutable (RNF04) */
CREATE OR ALTER TRIGGER TR_Auditoria_Credencial_Inmutable
ON Auditoria_Credencial
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50010, 'RNF04: los registros de auditoría no se pueden modificar ni eliminar.', 1;
END;
GO

/* El trigger de control se ejecuta antes que el histórico */
EXEC sp_settriggerorder @triggername = 'TR_Credencial_ControlEstado', @order = 'First', @stmttype = 'INSERT';
EXEC sp_settriggerorder @triggername = 'TR_Credencial_ControlEstado', @order = 'First', @stmttype = 'UPDATE';
GO

/* ---------------------------------------------------------------------
   5. CARGA DE DATOS
   --------------------------------------------------------------------- */
-- 5.1 Nivel_Dominio
SET IDENTITY_INSERT Nivel_Dominio ON;
INSERT INTO Nivel_Dominio (id_nivel, nombre, orden, descripcion) VALUES
(1, 'BASICO',     1, 'Conoce los fundamentos y resuelve tareas guiadas.'),
(2, 'INTERMEDIO', 2, 'Resuelve problemas habituales de forma autónoma.'),
(3, 'AVANZADO',   3, 'Diseña soluciones complejas y orienta a otros.'),
(4, 'EXPERTO',    4, 'Referente técnico; define estándares y buenas prácticas.');
SET IDENTITY_INSERT Nivel_Dominio OFF;
GO

-- 5.2 Habilidad_Tecnica
SET IDENTITY_INSERT Habilidad_Tecnica ON;
INSERT INTO Habilidad_Tecnica (id_habilidad, nombre, categoria, descripcion) VALUES
(1,  'SQL',              'BASE_DATOS',     'Consultas, modelado y programación en bases de datos relacionales.'),
(2,  'Python',           'PROGRAMACION',   'Programación en Python para backend, datos y automatización.'),
(3,  'AWS',              'CLOUD',          'Servicios de computación en la nube de Amazon Web Services.'),
(4,  'Docker',           'DEVOPS',         'Contenedores y empaquetado de aplicaciones.'),
(5,  'Pentesting',       'CIBERSEGURIDAD', 'Pruebas de penetración y análisis de vulnerabilidades.'),
(6,  'Power BI',         'CIENCIA_DATOS',  'Modelado y visualización de datos para negocio.'),
(7,  'React',            'PROGRAMACION',   'Desarrollo de interfaces web con React.'),
(8,  'Scrum',            'METODOLOGIA',    'Marco ágil para la gestión de proyectos.'),
(9,  'MongoDB',          'BASE_DATOS',     'Modelado y consultas en bases de datos documentales.'),
(10, 'Azure',            'CLOUD',          'Servicios de computación en la nube de Microsoft Azure.'),
(11, 'Machine Learning', 'CIENCIA_DATOS',  'Modelos predictivos y aprendizaje automático.'),
(12, 'Kubernetes',       'DEVOPS',         'Orquestación de contenedores.');
SET IDENTITY_INSERT Habilidad_Tecnica OFF;
GO

-- 5.3 Institucion_Emisora
SET IDENTITY_INSERT Institucion_Emisora ON;
INSERT INTO Institucion_Emisora (id_institucion, razon_social, identificador_fiscal, tipo_institucion,
                                 pais, sitio_web, correo_contacto, estado_acreditacion) VALUES
(1, 'Universidad Andina de Tecnología', '20512345671', 'UNIVERSIDAD',         'Perú', 'https://www.uandinatec.edu.pe', 'certificaciones@uandinatec.edu.pe', 'ACREDITADA'),
(2, 'Instituto Digital Andino',         '20498765432', 'INSTITUTO',           'Perú', 'https://www.idandino.edu.pe',   'validaciones@idandino.edu.pe',      'ACREDITADA'),
(3, 'CodeCamp Lima',                    '20601234567', 'BOOTCAMP',            'Perú', 'https://www.codecamplima.pe',   'constancias@codecamplima.pe',       'ACREDITADA'),
(4, 'Academia Cloud Perú',              '20605432189', 'ACADEMIA',            'Perú', 'https://www.academiacloud.pe',  'registro@academiacloud.pe',         'ACREDITADA'),
(5, 'TechCert Global S.A.C.',           '20609876543', 'EMPRESA_TECNOLOGICA', 'Perú', 'https://www.techcertglobal.com','soporte@techcertglobal.com',        'SUSPENDIDA');
SET IDENTITY_INSERT Institucion_Emisora OFF;
GO

-- 5.4 Empresa
SET IDENTITY_INSERT Empresa ON;
INSERT INTO Empresa (id_empresa, razon_social, identificador_fiscal, sector, pais,
                     plan_suscripcion, fecha_inicio_plan, fecha_fin_plan) VALUES
(1, 'FinPay Perú S.A.C.',             '20556677881', 'Fintech',        'Perú', 'PREMIUM',  '2026-01-01', '2026-12-31'),
(2, 'SoftAndes S.A.C.',               '20556677882', 'Software',       'Perú', 'ESTANDAR', '2026-03-01', '2027-02-28'),
(3, 'RetailNova S.A.',                '20556677883', 'Retail digital', 'Perú', 'GRATUITO', '2026-06-15', NULL),
(4, 'Consultora TI Horizonte S.A.C.', '20556677884', 'Consultoría TI', 'Perú', 'ESTANDAR', '2026-04-01', '2027-03-31');
SET IDENTITY_INSERT Empresa OFF;
GO

-- 5.5 Reclutador
SET IDENTITY_INSERT Reclutador ON;
INSERT INTO Reclutador (id_reclutador, id_empresa, nombres, apellidos, correo, telefono, cargo) VALUES
(1, 1, 'Mariana Elena',  'Gutiérrez Soto',   'mariana.gutierrez@finpay.pe', '987111222', 'Analista de talento'),
(2, 1, 'Renzo Alonso',   'Paredes Lima',     'renzo.paredes@finpay.pe',     NULL,        'Líder técnico'),
(3, 2, 'Claudia Patricia','Ríos Benavides',  'claudia.rios@softandes.pe',   '987333444', 'Reclutadora TI'),
(4, 2, 'Diego Armando',  'Salinas Cruz',     'diego.salinas@softandes.pe',  NULL,        'Jefe de talento'),
(5, 3, 'Fiorella',       'Campos Núñez',     'fiorella.campos@retailnova.pe','987555666','Analista de selección'),
(6, 4, 'Martín José',    'Huerta Valdivia',  'martin.huerta@horizonte.pe',  '987777888', 'Consultor de selección');
SET IDENTITY_INSERT Reclutador OFF;
GO

-- 5.6 Profesional
SET IDENTITY_INSERT Profesional ON;
INSERT INTO Profesional (id_profesional, nombres, apellidos, tipo_documento, numero_documento, correo,
                         telefono, pais, ciudad, especialidad, url_linkedin) VALUES
(1, 'Lucas Andrés',      'Torres Medina',   'DNI',       '72845613',  'lucas.torres@correo.pe',     '987654321', 'Perú',     'Lima',     'Desarrollo backend',  'https://www.linkedin.com/in/lucastorres'),
(2, 'Valeria Sofía',     'Quispe Huamán',   'DNI',       '70123456',  'valeria.quispe@correo.pe',   '912345678', 'Perú',     'Arequipa', 'Ciencia de datos',    'https://www.linkedin.com/in/valeriaquispe'),
(3, 'Mateo Rafael',      'Chávez Ríos',     'DNI',       '74561238',  'mateo.chavez@correo.pe',     NULL,        'Perú',     'Lima',     'Cloud computing',     NULL),
(4, 'Camila Fernanda',   'Rojas Salazar',   'DNI',       '71239874',  'camila.rojas@correo.pe',     '945612378', 'Perú',     'Trujillo', 'Ciberseguridad',      'https://www.linkedin.com/in/camilarojas'),
(5, 'Sebastián Ignacio', 'Flores Paredes',  'DNI',       '73456129',  'sebastian.flores@correo.pe', '956123478', 'Perú',     'Lima',     'Desarrollo frontend', NULL),
(6, 'Daniela Alejandra', 'Vargas León',     'PASAPORTE', 'AV1234567', 'daniela.vargas@correo.co',   NULL,        'Colombia', 'Bogotá',   'DevOps',              NULL),
(7, 'Joaquín Esteban',   'Ramos Castillo',  'DNI',       '75896314',  'joaquin.ramos@correo.pe',    '923456781', 'Perú',     'Lima',     'Ingeniería de datos', 'https://www.linkedin.com/in/joaquinramos'),
(8, 'Ana Lucía',         'Mendoza Cáceres', 'CE',        '001234567', 'ana.mendoza@correo.pe',      NULL,        'Perú',     'Cusco',    'Desarrollo backend',  NULL);
SET IDENTITY_INSERT Profesional OFF;
GO

-- 5.7 Ruta_Aprendizaje
SET IDENTITY_INSERT Ruta_Aprendizaje ON;
INSERT INTO Ruta_Aprendizaje (id_ruta, nombre, perfil_objetivo, descripcion,
                              duracion_estimada_semanas, fecha_creacion) VALUES
(1, 'Ruta Data Engineer Junior',          'Data Engineer',              'Bases de datos, programación y nube para ingeniería de datos.', 24, '2026-03-01'),
(2, 'Ruta Cloud Architect Associate',     'Cloud Architect',            'Diseño de infraestructura en la nube y contenedores.',          20, '2026-03-15'),
(3, 'Ruta Especialista en Ciberseguridad','Analista de Ciberseguridad', 'Pruebas de penetración y seguridad en la nube.',                 28, '2026-04-01'),
(4, 'Ruta Desarrollador Full Stack',      'Desarrollador Full Stack',   'Frontend, backend, contenedores y trabajo ágil.',               26, '2026-04-15');
SET IDENTITY_INSERT Ruta_Aprendizaje OFF;
GO

-- 5.8 Paso_Ruta (id_nivel_requerido: 1 BASICO, 2 INTERMEDIO, 3 AVANZADO)
SET IDENTITY_INSERT Paso_Ruta ON;
INSERT INTO Paso_Ruta (id_paso, id_ruta, id_habilidad, id_nivel_requerido, orden, descripcion) VALUES
(1,  1, 1,  2, 1, 'Modelado relacional y consultas SQL.'),
(2,  1, 2,  2, 2, 'Programación de procesos ETL en Python.'),
(3,  1, 9,  1, 3, 'Fundamentos de bases de datos documentales.'),
(4,  1, 3,  1, 4, 'Servicios básicos de almacenamiento en AWS.'),
(5,  2, 3,  3, 1, 'Arquitectura de soluciones en AWS.'),
(6,  2, 4,  2, 2, 'Construcción y publicación de imágenes Docker.'),
(7,  2, 12, 2, 3, 'Despliegue de aplicaciones en Kubernetes.'),
(8,  2, 10, 1, 4, 'Fundamentos de Microsoft Azure.'),
(9,  3, 5,  3, 1, 'Pruebas de penetración en aplicaciones web.'),
(10, 3, 2,  1, 2, 'Automatización de tareas de seguridad con Python.'),
(11, 3, 3,  2, 3, 'Seguridad de servicios en la nube.'),
(12, 4, 7,  2, 1, 'Interfaces web con React.'),
(13, 4, 1,  2, 2, 'Persistencia de datos con SQL.'),
(14, 4, 4,  1, 3, 'Contenedores para despliegue.'),
(15, 4, 8,  1, 4, 'Trabajo ágil con Scrum.');
SET IDENTITY_INSERT Paso_Ruta OFF;
GO

-- 5.9 Credencial (todas nacen PENDIENTE; el trigger registra la auditoría inicial)
EXEC sp_set_session_context @key = N'usuario', @value = 'carga_inicial';
SET IDENTITY_INSERT Credencial ON;
INSERT INTO Credencial (id_credencial, id_profesional, id_institucion, titulo, tipo_credencial,
                        codigo_verificacion, hash_documento, url_documento, horas_academicas,
                        fecha_emision, fecha_expiracion) VALUES
(1,  1, 1, 'Diplomado en Bases de Datos Relacionales', 'CERTIFICACION',       'CCA-2025-0001', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0001'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0001.pdf', 120, '2025-03-10', NULL),
(2,  1, 3, 'Bootcamp Backend con Python',              'CONSTANCIA_BOOTCAMP', 'CCA-2025-0002', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0002'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0002.pdf', 240, '2025-06-20', NULL),
(3,  1, 4, 'Cloud Practitioner Essentials',            'MICROCREDENCIAL',     'CCA-2024-0003', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2024-0003'), 2), 'https://docs.certichain.pe/cred/CCA-2024-0003.pdf', 40,  '2024-11-05', DATEADD(DAY, 20, CAST(GETDATE() AS DATE))),
(4,  2, 1, 'Especialización en Ciencia de Datos',      'CERTIFICACION',       'CCA-2025-0004', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0004'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0004.pdf', 160, '2025-02-01', NULL),
(5,  2, 2, 'Modelado de Datos NoSQL con MongoDB',      'MICROCREDENCIAL',     'CCA-2025-0005', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0005'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0005.pdf', 36,  '2025-08-15', '2027-08-15'),
(6,  3, 4, 'Arquitecto Cloud Associate',               'CERTIFICACION',       'CCA-2024-0006', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2024-0006'), 2), 'https://docs.certichain.pe/cred/CCA-2024-0006.pdf', 80,  '2024-09-01', DATEADD(DAY, 45, CAST(GETDATE() AS DATE))),
(7,  3, 3, 'Bootcamp DevOps y Contenedores',           'CONSTANCIA_BOOTCAMP', 'CCA-2025-0007', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0007'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0007.pdf', 200, '2025-04-12', NULL),
(8,  4, 2, 'Hacking Ético y Pentesting',               'CERTIFICACION',       'CCA-2023-0008', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2023-0008'), 2), 'https://docs.certichain.pe/cred/CCA-2023-0008.pdf', 96,  '2023-05-20', '2025-05-20'),
(9,  4, 1, 'Seguridad en la Nube',                     'MICROCREDENCIAL',     'CCA-2025-0009', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0009'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0009.pdf', 48,  '2025-07-01', '2027-07-01'),
(10, 5, 3, 'Bootcamp Frontend con React',              'CONSTANCIA_BOOTCAMP', 'CCA-2025-0010', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0010'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0010.pdf', 220, '2025-01-25', NULL),
(11, 5, 5, 'Insignia Scrum Fundamentals',              'INSIGNIA',            'CCA-2025-0011', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0011'), 2), NULL,                                               NULL,'2025-03-03', NULL),
(12, 6, 4, 'Kubernetes Administrator',                 'CERTIFICACION',       'CCA-2025-0012', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0012'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0012.pdf', 60,  '2025-10-10', '2027-10-10'),
(13, 6, 2, 'Fundamentos de Azure',                     'INSIGNIA',            'CCA-2025-0013', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0013'), 2), NULL,                                               16,  '2025-05-05', '2026-05-05'),
(14, 7, 1, 'Ingeniería de Datos con SQL y Python',     'CERTIFICACION',       'CCA-2025-0014', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0014'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0014.pdf', 140, '2025-09-01', NULL),
(15, 7, 4, 'AWS Data Analytics',                       'MICROCREDENCIAL',     'CCA-2025-0015', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0015'), 2), 'https://docs.certichain.pe/cred/CCA-2025-0015.pdf', 40,  '2025-11-11', DATEADD(DAY, 75, CAST(GETDATE() AS DATE))),
(16, 8, 5, 'Taller de React Avanzado',                 'INSIGNIA',            'CCA-2025-0016', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2025-0016'), 2), NULL,                                               NULL,'2025-02-14', NULL),
(17, 8, 1, 'Fundamentos de Programación en Python',    'MICROCREDENCIAL',     'CCA-2026-0017', CONVERT(CHAR(64), HASHBYTES('SHA2_256', 'CCA-2026-0017'), 2), 'https://docs.certichain.pe/cred/CCA-2026-0017.pdf', 32,  '2026-10-01', NULL);
SET IDENTITY_INSERT Credencial OFF;
GO

-- 5.10 Detalle_Credencial_Habilidad (id_nivel: 1 BASICO ... 4 EXPERTO)
INSERT INTO Detalle_Credencial_Habilidad (id_credencial, id_habilidad, id_nivel) VALUES
(1, 1, 3),
(2, 2, 2), (2, 4, 1),
(3, 3, 1),
(4, 2, 3), (4, 11, 2), (4, 6, 2),
(5, 9, 2), (5, 1, 2),
(6, 3, 3), (6, 10, 1),
(7, 4, 2), (7, 12, 2),
(8, 5, 3),
(9, 3, 2), (9, 5, 2),
(10, 7, 2), (10, 8, 1),
(11, 8, 1),
(12, 12, 3), (12, 4, 3),
(13, 10, 1),
(14, 1, 3), (14, 2, 2), (14, 9, 1),
(15, 3, 2),
(16, 7, 3),
(17, 2, 1);
GO

-- 5.11 Cambios de estado (los triggers validan la transición y registran la auditoría)
EXEC sp_set_session_context @key = N'usuario', @value = 'validador_institucional';
EXEC sp_set_session_context @key = N'motivo',  @value = 'Validada contra el registro oficial de la institución emisora';
UPDATE Credencial SET estado = 'VERIFICADA'
WHERE id_credencial IN (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 14, 15);

EXEC sp_set_session_context @key = N'usuario', @value = 'proceso_vencimientos';
EXEC sp_set_session_context @key = N'motivo',  @value = 'Fecha de expiración alcanzada';
UPDATE Credencial SET estado = 'EXPIRADA'
WHERE id_credencial IN (8, 13);

EXEC sp_set_session_context @key = N'usuario', @value = 'admin_techcert';
EXEC sp_set_session_context @key = N'motivo',  @value = 'Documento adulterado reportado por la institución emisora';
UPDATE Credencial SET estado = 'REVOCADA'
WHERE id_credencial IN (11, 16);

EXEC sp_set_session_context @key = N'usuario', @value = NULL;
EXEC sp_set_session_context @key = N'motivo',  @value = NULL;
GO

-- 5.12 Inscripcion_Ruta
SET IDENTITY_INSERT Inscripcion_Ruta ON;
INSERT INTO Inscripcion_Ruta (id_inscripcion, id_profesional, id_ruta, fecha_inscripcion, estado, fecha_fin) VALUES
(1, 1, 4, '2026-08-01', 'ACTIVA',     NULL),
(2, 1, 1, '2026-09-15', 'ACTIVA',     NULL),
(3, 2, 1, '2026-08-20', 'ACTIVA',     NULL),
(4, 3, 2, '2026-07-10', 'ACTIVA',     NULL),
(5, 4, 3, '2026-08-05', 'ACTIVA',     NULL),
(6, 5, 4, '2026-09-01', 'ACTIVA',     NULL),
(7, 7, 1, '2026-06-01', 'COMPLETADA', '2026-11-20'),
(8, 6, 2, '2026-05-15', 'ABANDONADA', '2026-08-30'),
(9, 8, 3, '2026-10-10', 'ACTIVA',     NULL);
SET IDENTITY_INSERT Inscripcion_Ruta OFF;
GO

-- 5.13 Solicitud_Verificacion
SET IDENTITY_INSERT Solicitud_Verificacion ON;
INSERT INTO Solicitud_Verificacion (id_solicitud, id_credencial, id_reclutador, fecha_solicitud, motivo,
                                    estado_solicitud, resultado, fecha_respuesta, observacion) VALUES
(1,  1,  1, '2026-09-02 09:00', 'Proceso: Desarrollador Backend Sr.', 'ATENDIDA',  'VALIDA',    '2026-09-02 15:00', 'Credencial verificada y vigente'),
(2,  4,  1, '2026-09-10 10:00', 'Proceso: Científico de Datos',       'ATENDIDA',  'VALIDA',    '2026-09-11 10:00', 'Credencial verificada y vigente'),
(3,  11, 2, '2026-09-15 08:30', 'Proceso: Scrum Master',              'ATENDIDA',  'NO_VALIDA', '2026-09-15 12:30', 'Credencial revocada por la institución emisora'),
(4,  6,  3, '2026-09-20 11:00', 'Proceso: Arquitecto Cloud',          'ATENDIDA',  'VALIDA',    '2026-09-20 17:00', 'Credencial verificada y vigente'),
(5,  8,  3, '2026-10-01 09:00', 'Proceso: Analista de Seguridad',     'ATENDIDA',  'NO_VALIDA', '2026-10-02 09:00', 'Credencial expirada'),
(6,  10, 4, '2026-10-05 14:00', 'Proceso: Desarrollador Frontend',    'ATENDIDA',  'VALIDA',    '2026-10-05 16:00', 'Credencial verificada y vigente'),
(7,  16, 4, '2026-10-12 10:00', 'Proceso: Desarrollador Frontend Sr.','ATENDIDA',  'NO_VALIDA', '2026-10-12 18:00', 'Credencial revocada por la institución emisora'),
(8,  14, 5, '2026-10-20 09:00', 'Proceso: Ingeniero de Datos',        'ATENDIDA',  'VALIDA',    '2026-10-20 12:00', 'Credencial verificada y vigente'),
(9,  12, 6, '2026-11-03 10:00', 'Proceso: Especialista DevOps',       'PENDIENTE', NULL,        NULL,               NULL),
(10, 7,  2, '2026-11-10 15:00', 'Proceso: Ingeniero DevOps',          'PENDIENTE', NULL,        NULL,               NULL),
(11, 9,  1, '2026-11-12 09:00', 'Proceso: Analista de Seguridad Cloud','ATENDIDA', 'VALIDA',    '2026-11-12 21:00', 'Credencial verificada y vigente'),
(12, 5,  3, '2026-11-20 16:00', 'Proceso: Ingeniero de Datos NoSQL',  'PENDIENTE', NULL,        NULL,               NULL);
SET IDENTITY_INSERT Solicitud_Verificacion OFF;
GO

/* ---------------------------------------------------------------------
   6. COMPROBACIÓN DE LA CARGA
   --------------------------------------------------------------------- */
SELECT 'Profesional' AS tabla, COUNT(*) AS filas FROM Profesional
UNION ALL SELECT 'Institucion_Emisora', COUNT(*) FROM Institucion_Emisora
UNION ALL SELECT 'Empresa', COUNT(*) FROM Empresa
UNION ALL SELECT 'Reclutador', COUNT(*) FROM Reclutador
UNION ALL SELECT 'Habilidad_Tecnica', COUNT(*) FROM Habilidad_Tecnica
UNION ALL SELECT 'Nivel_Dominio', COUNT(*) FROM Nivel_Dominio
UNION ALL SELECT 'Credencial', COUNT(*) FROM Credencial
UNION ALL SELECT 'Detalle_Credencial_Habilidad', COUNT(*) FROM Detalle_Credencial_Habilidad
UNION ALL SELECT 'Auditoria_Credencial', COUNT(*) FROM Auditoria_Credencial
UNION ALL SELECT 'Solicitud_Verificacion', COUNT(*) FROM Solicitud_Verificacion
UNION ALL SELECT 'Ruta_Aprendizaje', COUNT(*) FROM Ruta_Aprendizaje
UNION ALL SELECT 'Paso_Ruta', COUNT(*) FROM Paso_Ruta
UNION ALL SELECT 'Inscripcion_Ruta', COUNT(*) FROM Inscripcion_Ruta;
GO

/* Prueba del trigger de control (debe fallar con el error 50002):
   UPDATE Credencial SET estado = 'VERIFICADA' WHERE id_credencial = 11;
   Prueba de auditoría inmutable (debe fallar con el error 50010):
   DELETE FROM Auditoria_Credencial WHERE id_auditoria = 1;              */
