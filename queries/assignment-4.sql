USE LmsTrainingLab;
GO

-- Task 01
SELECT
    c.Code AS Code,
    UPPER(c.Title) AS Course,
    d.Name AS Department,
    CAST(c.CreditHours AS INT) AS CreditHours,
    CAST(c.Price AS DECIMAL(12, 2)) AS Price
FROM academic.Courses AS c
INNER JOIN academic.Departments AS d
    ON d.Id = c.DepartmentId
WHERE c.IsActive = 1
ORDER BY c.Price DESC, c.Code ASC;
GO

-- Task 02
SELECT
    d.Code AS DeptCode,
    d.Name AS Department,
    c.Code AS CourseCode,
    COALESCE(c.Title, N'No Courses Available') AS Course
FROM academic.Departments AS d
LEFT JOIN academic.Courses AS c
    ON c.DepartmentId = d.Id
ORDER BY d.Name ASC, Course ASC;
GO

-- Task 03
SELECT
    sp.StudentNumber AS StudentNo,
    CONCAT(u.FirstName, N' ', u.LastName) AS FullName,
    u.Email AS Email,
    COALESCE(NULLIF(LTRIM(RTRIM(u.PhoneNumber)), N''), N'Not Provided') AS Phone,
    sp.AdmissionDate AS Admitted,
    DATEDIFF(DAY, sp.AdmissionDate, CAST(SYSUTCDATETIME() AS DATE)) AS DaysSinceAdmission,
    sp.CurrentGpa AS GPA
FROM [identity].StudentProfiles AS sp
INNER JOIN [identity].Users AS u
    ON u.Id = sp.UserId
ORDER BY sp.AdmissionDate DESC, sp.StudentNumber ASC;
GO

-- Task 04
SELECT
    c.Code AS Code,
    c.Title AS Course,
    CAST(c.CreditHours AS INT) AS CreditHours,
    CAST(c.Price AS DECIMAL(12, 2)) AS Price
FROM academic.Courses AS c
LEFT JOIN content.CourseModules AS m
    ON m.CourseId = c.Id
WHERE c.IsActive = 1
  AND m.Id IS NULL
ORDER BY c.CreditHours DESC, c.Title ASC;
GO

-- Task 05
SELECT
    sp.StudentNumber AS StudentNo,
    i.InvoiceNumber AS Invoice,
    CAST(i.TotalAmount AS DECIMAL(12, 2)) AS Total,
    CAST(i.PaidAmount AS DECIMAL(12, 2)) AS Paid,
    CAST(i.TotalAmount - i.PaidAmount AS DECIMAL(12, 2)) AS Remaining,
    i.DueAtUtc AS DueUtc,
    DATEDIFF(DAY, SYSUTCDATETIME(), i.DueAtUtc) AS DaysUntilDue
FROM finance.Invoices AS i
INNER JOIN [identity].StudentProfiles AS sp
    ON sp.Id = i.StudentId
WHERE i.PaidAmount < i.TotalAmount
ORDER BY Remaining DESC, i.InvoiceNumber ASC;
GO

-- Task 06
SELECT
    i.InvoiceNumber AS Invoice,
    CAST(i.TotalAmount AS DECIMAL(12, 2)) AS InvoiceTotal,
    COALESCE(p.Amount, CAST(0.00 AS DECIMAL(12, 2))) AS Payment,
    p.PaidAtUtc AS PaidAtUtc,
    CASE
        WHEN p.Id IS NOT NULL THEN 'Payment Recorded'
        ELSE 'No Qualifying Payment'
    END AS Status
FROM finance.Invoices AS i
LEFT JOIN finance.Payments AS p
    ON p.InvoiceId = i.Id
   AND p.Amount >= 500
ORDER BY i.InvoiceNumber ASC, p.PaidAtUtc DESC;
GO

-- Task 07
SELECT
    c.Title AS Course,
    CONCAT(c.Code, '-', s.SectionCode) AS Section,
    t.Name AS Term,
    s.Capacity AS Seats,
    DATEDIFF(DAY, t.StartDate, t.EndDate) AS TermLengthDays
FROM delivery.Sections AS s
INNER JOIN academic.Courses AS c
    ON c.Id = s.CourseId
INNER JOIN delivery.AcademicTerms AS t
    ON t.Id = s.TermId
WHERE c.IsActive = 1
ORDER BY t.StartDate DESC, Section ASC;
GO

-- Task 08
SELECT
    sp.StudentNumber AS StudentNo,
    CONCAT(u.FirstName, N' ', u.LastName) AS FullName,
    s.SectionCode AS Section,
    e.EnrolledAtUtc AS EnrolledAtUtc,
    e.FinalScore AS FinalScore,
    COALESCE(e.FinalGrade, 'Pending') AS Grade
FROM delivery.Enrollments AS e
INNER JOIN [identity].StudentProfiles AS sp
    ON sp.Id = e.StudentId
INNER JOIN [identity].Users AS u
    ON u.Id = sp.UserId
INNER JOIN delivery.Sections AS s
    ON s.Id = e.SectionId
