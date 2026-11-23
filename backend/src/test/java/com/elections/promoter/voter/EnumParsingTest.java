package com.elections.promoter.voter;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class EnumParsingTest {

    @Test
    void parsesYears() {
        assertThat(YearOfStudy.parse("2")).isEqualTo(YearOfStudy.SECOND);
        assertThat(YearOfStudy.parse("3rd")).isEqualTo(YearOfStudy.THIRD);
        assertThat(YearOfStudy.parse("Fifth")).isEqualTo(YearOfStudy.FIFTH);
        assertThat(YearOfStudy.parse("year 1")).isEqualTo(YearOfStudy.FIRST);
        assertThat(YearOfStudy.parse("")).isEqualTo(YearOfStudy.UNKNOWN);
        assertThat(YearOfStudy.parse("9")).isEqualTo(YearOfStudy.UNKNOWN);
    }

    @Test
    void majorIsFreeTextButTidied() {
        assertThat(Majors.clean("  Computer   Engineering ")).isEqualTo("Computer Engineering");
        assertThat(Majors.clean("Biology")).isEqualTo("Biology");
        assertThat(Majors.clean("")).isNull();
        assertThat(Majors.clean("unknown")).isNull();
        assertThat(Majors.clean(null)).isNull();
        assertThat(Majors.clean("x".repeat(100))).hasSize(Majors.MAX_LENGTH);
        assertThat(Majors.key(" COMPUTER  engineering")).isEqualTo(Majors.key("computer engineering"));
        assertThat(Majors.key(null)).isEmpty();
    }
}
