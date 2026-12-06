/* =====================================================================
   CertiChain Academy - EduTech Solutions
   Script 03: consultas, procedimientos almacenados y reportes
   Requisito previo: 01_ddl_certichain.sql y 02_objetos_y_carga_certichain.sql
   Ejecutar los bloques en el orden en que aparecen (o todo con F5).
   ===================================================================== */
USE CertiChainAcademy;
GO

/* =====================================================================
   INTEGRANTE: Sotelo Huaripata, Rodrigo Antonio
   ===================================================================== */

/* R1. Búsqueda de talento por habilidad y nivel comprobado (RF09, RN04, RN07)
   Técnicas: procedimiento almacenado, IF-ELSE, TRY-CATCH, JOIN múltiple */
CREATE OR ALTER PROCEDURE usp_BuscarTalento
    @habilidad    VARCHAR(80),
    @nivel_minimo VARCHAR(20) = 'BASICO'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id_habilidad INT, @orden_minimo INT;

    BEGIN TRY
        SELECT @id_habilidad = id_habilidad
        FROM Habilidad_Tecnica
        WHERE nombre = @habilidad AND estado = 'ACTIVA';

        SELECT @orden_minimo = orden
        FROM Nivel_Dominio
        WHERE nombre = @nivel_minimo;

        IF @id_habilidad IS NULL
        BEGIN
            THROW 50101, 'La habilidad indicada no existe o está inactiva.', 1;
        END
        ELSE IF @orden_minimo IS NULL
        BEGIN
            THROW 50102, 'El nivel indicado no existe (BASICO, INTERMEDIO, AVANZADO, EXPERTO).', 1;
        END;

        SELECT p.id_profesional,
               CONCAT(p.nombres, ' ', p.apellidos) AS profesional,
               p.especialidad,
               nd.nombre                           AS nivel_acreditado,
               c.titulo                            AS credencial_respaldo,
               ie.razon_social                     AS institucion_emisora,
               c.fecha_expiracion
        FROM Detalle_Credencial_Habilidad dch
        JOIN Credencial c           ON c.id_credencial   = dch.id_credencial
        JOIN Profesional p          ON p.id_profesional  = c.id_profesional
        JOIN Nivel_Dominio nd       ON nd.id_nivel       = dch.id_nivel
        JOIN Institucion_Emisora ie ON ie.id_institucion = c.id_institucion
        WHERE dch.id_habilidad = @id_habilidad
          AND nd.orden >= @orden_minimo
          AND c.estado = 'VERIFICADA'
          AND (c.fecha_expiracion IS NULL OR c.fecha_expiracion >= CAST(GETDATE() AS DATE))
          AND p.estado = 'ACTIVO'
        ORDER BY nd.orden DESC, profesional;

        IF @@ROWCOUNT = 0
            PRINT 'No hay profesionales con credenciales vigentes para ese criterio.';
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END;
GO

EXEC usp_BuscarTalento @habilidad = 'Python', @nivel_minimo = 'INTERMEDIO';
GO

/* R2. Instituciones con credenciales no vigentes (RF02, RF15)
   Técnicas: GROUP BY, HAVING, agregados condicionales */
SELECT ie.razon_social,
       ie.estado_acreditacion,
       COUNT(*)                                                     AS total_credenciales,
       SUM(CASE WHEN c.estado = 'VERIFICADA' THEN 1 ELSE 0 END)     AS verificadas,
       SUM(CASE WHEN c.estado = 'REVOCADA'   THEN 1 ELSE 0 END)     AS revocadas,
       SUM(CASE WHEN c.estado = 'EXPIRADA'   THEN 1 ELSE 0 END)     AS expiradas,
       CAST(100.0 * SUM(CASE WHEN c.estado IN ('REVOCADA', 'EXPIRADA') THEN 1 ELSE 0 END)
            / COUNT(*) AS DECIMAL(5, 2))                            AS porcentaje_no_vigentes
FROM Institucion_Emisora ie
JOIN Credencial c ON c.id_institucion = ie.id_institucion
GROUP BY ie.id_institucion, ie.razon_social, ie.estado_acreditacion
HAVING SUM(CASE WHEN c.estado IN ('REVOCADA', 'EXPIRADA') THEN 1 ELSE 0 END) > 0
ORDER BY porcentaje_no_vigentes DESC, total_credenciales DESC;
GO

