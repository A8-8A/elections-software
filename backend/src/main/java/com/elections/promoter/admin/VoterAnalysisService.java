package com.elections.promoter.admin;

import com.elections.promoter.account.Promoter;
import com.elections.promoter.account.PromoterRepository;
import com.elections.promoter.admin.AdminDtos.Count;
import com.elections.promoter.admin.AdminDtos.DayCount;
import com.elections.promoter.admin.AdminDtos.LeaderboardEntry;
import com.elections.promoter.admin.AdminDtos.Stats;
import com.elections.promoter.admin.AdminDtos.VoterView;
import com.elections.promoter.voter.FollowUpRepository;
import com.elections.promoter.voter.FollowUpSummary;
import com.elections.promoter.voter.Majors;
import com.elections.promoter.voter.Outcome;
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
 * Leaderboard and statistics. There are no duplicates any more (one record per phone number), so every voter
 * counts for the promoter who brought them. A voter's current status is the outcome of their latest follow-up.
 */
@Service
public class VoterAnalysisService {

    static final ZoneId ZONE = ZoneId.systemDefault();
    public static final String NOT_FOLLOWED_UP = "NONE";

    private final VoterRepository voterRepository;
    private final FollowUpRepository followUpRepository;
    private final PromoterRepository promoterRepository;

    public VoterAnalysisService(VoterRepository voterRepository, FollowUpRepository followUpRepository,
                                PromoterRepository promoterRepository) {
        this.voterRepository = voterRepository;
        this.followUpRepository = followUpRepository;
        this.promoterRepository = promoterRepository;
    }

    /** All voters, oldest first, with their promoter and follow-up summary. */
    @Transactional(readOnly = true)
    public List<VoterView> voterViews() {
        return views(voterRepository.findAllWithPromoterOrdered(), FollowUpSummary.byVoter(followUpRepository.findAllRows()));
    }

    public static List<VoterView> views(List<Voter> voters, Map<Long, FollowUpSummary> summaries) {
        List<VoterView> result = new ArrayList<>(voters.size());
        for (Voter v : voters) {
            Promoter p = v.getPromoter();
            FollowUpSummary s = summaries.getOrDefault(v.getId(), FollowUpSummary.NONE);
            result.add(new VoterView(v.getId(), v.getFullName(), v.getPhone(), v.getPhoneNormalized(),
                    v.getYearOfStudy(), v.getMajor(), p.getId(), p.getFullName(), p.getEmail(), p.getPhone(),
                    v.getSource(), v.getCreatedAt(), s.count(), s.latestOutcome(), s.latestAt(), s.latestNote(),
                    s.allNotes()));
        }
        return result;
    }

    @Transactional(readOnly = true)
    public List<LeaderboardEntry> leaderboard() {
        return leaderboard(voterViews(), promoterRepository.findAllWithAccount());
    }

