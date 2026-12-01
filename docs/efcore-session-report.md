# Αναφορά Entity Framework Core (EF Core): debug endpoints

Ημερομηνία: 1 Δεκεμβρίου 2026. Το LoanApi είναι ένα Application Programming Interface (API) με EF Core 10.0.15 και SQL Server 2022. Οι εντολές Structured Query Language (SQL) και οι παράμετροι προέρχονται από τα μπλοκ `Executed DbCommand` του log, εκτός όπου σημειώνεται κάτι άλλο. Τα status είναι κωδικοί Hypertext Transfer Protocol (HTTP) και τα body είναι JavaScript Object Notation (JSON).

Πώς εκτελέστηκαν: οι εργασίες 2 έως 4 έτρεξαν στο port 5205 με το profile `http`. Το conflict της εργασίας 1 έτρεξε στο port 5206 από προσωρινό φάκελο build, επειδή το 5205 ήταν τότε κατειλημμένο. Σε καμία εκτέλεση δεν εμφανίστηκε `Failed executing DbCommand`.

## 1. Σύνοψη

| Endpoint | Τι δείχνει | Εκτελέστηκε | Status |
|---|---|---|---|
| `POST /debug/customers` | INSERT και τιμές που παράγει η βάση | Ναι | 200 |
| `POST /debug/tracking/{id}` | Tracked και untracked ενημέρωση | Όχι ξανά | δεν μετρήθηκε |
| `GET /debug/queryable` | `IQueryable` και `IEnumerable` | Ναι | 200 |
| `GET /debug/n-plus-one` | N+1 queries και `Include` | Ναι | 200 |
| `POST /debug/applications/{id}/approve` | Κλήση stored procedure | Όχι ξανά | δεν μετρήθηκε |
| `POST /debug/concurrency/{id}` | Optimistic concurrency με RowVersion | Ναι | 409, 409, 404 |
| `POST /debug/customers/{id}/reset-name` | `ExecuteUpdateAsync` | Ναι | 200, 404 |
| `DELETE /debug/customers/{id}` | `ExecuteDeleteAsync` | Ναι | 200, 404, 404 |
| `POST /debug/transaction-rollback` | Ρητή transaction με rollback | Ναι | 200 |

## 2. Τα παλιά endpoints

### POST /debug/customers

Δείχνει ότι το `SaveChangesAsync` κάνει INSERT και διαβάζει με OUTPUT τις τιμές που παράγει η βάση (`Id`, `CreatedAt`). Εκτελέστηκε για να υπάρχει πελάτης προς διαγραφή.

Παράμετροι: `@p0='nick.kyriakopoulos@example.com'`, `@p1='Nick Kyriakopoulos'`, `@p2='121880032'` (AnsiStringFixedLength, 9).

```sql
SET IMPLICIT_TRANSACTIONS OFF;
SET NOCOUNT ON;
INSERT INTO [Customers] ([Email], [FullName], [TaxNumber])
OUTPUT INSERTED.[Id], INSERTED.[CreatedAt]
VALUES (@p0, @p1, @p2);
```

Status 200, body: `{"id":24,"createdAt":"2026-12-01T20:42:15.9622268"}`

### POST /debug/tracking/{id}

Δείχνει ότι το `SaveChangesAsync` γράφει μόνο αλλαγές σε tracked entities. **Δεν εκτελέστηκε ξανά**, επειδή αλλάζει δεδομένα. Το SQL παρακάτω συνάγεται από τον κώδικα, δεν προέρχεται από log.

```sql
/* Tracked ανάγνωση */
SELECT TOP(1) [c].[Id], [c].[CreatedAt], [c].[Email], [c].[FullName], [c].[TaxNumber]
FROM [Customers] AS [c]
WHERE [c].[Id] = @id

/* Αποθήκευση: μόνο η στήλη που άλλαξε */
UPDATE [Customers] SET [FullName] = @p0
OUTPUT 1
WHERE [Id] = @p1;

/* Ανάγνωση με AsNoTracking: ίδιο SELECT, χωρίς UPDATE μετά */
SELECT TOP(1) [c].[Id], [c].[CreatedAt], [c].[Email], [c].[FullName], [c].[TaxNumber]
FROM [Customers] AS [c]
WHERE [c].[Id] = @id
```

Αναμενόμενο από τον κώδικα: status 200 με `trackedState` Modified, `trackedRows` 1, `untrackedState` Detached, `untrackedRows` 0. Αν ο πελάτης δεν υπάρχει, 404.

