using AnalisisOpiniones.Etl.Core.Dimensiones;
using AnalisisOpiniones.Etl.Core.Hechos;
using AnalisisOpiniones.Etl.Core.Interfaces;
using AnalisisOpiniones.Etl.Infrastructure.Comun;
using AnalisisOpiniones.Etl.Infrastructure.Options;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Options;

namespace AnalisisOpiniones.Etl.Infrastructure.Hechos
{
    public class FactOpinionesLoader : IFactLoader
    {
        private const string Procedimiento = "dbo.usp_CargarFactOpiniones";
        private const string TipoTabla = "dbo.OpinionTipo";

        private const string Consulta = @"
            SELECT N'Surveys', TRY_CONVERT(INT, IdOpinion), TRY_CONVERT(INT, IdCliente), TRY_CONVERT(INT, IdProducto),
                   TRY_CONVERT(DATE, Fecha), Fuente, Clasificacion, TRY_CONVERT(DECIMAL(3,1), PuntajeSatisfaccion),
                   CAST(NULL AS INT), N'CSV', CAST(NULL AS NVARCHAR(MAX))
            FROM stg.Encuestas
            UNION ALL
            SELECT N'WebReview', IdReview, IdCliente, IdProducto, Fecha, N'Web', NULL, Rating, IdFuente, N'Web', NULL
            FROM stg.ResenasWeb
            UNION ALL
            SELECT N'SocialComments', IdComment, IdCliente, IdProducto, Fecha, Canal, NULL, NULL, NULL, N'Red Social', Comentario
            FROM stg.ComentariosSociales";

        private readonly string _connectionString;
        private readonly CargaOptions _options;
        private readonly IDataWarehouseWriter _writer;

        public FactOpinionesLoader(IConfiguration configuration, IOptions<CargaOptions> options, IDataWarehouseWriter writer)
        {
            _connectionString = configuration.GetConnectionString("Staging")
                ?? throw new InvalidOperationException("Falta la cadena de conexión 'Staging'.");
            _options = options.Value;
            _writer = writer;
        }

        public string Nombre => "FactOpiniones";

        public async Task<ResultadoCarga> CargarAsync(CancellationToken cancellationToken)
        {
            var filas = await LeerStagingAsync(cancellationToken);

            // Solo se envían opiniones con identificadores y fecha válidos, una vez cada una;
            // el procedimiento descarta además las que no tienen dimensiones relacionadas.
            var validas = filas.OfType<FactOpinion>()
                .DistinctBy(f => (f.TablaOrigen, f.IdOrigen))
                .ToList();

            var resultado = await _writer.CargarAsync(Procedimiento, TipoTabla, validas, cancellationToken);
            return resultado with
            {
                Leidas = filas.Count,
                Descartadas = resultado.Descartadas + filas.Count - validas.Count
            };
        }

        private async Task<List<FactOpinion?>> LeerStagingAsync(CancellationToken cancellationToken)
        {
            var filas = new List<FactOpinion?>();

            await using var connection = new SqlConnection(_connectionString);
            await connection.OpenAsync(cancellationToken);

            await using var command = new SqlCommand(Consulta, connection) { CommandTimeout = _options.TimeoutSegundos };
            await using var reader = await command.ExecuteReaderAsync(cancellationToken);

            while (await reader.ReadAsync(cancellationToken))
                filas.Add(Transformar(reader));

            return filas;
        }

        private static FactOpinion? Transformar(SqlDataReader reader)
        {
            var idOrigen = reader.Entero(1);
            var idCliente = reader.Entero(2);
            var idProducto = reader.Entero(3);
            var fecha = reader.Fecha(4);

            if (idOrigen is not > 0 || idCliente is not > 0 || idProducto is not > 0 || fecha is null)
                return null;

            decimal? puntaje = reader.IsDBNull(7) ? null : reader.GetDecimal(7);
            if (puntaje is < 1 or > 5)
                puntaje = null;

            return new FactOpinion(
                reader.GetString(0),
                idOrigen.Value,
                idCliente.Value,
                idProducto.Value,
                fecha.Value,
                Transformacion.SepararPalabras(reader.Texto(5)),
                Transformacion.Opcional(reader.Texto(6)),
                puntaje,
                reader.Entero(8),
                reader.GetString(9),
                Transformacion.Opcional(reader.Texto(10)));
        }
    }
}
