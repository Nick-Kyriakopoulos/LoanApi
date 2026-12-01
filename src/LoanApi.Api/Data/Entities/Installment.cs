namespace LoanApi.Api.Data.Entities;

public class Installment
{
    public int Id { get; set; }
    public int LoanId { get; set; }
    public int InstallmentNo { get; set; }
    public DateOnly DueDate { get; set; }
    public decimal Amount { get; set; }
    public DateTime? PaidAt { get; set; }

    public Loan Loan { get; set; } = null!;
}
