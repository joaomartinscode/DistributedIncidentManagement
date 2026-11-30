import requests
from concurrent.futures import ThreadPoolExecutor

BASE_URL = "http://127.0.0.1:5000/incidents"

VALID_DATA = {
    "title": "Network failure",
    "description": "Computer cannot connect",
    "category": "rede",
    "priority": "alta"
}

INVALID_FIELDS = [
    {"title": ""},
    {"title": "   "},
    {"title": 123},
    {"description": ""},
    {"description": None},
    {"category": "invalid"},
    {"priority": "invalid"}
]

def send(method, status, incident_id=None, **kwargs):
    url = BASE_URL if incident_id is None else f"{BASE_URL}/{incident_id}"
    response = requests.request(method, url, timeout=10, **kwargs)

    assert response.status_code == status, (
        f"{method} {url}: expected {status}, "
        f"received {response.status_code} - {response.text}"
    )

    return response.json() if status != 204 else None

def create(**fields):
    return send("POST", 201, json={**VALID_DATA, **fields})["id"]

def get(incident_id=None):
    return send("GET", 200, incident_id)

def update(incident_id, expected_status=200, **fields):
    return send("PATCH", expected_status, incident_id, json=fields)

def delete(incident_id):
    send("DELETE", 204, incident_id)

def test_business_rules():
    incident_id = create()

    update(incident_id, 409, status="concluida")
    update(incident_id, 200, status="em tratamento")
    update(incident_id, 409, status="concluida")

    assert get(incident_id)["status"] == "em tratamento"

    update(incident_id, 200, assignee="Joao", status="concluida")
    assert get(incident_id)["status"] == "concluida"

    update(incident_id, 200, status="aberta")
    assert get(incident_id)["status"] == "aberta"

    delete(incident_id)
    send("GET", 404, incident_id)
    send("PATCH", 404, incident_id, json={"title": "Updated"})
    send("DELETE", 404, incident_id)

def test_post_validation():
    for fields in INVALID_FIELDS:
        send("POST", 400, json={**VALID_DATA, **fields})

    for field in VALID_DATA:
        data = VALID_DATA.copy()
        del data[field]
        send("POST", 400, json=data)

    send("POST", 400, json=[])

def test_patch_validation():
    incident_id = create()
    original = get(incident_id)

    invalid_updates = INVALID_FIELDS + [
        {"status": "invalid"},
        {"assignee": ""},
        {"assignee": None},
        {"id": 999},
        {"created_at": "2026-01-01"},
        {"unknown_field": "value"},
        {"title": "Modified title", "priority": "invalid"},
        {}
    ]

    for fields in invalid_updates:
        send("PATCH", 400, incident_id, json=fields)
        assert get(incident_id) == original

    delete(incident_id)

def test_filtering():
    a = create(category="rede", priority="alta")
    b = create(category="software", priority="media")
    c = create(category="hardware", priority="baixa")

    created_ids = {a, b, c}

    send("PATCH", 200, a, json={"status": "em tratamento"})

    cases = [
        ({"priority": "alta"}, {a}),
        ({"category": "software"}, {b}),
        ({"status": "aberta"}, {b, c}),
        ({"status": "em tratamento"}, {a}),
        ({"category": "rede", "priority": "alta"}, {a}),
        ({"category": "rede", "priority": "baixa"}, set())
    ]

    for filters, expected in cases:
        results = send("GET", 200, params=filters)

        for incident in results:
            assert all(incident[k] == v for k, v in filters.items())

        result_ids = {incident["id"] for incident in results}
        assert result_ids & created_ids == expected

    for field in ["status", "priority", "category"]:
        send("GET", 400, params={field: "invalid"})

    for incident_id in created_ids:
        delete(incident_id)

def test_concurrent_creation_deletion():
    with ThreadPoolExecutor(max_workers=10) as executor:
        ids = list(executor.map(
            lambda i: create(title=f"Concurrent incident {i}"),
            range(100)
        ))

    assert len(ids) == len(set(ids)) == 100
    assert set(ids).issubset({incident["id"] for incident in get()})

    with ThreadPoolExecutor(max_workers=10) as executor:
        list(executor.map(delete, ids))

    assert set(ids).isdisjoint({incident["id"] for incident in get()})

def test_concurrent_updates():
    incident_id = create()

    updates = {
        "title": "Updated title",
        "description": "Updated description",
        "priority": "baixa",
        "category": "hardware",
        "assignee": "Joao",
        "status": "em tratamento"
    }

    def apply_update(item):
        field, value = item
        send("PATCH", 200, incident_id, json={field: value})

    with ThreadPoolExecutor(max_workers=6) as executor:
        list(executor.map(apply_update, updates.items()))

    incident = get(incident_id)

    assert all(incident[k] == v for k, v in updates.items())

    delete(incident_id)

if __name__ == "__main__":
    tests = [
        test_business_rules,
        test_post_validation,
        test_patch_validation,
        test_filtering,
        test_concurrent_creation_deletion,
        test_concurrent_updates
    ]

    for test in tests:
        test()
        print(f"PASS: {test.__name__}")

    print("\nAll tests passed successfully")