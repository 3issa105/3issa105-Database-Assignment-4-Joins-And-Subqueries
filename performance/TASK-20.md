# Task 20 — Developer A vs. Developer B

## 1. Same result?
Rows returned by A: `419,597`   Rows returned by B: `419,597`   How I proved they are identical: Compared total row counts (`419,597` each) and ran set-difference checks `(A EXCEPT B)` and `(B EXCEPT A)` on `(Id, StudentNumber)` — both returned `0` differing rows, and both queries use the exact same `ORDER BY s.StudentNumber, s.Id`.

## 2. Actual execution plans
![Developer A plan](screenshots/01-dev-a-actual-plan.png)
![Developer B plan](screenshots/02-dev-b-actual-plan.png)

## 3. Operators
SQL Server's optimizer recognized that `DISTINCT s.Id, s.StudentNumber` over a many-to-one foreign-key join (`Enrollments.StudentId -> StudentProfiles.Id`) is logically equivalent to an `EXISTS` semi-join, so **both Developer A and Developer B compiled into the exact same physical execution plan** (`StatementSubTreeCost = 19.6343`, `DOP = 8`, `MemoryGrant = 52,608 KB`):

1. **Index Scan (NonClustered)** on `delivery.Enrollments.[IX_Enrollments_StudentStatus]` *(Logical: Index Scan / Physical: Index Scan, 70% cost)* — Reads all `2,038,870` rows from the narrowest index starting with `StudentId` (`IX_Enrollments_StudentStatus`, ordered by `StudentId` within each scan partition).
2. **Stream Aggregate** *(Logical: Aggregate / Physical: Stream Aggregate, 1% cost)* — Performs a local per-thread duplicate collapse on `StudentId` while the index scan stream is already ordered by `StudentId` within each worker thread's range, shrinking `2,038,870` rows down to `419,674` (Dev A) / `419,673` (Dev B).
3. **Parallelism (Repartition Streams)** on the `Enrollments` branch *(Logical & Physical: Repartition Streams, 2% cost)* — Redistributes rows across the 8 threads by hashing `StudentId` so all rows with the same `StudentId` land on the same thread.
4. **Hash Match (Aggregate)** *(Logical: Aggregate / Physical: Hash Match, 5% cost)* — Merges any `StudentId` boundaries split across parallel scan ranges into the exact `419,597` distinct `StudentId`s. Because the optimizer estimated `116,375` distinct students instead of `419,597`, it under-granted hash memory (`41,472 KB`) and spilled `384` pages at `SpillLevel = 1`.
5. **Bitmap (Bitmap Create)** *(Logical & Physical: Bitmap Create, 0% cost)* — Builds a compact Bloom-filter bitmap of the `419,597` distinct `StudentId` values from the build side so the probe side can early-reject non-matching rows inside the join.
6. **Index Scan (NonClustered)** on `[identity].StudentProfiles.[UQ_StudentProfiles_StudentNumber]` *(Logical & Physical: Index Scan, 9% cost)* — Reads all `419,597` student rows (`Id`, `StudentNumber`) from the narrowest index covering both columns instead of scanning the wider clustered index.
7. **Parallelism (Repartition Streams)** on the `StudentProfiles` branch *(Logical & Physical: Repartition Streams, 1% cost)* — Hash-partitions `StudentProfiles` on `s.Id` to match the `Enrollments` partition scheme (and applies the `Bitmap` probe).
8. **Hash Match (Inner Join)** *(Logical: Inner Join / Physical: Hash Match, 4% cost)* — Joins the `419,597` deduplicated `StudentId`s (build input) against `StudentProfiles` (probe input) to attach `StudentNumber`.
9. **Sort** *(Logical & Physical: Sort, 6% cost)* — Sorts the `419,597` output rows by `s.StudentNumber ASC, s.Id ASC` to satisfy `ORDER BY`. Underestimation (`116,375` vs `419,597`) also caused a `SpillLevel = 1` sort spill (`~1,252` pages in Dev A, `~1,248` in Dev B).
10. **Parallelism (Gather Streams)** *(Logical & Physical: Gather Streams, 3% cost)* — Order-preserving merge across the 8 parallel streams back to thread 0 before returning rows to the client.

## 4. Duplicate enrollments
Neither plan joins all `2,038,870` enrollment rows first and then runs `DISTINCT` at the end. Instead, **both Developer A and Developer B collapse duplicate `StudentId`s inside `delivery.Enrollments` before the join**:
- First, **local `Stream Aggregate`** immediately after scanning `IX_Enrollments_StudentStatus` removes consecutive duplicate `StudentId`s on each parallel thread (`2,038,870 -> ~419,674` rows).
- Second, after **`Repartition Streams`** by `StudentId`, **global `Hash Match (Aggregate)`** removes any remaining cross-thread duplicates (`~419,674 -> 419,597` unique `StudentId`s).
- By the time rows reach `Hash Match (Inner Join)`, each enrolled student appears **at most once**, so the join never multiplies rows.

## 5. Seek / Scan / Sort / Aggregate
- **Index Seek:** None in either plan (every student with an enrollment must be returned, and `IX_Enrollments_StudentStatus` is scanned across all rows).
- **Index Scan:**
  - `delivery.Enrollments` (`IX_Enrollments_StudentStatus`, NonClustered) in both A and B.
  - `[identity].StudentProfiles` (`UQ_StudentProfiles_StudentNumber`, NonClustered) in both A and B.
