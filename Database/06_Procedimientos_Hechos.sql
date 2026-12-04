USE [DataWarehouse]
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

DROP PROCEDURE IF EXISTS dbo.usp_CargarFactOpiniones;
DROP PROCEDURE IF EXISTS dbo.usp_CargarFactResumenMensual;
GO

DROP TYPE IF EXISTS dbo.OpinionTipo;
GO

CREATE TYPE dbo.OpinionTipo AS TABLE(
    [TablaOrigen]   NVARCHAR(20)  NOT NULL,
    [IdOrigen]      INT           NOT NULL,
    [IdCliente]     INT           NOT NULL,
    [IdProducto]    INT           NOT NULL,
    [Fecha]         DATE          NOT NULL,
    [Canal]         NVARCHAR(100) NOT NULL,
    [Clasificacion] NVARCHAR(50)  NULL,
    [Puntaje]       DECIMAL(3,1)  NULL,
    [IdFuente]      INT           NULL,
    [TipoFuente]    NVARCHAR(100) NOT NULL,
    [Comentario]    NVARCHAR(MAX) NULL,
    PRIMARY KEY ([TablaOrigen], [IdOrigen])
);
GO

/* Carga FactOpiniones: resuelve las claves de las dimensiones, descarta las opiniones
   sin cliente, producto, fecha, canal o fuente válidos, inserta las nuevas y actualiza
   solo las que cambiaron. */
