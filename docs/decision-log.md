# Decision Log

> The single most important artifact of this project. Every meaningful choice gets an entry:
> **what** was chosen, **over what alternative**, and **why**. This is what turns the build into
> fluent "why X over Y" interview answers. Append new entries; don't delete old ones — if a
> decision is reversed, add a new entry that supersedes it and link back.

Format:
```
### [YYYY-MM-DD] Title
- **Decision:** ...
- **Alternatives considered:** ...
- **Why:** ...
- **Revisit if:** ... (optional)
```

---

### [2026-06-15] Build tool: Maven over Gradle
- **Decision:** Use Maven.
- **Alternatives considered:** Gradle.
- **Why:** Most Spring Boot documentation and reference material uses Maven, which lowers friction
  while learning. Gradle's faster builds and concise DSL aren't worth the extra reference-mismatch
  cost for a solo learning project.
- **Revisit if:** Build times become a real bottleneck.

### [2026-06-15] Local DB/cache: native Postgres + Redis over Docker Compose
- **Decision:** Run Postgres and Redis as native local installs for development.
- **Alternatives considered:** Docker Compose for both.
- **Why:** Postgres is already installed and Redis is a quick native install; Compose adds a moving
  part (Docker daemon) without benefit at this stage. The app connects to `localhost` either way.
- **Trade-off accepted:** Must install the pgvector extension manually (Week 6) and ensure the
  local Postgres major version roughly matches AWS RDS (Week 5) to avoid "works locally" drift.
- **Revisit if:** Onboarding a second dev, or local/prod version drift causes bugs.

### [2026-06-15] Role scope: backend-focused build
- **Decision:** Treat this as a backend-focused project; concentrate the React frontend in Week 8
  as a lighter effort.
- **Alternatives considered:** Full-stack with an early thin frontend slice at end of Week 2.
- **Why:** The senior signal lives in the backend (concurrency, observability, AWS, AI architecture).
  Splitting focus early is a junior trap; stabilize the API contract first, layer UI on top last.
- **Revisit if:** The target role turns out to require demonstrable React depth.

### [2026-06-15] Migrations: Flyway from day one
- **Decision:** Use Flyway for all schema changes starting with the first table.
- **Alternatives considered:** Liquibase; Hibernate auto-DDL (`ddl-auto: update`).
- **Why:** Versioned, reviewable, production-realistic migrations from the start. Auto-DDL hides
  schema drift and isn't safe for the AWS deploy later. Flyway's plain-SQL migrations are simpler
  to reason about than Liquibase's XML/YAML changelogs for this scope.
- **Revisit if:** Complex cross-DB or branching migration needs appear (unlikely here).

### [2026-06-18] Schema ownership: Flyway owns DDL, Hibernate set to `validate`
- **Decision:** Hand-write schema as Flyway migrations; set `spring.jpa.hibernate.ddl-auto: validate`
  so Hibernate only verifies entities match the migrated schema and never mutates it. Entities are
  written by hand to map onto the migration, not the other way around.
- **Alternatives considered:** Entity-first / `ddl-auto: update` (Hibernate generates and alters
  tables from `@Entity` classes); generating a DDL draft from Hibernate then editing into a migration.
- **Why:** `update` is non-deterministic, can't do destructive or data migrations, has no review or
  rollback, and is unsafe against a live DB — a recognised production footgun. Migration-first gives
  deterministic, reviewable, reproducible schema across environments; `validate` catches entity/schema
  drift at boot instead of letting it silently diverge. This is the industry-standard setup for
  production Spring Boot services.
- **Revisit if:** Never expected to reverse; if draft-generation becomes a useful shortcut, the
  migration still remains the committed source of truth.

