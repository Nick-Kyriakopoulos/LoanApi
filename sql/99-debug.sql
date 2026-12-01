USE LoanDb;

SELECT (SELECT COUNT(*) FROM Customers) AS Customers,
       (SELECT COUNT(*) FROM LoanApplications) AS Applications;

SELECT name, definition
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID('LoanApplications');

SELECT name, TYPE_NAME(system_type_id) AS type, precision, scale
FROM sys.columns
WHERE object_id = OBJECT_ID('LoanApplications');

-- Δοκιμαστικό INSERT: το ROLLBACK το αναιρεί, δεν μένει γραμμή στον πίνακα
SET XACT_ABORT ON;   -- αν βγει λάθος, το transaction ακυρώνεται αυτόματα
BEGIN TRAN;

INSERT INTO LoanApplications (CustomerId, Amount, TermMonths, InterestRate, Status)
VALUES (1, 1000.00, 12, 6.50, 'Pending');

-- Η γραμμή φαίνεται εδώ, όσο το transaction είναι ανοιχτό
SELECT * FROM LoanApplications WHERE Id = SCOPE_IDENTITY();

ROLLBACK;

-- Έλεγχος: πληρωμές στο μέλλον;
SELECT LoanId, InstallmentNo, DueDate, PaidAt
FROM Installments
WHERE PaidAt > GETDATE();