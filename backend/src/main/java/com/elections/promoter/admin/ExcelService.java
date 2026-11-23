package com.elections.promoter.admin;

import com.elections.promoter.admin.AdminDtos.ImportError;
import com.elections.promoter.admin.AdminDtos.ImportResult;
import com.elections.promoter.admin.AdminDtos.LeaderboardEntry;
import com.elections.promoter.admin.AdminDtos.VoterView;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.account.Promoter;
import com.elections.promoter.account.PromoterRepository;
import com.elections.promoter.voter.ContactMethod;
import com.elections.promoter.voter.FollowUp;
import com.elections.promoter.voter.FollowUpRepository;
import com.elections.promoter.voter.Majors;
import com.elections.promoter.voter.Outcome;
import com.elections.promoter.voter.Voter;
import com.elections.promoter.voter.VoterRepository;
import com.elections.promoter.voter.VoterSource;
import com.elections.promoter.voter.YearOfStudy;
import org.apache.poi.ss.usermodel.BorderStyle;
import org.apache.poi.ss.usermodel.Cell;
import org.apache.poi.ss.usermodel.CellStyle;
import org.apache.poi.ss.usermodel.DataFormatter;
import org.apache.poi.ss.usermodel.FillPatternType;
import org.apache.poi.ss.usermodel.Font;
import org.apache.poi.ss.usermodel.IndexedColors;
import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.ss.usermodel.Sheet;
import org.apache.poi.ss.usermodel.Workbook;
import org.apache.poi.ss.usermodel.WorkbookFactory;
import org.apache.poi.ss.util.CellRangeAddress;
import org.apache.poi.xssf.streaming.SXSSFWorkbook;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

@Service
public class ExcelService {

    private static final int MAX_IMPORT_ROWS = 10_000;
    private static final DateTimeFormatter DATE_FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm");

    private final VoterAnalysisService analysis;
    private final VoterRepository voters;
    private final PromoterRepository promoters;
    private final FollowUpRepository followUps;
    private final PhoneNormalizer phones;

    public ExcelService(VoterAnalysisService analysis, VoterRepository voters, PromoterRepository promoters,
                        FollowUpRepository followUps, PhoneNormalizer phones) {
        this.analysis = analysis;
        this.voters = voters;
        this.promoters = promoters;
        this.followUps = followUps;
        this.phones = phones;
    }

    // ------------------------------------------------------------------ export

    @Transactional(readOnly = true)
    public byte[] export() {
        List<VoterView> all = analysis.voterViews();
        List<LeaderboardEntry> board = VoterAnalysisService.leaderboard(all, promoters.findAllWithAccount());
        // Streaming workbook: only a window of rows is kept in memory, so large exports fit on small instances.
        SXSSFWorkbook wb = new SXSSFWorkbook(200);
        try (ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            CellStyle header = headerStyle(wb);

            Sheet votes = wb.createSheet("Votes");
            String[] cols = {"#", "Voter Name", "Phone", "Year of Study", "Major", "Brought By", "Promoter Email",
                    "Promoter Phone", "Source", "Added At", "Current Status", "Follow-ups", "Latest Note"};
            int[] widths = writeHeader(votes, header, cols);
            int r = 1;
            for (VoterView v : all) {
                writeRow(votes, r, widths, r, v.fullName(), v.phone(), v.yearOfStudy().getLabel(),
                        v.major() == null ? Majors.UNKNOWN_LABEL : v.major(), v.promoterName(), nz(v.promoterEmail()),
                        nz(v.promoterPhone()), v.source().name(), date(v.createdAt()),
                        VoterAnalysisService.outcomeLabel(v.latestOutcome() == null
                                ? VoterAnalysisService.NOT_FOLLOWED_UP : v.latestOutcome().name()),
                        v.followUpCount(), nz(v.latestNote()));
                r++;
            }
            finish(votes, widths, r);

            Map<Long, VoterView> byId = new HashMap<>();
            all.forEach(v -> byId.put(v.id(), v));
            Sheet fu = wb.createSheet("Follow-ups");
            String[] fuCols = {"Voter Name", "Voter Phone", "Date", "Method", "Outcome", "Note"};
            int[] fuWidths = writeHeader(fu, header, fuCols);
            int fr = 1;
            List<FollowUpRepository.Row> rows = new ArrayList<>(followUps.findAllRows());
            rows.sort(java.util.Comparator.comparing(FollowUpRepository.Row::voterId)
                    .thenComparing(FollowUpRepository.Row::date));
            for (FollowUpRepository.Row row : rows) {
                VoterView v = byId.get(row.voterId());
                if (v == null) continue;
                writeRow(fu, fr++, fuWidths, v.fullName(), v.phone(), date(row.date()),
                        label(row.method().name()), VoterAnalysisService.outcomeLabel(row.outcome().name()),
                        nz(row.note()));
            }
            finish(fu, fuWidths, fr);

            Sheet lb = wb.createSheet("Leaderboard");
            String[] lbCols = {"Rank", "Promoter", "Email", "Voters", "Confirmed", "Followed Up", "Declined"};
            int[] lbWidths = writeHeader(lb, header, lbCols);
            int lr = 1;
            for (LeaderboardEntry e : board) {
                writeRow(lb, lr++, lbWidths, e.rank(), e.name(), nz(e.email()), e.votes(), e.confirmed(),
                        e.followedUp(), e.declined());
            }
            finish(lb, lbWidths, lr);

            wb.write(out);
            return out.toByteArray();
        } catch (IOException e) {
            throw new IllegalStateException("Could not build spreadsheet", e);
        } finally {
            wb.dispose();
            try {
                wb.close();
            } catch (IOException ignored) {
                // nothing left to release
            }
        }
    }

