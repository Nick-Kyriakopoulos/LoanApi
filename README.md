# LoanApi

A loan origination practice project built with ASP.NET Core, EF Core and SQL Server.
It covers loan applications, approvals, loans and installment payments.

## Status

| Part | State |
|---|---|
| SQL schema, seed data, exercises | Done |
| Stored procedures for approval and payment | Done |
| EF Core entity classes | Done |
| `DbContext` and mappings | Done |
| API endpoints | Not yet |

The API project starts with the `DbContext` registered, but exposes no business endpoints yet.

## Tech stack

- .NET 10 / ASP.NET Core Web API with OpenAPI
- Entity Framework Core 10 (SQL Server provider)
- SQL Server

## Project structure

```
LoanApi.slnx
sql/
  01-schema.sql         Database, tables and constraints
  02-seed.sql           Sample data (fictional)
  03-exercises.sql      Queries: joins, aggregation, window functions
  04-transactions.sql   Transactions, stored procedures, indexing
  99-debug.sql          Ad hoc checks
src/LoanApi.Api/
  Data/LoanDbContext.cs EF Core context and mappings
  Data/Entities/        EF Core entity classes
  Program.cs            Application startup
```

## Data model

```mermaid
erDiagram
    Customers ||--o{ LoanApplications : submits
    LoanApplications ||--o| Loans : "becomes"
    Loans ||--o{ Installments : "is repaid by"
```

- **Customers**: unique tax number.
- **LoanApplications**: status is `Pending`, `Approved` or `Rejected`; term is 6 to 360 months; has a `ROWVERSION` column for optimistic concurrency.
- **Loans**: at most one per application; the balance cannot go negative.
- **Installments**: unique number within each loan.

## Getting started

### Prerequisites

- [.NET 10 SDK](https://dotnet.microsoft.com/download)
- A SQL Server instance (the examples use `localhost,1433`)
- `sqlcmd`, or any SQL client

### 1. Create the database

Run from the repository root. `sqlcmd` prompts for the password, and `-C` trusts the local server certificate.

```bat
sqlcmd -S localhost,1433 -U <user> -C -b -i sql\01-schema.sql
sqlcmd -S localhost,1433 -U <user> -C -b -i sql\02-seed.sql
```

The schema script is meant to run once. The seed script makes no changes if applications already exist.
The SQL scripts own the schema, so do not run EF Core migrations against this database.

### 2. Set the connection string

It is kept in User Secrets, outside the repository. The API will not start without it.

```bat
dotnet user-secrets set "ConnectionStrings:LoanDb" "Server=localhost,1433;Database=LoanDb;User Id=<user>;Password=<password>;TrustServerCertificate=True" --project src\LoanApi.Api
```

Never commit real credentials.

### 3. Run the API

```bat
dotnet run --project src\LoanApi.Api --launch-profile https
```

In Development, the OpenAPI document is at `https://localhost:7205/openapi/v1.json`.

## SQL highlights

- **Queries**: `LEFT JOIN` vs `NOT EXISTS` vs `NOT IN` with `NULL`, `GROUP BY` / `HAVING`, overdue installments, `ROW_NUMBER` / `RANK` / `DENSE_RANK`, running totals.
- **`usp_ApproveApplication`**: approves a pending application and creates the loan and its installments in one transaction. The last installment absorbs the rounding difference, so installments always add up to the principal.
- **`usp_PayNextInstallment`**: pays the oldest unpaid installment and updates the balance, using `UPDLOCK` when selecting it.
- **Indexing**: a covering index on `Installments`, with `STATISTICS IO` on to compare reads before and after.

Installments split the principal evenly; interest is not included in the calculation.

Run `03-exercises.sql` and `04-transactions.sql` statement by statement against `LoanDb`.
`04-transactions.sql` changes data and uses fixed IDs: it expects a freshly seeded database, where application `3` is `Pending` and approving it creates loan `21`. Run it in order, or adjust the IDs.
