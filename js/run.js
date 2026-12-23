// Test sample for a code scanning experiment. Not used by anything.
const http = require("http");
const { exec } = require("child_process");
http.createServer((req, res) => {
  const name = new URL(req.url, "http://localhost").searchParams.get("name");
  exec("echo " + name, (err, out) => res.end(out));
});
