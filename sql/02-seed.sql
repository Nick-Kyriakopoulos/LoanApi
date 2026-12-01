USE LoanDb;
GO

-- Τρέχει όσες φορές θέλεις: αν υπάρχουν ήδη αιτήσεις, δεν αλλάζει τίποτα.
-- Όλα γίνονται σε ένα transaction: ή μπαίνουν όλα ή τίποτα.
IF EXISTS (SELECT 1 FROM LoanApplications)
    PRINT N'Υπάρχουν ήδη αιτήσεις, το seed δεν άλλαξε τίποτα.';
ELSE
BEGIN
SET XACT_ABORT ON;
BEGIN TRAN;

-- Μόνο όσοι πελάτες λείπουν (σύγκριση με το ΑΦΜ)
INSERT INTO Customers (FullName, TaxNumber, Email)
SELECT v.FullName, v.TaxNumber, v.Email
FROM (VALUES
(N'Γιώργος Παπαδόπουλος', '100000001', 'g.papad@example.com'),
(N'Μαρία Νικολάου',       '100000002', 'm.nikolaou@example.com'),
(N'Κώστας Δημητρίου',     '100000003', NULL),
(N'Ελένη Γεωργίου',       '100000004', 'e.georgiou@example.com'),
(N'Νίκος Αντωνίου',       '100000005', 'n.antoniou@example.com'),
(N'Σοφία Κωνσταντίνου',   '100000006', NULL),
(N'Δημήτρης Ιωάννου',     '100000007', 'd.ioannou@example.com'),
(N'Κατερίνα Μιχαηλίδη',   '100000008', 'k.michailidi@example.com'),
(N'Παναγιώτης Βασιλείου', '100000009', NULL),
(N'Άννα Οικονόμου',       '100000010', 'a.oikonomou@example.com'),
(N'Χρήστος Μακρής',       '100000011', 'c.makris@example.com'),
(N'Βασιλική Λαμπράκη',    '100000012', NULL),
(N'Θανάσης Σταύρου',      '100000013', 't.stavrou@example.com'),
(N'Ιωάννα Καραγιάννη',    '100000014', 'i.karagianni@example.com'),
(N'Στέλιος Πετρόπουλος',  '100000015', NULL),
(N'Δέσποινα Αλεξίου',     '100000016', 'd.alexiou@example.com'),
(N'Μιχάλης Ζαχαρίου',     '100000017', 'm.zachariou@example.com'),
(N'Φωτεινή Ραφαηλίδη',    '100000018', NULL),
(N'Άγγελος Τσακίρης',     '100000019', 'a.tsakiris@example.com'),
(N'Ρένα Χατζή',           '100000020', NULL)
) AS v (FullName, TaxNumber, Email)
WHERE NOT EXISTS (SELECT 1 FROM Customers c WHERE c.TaxNumber = v.TaxNumber)
ORDER BY v.TaxNumber;

