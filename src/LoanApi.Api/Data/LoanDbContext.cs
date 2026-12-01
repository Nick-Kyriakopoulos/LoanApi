using LoanApi.Api.Data.Entities;
using Microsoft.EntityFrameworkCore;

namespace LoanApi.Api.Data;

public class LoanDbContext(DbContextOptions<LoanDbContext> options) : DbContext(options)
{
    public DbSet<Customer> Customers => Set<Customer>();
    public DbSet<LoanApplication> LoanApplications => Set<LoanApplication>();
    public DbSet<Loan> Loans => Set<Loan>();
    public DbSet<Installment> Installments => Set<Installment>();

    // Το schema το ορίζει το sql/01-schema.sql. Τα mappings πρέπει να συμφωνούν με αυτό.
    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<Customer>(entity =>
        {
            entity.Property(c => c.FullName).HasMaxLength(200);
            entity.Property(c => c.TaxNumber).HasColumnType("char(9)");
            entity.Property(c => c.Email).HasMaxLength(256);
            entity.Property(c => c.CreatedAt).HasDefaultValueSql("SYSUTCDATETIME()");

            entity.HasIndex(c => c.TaxNumber).IsUnique().HasDatabaseName("UQ_Customers_TaxNumber");
        });

        modelBuilder.Entity<LoanApplication>(entity =>
        {
            entity.Property(a => a.Amount).HasPrecision(18, 2);
            entity.Property(a => a.InterestRate).HasPrecision(5, 2);
            entity.Property(a => a.Status).HasMaxLength(20).HasDefaultValue("Pending");
            entity.Property(a => a.SubmittedAt).HasDefaultValueSql("SYSUTCDATETIME()");
            entity.Property(a => a.RowVersion).IsRowVersion();

            entity.HasOne(a => a.Customer)
                .WithMany(c => c.Applications)
                .HasForeignKey(a => a.CustomerId)
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<Loan>(entity =>
        {
            entity.Property(l => l.Principal).HasPrecision(18, 2);
            entity.Property(l => l.Balance).HasPrecision(18, 2);

            // Το πολύ ένα δάνειο ανά αίτηση
            entity.HasOne(l => l.Application)
                .WithOne(a => a.Loan)
                .HasForeignKey<Loan>(l => l.ApplicationId)
                .OnDelete(DeleteBehavior.Restrict);

            entity.HasIndex(l => l.ApplicationId).IsUnique().HasDatabaseName("UQ_Loans_ApplicationId");
        });

        modelBuilder.Entity<Installment>(entity =>
        {
            entity.Property(i => i.Amount).HasPrecision(18, 2);

            entity.HasOne(i => i.Loan)
                .WithMany(l => l.Installments)
                .HasForeignKey(i => i.LoanId)
                .OnDelete(DeleteBehavior.Restrict);

            entity.HasIndex(i => new { i.LoanId, i.InstallmentNo })
                .IsUnique()
                .HasDatabaseName("UQ_Installments_Loan_No");
        });
    }
}
