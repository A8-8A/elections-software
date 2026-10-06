package com.elections.promoter.admin;

import com.elections.promoter.admin.AdminDtos.DuplicateGroup;
import com.elections.promoter.admin.AdminDtos.ImportResult;
import com.elections.promoter.admin.AdminDtos.LeaderboardEntry;
import com.elections.promoter.admin.AdminDtos.PageResponse;
import com.elections.promoter.admin.AdminDtos.Stats;
import com.elections.promoter.admin.AdminDtos.UserView;
import com.elections.promoter.admin.AdminDtos.VoterView;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.mail.MailService;
import com.elections.promoter.user.User;
import com.elections.promoter.user.UserRepository;
import com.elections.promoter.user.UserStatus;
import com.elections.promoter.voter.Major;
import com.elections.promoter.voter.VoterRepository;
import com.elections.promoter.voter.YearOfStudy;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.time.Instant;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.function.Predicate;
import java.util.stream.Stream;

@RestController
@RequestMapping("/api/admin")
public class AdminController {

    private static final MediaType XLSX =
            MediaType.parseMediaType("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");

    private final VoterAnalysisService analysis;
    private final ExcelService excel;
    private final UserRepository users;
    private final VoterRepository voters;
    private final MailService mail;
    private final PhoneNormalizer phones;

    public AdminController(VoterAnalysisService analysis, ExcelService excel, UserRepository users,
                           VoterRepository voters, MailService mail, PhoneNormalizer phones) {
        this.analysis = analysis;
        this.excel = excel;
        this.users = users;
        this.voters = voters;
        this.mail = mail;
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

    @GetMapping("/duplicates")
    public List<DuplicateGroup> duplicates() {
        return analysis.duplicateGroups();
    }

    /**
     * Searches entries. {@code status} is one of: all, counted, duplicate.
     * {@code q} matches voter name, phone, comment or promoter name.
     */
    @GetMapping("/voters")
    public PageResponse<VoterView> voters(
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "all") String status,
            @RequestParam(required = false) YearOfStudy year,
            @RequestParam(required = false) Major major,
            @RequestParam(required = false) Long promoterId,
            @RequestParam(defaultValue = "false") boolean withComment,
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
                    || contains(v.comment(), needle)
                    || contains(v.promoterName(), needle));
        }
        if ("counted".equalsIgnoreCase(status)) filter = filter.and(v -> !v.duplicate());
        if ("duplicate".equalsIgnoreCase(status)) filter = filter.and(VoterView::duplicate);
        if (year != null) filter = filter.and(v -> v.yearOfStudy() == year);
        if (major != null) filter = filter.and(v -> v.major() == major);
        if (promoterId != null) filter = filter.and(v -> promoterId.equals(v.promoterId()));
        if (withComment) filter = filter.and(v -> v.comment() != null && !v.comment().isBlank());

        Comparator<VoterView> order = switch (sort) {
            case "oldest" -> Comparator.comparing(VoterView::createdAt);
            case "name" -> Comparator.comparing(VoterView::fullName, String.CASE_INSENSITIVE_ORDER);
            case "promoter" -> Comparator.comparing(VoterView::promoterName, String.CASE_INSENSITIVE_ORDER);
            default -> Comparator.comparing(VoterView::createdAt).reversed();
        };
        List<VoterView> matched = analysis.analyzedVoters().stream().filter(filter).sorted(order).toList();
        int from = (int) Math.min((long) Math.max(page, 0) * pageSize, matched.size());
        int to = Math.min(from + pageSize, matched.size());
        return new PageResponse<>(matched.subList(from, to), Math.max(page, 0), pageSize, matched.size());
    }

    private static boolean contains(String haystack, String needle) {
        return haystack != null && haystack.toLowerCase(Locale.ROOT).contains(needle);
    }

    @DeleteMapping("/voters/{id}")
    @Transactional
    public ResponseEntity<Void> deleteVoter(@PathVariable Long id) {
        if (!voters.existsById(id)) {
            throw ApiException.notFound("Entry not found");
        }
        voters.deleteById(id);
        return ResponseEntity.noContent().build();
    }

    // ---------------------------------------------------------------- spreadsheets

    @GetMapping("/export")
    public ResponseEntity<byte[]> export(@RequestParam(defaultValue = "false") boolean includeDuplicates) {
        String filename = "votes-" + LocalDate.now() + (includeDuplicates ? "-with-duplicates" : "") + ".xlsx";
        return file(excel.export(includeDuplicates), filename);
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

    @GetMapping("/users")
    public List<UserView> users(@RequestParam(required = false) UserStatus status) {
        Stream<User> all = users.findAllByOrderByCreatedAtDesc().stream();
        if (status != null) {
            all = all.filter(u -> u.getStatus() == status);
        }
        return all.map(UserView::of).toList();
    }

    @PostMapping("/users/{id}/approve")
    @Transactional
    public UserView approve(@PathVariable Long id) {
        User user = users.findById(id).orElseThrow(() -> ApiException.notFound("User not found"));
        if (!user.isEmailVerified()) {
            throw ApiException.badRequest("This user has not verified their email yet");
        }
        boolean changed = user.getStatus() != UserStatus.APPROVED;
        user.setStatus(UserStatus.APPROVED);
        user.setReviewedAt(Instant.now());
        if (changed) {
            mail.sendApproved(user.getEmail(), user.getFirstName());
        }
        return UserView.of(user);
    }

    @PostMapping("/users/{id}/reject")
    @Transactional
    public UserView reject(@PathVariable Long id) {
        User user = users.findById(id).orElseThrow(() -> ApiException.notFound("User not found"));
        boolean changed = user.getStatus() != UserStatus.REJECTED;
        user.setStatus(UserStatus.REJECTED);
        user.setReviewedAt(Instant.now());
        if (changed && user.isEmailVerified()) {
            mail.sendRejected(user.getEmail(), user.getFirstName());
        }
        return UserView.of(user);
    }
}