-- Το CustomerNo δεν είναι το Id: ο πελάτης βρίσκεται από το ΑΦΜ (1 -> 100000001)
INSERT INTO LoanApplications (CustomerId, Amount, TermMonths, InterestRate, Status, SubmittedAt, DecidedAt)
SELECT c.Id, v.Amount, v.TermMonths, v.InterestRate, v.Status, v.SubmittedAt, v.DecidedAt
FROM (VALUES
                                                                                                                (1,  15000.00, 60,  6.50, 'Approved', DATEADD(day, -400, SYSUTCDATETIME()), DATEADD(day, -398, SYSUTCDATETIME())),
                                                                                                                (1,   5000.00, 24,  8.90, 'Approved', DATEADD(day, -200, SYSUTCDATETIME()), DATEADD(day, -199, SYSUTCDATETIME())),
                                                                                                                (1,  30000.00, 120, 5.20, 'Pending',  DATEADD(day, -3,   SYSUTCDATETIME()), NULL),
                                                                                                                (2,  80000.00, 240, 3.90, 'Approved', DATEADD(day, -380, SYSUTCDATETIME()), DATEADD(day, -370, SYSUTCDATETIME())),
                                                                                                                (2,   2000.00, 12,  12.50,'Rejected', DATEADD(day, -50,  SYSUTCDATETIME()), DATEADD(day, -49,  SYSUTCDATETIME())),
                                                                                                                (3,  10000.00, 48,  7.10, 'Approved', DATEADD(day, -300, SYSUTCDATETIME()), DATEADD(day, -299, SYSUTCDATETIME())),
                                                                                                                (4,   7500.00, 36,  7.80, 'Approved', DATEADD(day, -250, SYSUTCDATETIME()), DATEADD(day, -248, SYSUTCDATETIME())),
                                                                                                                (4,  12000.00, 60,  6.90, 'Rejected', DATEADD(day, -90,  SYSUTCDATETIME()), DATEADD(day, -88,  SYSUTCDATETIME())),
                                                                                                                (5, 120000.00, 300, 3.50, 'Approved', DATEADD(day, -360, SYSUTCDATETIME()), DATEADD(day, -350, SYSUTCDATETIME())),
                                                                                                                (6,   3000.00, 12,  10.00,'Approved', DATEADD(day, -180, SYSUTCDATETIME()), DATEADD(day, -179, SYSUTCDATETIME())),
                                                                                                                (6,   4000.00, 18,  9.50, 'Pending',  DATEADD(day, -1,   SYSUTCDATETIME()), NULL),
                                                                                                                (7,  25000.00, 84,  5.90, 'Approved', DATEADD(day, -330, SYSUTCDATETIME()), DATEADD(day, -328, SYSUTCDATETIME())),
                                                                                                                (8,   9000.00, 36,  7.40, 'Approved', DATEADD(day, -220, SYSUTCDATETIME()), DATEADD(day, -219, SYSUTCDATETIME())),
                                                                                                                (8,   6000.00, 24,  8.20, 'Approved', DATEADD(day, -120, SYSUTCDATETIME()), DATEADD(day, -118, SYSUTCDATETIME())),
                                                                                                                (8,  50000.00, 180, 4.40, 'Rejected', DATEADD(day, -20,  SYSUTCDATETIME()), DATEADD(day, -18,  SYSUTCDATETIME())),
                                                                                                                (9,  18000.00, 60,  6.60, 'Approved', DATEADD(day, -290, SYSUTCDATETIME()), DATEADD(day, -289, SYSUTCDATETIME())),
                                                                                                                (10, 40000.00, 120, 4.90, 'Approved', DATEADD(day, -340, SYSUTCDATETIME()), DATEADD(day, -335, SYSUTCDATETIME())),
                                                                                                                (11,  1500.00, 6,   14.00,'Approved', DATEADD(day, -100, SYSUTCDATETIME()), DATEADD(day, -99,  SYSUTCDATETIME())),
                                                                                                                (11,  8000.00, 36,  7.70, 'Pending',  DATEADD(day, -5,   SYSUTCDATETIME()), NULL),
                                                                                                                (12, 22000.00, 72,  6.10, 'Approved', DATEADD(day, -260, SYSUTCDATETIME()), DATEADD(day, -258, SYSUTCDATETIME())),
                                                                                                                (13, 95000.00, 240, 3.80, 'Approved', DATEADD(day, -310, SYSUTCDATETIME()), DATEADD(day, -300, SYSUTCDATETIME())),
                                                                                                                (13,  5000.00, 24,  9.00, 'Rejected', DATEADD(day, -60,  SYSUTCDATETIME()), DATEADD(day, -59,  SYSUTCDATETIME())),
                                                                                                                (14, 11000.00, 48,  7.30, 'Approved', DATEADD(day, -210, SYSUTCDATETIME()), DATEADD(day, -209, SYSUTCDATETIME())),
                                                                                                                (15,  4500.00, 18,  9.80, 'Approved', DATEADD(day, -160, SYSUTCDATETIME()), DATEADD(day, -159, SYSUTCDATETIME())),
                                                                                                                (15, 14000.00, 60,  6.80, 'Pending',  DATEADD(day, -2,   SYSUTCDATETIME()), NULL),
                                                                                                                (16, 60000.00, 180, 4.20, 'Approved', DATEADD(day, -370, SYSUTCDATETIME()), DATEADD(day, -362, SYSUTCDATETIME())),
                                                                                                                (17,  7000.00, 24,  8.50, 'Approved', DATEADD(day, -140, SYSUTCDATETIME()), DATEADD(day, -139, SYSUTCDATETIME())),
                                                                                                                (17,  3000.00, 12,  11.00,'Rejected', DATEADD(day, -30,  SYSUTCDATETIME()), DATEADD(day, -29,  SYSUTCDATETIME())),
                                                                                                                (18, 16000.00, 60,  6.40, 'Approved', DATEADD(day, -230, SYSUTCDATETIME()), DATEADD(day, -229, SYSUTCDATETIME())),
                                                                                                                (18, 20000.00, 84,  5.70, 'Pending',  DATEADD(day, -4,   SYSUTCDATETIME()), NULL)
) AS v (CustomerNo, Amount, TermMonths, InterestRate, Status, SubmittedAt, DecidedAt)
JOIN Customers c ON c.TaxNumber = CAST(100000000 + v.CustomerNo AS CHAR(9))
ORDER BY v.CustomerNo, v.SubmittedAt;

