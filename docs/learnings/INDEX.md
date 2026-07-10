# Learnings — Index

Personal learning notes captured as we build wellnest. One concept per file.

**File naming:** `NN-<topic>-<what-you-learned>.md`
- `NN` — two-digit sequence (the order I learned it; zero-padded so they sort right).
- `<topic>` — a consistent tag from the vocabulary below (keeps related notes together).
- `<what>` — plain kebab-case description, so the filename explains itself.

**Topic vocabulary** (reuse these, don't invent synonyms):
`data-modeling` · `sql` · `jpa` · `spring` · `spring-security` · `concurrency` ·
`redis` · `async` · `aws` · `terraform` · `rag` · `testing` · `observability`

When you add a note, add a one-line pointer here too.

---

## Notes
- [01 — Data modeling: how to derive tables](01-data-modeling-how-to-derive-tables.md) — the process to go from a problem statement to the exact tables an app needs.
- [02 — Data modeling: how each table is used](02-data-modeling-how-each-table-is-used.md) — user stories showing when every wellnest table is created, read, and changed in real usage.
- [03 — JPA entity mapping basics](03-jpa-entity-mapping-basics.md) — turning a table into an `@Entity`: the core annotations, `@ManyToOne`/`@OneToOne`, `@Enumerated(STRING)`, DB-owned columns, `@Version`, and the Lombok-on-entities caution.
- [04 — Spring: how a repository method becomes SQL](04-spring-how-repositories-become-sql.md) — the JPA vs Hibernate vs Spring Data layer cake, boot-time proxy generation, the request flow, and the `Association_Id` derived-query rule.
