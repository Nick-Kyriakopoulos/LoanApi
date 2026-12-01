namespace LoanApi.Api.Data.Entities;

public class LoanApplication
{
    public int Id { get; set; }
    public int CustomerId { get; set; }
    public decimal Amount { get; set; }
    public int TermMonths { get; set; }
    public decimal InterestRate { get; set; }
    public string Status { get; set; } = null!;
    public DateTime SubmittedAt { get; set; }
    public DateTime? DecidedAt { get; set; }
    public byte[] RowVersion { get; set; } = null!;

    public Customer Customer { get; set; } = null!;
    public Loan? Loan { get; set; }
}
