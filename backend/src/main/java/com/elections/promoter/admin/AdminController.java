package com.elections.promoter.admin;

import com.elections.promoter.account.Admin;
import com.elections.promoter.account.AdminRepository;
import com.elections.promoter.account.Promoter;
import com.elections.promoter.account.PromoterRepository;
import com.elections.promoter.account.PromoterStatus;
import com.elections.promoter.admin.AdminDtos.ImportResult;
import com.elections.promoter.admin.AdminDtos.LeaderboardEntry;
import com.elections.promoter.admin.AdminDtos.PageResponse;
import com.elections.promoter.admin.AdminDtos.PromoterView;
import com.elections.promoter.admin.AdminDtos.Stats;
import com.elections.promoter.admin.AdminDtos.VoterView;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.security.AuthPrincipal;
import com.elections.promoter.voter.FollowUpService;
import com.elections.promoter.voter.Majors;
import com.elections.promoter.voter.VoterDtos.FollowUpRequest;
import com.elections.promoter.voter.VoterDtos.FollowUpView;
import com.elections.promoter.voter.VoterRepository;
import com.elections.promoter.voter.YearOfStudy;
import jakarta.validation.Valid;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.time.LocalDate;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.function.Predicate;

@RestController
@RequestMapping("/api/admin")
public class AdminController {

    private static final MediaType XLSX =
            MediaType.parseMediaType("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");

    private final VoterAnalysisService analysis;
    private final ExcelService excel;
    private final PromoterRepository promoters;
    private final AdminRepository admins;
    private final VoterRepository voters;
    private final FollowUpService followUps;
    private final PhoneNormalizer phones;

    public AdminController(VoterAnalysisService analysis, ExcelService excel, PromoterRepository promoters,
                           AdminRepository admins, VoterRepository voters, FollowUpService followUps,
                           PhoneNormalizer phones) {
        this.analysis = analysis;
        this.excel = excel;
        this.promoters = promoters;
        this.admins = admins;
        this.voters = voters;
        this.followUps = followUps;
        this.phones = phones;
    }

    // ---------------------------------------------------------------- analytics

    @GetMapping("/stats")
    public Stats stats() {
        return analysis.stats();
    }

    @GetMapping("/leaderboard")
    public List<LeaderboardEntry> leaderboard() {
        return analysis.leaderboard();
    }

