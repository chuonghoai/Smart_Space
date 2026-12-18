package com.vn.smart_space.model;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;

class ConversationPreviewTruncationTest {

    @Test
    void returnsNullAndShortStringsUnchanged() {
        assertNull(Conversation.truncateLastMessagePreview(null));
        assertEquals("Xin chào", Conversation.truncateLastMessagePreview("Xin chào"));

        String exact255 = "a".repeat(255);
        assertEquals(exact255, Conversation.truncateLastMessagePreview(exact255));
    }

    @Test
    void truncatesLongVietnameseTextToMax255CharsWithEllipsis() {
        String longText = "Phản ánh sự cố đường ngập nước nghiêm trọng tại khu vực ngã tư Thủ Đức. ".repeat(20);
        assertTrue(longText.length() > 1000);

        String preview = Conversation.truncateLastMessagePreview(longText);

        assertEquals(255, preview.length());
        assertTrue(preview.endsWith("..."));
        assertTrue(preview.startsWith("Phản ánh sự cố"));
    }

    @Test
    void neverSplitsEmojiSurrogatePairAcrossTruncationBoundary() {
        // Place a 2-char supplementary emoji (U+1F680) across indices 251 and 252 (limit = 252)
        String straddling = "a".repeat(251) + "🚀" + "b".repeat(50);

        String preview = Conversation.truncateLastMessagePreview(straddling);

        assertTrue(preview.length() <= Conversation.MAX_LAST_MESSAGE_LENGTH);
        assertEquals(254, preview.length());
        assertTrue(preview.endsWith("..."));
        assertFalse(Character.isHighSurrogate(preview.charAt(preview.length() - 4)));
        assertEquals("a".repeat(251) + "...", preview);
    }

    @Test
    void preservesEmojiWhenPairFitsBeforeLimit() {
        String fitting = "a".repeat(250) + "🚀" + "b".repeat(2000);

        String preview = Conversation.truncateLastMessagePreview(fitting);

        assertEquals(255, preview.length());
        assertTrue(preview.endsWith("..."));
        assertTrue(preview.contains("🚀"));
    }
}
