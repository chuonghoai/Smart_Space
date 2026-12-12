package com.vn.smart_space.model;

import java.time.LocalDateTime;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Index;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import lombok.experimental.FieldDefaults;

/** Lịch sử gửi email cảnh báo cho cư dân thường xuyên báo động SOS nhầm. */
@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Entity
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
@Table(name = "sos_false_alarm_warnings", indexes = {
        @Index(name = "idx_sos_warning_user_sent", columnList = "user_id, sent_at")
})
public class SosFalseAlarmWarning extends AbstractEntity {

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    User user;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "sent_by", nullable = false)
    User sentBy;

    @Column(name = "note", length = 1000)
    String note;

    @Column(name = "false_alarm_count_at_warning", nullable = false)
    Integer falseAlarmCountAtWarning;

    @Column(name = "sent_at", nullable = false)
    LocalDateTime sentAt;
}