/* R3. Reporte de profesionales con más credenciales vigentes que el promedio (RF09, RN04)
   Técnicas: procedimiento, subconsulta en FROM, subconsulta correlacionada, HAVING, TRY-CATCH */
CREATE OR ALTER PROCEDURE usp_ReporteTalentoDestacado
    @especialidad VARCHAR(80) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM Profesional WHERE estado = 'ACTIVO')
            THROW 50111, 'No hay profesionales activos para calcular el promedio.', 1;

        IF @especialidad IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM Profesional
                           WHERE estado = 'ACTIVO' AND especialidad = @especialidad)
            THROW 50112, 'No existen profesionales activos con la especialidad indicada.', 1;

        SELECT p.id_profesional,
               CONCAT(p.nombres, ' ', p.apellidos) AS profesional,
               p.especialidad,
               COUNT(*)                            AS credenciales_vigentes,
               prom.promedio                       AS promedio_plataforma
        FROM Profesional p
        JOIN Credencial c ON c.id_profesional = p.id_profesional
        CROSS JOIN (SELECT CAST(AVG(CAST(t.cantidad AS DECIMAL(6, 2))) AS DECIMAL(6, 2)) AS promedio
                    FROM (SELECT p2.id_profesional,
                                 (SELECT COUNT(*)
                                  FROM Credencial c2
                                  WHERE c2.id_profesional = p2.id_profesional
                                    AND c2.estado = 'VERIFICADA'
                                    AND (c2.fecha_expiracion IS NULL
                                         OR c2.fecha_expiracion >= CAST(GETDATE() AS DATE))) AS cantidad
                          FROM Profesional p2
                          WHERE p2.estado = 'ACTIVO') t) prom
        WHERE p.estado = 'ACTIVO'
          AND c.estado = 'VERIFICADA'
          AND (c.fecha_expiracion IS NULL OR c.fecha_expiracion >= CAST(GETDATE() AS DATE))
          AND (@especialidad IS NULL OR p.especialidad = @especialidad)
        GROUP BY p.id_profesional, p.nombres, p.apellidos, p.especialidad, prom.promedio
        HAVING COUNT(*) > prom.promedio
        ORDER BY credenciales_vigentes DESC, profesional;
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END;
GO

EXEC usp_ReporteTalentoDestacado;
GO
-- Caso inválido (error 50112): especialidad sin profesionales activos
-- EXEC usp_ReporteTalentoDestacado @especialidad = 'Astronomía';

/* =====================================================================
   INTEGRANTE: Maylle Gomez, Diego Stefano
   ===================================================================== */

/* D1. Cambio de estado de una credencial con auditoría (RF06, RF15, RN02, RN05)
   Técnicas: procedimiento, IF-ELSE, transacción, TRY-CATCH, triggers */
