# JPA entity mapping basics

**One concept:** how to turn a database table into an `@Entity` class — what each annotation declares and the non-obvious gotchas.

**Through-line:** an entity is a *Java-shaped mirror of one table*. Annotations are how I tell Hibernate exactly how the mirror lines up with the columns.

---

## 1. The core annotations

```java
@Entity
@Table(name = "points_wallet")
public class PointsWallet {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    ...
}
```

- **`@Entity`** — this class *is* a row in a table. It makes Hibernate manage it.
- **`@Table(name = "...")`** — names the table explicitly. I do this because the DB is snake_case (`points_wallet`) while Java is CamelCase (`PointsWallet`); without it Hibernate would guess a name and often guess wrong.
- **`@Id`** — marks the primary key field.
- **`@GeneratedValue(strategy = IDENTITY)`** — the **database** owns the number (Postgres `BIGINT GENERATED ... AS IDENTITY` / auto-increment). Hibernate inserts the row, then reads the generated id back. `IDENTITY` = "let the DB assign it," which matches our schema.
- **`@Column(name=..., nullable=..., unique=...)`** — maps a field to a column. I must spell `name` whenever the field name ≠ the column name: field `pointsCost` → column `points_cost`. `nullable`/`unique` mirror the DB constraints so the two stay in sync.

---

## 2. Relationships — the heart of it

**`@ManyToOne` — the FK-owning side.** The FK lives on the "many" side. Example: many `Activity` rows point to one `User`.

```java
@ManyToOne(fetch = FetchType.LAZY)
@JoinColumn(name = "user_id", nullable = false)
private User user;
```

- `@JoinColumn(name = "user_id")` — *this* is the FK column in the `activities` table.
- `fetch = LAZY` — do **not** drag the parent `User` row in every time I load an `Activity`. Hibernate hands back a lightweight proxy and only hits the DB if I actually touch `activity.getUser()`. (Default for `@ManyToOne` is EAGER — I override it to LAZY on purpose.)

**`@OneToOne` — `PointsWallet.user`.** One wallet ↔ one user.

```java
@OneToOne(fetch = FetchType.LAZY)
@JoinColumn(name = "user_id", nullable = false, unique = true)
private User user;
```

- The `unique = true` on the join column is what makes it 1:1 rather than many:1.
- `LAZY` *works here* because this side holds the FK (`points_wallet.user_id`), so Hibernate knows a row exists without loading it. (On the *inverse* side of a OneToOne, LAZY often can't be honored — but that's not our case.)

**Association field vs scalar FK — the choice I made.** I model the FK as an *association* (`private Employer employer`), not a scalar (`private Long employerId`). Association gives me object navigation (`reward.getEmployer().getName()`) and lets Hibernate manage the relationship. The consequence shows up in queries: filtering by the FK needs the underscore traversal `findByEmployer_IdAndStatus`. See [[04-spring-how-repositories-become-sql]].

---

## 3. Enums — always STRING

```java
@Enumerated(EnumType.STRING)
@Column(nullable = false)
private RewardStatus status;
```

- `EnumType.STRING` stores the **name** (`"ACTIVE"`), matching our `VARCHAR + CHECK` columns.
- **Never `ORDINAL`.** Ordinal stores the enum's position (0, 1, 2…). The day someone reorders the enum or inserts a new constant in the middle, every existing row silently means something different — a data-corruption landmine. STRING is immune: the name is stable.
- Enum constant spelling must match the column value exactly (`ACTIVE`, not `Active`), because the CHECK constraint compares literally.

---

## 4. DB-owned values — the subtle one

For `created_at TIMESTAMPTZ DEFAULT now()`, the **database** writes the value, not the app:

```java
@Column(name = "created_at", nullable = false, updatable = false, insertable = false)
@Generated(event = EventType.INSERT)
private Instant createdAt;
```

- `insertable = false` — Hibernate leaves this column out of the INSERT, so the DB's `DEFAULT now()` fires.
- `updatable = false` — never let an UPDATE touch it.
- `@Generated(event = INSERT)` — after inserting, Hibernate does a SELECT to read the DB-assigned value back into the object.
- Mental model: **the database writes it, Hibernate reads it back, the app never sets it.**

**The gotcha I hit:** a DB `DEFAULT 0` on `balance` / `version` **only fires for raw SQL inserts, not for JPA `save()`**. Hibernate writes *explicit* values for every mapped, insertable field — including `null` if I never set it — so the DEFAULT never gets a chance. Therefore the app must set `wallet.setBalance(0L)` itself on creation. (The `created_at` trick works precisely *because* `insertable=false` tells Hibernate to skip the column — that's the difference.)

---

## 5. `@Version`

```java
@Version
@Column(nullable = false)
private Long version;
```

Marks the column Hibernate uses for **optimistic locking** — on UPDATE it appends `AND version = ?` and bumps the number; 0 rows matched → conflict. I just add the annotation; Hibernate does the rest. (Full mechanics + conflict policy → concurrency note, TODO.)

---

## 6. Lombok on entities

```java
@Getter
@Setter
```

- Field-level `@Getter`/`@Setter` generate accessors so I don't hand-write them.
- **Caution: avoid `@Data` / `@ToString` / `@EqualsAndHashCode` on entities.** `@ToString` walks every field — including LAZY associations — so a stray `log.info(wallet)` can fire surprise queries or throw `LazyInitializationException` outside a transaction. Keep entities to plain getters/setters.

---

## The line to remember

> An `@Entity` is a Java mirror of one table. `@Column`/`@JoinColumn` line fields up with columns; `@ManyToOne`/`@OneToOne` map the FKs as navigable objects; `@Enumerated(STRING)` keeps enums stable; and DB-owned columns use `insertable=false` + `@Generated` so the database — not the app — fills them in.
