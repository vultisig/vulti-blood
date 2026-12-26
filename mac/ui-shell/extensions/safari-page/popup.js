const said = document.getElementById("said");
browser.runtime.sendMessage({ type: "probe" })
  .then((r) => { said.textContent = "Answer: " + (r && r.ok ? "yes" : "no, " + ((r && r.error) || "nothing came back")); })
  .catch((e) => { said.textContent = "No native side: " + e.message; });
