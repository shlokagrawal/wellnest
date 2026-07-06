# 02 — Data modeling: how each table is actually used (user stories)

> A table isn't real until you can tell the user story that reads and writes it. This note walks
> every table in the wellnest schema and shows *when* a row is created, read, or changed during
> real usage. Companion to [01 — how to derive tables](01-data-modeling-how-to-derive-tables.md):
> that note is about *finding* the tables; this one is about *how they live*.

## The cast (reused throughout)

- **Acme Corp** — a company that buys wellnest for its employees → one `employers` row.
- **Anita** — Acme's HR admin (`EMPLOYER_ADMIN`); sets up challenges and rewards.
- **Priya** — an Acme employee (`MEMBER`); our main character — walks, logs activity, earns points, redeems a reward.
- **You** — the platform operator (`ADMIN`); occasionally fixes things (voids a fraudulent redemption).

---

## 1. `employers` — "who is the customer company"

**What it is:** the root of a tenant. Every other piece of data ultimately belongs to one employer.

**Story:** Acme signs a contract. One row is created: `{id: 1, name: "Acme Corp"}`.

**How it's used:** mostly *read*, rarely written. Its real job is to be the thing every query filters
by. When Priya logs in, the system knows she's `employer_id = 1`, and from then on **every** list she
sees — challenges, rewards, leaderboards — silently carries `WHERE employer_id = 1`. That filter keeps
Acme's data invisible to other companies. This is **multi-tenancy**, and `employers` is its anchor.

---

## 2. `users` — "every person who logs in"

**What it is:** one row per human with an account — members and admins alike. `role` distinguishes them.

**Story:** Acme onboards 500 employees, each a `users` row `{id, employer_id: 1, email, password_hash,
role: 'MEMBER'}`. Anita is `role: 'EMPLOYER_ADMIN'`. You are `role: 'ADMIN'`.

**How it's used:**
- **Login (Week 2):** `SELECT * FROM users WHERE email = ?` → check password hash → issue a JWT. The
  most-run query in the whole app.
- **Authorization (RBAC):** `role` decides what each can do — MEMBER joins/redeems, EMPLOYER_ADMIN
  creates challenges/rewards, ADMIN voids redemptions. Same endpoints, different permissions.
- **The tenant tag:** `employer_id` on this row is where the multi-tenancy filter *comes from* — the
  session is stamped with it at login.

---

## 3. `challenges` — "the campaigns members join"

**What it is:** a time-boxed goal an employer runs — "October Steps, walk 10k/day for 30 days."

**Story:** Anita creates `{employer_id: 1, name: "October Steps", type: "STEPS", starts_at, ends_at,
status: 'DRAFT'}`. While editing → `DRAFT`. When ready she flips `status → 'ACTIVE'` and members can see
and join it. After October → `COMPLETED`, eventually `ARCHIVED`.

**How it's used:**
- **Admin writes it** (create + status transitions across its lifetime).
- **Members read it:** `SELECT * FROM challenges WHERE employer_id = 1 AND status = 'ACTIVE'` → Priya
  sees "October Steps" and taps **Join** — which creates a `challenge_members` row.

---

## 4. `challenge_members` — "who joined which challenge" (M:N junction)

**What it is:** the bridge. A challenge has many members; a member joins many challenges. Neither
`challenges` nor `users` can hold that many-to-many fact alone, so this table holds it — one row per
*(challenge, member)* pair.

**Story:** Priya taps Join on October Steps → `{challenge_id: 7, user_id: 42, joined_at: now}`. She later
joins Meditation May → `{challenge_id: 9, user_id: 42}`. Ravi joins October → `{challenge_id: 7, user_id: 55}`.

```
challenge_id | user_id
     7       |   42     ← Priya in October Steps
     9       |   42     ← Priya in Meditation May
     7       |   55     ← Ravi in October Steps
```

**How it's used:**
- **"Which challenges am I in?"** → `WHERE user_id = 42` (why we indexed `user_id`).
- **"Who's competing in October Steps?"** → `WHERE challenge_id = 7` (feeds the Week 4 leaderboard).
- **`UNIQUE(challenge_id, user_id)`** stops a double-tap from joining twice — the DB rejects the second insert.

Classic junction-table pattern (same shape as `order_items`).

---

## 5. `activities` — "the raw things members do" (the points faucet)

**What it is:** a log of every wellbeing action. Where points *originate* — hence "faucet."

**Story:** Priya walks 8,000 steps on Oct 3rd → `{user_id: 42, challenge_id: 7, type: 'STEPS',
quantity: 8000, occurred_at: 'Oct 3 18:00', created_at: 'Oct 3 21:00'}`. `occurred_at` (when she walked)
differs from `created_at` (when her phone synced) — a real gap we modeled for.

**How it's used:**
- **Insert-heavy:** every sync/workout/meditation is a new row. Grows fast (why the PK is `BIGINT`).
- **It's the *input* to points, not the points themselves.** A service reads a new activity → decides
  "8,000 steps = 50 points" → writes that consequence into the **ledger**. The activity says *what
  happened*; it never stores points.
- Feeds challenge progress: `SUM(quantity) WHERE user_id = 42 AND challenge_id = 7`.

---

## 6. `points_wallet` — "how many points you have right now" (1:1, cached balance)

**What it is:** exactly one wallet per user, holding one fast-to-read number: the current balance.

