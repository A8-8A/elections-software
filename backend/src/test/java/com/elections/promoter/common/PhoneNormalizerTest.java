package com.elections.promoter.common;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class PhoneNormalizerTest {

    private final PhoneNormalizer normalizer = new PhoneNormalizer("961");

    @Test
    void sameNumberWrittenDifferentlyNormalizesToSameValue() {
        assertThat(normalizer.normalize("+961 3 123 456")).isEqualTo("3123456");
        assertThat(normalizer.normalize("00961-3-123456")).isEqualTo("3123456");
        assertThat(normalizer.normalize("03/123456")).isEqualTo("3123456");
        assertThat(normalizer.normalize("71 123 456")).isEqualTo("71123456");
        assertThat(normalizer.normalize("+96171123456")).isEqualTo("71123456");
    }

    @Test
    void shortNumbersStartingWithCountryCodeAreKept() {
        assertThat(normalizer.normalize("961234")).isEqualTo("961234");
    }

    @Test
    void arabicAndPersianDigitsAreTreatedLikeAscii() {
        assertThat(PhoneNormalizer.toAsciiDigits("٠٣ ١٢٣ ٤٥٦")).isEqualTo("03 123 456");
        assertThat(PhoneNormalizer.toAsciiDigits("۷۱۱۲۳۴۵۶")).isEqualTo("71123456");
        assertThat(normalizer.normalize("٠٣ ١٢٣ ٤٥٦")).isEqualTo(normalizer.normalize("+961 3 123 456"));
        assertThat(normalizer.isValid("٧١ ١٢٣ ٤٥٦")).isTrue();
        assertThat(normalizer.isValid("٧١٢")).isFalse();
    }

    @Test
    void validation() {
        assertThat(normalizer.isValid("+961 71 123 456")).isTrue();
        assertThat(normalizer.isValid("(03) 123-456")).isTrue();
        assertThat(normalizer.isValid("123")).isFalse();
        assertThat(normalizer.isValid("call me maybe")).isFalse();
        assertThat(normalizer.isValid("1234567890123456")).isFalse();
    }
}