### GET /debug/queryable

Δείχνει ότι σε `IQueryable` και τα δύο φίλτρα γίνονται WHERE στη βάση, ενώ σε `IEnumerable` το δεύτερο φίλτρο εκτελείται στη μνήμη. Και στις δύο περιπτώσεις η εκτέλεση γίνεται στο `ToList`, όχι όταν χτίζεται το query. Παράμετροι: καμία, οι σταθερές μπαίνουν στο κείμενο.

```sql
/* A: IQueryable */
SELECT [l].[Id], [l].[Amount], [l].[CustomerId], [l].[DecidedAt], [l].[InterestRate], [l].[RowVersion], [l].[Status], [l].[SubmittedAt], [l].[TermMonths]
FROM [LoanApplications] AS [l]
WHERE [l].[Amount] > 10000.0 AND [l].[Status] = N'Pending'

/* B: IEnumerable */
SELECT [l].[Id], [l].[Amount], [l].[CustomerId], [l].[DecidedAt], [l].[InterestRate], [l].[RowVersion], [l].[Status], [l].[SubmittedAt], [l].[TermMonths]
FROM [LoanApplications] AS [l]
WHERE [l].[Amount] > 10000.0
```

Status 200, body: `{"a":2,"b":2}`

### GET /debug/n-plus-one

Δείχνει 1 query για τους πελάτες και ένα ακόμα για κάθε πελάτη (εδώ 1 + 23 = 24 εντολές), έναντι 1 εντολής με `Include`. Παράμετροι: `@c_Id` από 1 έως 23 στο τμήμα N+1, καμία στο `Include`.

```sql
/* N+1: μία φορά */
SELECT [c].[Id], [c].[CreatedAt], [c].[Email], [c].[FullName], [c].[TaxNumber]
FROM [Customers] AS [c]

/* N+1: 23 φορές */
SELECT COUNT(*)
FROM [LoanApplications] AS [l]
WHERE [l].[CustomerId] = @c_Id

/* Include: μία φορά */
SELECT [c].[Id], [c].[CreatedAt], [c].[Email], [c].[FullName], [c].[TaxNumber], [l].[Id], [l].[Amount], [l].[CustomerId], [l].[DecidedAt], [l].[InterestRate], [l].[RowVersion], [l].[Status], [l].[SubmittedAt], [l].[TermMonths]
FROM [Customers] AS [c]
LEFT JOIN [LoanApplications] AS [l] ON [c].[Id] = [l].[CustomerId]
ORDER BY [c].[Id]
```

Status 200, body:

```json
{"fromLoop":[{"id":1,"applications":3},{"id":2,"applications":2},{"id":3,"applications":1},{"id":4,"applications":2},{"id":5,"applications":1},{"id":6,"applications":2},{"id":7,"applications":1},{"id":8,"applications":3},{"id":9,"applications":1},{"id":10,"applications":1},{"id":11,"applications":2},{"id":12,"applications":1},{"id":13,"applications":2},{"id":14,"applications":1},{"id":15,"applications":2},{"id":16,"applications":1},{"id":17,"applications":2},{"id":18,"applications":2},{"id":19,"applications":0},{"id":20,"applications":0},{"id":21,"applications":0},{"id":22,"applications":0},{"id":23,"applications":0}],"fromInclude":[{"id":1,"applications":3},{"id":2,"applications":2},{"id":3,"applications":1},{"id":4,"applications":2},{"id":5,"applications":1},{"id":6,"applications":2},{"id":7,"applications":1},{"id":8,"applications":3},{"id":9,"applications":1},{"id":10,"applications":1},{"id":11,"applications":2},{"id":12,"applications":1},{"id":13,"applications":2},{"id":14,"applications":1},{"id":15,"applications":2},{"id":16,"applications":1},{"id":17,"applications":2},{"id":18,"applications":2},{"id":19,"applications":0},{"id":20,"applications":0},{"id":21,"applications":0},{"id":22,"applications":0},{"id":23,"applications":0}]}
```

Εκτελέστηκε δύο φορές με ίδιο αποτέλεσμα: στην εργασία 2 για να βρεθεί πελάτης με αιτήσεις, και στον έλεγχο της εργασίας 4.

### POST /debug/applications/{id}/approve