CREATE OR ALTER PROCEDURE usp_CambiarEstadoCredencial
    @id_credencial INT,
    @nuevo_estado  VARCHAR(12),
    @usuario       VARCHAR(60),
    @motivo        VARCHAR(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @estado_actual VARCHAR(12);

    BEGIN TRY
        SELECT @estado_actual = estado
        FROM Credencial
        WHERE id_credencial = @id_credencial;

        IF @estado_actual IS NULL
        BEGIN
            THROW 50201, 'La credencial indicada no existe.', 1;
        END
        ELSE IF @nuevo_estado NOT IN ('VERIFICADA', 'REVOCADA', 'EXPIRADA')
        BEGIN
            THROW 50202, 'Estado destino no válido: use VERIFICADA, REVOCADA o EXPIRADA.', 1;
        END
        ELSE IF @estado_actual = @nuevo_estado
        BEGIN
            THROW 50203, 'La credencial ya se encuentra en el estado solicitado.', 1;
        END
        ELSE IF @nuevo_estado = 'REVOCADA' AND (@motivo IS NULL OR LTRIM(RTRIM(@motivo)) = '')
        BEGIN
            THROW 50204, 'RF15: toda revocación debe registrar un motivo.', 1;
        END;

        BEGIN TRANSACTION;
            EXEC sp_set_session_context @key = N'usuario', @value = @usuario;
            EXEC sp_set_session_context @key = N'motivo',  @value = @motivo;

            UPDATE Credencial
            SET estado = @nuevo_estado
            WHERE id_credencial = @id_credencial;
        COMMIT TRANSACTION;

        EXEC sp_set_session_context @key = N'usuario', @value = NULL;
        EXEC sp_set_session_context @key = N'motivo',  @value = NULL;

        SELECT TOP (1) id_auditoria, id_credencial, estado_anterior, estado_nuevo,
                       fecha_cambio, usuario_responsable, motivo
        FROM Auditoria_Credencial
        WHERE id_credencial = @id_credencial
        ORDER BY id_auditoria DESC;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        EXEC sp_set_session_context @key = N'usuario', @value = NULL;
        EXEC sp_set_session_context @key = N'motivo',  @value = NULL;
        THROW;
    END CATCH
END;
GO

-- Caso válido: PENDIENTE -> VERIFICADA
EXEC usp_CambiarEstadoCredencial @id_credencial = 17, @nuevo_estado = 'VERIFICADA',
     @usuario = 'validador_uandinatec', @motivo = 'Validada contra el registro académico';
GO
-- Caso inválido (error 50002 del trigger de control): REVOCADA -> VERIFICADA
-- EXEC usp_CambiarEstadoCredencial @id_credencial = 11, @nuevo_estado = 'VERIFICADA', @usuario = 'admin';

/* D2. Atención de una solicitud de verificación (RF07, RF08, RN04, RN08)
   Técnicas: procedimiento, función, vista, IF-ELSE, transacción, TRY-CATCH */
CREATE OR ALTER PROCEDURE usp_AtenderSolicitudVerificacion
    @id_solicitud    INT,
    @observacion     VARCHAR(250) = NULL,
    @fecha_respuesta DATETIME     = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id_credencial INT, @estado_solicitud VARCHAR(10), @fecha_solicitud DATETIME,
            @estado_credencial VARCHAR(12), @resultado VARCHAR(10);

    BEGIN TRY
        SELECT @id_credencial     = sv.id_credencial,
               @estado_solicitud  = sv.estado_solicitud,
               @fecha_solicitud   = sv.fecha_solicitud,
               @estado_credencial = c.estado
        FROM Solicitud_Verificacion sv
        JOIN Credencial c ON c.id_credencial = sv.id_credencial
        WHERE sv.id_solicitud = @id_solicitud;

        SET @fecha_respuesta = ISNULL(@fecha_respuesta, GETDATE());

        IF @id_credencial IS NULL
        BEGIN
            THROW 50251, 'La solicitud indicada no existe.', 1;
        END
        ELSE IF @estado_solicitud = 'ATENDIDA'
        BEGIN
            THROW 50252, 'La solicitud ya fue atendida.', 1;
        END
        ELSE IF @fecha_respuesta < @fecha_solicitud
        BEGIN
            THROW 50253, 'La fecha de respuesta no puede ser anterior a la solicitud.', 1;
        END;

        IF dbo.fn_CredencialVigente(@id_credencial) = 1
        BEGIN
            SET @resultado = 'VALIDA';
        END
        ELSE
        BEGIN
            SET @resultado = 'NO_VALIDA';
        END;

        BEGIN TRANSACTION;
            UPDATE Solicitud_Verificacion
            SET estado_solicitud = 'ATENDIDA',
                resultado        = @resultado,
                fecha_respuesta  = @fecha_respuesta,
                observacion      = ISNULL(@observacion,
                                   CASE WHEN @resultado = 'VALIDA'
                                        THEN 'Credencial verificada y vigente'
                                        ELSE CONCAT('Credencial no vigente (estado ', @estado_credencial, ')')
                                   END)
            WHERE id_solicitud = @id_solicitud;
        COMMIT TRANSACTION;

        SELECT sv.id_solicitud, sv.resultado, sv.fecha_respuesta, sv.observacion,
               vp.codigo_verificacion, vp.titular, vp.institucion_emisora,
               vp.credencial, vp.estado, vp.vigencia
        FROM Solicitud_Verificacion sv
        JOIN Credencial c ON c.id_credencial = sv.id_credencial
        JOIN dbo.vw_Verificacion_Publica vp ON vp.codigo_verificacion = c.codigo_verificacion
        WHERE sv.id_solicitud = @id_solicitud;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

EXEC usp_AtenderSolicitudVerificacion @id_solicitud = 12, @fecha_respuesta = '2026-11-21 10:00';
GO
-- Caso inválido (error 50252): volver a atender la misma solicitud
-- EXEC usp_AtenderSolicitudVerificacion @id_solicitud = 12;

/* D3. Reporte de credenciales por vencer (RF14)
   Técnicas: procedimiento, CURSOR, IF-ELSE, variable tabla, TRY-CATCH */
CREATE OR ALTER PROCEDURE usp_ReporteCredencialesPorVencer
    @dias INT = 90
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @reporte TABLE (
        codigo_verificacion VARCHAR(20),
        profesional         VARCHAR(161),
        correo              VARCHAR(120),
        credencial          VARCHAR(150),
        institucion         VARCHAR(150),
        fecha_expiracion    DATE,
        dias_restantes      INT,
        prioridad           VARCHAR(10),
        accion_sugerida     VARCHAR(120)
    );
    DECLARE @codigo VARCHAR(20), @profesional VARCHAR(161), @correo VARCHAR(120),
            @titulo VARCHAR(150), @institucion VARCHAR(150), @fecha_exp DATE,
            @dias_restantes INT, @prioridad VARCHAR(10), @accion VARCHAR(120),
            @total INT = 0, @criticas INT = 0;

    BEGIN TRY
        IF @dias IS NULL OR @dias NOT BETWEEN 1 AND 365
        BEGIN
            THROW 50301, 'El horizonte del reporte debe estar entre 1 y 365 días.', 1;
        END;

        DECLARE cur_por_vencer CURSOR LOCAL FAST_FORWARD FOR
            SELECT c.codigo_verificacion,
                   CONCAT(p.nombres, ' ', p.apellidos),
                   p.correo,
                   c.titulo,
                   ie.razon_social,
                   c.fecha_expiracion
            FROM Credencial c
            JOIN Profesional p          ON p.id_profesional  = c.id_profesional
            JOIN Institucion_Emisora ie ON ie.id_institucion = c.id_institucion
            WHERE c.estado = 'VERIFICADA'
              AND c.fecha_expiracion BETWEEN CAST(GETDATE() AS DATE)
                                         AND DATEADD(DAY, @dias, CAST(GETDATE() AS DATE))
            ORDER BY c.fecha_expiracion;

        OPEN cur_por_vencer;
        FETCH NEXT FROM cur_por_vencer
            INTO @codigo, @profesional, @correo, @titulo, @institucion, @fecha_exp;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @dias_restantes = DATEDIFF(DAY, CAST(GETDATE() AS DATE), @fecha_exp);

            IF @dias_restantes <= 30
            BEGIN
                SET @prioridad = 'CRITICA';
                SET @accion    = 'Notificar hoy e iniciar la recertificación';
                SET @criticas += 1;
            END
            ELSE IF @dias_restantes <= 60
            BEGIN
                SET @prioridad = 'ALTA';
                SET @accion    = 'Programar la recertificación este mes';
            END
            ELSE
            BEGIN
                SET @prioridad = 'MEDIA';
                SET @accion    = 'Enviar recordatorio de vencimiento';
            END;

            INSERT INTO @reporte
            VALUES (@codigo, @profesional, @correo, @titulo, @institucion,
                    @fecha_exp, @dias_restantes, @prioridad, @accion);
            SET @total += 1;

            FETCH NEXT FROM cur_por_vencer
                INTO @codigo, @profesional, @correo, @titulo, @institucion, @fecha_exp;
        END;

        CLOSE cur_por_vencer;
        DEALLOCATE cur_por_vencer;

        IF @total = 0
            PRINT CONCAT('No hay credenciales que venzan en los próximos ', @dias, ' días.');
        ELSE
            PRINT CONCAT('Credenciales por vencer: ', @total, ' | Prioridad crítica: ', @criticas);

        SELECT *
        FROM @reporte
        ORDER BY dias_restantes;
    END TRY
    BEGIN CATCH
        IF CURSOR_STATUS('local', 'cur_por_vencer') >= 0
            CLOSE cur_por_vencer;
        IF CURSOR_STATUS('local', 'cur_por_vencer') >= -1
            DEALLOCATE cur_por_vencer;
        THROW;
    END CATCH
END;
GO

EXEC usp_ReporteCredencialesPorVencer @dias = 90;
GO
-- Caso inválido (error 50301):
-- EXEC usp_ReporteCredencialesPorVencer @dias = 0;

/* =====================================================================
   INTEGRANTE: Coya Zapata, Fabian Gustavo
   ===================================================================== */

/* F1. Avance del profesional en sus rutas y habilidades faltantes (RF11, RN07)
   Técnicas: procedimiento, subconsultas EXISTS / NOT EXISTS, IF-ELSE, TRY-CATCH */
CREATE OR ALTER PROCEDURE usp_AvanceRutaProfesional
    @id_profesional INT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM Profesional WHERE id_profesional = @id_profesional)
        BEGIN
            THROW 50401, 'El profesional indicado no existe.', 1;
        END
        ELSE IF NOT EXISTS (SELECT 1 FROM Inscripcion_Ruta WHERE id_profesional = @id_profesional)
        BEGIN
            PRINT 'El profesional no está inscrito en ninguna ruta de aprendizaje.';
            RETURN;
        END;

        -- 1) Porcentaje de avance por ruta
        SELECT t.ruta,
               t.perfil_objetivo,
               t.estado_inscripcion,
               COUNT(*)                                             AS pasos_totales,
               SUM(t.cubierto)                                      AS pasos_cubiertos,
               CAST(100.0 * SUM(t.cubierto) / COUNT(*) AS DECIMAL(5, 2)) AS porcentaje_avance
        FROM (SELECT ir.id_ruta,
                     ra.nombre    AS ruta,
                     ra.perfil_objetivo,
                     ir.estado    AS estado_inscripcion,
                     CASE WHEN EXISTS (SELECT 1
                                       FROM Credencial c
                                       JOIN Detalle_Credencial_Habilidad dch ON dch.id_credencial = c.id_credencial
                                       JOIN Nivel_Dominio nob ON nob.id_nivel = dch.id_nivel
                                       WHERE c.id_profesional = ir.id_profesional
                                         AND dch.id_habilidad = pr.id_habilidad
                                         AND nob.orden >= nreq.orden
                                         AND c.estado = 'VERIFICADA'
                                         AND (c.fecha_expiracion IS NULL
                                              OR c.fecha_expiracion >= CAST(GETDATE() AS DATE)))
                          THEN 1 ELSE 0 END AS cubierto
              FROM Inscripcion_Ruta ir
              JOIN Ruta_Aprendizaje ra ON ra.id_ruta  = ir.id_ruta
              JOIN Paso_Ruta pr        ON pr.id_ruta  = ir.id_ruta
              JOIN Nivel_Dominio nreq  ON nreq.id_nivel = pr.id_nivel_requerido
              WHERE ir.id_profesional = @id_profesional) t
        GROUP BY t.id_ruta, t.ruta, t.perfil_objetivo, t.estado_inscripcion
        ORDER BY porcentaje_avance DESC;

        -- 2) Habilidades faltantes en las rutas activas
        SELECT ra.nombre   AS ruta,
               pr.orden,
               h.nombre    AS habilidad_faltante,
               nreq.nombre AS nivel_requerido,
               ISNULL((SELECT TOP (1) n2.nombre
                       FROM Credencial c
                       JOIN Detalle_Credencial_Habilidad dch ON dch.id_credencial = c.id_credencial
                       JOIN Nivel_Dominio n2 ON n2.id_nivel = dch.id_nivel
                       WHERE c.id_profesional = ir.id_profesional
                         AND dch.id_habilidad = pr.id_habilidad
                         AND c.estado = 'VERIFICADA'
                         AND (c.fecha_expiracion IS NULL
                              OR c.fecha_expiracion >= CAST(GETDATE() AS DATE))
                       ORDER BY n2.orden DESC), 'SIN CREDENCIAL') AS nivel_actual
        FROM Inscripcion_Ruta ir
        JOIN Ruta_Aprendizaje ra  ON ra.id_ruta   = ir.id_ruta
        JOIN Paso_Ruta pr         ON pr.id_ruta   = ir.id_ruta
        JOIN Habilidad_Tecnica h  ON h.id_habilidad = pr.id_habilidad
        JOIN Nivel_Dominio nreq   ON nreq.id_nivel  = pr.id_nivel_requerido
        WHERE ir.id_profesional = @id_profesional
          AND ir.estado = 'ACTIVA'
          AND NOT EXISTS (SELECT 1
                          FROM Credencial c
                          JOIN Detalle_Credencial_Habilidad dch ON dch.id_credencial = c.id_credencial
                          JOIN Nivel_Dominio nob ON nob.id_nivel = dch.id_nivel
                          WHERE c.id_profesional = ir.id_profesional
                            AND dch.id_habilidad = pr.id_habilidad
                            AND nob.orden >= nreq.orden
                            AND c.estado = 'VERIFICADA'
                            AND (c.fecha_expiracion IS NULL
                                 OR c.fecha_expiracion >= CAST(GETDATE() AS DATE)))
        ORDER BY ra.nombre, pr.orden;
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END;
GO

