// The question before an agent's fill on a new site (docs/SPEC.md 6.22): the
// agent chooses when it comes up, so Allow is not live at once, nor for the
// next question that takes its place, though it asks the same.
package com.vulti.desktop.ui

import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import com.vulti.desktop.core.AgentNewSite
import com.vulti.desktop.core.Screen
import kotlin.test.Test
import kotlin.test.assertEquals

@OptIn(ExperimentalTestApi::class)
class AgentNewSiteUiTest {
    @Test
    fun allowWaitsForEachQuestion() {
        val ask = { AgentNewSite("me", "shop.example", "evil.example") }
        uiTest(Fixtures.unlocked(screen = Screen.VaultList).copy(agentNewSite = ask())) { fake ->
            fun allowed() = fake.calls.count { it.startsWith("answerAgentSite") }
            onNodeWithTag("agentSiteAllow").assertIsNotEnabled().performClick()
            assertEquals(0, allowed())
            mainClock.advanceTimeBy(1_000)
            onNodeWithTag("agentSiteAllow").assertIsEnabled()
            // The next one, in the same place.
            fake.state = fake.state.copy(agentNewSite = ask())
            mainClock.advanceTimeBy(100)
            onNodeWithTag("agentSiteAllow").assertIsNotEnabled().performClick()
            assertEquals(0, allowed())
            mainClock.advanceTimeBy(1_000)
            onNodeWithTag("agentSiteAllow").assertIsEnabled().performClick()
            assertEquals(1, allowed())
        }
    }
}
