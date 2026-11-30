from flask import Flask, request
from threading import Lock
from datetime import datetime

app = Flask(__name__)

CATEGORIES = ["hardware", "software", "rede", "acessos", "outros"]
PRIORITIES = ["baixa", "media", "alta"]
STATUSES = ["aberta", "em tratamento", "concluida"]
TRANSITIONS = {
    "aberta": ["em tratamento"],
    "em tratamento": ["concluida"],
    "concluida": ["aberta"]
}

incidents = []
incidents_lock = Lock()
next_id = 1


def find_incident(incident_id):
    for incident in incidents:
        if incident["id"] == incident_id:
            return incident

    return None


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
    global next_id

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return {"error": "Invalid JSON body"}, 400

    title = data.get("title")
    description = data.get("description")
    category = data.get("category")
    priority = data.get("priority")

    if not isinstance(title, str) or not title.strip():
        return {"error": "Invalid title"}, 400

    if not isinstance(description, str) or not description.strip():
        return {"error": "Invalid description"}, 400

    if category not in CATEGORIES:
        return {"error": "Invalid category"}, 400

    if priority not in PRIORITIES:
        return {"error": "Invalid priority"}, 400

    with incidents_lock:
        incident = {
            "id": next_id,
            "title": title.strip(),
            "description": description.strip(),
            "category": category,
            "priority": priority,
            "status": "aberta",
            "created_at": datetime.now().isoformat(),
            "assignee": None
        }

        next_id += 1
        incidents.append(incident)

        return incident.copy(), 201

@app.patch("/incidents/<int:incident_id>")
def update_incident(incident_id):
    data = request.get_json(silent=True)

    if not isinstance(data, dict) or not data:
        return {"error": "Invalid JSON body"}, 400

    allowed_fields = [
        "title", "description", "category",
        "priority", "status", "assignee"
    ]

    for field in data:
        if field not in allowed_fields:
            return {"error": "Invalid field"}, 400

    with incidents_lock:
        incident = find_incident(incident_id)

        if incident is None:
            return {"error": "Incident not found"}, 404

        updated = incident.copy()

        for field in ["title", "description", "assignee"]:
            if field in data:
                value = data[field]

                if not isinstance(value, str) or not value.strip():
                    return {"error": f"Invalid {field}"}, 400

                updated[field] = value.strip()

        if "category" in data:
            if data["category"] not in CATEGORIES:
                return {"error": "Invalid category"}, 400

            updated["category"] = data["category"]

        if "priority" in data:
            if data["priority"] not in PRIORITIES:
                return {"error": "Invalid priority"}, 400

            updated["priority"] = data["priority"]

        if "status" in data:
            new_status = data["status"]

            if new_status not in STATUSES:
                return {"error": "Invalid status"}, 400

            if new_status != incident["status"]:
                if new_status not in TRANSITIONS[incident["status"]]:
                    return {"error": "Invalid status transition"}, 409

            updated["status"] = new_status

        if updated["status"] == "concluida":
            if not updated["assignee"]:
                return {"error": "Incident requires an assignee"}, 409

        incident.update(updated)

        return incident.copy(), 200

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