EXEC usp_AvanceRutaProfesional @id_profesional = 1;
GO

/* F2. Reporte de uso del servicio de verificación por empresa (RF07, RF16, RN08)
   Técnicas: procedimiento almacenado, GROUP BY, HAVING, DATEDIFF, agregados condicionales,
             subconsulta EXISTS, IF-ELSE, TRY-CATCH */
CREATE OR ALTER PROCEDURE usp_ReporteUsoVerificacionEmpresa
    @min_solicitudes INT = 2
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        IF @min_solicitudes IS NULL OR @min_solicitudes < 1
        BEGIN
            THROW 50402, 'El mínimo de solicitudes debe ser 1 o mayor.', 1;
        END
        ELSE IF NOT EXISTS (SELECT 1
                            FROM Solicitud_Verificacion
                            WHERE estado_solicitud = 'ATENDIDA')
        BEGIN
            THROW 50403, 'No existen solicitudes atendidas para generar el reporte.', 1;
        END;

        SELECT e.razon_social,
               e.plan_suscripcion,
               COUNT(sv.id_solicitud)                                               AS total_solicitudes,
               SUM(CASE WHEN sv.estado_solicitud = 'ATENDIDA' THEN 1 ELSE 0 END)     AS atendidas,
               SUM(CASE WHEN sv.resultado = 'VALIDA'    THEN 1 ELSE 0 END)           AS validas,
               SUM(CASE WHEN sv.resultado = 'NO_VALIDA' THEN 1 ELSE 0 END)           AS no_validas,
               CAST(100.0 * SUM(CASE WHEN sv.resultado = 'VALIDA' THEN 1 ELSE 0 END)
                    / NULLIF(SUM(CASE WHEN sv.estado_solicitud = 'ATENDIDA' THEN 1 ELSE 0 END), 0)
                    AS DECIMAL(5, 2))                                               AS porcentaje_validas,
               CAST(AVG(CAST(DATEDIFF(MINUTE, sv.fecha_solicitud, sv.fecha_respuesta) AS DECIMAL(10, 2)) / 60)
                    AS DECIMAL(10, 2))                                              AS promedio_horas_respuesta
        FROM Empresa e
        JOIN Reclutador r              ON r.id_empresa     = e.id_empresa
        JOIN Solicitud_Verificacion sv ON sv.id_reclutador = r.id_reclutador
        GROUP BY e.id_empresa, e.razon_social, e.plan_suscripcion
        HAVING COUNT(sv.id_solicitud) >= @min_solicitudes
        ORDER BY total_solicitudes DESC, porcentaje_validas DESC;

        IF @@ROWCOUNT = 0
            PRINT CONCAT('Ninguna empresa registra ', @min_solicitudes, ' o más solicitudes.');
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END;
GO

