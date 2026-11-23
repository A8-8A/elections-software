package com.elections.promoter.finance;

import com.elections.promoter.account.AdminRepository;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.equipment.AllocationRepository;
import com.elections.promoter.equipment.Equipment;
import com.elections.promoter.equipment.EquipmentAllocation;
import com.elections.promoter.equipment.EquipmentRepository;
import com.elections.promoter.finance.FinanceDtos.CurrencyTotals;
import com.elections.promoter.finance.FinanceDtos.ExpenseRequest;
import com.elections.promoter.finance.FinanceDtos.ExpenseView;
import com.elections.promoter.finance.FinanceDtos.FinanceSummary;
import com.elections.promoter.finance.FinanceDtos.SponsorRequest;
import com.elections.promoter.finance.FinanceDtos.SponsorView;
import com.elections.promoter.finance.FinanceDtos.SponsorshipRequest;
import com.elections.promoter.finance.FinanceDtos.SponsorshipView;
import com.elections.promoter.security.AuthPrincipal;
import jakarta.validation.Valid;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/** Sponsors, the money they give (sponsorships) and the money spent (expenses). Admins only. */
@RestController
@RequestMapping("/api/admin")
public class FinanceController {

    private final SponsorRepository sponsors;
    private final SponsorshipRepository sponsorships;
    private final ExpenseRepository expenses;
    private final EquipmentRepository equipment;
    private final AllocationRepository allocations;
    private final AdminRepository admins;
    private final PhoneNormalizer phones;

    public FinanceController(SponsorRepository sponsors, SponsorshipRepository sponsorships, ExpenseRepository expenses,
                             EquipmentRepository equipment, AllocationRepository allocations, AdminRepository admins,
                             PhoneNormalizer phones) {
        this.sponsors = sponsors;
        this.sponsorships = sponsorships;
        this.expenses = expenses;
        this.equipment = equipment;
        this.allocations = allocations;
        this.admins = admins;
        this.phones = phones;
    }

    // ---------------------------------------------------------------- sponsors

    @GetMapping("/sponsors")
    @Transactional(readOnly = true)
    public List<SponsorView> listSponsors() {
        Map<Long, Map<Currency, BigDecimal>> given = new HashMap<>();
        Map<Long, Integer> counts = new HashMap<>();
        for (Sponsorship s : sponsorships.findAllDetailed()) {
            given.computeIfAbsent(s.getSponsor().getId(), k -> zeroTotals()).merge(s.getCurrency(), s.getAmount(), BigDecimal::add);
            counts.merge(s.getSponsor().getId(), 1, Integer::sum);
        }
        Map<Long, Integer> lent = new HashMap<>();
        for (Equipment e : equipment.findAllDetailed()) {
            if (e.getLentBy() != null) lent.merge(e.getLentBy().getId(), 1, Integer::sum);
        }
        return sponsors.findAllByOrderByLastNameAscFirstNameAsc().stream()
                .map(s -> view(s, given.getOrDefault(s.getId(), zeroTotals()), counts.getOrDefault(s.getId(), 0),
                        lent.getOrDefault(s.getId(), 0)))
                .toList();
    }

    @PostMapping("/sponsors")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public SponsorView createSponsor(@Valid @RequestBody SponsorRequest req) {
        Sponsor s = new Sponsor();
        applySponsor(s, req);
        return view(s, zeroTotals(), 0, 0);
    }

    @PutMapping("/sponsors/{id}")
    @Transactional
    public SponsorView updateSponsor(@PathVariable Long id, @Valid @RequestBody SponsorRequest req) {
        Sponsor s = sponsors.findById(id).orElseThrow(() -> ApiException.notFound("Sponsor not found"));
        applySponsor(s, req);
        return view(s, zeroTotals(), 0, 0);
    }