Δείχνει κλήση stored procedure με παράμετρο μέσω `ExecuteSqlAsync` και μετατροπή του σφάλματος 50001 σε 409. **Δεν εκτελέστηκε ξανά**, επειδή εγκρίνει αίτηση και δημιουργεί δάνειο. Το SQL συνάγεται από τον κώδικα:

```sql
EXEC dbo.usp_ApproveApplication @ApplicationId = @p0
```

Αναμενόμενο από τον κώδικα: status 200 με `applicationId` και `status` Approved, ή 409 ProblemDetails αν η αίτηση δεν υπάρχει ή δεν είναι Pending.

## 3. Εργασία 1: POST /debug/concurrency/{id}

Δείχνει δύο ανεξάρτητα contexts που διαβάζουν την ίδια αίτηση. Ο πρώτος αποθηκεύει, και ο δεύτερος αποτυγχάνει επειδή στέλνει το παλιό RowVersion.

Πεδίο που αλλάζει: `InterestRate`, +0,10 ο πρώτος και +0,20 ο δεύτερος. Το μόνο CHECK είναι `InterestRate >= 0`, και καμία procedure δεν το χρησιμοποιεί. Το `Status` θα παρέκαμπτε την `usp_ApproveApplication`, ενώ τα `Amount` και `TermMonths` καθορίζουν το δάνειο και τις δόσεις. Επιπλέον το endpoint δέχεται μόνο Pending αιτήσεις.

```sql
/* Δύο φορές, μία ανά context. Παράμετρος: @id='13' */
SELECT TOP(1) [l].[Id], [l].[Amount], [l].[CustomerId], [l].[DecidedAt], [l].[InterestRate], [l].[RowVersion], [l].[Status], [l].[SubmittedAt], [l].[TermMonths]
FROM [LoanApplications] AS [l]
WHERE [l].[Id] = @id

/* Πρώτος:   @p1='13', @p0='9.60', @p2='0x00000000000007DD', επιτυχία (1 γραμμή)
   Δεύτερος: @p1='13', @p0='9.70', @p2='0x00000000000007DD', conflict (0 γραμμές) */
SET IMPLICIT_TRANSACTIONS OFF;
SET NOCOUNT ON;
UPDATE [LoanApplications] SET [InterestRate] = @p0
OUTPUT INSERTED.[RowVersion]
WHERE [Id] = @p1 AND [RowVersion] = @p2;

/* GetDatabaseValuesAsync. Παράμετρος: @p='13' */
SELECT TOP(1) [l].[Id], [l].[Amount], [l].[CustomerId], [l].[DecidedAt], [l].[InterestRate], [l].[RowVersion], [l].[Status], [l].[SubmittedAt], [l].[TermMonths]
FROM [LoanApplications] AS [l]
WHERE [l].[Id] = @p
```

| Κλήση | Status | Body |
|---|---|---|
| `/13` (Pending) | 409 | `originalRowVersion` 0x00000000000007DD, `databaseRowVersion` 0x0000000000000804 |
| `/11` (όχι Pending) | 409 | `detail`: Οι όροι αλλάζουν μόνο όσο η αίτηση είναι Pending. |
| `/999999` | 404 | κενό |

Πλήρες body για την 13:

```json
{"type":"https://tools.ietf.org/html/rfc9110#section-15.5.10","title":"Conflict","status":409,"detail":"Η αίτηση άλλαξε από άλλον χρήστη. Διάβασέ την ξανά και δοκίμασε πάλι.","originalRowVersion":"0x00000000000007DD","databaseRowVersion":"0x0000000000000804"}
```

Το conflict δεν είναι σφάλμα της βάσης. Το UPDATE εκτελείται κανονικά με 0 γραμμές, και το EF Core πετάει `DbUpdateConcurrencyException` επειδή περίμενε 1. Η 13 έμεινε με επιτόκιο 9,60.

## 4. Εργασία 2: ExecuteUpdate και ExecuteDelete

### POST /debug/customers/{id}/reset-name

Δείχνει ενημέρωση χωρίς φόρτωση του entity.

```sql
/* Παράμετροι: @p='Nick Kyriakopoulos' (Size = 200), @id='23'. Δεύτερη κλήση με @id='999999' */
UPDATE [c]
SET [c].[FullName] = @p
FROM [Customers] AS [c]
WHERE [c].[Id] = @id
```

| Κλήση | Status | Body |
|---|---|---|
| `/23/reset-name` | 200 | `{"updatedRows":1}` |
| `/999999/reset-name` | 404 | κενό |

