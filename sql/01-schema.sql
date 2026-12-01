CREATE DATABASE LoanDb;
GO
USE LoanDb;
GO

CREATE TABLE Customers (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    FullName NVARCHAR(200) NOT NULL,
    TaxNumber CHAR(9) NOT NULL CONSTRAINT UQ_Customers_TaxNumber UNIQUE,
    Email NVARCHAR(256) NULL,
    CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_Customers_CreatedAt DEFAULT SYSUTCDATETIME()
);

CREATE TABLE LoanApplications (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    CustomerId INT NOT NULL CONSTRAINT FK_LoanApplications_Customers REFERENCES Customers(Id),
    Amount DECIMAL(18,2) NOT NULL CONSTRAINT CK_LoanApplications_Amount CHECK (Amount > 0),
    TermMonths INT NOT NULL CONSTRAINT CK_LoanApplications_Term CHECK ( TermMonths BETWEEN 6 AND 360 ),
    InterestRate DECIMAL(5,2) NOT NULL CONSTRAINT CK_LoanApplications_Rate CHECK (InterestRate >= 0),
    Status NVARCHAR(20) NOT NULL CONSTRAINT DF_LoanApplications_Status DEFAULT 'Pending'
        CONSTRAINT CK_LoanApplications_Status CHECK (Status IN ('Pending', 'Approved', 'Rejected')),
    SubmittedAt DATETIME2 NOT NULL CONSTRAINT DF_LoanApplications_SubmittedAt DEFAULT SYSUTCDATETIME(),
    DecidedAt DATETIME2 NULL,
    RowVersion ROWVERSION
);

CREATE TABLE  Loans (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    ApplicationId INT NOT NULL CONSTRAINT UQ_Loans_ApplicationId UNIQUE 
                    CONSTRAINT FK_Loans_LoanApplications REFERENCES LoanApplications(Id),
    Principal DECIMAL(18,2) NOT NULL,
    StartDate DATE NOT NULL ,
    Balance DECIMAL(18,2) NOT NULL CONSTRAINT CK_Loans_Balance CHECK (Balance >= 0)
);

CREATE TABLE Installments (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    LoanId INT NOT NULL CONSTRAINT FK_Installments_Loans REFERENCES Loans(Id),
    InstallmentNo INT NOT NULL,
    DueDate DATE NOT NULL,
    Amount DECIMAL(18,2) NOT NULL,
    PaidAt DATETIME2 NULL,
    CONSTRAINT UQ_Installments_Loan_No UNIQUE (LoanId, InstallmentNo)
);
GO