EXEC usp_ReporteUsoVerificacionEmpresa @min_solicitudes = 2;
GO
-- Caso inválido (error 50402):
-- EXEC usp_ReporteUsoVerificacionEmpresa @min_solicitudes = 0;

/* F3. Brecha de habilidades: demanda de las rutas vs. cobertura real (RF10, RF11, RN07)
   Técnicas: subconsulta en FROM, subconsultas correlacionadas, NOT EXISTS */
SELECT b.habilidad,
       b.categoria,
       b.rutas_que_la_exigen,
       b.profesionales_sin_cobertura,
       b.profesionales_con_credencial_vigente
FROM (SELECT h.nombre AS habilidad,
             h.categoria,
             (SELECT COUNT(*)
              FROM Paso_Ruta pr
              JOIN Ruta_Aprendizaje ra ON ra.id_ruta = pr.id_ruta
              WHERE pr.id_habilidad = h.id_habilidad
                AND ra.estado = 'ACTIVA') AS rutas_que_la_exigen,
             (SELECT COUNT(DISTINCT ir.id_profesional)
              FROM Inscripcion_Ruta ir
              JOIN Paso_Ruta pr       ON pr.id_ruta   = ir.id_ruta
              JOIN Nivel_Dominio nreq ON nreq.id_nivel = pr.id_nivel_requerido
              WHERE ir.estado = 'ACTIVA'
                AND pr.id_habilidad = h.id_habilidad
                AND NOT EXISTS (SELECT 1
                                FROM Credencial c
                                JOIN Detalle_Credencial_Habilidad dch ON dch.id_credencial = c.id_credencial
                                JOIN Nivel_Dominio nob ON nob.id_nivel = dch.id_nivel
                                WHERE c.id_profesional = ir.id_profesional
                                  AND dch.id_habilidad = h.id_habilidad
                                  AND nob.orden >= nreq.orden
                                  AND c.estado = 'VERIFICADA'
                                  AND (c.fecha_expiracion IS NULL
                                       OR c.fecha_expiracion >= CAST(GETDATE() AS DATE)))) AS profesionales_sin_cobertura,
             (SELECT COUNT(DISTINCT c.id_profesional)
              FROM Credencial c
              JOIN Detalle_Credencial_Habilidad dch ON dch.id_credencial = c.id_credencial
              WHERE dch.id_habilidad = h.id_habilidad
                AND c.estado = 'VERIFICADA'
                AND (c.fecha_expiracion IS NULL
                     OR c.fecha_expiracion >= CAST(GETDATE() AS DATE))) AS profesionales_con_credencial_vigente
      FROM Habilidad_Tecnica h
      WHERE h.estado = 'ACTIVA') b