Ο αριθμός μετράει γραμμές που ταιριάζουν στο WHERE. Αν το όνομα είναι ήδη το ίδιο, η βάση και πάλι επιστρέφει 1.

### DELETE /debug/customers/{id}

Δείχνει διαγραφή με τον έλεγχο μέσα στο ίδιο query.

```sql
/* Παράμετρος: @id='24', ξανά '24', και '1' */
DELETE FROM [c]
FROM [Customers] AS [c]
WHERE [c].[Id] = @id AND NOT EXISTS (
    SELECT 1
    FROM [LoanApplications] AS [l]
    WHERE [c].[Id] = [l].[CustomerId])
```

| Κλήση | Status | Body |
|---|---|---|
| `/24` (νέος, χωρίς αιτήσεις) | 200 | `{"deletedRows":1}` |
| `/24` ξανά (δεν υπάρχει πια) | 404 | κενό |
| `/1` (έχει 3 αιτήσεις) | 404 | κενό |

Το request στο αρχείο `.http` δείχνει στο ανύπαρκτο Id 999999, ώστε να μη σβήνει κάτι κατά λάθος.

### Τι πρέπει να θυμάμαι

* Στέλνουν ένα UPDATE ή DELETE κατευθείαν στη βάση τη στιγμή της κλήσης, χωρίς `SaveChangesAsync`.
* Παρακάμπτουν τον change tracker.
* Δεν ελέγχουν RowVersion. Όποιος θέλει τον έλεγχο τον γράφει στο `Where` και ελέγχει τις γραμμές που επιστράφηκαν.
* Δεν ενημερώνουν entities που είναι ήδη φορτωμένα στο context, άρα αυτά μένουν με παλιές τιμές.

## 5. Εργασία 3: POST /debug/transaction-rollback

Δείχνει δύο `SaveChangesAsync` μέσα σε μία ρητή transaction και μετά rollback.

```sql
/* @p0='nick.kyriakopoulos@example.com', @p1='Nick Kyriakopoulos', @p2='239796775' */
SET IMPLICIT_TRANSACTIONS OFF;
SET NOCOUNT ON;
INSERT INTO [Customers] ([Email], [FullName], [TaxNumber])
OUTPUT INSERTED.[Id], INSERTED.[CreatedAt]
VALUES (@p0, @p1, @p2);

/* @p0='10000', @p1='25', @p2=NULL, @p3='6.50', @p4='Pending', @p5='48' */
SET IMPLICIT_TRANSACTIONS OFF;
SET NOCOUNT ON;
INSERT INTO [LoanApplications] ([Amount], [CustomerId], [DecidedAt], [InterestRate], [Status], [TermMonths])
OUTPUT INSERTED.[Id], INSERTED.[RowVersion], INSERTED.[SubmittedAt]
VALUES (@p0, @p1, @p2, @p3, @p4, @p5);

/* Μετά το rollback. @customer_Id='25' */
SELECT CASE
    WHEN EXISTS (
        SELECT 1
        FROM [Customers] AS [c]
        WHERE [c].[Id] = @customer_Id) THEN CAST(1 AS bit)
    ELSE CAST(0 AS bit)
END
```

Status 200, body πρώτης εκτέλεσης: `{"id":25,"existsAfterRollback":false}`. Δεύτερης: `{"id":26,"existsAfterRollback":false}`.

**Το Id χάθηκε.** Η δεύτερη εκτέλεση πήρε 26 και όχι ξανά 25, επειδή το IDENTITY δεν γυρίζει πίσω με ROLLBACK. Το ίδιο ισχύει για το Id της αίτησης. Τα κενά στα Id είναι φυσιολογικά, και κανείς δεν πρέπει να βασίζεται σε συνεχόμενη αρίθμηση.

**Τι φαίνεται στα logs.** Με τις κανονικές ρυθμίσεις φαίνονται μόνο οι τρεις εντολές. Δεν υπάρχει BEGIN TRAN ή ROLLBACK, επειδή αυτά δεν είναι DbCommand και η κατηγορία `Microsoft.EntityFrameworkCore.Database.Transaction` τα γράφει σε επίπεδο Debug. Έγινε δεύτερη εκτέλεση με αυτή την κατηγορία σε Debug από παράμετρο γραμμής εντολών (χωρίς αλλαγή στο appsettings) και εμφανίστηκαν με αυτή τη σειρά:

