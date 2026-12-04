USE [master]
GO
IF DB_ID(N'DataWarehouse') IS NULL
    CREATE DATABASE [DataWarehouse];
GO

USE [DataWarehouse]
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID(N'dbo.DimCliente', N'U') IS NULL
CREATE TABLE [dbo].[DimCliente](
    [ClienteKey]         INT IDENTITY(1,1) NOT NULL CONSTRAINT [PK_DimCliente] PRIMARY KEY,
    [IdCliente]          INT               NOT NULL CONSTRAINT [AK_DimCliente_IdCliente] UNIQUE,
    [Nombre]             NVARCHAR(150)     NOT NULL,
    [Email]              NVARCHAR(255)     NOT NULL,
    [FechaInsercion]     DATETIME2         NOT NULL CONSTRAINT [DF_DimCliente_FechaInsercion] DEFAULT SYSDATETIME(),
    [FechaActualizacion] DATETIME2         NULL
);
GO

IF OBJECT_ID(N'dbo.DimProducto', N'U') IS NULL
CREATE TABLE [dbo].[DimProducto](
    [ProductoKey]        INT IDENTITY(1,1) NOT NULL CONSTRAINT [PK_DimProducto] PRIMARY KEY,
    [IdProducto]         INT               NOT NULL CONSTRAINT [AK_DimProducto_IdProducto] UNIQUE,
    [Nombre]             NVARCHAR(200)     NOT NULL,
    [Categoria]          NVARCHAR(100)     NOT NULL,
    [FechaInsercion]     DATETIME2         NOT NULL CONSTRAINT [DF_DimProducto_FechaInsercion] DEFAULT SYSDATETIME(),
    [FechaActualizacion] DATETIME2         NULL
);
GO

IF OBJECT_ID(N'dbo.DimFuente', N'U') IS NULL
CREATE TABLE [dbo].[DimFuente](
    [FuenteKey]          INT IDENTITY(1,1) NOT NULL CONSTRAINT [PK_DimFuente] PRIMARY KEY,
    [IdFuente]           INT               NOT NULL CONSTRAINT [AK_DimFuente_IdFuente] UNIQUE,
    [TipoFuente]         NVARCHAR(100)     NOT NULL,
    [FechaCarga]         DATE              NULL,
    [FechaInsercion]     DATETIME2         NOT NULL CONSTRAINT [DF_DimFuente_FechaInsercion] DEFAULT SYSDATETIME(),
    [FechaActualizacion] DATETIME2         NULL
);
GO

IF OBJECT_ID(N'dbo.DimCanal', N'U') IS NULL
CREATE TABLE [dbo].[DimCanal](
    [CanalKey]           INT IDENTITY(1,1) NOT NULL CONSTRAINT [PK_DimCanal] PRIMARY KEY,
    [IdCanal]            INT               NOT NULL CONSTRAINT [AK_DimCanal_IdCanal] UNIQUE,
    [Nombre]             NVARCHAR(100)     NOT NULL,
    [FechaInsercion]     DATETIME2         NOT NULL CONSTRAINT [DF_DimCanal_FechaInsercion] DEFAULT SYSDATETIME(),
    [FechaActualizacion] DATETIME2         NULL
);
GO

IF OBJECT_ID(N'dbo.DimClasificacion', N'U') IS NULL
CREATE TABLE [dbo].[DimClasificacion](
    [ClasificacionKey]   INT IDENTITY(1,1) NOT NULL CONSTRAINT [PK_DimClasificacion] PRIMARY KEY,
    [IdClasificacion]    INT               NOT NULL CONSTRAINT [AK_DimClasificacion_IdClasificacion] UNIQUE,
    [Nombre]             NVARCHAR(50)      NOT NULL,
    [FechaInsercion]     DATETIME2         NOT NULL CONSTRAINT [DF_DimClasificacion_FechaInsercion] DEFAULT SYSDATETIME(),
    [FechaActualizacion] DATETIME2         NULL
);
GO

IF OBJECT_ID(N'dbo.DimFecha', N'U') IS NULL
CREATE TABLE [dbo].[DimFecha](
    [FechaKey]       INT          NOT NULL CONSTRAINT [PK_DimFecha] PRIMARY KEY,
    [Fecha]          DATE         NOT NULL CONSTRAINT [AK_DimFecha_Fecha] UNIQUE,
    [Anio]           SMALLINT     NOT NULL,
    [Trimestre]      TINYINT      NOT NULL,
    [Mes]            TINYINT      NOT NULL,
    [NombreMes]      NVARCHAR(20) NOT NULL,
    [Dia]            TINYINT      NOT NULL,
    [DiaSemana]      TINYINT      NOT NULL,
    [NombreDia]      NVARCHAR(20) NOT NULL,
    [EsFinDeSemana]  BIT          NOT NULL,
    [FechaInsercion] DATETIME2    NOT NULL CONSTRAINT [DF_DimFecha_FechaInsercion] DEFAULT SYSDATETIME()
);
GO