**Story:** On account creation Priya gets `{user_id: 42, balance: 0, version: 0}`. After 8,000 steps earn
50 points, balance = `50`. The app header shows "You have 50 points" — one cheap read of this row.

**How it's used:**
- **Read constantly** — every screen shows the balance. You don't want to `SUM` the whole ledger each
  time, so the wallet **caches** the total. That's the entire reason it exists.
- **`version` = concurrency guard (Week 3's star):** updates do `SET balance = ?, version = version + 1
  WHERE id = ? AND version = ?`. If two requests try to spend at once, only one's `version` matches;
  the other is rejected and retried. Stops the "spent the same points twice" bug.
- **`UNIQUE(user_id)`** enforces 1:1 — Priya can never have two wallets.

---

## 7. `points_ledger` — "the permanent history of every points change" (append-only truth)

**What it is:** the bank statement. Every change to any balance is one **immutable** row. The wallet is a
convenience cache; **the ledger is the truth.**

**Story:**
```
user_id | delta  | reason  | ref_type   | ref_id
  42    | +50    | EARN    | ACTIVITY   |  901    ← from her 8,000 steps (activity #901)
  42    | -5000  | REDEEM  | REDEMPTION | 1201    ← she buys a voucher (redemption #1201)
  42    | +5000  | REFUND  | REDEMPTION | 1201    ← you reverse it; a NEW row, not an edit
```

**How it's used:**
- **Append-only — never UPDATE or DELETE.** Reversing a redemption doesn't erase the `-5000`; it appends
  a compensating `+5000`. History stays honest and auditable (the void/refund pattern).
- **The invariant:** `wallet.balance == SUM(ledger.delta)` per user. Here 50 − 5000 + 5000 = 50. If they
  ever disagree, that's a bug — and because the ledger is truth, you can always *rebuild* the wallet from it.
- **`ref_type` + `ref_id`** answer "*why* did this happen?" — trace `+50` to activity #901, `-5000` to
  redemption #1201. A polymorphic pointer (no FK, because the target table depends on `ref_type`).

**Why two tables (wallet + ledger)?** Speed vs. truth. The wallet gives a one-row instant read; the
ledger gives a complete, tamper-evident history. Together: fast *and* correct.

---

## 8. `rewards` — "the catalog members spend points on"

**What it is:** the per-employer store. Each row is a redeemable item with a points price and limited stock.

**Story:** Anita stocks `{employer_id: 1, name: "₹500 Amazon Voucher", points_cost: 5000,
stock_quantity: 20, status: 'ACTIVE', version: 0}`. Only 20 exist — that scarcity is the drama of Week 3.

**How it's used:**
- **Members browse:** `SELECT * FROM rewards WHERE employer_id = 1 AND status = 'ACTIVE'`. Because rewards
  are per-employer, Priya only ever sees Acme's rewards, never another company's.
- **`stock_quantity` is the scarce resource:** redeeming decrements it; at 0, no one else can claim one.
- **`version` (again):** guards the stock. If Priya and Ravi both grab the *last* voucher simultaneously,
  the version check lets only one succeed — you never sell 21 of 20. This is the "oversell" half of the
  concurrency problem (the wallet was the "double-spend" half).

---

## 9. `redemptions` — "the record of a member claiming a reward" (exactly-once)

**What it is:** one row each time someone spends points on a reward — the transaction record tying a
user, a reward, and a points cost together.

**Story:** Priya taps Redeem → `{user_id: 42, reward_id: 3, idempotency_key: "abc-123",
points_spent: 5000, status: 'PENDING'}`. In a single transaction the system also decrements her wallet
(−5000, version-guarded), decrements the voucher stock (−1, version-guarded), and writes the ledger row.
Once fulfilled, `status → 'FULFILLED'`.

**How it's used:**
- **`idempotency_key` = exactly-once:** bad wifi, Priya taps Redeem twice; both requests carry the same
  key "abc-123". The first inserts; the second hits `UNIQUE(idempotency_key)` and is rejected → the
  system returns the *existing* redemption instead of charging 5000 twice. A double-tap ≠ double-charge.
- **`points_spent` is a snapshot:** records she paid 5000 *at that moment*. If Anita later reprices the
  voucher to 4000, her past redemption still correctly says 5000 — never rewrite history by re-reading
  the current price.
- **`status` lifecycle:** `PENDING → FULFILLED` normally; `→ VOIDED` if cancelled before fulfillment;
  `→ REFUNDED` if reversed after. Each transition triggers a compensating ledger row.

---

## The whole journey in one breath

> Acme (`employers`) onboards Priya (`users`). Anita creates the October Steps challenge (`challenges`);
> Priya joins it (`challenge_members`). She walks 8,000 steps (`activities`), earning 50 points —
> recorded forever in the ledger (`points_ledger`) and reflected in her live balance (`points_wallet`).
> Over the month she saves 5,000 points and redeems the Amazon voucher (`rewards`) — one clean,
> idempotent, non-oversold transaction (`redemptions`) that decrements her wallet and the stock and
> writes one more ledger row. When a voucher turns out fraudulent, you void it — not by deleting
> anything, but by appending a compensating refund row.

Every table earns its place: **who** (employers, users), **what campaigns** (challenges,
challenge_members), **what they did** (activities), **what they're worth** (wallet + ledger), and
**what they buy** (rewards, redemptions).
