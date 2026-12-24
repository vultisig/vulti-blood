package com.vulti.desktop.core
import com.vulti.engine.*
class JmdnsHubFinder : HubFinder
class JmdnsAdvertiser : Advertiser
class JmdnsSyncAdvertiser : SyncAdvertiser
class JmdnsSyncBrowser : SyncBrowser
class DesktopStore(a: Any) { fun inboxIds(): Set<String> = Core("inbox").toSet() }
