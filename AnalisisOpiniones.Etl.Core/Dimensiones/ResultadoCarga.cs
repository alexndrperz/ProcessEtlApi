namespace AnalisisOpiniones.Etl.Core.Dimensiones
{
    public record ResultadoCarga(int Leidas, int Insertadas, int Actualizadas, int Descartadas = 0)
    {
        public int SinCambios => Math.Max(Leidas - Insertadas - Actualizadas - Descartadas, 0);
    }
}