ORDER BY e.FinalScore DESC, sp.StudentNumber ASC;
GO

-- Task 09
SELECT
    c.Title AS Course,
    m.Title AS Module,
    l.Title AS Lesson,
    COALESCE(l.EstimatedMinutes, 0) AS Minutes,
    CASE
        WHEN m.Id IS NULL THEN 'Module Missing'
        WHEN l.Id IS NULL THEN 'Lesson Missing'
        WHEN l.IsPublished = 0 THEN 'Draft'
        ELSE 'Ready'
    END AS Status
FROM academic.Courses AS c
LEFT JOIN content.CourseModules AS m
    ON m.CourseId = c.Id
LEFT JOIN content.Lessons AS l
    ON l.ModuleId = m.Id
ORDER BY c.Title ASC, m.SortOrder ASC, l.SortOrder ASC;
GO

-- Task 10
SELECT
    ip.EmployeeNumber AS EmployeeNo,
    CONCAT(u.FirstName, N' ', u.LastName) AS Instructor,
    ip.AcademicTitle AS Title,
    c.Title AS Course,
    s.SectionCode AS Section,
    DATEDIFF(MONTH, ip.HireDate, CAST(SYSUTCDATETIME() AS DATE)) AS MonthsOfService,
    CASE
        WHEN si.IsPrimary = 1 THEN 'Lead Instructor'
        WHEN si.Id IS NOT NULL THEN 'Supporting Instructor'
        ELSE 'Unassigned'
    END AS Responsibility
FROM [identity].InstructorProfiles AS ip
INNER JOIN [identity].Users AS u
    ON u.Id = ip.UserId
LEFT JOIN delivery.SectionInstructors AS si
    ON si.InstructorId = ip.Id
LEFT JOIN delivery.Sections AS s
    ON s.Id = si.SectionId
LEFT JOIN academic.Courses AS c
    ON c.Id = s.CourseId
ORDER BY ip.HireDate ASC, Instructor ASC;
GO

-- Task 11
SELECT
    sp.StudentNumber AS StudentNo,
    CONCAT(u.FirstName, N' ', u.LastName) AS Name,
    c.Code AS Code,
    c.Title AS Course,
    s.SectionCode AS Section,
    c.PassingScore AS PassMark,
    e.FinalScore AS Score,
    e.FinalScore - c.PassingScore AS Difference,
    CASE
        WHEN e.FinalScore IS NULL THEN 'Pending'
        WHEN e.FinalScore >= c.PassingScore THEN 'Passed'
        ELSE 'Failed'
    END AS Result
FROM delivery.Enrollments AS e
INNER JOIN [identity].StudentProfiles AS sp
    ON sp.Id = e.StudentId
INNER JOIN [identity].Users AS u
    ON u.Id = sp.UserId
INNER JOIN delivery.Sections AS s
    ON s.Id = e.SectionId
INNER JOIN academic.Courses AS c
    ON c.Id = s.CourseId
ORDER BY c.Title ASC, e.FinalScore DESC;
GO

-- Task 12
SELECT
    c.Title AS Course,
    s.SectionCode AS Section,
    s.Capacity AS Capacity,
    COUNT(*) AS SeatsTaken,
    s.Capacity - COUNT(*) AS SeatsLeft,
    CAST(COUNT(*) * 100.0 / NULLIF(s.Capacity, 0) AS DECIMAL(10, 2)) AS OccupancyPercent
FROM delivery.Sections AS s
INNER JOIN academic.Courses AS c
    ON c.Id = s.CourseId
INNER JOIN delivery.Enrollments AS e
    ON e.SectionId = s.Id
INNER JOIN ref.EnrollmentStatuses AS es
    ON es.Id = e.EnrollmentStatusId
WHERE c.IsActive = 1
  AND es.CountsTowardCapacity = 1
GROUP BY s.Id, c.Title, s.SectionCode, s.Capacity
HAVING COUNT(*) >= 20
ORDER BY OccupancyPercent DESC, s.SectionCode ASC;
GO

-- Task 13
SELECT
    c.Code AS Code,
    c.Title AS Course,
    COUNT(*) AS Graded,
    CAST(MAX(e.FinalScore) AS DECIMAL(5, 2)) AS Highest,
    CAST(MIN(e.FinalScore) AS DECIMAL(5, 2)) AS Lowest,
    CAST(AVG(e.FinalScore) AS DECIMAL(5, 2)) AS Average,
    SUM(CASE WHEN e.FinalScore >= c.PassingScore THEN 1 ELSE 0 END) AS Passed,
    SUM(CASE WHEN e.FinalScore < c.PassingScore THEN 1 ELSE 0 END) AS Failed
FROM academic.Courses AS c
INNER JOIN delivery.Sections AS s
    ON s.CourseId = c.Id
INNER JOIN delivery.Enrollments AS e
    ON e.SectionId = s.Id
WHERE c.IsActive = 1
  AND e.FinalScore IS NOT NULL
GROUP BY c.Id, c.Code, c.Title, c.PassingScore
HAVING COUNT(*) >= 10
   AND AVG(e.FinalScore) >= 85
