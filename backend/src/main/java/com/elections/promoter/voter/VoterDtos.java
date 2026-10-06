package com.elections.promoter.voter;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.time.Instant;
import java.util.List;

public final class VoterDtos {

    private VoterDtos() {}

    public record CreateVoterRequest(
            @NotBlank(message = "Name is required") @Size(max = 160, message = "Name is too long")
            String fullName,
            @NotBlank(message = "Phone number is required") @Size(max = 32, message = "Phone number is too long")
            String phone,
            YearOfStudy yearOfStudy,
            Major major,
            @Size(max = 2000, message = "Comment is too long (max 2000 characters)")
            String comment
    ) {}

    public record CreateVoterResponse(String message, long totalSubmitted) {}

    /** What a promoter sees about their own submissions: no duplicate information is exposed. */
    public record OwnVoter(Long id, String fullName, String phone, YearOfStudy yearOfStudy, Major major,
                           String comment, Instant createdAt) {
        public static OwnVoter of(Voter v) {
            return new OwnVoter(v.getId(), v.getFullName(), v.getPhone(), v.getYearOfStudy(), v.getMajor(),
                    v.getComment(), v.getCreatedAt());
        }
    }

    public record PromoterSummary(String displayName, long totalSubmitted, List<OwnVoter> recent) {}
}
