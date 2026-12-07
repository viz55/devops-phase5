from flask import Flask, jsonify

app = Flask(__name__)


@app.route("/health")
def health():
    return jsonify(status="ok")


@app.route("/")
def index():
    return "Hello from devops-phase5\n"
# trigger demo
# trigger demo 2