### [2026-06-18] Enum columns: `VARCHAR + CHECK` over native Postgres `ENUM`
- **Decision:** Model fixed-set columns (`users.role`, `events.status`, etc.) as `VARCHAR` with a
  `CHECK (col IN (...))` constraint, mapped on the Java side via `@Enumerated(EnumType.STRING)`.
  The Java enum is the source of truth; the CHECK is a DB-level guardrail. CHECK string values must
  match the Java enum constant names exactly (same case).
- **Alternatives considered:** Native Postgres `ENUM` type; a lookup/reference table with a FK.
- **Why:** Native `ENUM` is rigid to evolve — `ALTER TYPE ... ADD VALUE` has a non-transactional
  gotcha (conflicts with Flyway's transactional migrations), and removing/renaming values means
  recreating the type. It also needs custom Hibernate type mapping. `VARCHAR + CHECK` evolves with
  plain transactional DDL and maps cleanly with `@Enumerated(STRING)`. A lookup table is more
  flexible but overkill (extra join) for small, rarely-changing sets.
- **Revisit if:** A set grows large or needs admin-managed values/metadata at runtime → promote that
  specific column to a lookup table.

### [2026-06-27] Schema: BIGINT identity PKs, global-unique email, TIMESTAMPTZ
- **Decision:** Primary keys are `BIGINT GENERATED ALWAYS AS IDENTITY` (→ JPA `@GeneratedValue(IDENTITY)`,
  Java `Long`). `users.email` is **globally** `UNIQUE` (single column). All timestamps are `TIMESTAMPTZ`
  (→ Java `Instant`); `created_at DEFAULT now()`. FKs and CHECKs are **explicitly named**; `employer_id`
  columns get a secondary index.
- **Alternatives considered:** `SERIAL`/`UUID` PKs; `INT` PKs; per-tenant email uniqueness
  (`UNIQUE(employer_id, email)`); bare `TIMESTAMP`; auto-named constraints; no FK index.
- **Why:** `IDENTITY` is the SQL-standard successor to legacy `SERIAL` (DB owns the value); `BIGINT`
  is cheap overflow insurance for fast-growing tables (`activities`, `points_ledger`). `UUID` deferred —
  wider, worse index locality, no need for client-side IDs yet. Global-unique email keeps login a single
  `findByEmail` with no tenant disambiguation at the auth boundary (per-tenant is more "correct" B2B but
  needs employer context *before* auth — not worth it at this scope). `TIMESTAMPTZ`→`Instant` avoids the
  local-time-read-back-in-another-zone bug. Named constraints make later `ALTER`/`DROP` migrations
  predictable; Postgres does **not** auto-index FKs, but every multi-tenant query filters `employer_id`.
- **Revisit if:** A true B2B requirement appears (same person, two employers) → move to per-tenant email;
  or distributed ID generation is needed → reconsider UUIDs.

### [2026-06-27] Lean scope: defer breadth "good-to-have" features (zero topic loss)
- **Decision:** Trim the active build to the **topic-carrying core**. Cut the following and park them in
  the **Good-to-have (deferred)** backlog below. Each was removed *only* because another feature already
  exercises the same learning topic, so topic coverage is unchanged:
  - **Personalized recommendations (AI)** — RAG/pgvector/citations covered by the benefits assistant.
  - **Team challenges / team standings** — Redis sorted sets covered by the per-challenge leaderboard.
  - **Employer + admin dashboards** (metrics/aggregation endpoints) — multi-tenancy & RBAC covered by core CRUD.
  - **SES email notifications** — no hard concept beyond the SQS/DLQ async already built.
  - **JMeter pass** — load testing covered by k6.
  - **Prometheus + Grafana** — observability covered by CloudWatch.
  - **Extra chaos drills** (beyond 1–2) — post-mortem skill covered by the double-spend (+ one queue-backup) drill.
  - **Frontend admin-UI polish** — the "I built React" signal is carried by member-facing screens.
- **Kept despite looking cuttable:** manual activity logging (trivial; the early "points faucet" to test
  redemption before SQS lands in Wk 4); admin **void/refund logic** (carries the compensating-entry ledger
  pattern); the **virtual-threads experiment** (sole carrier of the Java 21 virtual-threads topic — cutting
  it *would* lose a topic).
- **Alternatives considered:** Build all breadth (every endpoint + all four Personify pillars); cut deeper
  (drop virtual threads / manual logging too).
- **Why:** Lean start. Every cut item is a **redundant carrier** — removing it loses zero topics while
  shedding ~a week of breadth work, redirected as buffer into the concurrency centerpiece (Wk 3) and the
  AWS deploy (Wk 5), the two phases that most need slack. The cut items are *demo surface*, not learning —
  parked, not deleted.
- **Revisit if:** Ahead of schedule, or an interview demo needs more visible surface — re-add cheapest
  first: a single employer-dashboard endpoint.

### [2026-07-02] created_at: DB-generated (`DEFAULT now()` + `@Generated`) over app-side timestamp
- **Decision:** `created_at` columns carry `DEFAULT now()` in the migration; entities map the field as
  `@Column(insertable = false, updatable = false)` + Hibernate `@Generated(event = EventType.INSERT)`.
  The DB assigns the value on insert; Hibernate omits the column from the INSERT and re-selects it back
  into the entity afterwards.
- **Alternatives considered:** Hibernate `@CreationTimestamp` (JVM sets the value at persist time);
  setting it by hand in service code / `@PrePersist`.
- **Why:** One source of truth — the database clock — so app inserts and raw seed SQL (Day 4) behave
  identically; consistent with "Flyway/DB owns the schema." `@Generated(INSERT)` does the read-back so
  the in-memory entity isn't `null` right after `save()` (which would otherwise surface as a null
  `createdAt` in API responses). `updatable = false` guarantees a creation timestamp is never rewritten.
