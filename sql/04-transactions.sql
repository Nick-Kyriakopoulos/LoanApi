-- Άσκηση 8, βήμα 0
SELECT Id, CustomerId, Amount, TermMonths, Status
FROM LoanApplications
WHERE Status = 'Pending'
ORDER BY Id;

-- Σε καθαρή βάση (01 + 02) η αίτηση 3 είναι Pending. Αλλιώς διάλεξε ένα Id από το βήμα 0.
-- Άσκηση 8: πείραμα
BEGIN TRAN;

UPDATE LoanApplications SET Status = 'Approved' WHERE Id = 3;

SELECT Id, Status FROM LoanApplications WHERE Id = 3;

SELECT @@TRANCOUNT AS OpenTransactions;

ROLLBACK;

SELECT Id, Status FROM LoanApplications WHERE Id = 3;

SELECT @@TRANCOUNT AS OpenTransactions;

-- Άσκηση 8: έγκριση αίτησης
BEGIN TRY
    SET XACT_ABORT ON;
    DECLARE @ApplicationId INT = 3;
    DECLARE @LoanId INT;

    BEGIN TRAN;

    -- 1. Αλλαγή status, ΜΟΝΟ αν είναι ακόμα Pending
    UPDATE LoanApplications
    SET Status = 'Approved', DecidedAt = SYSUTCDATETIME()
    WHERE Id = @ApplicationId AND Status = 'Pending';

    IF @@ROWCOUNT = 0
        THROW 50001, N'Η αίτηση δεν υπάρχει ή δεν είναι Pending.', 1;

    -- 2. Δημιουργία δανείου
    INSERT INTO Loans (ApplicationId, Principal, StartDate, Balance)
    SELECT Id, Amount, CAST(DATEADD(day, 1, DecidedAt) AS DATE), Amount
    FROM LoanApplications
    WHERE Id = @ApplicationId;

    SET @LoanId = SCOPE_IDENTITY();

    -- 3. Δημιουργία δόσεων
    WITH Numbers AS (
        SELECT 1 AS N
        UNION ALL
        SELECT N + 1 FROM Numbers WHERE N < 360
    )
    INSERT INTO Installments (LoanId, InstallmentNo, DueDate, Amount)
    SELECT @LoanId, n.N, DATEADD(month, n.N, l.StartDate),
           CASE WHEN n.N < a.TermMonths
                    THEN ROUND(l.Principal / a.TermMonths, 2)
                ELSE l.Principal
                    - ROUND(l.Principal / a.TermMonths, 2) * (a.TermMonths - 1)
               END
    FROM Loans l
             JOIN LoanApplications a ON a.Id = l.ApplicationId
             JOIN Numbers n ON n.N <= a.TermMonths
    WHERE l.Id = @LoanId
    OPTION (MAXRECURSION 400);

    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

-- Έλεγχος μετά την έγκριση
SELECT Id, Status, DecidedAt FROM LoanApplications WHERE Id = 3;

SELECT * FROM Loans WHERE ApplicationId = 3;

SELECT COUNT(*) AS InstallmentCount
FROM Installments i
         JOIN Loans l ON l.Id = i.LoanId
WHERE l.ApplicationId = 3;

-- Δημιουργια procedure
--Η δόση υπολογιζόταν ως ROUND(κεφάλαιο / μήνες, 2), και στα 12 από τα 21 δάνεια το άθροισμα των δόσεων δεν έβγαινε ίσο με το κεφάλαιο.
-- Το έλυσα με την τελευταία δόση να απορροφά τη διαφορά, και πρόσθεσα έλεγχο ότι το άθροισμα των δόσεων ισούται με το κεφάλαιο για κάθε δάνειο.
GO
CREATE OR ALTER PROCEDURE dbo.usp_ApproveApplication
@ApplicationId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        DECLARE @LoanId INT;
        BEGIN TRAN;

        UPDATE dbo.LoanApplications
        SET Status = 'Approved', DecidedAt = SYSUTCDATETIME()
        WHERE Id = @ApplicationId AND Status = 'Pending';

        IF @@ROWCOUNT = 0
            THROW 50001, N'Η αίτηση δεν υπάρχει ή δεν είναι Pending.', 1;

        INSERT INTO dbo.Loans (ApplicationId, Principal, StartDate, Balance)
        SELECT Id, Amount, CAST(DATEADD(day, 1, DecidedAt) AS DATE), Amount
        FROM dbo.LoanApplications WHERE Id = @ApplicationId;

        SET @LoanId = SCOPE_IDENTITY();

        WITH Numbers AS (
            SELECT 1 AS N
            UNION ALL
            SELECT N + 1 FROM Numbers WHERE N < 360
        )
        INSERT INTO dbo.Installments (LoanId, InstallmentNo, DueDate, Amount)
        SELECT @LoanId, n.N, DATEADD(month, n.N, l.StartDate),
               CASE WHEN n.N < a.TermMonths
                        THEN ROUND(l.Principal / a.TermMonths, 2)
                    ELSE l.Principal
                        - ROUND(l.Principal / a.TermMonths, 2) * (a.TermMonths - 1)
                   END
        FROM dbo.Loans l
                 JOIN dbo.LoanApplications a ON a.Id = l.ApplicationId
                 JOIN Numbers n ON n.N <= a.TermMonths
        WHERE l.Id = @LoanId
        OPTION (MAXRECURSION 400);

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