    public byte[] template() {
        try (XSSFWorkbook wb = new XSSFWorkbook(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            Sheet s = wb.createSheet("Votes");
            String[] cols = {"Voter Name", "Phone", "Year of Study", "Major", "Comment", "Brought By", "Promoter Email"};
            int[] widths = writeHeader(s, headerStyle(wb), cols);
            writeRow(s, 1, widths, "Jane Doe", "+961 71 123 456", "Second", "Computer", "Very supportive",
                    "John Smith", "john@example.com");
            finish(s, widths, 2);
            wb.write(out);
            return out.toByteArray();
        } catch (IOException e) {
            throw new IllegalStateException("Could not build template", e);
        }
    }

    private static CellStyle headerStyle(Workbook wb) {
        CellStyle style = wb.createCellStyle();
        Font font = wb.createFont();
        font.setBold(true);
        font.setColor(IndexedColors.WHITE.getIndex());
        style.setFont(font);
        style.setFillForegroundColor(IndexedColors.INDIGO.getIndex());
        style.setFillPattern(FillPatternType.SOLID_FOREGROUND);
        style.setBorderBottom(BorderStyle.THIN);
        return style;
    }

    /** Writes the header row and returns the per-column width tracker (in characters). */
    private static int[] writeHeader(Sheet sheet, CellStyle style, String[] cols) {
        Row row = sheet.createRow(0);
        int[] widths = new int[cols.length];
        for (int i = 0; i < cols.length; i++) {
            Cell cell = row.createCell(i);
            cell.setCellValue(cols[i]);
            cell.setCellStyle(style);
            widths[i] = cols[i].length() + 2;
        }
        return widths;
    }

    private static void writeRow(Sheet sheet, int rowIndex, int[] widths, Object... values) {
        Row row = sheet.createRow(rowIndex);
        for (int i = 0; i < values.length; i++) {
            Cell cell = row.createCell(i);
            if (values[i] instanceof Number n) {
                cell.setCellValue(n.doubleValue());
            } else {
                cell.setCellValue(String.valueOf(values[i]));
            }
            widths[i] = Math.max(widths[i], String.valueOf(values[i]).length());
        }
    }

    /** Column widths come from the tracked text lengths: autoSizeColumn is far too slow for large sheets. */
    private static void finish(Sheet sheet, int[] widths, int rowCount) {
        sheet.createFreezePane(0, 1);
        if (rowCount > 1) {
            sheet.setAutoFilter(new CellRangeAddress(0, rowCount - 1, 0, widths.length - 1));
        }
        for (int i = 0; i < widths.length; i++) {
            sheet.setColumnWidth(i, Math.min(widths[i] + 3, 60) * 256);
        }
    }

    private static String date(java.time.Instant i) {
        return DATE_FMT.format(i.atZone(VoterAnalysisService.ZONE));
    }

    private static String label(String enumName) {
        String s = enumName.replace('_', ' ').toLowerCase(Locale.ROOT);
        return Character.toUpperCase(s.charAt(0)) + s.substring(1);
    }

    private static String nz(String s) {
        return s == null ? "" : s;
    }

    // ------------------------------------------------------------------ import

    private enum Col { NAME, PHONE, YEAR, MAJOR, COMMENT, PROMOTER_NAME, PROMOTER_EMAIL }

    @Transactional
    public ImportResult importFile(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw ApiException.badRequest("Please choose a file to upload");
        }
        String name = Optional.ofNullable(file.getOriginalFilename()).orElse("").toLowerCase(Locale.ROOT);
        if (!name.endsWith(".xlsx") && !name.endsWith(".xls")) {
            throw ApiException.badRequest("Only Excel files (.xlsx or .xls) are supported");
        }
        try (InputStream in = file.getInputStream(); Workbook wb = WorkbookFactory.create(in)) {
            return importSheet(wb.getSheetAt(0));
        } catch (IOException | RuntimeException e) {
            if (e instanceof ApiException api) {
                throw api;
            }
            throw ApiException.badRequest("Could not read the spreadsheet. Make sure it is a valid Excel file.");
        }
    }

