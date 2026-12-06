/* =====================================================================
   CertiChain Academy - EduTech Solutions
   Script 01: creación de la base de datos y de las 13 tablas (sección 4.3.1)
   Motor: Microsoft SQL Server 2016 o superior (SSMS)
   Orden de ejecución: 01 -> 02 -> 03
   ===================================================================== */

/* 0. REINICIO: si la base ya existe, se elimina para empezar desde cero
      (permite repetir la demostración; cierra las conexiones abiertas a la base) */
USE master;
GO
IF DB_ID('CertiChainAcademy') IS NOT NULL
BEGIN
    ALTER DATABASE CertiChainAcademy SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE CertiChainAcademy;
END;
GO

--BD DEL NEGOCIO
CREATE DATABASE CertiChainAcademy
GO
USE CertiChainAcademy;
GO

CREATE TABLE Profesional (
    id_profesional   INT IDENTITY(1,1) NOT NULL,
    nombres          VARCHAR(80)  NOT NULL,
    apellidos        VARCHAR(80)  NOT NULL,
    tipo_documento   VARCHAR(10)  NOT NULL,
    numero_documento VARCHAR(15)  NOT NULL,
    correo           VARCHAR(120) NOT NULL,
    telefono         VARCHAR(20)  NULL,
    pais             VARCHAR(60)  NOT NULL,
    ciudad           VARCHAR(60)  NULL,
    especialidad     VARCHAR(80)  NOT NULL,
    url_linkedin     VARCHAR(200) NULL,
    fecha_registro   DATETIME     NOT NULL CONSTRAINT DF_Profesional_fecha_registro DEFAULT GETDATE(),
    estado           VARCHAR(10)  NOT NULL CONSTRAINT DF_Profesional_estado DEFAULT 'ACTIVO',
    CONSTRAINT PK_Profesional PRIMARY KEY (id_profesional),
    CONSTRAINT UQ_Profesional_documento UNIQUE (tipo_documento, numero_documento),
    CONSTRAINT UQ_Profesional_correo UNIQUE (correo),
    CONSTRAINT CK_Profesional_tipo_documento CHECK (tipo_documento IN ('DNI','CE','PASAPORTE')),
    CONSTRAINT CK_Profesional_estado CHECK (estado IN ('ACTIVO','INACTIVO'))
);
GO

CREATE TABLE Institucion_Emisora (
    id_institucion       INT IDENTITY(1,1) NOT NULL,
    razon_social         VARCHAR(150) NOT NULL,
    identificador_fiscal VARCHAR(20)  NOT NULL,
    tipo_institucion     VARCHAR(25)  NOT NULL,
    pais                 VARCHAR(60)  NOT NULL,
    sitio_web            VARCHAR(200) NULL,
    correo_contacto      VARCHAR(120) NOT NULL,
    estado_acreditacion  VARCHAR(15)  NOT NULL CONSTRAINT DF_Institucion_Emisora_estado_acreditacion DEFAULT 'EN_REVISION',
    fecha_registro       DATETIME     NOT NULL CONSTRAINT DF_Institucion_Emisora_fecha_registro DEFAULT GETDATE(),
    CONSTRAINT PK_Institucion_Emisora PRIMARY KEY (id_institucion),
    CONSTRAINT UQ_Institucion_Emisora_identificador_fiscal UNIQUE (identificador_fiscal),
    CONSTRAINT CK_Institucion_Emisora_tipo CHECK (tipo_institucion IN
        ('UNIVERSIDAD','INSTITUTO','BOOTCAMP','ACADEMIA','EMPRESA_TECNOLOGICA')),
    CONSTRAINT CK_Institucion_Emisora_acreditacion CHECK (estado_acreditacion IN
        ('ACREDITADA','EN_REVISION','SUSPENDIDA'))
);
GO

CREATE TABLE Empresa (
    id_empresa           INT IDENTITY(1,1) NOT NULL,
    razon_social         VARCHAR(150) NOT NULL,
    identificador_fiscal VARCHAR(20)  NOT NULL,
    sector               VARCHAR(60)  NOT NULL,
    pais                 VARCHAR(60)  NOT NULL,
    plan_suscripcion     VARCHAR(10)  NOT NULL CONSTRAINT DF_Empresa_plan_suscripcion DEFAULT 'GRATUITO',
    fecha_inicio_plan    DATE         NOT NULL,
    fecha_fin_plan       DATE         NULL,
    estado               VARCHAR(10)  NOT NULL CONSTRAINT DF_Empresa_estado DEFAULT 'ACTIVA',
    CONSTRAINT PK_Empresa PRIMARY KEY (id_empresa),
    CONSTRAINT UQ_Empresa_identificador_fiscal UNIQUE (identificador_fiscal),
    CONSTRAINT CK_Empresa_plan CHECK (plan_suscripcion IN ('GRATUITO','ESTANDAR','PREMIUM')),
    CONSTRAINT CK_Empresa_fechas_plan CHECK (fecha_fin_plan IS NULL OR fecha_fin_plan > fecha_inicio_plan),
    CONSTRAINT CK_Empresa_estado CHECK (estado IN ('ACTIVA','INACTIVA'))
);
GO