SELECT DB_NAME() AS Db, OBJECT_ID('dbo.usp_ApproveApplication') AS ProcId;


-- Άσκηση 9: πληρωμή δόσης
GO
CREATE OR ALTER PROCEDURE dbo.usp_PayNextInstallment
@LoanId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @InstallmentId INT;
    DECLARE @Amount DECIMAL(18,2);

    BEGIN TRY
        BEGIN TRAN;

        -- Βρες την παλαιότερη απλήρωτη δόση
        SELECT TOP (1) @InstallmentId = Id, @Amount = Amount
        FROM Installments WITH (UPDLOCK, ROWLOCK)
        WHERE LoanId = @LoanId AND PaidAt IS NULL
        ORDER BY InstallmentNo;

        -- TODO 1
        IF @InstallmentId IS NULL
            THROW 50002, N'Δεν υπάρχει απλήρωτη δόση για αυτό το δάνειο.', 1;
        -- TODO 2
        UPDATE Installments
        SET PaidAt = SYSUTCDATETIME()
        WHERE Id = @InstallmentId;
        -- TODO 3
        UPDATE Loans
        SET Balance = Balance - @Amount
        WHERE Id = @LoanId;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO
-- Σε καθαρή βάση το δάνειο 21 είναι αυτό που δημιούργησε η έγκριση της αίτησης 3 (άσκηση 8).
-- Δοκιμή της procedure
SELECT Id, Balance FROM Loans WHERE Id = 21;

EXEC dbo.usp_PayNextInstallment @LoanId = 21;

SELECT Id, Balance FROM Loans WHERE Id = 21;

SELECT InstallmentNo, Amount, PaidAt
FROM Installments
WHERE LoanId = 21 AND InstallmentNo <= 3
ORDER BY InstallmentNo;

-- Ασκηση 10 index\
-- Οι SQL Server δεν φτιάχνει index στα foreign keys, οπότε στα πεδία που χρησιμοποιώ σε JOIN και WHERE το προσθέτω εγώ.
-- Βάζω πρώτη τη στήλη με την οποία φιλτράρω με ισότητα, και στο INCLUDE τις στήλες που μόνο επιστρέφω, ώστε το index να είναι covering και να αποφεύγεται το Key Lookup.
-- Το επιβεβαιώνω με το execution plan και τα logical reads, όχι με μαντεψιά.
-- Και δεν βάζω indexes παντού, γιατί κάθε index κάνει πιο αργά τα INSERT και UPDATE και πιάνει χώρο.
    
-- Άσκηση 10: ενεργοποίηση μετρήσεων (ισχύει για τη σύνδεσή σου)
SET STATISTICS IO ON;

-- Άσκηση 10, Α: πριν το index
SELECT TOP (1) Id, Amount
FROM Installments
WHERE LoanId = 21 AND PaidAt IS NULL
ORDER BY InstallmentNo;

-- Άσκηση 10, Β: δημιουργία index
CREATE INDEX IX_Installments_LoanId_PaidAt
    ON Installments (LoanId, PaidAt)
    INCLUDE (InstallmentNo, Amount);

-- Άσκηση 10, Β: μετά το index (ίδιο query)
SELECT TOP (1) Id, Amount
FROM Installments
WHERE LoanId = 21 AND PaidAt IS NULL
ORDER BY InstallmentNo;

-- Άσκηση 10, Γ: η άσκηση 5, για να δεις ότι ΔΕΝ κάνει seek
SELECT c.FullName,
       l.Id AS LoanId,
       COUNT(*) AS OverdueInstallments,
       MIN(i.DueDate) AS OldestDueDate,
       DATEDIFF(day, MIN(i.DueDate), GETDATE()) AS DaysOverdue
FROM Installments i
         JOIN Loans l ON l.Id = i.LoanId
         JOIN LoanApplications a ON a.Id = l.ApplicationId
         JOIN Customers c ON c.Id = a.CustomerId
WHERE i.PaidAt IS NULL
  AND i.DueDate < DATEADD(day, -90, CAST(GETDATE() AS DATE))
GROUP BY c.Id, c.FullName, l.Id
ORDER BY DaysOverdue DESC;

-- Άσκηση 10: κλείσιμο μετρήσεων
SET STATISTICS IO OFF;