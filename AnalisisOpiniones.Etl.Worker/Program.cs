using AnalisisOpiniones.Etl.Infrastructure;
using AnalisisOpiniones.Etl.Worker;

var builder = Host.CreateApplicationBuilder(args);

builder.Services.Configure<WorkerOptions>(builder.Configuration.GetSection(WorkerOptions.Seccion));
builder.Services.AddExtraccion(builder.Configuration);
builder.Services.AddCargaDimensiones(builder.Configuration);
builder.Services.AddCargaHechos(builder.Configuration);
builder.Services.AddHostedService<EtlWorker>();

var host = builder.Build();
host.Run();
