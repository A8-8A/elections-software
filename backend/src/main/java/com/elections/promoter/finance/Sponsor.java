package com.elections.promoter.finance;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

/** SPONSOR: an individual (never a company) who finances the campaign's equipment. */
@Entity
@Table(name = "sponsors")
public class Sponsor {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "sponsor_id")
    private Long id;

    @Column(nullable = false)
    private String firstName;

    @Column(nullable = false)
    private String lastName;

    private String phone;
    private String phoneNormalized;
    private String email;

    @Column(nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    public String getFullName() {
        return firstName + " " + lastName;
    }

    public void update(String firstName, String lastName, String phone, String phoneNormalized, String email) {
        this.firstName = firstName;
        this.lastName = lastName;
        this.phone = phone;
        this.phoneNormalized = phoneNormalized;
        this.email = email;
    }

    public Long getId() { return id; }
    public String getFirstName() { return firstName; }
    public String getLastName() { return lastName; }
    public String getPhone() { return phone; }
    public String getPhoneNormalized() { return phoneNormalized; }
    public String getEmail() { return email; }
    public Instant getCreatedAt() { return createdAt; }
}
