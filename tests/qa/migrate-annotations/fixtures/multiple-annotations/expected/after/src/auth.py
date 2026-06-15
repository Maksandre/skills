# @qa-review: reviewed — login flow — checked input validation, auth, session
# @qa-review: reviewed — login flow — checked rate limiting
# @qa-review: risk — login flow — credential stuffing not modeled in tests
def login(username, password):
    if not username or not password:
        return None
    return _authenticate(username, password)
