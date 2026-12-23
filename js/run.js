// Test sample for a code scanning experiment. Not used by anything.
const http = require("http");
http.createServer((req, res) => {
  const name = new URL(req.url, "http://localhost").searchParams.get("name");
  res.end("ok");
});
