namespace AnalisisOpiniones.Etl.Core.Hechos
{
    public record FactOpinion(
        string TablaOrigen,
        int IdOrigen,
        int IdCliente,
        int IdProducto,
        DateTime Fecha,
        string Canal,
        string? Clasificacion,
        decimal? Puntaje,
        int? IdFuente,
        string TipoFuente,
        string? Comentario);
}