- **Revisit if:** We need app-controlled creation times, or DB/JVM clock skew ever matters.

### [2026-07-02] JPA relationships: `@ManyToOne(fetch = LAZY)` associations over raw FK id fields
- **Decision:** Model FK columns (`users.employer_id`, `challenges.employer_id`) as
  `@ManyToOne(fetch = FetchType.LAZY)` associations to the parent entity (`private Employer employer`),
  with `@JoinColumn(name = "employer_id")` — not as scalar `Long employerId` fields.
- **Alternatives considered:** A plain `Long employerId` mapped with `@Column` (raw FK id).
- **Why:** Object navigation (`user.getEmployer()`) and idiomatic JPA association mapping, which the
  learning goal wants fluency in. **`LAZY` is set explicitly** because `@ManyToOne` defaults to `EAGER`
  — a well-known over-fetch / N+1 footgun that pulls the parent on every load whether needed or not.
  The field is named for what it holds (an `Employer` object → `employer`), while the DB column name
  lives in `@JoinColumn`; field name and column name are deliberately decoupled.
- **Revisit if:** A specific read-heavy path needs to avoid the join/proxy → use a raw id (or a
  projection) just there.

### [2026-07-06] `rewards` is a per-employer catalog (gets `employer_id` FK)
- **Decision:** `rewards` carries an `employer_id` FK (+ index), same shape as `challenges`. Each
  employer curates and funds its own reward catalog; members only see/redeem their own tenant's rewards.
- **Alternatives considered:** A single global reward catalog shared across all tenants (no `employer_id`).
- **Why:** Domain-correct — the employer sponsors the perks and owns the stock; a global catalog leaves
  "whose budget paid for this stock?" undefined and leaks multi-tenancy. Keeps `rewards` consistent with
  every other domain table (all `employer_id`-scoped), so the Week 2 "scope every query to the caller's
  tenant" rule applies uniformly. Adds a tenant-authorization check to the redemption path (you may only
  redeem *your* employer's rewards) — good practice — at the cost of one FK + one index.
- **Revisit if:** A cross-tenant/marketplace reward model is ever wanted → introduce a global catalog
  alongside the per-employer one.

