package com.vn.smart_space;

import com.vn.smart_space.configuration.ReportDeadlineSyncInitializer;
import com.vn.smart_space.consts.EReportStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.model.Conversation;
import com.vn.smart_space.model.Report;
import com.vn.smart_space.repository.ConversationRepository;
import com.vn.smart_space.repository.ReportRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Locale;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
class SmartSpaceApplicationTests {

	@Autowired
	private ConversationRepository conversationRepository;

	@Autowired
	private ReportRepository reportRepository;

	@Autowired
	private ReportDeadlineSyncInitializer deadlineSyncInitializer;

	// Test Case ID: SMP-231
	// Description: Kiểm tra Spring Boot application context khởi động thành công (hàm rỗng không có assertion nghiệp vụ bổ sung, phụ thuộc MySQL và Redis).
	@Test
	void contextLoads() {
	}

	// Test Case ID: SMP-232
	// Description: Kiểm tra conversationRepository.findAllByUserIdAndQuery("u1", "nhân", PageRequest(0,10)) trả về đúng hội thoại khớp từ khóa/vai trò và không khớp từ khóa vô nghĩa.
	@Test
	@Transactional(readOnly = true)
	void testSearchConversation() {
		String userId = "u1";
		String query = "nhân";
		Page<Conversation> page = conversationRepository.findAllByUserIdAndQuery(userId, query, PageRequest.of(0, 10));
		assertNotNull(page, "Result page must not be null");
		assertNotNull(page.getContent(), "Result content must not be null");
		assertTrue(page.getContent().size() <= 10, "Page size must not exceed requested limit");
		assertTrue(page.getTotalElements() >= page.getContent().size(), "Total elements must be >= page content size");

		String lowerQuery = query.toLowerCase(Locale.ROOT);
		for (Conversation conv : page.getContent()) {
			assertTrue(
					conv.getParticipants().stream()
							.anyMatch(p -> p.getUser() != null && userId.equals(p.getUser().getId())),
					"Conversation " + conv.getId() + " must include target user " + userId);

			boolean hasContentOrReport = conv.getReport() != null
					|| (conv.getReports() != null && !conv.getReports().isEmpty())
					|| conv.getLastMessageContent() != null
					|| conv.getLastMessageTime() != null;
			assertTrue(hasContentOrReport, "Conversation " + conv.getId() + " must have report or message activity");

			boolean matchesQuery = (conv.getName() != null && conv.getName().toLowerCase(Locale.ROOT).contains(lowerQuery))
					|| (conv.getLastMessageContent() != null && conv.getLastMessageContent().toLowerCase(Locale.ROOT).contains(lowerQuery))
					|| (conv.getReport() != null && conv.getReport().getTitle() != null
							&& conv.getReport().getTitle().toLowerCase(Locale.ROOT).contains(lowerQuery))
					|| (conv.getReports() != null && conv.getReports().stream()
							.anyMatch(r -> r.getTitle() != null && r.getTitle().toLowerCase(Locale.ROOT).contains(lowerQuery)))
					|| conv.getParticipants().stream()
							.filter(p -> p.getUser() != null && !userId.equals(p.getUser().getId()))
							.anyMatch(p -> {
								var partner = p.getUser();
								return (partner.getFullName() != null && partner.getFullName().toLowerCase(Locale.ROOT).contains(lowerQuery))
										|| (partner.getPhone() != null && partner.getPhone().toLowerCase(Locale.ROOT).contains(lowerQuery))
										|| (partner.getEmail() != null && partner.getEmail().toLowerCase(Locale.ROOT).contains(lowerQuery))
										|| (partner.getPosition() != null && partner.getPosition().getName() != null
												&& partner.getPosition().getName().toLowerCase(Locale.ROOT).contains(lowerQuery))
										|| partner.getRole() == ERole.staff;
							});
			assertTrue(matchesQuery, "Conversation " + conv.getId() + " did not match query '" + query + "'");
		}

		Page<Conversation> emptyPage = conversationRepository.findAllByUserIdAndQuery(
				userId, "__no_match_smp232_keyword__", PageRequest.of(0, 10));
		assertNotNull(emptyPage);
		assertEquals(0, emptyPage.getTotalElements(), "Unmatched keyword must return 0 conversations");
		assertTrue(emptyPage.getContent().isEmpty(), "Unmatched keyword content must be empty");
	}

	// Test Case ID: SMP-233
	// Description: Gọi syncMissingDeadlines() cập nhật DB thật rồi kiểm tra bộ lọc overdue trên Repository cho Admin, Client và Staff (phụ thuộc dữ liệu DB có sẵn).
	@Test
	void overdueFilterIncludesProcessingAndLateCompletedReportsAfterDbSync() {
		deadlineSyncInitializer.syncMissingDeadlines();
		assertEquals(0, reportRepository.findByDeadlineIsNullAndStatusNot(EReportStatus.rejected).size());

		LocalDateTime now = LocalDateTime.now();
		Page<Report> adminOverdue = reportRepository.findAllFiltered(
				null, null, false, true, now, null, null, null, null, null, PageRequest.of(0, 100));
		assertTrue(adminOverdue.getTotalElements() > 0, "Expected synced DB to return overdue reports");
		assertTrue(
				adminOverdue.getContent().stream().anyMatch(r -> r.getStatus() == EReportStatus.processing),
				"Expected overdue filter to include active processing overdue reports");
		assertTrue(
				adminOverdue.getContent().stream().anyMatch(r -> r.getStatus() == EReportStatus.processed),
				"Expected overdue filter to include late-completed processed reports");

		String sampleOwnerId = adminOverdue.getContent().stream()
				.filter(r -> r.getUser() != null)
				.map(r -> r.getUser().getId())
				.findFirst()
				.orElse(null);
		if (sampleOwnerId != null) {
			Page<Report> clientOverdue = reportRepository.findMyReports(
					sampleOwnerId, null, null, false, true, now, null, null, null, PageRequest.of(0, 50));
			assertTrue(clientOverdue.getTotalElements() > 0, "Expected client overdue filter to return results");
		}

		String sampleStaffId = adminOverdue.getContent().stream()
				.filter(r -> r.getAssignedStaff() != null)
				.map(r -> r.getAssignedStaff().getId())
				.findFirst()
				.orElse(null);
		if (sampleStaffId != null) {
			List<Report> staffOverdue = reportRepository.findStaffAssignedFiltered(
					sampleStaffId,
					List.of(EReportStatus.processing, EReportStatus.processed),
					false,
					true,
					now,
					PageRequest.of(0, 50));
			assertFalse(staffOverdue.isEmpty(), "Expected staff overdue filter to return results");
		}
	}

}
