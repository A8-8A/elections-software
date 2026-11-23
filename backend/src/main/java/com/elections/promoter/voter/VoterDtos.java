package com.elections.promoter.voter;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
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
            @Size(max = Majors.MAX_LENGTH, message = "Major is too long (max 80 characters)")
            String major,
            @Size(max = 2000, message = "Comment is too long (max 2000 characters)")
            String comment
    ) {}

    public record CreateVoterResponse(String message, long totalSubmitted) {}

    public record FollowUpRequest(
            @NotNull(message = "Choose how you contacted them") ContactMethod contactMethod,
            @NotNull(message = "Choose the outcome") Outcome outcome,
            @Size(max = 2000, message = "Note is too long (max 2000 characters)") String note,
            Instant followUpDate
    ) {}

    public record FollowUpView(Long id, Instant followUpDate, ContactMethod contactMethod, Outcome outcome,
                               String note, Long madeById, String madeByName) {
        public static FollowUpView of(FollowUp f, String authorName) {
            return new FollowUpView(f.getId(), f.getFollowUpDate(), f.getContactMethod(), f.getOutcome(), f.getNote(),
                    f.getMadeBy().getId(), authorName);
        }
    }

    /** What a promoter sees about their own voters. */
    public record OwnVoter(Long id, String fullName, String phone, YearOfStudy yearOfStudy, String major,
                           Instant createdAt, int followUpCount, Outcome latestOutcome, String latestNote) {
        public static OwnVoter of(Voter v, FollowUpSummary s) {
            return new OwnVoter(v.getId(), v.getFullName(), v.getPhone(), v.getYearOfStudy(), v.getMajor(),
                    v.getCreatedAt(), s.count(), s.latestOutcome(), s.latestNote());
        }
    }

    /** An item currently (or soon) checked out to the promoter. */
    public record OwnEquipment(Long allocationId, String name, String category, Instant checkoutAt,
                               Instant expectedReturnAt, boolean overdue) {}

    public record PromoterSummary(String displayName, long totalSubmitted, List<OwnVoter> recent,
                                  List<OwnEquipment> equipment) {}
}
