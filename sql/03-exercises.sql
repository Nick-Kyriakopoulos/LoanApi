-- Άσκηση 1α
-- Search for customers that have no loan applications. Use LEFT JOIN and check for NULL in the joined table.
SELECT c.Id, c.FullName, a.Id AS ApplicationId, a.Status
FROM Customers c
         LEFT JOIN LoanApplications a ON a.CustomerId = c.Id
ORDER BY c.Id;

-- Άσκηση 1α LEFT JOIN
SELECT  c.Id, c.FullName
FROM Customers c
LEFT JOIN LoanApplications a ON a.CustomerId = c.Id
WHERE a.Id IS NULL;

-- Άσκηση 1β NOT EXISTS
SELECT c.Id, c.FullName
FROM Customers c
WHERE NOT EXISTS (
    SELECT 1
    FROM LoanApplications a
    WHERE a.CustomerId = c.Id
);

-- "Προτιμώ το NOT EXISTS γιατί γράφει απευθείας την ερώτηση και δεν εξαρτάται από το να ελέγξω τη σωστή στήλη για NULL.
-- Σε απόδοση, ο SQL Server συνήθως βγάζει το ίδιο execution plan και για τα δύο, ένα anti semi join, οπότε η επιλογή είναι κυρίως θέμα αναγνωσιμότητας. 
-- Αυτό που αποφεύγω είναι το NOT IN, γιατί αν η λίστα περιέχει NULL επιστρέφει κενό αποτέλεσμα.

-- Άσκηση 1γ: NOT IN
SELECT c.Id, c.FullName
FROM Customers c
WHERE c.Id NOT IN (SELECT a.CustomerId FROM LoanApplications a);

-- Άσκηση 1γ: η παγίδα
SELECT c.Id, c.FullName
FROM Customers c
WHERE c.Id NOT IN (1, 2, NULL);



-- Άσκηση 2: εξερεύνηση
SELECT Id, Status, Amount
FROM LoanApplications
ORDER BY Status;

-- Άσκηση 2 GROUP BY
SELECT Status,
    COUNT(*) AS ApplicationCount,
    SUM(Amount) AS TotalAmount,
    AVG(Amount) AS AverageAmount
FROM LoanApplications
GROUP BY Status;

-- Άσκηση 3 HAVING
SELECT c.Id, c.FullName, COUNT(*) AS ApplicationCount
FROM Customers c
         JOIN LoanApplications a ON a.CustomerId = c.Id
GROUP BY c.Id, c.FullName
HAVING COUNT(*) > 2;

-- Άσκηση 4: εξερεύνηση
SELECT c.Id, c.FullName, a.Id AS ApplicationId, l.Id AS LoanId, l.Balance
FROM Customers c
JOIN LoanApplications a ON a.CustomerId = c.Id
JOIN Loans l ON l.ApplicationId = a.Id
ORDER BY c.Id;

-- Άσκηση 4 JOIN σε 3 πίνακες
SELECT c.Id, c.FullName, SUM(l.Balance) AS TotalBalance
FROM Customers c
         JOIN LoanApplications a ON a.CustomerId = c.Id
         JOIN Loans l ON l.ApplicationId = a.Id
GROUP BY c.Id, c.FullName
ORDER BY TotalBalance DESC;

-- Άσκηση 4 ίδια με LEFT JOIN
SELECT c.Id, c.FullName, ISNULL(SUM(l.Balance), 0) AS TotalBalance
FROM Customers c
         LEFT JOIN LoanApplications a ON a.CustomerId = c.Id
         LEFT JOIN Loans l ON l.ApplicationId = a.Id
GROUP BY c.Id, c.FullName
ORDER BY TotalBalance DESC;

-- Άσκηση 5 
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

-- Άσκηση 6
-- Άσκηση 6, βήμα Α
SELECT Id, CustomerId, Amount, Status,
       ROW_NUMBER() OVER (ORDER BY Amount DESC) AS rn
FROM LoanApplications;

-- Άσκηση 6, βήμα Β
SELECT Id, CustomerId, Amount, Status,
       ROW_NUMBER() OVER (PARTITION BY CustomerId ORDER BY Amount DESC) AS rn
FROM LoanApplications
ORDER BY CustomerId, rn;

-- Άσκηση 6, βήμα Γ
WITH Ranked AS (
    SELECT Id, CustomerId, Amount, Status,
           ROW_NUMBER() OVER (PARTITION BY CustomerId ORDER BY Amount DESC) AS rn
    FROM LoanApplications
)
SELECT Id, CustomerId, Amount, Status
FROM Ranked
WHERE rn = 1;

-- Άσκηση 6: ισοβαθμίες
SELECT AppId, CustomerId, Amount,
       ROW_NUMBER() OVER (PARTITION BY CustomerId ORDER BY Amount DESC) AS RowNum,
       RANK()       OVER (PARTITION BY CustomerId ORDER BY Amount DESC) AS Rnk,
       DENSE_RANK() OVER (PARTITION BY CustomerId ORDER BY Amount DESC) AS DenseRnk
FROM (VALUES
          (101, 1, 20000.00),
          (102, 1, 20000.00),
          (103, 1,  8000.00),
          (104, 1,  5000.00)
     ) AS t(AppId, CustomerId, Amount);

-- Άσκηση 6: η μεγαλύτερη αίτηση κάθε πελάτη
WITH Ranked AS (
    SELECT Id, CustomerId, Amount, Status,
           ROW_NUMBER() OVER (PARTITION BY CustomerId ORDER BY Amount DESC, Id ) AS rn
    FROM LoanApplications
)
SELECT Id, CustomerId, Amount, Status
FROM Ranked
WHERE rn = 1
ORDER BY CustomerId;

-- Άσκηση 6: με όνομα πελάτη
WITH Ranked AS (
    SELECT Id, CustomerId, Amount, Status,
           ROW_NUMBER() OVER (PARTITION BY CustomerId ORDER BY Amount DESC, Id) AS rn
    FROM LoanApplications
)
SELECT c.FullName, r.Id AS ApplicationId, r.Amount, r.Status
FROM Ranked r
         JOIN Customers c ON c.Id = r.CustomerId
WHERE r.rn = 1
ORDER BY r.Amount DESC;

-- Άσκηση 7, βήμα Α
SELECT InstallmentNo, DueDate, PaidAt, Amount
FROM Installments
WHERE LoanId = 1
  AND PaidAt IS NOT NULL
ORDER BY InstallmentNo;

-- Άσκηση 7, βήμα B
SELECT InstallmentNo, DueDate, PaidAt, Amount, SUM(Amount) OVER (ORDER BY InstallmentNo) AS PaidSoFar
FROM Installments
WHERE LoanId = 1
  AND PaidAt IS NOT NULL
ORDER BY InstallmentNo;

-- Άσκηση 7, βήμα Γ
SELECT Principal, Balance, Principal - Balance AS PaidAccordingToLoans
FROM Loans
WHERE Id = 1;



