# Corporate Wellbeing Platform — Design Document

> Living design doc. Started Week 1. Update as decisions change.
> Companion file: [decision-log.md](./decision-log.md) — the running "chose X over Y because Z" record.

---

## 1. Problem statement

Employers buy a wellbeing platform to keep their workforce healthy and engaged. Members join
**wellness challenges**, log activity (often synced from wearables), **earn points** for healthy
behaviour, and **redeem those points for rewards**. The platform also helps members understand their
health benefits via an AI assistant, and gives employers analytics on participation and outcomes.

Modeled on **Personify Health**. Their real product spans four pillars — wellbeing programs, health
navigation, clinical/condition management, and health-plan administration. **This build implements
the _engagement core_ deeply** (challenges → activity → points → rewards, plus the AI benefits
assistant) and treats the other pillars as stubs / future work. Depth on one slice over breadth
across four.

The deceptively hard part — and the centerpiece of this build — is the **points economy under
concurrency**: when many members redeem at the same instant, spend points **exactly once** and never
oversell a limited reward. 1,000 members, 10 gift cards left → grant exactly 10, never 11, and never
let a single member's points be spent twice.

**Scope note:** Backend-focused. Weeks 1–7 are backend + infra + AI + load testing. A React
frontend is a lighter, single-week effort in Week 8.

---

## 2. User types

| Role | What they do |
|------|--------------|
| **Member** (employee) | Join challenges, log/sync activity, see leaderboards, earn & spend points on rewards, ask the AI assistant about their benefits. |
| **Employer admin** | Create challenges & reward catalogs for their company, view workforce participation & outcomes dashboards. |
| **Platform admin** | Manage employers/users, moderate rewards, handle redemption disputes/refunds, view platform-wide metrics. |

All non-public routes are behind JWT auth + role checks. **Multi-tenant:** every member, challenge,
and reward is scoped to an `employer`; one company can never see another's data.

### Pillars NOT built (named, stubbed, or future)
Health coaching (a `COACH` role with assignment-scoped access to their members), health navigation &
advocacy, deep clinical/condition management, and health-plan administration (claims/TPA). Mentioned
as platform context; out of scope for this build. *Coach is deliberately deferred — it duplicates
"read members' data" without touching the centerpiece; revisit it as a standalone feature if an
assignment-scoped authorization example is wanted.*

---

## 3. Core flows

### 3.1 Earn → redeem (the centerpiece)
```
log/sync activity → award points (ledger + wallet) → browse rewards
  → redeem: debit points + decrement reward stock (atomic) → fulfil reward
```

- **The bug to witness first:** naive code (read `balance`/`stock`, then write the decremented
  value) lets two concurrent redemptions read the same starting numbers and **double-spend points**
  or **oversell a reward**.
- **Fixes, in order of learning:**
  1. **Optimistic locking** — `version` column on `points_wallet` and `rewards`; the update fails if
     the row changed underneath; retry or reject. *Start here.*
  2. **Pessimistic locking** — `SELECT ... FOR UPDATE` to lock the row for the transaction.
  3. **Redis distributed lock** — when coordination spans more than one row/service.
