package com.offerflow;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;

class SetupSmokeTest {
    @Test
    void jdk25AndJUnit5Work() {
        assertEquals(25, Runtime.version().feature());
    }
}