1. `Beginning transaction with isolation level 'Unspecified'.`
2. `Began transaction with isolation level 'ReadCommitted'.`
3. `Creating transaction savepoint.` και `Created transaction savepoint.`, πριν από το INSERT του πελάτη
4. Τα ίδια δύο μηνύματα πριν από το INSERT της αίτησης
5. `Rolling back transaction.` και `Rolled back transaction.`
6. Το SELECT ελέγχου, έξω από την transaction
7. `Disposing transaction.`

Το EF Core δημιουργεί savepoint σε κάθε `SaveChangesAsync` μέσα σε υπάρχουσα transaction, ώστε αν αποτύχει το ένα να γυρίσει μόνο σε εκείνο το σημείο.

## 6. Εργασία 4: έλεγχος

Τα `GET /debug/queryable` και `GET /debug/n-plus-one` επέστρεψαν 200 με τα body της ενότητας 2, συνολικά 27 εντολές (2 + 24 + 1). Οι πελάτες παραμένουν 23, άρα ούτε ο 24 ούτε οι 25 και 26 έμειναν στη βάση. Τα `/debug/tracking/23` και `/debug/concurrency/13` δεν ξανάτρεξαν.

## 7. Commits του repository

| Hash | Μήνυμα |
|---|---|
| `569aaf7` | Initial commit: LoanApi with SQL scripts and EF Core entities |
| `972390b` | Add README |
| `63ed424` | Fix sample IDs in transactions script and HTTP request |
| `0cabd15` | Add LoanDbContext with mappings and register it in the API |
| `fa5c7df` | Configure EF Core SQL command logging per environment |
| `0cfc6a8` | Add development-only debug endpoint to insert a customer |
| `b1eac8d` | Add debug endpoint comparing tracked and untracked updates |
| `8a42d31` | Add debug endpoint comparing IQueryable and IEnumerable filtering |
| `06a8b9b` | Add debug endpoint comparing N+1 queries and Include |
| `15d0bff` | Add debug endpoint calling the approve application stored procedure |
| `b806536` | Add debug endpoint demonstrating optimistic concurrency with RowVersion |
| `bfadf68` | Add debug endpoints using ExecuteUpdate and ExecuteDelete |
| `655e334` | Add debug endpoint demonstrating explicit transaction rollback |
| αυτό το commit | Add EF Core session report |

Το commit της αναφοράς δεν μπορεί να περιέχει το δικό του hash. Φαίνεται με `git log`.

## 8. Σημεία για code review (δεν διορθώθηκαν)

Προέκυψαν από ανάγνωση του κώδικα και των scripts. Όσα αναφέρονται ως πιθανά δεν αναπαράχθηκαν.

### Πιθανά bugs

* **Αρνητική τελευταία δόση.** Η `usp_ApproveApplication` στρογγυλοποιεί τη δόση και αφήνει τη διαφορά στην τελευταία. Με `Amount` 1,80 και 360 μήνες η δόση γίνεται 0,01, οι 359 δόσεις αθροίζουν 3,59 και η τελευταία βγαίνει αρνητική κατά 1,79. Τα constraints το επιτρέπουν, γιατί απαιτούν μόνο `Amount > 0` και δεν υπάρχει CHECK στο `Installments.Amount`. Το ίδιο μοτίβο υπάρχει στο seed.
* **Διαγραφή πελάτη με race condition.** Αν προστεθεί αίτηση ακριβώς την ώρα του DELETE, το foreign key μπορεί να δώσει σφάλμα 547, που δεν το πιάνει κανείς και γίνεται 500.
* **Concurrency endpoint.** Το πρώτο `SaveChangesAsync` είναι έξω από το try. Αν άλλο request αλλάξει την αίτηση ανάμεσα στην ανάγνωση και την αποθήκευση, η απάντηση θα είναι 500. Επίσης το 409 σημαίνει δύο διαφορετικά πράγματα (conflict και όχι Pending).
* **Τυχαίο TaxNumber.** Τα `/debug/customers` και `/debug/transaction-rollback` μπορούν σπάνια να πέσουν πάνω στο `UQ_Customers_TaxNumber`, και η `DbUpdateException` γίνεται 500.
* **Το `/debug/tracking/{id}` μεγαλώνει το όνομα σε κάθε κλήση.** Κάποια στιγμή ξεπερνά τους 200 χαρακτήρες και η αποθήκευση αποτυγχάνει.
* **Ημερομηνίες χωρίς ζώνη.** Η βάση γράφει Coordinated Universal Time (UTC) με `SYSUTCDATETIME()`, αλλά το body έχει `2026-12-01T20:42:15.9622268` χωρίς Z. Ο client μπορεί να το ερμηνεύσει ως τοπική ώρα.
* **Seed με μελλοντικές πληρωμές.** Το `PaidAt` απέχει από το `DueDate` από 2 ημέρες πριν έως 2 ημέρες μετά, άρα μια δόση που έληξε χθες μπορεί να φαίνεται πληρωμένη αύριο. Το `99-debug.sql` έχει ήδη έλεγχο για αυτό. Επίσης το seed ανακατεύει `GETDATE()` και `SYSUTCDATETIME()`.