    /** Ranked by voters brought; ties share a rank and are ordered by who reached the count first. */
    public static List<LeaderboardEntry> leaderboard(List<VoterView> views, List<Promoter> promoters) {
        record Acc(Long id, String name, String email, long[] counts, Instant[] last) {}
        Map<Long, Acc> byPromoter = new LinkedHashMap<>();
        for (Promoter p : promoters) {
            if (p.isActive()) {
                byPromoter.put(p.getId(), new Acc(p.getId(), p.getFullName(), p.getEmail(), new long[4], new Instant[1]));
            }
        }
        for (VoterView v : views) {
            Acc acc = byPromoter.computeIfAbsent(v.promoterId(),
                    id -> new Acc(id, v.promoterName(), v.promoterEmail(), new long[4], new Instant[1]));
            acc.counts()[0]++;
            if (v.latestOutcome() == Outcome.CONFIRMED) acc.counts()[1]++;
            if (v.followUpCount() > 0) acc.counts()[2]++;
            if (v.latestOutcome() == Outcome.DECLINED) acc.counts()[3]++;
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
                    a.counts()[2], a.counts()[3], a.last()[0]));
        }
        return result;
    }

    @Transactional(readOnly = true)
    public Stats stats() {
        List<VoterView> views = voterViews();
        List<Promoter> promoters = promoterRepository.findAllWithAccount();
        List<LeaderboardEntry> board = leaderboard(views, promoters);

        LocalDate today = LocalDate.now(ZONE);
        Instant startOfToday = today.atStartOfDay(ZONE).toInstant();
        Instant sevenDaysAgo = today.minusDays(6).atStartOfDay(ZONE).toInstant();

        Map<YearOfStudy, Long> byYear = new LinkedHashMap<>();
        for (YearOfStudy y : YearOfStudy.values()) byYear.put(y, 0L);
        Map<String, Long> outcomes = new LinkedHashMap<>();
        for (Outcome o : Outcome.values()) outcomes.put(o.name(), 0L);
        outcomes.put(NOT_FOLLOWED_UP, 0L);

        long votesToday = 0, week = 0, withNotes = 0, followedUp = 0;
        for (VoterView v : views) {
            if (v.allNotes() != null && !v.allNotes().isBlank()) withNotes++;
            if (v.followUpCount() > 0) followedUp++;
            byYear.merge(v.yearOfStudy(), 1L, Long::sum);
            outcomes.merge(v.latestOutcome() == null ? NOT_FOLLOWED_UP : v.latestOutcome().name(), 1L, Long::sum);
            if (!v.createdAt().isBefore(startOfToday)) votesToday++;
            if (!v.createdAt().isBefore(sevenDaysAgo)) week++;
        }

        return new Stats(
                views.size(),
                votesToday,
                week,
                withNotes,
                followedUp,
                promoters.stream().filter(Promoter::isActive).count(),
                promoters.stream().filter(Promoter::isActive).map(Promoter::getId)
                        .filter(id -> board.stream().anyMatch(e -> e.promoterId().equals(id) && e.votes() > 0)).count(),
                byYear.entrySet().stream().map(e -> new Count(e.getKey().name(), e.getKey().getLabel(), e.getValue())).toList(),
                byMajor(views),
                outcomes.entrySet().stream().map(e -> new Count(e.getKey(), outcomeLabel(e.getKey()), e.getValue())).toList(),
                timeline(views, followUpRepository.findAllRows()),
                board.stream().limit(5).toList());
    }

    public static String outcomeLabel(String key) {
        return switch (key) {
            case "CONFIRMED" -> "Confirmed";
            case "UNDECIDED" -> "Undecided";
            case "DECLINED" -> "Declined";
            case "NO_ANSWER" -> "No answer";
            default -> "Not followed up";
        };
    }

    /**
     * Majors are free text, so spellings that differ only in case or spacing are grouped; each group is labelled
     * with its most common spelling. Sorted by count, with "Unknown" (left empty) last.
     */
    static List<Count> byMajor(List<VoterView> views) {
        Map<String, Long> counts = new HashMap<>();
        Map<String, Map<String, Long>> spellings = new HashMap<>();
        for (VoterView v : views) {
            String key = Majors.key(v.major());
            counts.merge(key, 1L, Long::sum);
            if (!key.isEmpty()) {
                spellings.computeIfAbsent(key, k -> new HashMap<>()).merge(Majors.clean(v.major()), 1L, Long::sum);
            }
        }
        return counts.entrySet().stream()
                .sorted(Comparator.comparing((Map.Entry<String, Long> e) -> e.getKey().isEmpty())
                        .thenComparing(Map.Entry.<String, Long>comparingByValue().reversed())
                        .thenComparing(Map.Entry::getKey))
                .map(e -> new Count(e.getKey().isEmpty() ? "unknown" : e.getKey(),
                        e.getKey().isEmpty() ? Majors.UNKNOWN_LABEL : spellings.get(e.getKey()).entrySet().stream()
                                .max(Map.Entry.<String, Long>comparingByValue().thenComparing(Map.Entry::getKey,
                                        Comparator.reverseOrder()))
                                .map(Map.Entry::getKey).orElse(e.getKey()),
                        e.getValue()))
                .toList();
    }

    /** Daily voters added and follow-ups made, from the first voter (at most the last 60 days) until today. */
    static List<DayCount> timeline(List<VoterView> views, List<FollowUpRepository.Row> followUps) {
        LocalDate today = LocalDate.now(ZONE);
        LocalDate first = views.isEmpty() ? today : views.get(0).createdAt().atZone(ZONE).toLocalDate();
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
            if (c != null) c[0]++;
        }
        for (FollowUpRepository.Row f : followUps) {
            long[] c = days.get(f.date().atZone(ZONE).toLocalDate());
            if (c != null) c[1]++;
        }
        return days.entrySet().stream().map(e -> new DayCount(e.getKey(), e.getValue()[0], e.getValue()[1])).toList();
    }
}
