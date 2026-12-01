using LoanApi.Api.Data;
using LoanApi.Api.Data.Entities;
using Microsoft.Data.SqlClient;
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

    debug.MapGet("/n-plus-one", async (LoanDbContext db, ILogger<Program> logger) =>
    {
        // Α. N+1: ένα query για τους πελάτες και ένα επιπλέον για κάθε πελάτη
        logger.LogInformation("--- N+1: start ---");
        var customers = await db.Customers.AsNoTracking().ToListAsync();
        var fromLoop = new List<object>();
        foreach (var c in customers)
        {
            var count = await db.LoanApplications.CountAsync(a => a.CustomerId == c.Id);
            fromLoop.Add(new { c.Id, Applications = count });
        }
        logger.LogInformation("--- N+1: end ---");

        // Β. Include: πελάτες και αιτήσεις με ένα query
        logger.LogInformation("--- Include: start ---");
        var customersWithApplications = await db.Customers.AsNoTracking().Include(c => c.Applications).ToListAsync();
        var fromInclude = customersWithApplications.Select(c => new { c.Id, Applications = c.Applications.Count }).ToList();
        logger.LogInformation("--- Include: end ---");

        return Results.Ok(new { fromLoop, fromInclude });
    });

    debug.MapPost("/applications/{id:int}/approve", async (int id, LoanDbContext db) =>
    {
        try
        {
            // Το {id} γίνεται παράμετρος του SQL, όχι κείμενο: ασφαλές από SQL injection
            await db.Database.ExecuteSqlAsync($"EXEC dbo.usp_ApproveApplication @ApplicationId = {id}");
            return Results.Ok(new { ApplicationId = id, Status = "Approved" });
        }
        catch (SqlException ex) when (ex.Number == 50001)
        {
            // Επιχειρησιακό λάθος της procedure (THROW 50001): η αίτηση δεν υπάρχει ή δεν είναι Pending
            return Results.Problem(detail: ex.Message, statusCode: StatusCodes.Status409Conflict);
        }
    });

    debug.MapPost("/concurrency/{id:int}", async (int id, LoanDbContext db, DbContextOptions<LoanDbContext> options) =>
    {
        // Δύο χρήστες: δύο contexts, άρα δύο ανεξάρτητοι change trackers
        await using var db2 = new LoanDbContext(options);

        var first = await db.LoanApplications.FirstOrDefaultAsync(a => a.Id == id);
        var second = await db2.LoanApplications.FirstOrDefaultAsync(a => a.Id == id);
        if (first is null || second is null)
        {
            return Results.NotFound();
        }

        if (first.Status != "Pending")
        {
            return Results.Problem(
                detail: "Οι όροι αλλάζουν μόνο όσο η αίτηση είναι Pending.",
                statusCode: StatusCodes.Status409Conflict);
        }

        // Ο πρώτος αποθηκεύει κανονικά: ο SQL Server δίνει νέο RowVersion
        first.InterestRate += 0.10m;
        await db.SaveChangesAsync();

        try
        {
            // Ο δεύτερος στέλνει το παλιό RowVersion στο WHERE: 0 γραμμές, άρα exception αντί για lost update
            second.InterestRate += 0.20m;
            await db2.SaveChangesAsync();
            return Results.Ok();
        }
        catch (DbUpdateConcurrencyException ex)
        {
            var entry = ex.Entries.Single();
            var original = entry.OriginalValues.GetValue<byte[]>(nameof(LoanApplication.RowVersion));

            // null αν η γραμμή έχει διαγραφεί στο μεταξύ
            var databaseValues = await entry.GetDatabaseValuesAsync();
            var current = databaseValues?.GetValue<byte[]>(nameof(LoanApplication.RowVersion));

            return Results.Problem(
                detail: "Η αίτηση άλλαξε από άλλον χρήστη. Διάβασέ την ξανά και δοκίμασε πάλι.",
                statusCode: StatusCodes.Status409Conflict,
                extensions: new Dictionary<string, object?>
                {
                    ["originalRowVersion"] = "0x" + Convert.ToHexString(original),
                    ["databaseRowVersion"] = current is null ? null : "0x" + Convert.ToHexString(current)
                });
        }
    });

    debug.MapPost("/customers/{id:int}/reset-name", async (int id, LoanDbContext db) =>
    {
        // Ένα UPDATE κατευθείαν στη βάση: χωρίς φόρτωση, change tracker και SaveChanges
        var updatedRows = await db.Customers
            .Where(c => c.Id == id)
            .ExecuteUpdateAsync(setters => setters.SetProperty(c => c.FullName, "Nick Kyriakopoulos"));

        return updatedRows == 0 ? Results.NotFound() : Results.Ok(new { updatedRows });
    });

    debug.MapDelete("/customers/{id:int}", async (int id, LoanDbContext db) =>
    {
        // Ο έλεγχος για αιτήσεις μπαίνει στο WHERE του ίδιου DELETE
        var deletedRows = await db.Customers
            .Where(c => c.Id == id && !c.Applications.Any())
            .ExecuteDeleteAsync();

        return deletedRows == 0 ? Results.NotFound() : Results.Ok(new { deletedRows });
    });

    debug.MapPost("/transaction-rollback", async (LoanDbContext db) =>
    {
        await using var tx = await db.Database.BeginTransactionAsync();

        var customer = new Customer
        {
            FullName = "Nick Kyriakopoulos",
            TaxNumber = Random.Shared.Next(100_000_000, 1_000_000_000).ToString(),
            Email = "nick.kyriakopoulos@example.com"
        };
        db.Customers.Add(customer);
        await db.SaveChangesAsync();

        // Το Id του πελάτη υπάρχει ήδη, παρόλο που η transaction είναι ακόμα ανοιχτή
        db.LoanApplications.Add(new LoanApplication
        {
            CustomerId = customer.Id,
            Amount = 10_000m,
            TermMonths = 48,
            InterestRate = 6.50m,
            Status = "Pending"
        });
        await db.SaveChangesAsync();

        await tx.RollbackAsync();

        // Το rollback αφορά μόνο τη βάση: ο change tracker έχει ακόμα τα entities ως Unchanged
        db.ChangeTracker.Clear();
        var existsAfterRollback = await db.Customers.AsNoTracking().AnyAsync(c => c.Id == customer.Id);

        return Results.Ok(new { customer.Id, existsAfterRollback });
    });
}

app.UseHttpsRedirection();

app.UseAuthorization();

app.MapControllers();

app.Run();