-- Ένα δάνειο για κάθε εγκεκριμένη αίτηση, με έναρξη την επόμενη μέρα της απόφασης
INSERT INTO Loans (ApplicationId, Principal, StartDate, Balance)
SELECT Id, Amount, CAST(DATEADD(day, 1, DecidedAt) AS DATE), Amount
FROM LoanApplications
WHERE Status = 'Approved'
ORDER BY Id;

-- Όλες οι δόσεις κάθε δανείου (αναδρομικό CTE που μετράει 1..TermMonths)
WITH Numbers AS (
    SELECT 1 AS N
    UNION ALL
    SELECT N + 1 FROM Numbers WHERE N < 360
)
INSERT INTO Installments (LoanId, InstallmentNo, DueDate, Amount, PaidAt)
SELECT
    l.Id,
    n.N,
    DATEADD(month, n.N, l.StartDate),
    -- Η τελευταία δόση παίρνει τη διαφορά στρογγυλοποίησης, ώστε το άθροισμα = Principal
    CASE WHEN n.N < a.TermMonths
        THEN ROUND(l.Principal / a.TermMonths, 2)
        ELSE l.Principal - ROUND(l.Principal / a.TermMonths, 2) * (a.TermMonths - 1)
        END,
    CASE
        WHEN DATEADD(month, n.N, l.StartDate) < CAST(GETDATE() AS DATE)
            AND (l.Id % 4 <> 0 OR n.N <= 2)
            THEN DATEADD(day, (n.N % 5) - 2, CAST(DATEADD(month, n.N, l.StartDate) AS DATETIME2))
        ELSE NULL
        END
FROM Loans l
         JOIN LoanApplications a ON a.Id = l.ApplicationId
         JOIN Numbers n ON n.N <= a.TermMonths
    OPTION (MAXRECURSION 400);

-- Υπόλοιπο = κεφάλαιο μείον ό,τι έχει πληρωθεί
UPDATE l
SET Balance = l.Principal - ISNULL(p.Paid, 0)
    FROM Loans l
LEFT JOIN (
    SELECT LoanId, SUM(Amount) AS Paid
    FROM Installments
    WHERE PaidAt IS NOT NULL
    GROUP BY LoanId
) p ON p.LoanId = l.Id;

COMMIT;
END;
GO

-- Έλεγχος
SELECT (SELECT COUNT(*) FROM Customers) AS Customers,
       (SELECT COUNT(*) FROM LoanApplications) AS Applications,
       (SELECT COUNT(*) FROM Loans) AS Loans,
       (SELECT COUNT(*) FROM Installments) AS Installments;
