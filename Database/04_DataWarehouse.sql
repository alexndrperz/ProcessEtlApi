USE [master]
GO
IF DB_ID(N'DataWarehouse') IS NULL
    CREATE DATABASE [DataWarehouse];
GO

USE [DataWarehouse]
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

