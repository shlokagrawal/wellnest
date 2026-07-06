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
@Table(name = "rewards")
public class Reward {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "employer_id", nullable = false)
    private Employer employer;
    @Column(nullable = false)
    private String name;
    @Column(name = "points_cost", nullable = false)
    private Long pointsCost;
    @Column(name = "stock_quantity", nullable = false)
    private Integer stockQuantity;
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private RewardStatus status;
    @Version
    @Column(nullable = false)
    private Long version;
    @Column(name = "created_at", nullable = false, updatable = false, insertable = false)
    @Generated(event = EventType.INSERT)
    private Instant createdAt;
}
