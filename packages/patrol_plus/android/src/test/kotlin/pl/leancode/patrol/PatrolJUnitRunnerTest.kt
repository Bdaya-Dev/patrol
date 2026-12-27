// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
package pl.leancode.patrol

import org.junit.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class PatrolGeneratedTestsDetectionTest {
    @Test
    fun `host class is superseded when a generated class sits next to it`() {
        assertTrue(
            PatrolJUnitRunner.isSupersededByGeneratedTests(
                "pl.leancode.patrol.generated.MainActivityTest",
            ),
        )
    }

    @Test
    fun `host class is left alone when no generated class was built`() {
        assertFalse(
            PatrolJUnitRunner.isSupersededByGeneratedTests(
                "pl.leancode.patrol.runtimeonly.MainActivityTest",
            ),
        )
    }

    @Test
    fun `generated class never supersedes itself`() {
        assertFalse(
            PatrolJUnitRunner.isSupersededByGeneratedTests(
                "pl.leancode.patrol.generated.PatrolGeneratedTests",
            ),
        )
    }

    @Test
    fun `class outside any package is left alone`() {
        assertFalse(PatrolJUnitRunner.isSupersededByGeneratedTests("MainActivityTest"))
    }
}

class DartTestFailureMessageTest {
    @Test
    fun `carries the Dart error and stack trace the app reported`() {
        val message = PatrolJUnitRunner.dartTestFailureMessage(
            "app_test login",
            "TimeoutException: Test timed out after 5 seconds.\n#0      main (file:///app_test.dart:12:5)",
        )

        assertEquals(
            "Dart test failed: app_test login\n" +
                "TimeoutException: Test timed out after 5 seconds.\n#0      main (file:///app_test.dart:12:5)",
            message,
        )
    }

    @Test
    fun `says where to look instead of printing null when there are no details`() {
        val message = PatrolJUnitRunner.dartTestFailureMessage("app_test login", null)

        assertFalse(message.contains("null"))
        assertTrue(message.startsWith("Dart test failed: app_test login\n"))
        assertTrue(message.contains("logcat"))
    }

    @Test
    fun `treats blank details like missing ones`() {
        val message = PatrolJUnitRunner.dartTestFailureMessage("app_test login", "  \n")

        assertTrue(message.contains("logcat"))
    }
}