WHERE b.profesionales_sin_cobertura > 0
ORDER BY b.profesionales_sin_cobertura DESC, b.habilidad;
GO

/* =====================================================================
   MEDICIÓN DE RENDIMIENTO (para la sección de resultados)
   Activar "Incluir plan de ejecución real" (Ctrl + M) en SSMS antes de ejecutar.
   ===================================================================== */
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

/* Comparación antes / después del índice (RNF02):
   INDEX(0) obliga al optimizador a recorrer la tabla completa (sin usar el índice único);
   la segunda consulta deja que use UQ_Credencial_codigo_verificacion.
   Comparar en la pestaña Mensajes las lecturas lógicas y en el plan el operador
   (Clustered Index Scan frente a Index Seek). */
SELECT codigo_verificacion, titulo, estado
FROM Credencial WITH (INDEX(0))
WHERE codigo_verificacion = 'CCA-2025-0014';

SELECT codigo_verificacion, titulo, estado
FROM Credencial
WHERE codigo_verificacion = 'CCA-2025-0014';

SELECT codigo_verificacion, titular, institucion_emisora, credencial, vigencia
FROM dbo.vw_Verificacion_Publica
WHERE codigo_verificacion = 'CCA-2025-0014';      -- RNF02: búsqueda por índice único

EXEC usp_BuscarTalento @habilidad = 'AWS', @nivel_minimo = 'INTERMEDIO';

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO
