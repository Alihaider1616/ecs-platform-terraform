"""Small notes API, used to prove the platform works end to end."""
import json
import os

from flask import Flask, jsonify, request

app = Flask(__name__)


def connect():
    # Read the secret for each connection, because RDS rotates the password.
    import boto3
    import psycopg

    secret = boto3.client("secretsmanager").get_secret_value(
        SecretId=os.environ["DB_SECRET_ARN"]
    )
    login = json.loads(secret["SecretString"])
    connection = psycopg.connect(
        host=os.environ["DB_HOST"],
        dbname=os.environ["DB_NAME"],
        user=login["username"],
        password=login["password"],
        sslmode="require",
        connect_timeout=5,
    )
    connection.execute(
        "CREATE TABLE IF NOT EXISTS notes "
        "(id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, body text NOT NULL)"
    )
    return connection


@app.get("/healthz")
def healthz():
    return jsonify(status="ok")


@app.get("/notes")
def list_notes():
    with connect() as db:
        rows = db.execute("SELECT id, body FROM notes ORDER BY id DESC LIMIT 50").fetchall()
    return jsonify([{"id": row[0], "body": row[1]} for row in rows])


@app.post("/notes")
def add_note():
    data = request.get_json(silent=True)
    body = data.get("body") if isinstance(data, dict) else None
    if not isinstance(body, str) or not 1 <= len(body) <= 500:
        return jsonify(error="body must be 1 to 500 characters"), 400
    with connect() as db:
        row = db.execute("INSERT INTO notes (body) VALUES (%s) RETURNING id", (body,)).fetchone()
    return jsonify(id=row[0], body=body), 201
