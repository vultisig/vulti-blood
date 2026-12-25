## From agent_net (the whole vulti-agent program), 2026-12-25
The remote agent's 13 tools in blood/helpers/agent follow Vulti 336499a; the original at 3f6bfc16 changed some replies and arguments
(`git -C /Users/dev/Dev/Vulti/vulti diff 336499a 3f6bfc16 -- desktop/src/main/kotlin/com/vulti/desktop/agent`). Seen in agentnet-compare:
1. vulti_edit's reply (`editReply`): names what changed, the login as it was before, "gives the change", ", while the owner allows this login".
2. vulti_cancel's reply: the texts for "edit" and "note".
Read in the diff, not seen in a run: vulti_note refuses a non-text add/replace/was ("add is text"); batch replies leave out the closing sentence when none was done.
agent_net needs no other change; `Waiting.id` being private is worked around.