- **Table Scan:** None in either plan.
- **Sort:** One `Sort` operator on `(s.StudentNumber, s.Id)` after the join in both A and B.
- **Aggregate:** Two aggregate operators on `delivery.Enrollments` (`StudentId`) in both A and B — `Stream Aggregate` (partial local aggregation) followed by `Hash Match (Aggregate)` (global aggregation).

## 6. STATISTICS IO and TIME
![Developer A statistics](screenshots/03-dev-a-statistics-io-time.png)
![Developer B statistics](screenshots/04-dev-b-statistics-io-time.png)

- **Logical reads:** Identical across tables — `Enrollments`: `18,541` logical reads (`Scan count 9`), `StudentProfiles`: `2,343` logical reads (`Scan count 9`), `Workfile`: `384` logical reads (`Scan count 16`). Total = `21,268` logical reads (`20,884` table reads + `384` workfile reads) for both A and B.
- **Physical / read-ahead reads:** Nearly identical (`Enrollments` `1` physical + `18,208` / `18,207` read-ahead; `StudentProfiles` `3` physical + `2,221` read-ahead; `Worktable` `1,262` / `1,255` read-ahead from the sort spill; `Workfile` `16` physical + `368` read-ahead).
- **CPU & elapsed time (from the IO/TIME capture):**
  - Developer A: `CPU time = 1,749 ms`, `elapsed time = 709 ms`.
  - Developer B: `CPU time = 1,689 ms`, `elapsed time = 715 ms`.

## 7. Five runs after warm-up
![Five runs results](screenshots/05-five-runs-results.png)

| Run | Order  | A elapsed (ms) | B elapsed (ms) |
|-----|--------|----------------|----------------|
| 1   | A -> B | 718            | 719            |
| 2   | B -> A | 713            | 725            |
| 3   | A -> B | 714            | 700            |
| 4   | B -> A | 686            | 744            |
| 5   | A -> B | 644            | 685            |
| Avg |        | 695.0          | 714.6          |

*(Average CPU time across the 5 warm runs: Developer A = `1,481.4 ms`, Developer B = `1,521.6 ms`.)*

## 8. Comparison
| Metric                    | Developer A | Developer B |
|---------------------------|-------------|-------------|
| Returned rows             | 419,597 | 419,597 |
| Logical reads             | 21,268 (18,541 Enrollments + 2,343 StudentProfiles + 384 Workfile) | 21,268 (18,541 Enrollments + 2,343 StudentProfiles + 384 Workfile) |
| Physical reads            | 20 (plus 22,059 read-ahead) | 20 (plus 22,052 read-ahead) |
| Average CPU time (ms)     | 1,481.4 | 1,521.6 |
| Average elapsed time (ms) | 695.0 | 714.6 |
| Main logical operators    | Index Scan, Aggregate, Repartition Streams, Inner Join, Sort, Gather Streams | Index Scan, Aggregate, Repartition Streams, Inner Join, Sort, Gather Streams |
| Main physical operators   | Index Scan, Stream Aggregate, Hash Match (Aggregate), Bitmap Create, Hash Match (Inner Join), Sort, Parallelism | Index Scan, Stream Aggregate, Hash Match (Aggregate), Bitmap Create, Hash Match (Inner Join), Sort, Parallelism |
| Estimated subtree cost    | 19.6343 | 19.6343 |
| Final conclusion          | Effectively tied (same compiled plan; ~19.6 ms / 2.7% variance within noise) | Effectively tied (same compiled plan; slightly cleaner SQL intent via `EXISTS`) |

## 9. Conclusion
On the current `LmsTrainingLab` data and indexes, **neither query is structurally faster — they are tied** (Developer A averaged `695.0 ms` vs. Developer B's `714.6 ms` across 5 alternating warm runs, with identical `21,268` logical reads and identical `19.6343` estimated cost). That happens because SQL Server's query optimizer proves `s.Id` is unique and automatically transforms Developer A's `INNER JOIN + DISTINCT` into the exact same pre-aggregated hash-join execution plan as Developer B's `EXISTS`.

**Could it flip or diverge if the data grows or the indexes change?**
Yes, in two realistic scenarios:
1. **Only a tiny fraction of students have enrollments (e.g., 100 students out of 1,000,000) or you add `TOP (N)`:** With `StudentProfiles` indexed on `(StudentNumber, Id)` and `Enrollments` indexed on `(StudentId)`, Developer B (`EXISTS`) can scan `StudentProfiles` **in `StudentNumber, Id` order** (eliminating the `Sort`), probe `Enrollments` via `Nested Loops (Left Semi Join)` using an `Index Seek`, and **stop on the very first matching enrollment per student** — whereas `INNER JOIN + DISTINCT` in more complex queries (especially if the join key or uniqueness is obscured, or if a non-unique column is added) can get stuck scanning and deduplicating all enrollments before sorting.
2. **If `Enrollments` grows massively while an index on `Enrollments(StudentId)` is missing or `StudentProfiles` is small:** Both plans depend on cardinality estimates. Right now both plans spill `Sort` and `Hash Match` because SQL Server estimated `116,375` distinct students instead of `419,597`. Updating statistics or adding a covering index on `StudentProfiles(StudentNumber, Id)` would remove the `Sort` operator entirely; with `EXISTS`, SQL Server naturally favors a streaming `Left Semi Join` that short-circuits on the first match. For clarity and optimizer safety as schemas evolve, **Developer B (`WHERE EXISTS`)** is the better pattern to standardize on.
