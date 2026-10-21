package com.elections.promoter.voter;

import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.common.RateLimiter;
import com.elections.promoter.security.AuthPrincipal;
import com.elections.promoter.user.UserRepository;
import com.elections.promoter.voter.VoterDtos.CreateVoterRequest;
import com.elections.promoter.voter.VoterDtos.CreateVoterResponse;
import com.elections.promoter.voter.VoterDtos.OwnVoter;
import com.elections.promoter.voter.VoterDtos.PromoterSummary;
import jakarta.validation.Valid;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.Duration;

/**
 * Promoter-facing endpoints. A phone number that was already recorded (by anyone) is refused.
 */
@RestController
@RequestMapping("/api/promoter")
public class PromoterController {

    private final VoterRepository voters;
    private final UserRepository users;
    private final PhoneNormalizer phones;
    private final RateLimiter rateLimiter;

    public PromoterController(VoterRepository voters, UserRepository users, PhoneNormalizer phones,
                              RateLimiter rateLimiter) {
        this.voters = voters;
        this.users = users;
        this.phones = phones;
        this.rateLimiter = rateLimiter;
    }

    @GetMapping("/summary")
    @Transactional(readOnly = true)
    public PromoterSummary summary(@AuthenticationPrincipal AuthPrincipal me) {
        return new PromoterSummary(me.displayName(), voters.countByPromoterId(me.id()),
                voters.findTop20ByPromoterIdOrderByCreatedAtDesc(me.id()).stream().map(OwnVoter::of).toList());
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
        voter.setMajor(req.major() == null ? Major.UNKNOWN : req.major());
        String comment = req.comment() == null ? null : req.comment().trim();
        voter.setComment(comment == null || comment.isEmpty() ? null : comment);
        voter.setPromoter(users.getReferenceById(me.id()));
        voter.setSource(VoterSource.FORM);
        try {
            voters.saveAndFlush(voter);
        } catch (DataIntegrityViolationException e) {
            // Two promoters added the same number at the same moment: the unique index rejects the second.
            throw alreadyApproached();
        }
        return new CreateVoterResponse(Encouragements.random(), voters.countByPromoterId(me.id()));
    }

    private static ApiException alreadyApproached() {
        return new ApiException(HttpStatus.CONFLICT, "ALREADY_APPROACHED",
                "This person was already approached. Each phone number can only be added once.");
    }
}
