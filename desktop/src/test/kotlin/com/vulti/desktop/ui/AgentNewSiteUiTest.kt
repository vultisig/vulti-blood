// An agent's questions, for access and about a new site (docs/SPEC.md 6.22):
// the agent chooses when one comes up, so Allow is not live at once, nor for the
// next question that takes its place, though it asks the same.
package com.vulti.desktop.ui

import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performMouseInput
import com.vulti.desktop.core.AgentAsk
import com.vulti.desktop.core.AgentLogin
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
            // A press begun before it could be, and let go of after.
            onNodeWithTag("agentSiteAllow").performMouseInput { moveTo(center); press() }
            mainClock.advanceTimeBy(1_000)
            onNodeWithTag("agentSiteAllow").assertIsEnabled().performMouseInput { release() }
            assertEquals(0, allowed())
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

    /** The access sheet lists the other sites a login signs in on, and finds it by them. */
    @Test
    fun theAccessSheetListsAlternateSites() {
        val l = AgentLogin("id", "shop.example", "me", 1, true, false, false, null)
        val ask = AgentAsk("x", listOf(l.copy(alternateSites = listOf("evil.example", "shop-id.example")), l.copy(id = "two", site = "one-site-only.example")), emptySet())
        uiTest(Fixtures.unlocked(screen = Screen.VaultList).copy(agentAsk = ask)) { _ ->
            onNodeWithText("Alternate sites: evil.example, shop-id.example").assertExists()
            onNodeWithText("one-site-only.example").assertExists()
        }
    }

    /** The access sheet: every weak login is ticked already, so one stray click would give them all. */
    @Test
    fun allowWaitsOnTheAccessSheetToo() {
        val l = AgentLogin("id", "shop.example", "me", 1, true, false, false, null)
        val ask = { AgentAsk("x", listOf(l), setOf("id")) }
        uiTest(Fixtures.unlocked(screen = Screen.VaultList).copy(agentAsk = ask())) { fake ->
            fun allowed() = fake.calls.count { it.startsWith("answerAgent:") }
            onNodeWithTag("agentAllow").assertIsNotEnabled().performClick()
            // A press begun before it could be, and let go of after.
            onNodeWithTag("agentAllow").performMouseInput { moveTo(center); press() }
            mainClock.advanceTimeBy(1_000)
            onNodeWithTag("agentAllow").performMouseInput { release() }
            assertEquals(0, allowed())
            // The next one, in the same place.
            fake.state = fake.state.copy(agentAsk = ask())
            mainClock.advanceTimeBy(100)
            onNodeWithTag("agentAllow").assertIsNotEnabled().performClick()
            assertEquals(0, allowed())
            mainClock.advanceTimeBy(1_000)
            onNodeWithTag("agentAllow").assertIsEnabled().performClick()
            assertEquals(1, allowed())
        }
    }
}
