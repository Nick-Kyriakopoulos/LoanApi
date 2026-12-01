namespace LoanApi.Api.Data.Entities;

public class Customer
{
    public int Id { get; set; }
    public string FullName { get; set; } = null!;
    public string TaxNumber { get; set; } = null!;
    public string? Email { get; set; }
    public DateTime CreatedAt { get; set; }
    
    public List<LoanApplication> Applications { get; set; } = [];
}