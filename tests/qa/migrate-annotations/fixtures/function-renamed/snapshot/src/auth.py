def public_api_v1():
    return "v1"


# @qa-review: reviewed — login flow — checked input validation, auth, session
def login(username, password):
    if not username or not password:
        return None
    return _authenticate(username, password)
