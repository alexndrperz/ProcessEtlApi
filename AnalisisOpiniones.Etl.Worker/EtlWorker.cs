using System.Diagnostics;
using AnalisisOpiniones.Etl.Core.Dimensiones;
using AnalisisOpiniones.Etl.Core.Interfaces;
using Microsoft.Extensions.Options;

namespace AnalisisOpiniones.Etl.Worker
{
    public class EtlWorker : BackgroundService
    {
        private readonly IEnumerable<IExtractor> _extractores;
        private readonly IEnumerable<IDimensionLoader> _dimensiones;
        private readonly IEnumerable<IFactLoader> _hechos;
        private readonly WorkerOptions _options;
        private readonly IHostApplicationLifetime _lifetime;
        private readonly ILogger<EtlWorker> _logger;

        public EtlWorker(IEnumerable<IExtractor> extractores, IEnumerable<IDimensionLoader> dimensiones,
            IEnumerable<IFactLoader> hechos, IOptions<WorkerOptions> options, IHostApplicationLifetime lifetime,
            ILogger<EtlWorker> logger)
        {
            _extractores = extractores;
            _dimensiones = dimensiones;
            _hechos = hechos;
            _options = options.Value;
            _lifetime = lifetime;
            _logger = logger;
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            while (!stoppingToken.IsCancellationRequested)
            {
                await EjecutarExtraccionAsync(stoppingToken);
                var dimensionesCorrectas = await EjecutarCargaDimensionesAsync(stoppingToken);
                await EjecutarCargaHechosAsync(dimensionesCorrectas, stoppingToken);

                if (_options.IntervaloMinutos <= 0)
                    break;

                _logger.LogInformation("Próxima ejecución en {Minutos} minutos.", _options.IntervaloMinutos);
                await Task.Delay(TimeSpan.FromMinutes(_options.IntervaloMinutos), stoppingToken);
            }

            _lifetime.StopApplication();
        }

        private async Task EjecutarExtraccionAsync(CancellationToken cancellationToken)
        {
            var extractores = _extractores.ToList();
            if (extractores.Count == 0)
            {
                _logger.LogWarning("No hay fuentes habilitadas en la configuración.");
                return;
            }

            _logger.LogInformation("Iniciando extracción de {Cantidad} fuentes: {Fuentes}",
                extractores.Count, string.Join(", ", extractores.Select(e => e.Nombre)));

            var total = Stopwatch.StartNew();

            var resultados = new List<(bool Ok, int Filas)>();
            foreach (var etapa in extractores.GroupBy(e => e.Orden).OrderBy(g => g.Key))
            {
                _logger.LogInformation("Etapa {Orden}: {Fuentes}", etapa.Key, string.Join(", ", etapa.Select(e => e.Nombre)));
                resultados.AddRange(await Task.WhenAll(etapa.Select(e => ExtraerFuenteAsync(e, cancellationToken))));
            }

            total.Stop();
            _logger.LogInformation("Extracción finalizada en {Ms} ms: {Ok} fuentes correctas, {Error} con error, {Filas} filas en total.",
                total.ElapsedMilliseconds, resultados.Count(r => r.Ok), resultados.Count(r => !r.Ok), resultados.Sum(r => r.Filas));
        }

        private async Task<(bool Ok, int Filas)> ExtraerFuenteAsync(IExtractor extractor, CancellationToken cancellationToken)
        {
            var reloj = Stopwatch.StartNew();
            try
            {
                _logger.LogInformation("{Fuente}: extrayendo...", extractor.Nombre);
                var filas = await extractor.ExtraerAsync(cancellationToken);
                _logger.LogInformation("{Fuente}: {Filas} filas extraídas en {Ms} ms.", extractor.Nombre, filas, reloj.ElapsedMilliseconds);
                return (true, filas);
            }
            catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
            {
                _logger.LogWarning("{Fuente}: extracción cancelada.", extractor.Nombre);
                return (false, 0);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "{Fuente}: error durante la extracción después de {Ms} ms.", extractor.Nombre, reloj.ElapsedMilliseconds);
                return (false, 0);
            }
        }

