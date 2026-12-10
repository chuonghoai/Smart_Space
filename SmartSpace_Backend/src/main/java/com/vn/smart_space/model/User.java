package com.vn.smart_space.model;

import java.time.LocalDate;

import com.fasterxml.jackson.annotation.JsonIgnore;
import com.vn.smart_space.consts.EGender;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Index;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import lombok.experimental.FieldDefaults;

@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Entity
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
@Table(name = "users", uniqueConstraints = {
        @UniqueConstraint(columnNames = {"email", "role"})
}, indexes = {
        @Index(name = "idx_users_role_created_at", columnList = "role, created_at")
})
public class User extends AbstractEntity {

    @Column(name = "full_name")
    String fullName;

    @Column(name = "date_of_birth")
    LocalDate dateOfBirth;

    @Column(name = "phone")
    String phone;

    @Column(name = "email")
    String email;

    @JsonIgnore
    @Column(name = "password")
    String password;

    @Enumerated(EnumType.STRING)
    @Column(name = "gender")
    EGender gender;

    @Enumerated(EnumType.STRING)
    @Column(name = "role")
    ERole role;

    @Enumerated(EnumType.STRING)
    @Column(name = "status")
    EUserStatus status;

    @Column(name = "avatar_url")
    String avatarUrl;

    @Column(name = "language")
    @Builder.Default
    String language = "vi";

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "position_id")
    Position position;

    @Column(name = "base_latitude")
    Double baseLatitude;

    @Column(name = "base_longitude")
    Double baseLongitude;

    @Column(name = "base_address", length = 255)
    String baseAddress;

}
