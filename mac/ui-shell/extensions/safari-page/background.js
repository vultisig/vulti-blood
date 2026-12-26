browser.runtime.onMessage.addListener((m) => browser.runtime.sendNativeMessage("application.id", m));
