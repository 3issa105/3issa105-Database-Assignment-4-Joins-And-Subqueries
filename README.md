# Database Assignment 4: Connect, Summarize & Compare
**Simulation Academy - .NET Diploma (Cycle 1)**

- **Student Name:** Ahmed Mohamed Eissa
- **GitHub:** [@3issa105](https://github.com/3issa105)
- **Track:** Backend .NET
- **Branch:** `assignment/1-14`
- **Database:** `LmsTrainingLab`

## Repository Structure

- `queries/assignment-4.sql` — All 20 T-SQL solutions labeled `-- Task 01` through `-- Task 20`.
- `performance/TASK-20.md` — Benchmark and execution plan comparison report for Task 20 (`Developer A` vs. `Developer B`).
- `performance/screenshots/` — Execution plan, `STATISTICS IO / TIME`, and 5-run benchmark screenshots referenced in `TASK-20.md`.
- `submission/assignment/` — Submission portal index.

## Running the Script

Run the full script against a fresh copy of `LmsTrainingLab` in SSMS or via `sqlcmd`:

```bash
sqlcmd -S . -E -C -I -b -d LmsTrainingLab -i queries/assignment-4.sql
```
