package com.elections.promoter.admin;

import com.elections.promoter.admin.AdminDtos.ImportError;
import com.elections.promoter.admin.AdminDtos.ImportResult;
import com.elections.promoter.admin.AdminDtos.LeaderboardEntry;
import com.elections.promoter.admin.AdminDtos.VoterView;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.user.User;
import com.elections.promoter.user.UserRepository;
import com.elections.promoter.voter.Major;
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
    private final UserRepository users;
    private final PhoneNormalizer phones;

    public ExcelService(VoterAnalysisService analysis, VoterRepository voters, UserRepository users,
                        PhoneNormalizer phones) {
        this.analysis = analysis;
        this.voters = voters;
        this.users = users;
        this.phones = phones;
    }

    // ------------------------------------------------------------------ export

    @Transactional(readOnly = true)
    public byte[] export(boolean includeDuplicates) {
        List<VoterView> all = analysis.analyzedVoters();
        List<LeaderboardEntry> board = VoterAnalysisService.leaderboard(all, users.findAll());
        // Streaming workbook: only a window of rows is kept in memory, so large exports fit on small instances.
        SXSSFWorkbook wb = new SXSSFWorkbook(200);
        try (ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            CellStyle header = headerStyle(wb);

            Sheet votes = wb.createSheet("Votes");
            String[] cols = {"#", "Voter Name", "Phone", "Year of Study", "Major", "Comment", "Brought By",
                    "Promoter Email", "Promoter Phone", "Source", "Added At", "Status", "Original Promoter"};
            int[] widths = writeHeader(votes, header, cols);
            int r = 1;
            for (VoterView v : all) {
                if (v.duplicate() && !includeDuplicates) {
                    continue;
                }
                writeRow(votes, r, widths, r, v.fullName(), v.phone(), v.yearOfStudy().getLabel(), v.major().getLabel(),
                        nz(v.comment()), v.promoterName(), nz(v.promoterEmail()), nz(v.promoterPhone()),
                        v.source().name(), DATE_FMT.format(v.createdAt().atZone(VoterAnalysisService.ZONE)),
                        v.duplicate() ? "Duplicate" : "Counted", nz(v.originalPromoterName()));
                r++;
            }
            finish(votes, widths, r);

            Sheet lb = wb.createSheet("Leaderboard");
            String[] lbCols = {"Rank", "Promoter", "Email", "Counted Votes", "Duplicates", "Total Submitted"};
            int[] lbWidths = writeHeader(lb, header, lbCols);
            int lr = 1;
            for (LeaderboardEntry e : board) {
                writeRow(lb, lr++, lbWidths, e.rank(), e.name(), nz(e.email()), e.votes(), e.duplicates(), e.totalSubmitted());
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

        Map<String, User> usersByEmail = new HashMap<>();
        Map<String, User> usersByName = new HashMap<>();
        for (User u : users.findAll()) {
            usersByEmail.put(u.getEmail().toLowerCase(Locale.ROOT), u);
            usersByName.putIfAbsent(u.getFullName().toLowerCase(Locale.ROOT).replaceAll("\\s+", " "), u);
        }
        Set<String> knownPhones = new HashSet<>();
        voters.findAll().forEach(v -> knownPhones.add(v.getPhoneNormalized()));

        List<Voter> toSave = new ArrayList<>();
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
            Voter v = new Voter();
            v.setFullName(truncate(fullName, 160));
            v.setPhone(truncate(phone, 32));
            v.setPhoneNormalized(phones.normalize(phone));
            v.setYearOfStudy(YearOfStudy.parse(cell(row, cols.get(Col.YEAR), fmt)));
            v.setMajor(Major.parse(cell(row, cols.get(Col.MAJOR), fmt)));
            String comment = cell(row, cols.get(Col.COMMENT), fmt);
            v.setComment(comment.isEmpty() ? null : truncate(comment, 2000));
            v.setSource(VoterSource.IMPORT);

            String promoterEmail = cell(row, cols.get(Col.PROMOTER_EMAIL), fmt).toLowerCase(Locale.ROOT);
            String promoterName = cell(row, cols.get(Col.PROMOTER_NAME), fmt);
            User promoter = usersByEmail.get(promoterEmail);
            if (promoter == null && !promoterName.isEmpty()) {
                promoter = usersByName.get(promoterName.toLowerCase(Locale.ROOT).replaceAll("\\s+", " "));
            }
            v.setPromoter(promoter);
            if (promoter == null && !promoterName.isEmpty()) {
                v.setPromoterLabel(truncate(promoterName, 160));
            }
            // Each person can only be recorded once: skip numbers already in the database or earlier in this file.
            if (!knownPhones.add(v.getPhoneNormalized())) {
                dupes++;
                addError(errors, excelRow, "Already approached: " + phone + " is already recorded");
                continue;
            }
            toSave.add(v);
        }
        try {
            voters.saveAllAndFlush(toSave);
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

    private static String truncate(String s, int max) {
        return s.length() <= max ? s : s.substring(0, max);
    }

    private static void addError(List<ImportError> errors, int row, String reason) {
        if (errors.size() < 100) {
            errors.add(new ImportError(row, reason));
        }
    }
}
