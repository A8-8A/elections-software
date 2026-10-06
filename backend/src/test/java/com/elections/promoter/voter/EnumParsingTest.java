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
    void parsesMajors() {
        assertThat(Major.parse("Mechatronics Engineering")).isEqualTo(Major.MECHATRONICS);
        assertThat(Major.parse("mechanical")).isEqualTo(Major.MECHANICAL);
        assertThat(Major.parse("Computer")).isEqualTo(Major.COMPUTER);
        assertThat(Major.parse("Electrical")).isEqualTo(Major.ELECTRICAL);
        assertThat(Major.parse("Petroleum")).isEqualTo(Major.PETROLEUM);
        assertThat(Major.parse("chemical eng")).isEqualTo(Major.CHEMICAL);
        assertThat(Major.parse("industrial")).isEqualTo(Major.INDUSTRIAL);
        assertThat(Major.parse("Biology")).isEqualTo(Major.UNKNOWN);
    }
}
