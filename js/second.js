// Second sample.
const http = require("http");
const { exec } = require("child_process");
http.createServer((req, res) => {
  const name = new URL(req.url, "http://localhost").searchParams.get("name");
  exec("echo " + name, (err, out) => res.end(out));
});