    /** A sponsor with recorded money or lent equipment is kept, so the books stay complete. */
    @DeleteMapping("/sponsors/{id}")
    @Transactional
    public ResponseEntity<Void> deleteSponsor(@PathVariable Long id) {
        Sponsor s = sponsors.findById(id).orElseThrow(() -> ApiException.notFound("Sponsor not found"));
        if (sponsorships.existsBySponsorId(id) || equipment.existsByLentById(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "IN_USE",
                    "This sponsor has recorded sponsorships or lent equipment, so they can't be deleted.");
        }
        sponsors.delete(s);
        return ResponseEntity.noContent().build();
    }

    private void applySponsor(Sponsor s, SponsorRequest req) {
        String phone = blankToNull(req.phone());
        String email = blankToNull(req.email());
        if (phone == null && email == null) {
            throw ApiException.badRequest("Add a phone number or an email so the sponsor can be reached");
        }
        String phoneNormalized = null;
        if (phone != null) {
            if (!phones.isValid(phone)) throw ApiException.badRequest("Enter a valid phone number");
            phone = PhoneNormalizer.toAsciiDigits(phone);
            phoneNormalized = phones.normalize(phone);
            sponsors.findByPhoneNormalized(phoneNormalized).filter(o -> !o.getId().equals(s.getId()))
                    .ifPresent(o -> { throw sponsorExists(o); });
        }
        if (email != null) {
            email = email.toLowerCase(Locale.ROOT);
            sponsors.findByEmailIgnoreCase(email).filter(o -> !o.getId().equals(s.getId()))
                    .ifPresent(o -> { throw sponsorExists(o); });
        }
        s.update(req.firstName().trim(), req.lastName().trim(), phone, phoneNormalized, email);
        try {
            sponsors.saveAndFlush(s);
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.CONFLICT, "SPONSOR_EXISTS", "A sponsor with this phone or email already exists.");
        }
    }

    private static ApiException sponsorExists(Sponsor other) {
        return new ApiException(HttpStatus.CONFLICT, "SPONSOR_EXISTS",
                "This phone or email already belongs to sponsor " + other.getFullName() + ".");
    }

    private static SponsorView view(Sponsor s, Map<Currency, BigDecimal> given, int count, int lent) {
        return new SponsorView(s.getId(), s.getFirstName(), s.getLastName(), s.getPhone(), s.getEmail(),
                s.getCreatedAt(), given, count, lent);
    }

    // ---------------------------------------------------------------- sponsorships

    @GetMapping("/sponsorships")
    @Transactional(readOnly = true)
    public List<SponsorshipView> listSponsorships() {
        return sponsorships.findAllDetailed().stream().map(SponsorshipView::of).toList();
    }

    @PostMapping("/sponsorships")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public SponsorshipView createSponsorship(@AuthenticationPrincipal AuthPrincipal me,
                                             @Valid @RequestBody SponsorshipRequest req) {
        Sponsor sponsor = sponsors.findById(req.sponsorId()).orElseThrow(() -> ApiException.badRequest("Sponsor not found"));
        Equipment item = req.equipmentId() == null ? null
                : equipment.findById(req.equipmentId()).orElseThrow(() -> ApiException.badRequest("Equipment not found"));
        Sponsorship s = new Sponsorship(sponsor, admins.getReferenceById(me.id()), item, req.amount(), req.currency(),
                pastDate(req.receivedOn(), "received"), truncate(blankToNull(req.note()), 500));
        sponsorships.saveAndFlush(s);
        return SponsorshipView.of(sponsorships.findAllDetailed().stream()
                .filter(x -> x.getId().equals(s.getId())).findFirst().orElseThrow());
    }

    @DeleteMapping("/sponsorships/{id}")
    @Transactional
    public ResponseEntity<Void> deleteSponsorship(@PathVariable Long id) {
        if (!sponsorships.existsById(id)) throw ApiException.notFound("Sponsorship not found");
        sponsorships.deleteById(id);
        return ResponseEntity.noContent().build();
    }

    // ---------------------------------------------------------------- expenses

    @GetMapping("/expenses")
    @Transactional(readOnly = true)
    public List<ExpenseView> listExpenses() {
        return expenses.findAllDetailed().stream().map(ExpenseView::of).toList();
    }

    @PostMapping("/expenses")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public ExpenseView createExpense(@AuthenticationPrincipal AuthPrincipal me, @Valid @RequestBody ExpenseRequest req) {
        Equipment item = req.equipmentId() == null ? null
                : equipment.findById(req.equipmentId()).orElseThrow(() -> ApiException.badRequest("Equipment not found"));
        Expense e = new Expense(admins.getReferenceById(me.id()), item, req.description().trim(), req.amount(),
                req.currency(), pastDate(req.spentOn(), "spent"), req.category());
        expenses.saveAndFlush(e);
        return ExpenseView.of(expenses.findAllDetailed().stream()
                .filter(x -> x.getId().equals(e.getId())).findFirst().orElseThrow());
    }

    @DeleteMapping("/expenses/{id}")
    @Transactional
    public ResponseEntity<Void> deleteExpense(@PathVariable Long id) {
        if (!expenses.existsById(id)) throw ApiException.notFound("Expense not found");
        expenses.deleteById(id);
        return ResponseEntity.noContent().build();
    }

    // ---------------------------------------------------------------- summary

    /** Totals per currency. USD and LBP are never added together or converted. */
    @GetMapping("/finance/summary")
    @Transactional(readOnly = true)
    public FinanceSummary summary() {
        Map<Currency, BigDecimal[]> t = new EnumMap<>(Currency.class);
        for (Currency c : Currency.values()) {
            t.put(c, new BigDecimal[]{BigDecimal.ZERO, BigDecimal.ZERO, BigDecimal.ZERO, BigDecimal.ZERO});
        }
        for (Sponsorship s : sponsorships.findAll()) {
            BigDecimal[] a = t.get(s.getCurrency());
            a[0] = a[0].add(s.getAmount());
            if (s.getEquipment() != null) a[1] = a[1].add(s.getAmount());
        }
        for (Expense e : expenses.findAll()) {
            BigDecimal[] a = t.get(e.getCurrency());
            a[2] = a[2].add(e.getAmount());
            if (e.getEquipment() != null || e.getCategory() == ExpenseCategory.EQUIPMENT) a[3] = a[3].add(e.getAmount());
        }
        List<CurrencyTotals> totals = new ArrayList<>();
        t.forEach((c, a) -> totals.add(new CurrencyTotals(c, a[0], a[1], a[2], a[3], a[0].subtract(a[2]))));
        Instant now = Instant.now();
        List<EquipmentAllocation> open = allocations.findAll().stream()
                .filter(a -> a.getReturnedAt() == null && !a.getCheckoutAt().isAfter(now)).toList();
        return new FinanceSummary(totals, sponsors.count(), equipment.count(), open.size(),
                open.stream().filter(a -> a.isOverdue(now)).count());
    }

    // ---------------------------------------------------------------- helpers

    public static Map<Currency, BigDecimal> zeroTotals() {
        Map<Currency, BigDecimal> m = new EnumMap<>(Currency.class);
        for (Currency c : Currency.values()) m.put(c, BigDecimal.ZERO);
        return m;
    }

    private static LocalDate pastDate(LocalDate date, String verb) {
        LocalDate d = date == null ? LocalDate.now() : date;
        if (d.isAfter(LocalDate.now().plusDays(1))) {
            throw ApiException.badRequest("The date money was " + verb + " can't be in the future");
        }
        return d;
    }

    private static String blankToNull(String s) {
        if (s == null) return null;
        String t = s.trim();
        return t.isEmpty() ? null : t;
    }

    private static String truncate(String s, int max) {
        return s == null || s.length() <= max ? s : s.substring(0, max);
    }
}
