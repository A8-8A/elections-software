package com.elections.promoter.finance;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

public final class FinanceDtos {

    private FinanceDtos() {}

    public record SponsorRequest(
            @NotBlank(message = "First name is required") @Size(max = 80, message = "First name is too long") String firstName,
            @NotBlank(message = "Last name is required") @Size(max = 80, message = "Last name is too long") String lastName,
            @Size(max = 32, message = "Phone number is too long") String phone,
            @Email(message = "Enter a valid email address") @Size(max = 255, message = "Email is too long") String email
    ) {}

    /** Totals per currency, e.g. {"USD": 150.00, "LBP": 0}. Both currencies are always present. */
    public record SponsorView(Long id, String firstName, String lastName, String phone, String email, Instant createdAt,
                              Map<Currency, BigDecimal> given, int sponsorships, int itemsLent) {}

    public record SponsorshipRequest(
            @NotNull(message = "Choose a sponsor") Long sponsorId,
            @NotNull(message = "Amount is required")
            @DecimalMin(value = "0.01", message = "Amount must be greater than zero")
            @DecimalMax(value = "999999999999.99", message = "Amount is too large")
            @Digits(integer = 12, fraction = 2, message = "Use at most 2 decimals") BigDecimal amount,
            @NotNull(message = "Choose USD or LBP") Currency currency,
            LocalDate receivedOn,
            Long equipmentId,
            @Size(max = 500, message = "Note is too long (max 500 characters)") String note
    ) {}

    public record SponsorshipView(Long id, Long sponsorId, String sponsorName, BigDecimal amount, Currency currency,
                                  LocalDate receivedOn, Long equipmentId, String equipmentName, String note,
                                  String recordedBy) {
        public static SponsorshipView of(Sponsorship s) {
            return new SponsorshipView(s.getId(), s.getSponsor().getId(), s.getSponsor().getFullName(), s.getAmount(),
                    s.getCurrency(), s.getReceivedOn(),
                    s.getEquipment() == null ? null : s.getEquipment().getId(),
                    s.getEquipment() == null ? null : s.getEquipment().getName(),
                    s.getNote(), s.getRecordedBy().getDisplayName());
        }
    }

    public record ExpenseRequest(
            @NotBlank(message = "Description is required") @Size(max = 300, message = "Description is too long") String description,
            @NotNull(message = "Amount is required")
            @DecimalMin(value = "0.01", message = "Amount must be greater than zero")
            @DecimalMax(value = "999999999999.99", message = "Amount is too large")
            @Digits(integer = 12, fraction = 2, message = "Use at most 2 decimals") BigDecimal amount,
            @NotNull(message = "Choose USD or LBP") Currency currency,
            @NotNull(message = "Choose a category") ExpenseCategory category,
            LocalDate spentOn,
            Long equipmentId
    ) {}

    public record ExpenseView(Long id, String description, BigDecimal amount, Currency currency, ExpenseCategory category,
                              LocalDate spentOn, Long equipmentId, String equipmentName, String recordedBy) {
        public static ExpenseView of(Expense e) {
            return new ExpenseView(e.getId(), e.getDescription(), e.getAmount(), e.getCurrency(), e.getCategory(),
                    e.getSpentOn(), e.getEquipment() == null ? null : e.getEquipment().getId(),
                    e.getEquipment() == null ? null : e.getEquipment().getName(), e.getRecordedBy().getDisplayName());
        }
    }

    /** Money in and out for one currency. Earmarked = received for a specific item. */
    public record CurrencyTotals(Currency currency, BigDecimal received, BigDecimal earmarked, BigDecimal spent,
                                 BigDecimal spentOnEquipment, BigDecimal balance) {}

    public record FinanceSummary(List<CurrencyTotals> currencies, long sponsors, long equipment, long checkedOut,
                                 long overdue) {}
}
