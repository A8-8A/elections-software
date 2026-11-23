package com.elections.promoter.equipment;

import com.elections.promoter.account.Promoter;
import com.elections.promoter.account.PromoterRepository;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.equipment.EquipmentDtos.AllocationRequest;
import com.elections.promoter.equipment.EquipmentDtos.AllocationView;
import com.elections.promoter.equipment.EquipmentDtos.EquipmentRequest;
import com.elections.promoter.equipment.EquipmentDtos.EquipmentView;
import com.elections.promoter.finance.Currency;
import com.elections.promoter.finance.Expense;
import com.elections.promoter.finance.ExpenseRepository;
import com.elections.promoter.finance.FinanceController;
import com.elections.promoter.finance.Sponsor;
import com.elections.promoter.finance.SponsorRepository;
import com.elections.promoter.finance.Sponsorship;
import com.elections.promoter.finance.SponsorshipRepository;
import jakarta.validation.Valid;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** Equipment and who is responsible for it when. Admins only. */
@RestController
@RequestMapping("/api/admin")
public class EquipmentController {

    private final EquipmentRepository equipment;
    private final AllocationRepository allocations;
    private final SponsorRepository sponsors;
    private final SponsorshipRepository sponsorships;
    private final ExpenseRepository expenses;
    private final PromoterRepository promoters;

    public EquipmentController(EquipmentRepository equipment, AllocationRepository allocations,
                               SponsorRepository sponsors, SponsorshipRepository sponsorships,
                               ExpenseRepository expenses, PromoterRepository promoters) {
        this.equipment = equipment;
        this.allocations = allocations;
        this.sponsors = sponsors;
        this.sponsorships = sponsorships;
        this.expenses = expenses;
        this.promoters = promoters;
    }

    // ---------------------------------------------------------------- equipment

    @GetMapping("/equipment")
    @Transactional(readOnly = true)
    public List<EquipmentView> list() {
        Instant now = Instant.now();
        Map<Long, List<EquipmentAllocation>> byItem = new HashMap<>();
        for (EquipmentAllocation a : allocations.findAllDetailed()) {
            byItem.computeIfAbsent(a.getEquipment().getId(), k -> new java.util.ArrayList<>()).add(a);
        }
        Map<Long, Map<Currency, BigDecimal>> funded = new HashMap<>();
        for (Sponsorship s : sponsorships.findAllDetailed()) {
            if (s.getEquipment() != null) {
                funded.computeIfAbsent(s.getEquipment().getId(), k -> FinanceController.zeroTotals())
                        .merge(s.getCurrency(), s.getAmount(), BigDecimal::add);
            }
        }
        Map<Long, Map<Currency, BigDecimal>> spent = new HashMap<>();
        for (Expense e : expenses.findAllDetailed()) {
            if (e.getEquipment() != null) {
                spent.computeIfAbsent(e.getEquipment().getId(), k -> FinanceController.zeroTotals())
                        .merge(e.getCurrency(), e.getAmount(), BigDecimal::add);
            }
        }
        return equipment.findAllDetailed().stream().map(e -> {
            List<EquipmentAllocation> list = byItem.getOrDefault(e.getId(), List.of());
            EquipmentAllocation current = list.stream()
                    .filter(a -> a.getReturnedAt() == null && !a.getCheckoutAt().isAfter(now))
                    .findFirst().orElse(null);
            EquipmentAllocation next = list.stream()
                    .filter(a -> a.getReturnedAt() == null && a.getCheckoutAt().isAfter(now))
                    .min(Comparator.comparing(EquipmentAllocation::getCheckoutAt)).orElse(null);
            String status = current == null ? "AVAILABLE" : current.isOverdue(now) ? "OVERDUE" : "CHECKED_OUT";
            return new EquipmentView(e.getId(), e.getName(), e.getCategory(), e.getCondition(), e.getOwnershipType(),
                    e.getLentBy() == null ? null : e.getLentBy().getId(),
                    e.getLentBy() == null ? null : e.getLentBy().getFullName(), status,
                    current == null ? null : AllocationView.of(current, now),
                    next == null ? null : AllocationView.of(next, now), list.size(),
                    funded.getOrDefault(e.getId(), FinanceController.zeroTotals()),
                    spent.getOrDefault(e.getId(), FinanceController.zeroTotals()));
        }).toList();
    }

    @PostMapping("/equipment")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Long> create(@Valid @RequestBody EquipmentRequest req) {
        Equipment e = new Equipment();
        apply(e, req);
        return Map.of("id", e.getId());
    }

    @PutMapping("/equipment/{id}")
    @Transactional
    public Map<String, Long> update(@PathVariable Long id, @Valid @RequestBody EquipmentRequest req) {
        Equipment e = equipment.findById(id).orElseThrow(() -> ApiException.notFound("Equipment not found"));
        apply(e, req);
        return Map.of("id", e.getId());
    }

