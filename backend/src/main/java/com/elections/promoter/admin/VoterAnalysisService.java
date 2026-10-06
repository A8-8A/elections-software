package com.elections.promoter.admin;

import com.elections.promoter.admin.AdminDtos.Count;
import com.elections.promoter.admin.AdminDtos.DayCount;
import com.elections.promoter.admin.AdminDtos.DuplicateGroup;
import com.elections.promoter.admin.AdminDtos.LeaderboardEntry;
import com.elections.promoter.admin.AdminDtos.Stats;
import com.elections.promoter.admin.AdminDtos.VoterView;
import com.elections.promoter.user.User;
import com.elections.promoter.user.UserRepository;
import com.elections.promoter.user.UserStatus;
import com.elections.promoter.voter.Major;
import com.elections.promoter.voter.Voter;
import com.elections.promoter.voter.VoterRepository;
import com.elections.promoter.voter.YearOfStudy;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Computes duplicates, the leaderboard and statistics.
 *
 * Duplicate rule: entries are grouped by normalized phone number. The earliest entry in a group is the
 * counted vote; every later entry is a duplicate. Duplicates are not counted towards their promoter
 * on the leaderboard.
 */
@Service
public class VoterAnalysisService {

    static final ZoneId ZONE = ZoneId.systemDefault();

    private final VoterRepository voterRepository;
    private final UserRepository userRepository;

    public VoterAnalysisService(VoterRepository voterRepository, UserRepository userRepository) {
        this.voterRepository = voterRepository;
        this.userRepository = userRepository;
    }

    /** All entries, oldest first, annotated with duplicate information. */
    @Transactional(readOnly = true)
    public List<VoterView> analyzedVoters() {
        return analyze(voterRepository.findAllWithPromoterOrdered());
    }

    public static List<VoterView> analyze(List<Voter> orderedOldestFirst) {
        Map<String, Voter> originals = new HashMap<>();
        Map<String, Integer> groupSizes = new HashMap<>();
        for (Voter v : orderedOldestFirst) {
            originals.putIfAbsent(v.getPhoneNormalized(), v);
            groupSizes.merge(v.getPhoneNormalized(), 1, Integer::sum);
        }
        List<VoterView> result = new ArrayList<>(orderedOldestFirst.size());
        for (Voter v : orderedOldestFirst) {
            Voter original = originals.get(v.getPhoneNormalized());
            boolean duplicate = original != v;
            User p = v.getPromoter();
            result.add(new VoterView(
                    v.getId(), v.getFullName(), v.getPhone(), v.getPhoneNormalized(), v.getYearOfStudy(),
                    v.getMajor(), v.getComment(),
                    p == null ? null : p.getId(), v.getPromoterDisplayName(),
                    p == null ? null : p.getEmail(), p == null ? null : p.getPhone(),
                    v.getSource(), v.getCreatedAt(), duplicate,
                    duplicate ? original.getId() : null,
                    duplicate ? original.getPromoterDisplayName() : null,
                    groupSizes.get(v.getPhoneNormalized())));
        }
        return result;
    }

    @Transactional(readOnly = true)
    public List<DuplicateGroup> duplicateGroups() {
        return duplicateGroups(analyzedVoters());
    }

    static List<DuplicateGroup> duplicateGroups(List<VoterView> views) {
        Map<String, List<VoterView>> groups = new LinkedHashMap<>();
        for (VoterView v : views) {
            if (v.duplicateGroupSize() > 1) {
                groups.computeIfAbsent(v.phoneNormalized(), k -> new ArrayList<>()).add(v);
            }
        }
        return groups.entrySet().stream()
                .map(e -> new DuplicateGroup(e.getKey(), e.getValue()))
                .sorted(Comparator.comparing((DuplicateGroup g) ->
                        g.entries().get(g.entries().size() - 1).createdAt()).reversed())
                .toList();
    }

    @Transactional(readOnly = true)
    public List<LeaderboardEntry> leaderboard() {
        return leaderboard(analyzedVoters(), userRepository.findAll());
    }