    private ImportResult importSheet(Sheet sheet) {
        DataFormatter fmt = new DataFormatter(Locale.ROOT);
        int headerRowIdx = -1;
        Map<Col, Integer> cols = Map.of();
        for (int i = sheet.getFirstRowNum(); i <= Math.min(sheet.getLastRowNum(), sheet.getFirstRowNum() + 10); i++) {
            Row row = sheet.getRow(i);
            if (row == null) continue;
            Map<Col, Integer> found = detectColumns(row, fmt);
            if (found.containsKey(Col.NAME) && found.containsKey(Col.PHONE)) {
                headerRowIdx = i;
                cols = found;
                break;
            }
        }
        if (headerRowIdx < 0) {
            throw ApiException.badRequest("Could not find the header row. The sheet needs at least a 'Name' and a 'Phone' column.");
        }
        if (sheet.getLastRowNum() - headerRowIdx > MAX_IMPORT_ROWS) {
            throw ApiException.badRequest("Too many rows (max " + MAX_IMPORT_ROWS + " per upload)");
        }

        // Every voter must be brought by a promoter account: rows are matched by email, then by exact full name.
        Map<String, Promoter> byEmail = new HashMap<>();
        Map<String, Promoter> byName = new HashMap<>();
        for (Promoter p : promoters.findAllWithAccount()) {
            if (p.getEmail().endsWith(".invalid")) continue; // the "Unassigned imports" placeholder
            byEmail.put(p.getEmail().toLowerCase(Locale.ROOT), p);
            byName.putIfAbsent(nameKey(p.getFullName()), p);
        }
        Set<String> knownPhones = new HashSet<>();
        voters.findAll().forEach(v -> knownPhones.add(v.getPhoneNormalized()));

        List<Voter> toSave = new ArrayList<>();
        Map<Voter, String> comments = new HashMap<>();
        List<ImportError> errors = new ArrayList<>();
        int skipped = 0;
        int dupes = 0;
        for (int i = headerRowIdx + 1; i <= sheet.getLastRowNum(); i++) {
            Row row = sheet.getRow(i);
            String fullName = cell(row, cols.get(Col.NAME), fmt);
            String phone = PhoneNormalizer.toAsciiDigits(cell(row, cols.get(Col.PHONE), fmt));
            if (fullName.isEmpty() && phone.isEmpty()) {
                continue; // blank line
            }
            int excelRow = i + 1;
            if (fullName.isEmpty()) {
                skipped++;
                addError(errors, excelRow, "Missing name");
                continue;
            }
            if (!phones.isValid(phone)) {
                skipped++;
                addError(errors, excelRow, phone.isEmpty() ? "Missing phone number" : "Invalid phone number: " + phone);
                continue;
            }
            String promoterEmail = cell(row, cols.get(Col.PROMOTER_EMAIL), fmt).toLowerCase(Locale.ROOT);
            String promoterName = cell(row, cols.get(Col.PROMOTER_NAME), fmt);
            Promoter promoter = byEmail.get(promoterEmail);
            if (promoter == null && !promoterName.isEmpty()) {
                promoter = byName.get(nameKey(promoterName));
            }
            if (promoter == null) {
                skipped++;
                addError(errors, excelRow, promoterEmail.isEmpty() && promoterName.isEmpty()
                        ? "Missing promoter: fill in Brought By or Promoter Email"
                        : "No promoter account matches \"" + (promoterEmail.isEmpty() ? promoterName : promoterEmail) + "\"");
                continue;
            }
            Voter v = new Voter();
            v.setFullName(truncate(fullName, 160));
            v.setPhone(truncate(phone, 32));
            v.setPhoneNormalized(phones.normalize(phone));
            v.setYearOfStudy(YearOfStudy.parse(cell(row, cols.get(Col.YEAR), fmt)));
            v.setMajor(cell(row, cols.get(Col.MAJOR), fmt));
            v.setSource(VoterSource.IMPORT);
            v.setPromoter(promoter);
            String comment = cell(row, cols.get(Col.COMMENT), fmt);
            // Each person can only be recorded once: skip numbers already in the database or earlier in this file.
            if (!knownPhones.add(v.getPhoneNormalized())) {
                dupes++;
                addError(errors, excelRow, "Already approached: " + phone + " is already recorded");
                continue;
            }
            toSave.add(v);
            if (!comment.isEmpty()) {
                comments.put(v, truncate(comment, 2000));
            }
        }
        try {
            voters.saveAllAndFlush(toSave);
            // A comment on the sheet becomes the voter's first follow-up, written by the promoter who brought them.
            List<FollowUp> notes = new ArrayList<>();
            comments.forEach((v, c) -> notes.add(new FollowUp(v, v.getPromoter().getAccount(), ContactMethod.IN_PERSON,
                    Outcome.CONFIRMED, c)));
            followUps.saveAll(notes);
        } catch (DataIntegrityViolationException e) {
            // A promoter added one of these numbers while the file was being imported; nothing was saved.
            throw new ApiException(HttpStatus.CONFLICT, "ALREADY_APPROACHED",
                    "Some of these people were just added by a promoter. Nothing was imported; please upload the file again.");
        }
        return new ImportResult(toSave.size(), skipped, dupes, errors);
    }

