#!/bin/sh
# The original vulti-agent built by build.sh; VB_AGENTNET_KT is its folder.
# Without a UTF-8 locale Java writes "?" for the "…" of its own messages.
[ "$(uname -s)" = Darwin ] || export LC_ALL=C.UTF-8
exec "${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}/bin/java" -Xmx256m -Djna.library.path="$VB_AGENTNET_KT" \
  -cp "$VB_AGENTNET_KT/agent.jar:$VB_AGENTNET_KT/jna.jar:$VB_AGENTNET_KT/res" com.vulti.desktop.agent.AgentMainKt "$@"
