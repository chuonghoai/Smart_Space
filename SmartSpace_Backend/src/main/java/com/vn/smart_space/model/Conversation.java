package com.vn.smart_space.model;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

import com.vn.smart_space.consts.EConversationType;
import com.vn.smart_space.consts.EMessageType;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "conversations")
@NoArgsConstructor
@AllArgsConstructor
@Getter
@Setter
@Builder
public class Conversation {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private String id;

    private String name;

    private String conversationAvatar;

    @Enumerated(EnumType.STRING)
    private EConversationType conversationType;

    @Column(name = "participant_hash", unique = true)
    private String participantHash;

    @Column(name = "is_anonymous")
    @Builder.Default
    private Boolean isAnonymous = false;

    private LocalDateTime createdAt;

    public static final int MAX_LAST_MESSAGE_LENGTH = 255;

    private String lastMessageId;

    @Column(name = "last_message_content", length = MAX_LAST_MESSAGE_LENGTH)
    private String lastMessageContent;

    @Enumerated(EnumType.STRING)
    private EMessageType lastMessageType;

    private LocalDateTime lastMessageTime;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "report_id")
    private Report report;

    @OneToMany(mappedBy = "conversation", fetch = FetchType.LAZY)
    @Builder.Default
    private List<Report> reports = new ArrayList<>();

    // Relationship
    @OneToMany(mappedBy = "conversation", cascade = CascadeType.ALL, fetch = FetchType.LAZY)
    @Builder.Default
    private List<ConversationParticipant> participants = new ArrayList<>();

    @OneToMany(mappedBy = "conversation", cascade = CascadeType.ALL, fetch = FetchType.LAZY)
    @Builder.Default
    private List<ChatMessage> messages = new ArrayList<>();

    // Helpers
    public void addParticipants(User user) {
        participants.add(ConversationParticipant.builder()
                .conversation(this)
                .user(user)
                .build());
    }

    public static String truncateLastMessagePreview(String content) {
        if (content == null || content.length() <= MAX_LAST_MESSAGE_LENGTH) {
            return content;
        }
        int limit = MAX_LAST_MESSAGE_LENGTH - 3;
        if (limit > 0 && Character.isHighSurrogate(content.charAt(limit - 1))) {
            limit--;
        }
        return content.substring(0, limit) + "...";
    }
}
