package com.elections.promoter.admin;

import com.elections.promoter.user.User;
import com.elections.promoter.user.UserStatus;
import com.elections.promoter.voter.Major;
import com.elections.promoter.voter.VoterSource;
import com.elections.promoter.voter.YearOfStudy;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

public final class AdminDtos {

    private AdminDtos() {}

    public record VoterView(
            Long id,
            String fullName,
            String phone,
            String phoneNormalized,
            YearOfStudy yearOfStudy,
            Major major,
            String comment,
            Long promoterId,
            String promoterName,
            String promoterEmail,
            String promoterPhone,
            VoterSource source,
            Instant createdAt,
            boolean duplicate,
            Long originalId,
            String originalPromoterName,
            int duplicateGroupSize
    ) {}

    public record PageResponse<T>(List<T> items, int page, int size, long total) {}

    public record LeaderboardEntry(
            int rank,
            Long promoterId,
            String name,
            String email,
            long votes,
            long duplicates,
            long totalSubmitted,
            Instant lastActivity
    ) {}

    public record DuplicateGroup(String phoneNormalized, List<VoterView> entries) {}

    public record Count(String key, String label, long value) {}

    public record DayCount(LocalDate date, long votes, long duplicates) {}

    public record Stats(
            long uniqueVotes,
            long totalEntries,
            long duplicateEntries,
            long duplicateGroups,
            long votesToday,
            long votesLast7Days,
            long withComments,
            long approvedPromoters,
            long activePromoters,
            long pendingApprovals,
            List<Count> byYear,
            List<Count> byMajor,
            List<DayCount> timeline,
            List<LeaderboardEntry> topPromoters
    ) {}

    public record UserView(
            Long id,
            String firstName,
            String lastName,
            String email,
            String phone,
            boolean emailVerified,
            UserStatus status,
            Instant createdAt,
            Instant reviewedAt
    ) {
        public static UserView of(User u) {
            return new UserView(u.getId(), u.getFirstName(), u.getLastName(), u.getEmail(), u.getPhone(),
                    u.isEmailVerified(), u.getStatus(), u.getCreatedAt(), u.getReviewedAt());
        }
    }

    public record ImportError(int row, String reason) {}

    public record ImportResult(int imported, int skipped, int duplicatesDetected, List<ImportError> errors) {}
}
