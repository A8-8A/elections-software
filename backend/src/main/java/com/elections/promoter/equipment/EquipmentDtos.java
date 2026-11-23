package com.elections.promoter.equipment;

import com.elections.promoter.finance.Currency;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.Map;

public final class EquipmentDtos {

    private EquipmentDtos() {}

    public record EquipmentRequest(
            @NotBlank(message = "Name is required") @Size(max = 120, message = "Name is too long") String name,
            @NotBlank(message = "Category is required") @Size(max = 60, message = "Category is too long") String category,
            Condition condition,
            @NotNull(message = "Choose owned, borrowed or rented") OwnershipType ownershipType,
            Long lentBySponsorId
    ) {}

    /** Status: AVAILABLE, CHECKED_OUT (now) or OVERDUE. {@code current} is the booking in progress, if any. */
    public record EquipmentView(Long id, String name, String category, Condition condition, OwnershipType ownershipType,
                                Long lentBySponsorId, String lentByName, String status, AllocationView current,
                                AllocationView next, int bookings, Map<Currency, BigDecimal> funded,
                                Map<Currency, BigDecimal> spent) {}

    public record AllocationRequest(
            @NotNull(message = "Choose the equipment") Long equipmentId,
            @NotNull(message = "Choose the responsible promoter") Long promoterId,
            Instant checkoutAt,
            @NotNull(message = "Set the expected return") Instant expectedReturnAt
    ) {}

    public record AllocationView(Long id, Long equipmentId, String equipmentName, Long promoterId, String promoterName,
                                 String promoterPhone, Instant checkoutAt, Instant expectedReturnAt, Instant returnedAt,
                                 boolean overdue) {
        public static AllocationView of(EquipmentAllocation a, Instant now) {
            return new AllocationView(a.getId(), a.getEquipment().getId(), a.getEquipment().getName(),
                    a.getPromoter().getId(), a.getPromoter().getFullName(), a.getPromoter().getPhone(),
                    a.getCheckoutAt(), a.getExpectedReturnAt(), a.getReturnedAt(), a.isOverdue(now));
        }
    }
}
