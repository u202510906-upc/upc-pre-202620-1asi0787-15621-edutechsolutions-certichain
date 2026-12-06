# CertiChain Academy – Scripts del Trabajo Final (1ASI0787 · NRC 15621)

EduTech Solutions · Sotelo Huaripata, Rodrigo · Maylle Gomez, Diego · Coya Zapata, Fabian

| Archivo | Contenido | Motor / herramienta |
|---|---|---|
| `01_ddl_certichain.sql` | Base `CertiChainAcademy` y sus 13 tablas (4.3.1) | SQL Server · SSMS |
| `02_objetos_y_carga_certichain.sql` | 7 índices, función, vista, 3 triggers y carga de datos | SQL Server · SSMS |
| `03_consultas_certichain.sql` | R1–R3, D1–D3, F1–F3 y medición de rendimiento | SQL Server · SSMS |
| `04_mongodb_creacion_carga.js` | Base `certichain_nosql`, 2 colecciones con `$jsonSchema` y carga (8 + 13) | MongoDB · Compass |
| `05_mongodb_consultas.js` | Consultas M1–M6 | MongoDB · Compass |
| `diagrama_documentos.png` | Diagrama de documentos (Figura 8) | — |

## Orden de ejecución

```
SQL Server:  01 -> 02 -> 03
MongoDB:     04 -> 05
```

Los scripts 01 y 04 reinician su base, así que se pueden volver a ejecutar para repetir la demostración desde cero.

## SQL Server (SSMS)

1. Abrir SSMS y conectarse al servidor local (`localhost`, `.` o `.\SQLEXPRESS`).
2. Archivo > Abrir > `01_ddl_certichain.sql` y presionar F5. Al final se listan 13 tablas.
3. Abrir `02_objetos_y_carga_certichain.sql` y presionar F5. La última consulta muestra el conteo de filas por tabla (Auditoria_Credencial = 34).
4. Abrir `03_consultas_certichain.sql`. Para la demostración, seleccionar cada bloque y presionar F5 solo con lo seleccionado. Si se ejecuta todo junto, aparece una pestaña de resultados por cada consulta.
5. Para el rendimiento, activar Ctrl + M (incluir plan de ejecución real) antes del último bloque y revisar las pestañas Mensajes y Plan de ejecución.

## MongoDB (Compass)

1. Abrir MongoDB Compass y conectarse a `mongodb://localhost:27017`.
2. Abrir la pestaña `_MONGOSH` (parte inferior de la ventana).
3. Pegar todo el contenido de `04_mongodb_creacion_carga.js` y presionar Enter. Se debe ver 8 y 13, y luego el error esperado `Document failed validation` (PRY999).
4. Pegar las consultas de `05_mongodb_consultas.js` de una en una (cada bloque separado por `=====`) y presionar Enter después de cada una.
5. Pulsar Refresh en la lista de bases para ver `certichain_nosql`, sus colecciones y la pestaña Validation.

M3 inserta el comentario FB014. Para repetir M3, volver a ejecutar antes el script 04.