CREATE TABLE Reclutador (
    id_reclutador  INT IDENTITY(1,1) NOT NULL,
    id_empresa     INT          NOT NULL,
    nombres        VARCHAR(80)  NOT NULL,
    apellidos      VARCHAR(80)  NOT NULL,
    correo         VARCHAR(120) NOT NULL,
    telefono       VARCHAR(20)  NULL,
    cargo          VARCHAR(80)  NOT NULL,
    fecha_registro DATETIME     NOT NULL CONSTRAINT DF_Reclutador_fecha_registro DEFAULT GETDATE(),
    estado         VARCHAR(10)  NOT NULL CONSTRAINT DF_Reclutador_estado DEFAULT 'ACTIVO',
    CONSTRAINT PK_Reclutador PRIMARY KEY (id_reclutador),
    CONSTRAINT UQ_Reclutador_correo UNIQUE (correo),
    CONSTRAINT FK_Reclutador_Empresa FOREIGN KEY (id_empresa) REFERENCES Empresa(id_empresa),
    CONSTRAINT CK_Reclutador_estado CHECK (estado IN ('ACTIVO','INACTIVO'))
);
GO

CREATE TABLE Habilidad_Tecnica (
    id_habilidad INT IDENTITY(1,1) NOT NULL,
    nombre       VARCHAR(80)  NOT NULL,
    categoria    VARCHAR(40)  NOT NULL,
    descripcion  VARCHAR(300) NULL,
    estado       VARCHAR(10)  NOT NULL CONSTRAINT DF_Habilidad_Tecnica_estado DEFAULT 'ACTIVA',
    CONSTRAINT PK_Habilidad_Tecnica PRIMARY KEY (id_habilidad),
    CONSTRAINT UQ_Habilidad_Tecnica_nombre UNIQUE (nombre),
    CONSTRAINT CK_Habilidad_Tecnica_categoria CHECK (categoria IN
        ('PROGRAMACION','BASE_DATOS','CLOUD','CIBERSEGURIDAD','CIENCIA_DATOS','DEVOPS','METODOLOGIA')),
    CONSTRAINT CK_Habilidad_Tecnica_estado CHECK (estado IN ('ACTIVA','INACTIVA'))
);
GO

CREATE TABLE Nivel_Dominio (
    id_nivel    INT IDENTITY(1,1) NOT NULL,
    nombre      VARCHAR(20)  NOT NULL,
    orden       INT          NOT NULL,
    descripcion VARCHAR(200) NULL,
    CONSTRAINT PK_Nivel_Dominio PRIMARY KEY (id_nivel),
    CONSTRAINT UQ_Nivel_Dominio_nombre UNIQUE (nombre),
    CONSTRAINT UQ_Nivel_Dominio_orden UNIQUE (orden),
    CONSTRAINT CK_Nivel_Dominio_orden CHECK (orden > 0)
);
GO

CREATE TABLE Ruta_Aprendizaje (
    id_ruta                   INT IDENTITY(1,1) NOT NULL,
    nombre                    VARCHAR(100) NOT NULL,
    perfil_objetivo           VARCHAR(80)  NOT NULL,
    descripcion               VARCHAR(400) NULL,
    duracion_estimada_semanas INT          NULL,
    estado                    VARCHAR(10)  NOT NULL CONSTRAINT DF_Ruta_Aprendizaje_estado DEFAULT 'ACTIVA',
    fecha_creacion            DATE         NOT NULL CONSTRAINT DF_Ruta_Aprendizaje_fecha_creacion DEFAULT GETDATE(),
    CONSTRAINT PK_Ruta_Aprendizaje PRIMARY KEY (id_ruta),
    CONSTRAINT UQ_Ruta_Aprendizaje_nombre UNIQUE (nombre),
    CONSTRAINT CK_Ruta_Aprendizaje_duracion CHECK (duracion_estimada_semanas IS NULL OR duracion_estimada_semanas > 0),
    CONSTRAINT CK_Ruta_Aprendizaje_estado CHECK (estado IN ('ACTIVA','INACTIVA'))
);
GO

CREATE TABLE Credencial (
    id_credencial       INT IDENTITY(1,1) NOT NULL,
    id_profesional      INT          NOT NULL,
    id_institucion      INT          NOT NULL,
    titulo              VARCHAR(150) NOT NULL,
    tipo_credencial     VARCHAR(25)  NOT NULL,
    codigo_verificacion VARCHAR(20)  NOT NULL,
    hash_documento      CHAR(64)     NOT NULL,
    url_documento       VARCHAR(250) NULL,
    horas_academicas    INT          NULL,
    fecha_emision       DATE         NOT NULL,
    fecha_expiracion    DATE         NULL,
    estado              VARCHAR(12)  NOT NULL CONSTRAINT DF_Credencial_estado DEFAULT 'PENDIENTE',
    fecha_registro      DATETIME     NOT NULL CONSTRAINT DF_Credencial_fecha_registro DEFAULT GETDATE(),
    CONSTRAINT PK_Credencial PRIMARY KEY (id_credencial),
    CONSTRAINT UQ_Credencial_codigo_verificacion UNIQUE (codigo_verificacion),
    CONSTRAINT UQ_Credencial_hash_documento UNIQUE (hash_documento),
    CONSTRAINT FK_Credencial_Profesional FOREIGN KEY (id_profesional) REFERENCES Profesional(id_profesional),
    CONSTRAINT FK_Credencial_Institucion_Emisora FOREIGN KEY (id_institucion) REFERENCES Institucion_Emisora(id_institucion),
    CONSTRAINT CK_Credencial_tipo CHECK (tipo_credencial IN
        ('CERTIFICACION','MICROCREDENCIAL','INSIGNIA','CONSTANCIA_BOOTCAMP')),
    CONSTRAINT CK_Credencial_horas CHECK (horas_academicas IS NULL OR horas_academicas > 0),
    CONSTRAINT CK_Credencial_fechas CHECK (fecha_expiracion IS NULL OR fecha_expiracion > fecha_emision),
    CONSTRAINT CK_Credencial_estado CHECK (estado IN ('PENDIENTE','VERIFICADA','REVOCADA','EXPIRADA'))
);
GO

CREATE TABLE Detalle_Credencial_Habilidad (
    id_credencial INT NOT NULL,
    id_habilidad  INT NOT NULL,
    id_nivel      INT NOT NULL,
    CONSTRAINT PK_Detalle_Credencial_Habilidad PRIMARY KEY (id_credencial, id_habilidad),
    CONSTRAINT FK_Detalle_Credencial_Habilidad_Credencial FOREIGN KEY (id_credencial) REFERENCES Credencial(id_credencial),
    CONSTRAINT FK_Detalle_Credencial_Habilidad_Habilidad_Tecnica FOREIGN KEY (id_habilidad) REFERENCES Habilidad_Tecnica(id_habilidad),
    CONSTRAINT FK_Detalle_Credencial_Habilidad_Nivel_Dominio FOREIGN KEY (id_nivel) REFERENCES Nivel_Dominio(id_nivel)
);
GO

CREATE TABLE Auditoria_Credencial (
    id_auditoria        INT IDENTITY(1,1) NOT NULL,
    id_credencial       INT          NOT NULL,
    estado_anterior     VARCHAR(12)  NULL,
    estado_nuevo        VARCHAR(12)  NOT NULL,
    fecha_cambio        DATETIME     NOT NULL CONSTRAINT DF_Auditoria_Credencial_fecha_cambio DEFAULT GETDATE(),
    usuario_responsable VARCHAR(60)  NOT NULL,
    motivo              VARCHAR(250) NULL,
    CONSTRAINT PK_Auditoria_Credencial PRIMARY KEY (id_auditoria),
    CONSTRAINT FK_Auditoria_Credencial_Credencial FOREIGN KEY (id_credencial) REFERENCES Credencial(id_credencial),
    CONSTRAINT CK_Auditoria_Credencial_estado_anterior CHECK (estado_anterior IS NULL OR estado_anterior IN
        ('PENDIENTE','VERIFICADA','REVOCADA','EXPIRADA')),
    CONSTRAINT CK_Auditoria_Credencial_estado_nuevo CHECK (estado_nuevo IN
        ('PENDIENTE','VERIFICADA','REVOCADA','EXPIRADA'))
);
GO

