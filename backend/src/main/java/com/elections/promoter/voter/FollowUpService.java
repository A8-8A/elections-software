package com.elections.promoter.voter;

import com.elections.promoter.account.AccountRepository;
import com.elections.promoter.account.AdminRepository;
import com.elections.promoter.account.PromoterRepository;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.security.AuthPrincipal;
import com.elections.promoter.security.Role;
import com.elections.promoter.voter.VoterDtos.FollowUpRequest;
import com.elections.promoter.voter.VoterDtos.FollowUpView;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Follow-ups: promoters may only see and add them for voters they brought; admins for any voter.
 * A voter that isn't the promoter's own reads as "not found", so promoters can't probe other records.
 */
@Service
public class FollowUpService {

    private final VoterRepository voters;
    private final FollowUpRepository followUps;
    private final AccountRepository accounts;
    private final AdminRepository admins;
    private final PromoterRepository promoters;

    public FollowUpService(VoterRepository voters, FollowUpRepository followUps, AccountRepository accounts,
                           AdminRepository admins, PromoterRepository promoters) {
        this.voters = voters;
        this.followUps = followUps;
        this.accounts = accounts;
        this.admins = admins;
        this.promoters = promoters;
    }

    @Transactional(readOnly = true)
    public List<FollowUpView> timeline(AuthPrincipal me, Long voterId) {
        visibleVoter(me, voterId);
        List<FollowUp> list = followUps.findTimeline(voterId);
        Map<Long, String> names = authorNames(list);
        return list.stream().map(f -> FollowUpView.of(f, names.get(f.getMadeBy().getId()))).toList();
    }

    @Transactional
    public FollowUpView add(AuthPrincipal me, Long voterId, FollowUpRequest req) {
        Voter voter = visibleVoter(me, voterId);
        Instant date = req.followUpDate() == null ? Instant.now() : req.followUpDate();
        if (date.isAfter(Instant.now().plus(5, ChronoUnit.MINUTES))) {
            throw ApiException.badRequest("The follow-up date can't be in the future");
        }
        if (date.isBefore(voter.getCreatedAt().minus(1, ChronoUnit.DAYS))) {
            throw ApiException.badRequest("The follow-up date can't be before the voter was added");
        }
        FollowUp f = new FollowUp(voter, accounts.getReferenceById(me.id()), req.contactMethod(), req.outcome(),
                blankToNull(req.note()));
        f.setFollowUpDate(date);
        followUps.saveAndFlush(f);
        return FollowUpView.of(f, me.displayName());
    }

    private Voter visibleVoter(AuthPrincipal me, Long voterId) {
        Voter voter = voters.findById(voterId).orElseThrow(() -> ApiException.notFound("Voter not found"));
        if (me.role() == Role.PROMOTER && !voter.getPromoter().getId().equals(me.id())) {
            throw ApiException.notFound("Voter not found");
        }
        return voter;
    }

    /** Display names of the authors: admins by display name, promoters by full name. */
    private Map<Long, String> authorNames(List<FollowUp> list) {
        Map<Long, String> names = new HashMap<>();
        for (FollowUp f : list) {
            Long id = f.getMadeBy().getId();
            if (names.containsKey(id)) continue;
            String name = f.getMadeBy().getType() == Role.ADMIN
                    ? admins.findById(id).map(a -> a.getDisplayName() + " (admin)").orElse("Admin")
                    : promoters.findById(id).map(p -> p.getFullName()).orElse("Promoter");
            names.put(id, name);
        }
        return names;
    }

    static String blankToNull(String s) {
        if (s == null) return null;
        String t = s.trim();
        return t.isEmpty() ? null : t;
    }
}
