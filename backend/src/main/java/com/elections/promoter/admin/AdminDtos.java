package com.elections.promoter.admin;

import com.elections.promoter.account.Promoter;
import com.elections.promoter.account.PromoterStatus;
import com.elections.promoter.voter.Outcome;
import com.elections.promoter.voter.VoterSource;
import com.elections.promoter.voter.YearOfStudy;
import com.fasterxml.jackson.annotation.JsonIgnore;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

public final class AdminDtos {

    private AdminDtos() {}

    /** A voter with their promoter and a summary of their follow-ups (latest outcome = current status). */
    public record VoterView(
            Long id,
            String fullName,
            String phone,
            String phoneNormalized,
            YearOfStudy yearOfStudy,
            String major,
            Long promoterId,
            String promoterName,
            String promoterEmail,
            String promoterPhone,
            VoterSource source,
            Instant createdAt,
            int followUpCount,
            Outcome latestOutcome,
            Instant latestFollowUpAt,
            String latestNote,
            @JsonIgnore String allNotes
    ) {}

    public record PageResponse<T>(List<T> items, int page, int size, long total) {}

    public record LeaderboardEntry(
            int rank,
            Long promoterId,
            String name,
            String email,
            long votes,
            long confirmed,
            long followedUp,
            long declined,
            Instant lastActivity
    ) {}

    public record Count(String key, String label, long value) {}

    public record DayCount(LocalDate date, long votes, long followUps) {}

    public record Stats(
            long uniqueVotes,
            long votesToday,
            long votesLast7Days,
            long withNotes,
            long followedUp,
            long approvedPromoters,
            long activePromoters,
            List<Count> byYear,
            List<Count> byMajor,
            List<Count> byOutcome,
            List<DayCount> timeline,
            List<LeaderboardEntry> topPromoters
    ) {}

    public record PromoterView(
            Long id,
            String firstName,
            String lastName,
            String email,
            String phone,
            PromoterStatus status,
            Instant createdAt,
            Instant reviewedAt,
            Long reviewedById,
            String reviewedByName,
            long votes
    ) {
        public static PromoterView of(Promoter p, long votes) {
            return new PromoterView(p.getId(), p.getFirstName(), p.getLastName(), p.getEmail(), p.getPhone(),
                    p.getStatus(), p.getAccount().getCreatedAt(), p.getReviewedAt(), p.getReviewedBy().getId(),
                    p.getReviewedBy().getDisplayName(), votes);
        }
    }

    public record ImportError(int row, String reason) {}

    public record ImportResult(int imported, int skipped, int duplicatesDetected, List<ImportError> errors) {}
}