CREATE TABLE Solicitud_Verificacion (
    id_solicitud     INT IDENTITY(1,1) NOT NULL,
    id_credencial    INT          NOT NULL,
    id_reclutador    INT          NOT NULL,
    fecha_solicitud  DATETIME     NOT NULL CONSTRAINT DF_Solicitud_Verificacion_fecha_solicitud DEFAULT GETDATE(),
    motivo           VARCHAR(200) NULL,
    estado_solicitud VARCHAR(10)  NOT NULL CONSTRAINT DF_Solicitud_Verificacion_estado_solicitud DEFAULT 'PENDIENTE',
    resultado        VARCHAR(10)  NULL,
    fecha_respuesta  DATETIME     NULL,
    observacion      VARCHAR(250) NULL,
    CONSTRAINT PK_Solicitud_Verificacion PRIMARY KEY (id_solicitud),
    CONSTRAINT FK_Solicitud_Verificacion_Credencial FOREIGN KEY (id_credencial) REFERENCES Credencial(id_credencial),
    CONSTRAINT FK_Solicitud_Verificacion_Reclutador FOREIGN KEY (id_reclutador) REFERENCES Reclutador(id_reclutador),
    CONSTRAINT CK_Solicitud_Verificacion_estado CHECK (estado_solicitud IN ('PENDIENTE','ATENDIDA')),
    CONSTRAINT CK_Solicitud_Verificacion_resultado CHECK (resultado IS NULL OR resultado IN ('VALIDA','NO_VALIDA')),
    CONSTRAINT CK_Solicitud_Verificacion_fecha_respuesta CHECK (fecha_respuesta IS NULL OR fecha_respuesta >= fecha_solicitud),
    CONSTRAINT CK_Solicitud_Verificacion_atendida CHECK (estado_solicitud <> 'ATENDIDA' OR (resultado IS NOT NULL AND fecha_respuesta IS NOT NULL))
);
GO

CREATE TABLE Paso_Ruta (
    id_paso            INT IDENTITY(1,1) NOT NULL,
    id_ruta            INT          NOT NULL,
    id_habilidad       INT          NOT NULL,
    id_nivel_requerido INT          NOT NULL,
    orden              INT          NOT NULL,
    descripcion        VARCHAR(250) NULL,
    CONSTRAINT PK_Paso_Ruta PRIMARY KEY (id_paso),
    CONSTRAINT UQ_Paso_Ruta_ruta_habilidad UNIQUE (id_ruta, id_habilidad),
    CONSTRAINT UQ_Paso_Ruta_ruta_orden UNIQUE (id_ruta, orden),
    CONSTRAINT FK_Paso_Ruta_Ruta_Aprendizaje FOREIGN KEY (id_ruta) REFERENCES Ruta_Aprendizaje(id_ruta),
    CONSTRAINT FK_Paso_Ruta_Habilidad_Tecnica FOREIGN KEY (id_habilidad) REFERENCES Habilidad_Tecnica(id_habilidad),
    CONSTRAINT FK_Paso_Ruta_Nivel_Dominio FOREIGN KEY (id_nivel_requerido) REFERENCES Nivel_Dominio(id_nivel),
    CONSTRAINT CK_Paso_Ruta_orden CHECK (orden > 0)
);
GO

CREATE TABLE Inscripcion_Ruta (
    id_inscripcion    INT IDENTITY(1,1) NOT NULL,
    id_profesional    INT         NOT NULL,
    id_ruta           INT         NOT NULL,
    fecha_inscripcion DATE        NOT NULL CONSTRAINT DF_Inscripcion_Ruta_fecha_inscripcion DEFAULT GETDATE(),
    estado            VARCHAR(12) NOT NULL CONSTRAINT DF_Inscripcion_Ruta_estado DEFAULT 'ACTIVA',
    fecha_fin         DATE        NULL,
    CONSTRAINT PK_Inscripcion_Ruta PRIMARY KEY (id_inscripcion),
    CONSTRAINT UQ_Inscripcion_Ruta_profesional_ruta UNIQUE (id_profesional, id_ruta),
    CONSTRAINT FK_Inscripcion_Ruta_Profesional FOREIGN KEY (id_profesional) REFERENCES Profesional(id_profesional),
    CONSTRAINT FK_Inscripcion_Ruta_Ruta_Aprendizaje FOREIGN KEY (id_ruta) REFERENCES Ruta_Aprendizaje(id_ruta),
    CONSTRAINT CK_Inscripcion_Ruta_estado CHECK (estado IN ('ACTIVA','COMPLETADA','ABANDONADA')),
    CONSTRAINT CK_Inscripcion_Ruta_fecha_fin CHECK (fecha_fin IS NULL OR fecha_fin >= fecha_inscripcion)
);
GO

/* Comprobación: deben listarse 13 tablas */
SELECT name AS tabla FROM sys.tables ORDER BY name;
GO