    static List<LeaderboardEntry> leaderboard(List<VoterView> views, List<User> users) {
        record Acc(Long id, String name, String email, long[] counts, Instant[] last) {}
        Map<Long, Acc> byPromoter = new LinkedHashMap<>();
        for (User u : users) {
            if (u.getStatus() == UserStatus.APPROVED) {
                byPromoter.put(u.getId(), new Acc(u.getId(), u.getFullName(), u.getEmail(), new long[2], new Instant[1]));
            }
        }
        for (VoterView v : views) {
            if (v.promoterId() == null) {
                continue;
            }
            Acc acc = byPromoter.computeIfAbsent(v.promoterId(),
                    id -> new Acc(id, v.promoterName(), v.promoterEmail(), new long[2], new Instant[1]));
            acc.counts()[v.duplicate() ? 1 : 0]++;
            if (acc.last()[0] == null || v.createdAt().isAfter(acc.last()[0])) {
                acc.last()[0] = v.createdAt();
            }
        }
        List<Acc> sorted = byPromoter.values().stream()
                .sorted(Comparator.comparingLong((Acc a) -> a.counts()[0]).reversed()
                        .thenComparing(a -> a.last()[0], Comparator.nullsLast(Comparator.naturalOrder()))
                        .thenComparing(Acc::name, String.CASE_INSENSITIVE_ORDER))
                .toList();
        List<LeaderboardEntry> result = new ArrayList<>(sorted.size());
        int rank = 0;
        long previous = -1;
        for (int i = 0; i < sorted.size(); i++) {
            Acc a = sorted.get(i);
            if (a.counts()[0] != previous) {
                rank = i + 1;
                previous = a.counts()[0];
            }
            result.add(new LeaderboardEntry(rank, a.id(), a.name(), a.email(), a.counts()[0], a.counts()[1],
                    a.counts()[0] + a.counts()[1], a.last()[0]));
        }
        return result;
    }

    @Transactional(readOnly = true)
    public Stats stats() {
        List<VoterView> views = analyzedVoters();
        List<User> users = userRepository.findAll();
        List<LeaderboardEntry> board = leaderboard(views, users);

        long unique = views.stream().filter(v -> !v.duplicate()).count();
        long duplicateGroups = views.stream().filter(v -> v.duplicate() && v.duplicateGroupSize() > 1)
                .map(VoterView::phoneNormalized).distinct().count();
        LocalDate today = LocalDate.now(ZONE);
        Instant startOfToday = today.atStartOfDay(ZONE).toInstant();
        Instant sevenDaysAgo = today.minusDays(6).atStartOfDay(ZONE).toInstant();

        Map<YearOfStudy, Long> byYear = new LinkedHashMap<>();
        for (YearOfStudy y : YearOfStudy.values()) byYear.put(y, 0L);
        Map<Major, Long> byMajor = new LinkedHashMap<>();
        for (Major m : Major.values()) byMajor.put(m, 0L);

        long today_ = 0, week = 0, withComments = 0;
        for (VoterView v : views) {
            if (v.comment() != null && !v.comment().isBlank()) withComments++;
            if (v.duplicate()) continue;
            byYear.merge(v.yearOfStudy(), 1L, Long::sum);
            byMajor.merge(v.major(), 1L, Long::sum);
            if (!v.createdAt().isBefore(startOfToday)) today_++;
            if (!v.createdAt().isBefore(sevenDaysAgo)) week++;
        }

        return new Stats(
                unique,
                views.size(),
                views.size() - unique,
                duplicateGroups,
                today_,
                week,
                withComments,
                users.stream().filter(u -> u.getStatus() == UserStatus.APPROVED).count(),
                board.stream().filter(e -> e.totalSubmitted() > 0).count(),
                users.stream().filter(u -> u.getStatus() == UserStatus.PENDING && u.isEmailVerified()).count(),
                byYear.entrySet().stream().map(e -> new Count(e.getKey().name(), e.getKey().getLabel(), e.getValue())).toList(),
                byMajor.entrySet().stream().map(e -> new Count(e.getKey().name(), e.getKey().getLabel(), e.getValue())).toList(),
                timeline(views),
                board.stream().limit(5).toList());
    }

    /** Daily counts from the first entry (at most the last 60 days) until today. */
    static List<DayCount> timeline(List<VoterView> views) {
        LocalDate today = LocalDate.now(ZONE);
        if (views.isEmpty()) {
            return List.of(new DayCount(today, 0, 0));
        }
        LocalDate first = views.get(0).createdAt().atZone(ZONE).toLocalDate();
        LocalDate start = first.isBefore(today.minusDays(59)) ? today.minusDays(59) : first;
        if (ChronoUnit.DAYS.between(start, today) < 6) {
            start = today.minusDays(6);
        }
        Map<LocalDate, long[]> days = new LinkedHashMap<>();
        for (LocalDate d = start; !d.isAfter(today); d = d.plusDays(1)) {
            days.put(d, new long[2]);
        }
        for (VoterView v : views) {
            long[] c = days.get(v.createdAt().atZone(ZONE).toLocalDate());
            if (c != null) {
                c[v.duplicate() ? 1 : 0]++;
            }
        }
        return days.entrySet().stream().map(e -> new DayCount(e.getKey(), e.getValue()[0], e.getValue()[1])).toList();
    }
}
