import requests
from concurrent.futures import ThreadPoolExecutor

ROOT_URL = "http://127.0.0.1:5000"
BASE_URL = f"{ROOT_URL}/incidents"

VALID_DATA = {
    "title": "Network failure",
    "description": "Computer cannot connect",
    "category": "network",
    "priority": "high"
}


def get(path="", params=None):
    return requests.get(f"{BASE_URL}{path}", params=params, timeout=10)


def post(data):
    return requests.post(BASE_URL, json=data, timeout=10)


def put(incident_id, data):
    return requests.put(f"{BASE_URL}/{incident_id}", json=data, timeout=10)


def patch(incident_id, data):
    return requests.patch(f"{BASE_URL}/{incident_id}", json=data, timeout=10)


def delete(incident_id):
    return requests.delete(f"{BASE_URL}/{incident_id}", timeout=10)


def with_field(field, value):
    data = VALID_DATA.copy()
    data[field] = value
    return data


def without_field(field):
    data = VALID_DATA.copy()
    del data[field]
    return data


def create_incident(data=None):
    res = post(VALID_DATA if data is None else data)
    assert res.status_code == 201
    return res.json()["id"]


def get_incident(incident_id):
    res = get(f"/{incident_id}")
    assert res.status_code == 200
    return res.json()


def get_ids(params=None):
    res = get(params=params)
    assert res.status_code == 200
    return [item["id"] for item in res.json()]


def test_crud_basic():
    assert requests.get(f"{ROOT_URL}/", timeout=10).status_code == 200

    incident_id = create_incident()
    incident = get_incident(incident_id)
    assert incident["title"] == "Network failure"
    assert incident["status"] == "open"
    assert incident["assignee"] is None
    assert incident_id in get_ids()

    updated_data = {
        "title": "Updated failure",
        "description": "Updated description",
        "category": "software",
        "priority": "medium"
    }
    res = put(incident_id, updated_data)
    assert res.status_code == 200
    assert res.json()["title"] == "Updated failure"
    assert res.json()["category"] == "software"

    assert delete(incident_id).status_code == 204
    assert get(f"/{incident_id}").status_code == 404
    assert put(incident_id, VALID_DATA).status_code == 404
    assert patch(incident_id, {"title": "Test"}).status_code == 404
    assert delete(incident_id).status_code == 404


def test_business_rules():
    incident_id = create_incident()

    assert patch(incident_id, {"status": "completed"}).status_code == 409

    res = patch(incident_id, {"status": "processing"})
    assert res.status_code == 200
    assert res.json()["status"] == "processing"

    assert patch(incident_id, {"status": "open"}).status_code == 409
    assert patch(incident_id, {"status": "completed"}).status_code == 409

    res = patch(incident_id, {"assignee": "Joao", "status": "completed"})
    assert res.status_code == 200
    assert res.json()["status"] == "completed"
    assert res.json()["assignee"] == "Joao"

    assert patch(incident_id, {"status": "processing"}).status_code == 409

    res = patch(incident_id, {"status": "open"})
    assert res.status_code == 200
    assert res.json()["status"] == "open"

    assert delete(incident_id).status_code == 204


def test_validation_errors():
    assert post(without_field("title")).status_code == 400
    assert post(with_field("category", "invalid")).status_code == 400
    assert post(with_field("priority", "invalid")).status_code == 400
    assert post(with_field("title", "   ")).status_code == 400
    assert post(with_field("id", 999)).status_code == 400

    bad_json = requests.post(
        BASE_URL,
        data="{invalid json",
        headers={"Content-Type": "application/json"},
        timeout=10
    )
    assert bad_json.status_code == 400

    incident_id = create_incident()
    original = get_incident(incident_id)

    assert put(incident_id, without_field("title")).status_code == 400
    assert patch(incident_id, {}).status_code == 400
    assert patch(incident_id, {"status": "invalid"}).status_code == 400
    assert patch(incident_id, {"title": "Changed", "priority": "invalid"}).status_code == 400
    assert get_incident(incident_id) == original

    assert delete(incident_id).status_code == 204


def test_filtering():
    id1 = create_incident(with_field("priority", "high"))
    id2 = create_incident({"title": "Inc 2", "description": "Desc 2", "category": "software", "priority": "medium"})
    id3 = create_incident({"title": "Inc 3", "description": "Desc 3", "category": "hardware", "priority": "low"})

    assert patch(id1, {"status": "processing"}).status_code == 200

    open_ids = get_ids({"status": "open"})
    assert id2 in open_ids
    assert id3 in open_ids
    assert id1 not in open_ids

    net_ids = get_ids({"category": "network", "priority": "high"})
    assert id1 in net_ids
    assert id2 not in net_ids

    assert get(params={"status": "invalid"}).status_code == 400
    assert get(params={"priority": "invalid"}).status_code == 400
    assert get(params={"category": "invalid"}).status_code == 400

    assert delete(id1).status_code == 204
    assert delete(id2).status_code == 204
    assert delete(id3).status_code == 204


def create_worker(index):
    return create_incident(with_field("title", f"Concurrent {index}"))


def delete_worker(incident_id):
    assert delete(incident_id).status_code == 204


def test_concurrency():
    with ThreadPoolExecutor(max_workers=10) as executor:
        created_ids = list(executor.map(create_worker, range(50)))

    assert len(created_ids) == 50
    assert len(set(created_ids)) == 50

    with ThreadPoolExecutor(max_workers=10) as executor:
        list(executor.map(delete_worker, created_ids))

    incident_id = create_incident()
    updates = [
        {"title": "Concurrent title"},
        {"description": "Concurrent description"},
        {"priority": "low"},
        {"category": "hardware"},
        {"assignee": "Joao"},
        {"status": "processing"}
    ]

    def update_worker(patch_data):
        assert patch(incident_id, patch_data).status_code == 200

    with ThreadPoolExecutor(max_workers=6) as executor:
        list(executor.map(update_worker, updates))

    final_incident = get_incident(incident_id)
    assert final_incident["title"] == "Concurrent title"
    assert final_incident["description"] == "Concurrent description"
    assert final_incident["priority"] == "low"
    assert final_incident["category"] == "hardware"
    assert final_incident["assignee"] == "Joao"
    assert final_incident["status"] == "processing"

    assert delete(incident_id).status_code == 204


if __name__ == "__main__":
    tests = [
        test_crud_basic,
        test_business_rules,
        test_validation_errors,
        test_filtering,
        test_concurrency
    ]

    for test in tests:
        test()
        print(f"PASS: {test.__name__}")

    print("\nAll tests passed successfully")
