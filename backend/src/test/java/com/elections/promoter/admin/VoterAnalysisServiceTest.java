package com.elections.promoter.admin;

import com.elections.promoter.admin.AdminDtos.LeaderboardEntry;
import com.elections.promoter.admin.AdminDtos.VoterView;
import com.elections.promoter.user.User;
import com.elections.promoter.user.UserStatus;
import com.elections.promoter.voter.Voter;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class VoterAnalysisServiceTest {

    private static User promoter(long id, String first) {
        User u = new User();
        ReflectionTestUtils.setField(u, "id", id);
        u.setFirstName(first);
        u.setLastName("Test");
        u.setEmail(first.toLowerCase() + "@x.com");
        u.setStatus(UserStatus.APPROVED);
        u.setEmailVerified(true);
        return u;
    }

    private static Voter voter(long id, String phoneNorm, User promoter, int minute) {
        Voter v = new Voter();
        ReflectionTestUtils.setField(v, "id", id);
        v.setFullName("Voter " + id);
        v.setPhone(phoneNorm);
        v.setPhoneNormalized(phoneNorm);
        v.setPromoter(promoter);
        v.setCreatedAt(Instant.parse("2026-01-01T10:00:00Z").plusSeconds(minute * 60L));
        return v;
    }

    @Test
    void firstSubmissionCountsAndLaterOnesAreDuplicates() {
        User alice = promoter(1, "Alice");
        User bob = promoter(2, "Bob");
        List<Voter> voters = List.of(
                voter(10, "71111111", alice, 0),
                voter(11, "71222222", alice, 1),
                voter(12, "71111111", bob, 2),   // duplicate of Alice's
                voter(13, "71333333", bob, 3),
                voter(14, "71111111", alice, 4)  // duplicate again
        );

        List<VoterView> views = VoterAnalysisService.analyze(voters);
        assertThat(views).filteredOn(VoterView::duplicate).extracting(VoterView::id).containsExactly(12L, 14L);
        VoterView dup = views.stream().filter(v -> v.id() == 12L).findFirst().orElseThrow();
        assertThat(dup.originalId()).isEqualTo(10L);
        assertThat(dup.originalPromoterName()).isEqualTo("Alice Test");
        assertThat(dup.duplicateGroupSize()).isEqualTo(3);

        List<LeaderboardEntry> board = VoterAnalysisService.leaderboard(views, List.of(alice, bob));
        assertThat(board).extracting(LeaderboardEntry::name).containsExactly("Alice Test", "Bob Test");
        assertThat(board.get(0).votes()).isEqualTo(2);
        assertThat(board.get(0).duplicates()).isEqualTo(1);
        assertThat(board.get(1).votes()).isEqualTo(1);
        assertThat(board.get(1).duplicates()).isEqualTo(1);

        assertThat(VoterAnalysisService.duplicateGroups(views)).hasSize(1);
    }

    @Test
    void tiedPromotersShareRank() {
        User a = promoter(1, "Ann");
        User b = promoter(2, "Ben");
        User c = promoter(3, "Cal");
        List<VoterView> views = VoterAnalysisService.analyze(List.of(
                voter(1, "1000001", a, 0), voter(2, "1000002", b, 1)));
        List<LeaderboardEntry> board = VoterAnalysisService.leaderboard(views, List.of(a, b, c));
        assertThat(board).extracting(LeaderboardEntry::rank).containsExactly(1, 1, 3);
    }
}