- **Plus:** idempotency keys (a double-clicked "Redeem" doesn't redeem twice), correct transaction
  boundaries, and a clean "insufficient points / out of stock" response for losers of the race.
- **Integrity invariant:** `points_wallet.balance == SUM(points_ledger.delta)` for every user. The
  ledger is the append-only source of truth; the wallet is a fast-read cached total. Refunds/voids
  are **compensating entries** (a new `+N` row), never edits or deletes.

### 3.2 Activity ingestion (async, Week 4)
Wearable sync (Fitbit/Apple/Google) posts activity events. Instead of processing inline, publish to
**SQS**; a worker validates, dedupes, awards points, and updates leaderboards. Retries + a
**dead-letter queue** for events that keep failing. Ingestion is **idempotent** (same device event
processed twice = awarded once).

### 3.3 Challenges & leaderboards
Members join a challenge for a date window; their activity during that window contributes to a
**real-time leaderboard** (Redis sorted set) and, at challenge end, to points awards. *Team
challenges (aggregating member scores into team standings) are deferred to good-to-have — see
[decision log](./decision-log.md).*

### 3.4 AI / RAG flow (Weeks 6–7) — the PercyIQ analog
- **Benefits assistant (lead AI feature):** member asks "what does my plan cover for physical
  therapy?" → answered from a knowledge base (plan documents, benefits summaries, FAQs, policies)
  via retrieval + grounded generation **with citations**. Returns "I don't have that information" on
  weak retrieval.
- **Personalized recommendations** *(deferred — good-to-have):* suggest a next challenge / habit
  nudge based on the member's activity profile.

---

## 4. Data model (core tables)

Grouped into clusters. FK lives on the "many" side; `1──<` points one → many.

```
employers      id, name, created_at
users          id, employer_id, email, password_hash, role, created_at
                 (role: MEMBER / EMPLOYER_ADMIN / ADMIN)

challenges     id, employer_id, name, type, starts_at, ends_at, status, created_at
challenge_members  id, challenge_id, user_id, joined_at      ← M:N join (UNIQUE challenge+user)
activities     id, user_id, type(STEPS/WORKOUT/SLEEP), value, source, recorded_at

points_wallet  id, user_id (UNIQUE), balance, version        ← 1:1 with user; concurrency
points_ledger  id, user_id, delta, reason, ref_type, ref_id, created_at   ← append-only truth
rewards        id, name, points_cost, stock_quantity, version, status, created_at  ← scarce stock
redemptions    id, user_id, reward_id, points_spent, status,
               idempotency_key (UNIQUE), created_at          ← the "purchase"

kb_documents   id, employer_id, title, source, created_at    ← RAG knowledge base
kb_chunks      id, document_id, chunk_text, embedding(vector), chunk_index
```

**Relationships:**
- `employers 1──< users`, `1──< challenges`, `1──< kb_documents` (multi-tenant root)
- `users >──< challenges` via `challenge_members` (many-to-many)
- `users 1──< activities`
- `users 1──1 points_wallet`, `users 1──< points_ledger`
- `rewards 1──< redemptions`, `users 1──< redemptions`
- `kb_documents 1──< kb_chunks`

**Where the concurrency fight happens:** `points_wallet.balance` + `rewards.stock_quantity`, both
guarded by a `version` column, both decremented inside one redemption transaction.

**New shapes vs. a basic CRUD app** (slow down here): the **M:N join table**, the **1:1 wallet**,
and the **append-only ledger + cached balance** pattern.

---

## 5. API surface (REST)

**Auth:** `POST /auth/register`, `POST /auth/login` (returns JWT)

**Challenges:** `GET /challenges`, `GET /challenges/{id}`, `POST /challenges/{id}/join`,
`GET /challenges/{id}/leaderboard`

**Challenges (employer admin):** `POST /challenges`, `PUT /challenges/{id}`

**Activity:** `POST /activities` (manual log), `POST /integrations/wearable/sync` (async ingest),
`GET /me/activities`

**Points & rewards:** `GET /me/wallet`, `GET /me/ledger`, `GET /rewards`,
`POST /redemptions` (with `Idempotency-Key` header), `GET /me/redemptions`

**AI:** `POST /assistant/benefits/ask` (RAG) — *`GET /me/recommendations` deferred (good-to-have)*

**Employer dashboard** *(deferred — good-to-have):* `GET /employer/dashboard`, `GET /employer/challenges/{id}/results`

**Admin:** `GET /admin/users`, `GET /admin/employers`, `POST /admin/redemptions/{id}/void`

---

## 6. Tech stack

| Layer | Choice |
|-------|--------|
| Language / framework | Java 21, Spring Boot 3, Spring MVC, Spring Data JPA, Spring Security |
| Build tool | **Maven** |
| AI | Spring AI (RAG, embeddings, LLM calls) |
| DB | PostgreSQL + pgvector (primary store + vector store in one) |
| Cache / locks / leaderboards | Redis (incl. sorted sets) |
| Async | SQS (with DLQ) |
| Email / notifications | SES *(deferred — good-to-have)* |
| Auth | JWT + role-based access |
| Frontend | React + MUI (Material UI) (Week 8, lighter) |
| Containers | Docker → ECS/Fargate, images in ECR |
| IaC | Terraform |
| CI/CD | GitHub Actions |
| Observability | CloudWatch (logs, metrics, alarms) — *Prometheus + Grafana deferred* |
| Testing | JUnit 5, Mockito, Testcontainers, integration tests |
| Load testing | k6 — *JMeter pass deferred* |

**Local dev:** Postgres + Redis run as **native local installs** (not Docker Compose). Versions
pinned when containerizing for AWS in Week 5; pgvector installed locally in Week 6. See decision log.

---

## 7. AWS architecture

```
                          Internet
                             │
                  [ API Gateway / ALB ]
                             │
         [ ECS Fargate — Spring Boot app ]  ←── images from ECR
              │              │             │
          [ RDS ]      [ ElastiCache ]   [ SQS ] ──► [ Worker / DLQ ]
          Postgres        Redis            │
          (+pgvector)   (leaderboards)     ▼
                                       [ SES ]   notifications

  [ S3 ]              reward assets / uploaded docs
  [ Secrets Manager ] DB creds, LLM key, integration secrets
  [ IAM / VPC ]       permissions + private networking
  [ CloudWatch ]      logs, metrics, alarms (incl. queue-depth + billing alarm)
```

**Core services:** ECS/Fargate, ECR, RDS, ElastiCache, SQS, S3, IAM, VPC, CloudWatch.
**Very likely:** Secrets Manager, API Gateway. **All provisioned via Terraform.**
*(SNS/SES notifications deferred — good-to-have; shown dashed in the sketch above as future work.)*

---

## 8. Cross-cutting disciplines

- **Decision log** — every "chose X over Y because Z," maintained all 8 weeks.
- **Post-mortems** — one per chaos drill (what broke, how detected, root cause, fix, monitoring added).
- **Observability** — structured logs + correlation IDs threaded through app *and* async worker;
  metrics + dashboards that visibly react during load tests; alarms on error-rate, queue depth, billing.

---

## 9. If behind, cut in this order
> Note: the breadth "good-to-have" features were already cut up front (2026-06-27) to keep the build
> lean — see the [decision log](./decision-log.md) and roadmap. This list is the *next* tier to trim.

1. **Never cut:** concurrency flow (Wk 3), deployment (Wk 5), observability + 1–2 chaos drills (Wk 6–7).
2. Trim first: frontend polish (keep earn/redeem flow, drop admin UI refinement).
3. Then: reduce AI to RAG-only (drop personalized recommendations).
4. Then: fewer chaos drills (keep double-spend, queue backup, one AI drill).
