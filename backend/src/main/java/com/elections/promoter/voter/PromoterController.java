package com.elections.promoter.voter;

import com.elections.promoter.account.AccountRepository;
import com.elections.promoter.account.PromoterRepository;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.common.RateLimiter;
import com.elections.promoter.equipment.AllocationRepository;
import com.elections.promoter.security.AuthPrincipal;
import com.elections.promoter.voter.VoterDtos.CreateVoterRequest;
import com.elections.promoter.voter.VoterDtos.CreateVoterResponse;
import com.elections.promoter.voter.VoterDtos.FollowUpRequest;
import com.elections.promoter.voter.VoterDtos.FollowUpView;
import com.elections.promoter.voter.VoterDtos.OwnEquipment;
import com.elections.promoter.voter.VoterDtos.OwnVoter;
import com.elections.promoter.voter.VoterDtos.PromoterSummary;
import jakarta.validation.Valid;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;

/**
 * Promoter-facing endpoints. A phone number that was already recorded (by anyone) is refused.
 * Promoters only ever see their own voters, follow-ups and equipment.
 */
@RestController
@RequestMapping("/api/promoter")
public class PromoterController {

    private final VoterRepository voters;
    private final FollowUpRepository followUps;
    private final FollowUpService followUpService;
    private final PromoterRepository promoters;
    private final AccountRepository accounts;
    private final AllocationRepository allocations;
    private final PhoneNormalizer phones;
    private final RateLimiter rateLimiter;

    public PromoterController(VoterRepository voters, FollowUpRepository followUps, FollowUpService followUpService,
                              PromoterRepository promoters, AccountRepository accounts,
                              AllocationRepository allocations, PhoneNormalizer phones, RateLimiter rateLimiter) {
        this.voters = voters;
        this.followUps = followUps;
        this.followUpService = followUpService;
        this.promoters = promoters;
        this.accounts = accounts;
        this.allocations = allocations;
        this.phones = phones;
        this.rateLimiter = rateLimiter;
    }

    @GetMapping("/summary")
    @Transactional(readOnly = true)
    public PromoterSummary summary(@AuthenticationPrincipal AuthPrincipal me) {
        List<Voter> recent = voters.findTop20ByPromoterIdOrderByCreatedAtDesc(me.id());
        Map<Long, FollowUpSummary> summaries = FollowUpSummary.byVoter(
                recent.isEmpty() ? List.of() : followUps.findRowsForVoters(recent.stream().map(Voter::getId).toList()));
        Instant now = Instant.now();
        List<OwnEquipment> equipment = allocations.findOpenForPromoter(me.id()).stream()
                .map(a -> new OwnEquipment(a.getId(), a.getEquipment().getName(), a.getEquipment().getCategory(),
                        a.getCheckoutAt(), a.getExpectedReturnAt(), a.isOverdue(now)))
                .toList();
        return new PromoterSummary(me.displayName(), voters.countByPromoterId(me.id()),
                recent.stream().map(v -> OwnVoter.of(v, summaries.getOrDefault(v.getId(), FollowUpSummary.NONE))).toList(),
                equipment);
    }

    @PostMapping("/voters")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public CreateVoterResponse create(@AuthenticationPrincipal AuthPrincipal me,
                                      @Valid @RequestBody CreateVoterRequest req) {
        rateLimiter.check("submit:" + me.id(), 60, Duration.ofMinutes(5));
        if (!phones.isValid(req.phone())) {
            throw ApiException.badRequest("Enter a valid phone number");
        }
        String phoneNormalized = phones.normalize(req.phone());
        // Each person (phone number, in any format) can only be recorded once.
        if (voters.existsByPhoneNormalized(phoneNormalized)) {
            throw alreadyApproached();
        }
        Voter voter = new Voter();
        voter.setFullName(req.fullName().trim());
        voter.setPhone(PhoneNormalizer.toAsciiDigits(req.phone()));
        voter.setPhoneNormalized(phoneNormalized);
        voter.setYearOfStudy(req.yearOfStudy() == null ? YearOfStudy.UNKNOWN : req.yearOfStudy());
        voter.setMajor(req.major());
        voter.setPromoter(promoters.getReferenceById(me.id()));
        voter.setSource(VoterSource.FORM);
        try {
            voters.saveAndFlush(voter);
        } catch (DataIntegrityViolationException e) {
            // Two promoters added the same number at the same moment: the unique constraint rejects the second.
            throw alreadyApproached();
        }
        // The comment typed with the voter is kept as the first follow-up: met in person, said yes.
        String comment = FollowUpService.blankToNull(req.comment());
        if (comment != null) {
            followUps.save(new FollowUp(voter, accounts.getReferenceById(me.id()), ContactMethod.IN_PERSON,
                    Outcome.CONFIRMED, comment));
        }
        return new CreateVoterResponse(Encouragements.random(), voters.countByPromoterId(me.id()));
    }

    @GetMapping("/voters/{id}/follow-ups")
    public List<FollowUpView> followUps(@AuthenticationPrincipal AuthPrincipal me, @PathVariable Long id) {
        return followUpService.timeline(me, id);
    }

    @PostMapping("/voters/{id}/follow-ups")
    @ResponseStatus(HttpStatus.CREATED)
    public FollowUpView addFollowUp(@AuthenticationPrincipal AuthPrincipal me, @PathVariable Long id,
                                    @Valid @RequestBody FollowUpRequest req) {
        rateLimiter.check("follow-up:" + me.id(), 120, Duration.ofMinutes(5));
        return followUpService.add(me, id, req);
    }

    private static ApiException alreadyApproached() {
        return new ApiException(HttpStatus.CONFLICT, "ALREADY_APPROACHED",
                "This person was already approached. Each phone number can only be added once.");
    }
}
