package com.elections.promoter.voter;

import java.time.Instant;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.Map;

/** Per voter: how many follow-ups, and the latest one's outcome, date and note. */
public record FollowUpSummary(int count, Outcome latestOutcome, Instant latestAt, String latestNote, String allNotes) {

    public static final FollowUpSummary NONE = new FollowUpSummary(0, null, null, null, "");

    private static final Comparator<FollowUpRepository.Row> ORDER =
            Comparator.comparing(FollowUpRepository.Row::date).thenComparing(FollowUpRepository.Row::id);

    public static Map<Long, FollowUpSummary> byVoter(Collection<FollowUpRepository.Row> rows) {
        Map<Long, FollowUpRepository.Row> latest = new HashMap<>();
        Map<Long, Integer> counts = new HashMap<>();
        Map<Long, StringBuilder> notes = new HashMap<>();
        for (FollowUpRepository.Row r : rows) {
            counts.merge(r.voterId(), 1, Integer::sum);
            latest.merge(r.voterId(), r, (a, b) -> ORDER.compare(a, b) >= 0 ? a : b);
            if (r.note() != null && !r.note().isBlank()) {
                notes.computeIfAbsent(r.voterId(), k -> new StringBuilder()).append(r.note()).append('\n');
            }
        }
        Map<Long, FollowUpSummary> result = new HashMap<>();
        latest.forEach((voterId, r) -> result.put(voterId, new FollowUpSummary(counts.get(voterId), r.outcome(),
                r.date(), r.note(), notes.getOrDefault(voterId, new StringBuilder()).toString())));
        return result;
    }
}