### Συνέπεια με το σχήμα

* Το EF Core θεωρεί από σύμβαση ότι υπάρχει index στο `LoanApplications.CustomerId`, αλλά το `01-schema.sql` δεν τον δημιουργεί. Επηρεάζει το N+1, το `Include` και το NOT EXISTS της διαγραφής.
* Το `IX_Installments_LoanId_PaidAt` δημιουργείται μόνο στο `04-transactions.sql`, όχι στο σχήμα, και δεν υπάρχει στο μοντέλο.
* Τα CHECK constraints δεν δηλώνονται στο μοντέλο και δεν υπάρχει validation στην εφαρμογή. Οι παραβιάσεις φτάνουν μέχρι τη βάση.
* Δεν υπάρχει RowVersion στα `Loans` και `Installments`, παρόλο που το `Balance` αλλάζει με κάθε πληρωμή.
* Η βάση επιτρέπει ασυνεπείς συνδυασμούς, για παράδειγμα `Status` Pending με `DecidedAt`, ή Approved χωρίς `DecidedAt`.
* Η `usp_PayNextInstallment` αναφέρεται σε πίνακες χωρίς `dbo.`, ενώ η `usp_ApproveApplication` με `dbo.`.
* Το `InterestRate` αποθηκεύεται αλλά δεν χρησιμοποιείται στις δόσεις. Το README το αναφέρει.

### Πρακτικές

* Το `Status` είναι string με κείμενα σκορπισμένα στον κώδικα, αντί για enum ή σταθερές.
* Το approve επιστρέφει 409 και όταν η αίτηση δεν υπάρχει, επειδή η procedure έχει ένα σφάλμα (50001) και για τις δύο περιπτώσεις. Το 404 θα ήταν σωστότερο.
* Δεν υπάρχει κεντρικός χειρισμός σφαλμάτων (`AddProblemDetails`, `UseExceptionHandler`), και τα 404 έχουν κενό body ενώ τα 409 έχουν ProblemDetails.
* Κανένα endpoint δεν δέχεται `CancellationToken`.
* Το `/debug/queryable` χρησιμοποιεί σύγχρονο `ToList()` μέσα σε async handler και κάνει tracking χωρίς λόγο.
* Στο `/debug/n-plus-one` το `Include` φέρνει ολόκληρες αιτήσεις μόνο για να τις μετρήσει. Μια προβολή `Select` με `Count()` θα έφερνε μόνο τον αριθμό.
* Δεν υπάρχει `EnableRetryOnFailure`. Αν προστεθεί, η ρητή transaction θα χρειαστεί `CreateExecutionStrategy`.
* Υπάρχουν `AddControllers` και `MapControllers` χωρίς controllers, και `UseAuthorization` χωρίς authentication.
* Το `UseHttpsRedirection` με το profile `http` γράφει `Failed to determine the https port for redirect.`
* Το `EntityFrameworkCore.Design` είναι 10.0.10 ενώ τα υπόλοιπα πακέτα 10.0.15. Το `System.Security.Cryptography.Pkcs` δεν χρησιμοποιείται άμεσα στον κώδικα, και αν η αναφορά είναι σκόπιμη θέλει σχόλιο.
* Τα POST που δημιουργούν εγγραφή επιστρέφουν 200 αντί για 201 με Location.
* Τα requests στο `.http` έχουν σταθερά Id (3, 13, 23) που εξαρτώνται από την κατάσταση της βάσης.
* Το README γράφει ότι δεν υπάρχουν API endpoints και δεν αναφέρει τα debug endpoints.
* Όλα τα debug endpoints βρίσκονται στο `Program.cs`, που μεγαλώνει. Ένα extension method θα τα απομόνωνε.