### [2026-07-06] Defer the entire KB/RAG subsystem (`kb_documents`, `kb_chunks`) to Week 6
- **Decision:** Do **not** create the KB tables in Day 4. The whole RAG schema — `kb_documents`,
  `kb_chunks`, `CREATE EXTENSION vector`, and the real `embedding vector(1536)` column — lands together
  in one Week 6 migration, at the point RAG is actually built.
- **Alternatives considered:** Create stub KB tables now (no vector column) and `ALTER` in the embedding
  column in Week 6; create the real vector column now (requires installing pgvector locally today).
- **Why:** The KB tables are an **isolated island** — no core-domain table has an FK into them, so there
  is zero coupling reason to create them early (the usual "make it exist so FKs resolve" argument doesn't
  apply). Flyway is append-only, so deferral is free and *cleaner*: the RAG schema arrives as one coherent
  unit with the vector column real from birth, instead of a stub-now/`ALTER`-later split. Keeps pgvector
  (a compile/install yak-shave on Intel macOS) off the critical path until it's genuinely needed. Same
  lean-scope philosophy as the 2026-06-27 cut, applied at the schema level (YAGNI). Supersedes the earlier
  "11 tables / KB stubs in Day 4" plan.
- **Revisit if:** Never expected to reverse; if some core feature unexpectedly needs to reference KB data
  before Week 6, create the tables then.

### [2026-07-06] `points_ledger` is append-only; `reason` and `ref_type` are enums
- **Decision:** `points_ledger` is an **append-only** truth table — rows are never `UPDATE`d or `DELETE`d.
  A balance change is one immutable row with a signed `delta`; the wallet's cached `balance` must equal
  `SUM(delta)` per user (the invariant). Reversals use the **compensating-entry** pattern: an admin
  void/refund appends an equal-and-opposite row rather than editing the original. Both `reason`
  (`EARN`/`REDEEM`/`VOID`/`REFUND`) and `ref_type` (`ACTIVITY`/`REDEMPTION`/…) are typed enums
  (`VARCHAR + CHECK` ↔ `@Enumerated(STRING)`); `ref_type` + `ref_id` form a polymorphic pointer to the
  originating row. (Exact enum members finalized when the entities are written.)
- **Alternatives considered:** Mutable ledger (edit/delete rows); free-text `reason`/`ref_type`.
- **Why:** Append-only gives an auditable, reconstructable money history — the balance can always be
  re-derived from `SUM(delta)`, and no past fact is ever destroyed. Code *branches* on `reason`/`ref_type`
  (a `REFUND` accounts differently than an `EARN`), so they must be closed types, not typo-prone strings;
  the CHECK is a real guardrail on the one table where a bad, un-editable row is most costly. Consistent
  with the project-wide `VARCHAR + CHECK` enum decision (2026-06-18).
- **Revisit if:** An enum set needs runtime-managed values → promote that column to a lookup table.

### [2026-07-06] Seed data via versioned `V3__seed.sql`
- **Decision:** Dev seed/fixture rows are inserted by a versioned Flyway migration `V3__seed.sql` (runs
  once, after `V2`, in FK-safe order: employer → users → challenges → rewards → …).
- **Alternatives considered:** Repeatable `R__seed.sql` (re-runs on checksum change, needs idempotent
  `ON CONFLICT` inserts); manual pgAdmin inserts.
- **Why:** Simplest thing that works — automatic on boot, deterministic order, no idempotency ceremony.
  Travels to a fresh AWS RDS identically at deploy (Week 5), unlike manual inserts. Repeatable migrations
  are for often-tweaked reference data and force every insert to be idempotent — unnecessary for throwaway
  fixtures right now.
- **Revisit if:** Fixtures start needing frequent reshaping during Weeks 2–3 → move them out of committed
  migration history into a local-only `data.sql` / `@Profile("dev")` seeder, keeping `V__` for structure.