ORDER BY Average DESC, c.Code ASC;
GO

-- Task 14
SELECT
    YEAR(e.EnrolledAtUtc) AS [Year],
    MONTH(e.EnrolledAtUtc) AS MonthNumber,
    DATENAME(MONTH, e.EnrolledAtUtc) AS [Month],
    COUNT(*) AS Enrollments,
    COUNT(DISTINCT e.StudentId) AS Students,
    COUNT(DISTINCT s.CourseId) AS Courses
FROM delivery.Enrollments AS e
INNER JOIN delivery.Sections AS s
    ON s.Id = e.SectionId
WHERE e.EnrolledAtUtc >= DATEFROMPARTS(YEAR(SYSUTCDATETIME()), 1, 1)
  AND e.EnrolledAtUtc < DATEFROMPARTS(YEAR(SYSUTCDATETIME()) + 1, 1, 1)
GROUP BY
    YEAR(e.EnrolledAtUtc),
    MONTH(e.EnrolledAtUtc),
    DATENAME(MONTH, e.EnrolledAtUtc)
HAVING COUNT(*) >= 20
ORDER BY [Year] ASC, MonthNumber ASC;
GO

-- Task 15
SELECT
    c.Code AS Code,
    c.Title AS Course,
    CAST(c.Price AS DECIMAL(12, 2)) AS Price
FROM academic.Courses AS c
WHERE c.IsActive = 1
  AND c.Price > (
      SELECT AVG(c2.Price)
      FROM academic.Courses AS c2
      WHERE c2.IsActive = 1
  )
ORDER BY c.Price DESC, c.Code ASC;
GO

-- Task 16
SELECT
    c.Code AS Code,
    c.Title AS Course,
    CAST(c.CreditHours AS INT) AS CreditHours,
    CAST(c.Price AS DECIMAL(12, 2)) AS Price
FROM academic.Courses AS c
WHERE c.IsActive = 1
  AND c.CreditHours IN (
      SELECT DISTINCT TOP (2) c2.CreditHours
      FROM academic.Courses AS c2
      WHERE c2.IsActive = 1
      ORDER BY c2.CreditHours DESC
  )
ORDER BY CreditHours DESC, Price DESC, c.Code ASC;
GO

-- Task 17
SELECT
    c.Code AS Code,
    c.Title AS Course,
    CAST(c.CreditHours AS INT) AS CreditHours,
    CAST(c.Price AS DECIMAL(12, 2)) AS Price
FROM academic.Courses AS c
WHERE c.IsActive = 1
  AND c.Price = (
      SELECT MAX(c2.Price)
      FROM academic.Courses AS c2
      WHERE c2.IsActive = 1
        AND c2.Price < (
            SELECT MAX(c3.Price)
            FROM academic.Courses AS c3
            WHERE c3.IsActive = 1
        )
  )
ORDER BY CreditHours DESC, Course ASC, c.Code ASC;
GO

-- Task 18
SELECT
    UPPER(d.Name) AS Department,
    c.Code AS Code,
    c.Title AS Course,
    CAST(c.Price AS DECIMAL(12, 2)) AS Price
FROM academic.Courses AS c
INNER JOIN academic.Departments AS d
    ON d.Id = c.DepartmentId
WHERE c.IsActive = 1
  AND c.Price = (
      SELECT MAX(c2.Price)
      FROM academic.Courses AS c2
      WHERE c2.IsActive = 1
        AND c2.DepartmentId = c.DepartmentId
  )
ORDER BY Department ASC, c.Title ASC, c.Code ASC;
GO

-- Task 19
SELECT
    d.Name AS Department,
    COUNT(*) AS GradedCourses,
    CAST(AVG(ca.CourseAverage) AS DECIMAL(5, 2)) AS DepartmentAverage
FROM (
    SELECT
        c.Id AS CourseId,
        c.DepartmentId,
        AVG(CAST(e.FinalScore AS DECIMAL(12, 6))) AS CourseAverage
    FROM academic.Courses AS c
    INNER JOIN delivery.Sections AS s
        ON s.CourseId = c.Id
    INNER JOIN delivery.Enrollments AS e
        ON e.SectionId = s.Id
    WHERE e.FinalScore IS NOT NULL
    GROUP BY c.Id, c.DepartmentId
) AS ca
INNER JOIN academic.Departments AS d
    ON d.Id = ca.DepartmentId
GROUP BY d.Id, d.Name
ORDER BY DepartmentAverage DESC, Department ASC;
GO

-- Task 20
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

-- Developer A
SELECT DISTINCT
    s.Id,
    s.StudentNumber
FROM [identity].StudentProfiles AS s
INNER JOIN delivery.Enrollments AS e
    ON e.StudentId = s.Id
ORDER BY s.StudentNumber, s.Id;
GO

-- Developer B
SELECT
    s.Id,
    s.StudentNumber
FROM [identity].StudentProfiles AS s
WHERE EXISTS
(
    SELECT 1
    FROM delivery.Enrollments AS e
    WHERE e.StudentId = s.Id
)
ORDER BY s.StudentNumber, s.Id;
GO

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO
