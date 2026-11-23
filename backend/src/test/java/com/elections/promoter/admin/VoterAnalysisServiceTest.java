package com.elections.promoter.admin;

import com.elections.promoter.account.Account;
import com.elections.promoter.account.Promoter;
import com.elections.promoter.admin.AdminDtos.Count;
import com.elections.promoter.admin.AdminDtos.LeaderboardEntry;
import com.elections.promoter.admin.AdminDtos.VoterView;
import com.elections.promoter.security.Role;
import com.elections.promoter.voter.ContactMethod;
import com.elections.promoter.voter.FollowUpRepository.Row;
import com.elections.promoter.voter.FollowUpSummary;
import com.elections.promoter.voter.Outcome;
import com.elections.promoter.voter.Voter;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

class VoterAnalysisServiceTest {

    private static final Instant T0 = Instant.parse("2026-01-01T10:00:00Z");

    private static Promoter promoter(long id, String first) {
        Account account = new Account(first.toLowerCase() + "@x.com", "hash", Role.PROMOTER);
        ReflectionTestUtils.setField(account, "id", id);
        Promoter p = new Promoter(account, first, "Test", "7100000" + id, "7100000" + id, null);
        ReflectionTestUtils.setField(p, "id", id);
        return p;
    }

    private static Voter voter(long id, Promoter promoter, int minute, String major) {
        Voter v = new Voter();
        ReflectionTestUtils.setField(v, "id", id);
        v.setFullName("Voter " + id);
        v.setPhone("7" + id);
        v.setPhoneNormalized("7" + id);
        v.setPromoter(promoter);
        v.setMajor(major);
        v.setCreatedAt(T0.plusSeconds(minute * 60L));
        return v;
    }

    private static Row followUp(long id, long voterId, int minute, Outcome outcome) {
        return new Row(voterId, T0.plusSeconds(minute * 60L), id, outcome, ContactMethod.CALL, "note " + id);
    }

    @Test
    void latestFollowUpDecidesTheStatus() {
        Map<Long, FollowUpSummary> s = FollowUpSummary.byVoter(List.of(
                followUp(1, 10, 5, Outcome.CONFIRMED),
                followUp(2, 10, 9, Outcome.DECLINED),
                followUp(3, 10, 7, Outcome.UNDECIDED)));
        assertThat(s.get(10L).count()).isEqualTo(3);
        assertThat(s.get(10L).latestOutcome()).isEqualTo(Outcome.DECLINED);
        assertThat(s.get(10L).latestNote()).isEqualTo("note 2");
        assertThat(s).doesNotContainKey(11L);
    }

    @Test
    void leaderboardCountsEveryVoterAndConfirmations() {
        Promoter alice = promoter(1, "Alice");
        Promoter bob = promoter(2, "Bob");
        List<Voter> voters = List.of(voter(10, alice, 0, "Computer"), voter(11, alice, 1, "computer "),
                voter(12, bob, 2, null));
        List<VoterView> views = VoterAnalysisService.views(voters, FollowUpSummary.byVoter(List.of(
                followUp(1, 10, 3, Outcome.CONFIRMED), followUp(2, 11, 4, Outcome.DECLINED))));

        List<LeaderboardEntry> board = VoterAnalysisService.leaderboard(views, List.of(alice, bob));
        assertThat(board).extracting(LeaderboardEntry::name).containsExactly("Alice Test", "Bob Test");
        assertThat(board.get(0).votes()).isEqualTo(2);
        assertThat(board.get(0).confirmed()).isEqualTo(1);
        assertThat(board.get(0).declined()).isEqualTo(1);
        assertThat(board.get(1).followedUp()).isZero();

        List<Count> majors = VoterAnalysisService.byMajor(views);
        assertThat(majors).extracting(Count::label).containsExactly("Computer", "Unknown");
        assertThat(majors.get(0).value()).isEqualTo(2);
    }

    @Test
    void tiedPromotersShareRank() {
        Promoter a = promoter(1, "Ann");
        Promoter b = promoter(2, "Ben");
        Promoter c = promoter(3, "Cal");
        List<VoterView> views = VoterAnalysisService.views(List.of(voter(1, a, 0, null), voter(2, b, 1, null)), Map.of());
        List<LeaderboardEntry> board = VoterAnalysisService.leaderboard(views, List.of(a, b, c));
        assertThat(board).extracting(LeaderboardEntry::rank).containsExactly(1, 1, 3);
    }
}
