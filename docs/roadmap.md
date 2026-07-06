# Roadmap — Corporate Wellbeing Platform

> 8-week plan. Weeks 1–7 are backend + infra + AI; Week 8 is a lighter React frontend.
> Companion: [design.md](./design.md) (the system) and [decision-log.md](./decision-log.md) (the why).

**You are here:** Week 1 — Days 1–3 done (design, env, and the first three tables + entities booting
green under `validate`); **next up is Day 4** — the rest of the data model (`challenge_members`,
`activities`, points/rewards/redemptions, KB stubs) + Spring Data repositories + seed data. Pace is set
to *gentle ramp*: CRUD-first, smallest winnable steps, concurrency/AI theory deferred until we hit it.

**Scope (trimmed 2026-06-27):** the plan is the lean, topic-carrying core. Breadth features
(dashboards, team challenges, SES, JMeter, Prometheus/Grafana, recommendations) are deferred to
*good-to-have* — see [§ Deferred](#deferred--good-to-have) and the [decision log](./decision-log.md).
Each cut loses **zero** learning topics.

---

## Week 1 — Design & Foundation
**Goal:** written design, a running skeleton app, and the full data model on native Postgres + Redis.

- **Day 1 — Design doc + repo** ✅ *(re-skinned this session)*
  - Problem statement, four user roles, core flows, AWS sketch, data model. Decision log started. Repo set up.
- **Day 2 — Local environment** ✅ *(carries over 100% untouched)*
  - Spring Boot 3 / Java 21 scaffold; native Postgres + Redis; `application.yml`; `/actuator/health` green (db + redis UP).
- **Day 3 — Data model part 1** ✅
  - Migrate `employers`, `users`, `challenges` (+ `Role`, `ChallengeStatus` enums). JPA entities, boot green under `validate`.
- **Day 4 — Data model part 2**
  - `challenge_members` (M:N), `activities`, `points_wallet` (1:1 + `version`), `points_ledger` (append-only), `rewards` (`employer_id`, `stock_quantity`, `version`), `redemptions` (`idempotency_key`).
  - New enums: `ActivityType`, `RewardStatus`, `RedemptionStatus`, plus ledger `reason`/`ref_type`.
  - JPA entities (`@Version`, `@OneToOne`, M:N-as-entity) + **Spring Data repositories**. Seed via `V3__seed.sql`.
  - *(KB tables `kb_documents`/`kb_chunks` deferred to Week 6 — see decision log 2026-07-06.)*
- **Day 5 — Review + buffer**
  - Verify schema, clean up, first few unit tests (start the testing habit). Catch up if behind.

## Week 2 — Auth & Core APIs
**Goal:** secured, multi-tenant CRUD over the core domain.
- Spring Security + **JWT**: `POST /auth/register`, `POST /auth/login`; role-based access (MEMBER/EMPLOYER_ADMIN/ADMIN).
- **Multi-tenancy:** scope every read/write to the caller's `employer_id`.
- CRUD APIs: challenges (admin create / member browse + join), activity logging, wallet & ledger reads, rewards browse.
- DTOs, bean validation, global exception handling. HTTP/Postman collection committed.

## Week 3 — Concurrency centerpiece ⭐ (never cut)
**Goal:** redeem points exactly once; never oversell a reward.
- Reproduce the **double-spend / oversell** bug with a concurrent test (the "witness it first" step).
- **Optimistic locking** (`version` on `points_wallet` + `rewards`) inside the redemption transaction. *Start here.*
- **Pessimistic locking** (`SELECT ... FOR UPDATE`) variant.
- **Redis distributed lock** variant; when to reach for each.
- **Idempotency keys** on `POST /redemptions` (double-click ≠ double redeem).
- Decision-log entry comparing the three approaches.

## Week 4 — Async ingestion & leaderboards
**Goal:** wearable activity flows through a queue; leaderboards are live.
- Publish activity events to **SQS**; worker validates, **dedupes (idempotent)**, awards points, updates standings.
- **DLQ** + retries for poison events.
- **Redis sorted sets** for real-time challenge leaderboards. *(Team standings → deferred.)*

## Week 5 — Testing, containers, cloud (never cut: deploy)
**Goal:** tested, containerized, deployed on AWS via IaC.
- **Testcontainers** integration tests + Mockito unit tests over the core flows.
- **Dockerize**; push to **ECR**.
- **Terraform:** VPC, RDS, ElastiCache, ECS/Fargate, SQS, IAM, Secrets Manager.
- Deploy to **ECS/Fargate**; **CI/CD** via GitHub Actions. ⚠️ first-time AWS — budget slack here.

## Week 6 — Observability + RAG part 1 (never cut: observability + drills)
**Goal:** you can see the system; the knowledge base exists.
- Structured logs + **correlation IDs** threaded through app *and* worker; CloudWatch metrics, dashboards, alarms (error-rate, queue depth, billing).
- **pgvector** installed; **create** `kb_documents` + `kb_chunks` (with real `embedding vector(1536)`) in one migration; ingest documents → chunks with embeddings. *(KB tables deferred here from Day 4 — decision log 2026-07-06.)*
- First **chaos drill** (double-spend under load) + post-mortem.

## Week 7 — AI finish + load testing + chaos
**Goal:** the benefits assistant works; the system is proven under load.
- **RAG benefits assistant:** retrieval + grounded generation **with citations** + "I don't have that information" fallback. *(Recommendations → deferred.)*
- **k6** load tests; virtual-threads experiment. One more chaos drill (queue backup) + post-mortem.

## Week 8 — React frontend (lighter)
**Goal:** a thin but real UI over the API.
- React + MUI: auth, challenge browse/join, leaderboard, wallet, rewards + redeem, benefits-assistant chat.

---

## Definition of done (backend)
- ✅ Skeleton app boots, connects to Postgres + Redis, `/health` works
- ⬜ Full schema migrated (all core tables) + entities + repositories
- ⬜ Auth + multi-tenant CRUD
- ⬜ Concurrency-safe redemption (optimistic → pessimistic → Redis), idempotent
- ⬜ Async ingestion + DLQ + leaderboards
- ⬜ Tested, containerized, deployed via Terraform with CI/CD
- ⬜ Observability + ≥1 chaos drill + post-mortem
- ⬜ RAG benefits assistant with citations
- ✅ Design doc + decision log maintained throughout

## Deferred — good-to-have
Parked on 2026-06-27 to keep the build lean; **none of these change topic coverage** (each is a
redundant carrier — see [decision log](./decision-log.md)). Re-add cheapest-first if time allows.

- Personalized recommendations (AI) — covered by the RAG benefits assistant.
- Team challenges / team standings — covered by the per-challenge leaderboard (Redis sorted set).
- Employer + admin dashboards (metrics/aggregation) — covered by core multi-tenant CRUD + RBAC.
- SES email notifications — no new concept beyond SQS/DLQ async.
- JMeter pass — covered by k6.
- Prometheus + Grafana — covered by CloudWatch.
- Extra chaos drills beyond 1–2 — covered by the double-spend (+ one queue-backup) drill.
- Frontend admin-UI polish — React signal carried by member-facing screens.

*Kept on purpose:* manual activity logging (early points faucet for testing redemption), admin
void/refund logic (compensating-entry ledger pattern), virtual-threads experiment (only carrier of
that topic).

## "Talkable core" milestone
End of **Week 4** (~40–55 focused hours): auth + multi-tenant CRUD + concurrency-safe redemption +
one async flow. Enough to confidently whiteboard the system in an interview before AWS/RAG land.

## If behind, cut in this order
See [design.md §9](./design.md). Never cut: concurrency (Wk 3), deploy (Wk 5), observability + 1–2 drills (Wk 6–7).