    /**
     * Searches voters. {@code q} matches voter name, phone, follow-up notes or promoter name.
     * {@code outcome} is a follow-up outcome (latest one), NONE for voters never followed up, or empty for all.
     * {@code major} is a major key from the statistics ("unknown" for voters without one).
     */
    @GetMapping("/voters")
    public PageResponse<VoterView> voters(
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "") String outcome,
            @RequestParam(required = false) YearOfStudy year,
            @RequestParam(defaultValue = "") String major,
            @RequestParam(required = false) Long promoterId,
            @RequestParam(defaultValue = "false") boolean withNotes,
            @RequestParam(defaultValue = "newest") String sort,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "25") int size) {
        int pageSize = Math.max(1, Math.min(size, 200));
        String needle = q.trim().toLowerCase(Locale.ROOT);
        String phoneNeedle = phones.normalize(q);

        Predicate<VoterView> filter = v -> true;
        if (!needle.isEmpty()) {
            filter = filter.and(v -> contains(v.fullName(), needle)
                    || contains(v.phone(), needle)
                    || (phoneNeedle.length() >= 3 && v.phoneNormalized().contains(phoneNeedle))
                    || contains(v.allNotes(), needle)
                    || contains(v.major(), needle)
                    || contains(v.promoterName(), needle));
        }
        if (!outcome.isBlank()) {
            String o = outcome.trim().toUpperCase(Locale.ROOT);
            filter = filter.and(v -> o.equals(v.latestOutcome() == null
                    ? VoterAnalysisService.NOT_FOLLOWED_UP : v.latestOutcome().name()));
        }
        if (year != null) filter = filter.and(v -> v.yearOfStudy() == year);
        if (!major.isBlank()) {
            String key = major.trim().equalsIgnoreCase("unknown") ? "" : Majors.key(major);
            filter = filter.and(v -> Majors.key(v.major()).equals(key));
        }
        if (promoterId != null) filter = filter.and(v -> promoterId.equals(v.promoterId()));
        if (withNotes) filter = filter.and(v -> v.allNotes() != null && !v.allNotes().isBlank());

        Comparator<VoterView> order = switch (sort) {
            case "oldest" -> Comparator.comparing(VoterView::createdAt);
            case "name" -> Comparator.comparing(VoterView::fullName, String.CASE_INSENSITIVE_ORDER);
            case "promoter" -> Comparator.comparing(VoterView::promoterName, String.CASE_INSENSITIVE_ORDER);
            case "followup" -> Comparator.comparing(VoterView::latestFollowUpAt,
                    Comparator.nullsLast(Comparator.reverseOrder()));
            default -> Comparator.comparing(VoterView::createdAt).reversed();
        };
        List<VoterView> matched = analysis.voterViews().stream().filter(filter).sorted(order).toList();
        int from = (int) Math.min((long) Math.max(page, 0) * pageSize, matched.size());
        int to = Math.min(from + pageSize, matched.size());
        return new PageResponse<>(matched.subList(from, to), Math.max(page, 0), pageSize, matched.size());
    }

    private static boolean contains(String haystack, String needle) {
        return haystack != null && haystack.toLowerCase(Locale.ROOT).contains(needle);
    }

    /** Deleting a voter also deletes their follow-ups. */
    @DeleteMapping("/voters/{id}")
    @Transactional
    public ResponseEntity<Void> deleteVoter(@PathVariable Long id) {
        if (!voters.existsById(id)) {
            throw ApiException.notFound("Voter not found");
        }
        voters.deleteById(id);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/voters/{id}/follow-ups")
    public List<FollowUpView> followUps(@AuthenticationPrincipal AuthPrincipal me, @PathVariable Long id) {
        return followUps.timeline(me, id);
    }

    @PostMapping("/voters/{id}/follow-ups")
    @ResponseStatus(HttpStatus.CREATED)
    public FollowUpView addFollowUp(@AuthenticationPrincipal AuthPrincipal me, @PathVariable Long id,
                                    @Valid @RequestBody FollowUpRequest req) {
        return followUps.add(me, id, req);
    }

    // ---------------------------------------------------------------- spreadsheets

    @GetMapping("/export")
    public ResponseEntity<byte[]> export() {
        return file(excel.export(), "votes-" + LocalDate.now() + ".xlsx");
    }

    @GetMapping("/import/template")
    public ResponseEntity<byte[]> template() {
        return file(excel.template(), "votes-import-template.xlsx");
    }

    @PostMapping(value = "/import", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ImportResult importFile(@RequestPart("file") MultipartFile file) {
        return excel.importFile(file);
    }

    private static ResponseEntity<byte[]> file(byte[] body, String filename) {
        return ResponseEntity.ok()
                .contentType(XLSX)
                .header(HttpHeaders.CONTENT_DISPOSITION, ContentDisposition.attachment().filename(filename).build().toString())
                .body(body);
    }

    // ---------------------------------------------------------------- promoter accounts

    @GetMapping("/promoters")
    @Transactional(readOnly = true)
    public List<PromoterView> promoters(@RequestParam(required = false) PromoterStatus status) {
        Map<Long, Long> votes = new HashMap<>();
        analysis.voterViews().forEach(v -> votes.merge(v.promoterId(), 1L, Long::sum));
        return promoters.findAllWithAccount().stream()
                .filter(p -> status == null || p.getStatus() == status)
                .map(p -> PromoterView.of(p, votes.getOrDefault(p.getId(), 0L)))
                .toList();
    }

    /** Re-enables a revoked account; the acting admin becomes its reviewer. */
    @PostMapping("/promoters/{id}/restore")
    @Transactional
    public PromoterView restore(@AuthenticationPrincipal AuthPrincipal me, @PathVariable Long id) {
        return review(me, id, PromoterStatus.APPROVED);
    }

    /** Blocks an account immediately: its open sessions stop working and it can no longer sign in. */
    @PostMapping("/promoters/{id}/revoke")
    @Transactional
    public PromoterView revoke(@AuthenticationPrincipal AuthPrincipal me, @PathVariable Long id) {
        return review(me, id, PromoterStatus.REJECTED);
    }

    private PromoterView review(AuthPrincipal me, Long id, PromoterStatus status) {
        Promoter p = promoters.findWithAccount(id).orElseThrow(() -> ApiException.notFound("Promoter not found"));
        if (status == PromoterStatus.APPROVED && p.getEmail().endsWith(".invalid")) {
            throw ApiException.badRequest("This placeholder only holds imported voters and can't sign in");
        }
        Admin admin = admins.findById(me.id()).orElseThrow(() -> ApiException.notFound("Admin not found"));
        p.review(status, admin);
        try {
            promoters.saveAndFlush(p);
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.CONFLICT, "PHONE_IN_USE",
                    "Another active promoter already uses this phone number. Revoke that account first.");
        }
        return PromoterView.of(p, voters.countByPromoterId(p.getId()));
    }
}