    /** Items with a booking history are kept (mark them DAMAGED instead) so responsibility stays traceable. */
    @DeleteMapping("/equipment/{id}")
    @Transactional
    public ResponseEntity<Void> delete(@PathVariable Long id) {
        Equipment e = equipment.findById(id).orElseThrow(() -> ApiException.notFound("Equipment not found"));
        if (allocations.existsByEquipmentId(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "IN_USE",
                    "This item has been checked out before, so it can't be deleted. Change its condition instead.");
        }
        equipment.delete(e);
        return ResponseEntity.noContent().build();
    }

    private void apply(Equipment e, EquipmentRequest req) {
        Sponsor lender = null;
        if (req.lentBySponsorId() != null) {
            if (req.ownershipType() != OwnershipType.BORROWED) {
                throw ApiException.badRequest("Only borrowed equipment can be lent by a sponsor");
            }
            lender = sponsors.findById(req.lentBySponsorId())
                    .orElseThrow(() -> ApiException.badRequest("Sponsor not found"));
        }
        e.update(req.name().trim(), req.category().trim(), req.condition() == null ? Condition.GOOD : req.condition(),
                req.ownershipType(), lender);
        equipment.saveAndFlush(e);
    }

    // ---------------------------------------------------------------- allocations

    @GetMapping("/allocations")
    @Transactional(readOnly = true)
    public List<AllocationView> listAllocations(@RequestParam(required = false) Long equipmentId) {
        Instant now = Instant.now();
        return allocations.findAllDetailed().stream()
                .filter(a -> equipmentId == null || a.getEquipment().getId().equals(equipmentId))
                .map(a -> AllocationView.of(a, now)).toList();
    }

    /** Checks an item out to a promoter. Overlapping bookings of the same item are refused. */
    @PostMapping("/allocations")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public AllocationView allocate(@Valid @RequestBody AllocationRequest req) {
        Equipment item = equipment.findById(req.equipmentId())
                .orElseThrow(() -> ApiException.badRequest("Equipment not found"));
        Promoter promoter = promoters.findWithAccount(req.promoterId())
                .orElseThrow(() -> ApiException.badRequest("Promoter not found"));
        if (!promoter.isActive()) {
            throw ApiException.badRequest("This promoter's account is revoked; restore it first");
        }
        if (item.getCondition() == Condition.DAMAGED) {
            throw ApiException.badRequest("This item is marked as damaged");
        }
        Instant from = req.checkoutAt() == null ? Instant.now() : req.checkoutAt();
        if (!req.expectedReturnAt().isAfter(from)) {
            throw ApiException.badRequest("The expected return must be after the checkout");
        }
        if (Duration.between(from, req.expectedReturnAt()).toDays() > 366) {
            throw ApiException.badRequest("A booking can't be longer than a year");
        }
        if (allocations.overlaps(item.getId(), from, req.expectedReturnAt())) {
            throw overlap();
        }
        EquipmentAllocation a = new EquipmentAllocation(item, promoter, from, req.expectedReturnAt());
        try {
            allocations.saveAndFlush(a);
        } catch (DataIntegrityViolationException e) {
            // Another admin booked the same item for an overlapping period at the same moment.
            throw overlap();
        }
        return AllocationView.of(a, Instant.now());
    }

    @PostMapping("/allocations/{id}/return")
    @Transactional
    public AllocationView markReturned(@PathVariable Long id) {
        EquipmentAllocation a = allocations.findById(id).orElseThrow(() -> ApiException.notFound("Booking not found"));
        if (a.getReturnedAt() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "ALREADY_RETURNED", "This item was already returned");
        }
        Instant now = Instant.now();
        if (!now.isAfter(a.getCheckoutAt())) {
            throw ApiException.badRequest("This booking hasn't started yet; cancel it instead");
        }
        a.setReturnedAt(now);
        allocations.flush();
        return AllocationView.of(a, now);
    }

    /** Cancels a booking that hasn't started yet. Past bookings are history and stay. */
    @DeleteMapping("/allocations/{id}")
    @Transactional
    public ResponseEntity<Void> cancel(@PathVariable Long id) {
        EquipmentAllocation a = allocations.findById(id).orElseThrow(() -> ApiException.notFound("Booking not found"));
        if (!a.getCheckoutAt().isAfter(Instant.now())) {
            throw new ApiException(HttpStatus.CONFLICT, "STARTED",
                    "This booking has already started; mark the item as returned instead");
        }
        allocations.delete(a);
        return ResponseEntity.noContent().build();
    }

    private static ApiException overlap() {
        return new ApiException(HttpStatus.CONFLICT, "OVERLAP",
                "This item is already booked for part of that period. Pick other dates or another item.");
    }
}
