using LoanApi.Api.Data;
using LoanApi.Api.Data.Entities;
using Microsoft.EntityFrameworkCore;

var builder = WebApplication.CreateBuilder(args);

// Add services to the container.

builder.Services.AddControllers();

var connectionString = builder.Configuration.GetConnectionString("LoanDb")
    ?? throw new InvalidOperationException("Connection string 'LoanDb' not found. Set it with dotnet user-secrets.");

builder.Services.AddDbContext<LoanDbContext>(options =>
{
    options.UseSqlServer(connectionString);
    
    if (builder.Environment.IsDevelopment())
    {
        options.EnableSensitiveDataLogging();   
        options.EnableDetailedErrors();
    }
});

// Learn more about configuring OpenAPI at https://aka.ms/aspnet/openapi
builder.Services.AddOpenApi();

var app = builder.Build();

// Configure the HTTP request pipeline.
if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();

    var debug = app.MapGroup("/debug");

    debug.MapPost("/customers", async (LoanDbContext db) =>
    {
        var customer = new Customer
        {
            FullName = "Nick Kyriakopoulos",
            TaxNumber = Random.Shared.Next(100_000_000, 1_000_000_000).ToString(),
            Email = "nick.kyriakopoulos@example.com"
        };

        db.Customers.Add(customer);
        await db.SaveChangesAsync();

        return Results.Ok(new { customer.Id, customer.CreatedAt });
    });

    debug.MapPost("/tracking/{id:int}", async (int id, LoanDbContext db) =>
    {
        var tracked = await db.Customers.FirstOrDefaultAsync(c => c.Id == id);
        if (tracked is null)
        {
            return Results.NotFound();
        }

        tracked.FullName += " (tracked)";
        var trackedState = db.Entry(tracked).State.ToString();
        var trackedRows = await db.SaveChangesAsync();

        var untracked = await db.Customers.AsNoTracking().FirstAsync(c => c.Id == id);
        untracked.FullName += " (untracked)";
        var untrackedState = db.Entry(untracked).State.ToString();
        var untrackedRows = await db.SaveChangesAsync();

        return Results.Ok(new { trackedState, trackedRows, untrackedState, untrackedRows });
    });
    
    debug.MapGet("/queryable", async (LoanDbContext db, ILogger<Program> logger) =>
    {
        // Α. IQueryable
        IQueryable<LoanApplication> query = db.LoanApplications.Where(a => a.Amount > 10_000m);
        query = query.Where(a => a.Status == "Pending");
        logger.LogInformation("--- A: query built ---");
        var fromQueryable = await query.ToListAsync();

        // Β. IEnumerable: ίδια φίλτρα, διαφορετικός τύπος μεταβλητής
        IEnumerable<LoanApplication> enumerable = db.LoanApplications.Where(a => a.Amount > 10_000m);
        enumerable = enumerable.Where(a => a.Status == "Pending");
        logger.LogInformation("--- B: enumerable built ---");
        var fromEnumerable = enumerable.ToList();

        return Results.Ok(new { A = fromQueryable.Count, B = fromEnumerable.Count });
    });
}

app.UseHttpsRedirection();

app.UseAuthorization();

app.MapControllers();

app.Run();
