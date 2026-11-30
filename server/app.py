from flask import Flask, request
from threading import Lock
from datetime import datetime

app = Flask(__name__)

CATEGORIES = ["hardware", "software", "network", "accesses", "others"]
PRIORITIES = ["low", "medium", "high"]
STATUSES = ["open", "processing", "completed"]
TRANSITIONS = {
    "open": ["processing"],
    "processing": ["completed"],
    "completed": ["open"]
}

ALLOWED_FIELDS = (
    "title", "description", "category",
    "priority", "status", "assignee"
)
REQUIRED_FIELDS = ("title", "description", "category", "priority")
TEXT_FIELDS = ("title", "description", "assignee")

incidents = []
incidents_lock = Lock()


def find_incident(incident_id):
    for incident in incidents:
        if incident["id"] == incident_id:
            return incident

    return None


def validate_fields(data, allowed_fields, required_fields=()):
    for field in data:
        if field not in allowed_fields:
            return {}, ({"error": f"Invalid field: {field}"}, 400)

    for field in required_fields:
        if field not in data:
            return {}, ({"error": f"Missing {field}"}, 400)

    cleaned = {}

    for field in TEXT_FIELDS:
        if field in data:
            value = data[field]

            if not isinstance(value, str) or not value.strip():
                return {}, ({"error": f"Invalid {field}"}, 400)

            cleaned[field] = value.strip()

    if "category" in data:
        if data["category"] not in CATEGORIES:
            return {}, ({"error": "Invalid category"}, 400)

        cleaned["category"] = data["category"]

    if "priority" in data:
        if data["priority"] not in PRIORITIES:
            return {}, ({"error": "Invalid priority"}, 400)

        cleaned["priority"] = data["priority"]

    if "status" in data:
        if data["status"] not in STATUSES:
            return {}, ({"error": "Invalid status"}, 400)

        cleaned["status"] = data["status"]

    return cleaned, None


def apply_incident_update(incident_id, data, require_all=False):
    required = REQUIRED_FIELDS if require_all else ()
    cleaned, error = validate_fields(data, ALLOWED_FIELDS, required)

    if error is not None:
        return error

    with incidents_lock:
        incident = find_incident(incident_id)

        if incident is None:
            return {"error": "Incident not found"}, 404

        updated = incident.copy()

        if "status" in cleaned:
            new_status = cleaned["status"]

            if new_status != incident["status"]:
                if new_status not in TRANSITIONS[incident["status"]]:
                    return {"error": "Invalid status transition"}, 409

        updated.update(cleaned)

        if updated["status"] == "completed" and not updated["assignee"]:
            return {"error": "Incident requires an assignee"}, 409

        incident.update(updated)

        return incident.copy(), 200


@app.get("/")
def home():
    return {"message": "Incident Management REST API"}, 200

@app.get("/incidents")
def list_incidents():
    status = request.args.get("status")
    priority = request.args.get("priority")
    category = request.args.get("category")

    if status is not None and status not in STATUSES:
        return {"error": "Invalid status"}, 400

    if priority is not None and priority not in PRIORITIES:
        return {"error": "Invalid priority"}, 400

    if category is not None and category not in CATEGORIES:
        return {"error": "Invalid category"}, 400

    with incidents_lock:
        results = [incident.copy() for incident in incidents]

    if status is not None:
        results = [i for i in results if i["status"] == status]

    if priority is not None:
        results = [i for i in results if i["priority"] == priority]

    if category is not None:
        results = [i for i in results if i["category"] == category]

    return results, 200

@app.get("/incidents/<int:incident_id>")
def get_incident(incident_id):
    with incidents_lock:
        incident = find_incident(incident_id)

        if incident is None:
            return {"error": "Incident not found"}, 404

        return incident.copy(), 200

@app.post("/incidents")
def create_incident():
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return {"error": "Invalid JSON body"}, 400

    allowed_create_fields = REQUIRED_FIELDS + ("assignee",)
    cleaned, error = validate_fields(data, allowed_create_fields, REQUIRED_FIELDS)

    if error is not None:
        return error

    with incidents_lock:
        new_id = max((i["id"] for i in incidents), default=0) + 1

        incident = {
            "id": new_id,
            "title": cleaned["title"],
            "description": cleaned["description"],
            "category": cleaned["category"],
            "priority": cleaned["priority"],
            "status": "open",
            "created_at": datetime.now().isoformat(),
            "assignee": cleaned.get("assignee")
        }

        incidents.append(incident)

        return incident.copy(), 201

@app.put("/incidents/<int:incident_id>")
def replace_incident(incident_id):
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return {"error": "Invalid JSON body"}, 400

    return apply_incident_update(incident_id, data, require_all=True)

@app.patch("/incidents/<int:incident_id>")
def update_incident(incident_id):
    data = request.get_json(silent=True)

    if not isinstance(data, dict) or not data:
        return {"error": "Invalid JSON body"}, 400

    return apply_incident_update(incident_id, data, require_all=False)

@app.delete("/incidents/<int:incident_id>")
def delete_incident(incident_id):
    with incidents_lock:
        incident = find_incident(incident_id)

        if incident is None:
            return {"error": "Incident not found"}, 404

        incidents.remove(incident)

        return "", 204

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)