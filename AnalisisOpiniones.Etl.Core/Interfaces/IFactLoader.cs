using AnalisisOpiniones.Etl.Core.Dimensiones;

namespace AnalisisOpiniones.Etl.Core.Interfaces
{
    public interface IFactLoader
    {
        string Nombre { get; }

        Task<ResultadoCarga> CargarAsync(CancellationToken cancellationToken);
    }
}
