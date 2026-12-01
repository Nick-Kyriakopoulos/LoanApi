namespace LoanApi.Api.Data.Entities;

public class Loan
{
    public int Id { get; set; }
    public int ApplicationId { get; set; }
    public decimal Principal { get; set; }
    public DateOnly StartDate { get; set; }
    public decimal Balance { get; set; }

    public LoanApplication Application { get; set; } = null!;
    public List<Installment> Installments { get; set; } = [];
}
