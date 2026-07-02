# Data modeling: how to derive tables for an app

**The question:** how do engineers/architects figure out the *exact* tables an app needs?
**The answer:** you don't invent tables — you read what the app does, pull out the important
"things," see how they connect, and the tables fall out. A few of them you discover only because
of *how* the things connect or how fast you need to read them.

---

## The simple version (everyday example: an online bookshop)

Story: *"A **customer** browses **books**, places an **order**, and writes a **review**."*

### Round 1 — circle the nouns → first tables
Circle the nouns: **Customer, Book, Order, Review.** Each becomes a table. Four tables, just from
reading the sentence.

> Some *actions* also become tables. "Places an order" — an order is something you keep forever
> (receipts, refunds), so it's a table, not just a button click.
> **Test:** *"Would I ever need to know when this happened, or undo it?"* If yes → it's a table.

### Round 2 — for each pair, ask "one or many?"
- One customer → **many** orders = *one-to-many*
- One order → **many** books, and one book → **many** orders = *many-to-many*
- One customer → **one** cart = *one-to-one*

Three rules turn those into tables:

| Relationship | What to do | Bookshop example |
|---|---|---|
| **one-to-many** | put the owner's id on the **many** side | `orders.customer_id` |
| **many-to-many** | create a **NEW in-between table** | `order_items(order_id, book_id, qty)` |
| **one-to-one** | id with a **"no duplicates" (UNIQUE)** rule | `cart.customer_id UNIQUE` |

> **Biggest aha:** `order_items` was **never a noun** in the story. The many-to-many relationship
> *forced* it into existence. Forgetting this table is the #1 beginner mistake.

### Round 3 — don't store the same fact twice (normalization)
Bad — customer name + book title copied onto every order row:
```
orders  id | customer_name | customer_email | book_title | book_price
```
Change one email → fix 100 rows. Instead, store each fact **once** and point to it with an id:
```
customers   id | name | email
books       id | title | price
orders      id | customer_id          ← points to the customer
order_items order_id | book_id | qty  ← points to the book
```
You don't need the textbook name ("normalization"). Just the instinct:
**if I'm copying the same words into many rows, split that out into its own table.**

### The one twist — sometimes you copy on purpose
Want to show a customer's **loyalty points balance** fast on every page. Summing their whole history
each time is slow. So keep **two** things:
- a **history** table — every points change, one row each (`+10`, `-50`) — the *real truth*.
- a **balance** column — a quick running total you keep updated.

This stores the same info twice **on purpose**, because reading is faster. The skill is knowing
*when* it's worth it, and making sure the two never disagree.
> This is exactly wellnest's points system: `points_ledger` (history/truth) + `points_wallet.balance`
> (fast total). Same idea as the bookshop's loyalty points.

### Round 4 — make your common questions easy
List the questions the app asks the DB a lot, and make each cheap:
- "Log in by email" → search by email often → mark `email` as a fast lookup (an **index**).
- "Show this customer's orders" → search orders by `customer_id` often → index that too.

**Your tables should fit the questions you ask most.**

### One-breath summary
```
1. Circle the nouns                 → first tables
2. Important actions                → also tables (orders, reviews)
3. "one or many?" for each pair     → connect with ids
      one-to-many   → id on the many side
      many-to-many  → NEW in-between table   (order_items!)
      one-to-one    → id + "no duplicates"
4. Don't repeat the same fact       → split it out (normalize)
      ...unless copying makes reads fast, on purpose (balance)
5. Check common questions are easy  → add indexes
```

> **The one sentence:** the obvious tables come from the **nouns**; the clever tables come from the
> **connections** (many-to-many), from **speed needs** (a saved balance), and from the **questions
> you ask a lot**.

---

## The deeper version (the framework architects name)

Real process = **three levels of data modeling**, looped (not done once top-to-bottom).

| Level | Question | Output | DB-specific? |
|---|---|---|---|
| **Conceptual** | *What things exist and how do they relate?* | Entities + relationships (ER sketch). No columns. | No — pure business |
| **Logical** | *Attributes, keys, exact cardinalities, normalized?* | Tables, columns, PK/FK, normal form. | No — any RDBMS |
| **Physical** | *How does this run well on Postgres?* | Types, indexes, constraints, `version` cols, denormalization. | Yes — Postgres |

You loop because what you learn at the **physical** level (a slow query, a race condition) sends you
back up to change the **logical** model.

### Techniques per level
- **Conceptual:** noun extraction; verbs-that-persist become entities; cardinality (1:1 / 1:N / M:N).
- **Logical:** FK on the many side; junction table for M:N; 1:1 = FK + UNIQUE; normalize to ~3NF
  ("every column depends on the key, the whole key, and nothing but the key").
- **Physical:** real types (`BIGINT` vs `UUID`), `TIMESTAMPTZ`, `VARCHAR+CHECK` enums, `version`
  columns for locking, `idempotency_key UNIQUE`, indexes, **deliberate denormalization**.

> **Senior skill:** knowing *when* to break normalization on purpose (the cached balance). Doing it
> by accident is the junior bug.

---

## How wellnest's 11 tables were actually derived
```
problem statement
  → nouns:  Employer, User, Challenge, Activity, Reward, Points, BenefitsDoc
  → verbs that persist:  join, redeem, earn/spend
  → relationships + cardinality
       Employer 1─N User/Challenge/Doc   → FK employer_id
       User M─N Challenge                 → challenge_members (junction)   ← M:N forced it
       User/Reward 1─N Redemption         → redemptions (verb → table)
  → normalize, then split "Points" by need
       balance + history                  → points_wallet (cache) + points_ledger (truth)  ← NFR forced it
  → access patterns
       vector search needs small passages → kb_documents + kb_chunks       ← query forced it
       login by email / list by employer  → indexes
  → physical (Postgres)
       BIGINT identity, TIMESTAMPTZ, CHECK enums, version cols, idempotency_key
= 11 tables
```
**The tell of real modeling:** three tables were **not** nouns in the problem statement —
`challenge_members` (forced by a M:N relationship), the `wallet`/`ledger` split (forced by an
audit + concurrency need), and `kb_chunks` (forced by the vector-search access pattern).

---

## Smells that mean "go back up a level"
- A column holding a **comma-separated list** → you missed an M:N (need a junction table).
- The **same fact typed in two places** → missed a normalization (extract + FK).
- A common question needs **4+ joins** → consider a deliberate denormalization (like the wallet).
- A `status` you keep adding values to, with logic branching on it → maybe it's its own entity.
- You can't answer **"who changed this and when"** → you need an event/audit table.

---

### Related
- `docs/design.md` §4 — wellnest's data model.
- `docs/decision-log.md` — the physical-level choices (BIGINT identity, global-unique email,
  TIMESTAMPTZ, VARCHAR+CHECK enums) and *why*.
