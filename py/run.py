# Test sample for a code scanning experiment. Not used by anything.
import os
from flask import Flask, request

app = Flask(__name__)


@app.route("/")
def index():
    return str(os.system("echo " + request.args.get("name", "")))