    private static Map<Col, Integer> detectColumns(Row row, DataFormatter fmt) {
        Map<Col, Integer> found = new HashMap<>();
        for (Cell c : row) {
            String h = fmt.formatCellValue(c).trim().toLowerCase(Locale.ROOT);
            if (h.isEmpty()) continue;
            int idx = c.getColumnIndex();
            boolean aboutPromoter = h.contains("promoter") || h.contains("brought") || h.contains("responsible")
                    || h.contains("referr") || h.contains("by");
            Col col = null;
            if (h.contains("email") || h.contains("e-mail")) {
                col = Col.PROMOTER_EMAIL;
            } else if (aboutPromoter && (h.contains("phone") || h.contains("mobile"))) {
                col = null; // promoter phone is informational only
            } else if (aboutPromoter) {
                col = Col.PROMOTER_NAME;
            } else if (h.contains("phone") || h.contains("mobile") || h.contains("number") || h.equals("tel")) {
                col = Col.PHONE;
            } else if (h.contains("name")) {
                col = Col.NAME;
            } else if (h.contains("year")) {
                col = Col.YEAR;
            } else if (h.contains("major") || h.contains("department") || h.contains("field")) {
                col = Col.MAJOR;
            } else if (h.contains("comment") || h.contains("note") || h.contains("remark")) {
                col = Col.COMMENT;
            }
            if (col != null) {
                found.putIfAbsent(col, idx);
            }
        }
        return found;
    }

    private static String cell(Row row, Integer idx, DataFormatter fmt) {
        if (row == null || idx == null) return "";
        Cell c = row.getCell(idx);
        return c == null ? "" : fmt.formatCellValue(c).trim();
    }

    private static String nameKey(String name) {
        return name.trim().toLowerCase(Locale.ROOT).replaceAll("\\s+", " ");
    }

    private static String truncate(String s, int max) {
        return s.length() <= max ? s : s.substring(0, max);
    }

    private static void addError(List<ImportError> errors, int row, String reason) {
        if (errors.size() < 100) {
            errors.add(new ImportError(row, reason));
        }
    }
}