        private async Task<bool> EjecutarCargaDimensionesAsync(CancellationToken cancellationToken)
        {
            var dimensiones = _dimensiones.ToList();
            if (dimensiones.Count == 0)
            {
                _logger.LogWarning("La carga de dimensiones está deshabilitada en la configuración.");
                return false;
            }

            _logger.LogInformation("Iniciando carga de {Cantidad} dimensiones: {Dimensiones}",
                dimensiones.Count, string.Join(", ", dimensiones.Select(d => d.Nombre)));

            var total = Stopwatch.StartNew();
            var resultados = await Task.WhenAll(dimensiones.Select(d => CargarTablaAsync(d.Nombre, d.CargarAsync, cancellationToken)));
            total.Stop();

            var correctas = resultados.OfType<ResultadoCarga>().ToList();
            _logger.LogInformation("Carga de dimensiones finalizada en {Ms} ms: {Ok} correctas, {Error} con error, {Insertadas} filas insertadas y {Actualizadas} actualizadas.",
                total.ElapsedMilliseconds, correctas.Count, resultados.Length - correctas.Count,
                correctas.Sum(r => r.Insertadas), correctas.Sum(r => r.Actualizadas));

            return correctas.Count == resultados.Length;
        }

        private async Task EjecutarCargaHechosAsync(bool dimensionesCorrectas, CancellationToken cancellationToken)
        {
            var hechos = _hechos.ToList();
            if (hechos.Count == 0)
            {
                _logger.LogWarning("La carga de hechos está deshabilitada en la configuración.");
                return;
            }

            // Los hechos dependen de las dimensiones: sin ellas se descartarían opiniones válidas.
            if (!dimensionesCorrectas)
            {
                _logger.LogWarning("Se omite la carga de hechos porque la carga de dimensiones no terminó correctamente.");
                return;
            }

            _logger.LogInformation("Iniciando carga de {Cantidad} tablas de hechos: {Hechos}",
                hechos.Count, string.Join(", ", hechos.Select(h => h.Nombre)));

            var total = Stopwatch.StartNew();
            var correctas = new List<ResultadoCarga>();
            foreach (var hecho in hechos)
            {
                var resultado = await CargarTablaAsync(hecho.Nombre, hecho.CargarAsync, cancellationToken);
                if (resultado is null)
                    break;

                correctas.Add(resultado);
            }
            total.Stop();

            _logger.LogInformation("Carga de hechos finalizada en {Ms} ms: {Ok} correctas, {Error} con error, {Insertadas} filas insertadas, {Actualizadas} actualizadas y {Descartadas} descartadas.",
                total.ElapsedMilliseconds, correctas.Count, hechos.Count - correctas.Count,
                correctas.Sum(r => r.Insertadas), correctas.Sum(r => r.Actualizadas), correctas.Sum(r => r.Descartadas));
        }

        private async Task<ResultadoCarga?> CargarTablaAsync(string tabla, Func<CancellationToken, Task<ResultadoCarga>> cargar,
            CancellationToken cancellationToken)
        {
            var reloj = Stopwatch.StartNew();
            try
            {
                _logger.LogInformation("{Tabla}: cargando...", tabla);
                var resultado = await cargar(cancellationToken);

                _logger.LogInformation("{Tabla}: {Leidas} leídas, {Insertadas} insertadas, {Actualizadas} actualizadas, {Descartadas} descartadas y {SinCambios} sin cambios en {Ms} ms.",
                    tabla, resultado.Leidas, resultado.Insertadas, resultado.Actualizadas, resultado.Descartadas, resultado.SinCambios, reloj.ElapsedMilliseconds);

                return resultado;
            }
            catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
            {
                _logger.LogWarning("{Tabla}: carga cancelada.", tabla);
                return null;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "{Tabla}: error durante la carga después de {Ms} ms.", tabla, reloj.ElapsedMilliseconds);
                return null;
            }
        }
    }
}