IF OBJECT_ID(N'dbo.FactOpiniones', N'U') IS NULL
CREATE TABLE [dbo].[FactOpiniones](
    [OpinionKey]       BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT [PK_FactOpiniones] PRIMARY KEY,
    [TablaOrigen]      NVARCHAR(20)  NOT NULL,
    [IdOrigen]         INT           NOT NULL,
    [FechaKey]         INT           NOT NULL CONSTRAINT [FK_FactOpiniones_DimFecha] REFERENCES [dbo].[DimFecha]([FechaKey]),
    [ClienteKey]       INT           NOT NULL CONSTRAINT [FK_FactOpiniones_DimCliente] REFERENCES [dbo].[DimCliente]([ClienteKey]),
    [ProductoKey]      INT           NOT NULL CONSTRAINT [FK_FactOpiniones_DimProducto] REFERENCES [dbo].[DimProducto]([ProductoKey]),
    [CanalKey]         INT           NOT NULL CONSTRAINT [FK_FactOpiniones_DimCanal] REFERENCES [dbo].[DimCanal]([CanalKey]),
    [ClasificacionKey] INT           NOT NULL CONSTRAINT [FK_FactOpiniones_DimClasificacion] REFERENCES [dbo].[DimClasificacion]([ClasificacionKey]),
    [FuenteKey]        INT           NOT NULL CONSTRAINT [FK_FactOpiniones_DimFuente] REFERENCES [dbo].[DimFuente]([FuenteKey]),
    [Puntaje]          DECIMAL(3,1)  NULL,
    CONSTRAINT [AK_FactOpiniones_Origen] UNIQUE ([TablaOrigen], [IdOrigen]),
    CONSTRAINT [CK_FactOpiniones_TablaOrigen] CHECK ([TablaOrigen] IN (N'Surveys', N'WebReview', N'SocialComments')),
    CONSTRAINT [CK_FactOpiniones_Puntaje] CHECK ([Puntaje] IS NULL OR [Puntaje] BETWEEN 1 AND 5)
);
GO

IF OBJECT_ID(N'dbo.FactResumenMensual', N'U') IS NULL
CREATE TABLE [dbo].[FactResumenMensual](
    [ResumenKey]          BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT [PK_FactResumenMensual] PRIMARY KEY,
    [FechaKey]            INT            NOT NULL CONSTRAINT [FK_FactResumenMensual_DimFecha] REFERENCES [dbo].[DimFecha]([FechaKey]),
    [ProductoKey]         INT            NOT NULL CONSTRAINT [FK_FactResumenMensual_DimProducto] REFERENCES [dbo].[DimProducto]([ProductoKey]),
    [CanalKey]            INT            NOT NULL CONSTRAINT [FK_FactResumenMensual_DimCanal] REFERENCES [dbo].[DimCanal]([CanalKey]),
    [TotalOpiniones]      INT            NOT NULL,
    [Positivas]           INT            NOT NULL,
    [Neutras]             INT            NOT NULL,
    [Negativas]           INT            NOT NULL,
    [OpinionesConPuntaje] INT            NOT NULL,
    [SumaPuntaje]         DECIMAL(12,1)  NOT NULL,
    CONSTRAINT [AK_FactResumenMensual_FechaProductoCanal] UNIQUE ([FechaKey], [ProductoKey], [CanalKey]),
    CONSTRAINT [CK_FactResumenMensual_Total] CHECK ([TotalOpiniones] > 0 AND [TotalOpiniones] = [Positivas] + [Neutras] + [Negativas]),
    CONSTRAINT [CK_FactResumenMensual_ConPuntaje] CHECK ([OpinionesConPuntaje] BETWEEN 0 AND [TotalOpiniones]),
    CONSTRAINT [CK_FactResumenMensual_SumaPuntaje] CHECK ([SumaPuntaje] BETWEEN [OpinionesConPuntaje] AND 5 * [OpinionesConPuntaje])
);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FactOpiniones_FechaKey')
    CREATE INDEX [IX_FactOpiniones_FechaKey] ON [dbo].[FactOpiniones] ([FechaKey]) INCLUDE ([Puntaje], [ClasificacionKey]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FactOpiniones_ProductoKey')
    CREATE INDEX [IX_FactOpiniones_ProductoKey] ON [dbo].[FactOpiniones] ([ProductoKey]) INCLUDE ([Puntaje], [ClasificacionKey]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FactOpiniones_ClienteKey')
    CREATE INDEX [IX_FactOpiniones_ClienteKey] ON [dbo].[FactOpiniones] ([ClienteKey]) INCLUDE ([Puntaje]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FactOpiniones_CanalKey')
    CREATE INDEX [IX_FactOpiniones_CanalKey] ON [dbo].[FactOpiniones] ([CanalKey]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FactResumenMensual_ProductoKey')
    CREATE INDEX [IX_FactResumenMensual_ProductoKey] ON [dbo].[FactResumenMensual] ([ProductoKey]) INCLUDE ([TotalOpiniones], [Positivas]);
GO
