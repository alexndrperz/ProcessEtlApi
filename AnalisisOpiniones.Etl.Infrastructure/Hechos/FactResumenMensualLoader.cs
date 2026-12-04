using AnalisisOpiniones.Etl.Core.Dimensiones;
using AnalisisOpiniones.Etl.Core.Interfaces;

namespace AnalisisOpiniones.Etl.Infrastructure.Hechos
{
    public class FactResumenMensualLoader : IFactLoader
    {
        private const string Procedimiento = "dbo.usp_CargarFactResumenMensual";

        private readonly IDataWarehouseWriter _writer;

        public FactResumenMensualLoader(IDataWarehouseWriter writer)
        {
            _writer = writer;
        }

        public string Nombre => "FactResumenMensual";

        public Task<ResultadoCarga> CargarAsync(CancellationToken cancellationToken) =>
            _writer.EjecutarAsync(Procedimiento, new Dictionary<string, object>(), cancellationToken);
    }
}
