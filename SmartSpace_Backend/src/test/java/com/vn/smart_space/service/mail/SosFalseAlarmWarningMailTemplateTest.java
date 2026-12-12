package com.vn.smart_space.service.mail;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.charset.StandardCharsets;
import java.util.Locale;

import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.context.support.ResourceBundleMessageSource;
import org.thymeleaf.context.Context;
import org.thymeleaf.spring6.SpringTemplateEngine;
import org.thymeleaf.templatemode.TemplateMode;
import org.thymeleaf.templateresolver.ClassLoaderTemplateResolver;

/** Kiểm tra render template mail/sos-false-alarm-warning và biến thể khóa trực tiếp của mail/account-locked. */
class SosFalseAlarmWarningMailTemplateTest {

    private static SpringTemplateEngine engine;
    private static ResourceBundleMessageSource messageSource;

    @BeforeAll
    static void setUp() {
        ClassLoaderTemplateResolver resolver = new ClassLoaderTemplateResolver();
        resolver.setPrefix("templates/");
        resolver.setSuffix(".html");
        resolver.setTemplateMode(TemplateMode.HTML);
        resolver.setCharacterEncoding(StandardCharsets.UTF_8.name());

        messageSource = new ResourceBundleMessageSource();
        messageSource.setBasenames("i18n/messages");
        messageSource.setDefaultEncoding(StandardCharsets.UTF_8.name());
        messageSource.setFallbackToSystemLocale(false);

        engine = new SpringTemplateEngine();
        engine.setTemplateResolver(resolver);
        engine.setTemplateEngineMessageSource(messageSource);
    }

    @Test
    void rendersVietnameseWarningWithNote() {
        Context ctx = new Context(Locale.forLanguageTag("vi"));
        ctx.setVariable("lang", "vi");
        ctx.setVariable("fullName", "Nguyễn Văn A");
        ctx.setVariable("falseAlarmCount", "3");
        ctx.setVariable("note", "Vui lòng không thử nghiệm nút SOS.");
        ctx.setVariable("logoUrl", null);
        ctx.setVariable("supportEmail", "support@smartspace.vn");
        ctx.setVariable("year", "2026");

        String html = engine.process("mail/sos-false-alarm-warning", ctx);

        assertTrue(html.contains("Xin chào Nguyễn Văn A,"));
        assertTrue(html.contains("3"));
        assertTrue(html.contains("Vui lòng không thử nghiệm nút SOS."));
        assertFalse(html.contains("??"), "Template references a missing i18n key");
    }

    @Test
    void rendersEnglishWarningWithoutNoteAndEscapesHtml() {
        Context ctx = new Context(Locale.ENGLISH);
        ctx.setVariable("lang", "en");
        ctx.setVariable("fullName", "<script>x</script>");
        ctx.setVariable("falseAlarmCount", "2");
        ctx.setVariable("note", null);
        ctx.setVariable("logoUrl", null);
        ctx.setVariable("supportEmail", null);
        ctx.setVariable("year", "2026");

        String html = engine.process("mail/sos-false-alarm-warning", ctx);

        assertTrue(html.contains("&lt;script&gt;x&lt;/script&gt;"));
        assertFalse(html.contains("<script>x</script>"));
        assertFalse(html.contains("??"), "Template references a missing i18n key");
    }

    @Test
    void rendersDirectLockAccountLockedTemplateWithoutBoardWording() {
        Locale vi = Locale.forLanguageTag("vi");
        Context ctx = new Context(vi);
        ctx.setVariable("lang", "vi");
        ctx.setVariable("fullName", "Trần Văn B");
        ctx.setVariable("reason", "Tái phạm báo động SOS nhầm sau cảnh báo.");
        ctx.setVariable("introText", messageSource.getMessage("mail.account.locked.sos_direct.intro", null, vi));
        ctx.setVariable("logoUrl", null);
        ctx.setVariable("supportEmail", null);
        ctx.setVariable("year", "2026");

        String html = engine.process("mail/account-locked", ctx);

        assertTrue(html.contains("khóa trực tiếp"));
        assertFalse(html.contains("Hội đồng quản trị SmartSpace đã quyết định"));
        assertFalse(html.contains("??"));
    }
}