CREATE PROCEDURE dbo.usp_CargarFactOpiniones
    @Filas dbo.OpinionTipo READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Cambios TABLE (Accion NVARCHAR(10));

    WITH Origen AS (
        SELECT f.TablaOrigen, f.IdOrigen, f.IdCliente, f.IdProducto, f.Fecha, f.Canal,
               f.Puntaje, f.IdFuente, f.TipoFuente,
               -- Encuestas traen su clasificación; reseñas la derivan del rating y
               -- comentarios sociales de las palabras clave del texto.
               Clasificacion = COALESCE(
                   f.Clasificacion,
                   CASE WHEN f.Puntaje >= 4 THEN N'Positiva'
                        WHEN f.Puntaje >= 3 THEN N'Neutra'
                        WHEN f.Puntaje IS NOT NULL THEN N'Negativa' END,
                   CASE WHEN f.Comentario LIKE N'%mala%' OR f.Comentario LIKE N'%pésim%'
                          OR f.Comentario LIKE N'%dañad%' OR f.Comentario LIKE N'%decepcionad%'
                          OR f.Comentario LIKE N'%insatisfech%' OR f.Comentario LIKE N'%no funciona%'
                          OR f.Comentario LIKE N'%no cumple%' OR f.Comentario LIKE N'%tardío%' THEN N'Negativa'
                        WHEN f.Comentario LIKE N'%excelente%' OR f.Comentario LIKE N'%recomiendo%'
                          OR f.Comentario LIKE N'%contento%' OR f.Comentario LIKE N'%perfect%'
                          OR f.Comentario LIKE N'%me encanta%' OR f.Comentario LIKE N'%gran relación%'
                          OR f.Comentario LIKE N'%satisfech%' THEN N'Positiva'
                        ELSE N'Neutra' END)
        FROM @Filas f
    )
    SELECT o.TablaOrigen, o.IdOrigen, fe.FechaKey, c.ClienteKey, p.ProductoKey,
           ca.CanalKey, cl.ClasificacionKey, fu.FuenteKey, o.Puntaje
    INTO #Resueltas
    FROM Origen o
    JOIN dbo.DimFecha fe ON fe.Fecha = o.Fecha
    JOIN dbo.DimCliente c ON c.IdCliente = o.IdCliente
    JOIN dbo.DimProducto p ON p.IdProducto = o.IdProducto
    JOIN dbo.DimCanal ca ON ca.Nombre = o.Canal
    JOIN dbo.DimClasificacion cl ON cl.Nombre = o.Clasificacion
    -- La fuente es la indicada por la opinión o, si no trae, el lote de su
    -- mismo tipo con la fecha de carga más cercana.
    CROSS APPLY (
        SELECT TOP 1 df.FuenteKey
        FROM dbo.DimFuente df
        WHERE (o.IdFuente IS NOT NULL AND df.IdFuente = o.IdFuente)
           OR (o.IdFuente IS NULL AND df.TipoFuente = o.TipoFuente)
        ORDER BY ABS(DATEDIFF(DAY, ISNULL(df.FechaCarga, o.Fecha), o.Fecha)), df.FuenteKey
    ) fu;

    MERGE dbo.FactOpiniones AS destino
    USING #Resueltas AS origen
        ON destino.TablaOrigen = origen.TablaOrigen AND destino.IdOrigen = origen.IdOrigen
    WHEN MATCHED AND EXISTS (
            SELECT origen.FechaKey, origen.ClienteKey, origen.ProductoKey, origen.CanalKey,
                   origen.ClasificacionKey, origen.FuenteKey, origen.Puntaje
            EXCEPT
            SELECT destino.FechaKey, destino.ClienteKey, destino.ProductoKey, destino.CanalKey,
                   destino.ClasificacionKey, destino.FuenteKey, destino.Puntaje) THEN
        UPDATE SET FechaKey = origen.FechaKey,
                   ClienteKey = origen.ClienteKey,
                   ProductoKey = origen.ProductoKey,
                   CanalKey = origen.CanalKey,
                   ClasificacionKey = origen.ClasificacionKey,
                   FuenteKey = origen.FuenteKey,
                   Puntaje = origen.Puntaje
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (TablaOrigen, IdOrigen, FechaKey, ClienteKey, ProductoKey, CanalKey, ClasificacionKey, FuenteKey, Puntaje)
        VALUES (origen.TablaOrigen, origen.IdOrigen, origen.FechaKey, origen.ClienteKey, origen.ProductoKey,
                origen.CanalKey, origen.ClasificacionKey, origen.FuenteKey, origen.Puntaje)
    OUTPUT $action INTO @Cambios;

    SELECT Insertadas   = COUNT(CASE WHEN Accion = N'INSERT' THEN 1 END),
           Actualizadas = COUNT(CASE WHEN Accion = N'UPDATE' THEN 1 END),
           Descartadas  = (SELECT COUNT(*) FROM @Filas) - (SELECT COUNT(*) FROM #Resueltas)
    FROM @Cambios;
END
GO

/* Recalcula FactResumenMensual (producto, canal y mes) a partir de FactOpiniones:
   inserta los meses nuevos, actualiza solo los que cambiaron y elimina los que ya no
   tienen opiniones. */
CREATE PROCEDURE dbo.usp_CargarFactResumenMensual
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Cambios TABLE (Accion NVARCHAR(10));

    SELECT FechaKey            = YEAR(fe.Fecha) * 10000 + MONTH(fe.Fecha) * 100 + 1,
           fo.ProductoKey,
           fo.CanalKey,
           TotalOpiniones      = COUNT(*),
           Positivas           = COUNT(CASE WHEN cl.Nombre = N'Positiva' THEN 1 END),
           Neutras             = COUNT(CASE WHEN cl.Nombre = N'Neutra' THEN 1 END),
           Negativas           = COUNT(CASE WHEN cl.Nombre = N'Negativa' THEN 1 END),
           OpinionesConPuntaje = COUNT(fo.Puntaje),
           SumaPuntaje         = CONVERT(DECIMAL(12,1), ISNULL(SUM(fo.Puntaje), 0))
    INTO #Resumen
    FROM dbo.FactOpiniones fo
    JOIN dbo.DimFecha fe ON fe.FechaKey = fo.FechaKey
    JOIN dbo.DimClasificacion cl ON cl.ClasificacionKey = fo.ClasificacionKey
    GROUP BY YEAR(fe.Fecha), MONTH(fe.Fecha), fo.ProductoKey, fo.CanalKey;

    MERGE dbo.FactResumenMensual AS destino
    USING #Resumen AS origen
        ON destino.FechaKey = origen.FechaKey
       AND destino.ProductoKey = origen.ProductoKey
       AND destino.CanalKey = origen.CanalKey
    WHEN MATCHED AND EXISTS (
            SELECT origen.TotalOpiniones, origen.Positivas, origen.Neutras, origen.Negativas,
                   origen.OpinionesConPuntaje, origen.SumaPuntaje
            EXCEPT
            SELECT destino.TotalOpiniones, destino.Positivas, destino.Neutras, destino.Negativas,
                   destino.OpinionesConPuntaje, destino.SumaPuntaje) THEN
        UPDATE SET TotalOpiniones = origen.TotalOpiniones,
                   Positivas = origen.Positivas,
                   Neutras = origen.Neutras,
                   Negativas = origen.Negativas,
                   OpinionesConPuntaje = origen.OpinionesConPuntaje,
                   SumaPuntaje = origen.SumaPuntaje
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (FechaKey, ProductoKey, CanalKey, TotalOpiniones, Positivas, Neutras, Negativas, OpinionesConPuntaje, SumaPuntaje)
        VALUES (origen.FechaKey, origen.ProductoKey, origen.CanalKey, origen.TotalOpiniones, origen.Positivas,
                origen.Neutras, origen.Negativas, origen.OpinionesConPuntaje, origen.SumaPuntaje)
    WHEN NOT MATCHED BY SOURCE THEN
        DELETE
    OUTPUT $action INTO @Cambios;

    SELECT Leidas       = (SELECT COUNT(*) FROM #Resumen),
           Insertadas   = COUNT(CASE WHEN Accion = N'INSERT' THEN 1 END),
           Actualizadas = COUNT(CASE WHEN Accion <> N'INSERT' THEN 1 END)
    FROM @Cambios;
END
GO
