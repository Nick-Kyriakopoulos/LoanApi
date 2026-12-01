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
}

app.UseHttpsRedirection();

app.UseAuthorization();

app.MapControllers();

app.Run();
