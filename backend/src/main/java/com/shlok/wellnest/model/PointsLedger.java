package com.shlok.wellnest.model;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.Generated;
import org.hibernate.generator.EventType;

import java.time.Instant;

@Entity
@Getter
@Setter
@Table(name = "points_ledger")
public class PointsLedger {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;
    @Column(nullable = false)
    private Long delta;
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private LedgerReason reason;
    @Enumerated(EnumType.STRING)
    @Column(name = "ref_type", nullable = false)
    private LedgerRefType refType;
    @Column(name = "ref_id", nullable = false)
    private Long refId;
    @Column(name = "created_at", nullable = false, updatable = false, insertable = false)
    @Generated(event = EventType.INSERT)
    private Instant createdAt;
}
