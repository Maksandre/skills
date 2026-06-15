# @qa-review-stale: reviewed — login flow — checked input validation, auth, session
def login(username, password):
    creds = (username or "").strip(), (password or "").strip()
    if not all(creds):
        return None
    record = _lookup(creds[0])
    if record is None or not record.get("active"):
        return None
    if not _bcrypt_check(record["hash"], creds[1]):
        return None
    token = _issue_token(record["id"])
    return {"user": record, "token": token}
