# Spring Data: how a repository method becomes SQL

**One concept:** who turns `userRepository.findByEmail(...)` into real SQL, and where JPA vs Hibernate vs Spring Data each sit.

---

## The three names, untangled

People say "JPA / Hibernate / Spring Data" as if they're one thing. They're three layers:

| Layer | What it actually is | In our code |
|---|---|---|
| **JPA** | A *specification* — interfaces & annotations. A rulebook. Ships **zero** working code. | `@Entity`, `@Id`, `@ManyToOne`, `EntityManager` (the interface) |
| **Hibernate** | An *implementation* of that spec — the engine that does the work. | Generates SQL, manages the cache, talks JDBC |
| **Spring Data JPA** | A *convenience layer on top* — turns my `interface` into a working object so I write no boilerplate. | `UserRepository`, `findByEmail` |

Analogy: **JPA is the USB standard, Hibernate is a USB port that actually works, Spring Data is the pre-made cable so I don't solder my own.** JPA alone does nothing — it's a document. Hibernate is what runs. I could swap Hibernate for EclipseLink and my `@Entity` classes wouldn't change — that's the point of coding against the spec.

---

## What happens at BOOT

I wrote an `interface`. Interfaces have no method bodies — so what's the real object at runtime?

When Spring starts:
1. **Scans** for interfaces extending `JpaRepository`. Finds all nine.
2. For each, **generates a proxy** — a real runtime object implementing my interface. This proxy is the bean injected wherever I `@Autowired UserRepository`.
3. **Parses every derived method name** against the entity metamodel. `findByEmployer_IdAndStatus` → tokens: `find` + `Employer_Id` (traverse `employer` association → its `id`) + `And` + `Status`. Each token is validated against a real field.
4. Stores a **pre-built query plan** per method.

> **Key consequence:** a typo in a derived-method name fails at **boot**, not at call time — the parse happens eagerly during bean creation. A green boot = all my query methods are provably valid.

I never wrote a class. Spring *manufactured* one.

---

## What happens at REQUEST time

Follow one call — `userRepository.findByEmail("priya@acme.com")` — down and back:

```
   Controller  →  userRepository.findByEmail(email)
        │  calls the method on the PROXY
        ▼
   Spring Data proxy   looks up the pre-built plan, binds the param, delegates to...
        ▼
   JPA EntityManager   the SPEC interface. "run this query." No logic of its own.
        ▼
   HIBERNATE (the engine)   • translates query → real PostgreSQL SQL
                            • checks its 1st-level cache
                            • sends SQL over JDBC
        ▼
   PostgreSQL   runs SQL, returns a flat ResultSet
        ▲
   Hibernate maps each row → a User OBJECT ("hydration":
   columns → fields; FKs become lazy proxies for @ManyToOne)
        ▲
   Optional<User> handed back to the controller
```

**The handoffs that matter:**
- **Spring Data** does *no SQL*. It routes "method name" → "JPA query" and delegates. A translator.
- **JPA (`EntityManager`)** is the *interface* Spring Data calls. Defines *what* can be asked, not *how*. Pure contract.
- **Hibernate** is the *only* layer that emits SQL, talks JDBC, and turns flat rows back into entity objects. Dialect, caching, lazy loading, the `@Version` optimistic-lock UPDATE — all live here.

---

## The line to remember

> I call a method → Spring Data's proxy translates the method **name** into a JPA query → JPA is just the interface → **Hibernate** turns it into real SQL, runs it over JDBC, and maps rows back into entities.

Spring Data saves me from writing the query. JPA is the shared vocabulary. Hibernate does every ounce of actual work.

---

## The derived-query subtlety: `Association_Id`

The subtlety worth typing by hand once: on the `Challenge` entity the field is `private Employer employer` (a `@ManyToOne` association), **not** a scalar `Long employerId`. So to filter by the employer's PK I traverse the association: `Employer` → `_Id`. The underscore tells Spring "descend into the `employer` association and match its `id`", producing `WHERE employer_id = ? AND status = ?`.

Without the underscore (`findByEmployerId`) Spring first tries to find a property literally named `employerId` on `Challenge`, fails to find one, and only then falls back to *guessing* the traversal — the explicit underscore removes the ambiguity.

**Habit: FK filters always use `Association_Id`.**

Scalar fields need no underscore — `findByEmail`, `findByIdempotencyKey` map straight to their column because the property name matches a real field directly.

---

## Threads to pull later
- **Persistence context / 1st-level cache** — why `findById(1L)` twice in one transaction hits the DB once; dirty-checking auto-saves changes without calling `save()`.
- **Derived methods vs `@Query`** — when method names get too long and I drop to writing JPQL/SQL by hand.
